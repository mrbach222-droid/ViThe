import ActivityKit
import CoreLocation
import Foundation
import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case preferences
    case itinerary
    case map
    case profile

    var id: String { rawValue }
}

@MainActor
final class HenDiViewModel: ObservableObject {
    @Published var selectedTab: AppTab = .home
    @Published var preferences: UserPreferences
    @Published var activePlan: ItineraryPlan?
    @Published var historyPlans: [ItineraryPlan]
    @Published var favoritePlans: [ItineraryPlan]
    @Published var favoritePlaces: [VerifiedPlace]

    @Published var isGenerating: Bool = false
    @Published var isModifying: Bool = false
    @Published var progressMessage: String = ""
    @Published var bannerNotice: String = ""
    @Published var focusedMapItemID: String?
    @Published var liveActivity: Activity<HenDiActivityAttributes>?
    @Published var liveActivityStatus: String = ""

    let locationService = LocationService()
    private var cachedCandidates: [VerifiedPlace] = []

    init() {
        let loaded = StorageService.load()
        self.preferences = loaded.preferences
        self.activePlan = loaded.activePlan
        self.historyPlans = loaded.historyPlans
        self.favoritePlans = loaded.favoritePlans
        self.favoritePlaces = loaded.favoritePlaces
        self.liveActivity = Activity<HenDiActivityAttributes>.activities.first
    }

    var currentStateSnapshot: HenDiPersistentState {
        HenDiPersistentState(
            preferences: preferences,
            activePlan: activePlan,
            historyPlans: historyPlans,
            favoritePlans: favoritePlans,
            favoritePlaces: favoritePlaces
        )
    }

    func saveState() {
        StorageService.save(currentStateSnapshot)
    }

    func restoreState(_ newState: HenDiPersistentState) {
        preferences = newState.preferences
        activePlan = newState.activePlan
        historyPlans = newState.historyPlans
        favoritePlans = newState.favoritePlans
        favoritePlaces = newState.favoritePlaces
        saveState()
        bannerNotice = "Đã khôi phục dữ liệu lịch trình & yêu thích."
    }

    // MARK: - Vùng tìm kiếm hiển thị

    var currentAreaSummaryTitle: String {
        switch preferences.areaMode {
        case .currentGPS:
            if !locationService.detectedAreaLabel.isEmpty {
                return "\(locationService.detectedAreaLabel) · \(preferences.radius.title)"
            }
            if locationService.currentLocation != nil {
                return "Quanh vị trí hiện tại · \(preferences.radius.title)"
            }
            return "Vị trí GPS (tự động) · \(preferences.radius.title)"
        case .manualArea:
            let p = VietnamRegionCatalog.province(id: preferences.selectedProvinceID)
            let d = VietnamRegionCatalog.district(
                provinceID: preferences.selectedProvinceID,
                districtID: preferences.selectedDistrictID
            )
            let custom = preferences.customAreaQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = custom.isEmpty ? "\(d.name), \(p.name)" : "\(custom), \(p.name)"
            return "\(label) · \(preferences.radius.title)"
        }
    }

    func setCompanion(_ companion: CompanionType) {
        preferences.companion = companion
        preferences.peopleCount = companion.defaultHeadcount
        saveState()
    }

    func toggleInterest(_ tag: InterestTag) {
        if preferences.interests.contains(tag) {
            if preferences.interests.count > 1 {
                preferences.interests.remove(tag)
            }
        } else {
            preferences.interests.insert(tag)
        }
        saveState()
    }

    func selectProvince(_ provinceID: String) {
        preferences.selectedProvinceID = provinceID
        let p = VietnamRegionCatalog.province(id: provinceID)
        if !p.districts.contains(where: { $0.id == preferences.selectedDistrictID }),
           let first = p.districts.first {
            preferences.selectedDistrictID = first.id
        }
        saveState()
    }

    // MARK: - Luồng cốt lõi: HẸN ĐI NGAY (Section 2 & 3C)

    func generateFullDayItinerary() async {
        guard !isGenerating else { return }
        isGenerating = true
        bannerNotice = ""
        progressMessage = preferences.areaMode == .currentGPS
            ? "Đang xác định khu vực GPS của bạn…"
            : "Đang định vị khu vực đã chọn…"

        let resolved = await locationService.resolveSearchCenter(preferences: preferences)

        progressMessage = "Đang thu thập địa điểm thực tế quanh \(resolved.label) (\(preferences.radius.title))…"
        let fetched = await PlacesService.shared.fetchCandidatePool(
            center: resolved.coordinate,
            areaLabel: resolved.label,
            radius: preferences.radius,
            interests: preferences.interests,
            rainyMode: preferences.rainyDayMode
        )
        cachedCandidates = fetched.places

        progressMessage = GeminiKey.hasKey
            ? "AI Gemini đang thiết kế lịch trình 4 buổi tối ưu…"
            : "Đang sắp xếp lịch trình 4 buổi và tính lộ trình…"

        var plan = await ItineraryPlannerEngine.buildFullDayPlan(
            candidates: fetched.places,
            center: resolved.coordinate,
            areaTitle: resolved.label,
            preferences: preferences,
            usedOfflinePlaces: fetched.usedOfflineFallback
        )

        if resolved.usedFallbackArea && preferences.areaMode == .currentGPS {
            bannerNotice = "Chưa bật/lấy được GPS nên ứng dụng dùng tạm khu vực \(resolved.label). Bạn có thể đổi khu vực bất cứ lúc nào."
        } else if let model = plan.aiModelUsed {
            bannerNotice = "✨ Lịch trình được tạo bởi \(model) dựa trên \(fetched.places.count) địa điểm thực tế."
        } else if fetched.usedOfflineFallback {
            bannerNotice = "Đang dùng dữ liệu địa điểm xác thực lưu cục bộ (chế độ ngoại tuyến / mạng yếu)."
        } else {
            bannerNotice = "Đã lập lịch từ \(fetched.places.count) địa điểm thực tế trong bán kính \(preferences.radius.title)."
        }

        if favoritePlans.contains(where: { $0.id == plan.id }) {
            plan.isFavorite = true
        }

        activePlan = plan
        upsertHistory(plan)
        saveState()
        if liveActivity == nil {
            startLiveActivity()
        } else {
            syncLiveActivityIfRunning()
        }

        isGenerating = false
        progressMessage = ""
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            selectedTab = .itinerary
        }
    }

    // MARK: - AI Tương tác chỉnh sửa từng phần lịch trình (Section 3F)

    func modifyActivePlan(_ action: PlanModificationAction) async {
        guard let current = activePlan, !isModifying, !isGenerating else { return }
        isModifying = true
        progressMessage = action.statusDescription

        if cachedCandidates.count < 8 {
            let radius = SearchRadius(rawValue: current.radiusKm) ?? preferences.radius
            let fetched = await PlacesService.shared.fetchCandidatePool(
                center: current.centerCoordinate,
                areaLabel: current.areaTitle,
                radius: radius,
                interests: Set(current.interests),
                rainyMode: current.rainyMode
            )
            cachedCandidates = fetched.places
        }

        let result = await ItineraryPlannerEngine.modifyPlan(
            current,
            action: action,
            candidatePool: cachedCandidates,
            preferences: preferences
        )

        activePlan = result.updatedPlan
        upsertHistory(result.updatedPlan)
        if result.updatedPlan.isFavorite,
           let favIdx = favoritePlans.firstIndex(where: { $0.id == result.updatedPlan.id }) {
            favoritePlans[favIdx] = result.updatedPlan
        }
        bannerNotice = result.feedbackMessage
        saveState()
        syncLiveActivityIfRunning()

        isModifying = false
        progressMessage = ""
    }

    // MARK: - Quản lý Lịch trình, Lịch sử & Yêu thích (Section 3G)

    private func upsertHistory(_ plan: ItineraryPlan) {
        historyPlans.removeAll { $0.id == plan.id }
        historyPlans.insert(plan, at: 0)
        if historyPlans.count > 40 {
            historyPlans = Array(historyPlans.prefix(40))
        }
    }

    func toggleFavoriteActivePlan() {
        guard var plan = activePlan else { return }
        plan.isFavorite.toggle()
        activePlan = plan
        if plan.isFavorite {
            favoritePlans.removeAll { $0.id == plan.id }
            favoritePlans.insert(plan, at: 0)
            bannerNotice = "❤️ Đã lưu vào Lịch trình yêu thích."
        } else {
            favoritePlans.removeAll { $0.id == plan.id }
            bannerNotice = "Đã bỏ khỏi Lịch trình yêu thích."
        }
        upsertHistory(plan)
        saveState()
    }

    func openPlan(_ plan: ItineraryPlan) {
        var copy = plan
        copy.isFavorite = favoritePlans.contains { $0.id == plan.id }
        activePlan = copy
        cachedCandidates = []
        saveState()
        selectedTab = .itinerary
    }

    func deleteHistoryPlan(id: String) {
        historyPlans.removeAll { $0.id == id }
        if activePlan?.id == id {
            activePlan = historyPlans.first ?? favoritePlans.first
        }
        saveState()
    }

    func removeFavoritePlan(id: String) {
        favoritePlans.removeAll { $0.id == id }
        if activePlan?.id == id {
            activePlan?.isFavorite = false
        }
        if let hIdx = historyPlans.firstIndex(where: { $0.id == id }) {
            historyPlans[hIdx].isFavorite = false
        }
        saveState()
    }

    func isPlaceFavorited(_ place: VerifiedPlace) -> Bool {
        favoritePlaces.contains { $0.id == place.id }
    }

    func toggleFavoritePlace(_ place: VerifiedPlace) {
        if let idx = favoritePlaces.firstIndex(where: { $0.id == place.id }) {
            favoritePlaces.remove(at: idx)
        } else {
            favoritePlaces.insert(place, at: 0)
        }
        saveState()
    }

    func toggleItemCompleted(_ itemID: String) {
        guard var plan = activePlan,
              let idx = plan.items.firstIndex(where: { $0.id == itemID }) else { return }
        plan.items[idx].isCompleted.toggle()
        activePlan = plan
        upsertHistory(plan)
        if plan.isFavorite, let fIdx = favoritePlans.firstIndex(where: { $0.id == plan.id }) {
            favoritePlans[fIdx] = plan
        }
        saveState()
        syncLiveActivityIfRunning()
    }

    // MARK: - Bản đồ & Chỉ đường (Section 3E)

    func focusStopOnMap(_ item: ItineraryItem) {
        focusedMapItemID = item.id
        selectedTab = .map
    }

    func navigateToPlace(_ place: VerifiedPlace, overrideApp: MapAppPreference? = nil) {
        let origin = locationService.currentLocation?.coordinate
        let transport = activePlan?.transport ?? preferences.transport
        MapNavigator.openDirections(
            to: place,
            from: origin,
            transport: transport,
            prefer: overrideApp ?? preferences.preferredMapApp
        )
    }

    func navigateFullPlanInGoogleMaps() {
        guard let plan = activePlan, !plan.items.isEmpty else { return }
        let origin = locationService.currentLocation?.coordinate
        MapNavigator.openFullRouteInGoogleMaps(
            stops: plan.items.map(\.place),
            origin: origin,
            transport: plan.transport
        )
    }

    // MARK: - Live Activity (Dynamic Island & Lock Screen kế thừa ổn định)

    func startLiveActivity() {
        guard let plan = activePlan, !plan.items.isEmpty else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            liveActivityStatus = "Live Activity đang tắt trong Cài đặt iPhone."
            return
        }
        let subset = Array(plan.items.prefix(8))
        guard let first = subset.first, let last = subset.last else { return }
        let stops = subset.map { item in
            HenDiActivityAttributes.Stop(
                emoji: item.role.emoji,
                name: item.place.name,
                address: item.place.address,
                latitude: item.place.latitude,
                longitude: item.place.longitude,
                startAt: item.startTime,
                endAt: item.endTime,
                durationMinutes: item.durationMinutes,
                fallbackTravelMinutesToNext: item.travelMinutesFromPrevious
            )
        }
        let attrs = HenDiActivityAttributes(
            appointmentID: plan.id,
            planID: "v2",
            title: plan.title,
            startAt: first.startTime,
            endAt: last.endTime,
            stops: stops
        )
        do {
            liveActivity = try Activity.request(
                attributes: attrs,
                content: buildActivityContent(plan: plan, attributes: attrs),
                pushType: nil
            )
            liveActivityStatus = "Đã bật Live Activity trên Màn hình khóa & Dynamic Island."
        } catch {
            liveActivityStatus = error.localizedDescription
        }
    }

    func stopLiveActivity() {
        guard let liveActivity else { return }
        Task {
            await liveActivity.end(nil, dismissalPolicy: .immediate)
            self.liveActivity = nil
            self.liveActivityStatus = "Đã tắt Live Activity."
        }
    }

    private func buildActivityContent(
        plan: ItineraryPlan,
        attributes: HenDiActivityAttributes
    ) -> ActivityContent<HenDiActivityAttributes.ContentState> {
        let subset = Array(plan.items.prefix(attributes.stops.count))
        let arrived = subset.indices.filter { subset[$0].isCompleted }
        let current = subset.indices.first { !subset[$0].isCompleted } ?? max(0, subset.count - 1)
        let legMins = subset.map(\.travelMinutesFromPrevious)
        let state = HenDiActivityAttributes.ContentState(
            currentIndex: current,
            updatedAt: Date(),
            phase: subset.indices.contains(current) && subset[current].isCompleted ? "arrived" : "travel",
            actualArrivalAt: nil,
            etaMinutes: subset.indices.contains(current) ? subset[current].travelMinutesFromPrevious : nil,
            distanceKm: subset.indices.contains(current) ? subset[current].distanceFromPreviousKm : nil,
            projectedStartTimes: subset.map(\.startTime),
            arrivedIndices: arrived,
            legTravelMinutes: legMins
        )
        return ActivityContent(state: state, staleDate: attributes.endAt)
    }

    private func syncLiveActivityIfRunning() {
        guard let liveActivity, let plan = activePlan else { return }
        let content = buildActivityContent(plan: plan, attributes: liveActivity.attributes)
        Task { await liveActivity.update(content) }
    }
}
