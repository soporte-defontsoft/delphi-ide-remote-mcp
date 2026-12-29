# -*- coding: utf-8 -*-
"""1.29.4: GUARD-032 dice CUAL caracter de control lleva la ruta, como lo escribe el JSON y DONDE.

Hermes (24-nov-2026, de 00:21 a 00:44) mando doce rutas con \\r delante de _ . - y \\b en vez de \\\\
("srvn:\\backslashCodeSandBox"). La puerta las paraba todas con "control character 13 (U+0000..U+001F)", y tardo
23 minutos en dar con lo que escribia mal. Ahora el texto lleva cuantos hay, el primero por su nombre (U+000D), como
lo escribe el JSON (\\r, \\t, \\u0001: el codificador de la casa, TextoEnJson) y lo que va delante (enmascarado,
como toda ruta de una respuesta).

  C1 delphi_read con \\r delante de "_" y un \\b detras: GUARD-032 entero (2, U+000D, \\r, tras la unidad), sin la
     letra real (ROJO contra la 1.29.3: "control character 13")
  C2 delphi_list con un \\t al principio: "at the start of the path"
  C3 delphi_textedit create con un U+0001 tras un nombre largo: \\u0001 y el final de lo de delante con "...";
     y no se crea nada
  C4 control: la misma ruta sin los controles se lee

Uso:  python tests/python/test_control_en_ruta_1294.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('control_ruta_1294')
JAIL = os.path.join(BASE, 'jail')
SUB = os.path.join(JAIL, 'src')
os.makedirs(SUB)
PAS = os.path.join(SUB, '_dos.pas')
open(PAS, 'w', encoding='utf-8', newline='\r\n').write('unit _dos;\n\ninterface\n\nimplementation\n\nend.\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
CAT = mc.catalogo()
UNIDAD = JAIL[:3]  # 'X:\' de la jaula: corta, para ver la ruta enmascarada entera


def error_de(r):
    """El texto de la negativa: el campo error de un JSON, o el texto tal cual."""
    if r.lstrip().startswith('{'):
        e = (mc.como_json(r) or {}).get('error')
        return e if isinstance(e, str) else r
    return r


def esperado(cuantos, nombre, en_json, delante):
    """GUARD-032 como lo compone el servidor, con lo de delante como lo ensena (FinalDeTexto de 40, enmascarado)."""
    if delante == '':
        donde = CAT['SF_GUARD_CONTROL_AL_INICIO']
    else:
        if len(delante) > 40:
            delante = '...' + delante[-40:]
        donde = CAT['SF_GUARD_CONTROL_TRAS_FMT'] % mc.virtual(delante)
    return CAT['SR_GUARD_CONTROL_EN_RUTA_FMT'] % (cuantos, nombre, en_json, donde)


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='control-ruta-1294', t=120)
try:
    r = srv.call('delphi_read', {'path': UNIDAD + '\r' + PAS[3:].replace('_dos', '_dos\b')})
    e = error_de(r)
    quiere = esperado(2, 'U+000D', '\\r', UNIDAD)
    check('C1 delphi_read con \\r y \\b: GUARD-032 con 2, U+000D, como lo escribe el JSON (\\r) y tras la unidad '
          '(ROJO: "control character 13")', mc.abre(r, 'SR_GUARD_CONTROL_EN_RUTA_FMT') and e == quiere,
          (e[:400], quiere[:400]))
    check('C1 ...y la unidad va enmascarada: ninguna letra real en la respuesta', mc.fuga_de_letra(r) == [],
          mc.fuga_de_letra(r))

    r = srv.call('delphi_list', {'root': '\t' + SUB})
    e = error_de(r)
    quiere = esperado(1, 'U+0009', '\\t', '')
    check('C2 delphi_list con un \\t al principio: "at the start of the path"',
          mc.abre(r, 'SR_GUARD_CONTROL_EN_RUTA_FMT') and e == quiere, (e[:400], quiere[:400]))

    antes = sorted(os.listdir(SUB))
    largo = os.path.join(SUB, 'x' * 50)
    r = srv.call('delphi_textedit', {'path': largo + '\x01.txt', 'create': True, 'content': 'hola\n'})
    e = error_de(r)
    quiere = esperado(1, 'U+0001', '\\u0001', largo)
    check('C3 delphi_textedit create con U+0001 tras un nombre largo: \\u0001 y el final de lo de delante con "..."',
          mc.abre(r, 'SR_GUARD_CONTROL_EN_RUTA_FMT') and e == quiere, (e[:400], quiere[:400]))
    check('C3 ...y no se crea nada', sorted(os.listdir(SUB)) == antes, (antes, sorted(os.listdir(SUB))))

    r = srv.call('delphi_read', {'path': PAS})
    check('C4 control: la misma ruta sin los controles se lee', not mc.fallo(r) and 'unit _dos;' in r, r[:300])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('GUARD-032 dice cual, como en JSON y donde 1.29.4')
