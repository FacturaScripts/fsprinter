/// Estado de la conexión WebSocket con el relay.
enum WsState { disconnected, connecting, connected, error }

/// Resultado de un trabajo procesado, para el log visible en la UI.
class JobLogEntry {
  /// Id del ticket en FacturaScripts.
  final int ticketId;
  /// Momento en que se apuntó.
  final DateTime time;
  /// True si el ticket se llegó a imprimir.
  final bool success;
  /// Intentos de impresión realizados.
  final int attempts;
  /// Error o aviso; vacío si fue todo bien.
  final String message;

  const JobLogEntry({
    required this.ticketId,
    required this.time,
    required this.success,
    this.attempts = 1,
    this.message = '',
  });
}

/// Estado en vivo de un vínculo, publicado por su ConnectionManager.
class LinkStatus {
  /// Estado del WebSocket.
  final WsState wsState;
  /// Id de la impresora en FacturaScripts, una vez localizada.
  final int? printerId;
  /// Último pull completado sin excepciones.
  final DateTime? lastActivity;
  /// Último error; vacío si el último pull fue bien.
  final String lastError;
  /// Trabajos recientes, del más nuevo al más antiguo. Solo en memoria.
  final List<JobLogEntry> recentJobs;

  /// Ha llegado un ticket que requiere una versión más reciente de la app.
  final bool updateRequired;

  const LinkStatus({
    this.wsState = WsState.disconnected,
    this.printerId,
    this.lastActivity,
    this.lastError = '',
    this.recentJobs = const [],
    this.updateRequired = false,
  });

  /// Copia del estado con los valores indicados cambiados.
  LinkStatus copyWith({
    WsState? wsState,
    int? printerId,
    DateTime? lastActivity,
    String? lastError,
    List<JobLogEntry>? recentJobs,
    bool? updateRequired,
  }) {
    return LinkStatus(
      wsState: wsState ?? this.wsState,
      printerId: printerId ?? this.printerId,
      lastActivity: lastActivity ?? this.lastActivity,
      lastError: lastError ?? this.lastError,
      recentJobs: recentJobs ?? this.recentJobs,
      updateRequired: updateRequired ?? this.updateRequired,
    );
  }
}
