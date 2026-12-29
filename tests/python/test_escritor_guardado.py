"""E2E battery for the guarded writer (2026-09-25, audit of every write).

The audit found writes that passed a gate on the ARGUMENT and then wrote
something ELSE. Each check here plants that "something else" outside what the
session may write and asserts it comes out untouched:

  H1  renaming a unit rewrote every file its .dpr lists - including one
      OUTSIDE the roots (measured live against 1.3.1: rewritten, plus a
      __delphi-patch folder created next to it). Since V19 (1.23) a move
      rewrites nothing at all: the outside file and the reference stay, and
      the note names only what this session can see.
  B   a junction inside a root pointing to a reference declared INSIDE the
      root, or to a ReadOnlyPaths folder, made it writable (the gate compared
      the text path).
  C   fetching a capture-shaped .png deleted it, with only the READ gate
      (a reference that holds one lost it on reading).
  S   the "sdk" argument of delphi_build reached the cmd.exe line unquoted.
  D   delphi_designer to-text/to-binary was in no read-only list.
  O   a build left its output wherever the .dproj said: a DCC_ExeOutput
      outside the roots got App.exe and App.rsm written there (measured
      live 2026-09-25). A folder the project does NOT declare for the
      platform/config being built (the global or its own) is where the IDE
      puts it - next to every source, or its global Bpl/Dcp - and is
      refused too.
  T   delphi_test lowered the integrity label of everything under its
      working folder, across junctions: a file OUTSIDE the roots came out
      labelled Low (measured live 2026-09-25).

Usage:  python tests/python/test_escritor_guardado.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re, subprocess, time
import mcp_cliente as mc
from mcp_cliente import check


def quita_enlaces(base):
    # junctions first, with rmdir (removes the LINK, never its target)
    r = mc.consola(['cmd', '/c', 'dir', '/AL', '/S', '/B', base])
    for j in sorted(r.stdout.split('\n'), key=len, reverse=True):
        j = j.strip()
        if j and os.path.isdir(j):
            os.rmdir(j)


def borra(base):
    # los junctions de DENTRO del arbol primero (como enlaces); luego el arbol
    quita_enlaces(base)
    mc.borra(base)


quita_enlaces(os.path.join(mc.RAIZ, 'escritor-guardado'))
BASE = mc.carpeta('escritor-guardado')
# Su propia copia del servidor, FUERA de toda raiz de la prueba: el modo
# solo-lectura de D (stdio sin raices) depende de que junto al exe no haya un
# settings.ini que le de raices, y en su carpeta no lo hay.
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
MINE =os.path.join(BASE, 'mio')                       # Roots
OUT = os.path.join(BASE, 'fuera')                      # outside everything
REF = os.path.join(BASE, 'referencia')                 # ReadOnlyRoots, outside
NEST = os.path.join(MINE, 'refdentro')                 # ReadOnlyRoots, INSIDE the root
ROP = os.path.join(MINE, 'vendor')                     # ReadOnlyPaths, inside the root
for d in (MINE, OUT, REF, NEST, ROP):
    os.makedirs(d, exist_ok=True)
open(os.path.join(NEST, 'n.txt'), 'w').write('referencia de dentro')
open(os.path.join(ROP, 'v.txt'), 'w').write('vendor')

def Server(env):
    # sin NINGUNA DELPHI_MCP_* del entorno de quien lanza: solo las de la prueba
    return mc.Stdio(EXE, mc.entorno(env), nombre='bateria-escritor-guardado', t=180)


srv = Server({'DELPHI_MCP_ROOTS': MINE, 'DELPHI_MCP_READONLY_ROOTS': REF + ';' + NEST,
              'DELPHI_MCP_READONLY_PATHS': ROP})
call = srv.call


def id_changeset(out):
    # el id que abre 'begin', por SU formato (hhnnss-secuencia-8 hex de
    # Lsp.Changeset.ChangesetBegin), no por la palabra que ocupe en la frase
    return mc.id_changeset(out) if mc.abre(out, 'SN_CHANGESET_BEGUN_FMT') else ''

# ---- H1: renaming a unit does not rewrite a listed file it may not write
APP = os.path.join(MINE, 'App')
out = call('delphi_create', {'kind': 'project-console', 'dir': APP, 'name': 'App'})
check('fixture: proyecto', mc.abre(out, 'SK_CREATE_CREADO_PROYECTO_FMT'), out[:200])
out = call('delphi_create', {'kind': 'unit', 'name': 'UOld', 'project': os.path.join(APP, 'App.dpr')})
check('fixture: unit UOld', mc.abre(out, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT'), out[:200])
SHARED = os.path.join(OUT, 'Shared.pas')
open(SHARED, 'w').write('unit Shared;\n\ninterface\n\n// usa UOld para algo\n\nimplementation\n\nend.\n')
REFSH = os.path.join(REF, 'RefShared.pas')
open(REFSH, 'w').write('unit RefShared;\n\ninterface\n\n// tambien nombra UOld\n\nimplementation\n\nend.\n')
antes_out, antes_ref = open(SHARED, 'rb').read(), open(REFSH, 'rb').read()
dpr = open(os.path.join(APP, 'App.dpr'), encoding='utf-8-sig').read()
linea = [l for l in dpr.split('\n') if 'UOld in' in l][0].rstrip('\r')
nueva = (linea[:-1] + ",\n  Shared in '..\\..\\fuera\\Shared.pas',\n"
         "  RefShared in '..\\..\\referencia\\RefShared.pas'" + linea[-1])
out = call('delphi_edit', {'path': os.path.join(APP, 'App.dpr'), 'old': linea, 'new': nueva})
check('fixture: el .dpr lista un fichero de FUERA y uno de la REFERENCIA', mc.abre(out, 'SK_EDIT_ESCRITO_EN_FMT'), out[:200])
out = call('delphi_move', {'path': os.path.join(APP, 'UOld.pas'), 'dest': os.path.join(APP, 'UNew.pas')})
check('H1 rename: MOVIDO', mc.abre(out, 'SK_MOVE_MOVIDO_FMT'), out[:300])
check('H1 el fichero de FUERA sigue byte a byte', open(SHARED, 'rb').read() == antes_out, open(SHARED).read()[:120])
check('H1 ...y sin __delphi-patch creado fuera', os.listdir(OUT) == ['Shared.pas'], os.listdir(OUT))
check('H1 el fichero de la REFERENCIA sigue byte a byte', open(REFSH, 'rb').read() == antes_ref, open(REFSH).read()[:120])
# desde V19 (1.23) nada se reescribe: la nota nombra el .dpr que la lista y
# nada de fuera ni de la referencia ('Shared.pas' cubre tambien RefShared.pas)
check('H1 la nota nombra el .dpr que la lista (MOVE-023) y nada de fuera ni de la referencia',
      mc.es(out, 'SN_REFERENCIAS_CRUZAN_FMT') and 'App.dpr' in out and 'Shared.pas' not in out, out[-600:])
check('H1 ...y lo propio tampoco se reescribe: el .dpr sigue nombrando UOld (V19)',
      'UOld in' in open(os.path.join(APP, 'App.dpr'), encoding='utf-8-sig').read(), '')

# ---- B: a junction inside the root does not make a read-only place writable
subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(MINE, 'aNest'), NEST], capture_output=True)
subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(MINE, 'aVendor'), ROP], capture_output=True)
check('fixture: junctions a la referencia de dentro y al vendor',
      os.path.isjunction(os.path.join(MINE, 'aNest')) and os.path.isjunction(os.path.join(MINE, 'aVendor')), '')
out = call('delphi_textedit', {'path': os.path.join(MINE, 'aNest', 'nuevo.txt'), 'create': True, 'content': 'x'})
check('B escribir por el junction a la REFERENCIA de dentro: RECHAZADO', mc.rechazado(out) and mc.es(out, 'SR_REFERENCE_ROOT_FMT') and not os.path.exists(os.path.join(NEST, 'nuevo.txt')), out[:200])
out = call('delphi_textedit', {'path': os.path.join(MINE, 'aVendor', 'nuevo.txt'), 'create': True, 'content': 'x'})
check('B escribir por el junction al VENDOR (ReadOnlyPaths): RECHAZADO', mc.rechazado(out) and mc.es(out, 'SR_READONLY_PATH_FMT') and not os.path.exists(os.path.join(ROP, 'nuevo.txt')), out[:200])
out = call('delphi_read', {'path': os.path.join(MINE, 'aNest', 'n.txt')})
check('B leer por el junction a la referencia sigue OK', 'referencia de dentro' in out, out[:200])

# ---- C: consuming a capture = deleting: never with only the read gate
CAPD = os.path.join(REF, 'x', mc.TEMPORALES, 'desktop')
os.makedirs(CAPD, exist_ok=True)
CAP = os.path.join(CAPD, 'captura.png')
open(CAP, 'wb').write(b'\x89PNG\r\n\x1a\n' + b'0' * 64)
out = call('delphi_fetch', {'path': CAP, 'offset': 0})
check('C fetch de una captura en la REFERENCIA: se sirve', '"chunkBase64"' in out or '"download"' in out, out[:200])
# (desde la 1.18.2 delphi_fetch no consume nada: esto es una guarda de esa
# regla, no de la puerta de leer que nombraba)
check('C ...y NO se borra (delphi_fetch no consume)', os.path.exists(CAP), out[:300])
# ...y la respuesta no habla de consumo: hasta la 1.7.3 anunciaba
# consumedOnServer:true de una captura que seguia en disco (duodecima revision),
# y desde la 1.18.2 (2af) delphi_fetch no consume nada - es para los ficheros
# del agente; las capturas nuestras se entregan por su enlace
check('C ...y la respuesta no habla de consumo', 'consumedOnServer' not in mc.como_json(out), out[:300])

# ---- S: sdk is a file NAME, never a path or a metacharacter
out = call('delphi_build', {'project': os.path.join(APP, 'App.dproj'), 'platform': 'Linux64', 'sdk': 'x&y.sdk'})
check('S sdk con metacaracter: RECHAZADO por la puerta', mc.rechazado(out) and mc.es(out, 'SR_BUILD_SDK_NAME_FMT'), out[:200])
out = call('delphi_build', {'project': os.path.join(APP, 'App.dproj'), 'platform': 'Linux64', 'sdk': os.path.join(MINE, 'a.sdk')})
check('S sdk con carpeta: RECHAZADO', mc.rechazado(out) and mc.es(out, 'SR_BUILD_SDK_NAME_FMT'), out[:200])

# ---- X: a folder is never copied or moved into itself (it used to recurse)
CASA = os.path.join(MINE, 'casa')
os.makedirs(os.path.join(CASA, 'sub'), exist_ok=True)
open(os.path.join(CASA, 'c.txt'), 'w').write('c')
out = call('delphi_move', {'path': CASA, 'dest': os.path.join(CASA, 'sub', 'copia'), 'copy': True})
check('X copy dentro de si misma: RECHAZADO', mc.rechazado(out) and mc.es(out, 'SR_COPIA_DENTRO_DE_SI_FMT'), out[:200])
check('X ...y no ha creado nada', not os.path.exists(os.path.join(CASA, 'sub', 'copia')), os.listdir(os.path.join(CASA, 'sub')))
out = call('delphi_move', {'path': CASA, 'dest': os.path.join(CASA, 'sub', 'movida')})
check('X move dentro de si misma: RECHAZADO con el motivo', mc.rechazado(out) and mc.es(out, 'SR_COPIA_DENTRO_DE_SI_FMT'), out[:200])

# ---- P: un proyecto se copia como cualquier fichero o carpeta (V19 de la 1.23: era MOVE-004,
# "un proyecto nunca vive en dos sitios", una regla de nuestro flujo de promocion)
out = call('delphi_move', {'path': os.path.join(APP, 'App.dproj'), 'dest': os.path.join(MINE, 'Otra.dproj'), 'copy': True})
check('P copy de un .dproj SUELTO: COPIADO (V19)', mc.abre(out, 'SK_MOVE_COPIADO_FMT') and os.path.exists(os.path.join(MINE, 'Otra.dproj')), out[:200])
if os.path.exists(os.path.join(MINE, 'Otra.dproj')):
    os.remove(os.path.join(MINE, 'Otra.dproj'))
SOLODPR = os.path.join(MINE, 'solodpr')
os.makedirs(SOLODPR, exist_ok=True)
open(os.path.join(SOLODPR, 'P.dpr'), 'w').write('program P;\nbegin\nend.\n')
out = call('delphi_move', {'path': SOLODPR, 'dest': os.path.join(MINE, 'solodpr2'), 'copy': True})
check('P copy de una carpeta con solo un .dpr: COPIADA (V19)', mc.abre(out, 'SK_MOVE_COPIADO_FMT') and os.path.exists(os.path.join(MINE, 'solodpr2', 'P.dpr')), out[:200])
if os.path.isdir(os.path.join(MINE, 'solodpr2')):
    mc.borra(os.path.join(MINE, 'solodpr2'))
out = call('delphi_move', {'path': os.path.join(APP, 'UNew.pas'), 'dest': os.path.join(MINE, 'UCopia.pas'), 'copy': True})
check('P una unit suelta SI se copia', mc.abre(out, 'SK_MOVE_COPIADO_FMT'), out[:200])

# ---- CS: a changeset asks the gate again when it applies (up to 30 min later)
CS = os.path.join(MINE, 'cs')
os.makedirs(CS, exist_ok=True)
open(os.path.join(CS, 'f.txt'), 'w').write('igual')
os.makedirs(os.path.join(OUT, 'cs'), exist_ok=True)
open(os.path.join(OUT, 'cs', 'f.txt'), 'w').write('igual')
out = call('delphi_changeset', {'command': 'begin'})
cid = id_changeset(out)
check('CS begin', cid != '', out[:200])
out = call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'delete', 'path': os.path.join(CS, 'f.txt')})
check('CS stage', mc.abre(out, 'SN_CHANGESET_STAGED_FMT'), out[:200])
out = call('delphi_changeset', {'command': 'preview', 'id': cid})
check('CS preview', not mc.fallo(out), out[:200])
# between preview and commit the folder becomes a junction to OUTSIDE (same bytes behind it)
os.rename(CS, CS + '-aparte')
_j = subprocess.run(['cmd', '/c', 'mklink', '/J', CS, os.path.join(OUT, 'cs')], capture_output=True)
check('CS el junction existe (si no, lo de abajo no mide nada)',
      _j.returncode == 0 and os.path.isdir(CS), _j.stdout[-200:])
out = call('delphi_changeset', {'command': 'commit', 'id': cid})
check('CS commit a traves de un camino que dejo de ser escribible: no borra', os.path.exists(os.path.join(OUT, 'cs', 'f.txt')), out[:300])
check('CS ...y lo dice (deshecho)', mc.abre(out, 'SR_CHANGESET_ROLLED_BACK_FMT'), out[:300])
os.rmdir(CS)
os.rename(CS + '-aparte', CS)

# ---- W: the file walker (search, list, projects, the package zip) follows a
# link only when what is behind it can be READ, and a cycle of links ends
os.makedirs(os.path.join(OUT, 'secretos'), exist_ok=True)
open(os.path.join(OUT, 'secretos', 'Secreto.pas'), 'w').write('unit Secreto;\n// MARCA_FUERA_DE_TODO\nend.\n')
os.makedirs(os.path.join(REF, 'libro'), exist_ok=True)
open(os.path.join(REF, 'libro', 'Libro.pas'), 'w').write('unit Libro;\n// MARCA_DE_LA_REFERENCIA\nend.\n')
BUS = os.path.join(MINE, 'busca')
os.makedirs(os.path.join(BUS, 'bucle'), exist_ok=True)
open(os.path.join(BUS, 'Propio.pas'), 'w').write('unit Propio;\n// MARCA_PROPIA\nend.\n')
subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(BUS, 'aFuera'), os.path.join(OUT, 'secretos')], capture_output=True)
subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(BUS, 'aRef'), os.path.join(REF, 'libro')], capture_output=True)
subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(BUS, 'bucle', 'aPadre'), BUS], capture_output=True)
check('fixture: tres junctions (fuera, referencia, ciclo)', all(os.path.isjunction(p) for p in (
    os.path.join(BUS, 'aFuera'), os.path.join(BUS, 'aRef'), os.path.join(BUS, 'bucle', 'aPadre'))), '')
t0 = time.time()
out = call('delphi_search', {'root': BUS, 'query': 'MARCA_'})
check('W search termina pese al ciclo', time.time() - t0 < 60 and not mc.sin_respuesta(out), out[:200])
check('W search encuentra lo propio', 'MARCA_PROPIA' in out, out[:300])
check('W search encuentra lo de la referencia (se puede leer)', 'MARCA_DE_LA_REFERENCIA' in out, out[:300])
check('W search NO ve lo de fuera por el junction', 'MARCA_FUERA_DE_TODO' not in out, out[:300])
out = call('delphi_package', {'dir': BUS, 'outfile': os.path.join(MINE, 'paquete.zip')})
import zipfile
nombres = zipfile.ZipFile(os.path.join(MINE, 'paquete.zip')).namelist() if os.path.exists(os.path.join(MINE, 'paquete.zip')) else []
check('W package: el zip existe', bool(nombres), out[:200])
check('W package: NO empaqueta lo de fuera', not any('Secreto' in n for n in nombres), nombres)
# P4 de la segunda revision de la 1.17.0: el zip lo coloca EL escritor de un
# producto (ColocaProducto). Un destino con el atributo de solo lectura: la
# causa (SYS-029), el fichero intacto, ninguna copia sellada de lo que no se
# sustituye y ningun zip en proceso olvidado. Es una GUARDA, no una medida:
# la 1.17.0 pasaba igual (medido el 9-oct) porque lo negaba al COLOCAR
# (GuardaContenidoActual mira el atributo), despues de empaquetar entero;
# ahora package lo dice a la entrada (SoloLecturaDenegado), antes de
# empaquetar (revisor de P4). Vigila que colocar no lo rompa
ZRO = os.path.join(MINE, 'solo.zip')
open(ZRO, 'wb').write(b'PK-viejo')
with mc.solo_lectura(ZRO):
    out = call('delphi_package', {'dir': BUS, 'outfile': ZRO})
    intacto = open(ZRO, 'rb').read() == b'PK-viejo'
sellada = [os.path.join(d, f) for d, _, fs in os.walk(os.path.join(MINE, mc.PAPELERA))
           for f in fs if f.startswith('solo')]
restos = [f for f in os.listdir(MINE) if f.startswith('solo.zip.') or f.startswith('.solo.zip.')]
check('P4 package sobre un zip de solo lectura: SYS-029, intacto, sin copia ni restos',
      mc.rechazado(out) and mc.es(out, 'SR_SOLO_LECTURA_ATRIBUTO_FMT') and intacto and not sellada and not restos,
      (out[:200], sellada, restos))

# ---- M: writers ask the DESTINATION gate (jail + dead folders)
out = call('delphi_package', {'dir': BUS, 'outfile': os.path.join(MINE, mc.TEMPORALES, 'p.zip')})
check('M package con outfile en una carpeta muerta: RECHAZADO', mc.rechazado(out) and mc.es(out, 'SR_GUARD_DEAD_TEMP') and not os.path.exists(os.path.join(MINE, mc.TEMPORALES, 'p.zip')), out[:200])
HIST = os.path.join(MINE, '__history')
os.makedirs(HIST, exist_ok=True)
open(os.path.join(HIST, 'UVieja.pas'), 'w').write('unit UVieja;\n\ninterface\n\nimplementation\n\nend.\n')
antes_h = open(os.path.join(HIST, 'UVieja.pas'), 'rb').read()
out = call('delphi_edit', {'path': os.path.join(HIST, 'UVieja.pas'), 'adduses': 'SysUtils'})
check('M adduses en __history: RECHAZADO', mc.rechazado(out) and mc.es(out, 'SR_GUARD_DEAD_IDE') and open(os.path.join(HIST, 'UVieja.pas'), 'rb').read() == antes_h, out[:200])
out = call('delphi_changeset', {'command': 'begin'})
cid = id_changeset(out)
out = call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'create', 'path': os.path.join(MINE, mc.PAPELERA, 'colado.txt'), 'content': 'x'})
check('M changeset create dentro de la papelera: RECHAZADO al preparar', mc.rechazado(out) and mc.es(out, 'SR_GUARD_DEAD_TRASH'), out[:200])
call('delphi_changeset', {'command': 'rollback', 'id': cid})
# R8 (tercera revision): restore confirm lee la copia y escribe la de antes de
# restaurar por las puertas; un __delphi-patch que es un enlace hacia fuera no
# lleva ni la lectura ni la escritura fuera (era seguro solo por casualidad)
RS = os.path.join(MINE, 'rest')
os.makedirs(RS, exist_ok=True)
RSV = os.path.join(OUT, 'rest-victima')
# (un dia ya caducado a proposito, el de la casa de test_paisaje: B7 del revisor de baterias de la 1.34)
os.makedirs(os.path.join(RSV, '20200101'), exist_ok=True)
open(os.path.join(RSV, '20200101', 'R.pas'), 'w').write('unit R;\ninterface\nimplementation\nend.\n')
open(os.path.join(RS, 'R.pas'), 'w').write('unit R;\ninterface\n// hoy\nimplementation\nend.\n')
subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(RS, mc.PAPELERA), RSV], capture_output=True)
_victima = sorted(os.path.join(r, n) for r, d, fs in os.walk(RSV) for n in fs)
_rpas = open(os.path.join(RS, 'R.pas'), 'rb').read()
# (revisor de baterias, 18-oct-2026) la negativa del ENLACE (la puerta de leer
# sobre la ruta real), no una cualquiera: las dos puertas se tapaban entre si y
# un NOT_FOUND de la copia tambien valia. Y sin confirm, donde la de leer es la
# unica barrera: devolvia las perdidas y la hora de la copia de fuera
previa = call('delphi_edit', {'path': os.path.join(RS, 'R.pas'), 'restore': True})
check('R8 restore SIN confirm con __delphi-patch enlazado fuera: negado por el enlace, nada de la copia de fuera',
      mc.es(previa, 'SR_JAIL_LINK_FMT') and 'implementation' not in previa, previa[:200])
out = call('delphi_edit', {'path': os.path.join(RS, 'R.pas'), 'restore': True, 'confirm': True})
check('R8 restore con __delphi-patch enlazado fuera: RECHAZADO por el enlace, la victima y la unit intactas',
      os.path.isjunction(os.path.join(RS, mc.PAPELERA)) and mc.es(out, 'SR_JAIL_LINK_FMT') and
      sorted(os.path.join(r, n) for r, d, fs in os.walk(RSV) for n in fs) == _victima and
      open(os.path.join(RS, 'R.pas'), 'rb').read() == _rpas, out[:200])
os.rmdir(os.path.join(RS, mc.PAPELERA))  # el ENLACE, nunca su destino
srv.cierra()

# ---- D: read-only mode (local stdio with no roots) never rewrites a form
DFM = os.path.join(MINE, 'Form1.dfm')
open(DFM, 'w').write('object Form1: TForm1\n  Caption = \'x\'\nend\n')
antes_dfm = open(DFM, 'rb').read()
ro = Server({})
out = ro.call('delphi_designer', {'command': 'to-binary', 'path': DFM})
check('D solo lectura: to-binary RECHAZADO', mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'), out[:200])
out = ro.call('delphi_designer', {'command': 'tobinary', 'path': DFM})
check('D solo lectura: el alias tobinary tambien', mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'), out[:200])
check('D el .dfm sigue byte a byte', open(DFM, 'rb').read() == antes_dfm, '')
out = ro.call('delphi_designer', {'command': 'tree', 'path': DFM})
check('D solo lectura: tree (lee) sigue OK', not mc.fallo(out) and 'Form1' in out, out[:200])
ro.cierra()

# ---- V: a link inside the vault does not take a note outside it
VAULT = os.path.join(BASE, 'vault')
os.makedirs(VAULT, exist_ok=True)
open(os.path.join(VAULT, 'MEMORY.md'), 'w').write('# MEMORY\n')
os.makedirs(os.path.join(OUT, 'vfuera'), exist_ok=True)
subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(VAULT, 'aFuera'), os.path.join(OUT, 'vfuera')], capture_output=True)
vs = Server({'DELPHI_MCP_ROOTS': MINE, 'DELPHI_MCP_VAULT_PATH': VAULT, 'DELPHI_MCP_VAULT_READONLY': '0'})
out = vs.call('vault_create', {'path': 'aFuera/colada.md', 'content': '# x\n'})
check('V vault_create por un junction a fuera: RECHAZADO', mc.rechazado(out) and mc.es(out, 'SR_VAULT_JAIL') and not os.path.exists(os.path.join(OUT, 'vfuera', 'colada.md')), out[:200])
out = vs.call('vault_create', {'path': 'propia.md', 'content': '# propia\n'})
check('V una nota normal SI se crea', os.path.exists(os.path.join(VAULT, 'propia.md')), out[:200])
vs.cierra()

# ---- O: a build leaves its output only where the session may write
import re
bs = Server({'DELPHI_MCP_ROOTS': MINE, 'DELPHI_MCP_READONLY_ROOTS': REF})
SAL = os.path.join(OUT, 'salida')
os.makedirs(SAL, exist_ok=True)
antes_ref = sorted(os.listdir(REF))


def proyecto_con(nombre, cambia):
    d = os.path.join(MINE, 'build', nombre)
    bs.call('delphi_create', {'kind': 'project-console', 'dir': d, 'name': 'App'})
    dp = os.path.join(d, 'App.dproj')
    x = open(dp, encoding='utf-8-sig').read()
    open(dp, 'w', encoding='utf-8').write(cambia(x, d))
    return dp


def salida(valor, tag='DCC_ExeOutput', etiqueta=None):
    # TODAS las entradas del tag: el grupo de la config pisa al Base
    def f(x, d):
        e = etiqueta or tag
        return re.sub(r'<' + tag + r'>[^<]*</' + tag + r'>',
                      lambda m: '<' + e + '>' + valor + '</' + e + '>', x)
    return f


def build(dp):
    return bs.call('delphi_build', {'project': dp, 'platform': 'Win64', 'config': 'Debug'}, t=600)


def rechazado(out):
    return mc.rechazado(out) and any(mc.es(out, c) for c in ('SR_BUILD_OUTPUT_DENIED_FMT', 'SR_BUILD_OUTPUT_UNDECLARED_FMT', 'SR_BUILD_OUTPUT_UNRESOLVED_FMT'))


def compila(out):
    try:
        return json.loads(out).get('success') is True
    except Exception:
        return False


def suplidas(out):
    # las salidas que el proyecto no declara y el build SUPLE (1.21.3, outputSupplied)
    try:
        return {e.get('property') for e in (json.loads(out).get('outputSupplied') or [])}
    except Exception:
        return set()


out = build(proyecto_con('fuera', salida(SAL)))
check('O DCC_ExeOutput absoluto fuera de las raices: RECHAZADO', rechazado(out) and 'DCC_ExeOutput' in out, out[:300])
out = build(proyecto_con('mayus', salida(SAL, etiqueta='DCC_EXEOUTPUT')))
check('O la misma etiqueta en MAYUSCULAS: RECHAZADO', rechazado(out), out[:300])


def con_optset(x, d):
    open(os.path.join(d, 'opciones.optset'), 'w', encoding='utf-8').write(
        '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\n'
        '  <PropertyGroup>\n    <DCC_DcuOutput>' + SAL + '</DCC_DcuOutput>\n  </PropertyGroup>\n</Project>\n')
    return x.replace('</Project>', '    <Import Project="opciones.optset"/>\n</Project>')


out = build(proyecto_con('optset', con_optset))
check('O la salida declarada en un .optset importado: RECHAZADO', rechazado(out) and 'DCC_DcuOutput' in out, out[:300])
out = build(proyecto_con('macro', salida(r'$(NoExiste)\dcu', tag='DCC_DcuOutput')))
check('O una salida con una macro que no se resuelve: RECHAZADO', rechazado(out) and 'NoExiste' in out, out[:300])


def por_junction(x, d):
    subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(d, 'aFuera'), SAL], capture_output=True)
    return salida(r'.\aFuera')(x, d)


dpj = proyecto_con('junction', por_junction)
check('O fixture: junction del proyecto a fuera', os.path.isjunction(os.path.join(os.path.dirname(dpj), 'aFuera')), '')
out = build(dpj)
check('O una salida relativa que es un junction a fuera: RECHAZADO (ruta real)', rechazado(out), out[:300])
out = build(proyecto_con('referencia', salida(REF)))
check('O la salida dentro de una referencia de solo lectura: RECHAZADO', rechazado(out), out[:300])
# Hasta la 1.21.2 estas dos se rechazaban (BUILD-030); desde la 1.21.3 el build
# SUPLE esas carpetas dentro del proyecto (outputSupplied) y el resto del bloque
# sigue igual: nada cae fuera (test_build_salida_suplida_1213 mide el detalle)
out = build(proyecto_con('sindcu', lambda x, d: re.sub(r'\s*<DCC_DcuOutput>[^<]*</DCC_DcuOutput>', '', x)))
check('O sin DCC_DcuOutput: el build la SUPLE dentro (outputSupplied) y compila', compila(out) and 'DCC_DcuOutput' in suplidas(out), out[:300])
out = build(proyecto_con('paquete', lambda x, d: re.sub(r'<AppType>[^<]*</AppType>', '<AppType>Package</AppType>', x)))
check('O un paquete sin DCC_BplOutput/DCC_DcpOutput: las SUPLE dentro, no se rechaza', not mc.fallo(out) and {'DCC_BplOutput', 'DCC_DcpOutput'} <= suplidas(out), out[:300])


def grupo(cond, cuerpo):
    # un PropertyGroup con la condicion que escribe el IDE, antes del ItemGroup
    def f(x):
        return x.replace('    <ItemGroup>', '    <PropertyGroup Condition="' + "'$(" + cond + ")'!=''" + '">\n'
                         '        ' + cuerpo + '\n    </PropertyGroup>\n    <ItemGroup>', 1)
    return f


def solo_para(cond):
    # la carpeta de .dcu fuera de la global, solo en el grupo de COND
    return lambda x, d: grupo(cond, r'<DCC_DcuOutput>.\$(Platform)\$(Config)\dcu</DCC_DcuOutput>')(
        re.sub(r'\s*<DCC_DcuOutput>[^<]*</DCC_DcuOutput>', '', x))


out = build(proyecto_con('solowin32', solo_para('Base_Win32')))
check('O DCC_DcuOutput solo para Win32 y el build es Win64: la de Win64 se SUPLE y compila', compila(out) and 'DCC_DcuOutput' in suplidas(out), out[:300])
out = build(proyecto_con('anulada', lambda x, d: grupo(mc.clave_de_config(x, 'Debug'),
                                                      '<DCC_DcuOutput></DCC_DcuOutput>')(x)))
check('O la global anulada por una particular VACIA de Debug (su clave, la del .dproj): se SUPLE y compila',
      compila(out) and 'DCC_DcuOutput' in suplidas(out), out[:300])
dpw = proyecto_con('solowin64', solo_para('Base_Win64'))
out = build(dpw)
try:
    ok = json.loads(out).get('success') is True
except Exception:
    ok = False
check('O DCC_DcuOutput solo para Win64 y el build es Win64: SI compila', ok and os.path.isdir(
    os.path.join(os.path.dirname(dpw), 'Win64', 'Debug', 'dcu')), out[:300])
check('O nada ha caido en la carpeta de fuera', os.listdir(SAL) == [] and sorted(os.listdir(REF)) == antes_ref, (os.listdir(SAL), os.listdir(REF)))
dpn = proyecto_con('normal', lambda x, d: x)
out = build(dpn)
try:
    ok = json.loads(out).get('success') is True
except Exception:
    ok = False
check('O un proyecto normal SI compila, con la salida dentro', ok and os.path.exists(
    os.path.join(os.path.dirname(dpn), 'Win64', 'Debug', 'App.exe')), out[:300])
# ---- R: a project may not redefine an ENV property the IDE's own <Import>s
# resolve through. CodeGear.Common.Targets imports $(EnvironmentSettings),
# $(EnvOptions), $(Profiles), $(GlobalOptionFile) directly; CodeGear.Profiles.
# Targets (and the UserTools.proj every .dproj imports) resolve their file
# under $(APPDATA)\Embarcadero\$(BDSAPPDATABASEDIR)\$(ProductVersion). The
# server trusts those IDE imports without reading them, so a project that
# DEFINES one of these redirects a trusted import to a file it chose - code
# loaded at build time with no <Import> visible in the .dproj. Refused before
# msbuild. PlatformSDK is NOT here: the project legitimately sets it (set-sdk).
def con_propiedad(nombre, valor='algo'):
    def f(x, d):
        return x.replace('</Project>',
                         '  <PropertyGroup>\n    <' + nombre + '>' + valor + '</' + nombre + '>\n'
                         '  </PropertyGroup>\n</Project>')
    return f


RESERVADAS = ('EnvironmentSettings', 'EnvOptions', 'Profiles', 'GlobalOptionFile',
              'APPDATA', 'BDSAPPDATABASEDIR', 'ProductVersion', 'BDS')
for nombre in RESERVADAS:
    out = build(proyecto_con('res-' + nombre.lower(), con_propiedad(nombre)))
    check('R redefinir ' + nombre + ' (reservada del IDE): RECHAZADO antes de msbuild',
          mc.rechazado(out) and mc.es(out, 'SR_BUILD_RESERVED_PROP_FMT') and ('defines ' + nombre + ',') in out,
          out[:300])
# PlatformSDK la fija el proyecto (delphi_config set-sdk): esta puerta NO la toca
out = build(proyecto_con('res-platformsdk', con_propiedad('PlatformSDK', 'algo.sdk')))
check('R PlatformSDK (legitima del proyecto) NO la rechaza esta puerta',
      not mc.es(out, 'SR_BUILD_RESERVED_PROP_FMT') and mc.resultado(out) not in ('INTERNAL', 'NO_ANSWER'),
      out[:300])
# y un proyecto sin ninguna de ellas sigue compilando
out = build(proyecto_con('res-limpio', lambda x, d: x))
try:
    ok = json.loads(out).get('success') is True
except Exception:
    ok = False
check('R un proyecto sin propiedades reservadas SI compila', ok, out[:300])
bs.cierra()

# ---- T: until 1.10 delphi_test lowered the integrity label of its working
# folder so the confined run could write its own output there, and the walk
# never crossed a link (measured live 2026-09-25: a junction there lowered the
# label of a file OUTSIDE the roots). Since 1.11.0 the run is in a container
# of its own on a COPY of the folder (Lsp.Sandbox): nothing of the agent's is
# relabelled at all, and a link inside it is not followed into the copy.
ts = Server({'DELPHI_MCP_ROOTS': MINE, 'DELPHI_MCP_ALLOW_TESTS': '1'})
TV = os.path.join(OUT, 'etiqueta')
os.makedirs(TV, exist_ok=True)
open(os.path.join(TV, 'v.txt'), 'w').write('fuera')


def etiqueta_baja(p):
    # por EL lector de la casa: el SID que da Windows, no el texto de icacls
    return mc.etiqueta_de_integridad(p) == 'S-1-16-4096'


TA = os.path.join(MINE, 'build', 'contests')
ts.call('delphi_create', {'kind': 'project-console', 'dir': TA, 'name': 'AppTests'})
out = ts.call('delphi_build', {'project': os.path.join(TA, 'AppTests.dproj'), 'platform': 'Win64', 'config': 'Debug'}, t=600)
TS = os.path.join(TA, 'Win64', 'Debug')
subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(TS, 'aFuera'), TV], capture_output=True)
check('T fixture: exe de test y junction en su carpeta', os.path.exists(os.path.join(TS, 'AppTests.exe'))
      and os.path.isjunction(os.path.join(TS, 'aFuera')), out[:200])
check('T fixture: la victima empieza con su etiqueta normal', not etiqueta_baja(os.path.join(TV, 'v.txt')), '')
# (revisor de baterias, 18-oct-2026) el lector de la etiqueta, con su control
# POSITIVO: un fichero puesto a Low tiene que leerse Low (en otro idioma de
# Windows etiqueta_baja daba siempre False)
_low = os.path.join(MINE, 'low.txt')
open(_low, 'w').write('x')
subprocess.run(['icacls', _low, '/setintegritylevel', 'l'], capture_output=True)
check('T control: el lector ve una etiqueta Low puesta a mano', etiqueta_baja(_low), _low)
out = ts.call('delphi_test', {'project': os.path.join(TA, 'AppTests.dproj'), 'platform': 'Win64', 'nobuild': True}, t=300)
# ...y el run LLEGO (una negativa no corre el contenedor y la etiqueta no baja)
check('T delphi_test corrio el test en su contenedor', 'result' in (mc.como_json(out) or {}) and not mc.fallo(out),
      out[:300])
check('T delphi_test: el fichero de FUERA conserva su etiqueta', not etiqueta_baja(os.path.join(TV, 'v.txt')), out[:200])
check('T ...y lo suyo TAMPOCO: la jaula trabaja sobre una copia (1.11)', not etiqueta_baja(os.path.join(TS, 'AppTests.exe')), out[:200])
ts.cierra()

borra(BASE)
mc.fin('escritor-guardado battery')
