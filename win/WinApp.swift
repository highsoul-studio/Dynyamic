import Foundation
import Host

// 윈도우의 창·트레이·소리·신호. 맥의 MacApp·Island·Banner와 Mac의 Sheet가 하는 일을 같은 이름으로 한다

let openedAsApp = exe.lastPathComponent.lowercased() == "dynyamicapp.exe"

// MARK: - 창이 보내는 말

/// 창 번호마다 말을 받을 곳. 0은 앱 전체
private var routes: [Int32: (String, String) -> Int32] = [:]
private var ended = false

private func heard(_ id: Int32, _ what: UnsafePointer<CChar>?, _ text: UnsafePointer<CChar>?) -> Int32 {
    routes[id]?(what.map { String(cString: $0) } ?? "", text.map { String(cString: $0) } ?? "") ?? 0
}

/// 글을 스크립트 안의 문자열로
private func quote(_ s: String) -> String { String(decoding: try! JSONEncoder().encode(s), as: UTF8.self) }

private func page(_ name: String, _ hash: String = "") -> String {
    resources.appendingPathComponent("web/\(name)").absoluteString + (hash.isEmpty ? "" : "#" + hash)
}

func mouse() -> NSPoint {
    var p = [0.0, 0.0]
    host_mouse(&p)
    return NSPoint(x: p[0], y: p[1])
}

private func rect(_ id: Int32) -> NSRect {
    var r = [0.0, 0, 0, 0]
    host_rect(id, &r)
    return NSRect(x: r[0], y: r[1], width: r[2], height: r[3])
}

func waitUntil(_ sec: Double, _ done: () -> Bool) -> Bool {
    let end = Date() + sec
    while !done() {
        if Date() > end { return false }
        Thread.sleep(forTimeInterval: 0.05)
    }
    return true
}

// MARK: - 명령과 앱 사이의 신호

enum Wire {
    fileprivate static var obey: (String) -> Bool = { _ in false }
    fileprivate static var known: Set<String> = []

    /// true 했다, false 못 한다, nil 앱이 없거나 답이 없다
    static func send(_ what: String) -> Bool? {
        switch host_send(wireName, what) { case 1: return true; case 0: return false; default: return nil }
    }
    static func poke(_ what: String) { _ = host_send(wireName, what) }
    static func listen(_ whats: [String], _ obey: @escaping (String) -> Bool) { known = Set(whats); self.obey = obey }
    static func up() { host_ready_set(wireName) }

    /// 앱을 켜고 다 켜질 때까지 기다린다
    static func start(_ env: [String], wait: (() -> Bool) -> Bool) throws -> Bool {
        _ = host_ready_wait(wireName, 0)   // 앞서 남은 신호를 지운다
        if host_run(shown(Kit.tool(Kit.app)), "", env.joined(separator: "\n"), 0) < 0 { return false }
        return wait { host_ready_wait(wireName, 0.05) == 1 }
    }
}

// MARK: - 카드가 붙는 자리

/// 노치가 없으므로 화면 위쪽 가운데. screen은 배율을 나눈 크기(카드의 너비를 정한다), 나머지는 픽셀
struct Notch: Equatable {
    let screen: NSRect, rect: NSRect
    let real = false
    fileprivate let box: NSRect, scale: Double

    /// 마우스를 올리면 다음 알람이 나오는 자리. 전체 화면으로 쓰는 앱이 있는 모니터에서는 열지 않는다
    var hot: NSRect {
        let r = NSRect(x: box.midX - 110 * scale, y: box.minY, width: 220 * scale, height: 3 * scale)
        return r.contains(mouse()) && host_busy(box.midX, box.midY) != 0 ? .zero : r
    }

    static func all() -> [Notch] {
        var v = [Double](repeating: 0, count: 5 * 16)
        let n = Int(host_screens(&v, 16))
        return (0..<n).map { i in
            let box = NSRect(x: v[i * 5], y: v[i * 5 + 1], width: v[i * 5 + 2], height: v[i * 5 + 3]), k = v[i * 5 + 4]
            return Notch(screen: NSRect(x: 0, y: 0, width: box.width / k, height: box.height / k), rect: NSRect(x: 0, y: 0, width: 220, height: 0), box: box, scale: k)
        }
    }
    static func layout() -> String { all().map { "\($0.box) \($0.scale)" }.joined(separator: " ") }
}

// MARK: - 카드

final class Island {
    private static let flare: CGFloat = 12   // alarm.html과 같은 값
    private static let script = """
    window.webkit={messageHandlers:{act:{postMessage(a){chrome.webview.postMessage('act '+a)}}}};
    addEventListener('DOMContentLoaded',()=>{const v=document.createElement('div');v.id='__say';v.setAttribute('role','alert');v.style.cssText='position:fixed;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)';document.body.append(v)});
    """
    fileprivate static weak var now: Island?   // 방금 카드를 띄운 창
    let notch: Notch
    private let id: Int32
    private var gen = 0, last = "", loaded = false, visible = false, size = NSSize.zero

    init(_ n: Notch, page: URL, handler: AlarmApp) {
        notch = n
        id = host_card(n.box.minX, n.box.minY, n.box.width, n.scale, Island.script)
        routes[id] = { [weak self, weak handler] what, text in
            switch what {
            case "msg": if text.hasPrefix("act ") { handler?.press(String(text.dropFirst(4))) }
            case "loaded":
                guard let self else { return 0 }
                self.loaded = true
                self.js("show('\(self.last)')")   // 읽는 사이에 내용이 바뀌었을 수 있다(같은 내용이면 화면이 무시한다)
            case "gone": self?.loaded = false     // 그리는 것이 통째로 죽으면 창이 스스로 같은 주소를 다시 연다. 다 읽으면 loaded가 온다
            case "crash": self?.load()
            default: break
            }
            return 0
        }
        send(["kind": "idle"])
    }

    var frame: NSRect { visible ? rect(id) : .zero }
    func poke() { js("playing?.poke()") }
    fileprivate func say(_ s: String) { js("__say.textContent=\(quote(s))") }

    func show(_ payload: [String: Any], size s: NSSize) {
        gen += 1
        let g = gen, full = NSSize(width: s.width + Island.flare * 2, height: s.height)
        place(visible ? NSSize(width: max(size.width, full.width), height: max(size.height, full.height)) : full)   // 줄어드는 동안에는 큰 채로 둔다
        send(payload.merging(["w": Double(s.width), "h": Double(s.height)]) { $1 })
        visible = true
        Island.now = self
        host_visible(id, 1)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in if let self, self.gen == g { self.place(full) } }
    }

    func close() {
        guard visible else { return }
        gen += 1
        let g = gen
        host_through(id, 1)
        send(["kind": "idle"])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in if let self, self.gen == g { self.visible = false; host_visible(self.id, 0) } }
    }

    /// 화면 배치가 바뀌어 버릴 때
    func discard() {
        gen += 1
        visible = false
        routes[id] = nil
        host_free(id)
    }

    private func place(_ s: NSSize) {
        size = s
        host_through(id, 0)
        host_card_size(id, s.width, s.height)
    }

    private func js(_ code: String) { host_js(id, code) }

    // 윈도우의 JSONSerialization은 CGFloat를 받지 않아 Double로 넘긴다
    private func send(_ payload: [String: Any]) {
        let p = payload.merging(["nw": Double(notch.rect.width), "nh": Double(notch.rect.height)]) { $1 }
        last = try! JSONSerialization.data(withJSONObject: p).base64EncodedString()
        if loaded { js("show('\(last)')") } else { load() }
    }

    // 첫 내용은 주소의 # 뒤로 넘긴다. 화면이 죽으면 마지막 내용으로 다시 연다
    private func load() {
        loaded = false
        host_nav(id, page("alarm.html", last))
    }
}

/// 마지막 카드 뒤의 어둠
final class Dim {
    private let id: Int32
    init(_ n: Notch, shown: Bool) { id = host_dim(n.box.minX, n.box.minY, n.box.width, n.box.height, shown ? 1 : 0) }   // shown: 앞 카드 뒤가 이미 어두웠다. 서서히 어두워지는 것은 처음에만
    func close() { host_free(id) }
}

// MARK: - 설정 창

final class Sheet {
    private weak var model: SettingsModel?
    private var id: Int32 = 0
    private(set) var visible = false
    private var drawn = false   // 화면을 한 번이라도 다 그렸다
    private static let place = root.appendingPathComponent("window.txt")   // 옮기거나 키운 자리를 기억한다

    // 화면은 맥에서처럼 앱에 말을 걸고 답을 기다린다. 끌어다 놓은 파일은 경로를 앱이 읽는다
    private static let script = """
    (()=>{let n=0;const wait={};window.__re=(i,v)=>{wait[i]?.(v);delete wait[i]};
    window.webkit={messageHandlers:{app:{postMessage:m=>new Promise(r=>{wait[++n]=r;chrome.webview.postMessage(JSON.stringify({i:n,m}))})}}};
    let over=0;const on=v=>document.body?.classList.toggle('drop',v),file=e=>[...e.dataTransfer?.types||[]].includes('Files');
    addEventListener('dragenter',e=>{if(file(e)){over++;on(true);e.preventDefault()}});
    addEventListener('dragover',e=>{e.preventDefault();if(e.dataTransfer)e.dataTransfer.dropEffect=file(e)?'copy':'none'});
    addEventListener('dragleave',e=>{if(file(e)&&--over<=0){over=0;on(false)}});
    addEventListener('drop',e=>{e.preventDefault();over=0;on(false);if(e.dataTransfer.files.length)chrome.webview.postMessageWithAdditionalObjects('drop',[e.dataTransfer.files[0]])});
    })();
    """

    init(_ m: SettingsModel) {
        model = m
        let at = ((try? String(contentsOf: Sheet.place, encoding: .utf8)) ?? "").split(separator: " ").compactMap { Double($0) }
        let r = at.count == 4 ? at : [0, 0, 0, 0]
        id = host_window("Dynyamic", Sheet.script, r[0], r[1], r[2], r[3], 700, 480)
        routes[id] = { [weak self] in self?.heard($0, $1); return 0 }
        host_nav(id, page("settings.html"))
    }

    private func heard(_ what: String, _ text: String) {
        switch what {
        case "msg" where text == "painted": reveal()
        case "msg":
            guard let o = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any], let i = o["i"] as? Int else { return }
            model?.handle(o["m"] as? [String: Any] ?? [:]) { [weak self] r in
                let d = (try? JSONSerialization.data(withJSONObject: r)) ?? Data("{}".utf8)
                self?.js("__re(\(i),\(String(decoding: d, as: UTF8.self)))")
            }
        case "loaded": model?.loaded(true); if !drawn { js("requestAnimationFrame(()=>requestAnimationFrame(()=>chrome.webview.postMessage('painted')))") }
        case "gone": model?.loaded(false)
        case "crash": model?.loaded(false); host_nav(id, page("settings.html"))
        case "front": model?.onFront()
        case "moved": keep()
        case "drop": model?.adopt(URL(fileURLWithPath: text))
        case "close":
            keep()
            visible = false
            let gone = id
            routes[gone] = nil
            id = 0
            DispatchQueue.main.async { host_free(gone) }   // 창이 보낸 말을 처리하는 가운데에는 없애지 않는다
            model?.closed()
        default: break
        }
    }

    private func keep() {
        let f = rect(id)
        try? "\(Int(f.minX)) \(Int(f.minY)) \(Int(f.width)) \(Int(f.height))".write(to: Sheet.place, atomically: true, encoding: .utf8)
    }

    /// 처음에는 가려 둔 채로 띄워 다 그린 뒤에 보인다. 깔고 처음 열 때는 몇 초가 걸려 하얀 창이 보였다. 끝내 못 그려도 창은 보인다
    func front() {
        visible = true
        if drawn { host_front(id); return }
        host_cloak(id, 1); host_visible(id, 1)
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in self?.reveal() }
    }
    private func reveal() {
        if drawn || id == 0 { return }
        drawn = true
        if visible { host_cloak(id, 0); host_front(id) }
    }
    func title(_ s: String) { host_title(id, s) }
    func js(_ code: String) { host_js(id, code) }
    func toast(_ s: String) { js("toast(\(quote(s)))") }
    func pickFile(_ done: @escaping (URL) -> Void) {
        var b = [CChar](repeating: 0, count: 4096)
        if host_pick(id, t("snd_file"), OwnSound.types.map { "*." + $0 }.joined(separator: ";"), &b, 4096) != 0 { done(URL(fileURLWithPath: String(cString: b))) }
    }
}

// MARK: - 소리와 알림

final class NSSound {
    private let file: URL
    private static weak var now: NSSound?
    init?(contentsOf u: URL, byReference: Bool) { if host_duration(shown(u)) <= 0 { return nil }; file = u }
    convenience init?(named n: String) {
        self.init(contentsOf: URL(fileURLWithPath: (ProcessInfo.processInfo.environment["SystemRoot"] ?? "C:\\Windows") + "\\Media\\\(n).wav"), byReference: true)
    }
    func play() -> Bool { NSSound.now = self; return host_play(shown(file)) != 0 }
    func stop() { if NSSound.now === self { host_stop(); NSSound.now = nil } }
    var isPlaying: Bool { NSSound.now === self && host_position() >= 0 }
    var currentTime: Double { NSSound.now === self ? max(0, host_position()) : 0 }
    var duration: Double { host_duration(shown(file)) }
    static func beep() { host_beep() }
}

/// 윈도우 알림. 설정에서 켠 사람에게만 카드와 함께 보낸다
final class Banner {
    static let one = Banner()
    let blocked = false   // 윈도우는 앱이 묻지 않는다. 끄는 것은 윈도우 설정에서 한다
    func check(_ done: @escaping () -> Void = {}) { DispatchQueue.main.async(execute: done) }
    func post(_ minute: Int, _ title: String, _ body: String) { host_toast(title, body) }
    func clear() { host_toast("", "") }
}

/// 화면을 읽어 주는 프로그램에 카드의 글을 알린다
func announce(_ say: String) { Island.now?.say(say) }

// MARK: - 앱

private var tray = ("Dynyamic", Int32(0))
private var acts: [() -> Void] = []

extension AlarmApp {
    func showTitle(_ text: String, red: Bool, icon: Bool, quiet: Bool) {
        tray = (icon || text.isEmpty ? t("app") : text, red ? 2 : quiet ? 1 : 0)
        host_tray(tray.0, tray.1)
    }

    fileprivate func openMenu() {
        acts = []
        func rows(_ lines: [Line], _ depth: Int) -> [String] {
            lines.flatMap { l -> [String] in
                if l.title.isEmpty { return ["0\t\(depth)\ts\t"] }
                if let a = l.act { acts.append(a) }
                let look = !l.sub.isEmpty ? "m" : l.act == nil ? "g" : ""
                return ["\(l.act == nil ? 0 : acts.count)\t\(depth)\t\(look)\t\(l.title.replacingOccurrences(of: "&", with: "&&").replacingOccurrences(of: "\t", with: " "))"] + rows(l.sub, depth + 1)
            }
        }
        host_menu(rows(menuLines(), 0).joined(separator: "\n"))
    }

    fileprivate func heard(_ what: String, _ text: String) -> Int32 {
        switch what {
        case "tray": openMenu()
        case "menu": if let i = Int(text), acts.indices.contains(i - 1) { acts[i - 1]() }
        case "signal": return Wire.known.contains(text) && Wire.obey(text) ? 1 : 0
        case "screens": screensChanged()
        case "theme": host_tray(tray.0, tray.1)
        case "beat": tick()   // 메뉴나 창을 붙잡고 있어도 알람은 간다. RunLoop을 돌리면 창 메시지를 꺼내 가서 메뉴를 누른 것이 사라진다
        case "end": ended = true
        case "noweb": log("WebView2 missing"); host_toast(t("app"), t("no_web"))
        default: break
        }
        return 0
    }
}

func quitApp() { ended = true }

func runApp() {
    Kit.sweep()
    guard host_init(wireName, shown(root), shown(exe.deletingLastPathComponent().appendingPathComponent("WebView2Loader.dll")), heard) != 0 else { log("window failed"); exit(1) }
    let app = AlarmApp()
    routes[0] = { app.heard($0, $1) }
    host_tray(tray.0, tray.1)
    app.begin()
    while !ended {
        syncZone()
        let next = RunLoop.main.limitDate(forMode: .default)?.timeIntervalSinceNow ?? 0.1
        host_step(min(max(next, 0), 0.1))
    }
    host_tray("", -1)
    exit(0)
}
