import UIKit
import WebKit
import UserNotifications

final class WebBridgeViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate {
    private var webView: WKWebView!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let controller = WKUserContentController()
        controller.add(self, name: "creditcards")

        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = true
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        webView = web

        guard let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "web") else {
            showError("Không tìm thấy web/index.html trong ứng dụng.")
            return
        }
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    deinit {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "creditcards")
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "creditcards",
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

        case "enableNotifications":
            NotificationScheduler.shared.requestPermission { granted in
                self.reply(id: id, data: ["granted": granted])
            }

        case "notificationStatus":
            NotificationScheduler.shared.status { status in self.reply(id: id, data: status) }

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
            do {
                let state = try StateStore.shared.loadObject()
                NotificationScheduler.shared.scheduleFourTests(state: state) { result in
                    switch result {
                    case .success(let count): self.reply(id: id, data: ["scheduled": count, "after": 10])
                    case .failure(let error): self.reply(id: id, error: error.localizedDescription)
                    }
                }
            } catch { reply(id: id, error: error.localizedDescription) }

        case "openNotificationSettings":
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                UIApplication.shared.open(url)
                reply(id: id, data: ["opened": true])
            } else {
                reply(id: id, error: "Không mở được Cài đặt thông báo.")
            }

        case "export":
            guard let object = data as? [String: Any] else {
                reply(id: id, error: "Dữ liệu xuất không hợp lệ."); return
            }
            do {
                let url = try StateStore.shared.exportData(object)
                let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                if let popover = sheet.popoverPresentationController {
                    popover.sourceView = view
                    popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
                }
                present(sheet, animated: true)
                reply(id: id, data: ["opened": true])
            } catch { reply(id: id, error: error.localizedDescription) }

        case "openDaoService":
            let dict = data as? [String: Any]
            let service = dict?["service"] as? String ?? ""
            openService(service, id: id)

        case "openShoppingLink":
            let dict = data as? [String: Any]
            guard let raw = dict?["url"] as? String, let url = URL(string: raw) else {
                reply(id: id, error: "Link sản phẩm chưa hợp lệ."); return
            }
            UIApplication.shared.open(url, options: [:]) { opened in
                self.reply(id: id, data: ["opened": opened, "destination": "external"])
            }

        default:
            reply(id: id, error: "Hành động native chưa được hỗ trợ: \(action)")
        }
    }

    private func openService(_ service: String, id: String) {
        if service == "zalopay" {
            let controller = ZaloPayViewController()
            let nav = UINavigationController(rootViewController: controller)
            nav.modalPresentationStyle = .pageSheet
            present(nav, animated: true) {
                self.reply(id: id, data: ["opened": true, "destination": "autofill"])
            }
            return
        }

        let targets: [String: (String?, String)] = [
            "shopee": ("shopee://", "https://shopee.vn/"),
            "lazada": ("lazada://", "https://www.lazada.vn/"),
            "tiki": ("tiki://", "https://tiki.vn/")
        ]
        guard let target = targets[service] else {
            reply(id: id, error: "Dịch vụ không hợp lệ."); return
        }

        if let appURL = target.0.flatMap(URL.init(string:)), UIApplication.shared.canOpenURL(appURL) {
            UIApplication.shared.open(appURL, options: [:]) { opened in
                self.reply(id: id, data: ["opened": opened, "destination": "app"])
            }
            return
        }
        guard let webURL = URL(string: target.1) else {
            reply(id: id, error: "Không mở được dịch vụ."); return
        }
        UIApplication.shared.open(webURL, options: [:]) { opened in
            self.reply(id: id, data: ["opened": opened, "destination": "web"])
        }
    }

    private func reply(id: String, data: Any) {
        let payload: [String: Any] = ["id": id, "ok": true, "data": data]
        send(payload)
    }

    private func reply(id: String, error: String) {
        let payload: [String: Any] = ["id": id, "ok": false, "error": error]
        send(payload)
    }

    private func send(_ payload: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(payload),
              let jsonData = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: jsonData, encoding: .utf8) else { return }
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
}
