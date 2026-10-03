import CryptoKit
import Foundation

final class FirebaseSyncService {
    static let shared = FirebaseSyncService()

    struct Config: Codable {
        var apiKey: String
        var databaseURL: String
        var groupCode: String
        var displayName: String
    }

    private struct AuthState: Codable {
        var uid: String
        var idToken: String
        var refreshToken: String
        var expiresAt: Date
    }

    private let defaults = UserDefaults.standard
    private let session: URLSession
    private let configKey = "hendi.firebase.config.v1"
    private let authKey = "hendi.firebase.auth.v1"

    private init() {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 12
        c.timeoutIntervalForResource = 20
        session = URLSession(configuration: c)
    }

    func configure(_ object: [String: Any]) throws -> [String: Any] {
        let apiKey = (object["apiKey"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let databaseURL = (object["databaseURL"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let groupCode = (object["groupCode"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = (object["displayName"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        guard !apiKey.isEmpty, !databaseURL.isEmpty, !groupCode.isEmpty, !displayName.isEmpty else {
            throw NSError(domain: "HenDiSocial", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Cần đủ API key, Database URL, mã nhóm và tên hiển thị."
            ])
        }

        guard databaseURL.hasPrefix("https://") else {
            throw NSError(domain: "HenDiSocial", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Database URL phải bắt đầu bằng https://"
            ])
        }

        let config = Config(
            apiKey: apiKey,
            databaseURL: databaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")),
            groupCode: groupCode,
            displayName: displayName
        )
        let data = try JSONEncoder().encode(config)
        defaults.set(data, forKey: configKey)

        // Đổi project/API key thì đăng nhập anonymous lại để tránh token project cũ.
        defaults.removeObject(forKey: authKey)

        return status()
    }

    func clear() -> [String: Any] {
        defaults.removeObject(forKey: configKey)
        defaults.removeObject(forKey: authKey)
        return status()
    }

    func status() -> [String: Any] {
        guard let config = loadConfig() else {
            return [
                "configured": false,
                "displayName": "",
                "groupCode": "",
                "signedIn": false
            ]
        }
        let auth = loadAuth()
        return [
            "configured": true,
            "displayName": config.displayName,
            "groupCode": config.groupCode,
            "signedIn": auth != nil,
            "uid": auth?.uid ?? ""
        ]
    }

    func pushPlan(_ plan: [String: Any]) async throws -> [String: Any] {
        let (config, auth) = try await ready()
        guard let planID = plan["id"] as? String, !planID.isEmpty else {
            throw NSError(domain: "HenDiSocial", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "Plan thiếu id."
            ])
        }

        var payload = plan
        payload["sharedByName"] = config.displayName
        payload["sharedByUID"] = auth.uid
        payload["sharedUpdatedAt"] = ISO8601DateFormatter().string(from: Date())

        let path = "groups/\(groupKey(config.groupCode))/plans/\(safeKey(planID))"
        try await put(path: path, object: payload, config: config, auth: auth)
        return ["uploaded": true, "planId": planID, "displayName": config.displayName]
    }

    func deletePlan(_ planID: String) async throws -> [String: Any] {
        let (config, auth) = try await ready()
        let path = "groups/\(groupKey(config.groupCode))/plans/\(safeKey(planID))"
        try await delete(path: path, config: config, auth: auth)
        return ["deleted": true, "planId": planID]
    }

    func markVisited(planID: String, title: String?) async throws -> [String: Any] {
        let (config, auth) = try await ready()
        let record: [String: Any] = [
            "uid": auth.uid,
            "name": config.displayName,
            "visitedAt": ISO8601DateFormatter().string(from: Date()),
            "title": title ?? ""
        ]
        let path = "groups/\(groupKey(config.groupCode))/visits/\(safeKey(planID))/\(safeKey(auth.uid))"
        try await put(path: path, object: record, config: config, auth: auth)
        return ["visited": true, "planId": planID, "name": config.displayName]
    }

    func unmarkVisited(planID: String) async throws -> [String: Any] {
        let (config, auth) = try await ready()
        let path = "groups/\(groupKey(config.groupCode))/visits/\(safeKey(planID))/\(safeKey(auth.uid))"
        try await delete(path: path, config: config, auth: auth)
        return ["visited": false, "planId": planID]
    }

    func fetchSharedData() async throws -> [String: Any] {
        let (config, auth) = try await ready()
        let path = "groups/\(groupKey(config.groupCode))"
        let object = try await get(path: path, config: config, auth: auth)
        let group = object as? [String: Any] ?? [:]

        let plansDict = group["plans"] as? [String: Any] ?? [:]
        let visitsDict = group["visits"] as? [String: Any] ?? [:]

        let plans: [[String: Any]] = plansDict.values.compactMap { $0 as? [String: Any] }
        var visits: [String: [[String: Any]]] = [:]
        for (planID, value) in visitsDict {
            let byUser = value as? [String: Any] ?? [:]
            visits[planID] = byUser.values.compactMap { $0 as? [String: Any] }
        }

        return [
            "plans": plans,
            "visits": visits,
            "displayName": config.displayName,
            "groupCode": config.groupCode,
            "uid": auth.uid,
            "fetchedAt": ISO8601DateFormatter().string(from: Date())
        ]
    }

    private func loadConfig() -> Config? {
        guard let data = defaults.data(forKey: configKey) else { return nil }
        return try? JSONDecoder().decode(Config.self, from: data)
    }

    private func loadAuth() -> AuthState? {
        guard let data = defaults.data(forKey: authKey) else { return nil }
        return try? JSONDecoder().decode(AuthState.self, from: data)
    }

    private func saveAuth(_ auth: AuthState) {
        if let data = try? JSONEncoder().encode(auth) {
            defaults.set(data, forKey: authKey)
        }
    }

    private func ready() async throws -> (Config, AuthState) {
        guard let config = loadConfig() else {
            throw NSError(domain: "HenDiSocial", code: 4, userInfo: [
                NSLocalizedDescriptionKey: "Chưa cấu hình Đồng bộ bạn bè."
            ])
        }

        if let auth = loadAuth(), auth.expiresAt.timeIntervalSinceNow > 300 {
            return (config, auth)
        }

        if let auth = loadAuth(), !auth.refreshToken.isEmpty {
            do {
                let refreshed = try await refreshAuth(auth.refreshToken, config: config)
                saveAuth(refreshed)
                return (config, refreshed)
            } catch {
                defaults.removeObject(forKey: authKey)
            }
        }

        let auth = try await signInAnonymous(config: config)
        saveAuth(auth)
        return (config, auth)
    }

    private func signInAnonymous(config: Config) async throws -> AuthState {
        guard let url = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=\(config.apiKey)") else {
            throw NSError(domain: "HenDiSocial", code: 5)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["returnSecureToken": true])

        let value = try await json(request)
        guard let uid = value["localId"] as? String,
              let idToken = value["idToken"] as? String,
              let refreshToken = value["refreshToken"] as? String else {
            throw NSError(domain: "HenDiSocial", code: 6, userInfo: [
                NSLocalizedDescriptionKey: (value["error"] as? [String: Any])?["message"] as? String ?? "Không đăng nhập Firebase được."
            ])
        }

        let seconds = Double(value["expiresIn"] as? String ?? "3600") ?? 3600
        return AuthState(
            uid: uid,
            idToken: idToken,
            refreshToken: refreshToken,
            expiresAt: Date().addingTimeInterval(seconds)
        )
    }

    private func refreshAuth(_ refreshToken: String, config: Config) async throws -> AuthState {
        guard let url = URL(string: "https://securetoken.googleapis.com/v1/token?key=\(config.apiKey)") else {
            throw NSError(domain: "HenDiSocial", code: 7)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "grant_type=refresh_token&refresh_token=" + urlEncode(refreshToken)
        request.httpBody = body.data(using: .utf8)

        let value = try await json(request)
        guard let uid = value["user_id"] as? String,
              let idToken = value["id_token"] as? String,
              let newRefresh = value["refresh_token"] as? String else {
            throw NSError(domain: "HenDiSocial", code: 8, userInfo: [
                NSLocalizedDescriptionKey: "Không làm mới phiên Firebase được."
            ])
        }

        let seconds = Double(value["expires_in"] as? String ?? "3600") ?? 3600
        return AuthState(
            uid: uid,
            idToken: idToken,
            refreshToken: newRefresh,
            expiresAt: Date().addingTimeInterval(seconds)
        )
    }

    private func databaseRequest(
        path: String,
        method: String,
        object: Any?,
        config: Config,
        auth: AuthState
    ) throws -> URLRequest {
        let escaped = path.split(separator: "/").map { String($0) }.joined(separator: "/")
        guard let url = URL(string: "\(config.databaseURL)/\(escaped).json?auth=\(urlEncode(auth.idToken))") else {
            throw NSError(domain: "HenDiSocial", code: 9)
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let object {
            request.httpBody = try JSONSerialization.data(withJSONObject: object)
        }
        return request
    }

    private func put(path: String, object: Any, config: Config, auth: AuthState) async throws {
        let request = try databaseRequest(path: path, method: "PUT", object: object, config: config, auth: auth)
        _ = try await json(request)
    }

    private func delete(path: String, config: Config, auth: AuthState) async throws {
        let request = try databaseRequest(path: path, method: "DELETE", object: nil, config: config, auth: auth)
        _ = try await json(request)
    }

    private func get(path: String, config: Config, auth: AuthState) async throws -> Any {
        let request = try databaseRequest(path: path, method: "GET", object: nil, config: config, auth: auth)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "HenDiSocial", code: 10, userInfo: [
                NSLocalizedDescriptionKey: "Không đọc được dữ liệu nhóm."
            ])
        }
        if data == Data("null".utf8) { return [:] }
        return try JSONSerialization.jsonObject(with: data)
    }

    private func json(_ request: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await session.data(for: request)
        let value = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let message = ((value["error"] as? [String: Any])?["message"] as? String)
                ?? (value["error"] as? String)
                ?? "Firebase trả lỗi."
            throw NSError(domain: "HenDiSocial", code: 11, userInfo: [
                NSLocalizedDescriptionKey: message
            ])
        }
        return value
    }

    private func groupKey(_ code: String) -> String {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let digest = SHA256.hash(data: Data(normalized.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func safeKey(_ value: String) -> String {
        let bad = CharacterSet(charactersIn: ".#$[]/")
        return value.components(separatedBy: bad).joined(separator: "_")
    }

    private func urlEncode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
    }
}
