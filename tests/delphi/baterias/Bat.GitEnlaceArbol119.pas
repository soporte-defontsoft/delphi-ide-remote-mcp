unit Bat.GitEnlaceArbol119;

{ delphi_git con un ENLACE dentro del arbol de trabajo (1.19.0; revision A
  del cierre, 14-oct-2026). CLAUDE.md: "Nothing outside the workspace is ever
  written" y "toda tool que escribe una carpeta, con su bateria de junction a
  una victima de fuera".

  git atraviesa un junction como si fuera una carpeta: add mete lo de detras
  en el indice (LEE fuera de las raices) y switch, merge, pull y stash lo
  reescriben o lo borran (unpack_trees ESCRIBE fuera). La puerta del repo
  mira sus tres carpetas (raiz, .git, comun), no el arbol. Medido contra la
  1.18.3+ (produccion 04141de): add paths=["."] metia victima\v.txt en el
  indice; switch borraba el fichero de detras; merge y pull creaban uno; stash
  push y pop lo reescribian.

  Desde la 1.19.0, antes de toda orden que RECORRE (status, diff, add) o
  REESCRIBE (switch de rama, merge, pull, stash push y pop) el arbol, el
  servidor lo recorre el mismo con el recorredor del guard (.git aparte): un
  enlace cuyo destino real esta sesion no puede leer (las que recorren) o
  escribir (las que reescriben) niega la orden con GIT-076 antes de lanzar
  git y antes de la red. Un enlace a un sitio de las raices se admite, y lo
  de detras se recorre tambien (el enlace detras de un enlace cuenta). Una
  carpeta del arbol que no se deja listar para la orden (GUARD-040). Lo que
  no toca el arbol (log, branch, stash list, restore --staged, switch create)
  sigue funcionando con el enlace ahi.

    E1  fixture: Windows sigue el junction
    E2  status: GIT-076 y no nombra lo de detras
    E3  add paths=["."]: GIT-076, indice limpio, victima intacta
    E4  add paths=["enlace"]: negado, indice limpio
    E5  diff: GIT-076
    E6  switch branch=main con HEAD que tiene el fichero de detras: GIT-076,
        el fichero sigue, HEAD no cambia
    E7  merge branch=conlink desde main: GIT-076, nada nuevo en la victima
    E8  pull remote=origin branch=conlink: GIT-076 antes de la red (sin
        FETCH_HEAD), nada nuevo en la victima
    E9  stash push con el fichero de detras modificado: GIT-076, no se toca
    E10 stash pop con un cambio aparcado de ese fichero: GIT-076, no se toca
    E11 lo que no toca el arbol corre con el enlace ahi: log, branch, stash
        list, restore --staged, switch create
    E12 un enlace a una carpeta DE LAS RAICES: status, add y switch corren
    E13 un enlace detras de ese enlace, hacia la victima: GIT-076
    E14 una carpeta del repo que no se deja listar: GUARD-040
    E15 la victima, intacta al final

  De tests\python\test_git_enlace_arbol_119.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NOMBRE = 'git-enlace-arbol-119';
  NEGADO_2 = SR_GIT_ENLACE_AJENO_FMT;

type
  TGitEnlaceArbol119 = class(TPrueba)
  strict private
    Enlace: string;
    FetchHead: string;
    Repo_: string;
    V: string;
    VIC: string;
    W: string;
    function G(const A: TArray<string>): TSalida;
    function Foto: TJson;
    procedure Victima(ConW: Boolean);
    procedure Estado(const Rama: string);
    function Tool(const Kw: array of const): string;
    function Negado(const R: string): Boolean;
  public
    procedure Mide; override;
  end;


function TGitEnlaceArbol119.G(const A: TArray<string>): TSalida;
begin
  Result := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@t'] + A, Repo_);
end;

{ Lo que hay en la victima, con su contenido. }
function TGitEnlaceArbol119.Foto: TJson;
begin
  Result := DicDe(Nombres(VIC), function(N: string): string
begin
  Result := HuellaDe(VIC + '\' + N);
end);
end;

{ El dueno de la victima deja v.txt; w.txt solo cuando la rama lo tiene (para que el arbol este limpio). }
procedure TGitEnlaceArbol119.Victima(ConW: Boolean);
begin
  EscribeDos(V, 'fuera');
  if ConW then
    EscribeDos(W, 'de la rama')
  else if Existe(W) then
    Borra(W);
end;

{ HEAD en la rama, arbol limpio, el junction plantado y la victima entera. Las ordenes del arnes van SIN el enlace (lo que escribe git aqui es andamio, no lo medido). }
procedure TGitEnlaceArbol119.Estado(const Rama: string);
begin
  if EsEnlace(Enlace) then
    QuitaCarpeta(Enlace);
  G(['reset', '-q', '--hard']);
  G(['switch', '-q', '-f', Rama]);
  if TDirectory.Exists(Enlace) then
  begin
    // la carpeta real que dejo el checkout
    Borra(Enlace);
  end;
  Junction(Enlace, VIC);
  Victima((Rama = 'conlink'));
  if Existe(FetchHead) then
    Borra(FetchHead);
end;

function TGitEnlaceArbol119.Tool(const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', Repo_], Kw));
end;

function TGitEnlaceArbol119.Negado(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, NEGADO_2);
end;

procedure TGitEnlaceArbol119.Mide;
begin
  // las raices
  var Mine := Base + '\mio';
  // fuera de todo
  var OUT_ := Base + '\fuera';
  VIC := OUT_ + '\victima';
  // el fichero del dueno de la victima: nunca versionado
  V := VIC + '\v.txt';
  // el que la rama conlink versiona como enlace/w.txt
  W := VIC + '\w.txt';
  // una carpeta de las raices, destino legitimo
  var Otra := Mine + '\otra';
  Repo_ := Mine + '\repo';
  var Remoto := Mine + '\remoto.git';
  Enlace := Repo_ + '\enlace';
  var Dentro := Repo_ + '\dentro';
  var Salto := Otra + '\salto';
  FetchHead := Repo_ + '\.git\FETCH_HEAD';
  for var D in [VIC, Otra, Repo_] do
    CreaCarpeta(D);
  EscribeDos(Otra + '\o.txt', 'dentro');
  // el repo: main con a.txt; conlink anade enlace/w.txt (como carpeta real)
  G(['init', '-q', '-b', 'main']);
  EscribeDos(Repo_ + '\a.txt', 'uno');
  G(['add', 'a.txt']);
  G(['commit', '-qm', 'uno']);
  G(['switch', '-q', '-c', 'conlink']);
  CreaCarpeta(Enlace);
  EscribeDos(Enlace + '\w.txt', 'de la rama');
  G(['add', 'enlace/w.txt']);
  G(['commit', '-qm', 'con w.txt']);
  Ejecuta(['git', 'init', '-q', '--bare', '-b', 'main', Remoto]);
  G(['remote', 'add', 'origin', Remoto]);
  G(['push', '-q', 'origin', 'main', 'conlink']);
  Estado('main');
  Check('E1 fixture: Windows sigue el junction', EsEnlace(Enlace) and Iguales(Nombres(Enlace), ['v.txt']),
    Junta(Nombres(Enlace)));
  var Antes := Foto;
  Writeln('== git enlace en el arbol (1.19.0) ==');
  Arranca(['DELPHI_MCP_ROOTS=' + Mine], 180, '', '', NOMBRE);
  try
    // lo que RECORRE: status, diff, add
    var R := Tool(['command', 'status']);
    Check('E2 status: GIT-076 y no nombra lo de detras', Negado(R) and not R.Contains('v.txt'), Copy(R, 1, 400));
    R := Tool(['command', 'add', 'paths', Lista(['.'])]);
    Check('E3 add paths=["."]: GIT-076, indice limpio, victima intacta', Negado(R) and
      not G(['ls-files']).Texto.Contains('enlace') and (Foto.Txt = Antes.Txt), Copy(R, 1, 300) + ' | ' + G(['ls-files']).Texto);
    G(['reset', '-q']);
    R := Tool(['command', 'add', 'paths', Lista(['enlace'])]);
    // SU negativa (GIT-076), como E3: un SYS-015 o cualquier otra puerta tambien dejaban el indice limpio (revisor de
    // baterias, 18-oct-2026)
    Check('E4 add paths=["enlace"]: negado, indice limpio', Negado(R) and not G(['ls-files']).Texto.Contains('enlace'),
      Copy(R, 1, 300) + ' | ' + G(['ls-files']).Texto);
    G(['reset', '-q']);
    R := Tool(['command', 'diff']);
    Check('E5 diff: GIT-076', Negado(R), Copy(R, 1, 300));
    // lo que REESCRIBE: switch, merge, pull, stash push, stash pop
    Estado('conlink');
    var ConW := Foto;
    R := Tool(['command', 'switch', 'branch', 'main']);
    Check('E6 switch branch=main: GIT-076, el fichero de detras sigue y HEAD no cambia', Negado(R) and
      (Foto.Txt = ConW.Txt) and EsEnlace(Enlace) and (G(['branch', '--show-current']).Texto.Trim = 'conlink'),
      Copy(R, 1, 300) + ' | ' + Foto.Txt);
    Estado('main');
    R := Tool(['command', 'merge', 'branch', 'conlink']);
    Check('E7 merge branch=conlink: GIT-076, nada nuevo en la victima', Negado(R) and (Foto.Txt = Antes.Txt) and
      (G(['branch', '--show-current']).Texto.Trim = 'main'), Copy(R, 1, 300) + ' | ' + Foto.Txt);
    Estado('main');
    R := Tool(['command', 'pull', 'remote', 'origin', 'branch', 'conlink']);
    Check('E8 pull remote=origin branch=conlink: GIT-076 antes de la red, nada nuevo en la victima', Negado(R) and
      (Foto.Txt = Antes.Txt) and not Existe(FetchHead), Copy(R, 1, 300) + ' | ' + Foto.Txt);
    Estado('conlink');
    EscribeDos(W, 'cambiado por el dueno');
    var Cambiado := Foto;
    R := Tool(['command', 'stash']);
    Check('E9 stash push con el fichero de detras modificado: GIT-076, no se toca', Negado(R) and
      (Foto.Txt = Cambiado.Txt) and (G(['stash', 'list']).Texto.Trim = ''), Copy(R, 1, 300) + ' | ' + Foto.Txt);
    // un cambio aparcado de ese fichero, hecho por el arnes sin el enlace
    Estado('conlink');
    QuitaCarpeta(Enlace);
    CreaCarpeta(Enlace);
    EscribeDos(Enlace + '\w.txt', 'aparcado');
    G(['stash', '-q']);
    Borra(Enlace);
    Junction(Enlace, VIC);
    Victima(True);
    R := Tool(['command', 'stash', 'action', 'pop']);
    Check('E10 stash pop con un cambio aparcado de ese fichero: GIT-076, no se toca', Negado(R) and (Foto.Txt = ConW.Txt) and
      (G(['stash', 'list']).Texto.Trim <> ''), Copy(R, 1, 300) + ' | ' + Foto.Txt);
    QuitaCarpeta(Enlace);
    G(['stash', 'drop', '-q']);
    // lo que NO toca el arbol corre con el enlace ahi
    Estado('main');
    var Corren: TArray<string> := nil;
    var LosNombreLeido1: TArray<string> := ['log', 'branch', 'stash list', 'restore --staged', 'switch create'];
    var LosCampos1: TArray<TJson> := [Dic(['count', 1]), Dic([]), Dic(['command', 'stash', 'action', 'list']),
      Dic(['command', 'restore', 'paths', Lista(['a.txt'])]), Dic(['command', 'switch', 'branch', 'nueva', 'create', True])];
    for var N1 := 0 to 4 do
    begin
      var NombreLeido := LosNombreLeido1[N1];
      var Campos := LosCampos1[N1];
      R := Llama('delphi_git', Con(Dic(['repo', Repo_, 'command', NombreLeido]), Campos));
      if not R.StartsWith('exit=0') then
        Corren := Corren + [NombreLeido + ': ' + Copy(R, 1, 200)];
    end;
    Check('E11 lo que no toca el arbol corre con el enlace ahi (log, branch, stash list, restore, switch create)',
      (Corren = nil) and (Foto.Txt = Antes.Txt), Junta(Corren));
    // un enlace a una carpeta DE LAS RAICES se admite...
    Estado('main');
    QuitaCarpeta(Enlace);
    Junction(Dentro, Otra);
    var R1 := Tool(['command', 'status']);
    var R2 := Tool(['command', 'add', 'paths', Lista(['.'])]);
    var Indice := G(['ls-files']).Texto;
    G(['reset', '-q']);
    var R3 := Tool(['command', 'switch', 'branch', 'conlink']);
    Check('E12 un enlace a una carpeta de las raices: status, add y switch corren', R1.StartsWith('exit=0') and
      R1.Contains('dentro') and R2.StartsWith('exit=0') and Indice.Contains('dentro/o.txt') and R3.StartsWith('exit=0') and
      (G(['branch', '--show-current']).Texto.Trim = 'conlink'), Copy(R1 + ' | ' + R2 + ' | ' + R3, 1, 600));
    G(['switch', '-q', '-f', 'main']);
    if TDirectory.Exists(Enlace) then
      Borra(Enlace);
    // ...y lo que hay DETRAS se recorre tambien: un enlace alli hacia la victima
    Junction(Salto, VIC);
    R := Tool(['command', 'status']);
    Check('E13 un enlace detras de ese enlace, hacia la victima: GIT-076', Negado(R) and R.Contains('salto') and
      not R.Contains('v.txt'), Copy(R, 1, 400));
    QuitaCarpeta(Salto);
    QuitaCarpeta(Dentro);
    // una carpeta del repo que no se deja listar: no se da por revisada
    var Ciega := Repo_ + '\ciega';
    CreaCarpeta(Ciega);
    Ilegible(Ciega, True);
    try
      R := Tool(['command', 'status']);
    finally
      Ilegible(Ciega, False);
    end;
    Check('E14 una carpeta del repo que no se deja listar: GUARD-040', Rechazado(R) and Es(R, SR_GUARD_CARPETA_ILEGIBLE_FMT),
      Copy(R, 1, 400));
    QuitaCarpeta(Ciega);
    Check('E15 la victima, intacta al final', Foto.Txt = Antes.Txt, Foto.Txt);
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('git_enlace_arbol_119', 'git enlace en el arbol 1.19.0', TGitEnlaceArbol119);

end.
