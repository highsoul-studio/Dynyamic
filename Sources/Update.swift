import AppKit
import CryptoKit

/// 새 버전을 GitHub 릴리스에서 찾아 받고, 맞는 것인지 본 뒤 이 앱을 그 자리에서 바꾼다.
/// 앱이 인터넷에 나가는 것은 여기뿐이다. 사용자가 버튼이나 명령으로 시킬 때, 그리고 「새 버전 알려 주기」를 켜 두었을 때 하루 한 번 있는지만 묻는다. 보내는 것은 없다
struct Release: Decodable {
    struct Asset: Decodable { var name: String, browser_download_url: URL, digest: String? }
    var tag_name: String, assets: [Asset]
    var version: String { tag_name.hasPrefix("v") ? String(tag_name.dropFirst()) : tag_name }
}

enum Update {
    static let app = resources.deletingLastPathComponent().deletingLastPathComponent()
    static func info(_ b: URL) -> [String: Any] { NSDictionary(contentsOf: b.appendingPathComponent("Contents/Info.plist")) as? [String: Any] ?? [:] }
    static func version(_ b: URL) -> String { info(b)["CFBundleShortVersionString"] as? String ?? "?" }
    static var current: String { version(app) }
    static func newer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }

    /// 시험할 때는 DYNYAMIC_FEED로 다른 곳(file://)을 본다
    private static let feed = ProcessInfo.processInfo.environment["DYNYAMIC_FEED"].flatMap(URL.init) ?? URL(string: "https://api.github.com/repos/highsoul-studio/Dynyamic/releases/latest")!

    /// 다 받을 때까지 기다린다. 앱에서는 뒤에서 부른다
    private static func get(_ u: URL) throws -> Data {
        var out: Result<Data, Error> = .failure(CLIError(message: "")), done = DispatchSemaphore(value: 0)
        URLSession(configuration: .ephemeral).dataTask(with: URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)) { d, r, e in
            let code = (r as? HTTPURLResponse)?.statusCode ?? 200
            out = e.map { .failure(CLIError(message: t("upd_net", ["err": $0.localizedDescription]))) }
                ?? (code == 200 ? .success(d ?? Data()) : .failure(CLIError(message: code == 404 ? t("upd_none") : t("upd_net", ["err": "HTTP \(code)"]))))
            done.signal()
        }.resume()
        done.wait()
        return try out.get()
    }

    /// 지금보다 새 버전이 있으면 그것을, 없으면 nil
    static func find() throws -> Release? {
        let d = try get(feed)
        guard let r = try? JSONDecoder().decode(Release.self, from: d) else { throw CLIError(message: t("upd_bad")) }
        return newer(r.version, than: current) ? r : nil
    }

    private static func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try p.run(); p.waitUntilExit()
        if p.terminationStatus != 0 { throw CLIError(message: t("upd_bad")) }
    }

    // 바꾸기 전의 앱과 파일. 새 앱이 잘 켜지면 앱은 지우고 파일의 사본은 다음 업데이트까지 둔다
    private static let backup = root.appendingPathComponent("backup"), files = ["settings.json", "today.json"]

    /// 업데이트가 지켜야 하는 것. 꾸밈이나 화면 문구는 새 버전에서 달라질 수 있어 견주지 않는다(견주면 소품 하나를 뺀 버전으로 영영 업데이트하지 못한다)
    private struct Alarms: Decodable, Equatable {
        var recurring: [Recurring], oneoff: [OneOff], holidays: [String], reminders: [Reminder]
        init?(_ json: Data) {
            guard let s = try? JSONDecoder().decode(Settings.self, from: json) else { return nil }
            recurring = s.recurring; oneoff = s.oneoff; holidays = s.holidays; reminders = s.reminders
            for i in recurring.indices { recurring[i].id = "" }; for i in oneoff.indices { oneoff[i].id = "" }     // 손으로 적은 파일에는 번호가 없어 읽을 때마다 새로 붙는다
        }
        func has(_ o: Alarms) -> Bool { o.recurring.allSatisfy(recurring.contains) && o.oneoff.allSatisfy(oneoff.contains) && o.holidays.allSatisfy(holidays.contains) }
    }

    /// 새 앱에게 지금 알람을 읽혀 본다. 사본만 든 빈 홈에서 읽히므로 진짜 파일은 그대로다. 지금 앱과 다르게 읽으면 바꾸지 않는다
    private static func rehearse(_ new: URL, _ dir: URL) throws {
        let fm = FileManager.default, at = dir.appendingPathComponent("home/Library/Application Support/Dynyamic")
        try fm.createDirectory(at: at, withIntermediateDirectories: true)
        for f in files { if let d = fm.contents(atPath: root.appendingPathComponent(f).path) { try d.write(to: at.appendingPathComponent(f)) } }
        let own = at.appendingPathComponent(files[0])
        if !fm.fileExists(atPath: own.path) { try JSONEncoder().encode(settings).write(to: own) }     // 처음 값이 달라진 것은 잘못 읽은 것이 아니다
        func read(_ b: URL) -> (Alarms, [[String]])? {
            let p = Process(), out = Pipe()
            p.executableURL = b.appendingPathComponent("Contents/MacOS/dynyamic"); p.arguments = ["json"]
            p.environment = ["DYNYAMIC_HOME": dir.appendingPathComponent("home").path]
            p.standardOutput = out; p.standardError = FileHandle.nullDevice
            guard (try? p.run()) != nil else { return nil }
            let late = DispatchWorkItem { p.terminate() }
            DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: late)
            let d = out.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit(); late.cancel()
            guard p.terminationStatus == 0, let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let s = o["settings"], let today = o["today"] as? [[String: Any]],
                  let sd = try? JSONSerialization.data(withJSONObject: s), let set = Alarms(sd) else { return nil }
            return (set, today.map { r in ["time", "done"].map { "\(r[$0] ?? "")" } })
        }
        guard let was = read(app), let will = read(new), was == will else { throw CLIError(message: t("upd_unfit", ["v": version(new)])) }
    }

    /// 파일이 다른 곳에 이어져 있으면(심볼릭 링크) 그 파일
    private static func real(_ f: String) -> URL { root.appendingPathComponent(f).resolvingSymlinksInPath() }

    private static func keep() throws {
        let fm = FileManager.default
        try? fm.removeItem(at: backup)
        try fm.createDirectory(at: backup, withIntermediateDirectories: true)
        try keepFiles()
        try fm.copyItem(at: app, to: backup.appendingPathComponent("Dynyamic.app"))
    }
    /// 옛 앱이 꺼진 뒤에 한 번 더 부른다. 꺼지기 전까지 바뀐 것도 챙긴다
    static func keepFiles() throws {
        for f in files { if let d = FileManager.default.contents(atPath: real(f).path) { try d.write(to: backup.appendingPathComponent(f), options: .atomic) } }
    }

    /// 앱의 「업데이트」 버튼. 바꾸는 동안 앱은 꺼졌다 켜져야 하므로 명령 「update now」를 따로 돌려 맡긴다. 바꾸기 전에 멈췄으면 그 까닭을 던진다
    static func handOff() throws {
        let p = Process(), err = Pipe()
        p.executableURL = exe; p.arguments = ["update", "now"]
        p.environment = ProcessInfo.processInfo.environment.merging(["DYNYAMIC_SAY": "1"]) { $1 }
        p.standardOutput = FileHandle.nullDevice; p.standardError = err
        try p.run()
        let d = err.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        if p.terminationStatus != 0 { throw CLIError(message: String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    /// 이 자리의 앱으로 켜져 있는 것. 다른 곳에 있는 앱은 건드리지 않는다
    static func alive() -> [NSRunningApplication] { NSRunningApplication.runningApplications(withBundleIdentifier: appID).filter { $0.bundleURL?.resolvingSymlinksInPath().path == app.path && $0.processIdentifier != getpid() } }

    /// 바꾼 앱을 켠 뒤에 부른다. 다 켜졌다는 말(up)을 했고 3초를 더 버티면 true. 자물쇠만 쥐고 멈춘 앱은 켜진 것이 아니다
    static func settled(_ up: Bool) -> Bool {
        if up { sleep(3) }
        if up, appRunning() { forget(); return true }
        alive().forEach { $0.forceTerminate() }
        return false
    }

    /// 앱을 바꾸기 전으로. 파일은 새 앱이 읽을 수 없게 했거나 알람을 지웠을 때만 되돌린다. 그사이에 사용자가 더한 알람은 남는다
    static func restore() throws {
        let fm = FileManager.default
        let dir = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true), old = dir.appendingPathComponent("Dynyamic.app")
        defer { try? fm.removeItem(at: dir) }
        try fm.copyItem(at: backup.appendingPathComponent("Dynyamic.app"), to: old)     // 앱이 다른 디스크에 있으면 바로 옮길 수 없다
        _ = try fm.replaceItemAt(app, withItemAt: old, options: .usingNewMetadataOnly)
        forget()
        for f in files {
            guard let was = fm.contents(atPath: backup.appendingPathComponent(f).path) else { continue }
            func day(_ d: Data) -> Set<Int>? { (try? JSONDecoder().decode(DayState.self, from: d))?.over }
            if let d = fm.contents(atPath: real(f).path), f == files[0] ? Alarms(was).map({ Alarms(d)?.has($0) == true }) ?? true : day(was).map({ day(d)?.isSuperset(of: $0) == true }) ?? true { continue }
            try was.write(to: real(f), options: .atomic)
        }
    }

    /// 앱이 꺼져 있을 때 바꿨으면 켜 볼 수 없다. 옛 앱만 치운다
    static func forget() { try? FileManager.default.removeItem(at: backup.appendingPathComponent("Dynyamic.app")) }

    /// 받아서 바꾼다. 하나라도 맞지 않으면 지금 앱을 건드리지 않고 멈춘다. 켜져 있는 앱은 부른 쪽이 다시 켠다
    static func install(_ r: Release) throws {
        try requireSettled()
        // 버튼과 명령이 함께 바꾸면 챙겨 둔 옛 앱을 새 앱으로 덮어쓴다. 이 명령이 끝날 때까지 쥐고 있는다
        let fd = open(root.appendingPathComponent(".update").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o644)
        guard fd >= 0, flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw CLIError(message: t("upd_busy")) }
        guard let a = r.assets.first(where: { $0.name == "Dynyamic-\(r.version).zip" }), let want = a.digest else { throw CLIError(message: t("upd_bad")) }
        let zip = try get(a.browser_download_url), fm = FileManager.default
        guard want == "sha256:" + SHA256.hash(data: zip).map({ String(format: "%02x", $0) }).joined() else { throw CLIError(message: t("upd_bad")) }
        do {
            let dir = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)     // 같은 디스크라 한 번에 바뀐다
            defer { try? fm.removeItem(at: dir) }
            let file = dir.appendingPathComponent("new.zip"), new = dir.appendingPathComponent("Dynyamic.app")
            try zip.write(to: file)
            try run("/usr/bin/ditto", ["-x", "-k", file.path, dir.path])
            let i = info(new)
            guard i["CFBundleIdentifier"] as? String == appID, version(new) == r.version, newer(r.version, than: current) else { throw CLIError(message: t("upd_bad")) }
            if let min = i["LSMinimumSystemVersion"] as? String {
                let v = ProcessInfo.processInfo.operatingSystemVersion
                if newer(min, than: "\(v.majorVersion).\(v.minorVersion)") { throw CLIError(message: t("upd_os", ["v": min])) }
            }
            try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", new.path])
            try rehearse(new, dir)
            try keep()
            _ = try fm.replaceItemAt(app, withItemAt: new, options: .usingNewMetadataOnly)
        } catch let e as CLIError { throw e } catch { throw CLIError(message: t("upd_swap", ["err": error.localizedDescription])) }
    }
}
