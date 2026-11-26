import CoreLocation
import Foundation
import MapKit
import SwiftUI
import UIKit

struct Place: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double
    let source: URL?
    let fetchedAt: Date

    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
    var coordinate: CLLocationCoordinate2D { location.coordinate }

    @MainActor func navigate() {
        guard CLLocationCoordinate2DIsValid(coordinate) else { return }
        var directions = URLComponents()
        directions.scheme = "https"
        directions.host = "www.google.com"
        directions.path = "/maps/dir/"
        directions.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "destination", value: "\(latitude),\(longitude)")
        ]
        if let url = directions.url {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
}

@MainActor
final class PlaceSearch: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var location: CLLocation?
    @Published var locationMessage = ""
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func locate() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: manager.requestLocation()
        default: locationMessage = "Hãy bật quyền vị trí hoặc nhập tỉnh, thành phố."
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            if self.manager.authorizationStatus != .notDetermined { self.locate() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            self.location = locations.last
            self.locationMessage = ""
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.locationMessage = "Chưa lấy được vị trí. Bạn có thể nhập tỉnh, thành phố."
        }
    }

    func currentPlannerLocation() async -> CLLocation? {
        func freshLocation() -> CLLocation? {
            guard let location,
                  abs(location.timestamp.timeIntervalSinceNow) <= 120,
                  (0...2000).contains(location.horizontalAccuracy) else { return nil }
            return location
        }
        if let cached = freshLocation() { return cached }
        locationMessage = ""
        locate()
        for _ in 0..<60 {
            if let fix = freshLocation() { return fix }
            if !locationMessage.isEmpty { return nil }
            do { try await Task.sleep(for: .milliseconds(250)) }
            catch { return nil }
        }
        return nil
    }

    func search(_ query: String, city: String, nearbyOrigin: CLLocation? = nil) async throws -> [Place] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = [query, city].filter { !$0.isEmpty }.joined(separator: ", ")
        if city.isEmpty, let location = nearbyOrigin ?? location {
            request.region = MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 12000, longitudinalMeters: 12000)
        }
        let response = try await MKLocalSearch(request: request).start()
        let now = Date()
        var seen = Set<String>()
        let places = response.mapItems.compactMap { item -> Place? in
            guard let name = item.name, !name.isEmpty else { return nil }
            let coordinate = item.placemark.coordinate
            let id = "\(name.lowercased())|\(coordinate.latitude)|\(coordinate.longitude)"
            guard seen.insert(id).inserted else { return nil }
            return Place(id: id, name: name, address: item.placemark.title ?? "", latitude: coordinate.latitude,
                         longitude: coordinate.longitude, source: item.url, fetchedAt: now)
        }
        guard city.isEmpty, let location = nearbyOrigin ?? location else { return places }
        return places.filter { nearbyOrigin == nil || $0.location.distance(from: location) <= 5_000 }
            .sorted { $0.location.distance(from: location) < $1.location.distance(from: location) }
    }

    func score(_ place: Place) -> Int? {
        guard let location else { return nil }
        return max(0, 100 - Int(place.location.distance(from: location) / 200))
    }
}

enum Discovery: String, CaseIterable, Identifiable {
    case food = "Ăn ngon", trend = "Bắt trend", date = "Hẹn hò", drinks = "Nhậu nhẹt"
    case coffee = "Cà phê chill", photo = "Check-in", budget = "Tiết kiệm", night = "Đi chơi đêm"
    case solo = "Đi một mình", group = "Đi theo nhóm", explore = "Khám phá", ai = "AI tự chọn"
    case rain = "Ngày mưa", weekend = "Cuối tuần", hidden = "Quán ngon ẩn mình", road = "Phượt gần"
    case shopping = "Mua sắm", events = "Sự kiện"

    var id: Self { self }
    var query: String {
        switch self {
        case .food, .trend, .hidden: "quán ăn"
        case .date, .coffee, .solo: "quán cà phê"
        case .drinks, .group: "quán nhậu"
        case .photo, .explore, .weekend, .road: "điểm tham quan"
        case .budget: "quán ăn bình dân"
        case .night: "chợ đêm"
        case .ai: "điểm tham quan"
        case .rain, .shopping: "trung tâm thương mại"
        case .events: "trung tâm sự kiện"
        }
    }
}
