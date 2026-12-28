# 0004. `usb_serial` vendorizado

- Fecha: 2026-07-03
- Commits: `4613730`
- Estado: vigente

## Contexto

El paquete publicado usa jcenter y AGP 4 y no compila con el Gradle actual.

## Decisión

Copia en `packages/usb_serial` con `build.gradle` modernizado, referenciada por ruta en `pubspec.yaml`.

## Consecuencias

Las actualizaciones del paquete no llegan solas. No se documenta ni se reformatea como código propio.
