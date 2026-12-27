# -*- coding: utf-8 -*-
"""Static docs gate - NO server executable needed (hermes' P2.10: the old
docs battery mixed static checks with launching the EXE, so a Linux CI box
failed before checking a single doc).

The tool census comes from docs/CAPABILITIES.json (the generated manifest).
The LIVE battery (test_docs_consistency.py) keeps proving that the manifest
matches the real tools/list of the built exe; this one proves the DOCS match
the manifest. It needs no server, but it needs Windows: it imports
mcp_cliente, which imports winreg (A15 of the external audit of 1.35):

  - every "N tools" / "N core tools" / "the other N" figure in README.md;
  - every manifest tool has its section in docs/TOOLS.md, and none extra;
  - CHANGELOG's newest entry matches src/Lsp.Texts.pas SERVER_VERSION;
  - CHANGELOG.md holds only the minor line in course, and its index links
    every docs/changelog/*.md (and nothing that does not exist);
  - tests/ compiles without SyntaxWarnings (Python 3.12+ escape hygiene).

Usage:  python tests/test_docs_static.py
"""
import json, os, re, glob, warnings, py_compile, subprocess
# 'mc' es aqui el match del CHANGELOG: el modulo entra por sus nombres
from mcp_cliente import check, fin, nombres_del_usuario

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..'))


cap_path = os.path.join(REPO, 'docs', 'CAPABILITIES.json')
check('docs/CAPABILITIES.json existe', os.path.exists(cap_path))
if not os.path.exists(cap_path):
    fin('docs static')

cap = json.load(open(cap_path, encoding='utf-8'))
TOOLS = sorted(cap.get('toolNames', []))
TOTAL = len(TOOLS)
VAULT_TOOLS = sorted(t for t in TOOLS if t.startswith('vault_'))
CORE = TOTAL - len(VAULT_TOOLS)
LSP_BACKED = sorted(cap.get('lspBacked', []))
NON_LSP_CORE = CORE - len(LSP_BACKED)

check('manifest coherente consigo mismo',
      cap.get('tools') == TOTAL and cap.get('coreTools') == CORE and
      cap.get('optionalTools') == len(VAULT_TOOLS),
      {k: cap.get(k) for k in ('tools', 'coreTools', 'optionalTools')})

# ---- README ------------------------------------------------------------
readme = open(os.path.join(REPO, 'README.md'), encoding='utf-8').read()
for m in re.finditer(r'\b(\d+) tools\b', readme):
    n = int(m.group(1))
    check('README "%d tools" == %d del manifest' % (n, TOTAL), n == TOTAL,
          readme[max(0, m.start() - 60):m.end() + 20])
for m in re.finditer(r'\b(\d+) core tools\b', readme):
    n = int(m.group(1))
    check('README "%d core tools" == %d' % (n, CORE), n == CORE,
          readme[max(0, m.start() - 60):m.end() + 20])
for m in re.finditer(r'the other (\d+)\b', readme):
    n = int(m.group(1))
    ok = n in (TOTAL - len(LSP_BACKED), NON_LSP_CORE)
    check('README "the other %d" cuadra' % n, ok,
          readme[max(0, m.start() - 60):m.end() + 20])
check('README nombra los %d vault_* como opcionales' % len(VAULT_TOOLS),
      bool(VAULT_TOOLS) and ('%d optional `vault_*`' % len(VAULT_TOOLS)) in readme, VAULT_TOOLS)

# ---- lo que se publica no nombra proyectos internos nuestros -----------
# David, 21-oct-2026 ("eso debe convertirse en regla"): una entrada nombraba el
# exe de un proyecto interno. UNA lista con nombre, vigilada: el caso se cuenta
# de forma generica ("un proyecto real", "<proyecto>.<OutputExt>"). David,
# 30-oct-2026: "ni nombrarlo, ningun proyecto interno". Solo miraba el CHANGELOG y
# el nombre seguia en 22 ficheros, codigo incluido: ahora, TODO lo versionado. La
# lista es privada (una bateria publica no puede nombrarlos): sin ella, no se mide.
INTERNOS_F = os.environ.get('DELPHI_MCP_NOMBRES_INTERNOS',
                            'D:/Vaults/AI-Memory/projects/lsp-mcp-server/nombres-internos.txt')
VERSIONADOS = subprocess.run(['git', '-C', REPO, 'ls-files'], capture_output=True, text=True).stdout.split('\n')
VERSIONADOS = [f for f in VERSIONADOS if f and os.path.isfile(os.path.join(REPO, f))]
if os.path.exists(INTERNOS_F):
    INTERNOS = [n.strip().lower().encode() for n in open(INTERNOS_F, encoding='utf-8') if n.strip()]
    nombrados = [f for f in VERSIONADOS if any(n in open(os.path.join(REPO, f), 'rb').read().lower() for n in INTERNOS)]
    check('lo versionado no nombra proyectos internos nuestros (%d nombres, %d ficheros)' % (len(INTERNOS), len(VERSIONADOS)),
          INTERNOS and not nombrados, nombrados)
else:
    print('NOTA: sin la lista privada de nombres internos no se mide que el repo no los nombre')
# ...ni una direccion de la red en lo que se lee (192.0.2.x es la de los ejemplos)
IP_PRIVADA = re.compile(rb'192\.168\.\d+\.\d+')
las_ip = [f for f in VERSIONADOS if IP_PRIVADA.search(open(os.path.join(REPO, f), 'rb').read())]
check('lo versionado no lleva direcciones de la red (192.168.x.x)', not las_ip, las_ip)
# ...ni el usuario de Windows de quien la pasa (David, 3-nov-2026: "no me gusta"):
# su nombre y su alias 8.3 los da Windows, no una lista (nombres_del_usuario)
USUARIO = nombres_del_usuario()
con_usuario = [f for f in VERSIONADOS if any(n in open(os.path.join(REPO, f), 'rb').read().lower() for n in USUARIO)]
check('lo versionado no lleva el usuario de Windows de quien la pasa', USUARIO and not con_usuario, con_usuario)

# ---- TOOLS.md ----------------------------------------------------------
toolsmd = open(os.path.join(REPO, 'docs', 'TOOLS.md'), encoding='utf-8').read()
documented = sorted(set(re.findall(r'^### `([a-z_]+)`', toolsmd, re.M)))
missing = [t for t in TOOLS if t not in documented]
extra = [t for t in documented if t not in TOOLS]
check('TOOLS.md documenta TODAS las tools del manifest', not missing, missing)
check('TOOLS.md no documenta tools inexistentes', not extra, extra)

# ---- CHANGELOG vs SERVER_VERSION ---------------------------------------
texts = open(os.path.join(REPO, 'src', 'Server', 'Lsp.Texts.pas'), encoding='utf-8').read()
mv = re.search(r"SERVER_VERSION = '([^']+)'", texts)
ch = open(os.path.join(REPO, 'CHANGELOG.md'), encoding='utf-8').read()
mc = re.search(r'^## \[([^\]]+)\] - ', ch, re.M)
# con una linea nueva recien abierta (solo [Unreleased]) la version mas reciente
# es la primera de la linea anterior, entera en docs/changelog/<linea>.md: el
# primer enlace de "Earlier versions" (CHANGELOG por linea; 21-oct-2026)
if not mc:
    ml = re.search(r'^- \[[^\]]+\]\((docs/changelog/[^)]+)\)', ch, re.M)
    if ml:
        mc = re.search(r'^## \[([^\]]+)\] - ',
                       open(os.path.join(REPO, ml.group(1)), encoding='utf-8').read(), re.M)


def de_esa(publicada):
    """Lo que dice el servidor frente a la ultima PUBLICADA que dice un documento: la misma, o - una candidata,
    1.39.0-r2 - una posterior. Publicar con ese apellido no lo deja release_check."""
    num = lambda v: tuple(int(n) for n in re.findall(r'\d+', v.split('-')[0]))
    dice = mv.group(1) if mv else ''
    return num(dice) > num(publicada) if re.fullmatch(r'\d+\.\d+\.\d+-r\d+', dice) else dice == publicada


check('CHANGELOG mas reciente == SERVER_VERSION, o una candidata de la que viene (%s)' % (mv and mv.group(1)),
      bool(mv and mc) and de_esa(mc.group(1)),
      (mv and mv.group(1), mc and mc.group(1)))
# el badge de descarga del README es ESTATICO desde la 1.20.0: el dinamico de
# shields.io preguntaba a la API de GitHub en cada visita y pintaba "Unable to
# select next GitHub token from pool" cuando se le agotaban (David, 16-oct). La
# version escrita es una copia: este check la ata a SERVER_VERSION en el ritual
mb = re.search(r'img\.shields\.io/badge/download-v([0-9.]+)-', readme)
check('el badge de descarga del README == SERVER_VERSION, o una candidata de la que viene (%s)' % (mv and mv.group(1)),
      bool(mv and mb) and de_esa(mb.group(1)),
      (mv and mv.group(1), mb and mb.group(1)))

# ---- CHANGELOG por linea menor ------------------------------------------
# CHANGELOG.md lleva SOLO la linea menor en curso; cada linea anterior vive
# entera en docs/changelog/<linea>.md y el indice del final la enlaza (David,
# 9-oct-2026: "No recortes entradas solo separa en ficheros historicos"). Se
# hizo en el ritual de la 1.18.0 como tarea de aquel ritual, no como paso
# fijo, y en la 1.19.0 la linea 1.18 entera se quedo dentro: ninguna puerta
# lo miraba (David lo vio el 15-oct). [Unreleased] no lleva fecha y no cuenta.
if mv:
    # (una candidata, 1.39.0-r2, no ha abierto su linea: la anterior sale de aqui al publicar)
    dice = mc.group(1) if mc and '-' in mv.group(1) else mv.group(1)
    linea = '.'.join(dice.split('.')[:2])
    ajenas = [v for v in re.findall(r'^## \[([^\]]+)\] - ', ch, re.M)
              if '.'.join(v.split('.')[:2]) != linea]
    check('CHANGELOG.md solo lleva la linea en curso (%s); las anteriores, en docs/changelog' % linea,
          not ajenas, ajenas)
indice = re.findall(r'^- \[[^\]]+\]\((docs/changelog/[^)]+)\)', ch, re.M)
faltan = [f for f in indice if not os.path.exists(os.path.join(REPO, f))]
sin_indice = sorted('docs/changelog/' + os.path.basename(f)
                    for f in glob.glob(os.path.join(REPO, 'docs', 'changelog', '*.md'))
                    if 'docs/changelog/' + os.path.basename(f) not in indice)
check('el indice del CHANGELOG enlaza cada docs/changelog/*.md y cada enlace existe',
      bool(indice) and not faltan and not sin_indice, {'faltan': faltan, 'sin indice': sin_indice})

# ---- get-sdk: una vez por MAQUINA destino, y quien dice si ya esta ------
# 1.20.1: los textos daban el paso ("get-sdk once") sin nombrar la llamada
# que dice si ya esta hecho; Hermes lo repitio el 14-oct con el SDK ya traido
# y el 17-oct lo volvio a proponer tras compactar. Cada texto que manda hacer
# get-sdk nombra command=platforms y dice que no es por proyecto.
def constante(nombre):
    m = re.search(r'^  %s =\r?\n(.*?);\r?$' % re.escape(nombre), texts, re.S | re.M)
    return m.group(1) if m else ''


skill_md = open(os.path.join(REPO, 'skills', 'SKILL.md'), encoding='utf-8').read()
paso = skill_md[skill_md.find('`get-sdk`'):skill_md.find('`get-sdk`') + 400]
for donde, t in (('SD_PASERVER', constante('SD_PASERVER')), ('SP_BUILD_PLATFORM', constante('SP_BUILD_PLATFORM')),
                 ('SKILL.md', paso)):
    plano = re.sub(r"'\s*\+\s*'", '', t).replace("''", "'")
    check('get-sdk en %s: una vez por maquina destino (no por proyecto) y command=platforms dice si ya esta' % donde,
          'get-sdk' in plano and 'platforms' in plano and 'not per project' in plano.replace('\n', ' '), plano[:300])

# ---- settings.example.ini vs docs/CONFIGURATION.md --------------------
# Operator rule (2026-09-01): the docs are PART of every repo update - and
# they get forgotten. So it is a gate: every section and every ACTIVE key of
# settings.example.ini must be mentioned in the configuration reference. It
# lived in the README until 2026-10-11, when the reference moved to its own
# file (David: thin the README and link to docs); the rule moved with it.
config_md = open(os.path.join(REPO, 'docs', 'CONFIGURATION.md'), encoding='utf-8').read()
ini_text = open(os.path.join(REPO, 'settings.example.ini'), encoding='utf-8').read()
need = set()
for ln in ini_text.splitlines():
    s = ln.strip()
    m = re.match(r'\[([A-Za-z0-9_.<>]+)\]', s)
    if m:
        need.add(m.group(1).split('.')[0])
        continue
    m = re.match(r'([A-Za-z][A-Za-z0-9_]*)=', s)
    if m:
        need.add(m.group(1))
# (revisor de baterias, 18-oct-2026) por PALABRA: 'Roots' se encontraba
# dentro de 'ReadOnlyRoots' y una clave sin documentar pasaba
missing_cfg = sorted(k for k in need if not re.search(r'\b' + re.escape(k) + r'\b', config_md))
check('docs/CONFIGURATION.md menciona TODA seccion y clave activa de settings.example.ini '
      '(regla: la documentacion forma parte de cada actualizacion)',
      not missing_cfg, missing_cfg)

# ---- Python escape hygiene ---------------------------------------------
warnings.simplefilter('error', SyntaxWarning)
bad = []
for f in glob.glob(os.path.join(HERE, '*.py')):
    try:
        py_compile.compile(f, doraise=True)
    except Exception:
        bad.append(os.path.basename(f))
check('tests/ compila sin SyntaxWarnings', not bad, bad)

# ---- el veredicto del arnes -------------------------------------------
# Una bateria que no mide nada no sale verde (26-sep-2026): se prueba con
# dos baterias de una linea, sin servidor.
import subprocess, sys  # noqa: E402
vacia = subprocess.run([sys.executable, '-c', 'import mcp_cliente as mc; mc.fin("vacia")'],
                       cwd=HERE, capture_output=True, text=True, timeout=60)
check('arnes: una bateria con 0 checks sale ROJA',
      vacia.returncode == 1 and 'FAIL' in vacia.stdout, vacia.stdout[-200:])
dicha = subprocess.run([sys.executable, '-c',
                        'import mcp_cliente as mc; mc.fin("vacia", sin_checks="aqui no hay nada")'],
                       cwd=HERE, capture_output=True, text=True, timeout=60)
import mcp_cliente as _mc  # noqa: E402
check('arnes: ...salvo que diga por que (sin_checks), y lo deja escrito',
      dicha.returncode == 0 and _mc.sin_checks_de(dicha.stdout), dicha.stdout[-200:])
# ...y lo dice TAMBIEN con checks ya contados: un autocontrol antes del salto (test_clase_homonima_136, H1b antes
# de saber si TeeGrid esta) se comia el motivo, y la bateria que salto lo que venia a medir salia verde sin decirlo
# (E02 de la auditoria diferencial de la 1.36.1; ROJO contra el mcp_cliente de la 1.36.1)
con_uno = subprocess.run([sys.executable, '-c', 'import mcp_cliente as mc; mc.check("uno", True); '
                          'mc.fin("con uno", sin_checks="se salta el resto")'],
                         cwd=HERE, capture_output=True, text=True, timeout=60)
check('arnes: ...y con checks ya contados tambien dice por que salto (E02 de la 1.36.1)',
      con_uno.returncode == 0 and _mc.sin_checks_de(con_uno.stdout) and 'se salta el resto' in con_uno.stdout,
      con_uno.stdout[-200:])
check('arnes: la marca se LEE como se escribe (una linea que empieza por ella), '
      'no en cualquier parte: una respuesta que la citase no vale',
      _mc.sin_checks_de('x\n' + _mc.SIN_CHECKS + ' motivo\n') and
      not _mc.sin_checks_de('  PASS algo que cita ' + _mc.SIN_CHECKS + ' por dentro'), '')

fin('docs static')
