#if WINUI
import Foundation
#else
import AppKit
#endif

let exe = Bundle.main.executableURL!.resolvingSymlinksInPath()
let appID = "studio.highsoul.dynyamic"

// 시험할 때는 DYNYAMIC_HOME으로 홈 폴더를 통째로 바꾼다
let home = ProcessInfo.processInfo.environment["DYNYAMIC_HOME"].map { URL(fileURLWithPath: $0) } ?? FileManager.default.homeDirectoryForCurrentUser
let root: URL = {
    let u = home.appendingPathComponent(dataFolder)
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    return u
}()
let store = Store(root: root)

// 마지막으로 제대로 읽은 설정. 파일이 깨져 있으면 이 값으로 계속 돈다.
var settings = Settings()
var settingsBroken = false

// 문구는 web/strings.json 한 곳에만 있다. 화면(alarm.html·settings.html)에도 여기서 골라 넘긴다.
// 문구 속 {app}은 그 언어의 앱 이름(app)이다. 이름을 바꿀 때는 app 한 줄씩만 고치고, 한국어는 뒤의 조사도 본다
let allStrings: [String: [String: String]] = ((try? JSONDecoder().decode([String: [String: String]].self,
    from: Data(contentsOf: resources.appendingPathComponent("web/strings.json")))) ?? [:]).mapValues { s in s.mapValues { fmt($0, ["app": s["app"] ?? ""]) } }
var lang = "en"
var S: [String: String] { allStrings[lang] ?? allStrings["en"] ?? [:] }
func t(_ key: String, _ vars: [String: String] = [:]) -> String { fmt(S[key] ?? key, vars) }

/// 「조용히」가 끝나는 때: 16:40, 자정을 넘으면 내일 01:30
func whenText(_ d: Date) -> String {
    let time = formatHHMM(secondsOfDay(d) / 60)
    return dayString(d) == dayString(Date()) ? time : t("tmr_at", ["time": time])
}

func reloadSettings() {
    do { settings = try store.loadSettings(); settingsBroken = false } catch { settingsBroken = true }
    lang = resolveLang(settings.lang, preferred: systemLanguages)
}

/// 앱이 켜져 있는 동안 .lock을 쥐고 있다. 이미 켜져 있으면 nil
func takeLock() -> Int32? {
    for _ in 0..<5 { if let h = hold(root.appendingPathComponent(".lock")) { return h }; Thread.sleep(forTimeInterval: 0.02) }   // 켜졌는지 보는 명령(appRunning)과 겹치면 잠깐 막힌다
    return nil
}

/// 사용자가 넣은 알람 소리(mp3, mp4 따위). 한 번에 하나만 두고, 파일 이름이 곧 화면에 보이는 이름이다
enum OwnSound {
    #if WINUI
    static let types = ["mp3", "mp4", "m4a", "m4v", "mov", "wav", "flac", "aac"]
    #else
    static let types = ["mp3", "mp4", "m4a", "m4v", "mov", "wav", "aif", "aiff", "caf", "flac", "aac"]
    #endif
    static let limit = 60.0     // 긴 노래는 여기까지만 낸다
    static var dir: URL { root.appendingPathComponent("sound") }
    static var url: URL? { try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles).first }
    /// 보여 줄 이름. 파일 이름의 한글은 자모로 풀려 있어 다시 모은다
    static func name(_ f: URL) -> String { f.lastPathComponent.precomposedStringWithCanonicalMapping }

    /// 소리가 나는 파일인지 보고 베껴 둔다. 원본을 옮기거나 지워도 알람은 그대로 울린다
    static func put(_ f: URL) throws {
        guard types.contains(f.pathExtension.lowercased()), (NSSound(contentsOf: f, byReference: true)?.duration ?? 0) > 0 else {
            throw CLIError(message: t("snd_bad", ["file": name(f)]))
        }
        if let u = url, u.resolvingSymlinksInPath() == f.resolvingSymlinksInPath() { return }
        let fm = FileManager.default, new = root.appendingPathComponent("sound.new")     // 다 베낀 뒤에 바꾼다. 도중에 실패하면 전의 소리가 남는다
        try? fm.removeItem(at: new)
        defer { try? fm.removeItem(at: new) }
        try fm.createDirectory(at: new, withIntermediateDirectories: true)
        try fm.copyItem(at: f.resolvingSymlinksInPath(), to: new.appendingPathComponent(f.lastPathComponent))
        if fm.fileExists(atPath: dir.path) { try fm.removeItem(at: dir) }
        try fm.moveItem(at: new, to: dir)
    }
}

/// 소리를 고른다: soundChoices의 이름, on/off, 또는 소리 파일의 경로. 파일이면 넣고 그것을 고른다. 돌려주는 것은 설정에 적을 값
func pickSound(_ v: String) throws -> String {
    let f = URL(fileURLWithPath: (v as NSString).expandingTildeInPath)
    if v.contains(where: slashes.contains) || OwnSound.types.contains(f.pathExtension.lowercased()) {
        guard FileManager.default.isReadableFile(atPath: f.path) else { throw CLIError(message: t("snd_gone", ["file": v])) }
        try OwnSound.put(f)
        return "mine"
    }
    if v.lowercased() == "mine", OwnSound.url == nil { throw CLIError(message: t("snd_none")) }
    return v
}

/// 로그인으로 켜지면 기록이 alarm.log에 이어 쌓인다. 1MB를 넘으면 켤 때 비운다
func trimLog() {
    let p = root.appendingPathComponent("alarm.log").path
    if let n = (try? FileManager.default.attributesOfItem(atPath: p))?[.size] as? Int, n > 1_000_000 { _ = FileManager.default.createFile(atPath: p, contents: nil) }
}

/// AI가 이 앱을 조작하게 하는 연결. 파일 하나씩 놓는 것이 전부다: 명령 바로가기(Shortcut), Claude Code 스킬, Codex 스킬
enum AI: String, CaseIterable {
    case claude, codex, command
    var url: URL {
        switch self {
        case .claude: return home.appendingPathComponent(".claude/skills/dynyamic/SKILL.md")
        case .codex: return home.appendingPathComponent(".agents/skills/dynyamic/SKILL.md")
        case .command: return Shortcut.url
        }
    }
    static var prompt: String { t("ai_prompt", ["cmd": Shortcut.word]) }
    private static let mark = "<!-- Dynyamic이 만든 파일 -->"   // 이 표시가 있는 파일만 고치거나 지운다
    private static var text: String { ((try? String(contentsOf: resources.appendingPathComponent("SKILL.md"), encoding: .utf8)) ?? "").replacingOccurrences(of: "{cmd}", with: Shortcut.word) }
    /// 스킬을 쓰지 않는 AI가 읽는 같은 안내문. 맨 앞의 --- 사이(스킬용 머리말)와 스킬을 다시 부르라는 문단은 뺀다
    static var guide: String {
        text.components(separatedBy: "\n---\n").dropFirst().joined(separator: "\n---\n").trimmingCharacters(in: .newlines)
            .components(separatedBy: "\n\n").filter { !$0.contains("load this skill") }.joined(separator: "\n\n")
    }
    private var skill: String {
        AI.text + "\n<!-- Dynyamic rewrites this file each time it starts. To keep your own edits, delete the next line. -->\n" + AI.mark + "\n"
    }
    /// 그 자리에 우리가 놓은 것이 있으면 true, 다른 것이 있으면 false, 비었으면 nil
    private var ours: Bool? {
        let fm = FileManager.default
        if self == .command { return Shortcut.ours }
        guard fm.fileExists(atPath: url.path) else { return nil }
        return (try? String(contentsOf: url, encoding: .utf8))?.contains(AI.mark) == true
    }
    var isOn: Bool { ours == true }
    /// on, off, old(연결은 되어 있지만 내용이 지금 앱의 것과 다르다. 켤 때 새로 쓰지 못했거나, 켜 둔 채 앱을 바꿨거나, 누가 고쳤다)
    var state: String {
        guard isOn else { return "off" }
        if self == .command { return Shortcut.fresh ? "on" : "old" }
        return (try? String(contentsOf: url, encoding: .utf8)) == skill ? "on" : "old"
    }

    func set(_ on: Bool) throws {
        let fm = FileManager.default
        if ours == false { throw CLIError(message: t("ai_exists", ["path": shown(url)])) }
        guard on else {
            guard isOn else { return }
            if self == .command { try Shortcut.remove(); return Shortcut.changed() }
            try fm.removeItem(at: url)
            let dir = url.deletingLastPathComponent()
            if (try? fm.contentsOfDirectory(atPath: dir.path))?.isEmpty == true { try? fm.removeItem(at: dir) }
            return
        }
        try requireSettled()
        if AI.text.isEmpty { throw CLIError(message: t("move_first")) }   // 켜 둔 채 앱을 옮겼다. 빈 안내문을 쓰지 않는다
        if self == .command {
            if isOn { try Shortcut.remove() }
            try Shortcut.put()
            Shortcut.changed()
        } else {
            try Shortcut.needed()
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try skill.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    /// 앱을 옮기거나 새 버전으로 바꾸면 경로와 안내문이 달라진다. 켜질 때 이미 연결된 것만 새로 쓴다
    static func refresh() {
        for a in allCases where a.isOn { try? a.set(true) }
        if LoginItem.isOn { try? LoginItem.set(true) }
    }
}
