import AppKit
import UserNotifications

/// macOS 알림. 설정에서 켠 사람에게만 카드와 함께 보낸다. 소리는 앱이 따로 내므로(ring) 여기에는 넣지 않는다
final class Banner: NSObject, UNUserNotificationCenterDelegate {
    static let one = Banner()
    /// macOS가 막고 있는가. 설정 창이 까닭을 보여 준다
    private(set) var blocked = false
    private var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }

    /// 켠 뒤 처음이면 macOS가 허락할지 묻는다. 그 뒤로는 지금 상태만 읽는다. 1초마다 부르지 않고, 켤 때와 설정 창이 앞에 올 때 부른다
    func check(_ done: @escaping () -> Void = {}) {
        center.delegate = self
        center.requestAuthorization(options: .alert) { ok, _ in DispatchQueue.main.async { self.blocked = !ok; done() } }
    }

    /// 같은 알람의 다음 카드는 앞의 알림을 밀어내고 새로 뜬다
    func post(_ minute: Int, _ title: String, _ body: String) {
        let c = UNMutableNotificationContent()
        (c.title, c.body) = (title, body)
        center.add(UNNotificationRequest(identifier: "\(minute)", content: c, trigger: nil))
    }
    func clear() { center.removeAllDeliveredNotifications() }

    /// 설정 창이 앞에 있어도 띄운다
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list] }
}
