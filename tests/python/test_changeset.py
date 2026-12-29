"""E2E battery for v0.51.0-beta - delphi_changeset: multi-file transactions.

Acceptance criteria (external review 2026-08-24, adopted):
  - a batch where operation N fails leaves ZERO net changes (byte-exact);
  - a file changed externally between preview and commit refuses the batch;
  - encodings survive (CP1252 + CRLF untouched in unedited regions);
  - commit without a clean preview is blocked.

Usage:  python tests/python/test_changeset.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re, sys, hashlib
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('changeset')
EXE = mc.copia_exe(BASE)

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE}), nombre='cs')
call = srv.call

def sha(p): return hashlib.sha256(open(p, 'rb').read()).hexdigest()
def cs(args):
    r = call('delphi_changeset', args)
    return r
def begin():
    r = cs({'command': 'begin'})
    if not mc.abre(r, 'SN_CHANGESET_BEGUN_FMT'):
        print('BEGIN FALLO:', r[:300])
        sys.exit(2)
    # el id por su FORMA (hhnnss-secuencia-secreto), no por la palabra que
    # lo precede en la frase
    return mc.id_changeset(r)

# ---- fixtures: CP1252 + CRLF file with accents, and friends ----
A_PATH = os.path.join(BASE, 'UnoAcentos.pas')
A_BYTES = ('unit UnoAcentos;\r\n\r\ninterface\r\n\r\n// gesti\xf3n de acci\xf3n\r\n'
           'const C1 = 1;\r\nconst C2 = 2;\r\n\r\nimplementation\r\n\r\nend.\r\n').encode('cp1252')
open(A_PATH, 'wb').write(A_BYTES)
B_PATH = os.path.join(BASE, 'Dos.txt')
open(B_PATH, 'w', encoding='utf-8', newline='\n').write('linea uno\nlinea dos\nlinea tres\n')

# ---- 1. happy path: edit + create + move + delete, all-or-all ----
cid = begin()
check('begin devuelve id', bool(cid), cid)
r = cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': A_PATH,
        'old': 'const C1 = 1;', 'new': 'const C1 = 111;'})
check('stage edit', mc.abre(r, 'SN_CHANGESET_STAGED_FMT') and ' edit ' in r, r[:150])
r = cs({'command': 'stage', 'id': cid, 'kind': 'create', 'path': os.path.join(BASE, 'Nuevo.md'),
        'content': '# nuevo\n'})
check('stage create', mc.abre(r, 'SN_CHANGESET_STAGED_FMT') and ' create ' in r, r[:150])
r = cs({'command': 'stage', 'id': cid, 'kind': 'move', 'path': B_PATH,
        'dest': os.path.join(BASE, 'DosMovido.txt')})
check('stage move', mc.abre(r, 'SN_CHANGESET_STAGED_FMT') and ' move ' in r, r[:150])
r = cs({'command': 'preview', 'id': cid})
j = json.loads(r)
check('preview limpio', j.get('unresolved') == 0 and j.get('ready') is True and  # ready (A30, 1.37)
      j.get('filesCount') == 4 and 'files' not in j, r[:300])  # filesCount (1.15.0)
r = cs({'command': 'commit', 'id': cid})
check('commit completo', mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT'), r[:200])
disk = open(A_PATH, 'rb').read()
check('edit aplicado con encoding intacto', b'C1 = 111' in disk and b'gesti\xf3n' in disk and b'\r\n' in disk, disk[:80])
check('create aplicado', os.path.exists(os.path.join(BASE, 'Nuevo.md')))
check('move aplicado', os.path.exists(os.path.join(BASE, 'DosMovido.txt')) and not os.path.exists(B_PATH))

# ---- 2. batch of 10 where op 7 fails -> ZERO net changes ----
files = []
for i in range(10):
    p = os.path.join(BASE, 'lote%d.txt' % i)
    open(p, 'wb').write(('valor %d\r\nancla %d\r\n' % (i, i)).encode('utf-8'))
    files.append(p)
before = {p: sha(p) for p in files}
cid = begin()
for i in range(10):
    cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': files[i],
        'old': 'valor %d' % i, 'new': 'valor %d cambiado' % i})
r = cs({'command': 'preview', 'id': cid})
j = json.loads(r)
check('preview del lote resuelve (la trampa es en apply)', j.get('unresolved') == 0, r[:300])
# la trampa: en el commit, el fichero de la operacion 7 lo tiene abierto OTRO
# proceso, que deja leerlo (la huella pasa) pero no reemplazarlo -> las 6
# primeras ya escritas, la 7 falla. Hasta la 1.19.0 la trampa eran dos edits
# que anclaban en la misma linea, y eso ya lo ve el preview (1.19.1,
# test_changeset_solape_1191)
with mc.bloqueado(files[6], lectura=True):
    r = cs({'command': 'commit', 'id': cid})
# ...y falla en la 7: un commit que cayera ANTES de escribir nada (un
# pre-chequeo) daba "cero cambios" sin pasar por el deshacer de las 6
# (revisor de baterias, 18-oct-2026)
check('commit falla en la operacion 7 y hace ROLLBACK COMPLETO',
      mc.abre(r, 'SR_CHANGESET_ROLLED_BACK_FMT') and re.search(r'operation 7 of \d+', r) is not None, r[:250])
after = {p: sha(p) for p in files}
check('CERO cambios netos tras el rollback (byte a byte)', before == after,
      [p for p in files if before[p] != after[p]])
# S1b de la 1.31.1: un lote que se deshace ENTERO quita las copias que hizo (la diaria de cada edit), y
# la nota SYS-045 no tiene nada que nombrar (hasta la 1.31.0 las nombraba como recuperables, de algo que
# no paso). La nota sigue saliendo en un fallo que deja copias (un rollback que no devolvio algo): no
# puede decir que la llamada cambio nada (decia "the copies of what this call changed", 11-nov), y eso
# se mide en su texto
_nota = mc.parte_por_nota(r, 'SN_COPIAS_DE_LA_LLAMADA_FMT')[1]
_dia = os.path.join(BASE, mc.PAPELERA, mc.dia_de_papelera())
_quedan = [f for f in (os.listdir(_dia) if os.path.isdir(_dia) else []) if f.startswith('lote')]
check('...y no deja las copias que hizo ni la nota que las nombra (S1b; ROJO contra 1.31.0)',
      _nota == '' and not _quedan, (_quedan, r[-300:]))
check('la nota de las copias no dice que la llamada cambiara algo (ROJO: "what this call changed")',
      'changed' not in mc.catalogo()['SN_COPIAS_DE_LA_LLAMADA_FMT'], mc.catalogo()['SN_COPIAS_DE_LA_LLAMADA_FMT'])

# ---- 3. FILE_CHANGED entre preview y commit ----
cid = begin()
cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': files[0],
    'old': 'valor 0', 'new': 'valor tocado'})
cs({'command': 'preview', 'id': cid})
open(files[0], 'ab').write(b'linea externa\r\n')  # somebody else writes
h = sha(files[0])
r = cs({'command': 'commit', 'id': cid})
check('commit rechazado por FILE_CHANGED', mc.es(r, 'SR_CHANGESET_FILE_CHANGED_FMT'), r[:250])
check('y no ha tocado nada', sha(files[0]) == h)

# ---- 4. commit sin preview limpio bloqueado ----
cid = begin()
cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': files[1],
    'old': 'no existe esta ancla', 'new': 'x'})
r = cs({'command': 'preview', 'id': cid})
j = json.loads(r)
check('preview marca la ancla ausente', j.get('unresolved') == 1 and j.get('ready') is False, r[:250])
r = cs({'command': 'commit', 'id': cid})
check('commit bloqueado sin preview limpio', mc.rechazado(r) and mc.es(r, 'SR_CHANGESET_NOT_PREVIEWED'), r[:200])
cs({'command': 'rollback', 'id': cid})

# ---- 6. fricciones de campo (report hermes 2026-08-24) ----
# F1: el commit debe decir el NUMERO REAL de operaciones (era 0 por leer un
# changeset ya liberado por el diccionario que lo posee)
f1 = os.path.join(BASE, 'f1.txt')
open(f1, 'wb').write(b'uno\r\ndos\r\ntres\r\ncuatro\r\n')
cid = begin()
for n, w in ((1, 'uno'), (2, 'dos'), (3, 'tres')):
    cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': f1,
        'old': w, 'new': w + ' cambiado'})
cs({'command': 'preview', 'id': cid})
r = cs({'command': 'commit', 'id': cid})
check('F1: el commit cuenta las operaciones reales (3, no 0)', mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and '3 operations' in r, r[:200])
check('F1: y los cambios estan en disco', open(f1, 'rb').read().count(b'cambiado') == 3, open(f1, 'rb').read())

# F2: delete-line borra una linea EN BLANCO (que no tiene ancla usable)
f2 = os.path.join(BASE, 'f2.txt')
open(f2, 'wb').write(b'alfa\r\n\r\nbeta\r\n')
cid = begin()
r = cs({'command': 'stage', 'id': cid, 'kind': 'delete-line', 'path': f2, 'atline': 2})
check('F2: stage delete-line', mc.abre(r, 'SN_CHANGESET_STAGED_FMT') and ' delete-line ' in r, r[:150])
cs({'command': 'preview', 'id': cid})
r = cs({'command': 'commit', 'id': cid})
check('F2: la linea en blanco desaparece', open(f2, 'rb').read() == b'alfa\r\nbeta\r\n', open(f2, 'rb').read())
cid = begin()
r = cs({'command': 'stage', 'id': cid, 'kind': 'delete-line', 'path': f2})
check('F2: delete-line sin atline rechazado con el motivo', mc.rechazado(r) and mc.es(r, 'SR_CHANGESET_DELLINE_NEEDS') and 'atline' in r, r[:200])
cs({'command': 'rollback', 'id': cid})

# F3: las atline se rebasan contra lo que hicieron las ops anteriores
f3 = os.path.join(BASE, 'f3.txt')
open(f3, 'wb').write(b'L1\r\nL2\r\nL3\r\nL4\r\n')
cid = begin()
# op 1 mete DOS lineas donde habia una -> L3 pasa de la linea 3 a la 4
cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': f3, 'old': 'L1',
    'new': 'L1a\nL1b'})
# op 2 fija la linea 3 (la de L3 en el fichero ORIGINAL, que el preview ve)
cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': f3, 'old': 'L3',
    'new': 'L3 cambiada', 'atline': 3})
r = cs({'command': 'preview', 'id': cid})
j = json.loads(r)
check('F3: preview limpio', j.get('unresolved') == 0, r[:250])
r = cs({'command': 'commit', 'id': cid})
check('F3: commit aplica las dos (atline rebasada, no ROLLBACK)', mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and '2 operations' in r, r[:250])
disk = open(f3, 'rb').read()
check('F3: resultado correcto en disco', b'L1a' in disk and b'L1b' in disk and b'L3 cambiada' in disk, disk)

# ---- 5. jaula y contratos ----
cid = begin()
r = cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': 'C:\\Windows\\win.ini', 'old': 'x', 'new': 'y'})
check('stage fuera de la jaula rechazado', mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT'), r[:150])
r = cs({'command': 'stage', 'id': cid, 'kind': 'explotar', 'path': files[2]})
check('kind invalido', mc.rechazado(r) and mc.es(r, 'SR_CHANGESET_KIND'), r[:120])
r = cs({'command': 'commit', 'id': 'noexiste'})
check('id desconocido', mc.resultado(r) == 'NOT_FOUND' and mc.abre(r, 'SR_CHANGESET_UNKNOWN_FMT'), r[:120])
r = cs({'command': 'commit', 'id': cid})
check('commit de changeset vacio rechazado', mc.rechazado(r) and mc.es(r, 'SR_CHANGESET_EMPTY'), r[:150])
r = cs({'command': 'rollback', 'id': cid})
check('rollback descarta', mc.abre(r, 'SN_CHANGESET_DISCARDED'), r[:120])
r = cs({'command': 'status'})
check('status responde JSON', r.startswith('{'), r[:120])

# A-1 del revisor de la noche del 10-oct: el deshacer de un move cuyo ORIGEN
# tiene una ruta de 233 a 259 caracteres - no cabe con el temporal del escritor
# atomico (GUARD-028) -. Devuelto por el atomico sin mas, el origen no volvia y
# el destino (lo creado) se borraba sin papelera: el fichero solo quedaba en
# memoria. Ahora el origen vuelve escrito directo y, si algo no vuelve, lo creado
# se queda. El commit falla por el +R puesto DESPUES del preview (los bytes no
# cambian: la huella no salta).
import stat
_hondo = BASE
while len(_hondo) < 200:
    _hondo = os.path.join(_hondo, 'carpeta_honda_%d' % len(_hondo))
os.makedirs(_hondo, exist_ok=True)
_largo = os.path.join(_hondo, 'L' * max(1, 240 - len(_hondo) - 1 - 4) + '.txt')
open(_largo, 'wb').write(b'contenido unico\r\n')
_xa1 = os.path.join(BASE, 'x_a1.txt')
open(_xa1, 'wb').write(b'uno\r\n')
_ma1 = os.path.join(BASE, 'm_a1.txt')
cid = begin()
# (revisor de baterias, 18-oct-2026) el move SE APILA, el preview sale limpio y
# el commit cae en la 2: si el move no llegaba a apilarse, el commit solo
# llevaba el edit y no habia nada que deshacer
r1 = cs({'command': 'stage', 'id': cid, 'kind': 'move', 'path': _largo, 'dest': _ma1})
cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': _xa1, 'old': 'uno', 'new': 'dos'})
r = cs({'command': 'preview', 'id': cid})
check('A-1 preparacion: el move de origen largo se apila y el preview sale limpio',
      mc.abre(r1, 'SN_CHANGESET_STAGED_FMT') and (mc.como_json(r) or {}).get('unresolved') == 0, (r1[:200], r[:200]))
os.chmod(_xa1, stat.S_IREAD)
try:
    r = cs({'command': 'commit', 'id': cid})
    check('A-1 un move de origen largo (%d) y un commit que falla: el origen vuelve y el destino se va, '
          'sin perder el fichero' % len(_largo),
          mc.abre(r, 'SR_CHANGESET_ROLLED_BACK_FMT') and re.search(r'operation 2 of 2', r) is not None and
          os.path.exists(_largo) and open(_largo, 'rb').read() == b'contenido unico\r\n' and
          not os.path.exists(_ma1), (r[:300], os.path.exists(_largo), os.path.exists(_ma1)))
finally:
    os.chmod(_xa1, stat.S_IREAD | stat.S_IWRITE)

# M-4 del revisor de la noche: delete-line SIN old borraba cualquier linea (nacio
# para las lineas en blanco); ahora es la regla de delphi_edit: sin old, solo una
# en blanco - el preview lo dice (EDIT-123) y el commit no borra nada
_dl = os.path.join(BASE, 'dl_m4.txt')
open(_dl, 'wb').write(b'uno\r\ndos\r\n')
cid = begin()
cs({'command': 'stage', 'id': cid, 'kind': 'delete-line', 'path': _dl, 'atline': 1})
r = cs({'command': 'preview', 'id': cid})
check('M-4 delete-line sin old de una linea CON texto: el preview no sale limpio (EDIT-123)',
      mc.es(r, 'SR_EDIT_LINEA_NO_EN_BLANCO_FMT') and json.loads(r).get('unresolved') == 1, r[:300])
r = cs({'command': 'commit', 'id': cid})
check('...y el commit no la borra', mc.rechazado(r) and open(_dl, 'rb').read() == b'uno\r\ndos\r\n', r[:300])
# ...y el COMMIT (revisor 2 de la noche, B-11: el commit de arriba se niega por el
# preview, CHSET-016, y no llega a su propia comprobacion). MEDIDO: esa
# comprobacion no se alcanza por la API - el preview mira el original, una
# huella cambiada niega el lote y el atline de un delete-line se DESPLAZA con lo
# que el lote anadio antes -, asi que es una GUARDA. Lo que si se mide: tras una
# insercion del mismo lote, delete-line sin old borra la linea en blanco en su
# sitio nuevo, no la insertada
_dl2 = os.path.join(BASE, 'dl_m4b.txt')
open(_dl2, 'wb').write(b'uno\r\n\r\ndos\r\n')
cid = begin()
cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': _dl2, 'old': 'uno', 'new': 'uno\nmas'})
cs({'command': 'stage', 'id': cid, 'kind': 'delete-line', 'path': _dl2, 'atline': 2})
r_prev = cs({'command': 'preview', 'id': cid})
r = cs({'command': 'commit', 'id': cid})
check('M-4 ...tras una insercion del mismo lote, delete-line sin old borra la linea en blanco desplazada',
      mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and open(_dl2, 'rb').read() == b'uno\r\nmas\r\ndos\r\n',
      (r_prev[:300], r[:300]))

# M-6 del revisor de la noche: los avisos del motor (EDIT-091: una llave dentro
# de un comentario de llaves) no llegaban desde un changeset: el commit decia
# COMPLETE y nada mas. Ahora van detras (CHSET-032), con su fichero
_m6 = os.path.join(BASE, 'UAvisoM6.pas')
open(_m6, 'wb').write(b'unit UAvisoM6;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\n{ Un comentario\r\n'
                      b'  la linea del medio\r\n  y su cierre }\r\n\r\nend.\r\n')
cid = begin()
cs({'command': 'stage', 'id': cid, 'kind': 'edit', 'path': _m6, 'old': '  la linea del medio',
    'new': '  con un {$I x.inc} dentro'})
cs({'command': 'preview', 'id': cid})
r = cs({'command': 'commit', 'id': cid})
check('M-6 el commit dice los avisos del motor (CHSET-032 con el EDIT-091 de la llave)',
      mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and mc.es(r, 'SN_CHANGESET_AVISOS_FMT') and
      mc.es(r, 'SN_AVISO_LLAVE_ANIDADA_FMT'), r[-600:])
# ...y el create de un .pas con una llave anidada (revisor 2, B-11: el create no
# tenia prueba; antes del arreglo de M-6 no pasaba por ConAvisosDeLlaves)
_m6c = os.path.join(BASE, 'UAvisoM6c.pas')
cid = begin()
cs({'command': 'stage', 'id': cid, 'kind': 'create', 'path': _m6c,
    'content': 'unit UAvisoM6c;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\n{ un {$I x.inc} dentro }\r\n\r\nend.\r\n'})
cs({'command': 'preview', 'id': cid})
r = cs({'command': 'commit', 'id': cid})
check('M-6 ...y el create de un .pas con una llave anidada tambien (CHSET-032 con EDIT-091)',
      mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and mc.es(r, 'SN_CHANGESET_AVISOS_FMT') and
      mc.es(r, 'SN_AVISO_LLAVE_ANIDADA_FMT') and os.path.exists(_m6c), r[-600:])
# M-3 del revisor 3: el create de un changeset escribia un form SIN el juez de
# delphi_create (Lsp.JuicioDeForms.EncDeFormNuevo): un .fmx que el parser del IDE no
# lee se escribe y se AVISA, como delphi_edit (DSGN-123 en CHSET-032). La mitad
# de la codificacion (un nombre acentuado con el IDE en ANSI) no tiene rojo en
# esta maquina: su IDE ya crea con BOM
_m3 = os.path.join(BASE, 'UFormM3.fmx')
cid = begin()
cs({'command': 'stage', 'id': cid, 'kind': 'create', 'path': _m3,
    'content': "object Form1: TForm1\r\n  // un comentario que el parser no lee\r\n  Caption = 'x'\r\nend\r\n"})
cs({'command': 'preview', 'id': cid})
r = cs({'command': 'commit', 'id': cid})
# (B3 de la 1.28: ya no se escribe - el commit deshace el lote, CHSET-026 con DSGN-124, como
# delphi_create no lo crea)
check('M-3 el create de un .fmx que el parser del IDE no lee: el lote vuelve (CHSET-026 con DSGN-124) y no existe',
      mc.abre(r, 'SR_CHANGESET_ROLLED_BACK_FMT') and mc.es(r, 'SR_DSGN_PARSER_NO_ESCRIBE_FMT') and
      not os.path.exists(_m3), r[-600:])

# E1 (Hermes, completo de la 1.29): create con el eol que se pide, como delphi_textedit create y delphi_create;
# escribia CRLF siempre, sin decirlo y sin eol. ROJO contra 0b408580 (eol no existia: CHSET no-va / SYS-015)
_lf, _crlf = os.path.join(BASE, 'eol-lf.txt'), os.path.join(BASE, 'eol-crlf.txt')
_plf = os.path.join(BASE, 'UEolLf.pas')
cid = begin()
r1 = cs({'command': 'stage', 'id': cid, 'kind': 'create', 'path': _lf, 'content': 'uno\ndos\n', 'eol': 'lf'})
r2 = cs({'command': 'stage', 'id': cid, 'kind': 'create', 'path': _crlf, 'content': 'uno\ndos\n'})
r3 = cs({'command': 'stage', 'id': cid, 'kind': 'create', 'path': _plf, 'eol': 'lf',
         'content': 'unit UEolLf;\n\ninterface\n\nimplementation\n\nend.'})
# P1 del revisor del paisaje de la 1.35: un create SIN ningun salto (un .txt no gana el final): el preview
# decia CRLF y delphi_read de lo escrito dice none
_sin = os.path.join(BASE, 'eol-sin.txt')
r6 = cs({'command': 'stage', 'id': cid, 'kind': 'create', 'path': _sin, 'content': 'hola', 'eol': 'lf'})
rp = cs({'command': 'preview', 'id': cid})
# P14 de la 1.29.1: el preview de un create dice el eol con el que escribira, con EL nombre de la casa, el del
# eol= de delphi_read (en minusculas eran dos nombres para lo mismo: A5 de cierre-final-1-29-1)
try:
    ops_p = json.loads(rp).get('operations') or []
except ValueError:
    ops_p = []
NINGUNO = mc.catalogo()['SF_READ_SIN_SALTOS']
check('E1 el preview de cada create dice su eol: LF, CRLF (sin eol), LF y, sin ningun salto, el de delphi_read '
      '(ROJA contra 78a0b9d2 en el cuarto: CRLF)',
      [o.get('eol') for o in ops_p] == ['LF', 'CRLF', 'LF', NINGUNO], rp[:500])
r = cs({'command': 'commit', 'id': cid})
check('E1 create con eol=lf escribe LF, sin eol CRLF (un .txt y un .pas)',
      mc.abre(r1, 'SN_CHANGESET_STAGED_FMT') and mc.abre(r3, 'SN_CHANGESET_STAGED_FMT')
      and open(_lf, 'rb').read() == b'uno\ndos\n' and open(_crlf, 'rb').read() == b'uno\r\ndos\r\n'
      and os.path.exists(_plf) and b'\r' not in open(_plf, 'rb').read(), (r1[:150], r3[:150], r[:300]))
# ...lo escrito sin saltos lo dice igual delphi_read, y el eco de delphi_edit sobre un fichero sin saltos tambien
# (decia eol=CRLF; P1 de la 1.35)
_rs = call('delphi_read', {'path': _sin})
_inc = os.path.join(BASE, 'SinSaltos.inc')
open(_inc, 'wb').write(b'{ hola }')
_re = call('delphi_edit', {'path': _inc, 'old': '{ hola }', 'new': '{ adios }'})
check('E1 sin ningun salto: delphi_read de lo escrito y el eco de delphi_edit dicen lo mismo que el preview '
      '(ROJA contra 78a0b9d2 en el eco: CRLF)',
      open(_sin, 'rb').read() == b'hola' and ('eol=' + NINGUNO) in _rs and ('eol=' + NINGUNO) in _re
      and open(_inc, 'rb').read() == b'{ adios }', (_rs[:200], _re[:300]))
# ...un eol que no es crlf ni lf se niega, y no va con otro kind
cid = begin()
r4 = cs({'command': 'stage', 'id': cid, 'kind': 'create', 'path': os.path.join(BASE, 'eol-mac.txt'),
         'content': 'x', 'eol': 'mac'})
r5 = cs({'command': 'stage', 'id': cid, 'kind': 'delete', 'path': _lf, 'eol': 'lf'})
cs({'command': 'rollback', 'id': cid})
check('E1 eol=mac se niega (la regla de los que crean) y eol con kind=delete no va (CHSET no-es-de-kind)',
      mc.es(r4, 'SR_TEXT_EOL_FMT') and mc.abre(r5, 'SR_CHANGESET_NO_ES_DE_KIND_FMT') and os.path.exists(_lf),
      (r4[:200], r5[:200]))
# ...y lo que toma ese kind, dicho bien: el delete toma path y nada mas. Decia "kind=delete takes path no
# parameters" (Hermes, dirigido 1.29b): path se pegaba delante de la lista ya compuesta. ROJO contra 7e01b8d4
check('E1 ...y dice lo que toma el delete: "kind=delete takes path."',
      'kind=delete takes path.' in r5 and 'no parameters' not in r5, r5[:300])

# L1 (prueba de cliente de Haiku, 7-dic-2026): el informe del commit contaba lineas de un BINARIO ("-2133 lines in
# total" de un .res borrado) y de un MOVE ("-14 lines" de su origen, que no pierde ninguna; medido en produccion).
# Las lineas se cuentan de un texto cuyo contenido cambia el lote: el delete de un texto las sigue contando (guarda)
_bin = os.path.join(BASE, 'Recurso.res')
open(_bin, 'wb').write(b'\x00\x00\x00\x00\x20\x00\x00\x00\xff\xff\x00\x00\r\nlinea\r\notra\r\n' * 50)
_mov = os.path.join(BASE, 'Mueve.txt')
open(_mov, 'wb').write(b'a\r\nb\r\nc\r\n')
_txt = os.path.join(BASE, 'Borra.txt')
open(_txt, 'wb').write(b'uno\r\ndos\r\n')
cid = begin()
cs({'command': 'stage', 'id': cid, 'ops': [{'kind': 'delete', 'path': _bin},
                                          {'kind': 'move', 'path': _mov, 'dest': os.path.join(BASE, 'Movido.txt')},
                                          {'kind': 'delete', 'path': _txt}]})
cs({'command': 'preview', 'id': cid})
r = cs({'command': 'commit', 'id': cid})
cuerpo, _nota = mc.parte_por_nota(r, 'SN_COPIAS_DE_LA_LLAMADA_FMT')
lin = {n: [l for l in cuerpo.splitlines() if ('\\%s:' % n) in l]
       for n in ('Recurso.res', 'Mueve.txt', 'Movido.txt', 'Borra.txt')}
check('L1 el commit no cuenta lineas de un binario borrado ni de un move (ROJO contra la candidata del 7-dic: '
      '"-N lines in total" de los dos), y el delete de un texto si: (-2 lines in total)',
      mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and all(len(v) == 1 for v in lin.values())
      and not any('lines' in lin[n][0] for n in ('Recurso.res', 'Mueve.txt', 'Movido.txt'))
      and '(-2 lines in total)' in lin['Borra.txt'][0], (lin, r[:500]))

srv.mata()
mc.borra(BASE)  # no se quedaba en la maquina (revisor de baterias de la 1.27)
mc.fin('changeset battery')
