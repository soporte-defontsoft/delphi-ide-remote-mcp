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
  U4 (revisor del paisaje de la 1.36) quien sube SIN nombre ni sesion, por el protocolo moderno y por el clasico:
     su identidad propia nace en cada peticion, y su segundo trozo es SUYO -> aaaacccc (ROJO contra 9d0489da:
     UPLOAD-016 sobre su propia subida; en la 1.35.0 funcionaba)
  U5 (D01 de la auditoria diferencial de la 1.36.0) la excepcion de U4 miraba solo al DUENO: A con nombre seguia la
     subida que una peticion suelta habia rehecho y verificado -> UPLOAD-016 y el fichero sigue siendo el de B, sin
     sha y con el de aaaacccc (que ademas mandaba a la cuarentena el fichero verificado de B); lo mismo con B una
     sesion sin nombre, y con A una sesion sin nombre tras B suelta (ROJO contra la 1.36.0: bbbbcccc con ok).
     Limite que queda: entre dos peticiones sueltas solo deciden el sello y el ultimo trozo (no hay identidad)
  U6 (repaso por la regla 8, 22-dic) A se equivoca de offset en su propia subida: se le dice el que toca; se le decia que el
     fichero habia cambiado en disco, y no era verdad

Uso:  python tests/python/test_subidas_ajenas_136.py [exe]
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
    if not os.path.exists(p):  # la cuarentena se lo llevo (U5 con sha, contra la 1.36.0)
        return None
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

    p = os.path.join(JAIL, 'u6.bin')
    sube(A, p, b'aaaaaaaa')
    r = sube(A, p, b'cccc', offset=6)
    check('U6 A se equivoca de offset en SU subida: UPLOAD-001 con el que toca, no "ha cambiado en disco" (ROJO contra la '
          '1.36.2)', mc.abre(r, 'SR_UPLOAD_OFFSET_INSIDE_FMT') and lee(p) == b'aaaaaaaa', (r[:300], lee(p)))

    C = mc.Http(PORT, TOKEN, t=120)
    for camino in ('moderno', 'clasico'):
        p = os.path.join(JAIL, 'u4_%s.bin' % camino)
        rs = []
        for datos, off in ((b'aaaa', 0), (b'cccc', 4)):
            a = {'path': p, 'chunkbase64': base64.b64encode(datos).decode(), 'offset': off}
            if camino == 'moderno':
                rs.append(mc.texto(C.moderna('tools/call', {'name': 'delphi_upload', 'arguments': a}, nombre=None)[2],
                                   False))
            else:
                rs.append(mc.post(C.url, {'jsonrpc': '2.0', 'id': 40 + off, 'method': 'tools/call',
                                          'params': {'name': 'delphi_upload', 'arguments': a}}, TOKEN, None)[2])
        check('U4 %s: quien sube sin nombre ni sesion sigue SU subida -> aaaacccc (ROJO contra 9d0489da: UPLOAD-016, '
              'su identidad cambia en cada peticion)' % camino,
              not mc.es(rs[1], 'SR_UPLOAD_CONTINUACION_AJENA_FMT') and lee(p) == b'aaaacccc', (rs[1][:300], lee(p)))

    def suelta(p, datos, off=0, sha=None):
        a = {'path': p, 'chunkbase64': base64.b64encode(datos).decode(), 'offset': off}
        if sha:
            a['sha256'] = sha
        return mc.texto(C.moderna('tools/call', {'name': 'delphi_upload', 'arguments': a}, nombre=None)[2], False)

    S = mc.Http(PORT, TOKEN, t=120)
    S.session('')  # una sesion ESTABLE sin nombre
    H = hashlib.sha256
    for etq, empieza, rehace, sha in (('B suelta', A, None, None), ('B suelta, A con el sha de aaaacccc', A, None,
                                                                      H(b'aaaacccc').hexdigest()),
                                      ('B sesion sin nombre', A, S, None), ('A sesion sin nombre, B suelta', S, None,
                                                                            None)):
        p = os.path.join(JAIL, 'u5_%s.bin' % hashlib.md5(etq.encode()).hexdigest()[:8])
        sube(empieza, p, b'aaaa')
        rb = sube(rehace, p, b'bbbb', sha=H(b'bbbb').hexdigest()) if rehace else suelta(p, b'bbbb',
                                                                                         sha=H(b'bbbb').hexdigest())
        r = sube(empieza, p, b'cccc', offset=4, sha=sha)
        check('U5 %s: A sigue tras B, que rehizo y verifico -> UPLOAD-016 y el fichero sigue siendo el de B (ROJO contra '
              'la 1.36.0: bbbbcccc con ok)' % etq, '"verified":true' in rb and
              mc.abre(r, 'SR_UPLOAD_CONTINUACION_AJENA_FMT') and lee(p) == b'bbbb', (rb[:160], r[:300], lee(p)))
finally:
    proc.kill()
mc.borra(BASE)
mc.fin('una subida no continua sobre la de otro (F06 de la auditoria externa de la 1.35)')
