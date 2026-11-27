import Flutter
import UIKit
import SwiftUI

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    // `FlutterSceneDelegate` ya conectó la UIWindow del storyboard. Reutilizarla
    // conserva correctamente el ciclo de vida de la escena y evita una ventana
    // huérfana superpuesta a la real.
    guard let windowScene = scene as? UIWindowScene else { return }
    let appWindow = self.window ?? UIWindow(windowScene: windowScene)
    // Como anfitriona de XCTest la interfaz real registraría el dispositivo con
    // App Check sin Firebase configurado y abortaría antes de las pruebas.
    appWindow.rootViewController = SeismikLaunchEnvironment.isHostingUnitTests
      ? UIViewController()
      : UIHostingController(rootView: NativePrivacyEntry())
    self.window = appWindow
    appWindow.makeKeyAndVisible()
    if !SeismikLaunchEnvironment.isHostingUnitTests, NativePrivacyAccess.isAuthorized(),
       let notification = connectionOptions.notificationResponse?.notification {
      Task { @MainActor in
        SeismikState.shared.handleRemoteNotification(
          notification.request.content.userInfo,
          opened: true,
          receivedAt: notification.date
        )
      }
    }
  }
}

