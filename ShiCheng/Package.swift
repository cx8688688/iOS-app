// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ShiCheng",
    platforms: [.macOS(.v14), .iOS(.v17)],
    targets: [
        .target(
            name: "ShiCheng",
            path: "Core",
            exclude: ["README.md"],
            resources: [.process("Guidebook.json"), .process("Beijing.json")]
        ),
        .testTarget(name: "ShiChengTests", dependencies: ["ShiCheng"], path: "Tests", exclude: ["README.md"])
    ]
)
