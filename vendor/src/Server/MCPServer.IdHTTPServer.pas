unit MCPServer.IdHTTPServer;

interface

// TaurusTLS provides OpenSSL 3.x support with modern ECDHE cipher suites
// Install via GetIt Package Manager: Search for "TaurusTLS" or get from https://github.com/JPeterMugaas/TaurusTLS
{ $DEFINE USE_TAURUS_TLS}  // [local change] disabled: standard Indy SSL, no TaurusTLS dependency

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, // [local change] Mcp-Session-Id on SSE initialize
  System.Classes,
  System.JSON,
  System.Rtti,
  System.IOUtils,
  System.Generics.Collections,
  IdHTTPServer,
  IdContext,
  IdCustomHTTPServer,
  IdGlobal,
  IdGlobalProtocols,
  {$IFDEF USE_TAURUS_TLS}
  TaurusTLS,
  {$ELSE}
  IdSSLOpenSSL,
  {$ENDIF}
  IdServerIOHandler,
  IdException, // [local change] EIdCouldNotBindSocket
  MCPServer.Types,
  MCPServer.Settings,
  MCPServer.JsonRpcProcessor;

type
  // [local change 2026-12-30] the port this server was told to open is taken:
  // its message names it (SE_SYS_PORT_TAKEN_FMT). Its own class, so that a host
  // with a face (the tray) can tell its operator and go
  EMCPPortTaken = class(Exception);

  // [local change] tells the host which access level the current request
  // authenticated at, so it can flag the worker thread (read-only vs full).
  TAccessLevelEvent = reference to procedure(AReadOnly: Boolean);

  // [local change] full bearer authorization delegated to the host: ONE place
  // (the host's guard) knows every credential - the global pair AND the
  // per-workspace tokens. When assigned it REPLACES the built-in two-tier
  // check; the host sets its own per-thread scope flags inside the callback.
  TAuthorizeFunc = reference to function(const AAuth: string): Boolean;
  // [local change 2026-10-14] why a credential the host refused is refused,
  // when it is not "no such token": '' = the plain 401; otherwise a 403 with
  // that text (a right token whose workspace is closed got "invalid token")
  TDenyReasonFunc = reference to function(const AAuth: string): string;
  // [local change] a second route next to the MCP endpoint (direct file
  // download): the host serves it; this class only authenticates and routes.
  TRouteEvent = reference to procedure(RequestInfo: TIdHTTPRequestInfo;
    ResponseInfo: TIdHTTPResponseInfo);

  TMCPIdHTTPServer = class(TComponent)
  private
    FHTTPServer: TIdHTTPServer;
    {$IFDEF USE_TAURUS_TLS}
    FSSLHandler: TTaurusTLSServerIOHandler;
    {$ELSE}
    FSSLHandler: TIdServerIOHandlerSSLOpenSSL;
    {$ENDIF}
    FManagerRegistry: IMCPManagerRegistry;
    FCoreManager: IMCPCapabilityManager;
    FJsonRpcProcessor: TMCPJsonRpcProcessor;
    FPort: Word;
    FActive: Boolean;
    FAuthToken: string; // [local change] optional Bearer token for remote use
    FReadOnlyToken: string;      // [local change] second token: read-only access
    FAnonymousReadOnly: Boolean; // [local change] no token = read-only access
    FOnAccessLevel: TAccessLevelEvent; // [local change] per-request RO/RW flag
    FOnAuthorize: TAuthorizeFunc; // [local change] full bearer check by the host
    FOnDenyReason: TDenyReasonFunc; // [local change] see TDenyReasonFunc
    FBindIP: string; // [local change] bind to ONE interface ('' = all)
    FFilesRoute: string;        // [local change] '' = no download route
    FOnFileRequest: TRouteEvent; // [local change] GET handler for FFilesRoute
    FSettings: TMCPSettings;
    FEventIDCounter: Int64;
    // [local change 2026-10-25] Indy did not finish stopping within its time:
    // FHTTPServer is left to the process exit (see Stop)
    FAbandoned: Boolean;
    procedure ConfigureSSL;
    procedure HandleQuerySSLPort(APort: Word; var VUseSSL: Boolean);
    procedure HandleHTTPRequest(Context: TIdContext; RequestInfo: TIdHTTPRequestInfo; ResponseInfo: TIdHTTPResponseInfo);
    // [local change] accept the Bearer scheme (Indy rejects unknown schemes
    // with 401 "Unsupported authorization scheme" before our handler runs)
    procedure HandleParseAuthentication(AContext: TIdContext;
      const AAuthType, AAuthData: string; var VUsername, VPassword: string;
      var VHandled: Boolean);
    function VerifyAndSetCORSHeaders(RequestInfo: TIdHTTPRequestInfo; ResponseInfo: TIdHTTPResponseInfo): Boolean;
    procedure HandleOptionsRequest(ResponseInfo: TIdHTTPResponseInfo);
    procedure HandleGetRequest(RequestInfo: TIdHTTPRequestInfo; ResponseInfo: TIdHTTPResponseInfo);
    procedure HandlePostRequest(Context: TIdContext; RequestInfo: TIdHTTPRequestInfo; ResponseInfo: TIdHTTPResponseInfo);
    procedure HandlePostRequestSSE(Context: TIdContext; RequestInfo: TIdHTTPRequestInfo; ResponseInfo: TIdHTTPResponseInfo; const RequestBody: string; const SessionID: string);
    procedure HandlePostRequestJSON(RequestInfo: TIdHTTPRequestInfo; ResponseInfo: TIdHTTPResponseInfo; const RequestBody: string; const SessionID: string);
    procedure HandlePostRequestModerno(Context: TIdContext; RequestInfo: TIdHTTPRequestInfo; ResponseInfo: TIdHTTPResponseInfo; const RequestBody: string; const APeticion: TPeticionModerna);
    function GetNextEventID: string;
    // [local change 1.29.1] UN evento SSE (id, event, data) de un mensaje
    // JSON-RPC: la respuesta de un POST y cada latido (Lsp.Progreso)
    function EventoSse(const AJson: string): string;
    function AcceptsSSE(const AcceptHeader: string): Boolean;
  public
    constructor Create(Owner: TComponent); override;
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
    property Port: Word read FPort write FPort;
    property Active: Boolean read FActive;
    // [local change] two-tier Bearer auth. AuthToken grants read-write;
    // ReadOnlyToken grants read-only; AnonymousReadOnly lets tokenless
    // requests in as read-only. With any token configured, everything else
    // is answered 401. With nothing configured: open, read-write (local
    // trusted mode). OnAccessLevel fires on every accepted request so the
    // host can flag the worker thread (threads are reused: always fired).
    property AuthToken: string read FAuthToken write FAuthToken;
    property ReadOnlyToken: string read FReadOnlyToken write FReadOnlyToken;
    property AnonymousReadOnly: Boolean read FAnonymousReadOnly write FAnonymousReadOnly;
    property OnAccessLevel: TAccessLevelEvent read FOnAccessLevel write FOnAccessLevel;
    // [local change] see TAuthorizeFunc
    property OnAuthorize: TAuthorizeFunc read FOnAuthorize write FOnAuthorize;
    // [local change] see TDenyReasonFunc
    property OnDenyReason: TDenyReasonFunc read FOnDenyReason write FOnDenyReason;
    // [local change] bind to a SINGLE interface (settings.ini [Server] BindIP).
    // Empty = listen on all interfaces (the default; also the source of the
    // duplicate IPv4+IPv6 firewall prompt). Set e.g. to a LAN/VPN address.
    property BindIP: string read FBindIP write FBindIP;
    // [local change] direct download route (e.g. '/files'): GET requests to
    // this document, once past the SAME Bearer gate as the MCP endpoint, go
    // to OnFileRequest. Other methods on it answer 405. Empty = not served.
    property FilesRoute: string read FFilesRoute write FFilesRoute;
    property OnFileRequest: TRouteEvent read FOnFileRequest write FOnFileRequest;
    property ManagerRegistry: IMCPManagerRegistry read FManagerRegistry write FManagerRegistry;
    property CoreManager: IMCPCapabilityManager read FCoreManager write FCoreManager;
    property Settings: TMCPSettings read FSettings write FSettings;
  end;

implementation

uses
  MCPServer.Resource.Server,
  MCPServer.CoreManager,
  Lsp.Base64, // [local change] el valor de una cabecera Mcp-Name en Base64
  Lsp.Identidad, // [local change] per-session agent identity and the session registry
  Lsp.Texts, // [local change] the 404 texts of a dead session
  Lsp.Settings, // [local change] tokens, BindIP and the session timeout (settings.ini)
  Lsp.Progreso, // [local change 1.29.1] el latido de una llamada larga, por el stream (F8)
  Lsp.Tareas, // [local change 1.39] que llamadas pueden acabar en una tarea (M1)
  Winapi.Windows, // [local change 2026-10-25] WaitForSingleObject: the stop with a time limit
  MCPServer.Logger;

{ [local change 2026-09-28] LA puerta de la sesion muerta, para el POST y el
  GET: el GET no la tenia y contestaba 200 repitiendo la cabecera MUERTA
  (septima revision). El 404 es un error JSON-RPC con el id de la peticion,
  del compositor de todos (TMCPJsonRpcProcessor.ErrorParaElCuerpo): el
  cuerpo compuesto aqui llevaba id null siempre. True si ha contestado. }
function SesionMuertaContesta(const ASessionID, ARequestBody: string;
  AResponseInfo: TIdHTTPResponseInfo): Boolean;
var
  Estado: TSessionState;
  Motivo: string;
begin
  Result := False;
  if ASessionID = '' then
    Exit;
  Estado := SessionState(ASessionID);
  if Estado = ssAlive then
    Exit;
  if Estado = ssExpired then
    Motivo := MsgFmt(SR_SESSION_EXPIRED_FMT,
      [FormatFloat('0.##', SessionTimeoutMinutes, TFormatSettings.Invariant)])
  else if Estado = ssEvicted then
    Motivo := MsgFmt(SR_SESSION_EXPULSADA_FMT, [SESIONES_MAX])
  else
    Motivo := MsgText(SR_SESSION_UNKNOWN);
  AResponseInfo.ResponseNo := 404;
  AResponseInfo.ContentType := 'application/json';
  AResponseInfo.ContentText := TMCPJsonRpcProcessor.ErrorParaElCuerpo(ARequestBody,
    -32001, Motivo);
  TLogger.Info('Refused dead session id: ' + ASessionID);
  Result := True;
end;

{ [local change 2026-09-28] Una respuesta SIN cuerpo (el 202 de una
  notificacion, el 204, un POST SSE que no contesta nada): Indy rellena el
  vacio con su pagina HTML ("<HTML><BODY><B>202 Accepted...") cuando
  ContentLength es -1, y el 202 va sin cuerpo (MUST de la especificacion;
  septima revision). }
procedure SinCuerpo(AResponseInfo: TIdHTTPResponseInfo);
begin
  AResponseInfo.ContentText := '';
  AResponseInfo.ContentLength := 0;
end;

{ [local change 2026-09-27] El cuerpo de los dos 401: dice que mandar y
  donde vive el token (issue #4), compuesto como JSON de verdad (el texto
  iba pegado dentro de un literal) y con los textos del catalogo. }
function UnauthorizedBody: string;
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  try
    O.AddPair('error', MsgText(SR_SYS_UNAUTHORIZED));
    O.AddPair('hint', MsgText(SF_TOKEN_NEEDED));
    Result := O.ToJSON;
  finally
    O.Free;
  end;
end;

// [local change] Las cabeceras de una peticion moderna (V60 de la 1.25): la revision
// 2026-07-28 repite version, metodo y nombre fuera del cuerpo, para quien enruta sin
// leerlo, y manda negar lo que no coincide. '' si valen; si no, el motivo.
function CabecerasModernasDicen(RequestInfo: TIdHTTPRequestInfo;
  const APeticion: TPeticionModerna): string;
const
  CAB_VERSION = 'MCP-Protocol-Version';
  CAB_METODO = 'Mcp-Method';
  CAB_NOMBRE = 'Mcp-Name';
  B64_ABRE = '=?base64?';
  B64_CIERRA = '?=';
var
  Valor: string;
  Bytes: TArray<Byte>;
begin
  Valor := RequestInfo.RawHeaders.Values[CAB_VERSION];
  if Valor = '' then
    Exit(MsgFmt(SR_SYS_CABECERA_FALTA_FMT, [CAB_VERSION]));
  if Valor <> APeticion.Version then
    Exit(MsgFmt(SR_SYS_CABECERA_DISTINTA_FMT, [CAB_VERSION]));
  Valor := RequestInfo.RawHeaders.Values[CAB_METODO];
  if Valor = '' then
    Exit(MsgFmt(SR_SYS_CABECERA_FALTA_FMT, [CAB_METODO]));
  if Valor <> APeticion.Metodo then
    Exit(MsgFmt(SR_SYS_CABECERA_DISTINTA_FMT, [CAB_METODO]));
  Result := '';
  if ((APeticion.Metodo <> 'tools/call') and (APeticion.Metodo <> 'resources/read') and
      (APeticion.Metodo <> 'prompts/get')) or (APeticion.Nombre = '') then
    Exit;
  Valor := RequestInfo.RawHeaders.Values[CAB_NOMBRE];
  if Valor = '' then
    Exit(MsgFmt(SR_SYS_CABECERA_FALTA_FMT, [CAB_NOMBRE]));
  if Valor.StartsWith(B64_ABRE) and Valor.EndsWith(B64_CIERRA) then
  begin
    if Base64ToBytes(Copy(Valor, Length(B64_ABRE) + 1,
         Length(Valor) - Length(B64_ABRE) - Length(B64_CIERRA)), CAB_NOMBRE, Bytes) <> '' then
      Exit(MsgFmt(SR_SYS_CABECERA_DISTINTA_FMT, [CAB_NOMBRE]));
    Valor := TEncoding.UTF8.GetString(Bytes);
  end;
  if Valor <> APeticion.Nombre then
    Result := MsgFmt(SR_SYS_CABECERA_DISTINTA_FMT, [CAB_NOMBRE]);
end;

// [local change] Issued session ids. The upstream server echoes whatever
// Mcp-Session-Id a client sends and never checks it, so a client that
// persists its session across a SERVER RESTART keeps using a dead id and is
// never told (field report 2026-08-25: a garbage id was accepted). Auth is
// the Bearer token, so this was never a security hole - but the streamable
// HTTP contract says an unknown session must answer 404 so the client
// re-initializes. Since 1.0.17 the registry lives in ONE place - Lsp.Guard
// then, Lsp.Identidad since 1.18.0 - the SAME one that holds the session's
// identity (this unit kept a second ring of ids
// until then: two writers for one thing), and a session also EXPIRES there
// after SessionTimeoutMinutes idle.

// [local change] Bind the handshake's clientInfo.name to the session id the
// server just issued, so later calls on that session carry an identity the
// caller cannot re-forge per request (it would need this id, a secret).
procedure BindInitializeIdentity(const ARequestBody, ANewId: string);
var
  V, Root, Params, CInfo: TJSONValue;
  Nombre: string;
begin
  if (ANewId = '') then Exit;
  Nombre := '';
  V := nil;
  try
    try
      V := TJSONObject.ParseJSONValue(ARequestBody);
      if V is TJSONObject then
      begin
        Root := V;
        Params := (Root as TJSONObject).GetValue('params');
        if Params is TJSONObject then
        begin
          // el lector de todos: un name null o 5 daba la sesion "null" / "5",
          // compartida por todos los clientes asi (septima revision)
          CInfo := (Params as TJSONObject).GetValue('clientInfo');
          Nombre := CampoDeTexto(CInfo, 'name');
        end;
      end;
    except
      // a malformed handshake just means no identity; never fatal
    end;
  finally
    V.Free;
  end;
  // the session is registered with or without a name: a client that sends
  // no clientInfo still owns a live session, and only a registered one
  // survives the 404 gate below
  BindSessionIdentity(ANewId, Nombre);
end;

// [local change 2026-09-28] El anuncio de la sesion, UNA vez para los dos
// caminos (SSE y JSON). Estaba escrito dos veces y habian derivado: el JSON
// con 'as' (una respuesta en lote, que es un array, lanzaba EInvalidCast) y
// sin la cabecera de la sesion en curso cuando "sessionId" salia en otro
// sitio del cuerpo (sexta revision). La cabecera repite la sesion que vino;
// solo el result.sessionId de un initialize anuncia (y registra) una NUEVA,
// aunque en la cabecera viniera una caducada.
procedure AnunciaSesion(AResponseInfo: TIdHTTPResponseInfo;
  const ARequestBody, AResponse, ASessionID: string);
var
  Resp, Res, Sid: TJSONValue;
begin
  // ...si sigue VIVA: un initialize que falla con una cabecera muerta la
  // devolvia en la cabecera de un 200 (octava revision)
  if (ASessionID <> '') and (SessionState(ASessionID) = ssAlive) then
    AResponseInfo.CustomHeaders.Values['Mcp-Session-Id'] := ASessionID;
  if Pos('"sessionId"', AResponse) = 0 then
    Exit;
  Resp := nil;
  try
    try
      Resp := TJSONObject.ParseJSONValue(AResponse);
    except
      Exit; // una respuesta que no se deja leer no anuncia nada
    end;
    if not (Resp is TJSONObject) then
      Exit;
    Res := TJSONObject(Resp).GetValue('result');
    if not (Res is TJSONObject) then
      Exit;
    Sid := TJSONObject(Res).GetValue('sessionId');
    if (Sid is TJSONString) and (Sid.Value <> '') then
    begin
      AResponseInfo.CustomHeaders.Values['Mcp-Session-Id'] := Sid.Value;
      BindInitializeIdentity(ARequestBody, Sid.Value); // la registra tambien
    end;
  finally
    Resp.Free;
  end;
end;

const
  KEEP_ALIVE_TIMEOUT = 300;
  DEFAULT_MCP_PORT = 3000;

  // HTTP Status Codes
  HTTP_OK = 200;
  HTTP_ACCEPTED = 202;
  HTTP_NO_CONTENT = 204;
  HTTP_BAD_REQUEST = 400;
  HTTP_NOT_FOUND = 404;
  HTTP_METHOD_NOT_ALLOWED = 405;
  HTTP_NOT_ACCEPTABLE = 406;
  HTTP_FORBIDDEN = 403;

  // CORS Max Age (24 hours in seconds)
  CORS_MAX_AGE = 86400;

  // JSON-RPC 2.0 Error Codes
  JSONRPC_PARSE_ERROR = -32700;
  JSONRPC_INVALID_REQUEST = -32600;
  JSONRPC_METHOD_NOT_FOUND = -32601;
  JSONRPC_INVALID_PARAMS = -32602;
  JSONRPC_INTERNAL_ERROR = -32603;

  // SSE Message Format
  SSE_EVENT_PREFIX = 'event: ';
  SSE_DATA_PREFIX = 'data: ';
  SSE_ID_PREFIX = 'id: ';
  SSE_MESSAGE_TERMINATOR = #10#10;

// [local change] El estado HTTP de una respuesta moderna: los errores del protocolo
// no son un 200 (un -32602 de una tool, en cambio, sigue siendolo).
function EstadoHttpModerno(const APeticion: TPeticionModerna; const ARespuesta: string): Integer;
var
  V, E: TJSONValue;
  Codigo: Integer;
begin
  Result := HTTP_OK;
  // un resultado grande (una captura) no se vuelve a leer entero para nada
  if Pos('"error"', ARespuesta) = 0 then
    Exit;
  V := TJSONObject.ParseJSONValue(ARespuesta);
  try
    if not (V is TJSONObject) then
      Exit;
    E := TJSONObject(V).GetValue('error');
    if not (E is TJSONObject) or not TJSONObject(E).TryGetValue<Integer>('code', Codigo) then
      Exit;
    case Codigo of
      JSONRPC_METHOD_NOT_FOUND:
        Result := HTTP_NOT_FOUND;
      JSONRPC_HEADER_MISMATCH, JSONRPC_MISSING_CLIENT_CAPABILITY, JSONRPC_UNSUPPORTED_VERSION:
        Result := HTTP_BAD_REQUEST;
      JSONRPC_INVALID_PARAMS:
        if (APeticion.Version = '') or not APeticion.ConCapacidades then
          Result := HTTP_BAD_REQUEST;
    end;
  finally
    V.Free;
  end;
end;

{ TMCPIdHTTPServer }

constructor TMCPIdHTTPServer.Create(Owner: TComponent);
begin
  inherited Create(Owner);
  FPort := DEFAULT_MCP_PORT;
  FActive := False;
  FEventIDCounter := 0;
  FJsonRpcProcessor := nil;

  FHTTPServer := TIdHTTPServer.Create(Self);
  FHTTPServer.KeepAlive := True;
  FHTTPServer.OnCommandGet := HandleHTTPRequest;
  FHTTPServer.OnCommandOther := HandleHTTPRequest;
  FHTTPServer.OnQuerySSLPort := HandleQuerySSLPort;
  FHTTPServer.OnParseAuthentication := HandleParseAuthentication; // [local change]
  FSSLHandler := nil;
end;

destructor TMCPIdHTTPServer.Destroy;
begin
  if FActive then
    Stop;
  // [local change 2026-10-25] an abandoned Indy server is still inside its
  // own stop, in another thread: it is neither freed here nor by the owner
  if FAbandoned then
    RemoveComponent(FHTTPServer)
  else
    FHTTPServer.Free;
  if Assigned(FSSLHandler) then
    FSSLHandler.Free;
  FJsonRpcProcessor.Free;
  inherited;
end;

procedure TMCPIdHTTPServer.Start;
begin
  if FActive then
    Exit;

  if not Assigned(FManagerRegistry) then
    raise Exception.Create('Manager registry not assigned');

  FJsonRpcProcessor := TMCPJsonRpcProcessor.Create(FManagerRegistry);

  if Assigned(FSettings) then
  begin
    FPort := Word(FSettings.Port);

    // Configure SSL if enabled
    if FSettings.SSLEnabled then
      ConfigureSSL;
  end;

  FHTTPServer.DefaultPort := FPort;
  // [local change] one explicit binding when BindIP is set: avoids listening
  // on every interface (and the double IPv4+IPv6 firewall prompt).
  if FBindIP.Trim <> '' then
  begin
    FHTTPServer.Bindings.Clear;
    with FHTTPServer.Bindings.Add do
    begin
      IP := FBindIP.Trim;
      Port := FPort;
    end;
  end;
  // [local change] a port that cannot be bound says WHICH port, WHY (the
  // inner socket error Indy keeps) and what to do - the bare "Could not
  // bind socket." reached the operator of the tray (issue #5)
  try
    FHTTPServer.Active := True;
  except
    on E: EIdCouldNotBindSocket do
      raise EMCPPortTaken.Create(MsgFmt(SE_SYS_PORT_TAKEN_FMT,
        [FPort, IfThen(Assigned(E.InnerException), E.InnerException.Message,
          E.Message).Replace(#13#10, ' ').Replace(#10, ' ')]));
  end;
  FActive := True;

  TLogger.Info('MCP Server started on ' + FSettings.Protocol + '://' +
    IfThen(FBindIP.Trim <> '', FBindIP.Trim, FSettings.Host) + ':' + IntToStr(FPort));
end;

procedure TMCPIdHTTPServer.Stop;
const
  // [local change 2026-10-25] what Indy gets to close its connections: a
  // normal stop under full CPU took up to 1.7 s (measured)
  STOP_SECONDS = 3;
var
  Stopper: TThread;
begin
  if not FActive then
    Exit;

  // [local change 2026-10-25] TIdScheduler.TerminateAllYarns has no time
  // limit (Indy's own "TODO: Put terminate timeout check back"): a
  // connection that crossed the stop left a yarn nobody removes, with no
  // thread behind it, and Active := False spun for ever - measured with cdb
  // on a hung server (V58 of 1.23); as a service, a stop with a request in
  // flight stays in STOP_PENDING. The stop runs in a thread of its own; past
  // its time it is logged and left to the process exit, which ends that
  // thread (Indy's finalization waits for none of its threads).
  Stopper := TThread.CreateAnonymousThread(
    procedure
    begin
      FHTTPServer.Active := False;
    end);
  Stopper.FreeOnTerminate := False;
  Stopper.Start;
  if WaitForSingleObject(Stopper.Handle, STOP_SECONDS * 1000) = WAIT_OBJECT_0 then
    Stopper.Free
  else
  begin
    FAbandoned := True;
    TLogger.Warning(MsgFmt(SL_SYS_HTTP_PARADA_CON_PLAZO_FMT, [STOP_SECONDS]));
  end;
  FActive := False;
  TLogger.Info('MCP Server stopped');
end;

// [local change]
procedure TMCPIdHTTPServer.HandleParseAuthentication(AContext: TIdContext;
  const AAuthType, AAuthData: string; var VUsername, VPassword: string;
  var VHandled: Boolean);
begin
  if SameText(AAuthType, 'Bearer') then
  begin
    VUsername := '';
    VPassword := AAuthData;
    VHandled := True; // the real check happens in HandleHTTPRequest
  end;
end;

procedure TMCPIdHTTPServer.HandleHTTPRequest(Context: TIdContext;
  RequestInfo: TIdHTTPRequestInfo; ResponseInfo: TIdHTTPResponseInfo);
var
  RequestPath: string;
begin
  TServerStatusResource.ConnectionOpened;
  try
    TServerStatusResource.IncrementRequestCount;

    if not VerifyAndSetCORSHeaders(RequestInfo, ResponseInfo) then
      Exit; // CORS blocked the request

    // [local change] two-tier Bearer auth for remote exposure (OPTIONS
    // preflight is exempt: it carries no credentials by design).
    if RequestInfo.Command <> 'OPTIONS' then
    begin
      var Auth := RequestInfo.RawHeaders.Values['Authorization'];
      var ReadOnly := False;
      var Allowed := False;
      if Assigned(FOnAuthorize) then
      begin
        // [local change] host-side authorization (global + workspace tokens);
        // the host already scoped this worker thread inside the callback.
        Allowed := FOnAuthorize(Auth);
        if not Allowed and Assigned(FOnDenyReason) then
        begin
          var Motivo := FOnDenyReason(Auth);
          if Motivo <> '' then
          begin
            ResponseInfo.ResponseNo := 403;
            ResponseInfo.ResponseText := 'Forbidden';
            ResponseInfo.ContentType := 'application/json';
            var O := TJSONObject.Create;
            try
              O.AddPair('error', Motivo);
              ResponseInfo.ContentText := O.ToJSON;
            finally
              O.Free;
            end;
            Exit;
          end;
        end;
        if not Allowed then
        begin
          ResponseInfo.ResponseNo := 401;
          ResponseInfo.ResponseText := 'Unauthorized';
          ResponseInfo.ContentType := 'application/json';
          ResponseInfo.ContentText := UnauthorizedBody;
          Exit;
        end;
      end
      else
      begin
      if (FAuthToken = '') and (FReadOnlyToken = '') then
      begin
        // no tokens configured: open access (local trusted mode); with
        // AnonymousReadOnly the whole open server is read-only instead.
        Allowed := True;
        ReadOnly := FAnonymousReadOnly;
      end
      else if (FAuthToken <> '') and (BearerToken(Auth) = FAuthToken) then
        Allowed := True // full read-write
      else if (FReadOnlyToken <> '') and (BearerToken(Auth) = FReadOnlyToken) then
      begin
        Allowed := True;
        ReadOnly := True;
      end
      else if FAnonymousReadOnly and (Auth = '') then
      begin
        Allowed := True; // no credentials presented: read-only access
        ReadOnly := True;
      end;
      if not Allowed then
      begin
        ResponseInfo.ResponseNo := 401;
        ResponseInfo.ResponseText := 'Unauthorized';
        ResponseInfo.ContentType := 'application/json';
        ResponseInfo.ContentText := UnauthorizedBody;
        Exit;
      end;
      // Worker threads are reused: flag the access level on EVERY request.
      if Assigned(FOnAccessLevel) then
        FOnAccessLevel(ReadOnly);
      end;
    end;

    RequestPath := RequestInfo.Document;

    // [local change] direct download route: same Bearer gate (already passed
    // above), the host decides jail, existence and streaming.
    if (FFilesRoute <> '') and Assigned(FOnFileRequest) and
       SameText(RequestPath, FFilesRoute) then
    begin
      if RequestInfo.CommandType = hcGET then
        FOnFileRequest(RequestInfo, ResponseInfo)
      else
      begin
        ResponseInfo.ResponseNo := HTTP_METHOD_NOT_ALLOWED;
        ResponseInfo.ResponseText := 'Method Not Allowed';
      end;
      Exit;
    end;

    // Only handle requests to the configured MCP endpoint
    if (RequestPath <> FSettings.Endpoint) then
    begin
      ResponseInfo.ResponseNo := HTTP_NOT_FOUND;
      ResponseInfo.ResponseText := 'Not Found';
      Exit;
    end;
    
    if RequestInfo.Command = 'OPTIONS' then
      HandleOptionsRequest(ResponseInfo)
    else if RequestInfo.CommandType = hcGET then
      HandleGetRequest(RequestInfo, ResponseInfo)
    else if RequestInfo.CommandType = hcPOST then
      HandlePostRequest(Context, RequestInfo, ResponseInfo)
    else
    begin
      ResponseInfo.ResponseNo := HTTP_METHOD_NOT_ALLOWED;
      ResponseInfo.ResponseText := 'Method Not Allowed';
    end;
  finally
    TServerStatusResource.ConnectionClosed;
  end;
end;

function TMCPIdHTTPServer.VerifyAndSetCORSHeaders(RequestInfo: TIdHTTPRequestInfo;
  ResponseInfo: TIdHTTPResponseInfo): Boolean;
var
  AllowedOrigin: string;
  Origin: string;
begin
  Result := True;

  if not Assigned(FSettings) or not FSettings.CorsEnabled then
    Exit;

  Origin := RequestInfo.RawHeaders.Values['Origin'];
  AllowedOrigin := '*';

  if (FSettings.CorsAllowedOrigins <> '*') and (Origin <> '') then
  begin
    // [local change] por EL lector de las listas del operador (EntradasDeLista)
    // y SU pregunta (NombreEnLaLista, con el comodin): CommaText cortaba por
    // coma Y blanco, no por ';', y el comodin era solo '*' exacto y suelto, asi
    // que 'http://a;http://b' quedaba en UNA entrada y todo Origin recibia 403
    // (V162 de la 1.23.1, el sexto lector de una lista que V128 no alcanzo).
    if NombreEnLaLista(Origin, EntradasDeLista(FSettings.CorsAllowedOrigins, True)) then
      AllowedOrigin := Origin
    else
    begin
      Result := False;
      ResponseInfo.ResponseNo := HTTP_FORBIDDEN;
      ResponseInfo.ResponseText := 'Forbidden - Origin not allowed';
      TLogger.Info('CORS blocked origin: ' + Origin);
      Exit;
    end;
  end;

  ResponseInfo.CustomHeaders.Values['Access-Control-Allow-Origin'] := AllowedOrigin;
  ResponseInfo.CustomHeaders.Values['Access-Control-Allow-Methods'] := 'POST, GET, OPTIONS';
  ResponseInfo.CustomHeaders.Values['Access-Control-Allow-Headers'] :=
    'Accept, Content-Type, Last-Event-ID, Mcp-Protocol-Version, Mcp-Session-Id, Mcp-Method, Mcp-Name';
  ResponseInfo.CustomHeaders.Values['Access-Control-Expose-Headers'] := 'Mcp-Session-Id';
  ResponseInfo.CustomHeaders.Values['Access-Control-Max-Age'] := CORS_MAX_AGE.ToString;
end;

procedure TMCPIdHTTPServer.HandleOptionsRequest(ResponseInfo: TIdHTTPResponseInfo);
begin
  ResponseInfo.ResponseNo := HTTP_OK;
  ResponseInfo.ResponseText := 'OK';
end;

procedure TMCPIdHTTPServer.HandleGetRequest(RequestInfo: TIdHTTPRequestInfo;
  ResponseInfo: TIdHTTPResponseInfo);
var
  AcceptHeader: string;
begin
  AcceptHeader := RequestInfo.RawHeaders.Values['Accept'];

  // la misma puerta que el POST: una sesion muerta es 404, no un flujo...
  // ni la ficha del endpoint (el GET sin event-stream no la tenia; octava)
  if SesionMuertaContesta(RequestInfo.RawHeaders.Values['Mcp-Session-Id'], '',
       ResponseInfo) then
    Exit;

  if AcceptsSSE(AcceptHeader) then
  begin
    // [local change] 405, not an empty stream that closes at once: the spec
    // (2025-03-26, "Listening for Messages from the Server") lets a server
    // that offers no stream on GET answer 405 Method Not Allowed, and the
    // Python SDK, given a 200 that closed, reopened it every second (5.1 de
    // la 1.18.0). Lo que el servidor tenga que decir va en la respuesta del
    // POST.
    TLogger.Debug('Received GET request for an SSE stream - 405, none is offered');
    ResponseInfo.ResponseNo := HTTP_METHOD_NOT_ALLOWED;
    ResponseInfo.ResponseText := 'Method Not Allowed';
    ResponseInfo.CustomHeaders.Values['Allow'] := 'GET, POST, OPTIONS';
    ResponseInfo.ContentType := 'text/plain';
    ResponseInfo.CharSet := 'utf-8';
    ResponseInfo.ContentText := 'Method Not Allowed: no SSE stream is offered on GET.';
  end
  else
  begin
    TLogger.Info('Received GET request - returning endpoint info');

    ResponseInfo.ContentType := 'application/json';
    ResponseInfo.CustomHeaders.Values['Cache-Control'] := 'no-cache';
    ResponseInfo.CustomHeaders.Values['Connection'] := 'keep-alive';

    ResponseInfo.ContentText := '{"url": "' + FSettings.Protocol + '://' + FSettings.Host + ':' + IntToStr(FPort) +
                    FSettings.Endpoint + '", "transport": "' + FSettings.Protocol + '"}';

    ResponseInfo.ResponseNo := HTTP_OK;
  end;
end;

procedure TMCPIdHTTPServer.HandlePostRequest(Context: TIdContext; RequestInfo: TIdHTTPRequestInfo;
  ResponseInfo: TIdHTTPResponseInfo);
var
  AcceptHeader: string;
  JSONRequest: TJSONValue;
  RequestBody: string;
  SessionID: string;
  Moderna: TPeticionModerna;
  SinSesion: Boolean;
begin
  RequestBody := '';
  if Assigned(RequestInfo.PostStream) and (RequestInfo.PostStream.Size > 0) then
  begin
    RequestInfo.PostStream.Position := 0;
    RequestBody := ReadStringFromStream(RequestInfo.PostStream, -1, IndyTextEncoding_UTF8);
  end;

  // [local change] secrets in arguments (PAServer password) never reach the log
  TLogger.Info('Request: ' + MaskSecretValues(RequestBody));

  SessionID := RequestInfo.RawHeaders.Values['Mcp-Session-Id'];
  if SessionID <> '' then
    TLogger.Info('Session ID from header: ' + SessionID);
  // [local change] la revision 2026-07-28 no tiene sesiones: una peticion suya (por su
  // _meta, o por su cabecera aunque el _meta falte, y entonces se le dice) no pasa
  // por esta puerta, y la cabecera de una sesion se ignora. Un initialize elige la era
  // de la sesion, venga como venga.
  Moderna := TMCPJsonRpcProcessor.LeeModernaDeTexto(RequestBody);
  SinSesion := (Moderna.Metodo <> 'initialize') and (Moderna.Es or
    (RequestInfo.RawHeaders.Values['MCP-Protocol-Version'] = MCP_PROTOCOLO_MODERNO));
  // [local change] an id this process never issued is a DEAD session (most
  // often: the client persisted it and the server was restarted), and so is
  // one that sat idle longer than SessionTimeoutMinutes. Say so with 404,
  // the answer the streamable-HTTP contract defines, so the client
  // re-initializes instead of working against a ghost. An initialize
  // request carrying a stale id is welcome: it is the fix.
  // (por su "method", no por la palabra en el cuerpo: arguments:{"command":"initialize"}
  // pasaba la puerta con una sesion muerta; quinta revision)
  if not SinSesion and (Moderna.Metodo <> 'initialize') and
     SesionMuertaContesta(SessionID, RequestBody, ResponseInfo) then
    Exit;

  AcceptHeader := RequestInfo.RawHeaders.Values['Accept'];

  JSONRequest := nil;
  try
    JSONRequest := TJSONObject.ParseJSONValue(RequestBody);

    // [local change 2026-09-28] la regla del procesador, la de stdio: eran
    // dos (octava revision)
    if TMCPJsonRpcProcessor.NoSeContesta(JSONRequest) then
    begin
      // [local change 1.29.1, A22] el cancelled de un cliente que dejo de
      // esperar (Hermes, medido: lo manda al cortar y no cuelga): la llamada
      // en vuelo que casa deja su respuesta en el buzon (Lsp.Progreso). La
      // sesion, la misma con la que el procesador la apunto ('' sin sesion)
      AtiendeCancelaciones(JSONRequest, IfThen(SinSesion, '', SessionID));
      TLogger.Info('Request contains only notifications/responses, returning 202 Accepted');
      ResponseInfo.ResponseNo := HTTP_ACCEPTED;
      if not SinSesion then
        AnunciaSesion(ResponseInfo, '', '', SessionID);
      SinCuerpo(ResponseInfo);
      Exit;
    end;

    if SinSesion then
    begin
      HandlePostRequestModerno(Context, RequestInfo, ResponseInfo, RequestBody, Moderna);
      Exit;
    end;

    // [local change] whoever this session belongs to is who these tools run
    // as. Cleared afterwards because Indy reuses the thread for the next
    // client.
    SetThreadIdentityBySession(SessionID);
    try
      if AcceptsSSE(AcceptHeader) then
        HandlePostRequestSSE(Context, RequestInfo, ResponseInfo, RequestBody, SessionID)
      else
        HandlePostRequestJSON(RequestInfo, ResponseInfo, RequestBody, SessionID);
    finally
      ClearThreadIdentity;
    end;

  finally
    JSONRequest.Free;
  end;
end;

procedure TMCPIdHTTPServer.ConfigureSSL;
begin
  // Check if certificate files exist
  if not TFile.Exists(FSettings.SSLCertFile) then
  begin
    TLogger.Error('SSL Certificate file not found: ' + FSettings.SSLCertFile);
    raise Exception.Create('SSL Certificate file not found: ' + FSettings.SSLCertFile);
  end;
  
  if not TFile.Exists(FSettings.SSLKeyFile) then
  begin
    TLogger.Error('SSL Key file not found: ' + FSettings.SSLKeyFile);
    raise Exception.Create('SSL Key file not found: ' + FSettings.SSLKeyFile);
  end;
  
  // Create and configure SSL handler
  {$IFDEF USE_TAURUS_TLS}
  // TaurusTLS with OpenSSL 3.x support
  FSSLHandler := TTaurusTLSServerIOHandler.Create(Self);
  FSSLHandler.DefaultCert.PublicKey := FSettings.SSLCertFile;
  FSSLHandler.DefaultCert.PrivateKey := FSettings.SSLKeyFile;
  {$ELSE}
  // Standard Indy SSL with OpenSSL 1.0.2
  FSSLHandler := TIdServerIOHandlerSSLOpenSSL.Create(Self);
  FSSLHandler.SSLOptions.CertFile := FSettings.SSLCertFile;
  FSSLHandler.SSLOptions.KeyFile := FSettings.SSLKeyFile;
  
  if (FSettings.SSLRootCertFile <> '') and TFile.Exists(FSettings.SSLRootCertFile) then
    FSSLHandler.SSLOptions.RootCertFile := FSettings.SSLRootCertFile;
  
  // Configure SSL options
  FSSLHandler.SSLOptions.Method := sslvTLSv1_2;
  FSSLHandler.SSLOptions.SSLVersions := [sslvTLSv1, sslvTLSv1_1, sslvTLSv1_2];
  FSSLHandler.SSLOptions.Mode := sslmServer;
  {$ENDIF}
  
  // Assign handler to HTTP server
  FHTTPServer.IOHandler := FSSLHandler;
  
  TLogger.Info('SSL configured successfully');
  TLogger.Info('Certificate: ' + FSettings.SSLCertFile);
  TLogger.Info('Private Key: ' + FSettings.SSLKeyFile);
  if FSettings.SSLRootCertFile <> '' then
    TLogger.Info('Root Certificate: ' + FSettings.SSLRootCertFile);
end;

procedure TMCPIdHTTPServer.HandleQuerySSLPort(APort: Word; var VUseSSL: Boolean);
begin
  // Enable SSL for our configured port when SSL is enabled
  VUseSSL := FSettings.SSLEnabled and (APort = FPort);
end;

function TMCPIdHTTPServer.GetNextEventID: string;
begin
  // [local change 1.29.1] atomico: lo piden a la vez los hilos de Indy y los
  // de los latidos
  Result := IntToStr(AtomicIncrement(FEventIDCounter));
end;

function TMCPIdHTTPServer.EventoSse(const AJson: string): string;
begin
  Result := SSE_ID_PREFIX + GetNextEventID + #10 + SSE_EVENT_PREFIX + 'message' + #10 +
    SSE_DATA_PREFIX + AJson + SSE_MESSAGE_TERMINATOR;
end;

function TMCPIdHTTPServer.AcceptsSSE(const AcceptHeader: string): Boolean;
begin
  Result := Pos('text/event-stream', AcceptHeader) > 0;
end;

type
  { [local change 1.29.1, F8] La respuesta de un POST que se abre como stream
    cuando hay algo que mandar antes de ella (el latido de Lsp.Progreso): el
    primer evento escribe las cabeceras (text/event-stream, el cuerpo en trozos
    chunked: su largo no se sabe hasta que la tool acaba), cada mensaje va como
    un evento y Termina manda la respuesta como el ultimo y cierra el cuerpo.
    Contesta (1.39, M1) hace las dos cosas antes de que la tool acabe, desde el
    hilo del latido: la conexion ya no sirve para otra peticion mientras el suyo
    trabaja, y por eso su cabecera dice Connection: close (ASeCierra).
    Sin ningun latido no se abre y la respuesta sale como siempre. Escribe el
    hilo del latido mientras el de la peticion espera a la tool; Termina, el de
    la peticion, cuando el latido ya acabo. Indy, al volver el manejador, no
    anade nada: las cabeceras ya estan escritas y no queda ContentText. }
  TStreamSse = class
  private
    FContext: TIdContext;
    FResponseInfo: TIdHTTPResponseInfo;
    FServidor: TMCPIdHTTPServer;
    FAntesDeAbrir: TProc;
    FAbierto: Boolean;
    FSeCierra: Boolean;
    // ya se contesto (Contesta): lo que traiga la tool es de su tarea
    FContestado: Boolean;
    // un latido no se pudo escribir: el cliente se fue y el procesador ya
    // dejo la respuesta en su buzon (A22)
    FPerdido: Boolean;
    procedure Trozo(const ATexto: string);
  public
    constructor Create(AContext: TIdContext; AResponseInfo: TIdHTTPResponseInfo;
      AServidor: TMCPIdHTTPServer; const AAntesDeAbrir: TProc; ASeCierra: Boolean = False);
    function Evento(const AJson: string): Boolean;
    function Contesta(const AJson: string): Boolean;
    { False = la respuesta no se pudo escribir y nadie la ha dejado aun en el
      buzon (si un latido ya fallo, la dejo el procesador: True) }
    function Termina(const AJson: string): Boolean;
    property Abierto: Boolean read FAbierto;
    property Contestado: Boolean read FContestado;
  end;

constructor TStreamSse.Create(AContext: TIdContext; AResponseInfo: TIdHTTPResponseInfo;
  AServidor: TMCPIdHTTPServer; const AAntesDeAbrir: TProc; ASeCierra: Boolean = False);
begin
  inherited Create;
  FSeCierra := ASeCierra;
  FContext := AContext;
  FResponseInfo := AResponseInfo;
  FServidor := AServidor;
  FAntesDeAbrir := AAntesDeAbrir;
end;

{ Un trozo chunked: su largo en hexadecimal, CRLF, sus bytes UTF-8, CRLF. }
procedure TStreamSse.Trozo(const ATexto: string);
var
  B: TIdBytes;
begin
  B := IndyTextEncoding_UTF8.GetBytes(ATexto);
  FContext.Connection.IOHandler.Write(IntToHex(Length(B), 1) + #13#10);
  FContext.Connection.IOHandler.Write(B);
  FContext.Connection.IOHandler.Write(#13#10);
end;

function TStreamSse.Evento(const AJson: string): Boolean;
begin
  try
    if not FAbierto then
    begin
      // antes de escribir: si las cabeceras fallan a medias, la respuesta
      // tampoco va por el camino de siempre (Indy ya las da por escritas)
      FAbierto := True;
      FResponseInfo.ResponseNo := HTTP_OK;
      FResponseInfo.ContentType := 'text/event-stream';
      FResponseInfo.CharSet := 'utf-8';
      FResponseInfo.CustomHeaders.Values['Cache-Control'] := 'no-cache';
      FResponseInfo.CustomHeaders.Values['X-Accel-Buffering'] := 'no';
      FResponseInfo.TransferEncoding := 'chunked';
      if FSeCierra then
        FResponseInfo.CloseConnection := True;
      if Assigned(FAntesDeAbrir) then
        FAntesDeAbrir();
      FResponseInfo.WriteHeader;
    end;
    Trozo(FServidor.EventoSse(AJson));
    Result := True;
  except
    on E: Exception do
    begin
      TLogger.Info('SSE stream lost: ' + E.Message);
      FPerdido := True;
      Result := False;
    end;
  end;
end;

function TStreamSse.Contesta(const AJson: string): Boolean;
begin
  Result := Evento(AJson) and Termina('');
  FContestado := Result;
  if not Result then
    FPerdido := True;
end;

function TStreamSse.Termina(const AJson: string): Boolean;
begin
  Result := True;
  FResponseInfo.ContentText := '';
  if FPerdido or FContestado then
    Exit;
  try
    if AJson <> '' then
      Trozo(FServidor.EventoSse(AJson));
    // el trozo vacio: el fin del cuerpo
    FContext.Connection.IOHandler.Write('0'#13#10#13#10);
  except
    on E: Exception do
    begin
      TLogger.Info('SSE stream lost before its answer: ' + E.Message);
      Result := False;
    end;
  end;
end;

{ [local change] Una peticion de la revision 2026-07-28: quien es lo dice ella, nada se
  recuerda ni se anuncia, y la respuesta es un JSON (un cliente los acepta los dos, y
  sin flujo que reanudar el SSE de una sola respuesta no aporta nada). Salvo que haya
  algo que mandar antes de ella (1.29.1, F8): a quien acepta text/event-stream, el
  latido de una llamada larga abre el stream (TStreamSse) y la respuesta va al final. }
procedure TMCPIdHTTPServer.HandlePostRequestModerno(Context: TIdContext; RequestInfo: TIdHTTPRequestInfo;
  ResponseInfo: TIdHTTPResponseInfo; const RequestBody: string; const APeticion: TPeticionModerna);
var
  Cuerpo, Fallo, Buzon: string;
  Stream: TStreamSse;
begin
  // el Accept, al log: si el cliente puede recibir el latido (medido el 9-nov-2026:
  // el log no lo decia y no se sabia que mandan Claude Code y opencode)
  TLogger.Info('Handling POST request without a session (protocol ' + MCP_PROTOCOLO_MODERNO +
    ', Accept: ' + RequestInfo.RawHeaders.Values['Accept'] + ')');
  Stream := nil;
  try
    Fallo := CabecerasModernasDicen(RequestInfo, APeticion);
    if Fallo <> '' then
      Cuerpo := TMCPJsonRpcProcessor.ErrorParaElCuerpo(RequestBody, JSONRPC_HEADER_MISMATCH, Fallo)
    else
    begin
      if AcceptsSSE(RequestInfo.RawHeaders.Values['Accept']) then
      begin
        Stream := TStreamSse.Create(Context, ResponseInfo, Self, nil,
          APeticion.ConTareas and LaLlamadaPuedeSerTarea(APeticion.Nombre));
        var S := Stream;
        PonSumideroDelHilo(
          function(const AMensaje: string): Boolean
          begin
            Result := S.Evento(AMensaje);
          end,
          function(const AMensaje: string): Boolean
          begin
            Result := S.Contesta(AMensaje);
          end);
      end;
      SetThreadIdentityByRequest(APeticion.Cliente);
      try
        Cuerpo := FJsonRpcProcessor.ProcessRequest(RequestBody, '');
        // el buzon de ESTE agente, mientras la llamada tiene su identidad: si
        // la respuesta no se puede escribir, va alli (A22)
        if Assigned(Stream) then
          Buzon := BuzonDeEstaLlamada;
      finally
        QuitaSumideroDelHilo;
        ClearThreadIdentity;
      end;
    end;
    if Assigned(Stream) and Stream.Abierto then
    begin
      if not Stream.Termina(Cuerpo) then
        DejaLaRespuestaEnElBuzon(Buzon, APeticion.Nombre, Cuerpo);
      if Stream.Contestado then
        TLogger.Info('Response (kept for its task): ' + Cuerpo)
      else
        TLogger.Info('Response (the last event of its stream): ' + Cuerpo);
      Exit;
    end;
    ResponseInfo.ContentType := 'application/json';
    ResponseInfo.CustomHeaders.Values['Connection'] := 'keep-alive';
    ResponseInfo.ContentStream := TStringStream.Create(Cuerpo, TEncoding.UTF8);
    ResponseInfo.FreeContentStream := True;
    ResponseInfo.ResponseNo := EstadoHttpModerno(APeticion, Cuerpo);
    TLogger.Info('Response: ' + Cuerpo);
  finally
    Stream.Free;
  end;
end;

procedure TMCPIdHTTPServer.HandlePostRequestSSE(Context: TIdContext; RequestInfo: TIdHTTPRequestInfo;
  ResponseInfo: TIdHTTPResponseInfo; const RequestBody: string; const SessionID: string);
var
  JSONResponse: string;
  Stream: TStreamSse;
begin
  TLogger.Info('Handling POST request with SSE stream');

  ResponseInfo.ContentType := 'text/event-stream';
  ResponseInfo.CharSet := 'utf-8';
  ResponseInfo.CustomHeaders.Values['Cache-Control'] := 'no-cache';
  ResponseInfo.CustomHeaders.Values['Connection'] := 'keep-alive';
  ResponseInfo.CustomHeaders.Values['X-Accel-Buffering'] := 'no';

  // [local change 1.29.1, F8] el latido de una llamada larga abre el stream antes
  // de la respuesta (TStreamSse), con la cabecera de la sesion en curso
  Stream := TStreamSse.Create(Context, ResponseInfo, Self,
    procedure
    begin
      AnunciaSesion(ResponseInfo, RequestBody, '', SessionID);
    end);
  try
    PonSumideroDelHilo(
      function(const AMensaje: string): Boolean
      begin
        Result := Stream.Evento(AMensaje);
      end);
    try
      JSONResponse := FJsonRpcProcessor.ProcessRequest(RequestBody, SessionID);
    finally
      QuitaSumideroDelHilo;
    end;
    if Stream.Abierto then
    begin
      // la identidad de la sesion sigue puesta (la quita HandlePostRequest)
      if not Stream.Termina(JSONResponse) then
        DejaLaRespuestaEnElBuzon(BuzonDeEstaLlamada,
          TMCPJsonRpcProcessor.LeeModernaDeTexto(RequestBody).Nombre, JSONResponse);
      TLogger.Info('Response (the last event of its stream): ' + JSONResponse);
      Exit;
    end;
  finally
    Stream.Free;
  end;

  // [local change] initialize over SSE must ALSO announce the session in the
  // Mcp-Session-Id header: a client strict with the streamable-HTTP spec never
  // reads result.sessionId (field 2026-08-23). Lo hace AnunciaSesion, el mismo
  // para los dos caminos.
  AnunciaSesion(ResponseInfo, RequestBody, JSONResponse, SessionID);

  if JSONResponse <> '' then
  begin
    ResponseInfo.ContentText := EventoSse(JSONResponse);
    TLogger.Info('SSE response prepared');
  end
  else
    SinCuerpo(ResponseInfo);

  ResponseInfo.ResponseNo := HTTP_OK;
end;

procedure TMCPIdHTTPServer.HandlePostRequestJSON(RequestInfo: TIdHTTPRequestInfo;
  ResponseInfo: TIdHTTPResponseInfo; const RequestBody: string; const SessionID: string);
var
  ResponseBody: string;
begin
  TLogger.Info('Handling POST request with JSON response');

  ResponseBody := FJsonRpcProcessor.ProcessRequest(RequestBody, SessionID);

  if ResponseBody = '' then
  begin
    ResponseInfo.ResponseNo := HTTP_NO_CONTENT;
    SinCuerpo(ResponseInfo);
    Exit;
  end;

  ResponseInfo.ContentType := 'application/json';
  ResponseInfo.CustomHeaders.Values['Connection'] := 'keep-alive';

  // [local change] la sesion se anuncia con el mismo helper que el camino SSE
  AnunciaSesion(ResponseInfo, RequestBody, ResponseBody, SessionID);

  ResponseInfo.ContentStream := TStringStream.Create(ResponseBody, TEncoding.UTF8);
  ResponseInfo.FreeContentStream := True;
  ResponseInfo.ResponseNo := HTTP_OK;

  TLogger.Info('Response: ' + ResponseBody);
end;



end.