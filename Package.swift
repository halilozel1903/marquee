// swift-tools-version: 6.0
// The app is built by Marquee.xcodeproj. This package runs the tests of the catalog on any machine: swift test
import PackageDescription

let package = Package(
    name: "MarqueeCatalog",
    platforms: [.macOS(.v14), .tvOS(.v17)],
    targets: [
        .target(
            name: "MarqueeCatalog",
            path: "Marquee",
            exclude: ["Assets.xcassets", "Components", "Screens", "Theme", "MarqueeApp.swift", "Catalog/CatalogEnvironment.swift"],
            sources: ["Models", "Catalog"]
        ),
        .testTarget(name: "MarqueeCatalogTests", dependencies: ["MarqueeCatalog"], path: "Tests"),
    ]
)
