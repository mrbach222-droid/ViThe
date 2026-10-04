import ActivityKit
import SwiftUI
import WidgetKit

struct VietnamClockLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VietnamClockAttributes.self) { context in
            let theme = DynamicTheme(rawValue: context.state.themeID) ?? .vietnam

            LockScreenClockView(theme: theme)
                .activityBackgroundTint(Color.black.opacity(0.92))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let theme = DynamicTheme(rawValue: context.state.themeID) ?? .vietnam

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 7) {
                        ThemeMotif(theme: theme, size: 27)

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
                                colors: [.white, theme.accent, theme.secondary],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 7) {
                        Text(.currentDate, format: VietnamTimeFormat.date)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.70))
                            .lineLimit(1)

                        ThemeEffectStrip(theme: theme)
                    }
                    .padding(.top, 2)
                }
            } compactLeading: {
                ThemeMotif(theme: theme, size: 22)
            } compactTrailing: {
                Text(.currentDate, format: VietnamTimeFormat.clock)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.70)
                    .lineLimit(1)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, theme.accent, theme.secondary],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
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
                        colors: [.white.opacity(0.30), .clear, .black.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .strokeBorder(.white.opacity(0.34), lineWidth: 0.7)

            Image(systemName: theme.symbol)
                .font(.system(size: size * 0.40, weight: .black))
                .foregroundStyle(.black.opacity(theme == .glass ? 0.66 : 0.82))
        }
        .frame(width: size, height: size)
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
        .background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.6)
        }
    }
}

private struct ThemeEffectStrip: View {
    let theme: DynamicTheme

    private let heights: [CGFloat] = [4, 8, 12, 7, 14, 9, 5, 11, 6, 13, 8, 4]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(heights.enumerated()), id: \.offset) { index, height in
                Capsule()
                    .fill(index.isMultiple(of: 2) ? theme.accent : theme.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .opacity(0.82)
            }
        }
        .frame(height: 15)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.white.opacity(0.04), in: Capsule())
    }
}

private struct LockScreenClockView: View {
    let theme: DynamicTheme

    var body: some View {
        HStack(spacing: 13) {
            ThemeMotif(theme: theme, size: 35)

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
                            colors: [.white, theme.accent, theme.secondary],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                Text(.currentDate, format: VietnamTimeFormat.date)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.68))
            }

            Spacer(minLength: 5)

            GlassBadge(theme: theme)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(
            LinearGradient(
                colors: [.white.opacity(0.09), theme.accent.opacity(0.045), .black.opacity(0.10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 21, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 21, style: .continuous)
                .strokeBorder(.white.opacity(0.20), lineWidth: 0.7)
        }
    }
}
