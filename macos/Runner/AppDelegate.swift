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

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
