"""E2E battery for v0.62.0-beta - the field round-9 findings.

Three more agents worked the 0.60 server through nothing but MCP on
2026-08-25 (security, contracts, and a real programming job) and came back
with another forty. This battery is the ones that became code.

  R1  git refuses an explicit remote URL unless the operator allowed the host
      (since 1.19.0 a remote goes by its NAME: a URL in the call is GIT-049,
      and the URL a named remote has still needs the operator's host)
  R3  a delete that did not delete says so instead of claiming success
  B1  git merge takes a branch name (or action=abort), never options
  B2  a test killed by the timeout is told apart from one that fails
  B3  diagnostics on a non-Delphi file refuses instead of looping forever
  B4  a read range that runs backwards is refused, not answered empty
  F1  an upload offset that lands mid-file is refused (it truncated the tail)
  F2  changeset preview re-validates the plan instead of trusting the stage
  F3  a second quarantined upload does not overwrite the first
  F4  a changeset id is a capability: status shows only its public half
  F6  ANY drive letter is masked, and a UNC host never travels
  M3  a project file is refused at stage, not at commit
  M3b ...and a .dpk is not one: it is a source, staged and written (the stage
      refused it with CHSET-018, "the commit would have refused it", and
      delphi_edit - the commit's own writer - writes it; measured 18-oct-2026)
  P3  rename answers 1-based lines (and line0 alongside)
  P4  git's own list of commands is complete
  P7  delphi_projects on a root that is not there is an error
  P8  symbols on a file that is not Delphi says so
  C1  create kind=unit says it needs "project", not "dir"
  C2  delphi_list accepts path= as well as root=
  C3  delphi_test says which platform it builds and runs
  C7  delete's answer does not contradict itself
  F11 a report kind nobody knows is announced, not silently refiled
  F12 components says when it ignores "filter"

Usage:  python tests/python/test_round9.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re, base64, subprocess


import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('round9')
EXE = mc.copia_exe(BASE)


def spawn(extra_env=None):
    # mc.entorno quita las DELPHI_MCP_* heredadas (DELPHI_MCP_GIT_REMOTES
    # incluida: R1 la quiere sin poner salvo en B)
    env = mc.entorno({'DELPHI_MCP_ROOTS': BASE, 'DELPHI_MCP_ALLOW_TESTS': '1'})
    env.update(extra_env or {})
    return mc.Stdio(EXE, env, nombre='r9', t=900)


def J(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


A = spawn()

# ------------------------------------------------------------ R1: git URLs --
REPOD = os.path.join(BASE, 'repo')
os.makedirs(REPOD)
A.call('delphi_git', {'repo': REPOD, 'command': 'init'})
# 1.19.0: el remoto va por su NOMBRE; una URL escrita en la llamada no es un
# remoto del repo (GIT-049) y no se conecta a ella
r = A.call('delphi_git', {'repo': REPOD, 'command': 'fetch', 'remote': 'http://127.0.0.1:3131/mcp'})
check('R1 una URL escrita en la llamada: no es un remoto del repo (GIT-049), sin conectar',
      mc.rechazado(r) and mc.es(r, 'SR_GIT_REMOTO_NO_ESTA_FMT') and '(none)' in r, r[:250])
r = A.call('delphi_git', {'repo': os.path.join(BASE, 'clon'), 'command': 'clone',
                          'message': 'https://198.51.100.7/evil.git'})
check('R1 clone con URL no permitida: RECHAZADO', mc.rechazado(r) and mc.es(r, 'SR_GIT_REMOTE_OFF_FMT'), r[:200])
# (1.7.7) un nombre que NO es un remoto del repo - recien hecho, no tiene
# ninguno - ya no llega a git, que decia que "origin" no parecia un
# repositorio: se dice aqui, con los remotos que hay. El remoto de verdad
# lo monta el git de la maquina (la tool no anade remotos): es andamio
r = A.call('delphi_git', {'repo': REPOD, 'command': 'push', 'remote': 'origin', 'ref': 'main'})
check('R1 un nombre que no es un remoto del repo: lo dice, con los que tiene (GIT-049)',
      mc.es(r, 'SR_GIT_REMOTO_NO_ESTA_FMT') and '(none)' in r, r[:250])
# (1.38) ...y sin nombrar ninguno, en un repo que no tiene remotos: la orden no tiene a donde ir y se dice (GIT-106).
# Llegaba a git, que aconseja "git remote add" - que esta tool no hace -, y fetch decia "done" sin hacer nada (los
# tests de cliente de Sonnet y de Fable, 25-dic-2026: ROJO contra la r14)
sin = {c: A.call('delphi_git', {'repo': REPOD, 'command': c}) for c in ('pull', 'push', 'fetch', 'ls-remote')}
check('R1 pull, push, fetch y ls-remote sin remotos y sin nombrar uno: GIT-106, sin llegar a git',
      all(mc.rechazado(x) and mc.es(x, 'SR_GIT_SIN_REMOTOS_FMT') and not mc.llego_a_git(x) for x in sin.values()),
      ' | '.join('%s: %s' % (c, x[:110]) for c, x in sin.items()))
# ...pero una rama que SIGUE A OTRA RAMA LOCAL (branch.<b>.remote = '.') si tiene a donde ir sin remotos: un pull
# mezcla la local. GIT-106 lo negaba (rev7 y rev8 de la 1.38: ROJO contra el commit 4b7a3a75, que trajo GIT-106; antes funcionaba).
# El repo, por el git de la maquina: es andamio
SIGUE = os.path.join(BASE, 'sigue_a_una_local')
os.makedirs(SIGUE)
for orden in (['git', 'init', '-q', '-b', 'main'], ['git', 'config', 'user.email', 'bateria@example.invalid'],
              ['git', 'config', 'user.name', 'bateria']):
    subprocess.run(orden, cwd=SIGUE, capture_output=True)
for texto, despues in (('uno\n', [['git', 'add', 'a.txt'], ['git', 'commit', '-q', '-m', 'uno'], ['git', 'branch', '--track', 'feat', 'main']]),
                       ('uno\ndos\n', [['git', 'commit', '-q', '-am', 'dos'], ['git', 'switch', '-q', 'feat']])):
    with open(os.path.join(SIGUE, 'a.txt'), 'w', newline='\n') as f:
        f.write(texto)
    for orden in despues:
        subprocess.run(orden, cwd=SIGUE, capture_output=True)
r = A.call('delphi_git', {'repo': SIGUE, 'command': 'pull'})
check('R1 pull sin remotos en una rama que sigue a otra LOCAL: llega a git y trae lo de la otra (no GIT-106)',
      mc.llego_a_git(r) and not mc.fallo(r) and not mc.es(r, 'SR_GIT_SIN_REMOTOS_FMT')
      and open(os.path.join(SIGUE, 'a.txt'), newline='').read().replace('\r\n', '\n') == 'uno\ndos\n', r[:250])
ORIGEN = os.path.join(BASE, 'origen.git')
# 1.19.0: las URLs, como remotos del repo con su nombre (andamio, por el git de la maquina)
for orden, donde in ((['git', 'init', '-q', '--bare', ORIGEN], BASE),
                     (['git', 'remote', 'add', 'origin', ORIGEN], REPOD),
                     (['git', 'remote', 'add', 'local', 'http://127.0.0.1:3131/mcp'], REPOD),
                     (['git', 'remote', 'add', 'evil', 'https://198.51.100.7/evil.git'], REPOD),
                     (['git', 'remote', 'add', 'otro', 'https://otro.example.org/x.git'], REPOD),
                     # un host .invalid (RFC 2606): example.com es real y el fetch
                     # abria HTTPS de verdad desde la maquina (revisor de baterias)
                     (['git', 'remote', 'add', 'permitido', 'https://permitido.invalid/x.git'], REPOD)):
    subprocess.run(orden, cwd=donde, capture_output=True)
r = A.call('delphi_git', {'repo': REPOD, 'command': 'fetch', 'remote': 'local'})
check('R1 un remoto con una URL a localhost: RECHAZADO sin conectar',
      mc.rechazado(r) and mc.es(r, 'SR_GIT_REMOTE_DEL_REPO_OFF_FMT') and 'GitRemotes' in r, r[:250])
r = A.call('delphi_git', {'repo': REPOD, 'command': 'fetch', 'remote': 'evil'})
check('R1 ...y a un host cualquiera tambien', mc.rechazado(r) and mc.es(r, 'SR_GIT_REMOTE_DEL_REPO_OFF_FMT'), r[:200])
# 1.19.0: sin ref (en un repo vacio main no es una revision: GIT-046)
r = A.call('delphi_git', {'repo': REPOD, 'command': 'push', 'remote': 'origin'})
check('R1 un remoto POR NOMBRE sigue permitido (no es una URL): llega a git, que no tiene que enviar',
      mc.llego_a_git(r), r[:300])

B = spawn({'DELPHI_MCP_GIT_REMOTES': 'permitido.invalid'})
r = B.call('delphi_git', {'repo': REPOD, 'command': 'fetch', 'remote': 'otro'})
check('R1 host fuera de la lista del operador: RECHAZADO nombrando la lista',
      mc.rechazado(r) and mc.es(r, 'SR_GIT_REMOTE_HOST_FMT') and 'permitido.invalid' in r, r[:250])
r = B.call('delphi_git', {'repo': REPOD, 'command': 'fetch', 'remote': 'permitido'})
check('R1 el host permitido SI pasa la puerta (falle luego lo que falle)',
      mc.llego_a_git(r), r[:200])
B.mata()
# 1.19.0: los remotos de red de R1, fuera: lo que reescribe el arbol (merge)
# juzga los endpoints LFS de TODOS los remotos del repo (GIT-061)
for nombre in ('local', 'evil', 'otro', 'permitido'):
    subprocess.run(['git', 'remote', 'remove', nombre], cwd=REPOD, capture_output=True)

# --------------------------------------------------------------- B1: merge --
# 1.19.0: sin args; la opcion solo cabe en action (GIT-007) o en branch,
# donde no es una revision (GIT-070)
r = A.call('delphi_git', {'repo': REPOD, 'command': 'merge', 'action': 'no-ff'})
check('B1 merge con opciones: RECHAZADO (rompia el --ff-only)',
      mc.rechazado(r) and mc.es(r, 'SR_GIT_MERGE_ARGS') and 'ff-only' in r, r[:250])
r = A.call('delphi_git', {'repo': REPOD, 'command': 'merge', 'branch': '--no-ff'})
check('B1 merge branch=--no-ff: no es una revision (GIT-070), no llega a git',
      mc.rechazado(r) and mc.es(r, 'SR_GIT_REF_NO_VALE_FMT') and not mc.llego_a_git(r), r[:250])
r = A.call('delphi_git', {'repo': REPOD, 'command': 'merge', 'action': 'abort'})
check('B1 merge action=abort SI se acepta (la salida del merge a medias)',
      mc.llego_a_git(r), r[:200])

# ------------------------------------------------------------- P4: comandos --
# un comando que NO contiene ninguno valido: 'switch' estaba en el eco de
# 'switchh' y pasaba sin la lista (revisor de baterias, 18-oct-2026)
r = A.call('delphi_git', {'repo': REPOD, 'command': 'zzz'})
check('P4 el error enumera TODOS los comandos, switch/merge/stash incluidos',
      mc.abre(r, 'SR_GIT_UNKNOWN_COMMAND_FMT') and 'switch' in r and 'merge' in r and 'stash' in r, r[:250])

# ---------------------------------------------------------- F1/F3: upload ---
U = os.path.join(BASE, 'sub')
os.makedirs(U)
V = os.path.join(U, 'v.txt')
open(V, 'wb').write(b'hello auditor3')
r = A.call('delphi_upload', {'path': V, 'chunkbase64': base64.b64encode(b'XYZ').decode(),
                             'offset': 5})
# RECHAZADO por SU regla (UPLOAD-001): solo el fichero intacto pasaba tambien con cualquier
# otra negativa que no llegara a escribir (revisor de baterias de la 1.27)
check('F1 offset dentro del fichero: RECHAZADO y el fichero INTACTO',
      mc.abre(r, 'SR_UPLOAD_OFFSET_INSIDE_FMT') and open(V, 'rb').read() == b'hello auditor3',
      (r[:200], open(V, 'rb').read()))
j = J(A.call('delphi_upload', {'path': V, 'chunkbase64': base64.b64encode(b'!').decode(),
                               'offset': 14}))
check('F1 offset == tamano (append) SI vale', j.get('size') == 15, str(j)[:200])

BAD = os.path.join(U, 'b.bin')
# a trozos: con el fichero entero en una llamada no se escribe nada (UPLOAD-015, 1.22.0)
for _datos in (b'AAA', b'BBB'):
    for _a in mc.subida_en_dos(BAD, _datos, '0' * 64):
        A.call('delphi_upload', _a)
import glob
# cada subida mala, su copia sellada en el cajon de lo corrupto: la segunda no
# pisa a la primera (sexta revision; desde la A de la 1.19.2 en la papelera, no
# como <nombre>.corrupt al lado)
q_copias = sorted(open(f, 'rb').read() for f in mc.copias(U, os.path.basename(BAD), 'CAJON_CORRUPTOS'))
check('F3 la segunda cuarentena no pisa a la primera sin copia',
      q_copias == [b'AAA', b'BBB'] and not os.path.exists(BAD + '.corrupt'), q_copias)

# ----------------------------------------------------------------- R3: rm ---
D = os.path.join(BASE, 'paraborrar')
os.makedirs(os.path.join(D, 'dentro'))
open(os.path.join(D, 'dentro', 'f.txt'), 'w').write('x')
r = A.call('delphi_delete', {'path': D})
# las DOS cosas: False == False (no borra y no lo dice) pasaba (revisor de baterias)
check('R3 borrar una carpeta la quita DE VERDAD, y solo entonces dice BORRADO',
      mc.abre(r, 'SK_FILE_BORRADO_PAPELERA_FMT') and not os.path.isdir(D), (r[:150], os.path.isdir(D)))

# ------------------------------------------------------- F2/F4/M3 changeset --
CS = os.path.join(BASE, 'tanda')
os.makedirs(CS)
X = os.path.join(CS, 'X.txt')
open(X, 'w').write('uno\n')
r = A.call('delphi_changeset', {'command': 'begin'})
CID = mc.id_changeset(r)
check('F4 el id lleva un secreto (no es solo hora-contador)', len(CID.split('-')) >= 3, CID)
st = J(A.call('delphi_changeset', {'command': 'status'}))
ids = [c.get('id') for c in st.get('changesets', [])]
check('F4 status NO ensena el id completo de nadie',
      all(i != CID for i in ids) and any('...' in (i or '') for i in ids), ids)
A.call('delphi_changeset', {'command': 'stage', 'id': CID, 'kind': 'delete', 'path': X})
A.call('delphi_changeset', {'command': 'stage', 'id': CID, 'kind': 'create', 'path': X,
                            'content': 'dos\n'})
A.call('delphi_changeset', {'command': 'unstage', 'id': CID, 'n': 1})
r = A.call('delphi_changeset', {'command': 'preview', 'id': CID})
check('F2 preview VUELVE a validar el plan tras un unstage',
      mc.rechazado(r) and mc.es(r, 'SR_CHANGESET_VIRT_EXISTS_FMT'), r[:250])
A.call('delphi_changeset', {'command': 'rollback', 'id': CID})

r = A.call('delphi_create', {'kind': 'project-console', 'name': 'Proy', 'dir': os.path.join(BASE, 'Proy')})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
r = A.call('delphi_changeset', {'command': 'begin'})
CID2 = mc.id_changeset(r)
r = A.call('delphi_changeset', {'command': 'stage', 'id': CID2, 'kind': 'edit',
                                'path': os.path.join(BASE, 'Proy', 'Proy.dproj'),
                                'old': '<Platform>Win32</Platform>', 'new': 'x'})
check('M3 un .dproj se rechaza EN EL STAGE, no en el commit',
      mc.rechazado(r) and mc.es(r, 'SR_EDIT_FICHERO_DE_PROYECTO_FMT') and 'delphi_config' in r, r[:250])
A.call('delphi_changeset', {'command': 'rollback', 'id': CID2})
r = A.call('delphi_create', {'kind': 'project-package', 'name': 'Pk', 'dir': os.path.join(BASE, 'Pk')})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
DPK = os.path.join(BASE, 'Pk', 'Pk.dpk')
CID3 = mc.id_changeset(A.call('delphi_changeset', {'command': 'begin'}))
rs = A.call('delphi_changeset', {'command': 'stage', 'id': CID3, 'kind': 'edit', 'path': DPK,
                                 'old': '{$IMPLICITBUILD ON}', 'new': '{$IMPLICITBUILD OFF}'})
A.call('delphi_changeset', {'command': 'preview', 'id': CID3})
rc = A.call('delphi_changeset', {'command': 'commit', 'id': CID3})
check('M3b un .dpk es un fuente, no un fichero de proyecto: se apila y el commit lo escribe',
      not mc.fallo(rs) and not mc.fallo(rc) and b'{$IMPLICITBUILD OFF}' in open(DPK, 'rb').read(),
      (rs[:250], rc[:250]))

# ------------------------------------------------------------- B4/P8/B3 ----
PAS = os.path.join(BASE, 'Proy', 'UAlgo.pas')
open(PAS, 'w', encoding='utf-8').write('unit UAlgo;\r\ninterface\r\nimplementation\r\nend.\r\n')
r = A.call('delphi_read', {'path': PAS, 'fromline': 4, 'toline': 2})
check('B4 rango al reves: RECHAZADO en vez de cuerpo vacio',
      mc.rechazado(r) and mc.es(r, 'SR_READ_RANGE_FMT'), r[:200])
TXT = os.path.join(BASE, 'notas.txt')
open(TXT, 'w', encoding='utf-8').write('esto no es pascal\n')
r = A.call('delphi_symbols', {'path': TXT})
check('P8 symbols sobre algo que no es Delphi: lo dice, no devuelve []',
      mc.rechazado(r) and mc.es(r, 'SR_LSP_NOT_SOURCE_FMT') and '.pas' in r, r[:200])
r = A.call('delphi_diagnostics', {'path': TXT}, t=120)
check('B3 diagnostics sobre algo que no es Delphi: RECHAZADO, sin bucle',
      # desde la sexta revision, el texto de las ocho tools del LSP (LSP-017)
      mc.rechazado(r) and mc.es(r, 'SR_LSP_NOT_SOURCE_FMT') and mc.como_json(r).get('status') != 'in-progress', r[:200])

# ------------------------------------------------------------------- C1/C2 --
# sin project y con un dir RELATIVO: lo que falta, dicho (con uno ABSOLUTO,
# desde la 1.6.0, es una unit SUELTA: C1b)
r = A.call('delphi_create', {'kind': 'unit', 'name': 'USuelta', 'dir': 'relativa'})
check('C1 kind=unit sin project: dice exactamente lo que falta',
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_UNIT_NEED_PROJECT') and 'project' in r and 'dir' in r, r[:250])
r = A.call('delphi_create', {'kind': 'unit', 'name': 'USuelta', 'dir': BASE})
check('C1b kind=unit sin project y con dir ABSOLUTO: la unit SUELTA (1.6.0)',
      mc.abre(r, 'SN_CREATE_UNIT_SUELTA_FMT') and os.path.exists(os.path.join(BASE, 'USuelta.pas')), r[:250])
j = J(A.call('delphi_list', {'path': os.path.join(BASE, 'Proy')}))
check('C2 delphi_list acepta path= igual que root=', j.get('total', 0) >= 1, str(j)[:200])

# --------------------------------------------------------------------- P7 ---
r = A.call('delphi_projects', {'root': os.path.join(BASE, 'no-existe-esto')})
check('P7 un root inexistente es un ERROR, no "0 proyectos"',
      mc.resultado(r) == 'NOT_FOUND' and mc.es(r, 'SR_PROJECTS_NO_ROOT_FMT'), r[:200])

# ----------------------------------------------------------------- C3/B2 ----
TDIR = os.path.join(BASE, 'MiTest')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'MiTest', 'dir': TDIR})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
open(os.path.join(TDIR, 'MiTest.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
    "program MiTest;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils;\n\n"
    "begin\n  Writeln('PASS uno');\n  Sleep(120000);\nend.\n")
j = J(A.call('delphi_test', {'command': 'discover', 'path': TDIR}))
# 1.15.1: la plataforma es la de CADA proyecto (la por defecto del .dproj, como
# el IDE; delphi_create la deja en Win64), y va en su entrada
check('C3 discover dice EN QUE plataforma se ejecutara y donde puede escribir',
      any(p.get('platform') == 'Win64' for p in mc.ficheros(j, 'projects')) and
      mc.es(j.get('runsOn') or '', 'SN_TEST_RUNS_ON'), str(j)[:400])
check('M4 ...y que formato de salida se cuenta',
      mc.es(j.get('countsFormat') or '', 'SN_TEST_CONSOLE_FORMAT'), str(j)[:400])
# 1.29.3: UNA vez, en la raiz: en cada proyecto de consola era el mismo texto, y 62 de ellos llenaban 44 de los
# 63 KB de un discover de test-mcp-server (paso del tope del cliente, 21-nov-2026)
check('M4b ...una vez, no en cada proyecto',
      not any('countsFormat' in p for p in mc.ficheros(j, 'projects')), str(j)[:400])
j = J(A.call('delphi_test', {'command': 'run', 'project': os.path.join(TDIR, 'MiTest.dproj'),
                             'timeoutms': 3000}, t=900))
check('B2 un test cortado por tiempo se DISTINGUE de uno que falla',
      j.get('result') == 'timeout' and j.get('timedOut') is True, str(j)[:400])
check('B2 ...y explica por que no hay salida', mc.es(j.get('timeoutNote') or '', 'SN_TEST_TIMEOUT_NOTE'), str(j)[:300])
check('C3 el resultado dice la plataforma que corrio', j.get('platform') == 'Win64', str(j)[:250])
r = A.call('delphi_test', {'command': 'run', 'project': os.path.join(TDIR, 'MiTest.dproj'),
                           'config': 'Inventada'}, t=900)
check('F3(test) una config que no existe: RECHAZADA nombrando las que hay',
      mc.rechazado(r) and mc.es(r, 'SR_TEST_CONFIG_FMT') and 'Debug' in r, r[:250])  # la negativa sola (C4 de la 1.35)

# --------------------------------------------------------------------- F6 ---
# El enmascarado ya no es una lista blanca C/D... y al generalizarlo se comio
# un separador de ruta normal (en JSON un "\" viaja como "\\", que es
# exactamente la forma de una UNC). Las dos cosas, fijadas aqui.
jw = J(A.call('delphi_list', {'root': os.path.join(BASE, 'Proy')}))
paths = [f.get('path', '') for f in mc.ficheros(jw)]
check('F6 una ruta normal NO se rompe al enmascarar (srvhost fantasma)',
      paths and all('srvhost' not in p for p in paths), paths[:2])
check('F6 ...y sigue viajando virtualizada',
      paths and all(mc.es_virtual(p) for p in paths), paths[:2])

# ------------------------------------------------------------ C7/F11/F12 ----
UNIT = os.path.join(BASE, 'Proy', 'UBorrar.pas')
r = A.call('delphi_create', {'kind': 'unit', 'name': 'UBorrar',
                             'project': os.path.join(BASE, 'Proy', 'Proy.dproj')})
r = A.call('delphi_delete', {'path': UNIT})
check('C7 el mensaje de borrado no se contradice a si mismo',
      mc.abre(r, 'SK_FILE_BORRADO_PAPELERA_FMT') and not mc.es(r, 'SN_UNIT_REMOVED_FMT'), r[:300])
r = A.call('delphi_report', {'kind': 'invento', 'title': 'x', 'message': 'y', 'agent': 'r9'})
check('F11 un kind inventado se archiva como bug PERO se dice',
      mc.es(r, 'SN_REPORT_KIND_FMT'), r[:250])
r = A.call('delphi_components', {'platform': 'Win64', 'filter': 'algo'})
check('F12 components con platform y filter: lo dice y no contesta a medias (COMP-011, desde la 1.22.2 como '
      'las hermanas; antes una nota y la respuesta)', mc.es(r, 'SR_COMPONENTS_NO_VA_CON_MODO_FMT') and
      mc.resultado(r) == 'INVALID_PARAM', r[:250])

A.mata()
mc.fin('round-9 battery')
