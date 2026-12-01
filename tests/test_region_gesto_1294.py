# -*- coding: utf-8 -*-
"""1.29.4, la revision de mensajes del 23-nov (lo que le mandabamos a Hermes): los tres pasos de delphi_desktop.

  1. region= tambien en los gestos: el 23,8 % de los gestos con imagen iban seguidos de un screenshot, casi
     siempre con region, para leer un detalle. Ahora el gesto recorta la captura que VUELVE (el gesto va donde
     dicen x,y); en hover, la region del agente manda sobre el recuadro del puntero. window= sigue siendo solo de
     screenshot, y overview/status no llevan region (DESK-004).
  2. CAPT-001 ya no repite como pulsar (lo dice CAPT-003, que va con toda imagen en linea, y ahora con "never
     divide"); CAPT-016 y CAPT-017, cortas.
  3. windowsNote (DESK-006/007) solo con screenshot y overview, no con cada gesto; "windows" sigue en todos.

Sin PAServer: el paclient falso corre el lanzador real sobre un "nodo" de mentira que repite sus argumentos, dice
CAPTURE= y lista dos ventanas (el mismo banco que test_hover_1293).

  R0 el contrato: region anuncia los gestos (ROJO contra la 1.29.3: "screenshot OPTIONAL")
  R1 tap con region: el nodo recibe "600 300" (el gesto, entero); region, origin y frame del recorte; DESK-009
  R2 drag con region: los dos puntos al nodo tal cual; el recorte de la region
  R3 hover con region: manda la del agente (no el recuadro del puntero); el puntero en (100,50) del recorte
  R4 hover con region que no lo contiene: DESK-035 con sus pixeles del escritorio
  R5 window con tap, y region con overview: DESK-004, y el nodo NO corre
  R6 windowsNote: un tap trae "windows" sin su nota; screenshot la trae
  R7 en linea sin out=: CAPT-001 corta + CAPT-016, sin "measure x,y"; frameNote (CAPT-003) con "never divide"
  R8 en linea con out=: CAPT-017, sin CAPT-016
  R9 control: un tap sin region trae la captura entera
  R10 un gesto que pulsa FUERA de su region: DESK-036 con sus pixeles del escritorio (el tap de R1, y el drag
      que se suelta fuera); dentro, ninguna (R2, R11); el hover fuera (R4) se queda con la suya, sin otra
      (ROJO contra la candidata del 23-nov 18:29: el double-tap de Hermes de las 18:51 pulso fuera sin aviso)

Uso:  python tests/test_region_gesto_1294.py [ruta-a-DelphiLspMcp.exe]
"""
import os, shutil, struct, zlib
import mcp_cliente as mc
from mcp_cliente import check

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..'))
BASE = mc.carpeta('region_gesto_1294')
SERVERDIR = os.path.join(BASE, 'server')
os.makedirs(os.path.join(SERVERDIR, 'node'))
EXE = mc.copia_exe(SERVERDIR)
for f in ('McpRunJob', 'McpRunJob.exe'):
    shutil.copy(os.path.join(REPO, 'node', f), os.path.join(SERVERDIR, 'node', f))
RUNJOB_EXE = os.path.join(SERVERDIR, 'node', 'McpRunJob.exe')
SCRATCH = os.path.join(BASE, 'scratch')
os.makedirs(SCRATCH)
PROFILE = 'region1294'  # SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
NOMBRE = 'NodoRegion'
PRJDIR = os.path.join(BASE, 'proj')
DPROJ = os.path.join(PRJDIR, NOMBRE + '.dproj')
DEPLOY = os.path.join(SCRATCH, NOMBRE)
CAPTURA = os.path.join(DEPLOY, 'captura.png')
RECUERDO = mc.escritorio_visto(PROFILE)
if os.path.exists(RECUERDO):
    os.remove(RECUERDO)

STUB = mc.paclient_falso('region_gesto_1294')  # fuera de la jaula (1.27)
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


srv = mc.Stdio(EXE, env, nombre='region', t=300)
try:
    tools = srv.request('tools/list', {})['result']['tools']
    d = next((x for x in tools if x['name'] == 'delphi_desktop'), {})
    region_desc = d.get('inputSchema', {}).get('properties', {}).get('region', {}).get('description', '')
    check('R0 el contrato: region anuncia los gestos (ROJO: "screenshot OPTIONAL")',
          region_desc.startswith('screenshot and every gesture OPTIONAL') and 'Not with window' in region_desc,
          region_desc[:200])

    r = srv.call('delphi_create', {'kind': 'project-console', 'name': NOMBRE, 'dir': PRJDIR}, t=120)
    check('preparacion: el proyecto del nodo de mentira', not mc.fallo(r), r[:200])
    open(os.path.join(PRJDIR, NOMBRE + '.dpr'), 'w', encoding='utf-8', newline='\r\n').write(
        "program %s;\n\n{$APPTYPE CONSOLE}\n\nvar\n  I: Integer;\n  S: string;\n\nbegin\n  S := '';\n"
        "  for I := 2 to ParamCount do\n    S := S + ' ' + ParamStr(I);\n  Writeln('[NODE-990] ARGS:' + S);\n"
        "  Writeln('CAPTURE=/tmp/captura.png');\n  Writeln('  2 visible windows:');\n"
        "  Writeln('  WINDOW 0 0 1280 720 Grande');\n  Writeln('  WINDOW 1000 330 165 59 Tip');\nend.\n" % NOMBRE)
    b = mc.como_json(srv.call('delphi_build', {'project': DPROJ, 'platform': 'Win64'}, t=600)) or {}
    salida = b.get('output', '')
    check('preparacion: el nodo de mentira compila', b.get('success') is True and os.path.isfile(mc.real(salida)),
          (b.get('success'), salida, b.get('errors')))
    os.makedirs(DEPLOY)
    shutil.copy(mc.real(salida), os.path.join(DEPLOY, NOMBRE + '.exe'))
    open(CAPTURA, 'wb').write(png(1280, 720))

    r = gesto(srv, 'tap', x='600', y='300', region='100,50,300,200')
    j = mc.como_json(r) or {}
    check('R1 tap con region: el gesto entero al nodo ("600 300"), y vuelve el recorte con su origin, su frame y DESK-009',
          args_del_nodo(r) == '600 300' and j.get('region') == '100,50,300,200' and
          j.get('origin') == {'x': 100, 'y': 50} and j.get('frame', '').startswith('300x200@300x200+100+50') and
          mc.es(j.get('note', ''), 'SN_ADBLINUX_CROP_NOTE_FMT') and len(j.get('windows', [])) == 2,
          (args_del_nodo(r), j.get('region'), j.get('origin'), j.get('frame'), j.get('note', '')[:60]))
    nota = j.get('gestureNote', '')
    check('R10a el tap de R1 pulso (600,300), fuera de 100,50,300,200: DESK-036 con esos pixeles del escritorio',
          mc.es(nota, 'SN_DESKTOP_GESTO_FUERA_FMT') and nota.startswith('[DESK-036] tap acted at (600,300)'), nota)

    r = gesto(srv, 'drag', x='10', y='20', tox='400', toy='300', region='0,0,640,360')
    j = mc.como_json(r) or {}
    check('R2 drag con region: los dos puntos al nodo tal cual, y el recorte de la region',
          args_del_nodo(r).endswith('10 20 400 300') and j.get('region') == '0,0,640,360' and
          j.get('frame', '').startswith('640x360@640x360+0+0') and 'gestureNote' not in j,
          (args_del_nodo(r), j.get('region'), j.get('frame'), j.get('gestureNote')))

    r = gesto(srv, 'drag', x='10', y='20', tox='700', toy='500', region='0,0,640,360')
    j = mc.como_json(r) or {}
    nota = j.get('gestureNote', '')
    check('R10b drag que empieza dentro y se suelta fuera (700,500): DESK-036 con donde se suelta',
          args_del_nodo(r).endswith('10 20 700 500') and mc.es(nota, 'SN_DESKTOP_GESTO_FUERA_FMT') and
          nota.startswith('[DESK-036] drag acted at (700,500)'), (args_del_nodo(r), nota))

    j = mc.como_json(gesto(srv, 'double-tap', x='150', y='100', region='100,50,300,200')) or {}
    check('R11 double-tap dentro de su region: sin gestureNote', j.get('region') == '100,50,300,200' and
          'gestureNote' not in j, (j.get('region'), j.get('gestureNote')))

    r = gesto(srv, 'hover', x='100', y='50', region='0,0,400,300')
    j = mc.como_json(r) or {}
    nota = j.get('hoverNote', '')
    check('R3 hover con region: manda la del agente (no el recuadro 0,0,580,210 del puntero); puntero en (100,50)',
          args_del_nodo(r) == 'pasa 100 50' and j.get('region') == '0,0,400,300' and
          mc.es(nota, 'SN_DESKTOP_HOVER_FMT') and '(100,50)' in nota, (args_del_nodo(r), j.get('region'), nota[:80]))

    r = gesto(srv, 'hover', x='100', y='50', region='500,400,200,100')
    j = mc.como_json(r) or {}
    nota = j.get('hoverNote', '')
    check('R4 hover con una region que no lo contiene: DESK-035 con sus pixeles del escritorio (100,50)',
          args_del_nodo(r) == 'pasa 100 50' and j.get('region') == '500,400,200,100' and
          mc.es(nota, 'SN_DESKTOP_HOVER_FUERA_FMT') and '(100,50)' in nota and 'gestureNote' not in j,
          (j.get('region'), nota[:100], j.get('gestureNote')))

    r = gesto(srv, 'tap', x='600', y='300', window='Grande')
    r2 = gesto(srv, 'overview', region='0,0,100,100')
    check('R5 window con tap y region con overview: DESK-004, y el nodo no corre',
          mc.abre(r, 'SR_ADBLINUX_CROP_ONLY_SHOT') and not args_del_nodo(r) and
          mc.abre(r2, 'SR_ADBLINUX_CROP_ONLY_SHOT') and not args_del_nodo(r2), (r[:200], r2[:200]))

    j = mc.como_json(gesto(srv, 'tap', x='600', y='300')) or {}
    j2 = mc.como_json(gesto(srv, 'screenshot')) or {}
    check('R6 windowsNote: el tap trae "windows" sin su nota; screenshot la trae (DESK-006/007)',
          len(j.get('windows', [])) == 2 and 'windowsNote' not in j and len(j2.get('windows', [])) == 2 and
          (mc.es(j2.get('windowsNote', ''), 'SN_DESKTOP_WINDOWS_WIN') or
           mc.es(j2.get('windowsNote', ''), 'SN_DESKTOP_WINDOWS_LINUX')), (sorted(j), j2.get('windowsNote', '')[:80]))

    r = srv.call('delphi_desktop', {'command': 'tap', 'profile': PROFILE, 'project': DPROJ, 'x': '600', 'y': '300',
                                    'inline': True}, t=240)
    j = mc.como_json(r) or {}
    nota = j.get('inlineNote', '')
    check('R7 en linea sin out=: CAPT-001 corta + CAPT-016, sin "measure x,y"; frameNote con "never divide"',
          mc.es(nota, 'SN_CAPTURE_INLINE_NOTE_FMT') and mc.es(nota, 'SN_CAPTURE_TEMPORAL_CONSUMIDO') and
          'measure x,y' not in nota and mc.es(j.get('frameNote', ''), 'SN_CAPTURE_FRAME_NOTE') and
          'never divide' in j.get('frameNote', ''), (nota, j.get('frameNote', '')[:200]))

    r = srv.call('delphi_desktop', {'command': 'tap', 'profile': PROFILE, 'project': DPROJ, 'x': '600', 'y': '300',
                                    'inline': True, 'out': os.path.join(BASE, 'mia.png')}, t=240)
    j = mc.como_json(r) or {}
    nota = j.get('inlineNote', '')
    check('R8 en linea con out=: CAPT-017 y nada de CAPT-016',
          mc.es(nota, 'SN_CAPTURE_INLINE_NOTE_FMT') and mc.es(nota, 'SN_CAPTURE_OUT_SE_QUEDA') and
          not mc.es(nota, 'SN_CAPTURE_TEMPORAL_CONSUMIDO'), nota)

    j = mc.como_json(gesto(srv, 'tap', x='600', y='300')) or {}
    check('R9 control: un tap sin region trae la captura entera',
          'region' not in j and 'origin' not in j and j.get('frame', '').startswith('1280x720@1280x720+0+0') and
          'gestureNote' not in j,
          (j.get('frame'), sorted(j)))
finally:
    srv.cierra()

if os.path.exists(RECUERDO):
    os.remove(RECUERDO)
mc.borra(BASE)
mc.fin('delphi_desktop: region en los gestos y notas de captura mas cortas 1.29.4')
