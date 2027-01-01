unit Bat.TaborderHeredado1182;

{ Punto 7 de la 1.18.2 (SiguienteTabOrder no cuenta los heredados): designer
  insert (y set parent=) ponia TabOrder = el siguiente de los hijos que ESTAN en
  el .dfm. En una form heredada los del ancestro no estan en el fichero: un
  TButton nuevo en un panel heredado con dos botones salia con TabOrder = 0, y al
  cargarlo el IDE lo pone el PRIMERO del tabulador y reescribe los del ancestro.
  Ahora el TabOrder lo da el juez - el escritor del IDE cargando la propuesta,
  con los ancestros -: el ultimo, como al soltar uno en el disenador.

    T1 insert de un TButton en el panel heredado: TabOrder = 2 (ROJO en
       produccion: 0)
    T2 control: en una form sin herencia, insert en un panel con un boton:
       TabOrder = 1

  Y en FMX (D1 del revisor de cierre, MEDIDO: el centinela "al final" 32767
  que se le daba al juez lo colocaba la VCL la ultima, pero el TabList de FMX
  rellena hasta ese indice y su escritor lo guarda tal cual): ahora el juez ve
  el bloque SIN TabOrder y el IDE le da el suyo.
    F1 insert en la raiz FMX (Button1 0, Panel1 1): TabOrder = 2 (ROJO en
       produccion: 32767)
    F2 un segundo insert: 3 (ROJO en produccion: 32768, fuera de TTabOrder)
    F3 insert de un TEdit en el TPanel: su escritor no le da TabOrder (no esta
       en el TabList de la form); queda la cuenta propia, 1 (ROJO: 32767)
    F4 set parent= de Button8 al panel: tabOrder 2 en la respuesta y en el
       fichero (ROJO: 32767)
    F5 insert con props TabOrder=0: se respeta y no dice previous 32767 (D2)
    F6 ningun 32767 ni nada mayor en el fichero

  De tests\python\test_taborder_heredado_1182.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

type
  TTaborderHeredado1182 = class(TPrueba)
  strict private
    UF: string;
    function Taborder(const Path: string; const Nombre: string): Integer;
    function Ins(const Args: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TTaborderHeredado1182.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TTaborderHeredado1182.Taborder(const Path: string; const Nombre: string): Integer;
begin
  var T := TextoUtf8(Path);
  var M := TRegEx.Match(T, 'object ' + Nombre + ': \w+\r?\n((?:\s+\w[^\n]*\n)*?)\s*end');
  if not M.Success then
    Exit(-1); // no lo lleva
  var N := TRegEx.Match(M.Groups[1].Value, 'TabOrder = (\d+)');
  if N.Success then
    Result := StrToInt(N.Groups[1].Value)
  else
    Result := -1;
end;

function TTaborderHeredado1182.Ins(const Args: array of const): string;
begin
  Result := Llama('delphi_designer', Une(['command', 'insert', 'path', UF], Args), 240);
end;

procedure TTaborderHeredado1182.Mide;
begin
  var Uses_ := '  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;'#13#10;
  EscribeCrudo(Jaula + '\UBase.dfm', 'object FormBase: TFormBase'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ' +
      '''Base'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Panel1: TPanel'#13#10'    Left = ' +
      '8'#13#10'    Top = 8'#13#10'    Width = 200'#13#10'    Height = 150'#13#10'    TabOrder = 0'#13#10'    object ' +
      'Button1: TButton'#13#10'      Left = 8'#13#10'      Top = 8'#13#10'      TabOrder = 0'#13#10'    end'#13#10'    ' +
      'object Button2: TButton'#13#10'      Left = 8'#13#10'      Top = 40'#13#10'      TabOrder = 1'#13#10'    ' +
      'end'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UBase.pas', 'unit UBase;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10 + Uses_ +
    #13#10'type'#13#10'  TFormBase = class(TForm)'#13#10'    Panel1: TPanel;'#13#10'    Button1: TButton;'#13#10'    ' +
        'Button2: TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var Hija := Jaula + '\UHija.dfm';
  EscribeCrudo(Hija, 'inherited FormHija: TFormHija'#13#10'  Caption = ''Hija'''#13#10'  inherited Panel1: ' +
      'TPanel'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UHija.pas', 'unit UHija;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10 +
    Uses_.Replace(';'#13#10, ', UBase;'#13#10) + #13#10'type'#13#10'  TFormHija = class(TFormBase)'#13#10'  ' +
        'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var Sola := Jaula + '\USola.dfm';
  EscribeCrudo(Sola, 'object FormSola: TFormSola'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Sola'''#13#10' ' +
      ' ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Panel1: TPanel'#13#10'    Left = 8'#13#10'    Top ' +
      '= 8'#13#10'    Width = 200'#13#10'    Height = 150'#13#10'    TabOrder = 0'#13#10'    object Button1: ' +
      'TButton'#13#10'      Left = 8'#13#10'      Top = 8'#13#10'      TabOrder = 0'#13#10'    end'#13#10'  ' +
      'end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\USola.pas', 'unit USola;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10 + Uses_ +
    #13#10'type'#13#10'  TFormSola = class(TForm)'#13#10'    Panel1: TPanel;'#13#10'    Button1: TButton;'#13#10'  ' +
        'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  UF := Jaula + '\UF.fmx';
  EscribeCrudo(UF, 'object FormF: TFormF'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ClientHeight = 200'#13#10'  ' +
      'ClientWidth = 300'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  FormFactor.Devices = ' +
      '[Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'  object Button1: TButton'#13#10'    Position.X = ' +
      '8.000000000000000000'#13#10'    Position.Y = 8.000000000000000000'#13#10'    TabOrder = 0'#13#10'  end'#13#10'  ' +
      'object Panel1: TPanel'#13#10'    Position.X = 8.000000000000000000'#13#10'    Position.Y = ' +
      '40.000000000000000000'#13#10'    TabOrder = 1'#13#10'    object Edit1: TEdit'#13#10'      ' +
      'Touch.InteractiveGestures = [LongTap, DoubleTap]'#13#10'      TabOrder = 0'#13#10'    end'#13#10'  ' +
      'end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UF.pas', 'unit UF;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, ' +
      'FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls, FMX.Edit;'#13#10#13#10'type'#13#10'  TFormF = ' +
      'class(TForm)'#13#10'    Button1: TButton;'#13#10'    Panel1: TPanel;'#13#10'    Edit1: TEdit;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.fmx}'#13#10#13#10'end.'#13#10);
  Arranca([], 300);
  var R := Llama('delphi_designer', ['command', 'insert', 'path', Hija, 'classname', 'TButton', 'component', 'Button3',
    'parent', 'Panel1'], 240);
  Check('T1 insert en un panel HEREDADO con dos botones: TabOrder = 2 (el ultimo, con los del ancestro)', not Fallo(R) and
    (Taborder(Hija, 'Button3') = 2), Dice([Copy(R, 1, 300), Taborder(Hija, 'Button3')]));
  R := Llama('delphi_designer', ['command', 'insert', 'path', Sola, 'classname', 'TButton', 'component', 'Button2', 'parent',
    'Panel1'], 240);
  Check('T2 control: sin herencia, en un panel con un boton: TabOrder = 1', not Fallo(R) and (Taborder(Sola, 'Button2') = 1),
    Dice([Copy(R, 1, 300), Taborder(Sola, 'Button2')]));
  R := Ins(['classname', 'TButton', 'component', 'Button9']);
  Check('F1 FMX: insert en la raiz (Button1 0, Panel1 1): TabOrder = 2, no 32767', not Fallo(R) and
    (Taborder(UF, 'Button9') = 2), Dice([Copy(R, 1, 300), Taborder(UF, 'Button9')]));
  R := Ins(['classname', 'TButton', 'component', 'Button8']);
  Check('F2 FMX: un segundo insert: 3, no 32768 (fuera de TTabOrder)', not Fallo(R) and (Taborder(UF, 'Button8') = 3),
    Dice([Copy(R, 1, 300), Taborder(UF, 'Button8')]));
  R := Ins(['classname', 'TEdit', 'component', 'Edit9', 'parent', 'Panel1']);
  Check('F3 FMX: un TEdit en el panel (su escritor no le da TabOrder): la cuenta propia, 1', not Fallo(R) and
    (Taborder(UF, 'Edit9') = 1), Dice([Copy(R, 1, 300), Taborder(UF, 'Edit9')]));
  R := Llama('delphi_designer', ['command', 'set', 'path', UF, 'component', 'Button8', 'parent', 'Panel1'], 240);
  Check('F4 FMX: set parent= de Button8 al panel: tabOrder 2 en la respuesta y en el fichero', not Fallo(R) and
    R.Contains('"tabOrder":2') and (Taborder(UF, 'Button8') = 2), Dice([Copy(R, 1, 300), Taborder(UF, 'Button8')]));
  R := Ins(['classname', 'TButton', 'component', 'Button7', 'props', 'TabOrder=0']);
  Check('F5 FMX: insert con props TabOrder=0: se respeta y no dice previous 32767 (D2)', not Fallo(R) and
    (Taborder(UF, 'Button7') = 0) and not R.Contains('32767'), Dice([Copy(R, 1, 400), Taborder(UF, 'Button7')]));
  var Valores := Cada(Todas(TextoUtf8(UF), 'TabOrder = (\d+)'), function(X: string): string
begin
  Result := IntToStr(StrToInt(X));
end);
  Check('F6 FMX: ningun TabOrder de 32767 o mas en el fichero', (Valores <> nil) and (StrToInt(Valores[High(Valores)]) < 32767),
    Junta(Valores));
end;

initialization
  Apunta('taborder_heredado_1182', 'designer: el TabOrder de lo nuevo cuenta los heredados 1182 (punto 7)',
    TTaborderHeredado1182);

end.
