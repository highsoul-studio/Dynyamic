import AppKit
import CryptoKit
import UniformTypeIdentifiers
import WebKit

// 맥에만 있는 것 가운데 앱 없이도 쓰는 것: 경로, 자물쇠, 로그인 자동 실행, 명령 바로가기, 앱 바꾸기, 설정 창의 겉. 윈도우의 같은 것은 win/에 있다.

// 앱 묶음 안: Contents/MacOS/dynyamic (앱이자 명령), Contents/Resources (화면·문구·AI 안내문). 명령은 바로가기(~/.local/bin/dynyamic)로도 불린다
let resources = exe.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
let dataFolder = "Library/Application Support/Dynyamic"   // 홈 폴더 아래의 우리 자료 폴더
let slashes = "/"   // 이것이 들어 있으면 이름이 아니라 경로다
/// 사람에게 보여 줄 경로
func shown(_ u: URL) -> String { u.path }
/// 앱이 한 일을 적는다. 로그인 자동 실행은 표준 출력을 alarm.log로 보낸다
func jot(_ line: String) { print(line); fflush(stdout) }

/// 읽기만으로 본다. 파일을 열 수 없는 것과 앱이 쥐고 있는 것은 다르다
var systemLanguages: [String] { Locale.preferredLanguages }
func appRunning() -> Bool {
    let fd = open(root.appendingPathComponent(".lock").path, O_RDONLY)
    guard fd >= 0 else { return false }
    defer { close(fd) }
    return flock(fd, LOCK_SH | LOCK_NB) != 0 && errno == EWOULDBLOCK
}

/// 내려받은 앱을 옮기지 않고 열면 macOS가 임시 자리에서 돌린다. 그 경로를 등록하면 곧 사라지므로 먼저 옮기게 한다
func requireSettled() throws {
    if exe.path.contains("/AppTranslocation/") { throw CLIError(message: t("move_first")) }
}

/// 로그인 자동 실행 = LaunchAgents에 plist가 있는가. 꺼도 지금 켜진 앱은 그대로 두고 다음 로그인부터 적용된다.
enum LoginItem {
    static var url: URL { home.appendingPathComponent("Library/LaunchAgents/\(appID).plist") }
    static var isOn: Bool { FileManager.default.fileExists(atPath: url.path) }
    static func set(_ on: Bool) throws {
        let fm = FileManager.default
        guard on else { if isOn { try fm.removeItem(at: url) }; return }
        try requireSettled()
        let log = root.appendingPathComponent("alarm.log").path
        let plist: [String: Any] = ["Label": appID, "ProgramArguments": [exe.path], "RunAtLoad": true, "LimitLoadToSessionType": "Aqua",
            "KeepAlive": ["SuccessfulExit": false],   // 죽으면 다시 켜고, 사용자가 끄면 그대로 둔다
            "StandardOutPath": log, "StandardErrorPath": log]
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: url, options: .atomic)
    }
}

/// 터미널에서 이름만으로 부르는 명령: 앱 안의 실행 파일로 가는 바로가기
enum Shortcut {
    static var url: URL { home.appendingPathComponent(".local/bin/dynyamic") }
    private static var to: String? { try? FileManager.default.destinationOfSymbolicLink(atPath: url.path) }
    /// 우리가 놓은 것이면 true, 다른 것이 있으면 false, 비었으면 nil
    static var ours: Bool? { to.map { $0.hasSuffix(".app/Contents/MacOS/dynyamic") } ?? (FileManager.default.fileExists(atPath: url.path) ? false : nil) }
    /// 지금 이 앱을 가리키는가
    static var fresh: Bool { to == exe.path }
    static func put() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: url, withDestinationURL: exe)
    }
    static func remove() throws { try FileManager.default.removeItem(at: url) }
    static func needed() throws {}    // 맥의 안내문은 경로로 부르므로 바로가기가 없어도 된다
    static func changed() {}
    /// 셸에 그대로 적을 수 있는 경로. 띄어쓰기나 특수 문자가 있으면 작은따옴표로 싼다 (역슬래시로 적으면 Claude Code가 명령마다 허락을 묻는다)
    static var word: String {
        let p = exe.path, plain = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "/._-"))
        return p.unicodeScalars.allSatisfy(plain.contains) ? p : "'" + p.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

/// 다른 쪽이 함께 하지 못하게 쥔다. 이 프로세스가 끝날 때까지. 이미 다른 쪽이 쥐고 있으면 nil
func hold(_ f: URL) -> Int32? {
    let fd = open(f.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o644)
    if fd >= 0, flock(fd, LOCK_EX | LOCK_NB) == 0 { return fd }
    if fd >= 0 { close(fd) }
    return nil
}
func sha256(_ f: URL) -> String { SHA256.hash(data: FileManager.default.contents(atPath: f.path) ?? Data()).map { String(format: "%02x", $0) }.joined() }
func copyText(_ s: String) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string) }

/// 업데이트가 바꾸는 앱 한 벌: Dynyamic.app
enum Kit {
    static let app = resources.deletingLastPathComponent().deletingLastPathComponent(), name = "Dynyamic.app"
    static let bare: [String: String] = [:]     // 따로 돌려 보는 앱에게 넘길 환경
    private static func info(_ b: URL) -> [String: Any] { NSDictionary(contentsOf: b.appendingPathComponent("Contents/Info.plist")) as? [String: Any] ?? [:] }
    static func version(_ b: URL) -> String { info(b)["CFBundleShortVersionString"] as? String ?? "?" }
    static func tool(_ b: URL) -> URL { b.appendingPathComponent("Contents/MacOS/dynyamic") }
    static func zip(_ v: String) -> String { "Dynyamic-\(v).zip" }
    private static func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try p.run(); p.waitUntilExit()
        if p.terminationStatus != 0 { throw CLIError(message: t("upd_bad")) }
    }
    static func unpack(_ zip: URL, _ dir: URL) throws { try run("/usr/bin/ditto", ["-x", "-k", zip.path, dir.path]) }
    /// 우리 앱이고, 이 macOS에서 켜지고, 서명이 온전한가
    static func vet(_ new: URL) throws {
        let i = info(new)
        guard i["CFBundleIdentifier"] as? String == appID else { throw CLIError(message: t("upd_bad")) }
        if let min = i["LSMinimumSystemVersion"] as? String {
            let v = ProcessInfo.processInfo.operatingSystemVersion
            if Update.newer(min, than: "\(v.majorVersion).\(v.minorVersion)") { throw CLIError(message: t("upd_os", ["v": min])) }
        }
        try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", new.path])
    }
    /// 앱과 같은 디스크의 임시 폴더. 그래야 한 번에 바뀐다
    static func beside() throws -> URL { try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true) }
    static func swap(_ new: URL) throws { _ = try FileManager.default.replaceItemAt(app, withItemAt: new, options: .usingNewMetadataOnly) }
    /// 이 자리의 앱으로 켜져 있는 것. 다른 곳에 있는 앱은 건드리지 않는다
    private static var running: [NSRunningApplication] { NSRunningApplication.runningApplications(withBundleIdentifier: appID).filter { $0.bundleURL?.resolvingSymlinksInPath().path == app.path && $0.processIdentifier != getpid() } }
    static var alive: Bool { !running.isEmpty }
    static func kill() { running.forEach { $0.forceTerminate() } }
}

/// 창 밖의 것을 연다: 릴리스 페이지, 라이선스, macOS의 알림 설정
func openOutside(_ what: String) {
    switch what {
    case "releases": NSWorkspace.shared.open(URL(string: "https://github.com/highsoul-studio/Dynyamic/releases")!)
    case "license": NSWorkspace.shared.open(resources.appendingPathComponent("LICENSE.txt"))
    default: NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=" + appID)!)
    }
}

/// 설정 창의 겉: 창 하나와 웹 화면 하나
final class Sheet: NSObject, WKScriptMessageHandlerWithReply, WKNavigationDelegate, NSWindowDelegate {
    let window: NSWindow, web: WKWebView
    private weak var model: SettingsModel?

    init(_ m: SettingsModel) {
        model = m
        let cfg = WKWebViewConfiguration()
        let v = Page(frame: NSRect(x: 0, y: 0, width: 820, height: 640), configuration: cfg)
        v.registerForDraggedTypes([.fileURL])
        v.onDrop = { [weak m] in m?.adopt($0) }
        v.setValue(false, forKey: "drawsBackground")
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
        if !w.setFrameUsingName("settings") { w.center() }
        w.setFrameAutosaveName("settings")     // 옮기거나 키운 자리를 기억한다
        (window, web) = (w, v)
        super.init()
        cfg.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "app")
        v.navigationDelegate = self
        w.delegate = self
        let dir = resources.appendingPathComponent("web")
        v.loadFileURL(dir.appendingPathComponent("settings.html"), allowingReadAccessTo: dir)
    }

    var visible: Bool { window.isVisible }
    func front() { NSApp.activate(ignoringOtherApps: true); window.makeKeyAndOrderFront(nil) }
    func title(_ s: String) { window.title = s }
    func js(_ code: String) { web.evaluateJavaScript(code) }
    func toast(_ s: String) { web.callAsyncJavaScript("toast(text)", arguments: ["text": s], in: nil, in: .page) }
    func pickFile(_ done: @escaping (URL) -> Void) {
        let p = NSOpenPanel()
        p.allowedContentTypes = OwnSound.types.compactMap { UTType(filenameExtension: $0) }
        p.beginSheetModal(for: window) { if $0 == .OK, let f = p.url { done(f) } }
    }

    func windowWillClose(_ n: Notification) {
        web.configuration.userContentController.removeAllScriptMessageHandlers()
        model?.closed()
    }
    func windowDidBecomeKey(_ n: Notification) { model?.onFront() }
    func webView(_ v: WKWebView, didFinish _: WKNavigation!) { model?.loaded(true) }
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { model?.loaded(false); v.reload() }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        model?.handle(m.body as? [String: Any] ?? [:]) { replyHandler($0, nil) }
    }
}
extension SettingsModel {
    var window: NSWindow? { sheet?.window }
    var web: WKWebView? { sheet?.web }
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

/// 앱과 설정을 휴지통으로 보내고 끝낸다
func leave() {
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
