import UIKit
import WebKit
import UserNotifications
import CoreLocation

final class WebBridgeViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, CLLocationManagerDelegate {
    private let ambientView = PremiumAmbientView()
    private var webView: WKWebView!
    private var lightStatusBar = false
    private var activeTheme = "glass"
    private let locationManager = CLLocationManager()
    private var pendingLocationRequestId: String?
    private var pendingPlanId: String?

    override var preferredStatusBarStyle: UIStatusBarStyle {
        lightStatusBar ? .lightContent : .darkContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        ambientView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ambientView)
        NSLayoutConstraint.activate([
            ambientView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            ambientView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ambientView.topAnchor.constraint(equalTo: view.topAnchor),
            ambientView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let controller = WKUserContentController()
        controller.add(self, name: "hendi")
        controller.add(self, name: "visuals")
        controller.addUserScript(WKUserScript(source: Self.hostScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true))

        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = false
        web.allowsLinkPreview = false
        web.isOpaque = false
        web.backgroundColor = .clear
        web.underPageBackgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.bounces = true
        web.scrollView.alwaysBounceVertical = true
        web.scrollView.keyboardDismissMode = .interactive
        web.scrollView.showsVerticalScrollIndicator = false
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        webView = web

        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest

        guard let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "hendi_web") else {
            showError("Không tìm thấy hendi_web/index.html trong ứng dụng.")
            return
        }
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    deinit {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "hendi")
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "visuals")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        applyNativeTheme("glass", animated: false)
        if let pendingPlanId {
            self.pendingPlanId = nil
            openPlanFromNotification(pendingPlanId)
        }
    }

    func openPlanFromNotification(_ planId: String) {
        guard webView != nil else { pendingPlanId = planId; return }
        let safe = planId.replacingOccurrences(of: "'", with: "\\'")
        DispatchQueue.main.async {
            self.webView.evaluateJavaScript("window.HenDiApp && window.HenDiApp.openPlanById('\(safe)');")
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "visuals" {
            guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
            if type == "theme" { applyNativeTheme(body["theme"] as? String ?? "glass", animated: true) }
            if type == "haptic" { PremiumHaptics.fire(body["style"] as? String ?? "selection") }
            return
        }

        guard message.name == "hendi",
              let body = message.body as? [String: Any],
              let id = body["id"] as? String,
              let action = body["action"] as? String else { return }
        let data = body["data"]

        switch action {
        case "load":
            do { reply(id: id, data: try StateStore.shared.loadObject()) }
            catch { reply(id: id, error: error.localizedDescription) }

        case "save":
            guard let object = data as? [String: Any] else {
                reply(id: id, error: "Dữ liệu lưu không hợp lệ."); return
            }
            do {
                try StateStore.shared.saveObject(object)
                NotificationScheduler.shared.sync(state: object) { _ in }
                reply(id: id, data: ["saved": true])
            } catch { reply(id: id, error: error.localizedDescription) }

        case "haptic":
            let style = (data as? [String: Any])?["style"] as? String ?? "medium"
            PremiumHaptics.fire(style)
            reply(id: id, data: ["fired": true])

        case "enableNotifications":
            NotificationScheduler.shared.requestPermission { granted in
                self.reply(id: id, data: ["granted": granted])
            }

        case "notificationStatus":
            NotificationScheduler.shared.status { self.reply(id: id, data: $0) }

        case "syncNotifications":
            do {
                let state = try StateStore.shared.loadObject()
                NotificationScheduler.shared.sync(state: state) { result in
                    switch result {
                    case .success(let count): self.reply(id: id, data: ["scheduled": count])
                    case .failure(let error): self.reply(id: id, error: error.localizedDescription)
                    }
                }
            } catch { reply(id: id, error: error.localizedDescription) }

        case "testNotification":
            NotificationScheduler.shared.scheduleTest { result in
                switch result {
                case .success(let count): self.reply(id: id, data: ["scheduled": count, "after": 10])
                case .failure(let error): self.reply(id: id, error: error.localizedDescription)
                }
            }

        case "getLocation":
            pendingLocationRequestId = id
            let status = locationManager.authorizationStatus
            if status == .notDetermined { locationManager.requestWhenInUseAuthorization() }
            else if status == .authorizedAlways || status == .authorizedWhenInUse { locationManager.requestLocation() }
            else { reply(id: id, error: "Chưa được cấp quyền vị trí."); pendingLocationRequestId = nil }

        case "openMap":
            let dict = data as? [String: Any] ?? [:]
            let lat = dict["lat"] as? Double
            let lon = dict["lon"] as? Double
            let address = dict["address"] as? String ?? ""
            let query: String
            if let lat, let lon { query = "\(lat),\(lon)" } else { query = address }
            guard !query.isEmpty,
                  let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let url = URL(string: "https://www.google.com/maps/search/?api=1&query=\(encoded)") else {
                reply(id: id, error: "Địa điểm chưa có tọa độ hoặc địa chỉ."); return
            }
            UIApplication.shared.open(url) { opened in self.reply(id: id, data: ["opened": opened]) }

        case "share":
            let dict = data as? [String: Any] ?? [:]
            let text = dict["text"] as? String ?? ""
            guard !text.isEmpty else { reply(id: id, error: "Không có nội dung để chia sẻ."); return }
            let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
            if let pop = sheet.popoverPresentationController {
                pop.sourceView = view
                pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            }
            present(sheet, animated: true)
            reply(id: id, data: ["opened": true])

        case "export":
            guard let object = data as? [String: Any] else {
                reply(id: id, error: "Dữ liệu xuất không hợp lệ."); return
            }
            do {
                let url = try StateStore.shared.exportData(object)
                let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                if let pop = sheet.popoverPresentationController {
                    pop.sourceView = view
                    pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
                }
                present(sheet, animated: true)
                reply(id: id, data: ["opened": true])
            } catch { reply(id: id, error: error.localizedDescription) }

        default:
            reply(id: id, error: "Hành động native chưa được hỗ trợ: \(action)")
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pendingLocationRequestId != nil else { return }
        if manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse {
            manager.requestLocation()
        } else if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            if let id = pendingLocationRequestId { reply(id: id, error: "Quyền vị trí đang bị tắt.") }
            pendingLocationRequestId = nil
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let id = pendingLocationRequestId, let loc = locations.last else { return }
        pendingLocationRequestId = nil
        reply(id: id, data: [
            "lat": loc.coordinate.latitude,
            "lon": loc.coordinate.longitude,
            "accuracy": loc.horizontalAccuracy
        ])
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard let id = pendingLocationRequestId else { return }
        pendingLocationRequestId = nil
        reply(id: id, error: "Không lấy được vị trí: \(error.localizedDescription)")
    }

    private func applyNativeTheme(_ rawTheme: String, animated: Bool) {
        let theme = rawTheme.isEmpty ? "glass" : rawTheme.lowercased()
        activeTheme = theme
        let palette = PremiumThemePalette.named(theme)
        ambientView.apply(theme: theme, animated: animated)
        lightStatusBar = palette.prefersLightStatusBar
        setNeedsStatusBarAppearanceUpdate()
    }

    private func reply(id: String, data: Any) {
        send(["id": id, "ok": true, "data": data])
    }

    private func reply(id: String, error: String) {
        send(["id": id, "ok": false, "error": error])
    }

    private func send(_ payload: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else { return }
        DispatchQueue.main.async {
            self.webView.evaluateJavaScript("window.Native && window.Native.receive(\(json));")
        }
    }

    private func showError(_ text: String) {
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private static let hostScript = #"""
    (() => {
      if (window.__hendiNativeHostInstalled) return;
      window.__hendiNativeHostInstalled = true;
      const send = payload => { try { window.webkit?.messageHandlers?.visuals?.postMessage(payload); } catch (_) {} };
      const install = () => {
        document.body?.classList.add('native-premium-host');
        send({type:'theme', theme:'glass'});
        document.addEventListener('click', e => {
          const el = e.target instanceof Element ? e.target.closest('button,.chip,.plan-card,.category-card,.place-card') : null;
          if (el) send({type:'haptic', style: el.classList.contains('primary') ? 'soft' : 'selection'});
        }, {passive:true});
      };
      if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', install, {once:true});
      else install();
    })();
    """#
}
