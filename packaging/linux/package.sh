#!/usr/bin/env bash
# Empaqueta la app de Linux ya compilada (flutter build linux --release) en
# dist/ como deb, rpm y AppImage, con los nombres fijos que usan la web y el
# aviso de actualización.
set -euo pipefail
cd "$(dirname "$0")/../.."

NFPM_VERSION=2.49.2
APPIMAGETOOL_VERSION=1.9.1

BUNDLE=build/linux/x64/release/bundle
TOOLS=$(mktemp -d)
trap 'rm -rf "$TOOLS"' EXIT
mkdir -p dist

VERSION=$(sed -nE 's/^version: *([0-9.]+).*/\1/p' pubspec.yaml)
export VERSION

curl -sSfL "https://github.com/goreleaser/nfpm/releases/download/v${NFPM_VERSION}/nfpm_${NFPM_VERSION}_Linux_x86_64.tar.gz" \
  | tar -xz -C "$TOOLS" nfpm
for format in deb rpm; do
  "$TOOLS/nfpm" package --config packaging/linux/nfpm.yaml \
    --packager "$format" --target "dist/FSPrinter-linux.$format"
done

curl -sSfLo "$TOOLS/appimagetool" \
  "https://github.com/AppImage/appimagetool/releases/download/${APPIMAGETOOL_VERSION}/appimagetool-x86_64.AppImage"
chmod +x "$TOOLS/appimagetool"

APPDIR="$TOOLS/FSPrinter.AppDir"
cp -r "$BUNDLE" "$APPDIR"
# el menú de deb y rpm usa la ruta instalada, que en un AppImage no existe
sed 's|^Exec=.*|Exec=fsprinter|' packaging/linux/fsprinter.desktop > "$APPDIR/fsprinter.desktop"
cp packaging/linux/fsprinter.png "$APPDIR/fsprinter.png"
ln -s fsprinter "$APPDIR/AppRun"
# --appimage-extract-and-run evita depender de FUSE en el servidor de CI
ARCH=x86_64 "$TOOLS/appimagetool" --appimage-extract-and-run "$APPDIR" dist/FSPrinter-linux.AppImage
