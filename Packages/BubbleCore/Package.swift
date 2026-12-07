// swift-tools-version: 5.10
import PackageDescription

// BubbleCore: platform-neutral logic (route sampling, forecasts, scoring, plan encoding).
// BubbleUI: SwiftUI views and the observable plan model shared by the app and the Messages
// extension.
let package = Package(
    name: "BubbleCore",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "BubbleCore", targets: ["BubbleCore"]),
        .library(name: "BubbleUI", targets: ["BubbleUI"]),
    ],
    targets: [
        .target(name: "BubbleCore"),
        .target(name: "BubbleUI", dependencies: ["BubbleCore"]),
        .testTarget(name: "BubbleCoreTests", dependencies: ["BubbleCore"]),
    ]
)
