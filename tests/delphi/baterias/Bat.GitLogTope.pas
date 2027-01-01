unit Bat.GitLogTope;

{ delphi_git log pone un tope de 20 commits: si hay MAS, lo dice (GIT-067). De tests\python\test_git_log_tope_1183.py.

  L1 un rango de 29 sin count: 20 lineas y GIT-067 / L2 con count=40: los 29, sin nota / L3 un rango de 5: los 5
  L4 count=20 explicito: 20 y SIN nota (pidio 20) / L5 format=full sin count: GIT-067 igual }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, System.StrUtils, Bat.Arnes, Lsp.Texts;

procedure Bateria;
const
  QUIEN: array[0..3] of string = ('GIT_AUTHOR_NAME=Probe', 'GIT_AUTHOR_EMAIL=probe@example.com', 'GIT_COMMITTER_NAME=Probe',
    'GIT_COMMITTER_EMAIL=probe@example.com');
var
  Base, Repo, R, Primero: string;
  Srv: TStdio;

  function Git(const AOrden: string): string;
  var
    C: DWORD;
  begin
    Result := Corre('git -C "' + Repo + '" ' + AOrden, '', QUIEN, C);
  end;

  function Lineas: Integer;
  begin
    Result := 0;
    for var L in IfThen(R.StartsWith('exit=0'), R.Substring(R.IndexOf(#10) + 1), R).Split([#10]) do
      if (L.Trim <> '') and not L.StartsWith('[GIT-') then
        Inc(Result);
  end;

  procedure Mira(const ANombre: string; ALineas: Integer; ANota: Boolean);
  begin
    Check(ANombre, ((ALineas < 0) or (Lineas = ALineas)) and (Es(R, SN_GIT_LOG_HAY_MAS_FMT) = ANota),
      Format('%d lineas: %s', [Lineas, R]));
  end;

begin
  Base := Carpeta('d_git_log_tope');
  Repo := Base + '\repo';
  ForceDirectories(Repo);
  Git('init -q');
  for var I := 0 to 29 do
  begin
    Escribe(Repo + '\f.txt', Format('v%d'#10, [I]));
    Git('add f.txt');
    Git(Format('commit -q -m "commit %d"', [I]));
  end;
  Primero := Git('rev-list --max-parents=0 HEAD').Trim;
  Srv := TStdio.Create(CopiaExe(Base + '\srv', []), ['DELPHI_MCP_ROOTS=' + Base], 'git-log-tope');
  try
    R := Srv.Call('delphi_git', ['repo', Repo, 'command', 'log', 'ref', Primero, 'to', 'HEAD']);
    Mira('L1 un rango de 29 commits sin count: 20 lineas y GIT-067 (hay mas, y como verlos)', 20, True);
    R := Srv.Call('delphi_git', ['repo', Repo, 'command', 'log', 'count', 40, 'ref', Primero, 'to', 'HEAD']);
    Mira('L2 el mismo rango con count=40: los 29, sin GIT-067', 29, False);
    R := Srv.Call('delphi_git', ['repo', Repo, 'command', 'log', 'ref', 'HEAD~5', 'to', 'HEAD']);
    Mira('L3 control: un rango de 5: los 5, sin GIT-067', 5, False);
    R := Srv.Call('delphi_git', ['repo', Repo, 'command', 'log', 'count', 20, 'ref', Primero, 'to', 'HEAD']);
    Mira('L4 count=20 explicito con 29 detras: 20 y SIN GIT-067 (pidio 20)', 20, False);
    R := Srv.Call('delphi_git', ['repo', Repo, 'command', 'log', 'format', 'full', 'ref', Primero, 'to', 'HEAD']);
    Mira('L5 con format=full (varias lineas por commit) y sin count: GIT-067 igual', -1, True);
  finally
    Srv.Free;
  end;
  Borra(Base);
end;

initialization
  Apunta('git_log_tope_1183', 'git log con su tope 1183 (D7)', Bateria);

end.
