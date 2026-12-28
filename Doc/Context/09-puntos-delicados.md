# Puntos delicados

Trampas, pendientes y límites a 28/12/2026.

## Antes de publicar

- **Versión.** `releases/latest` es v1.5.3 de Electron. Con 1.0.0 la app Flutter ofrecería «actualizar» a Electron,
  por eso es 2.0.0. `appVersion` y `pubspec.yaml` se cambian a la vez.
- **Prerelease.** `release.yml` marca prerelease fuera de `main`: `releases/latest` es lo que consulta la app de
  Electron y una release normal de esta rama se ofrecería a todos sus usuarios.
- **Sin ejecutar.** Los workflows y el empaquetado de Linux y Windows no se han ejecutado nunca.
- **Firma.** La release de Android se firma con la clave de depuración.
- **Identificadores.** `com.example.fsprinter` en `macos/Runner/Configs/AppInfo.xcconfig`, `linux/CMakeLists.txt` y
  `windows/runner/Runner.rc`, frente a `com.facturascripts.fsprinter` en Android e iOS. Cambiarlo en macOS mueve las
  preferencias guardadas.

## Migración desde Electron

La configuración no se migra. Si en Windows o Linux quedan las dos apps instaladas y abiertas, pueden imprimir cada
ticket dos veces.

## Push en móvil (no funciona todavía)

- El relay de `main` en ai-server no tiene `/fsprinter/<canal>/register`: responde 404 y la app lo ignora.
- La implementación está en la rama `fsprinter-flutter` de ai-server, puesta al día con `main` y pasada a `/fsprinter`
  el 28/12/2026 (decisión 0014 de ese repositorio). Falta fusionarla con `main` y desplegarla.
- No hay proyecto Firebase configurado.
- En iOS `aps-environment` está comentado en `ios/Runner/Runner.entitlements` hasta tener cuenta de pago de Apple
  (`507aadf`).

Hoy el móvil depende de WebSocket y sondeo.

## Canal en local

En URLs locales el plugin calcula el canal con la API key de la **primera** impresora de la instalación y la app usa
la del vínculo. Con varias impresoras en localhost las demás no coinciden (también en Electron) y necesitan sondeo.

## Posibles duplicados

Vistos leyendo el código, no reproducidos:

- En Android, el pull del servicio (cada 15 min) y el del push corren en otro isolate, sin compartir bloqueos ni ids
  en vuelo con la app abierta.
- Editar, pausar o borrar un vínculo mientras imprime: `dispose` no espera al pull en marcha y cierra el cliente de
  la API. El manager nuevo puede volver a imprimir ese ticket.

## Un ticket que bloquea la cola

Un cuerpo `base64` inválido lanza fuera de los reintentos (`print_queue.dart`, `job.bodyBytes`) y aborta el pull:
los tickets posteriores no salen mientras ese siga pendiente.

## Entorno de compilación

- El CI fija Flutter **3.44.9** (`FLUTTER_VERSION` en `build.yml`); Dart 3.12.2.
- Con Xcode 27.3 y Flutter 3.44.4, `flutter build macos --release` falla («FlutterMacOS does not contain
  architectures "arm64 x86_64"»): el `lipo -verify_arch` de Xcode 27 solo admite una arquitectura por llamada.
  Corregido en 3.44.9. La compilación de depuración usa una sola arquitectura y no lo sufre.
- En el equipo de desarrollo sigue la 3.44.4 en `~/flutter`.
- El mínimo de macOS subió de 10.15 a **12.0** (`macos/Podfile` y proyecto Xcode) porque Xcode 27 rechaza compilar
  para versiones anteriores, también en los pods (de ahí el `post_install`). Es el mismo que exige Electron 42 en `main`.
- Verificado el 28/12/2026: la compilación de depuración de macOS funciona, la app arranca, conecta con el relay real
  y recibe el pong. La de release necesita Flutter 3.44.9 y **no se ha probado** en este equipo.
- En una copia limpia `flutter pub get` puede fallar al copiar `firebase_messaging` si no existen
  `build/ios/SourcePackages` y `build/macos/SourcePackages`: créalas con `mkdir -p`.
