// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FerryKit",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FerryKit", targets: ["FerryKit"]),
    ],
    targets: [
        .target(name: "FerryKit"),
        .testTarget(
            name: "FerryKitTests",
            dependencies: ["FerryKit"],
            resources: [.copy("Resources/noise-vectors.json"), .copy("Resources/s17")]
        ),
    ]
)
