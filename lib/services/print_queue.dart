import 'dart:async';
import 'dart:typed_data';

import '../models/link_status.dart';
import '../models/ticket_job.dart';
import '../printing/printer_driver.dart';
import 'fs_api_client.dart';
import 'unconfirmed_store.dart';

/// Cola de impresión de un vínculo.
///
/// Garantías:
/// - Un ticket no se procesa dos veces a la vez (set de ids en vuelo).
/// - Los trabajos hacia una misma impresora física se serializan aunque
///   vengan de vínculos distintos (mutex global por [PrinterRef.key]).
/// - Si la impresora falla se reintenta con backoff y NO se marca como
///   impreso: quedará pendiente para el siguiente aviso o polling.
/// - Si se imprime pero falla la confirmación (`printed=1`), el id queda
///   apuntado como no-confirmado para no reimprimirlo después.
class PrintQueue {
  /// Mutex global por impresora física, compartido entre vínculos.
  static final Map<String, Future<void>> _printerLocks = {};

  static const _escInit = [0x1B, 0x40]; // ESC @

  /// Impresora de destino.
  final PrinterDriver driver;
  /// API con la que se confirman los tickets.
  final FsApiClient api;
  /// Tickets impresos pendientes de confirmar.
  final UnconfirmedStore unconfirmed;
  /// Anteponer `ESC @` a cada trabajo.
  final bool sendInit;
  /// Esperas entre reintentos; hay un intento más que esperas.
  final List<Duration> retryDelays;
  /// Se llama con el resultado de cada trabajo.
  final void Function(JobLogEntry entry)? onJob;

  final Set<int> _inFlight = {};

  /// Tickets con un contenido que no se puede decodificar, para apuntarlos una
  /// sola vez en el historial aunque sigan pendientes.
  final Set<int> _corrupt = {};

  bool _cancelled = false;

  /// Hay algún ticket imprimiéndose o confirmándose.
  bool get isBusy => _inFlight.isNotEmpty;

  /// Deja de aceptar tickets y de reintentar. El envío en curso termina y se
  /// confirma, para que nadie vuelva a imprimirlo.
  void cancel() => _cancelled = true;

  PrintQueue({
    required this.driver,
    required this.api,
    required this.unconfirmed,
    this.sendInit = true,
    this.retryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
    ],
    this.onJob,
  });

  /// Procesa un ticket. Devuelve true si quedó impreso (aunque la
  /// confirmación haya fallado).
  Future<bool> process(TicketJob job) async {
    if (_cancelled || _inFlight.contains(job.id)) {
      return false;
    }
    _inFlight.add(job.id);

    try {
      // Ya impreso en una ejecución anterior: solo falta confirmarlo.
      if (await unconfirmed.contains(job.id)) {
        await _confirm(job);
        return true;
      }

      final attempts = await _withPrinterLock(() => _print(job));
      if (attempts == 0) {
        return false;
      }

      await _confirm(job, attempts: attempts);
      return true;
    } finally {
      _inFlight.remove(job.id);
    }
  }

  /// Imprime con reintentos. Devuelve el número de intento que tuvo éxito,
  /// o 0 si se agotaron todos.
  Future<int> _print(TicketJob job) async {
    final Uint8List body;
    try {
      body = job.bodyBytes;
    } on FormatException catch (e) {
      // No se marca como impreso, pero tampoco impide imprimir los siguientes.
      if (_corrupt.add(job.id)) {
        _log(job,
            success: false, message: 'Contenido no válido: ${e.message}');
      }
      return 0;
    }
    final bytes = sendInit
        ? Uint8List.fromList([..._escInit, ...body])
        : body;

    Object? lastError;
    final maxAttempts = retryDelays.length + 1;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        await driver.sendRaw(bytes);
        return attempt;
      } catch (e) {
        lastError = e;
        if (attempt < maxAttempts) {
          await Future<void>.delayed(retryDelays[attempt - 1]);
          if (_cancelled) {
            return 0;
          }
        }
      }
    }

    _log(job, success: false, attempts: maxAttempts, message: '$lastError');
    return 0;
  }

  Future<void> _confirm(TicketJob job, {int attempts = 1}) async {
    try {
      await api.markPrinted(job.id);
      await unconfirmed.remove(job.id);
      _log(job, success: true, attempts: attempts);
    } catch (e) {
      // Impreso pero sin confirmar: apuntarlo para no reimprimir.
      await unconfirmed.add(job.id);
      _log(job,
          success: true,
          attempts: attempts,
          message: 'impreso, pendiente de confirmar: $e');
    }
  }

  Future<T> _withPrinterLock<T>(Future<T> Function() action) async {
    final key = driver.printer.key;
    final previous = _printerLocks[key] ?? Future<void>.value();
    final completer = Completer<void>();
    _printerLocks[key] = completer.future;

    await previous;
    try {
      return await action();
    } finally {
      completer.complete();
      if (identical(_printerLocks[key], completer.future)) {
        _printerLocks.remove(key);
      }
    }
  }

  void _log(TicketJob job,
      {required bool success, int attempts = 1, String message = ''}) {
    onJob?.call(JobLogEntry(
      ticketId: job.id,
      time: DateTime.now(),
      success: success,
      attempts: attempts,
      message: message,
    ));
  }
}
