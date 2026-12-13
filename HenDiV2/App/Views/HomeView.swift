import SwiftUI

struct HomeView: View {
    @ObservedObject var viewModel: HenDiViewModel
    @State private var showingAreaSheet = false
    @State private var heroPulse = false

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidAmbientBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        brandHeader
                        areaCard
                        budgetAndCompanionCard
                        interestsAndTransportCard
                        heroLaunchButton

                        if let active = viewModel.activePlan {
                            activePlanResumeCard(active)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }

                if viewModel.isGenerating {
                    generatingOverlay
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingAreaSheet) {
                AreaSelectorSheet(viewModel: viewModel)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                    heroPulse = true
                }
            }
        }
    }

    // MARK: - 1. Thương hiệu Hẹn Đi

    private var brandHeader: some View {
        HStack(spacing: 14) {
            Image("HenDiLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 56, height: 56)
                .clipShape(.rect(cornerRadius: 16, style: .continuous))
                .shadow(color: HenDiTheme.brandRose.opacity(0.22), radius: 10, x: 0, y: 4)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("Hẹn Đi")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    Text(GeminiKey.hasKey ? "AI Live" : "Smart")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(HenDiTheme.heroGradient, in: Capsule())
                        .foregroundStyle(.white)
                }
                Text("“Đi đâu? Ăn gì? Hẹn Đi lo!”")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                viewModel.selectedTab = .profile
            } label: {
                Image(systemName: GeminiKey.hasKey ? "sparkles" : "key.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(HenDiTheme.brandRose)
                    .frame(width: 40, height: 40)
                    .liquidGlassCard(cornerRadius: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cài đặt AI và hồ sơ")
        }
        .padding(.top, 4)
    }

    // MARK: - 2. Khu vực & Bán kính (3A)

    private var areaCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("1. Khu vực đi chơi", systemImage: "mappin.and.ellipse")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(HenDiTheme.brandRose)
                Spacer()
                Button {
                    showingAreaSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Text("Đổi khu vực")
                        Image(systemName: "chevron.right")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HenDiTheme.brandRose)
                }
                .buttonStyle(.plain)
            }

            Button {
                showingAreaSheet = true
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(HenDiTheme.brandRose.opacity(0.15))
                            .frame(width: 42, height: 42)
                        Image(systemName: viewModel.preferences.areaMode == .currentGPS ? "location.fill" : "building.2.fill")
                            .foregroundStyle(HenDiTheme.brandRose)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(viewModel.currentAreaSummaryTitle)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        Text(viewModel.preferences.areaMode == .currentGPS
                             ? "Tự động tìm quanh GPS · Nhấn để chọn Tỉnh/Quận khác"
                             : "Đã khóa khu vực đã chọn · Nhấn để đổi Tỉnh/Quận hoặc bật GPS")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "slider.horizontal.3")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                Text("Bán kính:")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(SearchRadius.allCases) { r in
                    GlassSelectionPill(
                        title: r.title,
                        isSelected: viewModel.preferences.radius == r
                    ) {
                        withAnimation(.snappy) {
                            viewModel.preferences.radius = r
                            viewModel.saveState()
                        }
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard()
    }

    // MARK: - 3. Ngân sách & Người đi cùng (3B)

    private var budgetAndCompanionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("2. Ngân sách / người", systemImage: "banknote.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(HenDiTheme.brandRose)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(BudgetTier.allCases) { tier in
                        GlassSelectionPill(
                            title: tier.title,
                            isSelected: viewModel.preferences.budget == tier
                        ) {
                            withAnimation(.snappy) {
                                viewModel.preferences.budget = tier
                                viewModel.saveState()
                            }
                        }
                    }
                }
            }

            Divider().opacity(0.35)

            HStack {
                Label("3. Đi cùng ai", systemImage: "person.2.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(HenDiTheme.brandRose)
                Spacer()
                Text("\(viewModel.preferences.peopleCount) người")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CompanionType.allCases) { comp in
                        GlassSelectionPill(
                            title: comp.title,
                            icon: comp.icon,
                            isSelected: viewModel.preferences.companion == comp
                        ) {
                            withAnimation(.snappy) {
                                viewModel.setCompanion(comp)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard()
    }

    // MARK: - 4. Sở thích & Phương tiện (3B)

    private var interestsAndTransportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("4. Sở thích hôm nay", systemImage: "heart.text.square.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(HenDiTheme.brandRose)
                Spacer()
                Button {
                    viewModel.selectedTab = .preferences
                } label: {
                    Text("Tùy chỉnh sâu →")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HenDiTheme.brandRose)
                }
                .buttonStyle(.plain)
            }

            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(InterestTag.allCases) { tag in
                    GlassSelectionPill(
                        title: tag.title,
                        emoji: tag.emoji,
                        isSelected: viewModel.preferences.interests.contains(tag)
                    ) {
                        withAnimation(.snappy) {
                            viewModel.toggleInterest(tag)
                        }
                    }
                }
            }

            Divider().opacity(0.35)

            HStack {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(TransportMode.allCases) { mode in
                            GlassSelectionPill(
                                title: mode.title,
                                icon: mode.icon,
                                isSelected: viewModel.preferences.transport == mode
                            ) {
                                withAnimation(.snappy) {
                                    viewModel.preferences.transport = mode
                                    viewModel.saveState()
                                }
                            }
                        }
                    }
                }

                Toggle(isOn: $viewModel.preferences.rainyDayMode) {
                    Label("Trời mưa", systemImage: "cloud.rain.fill")
                        .font(.caption.weight(.semibold))
                }
                .toggleStyle(.button)
                .tint(HenDiTheme.brandIndigo)
                .onChange(of: viewModel.preferences.rainyDayMode) { _, _ in
                    viewModel.saveState()
                }
            }
        }
        .padding(16)
        .liquidGlassCard()
    }

    // MARK: - 5. Điểm nhấn lớn nhất trang chủ: Nút HẸN ĐI NGAY (Section 2 & 4)

    private var heroLaunchButton: some View {
        Button {
            Task {
                await viewModel.generateFullDayItinerary()
            }
        } label: {
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles")
                        .font(.title2.weight(.bold))
                        .symbolEffect(.pulse)

                    Text("HẸN ĐI NGAY")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .tracking(1.1)

                    Image(systemName: "arrow.right.circle.fill")
                        .font(.title2.weight(.bold))
                }

                Text("Tự động lập lịch trình Sáng · Trưa · Chiều · Tối từ địa điểm thực tế")
                    .font(.caption.weight(.medium))
                    .opacity(0.92)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .padding(.horizontal, 18)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(HenDiTheme.heroGradient)
                    .overlay {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(.white.opacity(0.42), lineWidth: 1.4)
                    }
                    .shadow(
                        color: HenDiTheme.brandRose.opacity(heroPulse ? 0.48 : 0.28),
                        radius: heroPulse ? 24 : 14,
                        x: 0,
                        y: 10
                    )
            }
            .scaleEffect(heroPulse ? 1.01 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isGenerating)
        .padding(.vertical, 4)
        .accessibilityIdentifier("HenDiNgayHeroButton")
    }

    // MARK: - Thẻ Mở Nhanh Lịch Trình Đang Có

    private func activePlanResumeCard(_ plan: ItineraryPlan) -> some View {
        Button {
            viewModel.selectedTab = .itinerary
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(HenDiTheme.brandTeal.opacity(0.16))
                        .frame(width: 50, height: 50)
                    Image(systemName: "calendar.badge.clock")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(HenDiTheme.brandTeal)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Lịch trình đang mở")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(HenDiTheme.brandTeal)
                        .textCase(.uppercase)
                    Text(plan.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("\(plan.items.count) điểm dừng · \(HenDiFormat.vnd(plan.perPersonEstimatedCostVND))/người · \(String(format: "%.1f", plan.totalDistanceKm)) km")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right.circle.fill")
                    .font(.title3)
                    .foregroundStyle(HenDiTheme.brandTeal)
            }
            .padding(14)
            .liquidGlassCard(cornerRadius: 20, tint: HenDiTheme.brandTeal)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Overlay Tiến trình Lập lịch Thời gian Thực

    private var generatingOverlay: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                    .tint(HenDiTheme.brandRose)

                Text("Hẹn Đi đang lên lịch trình…")
                    .font(.headline.weight(.bold))

                Text(viewModel.progressMessage.isEmpty
                     ? "Đang kiểm chứng địa điểm thực tế và tối ưu quãng đường…"
                     : viewModel.progressMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(26)
            .frame(maxWidth: 320)
            .liquidGlassCard(cornerRadius: 28)
        }
    }
}
