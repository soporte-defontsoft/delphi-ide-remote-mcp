unit Bat.DelphiTest;

{ E2E battery for v0.59.0-beta - delphi_test: the difference between "it
  compiles" and "it works".

  Two independent reviews (mine and an agent's, 2026-08-25) named the same gap
  as the biggest one left: an agent could write code and never learn whether it
  does the right thing. This battery builds a green suite and a red one and
  checks the server tells them apart, with numbers.

  De tests\python\test_delphi_test.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TDelphiTest = class(TPrueba)
  strict private
    function Spawn(const ExtraEnv: array of const): TCliente;
    function J(const TLeido: string): TJson;
    function LosTest: TArray<string>;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TDelphiTest.SitioDelExe: string;
begin
  Result := '';
end;

function TDelphiTest.Spawn(const ExtraEnv: array of const): TCliente;
begin
  // plazo de 600 s: compila y ejecuta suites
  Result := Arranca(['DELPHI_MCP_ROOTS=' + Base] + EntornoDe(ExtraEnv), 600);
end;

function TDelphiTest.J(const TLeido: string): TJson;
begin
  try
    Exit(TJson.Cargado(TLeido));
  except
    Exit(TJson.De('{}'));
  end;
end;

{ Las carpetas de los test en marcha. }
function TDelphiTest.LosTest: TArray<string>;
begin
  Result := Cada(LosQue(Nombres(Base + '\' + TEMPORALES), function(const N: string): Boolean
    begin
      Result := N.StartsWith('test-');
    end), function(N: string): string
    begin
      Result := Base + '\' + TEMPORALES + '\' + N;
    end);
end;

procedure TDelphiTest.Mide;
begin
  // sin permiso de ejecutar
  var A: TCliente := Spawn([]);
  // con el interruptor
  var B: TCliente := Spawn(['DELPHI_MCP_ALLOW_TESTS', '1']);
  // fixtures: una suite verde y una roja, y un proyecto que NO es test
  var R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'VerdeTest', 'dir', Base + '\VerdeTest']);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var Verde := Base + '\VerdeTest\VerdeTest.dpr';
  EscribeCrudo(Verde, #$EF#$BB#$BF + AUtf8(Crlf('''
    program VerdeTest;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils;

    procedure Comprobar(const AName: string; ACond: Boolean);
    begin
      if ACond then
        Writeln('PASS ', AName)
      else
      begin
        Writeln('FAIL ', AName);
        ExitCode := 1;
      end;
    end;

    begin
      Comprobar('suma', 2 + 2 = 4);
      Comprobar('cadena', UpperCase('ab') = 'AB');
      Comprobar('resta', 5 - 3 = 2);
    end.

    ''')));
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'RojoTest', 'dir', Base + '\RojoTest']);
  var Rojo := Base + '\RojoTest\RojoTest.dpr';
  EscribeCrudo(Rojo, #$EF#$BB#$BF + AUtf8(Crlf('''
    program RojoTest;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils;

    procedure Comprobar(const AName: string; ACond: Boolean);
    begin
      if ACond then
        Writeln('PASS ', AName)
      else
      begin
        Writeln('FAIL ', AName);
        ExitCode := 1;
      end;
    end;

    begin
      Comprobar('esta bien', True);
      Comprobar('esta MAL a proposito', 1 = 2);
    end.

    ''')));
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'NormalApp', 'dir', Base + '\NormalApp']);
  Check('NormalApp creado (sin el, "no cuenta un proyecto normal" no mide nada)',
    TFile.Exists(Base + '\NormalApp\NormalApp.dpr'), Copy(R, 1, 200));
  // ...y con DUnitX nombrado en un COMENTARIO: no lo hace una suite (1.10.0, el lexico de la casa; se buscaba 'DUnitX.' en el
  // texto entero)
  var N := Base + '\NormalApp\NormalApp.dpr';
  var BLeido := Crudo(N);
  EscribeCrudo(N, StringReplace(BLeido, '{$APPTYPE CONSOLE}',
    '{$APPTYPE CONSOLE}'#13#10'// la version de antes usaba DUnitX.TestFramework', []));
  Check('NormalApp lleva DUnitX en un comentario', Crudo(N).Contains('usaba DUnitX.TestFramework'), '');
  // una suite DUnitX con un test que LANZA (1.10.0): para DUnitX un error no es un fallo ('Tests Errored', bloque 'Tests With
  // Errors'), y delphi_test solo leia 'Tests Failed': la suite salia 'pass' con el ejecutable acabando en 1 (medido en la
  // mutacion de la 1.10.0: 'pass 16/17' sin fallos)
  R := A.Call('delphi_create', ['kind', 'project-test', 'name', 'LanzaTest', 'dir', Base + '\LanzaTest']);
  Check('LanzaTest creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Lanza := Base + '\LanzaTest\LanzaTest.dproj';
  EscribeCrudo(Base + '\LanzaTest\ULanzaTest.pas', #$EF#$BB#$BF + AUtf8(Crlf('''
    unit ULanzaTest;

    interface

    uses
      DUnitX.TestFramework;

    type
      [TestFixture]
      TLanzaTest = class
      public
        [Test]
        procedure Bien;
        [Test]
        procedure Lanza;
      end;

    implementation

    uses
      System.SysUtils;

    procedure TLanzaTest.Bien;
    begin
      Assert.AreEqual(4, 2 + 2);
    end;

    procedure TLanzaTest.Lanza;
    begin
      raise Exception.Create('lanza a proposito: í ñ € Ç');
    end;

    initialization
      TDUnitX.RegisterTestFixture(TLanzaTest);

    end.

    ''')));
  // una suite DUnitX VERDE cuyo runner falla DESPUES del resumen (un cierre global que lanza: ExitCode 2), y una de consola
  // con todo PASS que sale con 3 (1.20.2, censo de lo que imita a un juez): las cuentas decian 'pass' y el exit code no se
  // miraba (medido el 18-oct-2026 contra produccion: 'pass', exitCode 2)
  R := A.Call('delphi_create', ['kind', 'project-test', 'name', 'CierreTest', 'dir', Base + '\CierreTest']);
  Check('CierreTest creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Cierre := Base + '\CierreTest\CierreTest.dproj';
  var C := Base + '\CierreTest\CierreTest.dpr';
  var T := TextoUtf8(C);
  Check('CierreTest: el runner de delphi_create pone ExitCode 1 si algo falla', T.Contains('ExitCode := 1;'), T);
  EscribeCrudo(C, #$EF#$BB#$BF + AUtf8(StringReplace(T, 'ExitCode := 1;',
    'ExitCode := 1;'#13#10'    raise Exception.Create(''fallo al cerrar la suite'');', [])));
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'SaleMalTest', 'dir', Base + '\SaleMalTest']);
  var Salemal := Base + '\SaleMalTest\SaleMalTest.dpr';
  EscribeCrudo(Salemal, #$EF#$BB#$BF + AUtf8(Crlf('''
    program SaleMalTest;

    {$APPTYPE CONSOLE}

    begin
      Writeln('PASS uno');
      Writeln('PASS dos');
      ExitCode := 3;
    end.

    ''')));
  // B4 de la 1.29: una consola es un test si su nombre tiene la PALABRA test, tests, testing, spec o specs (MyAppTests,
  // unit_tests); 'test' o 'spec' dentro de otra palabra no (Latest, Inspector: lo eran) ...y lo que unas minusculas pegadas no
  // dejan ver como palabra: empieza por test/spec o acaba en tests/specs (mormot2tests, el runner de mORMot2: el revisor de
  // regresiones de la 1.29 midio que se perdia)
  for var Uno in ['Latest', 'Inspector', 'unit_tests', 'mormot2tests', 'Testrunner'] do
  begin
    CreaCarpeta(Base + '\Nombres\' + Uno);
    Escribe(Base + '\Nombres\' + Uno + '\' + Uno + '.dpr',
      Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'begin'#10'end.'#10, [Uno])));
  end;
  // discover
  var JLeido := J(A.Call('delphi_test', ['command', 'discover', 'path', Base]));
  var Names := Cada(DeCadaGrupo(JLeido, 'projects'), function(const PLeido: TJson): string
begin
  Result := PLeido['name'].Txt;
end);
  Check('discover: Latest e Inspector (test y spec dentro de otra palabra) NO son tests; unit_tests si (B4 de la 1.29)',
    not MatchStr('Latest.dpr', Names) and not MatchStr('Inspector.dpr', Names) and MatchStr('unit_tests.dpr', Names),
    Junta(Names));
  Check('discover: mormot2tests y Testrunner (minusculas pegadas: acaba en tests, empieza por test) SI son tests',
    MatchStr('mormot2tests.dpr', Names) and MatchStr('Testrunner.dpr', Names), Junta(Names));
  Check('discover encuentra las dos suites', MatchStr('VerdeTest.dpr', Names) and MatchStr('RojoTest.dpr', Names),
    Copy(JLeido.Txt, 1, 300));
  Check('discover NO cuenta un proyecto normal', not MatchStr('NormalApp.dpr', Names), Junta(Names));
  Check('discover dice el framework y el porque', (DeCadaGrupo(JLeido, 'projects') <> nil) and
    Todos(DeCadaGrupo(JLeido, 'projects'), function(const PLeido: TJson): Boolean
begin
  Result := PLeido['framework'].Algo and PLeido['why'].Algo;
end), Copy(JLeido.Txt, 1, 250));
  JLeido := J(A.Call('delphi_test', ['command', 'discover', 'path', Base + '\NormalApp']));
  Check('carpeta sin tests: total 0 con explicacion', (JLeido['total'].Num = 0) and
    Es(IfThen(JLeido['note'].Algo, JLeido['note'].Txt, ''), SN_TEST_NONE), Copy(JLeido.Txt, 1, 250));
  Check('...con una carpeta, sin pathNote', not JLeido.Trae('pathNote'), Copy(JLeido.Txt, 1, 250));
  // P13 de la 1.29.1: con un FICHERO se busca en su carpeta, y ahora se dice cual
  JLeido := J(A.Call('delphi_test', ['command', 'discover', 'path', Base + '\NormalApp\NormalApp.dpr']));
  Check('discover con un fichero: TEST-021 y TEST-038 dice que se busco en su carpeta', (JLeido['total'].Num = 0) and
    Es(IfThen(JLeido['note'].Algo, JLeido['note'].Txt, ''), SN_TEST_NONE) and
    Es(IfThen(JLeido['pathNote'].Algo, JLeido['pathNote'].Txt, ''), SN_TEST_DISCOVER_FICHERO_FMT) and
    JLeido['pathNote'].Trae('NormalApp'), Copy(JLeido.Txt, 1, 300));
  // el interruptor
  R := A.Call('delphi_test', ['command', 'run', 'project', Verde]);
  Check('sin AllowTests: run RECHAZADO nombrando el interruptor', Rechazado(R) and Es(R, SR_TEST_DISABLED), Copy(R, 1, 250));
  R := A.Call('delphi_test', ['command', 'discover', 'path', Base]);
  // (revisor de baterias de la 1.27) un JSON de error tambien empieza por '{': funciona es sin fallo
  Check('sin AllowTests: discover SI funciona', not Fallo(R) and R.StartsWith('{'), Copy(R, 1, 150));
  // run verde
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Verde], 900));
  Check('suite verde: result=pass', JLeido['result'].Txt = 'pass', Copy(JLeido.Txt, 1, 400));
  Check('suite verde: 3 de 3', (JLeido['total'].Num = 3) and (JLeido['passed'].Num = 3) and (JLeido['failed'].Num = 0),
    Copy(JLeido.Txt, 1, 300));
  // errored va con failed, tambien con 0: el contrato lo promete (S5 de la 1.32; ROJO contra la 1.31.0, que lo callaba)
  Check('suite verde: errored=0 presente, como failed', JLeido['errored'].Num = 0, Copy(JLeido.Txt, 1, 300));
  Check('suite verde: veredicto por numeros', JLeido['verdictFrom'].Txt = 'counts', Copy(JLeido.Txt, 1, 200));
  Check('suite verde: dice el binario y la duracion', JLeido['binary'].Algo and JLeido['durationMs'].Hay,
    Copy(JLeido.Txt, 1, 250));
  // el campo del contrato, que desde la 1.11.0 es siempre true (sin contenedor no corre); lo que la jaula HACE lo mide
  // test_delphi_test_contenedor
  Check('suite verde: la respuesta declara sandboxed=true', JLeido['sandboxed'].Si, Copy(JLeido.Txt, 1, 200));
  // 1.13.0 (revisor de tokens): ni la nota fija TEST-024 en cada ejecucion (la suite verde es un runner de consola; el
  // recuadro de DUnitX lo mira test_delphi_test_contenedor, que corre uno)
  Check('suite verde: sin la nota fija TEST-024', not JLeido.Trae('note'), Copy(JLeido.Txt, 1, 500));
  Check('suite verde sin filter: ninguna filterNote (control de A5)', not JLeido.Trae('filterNote'), Copy(JLeido.Txt, 1, 500));
  // W6 de la 1.29.2 (A5 de la 1.29.3): filter con un runner de CONSOLA le llega como --run:<filtro> y solo vale si el programa
  // lo lee; la respuesta no lo decia (filter=x06 corrio 99 de 99). Esta suite no lo lee: corre las 3, y lo dice TEST-040; y no
  // la nota TEST-035, que es de DUnitX
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Verde, 'filter', 'Solo1'], 900));
  Check('A5 suite de consola con filter: corre las 3 y filterNote TEST-040 dice que el filtro solo vale si el programa ' +
      'lee su linea (ROJO sin A5: callaba)', (JLeido['total'].Num = 3) and
    Es(IfThen(JLeido['filterNote'].Algo, JLeido['filterNote'].Txt, ''), SN_TEST_FILTRO_CONSOLA_FMT) and
    JLeido['filterNote'].Trae('Solo1') and not Es(IfThen(JLeido['filterNote'].Algo, JLeido['filterNote'].Txt, ''),
    SN_TEST_FILTRO_SIN_TESTS_FMT), Copy(JLeido.Txt, 1, 500));
  // run rojo
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Rojo], 900));
  Check('suite roja: result=fail', JLeido['result'].Txt = 'fail', Copy(JLeido.Txt, 1, 400));
  // (revisor de baterias de la 1.27) "de 2" tambien se mira (el total no se comprobaba)
  Check('suite roja: 1 de 2 y el fallo NOMBRADO', (JLeido['total'].Num = 2) and (JLeido['failed'].Num = 1) and
    Alguno(JLeido['failures'].Textos, function(const FLeido: string): Boolean
begin
  Result := FLeido.Contains('MAL');
end), Copy(JLeido.Txt, 1, 350));
  Check('suite roja: exitCode distinto de 0', not MatchStr(JLeido['exitCode'].Txt, [IntToStr(0), '']),
    Copy(JLeido.Txt, 1, 200));
  // run con un test que lanza
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Lanza], 900));
  Check('suite con un test que lanza: result=fail', JLeido['result'].Txt = 'fail', Copy(JLeido.Txt, 1, 400));
  Check('...con el error contado y NOMBRADO', (JLeido['errored'].Num = 1) and (JLeido['failed'].Num = 0) and
    Alguno(JLeido['failures'].Textos, function(const FLeido: string): Boolean
begin
  Result := FLeido.Contains('Lanza') and FLeido.Contains('a proposito');
end), Copy(JLeido.Txt, 1, 400));
  // ...y su mensaje, con acentos, como lo escribio el test (1.22.1): el runner de Delphi escribe a la tuberia en la ANSI de la
  // maquina (su RTL) y el servidor lo leia en la OEM, la de una consola: i, n con tilde, euro y C cedilla llegaban como Y con
  // tilde, +-, C cedilla y A con tilde
  Check1252('...con su mensaje con acentos intacto (i n euro C de la 1252, no leidos en la OEM)',
    Alguno(JLeido['failures'].Textos, function(const FLeido: string): Boolean
begin
  Result := FLeido.Contains('a proposito: í ñ € Ç');
end), Copy(JLeido['failures'].Txt, 1, 300));
  // cuentas en verde y el runner saliendo con error: manda el exit code
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Cierre], 900));
  Check('DUnitX verde que falla al cerrar: las cuentas en verde (sin ellas no mide nada)', (JLeido['total'].Num = 1) and
    (JLeido['passed'].Num = 1) and (JLeido['failed'].Num = 0) and (JLeido['exitCode'].Num = 2), Copy(JLeido.Txt, 1, 400));
  Check('...result=fail por el exit code, con la nota TEST-034', (JLeido['result'].Txt = 'fail') and
    (JLeido['verdictFrom'].Txt = 'exitCode') and Es(IfThen(JLeido['verdictNote'].Algo, JLeido['verdictNote'].Txt, ''),
    SN_TEST_VERDE_CON_SALIDA_FMT), Copy(JLeido.Txt, 1, 500));
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Salemal], 900));
  Check('consola con todo PASS que sale con 3: result=fail por el exit code', (JLeido['passed'].Num = 2) and
    (JLeido['failed'].Num = 0) and (JLeido['exitCode'].Num = 3) and (JLeido['result'].Txt = 'fail') and
    (JLeido['verdictFrom'].Txt = 'exitCode'), Copy(JLeido.Txt, 1, 400));
  // un test NUEVO metido con delphi_edit INSERT metodo, con su atributo delante y una directiva detras (1.11.2): se rechazaba
  // con EDIT-070. Que DUnitX lo CORRA es la prueba de que el [Test] cayo en la declaracion (medido: en la implementacion
  // compila y la RTTI no lo ve) y de que 'virtual' no fue a la implementacion (alli es E2070 y la suite no compila)
  R := A.Call('delphi_edit', ['path', Base + '\LanzaTest\ULanzaTest.pas', 'insert', 'metodo', 'inclass', 'TLanzaTest', 'visibility', 'public', 'code', '''
    [Test]
    procedure Insertado; virtual;
    begin
      Assert.AreEqual(9, 3 * 3);
    end;
    ''']);
  Check('INSERT metodo con [Test] y virtual en la suite DUnitX: las dos mitades',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT), Copy(R, 1, 300));
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Lanza], 900));
  Check('...y DUnitX lo CORRE: 3 tests, 2 pasan (Bien e Insertado) y 1 lanza', (JLeido['total'].Num = 3) and
    (JLeido['passed'].Num = 2) and (JLeido['errored'].Num = 1), Copy(JLeido.Txt, 1, 400));
  // un [TestFixture] que nadie registra (A6 de la 1.29.1) El runner del asistente DUnitX del IDE (creado por David el
  // 11-nov-2026) busca los fixtures por RTTI ({$STRONGLINKTYPES ON} + UseRTTI): uno sin RegisterTestFixture corre igual. El de
  // delphi_create solo corria los registrados: el test del agente no se ejecutaba y el run decia pass con uno menos. total ==
  // 2 tambien dice que el registrado no se cuenta dos veces
  var Rtti := Base + '\RttiTest';
  R := A.Call('delphi_create', ['kind', 'project-test', 'name', 'RttiTest', 'dir', Rtti]);
  Check('RttiTest creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  // ...y CREATE-012 no lo da por necesario (dirigido de Hermes, 11-nov-2026: "un lector de CREATE-012 podria asumir que sin
  // registrar NO cuenta")
  Check('RttiTest: CREATE-012 dice que registrar un fixture es opcional (los encuentra por RTTI)',
    Es(R, SN_CREATE_TEST_NOTE_FMT) and R.Contains('RTTI') and R.Contains('optional'), Cola(R, 500));
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'USuelto', 'project', Rtti + '\RttiTest.dpr']);
  Check('RttiTest: USuelto entra en el proyecto', Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT), Copy(R, 1, 200));
  EscribeCrudo(Rtti + '\USuelto.pas', #$EF#$BB#$BF + AUtf8(Crlf('''
    unit USuelto;

    interface

    uses
      DUnitX.TestFramework;

    type
      [TestFixture]
      TSuelto = class
      public
        [Test]
        procedure SinRegistrar;
      end;

    implementation

    procedure TSuelto.SinRegistrar;
    begin
      Assert.AreEqual(6, 2 * 3);
    end;

    end.

    ''')));
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Rtti + '\RttiTest.dproj'], 900));
  Check('un [TestFixture] sin RegisterTestFixture CORRE, como en el runner del IDE: 2 tests (ROJO: 1 y pass)',
    (JLeido['total'].Num = 2) and (JLeido['passed'].Num = 2) and (JLeido['result'].Txt = 'pass'), Copy(JLeido.Txt, 1, 400));
  // contratos
  R := B.Call('delphi_test', ['command', 'run', 'project', Base + '\NormalApp\NormalApp.dpr']);
  Check('un proyecto que no es test: rechazado y explicado', Es(R, SR_TEST_NOTATEST_FMT), Copy(R, 1, 300));
  // un PAQUETE es un proyecto (R1 de Fable, depuracion de la 1.23): su .dpk se negaba con CFG-033 "no es un proyecto (.dproj,
  // .dpr o .dpk)", la negativa que lo da por bueno; ahora sigue hasta TEST-018, que dice que un test es un programa
  R := B.Call('delphi_create', ['kind', 'project-package', 'name', 'PaqT', 'dir', Base + '\PaqT']);
  R := B.Call('delphi_test', ['command', 'run', 'project', Base + '\PaqT\PaqT.dpk']);
  Check('un paquete (.dpk) no es un test: TEST-018, no CFG-033 "no es un proyecto" (ROJO contra r1222s)',
    Es(R, SR_TEST_NOTATEST_FMT) and not Es(R, SR_UNIT_PROJECT_EXT_FMT), Copy(R, 1, 300));
  // ...y uno que NOMBRA DUnitX. (un paquete de ayudas de test) tampoco: KindOf lo daba por test, se compilaba el paquete y se
  // lanzaba su .bpl (error 193; octava pasada de Fable sobre 15c8cab). Un test es un programa (revisor de baterias de la 1.27)
  // el montaje con su control: delphi_create NIEGA DUnitX.AyudasPaq (CREATE-010, cuelga de un espacio de la biblioteca;
  // medido), asi que el .dpk no nombraba DUnitX. y el check de abajo era el de arriba otra vez. La unidad nace con un nombre
  // propio y se renombra a mano, como la tendria un paquete que ya existe
  var PAQ := Base + '\PaqT';
  R := B.Call('delphi_create', ['kind', 'unit', 'name', 'AyudasPaq', 'project', PAQ + '\PaqT.dpk']);
  var Filas1: TArray<TArray<string>> := [
    ['PaqT.dpk', 'AyudasPaq in ''AyudasPaq.pas''', 'DUnitX.AyudasPaq in ''DUnitX.AyudasPaq.pas'''],
    ['PaqT.dproj', 'Include="AyudasPaq.pas"', 'Include="DUnitX.AyudasPaq.pas"'],
    ['AyudasPaq.pas', 'unit AyudasPaq;', 'unit DUnitX.AyudasPaq;']];
  for var Fila in Filas1 do
  begin
    var F := Fila[0];
    var De := Fila[1];
    var ALeido := Fila[2];
    var P := PAQ + '\' + F;
    if TFile.Exists(P) then
    begin
      BLeido := Crudo(P);
      EscribeCrudo(P, BLeido.Replace(De, ALeido));
    end;
  end;
  if TFile.Exists(PAQ + '\AyudasPaq.pas') then
    Renombra(PAQ + '\AyudasPaq.pas', PAQ + '\DUnitX.AyudasPaq.pas');
  Check('fixture: el paquete nombra DUnitX.AyudasPaq (en su contains, y la unidad existe)',
    TalCual(PAQ + '\PaqT.dpk').Contains('DUnitX.AyudasPaq in ''DUnitX.AyudasPaq.pas''') and
    TalCual(PAQ + '\DUnitX.AyudasPaq.pas').Contains('unit DUnitX.AyudasPaq;'), Copy(R, 1, 300));
  R := B.Call('delphi_test', ['command', 'run', 'project', Base + '\PaqT\PaqT.dpk'], 900);
  Check('un paquete que nombra DUnitX. tampoco es un test: TEST-018 sin compilar ni lanzar nada (ROJO contra r1222v)',
    Es(R, SR_TEST_NOTATEST_FMT) and not TDirectory.Exists(Base + '\PaqT\Win64'), Copy(R, 1, 300));
  // F1-3 (1.29): programa o paquete por la CABECERA de su fuente, como lo compila dcc, no por la extension: el mismo paquete
  // en un .dpr pasaba la guarda (iba por la extension) y seguia a compilar y lanzar
  EscribeCrudo(PAQ + '\PaqDpr.dpr', Crudo(PAQ + '\PaqT.dpk'));
  R := B.Call('delphi_test', ['command', 'run', 'project', PAQ + '\PaqDpr.dpr'], 900);
  Check('F1-3 un .dpr que empieza por package no es un test: TEST-018 por su cabecera, sin compilar nada',
    Es(R, SR_TEST_NOTATEST_FMT) and R.Contains('PaqDpr.dpr') and not TDirectory.Exists(PAQ + '\Win64'), Copy(R, 1, 300));
  R := B.Call('delphi_test', ['command', 'run']);
  Check('run sin project rechazado con pista', Rechazado(R) and Es(R, SR_TEST_NEED_PROJECT), Copy(R, 1, 200));
  R := B.Call('delphi_test', ['command', 'volar', 'path', Base]);
  Check('comando invalido', Es(R, SR_TEST_CMD_FMT), Copy(R, 1, 150));
  R := B.Call('delphi_test', ['command', 'run', 'project', 'C:\Windows\x.dproj']);
  Check('fuera de la jaula rechazado', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 200));
  // una suite que NO compila: se dice, no se ejecuta nada viejo ojo: Delphi IGNORA lo que va despues de "end." - hay que
  // romperlo DENTRO
  var Txt := TextoUtf8(Rojo).Replace('Comprobar(''esta bien'', True);', 'esto no compila ni de lejos;');
  EscribeCrudo(Rojo, #$EF#$BB#$BF + AUtf8(Txt));
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Rojo], 900));
  Check('suite que no compila: result=build-failed con los errores', (JLeido['result'].Txt = 'build-failed') and
    JLeido['build'].Algo, Copy(JLeido.Txt, 1, 300));
  // C2 de 4.8: enlaces en la carpeta del test hacia una victima de FUERA (la carpeta de la bateria no es una raiz). Ni la
  // copia lleva al contenedor lo de detras de uno de la carpeta de salida (CopiaArbol sigue solo lo que la sesion lee), ni la
  // limpieza (BorraArbol) cruza uno que aparece DENTRO de la carpeta del test mientras corre, el que plantaria el codigo del
  // agente. Lo planta la bateria: la carpeta es de la casa de su copia del servidor, y el test duerme
  var Vict := OtraCarpeta('dtest-victima');
  EscribeDos(Vict + '\secreto.txt', 'SECRETO');
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'EnlaceTest', 'dir', Base + '\EnlaceTest']);
  var Enlace := Base + '\EnlaceTest\EnlaceTest.dpr';
  EscribeCrudo(Enlace, #$EF#$BB#$BF + AUtf8(Crlf('''
    program EnlaceTest;

    {$APPTYPE CONSOLE}

    uses
      Winapi.Windows, System.SysUtils;

    begin
      Sleep(8000);
      if FileExists(ExtractFilePath(ParamStr(0)) + 'Fuera\secreto.txt') then
      begin
        Writeln('FAIL lo de detras del enlace de la salida llego al contenedor');
        ExitCode := 1;
      end
      else
        Writeln('PASS lo de detras del enlace de la salida no llego');
    end.

    ''')));
  JLeido := J(B.Call('delphi_test', ['command', 'run', 'project', Enlace], 900));
  Check('C2 control: sin enlaces el test corre y pasa', (JLeido['result'].Txt = 'pass') and JLeido['binary'].Algo,
    Copy(JLeido.Txt, 1, 300));
  var Salida := ExtractFileDir(RutaReal(IfThen(JLeido['binary'].Algo, JLeido['binary'].Txt, '')));
  Check('C2 fixture: un junction en la carpeta de salida hacia la victima de fuera', TDirectory.Exists(Salida) and
    Junction(Salida + '\Fuera', Vict), Salida);
  var Antes := LosTest;
  var Corrida := '';
  var Hilo := EnHilo(procedure
begin
  Corrida := B.Call('delphi_test', ['command', 'run', 'project', Enlace], 900);
end);
  Hilo.Start;
  var Plantado: string := '';
  while Hilo.Vivo and (Plantado = '') do
  begin
    for var D in Menos(LosTest, Antes) do
    begin
      if TFile.Exists(D + '\EnlaceTest.exe') and Junction(D + '\Plantado', Vict) then
        Plantado := D + '\Plantado';
    end;
    Sleep(200);
  end;
  Hilo.Espera(900);
  JLeido := TJson.De(Corrida);
  Check('C2 fixture: la bateria planto un junction DENTRO de la carpeta del test mientras corria', Plantado <> '', Plantado);
  Check('C2 la copia no llevo al contenedor lo de detras del junction de la salida (el test pasa) ni lo lista',
    (JLeido['result'].Txt = 'pass') and (JLeido['passed'].Num = 1) and not JLeido.Txt.Contains('secreto'),
    Copy(JLeido.Txt, 1, 400));
  Check('C2 ...y la limpieza de la carpeta del test no cruzo el junction plantado: la victima intacta',
    Iguales(Nombres(Vict), ['secreto.txt']) and (Texto(Vict + '\secreto.txt') = 'SECRETO') and
    not ((Plantado <> '') and EstaElNombre(Plantado)), Dice([Junta(Nombres(Vict)), Plantado]));
  Cierra(A);
  Cierra(B);
end;

initialization
  Apunta('delphi_test', 'delphi_test battery', TDelphiTest);

end.
