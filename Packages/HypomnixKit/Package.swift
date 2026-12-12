// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
]

let package = Package(
    name: "HypomnixKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "Domain", targets: ["Domain"]),
        .library(name: "Application", targets: ["Application"]),
        .library(name: "Infrastructure", targets: ["Infrastructure"]),
        .library(name: "Presentation", targets: ["Presentation"]),
    ],
    targets: [
        // Pure business rules. Must never import AppKit, SwiftUI or Foundation I/O.
        .target(name: "Domain", swiftSettings: strictSettings),
        .target(name: "Application", dependencies: ["Domain"], swiftSettings: strictSettings),
        .target(name: "Infrastructure", dependencies: ["Domain", "Application"], swiftSettings: strictSettings),
        .target(name: "Presentation", dependencies: ["Domain", "Application"], swiftSettings: strictSettings),
        .testTarget(name: "DomainTests", dependencies: ["Domain"], swiftSettings: strictSettings),
        .testTarget(name: "ApplicationTests", dependencies: ["Application"], swiftSettings: strictSettings),
        .testTarget(name: "InfrastructureTests", dependencies: ["Infrastructure"], swiftSettings: strictSettings),
        .testTarget(name: "PresentationTests", dependencies: ["Presentation"], swiftSettings: strictSettings),
    ],
    swiftLanguageModes: [.v6]
)
