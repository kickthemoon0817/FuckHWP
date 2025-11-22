import Foundation
import AppKit

@MainActor
final class PluginManager: ObservableObject {
    @Published private(set) var plugins: [LoadedPlugin] = []
    @Published private(set) var enabledPluginIDs: Set<String> = []

    private let fileManager: FileManager = .default

    init() {
        reloadPlugins()
    }

    var activePlugins: [LoadedPlugin] {
        plugins.filter { enabledPluginIDs.contains($0.id) }
    }

    var requiresJavaScript: Bool {
        !activePlugins.flatMap(\.scripts).isEmpty
    }

    var configurationToken: String {
        activePlugins
            .map { "\($0.id):\($0.manifest.version)" }
            .joined(separator: "|")
    }

    func reloadPlugins() {
        var discovered: [LoadedPlugin] = []
        for root in pluginRoots() {
            discovered.append(contentsOf: loadPlugins(in: root))
        }

        plugins = discovered.sorted { $0.manifest.name.localizedCaseInsensitiveCompare($1.manifest.name) == .orderedAscending }

        let foundIDs = Set(discovered.map(\.id))
        if enabledPluginIDs.isEmpty {
            enabledPluginIDs = foundIDs
        } else {
            enabledPluginIDs = enabledPluginIDs.intersection(foundIDs)
        }
    }

    func setEnabled(_ enabled: Bool, for plugin: LoadedPlugin) {
        if enabled {
            enabledPluginIDs.insert(plugin.id)
        } else {
            enabledPluginIDs.remove(plugin.id)
        }
    }

    func isEnabled(_ plugin: LoadedPlugin) -> Bool {
        enabledPluginIDs.contains(plugin.id)
    }

    func revealUserPluginsFolder() {
        let folder = ensureUserPluginsDirectory()
        NSWorkspace.shared.open(folder)
    }

    private func loadPlugins(in root: URL) -> [LoadedPlugin] {
        guard fileManager.fileExists(atPath: root.path) else { return [] }

        guard let entries = try? fileManager.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else {
            return []
        }

        var result: [LoadedPlugin] = []
        for entry in entries {
            guard (try? entry.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false else { continue }
            let manifestURL = entry.appendingPathComponent("plugin.json")
            guard fileManager.fileExists(atPath: manifestURL.path) else { continue }

            do {
                let data = try Data(contentsOf: manifestURL)
                let manifest = try JSONDecoder().decode(PluginManifest.self, from: data)
                let scripts = try loadScripts(for: manifest, root: entry)
                result.append(LoadedPlugin(manifest: manifest, root: entry, scripts: scripts))
            } catch {
                NSLog("Plugin load failed at \(manifestURL.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return result
    }

    private func loadScripts(for manifest: PluginManifest, root: URL) throws -> [PluginUserScript] {
        try manifest.scripts.map { script in
            let scriptURL = root.appendingPathComponent(script.file)
            let source = try String(contentsOf: scriptURL, encoding: .utf8)
            return PluginUserScript(
                id: script.id,
                source: source,
                injectionPoint: script.injectAt,
                allowsMessaging: script.allowsMessaging
            )
        }
    }

    private func pluginRoots() -> [URL] {
        var roots: [URL] = []
        let cwd = URL(fileURLWithPath: fileManager.currentDirectoryPath)
        roots.append(cwd.appendingPathComponent("plugins", isDirectory: true))
        roots.append(ensureUserPluginsDirectory())

        if let bundleRoot = Bundle.main.resourceURL?.appendingPathComponent("Plugins", isDirectory: true),
           fileManager.fileExists(atPath: bundleRoot.path) {
            roots.append(bundleRoot)
        }

        return roots
    }

    @discardableResult
    private func ensureUserPluginsDirectory() -> URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: fileManager.currentDirectoryPath)
        let folder = appSupport
            .appendingPathComponent("FuckHWP", isDirectory: true)
            .appendingPathComponent("Plugins", isDirectory: true)

        if !fileManager.fileExists(atPath: folder.path) {
            try? fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        }

        return folder
    }
}
