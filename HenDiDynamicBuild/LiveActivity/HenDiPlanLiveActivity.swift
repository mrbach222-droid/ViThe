import ActivityKit
import SwiftUI
import WidgetKit

private extension Date {
    var hendiTime: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: self)
    }
}

struct HenDiPlanLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: HenDiActivityAttributes.self) { context in
            LockScreenPlanView(context: context)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
                .environment(\.colorScheme, .dark)
                .widgetURL(deepLink(context.attributes.planID))
        } dynamicIsland: { context in
            let index = safeIndex(context)
            let current = context.attributes.stops[index]
            let next = nextStop(context, index: index)
            let currentTime = projectedTime(context, index: index)
            let arrived = context.state.phase == "arrived"

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 5) {
                        Text(arrived ? "✅" : "🚗")
                            .font(.title3)
                        Text(current.emoji)
                            .font(.title3)
                        Text("HẸN ĐI")
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(currentTime.hendiTime)
                            .font(.caption.bold())
                            .monospacedDigit()
                        Text(arrived ? "đã đến" : "dự kiến")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(current.name)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 5) {
                        if arrived {
                            HStack(spacing: 5) {
                                Text("✓ Đã đến")
                                    .fontWeight(.bold)
                                Text("•")
                                    .foregroundStyle(.secondary)
                                Text(currentTime.hendiTime)
                                    .monospacedDigit()
                                Spacer(minLength: 4)
                            }
                            .font(.caption)

                            if let n = next {
                                HStack(spacing: 5) {
                                    Text("Tiếp")
                                        .foregroundStyle(.secondary)
                                    Text(n.stop.emoji)
                                    Text("\(n.time.hendiTime) • \(n.stop.name)")
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    if let minutes = legMinutes(context, index: index) {
                                        Text("🚗 \(minutes) phút")
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                    }
                                }
                                .font(.caption)
                            }
                        } else {
                            HStack(spacing: 6) {
                                Text("Đang đến")
                                    .fontWeight(.bold)

                                if let eta = context.state.etaMinutes {
                                    Text("• 🚗 \(eta) phút")
                                        .monospacedDigit()
                                }

                                if let km = context.state.distanceKm {
                                    Text("• \(distanceText(km))")
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                            }
                            .font(.caption)

                            Text("Dự kiến tới \(currentTime.hendiTime)")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                        }

                        Text(timelineText(context))
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            } compactLeading: {
                HStack(spacing: 2) {
                    Text(arrived ? "✅" : "🚗")
                    Text(current.emoji)
                }
                .font(.system(size: 12))
            } compactTrailing: {
                if arrived {
                    Text(currentTime.hendiTime)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .monospacedDigit()
                } else if let eta = context.state.etaMinutes {
                    Text("\(eta)p")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .monospacedDigit()
                } else {
                    Text(currentTime.hendiTime)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
            } minimal: {
                Text(arrived ? "✅" : "🚗")
                    .font(.system(size: 12))
            }
            .widgetURL(deepLink(context.attributes.planID))
            .keylineTint(.pink)
        }
    }

    private func safeIndex(_ context: ActivityViewContext<HenDiActivityAttributes>) -> Int {
        min(
            max(0, context.state.currentIndex),
            max(0, context.attributes.stops.count - 1)
        )
    }

    private func projectedTime(
        _ context: ActivityViewContext<HenDiActivityAttributes>,
        index: Int
    ) -> Date {
        if context.state.projectedStartTimes.indices.contains(index) {
            return context.state.projectedStartTimes[index]
        }
        return context.attributes.stops[index].startAt
    }

    private func nextStop(
        _ context: ActivityViewContext<HenDiActivityAttributes>,
        index: Int
    ) -> (stop: HenDiActivityAttributes.Stop, time: Date)? {
        let nextIndex = index + 1
        guard context.attributes.stops.indices.contains(nextIndex) else { return nil }
        return (
            context.attributes.stops[nextIndex],
            projectedTime(context, index: nextIndex)
        )
    }

    private func legMinutes(
        _ context: ActivityViewContext<HenDiActivityAttributes>,
        index: Int
    ) -> Int? {
        guard context.state.legTravelMinutes.indices.contains(index) else { return nil }
        return context.state.legTravelMinutes[index]
    }

    private func timelineText(
        _ context: ActivityViewContext<HenDiActivityAttributes>
    ) -> String {
        context.attributes.stops.enumerated().map { index, stop in
            let time = projectedTime(context, index: index).hendiTime
            let mark = context.state.arrivedIndices.contains(index) ? "✓ " : ""
            return "\(mark)\(time) \(stop.emoji) \(stop.name)"
        }
        .joined(separator: "  ›  ")
    }

    private func distanceText(_ km: Double) -> String {
        if km < 1 {
            return "\(Int(round(km * 1000))) m"
        }
        return String(format: "%.1f km", km)
    }

    private func deepLink(_ planID: String) -> URL? {
        let safe = planID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? planID
        return URL(string: "hendi://plan/\(safe)")
    }
}

private struct LockScreenPlanView: View {
    let context: ActivityViewContext<HenDiActivityAttributes>

    var body: some View {
        let index = min(
            max(0, context.state.currentIndex),
            max(0, context.attributes.stops.count - 1)
        )
        let current = context.attributes.stops[index]
        let currentTime = context.state.projectedStartTimes.indices.contains(index)
            ? context.state.projectedStartTimes[index]
            : current.startAt
        let arrived = context.state.phase == "arrived"
        let nextIndex = index + 1

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Text(arrived ? "✅" : "🚗")
                    .font(.title3)

                Text(current.emoji)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text(arrived ? "ĐÃ ĐẾN" : "ĐANG ĐẾN")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .opacity(0.78)

                    Text(current.name)
                        .font(.title3.bold())
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(currentTime.hendiTime)
                        .font(.headline.bold())
                        .foregroundColor(.white)
                        .monospacedDigit()

                    Text(arrived ? "thực tế" : "dự kiến")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.white)
                        .opacity(0.62)
                }
            }

            if arrived {
                if context.attributes.stops.indices.contains(nextIndex) {
                    let next = context.attributes.stops[nextIndex]
                    let nextTime = context.state.projectedStartTimes.indices.contains(nextIndex)
                        ? context.state.projectedStartTimes[nextIndex]
                        : next.startAt

                    HStack(spacing: 5) {
                        Text("Tiếp:")
                            .foregroundColor(.white)
                            .opacity(0.72)
                        Text(next.emoji + " " + nextTime.hendiTime + " • " + next.name)
                            .foregroundColor(.white)
                            .opacity(0.96)
                            .lineLimit(1)
                            .minimumScaleFactor(0.76)
                        Spacer(minLength: 4)
                        if context.state.legTravelMinutes.indices.contains(index) {
                            Text("🚗 \(context.state.legTravelMinutes[index])p")
                                .foregroundColor(.white)
                                .opacity(0.82)
                                .monospacedDigit()
                        }
                    }
                    .font(.caption)
                } else {
                    Text("✓ Đã đến chặng cuối của Plan")
                        .font(.caption)
                        .foregroundColor(.white)
                        .opacity(0.8)
                }
            } else {
                HStack(spacing: 6) {
                    Text("Đang đến")
                        .fontWeight(.bold)
                        .foregroundColor(.white)

                    if let eta = context.state.etaMinutes {
                        Text("• 🚗 \(eta) phút")
                            .foregroundColor(.white)
                            .monospacedDigit()
                    }

                    if let km = context.state.distanceKm {
                        Text("• " + distanceText(km))
                            .foregroundColor(.white)
                            .opacity(0.76)
                            .monospacedDigit()
                    }
                }
                .font(.caption)
            }

            Text(timelineText)
                .font(.caption2.weight(.medium))
                .foregroundColor(.white)
                .opacity(0.72)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .environment(\.colorScheme, .dark)
    }

    private var timelineText: String {
        context.attributes.stops.enumerated().map { index, stop in
            let time = context.state.projectedStartTimes.indices.contains(index)
                ? context.state.projectedStartTimes[index]
                : stop.startAt
            let mark = context.state.arrivedIndices.contains(index) ? "✓ " : ""
            return "\(mark)\(time.hendiTime) \(stop.name)"
        }
        .joined(separator: "  ›  ")
    }

    private func distanceText(_ km: Double) -> String {
        if km < 1 {
            return "\(Int(round(km * 1000))) m"
        }
        return String(format: "%.1f km", km)
    }
}
