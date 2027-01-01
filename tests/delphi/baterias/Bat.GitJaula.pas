unit Bat.GitJaula;

{ E2E battery (1.7.7): delphi_git stays inside the workspace.

  git does not work on the folder it is given: it climbs from it until it finds
  the repository, and reads and rewrites THAT whole tree. The tool's gate looked
  at the folder alone. Measured 2026-09-29 (the second review of 1.7.7 read it,
  David asked, a probe measured it): a session whose only root was mono/a, with
  the .git in mono, was shown the content of mono/b by diff, rewrote it with
  stash and with switch, and wrote mono/.git with commit and config -
  delphi_read of the same file answered GUARD-002, as it should.

  Now the three folders of the repository go through the gate the folder went
  through - the root of the working tree, its git folder and the common one (the
  main repository's, for a linked worktree) - and git runs PINNED to them
  (--git-dir, --work-tree): it works where the gate looked.

    J1  the repository's root is ABOVE the session's root: every command is
        refused (GIT-041), and nothing outside is read or touched - the
        neighbour's file, the history, the config
    J2  the control: the same commands on a repository that lives inside the
        roots work, from its root and from a subfolder
    J3  a linked worktree inside the roots of a repository that lives outside:
        its git folder is outside, and it is refused too
    J4  init inside a folder of the session under somebody else's repository
        makes ITS OWN repository there, and from then on git works on that one
    J5  a bare repository inside the roots (no working tree): log and branch
        answer
    J6  a folder that is no repository at all is told so by git, as before
    J7  a repository in a folder with spaces and an accent in its name: the
        pinned paths reach git whole
    J8  "repo" pointing at the .git folder itself: git says it has no working
        tree there, as it always did. Pinned with --git-dir alone it took the
        current directory for the working tree: status listed the content of
        .git as sources and switch wrote the branch's files INSIDE .git
        (third review of 1.7.7, measured with plain git)
    J9  the REMOTE of fetch, pull and push is where git reads from or writes
        to: a network address the operator allows, or a folder that passes
        the jail's gate. A remote of the repository whose address is a folder
        OUTSIDE the roots is refused by its name, with no name (all of them
        are judged) and with a relative address judged from the root of the
        tree, and nothing changes out there. Since 1.19.0 "remote" takes only
        the NAME of a remote of the repository: a path, a file:// or a
        relative path written there is not one (GIT-049). Measured 2026-09-29:
        fetch brought its history and push wrote branches in it
    J10 the control: a folder INSIDE the roots is a remote like any other, by
        its name, with an absolute or a relative address
    J11 since 1.19.0 fetch and push take no options: an option written in a
        typed field is refused by that field's judge (remote: GIT-049, ref:
        GIT-046); the old args (GIT-068) are measured once, in test_git_argfilter
    J12 what push SENDS is names: ref takes ONE name of this repository, it
        adds to the remote and never overwrites or deletes what is there.
        Measured 2026-09-29, with --force and --delete already refused by
        their name: "origin +main" rewrote the remote's branch and
        "origin :sobra" deleted it; since 1.19.0 those forms in ref are GIT-046
    J13 of file:// ONE form is taken, the one that reads the same here and in
        git: file:///<drive>:/<path> with nothing percent-encoded. git decodes
        %xx and the judge read it as it came (two folders), and a remote of
        the repository with its address as file://C:/... (two slashes) passed
        for a network address: fetch and push reached a folder outside the
        roots (fourth review of 1.7.7, measured through the tool); since
        1.19.0, as the address of a remote of the repository
    J14 a remote of the repository that is a folder INSIDE the roots whose
        repository lives OUTSIDE (a linked worktree: its .git is a pointer) is
        refused: git serves and writes the repository the pointer names. And a
        remote that is a folder is a folder that IS THERE: with the pointer
        file itself (<worktree>/.git), or a path git adds .git to, as its
        address, what git opened was not what had been looked at (measured by
        the review of this same fix); refused as unreadable (GIT-045)
    J15 a remote of the repository whose address is ssh in its short form,
        with no user (host:path), reaches git: it was taken for a folder;
        and its twin, J15d: the same form with its host OUTSIDE GitRemotes is
        refused by the host, without reaching git
    J16 with no names in the call, what push sends is decided by the
        repository's configuration, and that is judged too: from a MIRROR
        repository a bare push deleted a branch of the remote
    J17 the roots on a NETWORK DRIVE LETTER (X: connected to a share): git
        answers where the repository lives with its REAL path, which there is
        the UNC (//host/share/...), and the gate judges by the declared form.
        Measured 2026-09-30 on a machine with its roots on such a letter:
        GIT-041 to every command that works on an existing repository. git's
        answer is now written in the declared
        form before it is judged (Lsp.Lugares.FormaDeclarada). Needs a connected
        network drive in the session that runs the battery:
        DELPHI_MCP_TEST_NETDIR names a folder of it to work in; without it the
        battery says so (NOTA) and the rule alone is in LspTests.Rutas. On a
        share whose owner git does not recognise (Samba of an OMV NAS, measured
        2026-12-03: an unmapped owner SID) git refuses the repository ("dubious
        ownership"); the battery gives ITS OWN processes - its git and its
        server - the exception an operator puts in the global config, through
        GIT_CONFIG_* (git's command scope), and never touches that config
    J18 a path with its virtual unit reaches git expanded (1.18.1; in paths
        since 1.19.0)
    J19 a UNC of no declared place in paths - also //host, with spaces, after
        a good path, or behind a device prefix - is refused at the entry gate
        before git runs: git opened SMB towards that host with the service's
        account (21 s measured with a TEST-NET host); an unserved virtual
        unit is refused by its name (1.18.1)

  De tests\python\test_git_jaula.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  HOST = '192.0.2.1';

type
  TGitJaula = class(TPrueba)
  strict private
    Extra: string;
    Mono: string;
    Repo_: string;
    Secreto: string;
    function Git(const ACarpeta: string; const AArgs: TArray<string>; const AEntorno: TArray<string> = nil): string;
    function Fallos(const ARespuestas: TArray<string>; ALargo: Integer = 150): string;
    function LeeUno(const P: string): string;
    function Corto(const T: string; N: Integer = 150): string;
    function FotoTodo: TArray<string>;
    function G(const ElRepo: string; Kw: TJson): string;
    function Refs(const BareLeido: string): string;
    function BajadoTodo: TArray<string>;
  public
    procedure Mide; override;
  end;

{ El git de la maquina: el andamio, no lo que se mide. }
function TGitJaula.Git(const ACarpeta: string; const AArgs, AEntorno: TArray<string>): string;
begin
  Result := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@example.com'] + AArgs, ACarpeta, AEntorno).Texto.Trim;
end;

{ Los que fallaron de esas respuestas, en corto; '' si ninguna. }
function TGitJaula.Fallos(const ARespuestas: TArray<string>; ALargo: Integer): string;
begin
  Result := '';
  for var R in ARespuestas do
    if Fallo(R) then
      Result := Result + Corto(R, ALargo) + ' || ';
end;

function TGitJaula.LeeUno(const P: string): string;
begin
  if Existe(P) then
    Result := TextoUtf8(P).Trim
  else
    Result := '<no esta>';
end;

function TGitJaula.Corto(const T: string; N: Integer = 150): string;
begin
  Result := Copy(string.Join(' ', Palabras(T)), 1, N);
end;

{ Todo lo de fuera que git podria tocar. }
function TGitJaula.FotoTodo: TArray<string>;
begin
  Result := [LeeUno(Secreto), LeeUno(Extra), Git(Mono, ['rev-parse', 'HEAD']), Git(Mono, ['branch', '--show-current']), Git(Mono, ['stash', 'list']),
    Git(Mono, ['tag']), LeeUno(Mono + '\.git\config'), Git(Mono, ['status', '--porcelain'])];
end;

function TGitJaula.G(const ElRepo: string; Kw: TJson): string;
begin
  Result := Llama('delphi_git', Con(Dic(['repo', ElRepo]), Kw));
end;

function TGitJaula.Refs(const BareLeido: string): string;
begin
  Result := Git(BareLeido, ['for-each-ref', '--format=%(refname) %(objectname)']);
end;

{ Lo que el repo sabe de fuera: sus ramas de seguimiento y lo ultimo que bajo. }
function TGitJaula.BajadoTodo: TArray<string>;
begin
  Result := [Git(Repo_, ['for-each-ref', '--format=%(refname)', 'refs/remotes/vecino']), LeeUno(Repo_ + '\.git\FETCH_HEAD')];
end;

procedure TGitJaula.Mide;
var
  Campos: TJson;
  Cmd: string;
  LaLista: string;
  Nombre: string;
  R: string;
begin
  // el repo de OTRO: fuera de las raices
  Mono := Base + '\mono';
  // la unica raiz de la sesion
  var A := Mono + '\a';
  // el vecino
  var B := Mono + '\b';
  Secreto := B + '\secreto.txt';
  Extra := B + '\extra.txt';
  CreaCarpeta(A);
  CreaCarpeta(B);
  EscribeDos(A + '\uno.txt', 'uno de a'#10);
  EscribeDos(Secreto, 'SECRETO-BASE'#10);
  Git(Mono, ['init', '-q', '-b', 'main']);
  Git(Mono, ['add', '.']);
  Git(Mono, ['commit', '-qm', 'base']);
  Git(Mono, ['switch', '-qc', 'otra']);
  EscribeDos(Secreto, 'SECRETO-OTRA'#10);
  EscribeDos(Extra, 'solo en otra'#10);
  Git(Mono, ['add', '.']);
  Git(Mono, ['commit', '-qm', 'otra']);
  Git(Mono, ['switch', '-q', 'main']);
  // un cambio del vecino, sin guardar
  EscribeDos(Secreto, 'SECRETO-SIN-COMMIT'#10);
  // y algo que anadir, en lo de la sesion
  EscribeDos(A + '\nuevo.txt', 'nuevo'#10);
  var Srv_: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + A], 120, '', '', 'git-jaula');
  // J1 - la raiz del repo, por ENCIMA de la raiz de la sesion
  var Antes := FotoTodo;
  // (1.19.0: cada comando con sus campos, sin args) (worktree add lo negaba ya otra regla, GIT-018: dentro del propio repo.
  // Aqui cuenta solo que la negativa sea la de la jaula, que va antes)
  var Pasan: TArray<string> := nil;
  var Fugas: TArray<string> := nil;
  var LosCmd1: TArray<string> := ['status', 'diff', 'log', 'show', 'branch', 'stash', 'stash', 'stash', 'switch', 'switch',
    'merge', 'add', 'restore', 'commit', 'tag', 'config', 'pull', 'fetch', 'push', 'worktree', 'worktree'];
  var LosMas_1: TArray<TJson> := [Dic([]), Dic([]), Dic([]), Dic(['ref', 'otra']), Dic([]), Dic([]), Dic(['action', 'list']),
    Dic(['action', 'pop']), Dic(['branch', 'otra']), Dic(['branch', 'mia', 'create', True]), Dic(['branch', 'otra']),
    Dic(['paths', Lista(['.'])]), Dic(['paths', Lista(['.'])]), Dic(['message', 'desde a']), Dic(['name', 'v9']),
    Dic(['name', 'user.name', 'message', 'intruso']), Dic([]), Dic([]), Dic([]), Dic(['action', 'list']),
    Dic(['action', 'add', 'path', A + '\wt', 'ref', 'otra'])];
  for var N1 := 0 to 20 do
  begin
    Cmd := LosCmd1[N1];
    var Mas_ := LosMas_1[N1];
    R := Llama('delphi_git', Con(Dic(['repo', A, 'command', Cmd]), Mas_));
    Nombre := Cmd;
    for var K in Mas_.Textos do
      if K <> 'path' then
        Nombre := Nombre + Format(' %s=%s', [K, Mas_.Debe(K).Txt]);
    if not Abre(R, SR_GIT_REPO_FUERA_FMT) then
      Pasan := Pasan + [Format('%s: %s', [Nombre, Corto(R)])];
    if R.Contains('SECRETO') or R.Contains('solo en otra') or R.Contains('secreto.txt') then
      Fugas := Fugas + [Format('%s: %s', [Nombre, Corto(R, 200)])];
  end;
  Check(Format('J1 con la raiz del repo por ENCIMA de la raiz de la sesion, los %d comandos se niegan (GIT-041)',
    [Length(LosCmd1)]), Pasan = nil, Junta(Copy(Pasan, 0, 4)));
  Check('J1 ...y ninguna respuesta ensena nada del vecino (su fichero, su contenido)', Fugas = nil, Junta(Copy(Fugas, 0, 3)));
  var Despues := FotoTodo;
  Check('J1 ...y fuera no se ha tocado nada: el fichero del vecino, la rama, la historia, el stash, los tags, la ' +
      'configuracion', Iguales(Despues, Antes), Dice([Copy(Junta(Antes), 1, 400), Copy(Junta(Despues), 1, 400)]));
  R := Llama('delphi_read', ['path', Secreto]);
  Check('J1 (control) la jaula de ficheros ya lo negaba', Es(R, SR_JAIL_FMT), Corto(R));
  // J4 - init en una carpeta de la sesion, bajo el repo de otro: hace el SUYO
  var R0 := Llama('delphi_git', ['repo', A, 'command', 'init']);
  var Pasos: TArray<string> := [Llama('delphi_git', ['repo', A, 'command', 'config', 'name', 'user.name', 'message', 'jaula']),
    Llama('delphi_git', ['repo', A, 'command', 'config', 'name', 'user.email', 'message', 'jaula@example.com']),
    Llama('delphi_git', ['repo', A, 'command', 'add', 'paths', Lista(['.'])]),
    Llama('delphi_git', ['repo', A, 'command', 'commit', 'message', 'lo mio'])];
  var St := Llama('delphi_git', ['repo', A, 'command', 'status']);
  Check('J4 init en una carpeta de la sesion hace SU repo alli, y git trabaja ya sobre ese', not Fallo(R0) and
    (Fallos(Pasos) = '') and not Fallo(St) and TDirectory.Exists(A + '\.git') and not St.Contains('secreto'),
  Corto(R0 + ' | ' + string.Join(' | ', Pasos) + ' | ' + St, 300));
  Check('J4 ...y lo de fuera sigue como estaba (el commit fue al repo nuevo)',
    Iguales(Copy(FotoTodo, 0, 7), Copy(Antes, 0, 7)), Dice([Copy(Junta(Antes), 1, 400)]));
  Cierra(Srv_);
  // J2 - el control: un repo que vive DENTRO de las raices, desde su raiz y desde una subcarpeta
  var Dentro_ := Base + '\dentro';
  Repo_ := Dentro_ + '\repo';
  var SUB := Repo_ + '\sub\mas';
  CreaCarpeta(SUB);
  EscribeDos(Repo_ + '\raiz.txt', 'raiz'#10);
  EscribeDos(SUB + '\hoja.txt', 'hoja'#10);
  Git(Repo_, ['init', '-q', '-b', 'main']);
  Git(Repo_, ['add', '.']);
  Git(Repo_, ['commit', '-qm', 'base']);
  EscribeDos(Repo_ + '\raiz.txt', 'raiz cambiada'#10);
  EscribeDos(SUB + '\nueva.txt', 'nueva'#10);
  // J3 - un worktree enlazado DENTRO de las raices de un repo de FUERA
  var Enlazado := Dentro_ + '\enlazado';
  Git(Mono, ['worktree', 'add', '--detach', Enlazado, 'otra']);
  // J5 - un repo bare dentro de las raices
  var Bare := Dentro_ + '\bare.git';
  Git(Dentro_, ['clone', '-q', '--bare', Repo_, Bare]);
  // J6 - una carpeta que no es un repo
  var Nada := Dentro_ + '\nada';
  CreaCarpeta(Nada);
  // J7 - espacios y un acento en la ruta del repo
  var Raro := Dentro_ + '\mi repo de año';
  CreaCarpeta(Raro + '\sub carpeta');
  EscribeDos(Raro + '\sub carpeta\uno.txt', 'uno'#10);
  Git(Raro, ['init', '-q', '-b', 'main']);
  Git(Raro, ['add', '.']);
  Git(Raro, ['commit', '-qm', 'base']);
  EscribeDos(Raro + '\sub carpeta\dos.txt', 'dos'#10);
  Srv_ := Arranca(['DELPHI_MCP_ROOTS=' + Dentro_], 120, '', '', 'git-jaula-2');
  var S1 := G(Repo_, Dic(['command', 'status']));
  var S2 := G(SUB, Dic(['command', 'status']));
  Check('J2 un repo que vive dentro de las raices: status desde su raiz y desde una subcarpeta, y dicen lo mismo',
    not Fallo(S1) and (S1 = S2) and S1.Contains('raiz.txt') and S1.Contains('sub/mas/nueva.txt'), Corto(S1 + ' | ' + S2, 300));
  // (paths relativas a "repo": "." es la subcarpeta)
  Pasos := [G(SUB, Dic(['command', 'config', 'name', 'user.name', 'message', 'jaula'])),
    G(SUB, Dic(['command', 'config', 'name', 'user.email', 'message', 'jaula@example.com'])),
    G(SUB, Dic(['command', 'add', 'paths', Lista(['.'])])),
    G(SUB, Dic(['command', 'commit', 'message', 'desde la subcarpeta']))];
  var EnCommit := Git(Repo_, ['show', '--stat', '--format=', 'HEAD']);
  Check('J2 ...add . desde la subcarpeta anade lo de la subcarpeta, y commit lo guarda',
    (Fallos(Pasos) = '') and EnCommit.Contains('sub/mas/nueva.txt') and not EnCommit.Contains('raiz.txt'),
  Corto(string.Join(' | ', Pasos) + ' | ' + EnCommit, 300));
  Pasos := [G(SUB, Dic(['command', 'stash'])), G(SUB, Dic(['command', 'stash', 'action', 'list']))];
  var Aparcado := LeeUno(Repo_ + '\raiz.txt');
  Pasos := Pasos + [G(SUB, Dic(['command', 'stash', 'action', 'pop'])),
    G(SUB, Dic(['command', 'switch', 'branch', 'otra', 'create', True])), G(SUB, Dic(['command', 'switch', 'branch', 'main'])),
    G(SUB, Dic(['command', 'log'])), G(SUB, Dic(['command', 'diff']))];
  Check('J2 ...y stash, stash pop, switch, log y diff, tambien desde la subcarpeta',
    (Fallos(Pasos) = '') and (Aparcado = 'raiz') and (LeeUno(Repo_ + '\raiz.txt') = 'raiz cambiada') and
  Pasos[High(Pasos)].Contains('raiz cambiada'), Corto(string.Join(' | ', Pasos), 400));
  Antes := FotoTodo;
  Pasos := [G(Enlazado, Dic(['command', 'status'])), G(Enlazado, Dic(['command', 'log'])), G(Enlazado, Dic(['command', 'stash'])),
    G(Enlazado, Dic(['command', 'commit', 'message', 'x']))];
  Check('J3 un worktree enlazado de un repo de FUERA: su carpeta de git esta fuera, y se niega',
    Todos(Pasos, function(const X: string): Boolean
    begin
      Result := Abre(X, SR_GIT_REPO_FUERA_FMT);
    end) and Iguales(FotoTodo, Antes),
    Corto(string.Join(' | ', Pasos), 300));
  var R1 := G(Bare, Dic(['command', 'log']));
  var R2 := G(Bare, Dic(['command', 'branch']));
  Check('J5 un repo bare dentro de las raices (sin arbol de trabajo): log y branch contestan', not Fallo(R1) and
    R1.Contains('base') and not Fallo(R2) and R2.Contains('main'), Corto(R1 + ' | ' + R2));
  R := G(Nada, Dic(['command', 'status']));
  Check('J6 una carpeta que no es un repo: lo dice git, como antes (GIT-082 NOT_FOUND desde la 1.22.2: no hay repo, no ' +
      'es una negativa)', Abre(R, SR_GIT_NO_ES_REPO_FMT) and (Resultado(R) = 'NOT_FOUND') and
    R.Contains('not a git repository'), Corto(R));
  Pasos := [G(Raro + '\sub carpeta', Dic(['command', 'status'])),
    G(Raro + '\sub carpeta', Dic(['command', 'add', 'paths', Lista(['.'])])), G(Raro, Dic(['command', 'stash'])),
    G(Raro, Dic(['command', 'stash', 'action', 'pop'])), G(Raro, Dic(['command', 'log']))];
  Check('J7 un repo con espacios y un acento en la ruta: status, add, stash, pop y log llegan enteros a git',
    (Fallos(Pasos) = '') and Pasos[0].Contains('dos.txt') and Pasos[High(Pasos)].Contains('base') and Existe(Raro + '\sub carpeta\dos.txt'),
  Corto(string.Join(' | ', Pasos), 400));
  // J8 - "repo" es la propia .git
  var Gitdir := Repo_ + '\.git';
  var DentroAntes := Nombres(Gitdir);
  R1 := G(Gitdir, Dic(['command', 'status']));
  R2 := G(Gitdir, Dic(['command', 'switch', 'branch', 'otra']));
  var R3 := G(Gitdir, Dic(['command', 'log']));
  Check('J8 con "repo" en la propia .git: status y switch dicen que ahi no hay arbol de trabajo, log contesta, y DENTRO ' +
      'de .git no aparece nada', Abre(R1, SR_GIT_EXIT_FMT) and R1.Contains('work tree') and Abre(R2, SR_GIT_EXIT_FMT) and
    not Fallo(R3) and R3.Contains('base') and (LosQue(Nombres(Gitdir), function(const F: string): Boolean
    begin
      Result := F.EndsWith('.txt');
    end) = nil) and (LeeUno(Repo_ + '\raiz.txt') = 'raiz cambiada'), Corto(string.Join(' | ', [R1, R2, R3]), 300) +
  Format(' | nuevo en .git: %s', [Junta(Menos(Menos(Nombres(Gitdir), nil), Menos(DentroAntes, nil)))]));
  // J9-J11 - el REMOTO: una carpeta de fuera, una de dentro, y las opciones fuera de las raices (DENTRO)
  var Ajeno := Base + '\ajeno.git';
  var MIO := Dentro_ + '\mio.git';
  Git(Base, ['clone', '-q', '--bare', Mono, Ajeno]);
  Git(Dentro_, ['clone', '-q', '--bare', Repo_, MIO]);
  Git(Repo_, ['remote', 'add', 'origin', MIO]);
  Git(Repo_, ['remote', 'add', 'vecino', Ajeno]);
  // relativa: desde la raiz del repo, ../../ajeno.git es la de fuera
  Git(Repo_, ['remote', 'add', 'relvecino', '../../ajeno.git']);
  Git(Repo_, ['branch', 'x1']);
  Antes := [Refs(Ajeno)];
  var AntesBajado := BajadoTodo;
  var URL := 'file:///' + Ajeno.Replace('\', '/');
  // 1.19.0: remote es el NOMBRE de un remoto del repo, y por el se juzgan sus direcciones; sin remote, todos (lo que hacia
  // --all, que ya no existe)
  Pasan := nil;
  var LosCmd2: TArray<string> := ['fetch', 'pull', 'push', 'fetch', 'fetch', 'push'];
  var LosCampos2: TArray<TJson> := [Dic(['remote', 'vecino']), Dic(['remote', 'vecino', 'branch', 'main']),
    Dic(['remote', 'vecino', 'ref', 'x1']), Dic([]), Dic(['remote', 'relvecino']), Dic(['remote', 'relvecino', 'ref', 'x1'])];
  for var N2 := 0 to 5 do
  begin
    Cmd := LosCmd2[N2];
    Campos := LosCampos2[N2];
    R := G(Repo_, TJson.De(EnJson(Con(Dic(['command', Cmd]), Campos))));
    if not Abre(R, SR_GIT_REMOTO_FUERA_FMT) then
      Pasan := Pasan + [Format('%s %s: %s', [Cmd, Campos.Txt, Corto(R)])];
  end;
  Check('J9 un remoto del repo que es una carpeta de FUERA de las raices se niega (GIT-044): por su nombre, sin ' +
      'nombrarlo y con su direccion relativa, en fetch, pull y push', Pasan = nil, Junta(Copy(Pasan, 0, 3)));
  // ...y su ruta, su file:// o una ruta relativa ya no se escriben en la llamada: no son un remoto del repo (GIT-049)
  Pasan := nil;
  var LosCmd3: TArray<string> := ['fetch', 'fetch', 'pull', 'push', 'push', 'fetch', 'push'];
  var LosCampos3: TArray<TJson> := [Dic(['remote', Ajeno]), Dic(['remote', URL]), Dic(['remote', Ajeno, 'branch', 'main']),
    Dic(['remote', Ajeno, 'ref', 'x1']), Dic(['remote', URL, 'ref', 'x1']), Dic(['remote', '../../ajeno.git']),
    Dic(['remote', '../../ajeno.git', 'ref', 'x1'])];
  for var N3 := 0 to 6 do
  begin
    Cmd := LosCmd3[N3];
    Campos := LosCampos3[N3];
    R := G(Repo_, TJson.De(EnJson(Con(Dic(['command', Cmd]), Campos))));
    if not Abre(R, SR_GIT_REMOTO_NO_ESTA_FMT) then
      Pasan := Pasan + [Format('%s %s: %s', [Cmd, Cola(Campos.Txt, 40), Corto(R)])];
  end;
  Check('J9 ...y su ruta, su file:// o una ruta relativa escritas en la llamada no son un remoto del repo (GIT-049)',
    Pasan = nil, Junta(Copy(Pasan, 0, 3)));
  Check('J9 ...y fuera no ha cambiado nada, ni se ha bajado nada de alli', (Refs(Ajeno) = Antes[0]) and
    Iguales(BajadoTodo, AntesBajado), Format('%s | %s', [Corto(Refs(Ajeno)), Corto(string.Join(' ', BajadoTodo))]));
  // (fetch sin remoto los juzga todos)
  Git(Repo_, ['remote', 'remove', 'vecino']);
  Git(Repo_, ['remote', 'remove', 'relvecino']);
  // 1.19.0: por su nombre, con su direccion absoluta (origin) o relativa a la raiz del arbol (relmio); lo que se envia, ramas
  // por su nombre
  Git(Repo_, ['remote', 'add', 'relmio', '../mio.git']);
  Git(Repo_, ['branch', 'por-relativa']);
  Git(Repo_, ['branch', 'por-nombre']);
  var MioAntes := Refs(MIO);
  // relativa a la RAIZ del arbol, se llame desde donde se llame: asi la resuelve git (medido), y asi tiene que juzgarla la
  // puerta
  Pasos := [G(Repo_, Dic(['command', 'push', 'remote', 'relmio', 'ref', 'por-relativa'])),
    G(Repo_, Dic(['command', 'push', 'remote', 'origin', 'ref', 'por-nombre'])),
    G(Repo_, Dic(['command', 'fetch', 'remote', 'origin'])), G(Repo_, Dic(['command', 'fetch', 'remote', 'relmio'])),
    G(Repo_, Dic(['command', 'fetch'])), G(SUB, Dic(['command', 'fetch', 'remote', 'relmio']))];
  Check('J10 un remoto que es una carpeta de DENTRO: push y fetch por su nombre, con su direccion absoluta y relativa, ' +
      'sin nombrarlo y desde una subcarpeta', (Fallos(Pasos) = '') and Refs(MIO).Contains('por-relativa') and Refs(MIO).Contains('por-nombre') and (Refs(MIO) <> MioAntes),
  Fallos(Pasos, 200) + Corto(Refs(MIO), 300));
  // J11 - 1.19.0: fetch y push no toman opciones (la llamada vieja con args, GIT-068, la mide UNA vez test_git_argfilter:
  // revisor de baterias de la 1.27); una opcion escrita en un campo con tipo la niega su juez
  MioAntes := Refs(MIO);
  var Mal: TArray<string> := nil;
  var LosCmd4: TArray<string> := ['fetch', 'push', 'push', 'push'];
  var LosCampos4: TArray<TJson> := [Dic(['remote', '--upload-pack=x']), Dic(['remote', '--repo=' + MIO]),
    Dic(['remote', 'origin', 'ref', '--force']), Dic(['remote', 'origin', 'ref', '--tags'])];
  var LosNombre4: TArray<string> := [SR_GIT_REMOTO_NO_ESTA_FMT, SR_GIT_REMOTO_NO_ESTA_FMT, SR_GIT_PUSH_NOMBRE_FMT,
    SR_GIT_PUSH_NOMBRE_FMT];
  for var N4 := 0 to 3 do
  begin
    Cmd := LosCmd4[N4];
    Campos := LosCampos4[N4];
    Nombre := LosNombre4[N4];
    R := G(Repo_, TJson.De(EnJson(Con(Dic(['command', Cmd]), Campos))));
    if not Abre(R, Nombre) then
      Mal := Mal + [Format('%s %s: %s', [Cmd, Campos.Txt, Corto(R)])];
  end;
  var TrasMalas := Refs(MIO);
  var Bien: TArray<string> := [G(Repo_, Dic(['command', 'fetch', 'remote', 'origin'])),
    G(Repo_, Dic(['command', 'push', 'remote', 'origin', 'ref', 'main']))];
  Check('J11 fetch y push no toman opciones: escritas en remote o ref, las niega su juez (GIT-049, GIT-046); control: ' +
      'fetch y push por su nombre', (Mal = nil) and (TrasMalas = MioAntes) and
    (Fallos(Bien) = ''), Junta(Mal) + Fallos(Bien) + Corto(TrasMalas, 300));
  // J12 - lo que push ENVIA: nombres. Un repo aparte, con la historia local divergida de la del remoto (que es una carpeta de
  // dentro)
  var Envio := Dentro_ + '\envio';
  var EnvioGIT := Dentro_ + '\envio.git';
  CreaCarpeta(Envio);
  EscribeDos(Envio + '\uno.txt', 'base'#10);
  Git(Envio, ['init', '-q', '-b', 'main']);
  Git(Envio, ['config', 'user.name', 'jaula']);
  Git(Envio, ['config', 'user.email', 'jaula@example.com']);
  Git(Envio, ['add', '.']);
  Git(Envio, ['commit', '-qm', 'base']);
  EscribeDos(Envio + '\uno.txt', 'lo del remoto'#10);
  Git(Envio, ['commit', '-qam', 'lo del remoto']);
  Git(Envio, ['branch', 'sobra']);
  Git(Dentro_, ['clone', '-q', '--bare', Envio, EnvioGIT]);
  Git(Envio, ['remote', 'add', 'origin', EnvioGIT]);
  Git(Envio, ['reset', '-q', '--hard', 'HEAD~1']);
  EscribeDos(Envio + '\uno.txt', 'lo local'#10);
  Git(Envio, ['commit', '-qam', 'lo local']);
  var Alli := Refs(EnvioGIT);
  Pasan := nil;
  // 1.19.0: lo que se envia va en ref, UN nombre: las formas de forzar, borrar o emparejar no lo son
  for var Ref in ['+main', ':sobra', '+HEAD:refs/heads/main', 'main:'] do
  begin
    R := G(Envio, Dic(['command', 'push', 'remote', 'origin', 'ref', Ref]));
    if not Abre(R, SR_GIT_PUSH_NOMBRE_FMT) then
      Pasan := Pasan + [Format('%s: %s', [Ref, Corto(R)])];
  end;
  Check('J12 lo que push envia son NOMBRES: lo que reescribiria o borraria en el remoto se niega (GIT-046)', Pasan = nil,
    Junta(Copy(Pasan, 0, 3)));
  Check('J12 ...y en el remoto sigue todo como estaba: la rama, con lo suyo, y la que sobraba', (Refs(EnvioGIT) = Alli) and
    Alli.Contains('sobra'), Format('%s | antes: %s', [Corto(Refs(EnvioGIT)), Corto(Alli)]));
  R := G(Envio, Dic(['command', 'push', 'remote', 'origin', 'ref', 'main']));
  Check('J12 (control) el push de siempre, con las historias divergidas, lo niega git y el remoto no cambia',
    Abre(R, SR_GIT_EXIT_FMT) and (Refs(EnvioGIT) = Alli), Corto(R));
  Git(Envio, ['branch', 'nueva']);
  // 1.19.0: local:remoto ya no se escribe; las ramas que antes nombraba el par las pone el andamio, y van por su nombre
  Git(Envio, ['branch', 'copia']);
  Git(Envio, ['branch', 'anterior', 'HEAD~1']);
  Pasos := [G(Envio, Dic(['command', 'push', 'remote', 'origin', 'ref', 'nueva'])),
    G(Envio, Dic(['command', 'push', 'remote', 'origin', 'ref', 'copia'])),
    G(Envio, Dic(['command', 'push', 'remote', 'origin', 'ref', 'anterior']))];
  Check('J12 (control) lo que ANADE pasa: ramas nuevas por su nombre', (Fallos(Pasos) = '') and TraeTodas(Refs(EnvioGIT), ['nueva', 'copia', 'anterior', 'sobra']),
  Fallos(Pasos, 200) + Corto(Refs(EnvioGIT), 300));
  // J9 (cuarta revision) - la ruta relativa se juzga desde la RAIZ del arbol: desde la subcarpeta, ../../ajeno.git cae dentro;
  // desde la raiz, que es desde donde la resuelve git, es la carpeta de fuera. 1.19.0: la ruta es la direccion de un remoto
  // del repo, no un texto de la llamada
  Git(Repo_, ['remote', 'add', 'relvecino', '../../ajeno.git']);
  Antes := [Refs(Ajeno)];
  AntesBajado := BajadoTodo;
  R := G(SUB, Dic(['command', 'fetch', 'remote', 'relvecino']));
  Git(Repo_, ['remote', 'remove', 'relvecino']);
  Check('J9 ...y una ruta relativa se juzga desde la RAIZ del arbol, se llame desde donde se llame: desde una ' +
      'subcarpeta, ../../ajeno.git es la carpeta de FUERA', Abre(R, SR_GIT_REMOTO_FUERA_FMT) and
    Iguales(BajadoTodo, AntesBajado), Corto(R));
  // J16 (control, antes de anadir remotos raros al repo) - push sin nombres desde un repo corriente
  R0 := G(Repo_, Dic(['command', 'push', 'remote', 'origin', 'ref', 'main']));
  // (1.19.0: sin --set-upstream; la rama de seguimiento la pone el andamio)
  Git(Repo_, ['branch', '--set-upstream-to=origin/main', 'main']);
  R := G(Repo_, Dic(['command', 'push', 'remote', 'origin']));
  Check('J16 (control) push sin nombres desde un repo corriente funciona', not Fallo(R0) and LlegoAGit(R0) and not Fallo(R) and LlegoAGit(R),
    Corto(R0 + ' | ' + R));
  // J13 - las formas de la direccion de un remoto
  var CONEspacio := Dentro_ + '\mi repo.git';
  Git(Dentro_, ['clone', '-q', '--bare', Repo_, CONEspacio]);
  var URLDentro := 'file:///' + CONEspacio.Replace('\', '/');
  Git(Repo_, ['remote', 'add', 'dosbarras', 'file://' + Ajeno.Replace('\', '/')]);
  // 1.19.0: una direccion solo llega como la de un remoto del repo (escrita en remote no es un remoto: GIT-049, en J9); la
  // codificada tambien, asi
  Git(Repo_, ['remote', 'add', 'codificada', URLDentro.Replace(' ', '%20')]);
  Git(Repo_, ['branch', 'x5']);
  Pasan := nil;
  var LosCmd5: TArray<string> := ['fetch', 'fetch', 'push'];
  var LosCampos5: TArray<TJson> := [Dic(['remote', 'codificada']), Dic(['remote', 'dosbarras']),
    Dic(['remote', 'dosbarras', 'ref', 'x5'])];
  for var N5 := 0 to 2 do
  begin
    Cmd := LosCmd5[N5];
    Campos := LosCampos5[N5];
    R := G(Repo_, TJson.De(EnJson(Con(Dic(['command', Cmd]), Campos))));
    if not Abre(R, SR_GIT_REMOTO_ILEGIBLE_FMT) then
      Pasan := Pasan + [Format('%s %s: %s', [Cmd, Campos.Txt, Corto(R)])];
  end;
  Check('J13 de file:// se admite UNA forma: con algo codificado (%xx) o con dos barras se niega (GIT-045), como ' +
      'direccion de un remoto del repo', Pasan = nil, Junta(Copy(Pasan, 0, 3)));
  Check('J13 ...y fuera no ha cambiado nada, ni se ha bajado nada', (Refs(Ajeno) = Antes[0]) and
    Iguales(BajadoTodo, AntesBajado), Format('%s | %s', [Corto(Refs(Ajeno)), Corto(string.Join(' ', BajadoTodo))]));
  Git(Repo_, ['remote', 'add', 'conespacio', URLDentro]);
  R := G(Repo_, Dic(['command', 'fetch', 'remote', 'conespacio']));
  Check('J13 (control) file:///<unidad>:/<ruta> de una carpeta de dentro, con su espacio tal cual, funciona', not Fallo(R) and LlegoAGit(R),
    Corto(R));
  // J14 - un worktree enlazado de DENTRO cuyo repo vive FUERA, de remoto (1.19.0: como direccion de un remoto del repo; la
  // rama x6, la que push enviaria)
  Git(Repo_, ['remote', 'add', 'enlazado', Enlazado]);
  Git(Repo_, ['branch', 'x6']);
  Antes := FotoTodo;
  AntesBajado := BajadoTodo;
  Pasan := nil;
  var LosCmd6: TArray<string> := ['fetch', 'pull', 'push'];
  var LosCampos6: TArray<TJson> := [Dic(['remote', 'enlazado']), Dic(['remote', 'enlazado', 'branch', 'main']),
    Dic(['remote', 'enlazado', 'ref', 'x6'])];
  for var N6 := 0 to 2 do
  begin
    Cmd := LosCmd6[N6];
    Campos := LosCampos6[N6];
    R := G(Repo_, TJson.De(EnJson(Con(Dic(['command', Cmd]), Campos))));
    if not Abre(R, SR_GIT_REMOTO_FUERA_FMT) then
      Pasan := Pasan + [Format('%s: %s', [Cmd, Corto(R)])];
  end;
  Check('J14 un remoto del repo que es una carpeta de DENTRO cuyo repo vive FUERA (un worktree enlazado) se niega (GIT-044)',
    Pasan = nil, Junta(Copy(Pasan, 0, 3)));
  Check('J14 ...y fuera no ha cambiado nada, ni se ha bajado nada de alli', Iguales(FotoTodo, Antes) and
    Iguales(BajadoTodo, AntesBajado) and not Git(Mono, ['branch', '-a']).Contains('x6'),
    Dice([Copy(Junta(Antes), 1, 400)]));
  // J14 - ...y una carpeta-remoto es una carpeta que ESTA: el fichero puntero del worktree, o una ruta a la que git le pone el
  // .git, no lo son
  Antes := FotoTodo;
  AntesBajado := BajadoTodo;
  var Puntero := Enlazado + '\.git';
  // 1.19.0: como direcciones de remotos del repo; su negativa es la de una direccion que no se lee (GIT-045): escritas en la
  // llamada eran GIT-049
  Git(Repo_, ['remote', 'add', 'puntero', Puntero]);
  Git(Repo_, ['remote', 'add', 'sinpunto', MIO.Substring(0, Length(MIO) - 4)]);
  Git(Repo_, ['branch', 'x7']);
  Pasan := nil;
  var LosCmd7: TArray<string> := ['fetch', 'push', 'fetch'];
  var LosCampos7: TArray<TJson> := [Dic(['remote', 'puntero']), Dic(['remote', 'puntero', 'ref', 'x7']),
    Dic(['remote', 'sinpunto'])];
  for var N7 := 0 to 2 do
  begin
    Cmd := LosCmd7[N7];
    Campos := LosCampos7[N7];
    R := G(Repo_, TJson.De(EnJson(Con(Dic(['command', Cmd]), Campos))));
    if not Abre(R, SR_GIT_REMOTO_ILEGIBLE_FMT) then
      Pasan := Pasan + [Format('%s %s: %s', [Cmd, Campos.Txt, Corto(R)])];
  end;
  Check(Format('J14 ...y una carpeta-remoto es una carpeta que ESTA: el fichero puntero del worktree (es un fichero: ' +
      '%s) y una ruta sin su .git, como direccion de un remoto, se niegan (GIT-045), y fuera no cambia nada',
    [BoolToStr(TFile.Exists(Puntero), True)]), TFile.Exists(Puntero) and (Pasan = nil) and Iguales(FotoTodo, Antes) and
    Iguales(BajadoTodo, AntesBajado) and not Git(Mono, ['branch', '-a']).Contains('x7'),
    Junta(Copy(Pasan, 0, 3)) + Corto(string.Join(' ', BajadoTodo)));
  // J15 - la forma corta de ssh sin usuario, en un remoto del repo. Su host SI esta en GitRemotes (servidor propio): asi se
  // mide que un host:ruta RECONOCIDO y PERMITIDO llega a git (donde el DNS falla), no que se niega por "forma" (GIT-045) ni,
  // con la lista vacia, por la lista (GIT-004). GitUrlHost y ClaseDeDireccion son UN solo lector (host:ruta tambien, no solo
  // user@host:).
  Git(Repo_, ['remote', 'add', 'corto', 'maquina-que-no-existe.invalid:org/repo.git']);
  var Srv15: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Dentro_, 'DELPHI_MCP_GIT_REMOTES=maquina-que-no-existe.invalid'], 120,
    '', '', 'git-jaula-j15');
  R := Srv15.Call('delphi_git', ['repo', Repo_, 'command', 'fetch', 'remote', 'corto']);
  Cierra(Srv15);
  Check('J15 un remoto del repo con direccion de ssh en su forma corta, sin usuario, LLEGA a git (se negaba por "forma ' +
      'ilegible" GIT-045)', Abre(R, SR_GIT_EXIT_FMT) and R.Contains('maquina-que-no-existe'), Corto(R, 400));
  // J15b - ...y la @ de la RUTA no es la del usuario (revisor "adivinar vs medir", 8-oct-2026, medido): con el host permitido
  // detras de una @ de la ruta, estas direcciones -que van a otra maquina- pasaban, porque GitUrlHost tomaba lo que seguia a
  // la ULTIMA @ de toda la cadena. La puerta las niega por SU host.
  Git(Repo_, ['remote', 'add', 'arroba1', 'otra-maquina.invalid:x@maquina-que-no-existe.invalid']);
  Git(Repo_, ['remote', 'add', 'arroba2', 'git@otra-maquina.invalid:x@maquina-que-no-existe.invalid']);
  var Srv15b: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Dentro_, 'DELPHI_MCP_GIT_REMOTES=maquina-que-no-existe.invalid'], 120,
    '', '', 'git-jaula-j15b');
  var Rs: TArray<string> := [Srv15b.Call('delphi_git', ['repo', Repo_, 'command', 'fetch', 'remote', 'arroba1']), Srv15b.Call('delphi_git', ['repo', Repo_, 'command', 'fetch',
    'remote', 'arroba2'])];
  Cierra(Srv15b);
  Check('J15b un remoto host:ruta o user@host:ruta con el host PERMITIDO detras de una @ de la ruta se niega por el ' +
      'host de verdad (GIT-005 nombra otra-maquina), sin llegar a git', Todos(Rs, function(const R: string): Boolean
    begin
      Result := Abre(R, SR_GIT_REMOTE_HOST_FMT) and R.Contains('"otra-maquina.invalid"');
    end), Corto(string.Join(' | ', Rs), 400));
  // J15c - ...y lo que git y OpenSSH parten de otra forma que la puerta (revisor de addc44e, medido con git real): un ?
  // delante de la @ y un @[ en la ruta. Con el host permitido delante, ssh iba a otra-maquina; ilegibles, GIT-062.
  Git(Repo_, ['remote', 'add', 'raro1', 'maquina-que-no-existe.invalid?@otra-maquina.invalid:x']);
  Git(Repo_, ['remote', 'add', 'raro2', 'git@maquina-que-no-existe.invalid:x@[otra-maquina.invalid]:y']);
  var Srv15c: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Dentro_, 'DELPHI_MCP_GIT_REMOTES=maquina-que-no-existe.invalid'], 120,
    '', '', 'git-jaula-j15c');
  Rs := [Srv15c.Call('delphi_git', ['repo', Repo_, 'command', 'fetch', 'remote', 'raro1']), Srv15c.Call('delphi_git', ['repo', Repo_, 'command', 'fetch',
    'remote', 'raro2'])];
  Cierra(Srv15c);
  Check('J15c un remoto con un ? delante de la @ o un @[ en la ruta: ilegible (GIT-062), sin llegar a git',
    Todos(Rs, function(const R: string): Boolean
    begin
      Result := Abre(R, SR_GIT_REMOTE_AMBIGUA_FMT);
    end), Corto(string.Join(' | ', Rs), 400));
  // J15d (1.7 de la 1.18.0) - el gemelo de J15: la MISMA forma corta host:ruta con su host FUERA de GitRemotes (que no esta
  // vacia: se mide la lista, no GIT-004) se niega por su host, sin llegar a git. Sin este, J15 tambien pasaria con una puerta
  // que dejara pasar toda forma corta.
  var Srv15d: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Dentro_, 'DELPHI_MCP_GIT_REMOTES=otra-maquina.invalid'], 120, '', '',
    'git-jaula-j15d');
  R := Srv15d.Call('delphi_git', ['repo', Repo_, 'command', 'fetch', 'remote', 'corto']);
  Cierra(Srv15d);
  Check('J15d ...y su gemelo: la misma forma corta con el host FUERA de GitRemotes se niega por el host (GIT-005 lo ' +
      'nombra), sin llegar a git', Abre(R, SR_GIT_REMOTE_HOST_FMT) and R.Contains('"maquina-que-no-existe.invalid"'),
    Corto(R, 400));
  // J15e (1.18.1) - el mismo remoto del repo con GitRemotes VACIA: su negativa es la de un remoto del repo (GIT-063), no
  // GIT-004, que aconsejaba usar el nombre del remoto - justo lo que se habia hecho (medido al publicar la 1.18.0: desde ella
  // toda direccion de un remoto pasa por la lista). J15f, su gemelo: una URL ESCRITA en la llamada sigue siendo GIT-004 (sin
  // el, J15e tambien pasaria con una puerta que diera siempre GIT-063). 1.19.0: la URL que se escribe en la llamada es la de
  // un clone (en remote no es un remoto: GIT-049)
  var Clon15f := Dentro_ + '\clon15f';
  var Srv15e: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Dentro_], 120, '', '', 'git-jaula-j15e');
  R := Srv15e.Call('delphi_git', ['repo', Repo_, 'command', 'fetch', 'remote', 'corto']);
  var Rf := Srv15e.Call('delphi_git', ['repo', Clon15f, 'command', 'clone', 'message',
    'https://maquina-que-no-existe.invalid/org/repo.git']);
  var Ru := Srv15e.Call('delphi_git', ['repo', Repo_, 'command', 'fetch', 'remote',
    'https://maquina-que-no-existe.invalid/org/repo.git']);
  Cierra(Srv15e);
  Check('J15e ...y con GitRemotes vacia, ese remoto del repo usado por su nombre se niega con GIT-063, que nombra el ' +
      'host y no aconseja usar el nombre, sin llegar a git', Abre(R, SR_GIT_REMOTE_DEL_REPO_OFF_FMT) and
    R.Contains('"maquina-que-no-existe.invalid"'), Corto(R, 400));
  Check('J15f ...y una URL escrita en la llamada (la de un clone), con la lista vacia, sigue siendo GIT-004 y no crea ' +
      'nada; en remote no es un remoto del repo (GIT-049)', Abre(Rf, SR_GIT_REMOTE_OFF_FMT) and not Existe(Clon15f) and
    Abre(Ru, SR_GIT_REMOTO_NO_ESTA_FMT), Corto(Rf, 300) + ' | ' + Corto(Ru, 200));
  // J16 - push sin nombres desde un repo ESPEJO
  var Espejo := Dentro_ + '\espejo.git';
  Git(Dentro_, ['clone', '-q', '--mirror', EnvioGIT, Espejo]);
  // aqui ya no esta; en el remoto, si
  Git(Espejo, ['branch', '-D', 'copia']);
  Alli := Refs(EnvioGIT);
  Rs := [G(Espejo, Dic(['command', 'push'])), G(Espejo, Dic(['command', 'push', 'remote', 'origin']))];
  // (1.19.0: --tags ya no existe)
  Check('J16 push sin nombres desde un repo ESPEJO se niega (GIT-048): lo que envia lo decide su configuracion, y ' +
      'quitaria del remoto lo que aqui ya no esta', Todos(Rs, function(const R: string): Boolean
    begin
      Result := Abre(R, SR_GIT_PUSH_CONFIG_FMT);
    end), Corto(string.Join(' | ', Rs), 400));
  Check('J16 ...y en el remoto sigue todo como estaba', (Refs(EnvioGIT) = Alli) and Alli.Contains('copia'),
    Format('%s | antes: %s', [Corto(Refs(EnvioGIT)), Corto(Alli)]));
  // J18 (1.18.1) - una ruta con su unidad virtual, como en todo argumento de ruta (WS-002): se expande antes de llegar a git.
  // Con args como contenido llegaba tal cual y git no encontraba nada (GIT-060, medido el 10-oct-2026). Solo el commit que
  // toco ese fichero: 'base' si, 'desde la subcarpeta' no. Con espacios y un acento llega entera. 1.19.0: la ruta va en paths,
  // no en args
  var L18 := G(Repo_, Dic(['command', 'log', 'paths', Lista([Virtual(Repo_ + '\raiz.txt')])]));
  Check('J18 log con una ruta de paths en su unidad virtual da el commit de ese fichero, y solo ese (daba GIT-060)',
    not Fallo(L18) and L18.Contains('base') and not L18.Contains('desde la subcarpeta'), Corto(L18, 300));
  // un commit que NO toca ese fichero: sin la ruta (tirada o partida), log lo ensenaria (con solo 'base' en el repo, el check
  // pasaba aunque la ruta no llegase; revisor 1.18.1)
  Git(Raro, ['commit', '-q', '--allow-empty', '-m', 'solo otro']);
  var L18b := G(Raro, Dic(['command', 'log', 'paths', Lista([Virtual(Raro + '\sub carpeta\uno.txt')])]));
  Check('J18 ...y con espacios y un acento en la ruta, llega entera', not Fallo(L18b) and L18b.Contains('base') and
    not L18b.Contains('solo otro'), Corto(L18b, 300));
  // J19 (1.18.1) - un UNC de ningun sitio en una ruta: git abria SMB hacia ese host con la cuenta del servicio, tambien en
  // solo lectura (21 s medidos; revisor de version de la 1.18.1). El host es de TEST-NET-1: nadie contesta, y si la negativa
  // fallara solo tardaria. 1.19.0: las rutas van en paths (una LISTA) y cada una pasa la puerta de entrada como todo parametro
  // de ruta, tambien la que va detras de una buena
  var Malas: TArray<string> := nil;
  var LosP8: TArray<TArray<string>> := [[Format('\\%s\s\x.txt', [HOST])], [Format('//%s/s/x.txt', [HOST])],
    [Format('\\%s\s x\y.txt', [HOST])], ['raiz.txt', Format('\\%s\s\x.txt', [HOST])], [Format('\\?\UNC\%s\s\x.txt', [HOST])]];
  var LosQue8: TArray<string> := [SR_JAIL_FMT, SR_JAIL_FMT, SR_JAIL_FMT, SR_JAIL_FMT, SR_GUARD_PREFIJO_DISPOSITIVO_FMT];
  for var N8 := 0 to 4 do
  begin
    var P := LosP8[N8];
    var Que := LosQue8[N8];
    var T0 := Segundos;
    R := G(Repo_, Dic(['command', 'log', 'paths', ListaDe(P)]));
    if not (Abre(R, Que) and (Segundos - T0 < 5)) then
      Malas := Malas + [Junta([Junta(P), Format('%.1f s', [Segundos - T0]), Corto(R, 160)])];
  end;
  Check('J19 un UNC de ningun sitio en paths (tambien //host, con espacios, detras de una ruta buena y \\?\UNC\) se ' +
      'niega en la puerta, sin que git abra la red', Malas = nil, Junta(Malas));
  R := G(Repo_, Dic(['command', 'log', 'paths', Lista(['srvq:\x.txt'])]));
  Check('J19 ...y una unidad virtual que no se sirve, en paths, por su nombre (llegaba a git tal cual: GIT-060)',
    Abre(R, SR_UNIT_UNKNOWN_FMT), Corto(R, 200));
  R := G(Repo_, Dic(['command', 'log', 'format', 'dated', 'paths', Lista(['raiz.txt'])]));
  Check('J19 control: un formato con = (format=dated) y una ruta relativa siguen llegando a git', not Fallo(R) and
    R.Contains('base'), Corto(R, 200));
  Cierra(Srv_);
  // J17 - las raices en una LETRA DE RED
  var RED := CarpetaDeRed('git_jaula');
  if RED = '' then
    Writeln('NOTA J17: sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide con git una ' +
        'raiz en una letra de red; la regla sola, en LspTests.Rutas')
  else
  begin
    // el repo de OTRO, en la misma unidad
    var MonoR := RED + '\mono';
    // ...con una raiz de la sesion dentro
    var AR := MonoR + '\a';
    // y otra raiz, con un repo que vive entero en ella
    var DentroR := RED + '\dentro';
    var RepoR := DentroR + '\repo';
    CreaCarpeta(AR);
    CreaCarpeta(RepoR + '\sub');
    EscribeDos(AR + '\uno.txt', 'uno'#10);
    EscribeDos(RepoR + '\sub\f.txt', 'f'#10);
    // un recurso cuyo dueno git no reconoce (el Samba de un NAS OMV da un SID sin traducir, medido el 3-dic-2026) y git niega
    // el repo ("dubious ownership"): la excepcion que el operador pone en su config global, aqui SOLO para los procesos de
    // esta bateria -su git y su servidor- y por entorno (el ambito de orden de git); la config global no se toca. El servidor
    // pasa su entorno a git
    var Confianza: TArray<string> := ['GIT_CONFIG_COUNT=1', 'GIT_CONFIG_KEY_0=safe.directory', 'GIT_CONFIG_VALUE_0=*'];
    Git(MonoR, ['init', '-q', '-b', 'main'], Confianza);
    Git(MonoR, ['add', '.'], Confianza);
    Git(MonoR, ['commit', '-qm', 'base'], Confianza);
    var Donde := Git(MonoR, ['rev-parse', '--show-toplevel'], Confianza);
    Check('J17 TESTIGO: en esa unidad git contesta la raiz del repo como UNC, no con la letra (si no, lo de abajo no ' +
        'mide nada)', Donde.StartsWith('//') and Donde.EndsWith('/mono'), Donde);
    Srv_ := Arranca(Confianza + ['DELPHI_MCP_ROOTS=' + AR + ';' + DentroR], 120, '', '', 'git-red');
    // (1.19.0: status siempre es --porcelain y log --oneline por defecto)
    Pasos := [G(RepoR, Dic(['command', 'init'])), G(RepoR, Dic(['command', 'status'])),
      G(RepoR, Dic(['command', 'config', 'name', 'user.name', 'message', 'Red'])),
      G(RepoR, Dic(['command', 'config', 'name', 'user.email', 'message', 'red@example.com'])),
      G(RepoR, Dic(['command', 'add', 'paths', Lista(['.'])])), G(RepoR, Dic(['command', 'commit', 'message', 'desde la letra de red'])),
      G(RepoR, Dic(['command', 'log'])), G(RepoR + '\sub', Dic(['command', 'status']))];
    var NoLlegan := '';
    for var P in Pasos do
      if Fallo(P) or not LlegoAGit(P) then
        NoLlegan := NoLlegan + Corto(P) + ' || ';
    Check('J17 un repo que vive dentro de una raiz declarada con la letra de red: init, status, config, add, commit y ' +
        'log trabajan, tambien desde una subcarpeta', (NoLlegan = '') and Pasos[6].Contains('desde la letra de red'), NoLlegan + Corto(Pasos[6]));
    // la SALIDA: git escribe la ruta de red (//host/recurso/...), que salia con el nombre de la maquina y en una forma que el
    // agente no puede devolver
    var HostLeido := (Donde.Split(['/'])[2]).ToLower;
    var Unidad := Format('srv%s:', [Copy(RED, 1, 1).ToLower]);
    Check('J17 lo que git escribe (init) sale con la unidad virtual y sin el nombre de la maquina',
      Pasos[0].ToLower.Contains(Unidad) and not Pasos[0].ToLower.Contains(HostLeido),
      Corto(Pasos[0], 300));
    var WT := DentroR + '\wt';
    R := G(RepoR, Dic(['command', 'worktree', 'action', 'add', 'path', WT, 'ref', 'HEAD']));
    // en la red Windows tarda a ratos en ensenar lo recien creado (su memoria de carpetas, 10 s): el propio git no veia su
    // worktree y a la segunda si, tambien con la 1.37.0 (medido el 23-dic-2026: 4 de 6 en un mal rato, 0 de 5 en otro)
    var Listada: TArray<string> := nil;
    var Veces_ := 0;
    while (Listada = nil) and (Veces_ < 6) do
    begin
      if Veces_ <> 0 then
        Sleep(3000);
      Inc(Veces_);
      LaLista := G(RepoR, Dic(['command', 'worktree', 'action', 'list']));
      for var L in Lineas(LaLista) do
        if (L.Trim <> '') and Palabras(L)[0].TrimRight(['/']).EndsWith('/wt') then
          Listada := Listada + [Palabras(L)[0]];
    end;
    if Veces_ > 1 then
      Writeln(Format('NOTA: J17 el worktree recien creado en la red no se veia hasta la vez %d: %s',
        [Veces_, Corto(LaLista, 120)]));
    Check('J17 worktree list ensena el worktree con la unidad virtual, sin el nombre de la maquina', not Fallo(R) and
      (Length(Listada) = 1) and Listada[0].ToLower.StartsWith(Unidad) and not LaLista.ToLower.Contains(HostLeido),
      Format('%s | %s', [Corto(R), Corto(LaLista, 300)]));
    R := G(RepoR, Dic(['command', 'worktree', 'action', 'remove', 'path', (if (Listada <> nil) then Listada[0] else WT)]));
    Check('J17 ...y esa ruta, tal como la ensena, se puede devolver: worktree remove la quita', (Listada <> nil) and
      not Fallo(R) and not Existe(WT), Format('%s | queda: %s', [Corto(R, 300), BoolToStr(Existe(WT), True)]));
    // lo que NO cambia: el repo de otro sigue fuera, y un agente no entra por el UNC
    Rs := [G(AR, Dic(['command', 'status'])), G(AR, Dic(['command', 'log'])),
      G(AR, Dic(['command', 'add', 'paths', Lista(['.'])]))];
    Check('J17 ...y el repo que vive POR ENCIMA de la raiz, en la misma unidad, sigue negado (GIT-041)',
      Todos(Rs, function(const R: string): Boolean
    begin
      Result := Abre(R, SR_GIT_REPO_FUERA_FMT);
    end), Corto(string.Join(' | ', Rs), 400));
    var Unc := (Donde.Substring(0, Length(Donde) - Length('/mono')) + '/dentro/repo/sub/f.txt').Replace('/', '\');
    R := Llama('delphi_read', ['path', Unc]);
    // la negativa DICE la forma declarada (con el mensaje de la jaula salia ya traducida por el enmascarador, y se
    // contradecia), y esa forma se puede usar
    var M := TRegEx.Match(R, '"([^"]+)"');
    var Ofrecida: string;
    if M.Success then
      Ofrecida := M.Groups[1].Value
    else
      Ofrecida := '';
    if Ofrecida <> '' then
      R2 := Llama('delphi_read', ['path', Ofrecida])
    else
      R2 := '<sin forma ofrecida>';
    Check('J17 ...y ese mismo fichero pedido por su ruta de red sigue negado, con su mensaje (GUARD-029), que dice su ' +
        'forma declarada; y por esa forma se lee', Abre(R, SR_JAIL_FORMA_DE_RED_FMT) and not R.ToLower.Contains(HostLeido) and
      Ofrecida.ToLower.StartsWith(Unidad) and not Fallo(R2) and R2.Contains('1|f'),
      Format('%s | %s', [Corto(R, 260), Corto(R2)]));
    R := Llama('delphi_read', ['path', (Donde.Substring(0, Length(Donde) - Length('/mono')) + '/fuera/x.txt').Replace('/',
      '\')]);
    Check('J17 ...y una ruta de red de ese mismo recurso que no es de ningun sitio declarado sigue fuera (GUARD-002), ' +
        'como siempre', Abre(R, SR_JAIL_FMT), Corto(R, 260));
    Cierra(Srv_);
  end;
  Git(Mono, ['worktree', 'remove', '--force', Enlazado]);
end;

initialization
  Apunta('git_jaula', 'test_git_jaula', TGitJaula);

end.
