unit Bat.NumeroDelParser1202;

{ Que un valor es un NUMERO lo decia una regex (Lsp.DesignerBin.EsNumeroDeForm)
  sin los sufijos que su parser lee y su escritor pone: 41488.4481893519d (un
  TDate que una propiedad escribe por CODIGO, WriteDate: AccessTokenExpiryDate de
  TOAuth2Authenticator en RESTDemo\uMain_frm.dfm), 34700d (un TDate en un
  Variant, IBX2FDMigration), 1.5s, 12.5c. Medido el 18-oct-2026 en produccion:
  set de un valor asi -> DSGN-092 "not a one-line form value", sin preguntar al
  lector, que lo carga (ReadDate). Ahora lo dice el parser del IDE (DesignerAFlujo)
  con el tipo con que deja el valor; y una propiedad de coma flotante PUBLICADA
  toma solo lo que lee ReadFloat (sin sufijo: cae a ReadInt64 y el form no carga,
  medido en el RTL), y lo dice.

    N1 set de AccessTokenExpiryDate (por codigo) = 41500.5d: escrito y el form
       carga (ROJO en produccion: DSGN-092)
    N2 un TDate PUBLICADO (DateTimePicker1.Date) con 45123.5d: negado diciendo
       que ReadFloat no toma el sufijo, nada escrito (ROJO: la gramatica, sin el)
    N3 controles: Left = 34700d y Date = abc negados; Date = 45200.25 escrito

  De tests\python\test_numero_del_parser_1202.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TNumeroDelParser1202 = class(TPrueba)
  strict private
    function LeeUno(const Ruta: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TNumeroDelParser1202.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TNumeroDelParser1202.LeeUno(const Ruta: string): string;
begin
  Result := Crudo(Ruta);
end;

procedure TNumeroDelParser1202.Mide;
begin
  var Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  Arranca(['LOCALAPPDATA=' + Appdata], 300);
  var Proy := Jaula + '\num';
  var DFM := Proy + '\UMain.dfm';
  var PAS := Proy + '\UMain.pas';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PNum', 'dir', Proy], 120);
  Check('fixture: el proyecto VCL', not Fallo(R) and TFile.Exists(DFM), Copy(R, 1, 200));
  EsperaInfo(Srv, ['command', 'info', 'classname', 'TDateTimePicker', 'framework', 'vcl', 'filter', 'Date'], '"Date"', 300);
  R := Llama('delphi_designer', ['command', 'insert', 'path', DFM, 'classname', 'TDateTimePicker']);
  Check('fixture: un TDateTimePicker', not Fallo(R) and LeeUno(DFM).Contains('DateTimePicker1'), Copy(R, 1, 200));
  // un no visual a mano (insert es para los visuales), con su campo y su unidad, como lo deja el IDE en RESTDemo
  var T := SinMarca(DeUtf8(LeeUno(DFM)));
  var I := T.TrimRight.LastIndexOf('end');
  T := Copy(T, 1, I) + '  object OAuth2: TOAuth2Authenticator'#13#10'    AccessTokenExpiryDate = ' +
      '41488.4481893519d'#13#10'    Left = 100'#13#10'    Top = 100'#13#10'  end'#13#10 + T.Substring(I);
  EscribeCrudo(DFM, #$EF#$BB#$BF + AUtf8(T));
  var P := SinMarca(DeUtf8(LeeUno(PAS)));
  P := StringReplace(P, '    DateTimePicker1: TDateTimePicker;',
    '    DateTimePicker1: TDateTimePicker;'#13#10'    OAuth2: TOAuth2Authenticator;', []);
  P := StringReplace(P, 'Vcl.ComCtrls', 'Vcl.ComCtrls, REST.Authenticator.OAuth', []);
  EscribeCrudo(PAS, #$EF#$BB#$BF + AUtf8(P));
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  Check('fixture: el form con el autenticador carga (lint)', Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 250));
  // N1
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'OAuth2', 'prop', 'AccessTokenExpiryDate',
    'value', '41500.5d']);
  Check('N1 set de una fecha que la clase escribe por codigo (41500.5d): escrita', not Fallo(R) and
    LeeUno(DFM).Contains('AccessTokenExpiryDate = 41500.5d'), Copy(R, 1, 250));
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  Check('N1 ...y el form carga', Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 250));
  // N2
  var Antes := LeeUno(DFM);
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'DateTimePicker1', 'prop', 'Date', 'value',
    '45123.5d']);
  Check('N2 un TDate PUBLICADO con el sufijo: negado diciendo por que (ReadFloat), nada escrito', Rechazado(R) and
    R.Contains('ReadFloat') and (LeeUno(DFM) = Antes), Copy(R, 1, 300));
  // N3
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'DateTimePicker1', 'prop', 'Left', 'value',
    '34700d']);
  Check('N3 un entero no toma un TDate: negado y nada escrito', Rechazado(R) and (LeeUno(DFM) = Antes), Copy(R, 1, 250));
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'DateTimePicker1', 'prop', 'Date', 'value',
    'abc']);
  Check('N3 un TDate no toma texto: negado y nada escrito', Rechazado(R) and (LeeUno(DFM) = Antes), Copy(R, 1, 250));
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'DateTimePicker1', 'prop', 'Date', 'value',
    '45200.25']);
  // (1.22.1) el TDateTimePicker guarda su Date sin la hora: se escribe lo que guarda el IDE y storedAs lo dice
  Check('N3 control: sin sufijo se escribe, como lo guarda el IDE (el Date sin la hora, storedAs)', not Fallo(R) and
    LeeUno(DFM).Contains('Date = 45200.000000000000000000') and (TJson.De(R)['storedAs'].Txt = '45200.000000000000000000'),
    Copy(R, 1, 250));
end;

initialization
  Apunta('numero_del_parser_1202', 'un numero por el parser del IDE 1202', TNumeroDelParser1202);

end.
