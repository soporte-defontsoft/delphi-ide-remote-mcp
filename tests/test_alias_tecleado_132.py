# -*- coding: utf-8 -*-
"""1.32 (S1 y S2 del test completo de Hermes con qwen4-35b-a3b-ud-q4_k_xl, 5-dic-2026): una negativa nombra el
parametro como lo TECLEO el agente, y uno obligatorio con alias se dice con sus otros nombres.

Pasada la puerta, un alias ya es el nombre declarado (Lsp.PuertaDeLaLlamada.ApplyArgAliases) y nadie sabia que el
agente habia escrito otro: delphi_paserver command=profiles name=x contestaba PAS-051 '"profile" does not go with',
y SYS-019 decia de root (sin "required" desde C2 de la 1.29.4) que tools/list lo nombraba ahi y mandaba a reconectar.
Lo apunta Lsp.AliasDeLaLlamada y lo leen el binder (SYS-046, SYS-016) y Lsp.Guard.ParametroQueNoVa.

  T1 (S1) delphi_list sin root: SYS-046 con root y sus alias (path, dir), sin mandar a reconectar
  T2 (S1) delphi_search sin root / sin query: SYS-046 con (or "path") / (or "text")
  T3 (S2) delphi_paserver command=profiles name=x: PAS-051 nombra "name" y dice que se lee como "profile"
  T4 (S2, otro llamador) delphi_list dirs=true filter=*.pas: nombra "filter", no "pattern"
  T5 (gemelo de S2 en el binder) delphi_read from=abc: SYS-016 nombra "from" y como se leyo
  T6 control: con los nombres declarados, las mismas negativas sin nota y con el declarado
  T7 control: lo de una llamada con alias no se queda para la siguiente (la nota no sale en otra)
  T8 control: un obligatorio SIN alias sigue en SYS-019 (delphi_read sin path)
  T9 (1.31.1, revisor del paisaje) las negativas de RANGO dicen el alias: delphi_read endline+limit (READ-012), tail
     con maxlines (READ-013), un rango al reves (endline), startline pasado el final; delphi_edit con endline pasado
     el final, al reves, sin ancla y con un bloque; delphi_textedit sin ancla. Y delphi_textedit create con endline,
     que lo para antes EDIT-115 (ya lo decia: la de Lsp.TextEdit es la segunda barrera)
  T10 control: las mismas negativas con los nombres declarados, sin nota
  T11 (completo de Hermes de la 1.31.1) SYS-015 lista cada valido con sus otros nombres: fromline (or from, ...)

ROJAS contra la 1.31.0: T1-T5, T9, T11.

Uso:  python tests/test_alias_tecleado_132.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('alias_tecleado_132')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
UNO = os.path.join(JAIL, 'Uno.pas')
open(UNO, 'w', encoding='utf-8', newline='\r\n').write('unit Uno;\n\ninterface\n\nimplementation\n\nend.\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
LEIDO = 'is read as'

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='alias-tecleado-132', t=120)
try:
    r = srv.call('delphi_list', {'pattern': '*.pas'})
    check('T1 delphi_list sin root: SYS-046 nombra root con sus alias y no manda a reconectar',
          mc.abre(r, 'SR_SYS_MISSING_ALIAS_PARAM_FMT') and '"root" (or "path", "dir")' in r
          and 'reconnect' not in r, r[:300])

    r1 = srv.call('delphi_search', {'query': 'x'})
    r2 = srv.call('delphi_search', {'root': JAIL})
    check('T2 delphi_search sin root / sin query: SYS-046 con (or "path") / (or "text")',
          mc.abre(r1, 'SR_SYS_MISSING_ALIAS_PARAM_FMT') and '"root" (or "path")' in r1 and
          mc.abre(r2, 'SR_SYS_MISSING_ALIAS_PARAM_FMT') and '"query" (or "text")' in r2, (r1[:200], r2[:200]))

    r = srv.call('delphi_paserver', {'command': 'profiles', 'name': 'x'})
    check('T3 paserver command=profiles name=x: PAS-051 nombra "name" y como se leyo, no "profile" a secas',
          mc.abre(r, 'SR_PASERVER_NO_VA_CON_COMANDO_FMT') and '"name" does not go with' in r
          and '("name" is read as "profile" here.)' in r and '"profile" does not go' not in r, r[:400])

    r = srv.call('delphi_list', {'root': JAIL, 'dirs': True, 'filter': '*.pas'})
    check('T4 delphi_list dirs=true filter=*.pas: la negativa nombra "filter" y como se leyo',
          mc.rechazado(r) and '"filter"' in r and '("filter" is read as "pattern" here.)' in r
          and '"pattern" does not go' not in r, r[:400])

    r = srv.call('delphi_read', {'path': UNO, 'from': 'abc'})
    check('T5 delphi_read from=abc: SYS-016 nombra "from" y como se leyo',
          mc.abre(r, 'SR_SYS_PARAM_VALUE_FMT') and 'Parameter "from"' in r
          and '("from" is read as "fromline" here.)' in r, r[:300])

    # con los nombres declarados: lo de siempre, sin nota (y, tras T5, sin nada de la llamada anterior: T7)
    a = srv.call('delphi_read', {'path': UNO, 'fromline': 'abc'})
    b = srv.call('delphi_paserver', {'command': 'profiles', 'profile': 'x'})
    c = srv.call('delphi_list', {'root': JAIL, 'dirs': True, 'pattern': '*.pas'})
    check('T6 control: con los nombres declarados, las mismas negativas nombran el declarado y sin nota',
          mc.abre(a, 'SR_SYS_PARAM_VALUE_FMT') and 'Parameter "fromline"' in a and
          '"profile" does not go with' in b and '"pattern"' in c and
          all(LEIDO not in x for x in (a, b, c)), (a[:150], b[:150], c[:150]))

    srv.call('delphi_read', {'path': UNO, 'from': 'abc'})
    d = srv.call('delphi_read', {'path': UNO, 'fromline': -1})
    check('T7 control: la nota de una llamada con alias no sale en la siguiente',
          mc.abre(d, 'SR_SYS_PARAM_VALUE_FMT') and 'Parameter "fromline"' in d and LEIDO not in d, d[:200])

    r = srv.call('delphi_read', {'fromline': 1})
    check('T8 control: un obligatorio sin alias sigue en SYS-019 (delphi_read sin path)',
          mc.abre(r, 'SR_SYS_MISSING_PARAM_FMT') and '"path"' in r, r[:200])

    # T9/T10: las negativas de rango, con alias y con el nombre declarado (las mismas llamadas)
    NUEVO = os.path.join(JAIL, 'nuevo.txt')
    TXT = os.path.join(JAIL, 'tres.txt')
    open(TXT, 'w', encoding='utf-8', newline='\r\n').write('a\nb\nc\n')
    casos = [('delphi_read limit+toline', 'delphi_read', {'path': UNO, 'limit': 3}, 'toline', 'endline', 5,
              'SR_READ_LIMIT_Y_TOLINE'),
             ('delphi_read tail+limit', 'delphi_read', {'path': UNO, 'tail': 2}, 'limit', 'maxlines', 3,
              'SR_READ_TAIL_SOLO'),
             ('delphi_read rango al reves', 'delphi_read', {'path': UNO, 'fromline': 4}, 'toline', 'endline', 2,
              'SR_READ_RANGE_FMT'),
             ('delphi_edit toline pasado el final', 'delphi_edit',
              {'path': UNO, 'old': 'unit Uno;', 'new': 'unit Uno;'}, 'toline', 'endline', 99, 'SR_RANGE_BEYOND_FMT'),
             # (revisor de baterias de la 1.31.1: las de rango que T9 no recorria)
             ('delphi_edit rango al reves', 'delphi_edit', {'path': UNO, 'old': 'end.', 'delete': True},
              'toline', 'endline', 2, 'SR_RANGE_BACKWARDS_FMT'),
             ('delphi_read desde mas alla del final', 'delphi_read', {'path': UNO}, 'fromline', 'startline', 99,
              'SR_EDIT_DESDE_MAS_ALLA_FINAL_FMT'),
             # (delete + atline sin old borra UNA linea en blanco; con toline, un rango sin ancla: la negativa)
             ('delphi_edit rango sin ancla', 'delphi_edit', {'path': UNO, 'delete': True, 'atline': 2},
              'toline', 'endline', 3, 'SR_EDIT_RANGO_SIN_OLD'),
             ('delphi_textedit rango sin ancla', 'delphi_textedit', {'path': TXT, 'delete': True, 'atline': 1},
              'toline', 'endline', 2, 'SR_EDIT_RANGO_SIN_OLD'),
             ('delphi_edit bloque con rango', 'delphi_edit', {'path': UNO, 'old': 'interface\n\nimplementation',
              'new': 'x'}, 'toline', 'endline', 6, 'SR_RANGE_WITH_BLOCK'),
             # la toma antes ParametroQueNoVa (EDIT-115); la de Lsp.TextEdit (RANGE_WRONG_MODE) es la segunda barrera
             ('delphi_textedit create con toline', 'delphi_textedit',
              {'path': NUEVO, 'create': True, 'content': 'x'}, 'toline', 'endline', 2, 'SR_EDIT_NO_VA_CON_MODO_FMT')]
    for nombre, tool, args, real, alias, valor, clave in casos:
        con = srv.call(tool, dict(args, **{alias: valor}))
        sin = srv.call(tool, dict(args, **{real: valor}))
        check('T9 %s con %s: la negativa dice como se leyo' % (nombre, alias),
              mc.abre(con, clave) and '("%s" is read as "%s" here.)' % (alias, real) in con, con[:300])
        check('T10 control %s con %s: la misma negativa, sin nota' % (nombre, real),
              mc.abre(sin, clave) and LEIDO not in sin, sin[:300])
    check('T9 control: nada se escribio (el create negado no creo nada; Uno.pas y tres.txt como estaban)',
          not os.path.exists(NUEVO) and mc.lee(UNO).replace('\r\n', '\n') == 'unit Uno;\n\ninterface\n\nimplementation\n\nend.\n'
          and mc.lee(TXT).replace('\r\n', '\n') == 'a\nb\nc\n', (NUEVO, mc.lee(UNO)[:100]))

    r = srv.call('delphi_read', {'path': UNO, 'zzparam': 1})
    check('T11 SYS-015 lista cada valido con sus alias, de la tabla de la puerta (fromline, toline, limit)',
          mc.abre(r, 'SR_SYS_UNKNOWN_PARAM_FMT') and 'fromline (or from, startline, offset)' in r
          and 'toline (or to, endline)' in r and 'limit (or maxlines)' in r and 'path,' in r, r[:500])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('la negativa nombra el parametro como lo tecleo el agente 1.32 (S1, S2)')
