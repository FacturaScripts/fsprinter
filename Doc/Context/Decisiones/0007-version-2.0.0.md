# 0007. La app Flutter empieza en la versión 2.0.0

- Fecha: 2026-12-28 (sin commit todavía)
- Commits: ninguno
- Estado: vigente

## Contexto

La app consulta `releases/latest`, hoy v1.5.3 de Electron. Con 1.0.0 ofrecería «actualizar» a Electron.

## Decisión

Pasar de 1.0.0 a 2.0.0 en `pubspec.yaml` y `lib/app_version.dart`; `test/app_version_test.dart` comprueba que
coinciden.

## Consecuencias

Las dos apps comparten repositorio de releases: ver prerelease en [06](../06-actualizaciones-y-releases.md).
