unit Bat.Progreso1291;

{ El latido de una llamada larga: notifications/progress mientras dura (F8 de la 1.29.1).

  Medido el 9-nov-2026 (P1 de plan-1-29-1): Claude Code (app y CLI) abandona una llamada tras 300 s sin
  noticias y opencode tras 60, y un notifications/progress con el progressToken de la llamada les reinicia la
  cuenta. Hasta la 1.29 el servidor no mandaba ninguno. Ahora, una llamada que pidio progreso y sigue en
  marcha manda uno cada ProgressSeconds (Lsp.Progreso), por stdio como una linea mas y por HTTP abriendo el
  stream de la respuesta (text/event-stream, chunked) cuando hay el primero; la que acaba antes sale como
  siempre.

  La llamada larga: delphi_db contra 192.0.2.1 (TEST-NET, no existe), que tarda los 12 s del plazo de
  conexion y contesta DB-007; con DELPHI_MCP_PROGRESS_SECONDS=2 caben varios latidos. Necesita las DLL de
  PostgreSQL de produccion (sin ellas, la bateria termina sin checks y lo dice).

    L1 stdio con progressToken: latidos antes de la respuesta, con SU token, progreso creciente, SYS-040 y
       el nombre de la tool; luego la respuesta (DB-007)
    L2 stdio sin progressToken: ningun latido
    L3 stdio, una llamada rapida con token: ningun latido
    L4 stdio con ProgressSeconds=0: ningun latido
    H1 HTTP moderno aceptando un stream: text/event-stream en trozos, latidos con su token y la respuesta como
       ultimo evento
    H2 HTTP moderno aceptando solo JSON: la respuesta JSON de siempre, sin latidos
    H3 HTTP con sesion (SSE): latidos y la respuesta en el mismo stream
    H4 HTTP moderno, una llamada rapida con token: application/json como antes (no se abre el stream)
    H5 un cliente que se va a mitad del stream: el servidor sigue contestando a la siguiente
    R1 (A22) ...y la respuesta que no le llego queda en SU buzon (messages\<workspace>\<agente>), una vez
    R2 ...la siguiente respuesta de ese agente avisa de que hay correo (MESSAGES_PENDING)
    R3 ...y delphi_messages la entrega: SYS-041, la tool y su respuesta tal como habria llegado
    R4 las llamadas cuyo cliente se quedo (H1, H3) no dejan nada en el buzon
    R5 (test completo de Hermes, 10-nov) la nota de R2 lleva la llamada que lo lee CON su agent=, y delphi_messages
       con OTRO agent= (el suyo propio, como el de Hermes) dice su buzon vacio Y la nota del correo del saludo; el
       correo sigue alli (decia "No messages" con el correo en el otro buzon)
    C1 (A22, medido con Hermes el 9-nov: corta a los 300 s, manda notifications/cancelled con el id y NO
       cuelga) un cliente con stream manda su cancelled por otra peticion y sigue leyendo: su respuesta le
       llega igual Y queda en su buzon, una vez (hasta esto se perdia: el latido seguia llegando)
    C2 ...lo mismo con un cliente de JSON a secas (sin latido)
    C3 un cancelled con un id que no esta en vuelo no deja nada
    C4 cancelled y luego cuelga: en el buzon UNA vez (el procesador la dejo; el transporte, que tampoco puede
       escribirla, no la deja otra vez)
    C5 (medido con Hermes en la VM el 10-nov) con otro mensaje ya esperando, la respuesta que se deja en el
       buzon no lleva la nota PENDING MESSAGES: quien la lee la recibe con el otro, y la cuenta ya no es
       verdad. En prosa (la negativa de la base), la linea de detras
    C6 ...y en JSON (un delphi_test cortado, como el de Hermes), el campo mailbox
    C7 (revisor de la 1.29.1) por STDIO, el cancelled que llega con la llamada en marcha la da por perdida
       y su respuesta queda en el buzon (stdio leia la linea siguiente al acabar la llamada: no casaba)
    C8 sin sesion, el cancelled de un agente no marca la llamada de otro agente con el mismo id (cada uno
       numera los suyos): su buzon, vacio

  De tests\python\test_progreso_1291.py. }

interface

implementation

uses
  Bat.Web, System.SysUtils, System.JSON, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;


type
  TProgreso1291 = class(TPrueba)
  strict private
    Srvdir, Suyo: string; // la del servidor, y el buzon del agente 'progreso'
    Puerto: Integer;
    function PorStdio(ACliente: TStdio; AId: Integer; AParams: TJSONObject; out ALatidos: TArray<string>): string;
    function Cuerpo(AId: Integer; AParams: TJSONObject; const ANombre: string = 'progreso'): string;
    function Pide(AId: Integer; AParams: TJSONObject; const AAcepta: string = ACEPTA_STREAMABLE; const ANombre: string = 'progreso'):
      TRespuestaHttp;
    function Cancela(AId: Integer; const ANombre: string = 'progreso'): Integer;
    function EnElBuzon(const AAgente: string = 'progreso'): TArray<string>;
    procedure Vacia;
    procedure LosDeStdio;
    procedure ElCanceladoPorStdio;
    procedure LosDeHttp;
    procedure SeVaAMitad;
    procedure LosCancelados;
    procedure CanceladoYColgado;
    procedure ConCorreoEsperando;
    procedure DosConElMismoId;
    function Cortada(AParams: TJSONObject; AId: Integer; AEspera: Double; out ALlego: string): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

const
  PROD_LIB = 'C:\Delphi-mcp-Server\drivers\PG\lib';
  TOKEN = 'progreso-1291-0123456789abcdef';

function TProgreso1291.SitioDelExe: string;
begin
  Result := 'srv';
end;

{ La llamada larga e inofensiva: las tablas de una base que no contesta (TEST-NET). Y una que contesta al momento. ALatido, su token de
  progreso; nil, ninguno. }
function Larga_(ALatido: TJSONValue = nil): TJSONObject;
begin
  Result := Obj(['name', 'delphi_db', 'arguments', Obj(['command', 'tables', 'db', 'p/pg'])]);
  if ALatido <> nil then
    Result.AddPair('_meta', Obj(['progressToken', ALatido]));
end;

function Rapida(ALatido: TJSONValue = nil): TJSONObject;
begin
  Result := Obj(['name', 'delphi_workspace', 'arguments', Obj([])]);
  if ALatido <> nil then
    Result.AddPair('_meta', Obj(['progressToken', ALatido]));
end;

function T_(const S: string): TJSONValue;
begin
  Result := TJSONString.Create(S);
end;

{ La de una base que no contesta: DB-007 (el plazo del servidor) o DB-009 (el de libpq, que vence antes). }
function DeSiempre(const T: string): Boolean;
begin
  Result := Es(T, SR_DB_NO_RESPONDE_FMT) or Es(T, SR_DB_NO_ABRE_FMT);
end;

{ Todos con SU token, progreso estrictamente creciente, SYS-040 y el nombre de la tool. }
function BienFormados(const ALatidos: TArray<string>; const AToken: string): Boolean;
begin
  Result := ALatidos <> nil;
  var Anterior := -1.0;
  for var L in ALatidos do
  begin
    var P := TJson.De(L)['params'];
    var Van := if P['progress'].Hay and not P['progress'].EsTexto then Flotante(P['progress'].Txt) else -1.0;
    Result := Result and (P['progressToken'].Txt = AToken) and (Van > Anterior) and Es(P['message'].Txt, SN_SYS_SIGUE_EN_MARCHA_FMT) and
      P['message'].Txt.Contains('delphi_db');
    Anterior := Van;
  end;
end;

{ De los mensajes de una respuesta: los latidos, y el de ese id ('' si no esta). }
function Latidos(const R: TRespuestaHttp): TArray<string>;
begin
  Result := LosQue(MensajesDe(R.Cuerpo), function(const M: string): Boolean
    begin
      Result := TJson.De(M)['method'].Txt = 'notifications/progress';
    end);
end;

function ElDe(const R: TRespuestaHttp; AId: Integer): string;
begin
  Result := Primero(MensajesDe(R.Cuerpo), function(const M: string): Boolean
    begin
      Result := TJson.De(M)['id'].Num = AId;
    end);
end;

{ Lo que contesta la tool en ese mensaje. }
function SuTexto(const AMensaje: string): string;
begin
  Result := if AMensaje <> '' then TextoDe(TJson.De(AMensaje)) else '';
end;

function TProgreso1291.PorStdio(ACliente: TStdio; AId: Integer; AParams: TJSONObject; out ALatidos: TArray<string>): string;
begin
  ACliente.Di(EnJson(Obj(['jsonrpc', '2.0', 'id', AId, 'method', 'tools/call', 'params', AParams])));
  Result := ACliente.Espera(AId, 60, ALatidos);
end;

function TProgreso1291.Cuerpo(AId: Integer; AParams: TJSONObject; const ANombre: string): string;
begin
  Result := EnJson(Obj(['jsonrpc', '2.0', 'id', AId, 'method', 'tools/call', 'params', ParamsModernos(AParams, ANombre)]));
end;

{ Una llamada del protocolo moderno, sin sesion, con ESE id. }
function TProgreso1291.Pide(AId: Integer; AParams: TJSONObject; const AAcepta, ANombre: string): TRespuestaHttp;
begin
  var Tool := AParams.GetValue<string>('name');
  Result := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Puerto]), Cuerpo(AId, AParams, ANombre), TOKEN, '', AAcepta, 240,
    ['MCP-Protocol-Version: ' + PROTOCOLO_MODERNO, 'Mcp-Method: tools/call', 'Mcp-Name: ' + Tool]);
end;

{ El cliente avisa de que deja de esperar, como Hermes: el estado con que se lo toman. }
function TProgreso1291.Cancela(AId: Integer; const ANombre: string): Integer;
begin
  Result := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Puerto]), EnJson(Obj(['jsonrpc', '2.0', 'method', 'notifications/cancelled', 'params',
    ParamsModernos(Obj(['requestId', AId, 'reason', 'timed out']), ANombre)])), TOKEN, '', ACEPTA_STREAMABLE, 30, ['MCP-Protocol-Version: ' +
    PROTOCOLO_MODERNO, 'Mcp-Method: notifications/cancelled']).Codigo;
end;

function TProgreso1291.EnElBuzon(const AAgente: string): TArray<string>;
begin
  Result := Ficheros(Srvdir + '\messages\Workspace.P\' + AAgente, '*.md');
end;

procedure TProgreso1291.Vacia;
begin
  for var F in EnElBuzon do
    Borra(F);
end;

procedure TProgreso1291.LosDeStdio;
var
  Lat: TArray<string>;
begin
  var S := Arranca(['DELPHI_MCP_DB_PROJECTS=p', 'DELPHI_MCP_TOKEN=' + TOKEN, 'DELPHI_MCP_PROGRESS_SECONDS=2'], 90, '', '', 'progreso');
  var R := PorStdio(S, 901, Larga_(T_('tok-s')), Lat);
  Check('L1 stdio con token: latidos (>= 3) antes de la respuesta', (Length(Lat) >= 3) and (R <> ''), Dice([Length(Lat), Copy(R, 1, 200)]));
  Check('L1 ...con su token, progreso creciente, SYS-040 y el nombre de la tool', BienFormados(Lat, 'tok-s'), Junta(Copy(Lat, 0, 3)));
  Check('L1 ...y la respuesta es la de siempre (DB-007 o DB-009)', DeSiempre(SuTexto(R)), Copy(SuTexto(R), 1, 300));
  R := PorStdio(S, 902, Larga_, Lat);
  Check('L2 stdio sin progressToken: ningun latido', (Lat = nil) and (R <> ''), Dice([Length(Lat), Copy(R, 1, 200)]));
  R := PorStdio(S, 903, Rapida(TJSONNumber.Create(7)), Lat);
  Check('L3 stdio, una llamada rapida con token: ningun latido', (Lat = nil) and (R <> ''), Dice([Length(Lat), Copy(R, 1, 200)]));
  Cierra(Srv);
  S := Arranca(['DELPHI_MCP_DB_PROJECTS=p', 'DELPHI_MCP_TOKEN=' + TOKEN, 'DELPHI_MCP_PROGRESS_SECONDS=0'], 90, '', '', 'progreso');
  R := PorStdio(S, 904, Larga_(T_('tok-0')), Lat);
  Check('L4 stdio con ProgressSeconds=0: ningun latido', (Lat = nil) and (R <> ''), Dice([Length(Lat), Copy(R, 1, 200)]));
  Cierra(Srv);
end;

{ C7: por stdio, el cancelled a mitad de la llamada. }
procedure TProgreso1291.ElCanceladoPorStdio;
var
  Lat: TArray<string>;
begin
  for var F in Ficheros(Srvdir + '\messages', '*answer-delphi-db*.md', True) do
    Borra(F);
  var S := Arranca(['DELPHI_MCP_DB_PROJECTS=p', 'DELPHI_MCP_TOKEN=' + TOKEN, 'DELPHI_MCP_PROGRESS_SECONDS=2'], 90, '', '', 'progreso');
  S.Di(Cuerpo(931, Larga_, 'stdio-c7'));
  Sleep(4000);
  S.Di(EnJson(Obj(['jsonrpc', '2.0', 'method', 'notifications/cancelled', 'params', ParamsModernos(Obj(['requestId', 931, 'reason',
    'timed out']), 'stdio-c7')])));
  var R := S.Espera(931, 60, Lat);
  Sleep(1000);
  var Dejados_ := Ficheros(Srvdir + '\messages', '*answer-delphi-db*.md', True);
  Check('C7 stdio: el cancelled con la llamada en marcha deja su respuesta en el buzon, una vez (ROJO: stdio lo leia al acabar)', (R <> '') and
    (Length(Dejados_) = 1) and Dejados_[0].Contains('stdio-c7'), Dice([Copy(R, 1, 200), Junta(Dejados_)]));
  Cierra(Srv);
  for var F in Dejados_ do
    Borra(F);
end;

procedure TProgreso1291.LosDeHttp;
begin
  var R := Pide(911, Larga_(T_('tok-h')));
  Check('H1 HTTP moderno con stream: text/event-stream en trozos', (R.Codigo = 200) and R.Cabecera('Content-Type').Contains('text/event-stream') and
    SameText(R.Cabecera('Transfer-Encoding'), 'chunked'), R.Codigo.ToString + ' ' + R.Cabeceras);
  var Ms := MensajesDe(R.Cuerpo);
  var Lat := Latidos(R);
  var Fin := ElDe(R, 911);
  Check('H1 ...latidos (>= 3) bien formados y la respuesta como ULTIMO evento', (Length(Lat) >= 3) and BienFormados(Lat, 'tok-h') and
    (Fin <> '') and (Ms[High(Ms)] = Fin) and DeSiempre(SuTexto(Fin)), Dice([Length(Lat), Cola(R.Cuerpo, 300)]));
  R := Pide(912, Larga_(T_('tok-j')), 'application/json');
  Check('H2 HTTP moderno aceptando solo JSON: la respuesta JSON de siempre, sin latidos', (R.Codigo = 200) and
    R.Cabecera('Content-Type').Contains('application/json') and (Latidos(R) = nil) and (ElDe(R, 912) <> ''), Dice([R.Codigo, Copy(R.Cuerpo, 1,
    300)]));
  R := Pide(913, Rapida(T_('tok-r')));
  Check('H4 HTTP moderno, una llamada rapida con token: application/json como antes', (R.Codigo = 200) and
    R.Cabecera('Content-Type').Contains('application/json') and (ElDe(R, 913) <> ''), Dice([R.Codigo, R.Cabeceras, Copy(R.Cuerpo, 1, 200)]));
  // H3: con sesion, por la ruta SSE
  var Cli := Cliente(Puerto, TOKEN, 90, 'progreso');
  R := PostSuelto(Cli.Url, EnJson(Obj(['jsonrpc', '2.0', 'id', 914, 'method', 'tools/call', 'params', Larga_(T_('tok-ss'))])), TOKEN, Cli.Sesion,
    ACEPTA_STREAMABLE, 90);
  Ms := MensajesDe(R.Cuerpo);
  Lat := Latidos(R);
  Check('H3 HTTP con sesion: latidos y la respuesta en el mismo stream', (R.Codigo = 200) and (Length(Lat) >= 3) and BienFormados(Lat,
    'tok-ss') and (TJson.De(Ms[High(Ms)])['id'].Num = 914), Dice([R.Codigo, Length(Lat), Cola(R.Cuerpo, 300)]));
  Check('R4 las llamadas cuyo cliente se quedo no dejan nada en el buzon', EnElBuzon = nil, Junta(EnElBuzon));
end;

{ La peticion de una llamada larga, escrita a mano, para un cliente que se va a mitad. }
function AMano(APuerto: Integer; const ACuerpo: string): string;
begin
  var B := AUtf8(ACuerpo);
  Result := Format('POST /mcp HTTP/1.1'#13#10'Host: 127.0.0.1:%d'#13#10'MCP-Protocol-Version: %s'#13#10'Mcp-Method: tools/call'#13#10 +
    'Mcp-Name: delphi_db'#13#10'Content-Type: application/json'#13#10'Accept: %s'#13#10'Authorization: Bearer %s'#13#10 +
    'Content-Length: %d'#13#10#13#10, [APuerto, PROTOCOLO_MODERNO, ACEPTA_STREAMABLE, TOKEN, Length(B)]) + B;
end;

procedure TProgreso1291.SeVaAMitad;
begin
  // H5: el cliente se va tras el primer latido
  var C := TClienteCrudo.Create(Puerto, AMano(Puerto, Cuerpo(915, Larga_(T_('tok-x')))));
  var Dijo := C.LeeHasta('notifications/progress');
  C.Free;
  var R := Pide(916, Rapida);
  Check('H5 un cliente que se va a mitad del stream: el servidor contesta a la siguiente', Dijo.StartsWith('HTTP/1.1 200') and
    Dijo.Contains('notifications/progress') and (R.Codigo = 200) and (ElDe(R, 916) <> ''), Dice([Copy(Dijo, 1, 200), R.Codigo,
    Copy(R.Cuerpo, 1, 200)]));
  // la llamada abandonada acaba sola (los 10-12 s de la base que no contesta)
  var Hasta := Segundos + 40;
  while (EnElBuzon = nil) and (Segundos < Hasta) do
    Sleep(1000);
  Sleep(1000);
  var Dejados_ := EnElBuzon;
  Check('R1 la respuesta que no llego queda en SU buzon, una vez', (Length(Dejados_) = 1) and Dejados_[0].Contains('delphi-db'),
    Junta(Dejados_));
  R := Pide(917, Rapida);
  Check('R2 la siguiente respuesta de ese agente avisa de que hay correo', Es(R.Cuerpo, SN_MESSAGES_PENDING_FMT), Cola(R.Cuerpo, 300));
  Check('R5 ...con la llamada exacta que lo lee, su agent= incluido (decia command=read a secas). ROJO contra c11bcc4e',
    R.Cuerpo.Contains('delphi_messages command=read agent=progreso'), Cola(R.Cuerpo, 300));
  var Otro := SuTexto(ElDe(Pide(919, Obj(['name', 'delphi_messages', 'arguments', Obj(['command', 'read', 'agent', 'otro-nombre'])])), 919));
  Check('R5 delphi_messages con OTRO agent=: su buzon vacio Y la nota del correo del saludo con su llamada, y el correo sigue alli. ROJO contra ' +
    'c11bcc4e', Es(Otro, SN_MESSAGES_NONE_FMT) and Es(Otro, SN_MESSAGES_PENDING_FMT) and Otro.Contains('agent=progreso') and
    (Length(EnElBuzon) = 1), Dice([Cola(Otro, 400), Junta(EnElBuzon)]));
  var Leido := SuTexto(ElDe(Pide(918, Obj(['name', 'delphi_messages', 'arguments', Obj(['command', 'read'])])), 918));
  Check('R3 delphi_messages la entrega: SYS-041, la tool y su respuesta tal como habria llegado', Es(Leido, SN_SYS_RESPUESTA_PERDIDA_FMT) and
    Leido.Contains('delphi_db') and DeSiempre(Leido) and (EnElBuzon = nil), Dice([Copy(Leido, 1, 500), Junta(EnElBuzon)]));
end;

procedure TProgreso1291.LosCancelados;
var
  R: TRespuestaHttp;
begin
  // C: el cliente que avisa de que deja de esperar (notifications/cancelled), como Hermes
  for var ConStream in [True, False] do
  begin
    Vacia;
    var Id := if ConStream then 921 else 922;
    var Hilo := EnHilo(procedure
      begin
        R := if ConStream then Pide(Id, Larga_(T_('tok-c'))) else Pide(Id, Larga_, 'application/json');
      end);
    Hilo.Start;
    Sleep(4000);
    var Estado := Cancela(Id);
    Hilo.Espera(60);
    var Fin := SuTexto(ElDe(R, Id));
    Sleep(1000);
    var Dejados_ := Cada(EnElBuzon, function(F: string): string
      begin
        Result := TalCual(F);
      end);
    Check(Format('%s: el cancelled (202) deja su respuesta en el buzon, una vez, y al cliente le llega igual', [if ConStream then
      'C1 con stream' else 'C2 JSON a secas']), (Estado = 202) and DeSiempre(Fin) and (Length(Dejados_) = 1) and Es(Dejados_[0],
      SN_SYS_RESPUESTA_PERDIDA_FMT) and Dejados_[0].Contains('delphi_db'), Dice([Estado, Copy(Fin, 1, 200), Copy(Junta(Dejados_), 1, 300)]));
  end;
  Vacia;
  var Estado := Cancela(999);
  Sleep(1000);
  Check('C3 un cancelled con un id que no esta en vuelo no deja nada', (Estado = 202) and (EnElBuzon = nil), Dice([Estado, Junta(EnElBuzon)]));
end;

{ C4: cancelled tras el primer latido, y cuelga. Con RST: tras un cierre normal la primera escritura a ese socket suele entrar, el transporte
  no fallaba y la guarda de "una vez" (GDejada) no se ejercitaba - el revisor de la 1.29.1: C4 pasaba tambien sin ella. }
procedure TProgreso1291.CanceladoYColgado;
const
  PERDIDO = 'SSE stream lost before its answer';
begin
  var Antes := Length(RegistroDelServidor(Srvdir + '\logs'));
  var C := TClienteCrudo.Create(Puerto, AMano(Puerto, Cuerpo(924, Larga_(T_('tok-c4')))));
  var Dijo := C.LeeHasta('notifications/progress');
  var Estado := Cancela(924);
  C.Cuelga(True);
  C.Free;
  var Hasta := Segundos + 40;
  var Nuevo := '';
  while not Nuevo.Contains(PERDIDO) and (Segundos < Hasta) do
  begin
    Sleep(1000);
    Nuevo := RegistroDelServidor(Srvdir + '\logs').Substring(Antes);
  end;
  Sleep(3000);
  Check('C4 (preparacion) el transporte tampoco pudo escribirla: la segunda vez que se intenta dejar', Nuevo.Contains(PERDIDO), Cola(Nuevo,
    400));
  Check('C4 cancelled y luego cuelga: en el buzon UNA vez', Dijo.Contains('notifications/progress') and (Estado = 202) and
    (Length(EnElBuzon) = 1), Dice([Copy(Dijo, 1, 200), Estado, Junta(EnElBuzon)]));
  Vacia;
end;

{ Una llamada JSON cancelada a esos segundos: el texto de lo que dejo en el buzon -UNA: dos serian la misma respuesta dejada dos veces-, y lo
  que le llego al cliente. }
function TProgreso1291.Cortada(AParams: TJSONObject; AId: Integer; AEspera: Double; out ALlego: string): string;
var
  R: TRespuestaHttp;
begin
  var Antes := EnElBuzon;
  var Hilo := EnHilo(procedure
    begin
      R := Pide(AId, AParams, 'application/json');
    end);
  Hilo.Start;
  Sleep(Round(AEspera * 1000));
  Cancela(AId);
  Hilo.Espera(240);
  Sleep(1000);
  ALlego := R.Cuerpo;
  var Nuevos := Menos(EnElBuzon, Antes);
  Result := if Length(Nuevos) = 1 then TalCual(Nuevos[0]) else 'DEJADOS: ' + Length(Nuevos).ToString;
end;

procedure TProgreso1291.ConCorreoEsperando;
var
  Llego: string;
begin
  // C5 y C6: con un mensaje del operador ya esperando en el buzon
  CreaCarpeta(Suyo);
  EscribeCrudo(Suyo + '\20261110-000000-del-operador.md', 'hola'#10);
  var Dejado := Cortada(Larga_, 925, 4, Llego);
  Check('C5 con otro mensaje esperando, la respuesta (prosa) que se deja en el buzon no lleva PENDING MESSAGES', Es(Dejado,
    SN_SYS_RESPUESTA_PERDIDA_FMT) and DeSiempre(Dejado) and not Es(Dejado, SN_MESSAGES_PENDING_FMT), Cola(Dejado, 400));
  var Proy := Jaula + '\C6';
  Pide(926, Obj(['name', 'delphi_create', 'arguments', Obj(['kind', 'project-test', 'name', 'C6', 'dir', Proy])]), 'application/json');
  // que el test dure 8 s (el esqueleto acaba en menos de 3 con su build): el corte llega con el en marcha
  var U := Crudo(Proy + '\UC6.pas');
  U := StringReplace(U, '  DUnitX.TestFramework;', '  DUnitX.TestFramework, System.SysUtils;', []);
  EscribeCrudo(Proy + '\UC6.pas', StringReplace(U, '  Assert.AreEqual(', '  Sleep(8000);'#13#10'  Assert.AreEqual(', []));
  Dejado := Cortada(Obj(['name', 'delphi_test', 'arguments', Obj(['command', 'run', 'project', Proy + '\C6.dproj'])]), 927, 4, Llego);
  Check('C6 ...y en JSON (un delphi_test cortado): sin el campo mailbox', Es(Dejado, SN_SYS_RESPUESTA_PERDIDA_FMT) and
    Dejado.Contains('{') and Dejado.Substring(Dejado.IndexOf('{')).Contains('"verdictFrom"') and not Dejado.Contains('"mailbox"') and not Es(Dejado, SN_MESSAGES_PENDING_FMT),
    Dice(['buzon: ' + Cola(Dejado, 300), 'cliente: ' + Cola(Llego, 300)]));
  Vacia;
end;

{ C8: sin sesion, dos agentes con el mismo token y el MISMO id; el cancelled de uno. }
procedure TProgreso1291.DosConElMismoId;
var
  Dicen: TArray<string>;
begin
  SetLength(Dicen, 2);
  var Quienes: TArray<string> := ['agente-c8a', 'agente-c8b'];
  var Hilos := EnHilos(2, procedure(I: Integer)
    begin
      Dicen[I] := Pide(941, Larga_, 'application/json', Quienes[I]).Cuerpo;
    end);
  for var H in Hilos do
    H.Start;
  Sleep(4000);
  var Estado := Cancela(941, Quienes[0]);
  for var H in Hilos do
    H.Espera(60);
  Sleep(1000);
  Check('C8 sin sesion: el cancelled de un agente deja SU respuesta y no la del otro con el mismo id (ROJO: la de los dos)', (Estado = 202) and
    (Length(EnElBuzon(Quienes[0])) = 1) and (EnElBuzon(Quienes[1]) = nil) and
    // ...y la del otro le llega a el, entera: negada al momento, su buzon tambien estaria vacio
    DeSiempre(Dicen[1]), Dice([Estado, Junta(EnElBuzon(Quienes[0])), Junta(EnElBuzon(Quienes[1])), Copy(Dicen[1], 1, 300)]));
end;

procedure TProgreso1291.Mide;
begin
  if not TFile.Exists(PROD_LIB + '\libpq.dll') then
    NoMide('sin las DLL de PostgreSQL de produccion en esta maquina no hay llamada larga inofensiva');
  Srvdir := ExtractFileDir(Exe);
  Suyo := Srvdir + '\messages\Workspace.P\progreso';
  CreaCarpeta(Srvdir + '\drivers\PG\lib');
  for var F in Ficheros(PROD_LIB, '*') do
    TFile.Copy(F, Srvdir + '\drivers\PG\lib\' + ExtractFileName(F));
  CreaCarpeta(Srvdir + '\connections\databases');
  EscribeCrudo(Srvdir + '\connections\databases\db-connections.json', EnJson(Obj(['db-connections', Obj(['projects', Obj(['p', Obj([
    'databases', Obj(['pg', Obj(['server', '192.0.2.1', 'database', 'inventada', 'user', 'nadie', 'password', 'x1', 'engine', 'PG',
    'provider', 'FIREDAC', 'access', 'read'])])])])])])));
  LosDeStdio;
  ElCanceladoPorStdio;
  // ---- HTTP: un workspace con su token, como las demas baterias HTTP (AllowTests: C6 corre un delphi_test)
  EscribeDos(Srvdir + '\settings.ini', Format('[Workspace.P]'#10'Token=%s'#10'Roots=%s'#10'DbAllowedProjects=p'#10'AllowTests=1'#10, [TOKEN,
    Jaula]));
  Puerto := PuertoLibre;
  var Proc := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1', 'DELPHI_MCP_PROGRESS_SECONDS=2']);
  LosDeHttp;
  SeVaAMitad;
  LosCancelados;
  CanceladoYColgado;
  ConCorreoEsperando;
  DosConElMismoId;
  Para(Proc);
end;

initialization
  Apunta('progreso_1291', 'el latido de una llamada larga (1.29.1)', TProgreso1291);

end.
