// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Weightless",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Weightless", targets: ["Weightless"]),
    ],
    targets: [
        .target(name: "WeightlessCore", linkerSettings: [.linkedLibrary("sqlite3")]),
        .executableTarget(name: "Weightless", dependencies: ["WeightlessCore"]),
        .testTarget(name: "WeightlessCoreTests", dependencies: ["WeightlessCore"]),
        .testTarget(name: "WeightlessTests", dependencies: ["Weightless", "WeightlessCore"]),
    ]
)
