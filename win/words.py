#!/usr/bin/env python3
"""윈도우 앱의 resources를 만든다: words.py <나갈 폴더> <글꼴 폴더>
화면과 문구, 안내문의 원본은 맥과 같은 web/ 과 skill/SKILL.md 이다. 윈도우에서 달라지는 말만 여기서 바꾼다.
바꿀 말이 원본에 없거나 맥의 말이 남으면 멈춘다(원본을 고친 사람이 여기도 고치게)."""
import json, re, shutil, sys
from pathlib import Path

here = Path(__file__).resolve().parent.parent
out, fonts = Path(sys.argv[1]), Path(sys.argv[2])
langs = ["en", "ko", "ja", "zh", "zh-Hant"]

# 문구. 차례는 langs와 같다. + 가 붙은 것은 윈도우에만 있는 문구
WORDS = {
"lang_auto": ["Follow Windows", "윈도우 설정 따르기", "Windows に合わせる", "跟随 Windows", "跟隨 Windows"],
"menu_time": ["Show remaining time on the taskbar icon", "작업 표시줄 아이콘에 남은 시간 표시", "タスクバーのアイコンに残り時間を表示", "在任务栏图标上显示剩余时间", "在工作列圖示上顯示剩餘時間"],
"rem_empty": ["No cards (taskbar icon only)", "카드 시점 없음 (작업 표시줄 아이콘에만 표시)", "表示なし (タスクバーのアイコンのみ)", "无卡片 (仅任务栏图标)", "無卡片 (僅工作列圖示)"],
"ed_bar": ["Shown on the taskbar icon only", "작업 표시줄 아이콘에만 표시합니다", "タスクバーのアイコンにだけ表示します", "仅显示在任务栏图标上", "僅顯示在工作列圖示上"],
"move_first": ["Some files of {app} are missing. Install it again first.", "{app} 앱(Dynyamic)의 파일이 빠져 있습니다. 먼저 앱을 다시 설치해 주세요.", "{app}（Dynyamic）のファイルが足りません。先にインストールし直してください。", "{app} 缺少部分文件。请先重新安装。", "{app} 缺少部分檔案。請先重新安裝。"],
"oneoff_off": ["Alarms are done for today, so this one will not appear. You can turn them back on from the taskbar icon.", "오늘은 끝 상태라 오늘 알람은 뜨지 않습니다. 작업 표시줄 아이콘에서 다시 켤 수 있습니다.", "今日は終了になっているため、今日のアラームは出ません。タスクバーのアイコンから戻せます。", "今天已结束，今天的提醒不会显示。可通过任务栏图标重新开启。", "今天已結束，今天的提醒不會顯示。可透過工作列圖示重新開啟。"],
"note_quiet": ["Quiet until {time}, so this alarm will not appear. You can end it from the taskbar icon.", "{time}까지 조용히 하는 중이라 이 알람은 뜨지 않습니다. 작업 표시줄 아이콘에서 끝낼 수 있습니다.", "{time} まで静かにしているため、このアラームは出ません。タスクバーのアイコンから終えられます。", "安静到 {time}，此提醒不会显示。可通过任务栏图标结束。", "安靜到 {time}，此提醒不會顯示。可透過工作列圖示結束。"],
"hello_login": ["Alarms appear only while the app is running. With this on, it opens by itself when you sign in to Windows.", "앱이 켜져 있어야 알람이 뜹니다. 이 설정을 켜면 윈도우에 로그인할 때 앱도 함께 열립니다.", "アラームが出るのはアプリが動いている間だけです。オンにすると、サインインしたときに自動で開きます。", "应用运行时才会出现提醒。打开后，登录 Windows 时会自动启动。", "App 執行時才會出現提醒。打開後，登入 Windows 時會自動啟動。"],
"upd_os": ["The new version needs a newer Windows (build {v} or later)", "새 버전을 쓰려면 윈도우를 먼저 업데이트해야 합니다 (빌드 {v} 이상)", "新しいバージョンには、より新しい Windows（ビルド {v} 以降）が必要です", "新版本需要更新的 Windows（内部版本 {v} 或更高）", "新版本需要較新的 Windows（組建 {v} 或以上）"],
"snd_mac": ["Windows default sound", "윈도우 기본 소리", "Windows の標準の音", "Windows 默认声音", "Windows 預設音效"],
"banner": ["Windows notifications", "윈도우 알림", "Windows の通知", "Windows 通知", "Windows 通知"],
"banner_no": ["Windows is not allowing {app} to send notifications", "윈도우에서 {app}의 알림이 꺼져 있습니다", "Windows で{app}の通知がオフになっています", "Windows 未允许 {app} 发送通知", "Windows 未允許 {app} 傳送通知"],
"banner_set": ["Open Windows Settings", "윈도우 설정 열기", "Windows の設定を開く", "打开 Windows 设置", "打開 Windows 設定"],
"cli_banner": ["If none arrive, notifications for {app} may be turned off in Windows Settings, or Do Not Disturb may be on.", "알림이 오지 않으면 윈도우 설정에서 {app}의 알림이 꺼져 있거나 방해 금지가 켜져 있는지 확인해 주세요.", "届かないときは、Windows の設定で{app}の通知がオフになっていないか、応答不可がオンになっていないか確認してください。", "如果收不到，请检查 Windows 设置中是否关闭了 {app} 的通知，或是否开启了“请勿打扰”。", "如果收不到，請檢查 Windows 設定中是否關閉了 {app} 的通知，或是否開啟了「請勿打擾」。"],
"+login_off": ["{app} was turned off in the Windows startup list, so only you can turn it back on there. Windows Settings is open now.", "윈도우의 시작 앱 목록에서 {app} 앱(Dynyamic)이 꺼져 있어 앱이 다시 켤 수 없습니다. 방금 연 윈도우 설정에서 켜 주세요.", "Windows のスタートアップ一覧で{app}（Dynyamic）がオフになっているため、アプリからはオンにできません。開いた Windows の設定でオンにしてください。", "{app} 在 Windows 的启动应用列表中已关闭，应用无法自行打开。请在刚打开的 Windows 设置中打开。", "{app} 在 Windows 的「啟動」清單中已關閉，App 無法自行開啟。請在剛開啟的 Windows 設定中開啟。"],
"+reg_bad": ["Windows did not allow this setting to be changed ({file}).", "윈도우가 이 설정을 바꾸지 못하게 했습니다 ({file}).", "Windows がこの設定の変更を許可しませんでした ({file})。", "Windows 不允许更改此设置（{file}）。", "Windows 不允許變更此設定（{file}）。"],
"+store_ver": ["This is {v}. Microsoft Store installs new versions.", "지금은 {v}입니다. 새 버전은 Microsoft Store가 설치합니다.", "今は {v} です。新しいバージョンは Microsoft Store がインストールします。", "当前为 {v}。新版本由 Microsoft Store 安装。", "目前為 {v}。新版本由 Microsoft Store 安裝。"],
"+store_go": ["Open Store", "스토어 열기", "Store を開く", "打开 Store", "開啟 Store"],
"+hello_one": ["Hello! One quick question", "반갑습니다! 하나만 정해 주세요", "はじめまして！ひとつだけ決めてください", "你好！先决定一件事", "你好！先決定一件事"],
"+hello_one_later": ["You can change this later in Settings, under General.", "나중에 설정의 「일반」에서 언제든 바꿀 수 있습니다.", "あとから設定の「一般」で変えられます。", "以后可以在设置的“通用”里更改。", "之後可以在設定的「一般」裡更改。"],
"+no_web": ["Cards cannot be shown because Microsoft Edge WebView2 is missing. Install it from Microsoft, then open {app} again.", "Microsoft Edge WebView2가 없어 카드를 띄울 수 없습니다. 마이크로소프트에서 받아 설치한 뒤 {app} 앱을 다시 열어 주세요.", "Microsoft Edge WebView2 がないため、カードを表示できません。Microsoft からインストールして、{app}を開き直してください。", "缺少 Microsoft Edge WebView2，无法显示卡片。请从 Microsoft 安装后重新打开 {app}。", "缺少 Microsoft Edge WebView2，無法顯示卡片。請從 Microsoft 安裝後重新打開 {app}。"],
}
# 글 가운데 몇 마디만 다른 것: (열쇠, 맥의 말, 윈도우의 말)
PART = {
"en": [("uninstall_info", "the Trash", "the Recycle Bin"), ("ai_prompt", "This Mac has", "This PC has"),
       ("cli_usage", "remaining time in the menu bar", "remaining time on the taskbar icon"), ("cli_usage", "|mac|Glass|Ping|", "|mac|Alarm01|chimes|"), ("cli_usage", "mac: the Mac alert sound", "mac: the Windows default sound"),
       ("cli_usage", "send each card to macOS notifications", "send each card to Windows notifications"), ("cli_usage", "in the notch", "at the top of the screen"), ("cli_usage", "the macOS notification settings", "the Windows notification settings")],
"ko": [("ai_prompt", "이 Mac에는", "이 PC에는"),
       ("cli_usage", "메뉴 막대에 남은 시간", "작업 표시줄 아이콘에 남은 시간"), ("cli_usage", "|mac|Glass|Ping|", "|mac|Alarm01|chimes|"), ("cli_usage", "mac은 맥 기본 경고음", "mac은 윈도우 기본 소리"),
       ("cli_usage", "macOS 알림도", "윈도우 알림도"), ("cli_usage", "노치에 다음 알람", "화면 위쪽에 다음 알람"), ("cli_usage", "이 앱의 macOS 알림 설정", "이 앱의 윈도우 알림 설정")],
"ja": [("ai_prompt", "この Mac には", "この PC には"),
       ("cli_usage", "メニューバーに残り時間", "タスクバーのアイコンに残り時間"), ("cli_usage", "|mac|Glass|Ping|", "|mac|Alarm01|chimes|"), ("cli_usage", "mac は Mac の通知音", "mac は Windows の標準の音"),
       ("cli_usage", "macOS の通知も", "Windows の通知も"), ("cli_usage", "ノッチに次のアラーム", "画面の上に次のアラーム"), ("cli_usage", "macOS 通知設定", "Windows 通知設定")],
"zh": [("uninstall_info", "废纸篓", "回收站"), ("ai_prompt", "这台 Mac 上", "这台电脑上"),
       ("cli_usage", "菜单栏剩余时间", "任务栏图标上的剩余时间"), ("cli_usage", "|mac|Glass|Ping|", "|mac|Alarm01|chimes|"), ("cli_usage", "mac 为 Mac 默认提示音", "mac 为 Windows 默认声音"),
       ("cli_usage", "发送 macOS 通知", "发送 Windows 通知"), ("cli_usage", "在刘海处显示", "在屏幕上方显示"), ("cli_usage", "macOS 通知设置", "Windows 通知设置")],
"zh-Hant": [("uninstall_info", "垃圾桶", "資源回收筒"), ("ai_copy", "拷貝", "複製"), ("ai_copied", "拷貝", "複製"), ("ai_prompt", "這台 Mac 上", "這台電腦上"),
       ("cli_usage", "選單列剩餘時間", "工作列圖示上的剩餘時間"), ("cli_usage", "|mac|Glass|Ping|", "|mac|Alarm01|chimes|"), ("cli_usage", "mac 為 Mac 預設提示聲", "mac 為 Windows 預設音效"),
       ("cli_usage", "傳送 macOS 通知", "傳送 Windows 通知"), ("cli_usage", "在瀏海處顯示", "在螢幕上方顯示"), ("cli_usage", "macOS 通知設定", "Windows 通知設定")],
}
# AI에게 주는 안내문. 맥의 알람 앱 하나를 가리키는 말이 여럿이라 한 줄씩 바꾼다
SKILL = [
("the notch alarm app on this Mac", "the alarm app on this PC"),
("allowed-tools: Bash({cmd} *)", "allowed-tools: Bash({cmd} *), PowerShell({cmd} *)"),
("opens cards from the notch", "opens cards at the top of the screen"),
("(the alert sound of the Mac) · `set sound Glass`, or Basso, Blow, Bottle, Frog, Funk, Hero, Morse, Ping, Pop, Purr, Sosumi, Submarine, Tink.", "(the default sound of Windows) · `set sound chimes`, or chord, ding, notify, tada, Alarm01 to Alarm10, Ring01 to Ring10."),
("Every card as a macOS notification too", "Every card as a Windows notification too"),
("macOS may ask on the screen whether to allow it, and only the user can answer · the macOS settings for it:", "If none arrive, they may be off for this app in Windows Settings, and only the user can turn them on there · those settings:"),
("Time left shown in the menu bar", "Time left shown on the taskbar icon when the pointer is over it"),
("(same as the Mac)", "(same as Windows)"),
("The coming alarms in the notch", "The coming alarms at the top of the screen"),
("after a restart of the Mac", "after a restart of the PC"),
("Remove the app from the Mac", "Remove the app from the PC"),
("Open the app when the Mac starts", "Open the app when the user signs in to Windows"),
("only a file on this Mac", "only a file on this PC"),
("apart from the Mac's", "apart from the PC's"),
('"Operation not permitted":', '"Operation not permitted" or "Access is denied":'),
]
MAC = re.compile(r"Trash|废纸篓|垃圾桶|macOS|\bMac\b|맥|노치|메뉴 막대|응용 프로그램|\bnotch|menu bar|Glass\b|ノッチ|メニューバー|刘海|菜单栏|瀏海|選單列|拷貝|アプリケーションフォルダ|应用程序|應用程式")

def swap(text, a, b, where):
    if text.count(a) != 1: sys.exit(f"{where}: 「{a}」 {text.count(a)}번")
    return text.replace(a, b)

d = json.loads((here / "web/strings.json").read_text("utf8"))
for i, l in enumerate(langs):
    s = d[l]
    for k, v in WORDS.items():
        new, k = k[0] == "+", k.lstrip("+")
        if (k in s) == new: sys.exit(f"strings.json {l}: {k}")
        s[k] = v[i]
    for k, a, b in PART[l]: s[k] = swap(s[k], a, b, f"{l} {k}")
bad = [f"{l} {k}: {m[0]}" for l in langs for k, v in d[l].items() if (m := MAC.search(v.replace("|mac|", "").replace("mac:", "")))]
if "--list" in sys.argv: print("\n".join(bad)); sys.exit()
if bad: sys.exit("맥의 말이 남았다\n" + "\n".join(bad))

def drop(text, word):   # 투때는 맥에만 있다
    return "\n".join(l for l in text.split("\n") if word not in l)

for l in langs: d[l]["cli_usage"] = drop(d[l]["cli_usage"], "TOODDAE")
guide = drop((here / "skill/SKILL.md").read_text("utf8"), "TOODDAE")
for a, b in SKILL: guide = swap(guide, a, b, "SKILL.md")
if m := MAC.search(guide.replace("sound mac", "")): sys.exit(f"SKILL.md에 맥의 말이 남았다: {guide[max(0, m.start() - 40):m.end() + 40]}")

if out.exists(): shutil.rmtree(out)
shutil.copytree(here / "web", out / "web", ignore=shutil.ignore_patterns(".*", "strings.json"))
(out / "web/strings.json").write_text(json.dumps(d, ensure_ascii=False, indent=1), "utf8", newline="\n")
(out / "SKILL.md").write_text(guide, "utf8", newline="\n")
shutil.copy(here / "LICENSE", out / "LICENSE.txt")
# 글꼴: 윈도우에는 네 언어가 한 모양인 고딕체가 없어 함께 넣는다
(out / "web/fonts").mkdir()
face = "<style>"
for x in ["KR", "JP", "SC", "TC"]:
    shutil.copy(fonts / f"NotoSans{x}.ttf", out / "web/fonts")
    face += f'\n@font-face{{font-family:"Noto Sans {x}";src:url(fonts/NotoSans{x}.ttf);font-weight:100 900}}'
shutil.copy(fonts / "OFL.txt", out / "web/fonts")
for f in ["alarm.html", "settings.html"]:
    p = out / "web" / f
    p.write_text(swap(swap(p.read_text("utf8"), "script-src 'unsafe-inline' file:", "script-src 'unsafe-inline' file:; font-src file:", f), "<style>", face, f), "utf8", newline="\n")
