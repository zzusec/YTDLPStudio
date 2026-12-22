// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "iDown",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "iDown", targets: ["iDown"])
    ],
    targets: [
        .executableTarget(
            name: "iDown",
            path: "Sources/iDown"
        ),
        .testTarget(
            name: "iDownTests",
            dependencies: ["iDown"],
            path: "Tests/iDownTests"
        )
    ]
)
