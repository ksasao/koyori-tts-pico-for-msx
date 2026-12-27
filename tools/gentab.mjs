// SPDX-License-Identifier: Apache-2.0
// KYR4 (996バイト) モデルと各種テーブルを src/tables.asm に変換する。
import fs from 'node:fs';
const LN2=Math.LN2,{exp,round,cos,PI,tanh,log2,min,max,abs}=Math,L=(n,f)=>Array.from({length:n},(_,i)=>f(i));
const clip=(x,a,b)=>max(a,min(b,x));
const OCT=16/LN2;                       // 対数振幅の単位: 1/16オクターブ
export const FS=8000, ROWS=24;
// PSG 3chの音量の組合せで256段階を近似する。3つの音量は同時に書けず途中の組合せが鳴ってしまうので、
// 隣の値へ移る途中のはみ出しも小さくなる組合せを動的計画法で選ぶ
export function volTable(range=1.5,lam=3){
 const A=v=>v?2**((v-15)/2):0,C=[];for(let i=0;i<16;i++)for(let j=0;j<16;j++)for(let k=0;k<16;k++)C.push([A(i)+A(j)+A(k),i,j,k]);
 const cand=L(256,s=>{const t=s/255*range;return C.map(c=>[c,(c[0]-t)**2]).sort((a,b)=>a[1]-b[1]).slice(0,40)});
 const gl=(a,b)=>{const v=[A(a[1]),A(a[2]),A(a[3])],lo=min(a[0],b[0]),hi=max(a[0],b[0]);let e=0;for(let k=0;k<2;k++){v[k]=A(b[k+1]);const s=v[0]+v[1]+v[2],d=s<lo?lo-s:s>hi?s-hi:0;e+=d*d}return e};
 let cost=cand[0].map(c=>c[1]);const bk=[];
 for(let s=1;s<256;s++){const nc=[],b=[];for(const [c,e] of cand[s]){let m=1e9,mi=0;cand[s-1].forEach(([p],j)=>{const q=cost[j]+lam*(gl(p,c)+gl(c,p));if(q<m){m=q;mi=j}});nc.push(m+e);b.push(mi)}cost=nc;bk.push(b)}
 let i=cost.indexOf(min(...cost));const o=[];for(let s=255;s>=0;s--){o[s]=cand[s][i][0];if(s)i=bk[s-1][i]}return o}
export function adpcm(){const st=L(16,s=>.7*1.25**s),adj=[-1,0,0,0,1,1,2,3]; // 16状態。添字は 状態*8+大きさ
 return {d:st.flatMap(s=>L(8,m=>min(127,max(m?1:0,round(s*(2*m+1)/4))))),n:L(128,i=>clip((i>>3)+adj[i&7],0,15))}}
export function generate(bin){
 const dv=new DataView(bin.buffer,bin.byteOffset,996);let k=0;
 if(String.fromCharCode(...bin.subarray(0,4))!=='KYR4')throw Error('KYR4ではありません');
 const half=u=>(1+(u&1023)/1024)*2**((u>>10)-15);
 const [E,W,B,R,C,O,Z,P,Q,T]=[560,288,16,256,16,608,38,144,6,12].map((n,i)=>({s:half(dv.getUint16(4+2*i,true)),w:L(n,()=>{const v=(bin[24+(k>>1)]>>((k&1)*4))&15;k++;return v})}));
 const o=['; SPDX-License-Identifier: LicenseRef-Koyori-Model-2.0','; tools/gentab.mjs が生成。編集しないこと。','; モデル: Koyori-TTS Pico F_Color (LicenseRef-Koyori-Model-2.0) を4bit値のまま並べ替えたもの'];
 const db=(n,a)=>{o.push(n+':');for(let i=0;i<a.length;i+=16)o.push(' db '+a.slice(i,i+16).map(v=>v&255).join(','))},dw=(n,a)=>{o.push(n+':');for(let i=0;i<a.length;i+=12)o.push(' dw '+a.slice(i,i+12).map(v=>v&65535).join(','))};
 const page=()=>o.push(' align 256');
 const col=(M,rows,cols,sel=L(rows,i=>i))=>L(cols,j=>sel.map(i=>M.w[i*cols+j]*2)).flat(); // 列優先, 値*2 (掛け算表の下位アドレス)
 const sel=[0,1,2,3,4,...L(19,i=>6+i)];
 page();
 db('TANH1',L(256,i=>{const x=(i<<24>>24)+.5;return clip(round(128*tanh(x*32*W.s/128)),-127,127)}));
 db('TANH2',L(256,i=>{const x=(i<<24>>24)+.5;return round(64*tanh(x*32*R.s/128))}));
 db('TANHP',L(256,i=>{const x=(i<<24>>24)+.5;return clip(round(128*tanh(x*32*P.s/256)),-127,127)}));
 const ex=L(256,e=>e?round(127*2**((e-254)/16)):0).map(v=>min(127,v));
 db('EXPP',ex.map(v=>128+v));db('EXPN',ex.map(v=>128-v));
 const cs=L(256,i=>cos(PI*(i&127)/64));
 db('LCOS',cs.map(c=>abs(c)<1e-9?0:max(0,round(255+16*log2(abs(c))))));
 o.push('LSGN:');for(let i=0;i<256;i+=16)o.push(' db '+cs.slice(i,i+16).map(c=>c<0?'EXPN/256':'EXPP/256').join(','));
 const a=adpcm();
 db('DELP',[...a.d,...L(128,()=>0)]);db('NEXT',[...a.n.map(v=>v<<3),...L(128,()=>0)]);
 db('THR',L(256,i=>i<128&&i&7?Math.ceil((a.d[i]+a.d[i-1])/2):0));   // 量子化しきい値
 // 復号表: 下位ニブル用は 状態<<4|符号, 上位ニブル用は 符号<<4|状態。次の状態は相手側の形で持つ
 const dl=(s,c)=>(c&8?-1:1)*a.d[s*8+(c&7)],nx=(s,c)=>a.n[s*8+(c&7)];
 db('DECL',L(256,i=>dl(i>>4,i&15)));db('DECLN',L(256,i=>nx(i>>4,i&15)));
 db('DECH',L(256,i=>dl(i&15,i>>4)));db('DECHN',L(256,i=>nx(i&15,i>>4)<<4));
 const v=volTable();for(const c of [1,2,3])db('VOL'+'ABC'[c-1],v.map(x=>x[c]));
 db('EMB',E.w.map(x=>x*2));db('WW',col(W,16,18));db('WR',col(R,16,16));db('WO',col(O,38,16,sel));db('WP',col(P,6,24));db('WT',col(T,2,6));
 dw('CB',B.w.map(x=>round((x-8)*B.s*128/W.s)));dw('CC',C.w.map(x=>round((x-8)*C.s*128/R.s)));
 dw('CZ',sel.map(i=>round((Z.w[i]-8)*Z.s*128/O.s)));dw('CQ',Q.w.map(x=>round((x-8)*Q.s*256/P.s)));
 dw('EF',L(16,e=>round((e-8)*E.s*256)));
 const l=p=>exp(-(1+((2*p+1)/64-1))*13/7);
 dw('TKL',L(64,p=>round(E.s*128*(.35+l(p))*16)));
 dw('TAL',L(64,p=>round(.48*l(p)*E.s*128/W.s)));
 dw('TA0',L(64,p=>round((1-.48*(l(p)+l(63-p)))*E.s*128/W.s)));
 db('TL',L(64,p=>round(128*l(p)))); 
 const vu=.36*O.s/128;                  // 韻律値の単位
 o.push(`TMUL equ ${round(T.s/128/vu)}`);
 db('DURT',L(512,i=>{const y=(i-256+.5)*128*vu;return clip(round(exp(2.6+.5*y)),2,130)}));
 const p0=Math.floor(-3.6/vu/128),p1=Math.ceil(2.8/vu/128);
 o.push(`PMIN equ ${p0}`,`PMAX equ ${p1}`);
 dw('PERT',L(p1-p0+1,i=>round(FS*256/(300*exp(.2*(i+p0+.5)*128*vu)))));
 // 周波数ビン(125Hz刻み) -> 帯域番号と補間係数
 const bands=L(32,i=>2010*(13400/2010)**(i/31)-1800);
 const slot={};[...L(16,i=>2*i+1),...L(8,i=>4*i+2),...L(4,i=>8*i+4),8,16,24,32].forEach((k,i)=>slot[k]=i);
 db('BINT',L(32,i=>{const k=i+1,f=k*125;let j=0;while(j<17&&bands[j+1]<f)j++;const u=clip(round(16*(f-bands[j])/(bands[j+1]-bands[j])),0,15);
  const g=f>1550?1:0,q=clip(round(16*(g?(f-1550)/2350:(f-350)/1200)),0,15);return [j,u,g,q,slot[k]]}).flat());
 db('LGT',L(65,g=>g?min(255,round(-16*log2(g/64))):255));
 fs.writeFileSync(new URL('../src/tables.asm',import.meta.url),o.join('\n').replace(/^toString.*$/m,'')+'\n');
 return {E,W,B,R,C,O,Z,P,Q,T,vu};
}
