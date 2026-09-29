import Foundation

final class StateStore {
    static let shared = StateStore()
    private let fm = FileManager.default
    private let fileName = "cards.json"

    private init() {}

    private var directory: URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("ViThe", isDirectory: true)
    }

    private var url: URL {
        directory.appendingPathComponent(fileName)
    }

    private func ensureDirectory() throws {
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func loadObject() throws -> [String: Any] {
        guard fm.fileExists(atPath: url.path) else {
            let initial: [String: Any] = [
                "version": 1,
                "cards": [],
                "loans": [],
                "settings": [
                    "hideAmounts": false,
                    "remindersEnabled": false,
                    "reminderHour": 9,
                    "reminderMinute": 0,
                    "reminderTimes": ["09:00"],
                    "reminderStart": "09:00",
                    "reminderEnd": "21:00",
                    "reminderIntervalHours": 2
                ]
            ]
            ViTheWidgetShared.write(from: initial)
            return initial
        }
        let data = try Data(contentsOf: url)
        let obj = try JSONSerialization.jsonObject(with: data)
        guard let dict = obj as? [String: Any] else {
            throw NSError(domain: "ViThe", code: 10, userInfo: [NSLocalizedDescriptionKey: "Dữ liệu thẻ không hợp lệ."])
        }
        ViTheWidgetShared.write(from: dict)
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
        ViTheWidgetShared.write(from: object)
    }

    func exportData(_ object: [String: Any]) throws -> URL {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let name = "ViThe_SaoLuu_\(f.string(from: Date())).json"
        let out = fm.temporaryDirectory.appendingPathComponent(name)
        try data.write(to: out, options: .atomic)
        return out
    }
}
