unit Bat.DesignerAplana132;

{ 1.32.0 (P5 del cierre): delphi_designer flatten - una form heredada pasa a ser una form sin ancestro.

  Un informe de campo (3-dic-2026): para quitar y rehacer lo que una form hereda, un agente la aplano a mano
  (inherited -> object con lo efectivo, y la clase madre en el .pas), porque el disenador niega lo heredado (DSGN-084).
  flatten lo hace con los jueces de siempre: el form lo escribe el escritor del IDE cargado con toda su cadena (plano:
  todo object, lo efectivo); lo que ese escritor no aplica (los eventos, sin codigo en el ayudante) lo coloca el
  servidor en el orden de su escritor (ORDER= de cada componente, protocolo 19); la clase pasa a descender de la base
  de la form mas alta de la cadena (la cadena, por el motor) y declara los componentes que heredaba, con sus unidades
  en el uses. Un manejador que solo tiene un ancestro se perderia: se niega y se dice cual.

    F1 un manejador del ancestro que la hija no declara: la negativa lo nombra y nada se escribe (ROJO contra la
       1.31: flatten no existe)
    F2 con el manejador declarado en la hija: el form plano - object, sin inherited, lo heredado con lo efectivo
       (Button1.Left de la hija, Edit1.Text del padre) y los eventos de las dos (OnClick del padre y el de la hija),
       cada uno en su sitio del orden del escritor (ROJO)
    F3 la unidad: la clase desciende de TForm, declara Panel1, Button1 y Edit1, y Vcl.ExtCtrls entra en el uses
       (el TPanel solo lo usaba el padre) (ROJO)
    F4 el form plano lo carga el lector del IDE y casa con su clase: lint CLEAN y check-binding sin avisos
    F5 el proyecto compila (dcc es el juez del .pas)
    F6 una form que no hereda: la negativa (nada que aplanar), nada escrito
    F7 (guarda, regla 7) el padre sigue igual: flatten no toca los ficheros de la cadena
    F9 las interfaces de la clase que se quita, dichas en notCarried (V31 de la 1.41)

  De tests\python\test_designer_aplana_132.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PADRE_PAS = '''
    unit UPadre;

    interface

    uses
      Winapi.Windows, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls,
      Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

    type
      TFPadre = class(TForm)
        Panel1: TPanel;
        Button1: TButton;
        Edit1: TEdit;
        procedure Button1Click(Sender: TObject);
      private
      public
        procedure Saluda; virtual;
      end;

    var
      FPadre: TFPadre;

    implementation

    {$R *.dfm}

    procedure TFPadre.Button1Click(Sender: TObject);
    begin
      Edit1.Text := 'padre';
    end;

    procedure TFPadre.Saluda;
    begin
    end;

    end.

    ''';
  PADRE_DFM = '''
    object FPadre: TFPadre
      Left = 150
      Top = 90
      Caption = 'Padre'
      ClientHeight = 300
      ClientWidth = 400
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      TextHeight = 15
      object Panel1: TPanel
        Left = 8
        Top = 8
        Width = 300
        Height = 80
        TabOrder = 0
        object Button1: TButton
          Left = 8
          Top = 8
          Width = 75
          Height = 25
          Caption = 'Uno'
          TabOrder = 0
          OnClick = Button1Click
        end
      end
      object Edit1: TEdit
        Left = 8
        Top = 100
        Width = 121
        Height = 23
        TabOrder = 1
        Text = 'Edit1'
      end
    end

    ''';
  HIJA_DFM = '''
    inherited FHija: TFHija
      Left = 300
      Caption = 'Hija'
      TextHeight = 15
      inherited Panel1: TPanel
        inherited Button1: TButton
          Left = 100
        end
      end
      object Label1: TLabel
        Left = 8
        Top = 140
        Width = 34
        Height = 15
        Caption = 'Label1'
        OnClick = Label1Click
      end
    end

    ''';

type
  TDesignerAplana132 = class(TPrueba)
  strict private
    L: TArray<string>;
    P: string;
    procedure Guarda(const Nombre: string; const ElTexto: string);
    function HijaPas(ConManejador: Boolean): string;
    function BytesDe(const Fs: TArray<string>): TArray<string>;
    function Bloque(const Nombre: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerAplana132.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

procedure TDesignerAplana132.Guarda(const Nombre: string; const ElTexto: string);
begin
  // como los guarda el IDE: UTF-8 con BOM y CRLF
  EscribeCrudo(P + '\' + Nombre, #$EF#$BB#$BF + AUtf8(Crlf(ElTexto)));
end;

function TDesignerAplana132.HijaPas(ConManejador: Boolean): string;
begin
  var Decl := IfThen(ConManejador, '    procedure Button1Click(Sender: TObject);'#10, '');
  var Cuerpo := IfThen(ConManejador, '''
    procedure TFHija.Button1Click(Sender: TObject);
    begin
      Edit1.Text := 'hija';
    end;


    ''', '');
  Result := Format('unit UHija;'#10#10'interface'#10#10'uses'#10'  Winapi.Windows, System.SysUtils, System.Classes, ' +
      'Vcl.Graphics, Vcl.Controls,'#10'  Vcl.Forms, Vcl.StdCtrls, UPadre;'#10#10'type'#10'  TFHija = ' +
      'class(TFPadre)'#10'    Label1: TLabel;'#10'%s    procedure Label1Click(Sender: TObject);'#10'  private'#10'  ' +
      'public'#10'  end;'#10#10'var'#10'  FHija: TFHija;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'%sprocedure ' +
      'TFHija.Label1Click(Sender: TObject);'#10'begin'#10'  Caption := ''x'';'#10'end;'#10#10'end.'#10, [Decl, Cuerpo]);
end;

function TDesignerAplana132.BytesDe(const Fs: TArray<string>): TArray<string>;
begin
  Result := Cada(Fs, function(F: string): string
begin
  Result := Crudo(F);
end);
end;

function TDesignerAplana132.Bloque(const Nombre: string): TArray<string>;
begin
  var I := IndiceDe(L, function(const LLeido: string): Boolean
begin
  Result := LLeido.StartsWith(Format('object %s:', [Nombre]));
end);
  if I < 0 then
    Exit(nil);
  var J := I + 1;
  while (J < Length(L)) and not ((L[J] = 'end') or L[J].StartsWith('object ')) do
    Inc(J);
  Result := Tajada(L, I + 1, J);
end;

procedure TDesignerAplana132.Mide;
begin
  Arranca([], 300);
  P := Jaula + '\p';
  // la variable de la form: add-unit pone su Application.CreateForm en el .dpr
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'P5', 'dir', P], 120);
  Check('fixture: el proyecto P5', not Fallo(R), Copy(R, 1, 200));
  var Dproj := P + '\P5.dproj';
  Guarda('UPadre.pas', PADRE_PAS);
  Guarda('UPadre.dfm', PADRE_DFM);
  Guarda('UHija.pas', HijaPas(False));
  Guarda('UHija.dfm', HIJA_DFM);
  for var U in ['UPadre.pas', 'UHija.pas'] do
  begin
    R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', P + '\' + U], 120);
    Check(Format('fixture: %s en el proyecto', [U]), not Fallo(R), Copy(R, 1, 200));
  end;
  var Hdfm := P + '\UHija.dfm';
  var Hpas := P + '\UHija.pas';
  var Pdfm := P + '\UPadre.dfm';
  var Ppas := P + '\UPadre.pas';
  var PadreAntes := BytesDe([Pdfm, Ppas]);
  // F1
  var Antes := BytesDe([Hdfm, Hpas]);
  R := Llama('delphi_designer', ['command', 'flatten', 'path', Hdfm], 300);
  Check('F1 un manejador que solo tiene el ancestro: la negativa lo nombra y nada se escribe (ROJO contra la 1.31)',
    Abre(R, SR_DESIGNER_APLANA_MANEJADORES_FMT) and R.Contains('Button1Click') and R.Contains('TFPadre') and
    Iguales(BytesDe([Hdfm, Hpas]), Antes), Copy(R, 1, 400));
  // F2
  Guarda('UHija.pas', HijaPas(True));
  R := Llama('delphi_designer', ['command', 'flatten', 'path', Hdfm], 300);
  var Dfm := TalCual(Hdfm);
  L := Cada(Lineas(Dfm), function(LLeido: string): string
begin
  Result := LLeido.Trim;
end);
  var B1 := Bloque('Button1');
  var E1 := Bloque('Edit1');
  var L1 := Bloque('Label1');
  var Corte := 1;
  while (Corte < Length(L)) and not L[Corte].StartsWith('object ') do
    Inc(Corte);
  var Raiz := Tajada(L, 1, Corte);
  Check('F2 el form plano: object, sin inherited, lo heredado con lo efectivo (la raiz: el Left de la hija y el Top del ' +
      'padre, de la cadena; B5 del revisor) y los eventos de las dos en su sitio (ROJO)', not Fallo(R) and
    (L[0] = 'object FHija: TFHija') and not Alguno(L, function(const LLeido: string): Boolean
begin
  Result := LLeido.StartsWith('inherited ');
end) and MatchStr('Left = 300', Raiz) and MatchStr('Top = 90', Raiz) and MatchStr('Caption = ''Hija''', L) and
  MatchStr('Left = 100', B1) and MatchStr('Caption = ''Uno''', B1) and MatchStr('OnClick = Button1Click', B1) and
  (IndexStr('TabOrder = 0', B1) < IndexStr('OnClick = Button1Click', B1)) and MatchStr('Text = ''Edit1''', E1) and
  MatchStr('OnClick = Label1Click', L1), Dice([Copy(R, 1, 500), Dfm]));
  // F3
  var Pas := TalCual(Hpas);
  var Jf := TJson.De(R);
  // lo que el padre declara ademas (Saluda) se queda atras, y la nota lo explica (el cliente Haiku de la 1.32.0 buscaba la
  // lista que la nota nombraba vacia)
  Check('F3 la unidad: desciende de TForm, declara lo heredado y Vcl.ExtCtrls entra en el uses; la respuesta los nombra ' +
      'sin la sangria de la unidad (ROJO)', Iguales(Jf['fieldsAdded'].Textos,
    ['Panel1: TPanel;', 'Button1: TButton;', 'Edit1: TEdit;']) and Iguales(Jf['notCarried'].Textos, ['TFPadre.Saluda']) and
    Jf['note'].Trae('notCarried:') and Pas.Contains('TFHija = class(TForm)') and Pas.Contains('Panel1: TPanel;') and
    Pas.Contains('Button1: TButton;') and Pas.Contains('Edit1: TEdit;') and
    (Pas.Split(['implementation'])[0]).Contains('Vcl.ExtCtrls') and Pas.Contains('Label1: TLabel;') and
    Pas.Contains('procedure Button1Click(Sender: TObject);'), Dice([Copy(R, 1, 400), Pas]));
  // F4
  var Rl := Llama('delphi_designer', ['command', 'lint', 'path', Hdfm], 300);
  var Rb := Llama('delphi_designer', ['command', 'check-binding', 'path', Hdfm], 120);
  // (sobre el form YA plano: el de antes tambien carga y casa, y pasaria por casualidad)
  var Plano := Iguales(Copy(Cada(Lineas(TalCual(Hdfm)), function(LLeido: string): string
begin
  Result := LLeido.Trim;
end), 0, 1), ['object FHija: TFHija']);
  Check('F4 el lector del IDE carga el form plano y casa con su clase: lint CLEAN y check-binding sin avisos', Plano and
    Es(Rl, SN_DESIGNER_LINT_OK_FMT) and not Fallo(Rb) and TJson.De(Rb)['clean'].Si, Dice([Copy(Rl, 1, 400), Copy(Rb, 1, 400)]));
  // F5
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win32', 'config', 'Debug'], 600);
  var J := TJson.De(R);
  // success, no ok: ok es de la llamada y viene true con el build fallido (pasaba por casualidad: la prueba en vivo dio E2003
  // de un FPadre que el fixture no declaraba)
  Check('F5 el proyecto compila con la unidad aplanada (dcc la juzga)', Plano and
    TalCual(Hpas).Contains('TFHija = class(TForm)') and J['success'].Si, Copy(R, 1, 600));
  // F6
  Antes := BytesDe([Pdfm, Ppas]);
  R := Llama('delphi_designer', ['command', 'flatten', 'path', Pdfm], 300);
  Check('F6 una form que no hereda: la negativa, nada escrito', Abre(R, SR_DESIGNER_APLANA_NO_HEREDA_FMT) and
    Iguales(BytesDe([Pdfm, Ppas]), Antes), Copy(R, 1, 300));
  // F7
  Check('F7 (guarda) el padre sigue igual: flatten no toca la cadena', Iguales(BytesDe([Pdfm, Ppas]), PadreAntes));
  // F8: otra hija, con su manejador y un override de un virtual del padre (fuera del build de F5)
  Guarda('UHija2.pas', '''
    unit UHija2;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, UPadre;

    type
      TFHija2 = class(TFPadre)
        procedure Button1Click(Sender: TObject);
      public
        procedure Saluda; override;
      end;

    implementation

    {$R *.dfm}

    procedure TFHija2.Button1Click(Sender: TObject);
    begin
    end;

    procedure TFHija2.Saluda;
    begin
    end;

    end.

    ''');
  Guarda('UHija2.dfm', '''
    inherited FHija2: TFHija2
      Caption = 'Hija2'
      TextHeight = 15
    end

    ''');
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', P + '\UHija2.pas'], 120);
  R := Llama('delphi_designer', ['command', 'flatten', 'path', P + '\UHija2.dfm'], 300);
  var Nc := TJson.De(R)['notCarried'];
  Check('F8 un override de un virtual del padre: notCarried lo dice, el compilador lo pedira (B7 del revisor) (ROJO)',
    not Fallo(R) and Alguno(Nc.Textos, function(const XLeido: string): Boolean
begin
  Result := XLeido.StartsWith('TFPadre.Saluda (TFHija2 overrides it');
end), Dice([Copy(R, 1, 500), Nc.Txt]));
  // F9 (V31 de la 1.41, informe de campo): las interfaces de la clase que se quita; compila igual, y Supports falla al
  // ejecutar. La que la hija nombra en su lista sigue con ella
  Guarda('UPadre3.pas', '''
    unit UPadre3;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms;

    type
      IUno = interface
      end;

      IDos = interface
      end;

      ICon<T, U> = interface
      end;

      TFPadre3 = class(TForm, IUno, UPadre3.IDos, ICon<Integer, string>)
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  Guarda('UPadre3.dfm', '''
    object FPadre3: TFPadre3
      Caption = 'Padre3'
      TextHeight = 15
    end

    ''');
  Guarda('UHija3.pas', '''
    unit UHija3;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, UPadre3;

    type
      TFHija3 = class(TFPadre3, IUno)
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  Guarda('UHija3.dfm', '''
    inherited FHija3: TFHija3
      Caption = 'Hija3'
      TextHeight = 15
    end

    ''');
  for var U in ['UPadre3.pas', 'UHija3.pas'] do
    Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', P + '\' + U], 120);
  R := Llama('delphi_designer', ['command', 'flatten', 'path', P + '\UHija3.dfm'], 300);
  var Dichas := '';
  for var X in TJson.De(R)['notCarried'].Textos do
    Dichas := Dichas + Copy(X, 1, Pos(' (', X) - 1) + (if X.Contains('Supports') then '|' else '?');
  Check('F9 las interfaces de la clase que se quita: notCarried las nombra, menos la que la hija lleva en su lista (ROJO con la 1.40.0)',
    not Fallo(R) and (Dichas = 'TFPadre3: interface UPadre3.IDos|TFPadre3: interface ICon|'), Dice([Copy(R, 1, 500), Dichas]));
end;

initialization
  Apunta('designer_aplana_132', '1.32.0: delphi_designer flatten', TDesignerAplana132);

end.
