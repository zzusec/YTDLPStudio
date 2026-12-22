// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "YTDLPStudio",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "YTDLPStudio", targets: ["YTDLPStudio"])
    ],
    targets: [
        .executableTarget(
            name: "YTDLPStudio",
            path: "Sources/YTDLPStudio"
        ),
        .testTarget(
            name: "YTDLPStudioTests",
            dependencies: ["YTDLPStudio"],
            path: "Tests/YTDLPStudioTests"
        )
    ]
)
