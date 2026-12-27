unit Lsp.Progreso;

{ F8 de la 1.29.1: el LATIDO de una llamada larga. Medido el 9-nov-2026 (P1):
  Claude Code (la app y el CLI) abandona una llamada tras 300 s sin noticias y
  opencode tras 60, y un notifications/progress con el progressToken de la
  llamada les reinicia la cuenta; Hermes corta a los 300 s pase lo que pase.
  Hasta la 1.29 el servidor no mandaba ninguno: una copia o un build largos se
  daban por perdidos aunque acabaran, y el agente los repetia encima.

  UNO para todas las tools y los dos transportes: el transporte pone el
  SUMIDERO del hilo (como llega un mensaje a ESE cliente: una linea de stdio,
  un evento del stream HTTP) y el procesador JSON-RPC envuelve el tools/call
  en ConLatido. Una llamada que acaba antes del primer latido sale como antes,
  byte a byte: el transporte solo cambia de forma cuando hay algo que mandar.

  A22: la respuesta de una llamada cuyo cliente dejo de esperar va a su buzon.
  Se sabia por un latido que no se puede escribir (el cliente colgo). Medido
  el 9-nov-2026 con Hermes (SDK mcp 2.3.0, jsonrpc_dispatcher "courtesy
  cancel for timed-out request"): corta a los 300 s, manda un
  notifications/cancelled con el id de la peticion y NO cuelga, asi que el
  latido seguia llegando y la respuesta se perdia (tres rondas: su buzon
  vacio). Cada tools/call queda EN VUELO (workspace del token, sesion, id)
  mientras dura, y un cancelled que casa (AtiendeCancelaciones) la da por
  perdida igual que un latido que no llega.

  M1 de la 1.39: a quien ofrece las tareas del protocolo nuevo, el mismo hilo
  del latido le contesta con una (Lsp.Tareas) cuando la llamada pasa de
  TaskSeconds, y el de la peticion sigue con la tool como si nada. }

interface

uses
  System.SysUtils, System.JSON,
  Lsp.MemoriaDeLaLlamada; // IPorDonde; LaLlamadaLate: con latido, su cliente espera mas

type
  { Escribe UN mensaje JSON-RPC al cliente de la llamada en curso. False = no
    llego (el cliente ya no esta): no se vuelve a intentar. Lo llama el hilo
    del latido mientras el de la peticion espera a la tool, nunca a la vez que
    el transporte escribe la respuesta (ConLatido acaba antes de volver). }
  TSumidero = reference to function(const AMensaje: string): Boolean;

{ El sumidero de las llamadas de ESTE hilo: lo pone el transporte antes de
  procesar una peticion y lo quita despues (QuitaSumideroDelHilo).
  AContesta: manda ese mensaje como LA respuesta y deja la peticion
  contestada, con la tool aun en marcha; nil = este transporte no sabe
  (stdio atiende una peticion detras de otra), y no hay tareas. }
procedure PonSumideroDelHilo(const ASumidero: TSumidero; const AContesta: TSumidero = nil);
procedure QuitaSumideroDelHilo;

{ Corre ALlamada. Con sumidero en el hilo, un AToken (el JSON del progressToken
  tal cual: un numero o un texto entre comillas) y ProgressSeconds > 0, cada
  ProgressSeconds que siga en marcha manda un notifications/progress con los
  segundos que lleva y SYS-040 (ANombre: la tool); el ultimo latido acaba
  antes de que ConLatido vuelva. Mientras dura esta EN VUELO con su AId (el
  JSON del id de la peticion), ASesion ('' sin sesion) y AAgente (el nombre
  que declara la peticion moderna en su _meta, '' si no), para
  AtiendeCancelaciones. True = el cliente dejo de esperar antes de la
  respuesta: un latido no llego o mando su cancelled (A22). Una excepcion de
  ALlamada sale tal cual.
  AConTarea: la respuesta JSON-RPC que crea la tarea de ese taskId; nil si el
  cliente no ofrece tareas en ESTA peticion. ATarea: el taskId con que ya se le
  contesto ('' = ninguna: contesta quien llama), tambien si ALlamada lanza. }
function ConLatido(const AToken, ANombre, AId, ASesion, AAgente: string;
  const AConTarea: TFunc<string, string>; const ALlamada: TProc; out ATarea: string): Boolean;

{ Los notifications/cancelled de AValor (uno, o los de un lote): la llamada
  EN VUELO con ese requestId, del mismo workspace y de la misma sesion
  (ASesion, '' sin sesion) - y del mismo agente cuando los dos lo declaran:
  sin sesion, dos agentes de un token numeran sus ids cada uno (revisor de la
  1.29.1) -, queda por perdida y su respuesta ira al buzon al acabar. Lo
  demas no se toca. Lo llama quien recibe una notificacion: el transporte
  HTTP (que no las pasa al procesador) y el lector de stdin de stdio. }
procedure AtiendeCancelaciones(AValor: TJSONValue; const ASesion: string);

{ Lo que dice quien sigue en marcha (SYS-040): el message de un latido y el
  statusMessage de una tarea, con por donde va si la tool lo dijo (VaPor;
  APorDonde nil = nadie). }
function SigueEnMarcha(const ANombre: string; ASegundos: Double; const APorDonde: IPorDonde): string;
{ El notifications/progress de un latido, compuesto aqui y en ningun otro
  sitio. }
function MensajeDeProgreso(const AToken: string; ASegundos: Double; const ANombre: string;
  const APorDonde: IPorDonde): string;

{ A22 de la 1.29.1: el buzon (delphi_messages) del agente de la llamada en
  curso, '' si no tiene agente. Se toma mientras la llamada tiene su
  identidad: el transporte la quita al acabar. }
function BuzonDeEstaLlamada: string;

{ La respuesta de ATool que no llego a su cliente (un latido o la respuesta no
  se pudieron escribir: dejo de esperar) al buzon ABuzon, como un mensaje
  (SYS-041) con su texto tal como habria llegado - ya enmascarado por el
  filtro de salida -: cada respuesta de ese agente lo avisa hasta que lo lee,
  y asi no repite a ciegas lo que ya se hizo (el remote-run que corrio dos
  veces, 7-nov-2026). ARespuestaJson: la respuesta JSON-RPC o su result. Sin
  buzon, o si no se puede escribir, solo queda en el log. UNA vez por
  llamada: si el procesador ya la dejo (un cancelled), el transporte no la
  deja otra vez cuando tampoco puede escribirla. Nunca lanza. }
procedure DejaLaRespuestaEnElBuzon(const ABuzon, ATool, ARespuestaJson: string);
{ ...y sin esa guarda, que es de la llamada de ESTE hilo: la respuesta de una
  tarea que nadie recogio la deja quien pase por alli (Lsp.Tareas). }
procedure DejaEnElBuzon(const ABuzon, ATool, ARespuestaJson: string);

implementation

uses
  System.Classes, System.Math, System.SyncObjs, System.Generics.Collections,
  Lsp.Tareas, // la tarea de una llamada que se alarga (M1 de la 1.39)
  Lsp.Settings, // ProgressSeconds, TaskSeconds, CurrentWorkspaceName
  Lsp.Json, // ValorJson: EL lector de un valor JSON de la casa
  Lsp.Casa, // BuzonDeMensajes, Slug
  Lsp.Identidad, // AgenteDeLaLlamada
  Lsp.Puertas, // EscribeDocumentoNuevo
  Mcp.Tools.Messages, // SinNotaDelBuzon
  MCPServer.JsonRpcProcessor, // LeeModerna: EL lector del _meta moderno
  MCPServer.Logger,
  Lsp.Texts;

type
  { Una llamada en vuelo, para que un notifications/cancelled la encuentre: el
    workspace de su token, su sesion y su id. Perdido lo pone un latido que
    no llega o el cancelled que casa; ConLatido lo lee al acabar. Tarea: el
    taskId con que se le contesto ya ('' = no). }
  TEnVuelo = class
    Workspace, Sesion, Id, Agente, Tarea: string;
    Perdido: Boolean;
  end;

var
  GVuelosLock: TCriticalSection = nil;
  GVuelos: TList<TEnVuelo> = nil;

threadvar
  // un tipo gestionado en un threadvar no se libera solo al acabar el hilo:
  // por eso el transporte lo quita tras cada peticion
  GSumidero, GContesta: TSumidero;
  // la respuesta de la llamada de este hilo ya esta en el buzon (la pone a
  // False ConLatido, por donde pasa toda llamada que puede dejarla)
  GDejada: Boolean;

procedure PonSumideroDelHilo(const ASumidero: TSumidero; const AContesta: TSumidero = nil);
begin
  GSumidero := ASumidero;
  GContesta := AContesta;
end;

procedure QuitaSumideroDelHilo;
begin
  GSumidero := nil;
  GContesta := nil;
end;

function SigueEnMarcha(const ANombre: string; ASegundos: Double; const APorDonde: IPorDonde): string;
begin
  var Donde := (if APorDonde <> nil then APorDonde.Dice else '');
  Result := MsgFmt(SN_SYS_SIGUE_EN_MARCHA_FMT, [ANombre,
    FormatFloat('0.#', ASegundos, TFormatSettings.Invariant), (if Donde <> '' then ', ' + Donde else '')]);
end;

function MensajeDeProgreso(const AToken: string; ASegundos: Double; const ANombre: string;
  const APorDonde: IPorDonde): string;
var
  Msg, Params: TJSONObject;
  Token: TJSONValue;
  Segundos: string;
begin
  Segundos := FormatFloat('0.#', ASegundos, TFormatSettings.Invariant);
  Msg := TJSONObject.Create;
  try
    Msg.AddPair('jsonrpc', '2.0');
    Msg.AddPair('method', 'notifications/progress');
    Params := TJSONObject.Create;
    Msg.AddPair('params', Params);
    // el token tal como lo mando el cliente (JSONRpcProcessor.TokenDeProgreso:
    // su ToJSON); uno que no se lea es un null, nunca otro texto
    Token := ValorJson(AToken);
    if not Assigned(Token) then
      Token := TJSONNull.Create;
    Params.AddPair('progressToken', Token);
    // lo que lleva, en segundos: crece en cada latido, como pide el protocolo
    Params.AddPair('progress', TJSONNumber.Create(StrToFloat(Segundos, TFormatSettings.Invariant)));
    Params.AddPair('message', SigueEnMarcha(ANombre, ASegundos, APorDonde));
    Result := Msg.ToJSON;
  finally
    Msg.Free;
  end;
end;

function BuzonDeEstaLlamada: string;
var
  Agente: string;
begin
  Agente := AgenteDeLaLlamada('');
  if Agente = '' then
    Exit('');
  Result := BuzonDeMensajes(Agente);
end;

{ El texto de una respuesta: el de su content (los trozos de texto, por
  orden), el message de su error, o el JSON tal cual si no es ninguno. }
function TextoDeLaRespuesta(const AJson: string): string;
var
  O, R: TJSONObject;
  C: TJSONValue;
  Partes: TArray<string>;
begin
  Result := AJson;
  O := ObjetoJson(AJson);
  if O = nil then
    Exit;
  try
    if O.GetValue('error') is TJSONObject then
      Exit(CampoDeTexto(O.GetValue('error'), 'message'));
    R := O;
    if O.GetValue('result') is TJSONObject then
      R := TJSONObject(O.GetValue('result'));
    C := R.GetValue('content');
    Partes := [];
    if C is TJSONArray then
      for var V in TJSONArray(C) do
        if CampoDeTexto(V, 'text') <> '' then
          Partes := Partes + [CampoDeTexto(V, 'text')];
    if Length(Partes) > 0 then
      Result := string.Join(#10#10, Partes);
  finally
    O.Free;
  end;
end;

procedure DejaLaRespuestaEnElBuzon(const ABuzon, ATool, ARespuestaJson: string);
begin
  if GDejada then
    Exit;
  GDejada := True;
  DejaEnElBuzon(ABuzon, ATool, ARespuestaJson);
end;

procedure DejaEnElBuzon(const ABuzon, ATool, ARespuestaJson: string);
var
  Motivo, Ruta: string;
  Ahora: TDateTime;
begin
  if ABuzon = '' then
  begin
    TLogger.Info('The answer of ' + ATool + ' did not reach its client, which has no mailbox');
    Exit;
  end;
  try
    Ahora := Now;
    Ruta := EscribeDocumentoNuevo(ABuzon, BaseDeDocumento(Ahora, 'answer', ATool),
      MsgFmt(SN_SYS_RESPUESTA_PERDIDA_FMT, [ATool, ATool,
      FechaParaAgente(Ahora),
      // sin la nota del buzon: quien lea esta la lee con todo lo que espera
      SinNotaDelBuzon(TextoDeLaRespuesta(ARespuestaJson))]), Motivo);
    if Ruta <> '' then
      TLogger.Info('The answer of ' + ATool + ' did not reach its client: left in its mailbox, ' +
        ExtractFileName(Ruta))
    else
      TLogger.Info('The answer of ' + ATool + ' did not reach its client and could not be left ' +
        'in its mailbox: ' + Motivo);
  except
    on E: Exception do
      TLogger.Info('The answer of ' + ATool + ' did not reach its client and could not be left ' +
        'in its mailbox: ' + E.Message);
  end;
end;

{ Corre ALlamada mientras Vuelo esta en vuelo, con su latido (si lo pidio) y,
  si a los TaskSeconds sigue, con la respuesta que la deja en una tarea (si las
  ofrece y este transporte puede contestar antes de que acabe). Los dos los manda
  UN hilo, que acaba antes que esto: nadie escribe a la vez que el transporte. }
procedure CorreConLatido(const AToken, ANombre, ABuzon: string; const AConTarea: TFunc<string, string>;
  const ALlamada: TProc; Vuelo: TEnVuelo);
const
  NUNCA = High(Int64);
var
  Sumidero, Contesta: TSumidero;
  PasoMs, TareaMs: Int64;
  Fin: TEvent;
  Latido: TThread;
  PorDonde: IPorDonde;
begin
  Sumidero := GSumidero;
  Contesta := GContesta;
  PasoMs := NUNCA;
  if Assigned(Sumidero) and (AToken <> '') and (ProgressSeconds > 0) then
    PasoMs := Max(1, Round(ProgressSeconds * 1000));
  TareaMs := NUNCA;
  if Assigned(Contesta) and Assigned(AConTarea) then
    TareaMs := Max(1, Round(TaskSeconds * 1000));
  if (PasoMs = NUNCA) and (TareaMs = NUNCA) then
  begin
    ALlamada();
    Exit;
  end;
  PorDonde := NuevoPorDonde;
  Fin := TEvent.Create(nil, True, False, '');
  try
    // un cliente que dejo de esperar (su cancelled o un latido que no
    // llego) no recibe mas latidos, ni una tarea
    Latido := TThread.CreateAnonymousThread(
      procedure
      var
        Inicio: UInt64;
        Toca, Falta: Int64;
      begin
        Inicio := TThread.GetTickCount64;
        Toca := PasoMs;
        while not Vuelo.Perdido do
        begin
          Falta := Min(Toca, TareaMs) - Int64(TThread.GetTickCount64 - Inicio);
          if (Fin.WaitFor(Cardinal(EnsureRange(Falta, 0, MaxInt))) <> wrTimeout) or Vuelo.Perdido then
            Break;
          if TareaMs <= Toca then
          begin
            Vuelo.Tarea := AbreTarea(ANombre, Vuelo.Workspace, ABuzon, Inicio, PorDonde);
            if Contesta(AConTarea(Vuelo.Tarea)) then
              TLogger.Info(ANombre + ' goes on as task ' + Vuelo.Tarea + ': its client was answered')
            else
            begin
              DescartaTarea(Vuelo.Tarea);
              Vuelo.Tarea := '';
              Vuelo.Perdido := True;
            end;
            Break;
          end;
          if not Sumidero(MensajeDeProgreso(AToken, (TThread.GetTickCount64 - Inicio) / 1000, ANombre, PorDonde)) then
            Vuelo.Perdido := True;
          // desde este latido, no desde el que tocaba: tras una escritura lenta o
          // una pausa de la maquina no salen varios seguidos
          Toca := Int64(TThread.GetTickCount64 - Inicio) + PasoMs;
        end;
      end);
    Latido.FreeOnTerminate := False;
    Latido.Start;
    LaLlamadaLate(PorDonde);
    try
      ALlamada();
    finally
      LaLlamadaLate(nil);
      Fin.SetEvent;
      Latido.WaitFor;
      Latido.Free;
    end;
  finally
    Fin.Free;
  end;
end;

function ConLatido(const AToken, ANombre, AId, ASesion, AAgente: string;
  const AConTarea: TFunc<string, string>; const ALlamada: TProc; out ATarea: string): Boolean;
var
  Vuelo: TEnVuelo;
begin
  GDejada := False;
  ATarea := '';
  EntregaLasOlvidadas;
  Vuelo := TEnVuelo.Create;
  try
    Vuelo.Workspace := CurrentWorkspaceName;
    Vuelo.Sesion := ASesion;
    Vuelo.Id := AId;
    Vuelo.Agente := AAgente;
    if AId <> '' then
    begin
      GVuelosLock.Enter;
      try
        GVuelos.Add(Vuelo);
      finally
        GVuelosLock.Leave;
      end;
    end;
    try
      // el buzon, aqui: la identidad de la llamada es de este hilo
      CorreConLatido(AToken, ANombre, (if Assigned(AConTarea) then BuzonDeEstaLlamada else ''), AConTarea,
        ALlamada, Vuelo);
    finally
      ATarea := Vuelo.Tarea;
      if AId <> '' then
      begin
        GVuelosLock.Enter;
        try
          GVuelos.Remove(Vuelo);
        finally
          GVuelosLock.Leave;
        end;
      end;
    end;
    Result := Vuelo.Perdido;
  finally
    Vuelo.Free;
  end;
end;

procedure AtiendeCancelaciones(AValor: TJSONValue; const ASesion: string);
var
  Params, IdV: TJSONValue;
  Id, Workspace, Agente: string;
  N: Integer;
begin
  if AValor is TJSONArray then
  begin
    for var V in TJSONArray(AValor) do
      AtiendeCancelaciones(V, ASesion);
    Exit;
  end;
  if not (AValor is TJSONObject) or (CampoDeTexto(AValor, 'method') <> 'notifications/cancelled') then
    Exit;
  Params := TJSONObject(AValor).GetValue('params');
  if not (Params is TJSONObject) then
    Exit;
  IdV := TJSONObject(Params).GetValue('requestId');
  if IdV = nil then
    Exit;
  // el id como lo escribio el cliente (586, "abc"): la misma forma que el
  // del tools/call en vuelo
  Id := IdV.ToJSON;
  Workspace := CurrentWorkspaceName;
  // quien lo manda, si lo dice (el _meta de una peticion moderna): el de
  // opencode no trae _meta, y entonces casan el workspace, la sesion y el id
  Agente := TMCPJsonRpcProcessor.LeeModerna(AValor).Cliente;
  N := 0;
  GVuelosLock.Enter;
  try
    for var V in GVuelos do
      if (V.Id = Id) and SameText(V.Workspace, Workspace) and (V.Sesion = ASesion) and
         ((Agente = '') or (V.Agente = '') or SameText(V.Agente, Agente)) then
      begin
        V.Perdido := True;
        Inc(N);
      end;
  finally
    GVuelosLock.Leave;
  end;
  if N > 0 then
    TLogger.Info('notifications/cancelled for request ' + Id +
      ': its client stopped waiting; its answer will go to the mailbox')
  else
    TLogger.Info('notifications/cancelled for request ' + Id + ': no call of this client is running with that id');
end;

initialization
  GVuelosLock := TCriticalSection.Create;
  GVuelos := TList<TEnVuelo>.Create;

finalization
  // las entradas son de sus llamadas; al cerrar no queda ninguna en vuelo
  FreeAndNil(GVuelos);
  FreeAndNil(GVuelosLock);

end.
