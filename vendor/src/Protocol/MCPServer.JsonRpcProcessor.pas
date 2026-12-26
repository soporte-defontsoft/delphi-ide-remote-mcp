unit MCPServer.JsonRpcProcessor;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Rtti,
  MCPServer.Types,
  MCPServer.Logger;

type
  { [local change] Lo que una peticion dice de si misma en el protocolo sin
    handshake (V60 de la 1.25). Es: se sirve sin estado. Un initialize elige la
    era de la sesion, y una version anterior en _meta es de esa era tambien;
    server/discover solo existe en esta, traiga lo que traiga. ConTareas: ofrece
    las tareas en ESTA peticion (Lsp.Tareas, M1 de la 1.39). }
  TPeticionModerna = record
    Es, ConCapacidades, ConTareas: Boolean;
    Version, Cliente, Metodo, Nombre: string;
  end;

  TMCPJsonRpcProcessor = class
  private
    FManagerRegistry: IMCPManagerRegistry;
    class function ExtractRequestID(JSONRequest: TJSONObject): TValue;
    class function CreateJSONResponse(const RequestID: TValue): TJSONObject;
    class procedure AddRequestIDToResponse(Response: TJSONObject; const RequestID: TValue);
    class function ExecuteMethodCall(ManagerRegistry: IMCPManagerRegistry; const MethodName: string; Params: TJSONObject): TValue;
    class function CreateErrorResponse(const RequestID: TValue; ErrorCode: Integer; const ErrorMessage: string;
      AData: TJSONObject = nil): string;
    class procedure AnotaModerno(AResultado: TJSONObject; const AMetodo: string; const ATipo: string = 'complete');
    class function IdValido(IdValue: TJSONValue): Boolean;
  public
    constructor Create(ManagerRegistry: IMCPManagerRegistry);
    function ProcessRequest(const RequestBody: string; const SessionID: string): string;
    { [local change 2026-09-28] EL error JSON-RPC de una peticion en crudo,
      con SU id (null si no se lee): el 404 de una sesion muerta y el de
      stdio lo componian a mano, con id null siempre (septima revision). }
    class function ErrorParaElCuerpo(const ARequestBody: string; ACodigo: Integer;
      const AMensaje: string): string;
    { [local change 2026-09-28] UNA regla para "esto no se contesta": una
      notificacion (method sin id) o una respuesta del cliente (result o
      error sin method), sueltas o en un lote no vacio de ellas. La usan
      ProcessRequest (stdio calla) y el HTTP (su 202): eran dos, y una
      respuesta del cliente oia 202 por HTTP y SYS-032 por stdio; un
      objeto vacio no oia nada y un lote vacio un 202 (octava revision). }
    class function NoSeContesta(AValor: TJSONValue): Boolean;
    { [local change] UN lector del _meta moderno, el de los dos transportes. }
    class function LeeModerna(AValor: TJSONValue): TPeticionModerna;
    class function LeeModernaDeTexto(const ACuerpo: string): TPeticionModerna;
  end;

const
  JSONRPC_PARSE_ERROR = -32700;
  JSONRPC_INVALID_REQUEST = -32600;
  JSONRPC_METHOD_NOT_FOUND = -32601;
  JSONRPC_INVALID_PARAMS = -32602;
  JSONRPC_INTERNAL_ERROR = -32603;
  JSONRPC_RESOURCE_NOT_FOUND = -32002; // [local change] el de MCP
  // [local change] los que la revision 2026-07-28 reserva con su significado
  JSONRPC_HEADER_MISMATCH = -32020;
  JSONRPC_MISSING_CLIENT_CAPABILITY = -32021;
  JSONRPC_UNSUPPORTED_VERSION = -32022;

type
  { [local change 2026-09-27] Un metodo que no existe: su CLASE decide el
    codigo JSON-RPC (-32601), no su texto. }
  EMetodoNoExiste = class(Exception);
  { [local change 2026-09-28] Un recurso que no existe: -32002, el codigo
    de MCP (salia -32602; octava revision). Es un fallo del llamador. }
  ERecursoNoExiste = class(EArgumentException);

implementation

uses
  MCPServer.CoreManager, // [local change] el serverInfo de cada resultado moderno
  Lsp.Texts, // [local change 2026-09-27] los textos, del catalogo
  Lsp.Settings, // [local change 1.39] CurrentWorkspaceName: de quien es la tarea
  Lsp.Tareas, // [local change 1.39] la tarea de un tools/call que se alarga (M1)
  Lsp.Progreso; // [local change 1.29.1] el latido de un tools/call largo (F8)

{ [local change 1.29.1] El progressToken de un tools/call (su _meta), como JSON
  tal cual (un numero o un texto entre comillas); '' si no lo pidio. }
function TokenDeProgreso(AParams: TJSONObject): string;
var
  Meta, Token: TJSONValue;
begin
  Result := '';
  Meta := AParams.GetValue('_meta');
  if not (Meta is TJSONObject) then
    Exit;
  Token := TJSONObject(Meta).GetValue('progressToken');
  if (Token is TJSONString) or (Token is TJSONNumber) then
    Result := Token.ToJSON;
end;

{ TMCPJsonRpcProcessor }

constructor TMCPJsonRpcProcessor.Create(ManagerRegistry: IMCPManagerRegistry);
begin
  inherited Create;
  FManagerRegistry := ManagerRegistry;
end;

class function TMCPJsonRpcProcessor.ExtractRequestID(JSONRequest: TJSONObject): TValue;
var
  IdValue: TJSONValue;
begin
  // JSONRequest is nil when the request body failed to parse; there is no id
  // to extract. Without this guard the nil dereference surfaces as
  // "Access violation ... Read of address 0000000000000010" for any
  // syntactically invalid request.
  if not Assigned(JSONRequest) then
  begin
    Result := TValue.Empty;
    Exit;
  end;

  IdValue := JSONRequest.GetValue('id');
  if not Assigned(IdValue) then
  begin
    Result := TValue.Empty;
    Exit;
  end;

  // [local change 2026-09-28] un numero que no es entero (1.5, 1e30) no se
  // convierte: AsInt64 lanzaba, y el manejador lo volvia a llamar
  var N: Int64;
  if (IdValue is TJSONNumber) and TryStrToInt64(IdValue.Value, N) then
    Result := TValue.From<Int64>(N)
  else if IdValue is TJSONString then
    Result := TValue.From<string>((IdValue as TJSONString).Value)
  else
    Result := TValue.Empty;
end;

class function TMCPJsonRpcProcessor.IdValido(IdValue: TJSONValue): Boolean;
var
  N: Int64;
begin
  Result := (IdValue is TJSONString) or
    ((IdValue is TJSONNumber) and TryStrToInt64(IdValue.Value, N));
end;

class function TMCPJsonRpcProcessor.ErrorParaElCuerpo(const ARequestBody: string;
  ACodigo: Integer; const AMensaje: string): string;
var
  V: TJSONValue;
  Id: TValue;
begin
  Id := TValue.Empty;
  V := nil;
  try
    try
      V := TJSONObject.ParseJSONValue(ARequestBody);
      if V is TJSONObject then
        Id := ExtractRequestID(TJSONObject(V));
    except
      Id := TValue.Empty; // un cuerpo que no se lee: id null
    end;
  finally
    V.Free;
  end;
  Result := CreateErrorResponse(Id, ACodigo, AMensaje);
end;

class function TMCPJsonRpcProcessor.NoSeContesta(AValor: TJSONValue): Boolean;
var
  O: TJSONObject;
  I: Integer;
begin
  if AValor is TJSONObject then
  begin
    O := TJSONObject(AValor);
    // [local change 2026-09-28] una notificacion es un method de TEXTO sin
    // id: {"method":5} sin id no es una notificacion sino una peticion mal
    // formada, y se contesta (-32600 con id null); se callaba (202)
    if O.GetValue('method') <> nil then
      Exit((O.GetValue('id') = nil) and (O.GetValue('method') is TJSONString));
    Exit((O.GetValue('result') <> nil) or (O.GetValue('error') <> nil));
  end;
  // un lote (el protocolo 2025-03-26 los tenia): solo si todo lo que
  // trae son objetos que no se contestan; el vacio es -32600
  Result := (AValor is TJSONArray) and (TJSONArray(AValor).Count > 0);
  if Result then
    for I := 0 to TJSONArray(AValor).Count - 1 do
      if not (TJSONArray(AValor).Items[I] is TJSONObject) or
         not NoSeContesta(TJSONArray(AValor).Items[I]) then
        Exit(False);
end;

class function TMCPJsonRpcProcessor.LeeModerna(AValor: TJSONValue): TPeticionModerna;
const
  // las versiones del handshake: las que trae una peticion de la sesion
  ERA_DEL_HANDSHAKE: array[0..3] of string = ('2024-11-05', '2025-03-26', '2025-06-18', '2025-11-25');
var
  Params, Meta: TJSONValue;
begin
  Result := Default(TPeticionModerna);
  if not (AValor is TJSONObject) then
    Exit;
  Result.Metodo := CampoDeTexto(AValor, 'method');
  if Result.Metodo = 'initialize' then
    Exit;
  Params := TJSONObject(AValor).GetValue('params');
  if Params is TJSONObject then
  begin
    Result.Nombre := CampoDeTexto(Params, 'name');
    if Result.Nombre = '' then
      Result.Nombre := CampoDeTexto(Params, 'uri');
    Meta := TJSONObject(Params).GetValue('_meta');
    if Meta is TJSONObject then
    begin
      Result.Version := CampoDeTexto(Meta, META_MCP_VERSION);
      var Capacidades := TJSONObject(Meta).GetValue(META_MCP_CAPACIDADES);
      Result.ConCapacidades := Capacidades is TJSONObject;
      if Result.ConCapacidades then
      begin
        var Extensiones := TJSONObject(Capacidades).GetValue('extensions');
        Result.ConTareas := (Extensiones is TJSONObject) and
          (TJSONObject(Extensiones).GetValue(EXTENSION_DE_TAREAS) is TJSONObject);
      end;
      Result.Cliente := CampoDeTexto(TJSONObject(Meta).GetValue(META_MCP_CLIENTE), 'name');
    end;
  end;
  Result.Es := (Result.Metodo = 'server/discover') or (Result.Version <> '');
  for var V in ERA_DEL_HANDSHAKE do
    if (Result.Version = V) and (Result.Metodo <> 'server/discover') then
      Result.Es := False;
  // las tareas son de esta era: una sesion que las nombre oye lo de siempre
  Result.ConTareas := Result.ConTareas and Result.Es;
end;

class function TMCPJsonRpcProcessor.LeeModernaDeTexto(const ACuerpo: string): TPeticionModerna;
var
  V: TJSONValue;
begin
  V := nil;
  try
    try
      V := TJSONObject.ParseJSONValue(ACuerpo);
    except
      V := nil; // lo que no se lee lo contesta ProcessRequest
    end;
    Result := LeeModerna(V);
  finally
    V.Free;
  end;
end;

{ [local change] Lo que la revision pide en cada resultado: resultType, el
  serverInfo y, en los que se pueden guardar, cuanto y para quien. private: lo que
  se ve depende del token. Cinco minutos en las listas: no cambian con el servidor
  en marcha y un despliegue se nota solo; lo que lee resources/read, siempre al dia. }
class procedure TMCPJsonRpcProcessor.AnotaModerno(AResultado: TJSONObject; const AMetodo: string; const ATipo: string = 'complete');
const
  LISTAS_TTL_MS = 300000;
var
  Meta: TJSONValue;
begin
  AResultado.AddPair('resultType', ATipo);
  Meta := AResultado.GetValue('_meta');
  if not (Meta is TJSONObject) then
  begin
    Meta := TJSONObject.Create;
    AResultado.AddPair('_meta', Meta);
  end;
  TJSONObject(Meta).AddPair(META_MCP_SERVIDOR, TMCPCoreManager.ServerInfo);
  if AMetodo = 'resources/read' then
    AResultado.AddPair('ttlMs', TJSONNumber.Create(0))
  else if (AMetodo = 'server/discover') or (AMetodo = 'tools/list') or (AMetodo = 'prompts/list') or
          (AMetodo = 'resources/list') or (AMetodo = 'resources/templates/list') then
    AResultado.AddPair('ttlMs', TJSONNumber.Create(LISTAS_TTL_MS))
  else
    Exit;
  AResultado.AddPair('cacheScope', 'private');
end;

class function TMCPJsonRpcProcessor.CreateJSONResponse(const RequestID: TValue): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('jsonrpc', '2.0');
  AddRequestIDToResponse(Result, RequestID);
end;

class procedure TMCPJsonRpcProcessor.AddRequestIDToResponse(Response: TJSONObject; const RequestID: TValue);
begin
  if RequestID.IsEmpty then
  begin
    Response.AddPair('id', TJSONNull.Create);
    Exit;
  end;

  if RequestID.Kind in [tkString, tkUString, tkWString, tkLString] then
    Response.AddPair('id', RequestID.AsString)
  else if RequestID.Kind in [tkInteger, tkInt64] then
    Response.AddPair('id', TJSONNumber.Create(RequestID.AsInt64))
  else
    Response.AddPair('id', TJSONNull.Create);
end;

class function TMCPJsonRpcProcessor.ExecuteMethodCall(ManagerRegistry: IMCPManagerRegistry;
  const MethodName: string; Params: TJSONObject): TValue;
var
  Manager: IMCPCapabilityManager;
begin
  if not Assigned(ManagerRegistry) then
    raise Exception.Create(MsgText(SE_SYS_SIN_REGISTRO));

  Manager := ManagerRegistry.GetManagerForMethod(MethodName);
  if not Assigned(Manager) then
    raise EMetodoNoExiste.Create(MsgFmt(SR_SYS_METODO_NO_EXISTE_FMT, [MethodName]));

  Result := Manager.ExecuteMethod(MethodName, Params);
end;

class function TMCPJsonRpcProcessor.CreateErrorResponse(const RequestID: TValue;
  ErrorCode: Integer; const ErrorMessage: string; AData: TJSONObject = nil): string;
var
  ErrorObj: TJSONObject;
  JSONResponse: TJSONObject;
begin
  JSONResponse := CreateJSONResponse(RequestID);
  try
    ErrorObj := TJSONObject.Create;
    JSONResponse.AddPair('error', ErrorObj);
    ErrorObj.AddPair('code', TJSONNumber.Create(ErrorCode));
    ErrorObj.AddPair('message', ErrorMessage);
    if Assigned(AData) then
      ErrorObj.AddPair('data', AData); // se la queda la respuesta
    Result := JSONResponse.ToJSON;
  finally
    JSONResponse.Free;
  end;
end;

function TMCPJsonRpcProcessor.ProcessRequest(const RequestBody: string; const SessionID: string): string;
var
  ErrorCode: Integer;
  ExecuteResult: TValue;
  JSONRequest: TJSONObject;
  JSONResponse: TJSONObject;
  MethodName: string;
  MethodValue: TJSONValue;
  Params: TJSONObject;
  ParamsValue: TJSONValue;
  RequestID: TValue;
  Valor: TJSONValue;
  Moderna: TPeticionModerna;
  Tarea: string;
begin
  Result := '';
  Tarea := '';
  Moderna := Default(TPeticionModerna);
  JSONRequest := nil;
  JSONResponse := nil;
  Valor := nil;

  try
    try
      // [local change 2026-09-28] JSON que no se lee: -32700; lo que no se
      // contesta (NoSeContesta, la regla del HTTP tambien): nada; lo que no
      // es un objeto (un lote con peticiones, [], un valor suelto): -32600,
      // una peticion mal formada, no un JSON roto (octava revision)
      Valor := TJSONObject.ParseJSONValue(RequestBody);
      if not Assigned(Valor) then
        Exit(CreateErrorResponse(TValue.Empty, JSONRPC_PARSE_ERROR,
          MsgText(SR_SYS_JSON_INVALIDO)));
      if NoSeContesta(Valor) then
      begin
        // [local change 1.29.1, A22] un notifications/cancelled da por perdida
        // la llamada en vuelo que casa: su respuesta ira al buzon (Lsp.Progreso)
        AtiendeCancelaciones(Valor, SessionID);
        if CampoDeTexto(Valor, 'method') = 'notifications/initialized' then
          TLogger.Info('MCP Initialized notification received')
        else
          TLogger.Info('Notification or client response received: ' +
            CampoDeTexto(Valor, 'method'));
        Exit;
      end;
      if not (Valor is TJSONObject) then
        Exit(CreateErrorResponse(TValue.Empty, JSONRPC_INVALID_REQUEST,
          MsgText(SR_SYS_JSON_NO_OBJETO)));
      JSONRequest := TJSONObject(Valor);

      RequestID := ExtractRequestID(JSONRequest);

      // [local change 2026-09-28] el lector de todos (CampoDeTexto): null o
      // un numero no son un nombre de metodo
      MethodName := CampoDeTexto(JSONRequest, 'method');

      // [local change 2026-09-28] sin method (un {} tambien: no es una
      // notificacion ni una respuesta) o con un id que no es texto ni
      // entero (null incluido: MCP no lo admite): una peticion mal
      // formada, -32600, con su etiqueta
      if MethodName = '' then
        Exit(CreateErrorResponse(RequestID, JSONRPC_INVALID_REQUEST,
          MsgText(SR_SYS_METODO_NO_TEXTO)));
      if not IdValido(JSONRequest.GetValue('id')) then
        Exit(CreateErrorResponse(TValue.Empty, JSONRPC_INVALID_REQUEST,
          MsgText(SR_SYS_ID_NO_VALIDO)));

      // [local change] sin estado: lo que hace falta para contestar viene en cada
      // peticion, y lo que falta o no se habla se dice aqui, igual en los dos transportes
      Moderna := LeeModerna(JSONRequest);
      if Moderna.Es then
      begin
        if Moderna.Version = '' then
          Exit(CreateErrorResponse(RequestID, JSONRPC_INVALID_PARAMS,
            MsgFmt(SR_SYS_META_FALTA_FMT, [META_MCP_VERSION])));
        if Moderna.Version <> MCP_PROTOCOLO_MODERNO then
        begin
          var Datos := TJSONObject.Create;
          var Hay := TJSONArray.Create;
          Hay.Add(MCP_PROTOCOLO_MODERNO);
          Hay.Add(MCP_PROTOCOL_VERSION);
          Datos.AddPair('supported', Hay);
          Datos.AddPair('requested', Moderna.Version);
          Exit(CreateErrorResponse(RequestID, JSONRPC_UNSUPPORTED_VERSION,
            MsgFmt(SR_SYS_VERSION_NO_SOPORTADA_FMT, [Moderna.Version]), Datos));
        end;
        if not Moderna.ConCapacidades then
          Exit(CreateErrorResponse(RequestID, JSONRPC_INVALID_PARAMS,
            MsgFmt(SR_SYS_META_FALTA_FMT, [META_MCP_CAPACIDADES])));
        // lo que la revision retira, en esta era no existe
        if (MethodName = 'ping') or (MethodName = 'logging/setLevel') then
          raise EMetodoNoExiste.Create(MsgFmt(SR_SYS_METODO_NO_EXISTE_FMT, [MethodName]));
        // las tareas, solo a quien las ofrece en esta peticion: lo manda la extension
        if MethodName.StartsWith('tasks/') and not Moderna.ConTareas then
          Exit(CreateErrorResponse(RequestID, JSONRPC_MISSING_CLIENT_CAPABILITY,
            MsgFmt(SR_SYS_TAREAS_SIN_OFRECER_FMT, [MethodName]),
            TJSONObject.Create.AddPair('requiredCapabilities', TJSONObject.Create.AddPair('extensions',
              TJSONObject.Create.AddPair(EXTENSION_DE_TAREAS, TJSONObject.Create)))));
      end;

      JSONResponse := CreateJSONResponse(RequestID);

      ParamsValue := JSONRequest.GetValue('params');
      Params := nil;
      if Assigned(ParamsValue) and (ParamsValue is TJSONObject) then
        Params := ParamsValue as TJSONObject;

      // [local change 1.29.1, F8] un tools/call que pidio progreso (su
      // _meta.progressToken) late mientras dura, por el sumidero que puso el
      // transporte (Lsp.Progreso); sin sumidero o sin token, como siempre
      if (MethodName = 'tools/call') and Assigned(Params) then
      begin
        var Registro := FManagerRegistry;
        var Resultado: TValue;
        var Herramienta := CampoDeTexto(Params, 'name');
        // su id tal como lo mando el cliente: el requestId de su cancelled
        var IdJson := '';
        if Assigned(JSONRequest.GetValue('id')) then
          IdJson := JSONRequest.GetValue('id').ToJSON;
        // [local change 1.39, M1] a quien ofrece las tareas en ESTA peticion, si
        // la llamada se alarga se le contesta con una; a los demas, lo de siempre
        var ConTarea: TFunc<string, string> := nil;
        if Moderna.ConTareas and LaLlamadaPuedeSerTarea(Herramienta) then
        begin
          var IdDeLaPeticion := RequestID;
          var Workspace := CurrentWorkspaceName;
          ConTarea :=
            function(ATarea: string): string
            begin
              var Respuesta := CreateJSONResponse(IdDeLaPeticion);
              try
                var R := TJSONObject.Create;
                Respuesta.AddPair('result', R);
                PonLaTarea(R, ATarea, Workspace);
                AnotaModerno(R, 'tools/call', 'task');
                Result := Respuesta.ToJSON;
              finally
                Respuesta.Free;
              end;
            end;
        end;
        // ...y el agente que declara (sin sesion, dos agentes de un token
        // numeran sus ids cada uno: su cancelled no marca la llamada del otro)
        var Perdido := ConLatido(TokenDeProgreso(Params), Herramienta, IdJson, SessionID,
          Moderna.Cliente, ConTarea,
          procedure
          begin
            Resultado := ExecuteMethodCall(Registro, MethodName, Params);
          end, Tarea);
        ExecuteResult := Resultado;
        // [local change 1.29.1, A22] un latido no llego o el cliente mando su
        // cancelled: dejo de esperar y esta respuesta no la leera; va al buzon
        // del agente (la identidad de la llamada sigue puesta: la quita el
        // transporte)
        if Perdido and (Tarea = '') and Resultado.IsType<TJSONObject> then
          DejaLaRespuestaEnElBuzon(BuzonDeEstaLlamada, Herramienta,
            Resultado.AsType<TJSONObject>.ToJSON);
      end
      else
      begin
        // [local change 1.39, M1] tasks/get, tasks/cancel y tasks/update
        var DeTareas: TJSONObject := nil;
        if Moderna.ConTareas then
          DeTareas := AtiendeTareas(MethodName, Params);
        if DeTareas <> nil then
          ExecuteResult := TValue.From<TJSONObject>(DeTareas)
        else
          ExecuteResult := ExecuteMethodCall(FManagerRegistry, MethodName, Params);
      end;

      if not ExecuteResult.IsEmpty then
      begin
        if ExecuteResult.IsType<TJSONObject> then
        begin
          if Moderna.Es then
            AnotaModerno(ExecuteResult.AsType<TJSONObject>, MethodName);
          JSONResponse.AddPair('result', ExecuteResult.AsType<TJSONObject>);
        end
        else if ExecuteResult.IsType<string> then
          JSONResponse.AddPair('result', ExecuteResult.AsString)
        else
          JSONResponse.AddPair('result', ExecuteResult.ToString);
      end
      else
        // [local change 2026-09-28] una PETICION siempre lleva result o
        // error (JSON-RPC 2.0): notifications/initialized con id contestaba
        // {"jsonrpc","id"} sin result (novena revision, M2)
      begin
        var Vacio := TJSONObject.Create;
        JSONResponse.AddPair('result', Vacio);
        if Moderna.Es then
          AnotaModerno(Vacio, MethodName);
      end;

      Result := JSONResponse.ToJSON;

    except
      on E: Exception do
      begin
        TLogger.Error('Error processing request: ' + E.Message);

        // If parsing failed, JSONRequest is still nil: report a JSON-RPC parse
        // error (-32700). ExtractRequestID is nil-safe and yields a null id.
        // [local change 2026-09-27] el codigo por la CLASE de la excepcion,
        // nunca por lo que diga su texto (se buscaba "not found" en el)
        ErrorCode := JSONRPC_INTERNAL_ERROR;
        if not Assigned(Valor) then
          ErrorCode := JSONRPC_PARSE_ERROR
        else if E is EMetodoNoExiste then
          ErrorCode := JSONRPC_METHOD_NOT_FOUND
        else if E is ERecursoNoExiste then
          // la revision 2026-07-28 retira -32002: en su era, -32602
          ErrorCode := (if Moderna.Es then JSONRPC_INVALID_PARAMS else JSONRPC_RESOURCE_NOT_FOUND)
        else if EsFalloDelLlamador(E) then // la misma regla que ToolsManager
          ErrorCode := JSONRPC_INVALID_PARAMS;

        Result := CreateErrorResponse(ExtractRequestID(JSONRequest), ErrorCode, E.Message);
      end;
    end;
  finally
    Valor.Free; // JSONRequest es Valor visto como objeto
    JSONResponse.Free;
  end;
  // [local change 1.39, M1] su cliente ya tiene la tarea: esta respuesta, sea su
  // result o su error, es lo que recogera con tasks/get
  if Tarea <> '' then
    AcabaTarea(Tarea, Result);
end;

end.
