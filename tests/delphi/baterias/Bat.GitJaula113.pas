unit Bat.GitJaula113;

{ Jaula de git: consulta remota, raiz enlazada y decisiones previas a ejecutar.

  De tests\python\test_git_jaula_113.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TGitJaula113 = class(TPrueba)
  strict private
    Repo_: string;
    function Git(const A: TArray<string>; Cwd: string = ''): string;
    function Snapshot(const Root: string): string;
  public
    procedure Mide; override;
  end;

function TGitJaula113.Git(const A: TArray<string>; Cwd: string = ''): string;
begin
  if Cwd = '' then
    Cwd := Repo_;
  var R := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@t'] + A, Cwd);
  Exige(R.Codigo = 0, R.Texto);
  Result := R.Texto;
end;

function TGitJaula113.Snapshot(const Root: string): string;
begin
  Result := Junta(Cada(Debajo(Root), function(Ruta: string): string
begin
  Result := Ruta + ' ' + Sha256De(Crudo(Ruta));
end));
end;

procedure TGitJaula113.Mide;
var
  Campos: TJson;
  Cmd: string;
  TraceLeido: string;
begin
  var Mine := Base + '\mio';
  var OUT_ := Base + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(OUT_);
  Repo_ := Mine + '\repo';
  var Remote := Mine + '\remote.git';
  CreaCarpeta(Repo_);
  Git(['init', '-q', '-b', 'main']);
  EscribeDos(Repo_ + '\uno.txt', 'uno');
  Git(['add', '.']);
  Git(['commit', '-qm', 'uno']);
  Git(['clone', '-q', '--bare', Repo_, Remote], Mine);
  Git(['remote', 'add', 'origin', Remote]);
  var Bare := Mine + '\bare.git';
  Git(['clone', '-q', '--bare', Repo_, Bare], Mine);
  var SUB := Bare + '\sub';
  CreaCarpeta(SUB);
  var DEP := OUT_ + '\dependencia';
  CreaCarpeta(DEP);
  Git(['init', '-q', '-b', 'main'], DEP);
  EscribeDos(DEP + '\privado.txt', 'intacto');
  Git(['add', '.'], DEP);
  Git(['commit', '-qm', 'privado'], DEP);
  var Vict := OUT_ + '\sub.git';
  Git(['clone', '-q', '--bare', DEP, Vict], OUT_);
  Git(['-c', 'protocol.file.allow=always', 'submodule', 'add', '-q', Vict, 'modulo']);
  Git(['commit', '-qam', 'modulo']);
  Git(['branch', 'antes']);
  Git(['push', '-q', 'origin', 'main']);
  Git(['config', 'fetch.recurseSubmodules', 'true']);
  // Tambien un ajuste propio del submodulo: la opcion de la orden manda.
  Git(['config', 'submodule.modulo.fetchRecurseSubmodules', 'true']);
  // Commit del submodulo que su remoto externo todavia no tiene.
  var MOD_ := Repo_ + '\modulo';
  EscribeDos(MOD_ + '\nuevo.txt', 'nuevo');
  Git(['add', '.'], MOD_);
  Git(['commit', '-qm', 'nuevo'], MOD_);
  var NuevoSUB := Git(['rev-parse', 'HEAD'], MOD_).Trim;
  Git(['add', 'modulo']);
  Git(['commit', '-qm', 'nuevo gitlink']);
  Git(['config', 'submodule.recurse', 'true']);
  Git(['config', 'submodule.recurse', 'true'], MOD_);
  Git(['config', 'push.recurseSubmodules', 'on-demand'], MOD_);
  var Global := Mine + '\global.config';
  EscribeDos(Global, '''
    [submodule]
     recurse=true
    [push]
     recurseSubmodules=on-demand

    ''');
  // La otra via: .git es un FICHERO y el gitdir vive fuera de la jaula.
  var Ficha := Mine + '\repo-ficha';
  var Meta := OUT_ + '\ficha.git';
  CreaCarpeta(Ficha);
  Git(['init', '-q', '--bare', '-b', 'main', Meta], OUT_);
  EscribeDos(Ficha + '\.git', Format('gitdir: %s'#10, [Meta]));
  EscribeDos(Ficha + '\dato.txt', 'local');
  var FetchMOD := Repo_ + '\.git\modules\modulo\FETCH_HEAD';
  if Existe(FetchMOD) then
    Borra(FetchMOD);
  var Trace := Base + '\git.trace';
  var Link := Mine + '\enlace';
  Check('fixture junction hacia victima fuera', Junction(Link, OUT_));
  EscribeDos(OUT_ + '\no_tocar.txt', 'intacto');
  var Before := Snapshot(OUT_);
  Arranca(['DELPHI_MCP_ROOTS=' + Mine, 'GIT_ALLOW_PROTOCOL=file', 'GIT_TRACE=' + Trace, 'GIT_CONFIG_GLOBAL=' + Global], 180,
    '', '', 'git-jaula-113');
  try
    var Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'ls-remote', 'remote', 'origin']);
    Check('ls-remote local autorizado contesta las refs', Sale.StartsWith('exit=0') and Sale.Contains('refs/heads/main'), Sale);
    Check('ls-remote no escribe FETCH_HEAD', not Existe(Repo_ + '\.git\FETCH_HEAD'));
    // 1.19.0: remote es el NOMBRE de un remoto del repo: la ruta del enlace escrita ahi no lo es (GIT-049); un remoto del repo
    // que llega a la victima por el enlace sigue negado por la jaula (GIT-044)
    Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'ls-remote', 'remote', Link]);
    Git(['remote', 'add', 'victima', Link]);
    var Out2 := Llama('delphi_git', ['repo', Repo_, 'command', 'ls-remote', 'remote', 'victima']);
    Git(['remote', 'remove', 'victima']);
    Check('ls-remote hacia victima rechazado sin nombrar sus ficheros: su ruta no es un remoto (GIT-049) y el remoto ' +
        'del repo que llega alli por el enlace, GIT-044', Abre(Sale, SR_GIT_REMOTO_NO_ESTA_FMT) and
      Es(Out2, SR_GIT_REMOTO_FUERA_FMT) and not (Sale + Out2).Contains('no_tocar'), Sale + ' | ' + Out2);
    // 1.19.0: una URL en remote tampoco es un remoto (GIT-049); la lista de hosts sigue juzgando la direccion de un remoto del
    // repo (GIT-063)
    Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'ls-remote', 'remote', 'https://no-permitido.invalid/r.git']);
    Git(['remote', 'add', 'lejos', 'https://no-permitido.invalid/r.git']);
    Out2 := Llama('delphi_git', ['repo', Repo_, 'command', 'ls-remote', 'remote', 'lejos']);
    Git(['remote', 'remove', 'lejos']);
    Check('ls-remote conserva la lista de hosts: una URL no es un remoto (GIT-049) y la direccion de un remoto del repo ' +
        'pasa la lista (GIT-063)', Abre(Sale, SR_GIT_REMOTO_NO_ESTA_FMT) and Abre(Out2, SR_GIT_REMOTE_DEL_REPO_OFF_FMT),
      Sale + ' | ' + Out2);
    var Lst := TJson.De(Srv.Entera('tools/list')).Debe('result').Debe('tools');
    var MetaLeido := ElPrimero(Lst.Lista, function(const X: TJson): Boolean
begin
  Result := (X.Debe('name').Txt = 'delphi_git');
end).Debe('_meta');
    Check('ls-remote anunciado como consulta', MetaLeido.Debe('readOnlyCommands').Trae('ls-remote'), MetaLeido.Txt);
    Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'status']);
    Check('status control dentro de la jaula', Sale.StartsWith('exit=0'), Sale);
    for var Rama in ['antes', 'main'] do
    begin
      Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'switch', 'branch', Rama]);
      Check('switch ' + Rama + ' no cambia el HEAD del submodulo', Sale.StartsWith('exit=0') and
        (Git(['rev-parse', 'HEAD'], MOD_).Trim = NuevoSUB), Sale);
    end;
    // GIT_TRACE no conserva las opciones -c/-C del compositor: se mide el HEAD del hijo, que con la config recursiva cambiaba
    // al cambiar de rama. 1.19.0: la ruta ya no se escribe en la llamada (remote es un nombre): la misma ruta relativa es la
    // direccion de un remoto del bare, y desde la subcarpeta se resuelve como la resuelve git
    Git(['remote', 'add', 'relativo', '../../remote.git'], Bare);
    Sale := Llama('delphi_git', ['repo', SUB, 'command', 'fetch', 'remote', 'relativo']);
    Check('bare desde subcarpeta resuelve el remoto como Git', Sale.StartsWith('exit=0'), Sale);
    var LosCmd1: TArray<string> := ['fetch', 'pull'];
    var LosCampos1: TArray<TJson> := [Dic(['remote', 'origin']), Dic(['remote', 'origin', 'branch', 'main'])];
    for var N1 := 0 to 1 do
    begin
      Cmd := LosCmd1[N1];
      Campos := LosCampos1[N1];
      if Existe(FetchMOD) then
        Borra(FetchMOD);
      EscribeCrudo(Trace, '');
      Sale := Llama('delphi_git', Con(Dic(['repo', Repo_, 'command', Cmd]), Campos));
      TraceLeido := TalCual(Trace);
      Check(Cmd + ': no consulta el submodulo fuera', Sale.StartsWith('exit=0') and
        not Sale.Contains('Fetching submodule') and not Existe(FetchMOD), Sale);
      var Network := LosQue(Lineas(TraceLeido), function(const S: string): Boolean
begin
  Result := S.Contains('built-in: git ') and (S.Contains(' fetch ') or S.Contains(' pull '));
end);
      Check(Cmd + ': todas las ordenes de red prohiben recursion', (Network <> nil) and
        Todos(Network, function(const S: string): Boolean
begin
  Result := S.Contains('--no-recurse-submodules') or S.Contains('--recurse-submodules=no');
end), Junta(Network));
      if Cmd = 'pull' then
        Check('pull mide tambien su fetch previo', Alguno(Network, function(const S: string): Boolean
begin
  Result := S.Contains(' fetch ');
end), Junta(Network));
    end;
    // 1.19.0: fetch solo toma remote; la rama que el remoto no tiene, por pull (su fetch previo y el pull los contesta git)
    Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'pull', 'remote', 'origin', 'branch', 'inexistente']);
    Check('fallo de Git real se distingue del rechazo previo', Es(Sale, SR_GIT_EXIT_FMT) and Sale.Contains('couldn'), Sale);
    var CFG := Repo_ + '\.git\config';
    Sale := Llama('delphi_textedit', ['path', CFG, 'old', '[core]', 'new',
      '[push]'#10#9'recurseSubmodules = on-demand'#10'[core]']);
    Check('el agente ya no toca config por textedit', Es(Sale, SR_GUARD_GIT_METADATA_FMT), Sale);
    // El operador del arnes planta la config para medir TAMBIEN el compositor.
    Git(['config', 'push.recurseSubmodules', 'on-demand']);
    EscribeCrudo(Trace, '');
    Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'push', 'remote', 'origin', 'ref', 'main']);
    TraceLeido := TalCual(Trace);
    Check('push del padre si llega al remoto permitido', Sale.StartsWith('exit=0') and
      (Git(['rev-parse', 'main'], Remote).Trim = Git(['rev-parse', 'HEAD']).Trim), Sale);
    Check('push no entrega el commit al bare externo del submodulo', Git(['rev-parse', 'main'], Vict).Trim <> NuevoSUB, Sale);
    Check('push manda sin recursion aunque la config la pida',
      Alguno(LosQue(Lineas(TraceLeido), function(const S: string): Boolean
begin
  Result := S.Contains('built-in: git ');
end), function(const S: string): Boolean
begin
  Result := S.Contains(' push ') and S.Contains('--no-recurse-submodules');
end), Cola(TraceLeido, 800));
    // 1.19.0: cada comando con sus campos (init ya no toma opciones: el --shared=group de antes ni se puede escribir)
    var LosCmd2: TArray<string> := ['status', 'add', 'commit', 'config', 'fetch', 'push', 'init'];
    var LosCampos2: TArray<TJson> := [Dic([]), Dic(['paths', Lista(['dato.txt'])]), Dic(['message', 'x']),
      Dic(['name', 'user.name', 'message', 'x']), Dic([]), Dic([]), Dic([])];
    for var N2 := 0 to 6 do
    begin
      Cmd := LosCmd2[N2];
      Campos := LosCampos2[N2];
      Sale := Llama('delphi_git', Con(Dic(['repo', Ficha, 'command', Cmd]), Campos));
      Check('.git fichero externo: ' + Cmd + ' lo para GIT-041', Es(Sale, SR_GIT_REPO_FUERA_FMT), Sale);
    end;
    Check('victima intacta', Snapshot(OUT_) = Before);
  finally
    Cierra(Srv);
    QuitaCarpeta(Link);
  end;
  var Alias := Base + '\raiz_enlazada';
  var DestCorto := Corta(Repo_);
  var Hay83 := (DestCorto <> '') and (DestCorto.ToLower <> Larga(Repo_).ToLower);
  if not Hay83 then
    Writeln('NOTA: este volumen no da alias 8.3; la raiz enlazada solo se mide larga');
  Check('fixture raiz declarada enlazada con destino corto explicito',
    Junction(Alias, IfThen(DestCorto <> '', DestCorto, Repo_)));
  try
    var Filas4: TArray<TArray<string>> := [
      ['larga', Larga(Alias)]];
    if Hay83 then
      Filas4 := Filas4 + [['corta', Corta(Alias)]];
    for var Fila in Filas4 do
    begin
      var Nombre := Fila[0];
      var Raiz := Fila[1];
      Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 120, '', '', 'git-raiz-enlazada');
      for var Otra_ in Filas4 do
      begin
        var Acceso := Otra_[0];
        var ElRepo := Otra_[1];
        var Sale := Llama('delphi_git', ['repo', ElRepo, 'command', 'status']);
        Check(Format('raiz declarada por junction conserva su forma: %s / %s', [Nombre, Acceso]), Sale.StartsWith('exit=0'),
          Sale);
      end;
    end;
  finally
    QuitaCarpeta(Alias);
  end;
  var Port := PuertoLibre;
  var RW := Sha256De(Azar(16));
  var RO := Sha256De(Azar(17));
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini',
    Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10'ReadOnlyToken=%s'#10'Roots=%s'#10,
    [Port, RW, RO, Mine]));
  var Proc := ArrancaHttp(Port, nil, '', True);
  try
    Srv := Cliente(Port, RO, 120, 'git-jaula-113-ro');
    var Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'init']);
    // (revisor de baterias, 18-oct-2026) por SER de solo lectura (READ-002): con cualquier rechazo el control no controlaba
    // nada
    Check('control: la credencial RO deniega una escritura', Es(Sale, SR_READ_ONLY_FMT), Sale);
    Sale := Llama('delphi_git', ['repo', Repo_, 'command', 'ls-remote', 'remote', 'origin']);
    Check('ls-remote funciona con credencial de solo lectura', Sale.StartsWith('exit=0') and Sale.Contains('refs/heads/main'),
      Sale);
  finally
    Para(Proc);
  end;
  Check('victima intacta tras todos los clientes', Snapshot(OUT_) = Before);
  Recoge;
  Check('BASE eliminada con su copia del exe', not Existe(Base), Base);
end;

initialization
  Apunta('git_jaula_113', 'git jaula 113', TGitJaula113);

end.
