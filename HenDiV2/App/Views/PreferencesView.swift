import SwiftUI

struct PreferencesView: View {
    @ObservedObject var viewModel: HenDiViewModel
    @State private var showingAreaSheet = false

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidAmbientBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        areaAndDateSection
                        budgetSection
                        companionSection
                        interestsSection
                        transportAndMapsSection
                        customNoteSection
                        applyAndGenerateButton
                    }
                    .padding(16)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Tùy chỉnh sở thích")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showingAreaSheet) {
                AreaSelectorSheet(viewModel: viewModel)
            }
        }
    }

    private var areaAndDateSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Khu vực & Thời gian khởi hành", systemImage: "calendar.badge.plus")
                .font(.headline)

            Button {
                showingAreaSheet = true
            } label: {
                HStack {
                    Image(systemName: "mappin.circle.fill")
                        .font(.title3)
                        .foregroundStyle(HenDiTheme.brandRose)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(viewModel.currentAreaSummaryTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text("Nhấn để thay đổi Tỉnh/Thành phố, Quận/Huyện hoặc bán kính")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            DatePicker(
                "Ngày đi chơi",
                selection: $viewModel.preferences.departureDate,
                displayedComponents: [.date]
            )
            .font(.subheadline.weight(.medium))
            .tint(HenDiTheme.brandRose)
            .onChange(of: viewModel.preferences.departureDate) { _, _ in
                viewModel.saveState()
            }

            Toggle(isOn: $viewModel.preferences.rainyDayMode) {
                VStack(alignment: .leading, spacing: 2) {
                    Label("Chế độ dự phòng trời mưa", systemImage: "cloud.rain.fill")
                        .font(.subheadline.weight(.semibold))
                    Text("Ưu tiên quán cà phê, bảo tàng, TTTM, nhà hàng có mái che")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(HenDiTheme.brandRose)
            .onChange(of: viewModel.preferences.rainyDayMode) { _, _ in
                viewModel.saveState()
            }
        }
        .padding(18)
        .liquidGlassCard()
    }

    private var budgetSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Ngân sách dự kiến / người", systemImage: "creditcard.fill")
                .font(.headline)

            Text("Chi phí được phân bổ hợp lý cho 4 khung Sáng · Trưa · Chiều · Tối.")
                .font(.caption)
                .foregroundStyle(.secondary)

            FlowLayout(spacing: 8, lineSpacing: 8) {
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
        .padding(18)
        .liquidGlassCard()
    }

    private var companionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Người đi cùng & Số lượng", systemImage: "person.2.wave.2.fill")
                .font(.headline)

            FlowLayout(spacing: 8, lineSpacing: 8) {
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

            Stepper(value: $viewModel.preferences.peopleCount, in: 1...30) {
                HStack {
                    Text("Số người tham gia:")
                        .font(.subheadline)
                    Text("\(viewModel.preferences.peopleCount) người")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(HenDiTheme.brandRose)
                }
            }
            .onChange(of: viewModel.preferences.peopleCount) { _, _ in
                viewModel.saveState()
            }

            Text("Phong cách gợi ý: \(viewModel.preferences.companion.promptHint).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .liquidGlassCard()
    }

    private var interestsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("10 nhóm sở thích trải nghiệm", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Text("Đã chọn \(viewModel.preferences.interests.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HenDiTheme.brandRose)
            }

            Text("AI kết hợp đa dạng ăn uống, cà phê, tham quan và giải trí dựa trên các thẻ bạn chọn.")
                .font(.caption)
                .foregroundStyle(.secondary)

            FlowLayout(spacing: 8, lineSpacing: 10) {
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
        }
        .padding(18)
        .liquidGlassCard()
    }

    private var transportAndMapsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Phương tiện & Ứng dụng chỉ đường", systemImage: "scooter")
                .font(.headline)

            FlowLayout(spacing: 8, lineSpacing: 8) {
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

            Divider().opacity(0.35)

            Text("Ứng dụng mở chỉ đường mặc định:")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ForEach(MapAppPreference.allCases) { app in
                    GlassSelectionPill(
                        title: app.title,
                        icon: app == .googleMaps ? "globe.asia.australia.fill" : "map.fill",
                        isSelected: viewModel.preferences.preferredMapApp == app
                    ) {
                        withAnimation(.snappy) {
                            viewModel.preferences.preferredMapApp = app
                            viewModel.saveState()
                        }
                    }
                }
            }

            Text("Không bắt buộc cài sẵn Google Maps — nếu máy chưa cài, Hẹn Đi tự mở bản đồ chỉ đường trình duyệt hoặc Apple Maps.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .liquidGlassCard()
    }

    private var customNoteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Ghi chú riêng cho AI (tùy chọn)", systemImage: "text.bubble.fill")
                .font(.headline)

            TextField(
                "Ví dụ: thích quán yên tĩnh, không ăn cay, ưu tiên view hồ hoàng hôn…",
                text: $viewModel.preferences.customNote,
                axis: .vertical
            )
            .lineLimit(2...4)
            .padding(12)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .onChange(of: viewModel.preferences.customNote) { _, _ in
                viewModel.saveState()
            }
        }
        .padding(18)
        .liquidGlassCard()
    }

    private var applyAndGenerateButton: some View {
        Button {
            Task {
                await viewModel.generateFullDayItinerary()
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                Text("Áp dụng & Hẹn Đi Ngay")
                    .font(.headline.weight(.bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(HenDiTheme.heroGradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: HenDiTheme.brandRose.opacity(0.32), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isGenerating)
    }
}
