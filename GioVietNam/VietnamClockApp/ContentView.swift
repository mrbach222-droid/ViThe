import SwiftUI

struct ContentView: View {
    @StateObject private var activityManager = LiveActivityManager()
    @State private var selectedTheme: DynamicTheme = .vietnam

    var body: some View {
        ZStack {
            background

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    header
                    islandPreview
                    clockCard
                    themePicker
                    controlCard
                    noteCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 32)
            }
        }
        .task {
            activityManager.refresh()
            if let active = activityManager.activeTheme {
                selectedTheme = active
            }
        }
    }

    private var background: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            LinearGradient(
                colors: selectedTheme.colors.map { $0.opacity(0.30) } + [Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(selectedTheme.accent.opacity(0.22))
                .frame(width: 300, height: 300)
                .blur(radius: 90)
                .offset(x: -130, y: -280)

            Circle()
                .fill(selectedTheme.secondary.opacity(0.18))
                .frame(width: 280, height: 280)
                .blur(radius: 100)
                .offset(x: 150, y: 230)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(.white.opacity(0.10))
                    .frame(width: 44, height: 44)
                Text("🇻🇳")
                    .font(.system(size: 25))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("GIỜ VIỆT NAM")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .tracking(1.4)
                Text("Dynamic Island Studio")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if activityManager.isRunning {
                Text("LIVE")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.green, in: Capsule())
            }
        }
    }

    private var islandPreview: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("PREVIEW")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(selectedTheme.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(selectedTheme.accent)
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: selectedTheme.colors,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 32, height: 32)

                        Image(systemName: selectedTheme.symbol)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.black.opacity(selectedTheme == .glass ? 0.75 : 0.88))
                            .symbolEffect(.pulse, options: .repeating)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.date, format: VietnamTimeFormat.clock)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("UTC+7 • \(selectedTheme.name)")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 4)

                    Text(selectedTheme.glyph)
                        .font(.system(size: 18, weight: .bold))
                }
                .padding(.horizontal, 15)
                .frame(height: 66)
                .background(Color.black, in: Capsule())
                .overlay {
                    Capsule()
                        .stroke(
                            LinearGradient(
                                colors: selectedTheme.colors.map { $0.opacity(0.70) },
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: selectedTheme.accent.opacity(0.26), radius: 18)
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        }
    }

    private var clockCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 8) {
                Text(context.date, format: VietnamTimeFormat.clock)
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.72)
                    .lineLimit(1)

                Text(context.date, format: VietnamTimeFormat.date)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)

                Text("Asia/Ho_Chi_Minh  •  UTC+7")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(.white.opacity(0.10), lineWidth: 1)
            }
        }
    }

    private var themePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("HIỆU ỨNG DYNAMIC")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("\(DynamicTheme.allCases.count) kiểu")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 11) {
                    ForEach(DynamicTheme.allCases) { theme in
                        Button {
                            withAnimation(.snappy(duration: 0.28)) {
                                selectedTheme = theme
                            }

                            if activityManager.isRunning {
                                Task { await activityManager.apply(theme: theme) }
                            }
                        } label: {
                            ThemeCard(theme: theme, selected: selectedTheme == theme)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var controlCard: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    if activityManager.isRunning {
                        await activityManager.stop()
                    } else {
                        await activityManager.start(theme: selectedTheme)
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: activityManager.isRunning ? "stop.circle.fill" : "waveform.path.ecg.rectangle.fill")
                    Text(activityManager.isRunning ? "Tắt Dynamic Island" : "Bật \(selectedTheme.name)")
                }
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
            .buttonStyle(.plain)
            .foregroundStyle(activityManager.isRunning ? Color.white : Color.black)
            .background(
                activityManager.isRunning
                    ? AnyShapeStyle(Color.red.opacity(0.86))
                    : AnyShapeStyle(LinearGradient(colors: selectedTheme.colors, startPoint: .leading, endPoint: .trailing)),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )

            Text(activityManager.message)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(15)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        }
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("Chạm hiệu ứng để đổi ngay khi Dynamic Island đang chạy", systemImage: "hand.tap.fill")
            Label("Mỗi kiểu có màu, biểu tượng và motif riêng ở Compact / Expanded / Minimal", systemImage: "sparkles")
            Label("iOS có thể giảm chuyển động khi màn hình tắt hoặc hệ thống cần tiết kiệm pin", systemImage: "battery.75percent")
        }
        .font(.system(size: 12, weight: .medium, design: .rounded))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ThemeCard: View {
    let theme: DynamicTheme
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: theme.colors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 42, height: 42)

                Image(systemName: theme.symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.black.opacity(theme == .glass ? 0.72 : 0.86))
            }

            Text(theme.name)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text(theme.subtitle)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: 118, alignment: .leading)
        .padding(12)
        .background(
            selected ? Color.white.opacity(0.13) : Color.white.opacity(0.055),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    selected ? theme.accent.opacity(0.88) : Color.white.opacity(0.08),
                    lineWidth: selected ? 1.5 : 1
                )
        }
        .scaleEffect(selected ? 1.0 : 0.97)
    }
}

#Preview {
    ContentView()
}
