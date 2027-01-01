unit Bat.RenderAncestro124;

{ V120 de la 1.24: el renderizador busca ancestros y frames por la clase raiz de
  los forms de la carpeta, y con dos forms de la misma clase cargaba el primero
  listado. Es lo que deja copiar un form en el Explorador: "UBase - copia.dfm" lleva
  TFormBase y se lista antes que UBase.dfm. Medido contra la 1.23.1: el preview
  dibujaba la copia mientras el exe enlazaba UBase.

  La copia y el original se distinguen por DONDE ponen su control (componentRect):

    A1 un ancestro en dos forms: se lee el que dice el uses (ROJO en la 1.23.1)
    A2 un frame inline en dos forms: lo mismo (ROJO en la 1.23.1)
    A3 ...y un uses que no nombra a ninguno: se lee uno y RENDER-025 dice cual
    A4 control: sin copia, sin aviso
    A5 control: la copia pedida por su nombre sigue siendo ella

  De tests\python\test_render_ancestro_124.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, FormRender.Textos;

{$TEXTBLOCK LF}

const
  MARCO_PAS = '''
    unit UMarco;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls;

    type
      TMarco = class(TFrame)
        LabelM: TLabel;
      end;

    implementation

    {$R *.dfm}

    end.

    ''';

type
  TRenderAncestro124 = class(TPrueba)
  strict private
    function Guarda(const Dir: string; const Nombre: string; const ElTexto: string): string;
    function BaseDfm(Left: Integer): string;
    function BasePas(const Unidad: string = 'UBase'): string;
    function Hija(const Dir: string; const Usos: string): string;
    procedure Rect(out ASale1: string; out ASale2: TArray<string>; out ASale3: string; const Srv: TCliente; const Form: string; const Componente: string);
    function MarcoDfm(Left: Integer): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderAncestro124.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRenderAncestro124.Guarda(const Dir: string; const Nombre: string; const ElTexto: string): string;
begin
  CreaCarpeta(Dir);
  var Ruta := Dir + '\' + Nombre;
  EscribeCrudo(Ruta, ElTexto.Replace(#10, #13#10));
  Result := Ruta;
end;

function TRenderAncestro124.BaseDfm(Left: Integer): string;
begin
  Result := Format('object FormBase: TFormBase'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''B'''#10'  ClientHeight = ' +
      '200'#10'  ClientWidth = 400'#10'  object LabelBase: TLabel'#10'    Left = %d'#10'    Top = 8'#10'    Width = ' +
      '24'#10'    Height = 15'#10'    Caption = ''B'''#10'  end'#10'end'#10, [Left]);
end;

function TRenderAncestro124.BasePas(const Unidad: string = 'UBase'): string;
begin
  Result := Format('unit %s;'#10#10'interface'#10#10'uses'#10'  Vcl.Forms, Vcl.StdCtrls;'#10#10'type'#10'  TFormBase = ' +
      'class(TForm)'#10'    LabelBase: TLabel;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [Unidad]);
end;

function TRenderAncestro124.Hija(const Dir: string; const Usos: string): string;
begin
  Guarda(Dir, 'UHija.pas', Format('unit UHija;'#10#10'interface'#10#10'uses'#10'  Vcl.Forms, %s;'#10#10'type'#10'  ' +
      'TFormHija = class(TFormBase)'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [Usos]));
  Result := Guarda(Dir, 'UHija.dfm', '''
    inherited FormHija: TFormHija
      Caption = 'H'
    end

    ''');
end;

procedure TRenderAncestro124.Rect(out ASale1: string; out ASale2: TArray<string>; out ASale3: string; const Srv: TCliente; const Form: string; const Componente: string);
var
  J: TJson;
begin
  var R := Srv.Call('delphi_designer', ['command', 'preview', 'path', Form, 'component', Componente, 'out', Jaula + '\o.png'],
    120);
  try
    J := TJson.Cargado(R);
  except
    ASale1 := '';
    ASale2 := nil;
    ASale3 := Copy(R, 1, 300);
    Exit;
  end;
  ASale1 := J['componentRect'].Txt.Split([','])[0];
  ASale2 := J['warnings'].Textos;
  ASale3 := Copy(R, 1, 300);
end;

function TRenderAncestro124.MarcoDfm(Left: Integer): string;
begin
  Result := Format('object Marco: TMarco'#10'  Left = 0'#10'  Top = 0'#10'  Width = 300'#10'  Height = 60'#10'  ' +
      'TabOrder = 0'#10'  object LabelM: TLabel'#10'    Left = %d'#10'    Top = 4'#10'    Width = 24'#10'    Height = ' +
      '15'#10'    Caption = ''M'''#10'  end'#10'end'#10, [Left]);
end;

procedure TRenderAncestro124.Mide;
begin
  var DA := Jaula + '\ancestro';
  var DF := Jaula + '\frame';
  var DN := Jaula + '\ninguno';
  var DC := Jaula + '\control';
  for var D in [DA, DN] do
  begin
    Guarda(D, 'UBase.dfm', BaseDfm(20));
    Guarda(D, 'UBase.pas', BasePas);
    Guarda(D, 'UBase - copia.dfm', BaseDfm(200));
    Guarda(D, 'UBase - copia.pas', BasePas);
  end;
  var Hija_2 := Hija(DA, 'UBase');
  var Copia := DA + '\UBase - copia.dfm';
  // un uses que no la nombra: la clase llega por otra unidad, y en la carpeta nadie dice cual
  Guarda(DN, 'UOtra.pas', '''
    unit UOtra;

    interface

    uses
      UBase;

    implementation

    end.

    ''');
  var HijaN := Hija(DN, 'UOtra');
  Guarda(DC, 'UBase.dfm', BaseDfm(20));
  Guarda(DC, 'UBase.pas', BasePas);
  var HijaC := Hija(DC, 'UBase');
  Guarda(DF, 'UMarco.dfm', MarcoDfm(30));
  Guarda(DF, 'UMarco.pas', MARCO_PAS);
  Guarda(DF, 'UMarco - copia.dfm', MarcoDfm(150));
  Guarda(DF, 'UMarco - copia.pas', MARCO_PAS);
  Guarda(DF, 'UForm.pas', '''
    unit UForm;

    interface

    uses
      Vcl.Forms, UMarco;

    type
      TFormF = class(TForm)
        Marco1: TMarco;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  var FormF := Guarda(DF, 'UForm.dfm', '''
    object FormF: TFormF
      Left = 0
      Top = 0
      Caption = 'F'
      ClientHeight = 200
      ClientWidth = 400
      inline Marco1: TMarco
        Left = 0
        Top = 0
        Width = 300
        Height = 60
        TabOrder = 0
      end
    end

    ''');
  Arranca([], 300);
  var X: string;
  var Avisos: TArray<string>;
  var R: string;
  Rect(X, Avisos, R, Srv, Hija_2, 'LabelBase');
  Check('A1 un ancestro en dos forms: se lee el que dice el uses, sin aviso', (X = '20') and (Avisos = nil),
    Dice([X, Junta(Avisos), R]));
  Rect(X, Avisos, R, Srv, FormF, 'Marco1.LabelM');
  Check('A2 un frame inline en dos forms: se lee el que dice el uses', (X = '30') and (Avisos = nil),
    Dice([X, Junta(Avisos), R]));
  Rect(X, Avisos, R, Srv, HijaN, 'LabelBase');
  Check('A3 un uses que no nombra a ninguno: uno de los dos, y RENDER-025 dice cual', MatchStr(X, ['20', '200']) and
    Alguno(Avisos, function(const A: string): Boolean
begin
  Result := Es(A, SN_RENDER_CLASE_EN_VARIOS_FMT) and A.Contains('UBase - copia.dfm');
end), Dice([X, Junta(Avisos), R]));
  Rect(X, Avisos, R, Srv, HijaC, 'LabelBase');
  Check('A4 control: sin copia, su ancestro y sin aviso', (X = '20') and (Avisos = nil), Dice([X, Junta(Avisos), R]));
  Rect(X, Avisos, R, Srv, Copia, 'LabelBase');
  Check('A5 control: la copia pedida por su nombre sigue siendo ella', X = '200', Dice([X, Junta(Avisos), R]));
end;

initialization
  Apunta('render_ancestro_124', 'el ancestro de una form con su copia al lado (V120)', TRenderAncestro124);

end.
