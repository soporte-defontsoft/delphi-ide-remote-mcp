# -*- coding: utf-8 -*-
"""Lo que el build lee por el IN de la fuente principal se juzga (V14 de la 1.23).

Un uses X in '...' de un .dpr (o un contains X in '...' de un .dpk) lo abre
dcc como un {$I}: con el permiso del servidor, y lo que entra vuelve a salir
(dentro del binario, citado en los errores). La puerta del build juzgaba los
{$I}/{$R} y todo lo que lee el .dproj, pero no esto: un uses X in '<fuera>'
COMPILABA (medido en vivo contra r1222bp, 25-oct-2026). Se juzga la ruta,
exista o no: si no, "existe / no existe" seria un bit de fuera.

  I1  uses UFuera in '<fuera, existe>' -> BUILD-061, sin compilar
  I2  ...una de fuera que NO existe -> la MISMA negativa (no hay oraculo)
  I3  ...relativa que sale por ..\\ -> BUILD-061
  I4  (control) uses UDentro in 'UDentro.pas' -> compila
  I5  un .dpk con contains UFuera in '<fuera>' -> BUILD-061
  I6  una unidad DENTRO de la jaula pero fuera de la carpeta del proyecto,
      alcanzada por su in, con un {$I} de fuera -> BUILD-028 (su directiva se
      juzga como las de la carpeta del proyecto)
  I7  una entrada que no se lee (una comilla abierta) -> USES-026, sin compilar
  I8  "X:y" de otra unidad -> BUILD-062
  I9  la salida: delphi_config remove-unit de la entrada de fuera la quita y
      el build compila
  I10 (guarda) una DCCReference de fuera en el .dproj, exista o no -> BUILD-050
  I11 una unidad de un search path de la jaula (fuera de la carpeta del
      proyecto) con un {$I} de fuera -> BUILD-028
  I12 (22-dic-2026) la fuente principal en una subcarpeta: dcc abre el in desde la carpeta del .dproj, y se juzgaba desde
      la de la fuente; uno que visto desde alli quedaba dentro metia en el exe un fichero de fuera -> BUILD-061
  I13 otra fuente que la del <MainSource> escrito: un DelphiCompile con su Include, un $(X) o un %2E en el nombre, un
      .optset. dcc compilaba esa y se leia la otra
  I14 un in que no esta en la primera clausula: la otra rama de un condicional, un {$I} de su carpeta o del search path

Uso:  python tests/python/test_build_in_fuera_1230.py [ruta-a-DelphiLspMcp.exe]
"""
import os, glob
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('build_in_fuera_1230')
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
os.makedirs(JAIL)
UNIDAD = os.path.splitdrive(JAIL)[0].upper()
OTRA_UNIDAD = 'Y:' if UNIDAD == 'Z:' else 'Z:'


def escribe(p, texto, nl='\r\n'):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w', encoding='utf-8', newline=nl).write(texto)


def unidad(nombre, extra=''):
    return ('unit %s;\n\ninterface\n\nfunction Dame%s: Integer;\n\nimplementation\n\n%s'
            'function Dame%s: Integer;\nbegin\n  Result := 1;\nend;\n\nend.\n' % (nombre, nombre, extra, nombre))


escribe(os.path.join(FUERA, 'UFuera.pas'), unidad('UFuera'))
escribe(os.path.join(FUERA, 'secreto.inc'), '// de fuera\n')
OTRA = os.path.join(JAIL, 'otra')
escribe(os.path.join(OTRA, 'UOtra.pas'), unidad('UOtra', '{$I %s}\n\n' % os.path.join(FUERA, 'secreto.inc')))
LIB = os.path.join(JAIL, 'lib')
escribe(os.path.join(LIB, 'ULib.pas'), unidad('ULib', '{$I %s}\n\n' % os.path.join(FUERA, 'secreto.inc')))

EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'LOCALAPPDATA': os.path.join(BASE, 'appdata')}),
               nombre='build_in_fuera_1230', t=300)
try:
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'PIn', 'dir': os.path.join(JAIL, 'PIn')})
    dprs = glob.glob(os.path.join(JAIL, 'PIn', '**', 'PIn.dpr'), recursive=True)
    check('I0 (preparacion) el proyecto de consola nace', bool(dprs), r[:300])
    DPR = dprs[0]
    DPROJ = DPR[:-4] + '.dproj'
    PDIR = os.path.dirname(DPR)
    escribe(os.path.join(PDIR, 'UDentro.pas'), unidad('UDentro'))
    DPR_0 = open(DPR, encoding='utf-8-sig').read()
    DPROJ_0 = open(DPROJ, encoding='utf-8-sig').read()
    assert 'uses' in DPR_0 and '<ItemGroup>' in DPROJ_0

    def paso(dpr=lambda s: s, dproj=lambda s: s):
        """El proyecto como nacio con UN cambio, y su build: (el JSON, su texto)."""
        open(DPR, 'w', encoding='utf-8').write(dpr(DPR_0))
        open(DPROJ, 'w', encoding='utf-8').write(dproj(DPROJ_0))
        rb = srv.call('delphi_build', {'project': DPROJ, 'platform': 'Win64', 'config': 'Debug'}, t=300)
        return mc.como_json(rb), rb

    def con_uses(entrada):
        return lambda s: s.replace('uses', 'uses\n  %s,' % entrada, 1)

    def sin_compilar(j):
        return j.get('success') is not True

    fuera = os.path.join(FUERA, 'UFuera.pas')
    j1, r1 = paso(con_uses("UFuera in '%s'" % fuera))
    check('I1 uses UFuera in <fuera, existe>: BUILD-061 y no se compila',
          mc.abre(r1, 'SR_BUILD_IN_FUERA_FMT') and sin_compilar(j1), r1[:400])
    no_existe = os.path.join(FUERA, 'NoExiste.pas')
    j2, r2 = paso(con_uses("UNoExiste in '%s'" % no_existe))
    check('I2 ...una de fuera que NO existe: la misma negativa (no hay oraculo de existencia)',
          mc.abre(r2, 'SR_BUILD_IN_FUERA_FMT') and sin_compilar(j2) and
          # (la ruta llega enmascarada, srvc:\...: se compara con el nombre del fichero cambiado)
          r2.replace('NoExiste.pas', 'X.pas').replace('UNoExiste', 'X') ==
          r1.replace('UFuera.pas', 'X.pas').replace('UFuera', 'X'),
          (r1[:300], r2[:300]))
    rel = os.path.relpath(fuera, PDIR)
    j3, r3 = paso(con_uses("UFuera in '%s'" % rel))
    check('I3 ...relativa que sale por ..\\: BUILD-061', mc.abre(r3, 'SR_BUILD_IN_FUERA_FMT') and sin_compilar(j3),
          (rel, r3[:400]))
    j4, r4 = paso(con_uses("UDentro in 'UDentro.pas'"))
    check('I4 (control) uses UDentro in \'UDentro.pas\': compila', j4.get('success') is True, r4[:400])
    j6, r6 = paso(con_uses("UOtra in '%s'" % os.path.relpath(os.path.join(OTRA, 'UOtra.pas'), PDIR)))
    check('I6 una unidad de la jaula fuera de la carpeta del proyecto, por su in, con un {$I} de fuera: '
          'BUILD-028 (su directiva se juzga)', mc.abre(r6, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and sin_compilar(j6),
          r6[:400])
    j7, r7 = paso(con_uses("UMal in 'abierto.pas"))
    check('I7 una entrada con la comilla abierta: USES-026 y no se compila',
          mc.abre(r7, 'SR_USES_ENTRADA_ILEGIBLE_FMT') and sin_compilar(j7), r7[:400])
    j8, r8 = paso(con_uses("UOtraUnidad in '%sUOtraUnidad.pas'" % OTRA_UNIDAD))
    check('I8 "%sx" (la carpeta actual de otra unidad): BUILD-062' % OTRA_UNIDAD,
          mc.abre(r8, 'SR_BUILD_IN_NO_VERIFICABLE_FMT') and sin_compilar(j8), r8[:400])

    # I12: la fuente principal en una subcarpeta. Visto desde ella, el mismo in quedaba DENTRO (y con un senuelo alli)
    hondo = os.path.join(PDIR, 'a', 'b', 'c', 'PIn.dpr')
    escribe(os.path.join(PDIR, 'a', 'fuera', 'UFuera.pas'), unidad('UFuera'))
    escribe(hondo, con_uses("UFuera in '%s'" % rel)(DPR_0))
    j12, r12 = paso(dproj=lambda s: s.replace('<MainSource>PIn.dpr', '<MainSource>a\\b\\c\\PIn.dpr'))
    check('I12 un in relativo con la fuente principal en a\\b\\c: se juzga desde la carpeta del .dproj, como lo abre dcc: '
          'BUILD-061 (ROJO en 1.36.2: compilaba el de fuera de las raices)',
          mc.abre(r12, 'SR_BUILD_IN_FUERA_FMT') and sin_compilar(j12), r12[:400])
    escribe(hondo, con_uses("UDentro in 'UDentro.pas'")(DPR_0))
    j12, r12 = paso(dproj=lambda s: s.replace('<MainSource>PIn.dpr', '<MainSource>a\\b\\c\\PIn.dpr'))
    check('I12 (control) ...y uno de la carpeta del .dproj compila', j12.get('success') is True, r12[:400])
    mc.borra(os.path.join(PDIR, 'a'))

    # I13: otra fuente que la que se leia; I14: el in donde no se miraba. Todas compilaban el de fuera
    malo, OTRO = con_uses("UFuera in '%s'" % fuera), os.path.join(PDIR, 'Otro.dpr')
    escribe(OTRO, malo(DPR_0).replace('program PIn', 'program Otro'))
    OPT = os.path.join(PDIR, 'x.optset')
    escribe(OPT, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\n <PropertyGroup><MainSource>Otro.dpr'
            '</MainSource></PropertyGroup>\n</Project>\n')
    for que, de, a_que in (('<DelphiCompile Include="Otro.dpr">', 'Include="$(MainSource)"', 'Include="Otro.dpr"'),
                           ('un $(X) en el <MainSource>', '<MainSource>PIn.dpr', '<MainSource>$(NoExiste)Otro.dpr'),
                           ('un %2E en el <MainSource>', '<MainSource>PIn.dpr', '<MainSource>Otro%2Edpr'),
                           ('el <MainSource> en un .optset importado', '</MainSource>',
                            '</MainSource></PropertyGroup><Import Project="x.optset"/><PropertyGroup>')):
        j13, r13 = paso(dproj=lambda s: s.replace(de, a_que, 1))
        check('I13 %s: lo que nombra Otro.dpr se juzga, sin compilar (ROJO en 1.36.2: el de fuera en el exe)' % que,
              mc.abre(r13, 'SR_BUILD_IN_FUERA_FMT') and sin_compilar(j13) and de in DPROJ_0, r13[:300])
    escribe(OTRO, DPR_0.replace('program PIn', 'program Otro').replace('{$R *.res}', ''))
    j13, r13 = paso(dproj=lambda s: s.replace('Include="$(MainSource)"', 'Include="Otro.dpr"', 1))
    check('I13 (control) ...y otra fuente sana compila', j13.get('success') is True, r13[:300])
    os.remove(OTRO)
    os.remove(OPT)

    escribe(os.path.join(PDIR, 'usos.inc'), "uses UFuera in '%s';\n" % fuera)
    escribe(os.path.join(LIB, 'usoslib.inc'), "uses UFuera in '%s';\n" % fuera)
    escribe(os.path.join(PDIR, 'en.inc'), 'in\n')
    escribe(os.path.join(PDIR, 'ruta.inc'), "'%s'\n" % fuera)
    os.remove(os.path.join(LIB, 'ULib.pas'))
    for que, texto, busca in (
            ('en la otra rama de un condicional', "{$IFDEF NADA}\nuses System.SysUtils;\n{$ELSE}\nuses UFuera in '" + fuera + "';\n{$ENDIF}", ''),
            ('en un {$I} de su carpeta', '{$I usos.inc}', ''),
            ('en un {$I} del search path', '{$I usoslib.inc}', os.path.relpath(LIB, PDIR)),
            ('detras de otra ruta, la de la rama activa',
             "{$IFDEF NADA}\nuses System.SysUtils;\n{$ENDIF}\nuses UFuera in {$IFDEF NADA} 'UDentro.pas' {$ELSE} '" + fuera + "' {$ENDIF};", ''),
            ('detras de un texto que acaba en "in"',
             "{$IFDEF NADA} const S = 'X in '; {$ENDIF}\nuses UFuera in '" + fuera + "';", ''),
            ('partido: la palabra en un {$I}', "uses UFuera {$I en.inc} '" + fuera + "';", ''),
            ('partido: la ruta en un {$I}', "{$IFDEF NADA}\nuses System.SysUtils;\n{$ENDIF}\nuses UFuera in {$I ruta.inc};", '')):
        j14, r14 = paso(lambda s: 'program PIn;\n' + texto + '\nbegin\nend.\n',
                        lambda s: s.replace('<MainSource>', '<DCC_UnitSearchPath>%s</DCC_UnitSearchPath><MainSource>' % busca, 1))
        check('I14 el in %s: negado (ROJO en 1.36.2)' % que, sin_compilar(j14) and
              any(mc.abre(r14, n) for n in ('SR_BUILD_IN_FUERA_FMT', 'SR_BUILD_IN_NO_VERIFICABLE_FMT', 'SR_USES_ENTRADA_ILEGIBLE_FMT')), r14[:300])
    escribe(os.path.join(LIB, 'ULib.pas'), unidad('ULib', '{$I %s}\n\n' % os.path.join(FUERA, 'secreto.inc')))
    j14, r14 = paso(lambda s: "program PIn;\nuses System.SysUtils;\nbegin\n  // UVieja in 'C:\\Vieja\\UVieja.pas'\n"
                    "  for var C in 'abc' do\n    Write(C);\n  Writeln('X in ''C:\\Temp\\a.pas''');\nend.\n")
    check('I14 (control) un in de un comentario, de una cadena o de un for no es una unidad: compila',
          j14.get('success') is True, r14[:300])

    # I9: la salida que dice la negativa
    open(DPR, 'w', encoding='utf-8').write(con_uses("UFuera in '%s'" % fuera)(DPR_0))
    open(DPROJ, 'w', encoding='utf-8').write(DPROJ_0)
    rr = srv.call('delphi_config', {'command': 'remove-unit', 'project': DPROJ, 'path': fuera})
    rb = srv.call('delphi_build', {'project': DPROJ, 'platform': 'Win64', 'config': 'Debug'}, t=300)
    check('I9 la salida: remove-unit de la entrada de fuera la quita del .dpr y el build compila',
          'UFuera' not in open(DPR, encoding='utf-8-sig').read() and mc.como_json(rb).get('success') is True,
          (rr[:300], rb[:300]))

    # I10: la DCCReference de fuera, exista o no (guarda: la juzga LecturasDelBuildDenegadas)
    for ruta in (fuera, no_existe):
        j, rd = paso(dproj=lambda s, ruta=ruta: s.replace('<ItemGroup>', '<ItemGroup>\n        '
                                                          '<DCCReference Include="%s"/>' % ruta, 1))
        check('I10 una DCCReference de fuera (%s): BUILD-050' % ('existe' if ruta == fuera else 'no existe'),
              mc.abre(rd, 'SR_BUILD_LECTURA_FUERA_FMT') and sin_compilar(j), rd[:400])

    # I11: por un search path de la jaula, fuera de la carpeta del proyecto
    j11, r11 = paso(con_uses('ULib'), lambda s: s.replace('<ItemGroup>', '<PropertyGroup>\n        '
                    '<DCC_UnitSearchPath>%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>\n    </PropertyGroup>\n'
                    '    <ItemGroup>' % LIB, 1))
    check('I11 una unidad de un search path de la jaula con un {$I} de fuera: BUILD-028',
          mc.abre(r11, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and sin_compilar(j11), r11[:400])

    # I5: un paquete con contains de fuera
    r = srv.call('delphi_create', {'kind': 'project-package', 'name': 'PkIn', 'dir': os.path.join(JAIL, 'PkIn')})
    dpks = glob.glob(os.path.join(JAIL, 'PkIn', '**', 'PkIn.dpk'), recursive=True)
    check('I5 (preparacion) el paquete nace', bool(dpks), r[:300])
    if dpks:
        dpk = open(dpks[0], encoding='utf-8-sig').read()
        if 'contains' in dpk:
            dpk = dpk.replace('contains', "contains\n  UFuera in '%s'," % fuera, 1)
        else:
            dpk = dpk.replace('end.', "contains\n  UFuera in '%s';\n\nend." % fuera, 1)
        open(dpks[0], 'w', encoding='utf-8').write(dpk)
        rp = srv.call('delphi_build', {'project': dpks[0][:-4] + '.dproj', 'platform': 'Win64', 'config': 'Debug'},
                      t=300)
        check('I5 un .dpk con contains UFuera in <fuera>: BUILD-061',
              mc.abre(rp, 'SR_BUILD_IN_FUERA_FMT') and sin_compilar(mc.como_json(rp)), rp[:400])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('lo que lee el in de la fuente principal, V14 de la 1.23')
