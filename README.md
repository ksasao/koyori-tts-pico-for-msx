# koyori-tts-pico-for-msx

MSX-BASICの拡張命令 `CALL SAY` により日本語音声を合成する、16KB ROMカートリッジの実装です。

[Koyori-TTS Pico](https://koyori.yosbase.dev/pico/) の音声モデル（KYR4形式、996バイト）を使用し、テキスト解析、ニューラルネットワーク推論、波形合成、PSGによるPCM再生の全処理をZ80アセンブリ言語で実装しました。録音音声は含みません。

> [!NOTE]
> 本リポジトリは非公式の移植版であり、Koyori-TTSの作者による公認および保証はありません。

コナミSCC音源を使い、BASICやゲームを動かしながら声を出せる[SCC版](#scc版とゲーム)も収録しています。

## 目次

1. [仕様](#1-仕様)
2. [エミュレータでの実行](#2-エミュレータでの実行)
3. [CALL SAY 命令](#3-call-say-命令)
4. [処理方式](#4-処理方式)
5. [制限事項](#5-制限事項)
6. [ビルド](#6-ビルド)
7. [ライセンス](#7-ライセンス)

## 1. 仕様

| 項目 | 内容 |
|---|---|
| 形式 | 16KB ROMカートリッジ（4000h–7FFFh、マッパーなし） |
| 対象CPU | Z80A 3.58MHz |
| 音声出力 | 内蔵PSG、3チャンネルの音量制御によるPCM再生 |
| 標本化周波数 | 合成 約8.0kHz、出力 約16kHz（中点補間） |
| 音声モデル | Koyori-TTS Pico / F_Color、4bit量子化、重みとバイアス計1,944個 |
| 音声バッファ | 4bit ADPCM、約4KB/秒 |
| 計算時間 | 発話長の約9倍（例: 発話2.5秒に対し21.5秒） |
| 使用RAM | D000h–D96Fh、およびBASICの配列領域の末尾からCFFFhまでの空き領域（命令の実行中のみ） |
| 動作確認環境 | WebMSX 6.0.8（MSX2+） |

## 2. エミュレータでの実行

次のリンクは、ブラウザー上で動作するMSXエミュレータWebMSXを起動し、ROMとデモディスクを読み込みます。インストールは不要です。

**[WebMSXで実行する](https://webmsx.org/?ROM=https://raw.githubusercontent.com/ksasao/koyori-tts-pico-for-msx/main/dist/koyori.rom&DISK=https://raw.githubusercontent.com/ksasao/koyori-tts-pico-for-msx/main/dist/koyori.dsk)**

1. メニューの表示後、エミュレータの画面をクリックして入力を有効にします。
2. 番号を入力し、Enterキーを押します。`1`〜`3` は例文、`4` は任意の文の入力です。
3. `Thinking...` の表示中は合成処理を行っています。処理の完了後に音声が再生されます。例文1の処理時間は約21秒です。

リンクから起動できない場合は、[koyori.rom](dist/koyori.rom) と [koyori.dsk](dist/koyori.dsk) をダウンロードし、[WebMSX](https://webmsx.org/) の画面へドラッグ&ドロップします。

### SCC版とゲーム

SCC版は、セリフを事前に計算してVRAMに保存し、割り込みで再生します。命令の一覧と方式は [SCC版とゲームの解説](docs/scc.md) に示します。

- **[横スクロールアクション KOYORI RUNNER](https://webmsx.org/?ROM=https://raw.githubusercontent.com/ksasao/koyori-tts-pico-for-msx/main/dist/koyori-scc.rom&ROM_FORMAT=KonamiSCC&DISK=https://raw.githubusercontent.com/ksasao/koyori-tts-pico-for-msx/main/dist/koyori-game.dsk)**: カーソルキーで移動、スペースキーでジャンプ、ESCキーで終了します。約10秒待つとお手本プレイが始まります。起動時にセリフを計算するため、始まるまで約110秒かかります。[セリフはBASICで変更できます](docs/scc.md#51-セリフの変更)。
- **[BASICのデモ](https://webmsx.org/?ROM=https://raw.githubusercontent.com/ksasao/koyori-tts-pico-for-msx/main/dist/koyori-scc.rom&ROM_FORMAT=KonamiSCC&DISK=https://raw.githubusercontent.com/ksasao/koyori-tts-pico-for-msx/main/dist/koyori-scc.dsk)**: 最初に3つのセリフを計算します（約40秒）。

> [!IMPORTANT]
> ROMの形式は自動判別されません。手動で読み込む場合は、形式に `KonamiSCC` を指定します。WebMSXでは、ファイル名を `koyori-scc[KonamiSCC].rom` に変更しても指定できます。指定しないと声が出ません。

## 3. CALL SAY 命令

### 3.1 書式

```basic
CALL SAY(<文字列式>)
```

使用例を示します。

```basic
CALL SAY("konnichiwa, koyori pi^ko desu.")
A$="ashita, a^me ga fu^ru no?":CALL SAY(A$)
```

### 3.2 入力表記

| 表記 | 解釈 |
|---|---|
| ローマ字 | ヘボン式および訓令式。`-` は長音、同一子音の連続は促音、`n'` は撥音 |
| かな | MSXの文字コードによるひらがな、カタカナ（例: [KANA.BAS](basic/KANA.BAS)） |
| `^` | 直前のモーラをアクセント核とします。1アクセント句に1個 |
| 空白 `/` `\|` | アクセント句の境界（休止なし） |
| `,` `.` `!` `、` `。` | 休止 |
| `?` | 休止。直前の句を疑問文とします |

`^` は、元の実装における記号 `↓` に対応します。入力は発音表記とし、助詞「は」は `wa` と記述します。漢字と数字には対応していません。

### 3.3 動作

- 合成はフレーム（16ms）単位で行い、結果を音声バッファに蓄積した後に再生します。
- 音声バッファに収まらない文は休止位置で分割し、合成と再生を繰り返します。
- 合成中はCTRL+STOPにより処理を中断できます。再生中は割り込みを禁止するため、中断できません。

### 3.4 エラー

| エラー | 発生条件 |
|---|---|
| `Syntax error` | 括弧がない |
| `Type mismatch` | 引数が文字列ではない |
| `Illegal function call` | 解釈できない文字を含む、または音素数が上限（休止を含めて250）を超える |
| `Out of memory` | 空き領域が不足している |

## 4. 処理方式

![処理構成](docs/img/pipeline.svg)

主な手法は次のとおりです。詳細は [アルゴリズム解説](docs/algorithm.md) に示します。

| 処理 | 手法 |
|---|---|
| 推論 | 4bit重みとの積を入力値ごとに16要素の表とし、乗算を表引きに置き換える |
| 波形合成 | FFTの代わりに、パルス応答の重畳加算を用いる |
| 余弦変換 | 振幅を対数で表現し、乗算を加算と指数表の参照に置き換える |
| 再生 | 3チャンネルの音量の組合せで256段階を近似し、更新途中の過渡誤差を抑える組合せを選ぶ |

## 5. 制限事項

- 再生周期は命令の実行クロック数により決まります。Z80 3.58MHz以外の動作条件（MSX turbo RのR800モード、高速化改造機など）では、音高と話速が変化します。
- MSX1および実機での動作は確認していません。
- D000h–D96Fhを機械語プログラムなどで使用している場合、その内容は破壊されます。
- 再生中は割り込みを禁止するため、BASICの `TIME` は進みません。

## 6. ビルド

必要なソフトウェアはNode.jsのみです。アセンブラは `tools/` に含まれています。

```
node tools/build.mjs                                # dist/ にROMとディスクイメージを生成
node tools/build-scc.mjs                            # SCC版のROMとデモディスク
node tools/build-game.mjs                           # ゲームのディスク
node tools/simulate.mjs "konnichiwa" dist/out.wav   # シミュレータで合成し、WAVファイルに出力
node tools/figures.mjs                              # 解説用の図を生成
```

| ファイル | 内容 |
|---|---|
| `src/koyori.asm` | ROMヘッダー、CALL文の処理、合成の主ループ |
| `src/parse.asm` | ローマ字、かなの解析 |
| `src/net.asm` | ニューラルネットワーク推論 |
| `src/voice.asm` | 波形合成 |
| `src/spect.asm`、`src/lerp.asm`、`src/cossum.asm` | スペクトル計算と余弦変換（両方のROMで共用） |
| `src/pcm.asm` | ADPCM符号化、PSG再生 |
| `src/tables.asm` | モデルの重みと数表（`tools/gentab.mjs` により生成） |
| `tools/z80asm.mjs`、`tools/z80sim.mjs` | Z80アセンブラ、シミュレータ |
| `src/koyori-scc.asm`、`src/scc-make.asm`、`src/scc-play.asm` | SCC版の命令処理、波形の計算、割り込み再生 |
| `src/game.asm` | ゲーム本体（[処理の一覧](docs/scc.md#52-ソースコード)） |
| `src/game-data.asm`、`src/game-gfx.asm`、`src/game-map.asm` | ゲームの曲、絵、地形（`tools/gentab-game.mjs` により生成） |
| `basic/`、`basic-scc/`、`basic-game/` | デモプログラム |

## 7. ライセンス

適用される条件は対象ごとに異なります。詳細は [LICENSE.md](LICENSE.md) に示します。

| 対象 | 条件 |
|---|---|
| コード | [Apache License 2.0](licenses/LICENSE)（[NOTICE](NOTICE)） |
| 音声モデル、ROM内のモデル由来データ | [Koyori Model License 2.0](licenses/LICENSE-model.md) および [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| 生成音声（話者 Koyori） | [Koyori Voice Terms 1.0](licenses/speakers/koyori/NOTICE.md) |
| 文書、図 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.ja) |

- ROMを再配布する場合は、`LICENSE.md`、`NOTICE`、`licenses/` を添付する必要があります。
- 生成音声の素材集または学習用データとしての配布、声質の第三者への再提供、なりすましは禁止されています。

Voice by Koyori-TTS (Koyori)
