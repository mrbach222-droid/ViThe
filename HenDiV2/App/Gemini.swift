import Foundation
import Security

enum GeminiError: LocalizedError {
    case noKey, keychain(OSStatus), quota, http(Int), empty
    var errorDescription: String? {
        switch self {
        case .noKey: "Nhập API key từ Google AI Studio trong Cài đặt."
        case .keychain(let status): "Keychain báo lỗi (\(status))."
        case .quota: "Đã chạm giới hạn yêu cầu. Hãy kiểm tra hạn mức trong Google AI Studio."
        case .http(let status): "Gemini trả về HTTP \(status)."
        case .empty: "Gemini chưa trả về nội dung dùng được."
        }
    }
}

enum GeminiKey {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "vn.ngocbach.hendi.personal.gemini",
        kSecAttrAccount as String: "ai-studio"
    ]

    static func read() throws -> String {
        var request = query
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        guard status != errSecItemNotFound else { throw GeminiError.noKey }
        guard status == errSecSuccess, let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else { throw GeminiError.keychain(status) }
        return value
    }

    static func save(_ value: String) throws {
        let data = Data(value.utf8)
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var request = query
            request[kSecValueData as String] = data
            request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            let added = SecItemAdd(request as CFDictionary, nil)
            guard added == errSecSuccess else { throw GeminiError.keychain(added) }
        } else if status != errSecSuccess {
            throw GeminiError.keychain(status)
        }
    }

    static func remove() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw GeminiError.keychain(status) }
    }
}

actor Gemini {
    static let shared = Gemini()
    private let models = ["gemini-2.5-flash-lite", "gemini-2.5-flash"]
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

    func generate(_ prompt: String, image: Data? = nil, json: Bool = false) async throws -> String {
        let key = try GeminiKey.read()
        var parts: [[String: Any]] = [["text": prompt]]
        if let image {
            parts.append(["inline_data": ["mime_type": "image/jpeg", "data": image.base64EncodedString()]])
        }
        var config: [String: Any] = ["maxOutputTokens": 1024, "thinkingConfig": ["thinkingBudget": 0]]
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
