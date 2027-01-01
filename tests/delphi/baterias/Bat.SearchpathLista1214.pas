unit Bat.SearchpathLista1214;

{ add-searchpath / remove-searchpath con VARIAS carpetas en una llamada (paths, una
  LISTA como la de delphi_git; 1.21.4). Medido el 21-oct-2026: la copia de un proyecto
  real de veinte anos pedia 19 llamadas de add-searchpath platform=Win64, una por carpeta
  de un componente. Cada carpeta se juzga antes de tocar nada (todo o nada), las que ya
  estaban se dicen, UNA escritura del .dproj; con una sola, el contrato de siempre
  (CFG-019..022).

    L1  paths=[A,B,C]: ADDED 3 (CFG-128), las tres delante en DCC_UnitSearchPath del
        grupo base, UN elemento
    L2  paths=[B,D]: ADDED 1 y "Already in it: B"
    L3  paths=[E (no existe), F]: CFG-018 + CFG-127 (todo o nada), .dproj byte a byte
    L4  path=G + paths=[H]: las dos, ADDED 2
    L5  paths="no es lista": CFG-126, nada hecho
    L6  remove-searchpath paths=[A,D,Z]: REMOVED 2 (CFG-129) y "Not in it: Z"; A y D fuera
    L7  remove-searchpath paths=[B] (una): CFG-021, el contrato de siempre
    L8  add-searchpath path=A (una): CFG-019, el contrato de siempre
    L9  platform=Win64 paths=[A,B]: en el grupo Win64, y view section=searchpaths las lista
    L10 paths con una carpeta FUERA de las raices: la jaula la niega (GUARD-002), .dproj
        byte a byte
    L11 (1.30.0) la MISMA carpeta escrita con las barras dobles: add dice que ya estaba (sin
        repetirla) y remove la quita (MismaRutaEscrita). Hermes, completo de la 1.30.0: CFG-022
        con la carpeta que si estaba; add la habria anadido dos veces

  15 de los 19 checks son ROJOS contra 1.21.3 (pasar su exe como argumento): "paths" era un
  parametro desconocido (SYS-015); solo pasan la fixture, los dos "byte a byte" y L8 con path.

  De tests\python\test_searchpath_lista_1214.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSearchpathLista1214 = class(TPrueba)
  strict private
    function LeeUno(const P: string): string;
    function BytesDe(const P: string): string;
    function PathsDelGrupo(const Xml: string; const Condicion: string): TArray<string>;
    function BasePaths(const Xml: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TSearchpathLista1214.LeeUno(const P: string): string;
begin
  Exit(TextoUtf8(P));
end;

function TSearchpathLista1214.BytesDe(const P: string): string;
begin
  Exit(Crudo(P));
end;

{ Los DCC_UnitSearchPath del PropertyGroup con esa condicion ('$(Base)' o '$(Base_Win64)'). }
function TSearchpathLista1214.PathsDelGrupo(const Xml: string; const Condicion: string): TArray<string>;
begin
  var M := TRegEx.Match(Xml, Format('<PropertyGroup Condition=\"''%s''!=''''\">(.*?)</PropertyGroup>',
    [TRegEx.Escape(Condicion)]), [roSingleLine]);
  var G: string;
  if M.Success then
    G := M.Groups[1].Value
  else
    G := '';
  Result := Todas(G, '<DCC_UnitSearchPath>([^<]*)</DCC_UnitSearchPath>');
end;

function TSearchpathLista1214.BasePaths(const Xml: string): TArray<string>;
begin
  Result := PathsDelGrupo(Xml, '$(Base)');
end;

procedure TSearchpathLista1214.Mide;
begin
  // hermana de BASE, fuera de la raiz
  var Fuera := ExtractFileDir(Base) + '\fuera-searchpath-lista';
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  try
    var Dir := Base + '\p';
    var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
    Check('fixture creada', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    var Dproj := Dir + '\Fixture.dproj';
    for var D in 'ABCDFGH' do
      CreaCarpeta(Dir + '\' + 'Lib' + D);
    // LibE no existe
    var A := 'LibA';
  var B := 'LibB';
  var C := 'LibC';
  var D := 'LibD';
  var E := 'LibE';
  var F := 'LibF';
  var G := 'LibG';
  var H := 'LibH';
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'paths', Lista([A, B, C])]);
    var Sp := BasePaths(LeeUno(Dproj));
    Check('L1 paths=[A,B,C]: ADDED 3 (CFG-128)', not Fallo(R) and Es(R, SN_CONFIG_PATHS_ADDED_FMT) and R.Contains('ADDED 3'),
      Copy(R, 1, 300));
    Check('L1 ...las tres delante en UN DCC_UnitSearchPath del grupo base',
      Iguales(Sp, [Format('%s;%s;%s;$(DCC_UnitSearchPath)', [A, B, C])]), Junta(Sp));
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'paths', Lista([B, D])]);
    Sp := BasePaths(LeeUno(Dproj));
    Check('L2 paths=[B,D]: ADDED 1 y "Already in it: B"', Es(R, SN_CONFIG_PATHS_ADDED_FMT) and R.Contains('ADDED 1') and
      R.Contains('Already in it') and (R.Split(['Already in it'])[High(R.Split(['Already in it']))]).Contains(B),
      Copy(R, 1, 300));
    Check('L2 ...D delante, B sin repetir', Iguales(Sp, [Format('%s;%s;%s;%s;$(DCC_UnitSearchPath)', [D, A, B, C])]),
      Junta(Sp));
    var Antes := BytesDe(Dproj);
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'paths', Lista([E, F])]);
    Check('L3 paths=[E (no existe), F]: CFG-018 y CFG-127 (todo o nada)', Rechazado(R) and
      Es(R, SR_CONFIG_PATH_MISSING_FMT) and Es(R, SN_CONFIG_PATHS_NADA_FMT), Copy(R, 1, 300));
    Check('L3 ...el .dproj byte a byte', BytesDe(Dproj) = Antes);
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'path', G, 'paths', Lista([H])]);
    Sp := BasePaths(LeeUno(Dproj));
    Check('L4 path=G + paths=[H]: ADDED 2', Es(R, SN_CONFIG_PATHS_ADDED_FMT) and R.Contains('ADDED 2'), Copy(R, 1, 300));
    Check('L4 ...G y H delante', Iguales(Sp, [Format('%s;%s;%s;%s;%s;%s;$(DCC_UnitSearchPath)', [G, H, D, A, B, C])]),
      Junta(Sp));
    Antes := BytesDe(Dproj);
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'paths', 'no es lista']);
    Check('L5 paths="no es lista": CFG-126, nada hecho', Rechazado(R) and Es(R, SR_CONFIG_PATHS_NO_ES_LISTA) and
      (BytesDe(Dproj) = Antes), Copy(R, 1, 300));
    R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-searchpath', 'paths', Lista([A, D, 'LibZ'])]);
    Sp := BasePaths(LeeUno(Dproj));
    Check('L6 remove-searchpath paths=[A,D,Z]: REMOVED 2 (CFG-129) y "Not in it: LibZ"', not Fallo(R) and
      Es(R, SN_CONFIG_PATHS_REMOVED_FMT) and R.Contains('REMOVED 2') and R.Contains('Not in it') and
      (R.Split(['Not in it'])[High(R.Split(['Not in it']))]).Contains('LibZ'), Copy(R, 1, 300));
    Check('L6 ...A y D fuera, el resto como estaba',
      Iguales(Sp, [Format('%s;%s;%s;%s;$(DCC_UnitSearchPath)', [G, H, B, C])]), Junta(Sp));
    R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-searchpath', 'paths', Lista([B])]);
    Check('L7 remove-searchpath paths=[B] (una): CFG-021, el contrato de siempre', Es(R, SN_CONFIG_PATH_REMOVED_FMT) and
      R.Contains(B), Copy(R, 1, 300));
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'path', A]);
    Check('L8 add-searchpath path=A (una): CFG-019, el contrato de siempre', Es(R, SN_CONFIG_PATH_ADDED_FMT) and R.Contains(A),
      Copy(R, 1, 300));
    Check('L8 ...delante de lo que habia', Iguales(BasePaths(LeeUno(Dproj)),
      [Format('%s;%s;%s;%s;$(DCC_UnitSearchPath)', [A, G, H, C])]), Junta(BasePaths(LeeUno(Dproj))));
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'platform', 'Win64', 'paths', Lista([A, B])]);
    var Sp64 := PathsDelGrupo(LeeUno(Dproj), '$(Base_Win64)');
    Check('L9 platform=Win64 paths=[A,B]: ADDED 2 en el grupo Win64', Es(R, SN_CONFIG_PATHS_ADDED_FMT) and
      R.Contains('ADDED 2') and Iguales(Sp64, [Format('%s;%s;$(DCC_UnitSearchPath)', [A, B])]),
      Dice([Copy(R, 1, 200), Junta(Sp64)]));
    R := Llama('delphi_config', ['project', Dproj, 'command', 'view', 'section', 'searchpaths']);
    Check('L9 ...view section=searchpaths las lista en Win64', R.Contains(A) and R.Contains(B) and R.Contains('Win64'),
      Copy(R, 1, 400));
    Antes := BytesDe(Dproj);
    CreaCarpeta(Fuera);
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'paths', Lista([C, Fuera])]);
    Check('L10 paths con una carpeta FUERA de las raices: la jaula la niega (GUARD-002)', Rechazado(R) and Es(R, SR_JAIL_FMT),
      Copy(R, 1, 300));
    Check('L10 ...el .dproj byte a byte', BytesDe(Dproj) = Antes);
    // L11: absoluta, una vez con una barra y otra con dos. LARGA (mc.larga): con un nombre 8.3 en la ruta (el %TEMP% de la
    // bateria) la puerta la canoniza y junta las barras de paso, y L11 pasaba tambien con el exe sin el arreglo (medido el
    // 29-nov-2026 con una sonda)
    var AbsC := Larga(Dir + '\' + C);
    var DobleC := AbsC.Replace('\', '\\');
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'path', AbsC]);
    Check('L11 add-searchpath de una ABSOLUTA: CFG-019', Es(R, SN_CONFIG_PATH_ADDED_FMT), Copy(R, 1, 300));
    Antes := BytesDe(Dproj);
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'path', DobleC]);
    Check('L11 ...la misma con las barras dobles: ya estaba (CFG-020), sin repetirla', Es(R, SN_CONFIG_PATH_PRESENT_FMT) and
      (BytesDe(Dproj) = Antes), Copy(R, 1, 300));
    R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-searchpath', 'path', DobleC]);
    Check('L11 ...y remove con las barras dobles la quita (CFG-021). ROJO contra el exe de las 12:28',
      Es(R, SN_CONFIG_PATH_REMOVED_FMT) and not LeeUno(Dproj).ToLower.Contains(AbsC.ToLower), Copy(R, 1, 300));
  finally
    Cierra(Srv);
    Borra(Fuera);
  end;
end;

initialization
  Apunta('searchpath_lista_1214', 'searchpath lista 1214', TSearchpathLista1214);

end.
