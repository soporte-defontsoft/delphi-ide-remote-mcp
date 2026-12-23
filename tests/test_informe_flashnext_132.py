# -*- coding: utf-8 -*-
"""1.32: lo que servia del informe del arnes de 92 preguntas de Hermes con qwen3.8-flash-next-unsloth-ud-q4_k_xl
(Basalt, 5-dic-2026), medido en sus CSV: los cuatro codigos que eran el 73 % de los errores del MCP y el vault, que no
se uso ninguna vez. Las llamadas son las del informe, con las rutas del IDE de esta maquina.

  F1 search de un fuente del IDE con la carpeta adivinada (rtl\\common\\System.SysUtils.pas): WS-008 y WS-025 con la real
  F2 ...con la unidad sin su espacio de nombres (FMX\\Types.pas) y una CARPETA que es una unidad (FMX\\Controls)
  F2b el paso 3, por las unidades de la biblioteca: SysUtils.pas -> System.SysUtils.pas con el nombre como en el
      disco; Types.pas (FMX.Types, System.Types...) son demasiadas y no se dice ninguna
  F3 read de un fuente del IDE adivinado (rtl\\common\\System.pas): LSP-011 y WS-025
  F3b (revisor del paisaje de la 1.31.1) las otras tools que LEEN dicen WS-025 igual: fetch (WS-013), el origen de
      una copia (FILE-024) y el form que el designer previsualiza (SYS-012)
  F4 control: lo que no hay (System.Date.pas) y lo que no es del IDE (la jaula) siguen sin WS-025; la ruta buena busca
  F5 TEST-018 dice el camino de una llamada (save-as)
  F6 create kind=unit con un dir ABSOLUTO que es la carpeta del proyecto, o esta dentro: se crea ahi
  F7 control: un dir absoluto FUERA del proyecto sigue siendo CREATE-001
  F7b el contrato de dir y CREATE-001 dicen que la absoluta DENTRO del proyecto vale (dirigido de la 1.31.1)
  F8 docs con la unidad equivocada (FMX.Types.TControl.HitTest) o con "_" (TList_.Sort): la pagina, con DOCS-018
  F9 control: una unidad sola (FMX.Editors) sigue en DOCS-006, y una consulta que acierta no lleva DOCS-018
  F10 delphi_workspace dice el vault (WS-026) si el workspace lo tiene, y nada si no

ROJAS contra la 1.31.0: F1, F2, F3, F3b, F5, F6, F8, F10.

Uso:  python tests/test_informe_flashnext_132.py [ruta-a-DelphiLspMcp.exe]
"""
import json
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('informe_flashnext_132')
JAIL = os.path.join(BASE, 'jail')
VAULT = os.path.join(BASE, 'vault')
os.makedirs(JAIL)
os.makedirs(VAULT)
open(os.path.join(VAULT, 'MEMORY.md'), 'w', encoding='utf-8').write('# Indice\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)


def trae(r, *trozos):
    """Que la respuesta nombre esa ruta (por sus ultimos tramos, sin mirar la caja)."""
    return all(t.lower() in r.lower() for t in trozos)


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_ALLOW_TESTS': '1',
                                'DELPHI_MCP_VAULT_PATH': VAULT}), nombre='informe-flashnext-132', t=240)
try:
    IDE = mc.raiz_ide(srv.call)
    SRC = os.path.join(IDE, 'source')
    check('fixture: la instalacion del IDE tiene su fuente (rtl\\sys\\System.SysUtils.pas, fmx\\FMX.Types.pas, '
          'vcl\\ColorPP.dfm de F3b)',
          os.path.isfile(os.path.join(SRC, 'rtl', 'sys', 'System.SysUtils.pas'))
          and os.path.isfile(os.path.join(SRC, 'fmx', 'FMX.Types.pas'))
          and os.path.isfile(os.path.join(SRC, 'vcl', 'ColorPP.dfm')), SRC)

    r = srv.call('delphi_search', {'root': os.path.join(SRC, 'rtl', 'common', 'System.SysUtils.pas'), 'query': 'x'})
    check('F1 search con la carpeta adivinada: WS-008 y WS-025 con rtl\\sys\\System.SysUtils.pas',
          mc.abre(r, 'SR_WS_DIR_NOT_FOUND_FMT') and mc.es(r, 'SN_WS_FUENTE_PARECIDA_FMT')
          and trae(r, 'rtl\\sys\\System.SysUtils.pas'), r[:500])

    a = srv.call('delphi_search', {'root': os.path.join(SRC, 'FMX', 'Types.pas'), 'query': 'x'})
    b = srv.call('delphi_search', {'root': os.path.join(SRC, 'FMX', 'Controls'), 'query': 'x'})
    check('F2 FMX\\Types.pas -> FMX.Types.pas; la carpeta FMX\\Controls -> FMX.Controls.pas',
          mc.es(a, 'SN_WS_FUENTE_PARECIDA_FMT') and trae(a, 'fmx\\FMX.Types.pas')
          and mc.es(b, 'SN_WS_FUENTE_PARECIDA_FMT') and trae(b, 'fmx\\FMX.Controls.pas'), (a[:300], b[:300]))

    a = srv.call('delphi_search', {'root': os.path.join(SRC, 'rtl', 'nada', 'sysutils.pas'), 'query': 'x'})
    b = srv.call('delphi_search', {'root': os.path.join(SRC, 'rtl', 'nada', 'Types.pas'), 'query': 'x'})
    check('F2b paso 3: sysutils.pas -> System.SysUtils.pas (como en el disco); Types.pas, demasiadas: ninguna',
          mc.es(a, 'SN_WS_FUENTE_PARECIDA_FMT') and 'System.SysUtils.pas' in a
          and mc.abre(b, 'SR_WS_DIR_NOT_FOUND_FMT') and not mc.es(b, 'SN_WS_FUENTE_PARECIDA_FMT'), (a[:400], b[:300]))

    r = srv.call('delphi_read', {'path': os.path.join(SRC, 'rtl', 'common', 'System.pas')})
    check('F3 read de un fuente adivinado: LSP-011 y WS-025 con rtl\\sys\\System.pas',
          mc.abre(r, 'SR_LSP_NO_FILE_FMT') and mc.es(r, 'SN_WS_FUENTE_PARECIDA_FMT')
          and trae(r, 'rtl\\sys\\System.pas'), r[:400])

    GUESS = os.path.join(SRC, 'rtl', 'common', 'System.pas')
    a = srv.call('delphi_fetch', {'path': GUESS})
    b = srv.call('delphi_move', {'path': GUESS, 'dest': os.path.join(JAIL, 'System.pas'), 'copy': True})
    c = srv.call('delphi_designer', {'command': 'preview', 'path': os.path.join(SRC, 'rtl', 'ColorPP.dfm')})
    check('F3b fetch, el origen de una copia y el preview del designer: su "no existe" con WS-025',
          mc.abre(a, 'SR_WS_NO_EXISTE_FMT') and mc.es(a, 'SN_WS_FUENTE_PARECIDA_FMT') and trae(a, 'rtl\\sys\\System.pas')
          and mc.abre(b, 'SR_FILE_NO_EXISTE_ORIGEN_FMT') and mc.es(b, 'SN_WS_FUENTE_PARECIDA_FMT')
          and trae(b, 'rtl\\sys\\System.pas') and not os.path.exists(os.path.join(JAIL, 'System.pas'))
          and mc.abre(c, 'SR_NO_EXISTE_FMT') and mc.es(c, 'SN_WS_FUENTE_PARECIDA_FMT') and trae(c, 'vcl\\ColorPP.dfm'),
          (a[:300], b[:300], c[:300]))

    a = srv.call('delphi_search', {'root': os.path.join(SRC, 'rtl', 'common', 'System.Date.pas'), 'query': 'x'})
    b = srv.call('delphi_search', {'root': os.path.join(JAIL, 'rtl', 'System.SysUtils.pas'), 'query': 'x'})
    c = srv.call('delphi_search', {'root': os.path.join(SRC, 'rtl', 'sys', 'System.SysUtils.pas'),
                                   'query': 'function TryStrToInt(', 'maxresults': 2})
    check('F4 control: lo que no hay y lo de la jaula sin WS-025; la ruta buena busca',
          mc.abre(a, 'SR_WS_DIR_NOT_FOUND_FMT') and not mc.es(a, 'SN_WS_FUENTE_PARECIDA_FMT')
          and mc.abre(b, 'SR_WS_DIR_NOT_FOUND_FMT') and not mc.es(b, 'SN_WS_FUENTE_PARECIDA_FMT')
          and not mc.rechazado(c) and 'TryStrToInt' in c, (a[:200], b[:200], c[:200]))

    PROY = os.path.join(JAIL, 'chk')
    srv.call('delphi_create', {'kind': 'project-console', 'name': 'SearchUrlCheck', 'dir': PROY})
    DPR = os.path.join(PROY, 'SearchUrlCheck.dpr')
    r = srv.call('delphi_test', {'command': 'run', 'project': DPR}, t=300)
    check('F5 TEST-018 dice el camino de una llamada: delphi_config command=save-as project=<su .dproj>',
          mc.es(r, 'SR_TEST_NOTATEST_FMT') and 'command=save-as' in r and 'project=' in r, r[:400])

    u1 = srv.call('delphi_create', {'kind': 'unit', 'name': 'UnoAbs', 'project': DPR, 'dir': PROY})
    u2 = srv.call('delphi_create', {'kind': 'unit', 'name': 'DosAbs', 'project': DPR,
                                    'dir': os.path.join(PROY, 'Dominio')})
    dpr = open(DPR, encoding='utf-8-sig').read()
    check('F6 create kind=unit con dir ABSOLUTO = la carpeta del proyecto, o dentro: se crea ahi y se registra',
          not mc.rechazado(u1) and os.path.isfile(os.path.join(PROY, 'UnoAbs.pas'))
          and not mc.rechazado(u2) and os.path.isfile(os.path.join(PROY, 'Dominio', 'DosAbs.pas'))
          and "UnoAbs in 'UnoAbs.pas'" in dpr and "DosAbs in 'Dominio\\DosAbs.pas'" in dpr,
          (u1[:200], u2[:200], dpr[-300:]))

    r = srv.call('delphi_create', {'kind': 'unit', 'name': 'Fuera', 'project': DPR, 'dir': os.path.join(JAIL, 'otro')})
    check('F7 control: un dir absoluto FUERA del proyecto sigue siendo CREATE-001',
          mc.abre(r, 'SR_CREATE_SUBDIR_REL_FMT') and not os.path.exists(os.path.join(JAIL, 'otro')), r[:300])
    # F7b (dirigido de la 1.31.1 con qwen4-35b-a3b-nvfp4, punto 4): el contrato de dir y la propia CREATE-001 seguian
    # diciendo "no drive, no absolute path" cuando F6 ya la aceptaba dentro del proyecto: una descripcion que miente
    ayuda = mc.como_json(srv.call('delphi_help', {'command': 'tool', 'name': 'delphi_create'})) or {}
    desc_dir = ((ayuda.get('parameters') or {}).get('properties') or {}).get('dir', {}).get('description', '')
    check('F7b el contrato de dir y CREATE-001 dicen que vale la absoluta DENTRO del proyecto (ROJO contra b8214062: '
          '"no absolute path" en los dos)',
          'absolute inside it' in desc_dir and 'no absolute path' not in desc_dir
          and 'inside the project folder' in r and 'no absolute path' not in r.replace('\n', ' '), (desc_dir, r[:400]))

    a = mc.como_json(srv.call('delphi_docs', {'command': 'search', 'query': 'FMX.Types.TControl.HitTest',
                                              'framework': 'fmx'}))
    b = mc.como_json(srv.call('delphi_docs', {'command': 'search', 'query': 'System.Generics.Collections.TList_.Sort'}))
    ids_a = [x.get('id', '') for x in a.get('results', [])]
    ids_b = [x.get('id', '') for x in b.get('results', [])]
    check('F8 docs con la unidad equivocada o con "_": la pagina buena, y DOCS-018 dice con que se busco',
          any('FMX.Controls.TControl.HitTest' in i for i in ids_a) and mc.es(a.get('searchNote', ''), 'SN_DOCS_SIN_LA_UNIDAD_FMT')
          and any('TList.Sort' in i for i in ids_b) and mc.es(b.get('searchNote', ''), 'SN_DOCS_SIN_LA_UNIDAD_FMT'),
          (ids_a[:3], ids_b[:3], a.get('searchNote'), b.get('searchNote')))

    a = srv.call('delphi_docs', {'command': 'search', 'query': 'FMX.Editors'})
    b = mc.como_json(srv.call('delphi_docs', {'command': 'search', 'query': 'System.SysUtils.FormatDateTime'}))
    check('F9 control: una unidad sola sigue en DOCS-006; una consulta que acierta no lleva DOCS-018',
          mc.abre(a, 'SR_DOCS_NADA_FMT') and b.get('results') and 'searchNote' not in b, (a[:200], str(b)[:200]))

    w = mc.como_json(srv.call('delphi_workspace', {}))
    check('F10a delphi_workspace dice el vault del workspace (WS-026, de solo lectura por defecto)',
          mc.es(w.get('vault', ''), 'SN_WS_VAULT_FMT') and 'read-only' in w.get('vault', ''), w.get('vault'))
finally:
    srv.cierra()

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='informe-flashnext-132-sin-vault', t=120)
try:
    w = mc.como_json(srv.call('delphi_workspace', {}))
    check('F10b control: sin vault, delphi_workspace no lo menciona', bool(w.get('roots')) and 'vault' not in w, list(w.keys()))
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('lo que servia del informe del arnes de Hermes con Flash Next 1.32')
