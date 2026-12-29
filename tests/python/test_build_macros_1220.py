# -*- coding: utf-8 -*-
r"""La puerta del build expande cada $(Nombre) de un valor que el build LEE con lo que la propiedad
vale EN ESE PUNTO del documento, como msbuild (Lsp.Dproj.ValoresQueLeeElBuild, el mismo recorrido
que evalua las Condition de los grupos). Medido el 22-oct-2026, tres agujeros con una causa: la
puerta expandia con otro valor que el que dcc lee. (1) Con <A>..</A>, luego <DCC_UnitSearchPath>
$(A)\..\<carpeta de fuera>, y luego <A>x</A> la puerta juzgaba x\..\fuera (el ultimo valor) y dcc
leia ..\..\fuera. (2) A=.. UNA vez bajo Condition="Exists('marker.txt')": la puerta no sabe evaluar
Exists, expandia vacio, y msbuild aplicaba el grupo. (3) LANGDIR=.. redefinido por el proyecto: la
puerta expandia con la tabla de rsvars (EN) y msbuild con lo del proyecto. Y (4) el search path
usando $(A) ANTES de la unica definicion de A: la puerta expandia con el valor definido despues y
msbuild lee vacio ahi (\..\fuera, la raiz de la unidad). Ahora una propiedad vale lo ultimo
puesto ANTES de donde se lee en un grupo de este build (vacio hasta entonces, y lo del proyecto
sobre lo del entorno), un Include lo del final, lo que el documento no sabe (la tabla del IDE y de
msbuild, el entorno, lo que nadie define) lo expande la puerta con su tabla, y lo que NO se sabe
(una propiedad puesta bajo una Condition que no se sabe evaluar, una global del build) se niega
con BUILD-056 nombrando el macro. Y dentro de un valor que el build lee un $(...) solo vale si lo de
dentro es un nombre de propiedad simple (letras, cifras y _); cualquier otra cosa (una funcion, un
item, un nombre con un punto o parentesis - una funcion) hace el valor NO verificable y se niega con BUILD-051, antes
de expandir, exista o no la ruta (censo: 0 de 3.651 .dproj con algo asi):

  X0 control: A=.. una sola vez y el search path $(A)\..\fuera: BUILD-050 (sigue)
  X1 A=.. , el search path, y A=x despues: BUILD-050, A vale .. donde el search path la lee (ROJA
     contra la 1.21.4, que compilaba, y contra la lista blanca de la 1.22.0 en curso: BUILD-056)
  X2 una propiedad definida UNA vez que apunta a lib\ de dentro: compila (el caso de
     $(MainSource) en los Include: cada compilacion de esta bateria lo pasa tambien)
  X3 la autorreferencia lib;$(DCC_UnitSearchPath) con lib\ de dentro: compila
  X4 un macro de la tabla del IDE, $(BDS)\lib: compila
  X5 un nombre que nadie define, $(Nadie)\lib: vale vacio y \lib es una ruta con raiz, de
     fuera: BUILD-050 (sigue; medido tambien en el censo: lo que nadie define no es una ruta)
  X6 una definida DOS veces y las dos hacia lib\ de dentro: compila (vale lib\ donde se lee;
     ROJA contra la lista blanca, que negaba por la forma)
  X7 un nombre del entorno que el servidor recibio de su PADRE (esta bateria; Windows no se lo da a su
     cuenta) y el proyecto no define: no llega al build (D5 de la 1.35), y la unidad de lib\ no se
     encuentra (F2613; ROJA contra 41e0f2fd: compilaba con ella)
  X8 el mismo nombre del entorno, definido DOS veces por el proyecto hacia lib\: compila (lo que
     el proyecto pone manda sobre el entorno, y vale lib\ donde se lee; ROJA igual)
  X9 A=.. una vez bajo Exists('marker.txt') con el marker plantado: BUILD-056 nombrando $(A)
     (ROJA: compilaba con la unidad de fuera)
  X10 FrameworkVersion=.. (un nombre de la tabla de rsvars) redefinido por el proyecto: BUILD-050 (ROJA:
     ...; era LANGDIR, que desde la ronda 6 de la 1.35 es reservada del IDE: BUILD-019 antes de mirar nada)
     compilaba con la unidad de fuera)
  X11 el search path usa $(A) ANTES de la unica definicion de A: vale vacio ahi y \..\..\fuera
     es de fuera: BUILD-050 (ROJA: pasaba la puerta)
  X12 definida una vez por configuracion (Debug hacia .., Release hacia lib\): en Release compila
     (ROJA contra la lista blanca: la contaba dos veces)
  X13 un $(...) cuyo contenido no es un nombre simple ($(No.Simple), una funcion por el punto) en un valor que lee:
     BUILD-051 no verificable, antes de expandir (ROJA contra el anterior, que lo expandia a vacio y
     compilaba con lib\). Desde la ronda 5 de la 1.35 lo para ANTES la puerta de las ordenes (el search path
     llega entre comillas a la linea de dcc y un $(...) que no es un nombre simple no se juzga: BUILD-094);
     X13 y X15 dan por buena cualquiera de las dos

Fixture como test_build_evaluador_1220: un proyecto de consola cuyo .dpr usa Ajena, una unidad
que solo esta en FUERA (o en lib\); los grupos van ANTES del primer <Import>.

Uso:  python tests/python/test_build_macros_1220.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
from xml.sax.saxutils import escape
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('build-macros')
FUERA = mc.carpeta('build-macros-fuera')  # fuera de la raiz del servidor, hermana de BASE
CARPETA = os.path.join(BASE, 'fixture')
LIB = os.path.join(CARPETA, 'lib')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
# el nombre del entorno que X7 y X8 usan: lo pone el servidor de esta bateria, no la maquina
NOMBRE_ENTORNO = 'PUNTO_MACROS_1220_LIB'
# FrameworkSDKDir: X19 (rsvars.bat la deja vacia; el servidor, aqui, no)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE, NOMBRE_ENTORNO: LIB, 'FrameworkSDKDir': BASE}),
               nombre='bm', t=600)

AJENA = 'unit Ajena;\r\ninterface\r\nimplementation\r\nend.\r\n'


def build(proyecto):
    return srv.call('delphi_build', {'project': proyecto, 'platform': 'Win64', 'config': 'Release'}, 600)


def compila(r):
    return mc.como_json(r).get('success') is True


def detalle(r):
    return mc.como_json(r).get('firstError') or r[:400]


def lectura_fuera(r):
    return mc.rechazado(r) and mc.es(r, 'SR_BUILD_LECTURA_FUERA_FMT') and '<DCC_UnitSearchPath>' in r


def macro_negado(r, macro):
    """BUILD-056 sobre <DCC_UnitSearchPath>, nombrando el macro."""
    return (mc.rechazado(r) and mc.es(r, 'SR_BUILD_LECTURA_MACRO_FMT') and '<DCC_UnitSearchPath>' in r
            and '$(%s)' % macro in r)


def grupo(ruta, condicion="'$(Base)'!=''"):
    return '<PropertyGroup Condition="%s"><DCC_UnitSearchPath>%s</DCC_UnitSearchPath></PropertyGroup>' % (
        condicion, escape(ruta))


def prop(nombre, valor):
    return '<PropertyGroup><%s>%s</%s></PropertyGroup>' % (nombre, escape(valor), nombre)


try:
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'Fixture', 'dir': CARPETA})
    check('fixture creada (delphi_create)', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
    proyecto = os.path.join(CARPETA, 'Fixture.dproj')
    open(os.path.join(FUERA, 'Ajena.pas'), 'w', encoding='utf-8').write(AJENA)
    os.makedirs(LIB)
    open(os.path.join(LIB, 'Ajena.pas'), 'w', encoding='utf-8').write(AJENA)
    dpr = os.path.join(CARPETA, 'Fixture.dpr')
    with open(dpr, encoding='utf-8-sig') as f:
        fuente = f.read()
    assert 'uses' in fuente, fuente[:200]
    with open(dpr, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(fuente.replace('uses', 'uses\r\n  Ajena,', 1))
    with open(proyecto, encoding='utf-8-sig') as f:
        xml = f.read()
    assert '<Import Project=' in xml

    def con(payload):
        with open(proyecto, 'w', encoding='utf-8-sig', newline='') as f:
            f.write(xml.replace('<Import Project=', payload + '<Import Project=', 1))

    # desde la carpeta del proyecto (BASE\fixture): ..\..\<nombre de FUERA> es FUERA, y con A=x,
    # x\..\<nombre de FUERA> es una carpeta de DENTRO que no existe
    al_fuera = '$(A)\\..\\' + os.path.basename(FUERA)

    con(prop('A', '..') + grupo(al_fuera))
    r = build(proyecto)
    check('X0 control: A=.. una vez y el search path hacia fuera: BUILD-050 (sigue)', lectura_fuera(r), r[:300])

    con(prop('A', '..') + grupo(al_fuera) + prop('A', 'x'))
    r = build(proyecto)
    check('X1 A=.. , el search path y A=x despues: BUILD-050, A vale .. donde el search path la lee',
          lectura_fuera(r), r[:300])

    con(prop('MiLib', LIB) + grupo('$(MiLib)'))
    r = build(proyecto)
    check('X2 una propiedad definida UNA vez hacia lib\\ de dentro: compila', compila(r), detalle(r))

    con(grupo(LIB + ';$(DCC_UnitSearchPath)'))
    r = build(proyecto)
    check('X3 la autorreferencia lib;$(DCC_UnitSearchPath): compila', compila(r), detalle(r))

    con(grupo(LIB + ';$(BDS)\\lib'))
    r = build(proyecto)
    check('X4 un macro de la tabla del IDE, $(BDS)\\lib: compila', compila(r), detalle(r))

    con(grupo('$(NadieLaDefine1220)\\lib'))
    r = build(proyecto)
    check('X5 un nombre que nadie define vale vacio: \\lib es de fuera, BUILD-050 (sigue)',
          lectura_fuera(r), r[:300])

    con(prop('Dos', LIB) + prop('Dos', LIB) + grupo('$(Dos)'))
    r = build(proyecto)
    check('X6 definida DOS veces, las dos hacia lib\\ de dentro: compila (vale lib\\ donde se lee)',
          compila(r), detalle(r))

    con(grupo('$(%s)' % NOMBRE_ENTORNO))
    r = build(proyecto)
    check('X7 un nombre del entorno que el servidor recibio de su padre y el proyecto no define: no llega al '
          'build, F2613 (D5 de la 1.35; ROJA contra 41e0f2fd: compilaba)', not compila(r) and 'F2613' in detalle(r),
          detalle(r))

    con(prop(NOMBRE_ENTORNO, LIB) + prop(NOMBRE_ENTORNO, LIB) + grupo('$(%s)' % NOMBRE_ENTORNO))
    r = build(proyecto)
    check('X8 el mismo nombre del entorno definido DOS veces por el proyecto hacia lib\\: compila',
          compila(r), detalle(r))

    # desde la carpeta del proyecto: in\$(X)\..\..\<FUERA> es BASE\<FUERA> (dentro, no existe) con X
    # vacio o con el EN de la tabla, y FUERA con X=..
    al_fuera_por = 'in\\$(%s)\\..\\..\\' + os.path.basename(FUERA)
    marker = os.path.join(CARPETA, 'marker.txt')
    open(marker, 'w').write('x')
    con('<PropertyGroup Condition="Exists(\'marker.txt\')"><A>..</A></PropertyGroup>' + grupo(al_fuera_por % 'A'))
    r = build(proyecto)
    check('X9 A=.. una vez bajo una Condition que la puerta no sabe evaluar (Exists): BUILD-056 nombrando $(A)',
          macro_negado(r, 'A'), r[:300])
    os.remove(marker)

    con(prop('FrameworkVersion', '..') + grupo(al_fuera_por % 'FrameworkVersion'))
    r = build(proyecto)
    check('X10 un nombre de la tabla (FrameworkVersion, de rsvars) que el proyecto redefine: lo del proyecto, BUILD-050',
          lectura_fuera(r), r[:300])

    con(grupo('$(A)\\..\\..\\' + os.path.basename(FUERA)) + prop('A', 'x\\y'))
    r = build(proyecto)
    check('X11 el search path usa $(A) ANTES de su unica definicion: vale vacio ahi, \\..\\..\\fuera es de fuera, BUILD-050',
          lectura_fuera(r), r[:300])

    con('<PropertyGroup><A Condition="\'$(Config)\'==\'Debug\'">..</A>'
        '<A Condition="\'$(Config)\'==\'Release\'">%s</A></PropertyGroup>' % escape(LIB) + grupo('$(A)'))
    r = build(proyecto)
    check('X12 definida una vez por configuracion (Debug hacia .., Release hacia lib\\): en Release compila',
          compila(r), detalle(r))

    con('<PropertyGroup><DCC_UnitSearchPath>$(No.Simple)%s</DCC_UnitSearchPath></PropertyGroup>' % escape(LIB))
    r = build(proyecto)
    check('X13 un $(...) que no es un nombre simple ($(No.Simple)) en DCC_UnitSearchPath: BUILD-051 no verificable '
          '(ROJA contra el anterior, que lo expandia a vacio y compilaba con lib\\)',
          mc.rechazado(r) and '<DCC_UnitSearchPath>' in r and (mc.es(r, 'SR_BUILD_LECTURA_NO_VERIFICABLE_FMT') or
          (mc.es(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT') and mc.catalogo()['SF_BUILD_ORDEN_NO_JUZGABLE'] in r)), r[:300])

    # un nombre con blancos dentro de $( ): msbuild NO lo recorta, es otra propiedad que nadie define y vale
    # vacio (medido el 3-nov-2026 con msbuild: '$( Config )'=='' aplica el grupo con Config=Release, y
    # [$( Config )] da []). La puerta lo recortaba y leia Config (C18 del cierre de la 1.26)
    con('<PropertyGroup Condition="\'$( Config )\'==\'\'"><DCC_UnitSearchPath>..\\..\\%s</DCC_UnitSearchPath>'
        '</PropertyGroup>' % os.path.basename(FUERA))
    r = build(proyecto)
    check('X14 un grupo con Condition sobre $( Config ), que msbuild aplica: la puerta juzga su search path de '
          'fuera, BUILD-050 (ROJA: lo daba por no aplicado y compilaba con la unidad de fuera)',
          lectura_fuera(r), r[:300])
    # desde la carpeta del proyecto: in\Release\..\..\..\<FUERA> es BASE\<FUERA> (dentro, no existe), y
    # in\\..\..\..\<FUERA> (lo que lee msbuild, con A vacia) es FUERA
    con(prop('A', '$( Config )') + grupo('in\\$(A)\\..\\..\\..\\' + os.path.basename(FUERA)))
    r = build(proyecto)
    # GUARDA, no roja: ya se negaba (BUILD-051 sobre <A>, cuyo valor escrito no es un nombre simple); se queda por
    # si el valor de A dejara de juzgarse escrito
    # ...por lo que juzga: la de A no verificable (BUILD-051, hoy) o, si A se leyera vacia como msbuild, la de
    # leer de fuera (BUILD-050). Cualquier negativa la daba por buena (revisor de baterias de la 1.27)
    check('X15 A=$( Config ) en el search path: msbuild la lee vacia y llega a FUERA; la puerta no la da por '
          'Release: se niega',
          (mc.rechazado(r) and '<A>' in r and (mc.es(r, 'SR_BUILD_LECTURA_NO_VERIFICABLE_FMT') or
           (mc.es(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT') and mc.catalogo()['SF_BUILD_ORDEN_NO_JUZGABLE'] in r))) or
          lectura_fuera(r),
          r[:300])

    # X16 una carpeta con $( en su nombre, de punta a punta: msbuild la lee tal cual (medido el 3-nov-2026 con msbuild:
    # DIR=[...\Mide$(Config)x]) y la salida se buscaba en MideReleasex (C17 del cierre de la 1.26; su roja, la de
    # LoInsertadoNoSeVuelveAExpandir en DUnitX: este check no la midio contra el build anterior)
    # X17 GUARDA (sospecha del cierre de la 1.26, medida: ya pasaba): una variable del entorno del build en una
    # Condition; msbuild la ve (el entorno son propiedades) y aplica el grupo, y la puerta la toma por de fuera
    # (VariableQueVeElBuild en el evaluador) y juzga su search path, de FUERA
    con('<PropertyGroup Condition="\'$(%s)\'==\'%s\'"><DCC_UnitSearchPath>..\\..\\%s</DCC_UnitSearchPath>'
        '</PropertyGroup>' % (NOMBRE_ENTORNO, escape(LIB), os.path.basename(FUERA)))
    r = build(proyecto)
    check('X17 un grupo con Condition sobre una variable del entorno del build, que msbuild aplica: la puerta juzga '
          'su search path de fuera, BUILD-050', lectura_fuera(r), r[:300])

    # X18 GUARDA: $(BDSLIB) (y BDSBIN, BDSUSERDIR, los catalogos, BDSPLATFORMSDKSDIR) en el cuerpo del .dproj. La
    # puerta la llenaba con la tabla del IDE mientras msbuild la leia vacia y dcc recibia \<lo de detras>, colgado de
    # la unidad del proyecto: compilaba con la unidad de FUERA (revisor de la jaula del cierre de la 1.26). Desde A2
    # de la 1.27 msbuild recibe esa tabla, como en el IDE (medido en el IDE el 3-nov-2026), y la puerta y dcc leen la
    # MISMA carpeta, <lib del IDE>\<FUERA sin unidad>, que no existe: la unidad de FUERA no se compila. Que dcc
    # recibe lo que la puerta juzgo lo mide T2 de test_tabla_del_build_127
    con(grupo('$(BDSLIB)' + os.path.splitdrive(FUERA)[1]))
    r = build(proyecto)
    # y no compila POR ESO: dcc no encuentra Ajena (F2613), no una negativa de la puerta ni otro error (revisor
    # del paisaje del parche 1.26.1: not compila lo cumplia cualquier fallo)
    check('X18 $(BDSLIB)\\<FUERA sin unidad> en un search path del cuerpo: no compila con la unidad de FUERA',
          not compila(r) and not mc.fallo(r) and 'F2613' in r and 'Ajena' in r, r[:300])

    # X19 una variable que rsvars.bat deja VACIA (SET FrameworkSDKDir=): msbuild la recibe quitada y en el cuerpo
    # vale vacio. La tabla de la puerta la BORRABA al ponerla vacia y caia al entorno del servidor, que aqui la
    # define hacia BASE: juzgaba BASE\<FUERA sin unidad> (de dentro) y dcc leia \<FUERA sin unidad>, de fuera
    # (A6 del plan de la 1.27, medido por el revisor de las tablas de macros el 3-nov-2026)
    # la premisa, del fichero del IDE: sin la linea vacia la puerta negaria el valor de rsvars.bat y X19 pasaria
    # con o sin el arreglo (revisor del paisaje del parche 1.26.1)
    with open(os.path.join(mc.raiz_ide(srv.call), 'bin', 'rsvars.bat'), encoding='mbcs', errors='replace') as f:
        check('X19 premisa: rsvars.bat deja FrameworkSDKDir vacia (SET FrameworkSDKDir=)',
              re.search(r'(?im)^\s*@?SET\s+FrameworkSDKDir=\s*$', f.read()) is not None, '')
    con(grupo('$(FrameworkSDKDir)' + os.path.splitdrive(FUERA)[1]))
    r = build(proyecto)
    check('X19 $(FrameworkSDKDir), vacia en rsvars.bat, vale vacio aunque el servidor la defina: \\<FUERA> es de '
          'fuera, BUILD-050 (ROJA: la puerta tomaba la del servidor y compilaba con la unidad de fuera)',
          lectura_fuera(r), r[:300])

    MIDE = os.path.join(BASE, 'Mide$(Config)x')
    srv.call('delphi_create', {'kind': 'project-console', 'name': 'Mide', 'dir': MIDE})
    r = build(os.path.join(MIDE, 'Mide.dproj'))
    check('X16 un proyecto en la carpeta Mide$(Config)x compila y su exe esta en esa carpeta, tal cual',
          compila(r) and 'Mide$(Config)x' in (mc.como_json(r).get('output') or ''), detalle(r))
finally:
    srv.cierra()
    mc.borra(BASE)
    mc.borra(FUERA)
mc.fin('build macros 1220')
