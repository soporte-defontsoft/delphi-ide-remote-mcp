# -*- coding: utf-8 -*-
"""1.35, J4 (revisores del cierre de la 1.34): delphi_package arma el zip junto a su destino FUERA del cerrojo -
lo que tarda el empaquetado -, y entre la pregunta a la puerta y abrir el intermedio otra llamada podia cambiar la
carpeta del destino (la carrera estrecha). Ahora la pregunta y la apertura van de un golpe bajo el cerrojo de
escritura; abierto, el intermedio SUJETA su carpeta mientras se empaqueta (medido el 16-dic-2026 en NTFS y en el
NAS: renombrarla o renombrar la de encima 5, borrarla 145, cambiarla por una union 5).

La carrera misma dura microsegundos y no se reproduce por tiempo: esta bateria guarda lo que la hace segura.
  S1 package de una carpeta grande; a medio empaquetar, delphi_move de la carpeta de salida: se niega (el
     intermedio abierto la sujeta; si un cambio abriese el intermedio tarde, esto se pondria rojo)
  S2 el paquete sale entero, en su sitio, sin intermedios en ninguna parte
  S3 el control: sin empaquetar, la carpeta de salida se mueve
  S4 una union de la carpeta de salida a una victima FUERA de las raices: package la niega y la victima sale
     intacta, sin intermedio

Margenes de tiempo: si el empaquetado acaba antes de que llegue el move, la bateria no mide S1 y lo dice (NOTA),
no da un verde falso. Sube FICHEROS si salta.

Uso:  python tests/test_package_sujeta_135.py [ruta-al-exe]
"""
import atexit
import glob
import os
import subprocess
import sys
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

FICHEROS = 3000          # el empaquetado tiene que durar segundos
TAM = 40 * 1024          # bytes por fichero (poco comprimibles)
ESPERA_MOVE = 1.0        # el move llega con el empaquetado en marcha

TOKEN = 'sujeta-135'
WORK = mc.carpeta('package_sujeta_135')
atexit.register(mc.borra, WORK)
EXE = mc.copia_exe(WORK, src=sys.argv[1] if len(sys.argv) > 1 else None)
JAIL = os.path.join(WORK, 'jaula')
FUERA = os.path.join(WORK, 'fuera')
VICTIMA = os.path.join(FUERA, 'victima')
os.makedirs(os.path.join(JAIL, 'src'))
os.makedirs(os.path.join(JAIL, 'salida'))
os.makedirs(VICTIMA)
open(os.path.join(VICTIMA, 'dato.txt'), 'w').write('no se toca')
with open(os.path.join(WORK, 'settings.ini'), 'w') as f:
    f.write('[Workspace.Bateria]\nToken=%s\nRoots=%s\n' % (TOKEN, JAIL))
for i in range(FICHEROS):
    with open(os.path.join(JAIL, 'src', 'f%05d.bin' % i), 'wb') as f:
        f.write(os.urandom(TAM))


def intermedios(carpeta):
    return [p for p in glob.glob(os.path.join(carpeta, '**', '.*'), recursive=True)
            if p.endswith(mc.TEMPORAL_SUSTITUCION_EXT)]


PORT = mc.puerto_libre()
proc = mc.lanza_http(EXE, PORT, mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1'}))
cli = mc.Http(PORT, TOKEN, t=600)
SALIDA = os.path.join(JAIL, 'salida')
ZIP = os.path.join(SALIDA, 'P.zip')
try:
    res = {}

    def empaqueta():
        t0 = time.time()
        res['pkg'] = cli.call('delphi_package', {'dir': os.path.join(JAIL, 'src'), 'outfile': ZIP}, t=600)
        res['dura'] = time.time() - t0

    hilo = threading.Thread(target=empaqueta)
    hilo.start()
    time.sleep(ESPERA_MOVE)
    en_marcha = hilo.is_alive()
    mov = cli.call('delphi_move', {'path': SALIDA, 'dest': os.path.join(JAIL, 'salida_ida')}, t=600)
    hilo.join()
    pkg = res['pkg']
    if not en_marcha:
        print('NOTA: S1 no se mide: el empaquetado acabo en %.1f s, antes del move (sube FICHEROS)' % res['dura'])
    else:
        check('S1 a medio empaquetar, la carpeta de salida no se mueve (la sujeta el empaquetado)',
              mc.fallo(mov) and os.path.isdir(SALIDA) and not os.path.isdir(os.path.join(JAIL, 'salida_ida')),
              (mov[:400], res['dura']))
    check('S2 el paquete sale entero en su sitio, sin intermedios en ninguna parte',
          not mc.fallo(pkg) and os.path.isfile(ZIP) and not intermedios(JAIL) and not intermedios(FUERA),
          (pkg[:400], intermedios(JAIL), intermedios(FUERA)))
    mov = cli.call('delphi_move', {'path': SALIDA, 'dest': os.path.join(JAIL, 'salida_ida')}, t=600)
    check('S3 el control: sin empaquetar, la carpeta de salida se mueve',
          not mc.fallo(mov) and os.path.isdir(os.path.join(JAIL, 'salida_ida')), mov[:400])
    # S4: la salida es una union a una victima fuera de las raices
    subprocess.run(['cmd', '/c', 'mklink', '/J', SALIDA, VICTIMA], capture_output=True)
    pkg = cli.call('delphi_package', {'dir': os.path.join(JAIL, 'src'), 'outfile': ZIP}, t=600)
    check('S4 una union de la salida a una victima fuera: negado, la victima intacta y sin intermedio',
          mc.fallo(pkg) and os.listdir(VICTIMA) == ['dato.txt'] and
          open(os.path.join(VICTIMA, 'dato.txt')).read() == 'no se toca', (pkg[:400], os.listdir(VICTIMA)))
    os.rmdir(SALIDA)  # quita la union, nunca lo de detras
finally:
    proc.kill()
mc.fin('package: la carpeta de salida sujeta (J4 de la 1.35)')
