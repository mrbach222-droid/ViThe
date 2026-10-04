import ActivityKit
import Foundation

struct VietnamClockAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var startedAt: Date
        var themeID: String
    }

    var title: String
}
