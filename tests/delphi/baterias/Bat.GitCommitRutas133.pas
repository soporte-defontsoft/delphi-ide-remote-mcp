unit Bat.GitCommitRutas133;

{ 1.33: delphi_git commit con paths - prepara ESAS rutas y confirma SOLO ellas, en una llamada.

  Medido en el banco de descripciones (10-dic-2026, dos modelos locales, qwen4-35b-a3b-nvfp4 y
  qwen3.8-flash-next): "cambia el puerto en config.ini y guardalo con un commit" pedia leer, editar,
  add y commit, y los dos se quedaban sin turnos buscando el repo y preparando. Ahora commit admite
  paths: el servidor hace el add de command=add (lo nuestro fuera) y git confirma solo esas rutas
  (--only, lo que git hace con rutas; medido con git 2.53: un fichero nuevo necesita el add antes).
  Lo preparado aparte se queda preparado. Contra la 1.32.0, paths con commit era GIT-038 (no va con
  el comando): todo sale rojo alli menos K8 (el control) y la fixture.

    K1 commit paths=[a.txt] con c.txt preparado aparte: HEAD trae SOLO a.txt; c.txt sigue preparado
    K2 un fichero NUEVO sin rastrear: commit paths=[b.txt] lo confirma
    K3 paths=["."] con la papelera del servidor en el arbol: la papelera ni se confirma ni se nombra
    K4 rutas sin cambios: GIT-097, sin la papelera, sin commit nuevo
    K5 una ruta fuera del repo: la negativa de las rutas (GIT-012), sin commit
    K6 un fichero ignorado: lo dice el add (GIT-078, con su regla) y no hay commit
    K7 un junction del arbol hacia fuera: GIT-076 antes de git, la victima intacta, sin commit
    K8 control: commit SIN paths sigue confirmando todo lo preparado
    K9 action=amend con paths: rehace el ultimo commit con esa ruta y el mensaje nuevo
    K10 la descripcion de paths lo dice (SP_GIT_PATHS nombra commit) y es la que sirve el servidor
    K6 (revisado, D6 de los revisores de la 1.33) un modificado y un ignorado juntos: GIT-098 con la regla (GIT-078),
       ANTES del add: el modificado NO queda preparado (se preparaba y el commit no se hacia, sin decirlo)
    K11 un repo sin identidad: el commit falla DESPUES del add y la respuesta lo dice (GIT-100): la ruta queda preparada
    K12 un merge a medias: GIT-099 antes de tocar nada; el conflicto sigue como estaba

  De tests\python\test_git_commit_rutas_133.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitCommitRutas133 = class(TPrueba)
  strict private
    Global: string;
    Repo_: string;
    function Git(const Kw: array of const): string;
    function G(const A: TArray<string>; const ElRepo: string = ''): string;
    function EnHead: TArray<string>;
    function Preparados: TArray<string>;
    procedure Guarda(const Nombre: string; const Datos: string);
  public
    procedure Mide; override;
  end;

function TGitCommitRutas133.Git(const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', Repo_], Kw), 120);
end;

{ git a pelo, para MEDIR lo que quedo y para el estado que la tool no crea (un merge a medias). }
function TGitCommitRutas133.G(const A: TArray<string>; const ElRepo: string = ''): string;
begin
  Result := Ejecuta(['git', '-C', (if ElRepo <> '' then ElRepo else Repo_)] + A, '', ['GIT_CONFIG_GLOBAL=' + Global]).Texto.Trim;
end;

function TGitCommitRutas133.EnHead: TArray<string>;
begin
  Result := Lineas(G(['show', '--name-only', '--format=', 'HEAD']));
end;

function TGitCommitRutas133.Preparados: TArray<string>;
begin
  Result := Lineas(G(['diff', '--cached', '--name-only']));
end;

procedure TGitCommitRutas133.Guarda(const Nombre: string; const Datos: string);
begin
  EscribeCrudo(Repo_ + '\' + Nombre, Datos);
end;

procedure TGitCommitRutas133.Mide;
begin
  Repo_ := Jaula + '\repo';
  // fuera de las raices: nunca se toca
  var VIC := Base + '\victima';
  var Enlace := Repo_ + '\enlace';
  CreaCarpeta(Repo_);
  CreaCarpeta(VIC);
  EscribeCrudo(VIC + '\v.txt', 'de otro'#13#10);
  // la config GLOBAL del usuario, vacia: lo que haya en la de la maquina no decide
  Global := Base + '\global.gitconfig';
  EscribeCrudo(Global, '');
  Arranca(['GIT_CONFIG_GLOBAL=' + Global]);
  try
    Guarda('a.txt', 'a'#13#10);
    Guarda('c.txt', 'c'#13#10);
    Guarda('.gitignore', '*.log'#13#10);
    Git(['command', 'init']);
    Git(['command', 'config', 'name', 'user.name', 'message', 'Sonda']);
    Git(['command', 'config', 'name', 'user.email', 'message', 'sonda@example.com']);
    Git(['command', 'add', 'paths', Lista(['a.txt', 'c.txt', '.gitignore'])]);
    Git(['command', 'commit', 'message', 'base']);
    var LaBase := G(['rev-parse', 'HEAD']);
    // K1: a.txt modificado, c.txt preparado aparte
    Guarda('a.txt', 'a2'#13#10);
    Guarda('c.txt', 'c2'#13#10);
    Git(['command', 'add', 'paths', Lista(['c.txt'])]);
    var R := Git(['command', 'commit', 'message', 'solo a', 'paths', Lista(['a.txt'])]);
    Check('K1 commit paths=[a.txt]: HEAD trae SOLO a.txt y c.txt sigue preparado (ROJO contra 1.32.0: GIT-038)',
      R.StartsWith('exit=0') and Iguales(EnHead, ['a.txt']) and Iguales(Preparados, ['c.txt']),
      Dice([Copy(R, 1, 400), Junta(EnHead), Junta(Preparados)]));
    // K2: un fichero nuevo
    Guarda('b.txt', 'b'#13#10);
    R := Git(['command', 'commit', 'message', 'nuevo b', 'paths', Lista(['b.txt'])]);
    Check('K2 un fichero NUEVO sin rastrear: commit paths=[b.txt] lo confirma (sin add aparte)', R.StartsWith('exit=0') and
      Iguales(EnHead, ['b.txt']), Dice([Copy(R, 1, 400), Junta(EnHead)]));
    // K3: "." con la papelera del servidor en el arbol (la deja una edicion por el servidor)
    Llama('delphi_textedit', ['path', Repo_ + '\a.txt', 'old', 'a2', 'new', 'a3']);
    var Papelera_ := Repo_ + '\' + PAPELERA;
    var HayPapelera := TDirectory.Exists(Papelera_) and (Nombres(Papelera_) <> nil);
    R := Git(['command', 'commit', 'message', 'todo', 'paths', Lista(['.'])]);
    Check('K3 paths=["."] con la papelera en el arbol: se confirma a.txt y c.txt, la papelera ni entra ni se nombra',
      HayPapelera and R.StartsWith('exit=0') and Iguales(Ordena(EnHead), ['a.txt', 'c.txt']) and not R.Contains(PAPELERA) and
      not Alguno(EnHead, function(const X: string): Boolean
begin
  Result := X.Contains(PAPELERA);
end), Dice([HayPapelera, Copy(R, 1, 400), Junta(EnHead)]));
    // K4: rutas sin cambios
    var Antes := G(['rev-parse', 'HEAD']);
    R := Git(['command', 'commit', 'message', 'nada', 'paths', Lista(['a.txt'])]);
    Check('K4 rutas sin cambios: GIT-097 con nuestro estado, sin la papelera y sin commit nuevo', Rechazado(R) and
      Es(R, SN_GIT_COMMIT_RUTAS_SIN_CAMBIOS_FMT) and not R.Contains(PAPELERA) and (G(['rev-parse', 'HEAD']) = Antes),
      Copy(R, 1, 500));
    // K5: una ruta de la jaula que no es del repo (una de fuera de las raices la para antes la jaula, GUARD-002)
    Guarda('a.txt', 'a4'#13#10);
    var Otro := Jaula + '\otro.txt';
    EscribeCrudo(Otro, 'otro'#13#10);
    R := Git(['command', 'commit', 'message', 'fuera', 'paths', Lista([Otro])]);
    Check('K5 una ruta fuera del repo: la negativa de las rutas (GIT-012) y sin commit', Rechazado(R) and
      Es(R, SR_GIT_STASH_RUTA_FMT) and (G(['rev-parse', 'HEAD']) = Antes), Copy(R, 1, 400));
    // K6: un ignorado junto a un modificado (a.txt viene modificado de K5)
    Guarda('x.log', 'log'#13#10);
    R := Git(['command', 'commit', 'message', 'ignorado', 'paths', Lista(['a.txt', 'x.log'])]);
    Check('K6 un ignorado con un modificado: GIT-098 con su regla (GIT-078) ANTES del add, sin commit y a.txt sin ' +
        'preparar (ROJO contra el build sin D6: lo preparaba)', Rechazado(R) and Es(R, SR_GIT_COMMIT_RUTAS_IGNORADAS_FMT) and
      Es(R, SN_GIT_ADD_IGNORADO_FMT) and R.Contains('.gitignore') and not MatchStr('a.txt', Preparados) and
      (G(['rev-parse', 'HEAD']) = Antes), Dice([Copy(R, 1, 600), Junta(Preparados)]));
    // K9: amend con paths (antes de plantar el enlace)
    R := Git(['command', 'commit', 'action', 'amend', 'message', 'todo, enmendado', 'paths', Lista(['a.txt'])]);
    Check('K9 action=amend con paths: rehace el ultimo commit con a.txt y el mensaje nuevo', R.StartsWith('exit=0') and
      (G(['log', '-1', '--format=%s']) = 'todo, enmendado') and
      (G(['rev-parse', 'HEAD~1']) = G(['rev-parse', Antes + '~1'])) and (G(['show', 'HEAD:a.txt']) = 'a4'),
      Dice([Copy(R, 1, 400), G(['log', '--oneline', '-3'])]));
    // K7: un junction del arbol hacia una carpeta de fuera
    Antes := G(['rev-parse', 'HEAD']);
    Check('K7 fixture: el junction hacia la victima existe', Junction(Enlace, VIC), Enlace);
    Guarda('a.txt', 'a5'#13#10);
    R := Git(['command', 'commit', 'message', 'con enlace', 'paths', Lista(['.'])]);
    Check('K7 un junction hacia fuera: GIT-076 antes de git, sin commit, nada de la victima preparado, victima intacta',
      Rechazado(R) and Es(R, SR_GIT_ENLACE_AJENO_FMT) and (G(['rev-parse', 'HEAD']) = Antes) and
      not Alguno(Preparados, function(const X: string): Boolean
begin
  Result := X.StartsWith('enlace');
end) and Iguales(Nombres(VIC), ['v.txt']) and (Crudo(VIC + '\v.txt') = 'de otro'#13#10),
  Dice([Copy(R, 1, 400), Junta(Preparados), Junta(Nombres(VIC))]));
    // quita el ENLACE, nunca lo de detras
    QuitaCarpeta(Enlace);
    // K8: control, commit sin paths
    Git(['command', 'add', 'paths', Lista(['a.txt'])]);
    // lo que haya preparado, venga de donde venga: el control no depende de K1-K9
    var Listos := Ordena(Preparados);
    R := Git(['command', 'commit', 'message', 'sin rutas']);
    Check('K8 control: commit SIN paths confirma todo lo preparado, como siempre', R.StartsWith('exit=0') and
      (Listos <> nil) and Iguales(Ordena(EnHead), Listos), Dice([Copy(R, 1, 400), Junta(Listos), Junta(EnHead)]));
    // K11: un repo sin identidad (la config global de la bateria esta vacia): el commit falla tras el add
    var Repo2 := Jaula + '\repo2';
    CreaCarpeta(Repo2);
    Git(['repo', Repo2, 'command', 'init']);
    EscribeCrudo(Repo2 + '\f.txt', 'f'#13#10);
    R := Git(['repo', Repo2, 'command', 'commit', 'message', 'sin identidad', 'paths', Lista(['f.txt'])]);
    Check('K11 sin identidad: el commit falla tras el add y GIT-100 dice que f.txt queda preparada', Rechazado(R) and
      Es(R, SN_GIT_COMMIT_RUTAS_PREPARADAS_FMT) and R.Contains('f.txt') and
      (G(['diff', '--cached', '--name-only'], Repo2) = 'f.txt'), Dice([Copy(R, 1, 600), G(['status', '--short'], Repo2)]));
    // K12: un merge a medias (lo prepara git a pelo: la tool solo hace merges --ff-only)
    var Rama := G(['rev-parse', '--abbrev-ref', 'HEAD']);
    G(['switch', '-c', 'otra']);
    Guarda('c.txt', 'de la otra'#13#10);
    G(['commit', '-am', 'otra']);
    G(['switch', Rama]);
    Guarda('c.txt', 'de aqui'#13#10);
    G(['commit', '-am', 'aqui']);
    G(['merge', 'otra']);
    var EnConflicto := G(['diff', '--name-only', '--diff-filter=U']);
    Check('K12 fixture: merge a medias con c.txt en conflicto', EnConflicto = 'c.txt', EnConflicto);
    Guarda('a.txt', 'a6'#13#10);
    Antes := G(['rev-parse', 'HEAD']);
    R := Git(['command', 'commit', 'message', 'parte', 'paths', Lista(['a.txt'])]);
    Check('K12 un merge a medias: GIT-099 sin tocar nada, el conflicto como estaba', Rechazado(R) and
      Es(R, SR_GIT_COMMIT_RUTAS_EN_MERGE) and (G(['rev-parse', 'HEAD']) = Antes) and
      (G(['diff', '--name-only', '--diff-filter=U']) = 'c.txt') and not MatchStr('a.txt', Preparados), Copy(R, 1, 500));
    G(['merge', '--abort']);
    // K10: la descripcion
    var H := Llama('delphi_help', ['command', 'tool', 'name', 'git']);
    Check('K10 SP_GIT_PATHS nombra commit y es lo que sirve el servidor', SP_GIT_PATHS.Contains('commit') and
      H.Contains(SP_GIT_PATHS), SP_GIT_PATHS);
  finally
    Cierra(Srv);
    if TDirectory.Exists(Enlace) then
      QuitaCarpeta(Enlace);
  end;
  Check('fin: la victima de fuera sigue igual', Iguales(Nombres(VIC), ['v.txt']), Junta(Nombres(VIC)));
end;

initialization
  Apunta('git_commit_rutas_133', 'git: commit con paths, add y commit de esas rutas en una llamada (1.33)', TGitCommitRutas133);

end.
