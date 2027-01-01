import AppKit
import WebKit
// 설정 창 시험. 진짜 SettingsModel을 빈 임시 홈에서 투명한 창으로 열어 단추를 누르고, settings.json에 적힌 값을 본다.
// 이어서 칸마다 다섯 언어·밝고 어두운 화면·가장 작은 창으로 찍으며 넘치는 글, 12pt보다 작은 글, 흐린 글(4.5:1 미만)을 적는다.
// 사용: Tests/settings.sh   결과: build/shots/set-*.png. 인자 하나(behave, 언어, 언어-small)로 그 묶음만
struct CLIError: LocalizedError { let message: String; var errorDescription: String? { message } }
let showNames = ["small": "ten", "large": "five", "center": "two", "late": "over", "ok": "ok"]
var rang = 0, playing = false; func ring() { rang += 1; playing = settings.sound == "mine" }; func hush() { playing = false }
setvbuf(stdout, nil, _IONBF, 0)
var failures = 0, checks = 0
func check(_ ok: Bool, _ what: String, line: Int = #line) { checks += 1; if !ok { failures += 1; print("FAIL line \(line): \(what)") } }

infix operator &&&: LogicalConjunctionPrecedence
func &&& (a: Bool, b: Bool) -> Bool { a && b }     // &&의 오른쪽에는 await를 쓸 수 없다

let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
let model = SettingsModel(), out = CommandLine.arguments[1], part = CommandLine.arguments[2]
var shown = ""
model.onPreview = { shown = $0 }
var byes = 0; model.onUninstall = { byes += 1 }     // 진짜로 지우지 않는다
model.onChange = { model.sync() }
model.ringing = { playing }; var blocked = false; model.bannerBlocked = { blocked }
var updated = 0; model.onUpdate = { updated += 1; throw CLIError(message: t("upd_bad")) }
model.peek = {
    let now = Date(), st = store.loadState(), rows = agenda(now: now, state: st, settings: settings, defaultName: t("report"), limit: 4)
    var p: [String: Any] = ["off": st.isOff(now), "look": settings.look.card(0), "done": 0, "total": rows.count, "rows": rows.map { ["day": $0.days == 0 ? "" : $0.days == 1 ? t("tomorrow") : dayString($0.date), "time": $0.report.hhmm, "label": $0.report.label, "target": $0.date.timeIntervalSince1970 * 1000] }]
    if let q = st.quietEnd(now) { p["quiet"] = t("quiet_title", ["time": formatHHMM(secondsOfDay(q) / 60)]) }
    return p
}

@MainActor func js(_ s: String) async -> Any? { do { return try await model.web!.callAsyncJavaScript(s, contentWorld: .page) } catch { failures += 1; print("JS \(s.prefix(90)): \(error)"); return nil } }
@MainActor func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
/// data-a가 이것인 단추를 누른다. 누르고 있기를 받는 단추([data-r])는 손가락처럼 pointerdown으로
@MainActor func tap(_ a: String, _ pause: Double = 0.12) async {
    let ok = await js("const b=document.querySelector('[data-a=\"\(a)\"]'); if(!b||b.disabled)return false; if(b.dataset.r!=null){b.dispatchEvent(new PointerEvent('pointerdown',{bubbles:true}));dispatchEvent(new PointerEvent('pointerup'))}else b.click(); return true") as? Bool
    check(ok == true, "누를 수 없다: \(a)")
    await wait(pause)
}
@MainActor func put(_ c: String, _ v: String, _ event: String = "input") async { _ = await js("const e=document.querySelector('[data-c=\"\(c)\"]'); e.focus(); e.value='\(v)'; e.dispatchEvent(new Event('\(event)',{bubbles:true}))"); await wait(0.1) }
/// 단추를 눌러 뜬 목록이나 달력에서 고른다. 달력은 그 날이 있는 달까지 넘긴다
@MainActor func pick(_ k: String, _ v: String, _ pause: Double = 0.12) async {
    await tap("pop:" + k)
    for _ in 0..<24 where await js("return !document.querySelector('.pl [data-a=\"take:\(v)\"]')") as? Bool == true { await tap("month:1", 0.02) }
    await tap("take:" + v, pause)
}
@MainActor func key(_ k: String) async { _ = await js("(document.activeElement||document.body).dispatchEvent(new KeyboardEvent('keydown',{key:'\(k)',bubbles:true,cancelable:true}))") }
@MainActor func text(_ q: String) async -> String { await js("return document.querySelector('\(q)')?.innerText || ''") as? String ?? "" }
/// 파인더에서 파일을 끌어온 것처럼. 진짜 마우스는 건드리지 않는다
final class Drag: NSObject, NSDraggingInfo {
    let draggingPasteboard = NSPasteboard.withUniqueName()
    init(_ f: URL) { draggingPasteboard.writeObjects([f as NSURL]) }
    let draggingDestinationWindow: NSWindow? = nil, draggingSourceOperationMask = NSDragOperation.copy, draggingLocation = NSPoint.zero, draggedImageLocation = NSPoint.zero, draggedImage: NSImage? = nil, draggingSource: Any? = nil, draggingSequenceNumber = 1
    var draggingFormation = NSDraggingFormation.none, animatesToDestination = false, numberOfValidItemsForDrop = 1, springLoadingHighlight = NSSpringLoadingHighlight.none
    func slideDraggedImage(to p: NSPoint) {}
    func resetSpringLoading() {}
    func enumerateDraggingItems(options: NSDraggingItemEnumerationOptions, for v: NSView?, classes: [AnyClass], searchOptions: [NSPasteboard.ReadingOptionKey: Any], using b: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void) {}
}
func file() -> Settings { try! store.loadSettings() }

@MainActor func open(_ size: NSSize = NSSize(width: 820, height: 640)) async {
    model.build()
    let w = model.window!, v = model.web!
    w.alphaValue = 0; w.ignoresMouseEvents = true; w.setContentSize(size)
    let sel = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:"); typealias F = @convention(c) (AnyObject, Selector, Bool) -> Void
    unsafeBitCast(v.method(for: sel), to: F.self)(v, sel, false)
    v.configuration.userContentController.addUserScript(WKUserScript(source: "window.__e=[];addEventListener('error',e=>__e.push(e.message));addEventListener('unhandledrejection',e=>__e.push('rej '+e.reason));addEventListener('securitypolicyviolation',e=>__e.push('csp '+e.violatedDirective))", injectionTime: .atDocumentStart, forMainFrameOnly: true))
    model.open()
    for _ in 0..<100 { await wait(0.05); if await js("return !!(typeof P!=='undefined'&&P)") as? Bool == true { return } }
    check(false, "화면이 열리지 않는다: \(await js("return location.href+document.title+typeof P+__e.join()") ?? "")")
}

@MainActor func behave() async {
    let today = dayString(Date()), tomorrow = dayString(addDays(1, to: Date()))
    await open()
    check(await text(".cl .t") == t("peek_none"), "처음에는 예정된 알람이 없다")
    // 새 알람: 매주, 시각과 이름을 쓰고 저장
    await tap("new")
    check(await text(".cl .h") == t("ed_save") &&& (await text(".cl .t")).hasSuffix("09:50"), "저장하면: 첫 카드의 때 \(await text(".cl .tx"))")
    await put("t:h", "8"); await put("t:m", "05"); await put("name", "아침 <b>회의</b> \"1\"")
    check(await js("return U.edit.a.time") as? String == "08:05", "시각 쓰기")
    await tap("day:mon"); await tap("save", 0.3)
    check(file().recurring.map { [$0.time, $0.name, $0.days.joined(separator: ",")] } == [["08:05", "아침 <b>회의</b> \"1\"", "tue,wed,thu,fri"]], "새 매주 알람 \(file().recurring)")
    check(await text(".tw") == t("added") &&& (await text(".rw i")).contains("<b>회의</b>"), "넣었다는 띠와 목록")
    let id = file().recurring[0].id
    // 고치는 동안 명령이 다른 칸을 바꿔도 지킨다
    await tap("open:" + id)
    try! store.updateSettings { $0.recurring[0].days = ["mon"] }; reloadSettings(); model.sync(); await wait(0.1)
    await put("name", "주간"); await tap("time:1"); await tap("save", 0.3)
    check(file().recurring[0].name == "주간" && file().recurring[0].time == "09:05" && file().recurring[0].days == ["mon"] && file().recurring[0].id == id, "바뀐 칸만 적는다 \(file().recurring)")
    // 매주에서 하루로. 카드 시점을 따로 두고, 한 단계씩 바꾼다
    await tap("open:" + id); await tap("mode:d"); await tap("date:" + tomorrow); await tap("own:1"); await tap("lead:0:1"); await tap("rm:2"); await tap("add")
    check(await js("return U.edit.a.reminders.map(x=>x.lead+x.kind).join()") as? String == "16small,11small,5large", "따로 둔 시점")
    await tap("save", 0.3)
    check(file().recurring.isEmpty && file().oneoff.count == 1 && file().oneoff[0].id == id && file().oneoff[0].date == tomorrow && file().oneoff[0].reminders?.map(\.lead) == [16, 11, 5], "매주에서 하루로 \(file().oneoff)")
    // 지우고 되돌리기
    await tap("open:" + id); await tap("del", 0.3)
    check(file().oneoff.isEmpty &&& (await text(".tw")).contains("09:05 주간"), "지우기")
    await tap("undo", 0.3)
    check(file().oneoff.map(\.id) == [id] && file().oneoff[0].reminders?.count == 3, "되돌리기")
    // 지난 시각은 「내일로 넣기」
    model.open("alarm", add: true); await wait(0.3)
    check(await js("return U.edit.a.time.endsWith(':00') && !!U.edit.a.date") as? Bool == true, "메뉴의 알람 추가는 하루, 다음 정시")
    if secondsOfDay(Date()) > 120 {
        await tap("date:" + today); await put("t:h", "0"); await put("t:m", "0"); await wait(0.1)
        check(await text(".cl .t") == t("ed_never") &&& (await text(".ft .pri")) == t("past_yes"), "지난 시각은 저장 대신 내일로")
        await tap("late", 0.4)
        check(file().oneoff.contains { $0.date == tomorrow && $0.time == "00:00" }, "내일로 넣기")
    }
    // 요일이 하나도 없으면 저장할 수 없다. 취소하면 아무것도 적지 않는다
    let before = file()
    await tap("new"); for d in weekOrder.prefix(5) { await tap("day:" + d, 0.03) }
    check(await js("return document.querySelector('[data-a=save]').disabled") as? Bool == true, "요일 없이는 저장 못 함")
    await tap("cancel"); check(file() == before, "취소")
    // 쓰는 중에 앱이 새 값을 넘겨도 글 칸은 그대로다
    await tap("new"); _ = await js("window.__n=document.querySelector('.nm'); __n.focus(); __n.value='한글'; __n.dispatchEvent(new Event('input',{bubbles:true}))")
    try! store.updateSettings { $0.group = 20 }; reloadSettings(); model.sync(); await wait(0.15)
    check(await js("return __n.isConnected && document.activeElement===__n && P.s.group===20") as? Bool == true, "쓰는 중에 새 값이 와도 글 칸을 다시 그리지 않는다")
    _ = await js("dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'}))"); check(await js("return U.edit===null") as? Bool == true, "Esc로 취소")
    // 한 줄을 넘는 이름은 누르면 끝이 보인다
    await tap("new"); await put("name", String(repeating: "아주 긴 이름 ", count: 20)); _ = await js("const n=document.querySelector('.nm'); n.blur(); n.scrollLeft=0; n.setSelectionRange(0,0); n.focus()"); await wait(0.1)
    check(await js("const n=document.querySelector('.nm'); return n.selectionStart===n.value.length && n.scrollLeft>=n.scrollWidth-n.clientWidth-2") as? Bool == true, "긴 이름은 끝에서 이어 쓴다"); await tap("cancel")
    // 켜고 끄기, 쉬는 날
    try! store.updateSettings { $0.recurring = [Recurring(time: "21:00", name: "약", days: weekOrder)] }; reloadSettings(); model.sync(); await wait(0.1)
    let w = file().recurring[0].id
    await tap("on:" + w); check(!file().recurring[0].on, "끄기"); await tap("on:" + w); check(file().recurring[0].on, "켜기")
    let far = dayString(addDays(70, to: Date()))
    await tap("hol"); await tap("hadd"); await pick("hdate", far); await tap("hadd"); check(file().holidays == [today, far], "쉬는 날 넣기 \(file().holidays)")
    await tap("hrm:" + today); check(file().holidays == [far], "쉬는 날 빼기"); await tap("hol")
    // 매주 알람 하나만 건너뛰기: 다음에 울릴 날이 골라져 있고, 울리지 않는 요일은 넣을 수 없다
    let wd = weekday(addDays(1, to: Date())); try! store.updateSettings { $0.recurring[0].days = [wd] }; reloadSettings(); model.sync(); await wait(0.1)
    await tap("open:" + w); check(await js("return OPT.sdate.v") as? String == tomorrow, "건너뛸 날은 다음에 울릴 날부터")
    await tap("pop:sdate"); _ = await js("document.querySelector('.day:not([data-a$=\"\(tomorrow)\"])').click()"); check(await js("return !!pop && [...document.querySelectorAll('.day')].every(b=>(b.ariaDisabled==='false')===(b.dataset.a.slice(5)>P.today&&U.edit.a.days.includes(W[(new Date(b.dataset.a.slice(5)+'T12:00').getDay()+6)%7])))") as? Bool == true, "울리지 않는 날은 달력에서 고를 수 없다"); await key("Escape")
    await pick("sdate", tomorrow); await tap("sadd"); await tap("sadd"); await tap("save", 0.3)
    let week = dayString(addDays(8, to: Date())); check(file().recurring[0].skip == [tomorrow, week], "건너뛸 날 넣기 \(file().recurring[0].skip ?? [])")
    check((await text("[data-a=\\\"open:\(w)\\\"] small")).contains(t("tomorrow")), "목록에 건너뛸 날이 보인다")
    await tap("open:" + w); await tap("srm:" + tomorrow); await tap("srm:" + week); await tap("save", 0.3); check(file().recurring[0].skip == nil && file().recurring[0].days == [wd], "건너뛸 날 빼기")
    try! store.updateSettings { $0.recurring[0].days = weekOrder }; reloadSettings(); model.sync(); await wait(0.1)
    // 섬: 조용히, 오늘은 끝, 캐릭터
    await tap("quiet"); check(store.loadState().quietEnd(Date()) != nil, "1시간 조용히"); await tap("quiet"); check(store.loadState().quiet == nil, "조용히 풀기")
    await tap("off"); check(store.loadState().isOff(Date()), "오늘은 끝"); await tap("off"); check(!store.loadState().isOff(Date()), "다시 켜기"); await tap("pet")
    // 카드
    await tap("pane:cards"); await tap("lead:0:-1"); await pick("kind:1", "small"); await tap("rm:2")
    check(file().reminders == [Reminder(lead: 9, kind: .small), Reminder(lead: 5, kind: .small)], "카드 시점 \(file().reminders)")
    check(await js("return !document.querySelector('[data-a=\"num:overdue:1\"]')") as? Bool == true, "마지막 카드가 없으면 그 설정도 없다")
    await tap("add"); await pick("kind:2", "center"); check(await js("return document.querySelectorAll('.hang canvas').length") as? Int == 3, "카드 그림 세 장")
    check(checkReminders(file().reminders) == nil && file().reminders.count == 3, "더한 시점 \(file().reminders)")
    // 더 늘리면 줄어들지 않고 옆으로 넘친다. 더 있는 쪽에 그림자, 새 카드가 보이는 곳으로
    let wide = await js("return document.querySelector('.hang').offsetWidth/SIZE[KIND[P.s.reminders[0].kind]][0]") as? Double ?? 0
    await tap("add"); await tap("add", 0.7)
    let tl = "const l=document.querySelector('.tl'),w=l.parentNode.classList,c=l.children[0].getBoundingClientRect(),m=document.querySelector('.mn').getBoundingClientRect();"
    check(file().reminders.count == 5 &&& (await js(tl + "return l.scrollWidth>l.clientWidth+50 && c.left>=m.left && c.right<=m.right && !w.contains('l') && w.contains('r')")) as? Bool == true, "넘치면 오른쪽 그림자, 새 카드가 보인다")
    check(await js("return document.querySelector('.hang').offsetWidth/SIZE[KIND[P.s.reminders[0].kind]][0]") as? Double == wide, "카드 그림이 줄어들지 않는다")
    _ = await js("document.querySelector('.tl').dispatchEvent(new WheelEvent('wheel',{deltaY:9999,bubbles:true}))"); await wait(0.1)
    check(await js(tl + "return w.contains('l') && !w.contains('r')") as? Bool == true, "끝까지 넘기면 왼쪽 그림자만")
    let kept = await js("return document.querySelector('.tl').scrollLeft") as? Double ?? 0
    await tap("lead:0:1"); check(kept > 50 &&& (await js("return document.querySelector('.tl').scrollLeft")) as? Double == kept, "값을 바꿔도 넘긴 자리 그대로")
    await tap("rm:0"); await tap("rm:0")
    await tap("num:group:1"); await tap("flip:dim"); await tap("flip:repeat"); await tap("screens:main"); await pick("sound", "Glass"); await tap("ring")
    let c = file(); check(c.group == 25 && !c.dim && c.again && c.screens == "main" && c.sound == "Glass" && rang == 2, "카드 설정 \(c.group) \(c.dim) \(c.screens) \(c.sound) \(rang)")
    // 내 소리: 창에 놓으면 베껴 두고 바로 고르고 들려준다. 나는 동안에는 멈추기. 못 트는 파일이면 전의 소리가 남는다
    let tmp = store.settingsURL.deletingLastPathComponent().appendingPathComponent("t"), song = tmp.appendingPathComponent("아침 노래 & 1.aiff"), junk = tmp.appendingPathComponent("깨짐.mp3")
    try! FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true); try! FileManager.default.copyItem(atPath: "/System/Library/Sounds/Glass.aiff", toPath: song.path); try! Data("x".utf8).write(to: junk)
    let web = model.web!, d = Drag(song)
    check(web.registeredDraggedTypes.contains(.fileURL), "창이 파일을 받는다")
    check(web.draggingEntered(d) == .copy && web.draggingUpdated(d) == .copy && web.prepareForDragOperation(d), "끌어온 파일"); await wait(0.1)
    check(await js("return getComputedStyle(document.body,'::after').content") as? String == "\"\(t("snd_drop"))\"", "놓을 자리를 알려 준다")
    web.draggingExited(d); await wait(0.1); check(await js("return document.body.className") as? String == "", "나가면 걷힌다")
    _ = web.draggingEntered(d); check(web.performDragOperation(d), "놓기"); await wait(0.2)
    check(file().sound == "mine" && OwnSound.url?.lastPathComponent == song.lastPathComponent && rang == 3, "놓으면 바로 내 소리 \(file().sound) \(rang)")
    check(await text("[data-a=\\\"pop:sound\\\"]") == song.lastPathComponent &&& (await text("[data-a=ring]")) == t("ring_stop") &&& (await js("return document.body.className")) as? String == "", "고른 소리에 파일 이름, 단추는 멈추기")
    await tap("ring"); check(!playing &&& (await text("[data-a=ring]")) == t("ring"), "멈추기")
    model.adopt(junk); await wait(0.2); check((await text(".tw")) == t("snd_bad", ["file": "깨짐.mp3"]) && OwnSound.url?.lastPathComponent == song.lastPathComponent && file().sound == "mine", "못 트는 파일 \(await text(".tw"))")
    await pick("sound", "mac"); check(file().sound == "mac", "맥 기본 경고음"); await pick("sound", "mine"); check(file().sound == "mine", "넣어 둔 소리를 다시 고른다"); await pick("sound", "Glass")
    // macOS 알림: 켜고, 막혀 있으면 까닭과 여는 단추
    await tap("flip:banner"); check(file().banner &&& (await js("return !document.querySelector('[data-a=\"web:notifications\"]')")) as? Bool == true, "macOS 알림 켜기")
    blocked = true; model.sync(); await wait(0.1); check(await js("return !!document.querySelector('[data-a=\"web:notifications\"]') && mn.innerText.includes(S.banner_no)") as? Bool == true, "막혀 있으면 알린다"); blocked = false
    await tap("flip:banner"); check(!file().banner, "macOS 알림 끄기")
    // 투때(TOODDAE)에서 온 알람: 파일이 있을 때만 보이고, 보기만 한다. 이름과 시각이 같은 것은 한 줄로 모은다
    let theirs = "return [...document.querySelectorAll('[data-theirs]')].map(e=>e.innerText.replace(/\\s+/g,' ')).join(' | ')"
    await tap("pane:alarm"); check(await js("return !mn.innerText.includes('TOODDAE')") as? Bool == true, "투때가 없으면 그 자리도 없다")
    try! fromTooddae([(today, "23:58", "끝낸 일", true), (today, "23:59", "약 먹기", false), (tomorrow, "23:59", "약 먹기", false), (tomorrow, "10:00", "<b>치과</b>", false)])
    model.sync(); await wait(0.15)
    check(await js(theirs) as? String == "23:59 약 먹기 오늘, 내일 | 10:00 <b>치과</b> 내일", "투때의 알람 목록: \(await js(theirs) ?? "")")
    check(await js("return !document.querySelector('[data-theirs] button, [data-theirs] input') && mn.innerText.includes(S.tooddae_cap)") as? Bool == true, "투때의 알람은 여기서 고치지 않는다")
    await tap("flip:tooddae"); check(!file().tooddae &&& (await js(theirs) as? String) == "", "투때의 알람 끄기")
    await tap("flip:tooddae"); check(file().tooddae &&& (await js(theirs) as? String)?.isEmpty == false, "투때의 알람 켜기")
    try! FileManager.default.removeItem(at: store.linkedURL); reloadSettings(); model.sync(); await wait(0.15)
    check(await js("return !mn.innerText.includes('TOODDAE')") as? Bool == true, "투때에서 연결을 끊으면 사라진다"); await tap("pane:cards")
    // 뜬 목록: 지금 값에서 시작해 화살표와 첫 글자로 옮기고, Esc나 바깥을 누르면 그대로 닫힌다. 떠 있는 동안 뒤는 눌리지 않는다
    let on = "return (document.activeElement.dataset.a||'')+(pop?'':' 닫힘')+(mn.inert?'':' 풀림')"
    await tap("pop:sound"); check(await js(on) as? String == "take:Glass", "지금 값에서 시작"); await key("ArrowDown"); await key("ArrowDown"); await key("ArrowUp"); check(await js(on) as? String == "take:Hero", "화살표")
    await key("s"); await key("s"); check(await js(on) as? String == "take:Submarine", "첫 글자"); await key("End"); await key("ArrowDown"); check(await js(on) as? String == "take:Tink", "끝에서 멈춘다")
    await key("Escape"); check(await js(on) as? String == "pop:sound 닫힘 풀림" && file().sound == "Glass", "Esc는 그대로 닫고 단추로 돌아온다")
    await key("ArrowDown"); check(await js("return !!pop") as? Bool == true, "단추에서 아래 화살표로 연다"); _ = await js("pl.click()"); check(await js("return !pop") as? Bool == true && file().sound == "Glass", "바깥을 누르면 닫힌다")
    // 캐릭터: 차림은 캐릭터마다 따로
    await tap("pane:look"); await tap("look:who:bear"); await tap("look:item:bee"); await tap("tab:bg"); await tap("look:bg:snow"); await tap("tab:coat"); await tap("look:coat:3"); await tap("look:who:duck")
    check(file().look.who == "duck" && file().look["bear"] == Outfit(coat: 2, item: "bee", bg: "snow") && file().look["duck"] == Outfit(), "캐릭터 차림")
    await pick("scene", "over"); await tap("show"); check(shown == "over", "화면에 띄워 보기"); await tap("look:who:random"); check(file().look.who == "random" &&& (await text(".tabs")) == t("l_random"), "매번 다르게")
    // AI 연결과 일반
    await tap("pane:ai"); await tap("say:2"); await tap("ai:claude", 0.3); check(AI.claude.isOn &&& (await text(".on")) == t("ai_state_on"), "AI 연결"); 
    // 안내 파일이 지금 앱의 것과 다르면 「업데이트 필요」. 새로 쓰지 못하면 까닭을 알리고 그대로 둔다
    let skill = AI.claude.url, dir = skill.deletingLastPathComponent().path, fresh = try! String(contentsOf: skill, encoding: .utf8)
    try! fresh.replacingOccurrences(of: "# Dynyamic", with: "# 옛 판").write(to: skill, atomically: true, encoding: .utf8); chmod(dir, 0o555); AI.refresh(); model.sync(); await wait(0.1)
    check(AI.claude.state == "old" &&& (await text(".on")) == t("ai_state_old") &&& (await js("return !!document.querySelector('.sd u')")) as? Bool == true, "새로 쓰지 못하면 업데이트 필요")
    await tap("aiup:claude", 0.3); check((await text(".tw")).hasPrefix(t("save_err", ["err": ""])) && AI.claude.state == "old", "못 쓴 까닭 \(await text(".tw"))")
    chmod(dir, 0o755); await tap("aiup:claude", 0.3); check((try? String(contentsOf: skill, encoding: .utf8)) == fresh &&& (await text(".on")) == t("ai_state_on") &&& (await js("return !document.querySelector('.sd u') && document.activeElement.dataset.a")) as? String == "ai:claude", "업데이트")
    try! "옛 판\n<!-- Dynyamic이 만든 파일 -->".write(to: skill, atomically: true, encoding: .utf8); AI.refresh(); check((try? String(contentsOf: skill, encoding: .utf8)) == fresh, "앱을 켜면 저절로 새로 쓴다")
    await tap("ai:claude", 0.3); check(!AI.claude.isOn && AI.claude.state == "off", "AI 끊기")
    await tap("pane:general"); await tap("login", 0.2); check(LoginItem.isOn, "로그인할 때 실행"); await tap("login", 0.2); check(!LoginItem.isOn, "로그인 때 실행 끄기")
    await tap("flip:menutime"); check(!file().menuTime, "메뉴 막대 시간")
    // 처음 열 때 묻는 것 두 가지. 둘 다 꺼진 채로 묻고, 켜도 창은 그대로이며, 시작하기나 Esc로 닫는다
    model.open("look", hello: true); await wait(0.3); let ons = "return [...document.querySelectorAll('.ask .sw')].map(b=>b.dataset.a+b.ariaChecked).join()"
    check(await js(ons) as? String == "loginfalse,flip:newsfalse" &&& (await js("return U.pane")) as? String == "look", "처음 열면 두 가지를 묻는다")
    await tap("login", 0.2); await tap("flip:news", 0.2); check(LoginItem.isOn && file().news == true &&& (await js(ons)) as? String == "logintrue,flip:newstrue" &&& (await js("return document.activeElement.dataset.a")) as? String == "login", "묻는 창에서 켠다")
    await tap("shut"); check(await js("return !pop && !mn.inert") as? Bool == true, "시작하기"); await tap("pane:general"); await tap("login", 0.2); await tap("flip:news"); check(!LoginItem.isOn && file().news == false, "설정에서 끈다")
    model.open("look", hello: true); await wait(0.2); await key("Escape"); check(await js("return !pop") as? Bool == true && file().news == false, "Esc는 켜지 않는다"); await tap("pane:general")
    await pick("lang", "ja", 0.3); check(file().lang == "ja" &&& (await text("[aria-current]")) == allStrings["ja"]!["p_general"]! && model.window!.title == "設定", "언어를 바꾸면 창 전체가 바뀐다 \(model.window!.title)")
    // 새 버전: 없음 → 최신 → 나옴 → 받은 것이 틀리면 까닭을 알리고 단추는 그대로
    let feed = URL(string: ProcessInfo.processInfo.environment["DYNYAMIC_FEED"]!)!, say = "[data-a^=upd]"
    func tell(_ v: String) { try! Data(#"{"tag_name":"v\#(v)","assets":[{"name":"\#(Kit.zip(v))","browser_download_url":"file:///x","digest":null}]}"#.utf8).write(to: feed) }
    model.news = "1.9.0"; model.sync(); await wait(0.2); check(await js("return mn.innerText.includes('\(t("upd_new", ["v": "1.9.0"]))')") as? Bool == true &&& (await text(say)) == t("upd_go"), "저절로 찾은 새 버전은 눌러 보지 않아도 보인다"); model.news = nil; model.sync(); await wait(0.2)
    tell("1.0.0"); await tap("upd", 0.4); check(await js("return mn.innerText.includes('\(t("upd_latest", ["v": "1.0.0"]))')") as? Bool == true &&& (await text(say)) == t("upd_check"), "최신이다")
    tell("1.10.0"); await tap("upd", 0.4); check(await js("return mn.innerText.includes('\(t("upd_new", ["v": "1.10.0"]))')") as? Bool == true &&& (await text(say)) == t("upd_go"), "새 버전이 나왔다")
    await tap("upd:now", 0.4); check((await text(".tw")) == t("upd_bad") &&& (await text(say)) == t("upd_go") && updated == 1, "바꾸지 못하면 까닭을 알린다 \(await text(".tw"))")
    model.open("general", say: "바꿨다"); await wait(0.2); check((await text(".tw")) == "바꿨다", "바꾼 뒤 알린다")
    // 앱 지우기는 확인 창에서 삭제를 눌러야만. 처음 짚은 것은 취소다
    await tap("uninstall"); check(await js("return document.activeElement.dataset.a") as? String == "shut" && byes == 0, "지우기 확인 창"); await key("Escape"); check(await js("return !pop") as? Bool == true && byes == 0, "Esc면 지우지 않는다")
    await tap("uninstall"); await tap("shut"); check(byes == 0, "취소"); model.open("general", ask: true); await wait(0.2); check(await js("return pop?.k") as? String == "bye", "명령으로도 확인 창부터"); await tap("bye", 0.2); check(byes == 1, "삭제")
    // 파일이 깨졌으면 적지 않고 알린다
    let good = try! Data(contentsOf: store.settingsURL); try! Data("{".utf8).write(to: store.settingsURL); reloadSettings(); model.sync()
    await tap("flip:menutime", 0.3); check((await text(".tw")) == t("broken") &&& (await text(".bn")) == t("broken") && (try? Data(contentsOf: store.settingsURL)) == Data("{".utf8), "깨진 파일은 덮어쓰지 않는다")
    try! good.write(to: store.settingsURL); reloadSettings(); model.sync()
    let errs = await js("return __e.join(' | ')") as? String ?? "?"; check(errs.isEmpty, "화면 오류: \(errs)")
    model.window!.close(); check(model.window == nil && model.web == nil, "닫으면 버린다")
}

/// 넘치는 글, 작은 글, 흐린 글
let audit = """
const bad=[],lum=c=>{const v=c.match(/[\\d.]+/g).map(Number),f=x=>{x/=255;return x<=.03928?x/12.92:((x+.055)/1.055)**2.4};return[.2126*f(v[0])+.7152*f(v[1])+.0722*f(v[2]),v[3]??1]};
const M=document.querySelector('.mn').getBoundingClientRect();
for(const e of document.querySelectorAll('.sd *,.mn *,.pl *')){ if(e.closest('.cd,[inert],canvas,svg,option')||!e.getClientRects().length)continue; const own=[...e.childNodes].some(n=>n.nodeType==3&&n.data.trim())||e.matches('input'); if(!own)continue;
 const s=getComputedStyle(e),r=e.getBoundingClientRect(),n=(e.className||e.tagName)+':'+(e.innerText||e.value||'').slice(0,18); if(parseFloat(s.fontSize)<12)bad.push('SMALL '+n+' '+s.fontSize);
 if(!e.closest('.tl')&&(r.right>innerWidth-6||r.left<0||(e.closest('.mn')&&r.left<M.left)))bad.push('OUT '+n); if(e.scrollWidth>e.clientWidth+1&&e.clientWidth&&!e.matches('.s,i,input')&&s.textOverflow!='ellipsis')bad.push('CUT '+n+' '+e.scrollWidth+'>'+e.clientWidth);
 if(e.closest('.isl,[aria-disabled=true]')||e.disabled)continue; let b=e,bg; while(b){bg=lum(getComputedStyle(b).backgroundColor);if(bg[1]>=.99)break;b=b.parentElement} const c=lum(s.color),k=(Math.max(c[0],bg[0])+.05)/(Math.min(c[0],bg[0])+.05); if(k<4.5)bad.push('DIM '+n+' '+k.toFixed(2)) }
const l=document.querySelector('.tl'); if(l&&(l.scrollLeft<l.scrollWidth-l.clientWidth-2)!==l.parentNode.classList.contains('r'))bad.push('EDGE tl '+l.scrollWidth+'/'+l.clientWidth); if(l&&innerWidth>=820&&l.children.length<5&&l.scrollWidth>l.clientWidth+1)bad.push('WIDE tl '+l.scrollWidth+'>'+l.clientWidth);
const sh=document.querySelector('.sh'); if(sh&&innerWidth>=820&&!document.querySelector('.fn')?.innerText&&sh.scrollHeight>sh.clientHeight+1)bad.push('TALL '+sh.scrollHeight+'>'+sh.clientHeight);
const fn=document.querySelector('.fn p'); if(fn&&fn.getBoundingClientRect().bottom>document.querySelector('.ft').getBoundingClientRect().top+1)bad.push('HID note');
const nm=document.querySelector('.nm'); if(nm&&nm.scrollWidth>nm.clientWidth+1)bad.push('NAME '+nm.scrollWidth+'>'+nm.clientWidth);
const nat=document.querySelector('select,input:not(.nm,[data-t])'); if(nat)bad.push('NATIVE '+nat.outerHTML.slice(0,60));
const pp=document.querySelector('.pp'); if(pp){const r=pp.getBoundingClientRect(); if(r.top<30||r.bottom>innerHeight-7||r.left<8||r.right>innerWidth-7)bad.push('POP '+[r.left,r.top,r.right,r.bottom])}
const bs=[...document.querySelectorAll('.mn button,.mn input,.pl button')].filter(e=>!e.closest('[inert]')&&e.getClientRects().length&&!e.matches('.pet,.tm *')).map(e=>{let r=e.getBoundingClientRect(),t=r.top,b=r.bottom;for(let p=e.parentElement;p;p=p.parentElement)if(getComputedStyle(p).overflowY!='visible'){const q=p.getBoundingClientRect();t=Math.max(t,q.top);b=Math.min(b,q.bottom)}return[e,{left:r.left,right:r.right,top:t,bottom:b}]}).filter(([,r])=>r.bottom>r.top); /* 넘겨서 가려진 것은 뺀다 */
for(let i=0;i<bs.length;i++)for(let j=i+1;j<bs.length;j++){const[a,x]=bs[i],[b,y]=bs[j];if(x.left<y.right-1&&y.left<x.right-1&&x.top<y.bottom-1&&y.top<x.bottom-1&&!a.closest('.ft,.tw')&&!b.closest('.ft,.tw'))bad.push('HIT '+a.dataset.a+' / '+b.dataset.a)}
return [...new Set(bad)].join(' ; ')+(__e.length?' ERR '+__e.join():'')
"""

let settingsLong = ["en": "Pack the sports day gear and confirm the lunch order", "ko": "가을 운동회 준비물 챙기고 도시락 주문 확인하기", "ja": "運動会の持ち物をそろえてお弁当の注文を確認する", "zh": "准备好运动会用品并确认午餐便当的订单", "zh-Hant": "準備好運動會用品並確認午餐便當的訂單"]
/// 투때가 넘긴 목록을 흉내 낸다
func fromTooddae(_ l: [(date: String, time: String, name: String, done: Bool)]) throws {
    let items = l.map { ["id": "\($0.date) \($0.time) \($0.name)", "date": $0.date, "time": $0.time, "name": $0.name, "done": $0.done] as [String: Any] }
    try JSONSerialization.data(withJSONObject: ["v": 1, "at": ISO8601DateFormatter().string(from: Date()), "items": items] as [String: Any]).write(to: store.linkedURL)
    reloadSettings()
}

@MainActor func shoot(_ l: String, dark: Bool, small: Bool) async {
    let name = l + (dark ? "-dark" : "") + (small ? "-small" : "")
    try! store.updateSettings { s in
        s = Settings(); s.lang = l
        s.oneoff = [OneOff(date: dayString(addDays(1, to: Date())), time: "15:00", name: settingsLong[l]!, by: "cli"), OneOff(date: dayString(addDays(5, to: Date())), time: "11:30", reminders: [Reminder(lead: 30, kind: .small), Reminder(lead: 10, kind: .large)])]
        s.recurring = [Recurring(time: "09:15", name: settingsLong[l]!, days: Array(weekOrder.prefix(5)), skip: (3...16).map { addDays($0, to: Date()) }.filter { !["sat", "sun"].contains(weekday($0)) }.prefix(3).map(dayString)), Recurring(time: "13:00", days: ["tue", "thu"], reminders: []), Recurring(time: "19:30", days: ["sat", "sun"], on: false), Recurring(time: "22:00", days: weekOrder)]
        if small { s.look.who = "dog"; s.look.each["dog"] = Outfit(coat: 1, item: "propeller", bg: "night") }   // 가장 키가 큰 차림
        s.holidays = [dayString(addDays(8, to: Date())), "2027-02-08", "2027-05-05"]
    }
    try! fromTooddae((0...13).map { (dayString(addDays($0, to: Date())), "23:59", settingsLong[l]!, false) } + [(dayString(addDays(1, to: Date())), "08:30", "TOODDAE", false)])
    reloadSettings(); app.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    await open(small ? NSSize(width: 700, height: 480) : NSSize(width: 820, height: 640))
    func snap(_ n: String) async {
        await wait(0.75)
        let bad = await js(audit) as? String ?? "?"
        if !bad.isEmpty { failures += 1 }
        checks += 1; print("\(n)-\(name)", bad.isEmpty ? "ok" : bad)
        guard let i = try? await model.web!.takeSnapshot(configuration: nil) else { return check(false, "찍지 못함 \(n)") }
        try! NSBitmapImageRep(data: i.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/set-\(n)-\(name).png"))
    }
    await snap("alarm")
    _ = await js("[...document.querySelectorAll('[data-theirs]')].pop().scrollIntoView()"); await snap("alarm-end")   // 투때의 할 일은 맨 아래에 있다
    await tap("open:" + settings.recurring[0].id); await snap("edit"); await tap("own:1"); await tap("mode:d"); await snap("edit2"); await tap("pop:date"); await tap("month:1"); await snap("p-date"); await key("Escape"); await tap("cancel")
    await tap("hol"); await snap("hol"); await tap("hol")
    await tap("open:" + settings.recurring[0].id); await tap("pop:sdate"); await snap("p-skip"); await key("Escape"); await tap("cancel")
    await tap("pane:cards"); await snap("cards"); await tap("pop:kind:0"); await snap("p-kind"); await key("Escape"); await tap("pop:sound"); await snap("p-sound"); await key("Escape"); playing = true; blocked = true; try! FileManager.default.createDirectory(at: OwnSound.dir, withIntermediateDirectories: true); try! Data().write(to: OwnSound.dir.appendingPathComponent("A very long name of my favourite morning song (2026 remaster).mp3")); try! store.updateSettings { $0.sound = "mine"; $0.banner = true }; reloadSettings(); model.sync(); await wait(0.1); _ = await js("document.querySelector('.bd').scrollTop=1e4"); await snap("cards3"); await tap("pop:sound"); await snap("p-sound2"); await key("Escape"); playing = false; blocked = false; _ = await js("document.querySelector('.bd').scrollTop=0"); await tap("add"); await tap("add", 0.6); _ = await js("document.querySelector('.tl').scrollLeft=90"); await snap("cards2")
    await tap("pane:look"); await snap("look"); await tap("pop:scene"); await snap("p-scene"); await key("Escape"); await tap("tab:bg"); await pick("scene", "two"); await snap("look2"); await tap("look:who:random"); await snap("look3")
    await tap("pane:ai"); await snap("ai"); try! AI.claude.set(true); try! AI.codex.set(true); try! (String(contentsOf: AI.codex.url, encoding: .utf8) + " ").write(to: AI.codex.url, atomically: true, encoding: .utf8); model.sync(); await snap("ai2")
    await tap("pane:general"); await snap("general"); _ = await js("U.up={v:'1.10.0'};render()"); await snap("general2"); _ = await js("document.body.classList.add('drop')"); await snap("drop"); _ = await js("document.body.classList.remove('drop')"); await tap("pop:lang"); await snap("p-lang"); await key("Escape"); await tap("uninstall"); await snap("p-bye"); await key("Escape"); model.open("look", hello: true); await wait(0.2); await snap("p-hello")
    model.window!.close()
}

Task { @MainActor in
    reloadSettings()
    if part == "behave" { try! store.updateSettings { $0.lang = "ko" }; reloadSettings(); await behave() } else { let small = part.hasSuffix("-small"); await shoot(part.replacingOccurrences(of: "-small", with: ""), dark: small, small: small) }
    print(failures == 0 ? "settings tests (\(part)): \(checks) passed" : "settings tests (\(part)): \(failures) of \(checks) failed"); exit(failures == 0 ? 0 : 1)
}
app.run()
