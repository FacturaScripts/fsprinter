# fsprinter: contexto del equipo

Esta carpeta guarda **por qué el código es como es**: las decisiones que no se ven leyendo una sola clase, para que
todo el equipo y los agentes trabajen con el mismo contexto. Lee este índice y abre solo el tema o la decisión que
necesites.

Se puede dividir en tantos archivos y subcarpetas como haga falta; este índice dice qué hay en cada uno y se actualiza
en el mismo trabajo que cambia el código.

Describe la rama `fsprinter-flutter` a 28 de diciembre de 2026, incluido el trabajo de ese día.

## Temas

- [`01-arquitectura.md`](01-arquitectura.md): capas, vínculos, isolates y qué se guarda dónde.
- [`02-protocolo.md`](02-protocolo.md): API de FacturaScripts, canal y relay.
- [`03-cola-de-impresion.md`](03-cola-de-impresion.md): garantías contra duplicados y tickets perdidos.
- [`04-transportes.md`](04-transportes.md): cómo se imprime en cada plataforma.
- [`05-segundo-plano.md`](05-segundo-plano.md): bandeja, App Nap, servicio de Android, push y reconexión.
- [`06-actualizaciones-y-releases.md`](06-actualizaciones-y-releases.md): aviso de versión, CI y empaquetado.
- [`07-tests.md`](07-tests.md): qué cubren los tests y cómo ejecutarlos.
- [`08-equivalencias-main-flutter.md`](08-equivalencias-main-flutter.md): commit a commit de `main`, revisada hasta `820c17d`.
- [`09-puntos-delicados.md`](09-puntos-delicados.md): trampas, pendientes y límites conocidos. Léelo antes de publicar.
- [`10-evolucion.md`](10-evolucion.md): etapas del código según el historial.
- [`11-iconos.md`](11-iconos.md): original, maestro vectorial y cómo se generan los tamaños.

## Decisiones

- [`0001-reescritura-en-flutter.md`](Decisiones/0001-reescritura-en-flutter.md): por qué se abandona Electron.
- [`0002-relay-como-aviso-y-pull-por-api.md`](Decisiones/0002-relay-como-aviso-y-pull-por-api.md): el aviso no lleva el ticket.
- [`0003-api-keys-en-escritorio.md`](Decisiones/0003-api-keys-en-escritorio.md): sin llavero en Windows, macOS y Linux.
- [`0004-usb-serial-vendorizado.md`](Decisiones/0004-usb-serial-vendorizado.md): copia propia del plugin USB.
- [`0005-comprobar-la-cola-antes-de-imprimir.md`](Decisiones/0005-comprobar-la-cola-antes-de-imprimir.md): cola CUPS desactivada.
- [`0006-vigilancia-de-red-sin-plugins-nativos.md`](Decisiones/0006-vigilancia-de-red-sin-plugins-nativos.md): suspensión y cambio de red.
- [`0007-version-2.0.0.md`](Decisiones/0007-version-2.0.0.md): por qué no se siguió en 1.x.
- [`0008-app-universal-de-mac-con-dos-nombres.md`](Decisiones/0008-app-universal-de-mac-con-dos-nombres.md): un binario, dos descargas.
- [`0009-bloqueo-de-pull-entre-isolates.md`](Decisiones/0009-bloqueo-de-pull-entre-isolates.md): evita imprimir dos veces.
- [`0010-impresoras-compartidas-por-ipp.md`](Decisiones/0010-impresoras-compartidas-por-ipp.md): usar desde el móvil la impresora USB de un ordenador.
- [`0011-identificador-es-danielfg-fsprinter.md`](Decisiones/0011-identificador-es-danielfg-fsprinter.md): el mismo en las tiendas, Mac y Linux. **Provisional.**
- [`0012-transicion-desde-electron.md`](Decisiones/0012-transicion-desde-electron.md): datos, nombres e instaladores al pasar de la 1.x.
