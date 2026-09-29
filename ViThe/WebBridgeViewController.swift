import UIKit
import WebKit
import UserNotifications
import UniformTypeIdentifiers

final class WebBridgeViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, UIDocumentPickerDelegate {
    private enum PickerPurpose {
        case folder
        case importBackup
    }

    private let ambientView = PremiumAmbientView()
    private var webView: WKWebView!
    private var pickerReplyID: String?
    private var pickerPurpose: PickerPurpose?
    private var pendingCustomerID: String?
    private var lightStatusBar = false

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
        controller.add(self, name: "debtmanager")
        controller.add(self, name: "visuals")

        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = false
        web.allowsLinkPreview = false
        web.isOpaque = false
        let appBackground = UIColor(red: 238.0/255.0, green: 248.0/255.0, blue: 246.0/255.0, alpha: 1)
        web.backgroundColor = appBackground
        web.underPageBackgroundColor = appBackground
        web.scrollView.backgroundColor = appBackground
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.bounces = false
        web.scrollView.alwaysBounceVertical = false
        web.scrollView.alwaysBounceHorizontal = false
        web.scrollView.isDirectionalLockEnabled = true
        web.scrollView.keyboardDismissMode = .interactive
        web.scrollView.showsVerticalScrollIndicator = false
        web.scrollView.showsHorizontalScrollIndicator = false

        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        webView = web
        LocationService.shared.warmUp()

        guard let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "web") else {
            showError("Không tìm thấy giao diện Quản Lý Khách Nợ.")
            return
        }
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    deinit {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "debtmanager")
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "visuals")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let customerID = pendingCustomerID {
            pendingCustomerID = nil
            openCustomerFromNotification(customerID)
        }
    }

    func openCustomerFromNotification(_ customerID: String) {
        guard isViewLoaded, webView != nil else {
            pendingCustomerID = customerID
            return
        }
        let escaped = customerID.replacingOccurrences(of: "\\", with: "\\\\")
                                .replacingOccurrences(of: "'", with: "\\'")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.webView.evaluateJavaScript("window.DebtApp && window.DebtApp.openCustomerFromNative('\(escaped)');")
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "visuals" {
            if let body = message.body as? [String: Any],
               let type = body["type"] as? String,
               type == "haptic" {
                PremiumHaptics.fire(body["style"] as? String ?? "selection")
            }
            return
        }

        guard message.name == "debtmanager",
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
            let dict = data as? [String: Any]
            PremiumHaptics.fire(dict?["style"] as? String ?? "selection")
            reply(id: id, data: ["fired": true])

        case "enableNotifications":
            NotificationScheduler.shared.requestPermission { granted in
                self.reply(id: id, data: ["granted": granted])
            }

        case "notificationStatus":
            NotificationScheduler.shared.status { value in self.reply(id: id, data: value) }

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
            NotificationScheduler.shared.scheduleFourTests { result in
                switch result {
                case .success(let count): self.reply(id: id, data: ["scheduled": count, "after": 10])
                case .failure(let error): self.reply(id: id, error: error.localizedDescription)
                }
            }

        case "openNotificationSettings":
            guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else {
                reply(id: id, error: "Không mở được cài đặt thông báo."); return
            }
            UIApplication.shared.open(url)
            reply(id: id, data: ["opened": true])

        case "warmLocation":
            LocationService.shared.warmUp()
            reply(id: id, data: ["warming": true])

        case "getCurrentLocation":
            LocationService.shared.request { result in
                switch result {
                case .success(let loc):
                    self.reply(id: id, data: [
                        "lat": loc.coordinate.latitude,
                        "lon": loc.coordinate.longitude,
                        "accuracy": loc.horizontalAccuracy,
                        "timestamp": ISO8601DateFormatter().string(from: loc.timestamp)
                    ])
                case .failure(let error):
                    self.reply(id: id, error: error.localizedDescription)
                }
            }

        case "openMaps":
            guard let dict = data as? [String: Any],
                  let lat = Self.number(dict["lat"]),
                  let lon = Self.number(dict["lon"]) else {
                reply(id: id, error: "Tọa độ không hợp lệ."); return
            }
            openGoogleMaps(lat: lat, lon: lon, id: id)

        case "driveStatus":
            reply(id: id, data: [
                "configured": BackupFolderStore.shared.isConfigured,
                "name": BackupFolderStore.shared.displayName()
            ])

        case "chooseBackupFolder":
            pickerReplyID = id
            pickerPurpose = .folder
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
            picker.delegate = self
            picker.allowsMultipleSelection = false
            present(picker, animated: true)

        case "backupNow":
            do {
                let state = try StateStore.shared.loadObject()
                let url = try BackupFolderStore.shared.backup(state: state)
                reply(id: id, data: ["saved": true, "name": url.lastPathComponent])
            } catch { reply(id: id, error: error.localizedDescription) }

        case "saveMedia":
            guard let dict = data as? [String: Any],
                  let raw = dict["base64"] as? String,
                  let customerID = dict["customerId"] as? String else {
                reply(id: id, error: "Ảnh không hợp lệ."); return
            }
            let clean = raw.contains(",") ? String(raw.split(separator: ",", maxSplits: 1)[1]) : raw
            guard let bytes = Data(base64Encoded: clean) else {
                reply(id: id, error: "Không đọc được dữ liệu ảnh."); return
            }
            do {
                let result = try BackupFolderStore.shared.saveMedia(bytes, customerId: customerID)
                reply(id: id, data: result)
            } catch { reply(id: id, error: error.localizedDescription) }


        case "loadMedia":
            guard let dict = data as? [String: Any],
                  let ref = dict["ref"] as? String else {
                reply(id: id, error: "Thiếu đường dẫn ảnh."); return
            }
            let storage = dict["storage"] as? String ?? "local"
            do {
                let bytes = try BackupFolderStore.shared.loadMedia(ref: ref, storage: storage)
                let dataURL = "data:image/jpeg;base64," + bytes.base64EncodedString()
                reply(id: id, data: ["dataUrl": dataURL])
            } catch {
                reply(id: id, error: error.localizedDescription)
            }


        case "exportDriveBackup":
            sendTransferProgress(
                kind: "backup",
                percent: 3,
                title: "Đang sao lưu",
                detail: "Đang chuẩn bị dữ liệu…"
            )
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let url = try BackupPackageStore.shared.createBackup { percent, detail in
                        self.sendTransferProgress(
                            kind: "backup",
                            percent: percent,
                            title: "Đang sao lưu",
                            detail: detail
                        )
                    }
                    DispatchQueue.main.async {
                        self.sendTransferProgress(
                            kind: "backup",
                            percent: 72,
                            title: "Đang sao lưu",
                            detail: "Chọn Google Drive trong bảng chia sẻ để lưu file."
                        )
                        self.presentBackupShare(url: url, replyID: id)
                    }
                } catch {
                    self.reply(id: id, error: error.localizedDescription)
                }
            }

        case "restoreDriveBackup":
            pickerReplyID = id
            pickerPurpose = .importBackup
            sendTransferProgress(
                kind: "restore",
                percent: 3,
                title: "Khôi phục dữ liệu",
                detail: "Chọn file backup từ Google Drive."
            )
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.json], asCopy: true)
            picker.delegate = self
            picker.allowsMultipleSelection = false
            present(picker, animated: true)

        case "exportCSV":
            do {
                let state = try StateStore.shared.loadObject()
                let url = try StateStore.shared.exportCSV(state)
                share(url: url)
                reply(id: id, data: ["opened": true])
            } catch { reply(id: id, error: error.localizedDescription) }

        case "exportJSON":
            do {
                let state = try StateStore.shared.loadObject()
                let url = try StateStore.shared.exportJSON(state)
                share(url: url)
                reply(id: id, data: ["opened": true])
            } catch { reply(id: id, error: error.localizedDescription) }

        default:
            reply(id: id, error: "Hành động native chưa được hỗ trợ: \(action)")
        }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let id = pickerReplyID else { return }
        let purpose = pickerPurpose
        pickerReplyID = nil
        pickerPurpose = nil

        guard let url = urls.first else {
            reply(id: id, data: ["cancelled": true]); return
        }

        switch purpose {
        case .folder:
            do {
                try BackupFolderStore.shared.setFolder(url)
                reply(id: id, data: ["configured": true, "name": url.lastPathComponent])
            } catch {
                reply(id: id, error: error.localizedDescription)
            }

        case .importBackup:
            sendTransferProgress(
                kind: "restore",
                percent: 10,
                title: "Khôi phục dữ liệu",
                detail: "Đang mở file backup…"
            )
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let (state, mediaCount) = try BackupPackageStore.shared.restoreBackup(from: url) { percent, detail in
                        self.sendTransferProgress(
                            kind: "restore",
                            percent: percent,
                            title: "Khôi phục dữ liệu",
                            detail: detail
                        )
                    }

                    let customerCount = (state["customers"] as? [[String: Any]])?.count ?? 0
                    DispatchQueue.main.async {
                        NotificationScheduler.shared.sync(state: state) { _ in
                            self.sendTransferProgress(
                                kind: "restore",
                                percent: 100,
                                title: "Khôi phục thành công",
                                detail: "Đã khôi phục \(customerCount) khách hàng và \(mediaCount) ảnh."
                            )
                            self.reply(id: id, data: [
                                "restored": true,
                                "customers": customerCount,
                                "media": mediaCount,
                                "state": state
                            ])
                        }
                    }
                } catch {
                    self.reply(id: id, error: error.localizedDescription)
                }
            }

        case .none:
            reply(id: id, data: ["cancelled": true])
        }
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        guard let id = pickerReplyID else { return }
        let purpose = pickerPurpose
        pickerReplyID = nil
        pickerPurpose = nil
        if case .importBackup = purpose {
            sendTransferProgress(
                kind: "restore",
                percent: 0,
                title: "Đã hủy khôi phục",
                detail: "Dữ liệu hiện tại không thay đổi."
            )
        }
        reply(id: id, data: ["cancelled": true])
    }

    private func presentBackupShare(url: URL, replyID: String) {
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }

        sheet.completionWithItemsHandler = { _, completed, _, error in
            if let error {
                self.reply(id: replyID, error: error.localizedDescription)
                return
            }

            if completed {
                self.sendTransferProgress(
                    kind: "backup",
                    percent: 100,
                    title: "Sao lưu thành công",
                    detail: "Bản sao lưu đã được gửi tới nơi bạn chọn."
                )
                self.reply(id: replyID, data: [
                    "saved": true,
                    "name": url.lastPathComponent
                ])
            } else {
                self.sendTransferProgress(
                    kind: "backup",
                    percent: 0,
                    title: "Đã hủy sao lưu",
                    detail: "Chưa có file nào được lưu."
                )
                self.reply(id: replyID, data: ["cancelled": true])
            }
        }

        present(sheet, animated: true)
    }

    private func sendTransferProgress(kind: String, percent: Int, title: String, detail: String) {
        let payload: [String: Any] = [
            "kind": kind,
            "percent": max(0, min(100, percent)),
            "title": title,
            "detail": detail
        ]
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else { return }

        DispatchQueue.main.async {
            self.webView.evaluateJavaScript(
                "window.DebtApp && window.DebtApp.nativeTransferProgress(\(json));"
            )
        }
    }

    private func openGoogleMaps(lat: Double, lon: Double, id: String) {
        let appString = "comgooglemaps://?daddr=\(lat),\(lon)&directionsmode=driving"
        if let appURL = URL(string: appString), UIApplication.shared.canOpenURL(appURL) {
            UIApplication.shared.open(appURL, options: [:]) { ok in
                self.reply(id: id, data: ["opened": ok, "destination": "googlemaps-app"])
            }
            return
        }
        let webString = "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lon)&travelmode=driving"
        guard let webURL = URL(string: webString) else {
            reply(id: id, error: "Không tạo được link Google Maps."); return
        }
        UIApplication.shared.open(webURL, options: [:]) { ok in
            self.reply(id: id, data: ["opened": ok, "destination": "googlemaps-web"])
        }
    }

    private func share(url: URL) {
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func reply(id: String, data: Any) {
        send(["id": id, "ok": true, "data": data])
    }

    private func reply(id: String, error: String) {
        send(["id": id, "ok": false, "error": error])
    }

    private func send(_ payload: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(payload),
              let jsonData = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: jsonData, encoding: .utf8) else { return }
        DispatchQueue.main.async {
            self.webView.evaluateJavaScript("window.Native && window.Native.receive(\(json));")
        }
    }

    private static func number(_ any: Any?) -> Double? {
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String { return Double(s) }
        return nil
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
}
