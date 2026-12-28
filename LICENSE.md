# ライセンス

本リポジトリに適用される条件は**対象ごとに異なります**。リポジトリ全体がApache-2.0で提供されるものではありません。

| 対象 | 条件 |
|---|---|
| コード: `src/` (`tables.asm`、`tables-scc.asm` を除く)、`tools/`、`basic/`、`basic-scc/`、`basic-game/`、ROM・ディスク内のプログラム部分 | [Apache License 2.0](licenses/LICENSE) と [NOTICE](NOTICE) |
| 音声モデル: `model/koyori_kyr4.bin`、`src/tables.asm`、`src/tables-scc.asm`、`dist/koyori.rom`、`dist/koyori-scc.rom` に含まれるモデル由来のデータ | [Koyori Model License 2.0](licenses/LICENSE-model.md) と [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| このROMで生成した音声 (`dist/koyori-game.dsk` のセリフのデータを含む) | [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| 文書 `README.md`、`docs/` | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.ja) (ksasao) |
| `licenses/` 内の文書 | 各文書の権利者による。元の配布物からそのまま転載 |

## 再配布の条件

`dist/koyori.rom` と `dist/koyori-scc.rom` はモデルを含みます。ROMまたはモデルを再配布する場合 (製品への同梱、改変版の配布を含む) は、次の条件を満たす必要があります。

1. `LICENSE.md`、`NOTICE`、`licenses/` を添付すること
2. 変更した箇所と内容を明示すること
3. 受領者に対し、同じ条件の遵守と、以降の配布先への条件の継承を求めること

## 生成音声の主な条件

以下は要約です。正確な条件は[原文](licenses/speakers/koyori/NOTICE.md)によります。

- 動画・ゲームなどの完成作品には、商用を含めて使用できます。クレジット表記は任意ですが、推奨されています (例: `Voice by Koyori-TTS`)。
- 生成音声を、セリフ素材集や学習用データセットなど第三者が再利用する素材として配布・販売してはいけません。
- 生成音声をもとに、Koyoriの声質を第三者が再利用できる形で提供してはいけません。
- なりすまし、詐欺、虚偽情報の拡散を目的に使用してはいけません。

## モデルの変更点

元のモデルは Koyori-TTS Pico / F_Color (形式 KYR4、996バイト、SHA-256 `b7c6545191264cb9dbb7c52cd2c662cd1d7acb95df672f7422971034411e37a0`) です。
`model/koyori_kyr4.bin` は、公式ページのQRコードから取り出した無変更のデータです。
`src/tables.asm` とROMでは、`tools/gentab.mjs` により次の変換を行っています。

- 4bitの重みの値を保持したまま、列優先の順序に並べ替え、1個を1バイトに展開した
- 出力層のうち、8kHz出力で使用しない行 (4kHz以上の帯域と有声度の1つ) を省いた
- バイアスと量子化スケールを、固定小数点の定数や表に組み込んだ

## 出典

[Koyori-TTS Pico](https://koyori.yosbase.dev/pico/) (yossy and Koyori-TTS Pico contributors)。
教師モデルと学習データの出典は [THIRD_PARTY_NOTICES.md](licenses/THIRD_PARTY_NOTICES.md)、モデルの詳細は [MODEL_CARD.md](licenses/speakers/koyori/MODEL_CARD.md) に記載されています。
このリポジトリには元ページのjsQRとqrcode-generatorは含まれていません (原文書が参照するライセンス文のみを収録しています)。

本プロジェクトは非公式の移植版であり、Koyori-TTSの作者による公認および保証はありません。MSXは権利者の商標です。
