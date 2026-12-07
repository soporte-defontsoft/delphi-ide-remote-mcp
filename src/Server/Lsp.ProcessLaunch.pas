unit Lsp.ProcessLaunch;

{ El lanzamiento Windows con herencia explicita. La lista de stdhandles es
  la que ya usaba la jaula de tests; transporte, runner y lanzador remoto
  comparten ahora esa misma regla. Un SID opcional anade el AppContainer.
  El vigia remoto declara tambien el handle del proceso que debe esperar.

  Y la linea de una orden: el troceador con las reglas del CRT (TrocearArgs)
  y su inversa, el compositor (EnComillas). Llegan de Lsp.Args el 9-oct-2026
  sin cambiar una linea: aqui no dependen de nada del servidor, y McpRunJob,
  que enlaza esta unidad, deja su gemela (ComillasWin). }

interface

uses
  Winapi.Windows, System.SysUtils;

function CreateProcessConHandles(const ACmdLine: string; AWorkDir: PChar;
  AFlags: DWORD; AEntorno: Pointer; const ASI: TStartupInfo;
  out API: TProcessInformation; ASid: PSID = nil;
  const AExtra: TArray<THandle> = nil): Boolean;

{ NUL como el stderr de un hijo: un handle HEREDABLE en el que lo que escribe no
  va a ninguna parte; INVALID_HANDLE_VALUE si no se abre. Es del hijo: quien
  lanza lo cierra en cuanto lo lanzo. No es un fichero, no pasa por la puerta de
  escribir. Lo abrian a mano el motor (TLspProcessTransport) y el juez vivo del
  disenador (TProcesoVivo, 1.32.0) }
function NulParaUnHijo: THandle;

{ Trocea una linea de argumentos con las reglas del runtime de C de Windows
  (CommandLineToArgvW), las mismas que aplica git.exe: las comillas dobles
  agrupan y desaparecen ("mis notas.txt" es UNO), "" dentro de comillas es una
  comilla literal, y una barra invertida solo es especial ante una comilla. Es
  el UNICO troceador: el argv que remote-run da al programa, las rutas de stash
  push de delphi_git y el filtro de opciones de git (GitArgDenied/
  GitRemoteDenied), que asi juzga cada argumento TAL COMO lo recibira git. Su
  inversa, aqui al lado, es el compositor EnComillas. Vivia en
  Lsp.RemoteRun y la 1.5.1 le escribio un gemelo en Lsp.Guard (PartirArgs)
  sin verlo: ahora es uno, donde lo alcanzan los dos. }
function TrocearArgs(const AArgs: string): TArray<string>;

{ La INVERSA de TrocearArgs: compone UN argumento para una linea de comando que
  el CRT de Windows (git.exe, spawn directo sin shell) vuelve a trocear EXACTO
  en este argumento. Dobla las barras invertidas que preceden a una comilla -
  incluida la de cierre - y escapa cada comilla con \". Un solo nombrador: quien
  COMPONE una linea de git la usa; quien la LEE, TrocearArgs. Vivia en
  Mcp.Tools.Workspace y volvio a Lsp.Guard, con su inversa, el 26-sep-2026. }
function EnComillas(const AValor: string): string;

{ UN argumento para quien NO lee la barra como escape: el programa en la linea
  de CreateProcess y lo que lee la RTL de Delphi - paclient y nuestros ayudantes
  -. Medido en su fuente (System.GetParamStr): una comilla abre y cierra y nada
  mas, asi que EnComillas, que dobla la barra final, ahi cambiaria el valor. Y un
  /p: de msbuild, que parte por ',' y ';' lo que va sin comillas y EnComillas no se
  las pone. Una comilla dentro no cabe: quien llama ya la nego. Un compositor por
  analizador: estaban a mano por las unidades (V115). }
function ComillasSinEscape(const AValor: string): string;

{ UN argumento para una shell POSIX (la sh -c del dispositivo, adb shell): entre
  comillas simples, donde todo es literal, y cada comilla simple como '\''. Medido
  en una Tab S6 Lite (Android 13, 27-nov-2026): comillas, & ; | $HOME `id` $(id) y
  la barra invertida llegaron tal cual a un campo de FMX por input text. Un
  compositor por analizador, como los dos de arriba. }
function EnComillasDeSh(const AValor: string): string;

{ Si un programa Delphi de Windows recibe AValor ENTERO como UN argumento, tal
  como lo compone ComillasSinEscape. Medido en su lector (System.GetParamStr):
  una comilla solo agrupa y no se recibe, un "" se salta -un valor vacio no llega
  y los de detras se corren uno: medido con un eco Delphi, 'a "" b' llegaba [a][b]-
  y un NUL acaba la linea. EL juez de RUN-025, TEST-037, la contrasena de paclient
  y los valores de los renderizadores: eran cuatro copias de la comilla, y ninguna
  miraba el vacio (C7 del revisor del paisaje del cierre de la 1.26). }
function LlegaAParamStr(const AValor: string): Boolean;

{ Un valor de los NUESTROS para la linea de un programa Delphi -un ayudante,
  paclient, el filtro de delphi_test-: lo que su ParamStr recibe entero
  (LlegaAParamStr) y sin caracteres de control (#0..#31), que ninguno de esos
  valores lleva y que la linea no deja ver. Uno vacio vale: quien compone no lo
  pasa nunca. Era tres copias -el render, la contrasena de paclient y el filtro,
  que no miraba los controles- (A4 de la 1.27). Lo que el AGENTE da a SU
  programa (remote-run) solo pregunta LlegaAParamStr: alli un tabulador vale. }
function ValorDeLaCasaLlega(const AValor: string): Boolean;

{ El primer caracter de AValor por el que ValorDeLaCasaLlega dice que no, como
  lo nombran los mensajes (U+0009, U+0022); '' si llega. Para decir CUAL: TEST-037
  decia "una comilla o un caracter de control" y el agente no veia cual (Qwen,
  dirigido de la 1.27). EL juez de los dos. AControles = False: solo lo que mira
  LlegaAParamStr (la comilla, el NUL), para el valor que el AGENTE da a SU
  programa (RUN-025 de remote-run), donde un tabulador vale; uno vacio no tiene
  caracter que nombrar (revisor del paisaje de la 1.27, B7). }
function CaracterQueNoLlega(const AValor: string; AControles: Boolean = True): string;

{ Un caracter como lo nombran los mensajes: U+0009, U+0022. EL nombrador:
  CaracterQueNoLlega lo componia dentro, y GUARD-032 dice ahora cual es el
  control de una ruta (1.29.4). }
function NombreDeCaracter(C: Char): string;

{ La ruta completa de APrograma, con su extension ('msbuild.exe'), en las
  carpetas de APath (una lista con ';', la de un entorno) como la resuelve
  Windows (SearchPath, el juez) y SOLO en ellas: sin la carpeta actual ni la
  del servidor, que SearchPath mira cuando no se le da lista, y sin entradas
  relativas. '' si no esta. Quien lanza un programa por su NOMBRE lo resuelve
  aqui y lo lanza por su RUTA: cmd.exe buscaba 'msbuild' PRIMERO en su cwd -la
  carpeta del proyecto, que escribe el agente- y un msbuild.bat plantado alli
  lo ejecutaba el servidor con la cuenta del servicio, sin contenedor (2an de
  la 1.18.2, medido el 13-oct contra produccion). }
function ProgramaEnPath(const APrograma, APath: string): string;
{ LAS carpetas de una lista como PATH: sin comillas ni blancos, y solo las absolutas
  (con unidad o \\servidor\recurso): una relativa ('.', una entrada vacia) se
  resolveria contra la carpeta actual. Eran dos lectores, y el otro partia sin mas. }
function CarpetasDelPath(const APath: string): TArray<string>;

{ Saca la carpeta actual de la busqueda de DLL de este proceso y de TODOS sus
  hijos y nietos, que lo heredan. msbuild pone a sus tareas en la carpeta del
  proyecto, que escribe el agente: dccaarm64 cargaba de ahi un LNKDFM380.DLL (no
  existe en el IDE, que trae la 370) con la cuenta del servicio (V218 de la
  1.23.1, medido con Process Monitor y una sonda). Sin lista de nombres: vale
  para cualquier DLL que busque cualquier herramienta. Con una carpeta REAL: el
  valor vacio no se hereda (medido). Solo el servidor: McpRunJob tambien enlaza
  esta unidad, y el programa de un agente en su destino no se toca. }
procedure SacaLaCarpetaActualDeLasDll;

{ Las DLL que carga ESTE proceso, solo de la carpeta de su exe (la casa), de
  System32 y de las carpetas que se le ANADEN (la de SacaLaCarpetaActualDeLasDll
  y la que pone FireDAC al cargar la libreria cliente de un motor): nunca del
  PATH. Medido el 9-nov-2026 (P4 de la 1.29.1): con libpq.dll sola en
  drivers\PG\lib, sus cinco dependencias se cargaban de las carpetas del PATH
  (la de Git for Windows, un pgsql\bin), codigo ajeno con la cuenta del
  servicio. Lo que el proceso cargaba ya salia todo de esos tres sitios (medido:
  FireDAC PG y MSSQL, la ayuda por COM, el XML de un .dproj), asi que no se
  pierde nada. NO se hereda: los hijos (msbuild, dcc, el motor, los
  renderizadores, que cargan los paquetes del IDE por su PATH) siguen como
  estaban. Solo el servidor, como la otra. }
procedure SoloLaCasaYElSistemaParaLasDll;

implementation

const
  PROC_THREAD_ATTRIBUTE_SECURITY_CAPABILITIES_ = $00020009;
  PROC_THREAD_ATTRIBUTE_HANDLE_LIST_ = $00020002;
  EXTENDED_STARTUPINFO_PRESENT_ = $00080000;

type
  TSecurityCapabilities = record
    AppContainerSid: PSID;
    Capabilities: Pointer;
    CapabilityCount: DWORD;
    Reserved: DWORD;
  end;
  TStartupInfoExW_ = record
    StartupInfo: TStartupInfo;
    lpAttributeList: Pointer;
  end;

function InitializeProcThreadAttributeList_(lpAttributeList: Pointer;
  dwAttributeCount, dwFlags: DWORD; var lpSize: NativeUInt): BOOL; stdcall;
  external kernel32 name 'InitializeProcThreadAttributeList';
function UpdateProcThreadAttribute_(lpAttributeList: Pointer; dwFlags: DWORD;
  Attribute: NativeUInt; lpValue: Pointer; cbSize: NativeUInt;
  lpPreviousValue, lpReturnSize: Pointer): BOOL; stdcall;
  external kernel32 name 'UpdateProcThreadAttribute';
procedure DeleteProcThreadAttributeList_(lpAttributeList: Pointer); stdcall;
  external kernel32 name 'DeleteProcThreadAttributeList';

function HandlesDeArranque(const ASI: TStartupInfo;
  const AExtra: TArray<THandle>): TArray<THandle>;

  procedure Anade(H: THandle);
  begin
    if (H = 0) or (H = INVALID_HANDLE_VALUE) then
      Exit;
    for var X in Result do
      if X = H then
        Exit;
    Result := Result + [H];
  end;

begin
  Result := [];
  if (ASI.dwFlags and STARTF_USESTDHANDLES) <> 0 then
  begin
    Anade(ASI.hStdInput);
    Anade(ASI.hStdOutput);
    Anade(ASI.hStdError);
  end;
  for var H in AExtra do
    Anade(H);
end;

function CreateProcessConHandles(const ACmdLine: string; AWorkDir: PChar;
  AFlags: DWORD; AEntorno: Pointer; const ASI: TStartupInfo;
  out API: TProcessInformation; ASid: PSID;
  const AExtra: TArray<THandle>): Boolean;
var
  Caps: TSecurityCapabilities;
  Tam: NativeUInt;
  Lista: Pointer;
  SIX: TStartupInfoExW_;
  Cmd: string;
  Err, NAttrs: DWORD;
  H: TArray<THandle>;
  Hereda: BOOL;
begin
  Result := False;
  FillChar(API, SizeOf(API), 0);
  H := HandlesDeArranque(ASI, AExtra);
  Hereda := Length(H) > 0;
  NAttrs := 0;
  if Hereda then Inc(NAttrs);
  if ASid <> nil then Inc(NAttrs);
  Cmd := ACmdLine;
  UniqueString(Cmd);
  // Sin handles ni contenedor no se hereda nada y no hace falta una lista.
  if NAttrs = 0 then
    Exit(CreateProcess(nil, PChar(Cmd), nil, nil, False, AFlags,
      AEntorno, AWorkDir, ASI, API));
  FillChar(Caps, SizeOf(Caps), 0);
  Caps.AppContainerSid := ASid;
  Tam := 0;
  InitializeProcThreadAttributeList_(nil, NAttrs, 0, Tam);
  GetMem(Lista, Tam);
  try
    if not InitializeProcThreadAttributeList_(Lista, NAttrs, 0, Tam) then
      Exit;
    try
      if (ASid <> nil) and not UpdateProcThreadAttribute_(Lista, 0,
        PROC_THREAD_ATTRIBUTE_SECURITY_CAPABILITIES_, @Caps, SizeOf(Caps),
        nil, nil) then
        Exit;
      // Fallar cerrado: si la lista no se puede instalar no se lanza el hijo.
      if Hereda and not UpdateProcThreadAttribute_(Lista, 0,
        PROC_THREAD_ATTRIBUTE_HANDLE_LIST_, @H[0], Length(H) * SizeOf(THandle),
        nil, nil) then
        Exit;
      FillChar(SIX, SizeOf(SIX), 0);
      SIX.StartupInfo := ASI;
      SIX.StartupInfo.cb := SizeOf(SIX);
      SIX.lpAttributeList := Lista;
      Result := CreateProcess(nil, PChar(Cmd), nil, nil, Hereda,
        AFlags or EXTENDED_STARTUPINFO_PRESENT_, AEntorno, AWorkDir,
        PStartupInfo(@SIX)^, API);
    finally
      Err := GetLastError;
      DeleteProcThreadAttributeList_(Lista);
      SetLastError(Err);
    end;
  finally
    Err := GetLastError;
    FreeMem(Lista);
    SetLastError(Err);
  end;
end;

{ Trocea una linea de comando con las reglas del runtime de C de Windows
  (CommandLineToArgvW), las mismas que aplica git.exe (spawn directo, sin
  shell): las comillas dobles agrupan y desaparecen, "" dentro de comillas es
  una comilla literal, y una barra invertida SOLO es especial ante una comilla
  (2n barras = n y la comilla delimita; 2n+1 = n y comilla literal). Es el
  UNICO troceador, y su inversa es EnComillas (aqui al lado): la puerta valida
  el argv que este devuelve y el ejecutor
  recompone la linea desde el MISMO argv, asi que nadie lee la cadena de dos
  formas distintas (medido 26-sep-2026: --o"utput"= colaba una opcion prohibida
  ante un troceo que solo miraba espacios). }
function NulParaUnHijo: THandle;
var
  SA: TSecurityAttributes;
begin
  FillChar(SA, SizeOf(SA), 0);
  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;
  Result := CreateFile('NUL', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, OPEN_EXISTING, 0, 0);
end;

function TrocearArgs(const AArgs: string): TArray<string>;
var
  I, N, Barras, K: Integer;
  Actual: string;
  Dentro, Hay: Boolean;
begin
  Result := nil;
  Actual := '';
  Dentro := False; // dentro de comillas dobles
  Hay := False;    // hay un argumento en curso (aunque sea "", que es uno vacio)
  I := 1;
  N := Length(AArgs);
  while I <= N do
  begin
    if AArgs[I] = '\' then
    begin
      // Una barra invertida SOLO es especial ante una comilla. Cuenta la racha.
      Barras := 0;
      while (I <= N) and (AArgs[I] = '\') do
      begin
        Inc(Barras);
        Inc(I);
      end;
      if (I <= N) and (AArgs[I] = '"') then
      begin
        // 2n barras + comilla = n barras y la comilla delimita; 2n+1 barras =
        // n barras y una comilla LITERAL (no delimita).
        for K := 1 to Barras div 2 do
          Actual := Actual + '\';
        Hay := True;
        if Odd(Barras) then
        begin
          Actual := Actual + '"';
          Inc(I); // la comilla se consume como literal
        end;
        // Barras par: la comilla queda para la vuelta siguiente (delimita).
      end
      else
      begin
        for K := 1 to Barras do
          Actual := Actual + '\'; // no preceden a comilla: literales
        Hay := True; // hubo contenido: un arg de SOLO barras no se pierde
      end
    end
    else if AArgs[I] = '"' then
    begin
      if Dentro and (I < N) and (AArgs[I + 1] = '"') then
      begin
        Actual := Actual + '"'; // "" dentro de comillas = una comilla literal
        Hay := True;
        Inc(I, 2);
      end
      else
      begin
        Dentro := not Dentro; // abre o cierra: agrupa, no es un caracter
        Hay := True;
        Inc(I);
      end;
    end
    else if CharInSet(AArgs[I], [' ', #9, #13, #10]) and not Dentro then
    begin
      if Hay then
        Result := Result + [Actual];
      Actual := '';
      Hay := False;
      Inc(I);
    end
    else
    begin
      Actual := Actual + AArgs[I];
      Hay := True;
      Inc(I);
    end;
  end;
  if Hay then
    Result := Result + [Actual];
end;

function ComillasSinEscape(const AValor: string): string;
begin
  Result := '"' + AValor + '"';
end;

function EnComillasDeSh(const AValor: string): string;
begin
  Result := '''' + AValor.Replace('''', '''\''''') + '''';
end;

function LlegaAParamStr(const AValor: string): Boolean;
begin
  Result := (AValor <> '') and not AValor.Contains('"') and not AValor.Contains(#0);
end;

function ValorDeLaCasaLlega(const AValor: string): Boolean;
begin
  // uno vacio vale (quien compone no lo pasa); si no, ninguno que no llegue
  Result := CaracterQueNoLlega(AValor) = '';
end;

function CaracterQueNoLlega(const AValor: string; AControles: Boolean): string;
begin
  // caracter a caracter por LlegaAParamStr (la comilla, el NUL), mas los de control
  for var C in AValor do
    if (AControles and (C < ' ')) or not LlegaAParamStr(C) then
      Exit(NombreDeCaracter(C));
  Result := '';
end;

function NombreDeCaracter(C: Char): string;
begin
  Result := 'U+' + IntToHex(Ord(C), 4);
end;

function EnComillas(const AValor: string): string;
var
  I, N, Barras, K: Integer;
begin
  // La inversa de TrocearArgs (arriba): deja un token que el runtime de C de
  // Windows (git.exe, spawn directo sin shell) vuelve a trocear EXACTAMENTE en
  // este argumento. Dobla las barras invertidas que preceden a una comilla -
  // incluida la de cierre - y escapa cada comilla con \".
  if (AValor <> '') and (AValor.IndexOfAny([' ', #9, #13, #10, '"']) < 0) then
    Exit(AValor); // sin blancos ni comillas: no necesita comillas
  Result := '"';
  I := 1;
  N := Length(AValor);
  while I <= N do
  begin
    Barras := 0;
    while (I <= N) and (AValor[I] = '\') do
    begin
      Inc(Barras);
      Inc(I);
    end;
    if I > N then
    begin
      for K := 1 to Barras * 2 do
        Result := Result + '\'; // barras finales: dobladas ante la comilla de cierre
    end
    else if AValor[I] = '"' then
    begin
      for K := 1 to Barras * 2 + 1 do
        Result := Result + '\';
      Result := Result + '"';
      Inc(I);
    end
    else
    begin
      for K := 1 to Barras do
        Result := Result + '\';
      Result := Result + AValor[I];
      Inc(I);
    end;
  end;
  Result := Result + '"';
end;

function ProgramaEnPath(const APrograma, APath: string): string;
var
  Lista: string;
  Parte: PChar;
  N: DWORD;
begin
  Result := '';
  // un NOMBRE, no una ruta: una ruta no se busca
  if (APrograma = '') or (APrograma.IndexOfAny(['\', '/', ':']) >= 0) then
    Exit;
  Lista := string.Join(';', CarpetasDelPath(APath));
  if Lista = '' then
    Exit;
  SetLength(Result, 32767);
  N := SearchPath(PChar(Lista), PChar(APrograma), nil, DWORD(Length(Result)), PChar(Result), Parte);
  if (N = 0) or (N >= DWORD(Length(Result))) then
    Exit('');
  SetLength(Result, N);
end;

function CarpetasDelPath(const APath: string): TArray<string>;
begin
  Result := [];
  for var Dir in APath.Split([';']) do
  begin
    var D := Dir.Trim([' ', #9, '"']);
    var Unidad := ExtractFileDrive(D);
    if (Unidad <> '') and (D.StartsWith('\\') or
       ((D.Length > Unidad.Length) and CharInSet(D[Unidad.Length + 1], ['\', '/']))) then
      Result := Result + [D];
  end;
end;

procedure SacaLaCarpetaActualDeLasDll;
var
  Sistema: array[0..MAX_PATH] of Char;
begin
  if GetSystemDirectory(Sistema, MAX_PATH) > 0 then
    SetDllDirectory(Sistema);
end;

procedure SoloLaCasaYElSistemaParaLasDll;
const
  // la carpeta del exe, System32 y las anadidas (AddDllDirectory/SetDllDirectory)
  LOAD_LIBRARY_SEARCH_DEFAULT_DIRS_ = $00001000;
var
  // no la declara Winapi.Windows de la 37.0, y por GetProcAddress y no
  // external: McpRunJob enlaza esta unidad y corre en el DESTINO, y una
  // importacion estatica que su Windows no tenga no le dejaria ni arrancar
  Fijar: function(DirectoryFlags: DWORD): BOOL; stdcall;
begin
  @Fijar := GetProcAddress(GetModuleHandle(kernel32), 'SetDefaultDllDirectories');
  if Assigned(Fijar) then
    Fijar(LOAD_LIBRARY_SEARCH_DEFAULT_DIRS_);
end;

end.
