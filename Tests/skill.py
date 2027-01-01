"""AI 안내문(skill/SKILL.md)이 앱의 모든 기능을 다루는가: 명령·설정·소리·캐릭터가 다 적혀 있고, 표의 명령이 그대로 통한다.
Tests/cli.sh가 빈 임시 홈에서 부른다. 문제가 없으면 아무것도 찍지 않는다."""
import re, shlex, subprocess, sys

def run(*a): return subprocess.run([sys.argv[1], *a], capture_output=True, text=True, encoding="utf-8")

run("lang", "en")
text = open(sys.argv[2], encoding="utf-8").read()
code = " ".join(re.findall(r"`([^`\n]+)`", text))
usage = run("help").stdout

if len(text.split("description: ")[1].split("\n")[0]) > 1024: print("description is longer than 1024 letters; the AI apps cut or refuse it")

def missing(kind, names, where=code):
    assert names, kind
    for x in names:
        if not re.search(r"(?<![\w-])" + re.escape(x) + r"(?![\w-])", where): print(f"{kind} missing: {x}")

missing("command", sorted(set(re.findall(r"^  ([a-z]+)\b", usage, re.M))))
for l in ("ko", "ja", "zh", "zh-Hant"):   # 도움말은 다섯 언어가 같은 명령을 같은 차례로 적는다
    run("lang", l); u = run("help").stdout
    if (re.findall(r"^  ([a-z]+)\b", u, re.M), len(u.splitlines())) != (re.findall(r"^  ([a-z]+)\b", usage, re.M), len(usage.splitlines())): print(f"help differs: {l}")
run("lang", "en")
missing("setting", [l.split()[0] for l in run("set").stdout.splitlines()])
text = re.sub(r"\b([A-Z][a-z]+)01 to \1(\d\d)\b", lambda m: ", ".join(f"{m[1]}{i:02}" for i in range(1, int(m[2]) + 1)), text)   # 윈도우 안내문은 소리를 「Alarm01 to Alarm10」으로 줄여 적는다
missing("sound", run("set", "sound", "?").stderr.splitlines()[0].split("off, ")[1].split(", "), text)
missing("character", re.findall(r"^(\w+) coat=", run("look").stdout, re.M), text)

# 앱에서 누를 수 있는 것마다 명령이 있다. 앱에 새 동작을 더하면 여기서 멈추니 명령과 안내문을 함께 더한다. None은 명령이 필요 없는 것(입력 확인)
src = lambda f: open(f, encoding="utf-8").read()
acts = {
    "settings": (re.findall(r'case "(\w+)"', src("Sources/SettingsView.swift").split("func run(_ b")[1].split("\n    }\n")[0]) + re.findall(r'b\["do"\] as\? String == "(\w+)"', src("Sources/SettingsView.swift")), {
        "check": None, "save": "add 15:30 NAME", "delete": "rec rm NAME", "undo": "rec add 09:30 days=wed name=NAME", "on": "rec off NAME", "holiday": "holiday add 12/25", "reminders": "remind add 30 small", "set": "set overdue 15",
        "look": "look", "quiet": "quiet 2", "off": "off", "login": "login on", "ai": "ai add codex", "copy": "ai prompt", "show": "show small", "ring": "show small", "file": "set sound 'FILE'", "update": "update now", "open": "show releases", "uninstall": "uninstall"}),
    "card": (re.findall(r"(?:act\(|button\([^;]*?, )'(\w+)", src("web/alarm.html")) + re.findall(r"\.(poke)\(", src("web/alarm.html")), {
        "close": "card close", "fold": "card fold", "open": "card open", "snooze": "card snooze", "done": "done [15:30]", "add": "add 15:30 NAME", "settings": "show settings", "poke": "show pet"}),
    # 메뉴의 글 하나가 누를 일 하나다. 누를 수 없는 줄(None)은 알려 주기만 한다
    "menu": ([k for m in re.findall(r't\((?:r\.label == t\("report"\) \? |state\.isOff\(now\) \? )?"(\w+)"(?: : "(\w+)")?', src("Sources/main.swift").split("func menuLines")[1].split("\n    }\n")[0]) for k in m if k], {
        "quiet_title": None, "menu_next": None, "menu_off_state": None, "ok_none": None, "broken": "show settings",
        "menu_done_fixed": "done [15:30]", "menu_done_named": "done [15:30]", "menu_undo": "undo", "add": "add 15:30 NAME", "quiet": "quiet 2", "quiet_h": "quiet 2", "quiet_stop": "quiet off", "on_menu": "off", "off": "off",
        "look_menu": "show settings alarm", "menu_news": "update now", "settings": "show settings", "quit": "quit"}),
}
for where, (found, known) in acts.items():
    if set(found) != set(known): print(f"{where}: no command for {sorted(set(found) - set(known))}, gone from the app {sorted(set(known) - set(found))}")
    for c in filter(None, known.values()):
        if f"`{c}`" not in text: print(f"{where}: the guide lost {c}")
# 명령은 코드에서도 센다(도움말 한 줄에 여러 명령이 있다)
missing("command", re.findall(r'^        case "(\w+)"', src("Sources/main.swift").split("func runCLI")[1].split("\nfinal class ")[0], re.M))

table, n = text[text.index("\n|---"):text.index("\n## What the app cannot")], 0
for c in re.findall(r"`([^`]+)`", table):
    if c.split()[0] not in re.findall(r"^  ([a-z]+)\b", usage, re.M) or c == "start": continue   # start는 앱을 정말 켠다. Tests/app.sh가 본다
    a = shlex.split(c.replace("[date]", "tomorrow").replace("[15:30]", "15:30").replace("FILE", "C:/Windows/Media/chimes.wav" if sys.platform == "win32" else "/System/Library/Sounds/Glass.aiff"))
    r = run(*a); n += 1
    # 없는 알람과 지난 시각은 상관없다. 사용법이 나오거나, 상태를 타지 않는 명령이 실패하면 안내문이 틀린 것이다
    stateless = a[0] in ("set", "look", "lang", "holiday", "quiet", "login", "ai", "off", "on", "update") or a[0] == "remind" and "=" not in a[-1]
    if usage.split("\n")[0] in r.stderr or stateless and r.returncode: print(f"does not work: {c} -> {r.stderr[:90]}")
assert n > 45, f"only {n} commands found in the table"
