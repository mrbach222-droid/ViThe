import Foundation
import UserNotifications

final class NotificationScheduler {
    static let shared = NotificationScheduler()
    private let center = UNUserNotificationCenter.current()
    private let prefix = "vithe.reminder."
    private let testPrefix = "vithe.test."
    private let calendar = Calendar.current

    private init() {}

    struct Card {
        let id: String
        let bank: String
        let last4: String
        let remaining: Int64
        let statement: Date
        let due: Date
    }

    func requestPermission(_ completion: @escaping (Bool) -> Void) {
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            DispatchQueue.main.async { completion(granted) }
        }
    }

    func status(_ completion: @escaping ([String: Any]) -> Void) {
        center.getNotificationSettings { settings in
            self.center.getPendingNotificationRequests { requests in
                let ours = requests.filter { $0.identifier.hasPrefix(self.prefix) || $0.identifier.hasPrefix(self.testPrefix) }
                let next = ours.compactMap { request -> Date? in
                    if let trigger = request.trigger as? UNCalendarNotificationTrigger { return trigger.nextTriggerDate() }
                    if let trigger = request.trigger as? UNTimeIntervalNotificationTrigger { return trigger.nextTriggerDate() }
                    return nil
                }.min()
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "vi_VN")
                formatter.dateFormat = "dd/MM/yyyy HH:mm"
                completion([
                    "authorization": settings.authorizationStatus.rawValue,
                    "alerts": settings.alertSetting.rawValue,
                    "scheduled": ours.filter { $0.identifier.hasPrefix(self.prefix) }.count,
                    "nextReminder": next.map { formatter.string(from: $0) } ?? "",
                    "syncing": false
                ])
            }
        }
    }

    func refreshFromDisk() {
        guard let state = try? StateStore.shared.loadObject() else { return }
        sync(state: state, completion: { _ in })
    }

    func sync(state: [String: Any], completion: @escaping (Result<Int, Error>) -> Void) {
        center.removePendingNotificationRequests(withIdentifiers: [])
        center.getPendingNotificationRequests { existing in
            let ids = existing.map(\.identifier).filter { $0.hasPrefix(self.prefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: ids)

            guard let settings = state["settings"] as? [String: Any],
                  (settings["remindersEnabled"] as? Bool) == true else {
                DispatchQueue.main.async { completion(.success(0)) }
                return
            }

            let cards = self.eligibleCards(from: state)
            guard !cards.isEmpty else {
                DispatchQueue.main.async { completion(.success(0)) }
                return
            }

            let times = self.reminderTimes(settings)
            guard !times.isEmpty else {
                DispatchQueue.main.async { completion(.success(0)) }
                return
            }

            // iOS keeps at most 64 pending local notifications. Reserve room for four test notifications.
            // We build a rolling, urgency-aware horizon and refresh it whenever the app opens or data changes.
            let maxRequests = 60
            let now = Date()
            var requests: [UNNotificationRequest] = []
            var dayOffset = 0

            while requests.count < maxRequests && dayOffset < 31 {
                guard let day = self.calendar.date(byAdding: .day, value: dayOffset, to: self.calendar.startOfDay(for: now)) else { break }
                let active = cards.filter { day >= self.calendar.startOfDay(for: $0.statement) }
                if !active.isEmpty {
                    for hm in times {
                        guard requests.count < maxRequests else { break }
                        var dc = self.calendar.dateComponents([.year, .month, .day], from: day)
                        dc.hour = hm.0; dc.minute = hm.1; dc.second = 0
                        guard let fire = self.calendar.date(from: dc), fire > now else { continue }
                        let content = self.content(for: active, on: day)
                        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)
                        let identifier = self.prefix + String(Int(fire.timeIntervalSince1970))
                        requests.append(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
                    }
                }
                dayOffset += 1
            }

            guard !requests.isEmpty else {
                DispatchQueue.main.async { completion(.success(0)) }
                return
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

    func scheduleFourTests(state: [String: Any], completion: @escaping (Result<Int, Error>) -> Void) {
        center.getPendingNotificationRequests { existing in
            let ids = existing.map(\.identifier).filter { $0.hasPrefix(self.testPrefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: ids)

            let card = self.eligibleCards(from: state).first
            let bank = card?.bank ?? "VPBank"
            let last4 = card?.last4 ?? "1234"
            let amount = card?.remaining ?? 15_000_000
            let due = card?.due ?? self.calendar.date(byAdding: .day, value: 3, to: Date())!
            let dueText = Self.dayFormatter.string(from: due)
            let money = Self.money(amount)

            let samples: [(String, String)] = [
                ("💳 ĐÃ ĐẾN NGÀY SAO KÊ", "\(bank) •••• \(last4)\nCòn phải thanh toán: \(money)\nHạn thanh toán: \(dueText)"),
                ("⚠️ SẮP ĐẾN HẠN", "\(bank) •••• \(last4) · còn 3 ngày\nCòn phải thanh toán: \(money)\nHạn thanh toán: \(dueText)"),
                ("🚨 HÔM NAY", "\(bank) •••• \(last4)\nHôm nay là hạn thanh toán. Còn thiếu: \(money)\nVui lòng hoàn tất đáo thẻ trong hôm nay."),
                ("🚨 ĐÃ QUÁ HẠN", "\(bank) •••• \(last4) · quá hạn 1 ngày\nCòn thiếu: \(money)\nHạn thanh toán: \(dueText)")
            ]

            let group = DispatchGroup()
            var firstError: Error?
            for (index, sample) in samples.enumerated() {
                let content = UNMutableNotificationContent()
                content.title = sample.0
                content.body = sample.1
                content.sound = .default
                content.threadIdentifier = "vithe-test"
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10 + Double(index * 2), repeats: false)
                let request = UNNotificationRequest(identifier: self.testPrefix + String(index), content: content, trigger: trigger)
                group.enter()
                self.center.add(request) { error in
                    if firstError == nil { firstError = error }
                    group.leave()
                }
            }
            group.notify(queue: .main) {
                if let firstError { completion(.failure(firstError)) }
                else { completion(.success(4)) }
            }
        }
    }

    private func reminderTimes(_ settings: [String: Any]) -> [(Int, Int)] {
        if let values = settings["reminderTimes"] as? [String] {
            let parsed = values.compactMap(Self.parseTime)
            if !parsed.isEmpty { return Array(parsed.prefix(16)) }
        }
        let hour = settings["reminderHour"] as? Int ?? 9
        let minute = settings["reminderMinute"] as? Int ?? 0
        return [(hour, minute)]
    }

    private static func parseTime(_ value: String) -> (Int, Int)? {
        let bits = value.split(separator: ":").compactMap { Int($0) }
        guard bits.count == 2, (0...23).contains(bits[0]), (0...59).contains(bits[1]) else { return nil }
        return (bits[0], bits[1])
    }

    private func eligibleCards(from state: [String: Any]) -> [Card] {
        guard let rawCards = state["cards"] as? [[String: Any]] else { return [] }
        let today = calendar.startOfDay(for: Date())
        return rawCards.compactMap { raw in
            if (raw["remind"] as? Bool) == false { return nil }
            let cycleDebt = Self.int64(raw["cycleDebt"])
            let payments = (raw["payments"] as? [[String: Any]] ?? []).reduce(Int64(0)) { $0 + Self.int64($1["amount"]) }
            let remaining = max(0, cycleDebt - payments)
            if cycleDebt <= 0 || remaining <= 0 || (raw["lastCycleCompleted"] as? Bool) == true { return nil }

            let id = raw["id"] as? String ?? UUID().uuidString
            let bank = raw["bank"] as? String ?? "Thẻ"
            let last4 = raw["last4"] as? String ?? "••••"
            let statement = self.statementDate(raw, relativeTo: today)
            let grace = raw["graceDays"] as? Int ?? 20
            let due = self.calendar.date(byAdding: .day, value: grace, to: statement) ?? statement
            return Card(id: id, bank: bank, last4: last4, remaining: remaining, statement: statement, due: due)
        }.sorted {
            let d0 = $0.due.timeIntervalSince(today)
            let d1 = $1.due.timeIntervalSince(today)
            if d0 == d1 { return $0.remaining > $1.remaining }
            return d0 < d1
        }
    }

    private func statementDate(_ raw: [String: Any], relativeTo today: Date) -> Date {
        if let iso = raw["cycleStatementDate"] as? String,
           let d = Self.isoFormatter.date(from: iso) { return calendar.startOfDay(for: d) }
        let day = max(1, min(31, raw["statementDay"] as? Int ?? 1))
        let ym = calendar.dateComponents([.year, .month], from: today)
        var dc = DateComponents(year: ym.year, month: ym.month, day: day)
        if let d = calendar.date(from: dc) { return d }
        dc.day = 28
        return calendar.date(from: dc) ?? today
    }

    private func content(for cards: [Card], on day: Date) -> UNMutableNotificationContent {
        let sorted = cards.sorted { $0.due < $1.due }
        let urgent = sorted[0]
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: day), to: calendar.startOfDay(for: urgent.due)).day ?? 0

        let title: String
        if days < 0 { title = "🚨 ĐÃ QUÁ HẠN" }
        else if days == 0 { title = "🚨 HÔM NAY" }
        else if days <= 3 { title = "🔴 CÒN \(days) NGÀY — CHƯA THANH TOÁN ĐỦ" }
        else if calendar.isDate(day, inSameDayAs: urgent.statement) { title = "💳 ĐÃ ĐẾN NGÀY SAO KÊ" }
        else { title = "⚠️ SẮP ĐẾN HẠN" }

        let content = UNMutableNotificationContent()
        content.title = title
        var lines = ["\(urgent.bank) •••• \(urgent.last4)", "Còn phải thanh toán: \(Self.money(urgent.remaining))", "Hạn thanh toán: \(Self.dayFormatter.string(from: urgent.due))"]
        if sorted.count > 1 { lines.append("＋ \(sorted.count - 1) thẻ khác đang cần xử lý") }
        content.body = lines.joined(separator: "\n")
        content.sound = .default
        content.threadIdentifier = "vithe-reminders"
        return content
    }

    private static func int64(_ any: Any?) -> Int64 {
        if let x = any as? Int64 { return x }
        if let x = any as? Int { return Int64(x) }
        if let x = any as? NSNumber { return x.int64Value }
        if let x = any as? String { return Int64(x) ?? 0 }
        return 0
    }

    private static let isoFormatter: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "vi_VN"); f.dateFormat = "dd/MM/yyyy"; return f
    }()

    private static func money(_ amount: Int64) -> String {
        let f = NumberFormatter(); f.locale = Locale(identifier: "vi_VN"); f.numberStyle = .decimal; f.maximumFractionDigits = 0
        return (f.string(from: NSNumber(value: amount)) ?? String(amount)) + "đ"
    }
}
