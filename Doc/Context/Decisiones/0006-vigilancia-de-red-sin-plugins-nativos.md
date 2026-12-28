# 0006. Detectar suspensión y cambios de red sin código nativo

- Fecha: 2026-12-28 (sin commit todavía)
- Commits: ninguno; adapta `a7f11f3` de `main`
- Estado: vigente

## Contexto

`main` usaba `powerMonitor` y el evento `online` de Electron, que en Flutter no existen.

## Decisión

`reconnect_watcher.dart`: un salto de reloj indica suspensión y un cambio en las IPv4 de los interfaces indica cambio
de red. Se ignoran las IPv6 porque las temporales rotan solas. Así funciona igual en todas las plataformas.

## Consecuencias

La detección tarda hasta 10 s y una suspensión corta (menos de 40 s) no se ve; queda el ping del WebSocket. Un cambio
de red que conserve la misma IP tampoco se detecta.
