import ActivityKit
import Combine
import Foundation

@MainActor
final class LiveActivityManager: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var activeTheme: DynamicTheme?
    @Published var message = "Sẵn sàng bật đồng hồ trên Dynamic Island"

    private let nativeTimerMigrationKey = "GioVietNam.NativeTimerLite.v1_2_4"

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
        let activities = Activity<VietnamClockAttributes>.activities

        // One-time migration: destroy the old rendered Live Activity and request
        // a completely new one so iOS/chronod cannot keep the frozen v1.2.3 view.
        if let oldActivity = activities.first,
           !UserDefaults.standard.bool(forKey: nativeTimerMigrationKey) {
            let theme = DynamicTheme(rawValue: oldActivity.content.state.themeID) ?? .vietnam

            for activity in activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }

            UserDefaults.standard.set(true, forKey: nativeTimerMigrationKey)
            await requestFresh(theme: theme, migration: true)
            return
        }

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
        message = "Dynamic Island Native đang chạy • \(activeTheme?.name ?? "Việt Nam")"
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

        await requestFresh(theme: theme, migration: false)
    }

    private func requestFresh(theme: DynamicTheme, migration: Bool) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            message = "Live Activities đang bị tắt trong Cài đặt iPhone"
            isRunning = false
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

            UserDefaults.standard.set(true, forKey: nativeTimerMigrationKey)
            isRunning = true
            activeTheme = theme
            message = migration
                ? "Đã tạo lại Dynamic Island Native • timer hệ thống"
                : "Đã bật Dynamic Island Native • \(theme.name)"
        } catch {
            isRunning = false
            activeTheme = nil
            message = "Không thể bật: \(error.localizedDescription)"
        }
    }

    func apply(theme: DynamicTheme) async {
        let activities = Activity<VietnamClockAttributes>.activities

        guard !activities.isEmpty else {
            await requestFresh(theme: theme, migration: false)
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
        message = "Đã đổi sang \(theme.name) • Native Timer"
    }

    private func repairClockAnchorIfNeeded() async {
        let activities = Activity<VietnamClockAttributes>.activities
        guard !activities.isEmpty else { return }

        let correctAnchor = vietnamStartOfDay()

        for activity in activities {
            let current = activity.content.state

            if abs(current.startedAt.timeIntervalSince(correctAnchor)) > 2 {
                let state = VietnamClockAttributes.ContentState(
                    startedAt: correctAnchor,
                    themeID: current.themeID
                )
                await activity.update(ActivityContent(state: state, staleDate: nil))
            }
        }
    }

    func rebuildNativeTimer(theme: DynamicTheme) async {
        let activities = Activity<VietnamClockAttributes>.activities

        for activity in activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }

        await requestFresh(theme: theme, migration: true)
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
