import 'dart:convert';
import 'dart:typed_data';

import '../models/printer_ref.dart';
import 'ipp_client.dart';
import 'local_network_scanner.dart';
import 'printer_driver.dart';

/// Impresión en una impresora compartida en la red por un Mac o un Linux.
///
/// El ordenador hace de puente: recibe el trabajo por IPP y lo pasa tal cual a
/// su impresora, normalmente conectada por USB. La dirección es la URI de la
/// cola: `ipp://192.168.1.10:631/printers/Tickets`.
class SharedPrinterDriver implements PrinterDriver {
  static const _stopped = 5;

  @override
  final PrinterRef printer;

  /// Crea el cliente de cada operación; los tests lo sustituyen.
  final IppClient Function() clientFactory;

  const SharedPrinterDriver(this.printer, {this.clientFactory = IppClient.new});

  /// Envía los bytes a la cola. Antes comprueba que no esté parada: aceptaría
  /// el trabajo sin imprimirlo y los reintentos la llenarían de copias.
  @override
  Future<void> sendRaw(Uint8List bytes) async {
    final client = clientFactory();
    try {
      final uri = Uri.parse(printer.address);
      if (!_isReady(await client.getState(uri))) {
        throw PrinterException(
            'La cola de "$printer" está parada en el ordenador que la comparte');
      }
      await client.printRaw(uri, bytes);
    } finally {
      client.close();
    }
  }

  @override
  Future<bool> isAvailable() async {
    final client = clientFactory();
    try {
      return _isReady(await client.getState(Uri.parse(printer.address)));
    } on PrinterException {
      return false;
    } finally {
      client.close();
    }
  }

  static bool _isReady(IppAttributes state) {
    final value = state['printer-state']?.first;
    final accepting = state['printer-is-accepting-jobs']?.first;
    final isStopped = value != null &&
        value.length == 4 &&
        ByteData.sublistView(value).getInt32(0) == _stopped;
    return !isStopped && (accepting == null || accepting.first == 1);
  }
}

/// Busca en la red local impresoras compartidas por ordenadores con CUPS.
class SharedPrinterDiscovery implements PrinterDiscovery {
  static const _port = 631;

  /// Buscador de equipos en la red.
  final LocalNetworkScanner scanner;

  /// Crea el cliente IPP; los tests lo sustituyen.
  final IppClient Function() clientFactory;

  const SharedPrinterDiscovery({
    this.scanner = const LocalNetworkScanner(),
    this.clientFactory = IppClient.new,
  });

  @override
  Future<List<PrinterRef>> discover() async {
    final client = clientFactory();
    try {
      final hosts = await scanner.hostsWithPort(_port);
      final printers =
          await Future.wait(hosts.map((host) => _sharedBy(client, host)));
      return printers.expand((list) => list).toList();
    } finally {
      client.close();
    }
  }

  Future<List<PrinterRef>> _sharedBy(IppClient client, String host) async {
    final List<IppAttributes> queues;
    try {
      queues = await client.getPrinters(host, _port);
    } on PrinterException {
      // Impresoras de oficina con IPP propio: no aceptan comandos de tickets.
      return const [];
    }

    return [
      for (final queue in queues)
        if (queue['printer-is-shared']?.first.first == 1)
          if (_text(queue['printer-name']) case final name?)
            PrinterRef(
              type: PrinterType.shared,
              address: '${Uri(
                scheme: 'ipp',
                host: host,
                port: _port,
                pathSegments: ['printers', name],
              )}',
              port: _port,
              label: '${_text(queue['printer-info']) ?? name} ($host)',
            ),
    ];
  }

  static String? _text(List<Uint8List>? values) {
    if (values == null || values.isEmpty || values.first.isEmpty) {
      return null;
    }
    return utf8.decode(values.first, allowMalformed: true);
  }
}
