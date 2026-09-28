import UIKit
import WebKit
import UserNotifications

final class WebBridgeViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate {
    private let ambientView = PremiumAmbientView()
    private let cinematicShaderView = CinematicShaderView()
    private let cinematicOverlayView = CinematicFXOverlayView()
    private var webView: WKWebView!
    private var lightStatusBar = false
    private var activeTheme = "glass"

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

        cinematicShaderView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cinematicShaderView)
        NSLayoutConstraint.activate([
            cinematicShaderView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cinematicShaderView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cinematicShaderView.topAnchor.constraint(equalTo: view.topAnchor),
            cinematicShaderView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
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

        cinematicOverlayView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cinematicOverlayView)
        NSLayoutConstraint.activate([
            cinematicOverlayView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cinematicOverlayView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cinematicOverlayView.topAnchor.constraint(equalTo: view.topAnchor),
            cinematicOverlayView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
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
            guard let self, let theme = value as? String else { return }
            self.applyNativeTheme(theme, animated: false)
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
        cinematicShaderView.apply(theme: theme)
        cinematicOverlayView.apply(theme: theme)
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
          body.native-premium-host.premium-theme::before{opacity:.24!important}
          body.native-premium-host.premium-theme::after{opacity:.34!important}
          body.native-premium-host[data-theme="glass"]::before{opacity:.28!important}
          body.native-premium-host .topbar,body.native-premium-host .bottom-nav{-webkit-backdrop-filter:blur(28px) saturate(172%)!important;backdrop-filter:blur(28px) saturate(172%)!important}
          body.native-premium-host .bottom-nav{overflow:visible!important}
          body.native-premium-host .card-item,body.native-premium-host .overview,body.native-premium-host .rollover-summary,body.native-premium-host .statement-row,body.native-premium-host .loan-card,body.native-premium-host .loan-overview,body.native-premium-host .data-card,body.native-premium-host .dao-service,body.native-premium-host dialog{-webkit-transform:translateZ(0);transform:translateZ(0);-webkit-backdrop-filter:blur(22px) saturate(162%)!important;backdrop-filter:blur(22px) saturate(162%)!important}

          @keyframes daoConceptBreath{0%,100%{filter:saturate(1.02) brightness(1);box-shadow:0 14px 28px rgba(7,38,48,.26),inset 0 2px 5px rgba(255,255,255,.55),inset 0 -9px 15px rgba(0,0,0,.27)}50%{filter:saturate(1.18) brightness(1.09);box-shadow:0 18px 34px rgba(7,38,48,.30),0 0 24px var(--dao-aura,rgba(83,230,208,.34)),inset 0 3px 7px rgba(255,255,255,.68),inset 0 -10px 17px rgba(0,0,0,.28)}}
          @keyframes daoHaloSpin{to{transform:rotate(360deg)}}
          @keyframes daoLiquidSweep{0%,100%{transform:translate3d(-16%,-9%,0) rotate(-14deg);opacity:.56}50%{transform:translate3d(14%,12%,0) rotate(10deg);opacity:.92}}
          @keyframes daoFirePulse{0%,100%{filter:saturate(1.08) brightness(1)}50%{filter:saturate(1.35) brightness(1.14)}}
          @keyframes daoIcePulse{0%,100%{filter:brightness(1) saturate(1.05)}50%{filter:brightness(1.16) saturate(1.28)}}
          @keyframes titleGlowPulse{0%,100%{opacity:.88}50%{opacity:1}}

          body.native-premium-host .dao-nav-button{
            isolation:isolate!important;
            overflow:visible!important;
            background-size:170% 170%!important;
            background-position:36% 26%!important;
            border-color:rgba(246,255,255,.90)!important;
            animation:daoConceptBreath 4.8s ease-in-out infinite!important;
            will-change:filter,box-shadow!important;
          }
          body.native-premium-host .dao-nav-button::before{
            content:""!important;
            position:absolute!important;
            inset:-9%!important;
            border-radius:50%!important;
            pointer-events:none!important;
            background:conic-gradient(from 20deg,transparent 0 12%,var(--dao-glow,#84f7e8) 20%,transparent 31% 55%,rgba(255,255,255,.90) 64%,transparent 74% 100%)!important;
            opacity:.48!important;
            filter:blur(5px)!important;
            mix-blend-mode:screen!important;
            animation:daoHaloSpin 9s linear infinite!important;
            z-index:-1!important;
          }
          body.native-premium-host .dao-nav-button::after{
            content:""!important;
            position:absolute!important;
            inset:7%!important;
            border-radius:50%!important;
            pointer-events:none!important;
            background:
              radial-gradient(circle at 30% 18%,rgba(255,255,255,.92) 0 4%,rgba(255,255,255,.30) 12%,transparent 31%),
              radial-gradient(circle at 67% 75%,var(--dao-core,rgba(90,239,215,.30)),transparent 46%),
              linear-gradient(128deg,transparent 12%,rgba(255,255,255,.24) 44%,transparent 63%)!important;
            box-shadow:inset 0 1px 0 rgba(255,255,255,.72),inset 0 -5px 12px rgba(1,20,25,.20)!important;
            mix-blend-mode:screen!important;
            animation:daoLiquidSweep 5.6s ease-in-out infinite!important;
          }
          body.native-premium-host .dao-nav-button span{position:relative!important;z-index:2!important;text-shadow:0 2px 4px rgba(0,0,0,.42),0 0 12px rgba(255,255,255,.18)!important}
          body.native-premium-host .bank-info h3,body.native-premium-host .statement-row h3{animation:titleGlowPulse 4.4s ease-in-out infinite!important}

          body.native-premium-host[data-theme="glass"]{--dao-glow:#9ffbea;--dao-core:rgba(70,232,204,.34);--dao-aura:rgba(70,232,204,.34)}
          body.native-premium-host[data-theme="glass"] .dao-nav-button{background:radial-gradient(circle at 28% 20%,#cafff7 0,#73dcca 18%,#2a887d 48%,#0b3f49 76%,#071f2a 100%)!important}

          body.native-premium-host[data-theme="midnight"]{--dao-glow:#43e6ff;--dao-core:rgba(21,199,255,.44);--dao-aura:rgba(31,213,255,.46)}
          body.native-premium-host[data-theme="midnight"] .dao-nav-button{background:radial-gradient(circle at 30% 18%,#d9fbff 0,#47d7ff 13%,#126b9b 39%,#072a4b 67%,#020813 100%)!important}

          body.native-premium-host[data-theme="pearl"]{--dao-glow:#ffffff;--dao-core:rgba(117,224,219,.34);--dao-aura:rgba(90,205,208,.31)}
          body.native-premium-host[data-theme="pearl"] .dao-nav-button{background:radial-gradient(circle at 28% 18%,#ffffff 0,#e4fbf9 20%,#a9dedb 48%,#5a9ca1 74%,#31565f 100%)!important}

          body.native-premium-host[data-theme="rose"]{--dao-glow:#ffd4c8;--dao-core:rgba(234,129,111,.39);--dao-aura:rgba(224,118,99,.38)}
          body.native-premium-host[data-theme="rose"] .dao-nav-button{background:radial-gradient(circle at 28% 18%,#fff0e8 0,#f6b6a4 18%,#cf7769 46%,#844e54 73%,#3c2937 100%)!important}

          body.native-premium-host[data-theme="sapphire"]{--dao-glow:#9ef6ff;--dao-core:rgba(44,214,255,.50);--dao-aura:rgba(40,203,255,.52)}
          body.native-premium-host[data-theme="sapphire"] .dao-nav-button{background:radial-gradient(circle at 28% 16%,#efffff 0,#8df4ff 13%,#2dc7ff 31%,#176ebd 56%,#082d69 78%,#04162e 100%)!important;animation:daoConceptBreath 4.8s ease-in-out infinite,daoIcePulse 3.8s ease-in-out infinite!important}

          body.native-premium-host[data-theme="emerald"]{--dao-glow:#8dffd1;--dao-core:rgba(37,228,161,.43);--dao-aura:rgba(35,225,153,.46)}
          body.native-premium-host[data-theme="emerald"] .dao-nav-button{background:radial-gradient(circle at 28% 17%,#e6ffe9 0,#8cf2bd 15%,#2ba96f 39%,#0b5a3f 64%,#032219 85%,#010b08 100%)!important}

          body.native-premium-host[data-theme="lavender"]{--dao-glow:#efc8ff;--dao-core:rgba(185,111,255,.43);--dao-aura:rgba(185,111,255,.43)}
          body.native-premium-host[data-theme="lavender"] .dao-nav-button{background:radial-gradient(circle at 28% 17%,#fff2ff 0,#dfbcff 15%,#a56bdf 39%,#62508e 67%,#30274a 100%)!important}

          body.native-premium-host[data-theme="coral"]{--dao-glow:#ffd06f;--dao-core:rgba(255,84,42,.56);--dao-aura:rgba(255,91,43,.58)}
          body.native-premium-host[data-theme="coral"] .dao-nav-button{background:radial-gradient(circle at 32% 16%,#fff7cf 0,#ffc568 11%,#ff7c38 28%,#ed3f2c 50%,#8f211d 73%,#351217 100%)!important;animation:daoConceptBreath 4.0s ease-in-out infinite,daoFirePulse 2.2s ease-in-out infinite!important}
          body.native-premium-host[data-theme="coral"] .dao-nav-button::before{background:conic-gradient(from 0deg,transparent 0 10%,#ffcf6c 17%,#ff5a30 28%,transparent 38% 52%,#ffd987 62%,#ff6b32 72%,transparent 84% 100%)!important;filter:blur(6px)!important;opacity:.68!important}

          body.native-premium-host[data-theme="graphite"]{--dao-glow:#78fff1;--dao-core:rgba(31,219,201,.43);--dao-aura:rgba(31,219,201,.48)}
          body.native-premium-host[data-theme="graphite"] .dao-nav-button{background:radial-gradient(circle at 30% 18%,#d6fffa 0,#5ce3d6 13%,#20766f 38%,#17363a 64%,#060d0f 100%)!important}

          body.native-premium-host[data-theme="arctic"]{--dao-glow:#d9fbff;--dao-core:rgba(81,207,243,.39);--dao-aura:rgba(65,190,236,.46)}
          body.native-premium-host[data-theme="arctic"] .dao-nav-button{background:radial-gradient(circle at 27% 15%,#ffffff 0,#dcfbff 16%,#91dff5 39%,#45a8d4 63%,#28698d 82%,#173a53 100%)!important;animation:daoConceptBreath 4.8s ease-in-out infinite,daoIcePulse 4.2s ease-in-out infinite!important}

          body.native-premium-host[data-theme="champagne"]{--dao-glow:#ffeaa5;--dao-core:rgba(229,181,85,.41);--dao-aura:rgba(224,172,65,.43)}
          body.native-premium-host[data-theme="champagne"] .dao-nav-button{background:radial-gradient(circle at 29% 17%,#fffceb 0,#f7df9d 16%,#d7a94f 39%,#966631 65%,#4e321c 100%)!important}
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
