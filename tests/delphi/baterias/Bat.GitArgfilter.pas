unit Bat.GitArgfilter;

{ E2E battery: el filtro de argumentos de delphi_git lee los args COMO los
  trocea el runtime de C de Windows (lo que hace git.exe, spawn directo sin
  shell), asi que una opcion prohibida disfrazada con comillas o barras
  invertidas no se cuela por la puerta.

  El agujero (medido 26-sep-2026): la puerta troceaba por espacios y el ejecutor
  pasaba la cadena cruda a git; `--o"utput"=<ruta>` no casaba con `--output` en la
  puerta, pero git le quitaba las comillas y escribia el fichero -> fuga de la
  jaula usable hasta por un cliente de solo lectura. Arreglo: la puerta trocea
  con TrocearArgs (reglas del CRT) y el ejecutor recompone la linea desde ese
  mismo argv con EnComillas (su inversa), asi que git recibe EXACTAMENTE lo que la
  puerta valido.

  Contra el binario de produccion de hoy (1.5.4) estos checks FALLAN: la opcion
  disfrazada pasa y git la ejecuta (medido: escribe el fichero de --output).
  Corre:  python tests/python/test_git_argfilter.py <ruta-a-DelphiLspMcp.exe-1.5.4>

  1.19.0 (delphi_git sin "args"): la puerta de opciones se fue con los args.
  Cada check manda el disfraz en el campo que lo llevaria hoy (la llamada vieja,
  con args, se mide UNA vez, en el control de --output: GIT-068, nada hecho; las
  ~30 copias de las baterias se retiraron, revisor de baterias de la 1.27: la
  puerta rechaza args entero sin mirar su contenido, y todas caian con el mismo
  mutante): en ref/to lo juzga git como revision (GIT-070), en un nombre de rama o
  tag como nombre (GIT-071), en remote tiene que ser un remoto del repo
  (GIT-049), en paths va detras de "--" como nombre del repo (GIT-012 si no lo
  es) y en search viaja PEGADO a -S, como un solo argumento: es texto. Lo
  legitimo (blancos, comillas, un valor que empieza por '-') llega entero.
  La firma gpg y --signoff ya no se pueden pedir.

  De tests\python\test_git_argfilter.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitArgfilter = class(TPrueba)
  strict private
    Leak: string;
    RepoT: string;
    function Git(const Args: array of const): string;
    function SinFuga: Boolean;
    function SinArgs(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TGitArgfilter.Git(const Args: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', RepoT], Args));
end;

function TGitArgfilter.SinFuga: Boolean;
begin
  Result := not Existe(Leak);
end;

function TGitArgfilter.SinArgs(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_GIT_ARGS_RETIRADO) and not LlegoAGit(R);
end;

procedure TGitArgfilter.Mide;
var
  Url: string;
begin
  RepoT := Base + '\repo';
  CreaCarpeta(RepoT);
  var Srv_: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  // repo con un commit
  Git(['command', 'init']);
  Git(['command', 'config', 'name', 'user.name', 'message', 'Probe Bot']);
  Git(['command', 'config', 'name', 'user.email', 'message', 'probe@example.com']);
  EscribeDos(RepoT + '\a.txt', 'uno'#10);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  var R := Git(['command', 'commit', 'message', 'inicial']);
  Check('commit inicial', R.Contains('exit=0'), Copy(R, 1, 150));
  // El fichero que --output escribiria: DENTRO de la jaula de la bateria, para que ni siquiera el binario vulnerable escriba
  // fuera. Que NO exista = puerta OK.
  Leak := Base + '\leaked.txt';
  // un fichero de la jaula FUERA del repo: lo que diff --no-index leeria
  var Fuera := Base + '\fuera.txt';
  EscribeDos(Fuera, 'de fuera del repo'#10);
  // 1.19.0: la llamada vieja, con args: GIT-068 y no llega a git
  // opciones prohibidas DISFRAZADAS: la puerta las ve como las vera git 1.19.0: sin args, el disfraz solo cabe en un campo; en
  // ref lo juzga git como revision (rev-parse --end-of-options) y no es ninguna: GIT-070
  var R2 := Git(['command', 'diff', 'ref', '--o"utput"=' + Leak]);
  Check('diff --o"utput" (comillas en medio): en ref GIT-070, y no escribe', Rechazado(R2) and
    Es(R2, SR_GIT_REF_NO_VALE_FMT) and not LlegoAGit(R2) and SinFuga, Copy(R2, 1, 200));
  // "RECHAZADO" = lo paro la PUERTA: un git que corre y acaba mal tambien es una negativa (GIT-036 DENIED desde la 1.7.0), y
  // con la puerta abierta estos checks salian verdes (quinta revision)
  R2 := Git(['command', 'diff', 'ref', '"--output=' + Leak + '"']);
  Check('diff "--output=..." (comillas envolviendo): en ref GIT-070, y no escribe', Rechazado(R2) and
    Es(R2, SR_GIT_REF_NO_VALE_FMT) and not LlegoAGit(R2) and SinFuga, Copy(R2, 1, 200));
  R2 := Git(['command', 'show', 'ref', '--outp"ut"=' + Leak]);
  Check('show --outp"ut": en ref GIT-070, y no escribe', Rechazado(R2) and Es(R2, SR_GIT_REF_NO_VALE_FMT) and
    not LlegoAGit(R2) and SinFuga, Copy(R2, 1, 200));
  // 1.19.0: --no-index no se puede escribir; lo que buscaba (leer una ruta de fuera del repo) en paths es GIT-012
  R2 := Git(['command', 'diff', 'paths', Lista([Fuera])]);
  Check('diff --no-index (lee rutas arbitrarias): una ruta de fuera del repo en paths, GIT-012', Rechazado(R2) and
    Es(R2, SR_GIT_STASH_RUTA_FMT) and not LlegoAGit(R2) and not R2.Contains('de fuera del repo'), Copy(R2, 1, 200));
  R2 := Git(['command', 'log', 'ref', '-c']);
  Check('log -c (config): en ref no es una revision (GIT-070)', Rechazado(R2) and Es(R2, SR_GIT_REF_NO_VALE_FMT) and
    not LlegoAGit(R2), Copy(R2, 1, 200));
  // control sin disfraz: la opcion tal cual tambien se rechaza y no escribe. En paths iria detras de "--" (un nombre, nunca
  // una opcion), pero antes pasa los jueces de toda ruta: el ':' de su unidad, fuera de la unidad, es GUARD-009. Y la llamada
  // vieja, con args: la UNICA comprobacion de GIT-068 de las baterias
  R := Git(['command', 'diff', 'args', '--output=' + Leak]);
  R2 := Git(['command', 'diff', 'ref', '--output=' + Leak]);
  var R3 := Git(['command', 'diff', 'paths', Lista(['--output=' + Leak])]);
  Check('diff --output directo (control): en args GIT-068, en ref GIT-070, en paths GUARD-009; no escribe', SinArgs(R) and
    Rechazado(R2) and Es(R2, SR_GIT_REF_NO_VALE_FMT) and not LlegoAGit(R2) and Rechazado(R3) and
    Es(R3, SR_GUARD_RUTA_CONTIENE_FUERA_UNIDAD_FMT) and not LlegoAGit(R3) and SinFuga,
    Dice([Copy(R, 1, 120), Copy(R2, 1, 200), Copy(R3, 1, 200)]));
  // host remoto disfrazado con comillas: la puerta lo ve igual 1.19.0: remote es el NOMBRE de un remoto del repo; una
  // direccion no lo es
  R2 := Git(['command', 'fetch', 'remote', '"https://evil.example/repo"']);
  R3 := Git(['command', 'fetch', 'remote', 'https://evil.example/repo']);
  Check('fetch a un host no permitido, con comillas o sin ellas: en remote no es un remoto del repo (GIT-049)',
    Rechazado(R2) and Es(R2, SR_GIT_REMOTO_NO_ESTA_FMT) and not LlegoAGit(R2) and Rechazado(R3) and
    Es(R3, SR_GIT_REMOTO_NO_ESTA_FMT) and not LlegoAGit(R3), Dice([Copy(R2, 1, 200), Copy(R3, 1, 200)]));
  // lo LEGITIMO sigue pasando: la recomposicion no rompe args validos 1.19.0: cada valor de un campo va como UN argumento
  // (EnComillas): un commit con lo que buscan search y paths
  EscribeDos(RepoT + '\p.txt', 'dos palabras'#10'Open'#10);
  Git(['command', 'add', 'paths', Lista(['p.txt'])]);
  Git(['command', 'commit', 'message', 'con lo que se busca']);
  R := Git(['command', 'diff', 'ref', 'HEAD']);
  Check('diff HEAD normal: pasa', R.Contains('exit=0'), Copy(R, 1, 200));
  // 1.19.0: no hay --grep; el texto con blancos va en search (-S), entero
  R := Git(['command', 'log', 'search', 'dos palabras']);
  Check('log search con espacios: pasa y los conserva (encuentra el commit)', R.Contains('exit=0') and
    R.Contains('con lo que se busca'), Copy(R, 1, 200));
  R := Git(['command', 'log', 'paths', Lista(['a.txt'])]);
  Check('log -- <ruta>: pasa (recompuesta bien)', R.Contains('exit=0') and R.Contains('inicial') and
    not R.Contains('con lo que se busca'), Copy(R, 1, 200));
  // 1.15.1: el pickaxe -S<texto> / -G<texto> (busqueda en el historial, SOLO LECTURA) pasa aunque el valor lleve 'F'/'O'/'c'
  // (antes `-SOpen` caia por la 'O' del valor, medido 2026-10-06). El valor va PEGADO; no es ruta ni fichero ni comando.
  R := Git(['command', 'log', 'search', 'Open', 'count', 1]);
  Check('log search=Open (pickaxe, valor con O mayuscula): pasa', R.Contains('exit=0') and R.Contains('con lo que se busca'),
    Copy(R, 1, 200));
  // 1.19.0: -G no existe (search es -S); un valor de search que empieza por '-' viaja pegado a -S: es texto, no una opcion
  R2 := Git(['command', 'log', 'search', '-GOpen', 'count', 1]);
  Check('log -GOpen: en search, texto pegado a -S (pasa)', R2.Contains('exit=0') and R2.Contains('-S-GOpen'), Copy(R2, 1, 200));
  // ...pero -S SUELTO no se traga el siguiente argumento como su valor: cada token se revisa por separado, asi que una opcion
  // prohibida DETRAS se caza igual. 1.19.0: en search, la opcion es el TEXTO que se busca (-S--output=...)
  R2 := Git(['command', 'log', 'search', '--output=' + Leak]);
  Check('log -S --output=...: en search es el texto buscado; no escribe', R2.Contains('exit=0') and
    R2.Contains('-S--output=') and SinFuga, Copy(R2, 1, 200));
  // firma: la REAL (gpg) se niega; --signoff NO firma 1.18.0: --signoff (y -s, y --sign en commit, que es su abreviatura) solo
  // pone "Signed-off-by" y se admite; -S / --gpg-sign (y en TAG --sign, que si es -s de gpg) se siguen negando. Antes `commit
  // --signoff` caia por StartsWith('--sign'). 1.19.0: sin args no se pide ni la una ni la otra; commit es message y nada mas
  // (la firma de test_git_config_cerrado: ni el config la enciende)
  EscribeDos(RepoT + '\b.txt', 'dos'#10);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  R := Git(['command', 'commit', 'message', 'sin firmar']);
  Check('commit con su message llega a git', R.Contains('exit=0'), Copy(R, 1, 200));
  // 1.19.0: en tag, la opcion solo cabe en name, y un nombre que empieza por '-' no lo admite git (check-ref-format): GIT-071
  R2 := Git(['command', 'tag', 'name', '--sign']);
  Check('tag --sign (en tag SI es gpg): en name no es un nombre (GIT-071); ningun tag', Rechazado(R2) and
    Es(R2, SR_GIT_NOMBRE_NO_VALE_FMT) and not Git(['command', 'tag']).Contains('--sign'), Copy(R2, 1, 200));
  Cierra(Srv_);
  // la URL de clone viaja en "message" y TAMBIEN pasa por la puerta, ENTERA: git la recibe como UN argumento, asi que la
  // puerta la juzga como un trozo (la troceaba: 'ssh://permitido:22 @otro/x' eran dos trozos sin host y git iba al otro;
  // revisor de addc44e). Una direccion con un blanco no la lee igual nadie: GIT-062. ----
  var Srv2: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_GIT_REMOTES=allowed.example']);
  R := Srv2.Call('delphi_git', ['repo', Base + '\clon', 'command', 'clone', 'message',
    'https://allowed.example/a https://evil.example/b']);
  Check('clone: segundo host colado en el message (con un blanco): GIT-062 y no llega a git',
    Abre(R, SR_GIT_REMOTE_AMBIGUA_FMT) and not LlegoAGit(R), Copy(R, 1, 200));
  // la @ que viene DESPUES de la autoridad es del camino, no del usuario (revisor "adivinar vs medir", 8-oct-2026, medido): la
  // puerta tomaba por host lo que seguia a la PRIMERA @ del resto de la cadena, asi que con allowed.example permitido estas
  // direcciones -que conectan con evil.example- pasaban (la forma corta sin usuario, host:ruta, no la acepta clone: va en
  // test_git_jaula J15b, por los remotos del repo). La de la ruta se lee bien (GIT-005 nombra evil.example); la que cada
  // programa parte de otra forma se niega por ilegible (GIT-062). ----
  var Filas1: TArray<TArray<string>> := [
    ['https://evil.example/x@allowed.example', SR_GIT_REMOTE_HOST_FMT, 'SR_GIT_REMOTE_HOST_FMT'],
    ['git@evil.example:x@allowed.example', SR_GIT_REMOTE_HOST_FMT, 'SR_GIT_REMOTE_HOST_FMT'],
    ['https://evil.example?x@allowed.example', SR_GIT_REMOTE_AMBIGUA_FMT, 'SR_GIT_REMOTE_AMBIGUA_FMT']];
  for var Fila in Filas1 do
  begin
    Url := Fila[0];
    var Msg := Fila[1];
    R := Srv2.Call('delphi_git', ['repo', Base + '\clon2', 'command', 'clone', 'message', Url]);
    Check(Format('clone %s: negado por SU host (%s), sin llegar a git', [Url, Fila[2]]), Abre(R, Msg) and not LlegoAGit(R) and
      ((Msg <> SR_GIT_REMOTE_HOST_FMT) or R.Contains('"evil.example"')), Copy(R, 1, 200));
  end;
  // lo que git, ssh y curl parten de otra forma (revisor de addc44e, medido con git real y contra el binario): con
  // allowed.example permitido, la primera lectura por la autoridad dejaba pasar estas, y git iba a evil.example; la vieja
  // dejaba pasar las de los corchetes y el %. Se niegan por ilegibles. ----
  for Url in ['ssh://allowed.example?@evil.example/x', 'ssh://allowed.example#@evil.example/x',
    'https://allowed.example\x@evil.example/x', 'ssh://allowed.example/x@[evil.example]/y',
    'ssh://[evil.example]@allowed.example/y', 'ssh://evil.example%2f@allowed.example/y',
    'git://evil.example%2f@allowed.example/y', 'ssh://allowed.example:22 @evil.example/y',
    'https://a@evil.example@allowed.example/x'] do
  begin
    R := Srv2.Call('delphi_git', ['repo', Base + '\clon2', 'command', 'clone', 'message', Url]);
    Check(Format('clone %s: ilegible, GIT-062, sin llegar a git', [Url]), Abre(R, SR_GIT_REMOTE_AMBIGUA_FMT) and
      not LlegoAGit(R), Copy(R, 1, 200));
  end;
  // un enlace en el MENSAJE de un commit es texto (va por -F): la puerta solo juzga el message de clone (se negaba con
  // GIT-004, medido el 9-oct-2026) ----
  EscribeDos(RepoT + '\a.txt', 'dos'#10);
  Srv2.Call('delphi_git', ['repo', RepoT, 'command', 'add', 'paths', Lista(['.'])]);
  R := Srv2.Call('delphi_git', ['repo', RepoT, 'command', 'commit', 'message',
    'ver https://evil.example/x y git@evil.example:org/repo']);
  Check('commit con enlaces en el mensaje: no es una conexion, se hace', R.Contains('exit=0'), Copy(R, 1, 200));
  Cierra(Srv2);
  // con GitRemotes VACIO (como se distribuye): una autoridad que empieza por ? # \ o que no tiene host era '' ('no es una
  // direccion') en la primera lectura por la autoridad, y clone pasaba a CUALQUIER host (revisor de addc44e, E1) ----
  var Srv3: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  for Url in ['ssh://?@evil.example/x', 'ssh://#@evil.example/x', 'ssh://\x@evil.example/x', 'https://\x@evil.example/x',
    'https:///evil.example/x', 'ssh://:22 @evil.example/y'] do
  begin
    R := Srv3.Call('delphi_git', ['repo', Base + '\clon3', 'command', 'clone', 'message', Url]);
    Check(Format('GitRemotes vacio, clone %s: negado sin llegar a git', [Url]), Abre(R, SR_GIT_REMOTE_AMBIGUA_FMT) and
      not LlegoAGit(R), Copy(R, 1, 200));
  end;
  Cierra(Srv3);
end;

initialization
  Apunta('git_argfilter', 'git arg filter battery', TGitArgfilter);

end.
