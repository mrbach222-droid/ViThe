import ActivityKit
import CoreLocation
import Foundation
import MapKit

final class SmartPlanLocationManager: NSObject, CLLocationManagerDelegate {
    static let shared = SmartPlanLocationManager()

    private struct PersistedState: Codable {
        var appointmentID: String
        var planID: String
        var currentIndex: Int
        var phase: String
        var actualArrivalAt: Date?
        var projectedStartTimes: [Date]
        var arrivedIndices: [Int]
        var legTravelMinutes: [Int]
    }

    private struct ETAResult {
        var minutes: Int
        var distanceKm: Double
        var arrivalDate: Date
    }

    private struct CoordinateValue: Codable {
        var latitude: Double
        var longitude: Double
        var coordinate: CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
    }

    private let manager = CLLocationManager()
    private let fm = FileManager.default
    private var activeAttributes: HenDiActivityAttributes?
    private var smartState: PersistedState?
    private var coordinateCache: [String: CoordinateValue] = [:]
    private var arrivalHits = 0
    private var didRequestAlways = false
    private var etaInFlight = false
    private var lastETAAt: Date?
    private var lastETALocation: CLLocation?
    private var lastLocation: CLLocation?

    private var directory: URL {
        fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HenDi", isDirectory: true)
    }

    private var stateURL: URL { directory.appendingPathComponent("smart_arrival_state.json") }
    private var coordinateCacheURL: URL { directory.appendingPathComponent("smart_coordinate_cache.json") }

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 120
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        loadCoordinateCache()
    }

    func activate(attributes: HenDiActivityAttributes) {
        activeAttributes = attributes

        if let restored = loadState(),
           restored.appointmentID == attributes.appointmentID,
           restored.planID == attributes.planID {
            smartState = restored
        } else {
            smartState = PersistedState(
                appointmentID: attributes.appointmentID,
                planID: attributes.planID,
                currentIndex: 0,
                phase: "approaching",
                actualArrivalAt: nil,
                projectedStartTimes: attributes.stops.map(\.startAt),
                arrivedIndices: [],
                legTravelMinutes: fallbackLegTravelMinutes(attributes)
            )
            persistState()
        }

        requestNeededAuthorization()
        startTrackingIfAllowed()
        monitorCurrentStop()
        requestFreshLocation()
        publish()
    }

    func resume(attributes: HenDiActivityAttributes) {
        activate(attributes: attributes)
    }

    func stop(planID: String) {
        guard activeAttributes?.planID == planID else { return }
        stopTracking(clearState: true)
    }

    func stopAll() {
        stopTracking(clearState: true)
    }

    private func requestNeededAuthorization() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            if !didRequestAlways {
                didRequestAlways = true
                manager.requestAlwaysAuthorization()
            }
        default:
            break
        }
    }

    private func startTrackingIfAllowed() {
        switch manager.authorizationStatus {
        case .authorizedAlways:
            manager.allowsBackgroundLocationUpdates = true
            manager.pausesLocationUpdatesAutomatically = false
            manager.startUpdatingLocation()
            manager.startMonitoringSignificantLocationChanges()
        case .authorizedWhenInUse:
            manager.allowsBackgroundLocationUpdates = false
            manager.pausesLocationUpdatesAutomatically = false
            manager.startUpdatingLocation()
            NotificationCenter.default.post(
                name: Notification.Name("HenDiNeedsAlwaysLocation"),
                object: nil
            )
        default:
            break
        }
    }

    private func stopTracking(clearState: Bool) {
        manager.stopUpdatingLocation()
        manager.stopMonitoringSignificantLocationChanges()
        for region in manager.monitoredRegions {
            manager.stopMonitoring(for: region)
        }
        activeAttributes = nil
        smartState = nil
        arrivalHits = 0
        etaInFlight = false
        lastETAAt = nil
        lastETALocation = nil
        lastLocation = nil
        if clearState {
            try? fm.removeItem(at: stateURL)
        }
    }

    private func requestFreshLocation() {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        default:
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse:
            startTrackingIfAllowed()
            if !didRequestAlways {
                didRequestAlways = true
                manager.requestAlwaysAuthorization()
            }
        case .authorizedAlways:
            startTrackingIfAllowed()
            monitorCurrentStop()
            requestFreshLocation()
        case .denied, .restricted:
            publish()
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        lastLocation = location
        handle(location)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if (error as? CLError)?.code == .locationUnknown { return }
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        guard smartState?.phase == "approaching" else { return }
        Task {
            await markArrived(at: Date())
        }
    }

    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        guard var state = smartState,
              let attrs = activeAttributes,
              state.phase == "arrived",
              state.currentIndex < attrs.stops.count - 1 else { return }

        state.currentIndex += 1
        state.phase = "approaching"
        state.actualArrivalAt = nil
        smartState = state
        arrivalHits = 0
        persistState()
        publish()
        monitorCurrentStop()
        requestFreshLocation()
    }

    private func handle(_ location: CLLocation) {
        guard let attrs = activeAttributes,
              var state = smartState,
              state.currentIndex >= 0,
              state.currentIndex < attrs.stops.count else { return }

        let index = state.currentIndex
        let stop = attrs.stops[index]

        Task {
            guard let target = await resolveCoordinate(stop: stop) else {
                await MainActor.run { self.publish() }
                return
            }

            let targetLocation = CLLocation(latitude: target.latitude, longitude: target.longitude)
            let straightDistance = location.distance(from: targetLocation)
            let km = straightDistance / 1000.0

            await MainActor.run {
                if straightDistance < 500 {
                    self.manager.desiredAccuracy = kCLLocationAccuracyBest
                    self.manager.distanceFilter = 25
                } else {
                    self.manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
                    self.manager.distanceFilter = 120
                }
            }

            if state.phase == "approaching" {
                let accurateEnough = location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= 100
                let slowEnough = location.speed < 0 || location.speed <= 6.0

                if straightDistance <= 45 && location.horizontalAccuracy <= 140 {
                    await markArrived(at: location.timestamp)
                    return
                }

                if straightDistance <= 105 && accurateEnough && slowEnough {
                    arrivalHits += 1
                } else if straightDistance > 135 {
                    arrivalHits = 0
                }

                if arrivalHits >= 2 {
                    await markArrived(at: location.timestamp)
                    return
                }

                await updateETAIfNeeded(
                    from: location,
                    to: target,
                    currentDistanceKm: km,
                    force: straightDistance < 600
                )
            } else if state.phase == "arrived" {
                if straightDistance > 190 {
                    if index < attrs.stops.count - 1 {
                        await MainActor.run {
                            guard var latest = self.smartState else { return }
                            latest.currentIndex += 1
                            latest.phase = "approaching"
                            latest.actualArrivalAt = nil
                            self.smartState = latest
                            self.arrivalHits = 0
                            self.persistState()
                            self.publish()
                            self.monitorCurrentStop()
                            self.requestFreshLocation()
                        }
                    } else {
                        await finishActivity()
                    }
                } else {
                    await MainActor.run {
                        self.publish(distanceKm: km)
                    }
                }
            }
        }
    }

    private func updateETAIfNeeded(
        from location: CLLocation,
        to target: CLLocationCoordinate2D,
        currentDistanceKm: Double,
        force: Bool
    ) async {
        guard !etaInFlight else { return }

        let now = Date()
        let elapsed = lastETAAt.map { now.timeIntervalSince($0) } ?? .infinity
        let moved = lastETALocation.map { location.distance(from: $0) } ?? .infinity
        guard force || elapsed >= 90 || moved >= 180 else {
            await MainActor.run { self.publish(distanceKm: currentDistanceKm) }
            return
        }

        etaInFlight = true
        defer { etaInFlight = false }

        guard let result = await calculateETA(from: location.coordinate, to: target, departure: now) else {
            await MainActor.run { self.publish(distanceKm: currentDistanceKm) }
            return
        }

        lastETAAt = now
        lastETALocation = location

        await MainActor.run {
            guard var state = self.smartState,
                  let attrs = self.activeAttributes else { return }

            if state.currentIndex < state.projectedStartTimes.count {
                state.projectedStartTimes[state.currentIndex] = result.arrivalDate
            }

            // Sau khi đã neo Plan bằng lần đến thực tế đầu tiên, ETA đang chạy
            // sẽ tiếp tục đẩy các mốc phía sau cho sát giao thông hiện tại.
            if !state.arrivedIndices.isEmpty {
                self.shiftFutureTimes(
                    state: &state,
                    attrs: attrs,
                    fromIndex: state.currentIndex,
                    currentStart: result.arrivalDate
                )
            }

            self.smartState = state
            self.persistState()
            self.publish(etaMinutes: result.minutes, distanceKm: result.distanceKm)
        }
    }

    private func markArrived(at arrival: Date) async {
        guard var state = smartState,
              let attrs = activeAttributes,
              state.currentIndex < attrs.stops.count else { return }

        let index = state.currentIndex
        state.phase = "arrived"
        state.actualArrivalAt = arrival
        if !state.arrivedIndices.contains(index) {
            state.arrivedIndices.append(index)
            state.arrivedIndices.sort()
        }

        if state.projectedStartTimes.indices.contains(index) {
            state.projectedStartTimes[index] = arrival
        }

        // Nếu đây không phải điểm đầu, quy đổi chênh lệch thực tế thành
        // thời gian di chuyển của chặng vừa hoàn thành.
        if index > 0,
           state.projectedStartTimes.indices.contains(index - 1),
           state.legTravelMinutes.indices.contains(index - 1) {
            let prevStart = state.projectedStartTimes[index - 1]
            let prevDeparture = prevStart.addingTimeInterval(
                TimeInterval(attrs.stops[index - 1].durationMinutes * 60)
            )
            state.legTravelMinutes[index - 1] = max(
                0,
                Int(ceil(arrival.timeIntervalSince(prevDeparture) / 60))
            )
        }

        smartState = state
        arrivalHits = 0
        persistState()
        publish(etaMinutes: nil, distanceKm: 0)

        await rebaseFutureTimes(from: index, actualArrival: arrival)
        monitorCurrentStop()
    }

    private func rebaseFutureTimes(from index: Int, actualArrival: Date) async {
        guard var state = smartState,
              let attrs = activeAttributes,
              attrs.stops.indices.contains(index) else { return }

        var departure = actualArrival.addingTimeInterval(
            TimeInterval(attrs.stops[index].durationMinutes * 60)
        )

        if index < attrs.stops.count - 1 {
            for leg in index..<(attrs.stops.count - 1) {
                let fromStop = attrs.stops[leg]
                let toStop = attrs.stops[leg + 1]

                var travelMinutes = state.legTravelMinutes.indices.contains(leg)
                    ? state.legTravelMinutes[leg]
                    : fallbackTravelMinutes(from: fromStop, to: toStop)

                if let from = await resolveCoordinate(stop: fromStop),
                   let to = await resolveCoordinate(stop: toStop),
                   let eta = await calculateETA(from: from, to: to, departure: departure) {
                    travelMinutes = max(1, eta.minutes)
                }

                if state.legTravelMinutes.indices.contains(leg) {
                    state.legTravelMinutes[leg] = travelMinutes
                }

                let nextStart = departure.addingTimeInterval(TimeInterval(travelMinutes * 60))
                if state.projectedStartTimes.indices.contains(leg + 1) {
                    state.projectedStartTimes[leg + 1] = nextStart
                }
                departure = nextStart.addingTimeInterval(
                    TimeInterval(toStop.durationMinutes * 60)
                )
            }
        }

        smartState = state
        persistState()
        persistScheduleIntoAppState()
        publish()
    }

    private func shiftFutureTimes(
        state: inout PersistedState,
        attrs: HenDiActivityAttributes,
        fromIndex index: Int,
        currentStart: Date
    ) {
        guard attrs.stops.indices.contains(index) else { return }
        if state.projectedStartTimes.indices.contains(index) {
            state.projectedStartTimes[index] = currentStart
        }

        var departure = currentStart.addingTimeInterval(
            TimeInterval(attrs.stops[index].durationMinutes * 60)
        )

        if index < attrs.stops.count - 1 {
            for leg in index..<(attrs.stops.count - 1) {
                let mins = state.legTravelMinutes.indices.contains(leg)
                    ? state.legTravelMinutes[leg]
                    : fallbackTravelMinutes(from: attrs.stops[leg], to: attrs.stops[leg + 1])
                let nextStart = departure.addingTimeInterval(TimeInterval(mins * 60))
                if state.projectedStartTimes.indices.contains(leg + 1) {
                    state.projectedStartTimes[leg + 1] = nextStart
                }
                departure = nextStart.addingTimeInterval(
                    TimeInterval(attrs.stops[leg + 1].durationMinutes * 60)
                )
            }
        }
    }

    private func publish(etaMinutes: Int? = nil, distanceKm: Double? = nil) {
        guard let attrs = activeAttributes,
              let state = smartState else { return }

        let contentState = HenDiActivityAttributes.ContentState(
            currentIndex: state.currentIndex,
            updatedAt: Date(),
            phase: state.phase,
            actualArrivalAt: state.actualArrivalAt,
            etaMinutes: etaMinutes,
            distanceKm: distanceKm,
            projectedStartTimes: state.projectedStartTimes,
            arrivedIndices: state.arrivedIndices,
            legTravelMinutes: state.legTravelMinutes
        )

        Task {
            for activity in Activity<HenDiActivityAttributes>.activities
            where activity.attributes.appointmentID == attrs.appointmentID {
                await activity.update(ActivityContent(state: contentState, staleDate: nil))
            }
        }
    }

    private func finishActivity() async {
        guard let attrs = activeAttributes else { return }
        for activity in Activity<HenDiActivityAttributes>.activities
        where activity.attributes.appointmentID == attrs.appointmentID {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        await MainActor.run {
            self.stopTracking(clearState: true)
        }
    }

    private func monitorCurrentStop() {
        guard let attrs = activeAttributes,
              let state = smartState,
              attrs.stops.indices.contains(state.currentIndex) else { return }

        for region in manager.monitoredRegions {
            manager.stopMonitoring(for: region)
        }

        let stop = attrs.stops[state.currentIndex]
        Task {
            guard let coordinate = await resolveCoordinate(stop: stop) else { return }
            await MainActor.run {
                let maximum = self.manager.maximumRegionMonitoringDistance
                let radius = maximum > 0 ? min(120.0, maximum) : 120.0
                let region = CLCircularRegion(
                    center: coordinate,
                    radius: radius,
                    identifier: "hendi.\(attrs.appointmentID).\(state.currentIndex)"
                )
                region.notifyOnEntry = true
                region.notifyOnExit = true
                self.manager.startMonitoring(for: region)
                self.manager.requestState(for: region)
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion) {
        if state == .inside, smartState?.phase == "approaching" {
            Task {
                await markArrived(at: Date())
            }
        }
    }

    private func resolveCoordinate(stop: HenDiActivityAttributes.Stop) async -> CLLocationCoordinate2D? {
        if let lat = stop.latitude, let lon = stop.longitude {
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }

        let key = "v2|" + stop.name + "|" + stop.address
        if let cached = coordinateCache[key] {
            return cached.coordinate
        }

        let geocoder = CLGeocoder()
        let trimmedAddress = stop.address.trimmingCharacters(in: .whitespacesAndNewlines)
        var query = stop.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAddress.isEmpty {
            query += ", " + trimmedAddress
        }
        if !query.lowercased().contains("hà nội") && !query.lowercased().contains("ha noi") {
            query += ", Hà Nội, Việt Nam"
        }

        do {
            let placemarks = try await geocoder.geocodeAddressString(query)
            guard let coordinate = placemarks.first?.location?.coordinate else { return nil }
            coordinateCache[key] = CoordinateValue(latitude: coordinate.latitude, longitude: coordinate.longitude)
            persistCoordinateCache()
            return coordinate
        } catch {
            return nil
        }
    }

    private func calculateETA(
        from source: CLLocationCoordinate2D,
        to destination: CLLocationCoordinate2D,
        departure: Date
    ) async -> ETAResult? {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: source))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination))
        request.transportType = .automobile
        request.requestsAlternateRoutes = false
        request.departureDate = departure

        let directions = MKDirections(request: request)

        return await withCheckedContinuation { continuation in
            directions.calculateETA { response, error in
                guard error == nil, let response else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: ETAResult(
                    minutes: max(1, Int(ceil(response.expectedTravelTime / 60))),
                    distanceKm: max(0, response.distance / 1000),
                    arrivalDate: response.expectedArrivalDate
                ))
            }
        }
    }

    private func fallbackLegTravelMinutes(_ attrs: HenDiActivityAttributes) -> [Int] {
        guard attrs.stops.count > 1 else { return [] }
        return (0..<(attrs.stops.count - 1)).map { index in
            attrs.stops[index].fallbackTravelMinutesToNext
                ?? fallbackTravelMinutes(from: attrs.stops[index], to: attrs.stops[index + 1])
        }
    }

    private func fallbackTravelMinutes(
        from: HenDiActivityAttributes.Stop,
        to: HenDiActivityAttributes.Stop
    ) -> Int {
        let gap = Int(round(to.startAt.timeIntervalSince(from.endAt) / 60))
        return max(1, gap)
    }

    private func persistScheduleIntoAppState() {
        guard let attrs = activeAttributes,
              let state = smartState else { return }

        var object = StateStore.shared.loadObject()
        guard var appointments = object["appointments"] as? [[String: Any]],
              let index = appointments.firstIndex(where: { ($0["id"] as? String) == attrs.appointmentID }) else { return }

        var appointment = appointments[index]

        if state.arrivedIndices.contains(0),
           let firstActual = state.projectedStartTimes.first {
            appointment["startAt"] = ISO8601DateFormatter.hendi.string(from: firstActual)
            appointment["actualFirstArrivalAt"] = ISO8601DateFormatter.hendi.string(from: firstActual)
        }

        appointment["smartTravelMinutes"] = state.legTravelMinutes
        appointment["smartProjectedStartTimes"] = state.projectedStartTimes.map { ISO8601DateFormatter.hendi.string(from: $0) }
        appointment["smartArrivedIndices"] = state.arrivedIndices
        appointment["smartUpdatedAt"] = ISO8601DateFormatter.hendi.string(from: Date())

        appointments[index] = appointment
        object["appointments"] = appointments

        do {
            try StateStore.shared.saveObject(object)
            NotificationScheduler.shared.sync(state: object) { _ in }
            DispatchQueue.main.async {
                NotificationCenter.default.post(
                    name: Notification.Name("HenDiSmartScheduleDidChange"),
                    object: nil
                )
            }
        } catch {
            // Không làm gián đoạn Live Activity nếu file state tạm thời không ghi được.
        }
    }

    private func persistState() {
        guard let state = smartState else { return }
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: stateURL, options: .atomic)
        }
    }

    private func loadState() -> PersistedState? {
        guard let data = try? Data(contentsOf: stateURL) else { return nil }
        return try? JSONDecoder().decode(PersistedState.self, from: data)
    }

    private func loadCoordinateCache() {
        guard let data = try? Data(contentsOf: coordinateCacheURL),
              let cache = try? JSONDecoder().decode([String: CoordinateValue].self, from: data) else { return }
        coordinateCache = cache
    }

    private func persistCoordinateCache() {
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(coordinateCache) {
            try? data.write(to: coordinateCacheURL, options: .atomic)
        }
    }
}

private extension ISO8601DateFormatter {
    static let hendi: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}
