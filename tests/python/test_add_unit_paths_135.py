# -*- coding: utf-8 -*-
"""W21 de la 1.35 (W5 de vigilar, medido el 12-nov-2026: 26 llamadas en serie preparando un proyecto del
dataset, una por unidad; dos en paralelo se pisarian el .dpr y el .dproj): add-unit toma `paths`, una LISTA,
como add-searchpath - cada una juzgada como path, todo o nada, bajo UN cerrojo (Lsp.ProjectUnits.AddProjectUnits,
ProyectoTodoONada).

  P1 add-unit paths=[UA, UB, UC]: las tres al uses del .dpr y al .dproj en UNA llamada (ROJO contra b3855afd:
     paths no iba con add-unit)
  P2 una de la lista no existe: ninguna entra, el .dpr y el .dproj quedan byte a byte, y lo dice (CFG-166)
  P3 path y paths juntos: las dos
  P4 un .rc en la lista con un .pas (W20): los dos, cada uno a su manera
  P5 paths que no es una lista: negado, nada cambia

Uso:  python tests/python/test_add_unit_paths_135.py [exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

PROY = 'Paths135'
BASE = mc.carpeta('add_unit_paths_135')
JAIL = os.path.join(BASE, 'jail'); os.makedirs(JAIL)
DIR = os.path.join(JAIL, PROY)
DPR = os.path.join(DIR, PROY + '.dpr')
DPROJ = os.path.join(DIR, PROY + '.dproj')

srv = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='paths135')
call = srv.call


def lee(p):
    with open(p, 'rb') as f:
        return f.read()


def texto(p):
    return lee(p).decode('utf-8-sig')


def unidad(nombre):
    p = os.path.join(DIR, nombre + '.pas')
    with open(p, 'w', encoding='utf-8') as f:
        f.write('unit %s;\n\ninterface\n\nimplementation\n\nend.\n' % nombre)
    return p


try:
    r = call('delphi_create', {'kind': 'project-console', 'name': PROY, 'dir': DIR})
    check('(preparacion) el proyecto nace', os.path.isfile(DPR) and os.path.isfile(DPROJ), r[:200])
    UA, UB, UC = unidad('UA'), unidad('UB'), unidad('UC')

    r = call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'paths': [UA, UB, UC]})
    d, x = texto(DPR), texto(DPROJ)
    check('P1 add-unit paths=[UA, UB, UC]: las tres al uses y al .dproj en UNA llamada (ROJO contra b3855afd)',
          all("%s in '%s.pas'" % (n, n) in d and '%s.pas' % n in x for n in ('UA', 'UB', 'UC')), r[:400])

    UD, UE = unidad('UD'), unidad('UE')
    antes_dpr, antes_dproj = lee(DPR), lee(DPROJ)
    r = call('delphi_config', {'command': 'add-unit', 'project': DPROJ,
                               'paths': [UD, os.path.join(DIR, 'NoEsta.pas'), UE]})
    check('P2 una que no existe: ninguna entra, todo como estaba, y lo dice (CFG-166)',
          lee(DPR) == antes_dpr and lee(DPROJ) == antes_dproj and mc.es(r, 'SN_UNIT_PATHS_NADA_FMT'), r[:400])

    r = call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'path': UD, 'paths': [UE]})
    d = texto(DPR)
    check('P3 path y paths juntos: las dos', "UD in 'UD.pas'" in d and "UE in 'UE.pas'" in d, r[:400])

    RC = os.path.join(DIR, 'Datos.rc')
    with open(RC, 'w', encoding='ascii', newline='\r\n') as f:
        f.write('STRINGTABLE\n{\n  1, "x"\n}\n')
    UF = unidad('UF')
    r = call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'paths': [RC, UF]})
    d, x = texto(DPR), texto(DPROJ)
    check('P4 un .rc y un .pas en la lista: cada uno a su manera (la directiva y el RcCompile; el uses)',
          "{$R 'Datos.res' 'Datos.rc'}" in d and '<RcCompile Include="Datos.rc">' in x and "UF in 'UF.pas'" in d,
          r[:400])

    antes_dpr, antes_dproj = lee(DPR), lee(DPROJ)
    r = call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'paths': UA})
    check('P5 paths que no es una lista: negado, nada cambia',
          mc.rechazado(r) and mc.es(r, 'SR_CONFIG_PATHS_NO_ES_LISTA') and lee(DPR) == antes_dpr
          and lee(DPROJ) == antes_dproj, r[:300])
finally:
    srv.mata()
mc.borra(BASE)
mc.fin('add-unit con paths (W21 de la 1.35)')
