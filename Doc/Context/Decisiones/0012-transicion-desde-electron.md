# 0012. Transición desde la app de Electron

- Fecha: 2026-12-28
- Estado: vigente

## Contexto

Los clientes usan la 1.x de Electron, que ofrecerá la 2.0 en cuanto sea la última release. Las dos versiones conviven:
usan el mismo canal del relay (`/fsprinter`), que admite varias apps y no las distingue, así que no hace falta otro.

## Decisión

- **Datos.** La primera vez que se abre sin vínculos, `lib/services/electron_migration.dart` crea uno con la URL, la API
  key, la impresora, los caracteres por línea y el sondeo del `settings.json` de Electron. Ese archivo no se modifica.
  Se hace una sola vez (`electron_migrated`), para que no reaparezca si el usuario borra el vínculo.
- **Nombres.** Los archivos se llaman como en la 1.5.3, para que sigan valiendo los enlaces del plugin Tickets ya
  instalado en los clientes.
- **Windows.** La 1.x y la 2.0 usan la misma carpeta (`Programs\fsprinter`, Windows no distingue mayúsculas). El
  instalador desinstala antes la 1.x: si quedase en la lista de programas, quitarla borraría también la 2.0.
- **Linux.** El desinstalador de la 1.x se ejecuta después de copiar la 2.0 y borra `/usr/bin/fsprinter`.
  `packaging/linux/link.sh` lo repone y el menú abre `/opt/FSPrinter/fsprinter` directamente.

## Consecuencias

- Dos apps abiertas con la misma API key pueden imprimir un ticket dos veces. Puede pasar con el portable de Windows y en
  Linux si una 1.5.0 a 1.5.2 instalada con deb o rpm se actualiza, porque esas versiones siempre descargan el AppImage.
- El portable de Windows pasa de `.exe` a `.zip`: Flutter no genera un único ejecutable.
- Los identificadores de la 1.x que usa `fsprinter.iss` salen de su `appId`, `com.megacity20.fsprinter`.
