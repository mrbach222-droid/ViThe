import SwiftUI

struct ContentView: View {
    @StateObject private var activityManager = LiveActivityManager()
    @State private var selectedTheme: DynamicTheme = .vietnam

    var body: some View {
        ZStack {
            background

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    header
                    islandPreview
                    clockCard
                    themePicker
                    controlCard
                    noteCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 36)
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
            Color(red: 0.015, green: 0.022, blue: 0.038)
                .ignoresSafeArea()

            LinearGradient(
                colors: [
                    selectedTheme.accent.opacity(0.24),
                    selectedTheme.secondary.opacity(0.12),
                    Color.black.opacity(0.94)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(selectedTheme.accent.opacity(0.26))
                .frame(width: 330, height: 330)
                .blur(radius: 105)
                .offset(x: -150, y: -315)

            Circle()
                .fill(selectedTheme.secondary.opacity(0.18))
                .frame(width: 310, height: 310)
                .blur(radius: 110)
                .offset(x: 170, y: 250)

            Ellipse()
                .fill(Color.white.opacity(0.035))
                .frame(width: 280, height: 110)
                .blur(radius: 25)
                .rotationEffect(.degrees(-28))
                .offset(x: 105, y: -190)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(0.28),
                                        selectedTheme.accent.opacity(0.11),
                                        .clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    .overlay {
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.58), .white.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: .black.opacity(0.50), radius: 14, y: 8)
                    .frame(width: 46, height: 46)

                Text("🇻🇳")
                    .font(.system(size: 25))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("GIỜ VIỆT NAM")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .tracking(1.35)

                Text("Dynamic Island • 3D Glass")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if activityManager.isRunning {
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                        .shadow(color: .green.opacity(0.9), radius: 5)

                    Text("LIVE")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay {
                    Capsule()
                        .strokeBorder(.white.opacity(0.18), lineWidth: 1)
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
                    GlassOrb(theme: selectedTheme, size: 34)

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
                        .shadow(color: selectedTheme.accent.opacity(0.75), radius: 8)
                }
                .padding(.horizontal, 15)
                .frame(height: 68)
                .background {
                    Capsule()
                        .fill(Color.black.opacity(0.92))
                        .overlay {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            .white.opacity(0.14),
                                            selectedTheme.accent.opacity(0.045),
                                            .clear,
                                            .black.opacity(0.16)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                }
                .overlay {
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    .white.opacity(0.42),
                                    selectedTheme.accent.opacity(0.42),
                                    .white.opacity(0.06)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .overlay(alignment: .top) {
                    Capsule()
                        .fill(.white.opacity(0.45))
                        .frame(height: 1)
                        .padding(.horizontal, 34)
                        .blur(radius: 0.4)
                }
                .shadow(color: .black.opacity(0.70), radius: 20, y: 13)
                .shadow(color: selectedTheme.accent.opacity(0.22), radius: 18, y: 1)
            }
        }
        .padding(16)
        .glass3D(cornerRadius: 28, accent: selectedTheme.accent, depth: 18)
    }

    private var clockCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 8) {
                Text(context.date, format: VietnamTimeFormat.clock)
                    .font(.system(size: 55, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.70)
                    .lineLimit(1)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, .white.opacity(0.82)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: selectedTheme.accent.opacity(0.28), radius: 12)

                Text(context.date, format: VietnamTimeFormat.date)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.78))

                Text("Asia/Ho_Chi_Minh  •  UTC+7")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .glass3D(cornerRadius: 30, accent: selectedTheme.accent, depth: 22)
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

                Text("\(DynamicTheme.allCases.count) kiểu kính")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 13) {
                    ForEach(DynamicTheme.allCases) { theme in
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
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
                .padding(.vertical, 14)
                .padding(.horizontal, 2)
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
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background {
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 19, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: activityManager.isRunning
                                            ? [Color.red.opacity(0.58), Color.red.opacity(0.24), .white.opacity(0.05)]
                                            : [selectedTheme.accent.opacity(0.58), selectedTheme.secondary.opacity(0.22), .white.opacity(0.06)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.66), .white.opacity(0.10)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                }
                .overlay(alignment: .top) {
                    Capsule()
                        .fill(.white.opacity(0.72))
                        .frame(height: 1)
                        .padding(.horizontal, 28)
                }
                .shadow(
                    color: activityManager.isRunning
                        ? Color.red.opacity(0.24)
                        : selectedTheme.accent.opacity(0.32),
                    radius: 18,
                    y: 8
                )
                .shadow(color: .black.opacity(0.62), radius: 14, y: 11)
            }
            .buttonStyle(GlassPressStyle())

            Text(activityManager.message)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(15)
        .glass3D(cornerRadius: 25, accent: selectedTheme.accent, depth: 16)
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("Chạm theme để đổi ngay khi Dynamic Island đang chạy", systemImage: "hand.tap.fill")
            Label("Kính 3D có viền phản xạ, highlight và glow riêng theo từng màu", systemImage: "cube.transparent.fill")
            Label("iOS có thể giảm chuyển động khi màn hình tắt hoặc cần tiết kiệm pin", systemImage: "battery.75percent")
        }
        .font(.system(size: 12, weight: .medium, design: .rounded))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .glass3D(cornerRadius: 23, accent: selectedTheme.secondary, depth: 13)
    }
}

private struct ThemeCard: View {
    let theme: DynamicTheme
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GlassOrb(theme: theme, size: 44)

            Text(theme.name)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(theme.subtitle)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: 120, alignment: .leading)
        .padding(13)
        .glass3D(
            cornerRadius: 21,
            accent: theme.accent,
            depth: selected ? 20 : 12,
            selected: selected
        )
        .scaleEffect(selected ? 1.035 : 0.965)
        .offset(y: selected ? -3 : 0)
        .animation(.spring(response: 0.34, dampingFraction: 0.76), value: selected)
    }
}

private struct GlassOrb: View {
    let theme: DynamicTheme
    let size: CGFloat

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
                        colors: [.white.opacity(0.56), .clear, .black.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .strokeBorder(.white.opacity(0.42), lineWidth: 0.8)

            Image(systemName: theme.symbol)
                .font(.system(size: size * 0.38, weight: .black))
                .foregroundStyle(.black.opacity(theme == .glass ? 0.68 : 0.82))
                .symbolEffect(.pulse, options: .repeating)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .topLeading) {
            Circle()
                .fill(.white.opacity(0.52))
                .frame(width: size * 0.22, height: size * 0.12)
                .blur(radius: 1)
                .offset(x: size * 0.20, y: size * 0.14)
        }
        .shadow(color: theme.accent.opacity(0.42), radius: 10, y: 3)
        .shadow(color: .black.opacity(0.58), radius: 8, y: 7)
    }
}

private struct Glass3DModifier: ViewModifier {
    let cornerRadius: CGFloat
    let accent: Color
    let depth: CGFloat
    let selected: Bool

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(selected ? 0.19 : 0.13),
                                        accent.opacity(selected ? 0.12 : 0.055),
                                        .clear,
                                        .black.opacity(0.13)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(selected ? 0.78 : 0.48),
                                accent.opacity(selected ? 0.54 : 0.22),
                                .white.opacity(0.07)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: selected ? 1.35 : 0.85
                    )
            }
            .overlay(alignment: .top) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [.clear, .white.opacity(selected ? 0.74 : 0.48), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 1)
                    .padding(.horizontal, cornerRadius * 0.8)
                    .offset(y: 1)
            }
            .shadow(color: accent.opacity(selected ? 0.31 : 0.14), radius: depth, y: 2)
            .shadow(color: .black.opacity(0.60), radius: depth * 0.82, y: depth * 0.58)
    }
}

private extension View {
    func glass3D(
        cornerRadius: CGFloat,
        accent: Color,
        depth: CGFloat = 16,
        selected: Bool = false
    ) -> some View {
        modifier(
            Glass3DModifier(
                cornerRadius: cornerRadius,
                accent: accent,
                depth: depth,
                selected: selected
            )
        )
    }
}

private struct GlassPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

#Preview {
    ContentView()
}
