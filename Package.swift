// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DiskSlimAI",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DiskSlimAI", targets: ["DiskSlimAI"])
    ],
    targets: [
        .executableTarget(
            name: "DiskSlimAI",
            path: "Sources/DiskSlimAI"
        )
    ]
)
