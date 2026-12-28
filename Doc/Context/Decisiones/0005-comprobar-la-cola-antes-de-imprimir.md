# 0005. Comprobar la cola de CUPS antes de imprimir

- Fecha: 2026-12-28 (sin commit todavía)
- Commits: ninguno; adapta `51ad24a` de `main`
- Estado: vigente

## Contexto

Con la cola desactivada `lp` acepta el trabajo sin error y no imprime.

## Decisión

`SpoolerUnixDriver.sendRaw` consulta `lpstat -p` **antes** de `lp` y lanza si está desactivada.

## Alternativas

`main` lo comprueba después de `lp`. Se descartó porque `PrintQueue` reintenta y encolaría copias. Por lo mismo no se
trata cualquier `stderr` de `lp` como error.

## Consecuencias

Si la cola se desactiva justo después de la comprobación, el ticket se marca como impreso y queda retenido en CUPS.
El texto de `lpstat` solo se reconoce en español e inglés.
