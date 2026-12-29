# -*- coding: utf-8 -*-
r"""W3m de la 1.35 (Z6#6 de las revisiones del 17-dic, medido el 18-dic por un agente): el inicio de
sesion de delphi_api llevaba UN cerrojo para todas las API, workspaces y agentes (GInicioDeSesion,
Mcp.Tools.Api): con el login lento de una API, la llamada a OTRA esperaba a que acabase (medido: 11,5 s
con un login de 12 s), hasta el plazo de su conexion (300 s como mucho). Ahora es un cerrojo por login
(la huella de su token): dos peticiones sin token del MISMO login siguen haciendo un login.

Una API falsa en el loopback, con credenciales de prueba: 'lenta' tarda LENTO segundos en su login.

  L1 la peticion a 'rapida' lanzada 1 s despues de la de 'lenta': su login llega a la API sin esperar
     al de 'lenta', y la llamada acaba mucho antes. ROJA contra el build sin el arreglo: su login llega
     cuando acaba el de 'lenta' (t ~ LENTO).
  L2 control: dos peticiones a la vez y sin token del MISMO login ('media', 2 s de login) hacen UN
     login: el cerrojo por login mantiene la doble comprobacion.

Uso:  python tests/python/test_api_login_por_api_135.py [ruta-a-DelphiLspMcp.exe]
"""
import http.server
import io
import json
import os
import sys
import threading
import time
import urllib.parse
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: W3m, un cerrojo de inicio de sesion por login de delphi_api'
LENTO = 8.0
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('api-login-por-api-135')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
SRVDIR = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRVDIR, src=exe_src)
FICHERO = os.path.join(SRVDIR, 'connections', 'apis', 'api-connections.json')
P_API = mc.puerto_libre()
PUERTO = mc.puerto_libre()
TOKEN = 'bateria-z66-token'
LLEGADAS = []
T0 = [time.time()]


class Api(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def _manda(self, estado, cuerpo):
        cuerpo = cuerpo.encode()
        self.send_response(estado)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(cuerpo)))
        self.end_headers()
        self.wfile.write(cuerpo)

    def _todo(self):
        n = int(self.headers.get('Content-Length') or 0)
        if n:
            self.rfile.read(n)
        ruta = urllib.parse.urlsplit(self.path).path
        entrada = ruta.strip('/').split('/')[0]
        LLEGADAS.append((round(time.time() - T0[0], 2), entrada, ruta))
        if ruta.endswith('/login'):
            if entrada == 'lenta':
                time.sleep(LENTO)
            elif entrada == 'media':
                time.sleep(2.0)
            return self._manda(200, json.dumps({'tok': 'tok-' + entrada}))
        if (self.headers.get('X-Sesion') or '') != 'tok-' + entrada:
            return self._manda(401, '{"e": "sin sesion"}')
        self._manda(200, json.dumps({'ok': True, 'entrada': entrada}))

    do_GET = do_POST = _todo

    def log_message(self, *a):
        pass


def entrada(nombre):
    return {'baseUrl': 'http://127.0.0.1:%d/%s' % (P_API, nombre), 'methods': ['GET', 'POST'],
            'auth': [{'type': 'header', 'name': 'X-Api-Key', 'value': 'clave-de-prueba'}],
            'login': {'method': 'POST', 'path': 'login', 'body': {'u': 'x'}, 'token': {'body': 'tok'},
                      'send': {'header': 'X-Sesion', 'prefix': ''}}}


api_srv = mc.servidor_http_de_mentira(P_API, Api)
os.makedirs(os.path.dirname(FICHERO))
with io.open(FICHERO, 'w', encoding='utf-8') as f:
    f.write(json.dumps({'api-connections': {'projects': {'s': {'apis': {
        'lenta': entrada('lenta'), 'rapida': entrada('rapida'), 'media': entrada('media')}}}}}))
with open(os.path.join(SRVDIR, 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n[Workspace.Op]\nToken=%s\nRoots=%s\nApiAllowedProjects=s\n'
            % (PUERTO, TOKEN, JAIL))
proc = mc.lanza_http(EXE, None, mc.entorno(), espera_en=PUERTO)


def pide(api, sesion, res):
    c = mc.Http(PUERTO, TOKEN, t=120)
    c.session(sesion)
    t = time.time()
    r = c.call('delphi_api', {'command': 'request', 'api': 's/' + api, 'method': 'GET', 'path': 'datos'})
    res.append((api, round(time.time() - t, 2), r))


try:
    res = []
    T0[0] = time.time()
    a = threading.Thread(target=pide, args=('lenta', 'p-lenta', res))
    a.start()
    time.sleep(1.0)
    b = threading.Thread(target=pide, args=('rapida', 'p-rapida', res))
    b.start()
    a.join(150)
    b.join(150)
    login_rapida = [t for t, e, ruta in LLEGADAS if e == 'rapida' and ruta.endswith('/login')]
    rapida = [x for x in res if x[0] == 'rapida']
    check('L1 el login de "rapida", lanzado 1 s despues del lento de "lenta", llega sin esperarlo',
          login_rapida and login_rapida[0] < LENTO / 2
          # ...con el de lenta en curso de verdad: sin el no habia a quien esperar
          and any(e == 'lenta' and ruta.endswith('/login') and t < login_rapida[0] for t, e, ruta in LLEGADAS), LLEGADAS)
    check('L1 ...y su llamada acaba antes que el login lento (y bien)',
          rapida and rapida[0][1] < LENTO / 2 and '"entrada":"rapida"' in rapida[0][2].replace(' ', ''),
          [(x[0], x[1], x[2][:160]) for x in res])

    # control: dos a la vez y sin token del MISMO login: uno lo hace y el otro, que espera en SU
    # cerrojo, encuentra el token guardado
    res2 = []
    hilos = [threading.Thread(target=pide, args=('media', 'p-m%d' % i, res2)) for i in range(2)]
    for h in hilos:
        h.start()
    for h in hilos:
        h.join(150)
    logins = [t for t, e, ruta in LLEGADAS if e == 'media' and ruta.endswith('/login')]
    check('L2 control: dos peticiones a la vez y sin token del mismo login hacen UN login, y las dos van',
          len(logins) == 1 and len(res2) == 2 and all('"entrada":"media"' in x[2].replace(' ', '') for x in res2),
          (logins, [(x[0], x[1], x[2][:120]) for x in res2]))
finally:
    proc.kill()
    api_srv.shutdown()
    mc.borra(BASE)

mc.fin(TITULO)
