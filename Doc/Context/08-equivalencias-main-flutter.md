# Equivalencias de `main` (Electron) en Flutter

**`main` está revisada hasta `820c17d` (v1.5.3).** La próxima revisión parte de ahí:
`git log --reverse 820c17d..origin/main`.

Las dos ramas se separan en `b5cd25c`. Desde entonces `main` tiene 18 commits, contando merges.

| Commit | Qué hizo en `main` | En Flutter |
|---|---|---|
| `21c7e2d` | Base mc20printer y Electron actualizado | Ya estaba: Flutter parte de mc20printer. El 28/12 se añadió que el punto de estado salga rojo si falla la API |
| `cf7b569` | Merge del anterior | Igual que `21c7e2d` |
| `903f04f` | Comparar `appversion` real; no marcar los omitidos | Portado: `isNewerVersion` y `appVersion` en `lib/app_version.dart`; los omitidos se apuntan una vez |
| `d88c530` | CI: sin publicación implícita de electron-builder | No aplica como tal; se portó el estado final del CI |
| `a568b2b` | Sondeo de 15 s | Portado en el asistente |
| `92ede8c` | Versión 1.4.1 | No aplica: versión propia ([0007](Decisiones/0007-version-2.0.0.md)) |
| `7867ed8` | Release y binarios por CI; PR de URLs en tickets | Estado final en `.github/workflows` y `packaging/`. El job de la PR ya lo quitó `820c17d` |
| `743e26b` | CI: jobs con `workflow_call` | Incluido en el estado final |
| `d8c6a46` | CI: `GH_REPO` al publicar | Incluido en el estado final |
| `3cbdf19` | CI: enlace al `.exe` instalable | El job de la PR ya no existe; la app elige el `.exe` con `setup` |
| `51ad24a` | Relay `/fsprinter`, bytes binarios, cola desactivada | Portado: antes la app no recibía avisos. La cola se comprueba antes de `lp`, no después. No se trata todo `stderr` como error (riesgo de duplicados) |
| `694c8d3` | Aviso, descarga e instalación de actualizaciones | Portado, solo escritorio |
| `925ea3b` | Quitar la versión del README | README revisado |
| `7b0e169` | 1.5.1 y sufijo del canal | Sufijo en tarjeta y detalle; la versión no aplica |
| `5f732e9` | `backgroundThrottling: false` | `beginActivity` contra App Nap en macOS |
| `d9f077f` | Merge del anterior | Igual que `5f732e9` |
| `a7f11f3` | Heartbeat y reconexión (1.5.2) | Ping 30 s y pong 10 s; pull al conectar; suspensión y red con `reconnect_watcher.dart` |
| `820c17d` | Nombres fijos, Mac Intel, formato de Linux, `.part` (1.5.3) | Portado. La app de Mac es universal y se publica con los dos nombres |

## Cómo revisar

`git show <hash>` y comparar el comportamiento, no el código: `main.js` y `src/index.js` se corresponden con
`lib/services/`, `lib/printing/` y `lib/providers/`. Actualiza esta tabla y el hash de arriba.
