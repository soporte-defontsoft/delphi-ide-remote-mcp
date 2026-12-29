# -*- coding: utf-8 -*-
r"""Z6#7 de las revisiones de la 1.35 (W3f): el tope de 8 MB de delphi_search lo saltaba un enlace
simbolico de FICHERO. El tope se media con TFile.GetSize, que da el tamano del propio enlace (0), y
la lectura sigue el enlace: un .pas de 15 MB nombrado directamente se salta (SEARCH-006), y por
sub\enlace.pas se leia ENTERO (medido el 17-dic con sonda_z6_7.py: acierto en la linea 400.001).
Ahora el tope mide lo que se LEE (Lsp.ShaCache.HuellaDeFichero con ehDetras, EL lector del tamano:
lo de detras del enlace); el presupuesto de los forms que van al renderizador tenia la misma forma y
usa lo mismo.

  T1 control: el .pas de ~15 MB en la carpeta se salta y se dice (SEARCH-006), como siempre.
  T2 el enlace a el, en una subcarpeta: tambien se salta y se dice; la aguja NO sale.
     ROJA contra el build sin el arreglo: la aguja sale por sub\enlace.pas (leido entero).
  T3 control: un enlace a un fichero pequeno se lee como siempre (su aguja sale).

Un enlace simbolico de fichero pide el modo desarrollador o el privilegio: sin el, la bateria lo dice
y no mide.

Uso:  python tests/python/test_tope_enlace_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: W3f, el tope de delphi_search y un enlace de fichero'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('tope-enlace-135')
JAIL = os.path.join(BASE, 'jail')
SUB = os.path.join(JAIL, 'sub')
os.makedirs(SUB)

GRANDE = os.path.join(JAIL, 'grande.pas')
with open(GRANDE, 'w') as f:
    for i in range(400000):
        f.write('// relleno %08d ...................\n' % i)
    f.write('// AGUJA_GRANDE\n')
PEQUENO = os.path.join(JAIL, 'pequeno.txt')
with open(PEQUENO, 'w') as f:
    f.write('// AGUJA_PEQUENA\n')
try:
    os.symlink(GRANDE, os.path.join(SUB, 'enlace.pas'))
    os.symlink(PEQUENO, os.path.join(SUB, 'enlace_pequeno.pas'))
except OSError as e:
    print('NOTA: esta cuenta no puede crear enlaces simbolicos de fichero (%s): no se mide' % e)
    mc.borra(BASE)
    mc.fin(TITULO, sin_checks='sin enlaces simbolicos de fichero no hay tope que saltar')
    raise SystemExit(0)
assert os.path.getsize(GRANDE) > 8 * 1024 * 1024, os.path.getsize(GRANDE)

EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='tope', t=300)
try:
    r = srv.call('delphi_search', {'root': JAIL, 'query': 'AGUJA_GRANDE'}, t=300)
    j = mc.como_json(r)
    nota = j.get('bigFilesNote', '')
    check('T1 control: el .pas de ~15 MB se salta y se dice (SEARCH-006)',
          mc.es(nota, 'SN_SEARCH_GRANDES_FMT') and 'grande.pas' in nota, r[:400])
    check('T2 el enlace a el tambien se salta y se dice: la aguja NO sale (antes, leido entero)',
          j.get('total') == 0 and 'enlace.pas' in nota, r[:400])
    r = srv.call('delphi_search', {'root': JAIL, 'query': 'AGUJA_PEQUENA'}, t=300)
    j = mc.como_json(r)
    check('T3 control: un enlace a un fichero pequeno se lee como siempre (su aguja sale)',
          j.get('total') == 1 and 'enlace_pequeno.pas' in r, r[:400])
finally:
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
