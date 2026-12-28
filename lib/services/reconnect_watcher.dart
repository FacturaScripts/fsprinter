import 'dart:async';
import 'dart:io';

/// Devuelve las direcciones de red actuales del dispositivo.
typedef AddressLister = Future<Set<String>> Function();

/// Detecta cuándo conviene rehacer las conexiones con el relay: al volver de
/// la suspensión del sistema y al recuperar la red o cambiar a otra. En esos
/// casos el WebSocket suele estar muerto sin que el socket lo sepa.
///
/// No usa código nativo, así que se comporta igual en todas las plataformas:
/// - Suspensión: los timers no corren con el equipo dormido, de modo que un
///   salto del reloj mayor que [suspendThreshold] entre dos comprobaciones
///   indica que ha estado suspendido (o la app, congelada en móvil).
/// - Red: compara las direcciones IPv4 de los interfaces. Las IPv6 se ignoran
///   porque las temporales rotan solas sin que cambie la red.
class ReconnectWatcher {
  /// Se llama cuando hay que rehacer las conexiones.
  final void Function() onReconnect;

  /// Cada cuánto se comprueban el reloj y la red.
  final Duration interval;

  /// Retraso de la comprobación a partir del cual se considera suspensión.
  final Duration suspendThreshold;

  final AddressLister _addresses;
  final DateTime Function() _now;

  Timer? _timer;
  DateTime? _lastTick;
  Set<String>? _lastAddresses;
  bool _checking = false;

  ReconnectWatcher({
    required this.onReconnect,
    this.interval = const Duration(seconds: 10),
    this.suspendThreshold = const Duration(seconds: 30),
    AddressLister? addresses,
    DateTime Function()? now,
  })  : _addresses = addresses ?? _ipv4Addresses,
        _now = now ?? DateTime.now;

  /// Empieza a vigilar. La primera comprobación solo toma la referencia.
  void start() {
    if (_timer != null) {
      return;
    }
    _timer = Timer.periodic(interval, (_) => unawaited(check()));
    unawaited(check());
  }

  /// Hace una comprobación y llama a [onReconnect] como máximo una vez.
  Future<void> check() async {
    if (_checking) {
      return;
    }
    _checking = true;
    try {
      final now = _now();
      final last = _lastTick;
      _lastTick = now;
      final resumed =
          last != null && now.difference(last) > interval + suspendThreshold;

      final networkChanged = await _networkChanged();
      if (_timer != null && (resumed || networkChanged)) {
        onReconnect();
      }
    } finally {
      _checking = false;
    }
  }

  /// Indica si hay red y sus direcciones no son las de la última vez.
  Future<bool> _networkChanged() async {
    final Set<String> current;
    try {
      current = await _addresses();
    } catch (_) {
      // Sin acceso a los interfaces: queda el heartbeat del WebSocket.
      return false;
    }

    final previous = _lastAddresses;
    _lastAddresses = current;
    if (previous == null || current.isEmpty) {
      return false;
    }
    return previous.length != current.length || !previous.containsAll(current);
  }

  static Future<Set<String>> _ipv4Addresses() async {
    final interfaces =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    return {
      for (final interface in interfaces)
        for (final address in interface.addresses) address.address,
    };
  }

  /// Deja de vigilar.
  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
