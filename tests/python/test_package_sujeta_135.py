# -*- coding: utf-8 -*-
"""1.35, J4 (revisores del cierre de la 1.34): delphi_package arma el zip junto a su destino FUERA del cerrojo -
lo que tarda el empaquetado -, y entre la pregunta a la puerta y abrir el intermedio otra llamada podia cambiar la
carpeta del destino (la carrera estrecha). Ahora la pregunta y la apertura van de un golpe bajo el cerrojo de
escritura; abierto, el intermedio SUJETA su carpeta mientras se empaqueta (medido el 16-dic-2026 en NTFS y en el
NAS: renombrarla o renombrar la de encima 5, borrarla 145, cambiarla por una union 5).

La carrera misma dura microsegundos y no se reproduce por tiempo (NOTA): esta bateria guarda lo que la hace segura.
  S1 package de una carpeta grande; con el intermedio ya abierto, la carpeta de salida no se puede renombrar
     DESDE FUERA del servidor (os.rename: el juez es Windows). S1 se lanza cuando el intermedio EXISTE: si un
     cambio lo abriese tarde, S1 no lo veria a tiempo y lo diria con una NOTA, no en rojo (R1c#8 de la 1.35)
  S1b ...y por el servidor, delphi_move la niega con SYS-043 (la operacion larga en curso, Lsp.EnCurso): otra
     barrera, la del registro de la 1.29.1 (revisor de baterias de la 1.35: S1 era verde POR ESTA, no por la de
     Windows)
  S2 el paquete sale entero (testzip y sus FICHEROS entradas), en su sitio, sin intermedios en ninguna parte
  S3 el control: sin empaquetar, la carpeta de salida se mueve
  S4 una union (mc.junction, comprobada) de la carpeta de salida a una victima FUERA de las raices: package la
     niega (DENIED) y la victima sale intacta, sin intermedio

Margenes de tiempo: S1 se lanza cuando el intermedio EXISTE (no tras una espera fija); si el empaquetado acaba
antes de verlo, no se mide S1 y lo dice (NOTA), no da un verde falso. Sube FICHEROS si salta.

Uso:  python tests/python/test_package_sujeta_135.py [ruta-al-exe]
"""
import atexit
import glob
import os
import sys
import threading
import time
import zipfile
import mcp_cliente as mc
from mcp_cliente import check

FICHEROS = 3000          # el empaquetado tiene que durar segundos
TAM = 40 * 1024          # bytes por fichero (poco comprimibles)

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
    print('NOTA: la pregunta a la puerta BAJO el cerrojo (J4) no se mide: la ventana que cierra son microsegundos '
          'y no se reproduce por tiempo; aqui se mide lo que la hace segura (S1) y lo de alrededor')
    res = {}

    def empaqueta():
        t0 = time.time()
        res['pkg'] = cli.call('delphi_package', {'dir': os.path.join(JAIL, 'src'), 'outfile': ZIP}, t=600)
        res['dura'] = time.time() - t0

    hilo = threading.Thread(target=empaqueta)
    hilo.start()
    # S1 se lanza cuando el intermedio EXISTE: lo que se mide es que, abierto, sujeta su carpeta
    visto = False
    limite = time.time() + 60
    while hilo.is_alive() and time.time() < limite:
        if intermedios(SALIDA):
            visto = True
            break
        time.sleep(0.05)
    ida = os.path.join(JAIL, 'salida_ida')
    renombrada, error_rename, mov = False, None, ''
    if visto and hilo.is_alive():
        try:
            os.rename(SALIDA, ida)  # el juez: Windows, sin pasar por el servidor
            renombrada = True
        except OSError as e:
            error_rename = e
        if renombrada:
            os.rename(ida, SALIDA)  # deshace, para no estropear el resto
        mov = cli.call('delphi_move', {'path': SALIDA, 'dest': ida}, t=600)
    seguia = hilo.is_alive()
    hilo.join()
    pkg = res['pkg']
    if not visto or not seguia:
        print('NOTA: S1 no se mide: el empaquetado acabo en %.1f s antes de medir con el intermedio abierto '
              '(visto=%s; sube FICHEROS)' % (res['dura'], visto))
    else:
        check('S1 con el intermedio abierto, Windows no deja renombrar la carpeta de salida (la sujeta)',
              not renombrada and isinstance(error_rename, PermissionError), (renombrada, repr(error_rename)))
        check('S1b ...y por el servidor, delphi_move la niega con SYS-043 (la operacion larga en curso)',
              mc.abre(mov, 'SR_SYS_OPERACION_EN_CURSO_FMT') and os.path.isdir(SALIDA) and not os.path.isdir(ida),
              mov[:400])
    entradas, roto = -1, 'sin zip'
    if os.path.isfile(ZIP):
        with zipfile.ZipFile(ZIP) as z:
            roto = z.testzip()
            entradas = len(z.namelist())
    check('S2 el paquete sale entero en su sitio (testzip, sus %d entradas), sin intermedios en ninguna parte'
          % FICHEROS,
          not mc.fallo(pkg) and roto is None and entradas == FICHEROS and not intermedios(JAIL)
          and not intermedios(FUERA), (pkg[:300], roto, entradas, intermedios(JAIL), intermedios(FUERA)))
    mov = cli.call('delphi_move', {'path': SALIDA, 'dest': os.path.join(JAIL, 'salida_ida')}, t=600)
    check('S3 el control: sin empaquetar, la carpeta de salida se mueve',
          not mc.fallo(mov) and os.path.isdir(os.path.join(JAIL, 'salida_ida')), mov[:400])
    # S4: la salida es una union a una victima fuera de las raices (S3 la movio: el nombre esta libre)
    plantada = mc.junction(SALIDA, VICTIMA)
    pkg = cli.call('delphi_package', {'dir': os.path.join(JAIL, 'src'), 'outfile': ZIP}, t=600)
    check('S4 una union de la salida a una victima fuera: negado (DENIED), la victima intacta y sin intermedio',
          # DENIED y no cualquier negativa: un NOT_FOUND (una carpeta que falta) tambien es mc.rechazado, y la
          # comprobacion pasaba por el motivo equivocado (R1c#8 de la 1.35)
          plantada and mc.resultado(pkg) == 'DENIED' and os.listdir(VICTIMA) == ['dato.txt'] and
          open(os.path.join(VICTIMA, 'dato.txt')).read() == 'no se toca',
          (plantada, pkg[:400], os.listdir(VICTIMA)))
    if plantada:
        os.rmdir(SALIDA)  # quita la union, nunca lo de detras
finally:
    proc.kill()
mc.fin('package: la carpeta de salida sujeta (J4 de la 1.35)')
