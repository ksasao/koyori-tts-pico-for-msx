// SPDX-License-Identifier: Apache-2.0
// 検証用Z80シミュレータ。MSXのM1ウェイト込みでサイクルを数える。
const SZP=new Uint8Array(256);for(let i=0;i<256;i++){let p=i;p^=p>>4;p^=p>>2;p^=p>>1;SZP[i]=(i&0xa8)|(i?0:64)|(p&1?0:4)}
export class Z80{
 constructor(){this.m=new Uint8Array(65536);this.r=new Uint8Array(8);this.f=0;this.alt=new Uint8Array(8);this.altf=0;this.ix=0;this.iy=0;this.sp=0xf000;this.pc=0;this.t=0;this.out=()=>{};this.inp=()=>255;this.rom=0;}
 // r: b c d e h l f? a
 rb(a){return this.m[a&65535]} wb(a,v){a&=65535;if(a>=0x4000&&a<0x8000)throw Error('ROM write '+a.toString(16)+' pc='+this.pc.toString(16));this.m[a]=v}
 rw(a){return this.rb(a)|this.rb(a+1)<<8} ww(a,v){this.wb(a,v&255);this.wb(a+1,v>>8&255)}
 get bc(){return this.r[0]<<8|this.r[1]} set bc(v){this.r[0]=v>>8;this.r[1]=v} get de(){return this.r[2]<<8|this.r[3]} set de(v){this.r[2]=v>>8;this.r[3]=v}
 get hl(){return this.r[4]<<8|this.r[5]} set hl(v){this.r[4]=v>>8;this.r[5]=v} get a(){return this.r[7]} set a(v){this.r[7]=v}
 push(v){this.sp=this.sp-2&65535;this.ww(this.sp,v)} pop(){const v=this.rw(this.sp);this.sp=this.sp+2&65535;return v}
 call(addr,ret=0xfffe){this.push(ret);this.pc=addr;const e=this.sp+2;while(!(this.pc===ret&&this.sp===e))this.step()}
 alu(o,v){let a=this.a,c=this.f&1,x;switch(o){
  case 0:case 1:c=o?c:0;x=a+v+c;this.f=(x&0xa8)|(x&255?0:64)|((a^v^x)&16)|(((a^~v)&(a^x)&128)>>5)|(x>>8);this.a=x;break;
  case 2:case 3:case 7:c=o===3?c:0;x=a-v-c;this.f=(x&0xa8)|(x&255?0:64)|((a^v^x)&16)|(((a^v)&(a^x)&128)>>5)|2|(x>>8&1);if(o!==7)this.a=x;break;
  case 4:this.a=a&v;this.f=SZP[this.a]|16;break;case 5:this.a=a^v;this.f=SZP[this.a];break;case 6:this.a=a|v;this.f=SZP[this.a]}}
 cond(y){return [!(this.f&64),this.f&64,!(this.f&1),this.f&1,!(this.f&4),this.f&4,!(this.f&128),this.f&128][y]}
 rot(y,v){let c;switch(y){case 0:c=v>>7;v=v<<1|c;break;case 1:c=v&1;v=v>>1|c<<7;break;case 2:c=v>>7;v=v<<1|this.f&1;break;case 3:c=v&1;v=v>>1|(this.f&1)<<7;break;case 4:c=v>>7;v<<=1;break;case 5:c=v&1;v=v>>1|v&128;break;case 6:c=v>>7;v=v<<1|1;break;default:c=v&1;v>>=1}v&=255;this.f=SZP[v]|c;return v}
 step(){let op=this.rb(this.pc++),pre=0;this.pc&=65535;this.t+=5;
  while(op===0xdd||op===0xfd){pre=op;op=this.rb(this.pc++);this.t+=5}
  const r=this.r,idx=()=>pre===0xdd?this.ix:this.iy,setidx=v=>{v&=65535;if(pre===0xdd)this.ix=v;else this.iy=v};
  const HL=()=>pre?idx():this.hl,sHL=v=>{if(pre)setidx(v);else this.hl=v};
  let ea=-1;const EA=()=>{if(!pre)return this.hl;if(ea<0){ea=idx()+(this.rb(this.pc++)<<24>>24)&65535;this.t+=8}return ea};
  const g=(i,raw)=>i===6?(this.t+=3,this.rb(EA())):pre&&!raw&&(i===4||i===5)?(i===4?idx()>>8:idx()&255):r[i];
  const s=(i,v,raw)=>{if(i===6){this.t+=3;this.wb(EA(),v&255)}else if(pre&&!raw&&(i===4||i===5))setidx(i===4?(v&255)<<8|idx()&255:idx()&0xff00|v&255);else r[i]=v};
  const n=()=>{this.t+=3;return this.rb(this.pc++)},nn=()=>n()|n()<<8;
  const x=op>>6,y=op>>3&7,z=op&7,p=y>>1,q=y&1;
  const rp=i=>i===0?this.bc:i===1?this.de:i===2?HL():this.sp,srp=(i,v)=>{v&=65535;if(i===0)this.bc=v;else if(i===1)this.de=v;else if(i===2)sHL(v);else this.sp=v};
  if(op===0xcb){let d=0;if(pre){EA()}const o=this.rb(this.pc++);this.t+=5;const X=o>>6,Y=o>>3&7,Z=o&7,i=pre?6:Z;let v=i===6?(this.t+=4,this.rb(EA())):r[i];
   if(X===1){v&=1<<Y;this.f=this.f&1|16|(v?v&128:68);return}v=X===0?this.rot(Y,v):X===2?v&~(1<<Y):v|1<<Y;if(i===6){this.t+=3;this.wb(EA(),v)}else r[i]=v;return}
  if(op===0xed){const o=this.rb(this.pc++);this.t+=5;const X=o>>6,Y=o>>3&7,Z=o&7,P=Y>>1;
   if(X===1){if(Z===0){this.t+=4;const v=this.inp(this.bc);if(Y!==6)r[Y]=v;this.f=SZP[v]|this.f&1}else if(Z===1){this.t+=4;this.out(r[1],Y===6?0:r[Y],this.t)}
    else if(Z===2){this.t+=7;const a=this.hl,b=[this.bc,this.de,this.hl,this.sp][P],c=this.f&1,v=Y&1?a+b+c:a-b-c;this.hl=v&65535;this.f=(v>>8&0xa8)|(v&65535?0:64)|(Y&1?((a^~b)&(a^v)&32768)>>13:((a^b)&(a^v)&32768)>>13|2)|(v>>16&1)}
    else if(Z===3){const a=nn();this.t+=6;if(Y&1){const v=this.rw(a);if(P===3)this.sp=v;else srpn(this,P,v)}else this.ww(a,[this.bc,this.de,this.hl,this.sp][P])}
    else if(Z===4){const a=this.a;this.a=0;this.alu(2,a)}else if(Z===7){if(o===0x5f)this.a=this.t&127}else if(Z===5)this.pc=this.pop();return}
   if(X===2&&Z===0){do{const v=this.rb(this.hl);this.wb(this.de,v);this.hl=this.hl+(Y&1?-1:1)&65535;this.de=this.de+(Y&1?-1:1)&65535;this.bc=this.bc-1&65535;this.t+=8;if(Y>=6&&this.bc)this.t+=15}while(Y>=6&&this.bc);this.f=this.f&0xc1|(this.bc?4:0);return}
   if(X===2&&Z===1&&!(Y&1)){let v;do{v=this.a-this.rb(this.hl)&255;this.hl=this.hl+1&65535;this.bc=this.bc-1&65535;this.t+=8;if(Y>=6&&this.bc&&v)this.t+=5}while(Y>=6&&this.bc&&v);this.f=this.f&1|(v?v&128:64)|(this.bc?4:0)|2;return}
   throw Error('ED '+o.toString(16)+' at '+this.pc.toString(16))}
  if(x===1){if(op===0x76)throw Error('halt');if(y===6)s(6,g(z,true),true);else if(z===6)s(y,g(6),true);else s(y,g(z));return}
  if(x===2){this.alu(y,g(z));return}
  if(x===0)switch(z){
   case 0:if(y===0)return;if(y===1){let v=this.a;this.a=this.alt[7];this.alt[7]=v;v=this.f;this.f=this.altf;this.altf=v;return}
    {const d=n()<<24>>24;if(y===2){this.t+=1;r[0]--;if(r[0]){this.pc=this.pc+d&65535;this.t+=5}}else if(y===3||this.cond(y-4)){this.pc=this.pc+d&65535;this.t+=5}return}
   case 1:if(q){const a=HL(),b=rp(p),v=a+b;this.f=this.f&0xc4|(v>>16)|((a^b^v)>>8&16);sHL(v);this.t+=7}else srp(p,nn());return;
   case 2:if(p<2){const a=p?this.de:this.bc;this.t+=3;if(q)this.a=this.rb(a);else this.wb(a,this.a)}else{const a=nn();if(p===2){this.t+=6;if(q)sHL(this.rw(a));else this.ww(a,HL())}else{this.t+=3;if(q)this.a=this.rb(a);else this.wb(a,this.a)}}return;
   case 3:srp(p,rp(p)+(q?-1:1));this.t+=2;return;
   case 4:case 5:{const a=g(y),v=(z===4?a+1:a-1)&255;if(y===6)this.t+=1;s(y,v);this.f=this.f&1|(v&0xa8)|(v?0:64)|(z===4?(v===128?4:0)|(v&15?0:16):(v===127?4:0)|2|((v&15)===15?16:0));return}
   case 6:s(y,n());return;
   case 7:{let a=this.a,c;if(y<4){c=y&1?a&1:a>>7;a=y===0?a<<1|c:y===1?a>>1|c<<7:y===2?a<<1|this.f&1:a>>1|(this.f&1)<<7;this.a=a;this.f=this.f&0xc4|c}else if(y===5){this.a=~a;this.f|=18}else if(y===6)this.f=this.f&0xc4|1;else if(y===7)this.f=this.f&0xc4|(this.f&1?16:1);else throw Error('daa');return}}
  switch(z){
   case 0:this.t+=1;if(this.cond(y)){this.pc=this.pop();this.t+=6}return;
   case 1:if(!q){const v=this.pop();this.t+=6;if(p===3){this.a=v>>8;this.f=v&255}else srp(p,v)}else if(p===0){this.pc=this.pop();this.t+=6}else if(p===1){for(let i=0;i<6;i++){const v=r[i];r[i]=this.alt[i];this.alt[i]=v}}else if(p===2)this.pc=HL();else{this.sp=HL();this.t+=2}return;
   case 2:{const a=nn();if(this.cond(y))this.pc=a;return}
   case 3:if(y===0)this.pc=nn();else if(y===2){const a=n();this.t+=4;this.out(a,this.a,this.t)}else if(y===3){const a=n();this.t+=4;this.a=this.inp(a)}else if(y===4){const v=this.rw(this.sp);this.ww(this.sp,HL());sHL(v);this.t+=15}else if(y===5){const v=this.de;this.de=this.hl;this.hl=v}return;
   case 4:{const a=nn();if(this.cond(y)){this.push(this.pc);this.pc=a;this.t+=7}return}
   case 5:if(!q){this.push(p===3?this.a<<8|this.f:rp(p));this.t+=7}else{const a=nn();this.push(this.pc);this.pc=a;this.t+=7}return;
   case 6:this.alu(y,n());return;
   case 7:this.push(this.pc);this.pc=y*8;this.t+=7}
 }}
function srpn(c,p,v){if(p===0)c.bc=v;else if(p===1)c.de=v;else c.hl=v}
