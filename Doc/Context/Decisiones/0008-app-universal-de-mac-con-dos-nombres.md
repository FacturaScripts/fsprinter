# 0008. Una app universal de Mac publicada con dos nombres

- Fecha: 2026-12-28 (sin commit todavía)
- Commits: ninguno; adapta `820c17d` de `main`
- Estado: vigente

## Contexto

`main` publica un binario por arquitectura y la web enlaza esos nombres. Flutter genera una app universal.

## Decisión

`packaging/macos/package.sh` publica el mismo contenido como `FSPrinter-mac-arm64` y `FSPrinter-mac-intel-x64`, y la app se
llama `FSPrinter.app` para sustituir a la de Electron en Aplicaciones.

## Consecuencias

Los enlaces existentes siguen funcionando; cada descarga pesa lo mismo que la universal.
