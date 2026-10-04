import ActivityKit
import SwiftUI
import WidgetKit

struct VietnamClockLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VietnamClockAttributes.self) { context in
            let theme = DynamicTheme(rawValue: context.state.themeID) ?? .vietnam

            LockScreenClockView(theme: theme)
                .activityBackgroundTint(Color.black.opacity(0.90))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let theme = DynamicTheme(rawValue: context.state.themeID) ?? .vietnam

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 7) {
                        ThemeMotif(theme: theme, size: 28)

                        VStack(alignment: .leading, spacing: 1) {
                            Text("GIỜ VIỆT NAM")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)

                            Text(theme.name.uppercased())
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.accent)
                        }
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    GlassBadge(theme: theme)
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(.currentDate, format: VietnamTimeFormat.clock)
                        .font(.system(size: 29, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, theme.accent.opacity(0.94), theme.secondary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: theme.accent.opacity(0.50), radius: 7)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        Text(.currentDate, format: VietnamTimeFormat.date)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)

                        ThemeEffectStrip(theme: theme)
                    }
                    .padding(.top, 3)
                }
            } compactLeading: {
                ThemeMotif(theme: theme, size: 23)
            } compactTrailing: {
                Text(.currentDate, format: VietnamTimeFormat.clock)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.70)
                    .lineLimit(1)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, theme.accent, theme.secondary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: theme.accent.opacity(0.48), radius: 5)
                    .frame(minWidth: 59, alignment: .trailing)
            } minimal: {
                ThemeMotif(theme: theme, size: 20)
            }
            .keylineTint(theme.accent)
        }
    }
}

private struct ThemeMotif: View {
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
                        colors: [.white.opacity(0.54), .clear, .black.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .strokeBorder(.white.opacity(0.46), lineWidth: 0.8)

            Image(systemName: theme.symbol)
                .font(.system(size: size * 0.40, weight: .black))
                .foregroundStyle(.black.opacity(theme == .glass ? 0.66 : 0.82))
                .symbolEffect(.pulse, options: .repeating)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .topLeading) {
            Circle()
                .fill(.white.opacity(0.54))
                .frame(width: size * 0.22, height: size * 0.12)
                .blur(radius: 0.8)
                .offset(x: size * 0.20, y: size * 0.14)
        }
        .shadow(color: theme.accent.opacity(0.46), radius: 6, y: 2)
        .shadow(color: .black.opacity(0.68), radius: 5, y: 4)
    }
}

private struct GlassBadge: View {
    let theme: DynamicTheme

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text("UTC+7")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)

            Text(theme.glyph)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(theme.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.09))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.12), theme.accent.opacity(0.09), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.white.opacity(0.20), lineWidth: 0.7)
        }
        .shadow(color: theme.accent.opacity(0.22), radius: 5)
    }
}

private struct ThemeEffectStrip: View {
    let theme: DynamicTheme

    private let heights: [CGFloat] = [4, 8, 12, 7, 14, 9, 5, 11, 6, 13, 8, 4]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(heights.enumerated()), id: \.offset) { index, height in
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: index.isMultiple(of: 2)
                                ? [.white.opacity(0.68)] + theme.colors
                                : [.white.opacity(0.48)] + Array(theme.colors.reversed()),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .overlay {
                        Capsule()
                            .strokeBorder(.white.opacity(0.18), lineWidth: 0.35)
                    }
                    .shadow(color: theme.accent.opacity(0.34), radius: 3)
            }
        }
        .frame(height: 15)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background {
            Capsule()
                .fill(Color.white.opacity(0.055))
        }
        .overlay {
            Capsule()
                .strokeBorder(.white.opacity(0.13), lineWidth: 0.6)
        }
    }
}

private struct LockScreenClockView: View {
    let theme: DynamicTheme

    var body: some View {
        HStack(spacing: 13) {
            ThemeMotif(theme: theme, size: 36)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("GIỜ VIỆT NAM")
                        .font(.caption2.weight(.bold))
                        .tracking(1.0)

                    Text(theme.name)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.accent)
                }

                Text(.currentDate, format: VietnamTimeFormat.clock)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, theme.accent.opacity(0.96), theme.secondary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: theme.accent.opacity(0.38), radius: 6)

                Text(.currentDate, format: VietnamTimeFormat.date)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.68))
            }

            Spacer(minLength: 5)

            GlassBadge(theme: theme)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.065))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    .white.opacity(0.16),
                                    theme.accent.opacity(0.055),
                                    .clear,
                                    .black.opacity(0.12)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.40), theme.accent.opacity(0.24), .white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
        }
        .overlay(alignment: .top) {
            Capsule()
                .fill(.white.opacity(0.45))
                .frame(height: 1)
                .padding(.horizontal, 34)
        }
        .shadow(color: .black.opacity(0.45), radius: 12, y: 8)
        .shadow(color: theme.accent.opacity(0.15), radius: 10)
    }
}
