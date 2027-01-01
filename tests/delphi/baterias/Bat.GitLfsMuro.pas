unit Bat.GitLfsMuro;

{ El muro LFS (GIT-061) se levanta solo cuando el repo USA LFS (9.A, 2.1h).

  El juez de "este repo usa LFS" es git (norma 6 del paisaje): ls-files por todas
  las fuentes de atributos, ':(attr:filter=lfs)'. Que el filtro filter.lfs.* este
  en la config (git-lfs instalado) NO es usarlo. Antes, GIT-061 negaba worktree
  add / switch / merge / pull / stash en CUALQUIER repo con origin en un host
  fuera de GitRemotes, use LFS o no, SIN tocar la red (falso positivo medido la
  noche del 9 al 10-oct: el stash y el worktree de la 1.3 fueron por consola). La
  red solo se toca cuando un checkout necesita un objeto LFS que no esta en local.

  Control (el falso positivo que se cierra): un repo SIN ficheros LFS con origin
  en un host NO permitido -> worktree add y switch FUNCIONAN. Contra el binario de
  antes (4d6c63d) estos dos salen ROJOS: aquel niega por el endpoint que deriva
  del origin aunque no haya nada que bajar.

  Guarda (el muro que SIGUE en pie): un repo CON un fichero marcado filter=lfs y
  el mismo origin no permitido -> worktree add NEGADO por su endpoint LFS, con su
  mensaje propio y sin ensenar la direccion. El binario de antes tambien lo niega:
  es la guarda de que el arreglo no abrio un agujero (se eligio NEGAR; el entorno
  con GIT_LFS_SKIP_SMUDGE=1 lo decide David, apendice del encargo).

  El origin de prueba es https://192.0.2.1/x.git (TEST-NET, nunca contesta; NUNCA
  GitHub de verdad). Nada toca la red: el gate decide antes, y lfs env es local.

  De tests\python\test_git_lfs_muro.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  ORIGIN = 'https://192.0.2.1/x.git';

type
  TGitLfsMuro = class(TPrueba)
  strict private
    Fenv: TArray<string>;
    function Raw(const ElRepo: string; const Args: TArray<string>): string;
    function Git(const ElRepo: string; const Cmd: string; const Kw: array of const): string;
  public
    procedure Mide; override;
  end;

function TGitLfsMuro.Raw(const ElRepo: string; const Args: TArray<string>): string;
begin
  var P := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@t', '-c', 'commit.gpgsign=false'] + Args, ElRepo, Fenv, 30);
  if P.Codigo <> 0 then
    raise EBateria.Create(string.Join(' ', Args) + ': ' + P.Texto);
  Result := P.Texto;
end;

function TGitLfsMuro.Git(const ElRepo: string; const Cmd: string; const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', ElRepo, 'command', Cmd], Kw));
end;

procedure TGitLfsMuro.Mide;
begin
  // Roots
  var Mine := Base + '\mio';
  // fuera de todo
  var OUT_ := Base + '\fuera';
  var VIC := OUT_ + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(VIC);
  EscribeDos(VIC + '\v.txt', 'fuera');
  // un GLOBAL con el filtro LFS, para que el servidor vea filter.lfs.* (HayLfs cierto) sin depender de que la maquina lo tenga
  // en SYSTEM; NOSYSTEM lo aisla.
  var Global := Base + '\lfs.config';
  EscribeDos(Global, '''
    [filter "lfs"]
     clean = git-lfs clean -- %f
     smudge = git-lfs smudge -- %f
     process = git-lfs filter-process
     required = true

    ''');
  // TEST-NET, nunca contesta, NUNCA GitHub
  // los fixtures se crean SIN el filtro (NOSYSTEM + global vacio): el .bin se queda como blob normal, marcado filter=lfs en
  // .gitattributes, sin pointer ni objeto ni git-lfs. ls-files ':(attr:filter=lfs)' lo ve por el ATRIBUTO.
  var Vacio := Base + '\empty.config';
  EscribeCrudo(Vacio, '');
  Fenv := ['GIT_CONFIG_GLOBAL=' + Vacio, 'GIT_CONFIG_NOSYSTEM=1', 'GIT_TERMINAL_PROMPT=0'];
  // repo SIN LFS: el falso positivo que se cierra
  var Sinlfs := Mine + '\sinlfs';
  CreaCarpeta(Sinlfs);
  Raw(Sinlfs, ['init', '-q', '-b', 'main']);
  EscribeDos(Sinlfs + '\DUMMY.txt', 'texto'#10);
  Raw(Sinlfs, ['add', '-A']);
  Raw(Sinlfs, ['commit', '-qm', 'uno']);
  Raw(Sinlfs, ['branch', 'otra']);
  Raw(Sinlfs, ['remote', 'add', 'origin', ORIGIN]);
  // repo CON un fichero filter=lfs: el muro de verdad
  var Conlfs := Mine + '\conlfs';
  CreaCarpeta(Conlfs);
  Raw(Conlfs, ['init', '-q', '-b', 'main']);
  EscribeDos(Conlfs + '\.gitattributes', '*.bin filter=lfs diff=lfs merge=lfs -text'#10);
  Escribe(Conlfs + '\DUMMY.bin', 'binario'#10);
  EscribeDos(Conlfs + '\DUMMY.txt', 'texto'#10);
  Raw(Conlfs, ['add', '-A']);
  Raw(Conlfs, ['commit', '-qm', 'uno']);
  Raw(Conlfs, ['remote', 'add', 'origin', ORIGIN]);
  // premisa medida: git distingue "hay regla" (filtro en config) de "hay ficheros"
  Check('fixture: sinlfs no tiene ficheros LFS (ls-files attr=lfs vacio)',
    Raw(Sinlfs, ['ls-files', ':(attr:filter=lfs)']).Trim = '', Raw(Sinlfs, ['ls-files', ':(attr:filter=lfs)']));
  Check('fixture: conlfs SI tiene un fichero LFS (DUMMY.bin)',
    Raw(Conlfs, ['ls-files', ':(attr:filter=lfs)']).Trim = 'DUMMY.bin', Raw(Conlfs, ['ls-files', ':(attr:filter=lfs)']));
  var ServerEnv: TArray<string> := ['DELPHI_MCP_ROOTS=' + Mine, 'DELPHI_MCP_GIT_REMOTES=example.com', 'GIT_CONFIG_GLOBAL=' +
    Global, 'GIT_CONFIG_NOSYSTEM=1'];
  ServerEnv := ServerEnv + ['GIT_LFS_SKIP_SMUDGE='];
  Arranca(ServerEnv, 90);
  // ===== el falso positivo que se cierra (ROJO contra 4d6c63d) =====
  var WTS := Mine + '\wt-sinlfs';
  var R := Git(Sinlfs, 'worktree', ['action', 'add', 'path', WTS, 'ref', 'main']);
  Check('sin LFS: worktree add FUNCIONA (GIT-061 era un falso positivo)', R.StartsWith('exit=0') and
    TFile.Exists(WTS + '\DUMMY.txt'), Copy(R, 1, 300));
  R := Git(Sinlfs, 'switch', ['branch', 'otra']);
  Check('sin LFS: switch FUNCIONA (no hay objeto LFS que bajar, no se toca la red)', R.StartsWith('exit=0'), Copy(R, 1, 300));
  // ===== la guarda: el muro SIGUE en pie (no se abrio un agujero) =====
  var WTC := Mine + '\wt-conlfs';
  R := Git(Conlfs, 'worktree', ['action', 'add', 'path', WTC, 'ref', 'main']);
  Check('con LFS: worktree add NEGADO por su endpoint LFS (origin fuera de GitRemotes)', Es(R, SR_GIT_LFS_ENDPOINT_FMT) and
    R.Contains('GitRemotes') and not Existe(WTC), Copy(R, 1, 300));
  Check('el rechazo no ensena la direccion del endpoint (192.0.2.1)', not R.Contains('192.0.2.1'), Copy(R, 1, 300));
  // ===== control FUERA de las raices + victima intacta =====
  R := Git(Sinlfs, 'worktree', ['action', 'add', 'path', OUT_ + '\wt', 'ref', 'main']);
  // (revisor de baterias, 18-oct-2026) por la JAULA, no por cualquier rechazo
  Check('worktree add FUERA de las raices: negado por la jaula (control)', Es(R, SR_JAIL_FMT) and not Existe(OUT_ + '\wt'),
    Copy(R, 1, 300));
  Check('la victima de fuera sigue intacta', Iguales(Nombres(VIC), ['v.txt']), Junta(Nombres(VIC)));
end;

initialization
  Apunta('git_lfs_muro', 'git LFS muro (9.A)', TGitLfsMuro);

end.
