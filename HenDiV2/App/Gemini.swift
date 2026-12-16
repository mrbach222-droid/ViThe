import CoreLocation
import Foundation
import Security

enum GeminiError: LocalizedError {
    case noKey
    case keychain(OSStatus)
    case quota
    case http(Int)
    case invalidKey
    case denied
    case empty
    case notFound(String?)

    var errorDescription: String? {
        switch self {
        case .noKey:
            "Chưa nhập Gemini API Key. Vào tab Cá nhân → Cài đặt AI để dán khóa miễn phí từ Google AI Studio."
        case .keychain(let status):
            "Keychain báo lỗi (\(status))."
        case .quota:
            "Đã chạm hạn mức gọi Gemini. Ứng dụng tự động chuyển sang bộ lập lịch thông minh cục bộ."
        case .http(let status):
            "Gemini trả về mã HTTP \(status)."
        case .invalidKey:
            "API Key không hợp lệ. Hãy kiểm tra lại khóa trong Google AI Studio."
        case .denied:
            "Google từ chối quyền truy cập với khóa này. Hãy kiểm tra quyền dự án AI Studio."
        case .notFound(let msg):
            "Không có model Gemini nào khả dụng cho khóa này (404)." + (msg.map { " Google báo: \($0)" } ?? "") + " Hãy tạo khóa mới trong Google AI Studio."
        case .empty:
            "Gemini chưa trả về dữ liệu hợp lệ."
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

    static var hasKey: Bool {
        (try? read()).map { !$0.isEmpty } ?? false
    }

    static func read() throws -> String {
        lock.lock()
        defer { lock.unlock() }
        if let sessionKey, !sessionKey.isEmpty { return sessionKey }
        var request = query
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        guard status != errSecItemNotFound else { throw GeminiError.noKey }
        guard status == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty else {
            throw GeminiError.keychain(status)
        }
        return value
    }

    static func save(_ value: String) throws -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let data = Data(trimmed.utf8)
        var status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var request = query
            request[kSecValueData as String] = data
            request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(request as CFDictionary, nil)
        }
        if status == errSecMissingEntitlement {
            sessionKey = trimmed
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
        guard [errSecSuccess, errSecItemNotFound, errSecMissingEntitlement].contains(status) else {
            throw GeminiError.keychain(status)
        }
    }
}

actor Gemini {
    static let shared = Gemini()
    private let fallbackModels = [
        "gemini-flash-latest",
        "gemini-3.5-flash-lite",
        "gemini-3.8-flash",
        "gemini-3.6-flash",
        "gemini-2.5-flash-lite",
        "gemini-2.5-flash"
    ]
    private let cachedModelKey = "hendi.gemini.v22.model"

    /// Hỏi Google danh sách model thực tế mà khóa này dùng được.
    private func discoverModels(key: String) async -> [String] {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models?pageSize=200") else { return [] }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let list = obj["models"] as? [[String: Any]] else { return [] }
        let names: [String] = list.compactMap { m in
            guard let name = m["name"] as? String,
                  let methods = m["supportedGenerationMethods"] as? [String],
                  methods.contains("generateContent") else { return nil }
            return name.replacingOccurrences(of: "models/", with: "")
        }
        let good = names.filter { $0.contains("flash") && !$0.contains("image") && !$0.contains("tts")
            && !$0.contains("live") && !$0.contains("native-audio") && !$0.contains("embedding") && !$0.contains("thinking") }
        // Ưu tiên flash-lite (rẻ, nhanh), rồi flash.
        return good.sorted { a, b in
            (a.contains("lite") ? 0 : 1, a) < (b.contains("lite") ? 0 : 1, b)
        }
    }

    private func apiMessage(_ data: Data) -> String? {
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        return (obj?["error"] as? [String: Any])?["message"] as? String
    }
    private let defaults = UserDefaults.standard

    struct GenerationResult {
        let text: String
        let model: String
    }

    private struct Answer: Decodable {
        struct Candidate: Decodable {
            struct Content: Decodable {
                struct Part: Decodable { let text: String? }
                let parts: [Part]
            }
            let content: Content?
        }
        let candidates: [Candidate]?
    }

    private func checkQuotaBeforeCall() throws {
        let key = "hendi.gemini.v2.requests"
        let now = Date().timeIntervalSince1970
        let recent = (defaults.array(forKey: key) as? [Double] ?? []).filter { now - $0 < 86_400 }
        let lastMinute = recent.filter { now - $0 < 60 }
        guard recent.count < 250, lastMinute.count < 10 else {
            throw GeminiError.quota
        }
    }

    private func recordSuccessfulCall() {
        let key = "hendi.gemini.v2.requests"
        let now = Date().timeIntervalSince1970
        var times = (defaults.array(forKey: key) as? [Double] ?? []).filter { now - $0 < 86_400 }
        times.append(now)
        defaults.set(times, forKey: key)
    }

    func generateWithModel(
        _ prompt: String,
        image: Data? = nil,
        json: Bool = false,
        maxTokens: Int = 2048,
        testingKey: String? = nil
    ) async throws -> GenerationResult {
        let key = try testingKey ?? GeminiKey.read()
        try checkQuotaBeforeCall()

        var parts: [[String: Any]] = [["text": prompt]]
        if let image {
            parts.append([
                "inline_data": [
                    "mime_type": "image/jpeg",
                    "data": image.base64EncodedString()
                ]
            ])
        }
        var config: [String: Any] = [
            "maxOutputTokens": maxTokens,
            "temperature": json ? 0.35 : 0.5
        ]
        if json {
            config["responseMimeType"] = "application/json"
        }
        let body = try JSONSerialization.data(withJSONObject: [
            "contents": [["parts": parts]],
            "generationConfig": config
        ])

        var models: [String] = []
        if let cached = defaults.string(forKey: cachedModelKey) { models.append(cached) }
        models += fallbackModels.filter { !models.contains($0) }
        var discovered = false
        var lastMessage: String?
        var index = 0
        while index < models.count {
            let model = models[index]
            index += 1
            guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent") else {
                continue
            }
            var request = URLRequest(url: url, timeoutInterval: 22)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            request.httpBody = body

            for attempt in 0...1 {
                let (data, response) = try await URLSession.shared.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                switch status {
                case 200:
                    let answer = try JSONDecoder().decode(Answer.self, from: data)
                    guard let rawText = answer.candidates?.first?.content?.parts.compactMap(\.text).joined(),
                          !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        throw GeminiError.empty
                    }
                    recordSuccessfulCall()
                    defaults.set(model, forKey: cachedModelKey)
                    let finalText = json ? Self.extractCleanJSON(from: rawText) : rawText
                    return GenerationResult(text: finalText, model: model)
                case 400:
                    let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                    let error = payload?["error"] as? [String: Any]
                    let msg = (error?["message"] as? String ?? "").lowercased()
                    let details = error?["details"] as? [[String: Any]] ?? []
                    if msg.contains("api key") || details.contains(where: { ($0["reason"] as? String)?.hasPrefix("API_KEY_") == true }) {
                        throw GeminiError.invalidKey
                    }
                    throw GeminiError.http(status)
                case 401:
                    throw GeminiError.invalidKey
                case 403:
                    throw GeminiError.denied
                case 404:
                    lastMessage = apiMessage(data)
                    defaults.removeObject(forKey: cachedModelKey)
                    if !discovered {
                        discovered = true
                        let found = await discoverModels(key: key)
                        models += found.filter { !models.contains($0) }
                    }
                case 429:
                    throw GeminiError.quota
                case 500 where attempt == 0, 503 where attempt == 0:
                    try await Task.sleep(for: .seconds(1.8))
                    continue
                default:
                    throw GeminiError.http(status)
                }
                if status == 404 { break }
            }
        }
        throw GeminiError.notFound(lastMessage)
    }

    func generate(
        _ prompt: String,
        image: Data? = nil,
        json: Bool = false,
        testingKey: String? = nil
    ) async throws -> String {
        try await generateWithModel(prompt, image: image, json: json, testingKey: testingKey).text
    }

    static func extractCleanJSON(from raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("```") {
            if let firstNewline = s.firstIndex(of: "\n") {
                s = String(s[s.index(after: firstNewline)...])
            }
            if let closing = s.range(of: "```", options: .backwards) {
                s = String(s[..<closing.lowerBound])
            }
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Bộ Kiến trúc Lịch trình AI + Dự phòng Thông minh Cục bộ (3C, 3D, 3F, 5)

enum ItineraryPlannerEngine {
    private struct AIPlanResponse: Decodable {
        struct AIStop: Decodable {
            let period: String
            let role: String?
            let candidateIndex: Int
            let durationMinutes: Int?
            let estimatedCostPerPersonVND: Int?
            let reason: String?
        }
        let title: String?
        let summary: String?
        let stops: [AIStop]
    }

    private struct AIPatchResponse: Decodable {
        struct PatchItem: Decodable {
            let itemIndex: Int?
            let period: String?
            let role: String?
            let candidateIndex: Int
            let durationMinutes: Int?
            let estimatedCostPerPersonVND: Int?
            let reason: String?
        }
        let summaryNote: String?
        let replacements: [PatchItem]?
        let additions: [PatchItem]?
    }

    /// Xây dựng lịch trình 4 khung (Sáng - Trưa - Chiều - Tối) từ danh sách địa điểm thực tế đã xác minh
    static func buildFullDayPlan(
        candidates: [VerifiedPlace],
        center: CLLocationCoordinate2D,
        areaTitle: String,
        preferences: UserPreferences,
        usedOfflinePlaces: Bool
    ) async -> ItineraryPlan {
        let pool = Array(candidates.prefix(36))
        guard !pool.isEmpty else {
            return emptyFallbackPlan(center: center, areaTitle: areaTitle, preferences: preferences)
        }

        var rawItems: [ItineraryItem] = []
        var planTitle = "Lịch trình \(areaTitle)"
        var sloganNote = "Lộ trình cân bằng ẩm thực, cà phê, khám phá và thư giãn."
        var aiModel: String?

        if GeminiKey.hasKey {
            if let aiBuilt = try? await generateViaGemini(
                pool: pool,
                center: center,
                areaTitle: areaTitle,
                preferences: preferences
            ) {
                rawItems = aiBuilt.items
                planTitle = aiBuilt.title
                sloganNote = aiBuilt.summary
                aiModel = aiBuilt.model
            }
        }

        if rawItems.count < 4 {
            let localBuilt = buildDeterministicBalancedItems(
                pool: pool,
                center: center,
                areaTitle: areaTitle,
                preferences: preferences
            )
            rawItems = localBuilt.items
            planTitle = localBuilt.title
            sloganNote = GeminiKey.hasKey
                ? "Đã lập lịch bằng thuật toán tối ưu địa lý cục bộ (Gemini tạm bận hoặc mất kết nối)."
                : localBuilt.summary
        }

        let timedItems = await RoutingService.recalculateTimelineAndLegs(
            items: rawItems,
            origin: center,
            scheduledDate: preferences.departureDate,
            transport: preferences.transport
        )

        return ItineraryPlan(
            id: UUID().uuidString,
            title: planTitle,
            sloganNote: sloganNote,
            createdAt: Date(),
            scheduledDate: preferences.departureDate,
            areaTitle: areaTitle,
            centerLatitude: center.latitude,
            centerLongitude: center.longitude,
            radiusKm: preferences.radius.rawValue,
            budget: preferences.budget,
            companion: preferences.companion,
            peopleCount: max(1, preferences.peopleCount),
            interests: Array(preferences.interests),
            transport: preferences.transport,
            rainyMode: preferences.rainyDayMode,
            aiModelUsed: aiModel,
            usedOfflineFallback: usedOfflinePlaces || aiModel == nil,
            items: timedItems,
            isFavorite: false
        )
    }

    // MARK: Gọi Gemini lập lịch JSON có kiểm chứng chặt theo chỉ mục pool

    private static func generateViaGemini(
        pool: [VerifiedPlace],
        center: CLLocationCoordinate2D,
        areaTitle: String,
        preferences: UserPreferences
    ) async throws -> (items: [ItineraryItem], title: String, summary: String, model: String) {
        let originLoc = CLLocation(latitude: center.latitude, longitude: center.longitude)
        let candidateLines = pool.enumerated().map { idx, p -> String in
            let km = String(format: "%.1fkm", p.clLocation.distance(from: originLoc) / 1000)
            let roles = p.roles.map(\.rawValue).joined(separator: ",")
            let indoor = p.isIndoorFriendly ? "trong_nha" : "ngoai_troi"
            let costHint = p.baseCostPerPersonVND.map { "\($0)đ" } ?? "uoc_tinh"
            let hours = p.openingHours.map { "mở:\($0)" } ?? "mở:chua_ro"
            let story = [p.mustTry, p.localSummary].compactMap { $0 }.joined(separator: " · ")
            return "[\(idx)] \(p.name) | \(p.address) | cách \(km) | loại:\(roles) | \(indoor) | giá:\(costHint) | \(hours)\(story.isEmpty ? "" : " | mô_tả:\(story)")"
        }.joined(separator: "\n")

        let interestNames = preferences.interests.map(\.title).joined(separator: ", ")
        let rainRule = preferences.rainyDayMode
            ? "Đang bật chế độ TRỜI MƯA: bắt buộc ưu tiên địa điểm trong_nha, tránh công viên/đi bộ ngoài trời."
            : "Kết hợp hài hòa không gian thoáng đãng và điểm dừng chân dễ chịu."

        let prompt = """
        Bạn là kiến trúc sư lịch trình du lịch & trải nghiệm thực tế của ứng dụng iOS "Hẹn Đi".
        Khu vực: \(areaTitle) (bán kính tối đa \(preferences.radius.rawValue) km).
        Người đi: \(preferences.companion.title) (\(preferences.peopleCount) người - phong cách: \(preferences.companion.promptHint)).
        Ngân sách mục tiêu/người cả ngày: \(preferences.budget.title) (khoảng \(preferences.budget.targetPerPersonVND) VND/người).
        Sở thích ưu tiên: \(interestNames.isEmpty ? "Cân bằng ăn uống, cà phê, tham quan, chụp ảnh" : interestNames).
        Phương tiện: \(preferences.transport.title). Ghi chú thêm: \(preferences.customNote.isEmpty ? "Không" : preferences.customNote).
        \(rainRule)

        QUY TẮC BẮT BUỘC:
        1. CHỈ ĐƯỢC CHỌN địa điểm từ danh sách đã xác minh dưới đây thông qua số `candidateIndex` (0 đến \(pool.count - 1)). Tuyệt đối KHÔNG tự bịa địa điểm ngoài danh sách.
        2. Không lặp lại `candidateIndex` trong lịch trình.
        3. Phải lập đủ 4 khung trong ngày (tổng 7–8 hoạt động, kết hợp ăn uống + cà phê + tham quan/văn hóa + ngắm cảnh/giải trí, KHÔNG chỉ liệt kê toàn quán ăn):
           - "morning": 2 hoạt động (ví dụ: meal_morning + coffee hoặc culture_explore)
           - "noon": 2 hoạt động (ví dụ: meal_noon + relax)
           - "afternoon": 2 hoạt động (ví dụ: culture_explore hoặc entertainment + scenic_photo)
           - "evening": 2 hoạt động (ví dụ: meal_evening + night_walk hoặc entertainment)
        4. Sắp xếp các điểm gần nhau theo tuyến đường hợp lý. Tổng `estimatedCostPerPersonVND` của cả ngày phải phù hợp mức \(preferences.budget.title).
        5. BẮT BUỘC tôn trọng giờ mở cửa (`mở:`): sáng ~07:00–10:30, trưa ~11:00–14:00, chiều ~14:00–17:30, tối ~18:00–22:00. Không xếp quán vào buổi nó đóng cửa.
        6. KHÔNG chọn địa điểm chỉ là tên một con đường/phố trơn.
        7. `reason` viết 3–5 câu như một người bạn địa phương kể chuyện: không gian quán ra sao, món/ trải nghiệm nên thử, cảm nhận chung của khách hay nhận xét, mẹo nhỏ (giờ nên đến, chỗ gửi xe...). Chỉ dựa vào `mô_tả` và hiểu biết phổ biến; không bịa số sao/điểm đánh giá cụ thể.
        8. `estimatedCostPerPersonVND` là chi phí MỖI NGƯỜI, sát giá thực (món bình dân 30–60k).
        9. Trả về DUY NHẤT JSON đúng cấu trúc:
        {
          "title": "Tên lịch trình ngắn gọn hấp dẫn",
          "summary": "1 câu mô tả điểm nhấn hành trình",
          "stops": [
            {
              "period": "morning|noon|afternoon|evening",
              "role": "meal_morning|coffee|culture_explore|meal_noon|relax|entertainment|scenic_photo|meal_evening|night_walk",
              "candidateIndex": 0,
              "durationMinutes": 60,
              "estimatedCostPerPersonVND": 55000,
              "reason": "3–5 câu kể chuyện tự nhiên về địa điểm"
            }
          ]
        }

        DANH SÁCH ĐỊA ĐIỂM THỰC TẾ ĐÃ XÁC MINH:
        \(candidateLines)
        """

        let gen = try await Gemini.shared.generateWithModel(prompt, json: true, maxTokens: 8192)
        let decoded = try JSONDecoder().decode(AIPlanResponse.self, from: Data(gen.text.utf8))

        var usedIndices = Set<Int>()
        var items: [ItineraryItem] = []
        let headcount = max(1, preferences.peopleCount)

        for stop in decoded.stops {
            guard pool.indices.contains(stop.candidateIndex),
                  !usedIndices.contains(stop.candidateIndex),
                  let period = DayPeriod(rawValue: stop.period) else {
                continue
            }
            let periodHour: Double = switch period {
            case .morning: 8.0
            case .noon: 12.0
            case .afternoon: 15.5
            case .evening: 19.0
            }
            guard isOpen(pool[stop.candidateIndex], at: periodHour) else { continue }
            usedIndices.insert(stop.candidateIndex)
            let place = pool[stop.candidateIndex]
            let role = stop.role.flatMap(ActivityRole.init(rawValue:)) ?? defaultRole(for: period, existingInPeriod: items.filter { $0.period == period }.count)
            let duration = max(35, min(150, stop.durationMinutes ?? role.defaultDurationMinutes))
            let perPerson = calibratePerPersonCost(
                suggested: stop.estimatedCostPerPersonVND ?? place.baseCostPerPersonVND,
                role: role,
                budget: preferences.budget
            )
            let reason = (stop.reason?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                ?? defaultReason(for: place, role: role, companion: preferences.companion)

            items.append(
                ItineraryItem(
                    id: UUID().uuidString,
                    period: period,
                    role: role,
                    place: place,
                    startTime: preferences.departureDate,
                    endTime: preferences.departureDate,
                    durationMinutes: duration,
                    distanceFromPreviousKm: 0,
                    travelMinutesFromPrevious: 0,
                    estimatedCostTotalVND: perPerson * headcount,
                    reason: reason
                )
            )
        }

        // Đảm bảo mỗi buổi Sáng - Trưa - Chiều - Tối đều có ít nhất 1 hoạt động thực tế
        for period in DayPeriod.allCases where !items.contains(where: { $0.period == period }) {
            let role = defaultRole(for: period, existingInPeriod: 0)
            if let fallbackIdx = bestCandidateIndex(in: pool, for: role, excluding: usedIndices, anchor: center, rainyMode: preferences.rainyDayMode) {
                usedIndices.insert(fallbackIdx)
                let p = pool[fallbackIdx]
                let cost = calibratePerPersonCost(suggested: p.baseCostPerPersonVND, role: role, budget: preferences.budget) * headcount
                items.append(
                    ItineraryItem(
                        id: UUID().uuidString,
                        period: period,
                        role: role,
                        place: p,
                        startTime: preferences.departureDate,
                        endTime: preferences.departureDate,
                        durationMinutes: role.defaultDurationMinutes,
                        distanceFromPreviousKm: 0,
                        travelMinutesFromPrevious: 0,
                        estimatedCostTotalVND: cost,
                        reason: defaultReason(for: p, role: role, companion: preferences.companion)
                    )
                )
            }
        }

        guard items.count >= 4 else { throw GeminiError.empty }
        return (
            items,
            decoded.title ?? "Một ngày tại \(areaTitle)",
            decoded.summary ?? "Lịch trình AI thiết kế riêng cho \(preferences.companion.title.lowercased()).",
            gen.model
        )
    }

    // MARK: Bộ lập lịch cục bộ thông minh (Hoạt động 100% khi không có mạng / chưa nhập Gemini Key)

    static func buildDeterministicBalancedItems(
        pool: [VerifiedPlace],
        center: CLLocationCoordinate2D,
        areaTitle: String,
        preferences: UserPreferences
    ) -> (items: [ItineraryItem], title: String, summary: String) {
        let blueprint: [(DayPeriod, ActivityRole)] = [
            (.morning, .mealMorning),
            (.morning, preferences.interests.contains(.culture) ? .cultureExplore : .coffee),
            (.noon, .mealNoon),
            (.noon, .relax),
            (.afternoon, preferences.interests.contains(.entertainment) || preferences.interests.contains(.shopping) ? .entertainment : .cultureExplore),
            (.afternoon, preferences.rainyDayMode ? .coffee : .scenicPhoto),
            (.evening, .mealEvening),
            (.evening, preferences.rainyDayMode ? .entertainment : .nightWalk)
        ]

        var used = Set<Int>()
        var items: [ItineraryItem] = []
        var anchor = center
        let headcount = max(1, preferences.peopleCount)

        for (period, role) in blueprint {
            guard let idx = bestCandidateIndex(
                in: pool,
                for: role,
                excluding: used,
                anchor: anchor,
                rainyMode: preferences.rainyDayMode
            ) else { continue }
            used.insert(idx)
            let place = pool[idx]
            anchor = place.coordinate
            let perPerson = calibratePerPersonCost(
                suggested: place.baseCostPerPersonVND,
                role: role,
                budget: preferences.budget
            )
            items.append(
                ItineraryItem(
                    id: UUID().uuidString,
                    period: period,
                    role: role,
                    place: place,
                    startTime: preferences.departureDate,
                    endTime: preferences.departureDate,
                    durationMinutes: role.defaultDurationMinutes,
                    distanceFromPreviousKm: 0,
                    travelMinutesFromPrevious: 0,
                    estimatedCostTotalVND: perPerson * headcount,
                    reason: defaultReason(for: place, role: role, companion: preferences.companion)
                )
            )
        }

        let title = "Trọn ngày khám phá \(areaTitle)"
        let summary = "Lộ trình tối ưu quãng đường cho \(preferences.companion.title.lowercased()) · Ngân sách \(preferences.budget.shortTitle)."
        return (items, title, summary)
    }

    // MARK: - AI Tương tác chỉnh sửa từng phần lịch trình (3F)

    static func modifyPlan(
        _ plan: ItineraryPlan,
        action: PlanModificationAction,
        candidatePool: [VerifiedPlace],
        preferences: UserPreferences
    ) async -> (updatedPlan: ItineraryPlan, feedbackMessage: String) {
        var working = plan
        let usedIDs = Set(working.items.map { $0.place.id })
        let headcount = max(1, working.peopleCount)
        var message = "Đã cập nhật lịch trình."

        switch action {
        case .replaceStop(let itemID):
            guard let idx = working.items.firstIndex(where: { $0.id == itemID }) else {
                return (working, "Không tìm thấy điểm dừng cần đổi.")
            }
            let current = working.items[idx]
            let prevCoord = idx > 0 ? working.items[idx - 1].place.coordinate : working.centerCoordinate
            if let replacement = pickAlternative(
                in: candidatePool,
                role: current.role,
                excludingIDs: usedIDs,
                anchor: prevCoord,
                preferCloserThanMeters: nil,
                maxCostPerPerson: working.budget.maxPerPersonVND / 3,
                rainyOnly: working.rainyMode
            ) {
                let perPerson = calibratePerPersonCost(suggested: replacement.baseCostPerPersonVND, role: current.role, budget: working.budget)
                working.items[idx].place = replacement
                working.items[idx].estimatedCostTotalVND = perPerson * headcount
                working.items[idx].reason = defaultReason(for: replacement, role: current.role, companion: working.companion)
                working.items[idx].isCompleted = false
                message = "Đã đổi sang «\(replacement.name)» và giữ nguyên các khung giờ khác."
            } else {
                return (working, "Chưa có địa điểm thay thế khác trong bán kính \(working.radiusKm) km.")
            }

        case .findCloser(let itemID):
            guard let idx = working.items.firstIndex(where: { $0.id == itemID }) else {
                return (working, "Không tìm thấy điểm dừng.")
            }
            let current = working.items[idx]
            let prevCoord = idx > 0 ? working.items[idx - 1].place.coordinate : working.centerCoordinate
            let prevLoc = CLLocation(latitude: prevCoord.latitude, longitude: prevCoord.longitude)
            let curDist = current.place.clLocation.distance(from: prevLoc)

            if let closer = pickAlternative(
                in: candidatePool,
                role: current.role,
                excludingIDs: usedIDs,
                anchor: prevCoord,
                preferCloserThanMeters: curDist,
                maxCostPerPerson: nil,
                rainyOnly: working.rainyMode
            ) {
                let perPerson = calibratePerPersonCost(suggested: closer.baseCostPerPersonVND, role: current.role, budget: working.budget)
                working.items[idx].place = closer
                working.items[idx].estimatedCostTotalVND = perPerson * headcount
                working.items[idx].reason = "Gần chặng trước hơn để tiết kiệm thời gian di chuyển. " + defaultReason(for: closer, role: current.role, companion: working.companion)
                message = "Đã chuyển sang «\(closer.name)» gần lộ trình hơn."
            } else {
                return (working, "«\(current.place.name)» đã là lựa chọn gần nhất hiện có cho hoạt động này.")
            }

        case .reduceCost:
            let tighterBudget = working.budget.steppedDown
            working.budget = tighterBudget
            var currentExcluded = usedIDs
            var swappedCount = 0
            for idx in working.items.indices {
                let item = working.items[idx]
                let currentPerPerson = item.estimatedCostTotalVND / headcount
                let targetCap = calibratePerPersonCost(suggested: nil, role: item.role, budget: tighterBudget)
                if currentPerPerson > targetCap,
                   let cheaper = candidatePool.first(where: {
                       !currentExcluded.contains($0.id) &&
                       $0.roles.contains(item.role) &&
                       (($0.baseCostPerPersonVND ?? targetCap) <= targetCap)
                   }) {
                    currentExcluded.insert(cheaper.id)
                    working.items[idx].place = cheaper
                    working.items[idx].estimatedCostTotalVND = calibratePerPersonCost(suggested: cheaper.baseCostPerPersonVND, role: item.role, budget: tighterBudget) * headcount
                    working.items[idx].reason = "Tối ưu tiết kiệm chi phí (\(tighterBudget.title)). " + defaultReason(for: cheaper, role: item.role, companion: working.companion)
                    swappedCount += 1
                } else {
                    working.items[idx].estimatedCostTotalVND = min(item.estimatedCostTotalVND, targetCap * headcount)
                }
            }
            message = swappedCount > 0
                ? "Đã tối ưu chi phí xuống mức \(tighterBudget.title) và đổi \(swappedCount) điểm tiết kiệm hơn."
                : "Đã điều chỉnh dự toán chi tiêu gọn nhẹ theo mức \(tighterBudget.title)."

        case .addFunActivity(let preferredPeriod):
            let targetPeriod = preferredPeriod ?? .afternoon
            let funRoles: [ActivityRole] = [.entertainment, .scenicPhoto, .cultureExplore, .coffee]
            let anchor = working.items(for: targetPeriod).last?.place.coordinate ?? working.centerCoordinate
            var picked: (VerifiedPlace, ActivityRole)?
            for r in funRoles {
                if let p = pickAlternative(
                    in: candidatePool,
                    role: r,
                    excludingIDs: usedIDs,
                    anchor: anchor,
                    preferCloserThanMeters: nil,
                    maxCostPerPerson: nil,
                    rainyOnly: working.rainyMode
                ) {
                    picked = (p, r)
                    break
                }
            }
            guard let (newPlace, newRole) = picked else {
                return (working, "Đã dùng hết các hoạt động nổi bật trong khu vực này.")
            }
            let cost = calibratePerPersonCost(suggested: newPlace.baseCostPerPersonVND, role: newRole, budget: working.budget) * headcount
            let newItem = ItineraryItem(
                id: UUID().uuidString,
                period: targetPeriod,
                role: newRole,
                place: newPlace,
                startTime: working.scheduledDate,
                endTime: working.scheduledDate,
                durationMinutes: 55,
                distanceFromPreviousKm: 0,
                travelMinutesFromPrevious: 0,
                estimatedCostTotalVND: cost,
                reason: "Hoạt động thú vị bổ sung cho \(targetPeriod.shortTitle.lowercased()): " + defaultReason(for: newPlace, role: newRole, companion: working.companion)
            )
            working.items.append(newItem)
            message = "Đã thêm «\(newPlace.name)» vào \(targetPeriod.shortTitle.lowercased())."

        case .adaptForRain:
            working.rainyMode = true
            var excluded = usedIDs
            var changed = 0
            for idx in working.items.indices {
                let item = working.items[idx]
                if !item.place.isIndoorFriendly || item.role.isOutdoorHeavy {
                    let indoorRole: ActivityRole = item.role == .scenicPhoto ? .cultureExplore : (item.role == .nightWalk ? .coffee : item.role)
                    if let indoorPlace = candidatePool.first(where: {
                        !excluded.contains($0.id) &&
                        $0.isIndoorFriendly &&
                        ($0.roles.contains(indoorRole) || $0.roles.contains(.entertainment) || $0.roles.contains(.coffee) || $0.roles.contains(.cultureExplore))
                    }) {
                        excluded.insert(indoorPlace.id)
                        working.items[idx].role = indoorRole
                        working.items[idx].place = indoorPlace
                        working.items[idx].reason = "Phương án trong nhà ấm áp, không ngại trời mưa. " + (indoorPlace.localSummary ?? "Không gian có mái che thuận tiện di chuyển.")
                        changed += 1
                    }
                }
            }
            message = changed > 0
                ? "🌧️ Đã chuyển \(changed) hoạt động ngoài trời sang địa điểm trong nhà an toàn khi trời mưa."
                : "🌧️ Toàn bộ lịch trình hiện tại đã là các điểm trong nhà phù hợp ngày mưa!"

        case .regeneratePeriod(let period):
            let otherItems = working.items.filter { $0.period != period }
            var excluded = Set(otherItems.map { $0.place.id })
            // Cũng tránh lặp lại ngay chính điểm cũ của buổi đó nếu còn lựa chọn mới
            let oldPeriodIDs = Set(working.items.filter { $0.period == period }.map { $0.place.id })
            let rolesForPeriod: [ActivityRole] = switch period {
            case .morning: [.mealMorning, .coffee]
            case .noon: [.mealNoon, .relax]
            case .afternoon: [.cultureExplore, working.rainyMode ? .entertainment : .scenicPhoto]
            case .evening: [.mealEvening, working.rainyMode ? .coffee : .nightWalk]
            }

            var anchor = otherItems.last(where: { $0.period.defaultStartHour < period.defaultStartHour })?.place.coordinate
                ?? working.centerCoordinate
            var newPeriodItems: [ItineraryItem] = []

            for role in rolesForPeriod {
                let preferredExcl = excluded.union(oldPeriodIDs)
                let chosen = pickAlternative(in: candidatePool, role: role, excludingIDs: preferredExcl, anchor: anchor, preferCloserThanMeters: nil, maxCostPerPerson: nil, rainyOnly: working.rainyMode)
                    ?? pickAlternative(in: candidatePool, role: role, excludingIDs: excluded, anchor: anchor, preferCloserThanMeters: nil, maxCostPerPerson: nil, rainyOnly: working.rainyMode)
                if let chosen {
                    excluded.insert(chosen.id)
                    anchor = chosen.coordinate
                    let cost = calibratePerPersonCost(suggested: chosen.baseCostPerPersonVND, role: role, budget: working.budget) * headcount
                    newPeriodItems.append(
                        ItineraryItem(
                            id: UUID().uuidString,
                            period: period,
                            role: role,
                            place: chosen,
                            startTime: working.scheduledDate,
                            endTime: working.scheduledDate,
                            durationMinutes: role.defaultDurationMinutes,
                            distanceFromPreviousKm: 0,
                            travelMinutesFromPrevious: 0,
                            estimatedCostTotalVND: cost,
                            reason: defaultReason(for: chosen, role: role, companion: working.companion)
                        )
                    )
                }
            }
            if !newPeriodItems.isEmpty {
                working.items = otherItems + newPeriodItems
                message = "Đã làm mới riêng \(period.shortTitle.lowercased()), giữ nguyên 3 buổi còn lại."
            } else {
                return (working, "Chưa tìm thêm được địa điểm mới cho \(period.shortTitle.lowercased()).")
            }

        case .customPrompt(let userRequest):
            if GeminiKey.hasKey,
               let patched = try? await patchViaGemini(plan: working, userRequest: userRequest, pool: candidatePool) {
                working = patched.plan
                message = patched.note
            } else {
                // Phân tích ngữ nghĩa tiếng Việt cục bộ khi không có Gemini
                let low = userRequest.lowercased()
                if low.contains("mưa") {
                    return await modifyPlan(working, action: .adaptForRain, candidatePool: candidatePool, preferences: preferences)
                } else if low.contains("rẻ") || low.contains("giảm") || low.contains("tiết kiệm") {
                    return await modifyPlan(working, action: .reduceCost, candidatePool: candidatePool, preferences: preferences)
                } else if low.contains("sáng") {
                    return await modifyPlan(working, action: .regeneratePeriod(.morning), candidatePool: candidatePool, preferences: preferences)
                } else if low.contains("trưa") {
                    return await modifyPlan(working, action: .regeneratePeriod(.noon), candidatePool: candidatePool, preferences: preferences)
                } else if low.contains("chiều") {
                    return await modifyPlan(working, action: .regeneratePeriod(.afternoon), candidatePool: candidatePool, preferences: preferences)
                } else if low.contains("tối") {
                    return await modifyPlan(working, action: .regeneratePeriod(.evening), candidatePool: candidatePool, preferences: preferences)
                } else {
                    return await modifyPlan(working, action: .addFunActivity(period: .afternoon), candidatePool: candidatePool, preferences: preferences)
                }
            }
        }

        working.items = await RoutingService.recalculateTimelineAndLegs(
            items: working.items,
            origin: working.centerCoordinate,
            scheduledDate: working.scheduledDate,
            transport: working.transport
        )
        return (working, message)
    }

    private static func patchViaGemini(
        plan: ItineraryPlan,
        userRequest: String,
        pool: [VerifiedPlace]
    ) async throws -> (plan: ItineraryPlan, note: String) {
        let limitedPool = Array(pool.prefix(32))
        let currentDesc = plan.items.enumerated().map { idx, item in
            "[\(idx)] \(item.period.rawValue) | \(item.role.rawValue) | \(item.place.name) (\(item.place.address)) | \(item.estimatedCostTotalVND)đ"
        }.joined(separator: "\n")

        let poolDesc = limitedPool.enumerated().map { idx, p in
            "[\(idx)] \(p.name) | \(p.address) | loại:\(p.roles.map(\.rawValue).joined(separator: ",")) | \(p.isIndoorFriendly ? "trong_nha" : "ngoai_troi")"
        }.joined(separator: "\n")

        let prompt = """
        Người dùng muốn điều chỉnh một phần lịch trình hiện tại trên ứng dụng Hẹn Đi.
        YÊU CẦU CỦA NGƯỜI DÙNG: "\(userRequest)"

        LỊCH TRÌNH HIỆN TẠI (chỉ sửa đúng mục liên quan, KHÔNG tạo lại các mục không cần đổi):
        \(currentDesc)

        DANH SÁCH ĐỊA ĐIỂM XÁC MINH ĐỂ CHỌN (`candidateIndex` 0..\(limitedPool.count - 1)):
        \(poolDesc)

        Trả về JSON:
        {
          "summaryNote": "Thông báo ngắn gọn những gì vừa điều chỉnh",
          "replacements": [
            {
              "itemIndex": 0,
              "role": "coffee",
              "candidateIndex": 3,
              "durationMinutes": 60,
              "estimatedCostPerPersonVND": 50000,
              "reason": "Lý do phù hợp yêu cầu"
            }
          ],
          "additions": []
        }
        """

        let raw = try await Gemini.shared.generate(prompt, json: true)
        let patch = try JSONDecoder().decode(AIPatchResponse.self, from: Data(raw.utf8))
        var updated = plan
        let headcount = max(1, updated.peopleCount)
        var changedAny = false

        for rep in patch.replacements ?? [] {
            guard let itemIdx = rep.itemIndex,
                  updated.items.indices.contains(itemIdx),
                  limitedPool.indices.contains(rep.candidateIndex) else { continue }
            let newPlace = limitedPool[rep.candidateIndex]
            let role = rep.role.flatMap(ActivityRole.init(rawValue:)) ?? updated.items[itemIdx].role
            updated.items[itemIdx].place = newPlace
            updated.items[itemIdx].role = role
            if let dur = rep.durationMinutes { updated.items[itemIdx].durationMinutes = max(35, min(150, dur)) }
            let perPerson = calibratePerPersonCost(suggested: rep.estimatedCostPerPersonVND ?? newPlace.baseCostPerPersonVND, role: role, budget: updated.budget)
            updated.items[itemIdx].estimatedCostTotalVND = perPerson * headcount
            if let r = rep.reason, !r.isEmpty { updated.items[itemIdx].reason = r }
            changedAny = true
        }

        for add in patch.additions ?? [] {
            guard limitedPool.indices.contains(add.candidateIndex) else { continue }
            let newPlace = limitedPool[add.candidateIndex]
            let period = add.period.flatMap(DayPeriod.init(rawValue:)) ?? .afternoon
            let role = add.role.flatMap(ActivityRole.init(rawValue:)) ?? .entertainment
            let perPerson = calibratePerPersonCost(suggested: add.estimatedCostPerPersonVND ?? newPlace.baseCostPerPersonVND, role: role, budget: updated.budget)
            updated.items.append(
                ItineraryItem(
                    id: UUID().uuidString,
                    period: period,
                    role: role,
                    place: newPlace,
                    startTime: updated.scheduledDate,
                    endTime: updated.scheduledDate,
                    durationMinutes: max(35, min(150, add.durationMinutes ?? 60)),
                    distanceFromPreviousKm: 0,
                    travelMinutesFromPrevious: 0,
                    estimatedCostTotalVND: perPerson * headcount,
                    reason: add.reason ?? defaultReason(for: newPlace, role: role, companion: updated.companion)
                )
            )
            changedAny = true
        }

        guard changedAny else { throw GeminiError.empty }
        return (updated, patch.summaryNote ?? "AI đã cập nhật lịch trình theo yêu cầu của bạn.")
    }

    // MARK: - Helpers

    private static func bestCandidateIndex(
        in pool: [VerifiedPlace],
        for role: ActivityRole,
        excluding: Set<Int>,
        anchor: CLLocationCoordinate2D,
        rainyMode: Bool
    ) -> Int? {
        let anchorLoc = CLLocation(latitude: anchor.latitude, longitude: anchor.longitude)
        let candidates = pool.indices.filter { !excluding.contains($0) }
        return candidates.min { a, b in
            scoreCandidate(pool[a], role: role, anchor: anchorLoc, rainyMode: rainyMode) <
                scoreCandidate(pool[b], role: role, anchor: anchorLoc, rainyMode: rainyMode)
        }
    }

    private static func scoreCandidate(
        _ p: VerifiedPlace,
        role: ActivityRole,
        anchor: CLLocation,
        rainyMode: Bool
    ) -> Double {
        var penalty = p.clLocation.distance(from: anchor) / 1000.0
        if !p.roles.contains(role) {
            penalty += role.isMeal ? 18.0 : 14.0
        }
        if rainyMode && !p.isIndoorFriendly {
            penalty += 12.0
        }
        if p.localSummary != nil {
            penalty -= 0.45
        }
        if !isOpen(p, at: typicalHour(for: role)) {
            penalty += 60.0
        }
        return penalty
    }

    /// Giờ điển hình (theo giờ thập phân) của từng loại chặng.
    static func typicalHour(for role: ActivityRole) -> Double {
        switch role {
        case .mealMorning: 7.5
        case .coffee: 9.5
        case .mealNoon: 12.0
        case .relax: 13.5
        case .cultureExplore: 15.0
        case .entertainment: 16.0
        case .scenicPhoto: 16.5
        case .mealEvening: 18.5
        case .nightWalk: 20.0
        }
    }

    /// Đọc giờ mở cửa dạng "HH:mm–HH:mm" (hoặc "-"), không đọc được thì coi là mở.
    static func isOpen(_ p: VerifiedPlace, at hour: Double) -> Bool {
        guard let raw = p.openingHours?.replacingOccurrences(of: "–", with: "-"), !raw.isEmpty else { return true }
        if raw.contains("24/7") { return true }
        let ranges = raw.components(separatedBy: CharacterSet(charactersIn: ",;"))
        var parsedAny = false
        for range in ranges {
            let parts = range.components(separatedBy: "-")
            guard parts.count == 2,
                  let start = parseHour(parts[0]), let end = parseHour(parts[1]) else { continue }
            parsedAny = true
            if end > start {
                if hour >= start && hour < end { return true }
            } else if hour >= start || hour < end {
                return true
            }
        }
        return !parsedAny
    }

    private static func parseHour(_ s: String) -> Double? {
        let digits = s.trimmingCharacters(in: .whitespaces).split(separator: " ").last.map(String.init) ?? ""
        let hm = digits.split(separator: ":")
        guard hm.count == 2, let h = Double(hm[0]), let m = Double(hm[1]) else { return nil }
        return h + m / 60.0
    }

    private static func pickAlternative(
        in pool: [VerifiedPlace],
        role: ActivityRole,
        excludingIDs: Set<String>,
        anchor: CLLocationCoordinate2D,
        preferCloserThanMeters: Double?,
        maxCostPerPerson: Int?,
        rainyOnly: Bool
    ) -> VerifiedPlace? {
        let anchorLoc = CLLocation(latitude: anchor.latitude, longitude: anchor.longitude)
        let matching = pool.filter { p in
            guard !excludingIDs.contains(p.id) else { return false }
            if rainyOnly && !p.isIndoorFriendly { return false }
            if let closerLimit = preferCloserThanMeters, p.clLocation.distance(from: anchorLoc) >= closerLimit - 80 {
                return false
            }
            if let maxCost = maxCostPerPerson, let base = p.baseCostPerPersonVND, base > maxCost {
                return false
            }
            return p.roles.contains(role) || (!role.isMeal && !p.roles.filter { !$0.isMeal }.isEmpty)
        }
        return matching.min { a, b in
            scoreCandidate(a, role: role, anchor: anchorLoc, rainyMode: rainyOnly) <
                scoreCandidate(b, role: role, anchor: anchorLoc, rainyMode: rainyOnly)
        }
    }

    private static func defaultRole(for period: DayPeriod, existingInPeriod: Int) -> ActivityRole {
        switch (period, existingInPeriod) {
        case (.morning, 0): .mealMorning
        case (.morning, _): .coffee
        case (.noon, 0): .mealNoon
        case (.noon, _): .relax
        case (.afternoon, 0): .cultureExplore
        case (.afternoon, _): .scenicPhoto
        case (.evening, 0): .mealEvening
        case (.evening, _): .nightWalk
        }
    }

    static func calibratePerPersonCost(suggested: Int?, role: ActivityRole, budget: BudgetTier) -> Int {
        let shareTarget = Int((Double(budget.targetPerPersonVND) * role.budgetShare / 5_000.0).rounded()) * 5_000
        guard let suggested, suggested > 0 else {
            return max(role == .scenicPhoto ? 0 : 15_000, shareTarget)
        }
        let upper = Int(Double(budget.maxPerPersonVND) * max(0.35, role.budgetShare * 1.6))
        let clamped = min(max(15_000, suggested), max(25_000, upper))
        return (clamped / 5_000) * 5_000
    }

    static func defaultReason(for place: VerifiedPlace, role: ActivityRole, companion: CompanionType) -> String {
        var parts: [String] = []
        if let summary = place.localSummary, !summary.isEmpty { parts.append(summary) }
        if let mustTry = place.mustTry, !mustTry.isEmpty {
            parts.append("Nếu ghé, bạn nên thử: \(mustTry) — đây là thứ khách quen hay nhắc đến nhất.")
        }
        parts.append("Chặng \(role.title.lowercased()) này nằm thuận đường nên không phải đi vòng, rất hợp để đi cùng \(companion.title.lowercased()) và trò chuyện thong thả.")
        if let hours = place.openingHours, !hours.isEmpty {
            parts.append("Giờ mở cửa tham khảo: \(hours).")
        }
        if !place.isCostVerified {
            parts.append("Mức giá chỉ là ước tính, bạn nên hỏi lại khi đến quán.")
        }
        return parts.joined(separator: " ")
    }

    private static func emptyFallbackPlan(
        center: CLLocationCoordinate2D,
        areaTitle: String,
        preferences: UserPreferences
    ) -> ItineraryPlan {
        ItineraryPlan(
            id: UUID().uuidString,
            title: "Lịch trình \(areaTitle)",
            sloganNote: "Chưa tìm thấy địa điểm trong bán kính đã chọn. Hãy tăng bán kính lên 10–20 km.",
            createdAt: Date(),
            scheduledDate: preferences.departureDate,
            areaTitle: areaTitle,
            centerLatitude: center.latitude,
            centerLongitude: center.longitude,
            radiusKm: preferences.radius.rawValue,
            budget: preferences.budget,
            companion: preferences.companion,
            peopleCount: max(1, preferences.peopleCount),
            interests: Array(preferences.interests),
            transport: preferences.transport,
            rainyMode: preferences.rainyDayMode,
            aiModelUsed: nil,
            usedOfflineFallback: true,
            items: [],
            isFavorite: false
        )
    }
}
