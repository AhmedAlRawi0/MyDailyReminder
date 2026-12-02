// swift-tools-version: 6.0
import PackageDescription

// HadithCore: everything that is not UI. Foundation only, so it builds and tests on Linux.
let package = Package(
    name: "HadithCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "HadithCore", targets: ["HadithCore"])],
    targets: [
        .target(name: "HadithCore"),
        .testTarget(name: "HadithCoreTests", dependencies: ["HadithCore"]),
    ]
)
