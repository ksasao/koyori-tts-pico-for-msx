// SPDX-License-Identifier: Apache-2.0
// node tools/build-scc.mjs  -> dist/koyori-scc.rom (コナミSCCマッパー 32KB)。先に build.mjs を実行しておく
import fs from 'node:fs';import {fileURLToPath} from 'node:url';import {generateScc} from './gentab-scc.mjs';import {assemble} from './z80asm.mjs';import {mkdsk} from './mkdsk.mjs';
const P=f=>fileURLToPath(new URL('../'+f,import.meta.url));
generateScc();
const {bytes,sym}=assemble(P('src/koyori-scc.asm')),end=sym.get('romend');
if(end>0x8000)throw Error('コードが16KBを超えました: '+(end-0x4000));
if(bytes.length!==32768)throw Error('ROMの大きさ '+bytes.length);
fs.mkdirSync(P('dist'),{recursive:true});fs.writeFileSync(P('dist/koyori-scc.rom'),bytes);
fs.writeFileSync(P('dist/koyori-scc.sym'),[...sym].map(([k,v])=>k+' '+(v&65535).toString(16).padStart(4,'0')).join('\n'));
console.log('koyori-scc.rom 使用量',end-0x4000,'/ 16384 bytes');
mkdsk('basic-scc','koyori-scc.dsk');
