import Foundation
import Security

enum GeminiError: LocalizedError {
    case noKey, keychain(OSStatus), quota, http(Int), invalidKey, denied, empty
    var errorDescription: String? {
        switch self {
        case .noKey: "Nhập API key từ Google AI Studio trong Cài đặt."
        case .keychain(let status): "Keychain báo lỗi (\(status))."
        case .quota: "Đã chạm giới hạn yêu cầu. Hãy kiểm tra hạn mức trong Google AI Studio."
        case .http(let status): "Gemini trả về HTTP \(status)."
        case .invalidKey: "Google không chấp nhận khóa này. Hãy sao chép lại key trong Google AI Studio."
        case .denied: "Google từ chối quyền truy cập. Kiểm tra giới hạn khóa và quyền của dự án."
        case .empty: "Gemini chưa trả về nội dung dùng được."
        }
    }
}

enum GeminiKey {
    private static let lock = NSLock()
    private static var sessionKey: String?

    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "vn.ngocbach.hendi.personal.gemini",
        kSecAttrAccount as String: "ai-studio"
    ]

    static func read() throws -> String {
        lock.lock()
        defer { lock.unlock() }
        if let sessionKey { return sessionKey }
        var request = query
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        guard status != errSecItemNotFound else { throw GeminiError.noKey }
        guard status == errSecSuccess, let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else { throw GeminiError.keychain(status) }
        return value
    }

    static func save(_ value: String) throws -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let data = Data(value.utf8)
        var status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var request = query
            request[kSecValueData as String] = data
            request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(request as CFDictionary, nil)
        }
        if status == errSecMissingEntitlement {
            sessionKey = value
            return false
        }
        guard status == errSecSuccess else { throw GeminiError.keychain(status) }
        sessionKey = nil
        return true
    }

    static func remove() throws {
        lock.lock()
        defer { lock.unlock() }
        sessionKey = nil
        let status = SecItemDelete(query as CFDictionary)
        guard [errSecSuccess, errSecItemNotFound, errSecMissingEntitlement].contains(status) else { throw GeminiError.keychain(status) }
    }
}

actor Gemini {
    static let shared = Gemini()
    private let models = ["gemini-3.1-flash-lite", "gemini-2.5-flash-lite"]
    private let defaults = UserDefaults.standard

    struct Answer: Decodable {
        struct Candidate: Decodable {
            struct Content: Decodable {
                struct Part: Decodable { let text: String? }
                let parts: [Part]
            }
            let content: Content?
        }
        let candidates: [Candidate]?
    }

    private func reserveRequest() throws {
        let key = "hendi.gemini.requests"
        let now = Date().timeIntervalSince1970
        var times = (defaults.array(forKey: key) as? [Double] ?? []).filter { now - $0 < 86400 }
        guard times.count < 15, times.filter({ now - $0 < 60 }).count < 4 else { throw GeminiError.quota }
        times.append(now)
        defaults.set(times, forKey: key)
    }

    func generate(_ prompt: String, image: Data? = nil, json: Bool = false, testingKey: String? = nil) async throws -> String {
        let key = try testingKey ?? GeminiKey.read()
        var parts: [[String: Any]] = [["text": prompt]]
        if let image {
            parts.append(["inline_data": ["mime_type": "image/jpeg", "data": image.base64EncodedString()]])
        }
        var config: [String: Any] = ["maxOutputTokens": 2048]
        if json { config["responseMimeType"] = "application/json" }
        let body = try JSONSerialization.data(withJSONObject: [
            "contents": [["parts": parts]],
            "generationConfig": config
        ])
        for model in models {
            let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")!
            var request = URLRequest(url: url, timeoutInterval: 25)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            request.httpBody = body
            for attempt in 0...1 {
                try reserveRequest()
                let (data, response) = try await URLSession.shared.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                switch status {
                case 200:
                    let answer = try JSONDecoder().decode(Answer.self, from: data)
                    guard let text = answer.candidates?.first?.content?.parts.compactMap(\.text).joined(),
                          !text.isEmpty else { throw GeminiError.empty }
                    return text
                case 400:
                    let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                    let error = payload?["error"] as? [String: Any]
                    let details = error?["details"] as? [[String: Any]] ?? []
                    if details.contains(where: { ($0["reason"] as? String)?.hasPrefix("API_KEY_") == true }) {
                        throw GeminiError.invalidKey
                    }
                    throw GeminiError.http(status)
                case 401: throw GeminiError.invalidKey
                case 403: throw GeminiError.denied
                case 404: break
                case 429: throw GeminiError.quota
                case 500 where attempt == 0, 503 where attempt == 0:
                    try await Task.sleep(for: .seconds(2))
                    continue
                default: throw GeminiError.http(status)
                }
                if status == 404 { break }
            }
        }
        throw GeminiError.http(404)
    }
}
