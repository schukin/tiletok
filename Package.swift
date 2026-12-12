// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TileTok",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "TileTok", targets: ["TileTok"]),
    ],
    targets: [
        .target(name: "TileTokCore"),
        .executableTarget(
            name: "TileTok",
            dependencies: ["TileTokCore"]
        ),
        .testTarget(
            name: "TileTokCoreTests",
            dependencies: ["TileTokCore"]
        ),
        .testTarget(
            name: "TileTokTests",
            dependencies: ["TileTok"]
        ),
    ]
)
