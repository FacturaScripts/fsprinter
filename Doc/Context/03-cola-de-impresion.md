# Cola de impresión y garantías

`lib/services/print_queue.dart` busca no imprimir dos veces y no perder tickets.

## Cómo es hoy

0. Un bloqueo por vínculo, común a todos los isolates, impide dos pulls a la vez
   ([0009](Decisiones/0009-bloqueo-de-pull-entre-isolates.md)).
1. Si el id ya está en vuelo en esa cola, se ignora.
2. Si figura como impreso sin confirmar (`unconfirmed_store.dart`), solo se reintenta el `printed=1`.
3. Se imprime bajo un bloqueo global por impresora física (`PrinterRef.key`), común a todos los vínculos.
4. Reintentos tras 2, 5 y 10 s (en segundo plano, uno tras 2 s). Si se agotan, **no** se marca: queda pendiente para
   el siguiente aviso o sondeo.
5. Se confirma. Si el `PUT` falla, se apunta como no confirmado.

Un ticket con un `base64` inválido no se marca, se apunta una sola vez en el historial y no impide imprimir los
siguientes.

Al cerrar un manager (`dispose`) el ticket en curso termina y se confirma, pero no se empieza ni se reintenta otro.

Los tickets que piden una app más nueva no se marcan y se apuntan una sola vez en el historial
(`connection_manager.dart`, equivale a `903f04f`). La interfaz avisa de que hay que actualizar.

## Por qué

- Una confirmación perdida reimprimiría el ticket; de ahí el registro de no confirmados.
- Como la cola reintenta, un error detectado **después** de entregar el trabajo generaría copias. Por eso la cola
  CUPS desactivada se comprueba antes de `lp` ([0005](Decisiones/0005-comprobar-la-cola-antes-de-imprimir.md)) y no
  se trata cualquier salida por `stderr` de `lp` como error.

## Límites

No es una garantía absoluta:

- Si la app se cierra entre imprimir y apuntar o confirmar, el ticket se reimprime.
- Dos dispositivos con la misma API key imprimen cada uno su copia: el bloqueo no sale de la app.

## Al cambiarlo

Probar con `test/print_queue_test.dart`, `test/isolate_lock_test.dart` y `test/connection_manager_test.dart`.
