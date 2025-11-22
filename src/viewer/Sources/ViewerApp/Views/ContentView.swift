import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct ContentView: View {
    @ObservedObject var loader: ConverterLoader
    @ObservedObject var pluginManager: PluginManager
    @State private var showingFilePicker = false
    @EnvironmentObject private var windowController: WindowController
    private let hwpxType = UTType(filenameExtension: "hwpx") ?? .data
    private let hwpType = UTType(filenameExtension: "hwp") ?? .data

    var body: some View {
        ZStack {
            Color.clear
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
                            Text(loader.currentTitle ?? "Fuck HWP")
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
            .padding(.bottom, 22)
        }
        .fileImporter(isPresented: $showingFilePicker, allowedContentTypes: [hwpxType, hwpType], allowsMultipleSelection: false) { result in
            if case let .success(urls) = result, let url = urls.first {
                loader.load(url: url)
            }
        }
        .background(WindowResolver { window in
            windowController.attach(window: window)
        })
    }

    private var header: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color.orange.opacity(0.9))
                .frame(width: 14, height: 14)
                .padding(.leading, 12)
            Circle()
                .fill(Color.yellow.opacity(0.9))
                .frame(width: 14, height: 14)
            Circle()
                .fill(Color.green.opacity(0.9))
                .frame(width: 14, height: 14)

            Text("Fuck HWP")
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

            Menu {
                if pluginManager.plugins.isEmpty {
                    Label("No extensions found", systemImage: "exclamationmark.triangle")
                } else {
                    ForEach(pluginManager.plugins) { plugin in
                        Toggle(isOn: Binding(
                            get: { pluginManager.isEnabled(plugin) },
                            set: { pluginManager.setEnabled($0, for: plugin) }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(plugin.manifest.name)
                                    .font(.system(size: 13, weight: .semibold))
                                Text(plugin.manifest.description ?? plugin.manifest.id)
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                    }
                }

                Divider()

                Button("Reload Extensions") {
                    pluginManager.reloadPlugins()
                }

                Button("Open Extensions Folder") {
                    pluginManager.revealUserPluginsFolder()
                }
            } label: {
                Label("Extensions", systemImage: "puzzlepiece.extension")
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
            .menuStyle(.borderlessButton)
            .foregroundColor(.white.opacity(0.9))
            .padding(.trailing, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 0)
        .padding(.vertical, 12)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: 1)
        }
        .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 8)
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
            WebView(
                html: html,
                meta: meta,
                plugins: pluginManager.activePlugins,
                onEditedHTML: { updatedHTML in
                    loader.applyEditedHTML(updatedHTML, meta: meta)
                }
            )
            .id(pluginManager.configurationToken.isEmpty ? "webview-base" : "webview-\(pluginManager.configurationToken)")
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
                Text("Open an .hwpx/.hwp file or load the sample to view it.")
                    .foregroundColor(.white.opacity(0.9))
            }
        }
    }
}
