# Actualizaciones y releases

El escritorio se actualiza desde la propia app con las releases de GitHub. El móvil, por su tienda.

## Aviso en la app

`lib/services/update_service.dart`, `lib/providers/update_provider.dart`, `lib/screens/widgets/update_banner.dart`.

1. Al abrir, consulta `releases/latest` de `FacturaScripts/fsprinter`. Si falla, no avisa.
2. Elige el binario: `.exe` con `setup` en Windows; `.dmg` de la arquitectura en Mac (con Rosetta, `arm64`); en
   Linux el formato instalado (`appimage`, `deb` o `rpm`), y AppImage si no se sabe.
3. Descarga a `.part` (solo https y hosts en lista blanca) y renombra al terminar.
4. Instala: el AppImage se sustituye y se relanza; lo demás se abre y la app se cierra.
5. Sin binario para esa instalación, abre `https://facturascripts.com/fsprinter`.

## Releases

- `.github/workflows/release.yml` (manual): crea un borrador con la versión de `pubspec.yaml`, **prerelease fuera de
  `main`**, y llama a `build.yml`.
- `.github/workflows/build.yml`: `flutter analyze` y `test`, compila Linux, Windows y macOS con la versión de
  `FLUTTER_VERSION` (3.44.9) y publica la release cuando ya tiene los binarios.
- `.github/workflows/smoke.yml`: en cada push a `fsprinter-flutter` compila los instaladores, los instala en equipos
  limpios y ejecuta `tool/smoke/smoke.py`, que comprueba que cada ticket se imprime una vez y se confirma. En Windows,
  deb y rpm repite la prueba actualizando desde la 1.5.3 (`--electron`). No publica.
- Android e iOS no se compilan en CI.

### Nombre de la app

De cara al usuario es siempre **FS Printer**, con espacio: ventana, Dock, menú Inicio y móviles. Los archivos y carpetas
van sin espacio (`FSPrinter.app`, `Programs\FSPrinter`). En macOS el archivo no se puede renombrar, porque así sustituye
a la app de Electron; el nombre visible sale de `macos/Runner/*.lproj/InfoPlist.strings`.

### Nombres de los instaladores

Son siempre estos, se generen en un equipo o en GitHub. Los ponen los scripts de `packaging/`, que usan los dos: no se
renombran a mano.

| Archivo en `dist/` | Para | Script |
|---|---|---|
| `FSPrinter-Setup.exe` | Windows, instalador por usuario (Inno Setup) | `packaging/windows/package.ps1` |
| `FSPrinter-Portable.zip` | Windows, sin instalar | `packaging/windows/package.ps1` |
| `FSPrinter-mac-arm64.dmg` y `.zip` | Mac con Apple Silicon | `packaging/macos/package.sh` |
| `FSPrinter-mac-x64.dmg` y `.zip` | Mac con Intel | `packaging/macos/package.sh` |
| `FSPrinter-linux.deb`, `.rpm` y `.AppImage` | Linux x86_64 | `packaging/linux/package.sh` |
| `FSPrinter-android.apk` | Android | `packaging/android/package.sh` |

Reglas que no se pueden romper: el instalador de Windows lleva `Setup` y los de Mac `-arm64.` o `-x64.`. Por esas partes
elige su descarga el aviso de actualización, también el de la app de Electron ya instalada en los clientes.

Para generar los de Mac y Android: `flutter build macos --release` o `flutter build apk --release` y después su script.
Los instaladores que se entregan se compilan sin `RELAY_HOST`, para que usen `ai.factura.city`.

### Firma de Android

El APK de publicación se firma con una clave propia (28/12/2026), alias `fsprinter`, RSA de 4096 bits y válida 50 años.
Android solo actualiza una app si el APK nuevo lleva la misma firma, por eso la clave no se cambia ni se regenera.

- `android/key.properties` (ignorado por git) tiene `storeFile`, `storePassword`, `keyAlias` y `keyPassword`. El almacén
  `fsprinter-release.jks` se guarda fuera del repositorio, que es público.
- Sin ese archivo, Gradle firma con la clave de depuración para poder usar `flutter run --release`, y
  `packaging/android/package.sh` se niega a empaquetar.
- Huella SHA-256 del certificado, para comprobar un APK con `apksigner verify --print-certs`:
  `57169036dcd3f2db757a19bb014e43c7a6b5a19917820c04a48fa0f52914963a`.

### Al publicar una release

GitHub no compila Android: hay que subir a mano `FSPrinter-android.apk` a la release, porque el plugin Tickets enlaza
`releases/latest/download/FSPrinter-android.apk`.

## Por qué

Los nombres son fijos para que `releases/latest/download/<nombre>` sea un enlace permanente (`820c17d`). La release
nace como borrador para que ese enlace nunca apunte a una release sin binarios. La app no está firmada con un
certificado que macOS acepte; el aviso «app dañada» se quita con
`xattr -dr com.apple.quarantine "/Applications/FSPrinter.app"`.

## Al cambiarlo

Los nombres de los binarios, `findAsset` y el paquete `fsprinter` de `packaging/linux/nfpm.yaml` van juntos. La
versión se cambia a la vez en `pubspec.yaml` y `lib/app_version.dart`.
