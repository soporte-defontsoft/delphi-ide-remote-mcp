"""E2E battery for v0.63.0-beta - the field round-10 findings.

The fourth wave of agents (security, contracts, a real programming job) went
at the 0.62 server through nothing but MCP. What they found, turned into
checks. The one that matters most is P2: a runner printing "Fail: x" was
counted as nothing at all, so a RED suite came back green - the only time
this server has ever called broken code working.

  R1  paserver test-connection dials only allowed hosts (SSRF, second door)
  R3  changeset commit refuses on a changed file instead of crashing
  B2  a dotted RTL namespace cannot hijack the compiler's own units
  B3  deleting a folder tells the truth: whole, or - with somebody inside -
      not at all, and a retry leaves no copy either
  B4  a bad project kind names the kinds that exist
  B5  a caller's mistake is never "Error executing tool:"
  B6  commit reports the delta once per FILE, with the right sign
  P1  naming a build folder as root lists what is inside it
  P2  PASS/FAIL counting is case-insensitive and near misses are declared
  P3  the timeout note does not contradict its own answer
  P4  nobuild with no binary does not claim it compiled
  P6  the changeset kind refusal includes delete-line
  P7  hover/definition on a non-Delphi file say so
  P8  an invented test platform is refused
  D1  rename gives an anchor that can be pasted, and a column
  D3  changeset create normalises line endings like delphi_create
  D5  preview says which line each anchor resolved to
  F5  an IPv6 git URL parses as a host, not as "["
  ..  help survives a one-letter typo; a bad sha256 does not punish the file

Usage:  python tests/python/test_round10.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re, base64, subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('round10')
EXE = mc.copia_exe(BASE)


def spawn(extra_env=None):
    # sin las DELPHI_MCP_* de quien la lanza (GIT_REMOTES y REMOTE_HOSTS
    # incluidas: R1 mide la puerta con la lista vacia)
    env = mc.entorno({'DELPHI_MCP_ROOTS': BASE, 'DELPHI_MCP_ALLOW_TESTS': '1'})
    env.update(extra_env or {})
    # hasta 900 s por llamada: compila y ejecuta tests
    return mc.Stdio(EXE, env, nombre='r10', t=900)


def J(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


def cid_de(r):
    """El id de un changeset recien abierto, por SU forma (hhnnss-secuencia-
    8 hex, ChangesetBegin), no por la frase que lo rodea; '' si no se abrio."""
    return mc.id_changeset(r) if mc.abre(r, 'SN_CHANGESET_BEGUN_FMT') else ''


A = spawn()

# ------------------------------------------------------------ R1: paserver --
# 198.51.100.x es rango de documentacion: ninguna maquina real tiene un perfil ahi,
# asi que el test mide la puerta y no el estado de este ordenador.
r = A.call('delphi_paserver', {'command': 'test-connection', 'host': '198.51.100.9',
                                'port': '3131'}, t=120)
check('R1 sondear un host a mano: RECHAZADO (era el mismo SSRF que git)',
      mc.rechazado(r) and mc.es(r, 'SR_PASERVER_HOST_DENIED_FMT') and 'RemoteHosts' in r, r[:250])
r = A.call('delphi_paserver', {'command': 'test-connection', 'host': 'example.com',
                                'port': '80'}, t=120)
check('R1 ...y a Internet tambien', mc.rechazado(r) and mc.es(r, 'SR_PASERVER_HOST_DENIED_FMT'), r[:200])
B = spawn({'DELPHI_MCP_REMOTE_HOSTS': '198.51.100.9'})
r = B.call('delphi_paserver', {'command': 'test-connection', 'host': '198.51.100.9',
                                'port': '59999'}, t=120)
check('R1 el host que el operador permite SI se sondea',
      not mc.es(r, 'SR_PASERVER_HOST_DENIED_FMT') and 'tcpReachable' in r, r[:200])
B.mata()

# -------------------------------------------------------------- R3: commit --
CS = os.path.join(BASE, 'cs')
os.makedirs(CS)
N = os.path.join(CS, 'Nota.txt')
open(N, 'w', encoding='utf-8', newline='\r\n').write('uno\ndos\ntres\n')
r = A.call('delphi_changeset', {'command': 'begin'})
CID = cid_de(r)
A.call('delphi_changeset', {'command': 'stage', 'id': CID, 'kind': 'edit',
                             'path': N, 'old': 'dos', 'new': 'DOS'})
A.call('delphi_changeset', {'command': 'preview', 'id': CID})
A.call('delphi_textedit', {'path': N, 'old': 'tres', 'new': 'TRES'})
r = A.call('delphi_changeset', {'command': 'commit', 'id': CID})
check('R3 fichero cambiado tras el preview: RECHAZADO, sin Access Violation',
      mc.rechazado(r) and mc.es(r, 'SR_CHANGESET_FILE_CHANGED_FMT') and 'Access violation' not in r, r[:250])
check('R3 ...y el fichero sigue como lo dejo el de fuera',
      open(N, encoding='utf-8').read().count('TRES') == 1, open(N, encoding='utf-8').read())
A.call('delphi_changeset', {'command': 'rollback', 'id': CID})

# --------------------------------------------------------------- B2: RTL ----
PRJ = os.path.join(BASE, 'App')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'App', 'dir': PRJ})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
DPROJ = os.path.join(PRJ, 'App.dproj')
r = A.call('delphi_create', {'kind': 'unit', 'name': 'System.SysUtils', 'project': DPROJ})
check('B2 un nombre CUALIFICADO de la RTL: RECHAZADO (es el de una unidad de la biblioteca)',
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_RTLNAME_FMT') and not os.path.exists(os.path.join(PRJ, 'System.SysUtils.pas')),
      r[:250])
r = A.call('delphi_create', {'kind': 'unit', 'name': 'Vcl.Forms', 'project': DPROJ})
check('B2 ...y cualquier otra unidad de la biblioteca', mc.rechazado(r) and mc.es(r, 'SR_CREATE_RTLNAME_FMT'), r[:200])
# V33 de la 1.23: el juez es la biblioteca que resuelve dcc (las .dcu de su
# Search Path), no dos listas a mano: colgar de uno de sus espacios se niega
# aunque la unidad no exista, tambien por un ambito (Generics.Collections es
# System.Generics.Collections: pasaba), y una unidad de un componente
# registrado (Indy) es tan de la biblioteca como la RTL (pasaba)
for nombre, msg in (('Vcl.NoExisteNunca', 'SR_CREATE_RTLNS_FMT'), ('Generics.Collections', 'SR_CREATE_RTLNS_FMT'),
                    ('IdHTTP', 'SR_CREATE_RTLNAME_FMT')):
    r = A.call('delphi_create', {'kind': 'unit', 'name': nombre, 'project': DPROJ})
    check('B2 %s: RECHAZADO (%s)' % (nombre, msg), mc.rechazado(r) and mc.es(r, msg)
          and not os.path.exists(os.path.join(PRJ, nombre + '.pas')), r[:250])
# ...y un nombre corto que solo tapa por un AMBITO (SysUtils es System.SysUtils,
# Consts es Vcl.Consts) se crea con una NOTA, no se niega (David, 25-oct-2026):
# solo afecta a codigo que escriba el nombre sin cualificar. SysUtils se negaba.
# Los ambitos son los de SU proyecto (V106 de la 1.23.1): esta consola no tiene
# Vcl, y en ella "uses Consts" no encuentra nada (F2613, medido con dcc); la nota
# le decia que tapaba Vcl.Consts, y esta bateria lo daba por bueno
PRJV = os.path.join(BASE, 'AppV')
r = A.call('delphi_create', {'kind': 'project-vcl', 'name': 'AppV', 'dir': PRJV})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
for nombre, dproj, carpeta, tapa in (('SysUtils', DPROJ, PRJ, 'System.SysUtils'),
                                     ('Consts', DPROJ, PRJ, ''),
                                     ('Consts', os.path.join(PRJV, 'AppV.dproj'), PRJV, 'Vcl.Consts')):
    r = A.call('delphi_create', {'kind': 'unit', 'name': nombre, 'project': dproj})
    creada = mc.abre(r, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT') and os.path.exists(os.path.join(carpeta, nombre + '.pas'))
    if tapa:
        check('B2 %s en %s: se crea con la nota de lo que tapa por SUS ambitos (%s)' % (
              nombre, os.path.basename(dproj), tapa),
              creada and mc.es(r, 'SN_CREATE_NOMBRE_TAPADO_FMT') and tapa in r
              and os.path.basename(dproj) in r, r[:400])
    else:
        check('B2 %s en %s: sin nota, sus ambitos no la tapan' % (nombre, os.path.basename(dproj)),
              creada and not mc.es(r, 'SN_CREATE_NOMBRE_TAPADO_FMT'), r[:400])
r = A.call('delphi_create', {'kind': 'unit', 'name': 'MiEmpresa.Datos', 'project': DPROJ})
check('B2 un espacio de nombres PROPIO sigue valiendo, y sin nota', mc.abre(r, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT')
      and not mc.es(r, 'SN_CREATE_NOMBRE_TAPADO_FMT'), r[:200])
r = A.call('delphi_create', {'kind': 'project-web', 'name': 'X', 'dir': os.path.join(BASE, 'X')})
# (revisor de baterias de la 1.27) B4 y P6 con su id: los nombres los traia tambien cualquier eco o nota
check('B4 un kind de proyecto inventado nombra los que existen',
      mc.abre(r, 'SR_CREATE_PROJECT_KIND') and 'project-console' in r and 'project-vcl' in r, r[:250])

# ---------------------------------------------------------------- B3: rm ----
D = os.path.join(BASE, 'paraborrar')
os.makedirs(os.path.join(D, 'sub'))
open(os.path.join(D, 'sub', 'a.txt'), 'w').write('a')
# con un programa dentro (su carpeta actual) Windows no deja llevarsela: ni la mitad, ni una copia por intento
antes = len(mc.copias(BASE, None, 'CAJON_BORRADOS'))
dentro = subprocess.Popen(['ping', '-n', '60', '127.0.0.1'], cwd=D, stdout=subprocess.DEVNULL)
try:
    for intento in (1, 2):
        r = A.call('delphi_delete', {'path': D})
        check('B3 una carpeta en uso, intento %d: se niega, sigue entera y no hay copia' % intento,
              mc.abre(r, 'SR_FILE_DELETE_LOCKED_FMT') and os.path.isfile(os.path.join(D, 'sub', 'a.txt')) and
              len(mc.copias(BASE, None, 'CAJON_BORRADOS')) == antes, r[:300])
finally:
    dentro.kill()
    dentro.wait()
r = A.call('delphi_delete', {'path': D})
check('B3 ya sin nadie dentro: borrada de verdad, con UNA copia',
      mc.abre(r, 'SK_FILE_BORRADO_PAPELERA_FMT') and not os.path.isdir(D) and
      len(mc.copias(BASE, None, 'CAJON_BORRADOS')) == antes + 1, r[:300])

# ------------------------------------------------------------------- B5 -----
GHOST = os.path.join(PRJ, 'NoExiste.pas')
for tool in ('delphi_symbols',):
    r = A.call(tool, {'path': GHOST})
    # v1.0.4-beta: el prefijo pasa a "error:". La regla 11 de las propias
    # convenciones lo dice: "RECHAZADO:" es "te lo he denegado a proposito,
    # no insistas" y "error:" es "no he podido (no existe...): corrige y
    # repite" - con un fichero que falta como ejemplo literal. Lo que esta
    # linea vigila de verdad (que no salga como fallo interno) no cambia.
    check('B5 %s con un fichero que no esta: "error:", no fallo interno' % tool,
          mc.resultado(r) == 'NOT_FOUND' and mc.es(r, 'SR_LSP_NO_FILE_FMT'),
          r[:200])
r = A.call('delphi_hover', {'path': GHOST, 'line': 0, 'character': 0})
check('B5 hover igual', mc.resultado(r) == 'NOT_FOUND' and mc.es(r, 'SR_LSP_NO_FILE_FMT'), r[:200])
# (era name=X; desde la 1.22.0 name es un parametro de delphi_config -set-property- y
# la respuesta es CFG-110 "no va con este comando", que es otra cosa)
r = A.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'nombre': 'X'})
check('B5 un parametro que no existe es "error:", no "Error executing tool:"',
      mc.resultado(r) == 'INVALID_PARAM' and mc.abre(r, 'SR_SYS_UNKNOWN_PARAM_FMT'), r[:200])

# ------------------------------------------------------------- B6/D3/D5 ----
DELTA = os.path.join(CS, 'Delta.txt')
open(DELTA, 'w', encoding='utf-8', newline='\r\n').write('a\nb\nc\nd\n')
r = A.call('delphi_changeset', {'command': 'begin'})
CID2 = cid_de(r)
A.call('delphi_changeset', {'command': 'stage', 'id': CID2, 'kind': 'edit',
                             'path': DELTA, 'old': 'a', 'new': 'A'})
# con su old: sin el, delete-line solo borra una linea EN BLANCO (M-4 del
# revisor de la noche del 10-oct; la 'c' tiene texto)
A.call('delphi_changeset', {'command': 'stage', 'id': CID2, 'kind': 'delete-line',
                             'path': DELTA, 'atline': 3, 'old': 'c'})
NUEVO = os.path.join(CS, 'Nuevo.pas')
A.call('delphi_changeset', {'command': 'stage', 'id': CID2, 'kind': 'create',
                             'path': NUEVO,
                             'content': 'unit Nuevo;\ninterface\nimplementation\nend.\n'})
pv = J(A.call('delphi_changeset', {'command': 'preview', 'id': CID2}))
ops = pv.get('operations', [])
check('D5 preview dice en que linea resolvio el ancla',
      any(o.get('atline') for o in ops if o.get('kind') == 'edit'), str(pv)[:300])
r = A.call('delphi_changeset', {'command': 'commit', 'id': CID2})
# el delta se cuenta SIN la nota SYS-045 (1.29.1): esa nombra la copia de la papelera, y su
# ruta repite 'Delta.txt'
cuerpo, nota = mc.parte_por_nota(r, 'SN_COPIAS_DE_LA_LLAMADA_FMT')
check('B6 el commit da el delta UNA vez por fichero',
      cuerpo.count('Delta.txt') == 1, r[:400])
check('B6c ...y la nota SYS-045 nombra la copia de Delta.txt en la papelera (Nuevo.pas no tenia antes)',
      ('\\%s\\' % mc.PAPELERA) in nota and 'Delta.txt' in nota and 'Nuevo.pas' not in nota, r[-300:])
check('B6 ...y no le pone "+" a lo que quita',
      any('Delta.txt' in l and '(-1 lines in total)' in l for l in r.splitlines()), r[:400])
raw = open(NUEVO, 'rb').read()
check('D3 un create dentro de un changeset nace en CRLF, como delphi_create',
      raw.count(b'\r\n') >= 4 and b'\n' not in raw.replace(b'\r\n', b''),  # ni un LF suelto
      repr(raw[:60]))

# ------------------------------------------------------------------ P1 -----
OUT = os.path.join(PRJ, 'Win64', 'Debug')
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'App.exe'), 'wb').write(b'MZ')
j = J(A.call('delphi_list', {'root': os.path.join(PRJ, 'Win64'), 'pattern': '*'}))
check('P1 nombrar Win64 como root SI lista lo que hay debajo',
      j.get('total', 0) >= 1, str(j)[:250])
j = J(A.call('delphi_list', {'root': PRJ}))
check('P1b sin pattern se dice que solo salen ficheros Delphi',
      'maskNote' in j, str(j)[:250])

# --------------------------------------------------------------- P2/P3/P4 --
T = os.path.join(BASE, 'MiTest')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'MiTest', 'dir': T})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
open(os.path.join(T, 'MiTest.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
    "program MiTest;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils;\n\nbegin\n"
    "  Writeln('PASS uno');\n"
    "  Writeln('Fail dos capitalizado');\n"
    "  Writeln('FAILED tres');\n"
    "  Writeln('pass cuatro en minusculas');\n"
    "  Writeln('[ OK ] cinco no debe contar');\n"
    "  Halt(1);\nend.\n")
j = J(A.call('delphi_test', {'command': 'run', 'project': os.path.join(T, 'MiTest.dproj')},
           t=900))
check('P2 "Fail" y "FAILED" CUENTAN como fallo (un rojo ya no sale verde)',
      j.get('failed', 0) >= 2 and j.get('result') == 'fail', str(j)[:350])
check('P2 "pass" en minusculas cuenta', j.get('passed', 0) >= 2, str(j)[:300])
check('P2 el senuelo entre corchetes NO cuenta pero SE DECLARA',
      j.get('linesNotCounted', 0) >= 1, str(j)[:350])
r = A.call('delphi_test', {'command': 'run', 'project': os.path.join(T, 'MiTest.dproj'),
                            'platform': 'Marte'}, t=300)
# (la negativa sola, como las demas de delphi_test: llevaba project y framework porque se juzgaba despues de
# leer su fuente, y la fuente de un build se elige ya con su plataforma y su config - C4 de la 1.35)
check('P8 una plataforma inventada: RECHAZADA', mc.rechazado(r) and mc.es(r, 'SR_TEST_PLATFORM_UNKNOWN_FMT'), r[:200])
r = A.call('delphi_test', {'command': 'run', 'project': os.path.join(T, 'MiTest.dproj'),
                            'config': 'Release', 'nobuild': True}, t=300)
check('P4 nobuild sin binario no dice que compilo: dice que NO hay binario',
      mc.abre(r, 'SR_TEST_NOBINARY_NOBUILD') and not mc.es(r, 'SR_TEST_NOBINARY'), r[:250])

# ------------------------------------------------------------------ P6/P7 --
_r = A.call('delphi_changeset', {'command': 'begin'})
CID3 = cid_de(_r)
r = A.call('delphi_changeset', {'command': 'stage', 'id': CID3, 'kind': 'chapuza',
                                 'path': DELTA})
check('P6 el rechazo de kind incluye delete-line', mc.abre(r, 'SR_CHANGESET_KIND') and 'delete-line' in r, r[:200])
TXT = os.path.join(BASE, 'Nota2.txt')
open(TXT, 'w', encoding='utf-8').write('esto no es pascal\n')
r = A.call('delphi_hover', {'path': TXT, 'line': 0, 'character': 1})
check('P7 hover sobre algo que no es Delphi lo dice',
      mc.rechazado(r) and mc.es(r, 'SR_LSP_NOT_SOURCE_FMT'), r[:200])
r = A.call('delphi_definition', {'path': TXT, 'line': 0, 'character': 1})
check('P7 definition igual', mc.rechazado(r) and mc.es(r, 'SR_LSP_NOT_SOURCE_FMT'), r[:200])

# ------------------------------------------------------------------- D1 ----
UPAS = os.path.join(PRJ, 'UCalc.pas')
open(UPAS, 'w', encoding='utf-8', newline='\r\n').write(
    'unit UCalc;\n\ninterface\n\nfunction Doble(A: Integer): Integer;\n\n'
    'implementation\n\nfunction Doble(A: Integer): Integer;\nbegin\n'
    '    Result := A * 2;\nend;\n\n'
    # dos apariciones en UNA linea sangrada: lo que prometen los dos D1
    'function Cuadruple(A: Integer): Integer;\nbegin\n'
    '    Result := Doble(Doble(A));\nend;\n\nend.\n')
A.call('delphi_config', {'project': DPROJ, 'command': 'add-unit', 'path': UPAS})
j = J(A.call('delphi_rename_symbol', {'path': UPAS, 'line': 4, 'character': 9,
                                       'newname': 'Triple'}, t=600))
chg = mc.aciertos(j, 'changes')
_disco = open(UPAS, encoding='utf-8', newline='').read().split('\r\n')
_L = _disco.index('    Result := Doble(Doble(A));') + 1  # 1-based, como 'line'
_doble = [c for c in chg if c.get('line') == _L]
check('D1 cada cambio trae su linea tal cual (el ancla, con su indentacion), no el texto recortado',
      len(chg) == 4 and all(c.get('text') == _disco[c['line'] - 1] for c in chg)
      and any(c['text'].startswith('    ') for c in _doble) and not any('anchor' in c for c in chg),
      str(chg)[:300])
check('D1 ...y la columna, para dos apariciones en una misma linea',
      sorted(c.get('character0') for c in _doble) == [14, 20],
      str(chg)[:300])

# -------------------------------------------------------------- F5 / varios -
r = A.call('delphi_git', {'repo': os.path.join(BASE, 'clon6'), 'command': 'clone',
                           'message': 'http://[::1]:3131/mcp'})
check('F5 una URL IPv6 se lee como host, no como "["',
      mc.rechazado(r) and mc.es(r, 'SR_GIT_REMOTE_OFF_FMT') and '::1' in r, r[:250])
check('F5b un clone rechazado no deja la carpeta destino',
      not os.path.isdir(os.path.join(BASE, 'clon6')), os.path.isdir(os.path.join(BASE, 'clon6')))
r = A.call('delphi_help', {'command': 'tool', 'name': 'delphi_edt'})
check('help aguanta una errata de una letra',
      'delphi_edit' in r and (mc.es(r, 'SN_HELP_ASSUMED_FMT') or '"tool"' in r), r[:250])
# ...pero no una de DOS: delphi_nope contestaba el contrato de delphi_move
r = A.call('delphi_help', {'command': 'tool', 'name': 'delphi_nope'})
check('help NO asume una tool a dos letras', mc.resultado(r) == 'NOT_FOUND' and
      not mc.es(r, 'SN_HELP_ASSUMED_FMT'), r[:250])
r = A.call('delphi_upload', {'path': os.path.join(BASE, 'x.bin'),
                              'chunkbase64': base64.b64encode(b'abc').decode(),
                              'sha256': 'no-es-un-hash'})
check('un sha256 mal escrito rechaza el PARAMETRO, no castiga al fichero',
      mc.rechazado(r) and mc.es(r, 'SR_UPLOAD_BAD_SHA_FMT') and not os.path.exists(os.path.join(BASE, 'x.bin.corrupt')), r[:250])
j = J(A.call('delphi_projects', {'name': 'no-hay-nada-asi'}))
check('projects sin coincidencias dice cuantos hay', 'note' in j, str(j)[:200])

A.mata()
mc.fin('round-10 battery')
