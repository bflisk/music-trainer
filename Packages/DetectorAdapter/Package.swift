// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "DetectorAdapter",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "DetectorAdapter", targets: ["DetectorAdapter"])],
    dependencies: [.package(path: "../DetectorKit"), .package(path: "../MusicCore"), .package(path: "../PracticeModel")],
    targets: [
        .target(name: "DetectorAdapter", dependencies: ["DetectorKit", "MusicCore", "PracticeModel"]),
        .testTarget(name: "DetectorAdapterTests", dependencies: ["DetectorAdapter", "DetectorKit", "MusicCore", "PracticeModel"]),
    ],
    swiftLanguageVersions: [.v5]
)
