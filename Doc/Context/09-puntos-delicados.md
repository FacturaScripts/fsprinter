# Puntos delicados

Trampas, pendientes y límites a 28/12/2026.

## Pendiente: identidad oficial de la empresa

El identificador `es.danielfg.fsprinter`, la firma y el proyecto Firebase son **provisionales**: se cambiarán por los de
la empresa cuando Daniel los facilite (lo avisó el 28/12/2026). Hay que hacerlo **antes de publicar en las tiendas o
repartir la app a clientes**: después, el identificador ya no se puede cambiar en la tienda y, para los móviles, sería
otra app, sin sus vínculos.

Qué hay que cambiar, a la vez:

- **Identificador:** `android/app/build.gradle.kts` (`namespace` y `applicationId`), `AndroidManifest.xml` y
  `lib/platform/android_service.dart` (`NOTIFICATION_ICON`), el paquete y la carpeta de `MainActivity.kt`,
  `ios/Runner.xcodeproj/project.pbxproj`, `macos/Runner/Configs/AppInfo.xcconfig` y
  `macos/Runner.xcodeproj/project.pbxproj`, `linux/CMakeLists.txt` y `tool/smoke/smoke.py`.
- **Firma:** `DEVELOPMENT_TEAM` en el proyecto de iOS y, si la empresa usa otra clave de Android,
  `android/key.properties` y la huella anotada en [06](06-actualizaciones-y-releases.md#firma-de-android).
- **Firebase:** `android/app/google-services.json` e `ios/Runner/GoogleService-Info.plist` del proyecto nuevo, su clave
  APNs, y su cuenta de servicio en ai-server. App y servidor deben usar el mismo proyecto o el push no llega.
- **Documentación:** la decisión [0011](Decisiones/0011-identificador-es-danielfg-fsprinter.md), esta página y el
  `README.md` de la raíz.

Para no dejarse nada: `git grep -nE "danielfg|fsprinter-facturascripts|W2X39PQ549"`.

## Antes de publicar

- **Versión.** `releases/latest` es v1.5.3 de Electron. Con 1.0.0 la app Flutter ofrecería «actualizar» a Electron,
  por eso es 2.0.0. `appVersion` y `pubspec.yaml` se cambian a la vez.
- **Prerelease.** `release.yml` marca prerelease fuera de `main`: `releases/latest` es lo que consulta la app de
  Electron y una release normal de esta rama se ofrecería a todos sus usuarios.
- **Release sin estrenar.** Los instaladores de Windows y Linux se compilan y prueban en cada push
  (`.github/workflows/smoke.yml`), pero `release.yml` no se ha lanzado nunca.
- **Firma de Android.** La clave no está en git ni en GitHub, así que necesita copia de seguridad (ver
  [06](06-actualizaciones-y-releases.md#firma-de-android)). En Google Play es solo la clave de subida: si se pierde, se
  pide otra desde Play Console y los clientes no lo notan. En un APK repartido fuera de Play no hay remedio: habría que
  desinstalar la app y perder los vínculos. Un equipo con un APK anterior, firmado con la clave de depuración, también
  tiene que desinstalarlo una vez.
- **Enlaces de Tickets.** `View/Tab/DownloadPrinterApp.html.twig` enlaza los nombres de siempre, que no cambian, y el APK
  de Android, que da 404 hasta que una release `latest` lo incluya. No publicar esa versión del plugin antes.

## Migración desde Electron

Ver [0012](Decisiones/0012-transicion-desde-electron.md). El 28/12/2026 se probó en un Mac de la 1.5.3 a la 2.0.0, con el
relay de producción, un FacturaScripts simulado y una impresora virtual: importa la conexión, imprime una vez lo
pendiente y convive con otra 1.5.3 en el mismo canal. **Windows y Linux aún no se han probado:** lo hará `smoke.yml` en el
próximo push.

## Push en móvil

- Proyecto Firebase `fsprinter-facturascripts`, enlazado en Android (`google-services.json`) e iOS
  (`GoogleService-Info.plist`). Esos archivos identifican la app, no son secretos; la clave de la cuenta de servicio
  sí lo es y vive solo en ai-server (`firebase/service-account.json`, ignorado por git).
- **Falta en producción:** la rama `fsprinter-flutter` de ai-server tiene `/fsprinter/<canal>/register` y el envío, sin
  fusionar con `main`. Mientras, `ai.factura.city` responde 404 al registro y la app lo ignora.
- **iOS sin push:** exige cuenta de pago de Apple (`aps-environment`, comentado en `ios/Runner/Runner.entitlements`,
  `507aadf`). Sin él, el iPhone deja de recibir avisos al salir de la app o bloquear la pantalla: FacturaScripts muestra
  un 503 y el ticket sale al volver a abrirla.

## Probar con un ai-server local

La app se compila con `--dart-define=RELAY_HOST=<host>` (tiene que servir por https) y en el `config.php` de
FacturaScripts se define `FSPRINTER_URL` con `https://<host>/fsprinter/`. Las dos partes deben apuntar al mismo sitio.
El canal depende de la URL: hay que abrir FacturaScripts con la misma dirección que se puso en el vínculo.

## Canal en local

En URLs locales el plugin calcula el canal con la API key de la **primera** impresora de la instalación y la app usa
la del vínculo. Con varias impresoras en localhost las demás no coinciden (también en Electron) y necesitan sondeo.

## Probado con dispositivos reales (28/12/2026)

- **Android 16 (Xiaomi):** imprime una sola vez aunque el aviso llegue a la vez por WebSocket y push, con la pantalla
  apagada y con la app quitada de recientes, donde solo la despierta el push. El ahorro de energía profundo no se pudo
  forzar en ese modelo.
- **iPhone (iOS):** imprime por red con la app abierta.
- **Windows y Linux (deb, rpm, AppImage):** `tool/smoke/smoke.py` en equipos de GitHub Actions, con impresoras
  simuladas. Falta una impresora física.
- **SUNMI V2s (Android 11), todo en uno con impresora:** imprime por Bluetooth clásico en su impresora integrada, que el
  sistema ofrece como `InnerPrinter` si el Bluetooth está encendido. No hace falta el SDK de SUNMI. El aviso llega con la
  app en segundo plano y con la pantalla apagada (probado enchufado y durante poco tiempo).
- **Bluetooth.** Hasta el 28/12/2026 los datos iban como `Uint8List`, que el plugin no reconoce: no habría impreso en
  ningún móvil. Corregido y cubierto con el canal simulado (`test/bluetooth_driver_test.dart`). Falta probar BLE (iOS y
  macOS) con una impresora real.
- **Sin probar:** USB directo en Android y etiquetas ZPL.

## Entorno de compilación

- El CI fija Flutter **3.44.9** (`FLUTTER_VERSION` en `build.yml`); Dart 3.12.2.
- Con Xcode 27.3 y Flutter 3.44.4, `flutter build macos --release` falla («FlutterMacOS does not contain
  architectures "arm64 x86_64"»): el `lipo -verify_arch` de Xcode 27 solo admite una arquitectura por llamada.
  Corregido en 3.44.9. La compilación de depuración usa una sola arquitectura y no lo sufre.
- El mínimo de macOS subió de 10.15 a **12.0** (`macos/Podfile` y proyecto Xcode) porque Xcode 27 rechaza compilar
  para versiones anteriores, también en los pods (de ahí el `post_install`). Es el mismo que exige Electron 42 en `main`.
- Linux se compila en Ubuntu 22.04 (una glibc más nueva dejaría fuera distribuciones anteriores) y Windows con Visual
  Studio 2022 (con la 2026 no compilan los plugins que usan `<experimental/coroutine>`).
- En una copia limpia `flutter pub get` puede fallar al copiar `firebase_messaging` si no existen
  `build/ios/SourcePackages` y `build/macos/SourcePackages`: créalas con `mkdir -p`.
