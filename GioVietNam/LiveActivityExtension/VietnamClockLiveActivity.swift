import ActivityKit
import SwiftUI
import WidgetKit

struct VietnamClockLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VietnamClockAttributes.self) { context in
            let theme = DynamicTheme(rawValue: context.state.themeID) ?? .vietnam
            let timerRange = nativeTimerRange(from: context.state.startedAt)

            LockScreenClockView(
                theme: theme,
                timerRange: timerRange
            )
            .activityBackgroundTint(Color.black)
            .activitySystemActionForegroundColor(.white)

        } dynamicIsland: { context in
            let theme = DynamicTheme(rawValue: context.state.themeID) ?? .vietnam
            let timerRange = nativeTimerRange(from: context.state.startedAt)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 7) {
                        ThemeMotif(theme: theme, size: 26)

                        VStack(alignment: .leading, spacing: 1) {
                            Text("GIỜ VIỆT NAM")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)

                            Text(theme.name.uppercased())
                                .font(.system(size: 7, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.accent)
                                .lineLimit(1)
                        }
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    HStack(spacing: 4) {
                        Text("UTC+7")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                        Text("🇻🇳")
                            .font(.system(size: 10))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.08), in: Capsule())
                    .overlay {
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7)
                    }
                    .fixedSize()
                }

                DynamicIslandExpandedRegion(.center) {
                    // Keep the native timer Text directly in the Dynamic Island.
                    // No gradient, shadow, blur, animation, Canvas or wrapper.
                    Text(
                        timerInterval: timerRange,
                        pauseTime: nil,
                        countsDown: false,
                        showsHours: true
                    )
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        Text(.currentDate, format: VietnamTimeFormat.date)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.68))
                            .lineLimit(1)

                        StaticThemeStrip(theme: theme)
                    }
                }

            } compactLeading: {
                ThemeMotif(theme: theme, size: 21)

            } compactTrailing: {
                // Same native system timer pattern Apple uses in its sample.
                Text(
                    timerInterval: timerRange,
                    pauseTime: nil,
                    countsDown: false,
                    showsHours: true
                )
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.58)
                .frame(minWidth: 65, alignment: .trailing)

            } minimal: {
                ThemeMotif(theme: theme, size: 19)
            }
            .keylineTint(theme.accent)
        }
    }

    private func nativeTimerRange(from start: Date) -> ClosedRange<Date> {
        // 24 h is plenty for the system timer; Live Activities have a much
        // shorter lifecycle than this. Vietnam has no DST, so +86400 is safe.
        start...start.addingTimeInterval(86_400)
    }
}

private struct ThemeMotif: View {
    let theme: DynamicTheme
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(theme.accent)

            Image(systemName: theme.symbol)
                .font(.system(size: size * 0.42, weight: .black))
                .foregroundStyle(.black.opacity(0.78))
        }
        .frame(width: size, height: size)
        .overlay {
            Circle()
                .strokeBorder(.white.opacity(0.28), lineWidth: 0.7)
        }
    }
}

private struct StaticThemeStrip: View {
    let theme: DynamicTheme

    private let heights: [CGFloat] = [4, 8, 12, 7, 14, 9, 5, 11, 6, 13, 8, 4]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(heights.enumerated()), id: \.offset) { index, height in
                Capsule()
                    .fill(index.isMultiple(of: 2) ? theme.accent : theme.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
        }
        .frame(height: 15)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.045), in: Capsule())
    }
}

private struct LockScreenClockView: View {
    let theme: DynamicTheme
    let timerRange: ClosedRange<Date>

    var body: some View {
        HStack(spacing: 12) {
            ThemeMotif(theme: theme, size: 34)

            VStack(alignment: .leading, spacing: 4) {
                Text("GIỜ VIỆT NAM")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.82))

                // Native Text only: lets chronod own the ticking text.
                Text(
                    timerInterval: timerRange,
                    pauseTime: nil,
                    countsDown: false,
                    showsHours: true
                )
                .font(.system(size: 29, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)

                Text(.currentDate, format: VietnamTimeFormat.date)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.64))
            }

            Spacer(minLength: 6)

            Text("UTC+7")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08), in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
