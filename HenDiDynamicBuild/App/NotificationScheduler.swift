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
                    let granted = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
                    let auth: String
                    switch settings.authorizationStatus {
                    case .authorized: auth = "authorized"
                    case .provisional: auth = "provisional"
                    case .denied: auth = "denied"
                    case .notDetermined: auth = "notDetermined"
                    case .ephemeral: auth = "ephemeral"
                    @unknown default: auth = "unknown"
                    }
                    completion([
                        "granted": granted,
                        "scheduled": count,
                        "notificationsGranted": granted,
                        "pendingNotifications": count,
                        "notificationAuthorization": auth
                    ])
                }
            }
        }
    }

    func sync(state: [String:Any], completion: @escaping (Result<Int,Error>) -> Void) {
        center.getPendingNotificationRequests { pending in
            let pendingIDs = pending
                .map(\.identifier)
                .filter { $0.hasPrefix("hendi.") }
            self.center.removePendingNotificationRequests(withIdentifiers: pendingIDs)

            self.center.getDeliveredNotifications { delivered in
                let deliveredIDs = delivered
                    .map { $0.request.identifier }
                    .filter { $0.hasPrefix("hendi.") }
                self.center.removeDeliveredNotifications(withIdentifiers: deliveredIDs)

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
                          let start = self.parse(startString),
                          start > now else { continue }

                    let planID = a["planId"] as? String ?? ""
                    let mins = (a["reminderMinutes"] as? [Any])?
                        .compactMap { ($0 as? NSNumber)?.intValue }
                        .filter { $0 > 0 } ?? [120,30]

                    if (a["reminderEnabled"] as? Bool) != false {
                        var validReminderCount = 0

                        func appendReminder(minutes m: Int, fallback: Bool = false) {
                            let fire = start.addingTimeInterval(TimeInterval(-m * 60))
                            guard fire > now else { return }

                            let content = UNMutableNotificationContent()
                            content.title = "Hẹn Đi ❤️"
                            if m == 1440 {
                                let formatter = DateFormatter()
                                formatter.locale = Locale(identifier: "vi_VN")
                                formatter.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")
                                formatter.dateFormat = "HH:mm"
                                content.body = "Ngày mai lúc \(formatter.string(from: start)) • \(title)."
                            } else if m >= 60 {
                                content.body = "Còn \(m/60) giờ tới \(title)."
                            } else {
                                content.body = fallback
                                    ? "Sắp tới giờ • \(title) còn \(m) phút."
                                    : "Còn \(m) phút tới \(title)."
                            }
                            content.sound = .default
                            content.userInfo = ["planId": planID, "appointmentId": id]

                            let trigger = UNTimeIntervalNotificationTrigger(
                                timeInterval: max(1, fire.timeIntervalSince(now)),
                                repeats: false
                            )
                            requests.append(
                                UNNotificationRequest(
                                    identifier: "hendi.\(id).r\(m)",
                                    content: content,
                                    trigger: trigger
                                )
                            )
                            validReminderCount += 1
                        }

                        for m in mins {
                            appendReminder(minutes: m)
                        }

                        // Nếu lịch quá gần khiến reminder người dùng chọn đã trôi qua,
                        // tự tạo một mốc nhắc hợp lý thay vì im lặng không có thông báo.
                        if validReminderCount == 0 {
                            let gap = start.timeIntervalSince(now)
                            if gap >= 10 * 60 {
                                appendReminder(minutes: 5, fallback: true)
                            } else if gap >= 3 * 60 {
                                appendReminder(minutes: 1, fallback: true)
                            }
                        }
                    }

                    let content = UNMutableNotificationContent()
                    content.title = "Đến giờ hẹn rồi ❤️"
                    content.body = "\(title) • mở Hẹn Đi để xem chặng hiện tại."
                    content.sound = .default
                    content.userInfo = ["planId": planID, "appointmentId": id]

                    let trigger = UNTimeIntervalNotificationTrigger(
                        timeInterval: max(1, start.timeIntervalSince(now)),
                        repeats: false
                    )
                    requests.append(
                        UNNotificationRequest(
                            identifier: "hendi.\(id).start",
                            content: content,
                            trigger: trigger
                        )
                    )
                }

                let limited = Array(
                    requests
                        .sorted {
                            (($0.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0) <
                            (($1.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0)
                        }
                        .prefix(60)
                )

                let group = DispatchGroup()
                var firstError: Error?

                for req in limited {
                    group.enter()
                    self.center.add(req) { err in
                        if firstError == nil { firstError = err }
                        group.leave()
                    }
                }

                group.notify(queue: .main) {
                    if let e = firstError {
                        completion(.failure(e))
                    } else {
                        completion(.success(limited.count))
                    }
                }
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
