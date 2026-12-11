# -*- coding: utf-8 -*-
"""1.33: los menores de texto del test completo de Hermes con qwen3.8-flash-next-unsloth-ud-q4_k_xl
(11-dic-2026), medidos uno a uno: cada uno callaba lo que el agente necesitaba para seguir.

  M1 la regla 5 de las de la casa dice que accents= cuenta el fichero ENTERO, no las lineas mostradas
     (el modelo lo tuvo que deducir); control: una lectura de dos lineas sin acentos de un fichero que
     los tiene mas abajo dice su accents= de todo el fichero
Los otros dos menores viven junto a lo suyo: VAULT-013 (un glob casa el nombre ENTERO) en test_vault,
y DSGN-086 de un manejador con SOLO un comentario en test_designer_edit (V6).

ROJA contra la 1.32.0 / el build de antes de este arreglo: M1 (no su control).

Uso:  python tests/test_menores_133.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('menores_133')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
ACE = os.path.join(JAIL, 'acentos_abajo.txt')
# dos lineas sin acentos y, mas abajo, una con dos letras de dos bytes cada una en UTF-8: 4 bytes altos
open(ACE, 'wb').write('uno\r\ndos\r\ntres\r\ncamión y ñu\r\n'.encode('utf-8'))
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='menores-133', t=120)
try:
    r = srv.call('delphi_help', {'command': 'conventions'})
    check('M1 la regla 5 dice que accents= es del fichero ENTERO, no de las lineas mostradas',
          'BYTES above 127 of the WHOLE file (not only the lines shown)' in r, r[:200])
    r = srv.call('delphi_read', {'path': ACE, 'startline': 1, 'endline': 2})
    check('M1 control: leer las lineas 1-2 (sin acentos) dice accents=4, los del fichero entero',
          'accents=4' in r and 'Lines 1-2 of 4' in r, r[:200])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('los menores del test completo 1.33')
