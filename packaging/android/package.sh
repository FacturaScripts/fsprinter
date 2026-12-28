#!/usr/bin/env bash
# Copia en dist/ el APK ya compilado (flutter build apk --release).
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p dist
cp build/app/outputs/flutter-apk/app-release.apk dist/FSPrinter-android.apk
