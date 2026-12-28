import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'printer_driver.dart';

/// Atributos de una impresora en una respuesta IPP: nombre y valores en bruto.
typedef IppAttributes = Map<String, List<Uint8List>>;

/// Cliente IPP (RFC 8010 y 8011) con las operaciones que hacen falta para
/// imprimir en una cola de CUPS compartida por un Mac o un Linux.
class IppClient {
  static const _printJob = 0x0002;
  static const _getPrinterAttributes = 0x000B;
  static const _cupsGetPrinters = 0x4002;

  // Prohibido, no autenticado y no autorizado.
  static const _forbidden = {0x0401, 0x0402, 0x0403};

  // Etiquetas de grupo y de tipo de valor.
  static const _operationGroup = 0x01;
  static const _endOfAttributes = 0x03;
  static const _printerGroup = 0x04;
  static const _firstValueTag = 0x10;
  static const _keyword = 0x44;
  static const _uri = 0x45;
  static const _charset = 0x47;
  static const _naturalLanguage = 0x48;
  static const _mimeMediaType = 0x49;
  static const _name = 0x42;

  /// Tamaño máximo de una respuesta. Al buscar se pregunta a cualquier equipo
  /// de la red, y uno que no pare de enviar agotaría la memoria.
  static const _maxResponseBytes = 1024 * 1024;

  final http.Client _client;

  /// Tiempo máximo de cada petición.
  final Duration timeout;

  IppClient({http.Client? client, this.timeout = const Duration(seconds: 10)})
      : _client = client ?? http.Client();

  /// Colas de un servidor CUPS. Lanza [PrinterException] si no lo es.
  Future<List<IppAttributes>> getPrinters(String host, int port) {
    return _send(
      Uri(scheme: 'http', host: host, port: port, path: '/'),
      _cupsGetPrinters,
      [
        (
          _keyword,
          'requested-attributes',
          ['printer-name', 'printer-info', 'printer-is-shared']
        ),
      ],
    );
  }

  /// Estado de la cola [printer] (`ipp://host:puerto/printers/nombre`).
  Future<IppAttributes> getState(Uri printer) async {
    final printers = await _send(_httpUri(printer), _getPrinterAttributes, [
      (_uri, 'printer-uri', ['${printer.replace(userInfo: '')}']),
      (
        _keyword,
        'requested-attributes',
        ['printer-state', 'printer-is-accepting-jobs']
      ),
    ]);
    return printers.isEmpty ? const {} : printers.first;
  }

  /// Envía [data] a la cola sin que CUPS lo interprete.
  ///
  /// Si la URI lleva usuario (`ipp://ana@host/...`) el trabajo va a su nombre:
  /// macOS solo acepta los de usuarios que existan en ese Mac.
  Future<void> printRaw(Uri printer, Uint8List data) async {
    await _send(
      _httpUri(printer),
      _printJob,
      [
        (_uri, 'printer-uri', ['${printer.replace(userInfo: '')}']),
        (
          _name,
          'requesting-user-name',
          [
            printer.userInfo.isEmpty
                ? 'fsprinter'
                : Uri.decodeComponent(printer.userInfo)
          ]
        ),
        (_name, 'job-name', ['fsprinter']),
        (_mimeMediaType, 'document-format', ['application/vnd.cups-raw']),
      ],
      data: data,
    );
  }

  static Uri _httpUri(Uri printer) =>
      printer.replace(scheme: 'http', userInfo: '');

  Future<List<IppAttributes>> _send(
    Uri url,
    int operation,
    List<(int, String, List<String>)> attributes, {
    Uint8List? data,
  }) async {
    final body = BytesBuilder()
      ..add([1, 1]) // IPP 1.1, la que entienden todos los CUPS
      ..add(_uint16(operation))
      ..add([0, 0, 0, 1]) // número de petición
      ..addByte(_operationGroup);
    for (final (tag, name, values) in [
      (_charset, 'attributes-charset', ['utf-8']),
      (_naturalLanguage, 'attributes-natural-language', ['es']),
      ...attributes,
    ]) {
      for (var i = 0; i < values.length; i++) {
        // Los valores adicionales de un atributo van sin nombre.
        final nameBytes = utf8.encode(i == 0 ? name : '');
        final value = utf8.encode(values[i]);
        body
          ..addByte(tag)
          ..add(_uint16(nameBytes.length))
          ..add(nameBytes)
          ..add(_uint16(value.length))
          ..add(value);
      }
    }
    body.addByte(_endOfAttributes);
    if (data != null) {
      body.add(data);
    }

    final int statusCode;
    final Uint8List response;
    try {
      (statusCode, response) =
          await _post(url, body.toBytes()).timeout(timeout);
    } on PrinterException {
      rethrow;
    } catch (e) {
      throw PrinterException('No se pudo conectar con ${url.host}: $e');
    }
    if (statusCode != 200) {
      throw PrinterException(
          '${url.host} ha rechazado la petición (HTTP $statusCode). '
          'Comprueba que la impresora está compartida.');
    }
    return _parse(response, url.host);
  }

  /// Envía la petición y lee la respuesta sin pasar de [_maxResponseBytes].
  Future<(int, Uint8List)> _post(Uri url, Uint8List body) async {
    final request = http.Request('POST', url)
      ..headers['Content-Type'] = 'application/ipp'
      ..bodyBytes = body;
    final response = await _client.send(request);
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      bytes.add(chunk);
      if (bytes.length > _maxResponseBytes) {
        throw PrinterException('Respuesta demasiado grande de ${url.host}');
      }
    }
    return (response.statusCode, bytes.takeBytes());
  }

  /// Valor de un atributo booleano, o null si falta o está mal formado.
  static bool? readBool(IppAttributes attributes, String name) {
    final values = attributes[name];
    return values != null && values.isNotEmpty && values.first.length == 1
        ? values.first[0] == 1
        : null;
  }

  /// Valor de un atributo entero, o null si falta o está mal formado.
  static int? readInt(IppAttributes attributes, String name) {
    final values = attributes[name];
    return values != null && values.isNotEmpty && values.first.length == 4
        ? ByteData.sublistView(values.first).getInt32(0)
        : null;
  }

  static List<int> _uint16(int value) => [value >> 8, value & 0xFF];

  /// Lee la respuesta y devuelve un mapa por cada grupo de impresora.
  static List<IppAttributes> _parse(Uint8List bytes, String host) {
    final view = ByteData.sublistView(bytes);
    try {
      final status = view.getUint16(2);
      // De 0x0000 a 0x00FF son los códigos de éxito.
      if (status > 0xFF) {
        throw PrinterException(_forbidden.contains(status)
            ? '$host no permite imprimir. Si es un Mac, indica en la impresora '
                'el nombre de un usuario de ese Mac.'
            : '$host ha rechazado el trabajo '
                '(IPP 0x${status.toRadixString(16).padLeft(4, '0')})');
      }

      final printers = <IppAttributes>[];
      IppAttributes? current;
      List<Uint8List>? values;
      var offset = 8;
      while (offset < bytes.length) {
        final tag = bytes[offset++];
        if (tag == _endOfAttributes) {
          break;
        }
        if (tag < _firstValueTag) {
          current = tag == _printerGroup ? {} : null;
          if (current != null) {
            printers.add(current);
          }
          continue;
        }

        final nameLength = view.getUint16(offset);
        final name =
            utf8.decode(bytes.sublist(offset + 2, offset + 2 + nameLength),
                allowMalformed: true);
        offset += 2 + nameLength;
        final valueLength = view.getUint16(offset);
        final value = bytes.sublist(offset + 2, offset + 2 + valueLength);
        offset += 2 + valueLength;

        if (nameLength > 0) {
          values = [];
          current?[name] = values;
        }
        values?.add(value);
      }
      return printers;
    } on RangeError {
      throw PrinterException('Respuesta no válida de $host');
    }
  }

  /// Libera el cliente HTTP.
  void close() => _client.close();
}
