unit Bat.GitWorktree;

{ E2E battery for delphi_git worktree (1.4.0): ANOTHER version of the repo
  next to it, so an agent - a remote one above all - can build and compare an
  old release without leaving the MCP. Like clone: the agent picks a NEW folder
  inside its roots; no temp folders, no cleanups at start. remove takes away
  only what list shows, never the main copy, never with changes (no --force)
  and never with a link inside: measured 2026-09-26, git worktree remove
  crosses a junction in an ignored folder and empties what is behind it.
  Since 1.19.0 the subcommand goes in action= (list / add / remove), not in args.

  De tests\python\test_git_worktree.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitWorktree = class(TPrueba)
  strict private
    Repo_: string;
    Srv_: TCliente;
    function G(const A: TArray<string>; Cwd: string = ''): TSalida;
    function Server(const Env: array of const): TCliente;
    function Rechazado_(const Sale: string): Boolean;
    function Wt(const Kw: array of const): string;
  public
    procedure Mide; override;
  end;



function TGitWorktree.G(const A: TArray<string>; Cwd: string = ''): TSalida;
begin
  if Cwd = '' then
    Cwd := Repo_;
  Result := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@t'] + A, Cwd);
end;

function TGitWorktree.Server(const Env: array of const): TCliente;
begin
  // el protocolo con el que esta bateria nacio, y su plazo de 180 s
  Result := Arranca(['DELPHI_MCP_ROOTS='] + EntornoDe(Env), 180, '', '', '', '2025-03-26');
end;

function TGitWorktree.Rechazado_(const Sale: string): Boolean;
begin
  // RECHAZADO de la tool: un 'error: unknown command' de un servidor sin worktree no cuenta (pasaria por el motivo equivocado)
  Result := Rechazado(Sale);
end;

function TGitWorktree.Wt(const Kw: array of const): string;
begin
  Result := Srv_.Call('delphi_git', Une(['repo', Repo_, 'command', 'worktree'], Kw));
end;

procedure TGitWorktree.Mide;
begin
  var LA_BASE := Base;
  // su propia copia del servidor, fuera de las raices (MINE) y de la victima
  // Roots
  var Mine := LA_BASE + '\mio';
  // outside everything
  var OUT_ := LA_BASE + '\fuera';
  var VIC := OUT_ + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(VIC);
  EscribeDos(VIC + '\v.txt', 'fuera');
  // the fixture repo (git directly: the scaffolding, not what is measured)
  Repo_ := Mine + '\repo';
  CreaCarpeta(Repo_);
  G(['init', '-q']);
  EscribeDos(Repo_ + '\.gitignore', 'Compiled/'#10);
  EscribeDos(Repo_ + '\version.txt', 'uno');
  G(['add', '-A']);
  G(['commit', '-qm', 'uno']);
  G(['tag', 'v1']);
  EscribeDos(Repo_ + '\version.txt', 'dos');
  G(['commit', '-qam', 'dos']);
  Writeln('== git-worktree battery ==');
  Srv_ := Server(['DELPHI_MCP_ROOTS', Mine]);
  // 1.19.0: sin args; el subcomando va en action
  var WT_2 := Mine + '\repo-v1';
  var Sale := Wt(['action', 'list']);
  Check('list: solo la copia principal', Sale.StartsWith('exit=0') and not Sale.Contains('repo-v1'), Sale);
  Sale := Wt(['action', 'add', 'path', WT_2, 'ref', 'v1']);
  Check('add: crea la copia con la version v1', Sale.StartsWith('exit=0') and TFile.Exists(WT_2 + '\version.txt') and
    (Texto(WT_2 + '\version.txt') = 'uno'), Sale);
  Check('add: dice que es suya de limpiar y como', Es(Sale, SN_GIT_WORKTREE_ADDED_FMT) and Sale.Contains('action=remove'),
    Sale);
  Check('...y el arbol principal sigue en su version', Texto(Repo_ + '\version.txt') = 'dos', '');
  Sale := Wt(['action', 'list']);
  Check('list: la ensena', Sale.Contains('repo-v1'), Sale);
  // add: what is refused
  Sale := Wt(['action', 'add', 'path', WT_2, 'ref', 'v1']);
  Check('add a una carpeta que ya existe: RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_GIT_WORKTREE_EXISTS_FMT), Sale);
  Sale := Wt(['action', 'add', 'path', OUT_ + '\wt', 'ref', 'v1']);
  Check('add fuera de las raices: RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_JAIL_FMT) and not Existe(OUT_ + '\wt'), Sale);
  Sale := Wt(['action', 'add', 'path', Repo_ + '\dentro', 'ref', 'v1']);
  Check('add dentro del propio repo: RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_GIT_WORKTREE_INSIDE_FMT) and
    not Existe(Repo_ + '\dentro'), Sale);
  Sale := Wt(['action', 'add', 'path', Mine + '\' + TEMPORALES + '\wt', 'ref', 'v1']);
  Check('add en una carpeta muerta: RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_GUARD_DEAD_TEMP) and
    not Existe(Mine + '\' + TEMPORALES + '\wt'), Sale);
  for var Ref in ['-x', 'v1;dir', 'v1 --orphan', ''] do
  begin
    Sale := Wt(['action', 'add', 'path', Mine + '\r', 'ref', Ref]);
    Check(Format('add con ref raro: RECHAZADO (%s)', [Repr(Ref)]), Rechazado_(Sale) and Es(Sale, SR_GIT_WORKTREE_REF) and
      not Existe(Mine + '\r'), Sale);
  end;
  Ejecuta(['cmd', '/c', 'mklink', '/J', Mine + '\aFuera', OUT_]);
  Sale := Wt(['action', 'add', 'path', Mine + '\aFuera\wt', 'ref', 'v1']);
  Check('add a traves de un junction a fuera: RECHAZADO (ruta real)', Rechazado_(Sale) and Es(Sale, SR_JAIL_LINK_FMT) and
    not Existe(OUT_ + '\wt'), Sale);
  Sale := Wt(['action', 'nada']);
  Check('worktree con un action que no es list/add/remove: RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_GIT_WORKTREE_ARGS),
    Sale);
  // remove: only what list shows, never across a link, never with changes
  Sale := Wt(['action', 'remove', 'path', Mine + '\otra']);
  Check('remove de algo que no es worktree: RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_GIT_WORKTREE_NOT_LISTED_FMT), Sale);
  Sale := Wt(['action', 'remove', 'path', Repo_]);
  Check('remove de la copia principal: RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_GIT_WORKTREE_NOT_LISTED_FMT) and
    TDirectory.Exists(Repo_), Sale);
  CreaCarpeta(WT_2 + '\Compiled');
  Ejecuta(['cmd', '/c', 'mklink', '/J', WT_2 + '\Compiled\aFuera', VIC]);
  Check('fixture: junction a la victima en una carpeta ignorada del worktree', EsEnlace(WT_2 + '\Compiled\aFuera'), '');
  Sale := Wt(['action', 'remove', 'path', WT_2]);
  Check('remove con un enlace dentro: RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_GIT_WORKTREE_LINK_FMT) and
    TDirectory.Exists(WT_2), Sale);
  Check('...y la victima de fuera sigue intacta', Iguales(Nombres(VIC), ['v.txt']), Junta(Nombres(VIC)));
  // quita el ENLACE, nunca lo de detras
  QuitaCarpeta(WT_2 + '\Compiled\aFuera');
  EscribeDos(WT_2 + '\version.txt', 'cambiado');
  Sale := Wt(['action', 'remove', 'path', WT_2]);
  Check('remove con cambios: git se niega (sin forzar) y la copia sigue', Abre(Sale, SR_GIT_EXIT_FMT) and
    TDirectory.Exists(WT_2), Sale);
  G(['checkout', '--', 'version.txt'], WT_2);
  Sale := Wt(['action', 'remove', 'path', WT_2]);
  Check('remove limpio: quitado', Sale.StartsWith('exit=0') and not Existe(WT_2), Sale);
  Sale := Wt(['action', 'list']);
  Check('list: ya no la ensena', Sale.StartsWith('exit=0') and not Sale.Contains('repo-v1'), Sale);
  Check('la victima de fuera sigue intacta al final', Iguales(Nombres(VIC), ['v.txt']), Junta(Nombres(VIC)));
  Cierra(Srv_);
  // read-only mode (local stdio with no roots): list yes, add no
  var Ro: TCliente := Server([]);
  Sale := Ro.Call('delphi_git', ['repo', Repo_, 'command', 'worktree', 'action', 'list']);
  Check('solo lectura: list SI', Sale.StartsWith('exit=0'), Sale);
  Sale := Ro.Call('delphi_git', ['repo', Repo_, 'command', 'worktree', 'action', 'add', 'path', Mine + '\ro-wt', 'ref', 'v1']);
  Check('solo lectura: add RECHAZADO', Rechazado_(Sale) and Es(Sale, SR_READ_ONLY_FMT) and not Existe(Mine + '\ro-wt'), Sale);
  Cierra(Ro);
end;

initialization
  Apunta('git_worktree', 'git-worktree battery', TGitWorktree);

end.
