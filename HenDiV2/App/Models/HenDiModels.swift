import CoreLocation
import Foundation

// MARK: - Khu vực & Bán kính (3A)

enum SearchRadius: Int, CaseIterable, Codable, Identifiable {
    case km3 = 3
    case km5 = 5
    case km10 = 10
    case km20 = 20

    var id: Int { rawValue }
    var title: String { "\(rawValue) km" }
    var meters: Double { Double(rawValue) * 1_000 }
}

struct DistrictOption: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct ProvinceOption: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
    let districts: [DistrictOption]

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

enum AreaMode: String, Codable, CaseIterable, Identifiable {
    case currentGPS = "Vị trí hiện tại"
    case manualArea = "Chọn khu vực"

    var id: String { rawValue }
}

// MARK: - Cá nhân hóa (3B)

enum BudgetTier: String, CaseIterable, Codable, Identifiable {
    case under100k = "under_100k"
    case from100To200k = "100_200k"
    case from200To500k = "200_500k"
    case from500kTo1M = "500k_1m"
    case over1M = "over_1m"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .under100k: "Dưới 100.000đ"
        case .from100To200k: "100.000–200.000đ"
        case .from200To500k: "200.000–500.000đ"
        case .from500kTo1M: "500.000–1.000.000đ"
        case .over1M: "Trên 1.000.000đ"
        }
    }

    var shortTitle: String {
        switch self {
        case .under100k: "< 100k"
        case .from100To200k: "100–200k"
        case .from200To500k: "200–500k"
        case .from500kTo1M: "500k–1tr"
        case .over1M: "> 1 triệu"
        }
    }

    /// Tổng ngân sách mục tiêu/người cho cả ngày (VND)
    var targetPerPersonVND: Int {
        switch self {
        case .under100k: 90_000
        case .from100To200k: 175_000
        case .from200To500k: 380_000
        case .from500kTo1M: 750_000
        case .over1M: 1_450_000
        }
    }

    var maxPerPersonVND: Int {
        switch self {
        case .under100k: 100_000
        case .from100To200k: 200_000
        case .from200To500k: 500_000
        case .from500kTo1M: 1_000_000
        case .over1M: 2_500_000
        }
    }

    var steppedDown: BudgetTier {
        switch self {
        case .under100k: .under100k
        case .from100To200k: .under100k
        case .from200To500k: .from100To200k
        case .from500kTo1M: .from200To500k
        case .over1M: .from500kTo1M
        }
    }
}

enum CompanionType: String, CaseIterable, Codable, Identifiable {
    case solo = "solo"
    case couple = "couple"
    case friends = "friends"
    case family = "family"
    case largeGroup = "group"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .solo: "Một mình"
        case .couple: "Người yêu"
        case .friends: "Bạn bè"
        case .family: "Gia đình"
        case .largeGroup: "Nhóm đông người"
        }
    }

    var icon: String {
        switch self {
        case .solo: "person.fill"
        case .couple: "heart.fill"
        case .friends: "person.2.fill"
        case .family: "figure.2.and.child.holdinghands"
        case .largeGroup: "person.3.fill"
        }
    }

    var defaultHeadcount: Int {
        switch self {
        case .solo: 1
        case .couple: 2
        case .friends: 4
        case .family: 4
        case .largeGroup: 8
        }
    }

    var promptHint: String {
        switch self {
        case .solo: "yên tĩnh, tự nhiên, an toàn, dễ ngồi một mình"
        case .couple: "lãng mạn, tinh tế, có góc trò chuyện và chụp ảnh đẹp"
        case .friends: "vui vẻ, năng động, nhiều trải nghiệm chung"
        case .family: "thoáng đãng, dễ di chuyển, phù hợp nhiều lứa tuổi"
        case .largeGroup: "không gian rộng, dễ ngồi đông người, món dễ chia sẻ"
        }
    }
}

enum InterestTag: String, CaseIterable, Codable, Identifiable, Hashable {
    case food = "food"
    case coffee = "coffee"
    case chillView = "chill_view"
    case photo = "photo"
    case entertainment = "entertainment"
    case exploreNew = "explore_new"
    case walk = "walk"
    case outdoor = "outdoor"
    case shopping = "shopping"
    case culture = "culture"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: "Ăn uống"
        case .coffee: "Cà phê"
        case .chillView: "Chill và ngắm cảnh"
        case .photo: "Chụp ảnh"
        case .entertainment: "Vui chơi giải trí"
        case .exploreNew: "Khám phá địa điểm mới"
        case .walk: "Đi dạo"
        case .outdoor: "Hoạt động ngoài trời"
        case .shopping: "Mua sắm"
        case .culture: "Hoạt động văn hóa"
        }
    }

    var icon: String {
        switch self {
        case .food: "fork.knife"
        case .coffee: "cup.and.saucer.fill"
        case .chillView: "sparkles"
        case .photo: "camera.fill"
        case .entertainment: "gamecontroller.fill"
        case .exploreNew: "safari.fill"
        case .walk: "figure.walk"
        case .outdoor: "sun.max.fill"
        case .shopping: "bag.fill"
        case .culture: "building.columns.fill"
        }
    }

    var emoji: String {
        switch self {
        case .food: "🍜"
        case .coffee: "☕️"
        case .chillView: "🌅"
        case .photo: "📸"
        case .entertainment: "🎡"
        case .exploreNew: "🧭"
        case .walk: "🚶"
        case .outdoor: "🌿"
        case .shopping: "🛍️"
        case .culture: "🏛️"
        }
    }
}

enum TransportMode: String, CaseIterable, Codable, Identifiable {
    case motorbike = "motorbike"
    case car = "car"
    case walking = "walking"
    case transit = "transit"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .motorbike: "Xe máy"
        case .car: "Ô tô"
        case .walking: "Đi bộ"
        case .transit: "Phương tiện công cộng"
        }
    }

    var icon: String {
        switch self {
        case .motorbike: "scooter"
        case .car: "car.fill"
        case .walking: "figure.walk"
        case .transit: "bus.fill"
        }
    }

    var averageSpeedKmh: Double {
        switch self {
        case .motorbike: 24
        case .car: 21
        case .walking: 4.6
        case .transit: 16
        }
    }

    var googleMapsMode: String {
        switch self {
        case .motorbike: "two-wheeler"
        case .car: "driving"
        case .walking: "walking"
        case .transit: "transit"
        }
    }
}

enum MapAppPreference: String, CaseIterable, Codable, Identifiable {
    case googleMaps = "google"
    case appleMaps = "apple"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .googleMaps: "Google Maps (Ưu tiên)"
        case .appleMaps: "Apple Maps"
        }
    }
}

// MARK: - 4 Khung lịch trình cả ngày (3C)

enum DayPeriod: String, CaseIterable, Codable, Identifiable {
    case morning = "morning"
    case noon = "noon"
    case afternoon = "afternoon"
    case evening = "evening"

    var id: String { rawValue }

    var headerTitle: String {
        switch self {
        case .morning: "BUỔI SÁNG"
        case .noon: "BUỔI TRƯA"
        case .afternoon: "BUỔI CHIỀU"
        case .evening: "BUỔI TỐI"
        }
    }

    var shortTitle: String {
        switch self {
        case .morning: "Buổi sáng"
        case .noon: "Buổi trưa"
        case .afternoon: "Buổi chiều"
        case .evening: "Buổi tối"
        }
    }

    var subtitle: String {
        switch self {
        case .morning: "Ăn sáng · Cà phê · Khám phá"
        case .noon: "Ăn trưa · Nghỉ ngơi · Thư giãn"
        case .afternoon: "Tham quan · Vui chơi · Ngắm cảnh & Chụp ảnh"
        case .evening: "Ăn tối · Đi dạo · Giải trí buổi tối"
        }
    }

    var icon: String {
        switch self {
        case .morning: "sunrise.fill"
        case .noon: "sun.max.fill"
        case .afternoon: "camera.aperture"
        case .evening: "moon.stars.fill"
        }
    }

    var defaultStartHour: Int {
        switch self {
        case .morning: 8
        case .noon: 12
        case .afternoon: 15
        case .evening: 18
        }
    }
}

enum ActivityRole: String, CaseIterable, Codable, Identifiable {
    case mealMorning = "meal_morning"
    case coffee = "coffee"
    case cultureExplore = "culture_explore"
    case mealNoon = "meal_noon"
    case relax = "relax"
    case entertainment = "entertainment"
    case scenicPhoto = "scenic_photo"
    case mealEvening = "meal_evening"
    case nightWalk = "night_walk"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mealMorning: "Ăn sáng"
        case .coffee: "Cà phê & Thư giãn"
        case .cultureExplore: "Tham quan & Khám phá"
        case .mealNoon: "Ăn trưa"
        case .relax: "Nghỉ ngơi & Chill"
        case .entertainment: "Vui chơi giải trí"
        case .scenicPhoto: "Ngắm cảnh & Chụp ảnh"
        case .mealEvening: "Ăn tối"
        case .nightWalk: "Đi dạo & Hoạt động tối"
        }
    }

    var emoji: String {
        switch self {
        case .mealMorning: "🍜"
        case .coffee: "☕️"
        case .cultureExplore: "🏛️"
        case .mealNoon: "🍱"
        case .relax: "🌿"
        case .entertainment: "🎡"
        case .scenicPhoto: "📸"
        case .mealEvening: "🍲"
        case .nightWalk: "🌃"
        }
    }

    var defaultDurationMinutes: Int {
        switch self {
        case .mealMorning: 45
        case .coffee: 60
        case .cultureExplore: 75
        case .mealNoon: 60
        case .relax: 55
        case .entertainment: 85
        case .scenicPhoto: 65
        case .mealEvening: 75
        case .nightWalk: 65
        }
    }

    var isOutdoorHeavy: Bool {
        switch self {
        case .scenicPhoto, .nightWalk:
            return true
        default:
            return false
        }
    }

    var isMeal: Bool {
        switch self {
        case .mealMorning, .mealNoon, .mealEvening:
            return true
        default:
            return false
        }
    }

    /// Tỷ trọng ngân sách mặc định trong ngày
    var budgetShare: Double {
        switch self {
        case .mealMorning: 0.13
        case .coffee: 0.12
        case .cultureExplore: 0.08
        case .mealNoon: 0.22
        case .relax: 0.09
        case .entertainment: 0.13
        case .scenicPhoto: 0.03
        case .mealEvening: 0.26
        case .nightWalk: 0.09
        }
    }
}

// MARK: - Nguồn dữ liệu địa điểm thực tế (3D)

enum PlaceSource: String, Codable {
    case googlePlaces = "Google Places"
    case openStreetMap = "OpenStreetMap"
    case appleMaps = "Apple Maps"
    case localVerified = "Hẹn Đi Local Verified"

    var badgeText: String {
        switch self {
        case .googlePlaces: "Đã xác minh · Google Places"
        case .openStreetMap: "Dữ liệu mở · OpenStreetMap"
        case .appleMaps: "Bản đồ hệ thống · Apple Maps"
        case .localVerified: "Địa điểm thực tế lưu cục bộ"
        }
    }
}

struct VerifiedPlace: Identifiable, Codable, Equatable, Hashable {
    let id: String
    var name: String
    var address: String
    var area: String
    var latitude: Double
    var longitude: Double
    var roles: [ActivityRole]
    var source: PlaceSource
    var openingHours: String?
    var phone: String?
    var websiteURL: String?
    var imageURL: String?
    var mustTry: String?
    var localSummary: String?
    var baseCostPerPersonVND: Int?
    var isCostVerified: Bool
    var isIndoorFriendly: Bool
    var fetchedAt: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var clLocation: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }

    var hasValidCoordinate: Bool {
        CLLocationCoordinate2DIsValid(coordinate) &&
        abs(latitude) > 0.001 && abs(longitude) > 0.001
    }

    var verificationStatusLabel: String {
        var missing: [String] = []
        if !isCostVerified { missing.append("chi phí ước tính") }
        if openingHours == nil || openingHours?.isEmpty == true { missing.append("giờ mở cửa chưa xác minh") }
        if missing.isEmpty {
            return "\(source.badgeText) · Đầy đủ thông tin"
        }
        return "\(source.badgeText) · Lưu ý: \(missing.joined(separator: ", "))"
    }
}

// MARK: - Mục hoạt động & Lịch trình hoàn chỉnh (3C, 3F, 3G)

struct ItineraryItem: Identifiable, Codable, Equatable {
    var id: String
    var period: DayPeriod
    var role: ActivityRole
    var place: VerifiedPlace
    var startTime: Date
    var endTime: Date
    var durationMinutes: Int
    var distanceFromPreviousKm: Double
    var travelMinutesFromPrevious: Int
    var estimatedCostTotalVND: Int
    var reason: String
    var isCompleted: Bool = false
}

struct UserPreferences: Codable, Equatable {
    var areaMode: AreaMode = .currentGPS
    var selectedProvinceID: String = "ha-noi"
    var selectedDistrictID: String = "hoan-kiem"
    var customAreaQuery: String = ""
    var radius: SearchRadius = .km5
    var budget: BudgetTier = .from200To500k
    var companion: CompanionType = .couple
    var peopleCount: Int = 2
    var interests: Set<InterestTag> = [.food, .coffee, .chillView, .photo]
    var transport: TransportMode = .motorbike
    var preferredMapApp: MapAppPreference = .googleMaps
    var rainyDayMode: Bool = false
    var departureDate: Date = Date()
    var customNote: String = ""
}

struct ItineraryPlan: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var sloganNote: String
    var createdAt: Date
    var scheduledDate: Date
    var areaTitle: String
    var centerLatitude: Double
    var centerLongitude: Double
    var radiusKm: Int
    var budget: BudgetTier
    var companion: CompanionType
    var peopleCount: Int
    var interests: [InterestTag]
    var transport: TransportMode
    var rainyMode: Bool
    var aiModelUsed: String?
    var usedOfflineFallback: Bool
    var items: [ItineraryItem]
    var isFavorite: Bool = false

    var centerCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: centerLatitude, longitude: centerLongitude)
    }

    var totalEstimatedCostVND: Int {
        items.reduce(0) { $0 + $1.estimatedCostTotalVND }
    }

    var perPersonEstimatedCostVND: Int {
        max(1, peopleCount) == 1
            ? totalEstimatedCostVND
            : totalEstimatedCostVND / max(1, peopleCount)
    }

    var totalDistanceKm: Double {
        items.reduce(0) { $0 + $1.distanceFromPreviousKm }
    }

    var totalTravelMinutes: Int {
        items.reduce(0) { $0 + $1.travelMinutesFromPrevious }
    }

    func items(for period: DayPeriod) -> [ItineraryItem] {
        items.filter { $0.period == period }.sorted { $0.startTime < $1.startTime }
    }
}

enum PlanModificationAction: Equatable {
    case replaceStop(itemID: String)
    case findCloser(itemID: String)
    case reduceCost
    case addFunActivity(period: DayPeriod?)
    case adaptForRain
    case regeneratePeriod(DayPeriod)
    case customPrompt(String)

    var statusDescription: String {
        switch self {
        case .replaceStop: "Đang tìm địa điểm thay thế phù hợp…"
        case .findCloser: "Đang tìm địa điểm gần hơn…"
        case .reduceCost: "Đang tối ưu giảm chi phí lịch trình…"
        case .addFunActivity: "Đang bổ sung hoạt động thú vị…"
        case .adaptForRain: "Đang chuyển các điểm ngoài trời sang không gian trong nhà…"
        case .regeneratePeriod(let p): "Đang làm mới riêng \(p.shortTitle.lowercased())…"
        case .customPrompt: "AI đang điều chỉnh lịch trình theo yêu cầu của bạn…"
        }
    }
}
