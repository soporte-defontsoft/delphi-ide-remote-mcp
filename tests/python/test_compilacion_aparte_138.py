# -*- coding: utf-8 -*-
"""1.38: la compilacion APARTE - la que un rename le pide al compilador para comprobarlo - ni escribe ni ejecuta ni lee
nada que un preview no deba, y no hace esperar a su cliente mas de lo que espera.

Es un build de verdad (RunMsBuild, el de delphi_build) con sus salidas en la casa del servidor. La segunda pasada de
revisores de la 1.38 (rev9, 25-dic-2026) encontro por donde se salia; cada caso se midio con el binario de esa tarde.

  T1 el proyecto DECLARA su carpeta de .dcu: un preview no crea nada en el proyecto. ROJO: Win64\\Debug\\ aparecia (el
     temporal del build iba a la carpeta declarada, sin puerta)
  T2 ...declarada en una raiz de SOLO LECTURA, y T3 fuera de toda raiz: un preview tampoco. ROJO: las creaba
  T4 con build scripts permitidos por el operador, un preview y un apply no corren los eventos del proyecto, y
     delphi_build si. ROJO: los corria, dos veces por apply
  T5 un recurso relativo que solo existe visto desde la casa del servidor (fuera de las raices): no se lee, y se dice
     (BUILD-028). ROJO: el compilador lo abria y el rename salia comprobado
  T6 un paquete que REQUIERE a otro de su grupo, con su .dcp en la carpeta que declaran los dos: el compilador juzga.
     ROJO: RENAME-045, E2202 Required package not found, de un paquete que delphi_build compila. Y con una carpeta por
     plataforma, la de este build; y un programa que usa ese paquete en ejecucion (ROJOS contra d9b722dc: se tomaba la
     primera escrita, y solo de un paquete); y escrita con $(Platform) y $(Config), como la escribe el IDE (ROJO con la
     1.38.0: no casaba nunca)
  T7 otro build tiene el compilador mas de lo que espera un cliente: el rename contesta a tiempo y lo dice, y el
     siguiente se vuelve a comprobar. ROJO: duraba cola + compilacion (64 s), y el proyecto quedaba apuntado como de
     64 s: no se comprobaba ningun rename suyo hasta reiniciar el servicio

Uso:  python tests/python/test_compilacion_aparte_138.py [exe]
"""
import os
import re
import sys
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'banco_rename'))
import arnes

BASE = mc.carpeta('compilacion_aparte_138')
J = os.path.join(BASE, 'j')
RO = os.path.join(BASE, 'ro')
FUERA = os.path.join(BASE, 'fuera')
for d in (J, RO, FUERA):
    os.makedirs(d)
PROG = "program %s;\n{$APPTYPE CONSOLE}\nuses\n  %s;\nbegin\n%s\nend.\n"
UNI = "unit %s;\ninterface\n%s\nimplementation\n%s\nend.\n"
UA = UNI % ('UA', 'function Suma(A, B: Integer): Integer;', 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;')
RES_VACIO = bytes([0, 0, 0, 0, 0x20, 0, 0, 0, 0xFF, 0xFF, 0, 0, 0xFF, 0xFF, 0, 0] + [0] * 16)


def en_dproj(dp, mas):
    x = open(dp, encoding='ascii', newline='').read()
    assert '        <DCC_Define>' in x
    open(dp, 'w', encoding='ascii', newline='').write(x.replace('        <DCC_Define>', mas + '        <DCC_Define>', 1))


def caso(b, mas_dproj='', ua=UA):
    """App/P.dpr con UA y su .dproj en la carpeta B, con MAS_DPROJ en su grupo Base. -> su .dproj"""
    arnes.esc(os.path.join(b, 'App', 'P.dpr'), PROG % ('P', "UA in 'UA.pas'", '  Writeln(Suma(1, 2));'))
    arnes.esc(os.path.join(b, 'App', 'UA.pas'), ua)
    arnes.dproj(b, 'App/P.dpr', [])
    dp = os.path.join(b, 'App', 'P.dproj')
    if mas_dproj:
        en_dproj(dp, mas_dproj)
    return dp


def arbol(d):
    """Ficheros Y carpetas (con su barra): una carpeta vacia que alguien deja tambien cuenta"""
    r = []
    for a, ds, fs in os.walk(d):
        r += [os.path.relpath(os.path.join(a, x), d) + '\\' for x in ds] + [os.path.relpath(os.path.join(a, x), d) for x in fs]
    return sorted(r)


def renombra(c, b, modo='preview', rel='App/UA.pas'):
    r = c.call('delphi_rename_symbol', dict(arnes.donde(b, rel, 'function Suma', 'Suma'), newname='Total', mode=modo), 200) or ''
    return (mc.como_json(r) or {}), r


def juzgo(j, r):
    return j.get('applicable') is True and j.get('compilerChecked') is not False and not mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT')


SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': J, 'DELPHI_MCP_READONLY_ROOTS': RO, 'LOCALAPPDATA': os.path.join(BASE, 'casa')}),
             nombre='aparte', t=240)
try:
    # ---- T1, T2 y T3: la carpeta de .dcu que declara el proyecto
    b = os.path.join(J, 't1')
    caso(b, '        <DCC_DcuOutput>.\\$(Platform)\\$(Config)</DCC_DcuOutput>\r\n')
    antes = arbol(b)
    j, r = renombra(s, b)
    check('T1 con su carpeta de .dcu declarada, un preview comprueba el rename y no crea nada en el proyecto',
          juzgo(j, r) and arbol(b) == antes, (sorted(set(arbol(b)) - set(antes)), r[:300]))
    for n, donde, carpeta in (('T2', 'una raiz de solo lectura', RO), ('T3', 'una carpeta de fuera', FUERA)):
        b = os.path.join(J, n.lower())
        caso(b, '        <DCC_DcuOutput>%s</DCC_DcuOutput>\r\n' % os.path.relpath(os.path.join(carpeta, 'nueva', 'dcu'), os.path.join(b, 'App')))
        j, r = renombra(s, b)
        check('%s ...declarada en %s: el preview contesta y alli no aparece nada' % (n, donde),
              j.get('applicable') is True and arbol(carpeta) == [], (arbol(carpeta), r[:300]))

    # ---- T5: un recurso relativo que solo esta visto desde la casa del servidor
    b = os.path.join(J, 'a', 'b', 'c', 'd')
    caso(b, ua=UA.replace('implementation\n', 'implementation\n{$R ..\\..\\..\\..\\marca.res}\n'))
    j, r = renombra(s, b)
    sin = j.get('compilerChecked')
    open(os.path.join(SRV, 'marca.res'), 'wb').write(RES_VACIO)
    j, r = renombra(s, b)
    check('T5 un recurso relativo que solo existe desde la casa del servidor: no se lee, y se dice (BUILD-028)',
          sin is False and j.get('compilerChecked') is False and mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT'), (sin, r))

    # ---- T6: un paquete que requiere a otro
    b = os.path.join(J, 't6')
    arnes.esc(os.path.join(b, 'A', 'PaqA.dpk'), "package PaqA;\nrequires rtl;\ncontains U1 in 'U1.pas';\nend.\n")
    arnes.esc(os.path.join(b, 'A', 'U1.pas'), "unit U1;\ninterface\nconst Uno = 1;\nimplementation\nend.\n")
    arnes.esc(os.path.join(b, 'B', 'PaqB.dpk'), "package PaqB;\nrequires rtl, PaqA;\ncontains UA in 'UA.pas';\nend.\n")
    arnes.esc(os.path.join(b, 'B', 'UA.pas'), UNI % ('UA', 'function Suma(A, B: Integer): Integer;',
              'uses U1;\nfunction Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B + Uno;\nend;'))
    hechos = []
    for n in ('A/PaqA', 'B/PaqB'):
        arnes.dproj(b, n + '.dpk', [])
        dp = os.path.join(b, *n.split('/')) + '.dproj'
        en_dproj(dp, '        <GenPackage>true</GenPackage>\r\n        <DCC_DcpOutput>..\\los dcp</DCC_DcpOutput>\r\n'
                     '        <DCC_BplOutput>..\\bpl</DCC_BplOutput>\r\n')
        rb = s.call('delphi_build', {'project': dp, 'platform': 'Win64'}, 200) or ''
        hechos.append((mc.como_json(rb) or {}).get('success'))
    j, r = renombra(s, b, rel='B/UA.pas')
    check('T6 un paquete que requiere a otro de su grupo (su .dcp en la carpeta que declaran): el compilador juzga',
          hechos == [True, True] and juzgo(j, r), (hechos, r))
    # ...una carpeta de .dcp por plataforma (la de Win32, la primera escrita), y un programa con el paquete en ejecucion
    dpb = os.path.join(b, 'B', 'PaqB.dproj')
    x = open(dpb, encoding='ascii', newline='').read()
    x = x.replace('        <DCC_DcpOutput>..\\los dcp</DCC_DcpOutput>\r\n', ''.join(
        '        <DCC_DcpOutput Condition="\'$(Platform)\'==\'%s\'">%s</DCC_DcpOutput>\r\n' % p for p in (('Win32', '..\\dcp32'), ('Win64', '..\\los dcp'))))
    open(dpb, 'w', encoding='ascii', newline='').write(x)
    rb = s.call('delphi_build', {'project': dpb, 'platform': 'Win64'}, 200) or ''
    j, r = renombra(s, b, rel='B/UA.pas')
    check('T6 ...con una carpeta de .dcp por plataforma: la de este build',
          x.count('<DCC_DcpOutput Condition') == 2 and (mc.como_json(rb) or {}).get('success') is True and juzgo(j, r), (rb[:200], r))
    arnes.esc(os.path.join(b, 'C', 'PC.dpr'), PROG % ('PC', "UA in 'UA.pas'", '  Writeln(Suma(1, 2));'))
    arnes.esc(os.path.join(b, 'C', 'UA.pas'), UA.replace('implementation\n', 'implementation\nuses U1;\n').replace('A + B', 'A + B + Uno'))
    arnes.dproj(b, 'C/PC.dpr', [])
    dpc = os.path.join(b, 'C', 'PC.dproj')
    en_dproj(dpc, '        <DCC_DcpOutput>..\\los dcp</DCC_DcpOutput>\r\n        <UsePackages>true</UsePackages>\r\n        <DCC_UsePackage>rtl;PaqA;$(DCC_UsePackage)</DCC_UsePackage>\r\n')
    rb = s.call('delphi_build', {'project': dpc, 'platform': 'Win64'}, 200) or ''
    j, r = renombra(s, b, rel='C/UA.pas')
    check('T6 ...y un programa que usa ese paquete en ejecucion', (mc.como_json(rb) or {}).get('success') is True and juzgo(j, r), (rb[:300], r))
    hechos = []
    for dp in (os.path.join(b, 'A', 'PaqA.dproj'), dpb):
        x = open(dp, encoding='ascii', newline='').read()
        open(dp, 'w', encoding='ascii', newline='').write(x.replace('..\\los dcp<', '..\\de\\$(Platform)\\$(Config)<'))
        rb = s.call('delphi_build', {'project': dp, 'platform': 'Win64'}, 200) or ''
        hechos.append((mc.como_json(rb) or {}).get('success'))
    j, r = renombra(s, b, rel='B/UA.pas')
    check('T6 ...y escrita con $(Platform) y $(Config), como el IDE (ROJO con la 1.38.0)',
          hechos == [True, True] and os.path.isdir(os.path.join(b, 'de', 'Win64')) and juzgo(j, r), (hechos, rb[:300], r))
finally:
    s.mata()

# ---- T4: los eventos del proyecto, con build scripts permitidos
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': J, 'DELPHI_MCP_ALLOW_BUILD_SCRIPTS': '1', 'LOCALAPPDATA': os.path.join(BASE, 'casa2')}),
             nombre='aparte-eventos', t=240)
try:
    b = os.path.join(J, 't4')
    dp = caso(b, '        <PreBuildEvent>echo pre&gt;&gt;huella_pre.txt</PreBuildEvent>\r\n'
                 '        <PostBuildEvent>echo post&gt;&gt;huella_post.txt</PostBuildEvent>\r\n')
    j, r = renombra(s, b)
    j2, r2 = renombra(s, b, 'apply')
    huellas = [p for p in arbol(b) if 'huella' in p]
    rb = s.call('delphi_build', {'project': dp, 'platform': 'Win64'}, 200) or ''
    check('T4 con build scripts permitidos: ni un preview ni un apply corren los eventos del proyecto, y delphi_build si',
          huellas == [] and j.get('applicable') is True and j2.get('applied') is True and len([p for p in arbol(b) if 'huella' in p]) == 2,
          (huellas, r2[:300], rb[:200]))
finally:
    s.mata()

# ---- T7: la cola. Un build de otro proyecto que tiene el compilador mas de lo que espera un cliente (su evento de
# antes de compilar duerme; build scripts permitidos), y un rename mientras
PUERTO, TOKEN = mc.puerto_libre(), 'aparte-cola'
SRV2 = os.path.join(BASE, 'srv2')
EXE2 = mc.copia_exe(SRV2)
with open(os.path.join(SRV2, 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n[Workspace.Aparte]\nToken=%s\nRoots=%s\nAllowBuildScripts=1\n' % (PUERTO, TOKEN, J))
proc = mc.lanza_http(EXE2, None, mc.entorno({'LOCALAPPDATA': os.path.join(BASE, 'casa3')}), espera_en=PUERTO)
try:
    uno, dos = mc.Http(PUERTO, TOKEN, t=400), mc.Http(PUERTO, TOKEN, t=400)
    uno.session('aparte-uno')
    dos.session('aparte-dos')
    b, lento = os.path.join(J, 't7'), os.path.join(J, 't7lento')
    caso(b)
    dpl = caso(lento, '        <PreBuildEvent>echo empieza&gt;empieza.txt&amp;ping -n 62 127.0.0.1&gt;nul</PreBuildEvent>\r\n')
    j0, r0 = renombra(dos, b)
    dicho = {}
    h = threading.Thread(target=lambda: dicho.update(r=uno.call('delphi_build', {'project': dpl, 'platform': 'Win64'}, 300) or ''))
    h.start()
    marca, t0 = os.path.join(lento, 'App', 'empieza.txt'), time.time()
    while not os.path.exists(marca) and h.is_alive() and time.time() - t0 < 60:
        time.sleep(0.2)
    t0 = time.time()
    j1, r1 = renombra(dos, b)
    tardo = time.time() - t0
    h.join(200)
    check('T7 otro build tiene el compilador: el rename contesta en lo que espera un cliente, y dice por que no se comprobo',
          os.path.exists(marca) and juzgo(j0, r0) and tardo < 56 and j1.get('applicable') is True and j1.get('compilerChecked') is False
          and re.search(mc.patron_de_formato('SF_BUILD_COLA_SIN_PLAZO_FMT'), r1) is not None,
          ('%.1f s' % tardo, (dicho.get('r') or '')[:400], r1[-300:]))
    j2, r2 = renombra(dos, b)
    check('T7 ...y el siguiente rename de ese proyecto se comprueba', juzgo(j2, r2), r2[:500])
finally:
    proc.kill()

mc.borra(BASE)
mc.fin('1.38: la compilacion aparte de un rename')
