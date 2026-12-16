import SwiftUI

struct ItineraryView: View {
    @ObservedObject var viewModel: HenDiViewModel
    @State private var customAIPrompt: String = ""
    @State private var showingAreaSheet = false

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidAmbientBackground()

                if let plan = viewModel.activePlan {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            if !viewModel.bannerNotice.isEmpty {
                                noticeBanner(viewModel.bannerNotice)
                            }

                            planSummaryDashboard(plan)
                            aiInteractiveBar(plan)

                            ForEach(DayPeriod.allCases) { period in
                                let periodItems = plan.items(for: period)
                                if !periodItems.isEmpty {
                                    periodSection(period: period, items: periodItems)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 36)
                    }
                } else {
                    emptyItineraryState
                }

                if viewModel.isModifying || viewModel.isGenerating {
                    modifyingToastOverlay
                }
            }
            .navigationTitle("Lịch trình")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let plan = viewModel.activePlan {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            showingAreaSheet = true
                        } label: {
                            Label("Khu vực", systemImage: "mappin.and.ellipse")
                                .font(.caption.weight(.semibold))
                        }
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button {
                            viewModel.toggleFavoriteActivePlan()
                        } label: {
                            Image(systemName: plan.isFavorite ? "heart.fill" : "heart")
                                .foregroundStyle(plan.isFavorite ? HenDiTheme.brandRose : .primary)
                        }
                        .accessibilityLabel("Lưu lịch trình yêu thích")

                        ShareLink(
                            item: StorageService.formatShareSummary(for: plan),
                            subject: Text(plan.title)
                        ) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Chia sẻ lịch trình")
                    }
                }
            }
            .sheet(isPresented: $showingAreaSheet) {
                AreaSelectorSheet(viewModel: viewModel)
            }
        }
    }

    // MARK: - Banner Thông báo Minh bạch

    private func noticeBanner(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkles.rectangle.stack.fill")
                .foregroundStyle(HenDiTheme.brandRose)
                .font(.subheadline)
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
            Spacer(minLength: 4)
            Button {
                withAnimation { viewModel.bannerNotice = "" }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .liquidGlassCard(cornerRadius: 16, tint: HenDiTheme.brandRose)
    }

    // MARK: - Thẻ Tổng Quan Lịch Trình Cả Ngày

    private func planSummaryDashboard(_ plan: ItineraryPlan) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Label("\(plan.areaTitle) · \(plan.radiusKm) km", systemImage: "mappin.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(HenDiTheme.brandRose)

                        if plan.rainyMode {
                            Label("Chế độ ngày mưa", systemImage: "cloud.rain.fill")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(HenDiTheme.brandIndigo.opacity(0.16), in: Capsule())
                                .foregroundStyle(HenDiTheme.brandIndigo)
                        }
                    }

                    Text(plan.title)
                        .font(.title3.weight(.bold))

                    Text(plan.sloganNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(plan.aiModelUsed != nil ? "Gemini AI" : "Smart Local")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(HenDiTheme.heroGradient, in: Capsule())
                    .foregroundStyle(.white)
            }

            HStack(spacing: 10) {
                metricBox(
                    icon: "banknote.fill",
                    label: "Dự kiến / người",
                    value: HenDiFormat.vnd(plan.perPersonEstimatedCostVND),
                    sub: "Tổng \(HenDiFormat.compactVND(plan.totalEstimatedCostVND))"
                )
                metricBox(
                    icon: plan.transport.icon,
                    label: "Tổng lộ trình",
                    value: String(format: "%.1f km", plan.totalDistanceKm),
                    sub: "~\(plan.totalTravelMinutes) phút đi"
                )
                metricBox(
                    icon: plan.companion.icon,
                    label: plan.companion.title,
                    value: "\(plan.peopleCount) người",
                    sub: HenDiFormat.dayLabel(plan.scheduledDate)
                )
            }

            HStack(spacing: 10) {
                Button {
                    viewModel.selectedTab = .map
                } label: {
                    Label("Bản đồ tuyến đường", systemImage: "map.fill")
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(HenDiTheme.heroGradient, in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.navigateFullPlanInGoogleMaps()
                } label: {
                    Label("Google Maps cả ngày", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    if viewModel.liveActivity == nil {
                        viewModel.startLiveActivity()
                    } else {
                        viewModel.stopLiveActivity()
                    }
                } label: {
                    Image(systemName: viewModel.liveActivity == nil ? "platter.filled.top.iphone" : "stop.circle.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(viewModel.liveActivity == nil ? HenDiTheme.brandRose : .red)
                        .padding(10)
                        .background(.thinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Bật hoặc tắt Live Activity")
            }

            if !viewModel.liveActivityStatus.isEmpty {
                Text(viewModel.liveActivityStatus)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .liquidGlassCard()
    }

    private func metricBox(icon: String, label: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(HenDiTheme.brandRose)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(sub)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Thanh AI Tương Tác Chỉnh Sửa Từng Phần (Section 3F)

    private func aiInteractiveBar(_ plan: ItineraryPlan) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("AI điều chỉnh linh hoạt (giữ nguyên các phần khác)", systemImage: "wand.and.stars")
                .font(.caption.weight(.bold))
                .foregroundStyle(HenDiTheme.brandRose)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    quickModifyChip(title: "Đổi vì trời mưa", emoji: "🌧️") {
                        Task { await viewModel.modifyActivePlan(.adaptForRain) }
                    }

                    quickModifyChip(title: "Giảm chi phí", emoji: "💸") {
                        Task { await viewModel.modifyActivePlan(.reduceCost) }
                    }

                    Menu {
                        ForEach(DayPeriod.allCases) { p in
                            Button("Thêm vào \(p.shortTitle)") {
                                Task { await viewModel.modifyActivePlan(.addFunActivity(period: p)) }
                            }
                        }
                    } label: {
                        chipLabel(title: "Thêm hoạt động thú vị", emoji: "✨")
                    }

                    Menu {
                        ForEach(DayPeriod.allCases) { p in
                            Button("Chỉ đổi \(p.shortTitle)") {
                                Task { await viewModel.modifyActivePlan(.regeneratePeriod(p)) }
                            }
                        }
                    } label: {
                        chipLabel(title: "Đổi riêng 1 buổi", emoji: "🔄")
                    }

                    quickModifyChip(title: "Tạo lịch trình mới", emoji: "🎲") {
                        Task { await viewModel.generateFullDayItinerary() }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Yêu cầu AI (vd: đổi buổi tối sang quán yên tĩnh)…", text: $customAIPrompt)
                    .font(.subheadline)
                    .submitLabel(.send)
                    .onSubmit {
                        submitCustomPrompt()
                    }

                Button {
                    submitCustomPrompt()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(
                            customAIPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? Color.secondary
                                : HenDiTheme.brandRose
                        )
                }
                .buttonStyle(.plain)
                .disabled(customAIPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isModifying)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func submitCustomPrompt() {
        let trimmed = customAIPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        customAIPrompt = ""
        Task {
            await viewModel.modifyActivePlan(.customPrompt(trimmed))
        }
    }

    private func quickModifyChip(title: String, emoji: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            chipLabel(title: title, emoji: emoji)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isModifying || viewModel.isGenerating)
    }

    private func chipLabel(title: String, emoji: String) -> some View {
        HStack(spacing: 5) {
            Text(emoji)
            Text(title)
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.thinMaterial, in: Capsule())
        .overlay {
            Capsule().strokeBorder(.primary.opacity(0.10), lineWidth: 1)
        }
    }

    // MARK: - Từng Khung Buổi Trong Ngày (SÁNG / TRƯA / CHIỀU / TỐI - Section 3C)

    private func periodSection(period: DayPeriod, items: [ItineraryItem]) -> some View {
        let accent = HenDiTheme.periodColor(period)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.18))
                        .frame(width: 36, height: 36)
                    Image(systemName: period.icon)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(period.headerTitle)
                        .font(.subheadline.weight(.heavy))
                        .tracking(0.8)
                        .foregroundStyle(accent)
                    Text(period.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    Task { await viewModel.modifyActivePlan(.regeneratePeriod(period)) }
                } label: {
                    Label("Đổi buổi này", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)

            ForEach(items) { item in
                ItineraryStopCard(
                    item: item,
                    accentColor: accent,
                    isPlaceSaved: viewModel.isPlaceFavorited(item.place),
                    onViewMap: { viewModel.focusStopOnMap(item) },
                    onNavigateDefault: { viewModel.navigateToPlace(item.place) },
                    onNavigateGoogle: { viewModel.navigateToPlace(item.place, overrideApp: .googleMaps) },
                    onNavigateApple: { viewModel.navigateToPlace(item.place, overrideApp: .appleMaps) },
                    onReplaceStop: { Task { await viewModel.modifyActivePlan(.replaceStop(itemID: item.id)) } },
                    onFindCloser: { Task { await viewModel.modifyActivePlan(.findCloser(itemID: item.id)) } },
                    onToggleSavePlace: { viewModel.toggleFavoritePlace(item.place) },
                    onToggleCompleted: { viewModel.toggleItemCompleted(item.id) }
                )
            }
        }
    }

    // MARK: - Trạng Thái Chưa Có Lịch Trình

    private var emptyItineraryState: some View {
        VStack(spacing: 18) {
            Image("HenDiLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .clipShape(.rect(cornerRadius: 24, style: .continuous))

            Text("Chưa có lịch trình nào đang mở")
                .font(.title3.weight(.bold))

            Text("Chọn khu vực, ngân sách, người đi cùng và nhấn HẸN ĐI NGAY để AI xây dựng trọn ngày đi chơi từ dữ liệu địa điểm thực tế.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            HStack(spacing: 12) {
                Button {
                    viewModel.selectedTab = .home
                } label: {
                    Label("Về Trang chủ", systemImage: "house.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    Task { await viewModel.generateFullDayItinerary() }
                } label: {
                    Label("Hẹn Đi Ngay", systemImage: "sparkles")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(HenDiTheme.heroGradient, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(28)
        .liquidGlassCard()
        .padding(20)
    }

    private var modifyingToastOverlay: some View {
        VStack {
            Spacer()
            HStack(spacing: 12) {
                ProgressView()
                    .tint(HenDiTheme.brandRose)
                Text(viewModel.progressMessage.isEmpty ? "Đang cập nhật lịch trình…" : viewModel.progressMessage)
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .liquidGlassCard(cornerRadius: 24)
            .padding(.bottom, 16)
        }
    }
}

// MARK: - Thẻ Chi Tiết Từng Điểm Dừng Trong Lịch Trình

private struct ItineraryStopCard: View {
    let item: ItineraryItem
    let accentColor: Color
    let isPlaceSaved: Bool
    let onViewMap: () -> Void
    let onNavigateDefault: () -> Void
    let onNavigateGoogle: () -> Void
    let onNavigateApple: () -> Void
    let onReplaceStop: () -> Void
    let onFindCloser: () -> Void
    let onToggleSavePlace: () -> Void
    let onToggleCompleted: () -> Void
    @State private var reasonExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Hàng 1: Khung giờ + Loại hoạt động + Yêu thích & Hoàn thành
            HStack {
                Text(HenDiFormat.timeRange(start: item.startTime, end: item.endTime))
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(accentColor.opacity(0.16), in: Capsule())
                    .foregroundStyle(accentColor)

                Text("\(item.role.emoji) \(item.role.title)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                Button(action: onToggleSavePlace) {
                    Image(systemName: isPlaceSaved ? "bookmark.fill" : "bookmark")
                        .font(.subheadline)
                        .foregroundStyle(isPlaceSaved ? HenDiTheme.brandRose : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Lưu địa điểm yêu thích")

                Button(action: onToggleCompleted) {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(item.isCompleted ? HenDiTheme.brandTeal : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Đánh dấu đã ghé")
            }

            // Hình ảnh địa điểm nếu có nguồn URL xác thực
            if let imgStr = item.place.imageURL, let url = URL(string: imgStr) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(height: 148)
                            .frame(maxWidth: .infinity)
                            .clipShape(.rect(cornerRadius: 16, style: .continuous))
                    }
                }
            }

            // Hàng 2: Tên địa điểm & Địa chỉ thực tế
            VStack(alignment: .leading, spacing: 4) {
                Text(item.place.name)
                    .font(.headline.weight(.bold))
                    .strikethrough(item.isCompleted)

                Label(item.place.address, systemImage: "mappin.and.ellipse")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Hàng 3: Khoảng cách, Thời gian di chuyển & Chi phí ước tính
            HStack(spacing: 10) {
                Label(
                    "\(String(format: "%.1f", item.distanceFromPreviousKm)) km · ~\(item.travelMinutesFromPrevious) phút",
                    systemImage: "location.north.line.fill"
                )
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(.thinMaterial, in: Capsule())

                Label(
                    HenDiFormat.vnd(item.estimatedCostTotalVND),
                    systemImage: "tag.fill"
                )
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(.thinMaterial, in: Capsule())

                if let hours = item.place.openingHours, !hours.isEmpty {
                    Label(hours, systemImage: "clock")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            // Hàng 4: Lý do đề xuất & Món/trải nghiệm nổi bật
            VStack(alignment: .leading, spacing: 4) {
                Text("💡 \(item.reason)")
                    .font(.subheadline)
                    .foregroundStyle(.primary.opacity(0.92))
                    .lineLimit(reasonExpanded ? nil : 3)
                    .fixedSize(horizontal: false, vertical: true)

                if item.reason.count > 120 {
                    Button(reasonExpanded ? "Thu gọn" : "Xem thêm") {
                        withAnimation(.easeInOut(duration: 0.2)) { reasonExpanded.toggle() }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(HenDiTheme.brandRose)
                    .buttonStyle(.plain)
                }

                if let mustTry = item.place.mustTry, !mustTry.isEmpty {
                    Text("✨ Nên thử: \(mustTry)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HenDiTheme.brandRose)
                }
            }

            // Hàng 5: Nhãn nguồn dữ liệu & thông tin chưa xác minh (Section 3D)
            HStack(spacing: 5) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.caption2)
                    .foregroundStyle(HenDiTheme.brandTeal)
                Text(item.place.verificationStatusLabel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Divider().opacity(0.3)

            // Hàng 6: Nút Xem bản đồ, Chỉ đường (Google/Apple Maps), Đổi điểm này, Tìm gần hơn
            HStack(spacing: 8) {
                Button(action: onViewMap) {
                    Label("Xem bản đồ", systemImage: "map")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                Menu {
                    Button {
                        onNavigateGoogle()
                    } label: {
                        Label("Chỉ đường bằng Google Maps", systemImage: "globe.asia.australia.fill")
                    }
                    Button {
                        onNavigateApple()
                    } label: {
                        Label("Chỉ đường bằng Apple Maps", systemImage: "map.fill")
                    }
                } label: {
                    Label("Chỉ đường", systemImage: "arrow.triangle.turn.up.right.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(HenDiTheme.heroGradient, in: Capsule())
                } primaryAction: {
                    onNavigateDefault()
                }

                Spacer(minLength: 0)

                Button(action: onReplaceStop) {
                    Label("Đổi quán", systemImage: "arrow.2.squarepath")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 8)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                Button(action: onFindCloser) {
                    Label("Gần hơn", systemImage: "scope")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 8)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22)
    }
}
