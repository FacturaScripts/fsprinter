import '../models/printer_ref.dart';
import 'local_network_scanner.dart';
import 'printer_driver.dart';

/// Busca impresoras con red propia probando el puerto RAW en la red local.
///
/// Se prueba el puerto, y no Bonjour, porque muchas impresoras térmicas no se
/// anuncian en la red. Tampoco se les pregunta el modelo: las que no hablan
/// ESC/POS imprimirían la consulta.
class NetworkPrinterDiscovery implements PrinterDiscovery {
  static const _port = 9100;

  /// Buscador de equipos en la red.
  final LocalNetworkScanner scanner;

  const NetworkPrinterDiscovery({this.scanner = const LocalNetworkScanner()});

  @override
  Future<List<PrinterRef>> discover() async {
    return [
      for (final host in await scanner.hostsWithPort(_port))
        PrinterRef(
          type: PrinterType.network,
          address: host,
          port: _port,
          label: '$host:$_port',
        ),
    ];
  }
}
