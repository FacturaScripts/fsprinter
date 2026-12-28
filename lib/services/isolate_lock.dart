import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

/// Bloqueo con nombre, común a todos los isolates de la app.
///
/// En Android e iOS pueden consultar los tickets a la vez la app abierta, el
/// servicio en primer plano y el aviso push, cada uno en su isolate y sin
/// memoria compartida. Sin este bloqueo imprimirían dos veces el mismo ticket.
///
/// Registrar un puerto en [IsolateNameServer] es atómico y falla si el nombre
/// ya está cogido, así que quien lo registra tiene el bloqueo. Si su isolate
/// muere sin soltarlo, el puerto deja de responder y el siguiente lo recupera.
class IsolateLock {
  /// Pausa entre intentos mientras el bloqueo está ocupado.
  static const _retryDelay = Duration(milliseconds: 100);

  /// Nombre del recurso protegido.
  final String name;

  /// Cuánto se espera la respuesta del dueño antes de darlo por muerto.
  final Duration aliveTimeout;

  const IsolateLock(
    this.name, {
    this.aliveTimeout = const Duration(seconds: 2),
  });

  /// Espera a tener el bloqueo, ejecuta [action] y lo suelta.
  ///
  /// Con [maxWait] deja de esperar pasado ese tiempo y devuelve false sin
  /// ejecutar la acción.
  Future<bool> run(Future<void> Function() action, {Duration? maxWait}) async {
    final port = ReceivePort();
    // Responde a quien pregunta si el dueño sigue vivo.
    port.listen((message) {
      if (message is SendPort) {
        message.send(true);
      }
    });

    try {
      if (!await _acquire(port.sendPort, maxWait)) {
        return false;
      }
      try {
        await action();
        return true;
      } finally {
        // Solo si sigue siendo nuestro: pudo recuperarlo otro isolate.
        if (IsolateNameServer.lookupPortByName(name) == port.sendPort) {
          IsolateNameServer.removePortNameMapping(name);
        }
      }
    } finally {
      port.close();
    }
  }

  Future<bool> _acquire(SendPort port, Duration? maxWait) async {
    final waited = Stopwatch()..start();
    while (!IsolateNameServer.registerPortWithName(port, name)) {
      if (maxWait != null && waited.elapsed >= maxWait) {
        return false;
      }
      final owner = IsolateNameServer.lookupPortByName(name);
      if (owner != null &&
          !await _isAlive(owner) &&
          IsolateNameServer.lookupPortByName(name) == owner) {
        IsolateNameServer.removePortNameMapping(name);
        continue;
      }
      await Future<void>.delayed(_retryDelay);
    }
    return true;
  }

  Future<bool> _isAlive(SendPort owner) async {
    final reply = ReceivePort();
    try {
      owner.send(reply.sendPort);
      return await reply.first.timeout(aliveTimeout, onTimeout: () => false)
          as bool;
    } finally {
      reply.close();
    }
  }
}
