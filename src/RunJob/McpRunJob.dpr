program McpRunJob;

{ EL LANZADOR: lo que PAServer ejecuta en el destino por cada trabajo remoto,
  en Linux y en Windows, con el MISMO comportamiento.

  paclient no tiene operacion "ejecuta con argumentos": sube ficheros, y un
  flag del --put hace que PAServer arranque el fichero subido SIN argumentos
  y ESPERE a que termine (paclient bloqueado mientras tanto). Medido el
  2026-09-22 en Zorin, Fedora y Windows: flag 3 arranca un ELF, flag 5 un PE
  (en Linux flag 5 es "/bin/sh fichero", que no sirve para un binario). Hasta
  esa fecha en Linux se subia un guion /bin/sh compuesto por el servidor y en
  Windows este programa: dos escritores, dos lectores, dos ramas. Decision de
  David: UNA rama. El servidor escribe run-<job>.job y sube este programa con
  el nombre run-<job> (Linux) o run-<job>.exe (Windows); lo demas es igual.

  run-<job>.job (UTF-8, una cosa por linea): el binario, el fichero de salida,
  los milisegundos que este programa espera al otro, y despues UN ARGUMENTO POR
  LINEA. Sin shell: los argumentos van de aqui al argv del programa tal cual, asi
  que no hay nada que blindar ni que escapar.

  Lo que hace, en este orden:
    1. lee y borra su .job;
    2. escribe ___ENV= : en Linux completa el entorno grafico que FALTE
       (XDG_RUNTIME_DIR, D-Bus, WAYLAND_DISPLAY, DISPLAY, XAUTHORITY) desde la
       sesion del usuario -un PAServer que corre como servicio nace sin el- y
       cuenta que anadio; en Windows dice en que SESION corre (la 0 es la de
       los servicios y no tiene escritorio);
    3. comprueba la FIRMA del binario (ELF o MZ): solo se ejecuta lo que ese
       proyecto desplego, y un guion que hubiera al lado no vale;
    4. lo arranca DESATENDIDO con la salida en <job>.out, espera a que acabe lo
       que diga el .job y se va, acabara o no. PAServer retiene a paclient
       mientras este programa vive: el servidor se entera del final en el acto,
       sin sondear (Q2 de la 1.40; hasta la 1.39 se iba nada mas arrancarlo, y
       el servidor dormia entre un viaje y otro). A los demas clientes PAServer
       los atiende igual (medido);
    5. deja un VIGIA que espera al programa y remata la salida con
       ___RC=<codigo>: en Linux un proceso hijo (fork + setsid), en Windows
       una copia de si mismo (<job>.wait.<pid>.exe), porque PAServer borra
       run-<job>.exe en cuanto este proceso termina;
    6. apunta el PID del programa en <job>.pid mientras vive (el vigia lo
       borra al terminar). Es lo que hace posible MATARLO: un .job cuyo
       binario es el verbo @kill y cuyo argumento es el id de otro trabajo
       lee ese .pid -de ESTA carpeta, nunca de otra- y mata ese proceso.
       Solo se puede matar lo que este lanzador arranco para ese proyecto.

  En la carpeta del nodo de escritorio, en Linux, este programa se QUEDA (lo sube y lo
  sella el servidor con el nodo): son 3 MB que viajaban en cada gesto, 0,33 s medidos en
  los dos Linux (Q2 de la 1.40). Lo que se sube entonces como run-<job> es un guion fijo
  de una linea que lo llama con su propio nombre (Lsp.RemoteRun.GUION_DEL_RESIDENTE), y
  por ese nombre sabe el trabajo. La carpeta es siempre la de ESTE programa.

  Nada se instala en el destino. }

{ SIN consola (sin la directiva APPTYPE CONSOLE): PAServer lo arranca tal
  cual, y como programa de consola cada gesto abria una ventana de consola en
  el escritorio del usuario (medido 2026-09-22: aparecia en la lista de
  ventanas). Nada de lo que escribe va por stdout: todo va al fichero de
  salida del trabajo. }
{$R *.res}

uses
{$IFDEF MSWINDOWS}
  Winapi.Windows,
  Lsp.ProcessLaunch in '..\Server\Lsp.ProcessLaunch.pas',
{$ENDIF}
{$IFDEF LINUX}
  Posix.Base,
  Posix.SysTypes,
  Posix.Unistd,
  Posix.Stdlib,
  Posix.SysStat,
  Posix.SysWait,
  Posix.Fcntl,
  Posix.Signal,
  Mld.Sesion in '..\DesktopNode\Mld.Sesion.pas', // EL detector, el mismo que el nodo
  Mld.Dyn in '..\DesktopNode\Mld.Dyn.pas',
  Mld.DBus in '..\DesktopNode\Mld.DBus.pas', // el juez de Mld.Sesion: el entorno que la sesion dio a systemd
{$ENDIF}
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  Mld.Textos in '..\DesktopNode\Mld.Textos.pas', // EL catalogo de mensajes, el del nodo
  Lsp.ErrorMode in '..\Server\Lsp.ErrorMode.pas', // NoErrorDialogs: el mismo que usa el servidor con sus hijos
  Lsp.NombresDeTrabajo in '..\Server\Lsp.NombresDeTrabajo.pas', // LOS nombres de un trabajo, los del servidor
  System.Classes;

{$IFDEF MSWINDOWS}
const
  PROCESS_QUERY_LIMITED_INFORMATION = $1000; // no esta en Winapi.Windows
{$ENDIF}

{ La senal de MatarProceso a su llamador: el pid ya no existe (el trabajo
  termino), no un fallo al matar. Una constante para quien la escribe y
  quien la lee (estaba escrita a mano dos veces). }
const
  COMO_YA_TERMINADO = 'already finished';
  { El interruptor con el que este programa se relanza como VIGIA de un
    trabajo: lo escribe LanzarYVigilar y lo lee el principio del programa
    (estaba a mano en los dos; forma 17 de la 1.26). }
  MODO_VIGIA = '--wait';
{ Las marcas que el SERVIDOR lee de la salida: del nombrador compartido con
  el nodo y con Lsp.RemoteRun. }
{$I ..\DesktopNode\NodeProtocolo.inc}

{ La ultima linea de un trabajo: su codigo de salida. }
function LineaRC(ACodigo: Int64): string;
begin
  Result := #10 + JOB_RC + IntToStr(ACodigo) + #10;
end;

{ La primera: el entorno grafico, <1|0>|<lo anadido>. }
function LineaEnv(AGrafico: Boolean; const AAnadido: string): string;
begin
  if AGrafico then
    Result := JOB_ENV + JOB_ENV_GRAFICO + JOB_ENV_SEP + AAnadido + #10
  else
    Result := JOB_ENV + JOB_ENV_SIN_GRAFICO + JOB_ENV_SEP + AAnadido + #10;
end;

{ El fichero donde vive el PID de un trabajo mientras corre: <job>.pid, al
  lado de su <job>.out. Un unico nombrador para quien lo escribe (el vigia),
  quien lo borra (el vigia) y quien lo lee (@kill). }
function FicheroPid(const ASalida: string): string;
begin
  Result := TPath.Combine(ExtractFileDir(ASalida), NombreDelPid(TrabajoDeLaSalida(ASalida)));
end;

procedure EscribePid(const ASalida: string; APid: Int64);
begin
  try
    TFile.WriteAllText(FicheroPid(ASalida), IntToStr(APid));
  except
    // sin .pid no se podra matar, pero el trabajo corre igual
  end;
end;

procedure BorraPid(const ASalida: string);
begin
  try
    if FileExists(FicheroPid(ASalida)) then
      DeleteFile(FicheroPid(ASalida));
  except
  end;
end;

{$IFDEF MSWINDOWS}
{ El vigia de un trabajo lleva el PID del programa en su NOMBRE:
  <job>.wait.<pid>.exe. Un deploy fallido (E0017) borra el .pid de la carpeta
  antes de rendirse, pero no puede borrar el vigia mientras vive (el exe esta
  en uso), asi que el pid sobrevive ahi donde el .pid no, y @kill lo
  encuentra. Medido 2026-09-23 en una maquina de la red: GUI huerfana dos veces. Un
  solo nombrador y su inversa, los de Lsp.NombresDeTrabajo (NombreDelVigia,
  PidDelNombreDeVigia), que comparte el servidor. }
function NombreVigia(const ACarpeta, AJobId: string; APid: DWORD): string;
begin
  Result := ACarpeta + '\' + Lsp.NombresDeTrabajo.NombreDelVigia(AJobId, APid);
end;

function PidDelVigia(const ACarpeta, AJobId: string): Int64;
var
  SR: TSearchRec;
begin
  Result := 0;
  if FindFirst(ACarpeta + '\' + MascaraDeLosVigiasDe(AJobId), faAnyFile, SR) = 0 then
  try
    repeat
      Result := PidDelNombreDeVigia(AJobId, SR.Name);
    until (Result > 0) or (FindNext(SR) <> 0);
  finally
    FindClose(SR);
  end;
end;
{$ELSE}
{ En Linux el vigia es un proceso hijo sin fichero: sin .pid no hay de donde
  sacar el pid, y esta funcion existe para que @kill sea un solo codigo. }
function PidDelVigia(const ACarpeta, AJobId: string): Int64;
begin
  Result := 0;
end;
{$ENDIF}

{ Anade texto (UTF-8) al final del fichero de salida, compartiendolo: el
  programa lanzado escribe en el mismo fichero y paclient lo lee mientras.
  ACrear=False (el vigia, al rematar): si el servidor ya se llevo y borro la
  salida -un trabajo que siguio vivo tras el plazo, o uno matado-, no se
  resucita un fichero que nadie va a leer. }
procedure Anade(const AFichero, ATexto: string; ACrear: Boolean = True);
{$IFDEF MSWINDOWS}
var
  H: THandle;
  B: TBytes;
  Escritos: DWORD;
  Modo: DWORD;
begin
  if ACrear then
    Modo := OPEN_ALWAYS
  else
    Modo := OPEN_EXISTING;
  H := CreateFile(PChar(AFichero), FILE_APPEND_DATA,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    Modo, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  try
    B := TEncoding.UTF8.GetBytes(ATexto);
    if Length(B) > 0 then
      WriteFile(H, B[0], Length(B), Escritos, nil);
  finally
    CloseHandle(H);
  end;
end;
{$ELSE}
var
  Fd, Flags: Integer;
  B: TBytes;
begin
  Flags := O_WRONLY or O_APPEND;
  if ACrear then
    Flags := Flags or O_CREAT;
  Fd := Posix.Fcntl.open(PAnsiChar(UTF8String(AFichero)), Flags,
    S_IRUSR or S_IWUSR or S_IRGRP or S_IROTH);
  if Fd < 0 then
    Exit;
  try
    B := TEncoding.UTF8.GetBytes(ATexto);
    if Length(B) > 0 then
      __write(Fd, @B[0], Length(B));
  finally
    __close(Fd);
  end;
end;
{$ENDIF}

{ La firma: ELF (7F 45 4C 46) o PE (MZ). Lo mismo que comprobaba el guion. }
function EsBinarioNativo(const AFichero: string): Boolean;
var
  F: TFileStream;
  Firma: array[0..3] of Byte;
begin
  Result := False;
  try
    F := TFileStream.Create(AFichero, fmOpenRead or fmShareDenyNone);
    try
      if F.Read(Firma, 4) < 2 then
        Exit;
      Result := ((Firma[0] = $7F) and (Firma[1] = Ord('E')) and
                 (Firma[2] = Ord('L')) and (Firma[3] = Ord('F'))) or
                ((Firma[0] = Ord('M')) and (Firma[1] = Ord('Z')));
    finally
      F.Free;
    end;
  except
    Result := False;
  end;
end;

{$IFDEF LINUX}
function EsSocket(const APath: string): Boolean;
var
  St: _stat;
begin
  Result := (stat(PAnsiChar(UTF8String(APath)), St) = 0) and
    ((St.st_mode and S_IFMT) = S_IFSOCK);
end;

function Entorno(const ANombre: string): string;
var
  P: MarshaledAString;
begin
  P := getenv(PAnsiChar(UTF8String(ANombre)));
  if P = nil then
    Result := ''
  else
    Result := string(UTF8String(P));
end;

procedure PonEntorno(const ANombre, AValor: string);
begin
  setenv(PAnsiChar(UTF8String(ANombre)), PAnsiChar(UTF8String(AValor)), 1);
end;

{ El entorno grafico de la sesion del usuario, solo lo que FALTE. Es lo que
  hacia el guion /bin/sh hasta el 2026-09-22, en codigo. Devuelve la linea
  ___ENV= con el mismo formato que lee el servidor: <1|0>|<lo anadido>. }
function CompletaEntornoGrafico: string;
var
  Runtime, Anadido: string;
  Sesion: TSesionGrafica;
begin
  Anadido := '';
  Runtime := Entorno('XDG_RUNTIME_DIR');
  if (Runtime = '') and TDirectory.Exists(RuntimeDelUsuario) then
  begin
    Runtime := RuntimeDelUsuario;
    PonEntorno('XDG_RUNTIME_DIR', Runtime);
    Anadido := Anadido + ' XDG_RUNTIME_DIR';
  end;
  if (Entorno('DBUS_SESSION_BUS_ADDRESS') = '') and (Runtime <> '') and
     EsSocket(Runtime + '/bus') then
  begin
    PonEntorno('DBUS_SESSION_BUS_ADDRESS', 'unix:path=' + Runtime + '/bus');
    Anadido := Anadido + ' DBUS_SESSION_BUS_ADDRESS';
  end;
  // La sesion de ESTE usuario, por el detector que comparte con el nodo
  // (Mld.Sesion): aqui solo se miraba X0, de cualquier dueno, y el nodo
  // decia otra cosa (revision del 26-sep-2026).
  Sesion := SesionGrafica;
  if (Entorno('WAYLAND_DISPLAY') = '') and (Sesion.WaylandDisplay <> '') then
  begin
    PonEntorno('WAYLAND_DISPLAY', Sesion.WaylandDisplay);
    Anadido := Anadido + ' WAYLAND_DISPLAY';
  end;
  // DISPLAY y XAUTHORITY: LA regla del entorno X, la que comparte con el nodo
  // (Mld.Sesion; la escribian los dos, y el nodo adivinaba ':0': N6 del cierre
  // de la 1.32.0)
  for var Puesta in CompletaEntornoX(Sesion) do
    Anadido := Anadido + ' ' + Puesta;
  // un DISPLAY heredado de una sesion que ya se cerro no es un entorno
  Result := LineaEnv(Sesion.Hay and
    ((Entorno('DISPLAY') <> '') or (Entorno('WAYLAND_DISPLAY') <> '')), Anadido.Trim);
end;

{ Arranca el programa desatendido y deja un vigia. El VIGIA es el primer hijo
  (fork + setsid, fuera de la sesion de PAServer): el es quien arranca el
  programa, espera su final y remata la salida con ___RC=. Este proceso -el
  que PAServer espera- vuelve cuando el vigia acaba, con la salida ya rematada, o
  a los AEsperaMs: el programa y su vigia siguen. }
procedure LanzarYVigilar(const AExe, ACarpeta, ASalida: string;
  const AArgs: TArray<string>; AEsperaMs: Integer);
const
  SONDEO_DEL_VIGIA = 5;
var
  Reloj: TStopwatch;
  Vigia, Hijo: pid_t;
  Estado, Codigo, Fd, I: Integer;
  Strs: TArray<UTF8String>;
  Ptrs: TArray<MarshaledAString>;
begin
  Vigia := fork;
  if Vigia < 0 then
  begin
    Anade(ASalida, MsgText(SR_JOB_FORK_VIGIA_FALLO) + LineaRC(-1));
    Exit;
  end;
  if Vigia > 0 then
  begin
    Reloj := TStopwatch.StartNew;
    while (Reloj.ElapsedMilliseconds < AEsperaMs) and (waitpid(Vigia, @Estado, WNOHANG) = 0) do
      Sleep(SONDEO_DEL_VIGIA);
    Exit; // el lanzador se va: PAServer y paclient quedan libres
  end;
  // --- el vigia
  setsid;
  Hijo := fork;
  if Hijo < 0 then
  begin
    Anade(ASalida, MsgText(SR_JOB_FORK_PROGRAMA_FALLO) + LineaRC(-1));
    _exit(1);
  end;
  if Hijo > 0 then
    EscribePid(ASalida, Hijo);
  if Hijo = 0 then
  begin
    // --- el programa: salida al fichero, entrada de /dev/null, y execv
    Fd := Posix.Fcntl.open(PAnsiChar(UTF8String(ASalida)),
      O_WRONLY or O_APPEND or O_CREAT, S_IRUSR or S_IWUSR or S_IRGRP or S_IROTH);
    if Fd >= 0 then
    begin
      dup2(Fd, 1);
      dup2(Fd, 2);
      if Fd > 2 then
        __close(Fd);
    end;
    Fd := Posix.Fcntl.open('/dev/null', O_RDONLY);
    if Fd >= 0 then
    begin
      dup2(Fd, 0);
      if Fd > 2 then
        __close(Fd);
    end;
    // __chdir es la de POSIX (chdir a secas es la ChDir de System: pide un
    // string y lanza una excepcion, y aqui estamos en el hijo)
    if __chdir(PAnsiChar(UTF8String(ACarpeta))) <> 0 then
    begin
      Anade(ASalida, MsgFmt(SR_JOB_NO_PUDE_ENTRAR_FMT, [ACarpeta,
        SysErrorMessage(GetLastError)]) + #10);
      _exit(127);
    end;
    SetLength(Strs, Length(AArgs) + 1);
    SetLength(Ptrs, Length(AArgs) + 2);
    Strs[0] := UTF8String(AExe);
    Ptrs[0] := MarshaledAString(PAnsiChar(Strs[0]));
    for I := 0 to High(AArgs) do
    begin
      Strs[I + 1] := UTF8String(AArgs[I]);
      Ptrs[I + 1] := MarshaledAString(PAnsiChar(Strs[I + 1]));
    end;
    Ptrs[Length(AArgs) + 1] := nil;
    execv(MarshaledAString(PAnsiChar(Strs[0])), @Ptrs[0]);
    // solo se llega aqui si execv fallo
    Anade(ASalida, MsgFmt(SR_JOB_NO_PUDE_ARRANCAR_FMT, [AExe,
      SysErrorMessage(GetLastError)]) + #10);
    _exit(127);
  end;
  // --- el vigia espera y remata
  Estado := 0;
  if waitpid(Hijo, @Estado, 0) < 0 then
    Codigo := -1
  else if (Estado and $7F) = 0 then
    Codigo := (Estado shr 8) and $FF   // WEXITSTATUS
  else
    Codigo := JOB_RC_SENAL_BASE + (Estado and $7F);  // muerto por senal, como el shell
  BorraPid(ASalida);
  Anade(ASalida, LineaRC(Codigo), False);
  _exit(0);
end;

{ Mata el proceso de un trabajo de ESTA carpeta: SIGTERM, tres segundos de
  gracia, y SIGKILL si sigue. Nada mas: el PID sale del .pid que escribio el
  vigia, nunca de quien llama - y, como en Windows, antes de matar se
  comprueba que ese proceso ejecuta un binario de ESTA carpeta. Se daba por
  hecho que el vigia borraba siempre el .pid; un reinicio del destino los
  mata a los dos sin borrarlo, y el pid es despues de otro (E1 de
  cierre-1-37-0). }
function MatarProceso(APid: Int64; const ACarpeta: string; out AComo: string): Boolean;
var
  I, N: Integer;
  Buf, Real: array [0 .. 8191] of AnsiChar;
  Suyo: UTF8String;
begin
  // /proc/<pid>/exe: el binario que ejecuta, dicho por el nucleo. Sin el, no hay proceso con ese pid (o
  // acabo y nadie lo ha recogido): un trabajo terminado, no un fallo al matar
  AComo := COMO_YA_TERMINADO;
  if kill(APid, 0) <> 0 then
    Exit(False);
  N := readlink(MarshaledAString(PAnsiChar(UTF8String('/proc/' + IntToStr(APid) + '/exe'))), MarshaledAString(@Buf[0]), Length(Buf));
  if (N < 0) and not DirectoryExists('/proc/' + IntToStr(APid) + '/fd') then
    Exit(False);
  AComo := MsgText(SF_JOB_PID_DE_OTRO_PROGRAMA);
  var Suya := ACarpeta;
  if realpath(MarshaledAString(PAnsiChar(UTF8String(ACarpeta))), MarshaledAString(@Real[0])) <> nil then
    Suya := UTF8ToString(PAnsiChar(@Real[0]));
  if N <= 0 then
    Exit(False); // de otro usuario: no se deja ni mirar
  SetString(Suyo, PAnsiChar(@Buf[0]), N);
  if not UTF8ToString(Suyo).StartsWith(IncludeTrailingPathDelimiter(Suya)) then
    Exit(False);
  AComo := '';
  Result := kill(APid, SIGTERM) = 0;
  if not Result then
    Exit;
  for I := 1 to 30 do
  begin
    Sleep(100);
    if kill(APid, 0) <> 0 then
    begin
      AComo := 'SIGTERM';
      Exit;
    end;
  end;
  kill(APid, SIGKILL);
  AComo := MsgText(SF_JOB_SIGKILL_NO_ATENDIO);
end;
{$ENDIF}

{$IFDEF MSWINDOWS}
function SesionPropia: DWORD;
begin
  if not ProcessIdToSessionId(GetCurrentProcessId, Result) then
    Result := 0;
end;

{ El vigia: espera al proceso y remata la salida con el centinela. Con
  AProceso (el handle del programa, HEREDADO del lanzador) no hace falta
  abrirlo por PID: un programa corto ya habia terminado cuando el vigia
  llegaba a OpenProcess, este fallaba y el codigo de salida se perdia
  (___RC=-1 con el programa en verde; medido 2026-09-23 en Windows). }
procedure Vigilar(APid: DWORD; const ASalida: string; AProceso: THandle = 0);
var
  H: THandle;
  Codigo: DWORD;
begin
  if AProceso <> 0 then
    H := AProceso
  else
    H := OpenProcess(SYNCHRONIZE or PROCESS_QUERY_LIMITED_INFORMATION, False, APid);
  if H = 0 then
  begin
    Anade(ASalida, LineaRC(-1));
    Exit;
  end;
  try
    WaitForSingleObject(H, INFINITE);
    if not GetExitCodeProcess(H, Codigo) then
      Codigo := DWORD(-1);
  finally
    CloseHandle(H);
  end;
  BorraPid(ASalida);
  Anade(ASalida, LineaRC(Integer(Codigo)), False);
end;

function QueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD;
  lpExeName: PWideChar; var lpdwSize: DWORD): BOOL; stdcall; external kernel32;

{ La forma LARGA de una ruta: la carpeta puede llegar como C:\Users\ABCDEF~1\...
  (8.3) y el sistema da el binario del proceso como C:\Users\abcdefghij\...;
  comparadas tal cual no casaban y kill decia "otro programa" del suyo
  (medido 2026-09-23 en la bateria, que vive en %TEMP%). }
function RutaLarga(const APath: string): string;
const
  SIN_TOPE = '\\?\'; // sin el, Windows no mira una de mas de MAX_PATH
var
  Buf: TArray<Char>;
begin
  // siempre sin SIN_TOPE: asi puede llegar la carpeta (ParamStr(0) es como lo arrancaron), y el proceso, no
  Result := APath;
  if Result.StartsWith(SIN_TOPE) then
    Delete(Result, 1, Length(SIN_TOPE));
  var Pregunta := Result;
  if (Length(Result) >= MAX_PATH) and (Copy(Result, 2, 2) = ':\') then
    Pregunta := SIN_TOPE + Result;
  var N := GetLongPathNameW(PChar(Pregunta), nil, 0); // cuanto hace falta, con su cero
  if N = 0 then
    Exit;
  SetLength(Buf, N);
  if GetLongPathNameW(PChar(Pregunta), PChar(Buf), N) >= N then
    Exit;
  Result := PChar(Buf);
  if Result.StartsWith(SIN_TOPE) then
    Delete(Result, 1, Length(SIN_TOPE));
end;

{ El binario que ejecuta un proceso, como lo dice Windows; '' si no contesta. Con sitio para cualquiera: con
  el de MAX_PATH no contestaba de uno de ruta larga (medido el 28-dic-2026: 322 letras, error 122), y quien
  mata daba por suyo lo que no pudo comprobar }
function RutaDelProceso(AProceso: THandle): string;
const
  LA_MAS_LARGA = 32768;
var
  Buf: TArray<Char>;
begin
  Result := '';
  SetLength(Buf, LA_MAS_LARGA);
  var N: DWORD := LA_MAS_LARGA;
  if QueryFullProcessImageNameW(AProceso, 0, PChar(Buf), N) then
    SetString(Result, PChar(Buf), N);
end;

{ Mata el proceso de un trabajo de ESTA carpeta. El PID sale del .pid que
  escribio el lanzador o del nombre del vigia, nunca de quien llama - y como
  un PID se reutiliza, antes de matar se comprueba que el proceso ejecuta un
  binario de ESTA carpeta: otra cosa no se toca, ni uno del que no se sabe (V9 de la 1.41). }
function MatarProceso(APid: Int64; const ACarpeta: string; out AComo: string): Boolean;
var
  H: THandle;
begin
  AComo := 'OpenProcess';
  H := OpenProcess(PROCESS_TERMINATE or PROCESS_QUERY_LIMITED_INFORMATION, False, DWORD(APid));
  Result := H <> 0;
  if not Result then
  begin
    // ERROR_INVALID_PARAMETER: no hay ningun proceso con ese pid. El vigia
    // dejo su fichero (con el pid en el nombre) pero el programa ya no esta:
    // un trabajo terminado, no un fallo al matar.
    if GetLastError = ERROR_INVALID_PARAMETER then
      AComo := COMO_YA_TERMINADO;
    Exit;
  end;
  AComo := 'TerminateProcess';
  try
    var Binario := RutaDelProceso(H);
    if Binario = '' then
    begin
      AComo := 'QueryFullProcessImageName';
      Exit(False);
    end;
    if not RutaLarga(Binario).StartsWith(IncludeTrailingPathDelimiter(RutaLarga(ACarpeta)), True) then
    begin
      AComo := MsgText(SF_JOB_PID_DE_OTRO_PROGRAMA);
      Exit(False);
    end;
    Result := TerminateProcess(H, 137);
  finally
    CloseHandle(H);
  end;
end;

{ Arranca un programa con la salida en el fichero y sin ventana de consola.
  Devuelve el PID (0 si no pudo; AError dice por que). }
function Arrancar(const ALinea, ACarpeta, ASalida: string; AHeredar: Boolean;
  out AError: string; AProceso: PHandle = nil;
  AHandleHeredado: THandle = 0): DWORD;
var
  SA: TSecurityAttributes;
  SI: TStartupInfo;
  PI: TProcessInformation;
  HOut, HNul: THandle;
  Linea: string;
begin
  Result := 0;
  AError := '';
  SA.nLength := SizeOf(SA);
  SA.lpSecurityDescriptor := nil;
  SA.bInheritHandle := True;
  HOut := INVALID_HANDLE_VALUE;
  HNul := INVALID_HANDLE_VALUE;
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  if AHeredar then
  begin
    HOut := CreateFile(PChar(ASalida), FILE_APPEND_DATA,
      FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, @SA,
      OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    HNul := CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ, @SA,
      OPEN_EXISTING, 0, 0);
    if HOut = INVALID_HANDLE_VALUE then
    begin
      AError := MsgFmt(SF_JOB_NO_ABRIR_SALIDA_FMT, [ASalida]);
      Exit;
    end;
    SI.dwFlags := STARTF_USESTDHANDLES;
    SI.hStdOutput := HOut;
    SI.hStdError := HOut;
    SI.hStdInput := HNul;
  end;
  Linea := ALinea; // CreateProcess puede modificar el buffer: copia propia
  UniqueString(Linea);
  try
    if not CreateProcessConHandles(Linea, PChar(ACarpeta),
      CREATE_NO_WINDOW or CREATE_SUSPENDED, nil, SI, PI, nil,
      [AHandleHeredado]) then
    begin
      AError := SysErrorMessage(GetLastError);
      Exit;
    end;
    // Suspendido hasta decirle que no abra nunca un cuadro de error
    // (Lsp.ErrorMode). PAServer corre en modo de error 0 y lo que arranca lo
    // hereda: medido el 30-sep-2026 con un programa que se cae, decia modo 0
    // y tardaba 2,4 s en morir, por el informe de errores de Windows. En un
    // destino desatendido nadie contestaria a un cuadro, y el agente recibe
    // igual el codigo con el que acabo el programa.
    NoErrorDialogs(PI.hProcess);
    ResumeThread(PI.hThread);
    Result := PI.dwProcessId;
    CloseHandle(PI.hThread);
    if AProceso <> nil then
      AProceso^ := PI.hProcess // el llamador lo cierra (o se lo pasa al vigia)
    else
      CloseHandle(PI.hProcess);
  finally
    if HOut <> INVALID_HANDLE_VALUE then
      CloseHandle(HOut);
    if HNul <> INVALID_HANDLE_VALUE then
      CloseHandle(HNul);
  end;
end;

{ La gemela de la de Linux: con el vigia puesto espera a que acabe, con la salida
  ya rematada, AEsperaMs como mucho. }
procedure LanzarYVigilar(const AExe, ACarpeta, ASalida, APropio, AJobId: string;
  const AArgs: TArray<string>; AEsperaMs: Integer);
var
  Linea, Vigia, Err: string;
  Pid: DWORD;
  HProc, HVigia: THandle;
begin
  // ComillasSinEscape (Lsp.ProcessLaunch): lo que se lanza aqui es un programa
  // Delphi -el del proyecto, el nodo- y lee su linea con ParamStr, que no tiene
  // escapes; EnComillas, la del CRT de C, le doblaba una barra final y le
  // convertia una comilla en barras (revisor del paisaje de la 1.26, C, medido
  // con un eco Delphi). Una comilla no llega: el servidor la niega antes (RUN-025),
  // y aqui no se compone sin mirarlo (EL juez, LlegaAParamStr; A4 de la 1.27)
  Linea := ComillasSinEscape(AExe);
  for var I := 0 to High(AArgs) do
  begin
    if not LlegaAParamStr(AArgs[I]) then
    begin
      Anade(ASalida, MsgFmt(SR_JOB_ARG_NO_LLEGA_FMT, [I + 1, AArgs[I]]) + LineaRC(-1));
      Exit;
    end;
    Linea := Linea + ' ' + ComillasSinEscape(AArgs[I]);
  end;
  HProc := 0;
  Pid := Arrancar(Linea, ACarpeta, ASalida, True, Err, @HProc);
  if Pid = 0 then
  begin
    Anade(ASalida, MsgFmt(SR_JOB_NO_PUDE_ARRANCAR_FMT, [ExtractFileName(AExe),
      Err]) + LineaRC(-1));
    Exit;
  end;
  EscribePid(ASalida, Pid);
  // el vigia: una copia de este programa, porque PAServer borra run-<job>.exe
  // en cuanto este proceso termina; con el pid en el nombre (ver NombreVigia)
  Vigia := NombreVigia(ACarpeta, AJobId, Pid);
  if not CopyFile(PChar(APropio), PChar(Vigia), False) then
  begin
    Vigilar(Pid, ASalida, HProc); // sin copia posible: se espera aqui, bloqueando
    Exit;
  end;
  // el handle del programa viaja HEREDADO al vigia (ver Vigilar): por eso el
  // vigia declara ese handle en la lista, y su numero vale alli igual
  SetHandleInformation(HProc, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT);
  HVigia := 0;
  if Arrancar(ComillasSinEscape(Vigia) + ' ' + MODO_VIGIA + ' ' + IntToStr(Pid) + ' ' +
    ComillasSinEscape(ASalida) + ' ' + IntToStr(HProc), ACarpeta, ASalida, True, Err, @HVigia, HProc) = 0 then
    Vigilar(Pid, ASalida, HProc)
  else
  begin
    CloseHandle(HProc);
    WaitForSingleObject(HVigia, AEsperaMs);
    CloseHandle(HVigia);
  end;
end;
{$ENDIF}

var
  Propio, Carpeta, JobId, JobFile, Exe, Salida: string;
  Args: TArray<string>;
  Lineas: TStringList;
  I, Espera: Integer;
begin
  try
{$IFDEF MSWINDOWS}
    // ---- modo vigia: run --wait <pid> <fichero de salida> [<handle heredado>]
    if (ParamCount >= 3) and SameText(ParamStr(1), MODO_VIGIA) then
    begin
      Vigilar(StrToIntDef(ParamStr(2), 0), ParamStr(3), THandle(StrToInt64Def(ParamStr(4), 0)));
      Exit;
    end;
{$ENDIF}
    Propio := ParamStr(0);
    // entera: el guion del residente lo llama por una ruta relativa a donde este
    Carpeta := ExtractFileDir(ExpandFileName(Propio));
    // residente: el trabajo lo dice el nombre del guion que lo llama. (En Windows no hay
    // guion: PAServer solo arranca un PE, y sin argumentos)
    if ParamCount = 1 then
      Propio := ParamStr(1);
    // no se usa a mano: lo sube el servidor como run-<trabajo>
    JobId := TrabajoDelLanzador(Propio);
    if JobId = '' then
      Exit;
    JobFile := TPath.Combine(Carpeta, NombreDelTrabajo(JobId));
    if not FileExists(JobFile) then
    begin
      Exit; // sin .job no hay trabajo
    end;
    Lineas := TStringList.Create;
    try
      Lineas.LoadFromFile(JobFile, TEncoding.UTF8);
      if Lineas.Count < 3 then
        Exit;
      // TAL CUAL, como las escribe Lsp.RemoteRun.TrabajoDeEjecucion (su inverso):
      // con Trim, un nombre con un blanco en un extremo (Linux lo admite) se
      // buscaba con otro (WHEN SEEN de F1 de la 1.29)
      Exe := Lineas[0];
      // la salida (y su .pid, FicheroPid) en la HERMANA de la carpeta del proyecto, que un deploy
      // no reescribe: en ella, un deploy sobre un trabajo vivo de Linux se los llevaba y ni
      // output ni kill lo alcanzaban (W16 de la 1.35; EL nombrador, CarpetaDeLosTrabajos)
      Salida := TPath.Combine(CarpetaDeLosTrabajos(Carpeta), Lineas[1]);
      ForceDirectories(ExtractFileDir(Salida));
      // un argumento por linea, TAL CUAL (una linea vacia es un argumento
      // vacio; el servidor no manda lineas de mas)
      Espera := StrToIntDef(Lineas[2], 0);
      SetLength(Args, Lineas.Count - 3);
      for I := 3 to Lineas.Count - 1 do
        Args[I - 3] := Lineas[I];
    finally
      Lineas.Free;
    end;
    DeleteFile(JobFile);

    // 1. el entorno / la sesion
{$IFDEF MSWINDOWS}
    if SesionPropia = 0 then
      Anade(Salida, LineaEnv(False, JOB_ENV_WIN + '0'))
    else
      Anade(Salida, LineaEnv(True, JOB_ENV_WIN + IntToStr(SesionPropia)));
{$ELSE}
    Anade(Salida, CompletaEntornoGrafico);
{$ENDIF}

    // @kill <id>: matar OTRO trabajo de esta carpeta. El PID sale de su .pid
    // (lo escribio el vigia al arrancarlo y lo borra al terminar): sin .pid
    // no hay nada que matar, y un id que no sea de los nuestros no se mira.
    if SameText(Exe, VERBO_MATAR) then // el del servidor (Lsp.NombresDeTrabajo, V196)
    begin
      if (Length(Args) < 1) or not EsIdDeTrabajo(Args[0].Trim) then
        Anade(Salida, MsgText(SR_JOB_KILL_NECESITA_ID) + LineaRC(2))
      else
      begin
        var Pid: Int64 := 0;
        var Origen := '.pid';
        // su .pid, en la carpeta de los trabajos (CarpetaDeLosTrabajos: W16 de la 1.35)
        var DelPid := TPath.Combine(CarpetaDeLosTrabajos(Carpeta), NombreDelPid(Args[0].Trim));
        if FileExists(DelPid) then
        try
          Pid := StrToInt64Def(TFile.ReadAllText(DelPid).Trim, 0);
        except
          Pid := 0;
        end;
        if Pid = 0 then
        begin
          // sin .pid (un deploy fallido se lo llevo): el vigia, que sigue
          // vivo con el programa, lleva el pid en el nombre
          Pid := PidDelVigia(Carpeta, Args[0].Trim);
          Origen := MsgText(SF_JOB_NOMBRE_DEL_VIGIA);
        end;
        if Pid = 0 then
          Anade(Salida, MsgFmt(SN_JOB_NINGUN_TRABAJO_VIVO_FMT, [Args[0].Trim]) + LineaRC(3))
        else
        begin
          var Como := '';
          var Matado := MatarProceso(Pid, Carpeta, Como);
          var Fallo := GetLastError; // el de matarlo, antes de escribir nada
          if Matado then
            Anade(Salida, MsgFmt(SK_JOB_TERMINADO_EL_TRABAJO_FMT, [Args[0].Trim,
              Pid, Origen, Como]) + LineaRC(0))
          else if Como = COMO_YA_TERMINADO then
            Anade(Salida, MsgFmt(SN_JOB_NINGUN_TRABAJO_VIVO_FMT, [Args[0].Trim]) + LineaRC(3))
          else
            Anade(Salida, MsgFmt(SR_JOB_NO_PUDE_MATAR_FMT, [Args[0].Trim,
              Pid, Como, SysErrorMessage(Fallo)]) + LineaRC(1));
          // si no se pudo matar, sigue vivo y su .pid es lo unico que lo encuentra: borrado igual, el segundo
          // intento decia que no habia ningun trabajo vivo (V10 de la 1.41)
          if Matado or (Como = COMO_YA_TERMINADO) or (Como = MsgText(SF_JOB_PID_DE_OTRO_PROGRAMA)) then
            BorraPid(TPath.Combine(CarpetaDeLosTrabajos(Carpeta), NombreDeLaSalida(Args[0].Trim)));
        end;
      end;
      Exit;
    end;

    // 2. solo el binario que ese proyecto desplego, y solo si es nativo.
    //    En Windows el proyecto desplego <Proyecto>.exe y el servidor pide
    //    <Proyecto>: se admite la extension implicita, y nada mas.
    Exe := TPath.Combine(Carpeta, Exe);
{$IFDEF MSWINDOWS}
    if (not FileExists(Exe)) and FileExists(Exe + '.exe') then
      Exe := Exe + '.exe';
{$ENDIF}
    if not FileExists(Exe) then
    begin
      Anade(Salida, MsgFmt(SR_JOB_NO_EXISTE_FMT, [ExtractFileName(Exe)]) + LineaRC(127));
      Exit;
    end;
    if not EsBinarioNativo(Exe) then
    begin
      Anade(Salida, MsgFmt(SR_JOB_NO_EJECUTABLE_NATIVO_FMT, [ExtractFileName(Exe)]) + LineaRC(126));
      Exit;
    end;

    // 3 y 4. arrancar desatendido y dejar el vigia
{$IFDEF MSWINDOWS}
    LanzarYVigilar(Exe, Carpeta, Salida, Propio, JobId, Args, Espera);
{$ELSE}
    LanzarYVigilar(Exe, Carpeta, Salida, Args, Espera);
{$ENDIF}
  except
    on E: Exception do
      if Salida <> '' then
        Anade(Salida, MsgFmt(SR_JOB_EXCEPCION_FMT, [E.ClassName, E.Message]) + LineaRC(-1));
  end;
end.
