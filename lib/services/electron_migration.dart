import 'dart:convert';
import 'dart:io';

import '../models/link_config.dart';
import '../models/printer_ref.dart';
import 'settings_repository.dart';
import 'stores.dart';

/// Trae la configuración de la app antigua (fsprinter 1.x, hecha con Electron)
/// la primera vez que se abre esta, para que al actualizar siga imprimiendo sin
/// tener que configurarla otra vez.
///
/// La app antigua guardaba una sola conexión en `settings.json`:
///
/// ```json
/// {
///   "api": {"url": "https://...", "key": "..."},
///   "printer": {"name": "cola del sistema", "len": "48"},
///   "poll": {"interval": 15}
/// }
/// ```
///
/// El archivo solo se lee: si se vuelve a la versión anterior, sigue ahí.
class ElectronMigration {
  static const _doneKey = 'electron_migrated';

  /// Id del vínculo importado. Es fijo para que repetir la importación, si la
  /// app se cerrase a medias, no lo duplique.
  static const linkId = 'electron';

  /// Almacén donde se anota que la importación ya se ha hecho.
  final KeyValueStore store;

  /// Vínculos de esta app, donde se crea el importado.
  final SettingsRepository repository;

  /// Configuración de la app antigua, o null si aquí no existió (móvil).
  final File? settingsFile;

  const ElectronMigration({
    required this.store,
    required this.repository,
    required this.settingsFile,
  });

  /// Archivo donde la app antigua guardaba su configuración en este sistema
  /// (la carpeta `userData` de Electron), o null si no la había.
  static File? defaultSettingsFile({
    String? platform,
    Map<String, String>? environment,
  }) {
    final env = environment ?? Platform.environment;
    final home = env['HOME'];
    final String? base = switch (platform ?? Platform.operatingSystem) {
      'windows' => env['APPDATA'],
      'macos' => home == null ? null : '$home/Library/Application Support',
      'linux' => (env['XDG_CONFIG_HOME']?.isNotEmpty ?? false)
          ? env['XDG_CONFIG_HOME']
          : (home == null ? null : '$home/.config'),
      _ => null,
    };
    return base == null || base.isEmpty
        ? null
        : File('$base/fsprinter/settings.json');
  }

  /// Importa la conexión antigua si esta app aún no tiene vínculos y no se
  /// había importado ya. Devuelve true si ha creado el vínculo.
  ///
  /// Un archivo ilegible se ignora: no debe impedir que la app arranque.
  Future<bool> run() async {
    final file = settingsFile;
    if (file == null || await store.getString(_doneKey) != null) {
      return false;
    }

    // Quien ya usa esta app no debe ver aparecer la conexión antigua si algún
    // día borra todos sus vínculos.
    if ((await repository.loadLinks()).isNotEmpty) {
      await store.setString(_doneKey, '1');
      return false;
    }

    final LinkConfig? link;
    try {
      if (!await file.exists()) {
        return false;
      }
      link = parse(await file.readAsString());
    } on FileSystemException {
      return false;
    } on FormatException {
      return false;
    }
    if (link == null) {
      return false;
    }

    await repository.saveLink(link);
    await store.setString(_doneKey, '1');
    return true;
  }

  /// Convierte el `settings.json` antiguo en un vínculo, o devuelve null si no
  /// llegó a configurarse. Lanza [FormatException] si no es JSON.
  static LinkConfig? parse(String raw) {
    final settings = jsonDecode(raw);
    if (settings is! Map) {
      return null;
    }

    final url = _text(settings['api'], 'url');
    final apiKey = _text(settings['api'], 'key');
    if (url.isEmpty || apiKey.isEmpty) {
      return null;
    }

    final printer = _text(settings['printer'], 'name');
    final host = Uri.tryParse(url)?.host ?? '';
    return LinkConfig(
      id: linkId,
      name: host.isEmpty ? url : host,
      apiUrl: url,
      apiKey: apiKey,
      // La app antigua solo imprimía por las colas del sistema.
      printer: printer.isEmpty
          ? null
          : PrinterRef(
              type: PrinterType.spooler, address: printer, label: printer),
      lineLen: int.tryParse(_text(settings['printer'], 'len')) ?? 48,
      pollingSeconds: int.tryParse(_text(settings['poll'], 'interval')) ?? 0,
    );
  }

  /// Valor de [key] en [group] como texto, o vacío si falta.
  static String _text(dynamic group, String key) =>
      group is Map ? '${group[key] ?? ''}'.trim() : '';
}
