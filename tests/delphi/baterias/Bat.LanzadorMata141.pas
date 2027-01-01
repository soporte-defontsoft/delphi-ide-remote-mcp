unit Bat.LanzadorMata141;

{ 1.41: lo que el lanzador de trabajos (McpRunJob) mata, y lo que no.

  @kill saca el PID del .pid que dejo el trabajo. Windows reutiliza los PID: si el destino se reinicio con un trabajo vivo,
  ese numero puede ser hoy de otro programa, y por eso antes de matar mira que el binario sea de SU carpeta. De uno de ruta
  larga (mas de 260 letras) Windows no contestaba en el sitio que se le daba, y se mataba igual. Lo vio leyendo el codigo
  alguien de fuera (28-dic-2026). El PID de aqui es SIEMPRE el de un proceso de la bateria, arrancado por ella.

    M1 un .pid que apunta a un programa de ruta larga de OTRA carpeta: vivo, y se dice que es de otro
    M2 ...y su .pid se va: no habia nada que matar
    M3 control: uno de ruta corta de otra carpeta, vivo tambien
    M4 control: el de SU carpeta, muerto, con su codigo
    M5 control: el de su carpeta con una ruta de mas de 260 letras, muerto tambien (solo negarse lo dejaria vivo)
    M6 uno que no se deja matar: se dice, y el .pid SIGUE, que es lo unico que lo encuentra. El proceso es el 4, el sistema:
       Windows no deja ni abrirlo, y el lanzador no llega a intentarlo

  Rojo contra la 1.40.0: M1, M6.

  De tests\python\test_lanzador_mata_141.py. }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, Bat.Arnes, Bat.Prueba, Mld.Textos;

const
  TROZO = 'una-carpeta-de-nombre-largo-para-pasar-del-tope';
  SIN_TOPE = '\\?\';

type
  TLanzadorMata141 = class(TPrueba)
  strict private
    FVivos: TArray<THandle>;
    function Larga(const ABase: string; ALetras: Integer): string;
    function Corre(const AExe, AOrden: string; out APid: DWORD): THandle;
    function Victima(const ACarpeta: string; out APid: DWORD; const ANombre: string = 'Victima.exe'): THandle;
    function Mata(const AProyecto, AJob: string; APid: DWORD; out AQueda: Boolean): string;
    function Sigue(AProceso: THandle): Boolean;
    function Murio(AProceso: THandle): Boolean;
  public
    procedure Mide; override;
  end;

{ Una carpeta de esas letras debajo de ABase, creada. }
function TLanzadorMata141.Larga(const ABase: string; ALetras: Integer): string;
begin
  Result := ABase;
  while Length(Result) < ALetras do
  begin
    var Quedan := ALetras - Length(Result) - 1;
    if Quedan < 1 then
      Quedan := 1;
    Result := Result + '\' + Copy(TROZO, 1, Quedan);
  end;
  CreaCarpeta(Result);
end;

function TLanzadorMata141.Corre(const AExe, AOrden: string; out APid: DWORD): THandle;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  var Orden := AOrden;
  UniqueString(Orden);
  // (el programa aparte: la linea de ordenes no admite uno de ruta larga)
  Exige(CreateProcess(PChar(AExe), PChar(Orden), nil, nil, False, CREATE_NO_WINDOW, nil, nil, SI, PI),
    'no arranca ' + AExe + ': ' + SysErrorMessage(GetLastError));
  CloseHandle(PI.hThread);
  APid := PI.dwProcessId;
  Result := PI.hProcess;
end;

{ Un programa de la bateria corriendo desde esa carpeta un minuto largo. }
function TLanzadorMata141.Victima(const ACarpeta: string; out APid: DWORD; const ANombre: string): THandle;
begin
  var Suyo := SIN_TOPE + ACarpeta + '\' + ANombre;
  Exige(CopyFile(PChar(GetEnvironmentVariable('SystemRoot') + '\System32\PING.EXE'), PChar(Suyo), False),
    'no se copia ' + Suyo + ': ' + SysErrorMessage(GetLastError));
  Result := Corre(Suyo, 'Victima -n 90 127.0.0.1', APid);
  FVivos := FVivos + [Result];
end;

{ Lo que contesta @kill <AJob> en esa carpeta de proyecto, con ese numero en su .pid; y si el .pid sigue. }
function TLanzadorMata141.Mata(const AProyecto, AJob: string; APid: DWORD; out AQueda: Boolean): string;
var
  Suyo: DWORD;
begin
  var Jobs := AProyecto + '.jobs';
  CreaCarpeta(Jobs);
  EscribeCrudo(Jobs + '\' + AJob + '.pid', IntToStr(APid));
  var Lanza := 'f' + AJob;
  var Exe := AProyecto + '\run-' + Lanza + '.exe';
  CopiaFichero(BinarioDelNodo('McpRunJob.exe'), Exe);
  EscribeCrudo(AProyecto + '\run-' + Lanza + '.job', '@kill'#10 + Lanza + '.out'#10'10000'#10 + AJob + #10);
  var P := Corre(Exe, '"' + Exe + '"', Suyo);
  Exige(WaitForSingleObject(P, 60000) = WAIT_OBJECT_0, 'el lanzador no acaba');
  CloseHandle(P);
  Result := TalCual(Jobs + '\' + Lanza + '.out');
  AQueda := Existe(Jobs + '\' + AJob + '.pid');
end;

function TLanzadorMata141.Sigue(AProceso: THandle): Boolean;
begin
  Result := WaitForSingleObject(AProceso, 3000) = WAIT_TIMEOUT;
end;

{ Matado por el lanzador: con el codigo que el pone. }
function TLanzadorMata141.Murio(AProceso: THandle): Boolean;
var
  Codigo: DWORD;
begin
  Result := not Sigue(AProceso) and GetExitCodeProcess(AProceso, Codigo) and (Codigo = 137);
end;

procedure TLanzadorMata141.Mide;
var
  Pid: DWORD;
  Queda: Boolean;
begin
  try
    var Proy := Base + '\proy';
    CreaCarpeta(Proy);
    var Otra := Larga(Base + '\otra', 300);
    var V := Victima(Otra, Pid);
    Check(Format('fixture: un programa de ruta larga (%d letras), corriendo', [Length(Otra)]), Sigue(V), Otra);
    var R := Mata(Proy, '1', Pid, Queda);
    Check('M1 un .pid de un programa de ruta larga de OTRA carpeta: vivo, y se dice que es de otro',
      Sigue(V) and Es(R, SR_JOB_NO_PUDE_MATAR_FMT) and R.Contains('another program'), Copy(R, 1, 400));
    Check('M2 ...y su .pid se va', not Queda and (R <> ''), Copy(R, 1, 200));

    var Corta := Base + '\corta';
    CreaCarpeta(Corta);
    V := Victima(Corta, Pid);
    R := Mata(Proy, '2', Pid, Queda);
    Check('M3 control: uno de ruta corta de otra carpeta, vivo tambien', Sigue(V) and Es(R, SR_JOB_NO_PUDE_MATAR_FMT), Copy(R, 1, 400));

    V := Victima(Proy, Pid);
    R := Mata(Proy, '3', Pid, Queda);
    Check('M4 control: el de SU carpeta, muerto (137) y dicho', Murio(V) and Es(R, SK_JOB_TERMINADO_EL_TRABAJO_FMT) and not Queda, Copy(R, 1, 400));

    var Suya := Larga(Base + '\suya', 225);
    V := Victima(Suya, Pid, 'Victima-de-nombre-tan-largo-que-se-pasa-del-tope.exe');
    R := Mata(Suya, '4', Pid, Queda);
    Check('M5 control: el de su carpeta, con una ruta de mas de 260 letras, muerto tambien', Murio(V) and Es(R, SK_JOB_TERMINADO_EL_TRABAJO_FMT),
      Copy(R, 1, 400));

    R := Mata(Proy, '5', 4, Queda);
    Check('M6 uno que no se deja matar: se dice, y su .pid sigue', Es(R, SR_JOB_NO_PUDE_MATAR_FMT) and Queda, Copy(R, 1, 400));
  finally
    for var P in FVivos do
    begin
      if WaitForSingleObject(P, 0) = WAIT_TIMEOUT then
        TerminateProcess(P, 1);
      WaitForSingleObject(P, 10000);
      CloseHandle(P);
    end;
  end;
end;

initialization
  Apunta('lanzador_mata_141', 'lanzador, lo que mata 1.41', TLanzadorMata141);

end.
