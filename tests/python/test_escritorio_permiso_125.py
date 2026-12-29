# -*- coding: utf-8 -*-
"""V90: ver y actuar en un escritorio es un permiso por HOST, con su propio sitio.

Era una entrada por NOMBRE (McpDesktopNode) en RemoteRunProjects, una lista de rutas de proyectos: un permiso
disfrazado de proyecto, que ademas no distinguia destinos ni ver de teclear, y que `all` concedia sin nombrarlo.
Ahora DesktopAllowedHosts (ver y actuar) y DesktopViewHosts (screenshot y status), por el host del perfil, y hacen
falta ademas de RemoteHosts, que dice a donde llega un perfil. Contra paclient_stub, sin red ni escritorio: lo que se
mide es la puerta, asi que un gesto que la pasa puede fallar despues por cualquier otra cosa.

Sin escritorio DE VERDAD desde el 23-nov-2026: los perfiles de prueba son Win64 y el stub arrancaba el lanzador real
con el nodo real, en ESTA maquina - tap y double-tap en (1,1), "hola" e Intro en el escritorio de quien corriera la
bateria (David: desmaximizaba la ventana que tenia delante). Ahora la scratch lleva _sin_trabajos, el modo del stub
para esto (recibe los ficheros y no arranca nada), y cada gesto que pasa la puerta tiene que volver con su E0003.

Usage:  python tests/python/test_escritorio_permiso_125.py [path-to-DelphiLspMcp.exe]
"""
import os, shutil
import mcp_cliente as mc
from mcp_cliente import check

NIEGA = 'SR_DESKTOP_HOST_DENIED_FMT'
HERE = os.path.dirname(os.path.abspath(__file__))
BASE = mc.carpeta('escritorio-permiso-125')
RAIZ = os.path.join(BASE, 'raiz')
os.makedirs(RAIZ)
SCRATCH = os.path.join(BASE, 'scratch')
os.makedirs(SCRATCH)
# un destino que recibe los ficheros y donde NADA arranca (paclient_stub): ni un gesto en el escritorio de esta maquina
open(os.path.join(SCRATCH, '_sin_trabajos'), 'w').write('x')
STUB = mc.paclient_falso('escritorio_permiso_125')  # el de la casa (revisor de baterias de la 1.27)
# 192.0.2.x (TEST-NET): nada los marca, contesta el stub
HOSTS = {'actua': '192.0.2.10', 'mira': '192.0.2.11', 'nada': '192.0.2.12'}
for perfil, host in HOSTS.items():
    AD, _ = mc.appdata_perfil(BASE, perfil, host)
BASE_ENV = {'DELPHI_MCP_ROOTS': RAIZ, 'APPDATA': AD, 'DELPHI_MCP_PACLIENT': STUB, 'MCP_STUB_SCRATCH': SCRATCH,
            'MCP_STUB_LOG': os.path.join(BASE, 'paclient.log'), 'DELPHI_MCP_ALLOW_REMOTE_RUN': '1',
            'DELPHI_MCP_REMOTE_HOSTS': '*'}
# key con un NOMBRE de tecla: con code=1 pasaba la puerta y lo negaba DESK-010 despues, y "pasa la puerta"
# salia verde sobre esa negativa (revisor de baterias de la 1.27, medido con el log del stub)
# (double-tap, C1 de la 1.29.1: un gesto, del lado cerrado de la puerta como los demas: un host que solo mira lo niega;
# y la rueda, scroll, D19 de la 1.29.3; y hover, D20: mover el puntero de otro tambien es actuar)
GESTOS = {'tap': {'x': '1', 'y': '1'}, 'double-tap': {'x': '1', 'y': '1'}, 'scroll': {'x': '1', 'y': '1', 'clicks': '1'},
          'hover': {'x': '1', 'y': '1'},
          'type': {'text': 'hola'},
          'key': {'code': 'enter'}, 'overview': {},
          # raise (1.30): subir la ventana de otro tambien es actuar
          'raise': {'window': 'x'}}
VER = {'status': {}, 'screenshot': {'out': os.path.join(RAIZ, 'c.png'), 'inline': False}}
N = [0]


def servidor(extra):
    N[0] += 1
    d = os.path.join(BASE, 'srv%d' % N[0])
    exe = mc.copia_exe(d)
    mc.nodo_junto(d, mc.NODOS)   # con el nodo de escritorio: _sin_trabajos, nada arranca
    return mc.Stdio(exe, mc.entorno(dict(BASE_ENV, **extra)), nombre='escritorio', t=120)


def pide(s, cmd, perfil, args=None, proyecto=''):
    a = dict({'command': cmd, 'profile': perfil}, **(args or {}))
    if proyecto:
        a['project'] = proyecto
    return s.call('delphi_desktop', a, 120)


def llamadas_al_stub():
    """Las lineas del log del paclient de mentira: una por llamada (MCP_STUB_LOG)."""
    try:
        with open(BASE_ENV['MCP_STUB_LOG'], encoding='utf-8') as f:
            return len(f.readlines())
    except OSError:
        return 0


def pasa(t_y_antes):
    """Paso la puerta: sin su negativa Y la orden llego al destino (el stub anoto una llamada mas).
    'No sale la negativa' a secas lo daba tambien un INTERNAL o la negativa de otra puerta antes de
    esta (revisor de baterias de la 1.27)."""
    t, antes = t_y_antes
    return not mc.es(t, NIEGA) and llamadas_al_stub() > antes


def pide_contando(s, cmd, perfil, args=None, proyecto=''):
    antes = llamadas_al_stub()
    return pide(s, cmd, perfil, args, proyecto), antes


s = servidor({'DELPHI_MCP_DESKTOP_HOSTS': HOSTS['actua'] + ', OTRO.example', 'DELPHI_MCP_DESKTOP_VIEW_HOSTS': HOSTS['mira']})
try:
    for cmd, args in list(VER.items()) + list(GESTOS.items()):
        ta = pide_contando(s, cmd, 'actua', args)
        check('un host de DesktopAllowedHosts: %s pasa la puerta' % cmd, pasa(ta), ta[0][:300])
        if cmd in GESTOS:
            check('...y %s no arranca nada en ESTA maquina: su trabajo lo niega el stub (E0003)' % cmd,
                  'E0003' in ta[0], ta[0][:300])
    for cmd, args in VER.items():
        ta = pide_contando(s, cmd, 'mira', args)
        check('un host de DesktopViewHosts: %s pasa la puerta' % cmd, pasa(ta), ta[0][:300])
    for cmd, args in GESTOS.items():
        t, antes = pide_contando(s, cmd, 'mira', args)
        check('un host de DesktopViewHosts: %s se niega, sin una sola llamada al destino' % cmd, mc.es(t, NIEGA) and 'act on' in t
              and HOSTS['mira'] in t and llamadas_al_stub() == antes, t[:300])
    for cmd, args in list(VER.items()) + list(GESTOS.items()):
        t, antes = pide_contando(s, cmd, 'nada', args)
        check('un host de ninguna lista: %s se niega, sin una sola llamada al destino' % cmd,
              mc.es(t, NIEGA) and llamadas_al_stub() == antes, t[:300])
    t = pide(s, 'status', 'nada')
    check('la negativa dice que escribir y donde', all(x in t for x in ('DesktopAllowedHosts', 'DesktopViewHosts', 'settings.ini', 'see')), t[:400])
finally:
    s.cierra()

# lo de antes ya no concede: ni el nombre del nodo ni el comodin de los proyectos
for valor in ('McpDesktopNode', 'all', '*'):
    s = servidor({'DELPHI_MCP_REMOTE_RUN_PROJECTS': valor})
    try:
        t = pide(s, 'status', 'actua')
        check('RemoteRunProjects=%s ya no da el escritorio' % valor, mc.es(t, NIEGA) and 'no longer' in t, t[:300])
    finally:
        s.cierra()

# el comodin de las listas de hosts, como en las otras cuatro
s = servidor({'DELPHI_MCP_DESKTOP_VIEW_HOSTS': '*'})
try:
    ta = pide_contando(s, 'status', 'nada')
    check('DesktopViewHosts=*: mira en cualquiera', pasa(ta), ta[0][:300])
    t, antes = pide_contando(s, 'tap', 'nada', GESTOS['tap'])
    check('...y sigue sin actuar', mc.es(t, NIEGA) and llamadas_al_stub() == antes, t[:300])
finally:
    s.cierra()
s = servidor({'DELPHI_MCP_DESKTOP_HOSTS': '*'})
try:
    ta = pide_contando(s, 'tap', 'nada', GESTOS['tap'])
    check('DesktopAllowedHosts=*: actua en cualquiera', pasa(ta), ta[0][:300])
    check('...sin arrancar nada en ESTA maquina (E0003 del stub)', 'E0003' in ta[0], ta[0][:300])
finally:
    s.cierra()

# RemoteHosts sigue haciendo falta: son dos preguntas
s = servidor({'DELPHI_MCP_REMOTE_HOSTS': '192.0.2.99', 'DELPHI_MCP_DESKTOP_HOSTS': HOSTS['actua']})
try:
    t = pide(s, 'status', 'actua')
    check('en DesktopAllowedHosts y no en RemoteHosts: se niega por RemoteHosts', mc.es(t, 'SR_PASERVER_HOST_DENIED_FMT'), t[:300])
finally:
    s.cierra()

# project= (desarrollar el nodo) tambien pasa por el host: el escritorio es el mismo
P = os.path.join(RAIZ, 'Nodo.dproj')
with open(P, 'w', encoding='utf-8') as f:
    f.write('<Project/>')
s = servidor({'DELPHI_MCP_REMOTE_RUN_PROJECTS': P, 'DELPHI_MCP_DESKTOP_HOSTS': HOSTS['actua'], 'DELPHI_MCP_DESKTOP_VIEW_HOSTS': HOSTS['mira']})
try:
    t = pide(s, 'status', 'nada', proyecto=P)
    check('project= en un host sin permiso: se niega', mc.es(t, NIEGA), t[:300])
    ta = pide_contando(s, 'status', 'actua', proyecto=P)
    check('project= en un host con permiso: pasa la puerta', pasa(ta), ta[0][:300])
    # ...y project= ejecuta ese proyecto en el destino: no es mirar, aunque el comando sea status
    t = pide(s, 'status', 'mira', proyecto=P)
    check('project= en un host de ninguna lista de actuar: se niega', mc.es(t, NIEGA) and 'act on' in t, t[:300])
    # remote-run es otra pregunta: el proyecto, no el escritorio
    t = s.call('delphi_paserver', {'command': 'remote-run', 'profile': 'nada', 'project': P}, 120)
    check('remote-run no pide el permiso del escritorio', not mc.es(t, NIEGA), t[:300])
    # ...y sin proyecto sigue pidiendolo: quitar el nodo de esa puerta no le abre un hueco
    t = s.call('delphi_paserver', {'command': 'remote-run', 'profile': 'actua'}, 120)
    check('remote-run sin project sigue negado', mc.rechazado(t) and not mc.es(t, NIEGA), t[:300])
finally:
    s.cierra()
mc.borra(BASE)
mc.fin('desktop permission 1.25 battery')
