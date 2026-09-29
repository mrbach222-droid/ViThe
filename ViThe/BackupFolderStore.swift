import Foundation

final class BackupFolderStore {
    static let shared = BackupFolderStore()
    private let defaults = UserDefaults.standard
    private let bookmarkKey = "debt.backup.folder.bookmark"
    private let fm = FileManager.default

    private init() {}

    var isConfigured: Bool { defaults.data(forKey: bookmarkKey) != nil }

    func setFolder(_ url: URL) throws {
        let data = try url.bookmarkData(options: [.minimalBookmark],
                                        includingResourceValuesForKeys: nil,
                                        relativeTo: nil)
        defaults.set(data, forKey: bookmarkKey)
    }

    func clearFolder() {
        defaults.removeObject(forKey: bookmarkKey)
    }

    func displayName() -> String {
        guard let url = try? resolveFolder() else { return "" }
        return url.lastPathComponent
    }

    func backup(state: [String: Any]) throws -> URL {
        try withAppFolder { root in
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd_HHmmss"
            let url = root.appendingPathComponent("backup_\(f.string(from: Date())).json")
            let data = try JSONSerialization.data(withJSONObject: state, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: url, options: .atomic)
            return url
        }
    }

    func saveMedia(_ data: Data, customerId: String) throws -> [String: Any] {
        let safeId = customerId.replacingOccurrences(of: "/", with: "_")
        let name = "IMG_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(6)).jpg"

        if isConfigured {
            return try withAppFolder { root in
                let dir = root.appendingPathComponent("Media", isDirectory: true)
                              .appendingPathComponent(safeId, isDirectory: true)
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                let url = dir.appendingPathComponent(name)
                try data.write(to: url, options: .atomic)
                return ["ref": "Media/\(safeId)/\(name)", "storage": "drive", "name": name]
            }
        }

        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("QuanLyKhachNo", isDirectory: true)
            .appendingPathComponent("Media", isDirectory: true)
            .appendingPathComponent(safeId, isDirectory: true)
        try fm.createDirectory(at: base, withIntermediateDirectories: true)
        let url = base.appendingPathComponent(name)
        try data.write(to: url, options: .atomic)
        return ["ref": url.path, "storage": "local", "name": name]
    }

    private func withAppFolder<T>(_ body: (URL) throws -> T) throws -> T {
        let folder = try resolveFolder()
        let accessed = folder.startAccessingSecurityScopedResource()
        defer { if accessed { folder.stopAccessingSecurityScopedResource() } }
        let root = folder.appendingPathComponent("QuanLyKhachNo", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        return try body(root)
    }

    private func resolveFolder() throws -> URL {
        guard let data = defaults.data(forKey: bookmarkKey) else {
            throw NSError(domain: "QuanLyKhachNo", code: 41,
                          userInfo: [NSLocalizedDescriptionKey: "Chưa chọn thư mục Google Drive."])
        }
        var stale = false
        let url = try URL(resolvingBookmarkData: data,
                          options: [.withoutUI],
                          relativeTo: nil,
                          bookmarkDataIsStale: &stale)
        if stale { try setFolder(url) }
        return url
    }
}
