import CoreLocation
import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct HenDiPersistentState: Codable {
    var preferences: UserPreferences = UserPreferences()
    var activePlan: ItineraryPlan?
    var historyPlans: [ItineraryPlan] = []
    var favoritePlans: [ItineraryPlan] = []
    var favoritePlaces: [VerifiedPlace] = []
}

struct HenDiBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let state: HenDiPersistentState

    init(state: HenDiPersistentState) {
        self.state = state
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              data.count < 8_000_000 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        state = try JSONDecoder().decode(HenDiPersistentState.self, from: data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return FileWrapper(regularFileWithContents: try encoder.encode(state))
    }
}

enum StorageService {
    private static var stateURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HenDiV2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("hendi_state_v2.json")
    }

    static func load() -> HenDiPersistentState {
        if let data = try? Data(contentsOf: stateURL),
           let decoded = try? JSONDecoder().decode(HenDiPersistentState.self, from: data) {
            return decoded
        }
        var fresh = HenDiPersistentState()
        migrateLegacyFavoritesIfPresent(into: &fresh)
        return fresh
    }

    static func save(_ state: HenDiPersistentState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: stateURL, options: .atomic)
    }

    /// Tự động giữ lại danh sách địa điểm yêu thích đã lưu từ bản v2.0.1 trước đó (nếu có)
    private static func migrateLegacyFavoritesIfPresent(into state: inout HenDiPersistentState) {
        struct LegacyPlace: Decodable {
            let id: String
            let name: String
            let address: String
            let latitude: Double
            let longitude: Double
            let source: URL?
            let fetchedAt: Date
        }
        struct LegacyTrip: Decodable {
            let favorites: [LegacyPlace]?
        }
        guard let raw = UserDefaults.standard.data(forKey: "hendi.v2.trip"),
              let legacy = try? JSONDecoder().decode(LegacyTrip.self, from: raw),
              let favs = legacy.favorites, !favs.isEmpty else {
            return
        }
        state.favoritePlaces = favs.compactMap { lp in
            let coord = CLLocationCoordinate2D(latitude: lp.latitude, longitude: lp.longitude)
            guard CLLocationCoordinate2DIsValid(coord) else { return nil }
            return VerifiedPlace(
                id: lp.id,
                name: lp.name,
                address: lp.address,
                area: lp.address,
                latitude: lp.latitude,
                longitude: lp.longitude,
                roles: [.cultureExplore],
                source: .appleMaps,
                openingHours: nil,
                phone: nil,
                websiteURL: lp.source?.absoluteString,
                imageURL: nil,
                mustTry: nil,
                localSummary: nil,
                baseCostPerPersonVND: nil,
                isCostVerified: false,
                isIndoorFriendly: true,
                fetchedAt: lp.fetchedAt
            )
        }
        save(state)
    }

    static func formatShareSummary(for plan: ItineraryPlan) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "vi_VN")
        df.dateFormat = "dd/MM/yyyy"

        let tf = DateFormatter()
        tf.locale = Locale(identifier: "vi_VN")
        tf.dateFormat = "HH:mm"

        var lines: [String] = [
            "✨ \(plan.title) — Hẹn Đi",
            "📍 Khu vực: \(plan.areaTitle) (Bán kính \(plan.radiusKm) km)",
            "📅 Ngày: \(df.string(from: plan.scheduledDate)) · 👥 \(plan.companion.title) (\(plan.peopleCount) người)",
            "💰 Tổng dự kiến: \(plan.totalEstimatedCostVND.formatted())đ (~ \(plan.perPersonEstimatedCostVND.formatted())đ/người)",
            "🛵 Quãng đường: \(String(format: "%.1f", plan.totalDistanceKm)) km · ~\(plan.totalTravelMinutes) phút di chuyển (\(plan.transport.title))",
            ""
        ]

        for period in DayPeriod.allCases {
            let pItems = plan.items(for: period)
            guard !pItems.isEmpty else { continue }
            lines.append("━━ \(period.headerTitle) ━━")
            for item in pItems {
                let timeWindow = "\(tf.string(from: item.startTime))–\(tf.string(from: item.endTime))"
                lines.append("• [\(timeWindow)] \(item.role.emoji) \(item.place.name)")
                lines.append("  📍 \(item.place.address)")
                lines.append("  💵 ~\(item.estimatedCostTotalVND.formatted())đ · 🚗 \(String(format: "%.1f", item.distanceFromPreviousKm)) km (\(item.travelMinutesFromPrevious)p)")
                lines.append("  💡 \(item.reason)")
            }
            lines.append("")
        }
        lines.append("Tạo bởi ứng dụng Hẹn Đi — “Đi đâu? Ăn gì? Hẹn Đi lo!”")
        return lines.joined(separator: "\n")
    }
}
