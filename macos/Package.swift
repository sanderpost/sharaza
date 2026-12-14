// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Sharaza",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Sharaza", targets: ["SharazaApp"]),
        .library(name: "SharazaKit", targets: ["SharazaKit"]),
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0"),
    ],
    targets: [
        .target(
            name: "CSharazaFFI",
            path: "Sources/CSharazaFFI",
            publicHeadersPath: "include"
        ),
        .target(
            name: "SharazaKit",
            dependencies: ["CSharazaFFI"],
            path: "Sources/SharazaKit",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                // Force the static archive. -lsharaza_ffi prefers the cdylib and
                // records an absolute path that only exists on the build machine.
                .unsafeFlags([
                    "-Xlinker", "-force_load",
                    "-Xlinker", "../target/release/libsharaza_ffi.a",
                ]),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("Vision"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreImage"),
                .linkedFramework("ImageIO"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("Security"),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("SystemConfiguration"),
                .linkedFramework("Carbon"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("UserNotifications"),
            ]
        ),
        .executableTarget(
            name: "SharazaApp",
            dependencies: [
                "SharazaKit",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            path: "Sources/SharazaApp",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
            ]
        ),
        .testTarget(
            name: "SharazaTests",
            dependencies: ["SharazaKit"],
            path: "Tests/SharazaTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
    ]
)
