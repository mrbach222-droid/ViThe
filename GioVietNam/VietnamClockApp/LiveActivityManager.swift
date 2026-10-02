import ActivityKit
import Combine
import Foundation

@MainActor
final class LiveActivityManager: ObservableObject {
    @Published private(set) var isRunning = false
    @Published var message = "Sẵn sàng bật đồng hồ trên Dynamic Island"

    init() {
        refresh()
    }

    func refresh() {
        isRunning = !Activity<VietnamClockAttributes>.activities.isEmpty
        if isRunning {
            message = "Đồng hồ Dynamic Island đang hoạt động"
        }
    }

    func start() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            message = "Live Activities đang bị tắt trong Cài đặt iPhone"
            isRunning = false
            return
        }

        if !Activity<VietnamClockAttributes>.activities.isEmpty {
            isRunning = true
            message = "Đồng hồ Dynamic Island đang hoạt động"
            return
        }

        let attributes = VietnamClockAttributes(title: "Giờ Việt Nam")
        let state = VietnamClockAttributes.ContentState(startedAt: .now)
        let content = ActivityContent(state: state, staleDate: nil)

        do {
            _ = try Activity<VietnamClockAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            isRunning = true
            message = "Đã bật Dynamic Island • giờ Việt Nam UTC+7"
        } catch {
            isRunning = false
            message = "Không thể bật: \(error.localizedDescription)"
        }
    }

    func stop() async {
        let activities = Activity<VietnamClockAttributes>.activities
        for activity in activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        isRunning = false
        message = "Đã tắt đồng hồ Dynamic Island"
    }
}
