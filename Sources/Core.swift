import Foundation
#if os(Windows)
import WinSDK
func wide<R>(_ s: String, _ f: (UnsafePointer<WCHAR>) -> R) -> R { s.withCString(encodedAs: UTF16.self, f) }
func winError() -> Error { NSError(domain: "Windows", code: Int(GetLastError())) }
#endif

// MARK: - settings.json

/// 매주 반복. name이 비면 언어별 기본 이름(「알람」「Alarm」…)
struct Recurring: Codable, Equatable, Identifiable {
    var id = UUID().uuidString
    var time: String
    var name = ""
    var days: [String]
    var on = true
    var reminders: [Reminder]?   // nil이면 공통 시점
    var skip: [String]?          // 이 알람만 울리지 않는 날짜(yyyy-MM-dd). 없으면 nil

    init(time: String, name: String = "", days: [String], on: Bool = true, reminders: [Reminder]? = nil, skip: [String]? = nil) {
        self.time = time; self.name = name; self.days = days; self.on = on; self.reminders = reminders; self.skip = skip
    }
    /// 그 날짜(와 그 요일)에 울리는가. 모두가 쉬는 날은 부르는 쪽이 먼저 가린다
    func rings(_ date: String, _ weekday: String) -> Bool { on && days.contains(weekday) && skip?.contains(date) != true }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        time = try c.decode(String.self, forKey: .time)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        days = try c.decode([String].self, forKey: .days)
        on = try c.decodeIfPresent(Bool.self, forKey: .on) ?? true
        reminders = try c.decodeReminders(forKey: .reminders).map(normalizedReminders)
        skip = try c.decodeIfPresent([String].self, forKey: .skip)
    }
}

/// 날짜 하나에만 뜬다. by: 명령으로 넣었으면 "cli"
struct OneOff: Codable, Equatable, Identifiable {
    var id = UUID().uuidString
    var date: String
    var time: String
    var name = ""
    var by = ""
    var reminders: [Reminder]?   // nil이면 공통 시점

    init(date: String, time: String, name: String = "", by: String = "", reminders: [Reminder]? = nil) {
        self.date = date; self.time = time; self.name = name; self.by = by; self.reminders = reminders
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        date = try c.decode(String.self, forKey: .date)
        time = try c.decode(String.self, forKey: .time)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        by = try c.decodeIfPresent(String.self, forKey: .by) ?? ""
        reminders = try c.decodeReminders(forKey: .reminders).map(normalizedReminders)
    }
}

/// 알람 카드의 종류
enum CardKind: String, Codable, CaseIterable, Hashable {
    case small, large, center
}

/// 알람 시각 lead분 전에 kind 카드를 띄운다. 카드는 사용자가 누르거나 다음 줄의 카드가 뜰 때까지 남는다
struct Reminder: Codable, Equatable, Hashable {
    var lead: Int
    var kind: CardKind
}

/// 목록 디코드: 모르는 종류 같은 깨진 줄 하나 때문에 설정 전체가 「깨짐」이 되지 않도록 그 줄만 버린다
private struct LossyReminder: Decodable {
    let value: Reminder?
    init(from d: Decoder) throws { value = try? Reminder(from: d) }
}
extension KeyedDecodingContainer {
    func decodeReminders(forKey k: Key) throws -> [Reminder]? {
        guard let raw = try decodeIfPresent([LossyReminder].self, forKey: k) else { return nil }
        let ok = raw.compactMap(\.value)
        return !raw.isEmpty && ok.isEmpty ? nil : ok   // 줄이 있었는데 전부 깨졌으면 「없음」이 아니라 공통/기본값으로
    }
}

let defaultReminders = [Reminder(lead: 10, kind: .small), Reminder(lead: 5, kind: .large), Reminder(lead: 2, kind: .center)]
let reminderLeads = 0...60

/// 목록 규칙: 0~60분, 같은 분은 한 줄, 마지막 카드는 한 줄만이고 맨 마지막(가장 작은 분), 작은·큰 카드는 1분 이상.
/// 맞으면 nil, 틀리면 문구 키와 변수
func checkReminders(_ list: [Reminder]) -> (String, [String: String])? {
    for x in list where !reminderLeads.contains(x.lead) || (x.kind != .center && x.lead == 0) {
        return ("rem_range", ["n": "\(x.lead)"])
    }
    if let d = Dictionary(grouping: list, by: \.lead).first(where: { $0.value.count > 1 }) { return ("rem_dup", ["n": "\(d.key)"]) }
    let centers = list.filter { $0.kind == .center }
    if centers.count > 1 { return ("rem_center_one", [:]) }
    if let c = centers.first, let x = list.first(where: { $0.kind != .center && $0.lead <= c.lead }) {
        return ("rem_center_last", ["n": "\(x.lead)", "c": "\(c.lead)"])
    }
    return nil
}

/// 손으로 고친 파일이나 합친 목록을 규칙에 맞춘다: 범위 밖·중복을 버리고, 마지막 카드는 가장 이른 것 하나만 두며 그 뒤의 카드 줄은 버린다
func normalizedReminders(_ list: [Reminder]) -> [Reminder] {
    var seen = Set<Int>(), out: [Reminder] = []
    for x in list.sorted(by: { $0.lead > $1.lead }) where reminderLeads.contains(x.lead) && !seen.contains(x.lead) && (x.kind == .center || x.lead > 0) {
        seen.insert(x.lead); out.append(x)
    }
    if let c = out.first(where: { $0.kind == .center }) {
        out = out.filter { $0.kind != .center ? $0.lead > c.lead : $0 == c }
    }
    return out
}

// MARK: 캐릭터와 배경

/// 고를 수 있는 값. 그림은 web/cast.js(캐릭터·소품)와 web/bg.js(배경)에 있고, 시험이 두 목록이 같은지 본다
let characters = ["cat", "dog", "rabbit", "bear", "duck"]
let commonItems = ["none", "scarf", "bowtie", "glasses", "shades", "headphone", "ribbon", "flower", "sprout", "crown", "party", "santa"]
let ownItems = ["cat": ["bell", "yarn", "fish", "mouse", "box"], "dog": ["furoshiki", "bone", "propeller", "ball", "frisbee"], "rabbit": ["carrot", "clover", "cape", "moon", "strawberry"], "bear": ["bee", "nightcap", "acorn", "honey", "mushroom"], "duck": ["tube", "rainhat", "snorkel", "boat", "sailor"]]   // 그 캐릭터만 쓰는 것
let backgrounds = ["auto", "black", "day", "sunset", "night", "city", "sea", "forest", "blossom", "snow"]
let coatCount = 3
func items(_ who: String) -> [String] { commonItems + (ownItems[who] ?? []) }

/// 한 캐릭터의 차림
struct Outfit: Codable, Equatable {
    var coat = 0         // 0..<coatCount
    var item = "none"    // items(who) 중 하나
    var bg = "auto"      // auto는 캐릭터에 어울리는 색
}

/// 누가 나올지와, 캐릭터마다 따로 기억하는 차림
struct Look: Codable, Equatable {
    var who = "cat"      // characters 중 하나 또는 random(알람마다 다르게)
    var each: [String: Outfit] = [:]

    init() {}
    init(from d: Decoder) throws {   // 손으로 고친 파일의 모르는 값 때문에 설정 전체가 깨지지 않게, 그 값만 처음 값으로
        struct Raw: Decodable { var coat: Int?, item: String?, bg: String?
            enum K: CodingKey { case coat, item, bg }
            init(from d: Decoder) throws { let c = try d.container(keyedBy: K.self); coat = try? c.decode(Int.self, forKey: .coat); item = try? c.decode(String.self, forKey: .item); bg = try? c.decode(String.self, forKey: .bg) } }
        let c = try d.container(keyedBy: CodingKeys.self), raw = (try? c.decode([String: Raw].self, forKey: .each)) ?? [:]
        if let w = try? c.decode(String.self, forKey: .who), (characters + ["random"]).contains(w) { who = w }
        for (id, r) in raw where characters.contains(id) {
            each[id] = Outfit(coat: min(max(r.coat ?? 0, 0), coatCount - 1), item: r.item.flatMap { items(id).contains($0) ? $0 : nil } ?? "none", bg: r.bg.flatMap { backgrounds.contains($0) ? $0 : nil } ?? "auto")
        }
    }

    subscript(_ id: String) -> Outfit { each[id] ?? Outfit() }
    func json(_ id: String) -> [String: Any] { let o = self[id]; return ["who": id, "coat": o.coat, "item": o.item, "bg": o.bg] }

    /// 이 알람에 나올 캐릭터와 차림. 「매번 다르게」는 한 알람의 여러 카드에 같은 캐릭터가 나오도록 알람의 때로만 정한다
    func card(_ minute: Int) -> [String: Any] {
        guard who == "random" else { return json(who) }
        let h = "\(minute)".utf8.reduce(UInt32(2166136261)) { ($0 ^ UInt32($1)) &* 16777619 }
        return json(characters[Int(h >> 8) % characters.count])
    }
}

/// 명령 「look 항목=값」과 설정 창이 함께 쓴다. 색·소품·배경은 지금 고른 캐릭터의 것만 바뀐다. coat는 사람이 세는 대로 1부터
func applyLook(_ key: String, _ value: String, to l: inout Look) -> (String, [String: String])? {
    func choice(_ v: [String]) -> (String, [String: String]) { ("cli_set_value", ["key": key, "values": v.joined(separator: ", ")]) }
    if key == "who" { guard (characters + ["random"]).contains(value) else { return choice(characters + ["random"]) }; l.who = value; return nil }
    guard l.who != "random" else { return ("cli_look_random", [:]) }
    var o = l[l.who]
    switch key {
    case "item":
        guard items(l.who).contains(value) else {
            guard let owner = characters.first(where: { ownItems[$0]!.contains(value) }) else { return choice(items(l.who)) }
            return ("cli_look_own", ["item": value, "owner": owner, "who": l.who, "values": items(l.who).joined(separator: ", ")])
        }
        o.item = value
    case "bg": guard backgrounds.contains(value) else { return choice(backgrounds) }; o.bg = value
    default: guard let n = Int(value), (1...coatCount).contains(n) else { return ("cli_range", ["key": key, "min": "1", "max": "\(coatCount)"]) }; o.coat = n - 1
    }
    l.each[l.who] = o
    return nil
}

/// 컴퓨터에 들어 있는 소리(맥은 /System/Library/Sounds, 윈도우는 C:\Windows\Media). 소리 파일을 따로 넣지 않는다. soundOn: 고른 것 없이 켰을 때
/// 새 버전을 앱이 스스로 받는가. 스토어에서 받은 앱은 스토어가 바꾼다(윈도우의 runApp·runCLI 앞에서 정한다)
var selfUpdate = true
#if WINUI
let sounds = ["Alarm", "Ring"].flatMap { n in (1...10).map { n + ($0 < 10 ? "0" : "") + String($0) } } + ["chimes", "chord", "ding", "notify", "tada"], soundOn = "chimes"
let linkable = false   // TOODDAE는 맥에만 있다
#else
let linkable = true
let soundOn = "Glass", sounds = ["Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero", "Morse", "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink"]
#endif
/// 고를 수 있는 소리. mac: 맥이나 윈도우의 기본 소리, mine: 사용자가 넣은 파일(Env의 OwnSound)
let soundChoices = ["off", "mac", "mine"] + sounds

struct Settings: Codable, Equatable {
    var lang = "auto"
    var recurring: [Recurring] = []
    var holidays: [String] = []
    var oneoff: [OneOff] = []
    var reminders = defaultReminders   // 공통 시점
    var overdue = 10
    var group = 15
    var dim = true
    var screens = "all"     // all · main
    var menuTime = true
    var sound = "off"       // soundChoices 중 하나. 카드가 뜰 때 낸다
    var banner = false      // 카드가 뜰 때 macOS 알림도 보낸다
    var again = false       // 마지막 카드가 떠 있는 동안 소리를 되풀이한다
    var news: Bool?         // 새 버전이 나왔는지 하루에 한 번 물어본다. 없음 = 처음 열 때 아직 묻지 않았다
    var tooddae = true      // 투때가 넘긴 할 일도 울린다
    var look = Look()
    /// 투때가 넘긴 할 일. Store가 읽을 때 채운다. 설정 파일에는 적지 않는다(아래 목록에 없다)
    var linked: [Linked] = []

    enum CodingKeys: String, CodingKey { case lang, recurring, holidays, oneoff, reminders, overdue, group, dim, screens, menuTime, sound, banner, again, news, tooddae, look }

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ def: T) throws -> T { try c.decodeIfPresent(T.self, forKey: k) ?? def }
        self.init()
        lang = try get(.lang, lang); recurring = try get(.recurring, recurring)
        holidays = try get(.holidays, holidays); oneoff = try get(.oneoff, oneoff)
        overdue = try get(.overdue, overdue); group = try get(.group, group); dim = try get(.dim, dim)
        screens = try get(.screens, screens); menuTime = try get(.menuTime, menuTime)
        look = try get(.look, look); sound = try get(.sound, sound); banner = try get(.banner, banner)
        again = try get(.again, again); tooddae = try get(.tooddae, tooddae); news = try c.decodeIfPresent(Bool.self, forKey: .news)
        reminders = try c.decodeReminders(forKey: .reminders) ?? reminders
        normalize()
    }

    /// 손으로 고친 파일의 범위 밖 값을 맞춘다
    mutating func normalize() {
        reminders = normalizedReminders(reminders)
        overdue = min(max(overdue, 1), 60)
        group = min(max(group, 0), 60)
        if !soundChoices.contains(sound) { sound = "off" }
        for i in recurring.indices {
            recurring[i].name = cleanName(recurring[i].name)
            recurring[i].skip = recurring[i].skip.flatMap { $0.isEmpty ? nil : Set($0).sorted() }
        }
        for i in oneoff.indices { oneoff[i].name = cleanName(oneoff[i].name) }
    }
}

/// 이름은 한 줄이다. 줄바꿈과 제어 문자는 띄어쓰기로 바꾸고 200자에서 자른다(명령의 출력이 여러 줄로 깨지거나 터미널을 건드리지 않게). 이모지를 잇는 글자는 그대로 둔다
func cleanName(_ s: String) -> String {
    let one = String(String.UnicodeScalarView(s.unicodeScalars.map { [.control, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) ? " " : $0 }))
    return String(one.trimmingCharacters(in: .whitespaces).prefix(200))
}

// MARK: - today.json (완료·「오늘은 끝」·「조용히」)

/// 「5분 뒤 다시」의 5분
let snoozeMinutes = 5

/// 자정을 넘어도 이어지도록 모두 날짜까지 적는다("2026-12-24 15:30"). 그제 것부터는 쓸 때 지운다
struct DayState: Codable, Equatable {
    var done: [String] = []      // 완료한 알람. 뒤가 최근
    var skipped: [String] = []   // 이미 지난 때로 새로 넣은 알람. 놓친 것으로 치지 않는다
    var off: [String] = []       // 「오늘은 끝」을 누른 날
    var quiet: Date?             // 이때까지 카드도 소리도 내지 않는다
    var later: [String: Date] = [:]   // 「5분 뒤 다시」를 누른 알람과 다시 뜰 때

    init(done: [String] = [], skipped: [String] = [], off: [String] = [], quiet: Date? = nil) { self.done = done; self.skipped = skipped; self.off = off; self.quiet = quiet }
    /// 다른 버전이 쓴 파일은 칸이 모자라거나 남을 수 있다. 아는 칸만 하나씩 읽는다(하나 때문에 모두 버리면 완료한 알람이 다시 울린다)
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys) -> T? { try? c.decodeIfPresent(T.self, forKey: k) }
        func marks(_ k: CodingKeys) -> [String] { (get(k) ?? []).filter { unstamp($0) != nil } }
        self.init(done: marks(.done), skipped: marks(.skipped), off: get(.off) ?? [], quiet: get(.quiet))
        later = get(.later) ?? [:]
    }

    /// 더 띄우지 않을 알람
    var over: Set<Int> { Set((done + skipped).compactMap(unstamp)) }
    /// 사용자가 끝낸 것. over에는 지난 시각에 새로 넣어 뜨지 않은 것도 들어 있다
    func isDone(_ minute: Int) -> Bool { done.contains(stamp(minute)) }
    func isOff(_ day: Date) -> Bool { off.contains(dayString(day)) }
    func quietEnd(_ now: Date) -> Date? { quiet.flatMap { $0 > now ? $0 : nil } }

    /// 다시 뜰 때(clock과 같은 초)
    var laterAt: [Int: Int] { Dictionary(later.compactMap { k, v in unstamp(k).map { ($0, clock(v)) } }) { a, _ in a } }

    /// 미뤄 둔 알람이 다시 뜰 때. 미루지 않았거나 이미 다시 떴으면 nil
    func again(_ minute: Int, _ now: Date) -> Date? { later[stamp(minute)].flatMap { $0 > now ? $0 : nil } }

    /// 미룬 알람이 모두 끝났는가. 다시 뜬 카드는 길어야 60분 남는다
    func rested(_ now: Date) -> Bool { laterAt.values.allSatisfy { clock(now) > $0 + 3600 } }

    mutating func finish(_ minute: Int) { later[stamp(minute)] = nil; if !isDone(minute) { done.append(stamp(minute)) } }
    mutating func snooze(_ minute: Int, _ now: Date) { later[stamp(minute)] = now + Double(snoozeMinutes) * 60 }
    /// 끄면 자정 전부터 떠 있던 어제 알람도 함께 끝낸다. 다시 켜면 「조용히」도 푼다
    mutating func setOff(_ on: Bool, _ now: Date) {
        off.removeAll { $0 == dayString(now) }
        if on { off += [dayString(addDays(-1, to: now)), dayString(now)] } else { quiet = nil }
    }
    /// 끝낸 시각에 새 할 일이 들어왔거나 투때에서 다시 열었으면, 앞으로 올 시각에 한해 완료 표시를 걷는다(그대로 두면 조용히 묻힌다). 바꿨으면 true
    mutating func revive(_ s: Settings, _ now: Date) -> Bool {
        let c = clock(now), n = done.count
        done.removeAll { x in unstamp(x).map { m in m * 60 > c && s.linked.contains { !$0.done && $0.minute == m } } ?? false }
        return done.count != n
    }
    /// 되돌릴 수 있는 완료: 목록에 있는 것 가운데 가장 나중에 끝낸 것
    func lastDone(in list: [Report]) -> Report? {
        done.reversed().lazy.compactMap(unstamp).compactMap { m in list.first { $0.minute == m } }.first
    }
}

// MARK: - 시각 계산

struct Report: Equatable {
    var minute: Int               // 날짜까지 포함한 분(dayStart + 그날의 분)
    var names: [String]
    var reminders: [Reminder]     // 큰 분부터. 같은 시각의 알람을 합치면 시점도 합친다
    var hhmm: String { formatHHMM(minute) }
    var label: String { names.joined(separator: " · ") }
}

enum Stage: Hashable {
    case none
    case card(Int, CardKind)    // 몇 분 전 줄의 카드
    case overdue, missed
    var isCenter: Bool { if case .card(_, .center) = self { return true }; return self == .overdue }
}

let weekdayKeys = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
func weekday(_ d: Date) -> String { weekdayKeys[gregorian.component(.weekday, from: d) - 1] }
let weekOrder = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

func formatHHMM(_ m: Int) -> String { String(format: "%02d:%02d", m / 60 % 24, m % 60) }

func parseHHMM(_ s: String) -> Int? {
    let p = s.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
    guard p.count == 2, p[1].count == 2, let h = Int(p[0]), let m = Int(p[1]),
          (0..<24).contains(h), (0..<60).contains(m) else { return nil }
    return h * 60 + m
}

/// 그날의 알람. 같은 시각은 카드 하나로 합친다. 쉬는 날에는 하루 알람만 남는다.
func reports(on day: Date, settings s: Settings, defaultName: String) -> [Report] {
    let date = dayString(day), start = dayStart(day)
    let key = weekday(day)
    var byMinute: [Int: [String]] = [:], lists: [Int: [Reminder]] = [:], seen = Set<String>()
    func add(_ time: String, _ name: String, _ rem: [Reminder]?) {
        guard let m = parseHHMM(time).map({ start + $0 }) else { return }
        let n = name.isEmpty ? defaultName : name
        if seen.insert("\(m) \(n)").inserted { byMinute[m, default: []].append(n) }
        lists[m, default: []] += rem ?? s.reminders
    }
    if !s.holidays.contains(date) {
        for r in s.recurring where r.rings(date, key) { add(r.time, r.name, r.reminders) }
    }
    for o in s.oneoff where o.date == date { add(o.time, o.name, o.reminders) }
    // 끝낸 할 일은 되돌릴 수 있게 남기되, 같은 시각에 남은 할 일이 있으면 그 카드에는 싣지 않는다
    for x in s.linked where x.date == date && !(x.done && s.linked.contains { !$0.done && $0.date == date && $0.time == x.time }) {
        add(x.time, x.name, linkedReminders(x.lead, common: s.reminders))
    }
    return byMinute.keys.sorted().map { Report(minute: $0, names: byMinute[$0]!, reminders: mergeReminders(lists[$0]!)) }
}

/// 지금 볼 알람: 오늘 것 전부와, 자정을 사이에 두고 한 시간 안에 있는 어제·내일 것(카드 시점과 「지남」이 길어야 60분이다. 미룬 것은 다시 뜨는 때부터 센다). 「오늘은 끝」을 누른 날의 것은 뺀다
func reports(around now: Date, state: DayState, settings: Settings, defaultName: String) -> [Report] {
    let c = clock(now), sec = secondsOfDay(now), later = state.laterAt
    return ((sec <= 3600 || !later.isEmpty ? -1 : 0)...(sec >= 82800 ? 1 : 0)).flatMap { d -> [Report] in
        let day = addDays(d, to: now)
        return state.isOff(day) ? [] : reports(on: day, settings: settings, defaultName: defaultName).filter { d == 0 || abs(max($0.minute * 60, later[$0.minute] ?? 0) - c) <= 3600 }
    }
}

/// 같은 때에 이미 있는 알람의 이름들. 카드는 하나로 합쳐 뜨므로 넣을 때 알려 준다
func clash(_ o: OneOff, in s: Settings) -> [String] {
    let day = parseDay(o.date).map(weekday) ?? ""
    return s.oneoff.filter { $0.id != o.id && $0.date == o.date && $0.time == o.time }.map(\.name)
        + (s.holidays.contains(o.date) ? [] : s.recurring.filter { $0.time == o.time && $0.rings(o.date, day) }.map(\.name))
}
func clash(_ r: Recurring, in s: Settings) -> [String] {
    s.recurring.filter { $0.id != r.id && $0.on && $0.time == r.time && !Set($0.days).isDisjoint(with: r.days) }.map(\.name)
}

/// 같은 시각에 합친 알람들의 시점을 하나로: 같은 분은 마지막 카드 > 큰 카드 > 작은 카드 순으로 하나만 남기고,
/// 마지막 카드는 가장 이른 것 하나(먼저 알리는 쪽이 안전)로 둔 뒤 규칙에 맞춘다
func mergeReminders(_ all: [Reminder]) -> [Reminder] {
    let rank: [CardKind: Int] = [.center: 0, .large: 1, .small: 2]
    var byLead: [Int: Reminder] = [:]
    for x in all where byLead[x.lead].map({ rank[x.kind]! < rank[$0.kind]! }) ?? true { byLead[x.lead] = x }
    return normalizedReminders(byLead.values.sorted { $0.lead > $1.lead })
}

/// 「15분 전부터」라고 따로 정한 할 일의 시점: 첫 카드는 그때, 그 뒤는 공통 시점대로. 정하지 않았으면 nil(공통 시점)
func linkedReminders(_ lead: Int?, common: [Reminder]) -> [Reminder]? {
    guard let lead else { return nil }
    let rest = common.filter { $0.lead < lead }
    let last = lead == 0 || common.contains { $0.kind == .center } && !rest.contains { $0.kind == .center }
    return [Reminder(lead: lead, kind: last ? .center : .small)] + rest
}

/// r: 알람 시각까지 남은 초 (지났으면 음수). 지금 들어와 있는 가장 가까운 줄의 카드.
/// 마지막 카드 줄이 없으면 「지남」 화면도 없이 바로 놓침이 된다.
func stage(remaining r: Int, reminders: [Reminder], overdue: Int) -> Stage {
    if r <= 0 { return reminders.contains { $0.kind == .center } && r > -overdue * 60 ? .overdue : .missed }
    guard let x = reminders.filter({ r <= $0.lead * 60 }).min(by: { $0.lead < $1.lead }) else { return .none }
    return .card(x.lead, x.kind)
}

struct Snapshot: Equatable {
    var active: Report?     // 지금 띄울 알람 (먼저 오는 것)
    var stage: Stage
    var next: Report?       // active 바로 뒤의 알람 (카드 아래 한 줄)
    var upcoming: Report?   // 아직 시각이 안 된 첫 알람 (메뉴 막대)
    var missed: [Report]
    var resting: Report?    // 「5분 뒤 다시」로 미뤄 둔 첫 알람
}

/// 끝내지 않은 지난 알람이 다음 알람을 가리지 않게, 접어 두었거나(folded) 다음 알람이 마지막 카드에 들어오면 자리를 내준다.
/// 「5분 뒤 다시」로 돌아온 알람은 사용자가 불러 달라고 한 것이라, 접지 않은 다른 알람이 그 뒤에 제 시각이 되었을 때만 내준다
func evaluate(now: Int, reports: [Report], done: Set<Int>, folded: Set<Int> = [], later: [Int: Int] = [:], _ s: Settings) -> Snapshot {
    let pending = reports.filter { !done.contains($0.minute) }
    // 미룬 알람의 「지남」은 다시 뜬 때부터 센다
    func st(_ r: Report) -> Stage { stage(remaining: r.minute * 60 - now, reminders: r.reminders, overdue: s.overdue + max(0, ((later[r.minute] ?? 0) - r.minute * 60 + 59) / 60)) }
    func rests(_ r: Report) -> Bool { (later[r.minute] ?? 0) > now }
    func last(_ r: Report) -> Bool { if case .card(let lead, _) = st(r) { return lead == r.reminders.map(\.lead).min() }; return true }
    let live = pending.filter { !rests($0) && ![.none, .missed].contains(st($0)) }
    func yields(_ a: Report, to b: Report) -> Bool {
        guard let back = later[a.minute], !folded.contains(a.minute) else { return b.minute > a.minute && (folded.contains(a.minute) || last(b)) }
        return st(b) == .overdue && !folded.contains(b.minute) && max(b.minute * 60, later[b.minute] ?? 0) > back
    }
    let active = live.first { a in st(a) != .overdue || !live.contains { yields(a, to: $0) } }
    let next = active.flatMap { a in pending.first { $0.minute > a.minute && ($0.minute <= a.minute + s.group || (st(a) == .overdue && live.contains($0))) } }
    return Snapshot(active: active,
                    stage: active.map(st) ?? .none,
                    next: next,
                    upcoming: pending.first { $0.minute * 60 > now },
                    missed: pending.filter { !rests($0) && (st($0) == .missed || (st($0) == .overdue && $0 != active)) },
                    resting: pending.first(where: rests))
}

/// 앞으로의 알람(노치에 마우스를 올렸을 때). 오늘 것이 모자라면 다음 날들에서 채운다
struct Upcoming: Equatable {
    var date: Date, days: Int   // days: 0 오늘, 1 내일 …
    var report: Report
}

func agenda(now: Date, state: DayState, settings s: Settings, defaultName: String, limit: Int) -> [Upcoming] {
    let over = state.over, c = clock(now)
    var out: [Upcoming] = []
    for d in 0...31 {
        let day = addDays(d, to: now)
        if state.isOff(day) { continue }
        for r in reports(on: day, settings: s, defaultName: defaultName) where r.minute * 60 > c && !over.contains(r.minute) {
            out.append(Upcoming(date: dateOf(r.minute), days: d, report: r))
            if out.count == limit { return out }
        }
    }
    return out
}

/// 고치는 중인 알람을 이대로 저장하면 처음 뜨는 것. card가 nil이면 카드 없이 메뉴 막대에만 남는다
struct First: Equatable {
    var alarm: Date, at: Date, card: CardKind?
    var now = false     // 이미 카드가 뜰 때에 들어와 있다
}

/// s에는 그 알람 하나만 담아 넘긴다. off: 「오늘은 끝」인 날(매주 알람은 그날을 건너뛴다). 앞으로 울릴 때가 없으면 nil
func firstCard(_ s: Settings, off: [String], now: Date) -> First? {
    let c = clock(now), days = s.oneoff.first.map { [parseDay($0.date)].compactMap { $0 } } ?? (0...31).map { addDays($0, to: now) }.filter { !off.contains(dayString($0)) }
    guard let r = days.lazy.flatMap({ reports(on: $0, settings: s, defaultName: "") }).first(where: { $0.minute * 60 > c }) else { return nil }
    if case .card(_, let k) = stage(remaining: r.minute * 60 - c, reminders: r.reminders, overdue: s.overdue) { return First(alarm: dateOf(r.minute), at: now, card: k, now: true) }
    return First(alarm: dateOf(r.minute), at: dateOf(r.minute - (r.reminders.first?.lead ?? 0)), card: r.reminders.first?.kind)
}

/// 노치에 마우스를 올리고 뗀 것을 0.1초마다 본다. 화면 사이를 지나가다 스친 것은 열지 않고, 알람 카드가 떠 있는 동안에도 열지 않는다
struct Hover {
    private var hits = 0, misses = 0, armed = true
    enum Step { case open, close, none }

    /// open: 지금 열려 있나, blocked: 다른 카드가 떠 있나, hit: 마우스가 그 자리에 있나, need: 열기까지 머무는 횟수
    mutating func step(open: Bool, blocked: Bool, hit: Bool, need: Int) -> Step {
        if open {
            misses = hit ? 0 : misses + 1
            return misses >= 3 ? .close : .none
        }
        misses = 0
        guard hit, !blocked else { hits = 0; armed = !hit; return .none }   // 카드를 닫은 자리에 마우스가 남아 있으면 한 번 벗어난 뒤부터
        guard armed else { return .none }
        hits += 1
        guard hits >= need else { return .none }
        hits = 0; armed = false
        return .open
    }
}

// MARK: - 날짜

#if WINUI
var gregorian = Calendar(identifier: .gregorian)   // 시간대는 syncZone이 넣는다. 윈도우의 Swift는 시간대를 몰라 autoupdatingCurrent가 늘 런던 시각이다
#else
let gregorian: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = .autoupdatingCurrent; return c }()   // 켜 둔 채 시간대가 바뀌면 그 시각을 따른다
#endif

/// 「2026-12-24」. 1초마다 여러 번 부른다. DateFormatter는 만드는 데만 1ms쯤 걸려 쓰지 않는다
func dayString(_ d: Date) -> String {
    let c = gregorian.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
}
func parseDay(_ s: String) -> Date? {
    let p = s.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3, let d = gregorian.date(from: DateComponents(year: p[0], month: p[1], day: p[2])), dayString(d) == s else { return nil }   // 없는 날짜(2월 30일)와 자릿수가 다른 것은 되돌려 적으면 달라진다
    return d
}

func secondsOfDay(_ d: Date) -> Int {
    let c = gregorian.dateComponents([.hour, .minute, .second], from: d)
    return c.hour! * 3600 + c.minute! * 60 + c.second!
}

func addDays(_ n: Int, to d: Date) -> Date { gregorian.date(byAdding: .day, value: n, to: d)! }

// 알람의 때는 「날짜까지 포함한 분」 하나로 센다. 자정을 넘어도 이어서 셈할 수 있다. 벽시계 기준이라 서머타임으로 하루가 23시간이어도 한 날은 1440분이다
// (Calendar의 ordinality(of: .day, in: .era)는 시간대를 무시해 한국에서는 09:00에 날이 바뀐다. 연·월·일로 직접 센다)
private let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return c }()
func dayStart(_ d: Date) -> Int { Int(utc.date(from: gregorian.dateComponents([.year, .month, .day], from: d))!.timeIntervalSinceReferenceDate) / 60 }
func clock(_ d: Date) -> Int { dayStart(d) * 60 + secondsOfDay(d) }
func dateOf(_ minute: Int) -> Date {
    gregorian.date(from: utc.dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSinceReferenceDate: Double(minute * 60))))!
}
/// 파일에 적는 모양 「2026-12-24 15:30」
func stamp(_ minute: Int) -> String { "\(dayString(dateOf(minute))) \(formatHHMM(minute))" }
func unstamp(_ s: String) -> Int? {
    let p = s.split(separator: " ").map(String.init)
    guard p.count == 2, let d = parseDay(p[0]), let m = parseHHMM(p[1]) else { return nil }
    return dayStart(d) + m
}

/// 「오늘」「내일」(네 언어), 2026-12-22, 12/22(지났으면 내년) → yyyy-MM-dd
func parseDateWord(_ w: String, today: Date) -> String? {
    switch w.lowercased() {
    case "오늘", "today", "今日", "今天": return dayString(today)
    case "내일", "tomorrow", "明日", "明天": return dayString(addDays(1, to: today))
    default: break
    }
    if parseDay(w) != nil { return w }
    // 12/25 · 12월25일 · 12月25日 (「일·日」은 빼도 됨)
    let m = w.replacingOccurrences(of: "월", with: "/").replacingOccurrences(of: "月", with: "/")
        .replacingOccurrences(of: "일", with: "").replacingOccurrences(of: "日", with: "").replacingOccurrences(of: "号", with: "").replacingOccurrences(of: "號", with: "")
    let p = m.split(separator: "/").compactMap { Int($0) }
    guard p.count == 2, m.filter({ $0 == "/" }).count == 1, !m.hasSuffix("/") else { return nil }
    let year = gregorian.component(.year, from: today)
    for y in year...(year + 1) {
        let s = String(format: "%04d-%02d-%02d", y, p[0], p[1])
        if parseDay(s) != nil, s >= dayString(today) { return s }
    }
    return nil
}

/// 「12월 25일」처럼 띄어 쓴 날짜를 한 낱말로 붙인다 (명령 인수는 공백으로 나뉘어 들어온다)
func joinDateWords(_ words: [String]) -> [String] {
    var out: [String] = []
    for w in words {
        if let last = out.last, last.range(of: #"^\d{1,2}(월|月)$"#, options: .regularExpression) != nil,
           w.range(of: #"^\d{1,2}(일|日|号|號)?$"#, options: .regularExpression) != nil {
            out[out.count - 1] = last + w
        } else { out.append(w) }
    }
    return out
}

/// ["내일", "11:30", "주간", "회의"] → 하루 알람. 날짜가 없으면 오늘.
func parseOneOff(_ words: [String], today: Date) -> OneOff? {
    var w = words.flatMap { $0.split(whereSeparator: \.isWhitespace).map(String.init) }
    w = joinDateWords(Array(w.prefix(2))) + w.dropFirst(2)   // 맨 앞의 날짜만. 이름 속의 날짜는 말한 그대로 둔다
    var date = dayString(today)
    if let f = w.first, let d = parseDateWord(f, today: today) { date = d; w.removeFirst() }
    guard let f = w.first, let m = parseHHMM(f) else { return nil }
    return OneOff(date: date, time: formatHHMM(m), name: w.dropFirst().joined(separator: " "))
}

func isPast(date: String, time: String, now: Date) -> Bool {
    let today = dayString(now)
    if date != today { return date < today }
    return (parseHHMM(time) ?? 0) * 60 <= secondsOfDay(now)
}

// MARK: - 명령 해석 (사람과 AI가 쓰는 dynyamic 명령)

private let dayWords: [String: [String]] = [
    "weekdays": Array(weekOrder.prefix(5)), "평일": Array(weekOrder.prefix(5)), "平日": Array(weekOrder.prefix(5)), "工作日": Array(weekOrder.prefix(5)),
    "everyday": weekOrder, "매일": weekOrder, "毎日": weekOrder, "每天": weekOrder,
    "weekend": ["sat", "sun"], "주말": ["sat", "sun"], "週末": ["sat", "sun"], "周末": ["sat", "sun"],
]
// 한 글자 요일: 한국어·일본어·중국어 (日은 일본어·중국어 모두 일요일)
private let dayChars: [Character: String] = [
    "월": "mon", "화": "tue", "수": "wed", "목": "thu", "금": "fri", "토": "sat", "일": "sun",
    "月": "mon", "火": "tue", "水": "wed", "木": "thu", "金": "fri", "土": "sat", "日": "sun",
    "一": "mon", "二": "tue", "三": "wed", "四": "thu", "五": "fri", "六": "sat", "天": "sun",
]

/// "mon,tue" "월,화" "월화수" "수요일" "水曜日" "周三" "평일" "매일" "weekend" … → 월요일부터 순서대로. 읽지 못하면 nil
func parseDays(_ s: String) -> [String]? {
    var out = Set<String>()
    for part in s.lowercased().split(separator: ",") {
        let w = part.trimmingCharacters(in: .whitespaces)
        if let d = dayWords[w] { out.formUnion(d); continue }
        if weekOrder.contains(w) { out.insert(w); continue }
        let c = w.replacingOccurrences(of: "^(周|週|星期)|(요일|曜日?)$", with: "", options: .regularExpression)
        guard !c.isEmpty, c.allSatisfy({ dayChars[$0] != nil }) else { return nil }
        for d in c { out.insert(dayChars[d]!) }
    }
    return out.isEmpty ? nil : weekOrder.filter(out.contains)
}

enum Pick: Equatable { case one(Int), none, many }

/// 매주 알람 지정: 「rec」 목록의 번호(1부터), 시각, 이름 차례로 본다. 시각과 이름은 하나뿐일 때만
func pickRecurring(_ sel: String, in list: [Recurring]) -> Pick {
    if let n = Int(sel), list.indices.contains(n - 1) { return .one(n - 1) }
    func words(_ n: String) -> [Substring] { n.split(whereSeparator: \.isWhitespace) }
    var hit = parseHHMM(sel).map { m in list.indices.filter { parseHHMM(list[$0].time) == m } } ?? []
    if hit.isEmpty { hit = list.indices.filter { !words(sel).isEmpty && words(list[$0].name) == words(sel) } }
    return hit.count == 1 ? .one(hit[0]) : hit.isEmpty ? .none : .many
}

func parseSwitch(_ v: String) -> Bool? {
    switch v.lowercased() {
    case "on", "true", "yes", "켬", "켜기", "オン", "开", "開": return true
    case "off", "false", "no", "끔", "끄기", "オフ", "关", "關": return false
    default: return nil
    }
}

var settingKeys: [String] { ["overdue", "group", "dim", "screens", "menutime", "sound", "repeat", "banner", "tooddae", "news"].filter { (linkable || $0 != "tooddae") && (selfUpdate || $0 != "news") } }

/// 명령 「set 항목 값」. 범위 밖 값은 맞추지 않고 거절한다(설정 창에서 고를 수 없는 값). 성공이면 nil, 실패면 문구 키와 변수
func applySetting(_ key: String, _ value: String, to s: inout Settings) -> (String, [String: String])? {
    func range(_ r: ClosedRange<Int>) -> (String, [String: String]) { ("cli_range", ["key": key, "min": "\(r.lowerBound)", "max": "\(r.upperBound)"]) }
    func choice(_ v: String) -> (String, [String: String]) { ("cli_set_value", ["key": key, "values": v]) }
    switch settingKeys.contains(key) ? key : "" {
    case "overdue", "group":
        let r = key == "overdue" ? 1...60 : 0...60
        guard let n = Int(value) else { return range(r) }
        guard r.contains(n) else { return range(r) }
        if key == "group" && n % 5 != 0 { return ("cli_step", ["key": key, "step": "5"]) }   // 설정 창도 5분 단위
        if key == "overdue" { s.overdue = n } else { s.group = n }
    case "news":
        guard let on = parseSwitch(value) else { return choice("on, off") }
        s.news = on
    case "dim", "menutime", "banner", "repeat", "tooddae":
        guard let on = parseSwitch(value) else { return choice("on, off") }
        s[keyPath: ["dim": \Settings.dim, "menutime": \.menuTime, "banner": \.banner, "repeat": \.again, "tooddae": \.tooddae][key]!] = on
    case "screens":
        guard value == "all" || value == "main" else { return choice("all, main") }
        s.screens = value
    case "sound":   // off · on(고른 것이 없으면 soundOn) · 소리 이름. 파일 경로는 부르는 쪽(setSound)이 먼저 mine으로 바꾼다
        if let on = parseSwitch(value) { s.sound = !on ? "off" : s.sound == "off" ? soundOn : s.sound; break }
        guard let n = soundChoices.first(where: { $0.lowercased() == value.lowercased() }) else { return choice(soundChoices.joined(separator: ", ")) }
        s.sound = n
    default:
        return ("cli_set_key", ["key": key, "keys": settingKeys.joined(separator: ", ")])
    }
    return nil
}

// MARK: - 문구·언어

/// 메뉴 막대용 남은 시간. 올림해서 「0분」이 나오지 않게 한다.
func remainText(_ sec: Int, _ s: [String: String]) -> String {
    let m = (sec + 59) / 60
    return m < 60 ? fmt(s["dur_min"] ?? "{m}", ["m": "\(m)"])
                  : fmt(s["dur_hm"] ?? "{h}:{m}", ["h": "\(m / 60)", "m": "\(m % 60)"])
}

func fmt(_ template: String, _ vars: [String: String]) -> String {
    vars.reduce(template) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
}

let languages = ["en", "ko", "ja", "zh", "zh-Hant"]

/// 설정이 auto(또는 없음·모르는 값)면 macOS 선호 언어 중 처음 지원하는 것을, 그것도 없으면 영어.
func resolveLang(_ setting: String?, preferred: [String]) -> String {
    if let l = setting, languages.contains(l) { return l }
    for p in preferred {
        if p.hasPrefix("zh"), !p.contains("Hans"), ["Hant", "TW", "HK", "MO"].contains(where: p.contains) { return "zh-Hant" }
        if let l = languages.first(where: { p == $0 || p.hasPrefix($0 + "-") }) { return l }
    }
    return "en"
}

// MARK: - 투때(TOODDAE)가 넘긴 할 일

/// 할 일 하나. id는 투때가 정한 것을 그대로 돌려준다
struct Linked: Equatable {
    var id: String, date: String, time: String, name: String
    var lead: Int?      // 따로 정한 첫 카드
    var done: Bool
    var minute: Int?    // 날짜까지 포함한 분
}

/// 우리가 남기는 답(tooddae-done.json). 투때는 이것을 읽어 할 일을 완료하거나 되돌린다
struct LinkedAnswers: Codable, Equatable {
    struct Answer: Codable, Equatable { var id: String, at: String, done: Bool }
    var v = 1
    var seen: String?   // 마지막으로 읽은 목록의 at. 투때는 이것을 보고 제 알림을 끈다
    var on = true
    var done: [Answer] = []
}

func isoTime(_ s: String) -> Date? {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = f.date(from: s) { return d }
    f.formatOptions = [.withInternetDateTime]
    return f.date(from: s)
}
func isoText(_ d: Date) -> String {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f.string(from: d)
}

/// 다른 앱이 쓴 파일이라 믿지 않는다. 못 읽을 줄은 그 줄만 버리고, 모르는 형식이면 모두 버린다
private func parseLinked(_ data: Data) -> (at: String, items: [Linked])? {
    guard let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], o["v"] as? Int == 1,
          let at = o["at"] as? String, isoTime(at) != nil, let list = o["items"] as? [Any] else { return nil }
    return (at, list.prefix(1000).compactMap { x -> Linked? in
        guard let x = x as? [String: Any], let id = x["id"] as? String, !id.isEmpty, id.count <= 1000,
              let date = x["date"] as? String, let day = parseDay(date), let time = x["time"] as? String, let m = parseHHMM(time) else { return nil }
        return Linked(id: id, date: date, time: formatHHMM(m), name: cleanName(x["name"] as? String ?? ""),
                      lead: (x["lead"] as? Int).map { min(max($0, 0), 60) }, done: x["done"] as? Bool ?? false, minute: dayStart(day) + m)
    })
}

/// 1초마다 불리므로 두 파일이 바뀌었을 때만 다시 읽는다
private var linkedCache: (key: [String], at: String?, items: [Linked]) = ([], nil, [])

// MARK: - 파일

struct Store {
    let root: URL
    var settingsURL: URL { root.appendingPathComponent("settings.json") }
    var stateURL: URL { root.appendingPathComponent("today.json") }

    /// 파일이 없으면 처음 값. 깨진 파일은 던진다 (기본값으로 덮어쓰지 않게)
    func loadSettings() throws -> Settings {
        var s = FileManager.default.fileExists(atPath: settingsURL.path) ? try JSONDecoder().decode(Settings.self, from: Data(contentsOf: settingsURL)) : Settings()
        if s.tooddae { s.linked = readLinked().items }
        return s
    }

    var linkedURL: URL { root.appendingPathComponent("tooddae.json") }            // 투때만 쓴다
    var linkedDoneURL: URL { root.appendingPathComponent("tooddae-done.json") }   // 우리만 쓴다

    var linkedAt: String? { readLinked().at }   // 지금 읽은 목록이 쓰인 때

    /// 투때의 목록에 우리의 답을 얹는다. 둘이 다르면 더 나중 것을 따른다. 투때에서 먼저 끝낸 것은 뺀다
    private func readLinked() -> (at: String?, items: [Linked]) {
        let key = [linkedURL, linkedDoneURL].map { u -> String in
            #if os(Windows)
            guard let a = try? FileManager.default.attributesOfItem(atPath: u.path) else { return u.path }
            return "\(u.path) \(a[.size] ?? 0) \((a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)"
            #else
            var st = stat()
            guard stat(u.path, &st) == 0 else { return u.path }
            return "\(u.path) \(st.st_ino) \(st.st_size) \(st.st_mtimespec.tv_sec).\(st.st_mtimespec.tv_nsec)"
            #endif
        }
        if linkedCache.key == key { return (linkedCache.at, linkedCache.items) }
        linkedCache = (key, nil, [])
        if let size = (try? FileManager.default.attributesOfItem(atPath: linkedURL.path))?[.size] as? Int, size <= 1 << 20,
           let list = (try? Data(contentsOf: linkedURL)).flatMap(parseLinked), let at = isoTime(list.at) {
            let mine = Dictionary(loadAnswers().done.map { ($0.id, $0) }) { $1 }
            linkedCache.at = list.at
            linkedCache.items = list.items.compactMap { x in
                var x = x
                if let a = mine[x.id], isoTime(a.at).map({ $0 > at }) ?? false { x.done = a.done }
                return x.done && mine[x.id]?.done != true ? nil : x
            }
        }
        return (linkedCache.at, linkedCache.items)
    }

    private func loadAnswers() -> LinkedAnswers {
        (try? JSONDecoder().decode(LinkedAnswers.self, from: Data(contentsOf: linkedDoneURL))) ?? LinkedAnswers()
    }

    /// 사용자가 카드나 명령으로 끝낸(되돌린) 알람에 할 일이 들어 있으면 투때에 알릴 답을 적는다. 저절로 끝난 것에는 부르지 않는다
    func decide(_ minute: Int, _ done: Bool, _ now: Date = Date()) throws {
        try locked {
            let ids = try loadSettings().linked.filter { $0.minute == minute && $0.done != done }.map(\.id)
            if ids.isEmpty { return }
            var a = loadAnswers()
            a.done = a.done.filter { !ids.contains($0.id) } + Set(ids).sorted().map { .init(id: $0, at: isoText(now), done: done) }
            try write(a, to: linkedDoneURL)
        }
    }

    /// 앱이 읽은 목록을 투때에 알린다. 투때가 그 뒤에 뒤집은 답과 2주가 지난 답은 지운다
    func ackLinked(_ now: Date = Date()) throws {
        guard FileManager.default.fileExists(atPath: linkedURL.path) else { return }
        try locked {
            let on = try loadSettings().tooddae, list = readLinked(), was = loadAnswers()
            var a = was
            a.on = on; a.seen = list.at
            let raw = (try? Data(contentsOf: linkedURL)).flatMap(parseLinked), at = list.at.flatMap(isoTime)
            let file = Dictionary((raw?.items ?? []).map { ($0.id, $0.done) }) { a, _ in a }
            a.done.removeAll { x in
                guard let t = isoTime(x.at), t > now - 14 * 86400 else { return true }
                return at.map { $0 > t } ?? false && file[x.id].map { $0 != x.done } ?? false
            }
            if a != was { try write(a, to: linkedDoneURL) }
        }
    }

    private func write<T: Encodable>(_ v: T, to file: URL) throws {
        let url = file.resolvingSymlinksInPath()   // 다른 곳에 두고 이어 둔 파일이면 그 원본에 쓴다
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        // 같은 폴더의 임시 파일에 쓰고 이름을 바꾼다(.atomic 은 시스템 임시 폴더를 거쳐, 쓰기 범위가 좁은 환경에서 실패한다)
        let tmp = url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).\(ProcessInfo.processInfo.processIdentifier).tmp")
        try e.encode(v).write(to: tmp)
        #if os(Windows)
        let ok = wide(tmp.path) { a in wide(url.path) { b in MoveFileExW(a, b, DWORD(MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) } }
        let err = winError()
        #else
        let ok = rename(tmp.path, url.path) == 0
        let err = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        #endif
        guard ok else {
            try? FileManager.default.removeItem(at: tmp)
            throw err
        }
    }

    func saveSettings(_ s: Settings) throws { try write(s, to: settingsURL) }

    /// 늘 파일의 지금 값에 덧대어 고친다 (설정 창과 명령이 서로의 변경을 지우지 않게)
    @discardableResult
    func updateSettings(_ change: (inout Settings) throws -> Void) throws -> Settings {
        try locked {
            var s = try loadSettings()
            let now = Date(), was = nearRows(s, now)
            try change(&s)     // 여기서 던지면 쓰지 않는다
            s.normalize()
            s.linked = s.tooddae ? readLinked().items : []
            try saveSettings(s)
            // 새로 생긴 알람: 완료로 표시한 때면 표시를 걷고(그대로 두면 조용히 묻힌다), 이미 지난 때면 놓친 것으로 치지 않는다
            var d = loadState()
            let before = d, over = d.over
            for m in Set(nearRows(s, now).subtracting(was).map(\.minute)).sorted() {
                let x = stamp(m)
                if m * 60 > clock(now) { d.done.removeAll { $0 == x }; d.skipped.removeAll { $0 == x } }
                else if !over.contains(m), !was.contains(where: { $0.minute == m }) { d.skipped.append(x) }
            }
            if d != before { try save(d, now) }
            return s
        }
    }

    private struct Row: Hashable { var minute: Int, id: String }
    /// 어제·오늘·내일의 알람(자정 앞뒤로 이어지는 것까지)
    private func nearRows(_ s: Settings, _ now: Date) -> Set<Row> {
        Set((-1...1).flatMap { d -> [Row] in
            let day = addDays(d, to: now), date = dayString(day), start = dayStart(day), key = weekday(day)
            let rec = s.holidays.contains(date) ? [] : s.recurring.filter { $0.rings(date, key) }.map { ($0.time, $0.id) }
            return (rec + s.oneoff.filter { $0.date == date }.map { ($0.time, $0.id) }).compactMap { x in parseHHMM(x.0).map { Row(minute: start + $0, id: x.1) } }
                + s.linked.filter { $0.date == date && !$0.done }.compactMap { x in x.minute.map { Row(minute: $0, id: x.id) } }
        })
    }

    /// 설정 창·명령이 동시에 고쳐도 한쪽 변경이 사라지지 않게, 읽기→고치기→쓰기를 프로세스 사이에서 한 줄로 세운다
    /// (.lock은 앱이 켜져 있는 동안 계속 쥐고 있어서 따로 둔다)
    /// 안에서 다시 부르지 않는다(같은 프로세스에서 겹치면 스스로 기다리며 멈춘다)
    private func locked<T>(_ f: () throws -> T) throws -> T {
        #if os(Windows)
        let h = wide(root.appendingPathComponent("settings.lock").path) { CreateFileW($0, DWORD(GENERIC_READ) | DWORD(GENERIC_WRITE), DWORD(FILE_SHARE_READ | FILE_SHARE_WRITE), nil, DWORD(OPEN_ALWAYS), DWORD(FILE_ATTRIBUTE_NORMAL), nil) }
        guard let h, h != INVALID_HANDLE_VALUE else { throw winError() }
        defer { CloseHandle(h) }   // 닫으면 잠금도 풀린다
        var o = OVERLAPPED()
        guard LockFileEx(h, DWORD(LOCKFILE_EXCLUSIVE_LOCK), 0, 1, 0, &o) else { throw winError() }
        #else
        let fd = open(root.appendingPathComponent("settings.lock").path, O_CREAT | O_RDWR, 0o644)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(fd) }   // 닫으면 잠금도 풀린다
        while flock(fd, LOCK_EX) != 0 {
            guard errno == EINTR else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        }
        #endif
        return try f()
    }

    /// 파일이 없거나 깨졌으면 빈 상태로 시작한다.
    func loadState() -> DayState {
        (try? JSONDecoder().decode(DayState.self, from: Data(contentsOf: stateURL))) ?? DayState()
    }

    func update(_ change: (inout DayState) -> Void) throws {
        try locked {
            var s = loadState()
            change(&s)
            try save(s, Date())
        }
    }

    private func save(_ state: DayState, _ now: Date) throws {
        var s = state
        let old = dayString(addDays(-1, to: now))
        s.done.removeAll { $0 < old }; s.skipped.removeAll { $0 < old }; s.off.removeAll { $0 < old }; s.later = s.later.filter { $0.key >= old }
        s.quiet = s.quietEnd(now)
        try write(s, to: stateURL)
    }
}
