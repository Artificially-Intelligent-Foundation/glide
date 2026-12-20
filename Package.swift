// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Glide",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Glide", targets: ["GlideApp"]),
        .library(name: "GlideBrain", targets: ["GlideBrain"]),
    ],
    dependencies: [
        .package(url: "https://github.com/moonshine-ai/moonshine-swift/", from: "0.1.6"),
    ],
    targets: [
        .target(name: "GlideCore"),
        .target(name: "GlideTransport", dependencies: ["GlideCore"]),
        .target(name: "GlidePerception", dependencies: ["GlideCore"]),
        .target(name: "GlideAction", dependencies: ["GlideCore"]),
        .target(name: "GlideBrain", dependencies: ["GlideCore", "GlideTransport", "GlidePerception", "GlideAction"]),
        .target(name: "GlideVoice", dependencies: ["GlideCore",
                                                   .product(name: "MoonshineVoice", package: "moonshine-swift")]),
        .target(name: "GlideUI", dependencies: ["GlideCore", "GlideBrain", "GlideVoice"], resources: [.process("Resources")]),
        .executableTarget(name: "GlideApp", dependencies: ["GlideCore", "GlideBrain", "GlideUI"]),
        .executableTarget(name: "GlideTestRunner",
                          dependencies: ["GlideCore", "GlideTransport", "GlidePerception",
                                         "GlideAction", "GlideBrain"],
                          path: "Tests/GlideTestRunner"),
    ]
)
