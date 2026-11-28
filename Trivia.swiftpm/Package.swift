// swift-tools-version: 5.9

// Proyecto tipo "App" de Swift Playgrounds: se abre con doble clic en Xcode (Mac)
// o en la app Swift Playgrounds (iPad).

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Trivia",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "Trivia",
            targets: ["AppModule"],
            bundleIdentifier: "com.ivanvaladez.trivia",
            displayVersion: "0.1",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .gamepad),
            accentColor: .presetColor(.orange),
            supportedDeviceFamilies: [
                .pad
            ],
            supportedInterfaceOrientations: [
                .landscapeRight,
                .landscapeLeft
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "Sources"
        )
    ]
)
