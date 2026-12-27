// swift-tools-version: 6.4
// The programs on the website. The site build runs them against the documented release.
import PackageDescription

let highlight: [Target.Dependency] = [
    .product(name: "SwiftHighlight", package: "Swift-Highlight"),
    .product(name: "SwiftHighlightHTML", package: "Swift-Highlight"),
]

let package = Package(
    name: "Example",
    platforms: [.macOS(.v15)],
    dependencies: [.package(name: "Swift-Highlight", path: "../../..")],
    targets: [
        .executableTarget(name: "QuickStart", dependencies: highlight),
        .executableTarget(name: "Gallery", dependencies: highlight),
    ],
    swiftLanguageModes: [.v6]
)
