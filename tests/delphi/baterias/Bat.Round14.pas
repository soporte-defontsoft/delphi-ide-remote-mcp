unit Bat.Round14;

{ E2E battery for v0.74.0-beta - round 10 sweep (agent sweep10).

  The data-loss trap sweep10 found: deleting a FOLDER whose content is locked (a
  running .exe, a git process, the IDE) reported "A MEDIAS - the recoverable copy
  IS made, the original could not be removed" - but the content had ALREADY been
  moved into that copy and the original gutted, and every retry made another full
  copy. A human reading "half done, retry" who purged those "leftover" copies
  deleted real code.

  Root cause: TDirectory.Move falls back to a recursive copy+delete of its own
  accord when the atomic rename fails. The fix uses the raw Windows MoveFile,
  which never copies: same-volume it renames atomically, and on a locked tree it
  fails with everything untouched. Move or nothing.

    D1  a locked folder is NOT deleted and NOTHING is touched - no partial copy in
        the trash, the original intact, and a retry does not duplicate
    D2  the same folder, once unlocked, deletes cleanly

  29-sep-2026 (Hermes, in the field): the lock was OURS. The server keeps one
  DelphiLSP engine per project, alive from the first request; when the engine
  loads the project's settings it makes the folder of the project's main source
  its own current directory, and Windows will not rename or delete the current
  directory of a live process (measured with the engine launched by hand). After
  a single hover, deleting or moving the project's folder answered FILE-036 and
  the agent had no way to close it. Every case below has its OWN project: a
  check that inherits the scenario of the one before goes red for the other's
  failure and never for its own (review of 1.7.7).

    D3   a project folder OUR engine holds is deleted: the server stops its own
         engine first - that one and no other
    D4   the same project created again at the SAME path gets a fresh engine
         that answers (it rests on D3's delete: it is its second half)
    D5   moving (renaming) the folder of a warm project works too, and the LSP
         answers in the new place
    D6   purging a project of the trash with an engine inside: gone, whole (it
         used to delete the content and leave the empty shell, FILE-011)
    D7   git worktree remove of a worktree with an engine inside: removed (git
         used to delete the content, fail on the folder and exit 255)
    D8   deleting a PARENT folder of a warm project stops the engine inside
    D9   deleting a SUBFOLDER of a warm project keeps its engine: it was never
         held (measured)
    D10  the LINTER engine (delphi_diagnostics) is one more engine: stopped too
    D11  deleting a JUNCTION to a folder with a warm project stops nothing:
         what goes is the link, not what is behind it
    D12  an EMPTY folder that is an engine's current directory is deleted (the
         empty-folder branch of delphi_delete does not go through the mover)
    D13  what the engine holds is the folder of the .dpr, not the one of the
         .dproj: with the main source in a subfolder, that subfolder is deleted
    D14  git, when it rewrites the tree: switching to a branch WITHOUT the
         project's folder leaves no empty shell behind (git deleted the files,
         could not remove the folder and said exit=0)
    D15  ...and the other commands that rewrite the tree: a fast-forward
         merge that takes the project's folder away
    D16  stash push of a project that is only staged takes its folder away,
         and stash pop brings it back
    D17  pull of a commit that removes the project's folder
    D18  what rewrites nothing stops nobody: stash list and switch create=true
         leave every engine of the repository running (they stopped them all)
    D19  stash push with paths stops the engines of THAT folder and no other
    D20  an engine that ENDS BY ITSELF (here: killed from outside) is replaced
         at the next request of its project. It stayed in the session's table,
         and every request of the project answered the transport's error until
         the server stopped or the folder left (fourth review of 1.7.7,
         measured: four hovers out of four)

  De tests\python\test_round14.py. }

interface

implementation

uses
  System.SysUtils, System.Classes, System.JSON, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Papelera,
  Lsp.Texts;

type
  TRound14 = class(TPrueba)
  strict private
    FPasos: TArray<string>; // lo que contesto cada paso de la preparacion del caso
    function DelServidor: TArray<Integer>;
    function Retienen(const ACarpeta: string): TArray<Integer>;
    function Vivos(const AMotores: TArray<Integer>): string;
    function Proyecto(const ANombre: string; const ADentro: string = ''): string;
    function Hover(const ADpr: string; ALinea: Integer = 9): string;
    function BorraLaTool(const ACarpeta: string; out AResp: string): Boolean;
    function EnGit(const ARepo: string; const AMas: array of const): string;
    procedure Paso(const ARepo: string; const AMas: array of const);
    function Repo_(const ANombre: string; AConTexto: Boolean = True): string;
    function GitFuera(const AOrden: TArray<string>; const ADonde: string): string;
    function PasosBien: Boolean;
    procedure Carpetas;
    procedure ConLaTool;
    procedure ConGit;
    procedure ElPull;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function Caliente(const AHover: string): Boolean;
begin
  Result := AHover.Contains('TApplication');
end;

{ El final de cada respuesta, en una linea. }
function Corto(const ATextos: TArray<string>): string;
begin
  Result := string.Join(' | ', Cada(ATextos, function(X: string): string
    begin
      Result := Cola(string.Join(' ', Palabras(X)), 110);
    end));
end;

{ La rama que NO es la actual, de lo que contesta command=branch (la actual lleva el asterisco): con init.defaultBranch a otro
  nombre no era ni master ni main, que es lo que se buscaba. }
function OtraRama(const AResp: string): string;
begin
  for var L in Lineas(AResp) do
  begin
    var T := Palabras(L);
    if (T <> nil) and (T[0] <> '*') and not L.StartsWith('exit=') then
      Exit(T[0]);
  end;
  Result := '(sin otra rama)';
end;

function TRound14.SitioDelExe: string;
begin
  Result := '';
end;

{ Los DelphiLSP.exe hijos de ESTE servidor. }
function TRound14.DelServidor: TArray<Integer>;
begin
  Result := Motores(Srv);
end;

function TRound14.Retienen(const ACarpeta: string): TArray<Integer>;
begin
  Result := MotoresEn(Srv, ACarpeta);
end;

{ De ESOS motores, los que siguen siendo hijos del servidor. Que un motor se paro se mide por su pid: "nadie retiene la carpeta" lo
  dice tambien una carpeta que ya no esta, y un motor cuyo directorio de trabajo no se dejo leer (cuarta revision de la 1.7.7). }
function TRound14.Vivos(const AMotores: TArray<Integer>): string;
begin
  var Siguen: TArray<Integer> := nil;
  for var Hay in DelServidor do
    for var M in AMotores do
      if M = Hay then
        Siguen := Siguen + [M];
  Result := Pids(Siguen);
end;

function TRound14.Proyecto(const ANombre, ADentro: string): string;
begin
  Result := (if ADentro = '' then Base else ADentro) + '\' + ANombre;
  FPasos := FPasos + [Llama('delphi_create', ['kind', 'project-vcl', 'name', ANombre, 'dir', Result], 120)];
end;

{ "Application.Initialize;" es la linea 10 del .dpr de la plantilla (9 contando desde cero); con una unit mas en el uses, la
  siguiente. }
function TRound14.Hover(const ADpr: string; ALinea: Integer): string;
begin
  Result := Llama('delphi_hover', ['path', ADpr, 'line', ALinea, 'character', 4], 180);
end;

{ Si delphi_delete la mando a la papelera y ya no esta. }
function TRound14.BorraLaTool(const ACarpeta: string; out AResp: string): Boolean;
begin
  AResp := Llama('delphi_delete', ['path', ACarpeta], 60);
  Result := Abre(AResp, SK_FILE_BORRADO_PAPELERA_FMT) and not EstaElNombre(ACarpeta);
end;

function TRound14.EnGit(const ARepo: string; const AMas: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', ARepo], AMas), 180);
end;

procedure TRound14.Paso(const ARepo: string; const AMas: array of const);
begin
  FPasos := FPasos + [EnGit(ARepo, AMas)];
end;

{ Un repositorio nuevo, con un commit; sus pasos son los primeros del caso. }
function TRound14.Repo_(const ANombre: string; AConTexto: Boolean): string;
begin
  Result := Base + '\' + ANombre;
  if AConTexto then
  begin
    FPasos := nil;
    Escribe(Result + '\LEEME.txt', 'uno');
  end;
  Paso(Result, ['command', 'init']);
  Paso(Result, ['command', 'config', 'name', 'user.name', 'message', 'round14']);
  Paso(Result, ['command', 'config', 'name', 'user.email', 'message', 'round14@example.com']);
  Paso(Result, ['command', 'add', 'paths', Lista(['.'])]);
  Paso(Result, ['command', 'commit', 'message', 'base']);
end;

{ El git de la maquina, para montar lo que la tool no hace (un remoto). }
function TRound14.GitFuera(const AOrden: TArray<string>; const ADonde: string): string;
begin
  Result := Ejecuta(['git', '-c', 'user.name=round14', '-c', 'user.email=round14@example.com'] + AOrden, ADonde).Texto;
end;

function TRound14.PasosBien: Boolean;
begin
  Result := (FPasos <> nil) and not Alguno(FPasos, function(const X: string): Boolean
    begin
      Result := Fallo(X);
    end);
end;

{ D1 y D2: el bloqueo es de otro. }
procedure TRound14.Carpetas;
begin
  var Sub := Base + '\proj';
  Escribe(Sub + '\a.txt', StringOfChar('a', 100));
  var R1, R2: string;
  var Intacta: Boolean;
  // un fichero abierto, sin dejar borrarlo ni moverlo
  var Abierto := TFileStream.Create(Sub + '\locked.exe', fmCreate or fmShareDenyNone);
  try
    var B := TEncoding.ASCII.GetBytes(StringOfChar('x', 50));
    Abierto.WriteBuffer(B[0], Length(B));
    R1 := Llama('delphi_delete', ['path', Sub]);
    R2 := Llama('delphi_delete', ['path', Sub]);
    Intacta := TFile.Exists(Sub + '\locked.exe') and TFile.Exists(Sub + '\a.txt') and (Crudo(Sub + '\a.txt') = StringOfChar('a', 100));
  finally
    Abierto.Free;
  end;
  var EnPapelera := Copias(Base, 'proj', '', True); // el lector de la papelera
  Check('D1 carpeta bloqueada: no la borra y NO toca nada', Es(R1, SR_FILE_DELETE_LOCKED_FMT) and Intacta, R1);
  Check('D1 no deja copia a medias en la papelera (ni al reintentar)', EnPapelera = nil, Junta(EnPapelera));
  Check('D1 el reintento tampoco duplica ni gutea', Es(R2, SR_FILE_DELETE_LOCKED_FMT) and Intacta, R2);
  // D2: sin el bloqueo, se borra limpia
  var R3 := '';
  var Fuera := BorraLaTool(Sub, R3);
  Check('D2 sin lock, borra limpio', Fuera, R3);
  EnPapelera := Copias(Base, 'proj', '', True);
  Check('D2 y AHORA si hay una copia recuperable', Length(EnPapelera) = 1, Junta(EnPapelera));
end;

{ D3-D13 (29-sep-2026): el bloqueo era NUESTRO (ver la cabecera). Cada caso, su proyecto. }
procedure TRound14.ConLaTool;
var
  R: string;
begin
  // D3 borrar la carpeta del proyecto
  FPasos := nil;
  var Uno := Proyecto('Uno');
  var Dos := Proyecto('Dos');
  var H1 := Hover(Uno + '\Uno.dpr');
  var H2 := Hover(Dos + '\Dos.dpr');
  var Antes := DelServidor;
  Check('D3 (preparacion) dos proyectos con el motor caliente, un proceso cada uno', Caliente(H1) and Caliente(H2) and
    (Length(Antes) = 2), Format('motores=%s | %s', [Pids(Antes), Corto(FPasos + [H1, H2])]));
  var Fuera := BorraLaTool(Uno, R);
  Check('D3 la carpeta de un proyecto con NUESTRO motor dentro se borra: el servidor suelta lo suyo', Fuera, R);
  var Quedan := DelServidor;
  Check('D3 ...y para ESE motor y ningun otro: queda uno, y es de los de antes', (Length(Quedan) = 1) and
    (Vivos(Antes) = Pids(Quedan)), Format('antes=%s quedan=%s', [Pids(Antes), Pids(Quedan)]));
  // D4 la segunda mitad de D3: la misma ruta, otra vez
  FPasos := nil;
  Proyecto('Uno');
  var H := Hover(Uno + '\Uno.dpr');
  Check('D4 el mismo proyecto creado de nuevo en la MISMA ruta: motor nuevo, y contesta', PasosBien and Caliente(H) and
    (Length(DelServidor) = 2), Corto(FPasos + [H]));
  // D5 mover (renombrar) la carpeta
  FPasos := nil;
  var Tres := Proyecto('Tres');
  H := Hover(Tres + '\Tres.dpr');
  var Movido := Base + '\TresMovido';
  R := Llama('delphi_move', ['path', Tres, 'dest', Movido], 120);
  Check('D5 mover (renombrar) la carpeta de un proyecto con el motor caliente: tambien', Caliente(H) and not Fallo(R) and
    Existe(Movido + '\Tres.dpr') and not Existe(Tres), Corto(FPasos + [H, R]));
  H := Hover(Movido + '\Tres.dpr');
  Check('D5 ...y en su sitio nuevo el LSP contesta', Caliente(H), Copy(H, 1, 120));
  // D6 la purga: a la papelera ANTES de ningun hover, hover en la copia, purga
  FPasos := nil;
  var Cuatro := Proyecto('Cuatro');
  BorraLaTool(Cuatro, R);
  FPasos := FPasos + [R];
  var Copia := LosQue(Copias(Base, 'Cuatro', CAJON_BORRADOS), function(const X: string): Boolean
    begin
      Result := TDirectory.Exists(X);
    end);
  var N0 := 0;
  H := '';
  R := 'sin copia';
  if Copia <> nil then
  begin
    H := Hover(Copia[0] + '\Cuatro.dpr');
    N0 := Length(DelServidor);
    R := Llama('delphi_delete', ['path', Copia[0], 'purge', True], 60);
  end;
  Check('D6 purgar un proyecto de la papelera con NUESTRO motor dentro: se va entero, sin cascaron', (Length(Copia) = 1) and
    Caliente(H) and not Fallo(R) and not Existe(Copia[0]) and (Length(DelServidor) = N0 - 1), Corto(FPasos + [H, R]));
  // D8 una carpeta PADRE del proyecto
  FPasos := nil;
  var Grupo := Base + '\grupo';
  H := Hover(Proyecto('Cinco', Grupo) + '\Cinco.dpr');
  N0 := Length(DelServidor);
  Fuera := BorraLaTool(Grupo, R);
  Check('D8 borrar una carpeta PADRE de un proyecto caliente: para el motor de dentro', Caliente(H) and Fuera and
    (Length(DelServidor) = N0 - 1), Format('motores %d -> %d | %s', [N0, Length(DelServidor), Corto(FPasos + [H, R])]));
  // D9 una SUBCARPETA del proyecto: nunca estuvo retenida, y su motor se queda
  FPasos := nil;
  var Seis := Proyecto('Seis');
  FPasos := FPasos + [Llama('delphi_create', ['kind', 'unit', 'name', 'USub', 'project', Seis + '\Seis.dpr', 'dir', 'Sub'], 120)];
  H := Hover(Seis + '\Seis.dpr', 10); // el uses tiene una linea mas: la de USub
  Antes := DelServidor;
  Fuera := BorraLaTool(Seis + '\Sub', R);
  Check('D9 borrar una SUBCARPETA de un proyecto caliente: se borra y su motor SIGUE (los mismos procesos)', Caliente(H) and
    Fuera and (Antes <> nil) and (Pids(DelServidor) = Pids(Antes)),
    Format('motores %s -> %s | %s', [Pids(Antes), Pids(DelServidor), Corto(FPasos + [H, R])]));
  // D10 el motor del LINTER
  FPasos := nil;
  var Siete := Proyecto('Siete');
  N0 := Length(DelServidor);
  var Dg := Llama('delphi_diagnostics', ['path', Siete + '\UMain.pas'], 180);
  var N1 := Length(DelServidor);
  Fuera := BorraLaTool(Siete, R);
  Check('D10 el motor del LINTER (delphi_diagnostics) es uno mas: arranca, retiene y tambien se para', Dg.Contains('"errors"') and
    (N1 = N0 + 1) and Fuera and (Length(DelServidor) = N0),
    Format('motores %d -> %d -> %d | %s', [N0, N1, Length(DelServidor), Corto(FPasos + [Dg, R])]));
  // D11 un ENLACE: lo que se va es el enlace, no lo de detras
  FPasos := nil;
  var Detras := Base + '\real';
  var Ocho := Proyecto('Ocho', Detras);
  H := Hover(Ocho + '\Ocho.dpr');
  var Enlace := Base + '\enlace';
  var HayEnlace := Junction(Enlace, Detras);
  Antes := DelServidor;
  Fuera := BorraLaTool(Enlace, R);
  Check('D11 borrar un ENLACE a una carpeta con un proyecto caliente: se va el enlace y NO se para nada', HayEnlace and
    Caliente(H) and Fuera and Existe(Ocho + '\Ocho.dpr') and (Antes <> nil) and (Pids(DelServidor) = Pids(Antes)),
    Format('motores %s -> %s | %s', [Pids(Antes), Pids(DelServidor), Corto(FPasos + [H, R])]));
  // D12 una carpeta VACIA que es el directorio de trabajo de un motor: algo de fuera la vacio (git, al cambiar de rama) y queda
  // el cascaron
  FPasos := nil;
  var Nueve := Proyecto('Nueve');
  H := Hover(Nueve + '\Nueve.dpr');
  for var X in Nombres(Nueve) do
    Borra(Nueve + '\' + X);
  R := Llama('delphi_delete', ['path', Nueve], 60);
  Check('D12 una carpeta VACIA con un motor dentro se borra (la rama de carpeta vacia no pasa por el mudador)', Caliente(H) and
    Es(R, SN_FILE_DELETE_EMPTY_OK_FMT) and not Existe(Nueve), Corto(FPasos + [H, R]));
  // D13 el .dpr en una SUBCARPETA del .dproj: el motor retiene la del .dpr
  FPasos := nil;
  var Diez := Proyecto('Diez');
  EscribeCrudo(Diez + '\src\Diez.dpr', Estropea(Crudo(Diez + '\Diez.dpr'), '''UMain.pas''', '''..\UMain.pas'''));
  Borra(Diez + '\Diez.dpr');
  EscribeCrudo(Diez + '\Diez.dproj', Estropea(Crudo(Diez + '\Diez.dproj'), '<MainSource>Diez.dpr</MainSource>',
    '<MainSource>src\Diez.dpr</MainSource>'));
  H := Hover(Diez + '\src\Diez.dpr');
  N0 := Length(DelServidor);
  Fuera := BorraLaTool(Diez + '\src', R);
  Check('D13 con el .dpr en una subcarpeta, ESA subcarpeta (la que retiene el motor) se borra', Caliente(H) and Fuera and
    (Length(DelServidor) = N0 - 1), Format('motores %d -> %d | %s', [N0, Length(DelServidor), Corto(FPasos + [H, R])]));
  // D20 un motor que se acaba SOLO se sustituye en la siguiente peticion
  FPasos := nil;
  var Muere := Proyecto('Muere');
  H := Hover(Muere + '\Muere.dpr');
  var Suyo := Retienen(Muere);
  for var M in Suyo do
    MataAlHijo(M);
  var Muerto := Vivos(Suyo) = '';
  H2 := Hover(Muere + '\Muere.dpr');
  var Ahora := Retienen(Muere);
  Check('D20 un motor que se acaba solo (aqui, matado desde fuera) se sustituye en la siguiente peticion de su proyecto: ' +
    'contesta, con un motor NUEVO', PasosBien and Caliente(H) and (Length(Suyo) = 1) and Muerto and Caliente(H2) and
    (Length(Ahora) = 1) and (Pids(Ahora) <> Pids(Suyo)),
    Format('era %s (muerto: %s), ahora %s | %s', [Pids(Suyo), BoolToStr(Muerto, True), Pids(Ahora), Corto([H, H2])]));
end;

{ D7, D14-D19: la carpeta la quita git, no el guard; y lo que no reescribe el arbol. Un repo por caso. }
procedure TRound14.ConGit;
var
  R: string;
begin
  // D7 git worktree remove
  FPasos := nil;
  FPasos := [Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Wt', 'dir', Base + '\repo'], 120)];
  var Repo7 := Repo_('repo', False);
  var Wt := Base + '\wt';
  Paso(Repo7, ['command', 'worktree', 'action', 'add', 'path', Wt, 'ref', 'HEAD']);
  var H := Hover(Wt + '\Wt.dpr');
  var N0 := Length(DelServidor);
  Check('D7 (preparacion) el worktree existe y su motor esta caliente', PasosBien and Existe(Wt + '\Wt.dpr') and Caliente(H),
    Corto(FPasos + [H]));
  R := EnGit(Repo7, ['command', 'worktree', 'action', 'remove', 'path', Wt]);
  Check('D7 git worktree remove con NUESTRO motor dentro: git la quita entera, y su motor se paro', not Fallo(R) and
    not Existe(Wt) and (Length(DelServidor) = N0 - 1), Format('motores %d -> %d | %s', [N0, Length(DelServidor), R]));
  // D14 al cambiar de rama: la de destino no tiene la carpeta del proyecto
  var Ramas := Repo_('ramas');
  Paso(Ramas, ['command', 'switch', 'branch', 'con-proyecto', 'create', True]);
  var Rama := Proyecto('Rama', Ramas);
  Paso(Ramas, ['command', 'add', 'paths', Lista(['.'])]);
  Paso(Ramas, ['command', 'commit', 'message', 'proyecto']);
  H := Hover(Rama + '\Rama.dpr');
  var Principal := OtraRama(EnGit(Ramas, ['command', 'branch']));
  N0 := Length(DelServidor);
  Check('D14 (preparacion) el repo tiene dos ramas, el proyecto solo en una, y su motor esta caliente', PasosBien and
    Existe(Rama + '\Rama.dpr') and Caliente(H), Corto(FPasos + [H]));
  R := EnGit(Ramas, ['command', 'switch', 'branch', Principal]);
  Check('D14 git switch a una rama SIN la carpeta del proyecto: no deja el cascaron, y su motor se paro', not Fallo(R) and
    not Existe(Rama) and (Length(DelServidor) = N0 - 1), Format('queda la carpeta: %s | motores %d -> %d | %s',
    [BoolToStr(Existe(Rama), True), N0, Length(DelServidor), R]));
  // D15 merge (fast-forward) de una rama que QUITA la carpeta del proyecto
  var Funde := Repo_('funde');
  var DeFunde := Proyecto('Funde', Funde);
  Paso(Funde, ['command', 'add', 'paths', Lista(['.'])]);
  Paso(Funde, ['command', 'commit', 'message', 'proyecto']);
  Paso(Funde, ['command', 'switch', 'branch', 'quita', 'create', True]);
  Borra(DeFunde);
  Paso(Funde, ['command', 'add', 'paths', Lista(['.'])]);
  Paso(Funde, ['command', 'commit', 'message', 'sin el proyecto']);
  Paso(Funde, ['command', 'switch', 'branch', OtraRama(EnGit(Funde, ['command', 'branch']))]);
  H := Hover(DeFunde + '\Funde.dpr');
  var Suyo := Retienen(DeFunde);
  Check('D15 (preparacion) la rama de destino quita la carpeta, y en esta su motor la retiene', PasosBien and Caliente(H) and
    (Length(Suyo) = 1), Format('retienen=%s | %s', [Pids(Suyo), Corto(FPasos + [H])]));
  R := EnGit(Funde, ['command', 'merge', 'branch', 'quita']);
  Check('D15 git merge de una rama SIN la carpeta del proyecto: no deja el cascaron, y su motor se paro', not Fallo(R) and
    not Existe(DeFunde) and (Vivos(Suyo) = ''), Format('queda la carpeta: %s | su motor %s, vivos %s | %s',
    [BoolToStr(Existe(DeFunde), True), Pids(Suyo), Vivos(Suyo), R]));
  // D16 stash push de un proyecto que solo esta en el indice, y pop
  var Aparca := Repo_('aparca');
  var DeAparca := Proyecto('Aparca', Aparca);
  Paso(Aparca, ['command', 'add', 'paths', Lista(['.'])]);
  H := Hover(DeAparca + '\Aparca.dpr');
  Suyo := Retienen(DeAparca);
  Check('D16 (preparacion) el proyecto esta en el indice y su motor retiene la carpeta', PasosBien and Caliente(H) and
    (Length(Suyo) = 1), Format('retienen=%s | %s', [Pids(Suyo), Corto(FPasos + [H])]));
  R := EnGit(Aparca, ['command', 'stash']);
  Check('D16 git stash de un proyecto recien anadido: se lleva la carpeta entera, y su motor se paro', not Fallo(R) and
    not Existe(DeAparca) and (Vivos(Suyo) = ''), Format('queda la carpeta: %s | su motor %s, vivos %s | %s',
    [BoolToStr(Existe(DeAparca), True), Pids(Suyo), Vivos(Suyo), R]));
  R := EnGit(Aparca, ['command', 'stash', 'action', 'pop']);
  H := Hover(DeAparca + '\Aparca.dpr');
  Check('D16 ...y stash pop la devuelve, y el LSP contesta en ella', not Fallo(R) and Existe(DeAparca + '\Aparca.dpr') and
    Caliente(H), Corto([R, H]));
  // D18 lo que no reescribe nada no para a nadie. Con SU repo y su proyecto (iba sobre el motor de D16: rojo por el fallo de otro)
  var Quieto := Repo_('quieto');
  var DeQuieto := Proyecto('Quieto', Quieto);
  Paso(Quieto, ['command', 'add', 'paths', Lista(['.'])]);
  H := Hover(DeQuieto + '\Quieto.dpr');
  Suyo := Retienen(DeQuieto);
  var Antes := DelServidor;
  var R1 := EnGit(Quieto, ['command', 'stash', 'action', 'list']);
  var R2 := EnGit(Quieto, ['command', 'switch', 'branch', 'nueva', 'create', True]);
  Check('D18 stash list y switch create=true no paran ningun motor (paraban los del repo entero)', PasosBien and Caliente(H) and
    (Length(Suyo) = 1) and not Fallo(R1) and not Fallo(R2) and (Vivos(Suyo) = Pids(Suyo)) and (Pids(DelServidor) = Pids(Antes)),
    Format('su motor %s | motores %s -> %s | %s', [Pids(Suyo), Pids(Antes), Pids(DelServidor), Corto(FPasos + [H, R1, R2])]));
  // D19 stash push con una ruta: los motores de ESA carpeta, y ningun otro
  var Pareja := Repo_('pareja'); // ('dos' es la carpeta del proyecto Dos, de D3)
  var Equis := Proyecto('Equis', Pareja);
  var Ye := Proyecto('Ye', Pareja);
  Paso(Pareja, ['command', 'add', 'paths', Lista(['.'])]);
  Paso(Pareja, ['command', 'commit', 'message', 'dos proyectos']);
  Agrega(Equis + '\UMain.pas', #13#10'// un cambio'#13#10);
  H := Hover(Equis + '\Equis.dpr');
  var H2 := Hover(Ye + '\Ye.dpr');
  var DeX := Retienen(Equis);
  var DeY := Retienen(Ye);
  Check('D19 (preparacion) dos proyectos del mismo repo, cada uno con su motor', PasosBien and Caliente(H) and Caliente(H2) and
    (Length(DeX) = 1) and (Length(DeY) = 1) and (Pids(DeX) <> Pids(DeY)), Corto(FPasos + [H, H2]));
  R := EnGit(Pareja, ['command', 'stash', 'paths', Lista(['Equis/UMain.pas'])]);
  Check('D19 stash push con paths: para el motor de ESA carpeta y el del otro proyecto sigue', not Fallo(R) and
    (Vivos(DeX) = '') and (Vivos(DeY) = Pids(DeY)), Format('Equis %s, vivos %s | Ye %s, vivos %s | %s',
    [Pids(DeX), Vivos(DeX), Pids(DeY), Vivos(DeY), R]));
end;

{ D17: pull de un commit que quita la carpeta del proyecto. El remoto es una carpeta de la bateria (la tool no tiene "remote add": lo
  monta el git de la maquina, que es andamio). }
procedure TRound14.ElPull;
begin
  var Origen := Base + '\origen.git';
  var Clon := Base + '\clon';
  var Otro := Base + '\otro';
  var Andamio: TArray<string> := [GitFuera(['init', '--bare', Origen], Base), GitFuera(['clone', Origen, Clon], Base)];
  FPasos := nil;
  var Trae := Proyecto('Trae', Clon);
  Paso(Clon, ['command', 'config', 'name', 'user.name', 'message', 'round14']);
  Paso(Clon, ['command', 'config', 'name', 'user.email', 'message', 'round14@example.com']);
  Paso(Clon, ['command', 'add', 'paths', Lista(['.'])]);
  Paso(Clon, ['command', 'commit', 'message', 'con el proyecto']);
  var Rama := GitFuera(['branch', '--show-current'], Clon).Trim;
  Paso(Clon, ['command', 'push', 'remote', 'origin', 'ref', Rama]); // 1.19.0: push envia UN nombre de rama (HEAD no lo es)
  Andamio := Andamio + [GitFuera(['clone', Origen, Otro], Base)];
  Borra(Otro + '\Trae');
  Escribe(Otro + '\LEEME.txt', 'sin el proyecto');
  Andamio := Andamio + [GitFuera(['add', '-A'], Otro), GitFuera(['commit', '-m', 'sin el proyecto'], Otro),
    GitFuera(['push', 'origin', 'HEAD'], Otro)];
  var H := Hover(Trae + '\Trae.dpr');
  var Suyo := Retienen(Trae);
  Check('D17 (preparacion) el remoto ya no tiene la carpeta, y aqui su motor la retiene', PasosBien and (Rama <> '') and
    Caliente(H) and (Length(Suyo) = 1), Format('rama=%s retienen=%s | %s | %s', [Rama, Pids(Suyo), Corto(FPasos + [H]),
    Corto(Andamio)]));
  var R := EnGit(Clon, ['command', 'pull', 'remote', 'origin', 'branch', Rama]);
  Check('D17 git pull de un commit SIN la carpeta del proyecto: no deja el cascaron, y su motor se paro', not Fallo(R) and
    not Existe(Trae) and (Vivos(Suyo) = ''), Format('queda la carpeta: %s | su motor %s, vivos %s | %s',
    [BoolToStr(Existe(Trae), True), Pids(Suyo), Vivos(Suyo), R]));
end;

procedure TRound14.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 30);
  Carpetas;
  ConLaTool;
  ConGit;
  ElPull;
  // salida LIMPIA: el servidor para sus motores; y el enlace que fue a la papelera se quita como enlace, nunca lo de detras
  Cierra(Srv);
  for var X in Copias(Base, 'enlace', '', True) + [Base + '\enlace'] do
    if EsEnlace(X) then
      QuitaCarpeta(X);
end;

initialization
  Apunta('round14', 'round-14 battery', TRound14);

end.
