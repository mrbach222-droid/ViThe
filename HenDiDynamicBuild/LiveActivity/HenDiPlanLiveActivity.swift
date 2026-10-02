import ActivityKit
import SwiftUI
import WidgetKit

private extension Date {
    var hendiTime: String {
        let f=DateFormatter(); f.locale=Locale(identifier:"vi_VN"); f.timeZone=TimeZone(identifier:"Asia/Ho_Chi_Minh"); f.dateFormat="HH:mm"; return f.string(from:self)
    }
}

struct HenDiPlanLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for:HenDiActivityAttributes.self) { context in
            LockScreenPlanView(context:context)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
                .environment(\.colorScheme, .dark)
                .widgetURL(deepLink(context.attributes.planID))
        } dynamicIsland: { context in
            let idx=min(max(0,context.state.currentIndex),max(0,context.attributes.stops.count-1))
            let current=context.attributes.stops[idx]
            let next = idx+1<context.attributes.stops.count ? context.attributes.stops[idx+1] : nil
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing:5) {
                        Text(current.emoji).font(.title3)
                        Text("HẸN ĐI").font(.caption2.bold()).foregroundStyle(.secondary)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment:.trailing,spacing:2) {
                        Text(current.startAt.hendiTime).font(.caption.bold()).monospacedDigit()
                        if Date()<current.endAt {
                            Text(timerInterval:Date()...current.endAt,countsDown:true)
                                .font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(current.name).font(.headline).lineLimit(1).minimumScaleFactor(0.72)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment:.leading,spacing:5) {
                        if let n=next {
                            HStack(spacing:5) {
                                Text("Tiếp").foregroundStyle(.secondary)
                                Text(n.emoji)
                                Text("\(n.startAt.hendiTime) • \(n.name)").lineLimit(1)
                                Spacer(minLength:3)
                                if let km=current.nextDistanceKm { Text(String(format:"%.1f km",km)).foregroundStyle(.secondary).monospacedDigit() }
                            }.font(.caption)
                        } else {
                            Text("❤️ Chặng cuối của buổi hẹn").font(.caption).foregroundStyle(.secondary)
                        }
                        Text(timelineText(context.attributes))
                            .font(.system(size:10,weight:.medium,design:.rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            } compactLeading: {
                Text(current.emoji).font(.system(size:15))
            } compactTrailing: {
                Text(current.startAt.hendiTime).font(.system(size:13,weight:.bold,design:.rounded)).monospacedDigit()
            } minimal: {
                Text(current.emoji).font(.system(size:13))
            }
            .widgetURL(deepLink(context.attributes.planID))
            .keylineTint(.pink)
        }
    }

    private func deepLink(_ planID:String)->URL? {
        let safe=planID.addingPercentEncoding(withAllowedCharacters:.urlPathAllowed) ?? planID
        return URL(string:"hendi://plan/\(safe)")
    }

    private func timelineText(_ a:HenDiActivityAttributes)->String {
        a.stops.map{"\($0.startAt.hendiTime) \($0.emoji) \($0.name)"}.joined(separator:"  ›  ")
    }
}

private struct LockScreenPlanView: View {
    let context: ActivityViewContext<HenDiActivityAttributes>

    var body: some View {
        let idx = min(max(0, context.state.currentIndex), max(0, context.attributes.stops.count - 1))
        let current = context.attributes.stops[idx]
        let next = idx + 1 < context.attributes.stops.count ? context.attributes.stops[idx + 1] : nil

        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Text(current.emoji)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    Text("HẸN ĐI • \(current.startAt.hendiTime)")
                        .font(.caption.bold())
                        .foregroundColor(.white).opacity(0.88)

                    Text(current.name)
                        .font(.title3.bold())
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }

                Spacer(minLength: 8)

                if Date() < current.endAt {
                    Text(timerInterval: Date()...current.endAt, countsDown: true)
                        .font(.caption.bold())
                        .monospacedDigit()
                        .foregroundColor(.white)
                }
            }

            if let n = next {
                HStack(spacing: 5) {
                    Text("Tiếp:")
                        .foregroundColor(.white).opacity(0.78)

                    Text(n.emoji + " " + n.startAt.hendiTime + " • " + n.name)
                        .foregroundColor(.white).opacity(0.96)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Spacer(minLength: 4)

                    if let km = current.nextDistanceKm {
                        Text(String(format: "%.1f km", km))
                            .foregroundColor(.white).opacity(0.82)
                            .monospacedDigit()
                    }
                }
                .font(.caption)
            }

            Text(context.attributes.stops.map { "\($0.startAt.hendiTime) \($0.name)" }.joined(separator: "  ›  "))
                .font(.caption2.weight(.medium))
                .foregroundColor(.white).opacity(0.76)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .foregroundColor(.white)
    }
}
