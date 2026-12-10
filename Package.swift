// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PilotLight",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "PilotCore", targets: ["PilotCore"]),
        .executable(name: "pilotlight", targets: ["pilotlight"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
    ],
    targets: [
        .target(
            name: "PilotCore",
            path: "Sources/PilotCore",
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        .executableTarget(
            name: "pilotlight",
            dependencies: [
                "PilotCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            path: "Sources/pilotlight"
        ),
        .testTarget(
            name: "PilotCoreTests",
            dependencies: ["PilotCore"],
            path: "Tests/PilotCoreTests"
        ),
    ]
)
