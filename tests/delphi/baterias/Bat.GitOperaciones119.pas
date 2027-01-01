unit Bat.GitOperaciones119;

{ delphi_git sin "args" (1.19.0; David, 14-oct-2026: "el agente pide una
  operacion; por defecto lo nuestro"). Cada comando toma SUS campos y el
  servidor compone la orden eligiendo de lo que git dice: una revision que
  encuentra, un nombre que admite, un remoto del repo, una ruta del repo.

    O1  (retirado en la 1.27: args, GIT-068, lo mide test_git_argfilter)
    O2  paths como texto suelto: GIT-069
    O3  status con paths
    O4  add + commit; log count=1 format=dated: hash, fecha y asunto
    O5  diff ref/to format=stat; diff staged
    O6  una ref que no existe: GIT-070
    O7  switch create y vuelta; una rama "-f" no es una opcion: GIT-071
    O8  merge de una rama (ff); merge action=otra: GIT-007
    O9  stash con paths devuelve SOLO ese fichero a HEAD; pop lo trae
    O10 restore paths saca del indice y no toca el fichero
    O11 tag con nombre y mensaje (anotado); tag lista; tag sin nombre con ref o message: GIT-091 (falta name;
        GIT-038 decia que message "no va con tag", Hermes 10-nov-2026)
    O15 diff con context y un format de resumen (stat, shortstat, name-only): GIT-090, sin parche (git lo
        traia entero: su -U implica --patch; Hermes, 10-nov-2026); con format=words, si
    O12 show patch=true trae el diff; sin el, el stat
    O13 log search encuentra el commit; sin resultado, GIT-058
    O14 un campo que no va con el comando: GIT-038
    O15 push sin remote con ref: GIT-074; push origin main al remoto de la
        jaula; un ref "+main" (forzar) no es un nombre: GIT-046
    O16 pull remote+branch (ff)
    O17 una ruta de paths fuera del repo: GIT-012
    O18 una ruta de paths en su unidad virtual (srvX:) llega traducida
    O19 config name=user.name
    O20 worktree action=list

  De tests\python\test_git_operaciones_119.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitOperaciones119 = class(TPrueba)
  strict private
    Repo_: string;
    function Git(const A: TArray<string>; const Cwd: string = ''): string;
    function G(const Kw: array of const): string;
  public
    procedure Mide; override;
  end;

function TGitOperaciones119.Git(const A: TArray<string>; const Cwd: string): string;
begin
  Result := Ejecuta(['git'] + A, (if Cwd <> '' then Cwd else Repo_)).Texto;
end;

function TGitOperaciones119.G(const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', Repo_], Kw));
end;

procedure TGitOperaciones119.Mide;
begin
  Repo_ := Jaula + '\repo';
  var Remoto := Jaula + '\remoto.git';
  var Otro := Jaula + '\otro';
  CreaCarpeta(Repo_);
  Git(['init', '-q', '-b', 'main']);
  Git(['config', 'user.name', 'Bateria']);
  Git(['config', 'user.email', 'b@x']);
  EscribeDos(Repo_ + '\a.txt', 'uno'#10);
  Git(['add', 'a.txt']);
  Git(['commit', '-q', '-m', 'primero']);
  // con su HEAD en main: con el de por defecto (master) un clone no saca nada y el commit "desde fuera" de O16 no llegaba a
  // main (medido)
  Ejecuta(['git', 'init', '-q', '--bare', '-b', 'main', Remoto]);
  Git(['remote', 'add', 'origin', Remoto]);
  Git(['push', '-q', 'origin', 'main']);
  CreaCarpeta(Otro);
  EscribeDos(Otro + '\fuera.txt', 'x');
  Arranca([], 180);
  // (O1, args: GIT-068, lo mide UNA vez test_git_argfilter; revisor de baterias de la 1.27)
  var R := G(['command', 'status', 'paths', 'a.txt']);
  Check('O2 paths como texto suelto: GIT-069', Es(R, SR_GIT_PATHS_NO_ES_LISTA), Copy(R, 1, 200));
  EscribeDos(Repo_ + '\a.txt', 'uno'#10'dos'#10);
  EscribeDos(Repo_ + '\b.txt', 'be'#10);
  R := G(['command', 'status', 'paths', Lista(['a.txt'])]);
  Check('O3 status con paths: solo a.txt', R.Contains('exit=0') and R.Contains('a.txt') and not R.Contains('b.txt'),
    Copy(R, 1, 300));
  R := G(['command', 'add', 'paths', Lista(['a.txt', 'b.txt'])]);
  var R2 := G(['command', 'commit', 'message', 'segundo: a y b']);
  var R3 := G(['command', 'log', 'count', 1, 'format', 'dated']);
  Check('O4 add + commit; log count=1 format=dated', R.Contains('exit=0') and R2.Contains('exit=0') and
    R3.Contains('segundo: a y b') and (Veces(#10, R3) <= 2) and R3.Contains('20'),
    Dice([Copy(R, 1, 120), Copy(R2, 1, 120), Copy(R3, 1, 200)]));
  R := G(['command', 'diff', 'ref', 'HEAD~1', 'to', 'HEAD', 'format', 'stat']);
  EscribeDos(Repo_ + '\b.txt', 'be'#10'be2'#10);
  G(['command', 'add', 'paths', Lista(['b.txt'])]);
  R2 := G(['command', 'diff', 'staged', True]);
  Check('O5 diff ref/to stat; diff staged', R.Contains('a.txt') and R.Contains('|') and R2.Contains('+be2'),
    Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  R := G(['command', 'diff', 'ref', 'no-existe-esta-rama']);
  Check('O6 una ref que no existe: GIT-070', Es(R, SR_GIT_REF_NO_VALE_FMT), Copy(R, 1, 200));
  G(['command', 'commit', 'message', 'tercero']);
  R := G(['command', 'switch', 'branch', 'rama1', 'create', True]);
  EscribeDos(Repo_ + '\c.txt', 'ce'#10);
  G(['command', 'add', 'paths', Lista(['c.txt'])]);
  G(['command', 'commit', 'message', 'en rama1']);
  R2 := G(['command', 'switch', 'branch', 'main']);
  R3 := G(['command', 'switch', 'branch', '-f']);
  Check('O7 switch create y vuelta; "-f" no es opcion: GIT-071', R.Contains('exit=0') and R2.Contains('exit=0') and
    Es(R3, SR_GIT_NOMBRE_NO_VALE_FMT) and (Git(['branch', '--show-current']).Trim = 'main'),
    Dice([Copy(R, 1, 150), Copy(R2, 1, 150), Copy(R3, 1, 200)]));
  R := G(['command', 'merge', 'branch', 'rama1']);
  R2 := G(['command', 'merge', 'action', 'squash']);
  Check('O8 merge ff de rama1; action=squash: GIT-007', R.Contains('exit=0') and TFile.Exists(Repo_ + '\c.txt') and
    Es(R2, SR_GIT_MERGE_ARGS), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  EscribeDos(Repo_ + '\a.txt', 'cambiado'#10);
  EscribeDos(Repo_ + '\b.txt', 'cambiado b'#10);
  R := G(['command', 'stash', 'paths', Lista(['a.txt']), 'message', 'aparco a']);
  var ATras := Texto(Repo_ + '\a.txt');
  var BTras := Texto(Repo_ + '\b.txt');
  R2 := G(['command', 'stash', 'action', 'pop']);
  Check('O9 stash con paths: SOLO a.txt vuelve a HEAD; pop lo trae', R.Contains('exit=0') and (ATras <> 'cambiado'#10) and
    (BTras = 'cambiado b'#10) and (Texto(Repo_ + '\a.txt') = 'cambiado'#10),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200), ATras, BTras]));
  G(['command', 'add', 'paths', Lista(['a.txt'])]);
  R := G(['command', 'restore', 'paths', Lista(['a.txt'])]);
  var Staged := Git(['diff', '--cached', '--name-only']);
  Check('O10 restore saca del indice y no toca el fichero', R.Contains('exit=0') and not Staged.Contains('a.txt') and
    (Texto(Repo_ + '\a.txt') = 'cambiado'#10), Dice([Copy(R, 1, 200), Staged]));
  Git(['checkout', '--', 'a.txt', 'b.txt']);
  R := G(['command', 'tag', 'name', 'v0.1', 'message', 'la primera']);
  R2 := G(['command', 'tag']);
  R3 := G(['command', 'tag', 'ref', 'HEAD']);
  var R4 := G(['command', 'tag', 'message', 'sin nombre']);
  Check('O11 tag anotado; tag lista; tag sin nombre con ref o message: GIT-091, falta name', R.Contains('exit=0') and
    R2.Contains('v0.1') and (Git(['cat-file', '-t', 'v0.1']).Trim = 'tag') and Abre(R3, SR_GIT_TAG_SIN_NOMBRE_FMT) and
    Abre(R4, SR_GIT_TAG_SIN_NOMBRE_FMT) and R4.Contains('name='),
    Dice([Copy(R, 1, 150), Copy(R2, 1, 150), Copy(R3, 1, 200), Copy(R4, 1, 200)]));
  // O15: context con un format de resumen
  EscribeCrudo(Repo_ + '\a.txt', Crudo(Repo_ + '\a.txt') + 'otra linea'#13#10);
  var Malos: TArray<string> := nil;
  for var Forma in ['stat', 'shortstat', 'name-only'] do
  begin
    var Dado := G(['command', 'diff', 'format', Forma, 'context', 3]);
    if not Abre(Dado, SR_GIT_CONTEXTO_SIN_PARCHE_FMT) then
      Malos := Malos + [Forma + ': ' + Copy(Dado, 1, 160)];
  end;
  var R5 := G(['command', 'diff', 'format', 'words', 'context', 3]);
  var R6 := G(['command', 'diff', 'format', 'shortstat']);
  Check('O15 diff con context y un format de resumen: GIT-090 sin parche; con words si; shortstat solo el resumen',
    (Malos = nil) and R5.Contains('exit=0') and R6.Contains('exit=0') and not R6.Contains('@@'),
    Dice([Junta(Malos), Copy(R5, 1, 160), Copy(R6, 1, 200)]));
  Git(['checkout', '--', 'a.txt']);
  R := G(['command', 'show', 'ref', 'HEAD~1', 'patch', True]);
  R2 := G(['command', 'show', 'ref', 'HEAD~1']);
  Check('O12 show patch=true trae el diff; sin el, el stat', R.Contains('@@') and not R2.Contains('@@') and R2.Contains('|'),
    Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  R := G(['command', 'log', 'search', 'be2']);
  R2 := G(['command', 'log', 'search', 'texto-que-no-esta']);
  Check('O13 log search lo encuentra; sin resultado, GIT-058', R.Contains('tercero') and Es(R2, SN_GIT_PICKAXE_VACIO),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 300)]));
  R := G(['command', 'status', 'branch', 'main']);
  Check('O14 un campo que no va con el comando: GIT-038', Es(R, SR_GIT_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 200));
  R := G(['command', 'push', 'ref', 'main']);
  R2 := G(['command', 'push', 'remote', 'origin', 'ref', 'main']);
  R3 := G(['command', 'push', 'remote', 'origin', 'ref', '+main']);
  Check('O15 push: ref sin remote GIT-074; origin main sube; "+main" GIT-046', Es(R, SR_GIT_SIN_REMOTO_FMT) and
    R2.Contains('exit=0') and (Git(['rev-parse', 'main'], Remoto).Trim = Git(['rev-parse', 'main']).Trim) and
    Es(R3, SR_GIT_PUSH_NOMBRE_FMT), Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Copy(R3, 1, 200)]));
  var OtroClon := Base + '\clon2';
  Ejecuta(['git', 'clone', '-q', Remoto, OtroClon]);
  Ejecuta(['git', '-C', OtroClon, '-c', 'user.name=x', '-c', 'user.email=x@x', 'commit', '-q', '--allow-empty', '-m',
    'desde fuera']);
  Ejecuta(['git', '-C', OtroClon, 'push', '-q', 'origin', 'main']);
  R := G(['command', 'pull', 'remote', 'origin', 'branch', 'main']);
  Check('O16 pull remote+branch (ff)', R.Contains('exit=0') and Git(['log', '-1', '--format=%s']).Contains('desde fuera'),
    Copy(R, 1, 300));
  R := G(['command', 'add', 'paths', Lista([Otro + '\fuera.txt'])]);
  Check('O17 una ruta de paths fuera del repo: GIT-012', Es(R, SR_GIT_STASH_RUTA_FMT), Copy(R, 1, 200));
  EscribeDos(Repo_ + '\v.txt', 've'#10);
  R := G(['command', 'add', 'paths', Lista([Virtual(Repo_ + '\v.txt')])]);
  Check('O18 una ruta de paths en su unidad virtual llega traducida', R.Contains('exit=0') and
    Git(['diff', '--cached', '--name-only']).Contains('v.txt'), Copy(R, 1, 200));
  // ...y tambien cuando el cliente manda la lista como su TEXTO JSON (el esquema viejo en cache): la entrada la deja en una
  // forma (NormalizaListas) antes de traducir; llegaba sin traducir y caia en GUARD-023 (medido en vivo)
  EscribeDos(Repo_ + '\w.txt', 'we'#10);
  R := G(['command', 'add', 'paths', EnJson(Lista([Virtual(Repo_ + '\w.txt')]))]);
  Check('O18b la lista como texto JSON con una ruta virtual, igual que el array', R.Contains('exit=0') and
    Git(['diff', '--cached', '--name-only']).Contains('w.txt'), Copy(R, 1, 200));
  R := G(['command', 'config', 'name', 'user.name', 'message', 'Otro Nombre']);
  Check('O19 config name=user.name', R.Contains('exit=0') and (Git(['config', 'user.name']).Trim = 'Otro Nombre'),
    Copy(R, 1, 200));
  R := G(['command', 'worktree', 'action', 'list']);
  Check('O20 worktree action=list', R.Contains('exit=0') and R.Contains('repo'), Copy(R, 1, 200));
end;

initialization
  Apunta('git_operaciones_119', 'git operaciones 1.19.0', TGitOperaciones119);

end.
