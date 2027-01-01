import AppKit
import WebKit
// 알람의 모든 화면(다섯 언어·긴 이름·놓침·밤 등)을 화면에 띄우지 않고 PNG 로 찍고, 글이 섬 밖으로 나가거나 노치·다른 글과 겹치거나 단추에 붙으면(12 미만) 적는다.
// 사용: tools/cap.sh [찍을 이름,이름…]   결과: build/shots/
//       tools/cap.sh cards               결과: docs/cards-<언어>.png (README 첫 그림. README 마다 자기 언어의 것을 쓴다)
setvbuf(stdout, nil, _IONBF, 0)
let web = URL(fileURLWithPath: CommandLine.arguments[1]), out = CommandLine.arguments[2]
let str = try! JSONSerialization.jsonObject(with: Data(contentsOf: web.appendingPathComponent("strings.json"))) as! [String: [String: String]]
let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
let long = ["ko": "가을 운동회 준비물 챙기고 도시락 주문 확인하기", "en": "Pack the sports day gear and confirm the lunch order", "ja": "運動会の持ち物をそろえてお弁当の注文を確認する", "zh": "准备好运动会用品并确认午餐便当的订单", "zh-Hant": "準備好運動會用品並確認午餐便當的訂單"]
let size: [String: (Double, Double)] = ["ten": (480, 204), "five": (820, 300), "two": (640, 500), "over": (640, 500), "mini": (440, 38), "ok": (540, 204), "peek": (600, 236), "idle": (0, 0)]
let now = Date().timeIntervalSince1970
let looks: [[String: Any]] = [["who": "cat", "coat": 0, "item": "yarn", "bg": "auto"], ["who": "dog", "coat": 0, "item": "propeller", "bg": "sunset"], ["who": "rabbit", "coat": 0, "item": "cape", "bg": "blossom"], ["who": "bear", "coat": 0, "item": "nightcap", "bg": "snow"], ["who": "duck", "coat": 1, "item": "tube", "bg": "sea"], ["who": "cat", "coat": 1, "item": "party", "bg": "city"]]
func pay(_ k: String, _ l: String, _ lg: Bool, _ x: [String: Any] = [:]) -> String {
    let s = str[l]!, lb = lg ? long[l]! : s["report"]!; let lefts: [String: Double] = ["ten": 590, "five": 290, "two": 113, "over": -190, "mini": 95]; let left: Double = lefts[k] ?? 0
    func row(_ d: String, _ t: String, _ h: Double) -> [String: Any] { ["day": d, "time": t, "label": lg ? lb : s["report"]!, "target": (now + h * 3600) * 1000] }
    var p: [String: Any] = ["kind": k, "w": size[k]!.0, "h": size[k]!.1, "nw": 220, "nh": 38, "time": "17:00", "label": lb, "target": (now + left) * 1000.0, "next": ["ten", "five", "two", "over"].contains(k) ? "17:10 " + lb : "", "after": s["ok_none"]!, "lang": l, "s": s, "off": false, "done": 2, "total": 5, "look": looks[(k.count * 5 + l.utf8.reduce(0) { $0 + Int($1) } + (lg ? 1 : 0)) % looks.count],
        "rows": [row("", "17:00", 1.39), row("", "20:00", 4.4), row("", "21:00", 5.4), row("", "22:00", 6.4)]]
    p.merge(x) { $1 }
    return try! JSONSerialization.data(withJSONObject: p).base64EncodedString()
}
let S = str["ko"]!
func r(_ d: String, _ t: String, _ h: Double) -> [String: Any] { ["day": d, "time": t, "label": "알람", "target": (now + h * 3600) * 1000] }
var jobs: [(String, [String])] = ["ten", "five", "two", "over", "mini", "ok", "peek"].map { ($0, [pay($0, "ko", false)]) }
for l in ["ko", "en", "ja", "zh", "zh-Hant"] { for k in ["ten", "five", "two", "over", "ok", "peek"] { jobs.append(("\(k)-\(l)-long", [pay(k, l, true)])) }; if l != "ko" { jobs.append(("peek-\(l)", [pay("peek", l, false)])) }; jobs.append(("quiet-\(l)", [pay("peek", l, false, ["quiet": str[l]!["quiet_title"]!.replacingOccurrences(of: "{time}", with: "01:30")])])); jobs.append(("mini-\(l)-late", [pay("mini", l, false, ["target": (now - 725) * 1000])])) }
jobs += [("p-missed", [pay("peek", "ko", false, ["missed": "14:00 놓침", "minute": 840])]), ("p-active", [pay("peek", "ko", false, ["minute": 1020, "rows": [r("", "17:00", 0.12), r("", "20:00", 3)]])]),
  ("p-night", [pay("peek", "ko", false, ["done": 5, "rows": [r(S["tomorrow"]!, "10:00", 12.2), r(S["tomorrow"]!, "14:00", 16), r(S["tomorrow"]!, "17:00", 19), r(S["tomorrow"]!, "20:00", 20)]])]),
  ("p-far", [pay("peek", "ko", false, ["off": true, "rows": [r("12/28 (월)", "11:00", 100.5), r("12/28 (월)", "14:00", 103), r("12/29 (화)", "10:00", 123)]])]), ("p-none", [pay("peek", "ko", false, ["total": 0, "rows": [Any]()])]),
  ("seq-peek-ten-two-mini-ok-idle", [pay("idle", "ko", false), pay("peek", "ko", false), pay("ten", "ko", false), pay("two", "ko", false), pay("mini", "ko", false), pay("ok", "ko", false), pay("idle", "ko", false)])]
jobs.append(("pets", [pay("peek", "ko", false)]))   // 눌렀을 때의 반응: 캐릭터마다 여섯 가지를 한 장에
// README 그림: 여섯 차림의 5분 카드를 언어마다 2 × 3 한 장에
let sheet = CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "cards", sheetLangs = ["en", "ko", "ja", "zh"]
let dressed: [(String, Int, String, String)] = [("cat", 0, "bell", "auto"), ("dog", 0, "propeller", "sunset"), ("rabbit", 0, "clover", "blossom"), ("bear", 0, "nightcap", "night"), ("duck", 1, "tube", "sea"), ("dog", 1, "santa", "snow")]
var shot: [String: NSImage] = [:]
func compose() {
    let w = 782.0, h = w * 300 / 844, g = 12.0
    for l in sheetLangs {
        let b = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * 2 + g * 3), pixelsHigh: Int(h * 3 + g * 4), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: b); NSGraphicsContext.current!.imageInterpolation = .high
        NSColor(srgbRed: 214 / 255, green: 222 / 255, blue: 233 / 255, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: b.pixelsWide, height: b.pixelsHigh).fill()
        for i in 0..<6 { shot["\(l)-\(i)"]!.draw(in: NSRect(x: g + Double(i % 2) * (w + g), y: Double(b.pixelsHigh) - Double(i / 2 + 1) * (h + g), width: w, height: h), from: NSRect(x: 0, y: 200, width: 844, height: 300), operation: .sourceOver, fraction: 1) }
        try! b.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/cards-\(l).png"))
    }
}
if sheet { jobs = sheetLangs.flatMap { l in dressed.enumerated().map { i, d in ("\(l)-\(i)", [pay("five", l, false, ["look": ["who": d.0, "coat": d.1, "item": d.2, "bg": d.3]])]) } } }
else if CommandLine.arguments.count > 3 { let o = CommandLine.arguments[3].split(separator: ",").map(String.init); jobs = jobs.filter { o.contains($0.0) } }
var keep: [NSWindow] = [], pending = jobs.count
var queue = jobs[...]
func next() {
    guard let (id, ps) = queue.popFirst() else { return }
    let w = NSWindow(contentRect: NSRect(x: -30000, y: -30000, width: 844, height: 500), styleMask: .borderless, backing: .buffered, defer: false)
    let cfg = WKWebViewConfiguration()
    cfg.userContentController.addUserScript(WKUserScript(source: "window.__e=[];requestAnimationFrame(()=>requestAnimationFrame(()=>window.__f=performance.now()));addEventListener('error',e=>__e.push(e.message));addEventListener('unhandledrejection',e=>__e.push('rej '+e.reason));addEventListener('securitypolicyviolation',e=>__e.push('csp '+e.violatedDirective))", injectionTime: .atDocumentStart, forMainFrameOnly: true))
    let v = WKWebView(frame: NSRect(x: 0, y: 0, width: 844, height: 500), configuration: cfg)
    let sel = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:"); typealias F = @convention(c) (AnyObject, Selector, Bool) -> Void; unsafeBitCast(v.method(for: sel), to: F.self)(v, sel, false)
    if sheet { v.setValue(false, forKey: "drawsBackground"); w.isOpaque = false; w.backgroundColor = .clear }
    w.contentView = v; w.orderBack(nil); keep.append(w)
    v.evaluateJavaScript("0")
    v.loadFileURL(URL(string: web.appendingPathComponent("alarm.html").absoluteString + "#" + ps[0])!, allowingReadAccessTo: web)
    func snap(_ n: String, _ done: @escaping () -> Void) { v.takeSnapshot(with: nil) { i, _ in if sheet { shot[n] = i!; return done() }; try! NSBitmapImageRep(data: i!.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(n).png")); done() } }
    let pets = "document.body.innerHTML='<div style=\"display:grid;grid-template-columns:repeat(6,1fr);height:100%\"></div>';for(const w in CAST)for(const n of PLAY.pets(w)){const c=document.createElement('canvas');c.style.cssText='width:100%;height:100%;min-height:0';document.body.firstChild.append(c);c.width=1;c.style.height='100px';PLAY.play(c,w,'hi',{at:0,bg:'auto'}).poke(n)}"
    func step(_ i: Int) {
        if id == "pets" { v.evaluateJavaScript(pets) { _, e in if let e { print(id, "ERR", e) } } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { snap(ps.count > 1 ? "seq-\(i)" : id) {
            // 섬 밖으로 나가거나 서로 겹치는 글·버튼을 잰다
            v.evaluateJavaScript("(()=>{window.isl||(window.isl=document.body);const c=document.querySelector('.card');const er=JSON.stringify(__e)+' canvases '+document.querySelectorAll('canvas').length+(document.querySelector('canvas')&&!document.querySelector('canvas').getContext('2d').getImageData(0,0,9999,9999).data.some(x=>x)?' BLANK':'');if(!c)return 'no card '+isl.offsetWidth+'x'+isl.offsetHeight+' '+er;const b=c.getBoundingClientRect(),q=[...c.querySelectorAll('.t,.s,.n,.btn,.cls,.x,.h,.then>div,.ear.l,.done>span')].filter(e=>e.textContent||e.className=='cls').map(e=>{const g=document.createRange();g.selectNodeContents(e);let r=e.matches('.btn,.cls,.cut,.n,.s')||e.matches('.k-ok .t')?e.getBoundingClientRect():g.getBoundingClientRect();if(e.matches('.t')){const b=e.getBoundingClientRect();r=new DOMRect(r.x,b.y,r.width,b.height)}return[e.className+':'+e.textContent.slice(0,14),r]});const bad=[];for(const[n,r]of q){if(r.left<b.left+8||r.right>b.right-8||r.bottom>b.bottom||r.top<b.top)bad.push('OUT '+n);if(isl.offsetHeight>0&&r.top<b.top+38&&r.right>b.left+(b.width-220)/2&&r.left<b.left+(b.width+220)/2)bad.push('NOTCH '+n)}for(const e of c.querySelectorAll('.t,.s,.n'))if((e=>{const g=document.createRange();g.selectNodeContents(e);const o=e.getBoundingClientRect(),L={};for(const r of g.getClientRects())if(r.width>1&&r.top<o.bottom-4){const k=Math.round(r.bottom/6);L[k]=(L[k]||0)+r.width}const v=Object.keys(L).sort((a,b)=>a-b);return v.length>1&&L[v[v.length-1]]<2.2*parseFloat(getComputedStyle(e).fontSize)})(e))bad.push('ALONE '+e.textContent.slice(0,20));const w=c.querySelector('.row');if(w){const g=w.firstChild.getBoundingClientRect().top-Math.max(...[...c.querySelectorAll('.t,.s,.n')].map(e=>e.getBoundingClientRect().bottom));if(g<12)bad.push('NEAR '+g.toFixed(1))}for(let i=0;i<q.length;i++)for(let j=i+1;j<q.length;j++){const x=q[i][1],y=q[j][1];if(x.left<y.right-1&&y.left<x.right-1&&x.top<y.bottom-2&&y.top<x.bottom-2)bad.push('HIT '+q[i][0]+' / '+q[j][0])}return isl.offsetWidth+'x'+isl.offsetHeight+' '+er+' '+bad.join(' ; ')})()") { r, e in
                print(id, i, r ?? e!)
                if i + 1 < ps.count { v.evaluateJavaScript("show('\(ps[i + 1])')") { _, _ in step(i + 1) } } else { pending -= 1; w.orderOut(nil); next() } } } }
    }
    func wait() { v.evaluateJavaScript("window.__f||0") { r, _ in if let f = r as? Double, f > 0 { step(0) } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.03, execute: wait) } } }
    wait()
}
for _ in 0..<6 { next() }
Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in if pending == 0 { if sheet { compose() }; exit(0) } }
app.run()
