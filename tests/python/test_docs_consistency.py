"""Docs-vs-reality battery (v0.50.0-beta): the numbers the docs claim must
match what tools/list actually returns. Field 2026-08-24: an external review
found the README still saying 29/28 tools while the server registered 36 -
not a server bug, but it paints the project wrong. This battery makes that
drift a test failure.

Checks:
  - every "N tools" figure in EVERY versioned .md that describes the server as it is
    (README, QUICKSTART, the READMEs of src, ROADMAP...; the history is declared below),
    and every "N core tools" / "the other N" figure in README.md;
  - every tool has its "### `name`" section in docs/TOOLS.md, and none extra;
  - docs/CAPABILITIES.json (the generated manifest) matches tools/list.

Usage:  python tests/python/test_docs_consistency.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re
import mcp_cliente as mc
from mcp_cliente import check

REPO = mc.REPO
BASE = mc.carpeta('docscheck')
EXE = mc.copia_exe(BASE)
VAULT = os.path.join(BASE, 'vault'); os.makedirs(VAULT)
open(os.path.join(VAULT, 'MEMORY.md'), 'w').write('# MEMORY\n')

env = mc.entorno(dict({'DELPHI_MCP_ROOTS': BASE, 'DELPHI_MCP_VAULT_PATH': VAULT,
                       'DELPHI_MCP_VAULT_READONLY': '0'},  # full surface: the 3 write tools too   # vault tools registered: FULL surface
                      **mc.DESTINOS_DECLARADOS))  # ...and delphi_adb / delphi_desktop, announced with a target (B10 of 1.28)
srv = mc.Stdio(EXE, env, nombre='docs', t=60)
resp = srv.request('tools/list', {})
TOOLS = sorted(t['name'] for t in resp['result']['tools'])
# la tabla de tareas de delphi_help, la primera llamada que el manual pide
TAREAS = srv.call('delphi_help', {'command': 'tasks'})
srv.mata()

TOTAL = len(TOOLS)
VAULT_TOOLS = sorted(t for t in TOOLS if t.startswith('vault_'))
CORE = TOTAL - len(VAULT_TOOLS)
LSP_BACKED = ['delphi_symbols', 'delphi_definition', 'delphi_hover',
              'delphi_completion', 'delphi_signature', 'delphi_diagnostics',
              'delphi_references', 'delphi_rename_symbol']
NON_LSP_CORE = CORE - len(LSP_BACKED)

check('tools/list responde', TOTAL > 0, TOTAL)
check('las LSP-backed existen todas', all(t in TOOLS for t in LSP_BACKED),
      [t for t in LSP_BACKED if t not in TOOLS])

# ---- delphi_help tasks (1.10.0) -----------------------------------------
# Cada tool del servidor sale en la tabla de tareas: una tool que no esta ahi
# no la encuentra el agente que empieza por donde el manual le dice. Se
# comprobaba solo para delphi_docs, a mano; asi vale para la siguiente
fuera = [t for t in TOOLS if not re.search(r'\b%s\b' % re.escape(t), TAREAS)]
check('delphi_help tasks nombra TODAS las tools de tools/list',
      mc.abre(TAREAS, 'SN_HELP_TASKS') and not fuera, fuera or TAREAS[:200])
# ...y COPIAR un fichero tambien sale (delphi_move copy=true): la tabla decia "delete / move (rename) a file", y un
# agente (Fable 5.2, sesion de otro proyecto, 23-dic-2026) no lo encontro y copio con el sistema de ficheros
check('delphi_help tasks dice donde se copia un fichero (delphi_move, que dice copy=true en su descripcion)',
      re.search(r'(?im)^\s*\S.*\bcopy\b.*\.\.\s.*\bdelphi_move\b', TAREAS) is not None, TAREAS[:1200])

# ---- un parametro se nombra como lo publica el esquema (1.32.0) -------------
# El juez es tools/list: un texto que nombra un parametro con otras mayusculas
# (chunkSha256 por chunksha256) hace teclear a un cliente que valida contra el
# esquema un nombre que no existe. Hermes con qwen4-35b-a3b-nvfp4 perdio dos
# llamadas en delphi_upload en el completo de la 1.32.0 (8-dic-2026): 7 textos
# decian chunkSha256 y la descripcion de delphi_list includeTrash. Se miran las
# palabras camelCase de los literales de Lsp.Texts (descripciones y mensajes).
# Declarado (solo encoge): un campo de una RESPUESTA que se escribe asi y
# coincide con un parametro.
CAMPOS_DE_RESPUESTA = {'nonVisual': 'la lista de no visuales de la respuesta de preview (DSGN-069)'}
PARAMS = {}
for t in resp['result']['tools']:
    for p in (t.get('inputSchema') or {}).get('properties', {}):
        PARAMS.setdefault(p.lower(), set()).add(p)
# No ve (declarado): un nombre que empieza por mayuscula (al principio de una frase
# seria la palabra, no el parametro), uno partido entre dos literales ni los textos
# fuera de Lsp.Texts; tampoco los parametros ANIDADOS del esquema (los campos de
# items[] de delphi_designer: solo se leen los de primer nivel), ni un texto en
# minusculas frente a un parametro camelCase (la palabra que se busca lleva una
# mayuscula dentro: hoy todo el esquema va en minusculas). Revisor del diff de la
# 1.32.0.
TEXTOS = open(os.path.join(REPO, 'src', 'Server', 'Lsp.Texts.pas'), encoding='utf-8-sig', errors='replace').read()
LITERALES = [(n, lit) for n, linea in enumerate(TEXTOS.splitlines(), 1)
             for lit in re.findall(r"'((?:[^']|'')*)'", linea)]
PALABRAS = [(n, w) for n, lit in LITERALES for w in re.findall(r'\b[a-z][a-z0-9]*[A-Z][A-Za-z0-9]*\b', lit)]
mal = ['%s:%d' % (w, n) for n, w in PALABRAS
       if w.lower() in PARAMS and w not in PARAMS[w.lower()] and w not in CAMPOS_DE_RESPUESTA]
check('ningun texto de Lsp.Texts nombra un parametro con otras mayusculas que tools/list (%d parametros, '
      '%d literales)' % (len(PARAMS), len(LITERALES)), len(PARAMS) > 100 and len(LITERALES) > 5000 and not mal, mal)
# el control positivo: lo declarado lo encuentra EL MISMO escaner dentro de un literal (si dejara de
# leerlos, el de arriba daria verde en vacio; revisor del diff de la 1.32.0)
VISTAS = {w for _, w in PALABRAS}
check('lo declarado lo ve el mismo escaner en un literal y sigue coincidiendo con un parametro',
      all(k in VISTAS and k.lower() in PARAMS for k in CAMPOS_DE_RESPUESTA), sorted(CAMPOS_DE_RESPUESTA))

# ---- "N tools" en todos los .md de hoy -------------------------------------
# Solo se miraba el README: con delphi_db y delphi_api (1.29) el README decia 44
# y src/README.md, src/Server/README.md y ROADMAP.md seguian en 42 (David lo vio,
# 9-nov-2026). Ahora todo .md versionado, salvo la HISTORIA, declarada aqui y que
# solo encoge: lo que cuenta lo que habia en una version pasada no se reescribe.
HISTORIA = ('CHANGELOG.md', 'docs/changelog/',
            'docs/REVIEW-2026-08.md',      # foto de la 0.56.0-beta, guardada como historia
            'docs/TOOL-DESCRIPTIONS.md')   # tablas medidas de cada pasada, con su version
import subprocess
VIGENTES = [f for f in subprocess.run(['git', '-C', REPO, 'ls-files', '*.md'], capture_output=True,
                                      text=True).stdout.split('\n')
            if f and not f.startswith(HISTORIA)]
check('hay .md vigentes que mirar (git ls-files)', 'README.md' in VIGENTES and len(VIGENTES) > 5, VIGENTES[:8])
for doc in VIGENTES:
    texto = open(os.path.join(REPO, doc), encoding='utf-8').read()
    for m in re.finditer(r'\b(\d+) tools\b', texto):
        n = int(m.group(1))
        check('%s "%d tools" == %d reales' % (doc, n, TOTAL), n == TOTAL,
              texto[max(0, m.start() - 60):m.end() + 20])

# ---- README ------------------------------------------------------------
readme = open(os.path.join(REPO, 'README.md'), encoding='utf-8').read()
for m in re.finditer(r'\b(\d+) core tools\b', readme):
    n = int(m.group(1))
    check('README "%d core tools" == %d' % (n, CORE), n == CORE,
          readme[max(0, m.start() - 60):m.end() + 20])
for m in re.finditer(r'the other (\d+)\b', readme):
    n = int(m.group(1))
    ok = n in (TOTAL - len(LSP_BACKED), NON_LSP_CORE)
    check('README "the other %d" cuadra (no-LSP: %d con vault, %d core)' %
          (n, TOTAL - len(LSP_BACKED), NON_LSP_CORE), ok,
          readme[max(0, m.start() - 60):m.end() + 20])
check('README nombra los %d vault_* como opcionales' % len(VAULT_TOOLS),
      bool(VAULT_TOOLS) and ('%d optional `vault_*`' % len(VAULT_TOOLS)) in readme, VAULT_TOOLS)

# ---- TOOLS.md ----------------------------------------------------------
toolsmd = open(os.path.join(REPO, 'docs', 'TOOLS.md'), encoding='utf-8').read()
documented = sorted(set(re.findall(r'^### `([a-z_]+)`', toolsmd, re.M)))
missing = [t for t in TOOLS if t not in documented]
extra = [t for t in documented if t not in TOOLS]
check('TOOLS.md documenta TODAS las tools', not missing, missing)
check('TOOLS.md no documenta tools inexistentes', not extra, extra)
# ...y el CONTRATO de cada una (description + tabla de parametros) es el bloque
# que genera scripts/tools_md.py desde tools/list: medido el 28-sep-2026, a
# mano, 35 de 41 descripciones y 127 parametros decian otra cosa que el
# servidor y 4 parametros faltaban, sin que ninguna bateria lo viera
import sys
sys.path.insert(0, os.path.join(REPO, 'scripts'))
import tools_md
TOOLS_FULL = resp['result']['tools']
sin_bloque = [t['name'] for t in TOOLS_FULL if tools_md.bloque_en(toolsmd, t['name']) is None]
check('TOOLS.md: cada tool tiene su bloque de contrato generado (scripts/tools_md.py)',
      not sin_bloque, sin_bloque)
drift = [t['name'] for t in TOOLS_FULL
         if tools_md.bloque_en(toolsmd, t['name']) not in (None, tools_md.render(t))]
check('TOOLS.md: ningun bloque de contrato difiere del tools/list vivo (python scripts/tools_md.py)',
      not drift, drift)
# ...y la cabecera: la columna Required y la lista de alias, compuestas de la tabla del fuente y del
# tools/list (A10 y A11 de la auditoria externa de la 1.35: la lista, a mano, tenia 28 de 30 alias y
# nombraba otra unidad); y ningun grupo "(read-write only)" con una tool que no lo es (A18: delphi_help,
# de lectura, y delphi_test, mixta, vivian bajo uno)
check('TOOLS.md: el bloque de alias es el que compone scripts/tools_md.py (tabla del fuente + tools/list)',
      tools_md.bloque_alias_en(toolsmd) == tools_md.bloque_alias(TOOLS_FULL),
      (tools_md.bloque_alias_en(toolsmd) or 'sin marcas')[:200])
mienten = tools_md.grupos_que_mienten(toolsmd, TOOLS_FULL)
check('TOOLS.md: un grupo "(read-write only)" solo tiene tools read-write (_meta.access)', not mienten, mienten)
# el control: el mismo juez ve un grupo que miente (si dejara de leer los grupos, el de arriba daria verde en vacio)
check('...y el juez de los grupos ve uno que miente (control)',
      tools_md.grupos_que_mienten('## X  (read-write only)\n\n### `delphi_help`\n', TOOLS_FULL)
      == ['X  (read-write only): delphi_help (read-only)'])

# ---- CAPABILITIES.json -------------------------------------------------
cap_path = os.path.join(REPO, 'docs', 'CAPABILITIES.json')
check('docs/CAPABILITIES.json existe', os.path.exists(cap_path))
if os.path.exists(cap_path):
    cap = json.load(open(cap_path, encoding='utf-8'))
    check('manifest: total', cap.get('tools') == TOTAL, cap.get('tools'))
    check('manifest: lista identica a tools/list',
          sorted(cap.get('toolNames', [])) == TOOLS,
          [t for t in TOOLS if t not in cap.get('toolNames', [])])
    check('manifest: core/optional', cap.get('coreTools') == CORE and
          cap.get('optionalTools') == len(VAULT_TOOLS), cap)
    check('manifest: lspBacked', sorted(cap.get('lspBacked', [])) == sorted(LSP_BACKED), cap.get('lspBacked'))
    # el mapa access del manifiesto es el anuncio vivo (nadie lo media; r11c H7)
    vivo = {t['name']: (t.get('_meta') or {}).get('access') for t in resp['result']['tools']}
    check('manifest: access == _meta.access de tools/list', cap.get('access') == vivo,
          [k for k in vivo if cap.get('access', {}).get(k) != vivo[k]])

mc.fin('docs consistency')
