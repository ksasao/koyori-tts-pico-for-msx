// SPDX-License-Identifier: Apache-2.0
// node tools/build.mjs  -> dist/koyori.rom
import fs from 'node:fs';import {fileURLToPath} from 'node:url';import {generate} from './gentab.mjs';import {assemble} from './z80asm.mjs';import {mkdsk} from './mkdsk.mjs';
const P=f=>fileURLToPath(new URL('../'+f,import.meta.url));
generate(fs.readFileSync(P('model/koyori_kyr4.bin')));
const {bytes,sym}=assemble(P('src/koyori.asm'));
if(bytes.length!==16384)throw Error('ROMが16KBを超えました: '+bytes.length);
fs.mkdirSync(P('dist'),{recursive:true});fs.writeFileSync(P('dist/koyori.rom'),bytes);
fs.writeFileSync(P('dist/koyori.sym'),[...sym].map(([k,v])=>k+' '+(v&65535).toString(16).padStart(4,'0')).join('\n'));
console.log('koyori.rom 使用量',sym.get('romend')-0x4000,'/ 16384 bytes');
mkdsk('basic','koyori.dsk');
