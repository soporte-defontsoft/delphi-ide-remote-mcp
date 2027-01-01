unit Bat.Handles;

{ Los handles que un proceso puede heredar de otro, preguntados a Windows: si un motor se llevo el socket del servidor. Solo miran
  procesos de la bateria. }

interface

uses
  System.SysUtils, Bat.Maquina;

type
  TSocketHeredable = record
    Handle: NativeUInt;
    Puerto: Integer; // el suyo de este lado; 0, el que no tiene
    Nombre: string;
  end;

{ Los sockets HEREDABLES que tiene abiertos ese proceso. }
function SocketsDe(APid: Integer): TArray<TSocketHeredable>;
{ Si entre ellos hay uno de ese puerto. }
function HeredaElPuerto(APid, APuerto: Integer): Boolean;
{ 'FREE', o 'BUSY winerror=N', de querer ese puerto de 127.0.0.1 en exclusiva. }
function EstadoDelPuerto(APuerto: Integer): string;
{ Un servidor lanzado a mano (la bandeja, otra forma de su linea de ordenes): si en ese plazo escucha en su puerto. }
function LevantaElPuerto(APrograma: TPrograma; APuerto: Integer; ASegundos: Double = 40): Boolean;
{ Los de ese nombre que cuelgan de APadre, a cualquier altura. }
function DescendientesDe(APadre: Integer; const AExe: string): TArray<Integer>;
{ Un programa sin ventana que hereda ESE handle y ninguno mas. Devuelve su proceso; lo cierra quien llama. }
function LanzaHeredando(const AOrden: string; AHandle: THandle; out APid: Integer): THandle;
{ Si ese proceso tiene abierto un evento con ese nombre. }
function TieneElEvento(APid: Integer; const ANombre: string): Boolean;

implementation

uses
  Winapi.Windows, Winapi.TlHelp32, Winapi.Winsock2, System.Generics.Collections, Bat.Arnes, Bat.Prueba;

const
  PROCESS_HANDLE_INFORMATION = 51;
  OBJECT_NAME_INFORMATION = 1;

type
  TEntrada = packed record
    Valor, Cuantos, Punteros: NativeUInt;
    Acceso, Tipo, Atributos, Nada: DWORD;
  end;
  PEntrada = ^TEntrada;
  TMira = reference to function(const AEntrada: TEntrada; ACopia: THandle): Boolean; // True, y no sigue
  { STARTUPINFOEX, que Winapi.Windows no trae. }
  TArranqueConLista = record
    StartupInfo: TStartupInfo;
    lpAttributeList: PProcThreadAttributeList;
  end;

function NtQueryInformationProcess(AProceso: THandle; AClase: ULONG; ADonde: Pointer; ALargo: ULONG; out AHace: ULONG): Integer; stdcall;
  external 'ntdll.dll';
function NtQueryObject(AHandle: THandle; AClase: ULONG; ADonde: Pointer; ALargo: ULONG; out AHace: ULONG): Integer; stdcall;
  external 'ntdll.dll';

{ Cada handle suyo con ese acceso, y AHeredable si solo los que se heredan; la copia vale mientras lo mira. }
procedure Recorre(APid: Integer; AAcceso: DWORD; AHeredable: Boolean; AMira: TMira);
var
  Datos: TBytes;
  Hace: ULONG;
  Copia: THandle;
begin
  var Proceso := OpenProcess(PROCESS_DUP_HANDLE or PROCESS_QUERY_INFORMATION, False, APid);
  Win32Check(Proceso <> 0);
  try
    SetLength(Datos, 1024 * 1024);
    var E := NtQueryInformationProcess(Proceso, PROCESS_HANDLE_INFORMATION, Datos, Length(Datos), Hace);
    if E <> 0 then
      raise EBateria.CreateFmt('sin la lista de handles de %d: %.8x', [APid, E]);
    var Una: PEntrada := PEntrada(@Datos[2 * SizeOf(NativeUInt)]);
    for var I := 1 to PNativeUInt(@Datos[0])^ do
    begin
      if (Una.Acceso = AAcceso) and (not AHeredable or (Una.Atributos and 2 <> 0)) and
        DuplicateHandle(Proceso, Una.Valor, GetCurrentProcess, @Copia, 0, False, DUPLICATE_SAME_ACCESS) then
      try
        if AMira(Una^, Copia) then
          Exit;
      finally
        CloseHandle(Copia);
      end;
      Inc(Una);
    end;
  finally
    CloseHandle(Proceso);
  end;
end;

{ El nombre del objeto; de uno que no lo da, ''. }
function NombreDelObjeto(AHandle: THandle): string;
var
  Datos: array [0 .. 4095] of Byte;
  Hace: ULONG;
begin
  Result := '';
  if (NtQueryObject(AHandle, OBJECT_NAME_INFORMATION, @Datos, SizeOf(Datos), Hace) = 0) and (PPointer(@Datos[SizeOf(Pointer)])^ <> nil) then
    SetString(Result, PChar(PPointer(@Datos[SizeOf(Pointer)])^), PWord(@Datos[0])^ div 2);
end;

function SocketsDe(APid: Integer): TArray<TSocketHeredable>;
var
  Salen: TArray<TSocketHeredable>;
begin
  Salen := nil;
  Recorre(APid, $16019F, True,
    function(const AEntrada: TEntrada; ACopia: THandle): Boolean
    var
      S: TSocketHeredable;
      Donde: TSockAddrIn;
    begin
      S := Default(TSocketHeredable);
      S.Handle := AEntrada.Valor;
      S.Nombre := NombreDelObjeto(ACopia);
      var Largo: Integer := SizeOf(Donde);
      if getsockname(ACopia, TSockAddr(Donde), Largo) = 0 then
        S.Puerto := ntohs(Donde.sin_port);
      Salen := Salen + [S];
      Result := False;
    end);
  Result := Salen;
end;

function HeredaElPuerto(APid, APuerto: Integer): Boolean;
begin
  Result := False;
  for var S in SocketsDe(APid) do
    if S.Puerto = APuerto then
      Exit(True);
end;

function LevantaElPuerto(APrograma: TPrograma; APuerto: Integer; ASegundos: Double): Boolean;
begin
  var Fin := Segundos + ASegundos;
  while APrograma.Vivo and (EstadoDelPuerto(APuerto) = 'FREE') and (Segundos < Fin) do
    Sleep(100);
  Result := APrograma.Vivo and (EstadoDelPuerto(APuerto) <> 'FREE');
end;

function EstadoDelPuerto(APuerto: Integer): string;
var
  Donde: TSockAddrIn;
  Si: Integer;
begin
  var S := socket(AF_INET, SOCK_STREAM, 0);
  if S = INVALID_SOCKET then
    RaiseLastOSError(WSAGetLastError);
  try
    Si := 1;
    setsockopt(S, SOL_SOCKET, not SO_REUSEADDR {SO_EXCLUSIVEADDRUSE}, PAnsiChar(@Si), SizeOf(Si));
    Donde := Default(TSockAddrIn);
    Donde.sin_family := AF_INET;
    Donde.sin_port := htons(APuerto);
    Donde.sin_addr.S_addr := inet_addr('127.0.0.1');
    if bind(S, TSockAddr(Donde), SizeOf(Donde)) = 0 then
      Result := 'FREE'
    else
      Result := 'BUSY winerror=' + WSAGetLastError.ToString;
  finally
    closesocket(S);
  end;
end;

function DescendientesDe(APadre: Integer; const AExe: string): TArray<Integer>;
var
  P: TProcessEntry32;
  Todos: TArray<TProcessEntry32>;
  Suyos: TArray<Integer>;
begin
  Todos := nil;
  Result := nil;
  var Foto := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  Win32Check(Foto <> INVALID_HANDLE_VALUE);
  try
    P.dwSize := SizeOf(P);
    var Sigue := Process32First(Foto, P);
    while Sigue do
    begin
      Todos := Todos + [P];
      Sigue := Process32Next(Foto, P);
    end;
  finally
    CloseHandle(Foto);
  end;
  Suyos := [APadre];
  var I := 0;
  while I < Length(Suyos) do
  begin
    for var Uno in Todos do
      if (Integer(Uno.th32ParentProcessID) = Suyos[I]) and (TArray.IndexOf<Integer>(Suyos, Uno.th32ProcessID) < 0) then
      begin
        Suyos := Suyos + [Integer(Uno.th32ProcessID)];
        if SameText(string(Uno.szExeFile), AExe) then
          Result := Result + [Integer(Uno.th32ProcessID)];
      end;
    Inc(I);
  end;
end;

function LanzaHeredando(const AOrden: string; AHandle: THandle; out APid: Integer): THandle;
var
  SI: TArranqueConLista;
  PI: TProcessInformation;
  Largo: NativeUInt;
begin
  SI := Default(TArranqueConLista);
  SI.StartupInfo.cb := SizeOf(SI);
  Largo := 0;
  InitializeProcThreadAttributeList(PProcThreadAttributeList(nil), 1, 0, Largo);
  var Lista: TBytes;
  SetLength(Lista, Largo);
  SI.lpAttributeList := PProcThreadAttributeList(Lista);
  Win32Check(InitializeProcThreadAttributeList(SI.lpAttributeList, 1, 0, Largo));
  try
    Win32Check(UpdateProcThreadAttribute(SI.lpAttributeList, 0, $20002 {PROC_THREAD_ATTRIBUTE_HANDLE_LIST}, @AHandle, SizeOf(AHandle), nil,
      PNativeUInt(nil)^));
    var Orden := AOrden;
    UniqueString(Orden);
    Win32Check(CreateProcess(nil, PChar(Orden), nil, nil, True, CREATE_NO_WINDOW or $80000 {EXTENDED_STARTUPINFO_PRESENT}, nil, nil,
      SI.StartupInfo, PI));
    CloseHandle(PI.hThread);
    Result := PI.hProcess;
    APid := PI.dwProcessId;
  finally
    DeleteProcThreadAttributeList(SI.lpAttributeList);
  end;
end;

function TieneElEvento(APid: Integer; const ANombre: string): Boolean;
var
  Esta: Boolean;
begin
  Esta := False;
  Recorre(APid, $1F0003 {EVENT_ALL_ACCESS}, False,
    function(const AEntrada: TEntrada; ACopia: THandle): Boolean
    begin
      Esta := NombreDelObjeto(ACopia).EndsWith('\' + ANombre);
      Result := Esta;
    end);
  Result := Esta;
end;

end.
