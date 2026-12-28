// swift-tools-version: 6.0
import PackageDescription
import Foundation

// SwiftPM 6.4 assumes Xcode's directory layout when linking Testing with
// the standalone Command Line Tools. Keep any extra search paths test-only.
let developer = "/Library/Developer/CommandLineTools/Library/Developer"
let macros = "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
let testingPlugin: [SwiftSetting] = FileManager.default.fileExists(atPath: macros)
    ? [.unsafeFlags(["-Xfrontend", "-load-plugin-library", "-Xfrontend", macros])]
    : []
let testingPaths: [LinkerSetting] = FileManager.default.fileExists(atPath: developer + "/Frameworks/Testing.framework")
    ? [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", developer + "/Frameworks",
                     "-Xlinker", "-rpath", "-Xlinker", developer + "/usr/lib"])]
    : []

let package = Package(
    name: "DockPin",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "DockLogic"),
        .executableTarget(name: "DockPin", dependencies: ["DockLogic"]),
        .testTarget(name: "DockPinTests", dependencies: ["DockPin", "DockLogic"],
                    swiftSettings: testingPlugin, linkerSettings: testingPaths),
        .testTarget(name: "DockLogicTests", dependencies: ["DockLogic"],
                    swiftSettings: testingPlugin, linkerSettings: testingPaths)
    ]
)
