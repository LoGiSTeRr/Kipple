// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KippleCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "KippleCore", targets: ["KippleCore"])
    ],
    targets: [
        .target(
            name: "KippleCore",
            resources: [.copy("Resources/Culprits.json"), .copy("Resources/AIPrompt.json")]
        ),
        .testTarget(
            name: "KippleCoreTests",
            dependencies: ["KippleCore"]
        )
    ]
)
