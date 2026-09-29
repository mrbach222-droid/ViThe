import UIKit
import WebKit
import UserNotifications

final class WebBridgeViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate {
    private let ambientView = PremiumAmbientView()
    private let startupCover = StartupCoverView()
    private var webView: WKWebView!
    private var lightStatusBar = false
    private var activeTheme = "glass"

    override var preferredStatusBarStyle: UIStatusBarStyle {
        lightStatusBar ? .lightContent : .darkContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 237.0/255.0, green: 247.0/255.0, blue: 244.0/255.0, alpha: 1.0)

        ambientView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ambientView)
        NSLayoutConstraint.activate([
            ambientView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            ambientView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ambientView.topAnchor.constraint(equalTo: view.topAnchor),
            ambientView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let controller = WKUserContentController()
        controller.add(self, name: "creditcards")
        controller.add(self, name: "visuals")
        controller.addUserScript(WKUserScript(
            source: Self.premiumHostScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))

        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.allowsLinkPreview = false
        web.isOpaque = false
        web.backgroundColor = .clear
        web.underPageBackgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.bounces = true
        web.scrollView.alwaysBounceVertical = true
        web.scrollView.alwaysBounceHorizontal = false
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

        startupCover.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(startupCover)
        NSLayoutConstraint.activate([
            startupCover.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            startupCover.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            startupCover.topAnchor.constraint(equalTo: view.topAnchor),
            startupCover.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        guard let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "web") else {
            showError("Không tìm thấy web/index.html trong ứng dụng.")
            return
        }
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    deinit {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "creditcards")
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "visuals")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript("document.body && document.body.dataset ? (document.body.dataset.theme || 'glass') : 'glass'") { [weak self] value, _ in
            guard let self else { return }
            if let theme = value as? String {
                self.applyNativeTheme(theme, animated: false)
            }
            self.revealStartupCover()
        }
    }

    private func revealStartupCover() {
        guard startupCover.superview != nil else { return }
        webView.setNeedsLayout()
        webView.layoutIfNeeded()

        // Two main-runloop turns let WKWebView commit its first fully painted splash frame.
        // We then crossfade only 120 ms, preventing a white/native-background flash.
        DispatchQueue.main.async { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.startupCover.superview != nil else { return }
                UIView.animate(
                    withDuration: 0.12,
                    delay: 0,
                    options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction]
                ) {
                    self.startupCover.alpha = 0
                } completion: { _ in
                    self.startupCover.removeFromSuperview()
                }
            }
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "visuals" {
            handleVisualMessage(message.body)
            return
        }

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

        case "haptic":
            let dict = data as? [String: Any]
            let style = dict?["style"] as? String ?? "medium"
            PremiumHaptics.fire(style)
            reply(id: id, data: ["fired": true, "style": style])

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
            PremiumHaptics.fire("soft")
            openService(service, id: id)

        case "openShoppingLink":
            let dict = data as? [String: Any]
            guard let raw = dict?["url"] as? String, let url = URL(string: raw) else {
                reply(id: id, error: "Link sản phẩm chưa hợp lệ."); return
            }
            PremiumHaptics.fire("selection")
            UIApplication.shared.open(url, options: [:]) { opened in
                self.reply(id: id, data: ["opened": opened, "destination": "external"])
            }

        default:
            reply(id: id, error: "Hành động native chưa được hỗ trợ: \(action)")
        }
    }

    private func handleVisualMessage(_ rawBody: Any) {
        guard let body = rawBody as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "theme":
            let theme = body["theme"] as? String ?? "glass"
            applyNativeTheme(theme, animated: true)
        case "haptic":
            PremiumHaptics.fire(body["style"] as? String ?? "light")
        default:
            break
        }
    }

    private func applyNativeTheme(_ rawTheme: String, animated: Bool) {
        let theme = rawTheme.isEmpty ? "glass" : rawTheme.lowercased()
        guard theme != activeTheme || !animated else { return }
        activeTheme = theme
        let palette = PremiumThemePalette.named(theme)
        ambientView.apply(theme: theme, animated: animated)
        lightStatusBar = palette.prefersLightStatusBar
        setNeedsStatusBarAppearanceUpdate()
    }

    private func openService(_ service: String, id: String) {
        if service == "zalopay" {
            let controller = ZaloPayViewController()
            let nav = UINavigationController(rootViewController: controller)
            nav.modalPresentationStyle = .pageSheet
            if let sheet = nav.sheetPresentationController {
                sheet.prefersGrabberVisible = true
                sheet.preferredCornerRadius = 28
            }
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
        let material = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialLight))
        material.layer.cornerRadius = 22
        material.clipsToBounds = true
        material.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.textAlignment = .center
        label.textColor = UIColor(red: 0.08, green: 0.22, blue: 0.24, alpha: 1)
        label.translatesAutoresizingMaskIntoConstraints = false
        material.contentView.addSubview(label)
        view.addSubview(material)

        NSLayoutConstraint.activate([
            material.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            material.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            material.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: material.contentView.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: material.contentView.trailingAnchor, constant: -20),
            label.topAnchor.constraint(equalTo: material.contentView.topAnchor, constant: 18),
            label.bottomAnchor.constraint(equalTo: material.contentView.bottomAnchor, constant: -18)
        ])
    }

    private static let premiumHostScript = #"""
    (() => {
      if (window.__vitheNativePremiumInstalled) return;
      window.__vitheNativePremiumInstalled = true;

      const send = (payload) => {
        try { window.webkit?.messageHandlers?.visuals?.postMessage(payload); } catch (_) {}
      };

      const install = () => {
        if (!document.body) return;
        document.body.classList.add('native-premium-host');

        const style = document.createElement('style');
        style.id = 'native-premium-host-style';
        style.textContent = `
          html,body{background-color:transparent!important;-webkit-font-smoothing:antialiased!important;text-rendering:optimizeLegibility!important}
          body.native-premium-host.premium-theme::before{opacity:.32!important}
          body.native-premium-host.premium-theme::after{opacity:.44!important}
          body.native-premium-host[data-theme="glass"]::before{opacity:.34!important}
          body.native-premium-host .topbar,body.native-premium-host .bottom-nav{-webkit-backdrop-filter:blur(26px) saturate(165%)!important;backdrop-filter:blur(26px) saturate(165%)!important}
          body.native-premium-host .card-item,body.native-premium-host .overview,body.native-premium-host .rollover-summary,body.native-premium-host .statement-row,body.native-premium-host .loan-card,body.native-premium-host .loan-overview,body.native-premium-host .data-card,body.native-premium-host .dao-service,body.native-premium-host dialog{-webkit-transform:translateZ(0);transform:translateZ(0)}
        `;
        document.head.appendChild(style);

        let lastTheme = '';
        const reportTheme = () => {
          const theme = (document.body.dataset.theme || 'glass').toLowerCase();
          if (theme === lastTheme) return;
          lastTheme = theme;
          send({type:'theme', theme});
        };
        reportTheme();
        new MutationObserver(reportTheme).observe(document.body, {attributes:true, attributeFilter:['data-theme']});

        const hapticSelector = '.bottom-nav button,.theme-choice,.close-button,.primary-button,.secondary-button,.loan-action,.dao-service,.shopping-add,.shopping-visit,.shopping-back';
        document.addEventListener('click', (event) => {
          const node = event.target instanceof Element ? event.target.closest(hapticSelector) : null;
          if (!node) return;
          const style = node.matches('.dao-nav-button') ? 'dao' : node.matches('.primary-button,.dao-service') ? 'soft' : 'selection';
          send({type:'haptic', style});
        }, {passive:true});
      };

      if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', install, {once:true});
      else install();
    })();
    """#
}
