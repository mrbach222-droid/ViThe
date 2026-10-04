import SwiftUI

struct ContentView: View {
    @StateObject private var activityManager = LiveActivityManager()
    @State private var selectedTheme: DynamicTheme = .vietnam

    var body: some View {
        ZStack {
            background

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    header
                    islandPreview
                    clockCard
                    themePicker
                    controlCard
                    noteCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 34)
            }
        }
        .task {
            await activityManager.prepare()
            if let active = activityManager.activeTheme {
                selectedTheme = active
            }
        }
    }

    private var background: some View {
        LinearGradient(
            colors: [
                selectedTheme.accent.opacity(0.17),
                Color(red: 0.025, green: 0.038, blue: 0.065),
                Color.black
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.18), value: selectedTheme)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.16), selectedTheme.accent.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        Circle()
                            .strokeBorder(.white.opacity(0.28), lineWidth: 0.8)
                    }
                    .frame(width: 44, height: 44)

                Text("🇻🇳")
                    .font(.system(size: 24))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("GIỜ VIỆT NAM")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .tracking(1.3)

                Text("Dynamic Island • 3D Glass Performance")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if activityManager.isRunning {
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)

                    Text("LIVE")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08), in: Capsule())
                .overlay {
                    Capsule()
                        .strokeBorder(.white.opacity(0.15), lineWidth: 0.8)
                }
            }
        }
    }

    private var islandPreview: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("3D GLASS PREVIEW")
                    .font(.caption2.weight(.bold))
                    .tracking(1.1)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(selectedTheme.name)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(selectedTheme.accent)
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                HStack(spacing: 11) {
                    GlassOrb(theme: selectedTheme, size: 34, highlighted: true)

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
                        .foregroundStyle(selectedTheme.secondary)
                }
                .padding(.horizontal, 15)
                .frame(height: 66)
                .background(Color.black.opacity(0.94), in: Capsule())
                .overlay {
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.30), selectedTheme.accent.opacity(0.32), .white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                }
                .shadow(color: .black.opacity(0.45), radius: 8, y: 5)
            }
        }
        .padding(16)
        .glassLite(cornerRadius: 27, accent: selectedTheme.accent, selected: true)
    }

    private var clockCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 8) {
                Text(context.date, format: VietnamTimeFormat.clock)
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.70)
                    .lineLimit(1)
                    .foregroundStyle(.white)

                Text(context.date, format: VietnamTimeFormat.date)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.76))

                Text("Asia/Ho_Chi_Minh  •  UTC+7")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 23)
            .glassLite(cornerRadius: 29, accent: selectedTheme.accent, selected: false)
        }
    }

    private var themePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("HIỆU ỨNG DYNAMIC")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("\(DynamicTheme.allCases.count) kiểu kính")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 11) {
                    ForEach(DynamicTheme.allCases) { theme in
                        Button {
                            withAnimation(.easeOut(duration: 0.16)) {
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
                .padding(.vertical, 8)
                .padding(.horizontal, 1)
            }
        }
    }

    private var controlCard: some View {
        VStack(spacing: 11) {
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
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(
                    LinearGradient(
                        colors: activityManager.isRunning
                            ? [Color.red.opacity(0.78), Color.red.opacity(0.45)]
                            : [selectedTheme.accent.opacity(0.78), selectedTheme.secondary.opacity(0.42)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.34), lineWidth: 0.8)
                }
                .shadow(color: .black.opacity(0.34), radius: 7, y: 5)
            }
            .buttonStyle(GlassPressStyle())

            Text(activityManager.message)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(15)
        .glassLite(cornerRadius: 24, accent: selectedTheme.accent, selected: false)
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Chạm theme để đổi ngay khi Dynamic Island đang chạy", systemImage: "hand.tap.fill")
            Label("Bản Performance giữ kính 3D nhưng giảm hiệu ứng chạy nền", systemImage: "speedometer")
            Label("Không còn animation lặp trên toàn bộ danh sách theme", systemImage: "bolt.fill")
        }
        .font(.system(size: 12, weight: .medium, design: .rounded))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .glassLite(cornerRadius: 22, accent: selectedTheme.secondary, selected: false)
    }
}

private struct ThemeCard: View {
    let theme: DynamicTheme
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            GlassOrb(theme: theme, size: 42, highlighted: selected)

            Text(theme.name)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(theme.subtitle)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: 118, alignment: .leading)
        .padding(12)
        .glassLite(cornerRadius: 20, accent: theme.accent, selected: selected)
        .scaleEffect(selected ? 1.015 : 1)
    }
}

private struct GlassOrb: View {
    let theme: DynamicTheme
    let size: CGFloat
    let highlighted: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: theme.colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.36), .clear, .black.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .strokeBorder(.white.opacity(0.34), lineWidth: 0.7)

            Image(systemName: theme.symbol)
                .font(.system(size: size * 0.37, weight: .black))
                .foregroundStyle(.black.opacity(theme == .glass ? 0.68 : 0.82))
        }
        .frame(width: size, height: size)
        .shadow(color: highlighted ? theme.accent.opacity(0.28) : .clear, radius: 5, y: 2)
    }
}

private struct GlassLiteModifier: ViewModifier {
    let cornerRadius: CGFloat
    let accent: Color
    let selected: Bool

    func body(content: Content) -> some View {
        content
            .background(
                LinearGradient(
                    colors: [
                        Color.white.opacity(selected ? 0.12 : 0.075),
                        accent.opacity(selected ? 0.10 : 0.045),
                        Color.black.opacity(0.16)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(selected ? 0.48 : 0.24),
                                accent.opacity(selected ? 0.40 : 0.16),
                                .white.opacity(0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: selected ? 1.0 : 0.7
                    )
            }
            .shadow(color: .black.opacity(0.30), radius: selected ? 8 : 5, y: selected ? 5 : 3)
    }
}

private extension View {
    func glassLite(
        cornerRadius: CGFloat,
        accent: Color,
        selected: Bool
    ) -> some View {
        modifier(
            GlassLiteModifier(
                cornerRadius: cornerRadius,
                accent: accent,
                selected: selected
            )
        )
    }
}

private struct GlassPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
    }
}

#Preview {
    ContentView()
}
