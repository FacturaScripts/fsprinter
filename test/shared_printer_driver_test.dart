import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/models/printer_ref.dart';
import 'package:fsprinter/printing/ipp_client.dart';
import 'package:fsprinter/printing/local_network_scanner.dart';
import 'package:fsprinter/printing/printer_driver.dart';
import 'package:fsprinter/printing/shared_printer_driver.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _printer = PrinterRef(
  type: PrinterType.shared,
  address: 'ipp://192.168.1.10:631/printers/Tickets%201',
  label: 'Tickets',
);

/// Atributo IPP con su etiqueta de tipo.
List<int> _attribute(int tag, String name, List<int> value) => [
      tag,
      0, name.length, ...utf8.encode(name),
      0, value.length, ...value,
    ];

/// Respuesta IPP con un grupo por impresora.
http.Response _ipp(List<List<int>> printers, {int status = 0}) =>
    http.Response.bytes([
      1, 1, status >> 8, status & 0xFF, 0, 0, 0, 1, //
      0x01, ..._attribute(0x47, 'attributes-charset', utf8.encode('utf-8')),
      for (final printer in printers) ...[0x04, ...printer],
      0x03,
    ], 200);

List<int> _queue(String name, String info, {required bool shared}) => [
      ..._attribute(0x42, 'printer-name', utf8.encode(name)),
      ..._attribute(0x41, 'printer-info', utf8.encode(info)),
      ..._attribute(0x22, 'printer-is-shared', [shared ? 1 : 0]),
    ];

/// Estado de una cola: 3 libre, 4 imprimiendo, 5 parada.
List<int> _state(int value) => [
      ..._attribute(0x23, 'printer-state', [0, 0, 0, value]),
      ..._attribute(0x22, 'printer-is-accepting-jobs', [1]),
    ];

int _operation(http.Request request) =>
    ByteData.sublistView(request.bodyBytes).getUint16(2);

SharedPrinterDriver _driver(MockClientHandler handler) => SharedPrinterDriver(
    _printer,
    clientFactory: () => IppClient(client: MockClient(handler)));

void main() {
  test('sendRaw envía los bytes tal cual como cups-raw', () async {
    final requests = <http.Request>[];
    final payload = Uint8List.fromList([0x1B, 0x40, 0x80, 0xFF, 0x03, 0x0A]);

    await _driver((request) async {
      requests.add(request);
      return _operation(request) == 0x000B ? _ipp([_state(3)]) : _ipp([]);
    }).sendRaw(payload);

    expect(requests.map(_operation), [0x000B, 0x0002]);
    final job = requests.last;
    expect('${job.url}', 'http://192.168.1.10:631/printers/Tickets%201');
    expect(job.headers['Content-Type'], 'application/ipp');
    expect(latin1.decode(job.bodyBytes), contains('application/vnd.cups-raw'));
    expect(job.bodyBytes.sublist(job.bodyBytes.length - payload.length),
        payload);
  });

  test('el usuario de la dirección firma el trabajo y no va en la URI',
      () async {
    late http.Request job;
    await SharedPrinterDriver(
      const PrinterRef(
          type: PrinterType.shared,
          address: 'ipp://ana%20m@192.168.1.10:631/printers/Tickets'),
      clientFactory: () => IppClient(client: MockClient((request) async {
        job = request;
        return _operation(request) == 0x000B ? _ipp([_state(3)]) : _ipp([]);
      })),
    ).sendRaw(Uint8List.fromList([1]));

    expect('${job.url}', 'http://192.168.1.10:631/printers/Tickets');
    final body = latin1.decode(job.bodyBytes);
    expect(body, contains('ipp://192.168.1.10:631/printers/Tickets'));
    expect(body, contains('requesting-user-name\x00\x05ana m'));
  });

  test('con la cola parada falla sin enviar el trabajo', () async {
    final driver = _driver((request) async {
      expect(_operation(request), 0x000B);
      return _ipp([_state(5)]);
    });
    await expectLater(driver.sendRaw(Uint8List.fromList([1])),
        throwsA(isA<PrinterException>()));
    expect(await driver.isAvailable(), isFalse);
  });

  test('un rechazo del ordenador es un error de impresión', () async {
    for (final response in [
      _ipp([], status: 0x0403),
      http.Response('Forbidden', 403),
      http.Response.bytes([1, 1, 0], 200),
    ]) {
      expect(_driver((_) async => response).sendRaw(Uint8List.fromList([1])),
          throwsA(isA<PrinterException>()));
    }
  });

  test('explica qué hacer si el ordenador no deja imprimir', () {
    expect(
        _driver((request) async => _operation(request) == 0x000B
            ? _ipp([_state(3)])
            : _ipp([], status: 0x0403)).sendRaw(Uint8List.fromList([1])),
        throwsA(isA<PrinterException>().having(
            (e) => e.message, 'message', contains('usuario de ese Mac'))));
  });

  test('la búsqueda solo devuelve las colas compartidas', () async {
    final printers = await SharedPrinterDiscovery(
      scanner: LocalNetworkScanner(
        localAddresses: () async => ['192.168.1.5'],
        probe: (host, port) async =>
            port == 631 && (host.endsWith('.10') || host.endsWith('.20')),
      ),
      clientFactory: () => IppClient(client: MockClient((request) async {
        // La .20 es una impresora de oficina que no entiende la consulta.
        return request.url.host == '192.168.1.20'
            ? _ipp([], status: 0x0501)
            : _ipp([
                _queue('Tickets 1', 'Impresora de caja', shared: true),
                _queue('Laser', 'Oficina', shared: false),
              ]);
      })),
    ).discover();

    expect(printers.single.type, PrinterType.shared);
    expect(printers.single.address, _printer.address);
    expect(printers.single.label, 'Impresora de caja (192.168.1.10)');
  });

  test('un equipo con respuestas malformadas no estropea la búsqueda',
      () async {
    final printers = await SharedPrinterDiscovery(
      scanner: LocalNetworkScanner(
        localAddresses: () async => ['192.168.1.5'],
        probe: (host, _) async =>
            const ['.10', '.21', '.22', '.23'].any(host.endsWith),
      ),
      clientFactory: () => IppClient(client: MockClient((request) async {
        return switch (request.url.host) {
          '192.168.1.10' => _ipp([_queue('Tickets', 'Caja', shared: true)]),
          // Booleano vacío.
          '192.168.1.21' =>
            _ipp([_attribute(0x22, 'printer-is-shared', const [])]),
          // Nombre de atributo que no es UTF-8.
          '192.168.1.22' => http.Response.bytes(
              [1, 1, 0, 0, 0, 0, 0, 1, 4, 0x22, 0, 1, 0xFF, 0, 1, 1, 3], 200),
          // Más de lo que cabe en una respuesta razonable.
          _ => http.Response.bytes(Uint8List(2 * 1024 * 1024), 200),
        };
      })),
    ).discover();

    expect(printers.single.label, 'Caja (192.168.1.10)');
  });
}
