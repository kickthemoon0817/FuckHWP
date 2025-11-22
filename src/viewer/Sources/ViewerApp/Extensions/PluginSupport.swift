import Foundation

enum PluginCapability: String, Decodable {
    case editor
    case overlay
    case exporter
}

enum PluginInjectionPoint: String, Decodable {
    case documentStart
    case documentEnd
}

struct PluginManifest: Decodable {
    struct Script: Decodable, Identifiable {
        let id: String
        let file: String
        let injectAt: PluginInjectionPoint
        let allowsMessaging: Bool
    }

    let id: String
    let name: String
    let version: String
    let author: String?
    let description: String?
    let capabilities: [PluginCapability]
    let scripts: [Script]

    var supportsEditing: Bool {
        capabilities.contains(.editor)
    }
}

struct PluginUserScript {
    let id: String
    let source: String
    let injectionPoint: PluginInjectionPoint
    let allowsMessaging: Bool
}

struct LoadedPlugin: Identifiable {
    let manifest: PluginManifest
    let root: URL
    let scripts: [PluginUserScript]

    var id: String {
        manifest.id
    }

    var supportsEditing: Bool {
        manifest.supportsEditing
    }
}
