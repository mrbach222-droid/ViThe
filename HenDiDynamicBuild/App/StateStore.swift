import Foundation

final class StateStore {
    static let shared = StateStore()
    private let fm = FileManager.default
    private var activeURL: URL?

    private var appSupport: URL {
        let root = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("HenDi", isDirectory: true)
    }

    private var defaultURL: URL { appSupport.appendingPathComponent("hendi_state.json") }

    private init() {}

    private func ensureDirectory() throws {
        try fm.createDirectory(at: appSupport, withIntermediateDirectories: true)
    }

    private func candidateURLs() -> [URL] {
        var urls: [URL] = [defaultURL]
        let roots = [
            appSupport,
            fm.urls(for: .documentDirectory, in: .userDomainMask)[0],
            fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        ]
        let names = ["state.json","hendi.json","hendi_state.json","HenDi.json","data.json"]
        for root in roots {
            for n in names { urls.append(root.appendingPathComponent(n)) }
            if let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isRegularFileKey,.fileSizeKey,.contentModificationDateKey], options: [.skipsHiddenFiles]) {
                urls.append(contentsOf: items.filter { $0.pathExtension.lowercased() == "json" })
            }
        }
        var seen = Set<String>()
        return urls.filter { seen.insert($0.path).inserted }
    }

    private func looksLikeHenDiState(_ value: Any) -> [String:Any]? {
        guard let dict = value as? [String:Any] else { return nil }
        if dict["appointments"] != nil || dict["favoritePlanIds"] != nil || dict["customPlaces"] != nil || dict["settings"] != nil {
            return dict
        }
        return nil
    }

    func loadObject() -> [String:Any] {
        for url in candidateURLs() {
            guard let data = try? Data(contentsOf: url), data.count < 8_000_000,
                  let obj = try? JSONSerialization.jsonObject(with: data),
                  let state = looksLikeHenDiState(obj) else { continue }
            activeURL = url
            return state
        }
        return [:]
    }

    func saveObject(_ object: [String:Any]) throws {
        try ensureDirectory()
        let url = activeURL ?? defaultURL
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url, options: .atomic)
        activeURL = url
    }

    func exportData(_ object: [String:Any]) throws -> URL {
        let url = fm.temporaryDirectory.appendingPathComponent("HenDi_SaoLuu_\(Int(Date().timeIntervalSince1970)).json")
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url, options: .atomic)
        return url
    }
}
