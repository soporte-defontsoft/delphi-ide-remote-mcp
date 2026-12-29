# -*- coding: utf-8 -*-
"""F01 de la auditoria externa de la 1.35 (GPT Astra 6.3): un segundo preview que fallaba a medias (un fichero
que otro proceso tenia en exclusiva) dejaba el visto bueno del primero con las huellas a medio rehacer, y el
commit solo comprobaba las que quedaban. Medido en produccion: un delete borro sin FILE_CHANGED un fichero que
cambio despues del unico preview limpio. Ahora el preview se apaga al entrar, toma las huellas de todo el lote
antes de mirar y las publica enteras; el commit exige las de cada ruta. (F02, la vista y la huella de lecturas
distintas, lo cierra el mismo cambio: las huellas antes de mirar y otra vez al acabar; una carrera con el preview
no se puede fijar en una bateria.)

  P1 lote edit a + delete b; preview limpio; segundo preview con b cogido en exclusiva -> falla; se suelta, otro
     cambia b; commit -> NO entra (CHSET de no previsto) y b sigue, con lo suyo (ROJO contra la 1.35.0: borrado)
  P2 control: preview limpio y commit sin nadie mas -> COMMIT COMPLETE
  P3 control: un stage despues del preview lo invalida -> commit no entra

Uso:  python tests/python/test_preview_entero_136.py [exe]
"""
import ctypes
import os
import sys
from ctypes import wintypes
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('preview_entero_136')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)

k32 = ctypes.WinDLL('kernel32', use_last_error=True)
k32.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, wintypes.LPVOID,
                            wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
k32.CreateFileW.restype = wintypes.HANDLE
k32.CloseHandle.argtypes = [wintypes.HANDLE]
INVALIDO = wintypes.HANDLE(-1).value

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='preview136', t=120)


def ficheros(carpeta):
    d = os.path.join(JAIL, carpeta)
    os.makedirs(d)
    a, b = os.path.join(d, 'a.txt'), os.path.join(d, 'b.txt')
    open(a, 'wb').write(b'alfa uno\r\nalfa dos\r\n')
    open(b, 'wb').write(b'beta uno\r\nbeta dos\r\n')
    return a, b


def cs(**kw):
    return srv.call('delphi_changeset', kw, t=120)


def nuevo(a, b):
    t = cs(command='begin')
    cid = t.split('CHANGESET ')[1].split(' ')[0] if 'CHANGESET ' in t else ''
    cs(command='stage', id=cid, ops=[{'kind': 'edit', 'path': a, 'old': 'alfa dos', 'new': 'alfa DOS'},
                                      {'kind': 'delete', 'path': b}])
    return cid


try:
    a, b = ficheros('p1')
    cid = nuevo(a, b)
    p1 = cs(command='preview', id=cid)
    h = k32.CreateFileW(b, 0x80000000, 0, None, 3, 0x80, None)  # GENERIC_READ, sin compartir nada
    if h in (INVALIDO, None):
        raise OSError('no se pudo coger b en exclusiva')
    try:
        p2 = cs(command='preview', id=cid)
    finally:
        k32.CloseHandle(h)
    with open(b, 'ab') as f:
        f.write(b'GUARDADO EXTERNO\r\n')
    st = cs(command='status', id=cid)
    r = cs(command='commit', id=cid)
    check('P1 tras un segundo preview que fallo, el commit NO entra y b sigue con lo suyo (ROJO contra la 1.35.0: '
          'lo borraba sin FILE_CHANGED)',
          '"unresolved":0' in p1 and mc.fallo(p2) and mc.abre(r, 'SR_CHANGESET_NOT_PREVIEWED')
          and os.path.exists(b) and open(b, 'rb').read().endswith(b'GUARDADO EXTERNO\r\n'),
          (p1[:200], p2[:300], st[:300], r[:300]))

    a, b = ficheros('p2')
    cid = nuevo(a, b)
    p = cs(command='preview', id=cid)
    r = cs(command='commit', id=cid)
    check('P2 control: preview limpio y commit sin nadie mas -> COMMIT COMPLETE',
          '"unresolved":0' in p and mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and not os.path.exists(b)
          and open(a, 'rb').read() == b'alfa uno\r\nalfa DOS\r\n', (p[:200], r[:300]))

    a, b = ficheros('p3')
    cid = nuevo(a, b)
    cs(command='preview', id=cid)
    c = os.path.join(os.path.dirname(a), 'c.txt')
    cs(command='stage', id=cid, ops=[{'kind': 'create', 'path': c, 'content': 'nuevo\r\n'}])
    r = cs(command='commit', id=cid)
    check('P3 control: un stage despues del preview lo invalida -> commit no entra',
          mc.abre(r, 'SR_CHANGESET_NOT_PREVIEWED') and os.path.exists(b) and not os.path.exists(c), r[:300])
finally:
    srv.mata()
mc.borra(BASE)
mc.fin('el preview de un changeset aprueba el lote entero o nada (F01 de la auditoria externa de la 1.35)')
