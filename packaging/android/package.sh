#!/usr/bin/env bash
# Copia en dist/ el APK ya compilado (flutter build apk --release).
set -euo pipefail
cd "$(dirname "$0")/../.."
# Sin la clave de publicación el APK sale firmado con la de depuración, y los
# clientes no podrían actualizarlo después con uno firmado con la definitiva.
if [ ! -f android/key.properties ]; then
  echo "Falta android/key.properties: el APK no está firmado con la clave definitiva." >&2
  exit 1
fi
mkdir -p dist
cp build/app/outputs/flutter-apk/app-release.apk dist/FSPrinter-android.apk
