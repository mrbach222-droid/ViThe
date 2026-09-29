import SwiftUI
import PhotosUI

struct CustomerDetail: View {
    let id: UUID
    @EnvironmentObject var store: Store
    @EnvironmentObject var drive: DriveSync
    @State private var edit = false
    @State private var visit = false
    @State private var appointment = false
    @State private var editAppointment: Appointment?
    @State private var selectedPhoto: PhotoRef?
    @State private var completing: Appointment?
    @State private var completionNote = ""
    @State private var paidAmount = ""
    @State private var cancelAppointment: Appointment?
    @State private var sharedVisit: Visit?
    @Environment(\.dismiss) private var dismiss
    var customer: Customer? { store.customer(id) }
    var body: some View {
        Group {
            if let c = customer {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack { Text(c.code).font(.caption.monospaced()).foregroundStyle(.secondary); Spacer(); if c.priority { Label("Ưu tiên gặp", systemImage: "star.fill").font(.caption).foregroundStyle(.orange) } }
                            Text(c.name).font(.title2.bold()).textSelection(.enabled)
                            Text(c.status.rawValue).font(.subheadline.weight(.medium)).foregroundStyle(c.status.color)
                            if !c.phone.isEmpty { Text(c.phone).textSelection(.enabled) }
                            if !c.address.isEmpty { Label(c.address, systemImage: "mappin.and.ellipse").font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled) }
                        }.padding(.vertical, 4)
                        HStack { Button { visit = true } label: { Label("Ghi nhận", systemImage: "square.and.pencil") }.accessibilityIdentifier("add-visit"); Spacer(); Button { appointment = true } label: { Label("Đặt hẹn", systemImage: "bell.badge") } }.buttonStyle(.borderless)
                    }
                    if !c.appointments.filter({ !$0.done }).isEmpty {
                        Section("Lịch hẹn đang theo dõi") { ForEach(c.appointments.filter { !$0.done }.sorted { $0.date < $1.date }) { a in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack { Label(a.kind.rawValue, systemImage: a.kind == .payment ? "banknote" : "phone").font(.headline); Spacer(); if a.date < Date() { Text("Đến / quá hẹn").font(.caption).foregroundStyle(.red) } }
                                Text(dateText(a.date)).font(.subheadline)
                                if a.amount > 0 { Text(moneyText(a.amount)).fontWeight(.semibold) }
                                if !a.note.isEmpty { Text(a.note).font(.subheadline).foregroundStyle(.secondary) }
                                HStack { Button("Hoàn tất") { completionNote = ""; paidAmount = a.amount > 0 ? String(Int(a.amount)) : ""; completing = a }; Spacer(); Button("Dời / sửa hẹn") { editAppointment = a }; Spacer(); Button("Hủy", role: .destructive) { cancelAppointment = a } }.font(.caption).buttonStyle(.borderless)
                            }.padding(.vertical, 4)
                        } }
                    }
                    Section("Lịch sử tác động • \(c.visits.count)") {
                        if c.visits.isEmpty { Text("Chưa có lần làm việc nào. Bấm Ghi nhận để thêm.").foregroundStyle(.secondary) }
                        ForEach(c.visits.sorted { $0.date > $1.date }) { v in
                            VStack(alignment: .leading, spacing: 12) {
                                HStack { Image(systemName: "clock").foregroundStyle(.teal); Text(dateText(v.date)).font(.caption.weight(.semibold)); Spacer() }
                                Text(v.outcome).font(.headline)
                                if !v.note.isEmpty { Text(v.note).font(.body).textSelection(.enabled) }
                                if !v.photos.isEmpty { ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(v.photos) { p in Button { selectedPhoto = p } label: { Group { if let image = store.image(p) { Image(uiImage: image).resizable().scaledToFill() } else { Image(systemName: "photo").resizable().scaledToFit().padding(30).foregroundStyle(.secondary) } }.frame(width: 108, height: 108).clipped().clipShape(RoundedRectangle(cornerRadius: 10)) }.buttonStyle(.plain) } } } }
                                if let p = v.location { LocationCard(point: p) }
                                Button { sharedVisit = v } label: { Label("Chia sẻ báo cáo", systemImage: "square.and.arrow.up") }.font(.caption).buttonStyle(.borderless)
                            }.padding(.vertical, 8)
                        }
                    }
                }.listStyle(.insetGrouped)
            } else { Text("Không tìm thấy khách hàng"); Button("Quay lại") { dismiss() } }
        }
        .navigationTitle("Lịch sử khách hàng").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
        .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Sửa") { edit = true }.disabled(customer == nil) } }
        .sheet(isPresented: $edit) { if let c = customer { CustomerEditor(customer: c, isNew: false) } }
        .sheet(isPresented: $visit) { VisitEditor(customerID: id) }
        .sheet(isPresented: $appointment) { AppointmentEditor(customerID: id, value: Appointment(), isNew: true) }
        .sheet(item: $editAppointment) { AppointmentEditor(customerID: id, value: $0, isNew: false) }
        .sheet(item: $sharedVisit) { v in
            ShareSheet(items: reportItems(v))
        }
        .sheet(item: $selectedPhoto) { PhotoViewer(photo: $0) }
        .sheet(item: $completing) { a in
            NavigationStack { Form {
                Section(a.kind.rawValue) { if a.kind == .payment { TextField("Số tiền thực nhận (VND)", text: $paidAmount).keyboardType(.numberPad) }; TextField("Kết quả thực tế", text: $completionNote, axis: .vertical).lineLimit(3...8) }
                Button("Lưu kết quả và ngừng nhắc") { complete(a) }.disabled(completionNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (a.kind == .payment && (Double(paidAmount) ?? -1) < 0))
            }.navigationTitle("Hoàn tất lịch hẹn").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Quay lại") { completing = nil } } } }.interactiveDismissDisabled()
        }
        .confirmationDialog("Hủy lịch hẹn này?", isPresented: Binding(get: { cancelAppointment != nil }, set: { if !$0 { cancelAppointment = nil } }), titleVisibility: .visible) { Button("Hủy lịch hẹn", role: .destructive) { if let a = cancelAppointment, var c = customer, let i = c.appointments.firstIndex(where: { $0.id == a.id }) { c.appointments[i].done = true; c.appointments[i].updatedAt = Date(); c.visits.append(Visit(outcome: "Hủy lịch hẹn", note: "\(a.kind.rawValue) • \(dateText(a.date))", location: nil)); _ = store.save(c) }; cancelAppointment = nil }; Button("Quay lại", role: .cancel) { cancelAppointment = nil } }
    }
    func reportItems(_ v: Visit) -> [Any] {
        guard let c = customer else { return [] }
        var text = "\(c.code) • \(c.name)\n\(c.address)\n\(dateText(v.date))\n\(v.outcome)\n\(v.note)"
        if let p = v.location { text += "\nhttps://www.google.com/maps/search/?api=1&query=\(p.latitude),\(p.longitude)" }
        return [text] + v.photos.compactMap { store.image($0, full: true) ?? store.image($0) }.map { $0 as Any }
    }
    func complete(_ a: Appointment) {
        guard var c = customer, let i = c.appointments.firstIndex(where: { $0.id == a.id }) else { return }
        c.appointments[i].done = true; c.appointments[i].updatedAt = Date()
        let amount = a.kind == .payment ? "Số tiền thực nhận: \(moneyText(Double(paidAmount) ?? 0)). " : ""
        c.visits.append(Visit(outcome: "Hoàn tất: \(a.kind.rawValue)", note: amount + completionNote, location: nil))
        if c.status == .promise && c.nextAppointment == nil { c.status = .follow }
        if store.save(c) { completing = nil }
    }
}
struct CustomerEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var customer: Customer
    let isNew: Bool
    @State private var exit = false
    @State private var error: String?
    var valid: Bool { !customer.code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !customer.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var body: some View {
        NavigationStack { Form {
            Section("Thông tin khách hàng") { TextField("Mã KH *", text: $customer.code).accessibilityIdentifier("customer-code").textInputAutocapitalization(.characters); TextField("Tên khách hàng *", text: $customer.name).accessibilityIdentifier("customer-name"); TextField("Số điện thoại", text: $customer.phone).keyboardType(.phonePad); TextField("Địa chỉ hồ sơ", text: $customer.address, axis: .vertical).lineLimit(2...4) }
            Section { Picker("Tình trạng", selection: $customer.status) { ForEach(CustomerStatus.allCases) { Text($0.rawValue).tag($0) } }; Toggle("Ưu tiên gặp", isOn: $customer.priority) }
        }.navigationTitle(isNew ? "Thêm khách hàng" : "Sửa khách hàng").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Quay lại") { exit = true } }; ToolbarItem(placement: .confirmationAction) { Button("Lưu") { save() }.accessibilityIdentifier("save-customer").disabled(!valid) } }
        }.interactiveDismissDisabled()
            .confirmationDialog("Lưu thông tin trước khi quay lại?", isPresented: $exit, titleVisibility: .visible) { Button("Lưu và quay lại") { save() }.disabled(!valid); Button("Bỏ thay đổi", role: .destructive) { dismiss() }; Button("Tiếp tục nhập", role: .cancel) {} }
            .alert("Chưa lưu được", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("Đóng", role: .cancel) {} } message: { Text(error ?? "") }
    }
    func save() {
        customer.code = customer.code.trimmingCharacters(in: .whitespacesAndNewlines); customer.name = customer.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !isNew, let old = store.customer(customer.id) {
            customer.visits = old.visits; customer.appointments = old.appointments
            if old.status != customer.status { customer.visits.append(Visit(outcome: "Đổi tình trạng", note: "\(old.status.rawValue) → \(customer.status.rawValue)", location: nil)) }
        }
        if store.save(customer) { dismiss() } else { error = store.error; store.error = nil }
    }
}
struct VisitEditor: View {
    let customerID: UUID
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @StateObject private var location = LocationService()
    @State private var outcome = "Gặp khách"
    @State private var note = ""
    @State private var photos: [PhotoRef] = []
    @State private var picks: [PhotosPickerItem] = []
    @State private var camera = false
    @State private var exit = false
    @State private var loadingPhotos = false
    @State private var error: String?
    @State private var createAppointment = false
    @State private var appointment = Appointment()
    let outcomes = ["Gặp khách", "Gặp người nhà", "Vắng nhà", "Sai địa chỉ", "Gọi điện", "Khác"]
    var body: some View {
        NavigationStack { Form {
            Section("Nội dung thực tế") { Picker("Kết quả", selection: $outcome) { ForEach(outcomes, id: \.self) { Text($0) } }; TextEditor(text: $note).frame(minHeight: 110).accessibilityIdentifier("visit-note") }
            Section("Vị trí của lần làm việc này") {
                Button { location.locate() } label: { Label(location.loading ? "Đang định vị…" : location.point == nil ? "Lấy vị trí hiện tại" : "Lấy lại vị trí", systemImage: "location.fill") }.disabled(location.loading)
                Text(location.message).font(.caption).foregroundStyle(.secondary)
                if let point = location.point { LocationCard(point: point) }
            }
            Section("Ảnh địa điểm • tối đa 12 ảnh / lần") {
                HStack { if UIImagePickerController.isSourceTypeAvailable(.camera) { Button { camera = true } label: { Label("Chụp ảnh", systemImage: "camera") }.disabled(photos.count >= 12) }; Spacer(); PhotosPicker(selection: $picks, maxSelectionCount: max(1, 12 - photos.count), matching: .images) { Label("Chọn ảnh", systemImage: "photo.on.rectangle") }.disabled(photos.count >= 12) }.buttonStyle(.borderless)
                if loadingPhotos { ProgressView("Đang xử lý ảnh…") }
                if !photos.isEmpty { ScrollView(.horizontal) { HStack { ForEach(photos) { p in VStack { if let image = store.image(p) { Image(uiImage: image).resizable().scaledToFill().frame(width: 80, height: 80).clipped().clipShape(RoundedRectangle(cornerRadius: 8)) }; Button("Bỏ ảnh", role: .destructive) { remove(p) }.font(.caption) } } } } }
            }
            Section { Toggle("Đặt lịch hẹn sau lần làm việc", isOn: $createAppointment); if createAppointment { AppointmentFields(value: $appointment) } }
        }.navigationTitle("Ghi nhận làm việc").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Quay lại") { exit = true } }; ToolbarItem(placement: .confirmationAction) { Button("Lưu") { save() }.accessibilityIdentifier("save-visit").disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || loadingPhotos || (createAppointment && appointment.date <= Date())) } }
        }.interactiveDismissDisabled()
        .sheet(isPresented: $camera) { CameraPicker { image in append(image) } }
        .onChange(of: picks) { items in Task { loadingPhotos = true; defer { loadingPhotos = false }; for item in items { do { guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { throw AppError.message("Không đọc được ảnh đã chọn.") }; append(image) } catch { self.error = error.localizedDescription } }; picks = [] } }
        .confirmationDialog("Lưu nội dung trước khi quay lại?", isPresented: $exit, titleVisibility: .visible) { Button("Lưu và quay lại") { save() }.disabled(note.isEmpty || loadingPhotos || (createAppointment && appointment.date <= Date())); Button("Bỏ thay đổi", role: .destructive) { for p in photos { try? FileManager.default.removeItem(at: store.photos.appendingPathComponent(p.filename)); try? FileManager.default.removeItem(at: store.photos.appendingPathComponent(p.thumbname)) }; dismiss() }; Button("Tiếp tục nhập", role: .cancel) {} }
        .alert("Thông báo", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("Đóng", role: .cancel) {} } message: { Text(error ?? "") }
    }
    func append(_ image: UIImage) { guard photos.count < 12 else { return }; do { photos.append(try store.storeImage(image)) } catch { self.error = error.localizedDescription } }
    func remove(_ photo: PhotoRef) { photos.removeAll { $0.id == photo.id }; try? FileManager.default.removeItem(at: store.photos.appendingPathComponent(photo.filename)); try? FileManager.default.removeItem(at: store.photos.appendingPathComponent(photo.thumbname)) }
    func save() {
        guard var c = store.customer(customerID) else { return }
        c.visits.append(Visit(outcome: outcome, note: note.trimmingCharacters(in: .whitespacesAndNewlines), location: location.point, photos: photos))
        if createAppointment { c.appointments.append(appointment); if appointment.kind == .payment { c.status = .promise } }
        if store.save(c) { if createAppointment { Task { await store.requestNotifications() } }; dismiss() } else { error = store.error; store.error = nil }
    }
}
struct AppointmentFields: View {
    @Binding var value: Appointment
    var body: some View {
        Picker("Loại hẹn", selection: $value.kind) { ForEach(AppointmentKind.allCases) { Text($0.rawValue).tag($0) } }
        DatePicker("Ngày giờ", selection: $value.date, in: Date()..., displayedComponents: [.date, .hourAndMinute])
        if value.kind == .payment { TextField("Số tiền hứa thanh toán", value: $value.amount, format: .number).keyboardType(.decimalPad) }
        TextField("Ghi chú lịch hẹn", text: $value.note, axis: .vertical).lineLimit(2...4)
    }
}
struct AppointmentEditor: View {
    let customerID: UUID
    @State var value: Appointment
    let isNew: Bool
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var exit = false
    @State private var error: String?
    var body: some View {
        NavigationStack { Form { AppointmentFields(value: $value); Text("Nhắc trước một ngày và đúng ngày theo Cài đặt. Hoàn tất hoặc hủy lịch sẽ ngừng nhắc.").font(.caption).foregroundStyle(.secondary) }.navigationTitle(isNew ? "Đặt lịch hẹn" : "Dời / sửa lịch hẹn").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Quay lại") { exit = true } }; ToolbarItem(placement: .confirmationAction) { Button("Lưu") { save() }.disabled(value.date <= Date() || value.amount < 0) } } }.interactiveDismissDisabled()
            .confirmationDialog("Lưu lịch hẹn trước khi quay lại?", isPresented: $exit, titleVisibility: .visible) { Button("Lưu và quay lại") { save() }.disabled(value.date <= Date() || value.amount < 0); Button("Bỏ thay đổi", role: .destructive) { dismiss() }; Button("Tiếp tục nhập", role: .cancel) {} }
            .alert("Chưa lưu được", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("Đóng", role: .cancel) {} } message: { Text(error ?? "") }
    }
    func save() {
        guard var c = store.customer(customerID) else { return }
        value.updatedAt = Date()
        if let i = c.appointments.firstIndex(where: { $0.id == value.id }) { c.appointments[i] = value } else { c.appointments.append(value) }
        if value.kind == .payment { c.status = .promise }
        c.visits.append(Visit(outcome: isNew ? "Đặt lịch hẹn" : "Dời / sửa lịch hẹn", note: "\(value.kind.rawValue) • \(dateText(value.date))\(value.amount > 0 ? " • " + moneyText(value.amount) : "")\n\(value.note)", location: nil))
        if store.save(c) { Task { await store.requestNotifications() }; dismiss() } else { error = store.error; store.error = nil }
    }
}
struct PhotoViewer: View {
    let photo: PhotoRef
    @EnvironmentObject var store: Store
    @EnvironmentObject var drive: DriveSync
    @Environment(\.dismiss) var dismiss
    @State private var image: UIImage?
    @State private var loading = true
    var body: some View {
        NavigationStack { ZStack { Color.black.ignoresSafeArea(); if let image { Image(uiImage: image).resizable().scaledToFit() }; if loading { ProgressView().tint(.white) } }.navigationTitle("Ảnh địa điểm").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Quay lại") { dismiss() } } } }.task { image = store.image(photo); image = await drive.loadPhoto(photo, store: store); loading = false }
    }
}
