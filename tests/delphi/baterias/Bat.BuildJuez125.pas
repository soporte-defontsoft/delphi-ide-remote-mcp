unit Bat.BuildJuez125;

{ V13: lo que dice el build lo clasifica su juez, no una subcadena.

  errors[], warnings[] y hints[] salian de buscar ': error ', ' error E', ' warning W'... en cada linea de la consola
  de msbuild: con normal, un aviso cuyo texto dice ': error' iba a errors[] con success=true; con verbose, una carpeta
  'Mi error Ejemplo' mandaba alli todas las lineas que la nombran, y cada aviso salia dos veces. msbuild los separa el
  solo en sus ficheros (/flp errorsonly, warningsonly), y el resumen de DUnitX es el ULTIMO de la salida, no el primero
  que un test haya escrito.

  De tests\python\test_build_juez_125.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

type
  TBuildJuez125 = class(TPrueba)
  strict private
    Raiz: string;
    REC: string;
    function Consola(const Nombre: string; const Dir: string; const Antes: string = ''; const Cuerpo: string = ''; const Uses_: string = ''): string;
    function Compila(const P: string; const Verbosidad: string = ''): TJson;
    function Salida(const Nombre: string; const LasLineas: TArray<string>; Codigo: Integer): TJson;
    function Suite(const Nombre: string; const Ruido: string; Fallos: Integer; Salida: Integer): TJson;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

{ El resumen de DUnitX de cinco tests: los que pasan y los que fallan. }
function Resumen(APasan, AFallan: Integer): TArray<string>;
begin
  Result := ['Tests Found   : 5', 'Tests Ignored : 0', Format('Tests Passed  : %d', [APasan]), 'Tests Leaked  : 0',
    Format('Tests Failed  : %d', [AFallan]), 'Tests Errored : 0'];
end;

function TBuildJuez125.SitioDelExe: string;
begin
  Result := '';
end;

function TBuildJuez125.Consola(const Nombre: string; const Dir: string; const Antes: string = ''; const Cuerpo: string = ''; const Uses_: string = ''): string;
var
  T: string;
begin
  var D := Raiz + '\' + Dir;
  Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  var Dpr := D + '\' + Nombre + '.dpr';
  T := TalCual(Dpr);
  var I := T.IndexOf(#10'begin');
  if Cuerpo <> '' then
    T := Copy(T, 1, I + 1) + Antes + 'begin'#13#10 + Cuerpo + 'end.'#13#10
  else
    T := Copy(T, 1, I + 1) + Antes + T.Substring(I + 1);
  if Uses_ <> '' then
    T := StringReplace(T, 'uses', Format('uses'#13#10'  %s,', [Uses_]), []);
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(T));
  Result := D + '\' + Nombre + '.dproj';
end;

function TBuildJuez125.Compila(const P: string; const Verbosidad: string = ''): TJson;
begin
  var A := Obj(['project', P, 'platform', 'Win64', 'config', 'Debug']);
  if Verbosidad <> '' then
    Anade(A, ['verbosity', Verbosidad]);
  Result := TJson.De(Llama('delphi_build', A, 180));
end;

function TBuildJuez125.Salida(const Nombre: string; const LasLineas: TArray<string>; Codigo: Integer): TJson;
begin
  var Cuerpo := '  DUnitX.Foo := 1;'#13#10 + string.Join('', Cada(LasLineas, function(X: string): string
begin
  Result := Format('  Writeln(''%s'');'#13#10, [X]);
end)) + Format('  System.ExitCode := %d;'#13#10, [Codigo]);
  Result := TJson.De(Llama('delphi_test', ['project', Consola(Nombre, Nombre, REC, Cuerpo)], 240));
end;

function TBuildJuez125.Suite(const Nombre: string; const Ruido: string; Fallos: Integer; Salida: Integer): TJson;
begin
  var Cuerpo := Format('  DUnitX.Foo := 1;'#13#10'  Writeln(''Tests Found   : 5'');'#13#10'  Writeln(''Tests Passed  : ' +
      '5'');'#13#10'  Writeln(''%s'');'#13#10'  Writeln(''Tests Found   : 5'');'#13#10'  Writeln(''Tests Passed  : ' +
      '%d'');'#13#10'  Writeln(''Tests Failed  : %d'');'#13#10'  Writeln(''Tests Errored : 0'');'#13#10'  ' +
      'System.ExitCode := %d;'#13#10, [Ruido, 5 - Fallos, Fallos, Salida]);
  Result := TJson.De(Llama('delphi_test', ['project', Consola(Nombre, Nombre, REC, Cuerpo)], 240));
end;

procedure TBuildJuez125.Mide;
var
  Codigo: Integer;
  J: TJson;
  V: string;
begin
  Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz, 'DELPHI_MCP_ALLOW_TESTS=1']);
  // el texto de un aviso no lo convierte en error
  var Mensajes := '{$MESSAGE WARN ''nota: error de prueba''}'#13#10'{$MESSAGE HINT ''otra: fatal de ' +
      'prueba''}'#13#10'{$MESSAGE ''plana: error x''}'#13#10;
  var P_2 := Consola('PMsg', 'Msg', Mensajes);
  for V in ['normal', 'verbose'] do
  begin
    J := Compila(P_2, V);
    Check(Format('%s: un aviso que dice ": error" no es un error', [V]), J['success'].Si and J['errors'].Vacia,
      Copy(J.Txt, 1, 500));
    var W := J['warnings'];
    var H := J['hints'];
    Check(Format('%s: va a warnings[], una vez', [V]), (Length(W.Lista) = 1) and W.Debe('[0]').Trae('W1054') and
      W.Debe('[0]').Trae('nota: error de prueba'), Copy(J.Txt, 1, 500));
    Check(Format('%s: los hints a hints[], una vez', [V]), (Length(H.Lista) = 2 + DeLaMaquina(H)) and
      (Length(LosQue(H.Textos, function(const X: string): Boolean
        begin
          Result := X.Contains('H1054');
        end)) = 2), Copy(J.Txt, 1, 500));
    Check(Format('%s: sin firstError', [V]), not J.Trae('firstError'), Copy(J.Txt, 1, 300));
    Check(Format('%s: ni repetidos en la cola', [V]), not J['outputTail'].Trae('W1054') and not J['outputTail'].Trae('H1054'),
      Cola(IfThen(J['outputTail'].Algo, J['outputTail'].Txt, ''), 400));
  end;
  J := Compila(P_2);
  Check('quiet: errors[] vacio y sin las otras listas', J['errors'].Vacia and not J.Trae('warnings') and
    not J.Trae('hints'), Copy(J.Txt, 1, 300));
  Check('quiet: nada de los avisos en la respuesta', not J.Txt.Contains('W1054') and not J.Txt.Contains('H1054'),
    Copy(J.Txt, 1, 300));
  // el nombre de la carpeta tampoco
  var A_2 := '{$MESSAGE WARN ''aviso normal''}'#13#10'{$MESSAGE HINT ''pista normal''}'#13#10;
  P_2 := Consola('PCarp', 'Mi error Ejemplo', A_2);
  for V in ['normal', 'verbose'] do
  begin
    J := Compila(P_2, V);
    Check(Format('carpeta con " error E", %s: ningun error', [V]), J['success'].Si and J['errors'].Vacia,
      Copy(J.Txt, 1, 400));
    Check(Format('carpeta con " error E", %s: el aviso y el hint, solos', [V]), (Length(J['warnings'].Lista) = 1) and
      (Length(J['hints'].Lista) = 1 + DeLaMaquina(J['hints'])), Copy(J.Txt, 1, 400));
  end;
  P_2 := Consola('QCarp', 'Mi warning Wizard', A_2);
  J := Compila(P_2, 'verbose');
  Check('carpeta con " warning W", verbose: un aviso y un hint', (Length(J['warnings'].Lista) = 1) and
    (Length(J['hints'].Lista) = 1 + DeLaMaquina(J['hints'])), Copy(J.Txt, 1, 400));
  // la casa del servidor no se ve
  Check('verbose: la linea de msbuild no ensena donde deja sus logs', not J.Txt.ToLower.Contains('logfile') and
    not J.Txt.ToLower.Contains('flp'), Copy(J.Txt, 1, 400));
  var Casa := LosQue(Debajo(Base, True), function(const Ruta: string): Boolean
begin
  Result := (ExtractFileName(Ruta) = 'build-logs');
end);
  Check('sus logs viven en la casa del servidor', Length(Casa) = 1, Junta(Casa));
  Check('...y no quedan', not Alguno(Casa, function(const C: string): Boolean
begin
  Result := Debajo(C) <> nil;
end), Junta(Casa));
  // un error de verdad, sigue siendo error; una unidad que falta, tambien
  P_2 := Consola('PErr', 'Err', '', '  NoExiste := 1;'#13#10);
  J := Compila(P_2, 'quiet');
  Check('E2003 en errors[] y en firstError', J['success'].No and (Length(J['errors'].Lista) = 1) and
    J.Debe('errors').Debe('[0]').Trae('E2003') and J['firstError'].Trae('E2003'), Copy(J.Txt, 1, 400));
  Check('la ruta del .dproj fuera de la linea', not J.Debe('errors').Debe('[0]').Trae('.dproj'),
    J.Debe('errors').Debe('[0]').Txt);
  P_2 := Consola('PFat', 'Fat', '', '', 'UnidadQueNoExiste');
  J := Compila(P_2, 'quiet');
  Check('F2613 en errors[] y en missingUnits', J['success'].No and
    Alguno(J['errors'].Textos, function(const E: string): Boolean
begin
  Result := E.Contains('F2613');
end) and Alguno(J['missingUnits'].Lista, function(const M: TJson): Boolean
begin
  Result := (M['unit'].Txt = 'UnidadQueNoExiste');
end), Copy(J.Txt, 1, 500));
  // el codigo de un fallo es el del compilador: el nombre de la carpeta no reintenta el build
  P_2 := Consola('PBloq', 'F2039Demo', '', '  NoExiste := 1;'#13#10);
  J := Compila(P_2, 'normal');
  // su E2003, no otro fallo (revisor de baterias de la 1.27)
  Check('un E2003 en una carpeta F2039Demo: sin reintentos ni nota de binario abierto', J['success'].No and
    Alguno(J['errors'].Textos, function(const E: string): Boolean
begin
  Result := E.Contains('E2003');
end) and not J.Trae('lockedRetries') and not J.Trae('lockedOutputNote'), Copy(J.Txt, 1, 400));
  // lo que no es ASCII, tal cual lo dijo dcc
  P_2 := Consola('PAcc', 'Acc', '{$MESSAGE WARN ''año y acción''}'#13#10);
  J := Compila(P_2, 'normal');
  Check('un aviso con acentos llega con sus acentos', Alguno(J['warnings'].Textos, function(const W: string): Boolean
begin
  Result := W.Contains('año y acción');
end), Copy(J.Txt, 1, 400));
  // DUnitX: su resumen es el ultimo, no el primero que escriba un test. Y no cierra la salida: detras van sus bloques, con el
  // Message de cada test (DUnitX.Loggers.Console)
  REC := 'var'#13#10'  DUnitX: record Foo: Integer end;'#13#10;
  J := Salida('MsgRojo', Resumen(4, 1) +
    ['', 'Failing Tests', '', '  T.UnTest', '  Message: Expected Tests Failed : 0', ''], 0);
  Check('DUnitX: el Message de un test rojo no es la cuenta, y una suite roja no sale verde', (J['result'].Txt = 'fail') and
    (J['failed'].Num = 1) and (J['passed'].Num = 4), Copy(J.Txt, 1, 400));
  Check('...y el fallo sale en failures, con su mensaje', Alguno(J['failures'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('T.UnTest') and X.Contains('Expected');
end), Copy(J.Txt, 1, 400));
  J := Salida('RuidoBloque', ['Failing Tests', 'esto lo escribio un test'] +
    Resumen(5, 0), 0);
  Check('DUnitX: un test que escribe "Failing Tests" antes del resumen no llena failures', (J['result'].Txt = 'pass') and
    J['failures'].Vacia, Copy(J.Txt, 1, 400));
  J := Suite('Ruido7Verde', 'Tests Failed : 7', 0, 0);
  Check('DUnitX: verde aunque un test escriba "Tests Failed : 7"', (J['result'].Txt = 'pass') and (J['failed'].Num = 0) and
    (J['passed'].Num = 5), Copy(J.Txt, 1, 400));
  J := Suite('Ruido0Rojo', 'Tests Failed : 0', 1, 1);
  Check('DUnitX: rojo con su cuenta aunque un test escriba "Tests Failed : 0"', (J['result'].Txt = 'fail') and
    (J['failed'].Num = 1) and (J['passed'].Num = 4), Copy(J.Txt, 1, 400));
  // F16 de la auditoria externa de la 1.35 (GPT Astra 6.3): con un runner que SALE CON 0 teniendo fallos, (1) un resumen a
  // medias con un error explicito y sin Failed, y (2) un resumen completo seguido de un Message cuya segunda linea parece una
  // cuenta. Las dos salian pass; la salida 1, de control
  for Codigo in [0, 1] do
  begin
    J := Salida(Format('ErroredSolo%d', [Codigo]), ['Tests Found   : 1', 'Tests Passed  : 0', 'Tests Errored : 1'], Codigo);
    Check(Format('F16-1 resumen sin Failed con Tests Errored : 1 (salida %d): fail y errored=1 (ROJO contra la 1.35.0: ' +
        'con salida 0 daba pass; con 1, fail sin errored)', [Codigo]), (J['result'].Txt = 'fail') and (J['errored'].Num = 1),
      Copy(J.Txt, 1, 400));
    J := Salida(Format('MsgCuenta%d', [Codigo]), Resumen(0, 1) + ['', 'Failing Tests', '', '  T.Caso', '  Message: primera linea', 'Tests Failed  : 0',
      ''], Codigo);
    Check(Format('F16-2 resumen completo y un Message con "Tests Failed  : 0" (salida %d): fail, con las cuentas del ' +
        'resumen (ROJO contra la 1.35.0: con salida 0 daba pass; con 1, fail sin las cuentas)', [Codigo]),
      (J['result'].Txt = 'fail') and (J['failed'].Num = 1) and (J['total'].Num = 5), Copy(J.Txt, 1, 400));
  end;
  // D05 de la auditoria diferencial de la 1.36.0 (GPT Astra 6.3): un resumen PARTIDO (Failed 0, una linea en blanco o un
  // separador, Errored 1) daba fail en la 1.35.0 y pass en la 1.36.0 con salida 0: el arreglo de F16 tomaba las cuentas bloque
  // a bloque y un bloque con solo Errored no contaba. Y la fila 4 de su modelo: dos lineas de un Message con Found y Failed
  // pasaban por el resumen y desplazaban al de verdad (de antes de la 1.36)
  var Partido: TArray<string> := ['Tests Found   : 1', 'Tests Passed  : 0', 'Tests Failed  : 0'];
  var LosSep1: TArray<string> := ['', '', '-----'];
  var LosCodigo1: TArray<Integer> := [0, 1, 0];
  for var N1 := 0 to 2 do
  begin
    var Sep := LosSep1[N1];
    Codigo := LosCodigo1[N1];
    J := Salida(Format('Partido%s%d', [IfThen((Sep <> ''), 'Sep', ''), Codigo]), Partido + [Sep, 'Tests Errored : 1'], Codigo);
    Check(Format('D05 resumen partido por %s (salida %d): fail por las cuentas, errored=1, failed=0, total=1 (ROJO ' +
        'contra la 1.36.0: con salida 0 daba pass; con 1, errored=0)',
      [IfThen((Sep <> ''), 'un separador', 'una linea en blanco'), Codigo]), (J['result'].Txt = 'fail') and
      (J['errored'].Num = 1) and (J['failed'].Num = 0) and (J['total'].Num = 1) and (J['verdictFrom'].Txt = 'counts'),
      Copy(J.Txt, 1, 400));
  end;
  for Codigo in [0, 1] do
  begin
    J := Salida(Format('MsgResumen%d', [Codigo]), Resumen(4, 1) + ['', 'Failing Tests', '', '  T.Caso', '  Message: primera linea', 'Tests Found   : 1',
      'Tests Failed  : 0', ''], Codigo);
    Check(Format('D05 fila 4: un Message con "Tests Found : 1" y "Tests Failed : 0" no desplaza al resumen (salida %d): ' +
        'fail con sus cuentas (ROJO contra la 1.36.0: con salida 0 daba pass; con 1, sin sus cuentas)', [Codigo]),
      (J['result'].Txt = 'fail') and (J['failed'].Num = 1) and (J['passed'].Num = 4) and (J['total'].Num = 5),
      Copy(J.Txt, 1, 400));
  end;
  // ...y lo mismo en el bloque de las fugas, que el logger escribe detras de una suite VERDE
  J := Salida('MsgFuga', Resumen(5, 0) +
    ['', 'Tests With Memory Leak', '', '  T.Fuga', '  Message: primera linea', 'Tests Found   : 1', 'Tests Failed  : 1', ''],
    0);
  Check('D05: el Message de una fuga que parece un resumen no pone roja una suite verde (ROJO contra la 1.36.0)',
    (J['result'].Txt = 'pass') and (J['failed'].Num = 0) and (J['passed'].Num = 5) and (J['total'].Num = 5),
    Copy(J.Txt, 1, 400));
end;

initialization
  Apunta('build_juez_125', 'build judge 1.25 battery', TBuildJuez125);

end.
