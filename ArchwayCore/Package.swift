// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ArchwayCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "ArchwayCore", targets: ["ArchwayCore"])],
    targets: [
        .target(name: "ArchwayCore", resources: [.process("Resources")]),
        .testTarget(name: "ArchwayCoreTests", dependencies: ["ArchwayCore"]),
    ]
)
