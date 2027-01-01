unit Bat.GitReescribe1182;

{ git no REESCRIBE un fichero de solo lectura DENTRO del repo al cambiar el
  arbol (1.18.2, 2x). switch/merge/pull/stash pop reescriben el arbol entero;
  solo Raiz/GitDir/Comun pasaban por la puerta, no los ficheros de dentro. Ahora
  se le pregunta a git (el juez) que ficheros tocaria (diff --name-only HEAD
  <destino>, stash show --name-only) y cada uno pasa por la puerta de siempre
  (PathDenied); si alguno es ReadOnlyPaths/ReadOnlyRoots, se niega NOMBRANDOLO.

    X1 ReadOnlyPaths=repo\U.dfm, b2 cambia U.dfm: switch b2 -> GIT-065 nombrando
       U.dfm, y U.dfm NO cambia
    X2 ReadOnlyRoots=repo\vendor, b2 cambia vendor\V.txt: switch b2 -> GIT-065
       nombrando vendor/V.txt, y V.txt NO cambia
    X3 el control: una rama que cambia solo src\ (sin tocar lo protegido) SI se
       permite y cambia src
    X4 merge --ff-only de b2 con U.dfm protegido: GIT-065, U.dfm intacto
    X5 stash pop que devolveria U.dfm protegido: GIT-065, U.dfm intacto

  Las formas que el juez no leia (revision 5.5, medido: las tres reescribian U.dfm
  con el juez de la primera version, que solo miraba "switch <un trozo>" y salia
  sin negar si git no contestaba). Desde la 1.19.0 no hay args: la rama llega
  con tipo (branch=) y git la juzga como nombre (check-ref-format) antes que nada:
    X6 switch - ya no se escribe (branch="-": GIT-071); la rama anterior por el
       nombre que git le da (branch="@(-1)", b2): GIT-065, U.dfm intacto
    X7 switch --detach b2 ya no se escribe (GIT-071), U.dfm intacto; y el juez
       sigue fallando CERRADO: un pull cuyo fetch previo falla (una rama que el
       remoto no tiene) deja el destino sin leer y, en un repo con un lugar
       protegido dentro, se NIEGA (GIT-066), U.dfm intacto
    X8 switch -c nb b2 (create con punto de partida) ya no se escribe:
       branch="nb b2" create=true -> GIT-071, U.dfm intacto
    X9 el control de X8: switch -c nb2 (sin punto de partida) no mueve el arbol y
       se permite
    X10 el control de X7: el mismo pull en un repo SIN nada protegido dentro no
       se juzga y llega a git, que dice que no encuentra la rama (el fallo
       cerrado es solo donde hay algo que proteger)
    X11 lo mismo con el repo SIENDO la raiz del workspace: la raiz no es "algo
       protegido dentro" (ASoloDentro); llega a git
    X12 una rama que se llama como el fichero protegido (U.dfm): el juez pregunta
       "diff HEAD U.dfm --" (sin el -- git no sabe si es rama o ruta y no
       contesta) -> GIT-065 nombrando U.dfm

  No medible aqui, y por eso una GUARDA (sigue verde con su mutante): que un git
  que no contesta sea un "no". Con el -- de X12, todo destino que git no sabe
  leer tambien hace fallar la operacion misma; queda para un git que se cuelga.

  El remoto de X7, X10 y X11 es un repo bare de la jaula, sin red (el de X11,
  dentro del propio repo: la raiz es el repo). Lo demas no lo necesita: basta
  la historia del repo.

  De tests\python\test_git_reescribe_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitReescribe1182 = class(TPrueba)
  strict private
    ElRepo: string;
    procedure NuevoRepo(const Nombre: string);
    procedure ConRemoto(const ElRepo: string; const Bare: string);
    function Arranca_(const RoPaths: string = ''; const RoRoots: string = ''; Raiz: string = ''): TCliente;
    function LeeUno(const ElRepo: string; const Rel: string): string;
    procedure Git(const A: TArray<string>);
    procedure W(const Rel: string; const Txt: string);
  public
    procedure Mide; override;
  end;

{ Un repo con main (U.dfm, vendor/V.txt, src/S.txt) y una rama b2 que cambia los tres. Devuelve la carpeta del repo. }
procedure TGitReescribe1182.NuevoRepo(const Nombre: string);
begin
  ElRepo := Jaula + '\' + Nombre;
  CreaCarpeta(ElRepo + '\vendor');
  CreaCarpeta(ElRepo + '\src');
  W('U.dfm', 'EN_MAIN'#10);
  W('vendor/V.txt', 'VENDOR_MAIN'#10);
  W('src/S.txt', 'SRC_MAIN'#10);
  Git(['init', '-q', '-b', 'main']);
  Git(['add', '.']);
  Git(['commit', '-qm', 'base']);
  Git(['switch', '-qc', 'b2']);
  W('U.dfm', 'DE_B2'#10);
  W('vendor/V.txt', 'VENDOR_B2'#10);
  W('src/S.txt', 'SRC_B2'#10);
  Git(['add', '.']);
  Git(['commit', '-qm', 'b2']);
  Git(['switch', '-qc', 'solosrc', 'main']);
  W('src/S.txt', 'SRC_SOLO'#10);
  Git(['add', '.']);
  Git(['commit', '-qm', 'solosrc']);
  Git(['switch', '-q', 'main']);
end;

{ origin = un clon bare del repo en la carpeta bare (dentro de la raiz): el pull de X7/X10/X11 sin red. }
procedure TGitReescribe1182.ConRemoto(const ElRepo: string; const Bare: string);
begin
  Ejecuta(['git', 'clone', '-q', '--bare', ElRepo, Bare]);
  Ejecuta(['git', 'remote', 'add', 'origin', Bare], ElRepo);
end;

function TGitReescribe1182.Arranca_(const RoPaths: string = ''; const RoRoots: string = ''; Raiz: string = ''): TCliente;
begin
  if Raiz = '' then
    Raiz := Jaula;
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Raiz];
  if RoPaths <> '' then
    Env := Env + ['DELPHI_MCP_READONLY_PATHS=' + RoPaths];
  if RoRoots <> '' then
    Env := Env + ['DELPHI_MCP_READONLY_ROOTS=' + RoRoots];
  Result := Arranca(Env);
end;

function TGitReescribe1182.LeeUno(const ElRepo: string; const Rel: string): string;
begin
  var P := ElRepo + '\' + Rel.Replace('/', '\');
  if Existe(P) then
    Result := Texto(P).Trim
  else
    Result := '<no esta>';
end;

procedure TGitReescribe1182.Git(const A: TArray<string>);
begin
  Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@e.com'] + A, ElRepo);
end;

procedure TGitReescribe1182.W(const Rel: string; const Txt: string);
begin
  EscribeDos(ElRepo + '\' + Rel.Replace('/', '\'), Txt);
end;

procedure TGitReescribe1182.Mide;
begin
  // X1: ReadOnlyPaths dentro del repo, switch lo tocaria
  NuevoRepo('r1');
  var Srv_: TCliente := Arranca_(ElRepo + '\U.dfm');
  var R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', 'b2']);
  Check('X1 switch a una rama que cambia un ReadOnlyPaths: GIT-065 nombrando U.dfm, y U.dfm intacto',
    Abre(R, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and R.Contains('U.dfm') and (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'),
    Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  // X3 el control, sobre el MISMO servidor: una rama que cambia solo src/ pasa
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', 'solosrc']);
  Check('X3 el control: switch a una rama que cambia solo src/ (nada protegido) se permite y cambia src', not Fallo(R) and
    (LeeUno(ElRepo, 'src/S.txt') = 'SRC_SOLO'), Dice([Copy(R, 1, 200), LeeUno(ElRepo, 'src/S.txt')]));
  // X2: ReadOnlyRoots=vendor, switch lo tocaria
  NuevoRepo('r2');
  Srv_ := Arranca_('', ElRepo + '\vendor');
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', 'b2']);
  // el FICHERO protegido, no 'vendor' (el texto de GIT-065 dice "a vendor" siempre), y no los que no lo son (revisor de
  // baterias, 18-oct-2026)
  Check('X2 switch a una rama que cambia un fichero de ReadOnlyRoots: GIT-065 nombrando vendor/V.txt, y V.txt intacto',
    Abre(R, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and R.Replace('\\', '/').Replace('\', '/').Contains('vendor/V.txt') and
    not R.Contains('U.dfm') and not R.Replace('\\', '/').Replace('\', '/').Contains('src/S.txt') and
    (LeeUno(ElRepo, 'vendor/V.txt') = 'VENDOR_MAIN'), Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'vendor/V.txt')]));
  // X4: merge --ff-only
  NuevoRepo('r4');
  Srv_ := Arranca_(ElRepo + '\U.dfm');
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'merge', 'branch', 'b2']);
  Check('X4 merge --ff-only de una rama que cambia un ReadOnlyPaths: GIT-065, U.dfm intacto',
    Abre(R, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'),
    Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  // X5: stash pop
  NuevoRepo('r5');
  // en main, un cambio sin commit en U.dfm, aparcado; pop lo devolveria
  EscribeDos(ElRepo + '\U.dfm', 'CAMBIO_LOCAL'#10);
  Git(['stash', 'push', '-q']);
  Srv_ := Arranca_(ElRepo + '\U.dfm');
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'stash', 'action', 'pop']);
  Check('X5 stash pop que devolveria un ReadOnlyPaths: GIT-065, U.dfm intacto (sigue en HEAD)',
    Abre(R, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'),
    Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  // X6-X9: las formas que el juez no leia, con U.dfm protegido
  NuevoRepo('r6');
  ConRemoto(ElRepo, Jaula + '\r6.git');
  Srv_ := Arranca_(ElRepo + '\U.dfm');
  // cada check desde main limpio: el rojo de uno no arrastra a los demas (con su mutante, X7 reescribe U.dfm y X8/X9 lo leian
  // ya cambiado) la rama anterior (@{-1}) tiene que ser b2
  Git(['switch', '-q', '-f', 'b2']);
  Git(['switch', '-q', '-f', 'main']);
  // 1.19.0: "switch -" ya no se escribe ("-" no es un nombre de rama: GIT-071); la rama anterior es @{-1}, que git admite como
  // nombre, y el juez la lee
  var R0 := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', '-']);
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', '@{-1}']);
  Check('X6 switch - ya no se escribe (GIT-071); la rama anterior como @{-1} cambia un ReadOnlyPaths: GIT-065 nombrando ' +
      'U.dfm, y U.dfm intacto', Abre(R0, SR_GIT_NOMBRE_NO_VALE_FMT) and Abre(R, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and
    R.Contains('U.dfm') and (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'),
    Dice([Copy(R0, 1, 160), Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  Git(['switch', '-q', '-f', 'main']);
  // 1.19.0: sin args; --detach ni se puede escribir (no es un nombre: GIT-071)
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', '--detach b2']);
  Check('X7 switch --detach b2 ya no se escribe: GIT-071, U.dfm intacto', Abre(R, SR_GIT_NOMBRE_NO_VALE_FMT) and
    (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'), Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  Git(['switch', '-q', '-f', 'main']);
  // el fallo CERRADO del juez (GIT-066), con lo que queda sin leer en 1.19.0: el fetch previo de un pull de una rama que el
  // remoto no tiene falla, y el destino (FETCH_HEAD) no es el del pull
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'pull', 'remote', 'origin', 'branch', 'noexiste']);
  Check('X7 ...y el juez falla CERRADO: un pull cuyo destino no lee (su fetch previo fallo) en un repo con algo ' +
      'protegido dentro: GIT-066, U.dfm intacto', Abre(R, SR_GIT_REESCRIBE_SIN_JUEZ_FMT) and
    (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'), Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  Git(['switch', '-q', '-f', 'main']);
  // 1.19.0: create con punto de partida ya no se escribe ("nb b2" no es un nombre)
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', 'nb b2', 'create', True]);
  Check('X8 switch -c nb b2 (create con punto de partida) ya no se escribe: GIT-071, U.dfm intacto',
    Abre(R, SR_GIT_NOMBRE_NO_VALE_FMT) and (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'),
    Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  Git(['switch', '-q', '-f', 'main']);
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', 'nb2', 'create', True]);
  Check('X9 el control: switch -c nb2 (sin punto de partida, el arbol no se mueve) se permite', R.StartsWith('exit=0') and
    (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'), Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  // X10: el control de X7, en un repo SIN nada protegido dentro
  NuevoRepo('r10');
  ConRemoto(ElRepo, Jaula + '\r10.git');
  Srv_ := Arranca_;
  // 1.19.0: el control del fallo cerrado es el pull de X7 (--detach ya no se escribe)
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'pull', 'remote', 'origin', 'branch', 'noexiste']);
  Check('X10 el control: el pull de X7 en un repo sin nada protegido dentro no se juzga y llega a git, que dice que no ' +
      'encuentra la rama', Abre(R, SR_GIT_EXIT_FMT) and R.Contains('noexiste') and (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'),
    Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  // X11: el repo ES la raiz, sin nada protegido dentro
  NuevoRepo('r11');
  // el remoto, dentro del propio repo: la raiz de la sesion es el repo
  ConRemoto(ElRepo, ElRepo + '\remoto.git');
  Srv_ := Arranca_('', '', ElRepo);
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'pull', 'remote', 'origin', 'branch', 'noexiste']);
  Check('X11 el control: el repo ES la raiz y no hay nada protegido dentro: el pull de X7 llega a git',
    Abre(R, SR_GIT_EXIT_FMT) and R.Contains('noexiste') and (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'),
    Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
  // X12: una rama que se llama como el fichero protegido
  NuevoRepo('r12');
  Git(['branch', 'U.dfm', 'b2']);
  Srv_ := Arranca_(ElRepo + '\U.dfm');
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', 'U.dfm']);
  Check('X12 una rama llamada U.dfm (como el protegido): el juez la lee como rama (--) -> GIT-065 nombrando U.dfm',
    Abre(R, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and R.Contains('U.dfm') and (LeeUno(ElRepo, 'U.dfm') = 'EN_MAIN'),
    Dice([Copy(R, 1, 260), LeeUno(ElRepo, 'U.dfm')]));
end;

initialization
  Apunta('git_reescribe_1182', 'git no reescribe un protegido 1182', TGitReescribe1182);

end.
