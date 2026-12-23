# -*- coding: utf-8 -*-
"""1.30.1: delphi_desktop - lo que el servidor hace con la salida del nodo (F3) y el plazo y el tope de type (F4).

El banco de test_raise_130: el paclient falso corre el lanzador real sobre un "nodo" de mentira que repite sus
argumentos, dice CAPTURE= y lista dos ventanas. Sin PAServer ni escritorio: lo del SERVIDOR.

  F3 un gesto cuyo nodo dice CAPTURE= y DESPUES "Could not capture:" (lo que escribe ahora el nodo de Linux cuando
     falla la captura de despues del gesto): sin captura, y el motivo en screenshotError; el gesto si se hizo (sin
     "error"). El nodo callaba y el servidor tomaba el ultimo CAPTURE=, el de ANTES del gesto, con ok
  F3b control: el mismo gesto sin esa linea trae su captura
  F4 type a un destino LINUX de un texto de mas caracteres de los que caben (el tope sale del de remote-run, del
     plazo del nodo y de lo que tarda una pulsacion del nodo de Linux: NodeProtocolo.inc): DESK-038, y el nodo NO
     corre. F4c control: con el tope justo, no es DESK-038. El tope se juzga antes de ejecutar nada, asi que basta
     un perfil Linux64 sin nodo
  F4w el mismo texto a un destino WINDOWS corre: su nodo manda el texto entero de una vez (SendInput), sin pausa
     por tecla, y ni el tope ni el plazo largo son suyos. El tope se le aplicaba tambien (revisores de la 1.30.1)
  F5 (ronda 7) type con una sola coordenada: DESK-013, y el nodo no corre (antes la ignoraba y tecleaba en el foco)
  Lo que NO mide: que el plazo de Linux crezca con el texto (PlazoDeType). El nodo de mentira es de Windows y el
     paclient falso no corre uno de Linux: se mide en vivo contra un escritorio Linux (2-dic, plan-1-30-1)

Uso:  python tests/test_desktop_1301.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit, os, shutil, struct, zlib
import mcp_cliente as mc
from mcp_cliente import check

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..'))
BASE = mc.carpeta('desktop_1301')
atexit.register(mc.borra, BASE)  # tambien si algo revienta a medias
SERVERDIR = os.path.join(BASE, 'server')
EXE = mc.copia_exe(SERVERDIR)
RUNJOB_EXE = mc.nodo_junto(SERVERDIR)
SCRATCH = os.path.join(BASE, 'scratch')
os.makedirs(SCRATCH)
PROFILE = 'desk1301'  # SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
PROFILE_LINUX = 'desk1301l'  # el destino Linux64 de F4: el tope se juzga antes de ejecutar
NOMBRE = 'NodoParche'
PRJDIR = os.path.join(BASE, 'proj')
DPROJ = os.path.join(PRJDIR, NOMBRE + '.dproj')
DEPLOY = os.path.join(SCRATCH, NOMBRE)
CAPTURA = os.path.join(DEPLOY, 'captura.png')
RECUERDO = mc.escritorio_visto(PROFILE)
if os.path.exists(RECUERDO):
    os.remove(RECUERDO)

# el tope de type, de las constantes de las que sale (nunca copiado)
MS_TECLA = mc.entero_del_fuente('DesktopNode/NodeProtocolo.inc', 'NODO_MS_POR_TECLA')
PLAZO = mc.entero_del_fuente('Server/Mcp.Tools.Desktop.pas', 'PLAZO_DEL_NODO_MS')
TOPE_RR = int(mc.cadena_del_fuente('Server/Lsp.Texts.pas', 'TOPE_REMOTE_RUN'))
TOPE_TYPE = (TOPE_RR - PLAZO) // (2 * MS_TECLA)

STUB = mc.paclient_falso('desktop_1301')  # fuera de la jaula (1.27)
env = mc.entorno()
env['DELPHI_MCP_ROOTS'] = BASE
env['DELPHI_MCP_PACLIENT'] = STUB
env['MCP_STUB_SCRATCH'] = SCRATCH
env['MCP_STUB_RUNJOB_EXE'] = RUNJOB_EXE
env['DELPHI_MCP_ALLOW_REMOTE_RUN'] = '1'
env['DELPHI_MCP_REMOTE_RUN_PROJECTS'] = DPROJ
env['DELPHI_MCP_DESKTOP_HOSTS'] = '*'
_ad, _host = mc.appdata_perfil(BASE, PROFILE, '127.0.0.1')
mc.appdata_perfil(BASE, PROFILE_LINUX, '127.0.0.1', 'Linux64')
env['APPDATA'] = _ad
env['DELPHI_MCP_REMOTE_HOSTS'] = _host


def png(w, h):
    """Un PNG de verdad (gris) de w x h: el servidor lo lee, lo recorta y lo escala."""
    filas = b''.join(b'\x00' + b'\x80\x80\x80' * w for _ in range(h))

    def trozo(tipo, datos):
        return struct.pack('>I', len(datos)) + tipo + datos + struct.pack('>I', zlib.crc32(tipo + datos) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n' + trozo(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) +
            trozo(b'IDAT', zlib.compress(filas, 6)) + trozo(b'IEND', b''))


def gesto(srv, cmd, t=240, **extra):
    a = {'command': cmd, 'profile': PROFILE, 'project': DPROJ, 'inline': False, 'out': os.path.join(BASE, 'g.png')}
    a.update(extra)
    return srv.call('delphi_desktop', a, t=t)


def corrio(r):
    """Si el nodo de mentira llego a correr: su linea ARGS esta en la respuesta."""
    return 'ARGS:' in r


def corto(t):
    return ' '.join(str(t).split())[:300]


srv = mc.Stdio(EXE, env, nombre='desktop-1301', t=400)
try:
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': NOMBRE, 'dir': PRJDIR}, t=120)
    check('preparacion: el proyecto del nodo de mentira', not mc.fallo(r), r[:200])
    # el tap en 5,5 hace lo que el nodo de Linux cuando falla la captura de DESPUES del gesto: ya dijo la de
    # antes y ahora dice que no pudo
    open(os.path.join(PRJDIR, NOMBRE + '.dpr'), 'w', encoding='utf-8', newline='\r\n').write(
        "program %s;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils;\n\nvar\n  I: Integer;\n  S: string;\n\n"
        "begin\n  S := '';\n  for I := 2 to ParamCount do\n    S := S + ' ' + ParamStr(I);\n"
        "  Writeln('[NODE-990] ARGS:' + Copy(S, 1, 40));\n"
        "  Writeln('CAPTURE=/tmp/captura.png');\n  Writeln('  2 visible windows:');\n"
        "  Writeln('  WINDOW 0 0 1280 720 Grande');\n  Writeln('  WINDOW 1000 330 165 59 Tip');\n"
        "  if Pos(' 5 5', S) = 1 then\n    Writeln('  Could not capture: el portal dijo que no (sonda F3)');\n"
        "end.\n" % NOMBRE)
    b = mc.como_json(srv.call('delphi_build', {'project': DPROJ, 'platform': 'Win64'}, t=600)) or {}
    salida = b.get('output', '')
    check('preparacion: el nodo de mentira compila', b.get('success') is True and os.path.isfile(mc.real(salida)),
          (b.get('success'), salida, b.get('errors')))
    os.makedirs(DEPLOY)
    shutil.copy(mc.real(salida), os.path.join(DEPLOY, NOMBRE + '.exe'))
    open(CAPTURA, 'wb').write(png(1280, 720))

    # ------------------------------------------------------------------ F3
    r = gesto(srv, 'tap', x='5', y='5')
    j = mc.como_json(r) or {}
    check('F3 CAPTURE= y despues "Could not capture:": sin captura, el motivo en screenshotError, y el gesto hecho',
          corrio(r) and 'frame' not in j and 'sonda F3' in j.get('screenshotError', '') and 'error' not in j,
          (sorted(j), j.get('screenshotError'), j.get('error')))
    r = gesto(srv, 'tap', x='6', y='6')
    j = mc.como_json(r) or {}
    check('F3b control: el mismo gesto sin esa linea trae su captura y no screenshotError',
          corrio(r) and j.get('frame', '').startswith('1280x720@') and 'screenshotError' not in j and
          'error' not in j,
          (sorted(j), j.get('screenshotError')))

    # ------------------------------------------------------------------ F4
    r = gesto(srv, 'type', profile=PROFILE_LINUX, text='a' * (TOPE_TYPE + 1))
    check('F4 type a Linux de %d caracteres (tope %d): DESK-038, y el nodo no corre' % (TOPE_TYPE + 1, TOPE_TYPE),
          mc.abre(r, 'SR_DESKTOP_TYPE_LARGO_FMT') and not corrio(r), corto(r))
    r = gesto(srv, 'type', profile=PROFILE_LINUX, text='b' * TOPE_TYPE)
    check('F4c control: a Linux con el tope justo (%d), no es DESK-038' % TOPE_TYPE,
          mc.no_es(r, 'SR_DESKTOP_TYPE_LARGO_FMT'), corto(r))
    print('F4c', corto(r))
    r = gesto(srv, 'type', text='a' * (TOPE_TYPE + 1), x='7', y='7')
    check('F4w el mismo texto (%d caracteres) a Windows: el nodo corre, sin tope' % (TOPE_TYPE + 1),
          corrio(r) and not mc.fallo(r) and not mc.abre(r, 'SR_DESKTOP_TYPE_LARGO_FMT'), corto(r))

    # F5 (ronda 7, revisor del paisaje C): type con UNA sola coordenada no la ignora en silencio (tecleaba donde
    # estuviera el foco): DESK-013, y el nodo no corre, como en delphi_adb type
    r = gesto(srv, 'type', text='hola', x='7')
    check('F5 type con x y sin y: DESK-013 y el nodo no corre (ROJO: tecleaba donde estuviera el foco)',
          mc.abre(r, 'SR_DESKTOP_NEEDXY_FMT') and not corrio(r), corto(r))
finally:
    srv.cierra()

if os.path.exists(RECUERDO):
    os.remove(RECUERDO)
mc.borra(BASE)
mc.fin('delphi_desktop 1.30.1: la captura que falla tras el gesto, y el plazo y el tope de type')
