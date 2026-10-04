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

    private var vietnamTimeZone: TimeZone {
        TimeZone(identifier: "Asia/Ho_Chi_Minh")
            ?? TimeZone(secondsFromGMT: 7 * 3600)!
    }

    private func vietnamStartOfDay(for date: Date = .now) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = vietnamTimeZone
        return calendar.startOfDay(for: date)
    }

    func prepare() async {
        await repairClockAnchorIfNeeded()
        refresh()
    }

    func refresh() {
        guard let activity = Activity<VietnamClockAttributes>.activities.first else {
            isRunning = false
            activeTheme = nil
            message = "Sẵn sàng bật đồng hồ trên Dynamic Island"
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

        let anchor = vietnamStartOfDay()
        let attributes = VietnamClockAttributes(title: "Giờ Việt Nam")
        let state = VietnamClockAttributes.ContentState(
            startedAt: anchor,
            themeID: theme.rawValue
        )
        let content = ActivityContent(state: state, staleDate: nil)

        do {
            _ = try Activity<VietnamClockAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            isRunning = true
            activeTheme = theme
            message = "Đã bật đồng hồ Live • \(theme.name)"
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

        let anchor = vietnamStartOfDay()

        for activity in activities {
            let state = VietnamClockAttributes.ContentState(
                startedAt: anchor,
                themeID: theme.rawValue
            )
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }

        isRunning = true
        activeTheme = theme
        message = "Đã đổi sang \(theme.name) • đồng hồ đang chạy"
    }

    func repairClockAnchorIfNeeded() async {
        let activities = Activity<VietnamClockAttributes>.activities
        guard !activities.isEmpty else { return }

        let correctAnchor = vietnamStartOfDay()
        var repaired = false

        for activity in activities {
            let current = activity.content.state
            if abs(current.startedAt.timeIntervalSince(correctAnchor)) > 2 {
                let state = VietnamClockAttributes.ContentState(
                    startedAt: correctAnchor,
                    themeID: current.themeID
                )
                await activity.update(ActivityContent(state: state, staleDate: nil))
                repaired = true
            }
        }

        if repaired {
            message = "Đã tự sửa đồng hồ Dynamic Island"
        }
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
