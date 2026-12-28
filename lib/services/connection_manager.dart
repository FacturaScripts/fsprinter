import 'dart:async';

import '../app_version.dart';
import '../models/link_config.dart';
import '../models/link_status.dart';
import '../printing/printer_driver.dart';
import 'channel_calculator.dart';
import 'fs_api_client.dart';
import 'isolate_lock.dart';
import 'print_queue.dart';
import 'unconfirmed_store.dart';
import 'ws_listener.dart';

/// Crea el [WsListener] de un canal; los tests lo sustituyen.
typedef WsListenerFactory = WsListener Function(
    String url, void Function() onNudge);

/// Ciclo completo de un vínculo instalación↔impresora:
/// aviso WebSocket + polling de respaldo + pull por API + cola de
/// impresión + heartbeat de actividad. Cada vínculo tiene su propio
/// manager, sin estado compartido con los demás.
class ConnectionManager {
  static const _maxRecentJobs = 50;

  /// Vínculo que atiende.
  final LinkConfig config;
  /// Cliente de la instalación; [dispose] lo cierra.
  final FsApiClient api;
  /// Se llama con cada cambio de estado.
  final void Function(LinkStatus status) onStatus;
  /// Cada cuánto se informa de actividad a FacturaScripts.
  final Duration heartbeatInterval;

  final WsListenerFactory _wsFactory;
  PrintQueue? _queue;

  WsListener? _ws;
  StreamSubscription<WsState>? _wsSub;
  Timer? _pollTimer;
  Timer? _heartbeatTimer;

  LinkStatus _status = const LinkStatus();
  int? _printerId;

  /// Tickets omitidos por exigir una app más reciente, para apuntarlos una
  /// sola vez en el historial aunque vuelvan a aparecer en cada pull.
  final Set<int> _skippedTickets = {};

  bool _pulling = false;
  bool _pendingPull = false;
  bool _disposed = false;

  /// [dispose] se llamó con un ticket a medias: cierra el cliente el pull.
  bool _closeApiAfterPull = false;

  ConnectionManager({
    required this.config,
    required this.api,
    required this.onStatus,
    PrinterDriver? driver,
    UnconfirmedStore? unconfirmed,
    List<Duration>? retryDelays,
    WsListenerFactory? wsFactory,
    this.heartbeatInterval = const Duration(seconds: 60),
  }) : _wsFactory = wsFactory ??
            ((url, onNudge) => WsListener(url: url, onNudge: onNudge)) {
    if (driver != null && unconfirmed != null) {
      _queue = PrintQueue(
        driver: driver,
        api: api,
        unconfirmed: unconfirmed,
        sendInit: config.sendInit,
        retryDelays: retryDelays ??
            const [
              Duration(seconds: 2),
              Duration(seconds: 5),
              Duration(seconds: 10),
            ],
        onJob: _addJobLog,
      );
    }
  }

  /// Estado actual del vínculo.
  LinkStatus get status => _status;

  /// Conecta con el relay, hace el primer pull y arranca el sondeo y el
  /// heartbeat.
  void start() {
    if (_disposed) {
      return;
    }

    final ws = _wsFactory(
      ChannelCalculator.wsUrl(config.apiUrl, config.apiKey),
      pullNow,
    );
    _ws = ws;
    _wsSub = ws.stateStream.listen((state) {
      _update(_status.copyWith(wsState: state));
      if (state == WsState.connected) {
        // Los avisos enviados con el socket caído se han perdido.
        pullNow();
      }
    });
    ws.connect();

    pullNow();

    if (config.pollingSeconds > 0) {
      _pollTimer = Timer.periodic(
        Duration(seconds: config.pollingSeconds),
        (_) => pullNow(),
      );
    }

    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) {
      unawaited(_heartbeat());
    });
  }

  /// Rehace la conexión con el relay, por si ha muerto en silencio (vuelta de
  /// la suspensión, cambio de red). Al conectar se buscan los pendientes.
  void reconnect() => _ws?.connect();

  /// Dispara un pull inmediato. Si ya hay uno en marcha se encola como
  /// máximo una repetición (colapsa ráfagas de avisos, como mc20printer).
  void pullNow() {
    unawaited(_pull());
  }

  Future<void> _pull() async {
    if (_disposed) {
      return;
    }
    if (_pulling) {
      _pendingPull = true;
      return;
    }
    _pulling = true;

    try {
      do {
        _pendingPull = false;
        await lockFor(config.id).run(_pullOnce);
      } while (_pendingPull && !_disposed);
    } finally {
      _pulling = false;
      if (_closeApiAfterPull) {
        api.close();
      }
    }
  }

  /// Bloqueo de los pulls de un vínculo. Cubre desde pedir los tickets hasta
  /// confirmarlos: si no, otro isolate, o el manager que sustituye a este al
  /// editar el vínculo, imprimiría los que ya tuviera en su lista.
  static IsolateLock lockFor(String linkId) =>
      IsolateLock('fsprinter_pull_$linkId');

  Future<void> _pullOnce() async {
    if (_disposed) {
      return;
    }
    try {
      _printerId ??= await api.fetchPrinterId();
      if (_printerId == null) {
        _update(_status.copyWith(
            lastError: 'Ninguna impresora de la instalación tiene esta API key'));
        return;
      }

      final jobs = await api.fetchPendingTickets(_printerId!);
      for (final job in jobs) {
        if (_disposed) {
          return;
        }

        // No se marca como impreso: se reintentará tras actualizar la app.
        if (isNewerVersion(job.appVersion, appVersion)) {
          _update(_status.copyWith(updateRequired: true));
          if (_skippedTickets.add(job.id)) {
            _addJobLog(JobLogEntry(
              ticketId: job.id,
              time: DateTime.now(),
              success: false,
              message: 'Requiere una versión más reciente de fsprinter',
            ));
          }
          continue;
        }

        final queue = _queue;
        if (queue == null) {
          _update(_status.copyWith(
              lastError: 'El vínculo no tiene impresora configurada'));
          return;
        }
        await queue.process(job);
      }

      await _heartbeat();
      _update(_status.copyWith(
        printerId: _printerId,
        lastActivity: DateTime.now(),
        lastError: '',
      ));
    } catch (e) {
      _update(_status.copyWith(lastError: '$e'));
    }
  }

  Future<void> _heartbeat() async {
    if (_printerId == null || _disposed) {
      return;
    }
    try {
      await api.heartbeat(_printerId!, config.lineLen);
    } catch (e) {
      _update(_status.copyWith(lastError: 'Heartbeat: $e'));
    }
  }

  void _addJobLog(JobLogEntry entry) {
    final jobs = [entry, ..._status.recentJobs];
    if (jobs.length > _maxRecentJobs) {
      jobs.removeRange(_maxRecentJobs, jobs.length);
    }
    _update(_status.copyWith(recentJobs: jobs));
  }

  void _update(LinkStatus status) {
    if (_disposed) {
      return;
    }
    _status = status;
    onStatus(status);
  }

  /// Detiene timers y WebSocket y cierra el cliente de la API. No espera al
  /// pull que esté en marcha.
  Future<void> dispose() async {
    _disposed = true;
    _pollTimer?.cancel();
    _heartbeatTimer?.cancel();
    await _wsSub?.cancel();
    await _ws?.dispose();

    final queue = _queue;
    queue?.cancel();
    if (queue != null && queue.isBusy) {
      // Hay un ticket imprimiéndose: el cliente sigue abierto hasta que se
      // confirme. No se espera aquí para no bloquear la interfaz.
      _closeApiAfterPull = true;
    } else {
      api.close();
    }
  }
}
