# 0003. API keys en `shared_preferences` en escritorio

- Fecha: 2026-07-03
- Commits: `4613730`
- Estado: vigente

## Contexto

En macOS el llavero exige firmar con un certificado de desarrollo: con firma ad-hoc `flutter_secure_storage` falla
con `errSecMissingEntitlement` (-34018).

## Decisión

En Windows, macOS y Linux las API keys se guardan con el resto de la configuración (`KeyValueSecretStore`); en móvil,
en el llavero del sistema (`secretStoreProvider` en `providers.dart`, `stores.dart`).

## Consecuencias

En escritorio solo las protegen los permisos del usuario del sistema. `headless_pull.dart` usa siempre el llavero:
es válido porque solo se ejecuta en móvil. Cambiar de almacén exige migrar las claves guardadas.
