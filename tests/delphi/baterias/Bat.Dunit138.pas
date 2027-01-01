unit Bat.Dunit138;

{ delphi_test con un proyecto DUnit, el framework de pruebas que trae el IDE (1.38). Lo vio la sesion de otro
  proyecto con Fable 5.2 (23-dic-2026: "fail" sin salida y sin decir por que) y se midio el 24-dic con la plantilla
  del IDE (ObjRepos\en\DUnitTestProjectTemplate.dpr): delphi_test solo leia el resumen de DUnitX y las lineas
  PASS/FAIL, y el resumen de DUnit (su TextTestRunner, DUnitConsts) no era ninguno de los dos.

    D1  consola, 3 tests bien: total 3 y passed 3 por el resumen de DUnit ("OK: 3 tests"), y framework lo dice.
        Contaba UN test: la linea "OK: 3 tests" por la regla de la primera palabra
    D2  consola, un fallo y un error de 3: fail por las cuentas (total 3, failed 1, errored 1) y en failures cada
        uno con su mensaje. DUnit acaba con 0: salia no-tests ("It finished fine")
    D3  un programa que no escribe nada y acaba con error - lo que hace el runner de VENTANA de DUnit (la plantilla
        sin consola) en el contenedor del servicio, que no tiene escritorio: TEST-041 lo dice, sin mandar a mirar un
        outputTail vacio (TEST-009 lo hacia). La bateria no lanza el de ventana: aqui, en la sesion interactiva, su
        ventana espera hasta el plazo (medido), y ninguna bateria abre ventanas en el escritorio de la maquina
    D4  lo que TEST-041 aconseja funciona: la plantilla sin la consola del proyecto, con CONSOLE_TESTRUNNER en
        DCC_Define, cuenta sus 3

    D6  un proyecto DUnit que NO se llama test: lo es por lo que usa - una unidad de la carpeta de DUnit del IDE -,
        y cuenta sus 3 (ROJO sin el arreglo: TEST-018); una consola con otro nombre que no usa nada de DUnit,
        TEST-018 como siempre

    D7  una entrada del uses que no es el nombre de una unidad (a medio escribir, unas marcas de conflicto) no se pega
        a la carpeta de DUnit: el discover de la raiz sigue listando los proyectos buenos (ROJO contra d2cf0e4f:
        SYS-009 para toda la raiz), y una que sale de esa carpeta con ..\ no hace de test a quien la escribe (ROJO:
        lo daba por DUnit si ese .pas existia - un oraculo de lo que hay fuera de las raices)

  D1, D2 y D3 son ROJAS contra 37af971c (la r8 de la 1.38).

  De tests\python\test_dunit_138.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PLANTILLA = '''
    program CalcTests;
    {
      Delphi DUnit Test Project
    }

    {$IFDEF CONSOLE_TESTRUNNER}
    {$APPTYPE CONSOLE}
    {$ENDIF}

    uses
      DUnitTestRunner,
      UCalcPruebas in 'UCalcPruebas.pas';

    {$R *.RES}

    begin
      DUnitTestRunner.RunRegisteredTests;
    end.

    ''';

type
  TDunit138 = class(TPrueba)
  strict private
    DIR: string;
    Dproj: string;
    function J(const T: string): TJson;
    procedure EscribePruebas(const Multiplica: string; const Divide: string);
    function Lanza: string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TDunit138.SitioDelExe: string;
begin
  Result := '';
end;

function TDunit138.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

procedure TDunit138.EscribePruebas(const Multiplica: string; const Divide: string);
begin
  EscribeCrudo(DIR + '\UCalcPruebas.pas', #$EF#$BB#$BF +
    AUtf8(Crlf(Format('unit UCalcPruebas;'#10#10'interface'#10#10'uses'#10'  System.SysUtils, ' +
        'TestFramework;'#10#10'type'#10'  TCalcPruebas = class(TTestCase)'#10'  published'#10'    procedure Suma;'#10'  ' +
        '  procedure Multiplica;'#10'    procedure Divide;'#10'  end;'#10#10'implementation'#10#10'procedure ' +
        'TCalcPruebas.Suma;'#10'begin'#10'  CheckEquals(4, 2 + 2);'#10'end;'#10#10'procedure ' +
        'TCalcPruebas.Multiplica;'#10'begin'#10'  CheckEquals(%s, 2 * 2);'#10'end;'#10#10'procedure ' +
        'TCalcPruebas.Divide;'#10'begin'#10'  %s'#10'end;'#10#10'initialization'#10'  ' +
        'RegisterTest(TCalcPruebas.Suite);'#10'end.'#10, [Multiplica, Divide]))));
end;

function TDunit138.Lanza: string;
begin
  Result := Llama('delphi_test', ['command', 'run', 'project', Dproj, 'timeoutms', 120000], 600);
end;

procedure TDunit138.Mide;
begin
  // plazo de 600 s: compila y ejecuta
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_ALLOW_TESTS=1'], 600);
  DIR := Base + '\CalcTests';
  Dproj := DIR + '\CalcTests.dproj';
  // la plantilla de proyecto DUnit del IDE, con su unidad de pruebas
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'CalcTests', 'dir', DIR]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  EscribeCrudo(DIR + '\CalcTests.dpr', #$EF#$BB#$BF + AUtf8(Crlf(PLANTILLA)));
  EscribePruebas('4', 'CheckEquals(2, 4 div 2);');
  // D1 consola (la de delphi_create lleva DCC_ConsoleTarget), 3 bien
  R := Lanza;
  var JLeido := J(R);
  Check('D1 DUnit en consola, 3 bien: pass por el resumen de DUnit, total 3 y passed 3, y framework lo dice',
    (JLeido['result'].Txt = 'pass') and (JLeido['verdictFrom'].Txt = 'counts') and (JLeido['total'].Num = 3) and
    (JLeido['passed'].Num = 3) and (JLeido['failed'].Num = 0) and JLeido['framework'].Trae('DUnit'),
    UnoUOtro(SoloEsos(JLeido, ['result', 'verdictFrom', 'total', 'passed', 'failed', 'framework']), Copy(R, 1, 400)));
  // D2 un fallo (CheckEquals) y un error (una excepcion) de 3: DUnit acaba con 0
  EscribePruebas('5', 'raise Exception.Create(''roto a proposito'');');
  R := Lanza;
  JLeido := J(R);
  var Fallos := JLeido['failures'];
  Check('D2 un fallo y un error de 3: fail por las cuentas, total 3, failed 1, errored 1', (JLeido['result'].Txt = 'fail') and
    (JLeido['verdictFrom'].Txt = 'counts') and (JLeido['total'].Num = 3) and (JLeido['passed'].Num = 1) and
    (JLeido['failed'].Num = 1) and (JLeido['errored'].Num = 1),
    UnoUOtro(SoloEsos(JLeido, ['result', 'verdictFrom', 'total', 'passed', 'failed', 'errored', 'exitCode']), Copy(R, 1, 400)));
  Check('D2b failures nombra cada uno con su mensaje', Alguno(Fallos.Textos, function(const F: string): Boolean
begin
  Result := F.Contains('Multiplica') and F.Contains('expected: <5> but was: <4>');
end) and Alguno(Fallos.Textos, function(const F: string): Boolean
begin
  Result := F.Contains('Divide') and F.Contains('roto a proposito');
end), BoolToStr(Fallos.Algo or (Cola(R, 600) <> ''), True));
  // D2c el mensaje de un test que lanza lleva una linea "OK: 9 tests": va DETRAS del resumen rojo, entre sus errores, y no es
  // otro resumen. El lector tomaba el ultimo de toda la salida: la suite roja salia verde
  EscribePruebas('5', 'raise Exception.Create(''roto''#13#10''OK: 9 tests''#13#10''fin'');');
  R := Lanza;
  JLeido := J(R);
  Check('D2c un mensaje con "OK: 9 tests" detras del resumen rojo no lo vuelve verde', (JLeido['result'].Txt = 'fail') and
    (JLeido['total'].Num = 3) and (JLeido['failed'].Num = 1) and (JLeido['errored'].Num = 1),
    UnoUOtro(SoloEsos(JLeido, ['result', 'total', 'passed', 'failed', 'errored']), Copy(R, 1, 400)));
  // D3 un programa que no escribe NADA y acaba con error. El runner de VENTANA de DUnit acaba asi en el contenedor del
  // SERVICIO (sesion 0, sin escritorio: medido el 24-dic-2026, exit 1 en 0,2 s); aqui, en la sesion interactiva, su ventana
  // espera hasta el plazo (medido: timeout a los 120 s). La bateria no lo lanza - ninguna abre ventanas en el escritorio de la
  // maquina -: mide la rama de TEST-041 con uno de consola
  var Mudo := Base + '\MudoTests';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'MudoTests', 'dir', Mudo]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  EscribeCrudo(Mudo + '\MudoTests.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
    program MudoTests;

    {$APPTYPE CONSOLE}

    begin
      ExitCode := 3;
    end.

    ''')));
  R := Llama('delphi_test', ['command', 'run', 'project', Mudo + '\MudoTests.dproj', 'timeoutms', 120000], 600);
  JLeido := J(R);
  var Nota := JLeido['noTestsNote'];
  Check('D3 un programa que no escribe nada y sale con 3: fail, y TEST-041 lo dice sin mandar a un outputTail vacio',
    (JLeido['result'].Txt = 'fail') and (JLeido['exitCode'].Num = 3) and (JLeido['outputTail'].Txt.Trim = '') and
    Nota.Txt.StartsWith('[TEST-041]') and not Nota.Trae('outputTail') and Nota.Trae('CONSOLE_TESTRUNNER'),
    UnoUOtro(SoloEsos(JLeido, ['result', 'exitCode', 'outputTail', 'noTestsNote']), Copy(R, 1, 400)));
  // D4 lo que aconseja TEST-041, tal cual, en la plantilla SIN la consola del proyecto (la del asistente del IDE no la lleva):
  // CONSOLE_TESTRUNNER deja su APPTYPE CONSOLE y el runner es el de texto. Nunca se corre sin el
  EscribePruebas('4', 'CheckEquals(2, 4 div 2);');
  R := Llama('delphi_config', ['command', 'remove-property', 'project', Dproj, 'name', 'DCC_ConsoleTarget', 'platform',
    'Win64']);
  Exige(Abre(R, SN_CFG_PROPERTY_QUITADA_FMT), R);
  R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj, 'name', 'DCC_Define', 'value',
    'CONSOLE_TESTRUNNER;$(DCC_Define)', 'platform', 'Win64']);
  Exige(not Fallo(R), R);
  R := Lanza;
  JLeido := J(R);
  Check('D4 con CONSOLE_TESTRUNNER (el consejo de TEST-041) el mismo proyecto cuenta sus 3',
    (JLeido['result'].Txt = 'pass') and (JLeido['total'].Num = 3) and (JLeido['passed'].Num = 3),
    UnoUOtro(SoloEsos(JLeido, ['result', 'total', 'passed', 'exitCode', 'noTestsNote']), Copy(R, 1, 400)));
  // D5 un runner hecho a mano, en ROJO, que escribe "OK: 1 tests": no es DUnit y no pasa por el (revisor de la 1.38: regresion
  // contra la 1.37, salia VERDE). El resumen de DUnit solo cuenta si salio su primera linea
  var Mano := Base + '\ManoTests';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'ManoTests', 'dir', Mano]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  EscribeCrudo(Mano + '\ManoTests.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
    program ManoTests;

    {$APPTYPE CONSOLE}

    begin
      Writeln('PASS suma');
      Writeln('FAIL resta: esperaba 3 y dio 4');
      Writeln('OK: 1 tests');
      Writeln('FAILED: 1 tests');
    end.

    ''')));
  R := Llama('delphi_test', ['command', 'run', 'project', Mano + '\ManoTests.dproj', 'timeoutms', 120000], 600);
  JLeido := J(R);
  Check('D5 un runner a mano en rojo que escribe "OK: 1 tests": ni verde ni DUnit', (JLeido['result'].Txt = 'fail') and
    (JLeido['failed'].Num >= 1) and not JLeido['framework'].Txt.ToLower.Contains('dunit'),
    UnoUOtro(SoloEsos(JLeido, ['framework', 'result', 'total', 'passed', 'failed', 'noTestsNote']), Copy(R, 1, 400)));
  // D6 la plantilla de DUnit con otro nombre, y la misma unidad de pruebas (las 3 bien, de D4)
  var Otro := Base + '\Comprueba';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Comprueba', 'dir', Otro]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  EscribeCrudo(Otro + '\Comprueba.dpr', #$EF#$BB#$BF +
    AUtf8(Crlf(PLANTILLA.Replace('program CalcTests;', 'program Comprueba;').Replace('in ''UCalcPruebas.pas''',
    'in ''..\CalcTests\UCalcPruebas.pas'''))));
  R := Llama('delphi_test', ['command', 'run', 'project', Otro + '\Comprueba.dproj', 'timeoutms', 120000], 600);
  JLeido := J(R);
  Check('D6 un proyecto DUnit que no se llama test: lo es por lo que usa, y cuenta sus 3 (ROJO sin el arreglo: TEST-018)',
    (JLeido['result'].Txt = 'pass') and (JLeido['total'].Num = 3) and (JLeido['passed'].Num = 3),
    UnoUOtro(SoloEsos(JLeido, ['result', 'total', 'passed', 'error']), Copy(R, 1, 400)));
  var Suelto := Base + '\Comprobador';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Comprobador', 'dir', Suelto]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  R := Llama('delphi_test', ['command', 'run', 'project', Suelto + '\Comprobador.dproj', 'timeoutms', 120000], 600);
  Check('D6 (guarda) una consola con otro nombre que no usa nada de DUnit: TEST-018, como siempre',
    Es(R, SR_TEST_NOTATEST_FMT), Copy(R, 1, 400));
  // D7 lo que no es el nombre de una unidad no se pega a una ruta
  var Raras := Base + '\raras';
  var Filas1: TArray<TArray<string>> := [
    ['BuenoTests', 'System.SysUtils'],
    ['Rara', '<x>'],
    ['Asoma', '..\..\rtl\sys\System']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var Usa := Fila[1];
    var D := Raras + '\' + Nombre;
    R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
    Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
    EscribeCrudo(D + '\' + Nombre + '.dpr', #$EF#$BB#$BF +
      AUtf8(Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  %s;'#10#10'begin'#10'end.'#10,
      [Nombre, Usa]))));
  end;
  R := Llama('delphi_test', ['command', 'discover', 'path', Raras], 120);
  Check('D7 un .dpr con una entrada del uses que no es un nombre: el discover de la raiz sigue listando el proyecto bueno',
    R.Contains('BuenoTests') and not Fallo(R), Copy(R, 1, 400));
  Check('D7 ...y una entrada que sale de la carpeta de DUnit con ..\ no hace de test a quien la escribe',
    R.Contains('BuenoTests') and not R.Contains('Asoma'), Copy(R, 1, 600));
end;

initialization
  Apunta('dunit_138', 'dunit 138', TDunit138);

end.
