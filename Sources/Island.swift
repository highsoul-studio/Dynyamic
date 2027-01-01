import AppKit
import WebKit

/// 화면 하나의 노치 자리. 노치가 없는 화면은 위쪽 가운데(높이 0)에서 같은 모양이 내려온다
struct Notch: Equatable {
    var screen: NSRect, rect: NSRect
    var real: Bool { rect.height > 0 }
    /// 마우스를 올리면 열리는 자리. 노치가 없으면 화면 맨 위 끝 2pt만. 커서가 맨 위에 닿으면 y가 maxY와 같아져서 1pt 더 잡는다
    var hot: NSRect { let h = real ? rect.height : 2; return NSRect(x: rect.minX, y: screen.maxY - h, width: rect.width, height: h + 1) }

    static func all() -> [Notch] { NSScreen.screens.map { Notch($0) } }
    /// 화면 배치. 바뀌었는지 견주는 데 쓴다
    static func layout() -> String { NSScreen.screens.map { NSStringFromRect($0.frame) + "\($0.safeAreaInsets.top)" }.joined(separator: "|") }

    init(_ s: NSScreen) {
        screen = s.frame
        let f = s.frame, h = s.safeAreaInsets.top
        if h > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            rect = NSRect(x: f.minX + l.width, y: f.maxY - h, width: f.width - l.width - r.width, height: h)
        } else {
            rect = NSRect(x: f.midX - 110, y: f.maxY, width: 220, height: 0)
        }
    }
}

final class Panel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(_ frame: NSRect, level: Int) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.level = NSWindow.Level(rawValue: level)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
    }
}

// 앞에 있지 않은 창에서도 첫 클릭으로 버튼이 눌리게 한다
final class Web: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// 노치에서 늘어나는 검은 섬. 화면마다 하나씩 미리 만들어 두고(새로 띄우면 1초 넘게 걸릴 때가 있다) 쓸 때만 보인다.
/// 창은 보이는 크기만큼만 두어 옆의 메뉴 막대를 가리지 않는다. 웹뷰는 늘 같은 크기로 창의 위쪽 가운데에 맞춰, 창 크기가 바뀌어도 그림이 튀지 않는다
final class Island: NSObject, WKNavigationDelegate {
    static let flare: CGFloat = 12                              // 위쪽 모서리가 화면 끝으로 번지는 폭(alarm.html 과 같은 값)
    static let canvas = NSSize(width: 844, height: 500)         // 가장 큰 모양이 들어가는 크기
    static let level = NSWindow.Level.screenSaver.rawValue + 1  // 메뉴 막대보다 위
    let notch: Notch
    private let window: Panel, web: Web
    private let page: URL
    private var gen = 0, last = "", loaded = false

    init(_ n: Notch, page: URL, handler: WKScriptMessageHandler) {
        notch = n
        self.page = page
        window = Panel(NSRect(x: n.rect.midX, y: n.screen.maxY - 1, width: 1, height: 1), level: Island.level)
        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(handler, name: "act")
        web = Web(frame: NSRect(origin: .zero, size: Island.canvas), configuration: cfg)
        super.init()
        web.setValue(false, forKey: "drawsBackground")
        web.navigationDelegate = self
        window.contentView = NSView()
        window.contentView!.addSubview(web)
        send(["kind": "idle"])
    }

    var frame: NSRect { window.frame }
    /// 캐릭터를 누른 것처럼
    func poke() { web.evaluateJavaScript("playing?.poke()") }

    func show(_ payload: [String: Any], size: NSSize) {
        gen += 1
        let g = gen, now = window.isVisible ? window.frame.size : .zero
        let full = NSSize(width: size.width + Island.flare * 2, height: size.height)
        place(NSSize(width: max(now.width, full.width), height: max(now.height, full.height)))   // 줄어드는 동안에는 큰 채로 둔다
        send(payload.merging(["w": size.width, "h": size.height]) { $1 })
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in if let self, self.gen == g { self.place(full) } }
    }

    func close() {
        guard window.isVisible else { return }
        gen += 1
        let g = gen
        window.ignoresMouseEvents = true
        send(["kind": "idle"])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in if let self, self.gen == g { self.window.orderOut(nil) } }
    }

    /// 화면 배치가 바뀌어 버릴 때
    func discard() {
        gen += 1
        window.orderOut(nil)
        web.configuration.userContentController.removeScriptMessageHandler(forName: "act")
    }

    private func place(_ s: NSSize) {
        window.ignoresMouseEvents = false
        window.setFrame(NSRect(x: notch.rect.midX - s.width / 2, y: notch.screen.maxY - s.height, width: s.width, height: s.height), display: true)
        web.setFrameOrigin(NSPoint(x: (s.width - Island.canvas.width) / 2, y: s.height - Island.canvas.height))
    }

    private func send(_ payload: [String: Any]) {
        let p = payload.merging(["nw": notch.rect.width, "nh": notch.rect.height]) { $1 }
        last = try! JSONSerialization.data(withJSONObject: p).base64EncodedString()
        guard loaded else { load(); return }
        web.evaluateJavaScript("show('\(last)')") { [weak self] _, e in if e != nil { self?.load() } }
    }

    // 첫 내용은 주소의 # 뒤로 넘긴다. 알람이 안 뜨는 일이 없게, 화면 프로세스가 죽거나 답하지 않으면 마지막 내용으로 다시 연다
    private func load() {
        loaded = false
        var url = URLComponents(url: page, resolvingAgainstBaseURL: false)!
        url.fragment = last
        web.loadFileURL(url.url!, allowingReadAccessTo: page.deletingLastPathComponent())
    }
    func webView(_ w: WKWebView, didFinish _: WKNavigation!) {
        loaded = true
        web.evaluateJavaScript("show('\(last)')")   // 읽는 사이에 내용이 바뀌었을 수 있다(같은 내용이면 화면이 무시한다)
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { load() }
}

/// 카드 뒤에서 화면을 어둡게 하는 막
final class Dim {
    private let panel: NSPanel

    init(_ n: Notch, shown: Bool) {
        panel = Panel(n.screen, level: Island.level - 1)
        panel.backgroundColor = NSColor(calibratedRed: 0.05, green: 0.08, blue: 0.09, alpha: 0.55)
        panel.ignoresMouseEvents = true   // 뒤쪽 창을 그대로 클릭할 수 있게
        panel.alphaValue = shown ? 1 : 0
        panel.orderFrontRegardless()
        panel.animator().alphaValue = 1
    }
    func close() { panel.orderOut(nil) }
}

/// 화면을 읽어 주는 기능(VoiceOver)에게 말한다
func announce(_ say: String) {
    NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                         userInfo: [.announcement: say, .priority: NSAccessibilityPriorityLevel.high.rawValue])
}

/// 메뉴 막대에 뜨는 귀 달린 시계. 조용히 하는 동안에는 바늘 대신 빗금이다(귀까지 가로지르면 고양이로 안 보인다). 색은 시스템이 막대에 맞춰 입힌다
func menuMark(quiet: Bool, _ label: String) -> NSImage {
    let img = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
        let k = NSAffineTransform(); k.scale(by: 0.18); k.concat()   // 100칸 그림
        func p(_ x: Double, _ y: Double) -> NSPoint { NSPoint(x: x, y: y) }
        NSColor.black.set()
        let ears = NSBezierPath()
        ears.move(to: p(20, 44)); ears.curve(to: p(19, 8), controlPoint1: p(14, 26), controlPoint2: p(13, 12)); ears.curve(to: p(46, 23), controlPoint1: p(27, 6), controlPoint2: p(38, 14)); ears.close()
        ears.move(to: p(80, 44)); ears.curve(to: p(81, 8), controlPoint1: p(86, 26), controlPoint2: p(87, 12)); ears.curve(to: p(54, 23), controlPoint1: p(73, 6), controlPoint2: p(62, 14)); ears.close()
        ears.fill()
        let ring = NSBezierPath(ovalIn: NSRect(x: 16, y: 22, width: 68, height: 68)); ring.lineWidth = 9.5; ring.stroke()
        let hand = NSBezierPath(); hand.lineWidth = 8.5; hand.lineCapStyle = .round; hand.lineJoinStyle = .round
        if quiet { hand.move(to: p(28, 34)); hand.line(to: p(72, 78)) } else { hand.move(to: p(50, 39)); hand.line(to: p(50, 57)); hand.line(to: p(62, 64)) }
        hand.stroke()
        return true
    }
    img.isTemplate = true
    img.accessibilityDescription = label
    return img
}
