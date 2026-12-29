# -*- coding: utf-8 -*-
"""1.38: el juez de un rename compila por EL lanzador de msbuild (RunMsBuild, el de delphi_build), y lo que la puerta
del build no veia.

David, 25-dic-2026: "tendrias que revisar que hacer un MS Build este unificado en un sitio del proyecto y lo usen
todas las herramientas que lo necesiten, porque no vamos a estar manteniendo 2 o 3 compiladores distintos". Del 24 al
25-dic el juez lanzaba dcc por su cuenta, con la linea que el servidor compone para el motor: no compilaba lo que
compila delphi_build (revisores rev5 y rev7 de la 1.38, cada caso medido). Desde entonces es UN build, aparte: lo que
escribe va a la casa del servidor.

  U1 un search path largo (24 carpetas): el compilador juzga. ROJO antes: "CreateProcess failed (206)" - las carpetas
     iban cuatro veces en la linea de dcc -, y delphi_build lo compilaba
  U2 una opcion del proyecto que la linea del motor no lleva (DCC_WriteableConstants): juzga. ROJO antes: RENAME-045
     "the project did not build as it is" (E2064) de un proyecto que compila
  U3 un recurso del proyecto (un RcItem, con su directiva de recursos *.dres) sin ningun build previo: juzga. ROJO
     antes: E1026, el .dres lo genera msbuild
  U4 un primer MainSource bajo una Condition falsa, de FUERA de las raices: se compila el de SU build y de lo de
     fuera no sale nada. ROJO antes: lo compilaba dcc y RENAME-045 citaba su contenido
  U5 un preview no deja nada en la carpeta del proyecto, ni una carpeta vacia (lo que escribe msbuild va a la casa del
     servidor); con su carpeta de .dcu declarada, como todo proyecto del IDE. (Miraba solo los ficheros, de un proyecto
     que no la declara, y no podia ver lo que cuenta test_compilacion_aparte_138 T1)
  J1 la directiva de la extension del binario con una ruta dentro: BUILD-100 en delphi_build y en el rename, y nada
     fuera. ROJO antes: el binario salia fuera de las raices (por delphi_build, tambien con la 1.37.0)
  J2 un include de FUERA escrito en una LISTA de directivas (un interruptor corto, una coma y la I): BUILD-028 en el
     build y LSP-065 en completion. ROJO antes: el lector de directivas no la veia y dcc lo incluia
  J3 (guarda) una lista de interruptores sin fichero y una extension llana compilan, y el compilador juzga
  J4 un espacio de nombres del .dproj con una ruta que desde el PROYECTO queda dentro y desde la carpeta de los .dcu, o
     desde una del search path, sale: BUILD-102. ROJO (tambien la 1.37.0): dejaba un .dcu fuera de las raices, y citaba en
     su error un fichero de alli

Uso:  python tests/python/test_juez_por_msbuild_138.py [exe]
"""
import os
import sys
import time
import mcp_cliente as mc
from mcp_cliente import check

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'banco_rename'))
import arnes

BASE = mc.carpeta('juez_por_msbuild_138')
J = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
VICTIMA = os.path.join(BASE, 'v')  # (corto: dcc corta en 260 la ruta entera del binario, y con ella mas larga no escribe)
CASA = os.path.join(BASE, 'casa')
for d in (J, FUERA, VICTIMA, CASA):
    os.makedirs(d)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')),
             mc.entorno({'DELPHI_MCP_ROOTS': J, 'LOCALAPPDATA': CASA, 'DELPHI_MCP_LIBRARY_ZONE': '0'}),
             nombre='juez-msbuild', t=240)

PROG = "program %s;\n{$APPTYPE CONSOLE}\nuses\n  %s;\nbegin\n%s\nend.\n"
UNI = "unit %s;\ninterface\n%s\nimplementation\n%s\nend.\n"
UA = UNI % ('UA', 'function Suma(A, B: Integer): Integer;', 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;')


def caso(nombre, mas=None, dpr=None, busca=()):
    """El caso NOMBRE: App/P.dpr con UA (y lo de MAS) y su .dproj. -> (su carpeta, su .dproj)"""
    b = os.path.join(J, nombre)
    ficheros = {'App/P.dpr': dpr or PROG % ('P', "UA in 'UA.pas'", '  Writeln(Suma(1, 2));'), 'App/UA.pas': UA}
    ficheros.update(mas or {})
    for r, t in ficheros.items():
        arnes.esc(os.path.join(b, *r.split('/')), t)
    arnes.dproj(b, 'App/P.dpr', list(busca))
    return b, os.path.join(b, 'App', 'P.dproj')


def cambia(dp, viejo, nuevo):
    x = open(dp, encoding='ascii', newline='').read()
    assert viejo in x, viejo
    open(dp, 'w', encoding='ascii', newline='').write(x.replace(viejo, nuevo, 1))


def renombra(b, modo='preview'):
    r = s.call('delphi_rename_symbol', dict(arnes.donde(b, 'App/UA.pas', 'function Suma', 'Suma'), newname='Total', mode=modo), t=200) or ''
    return (mc.como_json(r) or {}), r


def juzgo(j, r):
    """El compilador juzgo el rename: aplicable, y ni RENAME-045 ni compilerChecked=false"""
    return j.get('applicable') is True and j.get('compilerChecked') is not False and not mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT')


def compila(dp):
    r = s.call('delphi_build', {'project': dp, 'platform': 'Win64'}, t=200) or ''
    return (mc.como_json(r) or {}), r


try:
    # ---- U1: un search path largo
    carpetas = ['..\\lib\\una_carpeta_de_componentes_con_nombre_largo_%03d\\Source' % k for k in range(24)]
    b, dp = caso('largo', busca=carpetas)
    for c in carpetas:
        os.makedirs(os.path.join(b, 'App', c))
    j, r = renombra(b)
    jb, rb = compila(dp)
    check('U1 un search path de 24 carpetas: el compilador juzga el rename, y delphi_build lo compila',
          juzgo(j, r) and jb.get('success') is True, (r[:500], rb[:200]))

    # ---- U2: una opcion del proyecto, y U5: nada en su carpeta
    b, dp = caso('opcion', {'App/UX.pas': UNI % ('UX', 'procedure Nada;', 'const\n  Veces: Integer = 0;\nprocedure Nada;\nbegin\n  Veces := Veces + 1;\nend;')},
                 dpr=PROG % ('P', "UA in 'UA.pas',\n  UX in 'UX.pas'", '  Writeln(Suma(1, 2));'))
    cambia(dp, '        <DCC_Define>', '        <DCC_WriteableConstants>true</DCC_WriteableConstants>\r\n'
           '        <DCC_DcuOutput>.\\$(Platform)\\$(Config)</DCC_DcuOutput>\r\n        <DCC_Define>')
    todo = lambda: sorted(os.path.join(a, x) for a, ds, fs in os.walk(b) for x in ds + fs)
    f0 = (arnes.foto(b), todo())
    j, r = renombra(b)
    f1 = (arnes.foto(b), todo())
    jb, rb = compila(dp)
    check('U2 una opcion del .dproj (DCC_WriteableConstants): el compilador juzga, y delphi_build lo compila',
          juzgo(j, r) and jb.get('success') is True, (r[:600], rb[:200]))
    check('U5 un preview no deja nada en la carpeta del proyecto, ni una carpeta', f1 == f0, sorted(set(f1[1]) ^ set(f0[1]))[:6])

    # ---- U3: un recurso que genera msbuild
    b, dp = caso('recurso', {'App/dato.txt': 'un dato\n'},
                 dpr="program P;\n{$APPTYPE CONSOLE}\n{$R *.dres}\nuses\n  UA in 'UA.pas';\nbegin\n  Writeln(Suma(1, 2));\nend.\n")
    cambia(dp, '        <BuildConfiguration Include="Base">',
           '        <RcItem Include="dato.txt">\r\n            <ResourceType>RCDATA</ResourceType>\r\n'
           '            <ResourceId>DATO</ResourceId>\r\n        </RcItem>\r\n        <BuildConfiguration Include="Base">')
    j, r = renombra(b)
    check('U3 un recurso del proyecto (RcItem), sin ningun build previo: el compilador juzga', juzgo(j, r), r[:600])

    # ---- U4: el primer MainSource no es el de su build
    b, dp = caso('principal')
    arnes.esc(os.path.join(FUERA, 'Secreto.dpr'), "program Secreto;\nbegin\n  CLAVE_SECRETA_48151623 := 1;\nend.\n")
    cambia(dp, '    <PropertyGroup>\r\n        <ProjectGuid>',
           '    <PropertyGroup Condition="\'$(Platform)\'==\'OSX64\'">\r\n        <MainSource>%s</MainSource>\r\n'
           '    </PropertyGroup>\r\n    <PropertyGroup>\r\n        <ProjectGuid>'
           % os.path.relpath(os.path.join(FUERA, 'Secreto.dpr'), os.path.join(b, 'App')))
    j, r = renombra(b)
    check('U4 un primer MainSource de fuera bajo una Condition falsa: se compila el de su build, y de lo de fuera no sale nada',
          juzgo(j, r) and 'CLAVE_SECRETA' not in r and 'Secreto.dpr' not in r, r[:700])

    # ---- J1: la extension del binario con una ruta dentro
    # (sube hasta la raiz de la unidad - subir de mas no hace nada - y baja a la carpeta de fuera)
    sube = 'x' + '\\..' * 13 + os.path.join(VICTIMA, 'p.bin')[2:]
    b, dp = caso('e', dpr="program P;\n{$APPTYPE CONSOLE}\n{$E '%s'}\nuses\n  UA in 'UA.pas';\nbegin\n  Writeln(Suma(1, 2));\nend.\n" % sube)
    jb, rb = compila(dp)
    j, r = renombra(b)
    check('J1 la extension del binario con una ruta dentro: delphi_build lo niega (BUILD-100)',
          mc.rechazado(rb) and mc.es(rb, 'SR_BUILD_EXTENSION_CON_RUTA_FMT'), rb[:300])
    check('J1 ...el rename lo dice (RENAME-045, con BUILD-100) y sigue como sin compilador',
          j.get('compilerChecked') is False and mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT') and mc.es(r, 'SR_BUILD_EXTENSION_CON_RUTA_FMT'), r[:500])
    check('J1 ...y nada sale fuera de las raices', os.listdir(VICTIMA) == [], os.listdir(VICTIMA))

    # ---- J2: un include de fuera en una lista de directivas
    inc = os.path.join(FUERA, 'secreto.inc')
    arnes.esc(inc, "  CLAVE_DE_FUERA = 'valor de include que no deberia salir';\n")
    b, dp = caso('lista', {'App/UInc.pas': "unit UInc;\ninterface\nconst\n  {$Q-,I %s}\nimplementation\nend.\n" % inc,
                           'App/UUsaInc.pas': "unit UUsaInc;\ninterface\nuses UInc;\nprocedure Pon;\nimplementation\nprocedure Pon;\nbegin\n  Writeln(CLA);\nend;\nend.\n"},
                 dpr=PROG % ('P', "UInc in 'UInc.pas',\n  UA in 'UA.pas',\n  UUsaInc in 'UUsaInc.pas'", '  Writeln(Suma(1, 2));'))
    jb, rb = compila(dp)
    check('J2 un include de fuera en una lista de directivas: delphi_build lo niega (BUILD-028)',
          mc.rechazado(rb) and mc.es(rb, 'SR_BUILD_INCLUDE_OUTSIDE_FMT'), rb[:300])
    rc, t0 = '', time.time()
    while time.time() - t0 < 45:
        rc = s.call('delphi_completion', {'path': os.path.join(b, 'App', 'UUsaInc.pas'), 'line': 7, 'character': 13}, t=40) or ''
        if not mc.es(rc, 'SR_LSP_WARMING'):
            break
        time.sleep(2)
    check('J2 ...y delphi_completion tambien (LSP-065): ni su nombre ni su valor',
          mc.es(rc, 'SR_LSP_INCLUDE_FUERA_FMT') and 'CLAVE_DE_FUERA' not in rc and 'no deberia salir' not in rc, rc[:300])

    # ---- J3: lo que sigue compilando
    b, dp = caso('guarda', dpr="program P;\n{$APPTYPE CONSOLE}\n{$Q-,R+,B-}\n{$E exe}\nuses\n  UA in 'UA.pas';\nbegin\n  Writeln(Suma(1, 2));\nend.\n")
    jb, rb = compila(dp)
    j, r = renombra(b)
    check('J3 (guarda) una lista de interruptores sin fichero y una extension llana: compila, y el compilador juzga',
          jb.get('success') is True and juzgo(j, r), (rb[:300], r[:300]))

    # ---- J4: los espacios de nombres. La raiz, de carpeta de los .dcu y de search path: desde ella ..\v\Pre sale
    arnes.esc(os.path.join(FUERA, 'Pre.UOculta.pas'), 'CLAVE_SECRETA_48151623 = esto no es una unidad;\n')
    sube = os.path.relpath(J, os.path.join(J, 'a4', 'App'))
    b, dp = caso('a4', dpr=PROG % ('P', "UA in 'UA.pas'", '  Writeln(Suma(1, 2));'))
    cambia(dp, '        <DCC_Define>', '        <DCC_DcuOutput>%s</DCC_DcuOutput>\r\n        <DCC_DefaultNamespace>..\\v\\Pre</DCC_DefaultNamespace>\r\n        <DCC_Define>' % sube)
    jb, rb = compila(dp)
    check('J4 DCC_DefaultNamespace con una ruta: BUILD-102, y fuera no aparece ningun .dcu',
          mc.rechazado(rb) and mc.es(rb, 'SR_BUILD_ESPACIO_DE_NOMBRES_FMT') and os.listdir(VICTIMA) == [], (os.listdir(VICTIMA), rb[:300]))
    b, dp = caso('b4', dpr=PROG % ('P', "UA in 'UA.pas',\n  UOculta", '  Writeln(Suma(1, 2));'), busca=[sube])
    cambia(dp, '        <DCC_Define>', '        <DCC_Namespace>System;..\\fuera\\Pre;$(DCC_Namespace)</DCC_Namespace>\r\n        <DCC_Define>')
    jb, rb = compila(dp)
    check('J4 DCC_Namespace con una ruta: BUILD-102, y de lo de fuera no sale nada',
          mc.rechazado(rb) and mc.es(rb, 'SR_BUILD_ESPACIO_DE_NOMBRES_FMT') and 'CLAVE_SECRETA' not in rb, rb[:400])
finally:
    s.mata()

mc.borra(BASE)
mc.fin('1.38: el juez de un rename por msbuild, y lo que la puerta del build no veia')
