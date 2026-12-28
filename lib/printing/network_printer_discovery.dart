import 'dart:io';

import '../models/printer_ref.dart';
import 'printer_driver.dart';

/// Indica si [host] acepta conexiones en [port].
typedef PortProbe = Future<bool> Function(String host, int port);

/// Devuelve las direcciones IPv4 de este dispositivo.
typedef LocalAddresses = Future<List<String>> Function();

/// Busca impresoras en la red local probando el puerto RAW en cada dirección.
///
/// Se prueba el puerto, y no Bonjour, porque muchas impresoras térmicas no se
/// anuncian en la red. Solo se abre y se cierra la conexión, sin enviar nada:
/// una consulta de modelo imprimiría basura en las que no hablan ESC/POS.
class NetworkPrinterDiscovery implements PrinterDiscovery {
  /// Direcciones que se prueban a la vez.
  static const _concurrency = 64;

  /// Puerto RAW que se busca.
  final int port;

  final PortProbe _probe;
  final LocalAddresses _localAddresses;

  const NetworkPrinterDiscovery({
    this.port = 9100,
    this._probe = _canConnect,
    this._localAddresses = _deviceAddresses,
  });

  /// Impresoras encontradas, ordenadas por dirección. Dart no da la máscara de
  /// red, así que se recorre la subred /24 de cada dirección privada.
  @override
  Future<List<PrinterRef>> discover() async {
    final networks = {
      for (final address in await _localAddresses())
        if (_isPrivate(address)) address.substring(0, address.lastIndexOf('.')),
    };
    final hosts = [
      for (final network in networks)
        for (var i = 1; i < 255; i++) '$network.$i',
    ];

    final found = <String>{};
    final pending = hosts.iterator;
    Future<void> worker() async {
      while (pending.moveNext()) {
        final host = pending.current;
        if (await _probe(host, port)) {
          found.add(host);
        }
      }
    }

    await Future.wait([for (var i = 0; i < _concurrency; i++) worker()]);

    return [
      for (final host in hosts)
        if (found.contains(host))
          PrinterRef(
            type: PrinterType.network,
            address: host,
            port: port,
            label: '$host:$port',
          ),
    ];
  }

  static bool _isPrivate(String address) {
    final parts = address.split('.').map(int.parse).toList();
    return parts[0] == 10 ||
        (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) ||
        (parts[0] == 192 && parts[1] == 168);
  }

  static Future<bool> _canConnect(String host, int port) async {
    try {
      final socket = await Socket.connect(host, port,
          timeout: const Duration(milliseconds: 700));
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<String>> _deviceAddresses() async {
    final interfaces =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    return [
      for (final interface in interfaces)
        for (final address in interface.addresses) address.address,
    ];
  }
}
