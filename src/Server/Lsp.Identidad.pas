unit Lsp.Identidad;

{ QUIEN LLAMA: la identidad de cada peticion (el nombre que el cliente da en
  initialize, atado a su sesion HTTP, o el del proceso stdio) y el registro
  de las sesiones: viva, caducada o desalojada, con su motivo. Lo usan el
  transporte HTTP (vendor, [local change]), el confinamiento por agente y la
  temporal de cada agente.

  Sale de Lsp.Guard el 8-oct-2026 (la 1.18.0, la version de la limpieza),
  movido sin cambiar una linea. No usa nada de la jaula: debajo solo tiene
  Lsp.Settings (cuanto dura una sesion sin uso) y Lsp.Casa (FragmentoUnico:
  la identidad de una sesion sin nombre, V111). Sus objetos - el cerrojo,
  la lista de sesiones y la de las caducadas - se crean en su
  initialization, como se creaban en la de Lsp.Guard. }

interface

{ WHO is calling - as far as this server can honestly know.

  Two-phase, the way the operator asked: the SHARED token (Bearer) is the door,
  the same for everyone. Then the handshake's clientInfo.name is bound to the
  session id the server issues in `initialize` - and that id is a secret the
  server generated, returned once, and the client echoes on every request. So
  the NAME is fixed at connect time and cannot be re-declared per call: to be
  taken for another agent you would have to steal their session id, not just
  type their name. That is the whole gain over the old self-declared 'agent'
  string.

  Not authentication (one token still lets anyone connect), but enough to keep
  agents working in different projects from stepping on each other, and to
  stop casual impersonation. A real per-agent token is the next rung.

  Bound at initialize; read on every tool call via the per-thread context the
  HTTP layer sets before dispatch. '' ONLY for stdio with no name (the
  operator's own console) - callers treat that as the operator. Over HTTP the
  identity is NEVER '': an HTTP session with no name, or one the sanitizer
  empties, gets ITS OWN identity (SESION_SIN_NOMBRE + FragmentoUnico) in
  BindSessionIdentity, and a request with NO session at all (no header and no
  initialize - the server/discover probe and others, measured in production)
  gets its own in SetThreadIdentityBySession. It was '', the operator's, which
  under HTTP let it bypass confinement and purge anyone's trash (V111 and V159
  of 1.23.1, measured; David: "identidad propia, nunca el operador").

  El protocolo 2026-07-28 no tiene handshake ni sesiones: el nombre viene en
  cada peticion (SetThreadIdentityByRequest). No abre ninguna puerta: con el
  token ya se podia hacer initialize con cualquier nombre (BindSessionIdentity
  no comprueba quien lo usa), y la revision dice lo mismo que esta nota, que
  clientInfo no es para decisiones de seguridad. Lo que no cambia: por HTTP la
  identidad nunca es la vacia. }
procedure BindSessionIdentity(const ASessionId, AName: string);
procedure SetThreadIdentityBySession(const ASessionId: string);
procedure SetThreadIdentityByRequest(const AName: string); // HTTP sin sesion: el nombre de la peticion
procedure SetThreadIdentity(const AName: string); // stdio: one process, one name
procedure ClearThreadIdentity;
function CurrentAgent: string;               // '' = unknown
{ EL agente de una llamada como nombre de su carpeta (SlugDeAgente): el agent=
  que da (quien no puede fijar su clientInfo.name lo pasa en cada llamada,
  regla 12 de delphi_help) o, sin el, el que declaro en su saludo; '' si
  ninguno (la identidad propia de quien no dio nombre no es uno).
  delphi_messages caia al del saludo y delphi_report no: sin agent=, el correo
  iba a la carpeta del agente y el informe a la raiz del buzon, aunque la
  descripcion de messages promete el mismo valor (F1-9 de la 1.29). }
function AgenteDeLaLlamada(const AExplicito: string): string;
{ EL "es mio": ANombre (el dueno de una copia de la papelera, la carpeta bajo
  una raiz) es el agente de esta llamada, como NTFS compara dos nombres: el
  del agente es ASCII (NombreDeAgente) y SameText, que solo pliega ASCII, dice
  de el lo mismo que el disco. Sin identidad (stdio, el operador) nada es
  suyo: False. }
function EsDelAgente(const ANombre: string): Boolean;
{ ...y lo de OTRO agente: ADueno lo marco alguien que no es el de esta
  llamada. Sin dueno o sin identidad, no: lo que nadie marco no es de nadie,
  y el operador puede con todo. Lo escribian a mano la purga de la papelera
  (tres veces) y el confinamiento (forma 15 de la 1.26). }
function EsDeOtroAgente(const ADueno: string): Boolean;
{ AAgente es la identidad PROPIA de quien llamo sin nombre (IdentidadPropia): nace en
  cada peticion sin sesion, asi que no dice si dos llamadas son del mismo agente. }
function EsIdentidadPropia(const AAgente: string): Boolean;
{ ...y la de una peticion SUELTA: la propia que no es la de ninguna sesion del
  registro (quien llamo sin sesion, o con una que ya no esta), y nace en cada
  peticion. La de una sesion sin nombre es la misma en todas las suyas mientras
  viva: esa SI dice de quien es algo (D01 de la auditoria diferencial de la
  1.36.0: una sesion sin nombre pasaba por suelta). }
function EsPeticionSuelta(const AAgente: string): Boolean;

{ La LLAMADA de este hilo como el transporte la fijo: quien llama (tal cual,
  sin pasar otra vez por NombreDeAgente), su workspace y si entro de solo
  lectura (Lsp.Settings.PeticionDelHilo). Un hilo nuevo nace sin nada de eso,
  y sin agente es el OPERADOR: el que hace el trabajo de una llamada
  (Lsp.ConPlazo) la toma de quien lo lanza con PonLlamadaDelHilo. Desde la
  1.29 (CH11) el trabajo entero de delphi_db corre en ese hilo, y sin ella
  el workspace que decide las unidades que se sirven (la inversa de la
  mascara de sus valores) seria el del proceso. }
type
  TLlamadaDelHilo = record
    Agente: string;
    WorkspaceIx: Integer;
    SoloLectura: Boolean;
  end;
function LlamadaDelHilo: TLlamadaDelHilo;
procedure PonLlamadaDelHilo(const ALlamada: TLlamadaDelHilo);

{ El REGISTRO de sesiones HTTP - uno solo, el mismo que guarda la identidad
  (hasta 1.0.16 el servidor HTTP llevaba un anillo aparte de ids conocidos:
  dos escritores para la misma cosa). Una sesion nace en initialize
  (BindSessionIdentity, con nombre o sin el), se toca en cada peticion que
  la usa y CADUCA tras SessionTimeoutMinutes de inactividad: [Server]
  SessionTimeoutMinutes en settings.ini o DELPHI_MCP_SESSION_TIMEOUT_MINUTES
  (720 por defecto, 0 = nunca). La puerta HTTP contesta 404 a una sesion
  desconocida o caducada - lo que manda el contrato streamable-HTTP - y el
  cliente vuelve a hacer initialize. Un initialize con un id viejo siempre
  pasa: es el arreglo, no el problema. }
type
  // ssEvicted: cerrada para hacer sitio (SESIONES_MAX); salia "desconocida"
  TSessionState = (ssUnknown, ssExpired, ssAlive, ssEvicted);
const
  SESIONES_MAX = 256;
type
  TSesion = record
    Id, Nombre: string;
    UltimoUso: TDateTime;
  end;
function SessionState(const ASessionId: string): TSessionState; // viva = la toca
function LiveSessionCount: Integer;                             // purga las caducadas

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Lsp.Settings,         // SessionTimeoutMinutes: cuanto dura una sesion sin uso
  Lsp.Casa;             // FragmentoUnico: la identidad de una sesion sin nombre

var
  GIdentLock: TCriticalSection;
  GSesiones: TList<TSesion>;  // sesiones HTTP: id, nombre atado en initialize, ultimo uso
  GCaducadas: TStringList;    // las ultimas que caducaron: su motivo no se pierde al purgarlas
threadvar
  TCurrentAgent: string; // WHO is calling on THIS thread (the HTTP request)
const
  MINUTOS_POR_DIA = 1440;
  // la identidad de una sesion HTTP sin nombre: el prefijo y FragmentoUnico
  SESION_SIN_NOMBRE = 'session-';

{ La identidad de quien no da un nombre que valga: la suya, unica, nunca la vacia
  del operador (V111 y V159 de la 1.23.1). }
function IdentidadPropia: string;
begin
  Result := SESION_SIN_NOMBRE + FragmentoUnico;
end;

{ ...y su lector: AAgente es la identidad propia de quien no dio nombre, no
  uno que declaro. Quien declare "session-algo" sale como sin nombre: lo de
  antes de saber su nombre, nunca el de otro. }
function EsIdentidadPropia(const AAgente: string): Boolean;
begin
  Result := AAgente.StartsWith(SESION_SIN_NOMBRE, True);
end;

{ EL nombre de quien llama por HTTP: el suyo, o sin uno que valga, su identidad
  propia (IdentidadPropia); nunca la VACIA, la del operador (sin confinar, duena de
  la papelera de todos: V111 y V159 de la 1.23.1). La regla estaba escrita tres veces
  (la sesion, la peticion con su sesion y la peticion suelta: J5 de los revisores de
  la 1.33). La vacia solo la pone SetThreadIdentity: stdio, el operador. }
function NuncaElOperador(const ANombre: string): string;
begin
  Result := ANombre;
  if Result = '' then
    Result := IdentidadPropia;
end;

{ Bajo GIdentLock. -1 = no esta. }
function IndiceDeSesion(const AId: string): Integer;
var
  I: Integer;
begin
  for I := 0 to GSesiones.Count - 1 do
    if GSesiones[I].Id = AId then
      Exit(I);
  Result := -1;
end;

function SesionCaducada(const S: TSesion; ATopeMin: Double): Boolean;
begin
  Result := (ATopeMin > 0) and ((Now - S.UltimoUso) * MINUTOS_POR_DIA > ATopeMin);
end;

{ Bajo GIdentLock. Una sesion que caduca se RECUERDA (las ultimas 512): la
  purga de cualquier peticion se llevaba todas las caducadas, y la segunda
  que volvia oia "desconocida, el servidor se reinicio" (SYS-007) en vez de
  "caducada" (SYS-008; septima revision). Y con SU motivo, en el campo (el
  Object), no en otra lista: la expulsada por el tope tambien oia SYS-007
  (octava revision). }
procedure RecuerdaCaducada(const AId: string; AEstado: TSessionState = ssExpired);
var
  K: Integer;
begin
  K := GCaducadas.IndexOf(AId);
  if K < 0 then
    K := GCaducadas.Add(AId);
  GCaducadas.Objects[K] := TObject(NativeInt(Ord(AEstado)));
  while GCaducadas.Count > 512 do
    GCaducadas.Delete(0);
end;

procedure PurgaSesionesCaducadas(ATopeMin: Double);
var
  I: Integer;
begin
  for I := GSesiones.Count - 1 downto 0 do
    if SesionCaducada(GSesiones[I], ATopeMin) then
    begin
      RecuerdaCaducada(GSesiones[I].Id);
      GSesiones.Delete(I);
    end;
end;

procedure BindSessionIdentity(const ASessionId, AName: string);
var
  Clean, Id: string;
  I: Integer;
  S: TSesion;
begin
  Id := ASessionId.Trim;
  if Id = '' then
    Exit;
  Clean := NombreDeAgente(AName);
  GIdentLock.Enter;
  try
    I := IndiceDeSesion(Id);
    if I >= 0 then
    begin
      S := GSesiones[I];
      if Clean <> '' then
        S.Nombre := Clean;
      S.UltimoUso := Now;
      GSesiones[I] := S;
    end
    else
    begin
      S.Id := Id;
      // sin nombre, o con uno que el saneado deja vacio (cirilico, '...'), era
      // la identidad VACIA - la del operador: sin confinar, y duena de la
      // papelera de todos (V111 de la 1.23.1, medido). La SUYA, unica, como un
      // nombre mas; nunca la de otro (David: "identidad propia")
      S.Nombre := NuncaElOperador(Clean);
      S.UltimoUso := Now;
      GSesiones.Add(S);
      // lleno: se va la que lleva MAS tiempo sin usarse, no la mas vieja (una
      // sesion en uso contestaba 404 tras 256 initialize de otros; sexta revision)
      while GSesiones.Count > SESIONES_MAX do
      begin
        var Menos := 0;
        for var K := 1 to GSesiones.Count - 1 do
          if GSesiones[K].UltimoUso < GSesiones[Menos].UltimoUso then
            Menos := K;
        RecuerdaCaducada(GSesiones[Menos].Id, ssEvicted);
        GSesiones.Delete(Menos);
      end;
    end;
  finally
    GIdentLock.Leave;
  end;
end;

function SessionState(const ASessionId: string): TSessionState;
var
  Id: string;
  I: Integer;
  S: TSesion;
  Tope: Double;
begin
  Id := ASessionId.Trim;
  if Id = '' then
    Exit(ssUnknown);
  Tope := SessionTimeoutMinutes;
  GIdentLock.Enter;
  try
    I := IndiceDeSesion(Id);
    if I < 0 then
    begin
      // purgada por otra peticion (o expulsada por el tope): con su motivo
      var K := GCaducadas.IndexOf(Id);
      if K >= 0 then
        Result := TSessionState(NativeInt(GCaducadas.Objects[K]))
      else
        Result := ssUnknown;
    end
    else if SesionCaducada(GSesiones[I], Tope) then
    begin
      RecuerdaCaducada(Id);
      GSesiones.Delete(I);
      Result := ssExpired;
    end
    else
    begin
      S := GSesiones[I];
      S.UltimoUso := Now;
      GSesiones[I] := S;
      Result := ssAlive;
    end;
    PurgaSesionesCaducadas(Tope);
  finally
    GIdentLock.Leave;
  end;
end;

function LiveSessionCount: Integer;
begin
  GIdentLock.Enter;
  try
    PurgaSesionesCaducadas(SessionTimeoutMinutes);
    Result := GSesiones.Count;
  finally
    GIdentLock.Leave;
  end;
end;

procedure SetThreadIdentityBySession(const ASessionId: string);
var
  I: Integer;
  Id, Nombre: string;
begin
  Id := ASessionId.Trim;
  Nombre := '';
  if Id <> '' then
  begin
    GIdentLock.Enter;
    try
      I := IndiceDeSesion(Id);
      if I >= 0 then
        Nombre := GSesiones[I].Nombre;
    finally
      GIdentLock.Leave;
    end;
  end;
  // Una peticion HTTP sin sesion (sin cabecera Mcp-Session-Id y sin
  // initialize, como el sondeo server/discover, medido), o con una que no
  // esta en el registro, NO es el operador: la '' era la SUYA, y por HTTP eso
  // le dejaba saltarse el confinamiento y purgar la papelera de todos. V111
  // solo cerro la sesion con nombre vacio en BindSessionIdentity; esta es su
  // gemela sin sesion. La suya, unica, como una sesion sin nombre; nunca ''
  // (reservada para stdio, el operador). Un 400 aqui rompia server/discover
  // (David: "identidad propia, nunca el operador"; V159 de la 1.23.1).
  TCurrentAgent := NuncaElOperador(Nombre);
end;

procedure SetThreadIdentityByRequest(const AName: string);
begin
  TCurrentAgent := NuncaElOperador(NombreDeAgente(AName));
end;

procedure SetThreadIdentity(const AName: string);
begin
  TCurrentAgent := NombreDeAgente(AName);
end;

procedure ClearThreadIdentity;
begin
  TCurrentAgent := '';
end;

function CurrentAgent: string;
begin
  Result := TCurrentAgent;
end;

function AgenteDeLaLlamada(const AExplicito: string): string;
begin
  Result := SlugDeAgente(AExplicito);
  // ...o el que DECLARO su cliente: la identidad propia de una sesion sin
  // nombre (o de cada peticion sin nombre del protocolo sin saludo) no es un
  // nombre suyo, y daria una carpeta de informes por sesion
  if (Result = '') and not EsIdentidadPropia(TCurrentAgent) then
    Result := SlugDeAgente(TCurrentAgent);
end;

function LlamadaDelHilo: TLlamadaDelHilo;
begin
  Result.Agente := TCurrentAgent;
  PeticionDelHilo(Result.WorkspaceIx, Result.SoloLectura);
end;

procedure PonLlamadaDelHilo(const ALlamada: TLlamadaDelHilo);
begin
  TCurrentAgent := ALlamada.Agente;
  SetRequestWorkspace(ALlamada.WorkspaceIx);
  SetRequestReadOnly(ALlamada.SoloLectura);
end;

function EsDelAgente(const ANombre: string): Boolean;
begin
  Result := (TCurrentAgent <> '') and SameText(ANombre, TCurrentAgent);
end;

function EsDeOtroAgente(const ADueno: string): Boolean;
begin
  Result := (TCurrentAgent <> '') and (ADueno <> '') and not EsDelAgente(ADueno);
end;

function EsPeticionSuelta(const AAgente: string): Boolean;
begin
  Result := EsIdentidadPropia(AAgente);
  if not Result then
    Exit;
  GIdentLock.Enter;
  try
    for var S in GSesiones do
      if SameText(S.Nombre, AAgente) then
        Exit(False);
  finally
    GIdentLock.Leave;
  end;
end;

initialization
  GIdentLock := TCriticalSection.Create;
  GSesiones := TList<TSesion>.Create;
  GCaducadas := TStringList.Create;

finalization

  GSesiones.Free;
  GCaducadas.Free;
  GIdentLock.Free;

end.