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
