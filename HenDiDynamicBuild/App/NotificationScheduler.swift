import Foundation
import UserNotifications

final class NotificationScheduler {
    static let shared = NotificationScheduler()
    private let center = UNUserNotificationCenter.current()
    private let iso = ISO8601DateFormatter()

    private init() {
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    }

    private func parse(_ string: String) -> Date? {
        if let d = iso.date(from: string) { return d }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: string)
    }

    func requestPermission(completion: @escaping (Bool) -> Void) {
        center.requestAuthorization(options: [.alert,.sound,.badge]) { ok,_ in
            DispatchQueue.main.async { completion(ok) }
        }
    }

    func status(completion: @escaping ([String:Any]) -> Void) {
        center.getNotificationSettings { settings in
            self.center.getPendingNotificationRequests { requests in
                let count = requests.filter { $0.identifier.hasPrefix("hendi.") }.count
                DispatchQueue.main.async {
                    completion(["granted": settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional, "scheduled": count])
                }
            }
        }
    }

    func sync(state: [String:Any], completion: @escaping (Result<Int,Error>) -> Void) {
        center.getPendingNotificationRequests { existing in
            let ids = existing.map(\.identifier).filter { $0.hasPrefix("hendi.") }
            self.center.removePendingNotificationRequests(withIdentifiers: ids)

            guard let appts = state["appointments"] as? [[String:Any]] else {
                DispatchQueue.main.async { completion(.success(0)) }
                return
            }
            var requests: [UNNotificationRequest] = []
            let now = Date()
            for a in appts {
                guard let id = a["id"] as? String,
                      let title = a["title"] as? String,
                      let startString = a["startAt"] as? String,
                      let start = self.parse(startString) else { continue }
                let planID = a["planId"] as? String ?? ""
                let mins = (a["reminderMinutes"] as? [Any])?.compactMap { ($0 as? NSNumber)?.intValue } ?? [120,30]
                if (a["reminderEnabled"] as? Bool) != false {
                    for m in mins {
                        let fire = start.addingTimeInterval(TimeInterval(-m * 60))
                        guard fire > now else { continue }
                        let content = UNMutableNotificationContent()
                        content.title = "Hẹn Đi ❤️"
                        content.body = m >= 60 ? "Còn \(m/60) giờ tới \(title)." : "Còn \(m) phút tới \(title)."
                        content.sound = .default
                        content.userInfo = ["planId": planID]
                        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fire.timeIntervalSince(now), repeats: false)
                        requests.append(UNNotificationRequest(identifier: "hendi.\(id).r\(m)", content: content, trigger: trigger))
                    }
                }
                if start > now {
                    let content = UNMutableNotificationContent()
                    content.title = "Đến giờ hẹn rồi ❤️"
                    content.body = "\(title) • mở Hẹn Đi để xem chặng hiện tại."
                    content.sound = .default
                    content.userInfo = ["planId": planID]
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1,start.timeIntervalSince(now)), repeats: false)
                    requests.append(UNNotificationRequest(identifier: "hendi.\(id).start", content: content, trigger: trigger))
                }
            }

            let limited = Array(requests.sorted { ($0.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0 < ($1.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0 }.prefix(60))
            let group = DispatchGroup()
            var firstError: Error?
            for req in limited {
                group.enter()
                self.center.add(req) { err in if firstError == nil { firstError = err }; group.leave() }
            }
            group.notify(queue: .main) {
                if let e = firstError { completion(.failure(e)) }
                else { completion(.success(limited.count)) }
            }
        }
    }

    func scheduleTest(completion: @escaping (Result<Int,Error>) -> Void) {
        let c = UNMutableNotificationContent()
        c.title = "Hẹn Đi ❤️"
        c.body = "Thông báo thử hoạt động bình thường."
        c.sound = .default
        let req = UNNotificationRequest(identifier: "hendi.test.\(UUID().uuidString)", content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false))
        center.add(req) { err in DispatchQueue.main.async { err == nil ? completion(.success(1)) : completion(.failure(err!)) } }
    }
}
