# -*- coding: utf-8 -*-
"""W23 de la 1.35: un gesto de delphi_desktop dice como DATO si la pantalla cambio.

De 2.936 toques el 3 % eran repetidos, y un drag costo 11 minutos sin saber si habia hecho algo. Los dos nodos
comparan la captura de antes del gesto con la de despues (Lsp.Png: CambioEntrePixeles, y PixelesDePng en Linux) y lo
dicen en una linea del protocolo (CHANGED=, Lsp.TextoDelNodo); el servidor la da como screenChanged, changedPixels y
changedBox (x,y,w,h, lo que lee region=). Aqui lo del SERVIDOR, con el banco de test_desktop_1301: un nodo de mentira
que dice CAPTURE=, dos ventanas y, segun el gesto, su CHANGED=. Sin PAServer ni escritorio. La comparacion de los
nodos la miden las pruebas de la casa (LspTests.Images: el lector de pixeles contra el de la VCL) y el vivo.

  C1 tap con CHANGED de 1234 pixeles: screenChanged true, changedPixels 1234, changedBox "10,20,300,40" y la linea no
     llega al agente en nodeOutput (ROJO contra b3855afd: sin screenChanged)
  C2 tap con CHANGED de 0: screenChanged false y ni changedPixels ni changedBox (ROJO: sin screenChanged)
  C3 control: un nodo que no lo dice (uno de antes): ni screenChanged, ni error
  C4 changedBox se le puede dar a region= tal cual: un screenshot con ella recorta a ese rectangulo

Uso:  python tests/python/test_pantalla_cambio_135.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit, os, shutil, struct, zlib
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('pantalla_cambio_135')
atexit.register(mc.borra, BASE)  # tambien si algo revienta a medias
SERVERDIR = os.path.join(BASE, 'server')
EXE = mc.copia_exe(SERVERDIR)
RUNJOB_EXE = mc.nodo_junto(SERVERDIR)
SCRATCH = os.path.join(BASE, 'scratch')
os.makedirs(SCRATCH)
PROFILE = 'cambio135'  # SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
NOMBRE = 'NodoCambio'
PRJDIR = os.path.join(BASE, 'proj')
DPROJ = os.path.join(PRJDIR, NOMBRE + '.dproj')
DEPLOY = os.path.join(SCRATCH, NOMBRE)
CAPTURA = os.path.join(DEPLOY, 'captura.png')
RECUERDO = mc.escritorio_visto(PROFILE)
if os.path.exists(RECUERDO):
    os.remove(RECUERDO)

STUB = mc.paclient_falso('pantalla_cambio_135')  # fuera de la jaula (1.27)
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


def gesto(srv, cmd, t=240, **extra):
    a = {'command': cmd, 'profile': PROFILE, 'project': DPROJ, 'inline': False, 'out': os.path.join(BASE, 'g.png')}
    a.update(extra)
    return srv.call('delphi_desktop', a, t=t)


def corrio(r):
    """Si el nodo de mentira llego a correr: su linea ARGS esta en la respuesta."""
    return 'ARGS:' in r


def corto(t):
    return ' '.join(str(t).split())[:400]


srv = mc.Stdio(EXE, env, nombre='pantalla-cambio-135', t=400)
try:
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': NOMBRE, 'dir': PRJDIR}, t=120)
    check('preparacion: el proyecto del nodo de mentira', not mc.fallo(r), r[:200])
    # tap 5 5: cambio de 1234 pixeles; tap 6 6: nada cambio; tap 7 7: un nodo que no lo dice
    open(os.path.join(PRJDIR, NOMBRE + '.dpr'), 'w', encoding='utf-8', newline='\r\n').write(
        "program %s;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils;\n\nvar\n  I: Integer;\n  S: string;\n\n"
        "begin\n  S := '';\n  for I := 2 to ParamCount do\n    S := S + ' ' + ParamStr(I);\n"
        "  Writeln('[NODE-990] ARGS:' + Copy(S, 1, 40));\n"
        "  Writeln('CAPTURE=/tmp/captura.png');\n"
        "  if Pos(' 5 5', S) = 1 then\n    Writeln('  CHANGED=1234 10 20 300 40');\n"
        "  if Pos(' 6 6', S) = 1 then\n    Writeln('  CHANGED=0 0 0 0 0');\n"
        "  Writeln('  2 visible windows:');\n"
        "  Writeln('  WINDOW 0 0 1280 720 Grande');\n  Writeln('  WINDOW 1000 330 165 59 Tip');\n"
        "end.\n" % NOMBRE)
    b = mc.como_json(srv.call('delphi_build', {'project': DPROJ, 'platform': 'Win64'}, t=600)) or {}
    salida = b.get('output', '')
    check('preparacion: el nodo de mentira compila', b.get('success') is True and os.path.isfile(mc.real(salida)),
          (b.get('success'), salida, b.get('errors')))
    os.makedirs(DEPLOY)
    shutil.copy(mc.real(salida), os.path.join(DEPLOY, NOMBRE + '.exe'))
    open(CAPTURA, 'wb').write(png(1280, 720))

    # ------------------------------------------------------------------ C1
    r = gesto(srv, 'tap', x='5', y='5')
    j = mc.como_json(r) or {}
    check('C1 tap con CHANGED de 1234: screenChanged true, changedPixels 1234 y changedBox "10,20,300,40" '
          '(ROJO contra b3855afd: sin screenChanged)',
          corrio(r) and j.get('screenChanged') is True and j.get('changedPixels') == 1234 and
          j.get('changedBox') == '10,20,300,40', (sorted(j), j.get('screenChanged'), j.get('changedBox')))
    check('C1b la linea CHANGED= no le llega al agente en nodeOutput (va en screenChanged)',
          'CHANGED=' not in r, corto(j.get('nodeOutput', '')))

    # ------------------------------------------------------------------ C2
    r = gesto(srv, 'tap', x='6', y='6')
    j = mc.como_json(r) or {}
    check('C2 tap con CHANGED de 0: screenChanged false, sin changedPixels ni changedBox (ROJO: sin screenChanged)',
          corrio(r) and j.get('screenChanged') is False and 'changedPixels' not in j and 'changedBox' not in j,
          (sorted(j), j.get('screenChanged')))

    # ------------------------------------------------------------------ C3
    r = gesto(srv, 'tap', x='7', y='7')
    j = mc.como_json(r) or {}
    check('C3 control: un nodo que no lo dice (uno de antes): ni screenChanged ni error, con su captura',
          corrio(r) and 'screenChanged' not in j and 'error' not in j and j.get('frame', '').startswith('1280x720@'),
          (sorted(j), j.get('error')))

    # ------------------------------------------------------------------ C4
    r = gesto(srv, 'screenshot', region='10,20,300,40')
    j = mc.como_json(r) or {}
    check('C4 changedBox va tal cual a region=: el screenshot recorta a 300x40',
          corrio(r) and not mc.fallo(r) and j.get('frame', '').startswith('300x40@'), (sorted(j), j.get('frame')))
finally:
    srv.cierra()

if os.path.exists(RECUERDO):
    os.remove(RECUERDO)
mc.borra(BASE)
mc.fin('delphi_desktop 1.35 (W23): screenChanged, lo que un gesto cambio en la pantalla')
