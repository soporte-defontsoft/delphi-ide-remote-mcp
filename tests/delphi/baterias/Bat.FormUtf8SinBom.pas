unit Bat.FormUtf8SinBom;

{ Un .dfm en UTF-8 SIN BOM con letras altas: el IDE, dcc y este servidor lo leen en la ANSI de la maquina, asi que la o
  acentuada sale partida, y se dice (READ-009). Y el ANSI que casa con UTF-8 por azar: la nota no puede afirmar cual es,
  ensena las dos lecturas. De tests\python\test_form_utf8_sin_bom_1182.py.

  F1 read y F2 lint del form UTF-8 sin BOM: READ-009 / F3 con BOM: sin nota / F4 en ANSI de verdad: sin nota
  F5 el ANSI que casa por azar: las dos lecturas / F6 en el de verdad, tambien
  F7 preview y F8 delphi_edit: su nota de codificacion la lleva }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, Bat.Arnes, Lsp.Texts;

const
  TITULO = 'form UTF-8 sin BOM 1182';
  UN_FORM = 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Configuración'''#13#10 +
    '  ClientHeight = 100'#13#10'  ClientWidth = 200'#13#10'end'#13#10;
  SU_UNIDAD = 'unit U%s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms;'#13#10#13#10'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;

procedure Bateria;
var
  Jaula, P, R, R1, R2: string;
  Srv: TStdio;

  function Form(const ANombre: string; const ABytes: TBytes): string;
  begin
    Result := Format('%s\U%s.dfm', [Jaula, ANombre]);
    Escribe(Result, ABytes);
    Escribe(Format('%s\U%s.pas', [Jaula, ANombre]), Format(SU_UNIDAD, [ANombre]));
  end;

  { "sin nota" sobre una lectura o un lint que fallaron no vale: que contesten }
  procedure SinNota(const ANombre: string);
  begin
    R1 := Srv.Call('delphi_read', ['path', P]);
    R2 := Srv.Call('delphi_designer', ['command', 'lint', 'path', P]);
    Check(ANombre, not Fallo(R1) and not Fallo(R2) and not Es(R1, SN_READ_FORM_UTF8_SIN_BOM_FMT) and
      not Es(R2, SN_READ_FORM_UTF8_SIN_BOM_FMT), R1 + ' || ' + R2);
  end;

begin
  if GetACP <> 1252 then
    NoMide('sus fixtures y lo que espera son de la pagina 1252');
  var Base := Carpeta('d_form_utf8_sin_bom');
  Jaula := Base + '\jail';
  var Exe := CopiaExe(Base + '\srv', ['DelphiFormRenderVcl.exe', 'DelphiFormRenderFmx.exe']);
  P := Form('A', TEncoding.UTF8.GetBytes(UN_FORM));
  Srv := TStdio.Create(Exe, ['DELPHI_MCP_ROOTS=' + Jaula], 'form-utf8-sin-bom', 240);
  try
    R := Srv.Call('delphi_read', ['path', P]);
    Check('F1 delphi_read de un form UTF-8 sin BOM: READ-009', Es(R, SN_READ_FORM_UTF8_SIN_BOM_FMT), R);
    Check('F6 ...y en el UTF-8 sin BOM de verdad tambien las dos: la ANSI partida (ConfiguraciÃ³n)',
      Tras(R, Etiqueta(SN_READ_FORM_UTF8_SIN_BOM_FMT)).Contains('ConfiguraciÃ³n'), R);
    R := Srv.Call('delphi_designer', ['command', 'lint', 'path', P]);
    Check('F2 designer lint del mismo: READ-009', Es(R, SN_READ_FORM_UTF8_SIN_BOM_FMT), R);

    P := Form('B', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(UN_FORM));
    SinNota('F3 control: con BOM, sin nota');
    P := Form('C', Ansi.GetBytes(UN_FORM));
    SinNota('F4 control: ANSI de verdad, sin nota');

    P := Form('D', Ansi.GetBytes('object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''CAFÉ…'''#13#10'end'#13#10));
    R := Srv.Call('delphi_read', ['path', P]);
    Check('F5 un ANSI que casa con UTF-8 por azar: la nota no lo afirma y ensena las dos lecturas',
      Es(R, SN_READ_FORM_UTF8_SIN_BOM_FMT) and not Es(R, SN_READ_UTF8_SIN_BOM_FMT) and
      Tras(R, Etiqueta(SN_READ_FORM_UTF8_SIN_BOM_FMT)).Contains('CAFÉ…'), R);

    P := Jaula + '\UA.dfm';
    R := Srv.Call('delphi_designer', ['command', 'preview', 'path', P, 'maxwidth', 120]);
    Check('F7 preview del form UTF-8 sin BOM: encodingNote con READ-009',
      Es(R, SN_READ_FORM_UTF8_SIN_BOM_FMT) and R.Contains('encodingNote'), R);
    R := Srv.Call('delphi_edit', ['path', P, 'old', '  Left = 0', 'new', '  Left = 1']);
    Check('F8 delphi_edit del mismo form: su lint lleva READ-009', Es(R, SN_READ_FORM_UTF8_SIN_BOM_FMT), R);
  finally
    Srv.Free;
  end;
  Borra(Base);
end;

initialization
  Apunta('form_utf8_sin_bom_1182', TITULO, Bateria);

end.
