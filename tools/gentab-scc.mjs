// SPDX-License-Identifier: Apache-2.0
// SCC版の数表 src/tables-scc.asm を作る。モデルの重みなど共通の部分は src/tables.asm から写す。
import fs from 'node:fs';
const {round,log2,min,max,PI,sin,abs}=Math,L=(n,f)=>Array.from({length:n},(_,i)=>f(i)),U=f=>new URL('../'+f,import.meta.url);
export const CLK=3579545,GAIN=512;      // 振幅 2^(L/16) を 1/512 にしてSCCの8bitへ
const NV=9.592,PSGFULL=238;             // 無声/有声の電力比、PSG 1chの最大振幅 (SCCの単位)
export const NPS=[12,19,21,25,27,12,19],AFF=[0,0,0,-8,0,-8,-16]; // 雑音周期の候補。6番目は ch 用 (3dB弱く)、7番目は t 用 (6dB弱く)
export function generateScc(){
 const src=fs.readFileSync(U('src/tables.asm'),'utf8').split('\n'),o=[];let skip=false;
 for(const l of src){const m=/^([A-Z0-9]+):/.exec(l);if(m)skip=/^(DELP|NEXT|THR|DEC.*|VOL.|PERT)$/.test(m[1]);if(!skip)o.push(l)}
 while(!o.at(-1).trim())o.pop();
 const db=(n,a)=>{o.push(n+':');for(let i=0;i<a.length;i+=16)o.push(' db '+a.slice(i,i+16).map(v=>v&255).join(','))},dw=(n,a)=>{o.push(n+':');for(let i=0;i<a.length;i+=12)o.push(' dw '+a.slice(i,i+12).map(v=>v&65535).join(','))};
 const k=src.indexOf('PERT:'),per=[];for(let i=k+1;/^ dw /.test(src[i]);i++)per.push(...src[i].slice(4).split(',').map(Number)); // 周期 Q8 (8kHz)
 const f=per.map(p=>8000*256/p);
 dw('SPER',f.map(f=>min(711,max(256,round(CLK/32/f)-1))));       // SCCの分周値。上位と下位を順に書く途中で極端に短い周期にならないよう256以上にする
 dw('HSTP',f.map(f=>round(f/125*256)));                          // 倍音の間隔 (125Hz=256)
 db('LF0',f.map(f=>round(16*log2(f/125))));
 const slot={};[...L(16,i=>2*i+1),...L(8,i=>4*i+2),...L(4,i=>8*i+4),8,16,24,32].forEach((k,i)=>slot[k]=i);
 db('SLOT',L(32,i=>slot[i+1]));db('HSLT',L(15,i=>slot[2*i+2]));
 db('EXPQ',L(64,d=>round(255*2**(-d/8))));                       // 電力の和
 db('L8T',L(8,i=>round(8*log2((136+16*i)/256))));
 db('PWT',L(48,d=>round(8*log2(1+2**(-d/8)))));                  // 対数のままの電力加算
 db('AVT',L(64,d=>round(-16*log2((1+2**(-d/16))/2))));           // 対数のままの振幅平均
 db('TAP',L(32,i=>round(-16*log2((32-i)/32))));                  // 3.5-4kHzを絞る
 const G=L(32,i=>(i+1)*125),q=2*15/16/GAIN*2**-.5,sinc=x=>x?sin(PI*x)/(PI*x):1; // 雑音は全体に3dB弱く
 db('NPT',NPS);dw('NPC',NPS.map((n,j)=>{const R=CLK/16/n,fr=G.reduce((s,g)=>s+sinc(g/R)**2,0)*250/R;return round(8*(15+log2(4*NV*q*q/PSGFULL**2/fr)))+AFF[j]}));
 const phn=Array(35).fill(255);phn[28]=0;phn[5]=5;phn[30]=3;phn[27]=4;phn[29]=6;db('PHN',phn); // 音素 -> 雑音の番号 (255=スペクトルで決める)
 fs.writeFileSync(U('src/tables-scc.asm'),o.join('\n')+'\n');
}
