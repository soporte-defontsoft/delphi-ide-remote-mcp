# -*- coding: utf-8 -*-
"""J1 de los revisores de la 1.33: la copia del dia pregunta por su destino ENTERO, no solo por su carpeta.

BackupFile (Lsp.Papelera) preguntaba a la puerta de escribir por la carpeta del dia y copiaba por el NOMBRE del
fichero; TrashPathFor preguntaba por las dos. Medido el 10-dic-2026 (sonda en el scratchpad): CopyFileW sin
sobrescribir NO sigue un enlace colgante (error 80, la victima no se crea): el agujero que proponia el revisor no
existe. Pero un enlace en el sitio de la copia hacia un fichero de fuera que SI existe daba "ya existia" y la edicion
seguia sin copia de seguridad. Ahora las dos preguntan por DestinoDePapeleraDenegado: su carpeta y el mismo, por la
ruta real.

  E1 un enlace en el sitio de la copia del dia hacia un fichero de FUERA que existe: la edicion se niega, el fuente
     y la victima quedan como estaban (ROJO contra el build de las 14:12: "ya existia" y editaba sin copia)
  E2 el mismo enlace colgante (su destino no existe): se niega igual y la victima no se crea
  C1 control: sin enlace, la edicion se hace y deja su copia del dia

Uso:  python tests/python/test_papelera_enlace_133.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('papelera_enlace_133')
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
os.makedirs(JAIL)
os.makedirs(FUERA)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='papelera-enlace', t=120)
U = os.path.join(JAIL, 'U133.pas')
DIA = os.path.join(JAIL, mc.PAPELERA, mc.dia_de_papelera())
COPIA = os.path.join(DIA, 'U133.pas')
VICTIMA = os.path.join(FUERA, 'x.txt')
FUENTE = b'unit U133;\r\ninterface\r\nconst A = 1;\r\nimplementation\r\nend.\r\n'


def edita():
    return s.call('delphi_edit', {'path': U, 'old': 'const A = 1;', 'new': 'const A = 2;'})


try:
    # E1: el enlace hacia un fichero de fuera que existe
    open(U, 'wb').write(FUENTE)
    open(VICTIMA, 'wb').write(b'de otro\r\n')
    os.makedirs(DIA)
    os.symlink(VICTIMA, COPIA)
    check('E1 fixture: el enlace de la copia del dia apunta a la victima', os.path.islink(COPIA), COPIA)
    r = edita()
    check('E1 enlace a un fichero de fuera en el sitio de la copia: se niega, fuente y victima como estaban '
          '(ROJO contra el build de las 14:12)',
          mc.abre(r, 'SR_JAIL_LINK_FMT') and open(U, 'rb').read() == FUENTE and open(VICTIMA, 'rb').read() == b'de otro\r\n',
          r[:400])

    # E2: colgante (cada caso desde el mismo fuente: contra un build sin el arreglo, E1 lo cambia)
    open(U, 'wb').write(FUENTE)
    os.remove(COPIA)
    os.remove(VICTIMA)
    os.symlink(VICTIMA, COPIA)
    r = edita()
    check('E2 el mismo enlace colgante: se niega y la victima no se crea',
          mc.abre(r, 'SR_JAIL_LINK_FMT') and open(U, 'rb').read() == FUENTE and not os.path.exists(VICTIMA), r[:400])
    os.remove(COPIA)

    # C1: sin enlace
    open(U, 'wb').write(FUENTE)
    r = edita()
    check('C1 control: sin enlace, la edicion se hace y deja su copia del dia',
          not mc.fallo(r) and b'const A = 2;' in open(U, 'rb').read() and os.path.isfile(COPIA) and
          open(COPIA, 'rb').read() == FUENTE, r[:400])
finally:
    s.cierra()
    if os.path.islink(COPIA):
        os.remove(COPIA)

check('fin: nada creado fuera salvo lo de la bateria', os.listdir(FUERA) == [], os.listdir(FUERA))
mc.borra(BASE)
mc.fin('la copia del dia pregunta por su destino entero (J1, 1.33)')
