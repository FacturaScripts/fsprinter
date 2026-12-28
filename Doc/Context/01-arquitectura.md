# Arquitectura

App Flutter que imprime los tickets y etiquetas de los plugins Tickets y Etiquetas de FacturaScripts. No tiene
versión web ni servidor propio: habla con la API REST de cada instalación y con un relay WebSocket.

## Cómo es hoy

La unidad de trabajo es el **vínculo** (`lib/models/link_config.dart`): una instalación (URL), la API key de una
impresora del plugin Tickets y una impresora física (`PrinterRef`). Puede haber varios, sin estado compartido salvo
el bloqueo por impresora física.

| Capa | Archivos | Qué hace |
|---|---|---|
| Modelos | `lib/models/` | Vínculo, impresora, ticket, estado en vivo y ajustes |
| Impresión | `lib/printing/` | Un `PrinterDriver` por transporte; `driver_factory.dart` elige según plataforma |
| Servicios | `lib/services/` | API, canal, WebSocket, cola, persistencia, push, actualizaciones |
| Plataforma | `lib/platform/` | Bandeja (escritorio) y servicio en primer plano (Android) |
| Estado | `lib/providers/` | Riverpod: enlaza servicios con la interfaz |
| Interfaz | `lib/screens/`, `lib/app.dart` | Lista de vínculos, asistente de 3 pasos, detalle y ajustes |

Recorrido de un ticket:

1. `ConnectionRegistry` mantiene un `ConnectionManager` por vínculo activo y lo reinicia si cambia su configuración.
2. El manager recibe el aviso (WebSocket, sondeo, push o botón) y hace un *pull* de los tickets pendientes. Las
   ráfagas se colapsan en como máximo una repetición.
3. `PrintQueue` imprime y confirma cada ticket (ver [03](03-cola-de-impresion.md)).
4. `LinkStatus` sube a la interfaz. El historial de trabajos (50) vive solo en memoria.

### Isolates sin interfaz

El push en segundo plano (`fsprinterBackgroundMessageHandler`) y el servicio de Android (`startForegroundCallback`)
corren en isolates propios. Usan `runHeadlessPull` (`lib/services/headless_pull.dart`): una sola pasada, sin
managers, con un único reintento. Por eso `appVersion` es una constante (`lib/app_version.dart`) y no una consulta a
`package_info`. Los isolates no comparten memoria: ni los bloqueos ni los ids en vuelo.

### Persistencia

| Dato | Dónde |
|---|---|
| Vínculos (sin API key) | `shared_preferences`, clave `links` |
| API keys | `apikey_<id>`: llavero en móvil, `shared_preferences` en escritorio ([0003](Decisiones/0003-api-keys-en-escritorio.md)) |
| Ajustes globales | clave `app_settings` |
| Impresos sin confirmar | clave `unconfirmed_<id>` |

Los vínculos se pueden exportar e importar como JSON, **con las API keys**, para pasar de equipo.

## Al cambiarlo

Los servicios admiten inyección (cliente HTTP, driver, almacén, reloj, comandos) y los tests se apoyan en ello. Un
cambio en el recorrido del ticket hay que hacerlo también en `headless_pull.dart`, que lo repite aparte.
