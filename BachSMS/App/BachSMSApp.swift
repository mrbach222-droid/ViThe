import SwiftUI
import WebKit
import MessageUI

@main
struct BachSMSApp: App {
    var body: some Scene {
        WindowGroup {
            SMSWebView()
                .ignoresSafeArea()
        }
    }
}

struct SMSWebView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> SMSBrowserController {
        SMSBrowserController()
    }

    func updateUIViewController(_ controller: SMSBrowserController, context: Context) {}
}

final class SMSBrowserController: UIViewController, WKScriptMessageHandler, MFMessageComposeViewControllerDelegate {
    private var webView: WKWebView!

    override func viewDidLoad() {
        super.viewDidLoad()

        let controller = WKUserContentController()
        controller.add(WeakScriptHandler(self), name: "sms")
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = controller
        configuration.websiteDataStore = .default()

        let browser = WKWebView(frame: .zero, configuration: configuration)
        browser.isOpaque = false
        browser.backgroundColor = UIColor(red: 0.957, green: 0.969, blue: 0.957, alpha: 1)
        browser.scrollView.contentInsetAdjustmentBehavior = .never
        browser.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(browser)
        NSLayoutConstraint.activate([
            browser.topAnchor.constraint(equalTo: view.topAnchor),
            browser.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            browser.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            browser.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        webView = browser

        if let page = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Web") {
            browser.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        } else {
            showResult("unavailable")
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "sms",
              let request = message.body as? [String: Any],
              let recipient = request["to"] as? String,
              let body = request["body"] as? String,
              !recipient.isEmpty else {
            showResult("failed")
            return
        }

        guard MFMessageComposeViewController.canSendText() else {
            showResult("unavailable")
            return
        }

        let composer = MFMessageComposeViewController()
        composer.messageComposeDelegate = self
        composer.recipients = [recipient]
        composer.body = body
        present(composer, animated: true)
    }

    func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
        let status: String
        switch result {
        case .sent: status = "sent"
        case .cancelled: status = "cancelled"
        case .failed: status = "failed"
        @unknown default: status = "failed"
        }
        controller.dismiss(animated: true) { [weak self] in
            self?.showResult(status)
        }
    }

    private func showResult(_ status: String) {
        webView?.evaluateJavaScript("window.bachSmsResult && window.bachSmsResult('\(status)');", completionHandler: nil)
    }
}

private final class WeakScriptHandler: NSObject, WKScriptMessageHandler {
    weak var receiver: WKScriptMessageHandler?

    init(_ receiver: WKScriptMessageHandler) {
        self.receiver = receiver
        super.init()
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        receiver?.userContentController(userContentController, didReceive: message)
    }
}
