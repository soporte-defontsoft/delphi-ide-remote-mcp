unit Bat.UrlDeRed1231;

{ El esquema de una direccion de git, por UN lector (V130 de la 1.23.1).

  Habia dos lectores de "esto es una direccion de red": GitUrlHost (la puerta de los hosts: el
  esquema sin mayusculas) y EsUrlDeRed (lo que clone y un remoto del repo admiten: cuatro esquemas
  escritos en minusculas). Medido el juez, git: HTTPS:// y Https:// son https para el (los lleva
  curl); GIT:// y SSH:// en mayusculas no los entiende y falla el solo. Asi que HTTPS://<host
  permitido>/x pasaba la puerta y la tool lo negaba.

    U1 clone de HTTPS://<permitido>/x: no es SR_GIT_CLONE_URLS_ACCEPTED (ROJA contra b108a04); es git
       el que contesta
    U2 (guarda) clone de HTTPS://<no permitido>/x: la puerta de los hosts lo niega
    U3 fetch de un remoto del repo HTTPS://<permitido>/x: no es SR_GIT_REMOTO_ILEGIBLE_FMT (ROJA)
    U4 (guarda) ...y uno HTTPS://<no permitido>/x: la puerta de los hosts
    U5 un remoto con la forma de un remote-helper de git (https::<dir>, ext::<orden>, fd::17): se
       niega como direccion que la tool no toma (SR_GIT_REMOTO_ILEGIBLE_FMT), no como una carpeta
       fuera de las raices (ROJA: GIT-044, por los ':' de la ruta, por suerte)

  V168: el lector leia OTRA cadena que git. Quitaba comillas y blancos alrededor (git recibe la
  direccion tal cual: '"https' es su protocolo y lo niega), pedia una letra al principio de un
  remote-helper (git, url.c is_urlschemechar: una letra o una CIFRA) y plegaba con Unicode. Medido
  con git 2.53 (`git ls-remote`, ssh falso):

    U6 clone de "https://<permitido>/x" (con comillas): la tool lo niega como direccion que no es
       de red (ROJA contra b48699c: pasaba y git contestaba "protocol '"https' is not supported")
    U7 (guarda) clone de " https://<permitido>/x" y de "https://<permitido>/x \t" (blancos
       alrededor, una direccion pegada): clone se los quita (UrlDeClone) y git recibe la que se
       juzgo, asi que lo intenta git; la puerta de los hosts juzga ESA, no la del message (con los
       lectores sin recortar, el salto de detras la hacia ilegible)
    U8 un remoto 1x::foo (git lo lleva a git-remote-1x): direccion que la tool no toma, no una
       carpeta fuera de las raices (ROJA: GIT-044)
    U9 un remoto "https://<permitido>/x" (con comillas): direccion que la tool no toma (ROJA: pasaba)
    U11 un remoto " https://<permitido>/x" (un blanco delante, guardado asi en el repo): igual -
       la direccion se juzga como git la da (remote get-url), no recortada (ROJA: pasaba)
    U10 (guardas) 192.0.2.9:x://<permitido>/y - git: protocol '192.0.2.9:x', su connect.c corta en
       el PRIMER '://' - se niega en clone y en un remoto; y g\u0130t:// y h2:// (git: protocolo que no
       soporta; h2, un remote-helper) son direcciones que la tool no toma

  Permitido: 127.0.0.1 en el puerto 1, que rechaza al instante (no sale nada a la red). No
  permitido: 192.0.2.9 (TEST-NET), que la puerta niega antes de que git lo intente.

  De tests\python\test_url_de_red_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PERMITIDA = 'HTTPS://127.0.0.1:1/x.git';
  AJENA = 'HTTPS://192.0.2.9/x.git';

type
  TUrlDeRed1231 = class(TPrueba)
  strict private
    function RepoConRemoto(const Nombre: string; const Url: string): string;
  public
    procedure Mide; override;
  end;

function TUrlDeRed1231.RepoConRemoto(const Nombre: string; const Url: string): string;
begin
  var R := Jaula + '\' + Nombre;
  CreaCarpeta(R);
  Haz(['git', 'init', '-q', R]);
  Haz(['git', '-C', R, 'remote', 'add', 'origin', Url]);
  Result := R;
end;

procedure TUrlDeRed1231.Mide;
var
  Clave: string;
  Url: string;
begin
  Arranca(['DELPHI_MCP_GIT_REMOTES=127.0.0.1'], 120);
  var R := Llama('delphi_git', ['command', 'clone', 'repo', Jaula + '\c1', 'message', PERMITIDA]);
  // U1, U3 y U7: que LLEGO a git (mc.llego_a_git), no solo que no salieran dos negativas: cualquier otra (jaula, INTERNAL, un
  // timeout) pasaba tambien (revisor de baterias de la 1.27)
  Check('U1 clone de HTTPS://<permitido>: lo intenta git (no lo niega la tool)', not Es(R, SR_GIT_CLONE_URLS_ACCEPTED) and
    not Es(R, SR_GIT_REMOTE_HOST_FMT) and LlegoAGit(R), Copy(R, 1, 400));
  R := Llama('delphi_git', ['command', 'clone', 'repo', Jaula + '\c2', 'message', AJENA]);
  Check('U2 clone de HTTPS://<no permitido>: la puerta de los hosts', Es(R, SR_GIT_REMOTE_HOST_FMT), Copy(R, 1, 400));
  var Rp := RepoConRemoto('r1', PERMITIDA);
  R := Llama('delphi_git', ['command', 'fetch', 'repo', Rp, 'remote', 'origin']);
  Check('U3 fetch de un remoto HTTPS://<permitido>: lo intenta git (no es ilegible)',
    not Es(R, SR_GIT_REMOTO_ILEGIBLE_FMT) and not Es(R, SR_GIT_REMOTE_HOST_FMT) and LlegoAGit(R), Copy(R, 1, 400));
  var Ra := RepoConRemoto('r2', AJENA);
  R := Llama('delphi_git', ['command', 'fetch', 'repo', Ra, 'remote', 'origin']);
  Check('U4 ...y uno HTTPS://<no permitido>: la puerta de los hosts', Es(R, SR_GIT_REMOTE_HOST_FMT), Copy(R, 1, 400));
  var Todos1 := ['https::127.0.0.1:1/x', 'ext::sh -c true', 'fd::17'];
  for var I := 0 to High(Todos1) do
  begin
    Url := Todos1[I];
    var Rh := RepoConRemoto(Format('h%d', [I]), Url);
    R := Llama('delphi_git', ['command', 'fetch', 'repo', Rh, 'remote', 'origin']);
    Check(Format('U5 un remote-helper de git (%s): direccion que la tool no toma, no una carpeta', [Url]),
      Es(R, SR_GIT_REMOTO_ILEGIBLE_FMT) and not Es(R, SR_GIT_REMOTO_FUERA_FMT), Copy(R, 1, 300));
  end;
  // V168: lo que git recibe, tal cual
  R := Llama('delphi_git', ['command', 'clone', 'repo', Jaula + '\U6', 'message', '"https://127.0.0.1:1/x.git"']);
  Check('U6 clone de una direccion con comillas: no es de red como la lee git (la tool la niega)',
    Es(R, SR_GIT_CLONE_URLS_ACCEPTED), Copy(R, 1, 400));
  // U7b con blancos DETRAS y no con un salto: el salto lo niega antes SR_GIT_MESSAGE_LINES (GIT-009, un message de clone no
  // lleva saltos), y U7b pasaba por esa otra negativa sin llegar a los lectores; con llego_a_git se vio (revisor de baterias
  // de la 1.27)
  var Filas2: TArray<TArray<string>> := [
    ['U7a', ' https://127.0.0.1:1/x.git'],
    ['U7b', 'https://127.0.0.1:1/x.git '#9]];
  for var Fila in Filas2 do
  begin
    Clave := Fila[0];
    Url := Fila[1];
    R := Llama('delphi_git', ['command', 'clone', 'repo', Jaula + '\' + Clave, 'message', Url]);
    Check(Format('%s (guarda) clone de ''%s'': lo intenta git con la que se juzgo (ni la puerta ni la tool lo niegan)',
      [Clave, Url.Replace(#9, '\t')]), not Es(R, SR_GIT_CLONE_URLS_ACCEPTED) and not Es(R, SR_GIT_REMOTE_HOST_FMT) and
      not Es(R, SR_GIT_REMOTE_AMBIGUA_FMT) and LlegoAGit(R), Copy(R, 1, 400));
  end;
  var Filas3: TArray<TArray<string>> := [
    ['U8', 'un remote-helper que empieza por cifra (1x::foo)', '1x::foo'],
    ['U9', 'una direccion con comillas', '"https://127.0.0.1:1/x.git"'],
    ['U10a', 'un :// detras de host:ruta (git: protocol 192.0.2.9:x)', '192.0.2.9:x://127.0.0.1:1/x.git'],
    ['U10b', 'un esquema que no es ASCII (g, I con punto, t)', 'gİt://127.0.0.1:1/x.git'],
    ['U10c', 'un esquema con cifra (h2, un remote-helper)', 'h2://127.0.0.1:1/x.git'],
    ['U11', 'un blanco delante', ' https://127.0.0.1:1/x.git']];
  for var Fila in Filas3 do
  begin
    Clave := Fila[0];
    var Que := Fila[1];
    Url := Fila[2];
    var Rv := RepoConRemoto(Clave, Url);
    R := Llama('delphi_git', ['command', 'fetch', 'repo', Rv, 'remote', 'origin']);
    Check(Format('%s un remoto con %s: direccion que la tool no toma', [Clave, Que]), Es(R, SR_GIT_REMOTO_ILEGIBLE_FMT) and
      not Es(R, SR_GIT_REMOTO_FUERA_FMT), Copy(R, 1, 300));
  end;
  R := Llama('delphi_git', ['command', 'clone', 'repo', Jaula + '\U10d', 'message', '192.0.2.9:x://127.0.0.1:1/x.git']);
  Check('U10d (guarda) clone de 192.0.2.9:x://<permitido>: no es de red', Es(R, SR_GIT_CLONE_URLS_ACCEPTED), Copy(R, 1, 400));
end;

initialization
  Apunta('url_de_red_1231', 'direccion de red de git 1.23.1 (V130)', TUrlDeRed1231);

end.
