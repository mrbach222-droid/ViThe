import Foundation

let vnLocale = Locale(identifier: "vi_VN")
func dateText(_ date: Date) -> String { date.formatted(.dateTime.day().month().year().hour().minute().locale(vnLocale)) }
func moneyText(_ amount: Double) -> String { amount.formatted(.currency(code: "VND").locale(vnLocale)) }

enum CustomerStatus: String, Codable, CaseIterable, Identifiable {
    case follow = "Cần tác động tiếp", avoid = "Chây ì trốn tránh", difficulty = "Khó khăn cần phương án", promise = "Có hứa hẹn"
    var id: String { rawValue }
    var short: String { switch self { case .follow: return "Cần tác động"; case .avoid: return "Chây ì, trốn tránh"; case .difficulty: return "Khó khăn"; case .promise: return "Có hứa hẹn" } }
}
struct GeoPoint: Codable, Equatable {
    var latitude: Double; var longitude: Double; var accuracy: Double; var capturedAt: Date
}
struct PhotoRef: Codable, Identifiable, Equatable {
    var id = UUID(); var remoteID: String?; var thumbnailRemoteID: String?
    var filename: String { "\(id.uuidString).jpg" }
    var thumbname: String { "\(id.uuidString)-thumb.jpg" }
}
struct Visit: Codable, Identifiable {
    var id = UUID(); var date = Date(); var updatedAt = Date()
    var outcome: String; var note: String; var location: GeoPoint?; var photos: [PhotoRef] = []
}
enum AppointmentKind: String, Codable, CaseIterable, Identifiable {
    case payment = "Hẹn thanh toán", call = "Hẹn gọi lại", visit = "Hẹn gặp"
    var id: String { rawValue }
}
struct Appointment: Codable, Identifiable {
    var id = UUID(); var kind: AppointmentKind = .payment; var date = Date()
    var amount: Double = 0; var note = ""; var done = false; var updatedAt = Date()
}
struct Customer: Codable, Identifiable {
    var id = UUID(); var code = ""; var name = ""; var phone = ""; var address = ""
    var status: CustomerStatus = .follow; var priority = false; var updatedAt = Date()
    var visits: [Visit] = []; var appointments: [Appointment] = []
    var nextAppointment: Appointment? { appointments.filter { !$0.done }.min { $0.date < $1.date } }
}
struct ReminderSettings: Codable, Equatable {
    var enabled = true; var dayBefore = true; var onDay = true
    var startMinute = 8 * 60; var endMinute = 20 * 60; var intervalHours = 0
}
struct Database: Codable {
    var version = 1; var customers: [Customer] = []; var reminders = ReminderSettings()
}
struct ReminderEvent: Identifiable {
    var id: String; var customerID: UUID; var date: Date; var title: String; var body: String
}
enum Logic {
    static func normalized(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: vnLocale).replacingOccurrences(of: "đ", with: "d").lowercased() }
    static func sorted(_ customers: [Customer], now: Date = Date(), calendar: Calendar = .current) -> [Customer] {
        func rank(_ c: Customer) -> Int {
            if c.priority { return 0 }
            guard let a = c.nextAppointment else { return 4 }
            if calendar.startOfDay(for: a.date) < calendar.startOfDay(for: now) { return 1 }
            if calendar.isDate(a.date, inSameDayAs: now) { return 2 }
            return 3
        }
        return customers.sorted {
            if rank($0) != rank($1) { return rank($0) < rank($1) }
            if rank($0) < 4, $0.nextAppointment?.date != $1.nextAppointment?.date { return ($0.nextAppointment?.date ?? .distantFuture) < ($1.nextAppointment?.date ?? .distantFuture) }
            if $0.status != $1.status { return (CustomerStatus.allCases.firstIndex(of: $0.status) ?? 0) < (CustomerStatus.allCases.firstIndex(of: $1.status) ?? 0) }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
    static func reminderEvents(_ db: Database, now: Date = Date(), calendar: Calendar = .current) -> [ReminderEvent] {
        guard db.reminders.enabled else { return [] }
        let s = db.reminders
        var events: [ReminderEvent] = []
        for c in db.customers { for a in c.appointments where !a.done {
            let day = calendar.startOfDay(for: a.date)
            func add(_ date: Date, _ label: String, _ suffix: String) {
                guard date > now else { return }
                events.append(ReminderEvent(id: "khachno.\(a.id).\(suffix)", customerID: c.id, date: date, title: "\(label) • \(a.kind.rawValue)", body: "\(c.name) (\(c.code)) • \(dateText(a.date))\(a.amount > 0 ? " • " + moneyText(a.amount) : ""). \(a.note)"))
            }
            if s.dayBefore, let prev = calendar.date(byAdding: .day, value: -1, to: day), let d = calendar.date(byAdding: .minute, value: s.startMinute, to: prev) { add(d, "Ngày mai", "before") }
            if s.onDay {
                if s.intervalHours > 0 && s.endMinute >= s.startMinute {
                    for m in stride(from: s.startMinute, through: s.endMinute, by: s.intervalHours * 60) {
                        if let d = calendar.date(byAdding: .minute, value: m, to: day) { add(d, "Hôm nay", "minute-\(m)") }
                    }
                } else if let d = calendar.date(byAdding: .minute, value: s.startMinute, to: day) { add(d, "Hôm nay", "day") }
                if !events.contains(where: { $0.id.hasPrefix("khachno.\(a.id).") && $0.date == a.date }) { add(a.date, "Đến giờ hẹn", "exact") }
            }
        } }
        return events.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
    }
    static func merge(_ a: [Customer], _ b: [Customer]) -> [Customer] {
        var result = Dictionary(uniqueKeysWithValues: a.map { ($0.id, $0) })
        for incoming in b {
            guard let old = result[incoming.id] else { result[incoming.id] = incoming; continue }
            var c = incoming.updatedAt > old.updatedAt ? incoming : old
            var visits = Dictionary(uniqueKeysWithValues: old.visits.map { ($0.id, $0) })
            for v in incoming.visits {
                if let previous = visits[v.id] {
                    var winner = v.updatedAt > previous.updatedAt ? v : previous
                    let others = winner.updatedAt == v.updatedAt ? previous.photos : v.photos
                    winner.photos = winner.photos.map { photo in
                        var p = photo
                        if let other = others.first(where: { $0.id == p.id }) { p.remoteID = p.remoteID ?? other.remoteID; p.thumbnailRemoteID = p.thumbnailRemoteID ?? other.thumbnailRemoteID }
                        return p
                    }
                    visits[v.id] = winner
                } else { visits[v.id] = v }
            }
            var appointments = Dictionary(uniqueKeysWithValues: old.appointments.map { ($0.id, $0) })
            for v in incoming.appointments { if appointments[v.id] == nil || v.updatedAt > appointments[v.id]!.updatedAt { appointments[v.id] = v } }
            c.visits = Array(visits.values).sorted { $0.date > $1.date }; c.appointments = Array(appointments.values)
            result[c.id] = c
        }
        return Array(result.values)
    }
}
