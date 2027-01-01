unit Bat.Api129;

{ delphi_api (1.29): las APIs HTTP con NOMBRE que define el operador en su fichero de conexiones de APIs
  (connections\apis\api-connections.json, junto al exe) y abre a cada workspace con ApiAllowedProjects= (aqui, el
  modo local: DELPHI_MCP_API_PROJECTS). Un mini Postman generico: el agente pide metodo, ruta, query, cabeceras y
  cuerpo; la URL base, la credencial, las cabeceras fijas, el pin y los metodos son del operador.

  La bateria levanta sus servidores (hilos de esta misma bateria): un HTTPS con un certificado autofirmado EC propio
  (cryptography), un HTTP plano y un puerto cerrado. Cada servidor apunta lo que le LLEGA: una negativa se mide
  tambien por el otro lado (no llego nada).

    A1  sin proyectos: tools/list no anuncia delphi_api, tasks dice su clave y la llamada API-002
    A2  connections: las del proyecto permitido con sus metodos; las declaradas mal en unusable con su porque; las
        de otro proyecto en ninguna parte; ninguna URL ni credencial
    A3  GET con pin: 200, el cuerpo JSON como JSON, la query codificada, la cabecera del agente, las fijas y la
        credencial llegan; en la respuesta la credencial va tapada
    A4  POST: JSON como application/json, texto como text/plain, un Content-Type propio manda, form como formulario
    A5  un metodo que la API no permite: API-007, no llega nada
    A6  rutas que salen de la API (.., %2e%2e, host, //, ?, barra invertida): API-008, no llega nada; una con
        espacio y acento llega codificada
    A7  cabeceras del operador, de la credencial, del transporte o con un salto de linea: API-010, no llega nada
    A8  una redireccion vuelve, no se sigue, y su Location sin la direccion del operador
    A9  pin que no casa: API-014 con el pin que presento, no llega nada
    A10 sin pin y un certificado que Windows no acepta: API-013 con su pin, no llega nada
    A11 un cuerpo binario: su nota y sus bytes; out= lo guarda tal cual; un out= fuera de la jaula no llama
    A12 un cuerpo mas largo que una respuesta: truncated y su nota; out= lo guarda entero
    A13 un charset declarado (iso-8859-1) se lee con el; A13b tambien con blancos y comillas (charset = "x":
        F8 de la 1.33, ROJA contra el build sin SiguienteCharset: los bytes salian binarios)
    A14 una API que tarda mas que su timeout: API-012 dentro del plazo
    A15 un 500 vuelve como respuesta, con su cuerpo
    A16 bearer por http: llega su cabecera y la respuesta la tapa
    A17 una clave por query: llega en la URL, no en el path que ve el agente
    A18 credencial de solo lectura (--readonly): GET si; POST y out= negados en la puerta (READ-002)
    A19 un puerto cerrado: API-012
    A20 un parametro que no es del comando: API-016
    A21 ninguna credencial ni la URL base en ninguna respuesta

  De tests\python\test_api_129.py. }

interface

implementation

uses
  Bat.Web, System.JSON, System.Classes, System.SyncObjs, IdCustomHTTPServer, System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;


{$TEXTBLOCK LF}

const
  TOKEN_RARO = 'tok/en+raro=129';
  MARCA_BASICA = 'usuario-129:clave-secreta-129';

type
  { Lo que LLEGO a un servidor de los de aqui: el camino, tal cual venia escrito. }
  TLlegada = record
    Metodo, Camino, Cuerpo: string;
    Cabeceras: TArray<string>; // 'nombre: valor', en orden
    function Cab(const ANombre: string): string;
    function Tipos: string;    // todas las Content-Type
  end;

  TApi129 = class(TPrueba)
  strict private
    Cerrojo: TCriticalSection;
    Llegadas: TArray<TLlegada>;
    Respuestas: TArray<string>;
    Secretos: TArray<string>;
    Binario, Grande, Latin1, UrlTls, UrlHttp, Pin, Fichero: string;
    Web: TWeb;
    Tunel: TTunelTls;
    S: TCliente;
    function Eco(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;
    function Cuantas: Integer;
    function Llegaron(ADesde: Integer): TArray<TLlegada>;
    { La primera que llego desde entonces; una vacia si ninguna. }
    function LaQueLlego(ADesde: Integer): TLlegada;
    function Llama_(const AArgs: TJSONObject; APlazo: Integer = 0): string;
    function Pide(const AAlias: string; const AMas: array of const): string;
    procedure EscribeLasConexiones;
    procedure Niega(const ATitulo, ARespuesta, AConstante, ATrozo: string; ADesde: Integer);
    procedure MideElContrato;
    procedure MideLoQueLlega;
    procedure MideLoQueSeNiega;
    procedure MideLasRespuestas;
    procedure MideLasCredenciales;
  public
    procedure Mide; override;
    destructor Destroy; override;
  end;

function TLlegada.Cab(const ANombre: string): string;
begin
  for var C in Cabeceras do
    if C.ToLower.StartsWith(ANombre.ToLower + ':') then
      Exit(C.Substring(Length(ANombre) + 1).Trim);
  Result := '';
end;

function TLlegada.Tipos: string;
begin
  Result := '';
  for var C in Cabeceras do
    if C.ToLower.StartsWith('content-type:') then
      Result := Result + '[' + C.Substring(13).Trim + ']';
end;

destructor TApi129.Destroy;
begin
  Tunel.Free;
  Web.Free;
  Cerrojo.Free;
  inherited;
end;

{ La cadena, con todo lo que no es letra ni cifra ASCII por lo que diga AComo. }
function Escapada(const ATexto, AComo: string): string;
begin
  Result := '';
  for var B in ABytes(AUtf8(ATexto)) do
    if CharInSet(Char(B), ['A'..'Z', 'a'..'z', '0'..'9']) or (AComo = '%%%.2x') and CharInSet(Char(B), ['-', '.', '_', '~']) then
      Result := Result + Char(B)
    else
      Result := Result + Format(AComo, [B]);
end;

{ Apunta lo que le llega y contesta segun el final del camino; lo demas, un eco. }
function TApi129.Eco(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;
begin
  var L: TLlegada;
  L.Metodo := APide.Metodo;
  L.Camino := APide.Mensaje.RawHTTPCommand.Split([' '])[1];
  L.Cuerpo := APide.Cuerpo;
  L.Cabeceras := nil;
  for var I := 0 to APide.Mensaje.RawHeaders.Count - 1 do
    L.Cabeceras := L.Cabeceras + [APide.Mensaje.RawHeaders[I]];
  Cerrojo.Enter;
  try
    Llegadas := Llegadas + [L];
  finally
    Cerrojo.Leave;
  end;
  var Ruta := L.Camino.Split(['?'])[0];
  var Auth := L.Cab('Authorization');
  ASale.ContentType := 'application/json';
  if Ruta.EndsWith('/redir') then
  begin
    ASale.ResponseNo := 302;
    ASale.Location := UrlTls + '/eco';
    ASale.ContentType := 'text/plain';
    Exit('');
  end;
  if Ruta.EndsWith('/binario') then
  begin
    ASale.ContentType := 'application/octet-stream';
    Exit(Binario);
  end;
  if Ruta.EndsWith('/grande') then
    Exit(Grande);
  // F8 de los revisores de la 1.33: el mismo charset con blancos alrededor del '=' y entre comillas, como lo lee la ayuda; delphi_api solo buscaba
  // 'charset=' y daba los bytes por binarios
  if Ruta.EndsWith('/latin1') or Ruta.EndsWith('/latin1b') then
  begin
    ASale.CustomHeaders.Values['Content-Type'] := IfThen(Ruta.EndsWith('b'), 'text/plain; charset = "iso-8859-1"', 'text/plain; charset=iso-8859-1');
    Exit(Latin1); // sus letras valen lo mismo en crudo
  end;
  if Ruta.EndsWith('/lento') then
  begin
    Sleep(6000);
    ASale.ContentType := 'text/plain';
    Exit('tarde');
  end;
  if Ruta.EndsWith('/fallo') then
  begin
    ASale.ResponseNo := 500;
    Exit('{"error": "roto"}');
  end;
  // CH1: la credencial devuelta como la escribe otro codificador: JSON con todo lo que no es letra o cifra como \u00XX (.NET), JSON con la barra como \/
  // (PHP), y en una URL con %XX en mayusculas y en minusculas
  if Ruta.EndsWith('/escapa') then
    Exit('{"auth": "' + Escapada(Auth, '\u%.4X') + '"}');
  if Ruta.EndsWith('/barra') then
    Exit('{"auth": "' + Auth.Replace('/', '\/') + '"}');
  if Ruta.EndsWith('/urlcod') then
  begin
    ASale.ContentType := 'text/plain';
    Exit('next=/x?auth=' + Escapada(Auth, '%%%.2X') + ' y ' + Escapada(Auth, '%%%.2x'));
  end;
  var Suyas := TJSONObject.Create;
  for var C in L.Cabeceras do
  begin
    var Partes := EnDos(C, ':');
    Suyas.RemovePair(Partes[0].Trim).Free;
    Suyas.AddPair(Partes[0].Trim, Partes[1].Trim);
  end;
  Result := AUtf8(EnJson(Obj(['method', L.Metodo, 'path', L.Camino, 'headers', Suyas, 'body', DeUtf8(L.Cuerpo)])));
end;

function TApi129.Cuantas: Integer;
begin
  Cerrojo.Enter;
  Result := Length(Llegadas);
  Cerrojo.Leave;
end;

function TApi129.Llegaron(ADesde: Integer): TArray<TLlegada>;
begin
  Cerrojo.Enter;
  Result := Copy(Llegadas, ADesde);
  Cerrojo.Leave;
end;

function TApi129.LaQueLlego(ADesde: Integer): TLlegada;
begin
  var Todas_ := Llegaron(ADesde);
  Result := Default(TLlegada);
  if Todas_ <> nil then
    Result := Todas_[0];
end;

function TApi129.Llama_(const AArgs: TJSONObject; APlazo: Integer): string;
begin
  Result := S.Call('delphi_api', AArgs, APlazo);
  Respuestas := Respuestas + [Result];
end;

function TApi129.Pide(const AAlias: string; const AMas: array of const): string;
begin
  Result := Llama_(Une(['command', 'request', 'api', 'pruebas/' + AAlias], AMas), 60);
end;

{ La negativa de esa constante, con ese trozo, y al servidor no llega nada. }
procedure TApi129.Niega(const ATitulo, ARespuesta, AConstante, ATrozo: string; ADesde: Integer);
begin
  Check(ATitulo, Abre(ARespuesta, AConstante) and ((ATrozo = '') or ARespuesta.Contains(ATrozo)) and (Llegaron(ADesde) = nil), Copy(ARespuesta, 1, 400));
end;

{ Uno o varios pares como los toman query, headers y form. }
function Pares(const A: TArray<string>): TJSONArray;
begin
  Result := TJSONArray.Create;
  for var I := 0 to Length(A) div 2 - 1 do
    Result.AddElement(Obj(['name', A[2 * I], 'value', A[2 * I + 1]]));
end;

procedure TApi129.EscribeLasConexiones;

  function Api(const AUrl: string; const AMas: array of const; const AMetodos: string = 'GET POST PUT DELETE'): TJSONObject;
  begin
    Result := Obj(['baseUrl', AUrl]);
    if AMetodos <> '' then
      Result.AddPair('methods', ListaDe(AMetodos.Split([' '])));
    Anade(Result, AMas);
  end;

begin
  var PinB := 'sha256/' + EnBase64(StringOfChar(#7, 32)); // bien escrito, y de nadie
  var Apis := Obj(['eco', Api(UrlTls, ['pin', Pin, 'auth', Lista([Obj(['type', 'basic', 'user', 'usuario-129', 'password', 'clave-secreta-129']),
    Obj(['type', 'header', 'name', 'X-Api-Key', 'value', 'clave-api-secreta-129'])]), 'headers', Obj(['X-Fija', 'fija-129'])])]);
  Apis.AddPair('solo_get', Api(UrlTls, ['pin', Pin], 'get'));
  Apis.AddPair('pin_malo', Api(UrlTls, ['pin', PinB]));
  Apis.AddPair('sin_pin', Api(UrlTls, []));
  Apis.AddPair('lenta', Api(UrlTls, ['pin', Pin, 'timeout', 2]));
  Apis.AddPair('portador', Api(UrlHttp, ['auth', Obj(['type', 'bearer', 'token', 'token-secreto-129']), 'headers', Obj(['Content-Type',
    'application/xml'])]));
  Apis.AddPair('consulta', Api(UrlHttp, ['auth', Obj(['type', 'query', 'name', 'api_key', 'value', 'clave-query-129'])]));
  Apis.AddPair('cerrada', Api(Format('http://127.0.0.1:%d', [PuertoLibre]), []));
  Apis.AddPair('sin_metodos', Api(UrlTls, [], ''));
  Apis.AddPair('url_mala', Api('ftp://127.0.0.1/x', []));
  Apis.AddPair('pin_mal', Api(UrlTls, ['pin', 'sha256/no-es-un-pin']));
  Apis.AddPair('auth_mala', Api(UrlTls, ['auth', Obj(['type', 'oauth'])]));
  Apis.AddPair('plazo_malo', Api(UrlTls, ['timeout', 0]));
  // CH2 del revisor de la 1.29: un pin sobre http no comprueba nada y el POST salia en claro con su credencial
  Apis.AddPair('pin_http', Api(UrlHttp, ['pin', Pin, 'auth', Obj(['type', 'bearer', 'token', 'token-pin-http-129'])], 'post'));
  // CH1 del revisor de la 1.29: un token con caracteres que un codificador escapa
  Apis.AddPair('raro', Api(UrlHttp, ['auth', Obj(['type', 'bearer', 'token', TOKEN_RARO])]));
  Fichero := ExtractFilePath(Exe) + 'connections\apis\api-connections.json';
  CreaCarpeta(ExtractFileDir(Fichero));
  EscribeCrudo(Fichero, AUtf8(EnJson(Obj(['api-connections', Obj(['projects', Obj(['pruebas', Obj(['apis', Apis]), 'ajeno', Obj(['apis', Obj(['oculta',
    Api(UrlTls, [])])])])])]))));
end;

procedure TApi129.Mide;
begin
  Cerrojo := TCriticalSection.Create;
  Binario := '';
  for var I := 0 to 1023 do
    Binario := Binario + Char(I and $FF);
  Grande := '{"x": "' + DupeString('abcdefghij', 9000) + '"}';
  Latin1 := #$00D1'and'#$00FA;
  Web := TWeb.Create(Eco);
  Tunel := TTunelTls.Create(Web.Puerto, Base + '\https');
  Pin := Tunel.Pin;
  UrlTls := Format('https://127.0.0.1:%d/api', [Tunel.Puerto]);
  UrlHttp := Format('http://127.0.0.1:%d/v2', [Web.Puerto]);
  Secretos := ['usuario-129', 'clave-secreta-129', 'clave-api-secreta-129', 'token-secreto-129', 'clave-query-129', EnBase64(MARCA_BASICA), UrlTls, UrlHttp,
    TOKEN_RARO];
  EscribeLasConexiones;
  S := Arranca(nil, 60, '', '', 'api-sin');
  var Anuncia := ToolsDe(S);
  var T := S.Call('delphi_help', ['command', 'tasks']);
  var R := Llama_(Obj(['command', 'connections']));
  Check('A1 sin proyectos: tools/list no anuncia delphi_api, tasks dice su clave y la llamada API-002', MatchStr('delphi_help', Anuncia) and
    not MatchStr('delphi_api', Anuncia) and T.Contains(SF_HELP_SIN_DESTINO_API) and Abre(R, SR_API_SIN_PROYECTOS), Cola(T, 300) + ' | ' + Copy(R, 1, 300));
  Cierra(S);
  S := Arranca(['DELPHI_MCP_API_PROJECTS=pruebas'], 120, '', '', 'api');
  MideElContrato;
  MideLoQueLlega;
  MideLoQueSeNiega;
  MideLasRespuestas;
  MideLasCredenciales;
end;

procedure TApi129.MideElContrato;
const
  LAS_BUENAS = 'cerrada consulta eco lenta pin_malo portador raro sin_pin solo_get';
begin
  var R := Llama_(Obj(['command', 'connections']));
  var J := TJson.De(R);
  var Buenas: TArray<string> := nil;
  for var X in J['apis'].Lista do
    Buenas := Buenas + [X['api'].Txt];
  Buenas := Ordena(Buenas);
  var Metodos := PorClave(J['apis'].Lista, 'api', 'methods');
  Check('A2 connections: las buenas con sus metodos (en mayusculas)', (string.Join(' ', Buenas).Replace('pruebas/', '') = LAS_BUENAS) and
    Iguales(Metodos['pruebas/solo_get'].Textos, ['GET']) and Iguales(Metodos['pruebas/eco'].Textos, ['GET', 'POST', 'PUT', 'DELETE']) and
    Es(J['note'].Txt, SN_API_CONNECTIONS), Copy(R, 1, 600));
  var Malas := PorClave(J['unusable'].Lista, 'api', 'why');
  Check('A2 ...las declaradas mal en unusable con su porque, y ninguna de otro proyecto', (Length(J['unusable'].Lista) = 6) and
    (Malas['pruebas/sin_metodos'].Txt = SF_API_DEF_METODOS) and (Malas['pruebas/url_mala'].Txt = SF_API_DEF_URL) and
    (Malas['pruebas/pin_mal'].Txt = SF_API_DEF_PIN) and (Malas['pruebas/auth_mala'].Txt = Format(SF_API_DEF_AUTH_FMT, ['oauth'])) and
    // el plazo mas largo, el del fuente: estaba escrito en el texto (CH14 de la 1.29)
    (Malas['pruebas/plazo_malo'].Txt = Format(SF_API_DEF_PLAZO_FMT, [EnteroDelFuente('Server/Lsp.Conexiones.pas', 'PLAZO_API_MAXIMO')])) and
    (Malas['pruebas/pin_http'].Txt = SF_API_DEF_PIN_SIN_TLS) and not R.Contains('ajeno'), Malas.Txt);
  var N := Cuantas;
  R := Pide('pin_http', ['method', 'POST', 'path', 'eco', 'body', '{}']);
  Check('A2b CH2 un pin con baseUrl http: la entrada no se usa y al servidor no llega nada (llegaba con su token)', Abre(R, SR_API_INUTILIZABLE_FMT) and
    (Llegaron(N) = nil) and not R.Contains('token-pin-http-129'), Copy(R, 1, 300));
  // CH9 (revisor del paisaje de la 1.29): el fichero abierto con escritura por otro proceso (un editor) se lee igual; su lector era TFile.ReadAllBytes, que
  // niega la escritura a otro, y la llamada moria en una excepcion. Se abre con lectura y escritura y no se toca un byte
  var Editor := TFileStream.Create(Fichero, fmOpenReadWrite or fmShareDenyNone);
  try
    R := Llama_(Obj(['command', 'connections']));
  finally
    Editor.Free;
  end;
  Check('A2c CH9 connections con el fichero abierto para escribir por otro: contesta igual', Length(TJson.De(R)['apis'].Lista) = Length(Buenas), Copy(R, 1,
    300));
end;

procedure TApi129.MideLoQueLlega;
begin
  var N := Cuantas;
  var R := Pide('eco', ['path', 'eco', 'query', Pares(['q', 'a b&c']), 'headers', Pares(['X-Mio', '1'])]);
  var J := TJson.De(R);
  var Vio := LaQueLlego(N);
  Check('A3 GET con pin: 200 y el cuerpo JSON como JSON', (J['status'].Num = 200) and J['body'].Trae('headers') and (J['path'].Txt = '/eco?q=a+b%26c'),
    Copy(R, 1, 500));
  Check('A3 ...al servidor llegan la ruta bajo la base, la query, la del agente, la fija y la credencial', (Vio.Camino = '/api/eco?q=a+b%26c') and
    (Vio.Cab('X-Mio') = '1') and (Vio.Cab('X-Fija') = 'fija-129') and (Vio.Cab('Authorization') = 'Basic ' + EnBase64(MARCA_BASICA)) and
    (Vio.Cab('X-Api-Key') = 'clave-api-secreta-129'), Vio.Camino);
  var Suyas := J['body']['headers'];
  Check('A3 ...y en la respuesta (el eco de las cabeceras) la credencial va tapada', (Suyas['Authorization'].Txt = 'Basic <pruebas/eco>') and
    (Suyas['X-Api-Key'].Txt = '<pruebas/eco>'), Suyas.Txt);
  var Acento := 'hola '#$00E1;
  var Formas: TArray<TArray<string>> := [['JSON', 'application/json', '{"a": 1}'], ['texto', 'text/plain; charset=utf-8', AUtf8(Acento)],
    ['Content-Type propio', 'application/vnd.x+json', '{"a": 1}'], ['form', 'application/x-www-form-urlencoded', 'a=1&b=x+y%26z']];
  for var I := 0 to High(Formas) do
  begin
    N := Cuantas;
    case I of
      0: R := Pide('eco', ['method', 'post', 'path', 'eco', 'body', '{"a": 1}']);
      1: R := Pide('eco', ['method', 'post', 'path', 'eco', 'body', Acento]);
      2: R := Pide('eco', ['method', 'post', 'path', 'eco', 'body', '{"a": 1}', 'headers', Pares(['Content-Type', 'application/vnd.x+json'])]);
      3: R := Pide('eco', ['method', 'post', 'path', 'eco', 'form', Pares(['a', '1', 'b', 'x y&z'])]);
    end;
    Vio := LaQueLlego(N);
    Check(Format('A4 POST %s: llega como %s', [Formas[I][0], Formas[I][1]]), (TJson.De(R)['status'].Num = 200) and (Vio.Metodo = 'POST') and (Vio.Cab('Content-Type') =
      Formas[I][1]) and (Vio.Cuerpo = Formas[I][2]), Copy(R, 1, 200) + ' | ' + Vio.Tipos + ' ' + Vio.Cuerpo);
  end;
  N := Cuantas;
  R := Pide('eco', ['body', 'x', 'form', Pares(['a', '1']), 'method', 'POST']);
  Niega('A4 body y form a la vez: API-011, no llega nada', R, SR_API_CUERPO_Y_FORM, '', N);
end;

procedure TApi129.MideLoQueSeNiega;
begin
  var N := Cuantas;
  Niega('A5 un metodo que la API no permite: API-007, no llega nada', Pide('solo_get', ['method', 'POST', 'path', 'eco']), SR_API_METODO_FMT, '', N);
  for var Ruta in ['../x', 'a/../../x', '%2e%2e/x', 'a/%2E%2e/x', 'https://otro/x', '//otro/x', 'a?b=1', 'a#b', 'a\b', 'a/%2fb'] do
  begin
    N := Cuantas;
    Niega(Format('A6 la ruta %s sale de la API: API-008, no llega nada', [Repr(Ruta)]), Pide('eco', ['path', Ruta]), SR_API_RUTA_FMT, '', N);
  end;
  N := Cuantas;
  var R := Pide('eco', ['path', 'clientes/Jos'#$00E9' Garc'#$00ED'a']);
  Check('A6 una ruta con espacio y acento llega codificada en UTF-8', (TJson.De(R)['status'].Num = 200) and (LaQueLlego(N).Camino =
    '/api/clientes/Jos%C3%A9%20Garc%C3%ADa'), Copy(R, 1, 300));
  var DelOperador := SF_API_CABECERA_DEL_OPERADOR;
  var Cabeceras_: TArray<TArray<string>> := [['Authorization', 'Basic x', DelOperador], ['x-api-key', 'robada', DelOperador], ['X-Fija', 'otra',
    DelOperador], ['Host', 'otro', DelOperador], ['Content-Length', '3', DelOperador], ['X-Ok', 'a'#13#10'X-Inyectada: 1', SF_API_CABECERA_MAL], ['X Mal',
    '1', SF_API_CABECERA_MAL]];
  for var C in Cabeceras_ do
  begin
    N := Cuantas;
    Niega(Format('A7 la cabecera %s: API-010, no llega nada', [Repr(C[0])]), Pide('eco', ['path', 'eco', 'headers', Pares([C[0], C[1]])]),
      SR_API_CABECERA_FMT, C[2], N);
  end;
  // CH5 (revisor del paisaje de la 1.29): una cabecera que reescribe el metodo o la ruta salta "methods" y el juicio de la ruta en un servidor que la
  // atiende: en una API de solo GET, un GET con X-HTTP-Method-Override: DELETE llegaba
  var Reescriben: TArray<TArray<string>> := [['X-HTTP-Method-Override', 'DELETE'], ['x-http-method', 'DELETE'], ['X-Original-URL', '/admin'],
    ['X-Rewrite-URL', '/admin']];
  for var C in Reescriben do
  begin
    N := Cuantas;
    Niega(Format('A7b CH5 la cabecera %s en una API de solo GET: API-010, no llega nada (llegaba)', [Repr(C[0])]), Pide('solo_get', ['path', 'eco',
      'headers', Pares(C)]), SR_API_CABECERA_FMT, SF_API_CABECERA_REESCRIBE, N);
  end;
  N := Cuantas;
  R := Pide('eco', ['path', 'redir']);
  var J := TJson.De(R);
  Check('A8 una redireccion vuelve sin seguirse, y su Location sin la direccion del operador', (J['status'].Num = 302) and (Length(Llegaron(N)) = 1) and
    (J['headers']['Location'].Txt = '<pruebas/eco>/eco'), Copy(R, 1, 400));
  N := Cuantas;
  Niega('A9 un pin que no casa: API-014 con el pin que presento, no llega nada', Pide('pin_malo', ['path', 'eco']), SR_API_PIN_FMT, Pin, N);
  N := Cuantas;
  Niega('A10 sin pin y un autofirmado: API-013 con su pin, no llega nada', Pide('sin_pin', ['path', 'eco']), SR_API_CERTIFICADO_FMT, Pin, N);
end;

procedure TApi129.MideLasRespuestas;
begin
  var R := Pide('eco', ['path', 'binario']);
  var J := TJson.De(R);
  Check('A11 un cuerpo binario: su nota y sus bytes, sin body', (J['bytes'].Num = Length(Binario)) and not J.Trae('body') and Es(J['note'].Txt,
    SN_API_BINARIO_FMT), Copy(R, 1, 300));
  var Salida := Jaula + '\b.bin';
  R := Pide('eco', ['path', 'binario', 'out', Salida]);
  Check('A11 ...out= lo guarda tal cual', BytesDe(Salida) = Binario, Copy(R, 1, 300));
  var Fuera := Base + '\fuera.bin';
  var N := Cuantas;
  R := Pide('eco', ['path', 'binario', 'out', Fuera]);
  Check('A11 ...un out= fuera de la jaula se niega antes de llamar', Abre(R, SR_JAIL_FMT) and not Existe(Fuera) and (Llegaron(N) = nil), Copy(R, 1, 300));
  R := Pide('eco', ['path', 'grande']);
  J := TJson.De(R);
  Check('A12 un cuerpo mas largo que una respuesta: truncated, su nota y su principio', J['truncated'].Si and Es(J['note'].Txt, SN_API_RECORTADO) and
    (J['body'].Txt <> '') and Grande.StartsWith(J['body'].Txt) and (J['bytes'].Num = Length(Grande)), Copy(R, 1, 200));
  Salida := Jaula + '\grande.json';
  Pide('eco', ['path', 'grande', 'out', Salida]);
  Check('A12 ...out= lo guarda entero', BytesDe(Salida) = Grande, IntToStr(Length(BytesDe(Salida))));
  R := Pide('eco', ['path', 'latin1']);
  Check('A13 un charset declarado se lee con el', TJson.De(R)['body'].Txt = Latin1, Copy(R, 1, 300));
  R := Pide('eco', ['path', 'latin1b']);
  Check('A13b ...tambien con blancos alrededor del = y entre comillas (EL lector de la etiqueta, F8 de la 1.33)', TJson.De(R)['body'].Txt = Latin1, Copy(R,
    1, 300));
  var T0 := Segundos;
  R := Pide('lenta', ['path', 'lento']);
  var Tarda := Segundos - T0;
  // el plazo lo pone el servidor: el de WinHTTP, con 2 s, contestaba a los 4 aislado y en esta misma tanda unas veces a los 2,5 y otras nunca (6 s y un
  // 200; medido el 6-nov-2026)
  Check(Format('A14 una API que tarda mas que su timeout (2 s): API-012 con su plazo, a los 2 s (%.1f s)', [Tarda]), Abre(R, SR_API_NO_RESPONDE_FMT) and
    R.Contains(Format(SF_API_PLAZO_FMT, [2])) and (Tarda < 3.5), Copy(R, 1, 300));
  R := Pide('eco', ['path', 'fallo']);
  J := TJson.De(R);
  Check('A15 un 500 vuelve como respuesta, con su cuerpo', (J['status'].Num = 500) and (J['body']['error'].Txt = 'roto'), Copy(R, 1, 300));
end;

procedure TApi129.MideLasCredenciales;
begin
  var N := Cuantas;
  var R := Pide('portador', ['path', 'eco']);
  var Vio := LaQueLlego(N);
  Check('A16 bearer por http: llega su cabecera y la respuesta la tapa', (Vio.Cab('Authorization') = 'Bearer token-secreto-129') and
    not R.Contains('token-secreto-129') and R.Contains('<pruebas/portador>'), Copy(R, 1, 300));
  N := Cuantas;
  R := Pide('portador', ['method', 'POST', 'path', 'eco', 'body', '{"a": 1}']);
  Vio := LaQueLlego(N);
  Check('A16 un Content-Type fijo del operador: llega ese y solo ese, no tambien el de un cuerpo JSON', (Vio.Tipos = '[application/xml]') and (Vio.Cuerpo =
    '{"a": 1}'), Vio.Tipos + ' ' + Copy(R, 1, 200));
  N := Cuantas;
  R := Pide('consulta', ['path', 'eco', 'query', Pares(['x', '1'])]);
  Vio := LaQueLlego(N);
  Check('A17 una clave por query: llega en la URL y no en el path que ve el agente', (Vio.Camino = '/v2/eco?x=1&api_key=clave-query-129') and
    (TJson.De(R)['path'].Txt = '/eco?x=1'), Vio.Camino + ' ' + Copy(R, 1, 300));
  // CH1 (revisor del paisaje de la 1.29): la credencial se tapaba solo como se escribe; una API que la devuelve escapada en JSON (+, \/) o codificada en una
  // URL (%2B, %2b) la dejaba ver, y el JSON parseado la daba en claro. Ningun trozo suyo sale: 'raro' solo esta en el token y en el nombre pruebas/raro (y
  // su marca)
  for var Camino in ['escapa', 'barra', 'urlcod'] do
  begin
    R := Pide('raro', ['path', Camino]);
    Check(Format('A22 CH1 %s: la credencial no sale en ninguna forma (salia)', [Camino]), R.Contains('<pruebas/raro>') and
      not R.Replace('pruebas/raro', '').ToLower.Contains('raro'), Copy(R, 1, 300));
  end;
  var Salida := Jaula + '\raro.json';
  R := Pide('raro', ['path', 'escapa', 'out', Salida]);
  Check('A22 CH1 ...ni en lo que guarda out=', Existe(Salida) and not BytesDe(Salida).Replace('pruebas/raro', '').Contains('raro'), Copy(R, 1, 300));
  R := Llama_(Obj(['command', 'connections', 'api', 'pruebas/eco']));
  Check('A20 un parametro que no es del comando: API-016', Abre(R, SR_API_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 300));
  R := Pide('cerrada', ['path', 'x']);
  Check('A19 un puerto cerrado: API-012', Abre(R, SR_API_NO_RESPONDE_FMT), Copy(R, 1, 300));
  Cierra(S);
  S := Arranca(['DELPHI_MCP_API_PROJECTS=pruebas', '--readonly'], 120, '', '', 'api-ro');
  R := Pide('eco', ['path', 'eco']);
  Check('A18 --readonly: un GET si', TJson.De(R)['status'].Num = 200, Copy(R, 1, 300));
  N := Cuantas;
  Niega('A18 --readonly: method negado en la puerta (READ-002), no llega nada', Pide('eco', ['path', 'eco', 'method', 'POST', 'body', 'x']),
    SR_READ_ONLY_FMT, '', N);
  N := Cuantas;
  Niega('A18 --readonly: out negado en la puerta (READ-002), no llega nada', Pide('eco', ['path', 'eco', 'out', Jaula + '\ro.json']), SR_READ_ONLY_FMT, '',
    N);
  Cierra(S);
  var Fugas := '';
  for var I := 0 to High(Secretos) do
    for var X in Respuestas do
      if X.ToLower.Contains(Secretos[I].ToLower) then
      begin
        Fugas := Fugas + I.ToString + ' ';
        Break;
      end;
  Check(Format('A21 ninguna credencial ni URL base en ninguna respuesta (%d respuestas)', [Length(Respuestas)]), Fugas = '',
    Format('secretos que aparecen: posiciones %s de %d', [Fugas, Length(Secretos)]));
end;

initialization
  Apunta('api_129', 'delphi_api 1.29 (mini Postman)', TApi129);

end.
