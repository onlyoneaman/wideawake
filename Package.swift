// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WideAwake",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "WideAwakeCore", targets: ["WideAwakeCore"]),
        .executable(name: "wideawake", targets: ["wideawake"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
    ],
    targets: [
        .target(
            name: "WideAwakeCore",
            path: "Sources/WideAwakeCore",
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        .executableTarget(
            name: "wideawake",
            dependencies: [
                "WideAwakeCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            path: "Sources/wideawake"
        ),
        .testTarget(
            name: "WideAwakeCoreTests",
            dependencies: ["WideAwakeCore"],
            path: "Tests/WideAwakeCoreTests"
        ),
    ]
)
