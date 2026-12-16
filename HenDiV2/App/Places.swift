import CoreLocation
import Foundation
import MapKit
import Security
import UIKit

// MARK: - Optional Google Places Key (Keychain + RAM fallback)

enum GooglePlacesKey {
    private static let lock = NSLock()
    private static var sessionKey: String?

    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "vn.ngocbach.hendi.personal.gplaces",
        kSecAttrAccount as String: "google-places"
    ]

    static func readOptional() -> String? {
        lock.lock()
        defer { lock.unlock() }
        if let sessionKey, !sessionKey.isEmpty { return sessionKey }
        var req = query
        req[kSecReturnData as String] = true
        var res: CFTypeRef?
        let status = SecItemCopyMatching(req as CFDictionary, &res)
        guard status == errSecSuccess,
              let data = res as? Data,
              let str = String(data: data, encoding: .utf8),
              !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return str
    }

    @discardableResult
    static func save(_ value: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let data = Data(trimmed.utf8)
        var status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var req = query
            req[kSecValueData as String] = data
            req[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(req as CFDictionary, nil)
        }
        if status == errSecMissingEntitlement {
            sessionKey = trimmed
            return false
        }
        if status == errSecSuccess {
            sessionKey = nil
            return true
        }
        sessionKey = trimmed
        return false
    }

    static func remove() {
        lock.lock()
        defer { lock.unlock() }
        sessionKey = nil
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Điều hướng Bản đồ (Ưu tiên Google Maps + hỗ trợ Apple Maps) (3E)

enum MapNavigator {
    @MainActor
    static func openDirections(
        to place: VerifiedPlace,
        from origin: CLLocationCoordinate2D? = nil,
        transport: TransportMode = .motorbike,
        prefer app: MapAppPreference = .googleMaps
    ) {
        guard place.hasValidCoordinate else { return }
        switch app {
        case .googleMaps:
            openGoogleMaps(to: place, from: origin, transport: transport)
        case .appleMaps:
            openAppleMaps(to: place, from: origin, transport: transport)
        }
    }

    @MainActor
    static func openGoogleMaps(
        to place: VerifiedPlace,
        from origin: CLLocationCoordinate2D? = nil,
        transport: TransportMode = .motorbike
    ) {
        let dest = "\(place.latitude),\(place.longitude)"
        if let nativeScheme = URL(string: "comgooglemaps://"),
           UIApplication.shared.canOpenURL(nativeScheme) {
            let mode: String = switch transport {
            case .walking: "walking"
            case .transit: "transit"
            case .motorbike, .car: "driving"
            }
            var comps = URLComponents(string: "comgooglemaps://")!
            var items = [
                URLQueryItem(name: "daddr", value: dest),
                URLQueryItem(name: "directionsmode", value: mode)
            ]
            if let origin, CLLocationCoordinate2DIsValid(origin) {
                items.insert(URLQueryItem(name: "saddr", value: "\(origin.latitude),\(origin.longitude)"), at: 0)
            }
            comps.queryItems = items
            if let url = comps.url {
                UIApplication.shared.open(url)
                return
            }
        }

        // Universal web fallback (không bắt buộc cài sẵn Google Maps)
        var comps = URLComponents(string: "https://www.google.com/maps/dir/")!
        var items = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "destination", value: dest),
            URLQueryItem(name: "travelmode", value: transport.googleMapsMode)
        ]
        if let origin, CLLocationCoordinate2DIsValid(origin) {
            items.insert(URLQueryItem(name: "origin", value: "\(origin.latitude),\(origin.longitude)"), at: 1)
        }
        comps.queryItems = items
        if let url = comps.url {
            UIApplication.shared.open(url)
        }
    }

    @MainActor
    static func openAppleMaps(
        to place: VerifiedPlace,
        from origin: CLLocationCoordinate2D? = nil,
        transport: TransportMode = .motorbike
    ) {
        let flag: String = switch transport {
        case .walking: "w"
        case .transit: "r"
        case .motorbike, .car: "d"
        }
        var comps = URLComponents(string: "https://maps.apple.com/")!
        var items = [
            URLQueryItem(name: "daddr", value: "\(place.latitude),\(place.longitude)"),
            URLQueryItem(name: "dirflg", value: flag),
            URLQueryItem(name: "q", value: place.name)
        ]
        if let origin, CLLocationCoordinate2DIsValid(origin) {
            items.insert(URLQueryItem(name: "saddr", value: "\(origin.latitude),\(origin.longitude)"), at: 0)
        }
        comps.queryItems = items
        if let url = comps.url {
            UIApplication.shared.open(url)
        }
    }

    @MainActor
    static func openFullRouteInGoogleMaps(
        stops: [VerifiedPlace],
        origin: CLLocationCoordinate2D? = nil,
        transport: TransportMode = .motorbike
    ) {
        let valid = stops.filter(\.hasValidCoordinate)
        guard let last = valid.last else { return }
        if valid.count == 1 {
            openGoogleMaps(to: last, from: origin, transport: transport)
            return
        }
        var comps = URLComponents(string: "https://www.google.com/maps/dir/")!
        var items = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "destination", value: "\(last.latitude),\(last.longitude)"),
            URLQueryItem(name: "travelmode", value: transport.googleMapsMode)
        ]
        if let origin, CLLocationCoordinate2DIsValid(origin) {
            items.append(URLQueryItem(name: "origin", value: "\(origin.latitude),\(origin.longitude)"))
            let waypoints = valid.dropLast().prefix(8)
                .map { "\($0.latitude),\($0.longitude)" }
                .joined(separator: "|")
            if !waypoints.isEmpty {
                items.append(URLQueryItem(name: "waypoints", value: waypoints))
            }
        } else if let first = valid.first {
            items.append(URLQueryItem(name: "origin", value: "\(first.latitude),\(first.longitude)"))
            let middle = valid.dropFirst().dropLast().prefix(8)
                .map { "\($0.latitude),\($0.longitude)" }
                .joined(separator: "|")
            if !middle.isEmpty {
                items.append(URLQueryItem(name: "waypoints", value: middle))
            }
        }
        comps.queryItems = items
        if let url = comps.url {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Location Service (3A)

@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var currentLocation: CLLocation?
    @Published var detectedAreaLabel: String = ""
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var statusMessage: String = ""
    @Published var isLocating: Bool = false

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        authorizationStatus = manager.authorizationStatus
    }

    func requestPermissionAndLocate() {
        authorizationStatus = manager.authorizationStatus
        switch authorizationStatus {
        case .notDetermined:
            isLocating = true
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            isLocating = true
            statusMessage = ""
            manager.requestLocation()
        case .denied, .restricted:
            isLocating = false
            statusMessage = "Quyền vị trí đang tắt. Bạn có thể chọn Tỉnh/Thành phố & Quận/Huyện thủ công."
        @unknown default:
            isLocating = false
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.authorizationStatus = self.manager.authorizationStatus
            if self.authorizationStatus == .authorizedWhenInUse || self.authorizationStatus == .authorizedAlways {
                self.isLocating = true
                self.manager.requestLocation()
            } else if self.authorizationStatus == .denied || self.authorizationStatus == .restricted {
                self.isLocating = false
                self.statusMessage = "Quyền vị trí bị từ chối. Đã chuyển sang chọn khu vực thủ công."
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            self.currentLocation = latest
            self.isLocating = false
            self.statusMessage = ""
            await self.reverseGeocode(latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.isLocating = false
            if self.currentLocation == nil {
                self.statusMessage = "Chưa lấy được tín hiệu GPS. Bạn có thể chọn Tỉnh/Thành phố bên dưới."
            }
        }
    }

    func awaitLocation(timeoutSeconds: Double = 6.0) async -> CLLocation? {
        if let loc = currentLocation, abs(loc.timestamp.timeIntervalSinceNow) < 180 {
            return loc
        }
        requestPermissionAndLocate()
        let steps = Int(max(1, timeoutSeconds / 0.25))
        for _ in 0..<steps {
            if let loc = currentLocation, abs(loc.timestamp.timeIntervalSinceNow) < 180 {
                return loc
            }
            if authorizationStatus == .denied || authorizationStatus == .restricted {
                return nil
            }
            try? await Task.sleep(for: .milliseconds(250))
        }
        return currentLocation
    }

    private func reverseGeocode(_ location: CLLocation) async {
        do {
            let placemarks = try await CLGeocoder().reverseGeocodeLocation(
                location,
                preferredLocale: Locale(identifier: "vi_VN")
            )
            if let pm = placemarks.first {
                let parts = [pm.subLocality, pm.subAdministrativeArea ?? pm.locality, pm.administrativeArea]
                    .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                var unique: [String] = []
                for p in parts where !unique.contains(p) { unique.append(p) }
                if !unique.isEmpty {
                    detectedAreaLabel = unique.prefix(2).joined(separator: ", ")
                }
            }
        } catch {}
    }

    func resolveSearchCenter(preferences: UserPreferences) async -> (coordinate: CLLocationCoordinate2D, label: String, usedFallbackArea: Bool) {
        if preferences.areaMode == .currentGPS {
            if let gps = await awaitLocation(timeoutSeconds: 5.5) {
                let label = detectedAreaLabel.isEmpty ? "Quanh vị trí hiện tại" : detectedAreaLabel
                return (gps.coordinate, label, false)
            }
        }

        let province = VietnamRegionCatalog.province(id: preferences.selectedProvinceID)
        let district = VietnamRegionCatalog.district(
            provinceID: preferences.selectedProvinceID,
            districtID: preferences.selectedDistrictID
        )
        let custom = preferences.customAreaQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            let query = "\(custom), \(district.name), \(province.name), Việt Nam"
            if let placemarks = try? await CLGeocoder().geocodeAddressString(query),
               let coord = placemarks.first?.location?.coordinate,
               CLLocationCoordinate2DIsValid(coord) {
                return (coord, "\(custom), \(province.name)", preferences.areaMode == .currentGPS)
            }
        }

        return (
            district.coordinate,
            "\(district.name), \(province.name)",
            preferences.areaMode == .currentGPS
        )
    }
}

// MARK: - Places Service (Google Places tùy chọn + OpenStreetMap Overpass + Apple MapKit + Local Verified Cache) (3D)

actor PlacesService {
    static let shared = PlacesService()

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
    }

    private struct OverpassCenter: Decodable {
        let lat: Double
        let lon: Double
    }

    private let session: URLSession
    private var memoryCache: [String: (timestamp: Date, places: [VerifiedPlace])] = [:]

    private init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 15
        cfg.httpAdditionalHeaders = [
            "User-Agent": "HenDi/2.1.0 (iOS Native Travel Planner; Vietnam)",
            "Accept": "application/json"
        ]
        session = URLSession(configuration: cfg)
    }

    private var diskCacheURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HenDiV2", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("verified_places_cache.json")
    }

    func fetchCandidatePool(
        center: CLLocationCoordinate2D,
        areaLabel: String,
        radius: SearchRadius,
        interests: Set<InterestTag>,
        rainyMode: Bool
    ) async -> (places: [VerifiedPlace], usedOfflineFallback: Bool) {
        let cacheKey = String(
            format: "%.3f|%.3f|%d|%@",
            center.latitude,
            center.longitude,
            radius.rawValue,
            rainyMode ? "rain" : "normal"
        )
        if let hit = memoryCache[cacheKey], Date().timeIntervalSince(hit.timestamp) < 600, hit.places.count >= 8 {
            return (hit.places, false)
        }

        let maxMeters = radius.meters
        let catalogLocal = VietnamVerifiedCatalog.placesNear(center: center, radiusMeters: maxMeters)

        async let googleTask = fetchGooglePlacesIfConfigured(center: center, areaLabel: areaLabel, radiusMeters: maxMeters)
        async let osmTask = fetchOpenStreetMapPlaces(center: center, areaLabel: areaLabel, radiusMeters: maxMeters)
        async let appleTask = fetchAppleMapKitPlaces(center: center, areaLabel: areaLabel, radiusMeters: maxMeters, interests: interests, rainyMode: rainyMode)

        let googlePlaces = await googleTask
        let osmPlaces = await osmTask
        let applePlaces = await appleTask

        let onlineCount = googlePlaces.count + osmPlaces.count + applePlaces.count
        var combined = deduplicateAndFilter(
            googlePlaces + osmPlaces + applePlaces + catalogLocal,
            center: center,
            maxMeters: maxMeters
        )

        if combined.count < 8 {
            let diskCached = loadDiskCachedPlacesNear(center: center, radiusMeters: maxMeters)
            combined = deduplicateAndFilter(combined + diskCached, center: center, maxMeters: maxMeters)
        }

        // Nếu chọn bán kính quá hẹp (3km) ở vùng thưa dữ liệu offline, mở rộng nhẹ trong danh mục lân cận <= 20km nhưng chỉ khi mất mạng hoàn toàn
        var usedFallback = (onlineCount == 0)
        if combined.count < 4 {
            usedFallback = true
            let wider = VietnamVerifiedCatalog.placesNear(center: center, radiusMeters: max(maxMeters, 18_000))
            combined = deduplicateAndFilter(combined + wider, center: center, maxMeters: max(maxMeters, 18_000))
        }

        if onlineCount > 0 {
            saveToDiskCache(combined)
            memoryCache[cacheKey] = (Date(), combined)
        }
        return (combined, usedFallback)
    }

    // MARK: 1. Google Places API (New) - Tùy chọn nếu người dùng có khóa

    private func fetchGooglePlacesIfConfigured(
        center: CLLocationCoordinate2D,
        areaLabel: String,
        radiusMeters: Double
    ) async -> [VerifiedPlace] {
        guard let apiKey = GooglePlacesKey.readOptional() else { return [] }
        guard let url = URL(string: "https://places.googleapis.com/v1/places:searchNearby") else { return [] }
        var req = URLRequest(url: url, timeoutInterval: 9)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        req.setValue(
            "places.id,places.displayName,places.formattedAddress,places.location,places.types,places.websiteUri,places.regularOpeningHours",
            forHTTPHeaderField: "X-Goog-FieldMask"
        )
        let body: [String: Any] = [
            "includedTypes": ["restaurant", "cafe", "tourist_attraction", "museum", "park", "shopping_mall", "art_gallery"],
            "maxResultCount": 20,
            "languageCode": "vi",
            "locationRestriction": [
                "circle": [
                    "center": ["latitude": center.latitude, "longitude": center.longitude],
                    "radius": min(50_000, radiusMeters)
                ]
            ]
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, resp) = try? await session.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let items = root["places"] as? [[String: Any]] else {
            return []
        }

        let now = Date()
        return items.compactMap { item -> VerifiedPlace? in
            guard let id = item["id"] as? String,
                  let disp = item["displayName"] as? [String: Any],
                  let name = disp["text"] as? String,
                  !name.isEmpty,
                  let loc = item["location"] as? [String: Any],
                  let lat = loc["latitude"] as? Double,
                  let lon = loc["longitude"] as? Double else { return nil }
            let addr = (item["formattedAddress"] as? String) ?? areaLabel
            let types = (item["types"] as? [String]) ?? []
            let roles = inferRolesFromTypes(types: types, name: name)
            let indoor = !types.contains("park")
            return VerifiedPlace(
                id: "gplaces-\(id)",
                name: name,
                address: addr,
                area: areaLabel,
                latitude: lat,
                longitude: lon,
                roles: roles,
                source: .googlePlaces,
                openingHours: nil,
                phone: nil,
                websiteURL: item["websiteUri"] as? String,
                imageURL: nil,
                mustTry: nil,
                localSummary: nil,
                baseCostPerPersonVND: nil,
                isCostVerified: false,
                isIndoorFriendly: indoor,
                fetchedAt: now
            )
        }
    }

    // MARK: 2. OpenStreetMap Overpass API (Miễn phí 0đ, tọa độ & tag thực tế)

    private func fetchOpenStreetMapPlaces(
        center: CLLocationCoordinate2D,
        areaLabel: String,
        radiusMeters: Double
    ) async -> [VerifiedPlace] {
        let r = Int(min(15_000, max(1_500, radiusMeters)))
        let lat = center.latitude
        let lon = center.longitude
        let query = """
        [out:json][timeout:9];
        (
          node["amenity"~"^(cafe|restaurant|fast_food|cinema|arts_centre|library)$"](around:\(r),\(lat),\(lon));
          way["amenity"~"^(cafe|restaurant|cinema|arts_centre)$"](around:\(r),\(lat),\(lon));
          node["tourism"~"^(attraction|museum|gallery|viewpoint)$"](around:\(r),\(lat),\(lon));
          way["tourism"~"^(attraction|museum|gallery|viewpoint)$"](around:\(r),\(lat),\(lon));
          node["leisure"~"^(park|garden)$"](around:\(r),\(lat),\(lon));
          way["leisure"~"^(park|garden)$"](around:\(r),\(lat),\(lon));
          way["shop"="mall"](around:\(r),\(lat),\(lon));
        );
        out center tags 75;
        """

        for endpoint in [
            "https://overpass-api.de/api/interpreter",
            "https://overpass.kumi.systems/api/interpreter"
        ] {
            guard let url = URL(string: endpoint) else { continue }
            var req = URLRequest(url: url, timeoutInterval: 10)
            req.httpMethod = "POST"
            req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
            guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { continue }
            req.httpBody = "data=\(encoded)".data(using: .utf8)

            guard let (data, resp) = try? await session.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let decoded = try? JSONDecoder().decode(OverpassResponse.self, from: data) else {
                continue
            }

            let parsed = parseOSMElements(decoded.elements, areaLabel: areaLabel)
            if !parsed.isEmpty { return parsed }
        }
        return []
    }

    private func parseOSMElements(_ elements: [OverpassElement], areaLabel: String) -> [VerifiedPlace] {
        let now = Date()
        let blockedWords = [
            "hospital", "clinic", "pharmacy", "dentist", "bank", "atm",
            "nha khoa", "phong kham", "phòng khám", "bệnh viện", "spa", "thẩm mỹ"
        ]

        var out: [VerifiedPlace] = []
        for el in elements {
            let tags = el.tags ?? [:]
            guard let rawName = (tags["name:vi"] ?? tags["name"])?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawName.isEmpty else { continue }
            if tags["disused"] == "yes" || tags["abandoned"] == "yes" { continue }
            if tags.keys.contains(where: { $0.hasPrefix("disused:") || $0.hasPrefix("abandoned:") }) { continue }

            let lower = rawName.lowercased()
            if blockedWords.contains(where: { lower.contains($0) }) { continue }

            let lat = el.lat ?? el.center?.lat
            let lon = el.lon ?? el.center?.lon
            guard let lat, let lon else { continue }

            let house = tags["addr:housenumber"] ?? ""
            let street = tags["addr:street"] ?? ""
            let sub = tags["addr:suburb"] ?? tags["addr:quarter"] ?? tags["addr:district"] ?? ""
            let city = tags["addr:city"] ?? ""
            let streetLine = [house, street].filter { !$0.isEmpty }.joined(separator: " ")
            let builtAddr = [streetLine, sub, city].filter { !$0.isEmpty }.joined(separator: ", ")
            let finalAddr = builtAddr.isEmpty ? areaLabel : builtAddr

            let amenity = tags["amenity"] ?? ""
            let tourism = tags["tourism"] ?? ""
            let leisure = tags["leisure"] ?? ""
            let shop = tags["shop"] ?? ""

            var roles: [ActivityRole] = []
            var indoor = true
            if amenity == "cafe" {
                roles = [.coffee, .relax]
            } else if amenity == "restaurant" || amenity == "fast_food" {
                roles = [.mealMorning, .mealNoon, .mealEvening]
            } else if ["museum", "gallery"].contains(tourism) || ["arts_centre", "library"].contains(amenity) {
                roles = [.cultureExplore, .relax, .scenicPhoto]
            } else if ["attraction", "viewpoint"].contains(tourism) {
                roles = [.cultureExplore, .scenicPhoto, .nightWalk]
                indoor = false
            } else if ["park", "garden"].contains(leisure) {
                roles = [.scenicPhoto, .nightWalk, .relax]
                indoor = false
            } else if amenity == "cinema" || shop == "mall" {
                roles = [.entertainment, .relax]
            } else {
                roles = [.cultureExplore]
            }

            let directImg: String? = if let img = tags["image"], img.hasPrefix("https://") { img } else { nil }

            out.append(
                VerifiedPlace(
                    id: "osm-\(el.type)-\(el.id)",
                    name: rawName,
                    address: finalAddr,
                    area: sub.isEmpty ? areaLabel : sub,
                    latitude: lat,
                    longitude: lon,
                    roles: roles,
                    source: .openStreetMap,
                    openingHours: tags["opening_hours"],
                    phone: tags["phone"] ?? tags["contact:phone"],
                    websiteURL: tags["website"] ?? tags["contact:website"],
                    imageURL: directImg,
                    mustTry: tags["cuisine"],
                    localSummary: nil,
                    baseCostPerPersonVND: nil,
                    isCostVerified: false,
                    isIndoorFriendly: indoor,
                    fetchedAt: now
                )
            )
        }
        return out
    }

    // MARK: 3. Apple MapKit MKLocalSearch (0đ, giới hạn chặt trong bán kính đã chọn)

    private func fetchAppleMapKitPlaces(
        center: CLLocationCoordinate2D,
        areaLabel: String,
        radiusMeters: Double,
        interests: Set<InterestTag>,
        rainyMode: Bool
    ) async -> [VerifiedPlace] {
        var specs: [(query: String, roles: [ActivityRole], indoor: Bool)] = [
            ("quán phở ăn sáng", [.mealMorning], true),
            ("quán cà phê đẹp", [.coffee, .relax], true),
            ("bảo tàng di tích tham quan", [.cultureExplore, .scenicPhoto], true),
            ("nhà hàng quán ăn trưa", [.mealNoon, .mealEvening], true),
            (rainyMode ? "trung tâm thương mại rạp phim triển lãm" : "công viên hồ ngắm cảnh chụp ảnh",
             [.scenicPhoto, .entertainment, .nightWalk], rainyMode),
            ("nhà hàng ăn tối", [.mealEvening], true),
            (rainyMode ? "quán trà cà phê acoustic" : "phố đi bộ quảng trường",
             [.nightWalk, .entertainment], rainyMode)
        ]
        if interests.contains(.shopping) {
            specs.append(("trung tâm mua sắm", [.entertainment, .relax], true))
        }

        let region = MKCoordinateRegion(
            center: center,
            latitudinalMeters: radiusMeters * 1.9,
            longitudinalMeters: radiusMeters * 1.9
        )
        let originLoc = CLLocation(latitude: center.latitude, longitude: center.longitude)

        return await withTaskGroup(of: [VerifiedPlace].self) { group in
            for spec in specs {
                group.addTask {
                    let req = MKLocalSearch.Request()
                    req.naturalLanguageQuery = "\(spec.query), \(areaLabel)"
                    req.region = region
                    guard let resp = try? await MKLocalSearch(request: req).start() else { return [] }
                    let now = Date()
                    return resp.mapItems.prefix(8).compactMap { item -> VerifiedPlace? in
                        guard let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines),
                              !name.isEmpty else { return nil }
                        // Bỏ kết quả chỉ là tên đường/phố trơn (không phải điểm đến thật).
                        guard item.pointOfInterestCategory != nil else { return nil }
                        let lowerName = name.lowercased()
                        if let street = item.placemark.thoroughfare?.lowercased(),
                           lowerName == street || lowerName == "đường \(street)" || lowerName == "phố \(street)" {
                            return nil
                        }
                        if (lowerName.hasPrefix("đường ") || lowerName.hasPrefix("phố ")) && name.count < 22 { return nil }
                        let coord = item.placemark.coordinate
                        guard CLLocationCoordinate2DIsValid(coord) else { return nil }
                        let loc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
                        guard loc.distance(from: originLoc) <= radiusMeters * 1.05 else { return nil }
                        let addr = (item.placemark.title ?? areaLabel).trimmingCharacters(in: .whitespacesAndNewlines)
                        let key = "\(name.lowercased())|\(String(format: "%.4f", coord.latitude))|\(String(format: "%.4f", coord.longitude))"
                        return VerifiedPlace(
                            id: "mk-\(key)",
                            name: name,
                            address: addr.isEmpty ? areaLabel : addr,
                            area: item.placemark.subLocality ?? item.placemark.locality ?? areaLabel,
                            latitude: coord.latitude,
                            longitude: coord.longitude,
                            roles: spec.roles,
                            source: .appleMaps,
                            openingHours: nil,
                            phone: item.phoneNumber,
                            websiteURL: item.url?.absoluteString,
                            imageURL: nil,
                            mustTry: nil,
                            localSummary: nil,
                            baseCostPerPersonVND: nil,
                            isCostVerified: false,
                            isIndoorFriendly: spec.indoor,
                            fetchedAt: now
                        )
                    }
                }
            }
            var collected: [VerifiedPlace] = []
            for await chunk in group {
                collected.append(contentsOf: chunk)
            }
            return collected
        }
    }

    // MARK: Deduplication & Local Disk Cache

    private func deduplicateAndFilter(
        _ places: [VerifiedPlace],
        center: CLLocationCoordinate2D,
        maxMeters: Double
    ) -> [VerifiedPlace] {
        let origin = CLLocation(latitude: center.latitude, longitude: center.longitude)
        var unique: [VerifiedPlace] = []

        for p in places where p.hasValidCoordinate {
            guard p.clLocation.distance(from: origin) <= maxMeters * 1.06 else { continue }
            let normName = normalize(p.name)
            if let existingIdx = unique.firstIndex(where: {
                normalize($0.name) == normName || $0.clLocation.distance(from: p.clLocation) < 65
            }) {
                let mergedRoles = Array(Set(unique[existingIdx].roles + p.roles))
                unique[existingIdx].roles = mergedRoles
                if unique[existingIdx].openingHours == nil { unique[existingIdx].openingHours = p.openingHours }
                if unique[existingIdx].mustTry == nil { unique[existingIdx].mustTry = p.mustTry }
                if unique[existingIdx].localSummary == nil { unique[existingIdx].localSummary = p.localSummary }
                if unique[existingIdx].imageURL == nil { unique[existingIdx].imageURL = p.imageURL }
            } else {
                unique.append(p)
            }
        }

        return unique.sorted {
            $0.clLocation.distance(from: origin) < $1.clLocation.distance(from: origin)
        }
    }

    private func inferRolesFromTypes(types: [String], name: String) -> [ActivityRole] {
        let t = Set(types)
        if t.contains("cafe") || t.contains("coffee_shop") { return [.coffee, .relax] }
        if t.contains("museum") || t.contains("art_gallery") { return [.cultureExplore, .scenicPhoto] }
        if t.contains("park") { return [.scenicPhoto, .nightWalk, .relax] }
        if t.contains("shopping_mall") || t.contains("movie_theater") { return [.entertainment, .relax] }
        if t.contains("tourist_attraction") { return [.cultureExplore, .scenicPhoto] }
        return [.mealMorning, .mealNoon, .mealEvening]
    }

    private func normalize(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func saveToDiskCache(_ places: [VerifiedPlace]) {
        var existing = (try? JSONDecoder().decode([VerifiedPlace].self, from: Data(contentsOf: diskCacheURL))) ?? []
        let incomingIDs = Set(places.map(\.id))
        existing.removeAll { incomingIDs.contains($0.id) }
        let merged = Array((places + existing).prefix(350))
        if let data = try? JSONEncoder().encode(merged) {
            try? data.write(to: diskCacheURL, options: .atomic)
        }
    }

    private func loadDiskCachedPlacesNear(center: CLLocationCoordinate2D, radiusMeters: Double) -> [VerifiedPlace] {
        guard let data = try? Data(contentsOf: diskCacheURL),
              let all = try? JSONDecoder().decode([VerifiedPlace].self, from: data) else {
            return []
        }
        let origin = CLLocation(latitude: center.latitude, longitude: center.longitude)
        return all.filter { $0.clLocation.distance(from: origin) <= radiusMeters }
    }
}

// MARK: - Routing Service (Sắp xếp lộ trình hợp lý, tính khoảng cách & thời gian di chuyển) (3E)

enum RoutingService {
    struct RouteLeg {
        let distanceKm: Double
        let travelMinutes: Int
    }

    static func computeLeg(
        from: CLLocationCoordinate2D,
        to: CLLocationCoordinate2D,
        transport: TransportMode
    ) async -> RouteLeg {
        let straightMeters = CLLocation(latitude: from.latitude, longitude: from.longitude)
            .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))
        if straightMeters < 40 {
            return RouteLeg(distanceKm: 0.05, travelMinutes: 2)
        }

        let req = MKDirections.Request()
        req.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        req.destination = MKMapItem(placemark: MKPlacemark(coordinate: to))
        req.transportType = switch transport {
        case .walking: .walking
        case .transit: .transit
        case .car, .motorbike: .automobile
        }

        if let eta = try? await MKDirections(request: req).calculateETA(), eta.distance > 0 {
            let km = max(0.1, (eta.distance / 1000 * 10).rounded() / 10)
            var mins = Int(ceil(eta.expectedTravelTime / 60))
            if transport == .motorbike {
                // Xe máy nội đô Việt Nam thường linh hoạt hơn ô tô ~15%
                mins = max(3, Int(ceil(Double(mins) * 0.86)))
            }
            return RouteLeg(distanceKm: km, travelMinutes: max(2, mins))
        }

        // Dự phòng ngoại tuyến theo hệ số đường phố đô thị 1.28x
        let roadKm = max(0.1, ((straightMeters / 1000) * 1.28 * 10).rounded() / 10)
        let mins = max(3, Int(ceil((roadKm / transport.averageSpeedKmh) * 60)) + 2)
        return RouteLeg(distanceKm: roadKm, travelMinutes: mins)
    }

    /// Cập nhật lại toàn bộ khoảng cách, thời gian di chuyển và mốc giờ liên hoàn cho các điểm trong lịch trình
    static func recalculateTimelineAndLegs(
        items: [ItineraryItem],
        origin: CLLocationCoordinate2D,
        scheduledDate: Date,
        transport: TransportMode
    ) async -> [ItineraryItem] {
        guard !items.isEmpty else { return [] }
        let calendar = Calendar.current
        var updated: [ItineraryItem] = []
        var previousCoord = origin

        for period in DayPeriod.allCases {
            var periodItems = items.filter { $0.period == period }
            guard !periodItems.isEmpty else { continue }

            // Tối ưu thứ tự địa lý nhẹ cho các điểm không phải bữa chính cố định
            if periodItems.count > 2 {
                let first = periodItems.removeFirst()
                var ordered = [first]
                var anchor = first.place.coordinate
                while !periodItems.isEmpty {
                    let idx = periodItems.indices.min { a, b in
                        distance(anchor, periodItems[a].place.coordinate) < distance(anchor, periodItems[b].place.coordinate)
                    } ?? 0
                    let nxt = periodItems.remove(at: idx)
                    ordered.append(nxt)
                    anchor = nxt.place.coordinate
                }
                periodItems = ordered
            }

            var cursor = calendar.date(
                bySettingHour: period.defaultStartHour,
                minute: 0,
                second: 0,
                of: scheduledDate
            ) ?? scheduledDate

            if let prevEnd = updated.last?.endTime, cursor < prevEnd {
                cursor = prevEnd.addingTimeInterval(15 * 60)
            }

            for var item in periodItems {
                let leg = await computeLeg(from: previousCoord, to: item.place.coordinate, transport: transport)
                item.distanceFromPreviousKm = leg.distanceKm
                item.travelMinutesFromPrevious = leg.travelMinutes
                let arrival = cursor.addingTimeInterval(Double(leg.travelMinutes) * 60)
                let dur = max(30, min(180, item.durationMinutes))
                item.startTime = arrival
                item.endTime = arrival.addingTimeInterval(Double(dur) * 60)
                cursor = item.endTime.addingTimeInterval(10 * 60)
                previousCoord = item.place.coordinate
                updated.append(item)
            }
        }
        return updated
    }

    private static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }
}
