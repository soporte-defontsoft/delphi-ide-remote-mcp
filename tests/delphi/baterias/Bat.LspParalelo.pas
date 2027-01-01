unit Bat.LspParalelo;

{ E2E battery (1.7.7): two engines that start TOGETHER do not take each
  other's pipes.

  Every child the server launches with redirected output inherits handles
  (CreateProcess, bInheritHandles=True), and the pipe ends made for a child are
  inheritable from CreatePipe until the parent closes its copy. Two launches
  that overlapped, and the second child kept the write end of the first one's
  output. Nobody noticed while an engine was only ever stopped when the server
  stopped. Since 1.7.7 the server stops the engines of a folder before it takes
  the folder away, in a request thread that holds the global write lock: the
  stopped engine's reader never saw the end of its pipe, the stop did not
  return, and the delete hung - and with it every writer of the server.

  Measured 2026-09-29 against the first build of the fix: the delete hung in the
  fourth round of this same scenario, twice out of two runs, and came back the
  moment the OTHER engine was killed from outside. It needs the server over HTTP
  (one thread per request): over stdio the calls come one at a time.

    P1  N rounds: two cold projects, hover and diagnostics of both in PARALLEL
        (four engines starting together), then the first project's folder is
        deleted: the delete answers in seconds and the folder is gone
        ...and none of the parallel calls COLLIDES (a guard, not a
        measure: with two first requests per project the collision below is
        rare, and this check passed with the fix taken out)
    P5  SIX first requests at once on the SAME cold project: none collides.
        They all found no fabricated settings and all wrote the same file;
        the ones that lost answered SYS-027, "Cannot create file" (measured
        in the 1.7.6 binary). Now there is one fabrication at a time. A
        GUARD too: over HTTP the requests do not arrive together enough, and
        this check passed with the fabrication of 1.7.6 put back. The measure
        is the unit test LspTests.Motor.TFabricaTests (eight threads leaving
        at once, forty rounds: red in the second round without the fix)
    P2  after the rounds the server still answers, to a read and to a write
    P4  releasing and taking away are ONE thing: the folder is deleted while
        another agent's FIRST hover is still building its engine - the delete
        waits for that engine, no engine of that round stays, and the hover
        gets its answer or is told why not. The delete leaves at several
        moments of the build, and at least ONE of them has to catch the engine
        half built (the hover is then told LSP-032 or LSP-033): a round where
        the hover won, or came late, is D3 again and measures nothing of this
        (then the battery says so in a NOTE: it is a matter of timing, not
        of the server)
    P6  a diagnostics in flight when git stops its engine is told LSP-033,
        and REPEATED - what LSP-033 says to do - it answers. What the session
        knew of the dead client's documents stayed for the next client of the
        same project: the text of the lint in flight was "the one being
        linted", nothing was sent to the new engine, and the answer was "in
        progress" after 40 s, every time (measured with the cleanup skipped).
        Now what is known of a client's documents is the client's own and goes
        with it (TSessionClient): there is nothing left to clean
    P7  an engine that STOPS READING keeps the requests of its own project,
        and nobody else's: with one engine suspended and two requests of its
        project waiting for it, the other project answers as ever, and the
        folder of the first one is deleted - the ones that waited are told
        LSP-033. The session had one lock for everything, held while an engine
        was written to (fourth review of 1.7.7: it was read, and a probe
        measured it)
    P8  an engine stopped under OTHER agents' requests in flight ends clean
        (exit code 0). With its input just closed while a request was in
        flight it died of an access violation inside the compiler (measured
        2026-09-30 with the engine launched by hand: 8 of 8 with a definition
        in flight, 0 of 8 twenty milliseconds after sending it; 1,645 such
        crashes in the machine's event log in eight days). Now the engine is
        asked to `shutdown` first
    P9  an engine runs in the no-dialog error mode although the server does
        not: the mode is set ON the engine when it is created, not inherited.
        The server is launched here by a parent in mode 0 and put to 0 from
        outside at that moment (its own mode does not stay where it is put:
        measured here, set to 3 at start-up it read 1 after the phases above)
    P10 the same for what the RUNNER launches (msbuild, git, a test
        executable): a test program that prints its own error mode, run with
        delphi_test
    P3  with the server gone, none of its engines stays alive: an engine that
        holds another one's pipe keeps it from seeing that the server left

  De tests\python\test_lsp_paralelo.py. }

interface

implementation

uses
  System.Math, System.Generics.Collections, System.SysUtils, System.JSON, Winapi.Windows, Bat.Maquina, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes,
    Bat.Prueba, Lsp.Texts;


{$TEXTBLOCK LF}

const
  RONDAS = 8;
  { Segundos: un borrado sano tarda menos de uno; colgado, no vuelve. Por encima de lo que el servidor puede tardar SIN estar colgado: parar los motores
    (20, todos a la vez: 1 de esperar su respuesta a shutdown, 16 de la parada y 3 del hilo que pregunto), esperar a los que se construyen (6) y lo suyo. }
  TOPE = 30;
  TOKEN = 'test-token-paralelo';
  PROGRAMA_MODO = '''
    program ModoTest;

    {$APPTYPE CONSOLE}

    uses
      Winapi.Windows;

    begin
      Writeln('PASS modo=', GetErrorMode);
    end.

    ''';

type
  { Una peticion de las que van a la vez: con que nombre se cuenta, a que tool y con que. }
  TPeticion = record
    Clave, Tool: string;
    Args: TJson;
  end;

  TLspParalelo = class(TPrueba)
  strict private
    Puerto: Integer;
    Servidor: TServidorHttp;
    Uno: THttp;
    Averia: string; // el servidor no contesta: lo de despues no se mide
    ModoDelLanzador: DWORD;
    function Otro(APlazo: Integer = 200): THttp;
    function Motores: TArray<Integer>;
    { Todas a la vez, cada una con SU sesion: son agentes distintos. Lo que contesta cada una, por su orden. }
    function ALaVezTodas(const APeticiones: TArray<TPeticion>): TArray<string>;
    { delphi_delete de esa carpeta por otro agente: lo que contesta y lo que tarda. }
    function Borrala(const ACarpeta: string; out ATarda: Double): string;
    function Proyecto(const ANombre: string; const AClase: string = 'project-vcl'): string;
    { Un hover del proyecto hasta que su motor conteste de verdad. }
    function Calienta(const ADpr: string): Boolean;
    procedure P1;
    procedure P5;
    procedure P4;
    procedure P6;
    procedure P7;
    procedure P8;
    procedure P9;
    procedure P10;
    procedure P2;
    procedure P3;
  public
    procedure Mide; override;
  end;

function NtQueryInformationProcess(AProceso: THandle; AClase: Integer; AInfo: Pointer; ATam: ULONG; ADevuelto: PULONG): LongInt; stdcall;
  external 'ntdll.dll';
function NtSetInformationProcess(AProceso: THandle; AClase: Integer; AInfo: Pointer; ATam: ULONG): LongInt; stdcall; external 'ntdll.dll';

const
  ProcessDefaultHardErrorMode = 12;
  SIN_CUADRO = 2; // SEM_NOGPFAULTERRORBOX

{ El modo de error de OTRO proceso, leido desde fuera (el nucleo guarda el bit 1 al reves); -1 si no se deja leer. }
function ModoDeError(APid: Integer): Integer;
var
  V: ULONG;
begin
  Result := -1;
  var H := OpenProcess($1000 {PROCESS_QUERY_LIMITED_INFORMATION}, False, APid);
  if H = 0 then
    Exit;
  V := 0;
  if NtQueryInformationProcess(H, ProcessDefaultHardErrorMode, @V, SizeOf(V), nil) = 0 then
    Result := V xor 1;
  CloseHandle(H);
end;

{ ANDAMIO: el modo de error de OTRO proceso, puesto desde fuera. Lo que un hijo HEREDA es el modo de su padre en el momento de nacer. }
function FuerzaModo(APid: Integer; AModo: ULONG): Boolean;
begin
  var H := OpenProcess(PROCESS_SET_INFORMATION, False, APid);
  if H = 0 then
    Exit(False);
  var V := AModo xor 1;
  Result := NtSetInformationProcess(H, ProcessDefaultHardErrorMode, @V, SizeOf(V)) = 0;
  CloseHandle(H);
end;

{ Leido, y SIN la mascara: quien nazca de el heredando su modo pasaria, al caerse, por el informe de errores. }
function ConCuadro(AModo: Integer): Boolean;
begin
  Result := (AModo >= 0) and (AModo and SIN_CUADRO = 0);
end;

function Caliente(const AResp: string): Boolean;
begin
  Result := AResp.Contains('TApplication');
end;

{ SOLO el choque al fabricar la configuracion, o una peticion que no vuelve: la negativa prevista de un motor frio (LSP-025, "warming up, repeat") no es de
  estos checks, y los ponia rojos. }
function Choca(const AResp: string): Boolean;
begin
  Result := AResp.StartsWith('EXCEPCION') or Es(AResp, SR_FICHERO_OCUPADO_FMT) or AResp.Contains('Cannot create file') or (AResp = SIN_RESPUESTA);
end;

function Corto(const AResp: string; ALargo: Integer): string;
begin
  Result := Copy(string.Join(' ', Palabras(AResp)), 1, ALargo);
end;

function Pregunta(const AClave, ATool: string; const AArgs: array of const): TPeticion;
begin
  Result.Clave := AClave;
  Result.Tool := ATool;
  Result.Args := Dic(AArgs);
end;

{ Lo que contesta, o 'EXCEPCION ...'. }
function Tira(ACliente: THttp; const ATool: string; const AArgs: TJson): string;
begin
  try
    Result := ACliente.Call(ATool, TJSONObject(AArgs.Copia));
  except
    on E: Exception do
      Result := 'EXCEPCION ' + E.ClassName + ': ' + E.Message;
  end;
end;

function TLspParalelo.Otro(APlazo: Integer): THttp;
begin
  Result := Cliente(Puerto, TOKEN, APlazo, 'paralelo');
end;

function TLspParalelo.Motores: TArray<Integer>;
begin
  Result := HijosDe(Servidor.Pid, 'DelphiLSP.exe');
end;

function TLspParalelo.ALaVezTodas(const APeticiones: TArray<TPeticion>): TArray<string>;
var
  Dicho: TArray<string>;
  Suyos: TArray<THttp>;
begin
  SetLength(Dicho, Length(APeticiones));
  SetLength(Suyos, Length(APeticiones));
  for var I := 0 to High(Suyos) do
    Suyos[I] := Otro;
  var Hilos := EnHilos(Length(APeticiones), procedure(I: Integer)
    begin
      Dicho[I] := Tira(Suyos[I], APeticiones[I].Tool, APeticiones[I].Args);
    end);
  for var H in Hilos do
    H.Start;
  for var H in Hilos do
    H.Espera;
  Result := Dicho;
end;

function TLspParalelo.Borrala(const ACarpeta: string; out ATarda: Double): string;
begin
  var T0 := Segundos;
  try
    Result := Tira(Otro(TOPE), 'delphi_delete', Dic(['path', ACarpeta]));
  except
    on E: Exception do
      Result := 'EXCEPCION ' + E.ClassName + ': ' + E.Message;
  end;
  ATarda := Segundos - T0;
end;

function TLspParalelo.Proyecto(const ANombre, AClase: string): string;
begin
  Result := Base + '\' + ANombre;
  Uno.Call('delphi_create', ['kind', AClase, 'name', ANombre, 'dir', Result]);
end;

function TLspParalelo.Calienta(const ADpr: string): Boolean;
begin
  for var I := 1 to 6 do
  begin
    if Caliente(Uno.Call('delphi_hover', ['path', ADpr, 'line', 9, 'character', 4])) then
      Exit(True);
    Sleep(2000);
  end;
  Result := False;
end;

{ Cada paso, un metodo: con el servidor COLGADO en P1 los pasos siguientes le llamaban igual, la bateria reventaba y no llegaba ni a P2 ni a P3 (medido
  contra la primera version del arreglo; tercera revision de la 1.7.7). }
procedure TLspParalelo.Mide;
begin
  Puerto := PuertoLibre;
  EscribeDos(ExtractFilePath(Exe) + 'settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10'Roots=%s'#10 +
    'AllowTests=1'#10, [Puerto, TOKEN, Base]));
  // El servidor nace con el modo de error de quien lo lanza. Aqui se le lanza en el 0 (con informe de caida y con cuadro), que no es el de esta bateria:
  // asi ni el ni lo que lance HEREDAN el modo sin cuadro, y P9 y P10 miden que a cada hijo se le fija
  var Modo := SetErrorMode(0);
  try
    ModoDelLanzador := GetErrorMode;
    Servidor := ArrancaHttp(Puerto, nil, '', True);
  finally
    SetErrorMode(Modo);
  end;
  try
    Uno := Otro;
  except
    on E: Exception do
      Averia := 'el servidor no abre sesion: ' + E.Message;
  end;
  var Pasos: TArray<TProc> := [P1, P5, P4, P6, P7, P8, P9, P10];
  var Nombres_: TArray<string> := ['P1', 'P5', 'P4', 'P6', 'P7', 'P8', 'P9', 'P10'];
  for var I := 0 to High(Pasos) do
  begin
    if Averia <> '' then
    begin
      Writeln(Format('NOTA: %s no se mide: el servidor no contesta (%s)', [Nombres_[I], Copy(Averia, 1, 80)]));
      Continue;
    end;
    try
      Pasos[I]();
    except
      on E: Exception do
      begin
        Averia := Format('%s: %s: %s', [Nombres_[I], E.ClassName, E.Message]);
        Check(Nombres_[I] + ' acaba (el servidor contesta a todo lo que se le pide)', False, Averia);
      end;
    end;
  end;
  P2;
  P3;
end;

procedure TLspParalelo.P1;
begin
  var Peor := 0.0;
  var Frios := 0;
  var Negadas := '';
  var Colgados := '';
  for var Ronda := 1 to RONDAS do
  begin
    var A := Proyecto('A' + Ronda.ToString);
    var B := Proyecto('B' + Ronda.ToString);
    var Que: TArray<TPeticion> := [Pregunta('hA', 'delphi_hover', ['path', A + Format('\A%d.dpr', [Ronda]), 'line', 9, 'character', 4]),
      Pregunta('hB', 'delphi_hover', ['path', B + Format('\B%d.dpr', [Ronda]), 'line', 9, 'character', 4]),
      Pregunta('dA', 'delphi_diagnostics', ['path', A + '\UMain.pas']), Pregunta('dB', 'delphi_diagnostics', ['path', B + '\UMain.pas'])];
    var Dicho := ALaVezTodas(Que);
    // sin NINGUN motor que retenga A la ronda no mide nada. Por lo que RETIENE (el directorio de trabajo de los motores), no por lo que contestaron las
    // peticiones: un arranque en frio con cuatro motores a la vez puede dejar un hover sin respuesta con su motor ya dentro
    if MotoresEn(Servidor.Pid, A) = nil then
      Inc(Frios);
    for var I := 0 to High(Dicho) do
      if Choca(Dicho[I]) then
        Negadas := Negadas + Format('ronda %d %s: %s | ', [Ronda, Que[I].Clave, Corto(Dicho[I], 110)]);
    var Tarda: Double;
    var R := Borrala(A, Tarda);
    Peor := Max(Peor, Tarda);
    if not (Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(A)) then
    begin
      Colgados := Format('ronda %d (%.1f s): %s', [Ronda, Tarda, Corto(R, 120)]);
      Averia := Colgados; // un servidor colgado no da mas rondas: lo dice P2
      Break;
    end;
  end;
  Check(Format('P1 %d rondas de cuatro motores arrancando A LA VEZ: el borrado de la carpeta vuelve siempre (peor: %.1f s)', [RONDAS, Peor]),
    (Colgados = '') and (Peor < TOPE), Colgados);
  Check('P1 ...y en todas habia un motor que RETENIA la carpeta que se borro (si no, no mide)', Frios = 0, Format('rondas sin motor en A: %d', [Frios]));
  // GUARDA (la cabecera): sin el arreglo de la fabricacion tambien salia verde; la medida es LspTests.Motor.TFabricaTests.FabricarALaVezNoChoca
  Check(Format('P1 (guarda) ...y ninguna de las %d peticiones en paralelo choco al fabricar la configuracion (SYS-027)', [4 * RONDAS]), Negadas = '',
    Copy(Negadas, 1, 600));
end;

{ Seis PRIMERAS peticiones a la vez sobre el mismo proyecto frio. }
procedure TLspParalelo.P5;
begin
  var Chocan := '';
  for var I := 1 to 4 do
  begin
    var F := Proyecto('F' + I.ToString);
    var Dpr := F + Format('\F%d.dpr', [I]);
    var Pas := F + '\UMain.pas';
    var Que: TArray<TPeticion> := [Pregunta('hover', 'delphi_hover', ['path', Dpr, 'line', 9, 'character', 4]),
      Pregunta('definition', 'delphi_definition', ['path', Dpr, 'line', 9, 'character', 4]),
      Pregunta('completion', 'delphi_completion', ['path', Dpr, 'line', 9, 'character', 14]),
      Pregunta('signature', 'delphi_signature', ['path', Dpr, 'line', 11, 'character', 25]), Pregunta('symbols', 'delphi_symbols', ['path', Pas]),
      Pregunta('diagnostics', 'delphi_diagnostics', ['path', Pas])];
    var Dicho := ALaVezTodas(Que);
    for var J := 0 to High(Dicho) do
      if Choca(Dicho[J]) then
        Chocan := Chocan + Format('F%d %s: %s | ', [I, Que[J].Clave, Corto(Dicho[J], 110)]);
  end;
  // GUARDA (la cabecera): con la fabricacion de la 1.7.6 tambien salia verde; la medida es LspTests.Motor.TFabricaTests.FabricarALaVezNoChoca
  Check('P5 (guarda) seis PRIMERAS peticiones a la vez sobre el mismo proyecto frio, cuatro veces: ninguna choca', Chocan = '', Copy(Chocan, 1, 600));
end;

{ El primer hover de otro agente, con el motor A MEDIO construir. }
procedure TLspParalelo.P4;
begin
  var Sueltos := '';
  var Dichos := '';
  var AMedias := 0;
  for var I := 1 to 6 do
  begin
    var X := Proyecto('X' + I.ToString);
    var Habia := Motores;
    var Suyo := Otro;
    var Dicho := '';
    var Args := Dic(['path', X + Format('\X%d.dpr', [I]), 'line', 9, 'character', 4]);
    var H := EnHilo(procedure
      begin
        Dicho := Tira(Suyo, 'delphi_hover', Args);
      end);
    H.Start;
    Sleep(300 * I); // el motor tarda 2-3 s en estar: se le pilla a medias
    var Tarda: Double;
    var R := Borrala(X, Tarda);
    H.Espera;
    // los motores NUEVOS de la ronda (por su pid: que otro se vaya entre las dos cuentas no tapa uno que se quede). Uno parado tarda un momento en SALIR: se
    // le espera, con tope (era medio segundo fijo); uno que se queda sigue ahi al acabarse el tope
    var Fin := Segundos + TOPE;
    var Nuevos: TArray<Integer>;
    repeat
      Nuevos := nil;
      for var M in Motores do
        if TArray.IndexOf<Integer>(Habia, M) < 0 then
          Nuevos := Nuevos + [M];
      if Nuevos <> nil then
        Sleep(250);
    until (Nuevos = nil) or (Segundos >= Fin);
    var Pillado := Es(Dicho, SR_LSP_FOLDER_LEAVING_FMT) or Es(Dicho, SR_LSP_ENGINE_STOPPED);
    var NoEsta := Es(Dicho, SR_LSP_NO_FILE_FMT);
    Inc(AMedias, Ord(Pillado));
    Dichos := Dichos + (if Pillado then 'LSP-032/033' else if Caliente(Dicho) then 'contesto' else if NoEsta then 'no esta' else 'OTRA COSA') + ', ';
    if not (Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(X) and (Nuevos = nil) and (Pillado or Caliente(Dicho) or NoEsta)) then
      Sueltos := Sueltos + Format('X%d: motores nuevos %s | delete: %s | hover: %s || ', [I, Pids(Nuevos), Corto(R, 90), Corto(Dicho, 110)]);
  end;
  // que una ronda pille al motor A MEDIAS es cosa de tiempos, no del servidor: con ninguna, la bateria dice que no midio (NOTA), y no pasa en verde por lo
  // que mide D3
  if AMedias > 0 then
    Check(Format('P4 borrar la carpeta con el motor de OTRO agente a medio construir (%d de 6 rondas lo pillaron a medias): se borra, no queda ningun ' +
      'motor de la ronda y el hover sabe a que atenerse', [AMedias]), Sueltos = '', Copy(Sueltos, 1, 900))
  else
  begin
    Writeln(Format('NOTA: P4 no se mide: ninguna de las seis rondas pillo al motor a medio construir (%s)', [Dichos]));
    if Sueltos <> '' then
      Check('P4 (sin motor a medias) la carpeta se borra y no queda ningun motor de la ronda', False, Copy(Sueltos, 1, 900));
  end;
end;

{ Un diagnostics EN VUELO cuando git para su motor; y repetido. }
procedure TLspParalelo.P6;
const
  RETRASOS: array [1 .. 6] of Integer = (50, 150, 300, 20, 500, 100);
begin
  var Rp := Base + '\repo6';
  var P6_ := Rp + '\Seis';
  var Pas6 := P6_ + '\UMain.pas';
  Uno.Call('delphi_create', ['kind', 'project-vcl', 'name', 'Seis', 'dir', P6_]);
  // 1.19.0: sin args; cada comando con sus campos
  Uno.Call('delphi_git', ['repo', Rp, 'command', 'init']);
  Uno.Call('delphi_git', ['repo', Rp, 'command', 'config', 'name', 'user.name', 'message', 'p6']);
  Uno.Call('delphi_git', ['repo', Rp, 'command', 'config', 'name', 'user.email', 'message', 'p6@example.com']);
  Uno.Call('delphi_git', ['repo', Rp, 'command', 'add', 'paths', Lista(['.'])]);
  Uno.Call('delphi_git', ['repo', Rp, 'command', 'commit', 'message', 'base']);
  var Esta := '';
  for var L in Lineas(Uno.Call('delphi_git', ['repo', Rp, 'command', 'branch'])) do
    if (Esta = '') and L.StartsWith('*') then
      Esta := Palabras(L)[1];
  Uno.Call('delphi_git', ['repo', Rp, 'command', 'switch', 'branch', 'gemela', 'create', True]);
  var D1 := Uno.Call('delphi_diagnostics', ['path', Pas6]);
  var Cazado := False;
  var Repetido := '';
  var Tarda := 0.0;
  for var Intento := 1 to 6 do
  begin
    Agrega(Pas6, #13#10 + Format('// cambio %d', [Intento]) + #13#10);
    var Suyo := Otro;
    var ElDeGit := Otro;
    var Dicho := '';
    var H := EnHilo(procedure
      begin
        Dicho := Tira(Suyo, 'delphi_diagnostics', Dic(['path', Pas6]));
      end);
    H.Start;
    Sleep(RETRASOS[Intento]);
    ElDeGit.Call('delphi_git', ['repo', Rp, 'command', 'switch', 'branch', IfThen(Intento mod 2 = 0, 'gemela', Esta)]);
    H.Espera;
    if Es(Dicho, SR_LSP_ENGINE_STOPPED) then
    begin
      Cazado := True;
      var T0 := Segundos;
      Repetido := Otro(60).Call('delphi_diagnostics', ['path', Pas6]);
      Tarda := Segundos - T0;
      Break;
    end;
  end;
  if not Cazado then
  begin
    Writeln('NOTA: P6 no se mide: en seis intentos ningun diagnostics estaba en vuelo cuando git paro su motor');
    Exit;
  end;
  // el limite, del fuente (era 20 s a mano): lo que delphi_diagnostics espera antes de contestar "in progress" (DIAG_WAIT_MS), que es lo que contestaba el
  // repetido con el bug
  var Espera := EnteroDelFuente('Server/Mcp.Tools.DelphiExtra.pas', 'DIAG_WAIT_MS') / 1000;
  Check(Format('P6 un diagnostics en vuelo cuando git para su motor recibe LSP-033, y REPETIDO contesta (%.1f s; se quedaba en "in progress" a los %g)',
    [Tarda, Espera]), D1.Contains('"errors"') and Repetido.Contains('"errors"') and (Tarda < Espera), Corto(Repetido, 160));
end;

{ Un motor que DEJA DE LEER retiene lo de su proyecto, y a nadie mas. }
procedure TLspParalelo.P7;
begin
  var S := Proyecto('Sordo');
  var O := Proyecto('Oye');
  var Grande := S + '\Grande.pas'; // no cabe en la tuberia del motor
  var Relleno := '';
  for var I := 0 to 3999 do
    Relleno := Relleno + Format('// relleno %.6d para que no quepa en la tuberia'#10, [I]);
  EscribeDos(Grande, 'unit Grande;'#10#10'interface'#10#10'implementation'#10#10 + Relleno + #10'end.'#10);
  var DprS := S + '\Sordo.dpr';
  var DprO := O + '\Oye.dpr';
  var HS := '';
  var HO := '';
  var VivoSordo: Double;
  for var I := 1 to 6 do
  begin
    HS := Uno.Call('delphi_hover', ['path', DprS, 'line', 9, 'character', 4]);
    VivoSordo := Segundos; // lo ultimo que se le oyo al motor que va a dejar de leer
    HO := Uno.Call('delphi_hover', ['path', DprO, 'line', 9, 'character', 4]);
    if Caliente(HS) and Caliente(HO) then
      Break;
    Sleep(2000);
  end;
  var Sordos := MotoresEn(Servidor.Pid, S);
  var Parados := 0;
  // el motor sigue vivo y deja de leer su tuberia (andamio, no lo que se mide)
  for var M in Sordos do
    Inc(Parados, Ord(Suspende(M)));
  var Dicho: TArray<string>;
  SetLength(Dicho, 2);
  var Suyos: TArray<THttp> := [Otro, Otro];
  var Que: TArray<TPeticion> := [Pregunta('symbols', 'delphi_symbols', ['path', Grande]), Pregunta('hover', 'delphi_hover', ['path', DprS, 'line', 9,
    'character', 4])];
  var Hilos := EnHilos(2, procedure(I: Integer)
    begin
      Dicho[I] := Tira(Suyos[I], Que[I].Tool, Que[I].Args);
    end);
  for var H in Hilos do
  begin
    H.Start;
    Sleep(1000);
  end;
  Sleep(2000);
  var Esperan := Ord(Hilos[0].Vivo) + Ord(Hilos[1].Vivo);
  var TOtro := Segundos;
  var ElOtro := Tira(Otro(TOPE), 'delphi_hover', Dic(['path', DprO, 'line', 9, 'character', 4]));
  var TardaOtro := Segundos - TOtro;
  var Tarda: Double;
  var R := Borrala(S, Tarda);
  for var H in Hilos do
    H.Espera(TOPE);
  // un motor suspendido no sale solo: si el borrado no se lo llevo, aqui. Solo los que SIGUEN siendo de este servidor, mirados ahora: el pid de uno que ya se
  // fue puede ser ya el de otro proceso
  for var M in Motores do
    if TArray.IndexOf<Integer>(Sordos, M) >= 0 then
      MataAlHijo(M);
  var Todo := Corto('symbols: ' + Dicho[0], 120) + ' / ' + Corto('hover: ' + Dicho[1], 120);
  Check('P7 (preparacion) dos proyectos calientes, el motor de uno deja de leer y dos peticiones de ese proyecto se quedan esperandole', Caliente(HS) and
    Caliente(HO) and (Length(Sordos) = 1) and (Parados = 1) and (Esperan = 2), Format('motores %s, parados %d, esperando %d | %s', [Pids(Sordos), Parados,
    Esperan, Todo]));
  // el limite, del fuente (era 5 s a mano): retenido por el motor sordo, el otro proyecto esperaria a que el barrendero lo diera por colgado - LspHungMs sin
  // oirle, contados desde lo ultimo que se le oyo - o al plazo de su peticion: nunca antes de esto
  var Rescate := EnteroDelFuente('Server/Lsp.Session.pas', 'LspHungMs') / 1000 - (TOtro - VivoSordo);
  Check(Format('P7 con un motor que no lee, el OTRO proyecto contesta como siempre (%.1f s, antes de los %.1f en que el barrendero rescataria a uno ' +
    'retenido)', [TardaOtro, Rescate]), Caliente(ElOtro) and (TardaOtro < Rescate), Corto(ElOtro, 160));
  Check(Format('P7 ...y la carpeta del proyecto de ese motor se borra (%.1f s), y las que esperaban se enteran (LSP-033)', [Tarda]), Abre(R,
    SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(S) and (Tarda < TOPE) and Es(Dicho[0], SR_LSP_ENGINE_STOPPED) and Es(Dicho[1], SR_LSP_ENGINE_STOPPED),
    Corto(R, 100) + ' | ' + Todo);
end;

{ Lo que hay vivo en la maquina: cada DelphiLSP y cada DelphiLspMcp (nombre, pid, padre, segundos de CPU acumulados) y la carga de la CPU. P8 se cae a veces
  dentro de run_all y nunca solo (pendientes 1.11.0, punto 5; David, 3-oct-2026: 'le viene el problema de la ejecucion de otro test previo?'): un motor o un
  servidor que deja otra bateria y sigue trabajando es el sospechoso que se mira aqui. Solo diagnostico: si no se puede mirar, se dice y P8 sigue. }
function FotoDeProcesos: string;
begin
  try
    Result := Corto(Ejecuta(['powershell', '-NoProfile', '-Command', 'Get-CimInstance Win32_Process -Filter "Name=''DelphiLSP.exe'' or ' +
      'Name=''DelphiLspMcp.exe''" | ForEach-Object { "$($_.Name):$($_.ProcessId)<$($_.ParentProcessId)/$([math]::Round(($_.KernelModeTime+' +
      '$_.UserModeTime)/1e7,1))s" }; ''cpu='' + (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average + ''%'''], '', nil,
      60).Texto, 4000);
  except
    on E: Exception do
      Result := 'sin foto: ' + E.Message;
  end;
end;

type
  { Lo que contesto el servidor a uno que pregunta, y cuando. }
  TVista = record
    Cuando: Double;
    Dicho: string;
  end;

{ Parar un motor bajo las peticiones EN VUELO de otros agentes no lo tumba. }
procedure TLspParalelo.P8;
begin
  // la foto, EN UN HILO: hecha en linea (1-3 s de PowerShell) retrasaba P8, y con ella P8 salio verde tres vueltas seguidas (antes, 2 rojas de 6): el
  // instrumento no puede ser el reposo que esconde lo que mide
  var Foto := 'sin foto: no acabo en 60 s';
  var HiloFoto := EnHilo(procedure
    begin
      Foto := FotoDeProcesos;
    end);
  HiloFoto.Start;
  var Bien := True;
  var Resumen := '';
  var Codigos := '';
  var Cuantos := 0;
  var Limpios := 0;
  var SinParada := False;
  var Paradas := '';
  for var Ronda := 0 to 3 do
  begin
    var N := 'Vuelo' + Ronda.ToString;
    var D := Proyecto(N);
    var Dpr := D + '\' + N + '.dpr';
    var Cal := Calienta(Dpr);
    var Suyos := MotoresEn(Servidor.Pid, D);
    // un asa ANTES de pararlo, para leer despues con que codigo salio
    var Asas: TArray<THandle> := nil;
    for var M in Suyos do
      Asas := Asas + [OpenProcess($1000 or SYNCHRONIZE, False, M)];
    var Sigue := True;
    var ConSitio := 0;
    var Vistas: TArray<TArray<TVista>>;
    SetLength(Vistas, 3);
    var Preguntan: TArray<THttp> := [Otro(TOPE), Otro(TOPE), Otro(TOPE)];
    var Args := Dic(['path', Dpr, 'line', 9, 'character', 4]);
    var Hilos := EnHilos(3, procedure(I: Integer)
      begin
        while Sigue do
        begin
          var V: TVista;
          V.Dicho := Tira(Preguntan[I], 'delphi_definition', Args);
          V.Cuando := Segundos;
          Vistas[I] := Vistas[I] + [V];
          if V.Dicho.Contains('Vcl.Forms.pas') then
            AtomicIncrement(ConSitio);
        end;
      end);
    for var H in Hilos do
      H.Start;
    // hasta que contesten con un sitio (no un tiempo fijo: bajo carga la primera respuesta puede tardar), y un poco mas
    var Desde := Segundos;
    while (Segundos - Desde < 10) and (ConSitio = 0) do
      Sleep(50);
    Sleep(300); // los tres, preguntando: al parar hay alguna en vuelo
    var AlBorrar := Segundos;
    var Tarda: Double;
    var R := Borrala(D, Tarda);
    Sigue := False;
    for var H in Hilos do
      H.Espera(TOPE + 5);
    // TESTIGOS de que el motor estaba OCUPADO cuando se le paro: antes del borrado contestaba con un sitio, y a quien tenia la pregunta en vuelo se le dijo
    // que el motor se paro debajo (LSP-033)
    var Sitios := 0;
    var DeParada := 0;
    var Muestra := '';
    for var Unas in Vistas do
      for var V in Unas do
      begin
        Inc(Sitios, Ord((V.Cuando < AlBorrar) and V.Dicho.Contains('Vcl.Forms.pas')));
        Inc(DeParada, Ord(Es(V.Dicho, SR_LSP_ENGINE_STOPPED)));
        if Muestra = '' then
          Muestra := Corto(V.Dicho, 90);
      end;
    SinParada := SinParada or (DeParada = 0);
    Paradas := Paradas + DeParada.ToString + ' ';
    var ALaPapelera := Abre(R, SK_FILE_BORRADO_PAPELERA_FMT);
    Bien := Bien and (Length(Suyos) = 1) and Cal and (Sitios > 0) and ALaPapelera;
    // el borrado que NO fue a la papelera, DELANTE: run_all recorta la linea y el 9-oct-2026 se corto justo antes de el
    Resumen := IfThen(ALaPapelera, '', 'borrado que no fue a la papelera: ' + Corto(R, 300) + ' || ') + Resumen + Format('ronda %d: motores %d, caliente ' +
      '%s, con sitio antes de borrar %d, LSP-033 %d%s | ', [Ronda, Length(Suyos), BoolToStr(Cal, True), Sitios, DeParada, IfThen(Sitios = 0, ' (' +
      UnoUOtro(Muestra, 'ninguna respuesta') + ')')]);
    for var A in Asas do
      if A <> 0 then
      begin
        var C: DWORD := STILL_ACTIVE;
        WaitForSingleObject(A, 5000);
        GetExitCodeProcess(A, C);
        CloseHandle(A);
        Inc(Cuantos);
        Inc(Limpios, Ord(C = 0));
        Codigos := Codigos + Format('0x%x ', [C]);
      end;
  end;
  HiloFoto.Espera(60);
  Check('P8 (preparacion) cuatro rondas: un motor por proyecto, caliente y contestando con un sitio a los tres agentes que preguntan, y su carpeta se ' +
    'borra debajo', Bien and (Cuantos = 4), Resumen + ' codigos ' + Codigos + ' || al empezar P8: ' + Foto);
  if SinParada then
    Writeln(Format('NOTA: P8: en alguna ronda a ninguno de los que preguntaban se le dijo LSP-033 (%s por ronda): esa ronda pudo parar un motor sin nada ' +
      'en vuelo', [Paradas.Trim]));
  // el rojo se lleva lo que hace falta para medirlo (2-nov-2026: 0x1 en un run_all y limpio suelto, sin nada con que saber por que): los CODIGOS delante, si
  // el motor habia contestado a shutdown y lo que habia vivo (C10 del cierre de la 1.26)
  var Finales := LosQue(Lineas(RegistroDelServidor(ExtractFilePath(Exe) + 'logs')), function(const L: string): Boolean
    begin
      Result := L.Contains('lsp: ENGINE');
    end);
  Check('P8 un motor parado bajo las peticiones en vuelo de otros agentes sale LIMPIO (codigo 0): ni una violacion de acceso (0xc0000005) ni matado por ' +
    'no irse (1)', (Cuantos > 0) and (Limpios = Cuantos), 'codigos ' + Codigos + ' | ' + Cola(string.Join(' / ', Finales), 480) + ' | al empezar P8: ' +
    Foto);
end;

{ Al motor se le FIJA el modo de error sin cuadro al crearlo: no lo hereda. }
procedure TLspParalelo.P9;
begin
  var D := Proyecto('Modo');
  // ANDAMIO: el modo del servidor, puesto a 0 desde fuera justo antes de que arranque el motor. Lo que un hijo HEREDA es eso; si nace sin cuadro es porque se
  // le fija a el
  var Forzado := FuerzaModo(Servidor.Pid, 0);
  var Antes := ModoDeError(Servidor.Pid);
  Calienta(D + '\Modo.dpr');
  var Suyos := MotoresEn(Servidor.Pid, D);
  var Despues := ModoDeError(Servidor.Pid);
  var Motor := -1;
  if Length(Suyos) = 1 then
    Motor := ModoDeError(Suyos[0]);
  // El VALOR del modo del servidor no se afirma: deriva bajo carga en paralelo (medido aqui mismo el 30-sep-2026: puesto a 3 al arrancar, se leia 1 tras las
  // fases de arriba - alguien lo guarda y lo restaura sin exclusion). Se afirma que NO tiene la mascara 0x2, ni antes ni despues de que arranque el motor; y
  // que el motor SI: se le fijo a el
  Check('P9 con el servidor SIN el modo sin cuadro (puesto a 0 desde fuera en ese momento), el motor que arranca corre CON el (mascara 0x2, ' +
    'SEM_NOGPFAULTERRORBOX): se le fija a EL, y una caida suya no deja un dialogo esperando a nadie', Forzado and ConCuadro(Antes) and ConCuadro(Despues) and
    (Length(Suyos) = 1) and (Motor >= 0) and (Motor and SIN_CUADRO <> 0), Format('lanzador %d, servidor forzado a 0: %s (leido %d; despues %d), motores ' +
    '%s %d', [ModoDelLanzador, BoolToStr(Forzado, True), Antes, Despues, Pids(Suyos), Motor]));
end;

{ Lo que lanza el CORREDOR (msbuild, git, el ejecutable de unos tests) tambien nace sin cuadro: un programa de prueba dice su propio modo. }
procedure TLspParalelo.P10;
begin
  var Dpr := Proyecto('ModoTest', 'project-console') + '\ModoTest.dpr';
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(Crlf(PROGRAMA_MODO)));
  var Forzado := FuerzaModo(Servidor.Pid, 0);
  var Antes := ModoDeError(Servidor.Pid);
  var R := Uno.Call('delphi_test', ['command', 'run', 'project', Dpr], 300);
  var Despues := ModoDeError(Servidor.Pid);
  var Modo := StrToIntDef(PrimerGrupo(R, 'modo=(\d+)'), -1);
  Check('P10 con el servidor SIN el modo sin cuadro, el ejecutable de unos tests que lanza el corredor corre CON el (mascara 0x2): lo dice el mismo, con ' +
    'GetErrorMode', Forzado and ConCuadro(Antes) and ConCuadro(Despues) and (Modo >= 0) and (Modo and SIN_CUADRO = SIN_CUADRO), Format('servidor forzado ' +
    'a 0: %s (leido %d; despues %d), el programa dice modo=%d | %s', [BoolToStr(Forzado, True), Antes, Despues, Modo, Corto(R, 300)]));
end;

procedure TLspParalelo.P2;
begin
  var W := '';
  var E := '';
  try
    W := Tira(Otro(TOPE), 'delphi_workspace', Dic([]));
    E := Tira(Otro(TOPE), 'delphi_textedit', Dic(['path', Base + '\vivo.txt', 'create', True, 'content', 'vivo']));
  except
    on X: Exception do
      W := 'EXCEPCION ' + X.ClassName + ': ' + X.Message;
  end;
  Check('P2 tras las rondas el servidor sigue contestando: a una lectura y a una escritura', W.Contains('"roots"') and (E <> '') and not Fallo(E) and
    Existe(Base + '\vivo.txt'), Copy(W, 1, 80) + ' | ' + Copy(E, 1, 120));
end;

{ Sin servidor, cada motor ve cerrarse SU tuberia y se va. }
procedure TLspParalelo.P3;
begin
  var Habia := Motores;
  // la muerte DE VERDAD, no la parada ordenada, en la que TLspSession.Shutdown para los motores: P3 dejaba de medir que cada motor ve cerrarse su tuberia
  // (revisor de baterias de la 1.27)
  var Pid := Servidor.Pid;
  MataAlHijo(Pid);
  var T0 := Segundos;
  var Quedan := HijosDe(Pid, 'DelphiLSP.exe');
  while (Quedan <> nil) and (Segundos - T0 < 15) do
  begin
    Sleep(500);
    Quedan := HijosDe(Pid, 'DelphiLSP.exe');
  end;
  Check(Format('P3 sin el servidor no queda vivo ninguno de sus motores (habia %d)', [Length(Habia)]), (Habia <> nil) and (Quedan = nil), 'quedan ' +
    Pids(Quedan));
  // los que queden son de ESTE servidor (por su padre) y retienen su carpeta: la bateria no los deja en la maquina, tampoco cuando sale roja
  for var M in Quedan do
    MataAlHijo(M);
end;

initialization
  Apunta('lsp_paralelo', 'test_lsp_paralelo', TLspParalelo);

end.
