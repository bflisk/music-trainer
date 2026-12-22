// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PracticeEngine",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "PracticeEngine", targets: ["PracticeEngine"])],
    dependencies: [.package(path: "../MusicCore"), .package(path: "../PracticeModel")],
    targets: [
        .target(name: "PracticeEngine", dependencies: ["MusicCore", "PracticeModel"]),
        .testTarget(name: "PracticeEngineTests", dependencies: ["PracticeEngine", "PracticeModel", "MusicCore"]),
    ],
    swiftLanguageVersions: [.v5]
)
