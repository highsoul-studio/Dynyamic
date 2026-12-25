<div align="center">

<h1><picture><source media="(prefers-color-scheme: dark)" srcset="docs/logo-dark.svg"><img src="docs/logo.svg" alt="Dynyamic" width="460"></picture></h1>

### [🇰🇷 한국어로 읽기](readme/README.ko.md) · [🇯🇵 日本語で読む](readme/README.ja.md) · [🇨🇳 简体中文阅读](readme/README.zh.md)

**A cat and friends live in your notch, and they look after your alarms!**

Dynamic, with a "nya" in the middle. That's how cats meow in Korean and Japanese.<br>
Hand-drawn friends drop out of the notch at the top of your MacBook's screen.

![The five friends on their five-minute cards](docs/cards-en.png)

**[Let an AI install it](#let-an-ai-install-it)** · [Download it yourself](#download-it-yourself)

</div>

## Three little nudges before every alarm

<p align="center">
<img src="docs/play/small-en.webp" width="300" alt="Small card: Mochi the rabbit waves"><br>
<b>10 minutes before</b><br>
A small card drops down and your friend waves hello.
</p>

<p align="center">
<img src="docs/play/large-en.webp" width="480" alt="Big card: Mochi stomps and hugs the clock"><br>
<b>5 minutes before</b><br>
A big card opens. What happens on it depends on who you picked.
</p>

<p align="center">
<img src="docs/play/final-en.webp" width="400" alt="Final card: Mochi jumps next to a ringing clock"><br>
<b>2 minutes before</b><br>
The final card shows up, and your friend jumps up and down until you press a button.<br>
Not quite ready? Press <b>Snooze 5 min</b>.
</p>

You can change the timing and the number of cards for each alarm.

## Meet the five

This is what each of them does on the five-minute card.

<table>
<tr>
<td width="38%"><img src="docs/play/cat.webp" width="260" alt="Button pushes the clock off the table"></td>
<td>

**Button** the cat

Inches the clock off the table with one paw, then acts like nothing happened.

</td>
</tr>
<tr>
<td width="38%"><img src="docs/play/dog.webp" width="260" alt="Kongi floats up with a spinning tail"></td>
<td>

**Kongi** the shiba

Spins that curly tail like a propeller and floats up.

</td>
</tr>
<tr>
<td width="38%"><img src="docs/play/rabbit.webp" width="260" alt="Mochi hugs the clock"></td>
<td>

**Mochi** the rabbit

Stomps until the clock bounces, then catches it in a hug.

</td>
</tr>
<tr>
<td width="38%"><img src="docs/play/bear.webp" width="260" alt="Bori dozes with a snot bubble"></td>
<td>

**Bori** the bear

Dozes through the ringing until the snot bubble pops.

</td>
</tr>
<tr>
<td width="38%"><img src="docs/play/duck.webp" width="260" alt="Pongi quacks at the clock"></td>
<td>

**Pongi** the duck

Quacks at the clock three times. The clock goes quiet.

</td>
</tr>
</table>

<p align="center">
<img src="docs/play/dress.webp" width="820" alt="All five change outfits every second">
</p>

You can dress them up, too! Each friend has 3 colors and 5 accessories of their own, plus 11 accessories to share and 10 backgrounds. Everyone remembers their own outfit, so putting a clover crown on Mochi leaves Button's bell collar right where it was.

## Or just ask your AI

If you use Claude Code or Codex, try saying:

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/play/ask-alarm.webp" width="230" alt="Button is delighted"><br>"Set a dentist alarm for 3 pm tomorrow"</td>
<td align="center" valign="top" width="33%"><img src="docs/play/ask-quiet.webp" width="230" alt="Bori falls asleep"><br>"Keep it quiet for two hours"</td>
<td align="center" valign="top" width="33%"><img src="docs/play/ask-santa.webp" width="230" alt="Kongi dances in a Santa hat"><br>"Put a Santa hat on Kongi"</td>
</tr>
</table>

It takes one click in Settings to connect. See [Connect your AI](#connect-your-ai).

## What else it does

- Alarms can repeat every week or happen just once. Mark a day off, and the weekly ones take that day off with you.
- It speaks English, Korean, Japanese, and Simplified and Traditional Chinese.
- Everything runs on your Mac. There's no account and no tracking. The app goes online only to check GitHub for a new version and download it. It checks on its own, once a day, only if you turn that on.

## Install

You need macOS 14 or later, on Apple silicon or Intel. If your screen has no notch, cards drop down from the top center.

### Let an AI install it

<p align="center">
<img src="docs/play/install.webp" width="240" alt="Kongi waves in a green wrap"><br>
Kongi has the green wrap on and is ready to move in!
</p>

This is the easiest way. Any AI that can run terminal commands on your Mac will do, like Claude Code or Codex.

1. Open the box below and copy everything in it.
2. Paste it to your AI and answer what it asks.
3. When a small card drops out of the notch, you're all set!

<details>
<summary>Show the setup prompt</summary>

```text
Install Dynyamic on my Mac. Repository: https://github.com/highsoul-studio/Dynyamic

1. First check that you can use the terminal on my own Mac. If you only have a cloud environment, do not install; tell me what to do.
2. Check that it runs macOS 14 or later.
3. If "xcrun --find swiftc" works, install from source: clone into a new folder, read the README, then run ./install.sh.
   If it does not, download the latest zip from Releases, unzip it and move Dynyamic.app to /Applications.
   If Dynyamic.app is already there, ask me first: both ways replace the app. Never delete its settings.
4. If macOS blocks the first launch, guide me to System Settings > Privacy & Security > Open Anyway.
   Do not turn Gatekeeper off or remove the quarantine flag for me.
5. Run /Applications/Dynyamic.app/Contents/MacOS/dynyamic show small to see that a card appears, then ask whether to connect my AI.
   When it opens for the first time, the app asks two questions: open at login, and tell me about new versions. Leave them to me.
```

</details>

### Download it yourself

1. Get `Dynyamic-<version>.zip` from [Releases](https://github.com/highsoul-studio/Dynyamic/releases) and unzip it.
2. Move `Dynyamic.app` to **Applications** and open it.
3. macOS will block it the first time, because the app isn't notarized by Apple. Go to **System Settings → Privacy & Security** and click **Open Anyway** next to Dynyamic. The button only stays for about an hour after you try to open the app ([Apple's guide](https://support.apple.com/en-us/102445)). Please leave Gatekeeper on. The app opens fine with it.
4. When text appears in the menu bar, you're all set! The first time, the app asks whether it should open when you log in and whether it should tell you about new versions. You can change your mind anytime in Settings → **General**.

Want the latest version? Go to Settings → **General** and click **Check** next to **New version**. If there's a newer one, click **Update**. The app downloads it from GitHub, swaps itself and opens again. Turn on **Tell me about new versions** and it checks once a day for you.

Your alarms and settings stay put. Before the swap, the new version has to read a copy of your alarms correctly. If it can't, or if it doesn't start, you get the old version back.

### Build it from source

You need the Xcode command line tools (`xcode-select --install`), but not the full Xcode.

```sh
git clone https://github.com/highsoul-studio/Dynyamic.git
cd Dynyamic
./install.sh
```

This builds the app, puts it at `/Applications/Dynyamic.app` and starts it. The app is built on your own Mac, so you won't see the macOS warning that the download gets. To update, run `git pull && ./install.sh` in the same folder.

### Remove it

Go to Settings → **General** and click **Remove Dynyamic**. It disconnects your AI, turns off **Open at login**, and moves the app and its settings to the Trash.

## Everyday use

<p align="center">
<img src="docs/play/peek-en.webp" width="460" alt="Next-alarm card: Kongi answers a click with hearts"><br>
Move the pointer to the notch to see how long until the next alarm.<br>
Your friend is resting there, so give them a click! They react differently each time.
</p>

- Click the remaining time in the menu bar to add an alarm, change your character or open Settings.
- The final card stays until you press **Done** or **Minimize**. If you press nothing, it turns into "missed" 10 minutes after the alarm time. You can change that in Settings → **Cards**.

<table>
<tr>
<td width="28%"><img src="docs/play/undo.webp" width="180" alt="Pongi cries"></td>
<td>

**Pressed Done by mistake?**

Choose **Undo done** in the menu.

</td>
</tr>
<tr>
<td width="28%"><img src="docs/play/quiet.webp" width="180" alt="Mochi covers both eyes"></td>
<td>

**In a meeting?**

Choose **Quiet** in the menu and pick 1 to 8 hours. You won't see a card or hear a sound until that's over.

</td>
</tr>
<tr>
<td width="28%"><img src="docs/play/sound.webp" width="180" alt="Button dances with headphones on"></td>
<td>

**Want a sound?**

It's off at first. Turn it on in Settings → **Cards** and pick one you like. Got a favorite song? Drop an mp3 or mp4 on the settings window and it's your alarm sound right away! It plays for up to a minute and stops when you close the card.

Worried you'll miss it? Turn on **Repeat the sound** on the same page, and the final card keeps playing it until you press a button.

**Want a regular Mac notification too?**

Turn on **macOS notifications** in Settings → **Cards**. Each card will also show up in Notification Center. Your Mac asks for permission the first time, so click **Allow**.

</td>
</tr>
</table>

<p align="center">
<img src="docs/play/sleep.webp" width="200" alt="Bori is fast asleep">
</p>

> **Please note:** cards don't appear while your Mac is asleep or the app isn't running. Don't use it to wake up in the morning, or for anything you really can't miss.

## Connect your AI

<p align="center">
<img src="docs/play/connect.webp" width="200" alt="Pongi quacks with headphones on">
</p>

Go to Settings → **AI** and press **Connect** next to the one you use. All it does is put one guide file in that AI's skills folder. **Disconnect** takes the file away again.

When you open a new version of the app, the guide file is updated too. If that didn't work, you'll see "Needs update". Press **Update** next to it.

| Connection | What it adds |
|---|---|
| Claude Code | `~/.claude/skills/dynyamic/SKILL.md` |
| Codex | `~/.agents/skills/dynyamic/SKILL.md` |
| Terminal command | `~/.local/bin/dynyamic` (a link) |

The app itself never sends your alarms anywhere. The AI you connect can read them, though, and what it reads goes to the company behind that AI.

Using a different AI? Press **Copy instructions** on the same screen and paste them in. Any AI that can run terminal commands will do. If Codex says its sandbox won't let it save, allow the `dynyamic` command once.

## Use it from the terminal

Connect **Terminal command** in Settings → **AI** and you can just type `dynyamic` (`~/.local/bin` must be in your PATH). Without that, `/Applications/Dynyamic.app/Contents/MacOS/dynyamic` works the same way. `dynyamic help` lists everything.

```sh
dynyamic add tomorrow 15:00 Dentist             # just once
dynyamic rec add 09:30 days=wed name=Weekly     # every Wednesday
dynyamic holiday add 12/25                      # a day off
dynyamic rec skip Weekly 12/30                  # only this alarm rests that day
dynyamic remind add 30 small                    # one more small card at 30 minutes
dynyamic quiet 2                                # quiet for 2 hours (quiet 14:00 = until 2 pm)
dynyamic undo                                   # take back the last Done
dynyamic card snooze                            # the final card, again in 5 minutes
dynyamic look who=rabbit item=carrot bg=snow    # Mochi's turn, with a carrot clip in the snow
dynyamic look dress=all item=santa              # Santa hats for everyone; who appears stays the same
dynyamic show large                             # see a card right now
dynyamic json                                   # everything it knows
```

## Something wrong?

<p align="center">
<img src="docs/play/help.webp" width="200" alt="Button cries">
</p>

Tell us in [Issues](https://github.com/highsoul-studio/Dynyamic/issues). For a security problem, please use **Security → Report a vulnerability** in the repository, so it stays private until it's fixed. [CHANGELOG.md](CHANGELOG.md) lists what changed in each version.

## Develop

```sh
./build.sh           # tests + app bundle (build/Dynyamic.app)
Tests/cli.sh         # command scenarios
./build.sh --release # zip for download (Apple silicon and Intel)
tools/cap.sh         # captures every screen in five languages and measures overlaps (build/shots)
```

There are no image files for the characters. The brush in `web/draw.js` draws them live from the plan in `web/cast.js`. To see how the app is put together or add a character, read [CLAUDE.md](CLAUDE.md) and [docs/design.md](docs/design.md) (both in Korean).

## License

[Dynyamic License 1.0](LICENSE) © 2026 HIGHSOUL STUDIO

You can read the source, but this is not an open-source license.

You're welcome to:

- use it for free, at home, at your company or for work
- read the source and modify it for your own use
- share complete, unmodified copies for free, with the license included
- post screenshots and recordings

Please don't do these without permission:

- distribute modified versions or parts of the app, including the characters and artwork
- sell it, rent it out or charge for it

Breaking the terms ends your permission to use it, and may lead to civil and criminal liability for copyright infringement.

Want to do something on that second list? Ask HIGHSOUL STUDIO first, through the [contact page](https://highsoulstudio.com/contact/).

This is only a summary. The [LICENSE](LICENSE) text is what counts.
