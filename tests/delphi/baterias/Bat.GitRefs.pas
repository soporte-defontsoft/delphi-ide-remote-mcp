unit Bat.GitRefs;

{ El juez de un NOMBRE de ref y de una REVISION es GIT (9.A, norma 6 del
  paisaje: lo medible no se hardcodea). En vez de la regex de EsNombreDeRef:
    - un NOMBRE que el agente escribe (el ref de push, el ref de worktree add
      que debe existir) -> git check-ref-format --branch /
      rev-parse --verify --quiet --end-of-options.
  Desde la 1.19.0 push no tiene args: remote=<nombre> y ref=<UN nombre de rama o
  de tag de aqui>, que va al remoto con ese mismo nombre. Lo que no es un nombre
  que ademas este aqui (+main, :sobra, a..b, x.lock, HEAD, la forma a:b) es
  GIT-046 antes de git.
  Lo que git ACEPTA entra (no ASCII, llaves ()), lo que niega (rangos, x.lock,
  -x) se niega, sin lista propia. Y la FORMA del refspec sigue cerrada ANTES de
  preguntar a git: un '+' inicial (forzar) y un src vacio (:dst, borrar) se
  niegan por la forma, porque check-ref-format ACEPTA '+main' como nombre
  (medido 9-oct). "nada de destruccion remota" (David, 29-sep).

  Mutante (binario de antes, 4d6c63d): los checks de NO-ASCII / () que ENTRAN
  salen ROJOS (la regex los negaba); los de negacion (+main, :borrar, rangos,
  x.lock, -x) siguen verdes (eran guardas ya en la regex).

  Control FUERA de las raices: un worktree add a una carpeta de fuera se niega y
  la victima de fuera queda intacta.

  De tests\python\test_git_refs.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitRefs = class(TPrueba)
  strict private
    Repo_: string;
    Srv_: TCliente;
    function G(const A: TArray<string>; const ACwd: string = ''): TSalida;
    function Server(const Env: array of const): TCliente;
    function Push(const Ref: string): string;
    function Wt(const Kw: array of const): string;
  public
    procedure Mide; override;
  end;

function TGitRefs.G(const A: TArray<string>; const ACwd: string): TSalida;
begin
  Result := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@t'] + A, IfThen(ACwd = '', Repo_, ACwd));
end;

function TGitRefs.Server(const Env: array of const): TCliente;
begin
  Result := Arranca(['DELPHI_MCP_ROOTS='] + EntornoDe(Env), 180, '', '', '', '2025-03-26');
end;

function TGitRefs.Push(const Ref: string): string;
begin
  // 1.19.0: sin args; el remoto por su nombre y UN ref
  Result := Srv_.Call('delphi_git', ['repo', Repo_, 'command', 'push', 'remote', 'origin', 'ref', Ref]);
end;

function TGitRefs.Wt(const Kw: array of const): string;
begin
  Result := Srv_.Call('delphi_git', Une(['repo', Repo_, 'command', 'worktree'], Kw));
end;

procedure TGitRefs.Mide;
begin
  // Roots
  var Mine := Base + '\mio';
  // fuera de todo
  var OUT_ := Base + '\fuera';
  var VIC := OUT_ + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(VIC);
  EscribeDos(VIC + '\v.txt', 'fuera');
  Repo_ := Mine + '\repo';
  // el remoto, una carpeta de dentro
  var Bare := Mine + '\origin.git';
  CreaCarpeta(Repo_);
  G(['init', '-q', '-b', 'main']);
  EscribeDos(Repo_ + '\a.txt', 'uno');
  G(['add', '-A']);
  G(['commit', '-qm', 'uno']);
  EscribeDos(Repo_ + '\a.txt', 'dos');
  G(['commit', '-qam', 'dos']);
  // una rama con llaves: git la acepta (check-ref-format --branch 'x{y}' -> 0), la regex vieja la negaba. ASCII, sin lios de
  // codificacion al crearla.
  G(['branch', 'x{y}']);
  Ejecuta(['git', 'init', '-q', '--bare', Bare]);
  G(['remote', 'add', 'origin', Bare]);
  Srv_ := Server(['DELPHI_MCP_ROOTS', Mine]);
  // ===== push: la FORMA del refspec, cerrada ANTES de git (no destruccion) =====
  var R := Push('+main');
  Check('push "+main" (forzar): negado por la forma, no llega a git', Es(R, SR_GIT_PUSH_NOMBRE_FMT) and not LlegoAGit(R),
    Copy(R, 1, 200));
  R := Push(':sobra');
  Check('push ":sobra" (borrar, src vacio): negado por la forma, no llega a git', Es(R, SR_GIT_PUSH_NOMBRE_FMT) and
    not LlegoAGit(R), Copy(R, 1, 200));
  // ===== push: lo que git niega, negado (sin regex propia) =====
  R := Push('a..b');
  Check('push "a..b" (rango): negado', Es(R, SR_GIT_PUSH_NOMBRE_FMT) and not LlegoAGit(R), Copy(R, 1, 200));
  R := Push('x.lock');
  Check('push "x.lock": negado', Es(R, SR_GIT_PUSH_NOMBRE_FMT) and not LlegoAGit(R), Copy(R, 1, 200));
  // ===== push: lo que git ACEPTA, entra =====
  R := Push('main');
  Check('push "main" (nombre): llega a git y empuja (exit=0)', R.StartsWith('exit=0'), Copy(R, 1, 200));
  // 1.19.0: ref es UN nombre de rama o de tag; HEAD es una revision, no un nombre (check-ref-format --branch HEAD lo niega), y
  // la forma a:b no existe
  R := Push('HEAD');
  Check('push "HEAD" (revision, no nombre): negado, no llega a git', Es(R, SR_GIT_PUSH_NOMBRE_FMT) and not LlegoAGit(R),
    Copy(R, 1, 200));
  R := Push('HEAD:x{y}2');
  Check('push "HEAD:x{y}2" (la forma src:dst): negado por la forma, no llega a git', Es(R, SR_GIT_PUSH_NOMBRE_FMT) and
    not LlegoAGit(R), Copy(R, 1, 200));
  // NUEVO (la regex negaba las llaves): un nombre con {} ENTRA y git lo crea
  R := Push('x{y}');
  Check('push "x{y}" (rama con llaves): ENTRA y git la crea alli (exit=0)', R.StartsWith('exit=0') and
    G(['ls-remote', Bare]).Texto.Contains('refs/heads/x{y}'), Copy(R, 1, 200));
  // NUEVO: un nombre NO ASCII ENTRA (la regex solo A-Za-z0-9); el tag, por la tool (1.19.0: el destino de un refspec ya no se
  // escribe)
  var R0 := Srv_.Call('delphi_git', ['repo', Repo_, 'command', 'tag', 'name', 'ñandú']);
  R := Push('ñandú');
  Check('push "ñandú" (tag no ASCII): ENTRA y git lo crea (exit=0)', R0.StartsWith('exit=0') and R.StartsWith('exit=0'),
    Dice([Copy(R0, 1, 200), Copy(R, 1, 200)]));
  // ===== push "+main" CON una ref que se llama asi: la FORMA, no git ===== (revisor de baterias, 18-oct-2026: el "+main" de
  // arriba se negaba solo porque no habia ninguna ref con ese nombre; con un tag "+main" -que git y la tool aceptan- los dos
  // jueces de git lo dejaban pasar y push origin "+main" FORZABA el remoto: medido, "+ d9d8cb9...765a884 main -> main (forced
  // update)". Roja contra la 1.20.1.) El main local, divergido del remoto: sin la forma, forzaria.
  var AntesRemoto := Copy(Palabras(G(['ls-remote', Bare, 'refs/heads/main']).Texto), 0, 1);
  G(['checkout', '-q', '--orphan', 'reescrita']);
  EscribeDos(Repo_ + '\a.txt', 'REESCRITO');
  G(['add', '-A']);
  G(['commit', '-qm', 'reescrita']);
  G(['branch', '-f', 'main', 'reescrita']);
  G(['checkout', '-q', 'main']);
  R0 := Srv_.Call('delphi_git', ['repo', Repo_, 'command', 'tag', 'name', '+main']);
  Check('preparacion: el main local divergido del remoto y un tag "+main" (git lo admite)', (AntesRemoto <> nil) and
    R0.StartsWith('exit=0') and MatchStr('+main', Palabras(G(['tag', '-l']).Texto)) and
    (G(['rev-parse', 'main']).Texto.Trim <> AntesRemoto[0]), Dice([Junta(AntesRemoto), Copy(R0, 1, 200)]));
  R := Push('+main');
  Check('push "+main" con la ref "+main" existente: negado por la FORMA, no llega a git', Es(R, SR_GIT_PUSH_NOMBRE_FMT) and
    not LlegoAGit(R), Copy(R, 1, 200));
  Check('...y el main del remoto no se ha reescrito',
    Iguales(Copy(Palabras(G(['ls-remote', Bare, 'refs/heads/main']).Texto), 0, 1), AntesRemoto),
    Dice([G(['ls-remote', Bare, 'refs/heads/main']).Texto, Junta(AntesRemoto)]));
  // ===== worktree ref: una REVISION que debe EXISTIR, por rev-parse ===== NUEVO: un ref con {} que EXISTE entra (la regex lo
  // negaba)
  var WTX := Mine + '\wt-llaves';
  R := Wt(['action', 'add', 'path', WTX, 'ref', 'x{y}']);
  Check('worktree ref="x{y}" (rama con llaves que existe): ENTRA y git la saca', R.StartsWith('exit=0') and
    TFile.Exists(WTX + '\a.txt'), Copy(R, 1, 200));
  R := Wt(['action', 'add', 'path', Mine + '\wt-no', 'ref', 'HEAD~9']);
  Check('worktree ref="HEAD~9" (no existe): negado (rev-parse)', Es(R, SR_GIT_WORKTREE_REF) and not Existe(Mine + '\wt-no'),
    Copy(R, 1, 200));
  R := Wt(['action', 'add', 'path', Mine + '\wt-dash', 'ref', '-x']);
  Check('worktree ref="-x" (empieza por guion): negado (--end-of-options)', Es(R, SR_GIT_WORKTREE_REF) and
    not Existe(Mine + '\wt-dash'), Copy(R, 1, 200));
  // ===== control FUERA de las raices =====
  R := Wt(['action', 'add', 'path', OUT_ + '\wt', 'ref', 'main']);
  // (revisor de baterias, 18-oct-2026) por la JAULA: con cualquier rechazo, un campo renombrado tambien pasaba
  Check('worktree add FUERA de las raices: negado por la jaula (control)', Es(R, SR_JAIL_FMT) and not Existe(OUT_ + '\wt'),
    Copy(R, 1, 200));
  Check('la victima de fuera sigue intacta', Iguales(Nombres(VIC), ['v.txt']), Junta(Nombres(VIC)));
  Cierra(Srv_);
end;

initialization
  Apunta('git_refs', 'git refs (9.A)', TGitRefs);

end.
