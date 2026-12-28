import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/models/link_config.dart';
import 'package:fsprinter/models/printer_ref.dart';
import 'package:fsprinter/services/electron_migration.dart';
import 'package:fsprinter/services/settings_repository.dart';
import 'package:fsprinter/services/stores.dart';

/// Configuración tal y como la guarda fsprinter 1.5.3.
const _settings = {
  'api': {'url': 'https://fs.example.com/', 'key': 'clave'},
  'printer': {'name': 'XPrinter 80', 'len': '42'},
  'poll': {'interval': 15},
};

void main() {
  late Directory dir;
  late File file;
  late SettingsRepository repo;
  late ElectronMigration migration;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('fsprinter_test_');
    file = File('${dir.path}/settings.json');
    final store = MemoryStore();
    repo = SettingsRepository(store: store, secrets: MemorySecretStore());
    migration =
        ElectronMigration(store: store, repository: repo, settingsFile: file);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('importa la conexión, la impresora y el sondeo', () async {
    file.writeAsStringSync(jsonEncode(_settings));

    expect(await migration.run(), isTrue);

    final link = (await repo.loadLinks()).single;
    expect(link.name, 'fs.example.com');
    expect(link.apiUrl, 'https://fs.example.com/');
    expect(link.apiKey, 'clave');
    expect(link.printer!.type, PrinterType.spooler);
    expect(link.printer!.address, 'XPrinter 80');
    expect(link.lineLen, 42);
    expect(link.pollingSeconds, 15);
    expect(link.sendInit, isTrue);
    expect(link.enabled, isTrue);
    expect(jsonDecode(file.readAsStringSync()), _settings,
        reason: 'el archivo antiguo no se toca');
  });

  test('solo importa una vez, aunque se borre el vínculo', () async {
    file.writeAsStringSync(jsonEncode(_settings));
    await migration.run();
    await repo.deleteLink(ElectronMigration.linkId);

    expect(await migration.run(), isFalse);
    expect(await repo.loadLinks(), isEmpty);
  });

  test('no toca nada si la app ya tiene vínculos, ni al borrarlos', () async {
    file.writeAsStringSync(jsonEncode(_settings));
    await repo.saveLink(const LinkConfig(
        id: 'a', name: 'a', apiUrl: 'https://a.example', apiKey: 'k'));

    expect(await migration.run(), isFalse);
    expect((await repo.loadLinks()).single.id, 'a');

    await repo.deleteLink('a');
    expect(await migration.run(), isFalse);
  });

  test('sin archivo, ilegible o sin configurar no crea nada', () async {
    expect(await migration.run(), isFalse);
    for (final raw in ['', '{', '[]', '{}', '{"printer":{"name":"X"}}',
        '{"api":{"url":"https://a.example"}}', '{"api":null}']) {
      file.writeAsStringSync(raw);
      expect(await migration.run(), isFalse, reason: raw);
    }
    expect(await repo.loadLinks(), isEmpty);
  });

  test('valores que faltan toman los de por defecto', () {
    final link = ElectronMigration.parse(
        '{"api":{"url":"https://a.example","key":"k"},"printer":{"len":""}}')!;
    expect(link.printer, isNull);
    expect(link.lineLen, 48);
    expect(link.pollingSeconds, 0);
  });

  test('busca el archivo en la carpeta de Electron de cada sistema', () {
    String? path(String platform, Map<String, String> env) =>
        ElectronMigration.defaultSettingsFile(
                platform: platform, environment: env)
            ?.path;

    expect(path('windows', {'APPDATA': r'C:\Users\a\AppData\Roaming'}),
        r'C:\Users\a\AppData\Roaming/fsprinter/settings.json');
    expect(path('macos', {'HOME': '/Users/a'}),
        '/Users/a/Library/Application Support/fsprinter/settings.json');
    expect(path('linux', {'HOME': '/home/a'}),
        '/home/a/.config/fsprinter/settings.json');
    expect(path('linux', {'HOME': '/home/a', 'XDG_CONFIG_HOME': '/cfg'}),
        '/cfg/fsprinter/settings.json');
    expect(path('android', {'HOME': '/'}), isNull);
    expect(path('windows', {}), isNull);
  });
}
