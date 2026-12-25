"""1.35 (revisor de baterias): lo que una llamada recuerda (Lsp.MemoriaDeLaLlamada) se olvida al acabarla, TAMBIEN
por stdio.

D6 de la 1.35 junto lo que recuerda una llamada en UNA unidad con UN olvido (OlvidaLaLlamada, al acabar cada llamada).
Lo que recuerda el renombrado de un simbolo: los proyectos que compilan contra la carpeta de la unidad
(ProjectsSearching: un proyecto de pruebas al lado con ..\\lib en su search path). Si ese recuerdo pasara a la llamada
siguiente, un proyecto NUEVO no se veria y el renombrado lo dejaria sin cambiar (y su build roto).

  M1 renombrado de Saluda -> Hola con solo el proyecto de la libreria: aplicado
  M2 nace un proyecto de pruebas con ..\\lib en su search path que llama a Hola; renombrado Hola -> Adios: TAMBIEN
     su unidad cambia (lo recordado en M1, sin ese proyecto, no llego a M2)
"""
import atexit
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('memoria_llamada_stdio_135')
atexit.register(mc.borra, BASE)  # tambien si algo lanza a mitad (revisor de la 1.35)
os.makedirs(os.path.join(BASE, 'jail'))
# la raiz en su forma LARGA, como en produccion: las baterias cuelgan de la ruta 8.3 del TEMP, y una raiz corta
# no casaba con la ruta larga de la unidad (medido aqui el 16-dic-2026: '..\\lib' no se veia, la absoluta si)
JAIL = mc.larga(os.path.join(BASE, 'jail'))
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
LIB = os.path.join(JAIL, 'lib')
PRUEBAS = os.path.join(JAIL, 'pruebas')
ULIB = os.path.join(LIB, 'ULib.pas')
UPRUEBA = os.path.join(PRUEBAS, 'UPrueba.pas')

s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='memoria-llamada-stdio-135', t=300)


def posicion(fichero, texto):
    """La posicion 0-based de la primera aparicion de texto (la que toman las tools del motor)."""
    j = mc.como_json(s.call('delphi_search', {'root': fichero, 'query': texto, 'wholeword': True})) or {}
    for carpeta in j.get('folders') or []:
        for f in carpeta.get('files') or []:
            for h in f.get('hits') or []:
                return h['line0'], h['character0']
    return None, None


def renombra(viejo, nuevo):
    l, c = posicion(ULIB, viejo)
    # (desde la 1.38 un rename alcanza a su proyecto y a los de su project group: lo que aqui se mide es lo recordado
    # de los DEMAS que compilan contra lib\, y van en un grupo con el)
    r = s.call('delphi_rename_symbol', {'path': ULIB, 'line': l, 'character': c, 'newname': nuevo, 'mode': 'apply'},
               t=300)
    return r


try:
    s.call('delphi_create', {'kind': 'project-console', 'name': 'Lib', 'dir': LIB}, t=120)
    s.call('delphi_create', {'kind': 'unit', 'name': 'ULib', 'dir': LIB, 'project': os.path.join(LIB, 'Lib.dpr'),
                             'content': 'unit ULib;\n\ninterface\n\nprocedure Saluda;\n\nimplementation\n\n'
                                        'procedure Saluda;\nbegin\nend;\n\nend.\n'}, t=120)

    # M1
    r = renombra('Saluda', 'Hola')
    check('M1 renombrado Saluda -> Hola con solo la libreria: aplicado',
          'procedure Hola;' in mc.lee(ULIB) and 'Saluda' not in mc.lee(ULIB), r[:400])

    # M2
    s.call('delphi_create', {'kind': 'project-console', 'name': 'Pruebas', 'dir': PRUEBAS}, t=120)
    s.call('delphi_create', {'kind': 'unit', 'name': 'UPrueba', 'dir': PRUEBAS,
                             'project': os.path.join(PRUEBAS, 'Pruebas.dpr'),
                             'content': 'unit UPrueba;\n\ninterface\n\nimplementation\n\nuses\n  ULib;\n\n'
                                        'procedure Prueba;\nbegin\n  Hola;\nend;\n\nend.\n'}, t=120)
    rc = s.call('delphi_config', {'command': 'add-searchpath', 'project': os.path.join(PRUEBAS, 'Pruebas.dproj'),
                                  'path': r'..\lib'}, t=120)
    check('fixture: el proyecto de pruebas, con ..\\lib en su search path y una llamada a Hola',
          not mc.fallo(rc) and 'Hola;' in mc.lee(UPRUEBA), rc[:300])
    rg = mc.agrupa(s.call, os.path.join(JAIL, 'Los2.groupproj'), [os.path.join(LIB, 'Lib.dproj'), os.path.join(PRUEBAS, 'Pruebas.dproj')])
    check('fixture: los dos proyectos, en un project group', not mc.fallo(rg), rg[:300])
    r = renombra('Hola', 'Adios')
    check('M2 nace un proyecto de pruebas que compila contra lib\\ y renombrado Hola -> Adios: su unidad TAMBIEN '
          '(lo recordado en M1 no paso a esta llamada)',
          'procedure Adios;' in mc.lee(ULIB) and '  Adios;' in mc.lee(UPRUEBA) and 'Hola' not in mc.lee(UPRUEBA),
          (r[:500], mc.lee(UPRUEBA)[-120:]))
finally:
    s.cierra()

mc.fin('1.35: lo que recuerda una llamada se olvida al acabarla, por stdio')
