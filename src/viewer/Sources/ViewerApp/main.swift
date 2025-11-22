import SwiftUI
import WebKit
import UniformTypeIdentifiers
import AppKit

@main
struct ViewerApp: App {
    @StateObject private var loader = ConverterLoader()

    var body: some Scene {
        WindowGroup {
            ContentView(loader: loader)
                .frame(minWidth: 1024, minHeight: 720)
                .onAppear {
                    bringAppToFront()
                    loader.loadSample()
                }
        }
    }

    private func bringAppToFront() {
        DispatchQueue.main.async {
            NSApplication.shared.activate(ignoringOtherApps: true)
            NSApplication.shared.windows
                .first { $0.isVisible }?
                .makeKeyAndOrderFront(nil)
        }
    }
}

struct ContentView: View {
    @ObservedObject var loader: ConverterLoader
    @State private var showingFilePicker = false
    private let hwpxType = UTType(filenameExtension: "hwpx") ?? .data

    var body: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(red: 0.18, green: 0.24, blue: 0.29),
                    Color(red: 0.09, green: 0.11, blue: 0.14)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                header

                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                        .background(.thinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.4), radius: 20, x: 0, y: 12)

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(loader.currentTitle ?? "HWPX Viewer")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.white.opacity(0.9))
                            Spacer()
                            badge
                        }

                        Divider().background(Color.white.opacity(0.08))

                        contentArea
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.white.opacity(0.01))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .padding(20)
                }
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.vertical, 22)
            .padding(.horizontal, 10)
        }
        .fileImporter(isPresented: $showingFilePicker, allowedContentTypes: [hwpxType], allowsMultipleSelection: false) { result in
            if case let .success(urls) = result, let url = urls.first {
                loader.load(url: url)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color.orange.opacity(0.9))
                .frame(width: 14, height: 14)
            Circle()
                .fill(Color.yellow.opacity(0.9))
                .frame(width: 14, height: 14)
            Circle()
                .fill(Color.green.opacity(0.9))
                .frame(width: 14, height: 14)

            Text("HWPX Material Viewer")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(LinearGradient(
                    colors: [Color.white, Color.white.opacity(0.8)],
                    startPoint: .leading,
                    endPoint: .trailing
                ))

            Spacer()

            Button {
                showingFilePicker = true
            } label: {
                Label("Open File", systemImage: "folder.badge.plus")
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .foregroundColor(.white.opacity(0.9))

            Button {
                loader.loadSample()
            } label: {
                Label("Load Sample", systemImage: "arrow.clockwise.circle")
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .foregroundColor(.white.opacity(0.9))
        }
        .padding(.horizontal, 18)
    }

    private var badge: some View {
        Group {
            switch loader.state {
            case .loading:
                Label("Loading…", systemImage: "clock.arrow.circlepath")
                    .foregroundColor(.yellow.opacity(0.9))
            case .loaded(_, let meta):
                Label("\(meta.paragraphs) paragraphs", systemImage: meta.fallback ? "exclamationmark.triangle.fill" : "doc.text.fill")
                    .foregroundColor(meta.fallback ? .orange.opacity(0.9) : .green.opacity(0.9))
            case .error:
                Label("Error", systemImage: "xmark.octagon.fill")
                    .foregroundColor(.red.opacity(0.9))
            default:
                Label("Ready", systemImage: "bolt.fill")
                    .foregroundColor(.white.opacity(0.8))
            }
        }
        .font(.system(size: 13, weight: .semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.05))
        .clipShape(Capsule())
    }

    @ViewBuilder
    private var contentArea: some View {
        switch loader.state {
        case .loaded(let html, let meta):
            WebView(html: html, meta: meta)
        case .loading:
            ProgressView("Parsing document…")
                .progressViewStyle(.circular)
                .foregroundColor(.white.opacity(0.8))
        case .error(let message):
            VStack(spacing: 10) {
                Image(systemName: "xmark.octagon.fill")
                    .foregroundColor(.red.opacity(0.9))
                    .font(.system(size: 32))
                Text(message)
                    .foregroundColor(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
            }
        default:
            VStack(spacing: 10) {
                Image(systemName: "doc.text.magnifyingglass")
                    .foregroundColor(.white.opacity(0.8))
                    .font(.system(size: 32))
                Text("Open an .hwpx file or load the sample to view it.")
                    .foregroundColor(.white.opacity(0.9))
            }
        }
    }
}

struct ConverterOutput: Decodable {
    let html: String
    let title: String?
    let meta: ConverterMeta
}

struct ConverterMeta: Decodable {
    let paragraphs: Int
    let fallback: Bool
}

final class ConverterLoader: ObservableObject {
    @Published var state: LoadState = .idle
    @Published var currentTitle: String?

    enum LoadState {
        case idle
        case loading
        case loaded(html: String, meta: ConverterMeta)
        case error(String)
    }

    func loadSample() {
        guard let sample = defaultSampleURL() else {
            state = .error("Sample file not found (looked for ref/ref.hwpx).")
            return
        }
        load(url: sample)
    }

    func load(url: URL) {
        state = .loading
        currentTitle = url.lastPathComponent

        DispatchQueue.global(qos: .userInitiated).async {
            let result = self.runConverter(for: url)
            DispatchQueue.main.async {
                switch result {
                case .success(let output):
                    self.state = .loaded(html: output.html, meta: output.meta)
                    self.currentTitle = output.title ?? url.lastPathComponent
                case .failure(let error):
                    self.state = .error(error.localizedDescription)
                }
            }
        }
    }

    private func runConverter(for file: URL) -> Result<ConverterOutput, Error> {
        guard let converterURL = defaultConverterURL() else {
            return .failure(NSError(domain: "converter", code: 1, userInfo: [NSLocalizedDescriptionKey: "Converter binary not found. Build it in src/converter (cargo build)."]))
        }

        let process = Process()
        process.executableURL = converterURL
        process.arguments = [file.path]

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            return .failure(error)
        }

        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let stderrMsg = String(data: stderrData, encoding: .utf8) ?? "Unknown converter error"
            return .failure(NSError(domain: "converter", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: stderrMsg]))
        }

        do {
            let decoded = try JSONDecoder().decode(ConverterOutput.self, from: stdoutData)
            return .success(decoded)
        } catch {
            return .failure(error)
        }
    }
}

private func defaultConverterURL() -> URL? {
    let explicit = ProcessInfo.processInfo.environment["HWPX_CONVERTER_PATH"].flatMap { URL(fileURLWithPath: $0) }
    if let explicit {
        return explicit
    }

    let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()

    let candidates = [
        cwd.appendingPathComponent("src/converter/target/debug/hwpx2html"),
        cwd.appendingPathComponent("src/converter/target/release/hwpx2html"),
        cwd.appendingPathComponent("converter/target/debug/hwpx2html"),
        cwd.appendingPathComponent("converter/target/release/hwpx2html"),
        cwd.appendingPathComponent("../converter/target/debug/hwpx2html"),
        cwd.appendingPathComponent("../converter/target/release/hwpx2html"),
        exeDir.appendingPathComponent("../../../converter/target/debug/hwpx2html"),
        exeDir.appendingPathComponent("../../../converter/target/release/hwpx2html"),
        exeDir.appendingPathComponent("../../../../converter/target/debug/hwpx2html"),
        exeDir.appendingPathComponent("../../../../converter/target/release/hwpx2html")
    ].map { $0.standardizedFileURL }

    return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
}

private func defaultSampleURL() -> URL? {
    let envPath = ProcessInfo.processInfo.environment["HWPX_SAMPLE_PATH"].flatMap { URL(fileURLWithPath: $0) }
    if let envPath, FileManager.default.fileExists(atPath: envPath.path) {
        return envPath
    }

    let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()

    let candidates = [
        cwd.appendingPathComponent("ref/ref.hwpx"),
        cwd.appendingPathComponent("src/ref/ref.hwpx"),
        cwd.appendingPathComponent("../ref/ref.hwpx"),
        exeDir.appendingPathComponent("../../../ref/ref.hwpx"),
        exeDir.appendingPathComponent("../../../../ref/ref.hwpx")
    ].map { $0.standardizedFileURL }

    return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
}

struct WebView: NSViewRepresentable {
    let html: String
    let meta: ConverterMeta

    func makeNSView(context: Context) -> WKWebView {
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = false

        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences = prefs

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        let template = htmlTemplate(body: html, fallback: meta.fallback)
        nsView.loadHTMLString(template, baseURL: nil)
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
