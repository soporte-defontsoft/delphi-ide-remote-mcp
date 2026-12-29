# -*- coding: utf-8 -*-
"""1.32 (S3 del test completo de Hermes con qwen4-35b-a3b-ud-q4_k_xl, 5-dic-2026): el "character" de
delphi_completion es la columna del CURSOR tecleando, no "inside the identifier (a hit's character0)".

delphi_completion heredaba el parametro generico de las tools de posicion; en el character0 de un acierto el
prefijo queda vacio y el motor devuelve el ambito entero (14.769 candidatos y LSP-042, que manda poner el cursor
DETRAS de las primeras letras: lo contrario que el parametro). Como V182 de delphi_signature: clase y texto propios.

  C1 el "character" de delphi_completion dice DETRAS de las letras tecleadas, no "inside the identifier"
  C2 control: hover y definition siguen con el generico (la columna DENTRO del identificador)
  C3 control: el orden publicado (trigger, line, character, path) y los obligatorios no cambian

ROJA contra la 1.31.0: C1.

Uso:  python tests/python/test_completion_cursor_132.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('completion_cursor_132')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE}), nombre='completion-cursor-132', t=120)
try:
    tools = {x['name']: x.get('inputSchema') or {} for x in srv.request('tools/list', {})['result']['tools']}
    comp = tools['delphi_completion']
    car = (comp.get('properties', {}).get('character') or {}).get('description', '')
    check('C1 el character de delphi_completion es el del cursor: DETRAS de las letras tecleadas',
          'AFTER the letters typed' in car and 'inside the identifier' not in car, car)

    generico = [(t, (tools[t].get('properties', {}).get('character') or {}).get('description', ''))
                for t in ('delphi_hover', 'delphi_definition')]
    check('C2 control: hover y definition siguen con la columna DENTRO del identificador',
          all('inside the identifier' in d for _, d in generico), generico)

    check('C3 control: orden publicado y obligatorios de delphi_completion sin cambios',
          list(comp.get('properties', {}).keys()) == ['trigger', 'line', 'character', 'path'] and
          sorted(comp.get('required') or []) == ['character', 'line', 'path'],
          (list(comp.get('properties', {}).keys()), comp.get('required')))
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('el character de delphi_completion es el del cursor 1.32 (S3)')
