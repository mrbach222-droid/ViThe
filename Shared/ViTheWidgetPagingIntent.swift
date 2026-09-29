import AppIntents
import WidgetKit

@available(iOS 17.0, *)
struct ViTheWidgetPreviousPageIntent: AppIntent {
    static var title: LocalizedStringResource = "Thẻ trước"
    static var description = IntentDescription("Hiển thị nhóm thẻ cần thanh toán trước đó trên widget.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        ViTheWidgetShared.shiftMediumPage(by: -1)
        return .result()
    }
}

@available(iOS 17.0, *)
struct ViTheWidgetNextPageIntent: AppIntent {
    static var title: LocalizedStringResource = "Thẻ tiếp theo"
    static var description = IntentDescription("Hiển thị nhóm thẻ cần thanh toán tiếp theo trên widget.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        ViTheWidgetShared.shiftMediumPage(by: 1)
        return .result()
    }
}
