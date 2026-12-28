import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/app.dart';
import 'package:fsprinter/providers/providers.dart';
import 'package:fsprinter/providers/update_provider.dart';
import 'package:fsprinter/services/electron_migration.dart';
import 'package:fsprinter/services/settings_repository.dart';
import 'package:fsprinter/services/stores.dart';
import 'package:fsprinter/services/update_service.dart';

/// Servicio de actualizaciones que responde siempre lo mismo, sin red.
class _FakeUpdateService extends UpdateService {
  final UpdateInfo? info;

  _FakeUpdateService(this.info);

  @override
  Future<UpdateInfo?> check({String? currentVersion, UpdateTarget? target}) async =>
      info;
}

// El entorno de test usa la locale en_US, así que se comprueban los
// textos en inglés.
void main() {
  Widget buildApp({UpdateInfo? update}) {
    final store = MemoryStore();
    final secrets = MemorySecretStore();
    return ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        secretStoreProvider.overrideWithValue(secrets),
        // Sin archivo: no debe leer la app antigua instalada en este equipo.
        electronMigrationProvider.overrideWithValue(ElectronMigration(
          store: store,
          repository: SettingsRepository(store: store, secrets: secrets),
          settingsFile: null,
        )),
        updateServiceProvider.overrideWithValue(_FakeUpdateService(update)),
      ],
      child: const FsPrinterApp(),
    );
  }

  testWidgets('la app arranca y muestra el estado vacío', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('No links configured'), findsOneWidget);
    expect(find.text('Add link'), findsOneWidget);
  });

  testWidgets('el botón añadir abre el asistente', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add link'));
    await tester.pumpAndSettle();

    expect(find.text('New link'), findsOneWidget);
    expect(find.text('FacturaScripts installation'), findsOneWidget);
  });

  testWidgets('avisa de una versión nueva solo si la hay', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    expect(find.textContaining('new version'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
        buildApp(update: const UpdateInfo(version: '9.0.0')));
    await tester.pumpAndSettle();
    expect(find.text('A new version is available: 9.0.0'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
  });
}
