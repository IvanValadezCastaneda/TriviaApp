import SwiftUI
import UIKit

// Punto de entrada. El iPad muestra la vista del presentador (HostRootView).
// Cuando hay una pantalla externa (AirPlay al Apple TV o cable HDMI),
// iPadOS crea una escena aparte y ahí dibujamos la vista del público.

@main
struct TriviaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = GameStore.shared

    var body: some Scene {
        WindowGroup {
            HostRootView()
                .environmentObject(store)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if connectingSceneSession.role == .windowExternalDisplayNonInteractive {
            let config = UISceneConfiguration(name: "Publico", sessionRole: connectingSceneSession.role)
            config.delegateClass = AudienceSceneDelegate.self
            return config
        }
        return UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
    }
}

@MainActor
final class AudienceSceneDelegate: NSObject, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        let root = AudienceRootView().environmentObject(GameStore.shared)
        window.rootViewController = UIHostingController(rootView: root)
        window.isHidden = false
        self.window = window
        GameStore.shared.externalConnected = true
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        GameStore.shared.externalConnected = false
        window = nil
    }
}
