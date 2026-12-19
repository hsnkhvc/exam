// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "VocabCore",
    defaultLocalization: "tr",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "VocabCore", targets: ["VocabCore"])
    ],
    targets: [
        .target(name: "VocabCore"),
        .testTarget(name: "VocabCoreTests", dependencies: ["VocabCore"])
    ]
)
