// SPDX-License-Identifier: Apache-2.0
// docs/algorithm.md の図を、シミュレータの実データから作る: node tools/figures.mjs
import fs from 'node:fs';import {machine,sym,say} from './simulate.mjs';import {volTable} from './gentab.mjs';
const out=new URL('../docs/img/',import.meta.url);fs.mkdirSync(out,{recursive:true});
const INK='#191919',SUB='#666666',GRID='#e6e6e6',BLUE='#257de0',OR='#f47230',PALE='#cce3fd',LINE='#b8b8b8';
const T=(x,y,s,o={})=>`<text x="${x}" y="${y}" font-size="${o.z||13}" fill="${o.c||INK}" text-anchor="${o.a||'start'}"${o.b?' font-weight="600"':''}>${String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;')}</text>`;
const R=(x,y,w,h,f,o='')=>`<rect x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${w.toFixed(1)}" height="${h.toFixed(1)}" fill="${f}" ${o}/>`;
const P=(pts,c,w=2,o='')=>`<path d="M${pts.map(p=>p.map(v=>v.toFixed(1)).join(' ')).join('L')}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linejoin="round" ${o}/>`;
const save=(n,w,h,title,b)=>fs.writeFileSync(new URL(n+'.svg',out),`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}" role="img" aria-label="${title}" font-family="'Hiragino Sans','Yu Gothic UI','Noto Sans JP',Meiryo,sans-serif"><title>${title}</title><defs><marker id="a" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto"><path d="M0 0L8 4L0 8z" fill="${SUB}"/></marker></defs><rect width="${w}" height="${h}" rx="8" fill="#ffffff"/>${b.join('')}</svg>\n`);
const ARW=(x1,y1,x2,y2)=>`<path d="M${x1} ${y1}L${x2} ${y2}" stroke="${SUB}" stroke-width="1.5" marker-end="url(#a)"/>`;
const s8=v=>v<<24>>24,s16=v=>v<<16>>16;

// ---- 実データの採取 ----
const c=machine(),ring=[],frames=[],prof={},stk=[],names={};for(const n of ['net','setph','resp','spect','ola','encode'])names[sym[n]]=n;
const st=c.step;c.step=function(){const n=names[c.pc];
 if(n){if(n==='encode'){const b=c.m[sym.rbase];for(let k=0;k<128;k++)ring.push(s16(c.m[sym.ring+b+k]|c.m[sym.ring+256+b+k]<<8)/16);frames.push({spec:cur,v:c.m[sym.vok],wav:Array.from({length:57},(_,k)=>s16(c.m[sym.wavv+k]|c.m[sym.wavv+256+k]<<8)/16),f0:s16(c.rw(sym.f0s))})}
  if(n==='resp'&&c.hl===sym.spv)cur=[...c.m.slice(sym.spv,sym.spv+32)];stk.push([n,c.sp,c.t,0])}
 st.call(c);while(stk.length&&c.sp>stk[stk.length-1][1]){const [m,,t,ch]=stk.pop(),d=c.t-t;prof[m]=(prof[m]||0)+d-ch;if(stk.length)stk[stk.length-1][3]+=d}};let cur;
if(!say(c,[...'konnichiwa, koyori pi^ko desu.'].map(x=>x.charCodeAt(0))))throw Error();
const calc=c.w[0][0],speech=ring.length/8007;

// ---- 図1 全体 ----
{const b=[T(24,32,'計算（実時間の約9倍かけて先に済ませる）',{b:1,z:15})];
 const box=(x,y,h1,h2,h3,f='#f5f8fd')=>{b.push(R(x,y,142,74,f,`rx="6" stroke="${LINE}"`),T(x+71,y+24,h1,{a:'middle',b:1}),T(x+71,y+44,h2,{a:'middle',c:SUB,z:11}),T(x+71,y+60,h3,{a:'middle',c:SUB,z:11}))};
 [['文字の解析','ローマ字・かな','→ 音素とアクセント'],['ニューラルネット','4bit重み・固定小数点','→ 長さ・高さ・音色'],['スペクトル','32分割・対数振幅','有声と無声に分ける'],['パルス応答','余弦変換','→ 約7msの波形'],['重ね合わせ','声の高さの間隔で','応答を足していく']].forEach((v,i)=>{box(24+i*170,50,...v);if(i<4)b.push(ARW(166+i*170,87,192+i*170,87))});
 b.push(ARW(775,124,775,160),R(24,164,822,40,PALE,'rx="6"'),T(435,189,'BASICの空きRAM: 4bit ADPCM（毎秒約4KB）',{a:'middle',b:1}),ARW(95,204,95,258),T(24,250-18,'',{}),T(24,340+22,'再生（8kHzの1標本を447クロックで処理）',{b:1,z:15}));
 [['復号','表引き2回'  ,'差分を足す'],['中点補間','8kHz → 16kHz','平均を1つ挟む'],['音量表','1つの値を','3つの音量に分解'],['PSG','チャンネルA・B・C','音量だけで波形を作る']].forEach((v,i)=>{box(24+i*170,262,...v);if(i<3)b.push(ARW(166+i*170,299,192+i*170,299))});
 save('pipeline',870,380,'文字からPSG出力までの処理の流れ',b)}

// ---- 図2 4bit重みの積の表 ----
{const x=37,b=[T(24,32,'入力 x に対する積を16個だけ先に作り、重みで引く（例: x = 37）',{b:1,z:15})];
 for(let w=0;w<16;w++){const X=24+w*51;b.push(R(X,64,49,26,'#f0f0f0'),T(X+24.5,82,w-8,{a:'middle',z:12,c:SUB}),R(X,92,49,30,[2,11,14].includes(w)?PALE:'#f5f8fd'),T(X+24.5,112,(w-8)*x,{a:'middle',z:13,b:[2,11,14].includes(w)}))}
 b.push(T(24,56,'重み w（−8〜7の16通りしかない）',{c:SUB,z:12}),T(230,142,'↑ 積 w × x（ほぼ足し算だけで全部できる）',{c:SUB,z:12}));
 [[2,'出力1'],[11,'出力2'],[14,'出力3']].forEach(([w,n],i)=>{const X=24+w*51+24.5;b.push(ARW(X,124,X,182),R(X-62,186,124,40,'#ffffff',`rx="6" stroke="${LINE}"`),T(X,204,n+' に '+(w-8)*x,{a:'middle',b:1}),T(X,220,'を足す（重み '+(w-8)+'）',{a:'middle',z:11,c:SUB}))});
 save('weight-table',864,246,'4ビット重みの掛け算を表引きに置き換える方法',b)}

// ---- 図3 スペクトル → 応答 → 重ね合わせ (実データ) ----
{const fi=frames.reduce((a,f,i)=>f.v&&Math.max(...f.spec)>Math.max(...frames[a].spec)?i:a,0),f=frames[fi],b=[T(24,32,'実際の1フレーム（母音の部分）の処理',{b:1,z:15})];
 const ord=[...Array.from({length:16},(_,i)=>2*i+1),...Array.from({length:8},(_,i)=>4*i+2),4,12,20,28,8,16,24,32];
 b.push(T(24,62,'① 32分割の対数スペクトル',{b:1}),T(24,80,'縦軸: 1/16オクターブ単位の対数振幅',{c:SUB,z:11}));const mx=Math.max(...f.spec);
 f.spec.forEach((v,i)=>{const h=v/mx*130;b.push(R(24+(ord[i]-1)*7.6,230-h,5.6,h,BLUE,'rx="1.5"'))});b.push(P([[24,230],[267,230]],LINE,1),T(24,247,'125Hz',{c:SUB,z:11}),T(267,247,'4kHz',{c:SUB,z:11,a:'end'}));
 b.push(ARW(276,165,300,165),T(312,62,'② 余弦変換したパルス応答',{b:1}),T(312,80,'57標本（約7ms）、左右対称',{c:SUB,z:11}));const m2=Math.max(...f.wav.map(Math.abs));
 b.push(P([[312,175],[540,175]],GRID,1),P(f.wav.map((v,i)=>[312+i*228/56,175-v/m2*70]),BLUE));
 b.push(ARW(549,165,573,165),T(585,62,'③ 声の周期ごとに重ねた波形',{b:1}));
 const s0=fi*128,seg=ring.slice(s0,s0+192),per=8000/(300*Math.exp(.2*f.f0*.36*.0670776/128)),m3=Math.max(...seg.map(Math.abs));
 b.push(T(585,80,`周期 約${per.toFixed(1)}標本（${Math.round(8000/per)}Hz）、24ms分`,{c:SUB,z:11}),P([[585,175],[870,175]],GRID,1),P(seg.map((v,i)=>[585+i*285/191,175-v/m3*70]),BLUE));
 save('vocoder',894,264,'スペクトルからパルス応答を作り重ね合わせる',b)}

// ---- 図4 音量書き込み中の誤差 (実データ) ----
const A=v=>v?2**((v-15)/2):0;
{const cmb=[];for(let i=0;i<16;i++)for(let j=0;j<=i;j++)for(let k=0;k<=j;k++)cmb.push([A(i)+A(j)+A(k),i,j,k]);
 const old=Array.from({length:256},(_,s)=>cmb.reduce((b,x)=>Math.abs(x[0]-s/255*2)<Math.abs(b[0]-s/255*2)-1e-9?x:b)),nw=volTable();
 const X=ring.map(v=>Math.max(0,Math.min(255,Math.round(v+128))));
 const wave=(at,n,tab,R0,gap,up)=>{const ev=[];let p=X[at-1],v=tab[p].slice(1);const cur=v.map(A);let y=(cur[0]+cur[1]+cur[2])/R0*255;const o=[[0,y]];for(let i=0;i<n;i++){const x=X[at+i];for(let u=1;u<=up;u++){const q=tab[up===2&&u===1?(p+x)>>1:x];for(let k=0;k<3;k++){const t=(i+(u-1)/up)*447+k*gap;cur[k]=A(q[k+1]);const z=(cur[0]+cur[1]+cur[2])/R0*255;o.push([t,y],[t,z]);y=z}}p=x}o.push([n*447,y]);return o};
 // 書き込み途中のはみ出しが典型的(上位1%程度)な区間を選ぶ
 const n=8,sc=[];for(let i=1000;i<X.length-1000;i++){const w=wave(i,n,old,2,45,1).map(p=>p[1]);const d=X.slice(i-1,i+n);sc.push([Math.max(...w)-Math.max(...d)+Math.min(...d)-Math.min(...w),i])}sc.sort((a,b)=>b[0]-a[0]);const at=sc[Math.floor(sc.length*.01)][1];
 const b=[T(24,32,'同じ8標本（1ms）を出力したときのPSGの音量',{b:1,z:15}),P([[24,54],[48,54]],SUB,1.5,'stroke-dasharray="4 3"'),T(54,58,'本来の標本値',{c:SUB,z:12}),P([[150,54],[174,54]],BLUE),T(180,58,'PSGが実際に出す値',{c:SUB,z:12})];
 const w1=wave(at,n,old,2,45,1),w2=wave(at,n,nw,1.5,31,2),all=[...w1,...w2].map(p=>p[1]),lo=Math.min(...all),hi=Math.max(...all);
 [[24,'最初の方式','値に近い組合せを選び、8kHzで出力',w1],[456,'現在の方式','途中も暴れない組合せを選び、16kHzで出力',w2]].forEach(([x0,h,s,w])=>{const px=t=>x0+t/(n*447)*400,py=v=>290-(v-lo)/(hi-lo)*170;const tg=[];for(let i=0;i<n;i++)tg.push([px(i*447),py(X[at+i])],[px((i+1)*447),py(X[at+i])]);
  b.push(T(x0,86,h,{b:1}),T(x0,104,s,{c:SUB,z:11}),P([[x0,300],[x0+400,300]],GRID,1),P(w.map(p=>[px(p[0]),py(p[1])]),BLUE,1.8),P(tg,SUB,1.3,'stroke-dasharray="4 3"'))});
 save('psg-glitch',880,318,'音量を3回に分けて書く途中に出る誤った音量の比較',b)}

// ---- 図5 不要な高域 ----
{const D=[['4〜8kHz',12.5,22.1],['8〜12kHz',13.5,23.5],['12kHz以上',9.7,18.2]],b=[T(24,32,'声の成分より何dB小さいか（長いほど静か）',{b:1,z:15}),R(24,48,12,12,OR,'rx="2"'),T(42,59,'最初の方式（計算値）',{c:SUB,z:12}),R(190,48,12,12,BLUE,'rx="2"'),T(208,59,'現在の方式（WebMSXで実測）',{c:SUB,z:12})];
 D.forEach(([n,o,w],i)=>{const y=80+i*62;b.push(T(110,y+27,n,{a:'end'}),R(124,y,o*22,18,OR,'rx="3"'),T(130+o*22,y+14,o+' dB',{z:12}),R(124,y+20,w*22,18,BLUE,'rx="3"'),T(130+w*22,y+34,w+' dB',{z:12}))});b.push(P([[124,72],[124,250]],LINE,1));
 save('noise',720,266,'帯域ごとの不要成分の比較',b)}

// ---- 図6 再生の時間割 ----
{const x=t=>24+t*.92,b=[T(24,32,'ADPCM 1バイト（2標本）を894クロックで再生する時間割',{b:1,z:15})];const iv=[209,233,208,244],nm=['中点','標本1','中点','標本2'];
 // 出力の瞬間から次の出力まで。書込3回(31clk間隔)と、それ以外の処理
 let t=0;const lab=['時間合わせ','上位4bitを復号','残り数を確認','下位4bitを復号'];iv.forEach((d,i)=>{b.push(R(x(t),70,72*.92-2,44,BLUE,'rx="3"'),T(x(t)+32,97,nm[i],{a:'middle',c:'#ffffff',z:12,b:1}),R(x(t+72),70,(d-72)*.92-2,44,PALE,'rx="3"'),T(x(t+72+(d-72)/2),89,lab[i],{a:'middle',z:12}),T(x(t+72+(d-72)/2),105,'と音量表の参照',{a:'middle',z:11,c:SUB}),P([[x(t),120],[x(t),130]],SUB,1),T(x(t)+(d*.92)/2,142,d+'クロック',{a:'middle',z:12,c:SUB}));t+=d});b.push(P([[x(894),120],[x(894),130]],SUB,1),R(24,48,12,12,BLUE,'rx="2"'),T(42,59,'3つの音量を続けて書く',{z:12,c:SUB}),R(200,48,12,12,PALE,'rx="2"'),T(218,59,'次の値の準備',{z:12,c:SUB}));
 save('timeline',872,158,'再生ルーチンの1バイト分の時間割',b)}

// ---- 図7 計算時間 ----
{const g=[['ニューラルネット',prof.net+prof.setph],['スペクトルの準備',prof.spect],['余弦変換',prof.resp],['重ね合わせ',prof.ola],['ADPCM圧縮',prof.encode]];const s=g.reduce((a,v)=>a+v[1],0);const b=[T(24,32,`計算時間の内訳（発話${speech.toFixed(1)}秒に対して${(calc/3579545).toFixed(1)}秒）`,{b:1,z:15})],mx=Math.max(...g.map(v=>v[1]));
 g.forEach(([n,v],i)=>{const y=54+i*34,w=v/mx*440;b.push(T(150,y+16,n,{a:'end'}),R(162,y,w,22,BLUE,'rx="3"'),T(170+w,y+16,`${(v/3579545).toFixed(1)}秒（${Math.round(v/calc*100)}%）`,{z:12}))});b.push(P([[162,48],[162,220]],LINE,1));
 save('cycles',760,236,'計算時間の内訳',b);console.log('内訳計',(s/calc*100).toFixed(1)+'%',g.map(v=>v[0]+(v[1]/calc*100).toFixed(1)).join(' '),'発話',speech.toFixed(2),'計算',(calc/3579545).toFixed(1))}
