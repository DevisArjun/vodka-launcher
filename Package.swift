// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "VODKALauncher",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "VODKALauncherCore",
            targets: ["VODKALauncherCore"]
        ),
        .executable(
            name: "VODKALauncher",
            targets: ["VODKALauncher"]
        ),
    ],
    targets: [
        .target(
            name: "VODKALauncherCore",
            path: "Sources/VODKALauncherCore"
        ),
        .executableTarget(
            name: "VODKALauncher",
            dependencies: ["VODKALauncherCore"],
            path: "Sources/VODKALauncher"
        ),
        .testTarget(
            name: "VODKALauncherCoreTests",
            dependencies: ["VODKALauncherCore"],
            path: "Tests/VODKALauncherCoreTests"
        ),
    ]
)
