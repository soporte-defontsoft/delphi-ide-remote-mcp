unit Bat.Db;

{ El arnes de las baterias de delphi_db: las bases de PRUEBAS (el proyecto "mcp-pruebas" del json de produccion, mcp_pruebas en un SQL
  Server y en el PostgreSQL de la red: David, 6-nov-2026), su copia al json de la bateria junto a la copia del exe, y el SQL del ARNES
  (crear y borrar sus tablas) por el cliente de cada motor. Las credenciales viajan por fichero o por el entorno y NUNCA se imprimen.
  En una maquina sin esas bases, no se mide y se dice. }

interface

uses
  Winapi.Windows, System.SysUtils, System.JSON, System.Generics.Collections, System.SyncObjs, Winapi.Winsock2, Bat.Arnes, Bat.Prueba, Bat.Maquina;

const
  { El proyecto del json de la bateria: el que abre DELPHI_MCP_DB_PROJECTS. }
  PROYECTO = 'pruebas';
  LOS_DOS: TArray<string> = ['mssql', 'pg'];

type
  TPruebaDb = class(TPrueba)
  strict protected
    Ms, Pg: TJson;               // las dos entradas de pruebas
    Respuestas: TArray<string>;  // todo lo que ha dicho delphi_db
    { Lo primero de todas: sin las bases en esta maquina, la bateria acaba sin checks y lo dice. }
    procedure Prepara;
    { Una entrada del json: COMO conectar, de ABase, y lo que diga AMas; lo que se puede hacer (access) lo pone cada bateria. }
    function Entrada(const ABase: TJson; const AMas: array of const): TJSONObject;
    { El json de conexiones de la copia del exe, con estas bases en PROYECTO. }
    procedure Conexiones(ABases: TJSONObject);
    { El SQL del arnes; True si se ejecuto. El de SQL Server, con la credencial de la entrada 'mssql' de la bateria. }
    function SqlMs(const ASql: string): Boolean;
    function SqlPg(const ASql: string): Boolean;
    { El mismo psql, sin esperarlo: para retener un bloqueo mientras se mide otra cosa. nil sin psql. }
    function SqlPgFondo(const ASql: string): TPrograma;
    { El mismo trabajo en los dos: los motores en que salio. Del otro, una NOTA con AQue: alli no se mide. }
    function EnLosDos(const AMs, APg: string; const AQue: string = 'no responde o no deja crear la tabla'): TArray<string>;
    function LevantaDb(const ANombre: string; const AMas: TArray<string> = nil; APlazo: Integer = 120): TCliente;
    function Db(const AArgs: array of const; APlazo: Integer = 0): string; overload;
    function Db(AArgs: TJSONObject; APlazo: Integer = 0): string; overload;
    function DbJ(const AArgs: array of const): TJson; // lo mismo, ya como JSON
    { Las POSICIONES de los secretos que aparecen en alguna respuesta: nunca el secreto ni un trozo. }
    function Fugas: string;
  protected
    function SitioDelExe: string; override;
  end;

{ Un campo con lo que se le pone, uno de los de values: PonCampo('nombre', ['uno']). }
function PonCampo(const ACampo: string; const AValor: array of const): TJSONObject;
{ Una fecha ('2025-02-03T04:05:06') como la da delphi_db desde ese motor en ESTA maquina. El controlador de SQL Server que trae Windows
  no conoce datetime2 y la da como un texto suyo, '2025-02-03 04:05:06.0000000': es lo que hay donde nadie ha puesto otro (la maquina
  virtual de la 13.2, 30-dic-2026). Cual hay lo dice Windows, su lista de controladores. }
function FechaDe(const AMotor, AFecha: string): string;

type
  { Si una conexion calla en ese mensaje: su tipo ('Q', 'P') y su SQL. }
  TCallaEn = reference to function(const ATipo, ASql: string): Boolean;

  TProxyPg = class;

  { Una conexion a traves del proxy: en que mensaje callo, y si la cerro ya el cliente. }
  TTramo = class
  strict private
    FProxy: TProxyPg;
    FCliente, FBase: TSocket;
    FRetenido: TArray<TBytes>;
    FCallado: Boolean;
    function Pasa(const AMensaje: TBytes; const ATipo, ASql: string): Boolean;
  private
    FOrden: string;
    FCerrada: Boolean;
    procedure DelCliente;
    procedure DeLaBase;
    procedure Cuelga;
  public
    constructor Create(AProxy: TProxyPg; ACliente, ABase: TSocket);
    { Vuelve la red: pasa lo retenido, y lo que siga. }
    procedure Suelta;
    property Orden: string read FOrden;
    property Cerrada: Boolean read FCerrada;
  end;

  { Un proxy TCP entre el servidor y el PostgreSQL de pruebas que CALLA a mitad de una llamada: la red que se queda muda, ni contesta ni
    cierra. Arma prepara el corte: la primera conexion que mande un mensaje con ACallaEn verdadero deja de pasar a la base desde ese
    mensaje (lo retiene, no cierra) y queda en Callada. Lo de la base pasa siempre, y las demas conexiones pasan enteras. Lee el
    protocolo de PG: tras el arranque, sin tipo, cada mensaje es su tipo y su longitud. }
  TProxyPg = class
  strict private
    FHost: string;
    FPuertoPg, FPuerto: Integer;
    FEscucha: TSocket;
    FTramos: TObjectList<TTramo>;
    FHilos: TArray<IHilo>;
    FCallada: TTramo;
    procedure Acepta;
    function Conecta: TSocket;
  private
    FCerrojo: TCriticalSection;
    FCallaEn: TCallaEn;
    procedure Callo(ATramo: TTramo);
  public
    constructor Create(const AHost: string; APuertoPg: Integer);
    destructor Destroy; override;
    procedure Arma(ACallaEn: TCallaEn);
    property Puerto: Integer read FPuerto;
    property Callada: TTramo read FCallada;
  end;

implementation

uses
  System.IOUtils, System.StrUtils, System.Classes, System.Win.Registry;

const
  PROD_JSON = 'C:\Delphi-mcp-Server\connections\databases\db-connections.json';
  PROD_PG = 'C:\Delphi-mcp-Server\drivers\PG';

{ El cliente de PostgreSQL de la maquina de pruebas, por la carpeta del usuario. }
function PSQL: string;
begin
  Result := GetEnvironmentVariable('USERPROFILE') + '\pgsql\bin\psql.exe';
end;

function PonCampo(const ACampo: string; const AValor: array of const): TJSONObject;
begin
  Result := Obj(['field', ACampo]);
  var L := Lista(AValor);
  Result.AddPair('value', L.Items[0].Clone as TJSONValue);
  L.Free;
end;

function FechaDe(const AMotor, AFecha: string): string;
begin
  Result := AFecha;
  if AMotor <> 'mssql' then
    Exit;
  var Hay := TStringList.Create;
  var R := TRegistry.Create(KEY_READ);
  try
    R.RootKey := HKEY_LOCAL_MACHINE;
    if R.OpenKeyReadOnly('SOFTWARE\ODBC\ODBCINST.INI\ODBC Drivers') then
      R.GetValueNames(Hay);
    for var N in Hay do
      if ContainsText(N, 'SQL Server') and (ContainsText(N, 'ODBC Driver') or ContainsText(N, 'Native Client')) then
        Exit;
    Result := AFecha.Replace('T', ' ') + '.0000000';
  finally
    R.Free;
    Hay.Free;
  end;
end;

{ TPruebaDb }

function TPruebaDb.SitioDelExe: string;
begin
  Result := 'srv';
end;

procedure TPruebaDb.Prepara;
begin
  var Todas_ := TJson.De(TextoUtf8(PROD_JSON))['db-connections']['projects']['mcp-pruebas']['databases'];
  if not TFile.Exists(PROD_JSON) or not Todas_['mssql'].Hay or not Todas_['pg'].Hay or not TDirectory.Exists(PROD_PG) then
    NoMide('sin bases de pruebas en esta maquina: sin el proyecto mcp-pruebas en el json de produccion o sin drivers\PG');
  Ms := Todas_['mssql'];
  Pg := Todas_['pg'];
  var Suyos := ExtractFileDir(Exe) + '\drivers\PG';
  for var D in Debajo(PROD_PG, True) + [PROD_PG] do
    CreaCarpeta(Suyos + D.Substring(Length(PROD_PG)));
  for var F in Debajo(PROD_PG) do
    TFile.Copy(F, Suyos + F.Substring(Length(PROD_PG)));
end;

function TPruebaDb.Entrada(const ABase: TJson; const AMas: array of const): TJSONObject;
begin
  var Suya := TJSONObject.Create;
  for var K in ['engine', 'provider', 'server', 'port', 'database', 'user', 'password'] do
    if ABase[K].Hay then
      Suya.AddPair(K, ABase[K].Copia);
  Anade(Suya, AMas);
  Result := Suya;
end;

procedure TPruebaDb.Conexiones(ABases: TJSONObject);
begin
  var D := ExtractFileDir(Exe) + '\connections\databases';
  CreaCarpeta(D);
  EscribeCrudo(D + '\db-connections.json', AUtf8(EnJson(Obj(['db-connections', Obj(['projects', Obj([PROYECTO, Obj(['databases',
    ABases])])])]))));
end;

function TPruebaDb.SqlMs(const ASql: string): Boolean;
begin
  Escribe(Base + '\arnes.sql', ASql, TEncoding.UTF8);
  Escribe(Base + '\arnes.ps1', Format('$ErrorActionPreference=''Stop'''#10 +
    '$j = Get-Content -Raw -Encoding UTF8 ''%s'' | ConvertFrom-Json'#10 +
    '$e = $j.''db-connections''.projects.''%s''.databases.mssql'#10 +
    '$b = New-Object System.Data.SqlClient.SqlConnectionStringBuilder'#10 +
    '$b[''Data Source''] = $e.server; $b[''Initial Catalog''] = $e.database; $b[''User ID''] = $e.user'#10 +
    '$b[''Password''] = $e.password; $b[''Connect Timeout''] = 15'#10 +
    '$c = New-Object System.Data.SqlClient.SqlConnection($b.ConnectionString); $c.Open()'#10 +
    '$q = $c.CreateCommand(); $q.CommandText = Get-Content -Raw -Encoding UTF8 ''%s'''#10 +
    '[void]$q.ExecuteNonQuery(); $c.Close(); ''ok'''#10, [ExtractFileDir(Exe) + '\connections\databases\db-connections.json', PROYECTO,
    Base + '\arnes.sql']), TEncoding.UTF8);
  var S := Ejecuta(['powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', Base + '\arnes.ps1']);
  Result := (S.Codigo = 0) and S.Texto.Contains('ok');
end;

{ La orden de psql. El SQL, en un fichero UTF-8 (-f): por la linea de ordenes Windows lo pasa en su pagina ANSI, y la A con tilde
  llegaba como 0xC1 a un cliente UTF8 (medido el 6-nov-2026). }
function OrdenPsql(const APg: TJson; const AFichero: string): TArray<string>;
begin
  Result := [PSQL, '-h', APg['server'].Txt, '-p', UnoUOtro(APg['port'].Txt, '5432'), '-U', APg['user'].Txt, '-d', APg['database'].Txt, '-w',
    '-v', 'ON_ERROR_STOP=1', '-q', '-f', AFichero];
end;

{ La credencial, por el entorno, y sin el pgpass de la cuenta. }
function EntornoPsql(const APg: TJson; const ABase: string): TArray<string>;
begin
  Result := ['PGPASSWORD=' + APg['password'].Txt, 'PGPASSFILE=' + ABase + '\no-existe.pgpass', 'PGCLIENTENCODING=UTF8'];
end;

function TPruebaDb.SqlPg(const ASql: string): Boolean;
begin
  if not TFile.Exists(PSQL) then
  begin
    Writeln('  (arnes PG: no hay psql en la carpeta del usuario)');
    Exit(False);
  end;
  EscribeCrudo(Base + '\arnes_pg.sql', AUtf8(ASql));
  var S := Ejecuta(OrdenPsql(Pg, Base + '\arnes_pg.sql'), '', EntornoPsql(Pg, Base));
  Result := S.Codigo = 0;
  if not Result then
    Writeln('  (arnes PG: ' + Copy(S.Texto.Trim, 1, 200).Replace(Pg['password'].Txt, '***') + ')');
end;

function TPruebaDb.SqlPgFondo(const ASql: string): TPrograma;
begin
  if not TFile.Exists(PSQL) then
    Exit(nil);
  EscribeCrudo(Base + '\arnes_pg_fondo.sql', AUtf8(ASql));
  var Orden := '';
  for var S in OrdenPsql(Pg, Base + '\arnes_pg_fondo.sql') do
    Orden := Orden + '"' + S + '" ';
  Result := TPrograma.Create(Orden.TrimRight, '', EntornoPsql(Pg, Base));
end;

function TPruebaDb.EnLosDos(const AMs, APg, AQue: string): TArray<string>;
begin
  Result := nil;
  if SqlMs(AMs) then
    Result := Result + ['mssql'];
  if SqlPg(APg) then
    Result := Result + ['pg'];
  for var M in Menos(LOS_DOS, Result) do
    Writeln(Format('NOTA: %s %s: no se mide', [M, AQue]));
end;

function TPruebaDb.LevantaDb(const ANombre: string; const AMas: TArray<string>; APlazo: Integer): TCliente;
begin
  Result := Arranca(['DELPHI_MCP_DB_PROJECTS=' + PROYECTO] + AMas, APlazo, '', '', ANombre);
end;

function TPruebaDb.Db(const AArgs: array of const; APlazo: Integer): string;
begin
  Result := Db(Obj(AArgs), APlazo);
end;

function TPruebaDb.Db(AArgs: TJSONObject; APlazo: Integer): string;
begin
  Result := Llama('delphi_db', AArgs, APlazo);
  Respuestas := Respuestas + [Result];
end;

function TPruebaDb.DbJ(const AArgs: array of const): TJson;
begin
  Result := TJson.De(Db(AArgs));
end;

function TPruebaDb.Fugas: string;
begin
  // claves, servidores, la base real y los usuarios como los citan los errores de cada motor, tambien en su idioma: un PostgreSQL en
  // espanol cita con comillas latinas
  var Secretos := LosQue(SinRepetir([Ms['password'].Txt, Pg['password'].Txt, Ms['server'].Txt, Pg['server'].Txt, Ms['database'].Txt] +
    Ms['server'].Txt.Split(['\']) + ['''' + Ms['user'].Txt + '''', '"' + Pg['user'].Txt + '"', #$00AB + Pg['user'].Txt + #$00BB]),
    function(const S: string): Boolean
    begin
      Result := S <> '';
    end);
  Exige(Length(Secretos) >= 6, 'la lista de secretos se ha quedado corta: no se miraria nada');
  Result := '';
  for var I := 0 to High(Secretos) do
    for var R in Respuestas do
      if ContainsText(R, Secretos[I]) then
      begin
        Result := (Result + ' ' + I.ToString).Trim;
        Break;
      end;
end;

{ TTramo }

function Entero32(const B: TBytes; ADonde: Integer): Integer;
begin
  Result := (B[ADonde] shl 24) or (B[ADonde + 1] shl 16) or (B[ADonde + 2] shl 8) or B[ADonde + 3];
end;

procedure MandaTodo(ASocket: TSocket; const A: TBytes);
begin
  var Van := 0;
  while Van < Length(A) do
  begin
    var N := send(ASocket, A[Van], Length(A) - Van, 0);
    if N <= 0 then
      Exit; // el otro lado se fue
    Inc(Van, N);
  end;
end;

constructor TTramo.Create(AProxy: TProxyPg; ACliente, ABase: TSocket);
begin
  inherited Create;
  FProxy := AProxy;
  FCliente := ACliente;
  FBase := ABase;
end;

procedure TTramo.Cuelga;
begin
  closesocket(FCliente);
  closesocket(FBase);
end;

procedure TTramo.Suelta;
begin
  FProxy.FCerrojo.Enter;
  try
    FCallado := False;
    for var M in FRetenido do
      MandaTodo(FBase, M);
    FRetenido := nil;
  finally
    FProxy.FCerrojo.Leave;
  end;
end;

{ Pasa el mensaje a la base, o lo retiene si calla (desde este, si es el que se esperaba). }
function TTramo.Pasa(const AMensaje: TBytes; const ATipo, ASql: string): Boolean;
begin
  FProxy.FCerrojo.Enter;
  try
    if (ATipo <> '') and not FCallado and Assigned(FProxy.FCallaEn) and FProxy.FCallaEn(ATipo, ASql) then
    begin
      FCallado := True;
      FOrden := ATipo + ' ' + Copy(ASql, 1, 80);
      FProxy.Callo(Self);
    end;
    Result := not FCallado;
    if Result then
      MandaTodo(FBase, AMensaje)
    else
      FRetenido := FRetenido + [AMensaje];
  finally
    FProxy.FCerrojo.Leave;
  end;
end;

{ El SQL de un mensaje del cliente: Q (consulta simple: el texto) y P (parse: nombre y texto); '' en los demas. }
function SqlDeMensaje(const M: TBytes): string;
begin
  Result := '';
  if not CharInSet(Char(M[0]), ['Q', 'P']) then
    Exit;
  var Trozos := DeBytes(Copy(M, 5)).Split([#0]);
  if M[0] = Ord('Q') then
    Result := DeUtf8(Trozos[0])
  else if Length(Trozos) > 1 then
    Result := DeUtf8(Trozos[1]);
end;

procedure TTramo.DelCliente;
var
  Lee: array[0..65535] of Byte;
begin
  var Buf: TBytes := nil;
  var Arranque := True;
  repeat
    var N := recv(FCliente, Lee, SizeOf(Lee), 0);
    if N <= 0 then
      Break;
    var Ya := Length(Buf);
    SetLength(Buf, Ya + N);
    Move(Lee, Buf[Ya], N);
    repeat
      var Largo_: Integer;
      var Tipo := '';
      var Sql := '';
      if Arranque then
      begin
        if (Length(Buf) < 8) or (Length(Buf) < Entero32(Buf, 0)) then
          Break;
        Largo_ := Entero32(Buf, 0);
        // SSLRequest y GSSENCRequest van antes del arranque, tambien sin tipo
        Arranque := (Entero32(Buf, 4) = 80877103) or (Entero32(Buf, 4) = 80877104);
      end
      else
      begin
        if (Length(Buf) < 5) or (Length(Buf) < Entero32(Buf, 1) + 1) then
          Break;
        Largo_ := Entero32(Buf, 1) + 1;
        Tipo := Char(Buf[0]);
        Sql := SqlDeMensaje(Copy(Buf, 0, Largo_));
      end;
      Pasa(Copy(Buf, 0, Largo_), Tipo, Sql);
      Buf := Copy(Buf, Largo_);
    until False;
  until False;
  FCerrada := True;
  shutdown(FBase, SD_SEND); // el cierre del cliente llega a la base, como en TCP
end;

procedure TTramo.DeLaBase;
var
  Lee: array[0..65535] of Byte;
begin
  repeat
    var N := recv(FBase, Lee, SizeOf(Lee), 0);
    if N <= 0 then
      Break;
    var B: TBytes;
    SetLength(B, N);
    Move(Lee, B[0], N);
    MandaTodo(FCliente, B);
  until False;
  // ...y el de la base al cliente: PQcancel espera a que la base CIERRE la conexion de la cancelacion, y sin esto el proxy la dejaba
  // abierta y libpq esperaba para siempre (medido el 9-nov-2026)
  shutdown(FCliente, SD_SEND);
end;

{ TProxyPg }

constructor TProxyPg.Create(const AHost: string; APuertoPg: Integer);
var
  Donde: TSockAddrIn;
  Datos: TWSAData;
begin
  inherited Create;
  WSAStartup($0202, Datos);
  FHost := AHost;
  FPuertoPg := APuertoPg;
  FCerrojo := TCriticalSection.Create;
  FTramos := TObjectList<TTramo>.Create;
  FEscucha := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  Donde := Default(TSockAddrIn);
  Donde.sin_family := AF_INET;
  Donde.sin_addr.S_addr := htonl(INADDR_LOOPBACK);
  Exige(bind(FEscucha, TSockAddr(Donde), SizeOf(Donde)) = 0, 'el proxy no puede escuchar');
  listen(FEscucha, 16);
  var Largo_: Integer := SizeOf(Donde);
  getsockname(FEscucha, TSockAddr(Donde), Largo_);
  FPuerto := ntohs(Donde.sin_port);
  var H := EnHilo(Acepta);
  FHilos := [H];
  H.Start;
end;

destructor TProxyPg.Destroy;
begin
  closesocket(FEscucha); // solo eso despierta a quien espera en accept
  FCerrojo.Enter;
  for var T in FTramos do
    T.Cuelga;
  FCerrojo.Leave;
  for var H in FHilos do
    H.Espera(10);
  FTramos.Free;
  FCerrojo.Free;
  WSACleanup;
  inherited;
end;

function TProxyPg.Conecta: TSocket;
var
  Pide: TAddrInfoW;
  Salen: PAddrInfoW;
begin
  Pide := Default(TAddrInfoW);
  Pide.ai_family := AF_INET;
  Pide.ai_socktype := SOCK_STREAM;
  if GetAddrInfoW(PChar(FHost), PChar(FPuertoPg.ToString), Pide, Salen) <> 0 then
    Exit(INVALID_SOCKET);
  Result := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if connect(Result, Salen.ai_addr^, Salen.ai_addrlen) <> 0 then
  begin
    closesocket(Result);
    Result := INVALID_SOCKET;
  end;
  FreeAddrInfoW(Salen^);
end;

procedure TProxyPg.Acepta;
begin
  repeat
    var C := accept(FEscucha, nil, nil);
    if C = INVALID_SOCKET then
      Exit;
    var B := Conecta;
    if B = INVALID_SOCKET then
    begin
      closesocket(C);
      Continue;
    end;
    var T := TTramo.Create(Self, C, B);
    var Ida := EnHilo(T.DelCliente);
    var Vuelta := EnHilo(T.DeLaBase);
    FCerrojo.Enter;
    FTramos.Add(T);
    FHilos := FHilos + [Ida, Vuelta];
    FCerrojo.Leave;
    Ida.Start;
    Vuelta.Start;
  until False;
end;

procedure TProxyPg.Arma(ACallaEn: TCallaEn);
begin
  FCerrojo.Enter;
  FCallaEn := ACallaEn;
  FCallada := nil;
  FCerrojo.Leave;
end;

{ (con el cerrojo cogido) }
procedure TProxyPg.Callo(ATramo: TTramo);
begin
  FCallaEn := nil;
  FCallada := ATramo;
end;

end.
