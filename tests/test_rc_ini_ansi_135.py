# -*- coding: utf-8 -*-
r"""Z2#8 de las revisiones de la 1.35 (W3b): un .rc o un .ini en ASCII que recibe su PRIMER acento
(o que nace con el) se escribia en UTF-8 sin BOM, y sus lectores no leen UTF-8. MEDIDO el 17-dic con
los jueces (sonda_rc): msbuild compila un .rc del proyecto (RcCompile) con brcc32 sin pagina de
codigos, y en UTF-8 sin BOM el acento sale roto en el .res; con BOM brcc32 no compila; en ANSI, bien.
GetPrivateProfileString (TIniFile) igual: sin BOM roto, con BOM pierde la primera seccion, ANSI bien.
Ahora nacen y pasan a ANSI (Lsp.Extensiones.EsDeLectorAnsi, Lsp.Deteccion.EncDeFicheroNuevo); lo
que no cabe en ANSI sigue en UTF-8, como antes (EncAlEscribir).

  A1 un .rc ASCII y su primer acento (delphi_textedit): queda en la ANSI de la maquina.
     ROJA contra el build sin el arreglo: UTF-8 sin BOM.
  A2 ...y el juez: brcc32 compila ese .rc y el .res lleva el texto bien.
  A3 un .ini ASCII y su primer acento: ANSI, y GetPrivateProfileString lo lee bien.
  A4 un .rc que NACE con un acento (create): ANSI.
  A5 control (lo que ya funcionaba): un .txt y su primer acento siguen en UTF-8 sin BOM.
  A6 control: un .rc con un caracter que no cabe en ANSI (una Omega) sale en UTF-8, como antes.

Uso:  python tests/test_rc_ini_ansi_135.py [ruta-a-DelphiLspMcp.exe]
"""
import ctypes
import os
import subprocess
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: W3b, un .rc y un .ini se escriben en la ANSI de sus lectores'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('rc-ini-ansi-135')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
ANSI = 'cp%d' % mc.ANSI  # la pagina ANSI de la maquina, por la del arnes
ACCION = 'acción'
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='ansi', t=300)


def crea(nombre, contenido):
    ruta = os.path.join(JAIL, nombre)
    r = srv.call('delphi_textedit', {'path': ruta, 'create': True, 'content': contenido})
    assert not mc.rechazado(r), r[:300]
    return ruta


def primer_acento(nombre, antes, despues):
    ruta = os.path.join(JAIL, nombre)
    r = srv.call('delphi_textedit', {'path': ruta, 'old': antes, 'new': despues})
    assert not mc.rechazado(r), r[:300]
    return open(ruta, 'rb').read()


try:
    rc = crea('Textos.rc', 'STRINGTABLE\r\nBEGIN\r\n  1, "accion"\r\nEND\r\n')
    b = primer_acento('Textos.rc', '  1, "accion"', '  1, "%s"' % ACCION)
    check('A1 un .rc ASCII y su primer acento: queda en la ANSI de la maquina (%s), sin BOM' % ANSI,
          ACCION.encode(ANSI) in b and not b.startswith(b'\xef\xbb\xbf'), b)

    brcc = os.path.join(mc.raiz_del_ide(), 'bin', 'brcc32.exe')
    if os.path.isfile(brcc):
        res = os.path.join(BASE, 'Textos.res')
        subprocess.run([brcc, '-fo' + res, rc], capture_output=True)
        d = open(res, 'rb').read() if os.path.isfile(res) else b''
        check('A2 el juez: brcc32 compila ese .rc y el .res lleva "%s" bien' % ACCION,
              ACCION.encode('utf-16-le') in d, d[-60:])
    else:
        print('NOTA A2: sin brcc32 en la instalacion del IDE, el juez del .rc no se pregunta')

    ini = crea('app.ini', '[s]\r\nk=accion\r\n')
    b = primer_acento('app.ini', 'k=accion', 'k=' + ACCION)
    buf = ctypes.create_unicode_buffer(100)
    ctypes.windll.kernel32.GetPrivateProfileStringW('s', 'k', '?', buf, 100, ini)
    check('A3 un .ini ASCII y su primer acento: ANSI, y GetPrivateProfileString lo lee bien',
          ACCION.encode(ANSI) in b and buf.value == ACCION, (b, buf.value))

    nuevo = crea('Nuevo.rc', 'STRINGTABLE\r\nBEGIN\r\n  1, "%s"\r\nEND\r\n' % ACCION)
    b = open(nuevo, 'rb').read()
    check('A4 un .rc que NACE con un acento: ANSI', ACCION.encode(ANSI) in b, b)

    crea('nota.txt', 'accion\r\n')
    b = primer_acento('nota.txt', 'accion', ACCION)
    check('A5 control: un .txt y su primer acento siguen en UTF-8 sin BOM',
          ACCION.encode('utf-8') in b and not b.startswith(b'\xef\xbb\xbf'), b)

    omega = crea('Omega.rc', 'STRINGTABLE\r\nBEGIN\r\n  1, "x"\r\nEND\r\n')
    b = primer_acento('Omega.rc', '  1, "x"', '  1, "Ω"')
    check('A6 control: un .rc con una Omega (no cabe en ANSI) sale en UTF-8, como antes',
          'Ω'.encode('utf-8') in b, b)
finally:
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
