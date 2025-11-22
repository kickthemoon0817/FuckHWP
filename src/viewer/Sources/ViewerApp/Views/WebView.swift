import SwiftUI
import WebKit

struct WebView: NSViewRepresentable {
    let html: String
    let meta: ConverterMeta
    let plugins: [LoadedPlugin]
    let onEditedHTML: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onEditedHTML: onEditedHTML)
    }

    func makeNSView(context: Context) -> WKWebView {
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = !plugins.flatMap(\.scripts).isEmpty

        let userContentController = WKUserContentController()
        let allScripts = plugins.flatMap(\.scripts)

        if allScripts.contains(where: { $0.allowsMessaging }) {
            userContentController.add(context.coordinator.bridge, name: PluginBridge.messageName)
        }

        for script in allScripts {
            let injectionTime: WKUserScriptInjectionTime = script.injectionPoint == .documentStart ? .atDocumentStart : .atDocumentEnd
            let wkScript = WKUserScript(source: script.source, injectionTime: injectionTime, forMainFrameOnly: true)
            userContentController.addUserScript(wkScript)
        }

        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences = prefs
        config.userContentController = userContentController

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        context.coordinator.bridge.webView = webView
        context.coordinator.bridge.meta = meta
        context.coordinator.bridge.currentHTML = html
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        context.coordinator.bridge.meta = meta
        context.coordinator.bridge.currentHTML = html
        let template = htmlTemplate(body: html, fallback: meta.fallback)
        nsView.loadHTMLString(template, baseURL: nil)
    }

    final class Coordinator {
        let bridge: PluginBridge

        init(onEditedHTML: @escaping (String) -> Void) {
            bridge = PluginBridge()
            bridge.onCommitHTML = onEditedHTML
        }
    }

    private func htmlTemplate(body: String, fallback: Bool) -> String {
        """
        <!doctype html>
        <html>
          <head>
            <meta charset="utf-8"/>
            <style>
              :root { color-scheme: light dark; }
              body {
                margin: 0;
                padding: 0;
                font-family: -apple-system, "SF Pro Text", "Helvetica Neue", "Apple SD Gothic Neo", sans-serif;
                background: transparent;
                color: #e8edf2;
              }
              .frame {
                max-width: 760px;
                margin: 0 auto;
                padding: 24px 28px 32px 28px;
                line-height: 1.6;
                background: rgba(16,22,30,0.65);
                border-radius: 14px;
                box-shadow: 0 20px 40px rgba(0,0,0,0.35);
                border: 1px solid rgba(255,255,255,0.04);
                backdrop-filter: blur(10px);
              }
              p { margin: 0 0 12px 0; }
              h1, h2, h3 { margin: 18px 0 10px 0; }
              .fallback-note {
                color: #ffb347;
                font-weight: 600;
                margin-bottom: 12px;
              }
              pre {
                background: rgba(255,255,255,0.05);
                padding: 12px;
                border-radius: 10px;
                overflow-x: auto;
                white-space: pre-wrap;
              }
              img { display: block; margin: 10px 0; }
            </style>
          </head>
          <body>
            <div class="frame">
              \(fallback ? "<p class='fallback-note'>Preview mode (parser fallback)</p>" : "")
              \(body)
            </div>
          </body>
        </html>
        """
    }
}
