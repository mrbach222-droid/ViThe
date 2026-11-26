import ActivityKit
import CoreLocation
import UIKit
import MapKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

@main
struct HenDiApp: App {
    @State private var splash = true

    var body: some Scene {
        WindowGroup {
            Home()
                .overlay {
                    if splash {
                        ZStack {
                            Color(red: 1, green: 0.79, blue: 0.79).ignoresSafeArea()
                            VStack(spacing: 8) {
                                Image("HenDiLogo").resizable().scaledToFit()
                                    .frame(width: 250, height: 250).clipShape(.rect(cornerRadius: 32))
                                Text("Hẹn Đi").font(.largeTitle.bold())
                                Text("LÊ NGỌC BÁCH").font(.subheadline.bold()).tracking(4)
                                Text("Đi đâu? Ăn gì? Hẹn Đi lo!").font(.title2.weight(.semibold)).padding(.top, 12)
                            }
                            .foregroundStyle(Color(red: 0.25, green: 0.12, blue: 0.18))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .task {
                    try? await Task.sleep(for: .seconds(1.2))
                    withAnimation(.easeOut(duration: 0.25)) { splash = false }
                }
        }
    }
}

struct Trip: Codable {
    var stops: [Place] = []
    var favorites: [Place] = []
    var completed: Set<String> = []
    var expenses: [String: Int] = [:]
    var budget = 0
    var people = 1
    var duration = 180
    var preferences = ""
    var startsAt: Date?
    var dayPhases: [String: Int]?
    var dayDistrict: String?

    var isValidBackup: Bool {
        let stopIDs = Set(stops.map(\.id))
        return (1...99).contains(people) && (30...1440).contains(duration) &&
            (0...1_000_000_000).contains(budget) && stopIDs.count == stops.count &&
            Set(favorites.map(\.id)).count == favorites.count &&
            completed.isSubset(of: stopIDs) && Set(expenses.keys).isSubset(of: stopIDs) &&
            expenses.values.allSatisfy { (0...1_000_000_000).contains($0) } &&
            (stops + favorites).allSatisfy { CLLocationCoordinate2DIsValid($0.coordinate) }
    }
}

struct TripBackup: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let trip: Trip

    init(trip: Trip) { self.trip = trip }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents, data.count < 4_000_000 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        trip = try JSONDecoder().decode(Trip.self, from: data)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try JSONEncoder().encode(trip))
    }
}

struct Home: View {
    @StateObject private var search = PlaceSearch()
    @AppStorage("hendi.v2.trip") private var saved = Data()
    @State private var trip = Trip()
    @State private var tab = "discover"
    @AppStorage(HenDiNavigation.itineraryRequestKey) private var itineraryRequest = false
    @State private var category = Discovery.food
    @State private var city = ""
    @State private var plannerArea = ""
    @State private var waitingForGPS = false
    @State private var pendingDay: (places: [Place], district: String, date: Date)?
    @State private var confirmDay = false
    @State private var query = ""
    @State private var results: [Place] = []
    @State private var searchTask: Task<Void, Never>?
    @State private var loading = false
    @State private var searchMessage = ""
    @State private var key = ""
    @State private var showKey = false
    @State private var checkingKey = false
    @State private var geminiMessage = ""
    @State private var showAllModes = false
    @State private var showLocation = false
    @State private var settingsMessage = ""
    @State private var planText = ""
    @State private var recommendations: [[Place]] = []
    @State private var selectedPlan: Int?
    @State private var confirmPlan = false
    @State private var planning = false
    @State private var defaultStart = Date()
    @State private var photo: PhotosPickerItem?
    @State private var photoText = ""
    @State private var exporting = false
    @State private var importing = false
    @State private var restored: Trip?
    @State private var confirmRestore = false
    @State private var activityMessage = ""
    @State private var activity: Activity<HenDiActivityAttributes>?

    var body: some View {
        TabView(selection: $tab) {
            Tab("Khám phá", systemImage: "location.magnifyingglass", value: "discover") {
                NavigationStack { discovery }
            }
            Tab("Xu hướng", systemImage: "flame", value: "trends") {
                NavigationStack { trends }
            }
            Tab("AI Planner", systemImage: "sparkles", value: "plan") {
                NavigationStack { itinerary }
            }
            Tab("Đã lưu", systemImage: "heart", value: "saved") {
                NavigationStack {
                    List(trip.favorites) { place in placeRow(place) }
                        .overlay {
                            if trip.favorites.isEmpty {
                                ContentUnavailableView("Chưa có địa điểm yêu thích", systemImage: "heart")
                            }
                        }
                        .navigationTitle("Địa điểm đã lưu")
                }
            }
            Tab("Cá nhân", systemImage: "person.crop.circle", value: "settings") {
                NavigationStack { settings }
            }
        }
        .tint(coral)
        .onOpenURL { url in
            if url.scheme == "hendi", url.host == "plan", url.path == "/v2" { tab = "plan" }
        }
        .onChange(of: itineraryRequest, initial: true) { _, requested in
            if requested { tab = "plan"; itineraryRequest = false }
        }
        .onAppear {
            if let previous = try? JSONDecoder().decode(Trip.self, from: saved) { trip = previous }
            activity = Activity<HenDiActivityAttributes>.activities.first
        }
        .fileExporter(isPresented: $exporting, document: TripBackup(trip: trip), contentType: .json,
                      defaultFilename: "HenDi-SaoLuu") { result in
            settingsMessage = result.map { _ in "Đã xuất bản sao lưu." }
                .getOrError()
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let bytes = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard bytes < 4_000_000 else { throw CocoaError(.fileReadTooLarge) }
                let backup = try JSONDecoder().decode(Trip.self, from: Data(contentsOf: url))
                guard backup.isValidBackup else { throw CocoaError(.fileReadCorruptFile) }
                restored = backup
                confirmRestore = true
            } catch { settingsMessage = error.localizedDescription }
        }
        .alert("Thay lịch hiện tại bằng lịch cả ngày?", isPresented: $confirmDay) {
            Button("Giữ lịch cũ", role: .cancel) { pendingDay = nil }
            Button("Dùng lịch mới") {
                if let day = pendingDay { applyDay(day.places, district: day.district, date: day.date) }
                pendingDay = nil
            }
        }
        .confirmationDialog("Thay các điểm dừng hiện tại bằng phương án đã chọn?", isPresented: $confirmPlan,
                            titleVisibility: .visible) {
            Button("Dùng phương án", role: .destructive) {
                if let selectedPlan, recommendations.indices.contains(selectedPlan) {
                    setStops(recommendations[selectedPlan])
                }
            }
        }
        .confirmationDialog("Thay dữ liệu v2 hiện tại bằng bản sao lưu?", isPresented: $confirmRestore,
                            titleVisibility: .visible) {
            Button("Khôi phục", role: .destructive) {
                if let restored { trip = restored; persist() }
                restored = nil
            }
        }
    }

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var tileWidth = 78
    private let coral = Color(red: 1, green: 0.38, blue: 0.47)
    private var surface: Color {
        colorScheme == .dark ? Color(white: 0.15) : Color.white
    }
    private var canvas: Color {
        colorScheme == .dark ? Color(white: 0.085) : Color(red: 0.98, green: 0.95, blue: 0.95)
    }

    private var discovery: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hẹn Đi.").font(.largeTitle.bold())
                        Button { showLocation = true } label: {
                            Label(city.isEmpty ? (search.location == nil ? "Chọn vị trí" : "Vị trí hiện tại") : city,
                                  systemImage: "location.fill")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button { tab = "settings" } label: {
                        Image(systemName: "person.crop.circle").font(.title2).padding(10)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel("Cá nhân")
                }
                Text("Hôm nay đi đâu?").font(.title2.bold())
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Bạn muốn đi đâu, ăn gì?", text: $query)
                        .submitLabel(.search).onSubmit(searchFromHome)
                    Button(action: searchFromHome) {
                        Image(systemName: "arrow.right.circle.fill").font(.title2)
                    }
                    .accessibilityLabel("Tìm địa điểm")
                }
                .padding(15)
                .background(surface, in: .rect(cornerRadius: 19))
                if !search.locationMessage.isEmpty { Text(search.locationMessage).font(.footnote) }
                if loading { ProgressView("Đang tìm địa điểm…") }
                if !searchMessage.isEmpty { Text(searchMessage).font(.callout) }
                ForEach(results) { place in
                    placeRow(place).padding().frame(maxWidth: .infinity, alignment: .leading)
                        .background(surface, in: .rect(cornerRadius: 20))
                }
                plannerCard
                HStack {
                    Text("Khám phá theo sở thích").font(.headline)
                    Spacer()
                    Button(showAllModes ? "Thu gọn" : "Xem tất cả") { showAllModes.toggle() }
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: 9)], spacing: 9) {
                    ForEach(visibleModes) { mode in
                        Button {
                            if mode == .ai { tab = "plan"; return }
                            category = mode
                            query = ""
                            searchFromHome()
                        } label: {
                            VStack(spacing: 7) {
                                Text(modeEmoji(mode)).font(.title2).accessibilityHidden(true)
                                Text(mode == .coffee ? "Cà phê" : mode.rawValue)
                                    .font(.caption.weight(.medium)).multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: 72)
                            .padding(.horizontal, 3)
                            .background(surface, in: .rect(cornerRadius: 18))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 19)
            .padding(.vertical, 12)
        }
        .background(canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showLocation) {
            NavigationStack {
                Form {
                    TextField("Tỉnh, thành phố hoặc quận", text: $city)
                        .submitLabel(.done).onSubmit { showLocation = false }
                    Button("Dùng GPS", systemImage: "location") {
                        city = ""
                        search.locate()
                        showLocation = false
                    }
                }
                .navigationTitle("Vị trí tìm kiếm")
                .toolbar { ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { showLocation = false }
                } }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var plannerCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geometry in
                AsyncImage(url: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6e/T%E1%BA%A1_Hi%E1%BB%87n_Street.jpg/960px-T%E1%BA%A1_Hi%E1%BB%87n_Street.jpg")) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill().frame(width: geometry.size.width, height: geometry.size.height)
                            .clipped()
                            .overlay(alignment: .bottomLeading) {
                                Link("Tạ Hiện · Christophe95 · CC BY-SA 4.0",
                                     destination: URL(string: "https://commons.wikimedia.org/wiki/File:T%E1%BA%A1_Hi%E1%BB%87n_Street.jpg")!)
                                    .font(.caption2.weight(.semibold)).foregroundStyle(.white)
                                    .padding(7).background(Color.black.opacity(0.7), in: Capsule()).padding(10)
                            }
                    } else {
                        LinearGradient(colors: [Color(red: 0.39, green: 0.11, blue: 0.19), Color(white: 0.10)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                            .overlay { Image(systemName: "map").font(.system(size: 62, weight: .ultraLight))
                                .foregroundStyle(.white.opacity(0.65)).accessibilityHidden(true) }
                    }
                }
            }
            .frame(height: 181)
            VStack(alignment: .leading, spacing: 8) {
                Text("TRỢ LÝ DU LỊCH AI").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Text("Đi đâu? Ăn gì?").font(.title2.bold())
                Text("Hẹn Đi lo!").font(.subheadline)
                Button {
                    tab = "plan"
                    Task { await randomDay() }
                } label: {
                    Label("Ngẫu nhiên cả ngày", systemImage: "sparkles")
                        .font(.headline).foregroundStyle(Color(white: 0.12))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(coral, in: .rect(cornerRadius: 15))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .padding(14)
        }
        .background(surface, in: .rect(cornerRadius: 22))
        .clipShape(.rect(cornerRadius: 22))
    }

    private var trends: some View {
        ContentUnavailableView {
            Label("Chưa có dữ liệu xu hướng", systemImage: "flame")
        } description: {
            Text("Bạn có thể tìm các địa điểm ăn chơi theo khu vực.")
        } actions: {
            Button("Tìm địa điểm") {
                tab = "discover"
                category = .trend
                query = ""
                searchFromHome()
            }.buttonStyle(.glass)
        }
        .navigationTitle("Xu hướng")
    }

    private var visibleModes: [Discovery] {
        let featured: [Discovery] = [.food, .trend, .date, .drinks, .coffee, .photo, .budget, .ai]
        return showAllModes ? featured + Discovery.allCases.filter { !featured.contains($0) } : featured
    }

    private func modeEmoji(_ mode: Discovery) -> String {
        if let icon = [Discovery.food: "🍜", .trend: "🔥", .date: "💕", .drinks: "🍻",
                       .coffee: "☕️", .photo: "📸", .budget: "💸", .ai: "✨"][mode] { return icon }
        return "📍"
    }

    private func searchFromHome() {
        if city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, search.location == nil {
            showLocation = true
        } else {
            runSearch()
        }
    }

    private func placeRow(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(place.name).font(.headline)
            Text(place.address.isEmpty ? "Chưa có địa chỉ" : place.address)
            if let score = search.score(place) {
                Text("Hẹn Đi Score theo khoảng cách · \(score)/100").font(.caption)
            }
            Text("Chưa có dữ liệu về giá, giờ mở cửa, ảnh và đánh giá.").font(.caption)
            Text("Apple Maps · Tra cứu \(place.fetchedAt.formatted(date: .numeric, time: .shortened))").font(.caption)
            if let url = place.source, ["https", "http"].contains(url.scheme?.lowercased() ?? "") {
                Link("Trang của địa điểm", destination: url).font(.caption)
            }
            HStack {
                Button("Chỉ đường Google Maps", systemImage: "arrow.triangle.turn.up.right.diamond") { place.navigate() }
                Button {
                    if trip.favorites.contains(where: { $0.id == place.id }) {
                        trip.favorites.removeAll { $0.id == place.id }
                    } else { trip.favorites.append(place) }
                    persist()
                } label: {
                    Label("Yêu thích", systemImage: trip.favorites.contains { $0.id == place.id } ? "heart.fill" : "heart")
                        .labelStyle(.iconOnly)
                }
                Button {
                    if !trip.stops.contains(where: { $0.id == place.id }) {
                        guard trip.dayPhases == nil else { return }
                        trip.stops.append(place)
                        persist()
                    }
                } label: { Label("Thêm vào lịch trình", systemImage: "plus.circle").labelStyle(.iconOnly) }
                .disabled(trip.dayPhases != nil || trip.stops.contains { $0.id == place.id })
            }
            .buttonStyle(.borderless)
        }
    }

    private var itinerary: some View {
        List {
            if let next = timeline.first(where: { !trip.completed.contains($0.place.id) }) {
                Section("Điểm tiếp theo") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(next.start.formatted(date: .omitted, time: .shortened))
                            .font(.title3.monospacedDigit().bold()).foregroundStyle(coral)
                        Text(next.place.name).font(.headline)
                        if !next.place.address.isEmpty {
                            Text(next.place.address).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Button("Mở Google Maps", systemImage: "location.fill") { next.place.navigate() }
                            .buttonStyle(.borderless)
                        Button("Đã đến điểm này", systemImage: "checkmark.circle") {
                            trip.completed.insert(next.place.id)
                            persist()
                            updateActivity()
                        }.buttonStyle(.borderless)
                    }
                }
            }
            Section("Tạo lịch trình") {
                Button("Ngẫu nhiên cả ngày theo quận", systemImage: "shuffle") {
                    Task { await randomDay() }
                }
                .disabled(planning || activity != nil)
                if let district = trip.dayDistrict {
                    Label(district, systemImage: "location.fill")
                }
                HStack {
                    Button("Đi ngay") { selectQuickTime(Date()) }
                    Button("Tối nay") {
                        let now = Date()
                        let evening = Calendar.current.date(bySettingHour: 18, minute: 30, second: 0, of: now) ?? now
                        selectQuickTime(max(now, evening))
                    }
                }
                .buttonStyle(.bordered)
                Button(plannerArea.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Ăn uống + cà phê quanh tôi" : "Ăn uống + cà phê ở khu vực đã chọn", systemImage: "sparkles") {
                    Task { await generatePlan(useGemini: false, mixStops: true) }
                }
                .disabled(planning || activity != nil)
                Button("Lên lịch theo sở thích", systemImage: "clock") {
                    Task { await generatePlan(useGemini: false) }
                }
                .disabled(planning || activity != nil)
                if planning { ProgressView(waitingForGPS ? "Đang lấy vị trí GPS…" : "Đang tạo lịch trình…") }
                if !planText.isEmpty { Text(planText).textSelection(.enabled) }
            }
            Section("Thông tin chuyến đi") {
                DatePicker("Ngày và giờ xuất phát", selection: Binding(
                    get: { trip.startsAt ?? defaultStart },
                    set: { trip.startsAt = $0; persist() }
                ))
                TextField("Khu vực khác (tùy chọn)", text: $plannerArea)
                Text("Để trống để tìm trong bán kính 5 km quanh GPS.")
                    .font(.footnote).foregroundStyle(.secondary)
                Picker("Muốn đi đâu?", selection: $category) {
                    ForEach(Discovery.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                Stepper("Số người · \(trip.people)", value: $trip.people, in: 1...99)
                Stepper("Thời lượng · \(trip.duration) phút", value: $trip.duration, in: 30...1440, step: 30)
                TextField("Ngân sách tổng (₫)", value: $trip.budget, format: .number).keyboardType(.numberPad)
                TextField("Sở thích", text: $trip.preferences)
                Text("Đã chi \(trip.expenses.values.reduce(0, +).formatted()) ₫")
            }
            if !trip.stops.isEmpty {
                Section("Lịch theo giờ · dự kiến") {
                    ForEach(trip.stops) { place in
                        VStack(alignment: .leading, spacing: 8) {
                            if let phase = trip.dayPhases?[place.id], Self.dayParts.indices.contains(phase) {
                                Text(Self.dayParts[phase].title).font(.caption.bold()).foregroundStyle(coral)
                            }
                            if let slot = timeline.first(where: { $0.place.id == place.id }) {
                                Text("\(slot.start.formatted(date: .omitted, time: .shortened)) – \(slot.end.formatted(date: .omitted, time: .shortened))")
                                    .font(.subheadline.monospacedDigit()).foregroundStyle(coral)
                            }
                            Text(place.name).font(.headline)
                            if !place.address.isEmpty { Text(place.address).font(.subheadline).foregroundStyle(.secondary) }
                            Button("Chỉ đường Google Maps") { place.navigate() }.buttonStyle(.borderless)
                            Toggle("Đã đến", isOn: Binding(get: { trip.completed.contains(place.id) }, set: { value in
                                if value { trip.completed.insert(place.id) }
                                else { trip.completed.remove(place.id) }
                                persist()
                                updateActivity()
                            }))
                            TextField("Chi phí (₫)", value: Binding(get: { trip.expenses[place.id] ?? 0 }, set: {
                                trip.expenses[place.id] = min(1_000_000_000, max(0, $0))
                                persist()
                            }), format: .number).keyboardType(.numberPad)
                        }
                        .moveDisabled(trip.dayPhases != nil)
                    }
                    .onDelete { offsets in
                        for offset in offsets {
                            trip.completed.remove(trip.stops[offset].id)
                            trip.expenses.removeValue(forKey: trip.stops[offset].id)
                        }
                        trip.stops.remove(atOffsets: offsets)
                        persist()
                    }
                    .onMove { trip.stops.move(fromOffsets: $0, toOffset: $1); persist() }
                    if trip.stops.count > 1, trip.dayPhases == nil {
                        Button("Sắp theo điểm gần nhất") { sortStops() }
                    }
                }
                Section("Bản đồ") {
                    Map {
                        ForEach(trip.stops) { place in Marker(place.name, coordinate: place.coordinate) }
                    }
                    .frame(height: 220)
                }
            }
            Section("Gemini · Tùy chọn") {
                Button("Gợi ý 3 phương án bằng Gemini", systemImage: "sparkles") { Task { await generatePlan(useGemini: true) } }
                    .disabled(planning || activity != nil)
                Text("Lịch nhanh tìm địa điểm bằng Apple Maps và dùng được khi chưa nhập Gemini. Khoảng đệm giữa các điểm tối đa 10 phút, chưa tính giao thông hoặc giờ mở cửa.")
                    .font(.footnote).foregroundStyle(.secondary)
                ForEach(recommendations.indices, id: \.self) { index in
                    Button("Dùng phương án \(index + 1)") {
                        if trip.stops.isEmpty { setStops(recommendations[index]) }
                        else { selectedPlan = index; confirmPlan = true }
                    }
                    .disabled(activity != nil)
                }
            }
            Section("Live Trip") {
                if let activity {
                    Button("Kết thúc hiển thị") {
                        Task { await activity.end(nil, dismissalPolicy: .immediate); self.activity = nil }
                    }
                } else {
                    Button("Bắt đầu Live Activity") { startActivity() }.disabled(trip.stops.isEmpty)
                }
                if !activityMessage.isEmpty { Text(activityMessage).font(.caption) }
            }
        }
        .navigationTitle("Lịch trình")
        .toolbar { EditButton() }
        .onChange(of: trip.budget) { _, value in
            trip.budget = min(1_000_000_000, max(0, value))
            persist()
        }
        .onChange(of: trip.people) { _, _ in persist() }
        .onChange(of: trip.duration) { _, _ in persist() }
        .onChange(of: trip.preferences) { _, _ in persist() }
    }

    private func checkGemini() {
        checkingKey = true
        geminiMessage = "Đang kiểm tra kết nối…"
        Task {
            defer { checkingKey = false }
            do {
                _ = try await Gemini.shared.generate("Chỉ trả lời OK.")
                geminiMessage = "Gemini đã kết nối."
            } catch { geminiMessage = error.localizedDescription }
        }
    }

    private var settings: some View {
        List {
            Section("Gemini") {
                HStack {
                    Group {
                        if showKey { TextField("API key Google AI Studio", text: $key) }
                        else { SecureField("API key Google AI Studio", text: $key) }
                    }
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button { showKey.toggle() } label: {
                        Image(systemName: showKey ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(showKey ? "Ẩn khóa" : "Hiện khóa")
                }
                Button("Dán khóa", systemImage: "clipboard") {
                    if let pasted = UIPasteboard.general.string {
                        key = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                    } else {
                        geminiMessage = "Clipboard chưa có khóa. Hãy sao chép khóa từ Google AI Studio."
                    }
                }
                Button("Lưu khóa và kiểm tra", systemImage: "checkmark.shield") {
                    let candidate = key.trimmingCharacters(in: .whitespacesAndNewlines)
                    if candidate.isEmpty {
                        checkGemini()
                        return
                    }
                    guard candidate.count >= 20, !candidate.contains(where: \.isWhitespace) else {
                        geminiMessage = "Hãy dán nguyên API key, bỏ URL hoặc khoảng trắng bên trong."
                        return
                    }
                    checkingKey = true
                    geminiMessage = "Đang xác minh khóa với Gemini…"
                    Task {
                        defer { checkingKey = false }
                        do {
                            _ = try await Gemini.shared.generate("Chỉ trả lời OK.", testingKey: candidate)
                            let persistent = try GeminiKey.save(candidate)
                            key = ""
                            showKey = false
                            geminiMessage = persistent ? "Gemini đã kết nối. Khóa đã lưu trong Keychain."
                                : "Gemini đã kết nối. Bản ký này chỉ giữ khóa đến khi đóng ứng dụng."
                        } catch { geminiMessage = error.localizedDescription }
                    }
                }
                .disabled(checkingKey)
                if checkingKey { ProgressView() }
                if !geminiMessage.isEmpty { Text(geminiMessage).font(.footnote) }
                Button("Xóa khóa đã lưu", role: .destructive) {
                    do { try GeminiKey.remove(); geminiMessage = "Đã xóa API key." }
                    catch { geminiMessage = error.localizedDescription }
                }
                .disabled(checkingKey)
                Link("Mở Google AI Studio", destination: URL(string: "https://aistudio.google.com/apikey")!)
                Text("Dùng API key từ dự án Free tier chưa bật thanh toán.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Đọc ảnh review hoặc menu") {
                PhotosPicker("Chọn ảnh để gửi đến Gemini", selection: $photo, matching: .images)
                if !photoText.isEmpty { Text(photoText).textSelection(.enabled) }
            }
            Section("Dữ liệu ngoại tuyến") {
                Button("Xuất bản sao lưu v2") { exporting = true }
                Button("Khôi phục bản sao lưu v2") { importing = true }
            }
            if !settingsMessage.isEmpty { Text(settingsMessage) }
        }
        .navigationTitle("Cài đặt")
        .task(id: photo) {
            guard let photo else { return }
            photoText = "Đang đọc ảnh…"
            do {
                guard let data = try await photo.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                let factor = min(1, 1600 / max(image.size.width, image.size.height))
                let size = CGSize(width: image.size.width * factor, height: image.size.height * factor)
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.75) { _ in
                    image.draw(in: CGRect(origin: .zero, size: size))
                }
                let text = try await Gemini.shared.generate("Trích nội dung nhìn thấy trên ảnh bằng tiếng Việt. Giá hoặc chữ không đọc được ghi chưa có dữ liệu. Không suy đoán.", image: jpeg)
                try Task.checkCancellation()
                photoText = text
            } catch is CancellationError {
            } catch { if !Task.isCancelled { photoText = error.localizedDescription } }
        }
    }

    private func runSearch() {
        searchTask?.cancel()
        let city = city.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let category = category
        loading = false
        guard search.location != nil || !city.isEmpty else {
            searchMessage = "Chọn vị trí của tôi hoặc nhập tỉnh, thành phố trước khi tìm."
            return
        }
        searchMessage = ""
        results = []
        loading = true
        searchTask = Task {
            do {
                let found = try await search.search(query.isEmpty ? category.query : query, city: city)
                try Task.checkCancellation()
                results = found
                searchMessage = found.isEmpty ? "Chưa có kết quả từ Apple Maps." : ""
            } catch {
                guard !Task.isCancelled else { return }
                searchMessage = "Apple Maps chưa trả được kết quả. Hãy thử tên địa điểm hoặc tỉnh, thành phố khác."
            }
            loading = false
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(trip) { saved = data }
    }

    private func sortStops() {
        var remaining = trip.stops
        var sorted: [Place] = []
        var origin = search.location ?? remaining[0].location
        while let index = remaining.indices.min(by: {
            remaining[$0].location.distance(from: origin) < remaining[$1].location.distance(from: origin)
        }) {
            let next = remaining.remove(at: index)
            sorted.append(next)
            origin = next.location
        }
        trip.stops = sorted
        persist()
    }

    private struct SuggestedStop: Decodable {
        let index: Int
        let minutes: Int
    }

    private struct TimeSlot {
        let place: Place
        let start: Date
        let end: Date
        let minutes: Int
    }

    private var timeline: [TimeSlot] {
        if let phases = trip.dayPhases, let date = trip.startsAt {
            return trip.stops.compactMap { place in
                guard let index = phases[place.id], Self.dayParts.indices.contains(index) else { return nil }
                let part = Self.dayParts[index]
                guard let start = Calendar.current.date(bySettingHour: part.hour, minute: 0, second: 0, of: date) else { return nil }
                return TimeSlot(place: place, start: start, end: start.addingTimeInterval(Double(part.minutes) * 60), minutes: part.minutes)
            }.sorted { $0.start < $1.start }
        }
        let count = trip.stops.count
        guard count > 0 else { return [] }
        let gap = count > 1 ? min(10, max(0, (trip.duration - count) / (count - 1))) : 0
        let available = max(0, trip.duration - gap * (count - 1))
        let each = available / count
        let remainder = available % count
        let start = trip.startsAt ?? defaultStart
        return trip.stops.enumerated().map { index, place in
            let minutes = each + (index < remainder ? 1 : 0)
            let offset = index * (each + gap) + min(index, remainder)
            let arrival = start.addingTimeInterval(Double(offset) * 60)
            return TimeSlot(place: place, start: arrival,
                            end: arrival.addingTimeInterval(Double(minutes) * 60), minutes: minutes)
        }
    }

    private static let dayParts: [(title: String, query: String, hour: Int, minutes: Int)] = [
        ("Sáng · Ăn sáng", "quán ăn sáng", 8, 60),
        ("Trưa · Ăn trưa", "quán ăn trưa", 12, 60),
        ("Chiều · Cà phê", "quán cà phê", 15, 90),
        ("Tối · Ăn tối", "nhà hàng", 19, 90)
    ]

    private func randomDay() async {
        guard !planning, activity == nil else { return }
        planning = true
        waitingForGPS = true
        planText = ""
        recommendations = []
        defer { planning = false; waitingForGPS = false }
        guard let location = await search.currentPlannerLocation() else {
            planText = "Chưa lấy được GPS. Hãy bật quyền vị trí chính xác cho Hẹn Đi rồi thử lại."
            return
        }
        waitingForGPS = false
        do {
            let placemark = try await CLGeocoder().reverseGeocodeLocation(
                location, preferredLocale: Locale(identifier: "vi_VN")
            ).first
            let region = placemark?.administrativeArea ?? ""
            let district = [placemark?.subAdministrativeArea, placemark?.locality, placemark?.subLocality]
                .compactMap { $0 }
                .first { !$0.isEmpty && $0 != region }
            guard let district else {
                planText = "Bản đồ chưa xác định được quận hoặc phường từ GPS."
                return
            }
            let area = [district, region].filter { !$0.isEmpty }.joined(separator: ", ")
            let districtName = normalizedArea(district)
            var picks: [Place] = []
            for part in Self.dayParts {
                let candidates = try await search.search(part.query, city: area).filter { place in
                    let address = normalizedArea(place.address)
                    return address.contains(districtName) && place.location.distance(from: location) <= 15_000 &&
                        !picks.contains { $0.id == place.id }
                }
                guard let place = candidates.filter({ candidate in !trip.stops.contains(where: { $0.id == candidate.id }) }).randomElement()
                    ?? candidates.randomElement() else {
                    planText = "\(area): chưa tìm được địa điểm cho chặng \(part.title.lowercased())."
                    return
                }
                picks.append(place)
            }
            let now = Date()
            let calendar = Calendar.current
            let morning = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: now) ?? now
            let date = now <= morning ? now : (calendar.date(byAdding: .day, value: 1, to: now) ?? now)
            if trip.stops.isEmpty { applyDay(picks, district: area, date: date) }
            else {
                pendingDay = (picks, area, date)
                confirmDay = true
            }
        } catch {
            planText = "Apple Maps chưa trả được địa bàn hoặc địa điểm. Hãy thử lại."
        }
    }

    private func normalizedArea(_ value: String) -> String {
        let words = value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "vi_VN"))
            .split { !$0.isLetter && !$0.isNumber }
        return " " + words.joined(separator: " ") + " "
    }

    private func applyDay(_ places: [Place], district: String, date: Date) {
        setStops(places)
        trip.completed = []
        trip.expenses = [:]
        trip.startsAt = date
        trip.dayDistrict = district
        trip.dayPhases = Dictionary(uniqueKeysWithValues: places.enumerated().map { ($0.element.id, $0.offset) })
        persist()
        planText = "Lịch cả ngày · \(date.formatted(date: .abbreviated, time: .omitted)). Giờ ghé dự kiến, chưa xác nhận giờ mở cửa."
    }

    private func selectQuickTime(_ date: Date) {
        trip.startsAt = date
        persist()
    }

    private func generatePlan(useGemini: Bool, mixStops: Bool = false) async {
        guard !planning else { return }
        planning = true
        recommendations = []
        planText = ""
        defer { planning = false }
        let duration = trip.duration
        let area = plannerArea.trimmingCharacters(in: .whitespacesAndNewlines)
        var origin: CLLocation?
        if area.isEmpty {
            waitingForGPS = true
            origin = await search.currentPlannerLocation()
            waitingForGPS = false
            guard origin != nil else {
                planText = search.locationMessage.isEmpty
                    ? "Chưa lấy được GPS. Bật Vị trí chính xác cho Hẹn Đi hoặc nhập khu vực."
                    : search.locationMessage
                return
            }
        }
        let places: [Place]
        do {
            places = Array(try await search.search(mixStops ? Discovery.food.query : category.query, city: area, nearbyOrigin: origin).prefix(12))
        } catch {
            planText = area.isEmpty
                ? "Apple Maps chưa tìm được kết quả trong phạm vi 5 km. Thử loại địa điểm khác."
                : "Apple Maps chưa tìm được địa điểm. Hãy thử khu vực cụ thể hơn."
            return
        }
        guard !places.isEmpty else {
            planText = area.isEmpty
                ? "Chưa tìm thấy địa điểm phù hợp trong bán kính 5 km. Hãy thử loại địa điểm khác."
                : "Chưa có địa điểm phù hợp ở khu vực này."
            return
        }
        if !useGemini {
            let count = min(3, max(1, duration / 35))
            var nearbyStops = Array(places.prefix(count))
            if mixStops, let meal = places.first {
                nearbyStops = [meal]
                if duration >= 60,
                   let cafes = try? await search.search(Discovery.coffee.query, city: area, nearbyOrigin: origin),
                   let cafe = cafes.filter({ $0.id != meal.id }).min(by: {
                       $0.location.distance(from: meal.location) < $1.location.distance(from: meal.location)
                   }) {
                    nearbyStops.append(cafe)
                }
                if duration >= 60, nearbyStops.count == 1 {
                    planText = "Đã tìm được điểm ăn uống. Chưa có kết quả cà phê phù hợp."
                }
            }
            if trip.stops.isEmpty {
                setStops(nearbyStops)
            } else {
                recommendations = [nearbyStops]
                selectedPlan = 0
                confirmPlan = true
            }
            return
        }
        let candidates = places.enumerated().map { "\($0.offset): \($0.element.name) | \($0.element.address)" }
            .joined(separator: "\n")
        do {
            let response = try await Gemini.shared.generate("""
                Trả về mảng JSON đúng 3 mảng theo thứ tự chất lượng, tiết kiệm, trải nghiệm mới.
                Mỗi mảng có 1 đến 5 điểm. Mỗi điểm là {"index": số thứ tự địa điểm dưới đây, "minutes": số phút đề xuất}.
                Không lặp điểm trong một mảng. Tổng số phút mỗi mảng tối đa \(duration).
                Người: \(trip.people). Ngân sách tổng: \(trip.budget) VND. Sở thích: \(trip.preferences).
                Dữ liệu giá chưa có. Không suy đoán chi phí.
                \(candidates)
                """, json: true)
            let options = try JSONDecoder().decode([[SuggestedStop]].self, from: Data(response.utf8))
            guard options.count == 3, options.allSatisfy({ option in
                (1...5).contains(option.count) &&
                    Set(option.map(\.index)).count == option.count &&
                    option.allSatisfy { places.indices.contains($0.index) && (1...duration).contains($0.minutes) } &&
                    option.map(\.minutes).reduce(0, +) <= duration
            }) else { throw GeminiError.empty }
            recommendations = options.map { $0.map { places[$0.index] } }
            let names = ["Chất lượng", "Tiết kiệm", "Trải nghiệm mới"]
            planText = zip(names, options).map { name, stops in
                let details = stops.map { "\(places[$0.index].name) · \($0.minutes) phút đề xuất" }
                return ([name] + details).joined(separator: "\n")
            }.joined(separator: "\n\n") + "\n\nChưa có dữ liệu xác nhận giá, thời tiết và thời gian di chuyển."
        } catch { planText = error.localizedDescription }
    }

    private func setStops(_ places: [Place]) {
        trip.dayPhases = nil
        trip.dayDistrict = nil
        if trip.startsAt == nil { trip.startsAt = defaultStart }
        let ids = Set(places.map(\.id))
        trip.stops = places
        trip.completed.formIntersection(ids)
        trip.expenses = trip.expenses.filter { ids.contains($0.key) }
        persist()
    }

    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            activityMessage = "Live Activity đang tắt trong cài đặt hệ thống."
            return
        }
        let slots = Array(timeline.prefix(8))
        guard let first = slots.first, let last = slots.last else { return }
        let now = first.start
        let end = last.end
        let stops = slots.map { slot in
            HenDiActivityAttributes.Stop(emoji: "📍", name: slot.place.name, address: slot.place.address,
                latitude: slot.place.latitude, longitude: slot.place.longitude, startAt: slot.start, endAt: slot.end,
                durationMinutes: slot.minutes, fallbackTravelMinutesToNext: nil)
        }
        let attributes = HenDiActivityAttributes(appointmentID: UUID().uuidString, planID: "v2",
            title: "Hẹn Đi", startAt: now, endAt: end, stops: stops)
        do {
            activity = try Activity.request(attributes: attributes, content: activityContent(attributes), pushType: nil)
            activityMessage = ""
        } catch { activityMessage = error.localizedDescription }
    }

    private func activityContent(_ attributes: HenDiActivityAttributes) -> ActivityContent<HenDiActivityAttributes.ContentState> {
        let arrived = attributes.stops.indices.filter { index in
            let stop = attributes.stops[index]
            return trip.stops.contains { $0.name == stop.name && $0.address == stop.address && trip.completed.contains($0.id) }
        }
        let current = attributes.stops.indices.first { !arrived.contains($0) } ?? max(0, attributes.stops.count - 1)
        let state = HenDiActivityAttributes.ContentState(currentIndex: current, updatedAt: Date(),
            phase: "travel", actualArrivalAt: nil, etaMinutes: nil, distanceKm: nil,
            projectedStartTimes: [], arrivedIndices: arrived, legTravelMinutes: [])
        return ActivityContent(state: state, staleDate: attributes.endAt)
    }

    private func updateActivity() {
        guard let activity else { return }
        let content = activityContent(activity.attributes)
        Task { await activity.update(content) }
    }
}

private extension Result where Success == String {
    func getOrError() -> String {
        switch self {
        case .success(let message): message
        case .failure(let error): error.localizedDescription
        }
    }
}
