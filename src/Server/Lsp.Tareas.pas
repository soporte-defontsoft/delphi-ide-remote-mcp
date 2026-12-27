unit Lsp.Tareas;

{ M1 de la 1.39: las TAREAS del protocolo 2026-07-28 (la extension
  io.modelcontextprotocol/tasks). Una llamada que pasa de TaskSeconds deja de
  tener a su cliente esperando: se le contesta con una tarea, el trabajo sigue
  en su hilo y el cliente recoge el resultado con tasks/get. Medido el
  26-dic-2026 con Claude Code 2.1.358: el modelo sigue con otra cosa y al
  acabar le llega el resultado solo; en 21 dias, 1.926 de 24.777 llamadas
  pasaron de 20 s (42 horas de espera).

  RETROCOMPATIBILIDAD (David): solo a quien lo ofrece en ESA peticion (las
  capacidades de su _meta). Los demas - un cliente con sesion, Hermes, opencode,
  claude -p de una orden, stdio - oyen lo de siempre, byte a byte.

  Quien la usa: Lsp.Progreso la abre (el hilo del latido contesta mientras el
  de la peticion sigue con la tool: ningun dato del hilo cambia de sitio) y el
  procesador JSON-RPC la acaba y atiende tasks/get, tasks/cancel y
  tasks/update. En memoria: un servidor que se reinicia pierde las tareas igual
  que perdia las llamadas en marcha. }

interface

uses
  System.SysUtils, System.JSON,
  Lsp.MemoriaDeLaLlamada; // IPorDonde

const
  { El nombre de la extension: en las capacidades de quien la ofrece y en las
    que anuncia server/discover }
  EXTENSION_DE_TAREAS = 'io.modelcontextprotocol/tasks';
  { Lo que se guarda un resultado para quien lo pidio, que pregunta cada dos
    segundos: lo que pase de ahi es que ya no esta }
  MINUTOS_PARA_RECOGER = 10;

type
  { Un taskId que no es de nadie, o de otro workspace: -32602 }
  ETareaNoExiste = class(EArgumentException);

{ Puede contestarse con una tarea una llamada a ATool que se alarga? TaskSeconds
  a 0 las quita. Las de TOOLS_DE_IR_VIENDO no: cada gesto depende de lo que se
  vio en el anterior, no hay otra cosa que hacer mientras, y la imagen de una
  tarea le cuesta al modelo una lectura mas (medido el 26-dic-2026). }
function LaLlamadaPuedeSerTarea(const ATool: string): Boolean;

{ Una tarea nueva, en marcha, de este AWorkspace: su taskId. ABuzon: donde se
  deja su resultado si nadie lo recoge ('' = en ningun sitio). AInicio: cuando
  empezo la llamada (GetTickCount64), que es de donde se cuentan sus segundos.
  APorDonde: lo que dice la tool de por donde va, para su estado.
  Existe ANTES de que el cliente oiga su id, como pide el protocolo. }
function AbreTarea(const ATool, AWorkspace, ABuzon: string; AInicio: UInt64;
  const APorDonde: IPorDonde = nil): string;
{ Su cliente no llego a saber de ella (no se le pudo escribir). }
procedure DescartaTarea(const AId: string);
{ La llamada acabo: ARespuestaJson, la respuesta JSON-RPC entera que habria
  llegado (su result o su error). Si se pidio cancelarla, al buzon. }
procedure AcabaTarea(const AId, ARespuestaJson: string);

{ Los campos de una tarea en AResultado, los de la respuesta que la crea y los
  de tasks/get: uno solo para los dos. }
procedure PonLaTarea(AResultado: TJSONObject; const AId, AWorkspace: string);
{ tasks/get, tasks/cancel o tasks/update de este hilo (su workspace): lo que se
  contesta, de quien llama. nil = no es un metodo de tareas. }
function AtiendeTareas(const AMetodo: string; AParams: TJSONObject): TJSONObject;

{ Lo acabado hace AMinutos: lo que nadie recogio va al buzon de su agente
  (SYS-041) y todo se olvida. Lo llama cada tools/call. }
procedure EntregaLasOlvidadas(AMinutos: Integer = MINUTOS_PARA_RECOGER);

implementation

uses
  System.StrUtils, System.SyncObjs, System.DateUtils, System.Classes, System.Generics.Collections,
  Lsp.Settings, // TaskSeconds, CurrentWorkspaceName
  Lsp.Json, // ObjetoJson, CampoDeTexto
  Lsp.Progreso, // DejaEnElBuzon, SigueEnMarcha
  Lsp.Texts;

const
  TOOLS_DE_IR_VIENDO: array [0 .. 1] of string = ('delphi_desktop', 'delphi_adb');
  // cada cuanto pregunta el cliente: lo que tarda, como mucho, en enterarse
  PREGUNTA_CADA_MS = 2000;

type
  TTarea = class
    Tool, Workspace, Buzon: string;
    Creada, Cambio: TDateTime; // UTC
    Inicio, Fin: UInt64; // Fin = 0: en marcha
    Respuesta: string;
    Cancelada, Recogida: Boolean;
    PorDonde: IPorDonde;
  end;

var
  GLock: TCriticalSection = nil;
  GTareas: TObjectDictionary<string, TTarea> = nil;

function LaLlamadaPuedeSerTarea(const ATool: string): Boolean;
begin
  Result := (TaskSeconds > 0) and not MatchText(ATool, TOOLS_DE_IR_VIENDO);
end;

function AhoraUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function AbreTarea(const ATool, AWorkspace, ABuzon: string; AInicio: UInt64;
  const APorDonde: IPorDonde = nil): string;
var
  T: TTarea;
begin
  // un GUID de version 4: 122 bits al azar, no se adivina
  Result := TGUID.NewGuid.ToString.Trim(['{', '}']);
  T := TTarea.Create;
  T.Tool := ATool;
  T.Workspace := AWorkspace;
  T.Buzon := ABuzon;
  T.Creada := AhoraUtc;
  T.Cambio := T.Creada;
  T.Inicio := AInicio;
  T.PorDonde := APorDonde;
  GLock.Enter;
  try
    GTareas.Add(Result, T);
  finally
    GLock.Leave;
  end;
end;

procedure DescartaTarea(const AId: string);
begin
  GLock.Enter;
  try
    GTareas.Remove(AId);
  finally
    GLock.Leave;
  end;
end;

procedure AcabaTarea(const AId, ARespuestaJson: string);
var
  T: TTarea;
  Buzon, Tool: string;
begin
  Buzon := '';
  GLock.Enter;
  try
    if not GTareas.TryGetValue(AId, T) then
      Exit;
    T.Respuesta := ARespuestaJson;
    T.Cambio := AhoraUtc;
    T.Fin := TThread.GetTickCount64;
    if T.Cancelada then
    begin
      // quien la cancelo ya no pregunta por ella, y el trabajo se hizo
      Buzon := T.Buzon;
      Tool := T.Tool;
      T.Recogida := True;
    end;
  finally
    GLock.Leave;
  end;
  if Tool <> '' then
    DejaEnElBuzon(Buzon, Tool, ARespuestaJson);
end;

{ Con el cerrojo puesto. }
procedure PonLosCampos(AResultado: TJSONObject; const AId: string; T: TTarea);
var
  O: TJSONObject;
begin
  O := nil;
  try
    if T.Fin <> 0 then
      O := ObjetoJson(T.Respuesta);
    AResultado.AddPair('taskId', AId);
    AResultado.AddPair('status', (if T.Fin = 0 then 'working'
      else if (O <> nil) and (O.GetValue('result') <> nil) then 'completed' else 'failed'));
    if T.Fin = 0 then
      AResultado.AddPair('statusMessage', (if T.Cancelada then MsgFmt(SN_SYS_TAREA_SIN_PARAR_FMT, [T.Tool])
        else SigueEnMarcha(T.Tool, (TThread.GetTickCount64 - T.Inicio) / 1000, T.PorDonde)));
    AResultado.AddPair('createdAt', DateToISO8601(T.Creada, True));
    AResultado.AddPair('lastUpdatedAt', DateToISO8601(T.Cambio, True));
    // sin plazo: lo que dura no se sabe, y lo que nadie recoge va al buzon
    AResultado.AddPair('ttlMs', TJSONNull.Create);
    AResultado.AddPair('pollIntervalMs', TJSONNumber.Create(PREGUNTA_CADA_MS));
    if (O <> nil) and (O.GetValue('result') <> nil) then
      AResultado.AddPair('result', TJSONValue(O.GetValue('result').Clone))
    else if (O <> nil) and (O.GetValue('error') <> nil) then
      AResultado.AddPair('error', TJSONValue(O.GetValue('error').Clone));
  finally
    O.Free;
  end;
end;

{ La tarea AId de AWorkspace, con el cerrojo puesto; si no la hay, la misma
  negativa sea de otro o de nadie. }
function LaTarea(const AId, AWorkspace: string): TTarea;
begin
  if not GTareas.TryGetValue(AId, Result) or not SameText(Result.Workspace, AWorkspace) then
    raise ETareaNoExiste.Create(MsgFmt(SR_SYS_TAREA_NO_EXISTE_FMT, [AId]));
end;

procedure PonLaTarea(AResultado: TJSONObject; const AId, AWorkspace: string);
begin
  GLock.Enter;
  try
    PonLosCampos(AResultado, AId, LaTarea(AId, AWorkspace));
  finally
    GLock.Leave;
  end;
end;

function AtiendeTareas(const AMetodo: string; AParams: TJSONObject): TJSONObject;
var
  Id: string;
  T: TTarea;
begin
  if not MatchStr(AMetodo, ['tasks/get', 'tasks/cancel', 'tasks/update']) then
    Exit(nil);
  Id := CampoDeTexto(AParams, 'taskId');
  Result := TJSONObject.Create;
  try
    GLock.Enter;
    try
      T := LaTarea(Id, CurrentWorkspaceName);
      if AMetodo = 'tasks/get' then
      begin
        PonLosCampos(Result, Id, T);
        if T.Fin <> 0 then
          T.Recogida := True;
      end
      else if AMetodo = 'tasks/cancel' then
        // una tool corre hasta su final (docs/CLIENTS.md): se contesta que si
        // y, si estaba en marcha, su respuesta ira al buzon
        T.Cancelada := True;
      // tasks/update: ninguna tarea de aqui hace preguntas; nada que guardar
    finally
      GLock.Leave;
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure EntregaLasOlvidadas(AMinutos: Integer = MINUTOS_PARA_RECOGER);
var
  Hoy: UInt64;
  Vencidas: TArray<string>;
  SinRecoger: TArray<TArray<string>>;
begin
  Hoy := TThread.GetTickCount64;
  Vencidas := [];
  SinRecoger := [];
  GLock.Enter;
  try
    for var P in GTareas do
      if (P.Value.Fin <> 0) and (Hoy - P.Value.Fin >= UInt64(AMinutos) * 60000) then
      begin
        Vencidas := Vencidas + [P.Key];
        if not P.Value.Recogida then
          SinRecoger := SinRecoger + [[P.Value.Buzon, P.Value.Tool, P.Value.Respuesta]];
      end;
    for var Id in Vencidas do
      GTareas.Remove(Id);
  finally
    GLock.Leave;
  end;
  for var S in SinRecoger do
    DejaEnElBuzon(S[0], S[1], S[2]);
end;

initialization
  GLock := TCriticalSection.Create;
  GTareas := TObjectDictionary<string, TTarea>.Create([doOwnsValues]);

finalization
  FreeAndNil(GTareas);
  FreeAndNil(GLock);

end.
