"""Prueba de humo de la app de escritorio ya instalada.

Uso: python smoke.py <ejecutable> <cola de impresión del sistema> <captura.png> [--electron]

Simula una instalación de FacturaScripts (API del plugin Tickets) y dos
impresoras RAW, escribe la configuración de la app, la abre y comprueba que cada
ticket se imprime una sola vez, con los bytes correctos, y queda confirmado:

- Vínculo «red»: impresora de red en 127.0.0.1:9100.
- Vínculo «sistema»: la cola indicada, que debe reenviar a 127.0.0.1:9101.

Con --electron solo hay un vínculo, el de la cola, y se escribe la configuración de
la app antigua: comprueba que al actualizar se importa y se sigue imprimiendo.

También comprueba que el aviso por el relay imprime sin esperar al sondeo. Solo
usa la biblioteca estándar.
"""
import base64
import hashlib
import json
import os
import pathlib
import secrets
import shutil
import socketserver
import subprocess
import sys
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

RELAY = 'https://ai.factura.city/fsprinter/'
API_PORT = 8124
ELECTRON = '--electron' in sys.argv
LINKS = [('red', 77, 9100), ('sistema', 78, 9101)][1 if ELECTRON else 0:]

keys = {printer: secrets.token_hex(10) for _, printer, _ in LINKS}
tickets = {}
printed = {port: [] for _, _, port in LINKS}


class Api(BaseHTTPRequestHandler):
    """API REST del plugin Tickets, con lo mínimo que usa la app."""

    def reply(self, data, status=200):
        """Responde con JSON."""
        body = json.dumps(data).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        """Listados de impresoras y de tickets pendientes, paginados."""
        url = urlparse(self.path)
        query = {name: values[0] for name, values in parse_qs(url.query).items()}
        if url.path.endswith('/ticketprinteres'):
            rows = [{'id': printer, 'apikey': key} for printer, key in keys.items()]
        else:
            rows = [
                ticket for ticket in tickets.values()
                if not ticket['printed'] and str(ticket['idprinter']) == query['filter[idprinter]']
            ]
        offset = int(query.get('offset', 0))
        self.reply(rows[offset:offset + int(query.get('limit', 50))])

    def do_PUT(self):
        """Confirmación de un ticket o aviso de actividad."""
        self.rfile.read(int(self.headers.get('Content-Length') or 0))
        if '/ticketes/' in self.path:
            tickets[int(self.path.rsplit('/', 1)[1])]['printed'] = True
        self.reply({})

    def log_message(self, *args):
        """Sin registro por petición."""


class RawPrinter(socketserver.BaseRequestHandler):
    """Impresora RAW: guarda lo que recibe en cada conexión."""

    def handle(self):
        """Lee hasta que el cliente cierra."""
        data = b''
        while chunk := self.request.recv(4096):
            data += chunk
        if data:
            printed[self.server.server_address[1]].append(data)


class PrinterServer(socketserver.ThreadingTCPServer):
    """Servidor de una impresora RAW."""

    allow_reuse_address = True
    daemon_threads = True


def add_ticket(printer):
    """Crea un ticket con bytes que se estropearían si se trataran como texto."""
    ticket = len(tickets) + 1
    body = f'TICKET-{ticket}\n'.encode() + bytes([0x1D, 0x56, 0x00, 0x80, 0xFF, 0x0A])
    tickets[ticket] = {
        'id': ticket, 'idprinter': printer, 'printed': False, 'appversion': 1,
        'base64': True, 'body': base64.b64encode(body).decode(),
    }
    return ticket, body


def config_file():
    """Archivo de configuración de la app en este sistema."""
    if sys.platform == 'win32':
        folder = pathlib.Path(os.environ['APPDATA'], 'FacturaScripts', 'fsprinter')
    else:
        folder = pathlib.Path.home() / '.local/share/com.facturascripts.fsprinter'
    folder.mkdir(parents=True, exist_ok=True)
    return folder / 'shared_preferences.json'


def write_config(queue):
    """Guarda los dos vínculos como lo haría la app."""
    addresses = {
        'red': {'type': 'network', 'address': '127.0.0.1', 'port': 9100, 'label': 'Red'},
        'sistema': {'type': 'spooler', 'address': queue, 'port': 9100, 'label': queue},
    }
    config = {'links': json.dumps([
        {
            'id': name, 'name': name, 'apiUrl': f'http://127.0.0.1:{API_PORT}', 'printer': addresses[name],
            'lineLen': 48, 'pollingSeconds': 0, 'sendInit': True, 'enabled': True,
        } for name, _, _ in LINKS
    ])}
    for name, printer, _ in LINKS:
        config[f'apikey_{name}'] = keys[printer]
    config_file().write_text(json.dumps(config), encoding='utf-8')


def write_electron_config(queue):
    """Guarda la configuración como la app antigua y quita la de la nueva."""
    config_file().unlink(missing_ok=True)
    base = pathlib.Path(os.environ['APPDATA']) if sys.platform == 'win32' else pathlib.Path.home() / '.config'
    folder = base / 'fsprinter'
    folder.mkdir(parents=True, exist_ok=True)
    (folder / 'settings.json').write_text(json.dumps({
        'printer': {'name': queue, 'len': '42'},
        'api': {'url': f'http://127.0.0.1:{API_PORT}', 'key': keys[78]},
        'poll': {'interval': 0},
    }), encoding='utf-8')


def notify(printer):
    """Avisa por el relay, como hace el plugin. En URLs locales el canal lleva la API key."""
    channel = hashlib.md5(f'http://127.0.0.1:{API_PORT}:{keys[printer]}'.encode()).hexdigest()
    request = urllib.request.Request(
        f'{RELAY}{channel}/print', data=b'{"action":"print"}',
        headers={'Content-Type': 'application/json', 'User-Agent': 'fsprinter-smoke'})
    urllib.request.urlopen(request, timeout=15).read()


def wait_printed(expected, seconds):
    """Espera a que cada impresora reciba lo esperado y los tickets se confirmen."""
    deadline = time.time() + seconds
    while time.time() < deadline:
        if all(len(printed[port]) >= len(jobs) for port, jobs in expected.items()) \
                and all(ticket['printed'] for ticket in tickets.values()):
            break
        time.sleep(0.5)
    time.sleep(4)  # margen para que apareciese un duplicado
    for port, jobs in expected.items():
        assert printed[port] == jobs, f'puerto {port}: recibido {printed[port]!r}, esperado {jobs!r}'
    assert all(ticket['printed'] for ticket in tickets.values()), 'hay tickets sin confirmar'


def screenshot(path):
    """Captura la pantalla completa."""
    if sys.platform == 'win32':
        script = (
            'Add-Type -AssemblyName System.Windows.Forms,System.Drawing;'
            '$b=[Windows.Forms.Screen]::PrimaryScreen.Bounds;'
            '$i=New-Object Drawing.Bitmap $b.Width,$b.Height;'
            '[Drawing.Graphics]::FromImage($i).CopyFromScreen(0,0,0,0,$i.Size);'
            f"$i.Save('{path}')")
        subprocess.run(['powershell', '-NoProfile', '-Command', script], check=False)
    elif shutil.which('import'):
        subprocess.run(['import', '-window', 'root', path], check=False)


def main():
    """Ejecuta la prueba completa."""
    executable, queue, capture = sys.argv[1:4]
    for _, _, port in LINKS:
        threading.Thread(target=PrinterServer(('127.0.0.1', port), RawPrinter).serve_forever, daemon=True).start()
    threading.Thread(target=ThreadingHTTPServer(('127.0.0.1', API_PORT), Api).serve_forever, daemon=True).start()

    (write_electron_config if ELECTRON else write_config)(queue)
    expected = {port: [] for _, _, port in LINKS}
    for _, printer, port in LINKS:
        expected[port].append(b'\x1b@' + add_ticket(printer)[1])

    app = subprocess.Popen([executable])
    try:
        wait_printed(expected, 60)
        print('Pendientes al abrir: impresos una vez y confirmados')

        for _, printer, port in LINKS:
            expected[port].append(b'\x1b@' + add_ticket(printer)[1])
            notify(printer)
        wait_printed(expected, 20)
        print('Aviso por el relay: impresos una vez y confirmados')

        assert app.poll() is None, f'la app se ha cerrado con código {app.returncode}'
    finally:
        screenshot(capture)
        app.kill()


if __name__ == '__main__':
    main()
