# Evolución

| Etapa | Qué pasó |
|---|---|
| Diciembre 2020 | Nace como app Electron: preferencias y conexión con FacturaScripts 2017 y 2020 (`f4b4a8c` a `37cafb4`) |
| 2021 | Arreglos de Windows, corte y cajón, temporizador de tickets pendientes. Tronco común hasta `b5cd25c` |
| 2 y 3 de julio de 2026 | `main` copia el código de mc20printer (`21c7e2d`); la rama `fsprinter-flutter` reescribe la app en Flutter (`4613730`, `507aadf`) |
| Julio a noviembre de 2026 | `main` sigue en Electron: v1.4.0 a v1.5.3 (CI, actualizaciones, relay `/fsprinter`, reconexión) |
| 28 de diciembre de 2026 | Se porta a Flutter lo de `main` hasta `820c17d` y pasa a 2.0.0 |

Abandonado: todo el proyecto Electron en esta rama (`main.js`, `package.json`, `src/`, `RawPrint.exe`).

El detalle del último tramo está en [08](08-equivalencias-main-flutter.md).
