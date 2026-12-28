import 'dart:convert';
import 'dart:typed_data';

/// Trabajo de impresión pendiente, tal y como lo devuelve la API del plugin
/// Tickets (`GET /api/3/ticketes`).
///
/// El cuerpo son bytes opacos (hoy ESC/POS, en el futuro ZPL): la app no
/// interpreta el contenido, solo lo envía tal cual a la impresora.
class TicketJob {
  /// Id del ticket en FacturaScripts.
  final int id;
  /// Contenido a imprimir, tal como llega de la API.
  final String body;
  /// Indica si [body] viene codificado en base64.
  final bool base64;

  /// Versión mínima de la app que sabe imprimir el ticket ("1", "1.5"...).
  final String appVersion;

  /// Ya marcado como impreso en FacturaScripts.
  final bool printed;
  /// Título del ticket.
  final String title;

  const TicketJob({
    required this.id,
    required this.body,
    this.base64 = false,
    this.appVersion = '1',
    this.printed = false,
    this.title = '',
  });

  /// Lee el ticket de la API, tolerando números y booleanos como texto.
  factory TicketJob.fromJson(Map<String, dynamic> json) {
    return TicketJob(
      id: _parseInt(json['id']),
      body: json['body'] as String? ?? '',
      base64: _parseBool(json['base64']),
      appVersion: '${json['appversion'] ?? 1}',
      printed: _parseBool(json['printed']),
      title: json['title'] as String? ?? '',
    );
  }

  /// Bytes a enviar a la impresora. Si el ticket viene en base64 se
  /// decodifica; si viene en texto plano se convierte byte a byte
  /// para preservar los comandos ESC/POS, igual que hace mc20printer con
  /// `atob()` / la cadena cruda.
  Uint8List get bodyBytes {
    if (base64) {
      // Igual que atob(): tolera saltos de línea y la falta de relleno.
      const codec = Base64Codec();
      return codec
          .decode(codec.normalize(body.replaceAll(RegExp(r'\s'), '')));
    }
    // Uint8List se queda con el byte bajo de cada carácter, así que un
    // carácter fuera de latin1 no impide imprimir el resto del ticket.
    return Uint8List.fromList(body.codeUnits);
  }

  // La API puede devolver los booleanos como bool, int o cadena '0'/'1'.
  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      return value == '1' || value.toLowerCase() == 'true';
    }
    return false;
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is num) return value.toInt();
    return 0;
  }
}
