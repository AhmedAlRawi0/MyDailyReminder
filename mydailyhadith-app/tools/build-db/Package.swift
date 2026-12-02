// swift-tools-version: 6.0
import PackageDescription

// Builds data/build/hadith.sqlite from data/build/hadiths.json. macOS only (SQLite3, CryptoKit).
// Run from mydailyhadith-app/: swift run --package-path tools/build-db build-db
let package = Package(
    name: "build-db",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../HadithCore")],
    targets: [
        .executableTarget(name: "build-db", dependencies: [.product(name: "HadithCore", package: "HadithCore")]),
    ]
)
