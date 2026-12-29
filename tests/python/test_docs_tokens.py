"""E2E battery for v1.13.0 - what an agent pays in tokens (the token reviewer
of 4-oct-2026: ~27K fixed per session, tools/list 26.9K of it).

  T1  tools/list stays under its budget: 110.000 characters since 1.38, measured on the WHOLE surface - every
      destination declared and a vault, whose five vault_* used to come on top without anybody counting them (99.995
      without, 105.217 with; David, 23-dic-2026: some agents load every tool, the lazy ones or not, "vamos a hacerlo
      bien y a subirlo a 110"). Before: 100.000 without the vault since 1.33 (David, 10-dic-2026: "bajalo para estar
      alerta"), when a bench of the descriptions against a small local model took it to 96.514 with no loss.
      Before: 120.000 since 1.32.0 (David, 7-dic-2026, when flatten took
      it to 116.219 even written short: "subelo a 120"). Before: 116.000 since 1.32.0 (David, 7-dic-2026, on the
      closing list:
      L2, "a non-visual only goes on the form" was left out of insert's description to fit 115.000; the house
      rule is that what was measured is not cut to fit, the budget goes up). Before: 115.000 since 1.29.3 (David,
      21-nov-2026, on the three capabilities of its point B - delphi_read limit/tail,
      tree component=, delphi_build out=, +474 to 110.461: "subelo, o empezaremos a
      perder detalles que los modelos pequenos necesitan", and then "a 115, y asi
      tendremos un poco de margen"). Before: 110.000 since 1.29 (David,
      6-nov-2026: "tenemos nuevas tools, sube a 110k" - delphi_db and delphi_api;
      measured with every destination declared: 105.389 with delphi_db's first
      command alone, 93.840 with none). Before: 105.000 (105.592 with the
      1.12.1; 100.000 until 1.20.0, which closed at 99.964). Raising it is a
      decision, not an accident: David, 17-oct-2026, "if we can save, we save;
      if we lose quality, 105k" - the 1.20.1 added 1.047 and gave back 767 by
      rewriting shared texts shorter (100.244); the last 244 were what agents
      use (prop's named constants, set-output in every configuration, get-sdk
      "not per project", which test_docs_static keeps). The 1.22.0 closed at
      104.996; the 1.22.1 added 562 (insert/set as the IDE's writer stores
      them, upload's sha256) and gave back 638 by rewriting shared texts
      shorter - the capture's inline and maxwidth, the path of the position
      tools - and its own new ones (104.920). The 1.23.1 reached 105.545 with
      V152 (lint's colorsWithoutAlpha) and gave back 696 in delphi_styles
      alone: its "command" repeated what its description says of each
      command, and the description said twice what an edit leaves (104.849).
  T2  the fields of an "edits" entry - read from EDIT-012, the list the engine
      itself checks (Lsp.Patch.CAMPOS_DE_UNA_EDICION) - are ALL named in the
      long description (delphi_edit) and in the short one (delphi_textedit).
      The copy of 2026-09-20 drifted; the short one exists since 1.13.0.
  T3  delphi_search groups the hits by file: the path once per file.
  T4  delphi_read of a clean file says "audit=clean accents=N", without the
      six counters; of a file with mixed line endings, the counters.
  T5  delphi_edit's echo of a clean file: ONE audit line, no before/after;
      of a file with mixed line endings, before and after.
  T6  the backup path goes once: the second edit of the day says "already
      existed" without the path.
  T7  LIST-009 is one line.
  T8  delphi_symbols of a FOLDER stops at its size cap and NAMES what is left
      out (LSP-034); a small folder has no notShown.
  T9  delphi_symbols mode=full: no selectionRange equal to its range, no
      empty children, no empty detail.
  T10 tools/list is the same, byte for byte, after the other calls and in a
      second process with another client: it is the head of the prompt of a
      client that loads it whole, and a prompt cache reads it all again from
      the first character that changes (measured on 16-oct against Strata).

Usage:  python tests/python/test_docs_tokens.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('docs_tokens')
EXE = mc.copia_exe(BASE)
# la superficie ENTERA, lo mas que puede cargar un cliente: a donde ir con delphi_adb y delphi_desktop (B10 de la 1.28)
# y un vault que se escribe (revisor de baterias de la 1.38). Sin una de las dos, T1 mediria de menos
ENTORNO = mc.superficie_entera(BASE, {'DELPHI_MCP_ROOTS': BASE})
srv = mc.Stdio(EXE, mc.entorno(ENTORNO), nombre='tokens', t=180)
call = srv.call

TOOLS = srv.request('tools/list', {})['result']['tools']
TAM = len(json.dumps(TOOLS, ensure_ascii=False))
PRESUPUESTO = 110000
print('NOTA: tools/list son %d caracteres (%d tools); quedan %d' % (TAM, len(TOOLS), PRESUPUESTO - TAM))
check('T1 tools/list por debajo de su presupuesto (110.000 caracteres)', TAM < PRESUPUESTO, TAM)
# ...y es la entera: sin una tool, el tope se cumpliria solo
NOMBRES = {t['name'] for t in TOOLS}
check('T1b ...medido con todas: las vault_*, las de escritorio y las de datos',
      sum(n.startswith('vault_') for n in NOMBRES) == 5
      and {'delphi_adb', 'delphi_desktop', 'delphi_db', 'delphi_api'} <= NOMBRES, sorted(NOMBRES))


def prop(tool, p):
    t = next((x for x in TOOLS if x['name'] == tool), {})
    return t.get('inputSchema', {}).get('properties', {}).get(p, {}).get('description', '')


# T2: los campos, de la boca del motor
TXT = os.path.join(BASE, 'campos.txt')
open(TXT, 'w', encoding='utf-8', newline='\n').write('uno\ndos\n')
r = call('delphi_textedit', {'path': TXT, 'edits': json.dumps([{'zzz': '1'}])})
m = re.search(r'fields of an edit are: (.+?) \(all', r)
campos = [c.strip() for c in m.group(1).split(',')] if m else []
check('T2 EDIT-012 dice los campos de una entrada', len(campos) >= 7, r[:300])
for tool in ('delphi_edit', 'delphi_textedit'):
    d = prop(tool, 'edits')
    # entre comillas, como los escribe la descripcion: \bnew\b casaba la
    # palabra inglesa en cualquier frase (revision de la 1.13.0)
    faltan = [c for c in campos if '"%s"' % c not in d]
    check('T2 %s.edits nombra todos los campos' % tool, campos and not faltan, faltan)

# T2b: el eco de una tanda que borra la ultima linea no tiene la forma de una
# cita (N|texto): '3| (line removed)' se leia como una linea que decia eso
# (revision de paisaje de la 1.13.0)
TRES = os.path.join(BASE, 'tres.txt')
# (sin salto al final: con el, la que queda detras es una linea vacia y el
# eco la cita a ella)
open(TRES, 'w', encoding='utf-8', newline='\n').write('uno\ndos\ntres')
r = call('delphi_textedit', {'path': TRES, 'edits': json.dumps([{'old': 'tres', 'delete': True}])})
check('T2b el eco de una linea borrada dice (line N removed), no N| (line removed)',
      '(line 3 removed)' in r and '| (line removed)' not in r, r[:300])
# ...y CON salto al final igual: lo de detras del ultimo salto no es una linea,
# y el eco citaba ese hueco como '3|' (revision de la 1.13.0)
open(TRES, 'w', encoding='utf-8', newline='\n').write('uno\ndos\ntres\n')
r = call('delphi_textedit', {'path': TRES, 'edits': json.dumps([{'old': 'tres', 'delete': True}])})
check('T2b con salto final: tambien (line 3 removed), no la cita de un hueco',
      '(line 3 removed)' in r and not re.search(r'(?m)^\s*3\|\s*$', r), r[:300])

# T3: la ruta, una vez por fichero
PAS = os.path.join(BASE, 'Agujas.pas')
open(PAS, 'w', encoding='utf-8', newline='\r\n').write(
    'unit Agujas;\ninterface\nconst A1 = 1; // aguja\nconst A2 = 2; // aguja\n'
    'implementation\nend.\n')
r = call('delphi_search', {'root': BASE, 'query': '// aguja'})
j = mc.como_json(r)
fs = mc.ficheros(j)
check('T3 search agrupa por fichero: un grupo con sus dos aciertos y la ruta una vez',
      j.get('total') == 2 and len(fs) == 1 and len(fs[0].get('hits', [])) == 2 and
      all('path' not in h for h in fs[0]['hits']) and r.count('Agujas.pas') == 1, r[:400])

# T4: la cabecera de una lectura
r = call('delphi_read', {'path': PAS})
check('T4 read de un fichero limpio: audit=clean, sin los contadores',
      'audit=clean accents=0' in r.splitlines()[0] and 'loneLF=' not in r, r.splitlines()[0])
MIX = os.path.join(BASE, 'Mezcla.pas')
open(MIX, 'wb').write(b'unit Mezcla;\r\ninterface\nimplementation\r\nend.\r\n')
r = call('delphi_read', {'path': MIX})
check('T4 read de uno con saltos mezclados: los contadores enteros',
      'loneLF=1' in r.splitlines()[0] and 'audit=clean' not in r, r.splitlines()[0])

# T5 y T6: el eco de una escritura
r = call('delphi_edit', {'path': PAS, 'old': 'interface', 'new': 'interface // uno'})
check('T5 edit de un fichero limpio: una linea de auditoria, sin antes/despues',
      'audit=clean' in r and 'before:' not in r and 'after:' not in r, r[:400])
YA_EXISTIA = mc.catalogo()['SF_EDIT_COPIA_YA_EXISTIA']  # 'already existed (the first one of today stays)'
check('T6 la primera edicion del dia dice donde quedo la copia',
      mc.PAPELERA in r and YA_EXISTIA not in r, r[:400])
r = call('delphi_edit', {'path': PAS, 'old': 'interface // uno', 'new': 'interface // dos'})
check('T6 la segunda dice que ya existia, sin repetir la ruta',
      YA_EXISTIA in r and mc.PAPELERA not in r, r[:400])
r = call('delphi_edit', {'path': MIX, 'old': 'implementation', 'new': 'implementation // x'})
check('T5 edit de uno con saltos mezclados: antes y despues, con los contadores',
      'before:' in r and 'after:' in r and 'loneLF=' in r, r[:400])

# T7
r = call('delphi_list', {'root': BASE})
nota = mc.como_json(r).get('maskNote', '')
check('T7 LIST-009 en una linea', mc.es(nota, 'SN_LIST_DEFAULT_MASK') and len(nota) < 90, nota)

# T8: el resumen de una carpeta, por tamano
GRANDE = os.path.join(BASE, 'grande')
os.makedirs(GRANDE)
for i in range(12):
    open(os.path.join(GRANDE, 'U%02d.pas' % i), 'w', encoding='utf-8', newline='\r\n').write(
        'unit U%02d;\ninterface\nconst\n' % i +
        ''.join('  CONSTANTE_LARGA_NUMERO_%03d = %d;\n' % (k, k) for k in range(60)) +
        'implementation\nend.\n')
j = mc.como_json(call('delphi_symbols', {'path': GRANDE}))
fuera = j.get('notShown', [])
check('T8 una carpeta grande se corta por tamano y NOMBRA lo que falta (LSP-034)',
      j.get('total') == 12 and fuera and len(mc.ficheros(j, 'units')) + len(fuera) == 12 and
      all(f.endswith('.pas') and ':' not in f for f in fuera) and
      mc.es(j.get('notShownNote', ''), 'SN_SYMBOLS_DIGEST_FUERA_FMT'), json.dumps(j)[:300])
# lo que dice la nota, por su formato: '...: %d units are not in it, and "notShown" names %d of them (...'
def nota_fuera(n, nombra):
    return mc.trozo_de_formato('SN_SYMBOLS_DIGEST_FUERA_FMT', 1, n, nombra)


# (revision de la 1.13.0) notShown tiene tope: la nota dice cuantas nombra, y
# decia que las nombraba todas
check('T8 la nota dice cuantas no entraron y cuantas nombra notShown',
      nota_fuera(len(fuera), len(fuera)) in j.get('notShownNote', ''), j.get('notShownNote', ''))
# ...y con mas de las que nombra (tope 200): las cuenta todas y nombra 200
MUCHAS = os.path.join(BASE, 'muchas')
os.makedirs(MUCHAS)
for i in range(260):
    open(os.path.join(MUCHAS, 'M%03d.pas' % i), 'w', encoding='utf-8', newline='\r\n').write(
        'unit M%03d;\ninterface\nconst\n' % i +
        ''.join('  LARGA_%03d_%02d = %d;\n' % (i, k, k) for k in range(40)) +
        'implementation\nend.\n')
j = mc.como_json(call('delphi_symbols', {'path': MUCHAS}))
nota, fuera = j.get('notShownNote', ''), j.get('notShown', [])
no_entran = j.get('total', 0) - len(mc.ficheros(j, 'units'))
check('T8 con mas de 200 fuera: notShown nombra 200 y la nota lo dice (no "todas")',
      j.get('total') == 260 and len(fuera) == 200 and no_entran > 200 and
      nota_fuera(no_entran, 200) in nota, nota)
PEQUE = os.path.join(BASE, 'peque')
os.makedirs(PEQUE)
open(os.path.join(PEQUE, 'P.pas'), 'w').write('unit P;\ninterface\nconst X = 1;\nimplementation\nend.\n')
j = mc.como_json(call('delphi_symbols', {'path': PEQUE}))
check('T8 una carpeta pequena entra entera, sin notShown',
      j.get('total') == 1 and 'notShown' not in j and 'notShownNote' not in j, json.dumps(j)[:300])

# T9: el arbol entero, sin lo que el motor repite - y con lo que NO repite:
# los children de una clase y el detail de una declaracion se quedan (con dos
# constantes, quitarlos todos tambien pasaba; revision de la 1.13.0)
FAM = os.path.join(BASE, 'UFam.pas')
open(FAM, 'w', encoding='utf-8', newline='\r\n').write(
    'unit UFam;\ninterface\nconst A1 = 1;\ntype\n  TCosa = class\n  public\n'
    '    procedure Hola;\n  end;\nimplementation\nprocedure TCosa.Hola;\nbegin\nend;\nend.\n')
r = call('delphi_symbols', {'path': FAM, 'mode': 'full'}, 120)
check('T9 mode=full: con rangos, sin selectionRange repetido ni children/detail vacios',
      r.lstrip().startswith('[') and '"range"' in r and 'selectionRange' not in r and
      '"children":[]' not in r and '"detail":""' not in r, r[:300])
check('T9 ...y lo que no esta vacio se queda: los children de la clase, el detail de la declaracion',
      '"children":[{"name":"Hola"' in r and '"detail":"declaration"' in r, r[:600])
print('NOTA: T9 no mide que un selectionRange DISTINTO del range se quede: DelphiLSP '
      'los da iguales en todos los simbolos (medido el 4-oct-2026, tambien los declaration)')

# T10: nada vivo en tools/list (ni version, ni fecha, ni rutas, ni el orden):
# medido el 16-oct-2026 contra Strata, un caracter cambiado en la primera tool
# = 0 % reutilizado, y la misma lista = 100 %
TOOLS_DESPUES = srv.request('tools/list', {})['result']['tools']
otro = mc.Stdio(EXE, mc.entorno(ENTORNO), nombre='tokens-otro-cliente', t=180)
TOOLS_OTRO = otro.request('tools/list', {})['result']['tools']
otro.cierra()
UNA = json.dumps(TOOLS, ensure_ascii=False)
check('T10 tools/list identico tras las demas llamadas y en otro proceso con otro cliente',
      UNA == json.dumps(TOOLS_DESPUES, ensure_ascii=False) == json.dumps(TOOLS_OTRO, ensure_ascii=False),
      '%d / %d / %d' % (len(UNA), len(json.dumps(TOOLS_DESPUES)), len(json.dumps(TOOLS_OTRO))))

srv.cierra()
mc.borra(BASE)
mc.fin('docs-tokens battery')
