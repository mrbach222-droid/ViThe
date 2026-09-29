import Foundation
import CoreLocation

final class LocationService: NSObject, CLLocationManagerDelegate {
    static let shared = LocationService()

    private let manager = CLLocationManager()
    private var completion: ((Result<CLLocation, Error>) -> Void)?
    private var bestCandidate: CLLocation?
    private var lastLocation: CLLocation?
    private var timeoutWorkItem: DispatchWorkItem?
    private var warmStopWorkItem: DispatchWorkItem?

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
    }

    func warmUp() {
        guard manager.authorizationStatus == .authorizedWhenInUse ||
              manager.authorizationStatus == .authorizedAlways else { return }

        if let cached = freshestCachedLocation(maxAge: 45, maxAccuracy: 120) {
            lastLocation = cached
            return
        }

        warmStopWorkItem?.cancel()
        manager.startUpdatingLocation()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.completion == nil {
                self.manager.stopUpdatingLocation()
            }
        }
        warmStopWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0, execute: work)
    }

    func request(_ completion: @escaping (Result<CLLocation, Error>) -> Void) {
        self.completion = completion

        if let cached = freshestCachedLocation(maxAge: 45, maxAccuracy: 120) {
            finish(.success(cached))
            return
        }

        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            beginLiveRequest()
        case .denied, .restricted:
            finish(.failure(NSError(
                domain: "QuanLyKhachNo",
                code: 31,
                userInfo: [NSLocalizedDescriptionKey: "Chưa được cấp quyền truy cập vị trí."]
            )))
        @unknown default:
            finish(.failure(NSError(
                domain: "QuanLyKhachNo",
                code: 32,
                userInfo: [NSLocalizedDescriptionKey: "Không xác định được quyền vị trí."]
            )))
        }
    }

    private func beginLiveRequest() {
        bestCandidate = nil
        timeoutWorkItem?.cancel()
        manager.startUpdatingLocation()

        let work = DispatchWorkItem { [weak self] in
            guard let self, self.completion != nil else { return }

            if let best = self.bestCandidate ?? self.freshestCachedLocation(maxAge: 90, maxAccuracy: 500) {
                self.finish(.success(best))
            } else {
                self.finish(.failure(NSError(
                    domain: "QuanLyKhachNo",
                    code: 34,
                    userInfo: [NSLocalizedDescriptionKey: "Chưa lấy được vị trí. Hãy thử lại ở nơi thoáng hơn."]
                )))
            }
        }
        timeoutWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2, execute: work)
    }

    private func freshestCachedLocation(maxAge: TimeInterval, maxAccuracy: CLLocationAccuracy) -> CLLocation? {
        let candidates = [lastLocation, manager.location].compactMap { $0 }
        let now = Date()

        return candidates
            .filter {
                $0.horizontalAccuracy >= 0 &&
                $0.horizontalAccuracy <= maxAccuracy &&
                abs($0.timestamp.timeIntervalSince(now)) <= maxAge
            }
            .sorted {
                if abs($0.timestamp.timeIntervalSince(now)) != abs($1.timestamp.timeIntervalSince(now)) {
                    return abs($0.timestamp.timeIntervalSince(now)) < abs($1.timestamp.timeIntervalSince(now))
                }
                return $0.horizontalAccuracy < $1.horizontalAccuracy
            }
            .first
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse ||
           manager.authorizationStatus == .authorizedAlways {
            if completion != nil {
                beginLiveRequest()
            } else {
                warmUp()
            }
        } else if manager.authorizationStatus == .denied ||
                  manager.authorizationStatus == .restricted {
            if completion != nil {
                finish(.failure(NSError(
                    domain: "QuanLyKhachNo",
                    code: 33,
                    userInfo: [NSLocalizedDescriptionKey: "Quyền vị trí đang bị tắt."]
                )))
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let now = Date()
        let valid = locations.filter {
            $0.horizontalAccuracy >= 0 &&
            abs($0.timestamp.timeIntervalSince(now)) <= 30
        }
        guard let location = valid.min(by: { $0.horizontalAccuracy < $1.horizontalAccuracy }) else { return }

        lastLocation = location

        if let current = bestCandidate {
            if location.horizontalAccuracy < current.horizontalAccuracy {
                bestCandidate = location
            }
        } else {
            bestCandidate = location
        }

        if completion != nil, location.horizontalAccuracy <= 45 {
            finish(.success(location))
        } else if completion == nil, location.horizontalAccuracy <= 60 {
            manager.stopUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if completion != nil {
            if let best = bestCandidate {
                finish(.success(best))
            } else {
                finish(.failure(error))
            }
        }
    }

    private func finish(_ result: Result<CLLocation, Error>) {
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        warmStopWorkItem?.cancel()
        warmStopWorkItem = nil
        manager.stopUpdatingLocation()

        let callback = completion
        completion = nil
        bestCandidate = nil

        DispatchQueue.main.async {
            callback?(result)
        }
    }
}
