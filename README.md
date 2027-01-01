<div align="center">

<h1><picture><source media="(prefers-color-scheme: dark)" srcset="docs/logo-dark.svg"><img src="docs/logo.svg" alt="Dynyamic" width="460"></picture></h1>

### [🇰🇷 한국어](readme/README.ko.md) · [🇯🇵 日本語](readme/README.ja.md) · [🇨🇳 简体中文](readme/README.zh.md)

**A cat and friends live in your notch, and they look after your alarms!**

A free alarm app. Cards drop down from the top of your screen 10, 5 and 2 minutes before each alarm.

<table>
<tr>
<td align="center" width="50%"><img src="docs/mac.svg" width="150" alt="Mac"><br><b>Mac</b><br>macOS 14 or later<br>Apple silicon, Intel</td>
<td align="center" width="50%"><img src="docs/windows.svg" width="150" alt="Windows"><br><b>Windows</b><br>Windows 11<br>Intel, AMD, Arm</td>
</tr>
</table>

</div>

## Let your AI install it

If you use an AI that can run commands on your computer, such as Claude Code or Codex, copy this and paste it in.

```text
Install Dynyamic on my computer.
https://github.com/highsoul-studio/Dynyamic

- If you run in the cloud and can't use my computer's terminal, stop and tell me.
- Mac (macOS 14 or later): if xcrun --find swiftc works, clone the repository into a new folder
  and run ./install.sh. Otherwise unzip Dynyamic-<version>.zip from the latest release
  and move Dynyamic.app to /Applications.
- Windows 11: download the installer for this PC from the latest release and run it.
  Dynyamic-<version>-windows-<x64 or arm64>-setup.exe
- Before you open a downloaded file, check that its SHA-256 matches the one on GitHub.
  If it doesn't, don't open it. Tell me.
- If Dynyamic is already installed, ask me before you replace it. Never delete its settings.
- If macOS or Windows blocks it, don't turn off or get around any security feature.
  Tell me which button to press.
- When you're done, run show small and check that a card appears.
  Mac: /Applications/Dynyamic.app/Contents/MacOS/dynyamic show small
  Windows: "%LOCALAPPDATA%\Programs\Dynyamic\dynyamic.exe" show small
- Last, ask me whether to connect you to Dynyamic.
  I'll answer what the app asks when it first opens.
```

When a small card drops down from the top of your screen, you're all set!

## Download it yourself

**Mac**

1. Download `Dynyamic-<version>.zip` from [Releases](https://github.com/highsoul-studio/Dynyamic/releases) and unzip it.
2. Move `Dynyamic.app` to your **Applications** folder and open it.
3. If macOS blocks it, go to **System Settings → Privacy & Security** and click **Open Anyway**. The button only stays for about an hour after you try to open the app ([Apple's guide](https://support.apple.com/en-us/102445)).

**Windows**

1. Download the installer from [Releases](https://github.com/highsoul-studio/Dynyamic/releases). Most PCs need `Dynyamic-<version>-windows-x64-setup.exe`. Arm PCs, such as ones with Snapdragon, need `Dynyamic-<version>-windows-arm64-setup.exe`.
2. Open it and click **Install**. If you see "Windows protected your PC", click **More info**, then **Run anyway**.

You may be stopped once because the app isn't notarized by Apple or signed with a paid certificate. Please leave Gatekeeper and SmartScreen on. The app opens fine with them.

## What it does

<p align="center">
<img src="docs/cards-en.png" width="640" alt="The five-minute cards of all five friends">
</p>

<table>
<tr>
<td align="center" width="33%"><img src="docs/play/small-en.webp" width="270" alt="Small card"><br><b>10 minutes before</b><br>A small card drops down.</td>
<td align="center" width="33%"><img src="docs/play/large-en.webp" width="270" alt="Large card"><br><b>5 minutes before</b><br>A large card opens.</td>
<td align="center" width="33%"><img src="docs/play/final-en.webp" width="270" alt="Final card"><br><b>2 minutes before</b><br>The final card waits until you press a button.</td>
</tr>
</table>

- You can change the timing and the number of cards for each alarm.
- Alarms repeat every week or happen just once. Weekly alarms skip the days off you set.
- Pick a cat, a shiba, a rabbit, a bear or a duck, and choose their color, accessory and background.
- It speaks English, Korean, Japanese, and Simplified and Traditional Chinese.
- There's no account and no tracking. The app goes online only to check GitHub for a new version and download it.

<p align="center">
<img src="docs/play/dress.webp" width="820" alt="The five friends changing colors and accessories">
</p>

## How to use it

| To do this | Do this |
|---|---|
| Add an alarm | Click the remaining time in the menu bar, then **Add alarm…** |
| See the next alarm | Move the pointer to the notch |
| Be reminded again in 5 minutes | **Snooze 5 min** on the final card |
| Take back a Done | **Undo done** in the menu |
| Pause during a meeting | **Quiet** in the menu, 1 to 8 hours |
| Change or dress up your character | **Character…** in the menu |
| Turn on sound | Settings → **Cards**. Drop in your own mp3 or mp4 to use it as the alarm sound. |

On Windows, the menu is the app icon at the right end of the taskbar. At first it sits inside **^**. If your screen has no notch, move the pointer to the top center.

> **Please note.** Cards don't appear while your computer is asleep or the app is closed. Don't use it to wake you up or for anything you can't afford to miss.

## Just ask your AI

Go to Settings → **AI** and click **Connect** next to Claude Code or Codex. Then you can add and change alarms by asking.

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/play/ask-alarm.webp" width="230" alt=""><br>"Set a dentist alarm for 3 pm tomorrow"</td>
<td align="center" valign="top" width="33%"><img src="docs/play/ask-quiet.webp" width="230" alt=""><br>"Keep it quiet for two hours"</td>
<td align="center" valign="top" width="33%"><img src="docs/play/ask-santa.webp" width="230" alt=""><br>"Put a Santa hat on Kongi"</td>
</tr>
</table>

For another AI that can use a terminal, click **Copy instructions** on the same page and paste them in. A connected AI can read your alarms, and what it reads is sent to the company that makes it.

## Update or remove

- To update, go to Settings → **General** and click **Check**. If there's a new version, click **Update**. Your alarms and settings stay.
- To remove it, go to Settings → **General** and click **Remove Dynyamic**. It disconnects your AI and moves the app and its settings to the Trash.

## Source and terminal

On a Mac, you can build and install it yourself with just the Xcode command line tools (`xcode-select --install`).

```sh
git clone https://github.com/highsoul-studio/Dynyamic.git
cd Dynyamic
./install.sh
```

On Windows, you need Visual Studio 2022 (C++ tools), Swift 6.4 and Python 3. Then run `powershell -File win\build.ps1`. [CLAUDE.md](CLAUDE.md) (in Korean) explains how the app is built, and `dynyamic help` lists the terminal commands.

## Something wrong?

Tell us in [Issues](https://github.com/highsoul-studio/Dynyamic/issues). For a security problem, please use **Security → Report a vulnerability** in the repository. [CHANGELOG.md](CHANGELOG.md) lists what changed in each version.

## License

[Dynyamic License 1.0](LICENSE) © 2026 HIGHSOUL STUDIO

It's free for personal and business use. You may read the source, change it for your own use, and share the whole unmodified app for free with its license. To distribute a modified version, the characters or the artwork, or to sell or rent the app, [ask us first](https://highsoulstudio.com/contact/). The source is public, but this is not an open source license. The [LICENSE](LICENSE) text is what counts.

<sub>Mac and macOS are trademarks of Apple Inc. Windows is a trademark of the Microsoft group of companies. Dynyamic is not affiliated with either company.</sub>
