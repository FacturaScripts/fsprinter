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
  limpios y ejecuta `tool/smoke/smoke.py`, que comprueba que cada ticket se imprime una vez y se confirma. No publica.
- Android e iOS no se compilan en CI.

| Script | Genera en `dist/` |
|---|---|
| `packaging/linux/package.sh` | `FSPrinter-linux.deb`, `.rpm`, `.AppImage` (x86_64) |
| `packaging/windows/package.ps1` | `FSPrinter-Setup.exe` (Inno Setup, por usuario) y `FSPrinter-Portable.zip` |
| `packaging/macos/package.sh` | `FSPrinter-mac-arm64` y `-x64`, en `.dmg` y `.zip` |

## Por qué

Los nombres son fijos para que `releases/latest/download/<nombre>` sea un enlace permanente (`820c17d`). La release
nace como borrador para que ese enlace nunca apunte a una release sin binarios. La app no está firmada con un
certificado que macOS acepte; el aviso «app dañada» se quita con
`xattr -dr com.apple.quarantine "/Applications/FSPrinter.app"`.

## Al cambiarlo

Los nombres de los binarios, `findAsset` y el paquete `fsprinter` de `packaging/linux/nfpm.yaml` van juntos. La
versión se cambia a la vez en `pubspec.yaml` y `lib/app_version.dart`.
