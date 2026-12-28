# Segundo plano por plataforma

El servicio tiene que seguir imprimiendo sin la ventana a la vista.

## Cómo es hoy

| Plataforma | Mecanismo |
|---|---|
| Escritorio | Cerrar la ventana la oculta en la bandeja (`lib/platform/tray_service.dart`). Autoarranque y arranque oculto opcionales. En AppImage se registra la ruta `APPIMAGE`, no el montaje temporal |
| macOS | Además, `ProcessInfo.beginActivity` contra App Nap (`macos/Runner/AppDelegate.swift`), sin impedir el reposo del equipo. Al cerrar la ventana también se quita el icono del Dock y la app queda solo en la barra de menús; abrirla otra vez desde el Finder o Spotlight muestra la ventana (`applicationShouldHandleReopen`) |
| Android | Servicio en primer plano `connectedDevice` (`lib/platform/android_service.dart`), sin el límite horario de `dataSync` en Android 15; pull de respaldo cada 15 min. Push FCM como despertador. Ese tipo exige un permiso de conexión: se declara `CHANGE_NETWORK_STATE`, que se concede al instalar, porque con solo los de Bluetooth el servicio no arrancaba para quien imprime por red |
| iOS | El sistema congela la app. Push FCM (hoy inactivo, ver [09](09-puntos-delicados.md)) y modo kiosco: pantalla siempre encendida |

### Reconexión

Un WebSocket puede morir en silencio. Hay tres defensas:

- Ping y pong en `ws_listener.dart`; si la conexión se cae, se reintenta a los 5 s.
- `reconnect_watcher.dart` cada 10 s: un salto de reloj (suspensión) o un cambio de las IPv4 rehace las conexiones.
  En móvil comprueba además al volver a primer plano ([0006](Decisiones/0006-vigilancia-de-red-sin-plugins-nativos.md)).
- Cada vez que se conecta se hace un pull, porque los avisos enviados con el socket caído se pierden (`a7f11f3`).

El sondeo por vínculo (desactivado, 15 s a 30 min) es el respaldo final.

## Al cambiarlo

`main` usaba `backgroundThrottling: false` de Electron (`5f732e9`); en Flutter su equivalente es solo el de macOS.
