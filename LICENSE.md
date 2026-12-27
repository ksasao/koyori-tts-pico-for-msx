# ライセンス

このリポジトリは**対象ごとに条件が異なります**。全体が Apache-2.0 ではありません。

| 対象 | 条件 |
|---|---|
| コード: `src/` (`tables.asm` を除く)、`tools/`、`basic/`、ROM・ディスク内のプログラム部分 | [Apache License 2.0](licenses/LICENSE) と [NOTICE](NOTICE) |
| 音声モデル: `model/koyori_kyr4.bin`、`src/tables.asm` と `dist/koyori.rom` に含まれるモデル由来のデータ | [Koyori Model License 2.0](licenses/LICENSE-model.md) と [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| このROMで生成した音声 | [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| 解説 `README.md`、`docs/` | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.ja) (ksasao) |
| `licenses/` 内の文書 | 各文書の権利者による。元の配布物からそのまま転載 |

## 再配布するとき

`dist/koyori.rom` にはモデルが入っています。ROMやモデルを再配布するとき (製品への同梱や改変版を含む) は、次のことが必要です。

1. `LICENSE.md`、`NOTICE`、`licenses/` を添付する
2. 変更した箇所と内容を明示する
3. 受け取る人にも同じ条件と、次の配布先への継承を求める

## 生成音声の主な条件

正確な条件は必ず[原文](licenses/speakers/koyori/NOTICE.md)を確認してください。

- 動画・ゲームなどの完成作品には、商用を含めて使えます。クレジット表記は任意ですが推奨されています (例: `Voice by Koyori-TTS`)。
- 生成音声を、セリフ素材集や学習用データセットなど第三者が再利用する素材として配布・販売してはいけません。
- 生成音声をもとに、Koyoriの声質を第三者が再利用できるようにしてはいけません。
- なりすまし、詐欺、虚偽情報の拡散を目的に使ってはいけません。

## モデルの変更点

元のモデルは Koyori-TTS Pico / F_Color (形式 KYR4、996バイト、SHA-256 `b7c6545191264cb9dbb7c52cd2c662cd1d7acb95df672f7422971034411e37a0`) です。
`model/koyori_kyr4.bin` は、公式ページのQRコードから取り出した無変更のデータです。
`src/tables.asm` とROMでは、`tools/gentab.mjs` により次の変換をしています。

- 4bitの重みの値は変えずに、並び順を列優先にし、1個を1バイトに広げた
- 出力層のうち、8kHz出力で使わない行 (4kHz以上の帯域と有声度の1つ) を省いた
- バイアスと量子化スケールを、固定小数点の定数や表に組み込んだ

## 出典

[Koyori-TTS Pico](https://koyori.yosbase.dev/pico/) (yossy and Koyori-TTS Pico contributors)。
教師モデルと学習データの出典は [THIRD_PARTY_NOTICES.md](licenses/THIRD_PARTY_NOTICES.md)、モデルの詳細は [MODEL_CARD.md](licenses/speakers/koyori/MODEL_CARD.md) にあります。
このリポジトリには元ページのjsQRとqrcode-generatorは含まれていません (原文書が参照するライセンス文だけを残しています)。

本プロジェクトは非公式の移植版で、Koyori-TTSの作者による公認・保証はありません。MSXは権利者の商標です。
