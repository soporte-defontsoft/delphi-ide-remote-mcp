unit Bat.GitBranches;

{ E2E battery for v0.57.0-beta - delphi_git branch workflow: switch, merge
  (--ff-only) and stash. Deep review 2026-08-25: an agent could CREATE a branch
  and never move to it, so it could not work the way a programmer does (branch
  per task, commit, back to main).

  1.19.0 (delphi_git sin "args"): cada llamada lleva SUS campos (branch, action,
  paths, ref/to, remote, name, count). Los checks de una opcion colada (stash
  push -u, restore --worktree, pull --rebase...) miran ahora el campo donde se
  intentaria colar: un nombre que empieza por '-' lo niega git (GIT-071), una
  accion que no es de la lista GIT-013, una ruta detras de "--" es un nombre;
  las opciones de red (pull --tags) ya no existen (GIT-068: test_git_argfilter).

  De tests\python\test_git_branches.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  CONT = 'S := Format(''%s: %d'', [A, B]); P := ''\\equipo\f.txt''; Q := ''Z:\x'';';
  CAB = 'procedure Cabecera; // Q := ''Z:\x''; S := ''%s: %d''';

type
  TGitBranches = class(TPrueba)
  strict private
    Otro: string;
    RepoT: string;
    Rama: string;
    function Git(const Args: array of const): string;
    function Leer(const N: string): string;
    function Fuera(const A: TArray<string>; const Cwd: string): string;
    function Cabeza: string;
    function LlegaAlRemoto(const Nombre: string; const Etiqueta_: string = ''): string;
  public
    procedure Mide; override;
  end;

function TGitBranches.Git(const Args: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', RepoT], Args));
end;

function TGitBranches.Leer(const N: string): string;
begin
  Result := TextoUtf8(RepoT + '\' + N);
end;

function TGitBranches.Fuera(const A: TArray<string>; const Cwd: string): string;
begin
  var R := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@example.com'] + A, Cwd);
  Result := R.Texto.Trim;
end;

function TGitBranches.Cabeza: string;
begin
  Result := Fuera(['rev-parse', 'HEAD'], RepoT);
end;

function TGitBranches.LlegaAlRemoto(const Nombre: string; const Etiqueta_: string = ''): string;
begin
  EscribeDos(Otro + '\' + Nombre, 'del remoto'#10);
  Fuera(['add', '.'], Otro);
  Fuera(['commit', '-qm', 'remoto: ' + Nombre], Otro);
  if Etiqueta_ <> '' then
    Fuera(['tag', Etiqueta_], Otro);
  Result := Fuera(['push', '-q', '--tags', 'origin', Rama], Otro);
end;

procedure TGitBranches.Mide;
begin
  // El servidor, FUERA del repo de prueba: si el repo es la carpeta del exe, 'git add .' mete el exe y, desde la 1.5.0, el log
  // vivo (logs/actual.log), y cambiar de rama chocaba con el fichero que el servidor esta escribiendo (1 de cada 4 pasadas
  // roja, medido 2026-09-26).
  RepoT := Base + '\repo';
  CreaCarpeta(RepoT);
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  // repo con un commit
  Git(['command', 'init']);
  Git(['command', 'config', 'name', 'user.name', 'message', 'Probe Bot']);
  Git(['command', 'config', 'name', 'user.email', 'message', 'probe@example.com']);
  EscribeDos(RepoT + '\a.txt', 'uno'#10);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  var R := Git(['command', 'commit', 'message', 'inicial']);
  Check('commit inicial', R.Contains('exit=0'), Copy(R, 1, 150));
  // switch -c: crear rama y MOVERSE (el hueco que cerramos)
  R := Git(['command', 'switch', 'branch', 'tarea-1', 'create', True]);
  Check('switch -c crea y cambia', R.Contains('exit=0'), Copy(R, 1, 200));
  R := Git(['command', 'status']);
  Check('estamos EN la rama nueva', R.Contains('tarea-1'), Copy(R, 1, 200));
  // trabajo en la rama
  EscribeDos(RepoT + '\b.txt', 'trabajo'#10);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'trabajo de la tarea 1']);
  // volver a la rama base y fusionar
  R := Git(['command', 'switch', 'branch', 'master']);
  if not R.Contains('exit=0') then
    R := Git(['command', 'switch', 'branch', 'main']);
  Check('switch de vuelta a la rama base', R.Contains('exit=0'), Copy(R, 1, 200));
  Check('el fichero de la otra rama NO esta aqui', not Existe(RepoT + '\b.txt'));
  R := Git(['command', 'merge', 'branch', 'tarea-1']);
  Check('merge --ff-only integra', R.Contains('exit=0'), Copy(R, 1, 200));
  Check('y ahora si esta el fichero', Existe(RepoT + '\b.txt'));
  // merge que NECESITARIA commit: rechazado, no a medias
  Git(['command', 'switch', 'branch', 'divergente', 'create', True]);
  EscribeDos(RepoT + '\c.txt', 'rama'#10);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'en divergente']);
  R := Git(['command', 'switch', 'branch', 'master']);
  if not R.Contains('exit=0') then
    Git(['command', 'switch', 'branch', 'main']);
  EscribeDos(RepoT + '\d.txt', 'tronco'#10);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'en tronco']);
  R := Git(['command', 'merge', 'branch', 'divergente']);
  Check('merge no fast-forward RECHAZADO (no lo deja a medias)', Abre(R, SR_GIT_EXIT_FMT), Copy(R, 1, 250));
  // stash: aparcar para poder cambiar de rama
  Agrega(RepoT + '\a.txt', ('cambio sin commitear'#10).Replace(#10, #13#10));
  R := Git(['command', 'stash']);
  Check('stash push aparca', R.Contains('exit=0'), Copy(R, 1, 200));
  Check('el cambio desaparecio del arbol', not Texto(RepoT + '\a.txt').Contains('sin commitear'));
  R := Git(['command', 'stash', 'action', 'pop']);
  Check('stash pop lo recupera', R.Contains('exit=0') and Texto(RepoT + '\a.txt').Contains('sin commitear'), Copy(R, 1, 200));
  R := Git(['command', 'stash', 'action', 'drop']);
  // ...y el rechazo dice lo que RECIBIO: contestaba "drop no esta" a un push con rutas que nadie habia pedido tirar (1.5.1).
  // 1.19.0: lo recibido es la accion
  Check('stash drop NO existe (destruye)', Rechazado(R) and Es(R, SR_GIT_STASH_ARGS_FMT) and R.Contains('action="drop"'),
    Copy(R, 1, 200));
  // stash push con RUTAS: descartar unos ficheros sin perderlos (1.5.1) Hasta la 1.5.0 no habia forma de devolver UN fichero a
  // HEAD por el MCP (ni restore ni stash con rutas): hubo que salir a la consola.
  // el pop de arriba dejo a.txt con cambios: se commitean, para que "a HEAD" sea exactamente a0
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'antes del stash con rutas']);
  var A0 := Leer('a.txt');
  Agrega(RepoT + '\a.txt', 'descartable'#10.Replace(#10, #13#10));
  Agrega(RepoT + '\d.txt', ('se queda'#10).Replace(#10, #13#10));
  R := Git(['command', 'stash', 'paths', Lista(['a.txt']), 'message', 'solo a']);
  Check('stash push -- <ruta>: SOLO esa vuelve a HEAD', R.Contains('exit=0') and (Leer('a.txt') = A0) and
    Leer('d.txt').Contains('se queda'), Copy(R, 1, 200));
  R := Git(['command', 'stash', 'action', 'list']);
  Check('...con su etiqueta (message) en la lista', R.Contains('solo a'), Copy(R, 1, 200));
  R := Git(['command', 'stash', 'action', 'pop']);
  Check('...y pop devuelve lo descartado', R.Contains('exit=0') and Leer('a.txt').Contains('descartable'), Copy(R, 1, 200));
  var Antes := Git(['command', 'stash', 'action', 'list']);
  // 1.19.0: sin args; la opcion solo cabe en "action", y alli no es una accion
  R := Git(['command', 'stash', 'action', 'push -u']);
  Check('stash push con una OPCION (en action) rechazado, diciendo lo que recibio, y no guarda nada', Rechazado(R) and
    Es(R, SR_GIT_STASH_ARGS_FMT) and R.Contains('action="push -u"') and (Git(['command', 'stash', 'action', 'list']) = Antes),
    Copy(R, 1, 200));
  R := Git(['command', 'stash', 'paths', Lista(['../fuera.txt'])]);
  Check('stash push -- <ruta FUERA del repo> rechazado, y no guarda nada', Rechazado(R) and Es(R, SR_GIT_STASH_RUTA_FMT) and
    (Git(['command', 'stash', 'action', 'list']) = Antes) and Leer('a.txt').Contains('descartable'), Copy(R, 1, 200));
  R := Git(['command', 'stash', 'paths', Lista(['*.txt'])]);
  // 1.19.0: una ruta de paths pasa los jueces de toda ruta (PathAnomaly): el comodin lo dice su negativa, GUARD-024, antes que
  // la de fuera del repo
  Check('stash push -- <comodin> rechazado: un comodin no es un nombre', Rechazado(R) and Es(R, SR_GUARD_COMODIN_FMT) and
    Leer('a.txt').Contains('descartable') and Leer('d.txt').Contains('se queda'), Copy(R, 1, 200));
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'lo de antes del stash con rutas']);
  // restore: deshacer un add sin tocar el arbol (1.7.6) Hermes (28-sep-2026): sin rm ni reset en la lista, tras un add no
  // habia forma de deshacer el staging por el MCP y borro el .git para volver a empezar.
  EscribeDos(RepoT + '\e.txt', 'nuevo'#10);
  Agrega(RepoT + '\a.txt', ('cambio en a'#10).Replace(#10, #13#10));
  Git(['command', 'add', 'paths', Lista(['.'])]);
  R := Git(['command', 'restore', 'paths', Lista(['e.txt'])]);
  // 1.19.0: status ya sale en --porcelain (con la rama en la primera linea)
  var St := Git(['command', 'status']);
  Check('restore <ruta>: sale del indice y el fichero sigue en el arbol', R.Contains('exit=0') and
    Existe(RepoT + '\e.txt') and St.Contains('?? e.txt') and St.Contains('M  a.txt'), Copy(R, 1, 120) + ' | ' +
    Copy(St, 1, 120));
  R := Git(['command', 'restore', 'paths', Lista(['.'])]);
  St := Git(['command', 'status']);
  Check('restore .: nada staged y los cambios siguen en el arbol', R.Contains('exit=0') and St.Contains(' M a.txt') and
    Leer('a.txt').Contains('cambio en a'), Copy(R, 1, 120) + ' | ' + Copy(St, 1, 120));
  R := Git(['command', 'restore']);
  Check('restore sin rutas: rechazado (no adivina)', Rechazado(R) and Es(R, SR_GIT_RESTORE_NEEDS_PATHS), Copy(R, 1, 200));
  // 1.19.0: sin args; una opcion en paths va detras de "--" como un NOMBRE, y git no encuentra ese fichero: no se hace nada (y
  // el arbol, nunca)
  R := Git(['command', 'restore', 'paths', Lista(['--worktree', 'a.txt'])]);
  St := Git(['command', 'status']);
  // (con icase desde la H10 de la 1.19.2: el repo no distingue mayusculas)
  Check('restore con una opcion (en paths): es un nombre, no una opcion; nunca toca el arbol', Abre(R, SR_GIT_EXIT_FMT) and
    TRegEx.Match(R, ':\(literal(,icase)?\)--worktree').Success and Leer('a.txt').Contains('cambio en a') and
    St.Contains(' M a.txt'), Copy(R, 1, 200) + ' | ' + Copy(St, 1, 120));
  R := Git(['command', 'restore', 'paths', Lista(['../fuera.txt'])]);
  Check('restore <ruta fuera del repo>: rechazado', Rechazado(R) and Es(R, SR_GIT_STASH_RUTA_FMT), Copy(R, 1, 200));
  R := Git(['command', 'restore', 'paths', Lista(['*.txt'])]);
  Check('restore <comodin>: rechazado (un comodin no es un nombre)', Rechazado(R) and Es(R, SR_GUARD_COMODIN_FMT),
    Copy(R, 1, 200));
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'tras el restore']);
  // contratos
  R := Git(['command', 'switch']);
  Check('switch sin rama rechazado con pista', Rechazado(R) and Es(R, SR_GIT_SWITCH_NEEDS) and R.Contains('stash'),
    Copy(R, 1, 250));
  R := Git(['command', 'merge']);
  Check('merge sin rama rechazado', Rechazado(R) and Es(R, SR_GIT_MERGE_NEEDS), Copy(R, 1, 200));
  // 1.19.0: sin args ni shell; la rama es un nombre y lo juzga git (check-ref-format): con un blanco no lo es
  var RamasAntes := Git(['command', 'branch']);
  R := Git(['command', 'switch', 'branch', 'tarea-1; rm -rf /']);
  Check('metacaracteres en la rama: no es un nombre (GIT-071) y no se cambia de rama', Rechazado(R) and
    Es(R, SR_GIT_NOMBRE_NO_VALE_FMT) and (Git(['command', 'branch']) = RamasAntes), Copy(R, 1, 200));
  // pull: siempre por fast-forward, como merge (1.7.7) pull es bajar e INTEGRAR, y lo segundo lo hacia como git quisiera: con
  // las dos historias divergidas, sin ninguna opcion, dejaba un commit de mezcla (lo que merge promete aqui que no puede
  // pasar); con --rebase reescribia la historia y con --squash dejaba el arbol a medias. Medido el 29-sep-2026. El remoto es
  // una carpeta de la bateria: lo monta el git de la maquina.
  var Origen := Base + '\origen.git';
  Otro := Base + '\otro';
  Rama := Fuera(['branch', '--show-current'], RepoT);
  Fuera(['clone', '-q', '--bare', RepoT, Origen], Base);
  Fuera(['remote', 'add', 'origin', Origen], RepoT);
  Fuera(['clone', '-q', Origen, Otro], Base);
  Fuera(['switch', '-q', Rama], Otro);
  LlegaAlRemoto('r1.txt');
  R := Git(['command', 'pull', 'remote', 'origin', 'branch', Rama]);
  Check('pull de lo que va por delante (fast-forward): integra', R.Contains('exit=0') and Existe(RepoT + '\r1.txt'),
    Copy(R, 1, 250));
  LlegaAlRemoto('r2.txt', 'v-remoto');
  // 1.19.0: las opciones de la bajada (--tags...) no existen (args, GIT-068: lo mide test_git_argfilter); el pull de siempre
  // integra, y la etiqueta la trae fetch del remoto (git sigue las etiquetas de lo que baja a sus ramas de seguimiento; un
  // pull con la rama solo llena FETCH_HEAD y no la trae, medido)
  R := Git(['command', 'pull', 'remote', 'origin', 'branch', Rama]);
  Check('el pull sin opciones integra', R.Contains('exit=0') and Existe(RepoT + '\r2.txt'), Copy(R, 1, 250));
  R := Git(['command', 'fetch', 'remote', 'origin']);
  Check('...y fetch del remoto trae su etiqueta (sin --tags)', R.Contains('exit=0') and
    Git(['command', 'tag']).Contains('v-remoto'), Copy(R, 1, 250));
  // ahora DIVERGEN: el remoto avanza por un lado y el repo por otro
  LlegaAlRemoto('r3.txt');
  EscribeDos(RepoT + '\local.txt', 'local'#10);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'local, por su lado']);
  var Partida := Cabeza;
  R := Git(['command', 'pull', 'remote', 'origin', 'branch', Rama]);
  Check('pull con las historias DIVERGIDAS: rechazado, sin commit de mezcla y sin dejarlo a medias',
    Abre(R, SR_GIT_EXIT_FMT) and Es(R, SN_GIT_MERGE_DIVERGED) and (Cabeza = Partida) and
    not Existe(RepoT + '\.git\MERGE_HEAD') and not Existe(RepoT + '\r3.txt'), Copy(R, 1, 300));
  // 1.19.0: sin args; la opcion solo cabe en un campo, y alli no es lo que el campo toma: en branch no es un nombre (GIT-071),
  // en remote no es un remoto del repo (GIT-049)
  var Mal: TArray<string> := nil;
  for var Opcion in ['--rebase', '-r', '--no-rebase', '--no-ff', '--squash', '--no-commit', '--autostash'] do
  begin
    var LosCampos1: TArray<TJson> := [Dic(['remote', 'origin', 'branch', Opcion]), Dic(['remote', Opcion, 'branch', Rama])];
    var LosMsg1: TArray<string> := [SR_GIT_NOMBRE_NO_VALE_FMT, SR_GIT_REMOTO_NO_ESTA_FMT];
    for var N1 := 0 to 1 do
    begin
      var Campos := LosCampos1[N1];
      var Msg := LosMsg1[N1];
      R := Llama('delphi_git', Con(Dic(['repo', RepoT, 'command', 'pull']), Campos));
      var Limpio := Git(['command', 'status']);
      if not (Rechazado(R) and Es(R, Msg) and (Cabeza = Partida) and not Limpio.Contains('r3.txt')) then
      begin
        Mal := Mal + [Format('%s %s: %s | %s', [Opcion, Junta(Ordena(Campos.Textos)),
          Copy(string.Join(' ', Palabras(R)), 1, 120), Copy(string.Join(' ', Palabras(Limpio)), 1, 60)])];
        Fuera(['rebase', '--abort'], RepoT);
        Fuera(['merge', '--abort'], RepoT);
        Fuera(['reset', '-q', '--hard', Partida], RepoT);
      end;
    end;
  end;
  Check('pull con una opcion que cambia COMO se integra (rebase, mezcla, squash...) en branch o en remote: rechazado, y ' +
      'la historia y el arbol como estaban', Mal = nil, Junta(Copy(Mal, 0, 3)));
  Cierra(Srv);
  // stash push con rutas pasa CADA ruta por la puerta de escritura Devolver un fichero a HEAD es escribirlo: en una carpeta de
  // solo lectura (ReadOnlyRoots) dentro del repo, esa ruta se rechaza y las demas no.
  CreaCarpeta(RepoT + '\ro');
  EscribeDos(RepoT + '\ro\x.txt', 'referencia'#10);
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'carpeta ro']);
  Cierra(Srv);
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_READONLY_ROOTS=' + RepoT + '\ro']);
  Agrega(RepoT + '\ro\x.txt', 'tocado'#10.Replace(#10, #13#10));
  Agrega(RepoT + '\a.txt', ('otra vez'#10).Replace(#10, #13#10));
  R := Git(['command', 'stash', 'paths', Lista(['ro/x.txt'])]);
  // el rechazo de la PUERTA (referencia de solo lectura), no el de la gramatica: un servidor que lo rechazase todo pasaba este
  // check
  Check('stash push -- <ruta de SOLO LECTURA> rechazado por la puerta de escritura', Rechazado(R) and
    Es(R, SR_REFERENCE_ROOT_FMT) and Leer('ro/x.txt').Contains('tocado'), Copy(R, 1, 200));
  R := Git(['command', 'stash', 'paths', Lista(['a.txt'])]);
  Check('...y una ruta escribible del mismo repo si se descarta', R.Contains('exit=0') and
    not Leer('a.txt').Contains('otra vez'), Copy(R, 1, 200));
  Cierra(Srv);
  // un servidor SIN git (1.8.1) Medido el 30-sep-2026 en una maquina sin git instalado: init y status contestaban "[SYS-006
  // INTERNAL] Error executing tool: CreateProcess failed (2)", que no dice ni que falta ni de quien es el arreglo. El servidor
  // lanza git.exe por su nombre y Windows lo busca: con un PATH donde no esta (y sin un git.exe junto al exe ni en las
  // carpetas del sistema), esta maquina es aquella. TESTIGO: el mismo servidor, con el PATH de la maquina, llega a git.
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_GIT_REMOTES=allowed.example']);
  R := Git(['command', 'status']);
  Check('TESTIGO: con el PATH de la maquina, status llega a git', LlegoAGit(R) and not Fallo(R), Copy(R, 1, 200));
  // el CONTENIDO de un diff viaja como esta en el disco (1.9.0) El enmascarador de unidades reescribia las lineas de un diff
  // como si fueran rutas del servidor: '%s:' salia '%srv0:' y un '\\equipo' de un literal, '\\srvhost' (visto repasando un
  // diff por la tool). Las lineas de contenido (las que empiezan por +, - o espacio) no se tocan; las de git, si.
  EscribeDos(RepoT + '\cont.pas', 'uno'#10);
  Git(['command', 'add', 'paths', Lista(['cont.pas'])]);
  Git(['command', 'commit', 'message', 'cont']);
  EscribeDos(RepoT + '\cont.pas', CONT + #10);
  R := Git(['command', 'diff', 'paths', Lista(['cont.pas'])]);
  Check('diff: las lineas de contenido salen como estan en el disco (ni %srv0: ni \\srvhost)', R.Contains('exit=0') and
    R.Contains('+' + CONT), Cola(R, 300));
  Git(['command', 'add', 'paths', Lista(['cont.pas'])]);
  Git(['command', 'commit', 'message', 'cont 2']);
  R := Git(['command', 'diff', 'ref', 'HEAD~1', 'to', 'HEAD']);
  Check('...y entre dos commits, lo mismo', R.Contains('exit=0') and R.Contains('+' + CONT), Cola(R, 300));
  // ...y la cabecera de un trozo (@@ -a,b +c,d @@ <linea>): git pone detras la linea del fuente que abre la funcion, y era la
  // unica de contenido que el barrido seguia reescribiendo ('as z:' salio 'as srv0:', medido el 3-nov-2026 en un diff de la
  // propia tool)
  EscribeDos(RepoT + '\cab.pas', CAB + #10 + DupeString('  x'#10, 9));
  Git(['command', 'add', 'paths', Lista(['cab.pas'])]);
  Git(['command', 'commit', 'message', 'cab']);
  EscribeDos(RepoT + '\cab.pas', CAB + #10 + DupeString('  x'#10, 8) + '  y'#10);
  R := Git(['command', 'diff', 'paths', Lista(['cab.pas'])]);
  Check('diff: la linea del fuente en la cabecera de un trozo (@@ ... @@) sale como esta en el disco',
    R.Contains('exit=0') and R.Contains('@@ ' + CAB), Cola(R, 300));
  // ...y con format=words git no pone +, - ni espacio delante del contenido: una linea del fuente que empieza por letra se
  // enmascaraba igual (su gemelo)
  R := Git(['command', 'diff', 'paths', Lista(['cab.pas']), 'format', 'words', 'context', 20]);
  Check('diff format=words: una linea del fuente sin prefijo sale como esta en el disco', R.Contains('exit=0') and
    R.Contains(#10 + CAB) and R.Contains('[-x-]{+y+}'), Cola(R, 300));
  Git(['command', 'add', 'paths', Lista(['cab.pas'])]);
  Git(['command', 'commit', 'message', 'cab 2']);
  // ...y el otro lado de la regla: una linea que NO empieza como el contenido es de git y se enmascara. El log de la tool pone
  // el mensaje detras del hash: esa linea no es contenido
  var Ruta := Copy(Base, 1, 1).ToUpper + ':\carpeta\de\nadie';
  Agrega(RepoT + '\cont.pas', 'otra'#10.Replace(#10, #13#10));
  Git(['command', 'add', 'paths', Lista(['cont.pas'])]);
  Git(['command', 'commit', 'message', 'mirar ' + Ruta]);
  R := Git(['command', 'log', 'count', 1]);
  Check('log: la linea que no empieza como el contenido (hash + mensaje) sigue enmascarada', R.Contains('exit=0') and
    not R.Contains(Ruta) and R.Contains(Format('mirar srv%s:', [Copy(Base, 1, 1).ToLower])), Copy(R, 1, 200));
  var Nuevo := Base + '\repo-nuevo';
  CreaCarpeta(Nuevo);
  R := Llama('delphi_git', ['repo', Nuevo, 'command', 'init']);
  Check('(control) ...y lo que dice GIT sigue enmascarado: la ruta del repo, en init, con su unidad virtual',
    R.Contains('exit=0') and not R.ToUpper.Replace('SRV' + Copy(Nuevo, 1, 1).ToUpper + ':',
    '').Contains(Copy(Nuevo, 1, 1).ToUpper + ':') and R.Contains(Format('srv%s:', [Copy(Nuevo, 1, 1).ToLower])),
    Copy(R, 1, 300));
  // La regla del clone que no ocurrio tiene dos mitades, y la de siempre - git ARRANCA y acaba con error - no la media ninguna
  // bateria (revisor de la 1.8.1). El host no existe (.example no resuelve nunca): git sale con error.
  var Falla := Base + '\clon-falla\dentro';
  R := Llama('delphi_git', ['repo', Falla, 'command', 'clone', 'message', 'https://allowed.example/a.git']);
  Check('un clone que git empieza y no acaba (el host no existe) no deja las carpetas que creo', Abre(R, SR_GIT_EXIT_FMT) and
    not Existe(ExtractFileDir(Falla)), Format('%s | queda: %s',
    [Copy(string.Join(' ', Palabras(R)), 1, 240), BoolToStr(Existe(ExtractFileDir(Falla)), True)]));
  Cierra(Srv);
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_GIT_REMOTES=allowed.example', 'PATH=' +
    GetEnvironmentVariable('SystemRoot') + '\System32']);
  R := Git(['command', 'status']);
  // 1.19.0: git por su ruta, buscada SOLO en el PATH (antes "(error 2)" de CreateProcess)
  Check('sin git en el servidor: status lo DICE, con su etiqueta (no un "CreateProcess failed")',
    Abre(R, SR_GIT_NO_HAY_GIT_FMT) and (Resultado(R) = 'INTERNAL') and not R.Contains('CreateProcess') and
    R.Contains('not in the PATH'), Copy(R, 1, 300));
  var SINGIT := Base + '\sin-git';
  CreaCarpeta(SINGIT);
  R := Llama('delphi_git', ['repo', SINGIT, 'command', 'init']);
  Check('...e init tambien (no pasa por la jaula del repo: otro camino al mismo lanzador)', Abre(R, SR_GIT_NO_HAY_GIT_FMT),
    Copy(R, 1, 300));
  var Clon := Base + '\clon-sin-git\dentro';
  R := Llama('delphi_git', ['repo', Clon, 'command', 'clone', 'message', 'https://allowed.example/a.git']);
  Check('...y un clone que no pudo ni empezar lo dice y no deja las carpetas que creo', Abre(R, SR_GIT_NO_HAY_GIT_FMT) and
    not Existe(ExtractFileDir(Clon)), Format('%s | queda: %s',
    [Copy(R, 1, 240), BoolToStr(Existe(ExtractFileDir(Clon)), True)]));
  R := Llama('delphi_list', ['root', Base, 'dirs', True]);
  Check('...y lo que no es git sigue funcionando en ese servidor', not Fallo(R) and R.Contains(ExtractFileName(RepoT)) and
    not R.Contains('clon-'), Copy(R, 1, 300));
  Cierra(Srv);
end;

initialization
  Apunta('git_branches', 'git branches battery', TGitBranches);

end.
