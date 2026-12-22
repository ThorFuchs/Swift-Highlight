// swift-tools-version:6.4
import PackageDescription

let package = Package(
    name: "SwiftHighlight",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "SwiftHighlight", targets: ["SwiftHighlight"]),
        .library(name: "SwiftHighlightHTML", targets: ["SwiftHighlightHTML"]),
        .library(name: "SwiftHighlightApple", targets: ["SwiftHighlightApple"]),
        .library(name: "SwiftHighlightCodeCard", targets: ["SwiftHighlightCodeCard"]),
        .library(name: "SwiftHighlightSwiftUI", targets: ["SwiftHighlightSwiftUI"]),
        .library(name: "SwiftHighlightThemes", targets: ["SwiftHighlightThemes"]),
        .library(name: "SwiftHighlightEditor", targets: ["SwiftHighlightEditor"]),
        .executable(name: "highlight-card", targets: ["highlight-card"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", "1.11.0"..<"3.0.0"),
    ],
    targets: [
        .target(name: "SwiftHighlight", path: "Sources/HighlightKit", exclude: ["Rendering"], swiftSettings: [
            .enableUpcomingFeature("ExistentialAny"), .enableUpcomingFeature("InternalImportsByDefault")]),
        .target(name: "SwiftHighlightHTML", dependencies: ["SwiftHighlight"]),
        .target(name: "SwiftHighlightApple", dependencies: ["SwiftHighlight"], path: "Sources/HighlightKit/Rendering"),
        .target(name: "SwiftHighlightCodeCard", dependencies: ["SwiftHighlight", "SwiftHighlightHTML"]),
        .target(name: "SwiftHighlightSwiftUI", dependencies: ["SwiftHighlight", "SwiftHighlightApple", "SwiftHighlightCodeCard"]),
        .target(name: "SwiftHighlightEditor", dependencies: ["SwiftHighlight", "SwiftHighlightApple", "SwiftHighlightSwiftUI"]),
        .target(name: "SwiftHighlightThemes", dependencies: ["SwiftHighlight", .product(name: "JSON", package: "Swift-JSON")]),
        .executableTarget(name: "highlight-card", dependencies: [
            "SwiftHighlight", "SwiftHighlightCodeCard",
            .target(name: "SwiftHighlightSwiftUI", condition: .when(platforms: [.macOS])),
        ]),
        .testTarget(name: "EditorTests", dependencies: ["SwiftHighlight", "SwiftHighlightApple", "SwiftHighlightSwiftUI", "SwiftHighlightEditor"]),
        .testTarget(name: "CodeCardTests", dependencies: ["SwiftHighlight", "SwiftHighlightHTML", "SwiftHighlightCodeCard", "SwiftHighlightSwiftUI"]),
        .testTarget(name: "HighlightKitTests", dependencies: ["SwiftHighlight", "SwiftHighlightApple", "SwiftHighlightHTML", "SwiftHighlightThemes"], resources: [.copy("Fixtures"), .copy("PluginFixtures")]),
        .executableTarget(name: "highlight-bench", dependencies: ["SwiftHighlight", "SwiftHighlightApple"], path: "Benchmarks/highlight-bench"),
    ]
)
