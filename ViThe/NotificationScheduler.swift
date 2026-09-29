import Foundation
import UserNotifications

final class NotificationScheduler {
    static let shared = NotificationScheduler()
    private let center = UNUserNotificationCenter.current()
    private let prefix = "debt.reminder."
    private let testPrefix = "debt.test."
    private var calendar = Calendar.current

    private init() {
        calendar.locale = Locale(identifier: "vi_VN")
    }

    struct Appointment {
        let customerId: String
        let code: String
        let name: String
        let type: String
        let date: Date
        let status: String
    }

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
                    if let trigger = request.trigger as? UNCalendarNotificationTrigger { return trigger.nextTriggerDate() }
                    if let trigger = request.trigger as? UNTimeIntervalNotificationTrigger { return trigger.nextTriggerDate() }
                    return nil
                }.min()
                let f = DateFormatter()
                f.locale = Locale(identifier: "vi_VN")
                f.dateFormat = "dd/MM/yyyy HH:mm"
                DispatchQueue.main.async {
                    completion([
                        "authorization": settings.authorizationStatus.rawValue,
                        "scheduled": reminders.count,
                        "nextReminder": next.map { f.string(from: $0) } ?? ""
                    ])
                }
            }
        }
    }

    func refreshFromDisk() {
        guard let state = try? StateStore.shared.loadObject() else { return }
        sync(state: state) { _ in }
    }

    func sync(state: [String: Any], completion: @escaping (Result<Int, Error>) -> Void) {
        center.getPendingNotificationRequests { existing in
            let old = existing.map(\.identifier).filter { $0.hasPrefix(self.prefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: old)

            let settings = state["settings"] as? [String: Any] ?? [:]
            guard (settings["remindersEnabled"] as? Bool) != false else {
                DispatchQueue.main.async { completion(.success(0)) }
                return
            }

            let appointments = self.appointments(from: state)
            let now = Date()
            let dayBeforeHour = settings["dayBeforeHour"] as? Int ?? 18
            let sameDayHour = settings["sameDayHour"] as? Int ?? 8
            var requests: [UNNotificationRequest] = []

            for item in appointments.prefix(30) {
                let start = self.calendar.startOfDay(for: item.date)

                if let previousDay = self.calendar.date(byAdding: .day, value: -1, to: start) {
                    var comps = self.calendar.dateComponents([.year,.month,.day], from: previousDay)
                    comps.hour = dayBeforeHour
                    comps.minute = 0
                    if let fire = self.calendar.date(from: comps), fire > now {
                        requests.append(self.request(for: item, fire: fire, kind: "tomorrow"))
                    }
                }

                var todayComps = self.calendar.dateComponents([.year,.month,.day], from: start)
                todayComps.hour = sameDayHour
                todayComps.minute = 0
                if let fire = self.calendar.date(from: todayComps), fire > now {
                    requests.append(self.request(for: item, fire: fire, kind: "today"))
                }

                if item.date > now {
                    requests.append(self.request(for: item, fire: item.date, kind: "time"))
                }

                if requests.count >= 60 { break }
            }

            let unique = Array(Dictionary(grouping: requests, by: \.identifier).compactMap { $0.value.first }.prefix(60))
            let group = DispatchGroup()
            var firstError: Error?
            for request in unique {
                group.enter()
                self.center.add(request) { error in
                    if firstError == nil { firstError = error }
                    group.leave()
                }
            }
            group.notify(queue: .main) {
                if let error = firstError { completion(.failure(error)) }
                else { completion(.success(unique.count)) }
            }
        }
    }

    func scheduleFourTests(completion: @escaping (Result<Int, Error>) -> Void) {
        center.getPendingNotificationRequests { existing in
            let old = existing.map(\.identifier).filter { $0.hasPrefix(self.testPrefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: old)

            let samples: [(String,String)] = [
                ("📅 NGÀY MAI CÓ LỊCH KHÁCH HÀNG", "KH001 · Khách Hàng Bách\nNgày mai có lịch hứa hẹn đóng tiền."),
                ("🔔 HÔM NAY CÓ HẸN", "KH001 · Khách Hàng Bách\nHôm nay có lịch gọi lại khách hàng."),
                ("📍 ƯU TIÊN GẶP KHÁCH", "KH001 · Khách Hàng Bách\nCó lịch gặp trực tiếp. Bấm để mở lịch sử tác động."),
                ("⚠️ ĐÃ QUÁ HẸN", "KH001 · Khách Hàng Bách\nLịch hẹn đã đến hạn, cần tác động tiếp.")
            ]

            let group = DispatchGroup()
            var firstError: Error?
            for (idx, sample) in samples.enumerated() {
                let content = UNMutableNotificationContent()
                content.title = sample.0
                content.body = sample.1
                content.sound = .default
                content.userInfo = ["customerId": "demo-customer"]
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10 + Double(idx * 2), repeats: false)
                let request = UNNotificationRequest(identifier: self.testPrefix + String(idx), content: content, trigger: trigger)
                group.enter()
                self.center.add(request) { error in
                    if firstError == nil { firstError = error }
                    group.leave()
                }
            }
            group.notify(queue: .main) {
                if let error = firstError { completion(.failure(error)) }
                else { completion(.success(4)) }
            }
        }
    }

    private func appointments(from state: [String: Any]) -> [Appointment] {
        let customers = state["customers"] as? [[String: Any]] ?? []
        let now = Date()
        return customers.compactMap { raw in
            guard let id = raw["id"] as? String,
                  let rawDate = raw["nextActionAt"] as? String,
                  !rawDate.isEmpty,
                  let date = Self.parse(rawDate) else { return nil }

            let tooOld = self.calendar.date(byAdding: .day, value: -7, to: now) ?? now
            guard date >= tooOld else { return nil }

            return Appointment(
                customerId: id,
                code: raw["code"] as? String ?? "",
                name: raw["name"] as? String ?? "Khách hàng",
                type: raw["nextActionType"] as? String ?? "Tác động",
                date: date,
                status: raw["status"] as? String ?? ""
            )
        }.sorted { $0.date < $1.date }
    }

    private func request(for item: Appointment, fire: Date, kind: String) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        switch kind {
        case "tomorrow":
            content.title = "📅 NGÀY MAI CÓ LỊCH KHÁCH HÀNG"
            content.body = "\(item.code) · \(item.name)\nNgày mai: \(item.type)."
        case "today":
            content.title = "🔔 HÔM NAY CÓ HẸN"
            content.body = "\(item.code) · \(item.name)\nHôm nay: \(item.type)."
        default:
            content.title = "⏰ ĐẾN GIỜ TÁC ĐỘNG KHÁCH"
            content.body = "\(item.code) · \(item.name)\n\(item.type). Bấm để mở lịch sử."
        }
        content.sound = .default
        content.threadIdentifier = "debt-customer-reminders"
        content.userInfo = ["customerId": item.customerId, "actionType": item.type]

        let dc = calendar.dateComponents([.year,.month,.day,.hour,.minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)
        let stamp = Int(fire.timeIntervalSince1970)
        return UNNotificationRequest(identifier: "\(prefix)\(item.customerId).\(kind).\(stamp)", content: content, trigger: trigger)
    }

    private static func parse(_ text: String) -> Date? {
        let formats = ["yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"]
        for format in formats {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = .current
            f.dateFormat = format
            if let d = f.date(from: text) { return d }
        }
        return ISO8601DateFormatter().date(from: text)
    }
}
