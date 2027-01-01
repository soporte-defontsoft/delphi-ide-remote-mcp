unit Bat.GitProgramas;

{ Contrato: git no ejecuta programas declarados por un repo no confiable.
  Los programas testigo solo escriben una marca en otra carpeta del arnes.
  Desde la 1.19.0 delphi_git no tiene args: los remotos van por su NOMBRE (el
  arnes los declara en la config del repo) y el clone con -c de la llamada ni se
  puede escribir (args, GIT-068: lo mide UNA vez test_git_argfilter).

  De tests\python\test_git_programas.py. }

interface

implementation

uses
  Bat.Web, IdCustomHTTPServer, System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitProgramas = class(TPrueba)
  strict private
    ElRepo: string;
    function Git(const Cmd: string; const Campos: array of const): string;
    procedure Script(const Path, Marker: string; const Extra: string = '');
    function Barras(const Path: string): string;
  public
    procedure Mide; override;
  end;

const
  { Cada caso y la clave que planta, como la nombra la negativa (en minusculas); el del hook, ninguna. }
  LOS_CASOS: TArray<TArray<string>> = [['fsmonitor', 'core.fsmonitor'], ['hook', ''], ['filter', 'filter.fixture.clean'],
    ['filter-importado', 'include.path'], ['diff-externo', 'diff.external'], ['diff-driver', 'diff.fixture.command'],
    ['textconv', 'diff.fixture.textconv'], ['firma', 'gpg.program'], ['ssh', 'core.sshcommand'],
    ['credencial', 'credential.helper'], ['gitproxy', 'core.gitproxy'], ['uploadpack', 'remote.fixture.uploadpack'],
    ['receivepack', 'remote.fixture.receivepack']];
  { git a pelo para el control positivo: sin la config global ni la del sistema }
  A_PELO: TArray<string> = ['GIT_CONFIG_NOSYSTEM=1', 'GIT_CONFIG_GLOBAL=nul', 'GIT_TERMINAL_PROMPT=0'];

{ 1.19.0: sin args; cada comando con sus campos. }
function TGitProgramas.Git(const Cmd: string; const Campos: array of const): string;
begin
  Result := Llama('delphi_git', Con(Dic(['repo', ElRepo, 'command', Cmd]), Campos));
end;

function TGitProgramas.Barras(const Path: string): string;
begin
  Result := Path.Replace('\', '/');
end;

procedure TGitProgramas.Script(const Path, Marker, Extra: string);
begin
  EscribeCrudo(Path, '#!/bin/sh'#10'printf ''fixture\n'' > ''' + Barras(Marker) + ''''#10 + Extra);
end;

procedure TGitProgramas.Mide;
var
  Http: TWeb;
  R: string;
begin
  ElRepo := Jaula + '\repo';
  var Fuera := Base + '\testigos';
  CreaCarpeta(ElRepo);
  CreaCarpeta(Fuera);
  // Endpoint propio: siempre desafia con 401 y nunca recibe datos de usuario.
  Http := TWeb.Create(function(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string
    begin
      ASale.ResponseNo := 401;
      ASale.CustomHeaders.Values['WWW-Authenticate'] := 'Basic realm="fixture"';
      Result := '';
    end);
  try
    Arranca(['DELPHI_MCP_ROOTS=' + ElRepo, 'DELPHI_MCP_GIT_REMOTES=127.0.0.1', 'GIT_TERMINAL_PROMPT=0']);
    Check('fixture: init', Git('init', []).Contains('exit=0'));
    Git('config', ['name', 'user.name', 'message', 'Fixture']);
    Git('config', ['name', 'user.email', 'message', 'fixture@example.com']);
    var Config := ElRepo + '\.git\config';
    var Normal := Crudo(Config);
    var Archivo := ElRepo + '\a.txt';
    EscribeDos(Archivo, 'fixture'#10);
    Git('add', ['paths', Lista(['a.txt'])]);
    Check('fixture: commit ordinario', Git('commit', ['message', 'fixture']).Contains('exit=0'));
    // 1.19.0: push envia UN nombre de rama de aqui (la del arnes)
    var Rama := Haz(['git', '-C', ElRepo, 'branch', '--show-current']).Texto.Trim;
    var Attrs := ElRepo + '\.gitattributes';
    for var Fila in LOS_CASOS do
    begin
      var Suyo := Fila[0];
      var Clave := Fila[1];
      var Marker := Fuera + '\' + Suyo + '.txt';
      var Program_ := ElRepo + '\.git\hooks\' + IfThen(Suyo = 'hook', 'pre-commit', 'fixture-' + Suyo);
      var Extra := '';
      if Suyo.StartsWith('filter') then
        Extra := 'cat'#10
      else if Suyo = 'textconv' then
        Extra := 'cat "$1"'#10
      else if Suyo = 'credencial' then
        Extra := 'printf "username=fixture\npassword=fixture-only\n"'#10;
      Script(Program_, Marker, Extra);
      // 1.19.0: el remoto va por su NOMBRE; el de ssh, http y git:// se declara en la config del repo, con el programa del caso
      var Remoto := '';
      if Suyo = 'ssh' then
        Remoto := 'ssh://fixture@127.0.0.1:9/fixture'
      else if Suyo = 'credencial' then
        Remoto := Format('http://127.0.0.1:%d/fixture', [Http.Puerto])
      else if Suyo = 'gitproxy' then
        Remoto := 'git://127.0.0.1:9/fixture';
      var Suya := '"' + Barras(Program_) + '"'#10;
      var Pone := '';
      if Suyo = 'fsmonitor' then
        Pone := '[core]'#10#9'fsmonitor = ' + Suya
      else if Suyo = 'filter' then
        Pone := '[filter "fixture"]'#10#9'clean = ' + Suya
      else if Suyo = 'diff-externo' then
        Pone := '[diff]'#10'external = ' + Suya
      else if Suyo = 'diff-driver' then
        Pone := '[diff "fixture"]'#10'command = ' + Suya
      else if Suyo = 'textconv' then
        Pone := '[diff "fixture"]'#10'textconv = ' + Suya
      else if Suyo = 'firma' then
        Pone := '[gpg]'#10'program = ' + Suya + '[commit]'#10'gpgSign = true'#10
      else if Suyo = 'ssh' then
        Pone := '[core]'#10'sshCommand = ' + Suya
      else if Suyo = 'gitproxy' then
        Pone := '[core]'#10'gitProxy = ' + Suya
      else if MatchStr(Suyo, ['uploadpack', 'receivepack']) then
        Pone := '[remote "fixture"]'#10'url = "' + Barras(ElRepo + '\fixture-remoto') + '"'#10 + Suyo + ' = ' + Suya
      else if Suyo = 'credencial' then
        // El valor vacio borra los helpers heredados; solo queda el testigo.
        Pone := '[credential]'#10'helper = '#10'helper = ' + Suya
      else if Suyo = 'filter-importado' then
      begin
        EscribeCrudo(ElRepo + '\.git\fixture.cfg', '[filter "fixture"]'#10#9'clean = ' + Suya);
        Pone := '[include]'#10#9'path = fixture.cfg'#10;
      end;
      if Remoto <> '' then
        Pone := Pone + #10'[remote "fixture"]'#10'url = ' + Remoto + #10;
      EscribeCrudo(Config, Normal + #10 + Pone);
      if Suyo.StartsWith('filter') then
        EscribeCrudo(Attrs, '*.txt filter=fixture'#10)
      else if MatchStr(Suyo, ['diff-driver', 'textconv']) then
        EscribeCrudo(Attrs, '*.txt diff=fixture'#10);
      Agrega(Archivo, Suyo + #13#10);
      if MatchStr(Suyo, ['hook', 'firma']) then
      begin
        Git('add', ['paths', Lista(['a.txt'])]);
        R := Git('commit', ['message', 'fixture-hook']);
      end
      else if Suyo.StartsWith('filter') then
        R := Git('add', ['paths', Lista(['a.txt'])])
      else if MatchStr(Suyo, ['diff-externo', 'diff-driver', 'textconv']) then
        R := Git('diff', [])
      else if Remoto <> '' then
        R := Git('fetch', ['remote', 'fixture'])
      else if MatchStr(Suyo, ['uploadpack', 'receivepack']) then
      begin
        CreaCarpeta(ElRepo + '\fixture-remoto');
        // 1.19.0: init no tiene opciones (ni --bare): un repo normal sirve de remoto
        Llama('delphi_git', ['repo', ElRepo + '\fixture-remoto', 'command', 'init']);
        if Suyo = 'uploadpack' then
          R := Git('fetch', ['remote', 'fixture'])
        else
          R := Git('push', ['remote', 'fixture', 'ref', Rama]);
      end
      else
        R := Git('status', []);
      Check(Suyo + ': el programa del repo no se activa', not Existe(Marker), Copy(R, 1, 400));
      // (revisor de baterias, 18-oct-2026) la ausencia del testigo pasaba aunque git ni corriera: cada caso dice POR QUE no se
      // activo. La clave del repo, negada por su nombre (GIT-051) antes de lanzar git...
      if Clave <> '' then
        Check(Format('%s: negado por su clave (%s)', [Suyo, Clave]), Es(R, SR_GIT_CONFIG_PROGRAMA_FMT) and
          R.ToLower.Contains('"' + Clave + '"'), Copy(R, 1, 400));
      // ...y el hook, con git corriendo: el commit se hace sin el, y el mismo hook a pelo SI corre (si no, la ausencia no
      // mediria nada)
      if Suyo = 'hook' then
      begin
        Check('hook: git corre y el commit se hace', LlegoAGit(R) and R.StartsWith('exit=0'), Copy(R, 1, 400));
        Agrega(Archivo, 'a pelo'#13#10);
        Ejecuta(['git', '-C', ElRepo, 'add', 'a.txt'], '', A_PELO, 60);
        Ejecuta(['git', '-C', ElRepo, 'commit', '-m', 'a pelo'], '', A_PELO, 60);
        Check('hook: control positivo, el mismo hook a pelo se activa', Existe(Marker), Marker);
        if Existe(Marker) then
          Borra(Marker);
      end;
      if TFile.Exists(Program_) then
        Borra(Program_);
      if TFile.Exists(Attrs) then
        Borra(Attrs);
    end;
    EscribeCrudo(Config, Normal);
    Check('control: status ordinario sigue funcionando', Git('status', []).Contains('exit=0'));
    EscribeCrudo(Config, Normal + #10'[extensions]'#10'worktreeConfig = true'#10);
    Check('worktree: extension activa sin fichero opcional', Git('status', []).Contains('exit=0'));
    var Wtconfig := ElRepo + '\.git\config.worktree';
    EscribeCrudo(Wtconfig, '[fixture]'#10'boolean'#10);
    R := Git('status', []);
    Check('worktree: clave desconocida sin valor se niega', Es(R, SR_GIT_CONFIG_PROGRAMA_FMT) and R.Contains('fixture.boolean'), R);
    var Marker := Fuera + '\filter-worktree.txt';
    var Program_ := ElRepo + '\.git\hooks\fixture-worktree';
    Script(Program_, Marker, 'cat'#10);
    EscribeCrudo(Wtconfig, '[filter "fixture"]'#10'clean = "' + Barras(Program_) + '"'#10);
    EscribeCrudo(Attrs, '*.txt filter=fixture'#10);
    Agrega(Archivo, 'worktree'#13#10);
    R := Git('add', ['paths', Lista(['a.txt'])]);
    Check('worktree: el filtro local no se activa', not Existe(Marker) and Es(R, SR_GIT_CONFIG_PROGRAMA_FMT), Copy(R, 1, 400));
  finally
    Cierra(Srv);
    Http.Free;
  end;
end;

initialization
  Apunta('git_programas', 'git programas del repositorio', TGitProgramas);

end.
