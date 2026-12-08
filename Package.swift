// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Fishtank",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "Fishtank", targets: ["Fishtank"]),
    ],
    targets: [
        .target(
            name: "Fishtank",
            path: "Sources/Fishtank"
        ),
        .testTarget(
            name: "FishtankTests",
            dependencies: ["Fishtank"],
            path: "Tests/FishtankTests"
        ),
    ]
)
