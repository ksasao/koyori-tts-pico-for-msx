// SPDX-License-Identifier: Apache-2.0
// node tools/build-game.mjs  -> dist/koyori-game.dsk (先に build.mjs と build-scc.mjs を実行しておく)
// セリフは、SCC版ROMをシミュレータで動かして事前に計算し、VRAMの内容をそのままファイルにする
import fs from 'node:fs';import {fileURLToPath} from 'node:url';import {generateGame,LINES} from './gentab-game.mjs';import {assemble} from './z80asm.mjs';import {mkdsk} from './mkdsk.mjs';import {MSX,init,make,sym as rom} from './simulate-scc.mjs';import {kana} from './simulate.mjs';
const P=f=>fileURLToPath(new URL('../'+f,import.meta.url)),g=generateGame();
const {bytes,sym}=assemble(P('src/game.asm'));const s=k=>sym.get(k);
if(s('codend')>0xa000||s('gfxend')>0xb000)throw Error('ゲームが大きすぎます '+s('codend').toString(16)+' '+s('gfxend').toString(16));
if(bytes.length!==0xc000-s('start'))throw Error('大きさ '+bytes.length);
const bin=(a,b)=>{const h=Buffer.alloc(7);h[0]=0xfe;h.writeUInt16LE(a,1);h.writeUInt16LE(a+b.length-1,3);h.writeUInt16LE(a,5);return Buffer.concat([h,b])};
const c=new MSX();init(c);for(const [n,t] of LINES){const r=make(c,kana(t),n);if(!r.ok)throw Error('セリフ '+n);if(rom.buf+r.len>s('stub'))throw Error('長すぎます '+n)}
const v=Buffer.from(c.vram.slice(0x8000,0x8000+c.rw(rom.vfree)*256));
fs.writeFileSync(P('dist/koyori-game.sym'),[...sym].map(([k,x])=>k+' '+(x&65535).toString(16).padStart(4,'0')).join('\n'));
mkdsk('basic-game','koyori-game.dsk',[['KOYORI.BIN',bin(s('start'),Buffer.from(bytes))],['KOYORI.VCE',bin(0,v)]]);
console.log('コード',s('codend')-s('start'),'声',v.length,'バイト','地形の組',g.pairs,'コイン',g.coins);
