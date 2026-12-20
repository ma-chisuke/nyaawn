// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "nyaawn",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "nyaawn", path: "Sources/nyaawn"),
        .testTarget(name: "nyaawnTests", dependencies: ["nyaawn"], path: "Tests/nyaawnTests"),
    ]
)
