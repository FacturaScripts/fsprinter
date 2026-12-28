import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  /// Actividad que evita que macOS ralentice la app (App Nap) cuando está
  /// oculta en la bandeja: retrasaría el heartbeat y la impresión. Permite que
  /// el equipo entre en reposo con normalidad.
  private var backgroundActivity: NSObjectProtocol?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    backgroundActivity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep,
      reason: "Esperando trabajos de impresión"
    )
    super.applicationDidFinishLaunching(notification)
  }

  /// Cerrar la ventana solo la oculta en la bandeja: la app sigue imprimiendo.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  /// Abrir la app desde el Dock, el Finder o Spotlight con la ventana oculta la
  /// vuelve a mostrar, junto con su icono del Dock.
  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    guard !flag, let window = mainFlutterWindow, !window.isMiniaturized else {
      return true
    }
    sender.setActivationPolicy(.regular)
    window.makeKeyAndOrderFront(nil)
    sender.activate(ignoringOtherApps: true)
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
