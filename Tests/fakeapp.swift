// 화면 없는 앱 흉내: 켜져 있는 것처럼 잠금을 쥐고, 명령이 보낸 신호를 적고 「했다」고 답한다. Tests/ask.py가 쓴다
import Foundation
let root = CommandLine.arguments[1], pre = "studio.highsoul.dynyamic.show."
flock(open(root + "/.lock", O_RDWR | O_CREAT, 0o644), LOCK_EX)
let center = DistributedNotificationCenter.default()
center.addObserver(forName: nil, object: root, queue: .main) { n in
    let what = n.name.rawValue.dropFirst(pre.count)
    guard n.name.rawValue.hasPrefix(pre), what != "got", what != "no" else { return }
    print(what); fflush(stdout)
    center.postNotificationName(.init(pre + "got"), object: root, userInfo: nil, deliverImmediately: true)
    if what == "quit" { exit(0) }
}
print("ready"); fflush(stdout)
RunLoop.main.run()
