unit Bat.Maquina;

{ Lo que las baterias miran de la maquina con la API de Windows: los procesos que cuelgan de un servidor, la carpeta que
  retienen, los pixeles de una captura, y un enlace con un destino que ninguna orden deja escribir. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, Vcl.Graphics, Bat.Arnes;

{ ---- los procesos ---- }
{ Los de ese nombre de exe que lanzo ese proceso, en orden. }
function HijosDe(APid: Integer; const AExe: string): TArray<Integer>;
{ El ayudante de ese servidor que no estaba en AMenos (los que ya habia: uno de antes puede seguir vivo, libre); 0 si aun no ha nacido. }
function AyudanteNuevo(ACliente: TCliente; const AExe: string = 'DelphiFormRenderVcl.exe'; const AMenos: TArray<Integer> = nil): Integer;
{ Mata un hijo de NUESTRO servidor (su pid, medido), espera a que muera y recoge lo que deja su RTL. }
procedure MataAlHijo(APid: Integer);
function PidVivo(APid: Integer): Boolean;
{ Cuando nacio ese proceso, en los segundos de Segundos: si dos motores vivieron a la vez. }
function Nacio(APid: Integer): Double;
{ Lo que lleva dentro un exe: un recurso suyo, en crudo ('' si no lo lleva), y una cadena de su tabla. }
function RecursoDe(const AExe: string; ATipo: PChar; AId: Integer): string;
function CadenaDelExe(const AExe: string; AId: Integer): string;
{ Los bytes PRIVADOS que ese proceso ha llegado a tener: si un servidor leyo entero algo que no debia. }
function MemoriaPico(APid: Integer): Int64;
{ Suspendido sigue vivo y deja de leer, de contestar y de gastar CPU: asi se ve un programa COLGADO. }
function Suspende(APid: Integer): Boolean;
function Reanuda(APid: Integer): Boolean;
{ Los motores (DelphiLSP.exe) de un servidor. }
function Motores(ACliente: TCliente): TArray<Integer>;
{ Los que retienen esa carpeta: su directorio de trabajo es ella o cuelga de ella. }
function MotoresEn(ACliente: TCliente; const ACarpeta: string): TArray<Integer>; overload;
function MotoresEn(AServidor: Integer; const ACarpeta: string): TArray<Integer>; overload; // los de un servidor HTTP, por su pid
type
  TVentana = record
    Pid: Integer;
    Estilo: DWORD; // el extendido
    Clase: string;
  end;
{ Las ventanas de primer nivel que se VEN ahora. }
function VentanasVisibles: TArray<TVentana>;
{ Unos procesos, para compararlos y para decirlos: '12 34'. }
function Pids(const A: TArray<Integer>): string;
{ El directorio de trabajo de otro proceso, leido de su PEB; '' si no se deja leer. }
function CarpetaDelProceso(APid: Integer): string;

{ ---- las capturas ---- }
{ Los colores de un PNG en esos puntos. }
function Pixeles(const APng: string; const APuntos: array of TPoint): TArray<TColor>; overload;
function Pixeles(const APng: string): TArray<TColor>; overload; // todos, fila a fila
{ El color de un punto de una imagen, '#RRGGBB' ('' si no se puede leer o no esta en ella); y si es ese, con su tolerancia por canal. }
function ColorEn(const APng: string; X, Y: Integer): string;
function EsColor(const APng: string; X, Y: Integer; AColor: TColor; ATolerancia: Integer = 3): Boolean;
{ Los puntos oscuros de una imagen (los tres canales suman menos de 300): el texto pintado. nil si no se puede leer. }
function PixelesOscuros(const APng: string): TArray<TPoint>;
{ '1280x536': las medidas de un PNG, de su cabecera; '' si no lo es. }
function MedidaDelPng(const ACrudo: string): string;
{ Un PNG de ese tamano, en crudo: liso, o cada punto del color que diga AColor. }
function UnPng(AAncho, AAlto: Integer; AColor: TColor = clRed): string; overload;
function UnPng(AAncho, AAlto: Integer; AColor: TFunc<Integer, Integer, TColor>): string; overload;

{ Un programa de la bateria en marcha, sin ventana: se mata al soltarlo, por su handle. }
type
  TPrograma = class
  strict private
    FProceso: THandle;
    FPid: Integer;
    FTid: DWORD;
  public
    { AEscritorio, el de un TEscritorioAparte: nace en el, y no en el de quien corre la bateria. }
    constructor Create(const AOrden: string; const ACarpeta: string = ''; const AEntorno: TArray<string> = nil;
      const AEscritorio: string = '');
    destructor Destroy; override;
    function Vivo: Boolean;
    { Con que codigo sale; -1 si no sale en ese plazo (segundos). }
    function Espera(APlazo: Integer): Integer;
    procedure Mata;
    property Pid: Integer read FPid;
  end;

{ Un escritorio de WinSta0 que nadie activa: lo que se lanza en el (TPrograma, con su nombre) no se ve en el de quien corre la
  bateria, ni le llega una tecla. }
  TEscritorioAparte = class
  strict private
    FNombre: string;
    FEscritorio: HDESK;
  public
    constructor Create(const ANombre: string);
    destructor Destroy; override;
    { El cuadro de dialogo de Windows (un MessageBox) que ese proceso abra en ese plazo: su texto, y se cierra como con la X. '' si no
      abre ninguno. }
    function Cuadro(APid, APlazo: Integer): string;
    property Nombre: string read FNombre; // 'WinSta0\...', lo que pide TPrograma
  end;

{ ---- las carpetas ---- }
{ Marca una carpeta VACIA para que distinga mayusculas (o no), y si Windows dice ahora lo pedido: fsutil sale bien aunque no la
  marque. }
function DistingueMayusculas(const ACarpeta: string; ASi: Boolean = True): Boolean;
{ Lo que dice Windows de esa carpeta: si distingue mayusculas; False si no se deja abrir. }
function CarpetaDistingue(const ACarpeta: string): Boolean;

{ ---- los enlaces ---- }
{ Un junction con su destino en forma NT, tal cual ('\??\UNC\host\s'): mklink no lo escribe. }
function CuantosNombres(const AFichero: string): Integer;   // los enlaces duros que tiene, el incluido
function ListaSusNombres(const AFichero: string): Boolean;  // si Windows, preguntado aqui, dice cuales son
{ El SID de su etiqueta de integridad, el que da Windows: 'S-1-16-4096' es Low. '' si no lleva ninguna suya. }
function EtiquetaDeIntegridad(const ARuta: string): string;
function JunctionNt(const AEnlace, ADestinoNt: string): Boolean;

implementation

uses
  Winapi.Messages, Winapi.TlHelp32, Winapi.PsAPI, Winapi.AclAPI, Winapi.AccCtrl, System.StrUtils, System.Classes, System.Generics.Collections, Vcl.Imaging.pngimage, Bat.Prueba;

type
  TJuntaVentanas = class
    Todas: TArray<TVentana>;
  end;

function Junta1(AVentana: HWND; AJunta: LPARAM): BOOL; stdcall;
var
  V: TVentana;
  Pid: DWORD;
  Clase: array [0 .. 63] of Char;
begin
  Result := True;
  if not IsWindowVisible(AVentana) then
    Exit;
  GetWindowThreadProcessId(AVentana, Pid);
  V.Pid := Pid;
  V.Estilo := DWORD(GetWindowLong(AVentana, GWL_EXSTYLE));
  SetString(V.Clase, Clase, GetClassName(AVentana, Clase, Length(Clase)));
  var J := TJuntaVentanas(AJunta);
  J.Todas := J.Todas + [V];
end;

function VentanasVisibles: TArray<TVentana>;
begin
  var J := TJuntaVentanas.Create;
  try
    EnumWindows(@Junta1, LPARAM(J));
    Result := J.Todas;
  finally
    J.Free;
  end;
end;

function CuantosNombres(const AFichero: string): Integer;
var
  D: TByHandleFileInformation;
begin
  var H := CreateFile(PChar(AFichero), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);
  Win32Check(H <> INVALID_HANDLE_VALUE);
  try
    Win32Check(GetFileInformationByHandle(H, D));
    Result := D.nNumberOfLinks;
  finally
    CloseHandle(H);
  end;
end;

function FindFirstFileNameW(AFichero: PChar; AOpciones: DWORD; var ALargo: DWORD; ANombre: PChar): THandle; stdcall;
  external kernel32;

function ListaSusNombres(const AFichero: string): Boolean;
var
  Nombre: array [0 .. 32767] of Char;
begin
  var Largo: DWORD := Length(Nombre);
  var H := FindFirstFileNameW(PChar(AFichero), 0, Largo, Nombre);
  Result := H <> INVALID_HANDLE_VALUE;
  if Result then
    Winapi.Windows.FindClose(H);
end;

function ConvertSidToStringSidW(ASid: PSID; out ATexto: PChar): BOOL; stdcall; external 'advapi32.dll';

function EtiquetaDeIntegridad(const ARuta: string): string;
var
  Lista: PACL;
  Todo: PSECURITY_DESCRIPTOR;
  Regla: Pointer;
  Texto: PChar;
begin
  Result := '';
  var E := GetNamedSecurityInfo(PChar(ARuta), SE_FILE_OBJECT, $10 {LABEL_SECURITY_INFORMATION}, nil, nil, nil, @Lista, @Todo);
  if E <> ERROR_SUCCESS then
    RaiseLastOSError(E);
  try
    if Lista <> nil then
      for var I := 0 to Lista.AceCount - 1 do
        if GetAce(Lista^, I, Regla) and (PByte(Regla)^ = $11 {su primer byte, el tipo: SYSTEM_MANDATORY_LABEL_ACE_TYPE}) and
          ConvertSidToStringSidW(PSID(NativeUInt(Regla) + 4 + SizeOf(ACCESS_MASK)), Texto) then
        begin
          Result := Texto;
          LocalFree(HLOCAL(Texto));
          Exit;
        end;
  finally
    LocalFree(HLOCAL(Todo));
  end;
end;

function Nacio(APid: Integer): Double;
var
  Nace, Muere, Nucleo, Usuario, Ahora: TFileTime;
begin
  var Proceso := OpenProcess($1000 {PROCESS_QUERY_LIMITED_INFORMATION}, False, APid);
  Win32Check(Proceso <> 0);
  try
    Win32Check(GetProcessTimes(Proceso, Nace, Muere, Nucleo, Usuario));
  finally
    CloseHandle(Proceso);
  end;
  GetSystemTimeAsFileTime(Ahora);
  Result := Segundos - (Int64(Ahora) - Int64(Nace)) / 1E7;
end;

{ Lo que hace AMira con el exe abierto como datos. }
function ConElExe(const AExe: string; AMira: TFunc<HMODULE, string>): string;
begin
  var M := LoadLibraryEx(PChar(AExe), 0, LOAD_LIBRARY_AS_DATAFILE);
  Exige(M <> 0, 'no se abre ' + AExe);
  try
    Result := AMira(M);
  finally
    FreeLibrary(M);
  end;
end;

function RecursoDe(const AExe: string; ATipo: PChar; AId: Integer): string;
begin
  Result := ConElExe(AExe,
    function(M: HMODULE): string
    var
      B: TBytes;
    begin
      var R := FindResource(M, MAKEINTRESOURCE(AId), ATipo);
      if R = 0 then
        Exit('');
      SetLength(B, SizeofResource(M, R));
      Move(LockResource(LoadResource(M, R))^, B[0], Length(B));
      Result := DeBytes(B);
    end);
end;

function CadenaDelExe(const AExe: string; AId: Integer): string;
begin
  Result := ConElExe(AExe,
    function(M: HMODULE): string
    var
      Sale: array [0 .. 255] of Char;
    begin
      SetString(Result, Sale, LoadString(M, AId, Sale, Length(Sale)));
    end);
end;

function MemoriaPico(APid: Integer): Int64;
var
  C: TProcessMemoryCounters;
begin
  var Proceso := OpenProcess({PROCESS_QUERY_LIMITED_INFORMATION} $1000 or PROCESS_VM_READ, False, APid);
  Win32Check(Proceso <> 0);
  try
    C.cb := SizeOf(C);
    Win32Check(GetProcessMemoryInfo(Proceso, @C, SizeOf(C)));
    Result := C.PeakPagefileUsage;
  finally
    CloseHandle(Proceso);
  end;
end;

function NtSuspendProcess(AProceso: THandle): Integer; stdcall; external 'ntdll.dll';
function NtResumeProcess(AProceso: THandle): Integer; stdcall; external 'ntdll.dll';

function ConElProceso(APid: Integer; ASuspende: Boolean): Boolean;
const
  PROCESS_SUSPEND_RESUME = $0800;
begin
  var Proceso := OpenProcess(PROCESS_SUSPEND_RESUME, False, APid);
  Result := (Proceso <> 0) and ((if ASuspende then NtSuspendProcess(Proceso) else NtResumeProcess(Proceso)) = 0);
  if Proceso <> 0 then
    CloseHandle(Proceso);
end;

function Suspende(APid: Integer): Boolean;
begin
  Result := ConElProceso(APid, True);
end;

function Reanuda(APid: Integer): Boolean;
begin
  Result := ConElProceso(APid, False);
end;

function PidVivo(APid: Integer): Boolean;
begin
  var Proceso := OpenProcess(SYNCHRONIZE, False, APid);
  Result := (Proceso <> 0) and (WaitForSingleObject(Proceso, 0) = WAIT_TIMEOUT);
  if Proceso <> 0 then
    CloseHandle(Proceso);
end;

function AyudanteNuevo(ACliente: TCliente; const AExe: string; const AMenos: TArray<Integer>): Integer;
begin
  Result := 0;
  for var Pid in HijosDe((ACliente as TStdio).Pid, AExe) do
    if TArray.IndexOf<Integer>(AMenos, Pid) < 0 then
      Exit(Pid);
end;

procedure MataAlHijo(APid: Integer);
var
  T: TThreadEntry32;
begin
  // su hilo principal, el primero de los suyos, mientras vive: muerto ya no se ve
  var Tid: DWORD := 0;
  var Foto := CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD, 0);
  T.dwSize := SizeOf(T);
  var Hay := Thread32First(Foto, T);
  while Hay and (Tid = 0) do
  begin
    if Integer(T.th32OwnerProcessID) = APid then
      Tid := T.th32ThreadID;
    Hay := Thread32Next(Foto, T);
  end;
  CloseHandle(Foto);
  var Proceso := OpenProcess(PROCESS_TERMINATE or SYNCHRONIZE, False, APid);
  if Proceso = 0 then
    RaiseLastOSError;
  MataYRecoge(Proceso, APid, Tid);
  CloseHandle(Proceso);
end;

function HijosDe(APid: Integer; const AExe: string): TArray<Integer>;
var
  P: TProcessEntry32;
begin
  Result := nil;
  var Foto := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  Exige(Foto <> INVALID_HANDLE_VALUE, 'no se pudo preguntar por los procesos');
  try
    P.dwSize := SizeOf(P);
    var Hay := Process32First(Foto, P);
    while Hay do
    begin
      if (Integer(P.th32ParentProcessID) = APid) and SameText(P.szExeFile, AExe) then
        Result := Result + [Integer(P.th32ProcessID)];
      Hay := Process32Next(Foto, P);
    end;
  finally
    CloseHandle(Foto);
  end;
  TArray.Sort<Integer>(Result);
end;

function MedidaDelPng(const ACrudo: string): string;

  function N(ADonde: Integer): Integer;
  begin
    Result := (Ord(ACrudo[ADonde]) shl 24) or (Ord(ACrudo[ADonde + 1]) shl 16) or (Ord(ACrudo[ADonde + 2]) shl 8) or Ord(ACrudo[ADonde + 3]);
  end;

begin
  if (Length(ACrudo) < 24) or not ACrudo.StartsWith(#$0089'PNG') then
    Exit('');
  Result := Format('%dx%d', [N(17), N(21)]);
end;

function UnPng(AAncho, AAlto: Integer; AColor: TColor): string;

  function Trozo(const ATipo, ADatos: string): string;
  begin
    Result := Empaqueta('>I', [Length(ADatos)]) + ATipo + ADatos + Empaqueta('>I', [Crc32(ATipo + ADatos)]);
  end;

begin
  // liso, se compone de una vez: punto a punto, uno del tamano de un escritorio tarda segundos
  var Punto := Char(GetRValue(ColorToRGB(AColor))) + Char(GetGValue(ColorToRGB(AColor))) + Char(GetBValue(ColorToRGB(AColor)));
  Result := #$0089'PNG'#13#10#26#10 + Trozo('IHDR', Empaqueta('>IIBBBBB', [AAncho, AAlto, 8, 2, 0, 0, 0])) +
    Trozo('IDAT', Comprime(DupeString(#0 + DupeString(Punto, AAncho), AAlto))) + Trozo('IEND', '');
end;

function UnPng(AAncho, AAlto: Integer; AColor: TFunc<Integer, Integer, TColor>): string;
begin
  var Png := TPngImage.CreateBlank(COLOR_RGB, 8, AAncho, AAlto);
  var Sale := TBytesStream.Create;
  try
    for var Y := 0 to AAlto - 1 do
      for var X := 0 to AAncho - 1 do
        Png.Pixels[X, Y] := AColor(X, Y);
    Png.SaveToStream(Sale);
    Result := DeBytes(Copy(Sale.Bytes, 0, Sale.Size));
  finally
    Sale.Free;
    Png.Free;
  end;
end;

constructor TPrograma.Create(const AOrden, ACarpeta: string; const AEntorno: TArray<string>; const AEscritorio: string);
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  inherited Create;
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  if AEscritorio <> '' then
    SI.lpDesktop := PChar(AEscritorio);
  var Orden := AOrden;
  UniqueString(Orden);
  var Entorno := if AEntorno <> nil then BloqueDeEntorno(AEntorno) else '';
  if not CreateProcess(nil, PChar(Orden), nil, nil, False, CREATE_NO_WINDOW or CREATE_UNICODE_ENVIRONMENT, Pointer(Entorno),
    (if ACarpeta <> '' then PChar(ACarpeta) else nil), SI, PI) then
    RaiseLastOSError;
  CloseHandle(PI.hThread);
  FProceso := PI.hProcess;
  FPid := PI.dwProcessId;
  FTid := PI.dwThreadId;
end;

destructor TPrograma.Destroy;
begin
  Mata;
  if FProceso <> 0 then
    CloseHandle(FProceso);
  inherited;
end;

function TPrograma.Vivo: Boolean;
begin
  Result := (FProceso <> 0) and (WaitForSingleObject(FProceso, 0) = WAIT_TIMEOUT);
end;

function TPrograma.Espera(APlazo: Integer): Integer;
var
  Codigo: DWORD;
begin
  if (WaitForSingleObject(FProceso, APlazo * 1000) = WAIT_OBJECT_0) and GetExitCodeProcess(FProceso, Codigo) then
    Result := Codigo
  else
    Result := -1;
end;

{ ---- el escritorio aparte ---- }

type
  { Lo que ve el hilo que mira el escritorio aparte }
  TMirada = class
    Pid: DWORD;
    Cuadro: HWND;
    Texto: string;
  end;

function BuscaCuadro(AVentana: HWND; AMirada: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
  Clase: array [0 .. 63] of Char;
begin
  var M := TMirada(AMirada);
  GetWindowThreadProcessId(AVentana, Pid);
  GetClassName(AVentana, Clase, Length(Clase));
  if (Pid = M.Pid) and (string(Clase) = '#32770') then
    M.Cuadro := AVentana;
  Result := M.Cuadro = 0;
end;

function SumaTexto(AVentana: HWND; AMirada: LPARAM): BOOL; stdcall;
var
  Dice: array [0 .. 4095] of Char;
begin
  Dice[0] := #0;
  SendMessageTimeout(AVentana, WM_GETTEXT, Length(Dice), LPARAM(@Dice), SMTO_ABORTIFHUNG, 2000, nil);
  TMirada(AMirada).Texto := (TMirada(AMirada).Texto + #10 + Dice).Trim;
  Result := True;
end;

constructor TEscritorioAparte.Create(const ANombre: string);
const
  TODO = $10000000; // GENERIC_ALL
begin
  inherited Create;
  FEscritorio := CreateDesktop(PChar(ANombre), nil, nil, 0, TODO, nil);
  Win32Check(FEscritorio <> 0);
  FNombre := 'WinSta0\' + ANombre;
end;

destructor TEscritorioAparte.Destroy;
begin
  if FEscritorio <> 0 then
    CloseDesktop(FEscritorio);
  inherited;
end;

function TEscritorioAparte.Cuadro(APid, APlazo: Integer): string;
begin
  var M := TMirada.Create;
  try
    M.Pid := APid;
    // en un hilo suyo: quien pasa al escritorio aparte no puede tener ventanas
    var Hilo := TThread.CreateAnonymousThread(
      procedure
      begin
        if not SetThreadDesktop(FEscritorio) then
        begin
          M.Texto := 'SetThreadDesktop: ' + SysErrorMessage(GetLastError);
          Exit;
        end;
        var Hasta := Segundos + APlazo;
        repeat
          EnumDesktopWindows(FEscritorio, @BuscaCuadro, LPARAM(M));
          if M.Cuadro <> 0 then
          begin
            EnumChildWindows(M.Cuadro, @SumaTexto, LPARAM(M));
            PostMessage(M.Cuadro, WM_CLOSE, 0, 0);
            Break;
          end;
          Sleep(100);
        until Segundos > Hasta;
      end);
    Hilo.FreeOnTerminate := False;
    try
      Hilo.Start;
      Hilo.WaitFor;
    finally
      Hilo.Free;
    end;
    Result := M.Texto;
  finally
    M.Free;
  end;
end;

procedure TPrograma.Mata;
begin
  if Vivo then
  begin
    MataYRecoge(FProceso, FPid, FTid);
  end;
end;

function Pids(const A: TArray<Integer>): string;
begin
  Result := '';
  for var P in A do
    Result := (Result + ' ' + P.ToString).TrimLeft;
end;

function Motores(ACliente: TCliente): TArray<Integer>;
begin
  Result := HijosDe((ACliente as TStdio).Pid, 'DelphiLSP.exe');
end;

function MotoresEn(ACliente: TCliente; const ACarpeta: string): TArray<Integer>;
begin
  Result := MotoresEn((ACliente as TStdio).Pid, ACarpeta);
end;

function MotoresEn(AServidor: Integer; const ACarpeta: string): TArray<Integer>;
begin
  Result := nil;
  var Base := RutaReal(ACarpeta).ToLower.TrimRight(['\']) + '\';
  for var Pid in HijosDe(AServidor, 'DelphiLSP.exe') do
  begin
    var Suya := CarpetaDelProceso(Pid);
    if (Suya <> '') and (RutaReal(Suya).ToLower.TrimRight(['\']) + '\').StartsWith(Base) then
      Result := Result + [Pid];
  end;
end;

function NtQueryInformationProcess(AProceso: THandle; AClase: Integer; AInfo: Pointer; ATam: ULONG; ADevuelto: PULONG): LongInt;
  stdcall; external 'ntdll.dll';

function CarpetaDelProceso(APid: Integer): string;
type
  TBasica = record
    R1, Peb, R2, R3, Pid, R4: NativeUInt;
  end;
  TTexto32 = record
    Largo, Tope: Word;
    Donde: Cardinal;
  end;
  TTexto64 = record
    Largo, Tope: Word;
    Hueco: Cardinal;
    Donde: UInt64;
  end;
var
  H: THandle;

  function Lee(ADe: NativeUInt; out AEn; ACuanto: NativeUInt): Boolean;
  var
    N: NativeUInt;
  begin
    Result := ReadProcessMemory(H, Pointer(ADe), @AEn, ACuanto, N) and (N = ACuanto);
  end;

  function Texto(ADonde: NativeUInt; ALargo: Word): string;
  begin
    SetLength(Result, ALargo div 2);
    if (ALargo = 0) or not Lee(ADonde, Result[1], ALargo) then
      Result := '';
  end;

var
  Peb32: NativeUInt;
  Pp32: Cardinal;
  Pp64: UInt64;
  T32: TTexto32;
  T64: TTexto64;
  B: TBasica;
begin
  Result := '';
  H := OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ, False, APid);
  if H = 0 then
    Exit;
  try
    Peb32 := 0;
    // 26 = ProcessWow64Information: el PEB de 32 bits de un proceso de 32 (DelphiLSP lo es)
    if (NtQueryInformationProcess(H, 26, @Peb32, SizeOf(Peb32), nil) = 0) and (Peb32 <> 0) then
    begin
      if Lee(Peb32 + $10, Pp32, 4) and Lee(Pp32 + $24, T32, SizeOf(T32)) then
        Result := Texto(T32.Donde, T32.Largo);
      Exit;
    end;
    if (NtQueryInformationProcess(H, 0, @B, SizeOf(B), nil) = 0) and Lee(B.Peb + $20, Pp64, 8) and
      Lee(Pp64 + $38, T64, SizeOf(T64)) then
      Result := Texto(T64.Donde, T64.Largo);
  finally
    CloseHandle(H);
  end;
end;

function Pixeles(const APng: string): TArray<TColor>;
begin
  var Png := TPngImage.Create;
  try
    Png.LoadFromFile(APng);
    SetLength(Result, Png.Width * Png.Height);
    for var Y := 0 to Png.Height - 1 do
      for var X := 0 to Png.Width - 1 do
        Result[Y * Png.Width + X] := Png.Pixels[X, Y];
  finally
    Png.Free;
  end;
end;

function ColorEn(const APng: string; X, Y: Integer): string;
begin
  Result := '';
  if not FileExists(APng) then
    Exit;
  var Png := TPngImage.Create;
  try
    try
      Png.LoadFromFile(APng);
    except
      on EPNGError do
        Exit;
    end;
    if (X < Png.Width) and (Y < Png.Height) then
    begin
      var C := Png.Pixels[X, Y];
      Result := Format('#%.2x%.2x%.2x', [GetRValue(C), GetGValue(C), GetBValue(C)]);
    end;
  finally
    Png.Free;
  end;
end;

function EsColor(const APng: string; X, Y: Integer; AColor: TColor; ATolerancia: Integer): Boolean;
begin
  var Es := ColorEn(APng, X, Y);
  Result := (Es <> '') and (Abs(StrToInt('$' + Copy(Es, 2, 2)) - GetRValue(AColor)) <= ATolerancia) and
    (Abs(StrToInt('$' + Copy(Es, 4, 2)) - GetGValue(AColor)) <= ATolerancia) and
    (Abs(StrToInt('$' + Copy(Es, 6, 2)) - GetBValue(AColor)) <= ATolerancia);
end;

function PixelesOscuros(const APng: string): TArray<TPoint>;
begin
  Result := nil;
  if not FileExists(APng) then
    Exit;
  var Cuales := Pixeles(APng);
  var Ancho := StrToInt(MedidaDelPng(BytesDe(APng)).Split(['x'])[0]);
  for var I := 0 to High(Cuales) do
    if GetRValue(Cuales[I]) + GetGValue(Cuales[I]) + GetBValue(Cuales[I]) < 300 then
      Result := Result + [Point(I mod Ancho, I div Ancho)];
end;

function Pixeles(const APng: string; const APuntos: array of TPoint): TArray<TColor>;
begin
  Result := nil;
  var Png := TPngImage.Create;
  try
    Png.LoadFromFile(APng);
    for var P in APuntos do
    begin
      Exige((P.X < Png.Width) and (P.Y < Png.Height), Format('%d,%d no esta en %s', [P.X, P.Y, APng]));
      Result := Result + [Png.Pixels[P.X, P.Y]];
    end;
  finally
    Png.Free;
  end;
end;

function GetFileInformationByHandleEx(AFichero: THandle; AClase: Integer; AInfo: Pointer; ATam: DWORD): BOOL; stdcall;
  external kernel32;

{ Si pudo preguntarlo, y lo que dice. }
function LeeMayusculas(const ACarpeta: string; out ADistingue: Boolean): Boolean;
const
  FileCaseSensitiveInfo = 23;
var
  Marca: DWORD;
begin
  ADistingue := False;
  var H := CreateFile(PChar(ACarpeta), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_BACKUP_SEMANTICS, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit(False);
  try
    Marca := 0;
    Result := GetFileInformationByHandleEx(H, FileCaseSensitiveInfo, @Marca, SizeOf(Marca));
    ADistingue := Result and (Marca and 1 <> 0);
  finally
    CloseHandle(H);
  end;
end;

function CarpetaDistingue(const ACarpeta: string): Boolean;
begin
  LeeMayusculas(ACarpeta, Result);
end;

function DistingueMayusculas(const ACarpeta: string; ASi: Boolean): Boolean;
var
  Ahora: Boolean;
begin
  Ejecuta(['fsutil', 'file', 'setCaseSensitiveInfo', ACarpeta, (if ASi then 'enable' else 'disable')]);
  Result := LeeMayusculas(ACarpeta, Ahora) and (Ahora = ASi);
end;

function JunctionNt(const AEnlace, ADestinoNt: string): Boolean;
const
  FSCTL_SET_REPARSE_POINT = $000900A4;
  IO_REPARSE_TAG_MOUNT_POINT = $A0000003;
var
  Trozo: array[0..1023] of Byte;
  N: DWORD;
begin
  CreaCarpeta(AEnlace);
  var H := CreateFile(PChar(AEnlace), GENERIC_WRITE, 0, nil, OPEN_EXISTING,
    FILE_FLAG_OPEN_REPARSE_POINT or FILE_FLAG_BACKUP_SEMANTICS, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit(False);
  try
    var Largo := Length(ADestinoNt) * 2;
    Exige(Largo < 900, 'un destino demasiado largo');
    FillChar(Trozo, SizeOf(Trozo), 0);
    PCardinal(@Trozo[0])^ := IO_REPARSE_TAG_MOUNT_POINT;
    PWord(@Trozo[4])^ := 8 + Largo + 4;     // lo que sigue a la cabecera: cuatro numeros, el destino y dos ceros finales
    PWord(@Trozo[10])^ := Largo;            // el largo del destino
    PWord(@Trozo[12])^ := Largo + 2;        // donde empieza el nombre que se ensena, vacio
    Move(ADestinoNt[1], Trozo[16], Largo);
    Result := DeviceIoControl(H, FSCTL_SET_REPARSE_POINT, @Trozo, 8 + 8 + Largo + 4, nil, 0, N, nil);
  finally
    CloseHandle(H);
  end;
  Result := Result and EsEnlace(AEnlace);
end;

initialization
  // Winapi.TlHelp32 se carga sola la primera vez, y se da por cargada ANTES de tener sus direcciones: dos hilos que la estrenaran a la
  // vez, y uno llamaba a la direccion 0 (medido el 29-dic-2026, plazo_con_latidos_138). Se estrena aqui, con uno solo
  CloseHandle(CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0));

end.
