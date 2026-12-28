# Tests

`flutter analyze` y `flutter test`. A 28/12/2026 pasan los 119 tests y el análisis no da avisos (Flutter 3.44.9).

## Qué cubren (`test/`)

| Área | Archivos |
|---|---|
| Canal y API | `channel_calculator_test`, `fs_api_client_test`, `ticket_job_test` |
| Cola y conexiones | `print_queue_test`, `isolate_lock_test`, `connection_manager_test`, `ws_listener_test`, `reconnect_watcher_test` |
| Persistencia | `settings_repository_test`, `key_value_secret_store_test`, `app_settings_test`, `electron_migration_test` |
| Impresión | `network_printer_driver_test`, `bluetooth_driver_test`, `spooler_unix_driver_test`, `shared_printer_driver_test`, `local_network_scanner_test`, `test_ticket_test` |
| Versiones | `app_version_test` (coincide con `pubspec.yaml`), `update_service_test` |
| Interfaz | `widget_test` (en inglés, con almacenes en memoria) |

Sin tests: drivers de Windows, Bluetooth y USB, bandeja, servicio de Android, push, pull headless, registro de
conexiones y `UpdateNotifier`.

## Sin impresora

Un vínculo de red a `127.0.0.1:9100` con `nc -l 9100` escuchando permite ver los bytes.
