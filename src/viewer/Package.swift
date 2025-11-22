// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FuckHWP",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "FuckHWP", targets: ["ViewerApp"])
    ],
    targets: [
        .executableTarget(
            name: "ViewerApp",
            dependencies: [],
            swiftSettings: [
                .unsafeFlags(["-parse-as-library"])
            ],
            linkerSettings: [
                .linkedFramework("WebKit")
            ]
        )
    ]
)
