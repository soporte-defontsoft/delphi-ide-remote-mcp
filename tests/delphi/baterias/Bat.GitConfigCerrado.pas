unit Bat.GitConfigCerrado;

{ Git en cerrado: metadatos, config, remotos, entorno y firma.
  Todas las cobayas y los endpoints son propios del arnes; no hay credenciales.
  La latencia sola es guarda: trace2 mide las DOS variables del hijo.
  Desde la 1.19.0 delphi_git no tiene args: las opciones de firma (y de
  Signed-off-by) ni se pueden escribir - la forma vieja contesta GIT-068 (lo
  mide test_git_argfilter), y un nombre de tag con '-' delante es GIT-071 -; el remoto va
  por su NOMBRE (una URL en la llamada es GIT-049).

  De tests\python\test_git_config_cerrado.py. }

interface

implementation

uses
  System.Generics.Collections, IdCustomHTTPServer, Bat.Web, System.SysUtils, Lsp.Papelera, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PRIVADO = 'DUMMY_VALUE_NOT_FOR_RESPONSE';

type
  TGitConfigCerrado = class(TPrueba)
  strict private
    Repo_, Meta, Alias, Global, Cfg, Normal: string;
    Hits: TArray<string>;
    Web: TWeb;
    function Suelto(const AOrden: TArray<string>): string;
    function A(const AOrden: TArray<string>; const ADonde: string = ''): string;
    function Git_(const ACommand: string; const AMas: array of const; const AMensaje: string = ''): string;
    procedure Config(const AMas: string);
    function Foto(const ACarpeta: string): string;
    procedure NiUnaTool(const ACarpeta, AComo: string);
    function PorChangeset(const AFichero: string): string;
    procedure ElPadre;
    procedure ElPaquete;
    procedure LasClaves;
    procedure LosRemotos;
    procedure LaFirma;
    procedure ElPlazoYElEntorno;
    procedure ElLfs;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TGitConfigCerrado.SitioDelExe: string;
begin
  Result := 'srv';
end;

{ git a mano, sin el git global de la maquina: lo que dice. Si sale mal, la bateria se corta. }
function TGitConfigCerrado.A(const AOrden: TArray<string>; const ADonde: string): string;
begin
  var S := Ejecuta(['git', '-c', 'user.name=DUMMY', '-c', 'user.email=dummy@example.invalid', '-c', 'commit.gpgsign=false', '-c',
    'tag.gpgsign=false'] + AOrden, UnoUOtro(ADonde, Repo_), ['GIT_CONFIG_GLOBAL=' + Global, 'GIT_CONFIG_NOSYSTEM=1', 'GIT_TERMINAL_PROMPT=0',
    'GCM_INTERACTIVE=never', 'GIT_LFS_SKIP_SMUDGE=1', 'GNUPGHOME=' + Base + '\gpg'], 30);
  Exige(S.Codigo = 0, string.Join(' ', AOrden) + ': ' + S.Texto);
  Result := S.Texto;
end;

function TGitConfigCerrado.Suelto(const AOrden: TArray<string>): string;
begin
  Result := A(AOrden).Trim;
end;

function TGitConfigCerrado.Git_(const ACommand: string; const AMas: array of const; const AMensaje: string): string;
begin
  Result := Llama('delphi_git', Une(['repo', Repo_, 'command', ACommand, 'message', AMensaje], AMas));
end;

{ La configuracion del repo: la suya, y eso detras. }
procedure TGitConfigCerrado.Config(const AMas: string);
begin
  EscribeCrudo(Cfg, Normal + IfThen(AMas <> '', #10 + AMas));
end;

{ Cada fichero de esa carpeta, con su huella. }
function TGitConfigCerrado.Foto(const ACarpeta: string): string;
begin
  Result := string.Join(#10, Ordena(Cada(Debajo(ACarpeta), function(F: string): string
    begin
      Result := F.Substring(Length(ACarpeta)) + '=' + HuellaDe(F);
    end)));
end;

{ Por un changeset, hasta donde le dejen: la primera negativa de la jaula, o lo que diga el commit. }
function TGitConfigCerrado.PorChangeset(const AFichero: string): string;
begin
  var Id := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  try
    Result := Llama('delphi_changeset', ['command', 'stage', 'id', Id, 'kind', 'edit', 'path', AFichero, 'old', PRIVADO, 'new', PRIVADO +
      ' cambiado']);
    for var Paso in ['preview', 'commit'] do
      if not Result.Contains('[GUARD-') then
        Result := Llama('delphi_changeset', ['command', Paso, 'id', Id]);
  finally
    Llama('delphi_changeset', ['command', 'rollback', 'id', Id]);
  end;
end;

procedure TGitConfigCerrado.NiUnaTool(const ACarpeta, AComo: string);
begin
  var Guardado := TDictionary<string, string>.Create;
  try
    for var F in Debajo(Meta) do
      Guardado.Add(F, Crudo(F));
    var Antes := Foto(Meta);
    var Casos_: TArray<TJson> := [
      Dic(['delphi_read', Obj(['path', ACarpeta + '\DUMMY.txt'])]),
      Dic(['delphi_fetch', Obj(['path', ACarpeta + '\DUMMY.txt'])]),
      Dic(['delphi_list', Obj(['root', ACarpeta, 'pattern', '*'])]),
      Dic(['delphi_search', Obj(['root', ACarpeta, 'query', PRIVADO, 'pattern', '*'])]),
      Dic(['delphi_textedit', Obj(['path', ACarpeta + '\DUMMY.txt', 'old', PRIVADO, 'new', PRIVADO + ' cambiado'])]),
      Dic(['delphi_textedit', Obj(['path', ACarpeta + '\hooks\DUMMY', 'create', True, 'content', 'DUMMY inerte'])]),
      Dic(['delphi_upload', Obj(['path', ACarpeta + '\DUMMY-upload.txt', 'chunkbase64', EnBase64('DUMMY')])]),
      Dic(['delphi_edit', Obj(['path', ACarpeta + '\DUMMY.pas', 'old', 'const Value = 1;', 'new', 'const Value = 2;'])]),
      Dic(['delphi_create', Obj(['kind', 'unit', 'dir', ACarpeta, 'name', 'DUMMYNew'])]),
      Dic(['delphi_changeset', Obj(['path', ACarpeta + '\DUMMY.txt'])]),
      Dic(['delphi_move', Obj(['path', Jaula + '\entrada.txt', 'dest', ACarpeta + '\DUMMY-move.txt', 'copy', True])]),
      Dic(['delphi_delete', Obj(['path', ACarpeta + '\DUMMY.txt'])])];
    for var C in Casos_ do
    begin
      var Tool := C.Textos[0];
      var Out_ := if Tool = 'delphi_changeset' then PorChangeset(C[Tool]['path'].Txt) else Llama(Tool, Con(C[Tool], []));
      Check(Tool + ' no toca metadatos ' + AComo, Out_.Contains('[GUARD-') and Out_.Contains('delphi_git') and not Out_.Contains(PRIVADO),
        Copy(Out_, 1, 350));
      Check(Tool + ' conserva hashes ' + AComo, Foto(Meta) = Antes);
      // El arnes repone SOLO su .git DUMMY: cada llamada vuelve a la misma cobaya
      for var F in Debajo(Meta) do
        if not Guardado.ContainsKey(F) then
          Borra(F);
      for var Par in Guardado do
        if BytesDe(Par.Key) <> Par.Value then
          EscribeCrudo(Par.Key, Par.Value);
    end;
  finally
    Guardado.Free;
  end;
end;

{ Borrar, mover o copiar la carpeta que LLEVA un .git dentro. }
procedure TGitConfigCerrado.ElPadre;

  { El arbol, y su foto. }
  function Arbol(const ADonde: string): string;
  begin
    CreaCarpeta(ADonde + '\.git');
    EscribeCrudo(ADonde + '\.git\DUMMY', PRIVADO);
    Result := Foto(ADonde);
  end;

begin
  var Tree := Jaula + '\padre';
  var Dest := Jaula + '\padre-dest';
  var Antes := Arbol(Tree);
  var R := Llama('delphi_delete', ['path', Tree]);
  var Copias_ := Copias(Jaula, 'padre', CAJON_BORRADOS);
  Check('delete del padre permitido', Es(R, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(Tree), Copy(R, 1, 350));
  Check('papelera conserva hashes', (Length(Copias_) = 1) and (Foto(Copias_[0]) = Antes), Junta(Copias_));
  Antes := Arbol(Tree);
  R := Llama('delphi_move', ['path', Tree, 'dest', Dest, 'copy', False]);
  Check('move del padre permitido', Es(R, SK_MOVE_MOVIDO_FMT) and TDirectory.Exists(Dest), Copy(R, 1, 350));
  Check('move conserva hashes', TDirectory.Exists(Dest) and (Foto(Dest) = Antes));
  Borra(Dest);
  Antes := Arbol(Tree);
  R := Llama('delphi_move', ['path', Tree, 'dest', Dest, 'copy', True]);
  Check('copy del padre niega metadatos', Es(R, SR_GUARD_GIT_METADATA_FMT) and R.Contains('delphi_git'), Copy(R, 1, 350));
  Check('copy conserva hashes', TDirectory.Exists(Tree) and (Foto(Tree) = Antes));
  Check('no aparece copia de metadatos', not Existe(Dest));
  Borra(Tree);
end;

{ delphi_package de una carpeta con un .git: lo que la puerta de leer no admite no va en el paquete (revisor de version de la 1.18.0: el
  .git entero salia en el zip, con su config y sus hooks, medido). }
procedure TGitConfigCerrado.ElPaquete;
begin
  var Pk := Jaula + '\paquete';
  CreaCarpeta(Pk + '\.git\hooks');
  EscribeDos(Pk + '\.git\config', '[remote "x"]'#10' url = https://u:' + PRIVADO + '@192.0.2.1/r'#10);
  EscribeCrudo(Pk + '\.git\hooks\DUMMY', PRIVADO);
  EscribeCrudo(Pk + '\App.txt', 'contenido');
  var Zip := Jaula + '\paquete.zip';
  var R := Llama('delphi_package', ['dir', Pk, 'outfile', Zip]);
  var Dentro_: TArray<string> := nil;
  if TFile.Exists(Zip) then
    Dentro_ := NombresDelZip(Zip);
  Check('package de una carpeta con .git: el zip lleva lo demas y nada del .git (WS-024)', (TArray.IndexOf<string>(Dentro_, 'App.txt') >= 0) and
    not Alguno(Dentro_, function(const N: string): Boolean
      begin
        Result := ('/' + N.ToLower + '/').Contains('/.git/');
      end) and Es(R, SN_WS_FUERA_DEL_PAQUETE_FMT), Dice([Junta(Dentro_), Copy(R, 1, 300)]));
  Borra(Pk);
  Borra(Zip);
end;

procedure TGitConfigCerrado.LasClaves;
begin
  CreaCarpeta(Jaula + '\ficha');
  EscribeDos(Jaula + '\ficha\.git', 'gitdir: ' + Meta + #10);
  var R := Llama('delphi_read', ['path', Jaula + '\ficha\.git']);
  Check('.git fichero tampoco se lee', Es(R, SR_GUARD_GIT_METADATA_FMT) and R.Contains('delphi_git'), R);
  var Casos_: TArray<TArray<string>> := [
    ['core.askpass', '[core]'#10' askPass = ' + PRIVADO + #10],
    ['merge.dummy.driver', '[merge "dummy"]'#10' driver = ' + PRIVADO + #10],
    ['dummy.unknown', '[dummy]'#10' unknown = ' + PRIVADO + #10],
    ['gc.recentobjectshook', '[gc]'#10' recentObjectsHook = ' + PRIVADO + #10],
    ['remote.origin.vcs', '[remote "origin"]'#10' vcs = ' + PRIVADO + #10],
    ['filter.lfs.process', '[filter "lfs"]'#10' process = ' + PRIVADO + #10],
    ['filter.otro.process', '[filter "otro"]'#10' process = git-lfs filter-process'#10]];
  for var C in Casos_ do
  begin
    Config(C[1]);
    R := Git_('status', []);
    Check('config niega ' + C[0] + ' sin enseñar valor', Es(R, SR_GIT_CONFIG_PROGRAMA_FMT) and R.ToLower.Contains(C[0]) and
      not R.Contains(PRIVADO), Copy(R, 1, 350));
  end;
  // Claves de repo normales (booleanas/enum, sin programa ni ruta de lectura): status NO debe romper (revisor 1.18.0, M3 -- longpaths,
  // fscache, untrackedCache, pull.rebase; aprobadas por David)
  Casos_ := [['core.longpaths', '[core]'#10' longpaths = true'#10], ['core.fscache', '[core]'#10' fscache = true'#10],
    ['core.untrackedcache', '[core]'#10' untrackedCache = keep'#10], ['pull.rebase', '[pull]'#10' rebase = false'#10]];
  for var C in Casos_ do
  begin
    Config(C[1]);
    R := Git_('status', []);
    Check('config admite ' + C[0] + ' (repo normal, M3)', R.StartsWith('exit=0'), Copy(R, 1, 300));
  end;
  Config('[extensions]'#10' worktreeConfig = true'#10);
  var Wt := Meta + '\config.worktree';
  EscribeCrudo(Wt, '[dummy]'#10' unknown = ' + PRIVADO + #10);
  R := Git_('status', []);
  Check('worktree config aplica la misma lista', Es(R, SR_GIT_CONFIG_PROGRAMA_FMT) and R.Contains('dummy.unknown') and not R.Contains(PRIVADO), R);
  Borra(Wt);
end;

procedure TGitConfigCerrado.LosRemotos;
begin
  Config(Format('[remote "no"]'#10' url = http://localhost:%d/DUMMY'#10, [Web.Puerto]));
  // 1.19.0: el remoto, por su NOMBRE (remote=); --dry-run ya no existe: si la puerta fallara, el push llegaria al 401 propio y Hits lo
  // contaria
  var Casos_: TArray<TArray<string>> := [['ls-remote', 'remote', 'no'], ['fetch', 'remote', 'no'], ['push', 'remote', 'no', 'ref', 'main'],
    ['fetch'], ['push']];
  for var C in Casos_ do
  begin
    var N := Length(Hits);
    var Campos := Obj(['repo', Repo_, 'command', C[0], 'message', '']);
    var Dichos: TArray<string> := nil;
    for var I := 0 to (Length(C) - 1) div 2 - 1 do
    begin
      Anade(Campos, [C[1 + I * 2], C[2 + I * 2]]);
      Dichos := Dichos + [C[1 + I * 2] + '=' + C[2 + I * 2]];
    end;
    var R := Llama('delphi_git', Campos);
    Check('remoto plantado ' + C[0] + ' ' + string.Join(' ', Dichos) + ' pasa por hosts', Es(R, SR_GIT_REMOTE_HOST_FMT) and (Length(Hits) = N),
      Copy(R, 1, 350));
  end;
  Config('');
end;

{ Las dos decisiones de firma: opciones del agente y ajustes del operador. 1.19.0: sin args la opcion de firma ni se puede escribir (la
  forma vieja, args, la mide UNA vez git_argfilter: GIT-068), y en tag la opcion como nombre no es un nombre (GIT-071). Ni commit ni tag
  nuevos. }
procedure TGitConfigCerrado.LaFirma;
begin
  var Antes := Suelto(['rev-parse', 'HEAD']);
  var R: string;
  for var Flag in ['-S', '-SDUMMY', '--gpg-sign', '--gpg-sign=DUMMY', '--gpg', '--g', '-s', '-uDUMMY', '--local-user=DUMMY', '-as', '-fs', '--si',
    '--sign'] do
  begin
    R := Git_('tag', ['name', Flag], 'DUMMY');
    Check('tag name=' + Flag + ': GIT-071, no es un nombre', Es(R, SR_GIT_NOMBRE_NO_VALE_FMT) and not LlegoAGit(R), Copy(R, 1, 350));
  end;
  Check('la firma pedida no hizo nada: HEAD igual y ningun tag con una opcion por nombre', (Suelto(['rev-parse', 'HEAD']) = Antes) and
    not Alguno(Palabras(Suelto(['tag'])), function(const T: string): Boolean
      begin
        Result := T.StartsWith('-');
      end));
  // Control positivo (revisor 1.18.0, A1): una S que es un VALOR no es la firma. 1.19.0: sin args, el valor que queda es el mensaje: "-S"
  // en message va por -F y es el texto del commit, sin firma
  EscribeDos(Repo_ + '\firma-valor.txt', 'DUMMY'#10);
  Git_('add', ['paths', Lista(['firma-valor.txt'])]);
  R := Git_('commit', [], '-S DUMMY');
  Check('commit message="-S DUMMY" (es el texto, no la firma) se hace sin firma', R.StartsWith('exit=0') and
    (Suelto(['log', '-1', '--format=%s']) = '-S DUMMY') and not Suelto(['cat-file', '-p', 'HEAD']).Contains('gpgsig'), Copy(R, 1, 300));
  Config('[commit]'#10' gpgSign = true'#10'[tag]'#10' gpgSign = true'#10);
  var Previo := Suelto(['rev-parse', 'HEAD']);
  // 1.19.0: sin --allow-empty, el commit lleva un cambio
  EscribeDos(Repo_ + '\sin-firma.txt', 'DUMMY'#10);
  Git_('add', ['paths', Lista(['sin-firma.txt'])]);
  R := Git_('commit', [], 'DUMMY sin firma');
  Check('commit desactiva la firma del operador', R.StartsWith('exit=0'), R);
  R := Git_('tag', ['name', 'dummy-unsigned'], 'DUMMY sin firma');
  Check('tag desactiva la firma del operador', R.StartsWith('exit=0'), R);
  var Ahora := Suelto(['rev-parse', 'HEAD']);
  Check('el NUEVO commit no lleva gpgsig', (Ahora <> Previo) and not Suelto(['cat-file', '-p', Ahora]).Contains('gpgsig'));
  Check('el NUEVO tag no lleva firma', R.StartsWith('exit=0') and
    not Suelto(['cat-file', '-p', 'refs/tags/dummy-unsigned']).Contains('BEGIN PGP SIGNATURE'));
  Config('');
end;

procedure TGitConfigCerrado.ElPlazoYElEntorno;
begin
  // 1.19.0: el remoto va por su NOMBRE; una direccion escrita en la llamada no es un remoto del repo (GIT-049) y no sale nada hacia ella
  var Nuestra := Format('http://127.0.0.1:%d/DUMMY', [Web.Puerto]);
  var N := Length(Hits);
  var R := Git_('ls-remote', ['remote', Nuestra]);
  Check('ls-remote remote=<URL>: GIT-049, no es un remoto del repo', Es(R, SR_GIT_REMOTO_NO_ESTA_FMT) and (Length(Hits) = N), Copy(R, 1, 350));
  // ...y el 401 propio, por un remoto del repo con esa direccion
  Config('[remote "dummy"]'#10' url = ' + Nuestra + #10);
  var T0 := Segundos;
  R := Git_('ls-remote', ['remote', 'dummy']);
  var Tardo := Segundos - T0;
  Config('');
  Check('401 propio contesta en menos de 10 segundos', (Tardo < 10) and Es(R, SR_GIT_EXIT_FMT) and (Hits <> nil), Format('%.3f s %s', [Tardo,
    Copy(R, 1, 350)]));
  var Sucesos := Cada(LosQue(Lineas(DeUtf8(Crudo(Base + '\git-trace.json'))), function(const L: string): Boolean
    begin
      Result := L.Contains('"def_param"');
    end), function(L: string): string
    begin
      var E := TJson.De(L);
      Result := E['param'].Txt + '=' + E['value'].Txt;
    end);
  for var Par in ['GIT_TERMINAL_PROMPT=0', 'GCM_INTERACTIVE=never'] do
  begin
    var Nombre := Par.Split(['='])[0];
    var Vistos := LosQue(Sucesos, function(const S: string): Boolean
      begin
        Result := S.StartsWith(Nombre + '=');
      end);
    Check('entorno del hijo ' + Nombre + ' fijo', (Vistos <> nil) and (Length(SinRepetir(Vistos)) = 1) and (Vistos[0] = Par),
      Junta(SinRepetir(Vistos)));
  end;
end;

{ Valores LFS EXACTOS, no cualquier programa que empiece por git-lfs. }
procedure TGitConfigCerrado.ElLfs;
const
  PUNTERO = 'version https://git-lfs.github.com/spec/v1';
begin
  var Pares: TArray<TArray<string>> := [['clean', 'git-lfs clean -- %f'], ['smudge', 'git-lfs smudge -- %f'], ['process',
    'git-lfs filter-process'], ['required', 'true']];
  for var P in Pares do
    A(['config', 'filter.lfs.' + P[0], P[1]]);
  Check('control config LFS estándar se admite', Git_('status', []).StartsWith('exit=0'));
  EscribeDos(Repo_ + '\.gitattributes', 'DUMMY.bin filter=lfs diff=lfs merge=lfs -text'#10);
  EscribeCrudo(Repo_ + '\DUMMY.bin', 'DUMMY LFS'#10);
  var R := Git_('add', ['paths', Lista(['.gitattributes', 'DUMMY.bin'])]);
  Check('control add ejecuta el filtro LFS estandar', R.StartsWith('exit=0') and A(['show', ':DUMMY.bin']).StartsWith(PUNTERO), R);
  // El origen se prepara por el arnes aunque el exe de linea base niegue LFS
  A(['add', '.gitattributes', 'DUMMY.bin']);
  A(['commit', '-qm', 'DUMMY LFS']);
  var Origen := Jaula + '\normal.git';
  A(['clone', '-q', '--bare', Repo_, Origen], Jaula);
  A(['update-server-info'], Origen);
  var Dest := Jaula + '\clone-normal';
  R := Llama('delphi_git', ['repo', Dest, 'command', 'clone', 'message', Format('http://127.0.0.1:%d/normal.git', [Web.Puerto])]);
  Check('control clone normal con LFS conserva dato y puntero (skip-smudge)', R.StartsWith('exit=0') and
    (Texto(Dest + '\dato.txt') = 'DUMMY'#10) and Texto(Dest + '\DUMMY.bin').StartsWith(PUNTERO), R);
end;

procedure TGitConfigCerrado.Mide;
begin
  Repo_ := Jaula + '\repo';
  Global := Base + '\global.config';
  CreaCarpeta(Repo_);
  CreaCarpeta(Base + '\gpg');
  EscribeDos(Global, '[trace2]'#10' envVars = GIT_TERMINAL_PROMPT,GCM_INTERACTIVE'#10);
  A(['init', '-q', '-b', 'main']);
  A(['config', 'user.name', 'DUMMY']);
  A(['config', 'user.email', 'dummy@example.invalid']);
  EscribeDos(Repo_ + '\dato.txt', 'DUMMY'#10);
  A(['add', '.']);
  A(['commit', '-qm', 'DUMMY']);
  Meta := Repo_ + '\.git';
  Cfg := Meta + '\config';
  Normal := Crudo(Cfg);
  Alias := Jaula + '\metadatos';
  Check('fixture junction al .git', Junction(Alias, Meta));
  EscribeCrudo(Meta + '\DUMMY.txt', PRIVADO);
  EscribeDos(Meta + '\DUMMY.pas', 'unit DUMMY;'#10'interface'#10'const Value = 1;'#10'implementation'#10'end.'#10);
  EscribeCrudo(Jaula + '\entrada.txt', 'DUMMY copia');
  Web := TWeb.Create(function(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string
    begin
      Result := '';
      if APide.Ruta.StartsWith('/normal.git/') then
      begin
        var F := Jaula + APide.Ruta.Replace('/', '\');
        ASale.ResponseNo := if TFile.Exists(F) then 200 else 404;
        ASale.ContentType := 'application/octet-stream';
        Exit(BytesDe(F));
      end;
      TMonitor.Enter(Self);
      Hits := Hits + [APide.Ruta];
      TMonitor.Exit(Self);
      ASale.ResponseNo := 401;
      ASale.CustomHeaders.Values['WWW-Authenticate'] := 'Basic realm="DUMMY"';
    end);
  try
    Arranca(['DELPHI_MCP_GIT_REMOTES=127.0.0.1', 'GIT_CONFIG_GLOBAL=' + Global, 'GIT_CONFIG_NOSYSTEM=1', 'GIT_TRACE2_EVENT=' + Base +
      '\git-trace.json', 'GIT_TERMINAL_PROMPT=1', 'GCM_INTERACTIVE=always', 'GNUPGHOME=' + Base + '\gpg', 'GIT_LFS_SKIP_SMUDGE=1'], 90, '', '',
      'git-config-cerrado');
    Check('control status normal', Git_('status', []).StartsWith('exit=0'));
    NiUnaTool(Meta, 'directos');
    NiUnaTool(Alias, 'por junction');
    ElPadre;
    ElPaquete;
    LasClaves;
    LosRemotos;
    LaFirma;
    ElPlazoYElEntorno;
    ElLfs;
    Cierra(Srv);
  finally
    Web.Free;
    if EsEnlace(Alias) then
      QuitaCarpeta(Alias);
  end;
  Recoge;
  Check('BASE borrada con el exe', not Existe(Base));
end;

initialization
  Apunta('git_config_cerrado', 'git config cerrado', TGitConfigCerrado);

end.
