#!/usr/bin/env python3
"""Genera los iconos de todas las plataformas a partir de assets/icon/fsprinter.svg.

Uso: python3 tool/icons/generate.py   (necesita ImageMagick: orden «magick»)

Cada sistema pide algo distinto:
- iOS: cuadrado completo, sin transparencia; él redondea las esquinas.
- macOS: cuadrado redondeado con el margen de su plantilla (824 de 1024).
- Windows y Linux: cuadrado redondeado, con el dibujo más grande para que se
  distinga en tamaños pequeños.
- Android: dibujo y fondo por separado (icono adaptable). Recorta en círculo,
  así que el dibujo va dentro de la zona segura (66 de 108).
- Bandeja de macOS, icono temático y notificación de Android: silueta de un solo
  color; el sistema pone el color.
"""
import json
import pathlib
import re
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
SVG = (ROOT / 'assets/icon/fsprinter.svg').read_text(encoding='utf-8')
BACKGROUND = '#2970ca'
CENTER = (627, 640)  # centro del dibujo, no del lienzo
RENDER = 2048  # se dibuja grande y se reduce, para que los bordes salgan limpios


def drawing(mono=None):
    """Contenido del SVG maestro; con mono, su silueta en ese color."""
    body = re.search(r'<svg[^>]*>(.*)</svg>', SVG, re.S).group(1)
    if not mono:
        return body
    # Lo blanco se pinta y lo azul se vacía con una máscara.
    white = body.replace('#ffffff', 'white')
    for color in ('#174a8b', '#81b1e5', '#2970ca'):
        white = white.replace(color, 'black')
    return white


def canvas(side, radius=None, margin=0.0):
    """SVG cuadrado que muestra side unidades alrededor del centro del dibujo.

    Sin radius no lleva fondo. margin es el hueco transparente de cada lado,
    en proporción al lienzo.
    """
    total = side / (1 - 2 * margin)
    x, y = CENTER[0] - total / 2, CENTER[1] - total / 2
    fill = ''
    if radius is not None:
        fill = (f'<rect x="{x + total * margin}" y="{y + total * margin}" width="{side}" height="{side}" '
                f'rx="{side * radius}" fill="{BACKGROUND}"/>')
    return x, y, total, fill


def render(target, folder, side, radius=None, margin=0.0, mono=False):
    """Dibuja un maestro de RENDER píxeles y devuelve su ruta."""
    x, y, total, fill = canvas(side, radius, margin)
    head = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{RENDER}" height="{RENDER}" '
            f'viewBox="{x} {y} {total} {total}">')
    svg, png = folder / f'{target}.svg', folder / f'{target}.png'
    if not mono:
        svg.write_text(f'{head}{fill}{drawing()}</svg>', encoding='utf-8')
        magick('-background', 'none', svg, png)
        return png

    # La silueta es la luminancia de un dibujo en blanco y negro, usada como alfa.
    svg.write_text(f'{head}<rect x="{x}" y="{y}" width="{total}" height="{total}" fill="black"/>'
                   f'{drawing(mono=True)}</svg>', encoding='utf-8')
    gray = folder / f'{target}-gris.png'
    magick(svg, '-colorspace', 'Gray', '-alpha', 'off', gray)
    magick('-size', f'{RENDER}x{RENDER}', f'xc:{mono}', gray, '-alpha', 'off', '-compose', 'CopyOpacity', '-composite', png)
    return png


def magick(*args):
    """Ejecuta ImageMagick."""
    subprocess.run(['magick', *map(str, args)], check=True)


def png(master, size, target, opaque=False):
    """Reduce un maestro a size píxeles."""
    target = ROOT / target
    target.parent.mkdir(parents=True, exist_ok=True)
    flat = ['-background', BACKGROUND, '-alpha', 'remove', '-alpha', 'off'] if opaque else []
    magick(master, *flat, '-filter', 'Lanczos', '-resize', f'{size}x{size}', '-strip',
           f'PNG{24 if opaque else 32}:{target}')


def ico(master, sizes, target):
    """Icono de Windows con varios tamaños."""
    magick(master, '-filter', 'Lanczos', '-define', f'icon:auto-resize={",".join(map(str, sizes))}', ROOT / target)


def main():
    """Genera todos los iconos."""
    with tempfile.TemporaryDirectory() as name:
        tmp = pathlib.Path(name)

        ios = render('ios', tmp, 1200, radius=0)
        folder = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
        for image in json.loads((ROOT / folder / 'Contents.json').read_text())['images']:
            size = float(image['size'].split('x')[0]) * int(image['scale'][0])
            png(ios, round(size), f"{folder}/{image['filename']}", opaque=True)

        macos = render('macos', tmp, 1160, radius=0.225, margin=100 / 1024)
        for size in (16, 32, 64, 128, 256, 512, 1024):
            png(macos, size, f'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{size}.png')

        desktop = render('escritorio', tmp, 1060, radius=0.18)
        sizes = (256, 128, 64, 48, 40, 32, 24, 20, 16)
        ico(desktop, sizes, 'windows/runner/resources/app_icon.ico')
        ico(desktop, (64, 48, 32, 24, 20, 16), 'assets/tray/tray_icon.ico')
        png(desktop, 64, 'assets/tray/tray_icon_color.png')
        png(desktop, 512, 'packaging/linux/fsprinter.png')
        png(render('bandeja', tmp, 930, mono='black'), 64, 'assets/tray/tray_icon.png')

        adaptive = 1800
        front = render('android', tmp, adaptive)
        themed = render('android-tema', tmp, adaptive, mono='black')
        notice = render('android-aviso', tmp, 930, mono='white')
        for density, factor in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)):
            res = 'android/app/src/main/res'
            png(desktop, round(48 * factor), f'{res}/mipmap-{density}/ic_launcher.png')
            png(front, round(108 * factor), f'{res}/mipmap-{density}/ic_launcher_foreground.png')
            png(themed, round(108 * factor), f'{res}/mipmap-{density}/ic_launcher_monochrome.png')
            png(notice, round(24 * factor), f'{res}/drawable-{density}/ic_notification.png')


if __name__ == '__main__':
    main()
