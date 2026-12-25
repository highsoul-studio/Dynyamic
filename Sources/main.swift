import AppKit
import WebKit

// MARK: - 명령 (AI나 터미널에서 쓴다)

/// 명령을 멈추고 이 문구로 실패(종료 1)하게 한다. updateSettings 안에서 던지면 파일은 바뀌지 않는다
struct CLIError: LocalizedError { let message: String; var errorDescription: String? { message } }
/// updateSettings 안에서 읽기만 하고 쓰지 않고 나올 때
struct ReadOnly: Error {}

func runCLI(_ args: [String]) -> Int32 {
    let now = Date(), today = dayString(now)
    func fail(_ m: String) -> Int32 { FileHandle.standardError.write(Data((m + "\n").utf8)); return 1 }
    reloadSettings()
    if args[0] == "help" || args[0] == "-h" || args[0] == "--help" { print(t("cli_usage")); return 0 }
    if args[0] == "version" || args[0] == "--version" { print(Update.current); return 0 }
    if settingsBroken { return fail(t("broken")) }
    let state = store.loadState(), done = state.over
    let list = reports(on: now, settings: settings, defaultName: t("report"))
    /// 자정 앞뒤로 이어지는 것까지. of를 비우면 「오늘은 끝」인 날의 것도 들어간다
    func near(_ of: DayState? = nil) -> [Report] {
        var all = DayState(); all.later = state.later
        return reports(around: now, state: of ?? all, settings: settings, defaultName: t("report"))
    }
    func snapshot() -> Snapshot { evaluate(now: clock(now), reports: near(state), done: done, later: state.laterAt, settings) }
    /// 시각 하나를 지금과 가장 가까운 알람으로 (23:50에 말한 00:05는 내일 것이다)
    func nearest(_ v: String) throws -> Report {
        let tm = try time(v)
        guard let r = near().filter({ $0.hhmm == tm }).min(by: { abs($0.minute - clock(now) / 60) < abs($1.minute - clock(now) / 60) }) else { throw CLIError(message: t("cli_no_report", ["time": tm])) }
        return r
    }
    /// 넣은 알람이 조용히 묻힐 수 있으면 알린다. 카드가 뜨지 않는 때이거나, 같은 때에 이미 있거나
    func notes(_ same: [String], at o: OneOff? = nil) {
        if !same.isEmpty { _ = fail(t("note_same", ["name": Set(same.map(name)).sorted().joined(separator: ", ")])) }
        guard let o, let m = unstamp("\(o.date) \(o.time)") else { return }
        if state.off.contains(o.date) { _ = fail(t("cli_note_off")) }
        else if let q = state.quietEnd(now), dateOf(m) <= q { _ = fail(t("cli_note_quiet", ["time": whenText(q)])) }
    }
    let rest = Array(args.dropFirst())
    let sub = rest.first ?? ""
    let usage = CLIError(message: t("cli_usage"))
    let wd = t("wd").split(separator: " ").map(String.init)
    func dayNames(_ d: [String]) -> String {
        d.compactMap { weekOrder.firstIndex(of: $0).map { $0 < wd.count ? wd[$0] : weekOrder[$0] } }.joined(separator: " ")
    }
    func name(_ n: String) -> String { n.isEmpty ? t("report") : n }
    func remText(_ l: [Reminder]) -> String { l.isEmpty ? t("rem_empty") : l.map(reminderText).joined(separator: " · ") }
    func recLine(_ i: Int, _ r: Recurring) -> String {
        let skip = (r.skip ?? []).filter { $0 >= today }
        return "\(i + 1). \(r.time) \(name(r.name)) [\(dayNames(r.days))]" + (r.on ? "" : " (\(t("cli_off_tag")))")
            + (r.reminders.map { " " + customTagText($0) } ?? "") + (skip.isEmpty ? "" : " (\(t("skips", ["list": skip.joined(separator: ", ")])))")
    }
    /// key=value 인자. 이름에는 띄어쓰기가 들어가므로, 다음 key= 가 나올 때까지의 낱말을 앞 값에 잇는다
    func keyValues(_ words: [String], keys: Set<String>) throws -> [String: String] {
        var kv: [String: String] = [:]
        var last: String?
        for w in words {
            if let eq = w.firstIndex(of: "="), keys.contains(String(w[..<eq])) {
                let k = String(w[..<eq])
                guard kv[k] == nil else { throw usage }
                kv[k] = String(w[w.index(after: eq)...]); last = k
            } else if let k = last, ["name", "who", "dress", "item", "bg"].contains(k) {
                kv[k]! += " " + w
            } else { throw usage }
        }
        if kv.isEmpty { throw usage }
        return kv.mapValues { $0.trimmingCharacters(in: .whitespaces) }
    }
    func pick(_ sel: String, _ list: [Recurring]) throws -> Int {
        switch pickRecurring(sel, in: list) {
        case .one(let i): return i
        case .none: throw CLIError(message: t("cli_pick_none", ["sel": sel]))
        case .many: throw CLIError(message: t("cli_pick_many", ["sel": sel]))
        }
    }
    func time(_ v: String) throws -> String {
        guard let m = parseHHMM(v) else { throw CLIError(message: t("cli_bad_time", ["v": v])) }
        return formatHHMM(m)
    }
    func date(_ v: String) throws -> String {
        guard let d = parseDateWord(v, today: now) else { throw CLIError(message: t("cli_bad_date", ["v": v])) }
        return d
    }
    func notPast(_ d: String, _ tm: String) throws {
        if isPast(date: d, time: tm, now: now) { throw CLIError(message: t("cli_past", ["date": d, "time": tm])) }
    }
    /// 그 날짜와 시각의 하루 알람. 이름을 대면 그 이름만 (같은 시각에 여럿일 때 하나를 고른다)
    func hits(_ o: OneOff, _ s: Settings) throws -> [Int] {
        func words(_ n: String) -> [String] { n.split(whereSeparator: \.isWhitespace).map(String.init) }
        let hit = s.oneoff.indices.filter { s.oneoff[$0].date == o.date && s.oneoff[$0].time == o.time && (o.name.isEmpty || words(name(s.oneoff[$0].name)) == words(o.name)) }
        if hit.isEmpty { throw CLIError(message: t("cli_none", ["date": o.date, "time": o.name.isEmpty ? o.time : "\(o.time) \(o.name)"])) }
        return hit
    }
    func many(_ hit: [Int], _ s: Settings) -> CLIError {
        CLIError(message: t("cli_many_oneoff", ["date": s.oneoff[hit[0]].date, "time": s.oneoff[hit[0]].time, "n": "\(hit.count)", "names": hit.map { name(s.oneoff[$0].name) }.joined(separator: ", ")]))
    }
    /// 앱에 시키고 답을 기다린다. 샌드박스 안에서 보낸 신호는 오류 없이 버려지므로, 앱이 받았다고 답해야 성공이다. no: 앱이 지금은 할 수 없다고 할 때의 문구
    func tell(_ what: String, no: String) throws {
        let c = DistributedNotificationCenter.default()
        var answer: Bool?
        let hear = [("got", true), ("no", false)].map { n, v in c.addObserver(forName: showNote(n), object: root.path, queue: nil) { _ in answer = v } }
        defer { hear.forEach(c.removeObserver) }
        c.postNotificationName(showNote(what), object: root.path, userInfo: nil, deliverImmediately: true)
        waitUntil(3) { answer != nil }
        guard let answer else { throw CLIError(message: t("cli_show_err")) }
        if !answer { throw CLIError(message: t(no)) }
    }
    /// say: 켜지면 설정 창을 열고 알릴 말. 다 켜졌다는 말을 들었으면 true
    @discardableResult func start(_ say: String? = nil, wait sec: Double = 10) throws -> Bool {
        // 앱은 켜졌다는 표시(자물쇠)를 남기고 조금 뒤부터 신호를 듣는다. 듣기 시작했다는 말까지 기다려야 바로 다음 명령이 헛돌지 않는다
        let c = DistributedNotificationCenter.default()
        var up = false
        let hear = c.addObserver(forName: showNote("up"), object: root.path, queue: nil) { _ in up = true }
        defer { c.removeObserver(hear) }
        let p = Process(), home = ProcessInfo.processInfo.environment["DYNYAMIC_HOME"]
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = ["-n", Update.app.path] + (home.map { ["--env", "DYNYAMIC_HOME=" + $0] } ?? []) + (say.map { ["--env", "DYNYAMIC_SAY=" + $0] } ?? [])
        try p.run(); p.waitUntilExit()
        let from = Date()     // 켜지다 벌써 꺼졌으면 5초까지만 본다
        waitUntil(sec) { up || Date() > from + 5 && !appRunning() && Update.alive().isEmpty }
        return up
    }
    func waitUntil(_ sec: Double, _ done: () -> Bool) {
        let until = Date() + sec
        while !done(), Date() < until { RunLoop.current.run(mode: .default, before: Date() + 0.05); usleep(10_000) }
    }
    var file = "settings.json"
    // 켜져 있지 않으면 알람이 뜨지 않는다. 결과는 그대로 두고 따로(stderr) 알린다
    defer { if !["help", "json", "ai", "login", "update"].contains(args[0]), !appRunning() { _ = fail(t("cli_not_running")) } }
    do {
        switch args[0] {
        case "add":
            guard var o = parseOneOff(rest, today: now) else { throw usage }
            try notPast(o.date, o.time)
            o.by = "cli"
            try store.updateSettings { $0.oneoff.append(o); $0.oneoff.sort { ($0.date, $0.time) < ($1.date, $1.time) } }
            print(t("cli_added", ["date": o.date, "time": o.time, "name": name(o.name)]))
            notes(clash(o, in: settings), at: o)
        case "edit":
            // edit [날짜] 15:30 [이름] time=16:00 date=내일 name=이름
            let keys: Set = ["time", "date", "name"]
            let pos = Array(rest.prefix { w in !keys.contains { w.hasPrefix($0 + "=") } })
            guard let o = parseOneOff(pos, today: now) else { throw usage }
            let kv = try keyValues(Array(rest.dropFirst(pos.count)), keys: keys)
            let newDate = try kv["date"].map(date) ?? o.date, newTime = try kv["time"].map(time) ?? o.time
            if (newDate != o.date || newTime != o.time) && isPast(date: newDate, time: newTime, now: now) {
                throw CLIError(message: t("cli_past_edit", ["date": newDate, "time": newTime]))
            }
            var shown = OneOff(date: "", time: ""), same: [String] = []
            try store.updateSettings { s in
                let hit = try hits(o, s)
                // 같은 시각에 여럿이면 이름을 하나로 덮지 않는다
                if hit.count > 1, kv["name"] != nil { throw many(hit, s) }
                for k in hit {
                    s.oneoff[k].date = newDate; s.oneoff[k].time = newTime
                    if let n = kv["name"] { s.oneoff[k].name = n }
                }
                shown = s.oneoff[hit[0]]
                if newDate != o.date || newTime != o.time { same = clash(shown, in: s) }
                s.oneoff.sort { ($0.date, $0.time) < ($1.date, $1.time) }
            }
            print(t("cli_edited", ["date": newDate, "time": newTime, "name": name(shown.name)]))
            notes(same, at: shown)
        case "remove":
            guard let o = parseOneOff(rest, today: now) else { throw usage }
            var gone: [String] = []
            try store.updateSettings { s in
                for k in try hits(o, s).reversed() { gone.insert(name(s.oneoff.remove(at: k).name), at: 0) }
            }
            print(t("cli_removed", ["date": o.date, "time": o.time, "name": gone.joined(separator: ", ")]))
        case "rec":
            switch sub {
            case "":
                guard rest.isEmpty else { throw usage }
                if settings.recurring.isEmpty { print(t("recurring_empty")) }
                for (i, r) in settings.recurring.enumerated() { print(recLine(i, r)) }
            case "add":
                // rec add 09:30 [days=요일] [name=이름]  요일이 없으면 평일. 이름이 요일로 읽히지 않게 key=로만 받는다
                guard rest.count >= 2 else { throw usage }
                let tm = try time(rest[1])
                let kv = rest.count > 2 ? try keyValues(Array(rest.dropFirst(2)), keys: ["days", "name"]) : [:]
                var days = Array(weekOrder.prefix(5))
                if let v = kv["days"] {
                    guard let d = parseDays(v) else { throw CLIError(message: t("cli_bad_days", ["v": v])) }
                    days = d
                }
                let r = Recurring(time: tm, name: kv["name"] ?? "", days: days)
                let s = try store.updateSettings { $0.recurring.append(r); $0.recurring.sort { $0.time < $1.time } }
                print(t("cli_rec_added", ["line": recLine(s.recurring.firstIndex { $0.id == r.id } ?? 0, r)]))
                notes(clash(r, in: s))
            case "edit", "rm", "on", "off":
                // 이름으로도 가리킨다. 이름에는 띄어쓰기가 들어가므로 첫 key= 앞까지가 대상이다
                let keys: Set = ["time", "days", "name"], who = rest.dropFirst().prefix { w in sub != "edit" || !keys.contains { w.hasPrefix($0 + "=") } }
                if who.isEmpty { throw usage }
                let kv = sub == "edit" ? try keyValues(Array(rest.dropFirst(1 + who.count)), keys: keys) : [:]
                let newTime = try kv["time"].map(time)
                var newDays: [String]?
                if let v = kv["days"] {
                    guard let d = parseDays(v) else { throw CLIError(message: t("cli_bad_days", ["v": v])) }
                    newDays = d
                }
                var line = ""
                // 번호는 파일의 지금 목록으로 찾고, 그 자리에서 고친다
                try store.updateSettings { s in
                    let i = try pick(who.joined(separator: " "), s.recurring)
                    var r = s.recurring[i]
                    switch sub {
                    case "rm":
                        s.recurring.remove(at: i)
                        line = recLine(i, r); return
                    case "on", "off": r.on = sub == "on"
                    default:
                        if let v = newTime { r.time = v }
                        if let v = newDays { r.days = v }
                        if let v = kv["name"] { r.name = v }
                    }
                    s.recurring[i] = r
                    s.recurring.sort { $0.time < $1.time }
                    line = recLine(s.recurring.firstIndex { $0.id == r.id } ?? i, r)
                }
                print(t(sub == "rm" ? "cli_rec_removed" : "cli_rec_changed", ["line": line]))
            case "skip", "unskip":
                // rec skip <이름|시각|번호> 12/25 …  맨 끝에 이어진 날짜들만 날짜로 읽는다
                let words = joinDateWords(Array(rest.dropFirst())), n = min(words.reversed().prefix { parseDateWord($0, today: now) != nil }.count, words.count - 1)
                guard n > 0 else { throw usage }
                let dates = try words.suffix(n).map(date)
                if sub == "skip", let p = dates.first(where: { $0 < today }) { throw CLIError(message: t("cli_past_day", ["date": p])) }
                var line = ""
                try store.updateSettings { s in
                    let i = try pick(words.dropLast(n).joined(separator: " "), s.recurring), r = s.recurring[i]
                    if sub == "skip" {
                        // 울리지 않는 요일이면 날짜를 잘못 센 것이다
                        if let d = dates.first(where: { !r.days.contains(weekday(parseDay($0)!)) }) { throw CLIError(message: t("cli_skip_day", ["date": d, "day": dayNames([weekday(parseDay(d)!)]), "days": dayNames(r.days)])) }
                        s.recurring[i].skip = Set((r.skip ?? []) + dates).sorted()
                    } else {
                        if let d = dates.first(where: { r.skip?.contains($0) != true }) { throw CLIError(message: t("cli_no_skip", ["date": d])) }
                        s.recurring[i].skip?.removeAll(where: dates.contains)
                    }
                    line = recLine(i, s.recurring[i])
                }
                print(t("cli_rec_changed", ["line": line]))
            default: throw usage
            }
        case "holiday":
            let dates = try joinDateWords(Array(rest.dropFirst())).map(date)
            switch sub {
            case "": guard rest.isEmpty else { throw usage }
            case "add" where !dates.isEmpty:
                if let p = dates.first(where: { $0 < today }) { throw CLIError(message: t("cli_past_day", ["date": p])) }
                try store.updateSettings { $0.holidays = Array(Set($0.holidays + dates)).sorted() }
            case "rm" where !dates.isEmpty:
                try store.updateSettings { s in
                    if let miss = dates.first(where: { !s.holidays.contains($0) }) { throw CLIError(message: t("cli_no_holiday", ["date": miss])) }
                    s.holidays.removeAll(where: dates.contains)
                }
            default: throw usage
            }
            reloadSettings()
            let h = settings.holidays.filter { $0 >= today }
            print(t("cli_holidays", ["dates": h.isEmpty ? t("holidays_none") : h.joined(separator: ", ")]))
        case "remind":
            // remind [set <분> <종류> ... | add <분> <종류> | rm <분> | edit <분> lead=<분> kind=<종류> | reset] [rec=<이름|시각|번호> | once=[날짜,]시각[,이름]]
            var target: String?, words: [String] = []
            for w in rest {
                if w.hasPrefix("rec=") || w.hasPrefix("once=") { guard target == nil else { throw usage }; target = w } else { words.append(w) }
            }
            let op = words.first ?? ""
            func kind(_ v: String) throws -> CardKind {
                switch v.lowercased() {
                case "small", "작은", "작은카드", "小", "小さい": return .small
                case "large", "큰", "큰카드", "大", "大きい": return .large
                case "center", "마지막", "가운데", "가운데화면", "最後", "中央", "最后", "居中": return .center
                default: throw CLIError(message: t("cli_set_value", ["key": "kind", "values": "small, large, center"]))
                }
            }
            func minutes(_ v: String) throws -> Int {
                guard let n = Int(v) else { throw CLIError(message: t("rem_range", ["n": v])) }
                return n
            }
            var title = t("rem_common"), shown: [Reminder] = []
            do { try store.updateSettings { s in
                // 대상: nil=공통, .rec(번호), .once(번호들). 따로 정한 게 없으면 공통 목록에서 시작한다
                enum Tg { case common, rec(Int), once([Int]) }
                var tg = Tg.common
                if let w = target, w.hasPrefix("rec=") {
                    let i = try pick(String(w.dropFirst(4)), s.recurring)
                    title = "\(s.recurring[i].time) \(name(s.recurring[i].name))"
                    tg = .rec(i)
                } else if let w = target {
                    // 쉼표는 날짜와 시각 뒤에서만 끊는다. 이름 안의 쉼표는 이름이다
                    let v = String(w.dropFirst(5)), dated = parseDateWord(v.prefix { $0 != "," }.filter { $0 != " " }, today: now) != nil
                    guard let o = parseOneOff(v.split(separator: ",", maxSplits: dated ? 2 : 1).map(String.init), today: now) else { throw usage }
                    let hit = try hits(o, s)
                    if ["add", "rm", "edit"].contains(op), Set(hit.map { s.oneoff[$0].reminders ?? [] }).count > 1 || Set(hit.map { s.oneoff[$0].reminders == nil }).count > 1 {
                        throw many(hit, s)
                    }
                    title = "\(o.date) \(o.time) \(name(s.oneoff[hit[0]].name))"
                    tg = .once(hit)
                }
                func get() -> [Reminder]? {
                    switch tg { case .common: return s.reminders; case .rec(let i): return s.recurring[i].reminders; case .once(let h): return s.oneoff[h[0]].reminders }
                }
                func put(_ l: [Reminder]?) {
                    switch tg {
                    case .common: s.reminders = l ?? defaultReminders
                    case .rec(let i): s.recurring[i].reminders = l
                    case .once(let h): for k in h { s.oneoff[k].reminders = l }
                    }
                }
                var list = get() ?? s.reminders
                switch op {
                case "" where words.isEmpty:
                    shown = list
                    if target != nil && get() == nil { title += " " + t("rem_uses_common") }
                    throw ReadOnly()
                case "reset" where words.count == 1:
                    put(nil); shown = s.reminders
                    if target != nil { title += " " + t("rem_uses_common") }
                    return
                case "set" where words.count >= 3 && words.count % 2 == 1:   // 목록을 통째로. 하나씩 바꾸는 사이에 카드가 뜨지 않는다
                    list = try stride(from: 1, to: words.count, by: 2).map { Reminder(lead: try minutes(words[$0]), kind: try kind(words[$0 + 1])) }
                case "add" where words.count == 3:
                    list.append(Reminder(lead: try minutes(words[1]), kind: try kind(words[2])))
                case "rm" where words.count == 2:
                    let n = try minutes(words[1])
                    guard list.contains(where: { $0.lead == n }) else { throw CLIError(message: t("rem_none_at", ["n": "\(n)"])) }
                    list.removeAll { $0.lead == n }
                case "edit" where words.count >= 3:
                    let n = try minutes(words[1])
                    guard let k = list.firstIndex(where: { $0.lead == n }) else { throw CLIError(message: t("rem_none_at", ["n": "\(n)"])) }
                    let kv = try keyValues(Array(words.dropFirst(2)), keys: ["lead", "kind"])
                    if let v = kv["lead"] { list[k].lead = try minutes(v) }
                    if let v = kv["kind"] { list[k].kind = try kind(v) }
                default: throw usage
                }
                if let e = checkReminders(list) { throw CLIError(message: t(e.0, e.1)) }
                list.sort { $0.lead > $1.lead }
                put(list); shown = list
            } } catch is ReadOnly {}
            print(t("rem_head", ["target": title, "list": remText(shown)]))
        case "set":
            if rest.isEmpty {
                print("overdue \(settings.overdue)\ngroup \(settings.group)\ndim \(settings.dim ? "on" : "off")\nscreens \(settings.screens)\nmenutime \(settings.menuTime ? "on" : "off")\nsound \(settings.sound)\(settings.sound == "mine" ? OwnSound.url.map { " (\(OwnSound.name($0)))" } ?? "" : "")\nrepeat \(settings.again ? "on" : "off")\nbanner \(settings.banner ? "on" : "off")\nnews \(settings.news == true ? "on" : "off")")
                return 0
            }
            guard rest.count == 2 else { throw usage }
            let v = rest[0] == "sound" ? try pickSound(rest[1]) : rest[1]
            // 검사와 쓰기를 파일의 지금 값으로 한 번에 한다
            try store.updateSettings { s in
                if let e = applySetting(rest[0], v, to: &s) { throw CLIError(message: t(e.0, e.1)) }
            }
            print(t("cli_set", ["key": rest[0], "value": rest[1]]))
            if rest[0] == "banner", parseSwitch(v) == true { print(t("cli_banner")) }
        case "update":   // 있는지만 본다. now를 붙이면 받아서 바꾸고 켜져 있던 앱을 다시 켠다
            guard rest.isEmpty || rest == ["now"] else { throw usage }
            guard let r = try Update.find() else { print(t("upd_latest", ["v": Update.current])); return 0 }
            if rest.isEmpty { print(t("cli_upd_found", ["v": r.version, "now": Update.current])); return 0 }
            let good = t("upd_done", ["v": r.version]), back = t("upd_back", ["v": r.version, "now": Update.current])
            try Update.install(r)
            if appRunning() {
                try? tell("quit", no: "cli_busy")
                waitUntil(5) { !appRunning() }
                if appRunning() { Update.alive().forEach { $0.forceTerminate() }; waitUntil(3) { !appRunning() } }     // 얼어 있는 앱
                try? Update.keepFiles()
                if appRunning() { try Update.restore(); throw CLIError(message: t("cli_show_err")) }     // 옛 앱이 꺼지지 않으면 새 앱을 켤 수 없다
                let button = ProcessInfo.processInfo.environment["DYNYAMIC_SAY"] != nil   // 앱의 버튼이 시켰으면 결과를 설정 창에서 알린다
                if !Update.settled(try start(button ? good : nil, wait: 20)) {
                    let undone = Result { try Update.restore() }
                    try start(button ? back : nil)     // 되돌리다 틀렸어도 있는 앱은 켠다
                    try undone.get(); throw CLIError(message: back)
                }
            } else { Update.forget() }
            print(good)
        case "look":
            func line(_ l: Look, _ id: String) -> String { let o = l[id]; return "\(id) coat=\(o.coat + 1) item=\(o.item) bg=\(o.bg)" }
            func now(_ l: Look) -> String { "who=" + (l.who == "random" ? "random" : line(l, l.who)) }
            if rest.isEmpty {
                let l = settings.look
                func ids(_ p: String, _ v: [String]) -> String { v.map { "\($0) (\(t(p + $0)))" }.joined(separator: ", ") }
                print(now(l) + "\nwho: " + characters.map { "\($0) (\(t("c_" + $0)), \(t("k_" + $0)))" }.joined(separator: ", ") + ", random (\(t("c_random")))")
                print("item (all characters): " + ids("i_", commonItems) + "\nbg: " + ids("b_", backgrounds))
                for id in characters { print("\n" + line(l, id) + "\n  coat: " + (0..<coatCount).map { "\($0 + 1) (\(t("coat_\(id)_\($0)")))" }.joined(separator: ", ") + "\n  item (also, \(id) only): " + ids("i_", ownItems[id]!)) }
                return 0
            }
            var kv = try keyValues(rest, keys: ["who", "dress", "coat", "item", "bg"])
            // 화면에 보이는 이름(단추·고양이·리본)으로 말해도 알아듣는다
            func id(_ v: String, _ ps: [String], _ all: [String]) -> String { all.first { id in ps.contains { p in allStrings.values.contains { $0[p + id]?.lowercased() == v.lowercased() } } } ?? v }
            for (k, ps, all) in [("who", ["c_", "k_"], characters + ["random"]), ("item", ["i_"], commonItems + ownItems.values.flatMap { $0 }), ("bg", ["b_"], backgrounds)] { kv[k] = kv[k].map { id($0, ps, all) } }
            // who는 화면에 나올 캐릭터를 바꾸고, dress는 나올 캐릭터를 그대로 둔 채 하나·여럿·모두(all)를 꾸민다
            let dress = kv["dress"].map { v in v == "all" ? characters : v.split(separator: ",").map { id($0.trimmingCharacters(in: .whitespaces), ["c_", "k_"], characters) } }
            guard dress == nil || dress?.isEmpty == false && ["coat", "item", "bg"].contains(where: { kv[$0] != nil }) else { throw usage }
            let l = try store.updateSettings { s in
                func apply(_ k: String, _ v: String) throws { if let e = applyLook(k, v, to: &s.look) { throw CLIError(message: t(e.0, e.1)) } }
                if let w = kv["who"] { try apply("who", w) }
                let shown = s.look.who
                for w in dress ?? [shown] {
                    try apply("who", w)
                    for k in ["coat", "item", "bg"] { if let v = kv[k] { try apply(k, v) } }
                }
                s.look.who = shown
            }.look
            print(t("cli_set", ["key": "look", "value": dress.map { $0.map { line(l, $0) }.joined(separator: " · ") + " (who=\(l.who))" } ?? now(l)]))
        case "show":
            guard showable.contains(rest.joined(separator: " ")) else { throw usage }
            guard appRunning() else { return 1 }   // 이유는 위의 defer가 알린다
            try tell(rest.joined(separator: " "), no: "cli_busy")
            print(t("cli_show", ["name": rest.joined(separator: " ")]))
        case "card":
            guard rest.count == 1, cardActs.contains(sub) else { throw usage }
            guard appRunning() else { return 1 }
            try tell(sub, no: "cli_card_no")
            print(sub == "snooze" ? store.loadState().later.values.max().map { t("again_at", ["time": whenText($0)]) } ?? "" : t("cli_set", ["key": "card", "value": sub]))
        case "uninstall":   // 앱의 확인 창까지만 띄운다. 지우는 것은 사용자가 거기서 누른다
            guard rest.isEmpty else { throw usage }
            guard appRunning() else { return 1 }
            try tell("uninstall", no: "cli_busy")
            print(t("cli_uninstall"))
        case "quit":
            guard rest.isEmpty else { throw usage }
            guard appRunning() else { return 0 }
            try tell("quit", no: "cli_busy")
            waitUntil(5) { !appRunning() }
            guard !appRunning() else { throw CLIError(message: t("cli_show_err")) }
            print(t("cli_quit"))
        case "start":
            guard rest.isEmpty else { throw usage }
            if !appRunning() { try start() }
            guard appRunning() else { return 1 }
            print(t("cli_start"))
        case "json":
            guard rest.isEmpty else { throw usage }
            let snap = snapshot()
            func stampText(_ d: Date) -> Any { "\(dayString(d)) \(formatHHMM(secondsOfDay(d) / 60))" }
            let s = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings))
            let out: [String: Any] = ["now": "\(today) \(formatHHMM(secondsOfDay(now) / 60))", "weekday": weekday(now), "language": lang, "app_running": appRunning(), "off_today": state.isOff(now), "quiet_until": state.quietEnd(now).map(stampText) ?? NSNull(),
                "today": list.map { r -> [String: Any] in ["time": r.hhmm, "name": r.label, "done": state.isDone(r.minute), "added_late": done.contains(r.minute) && !state.isDone(r.minute), "missed": snap.missed.contains(r), "again_at": state.again(r.minute, now).map(stampText) ?? NSNull(), "cards": r.reminders.map { ["lead": $0.lead, "kind": $0.kind.rawValue] }] },
                "next": agenda(now: now, state: state, settings: settings, defaultName: t("report"), limit: 5).map { ["date": dayString($0.date), "time": $0.report.hhmm, "name": $0.report.label] },
                "ai": Dictionary(uniqueKeysWithValues: AI.allCases.map { ($0.rawValue, $0.isOn) }), "open_at_login": LoginItem.isOn, "settings": s]
            print(String(data: try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]), encoding: .utf8)!)
        case "ai":
            if rest == ["prompt"] { print(AI.prompt); return 0 }
            if rest == ["guide"] { print(AI.guide); return 0 }
            if let a = rest.dropFirst().first {
                guard rest.count == 2, let x = AI(rawValue: a), sub == "add" || sub == "rm" else { throw usage }
                file = x.url.path
                try x.set(sub == "add")
            } else if !rest.isEmpty { throw usage }
            for a in AI.allCases { print(t("cli_ai", ["name": a.rawValue, "state": t("ai_state_" + a.state)]) + (a.isOn ? "  \(a.url.path)" : "") + (a.state == "old" ? "  (ai add \(a.rawValue))" : "")) }
        case "login":
            guard rest.count <= 1, let on = sub.isEmpty ? LoginItem.isOn : parseSwitch(sub) else { throw usage }
            file = LoginItem.url.path
            try LoginItem.set(on)
            print(t("cli_login", ["state": t(LoginItem.isOn ? "on_word" : "off_word")]))
        case "done":
            guard rest.count <= 1 else { throw usage }
            let snap = snapshot()
            // 아직 멀리 있는 알람은 시각을 대야 끝낸다
            guard let r = try rest.first.map(nearest) ?? snap.active ?? snap.resting ?? snap.missed.last else { throw CLIError(message: t("cli_no_done")) }
            file = "today.json"
            try store.update { $0.finish(r.minute) }
            print(t("cli_done", ["time": r.hhmm]))
        case "undo":
            guard rest.count <= 1 else { throw usage }
            guard let r = try rest.first.map(nearest) ?? state.lastDone(in: near()), state.isDone(r.minute) else { throw CLIError(message: t("cli_no_undo")) }
            file = "today.json"
            try store.update { $0.done.removeAll { $0 == stamp(r.minute) } }
            print(t("cli_undo", ["time": r.hhmm, "name": r.label]))
        case "off", "on":
            guard rest.isEmpty else { throw usage }
            file = "today.json"
            try store.update { $0.setOff(args[0] == "off", now) }
            print(t(args[0] == "off" ? "cli_off" : "cli_on"))
        case "quiet":
            guard rest.count <= 1 else { throw usage }
            var end = state.quietEnd(now)
            if let v = rest.first {
                if parseSwitch(v) == false { end = nil } else if let m = parseHHMM(v) {   // 14:00까지. 오늘이 지났으면 내일
                    end = gregorian.nextDate(after: now, matching: DateComponents(hour: m / 60, minute: m % 60), matchingPolicy: .nextTime)
                } else {
                    guard let h = Int(v), (1...24).contains(h) else { throw CLIError(message: t("cli_range", ["key": "quiet", "min": "1", "max": "24"])) }
                    end = now + Double(h) * 3600
                }
                file = "today.json"
                try store.update { $0.quiet = end }
            }
            print(end.map { t("quiet_title", ["time": whenText($0)]) } ?? t("cli_quiet_off"))
        case "list":
            guard rest.isEmpty else { throw usage }
            for r in list { print("\(r.hhmm) \(r.label)" + (state.isDone(r.minute) ? "  " + t("cli_done_tag") : done.contains(r.minute) ? "  " + t("cli_late_tag") : state.again(r.minute, now).map { "  (\(t("again_at", ["time": whenText($0)])))" } ?? "")) }
            let o = settings.oneoff.filter { $0.date >= today }
            if !o.isEmpty {
                print(t("cli_oneoff_head"))
                for x in o { print("  \(x.date) \(x.time) \(name(x.name))\(x.by == "cli" ? " (\(t("by_cli")))" : "")") }
            }
            let h = settings.holidays.filter { $0 >= today }
            if !h.isEmpty { print(t("cli_holidays", ["dates": h.joined(separator: ", ")])) }
            if state.isOff(now) { print(t("cli_off_state")) }
            if let q = state.quietEnd(now) { print(t("quiet_title", ["time": whenText(q)])) }
        case "lang":
            guard rest.count == 1, rest[0] == "auto" || languages.contains(rest[0]) else { throw usage }
            try store.updateSettings { $0.lang = rest[0] }
            reloadSettings()
            print(t("cli_lang", ["lang": rest[0] == "auto" ? "auto (\(lang))" : lang]))
        default:
            throw usage
        }
    } catch let e as CLIError {
        return fail(e.message)
    } catch { return fail(t("cli_write_err", ["file": file, "err": error.localizedDescription])) }
    return 0
}

private var player: NSSound?
private var rang = Date.distantPast   // 마지막으로 소리를 낸 때
/// 고른 소리를 처음부터 낸다. 넣은 파일이 사라졌거나 깨졌으면 조용히 넘어가지 않고 맥의 경고음을 낸다
func ring() {
    hush()
    switch settings.sound {
    case "off": return
    case "mac": break
    case "mine": player = OwnSound.url.flatMap { NSSound(contentsOf: $0, byReference: true) }
    default: player = NSSound(named: settings.sound)
    }
    if player?.play() != true { NSSound.beep() }
    rang = Date()
    log("ring")
}
/// 마지막 카드가 떠 있는 동안 되풀이한다. 앞의 소리가 끝나고, 짧은 소리는 4초마다
func ringAgain(_ now: Date) { if player?.isPlaying != true, now.timeIntervalSince(rang) >= 4 { ring() } }
func hush() { player?.stop(); player = nil }
/// 넣은 파일이 나고 있는가. 정한 길이를 넘기면 멈춘다. 1초마다 부른다
func ringing() -> Bool {
    if let p = player, p.currentTime > OwnSound.limit { hush() }
    return settings.sound == "mine" && player?.isPlaying == true
}

/// 명령 「show」의 이름 → 화면 종류
let showNames = ["small": "ten", "large": "five", "center": "two", "late": "over", "ok": "ok"]
/// 「show」 뒤에 올 수 있는 것
let showable = showNames.keys + ["next", "pet", "releases", "license", "notifications", "settings"] + panes.map { "settings " + $0 }
/// 「card」로 할 수 있는 것. 떠 있는 카드의 단추와 같다
let cardActs = ["close", "fold", "open", "snooze"]
func showNote(_ what: String) -> Notification.Name { Notification.Name(appID + ".show." + what) }

// 앱으로 열리면(묶음 안의 실행 파일을 인자 없이) 창 모드, 그 밖에는 명령. 바로가기를 인자 없이 치면 사용법을 보여 준다
let cliArgs = Array(CommandLine.arguments.dropFirst())
if !cliArgs.isEmpty || !CommandLine.arguments[0].contains(".app/Contents/MacOS/") { exit(runCLI(cliArgs.isEmpty ? ["help"] : cliArgs)) }

// 두 번 켜지지 않게 한다 (로그인 자동 실행 + 직접 실행). 이미 켜져 있으면 설정 창만 띄운다
let lockFD = takeLock()
if lockFD == nil {
    DistributedNotificationCenter.default().postNotificationName(showNote("settings"), object: root.path, userInfo: nil, deliverImmediately: true)
    Thread.sleep(forTimeInterval: 0.2)
    exit(0)
}

// MARK: - 창

func log(_ m: String) {
    let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
    print("\(f.string(from: Date())) \(m)"); fflush(stdout)
}

enum Mode: Equatable {
    case card(Int, Stage)
    case mini(Int)
    case ok(Int)
    case preview(String)   // 화면 종류(ten·five·two·over·ok)
    case peek   // 노치에 마우스를 올림: 쉬는 캐릭터와 다음 알람
}

final class AlarmApp: NSObject, NSApplicationDelegate, NSMenuDelegate, WKScriptMessageHandler {
    var item: NSStatusItem!
    var day = ""
    var shown: [Int: Set<Stage>] = [:]   // 알람별로 이미 띄운 단계
    var folded: Set<Int> = []
    var closed: Set<Int> = []   // 마지막 카드까지 닫은 알람
    var mode: Mode?
    var hideAt: Date?   // 완료 확인 표시에만 쓴다
    var islands: [Island] = []
    var dims: [NSWindow] = []
    var hover = Hover()
    var mouseAt = NSPoint.zero
    var peekOn: Notch?      // 마우스를 올린 화면
    var peekShown = Data()  // 보여 주고 있는 내용
    var hold = Date.distantPast   // 명령이 연 노치 화면은 마우스가 없어도 이때까지 둔다
    var list: [Report] = []
    var snap = Snapshot(active: nil, stage: .none, next: nil, upcoming: nil, missed: [])
    var state = DayState()
    let model = SettingsModel()
    var screenWork: DispatchWorkItem?
    var shownLayout = ""
    var spoken: Mode?
    var titleShown = ""
    var banner = false   // macOS 알림을 켜 둔 것으로 알고 있는가
    var nextNews = Date.distantPast   // 새 버전이 나왔는지 다음에 물어볼 때

    func screenLayout() -> String {
        NSScreen.screens.map { NSStringFromRect($0.frame) + "\($0.safeAreaInsets.top)" }.joined(separator: "|")
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        NSApp.mainMenu = editMenu()
        model.onChange = { [weak self] in self?.tick() }
        model.onPreview = { [weak self] in self?.preview($0) }
        model.peek = { [weak self] in self?.peekInfo() ?? [:] }
        model.ringing = ringing
        model.bannerBlocked = { [weak self] in self?.banner == true && Banner.one.blocked }
        model.onFront = { [weak self] in if self?.banner == true { Banner.one.check { self?.model.sync() } } }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        let watch = Timer(timeInterval: 0.1, repeats: true) { [weak self] w in
            guard let self else { return }
            // 마우스가 멈춰 있으면 0.3초마다만 본다. 노치 위에 있거나 카드가 열려 있으면 늘 0.1초
            let p = NSEvent.mouseLocation
            if p != self.mouseAt { self.mouseAt = p } else if self.mode != .peek, !self.islands.contains(where: { $0.notch.hot.contains(p) }) { w.fireDate = Date() + 0.3 }
            self.watchMouse()
        }
        watch.tolerance = 0.03
        timer.tolerance = 0.1
        RunLoop.main.add(watch, forMode: .common)
        // 화면 설정 알림은 몰려서 오므로, 잠잠해진 뒤 배치가 실제로 바뀌었을 때만 다시 띄운다
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.screenWork?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self, self.screenLayout() != self.shownLayout else { return }
                self.buildIslands()
                if self.mode == .peek { self.present(nil) } else if let m = self.mode { self.present(m, force: true) }
            }
            self?.screenWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
        }
        for what in showable + cardActs + ["uninstall", "quit"] {
            DistributedNotificationCenter.default().addObserver(forName: showNote(what), object: root.path, queue: .main) { [weak self] _ in
                guard let self else { return }
                self.tick()   // 바로 앞의 명령이 바꾼 설정까지 읽고 띄운다
                DistributedNotificationCenter.default().postNotificationName(showNote(self.obey(what) ? "got" : "no"), object: root.path, userInfo: nil, deliverImmediately: true)
            }
        }
        reloadSettings()
        trimLog()
        AI.refresh()
        buildIslands()
        tick()
        // 처음 열면 메뉴 막대에만 있어서 찾기 어렵다. 설정 창을 띄우고 두 가지(로그인할 때 실행, 새 버전)를 묻는다. 창을 그냥 닫아도 다시 묻지 않는다
        let hello = settings.news == nil && !settingsBroken, say = ProcessInfo.processInfo.environment["DYNYAMIC_SAY"]   // say: 업데이트가 끝났거나 되돌렸다
        if hello { try? model.change { $0.news = $0.news ?? false } }
        if hello || say != nil { model.open(hello ? "look" : "general", hello: hello, say: say ?? "") }
        DistributedNotificationCenter.default().postNotificationName(showNote("up"), object: root.path, userInfo: nil, deliverImmediately: true)
    }

    // 켜져 있는 앱을 다시 열면(Finder·Spotlight) 설정 창을 띄운다
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { openSettings(); return false }

    /// 명령이 시킨 일을 한다. 지금 할 수 없으면 false
    func obey(_ what: String) -> Bool {
        if let k = showNames[what] { preview(k); return true }
        switch (what, mode) {
        case ("close", .preview?), ("close", .peek?), ("open", .mini?): press(what)
        case ("close", .card(_, let s)?) where !s.isCenter: press(what)
        case ("fold", .card(_, let s)?) where s.isCenter: press(what)
        case ("snooze", .card(_, let s)?) where s.isCenter: press(what)
        case ("snooze", .mini?): press(what)
        case ("close", _), ("fold", _), ("open", _), ("snooze", _): return false
        case ("next", .card?), ("next", .mini?), ("pet", .card?), ("pet", .mini?): return false   // 진짜 알람의 자리를 빼앗지 않는다
        case ("next", _), ("pet", _):
            guard let i = islands.first(where: { $0.notch == peekOn }) ?? targets().first else { return false }
            if mode != .peek { peekOn = i.notch; present(.peek) }
            hold = Date() + 6
            if what == "pet" { DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { i.web.evaluateJavaScript("playing?.poke()") } }   // 다 펼쳐진 뒤에
        case ("quit", _): DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.quit() }   // 답을 보낸 뒤에
        case ("uninstall", _): model.open("general", ask: true)
        case ("settings", _): openSettings()
        default: if what.hasPrefix("settings ") { model.open(String(what.dropFirst(9))) } else { openOutside(what) }
        }
        return true
    }

    func buildIslands() {
        islands.forEach { $0.discard() }
        shownLayout = screenLayout()
        islands = NSScreen.screens.map { Island(Notch($0), page: resources.appendingPathComponent("web/alarm.html"), handler: self) }
    }

    func watchMouse() {
        let p = NSEvent.mouseLocation, open = mode == .peek
        if open, let i = islands.first(where: { $0.notch == peekOn }) {
            if Date() < hold { return }
            let hit = i.window.frame.insetBy(dx: -8, dy: -8).contains(p)
            if hover.step(open: true, blocked: false, hit: hit, need: 0) == .close { present(nil) }
            return
        }
        let at = targets().first { $0.notch.hot.contains(p) }
        // 노치가 없는 화면은 맨 위 끝을 자주 스치므로 더 머물러야 연다
        guard hover.step(open: false, blocked: mode != nil, hit: at != nil, need: at?.notch.real == true ? 2 : 4) == .open else { return }
        peekOn = at!.notch
        present(.peek)
    }

    func targets() -> [Island] { settings.screens == "main" ? Array(islands.prefix(1)) : islands }

    func tick() {
        let now = Date(), today = dayString(now - 3600)   // 자정 뒤 한 시간은 어제 알람이 이어지므로, 지난 날의 것은 01:00에 지운다
        let before = lang
        reloadSettings()
        _ = ringing()
        if settings.banner != banner { banner = settings.banner; if banner { Banner.one.check { [weak self] in self?.model.sync() } } }
        askNews(now)
        defer { model.sync() }
        if lang != before, let m = mode { present(m, force: true) }   // 언어를 바꾸면 떠 있는 화면도 바로 바꾼다
        if today != day, store.loadState().rested(now) {   // 미뤄서 1시를 넘긴 알람은 끝난 뒤에
            day = today
            func past(_ d: String) -> Bool { parseDay(d) != nil && d < today }   // 손으로 잘못 적은 날짜는 지우지 않고 둔다
            if settings.oneoff.contains(where: { past($0.date) }) || (settings.holidays + settings.recurring.flatMap { $0.skip ?? [] }).contains(where: past) {
                try? model.change { s in
                    s.oneoff.removeAll { past($0.date) }; s.holidays.removeAll(where: past)
                    for i in s.recurring.indices { s.recurring[i].skip?.removeAll(where: past) }
                }
                return   // change가 tick을 다시 부른다
            }
        }
        let next = snap.next
        refresh(now)
        // 마지막 카드(center)가 없는 알람은 맨 뒤의 카드를 닫은 것이 확인이다. 놓친 것으로 치지 않는다
        let seen = snap.missed.filter { r in closed.contains(r.minute) && !r.reminders.contains { $0.kind == .center } }.map(\.minute)
        if !seen.isEmpty { closed.subtract(seen); finish(seen, now) }
        updateTitle(now)

        let quiet = state.quietEnd(now) != nil, active = quiet ? nil : snap.active
        let fresh = active.map { !(shown[$0.minute] ?? []).contains(snap.stage) } ?? false   // 아직 띄우지 않은 단계인가
        switch mode {
        case .ok:
            if let h = hideAt, now < h { return }
            present(nil)
        case .peek where !fresh:
            if peekData() != peekShown { present(.peek, force: true) }
            return
        case .preview where !fresh: return   // 미리보기는 누를 때까지 남는다. 진짜 알람의 새 단계가 오면 그쪽에 자리를 넘긴다
        default: break
        }
        if !quiet, active == nil, case .card(let m, .card(_, let k))? = mode, k != .center,
           snap.missed.contains(where: { $0.minute == m }) { return }   // 닫기는 사용자 클릭으로만
        guard let a = active else { present(nil); return }

        if fresh {
            shown[a.minute, default: []].insert(snap.stage)
            folded.remove(a.minute)
            present(.card(a.minute, snap.stage), force: true)
            ring()
            if banner { Banner.one.post(a.minute, a.label, when(a, clock(now))) }
            return
        }
        if snap.stage.isCenter {
            present(folded.contains(a.minute) ? .mini(a.minute) : .card(a.minute, snap.stage), force: snap.next != next)
            if settings.again, case .card? = mode { ringAgain(now) }
        } else if mode != .card(a.minute, snap.stage) {
            present(nil)
        }
    }

    /// 켜 두었으면 앱을 켤 때와 그 뒤로 하루에 한 번 새 버전이 있는지만 물어본다. 받지는 않는다. 묻지 못했으면 한 시간 뒤에 다시
    func askNews(_ now: Date) {
        if settings.news != true { model.news = nil; nextNews = .distantPast }
        guard settings.news == true, now >= nextNews else { return }
        nextNews = now + 86400
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let r = Result { try Update.find()?.version }
            DispatchQueue.main.async {
                guard let self, settings.news == true else { return }
                switch r {
                case .success(let v): self.model.news = v; log("news \(v ?? "none")"); self.model.sync()
                case .failure: self.nextNews = Date() + 3600
                }
            }
        }
    }

    /// 「5분 뒤 다시」를 누른 알람에 적는 말
    func again(_ r: Report, _ now: Date) -> String { t("again_at", ["time": whenText(state.again(r.minute, now) ?? now)]) }

    /// 메뉴 막대와 macOS 알림에 적는 때: 「15:30 · 10분」
    func when(_ a: Report, _ sec: Int) -> String {
        let r = a.minute * 60 - sec
        return r > 0 ? "\(a.hhmm) · \(remainText(r, S))" : -r < 60 ? "\(a.hhmm) · \(t("now"))" : t("title_late", ["time": a.hhmm, "n": "\(-r / 60)"])
    }

    func updateTitle(_ now: Date) {
        let sec = clock(now)
        var text: String
        var red = false
        let quiet = state.quietEnd(now)
        if let quiet {
            text = t("quiet_title", ["time": whenText(quiet)])
        } else if let a = snap.active {
            let r = a.minute * 60 - sec
            text = when(a, sec)
            red = r <= 0
        } else if state.isOff(now) {
            text = t("off")
        } else if let r = snap.resting {
            text = again(r, now)
        } else if let m = snap.missed.last {
            text = t("missed", ["time": m.hhmm])
            red = true
        } else if let u = snap.upcoming {
            text = "\(u.hhmm) · \(remainText(u.minute * 60 - sec, S))"
        } else {
            text = t(settingsBroken ? "broken_title" : list.isEmpty ? "none" : "all_done")
            red = settingsBroken
        }
        var attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .semibold)]
        // 남은 시간을 숨겨도 지남·놓침은 글자로 보여 준다
        let icon = !settings.menuTime && !red
        let key = "\(text) \(red) \(icon) \(quiet != nil)"
        if key == titleShown { return }   // 같은 글자를 매초 다시 넣으면 화면마다 다시 그려 CPU를 4%쯤 쓴다
        titleShown = key
        item.button?.image = icon ? menuMark(quiet: quiet != nil, text) : nil
        item.button?.toolTip = text
        if icon { text = "" }
        if red { attrs[.foregroundColor] = NSColor.systemRed }
        item.button?.attributedTitle = NSAttributedString(string: text, attributes: attrs)
    }

    // MARK: 표시

    func preview(_ k: String) { present(.preview(k), force: true); if k != "ok" { ring() } }

    func present(_ newMode: Mode?, force: Bool = false) {
        if newMode == mode && !force { return }
        if newMode == nil { log("hide") }
        switch newMode {
        case .card?, .preview?: break
        default: if mode != nil, mode != .peek { hush(); if banner { Banner.one.clear() } }   // 카드를 닫거나 접으면 소리와 알림도 거둔다
        }
        let hadDim = !dims.isEmpty
        dims.forEach { $0.orderOut(nil) }
        dims = []
        mode = newMode
        if newMode != .peek { peekOn = nil }
        guard let newMode else { islands.forEach { $0.close() }; return }
        if newMode == .peek {
            peekShown = peekData()
            for i in islands { i.notch == peekOn ? i.show(try! JSONSerialization.jsonObject(with: peekShown) as! [String: Any], size: NSSize(width: 600, height: 236)) : i.close() }
            log("peek")
            return
        }

        let minute: Int, stage: Stage
        switch newMode {
        case .card(let m, let s): minute = m; stage = s
        case .mini(let m): minute = m; stage = .card(0, .center)
        case .ok(let m): minute = m; stage = .none
        case .preview(let k):
            let kind: CardKind = k == "ten" ? .small : k == "five" ? .large : .center
            let lead = max(settings.reminders.first { $0.kind == kind }?.lead ?? (kind == .small ? 10 : kind == .large ? 5 : 2), 1)
            stage = k == "ok" ? .none : .card(lead, kind)
            minute = clock(Date()) / 60 + (k == "over" ? -1 : lead)
        case .peek: return
        }
        let kindName: String = {
            switch newMode {
            case .preview(let k): return k
            case .card:
                switch stage {
                case .card(_, .small): return "ten"
                case .card(_, .large): return "five"
                case .card(_, .center): return "two"
                default: return "over"
                }
            case .mini: return "mini"
            case .ok: return "ok"
            case .peek: return "peek"
            }
        }()
        let report = list.first { $0.minute == minute } ?? Report(minute: minute, names: [t("report")], reminders: settings.reminders)
        let target = dateOf(minute)
        var isPreview = false
        if case .preview = newMode { isPreview = true }
        var payload: [String: Any] = ["kind": kindName, "time": report.hhmm, "label": report.label,
                                      "target": target.timeIntervalSince1970 * 1000, "next": "",
                                      "lang": lang, "s": S, "look": settings.look.card(minute)]
        if let n = snap.next, n.minute != minute, kindName != "ok", !isPreview { payload["next"] = "\(n.hhmm) \(n.label)" }
        if kindName == "ok" {
            if isPreview { hideAt = Date() + 2.5; mode = .ok(minute) }   // 완료 화면은 미리보기도 저절로 닫힌다
            payload["after"] = snap.upcoming.map { t("ok_next", ["time": $0.hhmm]) }
                ?? (snap.missed.last.map { t("ok_missed", ["time": $0.hhmm]) } ?? t("ok_none"))
        }
        let show = targets()
        for i in islands {
            guard show.contains(where: { $0 === i }) else { i.close(); continue }
            let f = i.notch.screen, size: NSSize
            switch kindName {
            case "ten": size = NSSize(width: 480, height: 204)
            case "five": size = NSSize(width: min(820, f.width - 48), height: 300)
            case "mini": size = NSSize(width: i.notch.rect.width + 220, height: max(i.notch.rect.height, 38))
            case "ok": size = NSSize(width: 540, height: 204)
            default: size = NSSize(width: 640, height: 500)
            }
            if settings.dim && (kindName == "two" || kindName == "over") {
                let dim = Panel(f, level: Island.level - 1)
                dim.backgroundColor = NSColor(calibratedRed: 0.05, green: 0.08, blue: 0.09, alpha: 0.55)
                dim.ignoresMouseEvents = true   // 뒤쪽 창을 그대로 클릭할 수 있게
                dim.alphaValue = hadDim ? 1 : 0
                dim.orderFrontRegardless()
                dim.animator().alphaValue = 1
                dims.append(dim)
            }
            i.show(payload, size: size)
        }
        // 카드는 초점을 받지 않는 창이라 VoiceOver가 스스로 읽지 않는다
        if newMode != spoken, case .card = newMode {
            let left = Int(target.timeIntervalSinceNow.rounded(.up))
            let say = [left > 0 ? t("min_before", ["n": "\((left + 59) / 60)"]) : t("now"), report.hhmm, report.label].joined(separator: ", ")
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                                 userInfo: [.announcement: say, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
        spoken = newMode
        log("show \(kindName) \(report.hhmm)")
    }

    /// 마우스를 올렸을 때의 내용. 남은 시간은 화면에서 세므로 알람·완료가 달라질 때만 바뀐다
    func peekData() -> Data {
        try! JSONSerialization.data(withJSONObject: peekInfo().merging(["kind": "peek", "lang": lang, "s": S]) { $1 }, options: .sortedKeys)
    }
    func peekInfo() -> [String: Any] {
        let now = Date(), rows = agenda(now: now, state: state, settings: settings, defaultName: t("report"), limit: 4)
        let over = state.over, today = reports(on: now, settings: settings, defaultName: t("report")).filter { state.isDone($0.minute) || !over.contains($0.minute) }   // 지난 시각에 새로 넣은 것은 세지 않는다
        let wd = t("wd").split(separator: " ")
        func day(_ u: Upcoming) -> String {
            if u.days < 2 { return u.days == 0 ? "" : t("tomorrow") }
            let c = gregorian.dateComponents([.month, .day, .weekday], from: u.date)
            return "\(c.month!)/\(c.day!) (\(wd[(c.weekday! + 5) % 7]))"
        }
        var p: [String: Any] = ["off": state.isOff(now), "look": settings.look.card(rows.first?.report.minute ?? dayStart(now)),   // 다음에 올 캐릭터가 쉬고 있다
            "rows": rows.map { ["day": day($0), "time": $0.report.hhmm, "label": $0.report.label, "target": $0.date.timeIntervalSince1970 * 1000] },
            "done": today.filter { state.isDone($0.minute) }.count, "total": today.count]
        if let q = state.quietEnd(now) { p["quiet"] = t("quiet_title", ["time": formatHHMM(secondsOfDay(q) / 60)]) }   // 노치 왼쪽은 좁아 시각만
        // 미뤄 둔 알람이 먼저, 그다음은 놓친 알람, 없으면 카드가 이미 시작된 알람
        if let r = snap.resting { p["again"] = again(r, now); p["minute"] = r.minute }
        else if let m = snap.missed.last { p["missed"] = t("missed", ["time": m.hhmm]); p["minute"] = m.minute }
        else if let a = snap.active { p["minute"] = a.minute }
        return p
    }

    // 알람 화면의 버튼
    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        if let action = message.body as? String { press(action) }
    }
    func press(_ action: String) {
        let minute: Int?
        switch mode {
        case .card(let m, _), .mini(let m): minute = m
        default: minute = nil
        }
        log("button \(action)")
        if case .preview = mode { present(nil); return }
        if action == "settings" { present(nil); openSettings(); return }
        if action == "add" { present(nil); addOneOff(); return }
        if action.hasPrefix("done:"), let m = Int(action.dropFirst(5)) { markDone(m); return }
        if action == "open", case .mini(let m) = mode { folded.remove(m); present(.card(m, snap.stage)); return }
        if action == "close" {
            if case .card(let m, .card(let lead, _)) = mode, lead == list.first(where: { $0.minute == m })?.reminders.map(\.lead).min() { closed.insert(m) }
            present(nil)
            return
        }   // 그 단계 카드만 닫는다. shown에 남아 다시 뜨지 않고, 다음 단계는 예정대로
        guard let m = minute else { return }
        if action == "done" { markDone(m) }
        if action == "fold" { folded.insert(m); present(.mini(m)) }
        if action == "snooze" {   // 처음 뜨는 것처럼 카드와 소리가 다시 나온다
            try? store.update { $0.snooze(m, Date()) }
            shown[m] = nil; folded.remove(m); closed.remove(m)
            present(nil); tick()
        }
    }

    /// 지금 상태를 읽고 띄울 알람을 정한다. 접어 둔 것은 「지남」 화면이 한 번 뜬 뒤에 접은 것만 친다
    func refresh(_ now: Date) {
        let was = state.over
        state = store.loadState()
        for m in was.subtracting(state.over) { shown[m] = nil; folded.remove(m); closed.remove(m) }   // 완료를 되돌린 알람은 카드부터 다시 띄운다
        list = reports(around: now, state: state, settings: settings, defaultName: t("report"))
        snap = evaluate(now: clock(now), reports: list, done: state.over,
                        folded: folded.filter { shown[$0]?.contains(.overdue) == true }, later: state.laterAt, settings)
    }

    func finish(_ minutes: [Int], _ now: Date) {
        try? store.update { st in minutes.forEach { st.finish($0) } }
        refresh(now)
    }

    func markDone(_ m: Int) {
        let now = Date()
        finish([m], now)
        updateTitle(now)
        if state.quietEnd(now) != nil { present(nil); return }
        hideAt = now + 2.5
        present(.ok(m), force: true)
    }

    // MARK: 메뉴 막대

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        @discardableResult
        func add(_ title: String, _ action: Selector?, _ obj: Any? = nil, key: String = "", to: NSMenu? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.target = self
            i.representedObject = obj
            i.isEnabled = action != nil
            (to ?? menu).addItem(i)
            return i
        }
        let now = Date(), quiet = state.quietEnd(now)
        if settingsBroken { add(t("broken"), #selector(openSettings)) }
        if let quiet { add(t("quiet_title", ["time": whenText(quiet)]), nil) }
        if let r = snap.resting { add("\(again(r, now)) · \(r.label)", nil) }
        if let a = snap.active ?? snap.upcoming {
            add(t("menu_next", ["time": a.hhmm, "label": a.label]), nil)
        } else if state.isOff(now) {
            add(t("menu_off_state"), nil)
        } else {
            add(t("ok_none"), nil)
        }
        for r in snap.missed + [snap.resting, snap.active ?? snap.upcoming.flatMap { $0 == snap.resting ? nil : $0 }].compactMap({ $0 }) {
            add(t(r.label == t("report") ? "menu_done_fixed" : "menu_done_named", ["time": r.hhmm, "label": r.label]), #selector(menuDone(_:)), r.minute)
        }
        if let r = state.lastDone(in: list) { add(t("menu_undo", ["time": r.hhmm, "label": r.label]), #selector(menuUndo(_:)), r.minute) }
        menu.addItem(.separator())
        add(t("add"), #selector(addOneOff))
        let hours = NSMenu()
        if quiet != nil { add(t("quiet_stop"), #selector(menuQuiet(_:)), 0, to: hours); hours.addItem(.separator()) }
        for h in [1, 2, 3, 4, 6, 8] { add(t("quiet_h", ["h": "\(h)", "time": whenText(now + Double(h) * 3600)]), #selector(menuQuiet(_:)), h, to: hours) }
        add(t("quiet"), #selector(menuQuiet(_:))).submenu = hours
        add(t(state.isOff(now) ? "on_menu" : "off"), #selector(toggleOff))
        menu.addItem(.separator())
        if let v = model.news { add(t("menu_news", ["v": v]), #selector(openNews)) }
        add(t("look_menu"), #selector(openLook))
        add(t("settings"), #selector(openSettings), key: ",")
        add(t("quit"), #selector(quit))
    }

    /// 메뉴 막대 앱에는 편집 메뉴가 없어서 입력 칸의 ⌘C·⌘V와 ⌘W가 안 된다. 보이지 않는 메뉴로 넣어 준다.
    func editMenu() -> NSMenu {
        let main = NSMenu(), holder = NSMenuItem(), m = NSMenu()
        for (title, sel, key) in [("Undo", "undo:", "z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"),
                                  ("Select All", "selectAll:", "a"), ("Close", "performClose:", "w")] {
            m.addItem(NSMenuItem(title: title, action: Selector((sel)), keyEquivalent: key))
        }
        holder.submenu = m
        main.addItem(holder)
        return main
    }

    @objc func menuDone(_ i: NSMenuItem) { if let m = i.representedObject as? Int { markDone(m) } }

    @objc func menuUndo(_ i: NSMenuItem) {
        guard let m = i.representedObject as? Int else { return }
        try? store.update { $0.done.removeAll { $0 == stamp(m) } }
        tick()
    }

    @objc func menuQuiet(_ i: NSMenuItem) {
        guard let h = i.representedObject as? Int else { return }
        try? store.update { $0.quiet = h == 0 ? nil : Date() + Double(h) * 3600 }
        tick()
    }

    @objc func openSettings() { model.open() }

    @objc func openNews() { model.open("general") }

    @objc func openLook() { model.open("look") }

    @objc func addOneOff() { model.open("alarm", add: true) }

    @objc func toggleOff() {
        let now = Date()
        try? store.update { $0.setOff(!$0.isOff(now), now) }
        tick()
    }

    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AlarmApp()
app.delegate = delegate
app.run()
