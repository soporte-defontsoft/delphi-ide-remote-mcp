unit Bat.ConQuienVa120;

{ DSGN-047 y DSGN-087 de la 1.20, medidos en el historial de Hermes el 16-oct
  (lo de Hermes aparte: sus pruebas de borde, las pausas de su puente).

  DSGN-047, un parametro que no va con el comando: de 10 casos, 4 eran un
  command OLVIDADO ((path, maxdepth) sin command) y el mensaje decia "path no va
  con command=info", que el modelo no habia pedido. Ahora ParametroQueNoVa, la
  regla de las 13 tools de varios modos, dice tambien con que modos SI va,
  sacado de la MISMA tabla (sin lista propia).

  DSGN-087, una propiedad que la clase no publica: la mayoria de los casos de
  verdad (set, insert y los avisos del lint tras delphi_edit) eran la propiedad
  de la OTRA plataforma (Alignment en un TLabel FMX, Caption en un TButton FMX,
  Position.X en un TLabel VCL), y la parecida por distancia mentia: "Did you
  mean Action?" por Caption y "Hint.Color" por Font.Color (Hint es una cadena).
  Ahora el juez lo dice con la tabla del otro marco, y la parecida solo propone
  una ruta que existe entera.

    V1  designer sin command con path y maxdepth: "What you sent (path,
        maxdepth) goes with: tree." (ROJO en produccion: solo "info takes...")
    V2  to-text con path y out: "What you sent (path, out) goes with: preview."
    V3  delphi_edit old/new con code: '"code" goes with: insert=rutina-global,
        insert=metodo.'
    V4  set Alignment en un TLabel FMX: es la del TLabel de la VCL
    V5  set Font.Color en un TEdit FMX: la del TEdit de la VCL, y no Hint.Color
    V6  insert de un TButton FMX con Caption: la del TButton de la VCL, y no
        "Did you mean Action?"
    V7  set Position.X en un TLabel VCL: la del TLabel de FMX
    V8  control: AlignTo en un TLayout FMX sigue diciendo "Did you mean Align?"
        (la VCL no tiene TLayout: sin pista)
    V9  control: una propiedad que no existe en ningun marco: ni pista ni parecida
    V10 lint de un FMX escrito a mano: Alignment en el TLabel y
        TextSettings.Font.Color (la pista en el trozo que falla: el TFont de la VCL)
    V11 Hent.Color en un TLabel VCL: ni "Did you mean Hint.Color?" (no existe)
    V12 control de V11: Fant.Size sigue proponiendo Font.Size (existe)
    V13 otra tool por la misma regla: delphi_textedit old/new con content:
        '"content" goes with: create=true.' - el modo como se pide: "goes with:
        create" se leyo como command=create, tres llamadas fallidas (C2 de la
        1.29.2). ROJO contra cd54dce4
    V14 su gemela en delphi_edit: old/new con confirm: '"confirm" goes with:
        restore=true.' ROJO contra cd54dce4

  De tests\python\test_con_quien_va_120.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  FMX2 = 'object FormF: TFormF'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''F'''#13#10'  ClientHeight = ' +
      '480'#13#10'  ClientWidth = 640'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  ' +
      'FormFactor.Devices = [Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'  object Label1: TLabel'#13#10'    ' +
      'Position.X = 10.000000000000000000'#13#10'    Position.Y = 10.000000000000000000'#13#10'    Text = ' +
      '''Label1'''#13#10'{label}  end'#13#10'  object Edit1: TEdit'#13#10'    Position.X = ' +
      '10.000000000000000000'#13#10'    Position.Y = 40.000000000000000000'#13#10'    TabOrder = 0'#13#10'  end'#13#10' ' +
      ' object Layout1: TLayout'#13#10'    Position.X = 10.000000000000000000'#13#10'    Position.Y = ' +
      '80.000000000000000000'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10;
  PAS_FMX = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Types, System.UITypes, ' +
      'System.Classes, System.Variants,'#13#10'  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, ' +
      'FMX.StdCtrls, FMX.Edit, FMX.Layouts, FMX.Controls.Presentation;'#13#10#13#10'type'#13#10'  TFormF = ' +
      'class(TForm)'#13#10'    Label1: TLabel;'#13#10'    Edit1: TEdit;'#13#10'    Layout1: TLayout;'#13#10'  ' +
      'end;'#13#10#13#10'var'#13#10'  FormF: TFormF;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.fmx}'#13#10#13#10'end.'#13#10;
  VCL2 = 'object FormV: TFormV'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''V'''#13#10'  ClientHeight = ' +
      '200'#13#10'  ClientWidth = 300'#13#10'  object Label1: TLabel'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    ' +
      'Width = 30'#13#10'    Height = 15'#13#10'    Caption = ''Label1'''#13#10'  end'#13#10'end'#13#10;
  PAS_VCL = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Classes, Vcl.Controls, ' +
      'Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TFormV = class(TForm)'#13#10'    Label1: TLabel;'#13#10'  ' +
      'end;'#13#10#13#10'var'#13#10'  FormV: TFormV;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.dfm}'#13#10#13#10'end.'#13#10;

type
  TConQuienVa120 = class(TPrueba)
  strict private
    function Fmx(const Nombre: string; const Rotulo: string = ''): string;
    function Vcl(const Nombre: string): string;
    function Plano(const R: string): string;
    function Pista(const Propiedad: string; const Marco: string; const Clase: string; const Este: string): string;
    function Quizas(const Parecida: string): string;
    function VaCon(const Parametro: string; const Modos: string): string;
    function LoEnviadoVaCon(const Enviado: string; const Comando: string): string;
    function Estilo(const Clase: string): string;
  public
    procedure Mide; override;
  end;

function TConQuienVa120.Fmx(const Nombre: string; const Rotulo: string = ''): string;
begin
  var P := Jaula + '\' + Nombre + '.fmx';
  EscribeCrudo(P, 'ï»¿' + AUtf8(FMX2.Replace('{label}', Rotulo)));
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', AUtf8(PAS_FMX.Replace('{u}', Nombre)));
  Result := P;
end;

function TConQuienVa120.Vcl(const Nombre: string): string;
begin
  var P := Jaula + '\' + Nombre + '.dfm';
  EscribeCrudo(P, VCL2);
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', PAS_VCL.Replace('{u}', Nombre));
  Result := P;
end;

{ La respuesta con las comillas como las escribe el servidor (en una respuesta JSON van escapadas). }
function TConQuienVa120.Plano(const R: string): string;
begin
  Result := R.Replace('\"', '"');
end;

function TConQuienVa120.Pista(const Propiedad: string; const Marco: string; const Clase: string; const Este: string): string;
begin
  Result := Format(SF_DSGN_EN_EL_OTRO_MARCO_FMT, [Propiedad, Marco, Clase, Este]);
end;

function TConQuienVa120.Quizas(const Parecida: string): string;
begin
  Result := Format(SF_DESIGNER_QUIZAS_FMT, [Parecida]);
end;

function TConQuienVa120.VaCon(const Parametro: string; const Modos: string): string;
begin
  Result := Format(SF_PARAMETRO_VA_CON_FMT, [Parametro, Modos]);
end;

function TConQuienVa120.LoEnviadoVaCon(const Enviado: string; const Comando: string): string;
begin
  Result := Format(SF_LO_ENVIADO_VA_CON_FMT, [Enviado, Comando]);
end;

function TConQuienVa120.Estilo(const Clase: string): string;
begin
  Result := Format(SF_DSGN_PISTA_ESTILO_FMT, [Clase]);
end;

procedure TConQuienVa120.Mide;
var
  R: string;
begin
  // lo que dice el servidor, por sus formatos del catalogo (texto NUESTRO: Lsp.Texts), no copiado en ingles
  // '" is what the ': la pista, con cualquier valor
  var Pista2 := TrozoDeFormato(SF_DSGN_EN_EL_OTRO_MARCO_FMT, 1);
  // ' Did you mean ': la parecida, con cualquiera
  var Quizas2 := TrozoDeFormato(SF_DESIGNER_QUIZAS_FMT, 0);
  Arranca([], 240);
  // la pista pregunta a la tabla del OTRO marco sin esperar: tienen que estar
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Check(Format('V0 la tabla %s esta lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  var Pf := Fmx('UF');
  var Pv := Vcl('UV');
  R := Plano(Llama('delphi_designer', ['path', Pf, 'maxdepth', 3]));
  Check('V1 sin command, con path y maxdepth: DSGN-047 y "goes with: tree"', Es(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT) and
    R.Contains(LoEnviadoVaCon('path, maxdepth', 'tree')), Copy(R, 1, 400));
  R := Plano(Llama('delphi_designer', ['path', Pv, 'command', 'to-text', 'out', Jaula]));
  Check('V2 to-text con path y out: lo enviado va con preview', Es(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT) and
    R.Contains(LoEnviadoVaCon('path, out', 'preview')), Copy(R, 1, 400));
  var Pu := Jaula + '\UF.pas';
  R := Plano(Llama('delphi_edit', ['path', Pu, 'old', '  FormF: TFormF;', 'new', '  FormF: TFormF;', 'code',
    'procedure X;'#13#10'begin'#13#10'end;']));
  Check('V3 delphi_edit old/new con code: "code" va con los dos insert', Es(R, SR_EDIT_NO_VA_CON_MODO_FMT) and
    R.Contains(VaCon('code', 'insert=rutina-global, insert=metodo')), Copy(R, 1, 400));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Label1', 'prop', 'Alignment', 'value',
    'taRightJustify']));
  Check('V4 Alignment en un TLabel FMX: la del TLabel de la VCL, sin parecida', Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and
    R.Contains(Pista('Alignment', 'VCL', 'TLabel', 'FMX')) and not R.Contains(Quizas2), Copy(R, 1, 700));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Edit1', 'prop', 'Font.Color', 'value',
    '-65536']));
  Check('V5 Font.Color en un TEdit FMX: la del TEdit de la VCL, y no Hint.Color', Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and
    R.Contains(Pista('Font.Color', 'VCL', 'TEdit', 'FMX')) and not R.Contains('Hint.Color'), Copy(R, 1, 700));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'insert', 'classname', 'TButton', 'component', 'Btn1', 'props',
    'Caption=Guardar;Width=120']));
  Check('V6 insert de un TButton FMX con Caption: la del TButton de la VCL, y no Action',
    Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and R.Contains(Pista('Caption', 'VCL', 'TButton', 'FMX')) and
    not R.Contains(Quizas2) and not TalCual(Pf).Contains('Btn1'), Copy(R, 1, 700));
  R := Plano(Llama('delphi_designer', ['path', Pv, 'command', 'set', 'component', 'Label1', 'prop', 'Position.X', 'value',
    '35']));
  Check('V7 Position.X en un TLabel VCL: la del TLabel de FMX', Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and
    R.Contains(Pista('Position.X', 'FMX', 'TLabel', 'VCL')), Copy(R, 1, 700));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Layout1', 'prop', 'AlignTo', 'value',
    'Edit1']));
  Check('V8 control: AlignTo en un TLayout FMX sigue diciendo "Did you mean Align?", sin pista',
    Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and R.Contains(Quizas('Align')) and not R.Contains(Pista2), Copy(R, 1, 700));
  R := Plano(Llama('delphi_designer', ['path', Pv, 'command', 'set', 'component', 'Label1', 'prop', 'NoExisteEnNinguno120',
    'value', '1']));
  Check('V9 control: lo que no existe en ningun marco, ni pista ni parecida', Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and
    not R.Contains(Pista2) and not R.Contains(Quizas2), Copy(R, 1, 700));
  var P10 := Fmx('UF10', '    Alignment = taRightJustify'#13#10'    TextSettings.Font.Color = clNavy'#13#10);
  R := Plano(Llama('delphi_designer', ['path', P10, 'command', 'lint'], 240));
  Check('V10 lint de un FMX a mano: Alignment (TLabel de la VCL) y el Color del TFont de la VCL',
    R.Contains(Pista('Alignment', 'VCL', 'TLabel', 'FMX')) and R.Contains(Pista('Color', 'VCL', 'TFont', 'FMX')),
    Copy(R, 1, 1200));
  R := Plano(Llama('delphi_designer', ['path', Pv, 'command', 'set', 'component', 'Label1', 'prop', 'Hent.Color', 'value',
    'clRed']));
  Check('V11 Hent.Color en un TLabel VCL: ni "Did you mean Hint.Color?" (Hint es una cadena)',
    Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and not R.Contains('Hint.Color'), Copy(R, 1, 700));
  R := Plano(Llama('delphi_designer', ['path', Pv, 'command', 'set', 'component', 'Label1', 'prop', 'Fant.Size', 'value',
    '12']));
  Check('V12 control: Fant.Size sigue proponiendo Font.Size, que existe', Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and
    R.Contains(Quizas('Font.Size')), Copy(R, 1, 700));
  var Pt := Jaula + '\t.txt';
  EscribeCrudo(Pt, 'a'#13#10);
  R := Plano(Llama('delphi_textedit', ['path', Pt, 'old', 'a', 'new', 'b', 'content', 'x']));
  Check('V13 la misma regla en otra tool: "content" va con create=true (el modo como se pide). ROJO contra cd54dce4',
    Es(R, SR_EDIT_NO_VA_CON_MODO_FMT) and R.Contains(VaCon('content', 'create=true')), Copy(R, 1, 400));
  R := Plano(Llama('delphi_edit', ['path', Pu, 'old', '  FormF: TFormF;', 'new', '  FormF: TFormF;', 'confirm', True]));
  Check('V14 su gemela en delphi_edit: "confirm" va con restore=true. ROJO contra cd54dce4',
    Es(R, SR_EDIT_NO_VA_CON_MODO_FMT) and R.Contains(VaCon('confirm', 'restore=true')), Copy(R, 1, 400));
  // D8 de la 1.29.3 (Hermes, 16-nov): StyleLookup en un objeto FMX sin estilo (TRectangle, TLayout). El DSGN-087 era correcto
  // pero no decia como seguir, y Hermes probo StyleName: se escribe y no aplica ninguna pieza (tres ventanas grises con borde
  // negro). Ahora el juez (JuzgaRuta, de set, insert y el lint) lo dice, por la cadena de ancestros (TStyledControl), y la
  // parecida no ofrece StyleName
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Layout1', 'prop', 'StyleLookup', 'value',
    'franjaventana']));
  Check('V15 set StyleLookup en un TLayout: DSGN-087 con la pista de como seguir, sin "Did you mean StyleName?" (ROJO: ' +
      'DSGN-087 a secas)', Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and R.Contains(Estilo('TLayout')) and
    not R.Contains(Quizas2) and not TalCual(Pf).Contains('StyleLookup = ''franjaventana'''), Copy(R, 1, 900));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'insert', 'classname', 'TRectangle', 'component', 'Franja1',
    'props', 'StyleLookup=franjaventana;Height=3']));
  Check('V16 insert de un TRectangle con StyleLookup: la misma pista, y no se inserta',
    Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and R.Contains(Estilo('TRectangle')) and not TalCual(Pf).Contains('Franja1'),
    Copy(R, 1, 900));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Edit1', 'prop', 'StyleLookup', 'value',
    'editstyle']));
  Check('V17 control: en un TEdit (con estilo) StyleLookup se escribe como siempre, sin pista',
    not Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and not R.Contains(Estilo('TEdit')) and
    TalCual(Pf).Contains('StyleLookup = ''editstyle'''), Copy(R, 1, 900));
  var P18 := Fmx('UF18');
  var T18 := TalCual(P18);
  T18 := Copy(T18, 1, T18.TrimRight.LastIndexOf('end')) +
    '  object Rect1: TRectangle'#13#10'    Position.X = 10.000000000000000000'#13#10'    Position.Y = ' +
        '120.000000000000000000'#13#10'    StyleLookup = ''franjaventana'''#13#10'  end'#13#10'end'#13#10;
  EscribeCrudo(P18, 'ï»¿' + AUtf8(T18));
  R := Plano(Llama('delphi_designer', ['path', P18, 'command', 'lint'], 240));
  Check('V18 lint de un FMX a mano con un TRectangle con StyleLookup: la pista en su aviso', R.Contains(Estilo('TRectangle')),
    Copy(R, 1, 1200));
  R := Plano(Llama('delphi_designer', ['path', Pv, 'command', 'set', 'component', 'Label1', 'prop', 'StyleLookup', 'value',
    'x']));
  Check('V19 control: en la VCL no hay StyleLookup y no sale esta pista (si la del otro marco)',
    Es(R, SR_DESIGNER_SET_INVALIDO_FMT) and not R.Contains(Estilo('TLabel')) and R.Contains(Pista2), Copy(R, 1, 900));
  // D12 de la 1.29.3 (opencode, 17-nov): una entrada de edits con UNA linea y su salto y "new" vacio, para quitarla: EDIT-013
  // decia "mandala tal cual" y un new vacio solo la deja en blanco. Ahora dice delete=true. Ninguna bateria miraba EDIT-013
  var Quitar := SF_PATCH_BLOCK_SHORT_QUITAR;
  EscribeCrudo(Pt, 'uno'#13#10'dos'#13#10'tres'#13#10);
  R := Plano(Llama('delphi_textedit', ['path', Pt, 'edits', Lista([Obj(['old', 'dos'#13#10, 'new', ''])])]));
  Check('V20 edits con una linea + su salto y new vacio: EDIT-013 dice como QUITARLA (delete=true), y nada cambia ' +
      '(ROJO: solo "mandala tal cual")', R.Contains(SR_PATCH_BLOCK_SHORT) and R.Contains(Quitar) and
    (Crudo(Pt) = 'uno'#13#10'dos'#13#10'tres'#13#10), Copy(R, 1, 500));
  R := Plano(Llama('delphi_textedit', ['path', Pt, 'edits', Lista([Obj(['old', 'dos'#13#10, 'new', 'DOS'])])]));
  // desde la 1.30 una linea copiada con su salto ES esa linea cuando hay algo que hacer con ella (un new de verdad, o delete):
  // se escribe, sin EDIT-013 (Lsp.Patch.AnclaDeUnaLineaConSalto; la sesion de Opus en la VM)
  Check('V21 control: con un new de verdad, la linea con su salto es esa linea: se escribe, sin EDIT-013 (1.30)',
    not R.Contains(SR_PATCH_BLOCK_SHORT) and (Crudo(Pt) = 'uno'#13#10'DOS'#13#10'tres'#13#10),
    Dice([Copy(R, 1, 500), Crudo(Pt)]));
  EscribeCrudo(Pt, 'uno'#13#10'dos'#13#10'tres'#13#10);
  // revisor del paisaje de la 1.29.3: la pista se SIGUE y quita la linea. Seguirla al pie de la letra devolvia la misma
  // negativa, en edits y en la llamada suelta (que ademas cambiaba delete por un new vacio): medido
  R := Plano(Llama('delphi_textedit', ['path', Pt, 'edits', Lista([Obj(['old', 'dos'#13#10, 'delete', True])])]));
  Check('V22 la pista de V20 al pie de la letra (edits, mismo old y delete=true): quita la linea (ROJO sin el arreglo: ' +
      'la misma EDIT-013)', Crudo(Pt) = 'uno'#13#10'tres'#13#10, Dice([Copy(R, 1, 400), Crudo(Pt)]));
  EscribeCrudo(Pt, 'uno'#13#10'dos'#13#10'tres'#13#10);
  R := Plano(Llama('delphi_textedit', ['path', Pt, 'old', 'dos'#10, 'delete', True]));
  Check('V23 ...y en la llamada suelta, con un LF solo (ROJO sin el arreglo)', Crudo(Pt) = 'uno'#13#10'tres'#13#10,
    Dice([Copy(R, 1, 400), Crudo(Pt)]));
  EscribeCrudo(Pt, 'uno'#13#10'dos'#13#10'tres'#13#10'cuatro'#13#10);
  R := Plano(Llama('delphi_textedit', ['path', Pt, 'old', 'dos'#13#10'tres'#13#10, 'delete', True]));
  Check('V24 control: un bloque de dos lineas con delete en la llamada suelta se va entero, como antes',
    Crudo(Pt) = 'uno'#13#10'cuatro'#13#10, Dice([Copy(R, 1, 400), Crudo(Pt)]));
end;

initialization
  Apunta('con_quien_va_120', 'con quien va un parametro y la propiedad de la otra plataforma 120 (DSGN-047, DSGN-087)',
    TConQuienVa120);

end.
