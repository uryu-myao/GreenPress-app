// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LightKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LightKit", targets: ["LightKit"])
    ],
    targets: [
        .target(name: "LightKit"),
        .testTarget(name: "LightKitTests", dependencies: ["LightKit"])
    ]
)
