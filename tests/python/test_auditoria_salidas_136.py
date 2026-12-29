# -*- coding: utf-8 -*-
"""Lo pequeno de la auditoria externa de la 1.35 (GPT Astra 6.3) y lo que salio al contrastarla, medido el 20-dic-2026:
respuestas que decian otra cosa que lo que habia.

  V1 F13: vault_read offset=2 limit=2147483647 de una nota de 3 lineas -> las lineas 2 y 3 (ROJO contra la 1.35.0:
     se desbordaba, 0 lineas y volvia a proponer offset 2: un bucle)
  V2 (guarda) delphi_read fromline=2 limit=2147483647 -> las mismas (ya tenia la guarda; ahora es la misma)
  G1 F12: delphi_git status con offset=1 conserva la columna X: " M estado.txt" (ROJO: "M estado.txt", que se lee
     como preparado en el indice)
  G2 F12: un diff cuya ultima linea de contexto es una linea en blanco la conserva (" ") (ROJO: el Trim se la comia)
  M1 A09: un mensaje que no se deja borrar -> MSGS-008 lo nombra, no MSGS-004 "no volveran a salir" (ROJO)
  M2 ...suelto, la siguiente lectura lo entrega otra vez y lo borra: MSGS-004
  B1 hallazgo propio: un build que FALLA tras los reintentos por el exe cogido lleva lockedRetries pero NO la nota
     "The result is good" (ROJO)
  H1 hallazgo propio, por HTTP: delphi_fetch con offset>0 y sin maxbytes trae el trozo pequeno (1 MiB), no 8 MB en
     base64 (ROJO)

Uso:  python tests/python/test_auditoria_salidas_136.py [exe]
"""
import base64
import ctypes
import os
import re
import subprocess
import sys
from ctypes import wintypes
import mcp_cliente as mc
from mcp_cliente import check

SRC = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('auditoria_salidas_136')
VAULT = os.path.join(BASE, 'vault')
WORK = os.path.join(BASE, 'work')
S = os.path.join(BASE, 's')
for d in (VAULT, WORK):
    os.makedirs(d)
EXE = mc.copia_exe(S, src=SRC)
with open(os.path.join(VAULT, 'MEMORY.md'), 'w', encoding='utf-8') as h:
    h.write('# MEMORY\n\n- indice\n')
with open(os.path.join(VAULT, 'corta.md'), 'w', encoding='utf-8', newline='') as h:
    h.write('linea 1\r\nlinea 2\r\nlinea 3\r\n')
with open(os.path.join(WORK, 'corta.md'), 'w', encoding='utf-8', newline='') as h:
    h.write('linea 1\r\nlinea 2\r\nlinea 3\r\n')

k32 = ctypes.WinDLL('kernel32', use_last_error=True)
k32.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, wintypes.LPVOID,
                            wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
k32.CreateFileW.restype = wintypes.HANDLE
k32.CloseHandle.argtypes = [wintypes.HANDLE]
INVALIDO = wintypes.HANDLE(-1).value


def sujeta(p, comparte):
    h = k32.CreateFileW(p, 0x80000000, comparte, None, 3, 0x80, None)
    if h in (INVALIDO, None):
        raise OSError('no se pudo sujetar %s: %d' % (p, ctypes.get_last_error()))
    return h


def numeros(t):
    return [int(n) for n in re.findall(r'^\s*(\d+)\|linea', t, re.M)]


def git(*args):
    return subprocess.run(['git', '-c', 'user.name=bateria', '-c', 'user.email=bateria@example.invalid',
                           '-c', 'core.autocrlf=false'] + list(args), cwd=REPO, capture_output=True, text=True)


NOMBRE = 'auditoria-salidas'
MSG = mc.buzon(os.path.join(S, 'messages'), NOMBRE)
os.makedirs(MSG)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': WORK, 'DELPHI_MCP_VAULT_PATH': VAULT,
                                'DELPHI_MCP_VAULT_READONLY': '1'}), nombre=NOMBRE, t=300)
try:
    r = srv.call('vault_read', {'path': 'corta.md', 'offset': 2, 'limit': 2147483647})
    check('V1 vault_read offset=2 limit=MaxInt: las lineas 2 y 3 (ROJO contra la 1.35.0: 0 lineas y otra vez offset 2)',
          numeros(r) == [2, 3], r[:300])
    r = srv.call('delphi_read', {'path': os.path.join(WORK, 'corta.md'), 'fromline': 2, 'limit': 2147483647})
    check('V2 (guarda) delphi_read fromline=2 limit=MaxInt: las mismas', numeros(r) == [2, 3], r[:300])

    REPO = os.path.join(WORK, 'repo')
    os.makedirs(REPO)
    git('init', '-q')
    with open(os.path.join(REPO, 'estado.txt'), 'w', newline='') as h:
        h.write('primera\nsegunda\n\n')
    git('add', 'estado.txt')
    git('commit', '-q', '-m', 'inicio')
    with open(os.path.join(REPO, 'estado.txt'), 'w', newline='') as h:
        h.write('primera\nsegunda cambiada\n\n')
    r = srv.call('delphi_git', {'command': 'status', 'repo': REPO, 'offset': 1})
    check('G1 status offset=1 conserva la columna X del porcelain: " M estado.txt" (ROJO contra la 1.35.0)',
          re.search(r'(^|\n) M estado\.txt', r) is not None, r[:300])
    r = srv.call('delphi_git', {'command': 'diff', 'repo': REPO})
    check('G2 un diff que acaba en una linea de contexto en blanco la conserva (ROJO contra la 1.35.0: el Trim se la '
          'comia)', r.endswith('\n+segunda cambiada\n '), repr(r[-120:]))

    m = os.path.join(MSG, '20261220-1200-aviso.md')
    with open(m, 'w', encoding='utf-8') as h:
        h.write('# Aviso\n\nHaz una cosa.\n')
    h = sujeta(m, 1)  # comparte la lectura, no el borrado
    try:
        r = srv.call('delphi_messages', {'command': 'read'})
    finally:
        k32.CloseHandle(h)
    check('M1 un mensaje que no se deja borrar: MSGS-008 lo nombra, no MSGS-004 (ROJO contra la 1.35.0)',
          mc.es(r, 'SN_MESSAGES_NO_BORRADOS_FMT') and '20261220-1200-aviso.md' in r
          and not mc.es(r, 'SN_MESSAGES_DELIVERED') and os.path.exists(m), r[-400:])
    r = srv.call('delphi_messages', {'command': 'read'})
    check('M2 ...suelto, se entrega otra vez y se borra: MSGS-004', mc.es(r, 'SN_MESSAGES_DELIVERED')
          and 'Haz una cosa' in r and not os.path.exists(m), r[-300:])

    P = os.path.join(WORK, 'B')
    srv.call('delphi_create', {'kind': 'project-console', 'name': 'B', 'dir': P}, t=120)
    r1 = srv.call('delphi_build', {'project': os.path.join(P, 'B.dproj'), 'platform': 'Win64'}, t=600)
    exe_b = os.path.join(P, 'Win64', 'Debug', 'B.exe')
    h = sujeta(exe_b, 0) if os.path.exists(exe_b) else None
    try:
        r = srv.call('delphi_build', {'project': os.path.join(P, 'B.dproj'), 'platform': 'Win64'}, t=600)
    finally:
        if h:
            k32.CloseHandle(h)
    j = mc.como_json(r) or {}
    check('B1 un build que FALLA tras los reintentos: lockedRetries, sin la nota "the result is good" (ROJO contra '
          'la 1.35.0)', h is not None and j.get('success') is False and (j.get('lockedRetries') or 0) > 0
          and 'lockedRetriesNote' not in j, (r1[:200], r[:400]))
finally:
    srv.cierra()

# H1, por HTTP: un fichero de 3 MiB, el trozo de offset>0 sin maxbytes
GRANDE = os.path.join(WORK, 'grande.bin')
with open(GRANDE, 'wb') as h:
    h.write(os.urandom(3 * 1024 * 1024))
PORT = mc.puerto_libre()
TOKEN = 'test-token-salidas-136'
SH = os.path.join(BASE, 'h')
EXE_H = mc.copia_exe(SH, src=SRC)
with open(os.path.join(SH, 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n[Workspace.Op]\nToken=%s\nRoots=%s\n' % (PORT, TOKEN, WORK))
proc = mc.lanza_http(EXE_H, None, mc.entorno(), espera_en=PORT)
try:
    c = mc.Http(PORT, TOKEN, t=120)
    c.session('salidas136')
    r = c.call('delphi_fetch', {'path': GRANDE, 'offset': 1048576})
    j = mc.como_json(r) or {}
    trozo = len(base64.b64decode(j.get('chunkBase64', '') or ''))
    check('H1 delphi_fetch por HTTP con offset>0 y sin maxbytes: el trozo pequeno (1 MiB), no 8 MB inline (ROJO '
          'contra la 1.35.0: 2 MiB, todo lo que quedaba)', j.get('bytes') == 1048576 and trozo == 1048576,
          (j.get('bytes'), trozo, r[:200]))
finally:
    proc.kill()
mc.borra(BASE)
mc.fin('respuestas que dicen lo que hay (lo pequeno de la auditoria externa de la 1.35)')
