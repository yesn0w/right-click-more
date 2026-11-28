// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "RightClickMore",
    defaultLocalization: "en",
    platforms: [.macOS("15.5")],
    products: [.library(name: "RightClickMoreCore", targets: ["RightClickMoreCore"])],
    targets: [
        .target(name: "RightClickMoreCore", exclude: ["Resources/README.md", "Resources/README.zh-CN.md"], resources: [.copy("Resources/BlankDocuments"), .process("Resources/en.lproj")]),
        .testTarget(name: "RightClickMoreCoreTests", dependencies: ["RightClickMoreCore"])
    ]
)
