# 0011: identificador `city.factura.fsprinter`

- **Estado:** vigente desde el 29/12/2026.

## Contexto

Antes de publicarse, la app usó durante las pruebas un identificador personal y después uno basado en FacturaScripts. En
Google Play y App Store el identificador no se puede cambiar una vez publicada la app, así que se fija antes. Se usa el
dominio de la empresa, `factura.city`, al revés.

## Decisión

Usar `city.factura.fsprinter` en Android, iOS, macOS y Linux, sin conservar los anteriores en ninguno. Windows no
lo usa: su carpeta de datos es `%APPDATA%\FacturaScripts\fsprinter` y su instalador se reconoce por el `AppId` de Inno
Setup.

El proyecto Firebase sigue siendo `fsprinter-facturascripts`: su ID es neutro y se ha traspasado a la empresa.

## Consecuencias

- Android e iOS ven una app nueva: quien tenga una versión de prueba debe desinstalarla y volver a crear los vínculos.
- En macOS y Linux cambia dónde se guarda la configuración, así que los vínculos de las versiones de prueba no
  aparecen. No se migran: solo había equipos de prueba.
- `google-services.json` y `GoogleService-Info.plist` son de las apps de Firebase con este identificador. Si no
  coinciden con él, Android no compila.
- `tool/smoke/smoke.py` escribe la configuración de Linux en `~/.local/share/city.factura.fsprinter`.
- El equipo de firma de Apple no se versiona: cada desarrollador lo pone en `ios/Flutter/Signing.xcconfig`.
