import 'dart:io';
import 'dart:typed_data';

import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../models/printer_ref.dart';
import '../services/isolate_lock.dart';
import 'printer_driver.dart';

/// Impresión por Bluetooth con print_bluetooth_thermal: Bluetooth clásico
/// en Android y BLE en iOS y macOS. [PrinterRef.address] es la MAC (Android) o
/// el identificador que da el sistema (iOS y macOS), distinto en cada equipo.
///
/// El plugin mantiene una única conexión Bluetooth global, así que la conexión
/// se establece por trabajo y los trabajos van de uno en uno, aunque sean de
/// impresoras distintas: si no, un ticket podría salir por la que no es.
class BluetoothDriver implements PrinterDriver {
  /// Tamaño de los bloques de escritura: las térmicas Bluetooth suelen
  /// perder datos con escrituras grandes de una sola vez.
  static const _chunkSize = 512;

  /// Intentos y pausa del primer bloque mientras la impresora se prepara.
  static const _readyAttempts = 20;
  static const _readyDelay = Duration(milliseconds: 250);

  @override
  final PrinterRef printer;

  const BluetoothDriver(this.printer);

  /// Turno de la conexión. Está aquí, y no en la cola de impresión, porque el
  /// ticket de prueba se envía sin pasar por ella.
  static const _turn = IsolateLock('fsprinter_bluetooth');

  @override
  Future<void> sendRaw(Uint8List bytes) => _turn.run(() => _send(bytes));

  Future<void> _send(Uint8List bytes) async {
    await _ensureConnected();

    try {
      for (var offset = 0; offset < bytes.length; offset += _chunkSize) {
        final end = (offset + _chunkSize < bytes.length)
            ? offset + _chunkSize
            : bytes.length;
        // Tiene que ser una lista normal: un Uint8List viaja con otro tipo, el
        // plugin no lo reconoce y en iOS ni siquiera responde.
        final block = List<int>.of(bytes.getRange(offset, end));
        var ok = await PrintBluetoothThermal.writeBytes(block);
        // En BLE la conexión se da por hecha antes de descubrir por dónde se
        // escribe. Hasta entonces se rechaza el bloque sin enviar nada, así que
        // repetir el primero no duplica lo impreso.
        if (offset == 0 && (Platform.isIOS || Platform.isMacOS)) {
          for (var i = 1; !ok && i < _readyAttempts; i++) {
            await Future<void>.delayed(_readyDelay);
            ok = await PrintBluetoothThermal.writeBytes(block);
          }
        }
        if (!ok) {
          throw PrinterException(
              'Fallo escribiendo por Bluetooth en ${printer.address}');
        }
      }
    } on PrinterException {
      // Dejar la conexión cerrada para que el siguiente intento reconecte.
      await PrintBluetoothThermal.disconnect;
      rethrow;
    }
  }

  Future<void> _ensureConnected() async {
    if (await PrintBluetoothThermal.connectionStatus) {
      // El plugin solo mantiene una conexión: si es de otra impresora,
      // cerrarla antes de conectar con esta.
      await PrintBluetoothThermal.disconnect;
    }

    final connected = await PrintBluetoothThermal.connect(
        macPrinterAddress: printer.address);
    if (!connected) {
      throw PrinterException(
          'No se pudo conectar por Bluetooth con ${printer.address}');
    }
  }

  @override
  Future<bool> isAvailable() async {
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      return false;
    }
    final paired = await PrintBluetoothThermal.pairedBluetooths;
    return paired.any((device) => device.macAdress == printer.address);
  }
}

/// Impresoras Bluetooth emparejadas con el dispositivo.
class BluetoothDiscovery implements PrinterDiscovery {
  const BluetoothDiscovery();

  @override
  Future<List<PrinterRef>> discover() async {
    if (Platform.isAndroid) {
      // Android 12+ exige permisos runtime para listar/conectar.
      final statuses = await [
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
      ].request();
      if (statuses.values.any((status) => status.isDenied)) {
        return [];
      }
    }

    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      return [];
    }

    final paired = await PrintBluetoothThermal.pairedBluetooths;
    return paired
        .map((device) => PrinterRef(
              type: PrinterType.bluetooth,
              address: device.macAdress,
              label: device.name.isEmpty ? device.macAdress : device.name,
            ))
        .toList();
  }
}
