// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "UmamiKit",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
    ],
    products: [
        .library(name: "UmamiKit", targets: ["UmamiKit"]),
    ],
    targets: [
        .target(
            name: "UmamiKit",
            resources: [.copy("Resources/PrivacyInfo.xcprivacy")]
        ),
        .testTarget(
            name: "UmamiKitTests",
            dependencies: ["UmamiKit"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
