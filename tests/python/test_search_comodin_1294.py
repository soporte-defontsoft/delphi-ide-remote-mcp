# -*- coding: utf-8 -*-
"""1.29.4 (D35): delphi_search con una query que es un comodin suelto lo dice.

Un modelo mando 6 veces query=* (o *.fmx) a delphi_search creyendo que listaba ficheros: busca esos caracteres
dentro de los ficheros. queryNote (SEARCH-011) lo dice, y solo en ese caso: 0 en las demas respuestas.

  W1 query=* : queryNote, que nombra delphi_list pattern= (ROJO contra la 1.29.3)
  W2 query=*.fmx : queryNote
  W3 control: una query normal no lleva queryNote
  W4 control: un * dentro de un texto (a*b) no es un comodin suelto
  W5 control: con regex=true no hay nota (es una expresion)

Uso:  python tests/python/test_search_comodin_1294.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('search_comodin_1294')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
open(os.path.join(JAIL, 'Uno.pas'), 'w', encoding='utf-8', newline='\r\n').write(
    'unit Uno;\n\ninterface\n\nconst A = 2 * 3; // a*b\n\nimplementation\n\nend.\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='search-comodin-1294', t=120)
try:
    def busca(**a):
        a.setdefault('root', JAIL)
        r = srv.call('delphi_search', a)
        return r, mc.como_json(r) or {}

    r, j = busca(query='*')
    nota = j.get('queryNote') or ''
    check('W1 query=* : queryNote (SEARCH-011) con delphi_list pattern= (ROJO contra la 1.29.3)',
          mc.es(nota, 'SN_SEARCH_QUERY_COMODIN_FMT') and 'delphi_list pattern=*' in nota, r[:400])
    r, j = busca(query='*.fmx')
    check('W2 query=*.fmx : queryNote', mc.es(j.get('queryNote') or '', 'SN_SEARCH_QUERY_COMODIN_FMT'), r[:400])
    r, j = busca(query='const')
    check('W3 control: una query normal no lleva queryNote', bool(j) and 'queryNote' not in j, r[:300])
    r, j = busca(query='a*b')
    check('W4 control: un * dentro de un texto no es un comodin suelto', bool(j) and 'queryNote' not in j, r[:300])
    r, j = busca(query='.*', regex=True)
    check('W5 control: con regex=true no hay nota', bool(j) and 'queryNote' not in j, r[:300])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('delphi_search con un comodin suelto 1.29.4 (D35)')
