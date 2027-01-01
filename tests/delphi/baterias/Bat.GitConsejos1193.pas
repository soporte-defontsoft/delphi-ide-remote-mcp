unit Bat.GitConsejos1193;

{ Hermes sobre la 1.19.2 (15-oct, informes 1405b, 1405c y 1405e): git escribe
  consejos para quien lo usa a mano ("use git restore <file> to discard", "git
  commit -a", "Use -f", "git merge --no-ff / git rebase", y en todos "git config
  set advice.X false"), y por delphi_git casi ninguno se puede seguir: restore es
  siempre --staged, no hay -f, ni rebase, ni config de advice. Hermes leyo el de
  stash pop, llamo a restore y el arbol siguio sucio. El juez tiene su
  interruptor: GIT_ADVICE=0 (git 2.46 en adelante) los quita todos y deja los
  hechos (medido con git 2.53 en stash pop, commit, add, merge, pull y push). Y
  restore, que acaba en silencio, dice ahora que el arbol no se toca y como se
  descarta un cambio (GIT-077).

    A1 stash pop: nombra el fichero modificado, sin '(use "git' (ROJO en produccion)
    A2 commit sin nada preparado: GIT-036 con c01.txt, sin "git restore" ni
       "commit -a" (ROJO)
    A4 merge que no va en fast-forward: GIT-008 y "Not possible to fast-forward",
       sin lineas "hint:" (ROJO)
    A5 restore: GIT-077 nombra command=stash, y el arbol sigue " M c01.txt" (ROJO)
    C1 control: stash push con la ruta deja el arbol limpio (la via que nombra A5)

  Los hechos y las pistas nuestras (GIT-008) se quedan: solo se van los consejos.

  De tests\python\test_git_consejos_1193.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitConsejos1193 = class(TPrueba)
  strict private
    Repo_: string;
    function Git(const Kw: array of const): string;
    procedure Guarda(const Nombre: string; const Datos: string);
    function HayHint(const ElTexto: string): Boolean;
  public
    procedure Mide; override;
  end;

function TGitConsejos1193.Git(const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(Kw, ['repo', Repo_]), 120);
end;

procedure TGitConsejos1193.Guarda(const Nombre: string; const Datos: string);
begin
  EscribeCrudo(Repo_ + '\' + Nombre, Datos);
end;

function TGitConsejos1193.HayHint(const ElTexto: string): Boolean;
begin
  Result := Alguno(Lineas(ElTexto), function(const L: string): Boolean
begin
  Result := L.StartsWith('hint:');
end);
end;

procedure TGitConsejos1193.Mide;
begin
  Repo_ := Jaula + '\repo';
  CreaCarpeta(Repo_);
  // (revisor de baterias, 18-oct-2026) la config GLOBAL del usuario, vacia: un advice.*=false en el ~/.gitconfig de la maquina
  // dejaba A1-A4 en verde sin el interruptor del servidor (GIT_ADVICE=0)
  var Global := Base + '\global.gitconfig';
  EscribeCrudo(Global, '');
  // ...y la de SISTEMA tampoco (GIT_CONFIG_NOSYSTEM): un advice.*=false en el gitconfig de la instalacion de git hacia lo
  // mismo que en el global. (El ingles de los textos de git que se juzgan lo pone el servidor: LC_ALL=C y LANGUAGE=C en
  // GitCorre)
  Arranca(['GIT_CONFIG_GLOBAL=' + Global, 'GIT_CONFIG_NOSYSTEM=1'], 120);
  Guarda('c01.txt', 'base'#13#10);
  Git(['command', 'init']);
  Git(['command', 'config', 'name', 'user.name', 'message', 'Sonda']);
  Git(['command', 'config', 'name', 'user.email', 'message', 'sonda@example.com']);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'base']);
  var M := TRegEx.Match(Git(['command', 'status']), '^## (\S+)', [roMultiLine]);
  var RamaBase: string;
  if M.Success then
    RamaBase := M.Groups[1].Value
  else
    RamaBase := 'master';
  Guarda('c01.txt', 'cambio'#13#10);
  Git(['command', 'add', 'paths', Lista(['c01.txt'])]);
  var R := Git(['command', 'restore', 'paths', Lista(['c01.txt'])]);
  var St := Git(['command', 'status']);
  Check('A5 restore: GIT-077 nombra command=stash, y el arbol sigue " M c01.txt"', not Fallo(R) and
    Es(R, SN_GIT_RESTORE_SOLO_INDICE) and R.Contains('command=stash') and St.Contains(' M c01.txt'),
    Dice([Copy(R, 1, 400), Copy(St, 1, 200)]));
  R := Git(['command', 'commit', 'message', 'nada preparado']);
  Check('A2 commit sin nada preparado: GIT-036 con c01.txt, sin "git restore" ni "commit -a"', Rechazado(R) and
    Es(R, SR_GIT_EXIT_FMT) and R.Contains('c01.txt') and not R.Contains('git restore') and not R.Contains('commit -a'),
    Copy(R, 1, 600));
  Git(['command', 'stash', 'paths', Lista(['c01.txt']), 'message', 'aparca']);
  St := Git(['command', 'status']);
  Check('C1 control: stash push con la ruta deja el arbol limpio', not St.Contains('c01.txt') and
    (Crudo(Repo_ + '\c01.txt') = 'base'#13#10), Copy(St, 1, 200));
  var P := Git(['command', 'stash', 'action', 'pop']);
  Check('A1 stash pop: nombra el fichero modificado, sin ''(use "git''', not Fallo(P) and P.Contains('c01.txt') and
    not P.Contains('(use "git'), Copy(P, 1, 600));
  Git(['command', 'stash', 'paths', Lista(['c01.txt']), 'message', 'aparca otra vez']);
  Git(['command', 'switch', 'branch', 'rama', 'create', True]);
  Guarda('c02.txt', 'en rama'#13#10);
  Git(['command', 'add', 'paths', Lista(['c02.txt'])]);
  Git(['command', 'commit', 'message', 'en rama']);
  Git(['command', 'switch', 'branch', RamaBase]);
  Guarda('c03.txt', 'en base'#13#10);
  Git(['command', 'add', 'paths', Lista(['c03.txt'])]);
  Git(['command', 'commit', 'message', 'en base']);
  R := Git(['command', 'merge', 'branch', 'rama']);
  // 'Not possible to fast-forward' es la linea de GIT (en ingles siempre: LC_ALL=C, GitCorre): que siga mientras los hint: se
  // van, no un texto nuestro
  Check('A4 merge que no va en fast-forward: GIT-008 y "Not possible to fast-forward", sin "hint:"', Rechazado(R) and
    Es(R, SN_GIT_MERGE_DIVERGED) and R.Contains('Not possible to fast-forward') and not HayHint(R), Copy(R, 1, 900));
end;

initialization
  Apunta('git_consejos_1193', 'git: sin los consejos de git que la tool no ofrece 1.19.3 (Hermes)', TGitConsejos1193);

end.
