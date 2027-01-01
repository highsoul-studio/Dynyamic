<div align="center">

<h1><picture><source media="(prefers-color-scheme: dark)" srcset="../docs/logo-dark.svg"><img src="../docs/logo.svg" alt="Dynyamic" width="460"></picture></h1>

### [🇺🇸 English](../README.md) · [🇰🇷 한국어](README.ko.md) · [🇯🇵 日本語](README.ja.md)

**住在刘海里的猫咪和小伙伴们，来提醒你接下来的安排！**

一款免费的提醒应用。提醒时间前10分钟、5分钟和2分钟，卡片会从屏幕上方滑下来。

<table>
<tr>
<td align="center" width="50%"><img src="../docs/mac.svg" width="150" alt="Mac"><br><b>Mac</b><br>macOS 14 及以上<br>Apple 芯片、Intel</td>
<td align="center" width="50%"><img src="../docs/windows.svg" width="150" alt="Windows"><br><b>Windows</b><br>Windows 11<br>Intel、AMD、Arm</td>
</tr>
</table>

</div>

## 让 AI 帮你安装

如果你在用 Claude Code 或 Codex 这类能在你电脑上运行命令的 AI，把下面这段话复制给它就行。

```text
请在我的电脑上安装 Dynyamic。
https://github.com/highsoul-studio/Dynyamic

- 如果你运行在云端，用不了我电脑的终端，请停下来告诉我。
- Mac（macOS 14 及以上）：如果 xcrun --find swiftc 可用，把仓库克隆到新文件夹，
  然后运行 ./install.sh。不可用的话，解压最新 Releases 里的
  Dynyamic-<版本>.zip，把 Dynyamic.app 移到 /Applications。
- Windows 11：从最新 Releases 下载适合这台电脑的安装程序并运行。
  Dynyamic-<版本>-windows-<x64 或 arm64>-setup.exe
- 打开下载的文件之前，先核对 SHA-256 是否与 GitHub 上的一致。不一致就不要打开，并告诉我。
- 如果已经装有 Dynyamic，先问我能不能替换。不要删除设置。
- 如果被 macOS 或 Windows 拦住，不要关闭或绕过安全功能，告诉我该按哪个按钮。
- 装好后运行 show small，确认卡片会出现。
  Mac：/Applications/Dynyamic.app/Contents/MacOS/dynyamic show small
  Windows："%LOCALAPPDATA%\Programs\Dynyamic\dynyamic.exe" show small
- 最后问我要不要把你连接到 Dynyamic。应用第一次打开时问的问题由我来选。
```

看到小卡片从屏幕上方滑下来，就装好了！

## 自己下载安装

**Mac**

1. 从 [Releases](https://github.com/highsoul-studio/Dynyamic/releases) 下载 `Dynyamic-<版本>.zip` 并解压。
2. 把 `Dynyamic.app` 移到“应用程序”文件夹，然后打开。
3. 如果被 macOS 拦住，请打开“系统设置”→“隐私与安全性”，点按“仍要打开”。这个按钮只在你尝试打开应用后的大约一小时内显示（[Apple 说明](https://support.apple.com/zh-cn/102445)）。

**Windows**

1. 从 [Releases](https://github.com/highsoul-studio/Dynyamic/releases) 下载安装程序。大多数电脑用 `Dynyamic-<版本>-windows-x64-setup.exe`，骁龙等 Arm 电脑用 `Dynyamic-<版本>-windows-arm64-setup.exe`。
2. 打开文件，点“安装”。如果出现“Windows 已保护你的电脑”，请点“更多信息”，再点“仍要运行”。

这个应用没有经过 Apple 公证，也没有用付费证书签名，所以第一次可能会被拦住。请不要关闭“门禁”（Gatekeeper）和 SmartScreen，不关也能正常打开。

## 它能做什么

<p align="center">
<img src="../docs/cards-zh.png" width="640" alt="五个小伙伴的5分钟前卡片">
</p>

<table>
<tr>
<td align="center" width="33%"><img src="../docs/play/small-zh.webp" width="270" alt="小卡片"><br><b>提前10分钟</b><br>小卡片滑下来。</td>
<td align="center" width="33%"><img src="../docs/play/large-zh.webp" width="270" alt="大卡片"><br><b>提前5分钟</b><br>大卡片打开。</td>
<td align="center" width="33%"><img src="../docs/play/final-zh.webp" width="270" alt="最后的卡片"><br><b>提前2分钟</b><br>最后的卡片会一直等到你按下按钮。</td>
</tr>
</table>

- 每个提醒都可以单独设置卡片出现的时间和次数。
- 提醒可以每周重复，也可以只用一次。设好休息日，每周提醒那天也会休息。
- 角色有猫、柴犬、兔子、熊和鸭子，可以换颜色、配饰和背景。
- 支持简体中文、繁体中文、英语、韩语和日语。
- 不用注册，也不收集信息。只有在 GitHub 上检查或下载新版本时才会联网。

<p align="center">
<img src="../docs/play/dress.webp" width="820" alt="五个小伙伴在换颜色和配饰">
</p>

## 怎么用

| 想做的事 | 方法 |
|---|---|
| 添加提醒 | 点菜单栏里的剩余时间，选“添加提醒…” |
| 看下一个提醒 | 把鼠标移到刘海上 |
| 5分钟后再提醒 | 在最后的卡片上点“5 分钟后再提醒” |
| 撤销误点的完成 | 菜单里的“撤销完成” |
| 开会时先停一停 | 菜单里的“安静一会儿”，可选1到8小时 |
| 换角色、换装扮 | 菜单里的“角色…” |
| 打开声音 | “设置”→“卡片”。把自己的 mp3 或 mp4 拖进去，就能当提醒声音。 |

在 Windows 上，任务栏右端的应用图标就是菜单，一开始收在“^”里。屏幕没有刘海时，请把鼠标移到最上方中间。

> **请注意。** 电脑睡眠或应用关闭时，卡片不会出现。请不要用它当早晨的闹钟，也不要用在绝对不能错过的事情上。

## 直接跟 AI 说

在“设置”→“AI 连接”里点 Claude Code 或 Codex 旁边的“连接”，之后说一句话就能添加和修改提醒。

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-alarm.webp" width="230" alt=""><br>“明天下午3点提醒我看牙”</td>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-quiet.webp" width="230" alt=""><br>“安静两个小时”</td>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-santa.webp" width="230" alt=""><br>“给豆豆戴上圣诞帽”</td>
</tr>
</table>

如果用的是其他能使用终端的 AI，在同一页点“复制说明”，再粘贴给它。已连接的 AI 可以读取提醒内容，读到的内容会发送给提供该 AI 的公司。

## 更新和移除

- 更新：在“设置”→“通用”里点“检查”，有新版本时点“更新”。提醒和设置都会保留。
- 移除：在“设置”→“通用”里点“移除 Dynyamic”。它会断开 AI 连接，并把应用和设置移到废纸篓。

## 源码和终端

在 Mac 上，只要有 Xcode 命令行工具（`xcode-select --install`），就可以自己编译安装。

```sh
git clone https://github.com/highsoul-studio/Dynyamic.git
cd Dynyamic
./install.sh
```

在 Windows 上，需要 Visual Studio 2022（C++ 工具）、Swift 6.4 和 Python 3，然后运行 `powershell -File win\build.ps1`。应用的结构见 [CLAUDE.md](../CLAUDE.md)（韩语），终端命令见 `dynyamic help`。

## 遇到问题了？

请到 [Issues](https://github.com/highsoul-studio/Dynyamic/issues) 告诉我们。安全问题请从仓库的 **Security → Report a vulnerability** 提交。每个版本的更新内容见 [CHANGELOG.md](../CHANGELOG.md)（英文）。

## 许可证

[Dynyamic License 1.0](../LICENSE) © 2026 HIGHSOUL STUDIO

个人和公司都可以免费使用。你可以阅读源码、为自己使用而修改，也可以连同许可证一起免费分享未经修改的完整应用。如果要发布修改版、角色或图画，或者出售、出租应用，请[先征得我们同意](https://highsoulstudio.com/zh/contact/)。源码是公开的，但这不是开源许可证。具体条款以英文 [LICENSE](../LICENSE) 为准。

<sub>Mac 和 macOS 是 Apple Inc. 的商标，Windows 是 Microsoft 集团公司的商标。Dynyamic 与这两家公司没有关联。</sub>
