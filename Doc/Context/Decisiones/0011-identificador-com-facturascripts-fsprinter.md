# 0011: identificador `com.facturascripts.fsprinter`

- **Estado:** vigente desde el 29/12/2026.

## Contexto

El 28/12/2026 la app usó durante un día un identificador personal y provisional. En Google Play y App Store el
identificador no se puede cambiar una vez publicada la app, así que tenía que ser el de la empresa antes de publicarla.

## Decisión

Usar `com.facturascripts.fsprinter` en Android, iOS, macOS y Linux, sin conservar el provisional en ninguno. Windows no
lo usa: su carpeta de datos es `%APPDATA%\FacturaScripts\fsprinter` y su instalador se reconoce por el `AppId` de Inno
Setup.

El proyecto Firebase sigue siendo `fsprinter-facturascripts`: su ID es neutro y se ha traspasado a la empresa.

## Consecuencias

- Android e iOS ven una app nueva: quien tenga la provisional debe desinstalarla y volver a crear los vínculos.
- En macOS y Linux cambia dónde se guarda la configuración, así que los vínculos de la provisional no aparecen. No se
  migran: solo había equipos de prueba.
- `google-services.json` y `GoogleService-Info.plist` son de las apps de Firebase con este identificador. Si no
  coinciden con él, Android no compila.
- `tool/smoke/smoke.py` escribe la configuración de Linux en `~/.local/share/com.facturascripts.fsprinter`.
- El equipo de firma de Apple no se versiona: cada desarrollador lo pone en `ios/Flutter/Signing.xcconfig`.
