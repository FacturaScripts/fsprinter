# 0010. Imprimir en impresoras compartidas por un ordenador (IPP)

- **Estado:** vigente (28 de diciembre de 2026, a petición de Daniel Fernández).
- **Contexto:** muchas impresoras térmicas están conectadas por USB a un ordenador. Un móvil no podía usarlas aunque el
  ordenador las compartiera, porque la app solo hablaba con impresoras con red propia (puerto 9100).
- **Decisión:** cliente IPP propio y mínimo (`lib/printing/ipp_client.dart`) contra las colas de CUPS de macOS y Linux,
  enviando el trabajo como `application/vnd.cups-raw`.
- **Por qué así:**
  - Se necesitan tres operaciones (listar colas, consultar estado y enviar), unas 200 líneas sin dependencias nativas.
  - AirPrint y los servicios de impresión del sistema envían páginas ya dibujadas, no comandos ESC/POS.
  - Se buscan recorriendo la red, igual que las del puerto 9100, y salen en la misma lista del asistente.
- **Consecuencias:**
  - macOS solo acepta trabajos a nombre de un usuario que exista en ese Mac, incluso con «Todos: puede imprimir». El
    asistente lo pide y se guarda en la dirección: `ipp://usuario@host:631/printers/cola`. No lleva contraseña.
  - Antes de enviar se comprueba que la cola no esté parada, por lo mismo que en
    [0005](0005-comprobar-la-cola-antes-de-imprimir.md).
  - No sirve para impresoras compartidas por Windows ni para impresoras de oficina con IPP propio.
