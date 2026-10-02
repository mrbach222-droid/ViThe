import CoreLocation
import Foundation

final class LocationBroker: NSObject, CLLocationManagerDelegate {
    static let shared = LocationBroker()
    private let manager = CLLocationManager()
    private var completion: ((Result<CLLocation,Error>) -> Void)?
    private var timeout: DispatchWorkItem?

    override private init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func request(completion: @escaping (Result<CLLocation,Error>) -> Void) {
        self.completion = completion
        let status = manager.authorizationStatus
        if status == .notDetermined { manager.requestWhenInUseAuthorization() }
        if status == .denied || status == .restricted {
            finish(.failure(NSError(domain:"HenDiLocation",code:1,userInfo:[NSLocalizedDescriptionKey:"Chưa cấp quyền vị trí."])))
            return
        }
        manager.requestLocation()
        let work = DispatchWorkItem { [weak self] in
            self?.finish(.failure(NSError(domain:"HenDiLocation",code:2,userInfo:[NSLocalizedDescriptionKey:"Không lấy được vị trí kịp thời."])))
        }
        timeout = work
        DispatchQueue.main.asyncAfter(deadline: .now()+5, execute: work)
    }

    func requestContext(completion: @escaping (Result<[String:Any],Error>) -> Void) {
        request { result in
            switch result {
            case .failure(let error):
                completion(.failure(error))
            case .success(let location):
                CLGeocoder().reverseGeocodeLocation(location) { placemarks, error in
                    if let error {
                        completion(.failure(error))
                        return
                    }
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

    private func finish(_ result: Result<CLLocation,Error>) {
        timeout?.cancel(); timeout=nil
        let cb=completion; completion=nil
        cb?(result)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc=locations.last { finish(.success(loc)) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish(.failure(error)) }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }
}
