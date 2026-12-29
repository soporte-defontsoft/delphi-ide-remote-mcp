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

K6 del cierre (medido en produccion, 1.31.0): remove-unit pasaba path CRUDO al nucleo (RemoveProjectUnit) y
add-unit por EL resolutor de la tool (RutaEnLaCarpeta). Con ..\\Shared\\UShared.pas listada:
  U6  remove-unit con espacios alrededor la quita, como add-unit (ROJO contra 1.31.0: CFG-036, "no es una .pas")
  U7  una a medias (\\...\\Shared\\UShared.pas): CFG-109 y nada escrito, como add-unit y remove-deployfile (ROJO
      contra 1.31.0: la quitaba, CFG-054)
  U8  Sub\\U|x.pas: la negativa del catalogo (CFG-017), nada escrito (ROJO contra 1.31.0: SYS-011, la excepcion
      cruda de TPath.GetExtension)
  U9  una ruta rara (srvX:..\\Shared\\UShared.pas: la unidad virtual sin su barra no se traduce, y queda un ":" en
      un tramo de carpeta): la negativa del catalogo (CFG-017), como U8, y nada se escribe. Hasta la 1.35 se quitaba
      por su nombre (CFG-054), porque el resolutor aceptaba ese texto; desde el resolutor unico de la ronda 4 de la
      1.35, lo que Windows no abre no nombra un fichero (ROJO contra 1.31.0: CFG-125, "lies outside", del Include)
  U10 (guarda) el nombre a secas (UShared.pas) sigue quitandola por su nombre: CFG-113 (verde contra 1.31.0)
  U11 una entrada listada FUERA de lo legible y su nombre a secas: CFG-125 exista o no el fichero de fuera, sin
      oraculo de existencia (ROJO contra 1.31.0: CFG-113 "THAT file is still on disk" o CFG-112)

Uso:  python tests/python/test_config_relativa_131.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('config_relativa_131')
MINE = os.path.join(BASE, 'mio')
os.makedirs(MINE)
REL = os.path.join(MINE, 'rel')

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

    # ---- K6: remove-unit toma la ruta por EL resolutor de add-unit, y la entrada se juzga a ELLA ----
    SHARED = os.path.join(MINE, 'Shared')
    os.makedirs(SHARED)
    with open(os.path.join(SHARED, 'UShared.pas'), 'w', encoding='utf-8', newline='') as f:
        f.write('unit UShared;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n')

    def pon_shared():
        """Que el proyecto liste ..\\Shared\\UShared.pas (cada roja, por SU motivo: contra 1.31.0 U7 la quitaba)."""
        if 'UShared' in mc.lee(DPR):
            return
        r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-unit', 'path': '..\\Shared\\UShared.pas'})
        check('fixture: add-unit de ..\\Shared\\UShared.pas', mc.abre(r, 'SN_UNIT_ADDED_FMT') and
              "UShared in '..\\Shared\\UShared.pas'" in mc.lee(DPR), r[:300])

    pon_shared()
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': ' ..\\Shared\\UShared.pas '})
    check('U6 remove-unit con espacios alrededor la quita, como add-unit (1.31.0: CFG-036, "no es una .pas")',
          mc.abre(r, 'SN_UNIT_REMOVED_FMT') and 'UShared' not in mc.lee(DPR), r[:300])

    pon_shared()
    antes, antes_dproj = mc.lee(DPR), mc.lee(DPROJ)
    a_medias = os.path.splitdrive(os.path.join(SHARED, 'UShared.pas'))[1]
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': a_medias})
    check('U7 una a medias (\\...\\Shared\\UShared.pas) se niega con CFG-109 y nada se escribe, como add-unit '
          '(1.31.0: la quitaba, CFG-054)',
          mc.abre(r, 'SR_CONFIG_PATH_A_MEDIAS_FMT') and mc.lee(DPR) == antes and mc.lee(DPROJ) == antes_dproj,
          r[:300])

    pon_shared()
    antes, antes_dproj = mc.lee(DPR), mc.lee(DPROJ)
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': 'Sub\\U|x.pas'})
    check('U8 Sub\\U|x.pas: la negativa del catalogo (CFG-017), como add-unit, y nada se escribe '
          '(1.31.0: SYS-011, la excepcion cruda de TPath.GetExtension)',
          mc.abre(r, 'SR_CONFIG_PATH_MACRO_FMT') and mc.lee(DPR) == antes and mc.lee(DPROJ) == antes_dproj, r[:300])

    pon_shared()
    antes, antes_dproj = mc.lee(DPR), mc.lee(DPROJ)
    rara = 'srv' + os.path.splitdrive(MINE)[0][0].lower() + ':..\\Shared\\UShared.pas'
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': rara})
    check('U9 una ruta rara (%s): la negativa del catalogo (CFG-017), como U8, y nada se escribe (1.31.0: CFG-125, '
          '"the path given ... lies outside", del Include; hasta la ronda 4 de la 1.35 se quitaba por su nombre)' % rara,
          mc.abre(r, 'SR_CONFIG_PATH_MACRO_FMT') and mc.lee(DPR) == antes and mc.lee(DPROJ) == antes_dproj, r[:300])

    pon_shared()
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': 'UShared.pas'})
    check('U10 (guarda) el nombre a secas (UShared.pas) sigue quitandola por su nombre: CFG-113, la listada sigue '
          'en disco', mc.abre(r, 'SN_UNIT_REMOVED_OTRA_RUTA_FMT') and 'UShared' not in mc.lee(DPR), r[:300])

    # el .dpr lista dos unidades de FUERA de la jaula (MINE), una que existe y otra que no, como un proyecto
    # copiado de otra maquina; el agente da su nombre a secas
    FUERA = os.path.join(BASE, 'fuera')
    os.makedirs(FUERA)
    SECRETO = 'SECRETO_K6_FUERA'
    with open(os.path.join(FUERA, 'UFuera.pas'), 'w', encoding='utf-8', newline='') as f:
        f.write('unit UFuera;\r\n\r\ninterface\r\n\r\nprocedure %s;\r\n\r\nimplementation\r\n\r\n'
                'procedure %s;\r\nbegin\r\nend;\r\n\r\nend.\r\n' % (SECRETO, SECRETO))
    src = mc.lee(DPR)
    src2 = re.sub(r'(\buses\s*\r?\n)', lambda m: m.group(1) + "  UFuera in '%s',\r\n  UFantasma in '%s',\r\n" % (
        os.path.join(FUERA, 'UFuera.pas'), os.path.join(FUERA, 'UFantasma.pas')), src, count=1)
    check('fixture: el .dpr lista dos unidades de fuera', src2 != src, src[:300])
    with open(DPR, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(src2)
    r1 = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': 'UFuera.pas'})
    r2 = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': 'UFantasma.pas'})
    check('U11 una entrada listada FUERA de lo legible, por su nombre a secas: CFG-125 exista o no el fichero de '
          'fuera, sin oraculo de existencia ni su contenido (1.31.0: CFG-113 "THAT file is still on disk" y CFG-112)',
          mc.abre(r1, 'SN_UNIT_REMOVED_FUERA_FMT') and mc.abre(r2, 'SN_UNIT_REMOVED_FUERA_FMT') and
          'UFuera' not in mc.lee(DPR) and 'UFantasma' not in mc.lee(DPR) and SECRETO not in r1,
          r1[:300] + ' | ' + r2[:300])

    GRUPO = os.path.join(MINE, 'Todo.groupproj')
    mc.escribe_grupo_vacio(GRUPO)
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
