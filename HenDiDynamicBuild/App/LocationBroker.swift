import CoreLocation
import Foundation

final class LocationBroker: NSObject, CLLocationManagerDelegate {
    static let shared = LocationBroker()

    private let manager = CLLocationManager()
    private var completion: ((Result<CLLocation, Error>) -> Void)?
    private var timeout: DispatchWorkItem?
    private var isRequesting = false

    override private init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .other
        manager.pausesLocationUpdatesAutomatically = false
    }

    func request(completion: @escaping (Result<CLLocation, Error>) -> Void) {
        DispatchQueue.main.async {
            if self.completion != nil {
                self.finish(.failure(NSError(
                    domain: "HenDiLocation",
                    code: 9,
                    userInfo: [NSLocalizedDescriptionKey: "Đang lấy vị trí, vui lòng thử lại sau vài giây."]
                )))
            }

            self.completion = completion

            guard CLLocationManager.locationServicesEnabled() else {
                self.finish(.failure(NSError(
                    domain: "HenDiLocation",
                    code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "Dịch vụ định vị của iPhone đang tắt."]
                )))
                return
            }

            self.armTimeout()

            switch self.manager.authorizationStatus {
            case .notDetermined:
                self.manager.requestWhenInUseAuthorization()
            case .authorizedWhenInUse, .authorizedAlways:
                self.beginLocationRequest()
            case .denied, .restricted:
                self.finish(.failure(NSError(
                    domain: "HenDiLocation",
                    code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Hẹn Đi chưa được cấp quyền vị trí."]
                )))
            @unknown default:
                self.finish(.failure(NSError(
                    domain: "HenDiLocation",
                    code: 4,
                    userInfo: [NSLocalizedDescriptionKey: "Không xác định được trạng thái quyền vị trí."]
                )))
            }
        }
    }

    private func armTimeout() {
        timeout?.cancel()

        let work = DispatchWorkItem { [weak self] in
            guard let self, self.completion != nil else { return }

            if let cached = self.manager.location,
               cached.horizontalAccuracy >= 0,
               Date().timeIntervalSince(cached.timestamp) <= 180 {
                self.finish(.success(cached))
                return
            }

            self.finish(.failure(NSError(
                domain: "HenDiLocation",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "GPS chưa lấy được vị trí. Hãy kiểm tra Vị trí chính xác rồi thử lại."]
            )))
        }

        timeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: work)
    }

    private func beginLocationRequest() {
        guard completion != nil else { return }

        if let cached = manager.location,
           cached.horizontalAccuracy >= 0,
           cached.horizontalAccuracy <= 500,
           Date().timeIntervalSince(cached.timestamp) <= 90 {
            finish(.success(cached))
            return
        }

        isRequesting = true
        manager.startUpdatingLocation()
        manager.requestLocation()
    }

    func requestContext(completion: @escaping (Result<[String: Any], Error>) -> Void) {
        request { result in
            switch result {
            case .failure(let error):
                completion(.failure(error))

            case .success(let location):
                CLGeocoder().reverseGeocodeLocation(location) { placemarks, _ in
                    let p = placemarks?.first
                    completion(.success([
                        "lat": location.coordinate.latitude,
                        "lon": location.coordinate.longitude,
                        "accuracy": location.horizontalAccuracy,
                        "district": p?.subAdministrativeArea ?? p?.locality ?? "",
                        "locality": p?.locality ?? "",
                        "subLocality": p?.subLocality ?? "",
                        "name": p?.name ?? "",
                        "administrativeArea": p?.administrativeArea ?? ""
                    ]))
                }
            }
        }
    }

    private func finish(_ result: Result<CLLocation, Error>) {
        timeout?.cancel()
        timeout = nil

        if isRequesting {
            manager.stopUpdatingLocation()
            isRequesting = false
        }

        let callback = completion
        completion = nil
        callback?(result)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard completion != nil else { return }

        let usable = locations
            .filter {
                $0.horizontalAccuracy >= 0 &&
                Date().timeIntervalSince($0.timestamp) <= 60
            }
            .sorted { $0.horizontalAccuracy < $1.horizontalAccuracy }

        if let best = usable.first, best.horizontalAccuracy <= 250 {
            finish(.success(best))
        } else if let latest = locations.last,
                  latest.horizontalAccuracy >= 0 {
            // Giữ chờ thêm để có fix tốt hơn; timeout sẽ dùng vị trí này nếu cần.
            if latest.horizontalAccuracy <= 800 &&
               Date().timeIntervalSince(latest.timestamp) <= 30 {
                finish(.success(latest))
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard completion != nil else { return }

        if let clError = error as? CLError, clError.code == .locationUnknown {
            // Đây thường chỉ là lỗi tạm thời khi GPS đang khởi động.
            // Giữ request sống tới khi có tọa độ hoặc timeout.
            return
        }

        finish(.failure(error))
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard completion != nil else { return }

        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            beginLocationRequest()
        case .denied, .restricted:
            finish(.failure(NSError(
                domain: "HenDiLocation",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Hẹn Đi chưa được cấp quyền vị trí."]
            )))
        case .notDetermined:
            break
        @unknown default:
            break
        }
    }
}
