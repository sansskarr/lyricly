// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Lyricly",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Lyricly", targets: ["Lyricly"])],
    dependencies: [.package(url: "https://github.com/jpsim/Yams.git", exact: "6.2.2")],
    targets: [
        .executableTarget(name: "Lyricly", dependencies: ["Yams"], exclude: ["Shaders"], resources: [.copy("Resources/LyriclyBrand.png"), .copy("Resources/ThirdPartyNotices.txt")]),
        .testTarget(name: "LyriclyTests", dependencies: ["Lyricly"], resources: [.copy("Fixtures/VisualCoverage.json")])
    ]
)
