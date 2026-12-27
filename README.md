# koyori-tts-pico-for-msx

MSX-BASICから `CALL SAY("...")` で日本語を喋らせる、16KBのROMカートリッジです。

[Koyori-TTS Pico](https://koyori.yosbase.dev/pico/) の**996バイトの音声モデル**をMSX（Z80 3.58MHz）で動かします。
録音は入っていません。ニューラルネットの推論から波形の生成まで、すべてZ80アセンブラで行います。

> **非公式の移植版です。** Koyori-TTSの作者による公認・保証はありません。

## ▶ すぐ試す

### [WebMSXで起動する](https://webmsx.org/?ROM=https://raw.githubusercontent.com/ksasao/koyori-tts-pico-for-msx/main/dist/koyori.rom&DISK=https://raw.githubusercontent.com/ksasao/koyori-tts-pico-for-msx/main/dist/koyori.dsk)

インストールは不要です。ブラウザー上のMSXエミュレータが、ROMとデモディスクを読み込んで起動します。

1. メニューが出たら画面をクリックし、`1` とEnterを押す
2. `Thinking...` のまま20秒ほど待つと喋る（2.5秒の発話に約21秒の計算が必要です）
3. `4` を選ぶと、ローマ字で好きな文を喋らせられる

うまく起動しないときは、[koyori.rom](dist/koyori.rom) と [koyori.dsk](dist/koyori.dsk) をダウンロードし、[WebMSX](https://webmsx.org/) の画面へドラッグ&ドロップしてください。

## 仕組み

![処理の流れ](docs/img/pipeline.svg)

掛け算命令もPCM音源もないMSXで、どう計算を減らし、どう音にするか。
**[アルゴリズムの工夫を図で解説しています](docs/algorithm.md)**。

- 4bitの重みを使い、掛け算を16要素の表引きに置き換える
- 対数で計算し、余弦変換の掛け算を足し算にする
- FFTの代わりに、声帯パルス1回分の響きを重ねる
- PSGの3つの音量を組み合わせ、書き込み途中の雑音まで考えて波形を出す

## BASICから使う

```basic
CALL SAY("konnichiwa, koyori pi^ko desu.")
A$="ashita, a^me ga fu^ru no?":CALL SAY(A$)
```

| 書き方 | 意味 |
|---|---|
| ローマ字 | ヘボン式・訓令式。`-` でのばす、子音の重なりで「っ」、`n'` で「ん」 |
| MSXのかな | ひらがな・カタカナ（日本語MSXのキーボード、または `CHR$`。例は [KANA.BAS](basic/KANA.BAS)） |
| `^` | 直前の音にアクセントの山（元サイトの `↓`）。ひと区切りに1回 |
| 空白 `/` `\|` | 間を空けない区切り |
| `,` `.` `!` `?` 、 。 | 間。`?` は疑問文 |

- 助詞は発音どおりに書きます（「は」→ `wa`）。漢字・数字は読めません。
- CTRL+STOPで計算を中断できます（再生中は不可）。
- 読めない文字や長すぎる文（約250音素超）は `Illegal function call`、空きメモリ不足は `Out of memory` になります。
- 長い文は無音の位置で区切り、計算と再生を繰り返します。
- 実行中だけ、D000h〜D96Fhと、BASICの変数領域の後ろからCFFFhまでの空き領域を使います。機械語用に確保した領域と重ねないでください。

## 制限

- 再生のタイミングはZ80 3.58MHz専用です。turbo RのR800モードや、高速化した状態では音程が変わります。
- 確認したのはWebMSX 6.0.8（MSX2+）だけです。MSX1や実機では未確認です。動作報告を歓迎します。

## ビルド

Node.jsだけで作れます。アセンブラも `tools/` に含まれています。

```
node tools/build.mjs                                # dist/ にROMとディスクを作る
node tools/simulate.mjs "konnichiwa" dist/out.wav   # シミュレータで合成してWAVにする
node tools/figures.mjs                              # 解説の図を作り直す
```

| ファイル | 内容 |
|---|---|
| `src/koyori.asm` | CALL文の処理と全体の流れ |
| `src/parse.asm` | ローマ字・かなの解析 |
| `src/net.asm` | ニューラルネットの推論 |
| `src/voice.asm` | 発声器 |
| `src/pcm.asm` | ADPCMとPSG再生 |
| `src/tables.asm` | モデルと数表（`tools/gentab.mjs` が生成） |

## ライセンス

**対象によって条件が違います。** 詳しくは [LICENSE.md](LICENSE.md) を読んでください。

| 対象 | 条件 |
|---|---|
| コード | [Apache License 2.0](licenses/LICENSE)（[NOTICE](NOTICE)） |
| 音声モデルと、ROM内のモデル由来データ | [Koyori Model License 2.0](licenses/LICENSE-model.md) + [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| 生成した音声（話者 Koyori） | [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| 解説文と図 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.ja) |

- ROMを再配布するときは、`LICENSE.md`、`NOTICE`、`licenses/` を必ず添付してください。
- 生成音声を素材集や学習用データとして配布すること、声質を第三者に再提供すること、なりすましは禁止されています。

Voice by Koyori-TTS (Koyori)
