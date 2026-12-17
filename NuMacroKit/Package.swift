// swift-tools-version: 6.0
// NuMacroKit/Package.swift — the coaching science library (Foundation only, testable anywhere).
import PackageDescription

let package = Package(
    name: "NuMacroKit",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "NuMacroKit", targets: ["NuMacroKit"])
    ],
    targets: [
        .target(
            name: "NuMacroKit",
            path: "Sources/NuMacroKit",
            resources: [.process("Resources")]
        ),
        .testTarget(name: "NuMacroKitTests", dependencies: ["NuMacroKit"], path: "Tests/NuMacroKitTests")
    ]
)
