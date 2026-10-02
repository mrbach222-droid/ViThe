import ActivityKit
import BackgroundTasks
import Foundation
import UIKit

final class DynamicIslandManager {
    static let shared = DynamicIslandManager()
    static let taskID = "vn.ngocbach.hendi.personal.timeline.refresh"

    struct StopPayload: Codable {
        var emoji: String
        var name: String
        var startAt: String
        var endAt: String
        var nextDistanceKm: Double?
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
    private let isoFractional: ISO8601DateFormatter = {
        let f=ISO8601DateFormatter(); f.formatOptions=[.withInternetDateTime,.withFractionalSeconds]; return f
    }()
    private let isoPlain: ISO8601DateFormatter = {
        let f=ISO8601DateFormatter(); f.formatOptions=[.withInternetDateTime]; return f
    }()

    private init() {}

    private var directory: URL {
        fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("HenDi",isDirectory:true)
    }
    private var payloadURL: URL { directory.appendingPathComponent("live_activity_payload.json") }

    private func date(_ s:String) -> Date? { isoFractional.date(from:s) ?? isoPlain.date(from:s) }

    private func parse(_ object:[String:Any]) throws -> Payload {
        let data=try JSONSerialization.data(withJSONObject: object)
        var p=try JSONDecoder().decode(Payload.self,from:data)
        p.title=String(p.title.prefix(64))
        p.stops=Array(p.stops.prefix(8)).map {
            StopPayload(emoji:String($0.emoji.prefix(4)),name:String($0.name.prefix(48)),startAt:$0.startAt,endAt:$0.endAt,nextDistanceKm:$0.nextDistanceKm)
        }
        guard !p.appointmentId.isEmpty,!p.planId.isEmpty,!p.stops.isEmpty else {
            throw NSError(domain:"HenDiLive",code:1,userInfo:[NSLocalizedDescriptionKey:"Timeline không hợp lệ."])
        }
        return p
    }

    private func persist(_ payload:Payload) {
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data=try? JSONEncoder().encode(payload) { try? data.write(to:payloadURL,options:.atomic) }
    }

    private func loadPersisted() -> Payload? {
        guard let data=try? Data(contentsOf:payloadURL) else{return nil}
        return try? JSONDecoder().decode(Payload.self,from:data)
    }

    private func attributes(_ p:Payload) -> HenDiActivityAttributes? {
        guard let start=date(p.startAt),let end=date(p.endAt) else{return nil}
        let stops=p.stops.compactMap { s -> HenDiActivityAttributes.Stop? in
            guard let a=date(s.startAt),let b=date(s.endAt) else{return nil}
            return .init(emoji:s.emoji,name:s.name,startAt:a,endAt:b,nextDistanceKm:s.nextDistanceKm)
        }
        guard !stops.isEmpty else{return nil}
        return .init(appointmentID:p.appointmentId,planID:p.planId,title:p.title,startAt:start,endAt:end,stops:stops)
    }

    private func currentIndex(for attrs:HenDiActivityAttributes,now:Date=Date()) -> Int {
        guard !attrs.stops.isEmpty else { return 0 }
        if now < attrs.stops[0].startAt { return 0 }
        if let i = attrs.stops.firstIndex(where: { now >= $0.startAt && now < $0.endAt }) { return i }
        if attrs.stops.count > 1 {
            for i in 0..<(attrs.stops.count - 1) {
                if now >= attrs.stops[i].endAt && now < attrs.stops[i + 1].startAt { return i }
            }
        }
        return max(0, attrs.stops.count - 1)
    }

    func registerBackgroundRefresh() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier:Self.taskID,using:nil) { task in
            guard let refresh=task as? BGAppRefreshTask else { task.setTaskCompleted(success:false); return }
            refresh.expirationHandler = {}
            Task {
                await self.refreshExistingFromDisk()
                refresh.setTaskCompleted(success:true)
            }
        }
    }

    private func scheduleRefresh(for attrs:HenDiActivityAttributes) {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier:Self.taskID)
        let now=Date()
        let future=attrs.stops.flatMap{[$0.startAt,$0.endAt]}.filter{$0>now.addingTimeInterval(15)}.sorted().first
        guard let next=future else{return}
        let req=BGAppRefreshTaskRequest(identifier:Self.taskID)
        req.earliestBeginDate=next.addingTimeInterval(-15)
        try? BGTaskScheduler.shared.submit(req)
    }

    func sync(object:[String:Any],completion:@escaping(Result<[String:Any],Error>)->Void) {
        do {
            let payload=try parse(object)
            persist(payload)
            guard let attrs=attributes(payload) else { throw NSError(domain:"HenDiLive",code:2,userInfo:[NSLocalizedDescriptionKey:"Không đọc được giờ của Plan."]) }
            let now=Date()
            if now >= attrs.endAt {
                Task { await self.endAll(); DispatchQueue.main.async{completion(.success(["started":false,"ended":true]))} }
                return
            }

            if let existing=Activity<HenDiActivityAttributes>.activities.first(where:{$0.attributes.appointmentID==attrs.appointmentID}) {
                let state=HenDiActivityAttributes.ContentState(currentIndex:currentIndex(for:attrs),updatedAt:now)
                Task {
                    await existing.update(ActivityContent(state:state,staleDate:attrs.endAt))
                    self.scheduleRefresh(for:attrs)
                    DispatchQueue.main.async{completion(.success(["started":true,"updated":true]))}
                }
                return
            }

            let secondsUntil=attrs.startAt.timeIntervalSince(now)
            guard secondsUntil <= 4*60*60 else {
                completion(.success(["started":false,"scheduled":true,"reason":"too_early"]))
                return
            }
            guard ActivityAuthorizationInfo().areActivitiesEnabled else {
                throw NSError(domain:"HenDiLive",code:3,userInfo:[NSLocalizedDescriptionKey:"Live Activities đang bị tắt trong Cài đặt."])
            }

            Task {
                do {
                    for a in Activity<HenDiActivityAttributes>.activities { await a.end(nil,dismissalPolicy:.immediate) }
                    let state=HenDiActivityAttributes.ContentState(currentIndex:self.currentIndex(for:attrs),updatedAt:now)
                    _=try Activity<HenDiActivityAttributes>.request(attributes:attrs,content:ActivityContent(state:state,staleDate:attrs.endAt),pushType:nil)
                    self.scheduleRefresh(for:attrs)
                    DispatchQueue.main.async{completion(.success(["started":true,"updated":false]))}
                } catch {
                    DispatchQueue.main.async{completion(.failure(error))}
                }
            }
        } catch { completion(.failure(error)) }
    }

    func refreshExistingFromDisk() async {
        guard let p=loadPersisted(),let attrs=attributes(p) else{return}
        let now=Date()
        if now>=attrs.endAt { await endAll(); return }
        let state=HenDiActivityAttributes.ContentState(currentIndex:currentIndex(for:attrs,now:now),updatedAt:now)
        for a in Activity<HenDiActivityAttributes>.activities where a.attributes.appointmentID==attrs.appointmentID {
            await a.update(ActivityContent(state:state,staleDate:attrs.endAt))
        }
        scheduleRefresh(for:attrs)
    }

    func refreshFromDisk(completion:@escaping([String:Any])->Void) {
        Task {
            await refreshExistingFromDisk()
            DispatchQueue.main.async{completion(["active":!Activity<HenDiActivityAttributes>.activities.isEmpty])}
        }
    }

    func end(planID: String) async {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskID)

        for activity in Activity<HenDiActivityAttributes>.activities where activity.attributes.planID == planID {
            await activity.end(nil, dismissalPolicy: .immediate)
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
        try? fm.removeItem(at: payloadURL)
    }
}
