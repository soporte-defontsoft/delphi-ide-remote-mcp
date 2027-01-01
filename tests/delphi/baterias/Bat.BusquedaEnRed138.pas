unit Bat.BusquedaEnRed138;

{ 1.38: buscar en una unidad de red da lo mismo que en local, en el mismo orden (el paseo por la red va con varios hilos; con y sin ellos lo
  mide LspTests.Busqueda). Necesita DELPHI_MCP_TEST_NETDIR, una carpeta de una unidad de red conectada: alli hace una suya.

    R1 delphi_list, por paginas y con la papelera     R4 delphi_references de una unidad que compilan dos proyectos
    R2 delphi_search, con contexto y con una expresion R5 lo de detras de un enlace que sale de la raiz no se busca
    R3 delphi_projects                                 R6 delphi_delete nombra los dos proyectos que apuntaban a lo borrado

  De tests\python\test_busqueda_en_red_138.py. }

interface

implementation

uses
  Winapi.Windows, System.JSON, System.IOUtils, System.Math, System.RegularExpressions, System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBusquedaEnRed138 = class(TPrueba)
  strict private
    Las: TArray<string>; // la raiz local y la de la red
    procedure Siembra(const ARaiz: string);
    function SinRaiz(const R: string): string;
    function ConRaiz(const AArgs: TJson; const ARaiz: string): TJSONObject;
    function Iguales_(const AQue, ATool: string; const AArgs: array of const; const AHay: string = ''; AMira: TFunc<string, string> = nil):
      TArray<string>;
  public
    procedure Mide; override;
  end;

{ El mismo arbol en esa raiz: doce carpetas de fuentes, y tres proyectos de los que dos usan la unidad comun. }
procedure TBusquedaEnRed138.Siembra(const ARaiz: string);

  procedure Pon_(const ATrozo, ATexto: string);
  begin
    CreaCarpeta(ExtractFileDir(ARaiz + '\' + ATrozo));
    EscribeDos(ARaiz + '\' + ATrozo, ATexto);
  end;

begin
  Pon_('comun\UComun.pas', 'unit UComun;'#10'interface'#10'function Suma(A, B: Integer): Integer;'#10'implementation'#10 +
    'function Suma(A, B: Integer): Integer;'#10'begin'#10'  Result := A + B;'#10'end;'#10'end.'#10);
  for var A := 0 to 3 do
    for var B := 0 to 2 do
      Pon_(Format('mod%0:d\sub%1:d\U%0:d%1:d.pas', [A, B]), Format('unit U%0:d%1:d;'#10'interface'#10'implementation'#10'procedure Hola;'#10 +
        'begin'#10'  // aguja %0:d'#10'end;'#10'end.'#10, [A, B]));
  Pon_('mod1\Win64\Debug\deCompilar.pas', '// aguja escondida'#10);
  for var N in ['Uno', 'Dos', 'Tres'] do
    Llama('delphi_create', ['kind', 'project-console', 'name', N, 'dir', ARaiz + '\apps\' + N], 120);
  for var N in ['Uno', 'Dos'] do
    Pon_(Format('apps\%0:s\%0:s.dpr', [N]), Format('program %s;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  UComun in ''..\..\comun\UComun.pas'';'#10 +
      'begin'#10'  Writeln(Suma(1, 2));'#10'end.'#10, [N]));
end;

{ La respuesta con la raiz de cada uno fuera (como la escribe el servidor), y sin las fechas ni lo que tarda. }
function TBusquedaEnRed138.SinRaiz(const R: string): string;
begin
  Result := R;
  for var Raiz in Las do
    for var Forma in [Raiz, Larga(Raiz)] do
      for var V in [Virtual(Forma).Replace('\', '\\'), Virtual(Forma)] do
        Result := StringReplace(Result, V, '<raiz>', [rfReplaceAll, rfIgnoreCase]);
  Result := TRegEx.Replace(Result, '"(?:modified|size|bytes|durationMs)":\s*(?:"[^"]*"|\d+),?', '');
end;

{ Esos argumentos, con su <raiz>. }
function TBusquedaEnRed138.ConRaiz(const AArgs: TJson; const ARaiz: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(AArgs.Txt.Replace('<raiz>', ARaiz.Replace('\', '\\'))) as TJSONObject;
end;

{ La misma pregunta en las dos, y las dos respuestas. }
function TBusquedaEnRed138.Iguales_(const AQue, ATool: string; const AArgs: array of const; const AHay: string; AMira: TFunc<string,
  string>): TArray<string>;
begin
  var Suyos := Dic(AArgs);
  Result := [Llama(ATool, ConRaiz(Suyos, Las[0]), 300), Llama(ATool, ConRaiz(Suyos, Las[1]), 300)];
  var X := SinRaiz(Result[0]);
  var Y := SinRaiz(Result[1]);
  if Assigned(AMira) then
  begin
    X := AMira(X);
    Y := AMira(Y);
  end;
  var K := 1;
  while (K <= Length(X)) and (K <= Length(Y)) and (X[K] = Y[K]) do
    Inc(K);
  Check(AQue, (X = Y) and not Fallo(Result[0]) and ((AHay = '') or Result[0].Contains(AHay)), Dice(['red: ' + Copy(Y, Max(1, K - 60), 220),
    'local: ' + Copy(X, Max(1, K - 60), 220)]));
end;

procedure TBusquedaEnRed138.Mide;
const
  R_ = '<raiz>';
begin
  var EnRed := CarpetaDeRed('busqueda_en_red_138');
  if EnRed = '' then
    NoMide('sin una unidad de red: sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide');
  Las := [Base + '\raiz', EnRed];
  var Fuera := Base + '\fuera';
  for var D in Las + [Fuera] do
    CreaCarpeta(D);
  Arranca(['DELPHI_MCP_ROOTS=' + string.Join(';', Las)], 300, '', '', 'red-138');
  try
    for var R in Las do
      Siembra(R);
    EscribeCrudo(Fuera + '\Secreta.pas', '// aguja de fuera'#13#10);
    Iguales_('R1 delphi_list: la misma lista en el mismo orden', 'delphi_list', ['root', R_], 'U32.pas');
    Iguales_('R1 ...por paginas', 'delphi_list', ['root', R_, 'maxresults', 5, 'offset', 7]);
    Iguales_('R1 ...cualquier fichero y con la papelera', 'delphi_list', ['root', R_, 'pattern', '*', 'includetrash', True]);
    Iguales_('R2 delphi_search: los mismos aciertos, con contexto', 'delphi_search', ['root', R_, 'query', 'aguja', 'context', 1], 'aguja 3');
    Iguales_('R2 ...con una expresion', 'delphi_search', ['root', R_, 'query', 'aguja\s+[12]', 'regex', True]);
    Iguales_('R3 delphi_projects', 'delphi_projects', ['root', R_], 'Dos.dproj');
    var Dos := Iguales_('R4 delphi_references de una unidad que compilan dos proyectos', 'delphi_references', ['path', R_ +
      '\comun\UComun.pas', 'line', 2, 'character', 10], 'Uno.dpr',
      function(T: string): string
      begin
        // (las raices de otra unidad de disco que no se miran son las del otro)
        var J := TJson.De(T);
        Result := '';
        for var K in J.Textos do
          if not K.StartsWith('skippedRoots') then
            Result := Result + K + '=' + J[K].Txt + #10;
      end);
    Check('R4 ...con el uso de los dos', Dos[0].Contains('Dos.dpr') and Dos[1].Contains('Dos.dpr') and not Dos[1].Contains('Tres.dpr'),
      Copy(Dos[1], 1, 600));
    // en la red Windows no crea una union a un disco local: ahi se dice, y se mide en la local
    Check('R5 fixture: la union que sale de la raiz local', Junction(Las[0] + '\mod2\sale', Fuera));
    if not Junction(Las[1] + '\mod2\sale', Fuera) then
      Writeln('NOTA: R5 no se mide en la red: no se dejo crear la union');
    var A := Llama('delphi_search', ['root', Las[0], 'query', 'aguja de fuera'], 120);
    var B := Llama('delphi_search', ['root', Las[1], 'query', 'aguja de fuera'], 120);
    Check('R5 lo de detras de un enlace que sale de la raiz no se busca', not Fallo(A) and not Fallo(B) and not A.Contains('Secreta') and
      not B.Contains('Secreta'), Dice([Copy(A, 1, 200), Copy(B, 1, 200)]));
    for var R in Las do
      if EsEnlace(R + '\mod2\sale') then
        QuitaCarpeta(R + '\mod2\sale');
    var Bien := True;
    var Dichas := '';
    for var Raiz in Las do
    begin
      var R := Llama('delphi_delete', ['path', Raiz + '\comun'], 300);
      Bien := Bien and R.Contains('Uno.d') and R.Contains('Dos.d') and not Existe(Raiz + '\comun');
      Dichas := Dichas + Copy(R, 1, 500) + ' | ';
    end;
    Check('R6 delphi_delete: borra y nombra los dos proyectos que apuntaban a lo borrado', Bien, Dichas);
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('busqueda_en_red_138', '1.38: buscar en una unidad de red, lo mismo que en local', TBusquedaEnRed138);

end.
