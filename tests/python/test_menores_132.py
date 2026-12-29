# -*- coding: utf-8 -*-
"""1.32: los menores de texto y contrato del test completo de Hermes con qwen4-35b-a3b-ud-q4_k_xl (5-dic-2026),
medidos uno a uno por los verificadores: cada uno decia algo que no era o callaba lo que un agente necesitaba.

  M1 delphi_read de un fichero sin saltos: eol=none (decia CRLF); control: uno con CRLF sigue diciendo CRLF
  M2 HELP-007 lista las tools en orden alfabetico (salian en el del registro)
  M3 designer info: totalProperties y totalEvents junto a total, que cuenta las dos cosas
  M4 PAS-039 dice por que profiles no ensena el host de cada perfil
  M5 VAULT-021 no manda a enlazar desde un indice que puede ser MEMORY.md (VAULT-009 lo niega); VAULT-018 y
     VAULT-025 dicen que la copia es la de antes del PRIMER cambio en la ventana de copias del servidor (decian
     "de la sesion", y la carpeta es del PROCESO, compartida y renovada tras 4 h sin escribir: A14 de la
     auditoria externa de la 1.35)
  M6 signature sin firma (LSP-052): dice donde cae la posicion, con la "|" en la linea
  M7 la regla 15 de las de la casa nombra delphi_completion entre las listas sin pagina

ROJAS contra la 1.31.0: M1-M7 (M1 y M2 sin su control).

Uso:  python tests/python/test_menores_132.py [ruta-a-DelphiLspMcp.exe]
"""
import json
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('menores_132')
JAIL = os.path.join(BASE, 'jail')
VAULT = os.path.join(BASE, 'vault')
os.makedirs(JAIL)
os.makedirs(os.path.join(VAULT, 'notas'))
SIN = os.path.join(JAIL, 'sin_saltos.txt')
open(SIN, 'wb').write(b'una sola linea sin salto')
CON = os.path.join(JAIL, 'con_saltos.txt')
open(CON, 'wb').write(b'uno\r\ndos\r\n')
PAS = os.path.join(JAIL, 'UMenores.pas')
open(PAS, 'w', encoding='utf-8', newline='\r\n').write(
    'unit UMenores;\n\ninterface\n\nprocedure Haz;\n\nimplementation\n\nprocedure Haz;\nvar\n  X: Integer;\n'
    'begin\n  X := 1;\nend;\n\nend.\n')
open(os.path.join(VAULT, 'notas', 'una.md'), 'w', encoding='utf-8', newline='\n').write('# Una\n\nprimera linea\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_VAULT_PATH': VAULT,
                                'DELPHI_MCP_VAULT_READONLY': '0'}), nombre='menores-132', t=180)
try:
    a = srv.call('delphi_read', {'path': SIN})
    b = srv.call('delphi_read', {'path': CON})
    check('M1 delphi_read sin saltos: eol=none; con CRLF, eol=CRLF',
          'eol=none' in a and 'eol=CRLF' in b, (a[:160], b[:160]))

    r = srv.call('delphi_help', {'command': 'tool'})
    lista = [x.strip() for x in r.split('\n\n', 1)[-1].split('\n')[0].split(',') if x.strip()]
    check('M2 HELP-007 lista las tools en orden alfabetico',
          mc.abre(r, 'SR_HELP_NEED_NAME') and len(lista) > 30 and lista == sorted(lista), lista[:8])

    j = mc.como_json(srv.call('delphi_designer', {'command': 'info', 'classname': 'TButton', 'framework': 'vcl'}))
    check('M3 designer info: totalProperties + totalEvents = total, y cada uno lo que lista',
          j.get('total') and j.get('totalProperties', 0) + j.get('totalEvents', -1) == j.get('total')
          and (j.get('truncated') or (j.get('totalProperties') == len(j.get('properties', []))
                                      and j.get('totalEvents') == len(j.get('events', [])))),
          {k: j.get(k) for k in ('total', 'totalProperties', 'totalEvents', 'truncated')})

    r = srv.call('delphi_paserver', {'command': 'profiles'})
    check('M4 PAS-039 dice que profiles no ensena el host y donde sale (add-profile, la negativa del escritorio)',
          mc.es(r, 'SN_PAS_PROFILES_EN_DISCO') and 'host of each profile is not listed' in r
          and 'add-profile shows it' in r and mc.id_de('SR_DESKTOP_HOST_DENIED_FMT') in r, r[-400:])

    c = srv.call('vault_create', {'path': 'notas/nueva-132.md', 'content': '# Nueva\n\ntexto\n'})
    ap = srv.call('vault_append', {'path': 'notas/una.md', 'content': 'segunda linea'})
    pa = srv.call('vault_patch', {'path': 'notas/una.md', 'old_text': 'primera linea', 'new_text': 'linea primera'})
    check('M5 VAULT-021 no manda a un indice que puede ser MEMORY.md; VAULT-018/025 dicen de que momento es la copia',
          'MEMORY.md' in c and mc.id_de('SR_VAULT_GOVERNANCE') in c and 'matching index' not in c
          and all("first change in the server's backup window" in x and 'after 4 h without vault writes' in x
                  for x in (ap, pa)), (c[:250], ap[:200], pa[:200]))

    r = srv.call('delphi_signature', {'path': PAS, 'line': 12, 'character': 4}, t=180)
    check('M6 signature sin firma: LSP-052 dice donde cae la posicion, con la "|"',
          mc.es(r, 'SN_LSP_NULL_SIGNATURE_NOTE') and 'falls at the "|"' in r and '  X |:= 1;' in r, r[-300:])

    r = srv.call('delphi_help', {'command': 'conventions'})
    check('M7 la regla 15 nombra delphi_completion entre las listas sin pagina',
          'delphi_completion, by the letters typed before the cursor' in r, r[-600:])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('los menores del test completo 1.32')
