// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DoItRemotelyCore",
    platforms: [.macOS(.v15), .iOS("26.0")],
    products: [
        .library(name: "DoItRemotelyCore", targets: ["DoItRemotelyCore"]),
    ],
    targets: [
        .target(name: "DoItRemotelyCore"),
        .testTarget(name: "DoItRemotelyCoreTests", dependencies: ["DoItRemotelyCore"],
                    resources: [.copy("Fixtures")]),
    ]
)
