// swift-tools-version: 5.10
import PackageDescription

// BubbleCore: platform-neutral logic (route sampling, forecasts, scoring, plan encoding).
let package = Package(
    name: "BubbleCore",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "BubbleCore", targets: ["BubbleCore"]),
    ],
    targets: [
        .target(name: "BubbleCore"),
        .testTarget(name: "BubbleCoreTests", dependencies: ["BubbleCore"]),
    ]
)
