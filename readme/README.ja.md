<div align="center">

<h1><picture><source media="(prefers-color-scheme: dark)" srcset="../docs/logo-dark.svg"><img src="../docs/logo.svg" alt="Dynyamic" width="460"></picture></h1>

### [🇺🇸 English](../README.md) · [🇰🇷 한국어](README.ko.md) · [🇨🇳 简体中文](README.zh.md)

**ノッチに住むネコとなかまたちが、アラームをお届けします！**

アラームの10分前、5分前、2分前に、画面の上からカードが降りてくる無料のアラームアプリです。

<table>
<tr>
<td align="center" width="50%"><img src="../docs/mac.svg" width="150" alt="Mac"><br><b>Mac</b><br>macOS 14 以降<br>Apple シリコン、Intel</td>
<td align="center" width="50%"><img src="../docs/windows.svg" width="150" alt="Windows"><br><b>Windows</b><br>Windows 11<br>Intel、AMD、Arm</td>
</tr>
</table>

</div>

## AI にインストールをお願いする

Claude Code や Codex のように、自分のパソコンでコマンドを実行できる AI を使っているなら、下の文をコピーして貼り付けてください。

```text
私のパソコンにダイニャミック（Dynyamic）をインストールして。
https://github.com/highsoul-studio/Dynyamic

- クラウドで動いていて私のパソコンのターミナルを使えないなら、そこで止めて教えて。
- Mac（macOS 14 以降）：xcrun --find swiftc が通るなら、リポジトリを
  新しいフォルダに clone して ./install.sh を実行して。
  通らなければ、最新の Releases の Dynyamic-<バージョン>.zip を展開して、
  Dynyamic.app を /Applications に移して。
- Windows 11：最新の Releases から、この PC に合うインストーラーを入手して実行して。
  Dynyamic-<バージョン>-windows-<x64 か arm64>-setup.exe
- ダウンロードしたファイルは、開く前に SHA-256 が GitHub の値と同じか確認して。
  違ったら開かずに教えて。
- すでにインストールされていたら、新しいアプリに置き換えていいか先に聞いて。設定は消さないで。
- macOS や Windows にブロックされたら、保護機能を切ったり避けたりせず、
  私がどのボタンを押せばいいか教えて。
- 終わったら show small を実行して、カードが出るか確認して。
  Mac：/Applications/Dynyamic.app/Contents/MacOS/dynyamic show small
  Windows："%LOCALAPPDATA%\Programs\Dynyamic\dynyamic.exe" show small
- 最後に、あなたをダイニャミックに接続するか聞いて。
  アプリが最初に聞いてくることは私が選ぶよ。
```

画面の上から小さなカードが降りてきたら、インストール完了です！

## 自分でダウンロードする

**Mac**

1. [Releases](https://github.com/highsoul-studio/Dynyamic/releases) から `Dynyamic-<バージョン>.zip` をダウンロードして展開します。
2. `Dynyamic.app` を「アプリケーション」フォルダに移して、開きます。
3. macOS にブロックされたら、「システム設定」→「プライバシーとセキュリティ」で「このまま開く」を押してください。このボタンが出ているのは、アプリを開こうとしてから1時間ほどです（[Apple の案内](https://support.apple.com/ja-jp/102445)）。

**Windows**

1. [Releases](https://github.com/highsoul-studio/Dynyamic/releases) からインストーラーをダウンロードします。ほとんどの PC は `Dynyamic-<バージョン>-windows-x64-setup.exe`、Snapdragon などの Arm 搭載 PC は `Dynyamic-<バージョン>-windows-arm64-setup.exe` です。
2. ファイルを開いて「インストール」を押します。「Windows によって PC が保護されました」と出たら、「詳細情報」→「実行」を押してください。

Apple の公証や有料の証明書による署名を受けていないので、最初に一度ブロックされることがあります。Gatekeeper と SmartScreen はオンのままで開けます。オフにしないでください。

## こんなアプリです

<p align="center">
<img src="../docs/cards-ja.png" width="640" alt="5匹それぞれの5分前カード">
</p>

<table>
<tr>
<td align="center" width="33%"><img src="../docs/play/small-ja.webp" width="270" alt="小さなカード"><br><b>10分前</b><br>小さなカードが降りてきます。</td>
<td align="center" width="33%"><img src="../docs/play/large-ja.webp" width="270" alt="大きなカード"><br><b>5分前</b><br>大きなカードが開きます。</td>
<td align="center" width="33%"><img src="../docs/play/final-ja.webp" width="270" alt="最後のカード"><br><b>2分前</b><br>最後のカードが、ボタンを押すまで待っています。</td>
</tr>
</table>

- カードを出すタイミングと枚数は、アラームごとに決められます。
- 毎週のアラームと1回だけのアラームがあります。休みの日を決めておくと、毎週のアラームもその日はお休みします。
- キャラクターはネコ、柴犬、ウサギ、クマ、アヒルです。色、小物、背景を選んで着せ替えできます。
- 日本語、英語、韓国語、中国語（簡体字・繁体字）に対応しています。
- 会員登録はなく、情報も集めません。インターネットにつなぐのは、GitHub で新しいバージョンを確認するときとダウンロードするときだけです。

<p align="center">
<img src="../docs/play/dress.webp" width="820" alt="色と小物を着せ替える5匹">
</p>

## 使い方

| やりたいこと | 方法 |
|---|---|
| アラームを追加する | メニューバーの残り時間を押して「アラームを追加…」 |
| 次のアラームを見る | ノッチにポインタを合わせる |
| 5分後にまた知らせてもらう | 最後のカードで「5分後にもう一度」 |
| 押しまちがえた完了を戻す | メニューの「完了を取り消す」 |
| 会議のあいだ止める | メニューの「しばらく静かに」で1〜8時間を選ぶ |
| キャラクターを変える、着せ替える | メニューの「キャラクター…」 |
| 音を鳴らす | 設定 →「カード」。手持ちの mp3 や mp4 をドロップすると、アラーム音になります。 |

Windows では、タスクバー右端のアプリアイコンがメニューです。最初は「^」の中に入っています。ノッチのない画面では、上端の中央にポインタを合わせてください。

> **ご注意ください。** パソコンがスリープしているときや、アプリを終了しているときは、カードが出ません。朝の目覚ましや、絶対に逃せない用事には使わないでください。

## AI に話しかけて使う

設定 →「AI 連携」で Claude Code か Codex の「接続」を押すと、話しかけるだけでアラームを追加したり変えたりできます。

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-alarm.webp" width="230" alt=""><br>「明日の15時に歯医者のアラームを入れて」</td>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-quiet.webp" width="230" alt=""><br>「2時間だけ静かにして」</td>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-santa.webp" width="230" alt=""><br>「まめにサンタ帽をかぶせて」</td>
</tr>
</table>

ターミナルを使えるほかの AI には、同じ画面の「案内文をコピー」を押して貼り付けてください。接続した AI はアラームの内容を読めます。読んだ内容は、その AI の提供元に送られます。

## アップデートと削除

- アップデートは、設定 →「一般」の「確認」を押します。新しいバージョンがあれば「アップデート」を押してください。アラームと設定はそのまま残ります。
- 削除は、設定 →「一般」の「ダイニャミックを削除」を押します。AI の接続を解除して、アプリと設定をゴミ箱に移します。

## ソースとターミナル

Mac では、Xcode のコマンドラインツール（`xcode-select --install`）だけで、自分でビルドして入れられます。

```sh
git clone https://github.com/highsoul-studio/Dynyamic.git
cd Dynyamic
./install.sh
```

Windows では、Visual Studio 2022（C++ ツール）、Swift 6.4、Python 3 を用意して `powershell -File win\build.ps1` を実行してください。アプリの構造は [CLAUDE.md](../CLAUDE.md)（韓国語）に、ターミナルのコマンドは `dynyamic help` にあります。

## 困ったときは

[Issues](https://github.com/highsoul-studio/Dynyamic/issues) で教えてください。セキュリティの問題は、リポジトリの **Security → Report a vulnerability** から報告してください。バージョンごとの変更点は [CHANGELOG.md](../CHANGELOG.md)（英語）にあります。

## ライセンス

[Dynyamic License 1.0](../LICENSE) © 2026 HIGHSOUL STUDIO

個人でも会社でも無料で使えます。ソースを読むこと、自分で使うために手を加えること、手を加えていないアプリ全体をライセンスと一緒に無料で配ることもできます。改変版やキャラクター、絵を配布したり、アプリを販売・貸与したりするときは、[先に許可](https://highsoulstudio.com/ja/contact/)を取ってください。ソースは公開していますが、オープンソースライセンスではありません。正式な内容は英語の [LICENSE](../LICENSE) をご覧ください。

<sub>Mac と macOS は Apple Inc. の商標、Windows は Microsoft グループの商標です。ダイニャミックは両社とは関係ありません。</sub>
