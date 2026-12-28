# Protocolo con FacturaScripts y el relay

El relay solo avisa; los tickets se descargan y confirman por la API REST de la instalación.

## API de FacturaScripts

Cabecera `Token` con la API key de la impresora (`lib/services/fs_api_client.dart`).

| Petición | Para qué |
|---|---|
| `GET /api/3/ticketprinteres` | Localizar la impresora cuyo `apikey` coincide y obtener su id |
| `GET /api/3/ticketes?filter[printed]=0&filter[idprinter]=<id>` | Tickets pendientes |
| `PUT /api/3/ticketes/<id>` (`printed=1`) | Confirmar |
| `PUT /api/3/ticketprinteres/<id>` (`lastactivity`, `linelen`) | Actividad. El plugin da la impresora por activa si es de hace menos de 600 s |

Los listados se piden de 50 en 50 con `limit` y `offset` hasta la última página: 50 es el límite por defecto de la API y,
sin paginar, no se encontraba una impresora que estuviera más allá.

El heartbeat va cada 60 s y tras cada pull. El cuerpo del ticket son **bytes opacos** (`lib/models/ticket_job.dart`):
con `base64` se decodifica; en texto se toma el byte bajo de cada carácter (`body.codeUnits`), como `'binary'` en
Node, para no alterar los comandos ESC/POS (equivale a `51ad24a`). Solo se antepone `ESC @` si el vínculo tiene
`sendInit`; se desactiva para ZPL. Si `appversion` del ticket es mayor que la de la app, se omite sin marcarlo.

## Canal

`lib/services/channel_calculator.dart` replica `Lib/FsPrinter.php` del plugin Tickets:

- `md5(url_normalizada)`: esquema y host en minúsculas, sin puerto 80/443, sin barra final, query ni fragmento.
- En `localhost`, `127.0.0.1` o `::1`: `md5(url + ':' + apikey)`.

La tarjeta y el detalle muestran los 4 últimos caracteres, que FacturaScripts también enseña (`7b0e169`).

## Relay

Base `https://ai.factura.city/fsprinter/` (repositorio ai-server).

- La app abre `wss://.../fsprinter/<canal>`. El plugin Tickets avisa con `POST /fsprinter/<canal>/print`.
- Cualquier mensaje es un aviso, salvo `{"action":"pong"}`.
- La app envía `{"action":"ping"}` cada 30 s. El pong se vigila (10 s) solo si el servidor ya ha enviado alguno.
- Antes usaba `/mc20printer`; el plugin ya solo avisa por `/fsprinter`.
- El móvil registra su token en `POST /fsprinter/<canal>/register`, que hoy no existe en el relay de producción
  (ver [09](09-puntos-delicados.md)).

## Al cambiarlo

El canal debe coincidir byte a byte con PHP: `test/channel_calculator_test.dart` fija md5 calculados con la función
del plugin. Un cambio de normalización exige cambiar plugin y app a la vez.
