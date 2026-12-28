import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/services/reconnect_watcher.dart';

void main() {
  late DateTime now;
  late Set<String> addresses;
  late int reconnects;
  late ReconnectWatcher watcher;

  setUp(() async {
    now = DateTime(2026);
    addresses = {'192.168.1.10'};
    reconnects = 0;
    // El intervalo es largo para que solo cuenten las llamadas a check().
    watcher = ReconnectWatcher(
      onReconnect: () => reconnects++,
      interval: const Duration(hours: 1),
      addresses: () async => addresses,
      now: () => now,
    );
    watcher.start();
    await pumpEventQueue();
  });

  tearDown(() => watcher.dispose());

  test('sin cambios no reconecta', () async {
    now = now.add(const Duration(hours: 1));
    await watcher.check();
    expect(reconnects, 0);
  });

  test('un salto del reloj indica suspensión y reconecta', () async {
    now = now.add(const Duration(hours: 3));
    await watcher.check();
    await watcher.check();
    expect(reconnects, 1);
  });

  test('reconecta al recuperar la red, no al perderla', () async {
    addresses = {};
    await watcher.check();
    expect(reconnects, 0);

    addresses = {'192.168.1.10'};
    await watcher.check();
    expect(reconnects, 1);
  });

  test('reconecta al cambiar de red', () async {
    addresses = {'10.0.0.5'};
    await watcher.check();
    expect(reconnects, 1);
  });

  test('tras dispose no reconecta', () async {
    watcher.dispose();
    addresses = {'10.0.0.5'};
    await watcher.check();
    expect(reconnects, 0);
  });
}
