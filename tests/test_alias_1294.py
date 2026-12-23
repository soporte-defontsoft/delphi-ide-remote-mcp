# -*- coding: utf-8 -*-
"""1.29.4 (C2): un parametro obligatorio que puede llegar por un alias no se publica como obligatorio.

El esquema de delphi_search y delphi_list ponia root en "required", y el servidor acepta path (y dir) en su lugar:
el puente de Hermes, que valida las llamadas contra el esquema, rechazo 101, 42 de ellas con path (23-nov-2026).
[ConAlias] lo saca de "required"; el servidor lo sigue exigiendo, ya con el alias aplicado.

  A1 la regla, para TODA la tabla de alias (Lsp.PuertaDeLaLlamada.ApplyArgAliases): el nombre real de un alias no
     esta en el "required" del esquema de su tool (ROJO contra la 1.29.3: root y query de delphi_search, root de
     delphi_list)
  A2 delphi_search con path y sin root: busca
  A3 delphi_list con path y sin root: lista
  A4 delphi_search sin root ni path: el servidor lo sigue exigiendo y nombra root (desde la 1.32 con SYS-046, que
     dice sus alias y por que no esta en "required": SYS-019 mandaba a reconectar; test_alias_tecleado_132)
  A5 control: los obligatorios sin alias siguen publicados (path de delphi_read y de delphi_edit)

Uso:  python tests/test_alias_1294.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

# (tool, alias, real) de la tabla de ApplyArgAliases, leida del fuente: el juez de que alias hay. Un
# lector, el de scripts/tools_md.py, que compone con el la lista de alias de docs/TOOLS.md (A11 de la
# auditoria externa de la 1.35)
sys.path.insert(0, os.path.join(mc.REPO, 'scripts'))
from tools_md import tabla_de_alias


BASE = mc.carpeta('alias_1294')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
open(os.path.join(JAIL, 'Uno.pas'), 'w', encoding='utf-8', newline='\r\n').write(
    'unit Uno;\n\ninterface\n\nconst MARCA_ALIAS = 1;\n\nimplementation\n\nend.\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)

# la superficie ENTERA, con vault y con destinos: las tools que un servidor no anuncia se saltaban en silencio, y
# vault_search y vault_read tienen alias (revisor de baterias de la 1.38)
srv = mc.Stdio(EXE, mc.entorno(mc.superficie_entera(BASE, {'DELPHI_MCP_ROOTS': JAIL})), nombre='alias-1294', t=120)
try:
    m = srv.request('tools/list', {})
    esquemas = {x['name']: x.get('inputSchema') or {} for x in ((m or {}).get('result') or {}).get('tools', [])}
    alias = tabla_de_alias()
    malos = sorted({'%s.%s (alias %s)' % (tool, real, al) for tool, al, real in alias
                    if tool in esquemas and real in (esquemas[tool].get('required') or [])})
    check('A1 ninguna tool publica como obligatorio un parametro que puede llegar por un alias (%d alias leidos)'
          % len(alias), len(alias) >= 30 and malos == [], (len(alias), malos))
    faltan = sorted({tool for tool, _al, _real in alias if tool not in esquemas})
    check('A1 ...y esas tools estan todas en la lista (nada se salta)', not faltan, faltan)

    r = srv.call('delphi_search', {'path': JAIL, 'query': 'MARCA_ALIAS'})
    check('A2 delphi_search con path y sin root: busca', not mc.rechazado(r) and 'MARCA_ALIAS' in r, r[:300])

    r = srv.call('delphi_list', {'path': JAIL})
    check('A3 delphi_list con path y sin root: lista', not mc.rechazado(r) and 'Uno.pas' in r, r[:300])

    r = srv.call('delphi_search', {'query': 'MARCA_ALIAS'})
    check('A4 delphi_search sin root ni path: el servidor lo sigue exigiendo y nombra root',
          mc.es(r, 'SR_SYS_MISSING_ALIAS_PARAM_FMT') and 'root' in r, r[:300])

    check('A5 control: los obligatorios sin alias siguen publicados (path de delphi_read y delphi_edit)',
          'path' in (esquemas.get('delphi_read', {}).get('required') or []) and
          'path' in (esquemas.get('delphi_edit', {}).get('required') or []),
          (esquemas.get('delphi_read', {}).get('required'), esquemas.get('delphi_edit', {}).get('required')))
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('un obligatorio con alias no se publica como obligatorio 1.29.4 (C2)')
