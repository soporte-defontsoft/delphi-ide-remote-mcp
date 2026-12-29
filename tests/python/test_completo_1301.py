# -*- coding: utf-8 -*-
"""1.30.1: lo que el test completo de Hermes (2-dic-2026, 352 llamadas sobre todas las tools) dio por friccion, medido
en vivo antes de arreglarlo.

  G1 delphi_styles lint/build: STYLE-070 contaba como "1 more text .style in subfolders" la copia que un clone o un
     set deja en la papelera (__delphi-patch conserva el nombre). Su recorrido era WalkFiles a pelo, que ENTRA en la
     papelera; ahora es EL paseo de un arbol de codigo (WalkBajoLaRaiz): sin papelera ni salida de compilacion, y
     uno de verdad en una subcarpeta se sigue contando
  G2 delphi_config get-property de una CLAVE de VerInfo_Keys (FileVersion, ProductVersion): decia "not set" de la
     version que set-version acababa de escribir; ahora dice la clave del build. Y set-property de una clave
     escribia un <FileVersion> suelto que nada lee (los .targets de la 37.0 no lo leen) diciendo que el IDE lo
     respeta: CFG-158 y nada escrito. Uno que ya estuviera (de antes) se ve con la clave al lado, y se quita
  G3 GUARD-025 (un fichero nombrado con separador final): "and it is a FILE (or a file goes there)" no decia que
     nombrar a una copia de UN fichero a "Carpeta\\"; ahora dice el nombre entero del fichero
  G4 delphi_delete / delphi_move: quien referencia lo movido se buscaba en la raiz ENTERA desde su borde (con la raiz
     en un NAS, 15 s por borrar una carpeta con un .txt, y MOVE-007 nombraba carpetas de otros proyectos). Ahora,
     subiendo desde su carpeta y, desde cada una, hasta 3 niveles por debajo: lo medido en 8.173 referencias reales
     de 787 proyectos (David: "el 2 habria que arreglarlo")

Uso:  python tests/python/test_completo_1301.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import json
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('completo_1301')
atexit.register(mc.borra, BASE)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_conversor=True)
ENV = mc.entorno({'DELPHI_MCP_ROOTS': JAIL})

ESTILO = ("object TStyleContainer\n  object TLayout\n    StyleName = 'mibotonstyle'\n    object TText\n"
          "      StyleName = 'text'\n      Text = 'dentro'\n    end\n  end\nend\n")


def escribe(p, texto):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, 'w', encoding='utf-8', newline='\n') as f:
        f.write(texto)


def bytes_de(p):
    with open(p, 'rb') as f:
        return f.read()


def corto(t):
    return ' '.join(str(t).split())[:300]


def copias_en_papelera(carpeta, nombre):
    return [os.path.join(r, f) for r, _, fs in os.walk(os.path.join(carpeta, mc.PAPELERA))
            for f in fs if f == nombre]


srv = mc.Stdio(EXE, ENV, nombre='completo-1301', t=300)
try:
    # ------------------------------------------------------------------ G1
    EST = os.path.join(JAIL, 'Estilos')
    UNO = os.path.join(EST, 'Uno.style')
    escribe(UNO, ESTILO)
    r = srv.call('delphi_styles', {'command': 'clone', 'path': UNO, 'style': 'mibotonstyle',
                                   'name': 'mibotonstyle2'})
    check('G1 preparacion: el clone escribe (STYLE-014)', mc.abre(r, 'SN_STYLES_CLONED_FMT'), corto(r))
    check('G1 preparacion: ...y deja su copia en la papelera CON su nombre (si no, la prueba no mide nada)',
          len(copias_en_papelera(EST, 'Uno.style')) == 1, copias_en_papelera(EST, 'Uno.style'))
    d = mc.como_json(srv.call('delphi_styles', {'command': 'lint', 'path': EST})) or {}
    check('G1 lint de la carpeta: sin STYLE-070 - la copia de la papelera no es "1 more text .style". ROJO contra '
          'produccion (contaba la papelera)', 'subfolderNote' not in d and d.get('styleFiles') == 1,
          {k: d.get(k) for k in ('styleFiles', 'subfolderNote')})
    # el control: uno de verdad en una subcarpeta se sigue contando; uno en la salida de compilacion, no
    escribe(os.path.join(EST, 'origen', 'Dos.style'), ESTILO)
    escribe(os.path.join(EST, 'Win64', 'Debug', 'Tres.style'), ESTILO)
    d = mc.como_json(srv.call('delphi_styles', {'command': 'lint', 'path': EST})) or {}
    nota = d.get('subfolderNote', '')
    check('G1 control: uno de verdad en origen\\ si cuenta (STYLE-070 con 1), ni la papelera ni Win64\\Debug',
          mc.abre(nota, 'SN_STYLES_SUBCARPETAS_FMT') and mc.trozo_de_formato('SN_STYLES_SUBCARPETAS_FMT', 0, 1) in nota,
          corto(nota))
    # G1b (Hermes, dirigido de la 1.30.1: "cuenta pero no nombra", y la nota pedia pasar una subcarpeta sin decir
    # cual): dice DONDE, la carpeta que se pasa como path, y nada de la papelera ni de la salida
    check('G1b STYLE-070 nombra la carpeta origen, la que se pasa como path. ROJO contra produccion (sin carpetas)',
          mc.virtual(mc.larga(os.path.join(EST, 'origen'))).lower() in nota.lower() and
          mc.PAPELERA.lower() not in nota.lower() and 'win64' not in nota.lower(), corto(nota))
    # ...con tope: 12 carpetas con estilos, nombra 10 y cuenta las otras 2 (ConTope)
    for i in range(11):
        escribe(os.path.join(EST, 'tema%02d' % i, 'T.style'), ESTILO)
    d = mc.como_json(srv.call('delphi_styles', {'command': 'build', 'path': EST})) or {}
    nota = d.get('subfolderNote', '')
    check('G1b build: 12 en 12 subcarpetas, nombra 10 y "(and 2 more)" (ConTope; build escribe la misma nota que lint)',
          mc.trozo_de_formato('SN_STYLES_SUBCARPETAS_FMT', 0, 12) in nota and '(and 2 more)' in nota and
          nota.lower().count('\\tema') + nota.lower().count('\\origen') == 10,
          corto(nota))
    # G1c: una carpeta SIN estilos propios y uno en una subcarpeta: la negativa (STYLE-008, "point to the right
    # folder") lleva la nota con la carpeta, por lint y por build (medido en vivo al probar G1b). Desde la 1.31.0 en
    # su campo, como en el exito, y sin "more" (Hermes, dirigido de estilos de la 1.30.1: "un consumidor que parsee
    # JSON solo vera la nota en el exito"; "1 more" con ninguno en la carpeta)
    EST2 = os.path.join(JAIL, 'Estilos2')
    escribe(os.path.join(EST2, 'temas', 'Claro.style'), ESTILO)
    for orden in ('lint', 'build'):
        r = srv.call('delphi_styles', {'command': orden, 'path': EST2})
        nota = (mc.como_json(r) or {}).get('subfolderNote', '')
        check('G1c %s de una carpeta sin estilos propios: STYLE-008 y la nota STYLE-070 con la carpeta temas EN SU '
              'CAMPO subfolderNote, como en el exito. ROJO contra 1.30.1 (en el texto del error)' % orden,
              mc.abre(r, 'SR_STYLES_NO_TEXT_FMT') and mc.abre(nota, 'SN_STYLES_SUBCARPETAS_FMT') and
              mc.virtual(mc.larga(os.path.join(EST2, 'temas'))).lower() in nota.lower(), corto(r))
        check('G1c %s: la nota cuenta 1 sin decir "more" (en la carpeta no hay ninguno). ROJO contra 1.30.1' % orden,
              mc.trozo_de_formato('SN_STYLES_SUBCARPETAS_FMT', 0, 1) in nota, corto(nota))
    escribe(os.path.join(JAIL, 'SinEstilos', 'sub', 'nada.txt'), 'x')
    r = srv.call('delphi_styles', {'command': 'lint', 'path': os.path.join(JAIL, 'SinEstilos')})
    check('G1c control: una carpeta sin estilos en ningun sitio sigue siendo STYLE-008 a secas',
          mc.abre(r, 'SR_STYLES_NO_TEXT_FMT') and not mc.es(r, 'SN_STYLES_SUBCARPETAS_FMT'), corto(r))

    # ------------------------------------------------------------------ G2
    PRJ = os.path.join(JAIL, 'Ver1301')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'Ver1301', 'dir': PRJ})
    DPROJ = os.path.join(PRJ, 'Ver1301.dproj')
    check('G2 preparacion: el proyecto', os.path.isfile(DPROJ), corto(r))
    r = srv.call('delphi_config', {'command': 'set-version', 'project': DPROJ, 'version': '1.2.3.4'})
    check('G2 preparacion: set-version 1.2.3.4 (CFG-004)', mc.abre(r, 'SN_CONFIG_VERSION_OK_FMT'), corto(r))
    for clave in ('FileVersion', 'ProductVersion'):
        r = srv.call('delphi_config', {'command': 'get-property', 'project': DPROJ, 'name': clave})
        check('G2 get-property %s: es una CLAVE de VerInfo_Keys y dice la del build (%s=1.2.3.4). ROJO contra '
              'produccion ("not set")' % (clave, clave),
              mc.abre(r, 'SN_CFG_PROPERTY_GET_FMT') and 'is a KEY inside VerInfo_Keys' in r and
              '%s=1.2.3.4' % clave in r and 'not set' not in r, corto(r))
    antes = bytes_de(DPROJ)
    r = srv.call('delphi_config', {'command': 'set-property', 'project': DPROJ, 'name': 'FileVersion',
                                   'value': '9.9.9.9'})
    check('G2 set-property FileVersion: CFG-158 (es una clave, la version es set-version). ROJO contra produccion '
          '(CFG-136: escribia un <FileVersion> que nada lee)', mc.abre(r, 'SR_CFG_NAME_ES_CLAVE_DE_VERSION_FMT'),
          corto(r))
    check('G2 ...y el .dproj sin tocar', bytes_de(DPROJ) == antes, corto(r))
    # uno de antes (a mano, o de un set-property de antes de CFG-158), en el grupo base
    GRUPO = b"<PropertyGroup Condition=\"'$(Base)'!=''\">"
    plantado = antes.replace(GRUPO, GRUPO + b'\r\n        <FileVersion>5.5.5.5</FileVersion>', 1)
    check('G2 preparacion: un <FileVersion> plantado en el grupo base', plantado != antes, antes[:200])
    with open(DPROJ, 'wb') as f:
        f.write(plantado)
    r = srv.call('delphi_config', {'command': 'get-property', 'project': DPROJ, 'name': 'FileVersion'})
    check('G2 con el elemento de antes: get-property lo dice (5.5.5.5) y la clave AL LADO, que es lo que lleva el '
          'binario (FileVersion=1.2.3.4). ROJO contra produccion (solo 5.5.5.5)',
          '= 5.5.5.5.' in r and 'is also a KEY inside VerInfo_Keys' in r and 'FileVersion=1.2.3.4' in r, corto(r))
    r = srv.call('delphi_config', {'command': 'remove-property', 'project': DPROJ, 'name': 'FileVersion'})
    check('G2 ...y remove-property lo quita (CFG-138): quitar no se niega', mc.abre(r, 'SN_CFG_PROPERTY_QUITADA_FMT')
          and b'<FileVersion>' not in bytes_de(DPROJ), corto(r))
    d = mc.como_json(srv.call('delphi_config', {'command': 'view', 'project': DPROJ})) or {}
    check('G2 control: view sigue leyendo la version del build (1.2.3.4, por el lector que ahora comparte)',
          d.get('version') == '1.2.3.4', {k: d.get(k) for k in ('version', 'versionIncluded')})
    r = srv.call('delphi_config', {'command': 'set-property', 'project': DPROJ, 'name': 'DCC_Define',
                                   'value': 'X1301;$(DCC_Define)'})
    check('G2 control: una propiedad de verdad se sigue escribiendo (CFG-136)',
          mc.abre(r, 'SN_CFG_PROPERTY_PUESTA_FMT') and b'X1301' in bytes_de(DPROJ), corto(r))
    r = srv.call('delphi_config', {'command': 'get-property', 'project': DPROJ, 'name': 'NoEsNada1301'})
    check('G2 control: un nombre que no es ni propiedad ni clave sigue diciendo "not set"',
          'not set' in r and 'KEY' not in r, corto(r))

    # ------------------------------------------------------------------ G3
    r = srv.call('delphi_move', {'path': UNO, 'dest': os.path.join(JAIL, 'Nueva') + '\\', 'copy': True})
    check('G3 copy de UN fichero a "Nueva\\": GUARD-025 dice el nombre entero del fichero (el suyo detras del '
          'separador). ROJO contra produccion ("or a file goes there")',
          mc.abre(r, 'SR_GUARD_BARRA_FINAL_FMT') and "put the file's name after it" in r, corto(r))
    check('G3 ...y nada creado', not os.path.exists(os.path.join(JAIL, 'Nueva')), corto(r))

    # ------------------------------------------------------------------ G4
    # quien referencia lo borrado se busca subiendo desde su carpeta y, desde cada una, hasta 3 niveles por debajo
    # (NIVELES_BAJO_EL_COMUN, lo medido en 8.173 referencias reales); antes, la raiz entera desde su borde
    ARBOL = os.path.join(JAIL, 'Arbol')
    UCOMUN = os.path.join(ARBOL, 'Lib', 'Comun', 'UComun.pas')
    UNIDAD = 'unit %s;\ninterface\nimplementation\nend.\n'
    escribe(UCOMUN, UNIDAD % 'UComun')

    def programa(ruta, nombre, sube):
        escribe(ruta, "program %s;\nuses\n  UComun in '%sLib\\Comun\\UComun.pas';\nbegin\nend.\n"
                % (nombre, '..\\' * sube))
        return ruta
    APP = programa(os.path.join(ARBOL, 'Apps', 'App1', 'App1.dpr'), 'App1', 2)
    BORDE = programa(os.path.join(ARBOL, 'X', 'Y', 'Z', 'Borde.dpr'), 'Borde', 3)      # 3 por debajo del comun
    FUERA = programa(os.path.join(ARBOL, 'P', 'Q', 'R', 'S', 'Fuera.dpr'), 'Fuera', 4)  # 4: ninguna medida
    CERCA = os.path.join(ARBOL, 'Lib', 'Debug')                                          # con nombre de salida
    escribe(os.path.join(CERCA, 'Parche.pas'), UNIDAD % 'Parche')
    LEJOS = os.path.join(JAIL, 'Lejos', 'a', 'b', 'c', 'd', 'Android')                   # 6 bajo la raiz
    escribe(os.path.join(LEJOS, 'Parche.pas'), UNIDAD % 'Parche')
    r = srv.call('delphi_delete', {'path': UCOMUN})

    def nombra(t, ruta):
        return mc.virtual(mc.larga(ruta)).lower() in t.lower()
    check('G4 preparacion: borrada, con la nota FILE-046', not os.path.exists(UCOMUN) and
          mc.es(r, 'SN_REFERENCIAS_A_LO_BORRADO_FMT'), corto(r))
    check('G4 FILE-046 nombra al de la carpeta vecina (2 por debajo del comun) y al del borde medido (3)',
          nombra(r, APP) and nombra(r, BORDE), r[-900:])
    check('G4 MOVE-007 nombra la carpeta con nombre de salida y fuentes que esta CERCA (Lib\\Debug)',
          mc.es(r, 'SN_REUBICA_SALTADAS_FMT') and nombra(r, CERCA), r[-900:])
    check('G4 ...y NO la de lejos (Lejos\\...\\Android, 6 por debajo de la raiz): la de otro proyecto. ROJO contra '
          'produccion (recorria la raiz entera)', not nombra(r, LEJOS), r[-900:])
    check('G4 el limite medido es el limite: uno 4 por debajo del comun ya no se mira (ninguna referencia real lo '
          'esta). ROJO contra produccion, que lo nombraba', not nombra(r, FUERA), r[-900:])
finally:
    srv.cierra()
mc.fin('1.30.1: lo que encontro el test completo de Hermes (STYLE-070, claves de version, GUARD-025)')
