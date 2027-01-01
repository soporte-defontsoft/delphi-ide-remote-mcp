unit Bat.Protocolo2026;

{ V60 de la 1.25: el protocolo MCP 2026-07-28, sin handshake ni sesiones, junto al de siempre.

  Lo que dice la revision y aqui se mira: server/discover existe (es un MUST); una peticion con la
  version moderna en su _meta se sirve sin estado, con version, capacidades y cabeceras juzgadas; un
  initialize sigue dando su sesion, y una sesion muerta sigue contestando 404. La identidad de una
  peticion moderna es el nombre que trae, saneado, y sin nombre (o con uno que el saneado vacia) es
  una identidad propia, NUNCA la del operador: la misma regla de V111 y V159. Antes de este punto el
  sondeo server/discover de Claude Code y de Hermes oia -32601 y caian a initialize (medido el 25-oct).

  De tests\python\test_protocolo_2026.py. }

interface

implementation

uses
  System.JSON, System.StrUtils, System.SysUtils, Lsp.Papelera, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'bateria-2026';

type
  TProtocolo2026 = class(TPrueba)
  strict private
    Cli: TCliente;
    procedure CheckError(const ANombre: string; const R: TRespuestaHttp; AEstado, ACodigo: Integer; const AMensaje: string = '';
      const ANombra: string = '');
    function Llama_(const Nombre, Tool: string; const Args: array of const): string;
  public
    procedure Mide; override;
  end;

const
  META = 'io.modelcontextprotocol/';

function ElError(const AMensaje: string): TJson;
begin
  Result := TJson.De(AMensaje)['error'];
end;

function ElResultado(const AMensaje: string): TJson;
begin
  Result := TJson.De(AMensaje)['result'];
end;

{ Un campo suyo cuyo nombre lleva puntos, como los de _meta. }
function DeMeta(const AResultado: TJson; const AQue: string): TJson;
begin
  Result := TJson.De('');
  var M := AResultado['_meta'];
  var I := IndexStr(META + AQue, M.Textos);
  if I >= 0 then
    Result := M.Valores[I];
end;

{ Ese error del protocolo (0 en AEstado, sea cual sea el de HTTP), con ese mensaje y nombrando eso. }
procedure TProtocolo2026.CheckError(const ANombre: string; const R: TRespuestaHttp; AEstado, ACodigo: Integer; const AMensaje, ANombra: string);
begin
  var E := ElError(R.Mensaje);
  Check(ANombre, ((AEstado = 0) or (R.Codigo = AEstado)) and (E['code'].Num(0) = ACodigo) and ((AMensaje = '') or
    Es(E['message'].Txt, AMensaje)) and ((ANombra = '') or E['message'].Txt.Contains(ANombra)), Dice([R.Codigo, Copy(R.Cuerpo, 1, 400)]));
end;

function TProtocolo2026.Llama_(const Nombre, Tool: string; const Args: array of const): string;
begin
  Result := LlamaModerna(Cli, Nombre, Tool, Obj(Args), 120);
end;

procedure TProtocolo2026.Mide;
var
  R: TRespuestaHttp;

  function Workspace: TJSONObject;
  begin
    Result := Obj(['name', 'delphi_workspace', 'arguments', TJSONObject.Create]);
  end;

begin
  for var Name in ['a.txt', 'b.txt', 'c.txt'] do
    EscribeCrudo(Jaula + '\' + Name, Name);
  var Port := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Jaula]));
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  Cli := Cliente(Port, TOKEN);
  // D - server/discover: un MUST de la revision
  R := Moderna(Cli, 'server/discover', nil, 'alice');
  var E := ElResultado(R.Mensaje);
  Check('D1 server/discover contesta, sin sesion', (R.Codigo = 200) and E.Algo and (R.Cabecera('Mcp-Session-Id') = ''), Dice([R.Codigo,
    Copy(R.Mensaje, 1, 400)]));
  Check('D2 dice las versiones: la moderna y la del handshake', MatchStr(PROTOCOLO_MODERNO, E['supportedVersions'].Textos) and
    MatchStr(PROTOCOLO, E['supportedVersions'].Textos), E['supportedVersions'].Txt);
  Check('D3 dice sus capacidades', E['capabilities'].Trae('tools'), E['capabilities'].Txt);
  Check('D4 resultType complete y su serverInfo en _meta', (E['resultType'].Txt = 'complete') and DeMeta(E, 'serverInfo')['version'].Algo,
    Copy(E.Txt, 1, 400));
  Check('D5 las pistas de cache: ttlMs >= 0 y private (lo que ve depende del token)', (E['ttlMs'].Num >= 0) and (E['cacheScope'].Txt = 'private'),
    Copy(E.Txt, 1, 400));
  // V - version y campos obligatorios
  R := Moderna(Cli, 'server/discover', nil, 'bateria', '1900-01-01');
  Check('V1 una version que no existe: 400, -32022, con las que hay y la pedida', (R.Codigo = 400) and (ElError(R.Mensaje)['code'].Num(0) = -32022) and
    Es(ElError(R.Mensaje)['message'].Txt, SR_SYS_VERSION_NO_SOPORTADA_FMT) and
    MatchStr(PROTOCOLO_MODERNO, ElError(R.Mensaje)['data']['supported'].Textos) and
    (ElError(R.Mensaje)['data']['requested'].Txt = '1900-01-01'), Dice([R.Codigo, Copy(R.Cuerpo, 1, 400)]));
  CheckError('V2 sin clientCapabilities: 400, -32602, y lo nombra', Moderna(Cli, 'tools/list', nil, 'bateria', PROTOCOLO_MODERNO, False), 400,
    -32602, SR_SYS_META_FALTA_FMT, META + 'clientCapabilities');
  CheckError('V3 server/discover sin version en ninguna parte: 400, y un error de esta revision', Moderna(Cli, 'server/discover', nil,
    'bateria', '', True, ['MCP-Protocol-Version']), 400, -32020);
  // H - cabeceras (solo HTTP): -32020 con 400, y nada se ejecuta
  for var N := 1 to 3 do
  begin
    var C := (if N = 1 then 'MCP-Protocol-Version' else if N = 2 then 'Mcp-Method' else 'Mcp-Name');
    CheckError(Format('H%d sin %s: 400, -32020, y la nombra', [N, C]), Moderna(Cli, 'tools/call', Workspace, 'bateria', PROTOCOLO_MODERNO, True,
      [C]), 400, -32020, SR_SYS_CABECERA_FALTA_FMT, C);
  end;
  CheckError('H4 Mcp-Method distinta del cuerpo: 400, -32020', Moderna(Cli, 'tools/call', Workspace, 'bateria', PROTOCOLO_MODERNO, True, nil,
    ['Mcp-Method: tools/list']), 400, -32020, SR_SYS_CABECERA_DISTINTA_FMT);
  CheckError('H5 Mcp-Name distinta del cuerpo: 400, -32020', Moderna(Cli, 'tools/call', Workspace, 'bateria', PROTOCOLO_MODERNO, True, nil,
    ['Mcp-Name: delphi_read']), 400, -32020, SR_SYS_CABECERA_DISTINTA_FMT);
  CheckError('H6 la cabecera de version distinta de la del _meta: -32020', Moderna(Cli, 'tools/call', Workspace, 'bateria', PROTOCOLO_MODERNO,
    True, nil, ['MCP-Protocol-Version: ' + PROTOCOLO]), 0, -32020);
  // el nombre de la cabecera no distingue mayusculas; su valor si
  R := Moderna(Cli, 'tools/call', Workspace, 'bateria', PROTOCOLO_MODERNO, True, ['Mcp-Name', 'Mcp-Method'], ['mcp-name: delphi_workspace',
    'MCP-METHOD: tools/call']);
  Check('H7 los nombres de cabecera no distinguen mayusculas', (R.Codigo = 200) and ElResultado(R.Mensaje).Algo, Copy(R.Cuerpo, 1, 300));
  R := Moderna(Cli, 'tools/call', Workspace, 'bateria', PROTOCOLO_MODERNO, True, nil, ['Mcp-Name: =?base64?' + EnBase64('delphi_workspace') +
    '?=']);
  Check('H8 Mcp-Name en Base64 se decodifica antes de comparar', (R.Codigo = 200) and ElResultado(R.Mensaje).Algo, Copy(R.Cuerpo, 1, 300));
  CheckError('H9 un Base64 que no lo es: -32020', Moderna(Cli, 'tools/call', Workspace, 'bateria', PROTOCOLO_MODERNO, True, nil,
    ['Mcp-Name: =?base64?***?=']), 0, -32020);
  // la cabecera dice moderno y el cuerpo no trae su _meta: no pasa como una peticion sin sesion
  var Url := (Cli as THttp).Url;
  R := PostSuelto(Url, EnJson(Obj(['jsonrpc', '2.0', 'id', 91, 'method', 'tools/call', 'params', Workspace])), TOKEN, '', ACEPTA_STREAMABLE, 60,
    ['MCP-Protocol-Version: ' + PROTOCOLO_MODERNO, 'Mcp-Method: tools/call', 'Mcp-Name: delphi_workspace']);
  Check('H10 cabecera moderna y cuerpo sin su _meta: 400, -32020', (R.Codigo = 400) and R.Cuerpo.Contains('-32020'), Dice([R.Codigo,
    Copy(R.Cuerpo, 1, 200)]));
  // T - resultados
  R := Moderna(Cli, 'tools/list');
  E := ElResultado(R.Mensaje);
  Check('T1 tools/list sin sesion, con resultType, ttlMs y cacheScope', (R.Codigo = 200) and (R.Cabecera('Mcp-Session-Id') = '') and
    (Length(E['tools'].Lista) > 10) and (E['resultType'].Txt = 'complete') and (E['ttlMs'].Num >= 0) and (E['cacheScope'].Txt = 'private'),
    Copy(E.Txt, 1, 300));
  // (revisor de baterias de la 1.27) dos listas vacias eran "el mismo orden": la segunda trae las tools
  var Dos := ElResultado(Moderna(Cli, 'tools/list').Mensaje);
  Check('T2 tools/list en orden determinista', (Length(Dos['tools'].Lista) > 10) and Iguales(Dos.TextosDe(['tools', 'name']), E.TextosDe(['tools',
    'name'])), Copy(Dos.Txt, 1, 200));
  R := Moderna(Cli, 'tools/call', Workspace);
  E := ElResultado(R.Mensaje);
  Check('T3 tools/call sin sesion: resultType, serverInfo y su contenido', (R.Codigo = 200) and (R.Cabecera('Mcp-Session-Id') = '') and
    (E['resultType'].Txt = 'complete') and DeMeta(E, 'serverInfo').Algo and TextoDe(TJson.De(R.Mensaje)).Contains('roots'), Copy(E.Txt, 1, 300));
  Check('T4 tools/call no lleva pistas de cache', E.Algo and not E.Trae('ttlMs') and not E.Trae('cacheScope'), Copy(E.Txt, 1, 200));
  E := ElResultado(Moderna(Cli, 'resources/list').Mensaje);
  Check('T5 resources/list lleva sus pistas', (E['resultType'].Txt = 'complete') and E.Trae('ttlMs'), Copy(E.Txt, 1, 200));
  CheckError('T6 un recurso que no existe: -32602 (la revision retira -32002)', Moderna(Cli, 'resources/read', Obj(['uri', 'no://existe'])), 0,
    -32602);
  CheckError('T7 un metodo que no existe: 404 con -32601', Moderna(Cli, 'no/existe'), 404, -32601);
  CheckError('T8 ping lo retira la revision: 404 con -32601', Moderna(Cli, 'ping'), 404, -32601);
  // un error de la TOOL no es un error del protocolo: su 200 de siempre. (revisor de baterias de la 1.27) el 200 solo no decia que
  // la tool NEGO: un exito tambien es 200. Es una negativa de la tool, dentro del result (isError)
  R := Moderna(Cli, 'tools/call', Obj(['name', 'delphi_read', 'arguments', Obj(['path', Jaula + '\no.txt'])]));
  Check('T9 lo que niega una tool sigue siendo un 200', (R.Codigo = 200) and not ElError(R.Mensaje).Algo and
    ElResultado(R.Mensaje)['isError'].Si and Rechazado(TextoDe(TJson.De(R.Mensaje))), Dice([R.Codigo, Copy(R.Mensaje, 1, 300)]));
  // I - identidad: el nombre de cada peticion, nunca el operador
  var T := Llama_('alice', 'delphi_messages', ['command', 'check']);
  Check('I1 el buzon usa el nombre de la peticion', T.Contains('alice'), Copy(T, 1, 150));
  Llama_('alice', 'delphi_delete', ['path', Jaula + '\a.txt']);
  var Ca := Copias(Jaula, 'a.txt', CAJON_BORRADOS);
  Check('I2 la copia lleva su marca de duena', (Ca <> nil) and BytesDe(MarcaDe(Ca[0])).Trim.EndsWith('alice'), Junta(Ca));
  Exige(Ca <> nil, 'no hay copia de a.txt');
  T := Llama_('bob', 'delphi_delete', ['path', Ca[0], 'purge', True]);
  Check('I3 otro nombre no purga esa copia', Rechazado(T) and Es(T, SR_FILE_PURGE_NOT_YOURS_FMT) and Existe(Ca[0]), Copy(T, 1, 200));
  // (con nombre vacio: el _meta lo trae, y no dice nada; en LlamaModerna '' es no traerlo)
  for var N := 0 to 2 do
  begin
    var Q := (if N = 0 then 'I4 sin nombre' else if N = 1 then 'I5 con nombre vacio' else 'I6 con un nombre que el saneado vacia');
    var P := Obj(['name', 'delphi_delete', 'arguments', Obj(['path', Ca[0], 'purge', True])]);
    if N = 1 then
    begin
      P := ParamsModernos(P, 'x');
      var M := P.GetValue<TJSONObject>('_meta');
      M.RemovePair(META + 'clientInfo').Free;
      M.AddPair(META + 'clientInfo', Obj(['name', '', 'version', '1']));
      R := PostSuelto(Url, EnJson(Obj(['jsonrpc', '2.0', 'id', 77, 'method', 'tools/call', 'params', P])), TOKEN, '', ACEPTA_STREAMABLE, 60,
        ['MCP-Protocol-Version: ' + PROTOCOLO_MODERNO, 'Mcp-Method: tools/call', 'Mcp-Name: delphi_delete']);
      T := '';
      for var Uno in MensajesDe(R.Cuerpo) do
        T := T + TextoDe(TJson.De(Uno));
    end
    else
      T := TextoDe(TJson.De(Moderna(Cli, 'tools/call', P, IfThen(N = 2, '...')).Mensaje));
    Check(Format('%s NO es el operador: no purga la copia de otro', [Q]), Rechazado(T) and Es(T, SR_FILE_PURGE_NOT_YOURS_FMT) and Existe(Ca[0]),
      Copy(T, 1, 200));
  end;
  T := Llama_('alice', 'delphi_delete', ['path', Ca[0], 'purge', True]);
  Check('I7 su duena si la purga, sin sesion ninguna', Abre(T, SN_FILE_PURGED_FMT) and not Existe(Ca[0]), Copy(T, 1, 200));
  // L - el de siempre, intacto, a la vez y en el mismo sitio
  var Carol := Cliente(Port, TOKEN, 120, 'carol');
  Check('L1 initialize sigue dando su sesion', (Carol.Sesion <> '') and Carol.Inicio.Contains('protocolVersion'), Copy(Carol.Inicio, 1, 300));
  T := Carol.Call('delphi_messages', ['command', 'check']);
  Check('L2 la sesion sigue diciendo quien eres', T.Contains('carol'), Copy(T, 1, 150));
  R := Moderna(Cli, 'tools/list', nil, 'bateria', PROTOCOLO_MODERNO, True, nil, nil, Carol.Sesion);
  Check('L3 una peticion moderna ni repite ni usa la sesion', (R.Codigo = 200) and (R.Cabecera('Mcp-Session-Id') = ''), IntToStr(R.Codigo));
  R := Moderna(Cli, 'tools/list', nil, 'bateria', PROTOCOLO_MODERNO, True, nil, nil, '{MUERTA-2026}');
  Check('L4 una moderna con una sesion muerta en la cabecera: se ignora, no 404', (R.Codigo = 200) and (R.Cabecera('Mcp-Session-Id') = ''),
    IntToStr(R.Codigo));
  R := PostSuelto(Url, EnJson(Obj(['jsonrpc', '2.0', 'id', 92, 'method', 'tools/list'])), TOKEN, '{MUERTA-2026}');
  Check('L5 una de las de siempre con esa sesion: sigue el 404', R.Codigo = 404, Dice([R.Codigo, Copy(R.Cuerpo, 1, 200)]));
  // un _meta con una version del handshake es una peticion de las de siempre
  R := PostSuelto(Url, EnJson(Obj(['jsonrpc', '2.0', 'id', 93, 'method', 'tools/call', 'params', ParamsModernos(Workspace, 'carol', PROTOCOLO)])),
    TOKEN, Carol.Sesion);
  Check('L6 _meta con una version anterior: la sesion manda', (R.Codigo = 200) and (R.Cabecera('Mcp-Session-Id') = Carol.Sesion),
    IntToStr(R.Codigo));
  Check('L7 un resultado de la sesion no lleva resultType', R.Cuerpo.Contains('"result"') and not R.Cuerpo.Contains('resultType'),
    Copy(R.Cuerpo, 1, 200));
  // un initialize elige la era de la sesion, aunque la cabecera diga la moderna
  R := PostSuelto(Url, EnJson(Obj(['jsonrpc', '2.0', 'id', 94, 'method', 'initialize', 'params', Obj(['protocolVersion', PROTOCOLO, 'capabilities',
    TJSONObject.Create, 'clientInfo', Obj(['name', 'carol', 'version', '1'])])])), TOKEN, '', ACEPTA_STREAMABLE, 60,
    ['MCP-Protocol-Version: ' + PROTOCOLO_MODERNO]);
  Check('L8 initialize con la cabecera moderna: abre su sesion', (R.Codigo = 200) and (R.Cabecera('Mcp-Session-Id') <> ''), Dice([R.Codigo,
    Copy(R.Cuerpo, 1, 200)]));
  // A - el token sigue siendo la puerta, antes que nada
  R := Moderna(Cliente(Port, 'token-que-no-vale'), 'tools/list');
  Check('A1 sin un token que valga: 401, tambien sin sesion', R.Codigo = 401, IntToStr(R.Codigo));
  Para(Proc);
  // S - stdio: el mismo juicio, sin cabeceras, y el proceso sigue siendo del operador
  var S: TCliente := Arranca([], 120, '', '', SIN_SALUDO);
  var M := S.Entera('server/discover', ParamsModernos(nil, 'dora'));
  Check('S1 server/discover por stdio, sin initialize', MatchStr(PROTOCOLO_MODERNO, ElResultado(M)['supportedVersions'].Textos), Copy(M, 1, 300));
  M := S.Entera('tools/list', ParamsModernos(nil, 'bateria', '1900-01-01'));
  Check('S2 una version que no existe: -32022', ElError(M)['code'].Num(0) = -32022, Copy(M, 1, 300));
  M := S.Entera('server/discover', ParamsModernos(nil, 'bateria', ''));
  Check('S2b server/discover sin version en _meta: -32602 y lo nombra', (ElError(M)['code'].Num(0) = -32602) and
    Es(ElError(M)['message'].Txt, SR_SYS_META_FALTA_FMT), Copy(M, 1, 300));
  M := S.Entera('tools/list', ParamsModernos(nil, 'bateria', PROTOCOLO_MODERNO, False));
  Check('S2c sin clientCapabilities: -32602', ElError(M)['code'].Num(0) = -32602, Copy(M, 1, 300));
  M := S.Entera('tools/call', ParamsModernos(Obj(['name', 'delphi_messages', 'arguments', Obj(['command', 'check'])]), 'dora'));
  Check('S3 tools/call con su nombre', TextoDe(TJson.De(M)).Contains('dora') and (ElResultado(M)['resultType'].Txt = 'complete'), Copy(M, 1, 300));
  S.Entera('tools/call', ParamsModernos(Obj(['name', 'delphi_delete', 'arguments', Obj(['path', Jaula + '\b.txt'])]), 'dora'));
  var Cb := Copias(Jaula, 'b.txt', CAJON_BORRADOS);
  Check('S4 la copia es de quien la peticion dice', (Cb <> nil) and BytesDe(MarcaDe(Cb[0])).Trim.EndsWith('dora'), Junta(Cb));
  Exige(Cb <> nil, 'no hay copia de b.txt');
  M := S.Entera('tools/call', ParamsModernos(Obj(['name', 'delphi_delete', 'arguments', Obj(['path', Cb[0], 'purge', True])]), ''));
  Check('S5 sin nombre, stdio es el operador: la purga', Abre(TextoDe(TJson.De(M)), SN_FILE_PURGED_FMT) and not Existe(Cb[0]), Copy(M, 1, 300));
  Cierra(S);
  // S6 - y el de siempre por stdio
  S := Arranca([], 120, '', '', 'erin');
  Check('S6 initialize por stdio sigue igual', S.Inicio.Contains('protocolVersion'), Copy(S.Inicio, 1, 300));
  Check('S7 y su nombre sigue valiendo para las siguientes', S.Call('delphi_messages', ['command', 'check']).Contains('erin'));
end;

initialization
  Apunta('protocolo_2026', 'protocolo 2026 battery', TProtocolo2026);

end.
