# -*- coding: utf-8 -*-
"""F06 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: una subida a trozos se
reconocia solo por la LONGITUD del fichero. A empieza "aaaa", B empieza otra al mismo nombre con "bbbb" (y la da
por verificada), A sigue con "cccc" en el offset 4: quedaba "bbbbcccc" y A recibia ok; con sha256, la cuarentena de A
se llevaba ademas el fichero que B ya habia verificado. Invariante 4 de la auditoria: una transferencia fallida nunca
retira ni altera el resultado verificado de otra. Ahora el servidor recuerda quien empezo cada subida y el sello de
lo que dejo su ultimo trozo; una continuacion de otro, o sobre un fichero que cambio, se niega (UPLOAD-016).

Dos agentes: HTTP, dos sesiones con nombre distinto.

  U1 A aaaa, B bbbb (verificado), A cccc en 4 -> UPLOAD-016 y el fichero sigue siendo el de B (ROJO contra la 1.35.0)
  U2 control: A aaaa, A cccc en 4 -> aaaacccc, como siempre
  U3 el fichero cambia por fuera entre dos trozos de A -> UPLOAD-016 y lo de fuera se queda (ROJO)

Uso:  python tests/test_subidas_ajenas_136.py [exe]
"""
import base64
import hashlib
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('subidas_ajenas_136')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, src=sys.argv[1] if len(sys.argv) > 1 else None)
PORT = mc.puerto_libre()
TOKEN = 'test-token-subidas-136'
with open(os.path.join(SRV, 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n[Workspace.Op]\nToken=%s\nRoots=%s\n' % (PORT, TOKEN, JAIL))


def sube(c, ruta, datos, offset=0, sha=None):
    a = {'path': ruta, 'chunkbase64': base64.b64encode(datos).decode(), 'offset': offset}
    if sha:
        a['sha256'] = sha
    return c.call('delphi_upload', a, t=120)


def lee(p):
    with open(p, 'rb') as f:
        return f.read()


proc = mc.lanza_http(EXE, None, mc.entorno(), espera_en=PORT)
try:
    A = mc.Http(PORT, TOKEN, t=120)
    A.session('agente-a')
    B = mc.Http(PORT, TOKEN, t=120)
    B.session('agente-b')

    p = os.path.join(JAIL, 'u1.bin')
    sube(A, p, b'aaaa')
    rb = sube(B, p, b'bbbb', sha=hashlib.sha256(b'bbbb').hexdigest())
    r = sube(A, p, b'cccc', offset=4)
    check('U1 A sigue sobre la subida que B empezo despues: UPLOAD-016 y el fichero sigue siendo el de B (ROJO contra '
          'la 1.35.0: bbbbcccc con ok)', '"verified":true' in rb and mc.abre(r, 'SR_UPLOAD_CONTINUACION_AJENA_FMT')
          and lee(p) == b'bbbb', (rb[:160], r[:300], lee(p)))

    p = os.path.join(JAIL, 'u2.bin')
    sube(A, p, b'aaaa')
    r = sube(A, p, b'cccc', offset=4)
    check('U2 control: A aaaa y A cccc en 4 -> aaaacccc', not mc.fallo(r) and lee(p) == b'aaaacccc', (r[:200], lee(p)))

    p = os.path.join(JAIL, 'u3.bin')
    sube(A, p, b'aaaa')
    with open(p, 'wb') as f:
        f.write(b'ZZZZ')
    r = sube(A, p, b'cccc', offset=4)
    check('U3 el fichero cambio por fuera entre dos trozos: UPLOAD-016 y lo de fuera se queda (ROJO contra la 1.35.0)',
          mc.abre(r, 'SR_UPLOAD_CONTINUACION_AJENA_FMT') and lee(p) == b'ZZZZ', (r[:300], lee(p)))
finally:
    proc.kill()
mc.borra(BASE)
mc.fin('una subida no continua sobre la de otro (F06 de la auditoria externa de la 1.35)')
