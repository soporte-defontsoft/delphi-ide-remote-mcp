unit Mcp.Tools.Api;

{ delphi_api (1.29): las APIs HTTP con nombre que define el operador
  (Lsp.Conexiones) y abre a cada workspace con ApiAllowedProjects= - un mini
  Postman GENERICO (David, 6-nov-2026: "una api conexion generica, no es
  solo para este proyecto nuestro"). Lo que compone el agente: el metodo (de
  los que permite la API), la ruta RELATIVA (ni host ni salir por ..), la
  query, sus cabeceras y el cuerpo (texto o formulario). Lo que fija el
  operador y nunca viaja del agente: la URL base, la credencial, las
  cabeceras fijas, el pin y los metodos. Lo que vuelve: estado, cabeceras,
  tiempo y cuerpo (el JSON como JSON), con la credencial tapada (una API
  que repite las cabeceras la ensenaria). El transporte, Lsp.ClienteHttp. }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Attributes, // JsonComoTexto, Contenido, RutaDelServidor
  Lsp.Texts;

type
  TDelphiApiParams = class
  private
    FCommand, FApi, FMethod, FPath, FQuery, FHeaders, FBody, FForm, FOut: string;
  public
    [SchemaDescription(SP_API_COMMAND)]
    property Command: string read FCommand write FCommand;
    [SchemaDescription(SP_API_API)]
    property Api: string read FApi write FApi;
    [SchemaDescription(SP_API_METHOD)]
    property Method: string read FMethod write FMethod;
    // lo que va a un programa de OTRA maquina es contenido: un srvd:\ del
    // agente no se expande a la letra del servidor (Lsp.Attributes)
    [SchemaDescription(SP_API_PATH)]
    [Contenido]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_API_QUERY)]
    [JsonComoTexto]
    [Contenido]
    property Query: string read FQuery write FQuery;
    [SchemaDescription(SP_API_HEADERS)]
    [JsonComoTexto]
    [Contenido]
    property Headers: string read FHeaders write FHeaders;
    [SchemaDescription(SP_API_BODY)]
    [Contenido]
    property Body: string read FBody write FBody;
    [SchemaDescription(SP_API_FORM)]
    [JsonComoTexto]
    [Contenido]
    property Form: string read FForm write FForm;
    // un FICHERO de la jaula, como el out= de delphi_adb: lo coloca EL
    // escritor (ColocaContenido)
    [SchemaDescription(SP_API_OUT)]
    [RutaDelServidor]
    property Out: string read FOut write FOut;
  end;

  TDelphiApiTool = class(TMCPToolBase<TDelphiApiParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiApiParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.JSON, System.StrUtils, System.NetEncoding,
  System.SyncObjs, // el cerrojo del inicio de sesion (1.30)
  System.Generics.Collections, // un cerrojo por login (Z6#6 de la 1.35)
  MCPServer.Registration,
  Lsp.Pascal, // SinMayusculas
  Lsp.Json, // ListaJson, ValorJson, TextoDeValor
  Lsp.Guard, // ParametroQueNoVa: lo que no es del comando se dice
  Lsp.Puertas, // ColocacionDenegada, ColocaContenido: EL escritor de un out=
  Lsp.Codificacion, // CodecDeCharset, DecodeBytes, HayByteAlto: los codecs de la casa
  Lsp.Deteccion, // DetectEnc: si unos bytes son UTF-8 lo dice EL detector
  Lsp.Listas, // PrincipioDeTexto: el corte que no parte un par
  Lsp.Conexiones,
  Lsp.ClienteHttp;

const
  // lo que cabe del cuerpo en una respuesta (caracteres), como en delphi_db
  PRESUPUESTO_CUERPO_API = 60000;
  CABECERA_TIPO = 'Content-Type';
  TIPO_JSON = 'application/json';
  TIPO_TEXTO = 'text/plain; charset=utf-8';
  TIPO_FORMULARIO = 'application/x-www-form-urlencoded';
  // lo que cabe del cuerpo de un login fallido en su negativa (API-019), y cuantas
  // rutas de la forma del JSON de uno correcto sin token (bodyShape)
  PRESUPUESTO_LOGIN_API = 2000;
  TOPE_FORMA_LOGIN = 40;

{ Los pares de una lista de objetos con name y value (query, headers, form); la
  negativa si no lo es o a una entrada le falta el name. }
function ParesDe(const ATexto, AQue: string; out APares: TArray<TNombreValor>): string;
var
  Lista: TJSONArray;
  P: TNombreValor;
begin
  Result := '';
  APares := [];
  if ATexto.Trim = '' then
    Exit;
  Lista := ListaJson(ATexto);
  if Lista = nil then
    Exit(MsgFmt(SR_API_LISTA_FMT, [AQue]));
  try
    for var V in Lista do
    begin
      if not (V is TJSONObject) then
        Exit(MsgFmt(SR_API_LISTA_FMT, [AQue]));
      P := NombreValor(TextoDeValor(TJSONObject(V).GetValue('name')).Trim,
        TextoDeValor(TJSONObject(V).GetValue('value')));
      if P.Nombre = '' then
        Exit(MsgFmt(SR_API_LISTA_FMT, [AQue]));
      APares := APares + [P];
    end;
  finally
    Lista.Free;
  end;
end;

// TieneControl y RutaDePeticion viven en Lsp.Conexiones desde la 1.30: la ruta del
// login del operador se juzga con el mismo juez que la del agente
{ Los pares como query (o cuerpo de formulario), cada nombre y valor
  codificado por la RTL (EncodeForm). }
function QueryDe(const APares: TArray<TNombreValor>): string;
begin
  Result := '';
  for var P in APares do
    Result := Result + IfThen(Result <> '', '&') + TNetEncoding.URL.EncodeForm(P.Nombre) + '=' +
      TNetEncoding.URL.EncodeForm(P.Valor);
end;

const
  { Las cabeceras que cambian el METODO o la RUTA que sirve una API detras de
    su puerta: los dos son del operador ("methods", la baseUrl y el juicio de
    la ruta), y un servidor que las atiende los saltaba (CH5 del revisor del
    paisaje de la 1.29). Politica NUESTRA, declarada, como la del transporte:
    no hay juez de que cabeceras atiende el servidor de otro; son las familias
    conocidas, los override del metodo y la reescritura de la URL. }
  CABECERAS_QUE_REESCRIBEN: array [0 .. 4] of string = ('X-HTTP-Method-Override',
    'X-HTTP-Method', 'X-Method-Override', 'X-Original-URL', 'X-Rewrite-URL');

{ '' si el agente puede poner la cabecera A; si no, la negativa: un nombre o
  un valor que inyectaria otra cabecera, una que pone el transporte o la
  conexion (sus fijas y las de su credencial), o una que reescribe el metodo o
  la ruta. }
function CabeceraDelAgente(const C: TConexionApi; const A: TNombreValor): string;
begin
  if (A.Nombre.IndexOfAny([':', ' ']) >= 0) or TieneControl(A.Nombre, False) or TieneControl(A.Valor, True) then
    Exit(MsgFmt(SR_API_CABECERA_FMT, [A.Nombre, MsgText(SF_API_CABECERA_MAL)]));
  if MatchText(A.Nombre, CABECERAS_QUE_REESCRIBEN) then
    Exit(MsgFmt(SR_API_CABECERA_FMT, [A.Nombre, MsgText(SF_API_CABECERA_REESCRIBE)]));
  Result := MsgFmt(SR_API_CABECERA_FMT, [A.Nombre, MsgText(SF_API_CABECERA_DEL_OPERADOR)]);
  if MatchText(A.Nombre, CABECERAS_DEL_TRANSPORTE) then
    Exit;
  for var F in CabecerasDeLaConexion(C) do
    if SameText(F.Nombre, A.Nombre) then
      Exit;
  // ...ni la del token de sesion (1.30): es la credencial de la conexion
  if C.Login.Hay and SameText(C.Login.Cabecera, A.Nombre) then
    Exit;
  Result := '';
end;

{ Un cuerpo JSON como valor, tapado en la forma de la casa: parseado, escrito
  por EL codificador (un secreto que la API escapa a su manera, un + como \u y
  002B o una barra como \/, mezclados o no, queda como lo conoce Tapa),
  tapado y parseado otra vez. Se tapaba
  el texto crudo y se parseaba despues: el parseo deshacia el escape y daba el
  secreto en claro (CH1 del revisor del paisaje de la 1.29). nil si no es JSON;
  quien llama lo libera. }
function JsonTapado(const ATexto: string; const C: TConexionApi): TJSONValue;
var
  V: TJSONValue;
  Canonico: string;
begin
  V := ValorJson(ATexto);
  if V = nil then
    Exit(nil);
  try
    Canonico := V.ToJSON;
  finally
    V.Free;
  end;
  Result := ValorJson(EnmascaraApi(Canonico, C, False));
end;

{ El cuerpo como texto, si lo es: con el charset que declara su tipo (su
  codec, el de la casa: CodecDeCharset), o como lo lee EL detector si es
  UTF-8 (con o sin BOM), UTF-16/32 con BOM, o ASCII; sin charset, unos bytes
  con un nulo o que no son UTF-8 son binarios (un JSON es UTF-8, RFC 8259).
  False = binario. }
function TextoDelCuerpo(const ABytes: TArray<Byte>; const ATipo: string; out ATexto: string): Boolean;
var
  Charset: string;
  Enc: TEncoding;
  K: TEncKind;
  Desde: Integer;
begin
  ATexto := '';
  if Length(ABytes) = 0 then
    Exit(True);
  // por EL lector de la etiqueta (Lsp.Codificacion.SiguienteCharset, el de la
  // ayuda tambien: F8 de los revisores de la 1.33)
  Desde := 0;
  Charset := SiguienteCharset(ATipo, Desde);
  if Charset <> '' then
  begin
    // un charset que no conocen ni Windows ni la RTL: lo dicen los bytes
    Enc := CodecDeCharset(Charset);
    if Enc <> nil then
    begin
      // el codec es nuevo y es de quien lo pide: se perdia uno por respuesta
      // con charset (CH10 del revisor de la 1.29)
      try
        ATexto := Enc.GetString(ABytes);
      finally
        Enc.Free;
      end;
      Exit(True);
    end;
  end;
  K := DetectEnc(ABytes);
  if not (K in [ekUtf8Bom, ekUtf8, ekAnsi]) then
  begin
    // UTF-16 o UTF-32: solo con su BOM, que es como los da el detector
    ATexto := DecodeBytes(ABytes, K);
    Exit(True);
  end;
  for var B in ABytes do
    if B = 0 then
      Exit(False);
  // ANSI con un byte alto: no es UTF-8, y sin charset no hay pagina que valga
  Result := (K <> ekAnsi) or not HayByteAlto(ABytes);
  if Result then
    ATexto := DecodeBytes(ABytes, K);
end;

{ Las cabeceras de la respuesta como objeto (una repetida, unida por comas),
  con la direccion y la credencial de la conexion tapadas (un Location). }
function CabecerasEnJson(const C: TConexionApi; const ACabs: TArray<TNombreValor>): TJSONObject;
var
  Nombres, Valores: TArray<string>;
  I: Integer;
begin
  Nombres := [];
  Valores := [];
  for var H in ACabs do
  begin
    I := IndexText(H.Nombre, Nombres);
    if I < 0 then
    begin
      Nombres := Nombres + [H.Nombre];
      Valores := Valores + [EnmascaraApi(H.Valor, C, True)];
    end
    else
      Valores[I] := Valores[I] + ', ' + EnmascaraApi(H.Valor, C, True);
  end;
  Result := TJSONObject.Create;
  for I := 0 to High(Nombres) do
    Result.AddPair(Nombres[I], Valores[I]);
end;

{ La negativa de una peticion que no llego a tener respuesta (Lsp.ClienteHttp):
  la de la peticion del agente y la del login de su sesion, UNA. }
function NegativaDelTransporte(const C: TConexionApi; const AFallo: TFalloDePeticion): string;
var
  Nombre: string;
begin
  Nombre := NombreDeConexion(C);
  case AFallo.Fallo of
    fhCertificado:
      Result := MsgFmt(SR_API_CERTIFICADO_FMT, [Nombre, AFallo.PinVisto]);
    fhPin:
      Result := MsgFmt(SR_API_PIN_FMT, [Nombre, IfThen(AFallo.PinVisto <> '', AFallo.PinVisto,
        MsgText(SF_API_PIN_NO_VISTO))]);
    fhPlazo:
      Result := MsgFmt(SR_API_NO_RESPONDE_FMT, [Nombre, MsgFmt(SF_API_PLAZO_FMT, [C.Plazo])]);
    fhInterno:
      // el criterio de toda excepcion inesperada, con su clase en su campo (se partia
      // 'Clase: mensaje' a mano por ': '; F2 de los revisores de la 1.33)
      Result := MsgExcepcion(AFallo.Clase, EnmascaraApi(AFallo.Detalle, C, True));
  else
    Result := MsgFmt(SR_API_NO_RESPONDE_FMT, [Nombre, EnmascaraApi(AFallo.Detalle.Trim.TrimRight(['.']), C, True)]);
  end;
end;

{ El valor de la cabecera ANombre en ACabs (la ULTIMA si se repite); False si no esta.
  Lo buscaban a mano el login y la peticion: el tipo que ya pone alguien y el de la
  respuesta (F8 de los revisores de la 1.33). }
function ValorDeCabecera(const ACabs: TArray<TNombreValor>; const ANombre: string; out AValor: string): Boolean;
begin
  Result := False;
  AValor := '';
  for var H in ACabs do
    if SameText(H.Nombre, ANombre) then
    begin
      AValor := H.Valor;
      Result := True;
    end;
end;

{ LA URL de una peticion a la API C: su base, ARuta y la query (la de quien pide y la
  de la conexion, la credencial). La componian a mano el login y la peticion (F8 de
  los revisores de la 1.33). }
function UrlDePeticion(const C: TConexionApi; const ARuta: string; const AQuery: TArray<TNombreValor>): string;
begin
  Result := C.UrlBase + ARuta;
  if Length(AQuery) + Length(QueryDeLaConexion(C)) > 0 then
    Result := Result + '?' + QueryDe(AQuery + QueryDeLaConexion(C));
end;

{ El login de la API C ("login", TLoginApi): su llamada, con lo que la conexion
  pone en cada peticion (sus cabeceras fijas, su credencial, su query) y su
  cuerpo como JSON, y el token de su respuesta. La negativa si no llego (la de
  una peticion) o no trae token: API-019 con su estado y sus cabeceras tapadas,
  y su cuerpo solo si es un error - el de un exito sin token donde dice el
  operador puede traerlo en otro sitio, y el token no se le ensena al agente. }
function IniciaSesion(const C: TConexionApi; out AToken: string): string;
var
  Url, Tipo, Texto: string;
  Cabs: TArray<TNombreValor>;
  Cuerpo: TArray<Byte>;
  Resp: TRespuestaHttp;
  Fallo: TFalloDePeticion;
  R: TJSONObject;
begin
  Result := '';
  AToken := '';
  Url := UrlDePeticion(C, C.Login.Ruta, []);
  Cabs := CabecerasDeLaConexion(C);
  Cuerpo := [];
  if C.Login.Cuerpo <> '' then
  begin
    Cuerpo := TEncoding.UTF8.GetBytes(C.Login.Cuerpo);
    if not ValorDeCabecera(Cabs, CABECERA_TIPO, Tipo) then
      Cabs := Cabs + [NombreValor(CABECERA_TIPO, TIPO_JSON)];
  end;
  if not PeticionHttp(C, C.Login.Metodo, Url, Cabs, Cuerpo, Resp, Fallo) then
    Exit(NegativaDelTransporte(C, Fallo));
  ValorDeCabecera(Resp.Cabeceras, CABECERA_TIPO, Tipo);
  if not TextoDelCuerpo(Resp.Cuerpo, Tipo, Texto) then
    Texto := '';
  AToken := TokenDeLaRespuesta(C, Resp.Cabeceras, Texto);
  if AToken <> '' then
    Exit;
  R := TJSONObject.Create;
  try
    R.AddPair('status', TJSONNumber.Create(Resp.Estado));
    R.AddPair('headers', CabecerasEnJson(C, Resp.Cabeceras));
    if Resp.Estado >= 400 then
      R.AddPair('body', PrincipioDeTexto(EnmascaraApi(Texto, C, True), PRESUPUESTO_LOGIN_API))
    else
    begin
      // de un exito, solo la FORMA de su JSON, sin un valor: dice donde esta el
      // token sin ensenarlo (la API de un ERP, 1-dic-2026: el operador escribio
      // result[0]... y el token iba en ActionResults...)
      var Forma := ValorJson(Texto);
      if Forma <> nil then
      try
        R.AddPair('bodyShape', ArrayDeTextos(FormaDeJson(Forma, TOPE_FORMA_LOGIN)));
      finally
        Forma.Free;
      end;
    end;
    Result := MsgFmt(SR_API_SESION_FMT, [NombreDeConexion(C), Resp.Estado]);
    AnadeLinea(Result, R.ToJSON);
  finally
    R.Free;
  end;
end;

var
  // un inicio de sesion a la vez POR LOGIN: dos peticiones sin token no hacen dos logins.
  // Era UNO para todas las API, workspaces y agentes: un login lento de una hacia esperar
  // a las demas hasta el plazo de su conexion (medido con una API falsa: 11,5 s; Z6#6 de
  // la 1.35). GInicioDeSesion solo guarda el diccionario, un instante
  GInicioDeSesion: TCriticalSection;
  GCerrojosDeLogin: TObjectDictionary<string, TCriticalSection>;

{ El cerrojo del login de huella AHuella (la clave de su token, TLoginApi.Huella):
  el mismo para el mismo login, creado la primera vez; vive lo que el proceso (uno por
  login configurado) }
function CerrojoDeLogin(const AHuella: string): TCriticalSection;
begin
  GInicioDeSesion.Enter;
  try
    if not GCerrojosDeLogin.TryGetValue(AHuella, Result) then
    begin
      Result := TCriticalSection.Create;
      GCerrojosDeLogin.Add(AHuella, Result);
    end;
  finally
    GInicioDeSesion.Leave;
  end;
end;

{ El token de sesion de la API C, en C.Sesion: el guardado o, sin el, el de un
  login nuevo (IniciaSesion), que queda guardado; '' o la negativa del login. }
function SesionDe(var C: TConexionApi): string;
var
  Token: string;
begin
  Result := '';
  Token := TokenDeSesion(C);
  if Token = '' then
  begin
    var Cerrojo := CerrojoDeLogin(C.Login.Huella);
    Cerrojo.Enter;
    try
      // otro hilo pudo iniciarla mientras este esperaba
      Token := TokenDeSesion(C);
      if Token = '' then
      begin
        Result := IniciaSesion(C, Token);
        if Result <> '' then
          Exit;
        GuardaTokenDeSesion(C, Token);
      end;
    finally
      Cerrojo.Leave;
    end;
  end;
  C.Sesion := Token;
end;

function Connections: string;
var
  Neg: string;
  Lista: TArray<TConexionApi>;
  R: TJSONObject;
  Apis, Inutiles: TJSONArray;
begin
  Lista := ConexionesApiDeLaSesion(Neg);
  if Neg <> '' then
    Exit(Neg);
  R := TJSONObject.Create;
  try
    R.AddPair('note', MsgText(SN_API_CONNECTIONS));
    Apis := TJSONArray.Create;
    R.AddPair('apis', Apis);
    Inutiles := nil;
    for var C in Lista do
      if C.Defecto = '' then
      begin
        var A := TJSONObject.Create;
        Apis.AddElement(A);
        A.AddPair('api', NombreDeConexion(C));
        var M := TJSONArray.Create;
        A.AddPair('methods', M);
        for var X in C.Metodos do
          M.Add(X);
      end
      else
        ApuntaConexionInutil(R, Inutiles, 'api', NombreDeConexion(C), C.Defecto);
    Result := R.ToJSON;
  finally
    R.Free;
  end;
end;

function Request(const P: TDelphiApiParams): string;
var
  C: TConexionApi;
  Neg, Metodo, Ruta, QA, Url, Tipo, Texto, Tapado, Nombre: string;
  Query, Cabs, Form: TArray<TNombreValor>;
  Cuerpo: TArray<Byte>;
  Resp: TRespuestaHttp;
  Fallo: TFalloDePeticion;
  EsTexto, HayTipo, Recortado, Renovada: Boolean;
  R: TJSONObject;
  V: TJSONValue;

  { La peticion, con lo que pone la conexion y, si la API tiene login, su token de
    sesion en su cabecera (en lugar de la credencial que vaya en esa misma). }
  function Envia: Boolean;
  var
    Todas: TArray<TNombreValor>;
  begin
    Todas := [];
    for var F in CabecerasDeLaConexion(C) do
      if (C.Sesion = '') or not SameText(F.Nombre, C.Login.Cabecera) then
        Todas := Todas + [F];
    if C.Sesion <> '' then
      Todas := Todas + [CabeceraDeSesion(C, C.Sesion)];
    Result := PeticionHttp(C, Metodo, Url, Todas + Cabs, Cuerpo, Resp, Fallo);
  end;

begin
  if P.Api.Trim = '' then
    Exit(MsgFmt(SR_API_FALTA_FMT, ['request', 'api']));
  if not ConexionApiDeLaSesion(P.Api, C, Neg) then
    Exit(Neg);
  Nombre := NombreDeConexion(C);
  if C.Defecto <> '' then
    Exit(MsgFmt(SR_API_INUTILIZABLE_FMT, [Nombre, C.Defecto]));
  Metodo := MetodoDePeticion(P.Method);
  if not MatchStr(Metodo, C.Metodos) then
    Exit(MsgFmt(SR_API_METODO_FMT, [Metodo, Nombre, string.Join(', ', C.Metodos)]));
  if not RutaDePeticion(P.Path, Ruta) then
    Exit(MsgFmt(SR_API_RUTA_FMT, [P.Path]));
  Result := ParesDe(P.Query, 'query', Query);
  if Result <> '' then
    Exit;
  Result := ParesDe(P.Headers, 'headers', Cabs);
  if Result <> '' then
    Exit;
  Result := ParesDe(P.Form, 'form', Form);
  if Result <> '' then
    Exit;
  if (P.Body <> '') and (Length(Form) > 0) then
    Exit(MsgText(SR_API_CUERPO_Y_FORM));
  // el tipo del cuerpo, si ya lo pone alguien (el agente o la conexion): uno
  for var A in Cabs do
  begin
    Result := CabeceraDelAgente(C, A);
    if Result <> '' then
      Exit;
  end;
  HayTipo := ValorDeCabecera(CabecerasDeLaConexion(C) + Cabs, CABECERA_TIPO, Tipo);
  // out= se juzga ANTES de llamar: lo que el escritor negaria al colocar
  if P.Out.Trim <> '' then
  begin
    Result := ColocacionDenegada(P.Out.Trim);
    if Result <> '' then
      Exit;
  end;
  Cuerpo := [];
  if Length(Form) > 0 then
  begin
    Cuerpo := TEncoding.UTF8.GetBytes(QueryDe(Form));
    if not HayTipo then
      Cabs := Cabs + [NombreValor(CABECERA_TIPO, TIPO_FORMULARIO)];
  end
  else if P.Body <> '' then
  begin
    Cuerpo := TEncoding.UTF8.GetBytes(P.Body);
    if not HayTipo then
    begin
      V := ValorJson(P.Body);
      if V <> nil then
        Cabs := Cabs + [NombreValor(CABECERA_TIPO, TIPO_JSON)]
      else
        Cabs := Cabs + [NombreValor(CABECERA_TIPO, TIPO_TEXTO)];
      V.Free;
    end;
  end;
  // la query del agente es lo que se le ensena; la de la credencial va solo
  // en la URL
  QA := QueryDe(Query);
  Url := UrlDePeticion(C, Ruta, Query);
  // la sesion de una API con login (1.30): la guardada o un login, antes de enviar
  if C.Login.Hay then
  begin
    Result := SesionDe(C);
    if Result <> '' then
      Exit;
  end;
  Renovada := False;
  if not Envia then
    Exit(NegativaDelTransporte(C, Fallo));
  // la API dice, como declara el operador ("expired"), que la sesion caduco: otro
  // login y la misma peticion, UNA vez. La olvida solo si sigue siendo la suya:
  // otro hilo pudo renovarla ya
  if SesionCaducada(C, Resp.Estado, Resp.Cabeceras) then
  begin
    OlvidaTokenDeSesion(C, C.Sesion);
    C.Sesion := '';
    Result := SesionDe(C);
    if Result <> '' then
      Exit;
    Renovada := True;
    if not Envia then
      Exit(NegativaDelTransporte(C, Fallo));
  end;
  ValorDeCabecera(Resp.Cabeceras, CABECERA_TIPO, Tipo);
  EsTexto := TextoDelCuerpo(Resp.Cuerpo, Tipo, Texto);
  // el texto, tapado con las formas en que puede volver un secreto
  // (FormasDelSecreto, Lsp.Conexiones): es lo que va recortado y lo que
  // guarda out=. El valor JSON se tapa aparte, en la forma de la casa
  // (JsonTapado): CH1 del revisor del paisaje de la 1.29
  Tapado := EnmascaraApi(Texto, C, False);
  if P.Out.Trim <> '' then
  try
    // lo que se guarda tampoco lleva la credencial: si el texto la traia, va
    // el texto tapado en UTF-8; si no, los bytes tal cual
    if EsTexto and (Tapado <> Texto) then
      ColocaContenido(P.Out.Trim, TEncoding.UTF8.GetBytes(Tapado))
    else
      ColocaContenido(P.Out.Trim, Resp.Cuerpo);
  except
    on E: Exception do
      Exit(MsgExcepcion(E.ClassName, E.Message));
  end;
  Recortado := Resp.Recortado;
  R := TJSONObject.Create;
  try
    R.AddPair('api', Nombre);
    R.AddPair('method', Metodo);
    R.AddPair('path', Ruta + IfThen(QA <> '', '?' + QA));
    R.AddPair('status', TJSONNumber.Create(Resp.Estado));
    R.AddPair('statusText', EnmascaraApi(Resp.TextoDeEstado, C, True));
    R.AddPair('ms', TJSONNumber.Create(Resp.Milisegundos));
    R.AddPair('headers', CabecerasEnJson(C, Resp.Cabeceras));
    R.AddPair('bytes', TJSONNumber.Create(Length(Resp.Cuerpo)));
    if not EsTexto then
      R.AddPair('note', MsgFmt(SN_API_BINARIO_FMT, [Length(Resp.Cuerpo), Tipo]))
    else if Length(Tapado) > PRESUPUESTO_CUERPO_API then
    begin
      Recortado := True;
      R.AddPair('body', PrincipioDeTexto(Tapado, PRESUPUESTO_CUERPO_API));
    end
    else
    begin
      V := nil;
      if SinMayusculas(Tipo).Contains('json') then
        V := JsonTapado(Texto, C);
      if V <> nil then
        R.AddPair('body', V)
      else if Tapado <> '' then
        R.AddPair('body', Tapado);
    end;
    if Recortado then
    begin
      R.AddPair('truncated', TJSONBool.Create(True));
      // un binario ya lleva su nota, que dice lo mismo: out= lo guarda
      if EsTexto then
        R.AddPair('note', MsgText(SN_API_RECORTADO));
    end;
    if P.Out.Trim <> '' then
      R.AddPair('out', P.Out.Trim);
    if Renovada then
      R.AddPair('sessionNote', MsgText(SN_API_SESION_RENOVADA));
    Result := R.ToJSON;
  finally
    R.Free;
  end;
end;

{ TDelphiApiTool }

constructor TDelphiApiTool.Create;
begin
  inherited;
  FName := 'delphi_api';
  FDescription := SD_API;
end;

function TDelphiApiTool.ExecuteWithParams(const Params: TDelphiApiParams): string;
var
  Cmd, Suyos, VaCon, Sobra: string;
begin
  Cmd := SinMayusculas(Params.Command.Trim);
  if Cmd = '' then
    Cmd := 'connections';
  // lo que no es del comando se dice (Lsp.Guard.ParametroQueNoVa)
  Sobra := ParametroQueNoVa(Cmd, [
      'connections', '',
      'request', 'api method path query headers body form out'],
    ['api', Params.Api, '', 'method', Params.Method, '', 'path', Params.Path, '',
     'query', Params.Query, '', 'headers', Params.Headers, '', 'body', Params.Body, '',
     'form', Params.Form, '', 'out', Params.Out, ''], Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_API_NO_VA_CON_COMANDO_FMT, [Sobra, Cmd, Cmd, Suyos]) + VaCon);
  case IndexText(Cmd, ['connections', 'request']) of
    0: Result := Connections;
    1: Result := Request(Params);
  else
    Result := MsgText(SR_API_COMANDO);
  end;
end;

initialization
  GInicioDeSesion := TCriticalSection.Create;
  GCerrojosDeLogin := TObjectDictionary<string, TCriticalSection>.Create([doOwnsValues]);
  TMCPRegistry.RegisterTool('delphi_api',
    function: IMCPTool begin Result := TDelphiApiTool.Create; end);

finalization
  FreeAndNil(GCerrojosDeLogin);
  FreeAndNil(GInicioDeSesion);

end.
