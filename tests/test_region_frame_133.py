"""E2E battery for 1.33 - region measured on the image of a frame (David, 9-dic-2026).

With frame, EVERY coordinate of a call is a pixel of the image that frame came with: x,y since 1.29, and
region since 1.33. Cropping what the agent saw on a shrunk image meant dividing by the scale by hand, the
very thing CAPT-003 forbids. One converter for both tools: Lsp.InlineImages.FrameRegion, next to FramePoint.
delphi_desktop goes through a fake node and a fake paclient (nothing moves on a real desktop), delphi_adb
through a fake adb whose screen is twice its screencap (tapScale 2), so the adb side also proves that the
scale measured BEFORE the crop takes the region from screen pixels to PNG pixels.

  F0 the contract: frame names region (SP_CAPTURE_FRAME), and region of desktop says so (A0: adb's)
  F1 desktop screenshot, region + frame of a half-size image: the desktop crop is twice it
  F2 desktop tap, x,y and region on the same frame: the node gets the desktop point, the crop the region
  F3 desktop region that does not fit the image of its frame: CAPT-018, and the node does NOT run
  F4 control desktop: region without frame, in desktop pixels, as before
  A1 adb screenshot, region + frame of a full capture with tapScale 2: the PNG crop is region / 2 of the screen
  A2 adb tap measured on that crop with its frame: input tap on the screen
  A3 adb region that does not fit its frame: CAPT-018, and adb is not even launched
  A4 control adb: region without frame with tapScale 2 - the answer is the same as before the reorder
  F5 desktop region of ten digits on a frame: CAPT-018 (X + W overflowed an Integer and the check let it through;
     D7 of the 1.33 reviewers), and the node does NOT run
  F6 desktop screenshot / key with frame and no region: CAPT-019, nothing runs (it was silently ignored, even a
     malformed one; D8)
  A5 adb screenshot with frame and no region: CAPT-019, adb not even launched (D8)
  F7 desktop screenshot, region + a frame of ANOTHER desktop and no remembered size (the check before cannot
     know): the capture says DESK-039 - the note after it only looked at gestures (D13 of the 1.33 reviewers)

Usage:  python tests/test_region_frame_133.py [path-to-DelphiLspMcp.exe]
"""
import json, os, shutil, struct, zlib
import mcp_cliente as mc
from mcp_cliente import check

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..'))
BASE = mc.carpeta('region_frame_133')
SERVERDIR = os.path.join(BASE, 'server')
os.makedirs(os.path.join(SERVERDIR, 'node'))
EXE = mc.copia_exe(SERVERDIR)
for f in ('McpRunJob', 'McpRunJob.exe'):
    shutil.copy(os.path.join(REPO, 'node', f), os.path.join(SERVERDIR, 'node', f))
RUNJOB_EXE = os.path.join(SERVERDIR, 'node', 'McpRunJob.exe')
SCRATCH = os.path.join(BASE, 'scratch')
os.makedirs(SCRATCH)
PROFILE = 'regionframe133'  # SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
NOMBRE = 'NodoRegionFrame'
PRJDIR = os.path.join(BASE, 'proj')
DPROJ = os.path.join(PRJDIR, NOMBRE + '.dproj')
DEPLOY = os.path.join(SCRATCH, NOMBRE)
CAPTURA = os.path.join(DEPLOY, 'captura.png')
RECUERDO = mc.escritorio_visto(PROFILE)
if os.path.exists(RECUERDO):
    os.remove(RECUERDO)

STUB = mc.paclient_falso('region_frame_133')  # fuera de la jaula (1.27)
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

# la imagen que el agente miro: la captura de 1280x720 servida a la mitad
FRAME_MITAD = '640x360@1280x720+0+0'


def trozo(tipo, datos):
    return struct.pack('>I', len(datos)) + tipo + datos + struct.pack('>I', zlib.crc32(tipo + datos) & 0xffffffff)


def png(w, h):
    """Un PNG de verdad (gris) de w x h: el servidor lo lee, lo recorta y lo escala."""
    filas = b''.join(b'\x00' + b'\x80\x80\x80' * w for _ in range(h))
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


srv = mc.Stdio(EXE, env, nombre='region-frame', t=300)
try:
    tools = {x['name']: x for x in srv.request('tools/list', {})['result']['tools']}

    def prop(tool, p):
        return tools.get(tool, {}).get('inputSchema', {}).get('properties', {}).get(p, {}).get('description', '')
    # (delphi_adb solo se anuncia donde se declaran dispositivos: su contrato, en A0 con su servidor)
    check('F0 el contrato: el frame de delphi_desktop nombra region, y su region lo dice',
          'x,y and region are then pixels of THAT image' in prop('delphi_desktop', 'frame')
          and '(with frame, of that image)' in prop('delphi_desktop', 'region'),
          (prop('delphi_desktop', 'frame')[:120], prop('delphi_desktop', 'region')[:120]))

    r = srv.call('delphi_create', {'kind': 'project-console', 'name': NOMBRE, 'dir': PRJDIR}, t=120)
    check('preparacion: el proyecto del nodo de mentira', not mc.fallo(r), r[:200])
    open(os.path.join(PRJDIR, NOMBRE + '.dpr'), 'w', encoding='utf-8', newline='\r\n').write(
        "program %s;\n\n{$APPTYPE CONSOLE}\n\nvar\n  I: Integer;\n  S: string;\n\nbegin\n  S := '';\n"
        "  for I := 2 to ParamCount do\n    S := S + ' ' + ParamStr(I);\n  Writeln('[NODE-990] ARGS:' + S);\n"
        "  Writeln('CAPTURE=/tmp/captura.png');\n  Writeln('  1 visible windows:');\n"
        "  Writeln('  WINDOW 0 0 1280 720 Grande');\nend.\n" % NOMBRE)
    b = mc.como_json(srv.call('delphi_build', {'project': DPROJ, 'platform': 'Win64'}, t=600)) or {}
    salida = b.get('output', '')
    check('preparacion: el nodo de mentira compila', b.get('success') is True and os.path.isfile(mc.real(salida)),
          (b.get('success'), salida, b.get('errors')))
    os.makedirs(DEPLOY)
    shutil.copy(mc.real(salida), os.path.join(DEPLOY, NOMBRE + '.exe'))
    open(CAPTURA, 'wb').write(png(1280, 720))

    # F1: la region 50,25,150,100 de la imagen a la mitad es 100,50,300,200 del escritorio
    j = mc.como_json(gesto(srv, 'screenshot', region='50,25,150,100', frame=FRAME_MITAD)) or {}
    check('F1 screenshot con region+frame: el recorte del escritorio es el doble (100,50,300,200), con su origin y su frame',
          j.get('region') == '100,50,300,200' and j.get('origin') == {'x': 100, 'y': 50} and
          j.get('frame', '').startswith('300x200@300x200+100+50'), (j.get('region'), j.get('origin'), j.get('frame')))

    # F2: x,y y region del MISMO frame: el punto (100,50) de la imagen es (200,100) del escritorio
    r = gesto(srv, 'tap', x='100', y='50', region='50,25,150,100', frame=FRAME_MITAD)
    j = mc.como_json(r) or {}
    check('F2 tap con x,y y region del mismo frame: el nodo recibe "200 100", el recorte es 100,50,300,200, sin gestureNote',
          args_del_nodo(r) == '200 100' and j.get('region') == '100,50,300,200' and 'gestureNote' not in j,
          (args_del_nodo(r), j.get('region'), j.get('gestureNote')))

    # F3: 600+100 se sale de los 640 de la imagen del frame
    r = gesto(srv, 'screenshot', region='600,300,100,100', frame=FRAME_MITAD)
    check('F3 una region que no cabe en la imagen de su frame: CAPT-018, y el nodo NO corre',
          mc.abre(r, 'SR_CAPTURE_FRAME_REGION_OUT_FMT') and '640x360' in r and not args_del_nodo(r), r[:300])

    # F5: una region de diez cifras: X + W desbordaba y pasaba la comprobacion (D7)
    r = gesto(srv, 'screenshot', region='2147483000,0,2000,1', frame=FRAME_MITAD)
    check('F5 una region de diez cifras: CAPT-018 y el nodo NO corre (ROJO contra el build sin D7)',
          mc.abre(r, 'SR_CAPTURE_FRAME_REGION_OUT_FMT') and not args_del_nodo(r), r[:300])

    # F6: frame sin region en screenshot y en key (no llevan x,y): se ignoraba sin decirlo (D8)
    for orden, extra in (('screenshot', {}), ('key', {'code': 'enter'})):
        r = gesto(srv, orden, frame='esto no es un frame', **extra)
        check('F6 %s con frame y sin region: CAPT-019 y el nodo NO corre (ROJO contra el build sin D8)' % orden,
              mc.abre(r, 'SR_CAPTURE_FRAME_SIN_REGION') and not args_del_nodo(r), r[:300])

    # F7: sin tamano recordado (la comprobacion de antes no puede saberlo), un frame de otro escritorio
    if os.path.exists(RECUERDO):
        os.remove(RECUERDO)
    j = mc.como_json(gesto(srv, 'screenshot', region='50,25,150,100', frame=FRAME_MITAD + '/2560x1440')) or {}
    check('F7 region con el frame de otro escritorio y nada recordado: la captura lo dice (DESK-039; ROJO contra el '
          'build sin D13)', mc.es(j.get('gestureFrameNote', ''), 'SN_DESKTOP_REGION_OTRO_ESCRITORIO_FMT'), str(j)[:400])

    # F4: lo que ya funcionaba, sin frame, en pixeles del escritorio
    j = mc.como_json(gesto(srv, 'screenshot', region='100,50,300,200')) or {}
    check('F4 control: region sin frame, en pixeles del escritorio, como siempre',
          j.get('region') == '100,50,300,200' and j.get('frame', '').startswith('300x200@300x200+100+50'),
          (j.get('region'), j.get('frame')))
finally:
    srv.cierra()

# ---------------------------------------------------------------- delphi_adb, con tapScale 2
RAIZ_ADB = os.path.join(BASE, 'adb')
os.makedirs(RAIZ_ADB)
sc = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ_ADB}), nombre='region-frame-stubs', t=300)
try:
    ADB_IN = mc.de_mentira(sc.call, os.path.join(RAIZ_ADB, 'stubs'), 'AdbEscala',
        "  var Aqui := ExtractFilePath(ParamStr(0));\n"
        "  var A: TArray<string> := [];\n"
        "  for var I := 1 to ParamCount do\n"
        "    A := A + [ParamStr(I)];\n"
        "  if (Length(A) >= 1) and (A[0] = 'start-server') then\n"
        "    Exit;\n"
        "  TFile.AppendAllText(TPath.Combine(Aqui, 'lineas.txt'), string(GetCommandLine) + #13#10, TEncoding.UTF8);\n"
        "  var Dev := TPath.Combine(Aqui, 'Dev');\n"
        "  ForceDirectories(Dev);\n"
        "  if (Length(A) >= 2) and (A[0] = '-s') then\n"
        "    A := Copy(A, 2, MaxInt);\n"
        "  if (Length(A) >= 1) and (A[0] = 'get-state') then\n"
        "    Writeln('device')\n"
        "  else if (Length(A) >= 4) and (A[0] = 'shell') and (A[1] = 'screencap') then\n"
        "    TFile.Copy(TPath.Combine(Aqui, 'base.png'), TPath.Combine(Dev, TPath.GetFileName(A[3])), True)\n"
        "  else if (Length(A) >= 3) and (A[0] = 'pull') then\n"
        "    TFile.Copy(TPath.Combine(Dev, TPath.GetFileName(A[1])), A[2], True)\n"
        "  else if (Length(A) >= 3) and (A[0] = 'shell') and (A[1] = 'rm') then\n"
        "  begin\n"
        "    if TFile.Exists(TPath.Combine(Dev, TPath.GetFileName(A[2]))) then\n"
        "      TFile.Delete(TPath.Combine(Dev, TPath.GetFileName(A[2])));\n"
        "  end\n"
        "  else if (Length(A) >= 3) and (A[0] = 'shell') and (A[1] = 'wm') and (A[2] = 'size') then\n"
        "    Writeln('Physical size: 80x40')\n"
        "  else if (Length(A) >= 3) and (A[0] = 'shell') and (A[1] = 'wm') then\n"
        "    Writeln('Physical density: 160');\n")
finally:
    sc.cierra()
# el adb que nombra el SDK va FUERA de la jaula: uno en una carpeta que la sesion escribe no se lanza (ADB-035)
ADB = os.path.join(mc.fuera_de_la_jaula('region-frame-133'), 'AdbEscala.exe')
shutil.copy(ADB_IN, ADB)
LINEAS = os.path.join(os.path.dirname(ADB), 'lineas.txt')
open(os.path.join(os.path.dirname(ADB), 'base.png'), 'wb').write(png(40, 20))  # el PNG: la MITAD de la pantalla
APPD, _ = mc.appdata_perfil(os.path.join(BASE, 'adb-ad'), 'mcp-region-frame-133', '127.0.0.1')
mc.apunta_adb(APPD, ADB)
sa = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ_ADB, 'APPDATA': APPD, 'DELPHI_MCP_ADB_DEVICES': 'FALSO1'}),
              nombre='region-frame-adb', t=120)


def adb(**kw):
    kw.setdefault('device', 'FALSO1')
    return sa.call('delphi_adb', kw, t=60)


def ordenes():
    """Las ordenes que recibio el adb de mentira desde la ultima vez, troceadas por Windows; sin start-server."""
    if not os.path.exists(LINEAS):
        return []
    ls = open(LINEAS, encoding='utf-8-sig').read().splitlines()
    os.remove(LINEAS)
    return [a[1:] for a in (mc.argv_de_windows(l) for l in ls if l.strip()) if 'start-server' not in a]


try:
    adb_tool = next((x for x in sa.request('tools/list', {})['result']['tools'] if x['name'] == 'delphi_adb'), {})
    adb_props = adb_tool.get('inputSchema', {}).get('properties', {})
    check('A0 el contrato: el frame de delphi_adb nombra region, y su region lo dice',
          'x,y and region are then pixels of THAT image' in adb_props.get('frame', {}).get('description', '')
          and '(with frame, of that image)' in adb_props.get('region', {}).get('description', ''),
          (adb_props.get('frame', {}).get('description', '')[:120], adb_props.get('region', {}).get('description', '')[:120]))
    # la captura entera: PNG 40x20 de una pantalla 80x40 -> su frame dice 40x20@80x40
    entera = mc.como_json(adb(command='screenshot')) or {}
    check('preparacion: la captura entera trae tapScale 2 y el frame de la pantalla',
          entera.get('frame') == '40x20@80x40+0+0' and entera.get('tapScale') == {'x': 2, 'y': 2},
          (entera.get('frame'), entera.get('tapScale')))
    ordenes()
    # A1: 10,5,20,10 de esa imagen = 20,10,40,20 de la pantalla = 10,5,20,10 del PNG
    j = mc.como_json(adb(command='screenshot', region='10,5,20,10', frame=entera.get('frame', ''))) or {}
    check('A1 screenshot con region+frame y tapScale 2: el recorte del PNG 10,5,20,10, con origin, y su frame en la pantalla',
          j.get('region') == '10,5,20,10' and j.get('origin') == {'x': 10, 'y': 5} and j.get('croppedFrom') == '40x20'
          and j.get('frame') == '20x10@40x20+20+10' and j.get('tapScale') == {'x': 2, 'y': 2}, str(j)[:400])
    ordenes()
    # A2: (0,0) del recorte es (20,10) de la pantalla
    t = adb(command='tap', x=0, y=0, frame=j.get('frame', ''))
    o = ordenes()
    check('A2 un tap medido sobre ese recorte con su frame cae en la pantalla (20,10)',
          o == [['-s', 'FALSO1', 'shell', 'input', 'tap', '20', '10']], (t[:200], o))
    # A3: 30+20 se sale de los 40 de la imagen
    t = adb(command='screenshot', region='30,15,20,10', frame=entera.get('frame', ''))
    check('A3 una region que no cabe en su frame: CAPT-018, y adb ni se lanza',
          mc.abre(t, 'SR_CAPTURE_FRAME_REGION_OUT_FMT') and ordenes() == [], t[:300])
    # A5: frame sin region en screenshot (D8)
    t = adb(command='screenshot', frame=entera.get('frame', ''))
    check('A5 screenshot con frame y sin region: CAPT-019 y adb ni se lanza (ROJO contra el build sin D8)',
          mc.abre(t, 'SR_CAPTURE_FRAME_SIN_REGION') and ordenes() == [], t[:300])
    # A4: lo que ya funcionaba, sin frame: la region en pixeles del PNG, y el frame en los de la pantalla
    j = mc.como_json(adb(command='screenshot', region='10,5,20,10')) or {}
    check('A4 control: region sin frame con tapScale 2, la misma respuesta que antes del reorden',
          j.get('region') == '10,5,20,10' and j.get('origin') == {'x': 10, 'y': 5} and j.get('image') == '40x20'
          and j.get('frame') == '20x10@40x20+20+10' and mc.es(j.get('note', ''), 'SN_ADB_TAP_SCALE_FMT'), str(j)[:400])
finally:
    sa.cierra()

if os.path.exists(RECUERDO):
    os.remove(RECUERDO)
mc.borra(BASE)
mc.fin('region measured on the image of a frame, delphi_desktop and delphi_adb 1.33')
