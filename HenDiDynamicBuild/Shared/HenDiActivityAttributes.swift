import ActivityKit
import Foundation

struct HenDiActivityAttributes: ActivityAttributes {
    struct Stop: Codable, Hashable {
        var emoji: String
        var name: String
        var address: String
        var latitude: Double?
        var longitude: Double?
        var startAt: Date
        var endAt: Date
        var durationMinutes: Int
        var fallbackTravelMinutesToNext: Int?
    }

    public struct ContentState: Codable, Hashable {
        var currentIndex: Int
        var updatedAt: Date
        var phase: String
        var actualArrivalAt: Date?
        var etaMinutes: Int?
        var distanceKm: Double?
        var projectedStartTimes: [Date]
        var arrivedIndices: [Int]
        var legTravelMinutes: [Int]
    }

    var appointmentID: String
    var planID: String
    var title: String
    var startAt: Date
    var endAt: Date
    var stops: [Stop]
}
