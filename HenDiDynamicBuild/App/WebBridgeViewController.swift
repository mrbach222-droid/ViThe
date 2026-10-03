import ActivityKit
import CoreLocation
import UIKit
import WebKit

final class WebBridgeViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
    private var webView: WKWebView!
    private var pendingPlanID: String?
    private var keyboardObservers: [NSObjectProtocol] = []

    override var preferredStatusBarStyle: UIStatusBarStyle { .darkContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 1.0, green: 0.91, blue: 0.94, alpha: 1)

        let controller = WKUserContentController()
        controller.add(self, name: "hendi")
        controller.add(self, name: "visuals")
        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        installKeyboardObservers()
        keyboardObservers.append(
            NotificationCenter.default.addObserver(
                forName: Notification.Name("HenDiSmartScheduleDidChange"),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.refreshSmartStateFromNative()
            }
        )
        keyboardObservers.append(
            NotificationCenter.default.addObserver(
                forName: Notification.Name("HenDiNeedsAlwaysLocation"),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.showAlwaysLocationHelp()
            }
        )
        loadWeb()
    }

    deinit {
        keyboardObservers.forEach(NotificationCenter.default.removeObserver)
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "hendi")
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "visuals")
    }

    private func loadWeb() {
        guard let root = Bundle.main.url(forResource: "hendi_web", withExtension: nil),
              let index = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "hendi_web") else {
            showError("Không tìm thấy hendi_web/index.html trong gói ứng dụng.")
            return
        }
        webView.loadFileURL(index, allowingReadAccessTo: root)
    }

    private func showError(_ text: String) {
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.textAlignment = .center
        label.frame = view.bounds.insetBy(dx: 30, dy: 100)
        view.addSubview(label)
    }

    private func showAlwaysLocationHelp() {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(
            title: "Cho phép vị trí “Luôn luôn”",
            message: "Để Hẹn Đi tự đổi “Đang đến” thành “✓ Đã đến” khi bạn đang dùng Google Maps hoặc khóa màn hình, hãy cho phép Vị trí = Luôn luôn và bật Vị trí chính xác.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Để sau", style: .cancel))
        alert.addAction(UIAlertAction(title: "Mở Cài đặt", style: .default) { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard presentedViewController == nil else {
            completionHandler(false)
            return
        }

        let alert = UIAlertController(
            title: "Hẹn Đi",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in
            completionHandler(false)
        })
        alert.addAction(UIAlertAction(title: "Xóa", style: .destructive) { _ in
            completionHandler(true)
        })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard presentedViewController == nil else {
            completionHandler()
            return
        }

        let alert = UIAlertController(
            title: "Hẹn Đi",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler()
        })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let id = pendingPlanID {
            pendingPlanID = nil
            openPlan(id)
        }
        syncDynamicIslandFromWeb()
    }

    func openPlan(_ id: String) {
        pendingPlanID = id
        guard webView.url != nil else { return }
        let quoted = jsonString(id)
        webView.evaluateJavaScript("window.HenDiApp && window.HenDiApp.openPlanById(\(quoted));")
        pendingPlanID = nil
    }

    func syncDynamicIslandFromWeb() {
        guard webView?.url != nil else { return }
        webView.evaluateJavaScript("window.HenDiDynamic && window.HenDiDynamic.sync && window.HenDiDynamic.sync();")
    }

    func refreshSmartStateFromNative() {
        guard webView?.url != nil else { return }
        webView.evaluateJavaScript("window.HenDiSmart && window.HenDiSmart.refresh && window.HenDiSmart.refresh();")
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "visuals" {
            handleVisual(message.body)
            return
        }
        guard message.name == "hendi",
              let body = message.body as? [String: Any],
              let id = body["id"] as? String,
              let action = body["action"] as? String else { return }
        let data = body["data"]

        switch action {
        case "load":
            reply(id: id, data: StateStore.shared.loadObject())
        case "save":
            guard let obj = data as? [String: Any] else {
                reply(id: id, error: "Dữ liệu lưu không hợp lệ.")
                return
            }
            do {
                try StateStore.shared.saveObject(obj)
                reply(id: id, data: ["saved": true])
            } catch {
                reply(id: id, error: error.localizedDescription)
            }
        case "haptic":
            let style = (data as? [String: Any])?["style"] as? String ?? "selection"
            fireHaptic(style)
            reply(id: id, data: ["fired": true])
        case "fetchText":
            guard let s = (data as? [String: Any])?["url"] as? String, let url = URL(string: s) else {
                reply(id: id, error: "URL không hợp lệ.")
                return
            }
            URLSession.shared.dataTask(with: url) { [weak self] d, r, e in
                if let e {
                    self?.reply(id: id, error: e.localizedDescription)
                    return
                }
                guard let d, let text = String(data: d, encoding: .utf8) else {
                    self?.reply(id: id, error: "Không đọc được nội dung.")
                    return
                }
                let status = (r as? HTTPURLResponse)?.statusCode ?? 200
                self?.reply(id: id, data: ["text": text, "status": status, "url": r?.url?.absoluteString ?? s])
            }.resume()
        case "openURL":
            guard let s = (data as? [String: Any])?["url"] as? String, let url = URL(string: s) else {
                reply(id: id, error: "URL không hợp lệ.")
                return
            }
            DispatchQueue.main.async {
                UIApplication.shared.open(url)
                self.reply(id: id, data: ["opened": true])
            }
        case "getLocation":
            LocationBroker.shared.request { [weak self] result in
                switch result {
                case .success(let loc):
                    self?.reply(id: id, data: [
                        "lat": loc.coordinate.latitude,
                        "lon": loc.coordinate.longitude,
                        "accuracy": loc.horizontalAccuracy
                    ])
                case .failure(let e):
                    self?.reply(id: id, error: e.localizedDescription)
                }
            }
        case "getLocationContext":
            LocationBroker.shared.requestContext { [weak self] result in
                switch result {
                case .success(let value):
                    self?.reply(id: id, data: value)
                case .failure(let e):
                    self?.reply(id: id, error: e.localizedDescription)
                }
            }
        case "generateOnlinePlan":
            let options = data as? [String: Any] ?? [:]
            LocationBroker.shared.request { [weak self] result in
                switch result {
                case .failure(let e):
                    self?.reply(id: id, error: e.localizedDescription)
                case .success(let location):
                    Task {
                        do {
                            let value = try await OnlinePlanService.shared.generate(origin: location, options: options)
                            self?.reply(id: id, data: value)
                        } catch {
                            self?.reply(id: id, error: error.localizedDescription)
                        }
                    }
                }
            }
        case "socialConfigure":
            do {
                let value = try FirebaseSyncService.shared.configure(data as? [String: Any] ?? [:])
                reply(id: id, data: value)
            } catch {
                reply(id: id, error: error.localizedDescription)
            }
        case "socialClear":
            reply(id: id, data: FirebaseSyncService.shared.clear())
        case "socialStatus":
            reply(id: id, data: FirebaseSyncService.shared.status())
        case "socialPushPlan":
            guard let plan = data as? [String: Any] else {
                reply(id: id, error: "Plan chia sẻ không hợp lệ.")
                return
            }
            Task {
                do { self.reply(id: id, data: try await FirebaseSyncService.shared.pushPlan(plan)) }
                catch { self.reply(id: id, error: error.localizedDescription) }
            }
        case "socialDeletePlan":
            guard let planID = (data as? [String: Any])?["planId"] as? String else {
                reply(id: id, error: "Thiếu planId.")
                return
            }
            Task {
                do { self.reply(id: id, data: try await FirebaseSyncService.shared.deletePlan(planID)) }
                catch { self.reply(id: id, error: error.localizedDescription) }
            }
        case "socialMarkVisited":
            let obj = data as? [String: Any] ?? [:]
            guard let planID = obj["planId"] as? String else {
                reply(id: id, error: "Thiếu planId.")
                return
            }
            Task {
                do {
                    self.reply(
                        id: id,
                        data: try await FirebaseSyncService.shared.markVisited(
                            planID: planID,
                            title: obj["title"] as? String
                        )
                    )
                } catch {
                    self.reply(id: id, error: error.localizedDescription)
                }
            }
        case "socialUnmarkVisited":
            guard let planID = (data as? [String: Any])?["planId"] as? String else {
                reply(id: id, error: "Thiếu planId.")
                return
            }
            Task {
                do { self.reply(id: id, data: try await FirebaseSyncService.shared.unmarkVisited(planID: planID)) }
                catch { self.reply(id: id, error: error.localizedDescription) }
            }
        case "socialFetch":
            Task {
                do { self.reply(id: id, data: try await FirebaseSyncService.shared.fetchSharedData()) }
                catch { self.reply(id: id, error: error.localizedDescription) }
            }
        case "openMap":
            openMap(data as? [String: Any] ?? [:])
            reply(id: id, data: ["opened": true])
        case "share":
            let text = (data as? [String: Any])?["text"] as? String ?? ""
            presentShare([text])
            reply(id: id, data: ["opened": true])
        case "export":
            guard let obj = data as? [String: Any] else {
                reply(id: id, error: "Dữ liệu xuất không hợp lệ.")
                return
            }
            do {
                presentShare([try StateStore.shared.exportData(obj)])
                reply(id: id, data: ["opened": true])
            } catch {
                reply(id: id, error: error.localizedDescription)
            }
        case "enableNotifications":
            NotificationScheduler.shared.requestPermission { ok in
                self.reply(id: id, data: ["granted": ok])
            }
        case "notificationStatus":
            NotificationScheduler.shared.status { value in
                self.reply(id: id, data: value)
            }
        case "systemStatus":
            let obj = data as? [String: Any] ?? [:]
            let appointmentID = obj["appointmentId"] as? String ?? ""
            let locationManager = CLLocationManager()
            let locationAuthorization: String
            switch locationManager.authorizationStatus {
            case .authorizedAlways: locationAuthorization = "always"
            case .authorizedWhenInUse: locationAuthorization = "whenInUse"
            case .denied: locationAuthorization = "denied"
            case .restricted: locationAuthorization = "restricted"
            case .notDetermined: locationAuthorization = "notDetermined"
            @unknown default: locationAuthorization = "unknown"
            }

            NotificationScheduler.shared.status { status in
                var value = status
                value["liveActivitiesEnabled"] = ActivityAuthorizationInfo().areActivitiesEnabled
                let activities = Activity<HenDiActivityAttributes>.activities
                value["activeLiveActivities"] = activities.count
                value["matchingLiveActivity"] = !appointmentID.isEmpty && activities.contains {
                    $0.attributes.appointmentID == appointmentID
                }
                value["locationAuthorization"] = locationAuthorization
                if #available(iOS 14.0, *) {
                    value["preciseLocation"] = locationManager.accuracyAuthorization == .fullAccuracy
                } else {
                    value["preciseLocation"] = true
                }
                self.reply(id: id, data: value)
            }
        case "syncNotifications":
            let state = StateStore.shared.loadObject()
            NotificationScheduler.shared.sync(state: state) { result in
                switch result {
                case .success(let n): self.reply(id: id, data: ["scheduled": n])
                case .failure(let e): self.reply(id: id, error: e.localizedDescription)
                }
            }
        case "testNotification":
            NotificationScheduler.shared.scheduleTest { result in
                switch result {
                case .success(let n): self.reply(id: id, data: ["scheduled": n])
                case .failure(let e): self.reply(id: id, error: e.localizedDescription)
                }
            }
        case "syncLiveActivity":
            guard let obj = data as? [String: Any] else {
                reply(id: id, error: "Timeline không hợp lệ.")
                return
            }
            DynamicIslandManager.shared.sync(object: obj) { result in
                switch result {
                case .success(let value): self.reply(id: id, data: value)
                case .failure(let e): self.reply(id: id, error: e.localizedDescription)
                }
            }
        case "refreshLiveActivity":
            DynamicIslandManager.shared.refreshFromDisk { value in
                self.reply(id: id, data: value)
            }
        case "endLiveActivityForPlan":
            guard let obj = data as? [String: Any],
                  let planID = obj["planId"] as? String,
                  !planID.isEmpty else {
                reply(id: id, error: "Thiếu planId.")
                return
            }
            Task {
                await DynamicIslandManager.shared.end(planID: planID)
                self.reply(id: id, data: ["ended": true, "planId": planID])
            }
        case "endLiveActivity":
            Task {
                await DynamicIslandManager.shared.endAll()
                self.reply(id: id, data: ["ended": true])
            }
        default:
            reply(id: id, error: "Không hỗ trợ \(action)")
        }
    }

    private func handleVisual(_ body: Any) {
        guard let obj = body as? [String: Any] else { return }
        if obj["type"] as? String == "haptic" {
            fireHaptic(obj["style"] as? String ?? "selection")
        }
    }

    private func fireHaptic(_ style: String) {
        DispatchQueue.main.async {
            if style == "selection" {
                UISelectionFeedbackGenerator().selectionChanged()
            } else {
                let feedback: UIImpactFeedbackGenerator.FeedbackStyle = style == "soft" ? .soft : .light
                UIImpactFeedbackGenerator(style: feedback).impactOccurred()
            }
        }
    }

    private func openMap(_ obj: [String: Any]) {
        var query = ""
        if let lat = obj["lat"] as? Double, let lon = obj["lon"] as? Double {
            query = "\(lat),\(lon)"
        } else {
            query = (obj["address"] as? String) ?? (obj["name"] as? String) ?? ""
        }
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let google = URL(string: "comgooglemaps://?q=\(encoded)")
        let web = URL(string: "https://www.google.com/maps/search/?api=1&query=\(encoded)")
        DispatchQueue.main.async {
            if let google, UIApplication.shared.canOpenURL(google) {
                UIApplication.shared.open(google)
            } else if let web {
                UIApplication.shared.open(web)
            }
        }
    }

    private func presentShare(_ items: [Any]) {
        DispatchQueue.main.async {
            let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let pop = vc.popoverPresentationController {
                pop.sourceView = self.view
                pop.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY - 60, width: 1, height: 1)
            }
            self.present(vc, animated: true)
        }
    }

    private func jsonString(_ text: String) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: [text]),
              let s = String(data: d, encoding: .utf8) else { return "\"\"" }
        return String(s.dropFirst().dropLast())
    }

    private func reply(id: String, data: Any) {
        send(["id": id, "ok": true, "data": data])
    }

    private func reply(id: String, error: String) {
        send(["id": id, "ok": false, "error": error])
    }

    private func send(_ payload: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(payload),
              let d = try? JSONSerialization.data(withJSONObject: payload),
              let s = String(data: d, encoding: .utf8) else { return }
        DispatchQueue.main.async {
            self.webView?.evaluateJavaScript("window.Native && window.Native.receive(\(s));")
        }
    }

    private func installKeyboardObservers() {
        let center = NotificationCenter.default
        keyboardObservers.append(center.addObserver(
            forName: UIResponder.keyboardWillChangeFrameNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            self?.keyboardChanged(note)
        })
        keyboardObservers.append(center.addObserver(
            forName: UIResponder.keyboardWillHideNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.setKeyboard(open: false, height: 0)
        })
    }

    private func keyboardChanged(_ note: Notification) {
        guard let frame = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        let local = view.convert(frame, from: nil)
        let height = max(0, view.bounds.maxY - local.minY)
        setKeyboard(open: height > 10, height: height)
    }

    private func setKeyboard(open: Bool, height: CGFloat) {
        let visible = max(1, view.bounds.height - height)
        webView.evaluateJavaScript(
            "window.HenDiNativeKeyboard && window.HenDiNativeKeyboard.set(\(open ? "true" : "false"), \(height), \(visible));"
        )
    }
}
