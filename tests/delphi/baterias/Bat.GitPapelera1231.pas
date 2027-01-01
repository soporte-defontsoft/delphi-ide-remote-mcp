unit Bat.GitPapelera1231;

{ V66 de la 1.23.1: el estado que git imprime POR SU CUENTA no pasaba por
  nuestra exclusion de la papelera. status y add la dejan fuera (LoNuestroFuera),
  pero stash pop imprime el status largo de git despues de aplicar, y un commit
  sin nada preparado imprime ese mismo status: los dos listaban
  "Untracked files: __delphi-patch/" - el commit, ademas, con "nothing added to
  commit but untracked files present", que invita a anadirla. Hallado por el
  completo de Claude Opus 5.5 en Hermes (26-oct); medido en vivo el 27-oct.
  Ahora stash pop va con --quiet y detras NUESTRO estado (GIT-083), y el commit
  que no hizo nada porque no habia nada preparado - lo dice git, diff --cached
  --quiet - contesta GIT-084 con nuestro estado.

    P1 stash pop: sin la papelera, con GIT-083 y el fichero modificado
    P2 commit sin nada preparado: sin la papelera, GIT-084 y el fichero
    P3 stash pop con conflicto: UU del fichero, sin la papelera, y el stash se queda
    C1 control: la papelera EXISTE en el disco en cada caso (si no, P1-P3 no miden)

  De tests\python\test_git_papelera_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitPapelera1231 = class(TPrueba)
  strict private
    Fich: string;
    Repo_: string;
    function Git(const Kw: array of const): string;
    function Edita(const Viejo: string; const Nuevo: string): string;
  public
    procedure Mide; override;
  end;

function TGitPapelera1231.Git(const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(Kw, ['repo', Repo_]), 120);
end;

function TGitPapelera1231.Edita(const Viejo: string; const Nuevo: string): string;
begin
  // por el servidor: su copia previa va a la papelera, como en el campo
  Result := Llama('delphi_textedit', ['path', Fich, 'old', Viejo, 'new', Nuevo]);
end;

procedure TGitPapelera1231.Mide;
begin
  Repo_ := Jaula + '\repo';
  CreaCarpeta(Repo_);
  // la config GLOBAL del usuario, vacia: lo que haya en la de la maquina no decide
  var Global := Base + '\global.gitconfig';
  EscribeCrudo(Global, '');
  Arranca(['GIT_CONFIG_GLOBAL=' + Global], 120);
  var Papelera_ := Repo_ + '\' + PAPELERA;
  Fich := Repo_ + '\c01.txt';
  EscribeCrudo(Fich, 'base'#13#10);
  Git(['command', 'init']);
  Git(['command', 'config', 'name', 'user.name', 'message', 'Sonda']);
  Git(['command', 'config', 'name', 'user.email', 'message', 'sonda@example.com']);
  Git(['command', 'add', 'paths', Lista(['c01.txt'])]);
  Git(['command', 'commit', 'message', 'base']);
  Edita('base', 'cambio');
  Check('C1 la papelera EXISTE en el disco tras editar (si no, lo de abajo no mide nada)', TDirectory.Exists(Papelera_) and
    (Nombres(Papelera_) <> nil), Junta(Nombres(Repo_)));
  Git(['command', 'stash', 'paths', Lista(['c01.txt']), 'message', 'aparca']);
  var P := Git(['command', 'stash', 'action', 'pop']);
  Check('P1 stash pop: sin la papelera, con GIT-083 y " M c01.txt" (ROJO contra 1.23.x: la papelera en "Untracked files")',
    not P.Contains(PAPELERA) and Es(P, SN_GIT_ESTADO_TRAS_POP_FMT) and P.Contains(' M c01.txt'), Copy(P, 1, 600));
  var R := Git(['command', 'commit', 'message', 'nada preparado']);
  Check('P2 commit sin nada preparado: sin la papelera, GIT-084 y c01.txt (ROJO: "nothing added to commit but untracked ' +
      'files present" con la papelera)', Rechazado(R) and not R.Contains(PAPELERA) and Es(R, SN_GIT_COMMIT_SIN_NADA_FMT) and
    R.Contains('c01.txt'), Copy(R, 1, 600));
  Git(['command', 'stash', 'paths', Lista(['c01.txt']), 'message', 'aparca para chocar']);
  EscribeCrudo(Fich, 'otra base'#13#10);
  Git(['command', 'add', 'paths', Lista(['c01.txt'])]);
  Git(['command', 'commit', 'message', 'otra base']);
  Check('C1 ...la papelera sigue en el disco antes del conflicto', TDirectory.Exists(Papelera_), Junta(Nombres(Repo_)));
  P := Git(['command', 'stash', 'action', 'pop']);
  var LaLista := Git(['command', 'stash', 'action', 'list']);
  Check('P3 stash pop con conflicto: "UU c01.txt" de NUESTRO estado, sin la papelera, y el stash se queda', Rechazado(P) and
    P.Contains('UU c01.txt') and not P.Contains(PAPELERA) and TRegEx.Match(LaLista, 'stash@\{0\}').Success,
    Dice([Copy(P, 1, 600), Copy(LaLista, 1, 200)]));
end;

initialization
  Apunta('git_papelera_1231', 'git: el estado que imprime git, sin la papelera 1.23.1 (V66)', TGitPapelera1231);

end.
