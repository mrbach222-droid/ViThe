import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ProfileView: View {
    private enum SectionTab: String, CaseIterable, Identifiable {
        case favorites = "Yêu thích"
        case history = "Lịch sử"
        case savedPlaces = "Quán lưu"
        case settings = "Cài đặt & AI"

        var id: String { rawValue }
    }

    @ObservedObject var viewModel: HenDiViewModel
    @State private var activeSection: SectionTab = .favorites

    // Gemini Keychain state
    @State private var geminiKeyInput = ""
    @State private var showGeminiKey = false
    @State private var isTestingGemini = false
    @State private var geminiStatusText = ""
    @State private var hasSavedGeminiKey = GeminiKey.hasKey

    // Optional Google Places Keychain state
    @State private var placesKeyInput = ""
    @State private var placesStatusText = ""
    @State private var hasSavedPlacesKey = (GooglePlacesKey.readOptional() != nil)

    // Menu / Review Photo Reader (kế thừa từ Hẹn Đi v2.0)
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var photoAnalysisResult = ""
    @State private var isReadingPhoto = false

    // Offline JSON Backup / Restore
    @State private var isExportingBackup = false
    @State private var isImportingBackup = false
    @State private var pendingRestoreState: HenDiPersistentState?
    @State private var confirmRestoreAlert = false
    @State private var backupMessage = ""

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidAmbientBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        profileSummaryHeader
                        sectionPicker

                        switch activeSection {
                        case .favorites:
                            favoritePlansSection
                        case .history:
                            historyPlansSection
                        case .savedPlaces:
                            savedPlacesSection
                        case .settings:
                            settingsAndAISection
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("Cá nhân")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                hasSavedGeminiKey = GeminiKey.hasKey
                hasSavedPlacesKey = (GooglePlacesKey.readOptional() != nil)
            }
            .fileExporter(
                isPresented: $isExportingBackup,
                document: HenDiBackupDocument(state: viewModel.currentStateSnapshot),
                contentType: .json,
                defaultFilename: "HenDi-Backup-v2"
            ) { result in
                switch result {
                case .success:
                    backupMessage = "Đã xuất tệp sao lưu lịch trình & yêu thích."
                case .failure(let err):
                    backupMessage = err.localizedDescription
                }
            }
            .fileImporter(
                isPresented: $isImportingBackup,
                allowedContentTypes: [.json]
            ) { result in
                do {
                    let url = try result.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let data = try Data(contentsOf: url)
                    guard data.count < 8_000_000 else {
                        backupMessage = "Tệp sao lưu quá lớn."
                        return
                    }
                    pendingRestoreState = try JSONDecoder().decode(HenDiPersistentState.self, from: data)
                    confirmRestoreAlert = true
                } catch {
                    backupMessage = "Không đọc được tệp sao lưu: \(error.localizedDescription)"
                }
            }
            .alert("Khôi phục dữ liệu Hẹn Đi?", isPresented: $confirmRestoreAlert) {
                Button("Khôi phục", role: .destructive) {
                    if let pendingRestoreState {
                        viewModel.restoreState(pendingRestoreState)
                        backupMessage = "Đã khôi phục dữ liệu thành công."
                    }
                    pendingRestoreState = nil
                }
                Button("Hủy", role: .cancel) {
                    pendingRestoreState = nil
                }
            } message: {
                Text("Lịch sử chuyến đi, lịch trình yêu thích và quán đã lưu hiện tại sẽ được thay bằng dữ liệu từ bản sao lưu.")
            }
            .task(id: selectedPhoto) {
                guard let selectedPhoto else { return }
                await analyzePhotoWithGemini(selectedPhoto)
            }
        }
    }

    // MARK: - Header Thống Kê Cá Nhân

    private var profileSummaryHeader: some View {
        HStack(spacing: 14) {
            Image("HenDiLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 58, height: 58)
                .clipShape(.rect(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("Hồ sơ Hẹn Đi")
                    .font(.title3.weight(.bold))
                Text("\(viewModel.favoritePlans.count) yêu thích · \(viewModel.historyPlans.count) chuyến đi · \(viewModel.favoritePlaces.count) quán lưu")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .liquidGlassCard()
    }

    private var sectionPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SectionTab.allCases) { tab in
                    GlassSelectionPill(
                        title: tab.rawValue,
                        isSelected: activeSection == tab
                    ) {
                        withAnimation(.snappy) {
                            activeSection = tab
                        }
                    }
                }
            }
        }
    }

    // MARK: - 1. Lịch Trình Yêu Thích (Section 3G)

    private var favoritePlansSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if viewModel.favoritePlans.isEmpty {
                emptyBox(
                    icon: "heart.circle.fill",
                    title: "Chưa có lịch trình yêu thích",
                    subtitle: "Nhấn biểu tượng trái tim ở góc phải màn hình Lịch trình để lưu lại những chuyến đi ưng ý nhất."
                )
            } else {
                ForEach(viewModel.favoritePlans) { plan in
                    savedPlanCard(
                        plan: plan,
                        deleteLabel: "Bỏ yêu thích",
                        onDelete: { viewModel.removeFavoritePlan(id: plan.id) }
                    )
                }
            }
        }
    }

    // MARK: - 2. Lịch Sử Các Chuyến Đi (Section 3G)

    private var historyPlansSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if viewModel.historyPlans.isEmpty {
                emptyBox(
                    icon: "clock.arrow.circlepath",
                    title: "Chưa có lịch sử chuyến đi",
                    subtitle: "Mọi lịch trình bạn tạo bằng nút HẸN ĐI NGAY sẽ tự động lưu tại đây để mở lại bất cứ lúc nào, kể cả khi mất mạng."
                )
            } else {
                ForEach(viewModel.historyPlans) { plan in
                    savedPlanCard(
                        plan: plan,
                        deleteLabel: "Xóa lịch trình",
                        onDelete: { viewModel.deleteHistoryPlan(id: plan.id) }
                    )
                }
            }
        }
    }

    private func savedPlanCard(
        plan: ItineraryPlan,
        deleteLabel: String,
        onDelete: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("\(plan.areaTitle) · \(plan.radiusKm) km", systemImage: "mappin.circle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(HenDiTheme.brandRose)
                Spacer()
                Text(HenDiFormat.dayLabel(plan.scheduledDate))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text(plan.title)
                .font(.headline.weight(.bold))

            Text("\(plan.items.count) hoạt động · \(HenDiFormat.vnd(plan.perPersonEstimatedCostVND))/người · \(String(format: "%.1f", plan.totalDistanceKm)) km")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Button {
                    viewModel.openPlan(plan)
                } label: {
                    Label("Mở lại lịch trình", systemImage: "arrow.up.right.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(HenDiTheme.heroGradient, in: Capsule())
                }
                .buttonStyle(.plain)

                ShareLink(item: StorageService.formatShareSummary(for: plan)) {
                    Label("Chia sẻ", systemImage: "square.and.arrow.up")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.subheadline)
                        .foregroundStyle(.red)
                        .padding(9)
                        .background(.thinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(deleteLabel)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    // MARK: - 3. Địa Điểm Yêu Thích Đã Lưu (Section 3G)

    private var savedPlacesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if viewModel.favoritePlaces.isEmpty {
                emptyBox(
                    icon: "bookmark.circle.fill",
                    title: "Chưa lưu địa điểm nào",
                    subtitle: "Nhấn biểu tượng đánh dấu trên từng địa điểm trong Lịch trình để lưu lại quán ăn, cà phê hoặc điểm tham quan yêu thích."
                )
            } else {
                ForEach(viewModel.favoritePlaces) { place in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(place.name)
                            .font(.headline.weight(.bold))
                        Text(place.address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(place.verificationStatusLabel)
                            .font(.caption2)
                            .foregroundStyle(HenDiTheme.brandTeal)

                        HStack(spacing: 10) {
                            Button {
                                viewModel.navigateToPlace(place, overrideApp: .googleMaps)
                            } label: {
                                Label("Google Maps", systemImage: "location.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(HenDiTheme.heroGradient, in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Button {
                                viewModel.navigateToPlace(place, overrideApp: .appleMaps)
                            } label: {
                                Label("Apple Maps", systemImage: "map.fill")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(.thinMaterial, in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Spacer()

                            Button(role: .destructive) {
                                viewModel.toggleFavoritePlace(place)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.red)
                                    .padding(8)
                                    .background(.thinMaterial, in: Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 20)
                }
            }
        }
    }

    // MARK: - 4. Cài Đặt AI, Bản Đồ & Sao Lưu Ngoại Tuyến (Section 5)

    private var settingsAndAISection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Khối Gemini AI Studio
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Google Gemini AI (0đ Free Tier)", systemImage: "sparkles")
                        .font(.headline)
                    Spacer()
                    Text(hasSavedGeminiKey ? "Đã kết nối" : "Chưa nhập khóa")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(hasSavedGeminiKey ? HenDiTheme.brandTeal.opacity(0.18) : Color.secondary.opacity(0.16), in: Capsule())
                        .foregroundStyle(hasSavedGeminiKey ? HenDiTheme.brandTeal : .secondary)
                }

                Text("Ứng dụng không hardcode API Key để bảo vệ tài khoản của bạn. Dán khóa miễn phí từ Google AI Studio vào Keychain trên máy để kích hoạt AI lập lịch trình & đọc ảnh menu.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    Group {
                        if showGeminiKey {
                            TextField("Dán API Key Google AI Studio…", text: $geminiKeyInput)
                        } else {
                            SecureField("Dán API Key Google AI Studio…", text: $geminiKeyInput)
                        }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.subheadline)

                    Button {
                        showGeminiKey.toggle()
                    } label: {
                        Image(systemName: showGeminiKey ? "eye.slash" : "eye")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                HStack(spacing: 10) {
                    Button {
                        if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !clip.isEmpty {
                            geminiKeyInput = clip
                        } else {
                            geminiStatusText = "Clipboard hiện chưa có nội dung."
                        }
                    } label: {
                        Label("Dán", systemImage: "doc.on.clipboard")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(.thinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        verifyAndSaveGeminiKey()
                    } label: {
                        HStack(spacing: 6) {
                            if isTestingGemini {
                                ProgressView().controlSize(.small).tint(.white)
                            } else {
                                Image(systemName: "checkmark.shield.fill")
                            }
                            Text(geminiKeyInput.isEmpty && hasSavedGeminiKey ? "Kiểm tra kết nối" : "Lưu & Kiểm tra thật")
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(HenDiTheme.heroGradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isTestingGemini)

                    if hasSavedGeminiKey {
                        Button(role: .destructive) {
                            try? GeminiKey.remove()
                            hasSavedGeminiKey = false
                            geminiStatusText = "Đã xóa Gemini API Key khỏi thiết bị."
                        } label: {
                            Text("Xóa")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.red)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                                .background(.thinMaterial, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                if !geminiStatusText.isEmpty {
                    Text(geminiStatusText)
                        .font(.caption)
                        .foregroundStyle(HenDiTheme.brandRose)
                }

                Link(destination: URL(string: "https://aistudio.google.com/apikey")!) {
                    Label("Lấy khóa miễn phí tại Google AI Studio →", systemImage: "safari")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HenDiTheme.brandRose)
                }
            }
            .padding(18)
            .liquidGlassCard()

            // Khối Google Places Tùy chọn (Mặc định 0đ với OSM + Apple MapKit)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Nguồn dữ liệu địa điểm thực tế", systemImage: "globe.asia.australia.fill")
                        .font(.headline)
                    Spacer()
                    Text(hasSavedPlacesKey ? "OSM + MapKit + Google" : "OSM + MapKit (0đ)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(HenDiTheme.brandTeal)
                }

                Text("Mặc định Hẹn Đi kết hợp miễn phí OpenStreetMap Overpass + Apple MapKit + Dữ liệu xác minh lưu cục bộ (chi phí 0đ). Nếu có khóa Google Places API (New), bạn có thể nhập thêm dưới đây:")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    SecureField("Khóa Google Places API (tùy chọn)…", text: $placesKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.subheadline)
                        .padding(11)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Button("Lưu") {
                        let clean = placesKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !clean.isEmpty else { return }
                        _ = GooglePlacesKey.save(clean)
                        placesKeyInput = ""
                        hasSavedPlacesKey = true
                        placesStatusText = "Đã lưu khóa Google Places bổ sung."
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(HenDiTheme.heroGradient, in: Capsule())
                    .foregroundStyle(.white)
                    .buttonStyle(.plain)

                    if hasSavedPlacesKey {
                        Button("Xóa") {
                            GooglePlacesKey.remove()
                            hasSavedPlacesKey = false
                            placesStatusText = "Đã xóa khóa Google Places, quay về OSM + Apple MapKit 0đ."
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                        .buttonStyle(.plain)
                    }
                }

                if !placesStatusText.isEmpty {
                    Text(placesStatusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(18)
            .liquidGlassCard()

            // Khối Đọc ảnh Menu / Review bằng Gemini Vision
            VStack(alignment: .leading, spacing: 10) {
                Label("Đọc ảnh thực đơn / review bằng AI", systemImage: "camera.viewfinder")
                    .font(.headline)

                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label(isReadingPhoto ? "Đang phân tích ảnh…" : "Chọn ảnh menu hoặc review quán", systemImage: "photo.on.rectangle.angled")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                if !photoAnalysisResult.isEmpty {
                    Text(photoAnalysisResult)
                        .font(.caption)
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(18)
            .liquidGlassCard()

            // Khối Sao lưu & Khôi phục JSON Ngoại tuyến
            VStack(alignment: .leading, spacing: 10) {
                Label("Sao lưu & Khôi phục dữ liệu ngoại tuyến", systemImage: "externaldrive.fill.badge.checkmark")
                    .font(.headline)

                HStack(spacing: 10) {
                    Button {
                        isExportingBackup = true
                    } label: {
                        Label("Xuất tệp JSON", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(.thinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        isImportingBackup = true
                    } label: {
                        Label("Khôi phục JSON", systemImage: "square.and.arrow.down")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(.thinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if !backupMessage.isEmpty {
                    Text(backupMessage)
                        .font(.caption)
                        .foregroundStyle(HenDiTheme.brandTeal)
                }
            }
            .padding(18)
            .liquidGlassCard()
        }
    }

    // MARK: - Helpers

    private func emptyBox(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 42))
                .foregroundStyle(HenDiTheme.heroGradient)
            Text(title)
                .font(.headline.weight(.bold))
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .liquidGlassCard()
    }

    private func verifyAndSaveGeminiKey() {
        let candidate = geminiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !candidate.isEmpty && (candidate.count < 20 || candidate.contains(where: \.isWhitespace)) {
            geminiStatusText = "Khóa chưa đúng định dạng. Hãy dán nguyên API Key từ Google AI Studio (không kèm khoảng trắng)."
            return
        }
        isTestingGemini = true
        geminiStatusText = "Đang gọi thử API Gemini thực tế…"

        Task {
            defer { isTestingGemini = false }
            do {
                let res = try await Gemini.shared.generateWithModel(
                    "Chỉ trả lời đúng 1 từ: OK",
                    maxTokens: 16,
                    testingKey: candidate.isEmpty ? nil : candidate
                )
                if !candidate.isEmpty {
                    let inKeychain = try GeminiKey.save(candidate)
                    geminiKeyInput = ""
                    showGeminiKey = false
                    hasSavedGeminiKey = true
                    geminiStatusText = inKeychain
                        ? "✅ Đã kết nối thành công (\(res.model)) & lưu khóa an toàn vào Keychain."
                        : "✅ Đã kết nối thành công (\(res.model)). Khóa được giữ trong phiên làm việc hiện tại."
                } else {
                    geminiStatusText = "✅ Kết nối Gemini hoạt động tốt (\(res.model))."
                }
            } catch {
                geminiStatusText = error.localizedDescription
            }
        }
    }

    private func analyzePhotoWithGemini(_ item: PhotosPickerItem) async {
        isReadingPhoto = true
        photoAnalysisResult = "Đang trích xuất nội dung ảnh…"
        defer { isReadingPhoto = false }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                photoAnalysisResult = "Không đọc được dữ liệu hình ảnh."
                return
            }
            let scale = min(1.0, 1500.0 / max(image.size.width, image.size.height))
            let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1
            let jpeg = UIGraphicsImageRenderer(size: targetSize, format: fmt).jpegData(withCompressionQuality: 0.75) { _ in
                image.draw(in: CGRect(origin: .zero, size: targetSize))
            }
            let text = try await Gemini.shared.generate(
                "Trích xuất thực đơn, mức giá hoặc điểm chính trên ảnh bằng tiếng Việt ngắn gọn. Chữ mờ hoặc không thấy giá thì ghi rõ chưa xác minh, tuyệt đối không tự đoán.",
                image: jpeg
            )
            photoAnalysisResult = text
        } catch {
            photoAnalysisResult = error.localizedDescription
        }
    }
}
