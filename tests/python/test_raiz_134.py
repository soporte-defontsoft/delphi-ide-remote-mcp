# -*- coding: utf-8 -*-
"""1.34 (C4, informe de campo de un agente, 13-dic-2026): renombrar la RAIZ de un form o de un frame - su
Name y su clase - lo negaban las dos tools (DSGN-085 en delphi_designer set prop=Name, RENAME-019 en
delphi_rename_symbol) y lo mandaban al IDE. Medido con David en el IDE (14-dic): el Object Inspector cambia
POR TEXTO la cabecera, la clase, los prefijos de sus metodos, la variable global, el comentario y el
CreateForm del .dpr y el <Form> del .dproj, y deja SIN COMPILAR el resto de su unidad, las demas y el form
que incrusta el frame (que al abrirlo, con Ignore y guardar, lo pierde). Ahora el form se renombra entero:
el formato del IDE + cada referencia confirmada por el motor + las cabeceras de los forms que lo incrustan.

  R1 designer set prop=Name sobre la raiz de un frame incrustado: cada linea como la del IDE, y las demas
     referencias (su unidad, la del form que lo incrusta, una unidad suelta); el comentario intacto
  R2 el proyecto compila y el form que incrusta el frame se sigue leyendo (lint, el parser del IDE)
  R3 una cadena que nombra la clase (FindClass('TForm2')) o el Name ('Form2', la del manejador del form
     medido con el IDE) bloquea, como en un rename, y dice donde: nada escrito
  R4 rename_symbol sobre la variable de un form autocreado, preview: nada escrito, la nota, y el Caption
     igual al Name se queda (designerKept: el IDE de FMX tampoco lo cambia)
  R5 ...apply: la variable, el CreateForm EN SU SITIO (la principal sigue primera), los usos en otras
     unidades; compila
  R6 la clase nueva sin T: RENAME-025, nada escrito
  R7 un componente que ya se llama asi: RENAME-027, nada escrito
  R8 VCL con la clase SIN convencion (FormMain: TPrincipal): rename_symbol sobre la clase da T + Name, y la
     variable, que se llama como el Name, tambien; el IDE la dejaba y el proyecto no compilaba
  R9 un .dfm binario: RENAME-026, nada escrito

Uso:  python tests/python/test_raiz_134.py [ruta-a-DelphiLspMcp.exe]
"""
import hashlib
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('raiz_134')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)  # to-binary (R9) va por el ayudante
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
FMX = os.path.join(JAIL, 'Fmx')
VCL = os.path.join(JAIL, 'Vcl')
BOM = b'\xef\xbb\xbf'


def escribe(p, texto):
    """Como los deja delphi_create: un fuente en UTF-8 con BOM, un form ASCII SIN BOM (O1 de la 1.34: como
    lo guarda el IDE), y CRLF. (B4 del revisor de baterias de la 1.34: los forms iban con BOM y nadie media que
    el renombrado deje sin BOM uno que no lo tenia)"""
    datos = texto.replace('\n', '\r\n').encode('utf-8')
    open(p, 'wb').write(datos if p.endswith(('.fmx', '.dfm')) else BOM + datos)


def huellas():
    out = {}
    for raiz, dirs, fs in os.walk(JAIL):
        dirs[:] = [d for d in dirs if d not in (mc.PAPELERA, 'Win32', 'Win64', '__history', '__recovery')]
        for f in fs:
            if f.endswith(('.pas', '.dpr', '.dfm', '.fmx', '.dproj')):
                p = os.path.join(raiz, f)
                out[p] = hashlib.sha256(open(p, 'rb').read()).hexdigest()
    return out


def posicion(p, linea):
    """La linea 0-based de 'linea' (entera, sin sangria) y la columna de su primer caracter."""
    for i, l in enumerate(mc.lee(p).split('\r\n')):
        if l.strip() == linea:
            return i, len(l) - len(l.lstrip())
    raise AssertionError('no esta %r en %s' % (linea, p))


def bytes_intactos(p):
    b = open(p, 'rb').read()
    if p.endswith(('.fmx', '.dfm')):
        como_nacio = not b.startswith(BOM) and all(c < 128 for c in b)
    else:
        como_nacio = b.startswith(BOM)
    return como_nacio and b'\n' not in b.replace(b'\r\n', b'')


FRAME_PAS = """unit UFrameVenta;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Graphics, FMX.Controls, FMX.Forms, FMX.Dialogs, FMX.StdCtrls;

type
  TDocumentoVentaFrame = class(TFrame)
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
  private
  public
    class function Crea(AOwner: TComponent): TDocumentoVentaFrame;
  end;

implementation

{$R *.fmx}

procedure TDocumentoVentaFrame.Button1Click(Sender: TObject);
begin
  Button1.Text := ClassName; // TDocumentoVentaFrame en un comentario
end;

class function TDocumentoVentaFrame.Crea(AOwner: TComponent): TDocumentoVentaFrame;
begin
  Result := TDocumentoVentaFrame.Create(AOwner);
end;

initialization
  RegisterClass(TDocumentoVentaFrame);

end.
"""
FRAME_FMX = """object DocumentoVentaFrame: TDocumentoVentaFrame
  Size.Width = 320.000000000000000000
  Size.Height = 240.000000000000000000
  Size.PlatformDefault = False
  object Button1: TButton
    Position.X = 10.000000000000000000
    Position.Y = 10.000000000000000000
    TabOrder = 0
    Text = 'Button1'
    OnClick = Button1Click
  end
end
"""
FORM2_PAS = """unit UForm2;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls;

type
  TForm2 = class(TForm)
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
  private
  public
  end;

var
  Form2: TForm2;

implementation

{$R *.fmx}

procedure TForm2.Button1Click(Sender: TObject);
begin
  Form2.Caption := 'Form2';
end;

end.
"""
FORM2_FMX = """object Form2: TForm2
  Left = 0
  Top = 0
  Caption = 'Form2'
  ClientHeight = 480
  ClientWidth = 640
  FormFactor.Width = 320
  FormFactor.Height = 480
  FormFactor.Devices = [Desktop]
  DesignerMasterStyle = 0
  object Button1: TButton
    Position.X = 10.000000000000000000
    Position.Y = 10.000000000000000000
    TabOrder = 0
    Text = 'Button1'
    OnClick = Button1Click
  end
end
"""
MAIN_PAS = """unit UMain;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, UFrameVenta;

type
  TFormMain = class(TForm)
    FrameVenta1: TDocumentoVentaFrame;
  private
  public
    procedure Abre;
  end;

var
  FormMain: TFormMain;

implementation

uses
  UForm2;

{$R *.fmx}

procedure TFormMain.Abre;
var
  F: TDocumentoVentaFrame;
begin
  F := TDocumentoVentaFrame.Crea(Self);
  F.Parent := Self;
  Form2.Show;
end;

end.
"""
MAIN_FMX = """object FormMain: TFormMain
  Left = 0
  Top = 0
  Caption = 'FormMain'
  ClientHeight = 480
  ClientWidth = 640
  FormFactor.Width = 320
  FormFactor.Height = 480
  FormFactor.Devices = [Desktop]
  DesignerMasterStyle = 0
  inline FrameVenta1: TDocumentoVentaFrame
    Position.X = 10.000000000000000000
    Position.Y = 10.000000000000000000
    TabOrder = 1
  end
end
"""
USA_PAS = """unit UUsa;

interface

uses
  System.Classes, UFrameVenta;

function NuevoFrame(AOwner: TComponent): TDocumentoVentaFrame;
procedure MuestraForm2;

implementation

uses
  UForm2;

function NuevoFrame(AOwner: TComponent): TDocumentoVentaFrame;
begin
  Result := TDocumentoVentaFrame.Crea(AOwner);
end;

procedure MuestraForm2;
begin
  Form2.Show;
end;

end.
"""

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='raiz', t=300)
call = srv.call
try:
    # ---- el proyecto FMX, nacido por las tools y con los fuentes medidos con el IDE ----
    r = call('delphi_create', {'kind': 'project-fmx', 'name': 'RaizApp', 'dir': FMX})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    DPR = os.path.join(FMX, 'RaizApp.dpr')
    DPROJ = os.path.join(FMX, 'RaizApp.dproj')
    r = call('delphi_create', {'kind': 'frame-fmx', 'name': 'UFrameVenta', 'formname': 'DocumentoVentaFrame',
                               'project': DPROJ})
    assert not mc.fallo(r), r
    r = call('delphi_create', {'kind': 'form-fmx', 'name': 'UForm2', 'formname': 'Form2', 'project': DPROJ})
    assert not mc.fallo(r), r
    r = call('delphi_create', {'kind': 'unit', 'name': 'UUsa', 'project': DPROJ, 'content': USA_PAS.replace('\n', '\r\n')})
    assert not mc.fallo(r), r
    P = {n: os.path.join(FMX, n) for n in ('UFrameVenta.pas', 'UFrameVenta.fmx', 'UForm2.pas', 'UForm2.fmx',
                                         'UMain.pas', 'UMain.fmx', 'UUsa.pas')}
    for n, t in (('UFrameVenta.pas', FRAME_PAS), ('UFrameVenta.fmx', FRAME_FMX), ('UForm2.pas', FORM2_PAS),
                 ('UForm2.fmx', FORM2_FMX), ('UMain.pas', MAIN_PAS), ('UMain.fmx', MAIN_FMX), ('UUsa.pas', USA_PAS)):
        escribe(P[n], t)
    r = call('delphi_build', {'project': DPROJ, 'platform': 'Win64'})
    assert mc.como_json(r).get('success') is True, r[:600]
    for fw, rt in mc.espera_tablas(call):
        assert mc.tabla_lista(rt), (fw, rt[:300])

    # ---- R1: el frame, por la puerta del disenador ----
    r = call('delphi_designer', {'command': 'set', 'path': P['UFrameVenta.fmx'], 'component': 'DocumentoVentaFrame',
                                 'prop': 'Name', 'value': 'DocumentoVenta'})
    j = mc.como_json(r)
    check('R1 set prop=Name sobre la raiz: aplicado (era DSGN-085)', j.get('applied') is True, r[:600])
    check('R1 la nota dice quien escribe cada cosa: el changeset y, el <Form> del .dproj, su escritor (RENAME-032; '
          'RENAME-004 decia "todas por el changeset")', mc.es(r, 'SN_RENAME_RAIZ_APLICADA')
          and not mc.es(r, 'SN_RENAME_APPLIED_NOTE'), r[-600:])
    check('R1 la respuesta dice el form: Name y clase, la clase T + Name',
          (j.get('form') or {}).get('newName') == 'DocumentoVenta'
          and (j.get('form') or {}).get('newClass') == 'TDocumentoVenta', r[:400])
    esperado = FRAME_PAS.replace('TDocumentoVentaFrame', 'TDocumentoVenta').replace(
        '// TDocumentoVenta en un comentario', '// TDocumentoVentaFrame en un comentario')
    check('R1 su unidad: la clase, los prefijos, el tipo de retorno, el Create y el RegisterClass; el '
          'comentario intacto (el IDE dejaba el retorno y el Create: no compilaba)',
          mc.lee(P['UFrameVenta.pas']) == esperado.replace('\n', '\r\n'), mc.lee(P['UFrameVenta.pas']))
    check('R1 su designer: la cabecera como la escribe el IDE, lo demas intacto',
          mc.lee(P['UFrameVenta.fmx']) == FRAME_FMX.replace(
              'object DocumentoVentaFrame: TDocumentoVentaFrame', 'object DocumentoVenta: TDocumentoVenta').replace(
              '\n', '\r\n'), mc.lee(P['UFrameVenta.fmx']))
    check('R1 el form que lo incrusta: su inline (el IDE lo dejaba, y con Ignore y guardar perdia el frame)',
          mc.lee(P['UMain.fmx']) == MAIN_FMX.replace('TDocumentoVentaFrame', 'TDocumentoVenta').replace('\n', '\r\n'),
          mc.lee(P['UMain.fmx']))
    check('R1 su unidad y la unidad suelta: el campo, la local, la llamada y la funcion',
          mc.lee(P['UMain.pas']) == MAIN_PAS.replace('TDocumentoVentaFrame', 'TDocumentoVenta').replace('\n', '\r\n')
          and mc.lee(P['UUsa.pas']) == USA_PAS.replace('TDocumentoVentaFrame', 'TDocumentoVenta').replace('\n', '\r\n'),
          (mc.lee(P['UMain.pas']), mc.lee(P['UUsa.pas'])))
    dpr = mc.lee(DPR)
    check('R1 el .dpr: el Name entre llaves de su entrada, como el IDE',
          "UFrameVenta in 'UFrameVenta.pas' {DocumentoVenta: TFrame}," in dpr and 'DocumentoVentaFrame' not in dpr, dpr)
    dproj = mc.lee(DPROJ)
    check('R1 el .dproj: su <Form>', '<Form>DocumentoVenta</Form>' in dproj and 'DocumentoVentaFrame' not in dproj,
          [l for l in dproj.split('\r\n') if '<Form>' in l])
    check('R1 los fuentes con su BOM, los forms ASCII sin el (como los guarda el IDE), y su CRLF',
          all(bytes_intactos(P[n]) for n in P), [n for n in P if not bytes_intactos(P[n])])

    # ---- R2: el juez: compila, y el form que lo incrusta se sigue leyendo ----
    r = call('delphi_build', {'project': DPROJ, 'platform': 'Win64'})
    check('R2 el proyecto compila tras renombrar el frame', mc.como_json(r).get('success') is True, r[:600])
    r = call('delphi_designer', {'command': 'lint', 'path': P['UMain.fmx']})
    check('R2 el form que incrusta el frame: LINT CLEAN (el IDE decia "Class TDocumentoVentaFrame not found")',
          mc.es(r, 'SN_DESIGNER_LINT_OK_FMT'), r[:400])

    # ---- R3: una cadena que nombra la clase en codigo bloquea, como en un rename ----
    # (revisor de baterias de la 1.34: R3a iba PRIMERO, con el 'Form2' del manejador aun en UForm2.pas, y esa
    # cadena sola ya bloquea - medido: sin el FindClass en el fixture, R3a seguia verde. Ahora el manejador
    # primero; luego, sin el, la cadena de la CLASE sola, y la negativa nombra su sitio y no el del manejador)
    l0, c0 = posicion(P['UForm2.pas'], 'Form2: TForm2;')
    # ...la cadena del manejador, que es el Name: FindComponent('Form2') no se distingue de ella
    antes = huellas()
    r = call('delphi_rename_symbol', {'path': P['UForm2.pas'], 'line': l0, 'character': c0, 'newname': 'Otro',
                                      'mode': 'apply'})
    check('R3 \'Form2\' en el codigo de su manejador: no aplicable (RENAME-020), dice el sitio y nada escrito',
          mc.como_json(r).get('applied') is False and mc.es(r, 'SR_RENAME_STRINGS_FMT')
          and 'UForm2.pas:26' in r and huellas() == antes, r[:600])
    FORM2_PAS = FORM2_PAS.replace("'Form2';", "'Segundo';")
    escribe(P['UForm2.pas'], FORM2_PAS)
    escribe(P['UUsa.pas'], USA_PAS.replace('TDocumentoVentaFrame', 'TDocumentoVenta').replace(
        '  Form2.Show;', "  if FindClass('TForm2') = nil then;\n  Form2.Show;"))
    antes = huellas()
    r = call('delphi_rename_symbol', {'path': P['UForm2.pas'], 'line': l0, 'character': c0, 'newname': 'Otro',
                                      'mode': 'apply'})
    j = mc.como_json(r)
    check('R3 FindClass(\'TForm2\') sola (el manejador ya no la nombra): no aplicable (RENAME-020, por la clase), '
          'nombra UUsa.pas y no el manejador, y nada escrito',
          j.get('applied') is False and mc.es(r, 'SR_RENAME_STRINGS_FMT') and 'UUsa.pas:' in r
          and 'UForm2.pas:26' not in r and huellas() == antes, r[:600])
    escribe(P['UUsa.pas'], USA_PAS.replace('TDocumentoVentaFrame', 'TDocumentoVenta'))

    # ---- R4: el form autocreado, por su variable: preview ----
    antes = huellas()
    r = call('delphi_rename_symbol', {'path': P['UForm2.pas'], 'line': l0, 'character': c0, 'newname': 'Otro'})
    j = mc.como_json(r)
    forma = j.get('form') or {}
    check('R4 preview sobre la variable de un form: aplicable, el form entero (RENAME-030) y nada escrito',
          j.get('applicable') is True and mc.es(r, 'SN_RENAME_RAIZ_NOTE') and huellas() == antes, r[:600])
    check('R4 la variable lleva el Name y se renombra con el; la clase T + Name',
          forma.get('newVariable') == 'Otro' and forma.get('newClass') == 'TOtro', forma)
    guardadas = mc.aciertos(r, 'designerKept')
    check('R4 el Caption igual al Name se queda, y se dice (designerKept, RENAME-029)',
          any("Caption = 'Form2'" in g.get('text', '') for g in guardadas)
          and mc.es(r, 'SN_RENAME_RAIZ_GUARDADAS_FMT'), guardadas)
    filas = mc.aciertos(r, 'changes')
    check('R4 cada fila trae la linea como esta (text) y como queda (new)',
          filas and all('text' in f and 'new' in f for f in filas), filas[:3])

    # ---- R5: ...apply ----
    r = call('delphi_rename_symbol', {'path': P['UForm2.pas'], 'line': l0, 'character': c0, 'newname': 'Otro',
                                      'mode': 'apply'})
    j = mc.como_json(r)
    check('R5 apply: aplicado', j.get('applied') is True, r[:600])
    check('R5 su designer: la cabecera; el Caption se queda',
          mc.lee(P['UForm2.fmx']) == FORM2_FMX.replace('object Form2: TForm2', 'object Otro: TOtro').replace(
              '\n', '\r\n'), mc.lee(P['UForm2.fmx']))
    check('R5 su unidad: la clase, la variable, el prefijo y el uso de la variable en su manejador',
          mc.lee(P['UForm2.pas']) == FORM2_PAS.replace('TForm2', 'TOtro').replace('  Form2: TOtro;', '  Otro: TOtro;')
          .replace('  Form2.Caption', '  Otro.Caption').replace('\n', '\r\n'), mc.lee(P['UForm2.pas']))
    check('R5 los usos de la variable en las otras unidades',
          '  Otro.Show;' in mc.lee(P['UMain.pas']) and '  Otro.Show;' in mc.lee(P['UUsa.pas'])
          and 'Form2.Show' not in mc.lee(P['UMain.pas']) + mc.lee(P['UUsa.pas']), '')
    dpr = mc.lee(DPR)
    check('R5 el .dpr: su entrada y su CreateForm EN SU SITIO (la principal sigue la primera)',
          "UForm2 in 'UForm2.pas' {Otro}," in dpr and 'Application.CreateForm(TOtro, Otro);' in dpr
          and 0 <= dpr.find('Application.CreateForm(TFormMain, FormMain);') < dpr.find('Application.CreateForm(TOtro, Otro);'),
          dpr)
    check('R5 el .dproj: su <Form>', '<Form>Otro</Form>' in mc.lee(DPROJ) and '<Form>Form2</Form>' not in mc.lee(DPROJ), '')
    r = call('delphi_build', {'project': DPROJ, 'platform': 'Win64'})
    check('R5 compila (el IDE dejaba el uso en su manejador y en otras unidades)', mc.como_json(r).get('success') is True,
          r[:600])

    # ---- R6 y R7: lo que no se puede, sin escribir nada ----
    antes = huellas()
    l1, c1 = posicion(P['UForm2.pas'], 'TOtro = class(TForm)')
    r = call('delphi_rename_symbol', {'path': P['UForm2.pas'], 'line': l1, 'character': c1, 'newname': 'Ventana',
                                      'mode': 'apply'})
    check('R6 la clase de un form sin la T: RENAME-025 y nada escrito',
          mc.es(r, 'SR_RENAME_RAIZ_SIN_T_FMT') and mc.como_json(r).get('applied') is False and huellas() == antes, r[:500])
    r = call('delphi_designer', {'command': 'set', 'path': P['UForm2.fmx'], 'component': 'Otro', 'prop': 'Name',
                                 'value': 'Button1'})
    check('R7 el Name de un componente suyo: RENAME-027 y nada escrito',
          mc.es(r, 'SR_RENAME_RAIZ_NOMBRE_OCUPADO_FMT') and huellas() == antes, r[:500])

    # ---- R8: VCL, la clase sin convencion ----
    r = call('delphi_create', {'kind': 'project-vcl', 'name': 'RaizVcl', 'dir': VCL})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    VPAS = os.path.join(VCL, 'UMain.pas')
    VDFM = os.path.join(VCL, 'UMain.dfm')
    VDPR = os.path.join(VCL, 'RaizVcl.dpr')
    VDPROJ = os.path.join(VCL, 'RaizVcl.dproj')
    for p, a, b in ((VPAS, 'TFormMain', 'TPrincipal'), (VDFM, 'TFormMain', 'TPrincipal'), (VDPR, 'TFormMain', 'TPrincipal')):
        escribe(p, mc.lee(p).replace(a, b).replace('\r\n', '\n'))
    l2, c2 = posicion(VPAS, 'TPrincipal = class(TForm)')
    r = call('delphi_rename_symbol', {'path': VPAS, 'line': l2, 'character': c2, 'newname': 'TVentana', 'mode': 'apply'})
    check('R8 la clase sin convencion, por rename_symbol: aplicado', mc.como_json(r).get('applied') is True, r[:600])
    vpas, vdfm, vdpr = mc.lee(VPAS), mc.lee(VDFM), mc.lee(VDPR)
    check('R8 T + Name, y la variable que se llamaba como el Name tambien (el IDE la dejaba: FormMain: TVentana)',
          'TVentana = class(TForm)' in vpas and '  Ventana: TVentana;' in vpas and 'FormMain' not in vpas, vpas)
    check('R8 el .dfm, el .dpr y el .dproj',
          vdfm.startswith('object Ventana: TVentana\r\n') and "UMain in 'UMain.pas' {Ventana}" in vdpr
          and 'Application.CreateForm(TVentana, Ventana);' in vdpr and '<Form>Ventana</Form>' in mc.lee(VDPROJ),
          (vdfm[:60], vdpr))
    r = call('delphi_build', {'project': VDPROJ, 'platform': 'Win64'})
    check('R8 compila', mc.como_json(r).get('success') is True, r[:600])

    # ---- R9: un .dfm binario no se escribe a medias ----
    r = call('delphi_designer', {'command': 'to-binary', 'path': VDFM})
    assert not mc.fallo(r), r[:300]
    antes = huellas()
    l3, c3 = posicion(VPAS, 'TVentana = class(TForm)')
    r = call('delphi_rename_symbol', {'path': VPAS, 'line': l3, 'character': c3, 'newname': 'TPantalla', 'mode': 'apply'})
    check('R9 un .dfm binario: RENAME-026 y nada escrito',
          mc.es(r, 'SR_RENAME_RAIZ_BINARIO_FMT') and mc.como_json(r).get('applied') is False and huellas() == antes,
          r[:500])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('renombrar la raiz de un form o un frame (C4 de la 1.34)')
