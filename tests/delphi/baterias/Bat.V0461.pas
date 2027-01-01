unit Bat.V0461;

{ E2E battery for v0.46.1-beta - parameter aliases at the gate, delphi_search over ONE file,
  delphi_list brace refusal, log flushed per line.

  De tests\python\test_v0461.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TV0461 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TV0461.SitioDelExe: string;
begin
  Result := '';
end;

procedure TV0461.Mide;
var
  J: TJson;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  // fixtures
  Escribe(Base + '\Big.dproj', Crlf('<Project>'#10 + DupeString('  <Line/>'#10, 600) +
    '  <DCC_UnitSearchPath>..\Lib</DCC_UnitSearchPath>'#10 + DupeString('  <Line/>'#10, 600) + '</Project>'#10));
  Escribe(Base + '\U1.pas', Crlf('''
    unit U1;
    interface
    implementation
    end.

    '''));
  Escribe(Base + '\U1.dfm', Crlf('object F: TF'#10'end'#10));
  // delphi_search over ONE file
  var R := Llama('delphi_search', ['root', Base + '\Big.dproj', 'query', 'DCC_UnitSearchPath']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('search root=file: one hit at the right line', (J['total'].Num = 1) and (Aciertos(J)[0].Debe('line').Num = 602),
    Copy(R, 1, 300));
  Check('search root=file: filesScanned = 1', J['filesScanned'].Num = 1, Copy(R, 1, 200));
  R := Llama('delphi_search', ['root', Base + '\Nope.dproj', 'query', 'x']);
  Check('search root=missing file: error', (Resultado(R) = 'NOT_FOUND') and Es(R, SR_WS_DIR_NOT_FOUND_FMT), R);
  // alias: text -> query
  R := Llama('delphi_search', ['root', Base, 'text', 'DCC_UnitSearchPath']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('search alias text->query', J['total'].Num = 1, Copy(R, 1, 200));
  // delphi_list
  R := Llama('delphi_list', ['root', Base, 'pattern', '*.{pas,dfm}']);
  Check('list: braces refused with hint', Rechazado(R) and Es(R, SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT) and
    R.Contains(';'), Copy(R, 1, 200));
  R := Llama('delphi_list', ['root', Base, 'pattern', '*.pas;*.dfm']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('list: ";" list works', J['total'].Num = 2, Copy(R, 1, 200));
  R := Llama('delphi_list', ['root', Base, 'filter', '*.pas']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('list alias filter->pattern', (J['total'].Num = 1) and DeCadaGrupo(J)[0].Debe('path').Txt.EndsWith('U1.pas'),
    Copy(R, 1, 200));
  R := Llama('delphi_list', ['root', Base, 'filter', '*.pas', 'pattern', '*.dfm']);
  // hasta la 1.23.0 el alias se descartaba en silencio y mandaba el nombre real; desde V93 de la 1.23.1 los dos con valores
  // distintos se niegan (GUARD-045): uno se perdia
  Check('alias with another value than the real name: refused, it is not silently dropped (GUARD-045)', Rechazado(R) and
    Es(R, SR_ARG_ALIAS_OTRO_VALOR_FMT), Copy(R, 1, 200));
  R := Llama('delphi_list', ['root', Base, 'filter', '*.dfm', 'pattern', '*.dfm']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('...and with the same value it still works', (J['total'].Num = 1) and
    DeCadaGrupo(J)[0].Debe('path').Txt.EndsWith('U1.dfm'), Copy(R, 1, 200));
  // delphi_read aliases
  R := Llama('delphi_read', ['path', Base + '\Big.dproj', 'startline', 602, 'endline', 602]);
  Check('read alias startline/endline', R.Contains('DCC_UnitSearchPath') and not Fallo(R), Copy(R, 1, 200));
  // delphi_components alias
  R := Llama('delphi_components', ['query', 'zzz-no-such-package']);
  Check('components alias query->filter', not Fallo(R) and R.Contains('zzz-no-such-package'), Copy(R, 1, 200));
  // log flushed per line (the tray never closes the writer)
  R := Llama('delphi_workspace', []);
  // the real card (its roots list): a refusal text also says "roots"
  Check('workspace ok', TJson.De(R)['roots'].EsLista, Copy(R, 1, 100));
  // Until 1.5.0 the terminal (stdio) wrote no log at all and this check was a permanent SKIP. Now ONE sink (Lsp.LogSink)
  // serves the three hosts: it appends logs\actual.log next to the exe every half second, while the server lives. The last
  // call carries a marker of its own, so what is found on disk is THAT call and not an earlier line that happens to match.
  var Marca := 'marca-del-log-' + Copy(TGUID.NewGuid.ToString.Replace('{', '').Replace('-', '').ToLower, 1, 12);
  Llama('delphi_search', ['root', Base, 'query', Marca]);
  var Vivo := Base + '\logs\actual.log';
  var Txt: string := '';
  // up to 5 s: the sink appends every half second
  for var X := 0 to 49 do
  begin
    if TFile.Exists(Vivo) then
    begin
      Txt := TextoUtf8(Vivo);
      if Txt.Contains(Marca) then
        Break;
    end;
    Sleep(100);
  end;
  Check('log flushed per line (last call already on disk)', Txt.Contains(Marca),
    Format('%s | %s', [Vivo, Junta(Nombres(Base))]));
  Cierra(Srv);
end;

initialization
  Apunta('v0461', 'v0.46.1 battery', TV0461);

end.
