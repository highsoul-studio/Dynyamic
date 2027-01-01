"""진짜 윈도우 앱을 빈 임시 홈에서 켜고 눌러 본다. 맥의 Tests/settings.sh와 Tests/app.sh가 하는 일을 윈도우에서 한다.
사용(윈도우에서): python Tests/win.py <앱 폴더> <그림을 둘 폴더> [settings card alarm tray update look leave setup store package zone]   인자가 없으면 package만 빼고 모두, 차례로
화면은 WebView2의 디버그 문으로 읽고, 카드와 메뉴는 진짜 마우스로 누른다. 도는 동안 마우스를 만지지 않는다."""
import base64, concurrent.futures, ctypes, datetime, hashlib, json, os, re, shutil, socket, struct, subprocess, sys, tempfile, threading, time, urllib.request, wave, zipfile
from ctypes import wintypes as W
from pathlib import Path

app, shots = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(); shots.mkdir(parents=True, exist_ok=True)
u32 = ctypes.WinDLL("user32"); u32.SetProcessDPIAware()
S = json.loads((app / "resources/web/strings.json").read_text(encoding="utf-8"))["ko"]
n = bad = 0


def check(ok, what):
    global n, bad
    n += 1
    if not ok: bad += 1; print("NG ", what, flush=True)


def until(f, sec=5, every=0.1):
    sec *= 3     # 컴퓨터가 바쁘면 앱도 늦다. 되면 바로 나오므로 길게 잡아도 느려지지 않는다
    end = time.time() + sec
    while time.time() < end:
        v = f()
        if v: return v
        time.sleep(every)
    return f()


class Page:
    """디버그 문으로 화면 하나에 말을 건다"""
    def __init__(self, url):
        host, path = url[5:].split("/", 1); h, p = host.split(":")
        self.s = socket.create_connection((h, int(p)), 10); self.id = 0; self.b = b""
        self.s.sendall(f"GET /{path} HTTP/1.1\r\nHost: {host}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: {base64.b64encode(os.urandom(16)).decode()}\r\nSec-WebSocket-Version: 13\r\n\r\n".encode())
        while b"\r\n\r\n" not in self.b: self.b += self.s.recv(4096)
        self.b = self.b.split(b"\r\n\r\n", 1)[1]
    def take(self, k):
        while len(self.b) < k:
            d = self.s.recv(65536)
            if not d: raise ConnectionError("화면이 닫힘")
            self.b += d
        r, self.b = self.b[:k], self.b[k:]
        return r
    def call(self, method, **params):
        self.id += 1; d = json.dumps({"id": self.id, "method": method, "params": params}).encode(); m = os.urandom(4)
        self.s.sendall(b"\x81" + (struct.pack("!BH", 0xFE, len(d)) if 125 < len(d) < 65536 else struct.pack("!BQ", 0xFF, len(d)) if len(d) > 125 else bytes([0x80 | len(d)])) + m + bytes(c ^ m[i % 4] for i, c in enumerate(d)))
        while True:
            out = b""
            while True:
                a, k = self.take(2); k &= 127
                if k == 126: k = struct.unpack("!H", self.take(2))[0]
                elif k == 127: k = struct.unpack("!Q", self.take(8))[0]
                out += self.take(k)
                if a & 128: break
            r = json.loads(out)
            if r.get("id") == self.id: return r.get("result", r)
    def js(self, code):
        r = self.call("Runtime.evaluate", expression="(()=>{" + code + "})()", returnByValue=True, awaitPromise=True)
        if "exceptionDetails" in r: check(False, f"JS {code[:80]}: {r['exceptionDetails'].get('exception', {}).get('description', '')[:160]}")
        return r.get("result", {}).get("value")
    def tap(self, a, pause=0.15):
        ok = until(lambda: self.js(f"""const h=webkit.messageHandlers.app; if(h&&!h.w){{const p=h.postMessage; h.n=0; h.w=1; h.postMessage=async m=>{{h.n++; try{{return await p(m)}}finally{{h.n--}}}}}}
            const b=document.querySelector('[data-a="{a}"]'); if(!b||b.disabled)return false; if(b.dataset.r!=null){{b.dispatchEvent(new PointerEvent('pointerdown',{{bubbles:true}}));dispatchEvent(new PointerEvent('pointerup'))}}else b.click(); return true"""), 8)
        check(ok, f"누를 수 없다: {a}"); time.sleep(pause)
        if not a.startswith(("upd", "bye")): until(lambda: self.js("return !webkit.messageHandlers.app?.n"), 15)     # 컴퓨터가 바빠도 앱이 답한 뒤에 본다. 업데이트와 지우기는 앱이 꺼지므로 기다리지 않는다
    def put(self, c, v):
        self.js(f"""const e=document.querySelector('[data-c="{c}"]'); e.focus(); e.value={json.dumps(v)}; e.dispatchEvent(new Event('input',{{bubbles:true}}))"""); time.sleep(0.1)
    def pick(self, k, v): self.tap("pop:" + k); self.tap("take:" + v)
    def text(self, q): return self.js(f"return document.querySelector('{q}')?.innerText || ''")
    def shot(self, name): (shots / (name + ".png")).write_bytes(base64.b64decode(self.call("Page.captureScreenshot", format="png")["data"]))


class Dyn:
    """임시 홈 하나와 그 안에서 도는 앱"""
    def __init__(self, name, port, at=app, feed=None, **more):
        self.at, self.port = at, port; self.home = Path(tempfile.mkdtemp(prefix=f"dynyamic-win-{name}-")); self.dir = self.home / "AppData/Local/Dynyamic"; self.dir.mkdir(parents=True)
        (self.dir / "settings.json").write_text(json.dumps({"lang": "ko", "sound": "off", "news": False, **more}), encoding="utf-8")
        self.env = {**os.environ, "DYNYAMIC_HOME": str(self.home), "WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS": f"--remote-debugging-port={port} --remote-allow-origins=*"}
        if feed: self.env["DYNYAMIC_FEED"] = feed.as_uri()
    def run(self):
        self.log = open(self.home / "log.txt", "ab")
        self.p = subprocess.Popen([self.at / "DynyamicApp.exe"], env=self.env, stdout=self.log, stderr=self.log)
        check(until(lambda: self.q("json")[1].find('"app_running" : true') > 0, 15, 0.3), "앱이 켜지지 않는다: " + self.said()[-300:])
    def q(self, *a):
        try: r = subprocess.run([self.at / "dynyamic.exe", *a], env=self.env, capture_output=True, encoding="utf-8", timeout=120)
        except FileNotFoundError: return -1, ""      # 앱을 바꾸는 짧은 사이에는 없다
        return r.returncode, r.stdout + r.stderr
    def ask(self, *a):
        """앱에 시키고, 하지 못했으면 걸린 시간과 앱의 말까지 적는다"""
        b = time.time(); c, o = self.q(*a); check(c == 0, f"{' '.join(a)}: {c} {time.time() - b:.1f}초 {o} {self.said()[-300:]}")
    def file(self): return json.loads((self.dir / "settings.json").read_text(encoding="utf-8"))
    def day(self):
        try: return json.loads((self.dir / "today.json").read_text(encoding="utf-8"))
        except (OSError, ValueError): return {}
    def said(self): f = self.dir / "alarm.log"; return f.read_text(encoding="utf-8", errors="replace") if f.exists() else ""
    def page(self, name):
        def find():
            try: v = json.load(urllib.request.urlopen(f"http://127.0.0.1:{self.port}/json", timeout=3))
            except OSError: return None
            return next((t["webSocketDebuggerUrl"] for t in v if name in t["url"]), None)
        url = until(find, 15, 0.3); check(url, f"화면이 없다: {name} {'' if url else self.why()}")
        return Page(url)
    def why(self):
        """화면이 없을 때 어디까지 됐는지: 포트의 화면, 앱의 창, 그리는 프로세스, 앱이 남긴 말"""
        try: v = [t["url"][-40:] for t in json.load(urllib.request.urlopen(f"http://127.0.0.1:{self.port}/json", timeout=3))]
        except OSError as e: v = str(e)
        w = subprocess.run(["powershell", "-NoProfile", "-Command", "Get-CimInstance Win32_Process -Filter \"Name='msedgewebview2.exe'\" | ? { $_.CommandLine -match 'Dynyamic' -and $_.CommandLine -notmatch '--type=' } | % { \"$($_.ProcessId)<$($_.ParentProcessId) $($_.CreationDate.ToString('HH:mm:ss')) $([regex]::Match($_.CommandLine,'debugging-port=[0-9]+').Value)\" }"], capture_output=True, encoding="utf-8", errors="replace").stdout.split("\n")
        return f"{time.strftime('%H:%M:%S')} 앱 {self.p.pid} 끝 {self.p.poll()} 화면 {v} 설정 창 {[(u32.IsWindowVisible(h)) for h in windows('DynyamicSettings')]} 카드 {len(windows('DynyamicCard'))} 그리는 것 {w} {self.said()[-400:]}"
    def end(self):
        c, o = self.q("quit"); check(c == 0, "quit " + o)
        try: self.p.wait(8)
        except subprocess.TimeoutExpired: check(False, "끄지 않는다"); self.p.kill()
        self.log.close(); self.q("command", "off"); time.sleep(0.5); shutil.rmtree(self.home, ignore_errors=True)


def windows(cls, pid=None):
    out = []
    @ctypes.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
    def each(h, _):
        b = ctypes.create_unicode_buffer(256); u32.GetClassNameW(h, b, 256); p = W.DWORD(); u32.GetWindowThreadProcessId(h, ctypes.byref(p))
        if (b.value == cls or cls.endswith("*") and b.value.startswith(cls[:-1])) and (pid is None or p.value == pid): out.append(h)
        return True
    u32.EnumWindows(each, 0)
    return out


def seen(cls, pid): return next((h for h in windows(cls, pid) if u32.IsWindowVisible(h)), None)
def front(h):      # 설정 창은 가린 채 그리고 나서 앞에 나온다. 그 전에 연 메뉴는 창이 나올 때 닫힌다
    v = W.DWORD(); return h and not ctypes.windll.dwmapi.DwmGetWindowAttribute(W.HWND(h), 14, ctypes.byref(v), 4) and not v.value and u32.GetForegroundWindow() == h
def box(h): r = W.RECT(); u32.GetWindowRect(h, ctypes.byref(r)); return r.left, r.top, r.right, r.bottom
def point(x, y):
    for _ in range(3): u32.SetCursorPos(int(x), int(y)); u32.mouse_event(1, 1, 0, 0, 0); u32.mouse_event(1, -1 & 0xFFFFFFFF, 0, 0, 0); time.sleep(0.05)
def click(x, y, down=2, up=4): point(x, y); u32.mouse_event(down, 0, 0, 0, 0); time.sleep(0.05); u32.mouse_event(up, 0, 0, 0, 0); time.sleep(0.2)
def rest(): w = u32.GetSystemMetrics(0); point(w * 0.12, u32.GetSystemMetrics(1) * 0.7)


def press(d, page, find, away=True):
    """카드 안의 것을 진짜 마우스로 누른다. find는 요소를 돌려주는 JS"""
    r = page.js(f"const e={find}; if(!e)return null; const r=e.getBoundingClientRect(); return [(r.left+r.width/2-innerWidth/2)*devicePixelRatio,(r.top+r.height/2)*devicePixelRatio]")
    h = seen("DynyamicCard", d.p.pid); check(r and h, "누를 것이 없다: " + find)   # 화면은 카드보다 넓고 가운데가 같다
    if r and h: a, y, b, _ = box(h); click((a + b) / 2 + r[0], y + r[1]); away and rest()


def ahead(minutes): return (datetime.datetime.now() + datetime.timedelta(minutes=minutes)).strftime("%H:%M")
def btn(text): return f"[...document.querySelectorAll('.btn')].find(b=>b.innerText==={json.dumps(text)})"


def settings():
    d = Dyn("set", 9341); d.run(); d.q("show", "settings"); p = d.page("settings.html"); until(lambda: p.js("return !!(typeof P!=='undefined'&&P)"))
    today, tomorrow = (datetime.date.today() + datetime.timedelta(days=i) for i in (0, 1)); f = d.file
    check(until(lambda: p.text(".cl .t") == S["peek_none"]), "처음에는 예정된 알람이 없다: " + p.text(".cl .t"))
    p.tap("new"); p.put("t:h", "8"); p.put("t:m", "05"); p.put("name", '아침 <b>회의</b> "1"'); p.tap("day:mon"); p.tap("save", 0.4)
    r = f()["recurring"]; check([(x["time"], x["name"], x["days"]) for x in r] == [("08:05", '아침 <b>회의</b> "1"', ["tue", "wed", "thu", "fri"])], f"새 매주 알람 {r}")
    check(until(lambda: p.text(".tw") == S["added"] and "<b>회의</b>" in p.text(".rw i"), 2), "넣었다는 띠와 목록"); p.shot("win-alarm")
    i = r[0]["id"]; p.tap("open:" + i); d.q("set", "group", "20"); p.put("name", "주간"); p.tap("time:1"); p.tap("save", 0.4)
    r = f(); check(r["recurring"][0]["name"] == "주간" and r["recurring"][0]["time"] == "09:05" and r["group"] == 20, f"바뀐 칸만 적는다 {r['recurring']} {r['group']}")
    p.tap("open:" + i); p.tap("mode:d"); p.tap(f"date:{tomorrow}"); p.tap("own:1"); p.tap("lead:0:1"); p.tap("save", 0.4)
    r = f(); check(not r["recurring"] and r["oneoff"][0]["date"] == str(tomorrow) and len(r["oneoff"][0]["reminders"]) == 3, f"매주에서 하루로 {r['oneoff']}")
    p.tap("open:" + i); p.tap("del", 0.4); check(not f()["oneoff"], "지우기"); p.tap("undo", 0.4); check([x["id"] for x in f()["oneoff"]] == [i], "되돌리기")
    p.tap("hol"); p.tap("hadd"); check(f()["holidays"] == [str(today)], "쉬는 날"); p.tap(f"hrm:{today}"); p.tap("hol")
    p.tap("quiet"); check(d.day().get("quiet"), "조용히"); p.tap("quiet"); check(not d.day().get("quiet"), "조용히 풀기")
    p.tap("pane:cards", 0.4); p.shot("win-cards"); p.tap("lead:0:-1"); check(f()["reminders"][0]["lead"] == 9, "카드 시점"); p.tap("flip:dim"); p.tap("flip:repeat"); p.pick("kind:0", "large")
    c = f(); check(not c["dim"] and c["again"] and c["reminders"][0]["kind"] == "large", f"카드 설정 {c['reminders']}")
    p.pick("sound", "chimes"); p.tap("ring", 0.3); check(f()["sound"] == "chimes", "소리 고르기"); check(p.text("[data-a=ring]") == S["ring"], "윈도우 소리는 짧아서 단추가 그대로다: " + p.text("[data-a=ring]"))   # 「멈추기」는 넣은 소리일 때만
    song = d.home / "아침 노래 & 1.wav"; w = wave.open(str(song), "wb"); w.setparams((1, 2, 8000, 0, "NONE", "")); w.writeframes(bytes(16000 * 4)); w.close()
    c, o = d.q("set", "sound", str(song)); check(c == 0 and until(lambda: song.name in p.text('[data-a="pop:sound"]')), "내 소리 " + o); until(lambda: p.text("[data-a=ring]") == S["ring"], 4); p.tap("ring", 0.3)   # 앞의 소리가 끝난 뒤에 누른다
    check(until(lambda: p.text("[data-a=ring]") == S["ring_stop"], 3), "나는 동안에는 멈추기: " + p.text("[data-a=ring]")); p.tap("ring", 0.3); check(until(lambda: p.text("[data-a=ring]") == S["ring"], 3), "멈추기")
    p.tap("flip:banner"); check(f()["banner"], "윈도우 알림 켜기"); p.tap("flip:banner")
    check(not p.js("return document.body.innerText.includes('TOODDAE')||document.body.innerText.includes('macOS')"), "맥에만 있는 말이 보인다")
    p.tap("pane:look", 0.6); p.tap("look:who:bear"); p.tap("look:item:bee"); p.tap("tab:bg"); p.tap("look:bg:snow", 0.6); p.shot("win-look"); k = f()["look"]; check(k["who"] == "bear" and k["each"]["bear"]["item"] == "bee" and k["each"]["bear"]["bg"] == "snow", f"차림 {k}")
    p.pick("scene", "over"); p.tap("show", 1.2); h = seen("DynyamicCard", d.p.pid); check(h, "화면에 띄워 보기"); c, o = d.q("card", "close"); check(c == 0, "띄운 카드 닫기 " + o)
    p.tap("pane:ai", 0.4); p.tap("ai:claude", 0.6); s = d.home / ".claude/skills/dynyamic/SKILL.md"; check(s.exists() and p.text(".on") == S["ai_state_on"], "AI 연결"); p.shot("win-ai"); p.tap("ai:claude", 0.4); check(not s.exists(), "AI 끊기")
    p.tap("pane:general", 0.4); p.shot("win-general"); p.tap("login", 0.5); check("켬" in d.q("login")[1], "로그인할 때 실행"); p.tap("login", 0.5); check("끔" in d.q("login")[1], "로그인할 때 실행 끄기"); p.tap("flip:menutime"); check(not f()["menuTime"], "남은 시간 표시")
    check(not p.js("return document.body.innerText.includes('macOS')||document.body.innerText.includes('메뉴 막대')"), "일반에 맥에만 있는 말이 보인다")
    # 창: 가장 작은 크기 아래로 줄지 않고, 옮긴 자리를 기억하고, 닫아도 앱은 돈다
    h = seen("DynyamicSettings", d.p.pid); check(h, "설정 창"); u32.SetWindowPos(h, 0, 120, 90, 300, 200, 4); time.sleep(0.4); a = box(h); check(a[2] - a[0] >= 690 and a[3] - a[1] >= 470, f"가장 작은 창 {a}"); p.shot("win-small")
    check(p.js("return document.documentElement.scrollWidth<=innerWidth"), "가장 작은 창에서 옆으로 넘친다")
    p.js("document.querySelector('.wb button:last-child').click()"); check(until(lambda: not windows("DynyamicSettings", d.p.pid)), "닫기 단추"); check(d.p.poll() is None, "창을 닫으면 앱이 꺼진다")
    c, o = d.q("show", "settings", "look"); h = until(lambda: seen("DynyamicSettings", d.p.pid)); check(c == 0 and h and box(h)[:2] == a[:2], f"다시 열면 그 자리 {h and box(h)} {a}")
    subprocess.run([app / "DynyamicApp.exe"], env=d.env, timeout=10); check(d.p.poll() is None, "두 번 켜도 하나")
    p = d.page("settings.html"); until(lambda: p.js("return !!(typeof P!=='undefined'&&P)")); d.q("uninstall"); time.sleep(0.8); p.shot("win-bye"); check(p.js("return !!pop"), "삭제 확인 창")
    d.end()


def keys():
    """설정 창을 진짜 키보드로: 복사와 붙여넣기, 되돌리기, 화살표, Enter, Esc, 그리고 창을 닫는 Alt+F4"""
    d = Dyn("keys", 9352); d.run(); d.q("show", "settings"); p = d.page("settings.html"); until(lambda: p.js("return !!(typeof P!=='undefined'&&P)"))
    h = until(lambda: seen("DynyamicSettings", d.p.pid)); top = lambda: (r := box(h)) and u32.GetAncestor(u32.WindowFromPoint(W.POINT((r[0] + r[2]) // 2, (r[1] + r[3]) // 2)), 2) == h
    # 명령으로 열면 윈도우가 입력까지 넘겨주지 않을 때가 있다. 그때도 다른 창 위에는 보여야 한다(host_front)
    ok = until(top); n = ctypes.create_unicode_buffer(99); u32.GetClassNameW(u32.GetForegroundWindow(), n, 99); print("  앞창", n.value); check(ok, "설정 창이 맨 위에 보인다"); click((box(h)[0] + box(h)[2]) // 2, box(h)[1] + 12); check(until(lambda: front(h)), "누르면 설정 창이 앞에 나온다"); C, A, V, X, Z, UP, END, ENTER, ESC = 17, 65, 86, 88, 90, 38, 35, 13, 27
    def key(*k):
        for x in k: u32.keybd_event(x, 0, 0, 0)
        for x in k[::-1]: u32.keybd_event(x, 0, 2, 0)
        time.sleep(0.25)
    def into(c):   # 진짜 마우스로 칸을 눌러 들어간다
        r = p.js(f"""const r=document.querySelector('[data-c="{c}"]').getBoundingClientRect(); return [(r.left+r.width/2)*devicePixelRatio,(r.top+r.height/2)*devicePixelRatio]"""); b = box(h); click(b[0] + r[0], b[1] + r[1])
    def val(c): return p.js(f"""return document.querySelector('[data-c="{c}"]')?.value""")
    def now(c, v): return until(lambda: val(c) == v)
    p.tap("new"); p.put("name", "회의"); into("name"); key(C, A); key(C, 67); key(END); key(C, V); check(now("name", "회의회의"), f"복사하고 붙여넣기 {val('name')}")
    key(C, Z); check(now("name", "회의"), f"되돌리기 {val('name')}"); key(C, A); key(C, X); check(now("name", ""), f"잘라내기 {val('name')}"); key(C, V); check(now("name", "회의"), f"다시 붙여넣기 {val('name')}")
    p.put("t:h", "8"); p.put("t:m", "30"); into("t:h"); key(UP); check(until(lambda: int(val("t:h")) == 9), f"위 화살표로 한 시간 뒤 {val('t:h')}")
    into("name"); key(ENTER); check(until(lambda: [(x["time"], x["name"]) for x in d.file()["recurring"]] == [("09:30", "회의")]), f"Enter로 저장 {d.file()['recurring']}")
    p.tap("new"); into("name"); key(ESC); check(until(lambda: val("name") is None), "Esc로 편집을 닫는다")
    key(C, 87); check(seen("DynyamicSettings", d.p.pid), "Ctrl+W는 쓰지 않는다")
    key(18, 115); check(until(lambda: not seen("DynyamicSettings", d.p.pid)), "Alt+F4로 창을 닫는다"); check(d.p.poll() is None, "Alt+F4는 창만 닫고 앱은 남긴다")
    d.end()


def card():
    d = Dyn("card", 9342); d.run(); rest(); q = d.q; me = d.p.pid
    def up(): return seen("DynyamicCard", me)
    def alpha(): h = seen("DynyamicDim", me); a = ctypes.c_ubyte(); return h and u32.GetLayeredWindowAttributes(h, None, ctypes.byref(a), None) and a.value
    d.ask("show", "next"); time.sleep(1); check(up(), "카드가 뜬다"); d.ask("show", "pet"); check(q("card", "close")[0] == 0, "닫기"); check(until(lambda: not up(), 2), "닫으면 사라진다"); check(q("card", "close")[0] == 1, "없는 카드 닫기")
    p = d.page("alarm.html")
    for k in ("small", "large", "center", "late", "ok"):
        c, o = q("show", k); time.sleep(1.3); check(c == 0 and up(), f"{k} {o}"); p.shot("win-card-" + k)
        fg = u32.GetForegroundWindow(); check(fg not in windows("DynyamicCard", me), "카드가 쓰던 창을 빼앗는다"); q("card", "close"); until(lambda: not up(), 2)
    # 진짜 카드. 닫기, 접기, 펴기, 5분 뒤, 완료를 마우스로
    q("remind", "set", "5", "large", "2", "center"); t = ahead(4); q("add", t, "시험 하나"); check(until(up, 4), "5분 전 카드"); time.sleep(1.2); p.shot("win-real-large"); press(d, p, "document.querySelector('.cls')"); check(until(lambda: not up(), 2), "× 닫기")
    q("remind", "set", "5", "center"); check(until(up, 5), "마지막 카드"); time.sleep(1.3); p.shot("win-real-center"); check(until(lambda: alpha() == 140, 3), f"마지막 카드 뒤가 어둡다 {alpha()}")
    labels = p.js("return [...document.querySelectorAll('.btn')].map(b=>b.innerText).join('|')"); print("단추:", labels)
    press(d, p, btn(S["fold_btn"])); time.sleep(0.8); check(not seen("DynyamicDim", me), "접으면 어둠이 걷힌다"); wide = up() and box(up()); p.shot("win-mini"); check(wide, "접은 카드가 남는다")
    press(d, p, "document.querySelector('#card,.card')"); time.sleep(1); check(q("card", "open")[0] == 1, "접은 카드를 누르면 펴진다")
    press(d, p, btn(S["snooze_btn"])); check(until(lambda: d.day().get("later"), 3), f"5분 뒤 다시 {d.day()}"); check(until(lambda: not up(), 2), "미루면 닫힌다")
    g = json.loads((d.dir / "today.json").read_text(encoding="utf-8")); g["later"] = {k: time.time() - 978307200 for k in g["later"]}; (d.dir / "today.json").write_text(json.dumps(g), encoding="utf-8"); check(until(up, 5), "때가 되면 다시 뜬다"); time.sleep(1.2)
    press(d, p, btn(S["done_btn"])); check(until(lambda: d.day().get("done"), 3), f"완료 {d.day()}"); time.sleep(0.8); p.shot("win-ok"); check(until(lambda: not up(), 6), "잘했어요 카드가 저절로 닫힌다")
    # 위 가장자리에 마우스를 올리면 다음 알람
    q("add", ahead(90), "나중"); w = u32.GetSystemMetrics(0); point(w / 2, 0); check(until(up, 3), "위 가장자리"); time.sleep(0.8); p.shot("win-peek"); press(d, p, "document.querySelector('.pet')", away=False); time.sleep(0.7); p.shot("win-pet"); check(up() and "button" not in d.said()[-40:], "캐릭터를 누르면 카드는 그대로 있고 재주를 부린다"); rest(); check(until(lambda: not up(), 4), "마우스를 치우면 닫힌다")
    d.end()


def alarm():
    d = Dyn("alarm", 9343); song = d.home / "quiet.wav"; w = wave.open(str(song), "wb"); w.setparams((1, 2, 8000, 0, "NONE", "")); w.writeframes(bytes(3200)); w.close()
    for a in (["set", "sound", str(song)], ["set", "repeat", "on"], ["set", "banner", "on"], ["remind", "set", "5", "center"], ["add", ahead(3), "시험"]): c, o = d.q(*a); check(c == 0, f"{a} {o}")
    d.run(); rest(); rings = lambda: d.said().count(" ring\n") + d.said().count(" ring\r\n")
    check(until(lambda: rings() >= 3, 25), f"소리 되풀이 {rings()}"); check(d.q("card", "snooze")[0] == 0, "5분 뒤"); b = rings(); time.sleep(4); check(rings() == b, "미룬 동안 소리가 남"); check("again_at" in d.q("json")[1], "again_at"); check(d.q("done")[0] == 0, "완료")
    shut = lambda: subprocess.run(["taskkill", "/f", "/im", "SystemSettings.exe"], capture_output=True); shut(); b = time.time(); c, o = d.q("show", "notifications"); b = time.time() - b; check(c == 0 and b < 2.5, f"윈도우 설정을 여는 동안 앱이 멈춤 {b:.1f}초 {o}")
    check(until(lambda: b"SystemSettings" in subprocess.run(["tasklist", "/fi", "imagename eq SystemSettings.exe"], capture_output=True).stdout, 20, 0.5), "윈도우 설정이 열리지 않음"); shut()
    d.end()


def tray():
    d = Dyn("tray", 9344); now = datetime.datetime.now(); d.q("add", ahead(min(50, 1439 - now.hour * 60 - now.minute)), "치과"); d.run(); rest(); me = d.p.pid; h = next(x for x in windows("dynyamic-*", me))
    def menu():
        until(lambda: not any(u32.IsWindowVisible(x) for x in windows("#32768", me)), 4); u32.PostMessageW(h, TRAY, 0, 0x007B); m = until(lambda: next((x for x in windows("#32768", me) if u32.IsWindowVisible(x)), None), 4); check(m, "메뉴가 뜬다")
        u32.SendMessageW.restype = ctypes.c_void_p; return m, ctypes.c_void_p(u32.SendMessageW(m, 0x01E1, 0, 0))
    def who(why):      # 어긋났을 때 앞에 있던 창을 남긴다
        f = u32.GetForegroundWindow(); q = W.DWORD(); u32.GetWindowThreadProcessId(f, ctypes.byref(q)); n = ctypes.create_unicode_buffer(200); u32.GetClassNameW(f, n, 200)
        print(f"  {datetime.datetime.now():%H:%M:%S} {why} · 앞창 {n.value} pid {q.value} (앱 {me}) · 메뉴 {[x for x in windows('#32768', me) if u32.IsWindowVisible(x)]} · 설정 {[(x, u32.IsWindowVisible(x)) for x in windows('DynyamicSettings', me)]}")
    def items(m):
        out = []
        for i in range(u32.GetMenuItemCount(m)): b = ctypes.create_unicode_buffer(200); u32.GetMenuStringW(m, i, b, 200, 0x400); out.append(b.value)
        return out
    def choose(m, text):
        i = next((k for k, v in enumerate(items(m)) if v == text), -1); check(i >= 0, f"메뉴에 없다: {text} {items(m)}"); r = W.RECT(); at = lambda: (u32.GetMenuItemRect(None, m, i, ctypes.byref(r)), point((r.left + r.right) / 2, (r.top + r.bottom) / 2), u32.GetMenuState(m, i, 0x400) & 0x80)[2]
        check(until(at, 4), f"메뉴의 줄이 짚이지 않는다: {text}"); time.sleep(0.5)
        for _ in range(3):      # 펼쳐지는 동안에는 누른 것을 놓친다
            click((r.left + r.right) / 2, (r.top + r.bottom) / 2)
            if until(lambda: not u32.IsWindowVisible(m), 2): break
            who(f"{text}: 누른 뒤에도 메뉴가 있다")
    m, k = menu(); v = items(k); print("메뉴:", " | ".join(v)); check(any("치과" in x for x in v), "다음 알람"); check(not any("메뉴 막대" in x or "macOS" in x for x in v), "맥에만 있는 말")
    subprocess.run(["powershell", "-NoProfile", "-Command", f". C:\\dyn\\lib.ps1; $r=@({','.join(map(str, box(m)))}); snap win-menu ($r[0]-20) ($r[1]-20) ($r[2]-$r[0]+40) ($r[3]-$r[1]+40)"], capture_output=True) if Path("C:/dyn/lib.ps1").exists() else None
    d.q("add", ahead(3), "회의"); check(until(lambda: seen("DynyamicCard", me), 8) and u32.IsWindowVisible(m), "메뉴를 연 동안에도 알람이 온다")
    choose(k, S["off"]); o = until(lambda: '"off_today" : true' in d.q("json")[1] or d.day().get("off"), 3); o or who("오늘은 끝"); check(o, f"오늘은 끝 {d.day()}"); m, k = menu(); choose(k, S["on_menu"]); time.sleep(0.5)
    m, k = menu(); choose(k, S["settings"]); o = until(lambda: front(seen("DynyamicSettings", me)), 15); o or who("설정"); check(o, "메뉴에서 설정")
    m, k = menu(); choose(k, S["quit"].replace("{app}", S["app"])); check(until(lambda: d.p.poll() is not None, 8), "메뉴에서 끄기")
    d.p.poll() is None and d.p.kill(); d.log.close(); shutil.rmtree(d.home, ignore_errors=True)


def update():
    """켜져 있는 앱을 바꾼다: 켜지지 않는 새 앱 → 켜지다 멈춘 새 앱 → 잘 켜지는 새 앱(설정 창의 버튼으로)"""
    top = Path(tempfile.mkdtemp(prefix="dynyamic-win-new-")); old, new, good = (top / x / "Dynyamic" for x in ("old", "new", "good")); feed = top / "feed.json"; arch = json.loads((app / "resources/app.json").read_text(encoding="utf-8"))["arch"]
    skip = shutil.ignore_patterns("*.ttf"); shutil.copytree(app, old, ignore=skip); shutil.copytree(app, new, ignore=skip); names = [f.relative_to(new).as_posix() for f in new.rglob("*") if f.is_file()]
    for a, v in ((old, None), (new, "99.0.0")): f = a / "resources/app.json"; i = json.loads(f.read_text(encoding="utf-8")); i["files"] = names; i["version"] = v or i["version"]; f.write_text(json.dumps(i), encoding="utf-8")
    shutil.copytree(new, good); clang = sorted(Path(os.environ["LOCALAPPDATA"]).glob("Programs/Swift/Toolchains/*/usr/bin/clang.exe"))[-1]
    def pack():
        z = top / "up.zip"; z.unlink(missing_ok=True)
        with zipfile.ZipFile(z, "w") as o: [o.write(new / f, "Dynyamic/" + f) for f in names]
        feed.write_text(json.dumps({"tag_name": "v99.0.0", "assets": [{"name": f"Dynyamic-99.0.0-windows-{arch}.zip", "browser_download_url": z.as_uri(), "digest": "sha256:" + hashlib.sha256(z.read_bytes()).hexdigest()}]}), encoding="utf-8")
    def broken(do):
        c = top / "x.c"; c.write_text(f'#include <windows.h>\n#include <process.h>\n#include <stdio.h>\nint main(int c, char **v) {{ if (c > 1) return (int)_spawnv(_P_WAIT, {json.dumps((good / "DynyamicApp.exe").as_posix())}, (const char *const *)v); {do} }}', encoding="utf-8")
        (new / "DynyamicApp.exe").unlink(); r = subprocess.run([clang, "-w", c, "-o", new / "DynyamicApp.exe"], capture_output=True, encoding="utf-8", errors="replace"); check(r.returncode == 0, "망가진 앱 만들기 " + r.stderr[-300:]); pack()
    d = Dyn("update", 9345, at=old, feed=feed, recurring=[{"time": "09:30", "days": ["wed"], "name": "주간 회의"}], oneoff=[{"date": "2099-01-01", "time": "10:00", "name": "먼 약속"}]); own = d.dir / "settings.json"; ver = d.q("version")[1]
    def alive(what): check(until(lambda: d.q("card", "close")[0] >= 0 and d.q("show", "small")[0] == 0, 8, 0.3), f"{what}: 앱이 카드를 띄운다"); d.q("card", "close")
    def kept(): s = d.file(); return " ".join(x["name"] for x in s["recurring"] + s["oneoff"])
    def left(): return sorted(x.name for x in old.parent.iterdir())
    broken(f'FILE *f = fopen({json.dumps(own.as_posix())}, "w"); fputs("{{}}", f); fclose(f); return 1;'); d.run(); b = time.time()
    c, o = d.q("update", "now"); print(f"켜지지 않는 앱: {time.time() - b:.0f}초"); check(c == 1 and "되돌렸습니다" in o, f"켜지지 않는 앱 되돌리기 {c} {o}"); check(d.q("version")[1] == ver, "옛 버전"); o = kept(); check("주간 회의" in o and "먼 약속" in o, "지운 알람이 돌아온다 " + o); alive("되돌린 뒤")
    broken("for (;;) Sleep(1000);"); r = {}; t = threading.Thread(target=lambda: r.update(o=d.q("update", "now"))); b = time.time(); was = left(); t.start(); check(until(lambda: any(x.startswith(".Dynyamic-") and x not in was for x in left()), 20, 0.05), "받기 시작한다"); o = d.q("update", "now")[1]; check("지금 업데이트하고 있습니다" in o, "바꾸는 동안 또 바꾸지 않는다 " + o); check(until(lambda: (d.dir / "backup/Dynyamic").exists(), 60), "옛 앱을 챙긴다"); d.q("add", "2099-02-02", "11:00", "하나"); time.sleep(6); d.q("add", "2099-03-03", "11:00", "둘"); t.join(); c, o = r["o"]; print(f"멈춘 앱: {time.time() - b:.0f}초"); check(c == 1 and "되돌렸습니다" in o, f"멈춘 앱 되돌리기 {c} {o}"); o = kept(); check("하나" in o and "둘" in o and "주간 회의" in o, "바꾸는 사이에 넣은 알람 " + o); check(d.q("version")[1] == ver, "옛 버전으로"); alive("멈춘 앱을 되돌린 뒤")
    shutil.copy(good / "DynyamicApp.exe", new / "DynyamicApp.exe"); pack(); check(d.q("show", "settings")[0] == 0, "설정 창"); p = d.page("settings"); p.tap("pane:general"); p.tap("upd"); b = time.time(); check(until(lambda: "99.0.0" in p.js("return document.body.innerText"), 20), "새 버전을 알린다"); p.shot("win-update"); p.tap("upd:now")
    check(until(lambda: d.q("version")[1].strip() == "99.0.0" and '"app_running" : true' in d.q("json")[1], 90, 0.5), "설정 창의 버튼으로 바꾼다 " + d.said()[-300:]); print(f"잘 켜지는 앱: {time.time() - b:.0f}초"); check(until(lambda: "99.0.0" in d.page("settings").js("return document.body.innerText"), 15), "바꾼 뒤 설정 창이 다시 열린다"); d.page("settings").shot("win-updated")
    check(until(lambda: not (d.dir / "backup/Dynyamic").exists(), 15), "잘 켜졌으면 옛 앱을 치운다"); alive("바꾼 뒤"); o = kept(); check("하나" in o and "주간 회의" in o, "알람은 그대로"); d.q("quit"); check(d.q("start")[0] == 0, "다시 켜기"); check(until(lambda: left() == ["Dynyamic"], 15), f"남은 것이 없다 {left()}")
    c, o = d.q("quit"); check(c == 0, "quit " + o); d.log.close(); time.sleep(1); shutil.rmtree(d.home, ignore_errors=True); shutil.rmtree(top, ignore_errors=True)


def look():
    """다섯 언어 × 보통 창·가장 작은 창: 넘치는 글, 잘린 글, 작은 글, 흐린 글, 겹친 단추. 보는 법은 맥의 시험과 한 곳(Tests/settings/main.swift)에서 가져온다"""
    src = (Path(__file__).parent / "settings/main.swift").read_text(encoding="utf-8"); audit = re.search(r'let audit = """\n(.*?)\n"""', src, re.S)[1].replace("\\\\", "\\"); long = dict(re.findall(r'"([\w-]+)": "([^"]+)"', re.search(r"let settingsLong = \[(.*)\]", src)[1])); check(len(long) == 5, "긴 이름")
    day = lambda i: (datetime.date.today() + datetime.timedelta(days=i)).isoformat()
    def one(l, port):
        d = Dyn("look", port, lang=l, holidays=[day(8), "2027-02-08"], oneoff=[{"id": "a", "date": day(1), "time": "15:00", "name": long[l], "by": "cli"}, {"id": "b", "date": day(5), "time": "11:30"}],
                recurring=[{"id": "c", "time": "09:15", "name": long[l], "days": ["mon", "tue", "wed", "thu", "fri"]}, {"id": "d", "time": "13:00", "days": ["tue", "thu"], "reminders": []}, {"id": "e", "time": "19:30", "days": ["sat", "sun"], "on": False}])
        d.run(); d.q("show", "settings"); p = d.page("settings.html"); until(lambda: p.js("return !!(typeof P!=='undefined'&&P)")); p.js("window.__e=[];addEventListener('error',e=>__e.push(e.message))"); h = until(lambda: seen("DynyamicSettings", d.p.pid)); x, y = box(h)[:2]
        esc = lambda: p.js("(document.activeElement||document.body).dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}))")
        for k in ("alarm", "cards", "look", "ai", "general"):   # 처음 뜬 크기에서는 창 단추가 미리보기에 걸치지 않는다
            p.tap(f"pane:{k}"); time.sleep(0.6); gap = p.js("const i=document.querySelector('.isl').getBoundingClientRect(),m=document.querySelector('.wb .min').getBoundingClientRect();return i.height?m.left-i.right-10:99"); check(gap >= 0, f"{l} 창 단추가 미리보기에 걸친다 {k}: {gap}")
            if l == "ko": p.shot(f"set-first-{k}")
        for w, t, dark in ((820, 640, False), (700, 480, True)):
            u32.SetWindowPos(h, 0, x, y, w, t, 0x14); p.call("Emulation.setEmulatedMedia", features=[{"name": "prefers-color-scheme", "value": "dark" if dark else "light"}]); time.sleep(0.3)
            def snap(k): time.sleep(0.45); bad = p.js(audit); check(not bad, f"{l} {w} {k}: {bad}"); p.shot(f"set-{k}-{l}" + ("-small" if dark else ""))
            p.tap("pane:alarm"); snap("alarm"); p.tap("open:c"); snap("edit"); p.tap("own:1"); p.tap("mode:d"); snap("edit2"); p.tap("pop:date"); snap("p-date"); esc(); p.tap("cancel"); p.tap("hol"); snap("hol"); p.tap("hol")
            p.tap("pane:cards"); snap("cards"); p.tap("pop:kind:0"); snap("p-kind"); esc(); p.tap("pop:sound"); snap("p-sound"); esc(); p.tap("pane:look"); snap("look"); p.tap("pop:scene"); snap("p-scene"); esc(); p.tap("look:who:random"); snap("look3")
            p.tap("pane:ai"); snap("ai"); p.tap("ai:claude", 0.5); snap("ai2"); p.tap("ai:claude", 0.5); p.tap("pane:general"); snap("general"); p.js("U.up={v:'1.10.0'};render()"); snap("general2"); p.tap("pop:lang"); snap("p-lang"); esc(); p.tap("uninstall"); snap("p-bye"); esc()
        d.end()
    with concurrent.futures.ThreadPoolExecutor(3) as pool: list(pool.map(one, long, range(9350, 9355)))


def leave():
    """앱을 정말 지운다(휴지통으로). 앱 폴더에 남의 파일이 있으면 그것은 남긴다"""
    import winreg
    for other in (False, True):
        top = Path(tempfile.mkdtemp(prefix="dynyamic-win-bye-")); at = top / "Dynyamic"; shutil.copytree(app, at, ignore=shutil.ignore_patterns("*.ttf")); mine = at / "내 메모.txt"
        if other: mine.write_text("지우지 마", encoding="utf-8")
        d = Dyn("bye", 9346, at=at, recurring=[{"time": "09:30", "days": ["wed"], "name": "주간 회의"}]); d.run()
        for a in (["login", "on"], ["ai", "add", "claude"], ["ai", "add", "command"]): c, o = d.q(*a); check(c == 0, f"{a} {o}")
        h = 14695981039346656037
        for b in str(d.dir).lower().encode(): h = (h ^ b) * 1099511628211 % 2**64
        def reg(k):
            try:
                with winreg.OpenKey(winreg.HKEY_CURRENT_USER, f"Software\\Dynyamic\\Test\\dynyamic-{h:x}\\{k}") as r: return [winreg.EnumValue(r, i)[1] for i in range(winreg.QueryInfoKey(r)[1])]
            except OSError: return []
        skill = d.home / ".claude/skills/dynyamic/SKILL.md"; check(skill.exists() and any(str(at) in v for v in reg("Run")) and any(str(at) in v for v in reg("Environment")), f"지우기 전 {reg('Run')} {reg('Environment')}")
        c, o = d.q("uninstall"); check(c == 0, "uninstall " + o); p = d.page("settings.html"); check(until(lambda: p.js("return typeof pop!=='undefined'&&pop?.k") == "bye"), "확인 창"); check(at.exists() and d.dir.exists(), "누르기 전에는 지우지 않는다"); p.shot("win-bye")
        if not other: p.tap("shut"); time.sleep(0.5); check(d.p.poll() is None and at.exists(), "취소하면 그대로"); d.q("uninstall"); until(lambda: p.js("return pop?.k") == "bye")
        b = time.time(); p.tap("bye"); d.p.wait(10); d.log.close(); check(until(lambda: not d.dir.exists() and (sorted(x.name for x in at.iterdir()) == [mine.name] if other else not at.exists()), 40, 0.5), f"앱과 자료가 사라진다 {list(at.glob('*'))[:5] if at.exists() else ''} {d.dir.exists()}"); print(f"지우기: {time.time() - b:.0f}초")
        check(not skill.exists() and not any(str(at) in v for v in reg("Run") + reg("Environment")), f"연결과 자동 실행도 지운다 {reg('Run')} {reg('Environment')}"); shutil.rmtree(top, ignore_errors=True); shutil.rmtree(d.home, ignore_errors=True)


class Real(Dyn):
    """설치 파일로 깐 앱. 설치는 임시 홈에 할 수 없어 이 윈도우의 진짜 자리를 쓴다"""
    def __init__(self, port, feed):
        local = Path(os.environ["LOCALAPPDATA"]); self.at, self.dir, self.port = local / "Programs/Dynyamic", local / "Dynyamic", port; self.home = Path(tempfile.mkdtemp(prefix="dynyamic-win-real-"))
        self.env = {**os.environ, "DYNYAMIC_FEED": feed.as_uri(), "WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS": f"--remote-debugging-port={port} --remote-allow-origins=*"}; self.env.pop("DYNYAMIC_HOME", None)


def setup():
    """설치 파일: 깔기 → 켜 둔 채 덮어 깔기 → 앱 안에서 업데이트 → 윈도우 설정에서 제거 → 다시 깔고 앱에서 지우기"""
    import winreg
    arch = json.loads((app / "resources/app.json").read_text(encoding="utf-8")); exe = app.parents[1] / f"Dynyamic-{arch['version']}-windows-{arch['arch']}-setup.exe"; top = Path(tempfile.mkdtemp(prefix="dynyamic-win-up-")); feed = top / "feed.json"
    d = Real(9348, feed); menu = Path(os.environ["APPDATA"]) / "Microsoft/Windows/Start Menu/Programs"; home = Path(os.environ["USERPROFILE"]); skill = home / ".claude/skills/dynyamic/SKILL.md"
    if d.at.exists() or (d.dir / "settings.json").exists(): return check(False, f"이 윈도우에서 다이냐믹을 쓰고 있다. 설치 시험은 하지 않는다: {d.at} {d.dir}")
    def reg(k):
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, k) as r: return {v[0]: v[1] for v in (winreg.EnumValue(r, i) for i in range(winreg.QueryInfoKey(r)[1]))}
        except OSError: return {}
    listed = lambda: reg("Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\studio.highsoul.dynyamic_is1"); ours = lambda: [v for k in ("Software\\Microsoft\\Windows\\CurrentVersion\\Run", "Environment") for v in reg(k).values() if str(d.at) in str(v)]
    def install(lang, name):
        b = time.time(); r = subprocess.run([exe, "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", f"/LANG={lang}"], timeout=170); print(f"설치 {time.time() - b:.0f}초"); check(r.returncode == 0, f"설치 {r.returncode}"); check(b"DynyamicApp" not in subprocess.run(["tasklist", "/fi", "imagename eq DynyamicApp.exe"], capture_output=True).stdout, "조용히 설치했는데 앱이 저절로 켜졌다")
        v = listed(); check((v.get("DisplayName"), v.get("DisplayVersion")) == (name, arch["version"]), f"설치된 앱 목록 {v}"); check((menu / f"{name}.lnk").exists(), "시작 메뉴"); miss = [f for f in arch["files"] if not (d.at / f).is_file()]; check(not miss, f"빠진 파일 {miss[:5]}")
    def gone(what, names=("다이냐믹", "Dynyamic")):      # 컴퓨터가 아주 바쁘면 Inno가 빈 폴더 하나를 남긴다. 파일이 없으면 된 것이다
        check(until(lambda: not any(d.at.glob("*")) and not listed(), 60, 0.5), f"{what}: 앱과 목록 {list(d.at.glob('*'))[:5]} {listed()}"); check(not any((menu / f"{x}.lnk").exists() for x in names), what + ": 시작 메뉴"); check(not ours() and not skill.exists(), f"{what}: 연결 {ours()} {skill.exists()}")
    def link():
        for a in (["login", "on"], ["ai", "add", "claude"], ["ai", "add", "command"]): c, o = d.q(*a); check(c == 0, f"{a} {o}")
        check(len(ours()) == 2 and skill.exists(), f"연결 {ours()}")
    install("ko", "다이냐믹"); d.dir.mkdir(parents=True, exist_ok=True); (d.dir / "settings.json").write_text(json.dumps({"lang": "ko", "sound": "off", "news": False}), encoding="utf-8")
    c, o = d.q("add", "2099-01-01", "10:00", "먼 약속"); check(c == 0, o); d.run(); link(); install("ko", "다이냐믹"); check(d.p.poll() is not None, "덮어 깔 때 켜져 있던 앱을 끈다"); d.log.close(); kept = lambda: [x["name"] for x in d.file()["oneoff"]] == ["먼 약속"]; check(kept(), "덮어 깔아도 알람은 그대로")
    new = top / "Dynyamic"; shutil.copytree(app, new, ignore=shutil.ignore_patterns("*.ttf")); names = [f.relative_to(new).as_posix() for f in new.rglob("*") if f.is_file()] + ["resources/new.txt"]; (new / "resources/new.txt").write_text("1"); (new / "resources/app.json").write_text(json.dumps({**arch, "version": "99.0.0", "files": names}), encoding="utf-8")
    z = top / "up.zip"
    with zipfile.ZipFile(z, "w") as o: [o.write(new / f, "Dynyamic/" + f) for f in names]
    feed.write_text(json.dumps({"tag_name": "v99.0.0", "assets": [{"name": f"Dynyamic-99.0.0-windows-{arch['arch']}.zip", "browser_download_url": z.as_uri(), "digest": "sha256:" + hashlib.sha256(z.read_bytes()).hexdigest()}]}), encoding="utf-8")
    d.run(); c, o = d.q("update", "now"); check(c == 0, "앱 안에서 업데이트 " + o); check(until(lambda: listed().get("DisplayVersion") == "99.0.0", 10), f"목록의 버전도 바뀐다 {listed().get('DisplayVersion')}"); check(kept(), "업데이트 뒤 알람")
    b = time.time(); subprocess.run(listed()["QuietUninstallString"], timeout=120); gone("윈도우 설정에서 제거"); print(f"제거 {time.time() - b:.0f}초"); d.log.close(); check(kept(), "윈도우 설정에서 제거하면 알람은 남는다")
    d.at.mkdir(parents=True, exist_ok=True); (d.at / "unins000.exe").write_bytes(b"x")     # 느린 컴퓨터에서는 지우기가 자기 파일을 남긴다
    install("en", "Dynyamic"); check(kept(), "다시 깔면 알람이 돌아온다"); d.run(); link(); d.ask("uninstall"); p = d.page("settings.html"); check(until(lambda: p.js("return typeof pop!=='undefined'&&pop?.k") == "bye"), "확인 창"); p.tap("bye"); d.p.wait(10); d.log.close(); gone("앱에서 지우기")
    check(until(lambda: not d.dir.exists(), 20, 0.5), "앱에서 지우면 자료도 휴지통으로"); shutil.rmtree(top, ignore_errors=True); shutil.rmtree(d.home, ignore_errors=True)


def store():
    """Store에서 받은 앱처럼: 업데이트는 Store가 하므로 새 버전을 찾지도 묻지도 않는다"""
    d = Dyn("store", 9349); d.env["DYNYAMIC_STORE"] = "1"; (d.dir / "settings.json").unlink(); d.run()
    p = d.page("settings.html"); check(until(lambda: p.js("return typeof pop!=='undefined'&&pop?.k") == "hello"), "처음 여는 카드"); check(not p.js("return !!document.querySelector('[data-a=\"flip:news\"]')"), "새 버전 확인을 묻지 않는다"); p.shot("win-store-hello"); p.tap("shut")
    p.tap("pane:general", 0.4); check(p.js("return !!document.querySelector('[data-a=\"web:store\"]')&&!document.querySelector('[data-a=\"flip:news\"],[data-a=\"upd\"]')"), "업데이트는 Store로 보낸다"); p.shot("win-store")
    c, o = d.q("update"); check(c == 0 and "Store" in o, "update " + o); c, o = d.q("set"); check(c == 0 and "news" not in o, "set " + o); check(d.q("set", "news", "on")[0] != 0, "set news는 없다")
    d.end()


def package():
    """Store에 낼 묶음을 이 윈도우에 등록해 본다(개발자 모드를 켜야 한다). 명령과 앱이 같은 자동 실행을 다루고, 앱에서 지우면 아무것도 남지 않는다"""
    def ps(s): r = subprocess.run(["powershell", "-NoProfile", "-Command", "[Console]::OutputEncoding=[Text.Encoding]::UTF8;$ProgressPreference='SilentlyContinue';" + s], capture_output=True, encoding="utf-8", errors="replace", timeout=180); return (r.stdout + r.stderr).strip()
    xml = app.parent / "store/AppxManifest.xml"
    if not xml.exists(): return check(False, "묶음이 없다. build.ps1 -Release -Store로 만든다")
    name = re.search('<Identity Name="([^"]+)"', xml.read_text(encoding="utf-8"))[1]; get = f"(Get-AppxPackage {name}).PackageFamilyName"
    if ps(get): return check(False, "Store판이 이미 깔려 있다. 시험하지 않는다")
    o = ps(f"Add-AppxPackage -Register '{xml}'"); family = ps(get); check(family, "등록 " + o[:500])
    if not family: return
    local = Path(os.environ["LOCALAPPDATA"]); d = Real(9350, app / "none.json"); d.at = local / "Microsoft/WindowsApps"; own = local / "Packages" / family; d.dir = own / "LocalCache/Local/Dynyamic"; skill = Path(os.environ["USERPROFILE"]) / ".claude/skills/dynyamic/SKILL.md"
    def state(): c, o = d.q("json"); return json.loads(o[o.index("{"):o.rindex("}") + 1])
    try:
        entry = ps(f"@(Get-StartApps | ? AppID -like '{family}*').Count"); check(entry == "1", "시작 메뉴에는 하나만 " + entry)
        for on in ("on", "off"): c, o = d.q("login", on); check(c == 0 and state()["open_at_login"] == (on == "on"), f"앱이 꺼져 있을 때 명령으로 login {on}: {c} {o}")
        c, o = d.q("start"); check(c == 0, "start " + o); p = d.page("settings.html"); until(lambda: p.js("return typeof pop!=='undefined'&&pop?.k") == "hello"); p.shot("win-package-hello"); p.tap("shut"); p.tap("pane:general", 0.5)
        for on in (True, False, True): p.tap("login", 1); check(until(lambda: state()["open_at_login"] == on, 10, 0.5), f"설정 창에서 로그인할 때 켜기 {on}")
        p.shot("win-package"); check(d.dir.exists() and not (local / "Dynyamic").exists(), "자료는 묶음의 자리에만 둔다")
        c, o = d.q("ai", "add", "claude"); check(c == 0 and skill.exists() and str(app.parent) not in skill.read_text(encoding="utf-8"), "클로드 연결 " + o)
        c, o = d.q("quit"); check(c == 0, "quit " + o); ps(f"Start-Process 'shell:AppsFolder\\{family}!App'"); check(until(lambda: state()["app_running"], 20, 0.5), "시작 메뉴로 켠다"); check(state()["open_at_login"], "다시 켜도 그대로"); d.q("quit")
        d.q("start"); d.q("uninstall"); p = d.page("settings.html"); check(until(lambda: p.js("return typeof pop!=='undefined'&&pop?.k") == "bye", 10), "지우기 확인 창"); p.tap("bye")
        check(until(lambda: not ps(get), 60, 1), "앱에서 지우면 묶음이 없어진다"); check(until(lambda: not own.exists() and not os.path.lexists(d.at / "dynyamic.exe"), 20, 0.5), "자료와 명령도 없어진다"); check(not skill.exists(), "클로드 연결도 없어진다")
    finally:
        if ps(get): d.q("ai", "rm", "claude"); d.q("quit"); ps(f"Get-AppxPackage {name} | Remove-AppxPackage")


def zone():
    """켜 둔 채 시간대가 바뀌면 알람도 새 시각을 따른다"""
    was = subprocess.run(["tzutil", "/g"], capture_output=True, text=True).stdout.strip(); d = Dyn("zone", 9347); d.run()
    try:
        for name, hours in (("Vladivostok Standard Time", 10), ("Nepal Standard Time", 5.75)):
            check(subprocess.run(["tzutil", "/s", name]).returncode == 0, "시간대 바꾸기 " + name); now = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(hours=hours, minutes=3); time.sleep(1)
            c, o = d.q("add", now.strftime("%Y-%m-%d"), now.strftime("%H:%M"), name.split()[0]); check(c == 0, o); check(until(lambda: seen("DynyamicCard", d.p.pid), 6), f"{name}: 3분 뒤 알람의 카드가 뜬다 {d.q('list')[1]}"); check(now.strftime("%H:%M") in d.q("list")[1], "목록"); d.q("card", "close"); d.q("remove", now.strftime("%H:%M")); time.sleep(1)
    finally: subprocess.run(["tzutil", "/s", was])
    d.end()


TRAY = 0x8000 + 1
todo = {"settings": settings, "keys": keys, "card": card, "alarm": alarm, "tray": tray, "update": update, "look": look, "leave": leave, "setup": setup, "store": store, "package": package, "zone": zone}
for k in sys.argv[3:] or [k for k in todo if k != "package"]:
    a = (n, bad); began = time.time()
    try: todo[k]()
    except Exception as e: import traceback; check(False, f"{k}: {traceback.format_exc()[-700:]}"); subprocess.run(["taskkill", "/f", "/im", "DynyamicApp.exe"], capture_output=True)
    print(f"{k}: {n - a[0] - bad + a[1]}/{n - a[0]} ({time.time() - began:.0f}초)", flush=True)
print(f"win: {n - bad}/{n}"); sys.exit(bad > 0)
