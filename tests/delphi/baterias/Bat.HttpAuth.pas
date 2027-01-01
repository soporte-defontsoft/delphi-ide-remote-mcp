unit Bat.HttpAuth;

{ E2E battery for the --http host: Streamable HTTP + Bearer auth.

  De tests\python\test_http_auth.py. }

interface

implementation

uses
  Bat.Maquina, System.NetEncoding, System.JSON, System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOKEN = 'test-token-123';
  RO_TOKEN = 'ro-token-456';

type
  THttpAuth = class(TPrueba)
  strict private
    LA_BASE: string;
    URL: string;
    Code: Integer; // lo ultimo que contesto el servidor en curso (URL): su codigo y su cuerpo
    Body: string;
    H: TRespuestaHttp;
    { Una peticion entera, con Accept: application/json A SECAS, no el de un cliente streamable (lo que miran los checks de esta bateria). }
    procedure Post(const APayload: TJson; const AToken: string = ''; const ASesion: string = ''); overload;
    procedure Post(const APayload: array of const; const AToken: string = ''; const ASesion: string = ''); overload;
    procedure Llama_(const ATool: string; const AArgs: array of const; const AToken: string); overload;
    procedure Llama_(const ATool: string; const AArgs: TJson; const AToken: string); overload;
    { La ruta de descarga: H, y su cuerpo en crudo. }
    procedure Baja(const ARuta, AToken: string; const AUrl: string = '');
    function Dijo: string;
    function EnCrudo: string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function THttpAuth.SitioDelExe: string;
begin
  Result := '';
end;

procedure THttpAuth.Post(const APayload: TJson; const AToken, ASesion: string);
begin
  H := PostSuelto(URL, APayload.Txt, AToken, ASesion, 'application/json', 60);
  Code := H.Codigo;
  Body := H.Cuerpo;
end;

procedure THttpAuth.Post(const APayload: array of const; const AToken, ASesion: string);
begin
  Post(Dic(APayload), AToken, ASesion);
end;

procedure THttpAuth.Llama_(const ATool: string; const AArgs: TJson; const AToken: string);
begin
  Post(['jsonrpc', '2.0', 'id', 9, 'method', 'tools/call', 'params', Obj(['name', ATool, 'arguments', AArgs.Copia])], AToken);
end;

procedure THttpAuth.Llama_(const ATool: string; const AArgs: array of const; const AToken: string);
begin
  Llama_(ATool, Dic(AArgs), AToken);
end;

procedure THttpAuth.Baja(const ARuta, AToken, AUrl: string);
begin
  H := PideSuelto(UnoUOtro(AUrl, LA_BASE + '/files?path=' + TNetEncoding.URL.Encode(ARuta)), AToken);
  Code := H.Codigo;
end;

{ Con el punto decimal, tenga lo que tenga la maquina. }
function Punto(const AFormato: string; const A: array of const): string;
begin
  Result := Format(AFormato, A, TFormatSettings.Invariant);
end;

{ Para el detalle: el codigo y el principio de lo que dijo; y de una descarga, en crudo. }
function THttpAuth.Dijo: string;
begin
  Result := Format('%d %s', [Code, Copy(Body, 1, 200)]);
end;

function THttpAuth.EnCrudo: string;
begin
  Result := Format('%d %s', [H.Codigo, Repr(Copy(H.Cuerpo, 1, 140))]);
end;

{ El texto de la tool que lleva dentro la respuesta entera. }
function DeLaTool(const ACuerpo: string): string;
begin
  Result := TextoDe(TJson.De(ACuerpo));
end;

{ De cada tool anunciada, por su nombre, lo que lleva en ese campo de su _meta. }
function DeCadaMeta(const AAnunciadas: TJson; const ACampo: string): TJson;
begin
  var Todo := TJSONObject.Create;
  for var T in AAnunciadas.Lista do
    if T['_meta'].Trae(ACampo) then
      Todo.AddPair(T['name'].Txt, T['_meta'][ACampo].Copia);
  Result := TJson.De(EnJson(Todo));
end;

{ Las que ese acceso anuncia, por su nombre. }
function LasDe(const AAnunciadas: TJson; const AAcceso: string = ''): TArray<string>;
begin
  Result := nil;
  for var T in AAnunciadas.Lista do
    if (AAcceso = '') or (T['_meta']['access'].Txt = AAcceso) then
      Result := Result + [T['name'].Txt];
end;

{ El contrato generado del fuente. }
function Capacidades: TJson;
begin
  Result := TJson.De(FuenteEntero('docs/CAPABILITIES.json'));
end;

procedure THttpAuth.Mide;
var
  Acc: string;
  Args: TJson;
  Hint: TJson;
  Host: TJson;
  Names: TArray<string>;
  Srv_: TJson;
  Ws: TJson;
begin
  // puertos LIBRES (antes 3999, 4123, 4241, 4317 y 4319 fijos): cada servidor lo lee de su settings.ini, y se espera a que
  // escuche en el (antes sleep 3)
  var Port := PuertoLibre;
  URL := Format('http://127.0.0.1:%d/mcp', [Port]);
  // v0.91: workspace o nada - the token lives in a [Workspace.*] section, so the main server runs from its own folder with its
  // own settings.ini (fixed name: the firewall decides per program PATH; we only talk to 127.0.0.1).
  // una raiz de solo lectura con lo suyo: era el repo, que donde corra puede no estar
  var Leida := OtraCarpeta('http-main-leida');
  EscribeDos(Leida + '\ULeida.pas', 'unit ULeida;'#10'interface'#10'implementation'#10'end.'#10);
  // la version de la instalacion activa (su delphi_installs, mc.version_activa), no '37.0' a mano
  var VER := VersionDelIde;
  EscribeDos(Base + '\settings.ini', '[Server]' + #10 + Format('Port=%d', [Port]) + #10 + 'BindIP=127.0.0.1' + #10 +
    Format('DelphiVersion=%s', [VER]) + StringOfChar(#10, 2) + '[Workspace.Op]' + #10 + Format('Token=%s', [TOKEN]) + #10 +
    Format('Roots=%s', [OtraCarpeta('http-main-raiz')]) + #10 + Format('ReadOnlyRoots=%s', [Leida]) + #10 +
    'AllowTests=1' + #10 + 'LibraryZone=1' + #10 + DestinosDeclaradosIni);
  // sin las DELPHI_MCP_* de quien lanza la bateria: el token lo pone el ini sin puerto: el del ini
  var Proc := ArrancaHttp(Port, nil, '', True);
  var Init := Dic(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params',
    Obj(['protocolVersion', '2025-06-18', 'capabilities', Obj([]), 'clientInfo',
    Obj(['name', 'http-battery', 'version', '1'])])]);
  Post(Init);
  Check('http: sin token -> 401', Code = 401, Dijo);
  // issue #4 (2026-09-27): the 401 said nothing about how to send the token
  try
    Hint := TJson.De(Body)['hint'];
  except
    Hint := TJson.De('');
  end;
  Check('http: the 401 body is JSON and its hint names the header and the ini section', Hint.Trae('Authorization: Bearer') and
    Hint.Trae('[Workspace.<name>]') and Hint.Trae('settings.ini'), Copy(Body, 1, 300));
  Post(Init, 'wrong-token');
  Check('http: token erroneo -> 401', Code = 401, Dijo);
  Post(Init, TOKEN);
  var Ok := (Code = 200) and Body.Contains('delphi-lsp-mcp-service');
  Check('http: initialize con token', Ok, Dijo);
  // 28-sep-2026: dos servidores del mismo nombre y version (13.1 aqui, 13.2 en la VM, mismo token) contestaban sin nada que
  // los distinguiera
  try
    Host := TJson.Cargado(Body).Debe('result').Debe('serverInfo')['host'];
  except
    Host := TJson.De('');
  end;
  Check('http: serverInfo.host es la maquina que contesta (COMPUTERNAME)', EsEstaMaquina(Host.Txt),
    Format('%s vs %s', [Host.Txt, GetEnvironmentVariable('COMPUTERNAME')]));
  // streamable-HTTP clients ask with Accept: text/event-stream and read the session from the Mcp-Session-Id header (v0.46: the
  // SSE path emits it too)
  var Resp1 := PostSuelto(URL, Init.Txt, TOKEN, '', ACEPTA_STREAMABLE, 60);
  H := Resp1;
  var Sse := Resp1.Cuerpo;
  var Sid := H.Cabecera('Mcp-Session-Id');
  Check('http: initialize por SSE devuelve la cabecera Mcp-Session-Id', (Sid <> '') and Sse.Contains(Sid),
    Format('header=%s body=%s', [Sid, Copy(Sse, 1, 120)]));
  // v0.55: una sesion que este proceso NUNCA emitio esta MUERTA (el caso real: el cliente la persiste y el server se
  // reinicia). 404 claro para que el cliente re-inicialice, en vez de trabajar contra un fantasma.
  Post(['jsonrpc', '2.0', 'id', 9, 'method', 'tools/list', 'params', Obj([])], TOKEN, '{BASURA-NO-EMITIDA-JAMAS}');
  Check('http: sesion desconocida -> 404 con motivo', (Code = 404) and Es(Body, SR_SESSION_UNKNOWN),
    Dijo);
  // la puerta del 404 mira el "method", no la palabra en el cuerpo: con arguments:{"command":"initialize"} la tool corria en
  // una sesion muerta
  Post(['jsonrpc', '2.0', 'id', 11, 'method', 'tools/call', 'params',
    Obj(['name', 'delphi_help', 'arguments', Obj(['command', 'initialize'])])], TOKEN, '{BASURA-NO-EMITIDA-JAMAS}');
  Check('http: "initialize" dentro de los argumentos no abre una sesion muerta (404)', (Code = 404) and
    Es(Body, SR_SESSION_UNKNOWN), Dijo);
  Post(Init, TOKEN, '{BASURA-NO-EMITIDA-JAMAS}');
  Check('http: initialize con sesion vieja SI pasa (es el arreglo)', (Code = 200) and Body.Contains('delphi-lsp-mcp-service'),
    Dijo);
  // el anuncio de la sesion es UNO para los dos caminos (sexta revision: estaba escrito dos veces y el JSON habia derivado):
  // un initialize con una sesion muerta anuncia la NUEVA en la cabecera, y una llamada normal repite la suya. Son de
  // REGRESION: la deriva que se arreglo no se puede provocar desde fuera (solo initialize lleva sessionId); si vuelve a haber
  // dos, lo ven.
  var Filas4: TArray<TArray<string>> := [
    ['JSON', 'application/json'],
    ['SSE', ACEPTA_STREAMABLE]];
  for var Fila in Filas4 do
  begin
    var Camino := Fila[0];
    Acc := Fila[1];
    var Resp2 := PostSuelto(URL, Init.Txt, TOKEN, '{BASURA-NO-EMITIDA-JAMAS}', Acc, 60);
    H := Resp2;
    var B := Resp2.Cuerpo;
    var Nuevo := H.Cabecera('Mcp-Session-Id');
    Check(Format('http: initialize con sesion muerta anuncia la NUEVA en la cabecera (%s)', [Camino]),
      not MatchStr(Nuevo, ['', '{BASURA-NO-EMITIDA-JAMAS}']) and
      B.Replace(' ', '').Contains(Format('"sessionId":"%s"', [Nuevo])), Format('header=%s body=%s', [Nuevo, Copy(B, 1, 160)]));
    var Resp3 := PostSuelto(URL, EnJson(Obj(['jsonrpc', '2.0', 'id', 12, 'method', 'tools/list', 'params', Obj([])])), TOKEN,
      Nuevo, Acc, 60);
    H := Resp3;
    B := Resp3.Cuerpo;
    Check(Format('http: una llamada normal repite su sesion en la cabecera (%s)', [Camino]), (Nuevo <> '') and
      (H.Cabecera('Mcp-Session-Id') = Nuevo) and B.Contains('delphi_build'),
      Format('header=%s', [H.Cabecera('Mcp-Session-Id')]));
  end;
  Post(['jsonrpc', '2.0', 'id', 10, 'method', 'tools/list', 'params', Obj([])], TOKEN, Sid);
  Check('http: la sesion emitida por este proceso sigue valiendo', (Code = 200) and Body.Contains('delphi_build'),
    Dijo);
  // [Server] DelphiVersion= pins the RAD Studio (a [Workspace] did until 5-oct-2026); pinned to the installed one it is simply
  // the active one (no note to look for: since 1.14.0 one that is not installed does not start - test_un_delphi U5 - and
  // nothing writes delphiVersionNote)
  Post(['jsonrpc', '2.0', 'id', 21, 'method', 'tools/call', 'params',
    Obj(['name', 'delphi_workspace', 'arguments', Obj([])])], TOKEN);
  try
    Ws := TJson.De(DeLaTool(Body));
  except
    Ws := TJson.De('{}');
  end;
  Check(Format('DelphiVersion=%s instalada: activeDelphi %s, pedida %s', [VER, VER, VER]), (VER <> '') and
    (Ws['activeDelphi'].Txt = VER) and (Ws['delphiVersionRequested'].Txt = VER), Copy(Ws.Txt, 1, 200));
  // the number means nothing to an agent: the NAME travels with it. Lo que la instalacion dice de si misma, preguntado a sus
  // jueces (eran 'RAD Studio 13', 'Delphi 13' y '37.0.' a mano): su clave Personalities (como Lsp.Discovery), su RootDir y el
  // recurso de version de su bds.exe
  var RaizIDE := RaizInstalada;
  var NombreIDE := ValorDelIde('Personalities', '');
  var Personalidad := ValorDelIde('Personalities', 'Delphi.Win32');
  var V := Ejecuta(['powershell', '-NoProfile', '-Command',
    Format('$v = [System.Diagnostics.FileVersionInfo]::GetVersionInfo(''%s''); ''{0}.{1}.{2}.{3}|{4}'' -f ' +
        '$v.FileMajorPart, $v.FileMinorPart, $v.FileBuildPart, $v.FilePrivatePart, $v.ProductName',
    [(RaizIDE + '\bin\bds.exe').Replace('''', '''''')])]).Texto.Trim;
  var BuildIDE := V.Split(['|'])[0];
  var EdicionIDE := V.Substring(Length(BuildIDE) + 1);
  Check(Format('activeDelphiName es el nombre de su clave Personalities (%s) y activeDelphiRoot su RootDir', [NombreIDE]),
    (NombreIDE <> '') and (Ws['activeDelphiName'].Txt = NombreIDE) and (RaizIDE <> '') and
    (RutaReal(Ws['activeDelphiRoot'].Txt).TrimRight(['\']).ToLower = RaizIDE.ToLower), Copy(Ws.Txt, 1, 300));
  // nothing composed by hand: the personality, edition and build come from the registry and bds.exe of THAT install
  Check(Format('personality, edition y build salen de la instalacion (%s, %s, %s)', [Personalidad, EdicionIDE.Trim, BuildIDE]),
    (Personalidad <> '') and (Ws['activeDelphiPersonality'].Txt = Personalidad) and (EdicionIDE.Trim <> '') and
    (Ws['activeDelphiEdition'].Txt = EdicionIDE.Trim) and (Veces('.', BuildIDE) = 3) and
    (Ws['activeDelphiBuild'].Txt = BuildIDE), Dice([Copy(Ws.Txt, 1, 300), V]));
  Post(['jsonrpc', '2.0', 'id', 2, 'method', 'tools/list', 'params', Obj([])], TOKEN);
  Names := Ordena(LasDe(TJson.De(Body)['result']['tools']));
  // el contrato sin vault: las tools del manifiesto generado (docs/CAPABILITIES.json) menos sus condicionales (las vault_*,
  // que sin VaultPath no se registran). Eran 37 nombres a mano
  var Expected := Ordena(Menos(Capacidades['toolNames'].Textos, Capacidades['optionalToolNames'].Textos));
  Check(Format('http: tools/list = las %d tools del contrato (CAPABILITIES.json sin las condicionales)', [Length(Expected)]),
    (Length(Expected) > 0) and Iguales(Ordena(Names), Expected), Dice([Copy(Junta(Names), 1, 400)]));
  Post(['jsonrpc', '2.0', 'id', 3, 'method', 'tools/call', 'params',
    Obj(['name', 'delphi_list', 'arguments', Obj(['root', Leida, 'pattern', '*.pas'])])], TOKEN);
  Check('http: tools/call funciona', (Code = 200) and Body.Contains('ULeida.pas'),
    Dijo);
  // malformed "arguments" must NEVER crash the binder (measured AV: arguments as [], absent, or a string reached Tool.Execute
  // as nil) --- [] y ausente son "sin argumentos" y la tool corre; un string (un JSON codificado dos veces) se DICE con
  // SYS-030: corria con {} y contestaba "Missing path", que engana (sexta revision)
  var LosRotulo5: TArray<string> := ['array', 'ausente', 'string'];
  var LosParams5: TArray<TJson> := [Dic(['name', 'delphi_installs', 'arguments', Lista([])]), Dic(['name', 'delphi_installs']),
    Dic(['name', 'delphi_installs', 'arguments', 'hola'])];
  var LosEspera5: TArray<string> := ['installs', 'installs', '[SYS-030 INVALID_PARAM]'];
  for var N5 := 0 to 2 do
  begin
    var Rotulo := LosRotulo5[N5];
    var Params := LosParams5[N5];
    var Espera := LosEspera5[N5];
    Post(['jsonrpc', '2.0', 'id', 4, 'method', 'tools/call', 'params', Params.Copia], TOKEN);
    Check(Format('http: arguments malformado (%s) sin Access violation', [Rotulo]), (Code = 200) and
      not Body.Contains('Access violation') and Body.Contains(Espera), Dijo);
  end;
  Para(Proc);
  // settings.ini [Server] Port: the port must be configurable, not fixed
  var INIPort := PuertoLibre;
  // A FIXED folder, like every other battery uses (delphi-guard-tests, delphi-v012-tests...). It used to be mkdtemp, i.e. a
  // new random path on every run - and Windows Firewall decides per program PATH, so each run looked like a brand-new program
  // and asked again. Same name every time = asked at most once, ever.
  var Tmpdir := OtraCarpeta('http-ini-port');
  try
    var Exe2 := CopiaExe(Tmpdir, []);
    EscribeDos(Tmpdir + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10'Roots=%s'#10, [INIPort, TOKEN, Tmpdir]));
    // the ini must supply the token too
    // no port argument: ini decides
    ArrancaHttp(INIPort, nil, Exe2, True);
    URL := Format('http://127.0.0.1:%d/mcp', [INIPort]);
    Post(Init, TOKEN);
    Check('ini: [Server] Port respetado sin --http <puerto>', (Code = 200) and Body.Contains('delphi-lsp-mcp-service'),
      Dijo);
  finally
    Borra(Tmpdir);
  end;
  // read-only access: ReadOnlyToken (el anonimo murio en v0.98: 401)
  var ROPort := PuertoLibre;
  // fixed, see above
  var Tmpdir3 := OtraCarpeta('http-ro');
  // El repo de las pruebas de git en solo lectura, DENTRO de la jaula del workspace RO: con el del proyecto (fuera de Roots)
  // las paraba la JAULA, y ni el modo solo lectura ni el filtro de --output se median (quinta revision)
  var Repo_ := Tmpdir3 + '\repo-ro';
  CreaCarpeta(Repo_);
  Haz(['git', '-C', Repo_, 'init', '-q']);
  Haz(['git', '-C', Repo_, 'config', 'user.name', 'Probe Bot']);
  Haz(['git', '-C', Repo_, 'config', 'user.email', 'probe@example.com']);
  EscribeDos(Repo_ + '\a.txt', 'uno'#10);
  Haz(['git', '-C', Repo_, 'add', 'a.txt']);
  Haz(['git', '-C', Repo_, 'commit', '-q', '-m', 'uno']);
  try
    // con los renderizadores: el preview de una credencial de solo lectura se mide DIBUJANDO, no solo pasando la puerta (2ab
    // de la 1.18.2)
    var Exe3 := CopiaExe(Tmpdir3, RENDERIZADORES);
    var Paspath := Tmpdir3 + '\Sample.pas';
    EscribeDos(Paspath, 'unit Sample;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    EscribeDos(Tmpdir3 + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10'ReadOnlyToken=%s'#10'Roots=%s'#10'AllowTests=1'#10, [ROPort, TOKEN, RO_TOKEN, Tmpdir3]) + DestinosDeclaradosIni);
    ArrancaHttp(ROPort, nil, Exe3, True);
    URL := Format('http://127.0.0.1:%d/mcp', [ROPort]);
    // El .dproj de la muestra, de verdad: sin el, "el .dproj no fue modificado por el escape de mayusculas" no se ejecutaba
    // NUNCA (el fixture solo tenia el .pas). Lo crea el token COMPLETO, el que si escribe, y es un proyecto al que add-
    // platform Linux64 SI cambiaria.
    Llama_('delphi_create', ['kind', 'project-console', 'dir', Tmpdir3, 'name', 'Sample'], TOKEN);
    // v0.91: the RO token is a workspace credential too - it reads inside ITS workspace roots (tmpdir3), not the repo
    Llama_('delphi_list', ['root', Tmpdir3, 'pattern', '*.pas'], RO_TOKEN);
    Check('ro: token RO puede leer (delphi_list)', (Code = 200) and Body.Contains('Sample.pas'),
      Dijo);
    Llama_('delphi_edit', ['path', Paspath, 'old', 'interface', 'new', 'interface // x'], RO_TOKEN);
    Check('ro: token RO NO puede editar', Es(Body, SR_READ_ONLY_FMT), Dijo);
    var LosTool6: TArray<string> := ['delphi_changeset', 'delphi_build', 'delphi_package', 'delphi_create'];
    var LosArgs6: TArray<TJson> := [Dic(['command', 'begin']), Dic(['project', 'x.dproj']), Dic(['dir', Tmpdir3]),
      Dic(['kind', 'project-console', 'dir', Tmpdir3, 'name', 'X'])];
    for var N6 := 0 to 3 do
    begin
      var Tool := LosTool6[N6];
      Args := LosArgs6[N6];
      Llama_(Tool, Args, RO_TOKEN);
      Check(Format('ro: token RO NO puede %s', [Tool]), Es(Body, SR_READ_ONLY_FMT),
        Dijo);
    end;
    // delphi_styles is mixed: view/get/lint read, set/clone/build write
    Llama_('delphi_styles', ['path', Tmpdir3, 'command', 'lint'], RO_TOKEN);
    Check('ro: delphi_styles lint permitido en RO', (Code = 200) and not Es(Body, SR_READ_ONLY_FMT) and
      not MatchStr(Resultado(DeLaTool(Body)), ['INTERNAL', 'NO_ANSWER']),
      Dijo);
    for var Cmd in ['set', 'clone', 'delete', 'build'] do
    begin
      Llama_('delphi_styles', ['path', Tmpdir3, 'command', Cmd, 'style', 'x', 'prop', 'y', 'value', 'z', 'name',
        'n'], RO_TOKEN);
      Check(Format('ro: delphi_styles %s RECHAZADO en RO', [Cmd]), Es(Body, SR_READ_ONLY_FMT),
        Dijo);
    end;
    Llama_('delphi_git', ['repo', Repo_, 'command', 'status'], RO_TOKEN);
    Check('ro: git status permitido en RO (git contesta)', (Code = 200) and not Es(Body, SR_READ_ONLY_FMT) and
      DeLaTool(Body).StartsWith('exit=0'), Dijo);
    Llama_('delphi_git', ['repo', Repo_, 'command', 'commit', 'message', 'nope'], RO_TOKEN);
    Check('ro: git commit RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT), Dijo);
    // 1.19.0: branch solo lista; una rama nueva se crea con switch create=true
    Llama_('delphi_git', ['repo', Repo_, 'command', 'switch', 'branch', 'nueva-rama', 'create', True], RO_TOKEN);
    Check('ro: git switch create=true (crea una rama) RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    Llama_('delphi_textedit', ['path', Tmpdir3 + '\x.md', 'create', True, 'content', 'nope'], RO_TOKEN);
    Check('ro: delphi_textedit RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    // EL ANUNCIO contra LA PUERTA (28-sep-2026): tools/list dice de cada tool annotations.readOnlyHint y _meta.access (read-
    // only / read-write / mixed + readOnlyCommands), desde la MISMA tabla que consulta la puerta (Lsp.Guard ACCESOS). Tool por
    // tool con el token RO: lo anunciado read-write, READ-002; lo mixto, READ-002 con un comando que no lee y NUNCA con uno
    // anunciado como lectura; lo read-only, nunca
    Post(['jsonrpc', '2.0', 'id', 40, 'method', 'tools/list'], TOKEN);
    var Anunciadas := TJson.Cargado(Body).Debe('result').Debe('tools');
    var SinMeta: TArray<string> := nil;
    var MalHint: TArray<string> := nil;
    var MalRw: TArray<string> := nil;
    var MalRo: TArray<string> := nil;
    var MalMixNo: TArray<string> := nil;
    var MalMixSi: TArray<string> := nil;
    for var T in Anunciadas.Lista do
    begin
      var Meta := T['_meta'];
      Acc := Meta['access'].Txt;
      Hint := T['annotations']['readOnlyHint'];
      if not MatchStr(Acc, ['read-only', 'read-write', 'mixed']) then
      begin
        SinMeta := SinMeta + [T.Debe('name').Txt];
        Continue;
      end;
      // el hint MCP es "no modifica su entorno": una lectura con efecto (un reporte escrito, un mensaje consumido) lo anuncia
      // en falso
      if (Hint.Si <> (Acc = 'read-only')) and not Meta['sideEffect'].Algo then
        MalHint := MalHint + [Format('%s: hint %s, access %s', [T.Debe('name').Txt, Hint.Txt, Acc])];
      if Acc = 'read-write' then
      begin
        Llama_(T.Debe('name').Txt, [], RO_TOKEN);
        if not Es(Body, SR_READ_ONLY_FMT) then
          MalRw := MalRw + [T.Debe('name').Txt];
      end
      else if Acc = 'read-only' then
      begin
        Llama_(T.Debe('name').Txt, [], RO_TOKEN);
        if Es(Body, SR_READ_ONLY_FMT) then
          MalRo := MalRo + [T.Debe('name').Txt];
      end
      else
      begin
        var P := UnoUOtro(Meta['commandParameter'].Txt, 'command');
        Llama_(T.Debe('name').Txt, [P, 'zz-no-lee'], RO_TOKEN);
        if not Es(Body, SR_READ_ONLY_FMT) then
          MalMixNo := MalMixNo + [T.Debe('name').Txt];
        for var C in Meta['readOnlyCommands'].Lista do
        begin
          Args := Dic([P, C.Txt.Split([' '])[0]]);
          if C.Trae(' ') then
            Args := Mas(Args, ['args', EnDos(C.Txt, ' ')[1]]);
          Llama_(T.Debe('name').Txt, Args, RO_TOKEN);
          if Es(Body, SR_READ_ONLY_FMT) then
            MalMixSi := MalMixSi + [Format('%s %s', [T.Debe('name').Txt, C.Txt])];
        end;
      end;
    end;
    Check('anuncio: toda tool de tools/list lleva _meta.access', SinMeta = nil, Junta(SinMeta));
    Check('anuncio: readOnlyHint == (access read-only sin sideEffect)', MalHint = nil, Junta(MalHint));
    var Cuando := DeCadaMeta(Anunciadas, 'readOnlyWhen');
    // las capturas, lecturas SIN los parametros que escriben o actuan (2ab de la 1.18.2): adb screenshot y logcat sin out=, el
    // preview sin out= ni state=, el escritorio sin out= ni project= (status, sin project=) 1.19.0: branch solo lista, y es
    // una lectura sin condicion 1.21.1: config sin message LEE el valor
    Check('anuncio: git, adb, designer y desktop anuncian sus lecturas CONDICIONADAS (readOnlyWhen)',
      Mismos(Cuando['delphi_git'].Textos, ['tag', 'worktree', 'stash', 'config']) and
      MatchStr('branch', DeCadaMeta(Anunciadas, 'readOnlyCommands')['delphi_git'].Textos) and
      Mismos(Cuando['delphi_adb'].Textos, ['logcat', 'screenshot']) and
      Mismos(Cuando['delphi_designer'].Textos, ['preview']) and
      Mismos(Cuando['delphi_desktop'].Textos, ['screenshot', 'status']) and
      Cuando['delphi_designer']['preview'].Trae('state=') and Cuando['delphi_desktop']['status'].Trae('project='), Cuando.Txt);
    var Efectos := DeCadaMeta(Anunciadas, 'sideEffect');
    Check('anuncio: report y messages dicen su efecto y readOnlyHint false', Efectos['delphi_report'].Algo and
      Efectos['delphi_messages'].Algo, Efectos.Txt);
    Check('anuncio: lo anunciado read-write lo niega la puerta al token RO', MalRw = nil, Junta(MalRw));
    Check('anuncio: lo anunciado read-only NO lo niega la puerta', MalRo = nil, Junta(MalRo));
    Check('anuncio: en las mixtas, un comando que no lee se niega (cerrado)', MalMixNo = nil, Junta(MalMixNo));
    Check('anuncio: en las mixtas, cada comando anunciado como lectura pasa la puerta', MalMixSi = nil, Junta(MalMixSi));
    // A la credencial de SOLO LECTURA tools/list no le anuncia las tools enteras de escritura - la puerta se las niega siempre
    // (David, 6-oct-2026) -, y si las de lectura y las mixtas. El control: al token de escritura si se le anuncian (la lista
    // de arriba).
    Post(['jsonrpc', '2.0', 'id', 41, 'method', 'tools/list'], RO_TOKEN);
    var RoNombres := LasDe(TJson.De(Body)['result']['tools']);
    var Rw := LasDe(Anunciadas, 'read-write');
    var Resto := Menos(LasDe(Anunciadas), Rw);
    // las de escritura, EXACTAMENTE las que el manifiesto generado declara read-write (eran "9 o mas": una que dejara de
    // anunciarse como de escritura pasaba)
    var RwContrato: TArray<string> := nil;
    for var N in LasDe(Anunciadas) do
      if Capacidades['access'][N].Txt = 'read-write' then
        RwContrato := RwContrato + [N];
    Check(Format('anuncio: al token RO no se le anuncian las de escritura (al RW si: %d)', [Length(Rw)]), (Rw <> nil) and
      Mismos(Rw, RwContrato) and (Comunes(Rw, RoNombres) = nil),
      Dice([Copy(Junta(Rw), 1, 400), Copy(Junta(RwContrato), 1, 400), Copy(Junta(RoNombres), 1, 400)]));
    Check('anuncio: al token RO SI se le anuncian las de lectura y las mixtas', Menos(Resto, RoNombres) = nil,
      Junta(Menos(Resto, RoNombres)));
    // ...y la tabla de delphi_help, que las nombraria, se lo dice
    Llama_('delphi_help', [], RO_TOKEN);
    var AyudaRo := Body;
    Llama_('delphi_help', [], TOKEN);
    var AyudaRw := Body;
    Check('anuncio: delphi_help avisa al token RO de que es de solo lectura (al RW no)',
      AyudaRo.Contains('YOUR CREDENTIAL IS READ-ONLY') and not AyudaRw.Contains('YOUR CREDENTIAL IS READ-ONLY'),
      Cola(AyudaRo, 200));
    // las mixtas SIN el parametro del comando: el defecto de cada una es una lectura... salvo delphi_test, cuyo vacio con
    // project es run (r11c/r11d)
    Llama_('delphi_test', ['project', Tmpdir3 + '\Sample.dproj'], RO_TOKEN);
    Check('ro: delphi_test sin command con project (= run) RECHAZADO en RO a la entrada', Es(Body, SR_READ_ONLY_FMT) and
      Body.Contains('delphi_test run'), Dijo);
    Llama_('delphi_test', ['path', Tmpdir3], RO_TOKEN);
    Check('ro: delphi_test sin command con path (= discover) pasa la puerta', not Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    Llama_('delphi_adb', ['command', 'logcat', 'out', Tmpdir3 + '\log.txt'], RO_TOKEN);
    Check('ro: adb logcat con out= (escribe el log) RECHAZADO en RO a la entrada', Es(Body, SR_READ_ONLY_FMT) and
      Body.Contains('logcat out='), Dijo);
    // 2ab de la 1.18.2 (David, 12-oct): una credencial de solo lectura MIRA y no actua. Capturar sin out= es lectura (la
    // juzgan su control remoto, AdbAllowedDevices y la lectura del form); con out= escribe un fichero de la jaula; los gestos
    // y overview actuan. El preview, de verdad: la imagen viaja en la respuesta y no se queda en nuestra casa
    var DfmRo := Tmpdir3 + '\FormRo.dfm';
    EscribeDos(Tmpdir3 + '\FormRo.pas', '''
      unit FormRo;

      interface

      uses
        Vcl.Forms, Vcl.ExtCtrls, System.Classes;

      type
        TFormRo = class(TForm)
          Panel1: TPanel;
        end;

      implementation

      {$R *.dfm}

      end.

      ''');
    EscribeDos(DfmRo, '''
      object FormRo: TFormRo
        Left = 0
        Top = 0
        Caption = 'Ro'
        ClientHeight = 120
        ClientWidth = 200
        object Panel1: TPanel
          Left = 8
          Top = 8
          Width = 100
          Height = 40
        end
      end

      ''');
    Llama_('delphi_designer', ['command', 'preview', 'path', DfmRo], RO_TOKEN);
    var Jp := TJson.De(DeLaTool(Body));
    Check('ro: designer preview sin out= es LECTURA: dibuja y la imagen viaja en la respuesta (2ab)',
      not Es(Body, SR_READ_ONLY_FMT) and Jp.Trae('inlineScale') and Jp['consumed'].Si,
      Dijo);
    // la carpeta existe (se dibujo ahi): con la ruta mal, un glob vacio pasaria igual (la leccion de P9 de
    // test_designer_preview)
    Check('ro: ...y no deja PNG en la casa de capturas (que existe: se dibujo en ella)',
      TDirectory.Exists(CasaDeCapturas(Tmpdir3)) and (Ficheros(CasaDeCapturas(Tmpdir3), '*.png', True) = nil),
      CasaDeCapturas(Tmpdir3));
    var PngRo := Tmpdir3 + '\ro.png';
    Llama_('delphi_designer', ['command', 'preview', 'path', DfmRo, 'out', PngRo], RO_TOKEN);
    Check('ro: designer preview CON out= (escribe en la jaula) RECHAZADO a la entrada, sin fichero',
      Es(Body, SR_READ_ONLY_FMT) and Body.Contains('preview out=') and not Existe(PngRo),
      Dijo);
    // state= pone propiedades de los componentes VIVOS con los paquetes de diseno cargados (un dataset con CommandText y
    // Active ejecutaria su SQL): no es mirar el form guardado (revisor del 2ab, R2; David)
    Llama_('delphi_designer', ['command', 'preview', 'path', DfmRo, 'state', 'Panel1.Caption=hola'], RO_TOKEN);
    Check('ro: designer preview CON state= (actua sobre los componentes) RECHAZADO a la entrada',
      Es(Body, SR_READ_ONLY_FMT) and Body.Contains('preview state='), Dijo);
    // el escritorio: mirar pasa la tabla y lo juzga el CONTROL REMOTO (este workspace no tiene AllowRemoteRun: su negativa, no
    // READ-002 - y nada se captura ni se teclea en ninguna maquina). profile es obligatorio (sin el contesta el binder,
    // SYS-019) y es uno que NO existe: si la tabla fallara, el gesto lo pararia la misma puerta, sin destino
    for var Orden in ['screenshot', 'status', ''] do
    begin
      Args := Dic(['profile', 'zz-no-existe']);
      if Orden <> '' then
        Args := Mas(Args, ['command', Orden]);
      Llama_('delphi_desktop', Args, RO_TOKEN);
      Check(Format('ro: desktop %s sin out= pasa la tabla y lo niega el control remoto (2ab)', [UnoUOtro(Orden, 'sin command (= screenshot)')]),
        not Es(Body, SR_READ_ONLY_FMT) and Es(Body, SR_PASERVER_RUN_DISABLED), Dijo);
    end;
    // project= ejecuta ESE proyecto en el destino (RemoteRun): medido por el revisor con el stub de test_remoterun, donde va
    // su prueba de punta a punta; aqui, la puerta
    for var Gesto in [Dic(['command', 'tap', 'x', '1', 'y', '1']), Dic(['command', 'type', 'text', 'x']),
      Dic(['command', 'key', 'code', 'Enter']), Dic(['command', 'overview']), Dic(['command', 'windows']),
      Dic(['command', 'raise', 'window', 'x']), Dic(['command', 'screenshot', 'out', Tmpdir3]),
      Dic(['command', 'screenshot', 'project', Paspath]), Dic(['command', 'status', 'project', Paspath])] do
    begin
      Args := Mas(Gesto, ['profile', 'zz-no-existe']);
      var Extra := '';
      for var X in ['out', 'project'] do
        if Args.Trae(X) then
          Extra := Extra + ' ' + X + '=';
      Llama_('delphi_desktop', Args, RO_TOKEN);
      Check(Format('ro: desktop %s%s ACTUA o escribe: RECHAZADO a la entrada (2ab)', [Args.Debe('command').Txt, Extra]), Es(Body, SR_READ_ONLY_FMT) and
        ((Extra = '') or Body.Contains(Extra.Trim)), Dijo);
    end;
    // sin out=, lo para SU puerta: la lista de dispositivos del workspace (ADB-006), no un rechazo cualquiera (revisor del
    // 2ab)
    Llama_('delphi_adb', ['command', 'screenshot'], RO_TOKEN);
    Check('ro: adb screenshot sin out= pasa la tabla y lo juzgan sus dispositivos (ADB-006) (2ab)',
      not Es(Body, SR_READ_ONLY_FMT) and Es(Body, SR_ADB_ALLOWLIST_DEVICE),
      Dijo);
    Llama_('delphi_adb', ['command', 'screenshot', 'out', PngRo], RO_TOKEN);
    Check('ro: adb screenshot CON out= RECHAZADO a la entrada, sin fichero (2ab)', Es(Body, SR_READ_ONLY_FMT) and
      Body.Contains('screenshot out=') and not Existe(PngRo), Dijo);
    // la regla es UNA (out= escribe, sea cual sea el comando), y lee el argumento como el binder: "Out" tambien cuenta
    Llama_('delphi_adb', ['command', 'screenshot', 'Out', PngRo], RO_TOKEN);
    Check('ro: ...y "Out" (otra grafia) tambien: RECHAZADO a la entrada', Es(Body, SR_READ_ONLY_FMT) and not Existe(PngRo),
      Dijo);
    // rename_symbol: apply se niega A LA ENTRADA (antes lo negaba el escritor al llegar a escribir, con otro texto)
    Llama_('delphi_rename_symbol', ['path', Paspath, 'line', 0, 'character', 5, 'newname', 'Otra', 'mode', 'apply'],
      RO_TOKEN);
    Check('ro: rename_symbol apply RECHAZADO en RO a la entrada (READ-002)', Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    Llama_('delphi_git', ['repo', Repo_, 'command', 'tag'], RO_TOKEN);
    Check('ro: git tag sin name (listar) permitido en RO (git contesta)', (Code = 200) and not Es(Body, SR_READ_ONLY_FMT) and
      DeLaTool(Body).StartsWith('exit=0'), Dijo);
    // tag with a message = annotated tag = a WRITE. The gate must catch it even without a name (it only looked at args before
    // — field audit).
    Llama_('delphi_git', ['repo', Repo_, 'command', 'tag', 'message', 'v1'], RO_TOKEN);
    Check('ro: git tag con message (anotado) RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    // jail/file-write escape: diff --output must be refused (would let a read-only client write a file anywhere on disk).
    // 1.19.0: sin args la opcion ni se puede escribir: GIT-068 y nada hecho
    Llama_('delphi_git', ['repo', Repo_, 'command', 'diff', 'args', '--output=' + Tmpdir3 + '\PWN.txt'], RO_TOKEN);
    Check('ro: git diff con args --output: GIT-068, no llega a git (ni a la jaula)', Es(Body, SR_GIT_ARGS_RETIRADO) and
      Rechazado(DeLaTool(Body)) and not LlegoAGit(DeLaTool(Body)) and not Es(Body, SR_JAIL_FMT),
      Dijo);
    Check('ro: git diff --output no escribio el fichero', not Existe(Tmpdir3 + '\PWN.txt'), Tmpdir3);
    // The read-only decision itself was bypassable by SPELLING: the gate read 'command' case-sensitively while the RTTI binder
    // resolves it ignoring case and '_', so "Command" made the gate see no command at all (delphi_config -> treated as "view",
    // a read) while the handler received add-platform and wrote the .dproj.
    var Dproj := Paspath.Replace('.pas', '.dproj');
    var Before: string;
    if Existe(Dproj) then
      Before := Crudo(Dproj)
    else
      Before := '';
    var Mtime: string;
    if Before <> '' then
      Mtime := SelloDe(Dproj)
    else
      Mtime := '';
    for var Spelling in ['Command', 'COMMAND', 'com_mand'] do
    begin
      Llama_('delphi_config', ['repo', Repo_, 'project', Dproj, Spelling, 'add-platform', 'platform', 'Linux64'],
        RO_TOKEN);
      Check(Format('ro: delphi_config con "%s" sigue siendo SOLO LECTURA', [Spelling]), Es(Body, SR_READ_ONLY_FMT),
        Dijo);
    end;
    // SIEMPRE: sin el .dproj de la muestra no hay nada que medir, y eso es un FAIL, no un check que desaparece
    Check('ro: el .dproj no fue modificado por el escape de mayusculas', (Before <> '') and Existe(Dproj) and
      (Crudo(Dproj) = Before) and (SelloDe(Dproj) = Mtime),
      IfThen((Before <> ''), Dproj, 'no hay .dproj de la muestra: ' + Dproj));
    // same class on git: an annotated tag hidden behind "Message" sin args: SOLO el "Message" lo convierte en escritura (con
    // args='v9' ya lo era, y el check no vigilaba la ortografia)
    Llama_('delphi_git', ['repo', Repo_, 'command', 'tag', 'Message', 'x'], RO_TOKEN);
    Check('ro: git tag anotado via "Message" RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    // delphi_report is the ONE write available read-only, by design: the restricted agents are the ones most likely to hit a
    // wall.
    Llama_('delphi_report', ['message', 'Reporte desde credencial de solo lectura.', 'title', 'RO puede reportar',
      'from', 'test_http_auth'], RO_TOKEN);
    Check('ro: delphi_report PERMITIDO en RO (canal de feedback)', (Code = 200) and Es(Body, SN_REPORT_OK_FMT),
      Dijo);
    // delphi_config: view reads (OK in RO), add-platform writes (refused)
    Llama_('delphi_config', ['command', 'view', 'project', Paspath.Replace('.pas', '.dproj')], RO_TOKEN);
    Check('ro: delphi_config view NO da SOLO LECTURA (y la vista corre)', not Es(Body, SR_READ_ONLY_FMT) and (Code = 200) and
      not Fallo(DeLaTool(Body)), Dijo);
    Llama_('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project',
      Paspath.Replace('.pas', '.dproj')], RO_TOKEN);
    Check('ro: delphi_config add-platform RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    // delphi_paserver is read-only, always available
    Llama_('delphi_paserver', ['command', 'platforms'], RO_TOKEN);
    Check('ro: delphi_paserver PERMITIDO en RO', (Code = 200) and not Es(Body, SR_READ_ONLY_FMT) and
      not MatchStr(Resultado(DeLaTool(Body)), ['INTERNAL', 'NO_ANSWER']),
      Dijo);
    // delphi_components is pure read (a registry listing, no process spawned): fine in RO, and any RAD install registers
    // Embarcadero's own design packages, so the unfiltered list always mentions them
    Llama_('delphi_components', [], RO_TOKEN);
    Check('ro: delphi_components PERMITIDO en RO y lista packages', (Code = 200) and not Es(Body, SR_READ_ONLY_FMT) and
      Body.Contains('Embarcadero'), Dijo);
    Llama_('delphi_components', ['filter', 'zz-no-existe-zz'], RO_TOKEN);
    Check('ro: delphi_components filter sin resultados responde honesto', Es(Body, SN_COMPONENTS_NONE_FMT),
      Dijo);
    // delete/move are mutating: refused read-only
    Llama_('delphi_delete', ['path', Paspath], RO_TOKEN);
    Check('ro: delphi_delete RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    Llama_('delphi_move', ['path', Paspath, 'dest', Paspath + '.x'], RO_TOKEN);
    Check('ro: delphi_move RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT), Dijo);
    // un nombre que no es tool: "no existe", no READ-002 "escribe o actua" (la tabla de accesos cierra lo que no declara y la
    // puerta iba antes del registro; octava pasada de Fable)
    Llama_('delphi_reed', ['path', Paspath], RO_TOKEN);
    Check('ro: una tool que no existe contesta que no existe, no READ-002 (ROJO contra r1222v)',
      Es(Body, SR_SYS_TOOL_NOT_FOUND_FMT) and not Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    Llama_('delphi_git', ['repo', Repo_, 'command', 'push'], RO_TOKEN);
    Check('ro: git push RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT), Dijo);
    Llama_('delphi_upload', ['path', Tmpdir3 + '\x.bin', 'offset', 0, 'chunkbase64', 'AAAA'], RO_TOKEN);
    Check('ro: delphi_upload RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    Llama_('delphi_git', ['repo', Repo_, 'command', 'clone', 'message', 'https://example.com/x.git'], RO_TOKEN);
    Check('ro: git clone RECHAZADO en RO', Es(Body, SR_READ_ONLY_FMT), Dijo);
    Llama_('delphi_edit', ['path', Paspath, 'old', 'interface', 'new', 'interface'], TOKEN);
    Check('ro: token completo SI pasa la puerta', (Code = 200) and not Es(Body, SR_READ_ONLY_FMT),
      Dijo);
    // v0.98 final (David): el anonimo NO EXISTE - o un workspace con su token o 401, sin modo abierto ni de solo lectura sin
    // credencial
    Llama_('delphi_list', ['root', Tmpdir3, 'pattern', '*.pas'], '');
    Check('ro: anonimo = 401 SIEMPRE (el anonimo murio en v0.98)', Code = 401,
      Dijo);
    Llama_('delphi_edit', ['path', Paspath, 'old', 'interface', 'new', 'interface // y'], '');
    Check('ro: anonimo tampoco edita: 401', Code = 401, Dijo);
    Llama_('delphi_list', ['root', Repo_], 'wrong-token');
    Check('ro: token erroneo sigue siendo 401', Code = 401, Dijo);
  finally
    Borra(Tmpdir3);
  end;
  // /files: direct download route + delphi_fetch link-only for big files Born in the field (2026-08-21): a 72 MB PAServer
  // installer pulled as base64 chunks through an agent's context. Bytes travel as HTTP now - same exe, same port, same Bearer
  // gate, same read jail.
  var FilesPort := PuertoLibre;
  // fixed, see above
  var Tmpdir4 := OtraCarpeta('http-files');
  var Jail4 := Tmpdir4 + '\jail';
  CreaCarpeta(Jail4 + '\sub');
  CreaCarpeta(Tmpdir4 + '\outside');
  try
    var Exe4 := CopiaExe(Tmpdir4, []);
    var Small := Jail4 + '\small.txt';
    EscribeCrudo(Small, 'hola mundo'#13#10);
    // > 1 MB threshold (4 MB until 1.13.1)
    var Bigdata := Azar((5 * 1024) * 1024 + 17);
    var Big := Jail4 + '\big.bin';
    EscribeCrudo(Big, Bigdata);
    var BigSha := Sha256De(Bigdata);
    EscribeCrudo(Tmpdir4 + '\outside\secret.txt', 'no me bajes');
    EscribeDos(Tmpdir4 + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace]'#10'Roots=%s'#10#10'[Workspace.Op]'#10'Token=%s'#10'ReadOnlyToken=%s'#10'Roots=%s'#10, [FilesPort, Jail4, TOKEN, RO_TOKEN, Jail4]));
    var Proc4 := ArrancaHttp(FilesPort, nil, Exe4, True);
    URL := Format('http://127.0.0.1:%d/mcp', [FilesPort]);
    LA_BASE := Format('http://127.0.0.1:%d', [FilesPort]);
    // D:\x -> srvd:\x
    var Vjail := Virtual(Jail4);
    Baja(Vjail + '\small.txt', '');
    Check('files: sin token -> 401', Code = 401, IntToStr(Code));
    Baja(Vjail + '\small.txt', RO_TOKEN);
    Check('files: token RO descarga el fichero (bytes identicos)', (Code = 200) and (H.Cuerpo = 'hola mundo'#13#10),
      EnCrudo);
    Check('files: Content-Disposition con el nombre', H.Cabecera('Content-Disposition').Contains('small.txt'),
      H.Cabecera('Content-Disposition'));
    Check('files: X-File-SHA256 correcto', H.Cabecera('X-File-SHA256').ToLower = Sha256De('hola mundo'#13#10),
      H.Cabecera('X-File-SHA256'));
    Baja(Virtual(Tmpdir4 + '\outside\secret.txt'), TOKEN);
    Check('files: fuera de la jaula -> 403 FUERA', (Code = 403) and Es(DeUtf8(H.Cuerpo), SR_JAIL_FMT),
      EnCrudo);
    // (revisor de baterias, 18-oct-2026) EL lector de la fuga: aqui solo se miraba la letra tras una comilla
    Check('files: el rechazo no ensena letras reales', FugaDeLetra(DeUtf8(H.Cuerpo), [Copy(Jail4, 1, 1)]) = nil,
      Copy(H.Cuerpo, 1, 160));
    Baja(Vjail + '\sub', TOKEN);
    // un directorio donde va un fichero es la peticion mal hecha (FILE-001 INVALID_PARAM): 400, por el resultado de la
    // negativa (septima revision)
    Check('files: directorio -> 400', (Code = 400) and Es(DeUtf8(H.Cuerpo), SR_FILES_DIR),
      EnCrudo);
    Baja(Vjail + '\nada.bin', TOKEN);
    Check('files: no existe -> 404', Code = 404, EnCrudo);
    Baja('', TOKEN, LA_BASE + '/files');
    Check('files: sin path -> 400', Code = 400, EnCrudo);
    H := PostSuelto(LA_BASE + '/files?path=' + TNetEncoding.URL.Encode(Vjail + '\small.txt'), '', TOKEN);
    Code := H.Codigo;
    Check('files: POST -> 405', Code = 405, IntToStr(Code));
    Baja('srvz:\Windows\win.ini', TOKEN);
    Check('files: unidad no servida rechazada POR NOMBRE (sin tocar disco)', (Code = 403) and
      Es(DeUtf8(H.Cuerpo), SR_FILES_UNIDAD_VIRTUAL_NO_SERVIDA_FMT) and not H.Cuerpo.Split(['srvz:'])[0].Contains('Windows'),
      EnCrudo);
    Baja('sub\x.txt', TOKEN);
    // la misma negativa que a toda tool (GUARD-021): /files tenia un segundo lector de "ruta relativa" con su propio texto
    // (FILE-030)
    Check('files: ruta relativa -> 400 GUARD-021 (la puerta de todos)', (Code = 400) and
      Es(DeUtf8(H.Cuerpo), SR_GUARD_RUTA_RELATIVA_FMT), EnCrudo);
    // delphi_fetch: small file = chunk + link; big file = link ONLY
    Llama_('delphi_fetch', ['path', Vjail + '\small.txt'], TOKEN);
    var Js := TJson.De(DeLaTool(Body));
    Check('fetch: fichero pequeno trae chunkBase64 Y download', Js.Trae('chunkBase64') and
      Js['download'].Txt.StartsWith('/files?path=srv'), Copy(Body, 1, 200));
    Llama_('delphi_fetch', ['path', Vjail + '\big.bin'], TOKEN);
    Js := TJson.De(DeLaTool(Body));
    Check('fetch: fichero > 1 MB responde SOLO enlace (sin chunk, con sha256)', not Js.Trae('chunkBase64') and
      (Js['bytes'].Num = 0) and (Js['sha256'].Txt = BigSha) and Js.Trae('download') and Es(Js['note'].Txt, SN_FETCH_BIG_FMT),
      Copy(Body, 1, 300));
    Check('fetch: la respuesta del fichero grande es corta', Length(Body) < 4000, IntToStr(Length(Body)));
    Baja('', RO_TOKEN, LA_BASE + Js.Debe('download').Txt);
    Check('files: el enlace de fetch baja el fichero grande integro (sha256 OK)', (Code = 200) and
      (Sha256De(H.Cuerpo) = BigSha) and (H.Cabecera('X-File-SHA256').ToLower = BigSha),
      Format('%s %d bytes', [IntToStr(Code), Length(H.Cuerpo)]));
    Llama_('delphi_fetch', ['path', Vjail + '\big.bin', 'maxbytes', 1048576], TOKEN);
    Js := TJson.De(DeLaTool(Body));
    Check('fetch: maxbytes<=1MB explicito SI trae chunk del fichero grande (opt-in)', Js.Trae('chunkBase64') and
      (Js['bytes'].Num = 1048576), Copy(Body, 1, 200));
    // Captures are the SERVER's own work and live in its temp folder (2af of 1.18.2); the download route consumes THOSE
    // (test_captura_puertas_1182 E3). A png shaped like a capture planted in the WORKSPACE is not ours: /files serves it like
    // any file of the jail and leaves it.
    var Capdir := Jail4 + '\' + TEMPORALES + '\desktop';
    CreaCarpeta(Capdir);
    var Cap := Capdir + '\desktop-bateria-20260925-000000000-cafe02.png';
    var Cappayload := #$0089'PNG' + Azar(5000);
    EscribeCrudo(Cap, Cappayload);
    Baja(Vjail + '\__delphi-temp\desktop\desktop-bateria-20260925-000000000-cafe02.png', TOKEN);
    Check('files: un png con forma de captura en el workspace se sirve entero', (Code = 200) and (H.Cuerpo = Cappayload),
      Format('%s %d bytes', [IntToStr(Code), Length(H.Cuerpo)]));
    Check('files: ...pero no es nuestro y no se borra', Existe(Cap), Cap);
  finally
    Borra(Tmpdir4);
  end;
  // session expiry: [Server] SessionTimeoutMinutes 1.0.17: a session idle longer than the timeout is DEAD - 404 with the
  // reason, the same door an id this process never issued already got - and initialize opens a new one. Six seconds here
  // (decimals are accepted for exactly this). Eran 3 s con tramos de 2: un segundo de margen, que una peticion lenta con la
  // maquina cargada se comia. Los tramos y la espera salen del plazo, con 2 s de margen
  var TTLMIN := 0.1;
  var TTLS := TTLMIN * 60;
  // cada tramo MENOR que el plazo; los dos juntos, MAYOR
  var Tramo_ := TTLS - 2;
  // sin tocarla, MAS que el plazo entero
  var Caduca := TTLS + 2;
  var TTLPort := PuertoLibre;
  var Tmpdir5 := OtraCarpeta('http-ttl');
  try
    var Exe5 := CopiaExe(Tmpdir5, []);
    EscribeDos(Tmpdir5 + '\settings.ini', '[Server]' + #10 + Format('Port=%d', [TTLPort]) + #10 + 'BindIP=127.0.0.1' + #10 +
      Punto('SessionTimeoutMinutes=%g', [TTLMIN]) + StringOfChar(#10, 2) + '[Workspace.Op]' + #10 +
      Format('Token=%s', [TOKEN]) + #10 + Format('Roots=%s', [Tmpdir5]) + #10);
    var Proc5 := ArrancaHttp(TTLPort, nil, Exe5, True);
    // Accept: application/json a secas, como el post() de arriba
    URL := Format('http://127.0.0.1:%d/mcp', [TTLPort]);
    Post(Init, TOKEN);
    var Sid5 := H.Cabecera('Mcp-Session-Id');
    Check('ttl: initialize da sesion', (Code = 200) and (Sid5 <> ''), Dijo);
    var WS_2 := Dic(['jsonrpc', '2.0', 'id', 3, 'method', 'tools/call', 'params',
      Obj(['name', 'delphi_workspace', 'arguments', Obj([])])]);
    Post(WS_2, TOKEN, Sid5);
    try
      Srv_ := TJson.De(DeLaTool(Body)).Debe('server');
    except
      Srv_ := TJson.De('{}');
    end;
    Check('ttl: delphi_workspace publica sessions y sessionTimeoutMinutes', (Srv_['sessions'].Num(0) >= 1) and
      (Abs(Flotante(UnoUOtro(Srv_['sessionTimeoutMinutes'].Txt, '-1')) - TTLMIN) < 1e-6), Copy(Srv_.Txt, 1, 200));
    // (5-oct-2026: la version fijada que no esta ya no se mide aqui - un servidor sin su Delphi no arranca; test_un_delphi U5)
    // (revisor de baterias de la 1.27) dos tramos: cada uno MENOR que el plazo y los dos juntos MAYOR. Con uno solo de 1,5 s
    // la sesion seguia viva aunque ninguna peticion la tocara
    Sleep(Round(Tramo_ * 1000));
    Post(['jsonrpc', '2.0', 'id', 4, 'method', 'tools/list', 'params', Obj([])], TOKEN, Sid5);
    var Viva := (Code = 200) and Body.Contains('delphi_build');
    Sleep(Round(Tramo_ * 1000));
    Post(['jsonrpc', '2.0', 'id', 41, 'method', 'tools/list', 'params', Obj([])], TOKEN, Sid5);
    Check(Punto('ttl: cada peticion la toca (%g s + %g s, mas que el plazo entero de %g, sigue viva)',
      [Tramo_, Tramo_, TTLS]), Viva and (Code = 200) and Body.Contains('delphi_build'),
      Dijo);
    Sleep(Round(Caduca * 1000));
    Post(['jsonrpc', '2.0', 'id', 5, 'method', 'tools/list', 'params', Obj([])], TOKEN, Sid5);
    Check(Punto('ttl: %g s sin usarla -> 404 "Session expired" con el plazo', [Caduca]), (Code = 404) and
      Es(Body, SR_SESSION_EXPIRED_FMT) and Body.Contains(Punto('%g', [TTLMIN])),
      Dijo);
    Post(Init, TOKEN, Sid5);
    var Sid5b := H.Cabecera('Mcp-Session-Id');
    Check('ttl: initialize con la sesion caducada abre otra nueva', (Code = 200) and (Sid5b <> '') and (Sid5b <> Sid5),
      Dijo);
    Post(['jsonrpc', '2.0', 'id', 6, 'method', 'tools/list', 'params', Obj([])], TOKEN, Sid5b);
    Check('ttl: la nueva sirve', (Code = 200) and Body.Contains('delphi_build'),
      Dijo);
    // una sesion sin clientInfo tambien se registra (antes: sin nombre, sin sesion, 404)
    Post(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params', Obj(['protocolVersion', '2025-06-18', 'capabilities', Obj([])])], TOKEN);
    var Sid5c := H.Cabecera('Mcp-Session-Id');
    // SIN sesion no hay nada que usar: un tools/list sin Mcp-Session-Id tambien contesta 200, y eso es lo que dejaba pasar
    // este check (26-sep: ese initialize contestaba 200 con un Access violation dentro y ninguna sesion). El detalle ensena lo
    // que dijo.
    var Abre5 := Code;
    if Sid5c <> '' then
      Post(['jsonrpc', '2.0', 'id', 7, 'method', 'tools/list', 'params', Obj([])], TOKEN, Sid5c);
    Check('ttl: initialize SIN clientInfo tambien registra la sesion', (Abre5 = 200) and (Sid5c <> '') and (Code = 200), Format('%d %s', [Abre5, Dijo]));
  finally
    Borra(Tmpdir5);
  end;
end;

initialization
  Apunta('http_auth', 'http battery', THttpAuth);

end.
