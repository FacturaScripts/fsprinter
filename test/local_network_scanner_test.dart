import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/printing/local_network_scanner.dart';

void main() {
  test('devuelve las direcciones que responden, en orden', () async {
    final probed = <String>{};
    final printers = await LocalNetworkScanner(
      localAddresses: () async => ['192.168.1.106'],
      probe: (host, port) async {
        expect(port, 9100);
        expect(probed.add(host), isTrue, reason: '$host se prueba una vez');
        return host == '192.168.1.200' || host == '192.168.1.9';
      },
    ).hostsWithPort(9100);

    expect(printers, ['192.168.1.9', '192.168.1.200']);
    expect(probed, hasLength(254));
  });

  test('dos direcciones en la misma subred no repiten la búsqueda', () async {
    var probes = 0;
    await LocalNetworkScanner(
      localAddresses: () async => ['10.0.0.5', '10.0.0.6'],
      probe: (_, _) async {
        probes++;
        return false;
      },
    ).hostsWithPort(9100);
    expect(probes, 254);
  });

  test('no explora redes públicas ni de operador', () async {
    final printers = await LocalNetworkScanner(
      localAddresses: () async => ['100.64.0.8', '172.32.0.1', '8.8.8.8'],
      probe: (_, _) async => fail('no debe probar ninguna dirección'),
    ).hostsWithPort(9100);
    expect(printers, isEmpty);
  });
}
