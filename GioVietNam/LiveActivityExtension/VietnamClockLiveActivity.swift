import ActivityKit
import SwiftUI
import WidgetKit

struct VietnamClockLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VietnamClockAttributes.self) { _ in
            LockScreenClockView()
                .activityBackgroundTint(Color.black.opacity(0.92))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { _ in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Text("🇻🇳")
                        Text("VIỆT NAM")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    Text("UTC+7")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(.currentDate, format: VietnamTimeFormat.clock)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    Text(.currentDate, format: VietnamTimeFormat.date)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
            } compactLeading: {
                Text("🇻🇳")
                    .font(.system(size: 15))
            } compactTrailing: {
                Text(.currentDate, format: VietnamTimeFormat.clock)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.72)
                    .lineLimit(1)
                    .frame(minWidth: 59, alignment: .trailing)
            } minimal: {
                Image(systemName: "clock.fill")
                    .font(.system(size: 12, weight: .semibold))
            }
            .keylineTint(.red)
        }
    }
}

private struct LockScreenClockView: View {
    var body: some View {
        HStack(spacing: 14) {
            Text("🇻🇳")
                .font(.system(size: 30))

            VStack(alignment: .leading, spacing: 4) {
                Text("GIỜ VIỆT NAM")
                    .font(.caption2.weight(.bold))
                    .tracking(1.1)
                    .foregroundStyle(.secondary)

                Text(.currentDate, format: VietnamTimeFormat.clock)
                    .font(.system(size: 31, weight: .bold, design: .rounded))
                    .monospacedDigit()

                Text(.currentDate, format: VietnamTimeFormat.date)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 6)

            Text("UTC+7")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }
}
