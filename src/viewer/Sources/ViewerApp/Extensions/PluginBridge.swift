import Foundation
import WebKit

final class PluginBridge: NSObject, WKScriptMessageHandler {
    static let messageName = "fhwpPlugin"

    var currentHTML: String = ""
    var meta: ConverterMeta?
    var onCommitHTML: ((String) -> Void)?
    weak var webView: WKWebView?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.messageName else { return }
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }

        switch type {
        case "request-document":
            sendDocument()
        case "commit-html":
            if let html = body["html"] as? String {
                onCommitHTML?(html)
            }
        default:
            break
        }
    }

    private func sendDocument() {
        guard let meta else { return }
        let payload: [String: Any] = [
            "html": currentHTML,
            "meta": [
                "paragraphs": meta.paragraphs,
                "fallback": meta.fallback
            ]
        ]

        guard
            let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
            let json = String(data: data, encoding: .utf8),
            let webView
        else {
            return
        }

        let script = "window.fuckhwpPlugins?.receiveDocument && window.fuckhwpPlugins.receiveDocument(\(json));"
        webView.evaluateJavaScript(script, completionHandler: nil)
    }
}
