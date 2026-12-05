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

ROJAS contra la 1.31.0: T1-T5.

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
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('la negativa nombra el parametro como lo tecleo el agente 1.32 (S1, S2)')
