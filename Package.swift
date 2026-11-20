// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppsDotMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "AppsDotMac", targets: ["AppsDotMac"])
    ],
    targets: [
        .executableTarget(
            name: "AppsDotMac",
            path: "Sources/AppsDotMac"
        )
    ]
)
