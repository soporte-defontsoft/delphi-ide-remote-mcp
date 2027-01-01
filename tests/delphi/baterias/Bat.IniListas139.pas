unit Bat.IniListas139;

{ Las listas largas del settings.ini (David, 27-dic-2026: "se me esta empezando a hacer dificil leer los proyectos que
  tengo puestos ... uno debajo del otro con un salto de Enter"). Una lista - Roots, ReadOnlyPaths, DbAllowedProjects... -
  sigue en la linea de debajo tras un ';'. El ';' es el que separa, como siempre, y el Enter solo ordena (David: "sin el no.
  Vamos a respetar el punto y coma"): en una linea puede haber una entrada o varias.
  TIniFile lee en un hueco de 2.048 caracteres: una linea mas larga se cortaba CALLADA, y la ultima carpeta quedaba a
  medias o, si el corte caia tras una carpeta, mas ANCHA de lo escrito.

    L1 una linea de mas de 2.047: todas las raices (ROJO con la 1.38: faltaban las ultimas)
    L2 ...y ninguna que no este escrita: la cortada tras una carpeta daba la de encima (ROJO con la 1.38)
    E1 una debajo de otra, con su ';': todas, con espacios, con '=' dentro y con tabuladores (ROJO: solo la primera)
    E2 ...DOS en la misma linea (David: "en una linea algun operador puede poner dos proyectos y tambien es valido"), y con
       Roots= vacio y las carpetas debajo (ROJO)
    E5 la forma en que lo escribio David: sin sangria, dos en una linea y la ultima sin ';', con ReadOnlyPaths detras (ROJO)
    E3 una con ';' o con '#' delante es un comentario: no entra; y una linea en blanco no corta la lista
    P1 la clave de detras de la lista se lee: ReadOnlyPaths, en varias lineas,
      protege la segunda igual que la primera (ROJO: con Roots= vacio, el workspace cerrado)
    C1 la lista ENTERA entre comillas, simples o dobles, como la lee Windows: una candidata de la 1.39 no las quitaba, y
       ReadOnlyPaths='docs' no protegia nada (segundo lector)
    N1 una linea suelta tras una clave que no es una lista: el arranque lo dice, sin ensenar lo que pone, y no entra
    F1 falta un ';' en Roots: lo de debajo NO se lee, como hasta hoy, y el arranque lo dice (ROJO: callaba)
    F2 falta en ReadOnlyPaths: es una proteccion que no se carga, y el workspace se CIERRA (ROJO: entraba y se escribia)
    N2 una lista bien escrita no dice nada

  De tests\python\test_ini_listas_139.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.JSON, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TIniListas139 = class(TPrueba)
  strict private
    Ancha: string;
    J: string;
    Muchas: TArray<string>;
    Solo: string;
    Suelta_2: string;
    Arranque: string;
    Puerto: Integer;
    function Pon_(const Trozos: TArray<string>): string;
    function CortadaTrasLaCarpeta: string;
    procedure Lanza(out ASale1: string; out ASale2: Integer; out ASale3: TServidorHttp; out ASale4: string; const Nombre: string; const IniLeido: string);
    function Entra(const Tok: string): TRespuestaHttp;
    function Raices(const Tok: string): TArray<string>;
    function Mismas(const Tiene: TArray<string>; const Espera: TArray<string>): Boolean;
    function Suelta(const Ws: string; const Clave: string): Boolean;
    function IgualLeido(const A: string; const B: string): Boolean;
  public
    procedure Mide; override;
  end;

function TIniListas139.Pon_(const Trozos: TArray<string>): string;
begin
  var D := J + '\' + string.Join('\', Trozos);
  CreaCarpeta(D);
  Result := D;
end;

{ MUCHAS raices en una linea, rellena para que el caracter 2.047 caiga justo detras de ANCHA. }
function TIniListas139.CortadaTrasLaCarpeta: string;
begin
  var Linea: string := '';
  for var R in Muchas do
  begin
    if Length(Linea) + Length(R) + 1 > 1700 - Length(Ancha) then
      Break;
    Linea := Linea + R + ';';
  end;
  var Falta := ((2047 - Length(Linea)) - Length(Ancha)) - 1;
  var Relleno := J + '\' + StringOfChar('z', (Falta - Length(J)) - 1);
  Linea := Linea + Relleno + ';' + Solo;
  Exige(Copy(Linea, 1, 2047).EndsWith(';' + Ancha) and (Copy(Linea, 2048, 1) = '\'),
    Dice([Length(Linea), Linea.Substring(2030, 30)]));
  Result := Linea;
end;

procedure TIniListas139.Lanza(out ASale1: string; out ASale2: Integer; out ASale3: TServidorHttp; out ASale4: string; const Nombre: string; const IniLeido: string);
var
  P: TServidorHttp;
begin
  var D := Base + '\' + Nombre;
  var Exe_ := CopiaExe(D, []);
  Escribe(D + '\settings.ini', IniLeido);
  Puerto := PuertoLibre;
  var Log := Base + '\' + Nombre + '.log';
  P := ArrancaHttp(Puerto, nil, Exe_, False, Log);
  ASale1 := D;
  ASale2 := Puerto;
  ASale3 := P;
  ASale4 := Log;
end;

{ Lo que contesta al entrar con ese token: su codigo, y su cuerpo. }
function TIniListas139.Entra(const Tok: string): TRespuestaHttp;
begin
  Result := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Puerto]), EnJson(Obj(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize',
    'params', Obj(['protocolVersion', PROTOCOLO, 'capabilities', Obj([]), 'clientInfo', Obj(['name', 'inilistas', 'version',
    '1'])])])), Tok);
end;

{ Las de ese workspace; uno cerrado (la r2, con Roots= vacio y las carpetas debajo) no tiene ninguna. }
function TIniListas139.Raices(const Tok: string): TArray<string>;
begin
  if Entra(Tok).Codigo <> 200 then
    Exit(nil);
  Result := Ordena(Cada(TJson.De(Cliente(Puerto, Tok).Call('delphi_workspace', []))['roots'].Textos, function(R: string): string
begin
  Result := RutaReal(R).TrimRight(['\']).ToLower;
end));
end;

{ Las mismas carpetas, por el disco: la ruta corta de %TEMP% y la larga son la misma. }
function TIniListas139.Mismas(const Tiene: TArray<string>; const Espera: TArray<string>): Boolean;
begin
  Result := (Length(Tiene) = Length(Espera)) and Todos(Espera, function(const E: string): Boolean
begin
  Result := Alguno(Tiene, function(const T: string): Boolean
begin
  Result := IgualLeido(T, E);
end);
end);
end;

function TIniListas139.Suelta(const Ws: string; const Clave: string): Boolean;
begin
  Result := False;
  for var M in TRegEx.Matches(Arranque, Suelta_2) do
    Result := Result or ((M.Groups[1].Value + ']').Contains(Ws) and (M.Groups[2].Value = Clave));
end;

function TIniListas139.IgualLeido(const A: string; const B: string): Boolean;
begin
  Result := Existe(A) and Existe(B) and MismaCarpeta(A, B);
end;

procedure TIniListas139.Mide;
var
  D: string;
begin
  J := Base + '\jail';
  Muchas := CadaNumero(0, 39, function(I: Integer): string
begin
  Result := Pon_([Format('Proyecto con un nombre largo numero %.3d', [I])]);
end);
  Ancha := Pon_(['Ancha']);
  Solo := Pon_(['Ancha', 'SoloEsta']);
  var UNO := Pon_(['Uno']);
  var DOS := Pon_(['Dos con espacios']);
  var Igual := Pon_(['con=igual']);
  var TAB := Pon_(['Tab']);
  var Fuera := Pon_(['Comentada']);
  var INI := string.Join(#13#10, ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.Larga]', 'Token=t-larga', 'Roots=' +
    string.Join(';', Muchas), '', '[Workspace.Corte]', 'Token=t-corte', 'Roots=' + CortadaTrasLaCarpeta, '',
    '[Workspace.Enter]', 'Token=t-enter', 'Roots=' + UNO + ';', '      ' + DOS + ';', '      ; ' + Fuera + ';', '  # ' +
    Fuera + ';', '', #9 + TAB + ' ; ', '      ' + Igual, 'AllowTests=0', '', '[Workspace.Puntos]', 'Token=t-puntos', 'Roots=',
    Format('  %s;%s;', [UNO, DOS]), Format('  %s;', [Igual]), Format('  %s', [TAB]),
    Format('ReadOnlyPaths=%s;', [UNO + '\docs']), '   ' + DOS + '\docs', 'LibraryZone=0', '', '[Workspace.Pegada]',
    'Token=t-pegada', Format('Roots=%s;', [UNO]), Format('%s;%s;', [DOS, Igual]), Format('%s', [TAB]),
    'ReadOnlyPaths=docs;otra', '', '[Workspace.Comillas]', 'Token=t-comillas', Format('Roots="%s;%s"', [UNO, DOS]),
    'ReadOnlyPaths=''docs;otra''', '', '[Workspace.Suelta]', 'Token=t-suelta', '   ' + Fuera, 'Roots=' + UNO, '',
    '[Workspace.Falta]', 'Token=t-falta', 'Roots=' + UNO, '      ' + DOS + ';', '      ' + TAB, '',
    '[Workspace.FaltaProteccion]', 'Token=t-faltap', Format('Roots=%s;%s', [UNO, DOS]), 'ReadOnlyPaths=' + UNO + '\docs',
    '   ' + DOS + '\docs', '']);
  for D in [UNO, DOS] do
    Pon_([ExtractFileName(D), 'docs']);
  var Puerto_2: Integer;
  var Proc: TServidorHttp;
  var LOG_2: string;
  Lanza(D, Puerto_2, Proc, LOG_2, 'srv', INI);
  var R := Raices('t-larga');
  Check(Format('L1 una linea de %d caracteres: las %d raices (ROJO con la 1.38)',
    [Length(string.Join(';', Muchas)), Length(Muchas)]), Mismas(R, Muchas),
    Dice([Length(R), Junta(Copy(R, Length(R) - 2, 2))]));
  R := Raices('t-corte');
  Check('L2 ...y ninguna mas ancha que lo escrito (ROJO con la 1.38: la carpeta de encima)',
    Alguno(R, function(const XLeido: string): Boolean
begin
  Result := Existe(XLeido) and MismaCarpeta(XLeido, Solo);
end) and not Alguno(R, function(const XLeido: string): Boolean
begin
  Result := Existe(XLeido) and MismaCarpeta(XLeido, Ancha);
end), Junta(Copy(R, Length(R) - 2, 2)));
  R := Raices('t-enter');
  Check('E1 una debajo de otra, con su punto y coma: todas (ROJO: solo la primera)', Mismas(R, [UNO, DOS, TAB, Igual]),
    Junta(R));
  Check('E3 la del ; delante no entra, y la linea en blanco no corta', not Alguno(R, function(const XLeido: string): Boolean
begin
  Result := XLeido.Contains('comentada');
end) and Alguno(R, function(const XLeido: string): Boolean
begin
  Result := XLeido.EndsWith('tab');
end), Junta(R));
  R := Raices('t-puntos');
  var Puntos := Cliente(Puerto, 't-puntos');
  Check('E2 dos en una linea, y con Roots= vacio y las carpetas debajo (ROJO)', Mismas(R, [UNO, DOS, Igual, TAB]), Junta(R));
  R := Raices('t-pegada');
  Check('E5 sin sangria, dos en una linea y la ultima sin punto y coma (ROJO)', Mismas(R, [UNO, DOS, Igual, TAB]), Junta(R));
  var Escrito: TArray<string> := nil;
  var Filas1: TArray<TArray<string>> := [
    ['uno', UNO + '\docs'],
    ['dos', DOS + '\docs'],
    ['fuera', TAB]];
  for var Fila in Filas1 do
  begin
    var N := Fila[0];
    var C := Fila[1];
    Puntos.Call('delphi_textedit', ['path', C + '\x.txt', 'create', True, 'content', 'x']);
    if Existe(C + '\x.txt') then
      Escrito := Escrito + [N];
  end;
  Check('P1 ReadOnlyPaths en varias lineas protege las dos (ROJO: workspace cerrado)',
    Iguales(Escrito, ['fuera']), Junta(Escrito));
  R := Raices('t-comillas');
  var Comillas := Cliente(Puerto, 't-comillas');
  Comillas.Call('delphi_textedit', ['path', UNO + '\docs\c.txt', 'create', True, 'content', 'x']);
  Comillas.Call('delphi_textedit', ['path', UNO + '\c.txt', 'create', True, 'content', 'x']);
  Check('C1 la lista entera entre comillas: las raices, y docs protegida', Mismas(R, [UNO, DOS]) and
    not Existe(UNO + '\docs\c.txt') and Existe(UNO + '\c.txt'), Junta(R));
  R := Raices('t-suelta');
  Check('N1 una linea suelta tras Token= no entra en las raices', Mismas(R, [UNO]), Junta(R));
  R := Raices('t-falta');
  Check('F1 sin el punto y coma, lo de debajo no se lee', Mismas(R, [UNO]), Junta(R));
  var FaltaP := Entra('t-faltap');
  Check('F2 una proteccion a la que le falta el punto y coma: el workspace, cerrado (ROJO: entraba)', (FaltaP.Codigo = 403) and
    Es(FaltaP.Cuerpo, SR_SYS_WORKSPACE_CERRADO_FMT), Dice([FaltaP.Codigo, Copy(FaltaP.Cuerpo, 1, 200)]));
  Arranque := TextoUtf8(LOG_2);
  Suelta_2 := PatronDeFormato(SL_GUARD_LINEA_SUELTA_FMT);
  Check('N1 ...y el arranque lo dice, sin ensenar lo que pone (ROJO: callaba)',
    Suelta('Workspace.Suelta', 'Token') and not Arranque.Contains('Comentada'), Cola(Arranque, 900));
  Check('F1 F2 ...y dice en que clave falta (ROJO: callaba)', Suelta('Workspace.Falta]', 'Roots') and
    Suelta('Workspace.FaltaProteccion', 'ReadOnlyPaths'), Cola(Arranque, 900));
  Check('N2 las listas bien escritas no dicen nada (y las otras si)', TRegEx.Match(Arranque, Suelta_2).Success and
    not Alguno(Lineas(Arranque), function(const L: string): Boolean
begin
  Result := L.Contains('WARNING') and TraeAlguna(L, ['Workspace.Enter', 'Workspace.Puntos', 'Workspace.Pegada']);
end), Cola(Arranque, 900));
end;

initialization
  Apunta('ini_listas_139', 'listas del settings.ini (1.39)', TIniListas139);

end.
