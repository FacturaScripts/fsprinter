import 'dart:io';
import 'dart:ui' show Size;

import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../app_version.dart';

/// Comportamiento de escritorio: cerrar la ventana la oculta a la bandeja
/// del sistema (la app sigue imprimiendo en segundo plano) y el icono de
/// bandeja permite mostrarla de nuevo o salir del todo.
class TrayService with TrayListener, WindowListener {
  /// Instancia única: la ventana y la bandeja son globales de la app.
  static final TrayService instance = TrayService._();

  TrayService._();

  /// La bandeja solo existe en escritorio.
  static bool get isSupported =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  bool _initialized = false;

  /// Prepara la ventana y el icono de bandeja. Con [startHidden] la ventana no
  /// se muestra.
  Future<void> init({bool startHidden = false}) async {
    if (!isSupported || _initialized) {
      return;
    }
    _initialized = true;

    await windowManager.ensureInitialized();
    windowManager.addListener(this);
    trayManager.addListener(this);

    await trayManager.setIcon(
      switch (Platform.operatingSystem) {
        'windows' => 'assets/tray/tray_icon.ico',
        // Silueta: macOS la pinta de blanco o negro según la barra de menús.
        'macos' => 'assets/tray/tray_icon.png',
        // Linux no la adapta y en un panel oscuro no se vería.
        _ => 'assets/tray/tray_icon_color.png',
      },
      isTemplate: Platform.isMacOS,
    );
    if (!Platform.isLinux) {
      await trayManager.setToolTip('FS Printer');
    }
    await trayManager.setContextMenu(Menu(items: [
      MenuItem(key: 'show', label: 'Mostrar FS Printer'),
      MenuItem.separator(),
      MenuItem(key: 'quit', label: 'Salir'),
    ]));

    const options = WindowOptions(
      title: 'FS Printer $appVersion',
      size: Size(560, 720),
      minimumSize: Size(420, 520),
      center: true,
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      // Cerrar no destruye la ventana: se intercepta en onWindowClose.
      await windowManager.setPreventClose(true);
      if (startHidden) {
        await _setDockIcon(visible: false);
      } else {
        await _showWindow();
      }
    });
  }

  /// Muestra u oculta el icono del Dock en macOS. Con la ventana oculta la app
  /// solo vive en la barra de menús, como en la bandeja de los otros sistemas.
  Future<void> _setDockIcon({required bool visible}) async {
    if (Platform.isMacOS) {
      await windowManager.setSkipTaskbar(!visible);
    }
  }

  /// Muestra la ventana y la trae al frente.
  Future<void> _showWindow() async {
    await _setDockIcon(visible: true);
    await windowManager.show();
    await windowManager.focus();
  }

  /// Cierra la app del todo, sin dejarla en la bandeja.
  Future<void> quit() async {
    await windowManager.setPreventClose(false);
    await trayManager.destroy();
    await windowManager.destroy();
  }

  @override
  void onWindowClose() async {
    if (await windowManager.isPreventClose()) {
      await windowManager.hide();
      await _setDockIcon(visible: false);
    }
  }

  @override
  void onTrayIconMouseDown() async {
    if (Platform.isMacOS) {
      // En macOS el clic en la bandeja despliega el menú.
      await trayManager.popUpContextMenu();
    } else {
      await _showWindow();
    }
  }

  @override
  void onTrayIconRightMouseDown() async {
    await trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    switch (menuItem.key) {
      case 'show':
        await _showWindow();
      case 'quit':
        await quit();
    }
  }
}
