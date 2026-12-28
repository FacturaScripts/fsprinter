# fsprinter

Servicio de impresión ESC/POS (y en el futuro Zebra/ZPL) para los plugins
**Tickets** y **Etiquetas** de FacturaScripts. Sustituye a mc20printer con
soporte multiplataforma (Windows, macOS, Linux, Android, iOS/iPadOS) y
múltiples vínculos instalación↔impresora en un mismo dispositivo.

## Cómo funciona

1. En FacturaScripts (plugin Tickets) se crea una impresora, que genera su
   propia API key.
2. En fsprinter se crea un **vínculo** con la URL de la instalación, esa API
   key y una impresora del dispositivo. Puede haber tantos vínculos como se
   quiera, cada uno con su impresora.
3. Al imprimir desde FacturaScripts, el plugin guarda el ticket (ESC/POS en
   base64) y avisa a través del relay (`ai.factura.city`). fsprinter recibe
   el aviso (WebSocket en escritorio; WebSocket + push FCM en móvil),
   descarga los tickets pendientes por la API REST, los imprime en RAW y los
   marca como impresos. Hay polling de respaldo configurable por vínculo.

## Transportes de impresora

| Transporte | Win | macOS | Linux | Android | iOS |
|---|---|---|---|---|---|
| Red TCP 9100 (RAW/JetDirect) | ✅ | ✅ | ✅ | ✅ | ✅ |
| Compartida en la red por un Mac o Linux (IPP) | ✅ | ✅ | ✅ | ✅ | ✅ |
| Spooler del sistema (impresoras instaladas) | ✅ (winspool) | ✅ (`lp`) | ✅ (`lp`, requiere CUPS) | — | — |
| Bluetooth | vía spooler | ✅ BLE | vía spooler | ✅ clásico | ✅ BLE |
| USB directo | vía spooler | vía spooler | vía spooler | ✅ | — |

## Segundo plano

- **Escritorio**: cerrar la ventana deja la app en la bandeja del sistema;
  hay ajustes de autoarranque y arrancar oculto.
- **Android**: un foreground service (tipo `connectedDevice`) mantiene la
  conexión con la pantalla apagada, más push FCM como despertador.
- **iOS**: el sistema congela las apps en segundo plano. El push FCM
  (`content-available`) despierta la app para imprimir, pero Apple no lo
  garantiza con la app forzada a cerrar. Para uso desatendido: modo kiosco
  (pantalla siempre encendida) o la app de escritorio.

## Desarrollo

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d macos        # o windows, linux, <dispositivo android/ios>
```

Sin impresora física, apunta un vínculo de red a `127.0.0.1:9100` con
`nc -l 9100` escuchando para inspeccionar los bytes.

### Notas por plataforma

- **macOS**: requiere macOS 12.0 o posterior (Xcode 27 no compila para
  versiones anteriores). App Sandbox desactivado (necesario para `lp`); distribución
  fuera de App Store.
- **Linux**: requiere CUPS (`lp`/`lpstat`).
- **Android**: el plugin `usb_serial` está vendorizado en
  `packages/usb_serial` (el publicado no compila con Gradle moderno). El APK
  que se entrega necesita `android/key.properties` con la clave de publicación;
  sin él se firma con la de depuración.
- **iOS**: deployment target 15.0 (lo exige Firebase). Firma en Xcode:
  abrir `ios/Runner.xcworkspace` → Signing & Capabilities.

### Push FCM (móvil)

Despierta la app cuando el sistema la ha congelado. El proyecto Firebase es
`fsprinter-facturascripts` y ya está enlazado en Android e iOS. Es provisional,
como el identificador de la app: ver `Doc/Context/09-puntos-delicados.md`.

- **Servidor**: ai-server necesita la cuenta de servicio en
  `firebase/service-account.json` y `FIREBASE_SERVICE_ACCOUNT_FILE` en su
  `.env`. El soporte está en su rama `fsprinter-flutter`, sin desplegar.
- **iOS**: además hace falta una cuenta de pago de Apple y subir su clave APNs a
  Firebase.

Para probar con otro ai-server: `--dart-define=RELAY_HOST=<host>` al compilar la
app y la constante `FSPRINTER_URL` en el `config.php` de FacturaScripts.

## Versión y releases

- La versión se cambia a la vez en `pubspec.yaml` y `lib/app_version.dart`.
- El workflow manual **Release** crea la release y compila Linux, Windows y
  macOS. Fuera de `main` queda como *prerelease*, para no ofrecerla a quienes
  usan la app de Electron.
- En escritorio la app avisa de versiones nuevas y las descarga.
- Para compilar la release de macOS con Xcode 27 hace falta Flutter 3.44.9 o
  posterior (con 3.44.4 falla `flutter build macos --release`).
- Si macOS dice que la app está dañada:

```bash
xattr -dr com.apple.quarantine "/Applications/FSPrinter.app"
```

## Protocolo

- API REST de FacturaScripts con cabecera `Token`:
  `GET/PUT /api/3/ticketprinteres` y `GET/PUT /api/3/ticketes`.
- Canal del relay: `md5(url_normalizada)`; en hosts locales,
  `md5(url + ':' + apikey)`. Implementado en
  `lib/services/channel_calculator.dart` con tests que fijan los md5
  calculados con PHP (la misma función del plugin).
- Relay: WebSocket en `wss://ai.factura.city/fsprinter/<canal>`.
- El cuerpo de los tickets son bytes opacos: la app no interpreta ESC/POS,
  solo antepone `ESC @` si el vínculo lo tiene activado (desactivable para
  ZPL).
