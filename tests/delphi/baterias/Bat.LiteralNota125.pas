unit Bat.LiteralNota125;

{ Un literal que preview niega se dice cuando se escribe y en el lint.

  Un valor que es una ruta bajo Program Files o Windows (DSGN-115, por su texto): set y delphi_edit lo escribian, lint
  decia CLEAN y solo preview lo negaba, despues, con la form entera. El form es valido y compila: se avisa, no se niega.
  El juez es el de preview, uno; el valor nunca se ensena. Tras una edicion, solo lo que ella trae.

  De tests\python\test_literal_nota_125.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NOTA = SN_DESIGNER_LITERAL_QUE_PREVIEW_NIEGA_FMT;
  NIEGA = SR_DESIGNER_LITERAL_FUERA_FMT;
  PAS = 'unit %(u)s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.StdCtrls, System.Classes, ' +
      'Vcl.Controls;'#13#10#13#10'type'#13#10'  T%(u)s = class(TForm)'#13#10'    Label1: TLabel;'#13#10'    Label2: ' +
      'TLabel;'#13#10'    Lista: TListBox;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.dfm}'#13#10#13#10'end.'#13#10;
  DFM = 'object %(u)s: T%(u)s'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''F'''#13#10'  ClientHeight = ' +
      '100'#13#10'  ClientWidth = 200'#13#10'  object Label1: TLabel'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    ' +
      'Width = 50'#13#10'    Height = 13'#13#10'    Caption = ''Uno'''#13#10'  end'#13#10'  object Label2: ' +
      'TLabel'#13#10'    Left = 8'#13#10'    Top = 28'#13#10'    Width = 50'#13#10'    Height = 13'#13#10'    Caption = ' +
      '''Dos'''#13#10'  end'#13#10'  object Lista: TListBox'#13#10'    Left = 8'#13#10'    Top = 48'#13#10'    Width = ' +
      '80'#13#10'    Height = 40'#13#10'    TabOrder = 0'#13#10'  end'#13#10'end'#13#10;

type
  TLiteralNota125 = class(TPrueba)
  strict private
    Raiz: string;
    function Form(const Dir: string; const Nombre: string = 'UF'): string;
    function Poner(const P: string; const Valor: string; const Comp: string = 'Label1'; const Prop: string = 'Caption'): string;
    function Lint(const P: string): string;
    function Preview(const P: string): string;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLiteralNota125.SitioDelExe: string;
begin
  Result := '';
end;

function TLiteralNota125.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TLiteralNota125.Form(const Dir: string; const Nombre: string = 'UF'): string;
begin
  var D := Raiz + '\' + Dir;
  CreaCarpeta(D);
  Escribe(D + '\' + Nombre + '.pas', PAS.Replace('%(u)s', Nombre), Ansi);
  var P := D + '\' + Nombre + '.dfm';
  Escribe(P, DFM.Replace('%(u)s', Nombre), Ansi);
  Result := P;
end;

function TLiteralNota125.Poner(const P: string; const Valor: string; const Comp: string = 'Label1'; const Prop: string = 'Caption'): string;
begin
  Result := Llama('delphi_designer', ['command', 'set', 'path', P, 'component', Comp, 'prop', Prop, 'value', Valor]);
end;

function TLiteralNota125.Lint(const P: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'lint', 'path', P]);
end;

function TLiteralNota125.Preview(const P: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'preview', 'path', P, 'out', P + '.png', 'inline', False]);
end;

{ El preview dejo su imagen: su respuesta dice donde. }
function SeDibujo(const AResp: string): Boolean;
begin
  Result := not Fallo(AResp) and TJson.De(AResp)['screenshot'].Txt.EndsWith('.png');
end;

procedure TLiteralNota125.Mide;
var
  Txt: string;
  Valor: string;
begin
  Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 240);
  var D_2 := Form('Uno');
  var T := Lint(D_2);
  Check('sin literales, CLEAN y sin nota', Es(T, SN_DESIGNER_LINT_OK_FMT) and not Es(T, NOTA), Copy(T, 1, 300));
  for Valor in ['C:\Program Files\foo.png', 'C:\Windows\foo'] do
  begin
    T := Poner(D_2, Valor);
    Check(Format('set de %s: lo escribe y lo dice', [Valor]), not Fallo(T) and Es(T, NOTA), Copy(T, 1, 400));
    Check('...sin ensenar el valor en la nota', (TJson.De(T)['lint'].Textos <> nil) and
      not string.Join(' ', TJson.De(T)['lint'].Textos).Contains('foo'),
      Copy(T, 1, 600));
    T := Lint(D_2);
    Check(Format('lint de %s: no CLEAN, nota con la propiedad y su linea', [Valor]), Es(T, NOTA) and
      not Es(T, SN_DESIGNER_LINT_OK_FMT) and T.Contains('Caption') and T.Contains('line 12') and not T.Contains('foo'),
      Copy(T, 1, 500));
    T := Preview(D_2);
    Check('preview lo sigue negando: el mismo juez', Es(T, NIEGA), Copy(T, 1, 300));
  end;
  for Valor in ['Abrir C:\Program Files\foo', '.\foo.png', 'foo.png'] do
  begin
    T := Poner(D_2, Valor);
    Check(Format('set de %s: sin nota', [Valor]), not Fallo(T) and not Es(T, NOTA), Copy(T, 1, 400));
    T := Lint(D_2);
    Check(Format('lint de %s: CLEAN', [Valor]), Es(T, SN_DESIGNER_LINT_OK_FMT), Copy(T, 1, 300));
    T := Preview(D_2);
    Check(Format('preview de %s: se dibuja', [Valor]), not Es(T, NIEGA) and SeDibujo(T), Copy(T, 1, 300));
  end;
  // solo lo que la edicion trae; lint, todo
  D_2 := Form('Dos');
  Poner(D_2, 'C:\Program Files\foo.png');
  T := Poner(D_2, 'Otro', 'Label2');
  Check('set de OTRA propiedad: no repite la nota de la que ya estaba', not Fallo(T) and not Es(T, NOTA), Copy(T, 1, 400));
  Check('...y el lint la sigue dando', Es(Lint(D_2), NOTA));
  // delphi_edit escribe el mismo form: la misma nota
  D_2 := Form('Tres');
  T := Llama('delphi_edit', ['path', D_2, 'old', '    Caption = ''Uno''', 'new', '    Caption = ''C:\Program Files\foo.png''']);
  Check('delphi_edit de un literal asi: lo dice', not Fallo(T) and Es(T, NOTA), Copy(T, 1, 500));
  T := Llama('delphi_edit', ['path', D_2, 'old', '    Caption = ''Dos''', 'new', '    Caption = ''Tres''']);
  Check('delphi_edit de otra linea: no lo repite', not Fallo(T) and not Es(T, NOTA), Copy(T, 1, 500));
  // un elemento de una lista de cadenas
  D_2 := Form('Cuatro');
  Txt := DeAnsi(Crudo(D_2));
  Txt := Txt.Replace('    TabOrder = 0'#13#10, '    Items.Strings = ('#13#10'      ''uno'''#13#10'      ''C:\Program ' +
      'Files\foo.png'')'#13#10'    TabOrder = 0'#13#10);
  Escribe(D_2, Txt, Ansi);
  T := Lint(D_2);
  Check('lint: un elemento de Items.Strings tambien', Es(T, NOTA) and T.Contains('Items.Strings') and not T.Contains('foo'),
    Copy(T, 1, 500));
  // lo que dice la nota de los hermanos, medido: los forms de la carpeta van A DEMANDA (D4 de la 1.35), solo a la que toma una
  // clase de uno de ellos (un ancestro, un frame)
  D_2 := Form('Cinco');
  var H := Form('Cinco', 'UH');
  Poner(H, 'C:\Program Files\foo.png');
  T := Preview(D_2);
  Check('la nota dice la verdad (1): un hermano con el literal ya NO niega el preview de una form que no lo usa (D4; ' +
      'ROJO contra 41e0f2fd: DSGN-115)', not Es(T, NIEGA) and SeDibujo(T), Copy(T, 1, 300));
  var D5 := ExtractFileDir(D_2);
  Escribe(D5 + '\UHija.pas', 'unit UHija;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'UF;'#13#10#13#10'type'#13#10'  TUHija = class(TUF)'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.dfm}'#13#10#13#10'end.'#13#10);
  Escribe(D5 + '\UHija.dfm', 'inherited UHija: TUHija'#13#10'  Caption = ''H'''#13#10'end'#13#10);
  T := Preview(D5 + '\UHija.dfm');
  Check('la nota dice la verdad (2): una que HEREDA de una form de esa carpeta lleva a sus hermanos, y el literal la niega',
    Es(T, NIEGA), Copy(T, 1, 300));
end;

initialization
  Apunta('literal_nota_125', 'literal note 1.25 battery', TLiteralNota125);

end.
