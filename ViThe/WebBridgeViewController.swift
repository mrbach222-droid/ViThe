import UIKit
import WebKit
import UserNotifications
import CoreLocation

final class HenDiWebView: WKWebView {
    override var inputAssistantItem: UITextInputAssistantItem {
        let item = super.inputAssistantItem
        item.leadingBarButtonGroups = []
        item.trailingBarButtonGroups = []
        return item
    }
}

final class WebBridgeViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, CLLocationManagerDelegate {
    private let ambientView = PremiumAmbientView()
    private var webView: WKWebView!
    private var lightStatusBar = false
    private var activeTheme = "rose"
    private let locationManager = CLLocationManager()
    private var pendingLocationRequestId: String?
    private var pendingPlanId: String?
    private var lastKnownLocation: CLLocation?
    private var locationTimeoutWorkItem: DispatchWorkItem?
    private var isModalOpen = false
    private var isKeyboardOpen = false
    private let appPink = UIColor(red: 1.0, green: 201.0/255.0, blue: 201.0/255.0, alpha: 1.0)
    private let modalDim = UIColor(red: 187.0/255.0, green: 147.0/255.0, blue: 148.0/255.0, alpha: 1.0)

    override var preferredStatusBarStyle: UIStatusBarStyle {
        lightStatusBar ? .lightContent : .darkContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = appPink

        ambientView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ambientView)
        ambientView.apply(theme: "rose", animated: false)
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

        let web = HenDiWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = false
        web.allowsLinkPreview = false
        web.isOpaque = true
        web.backgroundColor = appPink
        web.underPageBackgroundColor = appPink
        web.scrollView.backgroundColor = appPink
        web.alpha = 0
        web.scrollView.bounces = true
        web.scrollView.alwaysBounceVertical = true
        web.scrollView.keyboardDismissMode = .interactive
        web.scrollView.showsVerticalScrollIndicator = false
        web.inputAssistantItem.leadingBarButtonGroups = []
        web.inputAssistantItem.trailingBarButtonGroups = []
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        webView = web

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChangeFrame(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardDidShow(_:)), name: UIResponder.keyboardDidShowNotification, object: nil)

        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = kCLDistanceFilterNone
        warmLocationIfAllowed()

        guard let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "hendi_web") else {
            showError("Không tìm thấy hendi_web/index.html trong ứng dụng.")
            return
        }
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "hendi")
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "visuals")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        applyNativeTheme("rose", animated: false)
        UIView.animate(withDuration: 0.12) { webView.alpha = 1 }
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
            if type == "modal" {
                isModalOpen = body["open"] as? Bool ?? false
                updateNativeBackdrop()
            }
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

        case "fetchText":
            let dict = data as? [String: Any] ?? [:]
            guard let raw = dict["url"] as? String,
                  let url = URL(string: raw),
                  url.scheme?.lowercased() == "https",
                  let host = url.host?.lowercased() else {
                reply(id: id, error: "URL không hợp lệ."); return
            }
            let allowedHosts = [
                "cityguide.vn", "www.cityguide.vn",
                "sovhtt.hanoi.gov.vn", "thanglong.chinhphu.vn",
                "hanoigrapevine.com", "www.hanoigrapevine.com",
                "www.vanmieu.gov.vn", "vanmieu.gov.vn",
                "raw.githubusercontent.com"
            ]
            guard allowedHosts.contains(host) else {
                reply(id: id, error: "Nguồn trend chưa được cho phép."); return
            }
            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            request.cachePolicy = .reloadRevalidatingCacheData
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
            URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
                guard let self else { return }
                if let error { self.reply(id: id, error: "Không tải được trend: \(error.localizedDescription)"); return }
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                      let data, let text = String(data: data, encoding: .utf8) else {
                    self.reply(id: id, error: "Nguồn trend trả về dữ liệu không hợp lệ."); return
                }
                self.reply(id: id, data: [
                    "text": text,
                    "status": http.statusCode,
                    "url": url.absoluteString
                ])
            }.resume()

        case "getLocation":
            requestFastLocation(id: id)

        case "openURL":
            let dict = data as? [String: Any] ?? [:]
            guard let raw = dict["url"] as? String,
                  let url = URL(string: raw),
                  url.scheme?.lowercased() == "https" else {
                reply(id: id, error: "Liên kết không hợp lệ."); return
            }
            UIApplication.shared.open(url) { opened in
                self.reply(id: id, data: ["opened": opened])
            }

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

    @objc private func keyboardWillChangeFrame(_ note: Notification) {
        guard let value = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
        let screenFrame = value.cgRectValue
        let localFrame = view.convert(screenFrame, from: nil)
        let overlap = max(0, view.bounds.maxY - localFrame.minY)
        let open = overlap > 80
        isKeyboardOpen = open
        updateNativeBackdrop()
        clearKeyboardAssistantBars()

        let visibleHeight = max(0, min(view.bounds.height, localFrame.minY))
        let openJS = open ? "true" : "false"
        let js = "window.HenDiNativeKeyboard && window.HenDiNativeKeyboard.set(\(openJS), \(overlap), \(visibleHeight));"
        webView?.evaluateJavaScript(js)
    }

    @objc private func keyboardDidShow(_ note: Notification) {
        isKeyboardOpen = true
        clearKeyboardAssistantBars()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.clearKeyboardAssistantBars()
        }
        updateNativeBackdrop()
    }

    @objc private func keyboardWillHide(_ note: Notification) {
        isKeyboardOpen = false
        updateNativeBackdrop()
        webView?.evaluateJavaScript("window.HenDiNativeKeyboard && window.HenDiNativeKeyboard.set(false, 0, window.innerHeight);")
    }

    private func updateNativeBackdrop() {
        // While the keyboard is visible, force the entire native surface behind WKWebView
        // to the modal dim color as well. This covers the Home Indicator / safe-area strip
        // during WebKit's one-frame viewport resize even if modal state arrives slightly later.
        let color = (isModalOpen || isKeyboardOpen) ? modalDim : appPink
        view.backgroundColor = color
        webView?.backgroundColor = color
        webView?.underPageBackgroundColor = color
        webView?.scrollView.backgroundColor = color
    }

    private func clearKeyboardAssistantBars() {
        guard let webView else { return }
        func clear(_ responder: UIResponder) {
            responder.inputAssistantItem.leadingBarButtonGroups = []
            responder.inputAssistantItem.trailingBarButtonGroups = []
        }
        clear(webView)
        func walk(_ view: UIView) {
            clear(view)
            view.subviews.forEach(walk)
        }
        walk(webView.scrollView)
    }

    private func warmLocationIfAllowed() {
        let status = locationManager.authorizationStatus
        guard status == .authorizedAlways || status == .authorizedWhenInUse else { return }
        locationManager.startUpdatingLocation()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            guard let self, self.pendingLocationRequestId == nil else { return }
            self.locationManager.stopUpdatingLocation()
        }
    }

    private func requestFastLocation(id: String) {
        pendingLocationRequestId = id
        locationTimeoutWorkItem?.cancel()

        let status = locationManager.authorizationStatus
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
            return
        }
        guard status == .authorizedAlways || status == .authorizedWhenInUse else {
            reply(id: id, error: "Chưa được cấp quyền vị trí.")
            pendingLocationRequestId = nil
            return
        }

        let now = Date()
        let candidates = [locationManager.location, lastKnownLocation].compactMap { $0 }
        if let cached = candidates
            .filter({ $0.horizontalAccuracy >= 0 && now.timeIntervalSince($0.timestamp) <= 20 })
            .sorted(by: { $0.horizontalAccuracy < $1.horizontalAccuracy })
            .first,
           cached.horizontalAccuracy <= 100 {
            finishLocation(cached, id: id)
            warmLocationIfAllowed()
            return
        }

        locationManager.startUpdatingLocation()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let pendingId = self.pendingLocationRequestId else { return }
            let fallback = [self.locationManager.location, self.lastKnownLocation]
                .compactMap { $0 }
                .filter { $0.horizontalAccuracy >= 0 }
                .sorted(by: { $0.horizontalAccuracy < $1.horizontalAccuracy })
                .first
            if let fallback {
                self.finishLocation(fallback, id: pendingId)
            } else {
                self.pendingLocationRequestId = nil
                self.locationManager.stopUpdatingLocation()
                self.reply(id: pendingId, error: "Chưa lấy được vị trí. Hãy thử lại.")
            }
        }
        locationTimeoutWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: work)
    }

    private func finishLocation(_ location: CLLocation, id: String) {
        locationTimeoutWorkItem?.cancel()
        locationTimeoutWorkItem = nil
        lastKnownLocation = location
        pendingLocationRequestId = nil
        locationManager.stopUpdatingLocation()
        reply(id: id, data: [
            "lat": location.coordinate.latitude,
            "lon": location.coordinate.longitude,
            "accuracy": location.horizontalAccuracy
        ])
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse {
            if let id = pendingLocationRequestId {
                requestFastLocation(id: id)
            } else {
                warmLocationIfAllowed()
            }
        } else if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            if let id = pendingLocationRequestId { reply(id: id, error: "Quyền vị trí đang bị tắt.") }
            pendingLocationRequestId = nil
            locationTimeoutWorkItem?.cancel()
            locationTimeoutWorkItem = nil
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last, loc.horizontalAccuracy >= 0 else { return }
        lastKnownLocation = loc

        guard let id = pendingLocationRequestId else {
            if loc.horizontalAccuracy <= 100 { manager.stopUpdatingLocation() }
            return
        }

        let fresh = abs(loc.timestamp.timeIntervalSinceNow) <= 10
        if fresh && loc.horizontalAccuracy <= 80 {
            finishLocation(loc, id: id)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard let id = pendingLocationRequestId else { return }
        if let cached = lastKnownLocation {
            finishLocation(cached, id: id)
            return
        }
        pendingLocationRequestId = nil
        locationTimeoutWorkItem?.cancel()
        locationTimeoutWorkItem = nil
        manager.stopUpdatingLocation()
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
        send({type:'theme', theme:'rose'});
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
