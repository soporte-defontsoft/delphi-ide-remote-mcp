# -*- coding: utf-8 -*-
"""Quien busca los proyectos que listan una unidad baja lo mismo que la mudanza (1.31.0).

Habia dos recorredores de "quien referencia esto" con alcances distintos: el de los proyectos que listan una unidad
(Lsp.ProjectUnits: ProjectsUsingUnit y WorkspacePackagesWithUnit) miraba cada carpeta de la subida y UN nivel por
debajo; el de la mudanza (Lsp.Mudanzas) baja NIVELES_BAJO_EL_COMUN (3), lo medido el 2-dic-2026 en 8.173
referencias reales de 787 proyectos (147 a 2 niveles de la carpeta comun y 16 a 3, que el primero no veia). Hermes lo
encontro en el test completo de la 1.30.1. Ahora es UN recorredor (FicherosBajo, el de la mudanza) con la profundidad
medida. Se mide por la sugerencia de paquetes de un build (W1033 -> requiresSuggested), que pregunta a
WorkspacePackagesWithUnit:

  B1 (guarda) el .dpk HERMANO, a 1 nivel de la carpeta comun, se sugiere (como siempre)
  B2 el que esta a 2 niveles se sugiere (ROJO contra 1.30.1)
  B3 el que esta a 3 niveles se sugiere (ROJO contra 1.30.1)
  B4 (guarda) el que esta a 4 niveles NO: la banda medida acaba en 3

Uso:  python tests/python/test_buscador_proyectos_1302.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('buscador_proyectos_1302')
MINE = os.path.join(BASE, 'mio')
os.makedirs(MINE)


def escribe(ruta, texto, bom=False):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8-sig' if bom else 'utf-8', newline='') as f:
        f.write(texto.replace('\n', '\r\n'))


def paquete_con_comun(carpeta, nombre):
    """Un .dpk en carpeta (relativa a MINE) que contiene UComun, con su ruta relativa de verdad."""
    d = os.path.join(MINE, carpeta)
    rel = os.path.relpath(os.path.join(MINE, 'comun', 'UComun.pas'), d)
    escribe(os.path.join(d, nombre + '.dpk'),
            "package %s;\nrequires\n  rtl;\ncontains\n  UComun in '%s';\nend.\n" % (nombre, rel), bom=True)


EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': MINE}), nombre='buscador-proyectos', t=300)
try:
    # el paquete que se compila: usa UComun sin contenerla ni requerir quien la contiene (W1033)
    PKA = os.path.join(MINE, 'pkgA')
    r = srv.call('delphi_create', {'kind': 'project-package', 'dir': PKA, 'name': 'PkgA'})
    check('fixture: paquete A creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
    escribe(os.path.join(MINE, 'comun', 'UComun.pas'),
            "unit UComun;\ninterface\nfunction Comun: Integer;\nimplementation\n"
            "function Comun: Integer;\nbegin\n  Result := 1;\nend;\nend.\n")
    r = srv.call('delphi_create', {'kind': 'unit', 'name': 'UA', 'project': os.path.join(PKA, 'PkgA.dpk'),
                                   'content': "unit UA;\r\n\r\ninterface\r\n\r\nuses\r\n  UComun;\r\n\r\n"
                                              "function A: Integer;\r\n\r\nimplementation\r\n\r\n"
                                              "function A: Integer;\r\nbegin\r\n  Result := Comun;\r\nend;\r\n\r\nend.\r\n"})
    check('fixture: la unit A usa UComun', mc.abre(r, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT'), r[:200])
    r = srv.call('delphi_config', {'project': os.path.join(PKA, 'PkgA.dproj'), 'command': 'add-searchpath',
                                   'path': os.path.join(MINE, 'comun')})
    check('fixture: search path a comun', mc.abre(r, 'SN_CONFIG_PATH_ADDED_FMT'), r[:200])
    # los que contienen UComun, a 1, 2, 3 y 4 niveles de MINE (la carpeta comun con pkgA)
    paquete_con_comun('pkgS', 'PkgUno')
    paquete_con_comun(os.path.join('lib', 'x'), 'PkgDos')
    paquete_con_comun(os.path.join('lib', 'x', 'y'), 'PkgTres')
    paquete_con_comun(os.path.join('lib', 'x', 'y', 'z'), 'PkgCuatro')

    r = srv.call('delphi_build', {'project': os.path.join(PKA, 'PkgA.dproj'), 'config': 'Debug',
                                  'target': 'Build'}, 600)
    j = mc.como_json(r)
    sug = j.get('requiresSuggested') or []
    check('fixture: UComun entra implicita (W1033)', 'UComun' in (j.get('implicitImports') or []), r[:400])
    check('B1 (guarda) el .dpk hermano, a 1 nivel, se sugiere', 'PkgUno' in sug, sug)
    check('B2 el de 2 niveles se sugiere (ROJO contra 1.30.1)', 'PkgDos' in sug, sug)
    check('B3 el de 3 niveles se sugiere (ROJO contra 1.30.1)', 'PkgTres' in sug, sug)
    check('B4 (guarda) el de 4 niveles no: la banda medida acaba en 3', 'PkgCuatro' not in sug, sug)
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('1.31.0: el buscador de proyectos baja lo que la mudanza')
