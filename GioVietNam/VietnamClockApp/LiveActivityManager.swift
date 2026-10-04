import ActivityKit
import Combine
import Foundation

@MainActor
final class LiveActivityManager: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var activeTheme: DynamicTheme?
    @Published var message = "Sẵn sàng bật đồng hồ trên Dynamic Island"

    init() {
        refresh()
    }

    func refresh() {
        guard let activity = Activity<VietnamClockAttributes>.activities.first else {
            isRunning = false
            activeTheme = nil
            return
        }

        isRunning = true
        activeTheme = DynamicTheme(rawValue: activity.content.state.themeID) ?? .vietnam
        message = "Dynamic Island đang chạy • \(activeTheme?.name ?? "Việt Nam")"
    }

    func start(theme: DynamicTheme) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            message = "Live Activities đang bị tắt trong Cài đặt iPhone"
            isRunning = false
            return
        }

        if !Activity<VietnamClockAttributes>.activities.isEmpty {
            await apply(theme: theme)
            return
        }

        let attributes = VietnamClockAttributes(title: "Giờ Việt Nam")
        let state = VietnamClockAttributes.ContentState(startedAt: .now, themeID: theme.rawValue)
        let content = ActivityContent(state: state, staleDate: nil)

        do {
            _ = try Activity<VietnamClockAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            isRunning = true
            activeTheme = theme
            message = "Đã bật Dynamic Island • \(theme.name)"
        } catch {
            isRunning = false
            message = "Không thể bật: \(error.localizedDescription)"
        }
    }

    func apply(theme: DynamicTheme) async {
        let activities = Activity<VietnamClockAttributes>.activities

        guard !activities.isEmpty else {
            await start(theme: theme)
            return
        }

        for activity in activities {
            let state = VietnamClockAttributes.ContentState(
                startedAt: activity.content.state.startedAt,
                themeID: theme.rawValue
            )
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }

        isRunning = true
        activeTheme = theme
        message = "Đã đổi sang hiệu ứng \(theme.name)"
    }

    func stop() async {
        let activities = Activity<VietnamClockAttributes>.activities
        for activity in activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        isRunning = false
        activeTheme = nil
        message = "Đã tắt đồng hồ Dynamic Island"
    }
}
