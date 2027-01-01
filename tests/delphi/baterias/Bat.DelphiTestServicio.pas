unit Bat.DelphiTestServicio;

{ E2E battery: delphi_test must run even when the server sits on a window
  desktop that does NOT grant AppContainers access - the condition of a Windows
  SERVICE (session 0), where the service window station/desktop lacks the ALL
  APPLICATION PACKAGES ACE that the interactive WinSta0\Default has.

  The normal batteries start the server in THIS interactive session, so they
  never reproduce it: 1.11.0 shipped with delphi_test broken from the service
  (exit 0xC0000142, STATUS_DLL_INIT_FAILED, because the container's user32 could
  not connect to the session-0 desktop) and NO battery caught it - only the live
  test against the real service did. This battery is that guard: it launches the
  server on a freshly created RESTRICTED desktop (built WITHOUT the AC ACE) and
  runs a real DUnitX test through it, and a real form render (S14-S16), which
  needs more of that desktop than a test does.

  With the 1.11.1 fix (Lsp.Sandbox.ConcedeAPaquetes grants the AC ACE to the
  server's window station and desktop before launching) the test runs and stays
  confined. The mutant that removes the grant (skip Lsp.Sandbox.ConcedeAPaquetes before launching; muta_111.py is gone)
  makes this battery red with 0xC0000142 - which also proves the desktop is
  genuinely restricted (it does not pass for the wrong reason).

  De tests\python\test_delphi_test_servicio.py. }

interface

implementation

uses
  System.IOUtils, System.Generics.Collections, Bat.Handles, System.SysUtils, Winapi.Windows, Bat.Maquina, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba,
    Lsp.Texts;


type
  TDelphiTestServicio = class(TPrueba)
  strict private
    Escritorio, Estacion: THandle;
    Pid: Integer;
    Senal: string;
    Antes, AntesEstacion: TArray<string>; // las ACE de cada uno
    ConSuSid: Boolean;                    // si la estacion necesita la de cada test
    procedure Monta(APuerto: Integer);
    function Nuevos: TArray<string>;
    function NuevosEstacion: TArray<string>;
    function Esperados(const AEscritorio: TArray<string>): TArray<string>;
    function Vivos(AMinimo: Integer; AHilo: IHilo): TArray<Integer>;
    procedure Suelta(const APids: TArray<Integer>);
    procedure ElProyecto;
    procedure Uno;
    procedure Dos(APuerto: Integer);
    procedure ElRender;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

const
  TOKEN = 'srv-token-123';
  STATUS_DLL_INIT_FAILED = Integer($C0000142);
  WINSTA_TEST_ACCESS = $20020; // READ_CONTROL y atomos globales, ambos necesarios
  EN_EL_ESCRITORIO = '|129';   // 0x81
  TODAS_LAS_APPS = 'S-1-15-2-1';

function ConvertStringSecurityDescriptorToSecurityDescriptorW(ASddl: PChar; ARevision: DWORD; out ASd: Pointer; ALargo: PDWORD): BOOL; stdcall;
  external 'advapi32.dll';
function ConvertSidToStringSidW(ASid: PSID; out ATexto: PChar): BOOL; stdcall; external 'advapi32.dll';

function TDelphiTestServicio.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ Quien corre la bateria. }
function MiSid: string;
begin
  Result := string.Join('', Copy(Todas(Haz(['whoami', '/user', '/fo', 'csv', '/nh']).Texto, '(S-1-[\d-]+)'), 0, 1));
  Exige(Result <> '', 'whoami no dice el SID de quien corre la bateria');
end;

{ Unos permisos en SDDL, para crear algo con ellos. }
function ConPermisos(const ASddl: string): TSecurityAttributes;
var
  Sd: Pointer;
begin
  Win32Check(ConvertStringSecurityDescriptorToSecurityDescriptorW(PChar(ASddl), 1, Sd, nil));
  Result.nLength := SizeOf(Result);
  Result.lpSecurityDescriptor := Sd;
  Result.bInheritHandle := False;
end;

{ Lo que PERMITE la DACL de un escritorio o una estacion, en su orden: 'S-1-...|129' cada ACE; las demas, con su tipo. }
function Permisos(AObjeto: THandle): TArray<string>;
var
  Que, Falta: DWORD;
  B: TBytes;
  Hay, Defecto: BOOL;
  Acl_: PACL;
  Ace: Pointer;
  Sid: PChar;
begin
  Result := nil;
  Que := DACL_SECURITY_INFORMATION;
  GetUserObjectSecurity(AObjeto, Que, nil, 0, Falta);
  // el DACL puede crecer entre la pregunta del tamano y la lectura: el test que corre le pone su ACE, y esta foto se toma cada 20 ms justo
  // para verla. Con el tamano nuevo, otra vez (WinError 122 en el run_all del 6-dic-2026)
  repeat
    SetLength(B, Falta);
    if GetUserObjectSecurity(AObjeto, Que, @B[0], Length(B), Falta) then
      Break;
    if GetLastError <> ERROR_INSUFFICIENT_BUFFER then
      RaiseLastOSError;
  until False;
  Win32Check(GetSecurityDescriptorDacl(@B[0], Hay, Acl_, Defecto));
  if not Hay or (Acl_ = nil) then
    Exit;
  for var I := 0 to Acl_.AceCount - 1 do
  begin
    Win32Check(GetAce(Acl_^, I, Ace));
    var Tipo := PByte(Ace)^;           // ACE_HEADER: tipo, marcas y largo
    var Marcas := (PByte(Ace) + 1)^;
    Win32Check(ConvertSidToStringSidW(PSID(PByte(Ace) + 8), Sid));
    Result := Result + [string(Sid) + '|' + PDWORD(PByte(Ace) + 4)^.ToString + IfThen(Tipo <> 0, '|tipo ' + IntToStr(Tipo)) +
      IfThen(Marcas <> 0, '|' + IntToStr(Marcas))];
    LocalFree(HLOCAL(Sid));
  end;
end;

{ El escritorio RESTRINGIDO en el que nace el servidor: SYSTEM, administradores y quien corre la bateria con control total, pero SIN la ACE de
  ALL APPLICATION PACKAGES, como la sesion 0. }
procedure TDelphiTestServicio.Monta(APuerto: Integer);
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Nombre: array[0..255] of Char;
  Largo_: DWORD;
begin
  var Los3 := Format('D:(A;;GA;;;SY)(A;;GA;;;BA)(A;;GA;;;%s)', [MiSid]);
  // Medir derechos en ESTE escritorio privado antes de acotar el fuente: una ACE ya presente hace que el servidor conserve su mascara.
  // (revisor de baterias, 18-oct-2026) 'none' = SIN la ACE de AC, la sesion 0 desnuda. Medido ese dia: S1-S8 pasan igual con 0x1 y con none
  var Mascara := UnoUOtro(GetEnvironmentVariable('DELPHI_MCP_TEST_DESKTOP_MASK'), '0x1');
  var Sa := ConPermisos(Los3 + IfThen(not SameText(Mascara, 'none'), Format('(A;;%s;;;AC)', [Mascara])));
  var Suyo := Format('dmcp_srv_%d', [GetCurrentProcessId]);
  var EnQue := 'WinSta0';
  // Estacion tambien PRIVADA: no tocar la DACL de WinSta0 del usuario. (revisor de baterias, 18-oct-2026) sin ella S9-S13 no corrian y nadie
  // lo decia
  if GetEnvironmentVariable('DELPHI_MCP_TEST_PRIVATE_STATION') = '1' then
  begin
    var DeEstacion := GetEnvironmentVariable('DELPHI_MCP_TEST_STATION_MASK');
    var SaEstacion := ConPermisos(Los3 + IfThen(DeEstacion <> '', Format('(A;;%s;;;AC)', [DeEstacion])));
    // Este modo exige ejecutar la bateria con un token de administrador. Nombre propio y CREATE_ONLY (1): nunca abrir ni modificar una
    // estacion existente
    Estacion := CreateWindowStation(PChar(Format('dmcp_wsta_%d', [GetCurrentProcessId])), 1, $000F037F, @SaEstacion);
    if Estacion = 0 then
      RaiseLastOSError;
    Win32Check(GetUserObjectInformation(Estacion, UOI_NAME, @Nombre, SizeOf(Nombre), Largo_));
    EnQue := Nombre;
    var DeAntes := GetProcessWindowStation;
    Win32Check(SetProcessWindowStation(Estacion));
    try
      Escritorio := CreateDesktop(PChar(Suyo), nil, nil, 0, $000F01FF, @Sa);
    finally
      SetProcessWindowStation(DeAntes);
    end;
  end
  else
  begin
    Writeln('NOTA: S9-S13 (la estacion) no se miden: piden DELPHI_MCP_TEST_PRIVATE_STATION=1 y un token de administrador');
    Escritorio := CreateDesktop(PChar(Suyo), nil, nil, 0, $000F01FF, @Sa);
  end;
  if Escritorio = 0 then
    RaiseLastOSError;
  SI := Default(TStartupInfo);
  SI.cb := SizeOf(SI);
  var Donde := EnQue + '\' + Suyo;
  SI.lpDesktop := PChar(Donde);
  var Entorno := BloqueDeEntorno([]);
  var Orden: string := '"' + Exe + '" --http';
  UniqueString(Orden);
  Win32Check(CreateProcess(nil, PChar(Orden), nil, nil, False, CREATE_NO_WINDOW or CREATE_UNICODE_ENVIRONMENT, PChar(Entorno),
    PChar(ExtractFileDir(Exe)), SI, PI));
  CloseHandle(PI.hThread);
  CloseHandle(PI.hProcess);
  Pid := PI.dwProcessId;
end;

function TDelphiTestServicio.Nuevos: TArray<string>;
begin
  Result := Menos(Permisos(Escritorio), Antes);
end;

function TDelphiTestServicio.NuevosEstacion: TArray<string>;
begin
  Result := if Estacion <> 0 then Ordena(Menos(Permisos(Estacion), AntesEstacion)) else nil;
end;

{ Los de la estacion que tocan a esos del escritorio: el minimo, a cada SID, si hace falta. }
function TDelphiTestServicio.Esperados(const AEscritorio: TArray<string>): TArray<string>;
begin
  Result := nil;
  if ConSuSid then
    Result := Ordena(Cada(AEscritorio, function(P: string): string
      begin
        Result := P.Split(['|'])[0] + '|' + WINSTA_TEST_ACCESS.ToString;
      end));
end;

{ Un permiso propio de un contenedor (no el de todos) con el minimo del escritorio. }
function EsDeUnContenedor(const P: string): Boolean;
begin
  Result := P.StartsWith('S-1-15-2-') and not P.StartsWith(TODAS_LAS_APPS + '|') and P.EndsWith(EN_EL_ESCRITORIO);
end;

{ Los SrvTest.exe del servidor, en cuanto hay AMinimo; antes, al tope o si la llamada de ese hilo ya acabo. }
function TDelphiTestServicio.Vivos(AMinimo: Integer; AHilo: IHilo): TArray<Integer>;
begin
  var Fin := Segundos + 120;
  repeat
    Result := DescendientesDe(Pid, 'SrvTest.exe');
    if (Length(Result) >= AMinimo) or (Segundos > Fin) or not AHilo.Vivo then
      Exit;
    Sleep(100);
  until False;
end;

{ La senal de esos tests: acaban en cuanto la ven. }
procedure TDelphiTestServicio.Suelta(const APids: TArray<Integer>);
begin
  for var P in APids do
    EscribeCrudo(Senal + '\go-' + P.ToString, '');
end;

procedure TDelphiTestServicio.ElProyecto;
begin
  // La SENAL con que la bateria suelta cada ejecucion del test (eran un Sleep(4000) en el test y 1,5 s de espera antes del segundo: con la
  // maquina cargada el segundo podia no llegar a solaparse, y S5/S6 no median nada). El test espera, con tope de 120 s, a que aparezca
  // go-<su pid> en esta carpeta, que su contenedor puede leer: lectura para ALL APPLICATION PACKAGES y nada mas
  Senal := Base + '\senal';
  CreaCarpeta(Senal);
  Haz(['icacls', Senal, '/grant', '*' + TODAS_LAS_APPS + ':(OI)(CI)(RX)']);
  var R := Llama('delphi_create', ['kind', 'project-test', 'name', 'SrvTest', 'dir', Jaula + '\SrvTest']);
  Check('fixture: proyecto de test DUnitX creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Unidad := Ficheros(Jaula + '\SrvTest', '*.pas')[0];
  var Clase := string.Join('', Copy(Todas(TextoUtf8(Unidad), '\b(\w+)\s*=\s*class\b'), 0, 1));
  Llama('delphi_edit', ['path', Unidad, 'adduses', 'Winapi.Windows', 'section', 'implementation']);
  Llama('delphi_edit', ['path', Unidad, 'adduses', 'System.SysUtils', 'section', 'implementation']);
  R := Llama('delphi_edit', ['path', Unidad, 'insert', 'metodo', 'inclass', Clase, 'code',
    '[Test] procedure MantieneLaEjecucion;'#10'var'#10'  T0: UInt64;'#10'begin'#10'  T0 := Winapi.Windows.GetTickCount64;'#10 +
    '  while not System.SysUtils.FileExists(''' + Senal + '\go-'' + System.SysUtils.IntToStr(Winapi.Windows.GetCurrentProcessId)) and'#10 +
    '    (Winapi.Windows.GetTickCount64 - T0 < 120000) do'#10'    Winapi.Windows.Sleep(20);'#10'end;']);
  Check('fixture: test DUnitX mantiene viva la ejecucion hasta que la bateria lo suelta (su senal)', Es(R, SK_EDIT_ESCRITO_EN_FMT), Copy(R, 1,
    300));
end;

procedure TDelphiTestServicio.Uno;
var
  R: string;
begin
  Antes := Permisos(Escritorio);
  if Estacion <> 0 then
  begin
    AntesEstacion := Permisos(Estacion);
    ConSuSid := not Alguno(AntesEstacion, function(const P: string): Boolean
      begin
        Result := P.StartsWith(TODAS_LAS_APPS + '|') and ((StrToIntDef(P.Split(['|'])[1], 0) and WINSTA_TEST_ACCESS) = WINSTA_TEST_ACCESS);
      end);
  end;
  var Trabajo := EnHilo(procedure
    begin
      R := Llama('delphi_test', ['command', 'run', 'project', Jaula + '\SrvTest\SrvTest.dproj'], 900);
    end);
  Trabajo.Start;
  var Fin := Segundos + 120;
  var Dados := Nuevos;
  while (Dados = nil) and Trabajo.Vivo and (Segundos < Fin) do
  begin
    Sleep(20);
    Dados := Nuevos;
  end;
  Check('S3 durante el test, solo SU SID recibe 0x81 en el escritorio', (Length(Dados) = 1) and EsDeUnContenedor(Dados[0]), Junta(Dados));
  if Estacion <> 0 then
    Check('S9 estacion: solo los SID necesarios reciben el minimo 0x20020', Iguales(NuevosEstacion, Esperados(Dados)), Junta(NuevosEstacion));
  // medido con el test aun vivo (espera su senal): ahora se le suelta
  var Suyos := Vivos(1, Trabajo);
  Check('fixture: el test vivo, por su pid (lo suelta la bateria)', Length(Suyos) = 1, Pids(Suyos));
  Suelta(Suyos);
  Trabajo.Espera(900);
  var J := TJson.De(R);
  // la regresion EXACTA: el contenedor no pasaba del init de user32
  Check('S1 delphi_test NO muere en 0xC0000142 desde un escritorio de sesion 0', J['result'].Algo and
    (J['exitCode'].Txt <> STATUS_DLL_INIT_FAILED.ToString) and (J['exitCode'].Txt <> Cardinal(STATUS_DLL_INIT_FAILED).ToString), Copy(R, 1,
    400));
  Check('S2 el test corre y pasa en su contenedor (sandboxed, exit 0)', (J['result'].Txt = 'pass') and J['sandboxed'].Si and
    (J['exitCode'].Num = 0), Copy(R, 1, 400));
  Check('S4 al terminar quedan exactamente las ACE de antes', Iguales(Permisos(Escritorio), Antes), Junta(Permisos(Escritorio)));
  if Estacion <> 0 then
    Check('S10 estacion: al terminar queda su ACL original', Iguales(Permisos(Estacion), AntesEstacion), Junta(Permisos(Estacion)));
end;

{ Dos ejecuciones reales comparten el escritorio pero tienen SID distintos. }
procedure TDelphiTestServicio.Dos(APuerto: Integer);
var
  Salidas: TArray<string>;
begin
  var Cli2: TCliente := Cliente(APuerto, TOKEN, 900, 'servicio-paralelo');
  var Cli1 := Srv;
  SetLength(Salidas, 2);
  var Hilos := EnHilos(2, procedure(I: Integer)
    begin
      Salidas[I] := (if I = 0 then Cli1 else Cli2).Call('delphi_test', ['command', 'run', 'project', Jaula + '\SrvTest\SrvTest.dproj', 'nobuild',
        True], 900);
    end);
  var Primero_ := Hilos[0];
  var Segundo := Hilos[1];
  Primero_.Start;
  var Fin := Segundos + 30;
  var Inicial := Nuevos;
  while (Inicial = nil) and Primero_.Vivo and (Segundos < Fin) do
  begin
    Sleep(10);
    Inicial := Nuevos;
  end;
  var InicialEstacion := NuevosEstacion;
  // el primero sigue vivo hasta que se le suelte: el segundo se solapa siempre
  var P1 := Vivos(1, Primero_);
  Segundo.Start;
  Fin := Segundos + 30;
  var Ambos := Nuevos;
  while (Length(Ambos) <> 2) and Primero_.Vivo and Segundo.Vivo and (Segundos < Fin) do
  begin
    Sleep(10);
    Ambos := Nuevos;
  end;
  var LosPids := Vivos(2, Segundo);
  Check('fixture: los dos tests vivos, por su pid (el primero, el de antes)', (Length(P1) = 1) and (Length(LosPids) = 2) and
    (TArray.IndexOf<Integer>(LosPids, P1[0]) >= 0), Dice([Pids(P1), Pids(LosPids)]));
  Check('S5 dos tests vivos reciben dos SID propios con 0x81', (Length(Inicial) = 1) and (Length(Ambos) = 2) and (Ambos[0] <> Ambos[1]) and
    Todos(Ambos, EsDeUnContenedor), Junta(Ambos));
  var AmbosEstacion := NuevosEstacion;
  if Estacion <> 0 then
    Check('S11 estacion: solapamiento conserva solo los SID necesarios con 0x20020', Iguales(AmbosEstacion, Esperados(Ambos)),
      Junta(AmbosEstacion));
  // se suelta SOLO el primero: el segundo, retenido, sigue vivo cuando el primero acaba (S6)
  Suelta(P1);
  Primero_.Espera(900);
  var Resta := Nuevos;
  Check('S6 terminar uno retira solo SU permiso y conserva el del otro vivo', Segundo.Vivo and (Length(Resta) = 1) and Iguales(Resta,
    Menos(Ambos, Inicial)), Junta(Resta));
  if Estacion <> 0 then
    Check('S12 estacion: terminar uno retira solo SU permiso', Segundo.Vivo and Iguales(NuevosEstacion, Menos(AmbosEstacion, InicialEstacion)),
      Junta(NuevosEstacion));
  Suelta(LosPids); // (al primero, que ya acabo, le da igual)
  Segundo.Espera(900);
  Check('S7 ambos tests pasan dentro de su AppContainer', Todos(Salidas, function(const R: string): Boolean
    begin
      var J := TJson.De(R);
      Result := (J['result'].Txt = 'pass') and J['sandboxed'].Si and (J['exitCode'].Num = 0);
    end), Copy(Junta(Salidas), 1, 500));
  Check('S8 el solapamiento tampoco deja ACE nuevas', Iguales(Permisos(Escritorio), Antes), Junta(Permisos(Escritorio)));
  if Estacion <> 0 then
    Check('S13 estacion: el solapamiento devuelve su ACL original', Iguales(Permisos(Estacion), AntesEstacion), Junta(Permisos(Estacion)));
end;

{ El ayudante del render, en su contenedor desde este escritorio (V65 de la 1.24): sus ventanas piden mas que delphi_test (ConVentanas), y las
  baterias en sesion interactiva no lo veian: el primer preview por el servicio respondio SYS-028. El form lleva ADO: tambien la pregunta de la
  caja de paquetes pasa por aqui. }
procedure TDelphiTestServicio.ElRender;
begin
  var Suya := Jaula + '\Form';
  CreaCarpeta(Suya);
  EscribeDos(Suya + '\UAdo.pas', 'unit UAdo;'#10#10'interface'#10#10'uses'#10 +
    '  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, Data.DB, Data.Win.ADODB;'#10#10'type'#10'  TFormAdo = class(TForm)'#10 +
    '    Boton: TButton;'#10'    Query: TADOQuery;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
  EscribeDos(Suya + '\UAdo.dfm', 'object FormAdo: TFormAdo'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''A'''#10'  ClientHeight = 200'#10 +
    '  ClientWidth = 300'#10'  object Boton: TButton'#10'    Left = 8'#10'    Top = 8'#10'    Width = 75'#10'    Height = 25'#10 +
    '    Caption = ''B'''#10'    TabOrder = 0'#10'  end'#10'  object Query: TADOQuery'#10'    Parameters = <>'#10'    Left = 200'#10 +
    '    Top = 16'#10'  end'#10'end'#10);
  var DeAntes := Permisos(Escritorio);
  var R := Llama('delphi_designer', ['command', 'preview', 'path', Suya + '\UAdo.dfm', 'out', Suya + '\o.png'], 240);
  var J := TJson.De(R);
  Check('S14 el render dibuja desde un escritorio de sesion 0, en su contenedor', TFile.Exists(Suya + '\o.png') and (J['components'].Num = 2),
    Copy(R, 1, 500));
  Check('S15 ...y no se deja por el camino un componente de ADO', J.Hay and not J['ignored'].Algo, Copy(R, 1, 500));
  Check('S16 al terminar el render quedan las ACE de antes', Iguales(Permisos(Escritorio), DeAntes), Junta(Permisos(Escritorio)));
end;

procedure TDelphiTestServicio.Mide;
begin
  var Puerto := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Srv]'#10'Token=%s'#10 +
    'Roots=%s'#10'AllowTests=1'#10, [Puerto, TOKEN, Jaula]));
  try
    Monta(Puerto);
    var Fin := Segundos + 30;
    while (EstadoDelPuerto(Puerto) = 'FREE') and (Segundos < Fin) do
      Sleep(100);
    Check('fixture: el servidor arranca en el escritorio restringido (sesion 0 simulada)', EstadoDelPuerto(Puerto) <> 'FREE',
      Format('no escucho en %d', [Puerto]));
    Srv := Cliente(Puerto, TOKEN, 900, 'servicio');
    ElProyecto;
    Uno;
    Dos(Puerto);
    ElRender;
  finally
    // sin consola no se le puede PARAR (CTRL_BREAK): se mata, y se recoge lo que deja
    if Pid <> 0 then
      MataAlHijo(Pid);
    if Escritorio <> 0 then
      CloseDesktop(Escritorio);
    if Estacion <> 0 then
      CloseWindowStation(Estacion);
  end;
end;

initialization
  Apunta('delphi_test_servicio', 'delphi_test service-desktop battery', TDelphiTestServicio);

end.
