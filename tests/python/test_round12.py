"""E2E battery for v0.69.0-beta - round 8 of adversarial agent probing.

Three agents attacked the live server at once. What they found, and what this
battery pins down so it cannot come back:

  sec8 (security)
    S1  purging a trash FOLDER took every agent's copies inside it, no
        question asked. The check looked for "<folder>.by", which never
        exists, read that as "nobody's", and deleted the tree. Real damage:
        another agent's whole backup folder, gone.
    S2  the ".by" owner marker was writable: edit it to your own name and the
        copy is yours to purge.
    S3  another agent's recoverable copy was writable at all - you did not
        even need the purge to destroy what the trash exists to preserve.
        delphi_edit refused the trash; delphi_textedit had never heard of it.
    S4  editing inside the trash made a trash-of-the-trash, recursively.

  docs8 (documentation vs reality)
    D1  delphi_upload was the one writer with no designer rule: it replaced a
        LIVE text .dfm of a compiling project with a TPF0 stream, after which
        no tool here could read the file it had just written.
    D2  delphi_test called a red suite "ha terminado bien": exit code 1 with a
        format it could not count came back as no-tests, because the zero-test
        branch overwrote the verdict the exit code had already given.

  forms8 (VCL forms)
    F1  check-binding accepted a handler declared private/public. That is the
        exact runtime failure it promises to catch: the form loader only sees
        PUBLISHED methods.
    F2  "unit" never went through the jail - a file oracle over the whole
        machine, and it parsed whatever it found.
    F3  a second class in the same unit vouched for components that did not
        exist in the form's own class.
    F4  "A, B: TButton;" and "X: Vcl.StdCtrls.TButton;" made the whole
        declaration unreadable, so every name on it was reported missing.
    F5  inline frames: the frame's own children were reported as missing from
        the form.
    F6  a form inheriting from another UNIT reported every inherited member as
        missing. Now it says what it cannot see instead of lying.
    F7  duplicate component names (EComponentError at load) went unnoticed.
    F8  an empty "OnClick =" is an invalid .dfm; the build dies in RLINK32
        without naming the line, and check-binding said it was fine.
    F9  a .pas passed as "path" produced a report full of invented orphans.

Usage:  python tests/python/test_round12.py [path-to-DelphiLspMcp.exe]
"""
import json, os, glob
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('round12')
EXE = mc.copia_exe(BASE)

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE}), nombre='round12')
call = srv.call


def W(rel, text):
    p = os.path.join(BASE, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w', encoding='utf-8', newline='').write(text)
    return p


# --------------------------------------------------------------- trash safety
victim = W('victima.txt', 'de otro agente\r\n')
call('delphi_delete', {'path': victim})


def trash_copies(stem):
    return mc.copias(BASE, stem, 'CAJON_BORRADOS')


copy = trash_copies('victima.txt')[0]
open(mc.marca_dueno(copy), 'w').write('otroagente')  # simulate another owner
datefolder = os.path.dirname(os.path.dirname(copy))  # ...\__delphi-patch\<date>

# S1 - the one that destroyed real work
r = call('delphi_delete', {'path': datefolder, 'purge': True})
check('S1 purgar una CARPETA con copias ajenas: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_FOLDER_NOT_YOURS_FMT') and 'otroagente' in r and os.path.exists(copy), r[:220])
r = call('delphi_delete', {'path': os.path.dirname(copy), 'purge': True})
check('S1 tampoco por la subcarpeta "deleted"',
      mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_FOLDER_NOT_YOURS_FMT') and os.path.exists(copy), r[:200])

# S2 - the owner marker is not a text file you can rewrite
r = call('delphi_textedit', {'path': mc.marca_dueno(copy), 'old': 'otroagente',
                             'new': 'round12'})
check('S2 el marcador .by no se edita',
      mc.rechazado(r) and mc.es(r, 'SR_GUARD_OWNER_MARKER') and open(mc.marca_dueno(copy)).read().strip() == 'otroagente',
      r[:200])
r = call('delphi_delete', {'path': mc.marca_dueno(copy), 'purge': True})
check('S2 el marcador .by no se purga suelto',
      mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_NOT_YOURS_FMT') and os.path.exists(mc.marca_dueno(copy)), r[:200])

# S3/S4 - the trash is not a scratchpad
before = open(copy, encoding='utf-8').read()
r = call('delphi_textedit', {'path': copy, 'old': 'de otro agente',
                             'new': 'pisado'})
check('S3 no se escribe dentro de la papelera',
      mc.rechazado(r) and mc.es(r, 'SR_GUARD_DEAD_TRASH') and open(copy, encoding='utf-8').read() == before,
      r[:200])
check('S4 y por tanto no hay papelera dentro de la papelera',
      not os.path.exists(os.path.join(os.path.dirname(copy), mc.PAPELERA)))
r = call('delphi_textedit', {'path': os.path.join(BASE, '__history', 'x.txt'),
                             'create': True, 'content': 'x'})
check('S3 __history tampoco es escribible', mc.rechazado(r) and mc.es(r, 'SR_GUARD_DEAD_IDE'), r[:160])

# you can still purge what is yours
mine = W('mio.txt', 'mio\r\n')
call('delphi_delete', {'path': mine})
mycopy = trash_copies('mio.txt')[0]
r = call('delphi_delete', {'path': mycopy, 'purge': True})
check('S1 lo tuyo se sigue purgando',
      mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(mycopy), r[:160])

# ------------------------------------------------------------------- upload
DFM_OK = ("object Form1: TForm1\r\n  Caption = 'x'\r\n"
          "  object Btn: TButton\r\n    Caption = 'b'\r\n  end\r\nend\r\n")
live = W('proj/UMain.dfm', DFM_OK)
import base64
tpf0 = base64.b64encode(b'TPF0\x06TForm1\x05Form1\x00\x00').decode()
r = call('delphi_upload', {'path': live, 'chunkbase64': tpf0, 'offset': 0})
check('D1 upload NO pisa un .dfm de texto con un binario TPF0',
      mc.rechazado(r) and mc.es(r, 'SR_UPLOAD_BINARY_DESIGNER') and open(live, encoding='utf-8',
                               newline='').read() == DFM_OK,
      r[:220])
resw = base64.b64encode(b'\xff\x0a\x00FORM1\x00TPF0').decode()
r = call('delphi_upload', {'path': os.path.join(BASE, 'proj', 'Nuevo.dfm'),
                           'chunkbase64': resw, 'offset': 0})
check('D1 tampoco crea uno nuevo envuelto en recurso ($FF)',
      mc.rechazado(r) and mc.es(r, 'SR_UPLOAD_BINARY_DESIGNER') and not os.path.exists(
          os.path.join(BASE, 'proj', 'Nuevo.dfm')), r[:200])
r = call('delphi_upload', {'path': mc.marca_dueno(live), 'chunkbase64': tpf0})
check('S2 upload tampoco escribe marcadores .by', mc.rechazado(r) and mc.es(r, 'SR_GUARD_OWNER_MARKER'), r[:160])

# ------------------------------------------------------------- check-binding
PAS_HEAD = ("unit UMain;\r\n\r\ninterface\r\n\r\nuses Vcl.Forms, Vcl.StdCtrls;"
            "\r\n\r\ntype\r\n")


def binding(dfm, pas, unit=None, name='UMain'):
    d = W('bind/%s.dfm' % name, dfm)
    W('bind/%s.pas' % name, pas)
    args = {'command': 'check-binding', 'path': d}
    if unit:
        args['unit'] = unit
    return call('delphi_designer', args)


def J(r):
    try:
        return json.loads(r)
    except Exception:
        return {}


# F1 - the worst false negative: handler not published
dfm = ("object FormMain: TFormMain\r\n  object BtnDel: TButton\r\n"
       "    OnClick = BtnDelClick\r\n  end\r\nend\r\n")
pas = PAS_HEAD + ("  TFormMain = class(TForm)\r\n    BtnDel: TButton;\r\n"
                  "  private\r\n    procedure BtnDelClick(Sender: TObject);\r\n"
                  "  end;\r\n\r\nimplementation\r\n\r\nend.\r\n")
o = J(binding(dfm, pas))
check('F1 manejador declarado en private: NO cuadra',
      o.get('clean') is False and len(o.get('eventsWithMethodNotPublished', [])) == 1,
      o)
# ...and published is still fine
pas_ok = PAS_HEAD + ("  TFormMain = class(TForm)\r\n    BtnDel: TButton;\r\n"
                     "    procedure BtnDelClick(Sender: TObject);\r\n"
                     "  end;\r\n\r\nimplementation\r\n\r\nend.\r\n")
o = J(binding(dfm, pas_ok))
check('F1 y publicado sigue dando ok', o.get('clean') is True, o)

# F2 - the jail
r = binding(dfm, pas_ok, unit='C:\\Windows\\win.ini')
check('F2 "unit" pasa por la carcel',
      mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT'), r[:200])
r = binding(dfm, pas_ok, unit='C:\\Windows\\no-existe-esto-jamas.pas')
check('F2 y no delata si un fichero de fuera existe o no',
      mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT'), r[:200])
r = binding(dfm, pas_ok, unit=os.path.join(BASE, 'victima.txt'))
check('F2 "unit" tiene que ser un .pas', mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_BINDING_UNIT_EXT'), r[:180])

# F3 - a second class must not vouch for anything
dfm3 = ("object FormMain: TFormMain\r\n  object BtnFantasma: TButton\r\n"
        "    OnClick = OtroClick\r\n  end\r\nend\r\n")
pas3 = PAS_HEAD + ("  TFormMain = class(TForm)\r\n  end;\r\n\r\n"
                   "  TOtro = class(TForm)\r\n    BtnFantasma: TButton;\r\n"
                   "    procedure OtroClick(Sender: TObject);\r\n  end;\r\n"
                   "\r\nimplementation\r\n\r\nend.\r\n")
o = J(binding(dfm3, pas3))
check('F3 otra clase de la misma unit no avala nada',
      o.get('clean') is False and len(o.get('componentsWithoutField', [])) == 1
      and len(o.get('eventsWithoutMethod', [])) == 1, o)

# F4 - multiple declaration and qualified type
dfm4 = ("object FormMain: TFormMain\r\n  object BtnA: TButton\r\n  end\r\n"
        "  object BtnB: TButton\r\n  end\r\n  object BtnQ: TButton\r\n  end\r\n"
        "end\r\n")
pas4 = PAS_HEAD + ("  TFormMain = class(TForm)\r\n    BtnA, BtnB: TButton;\r\n"
                   "    BtnQ: Vcl.StdCtrls.TButton;\r\n  end;\r\n\r\n"
                   "implementation\r\n\r\nend.\r\n")
o = J(binding(dfm4, pas4))
check('F4 "A, B: TButton;" y tipo cualificado se entienden',
      o.get('clean') is True, o)

# F5 - inline frames belong to the frame
dfm5 = ("object FormMain: TFormMain\r\n  inline Barra: TBarra\r\n"
        "    inherited BtnFrame: TButton\r\n    end\r\n  end\r\nend\r\n")
pas5 = PAS_HEAD + ("  TFormMain = class(TForm)\r\n    Barra: TBarra;\r\n"
                   "  end;\r\n\r\nimplementation\r\n\r\nend.\r\n")
o = J(binding(dfm5, pas5))
check('F5 los hijos de un frame inline no son del form',
      o.get('clean') is True, o)

# F6 - inheritance leaving the unit: honesty, not invention
dfm6 = ("inherited Child: TChild\r\n  inherited PanelTop: TPanel\r\n  end\r\n"
        "end\r\n")
pas6 = ("unit UChild;\r\n\r\ninterface\r\n\r\nuses UMain;\r\n\r\ntype\r\n"
        "  TChild = class(TFormMain)\r\n  end;\r\n\r\n"
        "implementation\r\n\r\nend.\r\n")
o = J(binding(dfm6, pas6, name='UChild'))
check('F6 herencia de otra unit: lo dice, no inventa que falta',
      o.get('componentsWithoutField') == [] and 'partialNote' in o, o)

# F7 - duplicate names
dfm7 = ("object FormMain: TFormMain\r\n  object Btn: TButton\r\n  end\r\n"
        "  object Btn: TButton\r\n  end\r\nend\r\n")
pas7 = PAS_HEAD + ("  TFormMain = class(TForm)\r\n    Btn: TButton;\r\n"
                   "  end;\r\n\r\nimplementation\r\n\r\nend.\r\n")
o = J(binding(dfm7, pas7))
check('F7 nombre de componente repetido (EComponentError)',
      o.get('clean') is False and len(o.get('duplicateNames', [])) == 1, o)

# F8 - un campo dentro de un comentario no avala el componente (1.10.0: la
# clase se leia en lineas crudas; ahora en la vista del codigo, el lexico de
# la casa)
dfm8 = ("object FormMain: TFormMain\r\n  object BtnViejo: TButton\r\n  end\r\nend\r\n")
pas8 = PAS_HEAD + ("  TFormMain = class(TForm)\r\n  {\r\n    BtnViejo: TButton;\r\n  }\r\n"
                   "  end;\r\n\r\nimplementation\r\n\r\nend.\r\n")
o = J(binding(dfm8, pas8))
check('F8 un campo dentro de un comentario no avala el componente',
      o.get('clean') is False and len(o.get('componentsWithoutField', [])) == 1, o)

# F8 - an event with no value is an invalid .dfm
dfm8 = ("object FormMain: TFormMain\r\n  object Btn: TButton\r\n"
        "    OnClick = \r\n  end\r\nend\r\n")
o = J(binding(dfm8, pas7))
check('F8 "OnClick =" vacio: .dfm invalido, avisado',
      o.get('clean') is False and len(o.get('eventsWithNoHandler', [])) == 1, o)

# F9 - a .pas is not a form
r = call('delphi_designer', {'command': 'check-binding',
                             'path': os.path.join(BASE, 'bind', 'UMain.pas')})
check('F9 un .pas como "path" se rechaza', mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_BINDING_NOT_FORM'), r[:180])

# root class not declared in the unit
dfm10 = "object X: TNoExiste\r\n  object Btn: TButton\r\n  end\r\nend\r\n"
o = J(binding(dfm10, pas7))
check('la clase raiz del .dfm tiene que existir en la unit',
      o.get('clean') is False and 'TNoExiste' in json.dumps(o), o)

# and the tool is discoverable at all
# ruta de relleno ABSOLUTA y dentro: la relativa la niega la puerta (GUARD-021)
r = call('delphi_designer', {'command': 'volar', 'path': os.path.join(BASE, 'x.dfm')})
# (revisor de baterias de la 1.27) con su id (DSGN-001): 'check-binding' lo traia cualquier otra negativa que
# citara la descripcion de la tool
check('el error de comando nombra check-binding', mc.abre(r, 'SR_DESIGNER_CMD_FMT') and 'check-binding' in r, r[:200])

srv.mata()
mc.fin('round-12 battery')
