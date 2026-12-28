"""1.35: los FIX de la pasada del paisaje que no tienen bateria propia, cada uno con su roja.

La pasada (censo de composiciones repetidas, revisores por familias sobre todo src y uno calibrado)
dejo la lista del vault projects/lsp-mcp-server/decisions/cierre-1-35-0.md. Los que tocaban una
bateria que ya los recorria llevan su check alli (test_set_clase_135 K14/K15, test_campo_otra_clase_135
F5...); estos no tenian ninguna.

  T1 (B5) un componente con su TabOrder escrito DOS veces (a mano: el lector se queda con la ultima)
     llevado a otro padre: el juez del orden se preguntaba sin la ULTIMA linea y leia la primera, la
     vieja, lo ponia el primero y renumeraba a sus hermanos (Boton2 al 0, Boton1 al 1), y la primera
     linea se quedaba en el fichero con el 0. Ahora el juez sin ninguna (DeleteProp, todas las veces
     que esta) y el numero en cada una (SetProp, la regla de set): el ultimo de su tabulador nuevo,
     como uno sin duplicado (ROJO contra 33a25b86)
  T2 (C4) un .dproj con un MainSource por configuracion (escrito a mano: ni el IDE ni delphi_config lo
     escriben): delphi_test juzgaba el PRIMERO del fichero y msbuild compilaba el de la config. Base Cn.dpr
     (no es un test), Release Tc.dpr (DUnitX): en Debug dice que no es un test (guarda); en Release corre
     el test (ROJO contra 3a30e53c: decia que Cn.dpr no era un test)
  T3 (P12) un fichero bajo una carpeta con enye, nombrado primero con la enye en mayuscula y despues en
     minuscula: delphi_diagnostics daba 0 errores la segunda vez. MEDIDO en la 1.34.0 publicada: E2003 con
     la primera, 0 errores con la otra y con la del disco. LA CAUSA, medida: arreglar solo la comparacion
     de uris (SameText solo pliega ASCII) la dejaba en rojo; dandole al motor la grafia del disco
     (GrafiaDelDisco en PathToUri y en la sesion), verde: DelphiLSP toma el mismo fichero en otra caja no
     ASCII por OTRO documento, fuera de su proyecto, y su lint sale vacio (ROJO contra 3a30e53c)
"""
import atexit
import glob
import os
import mcp_cliente as mc
from mcp_cliente import check

# larga: con la 8.3 del temporal el servidor alarga la ruta con las mayusculas del DISCO, y T3 (la misma carpeta en dos
# cajas) pasaba contra la 1.30.0, que tiene el fallo (medido el 28-dic-2026)
BASE = mc.larga(mc.carpeta('pasada_paisaje_135'))
JAIL = os.path.join(BASE, 'jail')
VCL = os.path.join(JAIL, 'vcl')
os.makedirs(VCL)
atexit.register(mc.borra, BASE)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_ALLOW_TESTS': '1'}), nombre='pasada-paisaje-135',
             t=600)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Pp', 'dir': VCL})
    F = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    r = d(command='insert', path=F, items=[
        {'classname': 'TPanel', 'component': 'Panel1', 'props': 'Left=8;Top=8;Width=300;Height=120'},
        {'classname': 'TButton', 'component': 'Boton1', 'parent': 'Panel1', 'props': 'Left=8;Top=8'},
        {'classname': 'TButton', 'component': 'Boton2', 'parent': 'Panel1', 'props': 'Left=8;Top=40'},
        {'classname': 'TEdit', 'component': 'Entrada', 'props': 'Left=8;Top=200'}])
    texto = mc.lee(F)
    check('fixture: un panel con dos botones y un edit fuera', not mc.fallo(r) and 'object Entrada: TEdit' in texto,
          r[:300])

    # T1 (B5)
    lineas = texto.split('\r\n')
    desde = [i for i, l in enumerate(lineas) if 'object Entrada: TEdit' in l][0]
    n_tab = [i for i in range(desde, len(lineas)) if lineas[i].strip().startswith('TabOrder = ')][0]
    linea_tab = lineas[n_tab]
    # (atline: la misma linea esta en Boton2, otra sangria)
    r = s.call('delphi_edit', {'path': F, 'old': linea_tab, 'atline': n_tab + 1, 'new': linea_tab.replace(
        linea_tab.strip(), 'TabOrder = 0') + '\r\n' + linea_tab}, t=300)
    check('fixture T1: Entrada con su TabOrder escrito dos veces (la primera, 0)',
          mc.lee(F).count('TabOrder = 0') >= 2 and not mc.fallo(r), r[:300])
    r = d(command='set', path=F, component='Entrada', parent='Panel1')
    j = mc.como_json(r) or {}
    despues = mc.lee(F)
    entrada = despues[despues.index('object Entrada: TEdit'):]
    entrada = entrada[:entrada.index('\r\n    end')]
    check('T1 (B5) llevado a Panel1 con su TabOrder dos veces: el ultimo de su tabulador nuevo (2) en sus DOS '
          'lineas, como set (el lector se queda con la ultima y el IDE las guarda iguales) - y sin tocar a sus '
          'hermanos: el juez, preguntado sin la ultima, leia la primera (0) y movia Boton2 al 0 y Boton1 al 1 '
          '(ROJO contra 33a25b86)',
          j.get('moved') == 'Entrada' and j.get('tabOrder') == 2 and entrada.count('TabOrder = 2') == 2
          and 'TabOrder = 0' not in entrada and not any('TabOrder' in x for x in j.get('othersWritten') or []),
          (r[:700], entrada))

    # T2 (C4)
    C4 = os.path.join(JAIL, 'c4')
    r = s.call('delphi_create', {'kind': 'project-test', 'name': 'Tc', 'dir': C4})
    dproj = os.path.join(C4, 'Tc.dproj')
    with open(os.path.join(C4, 'Cn.dpr'), 'wb') as h:
        h.write(b'program Cn;\r\n\r\n{$APPTYPE CONSOLE}\r\n\r\nbegin\r\nend.\r\n')
    x = open(dproj, 'rb').read()
    # la base compila Cn.dpr (un programa que no es un test) y Release, Tc.dpr (el test): un .dproj
    # escrito a mano por una persona (ni el IDE ni delphi_config ponen un MainSource por configuracion)
    cabecera = b"<PropertyGroup Condition=\"'$(Cfg_2)'!=''\">"
    hay = b'<MainSource>Tc.dpr</MainSource>' in x and cabecera in x
    x = x.replace(b'<MainSource>Tc.dpr</MainSource>', b'<MainSource>Cn.dpr</MainSource>', 1)
    x = x.replace(cabecera, cabecera + b'\r\n        <MainSource>Tc.dpr</MainSource>', 1)
    with open(dproj, 'wb') as h:
        h.write(x)
    check('fixture T2: un test DUnitX cuyo .dproj compila Cn.dpr en la base y Tc.dpr en Release',
          hay and not mc.fallo(r), r[:300])
    r = s.call('delphi_test', {'command': 'run', 'project': dproj, 'config': 'Debug'}, t=600)
    check('T2 (guarda) en Debug la fuente es Cn.dpr, que no es un test: TEST lo dice',
          mc.fallo(r) and mc.es(r, 'SR_TEST_NOTATEST_FMT') and 'Cn.dpr' in r, r[:300])
    r = s.call('delphi_test', {'command': 'run', 'project': dproj, 'config': 'Release'}, t=600)
    j = mc.como_json(r) or {}
    check('T2 (C4) en Release la fuente es la que msbuild compila en Release, Tc.dpr: corre su test (ROJO '
          'contra 3a30e53c: juzgaba el primer MainSource del .dproj, Cn.dpr, y decia que no era un test)',
          not mc.fallo(r) and j.get('framework') == 'DUnitX' and j.get('config') == 'Release', r[:500])

    # T3 (P12): la carpeta con una letra no ASCII, nombrada en dos cajas
    def diag(ruta):
        for _ in range(8):
            r = s.call('delphi_diagnostics', {'path': ruta}, t=300)
            j = mc.como_json(r) or {}
            if j.get('status') != 'in-progress':
                break
        return j, r

    P12 = os.path.join(JAIL, 'Ñandú')
    r = s.call('delphi_create', {'kind': 'project-console', 'name': 'Pn', 'dir': P12})
    dpr = os.path.join(P12, 'Pn.dpr')
    r2 = s.call('delphi_edit', {'path': dpr, 'old': "    Writeln('Pn running');",
                                'new': "    Writeln('Pn running');\r\n    NoExisteEsto := 1;"}, t=300)
    check('fixture T3: un programa con un E2003 bajo una carpeta con enye', not mc.fallo(r) and not mc.fallo(r2),
          (r[:200], r2[:200]))
    j1, r1 = diag(os.path.join(JAIL, 'ÑANDÚ', 'Pn.dpr'))
    check('fixture T3: nombrado con la enye en MAYUSCULA, el motor da su E2003', j1.get('errors') == 1, r1[:300])
    j2, r2 = diag(os.path.join(JAIL, 'ñandú', 'Pn.dpr'))
    check('T3 (P12) el MISMO fichero nombrado con la enye en minuscula: su E2003 tambien (ROJO contra 3a30e53c y '
          'la 1.34.0: 0 errores, el motor lo tomaba por otro documento fuera de su proyecto)',
          j2.get('errors') == 1, r2[:300])
finally:
    s.cierra()

mc.fin('1.35: los FIX de la pasada del paisaje sin bateria propia')
