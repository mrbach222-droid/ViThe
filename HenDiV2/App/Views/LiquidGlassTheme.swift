import CoreLocation
import SwiftUI

// MARK: - Hệ thống Thiết kế Liquid Glass Thương mại của Hẹn Đi

enum HenDiTheme {
    static let brandRose = Color(red: 0.95, green: 0.26, blue: 0.43)
    static let brandCoral = Color(red: 0.99, green: 0.45, blue: 0.36)
    static let brandAmber = Color(red: 0.96, green: 0.63, blue: 0.20)
    static let brandTeal = Color(red: 0.13, green: 0.66, blue: 0.62)
    static let brandIndigo = Color(red: 0.35, green: 0.38, blue: 0.86)

    // Giữ nguyên 100% bảng màu nhận diện Splash Screen gốc của Hẹn Đi
    static let splashBlush = Color(red: 1.00, green: 0.79, blue: 0.79)
    static let splashInk = Color(red: 0.25, green: 0.12, blue: 0.18)

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: [brandRose, brandCoral],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func periodColor(_ period: DayPeriod) -> Color {
        switch period {
        case .morning: brandAmber
        case .noon: brandCoral
        case .afternoon: brandTeal
        case .evening: brandIndigo
        }
    }
}

// MARK: - Định dạng Tiền tệ & Thời gian

enum HenDiFormat {
    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "vi_VN")
        df.dateFormat = "HH:mm"
        return df
    }()

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "vi_VN")
        df.dateFormat = "EEEE, dd/MM"
        return df
    }()

    static func vnd(_ amount: Int) -> String {
        if amount <= 0 { return "Miễn phí" }
        return "\(amount.formatted(.number.locale(Locale(identifier: "vi_VN"))))đ"
    }

    static func compactVND(_ amount: Int) -> String {
        if amount <= 0 { return "0đ" }
        if amount >= 1_000_000 {
            let m = Double(amount) / 1_000_000.0
            return String(format: "%.2f tr", m).replacingOccurrences(of: ".00", with: "")
        }
        return "\(amount / 1_000)k"
    }

    static func timeRange(start: Date, end: Date) -> String {
        "\(timeFormatter.string(from: start)) – \(timeFormatter.string(from: end))"
    }

    static func time(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }

    static func dayLabel(_ date: Date) -> String {
        dateFormatter.string(from: date).capitalized
    }
}

// MARK: - Nền Liquid Ambient Có Chiều Sâu (Thích ứng Sáng / Tối)

struct LiquidAmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            (colorScheme == .dark
                ? Color(red: 0.06, green: 0.06, blue: 0.09)
                : Color(red: 0.97, green: 0.96, blue: 0.98))
                .ignoresSafeArea()

            GeometryReader { proxy in
                let w = proxy.size.width
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                HenDiTheme.brandRose.opacity(colorScheme == .dark ? 0.22 : 0.16),
                                .clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: w * 0.72
                        )
                    )
                    .frame(width: w * 1.1, height: w * 1.1)
                    .offset(x: -w * 0.32, y: -w * 0.25)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                HenDiTheme.brandCoral.opacity(colorScheme == .dark ? 0.16 : 0.13),
                                .clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: w * 0.65
                        )
                    )
                    .frame(width: w * 0.95, height: w * 0.95)
                    .offset(x: w * 0.38, y: w * 0.18)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Liquid Glass Card & Chip Modifiers

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var tintColor: Color? = nil
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        if let tintColor {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .fill(tintColor.opacity(colorScheme == .dark ? 0.12 : 0.07))
                        }
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(colorScheme == .dark ? 0.28 : 0.72),
                                        .white.opacity(colorScheme == .dark ? 0.06 : 0.18),
                                        HenDiTheme.brandRose.opacity(colorScheme == .dark ? 0.18 : 0.12)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(
                        color: .black.opacity(colorScheme == .dark ? 0.32 : 0.06),
                        radius: 16,
                        x: 0,
                        y: 8
                    )
            }
    }
}

extension View {
    func liquidGlassCard(cornerRadius: CGFloat = 24, tint: Color? = nil) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tintColor: tint))
    }
}

struct GlassSelectionPill: View {
    let title: String
    var icon: String? = nil
    var emoji: String? = nil
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let emoji {
                    Text(emoji)
                        .font(.subheadline)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.caption.weight(.semibold))
                }
                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .foregroundStyle(isSelected ? .white : .primary)
            .background {
                Capsule(style: .continuous)
                    .fill(
                        isSelected
                            ? AnyShapeStyle(HenDiTheme.heroGradient)
                            : AnyShapeStyle(.ultraThinMaterial)
                    )
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(
                                isSelected
                                    ? .white.opacity(0.35)
                                    : .primary.opacity(colorScheme == .dark ? 0.16 : 0.10),
                                lineWidth: 1
                            )
                    }
                    .shadow(
                        color: isSelected ? HenDiTheme.brandRose.opacity(0.30) : .clear,
                        radius: 8,
                        x: 0,
                        y: 4
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - FlowLayout Tự Động Xuống Dòng Tương Thích Mọi Kích Thước iPhone

struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                maxRowWidth = max(maxRowWidth, currentX - spacing)
                currentX = 0
                currentY += rowHeight + lineSpacing
                rowHeight = 0
            }
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        maxRowWidth = max(maxRowWidth, max(0, currentX - spacing))
        return CGSize(width: proposal.width ?? maxRowWidth, height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + lineSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Splash Screen Giữ Nguyên Thương Hiệu & Logo Gốc Của Hẹn Đi

struct HenDiSplashView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            HenDiTheme.splashBlush.ignoresSafeArea()

            Circle()
                .fill(.white.opacity(0.35))
                .frame(width: 320, height: 320)
                .blur(radius: 28)
                .offset(y: -60)

            VStack(spacing: 10) {
                Image("HenDiLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 236, height: 236)
                    .clipShape(.rect(cornerRadius: 34, style: .continuous))
                    .shadow(color: HenDiTheme.splashInk.opacity(0.14), radius: 18, x: 0, y: 10)
                    .scaleEffect(appeared ? 1.0 : 0.92)

                Text("Hẹn Đi")
                    .font(.system(size: 36, weight: .bold, design: .rounded))

                Text("LÊ NGỌC BÁCH")
                    .font(.subheadline.bold())
                    .tracking(4)
                    .opacity(0.85)

                Text("Đi đâu? Ăn gì? Hẹn Đi lo!")
                    .font(.title3.weight(.semibold))
                    .padding(.top, 10)
            }
            .foregroundStyle(HenDiTheme.splashInk)
            .opacity(appeared ? 1 : 0.4)
        }
        .accessibilityElement(children: .combine)
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                appeared = true
            }
        }
    }
}

// MARK: - Sheet Chọn Khu Vực & Bán Kính Dùng Chung (Thay đổi bất cứ lúc nào - 3A)

struct AreaSelectorSheet: View {
    @ObservedObject var viewModel: HenDiViewModel
    @ObservedObject var locationService: LocationService
    @Environment(\.dismiss) private var dismiss

    init(viewModel: HenDiViewModel) {
        self.viewModel = viewModel
        self.locationService = viewModel.locationService
    }

    private var selectedProvince: ProvinceOption {
        VietnamRegionCatalog.province(id: viewModel.preferences.selectedProvinceID)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidAmbientBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Chế độ định vị
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Phương thức chọn khu vực", systemImage: "location.circle.fill")
                                .font(.headline)

                            HStack(spacing: 10) {
                                ForEach(AreaMode.allCases) { mode in
                                    GlassSelectionPill(
                                        title: mode.rawValue,
                                        icon: mode == .currentGPS ? "location.fill" : "map.fill",
                                        isSelected: viewModel.preferences.areaMode == mode
                                    ) {
                                        withAnimation(.snappy) {
                                            viewModel.preferences.areaMode = mode
                                            if mode == .currentGPS {
                                                locationService.requestPermissionAndLocate()
                                            }
                                            viewModel.saveState()
                                        }
                                    }
                                }
                            }

                            if viewModel.preferences.areaMode == .currentGPS {
                                HStack(spacing: 12) {
                                    Image(systemName: locationService.currentLocation != nil ? "checkmark.seal.fill" : "antenna.radiowaves.left.and.right")
                                        .foregroundStyle(locationService.currentLocation != nil ? HenDiTheme.brandTeal : HenDiTheme.brandRose)
                                        .font(.title3)

                                    VStack(alignment: .leading, spacing: 3) {
                                        if locationService.isLocating {
                                            Text("Đang lấy tọa độ GPS chính xác…")
                                                .font(.subheadline.weight(.medium))
                                        } else if !locationService.detectedAreaLabel.isEmpty {
                                            Text(locationService.detectedAreaLabel)
                                                .font(.subheadline.weight(.semibold))
                                            Text("Đã khóa tâm tìm kiếm theo vị trí hiện tại của bạn")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        } else if locationService.currentLocation != nil {
                                            Text("Đã nhận tín hiệu GPS")
                                                .font(.subheadline.weight(.semibold))
                                        } else {
                                            Text("Nhấn «Lấy GPS ngay» để cấp quyền vị trí")
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Button {
                                        locationService.requestPermissionAndLocate()
                                    } label: {
                                        Label("Lấy GPS", systemImage: "location.north.circle.fill")
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(HenDiTheme.heroGradient, in: Capsule())
                                            .foregroundStyle(.white)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(12)
                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                                if !locationService.statusMessage.isEmpty {
                                    Text(locationService.statusMessage)
                                        .font(.caption)
                                        .foregroundStyle(HenDiTheme.brandRose)
                                }
                            }
                        }
                        .padding(18)
                        .liquidGlassCard()

                        // Chọn Tỉnh/Thành phố & Quận/Huyện hoặc Phường/Xã
                        VStack(alignment: .leading, spacing: 14) {
                            Label("Tỉnh / Thành phố & Quận / Huyện", systemImage: "building.2.crop.circle.fill")
                                .font(.headline)

                            Text("Chọn tỉnh/thành phố:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            FlowLayout(spacing: 8, lineSpacing: 8) {
                                ForEach(VietnamRegionCatalog.provinces) { province in
                                    GlassSelectionPill(
                                        title: province.name,
                                        isSelected: viewModel.preferences.selectedProvinceID == province.id && viewModel.preferences.areaMode == .manualArea
                                    ) {
                                        withAnimation(.snappy) {
                                            viewModel.preferences.areaMode = .manualArea
                                            viewModel.selectProvince(province.id)
                                        }
                                    }
                                }
                            }

                            Divider().opacity(0.4)

                            Text("Quận / Huyện tại \(selectedProvince.name):")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            FlowLayout(spacing: 8, lineSpacing: 8) {
                                ForEach(selectedProvince.districts) { district in
                                    GlassSelectionPill(
                                        title: district.name,
                                        isSelected: viewModel.preferences.selectedDistrictID == district.id && viewModel.preferences.areaMode == .manualArea
                                    ) {
                                        withAnimation(.snappy) {
                                            viewModel.preferences.areaMode = .manualArea
                                            viewModel.preferences.selectedDistrictID = district.id
                                            viewModel.preferences.customAreaQuery = ""
                                            viewModel.saveState()
                                        }
                                    }
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Hoặc nhập cụ thể Phường / Xã / Khu phố:")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)

                                HStack {
                                    Image(systemName: "magnifyingglass")
                                        .foregroundStyle(.secondary)
                                    TextField("Ví dụ: Phường Mộ Lao, Thảo Điền, Phố cổ…", text: $viewModel.preferences.customAreaQuery)
                                        .textInputAutocapitalization(.words)
                                        .onChange(of: viewModel.preferences.customAreaQuery) { _, newValue in
                                            if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                                viewModel.preferences.areaMode = .manualArea
                                            }
                                            viewModel.saveState()
                                        }
                                    if !viewModel.preferences.customAreaQuery.isEmpty {
                                        Button {
                                            viewModel.preferences.customAreaQuery = ""
                                            viewModel.saveState()
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .padding(12)
                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                        .padding(18)
                        .liquidGlassCard()

                        // Bán kính tìm kiếm 3km, 5km, 10km, 20km
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Bán kính giới hạn địa điểm", systemImage: "circle.dashed")
                                .font(.headline)

                            Text("Hẹn Đi chỉ đề xuất địa điểm nằm trong bán kính đã chọn, tuyệt đối không gợi ý quá xa.")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            HStack(spacing: 10) {
                                ForEach(SearchRadius.allCases) { radius in
                                    GlassSelectionPill(
                                        title: radius.title,
                                        isSelected: viewModel.preferences.radius == radius
                                    ) {
                                        withAnimation(.snappy) {
                                            viewModel.preferences.radius = radius
                                            viewModel.saveState()
                                        }
                                    }
                                }
                            }
                        }
                        .padding(18)
                        .liquidGlassCard()
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Chọn khu vực")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") {
                        viewModel.saveState()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
