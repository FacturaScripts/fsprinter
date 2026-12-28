#!/usr/bin/env bash
# Empaqueta la app de macOS ya compilada (flutter build macos --release) en
# dist/, con los nombres fijos que usan la web y el aviso de actualización.
#
# Flutter genera una app universal, así que el mismo contenido se publica con el
# nombre de cada arquitectura para conservar los enlaces de descarga.
set -euo pipefail
cd "$(dirname "$0")/../.."

APP=build/macos/Build/Products/Release/fsprinter.app
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p dist

# mismo nombre que la app de Electron, para que la sustituya en Aplicaciones
ditto "$APP" "$STAGE/FSPrinter.app"

# Una compilación incremental puede cambiar un framework sin volver a sellar la
# app, y macOS la daría por dañada. Se sella siempre (firma ad-hoc) y se verifica.
codesign --force --sign - --preserve-metadata=entitlements,flags "$STAGE/FSPrinter.app"
codesign --verify --deep --strict "$STAGE/FSPrinter.app"

ditto -c -k --keepParent "$STAGE/FSPrinter.app" dist/FSPrinter-mac-arm64.zip
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname 'FS Printer' -srcfolder "$STAGE" -format UDZO -ov \
  dist/FSPrinter-mac-arm64.dmg

cp dist/FSPrinter-mac-arm64.zip dist/FSPrinter-mac-intel-x64.zip
cp dist/FSPrinter-mac-arm64.dmg dist/FSPrinter-mac-intel-x64.dmg
