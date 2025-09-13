// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MastermindCLI",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(name: "MastermindCLI", targets: ["MastermindCLI"]),
    ],
    dependencies: [
        // No external dependencies
    ],
    targets: [
        .executableTarget(
            name: "MastermindCLI",
            dependencies: []
        )
    ]
)
