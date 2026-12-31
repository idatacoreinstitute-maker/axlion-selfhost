// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AxlionSelfHost",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Axlion", targets: ["AxlionSelfHost"]),
        .library(name: "AxlionCore", targets: ["AxlionCore"])
    ],
    targets: [
        .target(name: "AxlionCore"),
        .executableTarget(name: "AxlionSelfHost", dependencies: ["AxlionCore"]),
        .testTarget(name: "AxlionCoreTests", dependencies: ["AxlionCore"])
    ]
)
