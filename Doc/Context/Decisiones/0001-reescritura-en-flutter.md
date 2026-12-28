# 0001. Reescribir la app en Flutter

- Fecha: 2026-07-03
- Commits: `4613730`
- Estado: vigente en la rama `fsprinter-flutter`

## Contexto

La app Electron no llega a móvil. Hacen falta iOS (iPhone, iPad y Mac), Windows, Linux y Android, sin versión web.

## Decisión

Reescribir desde cero en Flutter, tomando el comportamiento de mc20printer, con varios vínculos por dispositivo y
transportes de red, sistema, Bluetooth y USB. Se eliminan los archivos de Electron de la rama.

## Consecuencias

`main` sigue en Electron y sus cambios hay que portarlos a mano ([08](../08-equivalencias-main-flutter.md)). No
consta en git quién la aprobó.
