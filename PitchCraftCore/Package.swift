// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PitchCraftCore",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "PitchCraftCore",
            targets: ["PitchCraftCore"]
        )
    ],
    targets: [
        .target(
            name: "PitchCraftCore",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "PitchCraftCoreTests",
            dependencies: ["PitchCraftCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
