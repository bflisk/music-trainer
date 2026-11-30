// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "DetectorKit",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "DetectorKit", targets: ["DetectorKit"])],
    targets: [
        .target(name: "DetectorKit"),
        .testTarget(name: "DetectorKitTests", dependencies: ["DetectorKit"]),
    ],
    swiftLanguageVersions: [.v5]
)
