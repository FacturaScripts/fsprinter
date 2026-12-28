# Transportes por plataforma

Cada transporte es un `PrinterDriver` que recibe bytes y no los interpreta (`lib/printing/`).

| Transporte | Windows | macOS | Linux | Android | iOS | Archivo |
|---|---|---|---|---|---|---|
| Red TCP (9100) | sí | sí | sí | sí | sí | `network_printer_driver.dart` |
| Compartida por un Mac o Linux (IPP) | sí | sí | sí | sí | sí | `shared_printer_driver.dart`, `ipp_client.dart` |
| Sistema (spooler) | winspool | `lp -o raw` | `lp -o raw` | no | no | `spooler_windows_driver.dart`, `spooler_unix_driver.dart` |
| Bluetooth | por el sistema | BLE | por el sistema | clásico | BLE | `bluetooth_driver.dart` |
| USB directo | por el sistema | por el sistema | por el sistema | sí | no | `usb_android_driver.dart` |

- **Red**: el asistente busca en la subred /24 (`local_network_scanner.dart`) los equipos con el puerto 9100 o el 631
  abiertos. Solo abre y cierra la conexión: preguntar el modelo imprimiría basura en las que no hablan ESC/POS.
- **Compartida**: ver [0010](Decisiones/0010-impresoras-compartidas-por-ipp.md).
- **Windows**: FFI contra `winspool.drv` con tipo de dato `RAW`; sustituye al `RawPrint.exe` de Electron.
- **CUPS**: fichero temporal por trabajo. Antes de enviar se mira `lpstat -p`; con la cola desactivada `lp` acepta el
  trabajo sin error y no imprime.
- **Bluetooth**: el plugin mantiene una sola conexión global; se conecta en cada trabajo, de uno en uno, y escribe en bloques de 512
  bytes. En iOS y macOS (BLE) el plugin da la conexión por hecha antes de descubrir por dónde escribir: el primer
  bloque se reintenta durante 5 s. No ve impresoras de Bluetooth clásico. El plugin admite Windows, pero no se ha
  activado: su conexión da por buenos los fallos.
- **USB**: la impresora se identifica como `vid:pid`, estable al reconectar. Usa `packages/usb_serial`
  ([0004](Decisiones/0004-usb-serial-vendorizado.md)).
- **Ticket de prueba** (`test_ticket.dart`): cabecera, Code128, QR y corte parcial. No pasa por la cola.

## Al cambiarlo

Un transporte nuevo se añade a `PrinterType`, `driverFor`, `availableTransports`, `discoverPrinters` y al asistente.
Los drivers de Windows, Bluetooth y USB no tienen tests: solo se prueban con hardware.
