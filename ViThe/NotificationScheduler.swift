import Foundation
import UserNotifications

final class NotificationScheduler {
    static let shared = NotificationScheduler()
    private let center = UNUserNotificationCenter.current()
    private let prefix = "hendi.reminder."
    private let testPrefix = "hendi.test."

    private init() {}

    func requestPermission(_ completion: @escaping (Bool) -> Void) {
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            DispatchQueue.main.async { completion(granted) }
        }
    }

    func status(_ completion: @escaping ([String: Any]) -> Void) {
        center.getNotificationSettings { settings in
            self.center.getPendingNotificationRequests { requests in
                let reminders = requests.filter { $0.identifier.hasPrefix(self.prefix) }
                let next = reminders.compactMap { request -> Date? in
                    (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
                }.min()
                let f = DateFormatter()
                f.locale = Locale(identifier: "vi_VN")
                f.dateFormat = "dd/MM/yyyy HH:mm"
                completion([
                    "authorization": settings.authorizationStatus.rawValue,
                    "scheduled": reminders.count,
                    "nextReminder": next.map { f.string(from: $0) } ?? ""
                ])
            }
        }
    }

    func refreshFromDisk() {
        guard let state = try? StateStore.shared.loadObject() else { return }
        sync(state: state) { _ in }
    }

    func sync(state: [String: Any], completion: @escaping (Result<Int, Error>) -> Void) {
        center.getPendingNotificationRequests { existing in
            let ids = existing.map(\.identifier).filter { $0.hasPrefix(self.prefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: ids)

            let settings = state["settings"] as? [String: Any] ?? [:]
            guard (settings["remindersEnabled"] as? Bool) != false else {
                DispatchQueue.main.async { completion(.success(0)) }
                return
            }

            let appointments = state["appointments"] as? [[String: Any]] ?? []
            let now = Date()
            var requests: [UNNotificationRequest] = []

            for item in appointments {
                guard (item["reminderEnabled"] as? Bool) != false,
                      let id = item["id"] as? String,
                      let planId = item["planId"] as? String,
                      let title = item["title"] as? String,
                      let startAt = item["startAt"] as? String,
                      let start = Self.iso.date(from: startAt),
                      start > now else { continue }

                let minutes = item["reminderMinutes"] as? [Int] ??
                    [item["reminderMinutes"] as? Int ?? settings["defaultReminderMinutes"] as? Int ?? 120]

                for minute in Array(Set(minutes)).sorted(by: >) {
                    guard requests.count < 60 else { break }
                    let fire = start.addingTimeInterval(TimeInterval(-minute * 60))
                    guard fire > now else { continue }

                    let content = UNMutableNotificationContent()
                    content.title = minute >= 1440 ? "💗 Ngày mai có lịch hẹn" : "💗 Sắp đến lịch hẹn"
                    content.body = "\(title)\nBắt đầu: \(Self.display.string(from: start))"
                    content.sound = .default
                    content.threadIdentifier = "hendi-dates"
                    content.userInfo = ["planId": planId, "appointmentId": id]

                    let parts = Calendar.current.dateComponents([.year,.month,.day,.hour,.minute], from: fire)
                    let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                    let request = UNNotificationRequest(
                        identifier: self.prefix + id + "." + String(minute),
                        content: content,
                        trigger: trigger
                    )
                    requests.append(request)
                }
            }

            let group = DispatchGroup()
            var firstError: Error?
            for request in requests {
                group.enter()
                self.center.add(request) { error in
                    if firstError == nil { firstError = error }
                    group.leave()
                }
            }
            group.notify(queue: .main) {
                if let firstError { completion(.failure(firstError)) }
                else { completion(.success(requests.count)) }
            }
        }
    }

    func scheduleTest(completion: @escaping (Result<Int, Error>) -> Void) {
        center.getPendingNotificationRequests { existing in
            let ids = existing.map(\.identifier).filter { $0.hasPrefix(self.testPrefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: ids)

            let content = UNMutableNotificationContent()
            content.title = "💗 Hẹn Đi đã sẵn sàng"
            content.body = "Thông báo lịch hẹn hoạt động bình thường. Bấm vào lịch thật sẽ mở đúng Plan."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
            let request = UNNotificationRequest(identifier: self.testPrefix + "10s", content: content, trigger: trigger)
            self.center.add(request) { error in
                DispatchQueue.main.async {
                    if let error { completion(.failure(error)) } else { completion(.success(1)) }
                }
            }
        }
    }

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let display: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.dateFormat = "HH:mm, dd/MM/yyyy"
        return f
    }()
}
