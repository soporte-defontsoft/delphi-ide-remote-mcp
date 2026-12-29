# -*- coding: utf-8 -*-
"""vault_read lee el final de una nota con tail, como delphi_read (1.31.0).

Medido el 3-dic-2026 en el state.db de Hermes: 7 SYS-015 "Unknown parameter tail" en vault_read, pidiendo las
ultimas lineas de una nota de log. delphi_read tiene tail desde la 1.29.3 (por lo mismo); las dos hermanas
prometian cosas distintas. La regla del final es UNA (PrimeraDelFinal, Lsp.Lineas) y la leen las dos.

  T1 tail=3 de una nota de 10 lineas: las lineas 8, 9 y 10, numeradas, y ninguna antes (ROJO contra 1.30.1: SYS-015)
  T2 tail mayor que la nota: la nota entera
  T3 tail con offset o con limit: VAULT-044, sin leer nada
  T4 (guarda) delphi_read tail=3 del mismo fichero da las mismas tres lineas
  T5 (guarda) offset/limit siguen como estaban
  T6 (1.31, revisor del paisaje) un tail que no cabe en una respuesta: las ULTIMAS que caben, hasta el final, y
     VAULT-045 lo dice (delphi_read lo hace por lineas, READ-014). ROJO contra la 1.31.0 de antes del revisor

Uso:  python tests/python/test_vault_tail_1302.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('vault_tail_1302')
VAULT = os.path.join(BASE, 'vault')
WORK = os.path.join(BASE, 'work')
for d in (VAULT, os.path.join(VAULT, 'log'), WORK):
    os.makedirs(d)
with open(os.path.join(VAULT, 'MEMORY.md'), 'w', encoding='utf-8') as h:
    h.write('# MEMORY\n\n- indice\n')
NOTA = os.path.join(VAULT, 'log', 'diario.md')
# la misma nota, en la raiz: el vault no se lee con delphi_read (VAULT-002)
COPIA = os.path.join(WORK, 'diario.md')
for p in (NOTA, COPIA):
    with open(p, 'w', encoding='utf-8', newline='') as h:
        h.write(''.join('linea %02d\r\n' % i for i in range(1, 11)))
# T6: 200 lineas de ~1 KB, mas de lo que cabe en una respuesta (MAX_READ_CHARS = 70.000)
with open(os.path.join(VAULT, 'log', 'largo.md'), 'w', encoding='utf-8', newline='') as h:
    h.write(''.join('linea %03d %s\r\n' % (i, 'x' * 1000) for i in range(1, 201)))


def numeros(t):
    """Los numeros de linea que trae una respuesta numerada (N|texto)."""
    return [int(n) for n in re.findall(r'^\s*(\d+)\|linea', t, re.M)]


S = mc.Stdio(mc.copia_exe(os.path.join(BASE, 's')),
             mc.entorno({'DELPHI_MCP_ROOTS': WORK, 'DELPHI_MCP_VAULT_PATH': VAULT,
                         'DELPHI_MCP_VAULT_READONLY': '1'}), nombre='vault-tail', t=120)
try:
    r = S.call('vault_read', {'path': 'log/diario.md', 'tail': 3})
    check('T1 tail=3: las tres ultimas lineas, numeradas, y ninguna antes',
          not mc.fallo(r) and numeros(r) == [8, 9, 10], r[:300])
    r = S.call('vault_read', {'path': 'log/diario.md', 'tail': 50})
    check('T2 tail mayor que la nota: la nota entera', numeros(r) == list(range(1, 11)), r[:300])
    r1 = S.call('vault_read', {'path': 'log/diario.md', 'tail': 3, 'offset': 2})
    r2 = S.call('vault_read', {'path': 'log/diario.md', 'tail': 3, 'limit': 2})
    check('T3 tail con offset o con limit: VAULT-044 y nada leido',
          all(mc.rechazado(x) and mc.es(x, 'SR_VAULT_TAIL_SOLO') and not numeros(x) for x in (r1, r2)),
          r1[:160] + ' | ' + r2[:160])
    r3 = S.call('vault_read', {'limit': 2})
    r4 = S.call('vault_read', {'tail': 2})
    check('T3b limit o tail SIN path: VAULT-046 y nada leido (ROJO contra la r14: se ignoraban y llegaban las reglas enteras)',
          all(mc.rechazado(x) and mc.es(x, 'SR_VAULT_TROZO_SIN_PATH') and not mc.es(x, 'SN_VAULT_BOOTSTRAP') for x in (r3, r4)),
          r3[:160] + ' | ' + r4[:160])
    r = S.call('vault_read', {})
    check('T3c (guarda) sin path y sin nada mas: las reglas, como siempre', mc.es(r, 'SN_VAULT_BOOTSTRAP') and not mc.fallo(r), r[:160])
    r = S.call('vault_read', {'offset': 1})
    check('T3d sin path con offset=1 ("1 = beginning"): es el principio, las reglas, como sin el (rev8 de la 1.38: ROJO contra el commit 4b7a3a75, VAULT-046)',
          mc.es(r, 'SN_VAULT_BOOTSTRAP') and not mc.fallo(r), r[:160])
    r = S.call('delphi_read', {'path': COPIA, 'tail': 3})
    check('T4 (guarda) delphi_read tail=3 de la misma nota da las mismas tres', numeros(r) == [8, 9, 10], r[:300])
    r = S.call('vault_read', {'path': 'log/diario.md', 'offset': 4, 'limit': 2})
    check('T5 (guarda) offset/limit como siempre', numeros(r) == [4, 5], r[:300])
    r = S.call('vault_read', {'path': 'log/largo.md', 'tail': 150})
    n = numeros(r)
    check('T6 tail=150 de lineas de 1 KB (no caben): las ULTIMAS que caben, seguidas hasta la 200 (ROJO contra la '
          '1.31.0 de antes del revisor: salian las primeras del tramo, 51.., y se perdia el final)',
          bool(n) and n[-1] == 200 and n == list(range(n[0], 201)) and len(n) < 150, (n[:3], n[-3:], len(n)))
    check('T6 ...y VAULT-045 lo dice', mc.es(r, 'SN_VAULT_TAIL_CORTADO_FMT'), r[-300:])
finally:
    S.cierra()
    mc.borra(BASE)

mc.fin('1.31.0: vault_read tail, el final de una nota como delphi_read')
