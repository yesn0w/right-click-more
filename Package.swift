// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "RightClickMore",
    platforms: [.macOS("15.5")],
    products: [.library(name: "RightClickMoreCore", targets: ["RightClickMoreCore"])],
    targets: [
        .target(name: "RightClickMoreCore", exclude: ["Resources/README.md"], resources: [.copy("Resources/BlankDocuments")]),
        .testTarget(name: "RightClickMoreCoreTests", dependencies: ["RightClickMoreCore"])
    ]
)
