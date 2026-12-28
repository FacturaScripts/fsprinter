# 0002. El relay solo avisa; los tickets se piden por la API

- Fecha: 2026-07-03
- Commits: `4613730`
- Estado: vigente

## Contexto

El plugin Tickets guarda el ticket en la instalación y avisa a través de un relay común.

## Decisión

Cualquier mensaje del relay se trata como «hay trabajos»: la app descarga los pendientes por la API con su token, los
imprime y los marca. El contenido del mensaje no se usa (`ws_listener.dart`, `connection_manager.dart`). Es el mismo
esquema que la app Electron.

## Consecuencias

- Un aviso perdido no pierde el ticket: sigue pendiente y sale en el siguiente pull (al conectar, sondeo o aviso).
- El estado real es `printed` en FacturaScripts; de ahí el cuidado con las confirmaciones.

El motivo de la elección no consta en git; las consecuencias se deducen del código.
