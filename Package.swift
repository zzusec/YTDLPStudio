// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "iReel",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "iReel", targets: ["iReel"])
    ],
    targets: [
        .executableTarget(
            name: "iReel",
            path: "Sources/iReel"
        ),
        .testTarget(
            name: "iReelTests",
            dependencies: ["iReel"],
            path: "Tests/iReelTests"
        )
    ]
)
