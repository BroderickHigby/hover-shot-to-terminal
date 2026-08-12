// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "HoverShot",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "HoverShot", targets: ["HoverShot"]),
        .library(name: "HoverShotCore", targets: ["HoverShotCore"])
    ],
    targets: [
        .target(name: "HoverShotCore"),
        .executableTarget(name: "HoverShot", dependencies: ["HoverShotCore"]),
        .testTarget(name: "HoverShotCoreTests", dependencies: ["HoverShotCore"])
    ]
)
