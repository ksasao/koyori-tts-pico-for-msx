// SPDX-License-Identifier: Apache-2.0
// 指定したフォルダの *.BAS と extra の [名前,内容] を入れた720KB MSX-DOS形式ディスクイメージを作る
import fs from 'node:fs';import {fileURLToPath} from 'node:url';
const P=f=>fileURLToPath(new URL('../'+f,import.meta.url));
export function mkdsk(dir,out,extra=[]){const d=Buffer.alloc(737280);
Buffer.from([0xeb,0xfe,0x90,...Buffer.from('KOYORI  '),0,2,2,1,0,2,112,0,0xa0,5,0xf9,3,0,9,0,2,0,0,0,0xc9]).copy(d);d[0x1e]=0xc9;
const fat=Array(714+2).fill(0);fat[0]=0xff9;fat[1]=0xfff;let cl=2,e=7*512;
for(const f of [...fs.readdirSync(P(dir)).sort(),...extra]){const b=typeof f==='string'?Buffer.concat([Buffer.from(fs.readFileSync(P(dir+'/'+f),'latin1').replace(/\r?\n/g,'\r\n'),'latin1'),Buffer.from([26])]):f[1];
 const [n,x]=(typeof f==='string'?f:f[0]).toUpperCase().split('.'),n1=Math.ceil(b.length/1024);d.write(n.padEnd(8)+x.padEnd(3),e,'latin1');d.writeUInt16LE(0x5c21,e+24);d.writeUInt16LE(cl,e+26);d.writeUInt32LE(b.length,e+28);b.copy(d,(14+(cl-2)*2)*512);
 for(let i=0;i<n1;i++,cl++)fat[cl]=i===n1-1?0xfff:cl+1;e+=32}
for(let c=0;c<fat.length;c++)for(const base of [512,4*512]){const o=base+(c*3>>1);if(c&1){d[o]|=(fat[c]&15)<<4;d[o+1]=fat[c]>>4}else{d[o]=fat[c]&255;d[o+1]=d[o+1]&0xf0|fat[c]>>8}}
fs.writeFileSync(P('dist/'+out),d);console.log(out)}
