unit Bat.GitConfigLee1211;

{ delphi_git command=config SIN message lee el valor (1.21.1). Se negaba con
  GIT-033 y un agente no tenia forma de saber con que identidad iba a firmar
  (lista de pendientes de la 1.21, parche pequeno).

    C1 config name=user.name sin message: lo LEE y no escribe nada
    C2 config name=user.email sin message y sin fijar en ningun config: GIT-079,
       que no es un error, y nada escrito
    C3 con message escribe, como siempre; leerlo despues lo devuelve
    C4 en una raiz de SOLO LECTURA: leer va (es una consulta); escribir, no
    C5 una clave que no es de identidad sigue negada aunque sea para leer (GIT-024)
    C1c/C3a/C6 (P8 de la 1.29.1): la lectura dice de donde viene el valor, como lo dice git
       (--show-scope: local o global, GIT-088), y la escritura que va al config del repo (GIT-089)

  El global y el del sistema de git se apartan (GIT_CONFIG_GLOBAL a un fichero
  vacio, GIT_CONFIG_NOSYSTEM=1, para el servidor y para el git de la bateria):
  C2 no depende de lo que tenga fijado esta maquina.

  De tests\python\test_git_config_lee_1211.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitConfigLee1211 = class(TPrueba)
  strict private
    Repo_: string;
    Vacio: string;
    SINGlobal: TJson;
    function Git(const A: TArray<string>; Cwd: string = ''): string;
    function LeeUno(const P: string): string;
    procedure G(out ASale1: string; out ASale2: Boolean; const Kw: array of const);
  public
    procedure Mide; override;
  end;

function TGitConfigLee1211.Git(const A: TArray<string>; Cwd: string = ''): string;
begin
  if Cwd = '' then
    Cwd := Repo_;
  Result := Ejecuta(['git'] + A, Cwd, ['GIT_CONFIG_GLOBAL=' + Vacio, 'GIT_CONFIG_NOSYSTEM=1']).Texto;
end;

function TGitConfigLee1211.LeeUno(const P: string): string;
begin
  Result := Crudo(P);
end;

procedure TGitConfigLee1211.G(out ASale1: string; out ASale2: Boolean; const Kw: array of const);
begin
  var M := Mensaje('delphi_git', Une(['repo', Repo_], Kw));
  ASale1 := TextoDe(M);
  ASale2 := M['result']['isError'].Algo;
end;

procedure TGitConfigLee1211.Mide;
var
  R: string;
begin
  var RO := Base + '\ro';
  Repo_ := Jaula + '\repo';
  var RepoRO := RO + '\repo';
  Vacio := Base + '\global-vacio.gitconfig';
  for var D in [Repo_, RepoRO] do
    CreaCarpeta(D);
  EscribeCrudo(Vacio, '');
  SINGlobal := Dic(['GIT_CONFIG_GLOBAL', Vacio, 'GIT_CONFIG_NOSYSTEM', '1']);
  for R in [Repo_, RepoRO] do
  begin
    Git(['init', '-q', '-b', 'main'], R);
    Git(['config', 'user.name', 'Bateria Lee'], R);
  end;
  var CFG := Repo_ + '\.git\config';
  var CFGRO := RepoRO + '\.git\config';
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + RO, 'GIT_CONFIG_GLOBAL=' + Vacio, 'GIT_CONFIG_NOSYSTEM=1']);
  var Antes := LeeUno(CFG);
  var Err: Boolean;
  G(R, Err, ['command', 'config', 'name', 'user.name']);
  Check('C1 config sin message LEE user.name', not Err and R.Contains('Bateria Lee'), Copy(R, 1, 300));
  Check('C1b ...y no escribe nada', LeeUno(CFG) = Antes);
  Check('C1c ...y dice de donde viene: el config del repo (local, GIT-088)', Es(R, SN_GIT_CONFIG_VALOR_FMT) and
    R.Contains('from the local') and not R.Contains(#9), Copy(R, 1, 300));
  G(R, Err, ['command', 'config', 'name', 'user.email']);
  Check('C2 sin fijar en ningun config: GIT-079 y no es un error', not Err and Es(R, SN_GIT_CONFIG_SIN_VALOR_FMT),
    Copy(R, 1, 300));
  Check('C2b ...y nada escrito', (LeeUno(CFG) = Antes) and (Git(['config', '--get', 'user.email']) = ''));
  G(R, Err, ['command', 'config', 'name', 'user.email', 'message', 'lee@example.com']);
  Check('C3 con message escribe, como siempre', not Err and (Git(['config', '--get', 'user.email']).Trim = 'lee@example.com'),
    Copy(R, 1, 300));
  Check('C3a ...y dice que lo fijo en el config de ESTE repo (GIT-089)', Es(R, SN_GIT_CONFIG_FIJADO_FMT), Copy(R, 1, 300));
  G(R, Err, ['command', 'config', 'name', 'User.Email']);
  Check('C3b leerlo despues lo devuelve (el nombre en cualquier caja)', not Err and R.Contains('lee@example.com'),
    Copy(R, 1, 300));
  var AntesRo := LeeUno(CFGRO);
  G(R, Err, ['repo', RepoRO, 'command', 'config', 'name', 'user.name']);
  Check('C4 en una raiz de solo lectura, leer va', not Err and R.Contains('Bateria Lee'), Copy(R, 1, 300));
  G(R, Err, ['repo', RepoRO, 'command', 'config', 'name', 'user.name', 'message', 'Intruso']);
  Check('C4b ...y escribir no', Abre(R, SR_REFERENCE_ROOT_FMT) and (LeeUno(CFGRO) = AntesRo), Copy(R, 1, 300));
  G(R, Err, ['command', 'config', 'name', 'core.editor']);
  Check('C5 otra clave sigue negada aunque sea para leer (GIT-024)', Err and Es(R, SR_GIT_CONFIG_ONLY_ACCEPTS_USER),
    Copy(R, 1, 300));
  // un valor que SOLO esta en el global (el fichero apartado de la bateria): lo dice
  Git(['config', '--global', 'user.email', 'global@example.com']);
  G(R, Err, ['repo', RepoRO, 'command', 'config', 'name', 'user.email']);
  Check('C6 un valor que solo esta en el global: GIT-088 dice global', not Err and Es(R, SN_GIT_CONFIG_VALOR_FMT) and
    R.Contains('global@example.com') and R.Contains('from the global'), Copy(R, 1, 300));
end;

initialization
  Apunta('git_config_lee_1211', 'git config lee 1.21.1', TGitConfigLee1211);

end.
