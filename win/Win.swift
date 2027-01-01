import Foundation
import Host

// 앱 없이도 쓰는 것 가운데 윈도우에만 있는 것. 맥의 같은 이름은 Sources/Mac.swift에 있다.
// 윈도우 API는 부르지 않는다. 모두 host.cpp의 host_ 함수로 시킨다.

let resources = exe.deletingLastPathComponent().appendingPathComponent("resources")
let dataFolder = "AppData/Local/Dynyamic"
let slashes = "/\\:"
/// 앱이 한 일을 alarm.log에 적는다. 1MB를 넘으면 새로 시작한다
func jot(_ line: String) {
    let f = root.appendingPathComponent("alarm.log"), d = Data((line + "\r\n").utf8)
    if let h = try? FileHandle(forWritingTo: f), let n = try? h.seekToEnd(), n < 1_000_000 { try? h.write(contentsOf: d) } else { try? d.write(to: f) }
}
/// 경로는 역빗금으로 쓴다. 사람과 레지스트리와 명령이 모두 그렇게 읽는다
func shown(_ u: URL) -> String {
    let p = u.path.replacingOccurrences(of: "/", with: "\\")
    return p.hasPrefix("\\") && p.dropFirst(2).hasPrefix(":") ? String(p.dropFirst()) : p
}
private func same(_ a: String, _ b: String) -> Bool {
    func key(_ s: String) -> String { var s = s.trimmingCharacters(in: CharacterSet(charactersIn: "\" ")).replacingOccurrences(of: "/", with: "\\").lowercased(); while s.hasSuffix("\\") { s.removeLast() }; return s }
    return key(a) == key(b)
}
/// host가 채워 주는 글
private func text(_ size: Int, _ fill: (UnsafeMutablePointer<CChar>, Int32) -> Int32) -> (Int32, String) {
    var b = [CChar](repeating: 0, count: size)
    let r = fill(&b, Int32(size))
    return (r, String(decoding: b.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self))
}

/// 자료 폴더마다 다른 이름. 신호와 시험용 레지스트리에 쓴다
let wireName = "dynyamic-" + String(shown(root).lowercased().utf8.reduce(14695981039346656037 as UInt64) { ($0 ^ UInt64($1)) &* 1099511628211 }, radix: 16)

func appRunning() -> Bool { host_locked(shown(root.appendingPathComponent(".lock"))) != 0 }
private var zone = ""
/// 시간대를 윈도우에 물어 달력과 시각 글에 넣는다. 켜 둔 채 바뀌면 다시 넣는다
func syncZone() {
    let id = text(64) { host_zone($0, $1) }.1
    guard id != zone, let z = TimeZone(identifier: id) else { return }
    zone = id
    gregorian.timeZone = z
    NSTimeZone.default = z   // DateFormatter가 쓴다
}
/// 윈도우 화면의 언어. Swift의 Locale은 늘 영어라고 답한다
var systemLanguages: [String] { text(400) { host_languages($0, $1) }.1.components(separatedBy: ";").filter { !$0.isEmpty } }
func requireSettled() throws {}    // 맥은 옮기지 않은 앱을 임시 자리에서 켜지만 윈도우는 그러지 않는다

/// 사용자의 레지스트리. 홈을 바꿔 시험할 때는 따로 둔 곳을 쓴다. 실제 로그인 목록과 PATH는 건드리지 않는다
private enum Reg {
    static let test = ProcessInfo.processInfo.environment["DYNYAMIC_HOME"] == nil ? nil : "Software\\Dynyamic\\Test\\\(wireName)\\"
    static let run = test.map { $0 + "Run" } ?? "Software\\Microsoft\\Windows\\CurrentVersion\\Run"
    static let env = test.map { $0 + "Environment" } ?? "Environment"
    static let own = test.map { $0 + "Own" } ?? "Software\\Dynyamic"
    static func get(_ key: String, _ name: String) throws -> String? {
        let (r, s) = text(200_000) { host_reg_get(key, name, $0, $1) }
        if r < 0 { throw CLIError(message: t("reg_bad", ["file": key + "\\" + name])) }
        return r == 1 ? s : nil
    }
    static func set(_ key: String, _ name: String, _ value: String, expand: Bool = false) throws {
        if host_reg_set(key, name, value, expand ? 1 : 0) == 0 { throw CLIError(message: t("reg_bad", ["file": key + "\\" + name])) }
    }
    /// 앱 안에서 업데이트하면 윈도우의 「설치된 앱」에는 옛 버전이 남는다. 켤 때 맞춘다
    static func tell(_ version: String) {
        let key = "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\studio.highsoul.dynyamic_is1", name = "DisplayVersion"
        guard test == nil, FileManager.default.fileExists(atPath: Kit.uninstaller.path), let was = try? get(key, name), was != version else { return }
        try? set(key, name, version)
    }
}

/// 로그인할 때 켠다. 작업 관리자의 시작 앱에서 끈 것도 꺼진 것으로 본다
/// Store에서 받은 앱이 쓴 목록은 윈도우가 보지 못한다. 그때는 StartupTask로 켜고 끈다
let package = text(1000) { host_package($0, $1) }.1, fromStore = !package.isEmpty
enum LoginItem {
    static var url: URL { Kit.app }
    private static let off = "Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run"
    static var isOn: Bool { fromStore && Reg.test == nil ? host_startup(-1) == 1 : (try? Reg.get(Reg.run, "Dynyamic")) ?? nil != nil && (Reg.test != nil || host_reg_off(off, "Dynyamic") == 0) }
    static func set(_ on: Bool) throws {
        if fromStore && Reg.test == nil {
            if on != (host_startup(on ? 1 : 0) == 1) { launch("ms-settings:startupapps"); throw CLIError(message: t("login_off")) }     // 사용자가 끈 것은 앱이 다시 켤 수 없다
            return
        }
        try Reg.set(Reg.run, "Dynyamic", on ? "\"\(shown(Kit.tool(Kit.app)))\"" : "")
        if Reg.test == nil { _ = host_reg_set(off, "Dynyamic", "", 0) }
    }
}

/// 터미널과 AI가 이름만으로 부르게 앱의 폴더를 사용자의 PATH에 넣는다. Store에서 받은 앱은 윈도우가 이름을 만들어 준다
enum Shortcut {
    private static let store = fromStore
    static var url: URL { found ?? Kit.app.appendingPathComponent("dynyamic.exe") }
    private static func entries() throws -> [String] { (try Reg.get(Reg.env, "Path") ?? "").components(separatedBy: ";").filter { !$0.isEmpty } }
    /// %USERPROFILE% 같은 것을 풀어서 본다. 쓸 때는 원래 글을 그대로 둔다
    private static func plain(_ s: String) -> String {
        ProcessInfo.processInfo.environment.reduce(s) { $1.key.isEmpty ? $0 : $0.replacingOccurrences(of: "%\($1.key)%", with: $1.value, options: .caseInsensitive) }
    }
    private static var found: URL? {
        (try? entries())?.map { URL(fileURLWithPath: plain($0)).appendingPathComponent("dynyamic.exe") }.first { FileManager.default.fileExists(atPath: $0.path) }
    }
    static var ours: Bool? { store ? true : found.map { Kit.id($0.deletingLastPathComponent()) == appID } }
    static var fresh: Bool { store || found.map { same(shown($0.deletingLastPathComponent()), shown(Kit.app)) } == true }
    /// 우리가 넣은 줄만 고친다. 앱을 옮긴 뒤에도 알아보게 넣은 글을 따로 적어 둔다
    private static func write(_ add: String?) throws {
        if store { return }
        let old = try entries(), mine = try Reg.get(Reg.own, "Path"), here = shown(Kit.app)
        let new = old.filter { e in !same(e, here) && mine.map { !same(e, $0) } != false } + [add].compactMap { $0 }
        if new != old { try Reg.set(Reg.env, "Path", new.joined(separator: ";"), expand: true) }
        try Reg.set(Reg.own, "Path", add ?? "")
    }
    static func put() throws { try write(shown(Kit.app)) }
    static func remove() throws { try write(nil) }
    /// 안내문은 이름만 부르므로 PATH에 없으면 AI가 앱을 찾지 못한다
    static func needed() throws {
        if fresh { return }
        if ours == false { throw CLIError(message: t("ai_exists", ["path": shown(url)])) }
        try put(); changed()
    }
    static func changed() { if Reg.test == nil, !store { host_env_changed() } }
    static let word = "dynyamic"
}

/// 프로그램이 끝날 때까지 이 파일을 혼자 쓴다
func hold(_ f: URL) -> Int32? { host_lock(shown(f)) == 0 ? nil : 1 }

func sha256(_ f: URL) -> String { text(65) { p, _ in host_sha256(shown(f), p) }.1 }
func copyText(_ s: String) { _ = host_copy(s) }

/// 글은 모두 Base64로 넘긴다. 따옴표나 한글이 든 경로도 그대로 간다
private func shell(_ script: String, wait: Double) -> Int32 {
    let code = Data(script.utf16.flatMap { [UInt8($0 & 255), UInt8($0 >> 8)] }).base64EncodedString()
    let dir = ProcessInfo.processInfo.environment["SystemRoot"] ?? "C:\\Windows"
    return host_run(dir + "\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-EncodedCommand", code].joined(separator: "\n"), "", wait)
}
private func quoted(_ s: String) -> String { "'" + s.map { "'\u{2018}\u{2019}\u{201A}\u{201B}".contains($0) ? "\($0)\($0)" : "\($0)" }.joined() + "'" }

/// 앱 폴더 하나를 다루는 것. 폴더에는 실행 파일 둘(앱 DynyamicApp.exe, 명령 dynyamic.exe)과 DLL, resources가 있다.
/// resources/app.json의 files가 우리 파일의 목록이다. 사용자가 다른 파일과 섞어 두었어도 목록에 있는 것만 바꾸거나 지운다.
/// 이미 나간 앱이 다음 앱의 app.json을 읽으므로 id·version·os·arch·files의 이름과 뜻은 바꾸지 않는다
enum Kit {
    static let app = exe.deletingLastPathComponent(), name = "Dynyamic"
    static let uninstaller = app.appendingPathComponent("unins000.exe")     // 설치 파일(win/setup)로 깔았을 때만 있다
    static let bare = ProcessInfo.processInfo.environment.filter { !$0.key.uppercased().hasPrefix("DYNYAMIC_") }
    private static func info(_ b: URL) -> [String: Any] {
        (try? Data(contentsOf: b.appendingPathComponent("resources/app.json"))).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    }
    static func id(_ b: URL) -> String? { info(b)["id"] as? String }
    static func files(_ b: URL) -> [String] { (info(b)["files"] as? [String] ?? []).filter { !$0.contains("..") && !$0.contains(":") && !$0.hasPrefix("/") && !$0.contains("\\") } }
    static func version(_ b: URL) -> String { info(b)["version"] as? String ?? "?" }
    static func tool(_ b: URL) -> URL { b.appendingPathComponent("DynyamicApp.exe") }
    private static let arch = info(app)["arch"] as? String ?? "?"
    static func zip(_ v: String) -> String { "Dynyamic-\(v)-windows-\(arch).zip" }

    static func unpack(_ zip: URL, _ dir: URL) throws {
        let r = shell("$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::ExtractToDirectory(\(quoted(shown(zip))), \(quoted(shown(dir))))", wait: 180)
        if r != 0 { throw CLIError(message: t("upd_bad")) }
    }
    static func vet(_ new: URL) throws {
        let i = info(new), list = files(new)
        guard i["id"] as? String == appID, i["arch"] as? String == arch, list.contains("DynyamicApp.exe"), list.contains("dynyamic.exe"),
              list.allSatisfy({ FileManager.default.fileExists(atPath: new.appendingPathComponent($0).path) }) else { throw CLIError(message: t("upd_bad")) }
        let v = ProcessInfo.processInfo.operatingSystemVersion, need = i["os"] as? String ?? "0"
        if need.compare("\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)", options: .numeric) == .orderedDescending { throw CLIError(message: t("upd_os", ["v": need])) }
    }

    /// 앱 옆의 빈 폴더. 같은 디스크라야 쓰고 있는 파일도 이름을 바꿔 치울 수 있다
    static func beside() throws -> URL {
        let d = app.deletingLastPathComponent().appendingPathComponent(".Dynyamic-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: false)
        return d
    }
    /// 파일을 하나씩 옮긴다. 켜져 있는 프로그램의 파일은 지울 수 없지만 이름은 바꿀 수 있다
    static func swap(_ new: URL) throws {
        let fm = FileManager.default, old = try beside()
        var moved: [(URL, URL)] = []
        func move(_ from: URL, _ to: URL, _ f: String) throws {
            let a = from.appendingPathComponent(f), b = to.appendingPathComponent(f)
            try fm.createDirectory(at: b.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.moveItem(at: a, to: b)
            moved.append((a, b))
        }
        let list = files(new)      // 옮기고 나면 읽을 수 없다
        do {
            for f in Set(files(app)).union(list) where fm.fileExists(atPath: app.appendingPathComponent(f).path) { try move(app, old, f) }
            for f in list { try move(new, app, f) }
        } catch {
            for (a, b) in moved.reversed() { try? fm.moveItem(at: b, to: a) }
            try? fm.removeItem(at: old)
            throw error
        }
        try? fm.removeItem(at: old)     // 쓰고 있는 것은 남는다. 다음에 켤 때 sweep이 치운다
    }
    /// 앱을 바꾸고 남은 것을 치운다. 바꾸는 중이면 그대로 둔다
    static func sweep() {
        Reg.tell(version(app))
        let fm = FileManager.default, up = app.deletingLastPathComponent(), f = root.appendingPathComponent(".update")
        let left = ((try? fm.contentsOfDirectory(at: up, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent.hasPrefix(".Dynyamic-") }
        if left.isEmpty { return }
        let h = host_lock(shown(f))
        guard h != 0 else { return }
        left.forEach { try? fm.removeItem(at: $0) }
        host_unlock(h)
    }
    static var alive: Bool { host_running(shown(tool(app)), 0) > 0 }
    static func kill() { _ = host_running(shown(tool(app)), 1) }
}

func openOutside(_ what: String) {
    let link = switch what {
    case "store": "ms-windows-store://downloadsandupdates"
    case "releases": "https://github.com/highsoul-studio/Dynyamic/releases"
    case "license": shown(resources.appendingPathComponent("LICENSE.txt"))
    default: "ms-settings:notifications"
    }
    launch(link)
}
/// 윈도우 설정은 뜨는 데 몇 초가 걸리고, 기다리면 앱이 그동안 멈춘다. 명령은 끝나면 여는 일도 끊기니 기다린다
private func launch(_ link: String) {
    if CommandLine.arguments.count > 1 { _ = host_open(link) } else { Thread.detachNewThread { _ = host_open(link) } }
}

/// 자료 폴더와 앱을 휴지통으로 보내고 끝낸다. 켜져 있는 프로그램은 버릴 수 없으므로, 앱이 끝나기를 기다렸다가 버리는 것을 따로 켜 둔다
func leave() {
    let fm = FileManager.default, own = Set(Kit.files(Kit.app).map { $0.components(separatedBy: "/")[0] })
    let top = (try? fm.contentsOfDirectory(atPath: Kit.app.path)) ?? []
    let ours = top.allSatisfy(own.contains) ? [Kit.app] : own.map(Kit.app.appendingPathComponent)     // 다른 파일이 섞여 있으면 우리 것만
    let list = (fromStore ? [root] : [root] + ours).map { quoted(shown($0)) }.joined(separator: ",")
    let gone = quoted(shown(Kit.uninstaller))     // 설치 파일로 깔았으면 시작 메뉴와 「설치된 앱」에서도 뺀다
    // 폴더 안의 파일을 누가 쓰고 있으면 폴더의 이름을 바꿀 수 없다. 바꿔 보고 될 때 버려야 「사용 중」이라는 창이 뜨지 않는다
    _ = shell("""
    Set-Location $env:SystemRoot
    try { (Get-Process -Id \(ProcessInfo.processInfo.processIdentifier) -ErrorAction Stop).WaitForExit(20000) | Out-Null } catch {}
    Add-Type -AssemblyName Microsoft.VisualBasic
    foreach ($p in @(\(list))) { for ($i = 0; $i -lt 80 -and (Test-Path -LiteralPath $p); $i++) { try {
      $q = $p + '.gone'
      if (Test-Path -LiteralPath $p -PathType Container) { [IO.Directory]::Move($p, $q); [IO.Directory]::Move($q, $p); [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($p, 'OnlyErrorDialogs', 'SendToRecycleBin') }
      else { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($p, 'OnlyErrorDialogs', 'SendToRecycleBin') }
    } catch { Start-Sleep -Milliseconds 250 } } }
    \(fromStore ? "Remove-AppxPackage \(quoted(package))" : "")
    if (Test-Path -LiteralPath \(gone)) { Start-Process \(gone) '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' }
    """, wait: 0)
    quitApp()
}
