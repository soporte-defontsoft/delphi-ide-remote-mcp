# -*- coding: utf-8 -*-
"""delphi_config: add-unit, add-project y remove-project toman la ruta RELATIVA (1.31).

Informe de campo del 3-dic-2026 (un agente FMX): remove-unit acepto Fichas\\X.pas, relativa al proyecto, y add-unit
con esa misma ruta la nego (GUARD-021, "ruta relativa"); hubo que darla entera. El campo path de delphi_config
promete "relativa a la carpeta del proyecto" ([RutaRelativa]) y sus hermanos - add-searchpath, add-deployfile,
remove-deployfile - la resolvian por EL resolutor de la tool (RutaEnLaCarpeta); add-unit la pasaba cruda a la
puerta de lectura y a TPath.GetFullPath, que la resuelve contra la carpeta del PROCESO. add-project y remove-project
de un grupo, igual (TPath.GetFullPath en Lsp.Mudanzas): ahora relativa a la carpeta del .groupproj, que es como el
grupo las lista.

  U1 add-unit con Sub\\UExtra.pas, relativa a la carpeta del proyecto: entra (ROJO contra 1.30.1: GUARD-021)
  U2 ...y el .dpr la lista con esa ruta, como el IDE
  U3 (guarda) remove-unit con la misma relativa la quita
  U4 (guarda) add-unit con la ruta completa, como siempre
  U5 una a medias (\\Sub\\UExtra.pas, de la raiz de la unidad) se niega con CFG-109, su motivo, y nada se
     escribe (contra 1.30.1 salia GUARD-021, "relativa")
  G1 add-project con rel\\Rel.dproj, relativa a la carpeta del grupo: entra (ROJO contra 1.30.1)
  G2 remove-project con la misma relativa la quita (ROJO contra 1.30.1)

Uso:  python tests/test_config_relativa_131.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('config_relativa_131')
MINE = os.path.join(BASE, 'mio')
os.makedirs(MINE)
REL = os.path.join(MINE, 'rel')

GRUPO_VACIO = (
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\r\n'
    '    <PropertyGroup>\r\n'
    '        <ProjectGuid>{8CE8EDB2-1C71-4284-B6E5-466F36010B99}</ProjectGuid>\r\n'
    '    </PropertyGroup>\r\n'
    '    <ProjectExtensions>\r\n'
    '        <Borland.Personality>Default.Personality.12</Borland.Personality>\r\n'
    '        <Borland.ProjectType/>\r\n'
    '        <BorlandProject>\r\n'
    '            <Default.Personality/>\r\n'
    '        </BorlandProject>\r\n'
    '    </ProjectExtensions>\r\n'
    '    <Import Project="$(BDS)\\Bin\\CodeGear.Group.Targets" '
    'Condition="Exists(\'$(BDS)\\Bin\\CodeGear.Group.Targets\')"/>\r\n'
    '</Project>\r\n')

EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': MINE}), nombre='config-relativa', t=300)
try:
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'dir': REL, 'name': 'Rel'})
    check('fixture: proyecto creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
    DPROJ = os.path.join(REL, 'Rel.dproj')
    DPR = os.path.join(REL, 'Rel.dpr')
    os.makedirs(os.path.join(REL, 'Sub'))
    with open(os.path.join(REL, 'Sub', 'UExtra.pas'), 'w', encoding='utf-8', newline='') as f:
        f.write('unit UExtra;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n')

    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-unit', 'path': 'Sub\\UExtra.pas'})
    check('U1 add-unit con Sub\\UExtra.pas, relativa al proyecto, entra (ROJO contra 1.30.1: GUARD-021)',
          mc.abre(r, 'SN_UNIT_ADDED_FMT'), r[:300])
    check('U2 ...y el .dpr la lista con esa ruta, como el IDE',
          "UExtra in 'Sub\\UExtra.pas'" in mc.lee(DPR), mc.lee(DPR)[:600])

    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': 'Sub\\UExtra.pas'})
    check('U3 (guarda) remove-unit con la misma relativa la quita',
          not mc.fallo(r) and 'UExtra' not in mc.lee(DPR), r[:300])

    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-unit',
                                   'path': os.path.join(REL, 'Sub', 'UExtra.pas')})
    check('U4 (guarda) add-unit con la ruta completa, como siempre',
          mc.abre(r, 'SN_UNIT_ADDED_FMT') and "UExtra in 'Sub\\UExtra.pas'" in mc.lee(DPR), r[:300])
    srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': 'Sub\\UExtra.pas'})

    antes = mc.lee(DPR)
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-unit', 'path': '\\Sub\\UExtra.pas'})
    check('U5 una a medias (\\Sub\\UExtra.pas) se niega con CFG-109 y nada se escribe (1.30.1: GUARD-021)',
          mc.abre(r, 'SR_CONFIG_PATH_A_MEDIAS_FMT') and mc.lee(DPR) == antes, r[:300])

    GRUPO = os.path.join(MINE, 'Todo.groupproj')
    with open(GRUPO, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(GRUPO_VACIO)
    r = srv.call('delphi_config', {'project': GRUPO, 'command': 'add-project', 'path': 'rel\\Rel.dproj'})
    check('G1 add-project con rel\\Rel.dproj, relativa al grupo, entra (ROJO contra 1.30.1)',
          mc.abre(r, 'SN_GRUPO_ANADIDO_FMT') and 'rel\\Rel.dproj' in mc.lee(GRUPO), r[:300])
    r = srv.call('delphi_config', {'project': GRUPO, 'command': 'remove-project', 'path': 'rel\\Rel.dproj'})
    check('G2 remove-project con la misma relativa la quita (ROJO contra 1.30.1)',
          mc.abre(r, 'SN_GRUPO_QUITADO_FMT') and 'Rel.dproj' not in mc.lee(GRUPO), r[:300])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('1.31: delphi_config toma la ruta relativa en add-unit y en los grupos')
