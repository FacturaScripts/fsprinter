import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Cálculo del canal del relay de impresión.
///
/// Debe producir EXACTAMENTE el mismo resultado que el plugin Tickets
/// (`Lib/FsPrinter.php`), porque el
/// canal es el punto de encuentro entre la instalación y la app:
///
///   canal = md5(url_normalizada)
///   canal = md5(url_normalizada + ':' + apikey)   si el host es local
///
/// Normalización: esquema y host en minúsculas, sin puertos por defecto
/// (80/443), se conserva el path y se elimina la barra final.
class ChannelCalculator {
  /// Servidor del relay. Para probar con otro ai-server se compila con
  /// `--dart-define=RELAY_HOST=<host>`; tiene que servir por https.
  static const relayHost =
      String.fromEnvironment('RELAY_HOST', defaultValue: 'ai.factura.city');

  /// Base HTTP del relay.
  static const relayBaseUrl = 'https://$relayHost/fsprinter/';

  /// Base WebSocket del relay.
  static const relayWsBaseUrl = 'wss://$relayHost/fsprinter/';

  static const _localHosts = ['localhost', '127.0.0.1', '[::1]', '::1'];

  /// Réplica de `FsPrinter::normalize()`. Si la URL no tiene esquema o
  /// host se devuelve tal cual (recortada), igual que el PHP.
  static String normalize(String url) {
    final trimmed = url.trim();

    final Uri uri;
    try {
      uri = Uri.parse(trimmed);
    } on FormatException {
      return trimmed;
    }
    if (uri.scheme.isEmpty || uri.host.isEmpty) {
      return trimmed;
    }

    final scheme = uri.scheme.toLowerCase();
    // Uri.host devuelve las IPv6 sin corchetes; hay que restaurarlos para
    // producir la misma cadena que JS/PHP.
    var host = uri.host.toLowerCase();
    if (host.contains(':')) {
      host = '[$host]';
    }

    var result = '$scheme://$host';

    if (uri.hasPort) {
      final isDefault = (scheme == 'http' && uri.port == 80) ||
          (scheme == 'https' && uri.port == 443);
      if (!isDefault) {
        result += ':${uri.port}';
      }
    }

    result += uri.path;

    if (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }

    return result;
  }

  /// Réplica de `FsPrinter::isLocalhost()`.
  static bool isLocalhost(String url) {
    final Uri uri;
    try {
      uri = Uri.parse(url.trim());
    } on FormatException {
      return false;
    }
    if (uri.host.isEmpty) {
      return false;
    }

    var host = uri.host.toLowerCase();
    if (host.contains(':') && !host.startsWith('[')) {
      host = '[$host]';
    }
    return _localHosts.contains(host) || _localHosts.contains(uri.host);
  }

  /// Canal md5 para una instalación. En hosts locales se añade la API key
  /// para desambiguar instalaciones que comparten hostname.
  static String channel(String apiUrl, String apiKey) {
    var input = normalize(apiUrl);
    if (isLocalhost(input) && apiKey.isNotEmpty) {
      input += ':$apiKey';
    }
    return md5.convert(utf8.encode(input)).toString();
  }

  /// Últimos 4 caracteres del canal. FacturaScripts muestra los mismos en el
  /// plugin Tickets, para comprobar a simple vista que coinciden.
  static String channelSuffix(String apiUrl, String apiKey) {
    final value = channel(apiUrl, apiKey);
    return value.substring(value.length - 4);
  }

  /// URL del WebSocket del relay para una instalación.
  static String wsUrl(String apiUrl, String apiKey) {
    return relayWsBaseUrl + channel(apiUrl, apiKey);
  }
}
