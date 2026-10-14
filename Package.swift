// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ModelCleanup",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ModelCleanup", targets: ["ModelCleanup"]),
    ],
    targets: [
        .target(name: "ModelCleanupCore"),
        .executableTarget(name: "ModelCleanup", dependencies: ["ModelCleanupCore"]),
        .testTarget(name: "ModelCleanupCoreTests", dependencies: ["ModelCleanupCore"]),
        .testTarget(name: "ModelCleanupTests", dependencies: ["ModelCleanup", "ModelCleanupCore"]),
    ]
)
