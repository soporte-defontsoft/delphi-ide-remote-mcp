# -*- coding: utf-8 -*-
"""Q2 de la 1.40: delphi_desktop mas rapido - lo que hace el SERVIDOR con un destino Linux.

Sin PAServer ni escritorio: el paclient falso (tests/python/paclient_stub.py) corre el lanzador real sobre un "nodo" de
mentira (un programa de consola que apunta los argumentos que recibe y deja una imagen que ya estaba hecha), puesto en
node\\ con el nombre del de Linux. Por eso lleva _nodo_de_escritorio en la scratch: ese nodo no mueve nada.

  E1  la primera llamada sube el nodo, el lanzador que reside a su lado y el sello de los DOS
  E2  las demas no suben el lanzador (3 MB por gesto): el .job y un guion fijo; y la salida y la imagen bajan en un
      solo viaje (ROJO en la 1.39.0: McpRunJob entero cada vez, y dos --get como poco)
  E3  la captura que el agente ve entera se le pide al nodo YA reducida a su maxwidth, y el frame es del escritorio
  E4  sin maxwidth, al ancho de la casa y sin pasar de su superficie, que es lo que cuesta a un modelo
  E5  region=: el trozo se le pide al nodo, y viaja solo el (ROJO en la 1.40.0-r1: la pantalla entera, para recortarla
      aqui); con out=, a toda su resolucion. E5b window=: lo mismo, por su titulo. E5c lo que el nodo no puede recortar
      (la ventana no esta, la region cae fuera) llega entero y lo dice el servidor, como siempre
  E6  out=: entera, el fichero es del agente; E7 hover: entera (el recorte del puntero); con region=, su trozo
  E8  un gesto medido sobre la imagen reducida cae en su pixel del escritorio
  E9  status corre el nodo sin orden: cuenta tambien las manos
  E10 el residente no esta en el destino: se vuelve a subir a su sitio, la captura sale y el nodo corre UNA vez; y la
      siguiente ya lo encuentra
  E11 paclient se corta mientras el lanzador espera: el trabajo corrio, y no se dice que no se pudo mandar
  E12 el destino se limpia, sin hacer esperar a quien pidio la captura
  E14 un gesto medido sobre una ventana (su frame) la devuelve otra vez: se le pide al nodo (--mismo=), y si el nodo
      manda la pantalla entera porque algo cambio fuera, se dice (ROJO en la 1.40.0-r2: siempre entera); key y un type
      sin x,y lo aceptan (key contestaba CAPT-019); con out= o inline=false, entera
  E15 lo que se teclea sin frame devuelve la ventana del foco (--mismo=foco)
  E13 mientras OTRO compila, una captura no espera a que acabe (ROJO en la 1.40.0-r2: se colocaba en la casa del
      servidor con el cerrojo de escritura, que el build tiene de principio a fin)

Uso:  python tests/python/test_escritorio_rapido_140.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit, glob, hashlib, os, shutil, struct, threading, time, zlib
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('escritorio_rapido_140')
atexit.register(mc.borra, BASE)
SERVERDIR = os.path.join(BASE, 'server')
EXE = mc.copia_exe(SERVERDIR)
RUNJOB_EXE = mc.nodo_junto(SERVERDIR)
SCRATCH = os.path.join(BASE, 'scratch')
os.makedirs(SCRATCH)
open(os.path.join(SCRATCH, '_nodo_de_escritorio'), 'w').write('de mentira: no toca el escritorio')
PERFIL = 'rapido140'
RECUERDO = mc.escritorio_visto(PERFIL)
if os.path.exists(RECUERDO):
    os.remove(RECUERDO)
ALLI = os.path.join(SCRATCH, 'McpDesktopNode')
LOG = os.path.join(BASE, 'stub.log')
PRJ = os.path.join(BASE, 'proj')
DPROJ = os.path.join(PRJ, 'NodoFalso.dproj')

env = mc.entorno()
env['DELPHI_MCP_ROOTS'] = BASE
env['DELPHI_MCP_PACLIENT'] = mc.paclient_falso('escritorio_rapido_140')
env['MCP_STUB_SCRATCH'] = SCRATCH
env['MCP_STUB_RUNJOB_EXE'] = RUNJOB_EXE
env['MCP_STUB_LOG'] = LOG
env['DELPHI_MCP_ALLOW_REMOTE_RUN'] = '1'
env['DELPHI_MCP_DESKTOP_HOSTS'] = '*'
env['APPDATA'], env['DELPHI_MCP_REMOTE_HOSTS'] = mc.appdata_perfil(BASE, PERFIL, '127.0.0.1', 'Linux64')

W, H = 3440, 1440


def png(w, h):
    filas = (b'\x00' + b'\x40\x80\xc0' * w) * h

    def trozo(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n' + trozo(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) +
            trozo(b'IDAT', zlib.compress(filas, 1)) + trozo(b'IEND', b''))


def tamano(b):
    return struct.unpack('>II', b[16:24]) if b[:4] == b'\x89PNG' else None


def lineas(p):
    return open(p, encoding='utf-8', errors='replace').read().splitlines() if os.path.exists(p) else []


def pide(srv, **kw):
    """La llamada, lo que se le mando a paclient y los argumentos con los que corrio el nodo, una lista por vez."""
    a, n = len(lineas(LOG)), len(lineas(os.path.join(ALLI, 'nodo.log')))
    m = srv.call_msg('delphi_desktop', dict({'command': 'screenshot', 'profile': PERFIL}, **kw), t=120)
    r = mc.texto(m)
    return (r, mc.como_json(r) or {}, mc.imagenes(m), lineas(LOG)[a:],
            [x.split('|') if x else [] for x in lineas(os.path.join(ALLI, 'nodo.log'))[n:]])


def puts(pet):
    return [x for x in pet if '--put=' in x]


srv = mc.Stdio(EXE, env, nombre='rapido-140', t=240)
try:
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'NodoFalso', 'dir': PRJ}, t=120)
    open(os.path.join(PRJ, 'NodoFalso.dpr'), 'w', encoding='utf-8', newline='\r\n').write(
        "program NodoFalso;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils, System.IOUtils;\n\nvar\n"
        "  Aqui, Todo, Ancho, Trozo, De: string;\n  I: Integer;\nbegin\n  Aqui := ExtractFilePath(ParamStr(0));\n"
        "  Todo := '';\n  Ancho := '';\n  for I := 2 to ParamCount do\n  begin\n    if I > 2 then\n"
        "      Todo := Todo + '|';\n    Todo := Todo + ParamStr(I);\n    if ParamStr(I).StartsWith('--ancho=') then\n"
        "      Ancho := ParamStr(I).Substring(8);\n"
        "    if ParamStr(I).StartsWith('--trozo=') then\n      Trozo := ParamStr(I).Substring(8);\n"
        "    if ParamStr(I).StartsWith('--ventana=') then\n      Trozo := '100 100 800 600';\n"
        "    if ParamStr(I).StartsWith('--mismo=') then\n      Trozo := ParamStr(I).Substring(8);\n"
        "    if Trozo = 'foco' then\n      Trozo := '100 100 800 600';\n  end;\n"
        # un gesto que cambia algo fuera de donde se midio: entera, y lo que cambio
        "  if Todo.Contains('--mismo=') and Todo.EndsWith('fuera') then\n  begin\n    Trozo := '';\n"
        "    Writeln('  CHANGED=9000 0 0 900 900');\n  end;\n"
        # como el de verdad: un trozo que cae fuera o una ventana que no esta, la pantalla entera y sin su linea
        "  if Trozo.StartsWith('9000') or Todo.Contains('--ventana=otra') then\n  begin\n"
        "    Trozo := '';\n    Ancho := '';\n  end;\n"
        "  TFile.AppendAllText(Aqui + 'nodo.log', Todo + #10);\n"
        "  De := Aqui + 'entera.png';\n  if Trozo <> '' then\n    De := Aqui + 'trozo-' + Ancho + '.png'\n"
        "  else if Ancho <> '' then\n    De := Aqui + 'peq-' + Ancho + '.png';\n"
        "  TFile.Copy(De, Aqui + 'captura.png', True);\n  Writeln('CAPTURE=/x/McpDesktopNode/captura.png');\n"
        "  if (Ancho <> '') or (Trozo <> '') then\n    Writeln('  SCREEN=3440 1440');\n"
        "  if Trozo <> '' then\n    Writeln('  CROP=' + Trozo);\n  Writeln('  1 visible windows:');\n"
        "  Writeln('  WINDOW 100 100 800 600 La \"app');\nend.\n")
    b = mc.como_json(srv.call('delphi_build', {'project': DPROJ, 'platform': 'Win64'}, t=600)) or {}
    check('preparacion: el nodo de mentira compila', b.get('success') is True, (r[:200], b.get('errors')))
    shutil.copy(mc.real(b.get('output', '')), os.path.join(SERVERDIR, 'node', 'McpDesktopNode'))
    os.makedirs(ALLI)
    for nombre, w in (('entera', W), ('peq-300', 300), ('peq-1280', 1280)):
        open(os.path.join(ALLI, nombre + '.png'), 'wb').write(png(w, round(H * w / W)))
    for ancho, w, h in (('300', 200, 100), ('', 200, 100), ('1280', 200, 100), ('400', 400, 300)):
        open(os.path.join(ALLI, 'trozo-%s.png' % ancho), 'wb').write(png(w, h))

    def sha(n):
        return hashlib.sha256(open(os.path.join(SERVERDIR, 'node', n), 'rb').read()).hexdigest()

    # ------------------------------------------------------------------ E1, E4
    r, j, im, pet, arg = pide(srv)
    sello = ' '.join(lineas(os.path.join(ALLI, 'node.ver'))).strip().lstrip('\ufeff').lower()
    check('E1 la primera sube el nodo, su lanzador y el sello de los dos, y trae la captura',
          j.get('nodeDeploy') == 'deployed' and 'frame' in j and sello == sha('McpDesktopNode') + ' ' + sha('McpRunJob') and
          sum(1 for x in puts(pet) if x.count(',McpDesktopNode,1,McpRunJob')) == 1, (r[:300], sello, puts(pet)))
    check('E4 sin maxwidth, al ancho de la casa (1280), y el frame es del escritorio',
          arg == [['--ancho=1280', '--pixeles=786432', 'mira']] and
          j.get('frame') == '1280x536@3440x1440+0+0/3440x1440' and
          [tamano(x) for x in im] == [(1280, 536)], (arg, j.get('frame'), [tamano(x) for x in im]))

    # ------------------------------------------------------------------ E2, E3
    r, j, im, pet, arg = pide(srv, maxwidth=300)
    guiones = [x for x in puts(pet) if ',McpDesktopNode,5,run-' in x]
    gets = [x for x in pet if '--get=' in x]
    check('E2 la segunda no sube el lanzador: el .job y el guion (ROJO en la 1.39.0)',
          len(puts(pet)) == 2 and len(guiones) == 1 and not any('McpRunJob' in x for x in puts(pet)), puts(pet))
    check('E2b la salida y la imagen, en UN viaje (ROJO en la 1.39.0)',
          len(gets) == 1 and '.out,' in gets[0] and 'McpDesktopNode/captura.png,' in gets[0], gets)
    check('E3 maxwidth=300 se le pide al nodo, y la imagen llega tal cual con el frame del escritorio',
          arg == [['--ancho=300', 'mira']] and j.get('frame') == '300x126@3440x1440+0+0/3440x1440' and
          j.get('inlineScale') == 0.087 and [tamano(x) for x in im] == [(300, 126)],
          (arg, j.get('frame'), j.get('inlineScale'), [tamano(x) for x in im]))
    FRAME = j.get('frame')

    # ------------------------------------------------------------------ E5, E6, E7
    r, j, im, pet, arg = pide(srv, region='10,20,200,100', maxwidth=300)
    check('E5 region=: el trozo se le pide al nodo y llega tal cual, con el frame de siempre (ROJO en la r1)',
          arg == [['--trozo=10 20 200 100', '--ancho=300', 'mira']] and
          j.get('frame') == '200x100@200x100+10+20/3440x1440' and j.get('region') == '10,20,200,100' and
          j.get('croppedFrom') == '3440x1440' and j.get('inlineScale') == 1 and
          [tamano(x) for x in im] == [(200, 100)], (arg, j.get('frame'), r[:400]))
    SALT = os.path.join(BASE, 'trozo.png')
    r, j, im, pet, arg = pide(srv, region='10,20,200,100', out=SALT, maxwidth=300)
    check('E5a con out=, sin reducir: el fichero es el trozo a toda su resolucion',
          arg == [['--trozo=10 20 200 100', 'mira']] and os.path.exists(SALT) and
          tamano(open(SALT, 'rb').read(24)) == (200, 100), (arg, r[:300]))
    r, j, im, pet, arg = pide(srv, window='la "app', maxwidth=400)
    check('E5b window=: por su titulo, comilla incluida, ya recortada y reducida; el frame cubre la ventana (ROJO en la r1)',
          arg == [['--ventana=la %22app', '--ancho=400', 'mira']] and
          j.get('frame') == '400x300@800x600+100+100/3440x1440' and j.get('region') == '100,100,800,600' and
          j.get('inlineScale') == 0.5 and [tamano(x) for x in im] == [(400, 300)], (arg, j.get('frame'), r[:400]))
    FV = j.get('frame')
    r, j, im, pet, arg = pide(srv, window='otra', maxwidth=300)
    check('E5c la ventana que no esta: el nodo la manda entera y lo dice el servidor', len(arg) == 1 and
          mc.es(r, 'SR_ADBLINUX_WINDOW_NOMATCH_FMT'), (arg, r[:300]))
    r, j, im, pet, arg = pide(srv, region='9000,0,50,50', maxwidth=300)
    check('E5d la region que cae fuera, igual', len(arg) == 1 and mc.es(r, 'SN_CAPT_RECORTE_FUERA_CAPTURA_FMT'),
          (arg, r[:300]))
    r, j, im, pet, arg = pide(srv, command='tap', x='200', y='150', frame=FV, region='0,0,100,50')
    check('E5e un toque medido sobre la ventana reducida cae en su pixel, y su region= tambien se le pide al nodo',
          len(arg) == 1 and arg[0][:2] == ['--trozo=100 100 200 100', '--ancho=1280'] and
          abs(int(arg[0][-2]) - 500) <= 2 and abs(int(arg[0][-1]) - 400) <= 2, (arg, r[:300]))
    SAL = os.path.join(BASE, 'mia.png')
    r, j, im, pet, arg = pide(srv, out=SAL, maxwidth=300)
    check('E6 out=: entera, y el fichero mide lo que el escritorio',
          arg == [['mira']] and os.path.exists(SAL) and tamano(open(SAL, 'rb').read(24)) == (W, H) and
          j.get('frame') == FRAME, (arg, j.get('frame'), r[:200]))
    r, j, im, pet, arg = pide(srv, command='hover', x='500', y='400', maxwidth=300)
    check('E7 hover: entera, que su respuesta es el recorte del puntero',
          len(arg) == 1 and not any(x.startswith('--') for x in arg[0]) and arg[0][-2:] == ['500', '400'], arg)
    r, j, im, pet, arg = pide(srv, command='hover', x='500', y='400', region='10,20,200,100', maxwidth=300)
    check('E7b hover con region=: su trozo', len(arg) == 1 and arg[0][0] == '--trozo=10 20 200 100' and
          arg[0][-2:] == ['500', '400'] and [tamano(x) for x in im] == [(200, 100)], (arg, r[:300]))

    # ------------------------------------------------------------------ E8, E9
    r, j, im, pet, arg = pide(srv, command='tap', x='150', y='63', frame=FRAME, maxwidth=300)
    check('E8 un toque medido sobre la reducida cae en su pixel del escritorio, y la opcion va delante',
          len(arg) == 1 and arg[0][0] == '--ancho=300' and
          abs(int(arg[0][1]) - 1720) <= 6 and abs(int(arg[0][2]) - 720) <= 6, arg)
    r, j, im, pet, arg = pide(srv, command='status')
    check('E9 status corre el nodo sin orden ni opciones, y no baja la imagen',
          arg == [[]] and j.get('reachable') is True and not any('captura.png' in x for x in pet), (arg, pet, r[:200]))

    # ------------------------------------------------------------------ E14
    MIO = '--mismo=100 100 800 600'
    r, j, im, pet, arg = pide(srv, command='tap', x='200', y='150', frame=FV)
    check('E14 un toque medido sobre una ventana: se le pide ese trozo otra vez, y su frame es el de la ventana (ROJO en la r2)',
          len(arg) == 1 and arg[0][:3] == [MIO, '--ancho-mismo=400', '--ancho=1280'] and
          j.get('region') == '100,100,800,600' and
          (j.get('frame') or '').endswith('@800x600+100+100/3440x1440') and mc.es(j.get('note'), 'SN_DESKTOP_EL_MISMO_TROZO'),
          (arg, j.get('frame'), j.get('note'), r[:200]))
    r, j, im, pet, arg = pide(srv, command='type', text='fuera', frame=FV)
    check('E14b un type sin x,y con ese frame, que cambia algo fuera: la pantalla entera, y se dice por que',
          len(arg) == 1 and arg[0][0] == MIO and j.get('frame') == '1280x536@3440x1440+0+0/3440x1440' and
          mc.es(j.get('note'), 'SN_DESKTOP_CAMBIO_FUERA'), (arg, j.get('frame'), j.get('note'), r[:200]))
    r, j, im, pet, arg = pide(srv, command='key', code='tab', frame=FV)
    check('E14c key con el frame de la ventana: vale, y la devuelve (contestaba CAPT-019)',
          len(arg) == 1 and arg[0][0] == MIO and (j.get('frame') or '').endswith('@800x600+100+100/3440x1440'),
          (arg, r[:300]))
    r, j, im, pet, arg = pide(srv, command='key', code='tab', frame=FV, maxwidth=300)
    check('E14g con maxwidth, el que pide ahora y no el de la imagen en que midio',
          len(arg) == 1 and arg[0][:2] == [MIO, '--ancho=300'], arg)
    r, j, im, pet, arg = pide(srv, command='key', code='tab', frame=FV.replace('/3440x1440', '/1920x1080'))
    check('E14h una tecla con el frame de OTRO escritorio: se manda, y vuelve el escritorio entero',
          len(arg) == 1 and arg[0][0] == '--ancho=1280' and j.get('frame') == '1280x536@3440x1440+0+0/3440x1440',
          (arg, r[:300]))
    r, j, im, pet, arg = pide(srv, command='key', code='tab', frame='uno')
    check('E14d key con un frame que no lo es: se niega, y el nodo no corre',
          arg == [] and mc.es(r, 'SR_CAPTURE_FRAME_BAD_FMT'), (arg, r[:300]))
    r, j, im, pet, arg = pide(srv, command='key', code='tab')
    check('E15 una tecla sin decir sobre que imagen: vuelve la ventana del foco, y se dice (ROJO en la r2: entera)',
          len(arg) == 1 and arg[0][:2] == ['--mismo=foco', '--ancho=1280'] and
          (j.get('frame') or '').endswith('@800x600+100+100/3440x1440') and
          mc.es(j.get('note'), 'SN_DESKTOP_VENTANA_DEL_FOCO'), (arg, j.get('frame'), j.get('note'), r[:200]))
    r, j, im, pet, arg = pide(srv, command='type', text='hola', x='5', y='6')
    check('E15b un type con x,y del escritorio y sin frame: entera, como un toque', len(arg) == 1 and
          arg[0][0] == '--ancho=1280' and j.get('frame') == '1280x536@3440x1440+0+0/3440x1440', (arg, r[:200]))
    SALG = os.path.join(BASE, 'gesto.png')
    r, j, im, pet, arg = pide(srv, command='tap', x='200', y='150', frame=FV, out=SALG)
    check('E14e con out=, la captura entera, que es un fichero suyo', len(arg) == 1 and
          not any(x.startswith('--') for x in arg[0]) and tamano(open(SALG, 'rb').read(24)) == (W, H), (arg, r[:300]))
    r, j, im, pet, arg = pide(srv, command='tap', x='150', y='63', frame=FRAME)
    check('E14f medido sobre la pantalla entera: entera, como siempre', len(arg) == 1 and arg[0][0] == '--ancho=1280' and
          j.get('frame') == '1280x536@3440x1440+0+0/3440x1440' and j.get('note') is None, (arg, j.get('note')))

    # ------------------------------------------------------------------ E10, E11
    for p in glob.glob(os.path.join(ALLI, 'McpRunJob*')):
        os.remove(p)
    r, j, im, pet, arg = pide(srv, maxwidth=300)
    check('E10 sin el residente en el destino: se vuelve a subir, sale la captura y el nodo corre UNA vez',
          'frame' in j and len(arg) == 1 and sum(1 for x in puts(pet) if ',McpDesktopNode,1,McpRunJob' in x) == 1,
          (r[:200], arg, puts(pet)))
    r, j, im, pet, arg = pide(srv, maxwidth=300)
    check('E10b y la siguiente ya lo encuentra: el .job y el guion, nada mas',
          'frame' in j and len(arg) == 1 and len(puts(pet)) == 2, (arg, puts(pet)))
    open(os.path.join(SCRATCH, '_corta_al_volver'), 'w').write('x')
    r, j, im, pet, arg = pide(srv, maxwidth=300)
    check('E11 paclient se corta mientras espera: el trabajo corrio y la captura sale, una vez',
          'frame' in j and len(arg) == 1 and not mc.fallo(r) and
          not os.path.exists(os.path.join(SCRATCH, '_corta_al_volver')), (r[:300], arg))

    # ------------------------------------------------------------------ E12
    def sobra():
        return glob.glob(os.path.join(ALLI + '.jobs', '*.out')) + glob.glob(os.path.join(ALLI, 'run-*'))
    fin = time.time() + 20
    while sobra() and time.time() < fin:
        time.sleep(0.2)
    check('E12 el destino queda limpio, aunque nadie lo espere', not sobra(), sobra())

    # ------------------------------------------------------------------ E13
    LENTO = os.path.join(BASE, 'lento')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'Lento', 'dir': LENTO}, t=120)
    unidades = ['ULento%d' % k for k in range(8)]
    for u in unidades:
        cuerpo = ''.join('procedure P%d(var X: Integer);\r\nbegin\r\n%send;\r\n\r\n' % (p, '  X := X * 3 + 1;\r\n' * 1000)
                         for p in range(40))
        open(os.path.join(LENTO, u + '.pas'), 'w', encoding='ascii', newline='').write(
            'unit %s;\r\n\r\ninterface\r\n\r\n%s\r\nimplementation\r\n\r\n%send.\r\n' %
            (u, ''.join('procedure P%d(var X: Integer);\r\n' % p for p in range(40)), cuerpo))
    open(os.path.join(LENTO, 'Lento.dpr'), 'w', encoding='ascii', newline='').write(
        'program Lento;\r\n\r\n{$APPTYPE CONSOLE}\r\n\r\nuses\r\n%s;\r\n\r\nbegin\r\nend.\r\n' %
        ',\r\n'.join("  %s in '%s.pas'" % (u, u) for u in unidades))
    # por HTTP, que es donde dos agentes trabajan a la vez, y con su workspace
    open(os.path.join(SERVERDIR, 'settings.ini'), 'w').write(
        '[Workspace.Rapido]\nToken=rapido-140\nRoots=%s\nAllowRemoteRun=1\nRemoteHosts=127.0.0.1\n'
        'DesktopAllowedHosts=*\n' % BASE)
    PUERTO = mc.puerto_libre()
    web = mc.lanza_http(EXE, PUERTO, dict(env, DELPHI_MCP_BIND_IP='127.0.0.1'))
    try:
        cli = mc.Http(PUERTO, 'rapido-140', t=240)
        cli.session('rapido-140')
        cli.call('delphi_desktop', {'command': 'screenshot', 'profile': PERFIL}, t=120)  # el nodo, ya puesto
        fin_build = []

        def compila():
            x = cli.call('delphi_build', {'project': os.path.join(LENTO, 'Lento.dproj'), 'platform': 'Win64'}, t=240)
            fin_build.append((time.time(), mc.como_json(x) or {}, x))
        hilo = threading.Thread(target=compila)
        t0 = time.time()
        hilo.start()
        capturas = []
        time.sleep(1.0)
        while hilo.is_alive() and len(capturas) < 3:
            a = time.time()
            x = cli.call('delphi_desktop', {'command': 'screenshot', 'profile': PERFIL, 'maxwidth': 300}, t=120)
            capturas.append((a, time.time(), 'frame' in (mc.como_json(x) or {}), x[:200]))
        hilo.join()
        tb, jb, xb = fin_build[0]
        check('E13 preparacion: el build ajeno compila y dura', jb.get('success') is True and tb - t0 > 2.5,
              (round(tb - t0, 1), xb[:300]))
        check('E13 una captura a medio build ajeno llega ANTES de que acabe (ROJO en la r2)',
              bool(capturas) and capturas[0][2] and capturas[0][1] < tb - 0.3,
              ('build %.1f s' % (tb - t0), [('%.1f a %.1f' % (a - t0, b - t0), ok, y) for a, b, ok, y in capturas]))
    finally:
        mc.mata_y_recoge(web)
finally:
    srv.cierra()

if os.path.exists(RECUERDO):
    os.remove(RECUERDO)
mc.fin('delphi_desktop mas rapido (1.40)')
