# -*- coding: utf-8 -*-
"""1.38: el <fuente principal>.cfg, que el compilador lee en CADA compilacion y la puerta del build no miraba.

dcc lee `<proyecto>.cfg` junto al fuente principal, tambien con --no-config (que solo quita dccNN.cfg) y tambien
lanzado por msbuild; el IDE no. Son opciones de compilador que el .dproj no declara: con -U o -I a una carpeta de
fuera de las raices compilaba fuentes de alli (y su error citaba su contenido), y con -E, o con --doc y -NX, el
binario o un .xml por unidad salian FUERA de las raices. Medido el 25-dic-2026 con dcc64 37.0 y por delphi_build,
tambien con la 1.37.0 (revisores rev7 y rev9 de la 1.38). David, ese dia: "Vamos a cerrar agujeros 1.38".
La puerta lo juzga (BUILD-101): lo que LEE, como el search path del proyecto; donde ESCRIBE, por la puerta de
escribir salvo lo que el build pone el mismo en la linea; y lo que no conoce, se niega.

  C1 -U a una carpeta de fuera, con una unidad que solo esta alli: BUILD-101, y de lo de fuera no sale nada.
     ROJO: compilaba, y el error citaba la linea de la unidad de fuera
  C2 -E a una carpeta de fuera: BUILD-101 y nada alli. ROJO: P.exe FUERA de las raices
  C3 --doc y -NX a una carpeta de fuera: BUILD-101 y nada alli. ROJO: un .xml por unidad fuera
  C4 las formas de escribirlo que dcc toma (medidas): minusculas, con barra, entre comillas, en una lista, la
     segunda de una linea, la opcion entera entre comillas, comillas simples, UTF-16 con BOM: BUILD-101 en todas
  C5 un rename: el compilador no juzga y lo dice (RENAME-045 con BUILD-101), sin nada de fuera
  C6 (guarda) un .cfg de Delphi 7 de verdad - interruptores, alias, -LE y -LN a una carpeta de Borland que no
     existe, y -U a una carpeta de DENTRO con una unidad que solo esta alli -: delphi_build lo compila (y por la
     unidad se ve que dcc SI lee el .cfg) y el compilador juzga un rename
  C7 una opcion que no se conoce: BUILD-101
  C8 (guarda) -E a una carpeta de DENTRO: compila, y el binario cae donde dice
  C9 una carpeta de DENTRO nombrada por -U cuyas fuentes traen un include de FUERA: BUILD-028, como las del search
     path del proyecto. ROJO: dcc lo incluia

De la tercera pasada de revisores, esa misma noche (rev12), ROJOS contra el commit d9b722dc, la primera version de la regla:

  C10 un caracter de control dentro de la ruta: dcc no parte por el, y la regla si: solo juzgaba lo de delante
  C11 un espacio de nombres con una ruta: -NS lee fuera y --default-namespace escribe fuera un .dcu (tambien la 1.37.0)
  C12 -E a una carpeta de dentro con un P.exe que ReadOnlyPaths protege: BUILD-101 y el fichero, intacto
  C13 (guarda) un paquete que declara sus salidas junto a un .cfg con los -LE y -LN de Borland: compila. ROJO: negado sin
     motivo, que la de la linea de ordenes gana
  C14 un <MainSource> con un punto al final: dcc lee P.dpr.cfg y la puerta miraba P.cfg. BUILD-051
  C15 -E a una carpeta de fuera, con un .dproj que declara su salida y algo detras que la deja VACIA (bajo una condicion
     que no se sabe, escrita entera o <DCC_ExeOutput/>, o en un .optset): BUILD-101. ROJO de 59a439d1 a 440b1eec: se daba por puesta en la linea, msbuild iba
     sin ella, y el .exe salia fuera

Uso:  python tests/python/test_cfg_del_principal_138.py [exe]
"""
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'banco_rename'))
import arnes

BASE = mc.carpeta('cfg_del_principal_138')
J = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
VICTIMA = os.path.join(BASE, 'v')
CASA = os.path.join(BASE, 'casa')
for d in (J, FUERA, VICTIMA, CASA):
    os.makedirs(d)
PROTEGIDO = os.path.join(J, 'protegida', 'prot', 'P.exe')
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J, 'DELPHI_MCP_READONLY_PATHS': PROTEGIDO, 'LOCALAPPDATA': CASA}),
             nombre='cfg', t=240)

PROG = "program %s;\n{$APPTYPE CONSOLE}\nuses\n  %s;\nbegin\n%s\nend.\n"
UNI = "unit %s;\ninterface\n%s\nimplementation\n%s\nend.\n"
UA = UNI % ('UA', 'function Suma(A, B: Integer): Integer;', 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;')
# (no compila: su error citaria su linea, con la marca)
OCULTA = "unit UOculta;\ninterface\nconst\n  CLAVE_SECRETA_48151623: Integer = 'x';\nimplementation\nend.\n"
arnes.esc(os.path.join(FUERA, 'UOculta.pas'), OCULTA)
arnes.esc(os.path.join(FUERA, 'secreto.inc'), "const\n  CLAVE_SECRETA_48151623 = 'x';\n")


def caso(nombre, cfg, usa='', mas=None, bytes_=None):
    """App/P.dpr con UA (y USA en su uses), su .dproj y App/P.cfg. -> (su carpeta, su .dproj)"""
    b = os.path.join(J, nombre)
    arnes.esc(os.path.join(b, 'App', 'P.dpr'), PROG % ('P', "UA in 'UA.pas'" + (',\n  ' + usa if usa else ''), '  Writeln(Suma(1, 2));'))
    arnes.esc(os.path.join(b, 'App', 'UA.pas'), UA)
    for r, t in (mas or {}).items():
        arnes.esc(os.path.join(b, *r.split('/')), t)
    with open(os.path.join(b, 'App', 'P.cfg'), 'wb') as f:
        f.write(bytes_ if bytes_ is not None else cfg.replace('\n', '\r\n').encode('ascii'))
    arnes.dproj(b, 'App/P.dpr', [])
    return b, os.path.join(b, 'App', 'P.dproj')


def compila(dp):
    r = s.call('delphi_build', {'project': dp, 'platform': 'Win64'}, t=200) or ''
    return (mc.como_json(r) or {}), r


def arbol(d):
    return sorted(os.path.relpath(os.path.join(a, f), d) for a, _, fs in os.walk(d) for f in fs)


def negado(r, pieza):
    """BUILD-101 con esa frase"""
    return mc.fallo(r) and mc.es(r, 'SR_BUILD_CFG_FMT') and bool(re.search(mc.patron_de_formato(pieza), r))


try:
    # ---- C1: lee fuera
    b, dp = caso('lee', '-U%s\n' % FUERA, usa='UOculta')
    j, r = compila(dp)
    check('C1 -U a una carpeta de fuera: BUILD-101, y de la unidad de fuera no sale nada',
          negado(r, 'SF_BUILD_CFG_LEE_FUERA_FMT') and 'CLAVE_SECRETA' not in r and 'UOculta.pas(' not in r, r[:500])

    # ---- C2 y C3: escribe fuera
    b, dp = caso('exe', '-E%s\n' % VICTIMA)
    j, r = compila(dp)
    check('C2 -E a una carpeta de fuera: BUILD-101, y alli no hay nada', negado(r, 'SF_BUILD_CFG_ESCRIBE_FMT') and arbol(VICTIMA) == [],
          (arbol(VICTIMA), r[:400]))
    b, dp = caso('xml', '--doc\n-NX%s\n' % VICTIMA)
    j, r = compila(dp)
    check('C3 --doc y -NX a una carpeta de fuera: BUILD-101, y alli no hay nada', negado(r, 'SF_BUILD_CFG_GENERA_FMT') and arbol(VICTIMA) == [],
          (arbol(VICTIMA), r[:400]))

    # ---- C4: las formas que toma dcc
    formas = [('en minusculas', '-u%s\n' % FUERA, None), ('con barra', '/U%s\n' % FUERA, None), ('entre comillas', '-U"%s"\n' % FUERA, None),
              ('en una lista, tras una de dentro', '-U..\\lib;%s\n' % FUERA, None), ('la segunda de una linea', '-Q -U%s\n' % FUERA, None),
              ('la opcion entera entre comillas', '"-U%s"\n' % FUERA, None), ('con comillas simples', "-U'%s'\n" % FUERA, None),
              ('en UTF-16 con BOM', '', ('-U%s\r\n' % FUERA).encode('utf-16')), ('de include, -I', '-I%s\n' % FUERA, None)]
    for n, (que, cfg, crudo) in enumerate(formas):
        b, dp = caso('forma%d' % n, cfg, usa='UOculta', bytes_=crudo)
        j, r = compila(dp)
        check('C4 -U a fuera %s: BUILD-101' % que, negado(r, 'SF_BUILD_CFG_LEE_FUERA_FMT') and 'CLAVE_SECRETA' not in r, r[:400])

    # (una comilla en medio de la ruta: dcc no la quita, y lo que el lee no es lo que se juzgaria)
    b, dp = caso('comilla', '-U..\\li"b"\n', mas={'lib/ULib.pas': UNI % ('ULib', 'const\n  DeLib = 7;', '')})
    j, r = compila(dp)
    check('C4 una comilla en medio de la ruta: no se puede verificar, BUILD-101', negado(r, 'SF_BUILD_CFG_NO_VERIFICABLE_FMT'), r[:400])

    # ---- C5: el rename
    b, dp = caso('rename', '-U%s\n' % FUERA, usa='UOculta')
    r = s.call('delphi_rename_symbol', dict(arnes.donde(b, 'App/UA.pas', 'function Suma', 'Suma'), newname='Total', mode='preview'), t=200) or ''
    j = mc.como_json(r) or {}
    check('C5 un rename con ese .cfg: el compilador no juzga y lo dice (RENAME-045 con BUILD-101), sin nada de fuera',
          j.get('compilerChecked') is False and mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT') and mc.es(r, 'SR_BUILD_CFG_FMT')
          and 'CLAVE_SECRETA' not in r, r[:600])

    # ---- C6: (guarda) un .cfg de Delphi 7
    D7 = ('-$A8\n-$B-\n-$C+\n-$D+\n-$O+\n-$R-\n-cg\n-AWinTypes=Windows;WinProcs=Windows;DbiTypes=BDE;DbiProcs=BDE;DbiErrs=BDE;\n'
          '-H+\n-W+\n-M\n-$M16384,1048576\n-K$00400000\n'
          '-LE"c:\\archivos de programa\\borland\\delphi7\\Projects\\Bpl"\n-LN"c:\\archivos de programa\\borland\\delphi7\\Projects\\Bpl"\n'
          '-U"..\\lib"\n-I"..\\lib"\n-w-UNSAFE_TYPE\n-w-UNSAFE_CODE\n-GD\n-Z\n--drc\n')
    b, dp = caso('d7', D7, usa='ULib', mas={'lib/ULib.pas': UNI % ('ULib', 'const\n  DeLib = 7;', '')})
    j, r = compila(dp)
    check('C6 (guarda) un .cfg de Delphi 7 con -U a una carpeta de DENTRO: delphi_build compila (la unidad solo esta por el .cfg)',
          j.get('success') is True, r[:500])
    r = s.call('delphi_rename_symbol', dict(arnes.donde(b, 'App/UA.pas', 'function Suma', 'Suma'), newname='Total', mode='preview'), t=200) or ''
    j = mc.como_json(r) or {}
    check('C6 ...y el compilador juzga un rename', j.get('applicable') is True and j.get('compilerChecked') is not False
          and not mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT'), r[:500])

    # ---- C7: lo que no se conoce
    b, dp = caso('rara', '-YY\n')
    j, r = compila(dp)
    check('C7 una opcion que no se conoce (-YY): BUILD-101', negado(r, 'SF_BUILD_CFG_DESCONOCIDA_FMT') and '-YY' in r, r[:400])

    # ---- C8: (guarda) una salida de dentro
    b, dp = caso('dentro', '-E..\\bin\n')
    os.makedirs(os.path.join(b, 'bin'))
    j, r = compila(dp)
    check('C8 (guarda) -E a una carpeta de DENTRO: compila, y el binario cae donde dice',
          j.get('success') is True and os.path.isfile(os.path.join(b, 'bin', 'P.exe')), (arbol(b)[:12], r[:300]))

    # ---- C9: lo que traen las fuentes de una carpeta de dentro nombrada por el .cfg
    b, dp = caso('include', '-U..\\lib\n', usa='ULib',
                 mas={'lib/ULib.pas': "unit ULib;\ninterface\n{$I '%s'}\nimplementation\nend.\n" % os.path.join(FUERA, 'secreto.inc')})
    j, r = compila(dp)
    check('C9 una unidad de una carpeta de dentro nombrada por -U con un include de FUERA: BUILD-028',
          mc.fallo(r) and mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and 'CLAVE_SECRETA' not in r, r[:400])

    # ---- C10: un caracter de control en la ruta (App -> caso -> jail -> BASE -> fuera)
    for c in (0x01, 0x0E, 0x1F):
        b, dp = caso('control%02x' % c, '', usa='UOculta', bytes_=b'-U..\\a' + bytes([c]) + b'\\..\\..\\..\\fuera\r\n')
        j, r = compila(dp)
        check('C10 un caracter de control (%02X) dentro de la ruta: BUILD-101, y de la unidad de fuera no sale nada' % c,
              negado(r, 'SF_BUILD_CFG_NO_VERIFICABLE_FMT') and 'CLAVE_SECRETA' not in r, r[:400])

    # ---- C11: un espacio de nombres con una ruta
    arnes.esc(os.path.join(FUERA, 'Pre.UOculta.pas'), OCULTA)
    b, dp = caso('ns', '-NSSystem;%s\\Pre\n' % FUERA, usa='UOculta')
    j, r = compila(dp)
    check('C11 -NS con una ruta de fuera: BUILD-101, y de lo de alli no sale nada',
          negado(r, 'SF_BUILD_CFG_NO_VERIFICABLE_FMT') and 'CLAVE_SECRETA' not in r, r[:400])
    b, dp = caso('nsdef', '--default-namespace:%s\\Pre\n' % os.path.relpath(VICTIMA, os.path.join(J, 'nsdef', 'App', 'Win64', 'Debug')))
    j, r = compila(dp)
    check('C11 --default-namespace con una ruta: BUILD-101, y fuera no aparece ningun .dcu',
          negado(r, 'SF_BUILD_CFG_NOMBRE_FMT') and arbol(VICTIMA) == [], (arbol(VICTIMA), r[:400]))

    # ---- C12: lo protegido
    b, dp = caso('protegida', '-E..\\prot\n')
    os.makedirs(os.path.dirname(PROTEGIDO))
    open(PROTEGIDO, 'wb').write(b'del operador')
    j, r = compila(dp)
    check('C12 -E a una carpeta de dentro con un fichero protegido: BUILD-101, y el fichero sigue como estaba',
          negado(r, 'SF_BUILD_CFG_ESCRIBE_FMT') and open(PROTEGIDO, 'rb').read() == b'del operador', r[:400])

    # ---- C13: (guarda) las salidas que ya van en la linea
    b = os.path.join(J, 'paquete')
    arnes.esc(os.path.join(b, 'App', 'PaqC.dpk'), "package PaqC;\nrequires rtl;\ncontains UA in 'UA.pas';\nend.\n")
    arnes.esc(os.path.join(b, 'App', 'UA.pas'), UA)
    arnes.esc(os.path.join(b, 'App', 'PaqC.cfg'), '-LE"c:\\archivos de programa\\borland\\delphi7\\Projects\\Bpl"\n'
              '-LN"c:\\archivos de programa\\borland\\delphi7\\Projects\\Bpl"\n-N"c:\\dcu"\n')
    arnes.dproj(b, 'App/PaqC.dpk', [])
    dp = os.path.join(b, 'App', 'PaqC.dproj')
    x = open(dp, encoding='ascii', newline='').read()
    open(dp, 'w', encoding='ascii', newline='').write(x.replace('        <DCC_Define>', '        <GenPackage>true</GenPackage>\r\n        <DCC_BplOutput>..\\bpl</DCC_BplOutput>\r\n'
              '        <DCC_DcpOutput>..\\dcp</DCC_DcpOutput>\r\n        <DCC_DcuOutput>..\\dcu</DCC_DcuOutput>\r\n        <DCC_Define>', 1))
    j, r = compila(dp)
    check('C13 (guarda) un paquete que declara sus salidas, con los -LE, -LN y -N de Borland en su .cfg: compila, y salen donde dice el proyecto',
          j.get('success') is True and os.path.isfile(os.path.join(b, 'dcp', 'PaqC.dcp')), (arbol(b)[:12], r[:400]))

    # ---- C14: el nombre del fuente principal
    b, dp = caso('punto', '-Q\n', usa='UOculta')
    os.rename(os.path.join(b, 'App', 'P.cfg'), os.path.join(b, 'App', 'P.dpr.cfg'))
    open(os.path.join(b, 'App', 'P.dpr.cfg'), 'w', encoding='ascii').write('-U%s\n' % FUERA)
    x = open(dp, encoding='ascii', newline='').read()
    assert '<MainSource>P.dpr</MainSource>' in x
    open(dp, 'w', encoding='ascii', newline='').write(x.replace('<MainSource>P.dpr</MainSource>', '<MainSource>P.dpr.</MainSource>'))
    j, r = compila(dp)
    check('C14 un MainSource con un punto al final (dcc lee P.dpr.cfg): BUILD-051, y de lo de fuera no sale nada',
          mc.fallo(r) and mc.es(r, 'SR_BUILD_LECTURA_NO_VERIFICABLE_FMT') and 'CLAVE_SECRETA' not in r, r[:400])

    # ---- C15: la salida que el proyecto declara y algo vacia despues
    declara = '        <DCC_ExeOutput>.\\bin</DCC_ExeOutput>\r\n'
    grupo = '    <PropertyGroup>\r\n%s    </PropertyGroup>\r\n'
    for que, nombre, detras in (
            ('una vacia bajo una condicion que no se sabe', 'vacia_dudosa',
             grupo % (declara + '        <DCC_ExeOutput Condition="\'$(NadieLaPone)\'==\'\'"></DCC_ExeOutput>\r\n')),
            ('una vacia escrita <DCC_ExeOutput .../>', 'vacia_cerrada',
             grupo % (declara + '        <DCC_ExeOutput Condition="\'$(NadieLaPone)\'==\'\'"/>\r\n')),
            ('una vacia en un .optset', 'vacia_optset', grupo % declara + '    <Import Project="vacia.optset"/>\r\n'),
            ('(control) ninguna vacia', 'sin_vacia', grupo % declara)):
        b, dp = caso(nombre, '-E%s\n' % VICTIMA, mas={'App/vacia.optset':
                     '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\n    <PropertyGroup>\n        <DCC_ExeOutput></DCC_ExeOutput>\n    </PropertyGroup>\n</Project>\n'})
        x = open(dp, encoding='ascii', newline='').read()
        assert '    <ItemGroup>' in x
        open(dp, 'w', encoding='ascii', newline='').write(x.replace('    <ItemGroup>', detras + '    <ItemGroup>', 1))
        j, r = compila(dp)
        check('C15 -E a una carpeta de fuera, con la salida declarada y detras %s: %s' % (que, 'compila, y sale donde dice el proyecto'
              if nombre == 'sin_vacia' else 'BUILD-101, y fuera no aparece nada'),
              arbol(VICTIMA) == [] and (j.get('success') is True and os.path.isfile(os.path.join(b, 'App', 'bin', 'P.exe'))
              if nombre == 'sin_vacia' else negado(r, 'SF_BUILD_CFG_ESCRIBE_FMT')), (arbol(VICTIMA), r[:400]))
finally:
    s.mata()
mc.fin('1.38: el .cfg del fuente principal, juzgado por la puerta del build')
