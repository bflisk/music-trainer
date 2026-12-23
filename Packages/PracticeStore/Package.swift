// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PracticeStore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "PracticeStore", targets: ["PracticeStore"])],
    dependencies: [.package(path: "../PracticeModel")],
    targets: [
        .target(name: "PracticeStore", dependencies: ["PracticeModel"]),
        .testTarget(name: "PracticeStoreTests", dependencies: ["PracticeStore", "PracticeModel"]),
    ],
    swiftLanguageVersions: [.v5]
)
