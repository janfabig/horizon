// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Horizon",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "HorizonCore"),
        .executableTarget(name: "Horizon", dependencies: ["HorizonCore"]),
        .testTarget(name: "HorizonTests", dependencies: ["HorizonCore", "Horizon"]),
    ],
    swiftLanguageModes: [.v5]
)
