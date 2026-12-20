// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Harbor",
    platforms: [.macOS(.v14)],
    targets: [
        .binaryTarget(name: "GhosttyKit", path: "vendor/ghostty/macos/GhosttyKit.xcframework"),
        .target(name: "HarborCore"),
        .executableTarget(
            name: "Harbor",
            dependencies: ["GhosttyKit", "HarborCore"],
            linkerSettings: [
                .linkedLibrary("c++"), .linkedLibrary("sqlite3"),
                .linkedFramework("AppKit"), .linkedFramework("AVFoundation"), .linkedFramework("Carbon"), .linkedFramework("CoreText"),
                .linkedFramework("IOSurface"), .linkedFramework("Metal"), .linkedFramework("MetalKit"),
                .linkedFramework("QuartzCore"), .linkedFramework("Quartz"), .linkedFramework("UniformTypeIdentifiers"),
            ]
        ),
        .testTarget(name: "HarborCoreTests", dependencies: ["HarborCore"]),
    ]
)
