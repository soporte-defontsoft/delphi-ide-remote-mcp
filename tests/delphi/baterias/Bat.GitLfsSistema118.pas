unit Bat.GitLfsSistema118;

{ LFS con configuracion SYSTEM real: metadatos no juzgan endpoints.
  Mutantes: GitMaterializaArbol siempre True; endpoint solo por juez de hosts.
  Sin skip-smudge ni GIT_CONFIG_NOSYSTEM. HTTP exclusivamente local.

  De tests\python\test_git_lfs_sistema_118.py. }

interface

implementation

uses
  Bat.Web, IdCustomHTTPServer, System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitLfsSistema118 = class(TPrueba)
  strict private
    Entorno: TArray<string>;
    Trace: string;
    function Raw(const Args: TArray<string>; const Cwd: string): string;
    function LanzaLfsEnv(ADesde: Integer): Boolean;
    function Eventos: TArray<string>;
    procedure Metadatos(const ElRepo, ATitulo: string; ATodos: Boolean);
  public
    procedure Mide; override;
  end;

function TGitLfsSistema118.Raw(const Args: TArray<string>; const Cwd: string): string;
begin
  var S := Ejecuta(['git', '-c', 'commit.gpgsign=false'] + Args, Cwd, Entorno, 30);
  Exige(S.Codigo = 0, S.Texto);
  Result := S.Texto;
end;

{ Lo que git dice que ha hecho, una linea por suceso (GIT_TRACE2_EVENT). }
function TGitLfsSistema118.Eventos: TArray<string>;
begin
  Result := LosQue(Lineas(BytesDe(Trace)), function(const L: string): Boolean
    begin
      Result := L.Trim <> '';
    end);
end;

function TGitLfsSistema118.LanzaLfsEnv(ADesde: Integer): Boolean;
begin
  Result := Alguno(Copy(Eventos, ADesde, MaxInt), function(const L: string): Boolean
    begin
      var Argv := TJson.De(L)['argv'].Textos;
      Result := MatchStr('lfs', Argv) and MatchStr('env', Argv);
    end);
end;

{ Las ordenes que solo miran: ninguna necesita el endpoint. }
procedure TGitLfsSistema118.Metadatos(const ElRepo, ATitulo: string; ATodos: Boolean);
begin
  for var Cmd in ['status', 'log', 'diff', 'show', 'branch', 'tag', 'stash', 'config'] do
  begin
    if not ATodos and MatchStr(Cmd, ['tag', 'stash', 'config']) then
      Continue;
    var A := Obj(['repo', ElRepo, 'command', Cmd]);
    if Cmd = 'show' then
      Anade(A, ['ref', 'HEAD'])
    else if Cmd = 'stash' then
      Anade(A, ['action', 'list'])
    else if Cmd = 'config' then
      Anade(A, ['name', 'user.name', 'message', 'DUMMY']);
    var Sale := Llama('delphi_git', A);
    Check(Format(ATitulo, [Cmd]), Sale.StartsWith('exit=0'), Copy(Sale, 1, 250));
  end;
end;

procedure TGitLfsSistema118.Mide;
var
  Http: TWeb;
begin
  var Vacio := Base + '\empty.config';
  EscribeCrudo(Vacio, '');
  Trace := Base + '\trace.json';
  Entorno := ['GIT_CONFIG_GLOBAL=' + Vacio, 'GIT_TERMINAL_PROMPT=0', 'GCM_INTERACTIVE=never'];
  // Lo que mide necesita los filtros de LFS en la configuracion SYSTEM de git de ESTA maquina (los pone el instalador de Git for
  // Windows con LFS). Sin ellos no hay nada que medir y se dice
  var Filters := Ejecuta(['git', 'config', '--system', '--get-regexp', '^filter\.lfs\.'], Jaula, Entorno, 30);
  if (Filters.Codigo <> 0) or not TraeTodas(Filters.Texto, ['filter.lfs.clean', 'filter.lfs.smudge', 'filter.lfs.process',
    'filter.lfs.required']) then
    NoMide('sin los filtros de LFS en la configuracion SYSTEM de git de esta maquina');
  var Remote := Jaula + '\remote.git';
  Raw(['init', '-q', '--bare', '-b', 'main', Remote], Jaula);
  var Repos: TArray<string> := nil;
  for var Name in ['https', 'carpeta'] do
  begin
    var ElRepo := Jaula + '\' + Name;
    CreaCarpeta(ElRepo);
    Raw(['init', '-q', '-b', 'main'], ElRepo);
    Raw(['config', 'user.name', 'DUMMY'], ElRepo);
    Raw(['config', 'user.email', 'dummy@example.invalid'], ElRepo);
    EscribeDos(ElRepo + '\DUMMY.txt', 'DUMMY'#10);
    Raw(['add', '.'], ElRepo);
    Raw(['commit', '-qm', 'DUMMY'], ElRepo);
    Raw(['remote', 'add', 'origin', IfThen(Name = 'https', 'https://github.com/example/DUMMY.git', Remote)], ElRepo);
    Repos := Repos + [ElRepo];
  end;
  Http := TWeb.Create(function(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string
    begin
      ASale.ResponseNo := 404;
      Result := '';
    end);
  try
    Arranca(['DELPHI_MCP_GIT_REMOTES=github.com', 'GIT_CONFIG_GLOBAL=' + Vacio, 'GIT_TRACE2_EVENT=' + Trace], 60);
    for var ElRepo in Repos do
    begin
      var Suyo := ExtractFileName(ElRepo);
      Metadatos(ElRepo, Suyo + ' %s sin endpoint', True);
      Agrega(ElRepo + '\DUMMY.txt', 'DUMMY cambio'#13#10);
      Check('add funciona', Llama('delphi_git', ['repo', ElRepo, 'command', 'add', 'paths', Lista(['DUMMY.txt'])]).StartsWith('exit=0'));
      var Sale := Llama('delphi_git', ['repo', ElRepo, 'command', 'commit', 'message', 'DUMMY second']);
      Check(Suyo + ' commit sin endpoint', Sale.StartsWith('exit=0'), Copy(Sale, 1, 250));
    end;
    Check('se midieron procesos git', Alguno(Eventos, function(const L: string): Boolean
      begin
        Result := TJson.De(L)['event'].Txt = 'start';
      end));
    Check('ninguna orden de metadatos lanza lfs env', not LanzaLfsEnv(0));
    // (revisor de baterias, 18-oct-2026) sin un fichero LFS en el indice el juez sale antes de lfs env y el endpoint no se
    // juzgaba: aqui uno de verdad (el filtro clean del SYSTEM lo guarda como puntero)
    var Carpeta_ := Repos[1];
    EscribeDos(Carpeta_ + '\.gitattributes', '*.bin filter=lfs diff=lfs merge=lfs -text'#10);
    EscribeCrudo(Carpeta_ + '\DUMMY.bin', #0'DUMMY'#0);
    Raw(['add', '.gitattributes', 'DUMMY.bin'], Carpeta_);
    Raw(['commit', '-qm', 'DUMMY lfs'], Carpeta_);
    Check('fixture: DUMMY.bin es un fichero LFS', Raw(['ls-files', ':(attr:filter=lfs)'], Carpeta_).Contains('DUMMY.bin'));
    // (revisor de baterias de la 1.27) las de metadatos OTRA VEZ, ya con el fichero LFS: arriba, sin el, el juez salia antes de
    // lfs env y "ninguna lanza lfs env" pasaba por construccion; aqui lo lanzaria
    var Antes := Length(Eventos);
    Metadatos(Carpeta_, 'carpeta %s con un fichero LFS: sin endpoint', False);
    Check('ninguna orden de metadatos lanza lfs env, tampoco con un fichero LFS en el indice', (Length(Eventos) > Antes) and
      not LanzaLfsEnv(Antes));
    Antes := Length(Eventos);
    var Sale := Llama('delphi_git', ['repo', Carpeta_, 'command', 'switch', 'branch', 'main']);
    Check('endpoint de carpeta usa puerta de carpeta', Sale.StartsWith('exit=0'), Copy(Sale, 1, 250));
    Check('el endpoint SE juzgo: switch con LFS lanza lfs env', LanzaLfsEnv(Antes));
    var Url := Format('http://127.0.0.1:%d/DUMMY.git', [Http.Puerto]);
    Raw(['remote', 'set-url', 'origin', Url], Repos[0]);
    for var Cmd in ['ls-remote', 'fetch'] do
    begin
      Sale := Llama('delphi_git', ['repo', Repos[0], 'command', Cmd, 'remote', 'origin']);
      // la de la lista de hosts (GIT-005), no cualquier negativa (revisor de baterias de la 1.27)
      Check(Cmd + ' sigue negando host fuera de GitRemotes', Es(Sale, SR_GIT_REMOTE_HOST_FMT), Copy(Sale, 1, 250));
      Check(Cmd + ' no contacta endpoint excluido', Http.Pedidas = nil, Junta(Http.Pedidas));
    end;
    Raw(['remote', 'set-url', 'origin', 'https://github.com/example/DUMMY.git'], Repos[0]);
    Raw(['config', 'lfs.url', Url], Repos[0]);
    Check('status ignora endpoint local que no usa', Llama('delphi_git', ['repo', Repos[0], 'command', 'status']).StartsWith('exit=0'));
    Sale := Llama('delphi_git', ['repo', Repos[0], 'command', 'switch', 'branch', 'main']);
    Check('materializar niega endpoint LFS con mensaje propio', Es(Sale, SR_GIT_LFS_ENDPOINT_FMT) and Sale.Contains('origin') and
      Sale.Contains('GitRemotes'), Copy(Sale, 1, 350));
    Check('endpoint rechazado no muestra valor', Es(Sale, SR_GIT_LFS_ENDPOINT_FMT) and not Sale.Contains(Url) and not Sale.Contains('127.0.0.1'),
      Copy(Sale, 1, 350));
    Check('endpoint rechazado no recibe peticiones', Http.Pedidas = nil, Junta(Http.Pedidas));
  finally
    Cierra(Srv);
    Http.Free;
  end;
  Recoge;
  Check('BASE borrada con exe', not Existe(Base));
end;

initialization
  Apunta('git_lfs_sistema_118', 'git LFS sistema 118', TGitLfsSistema118);

end.
