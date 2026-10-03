import SwiftUI
import UIKit
import PhotosUI
import PDFKit
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreLocation
import UserNotifications
import UniformTypeIdentifiers

@main
struct BachToolsApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct MoneyEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var amount: Double
    var isIncome: Bool
    var category: String
    var date: Date = .now
}

struct SubscriptionItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var price: Double
    var cycle: BillingCycle
    var nextBilling: Date
    var remind: Bool = true

    enum BillingCycle: String, Codable, CaseIterable, Identifiable {
        case monthly = "Hàng tháng"
        case yearly = "Hàng năm"
        var id: String { rawValue }
        var monthlyEquivalentDivisor: Double { self == .monthly ? 1 : 12 }
    }
}

struct DocumentItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var expiry: Date
    var note: String
    var remind: Bool = true
}

struct ParkingRecord: Codable, Hashable {
    var savedAt: Date
    var latitude: Double
    var longitude: Double
    var note: String
}

struct CountdownItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var date: Date
}

struct QuickNote: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String
    var createdAt: Date = .now
}

struct PersistedState: Codable {
    var money: [MoneyEntry] = []
    var subscriptions: [SubscriptionItem] = []
    var documents: [DocumentItem] = []
    var parking: ParkingRecord? = nil
    var countdowns: [CountdownItem] = []
    var notes: [QuickNote] = []
}

@MainActor
final class AppStore: ObservableObject {
    @Published var state = PersistedState() { didSet { save() } }

    init() { load() }

    var monthExpense: Double {
        let cal = Calendar.current
        return state.money.filter { !$0.isIncome && cal.isDate($0.date, equalTo: .now, toGranularity: .month) }.reduce(0) { $0 + $1.amount }
    }

    var monthIncome: Double {
        let cal = Calendar.current
        return state.money.filter { $0.isIncome && cal.isDate($0.date, equalTo: .now, toGranularity: .month) }.reduce(0) { $0 + $1.amount }
    }

    var subscriptionMonthly: Double {
        state.subscriptions.reduce(0) { $0 + ($1.price / $1.cycle.monthlyEquivalentDivisor) }
    }

    func addMoney(_ item: MoneyEntry) { state.money.insert(item, at: 0) }
    func deleteMoney(at offsets: IndexSet) { state.money.remove(atOffsets: offsets) }

    func addSubscription(_ item: SubscriptionItem) {
        state.subscriptions.append(item)
        scheduleSubscription(item)
    }

    func deleteSubscription(at offsets: IndexSet) {
        let items = offsets.map { state.subscriptions[$0] }
        for item in items { removeNotifications(prefix: "sub.\(item.id.uuidString)") }
        state.subscriptions.remove(atOffsets: offsets)
    }

    func addDocument(_ item: DocumentItem) {
        state.documents.append(item)
        scheduleDocument(item)
    }

    func deleteDocument(at offsets: IndexSet) {
        let items = offsets.map { state.documents[$0] }
        for item in items { removeNotifications(prefix: "doc.\(item.id.uuidString)") }
        state.documents.remove(atOffsets: offsets)
    }

    func addCountdown(_ item: CountdownItem) { state.countdowns.append(item) }
    func deleteCountdown(at offsets: IndexSet) { state.countdowns.remove(atOffsets: offsets) }
    func addNote(_ text: String) { state.notes.insert(QuickNote(text: text), at: 0) }
    func deleteNote(at offsets: IndexSet) { state.notes.remove(atOffsets: offsets) }

    func requestNotificationPermission() async -> Bool {
        do { return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) }
        catch { return false }
    }

    private func scheduleSubscription(_ item: SubscriptionItem) {
        guard item.remind else { return }
        Task {
            _ = await requestNotificationPermission()
            for days in [7, 3, 1] {
                guard let date = Calendar.current.date(byAdding: .day, value: -days, to: item.nextBilling), date > .now else { continue }
                let content = UNMutableNotificationContent()
                content.title = "Sắp gia hạn \(item.name)"
                content.body = "Còn \(days) ngày · \(Money.f(item.price)) / \(item.cycle.rawValue.lowercased())"
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: Calendar.current.dateComponents([.year,.month,.day,.hour,.minute], from: date.setting(hour: 9, minute: 0)),
                    repeats: false
                )
                try? await UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: "sub.\(item.id.uuidString).\(days)", content: content, trigger: trigger)
                )
            }
        }
    }

    private func scheduleDocument(_ item: DocumentItem) {
        guard item.remind else { return }
        Task {
            _ = await requestNotificationPermission()
            for days in [30, 7, 1] {
                guard let date = Calendar.current.date(byAdding: .day, value: -days, to: item.expiry), date > .now else { continue }
                let content = UNMutableNotificationContent()
                content.title = "\(item.name) sắp hết hạn"
                content.body = "Còn \(days) ngày · hạn \(DateFmt.day.string(from: item.expiry))"
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: Calendar.current.dateComponents([.year,.month,.day,.hour,.minute], from: date.setting(hour: 9, minute: 0)),
                    repeats: false
                )
                try? await UNUserNotificationCenter.current().add(
                    UNNotificationRequest(identifier: "doc.\(item.id.uuidString).\(days)", content: content, trigger: trigger)
                )
            }
        }
    }

    private func removeNotifications(prefix: String) {
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    private func stateURL() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("BachToolsData.json")
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(state)
            try data.write(to: stateURL(), options: .atomic)
        } catch { }
    }

    private func load() {
        do {
            let data = try Data(contentsOf: stateURL())
            state = try JSONDecoder().decode(PersistedState.self, from: data)
        } catch {
            state = PersistedState()
        }
    }

    func exportBackup() -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("BachTools-Backup-\(Int(Date().timeIntervalSince1970)).json")
        guard let data = try? JSONEncoder().encode(state) else { return nil }
        try? data.write(to: url, options: .atomic)
        return url
    }
}

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @State private var query = ""
    @State private var shareItems: [Any] = []
    @State private var showShare = false

    private let tools: [ToolItem] = [
        .init(title: "Thu chi", subtitle: "Tiền vào · tiền ra", icon: "banknote.fill", destination: .money),
        .init(title: "Subscription", subtitle: "Chống quên gia hạn", icon: "repeat.circle.fill", destination: .subscriptions),
        .init(title: "Giấy tờ", subtitle: "Nhắc hạn tự động", icon: "doc.text.fill", destination: .documents),
        .init(title: "Đỗ xe", subtitle: "Lưu GPS · chỉ đường", icon: "car.fill", destination: .parking),
        .init(title: "QR nhanh", subtitle: "Text · link · Wi‑Fi", icon: "qrcode", destination: .qr),
        .init(title: "Nén ảnh", subtitle: "Giảm dung lượng ảnh", icon: "photo.stack.fill", destination: .image),
        .init(title: "PDF", subtitle: "Ảnh → PDF · gộp PDF", icon: "doc.richtext.fill", destination: .pdf),
        .init(title: "Đếm ngày", subtitle: "Sự kiện quan trọng", icon: "calendar.badge.clock", destination: .countdown),
        .init(title: "Ghi chú", subtitle: "Note siêu nhanh", icon: "note.text", destination: .notes)
    ]

    var filtered: [ToolItem] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return tools }
        return tools.filter { ($0.title + " " + $0.subtitle).localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        hero
                        SearchField(text: $query)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(filtered) { tool in
                                NavigationLink(value: tool.destination) {
                                    ToolCard(tool: tool)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        dataCard
                        Spacer(minLength: 30)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
            }
            .navigationTitle("Bách Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if let url = store.exportBackup() {
                            shareItems = [url]
                            showShare = true
                        }
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
            .navigationDestination(for: ToolDestination.self) { d in
                destination(d)
            }
            .sheet(isPresented: $showShare) {
                ShareSheet(items: shareItems)
            }
        }
        .tint(.white)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("9 tiện ích trong 1 app")
                        .font(.headline)
                    Text("Offline trước · riêng tư · không subscription")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "wrench.and.screwdriver.fill")
                    .font(.system(size: 28, weight: .semibold))
            }
            HStack(spacing: 10) {
                StatPill(title: "Chi tháng", value: Money.f(store.monthExpense))
                StatPill(title: "Gói/tháng", value: Money.f(store.subscriptionMonthly))
            }
        }
        .glassCard()
    }

    private var dataCard: some View {
        HStack {
            Image(systemName: "externaldrive.fill")
            VStack(alignment: .leading, spacing: 3) {
                Text("Dữ liệu nằm trên máy")
                    .font(.subheadline.bold())
                Text("Bấm biểu tượng chia sẻ phía trên để sao lưu JSON.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .glassCard()
    }

    @ViewBuilder
    private func destination(_ d: ToolDestination) -> some View {
        switch d {
        case .money: MoneyView()
        case .subscriptions: SubscriptionView()
        case .documents: DocumentView()
        case .parking: ParkingView()
        case .qr: QRView()
        case .image: ImageCompressorView()
        case .pdf: PDFToolsView()
        case .countdown: CountdownView()
        case .notes: NotesView()
        }
    }
}

enum ToolDestination: String, Hashable {
    case money, subscriptions, documents, parking, qr, image, pdf, countdown, notes
}

struct ToolItem: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let icon: String
    let destination: ToolDestination
}

struct AmbientBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.03, green: 0.08, blue: 0.12),
                Color(red: 0.08, green: 0.16, blue: 0.18),
                Color(red: 0.08, green: 0.06, blue: 0.15)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            Circle()
                .fill(.cyan.opacity(0.16))
                .frame(width: 230)
                .blur(radius: 70)
                .offset(x: 80, y: -80)
        }
        .overlay(alignment: .bottomLeading) {
            Circle()
                .fill(.purple.opacity(0.13))
                .frame(width: 260)
                .blur(radius: 90)
                .offset(x: -90, y: 90)
        }
    }
}

struct ToolCard: View {
    let tool: ToolItem

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: tool.icon)
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 38, height: 38)
                .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Spacer(minLength: 0)
            Text(tool.title)
                .font(.headline)
                .foregroundStyle(.white)
            Text(tool.subtitle)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.62))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .leading)
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
    }
}

struct SearchField: View {
    @Binding var text: String

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Tìm tiện ích…", text: $text)
                .textInputAutocapitalization(.never)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct StatPill: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
    }
}

extension View {
    func glassCard() -> some View {
        self
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(.white.opacity(0.10), lineWidth: 1)
            )
    }
}

struct MoneyView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAdd = false

    var body: some View {
        ZStack {
            AmbientBackground()
            List {
                Section {
                    HStack(spacing: 10) {
                        StatPill(title: "Thu tháng", value: Money.f(store.monthIncome))
                        StatPill(title: "Chi tháng", value: Money.f(store.monthExpense))
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(.init())
                }
                Section("Gần đây") {
                    if store.state.money.isEmpty {
                        EmptyRow(text: "Chưa có giao dịch")
                    }
                    ForEach(store.state.money) { item in
                        HStack {
                            Image(systemName: item.isIncome ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                            VStack(alignment: .leading) {
                                Text(item.title)
                                    .font(.subheadline.bold())
                                Text("\(item.category) · \(DateFmt.day.string(from: item.date))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text((item.isIncome ? "+" : "−") + Money.f(item.amount))
                                .font(.subheadline.bold())
                        }
                    }
                    .onDelete(perform: store.deleteMoney)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Thu chi")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            MoneyForm()
        }
    }
}

struct MoneyForm: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var amount = ""
    @State private var income = false
    @State private var category = "Khác"

    let cats = ["Ăn uống","Di chuyển","Mua sắm","Hóa đơn","Lương","Thưởng","Khác"]

    var body: some View {
        NavigationStack {
            Form {
                Picker("Loại", selection: $income) {
                    Text("Chi").tag(false)
                    Text("Thu").tag(true)
                }
                .pickerStyle(.segmented)
                TextField("Nội dung", text: $title)
                TextField("Số tiền", text: $amount)
                    .keyboardType(.decimalPad)
                Picker("Danh mục", selection: $category) {
                    ForEach(cats, id: \.self) {
                        Text($0).tag($0)
                    }
                }
            }
            .navigationTitle("Thêm giao dịch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        if let v = Money.parse(amount), v > 0 {
                            store.addMoney(
                                .init(
                                    title: title.isEmpty ? category : title,
                                    amount: v,
                                    isIncome: income,
                                    category: category
                                )
                            )
                            dismiss()
                        }
                    }
                    .disabled(Money.parse(amount) == nil)
                }
            }
        }
    }
}

struct SubscriptionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAdd = false

    var body: some View {
        ZStack {
            AmbientBackground()
            List {
                Section {
                    HStack {
                        Text("Ước tính / tháng")
                        Spacer()
                        Text(Money.f(store.subscriptionMonthly))
                            .bold()
                    }
                }
                Section("Các gói") {
                    if store.state.subscriptions.isEmpty {
                        EmptyRow(text: "Chưa thêm gói đăng ký")
                    }
                    ForEach(store.state.subscriptions.sorted { $0.nextBilling < $1.nextBilling }) { item in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.name).bold()
                                Text("Gia hạn \(DateFmt.day.string(from: item.nextBilling)) · \(item.cycle.rawValue)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Money.f(item.price))
                                .font(.subheadline.bold())
                        }
                    }
                    .onDelete { offsets in
                        let sorted = store.state.subscriptions.sorted { $0.nextBilling < $1.nextBilling }
                        let ids = offsets.map { sorted[$0].id }
                        let raw = IndexSet(
                            store.state.subscriptions.enumerated().compactMap {
                                ids.contains($0.element.id) ? $0.offset : nil
                            }
                        )
                        store.deleteSubscription(at: raw)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Subscription")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            SubscriptionForm()
        }
    }
}

struct SubscriptionForm: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var price = ""
    @State private var cycle: SubscriptionItem.BillingCycle = .monthly
    @State private var date = Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now
    @State private var remind = true

    var body: some View {
        NavigationStack {
            Form {
                TextField("Tên gói", text: $name)
                TextField("Giá", text: $price)
                    .keyboardType(.decimalPad)
                Picker("Chu kỳ", selection: $cycle) {
                    ForEach(SubscriptionItem.BillingCycle.allCases) {
                        Text($0.rawValue).tag($0)
                    }
                }
                DatePicker("Ngày gia hạn", selection: $date, displayedComponents: .date)
                Toggle("Nhắc trước 7 / 3 / 1 ngày", isOn: $remind)
            }
            .navigationTitle("Thêm subscription")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        if let v = Money.parse(price), v > 0 {
                            store.addSubscription(
                                .init(
                                    name: name.isEmpty ? "Subscription" : name,
                                    price: v,
                                    cycle: cycle,
                                    nextBilling: date,
                                    remind: remind
                                )
                            )
                            dismiss()
                        }
                    }
                    .disabled(Money.parse(price) == nil)
                }
            }
        }
    }
}

struct DocumentView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAdd = false

    var body: some View {
        ZStack {
            AmbientBackground()
            List {
                Section("Sắp hết hạn") {
                    if store.state.documents.isEmpty {
                        EmptyRow(text: "Chưa thêm giấy tờ")
                    }
                    ForEach(store.state.documents.sorted { $0.expiry < $1.expiry }) { item in
                        let days = Calendar.current.dateComponents(
                            [.day],
                            from: Calendar.current.startOfDay(for: .now),
                            to: Calendar.current.startOfDay(for: item.expiry)
                        ).day ?? 0
                        HStack {
                            Image(systemName: days < 0 ? "exclamationmark.triangle.fill" : "doc.text.fill")
                            VStack(alignment: .leading) {
                                Text(item.name).bold()
                                Text(
                                    item.note.isEmpty
                                    ? "Hạn \(DateFmt.day.string(from: item.expiry))"
                                    : "\(item.note) · \(DateFmt.day.string(from: item.expiry))"
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(days < 0 ? "Quá hạn" : "\(days) ngày")
                                .font(.caption.bold())
                        }
                    }
                    .onDelete { offsets in
                        let sorted = store.state.documents.sorted { $0.expiry < $1.expiry }
                        let ids = offsets.map { sorted[$0].id }
                        let raw = IndexSet(
                            store.state.documents.enumerated().compactMap {
                                ids.contains($0.element.id) ? $0.offset : nil
                            }
                        )
                        store.deleteDocument(at: raw)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Hạn giấy tờ")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            DocumentForm()
        }
    }
}

struct DocumentForm: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var note = ""
    @State private var date = Calendar.current.date(byAdding: .month, value: 6, to: .now) ?? .now
    @State private var remind = true

    var body: some View {
        NavigationStack {
            Form {
                TextField("Tên giấy tờ / việc", text: $name)
                TextField("Ghi chú", text: $note)
                DatePicker("Ngày hết hạn", selection: $date, displayedComponents: .date)
                Toggle("Nhắc trước 30 / 7 / 1 ngày", isOn: $remind)
            }
            .navigationTitle("Thêm giấy tờ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        store.addDocument(
                            .init(
                                name: name.isEmpty ? "Giấy tờ" : name,
                                expiry: date,
                                note: note,
                                remind: remind
                            )
                        )
                        dismiss()
                    }
                }
            }
        }
    }
}

final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var error: String?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func request() {
        manager.requestWhenInUseAuthorization()
        manager.requestLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        DispatchQueue.main.async {
            self.location = locations.last
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.error = error.localizedDescription
        }
    }
}

struct ParkingView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var loc = LocationService()
    @State private var note = ""

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(spacing: 14) {
                    if let p = store.state.parking {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Đã lưu vị trí xe", systemImage: "checkmark.circle.fill")
                                .font(.headline)
                            Text(DateFmt.full.string(from: p.savedAt))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if !p.note.isEmpty {
                                Text(p.note)
                            }
                            Text(String(format: "%.6f, %.6f", p.latitude, p.longitude))
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                            Button { openMap(p) } label: {
                                Label("Chỉ đường tới xe", systemImage: "location.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)

                            Button(role: .destructive) {
                                store.state.parking = nil
                            } label: {
                                Text("Xóa vị trí đã lưu")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                        .glassCard()
                    } else {
                        VStack(spacing: 14) {
                            Image(systemName: "car.side.fill")
                                .font(.system(size: 52))
                            Text("Đang đứng cạnh xe?\nLưu vị trí bằng một chạm.")
                                .multilineTextAlignment(.center)
                                .font(.headline)
                            TextField("Ghi chú: B2 · cột C17…", text: $note)
                                .textFieldStyle(.roundedBorder)
                                .foregroundStyle(.black)
                            Button { loc.request() } label: {
                                Label("Lấy vị trí hiện tại", systemImage: "location.circle.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .glassCard()

                        if let l = loc.location {
                            Button {
                                store.state.parking = .init(
                                    savedAt: .now,
                                    latitude: l.coordinate.latitude,
                                    longitude: l.coordinate.longitude,
                                    note: note
                                )
                            } label: {
                                Label("Lưu chỗ đỗ xe", systemImage: "pin.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        if let e = loc.error {
                            Text(e)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("Đỗ xe")
    }

    private func openMap(_ p: ParkingRecord) {
        if let url = URL(string: "http://maps.apple.com/?daddr=\(p.latitude),\(p.longitude)&dirflg=w") {
            UIApplication.shared.open(url)
        }
    }
}

struct QRView: View {
    @State private var mode = 0
    @State private var text = ""
    @State private var ssid = ""
    @State private var password = ""
    @State private var hidden = false
    @State private var image: UIImage?
    @State private var showShare = false

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Loại", selection: $mode) {
                        Text("Text / Link").tag(0)
                        Text("Wi‑Fi").tag(1)
                    }
                    .pickerStyle(.segmented)

                    VStack(spacing: 12) {
                        if mode == 0 {
                            TextField("Nhập nội dung hoặc link", text: $text)
                                .textFieldStyle(.roundedBorder)
                                .foregroundStyle(.black)
                                .textInputAutocapitalization(.never)
                        } else {
                            TextField("Tên Wi‑Fi (SSID)", text: $ssid)
                                .textFieldStyle(.roundedBorder)
                                .foregroundStyle(.black)
                            SecureField("Mật khẩu", text: $password)
                                .textFieldStyle(.roundedBorder)
                                .foregroundStyle(.black)
                            Toggle("Mạng ẩn", isOn: $hidden)
                        }

                        Button {
                            image = makeQR(payload)
                        } label: {
                            Label("Tạo QR", systemImage: "qrcode")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .glassCard()

                    if let image {
                        VStack(spacing: 12) {
                            Image(uiImage: image)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 280)
                                .padding(14)
                                .background(.white, in: RoundedRectangle(cornerRadius: 20))
                            Button { showShare = true } label: {
                                Label("Chia sẻ QR", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                        .glassCard()
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("QR nhanh")
        .sheet(isPresented: $showShare) {
            if let image {
                ShareSheet(items: [image])
            }
        }
    }

    private var payload: String {
        if mode == 0 { return text }
        let p = password
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ":", with: "\\:")
        let s = ssid
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ":", with: "\\:")
        return "WIFI:T:WPA;S:\(s);P:\(p);H:\(hidden ? "true" : "false");;"
    }

    private func makeQR(_ value: String) -> UIImage? {
        guard !value.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        guard let out = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)) else {
            return nil
        }
        return UIImage(ciImage: out)
    }
}

struct ImageCompressorView: View {
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []
    @State private var quality = 0.72
    @State private var shareURLs: [URL] = []
    @State private var showShare = false
    @State private var status = ""

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Nén JPG")
                            .font(.headline)
                        Text("Chất lượng: \(Int(quality * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Slider(value: $quality, in: 0.2...0.95)
                        PhotosPicker(selection: $pickerItems, maxSelectionCount: 50, matching: .images) {
                            Label("Chọn ảnh", systemImage: "photo.on.rectangle.angled")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        if !images.isEmpty {
                            Text("Đã chọn \(images.count) ảnh")
                                .font(.caption)
                        }

                        Button { compressAndShare() } label: {
                            Label("Nén & chia sẻ", systemImage: "arrow.down.right.and.arrow.up.left")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(images.isEmpty)

                        if !status.isEmpty {
                            Text(status)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .glassCard()

                    Text("Ảnh gốc không bị xóa. File nén được tạo tạm để bạn lưu vào Ảnh, Files, AirDrop hoặc gửi đi.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                }
                .padding(16)
            }
        }
        .navigationTitle("Nén ảnh")
        .onChange(of: pickerItems) { items in
            Task {
                images = await loadImages(items)
                status = "Đã tải \(images.count) ảnh"
            }
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: shareURLs)
        }
    }

    private func compressAndShare() {
        var urls: [URL] = []
        for (i, img) in images.enumerated() {
            guard let data = img.jpegData(compressionQuality: quality) else { continue }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("BachTools-Compressed-\(i + 1).jpg")
            try? data.write(to: url, options: .atomic)
            urls.append(url)
        }
        shareURLs = urls
        status = "Đã tạo \(urls.count) file"
        showShare = !urls.isEmpty
    }
}

struct PDFToolsView: View {
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []
    @State private var showImporter = false
    @State private var shareItems: [Any] = []
    @State private var showShare = false
    @State private var status = ""

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Ảnh → PDF")
                            .font(.headline)
                        PhotosPicker(selection: $pickerItems, maxSelectionCount: 40, matching: .images) {
                            Label("Chọn ảnh", systemImage: "photo.stack")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button { makePDF() } label: {
                            Label("Tạo PDF", systemImage: "doc.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(images.isEmpty)
                    }
                    .glassCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Gộp PDF")
                            .font(.headline)
                        Text("Chọn nhiều file PDF trong Files rồi gộp thành một file.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button { showImporter = true } label: {
                            Label("Chọn PDF để gộp", systemImage: "doc.on.doc.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .glassCard()

                    if !status.isEmpty {
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("PDF Tools")
        .onChange(of: pickerItems) { items in
            Task {
                images = await loadImages(items)
                status = "Đã chọn \(images.count) ảnh"
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                mergePDFs(urls)
            case .failure(let e):
                status = e.localizedDescription
            }
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: shareItems)
        }
    }

    private func makePDF() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("BachTools-Images.pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842))
        do {
            try renderer.writePDF(to: url) { ctx in
                for image in images {
                    ctx.beginPage()
                    let page = ctx.pdfContextBounds.insetBy(dx: 24, dy: 24)
                    let ratio = min(page.width / image.size.width, page.height / image.size.height)
                    let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
                    let rect = CGRect(
                        x: page.midX - size.width / 2,
                        y: page.midY - size.height / 2,
                        width: size.width,
                        height: size.height
                    )
                    image.draw(in: rect)
                }
            }
            shareItems = [url]
            status = "Đã tạo PDF \(images.count) trang"
            showShare = true
        } catch {
            status = error.localizedDescription
        }
    }

    private func mergePDFs(_ urls: [URL]) {
        let output = PDFDocument()
        var index = 0

        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            guard let doc = PDFDocument(url: url) else { continue }
            for pageIndex in 0..<doc.pageCount {
                if let page = doc.page(at: pageIndex) {
                    output.insert(page, at: index)
                    index += 1
                }
            }
        }

        let out = FileManager.default.temporaryDirectory.appendingPathComponent("BachTools-Merged.pdf")
        if output.write(to: out) {
            shareItems = [out]
            status = "Đã gộp \(index) trang"
            showShare = true
        } else {
            status = "Không thể tạo PDF gộp."
        }
    }
}

struct CountdownView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAdd = false

    var body: some View {
        ZStack {
            AmbientBackground()
            List {
                if store.state.countdowns.isEmpty {
                    EmptyRow(text: "Chưa có mốc đếm ngày")
                }
                ForEach(store.state.countdowns.sorted { $0.date < $1.date }) { item in
                    let days = Calendar.current.dateComponents(
                        [.day],
                        from: Calendar.current.startOfDay(for: .now),
                        to: Calendar.current.startOfDay(for: item.date)
                    ).day ?? 0
                    HStack {
                        VStack(alignment: .leading) {
                            Text(item.title).bold()
                            Text(DateFmt.day.string(from: item.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing) {
                            Text(days >= 0 ? "\(days)" : "\(-days)")
                                .font(.title2.bold())
                            Text(days >= 0 ? "ngày nữa" : "ngày trước")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    let sorted = store.state.countdowns.sorted { $0.date < $1.date }
                    let ids = offsets.map { sorted[$0].id }
                    let raw = IndexSet(
                        store.state.countdowns.enumerated().compactMap {
                            ids.contains($0.element.id) ? $0.offset : nil
                        }
                    )
                    store.deleteCountdown(at: raw)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Đếm ngày")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            CountdownForm()
        }
    }
}

struct CountdownForm: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var date = Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now

    var body: some View {
        NavigationStack {
            Form {
                TextField("Tên sự kiện", text: $title)
                DatePicker("Ngày", selection: $date, displayedComponents: .date)
            }
            .navigationTitle("Thêm mốc")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        store.addCountdown(
                            .init(
                                title: title.isEmpty ? "Sự kiện" : title,
                                date: date
                            )
                        )
                        dismiss()
                    }
                }
            }
        }
    }
}

struct NotesView: View {
    @EnvironmentObject private var store: AppStore
    @State private var text = ""

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(spacing: 12) {
                HStack {
                    TextField("Ghi nhanh…", text: $text, axis: .vertical)
                        .lineLimit(1...4)
                        .padding(12)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))

                    Button {
                        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !t.isEmpty {
                            store.addNote(t)
                            text = ""
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }

                List {
                    if store.state.notes.isEmpty {
                        EmptyRow(text: "Chưa có ghi chú")
                    }
                    ForEach(store.state.notes) { note in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(note.text)
                            Text(DateFmt.full.string(from: note.createdAt))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onDelete(perform: store.deleteNote)
                }
                .scrollContentBackground(.hidden)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .navigationTitle("Ghi chú nhanh")
    }
}

struct EmptyRow: View {
    let text: String
    var body: some View {
        HStack {
            Spacer()
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.vertical, 16)
            Spacer()
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) { }
}

enum Money {
    static func f(_ value: Double) -> String {
        formatter.string(from: NSNumber(value: value)) ?? "0 ₫"
    }

    static func parse(_ s: String) -> Double? {
        let cleaned = s
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: " ", with: "")
        return Double(cleaned)
    }

    static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.numberStyle = .currency
        f.currencySymbol = "₫"
        f.maximumFractionDigits = 0
        return f
    }()
}

enum DateFmt {
    static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.dateFormat = "dd/MM/yyyy"
        return f
    }()

    static let full: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.dateFormat = "HH:mm · dd/MM/yyyy"
        return f
    }()
}

extension Date {
    func setting(hour: Int, minute: Int) -> Date {
        var c = Calendar.current.dateComponents([.year,.month,.day], from: self)
        c.hour = hour
        c.minute = minute
        c.second = 0
        return Calendar.current.date(from: c) ?? self
    }
}

func loadImages(_ items: [PhotosPickerItem]) async -> [UIImage] {
    var result: [UIImage] = []
    for item in items {
        if let data = try? await item.loadTransferable(type: Data.self),
           let image = UIImage(data: data) {
            result.append(image)
        }
    }
    return result
}
