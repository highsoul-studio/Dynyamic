import AppKit
import WebKit
// 카드가 떠 있는 동안 드는 CPU와, 카드가 뜰 때까지 걸리는 시간을 잰다. 화면에 띄우지 않는다. 사용: tools/bench.sh
// 그림을 그리는 두 프로세스(WebContent·GPU)와 창을 가진 이 프로세스를 4초 동안 본다. 비교는 명령 수(Minst/s)로 한다: CPU 시간은 일이 줄어 느린 코어로 옮겨 가면 오히려 늘어난다
setvbuf(stdout, nil, _IONBF, 0)
let web = URL(fileURLWithPath: CommandLine.arguments[1])
let S = (try! JSONSerialization.jsonObject(with: Data(contentsOf: web.appendingPathComponent("strings.json"))) as! [String: [String: String]])["ko"]!
let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
let size: [String: (Double, Double)] = ["ten": (480, 204), "five": (820, 300), "two": (640, 500), "over": (640, 500), "mini": (440, 38), "ok": (540, 204), "peek": (600, 236)]
func pay(_ k: String, _ who: String, _ bg: String) -> String {
    let now = Date().timeIntervalSince1970 * 1000, s = size[k]!
    let p: [String: Any] = ["kind": k, "w": s.0, "h": s.1, "nw": 220, "nh": 38, "time": "17:00", "label": S["report"]!, "target": now + 290_000, "next": "", "lang": "ko", "s": S, "done": 1, "total": 3,
                            "look": ["who": who, "coat": 0, "item": "none", "bg": bg], "rows": [["day": "", "time": "17:00", "label": S["report"]!, "target": now + 5e6]]]
    return try! JSONSerialization.data(withJSONObject: p).base64EncodedString()
}
/// 프로세스가 지금까지 쓴 [CPU 초, 명령 수, 전력(J), 깨어난 횟수]
func used(_ pid: pid_t) -> [Double] {
    var r = rusage_info_v6(), base = mach_timebase_info_data_t()
    mach_timebase_info(&base)
    let ok = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V6, $0) } }
    guard ok == 0 else { return [0, 0, 0, 0] }
    return [Double(r.ri_user_time + r.ri_system_time) * Double(base.numer) / Double(base.denom) / 1e9, Double(r.ri_instructions), Double(r.ri_energy_nj) / 1e9, Double(r.ri_pkg_idle_wkups + r.ri_interrupt_wkups)]
}
let cfg = WKWebViewConfiguration()
let v = WKWebView(frame: NSRect(x: 0, y: 0, width: 844, height: 500), configuration: cfg)
let w = NSWindow(contentRect: NSRect(x: -30000, y: -30000, width: 844, height: 500), styleMask: .borderless, backing: .buffered, defer: false)
let sel = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:"); typealias F = @convention(c) (AnyObject, Selector, Bool) -> Void
unsafeBitCast(v.method(for: sel), to: F.self)(v, sel, false)
w.contentView = v; w.orderBack(nil)
func pid(_ k: String) -> pid_t { (v.value(forKey: k) as? NSNumber)?.int32Value ?? 0 }
func js(_ s: String) async -> Any? { try? await v.evaluateJavaScript(s) }
func nap(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }

let kinds = CommandLine.arguments.count > 2 ? CommandLine.arguments[2].split(separator: ",").map(String.init) : ["ten:cat:auto", "five:dog:city", "two:rabbit:snow", "peek:cat:night", "peek:duck:sea", "mini:cat:auto"]
Task { @MainActor in
    v.loadFileURL(web.appendingPathComponent("alarm.html"), allowingReadAccessTo: web)
    while await js("typeof show") as? String != "function" { await nap(0.02) }
    print("카드                 cpu%   Minst/s       mW   wake/s  처음ms  장당ms")
    for k in kinds {
        let p = k.split(separator: ":").map(String.init)
        let first = await js("(()=>{const t=performance.now();show('\(pay(p[0], p[1], p[2]))');return performance.now()-t})()") as? Double ?? -1
        await nap(1.2)
        let ids = [pid("_webProcessIdentifier"), pid("_gpuProcessIdentifier"), getpid()], t = Date(), was = ids.map(used)
        await nap(4)
        let s = Date().timeIntervalSince(t), d = zip(ids.map(used), was).map { zip($0, $1).map { ($0 - $1) / s } }, all = (0..<4).map { i in d.reduce(0) { $0 + $1[i] } }
        let per = await js("(()=>{const t=performance.now();for(let i=0;i<48;i++)playing.draw(i/12);return (performance.now()-t)/48})()") as? Double ?? -1
        print(k.padding(toLength: 16, withPad: " ", startingAt: 0), [all[0] * 100, all[1] / 1e6, all[2] * 1000, all[3], first, per].map { String(format: "%8.1f", $0) }.joined(separator: " "), "  web/gpu/app M/s:", d.map { String(format: "%.0f", $0[1] / 1e6) }.joined(separator: "/"))
        await nap(0.3)
    }
    exit(0)
}
app.run()
