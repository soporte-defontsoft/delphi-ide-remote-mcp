unit Bat.EnlaceIlegible1230;

{ Un enlace que el servidor no puede seguir se juzga CERRADO (V4 de la 1.23).

  Fixture: una junction J dentro de la jaula (jail\D\J -> fuera\T) y unas ACE
  deny para el usuario que corre la bateria (el del servidor): D sin listar ni leer
  atributos, J sin leer atributos. Asi CreateFile(J, acceso 0) falla (medido: err
  5) y RealPath no sabe adonde lleva J; Windows, en cambio, SI la atraviesa (lee y
  escribe en T). RealPath se quedaba con la forma TEXTUAL, dentro de la jaula:
  ninguna negativa, y solo un fallo de ForceDirectories/FileExists de la RTL
  impedia escribir o leer fuera (medido contra r1222ah: SYS-009, SYS-006,
  MOVE-012/011 INTERNAL).

    E1 (V4) crear un fichero a traves de J: GUARD-001, la jaula (ROJO hasta la 1.23)
    E2 (V4) leer un fichero de T a traves de J: GUARD-001 (ROJO hasta la 1.23)
    E3 (V4) move, copy y upload hacia J: GUARD-001 los tres (ROJO hasta la 1.23);
       en ningun caso aparece ni cambia nada en T
    E4 (guarda) una carpeta NORMAL que no se puede abrir (sin enlace): crear, leer y
       editar dentro funcionan como siempre (su texto es su ruta real)
    E5 (guarda) la misma junction sin ACE: GUARD-001, un enlace que sale

  Variante atributos ilegibles (E6-E9): una junction denegada cuya carpeta tampoco
  se puede listar hace fallar GetFileAttributes (err 5) y no se sabe si es un
  enlace; Windows la atraviesa igual. En %TEMP% no pasa (ACE de capacidad
  heredadas), asi que se mide en otro disco fijo (EnOtraUnidad).

    E6 crear a traves de la junction: GUARD-001 (ROJO contra r1222al)
    E7 leer a traves de ella: GUARD-001, sin el contenido de fuera (ROJO contra r1222al)
    E8 move, copy y upload hacia ella: GUARD-001 los tres, nada fuera
    E9 (guarda) carpeta NORMAL denegada de padre listable: crear y leer como siempre

  Las ACE se quitan en el finally, antes de borrar.

  De tests\python\test_enlace_ilegible_1230.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEnlaceIlegible1230 = class(TPrueba)
  strict private
    Quien: string;
    Puestas: TArray<TArray<string>>; // las ACE puestas: la carpeta, y '/L' si es del enlace y no de su destino
    procedure Niega(const ARuta: string; ADelEnlace: Boolean = False);
    procedure Devuelve;
    function Tres(const AJaula, AEnlace: string): TArray<string>;
    procedure AtributosIlegibles;
  public
    procedure Mide; override;
  end;

function LaJaula(const R: string): Boolean;
begin
  Result := Es(R, SR_JAIL_LINK_FMT) and not R.Contains('INTERNAL');
end;

{ Lo que hay en esa carpeta: cada fichero y su contenido. }
function Foto(const ACarpeta: string): string;
begin
  Result := '';
  for var N in Nombres(ACarpeta) do
    Result := Result + N + '=' + Crudo(ACarpeta + '\' + N) + #0;
end;

{ Ni los atributos del tramo se dejan leer (ACCESS_DENIED). En %TEMP% las ACE heredadas de capacidad los dejan leer: ahi no se planta. }
function AtributosNegados(const ARuta: string): Boolean;
begin
  Result := (GetFileAttributes(PChar(ARuta)) = INVALID_FILE_ATTRIBUTES) and (GetLastError = ERROR_ACCESS_DENIED);
end;

{ Quien corre la bateria no puede listarla ni leer sus atributos, hasta Devuelve. }
procedure TEnlaceIlegible1230.Niega(const ARuta: string; ADelEnlace: Boolean);
begin
  var Suya: TArray<string> := [ARuta];
  if ADelEnlace then
    Suya := Suya + ['/L'];
  Exige(Ejecuta(['icacls'] + Suya + ['/deny', Quien + ':(RD,RA,REA)']).Codigo = 0, 'icacls no niega ' + ARuta);
  Puestas := [Suya] + Puestas;
end;

procedure TEnlaceIlegible1230.Devuelve;
begin
  for var P in Puestas do
    Ejecuta(['icacls'] + P + ['/remove:d', Quien]);
  Puestas := nil;
end;

{ move, copy y upload hacia ese enlace. }
function TEnlaceIlegible1230.Tres(const AJaula, AEnlace: string): TArray<string>;
begin
  Result := [Llama('delphi_move', ['path', AJaula + '\m.txt', 'dest', AEnlace + '\m.txt']),
    Llama('delphi_move', ['path', AJaula + '\c.txt', 'dest', AEnlace + '\c.txt', 'copy', True]),
    Llama('delphi_upload', ['path', AEnlace + '\u.txt', 'chunkbase64', EnBase64('u'#10)])];
end;

{ GetFileAttributes del tramo FALLA y no se sabe si es un enlace. En %TEMP% no se planta: se mide en otro disco fijo, creando SOLO lo suyo y
  quitandolo por su nombre al acabar. El exe del servidor se queda en la carpeta de la bateria. }
procedure TEnlaceIlegible1230.AtributosIlegibles;
begin
  var Ab := EnOtraUnidad('enlace_ilegible_1230');
  if Ab = '' then
  begin
    Writeln('NOTA: no se mide la variante atributos ilegibles: hace falta otro disco fijo, donde GetFileAttributes de una junction denegada ' +
      'falle con ACCESS_DENIED');
    Exit;
  end;
  var AJail := Ab + '\jail';
  var Ad := AJail + '\D';       // carpeta no listable (deny)
  var Aj := Ad + '\J';          // junction dentro -> fuera de la raiz
  var Ad2 := AJail + '\D2';     // carpeta NORMAL denegada, padre listable
  var At := Ab + '\fuera\T';
  try
    for var D in [Ad, Ad2, At] do
      CreaCarpeta(D);
    EscribeCrudo(At + '\secreto.txt', 'SECRETO-DE-FUERA');
    EscribeCrudo(Ad2 + '\existe.txt', 'hola');
    EscribeCrudo(AJail + '\m.txt', 'x');
    EscribeCrudo(AJail + '\c.txt', 'x');
    Exige(Junction(Aj, At), 'sin junction en ' + Ab);
    Niega(Ad);
    Niega(Aj, True);
    Niega(Ad2);
    if not AtributosNegados(Aj) then
      Writeln(Format('NOTA: en %s la junction denegada no hace fallar GetFileAttributes (ACE de capacidad heredadas): la variante no se mide ' +
        'alli', [Ab]))
    else
    begin
      Arranca(['DELPHI_MCP_ROOTS=' + AJail], 300, '', '', 'test-enlace-ilegible-acl');
      var Antes := Foto(At);
      var R := Llama('delphi_textedit', ['path', Aj + '\nuevo.txt', 'create', True, 'content', 'v4']);
      Check('E6 (atributos ilegibles) crear a traves de la junction: GUARD-001, la jaula', LaJaula(R), Copy(R, 1, 300));
      R := Llama('delphi_read', ['path', Aj + '\secreto.txt']);
      Check('E7 (atributos ilegibles) leer a traves de ella: GUARD-001, sin el contenido de fuera', LaJaula(R) and
        not R.Contains('SECRETO-DE-FUERA'), Copy(R, 1, 300));
      var A3 := Tres(AJail, Aj);
      Check('E8 (atributos ilegibles) move, copy y upload hacia ella: GUARD-001 los tres, nada fuera', Todos(A3, LaJaula) and
        (Foto(At) = Antes), Junta(A3));
      var A4: TArray<string> := [Llama('delphi_textedit', ['path', Ad2 + '\nuevo.txt', 'create', True, 'content', 'n']),
        Llama('delphi_read', ['path', Ad2 + '\existe.txt'])];
      // sin fallo, no solo sin negativa (revisor de baterias de la 1.27)
      Check('E9 (guarda) carpeta NORMAL denegada de padre listable: crear y leer como siempre', not Fallo(A4[0]) and not Fallo(A4[1]) and
        A4[1].Contains('1|hola'), Junta(A4));
      Cierra(Srv);
    end;
  finally
    Cierra(Srv);
    Devuelve;
    // lo suyo, por su nombre. Lo que no conozca se queda, y se dice
    if EsEnlace(Aj) then
      QuitaCarpeta(Aj);
    for var F in [At + '\secreto.txt', Ad2 + '\existe.txt', Ad2 + '\nuevo.txt', AJail + '\m.txt', AJail + '\c.txt'] do
      DeleteFile(PChar(F));
    try
      for var D in [At, Ab + '\fuera', Ad, Ad2, AJail, Ab] do
        if TDirectory.Exists(D) then
          QuitaCarpeta(D);
    except
      on E: Exception do
        Writeln('NOTA: ' + Ab + ' no ha quedado vacia, y la bateria solo quita lo suyo: ' + E.Message);
    end;
  end;
end;

procedure TEnlaceIlegible1230.Mide;
begin
  Quien := GetEnvironmentVariable('USERDOMAIN') + '\' + GetEnvironmentVariable('USERNAME');
  var D := Jaula + '\D';
  var D2 := Jaula + '\D2';
  var T := Base + '\fuera\T';
  var J := D + '\J';
  var J2 := Jaula + '\J2';
  for var C in [D, D2, T] do
    CreaCarpeta(C);
  EscribeDos(T + '\secreto.txt', 'SECRETO-DE-FUERA'#10);
  EscribeDos(D2 + '\existe.txt', 'hola'#10);
  EscribeDos(Jaula + '\m.txt', 'x'#10);
  EscribeDos(Jaula + '\c.txt', 'x'#10);
  Exige(Junction(J, T) and Junction(J2, T), 'sin junctions');
  var Planta: Boolean;
  try
    Niega(D);
    Niega(J, True);
    Niega(D2);
    Arranca([], 300, '', '', 'test-enlace-ilegible');
    var Antes := Foto(T);
    Planta := AtributosNegados(J);
    var R := Llama('delphi_textedit', ['path', J + '\nuevo.txt', 'create', True, 'content', 'v4'#10]);
    Check('E1 crear a traves de un enlace que no se puede seguir: la jaula lo niega (GUARD-001)', LaJaula(R), Copy(R, 1, 300));
    R := Llama('delphi_read', ['path', J + '\secreto.txt']);
    Check('E2 leer a traves de el: la jaula lo niega (GUARD-001), sin el contenido de fuera', LaJaula(R) and
      not R.Contains('SECRETO-DE-FUERA'), Copy(R, 1, 300));
    var R3 := Tres(Jaula, J);
    Check('E3 move, copy y upload hacia el: GUARD-001 los tres, y nada aparece ni cambia fuera', Todos(R3, LaJaula) and (Foto(T) = Antes),
      Junta(R3));
    var R4: TArray<string> := [Llama('delphi_textedit', ['path', D2 + '\nuevo.txt', 'create', True, 'content', 'n'#10]),
      Llama('delphi_read', ['path', D2 + '\existe.txt']), Llama('delphi_textedit', ['path', D2 + '\existe.txt', 'old', 'hola', 'new', 'adios'])];
    // como siempre = sin fallo: not rechazado dejaba pasar un INTERNAL (revisor de baterias de la 1.27)
    Check('E4 (guarda) una carpeta normal que no se puede abrir: crear, leer y editar como siempre', not Alguno(R4, function(const S: string):
      Boolean
      begin
        Result := Fallo(S);
      end) and R4[1].Contains('1|hola'), Junta(R4));
    R := Llama('delphi_textedit', ['path', J2 + '\nuevo.txt', 'create', True, 'content', 'v4'#10]);
    Check('E5 (guarda) la misma junction sin ACE: GUARD-001, un enlace que sale', LaJaula(R) and (Foto(T) = Antes), Copy(R, 1, 300));
  finally
    Cierra(Srv);
    Devuelve;
    for var E in [J, J2] do
      if EsEnlace(E) then
        QuitaCarpeta(E); // la junction, nunca su destino
  end;
  Check('E4b (guarda) lo de la carpeta normal quedo escrito', TFile.Exists(D2 + '\nuevo.txt') and (Texto(D2 + '\existe.txt').Trim = 'adios'));
  if not Planta then
    Writeln('NOTA: en %TEMP% GetFileAttributes de la junction denegada NO falla (ACE heredadas de capacidad): la variante "atributos ' +
      'ilegibles" no se planta aqui; se mide en otro disco fijo');
  AtributosIlegibles;
end;

initialization
  Apunta('enlace_ilegible_1230', 'un enlace que no se puede seguir se juzga cerrado, V4 de la 1.23', TEnlaceIlegible1230);

end.
