"""E2E battery for v0.12.0-beta:
- virtual drive units (srvX:) round trip, byte-fidelity exemptions, masking
  of jail rejections, 8.3-immune single rule, boundary false positives;
- delphi_edit: delete mode, blank-line message, insert rutina-global in .dpr
  (between uses and the main begin), insert metodo into the implicit
  published section of a form class;
- acentos= metric without the BOM;
- git commit/tag messages via -F (double quotes survive);
- Roots parsing: surrounding quotes tolerated, invalid roots fail CLOSED.

Usage:  python tests/python/test_v012.py [path-to-DelphiLspMcp.exe]
"""
import json, subprocess, os, re, time
import mcp_cliente as mc
from mcp_cliente import check

REPO = mc.REPO
# mc.carpeta vacia tambien los objetos de SOLO LECTURA del .git que deja una pasada
BASE = mc.carpeta('v012')
# su propia copia, fuera de la jaula: el compilado no se ejecuta en su sitio
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
INSIDE = os.path.join(BASE, 'permitido')
os.makedirs(INSIDE)

DRIVE = INSIDE[0].upper()            # the real drive of the jail
VJAIL = mc.virtual(INSIDE)   # its virtual form

SRC = ('unit Dentro;\r\n\r\ninterface\r\n\r\nprocedure Uno;\r\n\r\n'
       'implementation\r\n\r\nprocedure Uno;\r\nbegin\r\nend;\r\n\r\nend.\r\n')
open(os.path.join(INSIDE, 'Dentro.pas'), 'wb').write(SRC.encode('cp1252'))

# file whose CONTENT carries a real path + a boundary false-positive bait
BAIT = ('linea con ruta real ' + DRIVE + ':\\carpeta\\f.txt\r\n'
        'refspec HEA' + DRIVE + ':\\no-es-ruta\r\n')
open(os.path.join(INSIDE, 'contenido.txt'), 'wb').write(BAIT.encode('cp1252'))

DPR = ('program Mini;\r\n\r\n'
       "{$APPTYPE CONSOLE}\r\n\r\n"
       'uses\r\n  System.SysUtils;\r\n\r\n'
       'begin\r\n  Writeln(1);\r\nend.\r\n')
open(os.path.join(INSIDE, 'Mini.dpr'), 'wb').write(DPR.encode('cp1252'))

FORM = ('unit UF;\r\n\r\ninterface\r\n\r\nuses\r\n  System.Classes;\r\n\r\n'
        'type\r\n  TFormPrueba = class(TObject)\r\n'
        '    Nombre: string;\r\n'
        '  private\r\n    FDato: Integer;\r\n'
        '  end;\r\n\r\nimplementation\r\n\r\nend.\r\n')
open(os.path.join(INSIDE, 'UF.pas'), 'wb').write(FORM.encode('cp1252'))
# ...y su .dfm: C1 mide la seccion published IMPLICITA de una FORM, y desde la 1.34 (C2) esa seccion es la
# published solo en la clase raiz de un designer de su unidad (sin el, se crea la seccion: test_published_134)
DFM = 'object FormPrueba: TFormPrueba\r\n  Left = 0\r\n  Top = 0\r\nend\r\n'
open(os.path.join(INSIDE, 'UF.dfm'), 'wb').write(DFM.encode('cp1252'))


def start(envroots, extra_env=None):
    env = mc.entorno({'DELPHI_MCP_ROOTS': envroots})
    env.update(extra_env or {})
    s = mc.Stdio(EXE, env, nombre='v012-battery', t=90)
    assert s.init, 'no initialize response'
    return s


srv = start(INSIDE)
call = srv.call


IN_PAS = os.path.join(INSIDE, 'Dentro.pas')
V_PAS = mc.virtual(IN_PAS)

# ---- virtual drive units: outbound masking -------------------------------
out = call('delphi_workspace', {})
ws = json.loads(out)
check('workspace: roots salen con unidad virtual',
      ws['roots'] and ws['roots'][0].lower().startswith(mc.virtual(DRIVE + ':')), out)
check('workspace: la unidad real no viaja', (DRIVE + ':\\') not in out, out)
check('workspace: la nota explica las unidades virtuales',
      mc.es(ws.get('note', ''), 'SN_WORKSPACE_NOTE_FMT'), out)

out = call('delphi_read', {"path": os.path.join(INSIDE, 'nada.pas')})
check('read: rechazo "no existe" enmascarado (la exencion es solo para contenido)',
      mc.virtual(DRIVE + ':') in out and (DRIVE + ':\\') not in out, out)

OUTSIDE = os.path.join(BASE, 'prohibido')
os.makedirs(OUTSIDE, exist_ok=True)
out = call('delphi_edit', {"path": os.path.join(OUTSIDE, 'x.pas'),
                           "old": "a", "new": "b"})
check('rechazo enjaulado: roots del mensaje enmascarados',
      mc.es(out, 'SR_JAIL_FMT') and mc.virtual(DRIVE + ':') in out
      and (DRIVE + ':\\') not in out, out)

# ---- inbound expansion: whole cycle through the virtual unit --------------
out = call('delphi_read', {"path": V_PAS})
check('read por unidad virtual', 'unit Dentro' in out, out)

out = call('delphi_edit', {"path": V_PAS, "old": "unit Dentro;",
                           "new": "unit Dentro; // virtual"})
check('edit por unidad virtual', mc.abre(out, 'SK_EDIT_ESCRITO_EN_FMT'), out)

# ---- byte fidelity: read/fetch content is NEVER masked --------------------
out = call('delphi_read', {"path": os.path.join(INSIDE, 'contenido.txt')})
check('read: contenido con ruta real intacto (sin enmascarar)',
      (DRIVE + ':\\carpeta\\f.txt') in out, out)
check('read: cebo de falso positivo intacto',
      ('HEA' + DRIVE + ':\\no-es-ruta') in out, out)

# search DOES mask its result lines, but must not touch the bait (letter
# before the drive letter = not a path start)
# pattern *.txt: el cebo vive en contenido.txt, y el juego de Delphi por defecto no lo mira (total 0:
# el check pasaba sin un solo acierto; revisor de baterias de la 1.27)
out = call('delphi_search', {"root": INSIDE, "query": "refspec", "pattern": "*.txt"})
# con su control: el acierto SALE y trae el cebo entero (un search que fallara tampoco traia
# 'HEAsrv') (revisor de baterias de la 1.27)
check('search: falso positivo NO enmascarado',
      'HEAsrv' not in out and not mc.fallo(out) and
      any(('HEA' + DRIVE + ':\\no-es-ruta') in h.get('text', '') for h in mc.aciertos(out)), out)
# ...pero el TEXTO de un acierto viaja verbatim desde la 1.0.4 (no pasa por el enmascarador), asi que
# el limite de la regla (una letra delante de la unidad no abre una ruta) se mide en un texto que SI
# se enmascara: el eco de una negativa (revisor de baterias de la 1.27)
out = call('delphi_test', {'command': 'refspec HEA' + DRIVE + ':\\no-es-ruta'})
check('mascara: una letra pegada delante de la unidad no la abre (el eco sale intacto)',
      mc.abre(out, 'SR_TEST_CMD_FMT') and ('HEA' + DRIVE + ':\\no-es-ruta') in out and 'HEAsrv' not in out,
      out[:200])

# ---- delete / blank ------------------------------------------------------
out = call('delphi_edit', {"path": V_PAS, "old": "procedure Uno;",
                           "new": "", "atline": 5})
check('blanquear linea: mensaje claro',
      mc.abre(out, 'SK_EDIT_BLANQUEADA_LINEA_FMT') and ' 5 ' in out.split('\n')[0], out)

out = call('delphi_edit', {"path": V_PAS, "old": "  Nombre: string;", "delete": True})
check('delete: rechaza ancla inexistente en este fichero',
      mc.rechazado(out) and mc.es(out, 'SR_ANCLA_NO_ESTA_FMT'), out)

out = call('delphi_read', {"path": V_PAS})
lines_before = out.count('\n')
out = call('delphi_edit', {"path": V_PAS, "old": "unit Dentro; // virtual",
                           "delete": True})
check('delete: borra la linea entera',
      mc.abre(out, 'SK_EDIT_BORRADA_LINEA_FMT') and ' 1 ' in out.split('\n')[0], out)
out = call('delphi_read', {"path": V_PAS})
check('delete: la linea ya no existe', 'unit Dentro; // virtual' not in out
      and out.count('\n') == lines_before - 1, out)
# restore sanity: put the unit header back so the file stays a unit
call('delphi_edit', {"path": V_PAS, "old": "interface",
                     "new": "unit Dentro;\ninterface", "atline": 2})

out = call('delphi_edit', {"path": V_PAS, "old": "implementation",
                           "new": "algo", "delete": True})
check('delete: new junto a delete rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_EDIT_DELETE_TRUE_LLEVA_NEW'), out)

# ---- B3: rutina-global inside a .dpr -------------------------------------
DPR_PATH = os.path.join(INSIDE, 'Mini.dpr')
out = call('delphi_edit', {"path": DPR_PATH, "insert": "rutina-global",
                           "code": "procedure Saluda;\nbegin\n  Writeln('hola');\nend;"})
check('dpr: insert rutina-global aceptado', mc.es(out, 'SK_EDIT_INSERT_RUTINA_DPR_FMT'), out)
raw = open(DPR_PATH, 'rb').read().decode('cp1252')
iuses = raw.find('System.SysUtils;')
iproc = raw.find('procedure Saluda;')
imain = raw.find('begin\r\n  Writeln(1);')
check('dpr: rutina entre uses y begin principal',
      -1 < iuses < iproc < imain, f'uses={iuses} proc={iproc} main={imain}')

out = call('delphi_edit', {"path": DPR_PATH, "insert": "metodo",
                           "inclass": "TX", "code": "procedure Nada;\nbegin\nend;"})
check('dpr: insert metodo rechazado con guia',
      mc.es(out, 'SR_EDIT_INSERT_METODO_APLICA_DPR'), out)

# ---- C1: metodo en la seccion published implicita -------------------------
UF = os.path.join(INSIDE, 'UF.pas')
out = call('delphi_edit', {"path": UF, "insert": "metodo", "inclass": "TFormPrueba",
                           "visibility": "published",
                           "code": "procedure BotonClick(Sender: TObject);\nbegin\n  FDato := 1;\nend;"})
check('published implicita: aceptado', mc.es(out, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT'), out)
raw = open(UF, 'rb').read().decode('cp1252')
icls = raw.find('TFormPrueba = class(TObject)')
idecl = raw.find('procedure BotonClick(Sender: TObject);')
ipriv = raw.find('private')
check('published implicita: declaracion tras la cabecera de la clase',
      -1 < icls < idecl < ipriv, f'cls={icls} decl={idecl} priv={ipriv}')
iimpl = raw.find('procedure TFormPrueba.BotonClick')
check('published implicita: implementacion cualificada presente', iimpl > ipriv, raw[-200:])

# C7 del cierre de la 1.32.0: la seccion que la clase no tiene se CREA (era EDIT-055, una negativa), donde la guarda
# el IDE: delante de la primera de rango mayor (strict private, private, strict protected, protected, public,
# published), o al final de la clase
out = call('delphi_edit', {"path": UF, "insert": "metodo", "inclass": "TFormPrueba",
                           "visibility": "protected",
                           "code": "procedure Otra;\nbegin\nend;"})
raw = open(UF, 'rb').read().decode('cp1252')
ipriv, iprot, iotra = raw.find('  private\r\n'), raw.find('  protected\r\n'), raw.find('    procedure Otra;')
ifin = raw.find('  end;', iotra)
check('C7 protected en una clase sin ella: se crea al final, tras private, con la sangria de la seccion (ROJO '
      'contra la 1.31.0: EDIT-055)',
      mc.es(out, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT') and mc.es(out, 'SN_EDIT_SECCION_CREADA_FMT') and
      -1 < ipriv < iprot < iotra < ifin, (out[:300], ipriv, iprot, iotra, ifin))
out = call('delphi_edit', {"path": UF, "insert": "metodo", "inclass": "TFormPrueba",
                           "visibility": "strict  private",
                           "code": "procedure Escondida;\nbegin\nend;"})
raw = open(UF, 'rb').read().decode('cp1252')
istr, iesc, ipriv = raw.find('  strict private\r\n'), raw.find('    procedure Escondida;'), raw.find('  private\r\n')
check('C7 strict private (con dos espacios): se crea ANTES de private, escrita como el IDE',
      mc.es(out, 'SN_EDIT_SECCION_CREADA_FMT') and "before its 'private' section" in out and
      -1 < istr < iesc < ipriv, (out[:300], istr, iesc, ipriv))
UP = os.path.join(INSIDE, 'UP.pas')
open(UP, 'wb').write(('unit UP;\r\n\r\ninterface\r\n\r\ntype\r\n  TSoloPublica = class\r\n  public\r\n'
                      '    procedure Uno;\r\n  end;\r\n\r\nimplementation\r\n\r\nprocedure TSoloPublica.Uno;\r\n'
                      'begin\r\nend;\r\n\r\nend.\r\n').encode('cp1252'))
out = call('delphi_edit', {"path": UP, "insert": "metodo", "inclass": "TSoloPublica", "visibility": "private",
                           "code": "procedure Dos;\nbegin\nend;"})
raw = open(UP, 'rb').read().decode('cp1252')
ipriv, idos, ipub = raw.find('  private\r\n'), raw.find('    procedure Dos;'), raw.find('  public\r\n')
check('C7 private en una clase que solo tiene public: se crea ANTES de public',
      mc.es(out, 'SN_EDIT_SECCION_CREADA_FMT') and -1 < ipriv < idos < ipub and
      'procedure TSoloPublica.Dos;' in raw, (out[:300], ipriv, idos, ipub))
antes = open(UP, 'rb').read()
out = call('delphi_edit', {"path": UP, "insert": "metodo", "inclass": "TSoloPublica", "visibility": "protectd",
                           "code": "procedure Tres;\nbegin\nend;"})
check('C7 una palabra que no es una visibilidad no crea nada: EDIT-142 y el fichero como estaba',
      mc.rechazado(out) and mc.es(out, 'SR_EDIT_VISIBILIDAD_NO_ES_FMT') and open(UP, 'rb').read() == antes, out)

# ---- B2: acentos= sin contar el BOM ---------------------------------------
NU = os.path.join(INSIDE, 'Nueva.Unidad.pas')
# (era delphi_edit createunit, que salio en la 1.28: la unit suelta de delphi_create dice su encoding)
out = call('delphi_create', {"kind": "unit", "name": "Nueva.Unidad", "dir": INSIDE})
check('unit nueva: informa el encoding',
      mc.abre(out, 'SN_CREATE_UNIT_SUELTA_FMT') and ', encoding ' in out, out)
out = call('delphi_read', {"path": NU})
check('accents=0 en unit nueva sin acentos (BOM fuera de la cuenta)',
      'accents=0' in out, out)

# ---- B1: git commit con comillas ------------------------------------------
GITDIR = os.path.join(INSIDE, 'repo')
os.makedirs(GITDIR, exist_ok=True)
# 1.19.0: sin args; config por name, add por paths y el cuerpo entero del
# ultimo commit con log format=full count=1
out = call('delphi_git', {"repo": GITDIR, "command": "init"})
if 'exit=0' in out:
    call('delphi_git', {"repo": GITDIR, "command": "config", "name": "user.name", "message": "Test Bot"})
    call('delphi_git', {"repo": GITDIR, "command": "config", "name": "user.email", "message": "bot@test.local"})
    call('delphi_textedit', {"path": os.path.join(GITDIR, 'a.txt'), "create": True, "content": "hola\n"})
    call('delphi_git', {"repo": GITDIR, "command": "add", "paths": ["."]})
    MSG = 'fix: "comillas dobles" y \'simples\' con acentos (ó)'
    out = call('delphi_git', {"repo": GITDIR, "command": "commit", "message": MSG})
    check('commit con comillas: exit=0', 'exit=0' in out, out)
    out = call('delphi_git', {"repo": GITDIR, "command": "log", "format": "full", "count": 1})
    check('commit con comillas: el mensaje sobrevive byte a byte',
          '"comillas dobles"' in out and '(ó)' in out, out)
else:
    check('git disponible para la prueba de commit', False, out)

# ---- R3-1: LSP URIs must not leak the real drive (file:///D%3A/...) --------
out = call('delphi_symbols', {"path": V_PAS})
# sobre un arbol de simbolos que CONTESTO: una negativa tampoco traia %3A (revisor de baterias
# de la 1.27)
check('LSP: la URI no filtra la unidad real (%3A)',
      not mc.fallo(out) and
      (DRIVE + '%3A') not in out and (DRIVE + '%3a') not in out, out[:200])

# ---- C1-bis: published declaration AFTER the fields, never before ----------
FORM2 = os.path.join(INSIDE, 'UF2.pas')
open(FORM2, 'wb').write(FORM.replace('TFormPrueba', 'TFormDos').encode('cp1252'))
open(FORM2[:-4] + '.dfm', 'wb').write(DFM.replace('FormPrueba', 'FormDos').encode('cp1252'))
out = call('delphi_edit', {"path": FORM2, "insert": "metodo", "inclass": "TFormDos",
                           "visibility": "published",
                           "code": "procedure BotonClick(Sender: TObject);\nbegin\nend;"})
check('C1-bis: insert aceptado', mc.es(out, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT')
      or mc.es(out, 'SK_EDIT_INSERT_METODO_SOLO_IMPL_FMT'), out[:150])
raw = open(FORM2, 'rb').read().decode('cp1252')
icampo = raw.find('Nombre: string;')
idecl = raw.find('procedure BotonClick(Sender: TObject);')
ipriv = raw.find('private')
check('C1-bis: declaracion DESPUES del campo y antes de private (no E2169)',
      -1 < icampo < idecl < ipriv, f'campo={icampo} decl={idecl} priv={ipriv}')

# ---- delphi_report: works at every level, one .md per report ---------------
import glob as _glob
RDIR = mc.buzon(os.path.join(os.path.dirname(EXE), mc.INFORMES))  # el del proceso local: sin workspace
# F1-9 (1.29): sin agent=, la carpeta del nombre que dio el cliente al saludar (el de start), como
# delphi_messages; la raiz, solo para quien no dio ninguno (abajo, con su propio servidor)
SDIR = os.path.join(RDIR, 'v012-battery')
before = set(_glob.glob(os.path.join(SDIR, '*.md')))
out = call('delphi_report', {"message": "Al usar delphi_x paso Y, esperaba Z.",
                             "title": "Prueba de la bateria",
                             "kind": "bug", "from": "test_v012"})
check('report: aceptado y guardado',
      mc.abre(out, 'SN_REPORT_OK_FMT') and '.md' in out, out[:150])
after = set(_glob.glob(os.path.join(SDIR, '*.md')))
new_files = after - before
check('report: creo exactamente 1 fichero .md', len(new_files) == 1, new_files)
if new_files:
    txt = open(list(new_files)[0], encoding='utf-8-sig').read()
    # la version y la fecha por su VALOR (la del fuente y la de hoy), no por la etiqueta en ingles
    check('report: lleva version, fecha y mensaje',
          mc.cadena_del_fuente('Server/Lsp.Texts.pas', 'SERVER_VERSION') in txt
          and time.strftime('%Y-%m-%d') in txt and 'esperaba Z' in txt, txt[:200])
out = call('delphi_report', {"message": ""})
check('report: mensaje vacio rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_REPORT_EMPTY'), out[:120])

# ---- delphi_report: "agent" groups reports in a folder per emitter ---------
ADIR = os.path.join(RDIR, 'bateria-v012')
out = call('delphi_report', {"message": "reporte con carpeta de agente",
                             "title": "agente", "kind": "question",
                             "agent": "Bateria V012!"})
check('report agent: aceptado y cita la subcarpeta',
      mc.abre(out, 'SN_REPORT_OK_FMT') and 'bateria-v012/' in out, out[:150])
afiles = _glob.glob(os.path.join(ADIR, '*.md'))
check('report agent: el .md cae en reports/<agente>/ (slug normalizado)',
      len(afiles) == 1, afiles)
if afiles:
    txt = open(afiles[0], encoding='utf-8-sig').read()
    check('report agent: la cabecera lleva Agent', '**Agent**: bateria-v012' in txt, txt[:250])
    os.remove(afiles[0])
try:
    os.rmdir(ADIR)
except OSError:
    pass
out = call('delphi_report', {"message": "sin agente, el del saludo",
                             "title": "saludo", "kind": "question"})
# el nombre del .md por SU forma, no por la frase que lo rodea; None si no
# lo trae (antes '?', y el check de abajo pasaba sin mirar nada)
_m = re.search(r'\S+\.md\b', out)
saved_name = _m.group(0) if _m else None
check('report sin agent: en la carpeta del nombre del saludo (v012-battery/), como delphi_messages',
      mc.abre(out, 'SN_REPORT_OK_FMT') and saved_name is not None and saved_name.startswith('v012-battery/'),
      out[:150])

# ---- git dangerous options refused at the GATE (both access levels) --------
# 1.19.0: sin args; una opcion de git ni se puede escribir (args, GIT-068: lo
# mide UNA vez test_git_argfilter; con un token de solo lectura, test_http_auth).
# El campo donde una revision viaja suelta (ref) lo juzga git (rev-parse:
# GIT-070), con la segunda barrera detras (empieza por '-': GIT-075)
PWN = os.path.join(INSIDE, 'PWNED.txt')
out = call('delphi_git', {"repo": GITDIR, "command": "diff", "ref": "--output=" + PWN})
check('git: una opcion en ref no es una revision: la para el juez (GIT-070), no la segunda barrera',
      mc.rechazado(out) and mc.es(out, 'SR_GIT_REF_NO_VALE_FMT') and 'exit=' not in out, out[:150])
check('git: la opcion en ref no escribio nada', not os.path.exists(PWN), PWN)
out = call('delphi_git', {"repo": INSIDE, "command": "log", "count": 3})
check('git: log normal sigue funcionando (sin falso positivo)',
      mc.llego_a_git(out), out[:120])

# ---- R4-A: fetch virtualizes its path, base64 payload untouched -----------
import base64 as _b64
out = call('delphi_fetch', {"path": V_PAS, "offset": 0, "maxbytes": 64})
try:
    fd = json.loads(out)
except Exception:
    fd = {}
check('R4-A: fetch devuelve el path virtualizado',
      fd.get('path', '').lower().startswith(mc.virtual(DRIVE + ':')), out[:150])
ok_b64 = False
try:
    _b64.b64decode(fd.get('chunkBase64', ''), validate=True)
    ok_b64 = True
except Exception:
    pass
check('R4-A: el base64 sigue siendo decodificable (mascara inocua)', ok_b64, out[:120])

# ---- R4-B: workspace announces the readable library zone ------------------
out = call('delphi_workspace', {})
ws2 = json.loads(out)
check('R4-B: workspace publica readableExtra',
      isinstance(ws2.get('readableExtra'), list) and len(ws2['readableExtra']) > 0, out[:200])
check('R4-B: readableExtra tambien virtualizado', (DRIVE + ':\\') not in out, out[:200])

# ---- R4-C: list canonicalizes, no '..' echoed back ------------------------
out = call('delphi_list', {"root": os.path.join(INSIDE, 'sub', '..'), "pattern": "*.pas"})
# sobre un listado que CONTESTO y trae lo de INSIDE: 'sub' no existe, y una negativa tampoco
# arrastraba '..' (revisor de baterias de la 1.27)
check('R4-C: la salida de list no arrastra ".."',
      '..' not in out and any(e['path'].endswith('Dentro.pas') for e in mc.ficheros(out)), out[:150])

# ---- delphi_config: view + add-platform with the VCL/FMX rule -------------
# Both fixtures are derived from the ONE real project (there is a single one
# since the hosts merged): the VCL copy verbatim, and a FrameworkType=None copy
# for the non-VCL case. Deriving them keeps the test honest about the real
# .dproj shape without needing a second project to exist just to be test data.
_real = open(os.path.join(REPO, 'src', 'Server', 'DelphiLspMcp.dproj'), encoding='utf-8').read()
VCLP = os.path.join(INSIDE, 'VclProj.dproj')
open(VCLP, 'w', encoding='utf-8').write(_real)                       # VCL
CON = os.path.join(INSIDE, 'ConfProj.dproj')
open(CON, 'w', encoding='utf-8').write(
    _real.replace('<FrameworkType>VCL</FrameworkType>',
                  '<FrameworkType>None</FrameworkType>'))            # no framework

out = call('delphi_config', {"project": CON, "section": "all"})
cfg = json.loads(out)
check('config: view lista configuraciones', 'Debug' in cfg.get('configurations', []), out[:150])
check('config: view lista plataformas con estado',
      any(p.get('name') == 'Win64' for p in cfg.get('platforms', [])), out[:150])

out = call('delphi_config', {"project": VCLP, "command": "add-platform", "platform": "Linux64"})
# la regla del framework por su texto del catalogo, no "VCL" suelto (revisor de
# baterias, 18-oct-2026)
check('config: add-platform Linux64 en VCL RECHAZADO (regla VCL!=FMX)',
      mc.rechazado(out) and mc.trozo_de_formato('SF_CFG_VCL_SOLO_WINDOWS_FMT', 0) in out, out[:150])
out = call('delphi_config', {"project": CON, "command": "add-platform", "platform": "Linux64"})
# shape, not data: the fixture is a copy of the live .dproj, so Linux64 may
# arrive undeclared (ANADIDA) or declared-but-disabled (HABILITADA) - both
# mean "the console project accepted the platform"
check('config: add-platform Linux64 en consola aceptado',
      mc.abre(out, 'SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT')
      or mc.abre(out, 'SN_CFG_HABILITADA_PLATAFORMA_ESTABA_DECLARAD_FMT'), out[:150])

# Un .dproj editado a mano, con otra etiqueta delante de </Platforms> en su
# linea: la "sangria" era TODO lo de delante y la entrada nueva duplicaba
# esa etiqueta (revisor de la 1.15.0; el gemelo, el manifiesto de despliegue)
import re as _re
import xml.etree.ElementTree as _ET
CON2 = os.path.join(INSIDE, 'ConfMano.dproj')
_t2 = _re.sub(r'[ \t]*<Platform value="Linux64">False</Platform>\r?\n', '',
              _real.replace('<FrameworkType>VCL</FrameworkType>', '<FrameworkType>None</FrameworkType>'))
_t2 = _re.sub(r'(<Platform value="Win64">True</Platform>)\r?\n[ \t]*(</Platforms>)', r'\1\2', _t2)
assert 'Linux64' not in _t2 and 'True</Platform></Platforms>' in _t2, 'el fixture no quedo como un .dproj editado a mano'
open(CON2, 'w', encoding='utf-8').write(_t2)
out = call('delphi_config', {"project": CON2, "command": "add-platform", "platform": "Linux64"})
_d2 = open(CON2, encoding='utf-8-sig').read()
try:
    _ps = [p.get('value') for p in _ET.fromstring(_d2).iter() if p.tag.endswith('}Platform') and p.get('value')]
except Exception as _e:
    _ps = ['XML ROTO: %s' % _e]
check('config: add-platform con </Platforms> detras de otra etiqueta: la entrada DENTRO del bloque, sin duplicar la de delante',
      mc.abre(out, 'SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT') and _ps.count('Win64') == 1
      and _ps.count('Linux64') == 1 and _d2.count('<Platform value="Win64">') == 1, (out[:120], _ps))

# R5-B: platform name is whitelisted - XML injection into the .dproj refused
inj = 'Win64"/><Import Project=' + chr(34) + 'evilshare' + chr(34) + '/><X y='
out = call('delphi_config', {"project": CON, "command": "add-platform", "platform": inj})
check('R5-B: inyeccion XML por el nombre de plataforma RECHAZADA',
      mc.rechazado(out) and mc.es(out, 'SR_PLATAFORMA_NO_VALIDA_FMT'), out[:150])
check('R5-B: el payload no se escribio en el .dproj',
      'evilshare' not in open(CON, encoding='utf-8-sig').read(), 'injected!')
out = call('delphi_config', {"project": CON, "command": "add-platform", "platform": "NoExiste99"})
check('R5-B: plataforma inventada RECHAZADA',
      mc.rechazado(out) and mc.es(out, 'SR_PLATAFORMA_NO_VALIDA_FMT'), out[:120])
# before removing: R6-A - view must report Linux64 as ENABLED (it was just added)
_plats = {p['name']: p.get('enabled') for p in json.loads(call('delphi_config', {"project": CON, "section": "all"})).get('platforms', [])}
check('R6-A: view reporta enabled=True para una plataforma activa (Linux64)',
      _plats.get('Linux64') is True, _plats)
check('R6-A: view reporta enabled=True para Win64 (value=True en el .dproj)',
      _plats.get('Win64') is True, _plats)
# R5-C: remove-platform (with backup)
out = call('delphi_config', {"project": CON, "command": "remove-platform", "platform": "Linux64"})
check('R5-C: remove-platform deshabilita',
      mc.abre(out, 'SN_CFG_DESHABILITADA_PLATAFORMA_QUEDA_DECLAR_FMT'), out[:120])
out = call('delphi_config', {"project": CON, "section": "all"})
_plats = {p['name']: p.get('enabled') for p in json.loads(out).get('platforms', [])}
check('R6-A: Linux64 queda DECLARADA pero enabled=False tras remove-platform',
      'Linux64' in _plats and _plats['Linux64'] is False, _plats)

# ---- delphi_config set-output: all binaries under one folder ---------------
out = call('delphi_config', {"project": CON, "command": "set-output", "output": "Compiled"})
check('set-output: fija la carpeta Compiled',
      'DCC_ExeOutput' in out and r'.\Compiled\$(Platform)\$(Config)' in out, out[:150])
_dproj = open(CON, encoding='utf-8-sig').read()
check('set-output: DCC_ExeOutput escrito en el .dproj',
      r'<DCC_ExeOutput>.\Compiled\$(Platform)\$(Config)</DCC_ExeOutput>' in _dproj, 'not written')
check('set-output: DCC_DcuOutput bajo Compiled\\Dcu',
      r'<DCC_DcuOutput>.\Compiled\Dcu\$(Platform)\$(Config)</DCC_DcuOutput>' in _dproj, 'not written')
# injection through the folder name is refused (no XML metacharacters reach the file)
out = call('delphi_config', {"project": CON, "command": "set-output",
                             "output": 'x</DCC_ExeOutput><Import Project=' + chr(34) + 'evilshare' + chr(34) + '/>'})
check('set-output: inyeccion por el nombre de carpeta RECHAZADA',
      mc.rechazado(out) and mc.es(out, 'SR_CONFIG_OUTPUT_INVALID'), out[:120])
check('set-output: el payload no se escribio en el .dproj',
      'evilshare' not in open(CON, encoding='utf-8-sig').read(), 'injected!')
# absolute path refused
out = call('delphi_config', {"project": CON, "command": "set-output", "output": r"C:\Temp\out"})
check('set-output: ruta absoluta RECHAZADA',
      mc.rechazado(out) and mc.es(out, 'SR_CONFIG_OUTPUT_INVALID'), out[:120])

# ---- delphi_config set-version: los cuatro sitios que deben coincidir ------
# Subir de version era lo UNICO del ritual de release que obligaba a salir del
# MCP: las dos tools de edicion vetan el .dproj, y con razon - es XML con
# grupos de propiedades repetidos por plataforma y un ancla acierta en el
# grupo equivocado sin avisar. La respuesta no es abrir la mano, es la
# operacion CURADA (David, 2026-09-20).
out = call('delphi_config', {"project": CON, "command": "set-version",
                             "version": "3.4.5-beta"})
_d = open(CON, encoding='utf-8-sig').read()
check('set-version: escribe los cuatro numeros del VERSIONINFO',
      '<VerInfo_MajorVer>3</VerInfo_MajorVer>' in _d and
      '<VerInfo_MinorVer>4</VerInfo_MinorVer>' in _d and
      '<VerInfo_Release>5</VerInfo_Release>' in _d and
      '<VerInfo_Build>0</VerInfo_Build>' in _d, out[:200])
check('set-version: FileVersion y ProductVersion dicen lo MISMO',
      'FileVersion=3.4.5.0;' in _d and 'ProductVersion=3.4.5.0' in _d, out[:200])
check('set-version: el sufijo -beta no entra en el .dproj',
      '-beta' not in _d and (mc.catalogo()['SF_CFG_SUFIJO_NO_VA_DPROJ_FMT'] % '-beta') in out, out[:200])
check('set-version: no toca Android ni iOS',
      'versionCode=1;' in _d and 'CFBundleVersion=1.0.0' in _d,
      'la numeracion de las tiendas es otra cosa')
for _mala in ('', '1', 'uno.dos', '1.2.3.4.5', '1.2.99999'):
    out = call('delphi_config', {"project": CON, "command": "set-version",
                                 "version": _mala})
    check('set-version: version "%s" RECHAZADA' % _mala,
          mc.rechazado(out) and (mc.es(out, 'SR_CONFIG_VERSION_VACIA')
                                 or mc.es(out, 'SR_CONFIG_VERSION_FORMATO_FMT')), out[:120])
out = call('delphi_config', {"project": CON, "section": "all"})
check('set-version: el .dproj sigue siendo valido despues',
      'Debug' in json.loads(out).get('configurations', []), out[:150])
# restore to the RAD Studio default layout
out = call('delphi_config', {"project": CON, "command": "set-output", "output": "default"})
check('set-output: restaurar default',
      r'<DCC_ExeOutput>.\$(Platform)\$(Config)</DCC_ExeOutput>' in open(CON, encoding='utf-8-sig').read(), out[:150])

# ---- delphi_config add-searchpath / remove-searchpath ----------------------
# Field 2026-08-21: a real FMX app built for Linux64 except ONE unit - the
# component's folder was in the IDE library path for Win/Android only. The
# .dproj had no DCC_UnitSearchPath and no Base_Linux64 groups at all.
_spdir = os.path.join(INSIDE, 'libs-extra')
os.makedirs(_spdir, exist_ok=True)
out = call('delphi_config', {"project": CON, "command": "add-searchpath",
                             "platform": "Linux64", "path": _spdir})
check('searchpath: anadido a Linux64', mc.abre(out, 'SN_CONFIG_PATH_ADDED_FMT'), out[:160])
_x = open(CON, encoding='utf-8-sig').read()
check('searchpath: grupo DEFINER Base_Linux64 creado como el IDE',
      "('$(Platform)'=='Linux64' and '$(Base)'=='true') or '$(Base_Linux64)'!=''" in _x
      and '<Base_Linux64>true</Base_Linux64>' in _x, 'definer missing')
# la ruta queda en su forma LARGA: la entrada alarga las de los argumentos
# (el alias 8.3 de %TEMP% no se escribe en un proyecto)
check('searchpath: DCC_UnitSearchPath (SINGULAR, el nombre real) en el grupo de valores',
      '<DCC_UnitSearchPath>' + mc.larga(_spdir) + ';$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' in _x
      and 'DCC_UnitSearchPaths' not in _x, 'tag missing or misspelt')
out = call('delphi_config', {"project": CON, "command": "add-searchpath",
                             "platform": "Linux64", "path": _spdir})
check('searchpath: repetir = ya estaba, sin cambios',
      mc.es(out, 'SN_CONFIG_PATH_PRESENT_FMT'), out[:120])
_v = json.loads(call('delphi_config', {"project": CON, "section": "all"}))
check('searchpath: view lo ensena por plataforma (ruta enmascarada srvX:)',
      any(mc.es_virtual_de(e, _spdir)
          for e in (_v.get('searchPaths') or {}).get('Linux64', [])), str(_v.get('searchPaths'))[:160])
out = call('delphi_config', {"project": CON, "command": "add-searchpath",
                             "platform": "Linux64", "path": os.path.join(INSIDE, 'no-existe-zz')})
check('searchpath: carpeta inexistente RECHAZADA',
      mc.resultado(out) == 'NOT_FOUND' and mc.es(out, 'SR_CONFIG_PATH_MISSING_FMT'), out[:140])
out = call('delphi_config', {"project": CON, "command": "add-searchpath",
                             "platform": "Linux64", "path": r'C:\Windows\System32'})
check('searchpath: fuera de la jaula RECHAZADO',
      mc.rechazado(out) and mc.es(out, 'SR_JAIL_FMT'), out[:140])
out = call('delphi_config', {"project": CON, "command": "add-searchpath",
                             "platform": "Linux64", "path": _spdir + '"><Import Project="evil"/>'})
check('searchpath: inyeccion XML por el path RECHAZADA',
      mc.rechazado(out) and mc.es(out, 'SR_GUARD_RUTA_INVALIDA_FMT'), out[:140])
check('searchpath: el payload no toco el .dproj', 'evil' not in open(CON, encoding='utf-8-sig').read(), 'injected!')
out = call('delphi_config', {"project": CON, "command": "add-searchpath",
                             "platform": "Commodore64", "path": _spdir})
check('searchpath: plataforma invalida RECHAZADA',
      mc.rechazado(out) and mc.es(out, 'SR_PLATAFORMA_NO_VALIDA_FMT'), out[:120])
out = call('delphi_config', {"project": CON, "command": "remove-searchpath",
                             "platform": "Linux64", "path": _spdir})
check('searchpath: quitado', mc.abre(out, 'SN_CONFIG_PATH_REMOVED_FMT'), out[:120])
check('searchpath: elemento eliminado del .dproj',
      'DCC_UnitSearchPath' not in open(CON, encoding='utf-8-sig').read(), 'still there')
out = call('delphi_config', {"project": CON, "command": "remove-searchpath",
                             "platform": "Linux64", "path": _spdir})
check('searchpath: quitar lo que no esta responde honesto',
      mc.es(out, 'SN_CONFIG_PATH_ABSENT_FMT'), out[:120])

# ---- delphi_config add-deployfile / remove-deployfile -----------------------
# Field 2026-08-22: a component's runtime library (OBR's libzbar.so on Linux)
# must travel with the binary - the IDE's Deployment Manager. CON has no
# .deployproj: the standard one must be generated first.
_dep = os.path.join(INSIDE, 'libs-extra', 'libfake.so')
with open(_dep, 'wb') as f:
    f.write(b'\x7fELF fake')
_deployproj = CON[:-6] + '.deployproj'
check('deployfile: CON no tiene manifiesto de despliegue al empezar', not os.path.exists(_deployproj), _deployproj)
out = call('delphi_config', {"project": CON, "command": "add-deployfile",
                             "platform": "Linux64", "path": _dep})
check('deployfile: anadido (manifiesto generado primero)',
      mc.abre(out, 'SN_CONFIG_DEPLOY_ADDED_FMT') and mc.catalogo()['SF_CONFIG_DEPLOY_GENERATED'] in out, out[:200])
_x = open(_deployproj, encoding='utf-8-sig').read()
# v0.62: la entrada va RELATIVA al proyecto cuando el fichero cuelga de el, y
# absoluta cuando no; el IDE hace lo mismo. Cuenta las dos formas.
def _deps_in(xml):
    rel = os.path.relpath(_dep, os.path.dirname(_deployproj))
    return xml.count('<DeployFile Include="' + _dep + '"') +            xml.count('<DeployFile Include="' + rel + '"')
# 1.22.2: como el Deployment Manager del IDE, UNA config (la activa) y en el .dproj tambien (su seccion
# Deployment, de la que el IDE regenera el .deployproj); antes, Debug y Release solo en el .deployproj
check('deployfile: una entrada, la de la config activa, con la forma del IDE, en el .deployproj y en el .dproj',
      _deps_in(_x) == 1 and '<DeployClass>File</DeployClass>' in _x
      and '<RemoteDir>ConfProj' + chr(92) + '</RemoteDir>' in _x and "'$(Config)'=='Debug'" in _x
      and ('<DeployFile LocalName="' + os.path.relpath(_dep, os.path.dirname(CON)) + '" Configuration="Debug" Class="File">')
      in open(CON, encoding='utf-8-sig').read(), 'shape mismatch')
check('deployfile: el .dproj importa el manifiesto',
      '$(MSBuildProjectName).deployproj' in open(CON, encoding='utf-8-sig').read(), 'import line missing')
out = call('delphi_config', {"project": CON, "command": "add-deployfile",
                             "platform": "Linux64", "path": _dep})
check('deployfile: repetir = ya viaja, sin cambios',
      mc.es(out, 'SN_CONFIG_DEPLOY_PRESENT_FMT'), out[:120])
_v = json.loads(call('delphi_config', {"project": CON, "section": "all"}))
check('deployfile: view lo ensena por plataforma, del .dproj (una linea por fichero, y donde lo deja)',
      sum('libfake.so' in e for e in (_v.get('deployFiles') or {}).get('Linux64', [])) == 1
      and any(e.endswith('-> ConfProj' + chr(92) + 'libfake.so') for e in (_v.get('deployFiles') or {}).get('Linux64', [])),
      str(_v.get('deployFiles'))[:160])
out = call('delphi_config', {"project": CON, "command": "add-deployfile",
                             "platform": "Android64", "path": _dep})
check('deployfile: .so en Android64 va a library/lib/arm64-v8a por defecto',
      'arm64-v8a' in out, out[:200])
out = call('delphi_config', {"project": CON, "command": "add-deployfile",
                             "platform": "Linux64", "path": os.path.join(INSIDE, 'libs-extra')})
check('deployfile: una carpeta RECHAZADA',
      mc.rechazado(out) and mc.es(out, 'SR_CONFIG_DEPLOY_NOT_FILE_FMT'), out[:120])
out = call('delphi_config', {"project": CON, "command": "add-deployfile",
                             "platform": "Linux64", "path": _dep + '.nope'})
check('deployfile: fichero inexistente RECHAZADO',
      mc.resultado(out) == 'NOT_FOUND' and mc.es(out, 'SR_CONFIG_DEPLOY_MISSING_FMT'), out[:120])
out = call('delphi_config', {"project": CON, "command": "add-deployfile",
                             "platform": "Linux64", "path": r'C:\Windows\System32\kernel32.dll'})
check('deployfile: fuera de la jaula RECHAZADO',
      mc.rechazado(out) and mc.es(out, 'SR_JAIL_FMT'), out[:120])
out = call('delphi_config', {"project": CON, "command": "add-deployfile",
                             "platform": "Linux64", "path": _dep, "remotedir": '..' + chr(92) + '..' + chr(92) + 'etc' + chr(92)})
check('deployfile: remotedir con .. RECHAZADO',
      mc.rechazado(out) and mc.es(out, 'SR_CONFIG_REMOTEDIR_CHARS') and 'remotedir' in out,
      out[:120])
out = call('delphi_config', {"project": CON, "command": "add-deployfile",
                             "platform": "", "path": _dep})
check('deployfile: sin plataforma RECHAZADO',
      mc.rechazado(out) and mc.es(out, 'SR_PLATAFORMA_NO_VALIDA_FMT'), out[:120])
out = call('delphi_config', {"project": CON, "command": "remove-deployfile",
                             "platform": "Linux64", "path": _dep})
check('deployfile: quitado (la del .dproj y la del .deployproj)',
      mc.abre(out, 'SN_CONFIG_DEPLOY_REMOVED_FMT') and '(entries removed: 1 in the project, 1 in its .deployproj)' in out,
      out[:160])
_x = open(_deployproj, encoding='utf-8-sig').read()
# Desde v0.62 la entrada se escribe RELATIVA al proyecto, como la escribe el
# IDE (una ruta absoluta hacia que el .deployproj no fuese portable, y ademas
# remove-deployfile no encontraba sus propias entradas).
_relname = os.path.basename(_dep)
check('deployfile: Linux64 limpio, Android64 intacto',
      ('libfake.so' in _x) and
      (_deps_in(_x) == 1)
      and "'$(Platform)'=='Android64'" in _x, 'unexpected manifest state')
check('deployfile: la entrada NO lleva ruta absoluta (portable)',
      ('<DeployFile Include="' + _dep + '"') not in _x and
      ('<DeployFile Include="' + mc.larga(_dep) + '"') not in _x, _x[-300:])
out = call('delphi_config', {"project": CON, "command": "remove-deployfile",
                             "platform": "Linux64", "path": _dep})
check('deployfile: quitar lo que no esta responde honesto',
      mc.es(out, 'SN_CONFIG_DEPLOY_ABSENT_FMT'), out[:120])

# ---- delphi_paserver: read subcommands ------------------------------------
out = call('delphi_paserver', {"command": "packages"})
pk = json.loads(out)
check('paserver: packages lista los instaladores',
      any('linux' in p.get('path', '').lower() for p in mc.ficheros(pk, 'packages')), out[:150])
out = call('delphi_paserver', {"command": "platforms"})
pf = json.loads(out)
check('paserver: platforms distingue local vs remoto',
      any(p['platform'] == 'Win64' and p['buildsLocally'] for p in pf.get('platforms', []))
      and any(not p['buildsLocally'] for p in pf.get('platforms', [])), out[:150])
# ...y una con su SDK tambien se compila aqui (delphi_build compila contra el SDK en local): Linux64
# con su SDK salia buildsLocally=false (test completo de Opus de la 1.22.0)
# sin ninguna plataforma con SDK, all([]) daba PASS sin mirar nada: entonces se dice y no se
# cuenta (revisor de baterias de la 1.27)
_con_sdk = [p for p in pf.get('platforms', []) if p.get('status') == mc.catalogo()['SF_PAS_STATUS_READY_SDK']]
if _con_sdk:
    check('paserver: platforms, la que tiene su SDK se compila aqui (buildsLocally)',
          all(p['buildsLocally'] for p in _con_sdk), out[:400])
else:
    print('NOTA: paserver platforms sin ninguna plataforma con su SDK en esta maquina: buildsLocally no medido')
out = call('delphi_paserver', {"command": "profiles"})
check('paserver: profiles responde', isinstance(mc.como_json(out).get('profiles'), list), out[:120])

# ---- delphi_move / delphi_delete with recoverable trash -------------------
mvsrc = os.path.join(INSIDE, 'Mover.pas')
open(mvsrc, 'wb').write(SRC.replace('Dentro', 'Mover').encode('cp1252'))
mvdst = os.path.join(INSIDE, 'movidos', 'Mover.pas')
out = call('delphi_move', {"path": mvsrc, "dest": mvdst})
check('move: aceptado y crea carpeta destino',
      mc.abre(out, 'SK_MOVE_MOVIDO_FMT') and os.path.exists(mvdst)
      and not os.path.exists(mvsrc), out[:120])
out = call('delphi_move', {"path": mvdst, "dest": os.path.join(OUTSIDE, 'x.pas')})
check('move: destino fuera de la jaula rechazado', mc.es(out, 'SR_JAIL_FMT'), out[:120])

out = call('delphi_delete', {"path": mvdst})
check('delete: mueve a papelera (no borrado duro)',
      mc.abre(out, 'SK_FILE_BORRADO_PAPELERA_FMT') and not os.path.exists(mvdst), out[:120])
import glob as _g2
# el lector de la papelera: sin las marcas .by (trash[0] acertaba por el orden
# alfabetico frente a la marca)
# la del DELETE, en la papelera junto al fichero: bajo=True encontraba
# tambien la copia de seguridad del move de arriba, y el check pasaba por
# ella (y R5-A restauraba esa; octava revision)
trash = mc.copias(os.path.join(INSIDE, 'movidos'), 'Mover.pas', 'CAJON_BORRADOS')
check('delete: el fichero esta recuperable en la papelera', len(trash) == 1, trash)
# R5-A: restore from the trash via delphi_move (the path delete's message names)
if trash:
    rec = os.path.join(INSIDE, 'Recuperado.pas')
    out = call('delphi_move', {"path": trash[0], "dest": rec})
    check('R5-A: restaurar desde la papelera con delphi_move PERMITIDO',
          mc.abre(out, 'SK_MOVE_MOVIDO_FMT') and os.path.exists(rec), out[:120])
    out = call('delphi_move', {"path": rec, "dest": os.path.join(INSIDE, mc.PAPELERA, 'x.pas')})
    check('R5-A: meter ficheros DENTRO de la papelera a mano rechazado',
          mc.rechazado(out) and mc.es(out, 'SR_GUARD_DEAD_TRASH'), out[:120])
out = call('delphi_delete', {"path": os.path.join(OUTSIDE, 'Fuera.pas')})
check('delete: fuera de la jaula rechazado', mc.es(out, 'SR_JAIL_FMT'), out[:120])
out = call('delphi_delete', {"path": os.path.join(INSIDE, 'movidos', mc.PAPELERA)})
check('delete: no se puede borrar la propia papelera',
      mc.rechazado(out) and mc.es(out, 'SR_FILE_PAPELERA_NO_SE_BORRA_FMT'), out[:120])

# R6-B: the trash is hidden from delphi_list by default, but discoverable with
# includeTrash=true so a deleted file can be found and restored.
out = call('delphi_list', {"root": INSIDE, "pattern": "*.pas"})
check('R6-B: delphi_list normal NO muestra __delphi-patch',
      'folders' in json.loads(out) and bool(mc.ficheros(out)) and  # no vacia: si no, no mide nada
      not any(mc.PAPELERA in e.get('path', '') for e in mc.ficheros(out)), out[:200])
out = call('delphi_list', {"root": INSIDE, "pattern": "*.pas", "includeTrash": True})
check('R6-B: delphi_list includeTrash=true SI muestra la papelera',
      any(mc.PAPELERA in e.get('path', '') for e in mc.ficheros(out)), out[:200])

# ---- an exception that escapes a tool is NOT content ----------------------
# delphi_read/vault_read/vault_search are exempt from drive masking so their
# payload keeps byte fidelity for anchors. But the dispatcher wraps any escaped
# exception as "Error executing tool: <msg>", and a Delphi I/O exception embeds
# the REAL absolute path - which the exemption used to let through unmasked
# (the exemption only cancelled on lower-case 'error').
import ctypes
LOCKED = os.path.join(INSIDE, 'Bloqueado.pas')
open(LOCKED, 'wb').write(SRC.replace('Dentro', 'Bloqueado').encode('cp1252'))
GENERIC_READ, OPEN_EXISTING = 0x80000000, 3
h = ctypes.windll.kernel32.CreateFileW(LOCKED, GENERIC_READ, 0, None,
                                       OPEN_EXISTING, 0, None)
check('fichero bloqueado para la prueba', h != -1, h)
if h != -1:
    try:
        out = call('delphi_read', {"path": LOCKED})
        # either it fails (the interesting case) or it read anyway; in BOTH
        # cases the real drive letter must not appear
        # EL lector de la fuga (mc.fuga_de_letra: la letra con cualquier separador y en minuscula),
        # y que la ruta viajo, enmascarada, o que se leyo: un texto vacio tampoco la traia
        # (revisor de baterias de la 1.27)
        check('read de fichero bloqueado: la unidad real NO viaja',
              not mc.fuga_de_letra(out, DRIVE) and
              ('unit Bloqueado' in out or mc.virtual(DRIVE + ':') in out), out[:200])
    finally:
        ctypes.windll.kernel32.CloseHandle(h)

# ...and the fence in the other direction: real CONTENT that merely starts
# with "Error" must stay verbatim (a case-insensitive test would mask it and
# silently break every anchored write built on that text).
ERRPAS = os.path.join(INSIDE, 'Error.txt')
open(ERRPAS, 'wb').write(('Error: algo fallo en ' + DRIVE + ':\\carpeta\\f.txt\r\n').encode('cp1252'))
out = call('delphi_read', {"path": ERRPAS})
check('read: contenido que empieza por "Error" sigue verbatim',
      (DRIVE + ':\\carpeta\\f.txt') in out and mc.virtual(DRIVE + ':') not in out, out[:200])

# ---- argument types: a wrong value is an ERROR, never a silent default ----
# 'abc' used to become 0 (StrToIntDef) and any boolean but "true" became False:
# the agent believed it had filtered and had not.
out = call('delphi_read', {"path": IN_PAS, "fromline": "abc"})
check('tipos: fromline no numerico rechazado con el nombre del parametro',
      mc.resultado(out) == 'INVALID_PARAM' and 'fromline' in out.lower()
      and (mc.catalogo()['SF_SYS_EXPECTED_WHOLE_FMT'] % 'abc') in out, out[:200])
out = call('delphi_list', {"root": INSIDE, "dirs": "quiza"})
check('tipos: booleano invalido rechazado',
      mc.resultado(out) == 'INVALID_PARAM' and (mc.catalogo()['SF_SYS_EXPECTED_BOOL_FMT'] % 'quiza') in out, out[:200])
# ...but what parses cleanly is still accepted (clients that send text)
out = call('delphi_read', {"path": IN_PAS, "fromline": "2", "toline": "4"})
check('tipos: numero en texto ("2") sigue valiendo',
      not mc.fallo(out), out[:200])
out = call('delphi_list', {"root": INSIDE, "dirs": "TRUE"})
check('tipos: booleano en texto ("TRUE") sigue valiendo',
      '"dirs"' in out and not mc.fallo(out), out[:150])
# JSON null means "not provided", never the string 'null' nor 0
out = call('delphi_read', {"path": IN_PAS, "fromline": None})
check('tipos: null se trata como ausente (no como 0 ni "null")',
      'unit Dentro' in out, out[:150])

# ---- delphi_report: the only write a read-only client may do, now bounded -
out = call('delphi_report', {"kind": "bug", "title": "cap", "message": "x" * (300 * 1024)})
check('report: un reporte gigante se rechaza',
      mc.rechazado(out) and mc.es(out, 'SR_REPORT_TOO_BIG_FMT') and 'KB' in out, out[:200])
out = call('delphi_report', {"kind": "bug", "title": "cap-ok", "message": "prueba de la bateria"})
check('report: un reporte normal sigue pasando', mc.abre(out, 'SN_REPORT_OK_FMT'), out[:150])

# ---- unserved virtual units: no drive enumeration (field round 10) -------
# "srvz:" used to expand to the REAL "Z:\", so the rejection echoed a drive of
# the host - and the outbound mask covers SERVED letters only, so it came back
# raw. Probing srva: .. srvz: told the client which drives the machine has.
FREE = [c for c in 'zyxwvuts' if not os.path.exists(c + ':\\')]
check('prueba viable: quedan letras sin unidad real', len(FREE) >= 2, FREE)
GHOST = FREE[0] if FREE else None
if GHOST:
    GV = mc.virtual(GHOST + ':\\secreto\\x.pas')
    for tool, args in (('delphi_read', {"path": GV}),
                       ('delphi_edit', {"path": GV, "old": "a", "new": "b"}),
                       # delphi_list with dirs=true was the exact vector of the
                       # field report - the parameter is 'root', not 'path'
                       ('delphi_list', {"root": GV, "dirs": True})):
        out = call(tool, args)
        check(tool + ': unidad no servida rechazada por nombre',
              mc.es(out, 'SR_UNIT_UNKNOWN_FMT'), out)
        # (revisor de baterias, 18-oct-2026) EL lector de la fuga: el de aqui
        # solo veia la letra con barra invertida detras
        check(tool + ': la letra real NO viaja de vuelta',
              not mc.fuga_de_letra(out, GHOST), out)
    # rule 4: a rejection always names the legitimate way in
    out = call('delphi_read', {"path": GV})
    check('unidad no servida: el rechazo ofrece las unidades validas',
          mc.virtual(DRIVE + ':') in out, out)
    # and a SERVED unit keeps working (the fix must not close the door)
    out = call('delphi_read', {"path": V_PAS})
    check('unidad servida: sigue resolviendo (sin falso positivo)',
          'unit Dentro' in out, out)

# ---- shutdown main server --------------------------------------------------
srv.cierra(15)

# ---- delphi_report de un cliente SIN nombre: la raiz de reports (F1-9) -----
_anon = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': INSIDE}), nombre='', t=90)
try:
    out = _anon.call('delphi_report', {"message": "sin agente ni nombre: la raiz", "title": "raiz",
                                       "kind": "question"})
finally:
    _anon.cierra(15)
_m = re.search(r'\S+\.md\b', out)
saved_name = _m.group(0) if _m else None
check('report sin agent y sin nombre en el saludo: sigue en la raiz de reports',
      mc.abre(out, 'SN_REPORT_OK_FMT') and saved_name is not None and '/' not in saved_name
      and '\\' not in saved_name and os.path.isfile(os.path.join(RDIR, saved_name)), out[:150])

# ---- Roots con comillas / roots invalidos (servidores propios) -------------
def one_shot(envroots, tool, args, extra_env=None):
    s = start(envroots, extra_env)
    out = s.call(tool, args)
    s.cierra(15)
    return out


QDIR = os.path.join(BASE, 'con espacios en nombre')
os.makedirs(QDIR, exist_ok=True)
open(os.path.join(QDIR, 'X.pas'), 'wb').write(SRC.replace('Dentro', 'X').encode('cp1252'))

out = one_shot('"' + QDIR + '"', 'delphi_read', {"path": os.path.join(QDIR, 'X.pas')})
check('roots entrecomillados + espacios: jaula funcional', 'unit X;' in out, out)

out = one_shot('C:\\<invalido>|malo', 'delphi_read', {"path": os.path.join(QDIR, 'X.pas')})
check('roots invalidos: fallo CERRADO (todo rechazado)',
      mc.es(out, 'SR_ROOTS_INVALID'), out)

# ---- the vault is a served root of its OWN ------------------------------
# subst gives a drive that is neither workspace root nor library zone, so the
# only thing that can make it served is the vault itself.
VDRV = FREE[1] if len(FREE) > 1 else None
if VDRV:
    VROOT = os.path.join(BASE, 'vault-en-otra-unidad')
    os.makedirs(VROOT, exist_ok=True)
    subst = subprocess.run('subst %s: "%s"' % (VDRV, VROOT), shell=True,
                           capture_output=True)
    if subst.returncode == 0:
        try:
            out = one_shot(INSIDE, 'delphi_read',
                           {"path": mc.virtual(VDRV + ':\\nota.md')},
                           {'DELPHI_MCP_VAULT_PATH': VDRV + ':\\'})
            check('vault en otra unidad: su letra ES una unidad servida',
                  # la letra se EXPANDIO y lo que contesta es la regla del vault (las tools de codigo no
                  # lo tocan): cualquier negativa salvo UNIT_UNKNOWN pasaba tambien con la de la jaula
                  # (revisor de baterias de la 1.27)
                  not mc.es(out, 'SR_UNIT_UNKNOWN_FMT') and mc.abre(out, 'SR_VAULT_NOT_CODE'),
                  out)
            check('vault en otra unidad: la letra real no viaja',
                  not mc.fuga_de_letra(out, VDRV), out)
        finally:
            subprocess.run('subst %s: /d' % VDRV, shell=True, capture_output=True)
    else:
        print('SKIP - subst no disponible, no se prueba el vault en otra unidad')

mc.fin('v012 battery')
