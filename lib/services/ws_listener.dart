import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/link_status.dart';

/// Escucha el canal WebSocket del relay de impresión.
///
/// Cualquier mensaje recibido significa "hay trabajos nuevos, ve a buscarlos"
/// y dispara [onNudge], salvo el `{"action":"pong"}` con el que el relay
/// responde al heartbeat. Si la conexión se cae se reintenta tras
/// [reconnectDelay].
///
/// Una conexión puede morir en silencio (cambio de red, router, suspensión del
/// equipo) sin que el socket lo note. Para detectarlo se envía
/// `{"action":"ping"}` cada [pingInterval] y, si el pong no llega en
/// [pongTimeout], se abre una conexión nueva.
class WsListener {
  /// URL completa del canal en el relay.
  final String url;

  /// Se llama con cada aviso de impresión recibido.
  final void Function() onNudge;

  /// Espera antes de reintentar una conexión caída.
  final Duration reconnectDelay;

  /// Cada cuánto se envía un ping al relay.
  final Duration pingInterval;

  /// Cuánto se espera el pong antes de dar la conexión por muerta.
  final Duration pongTimeout;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  Timer? _pongTimer;
  bool _disposed = false;
  int _attempt = 0;

  /// El relay ha respondido alguna vez a un ping. Mientras sea false no se
  /// vigila el pong, para no reconectar en bucle contra un relay antiguo que
  /// no lo envía.
  bool _serverSendsPong = false;

  final _stateController = StreamController<WsState>.broadcast();
  WsState _state = WsState.disconnected;

  WsListener({
    required this.url,
    required this.onNudge,
    this.reconnectDelay = const Duration(seconds: 5),
    this.pingInterval = const Duration(seconds: 30),
    this.pongTimeout = const Duration(seconds: 10),
  });

  /// Último estado conocido de la conexión.
  WsState get state => _state;

  /// Cambios de estado de la conexión.
  Stream<WsState> get stateStream => _stateController.stream;

  /// Abre la conexión, cerrando antes la que hubiera. También sirve para
  /// forzar una conexión nueva al volver de la suspensión o cambiar de red.
  void connect() {
    if (_disposed) {
      return;
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    final attempt = ++_attempt;
    _teardownChannel();
    _setState(WsState.connecting);

    try {
      final channel = WebSocketChannel.connect(Uri.parse(url));
      _channel = channel;

      // ready completa cuando el servidor acepta el socket.
      channel.ready.then((_) {
        if (attempt == _attempt && !_disposed) {
          _setState(WsState.connected);
          _startHeartbeat(channel);
        }
      }).catchError((_) {
        // El error se gestiona en onError/onDone del stream.
      });

      _subscription = channel.stream.listen(
        (message) {
          if (attempt != _attempt || _disposed) {
            return;
          }
          if (_isPong(message)) {
            // Solo confirma que la conexión sigue viva: no hay que imprimir.
            _serverSendsPong = true;
            _pongTimer?.cancel();
            _pongTimer = null;
            return;
          }
          onNudge();
        },
        onError: (_) {
          if (attempt != _attempt || _disposed) {
            return;
          }
          _stopHeartbeat();
          _setState(WsState.error);
          _scheduleReconnect();
        },
        onDone: () {
          if (attempt != _attempt || _disposed) {
            return;
          }
          _stopHeartbeat();
          _setState(WsState.disconnected);
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
    } catch (_) {
      _setState(WsState.error);
      _scheduleReconnect();
    }
  }

  /// Indica si el mensaje es la respuesta del relay al heartbeat.
  static bool _isPong(dynamic message) {
    if (message is! String) {
      return false;
    }
    try {
      final data = jsonDecode(message);
      return data is Map && data['action'] == 'pong';
    } on FormatException {
      // Mensaje no JSON: se trata como un aviso de impresión.
      return false;
    }
  }

  /// Envía pings periódicos por [channel] y vigila el pong si el relay ya ha
  /// demostrado que lo envía.
  void _startHeartbeat(WebSocketChannel channel) {
    _stopHeartbeat();
    _pingTimer = Timer.periodic(pingInterval, (_) {
      channel.sink.add(jsonEncode({'action': 'ping'}));
      if (_serverSendsPong) {
        _pongTimer ??= Timer(pongTimeout, () {
          _pongTimer = null;
          connect();
        });
      }
    });
  }

  /// Detiene los pings y la espera del pong pendiente, si la hay.
  void _stopHeartbeat() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _pongTimer?.cancel();
    _pongTimer = null;
  }

  void _scheduleReconnect() {
    if (_disposed || _reconnectTimer != null) {
      return;
    }
    _reconnectTimer = Timer(reconnectDelay, () {
      _reconnectTimer = null;
      connect();
    });
  }

  void _setState(WsState state) {
    _state = state;
    if (!_stateController.isClosed) {
      _stateController.add(state);
    }
  }

  void _teardownChannel() {
    _stopHeartbeat();
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
  }

  /// Cierre intencional: no se reintenta la conexión.
  Future<void> dispose() async {
    _disposed = true;
    _attempt++;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _teardownChannel();
    _setState(WsState.disconnected);
    await _stateController.close();
  }
}
