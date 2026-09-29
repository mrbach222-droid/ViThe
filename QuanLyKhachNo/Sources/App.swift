import SwiftUI
import LocalAuthentication

@main struct KhachNoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = Store()
    @StateObject private var drive = DriveSync()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("faceLock") private var faceLock = false
    @State private var authenticating = false
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store).environmentObject(drive).tint(.teal).environment(\.locale, vnLocale)
                .overlay { if store.isLocked { lockScreen } }
                .onAppear {
                    delegate.onOpen = { store.route = $0 }
                    if let id = delegate.pending { store.route = id; delegate.pending = nil }
                    if faceLock { store.isLocked = true; unlock() }
                    store.reschedule()
                }
                .onChange(of: scenePhase) { phase in
                    if phase == .background && faceLock { store.isLocked = true }
                    if phase == .active { store.reschedule(); if store.isLocked { unlock() }; if drive.connected { Task { await drive.sync(store) } } }
                }
        }
    }
    private var lockScreen: some View {
        ZStack { Color(.systemBackground).ignoresSafeArea(); VStack(spacing: 20) { Image("Logo").resizable().scaledToFit().frame(width: 140, height: 140); Text("Quản Lý Khách Nợ").font(.title2.bold()); Button("Mở khóa") { unlock() }.buttonStyle(.borderedProminent) } }
    }
    private func unlock() {
        guard !authenticating else { return }; authenticating = true
        let context = LAContext()
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Mở hồ sơ khách hàng") { success, _ in DispatchQueue.main.async { authenticating = false; if success { store.isLocked = false } } }
    }
}

extension CustomerStatus {
    var color: Color { switch self { case .follow: return .blue; case .avoid: return .red; case .difficulty: return .orange; case .promise: return .green } }
}
struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var drive: DriveSync
    @State private var path: [UUID] = []
    @State private var query = ""
    @State private var filter = "Tất cả"
    @State private var add = false
    @State private var settings = false
    @State private var map = false
    @State private var share: ShareFile?
    @State private var syncTask: Task<Void, Never>?
    var filtered: [Customer] {
        Logic.sorted(store.db.customers.filter { c in
            let match = query.isEmpty || Logic.normalized(c.code + " " + c.name + " " + c.phone + " " + c.address).contains(Logic.normalized(query))
            let state = filter == "Tất cả" || (filter == "Có hẹn" && c.nextAppointment != nil) || (filter == "Ưu tiên gặp" && c.priority) || c.status.rawValue == filter
            return match && state
        })
    }
    private var navigation: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image("Logo").resizable().scaledToFit().frame(width: 46, height: 46).clipShape(Circle())
                    VStack(alignment: .leading, spacing: 2) { Text("QUẢN LÝ KHÁCH NỢ").font(.headline); Text("\(store.db.customers.count) khách • Nhật ký thực địa").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Button { settings = true } label: { Image(systemName: "gearshape").font(.title3) }.accessibilityLabel("Cài đặt")
                }.padding(.horizontal).padding(.vertical, 10)
                HStack { Image(systemName: "magnifyingglass").foregroundStyle(.secondary); TextField("Tìm mã, tên, số điện thoại…", text: $query).textInputAutocapitalization(.never); if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") } } }.padding(10).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12)).padding(.horizontal)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(["Tất cả", "Có hẹn", "Ưu tiên gặp"] + CustomerStatus.allCases.map(\.rawValue), id: \.self) { value in Button { filter = value } label: { Text(value).font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 8).background(filter == value ? Color.teal : Color(.secondarySystemBackground), in: Capsule()).foregroundStyle(filter == value ? .white : .primary) } } }.padding(.horizontal).padding(.vertical, 10)
                }
                HStack { Text("MÃ KH").frame(width: 73, alignment: .leading); Text("TÊN KH").frame(maxWidth: .infinity, alignment: .leading); Text("TÌNH TRẠNG").frame(width: 112, alignment: .leading) }.font(.caption2.bold()).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 8).background(Color(.secondarySystemBackground))
                if filtered.isEmpty {
                    Spacer(); VStack(spacing: 14) { Image(systemName: "person.crop.rectangle.stack").font(.system(size: 46)).foregroundStyle(.teal); Text(store.db.customers.isEmpty ? "Bắt đầu từ khách hàng đầu tiên" : "Không có khách phù hợp").font(.headline); Text("Ảnh, vị trí, nội dung và lịch hẹn\nđược lưu cùng từng hồ sơ.").multilineTextAlignment(.center).foregroundStyle(.secondary).font(.subheadline); if store.db.customers.isEmpty { Button("＋ Thêm khách hàng") { add = true }.buttonStyle(.borderedProminent) } }; Spacer()
                } else {
                    List { ForEach(filtered) { c in
                        Button { path.append(c.id) } label: { CustomerRow(customer: c) }.accessibilityIdentifier("customer-" + c.code).buttonStyle(.plain).listRowInsets(EdgeInsets(top: 9, leading: 16, bottom: 9, trailing: 16))
                    } }.listStyle(.plain).scrollDismissesKeyboard(.interactively)
                }
                HStack {
                    Button { map = true } label: { Label("Bản đồ", systemImage: "map") }
                    Spacer()
                    Menu { Button("Xuất danh sách đang lọc (\(filtered.count))") { export(filtered) }; Button("Xuất toàn bộ khách (\(store.db.customers.count))") { export(store.db.customers) } } label: { Label("Excel", systemImage: "tablecells") }
                    Spacer()
                    Button { add = true } label: { Label("Thêm khách", systemImage: "plus.circle.fill") }.fontWeight(.semibold).accessibilityIdentifier("add-customer")
                }.font(.subheadline).padding().background(.bar)
            }
            .navigationTitle("Quay lại").toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { id in CustomerDetail(id: id) }
        }
    }
    var body: some View {
        navigation
        .disabled(drive.busy || !store.ready)
        .overlay(alignment: .top) { if drive.busy { HStack { ProgressView(); Text(drive.status).font(.caption) }.padding().background(.regularMaterial, in: Capsule()).padding(.top, 4) } }
        .sheet(isPresented: $add) { CustomerEditor(customer: Customer(), isNew: true) }
        .sheet(isPresented: $settings) { SettingsView() }
        .sheet(isPresented: $map) { AllLocationsView() }
        .sheet(item: $share) { ShareSheet(items: [$0.url]) }
        .onReceive(store.$db.dropFirst()) { _ in
            guard drive.connected, !drive.busy else { return }
            syncTask?.cancel(); syncTask = Task { try? await Task.sleep(nanoseconds: 2_000_000_000); guard !Task.isCancelled else { return }; await drive.sync(store) }
        }
        .onChange(of: drive.connected) { connected in if connected { Task { await drive.sync(store) } } }
        .onChange(of: store.route) { id in
            guard let id else { return }
            add = false; settings = false; map = false; share = nil
            if store.customer(id) != nil { path = [id] } else { store.error = "Chưa tìm thấy hồ sơ trên máy. Hãy đồng bộ hoặc khôi phục dữ liệu." }
            store.route = nil
        }
        .alert("Thông báo", isPresented: Binding(get: { store.error != nil || drive.error != nil }, set: { if !$0 { store.error = nil; drive.error = nil } })) { Button("Đóng", role: .cancel) { store.error = nil; drive.error = nil } } message: { Text(store.error ?? drive.error ?? "") }
    }
    private func export(_ customers: [Customer]) {
        do { let url = FileManager.default.temporaryDirectory.appendingPathComponent("KhachHang-\(Int(Date().timeIntervalSince1970)).xlsx"); try ExcelExport.make(customers).write(to: url); share = ShareFile(url: url) } catch { store.error = error.localizedDescription }
    }
}
struct CustomerRow: View {
    let customer: Customer
    var body: some View {
        HStack(spacing: 8) {
            Text(customer.code).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1).frame(width: 65, alignment: .leading)
            HStack(spacing: 3) { if customer.priority { Image(systemName: "star.fill").font(.system(size: 9)).foregroundStyle(.orange) }; Text(customer.name).font(.system(size: 14, weight: .semibold)).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(customer.status.short).font(.system(size: 10, weight: .semibold)).foregroundStyle(customer.status.color)
                if let a = customer.nextAppointment { Text(Calendar.current.isDateInToday(a.date) ? "Hẹn hôm nay" : a.date < Calendar.current.startOfDay(for: Date()) ? "Quá hẹn" : a.date.formatted(.dateTime.day().month().locale(vnLocale))).font(.system(size: 9)).foregroundStyle(a.date < Calendar.current.startOfDay(for: Date()) ? .red : .secondary) }
            }.frame(width: 112, alignment: .leading)
        }.frame(minHeight: 28).contentShape(Rectangle())
    }
}
