# -*- coding: utf-8 -*-
"""1.30: delphi_desktop command=raise - la ventana cuyo titulo contiene window=, al frente y con el foco.

El gesto lo hace el nodo (Mld.X11.Subir por EWMH en Linux, Mld.Win.Subir en Windows; medido en vivo en un GNOME
con Xwayland y en un Windows 11 el 30-nov). Aqui, sin PAServer, lo del SERVIDOR: lo que compone para el nodo, lo
que niega antes de correrlo y lo que hace con lo que el nodo contesta. El paclient falso corre el lanzador real
sobre un "nodo" de mentira que repite sus argumentos, dice CAPTURE= y lista dos ventanas (el banco de
test_region_gesto_1294); con "sube Nadie" contesta lo que el nodo de verdad contesta cuando no hay tal ventana.

  R0 el contrato: command anuncia raise; window lo dice REQUIRED con raise; DESK-011 lo lista
  R1 raise window=Grande: el nodo recibe "sube Grande"; vuelve la captura ENTERA (sin region ni origin), con
     "windows" y sin windowsNote (es un gesto)
  R2 raise sin window: DESK-037, y el nodo NO corre
  R3 raise con x: el parametro que no va (DESK-025), y el nodo no corre
  R4 raise con region y window: DESK-003, y el nodo no corre
  R5 el NOT_FOUND del nodo (NODE-058) va a "error": la llamada fallo
  R6 lo que ya funcionaba: screenshot window=tip recorta a la ventana "Tip" (el juez del titulo, ahora
     TituloCasa, sin distinguir mayusculas), y window= con tap sigue siendo DESK-004
  R7 un titulo con comilla viaja codificado (TextoParaElNodo), nunca tal cual

Uso:  python tests/test_raise_130.py [ruta-a-DelphiLspMcp.exe]
"""
import os, shutil, struct, zlib
import mcp_cliente as mc
from mcp_cliente import check

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..'))
BASE = mc.carpeta('raise_130')
SERVERDIR = os.path.join(BASE, 'server')
os.makedirs(os.path.join(SERVERDIR, 'node'))
EXE = mc.copia_exe(SERVERDIR)
for f in ('McpRunJob', 'McpRunJob.exe'):
    shutil.copy(os.path.join(REPO, 'node', f), os.path.join(SERVERDIR, 'node', f))
RUNJOB_EXE = os.path.join(SERVERDIR, 'node', 'McpRunJob.exe')
SCRATCH = os.path.join(BASE, 'scratch')
os.makedirs(SCRATCH)
PROFILE = 'raise130'  # SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
NOMBRE = 'NodoSube'
PRJDIR = os.path.join(BASE, 'proj')
DPROJ = os.path.join(PRJDIR, NOMBRE + '.dproj')
DEPLOY = os.path.join(SCRATCH, NOMBRE)
CAPTURA = os.path.join(DEPLOY, 'captura.png')
RECUERDO = mc.escritorio_visto(PROFILE)
if os.path.exists(RECUERDO):
    os.remove(RECUERDO)

STUB = mc.paclient_falso('raise_130')  # fuera de la jaula (1.27)
env = mc.entorno()
env['DELPHI_MCP_ROOTS'] = BASE
env['DELPHI_MCP_PACLIENT'] = STUB
env['MCP_STUB_SCRATCH'] = SCRATCH
env['MCP_STUB_RUNJOB_EXE'] = RUNJOB_EXE
env['DELPHI_MCP_ALLOW_REMOTE_RUN'] = '1'
env['DELPHI_MCP_REMOTE_RUN_PROJECTS'] = DPROJ
env['DELPHI_MCP_DESKTOP_HOSTS'] = '*'
_ad, _host = mc.appdata_perfil(BASE, PROFILE, '127.0.0.1')
env['APPDATA'] = _ad
env['DELPHI_MCP_REMOTE_HOSTS'] = _host


def png(w, h):
    """Un PNG de verdad (gris) de w x h: el servidor lo lee, lo recorta y lo escala."""
    filas = b''.join(b'\x00' + b'\x80\x80\x80' * w for _ in range(h))

    def trozo(tipo, datos):
        return struct.pack('>I', len(datos)) + tipo + datos + struct.pack('>I', zlib.crc32(tipo + datos) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n' + trozo(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) +
            trozo(b'IDAT', zlib.compress(filas, 6)) + trozo(b'IEND', b''))


def gesto(srv, cmd, **extra):
    a = {'command': cmd, 'profile': PROFILE, 'project': DPROJ, 'inline': False, 'out': os.path.join(BASE, 'g.png')}
    a.update(extra)
    return srv.call('delphi_desktop', a, t=240)


def args_del_nodo(r):
    """Lo que el nodo de mentira recibio, de su linea ARGS: en la respuesta ('' si el nodo no corrio)."""
    for linea in r.replace('\\n', '\n').replace('\\r', '\n').splitlines():
        if 'ARGS:' in linea:
            return linea.split('ARGS:', 1)[1].split('"')[0].strip()
    return ''


def corrio(r):
    """Si el nodo de mentira llego a correr: su linea ARGS esta en la respuesta, con o sin argumentos."""
    return 'ARGS:' in r


srv = mc.Stdio(EXE, env, nombre='raise', t=300)
try:
    tools = srv.request('tools/list', {})['result']['tools']
    props = next((x for x in tools if x['name'] == 'delphi_desktop'), {}).get('inputSchema', {}).get('properties', {})
    cmd_desc = props.get('command', {}).get('description', '')
    win_desc = props.get('window', {}).get('description', '')
    r = srv.call('delphi_desktop', {'command': 'subir', 'profile': PROFILE})
    check('R0 el contrato: command anuncia raise, window lo dice REQUIRED con raise, y DESK-011 lo lista',
          '| raise (' in cmd_desc and 'raise REQUIRED' in win_desc and mc.abre(r, 'SR_ADBLINUX_CMD') and
          ' raise,' in r, (cmd_desc[:120], win_desc[-140:], r[:200]))

    r = srv.call('delphi_create', {'kind': 'project-console', 'name': NOMBRE, 'dir': PRJDIR}, t=120)
    check('preparacion: el proyecto del nodo de mentira', not mc.fallo(r), r[:200])
    open(os.path.join(PRJDIR, NOMBRE + '.dpr'), 'w', encoding='utf-8', newline='\r\n').write(
        "program %s;\n\n{$APPTYPE CONSOLE}\n\nvar\n  I: Integer;\n  S: string;\n\nbegin\n  S := '';\n"
        "  for I := 2 to ParamCount do\n    S := S + ' ' + ParamStr(I);\n  Writeln('[NODE-990] ARGS:' + S);\n"
        "  if Pos('sube Nadie', S) > 0 then\n"
        "    Writeln('  [NODE-058 NOT_FOUND] No window has \"Nadie\" in its title (the list comes with the capture)');\n"
        "  Writeln('CAPTURE=/tmp/captura.png');\n  Writeln('  2 visible windows:');\n"
        "  Writeln('  WINDOW 0 0 1280 720 Grande');\n  Writeln('  WINDOW 1000 330 165 59 Tip');\nend.\n" % NOMBRE)
    b = mc.como_json(srv.call('delphi_build', {'project': DPROJ, 'platform': 'Win64'}, t=600)) or {}
    salida = b.get('output', '')
    check('preparacion: el nodo de mentira compila', b.get('success') is True and os.path.isfile(mc.real(salida)),
          (b.get('success'), salida, b.get('errors')))
    os.makedirs(DEPLOY)
    shutil.copy(mc.real(salida), os.path.join(DEPLOY, NOMBRE + '.exe'))
    open(CAPTURA, 'wb').write(png(1280, 720))

    r = gesto(srv, 'raise', window='Grande')
    j = mc.como_json(r) or {}
    check('R1 raise window=Grande: el nodo recibe "sube Grande" y vuelve la captura ENTERA con "windows", sin su nota',
          args_del_nodo(r) == 'sube Grande' and not mc.fallo(r) and 'error' not in j and
          'region' not in j and 'origin' not in j and j.get('frame', '').startswith('1280x720@1280x720+0+0') and
          len(j.get('windows', [])) == 2 and 'windowsNote' not in j,
          (args_del_nodo(r), j.get('error'), j.get('frame'), sorted(j)))

    r = gesto(srv, 'raise')
    check('R2 raise sin window: DESK-037, y el nodo no corre', mc.abre(r, 'SR_DESKTOP_RAISE_NEEDWINDOW') and
          not corrio(r), r[:200])

    r = gesto(srv, 'raise', window='Grande', x='10')
    check('R3 raise con x: el parametro que no va, y el nodo no corre',
          mc.abre(r, 'SR_DESKTOP_NO_VA_CON_COMANDO_FMT') and '"x"' in r and not corrio(r), r[:240])

    r = gesto(srv, 'raise', window='Grande', region='0,0,100,100')
    check('R4 raise con region: DESK-003 (window ya es la ventana que se sube), y el nodo no corre',
          mc.abre(r, 'SR_ADBLINUX_REGION_OR_WINDOW') and not corrio(r), r[:200])

    r = gesto(srv, 'raise', window='Nadie')
    j = mc.como_json(r) or {}
    check('R5 el NOT_FOUND del nodo (NODE-058) va a "error": la llamada fallo',
          args_del_nodo(r).startswith('sube Nadie') and j.get('error', '').startswith('[NODE-058 NOT_FOUND]') and
          mc.fallo(r), (args_del_nodo(r), j.get('error'), r[:200]))

    j = mc.como_json(gesto(srv, 'screenshot', window='tip')) or {}
    r2 = gesto(srv, 'tap', x='1', y='1', window='Grande')
    check('R6 lo que ya funcionaba: screenshot window=tip recorta a "Tip" (sin mayusculas), y window con tap: DESK-004',
          j.get('origin') == {'x': 1000, 'y': 330} and j.get('frame', '').startswith('165x59@') and
          mc.abre(r2, 'SR_ADBLINUX_CROP_ONLY_SHOT') and not corrio(r2), (j.get('origin'), j.get('frame'), r2[:200]))

    # la salida del nodo, ya leida del JSON: en el texto crudo la comilla llega escapada
    j = mc.como_json(gesto(srv, 'raise', window='Gran"de 50%')) or {}
    recibido = ''.join(l.split('ARGS:', 1)[1].strip() for l in j.get('nodeOutput', '').splitlines() if 'ARGS:' in l)
    check('R7 un titulo con comilla y % viaja codificado (%22, %25), nunca tal cual',
          recibido == 'sube Gran%22de 50%25', (recibido, j.get('nodeOutput', '')[:200]))
finally:
    srv.cierra()

if os.path.exists(RECUERDO):
    os.remove(RECUERDO)
mc.borra(BASE)
mc.fin('delphi_desktop: command=raise 1.30')
