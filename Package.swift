// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Quickshift",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .executable(name: "Quickshift", targets: ["Quickshift"]),
        .library(name: "QuickshiftCore", targets: ["QuickshiftCore"]),
    ],
    targets: [
        .target(
            name: "QuickshiftCore",
            path: "Sources/QuickshiftCore"
        ),
        .executableTarget(
            name: "Quickshift",
            dependencies: ["QuickshiftCore"],
            path: "Sources/Quickshift",
            swiftSettings: [
                .defaultIsolation(MainActor.self),
            ],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
            ]
        ),
        .testTarget(
            name: "QuickshiftCoreTests",
            dependencies: ["QuickshiftCore"],
            path: "Tests/QuickshiftCoreTests"
        ),
    ]
)
