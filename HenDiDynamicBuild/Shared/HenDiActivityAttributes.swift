import ActivityKit
import Foundation

struct HenDiActivityAttributes: ActivityAttributes {
    struct Stop: Codable, Hashable {
        var emoji: String
        var name: String
        var startAt: Date
        var endAt: Date
        var nextDistanceKm: Double?
    }

    public struct ContentState: Codable, Hashable {
        var currentIndex: Int
        var updatedAt: Date
    }

    var appointmentID: String
    var planID: String
    var title: String
    var startAt: Date
    var endAt: Date
    var stops: [Stop]
}
