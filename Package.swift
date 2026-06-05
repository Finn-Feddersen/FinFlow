// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FinFlow",
    platforms: [
        .macOS(.v15)
    ],
    targets: [
        .executableTarget(
            name: "FinFlow",
            path: "Sources/FinFlow",
            swiftSettings: [
                // The app's concurrency model is simple and main-actor bound;
                // Swift 5 language mode keeps Timer/AppKit interop friction-free.
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
