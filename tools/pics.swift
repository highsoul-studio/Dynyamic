import AppKit
import WebKit
// README 의 움직이는 그림. 앱이 쓰는 web/ 의 그림과 카드를 그대로 한 장씩(초당 12장) 찍어 <폴더>/<이름>/000.png… 로 둔다. 묶는 일은 tools/pics.sh 가 한다
// 글자가 없는 그림은 네 언어가 함께 쓰고, 카드는 언어마다 따로 만든다(<이름>-<언어>)
setvbuf(stdout, nil, _IONBF, 0)
let web = URL(fileURLWithPath: CommandLine.arguments[1]), out = CommandLine.arguments[2], only = CommandLine.arguments.count > 3 ? CommandLine.arguments[3].split(separator: ",").map(String.init) : []
let str = try! JSONSerialization.jsonObject(with: Data(contentsOf: web.appendingPathComponent("strings.json"))) as! [String: [String: String]]
let app = NSApplication.shared; app.setActivationPolicy(.prohibited)

// 글자 없는 그림: 이름, 길이(초), [누구, 장면, 눌렀을 때의 반응, 차림]. 칸 크기는 장면마다 캐릭터가 가운데 오는 크기다(play.js 의 spot)
let size = "{five:[518,300],hi:[300,212],late:[340,300],ten:[220,212]}"
let play: [(String, Double, String)] = [
    ("cat", 7, "'cat','five',0,{item:'bell'}"), ("dog", 6, "'dog','five',0,{item:'propeller',bg:'sunset'}"), ("rabbit", 5.4, "'rabbit','five',0,{item:'clover',bg:'blossom'}"), ("bear", 7, "'bear','five',0,{item:'nightcap',bg:'night'}"), ("duck", 4.8, "'duck','five',0,{coat:1,item:'tube',bg:'sea'}"),
    ("ask-alarm", 2.5, "'cat','hi','tickle',{item:'bowtie',bg:'day'}"), ("ask-quiet", 3.8, "'bear','hi','bear',{item:'nightcap',bg:'night'}"), ("ask-santa", 3.2, "'dog','hi','dance',{item:'santa',bg:'snow'}"),
    ("install", 4.4, "'dog','hi',0,{item:'furoshiki',bg:'day'}"), ("connect", 2.6, "'duck','hi','duck',{item:'headphone',bg:'sea'}"),
    ("undo", 4, "'duck','late',0,{}"), ("quiet", 2.8, "'rabbit','hi','hide',{}"), ("sound", 3.2, "'cat','hi','dance',{coat:1,item:'headphone',bg:'city'}"),
    ("setup-1", 0.1, "'cat','hi',0,{item:'bell',bg:'sunset',size:[328,126]}"),
    ("setup-2", 0.1, "'dog','hi',0,{item:'propeller',bg:'day',size:[328,126]}"),
    ("setup-3", 0.1, "'rabbit','hi',0,{item:'clover',bg:'blossom',size:[328,126]}"),
    ("setup-4", 0.1, "'bear','hi','bear',{item:'nightcap',bg:'night',size:[328,126]}"),
    ("setup-5", 0.1, "'duck','hi',0,{item:'snorkel',bg:'sea',size:[328,124]}"),   // 윈도우 설치 창의 옆 그림(tools/pics.sh setup)
    ("sleep", 3.8, "'bear','hi','bear',{coat:1,item:'nightcap',bg:'night'}"), ("help", 4, "'cat','late',0,{}")]
// 옷 갈아입기: 다섯이 1초마다 다른 색·소품·배경으로
let dress = """
{cat:[[0,'bell','auto'],[1,'crown','sunset'],[2,'fish','sea'],[0,'glasses','city'],[1,'yarn','day'],[2,'scarf','snow']],
dog:[[0,'propeller','sunset'],[1,'santa','snow'],[2,'bone','forest'],[0,'shades','sea'],[1,'furoshiki','auto'],[2,'bowtie','night']],
rabbit:[[0,'clover','blossom'],[1,'cape','night'],[2,'carrot','forest'],[0,'ribbon','auto'],[1,'party','city'],[2,'flower','day']],
bear:[[0,'nightcap','night'],[1,'scarf','snow'],[2,'bee','day'],[0,'acorn','forest'],[1,'headphone','city'],[2,'sprout','sunset']],
duck:[[1,'tube','sea'],[0,'party','city'],[2,'rainhat','forest'],[1,'crown','blossom'],[0,'snorkel','auto'],[2,'shades','sunset']]}
"""
let js = """
(() => {
  const size = \(size), mk = (who, scene, pet, o) => { const [w, h] = o.size || size[scene], c = document.createElement('canvas'); c.style.cssText = `position:absolute;left:0;top:0;width:${w}px;height:${h}px`; document.body.append(c); const p = PLAY.play(c, who, scene, { bg: 'auto', ...o }); p.stop(); if (pet) p.poke(pet); return { c, p, w, h, r: o.size ? 0 : 24 }; };
  const page = (w, h) => { const m = document.createElement('canvas'); m.width = w * 2; m.height = h * 2; const g = m.getContext('2d'); g.scale(2, 2); return { m, g }; };
  const put = (g, a, x) => { g.save(); g.beginPath(); g.roundRect(x, 0, a.w, a.h, a.r); g.clip(); g.drawImage(a.c, x, 0, a.w, a.h); g.restore(); }, png = m => m.toDataURL().slice(22);
  window.one = (...a) => { const t = mk(...a), { m, g } = page(t.w, t.h); return i => { t.p.draw(i / 12); g.clearRect(0, 0, t.w, t.h); put(g, t, 0); return png(m); }; };
  window.wear = d => { const q = Object.entries(d).map(([w, v]) => v.map(([coat, item, bg]) => mk(w, 'ten', 0, { coat, item, bg }))), W = 234, { m, g } = page(W * 5 - 14, 212); return i => { g.clearRect(0, 0, 9999, 999); q.forEach((v, k) => { const a = v[((i - k + 72) % 72) / 12 | 0]; a.p.draw(.65 + (i % 36) / 12); put(g, a, k * W); }); return png(m); }; };
})()
"""
// 언어마다 따로 만드는 카드: 이름, 길이, 종류, 크기, 남은 초, 차림, 눌렀을 때의 반응
let names = ["en": "Dentist", "ko": "치과", "ja": "歯医者", "zh": "看牙医"], mochi: [String: Any] = ["who": "rabbit", "coat": 0, "item": "ribbon", "bg": "auto"]
let cards: [(String, Double, String, Double, Double, Double, [String: Any], String)] = [("small", 5, "ten", 480, 204, 590, mochi, ""), ("large", 5.4, "five", 820, 300, 290, mochi, ""), ("final", 4, "two", 640, 500, 113, mochi, ""), ("peek", 4.5, "peek", 600, 236, 5030, ["who": "dog", "coat": 0, "item": "scarf", "bg": "auto"], "tickle")]

let now = (Date().timeIntervalSince1970 * 1000).rounded() / 1000   // 카드가 보는 지금. 뽑는 순서와 상관없이 남은 시간이 늘 같다
struct Job { let name: String, frames: Int, start: String, card: (Double, Double)? }
var jobs = play.map { Job(name: $0.0, frames: max(1, Int($0.1 * 12)), start: "window.F=one(\($0.2));0", card: nil) }
jobs.append(Job(name: "dress", frames: 72, start: "window.F=wear(\(dress));0", card: nil))
for (l, label) in names { let s = str[l]!; for (n, sec, kind, w, h, left, look, pet) in cards {
    let row = { (t: String, n: String, m: Double) -> [String: Any] in ["day": "", "time": t, "label": n, "target": (now + m * 60) * 1000] }
    let p: [String: Any] = ["kind": kind, "w": w, "h": h, "nw": 220, "nh": 38, "time": "15:00", "label": label, "target": (now + left) * 1000, "lang": l, "s": s, "off": false, "done": 2, "total": 5, "look": look, "rows": [row("15:00", label, 84), row("17:00", s["report"]!, 204), row("20:00", s["report"]!, 384)]]
    let b = try! JSONSerialization.data(withJSONObject: p).base64EncodedString()
    jobs.append(Job(name: "\(n)-\(l)", frames: Int(sec * 12), start: "show('\(b)');playing.stop();\(pet.isEmpty ? "" : "playing.poke('\(pet)');")0", card: (w, h)))
} }
if !only.isEmpty { jobs = jobs.filter { j in only.contains { j.name == $0 || j.name.hasPrefix($0 + "-") } } }

let clock = "const T0=\(now * 1000);window.__s=0;Date.now=()=>T0+window.__s*1000;window.__tick=()=>{};window.setInterval=f=>{window.__tick=f;return 1};"   // 카드의 남은 시간도 장 번호로 간다
var queue = jobs[...], pending = jobs.count, keep: [NSWindow] = []
func next() {
    guard let j = queue.popFirst() else { return }
    let dir = "\(out)/\(j.name)"; try! FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let cfg = WKWebViewConfiguration(); cfg.userContentController.addUserScript(WKUserScript(source: clock, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    let box = NSRect(x: 0, y: 0, width: 844, height: 520), v = WKWebView(frame: box, configuration: cfg), w = NSWindow(contentRect: box.offsetBy(dx: -30000, dy: -30000), styleMask: .borderless, backing: .buffered, defer: false)
    let sel = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:"); typealias F = @convention(c) (AnyObject, Selector, Bool) -> Void; unsafeBitCast(v.method(for: sel), to: F.self)(v, sel, false)
    v.setValue(false, forKey: "drawsBackground"); w.isOpaque = false; w.backgroundColor = .clear; w.contentView = v; w.orderBack(nil); keep.append(w)
    v.loadFileURL(web.appendingPathComponent("alarm.html"), allowingReadAccessTo: web)
    func fail(_ e: Any?) -> Never { print(j.name, "ERR", e ?? ""); exit(1) }
    func save(_ d: Data, _ i: Int) {
        try! d.write(to: URL(fileURLWithPath: String(format: "%@/%03d.png", dir, i)))
        if i + 1 < j.frames { return frame(i + 1) }
        pending -= 1; print(j.name, j.frames); w.orderOut(nil); next()
    }
    func frame(_ i: Int) {
        guard let c = j.card else { return v.evaluateJavaScript("F(\(i))") { r, e in guard let s = r as? String else { fail(e) }; save(Data(base64Encoded: s)!, i) } }
        v.evaluateJavaScript("__s=\(Double(i) / 12);__tick();playing.draw(__s);0") { _, e in if let e { fail(e) }
            let s = WKSnapshotConfiguration(); s.rect = NSRect(x: (844 - c.0) / 2 - 12, y: 0, width: c.0 + 24, height: c.1)
            v.takeSnapshot(with: s) { im, e in guard let im else { fail(e) }; save(NSBitmapImageRep(data: im.tiffRepresentation!)!.representation(using: .png, properties: [:])!, i) } }
    }
    func ready() { v.evaluateJavaScript("typeof PLAY=='object'&&typeof show=='function'&&document.readyState=='complete'") { r, _ in   // 바쁠 때는 화면이 늦게 뜬다
        if r as? Bool != true { return DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { ready() } }
        v.evaluateJavaScript(js + ";" + j.start) { _, e in if let e { fail(e) }; DispatchQueue.main.asyncAfter(deadline: .now() + 1) { frame(0) } } } }
    ready()
}
for _ in 0..<4 { next() }
Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in if pending == 0 { exit(0) } }
app.run()
