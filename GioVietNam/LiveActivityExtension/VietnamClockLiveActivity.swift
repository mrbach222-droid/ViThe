import ActivityKit
import SwiftUI
import WidgetKit

struct VietnamClockLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VietnamClockAttributes.self) { context in
            let theme = DynamicTheme(rawValue: context.state.themeID) ?? .vietnam

            LockScreenClockView(theme: theme)
                .activityBackgroundTint(Color.black.opacity(0.94))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let theme = DynamicTheme(rawValue: context.state.themeID) ?? .vietnam

            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 7) {
                        ThemeMotif(theme: theme, size: 26)

                        VStack(alignment: .leading, spacing: 1) {
                            Text("GIỜ VIỆT NAM")
                                .font(.caption2.weight(.bold))
                            Text(theme.name.uppercased())
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.accent)
                        }
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("UTC+7")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(theme.secondary)
                        Text(theme.glyph)
                            .font(.system(size: 12, weight: .bold))
                    }
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(.currentDate, format: VietnamTimeFormat.clock)
                        .font(.system(size: 29, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .foregroundStyle(
                            LinearGradient(
                                colors: theme.colors,
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 7) {
                        Text(.currentDate, format: VietnamTimeFormat.date)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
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
                            colors: theme.colors,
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

            Image(systemName: theme.symbol)
                .font(.system(size: size * 0.44, weight: .black))
                .foregroundStyle(.black.opacity(theme == .glass ? 0.68 : 0.86))
                .symbolEffect(.pulse, options: .repeating)
        }
        .frame(width: size, height: size)
        .shadow(color: theme.accent.opacity(0.38), radius: 5)
    }
}

private struct ThemeEffectStrip: View {
    let theme: DynamicTheme

    private let heights: [CGFloat] = [3, 7, 11, 6, 13, 8, 4, 10, 5, 12, 7, 3]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(heights.enumerated()), id: \.offset) { index, height in
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: index.isMultiple(of: 2)
                                ? theme.colors
                                : Array(theme.colors.reversed()),
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .opacity(0.82)
            }
        }
        .frame(height: 14)
    }
}

private struct LockScreenClockView: View {
    let theme: DynamicTheme

    var body: some View {
        HStack(spacing: 13) {
            ThemeMotif(theme: theme, size: 34)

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
                            colors: theme.colors,
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                Text(.currentDate, format: VietnamTimeFormat.date)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 5)

            VStack(alignment: .trailing, spacing: 5) {
                Text("UTC+7")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(theme.secondary)

                Text(theme.glyph)
                    .font(.system(size: 14, weight: .bold))
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
    }
}
