import SwiftUI
import MapKit
import UniformTypeIdentifiers
import LocalAuthentication

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var drive: DriveSync
    @Environment(\.dismiss) private var dismiss
    @AppStorage("faceLock") private var faceLock = false
    @State private var reminders = ReminderSettings()
    @State private var share: ShareFile?
    @State private var importing = false
    @State private var working = false
    @State private var message: String?
    @State private var restoreURL: URL?
    @State private var exit = false
    var body: some View {
        NavigationStack { Form {
            Section {
                HStack(spacing: 14) { Image("Logo").resizable().scaledToFit().frame(width: 68, height: 68); VStack(alignment: .leading) { Text("Quản Lý Khách Nợ").font(.headline); Text("Lê Ngọc Bách • v1.0.0").font(.caption).foregroundStyle(.secondary) } }
            }
            Section("Google Drive") {
                Text(drive.status).foregroundStyle(drive.connected ? .teal : .secondary)
                if !drive.configured { Text("Chưa cấu hình đăng nhập Google cho bản build này. Dữ liệu hiện lưu trên iPhone; hãy xuất bản sao lưu trước khi gỡ app.").font(.caption).foregroundStyle(.orange) }
                if drive.connected {
                    if let date = drive.lastSync { Text("Đồng bộ gần nhất: \(dateText(date))").font(.caption) }
                    Button("Đồng bộ / Khôi phục từ Drive") { Task { await drive.sync(store) } }
                    Button("Ngắt kết nối", role: .destructive) { drive.disconnect() }
                } else { Button("Đăng nhập Google Drive") { Task { await drive.connect() } } }
                Text("Tự đồng bộ khi lưu hồ sơ và khi mở app, nếu đã kết nối. Chỉ dọn ảnh lớn sau khi xác minh ảnh và hồ sơ đã lên Drive. Khi đóng app, việc tải lên có thể tạm dừng.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Nhắc lịch hẹn") {
                Toggle("Bật nhắc", isOn: $reminders.enabled)
                Toggle("Nhắc trước một ngày", isOn: $reminders.dayBefore)
                Toggle("Nhắc đúng ngày và giờ hẹn", isOn: $reminders.onDay)
                DatePicker("Bắt đầu", selection: minuteBinding(\ReminderSettings.startMinute), displayedComponents: .hourAndMinute)
                DatePicker("Kết thúc", selection: minuteBinding(\ReminderSettings.endMinute), displayedComponents: .hourAndMinute)
                Picker("Nhắc lại trong ngày hẹn", selection: $reminders.intervalHours) { Text("Không lặp").tag(0); ForEach([1,2,3,4,6], id: \.self) { Text("Mỗi \($0) giờ").tag($0) } }
                if reminders.endMinute < reminders.startMinute { Text("Giờ kết thúc phải từ giờ bắt đầu trở đi.").foregroundStyle(.red) }
                Button("Lưu cấu hình nhắc") { saveReminders() }.disabled(reminders.endMinute < reminders.startMinute)
                Button("Cấp quyền thông báo") { Task { await store.requestNotifications() } }
                Button("Thử thông báo sau 10 giây") { Task { await store.testNotification(); message = "Đã yêu cầu thông báo thử. Ra màn hình chính iPhone và chờ 10 giây." } }
                Text(store.notificationStatus).font(.caption)
                Text("Đã lên lịch \(store.scheduledCount) / \(store.totalReminderCount) mốc sắp tới.").font(.caption)
                if store.totalReminderCount > store.scheduledCount {
                    Text("iOS giới hạn lịch thông báo chờ. App ưu tiên các mốc gần nhất và bổ sung khi bạn mở app; lịch xa chưa được lên sẽ không tự nhắc nếu không mở lại app.").font(.caption).foregroundStyle(.orange)
                }
                Button("Mở Cài đặt iPhone") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
            }
            Section("Dung lượng & sao lưu") {
                Text("Ảnh trên máy: \(ByteCountFormatter.string(fromByteCount: store.cacheBytes(), countStyle: .file))")
                Button("Dọn ảnh lớn đã đồng bộ") { Task {
                    guard drive.connected else { message = "Cần kết nối Drive để xác minh bản sao trước khi dọn ảnh."; return }
                    await drive.sync(store)
                    if drive.status == "Đã đồng bộ ✓" { store.trimCache(limit: 0); message = "Đã dọn ảnh lớn đã xác minh trên Drive. Ảnh thu nhỏ được giữ lại." }
                } }
                Text("Bộ nhớ ảnh tạm tự giữ khoảng 500 MB; ảnh chưa đồng bộ luôn được giữ, nên có thể vượt giới hạn.").font(.caption).foregroundStyle(.secondary)
                Button("Xuất sao lưu đầy đủ (.zip)") { Task { await backup() } }
                Button("Khôi phục từ bản sao lưu") { importing = true }
                Text("Sao lưu bao gồm hồ sơ, lịch hẹn, tọa độ và ảnh. Khôi phục gộp theo mã định danh, không xóa hồ sơ đang có.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Bảo vệ hồ sơ") {
                Toggle("Khóa bằng Face ID / mật mã", isOn: Binding(get: { faceLock }, set: { value in
                    if value { var error: NSError?; if LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) { faceLock = true } else { message = "Cần bật mật mã hoặc Face ID trên iPhone trước." } } else { faceLock = false }
                }))
            }
        }.navigationTitle("Cài đặt").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Quay lại") { if reminders != store.db.reminders { exit = true } else { dismiss() } } } }
        }
        .disabled(working || drive.busy)
        .overlay { if working || drive.busy { ProgressView(working ? "Đang xử lý bản sao lưu…" : drive.status).padding(24).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16)) } }
        .interactiveDismissDisabled()
        .onAppear { reminders = store.db.reminders }
        .confirmationDialog("Lưu cấu hình nhắc trước khi quay lại?", isPresented: $exit, titleVisibility: .visible) { Button("Lưu và quay lại") { if saveReminders() { dismiss() } }.disabled(reminders.endMinute < reminders.startMinute); Button("Bỏ thay đổi", role: .destructive) { dismiss() }; Button("Tiếp tục sửa", role: .cancel) {} }
        .sheet(item: $share) { ShareSheet(items: [$0.url]) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.zip]) { result in
            do { restoreURL = try result.get() } catch { message = error.localizedDescription }
        }
        .confirmationDialog("Gộp dữ liệu từ bản sao lưu vào máy?", isPresented: Binding(get: { restoreURL != nil }, set: { if !$0 { restoreURL = nil } }), titleVisibility: .visible) { Button("Khôi phục") { restore() }; Button("Quay lại", role: .cancel) { restoreURL = nil } }
        .alert("Thông báo", isPresented: Binding(get: { message != nil || drive.error != nil }, set: { if !$0 { message = nil; drive.error = nil } })) { Button("Đóng", role: .cancel) { message = nil; drive.error = nil } } message: { Text(message ?? drive.error ?? "") }
    }
    func minuteBinding(_ key: WritableKeyPath<ReminderSettings, Int>) -> Binding<Date> {
        Binding(get: { Calendar.current.date(byAdding: .minute, value: reminders[keyPath: key], to: Calendar.current.startOfDay(for: Date()))! }, set: { let p = Calendar.current.dateComponents([.hour, .minute], from: $0); reminders[keyPath: key] = (p.hour ?? 0) * 60 + (p.minute ?? 0) })
    }
    @discardableResult func saveReminders() -> Bool { let success = store.transact { $0.reminders = reminders }; if success { Task { await store.requestNotifications() } }; return success }
    func backup() async {
        working = true; defer { working = false }
        do { let bytes = try await Backup.export(store, drive: drive); let url = FileManager.default.temporaryDirectory.appendingPathComponent("KhachNo-SaoLuu-\(Int(Date().timeIntervalSince1970)).zip"); try bytes.write(to: url, options: .completeFileProtection); share = ShareFile(url: url) } catch { message = error.localizedDescription }
    }
    func restore() {
        guard let url = restoreURL else { return }; restoreURL = nil
        let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
        do { try Backup.restore(Data(contentsOf: url), store: store); message = "Đã khôi phục và gộp dữ liệu." } catch { message = error.localizedDescription }
    }
}
struct CustomerPin: Identifiable {
    var id: UUID; var customerID: UUID; var name: String; var date: Date; var point: GeoPoint
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude) }
}
struct AllLocationsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 21.0285, longitude: 105.8542), span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.2))
    @State private var selected: CustomerPin?
    var pins: [CustomerPin] { store.db.customers.flatMap { c in c.visits.compactMap { v in v.location.map { CustomerPin(id: v.id, customerID: c.id, name: c.name, date: v.date, point: $0) } } } }
    var body: some View {
        NavigationStack { VStack(spacing: 0) {
            if pins.isEmpty { Spacer(); Label("Chưa có vị trí đã lưu", systemImage: "map"); Spacer() } else {
                Map(coordinateRegion: $region, annotationItems: pins) { pin in MapAnnotation(coordinate: pin.coordinate) { Button { selected = pin } label: { Image(systemName: "mappin.circle.fill").font(.title).foregroundStyle(.teal).background(.white, in: Circle()) } } }
                if let selected { VStack(alignment: .leading, spacing: 10) { Text(selected.name).font(.headline); Text(dateText(selected.date)).font(.caption).foregroundStyle(.secondary); HStack { Button("Xem lịch sử") { store.route = selected.customerID; dismiss() }; Spacer(); Button("Chỉ đường") { Maps.open(selected.point) } } }.padding() }
            }
        }.navigationTitle("Địa điểm đã làm việc").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Quay lại") { dismiss() } } } } .onAppear { if let first = pins.first { region.center = first.coordinate; selected = first } }
    }
}
