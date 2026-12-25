import AppKit
import WebKit
import UniformTypeIdentifiers

/// 설정 창의 칸
let panes = ["alarm", "cards", "look", "ai", "general"]

/// 창 밖의 것을 연다: 릴리스 페이지, 라이선스, macOS의 알림 설정
func openOutside(_ what: String) {
    switch what {
    case "releases": NSWorkspace.shared.open(URL(string: "https://github.com/highsoul-studio/Dynyamic/releases")!)
    case "license": NSWorkspace.shared.open(resources.appendingPathComponent("LICENSE.txt"))
    default: NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=" + appID)!)
    }
}

/// 설정 창. 화면은 web/settings.html 하나가 그린다. 여기서는 지금 값을 넘기고, 화면이 시킨 일({do: 이름, …})을 하고 답한다
final class SettingsModel: NSObject, WKScriptMessageHandlerWithReply, WKNavigationDelegate, NSWindowDelegate {
    var onChange: () -> Void = {}
    var onPreview: (String) -> Void = { _ in }
    var onUninstall: () throws -> Void = uninstall
    var peek: () -> [String: Any] = { [:] }     // 노치 카드와 같은 「다음 알람」
    var ringing: () -> Bool = { false }         // 넣은 소리가 나고 있는가
    var bannerBlocked: () -> Bool = { false }   // macOS가 알림을 막고 있는가
    var onFront: () -> Void = {}                // 창이 앞에 왔다. macOS의 허락이 그사이 바뀌었을 수 있다
    var onUpdate: () throws -> Void = Update.handOff
    var news: String?                           // 나온 것으로 확인된 새 버전
    private(set) var window: NSWindow?
    private(set) var web: WKWebView?
    private var ready = false, sent = Data()
    private var go: [String: Any] = ["n": 0, "pane": "alarm"]     // 창 밖에서 고른 칸. n이 바뀌면 화면이 그 칸을 연다
    private var removed: [String: Any]?     // 되돌리기에 쓰는, 방금 지운 알람

    // MARK: 창

    /// ask: 「앱을 지울까요?」까지 띄운다. hello: 처음 열 때 묻는 두 가지. say: 열고 나서 알릴 말
    func open(_ pane: String? = nil, add: Bool = false, ask: Bool = false, hello: Bool = false, say: String = "") {
        if window == nil { build() }
        if let pane { go = ["n": (go["n"] as! Int) + 1, "pane": pane, "add": add, "ask": ask, "hello": hello, "say": say] }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        sync()
    }

    func build() {
        let cfg = WKWebViewConfiguration()
        cfg.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "app")
        let v = Page(frame: NSRect(x: 0, y: 0, width: 820, height: 640), configuration: cfg)
        v.registerForDraggedTypes([.fileURL])
        v.onDrop = { [weak self] in self?.adopt($0) }
        v.setValue(false, forKey: "drawsBackground")
        v.navigationDelegate = self
        let grip = Grip(frame: NSRect(x: 0, y: v.isFlipped ? 0 : 640 - 28, width: 820, height: 28))
        grip.autoresizingMask = [.width, v.isFlipped ? .maxYMargin : .minYMargin]
        v.addSubview(grip)
        let w = NSWindow(contentRect: v.frame, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        w.contentView = v
        w.contentMinSize = NSSize(width: 700, height: 480)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isReleasedWhenClosed = false
        w.collectionBehavior = [.moveToActiveSpace]
        w.delegate = self
        if !w.setFrameUsingName("settings") { w.center() }
        w.setFrameAutosaveName("settings")     // 옮기거나 키운 자리를 기억한다
        (window, web) = (w, v)
        let dir = resources.appendingPathComponent("web")
        v.loadFileURL(dir.appendingPathComponent("settings.html"), allowingReadAccessTo: dir)
    }

    /// 닫으면 화면을 통째로 버린다. 닫힌 동안 메모리와 전력을 쓰지 않는다
    func windowWillClose(_ n: Notification) {
        web?.configuration.userContentController.removeAllScriptMessageHandlers()
        (window, web, ready, removed) = (nil, nil, false, nil)
        go = ["n": go["n"]!, "pane": "alarm"]
    }
    func windowDidBecomeKey(_ n: Notification) { onFront() }
    func webView(_ v: WKWebView, didFinish _: WKNavigation!) { ready = true; sent = Data(); sync() }
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { ready = false; v.reload() }

    /// 앱이 1초마다 부른다. 창이 보이고 달라진 것이 있을 때만 넘긴다
    func sync() {
        guard ready, let web, let window, window.isVisible else { return }
        var p: [String: Any] = ["s": json(settings), "peek": peek(), "lang": lang, "today": dayString(Date()), "login": LoginItem.isOn, "broken": settingsBroken, "sounds": sounds, "mine": OwnSound.url.map(OwnSound.name) ?? "", "ringing": ringing(), "blocked": bannerBlocked(), "go": go,
            "ai": Dictionary(uniqueKeysWithValues: AI.allCases.map { ($0.rawValue, $0.state) }), "week0": Calendar.current.firstWeekday - 1, "version": Update.current, "news": news ?? ""]
        let d = try! JSONSerialization.data(withJSONObject: p, options: .sortedKeys)
        if d == sent { return }
        sent = d
        window.title = t("settings").replacingOccurrences(of: "…", with: "")
        p["S"] = S
        web.evaluateJavaScript("set('\(try! JSONSerialization.data(withJSONObject: p).base64EncodedString())')")
    }

    // MARK: 화면이 시킨 일

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        let b = m.body as? [String: Any] ?? [:]
        if b["do"] as? String == "update" { return update(b["now"] as? Bool ?? false) { replyHandler($0, nil) } }
        do { replyHandler(try run(b), nil) } catch { replyHandler(["error": say(error)], nil) }
    }
    private func say(_ e: Error) -> String {
        (e as? CLIError)?.message ?? (settingsBroken || e is DecodingError ? t("broken") : t("save_err", ["err": e.localizedDescription]))
    }

    /// 새 버전이 있는지 보고({v: 버전}, 없으면 {}), now면 바꾸는 일까지 시킨다(잘되면 앱이 꺼졌다 켜진다). 그동안 창이 멈추지 않게 뒤에서 한다
    private func update(_ now: Bool, _ reply: @escaping ([String: Any]) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let r = Result { () -> Release? in let r = try Update.find(); if now, r != nil { try self.onUpdate() }; return r }
            DispatchQueue.main.async {
                switch r {
                case .success(let r): reply(r.map { ["v": $0.version] } ?? [:])
                case .failure(let e): reply(["error": self.say(e)])
                }
            }
        }
    }

    /// 사용자가 창에 놓거나 고른 파일을 알람 소리로 삼고 바로 들려준다
    func adopt(_ f: URL) {
        do {
            let v = try pickSound(f.path)
            try change { $0.sound = v }
            ring()
            sync()
        } catch { web?.callAsyncJavaScript("toast(text)", arguments: ["text": say(error)], in: nil, in: .page) }
    }

    func change(_ f: (inout Settings) throws -> Void) throws {
        defer { reloadSettings(); onChange() }     // 적지 못했어도 화면은 파일과 같아진다
        try store.updateSettings(f)
    }

    private func run(_ b: [String: Any]) throws -> [String: Any] {
        func str(_ k: String) -> String { b[k] as? String ?? "" }
        func fail(_ e: (String, [String: String])?) throws { if let e { throw CLIError(message: t(e.0, e.1)) } }
        let now = Date(), on = b["on"] as? Bool ?? false
        switch str("do") {
        case "check": return check(b["alarm"] as? [String: Any] ?? [:], now)
        case "save": try change { s in try put(b["alarm"] as? [String: Any] ?? [:], from: b["from"] as? [String: Any], in: &s) }
        case "delete": try change { s in removed = take(str("id"), from: &s) }
        case "undo": if let r = removed { try change { s in try put(r, from: nil, in: &s) }; removed = nil }
        case "on": try change { s in if let i = s.recurring.firstIndex(where: { $0.id == str("id") }) { s.recurring[i].on = on } }
        case "holiday":
            guard let d = parseDay(str("date")).map(dayString) else { throw CLIError(message: t("cli_bad_date", ["v": str("date")])) }
            try change { s in s.holidays = (s.holidays.filter { $0 != d } + (on ? [d] : [])).sorted() }
        case "reminders":
            let l = try decode([Reminder].self, b["list"] ?? [])
            try fail(checkReminders(l))
            try change { $0.reminders = l.sorted { $0.lead > $1.lead } }
        case "set":
            let k = str("key"), v = k == "sound" ? try pickSound(str("value")) : str("value")
            try change { s in
                if k == "lang" { if v == "auto" || languages.contains(v) { s.lang = v } } else { try fail(applySetting(k, v, to: &s)) }
            }
            if k == "sound" { ring(); sync() }
        case "look": try change { s in try fail(applyLook(str("key"), str("value"), to: &s.look)) }
        case "quiet": try store.update { $0.quiet = $0.quietEnd(now) == nil ? now + 3600 : nil }; onChange()
        case "off": try store.update { $0.setOff(!$0.isOff(now), now) }; onChange()
        case "login": try LoginItem.set(!LoginItem.isOn); sync()
        case "ai": if let a = AI(rawValue: str("name")) { try a.set(on || !a.isOn); sync() }
        case "copy": NSPasteboard.general.clearContents(); NSPasteboard.general.setString(AI.prompt, forType: .string)
        case "show": if showNames.values.contains(str("kind")) { onPreview(str("kind")) }
        case "ring": if ringing() { hush() } else { ring() }; sync()
        case "file":
            let p = NSOpenPanel()
            p.allowedContentTypes = OwnSound.types.compactMap { UTType(filenameExtension: $0) }
            if let w = window { p.beginSheetModal(for: w) { [weak self] r in if r == .OK, let f = p.url { self?.adopt(f) } } }
        case "open": openOutside(str("what"))
        case "uninstall": do { try onUninstall() } catch let e as NSError { throw CLIError(message: e.localizedDescription) }
        default: break
        }
        return [:]
    }

    /// 고치는 중인 알람을 이대로 저장하면 어떻게 되는지
    private func check(_ a: [String: Any], _ now: Date) -> [String: Any] {
        guard let x = try? alarm(a) else { return ["never": "pick_day"] }
        if x.weekly?.on == false { return ["never": "off_word"] }
        let state = store.loadState(), quiet = state.quietEnd(now)
        var s = settings
        s.recurring = x.weekly.map { [$0] } ?? []; s.oneoff = x.once.map { [$0] } ?? []
        guard let f = firstCard(s, off: state.off, now: quiet ?? now) ?? firstCard(s, off: state.off, now: now) else { return ["never": x.once == nil ? "holidays" : "ed_past"] }
        var r: [String: Any] = ["day": dayString(f.at), "time": formatHHMM(secondsOfDay(f.at) / 60), "now": f.now && quiet == nil]
        if let k = f.card { r["card"] = k.rawValue }
        if let o = x.once, state.off.contains(o.date) { r["warn"] = t("oneoff_off") }
        else if let quiet, f.alarm <= quiet { r["warn"] = t("note_quiet", ["time": whenText(quiet)]) }
        if let n = sameNote(x.once.map { clash($0, in: settings) } ?? clash(x.weekly!, in: settings)) { r["note"] = n }
        return r
    }
}

/// 소리 파일을 창 어디에 끌어다 놓아도 받는다. 글 칸에 글을 끌어 넣는 것 따위는 웹 화면에 맡긴다
private final class Page: WKWebView {
    var onDrop: (URL) -> Void = { _ in }
    private func file(_ i: NSDraggingInfo) -> URL? { (i.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?.first }
    private func hint(_ on: Bool) { evaluateJavaScript("document.body.classList.toggle('drop', \(on))") }
    override func draggingEntered(_ i: NSDraggingInfo) -> NSDragOperation { guard file(i) != nil else { return super.draggingEntered(i) }; hint(true); return .copy }
    override func draggingUpdated(_ i: NSDraggingInfo) -> NSDragOperation { file(i) != nil ? .copy : super.draggingUpdated(i) }
    override func draggingExited(_ i: NSDraggingInfo?) { hint(false); super.draggingExited(i) }
    override func prepareForDragOperation(_ i: NSDraggingInfo) -> Bool { file(i) != nil || super.prepareForDragOperation(i) }
    override func performDragOperation(_ i: NSDraggingInfo) -> Bool {
        guard let f = file(i) else { return super.performDragOperation(i) }
        hint(false); onDrop(f); return true
    }
}

/// 창 위 끝을 잡으면 창이 움직인다. 웹 화면이 그 자리까지 차 있어서 따로 둔다
private final class Grip: NSView {
    override func mouseDown(with e: NSEvent) { if e.clickCount == 2 { window?.performZoom(nil) } else { window?.performDrag(with: e) } }
}

// MARK: - 화면과 주고받는 알람 (settings.json의 한 줄과 같은 모양. date가 있으면 하루 알람)

func json<T: Encodable>(_ v: T) -> [String: Any] { try! JSONSerialization.jsonObject(with: JSONEncoder().encode(v)) as! [String: Any] }
private func decode<T: Decodable>(_ type: T.Type, _ v: Any) throws -> T { try JSONDecoder().decode(type, from: JSONSerialization.data(withJSONObject: v)) }

private func alarm(_ a: [String: Any]) throws -> (weekly: Recurring?, once: OneOff?) {
    let v = a["time"] as? String ?? ""
    guard let m = parseHHMM(v) else { throw CLIError(message: t("cli_bad_time", ["v": v])) }
    if a["date"] != nil {
        var o = try decode(OneOff.self, a)
        guard let d = parseDay(o.date) else { throw CLIError(message: t("cli_bad_date", ["v": o.date])) }
        (o.date, o.time, o.name) = (dayString(d), formatHHMM(m), cleanName(o.name))
        return (nil, o)
    }
    var r = try decode(Recurring.self, a)
    r.days = weekOrder.filter(r.days.contains)
    if r.days.isEmpty { throw CLIError(message: t("pick_day")) }
    (r.time, r.name) = (formatHHMM(m), cleanName(r.name))
    return (r, nil)
}

private func take(_ id: String, from s: inout Settings) -> [String: Any]? {
    let old = s.oneoff.first { $0.id == id }.map(json) ?? s.recurring.first { $0.id == id }.map(json)
    s.recurring.removeAll { $0.id == id }; s.oneoff.removeAll { $0.id == id }
    return old
}

/// from: 고치기를 열 때의 값. 그 뒤 화면에서 바뀐 칸만 덮어써서, 창이 열린 동안 명령(AI)이 바꾼 다른 칸을 지킨다. 매주와 하루를 바꾸면 옮겨 담는다
private func put(_ a: [String: Any], from: [String: Any]?, in s: inout Settings) throws {
    var x = a
    if let from, let old = take(from["id"] as? String ?? "", from: &s) {
        x = old
        for k in Set(a.keys).union(from.keys) where (a[k] as? NSObject) != (from[k] as? NSObject) { x[k] = a[k] }
    }
    let new = try alarm(x)
    if let o = new.once { s.oneoff.append(o); s.oneoff.sort { ($0.date, $0.time) < ($1.date, $1.time) } }
    if let r = new.weekly { s.recurring.append(r); s.recurring.sort { $0.time < $1.time } }
}

func sameNote(_ names: [String]) -> String? {
    names.isEmpty ? nil : t("note_same", ["name": Set(names.map { $0.isEmpty ? t("report") : $0 }).sorted().joined(separator: ", ")])
}

func reminderText(_ x: Reminder) -> String {
    x.lead == 0 ? t("rem_item0", ["kind": t("k_" + x.kind.rawValue)]) : t("rem_item", ["n": "\(x.lead)", "kind": t("k_" + x.kind.rawValue)])
}

func customTagText(_ list: [Reminder]) -> String {
    t("rem_custom_tag", ["list": list.isEmpty ? "-" : list.map { "\($0.lead)" }.joined(separator: "·")])
}

/// 앱이 놓은 것을 모두 치우고 끝낸다. 앱과 설정은 휴지통으로 보내므로 되살릴 수 있다
func uninstall() throws {
    for a in AI.allCases where a.isOn { try a.set(false) }
    try LoginItem.set(false)
    let app = Bundle.main.bundleURL
    // 뒤의 둘은 macOS가 화면(웹 뷰)을 위해 만든 임시 폴더다
    let caches = ["WebKit", "Caches"].map { home.appendingPathComponent("Library/\($0)/\(appID)") }.filter { FileManager.default.fileExists(atPath: $0.path) }
    NSWorkspace.shared.recycle([root, app] + caches) { moved, _ in
        DispatchQueue.main.async {
            UserDefaults.standard.removePersistentDomain(forName: appID)     // 설정 창의 크기와 자리
            if moved[app] == nil { NSWorkspace.shared.activateFileViewerSelecting([app]) }   // 권한이 없어 못 옮기면 직접 버리게 보여 준다
            NSApp.terminate(nil)
        }
    }
}
