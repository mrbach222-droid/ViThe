import SwiftUI
import WebKit
import MessageUI
import Contacts
import UIKit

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

    override var prefersStatusBarHidden: Bool { true }

    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()

        let pageColor = UIColor(red: 0.957, green: 0.969, blue: 0.957, alpha: 1)
        view.backgroundColor = pageColor

        let controller = WKUserContentController()
        controller.add(WeakScriptHandler(self), name: "sms")
        controller.add(WeakScriptHandler(self), name: "contactLookup")
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = controller
        configuration.websiteDataStore = .default()

        let browser = WKWebView(frame: .zero, configuration: configuration)
        browser.isOpaque = false
        browser.backgroundColor = pageColor
        browser.scrollView.backgroundColor = pageColor
        browser.scrollView.contentInsetAdjustmentBehavior = .never
        browser.scrollView.automaticallyAdjustsScrollIndicatorInsets = false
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
        if message.name == "contactLookup" {
            let request = message.body as? [String: Any]
            let phones = request?["phones"] as? [String] ?? []
            resolveContactNames(for: phones)
            return
        }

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

    private func resolveContactNames(for phones: [String]) {
        guard !phones.isEmpty else {
            sendContactNames([:])
            return
        }

        let store = CNContactStore()
        let status = CNContactStore.authorizationStatus(for: .contacts)
        if status == .authorized {
            fetchContactNames(store: store, phones: phones)
        } else if #available(iOS 18.0, *), status == .limited {
            fetchContactNames(store: store, phones: phones)
        } else if status == .notDetermined {
            store.requestAccess(for: .contacts) { [weak self] granted, _ in
                guard let self else { return }
                if granted {
                    self.fetchContactNames(store: store, phones: phones)
                } else {
                    DispatchQueue.main.async { self.sendContactNames([:]) }
                }
            }
        } else {
            sendContactNames([:])
        }
    }

    private func fetchContactNames(store: CNContactStore, phones: [String]) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let requested = Set(phones.map(Self.normalizedPhone))
            let keys: [CNKeyDescriptor] = [
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor
            ]
            let request = CNContactFetchRequest(keysToFetch: keys)
            var indexed: [String: String] = [:]
            do {
                try store.enumerateContacts(with: request) { contact, _ in
                    let name = [contact.givenName, contact.familyName]
                        .filter { !$0.isEmpty }
                        .joined(separator: " ")
                    guard !name.isEmpty else { return }
                    for phone in contact.phoneNumbers {
                        let number = Self.normalizedPhone(phone.value.stringValue)
                        if requested.contains(number), indexed[number] == nil {
                            indexed[number] = name
                        }
                    }
                }
            } catch {
                indexed = [:]
            }

            var result: [String: String] = [:]
            for phone in phones {
                if let name = indexed[Self.normalizedPhone(phone)] {
                    result[phone] = name
                }
            }
            DispatchQueue.main.async { self.sendContactNames(result) }
        }
    }

    private static func normalizedPhone(_ value: String) -> String {
        let digits = value.filter(\.isNumber)
        if digits.hasPrefix("84"), digits.count >= 11 {
            return "0" + digits.dropFirst(2)
        }
        return digits
    }

    private func sendContactNames(_ names: [String: String]) {
        guard let data = try? JSONSerialization.data(withJSONObject: names),
              let json = String(data: data, encoding: .utf8) else {
            webView?.evaluateJavaScript("window.bachContactsResolved && window.bachContactsResolved({});", completionHandler: nil)
            return
        }
        webView?.evaluateJavaScript("window.bachContactsResolved && window.bachContactsResolved(\(json));", completionHandler: nil)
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
