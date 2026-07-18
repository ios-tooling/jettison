// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Jettison",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .library(name: "Jettison", targets: ["Jettison"]),
        .library(name: "JettisonTestSupport", targets: ["JettisonTestSupport"]),
    ],
    targets: [
        .target(name: "Jettison"),
        .target(name: "JettisonTestSupport", dependencies: ["Jettison"]),
        .testTarget(name: "JettisonTests", dependencies: ["Jettison", "JettisonTestSupport"]),
    ]
)
