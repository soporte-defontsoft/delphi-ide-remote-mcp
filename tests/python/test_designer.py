"""E2E battery for v0.52.0-beta - delphi_designer phase 1 (read + lint):
class metadata from the designer tables (since 1.12.0 read from the source
of the active Delphi, Lsp.DesignerMetaGen), component tree of text
designers, one component's block, and the designer lint on demand.

Usage:  python tests/python/test_designer.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('designer')
EXE = mc.copia_exe(BASE, con_render=True)  # un binario lo convierte el ayudante de 32 bits (V71)

env = mc.entorno({'DELPHI_MCP_ROOTS': BASE})
srv = mc.Stdio(EXE, env, nombre='dg')
call = srv.call

def J(t):
    try: return json.loads(t)
    except Exception: return {}

# ---- fixtures: a hand-made VCL dfm (valid + broken bits) and a binary one
DFM = os.path.join(BASE, 'Main.dfm')
open(DFM, 'w', encoding='utf-8', newline='\r\n').write(
"""object FormMain: TFormMain
  Caption = 'Prueba'
  ClientHeight = 300
  object PanelTop: TPanel
    Align = alTop
    Caption = 'panel'
    object BotonUno: TButton
      Caption = 'Uno'
      Hint = 'D:\\datos\\ayuda.txt'
      TabOrder = 0
    end
  end
  object EditNombre: TEdit
    Text = 'hola'
  end
end
""")
BAD = os.path.join(BASE, 'Roto.dfm')
open(BAD, 'w', encoding='utf-8', newline='\r\n').write(
"""object FormRoto: TFormRoto
  object B1: TButton
    Caption = 'x'
    Alineacion = alTop
    Align = alMarte
  end
  object Raro: TClaseInventada
    Color = clRed
  end
  object ImagenesLista: TImageList
    Left = 320
    Top = 200
  end
end
""")
BIN = os.path.join(BASE, 'Bin.dfm')
open(BIN, 'wb').write(b'TPF0\x08TFormBin\x00')
# The REAL on-disk shape of a binary .dfm is NOT a raw TPF0 stream: the IDE
# wraps it in a 16-bit resource header starting $FF (FF 0A 00 + the UPPERCASED
# form name + the TPF0 stream around offset 19). Measured 2026-08-25: the write
# layer refused both shapes, but delphi_designer only knew TPF0 - so lint, tree
# and check-binding happily parsed the commonest binary form as if it were
# text. Lint answering about garbage is worse than lint refusing.
RESBIN = os.path.join(BASE, 'ResBin.dfm')
open(RESBIN, 'wb').write(b'\xff\x0a\x00FORMBIN\x00\x00\x00\x00'
                         b'TPF0\x08TFormBin\x00')

# ---- info ----
# las tablas, listas antes (la primera vez se generan del fuente, y info solo
# espera un rato): con la cache fria esta bateria dependia de que otra se la
# hubiera dejado caliente (4-oct-2026)
for _fw, _r in mc.espera_tablas(call):
    check('tablas del disenador listas (%s)' % _fw, mc.tabla_lista(_r), _r[:300])
j = J(call('delphi_designer', {'command': 'info', 'class': 'TButton', 'framework': 'vcl'}))
props = [p['name'] for p in j.get('properties', [])]
check('info TButton (VCL): Caption y TabOrder publicados', 'Caption' in props and 'TabOrder' in props, str(j)[:250])
check('info: eventos aparte (OnClick)', any('OnClick' in e for e in j.get('events', [])), str(j.get('events'))[:200])
j = J(call('delphi_designer', {'command': 'info', 'class': 'TButton', 'framework': 'vcl', 'filter': 'Cap'}))
check('info con filter acota', j.get('total', 99) <= 3 and any(p['name'] == 'Caption' for p in j.get('properties', [])), str(j)[:200])
# TLabel FMX con filter=Font salia vacio y un agente lo leia como un fallo de RTTI
# (Hermes, 28-sep-2026); la coda a mano "FMX lleva la fuente en TextSettings" lo
# suplia. Desde la 1.20 el filtro mira un nivel por dentro de las propiedades
# objeto, y lo encuentra la tabla
j = J(call('delphi_designer', {'command': 'info', 'class': 'TLabel', 'framework': 'fmx', 'filter': 'Font'}))
check('info TLabel FMX filter=Font: TextSettings.Font por dentro, sin pista (la coda a mano sobra)',
      any(p['name'] == 'TextSettings.Font' for p in j.get('properties', [])) and 'hint' not in j,
      str(j)[:250])
j = J(call('delphi_designer', {'command': 'info', 'class': 'TButton', 'framework': 'vcl', 'filter': 'Colour'}))
check('info VCL con filter sin resultado: DSGN-048 sin la coda FMX de TextSettings (salia siempre)',
      j.get('total') == 0 and mc.es(j.get('hint', ''), 'SN_DESIGNER_INFO_FILTRO_VACIO_FMT') and 'TextSettings' not in j.get('hint', ''),
      str(j)[:250])
r = call('delphi_designer', {'command': 'prop', 'class': 'TButton', 'framework': 'vcl', 'prop': 'Caption', 'filter': 'x'})
check('prop con filter: DSGN-047 nombra classname, el parametro real (decia class)',
      mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_NO_VA_CON_COMANDO_FMT') and 'classname' in r, r[:200])
r = call('delphi_designer', {'command': 'info', 'class': 'TClaseInventada', 'framework': 'vcl'})
# el rechazo CONCRETO de la tabla de clases, no uno cualquiera
check('info clase desconocida rechazada',
      mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_CLASS_FMT') and '"TClaseInventada"' in r and 'VCL' in r, r[:150])
j = J(call('delphi_designer', {'command': 'info', 'class': 'TLayout', 'framework': 'fmx'}))
check('info FMX (TLayout)', j.get('class') == 'TLayout' and j.get('framework') == 'FMX', str(j)[:150])

# ---- prop ----
j = J(call('delphi_designer', {'command': 'prop', 'class': 'TPanel', 'prop': 'Align', 'framework': 'vcl'}))
check('prop TPanel.Align: enum con miembros', j.get('kind') == 'enum' and 'alTop' in (j.get('members') or ''), str(j)[:250])
r = call('delphi_designer', {'command': 'prop', 'class': 'TPanel', 'prop': 'NoExiste', 'framework': 'vcl'})
check('prop inexistente rechazada con pista',
      mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_PROP_FMT') and 'info' in r, r[:200])

# ---- tree ----
j = J(call('delphi_designer', {'command': 'tree', 'path': DFM}))
root = j.get('root') or {}
kids = root.get('children', [])
check('tree: raiz FormMain', root.get('name') == 'FormMain' and root.get('class') == 'TFormMain', str(root)[:200])
check('tree: jerarquia (Panel con Button dentro)',
      any(k.get('name') == 'PanelTop' and any(g.get('name') == 'BotonUno' for g in k.get('children', [])) for k in kids), str(kids)[:300])
check('tree: lineas 1-based', root.get('line') == 1, root.get('line'))
check('tree sin maxdepth: entero, sin nota de corte', 'maxDepthNote' not in j and kids, str(j)[:200])
# maxdepth (nota de Hermes, 4-oct-2026: un form grande daba un arbol enorme)
j = J(call('delphi_designer', {'command': 'tree', 'path': DFM, 'maxdepth': 1}))
r1 = j.get('root') or {}
check('tree maxdepth=1: solo el form, con cuantos hijos tiene y la nota del corte',
      'children' not in r1 and r1.get('childrenCount') == len(kids) and
      mc.tiene(j.get('maxDepthNote', ''), 'DSGN-059'), str(j)[:300])
j = J(call('delphi_designer', {'command': 'tree', 'path': DFM, 'maxdepth': 2}))
k2 = (j.get('root') or {}).get('children', [])
check('tree maxdepth=2: los hijos del form, y el panel dice cuantos lleva dentro',
      any(k.get('name') == 'PanelTop' and 'children' not in k and k.get('childrenCount', 0) >= 1 for k in k2),
      str(k2)[:300])
r = call('delphi_designer', {'command': 'tree', 'path': DFM, 'maxdepth': -1})
check('tree maxdepth negativo: lo niega la capa de parametros (SYS-016), como todo entero',
      mc.rechazado(r) and mc.es(r, 'SR_SYS_PARAM_VALUE_FMT'), r[:200])
r = call('delphi_designer', {'command': 'lint', 'path': DFM, 'maxdepth': 2})
check('maxdepth con otro comando: no va con el (DSGN-047)', mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_NO_VA_CON_COMANDO_FMT'), r[:200])

# ---- get ----
r = call('delphi_designer', {'command': 'get', 'path': DFM, 'component': 'BotonUno'})
check('get: bloque del componente', 'BotonUno (TButton)' in r and "Caption = 'Uno'" in r, r[:250])
# (David, revision de la 1.13.0) como delphi_read: cada linea con su numero y
# tal cual - salia sin numero y ENMASCARADA (una ruta de un valor salia srvd:,
# y un ancla copiada de ahi no casaba con el disco)
check('get: las lineas numeradas como delphi_read, y una ruta de un valor tal cual',
      re.search(r"(?m)^\s*\d+\|\s*Caption = 'Uno'", r) is not None and
      "Hint = 'D:\\datos\\ayuda.txt'" in r and 'srv' not in r, r[:400])
r = call('delphi_designer', {'command': 'get', 'path': DFM, 'component': 'NoEsta'})
# el form SI se leyo y el componente no esta en el (no un fichero ilegible)
check('get: componente inexistente',
      mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_COMPONENTE_NO_ESTA_FMT') and 'NoEsta' in r and
      'BotonUno' in r, r[:300])  # la de los comandos que escriben, con los nombres (A16 de la 1.23)

# ---- lint ----
r = call('delphi_designer', {'command': 'lint', 'path': DFM})
check('lint limpio en el form bueno, que no tiene .pas: lo dice', mc.abre(r, 'SN_DESIGNER_LINT_OK_FMT') and mc.catalogo()['SF_DESIGNER_LINT_SIN_PAS'] in r, r[:300])
r = call('delphi_designer', {'command': 'lint', 'path': BAD})
# una clase DESCONOCIDA no es aviso: los componentes de terceros no estan en
# las tablas y son legitimos; sus propiedades simplemente no se comprueban
# los negativos del lint exigen que el lint HAYA CORRIDO sobre ese fichero
# (su cabecera de avisos): un timeout o un error tampoco nombran clRed
check('lint NO inventa avisos dentro de la clase desconocida',
      mc.abre(r, 'SN_DESIGNER_LINT_BAD_FMT') and 'Roto.dfm' in r and 'clRed' not in r and 'Color' not in r, r[:400])
check('lint pilla la propiedad no publicada', 'Alineacion' in r, r[:400])
check('lint pilla el valor de enum inexistente', 'alMarte' in r, r[:400])
# field report 2026-08-24: Left/Top on non-visual components are the form
# designer's own placement - the IDE writes them in every form with a
# TImageList/TPopupMenu and no class publishes them: pure noise
check('lint NO avisa de Left/Top de componentes no visuales',
      mc.abre(r, 'SN_DESIGNER_LINT_BAD_FMT') and 'Roto.dfm' in r and '"Left"' not in r and '"Top"' not in r, r[:400])

# ---- doctrina ----
r = call('delphi_designer', {'command': 'tree', 'path': BIN})
check('designer binario (TPF0) rechazado',
      mc.abre(r, 'SR_DSGN_BINARIO_DANADO_FMT'), r[:200])
for cmd in ('tree', 'get', 'lint', 'check-binding'):
    args = {'command': cmd, 'path': RESBIN}
    if cmd == 'get':
        args['component'] = 'X'
    r = call('delphi_designer', args)
    check('binario envuelto en recurso ($FF) rechazado por ' + cmd + ' (el mismo mensaje en todos)',
          mc.abre(r, 'SR_DSGN_BINARIO_DANADO_FMT'), r[:200])
r = call('delphi_designer', {'command': 'tree', 'path': os.path.join(BASE, 'nx.dfm')})
check('fichero inexistente',
      mc.resultado(r) == 'NOT_FOUND' and mc.es(r, 'SR_NO_EXISTE_FMT') and 'nx.dfm' in r, r[:150])
r = call('delphi_designer', {'command': 'tree', 'path': 'C:\\Windows\\win.ini'})
# la puerta que para esta ruta es la JAULA (win.ini esta fuera de las raices)
check('fuera de jaula / no designer rechazado',
      mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT'), r[:150])
# los de la tabla que los juzga, del fuente: se miraban cuatro
COMANDOS = re.findall(r"'([\w-]+)', '", re.search(r'COMANDOS_DEL_DISENADOR: .*?= \((.*?)\);', open(
    os.path.join(mc.REPO, 'src', 'Server', 'Mcp.Tools.Designer.pas'), encoding='utf-8-sig').read(), re.S).group(1))[:14]
r = call('delphi_designer', {'command': 'volar'})
check('comando invalido', mc.es(r, 'SR_DESIGNER_CMD_FMT') and not mc.sin_respuesta(r), r[:120])
# la lista sale de la tabla de comandos (ComandosDeLaTabla): la de a mano no tenia flatten (report de
# Mistral 5 Nano en el completo de la 1.35, 19-dic)
check('comando invalido: la lista nombra TODOS los comandos, flatten tambien (ROJO: faltaba)',
      len(COMANDOS) == 14 and all(re.search(r'(?<![\w-])%s(?![\w-])' % re.escape(c), r) for c in COMANDOS), (COMANDOS, r[:300]))

# ---- eventos por nombre contra el .pas pareja, en lint, al ESCRIBIR y en insert=metodo ----
# hermes 25-sep-2026: OnClick = btnHelpClick con el handler en public (insert=metodo
# sin visibility lo deja al final de la clase): build verde, "Invalid property value"
# al cargar el form en Zorin. check-binding ya lo sabia; nadie lo llamaba.
EVP = os.path.join(BASE, 'UEv.pas')
EV = os.path.join(BASE, 'UEv.dfm')
open(EVP, 'w', encoding='utf-8', newline='\r\n').write(
"""unit UEv;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormEv = class(TForm)
    btnOk: TButton;
    btnHelp: TButton;
    btnNada: TButton;
    procedure btnOkClick(Sender: TObject);
  private
    procedure btnHelpClick(Sender: TObject);
  public
    { Public declarations }
  end;

implementation

{$R *.dfm}

procedure TFormEv.btnOkClick(Sender: TObject);
begin
end;

procedure TFormEv.btnHelpClick(Sender: TObject);
begin
end;

end.
""")
open(EV, 'w', encoding='utf-8', newline='\r\n').write(
"""object FormEv: TFormEv
  Caption = 'Ev'
  object btnOk: TButton
    Caption = 'Ok'
    OnClick = btnOkClick
  end
  object btnHelp: TButton
    Caption = '?'
    OnClick = btnHelpClick
  end
  object btnNada: TButton
    Caption = 'x'
    OnClick = btnNadaClick
  end
end
""")
r = call('delphi_designer', {'command': 'lint', 'path': EV})
check('lint: el handler en private se avisa (el cargador solo ve published)', 'btnHelpClick' in r and 'is NOT in published' in r, r[:600])
check('lint: el handler inexistente se avisa', 'btnNadaClick' in r and 'is not declared' in r, r[:600])
check('lint: el handler published NO se avisa',
      mc.abre(r, 'SN_DESIGNER_LINT_BAD_FMT') and 'UEv.dfm' in r and 'btnOkClick' not in r, r[:600])
r = call('delphi_edit', {'path': EV, 'old': "    Caption = '?'", 'new': "    Caption = 'Ayuda'"})
check('ESCRIBIR el designer avisa al momento del evento no resoluble', mc.abre(r, 'SK_EDIT_ESCRITO_EN_FMT') and 'btnHelpClick' in r and mc.es(r, 'SN_DESIGNER_BINDING_LINT_HEADER'), r[:700])
r = call('delphi_edit', {'path': EVP, 'insert': 'metodo', 'inclass': 'TFormEv', 'code': 'procedure btnNadaClick(Sender: TObject);\nbegin\nend;'})
src = open(EVP, encoding='utf-8').read()
check('insert=metodo sin visibility + evento cableado en el designer -> published, y lo dice', mc.es(r, 'SN_PATCH_INSERT_PUBLISHED_BY_EVENT_FMT') and src.index('procedure btnNadaClick') < src.index('  private'), r[:500])
r = call('delphi_designer', {'command': 'lint', 'path': EV})
check('tras el insert, el lint ya no avisa de btnNadaClick (y sigue avisando de btnHelpClick)', 'btnNadaClick' not in r and 'btnHelpClick' in r, r[:500])
r = call('delphi_designer', {'command': 'lint', 'path': DFM})
check('lint de un designer SIN .pas pareja sigue limpio, y dice que no se comparo con una clase (ROJO: "a paired .pas matches"; Haiku, la r5 de la 1.38)',
      mc.abre(r, 'SN_DESIGNER_LINT_OK_FMT') and mc.catalogo()['SF_DESIGNER_LINT_SIN_PAS'] in r, r[:300])

# 1.12.1 (prueba en vivo de la 1.12.0): la linea 'object Nombre: TClase' la
# leian seis regex con \w ASCII. Un objeto sin nombre o un nombre con acento
# no casaba, su end descolocaba el anidamiento y el componente de despues se
# tomaba por el form: nunca se miraba. Ahora UN lector (LineaDeObjeto).
ACP = os.path.join(BASE, 'UAcento.pas')
ACD = os.path.join(BASE, 'UAcento.dfm')
open(ACP, 'w', encoding='utf-8-sig', newline='\r\n').write(
"""unit UAcento;

interface

uses
  Vcl.Forms, Vcl.StdCtrls, System.Classes;

type
  TFormAcento = class(TForm)
    lblDirecci\u00f3n: TLabel;
  end;

implementation

{$R *.dfm}

end.
""")
open(ACD, 'w', encoding='utf-8-sig', newline='\r\n').write(
"""object FormAcento: TFormAcento
  Caption = 'A'
  object TMemo
  end
  object btnSinCampo: TButton
    Caption = 'z'
  end
  object lblDirecci\u00f3n: TLabel
    Caption = 'x'
  end
  object edtSinCampo\u00d1: TEdit
    Text = 'y'
  end
end
""")
# (18-oct-2026) los que faltan, de una clase que NINGUN campo nombra: con otro
# campo de su clase, TReader los crea (System.Classes, GetFieldClass) y ya no
# se avisan
r = call('delphi_designer', {'command': 'check-binding', 'path': ACD})
faltan = ' '.join(mc.como_json(r).get('componentsWithoutField', []))
check('check-binding: tras un objeto SIN nombre, el siguiente se mira (antes se tomaba por el form)',
      'btnSinCampo' in faltan, r[:600])
check('check-binding: un nombre con acento se lee entero: sin campo se avisa, con campo no',
      'edtSinCampo\u00d1' in faltan and 'lblDirecci\u00f3n' not in faltan, r[:600])
r = call('delphi_designer', {'command': 'tree', 'path': ACD})
# (el JSON trae el acento escapado: se mira el arbol, no el texto)
def _nodos(n):
    yield n
    for h in n.get('children', []):
        yield from _nodos(h)
pares = [(x.get('name', ''), x.get('class', '')) for x in _nodos(mc.como_json(r).get('root', {}))]
check('tree: el componente de nombre con acento sale con su nombre y su clase',
      ('lblDirecci\u00f3n', 'TLabel') in pares and not any(c.startswith('lblDirecci') for _, c in pares), pares)

# 4-oct-2026 (Hermes, VM 13.2, un form de produccion de un proyecto real): lint y
# check-binding caian con SYS-006 'Index out of bounds (2)' si el .pas tenia
# una cabecera de clase SIN parentesis detras de class: su ancestro iba en un
# grupo opcional y Groups[2] no existia (Lsp.Regex). 'class of' no es un
# bloque; class abstract(TBase) si, con su ancestro.
COP = os.path.join(BASE, 'UClaseOf.pas')
COD = os.path.join(BASE, 'UClaseOf.dfm')
open(COP, 'w', encoding='utf-8-sig', newline='\r\n').write(
"""unit UClaseOf;

interface

uses
  Vcl.Forms, Vcl.StdCtrls, System.Classes;

type
  TEsquema = class
  end;
  TEsquemaClass = class of TEsquema;
  TRaiz = class(TForm)
    btnRaiz: TButton;
  end;
  TBase = class abstract(TRaiz)
    btnBase: TButton;
  end;
  TFormClaseOf = class(TBase)
    lblUno: TLabel;
  end;

implementation

{$R *.dfm}

end.
""")
open(COD, 'w', encoding='utf-8-sig', newline='\r\n').write(
"""object FormClaseOf: TFormClaseOf
  object btnRaiz: TButton
  end
  object btnBase: TButton
  end
  object lblUno: TLabel
  end
  object chkSinCampo: TCheckBox
  end
end
""")
r = call('delphi_designer', {'command': 'check-binding', 'path': COD})
d = mc.como_json(r)
check('check-binding: con class of y una clase sin ancestro en el .pas NO cae (SYS-006 Index out of bounds)',
      not mc.es(r, 'SR_SYS_TOOL_FAILED_FMT') and 'Index out of bounds' not in r and d.get('form') == 'FormClaseOf', r[:400])
check('check-binding: el ancestro de una class abstract(TRaiz) se sigue: el campo de TRaiz cuenta, el que falta se avisa',
      d.get('inheritanceChain') == 'TFormClaseOf -> TBase -> TRaiz' and
      'chkSinCampo' in ' '.join(d.get('componentsWithoutField', [])) and
      'btnRaiz' not in ' '.join(d.get('componentsWithoutField', [])), r[:500])
# un ancestro escrito con su unidad (Vcl.Forms.TForm) es una raiz como TForm:
# no lo era, la clase salia "partial" y lo que falta no se avisaba (revision
# del 4-oct-2026)
NSP = os.path.join(BASE, 'UConUnidad.pas')
NSD = os.path.join(BASE, 'UConUnidad.dfm')
open(NSP, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'unit UConUnidad;\n\ninterface\n\nuses\n  Vcl.Forms, Vcl.StdCtrls;\n\ntype\n'
    '  TFormNs = class(Vcl.Forms.TForm)\n    lblUno: TLabel;\n  end;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n')
open(NSD, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'object FormNs: TFormNs\n  object lblUno: TLabel\n  end\n  object chkFaltaNs: TCheckBox\n  end\nend\n')
d = mc.como_json(call('delphi_designer', {'command': 'check-binding', 'path': NSD}))
check('check-binding: class(Vcl.Forms.TForm) es una raiz: no sale partial y lo que falta se avisa',
      'partialNote' not in d and 'chkFaltaNs' in ' '.join(d.get('componentsWithoutField', [])), str(d)[:400])
# una clase SIN cuerpo en la cadena ('TFormBase = class(TForm);') no tiene
# miembros: se leian como suyos los de la clase de debajo, y un componente sin
# campo quedaba tapado por el campo de otra clase (revision del 4-oct-2026)
SCP = os.path.join(BASE, 'USinCuerpo.pas')
SCD = os.path.join(BASE, 'USinCuerpo.dfm')
open(SCP, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'unit USinCuerpo;\n\ninterface\n\nuses\n  Vcl.Forms, Vcl.StdCtrls;\n\ntype\n'
    '  TFormBaseSc = class(TForm);\n  TOtraSc = class(TForm)\n    chkAjena: TCheckBox;\n  end;\n'
    '  TFormSc = class(TFormBaseSc)\n    lblUno: TLabel;\n  end;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n')
open(SCD, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'object FormSc: TFormSc\n  object lblUno: TLabel\n  end\n  object chkAjena: TCheckBox\n  end\nend\n')
d = mc.como_json(call('delphi_designer', {'command': 'check-binding', 'path': SCD}))
check('check-binding: una clase sin cuerpo en la cadena no se lleva los campos de la de debajo',
      d.get('inheritanceChain') == 'TFormSc -> TFormBaseSc' and
      'chkAjena' in ' '.join(d.get('componentsWithoutField', [])), str(d)[:400])
# 7.1 de la 1.18.0 (sin prueba desde la segunda revision de la 1.17.0): el
# evento de un ITEM de una coleccion (el OnClick de un TButtonItem) es una
# propiedad mas: sin su manejador se avisa, con el no
ITP = os.path.join(BASE, 'UItems.pas')
ITD = os.path.join(BASE, 'UItems.dfm')
open(ITP, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'unit UItems;\n\ninterface\n\nuses\n  Vcl.Forms, Vcl.CategoryButtons, System.Classes;\n\ntype\n'
    '  TFormItems = class(TForm)\n    Cats: TCategoryButtons;\n    procedure ItemConManejador(Sender: TObject);\n'
    '  end;\n\nimplementation\n\n{$R *.dfm}\n\nprocedure TFormItems.ItemConManejador(Sender: TObject);\nbegin\nend;\n\nend.\n')
open(ITD, 'w', encoding='utf-8-sig', newline='\r\n').write(
    "object FormItems: TFormItems\n  object Cats: TCategoryButtons\n    Categories = <\n      item\n"
    "        Caption = 'Uno'\n        Items = <\n          item\n            Caption = 'a'\n"
    "            OnClick = ItemSinManejador\n          end\n          item\n            Caption = 'b'\n"
    "            OnClick = ItemConManejador\n          end>\n      end>\n  end\nend\n")
d = mc.como_json(call('delphi_designer', {'command': 'check-binding', 'path': ITD}))
sin = ' '.join(d.get('eventsWithoutMethod', []))
check('check-binding: el evento de un item de una coleccion sin su manejador se avisa (y el que lo tiene no)',
      d.get('clean') is False and 'ItemSinManejador' in sin and 'ItemConManejador' not in sin, str(d)[:500])
# y un segundo objeto de FUERA (dos raices pegadas): lo de detras no se lee;
# se reasignaba la raiz y la primera se perdia (segunda revision de la 1.17.0)
DRD = os.path.join(BASE, 'UDosRaices.dfm')
open(DRD, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'object FormDos: TFormDos\n  object BtnUno: TButton\n  end\nend\n'
    'object FormOtra: TFormOtra\n  object BtnDos: TButton\n  end\nend\n')
raiz = mc.como_json(call('delphi_designer', {'command': 'tree', 'path': DRD})).get('root', {})
check('tree: con dos raices pegadas manda la primera, con sus hijos, y lo de detras no se lee',
      raiz.get('name') == 'FormDos' and [h.get('name') for h in raiz.get('children', [])] == ['BtnUno'],
      str(raiz)[:300])
r = call('delphi_designer', {'command': 'lint', 'path': COD})
# (y llega al binding: el aviso del componente sin campo sale tambien sin tabla)
check('lint: con class of en el .pas NO cae y mira el form contra su clase',
      'Index out of bounds' not in r and not mc.es(r, 'SR_SYS_TOOL_FAILED_FMT') and 'chkSinCampo' in r, r[:300])

# los avisos del enlace form-clase decian "line N of the .dfm" tambien de un .fmx
# (medido el 14-oct en un DSGN-021 de un form FMX; 1.18.3): dicen el fichero del form.
# Un TActionList sin campo, no un TLabel: desde el hecho R (18-oct-2026) un TLabel
# sin campo no avisa porque FMX.StdCtrls lo registra al ejecutar (RegisterFmxClasses)
# y TReader lo crea igual; a TActionList y TImageList no los registra nadie (medido
# con check-binding sobre diez clases FMX)
FXP = os.path.join(BASE, 'UFmxSinCampo.pas')
FXD = os.path.join(BASE, 'UFmxSinCampo.fmx')
open(FXP, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'unit UFmxSinCampo;\n\ninterface\n\nuses\n  FMX.Forms, FMX.ActnList, System.Classes;\n\ntype\n'
    '  TFormFx = class(TForm)\n  end;\n\nimplementation\n\n{$R *.fmx}\n\nend.\n')
open(FXD, 'w', encoding='utf-8-sig', newline='\r\n').write(
    "object FormFx: TFormFx\n  object ActionsFx: TActionList\n    Left = 8\n  end\nend\n")
r = call('delphi_designer', {'command': 'check-binding', 'path': FXD})
check('check-binding de un .fmx: el aviso nombra el fichero del form, no ".dfm"',
      'ActionsFx' in r and '.dfm' not in r, r[:400])

r = call('delphi_designer', {'command': 'totext', 'path': BIN})
# aceptado = llego al conversor (el BIN de prueba esta danado: lo dice el)
check('to-text sin guion (totext) se acepta como alias: no es "comando invalido"',
      not mc.es(r, 'SR_DESIGNER_CMD_FMT') and 'could not convert it to text' in r, r[:200])

srv.mata()
mc.borra(BASE)  # con el servidor va su caja de paquetes: cien megas (V65 de la 1.24)
mc.fin('designer battery')
