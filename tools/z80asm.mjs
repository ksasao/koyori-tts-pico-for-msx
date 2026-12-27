// SPDX-License-Identifier: Apache-2.0
// 小さな2パスZ80アセンブラ (依存ライブラリなし)。
// 対応: 全公開命令 + IXH/IXL/IYH/IYL, ORG EQU DB DW DS ALIGN INCLUDE REPT/ENDM
import fs from 'node:fs';import path from 'node:path';
const R8={b:0,c:1,d:2,e:3,h:4,l:5,'(hl)':6,a:7}, RP={bc:0,de:1,hl:2,sp:3}, RPAF={bc:0,de:1,hl:2,af:3};
const CC={nz:0,z:1,nc:2,c:3,po:4,pe:5,p:6,m:7};
const ALU={add:0,adc:1,sub:2,sbc:3,and:4,xor:5,or:6,cp:7}, ROT={rlc:0,rrc:1,rl:2,rr:3,sla:4,sra:5,srl:7}, BIT={bit:1,res:2,set:3};
const PLAIN={nop:[0],halt:[0x76],di:[0xf3],ei:[0xfb],exx:[0xd9],rlca:[7],rrca:[15],rla:[23],rra:[31],daa:[39],cpl:[47],scf:[55],ccf:[63],ret:[0xc9],
 neg:[0xed,0x44],reti:[0xed,0x4d],retn:[0xed,0x45],rrd:[0xed,0x67],rld:[0xed,0x6f],ldi:[0xed,0xa0],cpi:[0xed,0xa1],ini:[0xed,0xa2],outi:[0xed,0xa3],
 ldd:[0xed,0xa8],cpd:[0xed,0xa9],ldir:[0xed,0xb0],cpir:[0xed,0xb1],inir:[0xed,0xb2],otir:[0xed,0xb3],lddr:[0xed,0xb8],cpdr:[0xed,0xb9]};
function split(s){const o=[];let q=null,d=0,c='';for(const ch of s){if(q){c+=ch;if(ch===q)q=null;continue}if(ch==='"'||ch==="'"){q=ch;c+=ch;continue}if(ch==='(')d++;if(ch===')')d--;if(ch===','&&!d){o.push(c.trim());c=''}else c+=ch}if(c.trim())o.push(c.trim());return o}
function strip(s){let q=null;for(let i=0;i<s.length;i++){if(q){if(s[i]===q)q=null}else if((s[i]==='"'||s[i]==="'")&&!/\baf$/i.test(s.slice(0,i)))q=s[i];else if(s[i]===';')return s.slice(0,i)}return s}
export function assemble(file){
 const lines=[];
 (function load(f){const src=fs.readFileSync(f,'utf8').split(/\r?\n/);
  const walk=(a,b)=>{for(let i=a;i<b;i++){const t=strip(src[i]);let m;
   if(m=/^\s*include\s+"(.+)"/i.exec(t))load(path.join(path.dirname(f),m[1]));
   else if(m=/^\s*rept\s+(\d+)/i.exec(t)){let e=i+1,d=1;for(;;e++){if(/^\s*rept\b/i.test(src[e]))d++;if(/^\s*endm\b/i.test(src[e])&&--d===0)break}for(let k=0;k<+m[1];k++)walk(i+1,e);i=e}
   else if(t.trim())lines.push({t,w:`${path.basename(f)}:${i+1}`})}};walk(0,src.length)})(file);
 const sym=new Map();let pass,pc,out,org0;
 const ev=(x,here=pc)=>{const js=x.replace(/"([^"]|\\")"|'([^'])'/g,(_,a,b)=>(a??b).charCodeAt(0)).replace(/%([01]+)\b/g,(_,b)=>parseInt(b,2)).replace(/\$(?![0-9a-f])/gi,here).replace(/\b([0-9][0-9a-f]*)h\b/gi,(_,h)=>parseInt(h,16)).replace(/(?<![\w.])[a-z_][\w.]*/gi,n=>{const v=sym.get(n.toLowerCase());if(v===undefined){if(pass===2)throw Error('未定義: '+n);return pass===1?'(0x4000)':0}return '('+v+')'});
  const v=Function('return ('+js+')')();if(!Number.isFinite(v))throw Error('式: '+x);return Math.trunc(v)};
 const enc=(op,a)=>{ // returns byte array
  const n8=x=>{const v=ev(x);if(pass===2&&(v<-128||v>255))throw Error('8bit範囲外 '+x+'='+v);return v&255}, n16=x=>{const v=ev(x);return [v&255,(v>>8)&255]};
  const mem=x=>x!==undefined&&/^\(.*\)$/.test(x);
  if(!a.length&&PLAIN[op])return PLAIN[op];
  // index registers -> translate to HL form
  let pre=0,disp=null;const L=a.map(x=>{const y=x.toLowerCase().replace(/\s+/g,'');let m;
   if(m=/^\((ix|iy)([+-].*)?\)$/.exec(y)){pre=m[1]==='ix'?0xdd:0xfd;if(op==='jp')return '(hl)';disp=m[2]?x.replace(/\s+/g,'').slice(3,-1):'0';return '(hl)'}
   if(m=/^(ix|iy)$/.exec(y)){pre=m[1]==='ix'?0xdd:0xfd;return 'hl'}
   if(m=/^(ix|iy)([hl])$/.exec(y)){pre=m[1]==='ix'?0xdd:0xfd;return m[2]}
   return (y in R8||y in RP||y in RPAF||y in CC||/^\((bc|de|sp|c)\)$|^af'$|^[ir]$/.test(y))?y:x});
  const b=core(op,L);if(!b)throw Error('不明な命令: '+op+' '+a.join(','));
  if(!pre)return b;
  if(disp!==null){const d=ev(disp)&255;return b[0]===0xcb?[pre,0xcb,d,b[1]]:[pre,b[0],d,...b.slice(1)]}
  return [pre,...b];
  function core(op,[x,y,z]){
   const rx=R8[x],ry=R8[y];
   if(op==='ld'){
    if(x==='a'&&y==='i')return[0xed,0x57];if(x==='a'&&y==='r')return[0xed,0x5f];if(x==='i')return[0xed,0x47];if(x==='r')return[0xed,0x4f];
    if(rx!==undefined&&ry!==undefined&&!(rx===6&&ry===6))return[0x40|rx<<3|ry];
    if(x==='sp'&&y==='hl')return[0xf9];
    if(x==='(bc)')return[2];if(x==='(de)')return[0x12];if(x==='a'&&y==='(bc)')return[10];if(x==='a'&&y==='(de)')return[0x1a];
    if(x==='a'&&mem(y))return[0x3a,...n16(y)];
    if(mem(x)&&rx===undefined){if(y==='a')return[0x32,...n16(x)];if(y==='hl')return[0x22,...n16(x)];return[0xed,0x43|RP[y]<<4,...n16(x)]}
    if(x in RP){if(mem(y)){return x==='hl'?[0x2a,...n16(y)]:[0xed,0x4b|RP[x]<<4,...n16(y)]}return[1|RP[x]<<4,...n16(y)]}
    if(rx!==undefined)return[6|rx<<3,n8(y)];return}
   if(op==='push')return[0xc5|RPAF[x]<<4];if(op==='pop')return[0xc1|RPAF[x]<<4];
   if(op==='ex'){if(x==='de')return[0xeb];if(x==='af')return[8];if(x==='(sp)')return[0xe3]}
   if(op==='inc'||op==='dec'){const k=op==='dec'?1:0;if(x in RP)return[3|RP[x]<<4|k<<3];return[4|rx<<3|k]}
   if((op==='add'||op==='adc'||op==='sbc')&&x==='hl')return op==='add'?[9|RP[y]<<4]:[0xed,(op==='adc'?0x4a:0x42)|RP[y]<<4];
   if(op in ALU){const s=y===undefined?x:y;return R8[s]!==undefined?[0x80|ALU[op]<<3|R8[s]]:[0xc6|ALU[op]<<3,n8(s)]}
   if(op in ROT)return[0xcb,ROT[op]<<3|rx];if(op in BIT)return[0xcb,BIT[op]<<6|ev(x)<<3|ry];
   if(op==='jp'){if(x==='(hl)')return[0xe9];return y===undefined?[0xc3,...n16(x)]:[0xc2|CC[x]<<3,...n16(y)]}
   if(op==='call')return y===undefined?[0xcd,...n16(x)]:[0xc4|CC[x]<<3,...n16(y)];
   if(op==='ret')return[0xc0|CC[x]<<3];if(op==='rst')return[0xc7|ev(x)];
   if(op==='jr'||op==='djnz'){const t=y??x,d=ev(t)-pc-2;if(pass===2&&(d<-128||d>127))throw Error('相対ジャンプ範囲外 '+d);return[op==='djnz'?16:y===undefined?0x18:0x20|CC[x]<<3,d&255]}
   if(op==='in')return y==='(c)'?[0xed,0x40|rx<<3]:[0xdb,n8(y)];if(op==='out')return x==='(c)'?[0xed,0x41|ry<<3]:[0xd3,n8(x)];
   if(op==='im')return[0xed,[0x46,0x56,0x5e][ev(x)]];
  }};
 for(pass=0;pass<3;pass++){pc=0;out=[];org0=null;let scope='';
  for(const {t,w} of lines){try{let s=t,m;
   if(m=/^\s*(\.?[a-z_][\w]*)\s+equ\s+(.+)$/i.exec(s)){sym.set(m[1].toLowerCase(),ev(m[2]));continue}
   if(m=/^(\.?[a-z_]\w*):?/i.exec(s)){let n=m[1].toLowerCase();if(n[0]==='.')n=scope+n;else scope=n;if(pass===2&&sym.get(n)!==pc)throw Error('位相ずれ '+n);if(pass===0&&sym.has(n))throw Error('二重定義 '+n);sym.set(n,pc);s=s.slice(m[0].length)}
   s=s.trim();if(!s)continue;m=/^(\S+)\s*(.*)$/.exec(s);const op=m[1].toLowerCase();
   const args=split(m[2].replace(/(^|[^\w.])(\.[a-z_]\w*)/gi,(_,p,l)=>p+scope+l));let b;
   if(op==='org'){const v=ev(args[0]);if(org0===null)org0=v;else while(pc<v){out.push(255);pc++}pc=v;continue}
   if(op==='align'){const n=ev(args[0]);b=Array((n-pc%n)%n).fill(255)}
   else if(op==='ds')b=Array(ev(args[0])).fill(args[1]?ev(args[1]):0);
   else if(op==='db')b=args.flatMap(x=>/^".*"$/.test(x)&&x.length!==3?[...x.slice(1,-1)].map(c=>c.charCodeAt(0)):[ev(x)&255]);
   else if(op==='dw')b=args.flatMap(x=>{const v=ev(x);return[v&255,(v>>8)&255]});
   else b=enc(op,args);
   for(const v of b)out.push(v);pc+=b.length}catch(e){throw Error(`${w}: ${e.message}\n  ${t}`)}}}
 return {bytes:Uint8Array.from(out),sym,org:org0};
}
