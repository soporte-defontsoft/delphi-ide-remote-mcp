unit Bat.Lanzador;

{ Lanza las baterias elegidas, cada una en SU proceso (este mismo programa, para una sola): una que se cuelga o revienta se
  apunta y se sigue con la siguiente. ACarriles, cuantas a la vez. }

interface

uses
  System.Classes;

{ Devuelve cuantas salieron rojas. }
function LanzaVarias(const ANombres: TArray<string>; ACarriles: Integer): Integer;
{ Si el servidor no es de la version de estas baterias, lo dice: sus mensajes van compilados aqui dentro (Lsp.Texts), y una roja
  puede ser solo un texto que cambio. }
procedure DiceLaVersion;

{ --red o --disco, y su carpeta: la hereda cada bateria. False si no es ninguna de las dos. }
function TomaLaCarpeta(const AOpcion, ACarpeta: string): Boolean;

const
  { Baterias <servidor> --una <nombre>: esa, en este proceso. Asi se llama el lanzador a si mismo. }
  OPCION_UNA = '--una';
  { Para quien las lanza de lejos: las rojas, lo que no se midio y el total, sin una linea por cada buena. }
  OPCION_SOLO_ROJAS = '-q';
  OPCION_RED = '--red';
  OPCION_DISCO = '--disco';

var
  SoloRojas: Boolean;
  { Si no es nil, lo que dice una pasada va tambien ahi, segun lo dice. }
  Registro: TStreamWriter;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.SyncObjs, System.RegularExpressions, System.Generics.Collections,
  System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Pasada, Bat.Dejado, Bat.Atomos, Bat.Llamadas, Lsp.Texts;

const
  { Lo mas que puede tardar UNA: pasado, se para y es roja. }
  PLAZO_MS = 45 * 60 * 1000;
  { Las que comparten algo de la MAQUINA con las demas, o miden cuanto tarda algo: con varias a la vez van al final, de una en una. La tabla de atomos y los
    procesos vivos; el adb y su servidor; los asientos del IDE en el registro (los perfiles y los SDK) y el paclient; el reloj. Por como empieza su nombre. }
  A_SOLAS: TArray<string> = ['atomos', 'deploy_adb', 'android', 'deploy_android', 'paquete_android', 'paserver', 'get_sdk', 'sdks', 'db_plazo', 'juez_plazo',
    'lsp_paralelo', 'concurrencia', 'r9_concurrency', 'cerrojo_motor', 'edita_y_pregunta'];

type
  TResultado = record
    Nombre, Salida, Motivo: string;
    Bien, Mal: Integer;
    Ms: UInt64;
    function Roja: Boolean;
    { Dijo que aqui no puede medir: ni roja ni buena. }
    function NoMidio: Boolean;
  end;

procedure Di(const ALinea: string);
begin
  Writeln(ALinea);
  if Registro <> nil then
    Registro.WriteLine(ALinea);
end;

procedure DiceLaVersion;
begin
  if not EsDeEstaVersion then
    Di(Format('NOTA: el servidor es %s y estas baterias son de la %s', [VersionBajoPrueba, SERVER_VERSION]));
end;

function TomaLaCarpeta(const AOpcion, ACarpeta: string): Boolean;
begin
  Result := MatchStr(AOpcion, [OPCION_RED, OPCION_DISCO]);
  if not Result then
    Exit;
  var Variable := (if AOpcion = OPCION_RED then VARIABLE_DE_RED else VARIABLE_DE_DISCO);
  SetEnvironmentVariable(PChar(Variable), PChar(ACarpeta));
  if CarpetaDada(Variable) = '' then
    raise EBateria.CreateFmt('%s: no se puede usar "%s" (%s); aqui se ven las unidades %s', [AOpcion, ACarpeta, SysErrorMessage(GetLastError),
      string.Join(' ', TDirectory.GetLogicalDrives)]);
end;

function TResultado.Roja: Boolean;
begin
  Result := (Mal > 0) or (Motivo <> '');
end;

function TResultado.NoMidio: Boolean;
begin
  Result := not Roja and SinChecksDe(Salida);
end;

var
  { Lanzar es de una en una: la que nace a la vez heredaria la tuberia de la otra, y al acabar esta pareceria que dejo vivo un
    programa suyo (28-dic-2026: catalogo y paisaje, con -j 4). }
  DeUnaEnUna: TObject;

{ Lo que escribe el hijo, en un hilo aparte: una tuberia que nadie lee lo acaba parando, y una lectura sin plazo nos para a
  nosotros. }
function CorreUna(const ANombre: string): TResultado;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  SA: TSecurityAttributes;
  Lee, Escribe: THandle;
  Bytes: TBytes;
  Codigo: DWORD;
  Va: Boolean;
begin
  Result := Default(TResultado);
  Result.Nombre := ANombre;
  var T0 := GetTickCount64;
  SA.nLength := SizeOf(SA);
  SA.lpSecurityDescriptor := nil;
  SA.bInheritHandle := True;
  TMonitor.Enter(DeUnaEnUna);
  try
    Win32Check(CreatePipe(Lee, Escribe, @SA, 1 shl 20));
    SetHandleInformation(Lee, HANDLE_FLAG_INHERIT, 0);
    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES;
    SI.hStdInput := INVALID_HANDLE_VALUE;
    SI.hStdOutput := Escribe;
    SI.hStdError := Escribe;
    var Orden := Format('"%s" "%s" %s %s', [ParamStr(0), ExeBajoPrueba, OPCION_UNA, ANombre]);
    UniqueString(Orden);
    Va := CreateProcess(nil, PChar(Orden), nil, nil, True, 0, nil, nil, SI, PI);
    CloseHandle(Escribe);
  finally
    TMonitor.Exit(DeUnaEnUna);
  end;
  if not Va then
  begin
    CloseHandle(Lee);
    Result.Motivo := 'no arranca: ' + SysErrorMessage(GetLastError);
    Exit;
  end;
  CloseHandle(PI.hThread);
  var Lector := TThread.CreateAnonymousThread(
    procedure
    var
      Trozo: array[0..65535] of Byte;
      N: DWORD;
    begin
      while ReadFile(Lee, Trozo, SizeOf(Trozo), N, nil) and (N > 0) do
      begin
        var Antes := Length(Bytes);
        SetLength(Bytes, Antes + Integer(N));
        Move(Trozo, Bytes[Antes], N);
      end;
    end);
  Lector.FreeOnTerminate := False;
  Lector.Start;
  if WaitForSingleObject(PI.hProcess, PLAZO_MS) <> WAIT_OBJECT_0 then
  begin
    TerminateProcess(PI.hProcess, 1);
    WaitForSingleObject(PI.hProcess, 10000);
    Result.Motivo := Format('no acabo en %d minutos: se paro', [PLAZO_MS div 60000]);
  end;
  GetExitCodeProcess(PI.hProcess, Codigo);
  CloseHandle(PI.hProcess);
  // un nieto que se quedara con la tuberia la dejaria abierta: no se le espera sin fin
  if WaitForSingleObject(Lector.Handle, 15000) <> WAIT_OBJECT_0 then
  begin
    CancelSynchronousIo(Lector.Handle);
    if Result.Motivo = '' then
      Result.Motivo := 'dejo vivo un programa suyo';
  end;
  Lector.WaitFor;
  Lector.Free;
  CloseHandle(Lee);
  Result.Salida := TEncoding.ANSI.GetString(Bytes);
  Result.Ms := GetTickCount64 - T0;
  Result.Bien := TRegEx.Matches(Result.Salida, '^  PASS ', [roMultiLine]).Count;
  Result.Mal := TRegEx.Matches(Result.Salida, '^  FAIL ', [roMultiLine]).Count;
  // el recuento es lo ultimo que escribe: sin el, murio a medias, por muchos PASS que lleve
  if (Result.Motivo = '') and not TRegEx.IsMatch(Result.Salida, '^== .* PASS / \d+ FAIL ==', [roMultiLine]) then
    Result.Motivo := Format('murio a medias (codigo %d)', [Codigo]);
  if Result.Motivo <> '' then
    SinCredenciales(RaizDeLasBaterias + '\d_' + ANombre); // no llego a apartar su carpeta
end;

function VaASolas(const ANombre: string): Boolean;
begin
  Result := False;
  for var Cabeza in A_SOLAS do
    if ANombre.StartsWith(Cabeza) then
      Exit(True);
end;

var
  Cerrojo: TCriticalSection;
  Hechas: TList<TResultado>; // las que han acabado
  EnMarcha: TArray<string>; // las que corren ahora
  AtomosDeAntes: TArray<string>;
  Huerfanos: TDictionary<string, string>; // atomo de un proceso muerto -> cuando se vio por primera vez

{ Los atomos de procesos muertos que no estaban al empezar, y al acabar que bateria se vieron: con dos carriles, es de esa o de la otra. }
procedure MiraHuerfanos(const ACuando: string);
begin
  for var A in AtomosDejados(AtomosDeAntes) do
    Huerfanos.TryAdd(A, ACuando);
end;

{ Una que acaba: a la lista, y su linea. }
procedure Apunta(const R: TResultado);
begin
  Cerrojo.Enter;
  try
    Hechas.Add(R);
    EnMarcha := Menos(EnMarcha, [R.Nombre]);
    MiraHuerfanos('visto al acabar ' + R.Nombre + IfThen(EnMarcha <> nil, ', con ' + string.Join(', ', EnMarcha) + ' en marcha'));
    if R.Roja then
    begin
      Di(Format('ROJA  %-34s %3d bien %3d mal %6.1f s %s', [R.Nombre, R.Bien, R.Mal, R.Ms / 1000, R.Motivo]));
      for var L in R.Salida.Split([#13#10]) do
        if L.StartsWith('  FAIL ') then
          Di('      ' + L.Trim);
    end
    else if not SoloRojas or R.NoMidio then
      Di(Format('%-5s %-34s %3d bien %3d mal %6.1f s', [IfThen(R.NoMidio, 'NADA', 'OK'), R.Nombre, R.Bien, R.Mal, R.Ms / 1000]));
    // lo que la bateria dice que NO midio se ensena siempre: un salto callado sale verde
    for var L in R.Salida.Split([#13#10]) do
      if L.StartsWith('NOTA') or L.StartsWith('SKIP') or L.StartsWith(SIN_CHECKS) then
        Di('      ' + IfThen(SoloRojas, R.Nombre + ': ') + L);
  finally
    Cerrojo.Leave;
  end;
end;

{ Esas, tantas a la vez; vuelve cuando han acabado todas. }
procedure Tanda(const ALista: TArray<string>; ACuantas: Integer);
begin
  var Turno := -1;
  var Hilos: TArray<TThread> := nil;
  for var I := 1 to ACuantas do
  begin
    var H := TThread.CreateAnonymousThread(
      procedure
      begin
        while True do
        begin
          var K := TInterlocked.Increment(Turno);
          if K > High(ALista) then
            Break;
          Cerrojo.Enter;
          try
            EnMarcha := EnMarcha + [ALista[K]];
          finally
            Cerrojo.Leave;
          end;
          var R: TResultado;
          try
            R := CorreUna(ALista[K]);
          except
            on E: Exception do
            begin
              R := Default(TResultado);
              R.Nombre := ALista[K];
              R.Motivo := E.ClassName + ': ' + E.Message;
            end;
          end;
          Apunta(R);
        end;
      end);
    H.FreeOnTerminate := False;
    Hilos := Hilos + [H];
    H.Start;
  end;
  for var H in Hilos do
  begin
    H.WaitFor;
    H.Free;
  end;
end;

{ Lo que se dice de la pasada de hoy contra la entera anterior; y si es entera, pasa a ser la anterior. }
procedure ComparaConLaAnterior(APasada: TPasada; AEntera: Boolean);
begin
  var Hoy: TArray<TMedida> := nil;
  for var R in Hechas do
  begin
    var M: TMedida;
    M.Nombre := R.Nombre;
    M.Segundos := R.Ms / 1000;
    M.Bien := R.Bien;
    M.Verde := not R.Roja;
    Hoy := Hoy + [M];
  end;
  for var L in APasada.Compara(Hoy, AEntera) do
    Di(L);
  if AEntera then
    APasada.Guarda(Hoy);
end;

function LaPasada(const ANombres: TArray<string>; ACarriles: Integer): Integer;
begin
  var T0 := GetTickCount64;
  var Entera := Length(ANombres) = Length(Elegidas(nil));
  if Entera then
  begin
    EmpiezaLimpia;
    PideLasLlamadas;
  end;
  // que bytes se prueban, y que son los mismos al acabar: una compilacion a media pasada los cambiaria sin que nadie lo supiera
  var Probados := Binarios;
  for var L in Probados do
    Di(L);
  var Pasada := TPasada.Create;
  // lo que dejan en la tabla global de atomos los servidores que mueren sin finalizar: llena, Windows no arranca un proceso mas
  // (18-oct-2026); lo que deja un programa de fuera mientras tanto no es suyo
  AtomosDeAntes := NombresDeAtomos;
  Huerfanos := TDictionary<string, string>.Create;
  var Ajenos := TVigiaDeAjenos.Create(GetCurrentProcessId);
  Cerrojo := TCriticalSection.Create;
  Hechas := TList<TResultado>.Create;
  try
    var Juntas: TArray<string> := nil;
    var Solas: TArray<string> := nil;
    for var N in ANombres do
      if (ACarriles > 1) and VaASolas(N) then
        Solas := Solas + [N]
      else
        Juntas := Juntas + [N];
    if ACarriles > 1 then
      Pasada.Ordena(Juntas);
    Tanda(Juntas, ACarriles);
    Tanda(Solas, 1);
    var Bien := 0;
    var Mal := 0;
    var Rojas: TArray<string> := nil;
    var SinMedir: TArray<string> := nil;
    Result := 0;
    for var R in Hechas do
    begin
      Inc(Bien, R.Bien);
      Inc(Mal, R.Mal);
      if R.Roja then
      begin
        Inc(Result);
        Rojas := Rojas + [R.Nombre];
      end;
      if R.NoMidio then
        SinMedir := SinMedir + [R.Nombre];
    end;
    Ajenos.Para;
    MiraHuerfanos('visto despues de la ultima');
    var Atomos := Ajenos.SoloNuestros(AtomosDejados(AtomosDeAntes));
    if Atomos <> nil then
    begin
      Inc(Result);
      Rojas := Rojas + ['(atomos)'];
      Di(Format('ROJA  atomos: quedan %d de procesos que murieron sin finalizar', [Length(Atomos)]));
      for var A in Copy(Atomos, 0, 12) do
      begin
        var Cuando := '';
        Huerfanos.TryGetValue(A, Cuando);
        Di('      ' + A + ': ' + Cuando);
      end;
    end;
    if string.Join('|', Binarios) <> string.Join('|', Probados) then
    begin
      Inc(Result);
      Rojas := Rojas + ['(binarios)'];
      Di('ROJA  binarios: han cambiado durante la pasada, y no se sabe cuales probo cada bateria');
    end;
    ComparaConLaAnterior(Pasada, Entera);
    if Entera then
    begin
      var Llamadas: TArray<TLlamadas> := nil;
      for var R in Hechas do
        Llamadas := Llamadas + LlamadasDe(R.Nombre, R.Salida);
      for var L in GuardaLasLlamadas(Llamadas) do
        Di(L);
    end;
    Di(LineaDeResumen(Hechas.Count, Bien, Mal, Result, (GetTickCount64 - T0) / 1000));
    // lo ultimo, y con su nombre: quien las lanza de lejos lee el final
    if SinMedir <> nil then
      Di('sin medir aqui: ' + string.Join(' ', SinMedir));
    if Rojas <> nil then
      Di('rojas: ' + string.Join(' ', Rojas));
  finally
    Ajenos.Free;
    Pasada.Free;
    Hechas.Free;
    Huerfanos.Free;
    Cerrojo.Free;
  end;
end;

function LanzaVarias(const ANombres: TArray<string>; ACarriles: Integer): Integer;
begin
  var Rojas := 0;
  EnExclusiva(RaizDeLasBaterias,
    procedure
    begin
      Rojas := LaPasada(ANombres, ACarriles);
    end, 'hay otra pasada de estas baterias en marcha: comparten su carpeta del temporal y se pisarian');
  Result := Rojas;
end;

initialization
  DeUnaEnUna := TObject.Create;

finalization
  DeUnaEnUna.Free;

end.
