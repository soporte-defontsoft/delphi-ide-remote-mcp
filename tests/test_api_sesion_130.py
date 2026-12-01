# -*- coding: utf-8 -*-
"""delphi_api con LOGIN (1.30): una API que pide primero una llamada que da un token de sesion, y luego ese token en
cada peticion. Se habia declinado en el cierre de la 1.29.1 (la credencial solo podia ser fija); David, 1-dic-2026:
"si no, no podemos trabajar con nuestros propios proyectos". El operador lo declara en la entrada de la API
("login": method, path, body, secret, token, send, expired) y el servidor hace el login, guarda el token en memoria y
lo renueva; el agente no ve nada de eso.

La bateria levanta su API de mentira (hilos de esta misma bateria, http plano): /<entrada>/sesion/login comprueba
Basic + X-Api-Key + la clave del cuerpo y da un token; lo demas pide el token (X-Sesion, o Bearer en 'portador') y
sin el contesta 401 con X-Auth-Err: TOKEN_INVALIDO. El servidor corre por HTTP: S8 lanza peticiones a la vez.

  S0 connections: la API con login, usable; las de un login mal declarado, en unusable con su porque
  S1 la primera peticion hace el login (Basic, X-Api-Key y el cuerpo del operador llegan) y va con su token; el token
     que la API devuelve en el cuerpo sale tapado
  S2 la segunda reutiliza el token: ningun login mas
  S3 el agente no puede poner la cabecera de la sesion (API-010) y no llega nada
  S4 la sesion caduca: 401 + TOKEN_INVALIDO -> otro login y la misma peticion otra vez, con sessionNote (API-020)
  S5 un 403 de negocio, sin la cabecera de caducidad: ni login ni repeticion
  S6 un login que falla (403): API-019 con su estado y su cabecera; su cuerpo (un error) tapado - la clave del
     operador que la API repite no sale -; la peticion del agente no se envia
  S7 un login que da 200 sin token donde dice el operador: API-019 SIN el cuerpo (traeria el token), con la FORMA
     de su JSON (bodyShape: las rutas, sin valores), que dice donde esta el token
  S8 seis peticiones a la vez sin token: UN login
  S9 sin "send": Authorization: Bearer <token>, en lugar del Basic de "auth" (una sola Authorization)
  S10 el token en una cabecera de la respuesta ({"header": ...})
  S11 una credencial de solo lectura: un GET hace su login (es del servidor, no del agente)
  S12 ningun secreto (credencial, clave del login, tokens dados) en ninguna respuesta

Uso:  python tests/test_api_sesion_130.py [ruta-a-DelphiLspMcp.exe]
"""
import base64
import http.server
import io
import json
import os
import threading
import time
import urllib.parse
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('api_sesion_130')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV)
FICHERO = os.path.join(SRV, 'connections', 'apis', 'api-connections.json')
P_API = mc.puerto_libre()
PORT = mc.puerto_libre()
TOKEN, TOKEN_RO = 'test-token-sesion-130', 'test-token-sesion-130-ro'

USU, CLAVE, CLAVE_API, CLAVE_ERP = 'usu-130', 'clave-130', 'clave-api-130', 'clave-erp-130'
CLAVE_MALA = 'clave-erp-mala-130'
BASICA = 'Basic ' + base64.b64encode(('%s:%s' % (USU, CLAVE)).encode()).decode()
LOG = []
ESTADO = {'n': 0, 'validos': set(), 'logins': {}, 'dados': []}
CERROJO = threading.Lock()


class Api(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def _manda(self, estado, cuerpo, extra=None, tipo='application/json'):
        cuerpo = cuerpo.encode() if isinstance(cuerpo, str) else cuerpo
        self.send_response(estado)
        self.send_header('Content-Type', tipo)
        self.send_header('Content-Length', str(len(cuerpo)))
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(cuerpo)

    def _todo(self):
        n = int(self.headers.get('Content-Length') or 0)
        cuerpo = self.rfile.read(n).decode('utf-8', 'replace') if n else ''
        ruta = urllib.parse.urlsplit(self.path).path
        entrada = ruta.strip('/').split('/')[0]
        LOG.append({'method': self.command, 'path': ruta, 'entrada': entrada, 'body': cuerpo,
                    'headers': {k: v for k, v in self.headers.items()},
                    'auths': self.headers.get_all('Authorization') or []})
        if ruta.endswith('/sesion/login'):
            time.sleep(0.4)  # la ventana en la que seis peticiones a la vez podrian hacer seis logins
            try:
                clave = json.loads(cuerpo)['cred']['password']
            except (ValueError, KeyError, TypeError):
                clave = ''
            if (self.headers.get('Authorization') != BASICA or self.headers.get('X-Api-Key') != CLAVE_API or
                    clave != CLAVE_ERP):
                # una API que repite lo que recibio en su error: la clave del operador no puede salir
                return self._manda(403, json.dumps({'error': 'credenciales', 'recibido': cuerpo}),
                                   {'X-Auth-Err': 'CREDENCIALES'})
            with CERROJO:
                ESTADO['n'] += 1
                tok = 'tok-130-%03d' % ESTADO['n']
                ESTADO['validos'].add(tok)
                ESTADO['dados'].append(tok)
                ESTADO['logins'][entrada] = ESTADO['logins'].get(entrada, 0) + 1
            if entrada == 'cabecera':
                return self._manda(200, '{"ok": true}', {'X-Token-Nuevo': tok})
            return self._manda(200, json.dumps({'result': [{'Datos': {'Token': tok}, 'Otro': 1}]}))
        if entrada == 'portador':
            a = self.headers.get('Authorization') or ''
            tok = a[len('Bearer '):] if a.startswith('Bearer ') else ''
        else:
            tok = self.headers.get('X-Sesion') or ''
        if tok not in ESTADO['validos']:
            return self._manda(401, 'caducada', {'X-Auth-Err': 'TOKEN_INVALIDO'}, 'text/plain')
        if ruta.endswith('/prohibido'):
            return self._manda(403, '{"error": "sin permiso"}')
        self._manda(200, json.dumps({'ok': True, 'visto': tok, 'ruta': ruta}))

    do_GET = do_POST = _todo

    def log_message(self, *a):
        pass


class ServidorApi(http.server.ThreadingHTTPServer):
    def handle_error(self, request, client_address):
        # el cliente HTTP del servidor cierra la conexion keep-alive con un reset al acabar: es ruido de esta API
        # de mentira, no un fallo (lo demas se imprime como siempre)
        import sys
        if not isinstance(sys.exc_info()[1], ConnectionResetError):
            super().handle_error(request, client_address)


api_srv = ServidorApi(('127.0.0.1', P_API), Api)
threading.Thread(target=api_srv.serve_forever, daemon=True).start()


def entrada(nombre, login=None, **kw):
    e = {'baseUrl': 'http://127.0.0.1:%d/%s' % (P_API, nombre), 'methods': ['GET', 'POST'],
         'auth': [{'type': 'basic', 'user': USU, 'password': CLAVE},
                  {'type': 'header', 'name': 'X-Api-Key', 'value': CLAVE_API}]}
    if login is not None:
        e['login'] = login
    e.update(kw)
    return e


def login(clave=CLAVE_ERP, dev='mcp', **kw):
    l = {'method': 'POST', 'path': 'sesion/login', 'body': {'cred': {'user': 'op', 'password': clave}, 'dev': dev},
         'secret': ['cred.password'], 'token': {'body': 'result[0].Datos.Token'},
         'send': {'header': 'X-Sesion', 'prefix': ''},
         'expired': {'status': [401, 403], 'header': 'X-Auth-Err', 'value': 'TOKEN_INVALIDO'}}
    l.update(kw)
    return {k: v for k, v in l.items() if v is not None}


MALAS = {
    'sin_token': login(token=None),
    'dos_tokens': login(token={'body': 'result[0].Datos.Token', 'header': 'X-T'}),
    'secreto_malo': login(secret=['dev.nada']),
    'envio_malo': login(send={'prefix': 'x'}),
    'caduca_mala': login(expired={'status': [401], 'header': 'X-Auth-Err'}),
    'metodo_malo': login(method='FETCH'),
    'ruta_mala': login(path='../fuera'),
}
APIS = {'erp': entrada('erp', login()), 'mala': entrada('mala', login(CLAVE_MALA)),
        'perdida': entrada('perdida', login(token={'body': 'result[0].Otro.Token'})),
        'paralela': entrada('paralela', login(dev='paralela')),
        'portador': entrada('portador', login(send=None, expired=None)),
        'cabecera': entrada('cabecera', login(token={'header': 'X-Token-Nuevo'})),
        'lista': entrada('lista', [])}
for k, v in MALAS.items():
    APIS[k] = entrada(k, v)
os.makedirs(os.path.dirname(FICHERO))
io.open(FICHERO, 'w', encoding='utf-8').write(json.dumps({'api-connections': {'projects': {'s': {'apis': APIS}}}},
                                                         indent=2))
with open(os.path.join(SRV, 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n[Workspace.Op]\nToken=%s\nReadOnlyToken=%s\nRoots=%s\n'
            'ApiAllowedProjects=s\n' % (PORT, TOKEN, TOKEN_RO, JAIL))

SECRETOS = [USU, CLAVE, CLAVE_API, CLAVE_ERP, CLAVE_MALA, BASICA.split(' ')[1]]
respuestas = []


def cliente(tok=TOKEN, nombre='sesion'):
    c = mc.Http(PORT, tok, t=120)
    c.session(nombre)
    return c


def pide(c, api, ruta='datos', metodo='GET', **kw):
    a = {'command': 'request', 'api': 's/' + api, 'method': metodo, 'path': ruta}
    a.update(kw)
    r = c.call('delphi_api', a)
    respuestas.append(r)
    return r


def llegadas(desde, entrada_=None, fin=None):
    return [x for x in LOG[desde:] if entrada_ is None or x['entrada'] == entrada_]


def logins(e):
    return ESTADO['logins'].get(e, 0)


proc = mc.lanza_http(EXE, None, mc.entorno(), espera_en=PORT)
try:
    c = cliente()
    r = c.call('delphi_api', {'command': 'connections'})
    respuestas.append(r)
    j = mc.como_json(r) or {}
    usables = {a.get('api') for a in j.get('apis', [])}
    inutiles = {u.get('api'): u.get('why', '') for u in j.get('unusable', [])}
    motivos = {'sin_token': 'SF_API_LOGIN_TOKEN', 'dos_tokens': 'SF_API_LOGIN_TOKEN',
               'secreto_malo': 'SF_API_LOGIN_SECRETO', 'envio_malo': 'SF_API_LOGIN_ENVIO',
               'caduca_mala': 'SF_API_LOGIN_CADUCA', 'metodo_malo': 'SF_API_LOGIN_METODO',
               'ruta_mala': 'SF_API_LOGIN_RUTA', 'lista': 'SF_API_LOGIN_OBJETO'}
    cat = mc.catalogo()
    mal = [k for k, m in motivos.items() if cat[m] not in inutiles.get('s/' + k, '')]
    check('S0 connections: las de login bien, usables; las de un login mal declarado, en unusable con su porque',
          {'s/erp', 's/paralela', 's/portador', 's/cabecera'} <= usables and not mal, (sorted(usables), mal, inutiles))

    d = len(LOG)
    r = pide(c, 'erp')
    j = mc.como_json(r) or {}
    lo = [x for x in llegadas(d, 'erp') if x['path'].endswith('/login')]
    da = [x for x in llegadas(d, 'erp') if x['path'].endswith('/datos')]
    check('S1 la primera peticion hace el login (Basic, X-Api-Key y el cuerpo del operador) y va con su token',
          j.get('status') == 200 and logins('erp') == 1 and len(lo) == 1 and lo[0]['headers'].get('Authorization') ==
          BASICA and lo[0]['headers'].get('X-Api-Key') == CLAVE_API and CLAVE_ERP in lo[0]['body'] and len(da) == 1
          and da[0]['headers'].get('X-Sesion', '').startswith('tok-130-'), (r[:400], [x['path'] for x in llegadas(d)]))
    check('S1 ...y el token que la API devuelve en el cuerpo sale tapado',
          'tok-130-' not in r and '<s/erp>' in json.dumps(j.get('body')), j.get('body'))

    r = pide(c, 'erp')
    check('S2 la segunda reutiliza el token: ningun login mas', (mc.como_json(r) or {}).get('status') == 200 and
          logins('erp') == 1, (logins('erp'), r[:200]))

    d = len(LOG)
    r = pide(c, 'erp', headers=[{'name': 'X-Sesion', 'value': 'tok-130-999'}])
    check('S3 el agente no pone la cabecera de la sesion: API-010, y no llega nada',
          mc.abre(r, 'SR_API_CABECERA_FMT') and not llegadas(d), r[:200])

    with CERROJO:
        ESTADO['validos'].clear()
    d = len(LOG)
    r = pide(c, 'erp')
    j = mc.como_json(r) or {}
    check('S4 la sesion caduca: otro login y la misma peticion otra vez, con sessionNote (API-020)',
          j.get('status') == 200 and logins('erp') == 2 and
          [x['path'].rsplit('/', 1)[1] for x in llegadas(d, 'erp')] == ['datos', 'login', 'datos'] and
          mc.es(j.get('sessionNote', ''), 'SN_API_SESION_RENOVADA'), (r[:300], [x['path'] for x in llegadas(d)]))

    d = len(LOG)
    r = pide(c, 'erp', 'prohibido')
    j = mc.como_json(r) or {}
    check('S5 un 403 de negocio sin la cabecera de caducidad: ni login ni repeticion',
          j.get('status') == 403 and logins('erp') == 2 and len(llegadas(d)) == 1 and 'sessionNote' not in j,
          (r[:300], [x['path'] for x in llegadas(d)]))

    d = len(LOG)
    r = pide(c, 'mala')
    check('S6 un login que falla: API-019 con su estado y su cabecera, su cuerpo tapado, y la peticion no va',
          mc.abre(r, 'SR_API_SESION_FMT') and '403' in r and 'CREDENCIALES' in r and CLAVE_MALA not in r and
          not [x for x in llegadas(d) if x['path'].endswith('/datos')], (r[:500], [x['path'] for x in llegadas(d)]))

    r = pide(c, 'perdida')
    check('S7 un login 200 sin token donde dice el operador: API-019 sin el cuerpo (traeria el token)',
          mc.abre(r, 'SR_API_SESION_FMT') and 'tok-130-' not in r and '"body"' not in r, r[:400])
    forma = (mc.como_json(r.split('\n', 1)[1]) or {}).get('bodyShape', []) if '\n' in r else []
    check('S7 ...y la forma de su JSON, sin un valor, dice donde esta el token (como la lee FindValue)',
          'result[0].Datos.Token' in forma and 'result[0].Otro' in forma, (forma, r[:400]))

    res = {}

    def tira(i):
        try:
            res[i] = pide(cliente(nombre='paralela-%d' % i), 'paralela')
        except Exception as e:
            res[i] = 'EXCEPCION %s' % e
    hilos = [threading.Thread(target=tira, args=(i,)) for i in range(6)]
    for h in hilos:
        h.start()
    for h in hilos:
        h.join(120)
    estados = [(mc.como_json(v) or {}).get('status') for v in res.values()]
    check('S8 seis peticiones a la vez sin token: UN login, y las seis contestadas',
          logins('paralela') == 1 and estados == [200] * 6, (logins('paralela'), estados))

    d = len(LOG)
    r = pide(c, 'portador')
    da = [x for x in llegadas(d, 'portador') if x['path'].endswith('/datos')]
    check('S9 sin "send": Authorization: Bearer <token>, en lugar del Basic de auth (una sola)',
          (mc.como_json(r) or {}).get('status') == 200 and len(da) == 1 and len(da[0]['auths']) == 1 and
          da[0]['auths'][0].startswith('Bearer tok-130-'), (r[:200], da and da[0]['auths']))

    r = pide(c, 'cabecera')
    check('S10 el token en una cabecera de la respuesta del login', (mc.como_json(r) or {}).get('status') == 200 and
          logins('cabecera') == 1, r[:300])

    ro = cliente(TOKEN_RO, 'solo-lectura')
    with CERROJO:
        ESTADO['validos'].clear()
    r = pide(ro, 'erp')
    check('S11 una credencial de solo lectura: un GET hace su login (es del servidor, no del agente)',
          (mc.como_json(r) or {}).get('status') == 200 and logins('erp') == 3, (r[:300], logins('erp')))

    todo = '\n'.join(respuestas)
    fuera = [s for s in SECRETOS + ESTADO['dados'] if s in todo]
    check('S12 ningun secreto (credencial, clave del login, tokens dados) en ninguna respuesta', not fuera, fuera)
finally:
    proc.kill()
    api_srv.shutdown()

mc.borra(BASE)
mc.fin('delphi_api: APIs con login y token de sesion 1.30')
