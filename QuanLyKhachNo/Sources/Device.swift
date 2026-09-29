import SwiftUI
import CoreLocation
import MapKit
import UIKit
import UserNotifications

@MainActor final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var point: GeoPoint?
    @Published var loading = false
    @Published var message = "Bấm để lấy vị trí thực tế"
    private let manager = CLLocationManager()
    override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyBest }
    func locate() {
        point = nil; loading = true; message = "Đang lấy vị trí…"
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: loading = false; message = "Chưa có quyền vị trí. Bật trong Cài đặt iPhone."
        default: manager.requestLocation()
        }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if loading && [.authorizedAlways, .authorizedWhenInUse].contains(manager.authorizationStatus) { manager.requestLocation() }
        if [.denied, .restricted].contains(manager.authorizationStatus) { loading = false; message = "Quyền vị trí đang tắt." }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        loading = false
        guard let loc = locations.filter({ $0.horizontalAccuracy >= 0 && abs($0.timestamp.timeIntervalSinceNow) < 120 }).min(by: { $0.horizontalAccuracy < $1.horizontalAccuracy }) else { message = "Chưa nhận được vị trí mới. Hãy thử lại."; return }
        point = GeoPoint(latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude, accuracy: loc.horizontalAccuracy, capturedAt: loc.timestamp)
        message = "Sai số ước tính ±\(Int(loc.horizontalAccuracy)) m • \(dateText(loc.timestamp))"
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { loading = false; message = "Chưa lấy được vị trí: \(error.localizedDescription)" }
}
struct Pin: Identifiable { let id = UUID(); let coordinate: CLLocationCoordinate2D }
struct LocationCard: View {
    let point: GeoPoint
    @State private var region: MKCoordinateRegion
    init(point: GeoPoint) { self.point = point; _region = State(initialValue: MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude), span: MKCoordinateSpan(latitudeDelta: 0.004, longitudeDelta: 0.004))) }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Map(coordinateRegion: $region, interactionModes: [], annotationItems: [Pin(coordinate: region.center)]) { MapMarker(coordinate: $0.coordinate, tint: .teal) }.frame(height: 140).clipShape(RoundedRectangle(cornerRadius: 12))
            Button { Maps.open(point) } label: { Label("Chỉ đường bằng Google Maps", systemImage: "arrow.triangle.turn.up.right.diamond.fill").font(.subheadline.weight(.semibold)) }
            Text(String(format: "%.6f, %.6f • ±%.0f m", point.latitude, point.longitude, point.accuracy)).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
        }
    }
}
enum Maps {
    static func open(_ point: GeoPoint) {
        let url = URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(point.latitude),\(point.longitude)&travelmode=driving")!
        UIApplication.shared.open(url)
    }
}
struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) var dismiss
    func makeUIViewController(context: Context) -> UIImagePickerController { let c = UIImagePickerController(); c.sourceType = .camera; c.delegate = context.coordinator; return c }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { if let image = info[.originalImage] as? UIImage { parent.onImage(image) }; parent.dismiss() }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
struct ShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
struct ShareFile: Identifiable { let id = UUID(); let url: URL }
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    var onOpen: ((UUID) -> Void)?
    var pending: UUID?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool { UNUserNotificationCenter.current().delegate = self; return true }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        if let s = response.notification.request.content.userInfo["customerID"] as? String, let id = UUID(uuidString: s) { DispatchQueue.main.async { if let callback = self.onOpen { callback(id) } else { self.pending = id } } }
        completionHandler()
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) { completionHandler([.banner, .sound, .list]) }
}
