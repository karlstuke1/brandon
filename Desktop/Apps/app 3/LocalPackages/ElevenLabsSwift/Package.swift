// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ElevenLabsSDK",
    platforms: [
        .iOS(.v16),
    ],
    products: [
        .library(
            name: "ElevenLabsSDK",
            targets: ["ElevenLabsSDK"]
        ),
    ],
    dependencies: [
        .package(path: "../Starscream"),
        .package(path: "../DeviceKit"),
    ],
    targets: [
        .target(
            name: "ElevenLabsSDK",
            dependencies: ["Starscream", "DeviceKit"]
        ),
    ]
)
