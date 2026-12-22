// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PulseNotch",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "PulseNotch", targets: ["PulseNotch"])
    ],
    targets: [
        .executableTarget(
            name: "PulseNotch",
            path: "Sources/PulseNotch",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("EventKit"),
                .linkedFramework("IOKit"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("Combine")
            ]
        )
    ]
)
