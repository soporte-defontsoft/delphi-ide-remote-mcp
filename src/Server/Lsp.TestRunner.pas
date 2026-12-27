unit Lsp.TestRunner;

// delphi_test: the difference between "it compiles" and "it works".
//
// Measured 2026-08-25, twice and independently: an agent working only through
// the MCP can write code, compile it and never find out whether it does what
// it should. `delphi_build` answers "0 errors"; nothing answers "17 passed, 1
// failed". The sandbox even had a console test runner sitting there that
// nobody could execute. That is the wall this unit removes.
//
// What counts as a test project (discovery, in this order):
// - a .dpr whose uses clause mentions DUnitX (the framework), or
// - a .dpr marked {$APPTYPE CONSOLE} whose name has the WORD Test, Tests,
//   Testing, Spec or Specs (MyAppTests, unit_tests; not Latest: NombreDiceTest).
// Anything else is not a test project and is not run.
//
// Running it is EXECUTION, and execution is opt-in on this server. It has its
// own switch, AllowTests en el workspace, and it is the ONLY execution this
// machine offers (delphi_run, arbitrary binaries, was retired 2026-09-23:
// one door). The binary is built here, from a project of the jail, and run in
// a Windows container of its own on a COPY of its output folder in the
// server's house (Lsp.Sandbox, 2-oct-2026: the low-integrity label it had
// before did not hold on network folders), with a timeout - and only ever
// the artifact delphi_build declared.
//
// The result is STRUCTURED, which is the whole point: an agent must be able
// to act on "which test failed and why" without parsing prose. Two dialects
// are understood - DUnitX's own summary, and the plain PASS/FAIL + ExitCode
// convention a hand-written console runner uses (the one in the sandbox).


interface

uses
  System.JSON;

{ Test projects under APath (a folder, or a .dproj/.dpr itself). }
function TestDiscover(const APath: string): TJSONObject;

{ Builds (unless ANoBuild) and runs the test project, returning the
  structured outcome. AFilter, when the framework supports it, narrows. }
function TestRun(const AProject, AConfig, AFilter, APlatform: string;
  ATimeoutMs: Integer; ANoBuild: Boolean): TJSONObject;

implementation

uses
  Lsp.Busqueda,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  Lsp.Guard,
  Lsp.Dproj,
  Lsp.BuildRunner,
  Lsp.References,
  Lsp.Listas, // AgrupaPorCarpeta: los proyectos de tests por carpeta
  Lsp.Puertas,
  Lsp.Pascal, // DirectivasPascal: el lector de directivas
  Lsp.ClausulaUses, // UsesEnOrden: lo que usa un programa (UsaDUnit)
  Lsp.Discovery, // DiscoverRadStudio: la instalacion de este Delphi (UsaDUnit)
  Lsp.Sandbox, // la jaula: un contenedor por ejecucion
  Lsp.MemoriaDeLaLlamada, // VaPor
  Lsp.Texts,
  System.Character,
  System.Diagnostics,
  MCPServer.Logger,
  Lsp.Rutas,
  Lsp.Casa,
  Lsp.ShaCache, // DiskStamp y HuellaDeFichero: la foto de la carpeta y lo que se copia
  Lsp.ProcessLaunch,
  Lsp.Args,
  Lsp.Lineas,
  Lsp.Deteccion;

type
  TTestKind = (tkNone, tkDUnitX, tkConsole);

{ Si el nombre de un programa de consola dice que es de tests: tiene la
  PALABRA test, tests, testing, spec o specs (EsPalabraDelNombre: MyAppTests,
  unit_tests, Tests.Core); dentro de otra palabra no (Latest, Inspector, que
  lo eran con una regex sin bordes: B4 de la 1.29). Y lo que una palabra en
  minusculas pegadas no deja ver: el nombre EMPIEZA por test o spec
  (Testrunner) o ACABA en tests o specs (mormot2tests, el runner de mORMot2,
  unittests): el revisor de regresiones de la 1.29 midio que la palabra sola
  perdia el de mORMot2; con las dos formas, de las 1.359 consolas sin DUnitX
  de esta maquina solo se pierden Inspect* frente a la 1.28. Politica de la
  casa, declarada: no hay juez que diga si una consola es un test. }
function NombreDiceTest(const AName: string): Boolean;
const
  PALABRAS: array[0..4] of string = ('test', 'tests', 'testing', 'spec', 'specs');
var
  Bajo: string;
  P: Integer;
begin
  // LowerCase: solo ASCII y la misma longitud, que las posiciones casen
  Bajo := LowerCase(AName);
  if Bajo.StartsWith('test') or Bajo.StartsWith('spec') or Bajo.EndsWith('tests') or
     Bajo.EndsWith('specs') then
    Exit(True);
  for var W in PALABRAS do
  begin
    P := Pos(W, Bajo);
    while P > 0 do
    begin
      if EsPalabraDelNombre(AName, P, Length(W)) then
        Exit(True);
      P := Pos(W, Bajo, P + 1);
    end;
  end;
  Result := False;
end;

{ Si el programa (ATexto) usa una unidad de DUnit, y cual: una de su uses cuya fuente esta en la carpeta de DUnit
  de este Delphi (source\DUnit\src: DUnitTestRunner, TestFramework, TextTestRunner...). Cuales son las suyas lo
  dice esa carpeta, no una lista de aqui. Un proyecto DUnit que no se llamaba test se negaba (TEST-018): el
  asistente del IDE los llama ...Tests, y uno con otro nombre es igual de DUnit (vigilado desde el 24-dic-2026) }
function UsaDUnit(const ATexto: string; out AUnidad: string): Boolean;
const
  FUENTES_DE_DUNIT = 'source\DUnit\src'; // bajo la raiz de la instalacion
begin
  AUnidad := '';
  Result := False;
  var Carpeta := TPath.Combine(DiscoverRadStudio.RootDir, FUENTES_DE_DUNIT);
  if not TDirectory.Exists(Carpeta) then
    Exit;
  for var U in UsesEnOrden(ATexto) do
    // (solo lo que es el nombre de una unidad: lo demas - una entrada a medio escribir, unas marcas de conflicto de
    // git - se pegaba tal cual a la ruta: con ..\ preguntaba por un .pas de fuera de esa carpeta, y con un caracter
    // que una ruta no admite el discover de TODA la raiz acababa en SYS-009; rev7 de la 1.38, medido)
    if EsIdentificador(U, True) and TFile.Exists(TPath.Combine(Carpeta, U + '.pas')) then
    begin
      AUnidad := U;
      Exit(True);
    end;
end;

{ What kind of test project a .dpr is (tkNone = not one). }
function KindOf(const ADpr: string; out AWhy: string): TTestKind;
var
  Text, Name: string;
begin
  AWhy := '';
  Result := tkNone;
  if not TFile.Exists(ADpr) then
    Exit;
  try
    Text := PatchLoadText(ADpr, Name);
  except
    Exit;
  end;
  Name := TPath.GetFileNameWithoutExtension(ADpr);
  // en su CODIGO: un DUnitX nombrado en un comentario no hace un proyecto de
  // tests (censo del lexico, 2-oct-2026)
  if TRegEx.IsMatch(CodigoPascal(Text), '(?i)\bDUnitX\.') then
  begin
    AWhy := MsgText(SF_TEST_USA_DUNITX);
    Exit(tkDUnitX);
  end;
  // por el lector de directivas: una comentada no hace de un programa una consola
  var Consola := False;
  for var D in DirectivasPascal(Text) do
    if (D.Nombre = 'APPTYPE') and SameText(D.Argumento.Trim, 'CONSOLE') then
      Consola := True;
  if Consola and NombreDiceTest(Name) then
  begin
    AWhy := MsgText(SF_TEST_CONSOLA_NOMBRE_TEST);
    Exit(tkConsole);
  end;
  // ...o lo que usa: DUnit (su salida la lee el resumen de DUnit, como la de uno que se llama test)
  var DeDUnit: string;
  if Consola and UsaDUnit(Text, DeDUnit) then
  begin
    AWhy := MsgFmt(SF_TEST_CONSOLA_USA_DUNIT_FMT, [DeDUnit]);
    Exit(tkConsole);
  end;
end;

function KindName(K: TTestKind): string;
begin
  case K of
    tkDUnitX: Result := 'DUnitX';
    tkConsole: Result := MsgText(SF_TEST_CONSOLA_PASS_FAIL);
  else
    Result := '';
  end;
end;

function TestDiscover(const APath: string): TJSONObject;
var
  Denied, Dir, F, Why: string;
  Arr: TJSONArray;
  Obj: TJSONObject;
  K: TTestKind;
  N: Integer;
  HayConsola: Boolean;
begin
  Result := TJSONObject.Create;
  try
  Denied := ReadPathDenied(APath);
  if Denied <> '' then
  begin
    Result.AddPair('error', Denied);
    Exit;
  end;
  if TFile.Exists(APath) then
    Dir := TPath.GetDirectoryName(APath)
  else
    Dir := APath;
  if not TDirectory.Exists(Dir) then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_NOPATH_FMT, [APath]));
    Exit;
  end;
  Arr := TJSONArray.Create;
  Result.AddPair('projects', Arr);
  N := 0;
  HayConsola := False;
  // lo que no es codigo, DEBAJO de la carpeta (WalkBajoLaRaiz): por la ruta
  // absoluta, un antepasado llamado Release, Debug, Win32 o dcu escondia todos
  // los proyectos (V114 de la 1.23.1, medido)
  for F in WalkBajoLaRaiz(Dir, ['*.dpr']) do
  begin
    K := KindOf(F, Why);
    if K = tkNone then
      Continue;
    Inc(N);
    Obj := TJSONObject.Create;
    Arr.AddElement(Obj);
    // el .dpr (run lo acepta igual que el .dproj, del mismo nombre: hasDproj
    // dice si esta); 'project' y 'dpr' repetian la carpeta. El organizador
    // los agrupa al final
    Obj.AddPair('path', F);
    Obj.AddPair('framework', KindName(K));
    Obj.AddPair('why', Why);
    var SuDproj := DprojDe(F);
    Obj.AddPair('hasDproj', TJSONBool.Create(TFile.Exists(SuDproj)));
    // la plataforma en la que run lo compila y lo corre si no se pide otra:
    // la del proyecto, como el IDE (TEST-012 ya no puede nombrar una para todos)
    if TFile.Exists(SuDproj) then
    begin
      var SuInfo := ReadDproj(SuDproj);
      Obj.AddPair('platform', SuInfo.PlataformaPorDefecto);
      // ...y la configuracion, la seleccionada: run la compila sin config=
      // desde la 1.20.2 (revision del 18-oct-2026)
      Obj.AddPair('config', SuInfo.ConfigPorDefecto);
    end;
    if K = tkConsole then
      HayConsola := True;
  end;
  // el formato que se cuenta, UNA vez: iba en cada proyecto de consola y era
  // el mismo texto; 62 en test-mcp-server eran 44 de los 63 KB de la respuesta,
  // que paso del tope del cliente (medido el 21-nov-2026, 1.29.3)
  if HayConsola then
    Result.AddPair('countsFormat', MsgText(SN_TEST_CONSOLE_FORMAT));
  // por carpeta (el organizador de las listas de ficheros, 1.15.0)
  AgrupaPorCarpeta(Result, 'projects');
  Result.AddPair('total', TJSONNumber.Create(N));
  if N = 0 then
  begin
    Result.AddPair('note', MsgText(SN_TEST_NONE));
    // con un FICHERO se busca en su carpeta, y TEST-021 no lo decia: el
    // agente no sabia que "alli" era la carpeta y no el fichero (P13 de la
    // 1.29.1, Hermes 8-nov)
    if TFile.Exists(APath) then
      Result.AddPair('pathNote', MsgFmt(SN_TEST_DISCOVER_FICHERO_FMT, [Dir]));
  end
  else
  begin
    Result.AddPair('note', MsgText(SN_TEST_DISCOVER_NOTE));
    Result.AddPair('runsOn', MsgText(SN_TEST_RUNS_ON));
  end;
  except
    // una excepcion a medio camino dejaba sin liberar lo que se devuelve
    // (el patron del Result de Rename, menor de la ronda 16)
    Result.Free;
    raise;
  end;
end;

type
  { El resumen de DUnitX: sus cuentas (-1 las que no dijo) y la linea en que acaba }
  TResumenDUnitX = record
    Found, Passed, Failed, Errored, Fin: Integer;
  end;

const
  // Las cabeceras de los bloques que el logger de consola de DUnitX escribe DETRAS
  // del resumen, con el nombre y el Message de cada test (DUnitX.ResStrs:
  // SFailingTests, STestsWithErrors, STestsWithLeak; DUnitX.Loggers.Console). La
  // de los rojos abre un bloque de fallos y, dentro de otro, no es un test; estaba
  // escrita dos veces (WHEN SEEN de F1 de la 1.29)
  CABECERA_DE_ROJOS = '(?i)^(Failing\s+Tests|Tests\s+With\s+Errors)\s*$';
  CABECERA_DE_FUGAS = '(?i)^Tests\s+With\s+Memory\s+Leak\s*$';

{ El resumen de DUnitX, leido de arriba abajo como lo escribe su logger de consola:
  sus cuentas seguidas ("Tests <rotulo> : <n>", cada una una linea entera) y DETRAS
  los bloques con el Message de cada test.
  - Un bloque con Found y Failed es un resumen, y el ULTIMO gana: antes del resumen
    un test puede haber escrito lo mismo (un "Tests Failed : 7" daba rojo a una
    suite verde).
  - Detras del resumen, una de esas cabeceras abre la zona de los Message, donde una
    linea que parece una cuenta es de un mensaje: el ultimo "Tests Failed" era el de
    un "Expected Tests Failed : 0" (revisor del paisaje de la 1.25), su segunda
    linea suelta desplazaba al resumen (F16 de la auditoria externa de la 1.35) y
    dos seguidas con Found y Failed tambien (D05 de la auditoria diferencial de la
    1.36.0, fila 4). Alli solo cuenta otro resumen ENTERO (las cuatro cuentas).
  - Entre el resumen y esa cabecera, un trozo de cuentas es el MISMO resumen
    partido: completa lo que no dijo, y un Failed o un Errored mayor no se pierde.
    Tomando las cuentas bloque a bloque, un "Tests Errored : 1" separado por una
    linea se caia y la suite salia pass con salida 0 (D05: regresion de la 1.36.0).
  - Sin resumen, el ultimo trozo con Found, Passed o Failed (salida cortada, otro
    logger); un "Tests with Warnings : 3" suelto no lo es. }
function ResumenDeDUnitX(const ALineas: TArray<string>): TResumenDUnitX;
const
  CUENTA = '(?i)^\s*Tests?\s+(Found|Passed|Failed|Errored|[a-z]+(?:\s+[a-z]+)*)\s*:\s*(\d+)\s*$';
var
  I, Ini: Integer;
  B, Parcial: TResumenDUnitX;
  EnMensajes: Boolean;

  procedure Vacio(var AR: TResumenDUnitX);
  begin
    AR.Found := -1;
    AR.Passed := -1;
    AR.Failed := -1;
    AR.Errored := -1;
    AR.Fin := -1;
  end;

begin
  Vacio(Result);
  Vacio(Parcial);
  EnMensajes := False;
  I := 0;
  while I <= High(ALineas) do
  begin
    if not TRegEx.IsMatch(ALineas[I], CUENTA) then
    begin
      if (Result.Fin >= 0) and (TRegEx.IsMatch(ALineas[I].Trim, CABECERA_DE_ROJOS) or
        TRegEx.IsMatch(ALineas[I].Trim, CABECERA_DE_FUGAS)) then
        EnMensajes := True;
      Inc(I);
      Continue;
    end;
    Ini := I;
    while (I < High(ALineas)) and TRegEx.IsMatch(ALineas[I + 1], CUENTA) do
      Inc(I);
    Vacio(B);
    for var J := Ini to I do
    begin
      var M := TRegEx.Match(ALineas[J], CUENTA);
      var N := StrToIntDef(M.Groups[2].Value, -1);
      if SameText(M.Groups[1].Value, 'Found') then
        B.Found := N
      else if SameText(M.Groups[1].Value, 'Passed') then
        B.Passed := N
      else if SameText(M.Groups[1].Value, 'Failed') then
        B.Failed := N
      else if SameText(M.Groups[1].Value, 'Errored') then
        B.Errored := N;
    end;
    if EnMensajes then
    begin
      if (B.Found >= 0) and (B.Passed >= 0) and (B.Failed >= 0) and (B.Errored >= 0) then
      begin
        Result := B;
        Result.Fin := I;
        EnMensajes := False;
      end;
    end
    else if (B.Found >= 0) and (B.Failed >= 0) then
    begin
      Result := B;
      Result.Fin := I;
    end
    else if Result.Fin >= 0 then
    begin
      if Result.Found < 0 then
        Result.Found := B.Found;
      if Result.Passed < 0 then
        Result.Passed := B.Passed;
      if B.Failed > Result.Failed then
        Result.Failed := B.Failed;
      if B.Errored > Result.Errored then
        Result.Errored := B.Errored;
      Result.Fin := I;
    end
    else if (B.Found >= 0) or (B.Passed >= 0) or (B.Failed >= 0) then
    begin
      Parcial := B;
      Parcial.Fin := I;
    end;
    Inc(I);
  end;
  if Result.Fin < 0 then
    Result := Parcial;
end;

{ El resumen de DUnit, el de su TextTestRunner (DUnitConsts: sTestResultsOk,
  sTestResultsFailures, sTestResults, sRunCount, sFailureCount, sErrorsCount, que escribe
  TTextTestListener.PrintHeader), leido como el de DUnitX y en su mismo registro: sus
  cuentas y la linea en que acaba (Fin -1 si no hay). Todo bien, una linea:
    OK: 3 tests
  y con algo rojo, cinco seguidas:
    FAILURES!!!
    Test Results:
    Run:             3
    Failures:        1
    Errors:          0
  Gana el ULTIMO: el runner lo escribe al acabar, y antes un test puede haber escrito
  cualquier cosa. Detras van los errores y los fallos (PrintErrors, PrintFailures), cada
  uno "  1) [Unidad] TClase.Metodo: EClase" con su mensaje entre comillas dos lineas mas
  abajo (sFailedTestDetails): a AFails, "Unidad.TClase.Metodo: EClase - mensaje". Sin
  el, "OK: 3 tests" contaba UN test (la regla de la primera palabra) y una suite roja,
  que DUnit acaba con 0, salia no-tests (medido el 24-dic-2026 con la plantilla DUnit del
  IDE; lo vio la sesion de otro proyecto con Fable 5.2). }
function ResumenDeDUnit(const ALineas: TArray<string>; AFails: TJSONArray): TResumenDUnitX;
const
  // lo primero que escribe SIEMPRE su runner (sDUnitTesting, DUnitConsts.pas): sin ello, un "OK: 1 tests" es de
  // otro - un runner a mano con sus FAIL salia verde (revisor de la 1.38)
  ES_DUNIT = 'DUnit / Testing';
  TODO_BIEN = '^\s*OK:\s*(\d+)\s+tests?\s*$';
  CUENTA = '^\s*(Run|Failures|Errors):\s*(\d+)\s*$';
  DETALLE = '^\s*\d+\)\s+\[([^\]]*)\]\s+(\S+):\s*(.*?)\s*$';
  CABECERA_DE_DETALLES = '^\s*There (was|were) \d+ (failure|error)s?:\s*$';
var
  I: Integer;
  M: TMatch;
begin
  Result.Found := -1;
  Result.Passed := -1;
  Result.Failed := -1;
  Result.Errored := -1;
  Result.Fin := -1;
  var EsDUnit := False;
  for I := 0 to High(ALineas) do
  begin
    EsDUnit := EsDUnit or (ALineas[I].Trim = ES_DUNIT);
    // detras de un resumen ROJO van sus errores y fallos, con el mensaje de cada test: un
    // "OK: 9 tests" en una linea de un mensaje no es otro resumen (daba verde una suite roja)
    if (Result.Fin >= 0) and (Result.Failed + Result.Errored > 0) and
      TRegEx.IsMatch(ALineas[I], CABECERA_DE_DETALLES) then
      Break;
    M := TRegEx.Match(ALineas[I], TODO_BIEN);
    if M.Success and EsDUnit then
    begin
      Result.Found := StrToInt(M.Groups[1].Value);
      Result.Passed := Result.Found;
      Result.Failed := 0;
      Result.Errored := 0;
      Result.Fin := I;
    end
    else if (ALineas[I].Trim = 'FAILURES!!!') and (I + 4 <= High(ALineas)) and
      (ALineas[I + 1].Trim = 'Test Results:') then
    begin
      var Corridos := -1;
      var Fallos := -1;
      var Errores := -1;
      for var J := I + 2 to I + 4 do
      begin
        M := TRegEx.Match(ALineas[J], CUENTA);
        if not M.Success then
          Break;
        if M.Groups[1].Value = 'Run' then
          Corridos := StrToInt(M.Groups[2].Value)
        else if M.Groups[1].Value = 'Failures' then
          Fallos := StrToInt(M.Groups[2].Value)
        else
          Errores := StrToInt(M.Groups[2].Value);
      end;
      if (Corridos >= 0) and (Fallos >= 0) and (Errores >= 0) then
      begin
        Result.Found := Corridos;
        Result.Failed := Fallos;
        Result.Errored := Errores;
        Result.Passed := Corridos - Fallos - Errores;
        if Result.Passed < 0 then
          Result.Passed := 0;
        Result.Fin := I + 4;
      end;
    end;
  end;
  if Result.Fin < 0 then
    Exit;
  for I := Result.Fin + 1 to High(ALineas) do
  begin
    M := TRegEx.Match(ALineas[I], DETALLE);
    if not M.Success then
      Continue;
    var Texto := M.Groups[1].Value + '.' + M.Groups[2].Value + ': ' + M.Groups[3].Value;
    // su mensaje: la primera linea entre comillas de las tres siguientes (tras "at <direccion>")
    for var J := I + 1 to I + 3 do
    begin
      if J > High(ALineas) then
        Break;
      var T := ALineas[J].Trim;
      if T.StartsWith('"') then
      begin
        T := T.Substring(1);
        if T.EndsWith('"') then
          T := T.Substring(0, T.Length - 1);
        Texto := Texto + ' - ' + T;
        Break;
      end;
    end;
    if AFails.Count < 50 then
      AFails.Add(Texto);
  end;
end;

{ DUnitX prints, among other things:
    Tests Found   : 12
    Tests Passed  : 11
    Tests Failed  : 1
    Tests Errored : 0   (a test that RAISED: listed under "Tests With Errors")
  and lists failures. The hand-written console convention is one line per
  check: "PASS <name>" / "FAIL <name>", plus ExitCode <> 0 when something
  failed. Both are parsed; whatever is missing stays absent instead of
  invented. }
procedure ParseOutcome(const AOutput: string; AKind: TTestKind;
  AExitCode: Integer; ARet: TJSONObject);
var
  Fails: TJSONArray;
  L: string;
  Found, Passed, Failed, Errored: Integer;
  HasNumbers: Boolean;
  Near: TStringList;
begin
  Found := -1; Passed := -1; Failed := -1; Errored := 0;
  HasNumbers := False;
  Fails := TJSONArray.Create;
  ARet.AddPair('failures', Fails);
  Near := TStringList.Create;
  if AKind = tkDUnitX then
  begin
    var Lineas := LineasDelTexto(AOutput);
    var Resumen := ResumenDeDUnitX(Lineas);
    Found := Resumen.Found;
    Passed := Resumen.Passed;
    Failed := Resumen.Failed;
    HasNumbers := Resumen.Fin >= 0;
    // Un test que LANZA es un error, no un fallo, y DUnitX lo cuenta aparte:
    // sin leerlo, una suite con un test que lanzaba salia 'pass' por las
    // cuentas (Failed: 0), con el ejecutable acabando en 1 (medido el
    // 2-oct-2026 en la mutacion de la 1.10.0: 'pass 16/17' sin fallos)
    if Resumen.Errored > 0 then
      Errored := Resumen.Errored;
    // Los bloques "Failing Tests" y "Tests With Errors" del logger de consola
    // de DUnitX (DUnitX.ResStrs): el nombre del test en una linea y su
    // "Message:" en la siguiente. Sin leerlo, failures venia VACIO con
    // failed=1 (medido el 2026-09-22, el dia que DUnitX se instalo en esta
    // maquina). Aqui ponia "Errored Tests", que DUnitX no escribe: los que
    // lanzaban no salian nunca. "Tests With Memory Leak" cierra, no es fallo.
    // Solo detras del resumen, donde los escribe: uno que escribiese "Failing
    // Tests" antes llenaba failures de una suite verde.
    var Rojos := TStringList.Create;
    try
      var EnFallos := False;
      for var I := Resumen.Fin + 1 to High(Lineas) do
      begin
        if Resumen.Fin < 0 then
          Break;
        var T := Lineas[I].Trim;
        if not EnFallos then
        begin
          EnFallos := TRegEx.IsMatch(T, CABECERA_DE_ROJOS);
          Continue;
        end;
        // DUnitX deja una linea EN BLANCO justo despues de "Failing Tests"
        // (medido en la salida cruda): un blanco no cierra el bloque.
        if T = '' then
          Continue;
        if TRegEx.IsMatch(T, '(?i)^(Tests?\s+[a-z]+\s*:|Done\b)') or TRegEx.IsMatch(T, CABECERA_DE_FUGAS) then
        begin
          EnFallos := False;
          Continue;
        end;
        if TRegEx.IsMatch(T, CABECERA_DE_ROJOS) then
          Continue;
        if T.StartsWith('Message:', True) and (Rojos.Count > 0) then
          Rojos[Rojos.Count - 1] := Rojos[Rojos.Count - 1] + ' - ' + T.Substring(8).Trim
        else
          Rojos.Add(T);
      end;
      for var R in Rojos do
        if Fails.Count < 50 then
          Fails.Add(R);
    finally
      Rojos.Free;
    end;
  end;
  // el resumen de DUnit (su TextTestRunner) antes que la regla de la primera palabra,
  // que contaba su "OK: 3 tests" como UN test; y la respuesta dice con que se conto
  if not HasNumbers then
  begin
    var DUnit := ResumenDeDUnit(LineasDelTexto(AOutput), Fails);
    if DUnit.Fin >= 0 then
    begin
      Found := DUnit.Found;
      Passed := DUnit.Passed;
      Failed := DUnit.Failed;
      Errored := DUnit.Errored;
      HasNumbers := True;
      ARet.RemovePair('framework').Free;
      ARet.AddPair('framework', MsgText(SF_TEST_DUNIT));
    end;
  end;
  if not HasNumbers then
  begin
    // plain PASS/FAIL lines (also present in many DUnitX console outputs)
    Passed := 0; Failed := 0;
    // Case-insensitive, and the common English past forms count too. The old
    // rule was "exactly PASS/OK/FAIL/ERROR, uppercase", while the note said
    // "the first word decides": a runner printing "Fail: email invalido" or
    // "FAILED seis" scored NOTHING, so a red suite came back green (measured
    // 2026-08-25 - the only place this server called broken code working).
    // A word boundary still protects PASSABLE and OKAY from counting.
    for L in LineasDelTexto(AOutput) do
    begin
      if TRegEx.IsMatch(L, '(?i)^\s*(PASS|PASSED|OK)\b') then
        Inc(Passed)
      else if TRegEx.IsMatch(L, '(?i)^\s*(FAIL|FAILED|ERROR)\b') then
      begin
        Inc(Failed);
        if Fails.Count < 50 then
          Fails.Add(L.Trim);
      end
      else if TRegEx.IsMatch(L, '(?i)^\s*[\[\(<*-]*\s*(PASS|FAIL|OK|ERROR)') then
        // looks like a result and is NOT in the shape that counts: a silent
        // miscount is the worst outcome here, so it gets said out loud
        Near.Add(L.Trim);
    end;
    Found := Passed + Failed;
    HasNumbers := Found > 0;
  end;
  if Found >= 0 then
    ARet.AddPair('total', TJSONNumber.Create(Found));
  if Passed >= 0 then
    ARet.AddPair('passed', TJSONNumber.Create(Passed));
  if Failed >= 0 then
    ARet.AddPair('failed', TJSONNumber.Create(Failed));
  // errored va con failed: con cuentas, siempre (0 tambien). Solo salia con algo
  // dentro, y el contrato lo promete como parte del resultado (S5 de la 1.32: el
  // modelo del test completo de Hermes lo busco en una suite verde y no estaba). En un
  // runner a mano (PASS/FAIL) que acaba en verde ninguno lanzo sin capturar: el 0 es
  // cierto. Quitarlo ahi (revisor del paisaje de la 1.31.1) rompia S5: medido, la
  // suite verde de test_delphi_test
  if (Failed >= 0) or (Errored > 0) then
    ARet.AddPair('errored', TJSONNumber.Create(Errored));
  // The verdict never guesses: with numbers, they decide; without them, the
  // exit code does (0 = green), and we say which one spoke.
  try
    if Near.Count > 0 then
    begin
      ARet.AddPair('linesNotCounted', TJSONNumber.Create(Near.Count));
      ARet.AddPair('linesNotCountedNote', MsgFmt(SN_TEST_NEAR_MISS_FMT,
        [Near.Count, Near[0]]));
    end;
  finally
    Near.Free;
  end;
  if HasNumbers and (Failed = 0) and (Errored = 0) and (AExitCode <> 0) then
  begin
    // las cuentas dicen verde y el runner SALIO con error: algo fallo fuera
    // de lo que cuentan (un cierre, una fuga, el propio runner), y manda el
    // codigo de salida. Medido el 18-oct-2026 contra produccion: 'pass' por
    // las cuentas con exitCode 2 y la excepcion en la salida. El Errored del
    // 2-oct-2026 (arriba) era un caso de esto mismo
    ARet.AddPair('result', 'fail');
    ARet.AddPair('verdictFrom', 'exitCode');
    ARet.AddPair('verdictNote', MsgFmt(SN_TEST_VERDE_CON_SALIDA_FMT, [AExitCode]));
  end
  else if HasNumbers and (Failed >= 0) then
  begin
    ARet.AddPair('result', IfThen((Failed = 0) and (Errored = 0), 'pass', 'fail'));
    ARet.AddPair('verdictFrom', 'counts');
  end
  // un error EXPLICITO (Tests Errored > 0) en un resumen sin Failed (salida cortada, otro logger)
  // no deja pasar: caia al codigo de salida y, con 0, salia pass (F16 de la auditoria externa
  // de la 1.35)
  else if HasNumbers and (Errored > 0) then
  begin
    ARet.AddPair('result', 'fail');
    ARet.AddPair('verdictFrom', 'counts');
  end
  else
  begin
    ARet.AddPair('result', IfThen(AExitCode = 0, 'pass', 'fail'));
    ARet.AddPair('verdictFrom', 'exitCode');
  end;
end;

const
  // La copia de la salida de un test, en la casa del servidor: con tope
  TOPE_COPIA = Int64(256) * 1024 * 1024;
  // Lo que el test deje vuelve EN LA RESPUESTA, con tope (David, 2-oct-2026):
  // nombre y tamano de todo, y el contenido de los de texto, en CARACTERES
  TOPE_POR_FICHERO = 16 * 1024;
  TOPE_DE_FICHEROS = 64 * 1024;
  TOPE_DE_LECTURA = 4 * 1024 * 1024; // un fichero mayor ni se lee
  // y la lista misma: 100.000 ficheros de un byte la inundaban (revision de
  // la 1.11.0); los que no caben se cuentan
  TOPE_DE_ENTRADAS = 500;
  // el prefijo de la etapa de cada run en la casa (CarpetaUnica): lo busca la
  // bateria que mira que no se quede ninguna (revisor de baterias de la 1.27)
  TEST_ETAPA_PREFIJO = 'test-';

type
  ETopeDeCopia = class(Exception);

{ La foto de la carpeta del contenedor: ruta relativa -> su huella (DiskStamp,
  la de la foto de los escritores), leida sin abrir nada.
  Sin cruzar enlaces: si el test planta uno, ni se sigue ni se lee. }
function FotoDe(const ADir: string): TDictionary<string, string>;
var
  Foto: TDictionary<string, string>;
  Base: string;
begin
  Foto := TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  Base := IncludeTrailingPathDelimiter(ADir);
  RecorreSinEnlaces(ADir,
    procedure(const APath: string)
    var
      Huella, Rel: string;
    begin
      // uno que no se deja mirar (una carpeta tampoco) no esta en la foto; la
      // clave, su trozo bajo la carpeta (TrozoBajo)
      Huella := DiskStamp(APath, ehSuyo);
      if HasStamp(Huella) and TrozoBajo(Base, APath, Rel) then
        Foto.AddOrSetValue(Rel, Huella);
    end);
  Result := Foto;
end;

{ Lo que el test ha dejado en su carpeta: lo nuevo o cambiado respecto a
  AAntes, en orden, TOPE_DE_ENTRADAS como mucho (AFuera, los que no caben).
  nil si nada. Con contenido, lo que es texto por LA regla de la casa
  (LooksBinaryBytes, la de delphi_read), no por su extension, cortado en
  caracteres y sin partir un par sustituto; el que viene sin el dice por que
  en "noContent". Agotado el total no se lee nada mas. ARecortado: falta
  texto que podia interesar (cortado, demasiado grande o fuera del total). }
function FicherosDelTest(const ADir: string; AAntes: TDictionary<string, string>;
  out ARecortado: Boolean; out AFuera: Integer): TJSONArray;
var
  Despues: TDictionary<string, string>;
  Nombres: TArray<string>;
  Quedan, Cabe: Integer;
  V, Texto: string;
  O: TJSONObject;
  Tam: Int64;
  B: TArray<Byte>;
begin
  Result := nil;
  ARecortado := False;
  AFuera := 0;
  Despues := FotoDe(ADir);
  try
    Nombres := Despues.Keys.ToArray;
    TArray.Sort<string>(Nombres);
    Quedan := TOPE_DE_FICHEROS;
    for var N in Nombres do
    begin
      if AAntes.TryGetValue(N, V) and (V = Despues[N]) then
        Continue; // estaba y no ha cambiado
      if (Result <> nil) and (Result.Count >= TOPE_DE_ENTRADAS) then
      begin
        Inc(AFuera);
        Continue;
      end;
      if Result = nil then
        Result := TJSONArray.Create;
      O := TJSONObject.Create;
      Result.AddElement(O);
      // su ruta RELATIVA a la carpeta del test, con '.' delante: la respuesta
      // la agrupa por carpeta (AgrupaPorCarpeta, el organizador de todas las
      // listas de ficheros) y '.' es esa carpeta, que se borra con la llamada.
      // Era una lista plana de otra forma, la unica (11.2 de la 1.18.0)
      O.AddPair('path', TPath.Combine('.', N));
      // el tamano, de LA lectura (HuellaDeFichero): la huella de la foto es un
      // texto para COMPARAR y no se desmonta - se tomaba su primer trozo, y al
      // pasar a DiskStamp el tamano salio con la fecha (medido en C30 de la
      // 1.28: test_delphi_test_contenedor K3)
      var Fecha: UInt64;
      if not HuellaDeFichero(TPath.Combine(ADir, N), Tam, Fecha, ehSuyo) then
        Tam := 0;
      O.AddPair('size', TJSONNumber.Create(Tam));
      // sin contenido, y por que: lo que ya no cabe ni se lee
      if Tam > TOPE_DE_LECTURA then
      begin
        O.AddPair('noContent', 'too-big');
        ARecortado := True;
        Continue;
      end;
      if Quedan <= 0 then
      begin
        O.AddPair('noContent', 'past-total');
        ARecortado := True;
        Continue;
      end;
      // por la puerta de leer, con el temporal como lugar: FotoDe no cruza
      // enlaces, y lo que la puerta no admita tampoco se lee (los bytes
      // hacen falta enteros para LooksBinaryBytes)
      try
        B := LeeBytes(TPath.Combine(ADir, N), [ltTemporal]);
      except
        O.AddPair('noContent', 'unreadable');
        Continue;
      end;
      if LooksBinaryBytes(B) then
      begin
        O.AddPair('noContent', 'binary');
        Continue;
      end;
      Texto := DecodeSourceBytes(B);
      Cabe := Min(TOPE_POR_FICHERO, Quedan);
      if Length(Texto) > Cabe then
      begin
        Texto := PrincipioDeTexto(Texto, Cabe); // el par entero o nada
        O.AddPair('truncated', TJSONBool.Create(True));
        ARecortado := True;
      end;
      O.AddPair('content', Texto);
      Dec(Quedan, Length(Texto));
    end;
  finally
    Despues.Free;
  end;
end;

{ Corre AExe (con AArgs) en un contenedor POR EJECUCION sobre una COPIA de su
  carpeta de salida en la casa del servidor (Lsp.Sandbox): se crea el
  contenedor, se le da la carpeta vacia, se copia la salida sin .dcu ni .rsm,
  se lanza, se recoge lo que el test haya dejado y se borra todo. False con
  el error ya en ARet si algo de eso no se pudo: falla cerrado, sin
  contenedor no corre. ADuracionMs, lo que corrio el test: sin la copia.
  ATopeDeMemoria: el tope de memoria de su job, en bytes, si un proceso del
  test choco con el; 0 si no. }
function CorreEnContenedor(const AExe, AArgs: string; ATimeoutMs: Integer;
  ARet: TJSONObject; out AOutput: string; out AExitCode: Cardinal;
  out ATimedOut: Boolean; out AFicheros: TJSONArray;
  out ARecortado: Boolean; out AFuera: Integer; out ADuracionMs: Int64;
  out ATopeDeMemoria: UInt64): Boolean;
var
  AC: TContenedor;
  Etapa: string;
  Err: Cardinal;
  NoSeguidos: TArray<string>;
  Copiado: Int64;
  Antes: TDictionary<string, string>;
  Reloj: TStopwatch;
begin
  Result := False;
  ADuracionMs := 0;
  ATopeDeMemoria := 0;
  AFuera := 0;
  AOutput := '';
  AExitCode := 0;
  ATimedOut := False;
  AFicheros := nil;
  ARecortado := False;
  Etapa := CarpetaUnica(ServerTempDir, TEST_ETAPA_PREFIJO);
  Err := AbreEtapa(Etapa, False, AC);
  if Err <> 0 then
  begin
    ARet.AddPair('error', MsgFmt(SR_TEST_CONTENEDOR_FMT,
      [IntToHex(Err, 8), SysErrorMessage(Err)]));
    Exit;
  end;
  Antes := nil;
  try
    Copiado := 0;
    try
      CopiaArbol(TPath.GetDirectoryName(AExe), Etapa, False, NoSeguidos, True,
        function(const APath: string): Boolean
        var
          Tam: Int64;
          Fecha: UInt64;
        begin
          // ni las carpetas del servidor (EsCarpetaDesechable: con MatchText,
          // el locale, una que NTFS separa tampoco se copiaba), ni los .dcu
          // (son de compilar), ni los .rsm (los simbolos del depurador
          // remoto: 18 MB en un test vacio, medido)
          // ...ni lo que la sesion no lee (la puerta de leer: unos metadatos de
          // git junto al exe de uno que sale en la raiz de un repo llegaban a la
          // etapa, y el codigo del agente los leia alli; revisor del paisaje de
          // la 1.27, medido)
          if TDirectory.Exists(APath) then
            Exit(EsCarpetaDesechable(TPath.GetFileName(APath)) or (ReadPathDenied(APath) <> ''));
          Result := TieneExtension(APath, ['.dcu', '.rsm']) or (ReadPathDenied(APath) <> '');
          // lo que SI se copia, se cuenta: el copiador pregunta esto lo
          // ultimo, por lo que va a copiar de verdad
          // (un enlace que se sigue copia lo de DETRAS: se cuenta eso, no
          // la entrada del enlace, que mide 0)
          if not Result and HuellaDeFichero(APath, Tam, Fecha, ehDetras) then
          begin
            Inc(Copiado, Tam);
            if Copiado > TOPE_COPIA then
              raise ETopeDeCopia.Create('');
          end;
        end);
    except
      on ETopeDeCopia do
      begin
        ARet.AddPair('error', MsgFmt(SR_TEST_COPIA_TOPE_FMT,
          [TOPE_COPIA div (1024 * 1024)]));
        Exit;
      end;
      // un enlace roto, un fichero que otro tiene cerrado: con su etiqueta,
      // no como un fallo interno sin nombre (revision de la 1.11.0)
      on E: Exception do
      begin
        ARet.AddPair('error', MsgFmt(SR_TEST_COPIA_FMT, [E.Message]));
        Exit;
      end;
    end;
    Antes := FotoDe(Etapa);
    Reloj := TStopwatch.StartNew;
    try
      AOutput := RunCapturedEnContenedor(ComillasSinEscape(TPath.Combine(Etapa, TPath.GetFileName(AExe))) + AArgs, Etapa, AC,
        ATimeoutMs, AExitCode, ATimedOut, phAnsi, '', @ATopeDeMemoria); // un test de Delphi: su RTL escribe en la ANSI
    except
      on E: ETestNoConfinado do
      begin
        ARet.AddPair('error', E.Message); // ya es TEST-032, sin codigo residual
        Exit;
      end;
      on E: EOSError do
      begin
        ARet.AddPair('error', MsgFmt(SR_TEST_LANZAR_FMT,
          [E.ErrorCode, SysErrorMessage(E.ErrorCode)]));
        Exit;
      end;
    end;
    ADuracionMs := Reloj.ElapsedMilliseconds;
    AFicheros := FicherosDelTest(Etapa, Antes, ARecortado, AFuera);
    Result := True;
  finally
    Antes.Free;
    // V9: la etapa, recuperada (una carpeta nacida cerrada que dejo el test) y
    // borrada; una copia huerfana se va con la temporal en el proximo arranque, y
    // queda apuntada, como el contenedor que Windows no borra
    var Queda := CierraEtapa(AC, Etapa);
    if Queda <> '' then
      try
        TLogger.Warning(MsgFmt(SL_TEST_COPIA_NO_BORRADA_FMT, [Etapa, Queda]));
      except
      end;
  end;
end;

function TestRun(const AProject, AConfig, AFilter, APlatform: string;
  ATimeoutMs: Integer; ANoBuild: Boolean): TJSONObject;
var
  Denied, Dpr, Dproj, Why, Cfg, Exe, Output, Args, Plat: string;
  K: TTestKind;
  Build: TJSONObject;
  Info: TDprojInfo;
  ExitCode: Cardinal;
  TimedOut, Recortado: Boolean;
  Ficheros: TJSONArray;
  Fuera: Integer;
  DuracionMs: Int64;
  TopeDeMemoria: UInt64;
  Cola: TColaDeSalida;
begin
  Result := TJSONObject.Create;
  try
  // EL juez del filtro tambien aqui, donde se compone en la linea del runner:
  // TestRun es publica y lo juzgaba solo su llamador (segunda barrera; A4 de la 1.27)
  if not ValorDeLaCasaLlega(AFilter) then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_FILTRO_COMILLA_FMT, [AFilter, CaracterQueNoLlega(AFilter)]));
    Exit;
  end;
  // A bare name ("InventarioTest") is what delphi_projects lists, so it is
  // the obvious thing to send - and it came back as "outside the allowed
  // workspaces", which is true of any relative name and explains nothing
  // (field round 12).
  if (AProject.Trim <> '') and not EsRutaConRaiz(AProject.Trim) and
     not AProject.Contains('\') and not AProject.Contains('/') then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_NAME_NOT_PATH_FMT, [AProject.Trim]));
    Exit;
  end;
  Denied := PathDenied(AProject); // running what a project built is a write-side act
  if Denied <> '' then
  begin
    Result.AddPair('error', Denied);
    Exit;
  end;
  // un proyecto, o nada: con cualquier otra cosa (un .txt, una carpeta) se
  // derivaba un .dpr que no existe y se contestaba "no existe" de un
  // fichero que si existia (segunda revision, 27-sep-2026). Por EL predicado:
  // dejaba fuera el .dpk y su negativa (CFG-033) lo daba por bueno; un paquete
  // sigue hasta TEST-018, que dice que un test es un programa (R1 de Fable)
  // (una carpeta: lo que lleva dentro, NoEsProyecto; D12 de la 1.33)
  var NoEs := NoEsProyecto(AProject, AProject);
  if NoEs <> '' then
  begin
    Result.AddPair('error', NoEs);
    Exit;
  end;
  Dproj := DprojDe(AProject);
  // A configuration the project does not have used to be accepted in silence
  // and built into Win64\Inventada\ (measured 2026-08-25). Say the ones
  // that exist instead.
  Info := ReadDproj(Dproj);
  // la pedida o, sin config, la seleccionada en el proyecto (era Debug), con
  // el nombre que declara: por EL juez de delphi_build (Lsp.Dproj.ConfigDelBuild)
  var Mala := ConfigDelBuild(Info, AConfig, Cfg);
  if Mala <> '' then
  begin
    Result.AddPair('error', Mala);
    Exit;
  end;
  // Which platform this runs on was hardcoded and never said out loud, so an
  // agent that had built Win32 by hand watched delphi_test run a Win64 binary
  // it did not recognise (field round 9). It is said now, and it can be
  // chosen; whatever it is, the build and the run use the SAME one.
  Plat := CanonicalPlatform(APlatform);
  if (Plat = '') and (APlatform.Trim <> '') then
  begin
    // platform=Marte used to run Win64 without a word, while config=Turbo and
    // platform=Android64 were both refused properly (measured 2026-08-25).
    Result.AddPair('error', MsgFmt(SR_TEST_PLATFORM_UNKNOWN_FMT,
      [APlatform.Trim, PlataformasQueCorrenAqui]));
    Exit;
  end;
  // sin plataforma, la del proyecto, como el IDE (hasta la 1.15, Win64 a
  // fuego); que la declare lo dice el build (Lsp.Dproj.PlataformaNoDeclarada)
  Plat := PlataformaDelBuild(Plat, Info);
  // corre AQUI, no "es de Windows": un WinARM64EC compilaba, reventaba con
  // 0xC0000005 en este x64 y la respuesta culpaba al runner (18-oct-2026)
  if not CorreEnEstaMaquina(Plat) then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_PLATFORM_FMT, [Plat]));
    Exit;
  end;
  // la fuente de ESTE build (plataforma y config ya resueltas): la que msbuild compila y la que
  // se juzga; con la primera del .dproj, uno con un MainSource por config compilaba una y se
  // juzgaba otra (C4 del revisor del paisaje de la 1.35)
  Dpr := FuentePrincipalDelBuild(Dproj, Plat, Cfg);
  if not TFile.Exists(Dpr) then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_NOPATH_FMT, [AProject]));
    Exit;
  end;
  // un test es un PROGRAMA: un paquete que nombra DUnitX. (uno de ayudas de
  // test) pasaba KindOf, se compilaba y se lanzaba su .bpl (error 193)
  // desde 15c8cab (octava pasada de Fable). Por la cabecera de su fuente, como
  // lo compila dcc (EsFuenteDePrograma): por la extension .dpr pasaba un .dpr
  // que empieza por package, y se negaba un .dpk que empieza por program (F1-3)
  var TextoDpr := '';
  try
    var EncDpr: string;
    TextoDpr := PatchLoadText(Dpr, EncDpr);
  except
    // sin su fuente no es un test: lo dice la negativa de abajo
  end;
  if not EsFuenteDePrograma(TextoDpr) then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_NOTATEST_FMT, [TPath.GetFileName(Dpr)]));
    Exit;
  end;
  K := KindOf(Dpr, Why);
  if K = tkNone then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_NOTATEST_FMT,
      [TPath.GetFileName(Dpr)]));
    Exit;
  end;
  Result.AddPair('project', Dproj);
  Result.AddPair('framework', KindName(K));
  Result.AddPair('platform', Plat);
  Result.AddPair('config', Cfg);
  // su defecto y su tope, los de su texto (Lsp.Texts)
  ATimeoutMs := ValorAcotado(ATimeoutMs, PLAZO_TEST, TOPE_TEST);
  // Sin paquetes en tiempo de ejecucion: la jaula no deja leer los .bpl de
  // fuera y el exe ni arrancaria (David, 2-oct-2026: "lo compilas entero o
  // no molestes"). Se dice ANTES de compilar.
  if UsaPaquetesEnEjecucion(Dproj, Plat, Cfg) then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_PAQUETES_FMT,
      [TPath.GetFileName(Dproj), Cfg, Plat]));
    Exit;
  end;

  // 1. build, unless told not to: running a stale binary is a lie
  if not ANoBuild then
  begin
    Build := RunMsBuild(Dproj, Plat, Cfg, BUILD_TARGET_POR_DEFECTO, '', '', PLAZO_DEL_BUILD_MS);
    try
      if not Build.GetValue('success').GetValue<Boolean> then
      begin
        Result.AddPair('result', 'build-failed');
        Result.AddPair('build', TJSONObject(Build.Clone));
        Result.AddPair('note', MsgText(SN_TEST_BUILD_FAILED));
        Exit;
      end;
      if Build.GetValue('output') <> nil then
        Exe := Build.GetValue('output').Value;
    finally
      Build.Free;
    end;
  end;
  if Exe = '' then
    Exe := ResolveBuildOutput(Dproj, Plat, Cfg);
  // El binario se corre en el contenedor sobre una COPIA de su carpeta en la
  // casa del servidor (CopiaArbol, mas abajo): esa carpeta se LEE, asi que
  // tiene que estar DENTRO de las raices, por la jaula. Con build lo garantiza
  // SalidaDenegada sobre la carpeta de salida; con nobuild=true, Exe sale de
  // ResolveBuildOutput (el DCC_ExeOutput de este build), y uno fuera de las
  // raices nombraba el binario, lo fechaba, COPIABA su carpeta a la casa del
  // servidor y lo corria (V160b de la 1.23.1, medido). EL mismo juez de lectura
  // de la jaula que los <Import> del escaneo (LugarDeLecturaDenegado [ltJaula]).
  // ResolveBuildOutput ya juzga ANTES de mirar y da la ruta de fuera sin mirarla:
  // aqui se niega exista o no (era TEST-036 si existia y TEST-002 si no, un
  // oraculo: K2 del 7-dic-2026). Esta puerta se queda: es la que la dice
  if (Exe <> '') and (LugarDeLecturaDenegado(Exe, [ltJaula]) <> '') then
  begin
    Result.AddPair('error', MsgFmt(SR_TEST_BINARY_FUERA_FMT, [Exe]));
    Exit;
  end;
  if (Exe = '') or not TFile.Exists(Exe) then
  begin
    Result.AddPair('error', IfThen(ANoBuild, MsgText(SR_TEST_NOBINARY_NOBUILD),
      MsgText(SR_TEST_NOBINARY)));
    Exit;
  end;
  Result.AddPair('binary', Exe);
  if ANoBuild then
  begin
    // nobuild=true ran whatever was lying there and reported its numbers as
    // if they were today's: 200000 passing tests out of a binary whose source
    // no longer compiled (measured 2026-08-25). Say how old it is.
    Result.AddPair('builtAt', FechaParaAgente(TFile.GetLastWriteTime(Exe)));
    Result.AddPair('noBuildNote', MsgText(SN_TEST_NOBUILD_NOTE));
    // We hold both dates: comparing them is free, and "the source is newer
    // than the binary" is the whole reason nobuild is dangerous.
    try
      if TFile.GetLastWriteTime(Dpr) > TFile.GetLastWriteTime(Exe) then
        Result.AddPair('staleBinary', MsgFmt(SN_TEST_STALE_FMT,
          [TPath.GetFileName(Dpr)]));
    except
    end;
  end;

  // 2. run it: a COPY of its output folder in the server's house, inside an
  //    AppContainer of its own, born with this call and gone with its answer
  //    (Lsp.Sandbox). Falla cerrado: sin contenedor no corre.
  Args := '';
  if AFilter <> '' then
    // por el compositor de un argumento para un programa Delphi (ComillasSinEscape):
    // el runner lee su linea con ParamStr, sin escapes; EnComillas, la del CRT de
    // C, le doblaba una barra final (revisor del paisaje de la 1.26, 23). Un filtro
    // con un espacio llegaba troceado (2h de la 1.18.4); uno con comilla lo niega
    // la tool (TEST-037)
    Args := ' ' + ComillasSinEscape(ARG_FILTRO_DEL_RUNNER + AFilter); // DUnitX honours it; a plain runner ignores it
  VaPor(MsgFmt(SF_VA_CORRE_TESTS_FMT, [ATimeoutMs div 1000]));
  if not CorreEnContenedor(Exe, Args, ATimeoutMs, Result, Output, ExitCode,
    TimedOut, Ficheros, Recortado, Fuera, DuracionMs, TopeDeMemoria) then
    Exit;
  Result.AddPair('durationMs', TJSONNumber.Create(DuracionMs));
  Result.AddPair('exitCode', TJSONNumber.Create(Integer(ExitCode)));
  Result.AddPair('sandboxed', TJSONBool.Create(True)); // no hay otra forma de correr
  // lo que dejo el test es de Result desde YA: si algo de abajo falla, no se
  // pierde con la lista en la mano (revision de la 1.11.0)
  if Ficheros <> nil then
  begin
    Result.AddPair('files', Ficheros);
    AgrupaPorCarpeta(Result, 'files');
    if Recortado then
      Result.AddPair('filesNote', MsgFmt(SN_TEST_FICHEROS_RECORTE_FMT,
        [TOPE_POR_FICHERO, TOPE_DE_FICHEROS, TOPE_DE_LECTURA div (1024 * 1024)]));
    if Fuera > 0 then
    begin
      Result.AddPair('filesNotListed', TJSONNumber.Create(Fuera));
      Result.AddPair('filesListNote', MsgFmt(SN_TEST_FICHEROS_FUERA_FMT,
        [Fuera, TOPE_DE_ENTRADAS]));
    end;
  end;

  // 3. structured outcome + a bounded tail of what it printed
  ParseOutcome(Output, K, Integer(ExitCode), Result);
  if TimedOut then
  begin
    // A killed suite used to look exactly like one that dies on startup:
    // exitCode 1, no output, everything at zero. Now it says so, and says
    // why the output is missing - a console program's stdout is buffered, so
    // what it printed before the kill never reached the pipe.
    Result.RemovePair('result').Free;
    Result.AddPair('result', 'timeout');
    Result.AddPair('timedOut', TJSONBool.Create(True));
    Result.AddPair('timeoutMs', TJSONNumber.Create(ATimeoutMs));
    Result.AddPair('timeoutNote', MsgText(SN_TEST_TIMEOUT_NOTE));
  end
  else if (Result.GetValue('total') <> nil) and
          (Result.GetValue('total').GetValue<Integer> = 0) then
  begin
    // Zero tests is not a pass. "It compiles" was being reported as "it
    // works" whenever the runner printed nothing this parser understood.
    //
    // And zero tests is not "it ended fine" either: this branch used to
    // overwrite the verdict the EXIT CODE had already given, so a runner that
    // returned 1 after printing "1 failed" in a format nobody here parses came
    // back as no-tests with a note saying it had ended well (measured
    // 2026-08-25). Not knowing how to count is my problem; the exit code is
    // still the runner telling me it failed, and it wins.
    Result.RemovePair('result').Free;
    if ExitCode <> 0 then
    begin
      Result.AddPair('result', 'fail');
      // sin una sola linea no hay formato que no se entienda ni outputTail que mirar:
      // un programa con ventana acaba asi en el contenedor (TEST-041, medido el 24-dic-2026)
      if Output.Trim = '' then
        Result.AddPair('noTestsNote', MsgFmt(SN_TEST_SIN_SALIDA_FMT, [ExitCode]))
      else
        Result.AddPair('noTestsNote', MsgFmt(SN_TEST_NO_COUNTS_FAILED_FMT,
          [ExitCode]));
    end
    else
    begin
      Result.AddPair('result', 'no-tests');
      Result.AddPair('noTestsNote', MsgText(SN_TEST_NO_COUNTS));
      // con un filter que no casa nada DUnitX corre cero tests y sale con 0:
      // lo que casa, dicho (Hermes probo comodines, test completo de la 1.21.0).
      // Solo DUnitX: el de consola lleva su nota abajo (W6 de la 1.29.2)
      if (AFilter <> '') and (K = tkDUnitX) then
        Result.AddPair('filterNote', MsgFmt(SN_TEST_FILTRO_SIN_TESTS_FMT, [AFilter]));
    end;
  end;
  // un runner de CONSOLA con filter: le llega como --run:<filtro> y solo vale si
  // lo lee; la respuesta no lo decia y filter=x06 corrio 99 de 99 (W6 de la 1.29.2)
  if (K = tkConsole) and (AFilter <> '') then
    Result.AddPair('filterNote', MsgFmt(SN_TEST_FILTRO_CONSOLA_FMT, [AFilter, AFilter]));
  // un proceso del test pidio memoria mas alla del tope de su job: lo dijo
  // Windows, y el "sin memoria" que vio el test tiene su causa (B6 de
  // cierre-final-1-29-1)
  if TopeDeMemoria > 0 then
    Result.AddPair('memoryCapNote', MsgFmt(SN_TEST_TOPE_MEMORIA_FMT,
      [Int64(TopeDeMemoria div (1024 * 1024))]));
  // la cola, por EL recorte de la casa (ColaDeSalida, V80 de la 1.23.1): las
  // 40 ultimas que dicen algo
  Cola := ColaDeSalida(Output, 40,
    function(var ALinea: string): Boolean
    begin
      // el recuadro de DUnitX (copyright y licencia, '*' a los dos lados)
      // iba en cada cola: cinco lineas que no dicen nada del resultado
      // (revisor de tokens, 4-oct-2026)
      Result := (ALinea.Trim <> '') and not ((K = tkDUnitX) and
        ALinea.Trim.StartsWith('*') and ALinea.Trim.EndsWith('*'));
    end);
  Result.AddPair('outputTail', Cola.Texto);
  if Cola.Cortada then
    Result.AddPair('outputTruncated', TJSONBool.Create(True));
  // TEST-024 (de donde sale el veredicto, el contenedor) iba en CADA
  // ejecucion: lo dice la descripcion de la tool, y el tiempo agotado y el
  // sin-tests llevan su propia nota (revisor de tokens, 4-oct-2026)
  except
    // una excepcion a medio camino dejaba sin liberar lo que se devuelve
    // (el patron del Result de Rename, menor de la ronda 16)
    Result.Free;
    raise;
  end;
end;

end.
