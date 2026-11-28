// swift-tools-version: 5.9

// Proyecto de app de Swift Playgrounds. Se abre en Swift Playgrounds (iPad o Mac) o en Xcode.
// Mantener este formato tal cual: Swift Playgrounds solo entiende manifiestos con esta forma.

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
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .landscapeRight,
                .landscapeLeft,
                .portrait,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "."
        )
    ]
)
