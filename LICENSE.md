# ライセンス

本リポジトリに適用される条件は**対象ごとに異なる**。リポジトリ全体がApache-2.0で提供されるものではない。

| 対象 | 条件 |
|---|---|
| コード: `src/` (`tables.asm` を除く)、`tools/`、`basic/`、ROM・ディスク内のプログラム部分 | [Apache License 2.0](licenses/LICENSE) と [NOTICE](NOTICE) |
| 音声モデル: `model/koyori_kyr4.bin`、`src/tables.asm` と `dist/koyori.rom` に含まれるモデル由来のデータ | [Koyori Model License 2.0](licenses/LICENSE-model.md) と [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| このROMで生成した音声 | [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| 文書 `README.md`、`docs/` | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.ja) (ksasao) |
| `licenses/` 内の文書 | 各文書の権利者による。元の配布物からそのまま転載 |

## 再配布の条件

`dist/koyori.rom` はモデルを含む。ROMまたはモデルを再配布する場合 (製品への同梱、改変版の配布を含む) は、次の条件を満たす必要がある。

1. `LICENSE.md`、`NOTICE`、`licenses/` を添付すること
2. 変更した箇所と内容を明示すること
3. 受領者に対し、同じ条件の遵守と、以降の配布先への条件の継承を求めること

## 生成音声の主な条件

以下は要約である。正確な条件は[原文](licenses/speakers/koyori/NOTICE.md)による。

- 動画・ゲームなどの完成作品には、商用を含めて使用できる。クレジット表記は任意であるが、推奨されている (例: `Voice by Koyori-TTS`)。
- 生成音声を、セリフ素材集や学習用データセットなど第三者が再利用する素材として配布・販売してはならない。
- 生成音声をもとに、Koyoriの声質を第三者が再利用できる形で提供してはならない。
- なりすまし、詐欺、虚偽情報の拡散を目的に使用してはならない。

## モデルの変更点

元のモデルは Koyori-TTS Pico / F_Color (形式 KYR4、996バイト、SHA-256 `b7c6545191264cb9dbb7c52cd2c662cd1d7acb95df672f7422971034411e37a0`) である。
`model/koyori_kyr4.bin` は、公式ページのQRコードから取り出した無変更のデータである。
`src/tables.asm` とROMでは、`tools/gentab.mjs` により次の変換を行っている。

- 4bitの重みの値を保持したまま、列優先の順序に並べ替え、1個を1バイトに展開した
- 出力層のうち、8kHz出力で使用しない行 (4kHz以上の帯域と有声度の1つ) を省いた
- バイアスと量子化スケールを、固定小数点の定数や表に組み込んだ

## 出典

[Koyori-TTS Pico](https://koyori.yosbase.dev/pico/) (yossy and Koyori-TTS Pico contributors)。
教師モデルと学習データの出典は [THIRD_PARTY_NOTICES.md](licenses/THIRD_PARTY_NOTICES.md)、モデルの詳細は [MODEL_CARD.md](licenses/speakers/koyori/MODEL_CARD.md) に記載されている。
このリポジトリには元ページのjsQRとqrcode-generatorは含まれない (原文書が参照するライセンス文のみを収録した)。

本プロジェクトは非公式の移植版であり、Koyori-TTSの作者による公認および保証はない。MSXは権利者の商標である。
