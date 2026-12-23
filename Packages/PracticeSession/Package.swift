// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PracticeSession",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "PracticeSession", targets: ["PracticeSession"])],
    dependencies: [.package(path: "../MusicCore"), .package(path: "../PracticeModel"),
                   .package(path: "../PracticeEngine"), .package(path: "../PracticeStore")],
    targets: [
        .target(name: "PracticeSession", dependencies: ["MusicCore", "PracticeModel", "PracticeEngine", "PracticeStore"]),
        .testTarget(name: "PracticeSessionTests",
                    dependencies: ["PracticeSession", "MusicCore", "PracticeModel", "PracticeEngine", "PracticeStore"]),
    ],
    swiftLanguageVersions: [.v5]
)
