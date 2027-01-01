unit Bat.GitLfs118;

{ LFS completo: objeto real, .lfsconfig, host unico y checkout en dos fases.
  Sin skip-smudge, sin credenciales, endpoints exclusivamente propios.
  LFS_SMUDGE_ONLY=1 mide el smudge por fichero: retirar la fijacion del endpoint
  debe poner rojo el switch. Con filter-process ese caso es una GUARDA.
  Otros mutantes: EndpointLfsDenegado sin juez; clone sin --no-checkout.
  La bateria corre las dos: la del smudge, en un hijo con LFS_SMUDGE_ONLY=1, y sus checks
  cuentan aqui (C3 de 4.8: run_all solo corria la de filter-process).

  De tests\python\test_git_lfs_118.py. }

interface

implementation

uses
  System.JSON, Bat.Web, IdCustomHTTPServer, System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TGitLfs118 = class(TPrueba)
  strict private
    Entorno, Datos, Golpes: TArray<string>;
    Host, Prefijo: string;
    function Raw(const Args: TArray<string>; const Cwd: string): string;
    function Puntero(N: Integer): string;
    function Atiende(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;
    function TomaGolpes: TArray<string>;
    function DelPermitido(const AGolpes: TArray<string>): Boolean;
    procedure Di(const ANombre: string; AOk: Boolean; const ADetalle: string = '');
    procedure Pasada(SmudgePorFichero: Boolean);
  public
    procedure Mide; override;
  end;

function TGitLfs118.Raw(const Args: TArray<string>; const Cwd: string): string;
begin
  var S := Ejecuta(['git', '-c', 'user.name=DUMMY', '-c', 'user.email=dummy@example.invalid', '-c', 'commit.gpgsign=false'] + Args, Cwd, Entorno,
    30);
  Exige(S.Codigo = 0, S.Texto);
  Result := S.Texto;
end;

procedure TGitLfs118.Di(const ANombre: string; AOk: Boolean; const ADetalle: string);
begin
  Check(Prefijo + ANombre, AOk, ADetalle);
end;

{ Lo que guarda git de un fichero LFS: su puntero. }
function TGitLfs118.Puntero(N: Integer): string;
begin
  Result := Format('version https://git-lfs.github.com/spec/v1'#10'oid sha256:%s'#10'size %d'#10, [Sha256De(Datos[N]), Length(Datos[N])]);
end;

{ El servidor de LFS (batch y objetos) y, por lo demas, la carpeta de la jaula: de ahi se clona. Apunta 'que|host|ruta'. }
function TGitLfs118.Atiende(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;

  procedure Apunta_(const AQue: string);
  begin
    TMonitor.Enter(Self);
    Golpes := Golpes + [AQue + '|' + APide.Mensaje.Host + '|' + APide.Ruta];
    TMonitor.Exit(Self);
  end;

begin
  if APide.Metodo = 'POST' then
  begin
    Apunta_('batch');
    var Objetos := TJSONArray.Create;
    for var X in TJson.De(APide.Cuerpo)['objects'].Lista do
      for var D in Datos do
        if Sha256De(D) = X['oid'].Txt then
          Objetos.AddElement(Obj(['oid', X['oid'].Txt, 'size', Length(D), 'actions', Obj(['download', Obj(['href', Host + '/lfs/object/' +
            X['oid'].Txt])])]));
    ASale.ContentType := 'application/vnd.git-lfs+json';
    Exit(EnJson(Obj(['transfer', 'basic', 'objects', Objetos])));
  end;
  ASale.ContentType := 'application/octet-stream';
  if APide.Ruta.StartsWith('/lfs/object/') then
  begin
    Apunta_('object');
    for var D in Datos do
      if APide.Ruta.EndsWith(Sha256De(D)) then
        Exit(D);
  end;
  var Fichero := TPath.GetFullPath(Jaula + APide.Ruta.Replace('/', '\'));
  if Fichero.StartsWith(Jaula + '\') and TFile.Exists(Fichero) then
    Exit(Crudo(Fichero));
  ASale.ResponseNo := 404;
  Result := '';
end;

function TGitLfs118.TomaGolpes: TArray<string>;
begin
  TMonitor.Enter(Self);
  Result := Golpes;
  TMonitor.Exit(Self);
end;

function TGitLfs118.DelPermitido(const AGolpes: TArray<string>): Boolean;
begin
  Result := Todos(AGolpes, function(const G: string): Boolean
    begin
      Result := G.Split(['|'])[1].StartsWith('127.0.0.1');
    end);
end;

{ Todo, con git-lfs por su proceso; o, sin la linea process, con un smudge por fichero. }
procedure TGitLfs118.Pasada(SmudgePorFichero: Boolean);
var
  Http: TWeb;

  function Huella(const AFichero: string): string;
  begin
    Result := '';
    if TFile.Exists(AFichero) then
      Result := Sha256De(Crudo(AFichero));
  end;

  function Cambia(const ARepo, ARama: string): string;
  begin
    Result := Llama('delphi_git', ['repo', ARepo, 'command', 'switch', 'branch', ARama]);
  end;

begin
  Golpes := nil;
  CreaCarpeta(Jaula);
  var Vacio := Base + '\empty.config';
  EscribeCrudo(Vacio, '');
  Entorno := ['GIT_CONFIG_GLOBAL=' + Vacio, 'GIT_CONFIG_NOSYSTEM=1', 'GIT_TERMINAL_PROMPT=0', 'GCM_INTERACTIVE=never'];
  Http := TWeb.Create(Atiende);
  try
    Host := Format('http://127.0.0.1:%d', [Http.Puerto]);
    var Fuera := Format('http://localhost:%d', [Http.Puerto]);
    for var Name in ['ok', 'outside-host'] do
    begin
      var R := Jaula + '\' + Name;
      CreaCarpeta(R);
      Raw(['init', '-q', '-b', 'main'], R);
      EscribeCrudo(R + '\.gitattributes', 'DUMMY.bin filter=lfs diff=lfs merge=lfs -text'#10);
      EscribeCrudo(R + '\DUMMY.bin', Puntero(0));
      EscribeCrudo(R + '\.lfsconfig', '[lfs]'#10' url = ' + IfThen(Name = 'ok', Host, Fuera) + '/lfs'#10);
      Raw(['add', '.'], R);
      Raw(['commit', '-qm', 'DUMMY'], R);
      if Name = 'ok' then
      begin
        Raw(['switch', '-q', '-c', 'future'], R);
        EscribeCrudo(R + '\.lfsconfig', '[lfs]'#10' url = ' + Fuera + '/lfs'#10);
        EscribeCrudo(R + '\DUMMY.bin', Puntero(1));
        Raw(['add', '.'], R);
        Raw(['commit', '-qm', 'DUMMY future'], R);
        Raw(['switch', '-q', 'main'], R);
      end;
      Raw(['clone', '-q', '--bare', R, R + '.git'], Jaula);
      Raw(['update-server-info'], R + '.git');
    end;
    var Global := Base + '\lfs.config';
    EscribeCrudo(Global, '[filter "lfs"]'#10' clean = git-lfs clean -- %f'#10' smudge = git-lfs smudge -- %f'#10 + IfThen(SmudgePorFichero, '',
      ' process = git-lfs filter-process'#10) + ' required = true'#10);
    Arranca(['DELPHI_MCP_GIT_REMOTES=127.0.0.1', 'GIT_CONFIG_GLOBAL=' + Global, 'GIT_CONFIG_NOSYSTEM=1'], 90, '',
      CopiaExe(Base + '\srv', []), 'lfs-facts');
    var Dest := '';
    for var Name in ['ok', 'outside-host'] do
    begin
      Dest := Jaula + '\clone-' + Name;
      Golpes := nil;
      var Sale := Llama('delphi_git', ['repo', Dest, 'command', 'clone', 'message', Host + '/' + Name + '.git']);
      var Got := Huella(Dest + '\DUMMY.bin');
      var Hits := TomaGolpes;
      if Name = 'ok' then
      begin
        Di('clone LFS completo funciona', Sale.StartsWith('exit=0'), Sale);
        Di('objeto descargado con SHA-256 propio', Got = Sha256De(Datos[0]));
        Di('control batch y objeto reales', string.Join(' ', Hits).Contains('batch|') and string.Join(' ', Hits).Contains('object|'), Junta(Hits));
        Di('hosts del control permitidos', (Hits <> nil) and DelPermitido(Hits), Junta(Hits));
        var St := Llama('delphi_git', ['repo', Dest, 'command', 'status']);
        Di('clone queda limpio', ArbolLimpio(St), Copy(St, 1, 300));
      end
      else
      begin
        Di('LFS exterior se niega por su endpoint', Es(Sale, SR_GIT_LFS_ENDPOINT_FMT) and Sale.Contains('LFS endpoint'), Sale);
        Di('rechazo nunca muestra valor', (Sale <> '') and not Sale.Contains('localhost') and not Sale.Contains('/lfs'), Sale);
        Di('rechazo antes de batch y objeto', (Hits = nil) and (Got <> Sha256De(Datos[0])), Junta(Hits));
      end;
    end;
    Golpes := nil;
    Dest := Jaula + '\clone-ok';
    var Sale := Cambia(Dest, 'future');
    Di('switch descarga segundo objeto real', Sale.StartsWith('exit=0') and (Huella(Dest + '\DUMMY.bin') = Sha256De(Datos[1])), Sale);
    Di('switch mantiene endpoint juzgado', (TomaGolpes <> nil) and DelPermitido(TomaGolpes), Junta(TomaGolpes));
    // El nuevo fichero no puede decidir el endpoint de la siguiente llamada.
    Sale := Cambia(Dest, 'future');
    Di('nuevo .lfsconfig se juzga de nuevo', Es(Sale, SR_GIT_LFS_ENDPOINT_FMT), Sale);
    // Precedencia real: trabajo > indice > HEAD, sin descargar objetos.
    var LfsPath := Dest + '\.lfsconfig';
    EscribeCrudo(LfsPath, '[lfs]'#10' url = ' + Host + '/lfs'#10);
    Di('fichero permitido prevalece sobre HEAD excluido', Cambia(Dest, 'future').StartsWith('exit=0'));
    Raw(['add', '.lfsconfig'], Dest);
    Borra(LfsPath);
    Di('indice permitido prevalece sobre HEAD excluido', Cambia(Dest, 'future').StartsWith('exit=0'));
    Raw(['rm', '--cached', '-q', '.lfsconfig'], Dest);
    Sale := Cambia(Dest, 'future');
    Di('sin fichero ni indice se juzga HEAD', Es(Sale, SR_GIT_LFS_ENDPOINT_FMT), Sale);
    var ElRepo := Jaula + '\ok';
    Raw(['config', 'lfs.url', Fuera + '/lfs'], ElRepo);
    Sale := Cambia(ElRepo, 'main');
    Di('local lfs.url usa la misma puerta', Es(Sale, SR_GIT_LFS_ENDPOINT_FMT), Sale);
    Raw(['config', 'lfs.url', Host + '/lfs'], ElRepo);
    Di('control local lfs.url permitido', Cambia(ElRepo, 'main').StartsWith('exit=0'));
    Raw(['config', 'remote.origin.lfsurl', Fuera + '/lfs'], ElRepo);
    Sale := Cambia(ElRepo, 'main');
    Di('remote.*.lfsurl tambien usa hosts', Es(Sale, SR_GIT_LFS_ENDPOINT_FMT) and Sale.Contains('origin'), Sale);
    Raw(['config', '--unset', 'remote.origin.lfsurl'], ElRepo);
    Raw(['config', 'extensions.worktreeConfig', 'true'], ElRepo);
    EscribeCrudo(ElRepo + '\.git\config.worktree', '[lfs]'#10' url = ' + Fuera + '/lfs'#10);
    Sale := Cambia(ElRepo, 'main');
    Di('worktree lfs.url tambien usa hosts', Es(Sale, SR_GIT_LFS_ENDPOINT_FMT), Sale);
    Di('servidor vivo', not Fallo(Llama('delphi_list', ['root', Jaula])));
  finally
    Cierra(Srv);
    Http.Free;
  end;
  Recoge;
  Di('BASE borrada con el exe', not Existe(Base));
end;

procedure TGitLfs118.Mide;
begin
  Datos := ['', ''];
  for var I := 1 to 4096 do
  begin
    Datos[0] := Datos[0] + 'DUMMY LFS real'#10;
    Datos[1] := Datos[1] + 'DUMMY LFS future'#10;
  end;
  Pasada(False);
  // la otra variante, en la misma carpeta (en Python, otro proceso)
  Prefijo := 'smudge por fichero: ';
  var Entera_ := False;
  try
    Pasada(True);
    Entera_ := True;
  finally
    Di('la variante corrio entera', Entera_);
  end;
end;

initialization
  Apunta('git_lfs_118', 'git LFS 118', TGitLfs118);

end.
