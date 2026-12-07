// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LumaFollow",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "CDisplay", linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreGraphics")]),
        .target(name: "BrightnessCore"),
        .executableTarget(name: "LumaFollow", dependencies: ["CDisplay", "BrightnessCore"]),
        .testTarget(name: "BrightnessCoreTests", dependencies: ["BrightnessCore"]),
    ]
)
