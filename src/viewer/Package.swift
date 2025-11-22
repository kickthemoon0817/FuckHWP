// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ViewerApp",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "ViewerApp", targets: ["ViewerApp"])
    ],
    targets: [
        .executableTarget(
            name: "ViewerApp",
            dependencies: [],
            linkerSettings: [
                .linkedFramework("WebKit")
            ]
        )
    ]
)
