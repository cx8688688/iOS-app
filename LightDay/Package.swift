// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LightDay",
    platforms: [.macOS(.v13), .iOS(.v17)],
    targets: [
        .target(name: "LightDay", path: "Core", exclude: ["README.md"]),
        .testTarget(name: "LightDayTests", dependencies: ["LightDay"], path: "Tests", exclude: ["README.md"])
    ]
)
