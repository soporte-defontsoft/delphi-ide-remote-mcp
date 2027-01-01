unit Bat.Tareas139;

{ M1 de la 1.39: las tareas del protocolo 2026-07-28 (la extension io.modelcontextprotocol/tasks).

  Una llamada que pasa de TaskSeconds se contesta con una tarea A QUIEN LAS OFRECE EN ESA PETICION; el trabajo sigue y el
  resultado se recoge con tasks/get. A los demas, lo de siempre (David, 26-dic-2026: "tenemos que mantener la
  retrocompatibilidad con clientes que no"). La llamada larga es un test-connection contra el paclient de mentira de la
  casa, que no se rinde hasta que la bateria lo suelta: lo que se mide son sucesos, no segundos.

    D1 server/discover anuncia la extension; D2 con TaskSeconds=0, no
    T1 la llamada larga vuelve con la herramienta AUN en marcha: una tarea con todos sus campos, tras los latidos, y la
       conexion se cierra
    T2 tasks/get en marcha: working, con SYS-040 y la herramienta; T3 al acabar: completed, con la respuesta entera
    T4 un taskId inventado, y el de OTRO workspace: -32602 y SYS-051, la misma negativa
    T5 tasks/get de quien no ofrece la extension en esa peticion: -32021 con lo que falta
    T6 tasks/cancel: contesta en vacio, la tarea dice que corre hasta el final (SYS-053) y su respuesta va al buzon
    T7 una llamada corta de quien las ofrece: la respuesta de siempre
    T8 delphi_desktop no se hace tarea: cada gesto depende del anterior
    R  la misma llamada larga, de quien no las ofrece: su respuesta entera, y ninguna tarea
       R1 protocolo nuevo sin la extension (Hermes, opencode)  R2 con sesion (el protocolo de antes), aunque la nombre
       R3 ofreciendolas pero aceptando solo JSON               R4 por stdio, ofreciendolas
       R5 ofreciendolas, con TaskSeconds=0

  De tests\python\test_tareas_139.py. }

interface

implementation

uses
  System.JSON, System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'tareas-139-uno';
  TOKEN2 = 'tareas-139-dos';
  EXTENSION = 'io.modelcontextprotocol/tasks';
  OFRECE = '{"extensions": {"' + EXTENSION + '": {}}}';

type
  TManda = reference to function: TArray<string>;
  TTareas139 = class(TPrueba)
  strict private
    Srvdir, Scratch, Registro, Host, Ad, Stub: string;
    Puerto: Integer;
    Proc: TServidorHttp;
    function Entorno_(const ATarea: string): TArray<string>;
    procedure Levanta(const ATarea: string);
    function Pide(ACliente: TCliente; const AMetodo: string; AParams: TJSONObject; const AOfrece: string;
      const ACabeceras: TArray<string> = nil): TRespuestaHttp;
    function Tarea(const AMetodo, AId: string; const AOfrece: string = OFRECE; const AToken: string = TOKEN): TJson;
    procedure Retiene;
    procedure Suelta;
    function EsperaA(AQue: TFunc<Boolean>; ASegundos: Double = 60): Boolean;
    function EnMarcha: Integer;
    function LaDeSiempre(const AMensaje: string): Boolean;
    function ConLaLarga(AManda: TManda; out APronto: Boolean): TArray<string>;
    function LlamaLarga(ACliente: TCliente; const AOfrece: string; const ACabeceras: TArray<string> = nil): TManda;
    function Conexion(const AOfrece: string; out AMensaje: string): string;
    function Acabada(const AId: string): TJson;
    function Cartas: TArray<string>;
    procedure QuienLasOfrece;
    procedure LaCancelada;
    procedure LaConexion;
    procedure LoDeSiempre;
    procedure Apagadas;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TTareas139.SitioDelExe: string;
begin
  Result := 'srv';
end;

{ La llamada larga: probar la conexion con un PAServer que no contesta. }
function Larga_: TJSONObject;
begin
  Result := Obj(['name', 'delphi_paserver', 'arguments', Obj(['command', 'test-connection', 'profile', 'lento'])]);
end;

function EsAviso(const AMensaje: string): Boolean;
begin
  Result := TJson.De(AMensaje)['method'].Txt = 'notifications/progress';
end;

{ Lo que se guarda de una respuesta: sus mensajes, y delante su cabecera Content-Type y su conexion. }
function Guardada(const R: TRespuestaHttp): TArray<string>;
begin
  Result := [R.Cabecera('Content-Type'), R.Cabecera('Connection').ToLower] + MensajesDe(R.Cuerpo);
end;

function Ultimo(const A: TArray<string>): string;
begin
  Result := if A <> nil then A[High(A)] else '';
end;

function TTareas139.Entorno_(const ATarea: string): TArray<string>;
begin
  Result := ['DELPHI_MCP_BIND_IP=127.0.0.1', 'APPDATA=' + Ad, 'DELPHI_MCP_PACLIENT=' + Stub, 'MCP_STUB_SCRATCH=' + Scratch, 'MCP_STUB_LOG=' +
    Registro, 'DELPHI_MCP_TASK_SECONDS=' + ATarea, 'DELPHI_MCP_PROGRESS_SECONDS=1'];
end;

procedure TTareas139.Levanta(const ATarea: string);
begin
  Puerto := PuertoLibre;
  Proc := ArrancaHttp(Puerto, Entorno_(ATarea));
  Srv := Cliente(Puerto, TOKEN, 90, 'tareas');
end;

{ Un cliente del protocolo nuevo: lo que ofrece lo dice en cada peticion, como Claude Code. }
function TTareas139.Pide(ACliente: TCliente; const AMetodo: string; AParams: TJSONObject; const AOfrece: string;
  const ACabeceras: TArray<string>): TRespuestaHttp;
begin
  if AParams = nil then
    AParams := Obj([]);
  var Suyo := Obj([META_CAPACIDADES, TJSONObject.ParseJSONValue(AOfrece)]);
  if AMetodo = 'tools/call' then
    Anade(Suyo, ['progressToken', 'tok-' + Round(Segundos * 1000).ToString]);
  AParams.AddPair('_meta', Suyo);
  Result := Moderna(ACliente, AMetodo, AParams, 'tareas', PROTOCOLO_MODERNO, True, nil, ACabeceras, '', 90);
end;

function TTareas139.Tarea(const AMetodo, AId, AOfrece, AToken: string): TJson;
begin
  var C := if AToken = TOKEN then Srv else TCliente(Cliente(Puerto, AToken, 90, 'tareas'));
  Result := TJson.De(Ultimo(MensajesDe(Pide(C, AMetodo, Obj(['taskId', AId]), AOfrece, ['Mcp-Name: ' + AId]).Cuerpo)));
end;

{ El paclient de mentira no se rinde hasta Suelta. }
procedure TTareas139.Retiene;
begin
  if TFile.Exists(Scratch + '\_suelta_lento') then
    Borra(Scratch + '\_suelta_lento');
  EscribeCrudo(Scratch + '\_caido_lento', 'suelta');
end;

procedure TTareas139.Suelta;
begin
  EscribeCrudo(Scratch + '\_suelta_lento', 'x');
end;

function TTareas139.EsperaA(AQue: TFunc<Boolean>; ASegundos: Double): Boolean;
begin
  var Fin := Segundos + ASegundos;
  repeat
    if AQue() then
      Exit(True);
    Sleep(200);
  until Segundos > Fin;
  Result := False;
end;

{ Cuantas veces se ha lanzado el paclient. }
function TTareas139.EnMarcha: Integer;
begin
  Result := Length(LosQue(Lineas(TalCual(Registro)), function(const L: string): Boolean
    begin
      Result := L <> '';
    end));
end;

{ La respuesta de un test-connection contra un PAServer que no contesta, y no una tarea. }
function TTareas139.LaDeSiempre(const AMensaje: string): Boolean;
begin
  var M := TJson.De(AMensaje);
  var Tipo := M['result']['resultType'].Txt;
  Result := ((Tipo = '') or (Tipo = 'complete')) and M['result'].Hay and not M['result']['taskId'].Hay and TextoDe(M).Contains('E0003');
end;

{ Lo que da AManda con la llamada larga retenida, y soltada a los 2,5 s de estar en marcha (pasado TaskSeconds); y si volvio antes. }
function TTareas139.ConLaLarga(AManda: TManda; out APronto: Boolean): TArray<string>;
var
  Sale: TArray<string>;
begin
  Retiene;
  var Antes := EnMarcha;
  var H := EnHilo(procedure
    begin
      Sale := AManda();
    end);
  H.Start;
  EsperaA(function: Boolean
    begin
      Result := EnMarcha > Antes;
    end);
  APronto := H.Espera(2.5);
  Suelta;
  H.Espera(80);
  Result := Sale;
end;

function TTareas139.LlamaLarga(ACliente: TCliente; const AOfrece: string; const ACabeceras: TArray<string>): TManda;
begin
  Result := function: TArray<string>
    begin
      Result := Guardada(Pide(ACliente, 'tools/call', Larga_, AOfrece, ACabeceras));
    end;
end;

{ La cabecera Connection de la llamada larga, y su respuesta, de un cliente que la mantiene abierta. }
function TTareas139.Conexion(const AOfrece: string; out AMensaje: string): string;
var
  Pronto: Boolean;
begin
  var Sale := ConLaLarga(LlamaLarga(Srv, AOfrece), Pronto);
  AMensaje := Ultimo(Copy(Sale, 2));
  Result := if (Sale <> nil) and Alguno(Copy(Sale, 2), EsAviso) then Sale[1] else 'sin stream';
end;

{ tasks/get de esa tarea cuando ya no esta en marcha. }
function TTareas139.Acabada(const AId: string): TJson;
var
  G: TJson;
begin
  EsperaA(function: Boolean
    begin
      G := Tarea('tasks/get', AId);
      Result := G['result']['status'].Txt <> 'working';
    end);
  Result := G;
end;

function TTareas139.Cartas: TArray<string>;
begin
  Result := Ficheros(Srvdir + '\messages\Workspace.Uno\tareas', '*.md');
end;

{ ---- T: quien las ofrece }
procedure TTareas139.QuienLasOfrece;
begin
  Retiene;
  var T0 := Segundos;
  var Resp := Pide(Srv, 'tools/call', Larga_, OFRECE);
  var Tardo := Segundos - T0;
  var Ms := MensajesDe(Resp.Cuerpo);
  var R := TJson.De(Ultimo(Ms))['result'];
  var Tid := R['taskId'].Txt;
  Check('T1 la llamada larga vuelve con la herramienta aun en marcha: una tarea (ROJO con la 1.38: no volvia)', (Resp.Codigo = 200) and
    (R['resultType'].Txt = 'task') and (R['status'].Txt = 'working') and (Length(Tid) = 36) and not Existe(Scratch + '\_suelta_lento'),
    Dice([Resp.Codigo, Format('%.1f s', [Tardo]), Copy(Ultimo(Ms), 1, 400)]));
  const FECHA = '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d';
  // (Mensaje es el que lleva el id de la peticion)
  Check('T1 ...con los campos que pide la extension, y su id de peticion', TRegEx.IsMatch(R['createdAt'].Txt, FECHA) and
    TRegEx.IsMatch(R['lastUpdatedAt'].Txt, FECHA) and R.Trae('ttlMs') and R['pollIntervalMs'].EsEntero and (Resp.Mensaje <> '') and
    (Resp.Mensaje = Ultimo(Ms)), R.Txt);
  Check('T1 ...detras de los avisos de progreso, en el mismo stream', Alguno(Ms, EsAviso) and not EsAviso(Ultimo(Ms)), Length(Ms).ToString);
  var G := Tarea('tasks/get', Tid);
  R := G['result'];
  var Lleva := TRegEx.Match(R['statusMessage'].Txt, '\(([\d.]+) s\)');
  Check('T2 tasks/get en marcha: working, con lo que lleva y la herramienta', (R['resultType'].Txt = 'complete') and
    (R['status'].Txt = 'working') and not R['result'].Hay and Es(R['statusMessage'].Txt, SN_SYS_SIGUE_EN_MARCHA_FMT) and
    R['statusMessage'].Txt.Contains('delphi_paserver') and
    // los segundos de la LLAMADA: con Claude Code de verdad volvian a empezar de cero al abrirse la tarea
    Lleva.Success and (Flotante(Lleva.Groups[1].Value) >= 1.5), G.Txt);
  var Inventado := Tarea('tasks/get', '00000000-0000-4000-8000-000000000000');
  Check('T4 un taskId inventado: -32602 y SYS-051', (Inventado['error']['code'].Num = -32602) and Es(Inventado['error']['message'].Txt,
    SR_SYS_TAREA_NO_EXISTE_FMT), Inventado.Txt);
  var Ajena := Tarea('tasks/get', Tid, OFRECE, TOKEN2);
  Check('T4 la tarea de otro workspace: -32602 y SYS-051', (Ajena['error']['code'].Num = -32602) and Es(Ajena['error']['message'].Txt,
    SR_SYS_TAREA_NO_EXISTE_FMT), Ajena.Txt);
  var E := Tarea('tasks/get', Tid, '{}')['error'];
  Check('T5 tasks/get de quien no ofrece la extension en esa peticion: -32021 y lo que falta', (E['code'].Num = -32021) and
    MismoJson(E['data']['requiredCapabilities'], TJson.De(OFRECE)) and Es(E['message'].Txt, SR_SYS_TAREAS_SIN_OFRECER_FMT), E.Txt);
  Suelta;
  G := Acabada(Tid);
  R := G['result'];
  Check('T3 al acabar: completed, con la respuesta entera dentro', (R['status'].Txt = 'completed') and LaDeSiempre(EnJson(Obj(['result',
    R['result'].Copia]))), Copy(G.Txt, 1, 500));
  Check('T3 ...y se puede volver a pedir', Tarea('tasks/get', Tid)['result']['status'].Txt = 'completed');
end;

procedure TTareas139.LaCancelada;
begin
  Retiene;
  var Tid := TJson.De(Ultimo(MensajesDe(Pide(Srv, 'tools/call', Larga_, OFRECE).Cuerpo)))['result']['taskId'].Txt;
  var M := Tarea('tasks/cancel', Tid);
  Check('T6 tasks/cancel contesta en vacio', (M['result']['resultType'].Txt = 'complete') and not M['result']['status'].Hay and
    not M['error'].Hay, M.Txt);
  var R := Tarea('tasks/get', Tid)['result'];
  Check('T6 ...la tarea dice que corre hasta el final', (R['status'].Txt = 'working') and Es(R['statusMessage'].Txt,
    SN_SYS_TAREA_SIN_PARAR_FMT), R.Txt);
  Suelta;
  EsperaA(function: Boolean
    begin
      Result := Cartas <> nil;
    end);
  var Suyas := Cartas;
  var Texto_ := if Suyas <> nil then TalCual(Suyas[0]) else '';
  Check('T6 ...y su respuesta va al buzon del agente, una vez', (Length(Suyas) = 1) and Texto_.Contains('E0003') and Es(Texto_,
    SN_SYS_RESPUESTA_PERDIDA_FMT), Dice([Junta(Suyas), Copy(Texto_, 1, 300)]));
  for var F in Suyas do
    Borra(F);
end;

procedure TTareas139.LaConexion;
var
  M: string;
begin
  var Con_ := Conexion(OFRECE, M);
  var Tid := TJson.De(M)['result']['taskId'].Txt;
  Acabada(Tid); // la misma llamada, con la otra aun en marcha, se niega (SYS-042)
  var Sin_ := Conexion('{}', M);
  Check('T1 ...y su conexion no se reutiliza (la herramienta sigue en ella); la de quien no las ofrece, como siempre', (Tid <> '') and
    (Con_ = 'close') and LaDeSiempre(M) and MatchStr(Sin_, ['', 'keep-alive']), Dice([Tid, Con_, Sin_, Copy(M, 1, 200)]));
  var A := Pide(Srv, 'tools/call', Obj(['name', 'delphi_installs', 'arguments', Obj([])]), OFRECE);
  var B := Pide(Srv, 'tools/call', Obj(['name', 'delphi_installs', 'arguments', Obj([])]), '{}');
  Check('T7 una llamada corta de quien las ofrece: la misma respuesta que la de quien no, en JSON', (A.Codigo = 200) and (B.Codigo = 200) and
    A.Cabecera('Content-Type').Contains('application/json') and TJson.De(A.Mensaje)['result'].Hay and MismoJson(TJson.De(A.Mensaje)['result'],
    TJson.De(B.Mensaje)['result']), Dice([A.Codigo, A.Cabeceras, Copy(A.Mensaje, 1, 200)]));
  var Pronto: Boolean;
  var Sale := ConLaLarga(function: TArray<string>
    begin
      Result := Guardada(Pide(Srv, 'tools/call', Obj(['name', 'delphi_desktop', 'arguments', Obj(['command', 'status', 'profile', 'lento'])]),
        OFRECE));
    end, Pronto);
  Check('T8 delphi_desktop no se hace tarea aunque se alargue', not Pronto and LaDeSiempre(Ultimo(Sale)), Dice([BoolToStr(Pronto, True),
    Copy(Junta(Sale), 1, 400)]));
end;

{ ---- R: quien no las ofrece oye lo de siempre }
procedure TTareas139.LoDeSiempre;
var
  Pronto: Boolean;
begin
  var Sale := ConLaLarga(LlamaLarga(Srv, '{}'), Pronto);
  Check('R1 protocolo nuevo sin la extension: espera, con sus avisos, y su respuesta entera al final', not Pronto and
    LaDeSiempre(Ultimo(Sale)) and (Length(LosQue(Sale, EsAviso)) >= 2), Dice([BoolToStr(Pronto, True), Copy(Junta(Sale), 1, 400)]));
  // un cliente con sesion, de los de siempre: Srv lo es (se presento al nacer)
  Sale := ConLaLarga(function: TArray<string>
    begin
      var Params := Larga_;
      Params.AddPair('_meta', Obj(['progressToken', 'tok-s', META_CAPACIDADES, TJSONObject.ParseJSONValue(OFRECE)]));
      Result := [Srv.Entera('tools/call', Params, 90)];
    end, Pronto);
  Check('R2 un cliente con sesion (el protocolo de antes), aunque nombre la extension: su respuesta entera', not Pronto and
    LaDeSiempre(Ultimo(Sale)), Dice([BoolToStr(Pronto, True), Copy(Junta(Sale), 1, 400)]));
  var R := Srv.Entera('tasks/get', Obj(['taskId', '00000000-0000-4000-8000-000000000000']));
  Check('R2 ...y tasks/get no existe para el: -32601', TJson.De(R)['error']['code'].Num = -32601, Copy(R, 1, 300));
  Sale := ConLaLarga(LlamaLarga(Srv, OFRECE, ['Accept: application/json']), Pronto);
  Check('R3 ofreciendolas pero aceptando solo JSON: su respuesta entera', not Pronto and LaDeSiempre(Ultimo(Sale)) and
    Sale[0].Contains('application/json'), Dice([BoolToStr(Pronto, True), Copy(Junta(Sale), 1, 400)]));
  Cierra(Srv);
  Para(Proc);
  var S: TCliente := Arranca(Entorno_('1.5') + ['DELPHI_MCP_TOKEN=' + TOKEN], 90, '', '', 'tareas-stdio');
  Sale := ConLaLarga(function: TArray<string>
    begin
      var Params := Larga_;
      Params.AddPair('_meta', Obj([META_CAPACIDADES, TJSONObject.ParseJSONValue(OFRECE)]));
      Result := [S.Entera('tools/call', ParamsModernos(Params, 'tareas'), 80)];
    end, Pronto);
  Check('R4 por stdio, ofreciendolas: su respuesta entera', not Pronto and LaDeSiempre(Ultimo(Sale)), Dice([BoolToStr(Pronto, True),
    Copy(Junta(Sale), 1, 400)]));
  var Todas_ := Ficheros(Srvdir + '\messages', '*.md', True);
  Check('R  a ninguno de estos se le dejo nada en el buzon, sea cual sea su nombre', Todas_ = nil, Junta(Todas_));
  Cierra(S);
end;

procedure TTareas139.Apagadas;
var
  Pronto: Boolean;
begin
  Levanta('0');
  var Caps := TJson.De(Pide(Srv, 'server/discover', nil, OFRECE).Mensaje)['result']['capabilities'];
  Check('D2 con TaskSeconds=0 no se anuncian', Caps.Algo and not Caps['extensions'].Hay, Caps.Txt);
  var Sale := ConLaLarga(LlamaLarga(Srv, OFRECE), Pronto);
  Check('R5 con TaskSeconds=0, ofreciendolas: su respuesta entera', not Pronto and LaDeSiempre(Ultimo(Sale)), Dice([BoolToStr(Pronto, True),
    Copy(Junta(Sale), 1, 400)]));
end;

procedure TTareas139.Mide;
begin
  Srvdir := ExtractFileDir(Exe);
  Scratch := Base + '\scratch';
  Registro := Base + '\paclient.log';
  Host := '127.0.0.1';
  CreaCarpeta(Scratch);
  CreaCarpeta(Base + '\otra');
  NodoJunto(Srvdir, NODOS); // con el nodo de escritorio (T8): el PAServer no contesta, no arranca nada
  Stub := PaclientFalso;
  Ad := AppdataPerfil(Base, 'lento', Host);
  const DEL_W = '[Workspace.%s]'#10'Token=%s'#10'Roots=%s'#10'AllowRemoteRun=1'#10'RemoteHosts=%s'#10'DesktopAllowedHosts=%s'#10;
  EscribeDos(Srvdir + '\settings.ini', Format(DEL_W, ['Uno', TOKEN, Jaula, Host, Host]) + Format(DEL_W, ['Dos', TOKEN2, Base + '\otra', Host,
    Host]));
  Levanta('1.5');
  var M := Pide(Srv, 'server/discover', nil, OFRECE).Mensaje;
  Check('D1 server/discover anuncia las tareas', MismoJson(TJson.De(M)['result']['capabilities']['extensions'],
    TJson.De('{"' + EXTENSION + '": {}}')), Copy(M, 1, 400));
  try
    QuienLasOfrece;
    LaCancelada;
    LaConexion;
    LoDeSiempre;
    Apagadas;
  finally
    Suelta;
  end;
end;

initialization
  Apunta('tareas_139', 'las tareas de una llamada larga (1.39)', TTareas139);

end.
