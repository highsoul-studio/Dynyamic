import Foundation
#if os(Windows)
import WinSDK
func setenv(_ k: String, _ v: String, _: Int32) { _ = _putenv_s(k, v) }
func unsetenv(_ k: String) { _ = _putenv_s(k, "") }
#endif

var failures = 0, checks = 0
func check(_ ok: Bool, _ what: String, line: Int = #line) {
    checks += 1
    if !ok { failures += 1; print("FAIL line \(line): \(what)") }
}
func t(_ h: Int, _ m: Int, _ s: Int = 0) -> Int { h * 3600 + m * 60 + s }
func temp() -> Store {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("dynyamic-test-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return Store(root: dir)
}

let web = URL(fileURLWithPath: CommandLine.arguments[1])
func webText(_ f: String) -> String { try! String(contentsOf: web.appendingPathComponent(f), encoding: .utf8) }
let strings = try! JSONDecoder().decode([String: [String: String]].self, from: Data(webText("strings.json").utf8))
let ko = strings["ko"]!
let tue = parseDay("2026-12-15")!, sat = parseDay("2026-12-19")!
let d0 = dayStart(tue)
func times(_ d: Date, _ s: Settings) -> [String] { reports(on: d, settings: s, defaultName: "알람").map(\.hhmm) }

// 매주 알람과 하루 알람
var s = Settings()
let weekdays = Array(weekOrder.prefix(5))
s.recurring = [Recurring(time: "08:00", days: ["mon"]), Recurring(time: "09:00", days: Array(weekdays.dropFirst()))] + ["14:00", "17:00", "21:00", "23:00"].map { Recurring(time: $0, days: weekdays) }
s.oneoff = [OneOff(date: "2026-12-15", time: "15:30", name: "치과")]
check(times(parseDay("2026-12-14")!, s) == ["08:00", "14:00", "17:00", "21:00", "23:00"], "월요일")
check(times(tue, s) == ["09:00", "14:00", "15:30", "17:00", "21:00", "23:00"], "화요일 + 하루 알람")
check(times(sat, s).isEmpty && times(parseDay("2026-12-20")!, s).isEmpty, "주말")

check(["2026-02-30", "2026-2-3", "2026-12-24x", "20261224", "-2026-12-24", "2026-12", ""].allSatisfy { parseDay($0) == nil } && ["2028-02-29", "2026-01-01"].allSatisfy { dayString(parseDay($0)!) == $0 }, "날짜 읽기: 없는 날짜와 다른 모양은 받지 않는다")

// 깨진 settings.json은 던지고, 파일을 덮어쓰지 않는다
let broken = temp()
try! Data("{broken".utf8).write(to: broken.settingsURL)
check((try? broken.loadSettings()) == nil && (try? broken.updateSettings { $0.dim = false }) == nil, "깨진 설정")
check(try! String(contentsOf: broken.settingsURL, encoding: .utf8) == "{broken", "깨진 설정을 보존")
// 모르는 종류의 줄 하나는 버리고 나머지는 살린다
try! Data(#"{"reminders":[{"lead":30,"kind":"huge"},{"lead":10,"kind":"small"}],"recurring":[{"time":"09:00","days":["sat"],"reminders":[{"lead":3,"kind":"?"}]}]}"#.utf8).write(to: broken.settingsURL)
let lossy = try! broken.loadSettings()
check(lossy.reminders == [Reminder(lead: 10, kind: .small)] && lossy.recurring[0].reminders == nil, "깨진 줄만 버림")
// 저장 후 다시 읽기: 따로 정하지 않은 알람은 reminders 키가 없다
let rt = temp()
try! rt.updateSettings { $0.recurring = [Recurring(time: "09:00", days: ["sat"]), Recurring(time: "10:00", days: ["sat"], reminders: [Reminder(lead: 20, kind: .large)])] }
let rtText = try! String(contentsOf: rt.settingsURL, encoding: .utf8)
check(rtText.components(separatedBy: "\"reminders\"").count == 3 && (try! rt.loadSettings()).recurring[1].reminders == [Reminder(lead: 20, kind: .large)], "저장·읽기 왕복")
// 이름은 한 줄, 200자까지. 이모지는 그대로
try! rt.updateSettings { $0.oneoff = [OneOff(date: "2026-12-15", time: "09:00", name: " 치과\n09:00 가짜\u{1B}[2J\u{2028}👨‍👩‍👧 "), OneOff(date: "2026-12-15", time: "10:00", name: String(repeating: "가", count: 500))] }
check((try! rt.loadSettings()).oneoff.map(\.name) == ["치과 09:00 가짜 [2J 👨‍👩‍👧", String(repeating: "가", count: 200)], "이름의 줄바꿈·제어 문자·길이")
// 이어 둔(심볼릭 링크) 설정 파일은 원본에 쓰고 링크를 남긴다
let linked = temp(), origin = temp().root.appendingPathComponent("mine.json")
try! rt.saveSettings(Settings()); try! FileManager.default.copyItem(at: rt.settingsURL, to: origin)
#if !os(Windows)   // 윈도우의 링크는 관리자만 만든다
try! FileManager.default.createSymbolicLink(at: linked.settingsURL, withDestinationURL: origin)
try! linked.updateSettings { $0.overdue = 25 }
check((try? FileManager.default.destinationOfSymbolicLink(atPath: linked.settingsURL.path)) != nil && (try! String(contentsOf: origin, encoding: .utf8)).contains("\"overdue\" : 25"), "이어 둔 설정 파일")
#endif
// 따로 정한 시점과 같은 시각 합치기
var cs = Settings()
cs.recurring = [Recurring(time: "09:00", days: ["sat"], reminders: [Reminder(lead: 30, kind: .small)]), Recurring(time: "10:00", days: ["sat"])]
cs.oneoff = [OneOff(date: dayString(sat), time: "09:00", name: "회의", reminders: [Reminder(lead: 3, kind: .center)])]
let cr = reports(on: sat, settings: cs, defaultName: "알람")
check(cr[0].reminders == [Reminder(lead: 30, kind: .small), Reminder(lead: 3, kind: .center)] && cr[1].reminders == defaultReminders, "알람마다 따로·합치기")

// 단계 경계 (기본 3줄 = 이전 동작)
func st(_ r: Int, _ l: [Reminder] = defaultReminders, _ o: Int = 10) -> Stage { stage(remaining: r, reminders: l, overdue: o) }
check(st(601) == .none && st(600) == .card(10, .small), "10분 전 시작")
check(st(301) == .card(10, .small) && st(300) == .card(5, .large), "5분 전 시작")
check(st(121) == .card(5, .large) && st(120) == .card(2, .center), "2분 전 시작")
check(st(1) == .card(2, .center) && st(0) == .overdue, "시각이 됨")
check(st(-599) == .overdue && st(-600) == .missed, "10분 지나면 놓침")
// 줄을 더하고 빼기
let five = [Reminder(lead: 30, kind: .small), Reminder(lead: 15, kind: .small)] + defaultReminders
check(st(1801, five) == .none && st(1800, five) == .card(30, .small) && st(900, five) == .card(15, .small) && st(600, five) == .card(10, .small), "30·15분 전 작은 카드")
check(st(200, [Reminder(lead: 20, kind: .small), Reminder(lead: 2, kind: .center)]) == .card(20, .small) && st(-180, defaultReminders, 3) == .missed, "큰 카드 없음·지남 3분")
check(st(60, [Reminder(lead: 10, kind: .small)]) == .card(10, .small) && st(0, [Reminder(lead: 10, kind: .small)]) == .missed && st(100, []) == .none, "마지막 카드 없음·줄 없음")
check(st(1, [Reminder(lead: 5, kind: .large), Reminder(lead: 0, kind: .center)]) == .card(5, .large) && st(0, [Reminder(lead: 0, kind: .center)]) == .overdue, "정각에 마지막 카드")
// 규칙
check(checkReminders(defaultReminders) == nil && checkReminders(five) == nil && checkReminders([]) == nil, "맞는 목록")
check(checkReminders([Reminder(lead: 5, kind: .small), Reminder(lead: 5, kind: .large)])?.0 == "rem_dup", "같은 분")
check(checkReminders([Reminder(lead: 5, kind: .center), Reminder(lead: 2, kind: .center)])?.0 == "rem_center_one", "마지막 카드 둘")
check(checkReminders([Reminder(lead: 5, kind: .center), Reminder(lead: 2, kind: .small)])?.0 == "rem_center_last", "마지막 카드 뒤에 카드")
check(checkReminders([Reminder(lead: 61, kind: .small)])?.0 == "rem_range" && checkReminders([Reminder(lead: 0, kind: .small)])?.0 == "rem_range", "범위·작은 카드 0분")
check(normalizedReminders([Reminder(lead: 1, kind: .small), Reminder(lead: 5, kind: .center), Reminder(lead: 2, kind: .center), Reminder(lead: 10, kind: .small), Reminder(lead: 10, kind: .large), Reminder(lead: 70, kind: .small)])
      == [Reminder(lead: 10, kind: .small), Reminder(lead: 5, kind: .center)], "맞추기: 가장 이른 마지막 카드만, 그 뒤 카드·중복·범위 밖 버림")
check(mergeReminders(defaultReminders + [Reminder(lead: 30, kind: .small), Reminder(lead: 5, kind: .small), Reminder(lead: 3, kind: .center)])
      == [Reminder(lead: 30, kind: .small), Reminder(lead: 10, kind: .small), Reminder(lead: 5, kind: .large), Reminder(lead: 3, kind: .center)], "같은 시각 합치기")
for _ in 0..<300 {   // 아무렇게나 만든 목록도 맞춘 뒤에는 늘 규칙을 지킨다
    let any = (0..<Int.random(in: 0...6)).map { _ in Reminder(lead: Int.random(in: -2...62), kind: CardKind.allCases.randomElement()!) }
    if checkReminders(normalizedReminders(any)) != nil || checkReminders(mergeReminders(any)) != nil { check(false, "규칙 \(any)") }
}

// 상태
s.oneoff = []
let list = reports(on: tue, settings: s, defaultName: "알람")
var e = evaluate(now: d0 * 60 + t(13, 54), reports: list, done: [d0 + 540], s)
check(e.active?.hhmm == "14:00" && e.stage == .card(10, .small) && remainText(t(14, 0) - t(13, 54), ko) == "6분", "잠에서 깸")
e = evaluate(now: d0 * 60 + t(14, 5), reports: list, done: [d0 + 540], s)
check(e.active?.hhmm == "14:00" && e.stage == .overdue, "지남")
e = evaluate(now: d0 * 60 + t(14, 15), reports: list, done: [d0 + 540], s)
check(e.active == nil && e.missed.map(\.hhmm) == ["14:00"] && e.upcoming?.hhmm == "17:00", "놓침")
e = evaluate(now: d0 * 60 + t(13, 58), reports: list, done: [d0 + 540, d0 + 840], s)
check(e.active == nil && e.upcoming?.hhmm == "17:00" && e.missed.isEmpty, "미리 완료")

// 끝내지 않은 지난 알람(15:00)이 다음 알람(15:10)을 가리지 않는다
let two = [900, 910].map { Report(minute: $0, names: ["x"], reminders: defaultReminders) }
func ev(_ h: Int, _ m: Int, folded: Set<Int> = []) -> Snapshot { evaluate(now: t(h, m), reports: two, done: [], folded: folded, s) }
check(ev(15, 1).active?.minute == 900 && ev(15, 1).next?.minute == 910, "지난 알람 화면에 다음 알람 한 줄")
check(ev(15, 1, folded: [900]).active?.minute == 910 && ev(15, 1, folded: [900]).missed.map(\.minute) == [900], "접으면 다음 알람 카드")
check(ev(15, 8).active?.minute == 910 && ev(15, 8).stage == .card(2, .center) && ev(14, 59, folded: [900]).active?.minute == 900, "마지막 카드는 가려지지 않음")

// 「5분 뒤 다시」(later: 알람의 분 → 다시 뜰 초)
func again(_ h: Int, _ m: Int, _ back: Int) -> Snapshot { evaluate(now: t(h, m), reports: [two[0]], done: [], later: [900: back], s) }
check(again(15, 3, t(15, 6)).active == nil && again(15, 3, t(15, 6)).missed.isEmpty && again(15, 3, t(15, 6)).resting?.minute == 900, "미룬 동안은 뜨지도 놓치지도 않는다")
check(again(15, 6, t(15, 6)).stage == .overdue && again(15, 6, t(15, 6)).resting == nil, "5분 뒤 마지막 카드가 다시 뜬다")
check(again(15, 13, t(15, 14)).missed.isEmpty && again(15, 20, t(15, 14)).stage == .overdue && again(15, 24, t(15, 14)).missed.count == 1, "다시 뜬 때부터 「지남」을 센다")
check(evaluate(now: t(15, 8), reports: two, done: [], later: [900: t(15, 9)], s).active?.minute == 910, "미룬 동안 다음 알람은 제때 뜬다")
check(evaluate(now: t(15, 3), reports: [two[0]], done: [900], later: [900: t(15, 6)], s).resting == nil, "완료하면 다시 뜨지 않는다")
// 15:00을 미뤄 15:05에 다시 뜰 때 가까이에 다른 알람(b)이 있는 경우
func back(_ m: Int, _ b: Int, folded: Set<Int> = []) -> Int? { evaluate(now: t(15, m), reports: [two[0], Report(minute: b, names: ["x"], reminders: defaultReminders)], done: [], folded: folded, later: [900: t(15, 5)], s).active?.minute }
check(back(5, 903) == 900 && back(5, 903, folded: [903]) == 900, "미룬 알람은 사이에 온 알람을 끝내지 않았어도 제때 다시 뜬다")
check(back(5, 906) == 900 && back(6, 906) == 906 && back(6, 906, folded: [906]) == 900 && back(5, 906, folded: [900]) == 906, "미룬 알람은 다음 알람의 마지막 카드에도 가려지지 않고, 그 시각이 되면 자리를 내준다")
for _ in 0..<2000 {   // 어떻게 겹쳐도 띄울 것이 있으면 하나는 뜬다
    let ms = Set((0..<4).map { _ in 900 + Int.random(in: 0...9) }).sorted(), n = t(15, Int.random(in: 0...12))
    let l = Dictionary(uniqueKeysWithValues: ms.filter { _ in Bool.random() }.map { ($0, $0 * 60 + Int.random(in: 60...600)) }), f = Set(ms.filter { _ in Bool.random() })
    let e = evaluate(now: n, reports: ms.map { Report(minute: $0, names: ["x"], reminders: defaultReminders) }, done: [], folded: f, later: l, s)
    if e.active == nil, !e.missed.isEmpty, ms.contains(where: { max($0 * 60, l[$0] ?? 0) <= n && n < $0 * 60 + 600 }) { check(false, "모두 가려짐 \(ms) \(l) \(f) \(n)") }
}

// 꺼 둔 매주 알람·쉬는 날·하루 알람
var h = s
h.recurring[h.recurring.firstIndex { $0.time == "21:00" }!].on = false
check(!times(tue, h).contains("21:00") && times(tue, h).contains("23:00"), "꺼 둔 매주 알람")
h.holidays = ["2026-12-15"]
h.oneoff = [OneOff(date: "2026-12-15", time: "14:00", name: "배포"), OneOff(date: "2026-12-16", time: "09:00", name: "x")]
check(times(tue, h) == ["14:00"], "쉬는 날에는 하루 알람만")
h.holidays = []
// 매주 알람 하나만 건너뛰는 날
h.recurring.append(Recurring(time: "14:00", name: "다른 것", days: ["tue"], skip: ["2026-12-15", "2026-12-15", "2026-12-01"])); h.normalize()
let sk = h.recurring.count - 1, other = OneOff(date: "2026-12-15", time: "14:00")
check(h.recurring[sk].skip == ["2026-12-01", "2026-12-15"], "건너뛰는 날은 한 번씩, 차례로")
check(!reports(on: tue, settings: h, defaultName: "알람").flatMap(\.names).contains("다른 것") && reports(on: addDays(7, to: tue), settings: h, defaultName: "알람").flatMap(\.names).contains("다른 것"), "그날만 울리지 않는다")
check(!clash(other, in: h).contains("다른 것") && clash(OneOff(date: "2026-12-22", time: "14:00"), in: h).contains("다른 것"), "건너뛰는 날에는 겹친다고 하지 않는다")
check(try! JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(h)).recurring[sk].skip == h.recurring[sk].skip, "건너뛰는 날 저장하고 다시 읽기")
h.recurring[sk].skip = []; h.normalize(); check(h.recurring[sk].skip == nil, "비면 없앤다"); h.recurring.removeLast()
h.oneoff.append(OneOff(date: "2026-12-15", time: "14:05", name: "둘째"))
let merged = reports(on: tue, settings: h, defaultName: "알람")
check(merged.first { $0.hhmm == "14:00" }?.label == "알람 · 배포", "같은 시각 합침")
check(evaluate(now: d0 * 60 + t(13, 56), reports: merged, done: [d0 + 600], h).next?.hhmm == "14:05", "이어서")
h.group = 0
check(evaluate(now: d0 * 60 + t(13, 56), reports: merged, done: [d0 + 600], h).next == nil, "묶지 않음")

// 입력 해석
let p = { (w: String) in parseOneOff([w], today: tue) }
check(p("15:30 PR 리뷰 회의").map { [$0.date, $0.time, $0.name] } == ["2026-12-15", "15:30", "PR 리뷰 회의"], "오늘")
check(p("내일 9:05").map { [$0.date, $0.time, $0.name] } == ["2026-12-16", "09:05", ""], "내일")
check(p("12/22 16:00 QA")?.date == "2026-12-22" && p("1/5 10:00")?.date == "2027-01-05" && p("2026-12-31 10:00")?.date == "2026-12-31", "날짜")
check(p("24:00 x") == nil && p("15:3 x") == nil && p("내일 3시") == nil && p("2/30 10:00") == nil && p("") == nil, "잘못된 입력")
let noon = gregorian.date(bySettingHour: 12, minute: 0, second: 0, of: tue)!
check(isPast(date: "2026-12-15", time: "12:00", now: noon) && !isPast(date: "2026-12-15", time: "12:01", now: noon) && !isPast(date: "2026-12-16", time: "00:00", now: noon) && isPast(date: "2026-12-14", time: "23:00", now: noon), "지난 시각")

// 명령 해석
check(parseDays("mon,tue") == ["mon", "tue"] && parseDays("월화수") == ["mon", "tue", "wed"] && parseDays("금, 월") == ["mon", "fri"], "요일")
check(parseDays("평일") == Array(weekOrder.prefix(5)) && parseDays("매일") == weekOrder && parseDays("weekend,mon") == ["mon", "sat", "sun"], "요일 묶음")
check(parseDays("月火") == ["mon", "tue"] && parseDays("一日") == ["mon", "sun"] && parseDays("Weekdays")?.count == 5, "일본어·중국어·대문자")
check(["수요일", "水曜", "水曜日", "周三", "週三", "星期三"].allSatisfy { parseDays($0) == ["wed"] } && ["일요일", "日曜日", "周日", "星期天"].allSatisfy { parseDays($0) == ["sun"] } && parseDays("월요일,수요일") == ["mon", "wed"], "요일을 풀어 쓴 말")
check(parseDays("요일") == nil && parseDays("周") == nil && parseDays("월간") == nil && parseDays("") == nil && parseDays("mon,xx") == nil && parseDays(",") == nil, "요일 아님")
let rl = [Recurring(time: "10:00", days: ["mon"]), Recurring(time: "14:00", days: ["mon"]), Recurring(time: "14:00", days: ["tue"])]
check(pickRecurring("1", in: rl) == .one(0) && pickRecurring("10:00", in: rl) == .one(0) && pickRecurring("9:00", in: rl) == .none, "번호·시각")
check(pickRecurring("14:00", in: rl) == .many && pickRecurring("0", in: rl) == .none && pickRecurring("4", in: rl) == .none && pickRecurring("1", in: []) == .none, "여러 개·범위 밖")
let nl = [Recurring(time: "09:00", name: "주간 회의", days: ["fri"]), Recurring(time: "10:00", name: "약", days: ["mon"]), Recurring(time: "11:00", name: "약", days: ["tue"]), Recurring(time: "12:00", name: "", days: ["tue"]), Recurring(time: "13:00", name: "7", days: ["tue"])]
check(pickRecurring("주간  회의", in: nl) == .one(0) && pickRecurring("약", in: nl) == .many && pickRecurring("회의", in: nl) == .none && pickRecurring("", in: nl) == .none && pickRecurring("7", in: nl) == .one(4) && pickRecurring("2", in: nl) == .one(1), "이름으로 고르기")
var ss = Settings()
check(applySetting("small", "8", to: &ss)?.0 == "cli_set_key" && ss == Settings(), "단계는 set 이 아니라 remind")
check(applySetting("overdue", "0", to: &ss)?.0 == "cli_range" && applySetting("group", "0", to: &ss) == nil && ss.group == 0 && applySetting("group", "7", to: &ss)?.0 == "cli_step", "지남·이어서")
check(applySetting("dim", "끔", to: &ss) == nil && !ss.dim && applySetting("menutime", "maybe", to: &ss)?.0 == "cli_set_value", "켬·끔")
check(applySetting("screens", "main", to: &ss) == nil && ss.screens == "main" && applySetting("screens", "left", to: &ss) != nil && applySetting("volume", "on", to: &ss)?.0 == "cli_set_key", "화면·모르는 항목")
check(ss.sound == "off" && applySetting("sound", "on", to: &ss) == nil && ss.sound == soundOn && applySetting("sound", sounds[0].lowercased(), to: &ss) == nil && applySetting("sound", "on", to: &ss) == nil && ss.sound == sounds[0], "소리: 처음에는 꺼짐, 켜면 고른 소리")
check(!ss.again && ss.news == nil && applySetting("repeat", "on", to: &ss) == nil && ss.again && ss.news == nil && applySetting("news", "on", to: &ss) == nil && ss.news == true && applySetting("news", "off", to: &ss) == nil && ss.news == false && applySetting("repeat", "3", to: &ss)?.0 == "cli_set_value", "소리 되풀이·새 버전 소식")
check(applySetting("sound", "boom", to: &ss)?.0 == "cli_set_value" && applySetting("sound", "off", to: &ss) == nil && ss.sound == "off", "소리: 모르는 이름·끄기")
check(applySetting("sound", "MINE", to: &ss) == nil && ss.sound == "mine" && applySetting("sound", "mac", to: &ss) == nil && ss.sound == "mac" && !ss.banner && applySetting("banner", "on", to: &ss) == nil && ss.banner, "내 소리·맥 경고음·macOS 알림(처음에는 꺼짐)")

// 저장
let st = temp()
let now = Date(), today = dayString(now)
func mark(_ h: String, _ day: Int = 0) -> String { dayString(addDays(day, to: now)) + " " + h }
try! st.update { $0.done = [mark("10:00", -2), mark("23:58", -1), mark("10:00")]; $0.quiet = now - 60 }
check(st.loadState() == DayState(done: [mark("23:58", -1), mark("10:00")]), "완료는 어제 것까지 남고, 끝난 「조용히」는 지운다")
try! st.update { $0.done = [] }
try! Data(#"{"date":"2026-12-23","done":["10:00"],"off":true}"#.utf8).write(to: st.stateURL)
check(st.loadState() == DayState(), "읽을 수 없는 상태 파일은 빈 상태로")
// 다른 버전이 쓴 상태 파일: 모르는 칸은 넘기고, 없는 칸은 비우고, 아는 것은 지킨다. 업데이트 뒤에 완료한 알람이 다시 울리면 안 된다
try! Data(#"{"done":["\#(mark("10:00"))"],"off":["\#(today)"],"mood":3}"#.utf8).write(to: st.stateURL)
check(st.loadState() == DayState(done: [mark("10:00")], off: [today]), "칸이 모자라거나 남는 상태 파일")
let nowMinute = clock(now) / 60
try! st.update { $0 = DayState(); $0.snooze(nowMinute, now); $0.later[mark("10:00", -2)] = now }
check(st.loadState().later.count == 1 && st.loadState().laterAt == [nowMinute: clock(now + 300)] && st.loadState().again(nowMinute, now) != nil && st.loadState().again(nowMinute, now + 301) == nil, "미룬 알람은 5분 뒤로 적히고, 오래된 것은 지운다")
try! st.update { $0.finish(nowMinute) }
check(st.loadState().later.isEmpty, "완료하면 미룬 것도 지운다")
try! st.update { $0 = DayState() }
try! st.updateSettings { $0.holidays = ["2026-12-25"] }
try! st.updateSettings { $0.dim = false }
check(try! st.loadSettings().holidays == ["2026-12-25"] && !st.loadSettings().dim, "앞의 변경을 지우지 않음")
// 이미 지난 시각의 매주 알람을 새로 넣으면 놓친 것이 아니다. 완료로 표시한 앞으로의 시각에 다시 켜면 새 알람이다
try! st.updateSettings { $0.holidays = []; $0.recurring = [Recurring(time: "00:00", days: weekOrder)] }
check(st.loadState() == DayState(skipped: [mark("00:00", -1), mark("00:00")]), "지난 시각에 새로 넣음")
try! st.updateSettings { $0.recurring.append(Recurring(time: "23:59", days: weekOrder, on: false)) }
try! st.update { $0.done.append(mark("23:59")) }
try! st.updateSettings { $0.dim = true }
check(st.loadState().done == [mark("23:59")], "다른 설정은 완료 표시를 건드리지 않음")
try! st.updateSettings { $0.recurring[1].on = true }
check(st.loadState().done == [] && st.loadState().over.contains(unstamp(mark("00:00"))!), "다시 켠 알람은 새 알람")

// 자정: 알람의 때는 날짜까지 포함한 분이라 하루를 넘어 이어진다. 2026-12-31 은 목요일
let eve = parseDay("2026-12-31")!, e0 = dayStart(eve)
check(dayStart(addDays(1, to: eve)) == e0 + 1440 && stamp(e0 + 1445) == "2027-01-01 00:05" && unstamp("2027-01-01 00:05") == e0 + 1445 && unstamp("10:00") == nil, "때를 적고 읽기")
func eveAt(_ h: Int, _ m: Int, _ d: Int = 0) -> Date { gregorian.date(bySettingHour: h, minute: m, second: 0, of: addDays(d, to: eve))! }
var ms = Settings()
ms.oneoff = [OneOff(date: "2026-12-31", time: "23:58", name: "가"), OneOff(date: "2027-01-01", time: "00:05", name: "나"), OneOff(date: "2027-01-01", time: "09:00", name: "다")]
func mid(_ now: Date, _ st: DayState = DayState()) -> Snapshot { evaluate(now: clock(now), reports: reports(around: now, state: st, settings: ms, defaultName: ""), done: st.over, ms) }
check(mid(eveAt(23, 56)).active?.label == "가" && mid(eveAt(23, 56)).next?.label == "나", "자정 전: 다음 날 00:05가 「이어서」로 보인다")
check(mid(eveAt(23, 56), DayState(done: ["2026-12-31 23:58"])).stage == .card(10, .small), "자정 전: 다음 날 00:05의 10분 전 카드")
check(mid(eveAt(0, 2, 1)).active?.label == "가" && mid(eveAt(0, 2, 1)).stage == .overdue, "자정 뒤: 어제 23:58의 「지남」이 이어진다")
check(mid(eveAt(0, 2, 1), DayState(done: ["2026-12-31 23:58"])).stage == .card(5, .large), "자정 뒤: 어제 것을 끝냈으면 00:05의 카드")
check(mid(eveAt(0, 30, 1)).missed.map(\.label) == ["가", "나"] && mid(eveAt(1, 30, 1)).missed.map(\.label) == ["나"], "놓친 것도 한 시간은 이어진다")
var ds = DayState()
ds.setOff(true, eveAt(0, 2, 1))
check(mid(eveAt(0, 2, 1), ds).active == nil && ds.isOff(eve) && !ds.isOff(addDays(2, to: eve)), "자정 뒤의 「오늘은 끝」은 이어지던 어제 것도 끝낸다")
var de = DayState()
de.setOff(true, eveAt(23, 0))
check(mid(eveAt(23, 56), de).active?.label == "나", "「오늘은 끝」은 내일 알람을 끄지 않는다")
// 어제 23:10을 미뤄 00:20에 다시 뜬다. 처음 시각에서 한 시간이 넘어도 이어지고, 다시 뜬 때부터 한 시간이 지나면 빠진다
var dl = DayState(), ns = ms
ns.oneoff = [OneOff(date: "2026-12-31", time: "23:10", name: "라")]
dl.later["2026-12-31 23:10"] = eveAt(0, 20, 1)
func held(_ h: Int, _ m: Int) -> Int { reports(around: eveAt(h, m, 1), state: dl, settings: ns, defaultName: "").count }
check(held(0, 21) == 1 && held(1, 19) == 1 && held(1, 21) == 0, "자정을 넘겨 미룬 알람도 다시 뜬다")
check(!dl.rested(eveAt(1, 0, 1)) && dl.rested(eveAt(1, 21, 1)) && DayState().rested(eve), "미뤄 둔 어제 알람이 끝날 때까지 지난 날짜의 것을 치우지 않는다")

// 되돌리기와 「조용히」
var ud = DayState(skipped: ["2026-12-31 08:00"])
ud.finish(e0 + 1438); ud.finish(e0 + 1445); ud.finish(e0 + 1445)
check(ud.done.count == 2 && ud.lastDone(in: reports(around: eveAt(23, 56), state: ud, settings: ms, defaultName: ""))?.label == "나" && ud.lastDone(in: []) == nil, "가장 나중에 끝낸 것을 되돌린다")
ud.quiet = eveAt(23, 0)
check(ud.quietEnd(eveAt(22, 59)) == eveAt(23, 0) && ud.quietEnd(eveAt(23, 0)) == nil, "조용히: 정한 때가 되면 끝난다")
ud.setOff(false, eveAt(22, 0))
check(ud.quiet == nil && ud.off.isEmpty, "다시 켜기는 「조용히」도 푼다")

// 같은 때에 이미 있는 알람
var cl = Settings()
cl.recurring = [Recurring(time: "09:00", name: "회의", days: ["thu"]), Recurring(time: "09:00", name: "꺼짐", days: ["fri"], on: false)]
cl.oneoff = [OneOff(date: "2026-12-31", time: "09:00", name: "치과")]
check(clash(OneOff(date: "2026-12-31", time: "09:00"), in: cl) == ["치과", "회의"] && clash(cl.oneoff[0], in: cl) == ["회의"] && clash(OneOff(date: "2027-01-01", time: "09:00"), in: cl).isEmpty, "겹치는 하루 알람")
check(clash(Recurring(time: "09:00", days: ["wed", "thu"]), in: cl) == ["회의"] && clash(Recurring(time: "09:00", days: ["wed"]), in: cl).isEmpty && clash(cl.recurring[0], in: cl).isEmpty, "겹치는 매주 알람")

// 앞으로의 알람(노치에 마우스를 올렸을 때). 2026-12-22 는 화요일
let ag = parseDay("2026-12-22")!
func at(_ h: Int, _ m: Int) -> Date { gregorian.date(bySettingHour: h, minute: m, second: 0, of: ag)! }
var ags = Settings()
ags.recurring = [Recurring(time: "09:00", days: ["tue", "wed", "thu", "fri"]), Recurring(time: "08:00", days: ["mon"]), Recurring(time: "17:00", days: Array(weekOrder.prefix(5)))]
func ahead(_ now: Date, _ st: DayState = DayState(), _ n: Int = 3) -> [String] {
    agenda(now: now, state: st, settings: ags, defaultName: "알람", limit: n).map { "\($0.days) \($0.report.hhmm)" }
}
check(ahead(at(8, 0)) == ["0 09:00", "0 17:00", "1 09:00"] && ahead(at(9, 0)) == ["0 17:00", "1 09:00", "1 17:00"], "앞으로: 오늘 다음 내일, 정각이면 지난 것")
check(ahead(at(8, 0), DayState(done: ["2026-12-22 09:00"])) == ["0 17:00", "1 09:00", "1 17:00"], "앞으로: 끝낸 것은 뺀다")
check(ahead(at(8, 0), DayState(off: ["2026-12-22"])).first == "1 09:00", "앞으로: 오늘은 끝이면 내일부터")
ags.holidays = ["2026-12-23", "2026-12-24", "2026-12-25"]
check(ahead(at(18, 0), DayState(), 1) == ["6 08:00"] && agenda(now: at(18, 0), state: DayState(), settings: ags, defaultName: "", limit: 1)[0].date == gregorian.date(bySettingHour: 8, minute: 0, second: 0, of: parseDay("2026-12-28")!)!, "앞으로: 쉬는 날과 주말을 건너뛴다")
check(agenda(now: at(9, 0), state: DayState(), settings: Settings(), defaultName: "", limit: 3).isEmpty, "앞으로: 없음")

// 고치는 화면의 「저장하면」: 그 알람에서 가장 먼저 뜰 것
func first(_ now: Date, _ r: Recurring? = nil, _ o: OneOff? = nil, off: [String] = [], holidays: [String] = []) -> First? {
    var s = Settings(); s.recurring = r.map { [$0] } ?? []; s.oneoff = o.map { [$0] } ?? []; s.holidays = holidays
    return firstCard(s, off: off, now: now)
}
let nine = Recurring(time: "09:00", days: ["tue", "wed"])
check(first(at(8, 0), nine) == First(alarm: at(9, 0), at: at(8, 50), card: .small) && first(at(8, 56), nine) == First(alarm: at(9, 0), at: at(8, 56), card: .large, now: true), "저장하면: 첫 카드의 때, 이미 뜰 때면 지금")
check(first(at(8, 0), nine, off: ["2026-12-22"])?.alarm == addDays(1, to: at(9, 0)) && first(at(9, 0), nine, holidays: ["2026-12-23"])?.alarm == addDays(7, to: at(9, 0)), "저장하면: 오늘은 끝과 쉬는 날을 건너뛴다")
check(first(at(9, 0), nil, OneOff(date: "2026-12-22", time: "09:00")) == nil && first(at(9, 0), nil, OneOff(date: "2026-12-24", time: "09:00", reminders: [])) == First(alarm: addDays(2, to: at(9, 0)), at: addDays(2, to: at(9, 0)), card: nil), "저장하면: 지난 때는 없고, 카드 없는 알람은 메뉴 막대에만")

// 노치에 마우스를 올리기
var hv = Hover()
func hs(_ open: Bool, _ blocked: Bool, _ hit: Bool, _ need: Int = 2) -> Hover.Step { hv.step(open: open, blocked: blocked, hit: hit, need: need) }
check(hs(false, false, true) == .none && hs(false, false, false) == .none && hs(false, false, true) == .none && hs(false, false, true) == .open, "스치면 안 열리고 머물면 열린다")
check(hs(true, false, false) == .none && hs(true, false, true) == .none && hs(true, false, false) == .none && hs(true, false, false) == .none && hs(true, false, false) == .close, "잠깐 벗어난 것은 닫지 않는다")
check(hs(false, false, true) == .none && hs(false, false, true) == .none && hs(false, false, true) == .none, "닫힌 뒤에는 한 번 벗어나야 다시 열린다")
_ = hs(false, false, false)
check(hs(false, true, true) == .none && hs(false, true, true) == .none && hs(false, false, true) == .none && hs(false, false, true) == .none, "카드가 떠 있는 동안과 그 직후에는 열지 않는다")
_ = hs(false, false, false)
check(hs(false, false, true) == .none && hs(false, false, true) == .open, "벗어났다 오면 열린다")

// 캐릭터와 배경: 앱이 아는 이름과 그림 파일의 이름, 다섯 언어의 이름이 모두 같다
func keys(_ file: String, _ start: String, _ end: String, _ key: String) -> [String] {
    guard let part = webText(file).components(separatedBy: start).dropFirst().first?.components(separatedBy: end)[0] else { return [] }
    let re = try! NSRegularExpression(pattern: key, options: .anchorsMatchLines)
    return re.matches(in: part, range: NSRange(part.startIndex..., in: part)).map { String(part[Range($0.range(at: 1), in: part)!]) }
}
let cast = keys("cast.js", "const CAST = {", "\n};", #"^  ([a-z]+): \{"#), bgs = keys("bg.js", "const BG = {", "};", #"([a-z]+): (?:null|\[)"#)
check(cast == characters, "cast.js 캐릭터 \(cast)")
check(bgs == backgrounds, "bg.js 배경 \(bgs)")
let quoted = { (v: [String]) in "[" + v.map { "'\($0)'" }.joined(separator: ", ") + "]" }
check(webText("cast.js").contains("const ITEMS = " + quoted(commonItems)), "cast.js 공통 소품")
check(Set(ownItems.keys) == Set(characters) && ownItems.values.allSatisfy { Set($0).count >= 5 } && characters.allSatisfy { webText("cast.js").contains("\($0): { own: " + quoted(ownItems[$0]!)) }, "cast.js 전용 소품")
let named = characters.flatMap { c in ["c_" + c, "k_" + c] + (0..<coatCount).map { "coat_\(c)_\($0)" } + items(c).map { "i_" + $0 } } + backgrounds.map { "b_" + $0 } + ["c_random"]
check(named.allSatisfy { ko[$0] != nil }, "이름 없는 것: \(named.filter { ko[$0] == nil })")
var lk = Look()
func set(_ k: String, _ v: String) -> String? { applyLook(k, v, to: &lk)?.0 }
check(set("who", "bear") == nil && set("coat", "3") == nil && set("item", "bee") == nil && set("bg", "snow") == nil && lk["bear"] == Outfit(coat: 2, item: "bee", bg: "snow"), "캐릭터 바꾸기")
check(set("who", "cat") == nil && lk["cat"] == Outfit() && set("coat", "2") == nil && set("item", "santa") == nil && lk["bear"] == Outfit(coat: 2, item: "bee", bg: "snow"), "차림은 캐릭터마다 따로")
check(set("who", "fox") == "cli_set_value" && set("coat", "0") == "cli_range" && set("coat", "4") != nil && set("item", "bee") == "cli_look_own" && set("item", "hat") == "cli_set_value" && lk.who == "cat" && lk["cat"] == Outfit(coat: 1, item: "santa"), "없는 캐릭터·색과 남의 전용 소품은 거절")
check(lk.card(600) as NSDictionary == ["who": "cat", "coat": 1, "item": "santa", "bg": "auto"], "고른 캐릭터는 그대로")
check(set("who", "random") == nil && set("coat", "1") == "cli_look_random", "매번 다르게일 때는 차림을 고를 수 없다")
let drawn = (0..<200).map { lk.card($0) }
check(Set(drawn.map { $0["who"] as! String }) == Set(characters) && drawn.allSatisfy { ($0 as NSDictionary) == lk.json($0["who"] as! String) as NSDictionary } && lk.card(60) as NSDictionary == drawn[60] as NSDictionary, "매번 다르게: 모두 자기 차림으로 나오고 한 알람 안에서는 같다")
check(try! JSONDecoder().decode(Look.self, from: JSONEncoder().encode(lk)) == lk, "차림 저장하고 다시 읽기")
try! Data(#"{"look":{"who":"fox","each":{"dog":{"coat":9,"item":"bell","bg":"night"},"fox":{"coat":1},"duck":{"coat":"x","item":"tube"}}},"dim":false}"#.utf8).write(to: broken.settingsURL)
let ls = try! broken.loadSettings()
check(ls.look.who == "cat" && ls.look.each == ["dog": Outfit(coat: 2, item: "none", bg: "night"), "duck": Outfit(item: "tube")] && !ls.dim, "모르는 값만 처음 값으로, 나머지는 그대로")

// 언어
for l in languages { check(Set(strings[l]?.keys ?? [:].keys) == Set(strings["en"]!.keys), "\(l) 문구 키") }
for l in languages { check(strings[l]!["wd"]!.split(separator: " ").count == 7, "\(l) 요일 7개") }
check(remainText(t(15, 0) - t(13, 58), strings["ja"]!) == "1時間2分" && remainText(90, strings["en"]!) == "2 min", "언어별 남은 시간")
check(resolveLang("ja", preferred: ["ko-KR"]) == "ja" && resolveLang("auto", preferred: ["ko-KR", "en-US"]) == "ko", "설정 우선, auto는 macOS")
check(resolveLang("auto", preferred: ["zh-Hans-CN"]) == "zh" && resolveLang("auto", preferred: ["fr-FR"]) == "en" && resolveLang("xx", preferred: ["fr-FR", "ja-JP"]) == "ja", "중국어·영어 기본·모르는 값")
check(["zh-Hant-TW", "zh-TW", "zh-HK", "zh-Hant"].allSatisfy { resolveLang("auto", preferred: [$0]) == "zh-Hant" } && resolveLang("auto", preferred: ["zh-Hans-HK"]) == "zh" && resolveLang("zh-Hant", preferred: []) == "zh-Hant", "번체 중국어")

// 한·일·중 날짜 표기
let dec = parseDay("2026-12-17")!
check(parseDateWord("12월25일", today: dec) == "2026-12-25" && parseDateWord("12月25日", today: dec) == "2026-12-25" && parseDateWord("1월1일", today: dec) == "2027-01-01" && parseDateWord("12/25", today: dec) == "2026-12-25", "날짜 표기")
check(parseDateWord("12월", today: dec) == nil && parseDateWord("25일", today: dec) == nil && parseDateWord("12/", today: dec) == nil, "날짜 아님")
check(joinDateWords(["holiday", "add", "12월", "25일", "1월", "1일"]) == ["holiday", "add", "12월25일", "1월1일"] && joinDateWords(["add", "10:00", "12월", "회의"]) == ["add", "10:00", "12월", "회의"], "띄어 쓴 날짜")
check(parseOneOff(["12월", "25일", "11:30", "배포"], today: dec)?.date == "2026-12-25", "띄어 쓴 날짜로 하루 알람")
check(parseOneOff(["11:30", "12월 25일", "파티"], today: dec)?.name == "12월 25일 파티", "이름 속의 날짜는 그대로")

// 투때(TOODDAE)가 넘긴 할 일. 파일은 투때가 쓰고 우리는 읽기만 한다. 답은 우리만 쓰는 다른 파일에 남긴다
let hub = temp()
func hand(_ items: String, at: String = "2026-12-15T01:00:00.000Z", v: Int = 1, to st: Store = hub) {
    try! Data(#"{"v":\#(v),"at":"\#(at)","items":[\#(items)]}"#.utf8).write(to: st.linkedURL)
}
func linkedNames(_ st: Store = hub) -> [String] { try! st.loadSettings().linked.map(\.name) }
let dentist = #"{"id":"a","date":"2026-12-15","time":"15:00","name":"치과"}"#
check(linkedNames().isEmpty, "파일이 없으면 없다")
hand(dentist)
var given = try! hub.loadSettings()
check(times(tue, given) == ["15:00"] && times(sat, given).isEmpty, "넘겨받은 할 일이 그날의 알람이 된다")
check(reports(on: tue, settings: given, defaultName: "알람")[0].reminders == defaultReminders, "따로 정한 때가 없으면 공통 시점")
try! hub.saveSettings(given)
check(!(try! String(contentsOf: hub.settingsURL, encoding: .utf8)).contains("치과"), "넘겨받은 것은 설정 파일에 적지 않는다")
try! hub.updateSettings { $0.oneoff.append(OneOff(date: "2026-12-15", time: "15:00", name: "회의")) }
given = try! hub.loadSettings()
check(reports(on: tue, settings: given, defaultName: "알람").map(\.label) == ["회의 · 치과"], "같은 시각은 카드 하나")
given.holidays = ["2026-12-15"]
check(times(tue, given) == ["15:00"], "쉬는 날은 매주 알람에만 듣는다")
hand(#"{"id":"b","date":"2026-12-15","time":"16:00","name":"치과"}"#)
check(times(tue, try! hub.loadSettings()) == ["15:00", "16:00"], "시각을 고치면 곧바로 따라간다")
try! hub.updateSettings { $0.tooddae = false }
check(linkedNames().isEmpty && times(tue, try! hub.loadSettings()) == ["15:00"], "연결을 끄면 넘겨받은 것만 빠진다")
try! hub.updateSettings { $0.tooddae = true; $0.oneoff = [] }
check(linkedNames() == ["치과"], "다시 켜면 돌아온다")

// 못 읽을 줄은 그 줄만, 못 읽을 파일은 파일만 버린다. 우리 알람은 그대로 남는다
hand(#"{"id":"x","date":"2026-02-30","time":"15:00","name":"없는 날"},{"id":"y","date":"2026-12-15","time":"25:00","name":"없는 시각"},{"date":"2026-12-15","time":"10:00","name":"id 없음"},7,{"id":"z","date":"2026-12-15","time":"11:00","name":"두\n줄","lead":"많이"},"# + dentist)
check(linkedNames() == ["두 줄", "치과"], "못 읽을 줄만 버린다")
hand(dentist, v: 2)
check(linkedNames().isEmpty, "모르는 형식은 읽지 않는다")
try! Data("{broken".utf8).write(to: hub.linkedURL)
check(linkedNames().isEmpty, "깨진 파일은 없는 것과 같다")
try! Data((#"{"v":1,"at":"2026-12-15T01:00:00.000Z","items":[\#(dentist)],"x":""# + String(repeating: "x", count: 1 << 20) + #""}"#).utf8).write(to: hub.linkedURL)
check(linkedNames().isEmpty, "너무 큰 파일은 읽지 않는다")
hand((0..<1500).map { #"{"id":"\#($0)","date":"2026-12-15","time":"15:00","name":"\#($0)"}"# }.joined(separator: ","))
check(linkedNames().count == 1000, "천 개까지만 받는다")

// 「15분 전부터」: 첫 카드는 그때, 그 뒤는 공통 시점대로
func leads(_ lead: Int?, _ common: [Reminder]) -> [String]? { linkedReminders(lead, common: common)?.map { "\($0.lead)\($0.kind.rawValue)" } }
let usual = [Reminder(lead: 30, kind: .small), Reminder(lead: 10, kind: .large), Reminder(lead: 3, kind: .center)]
check(leads(nil, usual) == nil, "따로 정하지 않으면 공통")
check(leads(15, usual) == ["15small", "10large", "3center"], "정한 때부터")
check(leads(2, usual) == ["2center"], "마지막 카드보다 늦으면 그것이 마지막 카드")
check(leads(0, usual) == ["0center"] && leads(0, [Reminder(lead: 30, kind: .small)]) == ["0center"], "제시각")
check(leads(15, [Reminder(lead: 30, kind: .small)]) == ["15small"], "마지막 카드를 쓰지 않으면 작은 카드만")
hand(#"{"id":"a","date":"2026-12-15","time":"15:00","name":"치과","lead":90}"#)
check(reports(on: tue, settings: try! hub.loadSettings(), defaultName: "알람")[0].reminders.first?.lead == 60, "카드는 60분 전까지")

// 완료와 되돌리기. 더 나중에 정한 쪽을 따른다
let three = d0 + 900, call = #"{"id":"c","date":"2026-12-15","time":"15:00","name":"전화"}"#
func record() -> [String: Any] { (try? JSONSerialization.jsonObject(with: Data(contentsOf: hub.linkedDoneURL))) as? [String: Any] ?? [:] }
func answers() -> [String] { (record()["done"] as? [[String: Any]] ?? []).map { "\($0["id"]!) \($0["done"]!)" }.sorted() }
hand(dentist)
try! hub.decide(d0 + 600, true, tue)
check(!FileManager.default.fileExists(atPath: hub.linkedDoneURL.path), "넘겨받지 않은 알람은 적지 않는다")
hand(dentist + "," + call)
try! hub.decide(three, true, tue + 15 * 3600)
check(answers() == ["a 1", "c 1"], "같은 시각의 할 일을 모두 적는다")
check(try! hub.loadSettings().linked.allSatisfy(\.done) && times(tue, try! hub.loadSettings()) == ["15:00"], "여기서 끝낸 것은 목록에 남아 되돌릴 수 있다")
hand(#"{"id":"a","date":"2026-12-15","time":"15:00","name":"치과","done":true},"# + call, at: "2026-12-16T01:00:00.000Z")
check(try! hub.loadSettings().linked.map(\.done) == [true, false], "그 뒤에 투때에서 다시 연 것은 살아난다")
check(reports(on: tue, settings: try! hub.loadSettings(), defaultName: "알람").map(\.label) == ["전화"], "끝낸 할 일의 이름은 새 카드에 싣지 않는다")
try! hub.ackLinked(tue + 86400)
check(answers() == ["a 1"] && record()["seen"] as? String == "2026-12-16T01:00:00.000Z" && record()["on"] as? Bool == true, "읽은 목록을 알리고 뒤집힌 답은 지운다")
try! hub.decide(three, false, tue + 2 * 86400)
check(answers() == ["a 0"] && (try! hub.loadSettings().linked.allSatisfy { !$0.done }), "되돌리기")
hand(#"{"id":"n","date":"2026-12-15","time":"15:00","name":"새로","done":true}"#)
check(linkedNames().isEmpty, "투때에서 먼저 끝낸 것은 울리지 않는다")
try! hub.ackLinked(tue + 20 * 86400)
check(answers().isEmpty, "오래된 답은 지운다")
let bare = temp()
try! bare.ackLinked(tue)
check(!FileManager.default.fileExists(atPath: bare.linkedDoneURL.path), "투때가 없으면 아무것도 쓰지 않는다")

// 끝낸 시각에 새 할 일이 들어오면 다시 울린다. 이미 지난 시각은 건드리지 않는다
hand(dentist + #",{"id":"p","date":"2026-12-15","time":"10:00","name":"지난 것"}"#)
var again = DayState(done: [stamp(three), stamp(d0 + 600)])
check(again.revive(try! hub.loadSettings(), tue + 14 * 3600) && again.done == [stamp(d0 + 600)], "앞으로 올 시각만 다시 연다")
check(!again.revive(try! hub.loadSettings(), tue + 14 * 3600), "바꿀 것이 없으면 그대로")

// 연결을 켤 때 이미 지난 할 일은 놓친 것으로 치지 않는다
let late = temp(), nowDay = dayString(Date())
try! late.saveSettings({ var s = Settings(); s.tooddae = false; return s }())
hand(#"{"id":"q","date":"\#(nowDay)","time":"00:00","name":"지난 것"}"#, to: late)
try! late.updateSettings { $0.tooddae = true }
check(late.loadState().skipped == [stamp(dayStart(Date()))], "켤 때 지난 것은 넘긴다")

// 켜 둔 채 시간대가 바뀌면 그곳 시각을 따른다
let zone = ProcessInfo.processInfo.environment["TZ"]
func hour(in tz: String) -> Int { setenv("TZ", tz, 1); NSTimeZone.resetSystemTimeZone(); return gregorian.component(.hour, from: Date(timeIntervalSince1970: 0)) }
check(hour(in: "Asia/Seoul") == 9 && hour(in: "UTC") == 0, "시간대가 바뀌면 따라간다")
if let zone { setenv("TZ", zone, 1) } else { unsetenv("TZ") }
NSTimeZone.resetSystemTimeZone()

print(failures == 0 ? "core tests: \(checks) passed" : "core tests: \(failures) of \(checks) failed")
exit(failures == 0 ? 0 : 1)