import ActivityKit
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
    @State private var query = ""
    @State private var results: [Place] = []
    @State private var searchTask: Task<Void, Never>?
    @State private var loading = false
    @State private var searchMessage = ""
    @State private var key = ""
    @State private var settingsMessage = ""
    @State private var planText = ""
    @State private var recommendations: [[Place]] = []
    @State private var selectedPlan: Int?
    @State private var confirmPlan = false
    @State private var planning = false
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
            Tab("Lịch trình", systemImage: "map", value: "plan") {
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
            Tab("Cài đặt", systemImage: "gearshape", value: "settings") {
                NavigationStack { settings }
            }
        }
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

    private var discovery: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Đi đâu? Ăn gì? Hẹn Đi lo!").font(.title2.bold())
                TextField("Tỉnh, thành phố hoặc quận", text: $city).textFieldStyle(.roundedBorder)
                TextField("Tên quán hoặc loại địa điểm", text: $query).textFieldStyle(.roundedBorder)
                    .onSubmit { runSearch() }
                HStack {
                    Button("Vị trí của tôi", systemImage: "location") { search.locate() }.buttonStyle(.glass)
                    Button("Tìm địa điểm", systemImage: "magnifyingglass") { runSearch() }.buttonStyle(.glassProminent)
                }
                if !search.locationMessage.isEmpty { Text(search.locationMessage).font(.footnote) }
                if search.location != nil && city.isEmpty { Label("Đã lấy vị trí", systemImage: "location.fill").font(.footnote) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140))], alignment: .leading, spacing: 8) {
                    ForEach(Discovery.allCases) { mode in
                        Button(mode.rawValue) { category = mode; query = ""; runSearch() }
                            .buttonStyle(.glass)
                            .tint(category == mode ? .pink : .primary)
                            .accessibilityAddTraits(category == mode ? .isSelected : [])
                    }
                }
                if loading { ProgressView("Đang tìm địa điểm…") }
                if !searchMessage.isEmpty { Text(searchMessage).font(.callout) }
                ForEach(results) { place in
                    placeRow(place).padding()
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                }
            }
            .padding()
        }
        .navigationTitle("Hẹn Đi")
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
                Button("Chỉ đường", systemImage: "arrow.triangle.turn.up.right.diamond") { place.navigate() }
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
                        trip.stops.append(place)
                        persist()
                    }
                } label: { Label("Thêm vào lịch trình", systemImage: "plus.circle").labelStyle(.iconOnly) }
                .disabled(trip.stops.contains { $0.id == place.id })
            }
            .buttonStyle(.borderless)
        }
    }

    private var itinerary: some View {
        List {
            Section("Thông tin chuyến đi") {
                Stepper("Số người · \(trip.people)", value: $trip.people, in: 1...99)
                Stepper("Thời lượng · \(trip.duration) phút", value: $trip.duration, in: 30...1440, step: 30)
                TextField("Ngân sách tổng (₫)", value: $trip.budget, format: .number).keyboardType(.numberPad)
                TextField("Sở thích", text: $trip.preferences)
                Text("Đã chi \(trip.expenses.values.reduce(0, +).formatted()) ₫")
            }
            if !trip.stops.isEmpty {
                Section("Các điểm dừng") {
                    ForEach(trip.stops) { place in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(place.name).font(.headline)
                            Button("Chỉ đường") { place.navigate() }.buttonStyle(.borderless)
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
                    if trip.stops.count > 1 {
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
            Section("AI Planner") {
                Button("Gợi ý 3 phương án bằng Gemini") { Task { await generatePlan() } }
                    .disabled(planning || (trip.stops.isEmpty && results.isEmpty))
                if planning { ProgressView() }
                if !planText.isEmpty { Text(planText).textSelection(.enabled) }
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

    private var settings: some View {
        List {
            Section("Gemini") {
                SecureField("API key Google AI Studio", text: $key)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Lưu vào Keychain") {
                    do {
                        try GeminiKey.save(key.trimmingCharacters(in: .whitespacesAndNewlines))
                        key = ""
                        settingsMessage = "Đã lưu API key."
                    } catch { settingsMessage = error.localizedDescription }
                }
                .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Kiểm tra kết nối") {
                    Task {
                        do {
                            _ = try await Gemini.shared.generate("Trả lời đúng hai chữ OK.")
                            settingsMessage = "Gemini đã phản hồi."
                        } catch { settingsMessage = error.localizedDescription }
                    }
                }
                Button("Xóa API key", role: .destructive) {
                    do { try GeminiKey.remove(); settingsMessage = "Đã xóa API key." }
                    catch { settingsMessage = error.localizedDescription }
                }
                Text("Dùng key thuộc dự án Free tier. Hạn mức tại thiết bị là 4 lượt/phút và 15 lượt/24 giờ.")
                    .font(.footnote)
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

    private func generatePlan() async {
        planning = true
        recommendations = []
        planText = ""
        defer { planning = false }
        let places = Array((trip.stops.isEmpty ? results : trip.stops).prefix(12))
        let duration = trip.duration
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
        let now = Date()
        let end = now.addingTimeInterval(Double(trip.duration) * 60)
        let stops = trip.stops.prefix(8).map { place in
            HenDiActivityAttributes.Stop(emoji: "📍", name: place.name, address: place.address,
                latitude: place.latitude, longitude: place.longitude, startAt: now, endAt: end,
                durationMinutes: 0, fallbackTravelMinutesToNext: nil)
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
