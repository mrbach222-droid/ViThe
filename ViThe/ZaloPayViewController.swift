import UIKit
import WebKit

final class ZaloPayViewController: UIViewController, WKNavigationDelegate, WKScriptMessageHandler {
    private var webView: WKWebView!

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

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let url = webView.url,
              url.scheme == "https",
              url.host == "zalopay.vn",
              url.path == "/nap-dien-thoai",
              let scriptURL = Bundle.main.url(forResource: "zalopay-autofill", withExtension: "js", subdirectory: "web"),
              let script = try? String(contentsOf: scriptURL, encoding: .utf8) else { return }
        webView.evaluateJavaScript(script)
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
