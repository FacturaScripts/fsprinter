import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/models/printer_ref.dart';
import 'package:fsprinter/printing/bluetooth_driver.dart';
import 'package:fsprinter/printing/printer_driver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('groons.web.app/print');
  const driver = BluetoothDriver(
      PrinterRef(type: PrinterType.bluetooth, address: 'id-1'));

  final written = <int>[];
  late int notReady;
  late bool connects;

  setUp(() {
    written.clear();
    notReady = 0;
    connects = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'connect':
          return connects;
        case 'writebytes':
          expect(call.arguments, isNot(isA<Uint8List>()),
              reason: 'el plugin solo entiende una lista normal');
          if (notReady > 0) {
            notReady--;
            return false;
          }
          written.addAll((call.arguments as List).cast<int>());
          return true;
        default:
          return false;
      }
    });
  });

  test('envía todos los bytes en orden, también en varios bloques', () async {
    final payload =
        Uint8List.fromList([for (var i = 0; i < 1300; i++) i % 256]);
    await driver.sendRaw(payload);
    expect(written, payload);
  });

  test('en BLE espera a que la impresora esté lista sin duplicar', () async {
    notReady = 3;
    await driver.sendRaw(Uint8List.fromList([27, 64]));
    expect(written, [27, 64]);
  }, skip: Platform.isMacOS ? null : 'solo iOS y macOS usan BLE');

  test('sin conexión es un error de impresión', () async {
    connects = false;
    await expectLater(driver.sendRaw(Uint8List.fromList([1])),
        throwsA(isA<PrinterException>()));
  });

  test('dos impresoras no comparten la conexión a la vez', () async {
    final sent = <String, List<int>>{};
    String? current;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      // Cada paso tarda, para que los trabajos se crucen si no hay turno.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      switch (call.method) {
        case 'connect':
          current = call.arguments as String;
          return true;
        case 'writebytes':
          sent
              .putIfAbsent(current!, () => [])
              .addAll((call.arguments as List).cast<int>());
          return true;
        default:
          return false;
      }
    });

    await Future.wait([
      for (final (id, value) in [('a', 1), ('b', 2)])
        BluetoothDriver(PrinterRef(type: PrinterType.bluetooth, address: id))
            .sendRaw(Uint8List(1300)..fillRange(0, 1300, value)),
    ]);

    expect(sent['a'], List.filled(1300, 1));
    expect(sent['b'], List.filled(1300, 2));
  });
}
