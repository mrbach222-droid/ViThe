import AppIntents
import Foundation

enum HenDiNavigation {
    static let itineraryRequestKey = "hendi.navigation.openItinerary"
}

struct OpenHenDiItinerary: AppIntent {
    static let title: LocalizedStringResource = "Mở lịch trình"
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: HenDiNavigation.itineraryRequestKey)
        return .result()
    }
}

struct HenDiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenHenDiItinerary(),
            phrases: ["Mở lịch trình trong \(.applicationName)", "Show my itinerary in \(.applicationName)"],
            shortTitle: "Mở lịch trình",
            systemImageName: "map"
        )
    }
}
