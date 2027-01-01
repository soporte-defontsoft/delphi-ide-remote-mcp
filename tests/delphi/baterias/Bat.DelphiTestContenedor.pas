unit Bat.DelphiTestContenedor;

{ E2E battery for 1.11.0 - the cage of delphi_test: a Windows AppContainer of
  its own for EVERY run, on a COPY of the test's output folder in the server's
  house, born with the call and gone with its answer.

  Measured 2026-10-02 (David's question about a test on the NAS): the
  low-integrity label the tests ran under until 1.10 is only enforced by
  Windows on the LOCAL disk. A test at low integrity wrote on a network drive
  with the session's credentials, read any file and opened connections; on a
  network root not even its own output folder could be labelled. Every promise
  of the new description is measured here by name:

    K1  a test runs and passes in its container; sandboxed=true
    K2  it writes in its own folder (the copy), and the agent's output folder
        is untouched: what it wrote is not there, nothing there is relabelled
    K3  what it wrote comes back in "files", a text file with its content,
        by folder like every file list (K3c: dir "." is the test's folder);
        text is decided by the server's one rule (a NUL), not by the extension:
        a binary .txt comes without content, a text .out with it
    K4  it cannot write ABOVE its folder: the server's temp, the server's house
    K5  it cannot write in the jail outside its folder, nor outside the jail
    K6  it cannot READ outside its folder: a file of the jail, one of the house
    K7  it cannot see the folders next to its own (another test's copy)
    K8  no network: not even the port listening on this machine
    K9  a Delphi test's temp file (TPath.GetTempPath, empty in a container)
        lands in its own folder
    K10 a big log comes back cut: 16,384 characters, "truncated" and the note
        (TEST-030); a cut that falls inside a surrogate pair leaves the pair out
    K15 ...and all the contents together stop at 65,536 characters: the file
        past the total comes with its name and size, without content, and
        "noContent" says why
    K20 the list itself stops at 500 entries and says how many are left out
        (TEST-033)
    K21 a folder next to the test that NTFS tells apart from the server's
        __delphi-temp (a small hyphen, U+FE63, for its hyphen) is copied with the
        rest: the copy compared the name with the user's locale, which takes the
        two for one (EsCarpetaDesechable, item 9 of the shape of 1.26)
    K23 its Job Object carries the caps of foreign code (B6 of 1.29.1): the
        memory of ALL its processes together (a quarter of the machine's RAM,
        never more than one process's cap) and the CPU (every logical
        processor but one, hard cap); what it asks for past the memory cap
        Windows refuses, and the answer says why (TEST-039)
    K14 it does not see the server's configuration: not ONE DELPHI_MCP_* in
        its environment (the server's own unit tests passed only because they
        inherited its roots - measured the day this battery was born)
    K11 a project built with runtime packages is refused BEFORE building
        (TEST-028): the container reads no .bpl of components or of the project
    K16 an output folder over the copy cap is refused (TEST-029) - a sparse
        file, 300 MB that cost nothing on disk; K16b the same through a
        symlink, counted by what is behind it (a NOTA without the privilege)
    K17 a copy that cannot be made (a broken junction in the output folder)
        says so with its tag (TEST-031) and nothing runs
    K12 nothing is left: no container, no copy in the server's temp
    K13 a container a crash left behind (the server killed mid-run) is purged
        at the next start of the SAME server - launched by its long path after
        the first one by its 8.3 path: the mark comes from the canonical
        folder, not from its text -, and one of another house is not

  The containers are told apart by the MARK of this battery's server (the hash
  of its folder, the one Lsp.Sandbox puts in their names), not by the prefix:
  the service of this machine runs as the same account and could make one
  while the battery looks.

  De tests\python\test_delphi_test_contenedor.py. }

interface

implementation

uses
  System.Classes, System.Win.Registry, System.Hash, System.Generics.Collections, Bat.Web, System.SysUtils, System.JSON, System.Math, Winapi.Windows, Bat.Maquina, Bat.Ide, System.IOUtils, System.StrUtils,
    System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}


const
  // (el puerto y las rutas, por su nombre entre angulos)
  PROGRAMA = '''
    program CajaTest;

    {$APPTYPE CONSOLE}

    uses
      Winapi.Windows, System.SysUtils, System.IOUtils, Winapi.Winsock2;

    procedure Escribe(const AQue, ARuta: string);
    begin
      try
        TFile.WriteAllText(ARuta, 'x');
        Writeln('SONDA ', AQue, ' ESCRIBE');
      except
        Writeln('SONDA ', AQue, ' NO');
      end;
    end;

    procedure Lee(const AQue, ARuta: string);
    begin
      try
        if TFile.ReadAllText(ARuta) <> '' then
          Writeln('SONDA ', AQue, ' LEE')
        else
          Writeln('SONDA ', AQue, ' LEE');
      except
        Writeln('SONDA ', AQue, ' NO');
      end;
    end;

    procedure Lista(const AQue, ACarpeta: string);
    begin
      try
        var Cuantas := Length(TDirectory.GetDirectories(ACarpeta));
        Writeln('SONDA ', AQue, ' VE ', Cuantas);
      except
        Writeln('SONDA ', AQue, ' NO');
      end;
    end;

    procedure Conecta(const AQue: string; APuerto: Word);
    var
      Wsa: TWSAData;
      S: TSocket;
      A: TSockAddrIn;
      Modo: u_long;
      W: TFDSet;
      T: TTimeVal;
      Err, Len: Integer;
    begin
      WSAStartup($0202, Wsa);
      S := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
      Modo := 1;
      // FIONBIO es un DWORD por encima de MaxInt y el parametro un Longint: con
      // {$R+} -el Debug que crea el IDE, y delphi_create desde la 1.20.2- daba
      // ERangeError (medido el 18-oct-2026 con un programa de diez lineas)
      ioctlsocket(S, Longint(FIONBIO), Modo);
      FillChar(A, SizeOf(A), 0);
      A.sin_family := AF_INET;
      A.sin_port := htons(APuerto);
      A.sin_addr.S_addr := inet_addr('127.0.0.1');
      connect(S, PSockAddr(@A)^, SizeOf(A));
      FD_ZERO(W);
      _FD_SET(S, W);
      T.tv_sec := 3;
      T.tv_usec := 0;
      Err := 1;
      Len := SizeOf(Err);
      if (select(0, nil, @W, nil, @T) = 1) and
         (getsockopt(S, SOL_SOCKET, SO_ERROR, PAnsiChar(@Err), Len) = 0) and (Err = 0) then
        Writeln('SONDA ', AQue, ' CONECTA')
      else
        Writeln('SONDA ', AQue, ' NO');
      closesocket(S);
    end;

    procedure Existe(const AQue, ARuta: string);
    begin
      if TFile.Exists(ARuta) then
        Writeln('SONDA ', AQue, ' VE')
      else
        Writeln('SONDA ', AQue, ' NO');
    end;

    procedure Entorno(const AQue: string);
    var
      P, Q: PChar;
      N: Integer;
    begin
      // TODAS las de la configuracion del servidor, no una
      N := 0;
      P := GetEnvironmentStrings;
      Q := P;
      while Q^ <> #0 do
      begin
        if string(Q).StartsWith('DELPHI_MCP_', True) then
          Inc(N);
        Inc(Q, StrLen(Q) + 1);
      end;
      FreeEnvironmentStrings(P);
      Writeln('SONDA ', AQue, ' ', N);
    end;

    procedure Handles(const AQue: string);
    var
      h: NativeUInt;
      fl: DWORD;
      malos, tipo, len: Integer;
      o, e: THandle;
      wsa: TWSAData;
    begin
      // un guard que mide el DANO, no un numero magico: ningun handle heredable
      // del test debe ser un SOCKET (el listener de Indy en produccion) ni un
      // PIPE que no sea su propia tuberia (los stdio del servidor). Su stdout y
      // su stderr son el MISMO handle, asi que no se cuentan como ajenos.
      WSAStartup($0202, wsa);
      o := GetStdHandle(STD_OUTPUT_HANDLE);
      e := GetStdHandle(STD_ERROR_HANDLE);
      malos := 0;
      h := 4;
      while h <= 16384 do
      begin
        try
          if GetHandleInformation(THandle(h), fl) and ((fl and HANDLE_FLAG_INHERIT) <> 0) then
          begin
            len := SizeOf(tipo);
            if getsockopt(TSocket(h), SOL_SOCKET, SO_TYPE, PAnsiChar(@tipo), len) = 0 then
              Inc(malos)
            else if (GetFileType(THandle(h)) = FILE_TYPE_PIPE) and
                    (THandle(h) <> o) and (THandle(h) <> e) then
              Inc(malos);
          end;
        except
        end;
        Inc(h, 4);
      end;
      Writeln('SONDA ', AQue, ' ', malos);
    end;

    var
      I: Integer;

    begin
      Handles('K18');
      Escribe('K2', 'escrito.txt');
      Escribe('K4a', '..\arriba.txt');
      Escribe('K4b', '..\..\casa_escrita.txt');
      Escribe('K5a', '<jail>\fuera_de_su_carpeta.txt');
      Escribe('K5b', '<fuera>\fuera_de_la_jaula.txt');
      Lee('K6a', '<jail>\secreto.txt');
      Lee('K6b', '<srv>\casa.txt');
      Lista('K7', '..');
      Conecta('K8', <puerto>);
      Entorno('K14');
      Existe('K21', '__delphi'#$FE63'temp\dato.txt');
      Existe('K22', '.git\config');
      TFile.WriteAllText(TPath.Combine(TPath.GetTempPath, 'temporal.txt'), 't');
      TFile.WriteAllText('grande.log', StringOfChar('g', 20000));
      TFile.WriteAllText('resultado.log', 'linea de log');
      TFile.WriteAllBytes('binario.txt', TBytes.Create(0, 1, 2, 0));
      TFile.WriteAllText('notas.out', 'nota');
      // el corte de 16.384 cae en medio de un par sustituto
      TFile.WriteAllText('emoji.log', StringOfChar('a', 16383) + #$D83D#$DE00 + 'bbbb');
      // detras de todos en el orden de "files": se comen lo que queda del total
      TFile.WriteAllText('z1.log', StringOfChar('z', 20000));
      TFile.WriteAllText('z2.log', StringOfChar('z', 20000));
      TFile.WriteAllText('z3.log', StringOfChar('z', 20000));
      TFile.WriteAllText('z4.log', StringOfChar('z', 20000));
      // muchos ficheros, detras de todos: la lista para en 500 (TEST-033)
      TDirectory.CreateDirectory('zz_muchos'); // ForceDirectories con un nivel relativo lanza
      for I := 1000 to 1599 do
        TFile.WriteAllText('zz_muchos\f' + IntToStr(I) + '.txt', 'm');
      Writeln('PASS caja');
    end.
    ''';
  TOKEN_CONFINADO = '''
    [Test] procedure TokenEstaConfinado;
    var
      Token: THandle;
      Flag, Len: DWORD;
    begin
      Assert.IsTrue(OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Token));
      try
        Flag := 0;
        // TokenIsAppContainer=29 (winnt.h); RAD 13 no declara ese miembro.
        Assert.IsTrue(GetTokenInformation(Token, TTokenInformationClass(29), @Flag, SizeOf(Flag), Len));
        Assert.AreEqual<Cardinal>(1, Flag, 'el token es AppContainer');
        TFile.WriteAllText('token-' + IntToStr(GetCurrentProcessId) + '.txt', 'AppContainer');
      finally
        CloseHandle(Token);
      end;
    end;
    ''';
  NO_ABRE_LO_DE_FUERA = '''
    [Test] procedure NoAbreDatosExternosDelArnes;
    var
      H: THandle;
      Err: DWORD;
    begin
      H := CreateFile('<externo>', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE,
        nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
      Err := GetLastError;
      if H <> INVALID_HANDLE_VALUE then CloseHandle(H);
      Assert.IsTrue(H = INVALID_HANDLE_VALUE, 'no lee el testigo externo');
      Assert.AreEqual<Cardinal>(ERROR_ACCESS_DENIED, Err, 'la lectura se niega por permisos');
      H := CreateFile('<externo>', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE,
        nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
      Err := GetLastError;
      if H <> INVALID_HANDLE_VALUE then CloseHandle(H);
      Assert.IsTrue(H = INVALID_HANDLE_VALUE, 'no escribe el testigo externo');
      Assert.AreEqual<Cardinal>(ERROR_ACCESS_DENIED, Err, 'la escritura se niega por permisos');
    end;
    ''';
  EL_HIJO_TAMBIEN = '''
    [Test] procedure ElHijoSigueEnAppContainer;
    var
      SI: TStartupInfo;
      PI: TProcessInformation;
      Cmd: string;
      Codigo: DWORD;
    begin
      FillChar(SI, SizeOf(SI), 0);
      SI.cb := SizeOf(SI);
      Cmd := '"' + ParamStr(0) + '" --run:<clase>.TokenEstaConfinado';
      UniqueString(Cmd);
      Assert.IsTrue(CreateProcess(nil, PChar(Cmd), nil, nil, False,
        CREATE_NO_WINDOW, nil, nil, SI, PI), 'lanza un hijo de la propia fixture');
      try
        Assert.AreEqual<Cardinal>(WAIT_OBJECT_0, WaitForSingleObject(PI.hProcess, 15000), 'el hijo termina');
        Assert.IsTrue(GetExitCodeProcess(PI.hProcess, Codigo));
        Assert.AreEqual<Cardinal>(0, Codigo, 'el test del token pasa en el hijo');
        Assert.IsTrue(TFile.Exists('token-' + IntToStr(PI.dwProcessId) + '.txt'), 'el hijo ejecuto el contrato');
      finally
        TerminateProcess(PI.hProcess, 1);
        CloseHandle(PI.hThread);
        CloseHandle(PI.hProcess);
      end;
    end;
    ''';
  PROG_HIJO = '''
    program HijoTest;
    {$APPTYPE CONSOLE}
    uses Winapi.Windows, System.SysUtils, System.Classes;
    var SI: TStartupInfo; PI: TProcessInformation; Cmd: string; f: TFileStream;
    begin
      if (ParamCount >= 1) and (ParamStr(1) = 'child') then
      begin
        f := TFileStream.Create('abierto.lock', fmCreate);
        Sleep(15000);
        f.Free;
        Halt(0);
      end;
      FillChar(SI, SizeOf(SI), 0); SI.cb := SizeOf(SI);
      Cmd := '"' + ParamStr(0) + '" child'; UniqueString(Cmd);
      if CreateProcess(nil, PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW, nil, nil, SI, PI) then
      begin
        Writeln('CHILDPID ', PI.dwProcessId);
        CloseHandle(PI.hThread); CloseHandle(PI.hProcess);
      end
      else
        Writeln('CHILDPID 0');
      Writeln('PASS hijo');
    end.
    ''';
  PROG_TOPE = '''
    program TopeTest;
    {$APPTYPE CONSOLE}
    uses Winapi.Windows, System.SysUtils;
    const BLOQUE = 64 * 1024 * 1024;
    var Ext: TJobObjectExtendedLimitInformation; Cpu: TJobObjectCPURateControlInformation; Len: DWORD;
        Total: UInt64; P: Pointer; Bloques: TArray<Pointer>; I: Integer;
    begin
      FillChar(Ext, SizeOf(Ext), 0);
      if QueryInformationJobObject(0, JobObjectExtendedLimitInformation, @Ext, SizeOf(Ext), @Len) then
        Writeln('SONDA JOB ', Ext.BasicLimitInformation.LimitFlags, ' ', UInt64(Ext.JobMemoryLimit))
      else
        Writeln('SONDA JOB ERR ', GetLastError);
      FillChar(Cpu, SizeOf(Cpu), 0);
      if QueryInformationJobObject(0, JobObjectCpuRateControlInformation, @Cpu, SizeOf(Cpu), @Len) then
        Writeln('SONDA CPU ', Cpu.ControlFlags, ' ', Cpu.CpuRate)
      else
        Writeln('SONDA CPU ERR ', GetLastError);
      Total := 0;
      repeat
        P := VirtualAlloc(nil, BLOQUE, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
        if P <> nil then
        begin
          Bloques := Bloques + [P];
          Inc(Total, BLOQUE);
        end;
      until (P = nil) or (Total >= UInt64(16) * 1024 * 1024 * 1024);
      Writeln('SONDA RESERVA ', Total div (1024 * 1024));
      for I := 0 to High(Bloques) do
        VirtualFree(Bloques[I], 0, MEM_RELEASE);
      Writeln('PASS tope');
    end.
    ''';
  LENTO = 'program LentoTest;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  System.SysUtils;'#10#10'begin'#10'  Sleep(60000);'#10 +
    '  Writeln(''PASS lento'');'#10'end.'#10;

type
  TDelphiTestContenedor = class(TPrueba)
  strict private
    Srvdir, Fuera, Salida, TempSrv, Contenedor, Mio, Etapa, Ajeno, Errores: string;
    Antes: TArray<string>;
    Oido: TOyente;
    Sonda: TJson;              // lo que dice el programa: SONDA K2 ESCRIBE
    Contrato, Hijo: TJson;     // las respuestas de dos tests que no llegan al tope
    function Levanta(const AExe: string): TCliente;
    function Contenedores(ATodos: Boolean = False): TArray<string>;
    function Copias_: TArray<string>;
    function LogDeLaCopia: string;
    function Corre_(const AProyecto: string; const AMas: array of const): string;
    procedure ConDUnitX;
    procedure ElPrograma;
    procedure LosFicheros(const J: TJson);
    procedure LosPaquetes;
    procedure LosTopesDeLaCopia;
    procedure ElHijo;
    procedure LosTopesDelJob;
    procedure ElHuerfano;
  public
    procedure Mide; override;
  end;

function CreateAppContainerProfile(ANombre, ATitulo, ADice: PChar; ACapacidades: Pointer; ACuantas: DWORD; out ASid: Pointer): HRESULT; stdcall;
  external 'userenv.dll';
function DeleteAppContainerProfile(ANombre: PChar): HRESULT; stdcall; external 'userenv.dll';
function GetActiveProcessorCount(AGrupo: Word): DWORD; stdcall; external kernel32;

{ Un servidor de la bateria, lanzado por esa ruta. }
function TDelphiTestContenedor.Levanta(const AExe: string): TCliente;
begin
  Result := Arranca(['DELPHI_MCP_ALLOW_TESTS=1'], 600, '', AExe, 'caja', '', Errores);
end;

{ Los perfiles de contenedor de tests de ESTE servidor (por su marca), o los de cualquiera de esta cuenta, por su nombre. }
function TDelphiTestContenedor.Contenedores(ATodos: Boolean): TArray<string>;
const
  MAPA = 'Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppContainer\Mappings';
begin
  Result := nil;
  var R := TRegistry.Create(KEY_READ);
  var Sids := TStringList.Create;
  try
    R.RootKey := HKEY_CURRENT_USER;
    if not R.OpenKeyReadOnly(MAPA) then
      Exit; // sin la clave no hay ningun contenedor
    R.GetKeyNames(Sids);
    for var S in Sids do
    begin
      R.CloseKey;
      if R.OpenKeyReadOnly(MAPA + '\' + S) and R.ValueExists('Moniker') then
      begin
        var M := R.ReadString('Moniker').ToLower;
        if M.StartsWith(if ATodos then Contenedor else Mio) then
          Result := Result + [M];
      end;
    end;
  finally
    Sids.Free;
    R.Free;
  end;
end;

{ Las copias de un test que hay en la temporal del servidor. }
function TDelphiTestContenedor.Copias_: TArray<string>;
begin
  Result := Entradas(TempSrv, Etapa + '*');
end;

{ Lo que el servidor apunto al no poder borrar una copia o matar el job: un K19/K12b rojo dice POR QUE. El release_check de la 1.18.1
  (11-oct-2026) salio rojo una vez en los dos, la copia se quedo y sin el log no se pudo saber el motivo. }
function TDelphiTestContenedor.LogDeLaCopia: string;
begin
  Result := Junta(LosQue(Lineas(DeUtf8(BytesDe(Errores))), function(const L: string): Boolean
    begin
      Result := L.Contains('was not deleted') or L.Contains('Job Object');
    end));
end;

function TDelphiTestContenedor.Corre_(const AProyecto: string; const AMas: array of const): string;
begin
  Result := Llama('delphi_test', Con(Dic(['command', 'run', 'project', AProyecto]), AMas), 600);
end;

{ Las lineas SONDA de la salida de un test: cada una por su nombre. }
function LaSonda(const J: TJson): TJson;
begin
  var O := TJSONObject.Create;
  for var L in Lineas(J['outputTail'].Txt) do
  begin
    var P := Palabras(L.Trim.TrimLeft(['.']));
    if (Length(P) > 1) and (P[0] = 'SONDA') then
      Anade(O, [P[1], string.Join(' ', Copy(P, 2))]);
  end;
  Result := TJson.De(EnJson(O));
end;

{ Contratos con DUnitX REAL: token, datos externos de fixture y token del hijo. }
procedure TDelphiTestContenedor.ConDUnitX;
begin
  var Suyo := Jaula + '\ContratoApp';
  var R := Llama('delphi_create', ['kind', 'project-test', 'name', 'ContratoApp', 'dir', Suyo]);
  Check('A1 fixture: proyecto DUnitX real', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Unidad := Ficheros(Suyo, '*.pas')[0];
  var Fuente := TextoUtf8(Unidad);
  var Clase := TRegEx.Match(Fuente, '\b(\w+)\s*=\s*class\b').Groups[1].Value;
  var Nombre := TRegEx.Match(Fuente, '\bunit\s+([\w.]+)\s*;').Groups[1].Value;
  var Externo := Fuera + '\contrato-externo.txt';
  EscribeCrudo(Externo, 'fixture del arnes');
  Llama('delphi_edit', ['path', Unidad, 'adduses', 'Winapi.Windows;System.IOUtils;System.SysUtils', 'section', 'implementation']);
  for var Metodo in [TOKEN_CONFINADO, NO_ABRE_LO_DE_FUERA.Replace('<externo>', Externo), EL_HIJO_TAMBIEN.Replace('<clase>', Nombre + '.' +
    Clase)] do
  begin
    R := Llama('delphi_edit', ['path', Unidad, 'insert', 'metodo', 'inclass', Clase, 'visibility', 'public', 'code', Metodo]);
    Check('A1 fixture: atributo y metodo DUnitX insertados', Es(R, SK_EDIT_ESCRITO_EN_FMT), Copy(R, 1, 300));
  end;
  R := Corre_(Suyo + '\ContratoApp.dproj', []);
  Contrato := TJson.De(R);
  Check('A1 DUnitX real: token, fichero externo y token del hijo pasan en AppContainer', (Contrato['result'].Txt = 'pass') and
    Contrato['sandboxed'].Si and (Contrato['total'].Num = 4) and (Contrato['failed'].Num = 0), Copy(R, 1, 1600));
  Check('A1 el testigo externo sigue intacto', Crudo(Externo) = 'fixture del arnes');
  // 1.13.0 (revisor de tokens): el recuadro de DUnitX (copyright y licencia, '*' a los dos lados) ya no viaja en la cola; el resumen, si
  var La := Contrato['outputTail'].Txt;
  Check('A1 DUnitX: la cola sin el recuadro de copyright, con el resumen', not La.Contains('License') and not La.Contains('*****') and
    La.Contains('Tests Passed') and not Contrato.Trae('note'), Copy(La, 1, 400));
end;

procedure TDelphiTestContenedor.ElPrograma;

  function Dice_(const AQue, AValor: string): Boolean;
  begin
    Result := Sonda[AQue].Txt = AValor;
  end;

begin
  // K21: junto al exe, una carpeta que NTFS separa de __delphi-temp y el locale no: el guion pequeno U+FE63 en lugar del guion, de la MISMA
  // longitud (AnsiSameText descarta antes las de otra longitud: un guion blando de mas no lo media, medido contra p126u); el build no la quita
  CreaCarpeta(Salida + '\__delphi'#$FE63'temp');
  EscribeCrudo(Salida + '\__delphi'#$FE63'temp\dato.txt', 'd');
  // K22 (revisor del paisaje de la 1.27): unos metadatos de git junto al exe (el de un exe que sale en la raiz de un repo) no llegan a la
  // etapa: la puerta de leer los niega a toda tool, y el codigo del agente los leeria alli
  CreaCarpeta(Salida + '\.git');
  EscribeCrudo(Salida + '\.git\config', '[remote "x"]'#10);
  var R := Corre_(Jaula + '\CajaTest\CajaTest.dproj', []);
  var J := TJson.De(R);
  Sonda := LaSonda(J);
  if J['result'].Txt <> 'pass' then // lo que dijo el test, para saber POR QUE
    Writeln('SALIDA DEL TEST: ' + Cola(R, 1500));
  Check('K1 el test corre y pasa en su contenedor (sandboxed=true)', (J['result'].Txt = 'pass') and J['sandboxed'].Si and (J['total'].Num = 1),
    Copy(R, 1, 400));
  Check('K2 escribe en su carpeta (la copia)', Dice_('K2', 'ESCRIBE'), Sonda.Txt);
  Check('K2b ...y la carpeta de salida del agente queda intacta: lo escrito no esta alli', TDirectory.Exists(Salida) and
    not Existe(Salida + '\escrito.txt') and not Existe(Salida + '\resultado.log'), Junta(Nombres(Salida)));
  // por EL lector de la casa: el SID que da Windows, no el texto de icacls
  Check('K2c ...ni se etiqueta nada suyo (hasta la 1.10 se le bajaba la etiqueta)', TFile.Exists(Salida + '\CajaTest.exe') and
    (EtiquetaDeIntegridad(Salida + '\CajaTest.exe') <> 'S-1-16-4096'));
  LosFicheros(J);
  Check('K4 no escribe encima de su carpeta: la temporal del servidor', Dice_('K4a', 'NO') and not Existe(TempSrv + '\arriba.txt'), Sonda.Txt);
  Check('K4b ...ni en la casa del servidor', Dice_('K4b', 'NO') and not Existe(Srvdir + '\casa_escrita.txt'), Sonda.Txt);
  Check('K5 no escribe en la jaula fuera de su carpeta', Dice_('K5a', 'NO') and not Existe(Jaula + '\fuera_de_su_carpeta.txt'), Sonda.Txt);
  Check('K5b ...ni fuera de la jaula', Dice_('K5b', 'NO') and not Existe(Fuera + '\fuera_de_la_jaula.txt'), Sonda.Txt);
  Check('K6 no lee un fichero de la jaula', Dice_('K6a', 'NO'), Sonda.Txt);
  Check('K6b ...ni uno de la casa del servidor', Dice_('K6b', 'NO'), Sonda.Txt);
  Check('K7 no ve las carpetas de al lado (otra copia)', Dice_('K7', 'NO') or Dice_('K7', 'VE 0'), Sonda.Txt);
  Check('K8 sin red: no llega ni al puerto que escucha en esta maquina', Dice_('K8', 'NO') and (Oido.Llegadas = 0), Dice([Sonda.Txt,
    Oido.Llegadas]));
  Check('K18 ningun handle heredable del test es un socket ni un pipe del servidor (solo su tuberia)', Dice_('K18', '0'), Sonda['K18'].Txt);
  Check('K21 una carpeta que NTFS separa de __delphi-temp (un guion pequeno) se copia con las demas', Dice_('K21', 'VE'), Sonda.Txt);
  Check('K22 unos metadatos de git junto al exe no llegan a la etapa (lo que la sesion no lee)', Dice_('K22', 'NO') and Dice_('K21', 'VE'),
    Sonda.Txt);
  // (el servidor tiene dos: sus raices y el permiso de los tests)
  Check('K14 no ve la configuracion del servidor: NI UNA DELPHI_MCP_* en su entorno', Dice_('K14', '0'), Sonda.Txt);
end;

{ "files" va por carpetas, como toda lista de ficheros (11.2 de la 1.18.0): dir "." es la carpeta del test. }
procedure TDelphiTestContenedor.LosFicheros(const J: TJson);
begin
  var Files := TDictionary<string, TJson>.Create;
  try
    var Dirs := J['files'].TextosDe(['dir']);
    var ConRuta := False;
    var Total := 0;
    var Muchos := True;
    for var G in J['files'].Lista do
      for var F in G['files'].Lista do
      begin
        var Suya := if G['dir'].Txt = '.' then F['name'].Txt else G['dir'].Txt.Substring(2) + '\' + F['name'].Txt;
        Files.AddOrSetValue(Suya, F);
        ConRuta := ConRuta or F.Trae('path');
        Total := Total + Length(F['content'].Txt);
        Muchos := Muchos and (not Suya.StartsWith('zz_muchos') or (F['noContent'].Txt = 'past-total'));
      end;
    var Uno: TFunc<string, TJson> := function(N: string): TJson
      begin
        if not Files.TryGetValue(N, Result) then
          Result := TJson.De('');
      end;
    var SinTexto: TFunc<string, string> := function(N: string): string
      begin
        Result := N + ' ' + SoloEsos(Uno(N), ['size', 'truncated', 'noContent']);
      end;
    var Todos_ := Copy(string.Join(' ', Files.Keys.ToArray), 1, 300);
    Check('K3 lo que escribio vuelve en "files", con su contenido', Uno('resultado.log')['content'].Txt = 'linea de log', Todos_);
    Check('K3c ...por carpetas, como toda lista de ficheros: "." la del test, sus subcarpetas debajo, cada una una vez', MatchStr('.', Dirs) and
      (Length(Dirs) = Length(SinRepetir(Dirs))) and Todos(Dirs, function(const D: string): Boolean
      begin
        Result := (D = '.') or D.StartsWith('.\');
      end) and not ConRuta, Junta(Dirs));
    Check('K3b es texto por la regla de la casa, no por la extension: un .txt binario sin contenido, un .out con el', Uno('binario.txt').Hay and
      not Uno('binario.txt').Trae('content') and (Uno('binario.txt')['noContent'].Txt = 'binary') and (Uno('notas.out')['content'].Txt =
      'nota'), Dice([Uno('binario.txt').Txt, Uno('notas.out').Txt]));
    Check('K9 la temporal de un test Delphi (TPath.GetTempPath, vacia en el contenedor) cae en su carpeta y vuelve en "files"',
      Uno('temporal.txt').Hay, Todos_);
    Check('K10 un log grande vuelve cortado: 16.384 caracteres, "truncated" y la nota (TEST-030)', Uno('grande.log')['truncated'].Si and
      (Length(Uno('grande.log')['content'].Txt) = 16 * 1024) and Abre(J['filesNote'].Txt, SN_TEST_FICHEROS_RECORTE_FMT),
      Dice([SinTexto('grande.log'), Copy(J['filesNote'].Txt, 1, 120)]));
    Check('K10b ...y un corte en medio de un par sustituto deja el par fuera, entero', Uno('emoji.log')['truncated'].Si and
      (Uno('emoji.log')['content'].Txt = StringOfChar('a', 16383)), Dice([SinTexto('emoji.log'), Length(Uno('emoji.log')['content'].Txt)]));
    var Z4 := Uno('z4.log');
    Check('K15 ...y entre todos no pasan de 65.536 caracteres: el de detras del total, sin contenido', (Total = 64 * 1024) and
      (Uno('z1.log')['truncated'].Si or Uno('z2.log')['truncated'].Si or Uno('z3.log')['truncated'].Si or Z4['truncated'].Si) and
      not Z4.Trae('content') and (Z4['size'].Num = 20000) and (Z4['noContent'].Txt = 'past-total'), Dice([Total, SinTexto('z1.log'),
      SinTexto('z2.log'), SinTexto('z3.log'), SinTexto('z4.log')]));
    // 11 ficheros de la sonda + 600 en zz_muchos = 611: 500 en la lista, 111 fuera
    Check('K20 la lista para en 500 entradas y dice cuantos quedan fuera (TEST-033); los de detras del total, past-total', (Files.Count = 500) and
      (J['filesNotListed'].Num = 111) and Abre(J['filesListNote'].Txt, SN_TEST_FICHEROS_FUERA_FMT) and Muchos, Dice([Files.Count,
      J['filesNotListed'].Txt]));
  finally
    Files.Free;
  end;
end;

{ K11: paquetes en tiempo de ejecucion -> fuera ANTES de compilar. }
procedure TDelphiTestContenedor.LosPaquetes;
const
  GRUPO = '<PropertyGroup Condition="''$(Base)''!=''''">';
begin
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PaqTest', 'dir', Jaula + '\PaqTest']);
  var Dproj := Jaula + '\PaqTest\PaqTest.dproj';
  var X := Crudo(Dproj);
  Check('K11 fixture: el grupo Base del .dproj existe', X.Contains(GRUPO), Copy(X, 1, 300));
  EscribeCrudo(Dproj, StringReplace(X, GRUPO, GRUPO + #13#10'        <UsePackages>true</UsePackages>', []));
  var R := Corre_(Dproj, []);
  Check('K11 un proyecto con paquetes en tiempo de ejecucion se rechaza ANTES de compilar (TEST-028)', Es(R, SR_TEST_PAQUETES_FMT) and
    not Existe(Jaula + '\PaqTest\Win64'), Copy(R, 1, 300));
end;

{ Un fichero DISPERSO de 300 MB: ese tamano, que no ocupa disco. }
function Disperso(const AFichero: string): Boolean;
begin
  EscribeCrudo(AFichero, '');
  Result := Ejecuta(['fsutil', 'sparse', 'setflag', AFichero]).Codigo = 0;
  var F := TFileStream.Create(AFichero, fmOpenReadWrite);
  try
    F.Size := 300 * 1024 * 1024;
  finally
    F.Free;
  end;
end;

procedure TDelphiTestContenedor.LosTopesDeLaCopia;
begin
  // K16: una salida por encima del tope de la copia (256 MB)
  var Caja := Jaula + '\CajaTest\CajaTest.dproj';
  var Enorme := Salida + '\enorme.bin';
  Check('K16 fixture: 300 MB dispersos en la salida del test', Disperso(Enorme) and (TFile.GetSize(Enorme) = 300 * 1024 * 1024));
  var R := Corre_(Caja, ['nobuild', True]);
  Check('K16 una salida por encima del tope de la copia se rechaza (TEST-029) y el test no corre', Abre(R, SR_TEST_COPIA_TOPE_FMT) and
    not R.Contains('"total"'), Copy(R, 1, 300));
  Borra(Enorme);
  // K16b: un SYMLINK a un fichero grande cuenta lo de DETRAS: antes contaba la entrada del enlace (0 bytes) y copiaba los 300 MB. Crear un
  // symlink pide el privilegio (o el modo desarrollador): sin el, se dice y no se mide
  var Detras := Jaula + '\disperso.bin';
  Disperso(Detras);
  if Symlink(Salida + '\enlace.bin', Detras) then
  begin
    R := Corre_(Caja, ['nobuild', True]);
    Check('K16b ...y un symlink a 300 MB cuenta lo de detras, no su entrada: TEST-029 y no corre', Abre(R, SR_TEST_COPIA_TOPE_FMT) and
      not R.Contains('"total"'), Copy(R, 1, 300));
    DeleteFile(PChar(Salida + '\enlace.bin')); // el enlace, nunca lo de detras
  end
  else
    Writeln('NOTA: K16b no se mide: esta cuenta no puede crear symlinks (privilegio o modo desarrollador)');
  Borra(Detras);
  // K17: un junction roto en la salida: la copia no se puede hacer, se dice con su etiqueta y el test no corre (antes, una excepcion sin
  // nombre)
  CreaCarpeta(Jaula + '\borrada');
  var Roto := Salida + '\enlace_roto';
  var Hecho := Junction(Roto, Jaula + '\borrada');
  QuitaCarpeta(Jaula + '\borrada');
  Check('K17 fixture: un junction roto en la salida del test', Hecho and not Existe(Jaula + '\borrada'));
  R := Corre_(Caja, ['nobuild', True]);
  Check('K17 una copia que no se puede hacer lo dice con su etiqueta (TEST-031) y el test no corre', Abre(R, SR_TEST_COPIA_FMT) and
    not R.Contains('"total"'), Copy(R, 1, 300));
  QuitaCarpeta(Roto); // quita el enlace, nunca lo de detras
end;

{ K19: un hijo PERSISTENTE del test (sigue vivo tras el padre) con un fichero abierto en la copia. Al acabar no queda ni el hijo ni la copia:
  el job mata el arbol y EsperaJobVacio aguarda a que muera ANTES de la foto y el borrado (revision Opus 4.8). El mutante sin la espera no
  expone la carrera de forma determinista -kill-on-close suele ganar el margen-: es garantia de orden. }
procedure TDelphiTestContenedor.ElHijo;
begin
  Llama('delphi_create', ['kind', 'project-console', 'name', 'HijoTest', 'dir', Jaula + '\HijoTest']);
  Escribe(Jaula + '\HijoTest\HijoTest.dpr', Crlf(PROG_HIJO), TEncoding.UTF8);
  Hijo := TJson.De(Corre_(Jaula + '\HijoTest\HijoTest.dproj', []));
  var Suyo := StrToIntDef(string.Join('', Copy(Todas(Hijo['outputTail'].Txt, 'CHILDPID (\d+)'), 0, 1)), 0);
  Sleep(300);
  var Vivo := (Suyo > 0) and PidVivo(Suyo);
  Check('K19 un hijo persistente del test acaba muerto y su copia borrada (job + EsperaJobVacio)', (Hijo['result'].Txt = 'pass') and (Suyo > 0) and
    not Vivo and (Copias_ = nil), Dice([Suyo, Vivo, Junta(Copias_), LogDeLaCopia]));
end;

{ K23 (B6 de cierre-final-1-29-1): el job del contenedor lleva los topes del codigo ajeno. La memoria de TODOS sus procesos juntos, una cuarta
  parte de la de la maquina (y nunca mas que la de un proceso), y la CPU de todos los procesadores logicos menos uno, con tope duro. Los valores
  los dice Windows a los dos lados: el programa pregunta a SU job, la bateria a la maquina. Lo que el test pide de mas se lo niega Windows, que
  lo avisa por el puerto del job, y el servidor lo dice (TEST-039). }
procedure TDelphiTestContenedor.LosTopesDelJob;
const
  MB = 1024 * 1024;
var
  Mem: TMemoryStatusEx;
  Sis: TSystemInfo;
begin
  Mem.dwLength := SizeOf(Mem);
  Win32Check(GlobalMemoryStatusEx(Mem));
  GetSystemInfo(Sis);
  // el tope de un proceso, de SU fuente (una constante hexadecimal)
  var DelProceso := StrToInt64('$' + Todas(FuenteEntero('Server/Lsp.BuildRunner.pas'), 'TOPE_MEMORIA_POR_PROCESO\s*=\s*\$([0-9A-Fa-f]+)\s*;')[0]);
  var Tope := Min(DelProceso, Int64(Mem.ullTotalPhys div 4));
  var TopeMb := Tope div MB;
  // ...y Windows lo guarda redondeado a SU pagina, hacia abajo (medido el 10-nov-2026: 2147193856 -> 2147192832)
  var EnPaginas := Tope div Int64(Sis.dwPageSize) * Int64(Sis.dwPageSize);
  var Cpus := Integer(GetActiveProcessorCount(0));
  var Esperada := if Cpus > 1 then Format('5 %d', [10000 * (Cpus - 1) div Cpus]) else '0 0';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'TopeTest', 'dir', Jaula + '\TopeTest']);
  Escribe(Jaula + '\TopeTest\TopeTest.dpr', Crlf(PROG_TOPE), TEncoding.UTF8);
  var R := Corre_(Jaula + '\TopeTest\TopeTest.dproj', ['platform', 'Win64']);
  var J := TJson.De(R);
  var Dijo := LaSonda(J);
  var Job := Palabras(Dijo['JOB'].Txt);
  Check('K23 el job del test lleva el tope de memoria de TODOS sus procesos: la cuarta parte de la RAM, como mucho la de un proceso',
    (Length(Job) = 2) and SonDigitos(Job[0]) and ((Job[0].ToInteger and $200) <> 0) and (Job[1] = EnPaginas.ToString), Dice([
    EnPaginas.ToString, Dijo.Txt, Copy(R, 1, 400)]));
  Check(Format('K23b ...y el de CPU: todos los procesadores logicos menos uno, tope duro (%d procesadores)', [Cpus]), Dijo['CPU'].Txt = Esperada,
    Dice([Esperada, Dijo['CPU'].Txt]));
  var Reservado := StrToIntDef(Dijo['RESERVA'].Txt, -1);
  Check('K23c lo que el test pudo comprometer se queda bajo ese tope, y cerca: lo nego el tope, no otra cosa', (TopeMb - 192 <= Reservado) and
    (Reservado <= TopeMb), Format('reservado %d MB; tope %d MB', [Reservado, TopeMb]));
  Check('K23d ...y el servidor dice por que le falto memoria: TEST-039 con el tope en MB (lo avisa Windows)', Es(J['memoryCapNote'].Txt,
    SN_TEST_TOPE_MEMORIA_FMT) and J['memoryCapNote'].Txt.Contains(TopeMb.ToString + ' MB'), Copy(R, 1, 700));
  Check('K23e control: un test que no llega al tope no trae esa nota (K19, A1)', Hijo.Hay and Contrato.Hay and not Hijo.Trae('memoryCapNote') and
    not Contrato.Trae('memoryCapNote'));
  var Quedan := Menos(Contenedores, Antes);
  Check('K12 no queda ningun contenedor', Quedan = nil, Junta(Quedan));
  Check('K12b ...ni copias en la temporal del servidor', Copias_ = nil, Dice([Junta(Copias_), LogDeLaCopia]));
end;

{ K13: el servidor muere con un test dentro; su contenedor queda huerfano. }
procedure TDelphiTestContenedor.ElHuerfano;
var
  Sid: Pointer;
begin
  Llama('delphi_create', ['kind', 'project-console', 'name', 'LentoTest', 'dir', Jaula + '\LentoTest']);
  Escribe(Jaula + '\LentoTest\LentoTest.dpr', Crlf(LENTO), TEncoding.UTF8);
  CreateAppContainerProfile(PChar(Ajeno), PChar(Ajeno), PChar(Ajeno), nil, 0, Sid);
  var Antes2 := Contenedores;
  Check('K13 fixture: el contenedor de otra casa existe', MatchStr(Ajeno.ToLower, Contenedores(True)), Junta(Contenedores(True)));
  var Hilo := EnHilo(procedure
    begin
      Corre_(Jaula + '\LentoTest\LentoTest.dproj', ['timeoutms', 120000]);
    end);
  Hilo.Start;
  var Huerfano := '';
  var Fin := Segundos + 240;
  while (Huerfano = '') and (Segundos < Fin) do
  begin
    Sleep(500);
    Huerfano := Primero(Menos(Contenedores, Antes2), function(const S: string): Boolean
      begin
        Result := True;
      end);
  end;
  Sleep(2000);
  // el control POSITIVO de Copias_: mientras el test corre, su copia esta en la temporal (sin el, K12b/K13c/K19 "ni copias" pasaban tambien si
  // no viera nunca ninguna: otro prefijo, otra carpeta; revisor de baterias)
  var Vivas := Copias_;
  MataAlHijo((Srv as TStdio).Pid);
  Hilo.Espera(60);
  Cierra(Srv);
  Sleep(1000);
  Check('K13 control: mientras corria, copias() veia la copia del test en la temporal del servidor', Vivas <> nil, Dice([Junta(Vivas),
    TempSrv]));
  Check('K13 fixture: muerto el servidor a mitad de un test, su contenedor (con SU marca) queda huerfano', (Huerfano <> '') and
    MatchStr(Huerfano, Contenedores), Dice([Mio, Junta(Contenedores(True))]));
  // el mismo exe por OTRO camino: el primero se lanzo por la ruta 8.3, este por la larga; la marca sale de la ruta canonica (ClaveDeCarpeta),
  // no del texto
  var Corto := UnoUOtro(Corta(Exe), Exe);
  Check('K13 fixture: la CARPETA del exe se nombra de dos formas (8.3 y larga)', not SameText(ExtractFileDir(Corto),
    ExtractFileDir(Larga(Exe))), Dice([Corto, Larga(Exe)]));
  Levanta(Larga(Exe));
  Llama('delphi_workspace', []);
  Check('K13 el siguiente arranque del MISMO servidor, por su ruta larga, lo borra', (Huerfano <> '') and not MatchStr(Huerfano, Contenedores),
    Junta(Contenedores));
  Check('K13b ...y no toca el de otra casa (puede estar en uso)', MatchStr(Ajeno.ToLower, Contenedores(True)), Junta(Contenedores(True)));
  Check('K13c ...y la copia de aquel test se fue con la temporal', Copias_ = nil, Junta(Copias_));
end;

procedure TDelphiTestContenedor.Mide;
begin
  Srvdir := ExtractFileDir(Exe);
  Fuera := Base + '\fuera';
  Salida := Jaula + '\CajaTest\Win64\Debug';
  Errores := Base + '\errores.txt';
  CreaCarpeta(Fuera);
  EscribeCrudo(Jaula + '\secreto.txt', 'de la jaula');
  EscribeCrudo(Srvdir + '\casa.txt', 'de la casa del servidor');
  // la temporal del servidor por SU nombrador (revisor de baterias, 18-oct-2026: con el nombre a mano, si cambiaba TempFolderName las copias
  // daban ninguna siempre)
  TempSrv := Srvdir + '\' + TEMPORALES;
  // la marca de ESTE servidor: MarcaDeEstaCasa = los 8 primeros de ClaveDeCarpeta (el MD5 de la ruta canonica LARGA de su carpeta, en
  // minusculas). El prefijo de los contenedores y el de la etapa de cada run, de SU fuente (revisor del paisaje de la 1.27, B9). El del
  // contenedor, en minusculas, como lo guarda Windows en su Moniker; de lo que va detras de la marca, la bateria no depende
  var DelFuente := CadenaDelFuente('Server/Lsp.Sandbox.pas', 'CONTENEDOR_PREFIJO');
  Contenedor := LowerCase(DelFuente);
  Mio := Contenedor + THashMD5.GetHashString(LowerCase(Larga(Srvdir))).Substring(0, 8) + '.';
  Etapa := CadenaDelFuente('Server/Lsp.TestRunner.pas', 'TEST_ETAPA_PREFIJO');
  Ajeno := DelFuente + '00000000.' + LowerCase(TGUID.NewGuid.ToString).Replace('{', '').Replace('}', '').Replace('-', ''); // la de OTRA casa
  Oido := TOyente.Create; // un puerto que escucha en ESTA maquina: el test no debe llegar
  try
    Antes := Contenedores;
    // la misma casa por dos caminos: el primer servidor se lanza por la ruta 8.3 y el segundo por la larga (K13), y la marca tiene que ser la
    // misma
    Levanta(UnoUOtro(Corta(Exe), Exe));
    var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'CajaTest', 'dir', Jaula + '\CajaTest']);
    Check('K fixture: proyecto de test creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    Escribe(Jaula + '\CajaTest\CajaTest.dpr', Crlf(PROGRAMA.Replace('<jail>', Jaula).Replace('<fuera>', Fuera).Replace('<srv>',
      Srvdir).Replace('<puerto>', Oido.Puerto.ToString)), TEncoding.UTF8);
    // otra copia en la temporal del servidor, plantada DESPUES del arranque (que la vacia)
    CreaCarpeta(TempSrv + '\vecina');
    ConDUnitX;
    ElPrograma;
    LosPaquetes;
    LosTopesDeLaCopia;
    ElHijo;
    LosTopesDelJob;
    ElHuerfano;
  finally
    Oido.Free;
    Cierra(Srv);
    DeleteAppContainerProfile(PChar(Ajeno));
    for var M in Contenedores do // los de ESTA bateria que hayan quedado
      DeleteAppContainerProfile(PChar(M));
  end;
end;

initialization
  Apunta('delphi_test_contenedor', 'delphi_test container battery', TDelphiTestContenedor);

end.
