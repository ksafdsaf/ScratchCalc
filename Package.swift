// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ScratchCalc",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "ScratchCalc", targets: ["ScratchCalc"])
    ],
    targets: [
        .executableTarget(
            name: "ScratchCalc",
            path: "Sources/ScratchCalc",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "ScratchCalcTests",
            dependencies: ["ScratchCalc"],
            path: "Tests/ScratchCalcTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
