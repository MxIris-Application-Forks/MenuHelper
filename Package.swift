// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "MenuHelperIconCache",
    platforms: [
        .macOS(.v14),
    ],
    targets: [
        .target(
            name: "MenuHelperIconCache",
            path: "Shared/Cache",
            sources: ["AppIconCache.swift"]
        ),
        .target(
            name: "MenuHelperFileOperations",
            path: "Shared/FileSystem"
        ),
        .target(
            name: "MenuHelperAgentCore",
            path: "Shared/Agent"
        ),
        .testTarget(
            name: "MenuHelperIconCacheTests",
            dependencies: ["MenuHelperIconCache"],
            path: "Tests/MenuHelperIconCacheTests"
        ),
        .testTarget(
            name: "MenuHelperFileOperationsTests",
            dependencies: ["MenuHelperFileOperations"],
            path: "Tests/MenuHelperFileOperationsTests"
        ),
        .testTarget(
            name: "MenuHelperAgentCoreTests",
            dependencies: ["MenuHelperAgentCore"],
            path: "Tests/MenuHelperAgentCoreTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
