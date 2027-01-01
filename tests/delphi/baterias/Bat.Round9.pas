unit Bat.Round9;

{ E2E battery for v0.62.0-beta - the field round-9 findings.

  Three more agents worked the 0.60 server through nothing but MCP on
  2026-08-25 (security, contracts, and a real programming job) and came back
  with another forty. This battery is the ones that became code.

    R1  git refuses an explicit remote URL unless the operator allowed the host
        (since 1.19.0 a remote goes by its NAME: a URL in the call is GIT-049,
        and the URL a named remote has still needs the operator's host)
    R3  a delete that did not delete says so instead of claiming success
    B1  git merge takes a branch name (or action=abort), never options
    B2  a test killed by the timeout is told apart from one that fails
    B3  diagnostics on a non-Delphi file refuses instead of looping forever
    B4  a read range that runs backwards is refused, not answered empty
    F1  an upload offset that lands mid-file is refused (it truncated the tail)
    F2  changeset preview re-validates the plan instead of trusting the stage
    F3  a second quarantined upload does not overwrite the first
    F4  a changeset id is a capability: status shows only its public half
    F6  ANY drive letter is masked, and a UNC host never travels
    M3  a project file is refused at stage, not at commit
    M3b ...and a .dpk is not one: it is a source, staged and written (the stage
        refused it with CHSET-018, "the commit would have refused it", and
        delphi_edit - the commit's own writer - writes it; measured 18-oct-2026)
    P3  rename answers 1-based lines (and line0 alongside)
    P4  git's own list of commands is complete
    P7  delphi_projects on a root that is not there is an error
    P8  symbols on a file that is not Delphi says so
    C1  create kind=unit says it needs "project", not "dir"
    C2  delphi_list accepts path= as well as root=
    C3  delphi_test says which platform it builds and runs
    C7  delete's answer does not contradict itself
    F11 a report kind nobody knows is announced, not silently refiled
    F12 components says when it ignores "filter"

  De tests\python\test_round9.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRound9 = class(TPrueba)
  strict private
    function Spawn(const ExtraEnv: array of const): TCliente;
    function J(const T: string): TJson;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound9.SitioDelExe: string;
begin
  Result := '';
end;

function TRound9.Spawn(const ExtraEnv: array of const): TCliente;
begin
  // mc.entorno quita las DELPHI_MCP_* heredadas (DELPHI_MCP_GIT_REMOTES incluida: R1 la quiere sin poner salvo en B)
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_ALLOW_TESTS=1'];
  Env := Env + EntornoDe(ExtraEnv);
  Result := Arranca(Env, 900);
end;

function TRound9.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

procedure TRound9.Mide;
var
  Orden: TArray<string>;
begin
  var A: TCliente := Spawn([]);
  // R1: git URLs
  var Repod := Base + '\repo';
  CreaCarpeta(Repod);
  A.Call('delphi_git', ['repo', Repod, 'command', 'init']);
  // 1.19.0: el remoto va por su NOMBRE; una URL escrita en la llamada no es un remoto del repo (GIT-049) y no se conecta a
  // ella
  var R := A.Call('delphi_git', ['repo', Repod, 'command', 'fetch', 'remote', 'http://127.0.0.1:3131/mcp']);
  Check('R1 una URL escrita en la llamada: no es un remoto del repo (GIT-049), sin conectar', Rechazado(R) and
    Es(R, SR_GIT_REMOTO_NO_ESTA_FMT) and R.Contains('(none)'), Copy(R, 1, 250));
  R := A.Call('delphi_git', ['repo', Base + '\clon', 'command', 'clone', 'message', 'https://198.51.100.7/evil.git']);
  Check('R1 clone con URL no permitida: RECHAZADO', Rechazado(R) and Es(R, SR_GIT_REMOTE_OFF_FMT), Copy(R, 1, 200));
  // (1.7.7) un nombre que NO es un remoto del repo - recien hecho, no tiene ninguno - ya no llega a git, que decia que
  // "origin" no parecia un repositorio: se dice aqui, con los remotos que hay. El remoto de verdad lo monta el git de la
  // maquina (la tool no anade remotos): es andamio
  R := A.Call('delphi_git', ['repo', Repod, 'command', 'push', 'remote', 'origin', 'ref', 'main']);
  Check('R1 un nombre que no es un remoto del repo: lo dice, con los que tiene (GIT-049)',
    Es(R, SR_GIT_REMOTO_NO_ESTA_FMT) and R.Contains('(none)'), Copy(R, 1, 250));
  // (1.38) ...y sin nombrar ninguno, en un repo que no tiene remotos: la orden no tiene a donde ir y se dice (GIT-106).
  // Llegaba a git, que aconseja "git remote add" - que esta tool no hace -, y fetch decia "done" sin hacer nada (los tests de
  // cliente de Sonnet y de Fable, 25-dic-2026: ROJO contra la r14)
  var Sin := DicDe(['pull', 'push', 'fetch', 'ls-remote'], function(C: string): string
begin
  Result := A.Call('delphi_git', ['repo', Repod, 'command', C]);
end);
  Check('R1 pull, push, fetch y ls-remote sin remotos y sin nombrar uno: GIT-106, sin llegar a git',
    Todos(Sin.Valores, function(const XLeido: TJson): Boolean
begin
  Result := Rechazado(XLeido.Txt) and Es(XLeido.Txt, SR_GIT_SIN_REMOTOS_FMT) and not LlegoAGit(XLeido.Txt);
end), string.Join(' | ', Cada(Sin.Textos, function(C: string): string
begin
  Result := Format('%s: %s', [C, Copy(Sin.Debe(C).Txt, 1, 110)]);
end)));
  // ...pero una rama que SIGUE A OTRA RAMA LOCAL (branch.<b>.remote = '.') si tiene a donde ir sin remotos: un pull mezcla la
  // local. GIT-106 lo negaba (rev7 y rev8 de la 1.38: ROJO contra el commit 4b7a3a75, que trajo GIT-106; antes funcionaba). El
  // repo, por el git de la maquina: es andamio
  var Sigue := Base + '\sigue_a_una_local';
  CreaCarpeta(Sigue);
  Ejecuta(['git', 'init', '-q', '-b', 'main'], Sigue);
  Ejecuta(['git', 'config', 'user.email', 'bateria@example.invalid'], Sigue);
  Ejecuta(['git', 'config', 'user.name', 'bateria'], Sigue);
  Escribe(Sigue + '\a.txt', 'uno'#10, Ansi);
  Ejecuta(['git', 'add', 'a.txt'], Sigue);
  Ejecuta(['git', 'commit', '-q', '-m', 'uno'], Sigue);
  Ejecuta(['git', 'branch', '--track', 'feat', 'main'], Sigue);
  Escribe(Sigue + '\a.txt', 'uno'#10'dos'#10, Ansi);
  Ejecuta(['git', 'commit', '-q', '-am', 'dos'], Sigue);
  Ejecuta(['git', 'switch', '-q', 'feat'], Sigue);
  R := A.Call('delphi_git', ['repo', Sigue, 'command', 'pull']);
  Check('R1 pull sin remotos en una rama que sigue a otra LOCAL: llega a git y trae lo de la otra (no GIT-106)',
    LlegoAGit(R) and not Fallo(R) and not Es(R, SR_GIT_SIN_REMOTOS_FMT) and
    (DeAnsi(Crudo(Sigue + '\a.txt')).Replace(#13#10, #10) = 'uno'#10'dos'#10), Copy(R, 1, 250));
  var Origen := Base + '\origen.git';
  // 1.19.0: las URLs, como remotos del repo con su nombre (andamio, por el git de la maquina)
  var LosOrden2: TArray<TArray<string>> := [['git', 'init', '-q', '--bare', Origen],
    ['git', 'remote', 'add', 'origin', Origen], ['git', 'remote', 'add', 'local', 'http://127.0.0.1:3131/mcp'],
    ['git', 'remote', 'add', 'evil', 'https://198.51.100.7/evil.git'],
    ['git', 'remote', 'add', 'otro', 'https://otro.example.org/x.git'],
    ['git', 'remote', 'add', 'permitido', 'https://permitido.invalid/x.git']];
  var LosDonde2: TArray<string> := [Base, Repod, Repod, Repod, Repod, Repod];
  for var N2 := 0 to 5 do
  begin
    Orden := LosOrden2[N2];
    var Donde := LosDonde2[N2];
    // un host .invalid (RFC 2606): example.com es real y el fetch abria HTTPS de verdad desde la maquina (revisor de baterias)
    Ejecuta(Orden, Donde);
  end;
  R := A.Call('delphi_git', ['repo', Repod, 'command', 'fetch', 'remote', 'local']);
  Check('R1 un remoto con una URL a localhost: RECHAZADO sin conectar', Rechazado(R) and
    Es(R, SR_GIT_REMOTE_DEL_REPO_OFF_FMT) and R.Contains('GitRemotes'), Copy(R, 1, 250));
  R := A.Call('delphi_git', ['repo', Repod, 'command', 'fetch', 'remote', 'evil']);
  Check('R1 ...y a un host cualquiera tambien', Rechazado(R) and Es(R, SR_GIT_REMOTE_DEL_REPO_OFF_FMT), Copy(R, 1, 200));
  // 1.19.0: sin ref (en un repo vacio main no es una revision: GIT-046)
  R := A.Call('delphi_git', ['repo', Repod, 'command', 'push', 'remote', 'origin']);
  Check('R1 un remoto POR NOMBRE sigue permitido (no es una URL): llega a git, que no tiene que enviar', LlegoAGit(R),
    Copy(R, 1, 300));
  var B: TCliente := Spawn(['DELPHI_MCP_GIT_REMOTES', 'permitido.invalid']);
  R := B.Call('delphi_git', ['repo', Repod, 'command', 'fetch', 'remote', 'otro']);
  Check('R1 host fuera de la lista del operador: RECHAZADO nombrando la lista', Rechazado(R) and
    Es(R, SR_GIT_REMOTE_HOST_FMT) and R.Contains('permitido.invalid'), Copy(R, 1, 250));
  R := B.Call('delphi_git', ['repo', Repod, 'command', 'fetch', 'remote', 'permitido']);
  Check('R1 el host permitido SI pasa la puerta (falle luego lo que falle)', LlegoAGit(R), Copy(R, 1, 200));
  Cierra(B);
  // 1.19.0: los remotos de red de R1, fuera: lo que reescribe el arbol (merge) juzga los endpoints LFS de TODOS los remotos
  // del repo (GIT-061)
  for var Nombre in ['local', 'evil', 'otro', 'permitido'] do
    Ejecuta(['git', 'remote', 'remove', Nombre], Repod);
  // B1: merge 1.19.0: sin args; la opcion solo cabe en action (GIT-007) o en branch, donde no es una revision (GIT-070)
  R := A.Call('delphi_git', ['repo', Repod, 'command', 'merge', 'action', 'no-ff']);
  Check('B1 merge con opciones: RECHAZADO (rompia el --ff-only)', Rechazado(R) and Es(R, SR_GIT_MERGE_ARGS) and
    R.Contains('ff-only'), Copy(R, 1, 250));
  R := A.Call('delphi_git', ['repo', Repod, 'command', 'merge', 'branch', '--no-ff']);
  Check('B1 merge branch=--no-ff: no es una revision (GIT-070), no llega a git', Rechazado(R) and
    Es(R, SR_GIT_REF_NO_VALE_FMT) and not LlegoAGit(R), Copy(R, 1, 250));
  R := A.Call('delphi_git', ['repo', Repod, 'command', 'merge', 'action', 'abort']);
  Check('B1 merge action=abort SI se acepta (la salida del merge a medias)', LlegoAGit(R), Copy(R, 1, 200));
  // P4: comandos un comando que NO contiene ninguno valido: 'switch' estaba en el eco de 'switchh' y pasaba sin la lista
  // (revisor de baterias, 18-oct-2026)
  R := A.Call('delphi_git', ['repo', Repod, 'command', 'zzz']);
  Check('P4 el error enumera TODOS los comandos, switch/merge/stash incluidos', Abre(R, SR_GIT_UNKNOWN_COMMAND_FMT) and
    R.Contains('switch') and R.Contains('merge') and R.Contains('stash'), Copy(R, 1, 250));
  // F1/F3: upload
  var U := Base + '\sub';
  CreaCarpeta(U);
  var V := U + '\v.txt';
  EscribeCrudo(V, 'hello auditor3');
  R := A.Call('delphi_upload', ['path', V, 'chunkbase64', DeUtf8(EnBase64('XYZ')), 'offset', 5]);
  // RECHAZADO por SU regla (UPLOAD-001): solo el fichero intacto pasaba tambien con cualquier otra negativa que no llegara a
  // escribir (revisor de baterias de la 1.27)
  Check('F1 offset dentro del fichero: RECHAZADO y el fichero INTACTO', Abre(R, SR_UPLOAD_OFFSET_INSIDE_FMT) and
    (Crudo(V) = 'hello auditor3'), Dice([Copy(R, 1, 200), Crudo(V)]));
  var JLeido := J(A.Call('delphi_upload', ['path', V, 'chunkbase64', DeUtf8(EnBase64('!')), 'offset', 14]));
  Check('F1 offset == tamano (append) SI vale', JLeido['size'].Num = 15, Copy(JLeido.Txt, 1, 200));
  var BAD := U + '\b.bin';
  // a trozos: con el fichero entero en una llamada no se escribe nada (UPLOAD-015, 1.22.0)
  for var Datos in ['AAA', 'BBB'] do
  begin
    for var ALeido in SubidaEnDos(BAD, Datos, StringOfChar('0', 64)) do
      A.Call('delphi_upload', ALeido);
  end;
  // cada subida mala, su copia sellada en el cajon de lo corrupto: la segunda no pisa a la primera (sexta revision; desde la A
  // de la 1.19.2 en la papelera, no como <nombre>.corrupt al lado)
  var QCopias := Ordena(Cada(Copias(U, ExtractFileName(BAD), CAJON_CORRUPTOS), function(F: string): string
begin
  Result := Crudo(F);
end));
  Check('F3 la segunda cuarentena no pisa a la primera sin copia', Iguales(QCopias, ['AAA', 'BBB']) and
    not Existe(BAD + '.corrupt'), Junta(QCopias));
  // R3: rm
  var D := Base + '\paraborrar';
  CreaCarpeta(D + '\dentro');
  EscribeDos(D + '\dentro\f.txt', 'x');
  R := A.Call('delphi_delete', ['path', D]);
  // las DOS cosas: False == False (no borra y no lo dice) pasaba (revisor de baterias)
  Check('R3 borrar una carpeta la quita DE VERDAD, y solo entonces dice BORRADO', Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and
    not TDirectory.Exists(D), Dice([Copy(R, 1, 150), TDirectory.Exists(D)]));
  // F2/F4/M3 changeset
  var CS := Base + '\tanda';
  CreaCarpeta(CS);
  var X := CS + '\X.txt';
  EscribeDos(X, 'uno'#10);
  R := A.Call('delphi_changeset', ['command', 'begin']);
  var CID := IdDeChangeset(R);
  Check('F4 el id lleva un secreto (no es solo hora-contador)', Length(CID.Split(['-'])) >= 3, CID);
  var St := J(A.Call('delphi_changeset', ['command', 'status']));
  var LosIds := St.TextosDe(['changesets', 'id']);
  Check('F4 status NO ensena el id completo de nadie', Todos(LosIds, function(const I: string): Boolean
begin
  Result := (I <> CID);
end) and Alguno(LosIds, function(const I: string): Boolean
begin
  Result := I.Contains('...');
end), Junta(LosIds));
  A.Call('delphi_changeset', ['command', 'stage', 'id', CID, 'kind', 'delete', 'path', X]);
  A.Call('delphi_changeset', ['command', 'stage', 'id', CID, 'kind', 'create', 'path', X, 'content', 'dos'#10]);
  A.Call('delphi_changeset', ['command', 'unstage', 'id', CID, 'n', 1]);
  R := A.Call('delphi_changeset', ['command', 'preview', 'id', CID]);
  Check('F2 preview VUELVE a validar el plan tras un unstage', Rechazado(R) and Es(R, SR_CHANGESET_VIRT_EXISTS_FMT),
    Copy(R, 1, 250));
  A.Call('delphi_changeset', ['command', 'rollback', 'id', CID]);
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'Proy', 'dir', Base + '\Proy']);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  R := A.Call('delphi_changeset', ['command', 'begin']);
  var Cid2 := IdDeChangeset(R);
  R := A.Call('delphi_changeset', ['command', 'stage', 'id', Cid2, 'kind', 'edit', 'path', Base + '\Proy\Proy.dproj', 'old',
    '<Platform>Win32</Platform>', 'new', 'x']);
  Check('M3 un .dproj se rechaza EN EL STAGE, no en el commit', Rechazado(R) and Es(R, SR_EDIT_FICHERO_DE_PROYECTO_FMT) and
    R.Contains('delphi_config'), Copy(R, 1, 250));
  A.Call('delphi_changeset', ['command', 'rollback', 'id', Cid2]);
  R := A.Call('delphi_create', ['kind', 'project-package', 'name', 'Pk', 'dir', Base + '\Pk']);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var DPK := Base + '\Pk\Pk.dpk';
  var Cid3 := IdDeChangeset(A.Call('delphi_changeset', ['command', 'begin']));
  var Rs := A.Call('delphi_changeset', ['command', 'stage', 'id', Cid3, 'kind', 'edit', 'path', DPK, 'old',
    '{$IMPLICITBUILD ON}', 'new', '{$IMPLICITBUILD OFF}']);
  A.Call('delphi_changeset', ['command', 'preview', 'id', Cid3]);
  var Rc := A.Call('delphi_changeset', ['command', 'commit', 'id', Cid3]);
  Check('M3b un .dpk es un fuente, no un fichero de proyecto: se apila y el commit lo escribe', not Fallo(Rs) and
    not Fallo(Rc) and Crudo(DPK).Contains('{$IMPLICITBUILD OFF}'), Dice([Copy(Rs, 1, 250), Copy(Rc, 1, 250)]));
  // B4/P8/B3
  var PAS := Base + '\Proy\UAlgo.pas';
  Escribe(PAS, Crlf('unit UAlgo;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
  R := A.Call('delphi_read', ['path', PAS, 'fromline', 4, 'toline', 2]);
  Check('B4 rango al reves: RECHAZADO en vez de cuerpo vacio', Rechazado(R) and Es(R, SR_READ_RANGE_FMT), Copy(R, 1, 200));
  var TXT := Base + '\notas.txt';
  Escribe(TXT, Crlf('esto no es pascal'#10));
  R := A.Call('delphi_symbols', ['path', TXT]);
  Check('P8 symbols sobre algo que no es Delphi: lo dice, no devuelve []', Rechazado(R) and Es(R, SR_LSP_NOT_SOURCE_FMT) and
    R.Contains('.pas'), Copy(R, 1, 200));
  R := A.Call('delphi_diagnostics', ['path', TXT], 120);
  // desde la sexta revision, el texto de las ocho tools del LSP (LSP-017)
  Check('B3 diagnostics sobre algo que no es Delphi: RECHAZADO, sin bucle', Rechazado(R) and Es(R, SR_LSP_NOT_SOURCE_FMT) and
    (TJson.De(R)['status'].Txt <> 'in-progress'), Copy(R, 1, 200));
  // C1/C2 sin project y con un dir RELATIVO: lo que falta, dicho (con uno ABSOLUTO, desde la 1.6.0, es una unit SUELTA: C1b)
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'USuelta', 'dir', 'relativa']);
  Check('C1 kind=unit sin project: dice exactamente lo que falta', Rechazado(R) and Es(R, SR_CREATE_UNIT_NEED_PROJECT) and
    R.Contains('project') and R.Contains('dir'), Copy(R, 1, 250));
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'USuelta', 'dir', Base]);
  Check('C1b kind=unit sin project y con dir ABSOLUTO: la unit SUELTA (1.6.0)', Abre(R, SN_CREATE_UNIT_SUELTA_FMT) and
    Existe(Base + '\USuelta.pas'), Copy(R, 1, 250));
  JLeido := J(A.Call('delphi_list', ['path', Base + '\Proy']));
  Check('C2 delphi_list acepta path= igual que root=', JLeido['total'].Num(0) >= 1, Copy(JLeido.Txt, 1, 200));
  // P7
  R := A.Call('delphi_projects', ['root', Base + '\no-existe-esto']);
  Check('P7 un root inexistente es un ERROR, no "0 proyectos"', (Resultado(R) = 'NOT_FOUND') and
    Es(R, SR_PROJECTS_NO_ROOT_FMT), Copy(R, 1, 200));
  // C3/B2
  var Tdir := Base + '\MiTest';
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'MiTest', 'dir', Tdir]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  EscribeCrudo(Tdir + '\MiTest.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
    program MiTest;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils;

    begin
      Writeln('PASS uno');
      Sleep(120000);
    end.

    ''')));
  JLeido := J(A.Call('delphi_test', ['command', 'discover', 'path', Tdir]));
  // 1.15.1: la plataforma es la de CADA proyecto (la por defecto del .dproj, como el IDE; delphi_create la deja en Win64), y
  // va en su entrada
  Check('C3 discover dice EN QUE plataforma se ejecutara y donde puede escribir',
    Alguno(DeCadaGrupo(JLeido, 'projects'), function(const P: TJson): Boolean
begin
  Result := (P['platform'].Txt = 'Win64');
end) and Es(IfThen(JLeido['runsOn'].Algo, JLeido['runsOn'].Txt, ''), SN_TEST_RUNS_ON), Copy(JLeido.Txt, 1, 400));
  Check('M4 ...y que formato de salida se cuenta',
    Es(IfThen(JLeido['countsFormat'].Algo, JLeido['countsFormat'].Txt, ''), SN_TEST_CONSOLE_FORMAT), Copy(JLeido.Txt, 1, 400));
  // 1.29.3: UNA vez, en la raiz: en cada proyecto de consola era el mismo texto, y 62 de ellos llenaban 44 de los 63 KB de un
  // discover de test-mcp-server (paso del tope del cliente, 21-nov-2026)
  Check('M4b ...una vez, no en cada proyecto', not Alguno(DeCadaGrupo(JLeido, 'projects'), function(const P: TJson): Boolean
begin
  Result := P.Trae('countsFormat');
end), Copy(JLeido.Txt, 1, 400));
  JLeido := J(A.Call('delphi_test', ['command', 'run', 'project', Tdir + '\MiTest.dproj', 'timeoutms', 3000], 900));
  Check('B2 un test cortado por tiempo se DISTINGUE de uno que falla', (JLeido['result'].Txt = 'timeout') and
    JLeido['timedOut'].Si, Copy(JLeido.Txt, 1, 400));
  Check('B2 ...y explica por que no hay salida',
    Es(IfThen(JLeido['timeoutNote'].Algo, JLeido['timeoutNote'].Txt, ''), SN_TEST_TIMEOUT_NOTE), Copy(JLeido.Txt, 1, 300));
  Check('C3 el resultado dice la plataforma que corrio', JLeido['platform'].Txt = 'Win64', Copy(JLeido.Txt, 1, 250));
  R := A.Call('delphi_test', ['command', 'run', 'project', Tdir + '\MiTest.dproj', 'config', 'Inventada'], 900);
  // la negativa sola (C4 de la 1.35)
  Check('F3(test) una config que no existe: RECHAZADA nombrando las que hay', Rechazado(R) and Es(R, SR_TEST_CONFIG_FMT) and
    R.Contains('Debug'), Copy(R, 1, 250));
  // F6 El enmascarado ya no es una lista blanca C/D... y al generalizarlo se comio un separador de ruta normal (en JSON un "\"
  // viaja como "\\", que es exactamente la forma de una UNC). Las dos cosas, fijadas aqui.
  var Jw := J(A.Call('delphi_list', ['root', Base + '\Proy']));
  var Paths := Cada(DeCadaGrupo(Jw), function(const F: TJson): string
begin
  Result := F['path'].Txt;
end);
  Check('F6 una ruta normal NO se rompe al enmascarar (srvhost fantasma)', (Paths <> nil) and
    Todos(Paths, function(const P: string): Boolean
begin
  Result := not P.Contains('srvhost');
end), Junta(Copy(Paths, 0, 2)));
  Check('F6 ...y sigue viajando virtualizada', (Paths <> nil) and Todos(Paths, function(const P: string): Boolean
begin
  Result := EsVirtual(P);
end), Junta(Copy(Paths, 0, 2)));
  // C7/F11/F12
  var Unit_ := Base + '\Proy\UBorrar.pas';
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'UBorrar', 'project', Base + '\Proy\Proy.dproj']);
  R := A.Call('delphi_delete', ['path', Unit_]);
  Check('C7 el mensaje de borrado no se contradice a si mismo', Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and
    not Es(R, SN_UNIT_REMOVED_FMT), Copy(R, 1, 300));
  R := A.Call('delphi_report', ['kind', 'invento', 'title', 'x', 'message', 'y', 'agent', 'r9']);
  Check('F11 un kind inventado se archiva como bug PERO se dice', Es(R, SN_REPORT_KIND_FMT), Copy(R, 1, 250));
  R := A.Call('delphi_components', ['platform', 'Win64', 'filter', 'algo']);
  Check('F12 components con platform y filter: lo dice y no contesta a medias (COMP-011, desde la 1.22.2 como las ' +
      'hermanas; antes una nota y la respuesta)', Es(R, SR_COMPONENTS_NO_VA_CON_MODO_FMT) and (Resultado(R) = 'INVALID_PARAM'),
    Copy(R, 1, 250));
  Cierra(A);
end;

initialization
  Apunta('round9', 'round-9 battery', TRound9);

end.
