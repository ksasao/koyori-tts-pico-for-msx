// SPDX-License-Identifier: Apache-2.0
// ROMをシミュレータで実行し、PSG出力をWAVにする: node tools/simulate.mjs "konnichiwa" out.wav
import fs from 'node:fs';import {Z80} from './z80sim.mjs';
const root=new URL('../',import.meta.url),rom=fs.readFileSync(new URL('dist/koyori.rom',root));
export const sym=Object.fromEntries(fs.readFileSync(new URL('dist/koyori.sym',root),'utf8').split('\n').map(l=>{const [a,b]=l.split(' ');return [a,parseInt(b,16)]}));
const AMP=v=>v?2**((v-15)/2):0;
export function machine(){const c=new Z80();c.m.set(rom,0x4000);c.m[0xb7]=0xb7;c.m[0xb8]=0xc9; // BREAKX: or a / ret
 const psg=new Uint8Array(16);let reg=0;c.w=[];c.out=(p,v,t)=>{p&=255;if(p===0xa0)reg=v&15;else if(p===0xa1){psg[reg]=v;if(reg>=8&&reg<=10)c.w.push([t,AMP(psg[8]&15)+AMP(psg[9]&15)+AMP(psg[10]&15)])}};
 c.ww(sym.strend,0x8200);c.sp=0xdc00;return c}
export function kana(s){ // Unicodeかな -> MSX文字コード
 const o=[];for(let ch of s.normalize('NFD')){const map={'、':0xa4,'。':0xa1,'ー':0xb0,'゙':0xde,'゚':0xdf,'？':63,'?':63,'↓':94,'|':124};if(ch in map){o.push(map[ch]);continue}
  const x=ch.codePointAt(0);if(x<128){o.push(x);continue}
  const H='をぁぃぅぇぉゃゅょっーあいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわん',K='ヲァィゥェォャュョッーアイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン';
  let i=H.indexOf(ch);if(i>=0){o.push((0xa6+i)^0x20);continue}i=K.indexOf(ch);if(i<0)throw Error('変換不可 '+ch);o.push(0xa6+i)}return o}
export function say(c,bytes){c.m.set(bytes,0xf000);c.hl=0xf000;c.a=bytes.length;c.w=[];c.t=0;const go=n=>{c.push(0xfffe);const e=c.sp+2;c.pc=sym[n];while(!(c.pc===0xfffe&&c.sp===e))c.step()};go('say');return !(c.f&1)}
// PSG書込列 -> fs の波形 (ZOH平均)
export function pcm(w,fs=8000){const T=3579545/fs,o=[];if(!w.length)return o;let i=0,cur=0;for(let t=w[0][0];t<w[w.length-1][0];t+=T){let e=t+T,p=t,s=0;while(i<w.length&&w[i][0]<e){s+=cur*(w[i][0]-p);p=w[i][0];cur=w[i][1];i++}s+=cur*(e-p);o.push(s/T)}return o}
export function webmsx(w){const o=[];let i=0,cur=0;for(let t=w[0][0]-3200;t<w[w.length-1][0]+3200;t+=32){while(i<w.length&&w[i][0]<=t)cur=w[i++][1];o.push(cur)}return o}
if(process.argv[1]&&import.meta.url.endsWith('/simulate.mjs')&&process.argv[1].endsWith('simulate.mjs')&&process.argv[3]){
 const c=machine();if(!say(c,kana(process.argv[2])))throw Error('読めない文字があります');
 // WebMSXと同じ経路: 32クロックごとにPSGの和を拾い、48kHzへ間引く。書き込み途中の音量も含む
 const hi=webmsx(c.w),R=48000,mx=hi.reduce((a,v)=>Math.max(a,v),0)/2,s=[];const g=3579545/32/R;for(let p=0;p<hi.length;p+=g)s.push((hi[Math.floor(p)]-mx)/mx*.9);
 const b=Buffer.alloc(44+2*s.length);
 b.write('RIFF');b.writeUInt32LE(36+2*s.length,4);b.write('WAVEfmt ',8);b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(1,22);b.writeUInt32LE(R,24);b.writeUInt32LE(2*R,28);b.writeUInt16LE(2,32);b.writeUInt16LE(16,34);b.write('data',36);b.writeUInt32LE(2*s.length,40);
 s.forEach((v,i)=>b.writeInt16LE(Math.round(v*32767),44+2*i));fs.writeFileSync(process.argv[3],b);console.log('計算時間',(c.w[0][0]/3579545).toFixed(1)+'秒','発話',(s.length/R).toFixed(1)+'秒')}
