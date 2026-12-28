# 0011: identificador `es.danielfg.fsprinter`

28/12/2026. Lo decidió Daniel.

**Provisional:** ese mismo día avisó de que se cambiará por uno oficial de la empresa, igual que la firma y el proyecto
Firebase. Qué hay que tocar está en [09](../09-puntos-delicados.md#pendiente-identidad-oficial-de-la-empresa).

## Contexto

La app nació con otro identificador, el de FacturaScripts, en todos los sistemas. Se va a publicar en las tiendas desde
la cuenta de Daniel, y en Google Play y App Store el identificador no se puede cambiar una vez publicada.

## Decisión

Usar `es.danielfg.fsprinter` en Android, iOS, macOS y Linux, sin conservar el anterior en ninguno. Windows no lo usa: su
carpeta de datos es `%APPDATA%\FacturaScripts\fsprinter` y su instalador se reconoce por el `AppId` de Inno Setup.

## Consecuencias

- Android e iOS ven una app nueva: hay que desinstalar la anterior y volver a crear los vínculos.
- En macOS y Linux cambia dónde se guarda la configuración, así que los vínculos anteriores no aparecen. No se migran:
  solo había equipos de prueba.
- En Firebase (`fsprinter-facturascripts`) hay una app Android y otra iOS con este identificador; sus datos están en
  `google-services.json` y `GoogleService-Info.plist`. Si no coinciden con el identificador, Android no compila.
- `tool/smoke/smoke.py` escribe la configuración de Linux en `~/.local/share/es.danielfg.fsprinter`.
