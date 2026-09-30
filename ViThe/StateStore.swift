import Foundation

final class StateStore {
    static let shared = StateStore()
    private let fm = FileManager.default
    private let fileName = "hendi.json"

    private init() {}

    private var directory: URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("HenDi", isDirectory: true)
    }

    private var url: URL { directory.appendingPathComponent(fileName) }

    private func ensureDirectory() throws {
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func loadObject() throws -> [String: Any] {
        guard fm.fileExists(atPath: url.path) else {
            return [
                "version": 1,
                "favoritePlanIds": [],
                "customPlaces": [],
                "customPlans": [],
                "appointments": [],
                "history": [],
                "settings": [
                    "remindersEnabled": true,
                    "defaultReminderMinutes": 120,
                    "theme": "glass"
                ]
            ]
        }
        let data = try Data(contentsOf: url)
        let obj = try JSONSerialization.jsonObject(with: data)
        guard let dict = obj as? [String: Any] else {
            throw NSError(domain: "HenDi", code: 10, userInfo: [NSLocalizedDescriptionKey: "Dữ liệu Hẹn Đi không hợp lệ."])
        }
        return dict
    }

    func saveObject(_ object: [String: Any]) throws {
        try ensureDirectory()
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        let tmp = url.appendingPathExtension("tmp")
        try data.write(to: tmp, options: .atomic)
        if fm.fileExists(atPath: url.path) {
            _ = try fm.replaceItemAt(url, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: url)
        }
    }

    func exportData(_ object: [String: Any]) throws -> URL {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let out = fm.temporaryDirectory.appendingPathComponent("HenDi_SaoLuu_\(f.string(from: Date())).json")
        try data.write(to: out, options: .atomic)
        return out
    }
}
