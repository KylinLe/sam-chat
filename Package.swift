// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "SAMChat",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .library(name: "SAMChatCore", targets: ["SAMChatCore"]),
        .executable(name: "SAMChat", targets: ["SAMChat"])
    ],
    targets: [
        .target(name: "SAMChatCore"),
        .executableTarget(
            name: "SAMChat",
            dependencies: ["SAMChatCore"]
        ),
        .testTarget(
            name: "SAMChatCoreTests",
            dependencies: ["SAMChatCore"]
        )
    ],
    swiftLanguageVersions: [.v5]
)
