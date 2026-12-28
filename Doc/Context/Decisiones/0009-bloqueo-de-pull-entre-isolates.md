# 0009. Un solo pull por vínculo a la vez, también entre isolates

- **Estado:** vigente (28 de diciembre de 2026).
- **Contexto:** la app abierta, el servicio de Android y el aviso push consultan los tickets desde isolates distintos,
  sin memoria compartida. Al editar un vínculo también conviven un momento el manager antiguo y el nuevo. Si dos
  tenían el mismo ticket en su lista, se imprimía dos veces.
- **Decisión:** `lib/services/isolate_lock.dart`, un bloqueo con nombre por vínculo basado en `IsolateNameServer`.
- **Por qué así:**
  - Cubre desde pedir los tickets hasta confirmarlos. Bloquear solo la impresión no basta: el segundo seguiría con una
    lista antigua.
  - Un mutex en memoria no se ve desde otro isolate. Los bloqueos de archivo de Linux y macOS son por proceso, y todos
    los isolates comparten proceso.
  - Si un isolate muere con el bloqueo cogido, su puerto deja de responder y el siguiente lo recupera en unos 2 s.
- **Consecuencias:**
  - El pull en segundo plano espera como mucho 15 s y, si no lo consigue, lo deja para el siguiente.
  - Un isolate que se quede sin responder más de 2 s perdería el bloqueo a mitad de un ticket.
  - Dos dispositivos con la misma API key siguen imprimiendo cada uno: el bloqueo es de la app, no del servidor.
