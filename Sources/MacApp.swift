import AppKit
import WebKit

// 앱에서 맥에만 있는 것: 메뉴 막대, 앱과 명령이 주고받는 신호, 앱을 켜고 끄기. 윈도우의 같은 것은 win/에 있다.

/// 묶음 안의 실행 파일로 불렸는가
let openedAsApp = CommandLine.arguments[0].contains(".app/Contents/MacOS/")

func waitUntil(_ sec: Double, _ done: () -> Bool) {
    let until = Date() + sec
    while !done(), Date() < until { RunLoop.current.run(mode: .default, before: Date() + 0.05); usleep(10_000) }
}

/// 명령과 앱이 주고받는 신호. 자료 폴더마다 따로라 시험용 앱과 섞이지 않는다
enum Wire {
    private static var center: DistributedNotificationCenter { .default() }
    private static func note(_ what: String) -> Notification.Name { Notification.Name(appID + ".show." + what) }
    private static func post(_ what: String) { center.postNotificationName(note(what), object: root.path, userInfo: nil, deliverImmediately: true) }

    /// 앱에 시키고 답을 기다린다. 했으면 true, 지금은 못 하면 false, 답이 없으면 nil
    static func send(_ what: String) -> Bool? {
        var answer: Bool?
        let hear = [("got", true), ("no", false)].map { n, v in center.addObserver(forName: note(n), object: root.path, queue: nil) { _ in answer = v } }
        defer { hear.forEach(center.removeObserver) }
        post(what)
        waitUntil(3) { answer != nil }
        return answer
    }
    /// 답을 기다리지 않고 시킨다
    static func poke(_ what: String) { post(what); Thread.sleep(forTimeInterval: 0.2) }

    static func listen(_ whats: [String], _ obey: @escaping (String) -> Bool) {
        for what in whats { center.addObserver(forName: note(what), object: root.path, queue: .main) { _ in post(obey(what) ? "got" : "no") } }
    }
    /// 다 켜져서 신호를 듣기 시작했다
    static func up() { post("up") }

    /// 앱을 켜고, 다 켜졌는지 볼 수 있는 것을 wait에 넘긴다.
    /// 앱은 켜졌다는 표시(자물쇠)를 남기고 조금 뒤부터 신호를 듣는다. 듣기 시작했다는 말까지 기다려야 바로 다음 명령이 헛돌지 않는다
    static func start(_ env: [String], wait: (() -> Bool) -> Bool) throws -> Bool {
        var up = false
        let hear = center.addObserver(forName: note("up"), object: root.path, queue: nil) { _ in up = true }
        defer { center.removeObserver(hear) }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = ["-n", Kit.app.path] + env.flatMap { ["--env", $0] }
        try p.run(); p.waitUntilExit()
        return wait { up }
    }
}

func mouse() -> NSPoint { NSEvent.mouseLocation }

func quitApp() { NSApp.terminate(nil) }

private let delegate = AlarmApp()
private var item: NSStatusItem!

func runApp() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    app.delegate = delegate
    app.run()
}

extension AlarmApp: NSApplicationDelegate, NSMenuDelegate, WKScriptMessageHandler {
    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        NSApp.mainMenu = editMenu()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.screensChanged() }
        begin()
    }

    // 켜져 있는 앱을 다시 열면(Finder·Spotlight) 설정 창을 띄운다
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { openSettings(); return false }

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        if let action = m.body as? String { press(action) }
    }

    func showTitle(_ text: String, red: Bool, icon: Bool, quiet: Bool) {
        var attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .semibold)]
        if red { attrs[.foregroundColor] = NSColor.systemRed }
        item.button?.image = icon ? menuMark(quiet: quiet, text) : nil
        item.button?.toolTip = text
        item.button?.attributedTitle = NSAttributedString(string: icon ? "" : text, attributes: attrs)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        fill(menu, menuLines())
    }

    private func fill(_ menu: NSMenu, _ lines: [Line]) {
        for l in lines {
            if l.title.isEmpty { menu.addItem(.separator()); continue }
            let i = NSMenuItem(title: l.title, action: l.act == nil ? nil : #selector(pick(_:)), keyEquivalent: l.key)
            i.target = self
            i.representedObject = l.act
            if !l.sub.isEmpty {
                let sub = NSMenu()
                fill(sub, l.sub)
                i.submenu = sub
            }
            menu.addItem(i)
        }
    }

    @objc private func pick(_ i: NSMenuItem) { (i.representedObject as? () -> Void)?() }

    /// 메뉴 막대 앱에는 편집 메뉴가 없어서 입력 칸의 ⌘C·⌘V와 ⌘W가 안 된다. 보이지 않는 메뉴로 넣어 준다.
    private func editMenu() -> NSMenu {
        let main = NSMenu(), holder = NSMenuItem(), m = NSMenu()
        for (title, sel, key) in [("Undo", "undo:", "z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"),
                                  ("Select All", "selectAll:", "a"), ("Close", "performClose:", "w")] {
            m.addItem(NSMenuItem(title: title, action: Selector((sel)), keyEquivalent: key))
        }
        holder.submenu = m
        main.addItem(holder)
        return main
    }
}
