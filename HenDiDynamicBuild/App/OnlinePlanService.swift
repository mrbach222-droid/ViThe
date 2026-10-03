import CoreLocation
import Foundation
import MapKit

final class OnlinePlanService {
    static let shared = OnlinePlanService()

    private struct Candidate {
        let id: String
        let name: String
        let address: String
        let area: String
        let role: String
        let coordinate: CLLocationCoordinate2D
        let phone: String?
        let url: String?
        let metadataScore: Double
        let lastUpdated: Date?
        let hasLiveSignals: Bool
        let source: String
        let localGuide: Bool
        let localNote: String?
        let mustTry: String?
    }

    private struct LocalGem {
        let name: String
        let address: String
        let area: String
        let roles: [String]
        let note: String
        let mustTry: String
        let score: Double
    }

    private struct Leg {
        let minutes: Int
        let distanceKm: Double
    }

    private struct OverpassResponse: Decodable {
        let elements: [OverpassElement]
    }

    private struct OverpassElement: Decodable {
        let type: String
        let id: Int64
        let lat: Double?
        let lon: Double?
        let center: OverpassCenter?
        let tags: [String: String]?
        let timestamp: String?
    }

    private struct OverpassCenter: Decodable {
        let lat: Double
        let lon: Double
    }

    private let session: URLSession
    private let cacheQueue = DispatchQueue(label: "vn.ngocbach.hendi.online-plan-cache")
    private var searchCache: [String: (date: Date, values: [Candidate])] = [:]
    private var areaCache: [String: (date: Date, coordinate: CLLocationCoordinate2D)] = [:]
    private let searchCacheTTL: TimeInterval = 12 * 60
    private let areaCacheTTL: TimeInterval = 24 * 60 * 60

    private init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 14
        config.httpAdditionalHeaders = [
            "User-Agent": "HenDi/1.0.40 (personal iOS app; OpenStreetMap online planner)",
            "Accept": "application/json"
        ]
        session = URLSession(configuration: config)
    }

    func generate(origin: CLLocation, options: [String: Any]) async throws -> [String: Any] {
        let roles = (options["roles"] as? [String])?.filter { !$0.isEmpty } ?? ["coffee", "walk", "food"]
        let maxTravelMinutes = max(10, min(60, options["maxTravelMinutes"] as? Int ?? 20))
        let returnToStart = options["returnToStart"] as? Bool ?? true
        let mood = options["mood"] as? String ?? "balanced"
        let relation = options["relation"] as? String ?? ""
        let avoidPlaceIDs = Set((options["avoidPlaceIds"] as? [String] ?? []).filter { !$0.isEmpty })
        let variationSeed = (options["variationSeed"] as? NSNumber)?.intValue
            ?? Int(Date().timeIntervalSince1970 * 1000) & 0x7fffffff
        let targetAreas = (options["targetAreas"] as? [String] ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0 != "nearby" }

        let searchRegion = await resolveSearchRegion(
            origin: origin.coordinate,
            targetAreas: targetAreas,
            maxTravelMinutes: maxTravelMinutes
        )
        let searchCenter = searchRegion.center
        let radiusKm = searchRegion.radiusKm
        let radiusMeters = Int(radiusKm * 1000)

        let uniqueRoles = Array(Set(roles))
        var pools: [String: [Candidate]] = [:]

        await withTaskGroup(of: (String, [Candidate]).self) { group in
            for role in uniqueRoles {
                group.addTask {
                    let local = await self.localGuideCandidates(
                        role: role,
                        origin: searchCenter,
                        radiusMeters: radiusMeters
                    )

                    if mood == "local", local.count >= 2 {
                        return (role, local)
                    }

                    do {
                        let online = try await self.searchOSM(
                            role: role,
                            mood: mood,
                            relation: relation,
                            origin: searchCenter,
                            radiusMeters: radiusMeters
                        )
                        let merged = self.mergeCandidates(local + online)
                        return (role, merged)
                    } catch {
                        return (role, local)
                    }
                }
            }

            for await (role, values) in group {
                pools[role] = values
            }
        }

        let chosen = chooseRouteCandidates(
            roles: roles,
            pools: pools,
            origin: searchCenter,
            returnReference: origin.coordinate,
            returnToStart: returnToStart,
            radiusKm: radiusKm,
            avoidPlaceIDs: avoidPlaceIDs,
            variationSeed: variationSeed
        )

        guard chosen.count >= 2 else {
            throw NSError(
                domain: "HenDiOnlinePlan",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "OpenStreetMap chưa tìm đủ địa điểm phù hợp quanh bạn. Hãy thử tăng giới hạn di chuyển hoặc đổi phong cách."
                ]
            )
        }

        var legMinutes: [Int] = []
        var legDistances: [Double] = []

        let firstLeg = await route(from: origin.coordinate, to: chosen[0].coordinate)
        let originMinutes = firstLeg?.minutes
            ?? estimateMinutes(distanceKm(origin.coordinate, chosen[0].coordinate))
        let originDistance = firstLeg?.distanceKm
            ?? distanceKm(origin.coordinate, chosen[0].coordinate)

        if targetAreas.isEmpty && originMinutes > maxTravelMinutes + 8 {
            throw NSError(
                domain: "HenDiOnlinePlan",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Điểm đầu phù hợp đang quá xa. Hãy tăng giới hạn di chuyển hoặc thử tạo Plan khác."
                ]
            )
        }

        if chosen.count > 1 {
            for i in 0..<(chosen.count - 1) {
                let leg = await route(from: chosen[i].coordinate, to: chosen[i + 1].coordinate)
                let km = leg?.distanceKm ?? distanceKm(chosen[i].coordinate, chosen[i + 1].coordinate)
                let minutes = leg?.minutes ?? estimateMinutes(km)

                // Nếu riêng một chặng vượt quá giới hạn quá nhiều thì không trả Plan vòng vèo.
                if minutes > maxTravelMinutes + 10 {
                    throw NSError(
                        domain: "HenDiOnlinePlan",
                        code: 3,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "Cung đường vừa tạo có một chặng quá xa. Hãy thử tạo lại để Hẹn Đi chọn tuyến khác."
                        ]
                    )
                }

                legMinutes.append(minutes)
                legDistances.append(km)
            }
        }

        var returnMinutes = 0
        var returnDistance = 0.0
        if returnToStart, let last = chosen.last {
            let leg = await route(from: last.coordinate, to: origin.coordinate)
            returnDistance = leg?.distanceKm ?? distanceKm(last.coordinate, origin.coordinate)
            returnMinutes = leg?.minutes ?? estimateMinutes(returnDistance)
        }

        let placeObjects: [[String: Any]] = chosen.map { candidate in
            [
                "id": candidate.id,
                "name": candidate.name,
                "address": candidate.address,
                "area": candidate.area,
                "role": candidate.role,
                "lat": candidate.coordinate.latitude,
                "lon": candidate.coordinate.longitude,
                "phone": candidate.phone ?? "",
                "url": candidate.url ?? "",
                "source": candidate.source,
                "localGuide": candidate.localGuide,
                "localNote": candidate.localNote ?? "",
                "mustTry": candidate.mustTry ?? ""
            ]
        }

        let totalDriving = originMinutes + legMinutes.reduce(0, +) + returnMinutes
        let totalDistance = originDistance + legDistances.reduce(0, +) + returnDistance

        return [
            "places": placeObjects,
            "origin": [
                "lat": origin.coordinate.latitude,
                "lon": origin.coordinate.longitude
            ],
            "originTravelMinutes": originMinutes,
            "originDistanceKm": round1(originDistance),
            "legTravelMinutes": legMinutes,
            "legDistanceKm": legDistances.map(round1),
            "returnTravelMinutes": returnMinutes,
            "returnDistanceKm": round1(returnDistance),
            "returnToStart": returnToStart,
            "totalDrivingMinutes": totalDriving,
            "totalDistanceKm": round1(totalDistance),
            "source": "OpenStreetMap",
            "routingSource": "MapKit",
            "targetAreas": targetAreas,
            "targetAreaDescription": searchRegion.label,
            "searchCenter": [
                "lat": searchCenter.latitude,
                "lon": searchCenter.longitude
            ]
        ]
    }

    private func resolveSearchRegion(
        origin: CLLocationCoordinate2D,
        targetAreas: [String],
        maxTravelMinutes: Int
    ) async -> (center: CLLocationCoordinate2D, radiusKm: Double, label: String) {
        guard !targetAreas.isEmpty else {
            return (
                origin,
                max(2.2, min(12.0, Double(maxTravelMinutes) * 0.22)),
                "Gần tôi"
            )
        }

        var coordinates: [(String, CLLocationCoordinate2D)] = []
        for area in targetAreas.prefix(2) {
            if let coordinate = await geocodeArea(area) {
                coordinates.append((area, coordinate))
            }
        }

        guard !coordinates.isEmpty else {
            return (
                origin,
                max(2.2, min(12.0, Double(maxTravelMinutes) * 0.22)),
                "Gần tôi"
            )
        }

        if coordinates.count == 1 {
            return (
                coordinates[0].1,
                max(2.8, min(5.2, Double(maxTravelMinutes) * 0.19)),
                coordinates[0].0
            )
        }

        let center = CLLocationCoordinate2D(
            latitude: coordinates.map { $0.1.latitude }.reduce(0, +) / Double(coordinates.count),
            longitude: coordinates.map { $0.1.longitude }.reduce(0, +) / Double(coordinates.count)
        )
        let spread = coordinates
            .map { distanceKm(center, $0.1) }
            .max() ?? 0

        return (
            center,
            max(3.2, min(7.5, spread + 2.8)),
            coordinates.map { $0.0 }.joined(separator: " + ")
        )
    }

    private func geocodeArea(_ area: String) async -> CLLocationCoordinate2D? {
        let key = folded(area)
        if let cached = cacheQueue.sync(execute: { () -> CLLocationCoordinate2D? in
            guard let item = areaCache[key],
                  Date().timeIntervalSince(item.date) <= areaCacheTTL else { return nil }
            return item.coordinate
        }) {
            return cached
        }

        let geocoder = CLGeocoder()
        let query = "\(area), Hà Nội, Việt Nam"
        do {
            let placemarks = try await geocoder.geocodeAddressString(query)
            guard let coordinate = placemarks.first?.location?.coordinate else { return nil }
            cacheQueue.sync {
                areaCache[key] = (Date(), coordinate)
            }
            return coordinate
        } catch {
            return nil
        }
    }

    // MARK: - OpenStreetMap / Overpass

    private func searchOSM(
        role: String,
        mood: String,
        relation: String,
        origin: CLLocationCoordinate2D,
        radiusMeters: Int
    ) async throws -> [Candidate] {
        let cacheKey = [
            role, mood, relation,
            String(format: "%.3f", origin.latitude),
            String(format: "%.3f", origin.longitude),
            String(radiusMeters)
        ].joined(separator: "|")

        if let cached = cacheQueue.sync(execute: { () -> [Candidate]? in
            guard let item = searchCache[cacheKey],
                  Date().timeIntervalSince(item.date) <= searchCacheTTL else { return nil }
            return item.values
        }) {
            return cached
        }

        let filters = overpassFilters(role: role, mood: mood, relation: relation)
        guard !filters.isEmpty else { return [] }

        let lat = origin.latitude
        let lon = origin.longitude

        let clauses = filters.map { filter in
            """
            node(around:\(radiusMeters),\(lat),\(lon))\(filter);
            way(around:\(radiusMeters),\(lat),\(lon))\(filter);
            relation(around:\(radiusMeters),\(lat),\(lon))\(filter);
            """
        }.joined(separator: "\n")

        let query = """
        [out:json][timeout:9];
        (
        \(clauses)
        );
        out center tags meta;
        """

        var lastError: Error?
        for endpoint in [
            "https://overpass-api.de/api/interpreter",
            "https://overpass.kumi.systems/api/interpreter"
        ] {
            do {
                let response = try await performOverpass(endpoint: endpoint, query: query)
                let candidates = parseCandidates(
                    response.elements,
                    role: role,
                    relation: relation,
                    origin: origin,
                    radiusMeters: radiusMeters
                )
                let verified = await verifyCandidates(candidates, role: role)
                if !verified.isEmpty {
                    let result = Array(verified.prefix(12))
                    cacheQueue.sync {
                        searchCache[cacheKey] = (Date(), result)
                    }
                    return result
                }
            } catch {
                lastError = error
            }
        }

        if let lastError { throw lastError }
        return []
    }

    private func performOverpass(endpoint: String, query: String) async throws -> OverpassResponse {
        guard let url = URL(string: endpoint) else {
            throw NSError(domain: "HenDiOSM", code: 10)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(
            "application/x-www-form-urlencoded; charset=utf-8",
            forHTTPHeaderField: "Content-Type"
        )
        let encoded = "data=" + query.addingPercentEncoding(
            withAllowedCharacters: .urlQueryAllowed
        )!
        request.httpBody = encoded.data(using: .utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw NSError(
                domain: "HenDiOSM",
                code: 11,
                userInfo: [NSLocalizedDescriptionKey: "Máy chủ OpenStreetMap đang bận. Hãy thử lại sau."]
            )
        }

        return try JSONDecoder().decode(OverpassResponse.self, from: data)
    }

    private func overpassFilters(
        role: String,
        mood: String,
        relation: String
    ) -> [String] {
        switch role {
        case "coffee":
            return [
                "[\"amenity\"=\"cafe\"]",
                "[\"shop\"=\"coffee\"]",
                "[\"shop\"=\"tea\"]"
            ]

        case "food":
            return [
                "[\"amenity\"=\"restaurant\"]",
                "[\"amenity\"=\"fast_food\"]",
                "[\"amenity\"=\"food_court\"]"
            ]

        case "snack":
            return [
                "[\"shop\"=\"bakery\"]",
                "[\"amenity\"=\"ice_cream\"]",
                "[\"cuisine\"=\"dessert\"]"
            ]

        case "walk":
            return [
                "[\"leisure\"=\"park\"]",
                "[\"amenity\"=\"library\"]",
                "[\"shop\"=\"books\"]",
                "[\"tourism\"=\"museum\"]",
                "[\"tourism\"=\"attraction\"]"
            ]

        case "activity":
            return [
                "[\"amenity\"=\"cinema\"]",
                "[\"tourism\"=\"museum\"]",
                "[\"leisure\"=\"bowling_alley\"]",
                "[\"leisure\"=\"amusement_arcade\"]",
                "[\"leisure\"=\"escape_game\"]"
            ]

        case "night":
            if relation == "solo" {
                return [
                    "[\"amenity\"=\"cafe\"]",
                    "[\"amenity\"=\"restaurant\"][\"opening_hours\"]"
                ]
            }
            return [
                "[\"amenity\"=\"bar\"]",
                "[\"amenity\"=\"pub\"]",
                "[\"amenity\"=\"restaurant\"][\"outdoor_seating\"=\"yes\"]"
            ]

        case "indoor":
            return [
                "[\"amenity\"=\"cinema\"]",
                "[\"tourism\"=\"museum\"]",
                "[\"amenity\"=\"library\"]",
                "[\"amenity\"=\"cafe\"]"
            ]

        default:
            return [
                "[\"amenity\"=\"cafe\"]",
                "[\"amenity\"=\"restaurant\"]",
                "[\"leisure\"=\"park\"]"
            ]
        }
    }

    private func parseCandidates(
        _ elements: [OverpassElement],
        role: String,
        relation: String,
        origin: CLLocationCoordinate2D,
        radiusMeters: Int
    ) -> [Candidate] {
        var output: [Candidate] = []

        for element in elements {
            let tags = element.tags ?? [:]
            guard let rawName = tags["name"] ?? tags["brand"],
                  !rawName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                continue
            }

            guard let coordinate = coordinate(for: element) else { continue }
            let meters = distanceKm(origin, coordinate) * 1000
            guard meters <= Double(radiusMeters) * 1.15 else { continue }

            if shouldBlock(tags: tags, name: rawName, role: role, relation: relation) {
                continue
            }

            let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            let area = tags["addr:district"]
                ?? tags["addr:suburb"]
                ?? tags["addr:quarter"]
                ?? tags["addr:city"]
                ?? "Gần bạn"
            let address = osmAddress(tags)
            let website = tags["website"] ?? tags["contact:website"]
            let phone = tags["phone"] ?? tags["contact:phone"]
            let openingHours = tags["opening_hours"]
            let updated = element.timestamp.flatMap { ISO8601DateFormatter().date(from: $0) }
            let hasLiveSignals = openingHours != nil || website != nil || phone != nil || tags["brand"] != nil

            var quality = 0.0
            if tags["opening_hours"] != nil { quality += 2.0 }
            if website != nil { quality += 1.0 }
            if phone != nil { quality += 0.6 }
            if tags["cuisine"] != nil { quality += 0.8 }
            if tags["wikidata"] != nil || tags["wikipedia"] != nil { quality += 1.5 }
            if tags["brand"] != nil { quality += 0.5 }

            output.append(
                Candidate(
                    id: "osm-\(element.type)-\(element.id)",
                    name: name,
                    address: address,
                    area: area,
                    role: role,
                    coordinate: coordinate,
                    phone: phone,
                    url: website,
                    metadataScore: quality,
                    lastUpdated: updated,
                    hasLiveSignals: hasLiveSignals,
                    source: "OpenStreetMap",
                    localGuide: false,
                    localNote: nil,
                    mustTry: nil
                )
            )
        }

        var unique: [Candidate] = []
        let sorted = output.sorted { a, b in
            let aDistance = distanceKm(origin, a.coordinate)
            let bDistance = distanceKm(origin, b.coordinate)
            let aScore = aDistance - a.metadataScore * 0.08
            let bScore = bDistance - b.metadataScore * 0.08
            return aScore < bScore
        }

        for candidate in sorted {
            if !unique.contains(where: { nearSamePlace($0, candidate) }) {
                unique.append(candidate)
            }
            if unique.count >= 14 { break }
        }

        return unique
    }

    private var haDongLocalGems: [LocalGem] {
        [
            LocalGem(
                name: "Bánh Mì U Xuân",
                address: "Bà Triệu, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["food", "snack", "night"],
                note: "Một địa chỉ bánh mì local lâu năm, hợp ghé buổi chiều tối khi muốn ăn nhanh đúng chất khu Hà Đông.",
                mustTry: "Bánh mì nóng tại quán",
                score: 12
            ),
            LocalGem(
                name: "Sữa Chua Đùi Gà",
                address: "106 Bế Văn Đàn, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["snack"],
                note: "Điểm ăn vặt quen thuộc ở trục Bế Văn Đàn, hợp làm chặng nhẹ giữa buổi.",
                mustTry: "Sữa chua + quẩy đùi gà",
                score: 12
            ),
            LocalGem(
                name: "Xôi Trung Béo",
                address: "168 Quang Trung, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["food", "snack", "night"],
                note: "Quán xôi tối quen thuộc của Hà Đông, hợp chặng ăn no hoặc kết buổi khuya.",
                mustTry: "Xôi sườn cay / xôi thập cẩm",
                score: 12
            ),
            LocalGem(
                name: "Tú Anh - Bánh Xèo & Nem Lụi",
                address: "91 Bế Văn Đàn, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["food", "snack"],
                note: "Quán nhỏ được người quanh khu Bế Văn Đàn biết tới, hợp ăn vặt hoặc ăn tối nhẹ.",
                mustTry: "Bánh xèo + nem lụi",
                score: 10
            ),
            LocalGem(
                name: "Chân Gà Rút Xương July",
                address: "95 Bế Văn Đàn, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["snack", "night"],
                note: "Địa chỉ ăn vặt buổi tối, hợp đi nhóm hoặc ngồi lai rai.",
                mustTry: "Chân gà rút xương trộn / ngâm sả ớt",
                score: 9
            ),
            LocalGem(
                name: "Nem Nướng Mỗ Lao",
                address: "54 Ngõ 140 Trần Phú, Hà Đông, Hà Nội",
                area: "Mỗ Lao",
                roles: ["food", "snack"],
                note: "Một điểm ăn vặt quen thuộc khu Mỗ Lao, dễ ghép với cafe hoặc đi dạo quanh Văn Quán.",
                mustTry: "Nem nướng",
                score: 10
            ),
            LocalGem(
                name: "Bánh Giò Nóng",
                address: "1 Ao Sen, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["snack", "food"],
                note: "Chặng ăn nhẹ kiểu phố sinh viên Ao Sen, hợp buổi chiều tối.",
                mustTry: "Bánh giò nóng",
                score: 8.5
            ),
            LocalGem(
                name: "Xôi Xéo Gà Nấm - Chi Đoàn",
                address: "161 Tô Hiệu, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["food"],
                note: "Điểm xôi trên trục Tô Hiệu, phù hợp bữa sáng hoặc bữa nhanh.",
                mustTry: "Xôi xéo gà nấm",
                score: 9.5
            ),
            LocalGem(
                name: "Xôi Chan - Bánh Mỳ Ngon",
                address: "NO09 LK04, ngõ giữa 133 và 135 Tô Hiệu, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["food"],
                note: "Quán xôi/bánh mì được nhắc nhiều tại Hà Đông, hợp bữa sáng hoặc ăn nhanh.",
                mustTry: "Xôi thịt kho / bánh mì",
                score: 9
            ),
            LocalGem(
                name: "Cột Điện Quán",
                address: "128 Quang Trung, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["food", "snack"],
                note: "Điểm ăn nhanh trên Quang Trung, hợp làm chặng lót dạ trong tuyến local.",
                mustTry: "Bánh mì chảo",
                score: 8.5
            ),
            LocalGem(
                name: "Chè Hà",
                address: "15 Mộ Lao, Hà Đông, Hà Nội",
                area: "Mộ Lao",
                roles: ["snack"],
                note: "Điểm tráng miệng gần Mộ Lao, hợp làm chặng cuối nhẹ nhàng.",
                mustTry: "Chè / đồ tráng miệng",
                score: 8
            ),
            LocalGem(
                name: "Bún Chả Sơn Xuyến",
                address: "195 Quang Trung, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["food"],
                note: "Một lựa chọn món Hà Nội trên trục Quang Trung, hợp bữa trưa hoặc tối.",
                mustTry: "Bún chả",
                score: 8.5
            ),
            LocalGem(
                name: "Phở Hùng Gù",
                address: "Ngõ 195 Quang Trung, Hà Đông, Hà Nội",
                area: "Hà Đông",
                roles: ["food"],
                note: "Quán phở trong cụm Quang Trung, phù hợp chặng ăn sáng hoặc ăn no.",
                mustTry: "Phở bò",
                score: 8
            )
        ]
    }

    private func localGuideCandidates(
        role: String,
        origin: CLLocationCoordinate2D,
        radiusMeters: Int
    ) async -> [Candidate] {
        let gems = haDongLocalGems.filter { $0.roles.contains(role) }
        if gems.isEmpty { return [] }

        return await withTaskGroup(of: Candidate?.self) { group in
            for gem in gems {
                group.addTask {
                    guard let coordinate = await self.geocodeLocalGem(gem) else { return nil }
                    let meters = self.distanceKm(origin, coordinate) * 1000
                    guard meters <= Double(radiusMeters) * 1.35 else { return nil }

                    return Candidate(
                        id: "local-" + self.slug(gem.name),
                        name: gem.name,
                        address: gem.address,
                        area: gem.area,
                        role: role,
                        coordinate: coordinate,
                        phone: nil,
                        url: nil,
                        metadataScore: gem.score,
                        lastUpdated: Date(),
                        hasLiveSignals: true,
                        source: "Hẹn Đi Local Guide",
                        localGuide: true,
                        localNote: gem.note,
                        mustTry: gem.mustTry
                    )
                }
            }

            var values: [Candidate] = []
            for await value in group {
                if let value { values.append(value) }
            }
            return values.sorted { $0.metadataScore > $1.metadataScore }
        }
    }

    private func geocodeLocalGem(_ gem: LocalGem) async -> CLLocationCoordinate2D? {
        let cacheKey = "gem|" + folded(gem.name + "|" + gem.address)
        if let cached = cacheQueue.sync(execute: { () -> CLLocationCoordinate2D? in
            guard let item = areaCache[cacheKey],
                  Date().timeIntervalSince(item.date) <= areaCacheTTL else { return nil }
            return item.coordinate
        }) {
            return cached
        }

        let geocoder = CLGeocoder()
        do {
            let placemarks = try await geocoder.geocodeAddressString(gem.name + ", " + gem.address)
            guard let coordinate = placemarks.first?.location?.coordinate else {
                let fallback = try await geocoder.geocodeAddressString(gem.address)
                guard let c = fallback.first?.location?.coordinate else { return nil }
                cacheQueue.sync { areaCache[cacheKey] = (Date(), c) }
                return c
            }
            cacheQueue.sync { areaCache[cacheKey] = (Date(), coordinate) }
            return coordinate
        } catch {
            return nil
        }
    }

    private func mergeCandidates(_ candidates: [Candidate]) -> [Candidate] {
        var result: [Candidate] = []
        for candidate in candidates.sorted(by: { $0.metadataScore > $1.metadataScore }) {
            if !result.contains(where: { nearSamePlace($0, candidate) }) {
                result.append(candidate)
            }
        }
        return result
    }

    private func slug(_ value: String) -> String {
        folded(value)
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
    }

    private func shouldBlock(
        tags: [String: String],
        name: String,
        role: String,
        relation: String
    ) -> Bool {
        let text = folded(
            name + " " +
            (tags["amenity"] ?? "") + " " +
            (tags["shop"] ?? "") + " " +
            (tags["healthcare"] ?? "")
        )

        let blocked = [
            "spa", "beauty", "hairdresser", "clinic", "hospital", "dentist",
            "pharmacy", "bank", "atm", "school", "university", "office",
            "car_repair", "car_wash", "estate_agent", "veterinary",
            "tham my", "tham mỹ", "nha khoa", "phong kham", "phòng khám"
        ]
        if blocked.contains(where: { text.contains(folded($0)) }) { return true }

        // OSM thường giữ lịch sử POI bằng các namespace này khi nơi đó đã ngừng hoạt động.
        let lifecyclePrefixes = ["disused:", "abandoned:", "demolished:", "razed:", "was:", "former:"]
        if tags.keys.contains(where: { key in lifecyclePrefixes.contains(where: { key.hasPrefix($0) }) }) {
            return true
        }
        if ["yes", "true", "1"].contains((tags["disused"] ?? "").lowercased()) { return true }
        if ["yes", "true", "1"].contains((tags["abandoned"] ?? "").lowercased()) { return true }
        if ["vacant", "closed"].contains((tags["shop"] ?? "").lowercased()) { return true }
        if ["closed", "off", "no"].contains((tags["opening_hours"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
            return true
        }

        if relation == "solo" {
            let soloBlocked = ["nightclub", "karaoke", "stripclub"]
            if soloBlocked.contains(where: { text.contains($0) }) { return true }
        }

        // Bảo vệ thêm: role phải đúng tag OSM thật, không tự gán theo query.
        switch role {
        case "coffee":
            return tags["amenity"] != "cafe"
                && tags["shop"] != "coffee"
                && tags["shop"] != "tea"

        case "food":
            return !["restaurant", "fast_food", "food_court"].contains(tags["amenity"] ?? "")

        case "snack":
            return tags["shop"] != "bakery"
                && tags["amenity"] != "ice_cream"
                && tags["cuisine"] != "dessert"

        case "walk":
            let ok = tags["leisure"] == "park"
                || tags["amenity"] == "library"
                || tags["shop"] == "books"
                || ["museum", "attraction"].contains(tags["tourism"] ?? "")
            return !ok

        case "activity":
            let ok = tags["amenity"] == "cinema"
                || tags["tourism"] == "museum"
                || ["bowling_alley", "amusement_arcade", "escape_game"].contains(tags["leisure"] ?? "")
            return !ok

        case "night":
            if relation == "solo" {
                return tags["amenity"] != "cafe" && tags["amenity"] != "restaurant"
            }
            return !["bar", "pub", "restaurant"].contains(tags["amenity"] ?? "")

        case "indoor":
            let ok = tags["amenity"] == "cinema"
                || tags["amenity"] == "library"
                || tags["amenity"] == "cafe"
                || tags["tourism"] == "museum"
            return !ok

        default:
            return false
        }
    }

    private func coordinate(for element: OverpassElement) -> CLLocationCoordinate2D? {
        if let lat = element.lat, let lon = element.lon {
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
        if let center = element.center {
            return CLLocationCoordinate2D(latitude: center.lat, longitude: center.lon)
        }
        return nil
    }

    private func osmAddress(_ tags: [String: String]) -> String {
        let house = tags["addr:housenumber"] ?? ""
        let street = tags["addr:street"] ?? ""
        let quarter = tags["addr:quarter"] ?? tags["addr:suburb"] ?? ""
        let city = tags["addr:city"] ?? "Hà Nội"

        let first = [house, street].filter { !$0.isEmpty }.joined(separator: " ")
        return [first, quarter, city].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private func isCommercialRole(_ role: String) -> Bool {
        ["coffee", "food", "snack", "night"].contains(role)
    }

    private func verifyCandidates(_ candidates: [Candidate], role: String) async -> [Candidate] {
        guard isCommercialRole(role) else { return candidates }

        let now = Date()
        let threeYears = 3.0 * 365.25 * 24 * 3600
        let sevenYears = 7.0 * 365.25 * 24 * 3600

        var immediate: [Candidate] = []
        var needsCrossCheck: [Candidate] = []

        for candidate in candidates {
            let age = candidate.lastUpdated.map { now.timeIntervalSince($0) } ?? .infinity

            // Có tín hiệu hoạt động và dữ liệu OSM tương đối mới: chấp nhận thẳng.
            if candidate.hasLiveSignals && age <= threeYears {
                immediate.append(candidate)
                continue
            }

            // POI quá cũ, không có giờ/điện thoại/web/brand thì loại luôn.
            if !candidate.hasLiveSignals && age > sevenYears {
                continue
            }

            needsCrossCheck.append(candidate)
        }

        let sample = Array(needsCrossCheck.prefix(4))
        let checked = await withTaskGroup(of: Candidate?.self) { group in
            for candidate in sample {
                group.addTask {
                    let ok = await self.verifyWithAppleMaps(candidate)
                    return ok ? candidate : nil
                }
            }

            var values: [Candidate] = []
            for await value in group {
                if let value { values.append(value) }
            }
            return values
        }

        let checkedIDs = Set(checked.map(\.id))
        let orderedChecked = sample.filter { checkedIDs.contains($0.id) }
        let all = immediate + orderedChecked

        return all.sorted { a, b in
            let aAge = a.lastUpdated.map { now.timeIntervalSince($0) } ?? .infinity
            let bAge = b.lastUpdated.map { now.timeIntervalSince($0) } ?? .infinity
            let aFresh = aAge <= threeYears ? 0.0 : 1.0
            let bFresh = bAge <= threeYears ? 0.0 : 1.0
            if aFresh != bFresh { return aFresh < bFresh }
            return a.metadataScore > b.metadataScore
        }
    }

    private func verifyWithAppleMaps(_ candidate: Candidate) async -> Bool {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = candidate.name
        request.resultTypes = .pointOfInterest
        request.region = MKCoordinateRegion(
            center: candidate.coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.018, longitudeDelta: 0.018)
        )

        do {
            let response = try await MKLocalSearch(request: request).start()
            let wanted = folded(candidate.name)
            let wantedTokens = Set(wanted.split(separator: " ").map(String.init).filter { $0.count >= 3 })

            for item in response.mapItems.prefix(10) {
                guard let resultName = item.name else { continue }
                let resultCoordinate = item.placemark.coordinate
                let meters = distanceKm(candidate.coordinate, resultCoordinate) * 1000
                guard meters <= 300 else { continue }

                let got = folded(resultName)
                if got.contains(wanted) || wanted.contains(got) {
                    return true
                }

                let gotTokens = Set(got.split(separator: " ").map(String.init).filter { $0.count >= 3 })
                if !wantedTokens.isEmpty {
                    let overlap = wantedTokens.intersection(gotTokens).count
                    let ratio = Double(overlap) / Double(max(wantedTokens.count, 1))
                    if ratio >= 0.60 { return true }
                }
            }
        } catch {
            return false
        }

        return false
    }

    // MARK: - Route optimization

    private func chooseRouteCandidates(
        roles: [String],
        pools: [String: [Candidate]],
        origin: CLLocationCoordinate2D,
        returnReference: CLLocationCoordinate2D,
        returnToStart: Bool,
        radiusKm: Double,
        avoidPlaceIDs: Set<String>,
        variationSeed: Int
    ) -> [Candidate] {
        struct Beam {
            var items: [Candidate]
            var score: Double
        }

        var beams: [Beam] = [Beam(items: [], score: 0)]

        for role in roles {
            guard let pool = pools[role], !pool.isEmpty else { continue }
            var next: [Beam] = []

            for beam in beams {
                let from = beam.items.last?.coordinate ?? origin

                for candidate in pool.prefix(7) {
                    if beam.items.contains(where: { nearSamePlace($0, candidate) }) {
                        continue
                    }

                    let stepKm = distanceKm(from, candidate.coordinate)
                    let homeKm = distanceKm(origin, candidate.coordinate)

                    var score = beam.score + stepKm
                    score -= candidate.metadataScore * 0.10

                    // Tránh lặp lại những điểm vừa xuất hiện trong các Plan gần đây.
                    // Chỉ là penalty chứ không hard-block, nên khi một khu vực ít lựa chọn
                    // planner vẫn có thể tái dùng địa điểm tốt.
                    if avoidPlaceIDs.contains(candidate.id) {
                        score += candidate.localGuide ? 4.8 : 3.6
                    }

                    // Jitter nhỏ có seed: tạo đa dạng giữa các lần bấm nhưng không phá chất lượng.
                    // Biên độ thấp hơn penalty chất lượng/local score nên không random vô nghĩa.
                    let jitter = deterministicVariation(candidate.id, seed: variationSeed)
                    score += (jitter - 0.5) * 1.15

                    // Phạt mạnh tuyến kéo dần ra xa nhà.
                    if let previous = beam.items.last {
                        let prevHome = distanceKm(origin, previous.coordinate)
                        if homeKm > prevHome + radiusKm * 0.45 {
                            score += (homeKm - prevHome) * 1.8
                        }
                    }

                    next.append(
                        Beam(items: beam.items + [candidate], score: score)
                    )
                }
            }

            beams = next.sorted { a, b in
                let aReturn = returnToStart
                    ? distanceKm(a.items.last?.coordinate ?? origin, returnReference)
                    : 0
                let bReturn = returnToStart
                    ? distanceKm(b.items.last?.coordinate ?? origin, returnReference)
                    : 0
                return a.score + aReturn * 0.65 < b.score + bReturn * 0.65
            }

            if beams.count > 18 {
                beams = Array(beams.prefix(18))
            }
        }

        guard !beams.isEmpty else { return [] }

        return beams.min { a, b in
            let aReturn = returnToStart
                ? distanceKm(a.items.last?.coordinate ?? origin, returnReference)
                : 0
            let bReturn = returnToStart
                ? distanceKm(b.items.last?.coordinate ?? origin, returnReference)
                : 0
            return a.score + aReturn * 0.85 < b.score + bReturn * 0.85
        }?.items ?? []
    }

    // MARK: - MapKit routing only

    private func route(
        from: CLLocationCoordinate2D,
        to: CLLocationCoordinate2D
    ) async -> Leg? {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: to))
        request.transportType = .automobile
        request.requestsAlternateRoutes = false
        request.departureDate = Date()

        return await withCheckedContinuation { continuation in
            MKDirections(request: request).calculateETA { response, error in
                guard error == nil, let response else {
                    continuation.resume(returning: nil)
                    return
                }

                continuation.resume(
                    returning: Leg(
                        minutes: max(1, Int(ceil(response.expectedTravelTime / 60))),
                        distanceKm: max(0, response.distance / 1000)
                    )
                )
            }
        }
    }

    private func distanceKm(
        _ a: CLLocationCoordinate2D,
        _ b: CLLocationCoordinate2D
    ) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude)) / 1000
    }

    private func estimateMinutes(_ km: Double) -> Int {
        max(3, Int(ceil(km * 3.2)))
    }

    private func nearSamePlace(_ a: Candidate, _ b: Candidate) -> Bool {
        if folded(a.name) == folded(b.name) { return true }
        return distanceKm(a.coordinate, b.coordinate) < 0.08
    }

    private func folded(_ text: String) -> String {
        text.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "vi_VN")
        ).lowercased()
    }

    private func deterministicVariation(_ value: String, seed: Int) -> Double {
        var hash = UInt64(bitPattern: Int64(seed))
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
            hash ^= hash >> 29
        }
        // 0...1, ổn định trong một lần generate.
        return Double(hash % 10_000) / 9_999.0
    }

    private func round1(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
