#!/bin/sh
# Al actualizar desde la app antigua (1.x, hecha con Electron), su desinstalador
# se ejecuta después de copiar esta y puede borrar /usr/bin/fsprinter. Se repone.
if [ ! -e /usr/bin/fsprinter ]; then
  ln -sf /opt/FSPrinter/fsprinter /usr/bin/fsprinter
fi
