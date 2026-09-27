import UIKit
import WebKit

final class ZaloPayViewController: UIViewController, WKNavigationDelegate, WKScriptMessageHandler {
    private var webView: WKWebView!
    private var lastAutofillAt: Date = .distantPast

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "ZaloPay"
        view.backgroundColor = .systemBackground
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .close,
            target: self,
            action: #selector(close)
        )

        let content = WKUserContentController()
        content.add(self, name: "vitheZaloStatus")

        let config = WKWebViewConfiguration()
        config.userContentController = content
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        webView = web

        if let url = URL(string: "https://zalopay.vn/nap-dien-thoai") {
            web.load(URLRequest(url: url))
        }
    }

    deinit {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "vitheZaloStatus")
    }

    @objc private func close() {
        dismiss(animated: true)
    }

    private func runAutofill(in webView: WKWebView) {
        guard let url = webView.url,
              url.scheme == "https",
              url.host == "zalopay.vn",
              url.path == "/nap-dien-thoai",
              Date().timeIntervalSince(lastAutofillAt) > 0.8,
              let scriptURL = Bundle.main.url(forResource: "zalopay-autofill", withExtension: "js", subdirectory: "web"),
              let script = try? String(contentsOf: scriptURL, encoding: .utf8) else { return }
        lastAutofillAt = Date()
        navigationItem.prompt = "Đang tự điền thông tin…"
        webView.evaluateJavaScript(script)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        runAutofill(in: webView)
        // ZaloPay is a SPA in parts of the top-up flow. Recheck after the page settles so
        // returning via “Nạp tiếp” also gets a fresh autofill even without a full reload.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self, weak webView] in
            guard let self, let webView else { return }
            self.runAutofill(in: webView)
        }
    }

    func webView(_ webView: WKWebView, didSameDocumentNavigation navigationType: WKNavigationType) {
        runAutofill(in: webView)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "vitheZaloStatus", let status = message.body as? String else { return }
        switch status {
        case "complete":
            navigationItem.prompt = "Đã tự điền · kiểm tra trước khi tiếp tục"
        case "manual":
            navigationItem.prompt = "Bạn đang thao tác thủ công"
        case "incomplete":
            navigationItem.prompt = "Chưa tự điền đủ · bạn có thể nhập thủ công"
        default:
            break
        }
    }
}
