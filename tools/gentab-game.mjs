// SPDX-License-Identifier: Apache-2.0
// ゲームのデータ (地形、文字とスプライトの絵、曲、効果音) を src/game-data.asm にまとめる。絵と曲はこのゲームのために作ったもの
import fs from 'node:fs';
const U=f=>new URL('../'+f,import.meta.url),L=(n,f)=>Array.from({length:n},(_,i)=>f(i));
export const LINES=[ // 番号, 読み, 字幕
 [1,'こよりの ぼ^うけん。はじまるよ。','KOYORI NO BOUKEN. HAJIMARU YO!'],
 [2,'い^っしょに がんばろ^う。','ISSHO NI GANBAROU!'],
 [3,'や^った。','YATTA!'],
 [4,'いた^い。','ITAI!'],
 [5,'お^ちちゃった。','OCHICHATTA...'],
 [6,'コ^インが いっぱい。うれし^いな。','KOIN GA IPPAI. URESHII NA!'],
 [7,'は^んぶんまで きたよ。','HANBUN MADE KITA YO!'],
 [8,'ゴ^ールです。おめでと^う ございま^す。','GOAL DESU. OMEDETOU GOZAIMASU!'],
 [9,'ざんね^ん。もう いちど やってみよ^う。','ZANNEN. MOU ICHIDO YATTE MIYOU.'],
 [10,'スペ^ースキーを おしてね。','SUPEESU KII O OSHITE NE.']];
// ---- 地形: 256列 x 16行。行13が地面 ----
function level(){const m=L(16,()=>Array(256).fill(0)),E=[];const put=(x,y,s)=>[...s].forEach((c,i)=>{m[y][x+i]=+('0123456789ab'.indexOf(c))});
 for(let x=0;x<256;x++){m[13][x]=1;m[14][x]=m[15][x]=2}
 const pit=(x,n)=>{for(let i=0;i<n;i++)for(const y of [13,14,15])m[y][x+i]=0},coins=(x,y,n)=>{for(let i=0;i<n;i++)m[y][x+i*2]=4},brick=(x,y,n)=>{for(let i=0;i<n;i++)m[y][x+i]=3},cloud=(x,y,n)=>put(x,y,'6'+'7'.repeat(n)+'8'),step=(x,h,n)=>{for(let y=0;y<h;y++)brick(x,12-y,n)},spike=(x,n)=>{for(let i=0;i<n;i++)m[12][x+i]=5};
 [[6,1,2],[20,3,3],[38,0,2],[55,2,3],[74,1,2],[92,3,2],[110,0,3],[128,2,2],[146,1,3],[166,3,2],[184,0,2],[203,2,3],[224,1,2],[240,3,2]].forEach(a=>cloud(...a));
 [9,31,47,83,101,124,150,177,199,231].forEach(x=>put(x,12,'9'));
 coins(18,10,4);coins(18,8,4);step(30-2,1,2);step(36,2,2);coins(41,9,3);
 pit(48,3);coins(47,8,3);brick(56,9,6);coins(56,7,3);spike(66,2);coins(65,8,2);
 pit(76,4);brick(82-2,10,3);coins(79,8,2);step(90,1,8);step(92,2,4);coins(92,8,2);
 spike(104,3);brick(108,9,5);coins(108,7,3);pit(116,3);pit(122,3);coins(116,8,4);
 step(132,2,2);spike(136,2);step(140,2,2);coins(136,8,2);brick(148,9,4);brick(154,7,4);coins(148,5,5);
 pit(162,4);step(168,1,2);step(172,2,2);step(176,3,2);pit(180,4);coins(180,6,2);spike(190,2);brick(194,10,4);coins(194,8,2);
 pit(204,3);pit(210,3);coins(204,8,4);step(218,1,8);step(220,2,6);step(222,3,4);step(224,4,2);
 for(let y=5;y<13;y++)m[y][238]=10;m[5][239]=m[6][239]=11;
 const e=(c,t,y)=>E.push([c,t,y]);e(26,1);e(44,1);e(60,2,72);e(72,1);e(88,1);e(100,2,88);e(113,1);e(128,1);e(130,1);e(145,2,72);e(158,1);e(160,1);e(171,2,64);e(188,1);e(198,1);e(201,1);e(208,2,80);e(216,1);
 return {m,E}}
// ---- 8x8の絵。#=表の色 .=裏の色 空白=背景(空)。色は1文字=1行 ----
const SKY=5,T={
 1:[['########','########','##.###.#','#..#....','........','..#...#.','........','.#...#..'],'22266666',L(8,i=>i<4?12:6),L(8,()=>10)],
 2:[['........','..##....','..##..#.','........','.#......','.....##.','.....##.','........'],null,L(8,()=>10),L(8,()=>6)],
 3:[['########','#......#','#......#','########','####....','.###....','.###....','########'],null,L(8,()=>1),L(8,()=>8)],
 4:[['  ####  ',' ##..## ',' #.##.# ',' #.##.# ',' #.##.# ',' #.##.# ',' ##..## ','  ####  '],null,L(8,()=>10),L(8,()=>10)],
 5:[['   #    ','   #    ','  ###   ','  ###   ',' #####  ',' #####  ','####### ','########'],null,L(8,()=>14),L(8,()=>14)],
 6:[['        ','      ##','    ####','   #####','  ######',' #######',' #######','  ######'],null,L(8,()=>15),L(8,()=>15)],
 7:[['  ###   ','########','########','########','########','########','########','########'],null,L(8,()=>15),L(8,()=>15)],
 8:[['        ','##      ','####    ','#####   ','######  ','####### ','####### ','######  '],null,L(8,()=>15),L(8,()=>15)],
 9:[['   ##   ','  ####  ','  ####  ',' ###### ','######  ',' ###### ','   ##   ','   ##   '],null,[3,3,3,3,3,3,3,3],[3,3,3,3,3,3,3,3]],
 10:[['  ###   ','  ###   ','  ###   ','  ###   ','  ###   ','  ###   ','  ###   ','  ###   '],null,L(8,()=>14),L(8,()=>14)],
 11:[['####### ','########','########','####### ','########','########','####### ','###     '],null,L(8,()=>9),L(8,()=>9)]};
function tiles(m){const pairs=[[0,0]],key=new Map([['0,0',0]]),mp=m.map((r,y)=>r.map((a,x)=>{const b=r[(x+1)&255],k=a+','+b;if(!key.has(k)){key.set(k,pairs.length);pairs.push([a,b])}return 128+4*key.get(k)}));
 for(const k of ['4,0','0,4'])if(!key.has(k))throw Error(k);if(pairs.length>32)throw Error('隣り合わせの種類が多すぎます '+pairs.length);
 const pat=[],col=[];for(const [a,b] of pairs)for(let p=0;p<4;p++)for(let y=0;y<8;y++){
  const row=(T[a]?.[0][y]??'        ')+(T[b]?.[0][y]??'        '),s=row.slice(2*p,2*p+8),src=(k,i)=>T[k]?[T[k][2][y],T[k][3][y]]:null;
  let bits=0,fg=SKY,bg=SKY;const main=p<2?(a||b):(b||a);if(main&&T[main]){const [f,g]=src(main);if(!s.includes(' ')){bits=[...s].reduce((v,c)=>v*2+(c==='#'),0);fg=f;bg=g}else{bits=[...s].reduce((v,c)=>v*2+(c!==' '),0);const t=T[main][0][y];fg=t.includes('.')&&![4].includes(main)?g:f;if(main===4)bits=[...s].reduce((v,c)=>v*2+(c==='#'),0);bg=SKY}}
  pat.push(bits);col.push(fg<<4|bg)}
 while(pat.length<1024){pat.push(0);col.push(SKY<<4|SKY)}
 return {mp,pat,col,left:[...pairs.map(p=>p[0]),...Array(32-pairs.length).fill(0)],n:pairs.length,ec:128+4*key.get('0,4'),ce:128+4*key.get('4,0')}}
// ---- スプライト 16x16 (自作のうさぎロボット、スライム、とり)。1文字=1色、色ごとに1枚 ----
const RUN1=['....W..W........','....W..W........','....WW.WW.......','....WWWWW.......','...WWWWWWW......','...WWWKWWK......','...WWWKWWK......','...WWWWWWW......','....WWWWW.......','...RRRRRR.......','..WRRRRRRW......','..WRRRRRRW......','...RRRRRR.......','...WW..WW.......','..WW....WW......','..W......W......'],
 RUN2=[...RUN1.slice(0,13),'....WWWW........','.....WW.........','.....WWW........'],JUMP=['...W...W........','...W...W........',...RUN1.slice(2,9),'.W.RRRRRR.W.....','..WRRRRRRW......','...RRRRRR.......','...RRRRRR.......','..WW...WW.......','.WW...WW........','................'],
 SL1=['................','................','................','................','................','......GGGG......','....GGGGGGGG....','...GGGGGGGGGG...','..GGG..GG..GGG..','..GGG..GG..GGG..','.GGGG..GG..GGGG.','.GGGGGGGGGGGGGG.','GGGGG......GGGGG','GGGGGGGGGGGGGGGG','GGGGGGGGGGGGGGGG','.GGGGGGGGGGGGGG.'],
 SL2=['................','................','................','.....GGGGGG.....','....GGGGGGGG....','...GGGGGGGGGG...','...GG..GG..GG...','...GG..GG..GG...','...GG..GG..GG...','..GGGGGGGGGGGG..','..GGGG....GGGG..','..GGGGGGGGGGGG..','..GGGGGGGGGGGG..','..GGGGGGGGGGGG..','..GGGGGGGGGGGG..','...GGGGGGGGGG...'],
 BD1=['................','.......GG.......','......GGGG......','......GGGGG.....','...GG.GGGGG.....','..G..GGGGGGG....','.GG..GGGGGGGGG..','GGGGGGGGGGGGGGG.','..GGGGGGGGGGGGG.','....GGGGGGGGGG..','......GGGGG.....','................','................','................','................','................'],
 BD2=['................','................','................','................','...GG...........','..G..GGGGGGG....','.GG..GGGGGGGGG..','GGGGGGGGGGGGGGG.','..GGGGGGGGGGGGG.','....GGGGGGGGGG..','.....GGGGGG.....','.....GGGGG......','......GGG.......','.......G........','................','................'],
 POW=['................','.G....GG....G...','..G...GG...G....','...G......G.....','................','................','GG...G..G...GG..','GG....GG....GG..','......GG........','.....G..G.......','................','...G......G.....','..G...GG...G....','.G....GG....G...','................','................'];
const flip=a=>a.map(r=>[...r].reverse().join('')),shift=a=>a.map(r=>('..'+r).slice(0,16)),spr=(a,c)=>{const o=[];for(const h of [0,8])for(let y=0;y<16;y++){let v=0;for(let x=0;x<8;x++)v=v*2+(c.includes(a[y][h+x])?1:0);o.push(v)}return o};
const HEART=[0x00,0x6c,0xfe,0xfe,0x7c,0x38,0x10,0],COIN=[0x38,0x44,0x54,0x54,0x54,0x44,0x38,0];
// ---- 曲 (このゲームのための自作)。音名+長さ(16分音符の数)。1小節=16 ----
const N={c:0,d:2,e:4,f:5,g:7,a:9,b:11},mml=(s,q,tr=0)=>{const o=[];for(const w of s.trim().split(/\s+/)){const m=/^([a-gr])(\+?)(\d?):(\d+)$/.exec(w);if(!m)throw Error('曲 '+w);o.push(m[1]==='r'?0:1+N[m[1]]+(m[2]?1:0)+12*(+m[3]-2)+tr,+m[4]*q)}o.push(255);return o};
const chord=(a)=>a.map(([r,x,y])=>[r,x,y]).map(([r,x,y])=>`${x}:2 ${y}:2 `.repeat(4)).join(''),bass=a=>a.map(([r,,,f])=>`${r}:4 ${f}:2 ${r}:2 ${r}:4 ${f}:4 `).join('');
const C=['c3','e4','g4','g3'],G=['g2','d4','g4','d3'],A=['a2','c4','e4','e3'],F=['f2','c4','f4','c3'],prog=[C,G,A,F,C,G,F,C, F,G,C,A,F,G,C,C];
const lead=`e5:4 g5:4 c6:6 b5:2  a5:2 b5:2 g5:8 r:4  a5:4 c6:4 e6:6 d6:2  c6:4 a5:8 r:4  g5:4 e5:4 g5:4 c6:4  b5:2 a5:2 g5:8 d5:4  f5:4 a5:4 g5:4 f5:4  e5:4 c5:8 r:4
 a5:3 a5:3 c6:2 a5:4 f5:4  b5:3 b5:3 d6:2 b5:4 g5:4  c6:2 b5:2 c6:2 d6:2 e6:4 c6:4  a5:8 e5:4 a5:4  a5:3 g5:3 a5:2 c6:4 a5:4  b5:4 g5:4 a5:4 b5:4  c6:4 g5:4 e5:4 g5:4  c6:12 r:4`;
const wave=(...h)=>{const w=L(32,i=>h.reduce((s,a,k)=>s+a*Math.sin(2*Math.PI*(k+1)*i/32),0)),p=Math.max(...w.map(Math.abs));return w.map(v=>Math.round(v/p*120))};
const psg=f=>Math.round(3579545/32/f),SFX={jump:L(12,i=>[psg(330*2**(i/9)),11-(i>>1)]),coin:[...L(4,()=>[psg(988),11]),...L(14,i=>[psg(1319),12-(i>>1)])],stomp:L(9,i=>[psg(500*2**(-i/3)),13-i]),hurt:L(18,i=>[psg((i&2?180:260)*2**(-i/18)),12-(i>>2)]),goal:[523,659,784,1047,784,1047].flatMap(f=>L(6,i=>[psg(f),12-i]))};
export function generateGame(){
 const {m,E}=level(),t=tiles(m),o=['; tools/gentab-game.mjs で生成'],db=(n,a)=>{if(n)o.push(n+':');for(let i=0;i<a.length;i+=32)o.push(' db '+a.slice(i,i+32).map(v=>v&255).join(','))},dw=(n,a)=>{o.push(n+':');for(let i=0;i<a.length;i+=16)o.push(' dw '+a.slice(i,i+16).join(','))};
 const nc=m.flat().filter(v=>v===4).length;
 o.push(`CEC equ ${t.ec}`,`CCE equ ${t.ce}`,`NCOIN equ ${nc}`);
 db('LEFT',t.left);
 const e=[...E].sort((a,b)=>a[0]-b[0]);db('ENEMY',[...e.flatMap(([c,k,y])=>[c,k,y??112]),255]);
 dw('NOTES',L(61,i=>i?Math.round(3579545/32/(65.406*2**((i-1)/12)))-1:0));
 db('BGM1',mml(lead,7));db('BGM2',mml(chord(prog),7));db('BGM3',mml(bass(prog),7));
 db('WAV1',wave(1,.45,.3,.12,.1));db('WAV2',wave(1,.2,.35,0,.12,0,.05));
 for(const k in SFX)db('SE'+k.toUpperCase(),[...SFX[k].flatMap(([p,v])=>[p&255,p>>8,Math.max(0,v-2)]),255,255]);
 o.push('CAPTAB:');for(const [n] of LINES)o.push(` dw CAP${n}`);for(const [n,,c] of LINES){if(c.length>32)throw Error(c);o.push(`CAP${n}: db "${c}",0`)}
 const g=['; tools/gentab-game.mjs で生成'],o2=o.splice(0);const push=(n,a)=>db(n,a);
 push('GPAT',t.pat);push('GCOL',t.col);
 const P=[RUN1,RUN2,JUMP].map(shift),S=[];for(const a of [...P,...P.map(flip)])S.push(...spr(a,'W'),...spr(a,'RK'));for(const a of [SL1,SL2,BD1,BD2,POW])S.push(...spr(a,'G'));push('GSPR',S);push('GSYM',[...HEART,...COIN]);
 push('MAPSRC',t.mp.flat());fs.writeFileSync(U('src/game-map.asm'),g[0]+'\n'+o.splice(o.indexOf('MAPSRC:')).join('\n')+'\n');
 fs.writeFileSync(U('src/game-data.asm'),o2.join('\n')+'\n');fs.writeFileSync(U('src/game-gfx.asm'),g[0]+'\n'+o.join('\n')+'\n');
 return {pairs:t.n,coins:nc,map:m}}
