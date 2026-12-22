// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PracticeModel",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "PracticeModel", targets: ["PracticeModel"])],
    dependencies: [.package(path: "../MusicCore")],
    targets: [
        .target(name: "PracticeModel", dependencies: ["MusicCore"]),
        .testTarget(name: "PracticeModelTests", dependencies: ["PracticeModel"]),
    ],
    swiftLanguageVersions: [.v5]
)
