// SPDX-License-Identifier: Apache-2.0
// SCC版ROMをシミュレータで実行する。SCCとPSGへの書き込みを時刻つきで記録し、WAVにする
//   node tools/simulate-scc.mjs "konnichiwa" out.wav
import fs from 'node:fs';import {Z80} from './z80sim.mjs';import {kana} from './simulate.mjs';
const root=new URL('../',import.meta.url);
export const CLK=3579545;
export const sym=Object.fromEntries(fs.readFileSync(new URL('dist/koyori-scc.sym',root),'utf8').split('\n').map(l=>{const [a,b]=l.split(' ');return [a,parseInt(b,16)]}));
export class MSX extends Z80{ // ページ2は A8h の選択でRAMかSCCになる。VRAMは128KB
 constructor(hz=60){super();const rom=fs.readFileSync(new URL('dist/koyori-scc.rom',root));this.m.set(rom.subarray(0,16384),0x4000);
  const w=(a,...b)=>this.m.set(b,a);w(0xb7,0xb7,0xc9);w(0x24,0xc9); // BREAKX, ENASLT(下で処理)
  w(0x2b,hz===50?0x80:0);w(0x2d,1);w(0xfafc,4);w(0xfc4a,0,0xc4);w(0xfd9f,0xc9,0xc9,0xc9,0xc9,0xc9);
  this.a8=0xf4;this.vram=new Uint8Array(1<<17);this.va=0;this.latch=-1;this.r14=0;this.psg=new Uint8Array(16);this.psg[7]=0xb8;this.pr=0;this.log=[];this.bank=0;this.sp=0xc3f0;this.hz=hz;this.frame=hz===50?71364:59736;this.ticks=[];
  this.out=(p,v,t)=>{p&=255;if(p===0xa8)this.a8=v;else if(p===0x98){this.vram[this.va]=v;this.va=this.va&0x1c000|this.va+1&0x3fff}else if(p===0x99){if(this.latch<0)this.latch=v;else{if(v&0x80){if((v&63)===14)this.r14=this.latch&7}else this.va=this.r14<<14|(v&63)<<8|this.latch;this.latch=-1}}
   else if(p===0xa0)this.pr=v&15;else if(p===0xa1){this.psg[this.pr]=v;this.log.push([t,'p',this.pr,v])}};
  this.inp=p=>{p&=255;if(p===0xa8)return this.a8;if(p===0x98){const v=this.vram[this.va];this.va=this.va&0x1c000|this.va+1&0x3fff;return v}if(p===0xa2)return this.psg[this.pr];return 255}}
 cart(){return (this.a8>>4&3)===1}
 wb(a,v){a&=65535;if(a>=0x8000&&a<0xc000&&this.cart()){if(a===0x9000)this.bank=v;else if(a>=0x9800&&a<0x9900&&(this.bank&63)===63)this.log.push([this.t,'s',a&255,v]);else throw Error('ROM write '+a.toString(16));return}super.wb(a,v)}
 step(){if(this.pc===0x24){this.a8=this.a8&0xcf|(this.a&3)<<4}super.step()}
 run(name){this.call(typeof name==='string'?sym[name]:name)}
 // 割り込み1回: BIOSの入口からフックまでの一定の時間を経て呼ばれる
 tick(at){this.t=at;const s=this.sp,t0=this.t;this.call(0xfd9f>0&&this.m[0xfd9f]===0xf7?this.m[0xfda1]|this.m[0xfda2]<<8:0xfd9f);if(this.sp!==s)throw Error('SPずれ');this.ticks.push(this.t-t0)}
}
// STMTを通さず MAKE と KYSAY 相当を直接呼ぶ
export function init(c){c.m.set([0],0xf000);c.hl=0xf000;c.run('kyinit')}
export function make(c,bytes,no=0){c.m.set(bytes,0xf000);c.ww(sym.line,sym.dir+no*4);c.ww(sym.esp,c.sp);c.hl=0xf000;c.a=bytes.length;c.t=0;c.run('make');const cy=c.f&1;c.run('vrest');return {ok:!cy,clocks:c.t,len:c.rw(sym.dir+no*4+2)}}
export function play(c,no=0,jitter=0){ // KYSAY の番号評価だけ代行する
 const g=sym.getno,ne=sym.need,step=c.step;c.step=function(){if(this.pc===g){this.de=sym.dir+no*4;this.pc=this.pop();return}if(this.pc===ne){this.pc=this.pop();return}step.call(this)};
 c.t=0;c.log=[];c.ticks=[];c.run('kysay');c.step=step;c.copy=c.t;let t=c.t+5000,n=0;const seed={v:1};
 while(c.m[sym.act]){seed.v=seed.v*1103515245+12345&0x7fffffff;c.tick(Math.round(t+(jitter?seed.v%(jitter+1):0)));t+=c.frame;if(++n>9999)throw Error('終わらない')}
 return c.log}
export function render(log,psgFull=238){ // openMSXのSCCと同じ動き。CLK/32 の標本列を返す
 const OS=4,D=32/OS,ev=log,t0=ev[0][0],end=ev.at(-1)[0]+3000,n=Math.ceil((end-t0)/D),o=new Float64Array(n);
 const ch=[0,1,2,3,4].map(()=>({w:new Int8Array(32),per:0,vol:0,cnt:0,pos:0})),psg=new Uint8Array(16);let en=0,test=0,lf=1,nc=0,i=0;
 for(let k=0;k<n;k++){const t=t0+k*D;while(i<ev.length&&ev[i][0]<=t){const [,ty,a,v]=ev[i++];if(ty==='p')psg[a]=v;else if(a<0x80){ch[a>>5].w[a&31]=v}else if(a<0x8a){const c=ch[a-0x80>>1];c.per=a&1?c.per&255|(v&15)<<8:c.per&0xf00|v;c.cnt=0;if(test&0x20)c.pos=0}else if(a<0x8f)ch[a-0x8a].vol=v&15;else if(a===0x8f)en=v;else if(a>=0xe0)test=v}
  let s=0;for(let j=0;j<5;j++){const c=ch[j];if(c.per>8){c.cnt+=D;while(c.cnt>c.per){c.cnt-=c.per+1;c.pos=c.pos+1&31}}if(en>>j&1)s+=(c.w[c.pos]*c.vol)>>4}
  nc+=D;const np=16*Math.max(1,psg[6]&31);while(nc>=np){nc-=np;lf=lf>>1|((lf^lf>>3)&1)<<16}
  if(!(psg[7]&0x20)&&psg[10]&15)s+=((lf&1)-.5)*psgFull*2**(((psg[10]&15)-15)/2);o[k]=s}
 // 4倍で作り、折り返しを除いてから間引く
 const H=48,fir=Array.from({length:2*H+1},(_,i)=>{const x=(i-H)/OS;return (x?Math.sin(Math.PI*x)/(Math.PI*x):1)*(.5+.5*Math.cos(Math.PI*(i-H)/(H+1)))/OS}),r=new Float64Array(n/OS|0);
 for(let k=0;k<r.length;k++){let s=0;for(let j=0;j<fir.length;j++)s+=fir[j]*(o[k*OS+j-H]||0);r[k]=s}return r}
if(process.argv[1]?.endsWith('simulate-scc.mjs')&&process.argv[2]){
 const c=new MSX();init(c);const r=make(c,kana(process.argv[2]));if(!r.ok)throw Error('失敗 '+c.a);const x=render(play(c)),dur=x.length*32/CLK;
 console.log('計算',(r.clocks/CLK).toFixed(1)+'秒','発話',dur.toFixed(2)+'秒','データ',r.len+'バイト','割り込み処理 平均',(100*c.ticks.reduce((a,b)=>a+b)/c.ticks.length/c.frame).toFixed(1)+'%','最大',(100*Math.max(...c.ticks)/c.frame).toFixed(1)+'%');
 if(process.argv[3]){const R=48000,g=CLK/32/R,n=Math.floor(x.length/g)-1,b=Buffer.alloc(44+2*n);b.write('RIFF');b.writeUInt32LE(36+2*n,4);b.write('WAVEfmt ',8);b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(1,22);b.writeUInt32LE(R,24);b.writeUInt32LE(2*R,28);b.writeUInt16LE(2,32);b.writeUInt16LE(16,34);b.write('data',36);b.writeUInt32LE(2*n,40);
  for(let i=0;i<n;i++){const a=Math.floor(i*g),e=Math.floor((i+1)*g);let s=0;for(let k=a;k<e;k++)s+=x[k];b.writeInt16LE(Math.max(-32767,Math.min(32767,Math.round(s/(e-a)/300*32767))),44+2*i)}fs.writeFileSync(process.argv[3],b)}}
