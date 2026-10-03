import ActivityKit
import BackgroundTasks
import Foundation

final class DynamicIslandManager {
    static let shared = DynamicIslandManager()
    static let taskID = "vn.ngocbach.hendi.personal.timeline.refresh"

    struct StopPayload: Codable {
        var emoji: String
        var name: String
        var address: String?
        var latitude: Double?
        var longitude: Double?
        var startAt: String
        var endAt: String
        var durationMinutes: Int?
        var fallbackTravelMinutesToNext: Int?
    }

    struct Payload: Codable {
        var appointmentId: String
        var planId: String
        var title: String
        var startAt: String
        var endAt: String
        var stops: [StopPayload]
    }

    private let fm = FileManager.default
    private let liveLeadWindow: TimeInterval = 4 * 60 * 60

    private let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private let isoPlain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private init() {}

    private var directory: URL {
        fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HenDi", isDirectory: true)
    }

    private var payloadURL: URL {
        directory.appendingPathComponent("live_activity_payload.json")
    }

    private func date(_ value: String) -> Date? {
        isoFractional.date(from: value) ?? isoPlain.date(from: value)
    }

    private func parse(_ object: [String: Any]) throws -> Payload {
        let data = try JSONSerialization.data(withJSONObject: object)
        var payload = try JSONDecoder().decode(Payload.self, from: data)

        payload.title = String(payload.title.prefix(64))
        payload.stops = Array(payload.stops.prefix(8)).map {
            StopPayload(
                emoji: String($0.emoji.prefix(4)),
                name: String($0.name.prefix(48)),
                address: String(($0.address ?? "").prefix(160)),
                latitude: $0.latitude,
                longitude: $0.longitude,
                startAt: $0.startAt,
                endAt: $0.endAt,
                durationMinutes: $0.durationMinutes,
                fallbackTravelMinutesToNext: $0.fallbackTravelMinutesToNext
            )
        }

        guard !payload.appointmentId.isEmpty,
              !payload.planId.isEmpty,
              !payload.stops.isEmpty else {
            throw NSError(
                domain: "HenDiLive",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Timeline không hợp lệ."]
            )
        }

        return payload
    }

    private func persist(_ payload: Payload) {
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: payloadURL, options: .atomic)
        }
    }

    private func loadPersisted() -> Payload? {
        guard let data = try? Data(contentsOf: payloadURL) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    private func attributes(_ payload: Payload) -> HenDiActivityAttributes? {
        guard let start = date(payload.startAt),
              let end = date(payload.endAt) else { return nil }

        let stops = payload.stops.compactMap { stop -> HenDiActivityAttributes.Stop? in
            guard let startAt = date(stop.startAt),
                  let endAt = date(stop.endAt) else { return nil }

            return .init(
                emoji: stop.emoji,
                name: stop.name,
                address: stop.address ?? "",
                latitude: stop.latitude,
                longitude: stop.longitude,
                startAt: startAt,
                endAt: endAt,
                durationMinutes: max(1, stop.durationMinutes ?? Int(round(endAt.timeIntervalSince(startAt) / 60))),
                fallbackTravelMinutesToNext: stop.fallbackTravelMinutesToNext
            )
        }

        guard !stops.isEmpty else { return nil }

        return .init(
            appointmentID: payload.appointmentId,
            planID: payload.planId,
            title: payload.title,
            startAt: start,
            endAt: end,
            stops: stops
        )
    }

    private func initialState(for attrs: HenDiActivityAttributes) -> HenDiActivityAttributes.ContentState {
        let legs: [Int]
        if attrs.stops.count > 1 {
            legs = (0..<(attrs.stops.count - 1)).map { index in
                attrs.stops[index].fallbackTravelMinutesToNext
                    ?? max(1, Int(round(attrs.stops[index + 1].startAt.timeIntervalSince(attrs.stops[index].endAt) / 60)))
            }
        } else {
            legs = []
        }

        return .init(
            currentIndex: 0,
            updatedAt: Date(),
            phase: "approaching",
            actualArrivalAt: nil,
            etaMinutes: nil,
            distanceKm: nil,
            projectedStartTimes: attrs.stops.map(\.startAt),
            arrivedIndices: [],
            legTravelMinutes: legs
        )
    }

    func registerBackgroundRefresh() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.taskID, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }

            refresh.expirationHandler = {}
            Task {
                await self.refreshExistingFromDisk()
                refresh.setTaskCompleted(success: true)
            }
        }
    }

    private func scheduleBackgroundRefresh(for start: Date) {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskID)

        let now = Date()
        let preferred = start.addingTimeInterval(-(liveLeadWindow - 10 * 60))
        let earliest = preferred > now.addingTimeInterval(60)
            ? preferred
            : now.addingTimeInterval(60)

        let request = BGAppRefreshTaskRequest(identifier: Self.taskID)
        request.earliestBeginDate = earliest
        try? BGTaskScheduler.shared.submit(request)
    }

    private func startActivity(_ attrs: HenDiActivityAttributes) async throws {
        for activity in Activity<HenDiActivityAttributes>.activities
        where activity.attributes.appointmentID != attrs.appointmentID {
            await activity.end(nil, dismissalPolicy: .immediate)
        }

        if !Activity<HenDiActivityAttributes>.activities.contains(where: {
            $0.attributes.appointmentID == attrs.appointmentID
        }) {
            let state = initialState(for: attrs)
            _ = try Activity<HenDiActivityAttributes>.request(
                attributes: attrs,
                content: ActivityContent(state: state, staleDate: nil),
                pushType: nil
            )
        }

        await MainActor.run {
            SmartPlanLocationManager.shared.activate(attributes: attrs)
        }
    }

    func sync(
        object: [String: Any],
        completion: @escaping (Result<[String: Any], Error>) -> Void
    ) {
        do {
            let payload = try parse(object)
            persist(payload)

            guard let attrs = attributes(payload) else {
                throw NSError(
                    domain: "HenDiLive",
                    code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Không đọc được dữ liệu Plan."]
                )
            }

            let now = Date()
            if now >= attrs.endAt.addingTimeInterval(4 * 60 * 60) {
                Task {
                    await self.endAll()
                    DispatchQueue.main.async {
                        completion(.success(["started": false, "ended": true]))
                    }
                }
                return
            }

            if Activity<HenDiActivityAttributes>.activities.contains(where: {
                $0.attributes.appointmentID == attrs.appointmentID
            }) {
                BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskID)
                SmartPlanLocationManager.shared.activate(attributes: attrs)
                completion(.success([
                    "started": true,
                    "updated": true,
                    "scheduled": false,
                    "smartArrival": true
                ]))
                return
            }

            let secondsUntil = attrs.startAt.timeIntervalSince(now)
            guard secondsUntil <= liveLeadWindow else {
                scheduleBackgroundRefresh(for: attrs.startAt)
                completion(.success([
                    "started": false,
                    "scheduled": true,
                    "reason": "too_early",
                    "startsWithinHours": 4
                ]))
                return
            }

            guard ActivityAuthorizationInfo().areActivitiesEnabled else {
                throw NSError(
                    domain: "HenDiLive",
                    code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "Live Activities đang bị tắt trong Cài đặt."]
                )
            }

            Task {
                do {
                    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskID)
                    try await self.startActivity(attrs)
                    DispatchQueue.main.async {
                        completion(.success([
                            "started": true,
                            "updated": false,
                            "scheduled": false,
                            "smartArrival": true
                        ]))
                    }
                } catch {
                    DispatchQueue.main.async {
                        completion(.failure(error))
                    }
                }
            }
        } catch {
            completion(.failure(error))
        }
    }

    func refreshExistingFromDisk() async {
        guard let payload = loadPersisted(),
              let attrs = attributes(payload) else { return }

        let now = Date()
        if now >= attrs.endAt.addingTimeInterval(4 * 60 * 60) {
            await endAll()
            return
        }

        if Activity<HenDiActivityAttributes>.activities.contains(where: {
            $0.attributes.appointmentID == attrs.appointmentID
        }) {
            await MainActor.run {
                SmartPlanLocationManager.shared.resume(attributes: attrs)
            }
            return
        }

        let secondsUntil = attrs.startAt.timeIntervalSince(now)
        if secondsUntil > liveLeadWindow {
            scheduleBackgroundRefresh(for: attrs.startAt)
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        do {
            try await startActivity(attrs)
        } catch {
            // App foreground sẽ thử lại ở lần sync kế tiếp.
        }
    }

    func refreshFromDisk(completion: @escaping ([String: Any]) -> Void) {
        Task {
            await refreshExistingFromDisk()
            DispatchQueue.main.async {
                completion([
                    "active": !Activity<HenDiActivityAttributes>.activities.isEmpty,
                    "smartArrival": true
                ])
            }
        }
    }

    func end(planID: String) async {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskID)

        for activity in Activity<HenDiActivityAttributes>.activities
        where activity.attributes.planID == planID {
            await activity.end(nil, dismissalPolicy: .immediate)
        }

        await MainActor.run {
            SmartPlanLocationManager.shared.stop(planID: planID)
        }

        if let persisted = loadPersisted(), persisted.planId == planID {
            try? fm.removeItem(at: payloadURL)
        }
    }

    func endAll() async {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskID)

        for activity in Activity<HenDiActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }

        await MainActor.run {
            SmartPlanLocationManager.shared.stopAll()
        }

        try? fm.removeItem(at: payloadURL)
    }
}
