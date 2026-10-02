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
    }

    private struct Leg {
        let minutes: Int
        let distanceKm: Double
    }

    private init() {}

    func generate(origin: CLLocation, options: [String: Any]) async throws -> [String: Any] {
        let roles = (options["roles"] as? [String])?.filter { !$0.isEmpty } ?? ["coffee","food","walk"]
        let maxTravelMinutes = max(10, min(60, options["maxTravelMinutes"] as? Int ?? 20))
        let returnToStart = options["returnToStart"] as? Bool ?? true
        let mood = options["mood"] as? String ?? "balanced"
        let relation = options["relation"] as? String ?? ""

        // Hà Nội: dùng bán kính bảo thủ để mỗi chặng không bị kéo quá xa.
        let radiusKm = max(2.5, min(14.0, Double(maxTravelMinutes) * 0.24))

        var pools: [String: [Candidate]] = [:]
        for role in Set(roles) {
            let found = await searchCandidates(
                role: role,
                mood: mood,
                relation: relation,
                origin: origin.coordinate,
                radiusKm: radiusKm
            )
            pools[role] = found
        }

        var chosen: [Candidate] = []
        var current = origin.coordinate

        for (index, role) in roles.enumerated() {
            let pool = (pools[role] ?? []).filter { candidate in
                !chosen.contains(where: { self.nearSamePlace($0, candidate) })
            }

            guard !pool.isEmpty else { continue }

            let isLast = index == roles.count - 1
            let ranked = pool.map { candidate -> (Candidate, Double) in
                let fromKm = distanceKm(current, candidate.coordinate)
                let homeKm = distanceKm(origin.coordinate, candidate.coordinate)

                // Chặng cuối ưu tiên đường về rõ rệt hơn để tạo vòng hợp lý.
                let returnWeight = returnToStart ? (isLast ? 0.95 : 0.20) : 0
                var score = fromKm + homeKm * returnWeight

                // Tránh vòng lại gần như đúng điểm vừa đi.
                if let previous = chosen.last {
                    let previousHome = distanceKm(origin.coordinate, previous.coordinate)
                    if homeKm > previousHome + radiusKm * 0.65 {
                        score += 2.0
                    }
                }
                return (candidate, score)
            }
            .sorted { $0.1 < $1.1 }

            if let pick = ranked.first?.0 {
                chosen.append(pick)
                current = pick.coordinate
            }
        }

        guard chosen.count >= 2 else {
            throw NSError(
                domain: "HenDiOnlinePlan",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Không tìm đủ địa điểm online phù hợp quanh bạn. Hãy tăng thời gian di chuyển tối đa."]
            )
        }

        // Tính tuyến thật bằng MapKit cho các điểm đã chọn.
        var legMinutes: [Int] = []
        var legDistances: [Double] = []

        let firstLeg = await route(from: origin.coordinate, to: chosen[0].coordinate)
        let originMinutes = firstLeg?.minutes ?? estimateMinutes(distanceKm(origin.coordinate, chosen[0].coordinate))
        let originDistance = firstLeg?.distanceKm ?? distanceKm(origin.coordinate, chosen[0].coordinate)

        for i in 0..<(chosen.count - 1) {
            let leg = await route(from: chosen[i].coordinate, to: chosen[i + 1].coordinate)
            let minutes = leg?.minutes ?? estimateMinutes(distanceKm(chosen[i].coordinate, chosen[i + 1].coordinate))
            let km = leg?.distanceKm ?? distanceKm(chosen[i].coordinate, chosen[i + 1].coordinate)
            legMinutes.append(minutes)
            legDistances.append(km)
        }

        var returnMinutes = 0
        var returnDistance = 0.0
        if returnToStart, let last = chosen.last {
            let leg = await route(from: last.coordinate, to: origin.coordinate)
            returnMinutes = leg?.minutes ?? estimateMinutes(distanceKm(last.coordinate, origin.coordinate))
            returnDistance = leg?.distanceKm ?? distanceKm(last.coordinate, origin.coordinate)
        }

        // Nếu điểm đầu thực tế quá xa so với yêu cầu, báo để UI gợi ý nới phạm vi thay vì tạo Plan tệ.
        if originMinutes > maxTravelMinutes + 8 {
            throw NSError(
                domain: "HenDiOnlinePlan",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Các địa điểm tìm được đang quá xa vị trí hiện tại. Hãy tăng giới hạn di chuyển hoặc thử phong cách khác."]
            )
        }

        let placeObjects: [[String: Any]] = chosen.map { c in
            [
                "id": c.id,
                "name": c.name,
                "address": c.address,
                "area": c.area,
                "role": c.role,
                "lat": c.coordinate.latitude,
                "lon": c.coordinate.longitude,
                "phone": c.phone ?? "",
                "url": c.url ?? "",
                "source": "Apple Maps"
            ]
        }

        let totalDriving = originMinutes + legMinutes.reduce(0,+) + returnMinutes
        let totalDistance = originDistance + legDistances.reduce(0,+) + returnDistance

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
            "source": "Apple Maps"
        ]
    }

    private func searchCandidates(
        role: String,
        mood: String,
        relation: String,
        origin: CLLocationCoordinate2D,
        radiusKm: Double
    ) async -> [Candidate] {
        let queries = queriesFor(role: role, mood: mood, relation: relation)
        var all: [Candidate] = []

        for query in queries.prefix(3) {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.resultTypes = .pointOfInterest

            let latDelta = radiusKm / 111.0 * 2.0
            let lonScale = max(0.2, cos(origin.latitude * .pi / 180))
            let lonDelta = radiusKm / (111.0 * lonScale) * 2.0
            request.region = MKCoordinateRegion(
                center: origin,
                span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
            )

            do {
                let response = try await MKLocalSearch(request: request).start()
                for (index, item) in response.mapItems.prefix(16).enumerated() {
                    guard let name = item.name, !name.isEmpty else { continue }
                    guard isSuitable(item: item, role: role, mood: mood, relation: relation) else { continue }
                    let c = item.placemark.coordinate
                    let km = distanceKm(origin, c)
                    if km > radiusKm * 1.25 { continue }

                    let address = item.placemark.title ?? ""
                    let area = item.placemark.subAdministrativeArea
                        ?? item.placemark.locality
                        ?? item.placemark.subLocality
                        ?? "Gần bạn"
                    let base = "\(role)|\(name)|\(c.latitude)|\(c.longitude)|\(index)"
                    let id = "online-" + String(abs(base.hashValue), radix: 36)

                    all.append(Candidate(
                        id: id,
                        name: name,
                        address: address,
                        area: area,
                        role: role,
                        coordinate: c,
                        phone: item.phoneNumber,
                        url: item.url?.absoluteString
                    ))
                }
            } catch {
                continue
            }
        }

        var unique: [Candidate] = []
        for c in all.sorted(by: {
            distanceKm(origin, $0.coordinate) < distanceKm(origin, $1.coordinate)
        }) {
            if !unique.contains(where: { nearSamePlace($0, c) }) {
                unique.append(c)
            }
            if unique.count >= 10 { break }
        }
        return unique
    }

    private func queriesFor(role: String, mood: String, relation: String) -> [String] {
        switch role {
        case "coffee":
            if relation == "solo" {
                return ["quán cà phê yên tĩnh", "cafe", "coffee"]
            }
            return mood == "cheap"
                ? ["cà phê bình dân", "quán cà phê", "coffee"]
                : ["quán cà phê", "specialty coffee", "cafe"]
        case "food":
            if relation == "solo" {
                return mood == "cheap"
                    ? ["bún phở", "quán ăn bình dân", "cơm"]
                    : ["bún phở", "quán ăn", "cơm"]
            }
            return mood == "cheap"
                ? ["quán ăn bình dân", "quán ăn ngon", "đồ ăn"]
                : ["nhà hàng", "quán ăn", "restaurant"]
        case "snack":
            return ["ăn vặt", "tráng miệng", "dessert"]
        case "activity":
            if mood == "indoor" {
                return ["bowling", "trung tâm trò chơi", "bảo tàng"]
            }
            return ["bowling", "bảo tàng", "khu vui chơi"]
        case "walk":
            return relation == "solo"
                ? ["công viên", "hồ", "nhà sách"]
                : ["công viên", "hồ", "bảo tàng"]
        case "night":
            return ["rooftop", "bar", "pub"]
        case "indoor":
            return ["trung tâm thương mại", "cafe", "bảo tàng"]
        default:
            return ["địa điểm ăn uống", "cafe", "điểm tham quan"]
        }
    }

    private func folded(_ text: String) -> String {
        text.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "vi_VN")
        ).lowercased()
    }

    private func containsAny(_ text: String, _ words: [String]) -> Bool {
        let value = folded(text)
        return words.contains { value.contains(folded($0)) }
    }

    private func isSuitable(
        item: MKMapItem,
        role: String,
        mood: String,
        relation: String
    ) -> Bool {
        let name = item.name ?? ""
        let address = item.placemark.title ?? ""
        let text = name + " " + address
        let category = item.pointOfInterestCategory

        // Không bao giờ đưa các dịch vụ/tiện ích này vào một Plan đi chơi.
        let blockedWords = [
            "thẩm mỹ", "tham my", "beauty", "spa", "salon", "clinic",
            "phòng khám", "phong kham", "nha khoa", "dental", "hospital",
            "bệnh viện", "benh vien", "nhà thuốc", "nha thuoc", "pharmacy",
            "ngân hàng", "ngan hang", "bank", "atm", "trường học", "truong hoc",
            "school", "academy", "bất động sản", "bat dong san", "real estate",
            "văn phòng", "van phong", "office", "gara", "garage", "rửa xe", "car wash"
        ]
        if containsAny(text, blockedWords) { return false }

        if let category {
            let blockedCategories: Set<MKPointOfInterestCategory> = [
                .hospital, .pharmacy, .school, .university,
                .fireStation, .police, .atm
            ]
            if blockedCategories.contains(category) { return false }

            // Một số category mới chỉ có constant từ iOS 18; rawValue giữ tương thích ngược.
            let raw = category.rawValue.lowercased()
            if raw.contains("spa") || raw.contains("animalservice") { return false }
        }

        let categoryMatch: Bool
        switch role {
        case "coffee":
            categoryMatch = category == .cafe || category == .bakery

        case "food":
            categoryMatch = category == .restaurant || category == .bakery || category == .foodMarket

        case "snack":
            categoryMatch = category == .bakery || category == .cafe || category == .foodMarket

        case "walk":
            let allowed: Set<MKPointOfInterestCategory> = [
                .park, .nationalPark, .museum,
                .library, .beach, .marina, .zoo, .aquarium
            ]
            categoryMatch = category.map { allowed.contains($0) } ?? false

        case "activity":
            let allowed: Set<MKPointOfInterestCategory> = [
                .movieTheater, .museum, .theater, .amusementPark,
                .aquarium, .zoo
            ]
            categoryMatch = category.map { allowed.contains($0) } ?? false

        case "night":
            categoryMatch = category == .nightlife || category == .restaurant

        case "indoor":
            let allowed: Set<MKPointOfInterestCategory> = [
                .movieTheater, .museum, .theater, .library, .cafe, .restaurant
            ]
            categoryMatch = category.map { allowed.contains($0) } ?? false

        default:
            categoryMatch = category != nil
        }

        if categoryMatch {
            if relation == "solo" {
                // Một mình chill: loại những nơi thiên về tiệc/nhóm đông.
                if containsAny(text, ["karaoke", "nightclub", "night club", "club", "lounge", "pub"]) {
                    return false
                }
            }
            return true
        }

        // Apple Maps đôi khi không gán category. Khi đó chỉ nhận nếu tên thật sự khớp vai trò.
        switch role {
        case "coffee":
            return containsAny(text, ["cafe", "coffee", "cà phê", "ca phe", "tea", "trà"])
        case "food":
            return containsAny(text, ["phở", "pho", "bún", "bun", "cơm", "com", "bánh mì", "banh mi", "cháo", "chao", "restaurant", "quán ăn", "quan an"])
        case "snack":
            return containsAny(text, ["chè", "che", "dessert", "bakery", "bánh", "banh", "ăn vặt", "an vat"])
        case "walk":
            return containsAny(text, ["công viên", "cong vien", "park", "hồ", " lake", "museum", "bảo tàng", "bao tang", "nhà sách", "nha sach", "bookstore", "library", "thư viện", "thu vien", "văn miếu", "van mieu", "đền", "den", "chùa", "chua"])
        case "activity":
            return containsAny(text, ["bowling", "cinema", "rạp", "rap", "museum", "bảo tàng", "bao tang", "arcade", "game", "workshop", "pottery"])
        case "night":
            return containsAny(text, ["rooftop", "bar", "pub", "sky"])
        case "indoor":
            return containsAny(text, ["cinema", "rạp", "rap", "museum", "bảo tàng", "bao tang", "cafe", "coffee"])
        default:
            return false
        }
    }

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
                continuation.resume(returning: Leg(
                    minutes: max(1, Int(ceil(response.expectedTravelTime / 60))),
                    distanceKm: max(0, response.distance / 1000)
                ))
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
        if a.name.caseInsensitiveCompare(b.name) == .orderedSame { return true }
        return distanceKm(a.coordinate, b.coordinate) < 0.08
    }

    private func round1(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
