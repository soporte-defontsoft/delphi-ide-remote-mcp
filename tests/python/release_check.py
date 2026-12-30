# -*- coding: utf-8 -*-
"""Release gate (hermes' P0.2): ONE command that refuses to bless a release
unless every version source agrees, the full regression is green, and the
artifact is packaged with its SHA-256.

Verifies, in order:
  1. SERVER_VERSION (src/Lsp.Texts.pas) == CHANGELOG newest entry;
  2. the .dproj VerInfo FileVersion/ProductVersion match (X.Y.0.0 for
     vX.Y.0-beta) and VerInfo is enabled for Windows builds;
  3. the built exe EMBEDS that version (read via the Windows version API);
  4. docs/CAPABILITIES.json is coherent (count == list length);
  4b. skills/SKILL.md carries the mark of this version: the docs that teach
     the contract were reread against its CHANGELOG;
  5. the full regression (tests/python/run_all.py) ends with 0 failures;
  6. packages DelphiLspMcp-v<version>-win64.zip and prints its SHA-256 -
     with every binary built from the code it publishes, and no member
     carrying the Windows user of the machine that built it; with
     --skip-regression (the run whose zip is published, on the Release
     commit) the git tree must be clean: the zip is built from the working
     folder, so nothing outside the commit that gets tagged may be in it.

Writes release-check.json next to the zip with everything a publisher (or a
verifying agent) needs: version, commit, checks, artifact, sha256.

Usage:  python tests/python/release_check.py [--skip-regression] [-j N]

-j N: the regression N batteries at a time (tests/python/run_all.py -j)
"""
import ctypes, hashlib, json, os, re, subprocess, sys, zipfile, time
import mcp_cliente as mc  # FUENTES_DE / binario_rancio, los nombradores de la papelera y del temporal

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = mc.REPO
OUT = os.path.join(REPO, 'release-out')

fails = []


def check(name, ok, detail=''):
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else ' -- %s' % detail))
    if not ok:
        fails.append(name)


# 1) SERVER_VERSION vs CHANGELOG
texts = open(os.path.join(REPO, 'src', 'Server', 'Lsp.Texts.pas'), encoding='utf-8').read()
ver = re.search(r"SERVER_VERSION = '([^']+)'", texts).group(1)
ch = open(os.path.join(REPO, 'CHANGELOG.md'), encoding='utf-8').read()
# la PRIMERA cabecera, con fecha o sin ella: la 1.39.0 y la 1.40.0 se publicaron con un [Unreleased] vacio encima
head = re.search(r'^## \[([^\]]+)\]', ch, re.M).group(1)
check('SERVER_VERSION == CHANGELOG head (%s)' % ver, ver == head, head)
check('SERVER_VERSION no es la de una candidata', re.fullmatch(r'\d+\.\d+\.\d+', ver), ver)

m = re.match(r'^(\d+)\.(\d+)\.(\d+)', ver)
winver = '%s.%s.%s.0' % m.groups()

# 2) .dproj VerInfo
dproj = open(os.path.join(REPO, 'src', 'Server', 'DelphiLspMcp.dproj'), encoding='utf-8').read()
check('.dproj FileVersion == %s' % winver,
      ('FileVersion=%s;' % winver) in dproj and ('ProductVersion=%s' % winver) in dproj,
      re.search(r'FileVersion=([\d.]+)', dproj).group(1))
check('.dproj embeds VERSIONINFO for Windows',
      dproj.count('<VerInfo_IncludeVerInfo>true</VerInfo_IncludeVerInfo>') >= 3)

# 3) built exe embeds it
exe = os.path.join(REPO, 'src', 'Server', 'Compiled', 'Win64', 'Release', 'DelphiLspMcp.exe')
check('built exe exists', os.path.exists(exe), exe)


# ...y no mas viejo que sus fuentes: con un build FALLIDO el exe de antes
# seguia ahi y las 86 baterias salieron en verde probando el codigo de
# ayer (medido el 27-sep-2026: E2034 en Lsp.Scaffold y la puerta dijo OK).
# Sus fuentes, de la tabla de mc (con los .inc de protocolo de sus ayudantes)
if os.path.exists(exe):
    _rancio = mc.binario_rancio(mc.EXE_COMPILADO)
    check('built exe not older than its sources', not _rancio,
          _rancio + ': run BuildGroup.bat quiet build Release')


def exe_version(path):
    size = ctypes.windll.version.GetFileVersionInfoSizeW(path, None)
    if not size:
        return ''
    data = ctypes.create_string_buffer(size)
    ctypes.windll.version.GetFileVersionInfoW(path, 0, size, data)
    val = ctypes.c_void_p()
    vlen = ctypes.c_uint()
    if not ctypes.windll.version.VerQueryValueW(data, '\\', ctypes.byref(val), ctypes.byref(vlen)):
        return ''
    class VSFI(ctypes.Structure):
        _fields_ = [('Signature', ctypes.c_uint32), ('StrucVersion', ctypes.c_uint32),
                    ('MS', ctypes.c_uint32), ('LS', ctypes.c_uint32)] + \
                   [('r%d' % i, ctypes.c_uint32) for i in range(9)]
    fi = ctypes.cast(val, ctypes.POINTER(VSFI)).contents
    return '%d.%d.%d.%d' % (fi.MS >> 16, fi.MS & 0xFFFF, fi.LS >> 16, fi.LS & 0xFFFF)


ev = exe_version(exe) if os.path.exists(exe) else ''
check('exe VERSIONINFO == %s' % winver, ev == winver, ev or '(sin VERSIONINFO)')

# 4) CAPABILITIES coherent
cap = json.load(open(os.path.join(REPO, 'docs', 'CAPABILITIES.json'), encoding='utf-8'))
check('CAPABILITIES coherent', cap.get('tools') == len(cap.get('toolNames', [])), cap.get('tools'))
# ...y de ESTA version: decia 1.5.0 en los tags v1.5.1 a v1.6.2, porque solo
# se miraba la cuenta de tools (septima revision)
check('CAPABILITIES version == %s' % ver, cap.get('version') == ver, cap.get('version'))

# 4b) Lo que ENSENA el contrato se relee en cada version (David, 6-oct-2026:
# "hay que incluirlos en las revisiones o se nos desactualizan"). Los
# revisores leen el diff, y skills/SKILL.md, las filas de tools del README y
# QUICKSTART.md solo entran en el si alguien se acuerda: SKILL.md llevaba dos
# versiones sin releer, y la 1.16.0 lo encontro con su flujo de Linux
# compilando Linux64 sin declararla (BUILD-046) y el README diciendo que
# delphi_test corre Win64 por defecto. La marca del final de SKILL.md la pone
# quien los ha releido contra el CHANGELOG de ESTA version.
skill = open(os.path.join(REPO, 'skills', 'SKILL.md'), encoding='utf-8').read()
marca = re.search(r'<!-- contract reviewed: v([^ ]+) -->', skill)
check('skills/SKILL.md reviewed for v%s' % ver, bool(marca) and marca.group(1) == ver,
      'reread skills/SKILL.md, the tool rows of README.md and QUICKSTART.md against the '
      'CHANGELOG of v%s, fix what they still teach the old way, then end SKILL.md with '
      '<!-- contract reviewed: v%s -->' % (ver, ver))

# 5) full regression
# "0 fallos" como CAMPO del resumen: como subcadena casaba con 10, 20 o 100 fallos
# (revisor de baterias de la 1.27)
LIMPIA = re.compile(r'\|\s*0 fallos\s*\|')
# ...y lo que run_all dice de una pasada que no vale para publicar aunque salga verde
PEGAS = (mc.MIDIERON_MENOS, mc.NO_CORRIERON, mc.SIN_SUITE_ANTERIOR)
# las que leen los documentos que viajan en el zip
DE_LOS_DOCUMENTOS = ('test_docs_static', 'test_docs_consistency', 'test_docs_tokens', 'test_ejemplos_conexiones_129')
if '--skip-regression' in sys.argv:
    # saltarla solo vale si la ULTIMA regresion completa (su regression.log) salio
    # limpia y es posterior al exe: un salto a ciegas acababa en "OK - listo para
    # taggear y publicar" (revisor de baterias de la 1.27). El ritual la salta
    # tras un release_check completo del mismo build
    log = os.path.join(OUT, 'regression.log')
    previa = ''
    salida = ''
    if os.path.exists(log):
        salida = open(log, encoding='utf-8', errors='replace').read()
        # la ULTIMA linea de resumen, como el returncode de abajo (leia la primera: con dos salidas pegadas, cada
        # mitad del veredicto era de una; revisor del paisaje, ronda 4)
        previa = ([l for l in salida.splitlines() if l.startswith('== ') and 'baterias' in l] or [''])[-1]
    fresca = os.path.exists(log) and os.path.exists(exe) and os.path.getmtime(log) >= os.path.getmtime(exe)
    # ...y su CODIGO de salida, el veredicto de run_all: una roja de Traceback (sin
    # FAIL) o el FAIL atomos, que va DETRAS del resumen, dejan '| 0 fallos |' y salen
    # con 1 (revisor del arnes de la 1.35)
    # (el ULTIMO: un regression.log con dos salidas pegadas tomaba el primero; L7 de la revision 3 de la 1.35)
    rc_previa = re.findall(r'^--- returncode: (-?\d+) ---$', salida, re.M)
    # ...y sin verdes que midieron mucho menos que la suite anterior: una con su nucleo saltado no es verde
    check('regression skipped: the last full run is green and newer than the exe (%s)' % (previa or 'none'),
          fresca and bool(LIMPIA.search(previa)) and bool(rc_previa) and rc_previa[-1] == '0'
          and not any(m in salida for m in PEGAS),
          'run the full release_check first (no regression.log of this build, or not green, or a green that '
          'measured much less than the previous full run, or batteries of the previous full run that did not run, '
          'or no previous full run to compare with)')
    # ...y corrio LAS BATERIAS de hoy: su inventario (nombres y bytes de tests\*.py) se imprimia y no se miraba; una
    # cambiada por otra, o editada despues de la pasada, reutilizaba el log (D07 de la auditoria diferencial de la
    # 1.36.0, medido). Los BYTES que prueba se cotejan con el zip, abajo (6d)
    _inventario = mc.inventario_sin_reutilizar(salida)
    check('regression skipped: the last full run ran the very batteries of today (names and bytes)',
          not _inventario, _inventario + ' - run the full release_check')
    # ...y los documentos, que viajan en el zip y se escriben DESPUES de la pasada entera (el README lleva su cuenta):
    # las baterias que los leen, otra vez. Un README que test_docs_static niega se publicaba sin medir (revisor de
    # baterias de la 1.38)
    for _b in DE_LOS_DOCUMENTOS:
        _r = subprocess.run([sys.executable, os.path.join(HERE, _b + '.py')], capture_output=True, text=True,
                            encoding='utf-8', errors='replace')
        check('documents: %s' % _b, _r.returncode == 0,
              '; '.join(l.strip()[:300] for l in (_r.stdout or '').splitlines() if l.lstrip().startswith('FAIL')))
    reg_line = 'SKIPPED (last full run: %s)' % (previa or 'none')
else:
    _tandas = sys.argv[sys.argv.index('-j'):][:2] if '-j' in sys.argv else []
    r = subprocess.run([sys.executable, os.path.join(HERE, 'run_all.py')] + _tandas,
                       capture_output=True, text=True, encoding='utf-8', errors='replace')
    # La linea de RESUMEN, no la ultima: con rojas la suite imprime detras el
    # detalle de cada fallo, y "la ultima linea" era entonces UNO de los FAIL -
    # el gate contestaba con un fallo suelto y escondia cuantas baterias y
    # cuantos checks habian caido (medido el 2026-09-21: imposible
    # diagnosticar una roja intermitente). Y la salida ENTERA se guarda.
    salida = r.stdout or ''
    _lineas = salida.strip().splitlines()
    reg_line = next((l for l in _lineas if l.startswith('== ') and 'baterias' in l),
                    _lineas[-1] if _lineas else '')
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, 'regression.log'), 'w', encoding='utf-8') as _f:
        _f.write((r.stdout or '') + ('\n--- stderr ---\n' + r.stderr if r.stderr else '') +
                 '\n--- returncode: %d ---\n' % r.returncode)
    for _l in _lineas:
        if _l.lstrip().startswith('FAIL') or _l.startswith('FALLA') or _l.startswith('--- '):
            print('   ', _l[:240])
    check('regression green (%s)' % reg_line, r.returncode == 0 and bool(LIMPIA.search(reg_line))
          and not any(m in salida for m in PEGAS),
          (reg_line or r.stderr[-200:] if r.stderr else '') +
          (' - and greens that measured much less than the previous full run: look at them'
           if mc.MIDIERON_MENOS in (r.stdout or '') else '') +
          (' - and batteries of the previous full run that did not run: look at them (F18)'
           if mc.NO_CORRIERON in (r.stdout or '') else '') +
          (' - and there is no previous full run to compare with (tests/python/.tiempos_run_all.json): run it again'
           if mc.SIN_SUITE_ANTERIOR in (r.stdout or '') else ''))

# 6) package + sha256
commit = subprocess.run(['git', 'rev-parse', 'HEAD'], cwd=REPO, capture_output=True,
                        text=True).stdout.strip()
# 6-) el arbol de git (D2 de la 1.35, Z7#1b de los revisores; David: "si, adelante"): el zip se
# arma de la CARPETA de trabajo, no del commit que se etiqueta, y un cambio sin commit viajaba en
# el publicado sin estar en el tag. En la pasada que da el zip publicado (--skip-regression, sobre
# el commit Release) ha de estar limpio; en la completa (la subida de version aun sin commit) se
# dice como nota, sin fallar: el orden del ritual no cambia
_estado = subprocess.run(['git', 'status', '--porcelain', '--untracked-files=all'], cwd=REPO,
                         capture_output=True, text=True)
sucios = [l[3:] for l in _estado.stdout.splitlines() if l.strip()]
if '--skip-regression' in sys.argv:
    check('git tree clean (the published zip is built from the working folder: nothing outside the commit '
          'to tag may go in it)', _estado.returncode == 0 and not sucios,
          (sucios[:20] if sucios else _estado.stderr.strip()[-200:]))
elif sucios:
    print('NOTE git tree not clean (fine before the Release commit; the --skip-regression run that builds '
          'the published zip requires it clean): ' + ', '.join(sucios[:20]))
# 6a) Una version con tag YA se publico: su zip no se rehace. El gate corre
# entre versiones con el numero de la anterior y pisaba el artefacto de la
# 1.6.2 con codigo a medias (quinta revision). El paquete se arma igual, para
# comprobar su contenido, pero en otra CARPETA (dev\): el nombre es uno.
tag_commit = subprocess.run(['git', 'rev-list', '-n', '1', 'v' + ver], cwd=REPO,
                            capture_output=True, text=True).stdout.strip()
if tag_commit and tag_commit != commit:
    check('v%s not published yet (bump the version before publishing)' % ver, False,
          'tag v%s = %s, HEAD = %s' % (ver, tag_commit[:10], commit[:10]))
    OUT = os.path.join(OUT, 'dev')
os.makedirs(OUT, exist_ok=True)
zip_name = 'DelphiLspMcp-v%s-win64.zip' % ver
zip_path = os.path.join(OUT, zip_name)
if os.path.exists(zip_path):
    os.remove(zip_path)
rel = os.path.join(REPO, 'src', 'Server', 'Compiled', 'Win64', 'Release')
# Los BINARIOS, de LA tabla de mc (BINARIOS_DEL_ZIP: ruta en el zip -> donde se compila), la misma de las lineas
# BINARIO de run_all; esta lista los escribia otra vez a mano (revisor del paisaje de la 1.36.1). Su historia:
# DelphiLspMcpTray.exe SALIO del zip el 2026-09-21 (un fosil: la bandeja es un MODO del exe, -gui, y aqui se seguia
# publicando el binario del 20 de agosto); los dos renderizadores de forms (1.17.0, src/Render, Win32) y los cuatro
# de node\ (abajo) entraron el dia que nacieron. Uno nuevo entra en LA tabla de mc el dia que nace
CONTENT = [(_ruta, _arc) for _arc, _ruta in mc.BINARIOS_DEL_ZIP.items()] + [
    (os.path.join(REPO, 'settings.example.ini'), 'settings.example.ini'),
    # 1.29: los ejemplos de los ficheros de conexiones de delphi_db y delphi_api, donde el servidor busca
    # los de verdad (el operador copia uno a su lado sin ".example"); test_ejemplos_conexiones_129 los
    # pasa por el lector
    (os.path.join(REPO, 'connections', 'databases', 'db-connections.example.json'),
     'connections/databases/db-connections.example.json'),
    (os.path.join(REPO, 'connections', 'apis', 'api-connections.example.json'),
     'connections/apis/api-connections.example.json'),
    (os.path.join(REPO, 'QUICKSTART.md'), 'QUICKSTART.md'),  # en la raiz del repo y del zip (David, 25-sep)
    # Los cuatro de node\ van en LA tabla de mc (arriba). Su historia: runner/mcp-runner.py salio del zip en
    # v0.98 (el destino ya no necesita NADA instalado: PAServer ejecuta por flag 5) y en su lugar viaja el NODO de
    # escritorio ya compilado, EN SUS DOS SABORES (v0.99: el ELF va a un Linux por delphi_adb_linux, que lo
    # despliega y actualiza solo por sello node.ver; el .exe lo ejecuta delphi_desktop en la maquina del propio
    # servidor). 1.0.16: el LANZADOR nativo (src/RunJob), en sus dos sabores, lo que PAServer arranca en el destino
    # por cada remote-run y cada gesto de escritorio; se quedo fuera del primer zip de la 1.0.16 (David lo pregunto
    # antes de publicar, 2026-09-22): un ejecutable nuevo entra el dia que nace, no el dia que alguien lo echa en
    # falta en una instalacion limpia.
    (os.path.join(REPO, 'node', 'README.md'), 'node/README.md'),
    (os.path.join(REPO, 'README.md'), 'README.md'),
    (os.path.join(REPO, 'CHANGELOG.md'), 'CHANGELOG.md'),
    (os.path.join(REPO, 'LICENSE'), 'LICENSE'),
    # A07 de la auditoria externa de la 1.35 (GPT Astra 6.3): QUICKSTART, README, AGENT y CONFIGURATION mandan al
    # manual del agente y a los scripts de la instalacion, y el zip no los llevaba (66 miembros, medido). El manual
    # se relee en cada version (4b, arriba): el que se relee es el que viaja
    (os.path.join(REPO, 'skills', 'SKILL.md'), 'skills/SKILL.md'),
    (os.path.join(REPO, 'scripts', 'firewall-allow.ps1'), 'scripts/firewall-allow.ps1'),
    (os.path.join(REPO, 'scripts', 'Enviar-Mensaje.ps1'), 'scripts/Enviar-Mensaje.ps1'),
]
# 6b) the four node/ binaries, the two renderers and the style converter are
# build output (never versioned): BuildGroup.bat Release produces them. A
# release must carry binaries of the code it publishes, so a missing one, or
# one older than the newest source of its project, is a FAIL here - not a
# stale binary quietly zipped from whatever was on disk. The table is mc's
# (FUENTES_DE): the converter had no check at all (revisor de baterias de la 1.27)
for b in mc.FUENTES_DE:
    if b == mc.EXE_COMPILADO:
        continue
    _rancio = mc.binario_rancio(b)
    check('binary present and not older than its sources: %s' % os.path.basename(b), not _rancio,
          _rancio + ': run BuildGroup.bat quiet build Release')

with zipfile.ZipFile(zip_path, 'w', zipfile.ZIP_DEFLATED) as z:
    for src, arc in CONTENT:
        if os.path.exists(src):
            z.write(src, arc)
        else:
            check('artifact member exists: %s' % arc, False, src)
    # Las copias de seguridad de las tools de edicion (__delphi-patch) y los
    # cementerios del IDE viven DENTRO de docs\ en cuanto un agente toca un
    # fichero de ahi. Se colaban en el artefacto publicado: tres versiones
    # viejas de ARCHITECTURE/TOOLS/VAULT viajaron en la v1.0.5 (medido el
    # 2026-09-20 abriendo el zip). Se podan aqui, en el walk, porque podar
    # despues seria acordarse.
    # __delphi-temp entra aqui el 2026-09-21, el dia que nace: es la carpeta
    # de temporales del servidor y cuando cae dentro de un workspace puede
    # aparecer bajo docs\ igual que la papelera. Anadirla ahora cuesta una
    # linea; descubrirlo abriendo un zip publicado costo un release.
    PODA = (mc.PAPELERA, mc.TEMPORALES, '__history', '__recovery')
    # ...y examples/vault, el vault de ejemplo al que manda la guia de configuracion (A07), con la misma poda
    for carpeta in ('docs', os.path.join('examples', 'vault')):
        for root, dirs, files in os.walk(os.path.join(REPO, carpeta)):
            dirs[:] = [d for d in dirs if d not in PODA]
            for f in files:
                full = os.path.join(root, f)
                z.write(full, os.path.relpath(full, REPO).replace(os.sep, '/'))

# 6c) ningun miembro del zip lleva el usuario de Windows de quien lo arma
# (3-nov-2026): el enlazador de Linux graba en el ELF la ruta de su temporal
# (%TEMP%\dtfXXXX.tmp) y, con el %TEMP% del perfil, los dos ELF de node\
# viajaban con el alias 8.3 del usuario. BuildGroup.bat compila con un TEMP
# suyo; esto vigila que siga asi, y que nada mas lo traiga.
USUARIO = mc.nombres_del_usuario()
with zipfile.ZipFile(zip_path) as z:
    con_usuario = [i.filename for i in z.infolist() if any(n in z.read(i).lower() for n in USUARIO)]
check('no artifact member carries the Windows user of the machine that built it',
      USUARIO and not con_usuario, con_usuario)

# 6d) el zip lleva LOS BYTES que probo la regresion (la de esta pasada o la ultima completa), los ocho binarios: el
# vinculo era la fecha del exe (A16 de la 1.35), y luego cuatro de ocho, sin los de node\ (D06 de la auditoria
# diferencial de la 1.36.0, medido). Ejecutable es lo que dice su cabecera (mc.es_ejecutable), no su extension: uno
# nuevo sin entrada en la tabla de mc (BINARIOS_DEL_ZIP) no viaja sin linea
with zipfile.ZipFile(zip_path) as z:
    _miembros = {i.filename: z.read(i) for i in z.infolist()}
_sin_probar = mc.binarios_sin_probar(_miembros, salida)
check('the zip carries the very bytes the regression tested (the %d binaries of mc.BINARIOS_DEL_ZIP, and no other '
      'executable)' % len(mc.BINARIOS_DEL_ZIP), not _sin_probar,
      'not the bytes the regression tested (or not in its log, or an executable outside the table): %s - run the '
      'full release_check' % ', '.join(_sin_probar))
binarios = {arc: hashlib.sha256(_miembros[arc]).hexdigest() for arc in mc.BINARIOS_DEL_ZIP if arc in _miembros}
# 6e) ...y lo que ensena el zip se lee DENTRO del zip: un enlace relativo de un .md a algo que no viaja solo funciona
# en el repositorio (D12 de la auditoria diferencial de la 1.36.0: seis, medido)
_rotos = mc.enlaces_que_no_llegan(_miembros)
check('every relative link of the zip\'s .md files reaches a member of the zip', not _rotos,
      '%s - link the source repository instead' % '; '.join(_rotos[:10]))

sha = hashlib.sha256(open(zip_path, 'rb').read()).hexdigest()

summary = {
    'version': ver,
    'tag': 'v' + ver,
    'commit': commit,
    'treeClean': not sucios,
    'date': time.strftime('%Y-%m-%d %H:%M:%S'),
    'regression': reg_line,
    'artifact': zip_name,
    'artifactBytes': os.path.getsize(zip_path),
    'sha256': sha,
    # lo que la regresion probo de cada binario que viaja, por su ruta en el zip (D06)
    'binaries': binarios,
    'checksFailed': fails,
    'ok': not fails,
}
json.dump(summary, open(os.path.join(OUT, 'release-check.json'), 'w', encoding='utf-8'), indent=2)

print()
print(json.dumps(summary, indent=2))
print('\n== release check: %s ==' % ('OK - listo para taggear y publicar' if not fails
                                     else 'FAILED (%d)' % len(fails)))
sys.exit(1 if fails else 0)
