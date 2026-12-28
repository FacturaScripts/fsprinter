# Iconos

## Cómo es hoy

- **Originales** (`assets/icon/originales/`): las dos imágenes generadas con ChatGPT y elegidas por Daniel Fernández el
  28/12/2026, con fondo y transparente. Se guardan como referencia; ningún icono sale de ellas directamente.
- **Maestro** (`assets/icon/fsprinter.svg`): el mismo dibujo en vectorial. El original traía manchas en los fondos y el
  símbolo de FacturaScripts algo distinto; en el maestro es el oficial, con sus colores (`#2970CA` y `#81B1E5`).
- **Generador** (`python3 tool/icons/generate.py`, necesita ImageMagick): crea todos los tamaños. No se editan a mano.

| Plataforma | Qué se genera |
|---|---|
| iOS | Cuadrado completo sin transparencia; el sistema redondea |
| macOS | Cuadrado redondeado con el margen de su plantilla |
| Windows | `app_icon.ico` (16 a 256), usado también por el instalador |
| Linux | `packaging/linux/fsprinter.png` |
| Android | Icono adaptable (fondo, dibujo y silueta temática), icono clásico y silueta de la notificación |
| Bandeja | Color en Windows y Linux; silueta en macOS, que la pinta según la barra de menús |

## Al cambiarlo

Edita el maestro, ejecuta el generador y revisa el resultado a 16 y 32 píxeles. El manual de marca prohíbe deformar o
recolorear el símbolo. Los `assets/icon/` no se incluyen en la app.
