import Foundation
import SwiftUI
import UIKit
import UserNotifications

@MainActor final class Store: ObservableObject {
    @Published var db = Database()
    @Published var error: String?
    @Published var route: UUID?
    @Published var notificationStatus = "Chưa kiểm tra quyền thông báo"
    @Published var scheduledCount = 0
    @Published var totalReminderCount = 0
    @Published var isLocked = false
    @Published var ready = true
    let root: URL
    let photos: URL
    private var scheduleTask: Task<Void, Never>?
    init(root: URL? = nil) {
        let testRoot: URL? = ProcessInfo.processInfo.arguments.contains("--uitest") ? FileManager.default.temporaryDirectory.appendingPathComponent("KhachNoUITest") : nil
        self.root = root ?? testRoot ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("KhachNo", isDirectory: true)
        if ProcessInfo.processInfo.arguments.contains("--reset") && testRoot != nil { try? FileManager.default.removeItem(at: self.root) }
        photos = self.root.appendingPathComponent("Photos", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
            let file = self.root.appendingPathComponent("database.json")
            if FileManager.default.fileExists(atPath: file.path) { db = try JSONDecoder().decode(Database.self, from: Data(contentsOf: file)) }
            try (self.root as NSURL).setResourceValue(true, forKey: .isExcludedFromBackupKey)
        } catch { ready = false; self.error = "Không đọc được dữ liệu. App tạm khóa ghi để bảo vệ bản đang có: \(error.localizedDescription)" }
        if ProcessInfo.processInfo.arguments.contains("--demo") { db = Self.demo() }
    }
    static func demo() -> Database {
        var d = Database()
        let names = ["Nguyễn Văn Bách", "Trần Văn Nam", "Lê Văn Minh", "Phạm Văn Hùng", "Nguyễn Thị Hoa", "Trần Quốc Anh", "Vũ Đức Thành", "Lê Thị Hương", "Đỗ Văn Long", "Phạm Ngọc Hà"]
        d.customers = names.enumerated().map { i, name in
            var c = Customer(); c.code = String(format: "KH%04d", i + 1); c.name = name; c.address = "Hà Nội"; c.status = CustomerStatus.allCases[i % 4]; c.priority = i == 0
            if i < 4 { var a = Appointment(); a.date = Calendar.current.date(byAdding: .day, value: i - 1, to: Date())!; a.kind = i % 2 == 0 ? .payment : .call; a.amount = i % 2 == 0 ? 2000000 : 0; c.appointments = [a] }
            c.visits = [Visit(outcome: "Gặp người nhà", note: "Dữ liệu minh họa giao diện. Đã ghi nhận nội dung làm việc và lịch liên hệ tiếp theo.", location: GeoPoint(latitude: 21.0285, longitude: 105.8542, accuracy: 12, capturedAt: Date()))]
            return c
        }
        return d
    }
    func customer(_ id: UUID) -> Customer? { db.customers.first { $0.id == id } }
    @discardableResult func transact(_ body: (inout Database) -> Void) -> Bool {
        guard ready else { return false }
        var next = db; body(&next)
        do {
            let data = try JSONEncoder().encode(next)
            try data.write(to: root.appendingPathComponent("database.json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            db = next; reschedule(); return true
        } catch { self.error = "Chưa lưu được dữ liệu: \(error.localizedDescription)"; return false }
    }
    @discardableResult func save(_ c: Customer) -> Bool {
        guard !db.customers.contains(where: { $0.id != c.id && Logic.normalized($0.code.trimmingCharacters(in: .whitespacesAndNewlines)) == Logic.normalized(c.code.trimmingCharacters(in: .whitespacesAndNewlines)) }) else { error = "Mã khách hàng đã tồn tại."; return false }
        var c = c; c.updatedAt = Date()
        return transact { d in if let i = d.customers.firstIndex(where: { $0.id == c.id }) { d.customers[i] = c } else { d.customers.append(c) } }
    }
    func mergeCloud(_ customers: [Customer]) -> Bool { transact { $0.customers = Logic.merge($0.customers, customers) } }
    func storeImage(_ image: UIImage) throws -> PhotoRef {
        let p = PhotoRef()
        func scaled(_ maxSide: CGFloat, quality: CGFloat) throws -> Data {
            let ratio = min(1, maxSide / max(image.size.width, image.size.height)); let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
            let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
            let result = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
            guard let data = result.jpegData(compressionQuality: quality) else { throw AppError.message("Không xử lý được ảnh.") }; return data
        }
        try scaled(1440, quality: 0.68).write(to: photos.appendingPathComponent(p.filename), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        try scaled(360, quality: 0.6).write(to: photos.appendingPathComponent(p.thumbname), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return p
    }
    func image(_ p: PhotoRef, full: Bool = false) -> UIImage? { UIImage(contentsOfFile: photos.appendingPathComponent(full ? p.filename : p.thumbname).path) }
    func cacheBytes() -> Int64 {
        let urls = (try? FileManager.default.contentsOfDirectory(at: photos, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return urls.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }
    func trimCache(limit: Int64 = 500 * 1024 * 1024) {
        var bytes = cacheBytes()
        let candidates = db.customers.flatMap(\.visits).sorted { $0.date < $1.date }.flatMap(\.photos)
        for p in candidates where p.remoteID != nil && p.thumbnailRemoteID != nil && bytes > limit {
            let url = photos.appendingPathComponent(p.filename)
            let size = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
            do { if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url); bytes -= size } } catch { self.error = "Không dọn được ảnh tạm: \(error.localizedDescription)" }
        }
    }
    func reschedule() { let previous = scheduleTask; previous?.cancel(); scheduleTask = Task { await previous?.value; guard !Task.isCancelled else { return }; await scheduleNotifications() } }
    func requestNotifications() async {
        do { _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]); reschedule(); await scheduleTask?.value }
        catch { self.error = error.localizedDescription }
    }
    func scheduleNotifications() async {
        guard !ProcessInfo.processInfo.arguments.contains("--demo") else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard !Task.isCancelled else { return }
        notificationStatus = settings.authorizationStatus == .authorized ? "Đã cho phép" : "Chưa cho phép — mở Cài đặt iPhone"
        let events = Logic.reminderEvents(db); totalReminderCount = events.count
        let pending = await center.pendingNotificationRequests()
        guard !Task.isCancelled else { return }
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.identifier.hasPrefix("khachno.") }.map(\.identifier))
        scheduledCount = 0
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        // iOS has a finite pending request budget. Explicitly expose coverage; never claim unlimited schedules.
        let remainingBudget = max(0, 64 - pending.filter { !$0.identifier.hasPrefix("khachno.") }.count)
        for event in events.prefix(remainingBudget) {
            guard !Task.isCancelled else { return }
            let content = UNMutableNotificationContent(); content.title = event.title; content.body = event.body; content.sound = .default
            content.userInfo = ["customerID": event.customerID.uuidString]; content.threadIdentifier = event.customerID.uuidString
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: event.date)
            do { try await center.add(UNNotificationRequest(identifier: event.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))); scheduledCount += 1 }
            catch { self.error = "Không lên lịch được: \(error.localizedDescription)"; return }
        }
    }
    func testNotification() async {
        await requestNotifications()
        let content = UNMutableNotificationContent(); content.title = "Quản Lý Khách Nợ • Thử thông báo"
        content.body = db.customers.first.map { "Bấm để mở lịch sử \($0.name)." } ?? "Thông báo hoạt động. Thêm khách để thử mở hồ sơ."
        if let id = db.customers.first?.id { content.userInfo = ["customerID": id.uuidString] }
        content.sound = .default
        do { try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "test", content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false))) } catch { self.error = error.localizedDescription }
    }
}
enum AppError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let s) = self { return s }; return nil }
}
