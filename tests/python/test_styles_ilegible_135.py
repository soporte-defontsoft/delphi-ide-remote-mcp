# -*- coding: utf-8 -*-
r"""Z3b#8 de las revisiones de la 1.35 (W3e): un .style que otro proceso tiene cogido (abierto sin
compartir) tumbaba `delphi_styles lint` de la carpeta ENTERO con SYS-027, y se perdia lo de todos los
demas (medido el 17-dic con sonda_z3b8b.py). El TStyleDoc de cada fichero se creaba fuera de su try.
Ahora el que no se deja leer sale en "unreadable" con el error de su lector (STYLE-081), las pasadas
siguientes miran solo los legibles y clean es false: no se sabe si el ilegible esta limpio.

  S1 lint de la carpeta con b.style cogido sin compartir: contesta (no SYS-027), con el de a.style.
     ROJA contra el build sin el arreglo: SYS-027, nada de a.style.
  S2 ...b.style en "unreadable", con su error, y la nota STYLE-081.
  S3 ...clean es false (no se sabe si b.style esta limpio).
  S4 control: soltado b.style, el mismo lint sale limpio y sin "unreadable".

Uso:  python tests/python/test_styles_ilegible_135.py [ruta-a-DelphiLspMcp.exe]
"""
import ctypes
import os
import sys
from ctypes import wintypes as w
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: W3e, un .style ilegible no tumba el lint de la carpeta'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('styles-ilegible-135')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
ESTILO = "object TStyleContainer\r\n  object TLayout\r\n    StyleName = '%s'\r\n    Align = Client\r\n  end\r\nend\r\n"
for nombre, estilo in (('a.style', 'uno'), ('b.style', 'dos')):
    with open(os.path.join(JAIL, nombre), 'w', newline='') as f:
        f.write(ESTILO % estilo)

k32 = ctypes.WinDLL('kernel32', use_last_error=True)
k32.CreateFileW.restype = w.HANDLE
k32.CreateFileW.argtypes = [w.LPCWSTR, w.DWORD, w.DWORD, ctypes.c_void_p, w.DWORD, w.DWORD, w.HANDLE]
k32.CloseHandle.argtypes = [w.HANDLE]
INVALIDO = w.HANDLE(-1).value

EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src, con_conversor=True)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='stilo', t=300)
cogido = None
try:
    # GENERIC_READ sin compartir (ShareMode 0): nadie mas lo abre mientras dure
    cogido = k32.CreateFileW(os.path.join(JAIL, 'b.style'), 0x80000000, 0, None, 3, 0x80, None)
    assert cogido not in (None, INVALIDO), 'no se pudo coger b.style'
    r = srv.call('delphi_styles', {'command': 'lint', 'path': JAIL}, t=300)
    j = mc.como_json(r)
    check('S1 lint de la carpeta con b.style cogido: contesta (no SYS-027), y con lo de a.style',
          not mc.fallo(r) and j.get('styleNames') == 1, r[:400])
    ile = j.get('unreadable') or []
    check('S2 ...b.style en "unreadable" con su error, y la nota STYLE-081',
          len(ile) == 1 and ile[0].get('file') == 'b.style' and bool(ile[0].get('error'))
          and mc.es(j.get('unreadableNote', ''), 'SN_STYLES_ILEGIBLES_FMT'), r[:600])
    check('S3 ...clean es false: no se sabe si b.style esta limpio', j.get('clean') is False, r[:400])
    k32.CloseHandle(cogido)
    cogido = None
    r = srv.call('delphi_styles', {'command': 'lint', 'path': JAIL}, t=300)
    j = mc.como_json(r)
    check('S4 control: soltado, el mismo lint sale limpio y sin "unreadable"',
          j.get('clean') is True and 'unreadable' not in j and j.get('styleNames') == 2, r[:400])
finally:
    if cogido not in (None, INVALIDO):
        k32.CloseHandle(cogido)
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
