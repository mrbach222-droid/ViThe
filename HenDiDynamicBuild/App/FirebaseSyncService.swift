import CryptoKit
import Foundation

final class FirebaseSyncService {
    static let shared = FirebaseSyncService()

    struct Config: Codable {
        var groupCode: String
        var displayName: String
    }

    private let defaults = UserDefaults.standard
    private let session: URLSession
    private let configKey = "hendi.friend-sync.config.v2"
    private let deviceKey = "hendi.friend-sync.device-id.v1"
    private let baseURL = "https://mantledb.sh/v2"

    private init() {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 10
        c.timeoutIntervalForResource = 16
        session = URLSession(configuration: c)
    }

    func configure(_ object: [String: Any]) throws -> [String: Any] {
        let groupCode = (object["groupCode"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = (object["displayName"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !displayName.isEmpty, !groupCode.isEmpty else {
            throw NSError(domain: "HenDiSocial", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Chỉ cần nhập Tên hiển thị và Mã nhóm."
            ])
        }

        guard groupCode.count >= 4 else {
            throw NSError(domain: "HenDiSocial", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Mã nhóm nên có ít nhất 4 ký tự."
            ])
        }

        let config = Config(groupCode: groupCode, displayName: displayName)
        defaults.set(try JSONEncoder().encode(config), forKey: configKey)

        return status()
    }

    func clear() -> [String: Any] {
        defaults.removeObject(forKey: configKey)
        return status()
    }

    func status() -> [String: Any] {
        guard let config = loadConfig() else {
            return [
                "configured": false,
                "displayName": "",
                "groupCode": "",
                "signedIn": false,
                "backend": "Hẹn Đi Sync"
            ]
        }

        return [
            "configured": true,
            "displayName": config.displayName,
            "groupCode": config.groupCode,
            "signedIn": true,
            "uid": deviceID(),
            "backend": "Hẹn Đi Sync"
        ]
    }

    func pushPlan(_ plan: [String: Any]) async throws -> [String: Any] {
        let config = try ready()
        guard let planID = plan["id"] as? String, !planID.isEmpty else {
            throw NSError(domain: "HenDiSocial", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "Plan thiếu id."
            ])
        }

        var payload = plan
        let now = ISO8601DateFormatter().string(from: Date())
        payload["sharedByName"] = config.displayName
        payload["sharedByUID"] = deviceID()
        payload["sharedUpdatedAt"] = now
        payload["syncBackend"] = "HenDiSync"

        let key = safeKey(planID)
        try await writeEntry(path: "plans/\(key)", object: payload)

        let indexPatch: [String: Any] = [
            key: [
                "planId": planID,
                "updatedAt": now,
                "sharedByName": config.displayName
            ]
        ]
        try await mergeEntry(path: "index-plans", object: indexPatch)

        return [
            "uploaded": true,
            "planId": planID,
            "displayName": config.displayName
        ]
    }

    func deletePlan(_ planID: String) async throws -> [String: Any] {
        _ = try ready()
        let key = safeKey(planID)

        try await deleteEntry(path: "plans/\(key)")
        try await deleteEntry(path: "visits/\(key)")
        try await mergeEntry(path: "index-plans", object: [key: NSNull()])

        return ["deleted": true, "planId": planID]
    }

    func markVisited(planID: String, title: String?) async throws -> [String: Any] {
        let config = try ready()
        let record: [String: Any] = [
            "uid": deviceID(),
            "name": config.displayName,
            "visitedAt": ISO8601DateFormatter().string(from: Date()),
            "title": title ?? ""
        ]

        let path = "visits/\(safeKey(planID))"
        try await mergeEntry(path: path, object: [safeKey(deviceID()): record])

        return [
            "visited": true,
            "planId": planID,
            "name": config.displayName
        ]
    }

    func unmarkVisited(planID: String) async throws -> [String: Any] {
        _ = try ready()
        let path = "visits/\(safeKey(planID))"
        try await mergeEntry(path: path, object: [safeKey(deviceID()): NSNull()])

        return ["visited": false, "planId": planID]
    }

    func fetchSharedData() async throws -> [String: Any] {
        let config = try ready()
        let indexAny = try await readEntry(path: "index-plans")
        let index = indexAny as? [String: Any] ?? [:]

        struct IndexItem {
            let key: String
            let planID: String
            let updatedAt: Date
        }

        let iso = ISO8601DateFormatter()
        let items: [IndexItem] = index.compactMap { key, value in
            let obj = value as? [String: Any] ?? [:]
            let planID = obj["planId"] as? String ?? key
            let updated = (obj["updatedAt"] as? String).flatMap { iso.date(from: $0) } ?? .distantPast
            return IndexItem(key: key, planID: planID, updatedAt: updated)
        }
        .sorted { $0.updatedAt > $1.updatedAt }
        .prefix(40)
        .map { $0 }

        let pairs = await withTaskGroup(
            of: (String, [String: Any]?, [[String: Any]])?.self
        ) { group in
            for item in items {
                group.addTask {
                    do {
                        let planAny = try await self.readEntry(path: "plans/\(item.key)")
                        guard let plan = planAny as? [String: Any] else { return nil }

                        let visitsAny = try? await self.readEntry(path: "visits/\(item.key)")
                        let visitsDict = visitsAny as? [String: Any] ?? [:]
                        let visits = visitsDict.values.compactMap { $0 as? [String: Any] }

                        return (item.planID, plan, visits)
                    } catch {
                        return nil
                    }
                }
            }

            var values: [(String, [String: Any]?, [[String: Any]])] = []
            for await value in group {
                if let value { values.append(value) }
            }
            return values
        }

        var plans: [[String: Any]] = []
        var visits: [String: [[String: Any]]] = [:]

        for (planID, plan, planVisits) in pairs {
            if let plan { plans.append(plan) }
            if !planVisits.isEmpty { visits[planID] = planVisits }
        }

        plans.sort {
            let a = ($0["sharedUpdatedAt"] as? String).flatMap { iso.date(from: $0) } ?? .distantPast
            let b = ($1["sharedUpdatedAt"] as? String).flatMap { iso.date(from: $0) } ?? .distantPast
            return a > b
        }

        return [
            "plans": plans,
            "visits": visits,
            "displayName": config.displayName,
            "groupCode": config.groupCode,
            "uid": deviceID(),
            "backend": "Hẹn Đi Sync",
            "fetchedAt": ISO8601DateFormatter().string(from: Date())
        ]
    }

    private func loadConfig() -> Config? {
        guard let data = defaults.data(forKey: configKey) else { return nil }
        return try? JSONDecoder().decode(Config.self, from: data)
    }

    private func ready() throws -> Config {
        guard let config = loadConfig() else {
            throw NSError(domain: "HenDiSocial", code: 4, userInfo: [
                NSLocalizedDescriptionKey: "Chưa tham gia nhóm Hẹn Đi."
            ])
        }
        return config
    }

    private func deviceID() -> String {
        if let existing = defaults.string(forKey: deviceKey), !existing.isEmpty {
            return existing
        }
        let value = UUID().uuidString.lowercased()
        defaults.set(value, forKey: deviceKey)
        return value
    }

    private func namespace() throws -> String {
        let config = try ready()
        let normalized = config.groupCode
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let seed = "hendi-friends-v2|" + normalized
        let digest = SHA256.hash(data: Data(seed.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return "hendi-" + String(hex.prefix(32))
    }

    private func entryURL(path: String) throws -> URL {
        let ns = try namespace()
        let cleanPath = path
            .split(separator: "/")
            .map { safeKey(String($0)) }
            .joined(separator: "/")

        guard let url = URL(string: "\(baseURL)/\(ns)/\(cleanPath)") else {
            throw NSError(domain: "HenDiSocial", code: 5, userInfo: [
                NSLocalizedDescriptionKey: "Không tạo được đường dẫn đồng bộ."
            ])
        }
        return url
    }

    private func writeEntry(path: String, object: Any) async throws {
        let url = try entryURL(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: object)

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "HenDiSocial", code: 6, userInfo: [
                NSLocalizedDescriptionKey: "Máy chủ đồng bộ đang bận. Hãy thử lại."
            ])
        }
    }

    private func mergeEntry(path: String, object: Any) async throws {
        let url = try entryURL(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: object)

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "HenDiSocial", code: 7)
        }

        if http.statusCode == 404 {
            try await writeEntry(path: path, object: object)
            return
        }

        guard (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "HenDiSocial", code: 8, userInfo: [
                NSLocalizedDescriptionKey: "Chưa cập nhật được nhóm. Hãy thử lại."
            ])
        }
    }

    private func readEntry(path: String) async throws -> Any {
        let url = try entryURL(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "HenDiSocial", code: 9)
        }

        if http.statusCode == 404 { return [:] }

        guard (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "HenDiSocial", code: 10, userInfo: [
                NSLocalizedDescriptionKey: "Không đọc được Plan của nhóm."
            ])
        }

        guard !data.isEmpty else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data)) ?? [:]
    }

    private func deleteEntry(path: String) async throws {
        let url = try entryURL(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { return }
        if http.statusCode == 404 { return }
        guard (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "HenDiSocial", code: 11, userInfo: [
                NSLocalizedDescriptionKey: "Không xóa được dữ liệu nhóm."
            ])
        }
    }

    private func safeKey(_ value: String) -> String {
        let folded = value.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "vi_VN")
        )
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let scalars = folded.unicodeScalars.map { scalar -> Character in
            allowed.contains(scalar) ? Character(String(scalar)) : "-"
        }
        let result = String(scalars)
            .replacingOccurrences(of: "--", with: "-")
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return result.isEmpty ? "item" : String(result.prefix(96))
    }
}
