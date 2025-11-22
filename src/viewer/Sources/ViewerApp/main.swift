import SwiftUI
import AppKit

@main
struct ViewerApp: App {
    @StateObject private var loader = ConverterLoader()
    @StateObject private var pluginManager = PluginManager()
    @StateObject private var windowController = WindowController()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            rootView
                .onAppear(perform: configureOnAppear)
                .onChange(of: scenePhase, perform: handleScenePhase)
        }
        .commands { windowSizeCommands }
    }

    private var rootView: some View {
        ContentView(loader: loader, pluginManager: pluginManager)
            .environmentObject(windowController)
            .frame(minWidth: WindowSizing.minimumSize.width, minHeight: WindowSizing.minimumSize.height)
    }

    private var windowSizeCommands: some Commands {
        CommandMenu("Window Size") {
            Button("Larger Window") {
                windowController.adjust(by: WindowSizing.nudgeAmount)
            }
            Button("Smaller Window") {
                windowController.adjust(by: -WindowSizing.nudgeAmount)
            }
            Divider()
            Button("Reset Window Size") {
                windowController.resetSize()
            }
        }
    }

    private func configureOnAppear() {
        setApplicationIcon()
        bringAppToFront()
        pluginManager.reloadPlugins()
        loader.loadSample()
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        guard phase == .active else { return }
        setApplicationIcon()
        bringAppToFront()
    }

    private func bringAppToFront(retryCount: Int = 5) {
        DispatchQueue.main.async {
            NSApplication.shared.activate(ignoringOtherApps: true)

            if let window = NSApplication.shared.windows.first(where: { $0.isVisible }) ?? NSApplication.shared.windows.first {
                window.isOpaque = false
                window.backgroundColor = .clear
                window.title = "Fuck HWP"
                window.makeKeyAndOrderFront(nil)
                window.orderFrontRegardless()
            } else if retryCount > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    bringAppToFront(retryCount: retryCount - 1)
                }
            }
        }
    }

    private func setApplicationIcon() {
        if let icon = NSImage(systemSymbolName: "doc.text.magnifyingglass", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(paletteColors: [.systemOrange, .systemYellow, .systemPink])) {
            icon.isTemplate = false
            NSApplication.shared.applicationIconImage = icon
        }
    }
}
