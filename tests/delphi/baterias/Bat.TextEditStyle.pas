unit Bat.TextEditStyle;

{ delphi_textedit sobre un .style pregunta a FMX despues de escribir: si no lo carga, lo dice (STYLE-055). De
  tests\python\test_textedit_style_1214.py.

  T1 create de uno que FMX no carga: escrito y la nota / T1b sin nombrar una copia de antes, que no hay
  T2 el edit que lo arregla: sin la nota / T3 la tanda que lo rompe: la nota / T3b la copia la dice la edicion
  T5 el commit de un changeset que lo rompe: la nota / T4 (control) un .txt con lo mismo: sin la nota }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, Bat.Arnes, Lsp.Texts;

procedure Bateria;
const
  MALA = '    TextSettings.FontColor = $FFFF0000';
  BUENA = '    TextSettings.FontColor = xFFFF0000';
  MALO = 'object TStyleContainer'#13#10'  object TText'#13#10'    StyleName = ''rotulo'''#13#10 + MALA + #13#10'  end'#13#10'end'#13#10;
var
  R: string;
begin
  var Base := Carpeta('d_textedit_style');
  var Sty := Base + '\Roto.style';
  var Txt := Base + '\Roto.txt';
  var Srv := TStdio.Create(CopiaExe(Base + '\srv', ['DelphiStyleConvert.exe']), ['DELPHI_MCP_ROOTS=' + Base], 'tes');
  try
    R := Srv.Call('delphi_textedit', ['path', Sty, 'create', True, 'content', MALO]);
    Check('T1 create de un .style que FMX no carga: escrito y la nota STYLE-055',
      not Fallo(R) and TFile.Exists(Sty) and Es(R, SN_TEXTEDIT_STYLE_FMX_NO_CARGA_FMT), R);
    var Copias: TArray<string> := nil;
    if TDirectory.Exists(Base + '\__delphi-patch') then
      Copias := TDirectory.GetFiles(Base + '\__delphi-patch', 'Roto.style*', TSearchOption.soAllDirectories);
    Check('T1b create: ni la nota ni la respuesta nombran una copia de antes, y no la hay',
      not R.Contains('__delphi-patch') and (Length(Copias) = 0), R);
    R := Srv.Call('delphi_textedit', ['path', Sty, 'old', MALA, 'new', BUENA]);
    Check('T2 edit que lo arregla: escrito y sin la nota', not Fallo(R) and not Es(R, SN_TEXTEDIT_STYLE_FMX_NO_CARGA_FMT), R);
    R := Srv.Call('delphi_textedit', ['path', Sty, 'edits',
      TJSONArray.Create(TJSONObject.Create.AddPair('old', BUENA).AddPair('new', MALA))]);
    Check('T3 edits (la tanda) que lo rompe otra vez: la nota', not Fallo(R) and Es(R, SN_TEXTEDIT_STYLE_FMX_NO_CARGA_FMT), R);
    Check('T3b al editar, la copia de antes la dice la edicion, fuera de la nota',
      R.Split(['[STYLE-055]'])[0].Contains('__delphi-patch'), R);

    Srv.Call('delphi_textedit', ['path', Sty, 'old', MALA, 'new', BUENA]);
    var Id := IdDeChangeset(Srv.Call('delphi_changeset', ['command', 'begin']));
    Srv.Call('delphi_changeset', ['command', 'stage', 'id', Id, 'kind', 'edit', 'path', Sty, 'old', BUENA, 'new', MALA]);
    Srv.Call('delphi_changeset', ['command', 'preview', 'id', Id]);
    R := Srv.Call('delphi_changeset', ['command', 'commit', 'id', Id]);
    Check('T5 el commit de un changeset que lo rompe: escrito y la nota STYLE-055', not Fallo(R) and
      TFile.ReadAllText(Sty).Contains('$FFFF0000') and Es(R, SN_TEXTEDIT_STYLE_FMX_NO_CARGA_FMT), R);
    R := Srv.Call('delphi_textedit', ['path', Txt, 'create', True, 'content', MALO]);
    Check('T4 control: un .txt con lo mismo no pregunta a FMX',
      not Fallo(R) and TFile.Exists(Txt) and not Es(R, SN_TEXTEDIT_STYLE_FMX_NO_CARGA_FMT), R);
  finally
    Srv.Free;
  end;
  Borra(Base);
end;

initialization
  Apunta('textedit_style_1214', 'textedit style 1214', Bateria);

end.
