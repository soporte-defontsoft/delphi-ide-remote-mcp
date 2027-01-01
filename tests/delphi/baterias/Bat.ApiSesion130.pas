unit Bat.ApiSesion130;

{ delphi_api con LOGIN (1.30): una API que pide primero una llamada que da un token de sesion, y luego ese token en
  cada peticion. Se habia declinado en el cierre de la 1.29.1 (la credencial solo podia ser fija); David, 1-dic-2026:
  "si no, no podemos trabajar con nuestros propios proyectos". El operador lo declara en la entrada de la API
  ("login": method, path, body, secret, token, send, expired) y el servidor hace el login, guarda el token en memoria y
  lo renueva; el agente no ve nada de eso.

  La bateria levanta su API de mentira (hilos de esta misma bateria, http plano): /<entrada>/sesion/login comprueba
  Basic + X-Api-Key + la clave del cuerpo y da un token; lo demas pide el token (X-Sesion, o Bearer en 'portador') y
  sin el contesta 401 con X-Auth-Err: TOKEN_INVALIDO. El servidor corre por HTTP: S8 lanza peticiones a la vez.

    S0 connections: la API con login, usable; las de un login mal declarado, en unusable con su porque
    S1 la primera peticion hace el login (Basic, X-Api-Key y el cuerpo del operador llegan) y va con su token; el token
       que la API devuelve en el cuerpo sale tapado
    S2 la segunda reutiliza el token: ningun login mas
    S3 el agente no puede poner la cabecera de la sesion (API-010) y no llega nada
    S4 la sesion caduca: 401 + TOKEN_INVALIDO -> otro login y la misma peticion otra vez, con sessionNote (API-020)
    S5 un 403 de negocio, sin la cabecera de caducidad: ni login ni repeticion
    S6 un login que falla (403): API-019 con su estado y su cabecera; su cuerpo (un error) tapado - la clave del
       operador que la API repite no sale -; la peticion del agente no se envia
    S7 un login que da 200 sin token donde dice el operador: API-019 SIN el cuerpo (traeria el token), con la FORMA
       de su JSON (bodyShape: las rutas, sin valores), que dice donde esta el token
    S8 seis peticiones a la vez sin token: UN login
    S9 sin "send": Authorization: Bearer <token>, en lugar del Basic de "auth" (una sola Authorization)
    S10 el token en una cabecera de la respuesta (("header": ...))
    S11 una credencial de solo lectura: un GET hace su login (es del servidor, no del agente)
    S12 ningun secreto (credencial, clave del login, tokens dados) en ninguna respuesta

  De tests\python\test_api_sesion_130.py. }

interface

implementation

uses
  System.Generics.Collections, IdCustomHTTPServer, Bat.Web, Bat.Maquina, System.SysUtils, System.JSON, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  CLAVE_MALA = 'clave-erp-mala-130';

const
  TOKEN = 'test-token-sesion-130';
  TOKEN_RO = 'test-token-sesion-130-ro';
  // las credenciales de mentira de la API de mentira
  USU = 'usu-130';
  CLAVE = 'clave-130';
  CLAVE_API = 'clave-api-130';
  CLAVE_ERP = 'clave-erp-130';

type
  { Lo que le llega a la API de mentira. }
  TLlegada = record
    Entrada, Ruta, Cuerpo, Clave, Sesion: string;
    Autoriza: TArray<string>;
  end;
  TApiSesion130 = class(TPrueba)
  strict private
    Api: TWeb;
    Puerto: Integer;
    Log: TArray<TLlegada>;
    Validos, Dados, Entrados, Respuestas: TArray<string>;
    function Atiende(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;
    function Login(const AMas: array of const; const AClave: string = CLAVE_ERP; const ADev: string = 'mcp'): TJSONObject;
    function Entrada(const ANombre: string; ALogin: TJSONValue): TJSONObject;
    function Pide(ACliente: TCliente; const AApi: string; const ARuta: string = 'datos'; ACabeceras: TJSONArray = nil): string;
    function Desde(AInicio: Integer; const AEntrada: string = ''; const AFin: string = ''): TArray<TLlegada>;
    function Rutas(AInicio: Integer): string;
    function Logins(const AEntrada: string): Integer;
    procedure LasConexiones;
    procedure LaSesion;
    procedure LasQueFallan;
    procedure ALaVez_;
    procedure LasFormas;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TApiSesion130.SitioDelExe: string;
begin
  Result := 'srv';
end;

function BASICA: string;
begin
  Result := 'Basic ' + EnBase64(USU + ':' + CLAVE);
end;

{ /<entrada>/sesion/login da un token nuevo a quien trae las tres claves; lo demas lo pide. }
function TApiSesion130.Atiende(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;
var
  L: TLlegada;
begin
  L.Ruta := APide.Ruta;
  L.Entrada := APide.Ruta.Trim(['/']).Split(['/'])[0];
  L.Cuerpo := DeUtf8(APide.Cuerpo);
  L.Clave := APide.Mensaje.RawHeaders.Values['X-Api-Key'];
  L.Sesion := APide.Mensaje.RawHeaders.Values['X-Sesion'];
  L.Autoriza := nil;
  for var I := 0 to APide.Mensaje.RawHeaders.Count - 1 do
    if SameText(APide.Mensaje.RawHeaders.Names[I], 'Authorization') then
      L.Autoriza := L.Autoriza + [APide.Mensaje.RawHeaders.Values['Authorization'] + IfThen(L.Autoriza <> nil, ' (otra)')];
  var Autoriza1 := if L.Autoriza <> nil then L.Autoriza[0] else '';
  TMonitor.Enter(Self);
  Log := Log + [L];
  TMonitor.Exit(Self);
  ASale.ContentType := 'application/json';
  if L.Ruta.EndsWith('/sesion/login') then
  begin
    Sleep(400); // la ventana en la que seis peticiones a la vez podrian hacer seis logins
    if (Autoriza1 <> BASICA) or (L.Clave <> CLAVE_API) or (TJson.De(L.Cuerpo)['cred']['password'].Txt <> CLAVE_ERP) then
    begin
      // una API que repite lo que recibio en su error: la clave del operador no puede salir
      ASale.ResponseNo := 403;
      ASale.CustomHeaders.Values['X-Auth-Err'] := 'CREDENCIALES';
      Exit(EnJson(Obj(['error', 'credenciales', 'recibido', L.Cuerpo])));
    end;
    TMonitor.Enter(Self);
    var Tok := Format('tok-130-%.3d', [Length(Dados) + 1]);
    Validos := Validos + [Tok];
    Dados := Dados + [Tok];
    Entrados := Entrados + [L.Entrada];
    TMonitor.Exit(Self);
    if L.Entrada = 'cabecera' then
    begin
      ASale.CustomHeaders.Values['X-Token-Nuevo'] := Tok;
      Exit('{"ok": true}');
    end;
    Exit(EnJson(Obj(['result', Lista([Obj(['Datos', Obj(['Token', Tok]), 'Otro', 1])])])));
  end;
  var Trae := L.Sesion;
  if L.Entrada = 'portador' then
    Trae := if Autoriza1.StartsWith('Bearer ') then Autoriza1.Substring(7) else '';
  if TArray.IndexOf<string>(Validos, Trae) < 0 then
  begin
    ASale.ResponseNo := 401;
    ASale.CustomHeaders.Values['X-Auth-Err'] := 'TOKEN_INVALIDO';
    ASale.ContentType := 'text/plain';
    Exit('caducada');
  end;
  if L.Ruta.EndsWith('/prohibido') then
  begin
    ASale.ResponseNo := 403;
    Exit('{"error": "sin permiso"}');
  end;
  Result := EnJson(Obj(['ok', True, 'visto', Trae, 'ruta', L.Ruta]));
end;

{ Un login bien declarado, y encima lo de AMas; un campo que va a null, se quita. }
function TApiSesion130.Login(const AMas: array of const; const AClave, ADev: string): TJSONObject;
begin
  Result := Con(Dic(['method', 'POST', 'path', 'sesion/login', 'body', Obj(['cred', Obj(['user', 'op', 'password', AClave]), 'dev', ADev]),
    'secret', Lista(['cred.password']), 'token', Obj(['body', 'result[0].Datos.Token']), 'send', Obj(['header', 'X-Sesion', 'prefix', '']),
    'expired', Obj(['status', Lista([401, 403]), 'header', 'X-Auth-Err', 'value', 'TOKEN_INVALIDO'])]), AMas);
  for var I := Result.Count - 1 downto 0 do
    if Result.Pairs[I].JsonValue is TJSONNull then
      Result.RemovePair(Result.Pairs[I].JsonString.Value).Free;
end;

function TApiSesion130.Entrada(const ANombre: string; ALogin: TJSONValue): TJSONObject;
begin
  Result := Obj(['baseUrl', Format('http://127.0.0.1:%d/%s', [Api.Puerto, ANombre]), 'methods', Lista(['GET', 'POST']), 'auth',
    Lista([Obj(['type', 'basic', 'user', USU, 'password', CLAVE]), Obj(['type', 'header', 'name', 'X-Api-Key', 'value', CLAVE_API])]),
    'login', ALogin]);
end;

function TApiSesion130.Pide(ACliente: TCliente; const AApi, ARuta: string; ACabeceras: TJSONArray): string;
begin
  var Args := Obj(['command', 'request', 'api', 's/' + AApi, 'method', 'GET', 'path', ARuta]);
  if ACabeceras <> nil then
    Anade(Args, ['headers', ACabeceras]);
  Result := ACliente.Call('delphi_api', Args);
  TMonitor.Enter(Self);
  Respuestas := Respuestas + [Result];
  TMonitor.Exit(Self);
end;

{ Lo que ha llegado desde entonces: de esa entrada, y con ese final. }
function TApiSesion130.Desde(AInicio: Integer; const AEntrada, AFin: string): TArray<TLlegada>;
begin
  Result := nil;
  for var L in Copy(Log, AInicio) do
    if ((AEntrada = '') or (L.Entrada = AEntrada)) and L.Ruta.EndsWith(AFin) then
      Result := Result + [L];
end;

function TApiSesion130.Rutas(AInicio: Integer): string;
begin
  Result := '';
  for var L in Desde(AInicio) do
    Result := (Result + ' ' + L.Ruta).Trim;
end;

function TApiSesion130.Logins(const AEntrada: string): Integer;
begin
  Result := Length(LosQue(Entrados, function(const E: string): Boolean
    begin
      Result := E = AEntrada;
    end));
end;

procedure TApiSesion130.LasConexiones;
begin
  var R := Llama('delphi_api', ['command', 'connections']);
  Respuestas := Respuestas + [R];
  var J := TJson.De(R);
  var Inutiles := PorClave(J['unusable'].Lista, 'api', 'why');
  var Motivos: TArray<TArray<string>> := [['sin_token', SF_API_LOGIN_TOKEN], ['dos_tokens', SF_API_LOGIN_TOKEN], ['secreto_malo',
    SF_API_LOGIN_SECRETO], ['envio_malo', SF_API_LOGIN_ENVIO], ['caduca_mala', SF_API_LOGIN_CADUCA], ['metodo_malo', SF_API_LOGIN_METODO],
    ['ruta_mala', SF_API_LOGIN_RUTA], ['lista', SF_API_LOGIN_OBJETO]];
  var Mal: TArray<string> := nil;
  for var M in Motivos do
    if not Inutiles['s/' + M[0]].Txt.Contains(M[1]) then
      Mal := Mal + [M[0]];
  var Usables := Cada(J['apis'].Lista, function(const A: TJson): string
    begin
      Result := A['api'].Txt;
    end);
  Check('S0 connections: las de login bien, usables; las de un login mal declarado, en unusable con su porque', (Length(Comunes(Usables,
    ['s/erp', 's/paralela', 's/portador', 's/cabecera'])) = 4) and (Mal = nil), Dice([Junta(Usables), Junta(Mal), Inutiles.Txt]));
end;

procedure TApiSesion130.LaSesion;
begin
  var D := Length(Log);
  var R := Pide(Srv, 'erp');
  var J := TJson.De(R);
  var Lo := Desde(D, 'erp', '/login');
  var Da := Desde(D, 'erp', '/datos');
  Check('S1 la primera peticion hace el login (Basic, X-Api-Key y el cuerpo del operador) y va con su token', (J['status'].Num = 200) and
    (Logins('erp') = 1) and (Length(Lo) = 1) and (Lo[0].Autoriza <> nil) and (Lo[0].Autoriza[0] = BASICA) and (Lo[0].Clave = CLAVE_API) and
    Lo[0].Cuerpo.Contains(CLAVE_ERP) and (Length(Da) = 1) and Da[0].Sesion.StartsWith('tok-130-'), Dice([Copy(R, 1, 400), Rutas(D)]));
  Check('S1 ...y el token que la API devuelve en el cuerpo sale tapado', not R.Contains('tok-130-') and J['body'].Txt.Contains('<s/erp>'),
    J['body'].Txt);
  R := Pide(Srv, 'erp');
  Check('S2 la segunda reutiliza el token: ningun login mas', (TJson.De(R)['status'].Num = 200) and (Logins('erp') = 1), Dice([Logins('erp'),
    Copy(R, 1, 200)]));
  D := Length(Log);
  R := Pide(Srv, 'erp', 'datos', Lista([Obj(['name', 'X-Sesion', 'value', 'tok-130-999'])]));
  Check('S3 el agente no pone la cabecera de la sesion: API-010, y no llega nada', Abre(R, SR_API_CABECERA_FMT) and (Desde(D) = nil),
    Copy(R, 1, 200));
  Validos := nil;
  D := Length(Log);
  R := Pide(Srv, 'erp');
  J := TJson.De(R);
  Check('S4 la sesion caduca: otro login y la misma peticion otra vez, con sessionNote (API-020)', (J['status'].Num = 200) and
    (Logins('erp') = 2) and (Rutas(D) = '/erp/datos /erp/sesion/login /erp/datos') and Es(J['sessionNote'].Txt, SN_API_SESION_RENOVADA),
    Dice([Copy(R, 1, 300), Rutas(D)]));
  D := Length(Log);
  R := Pide(Srv, 'erp', 'prohibido');
  J := TJson.De(R);
  Check('S5 un 403 de negocio sin la cabecera de caducidad: ni login ni repeticion', (J['status'].Num = 403) and (Logins('erp') = 2) and
    (Length(Desde(D)) = 1) and not J['sessionNote'].Hay, Dice([Copy(R, 1, 300), Rutas(D)]));
end;

procedure TApiSesion130.LasQueFallan;
begin
  var D := Length(Log);
  var R := Pide(Srv, 'mala');
  Check('S6 un login que falla: API-019 con su estado y su cabecera, su cuerpo tapado, y la peticion no va', Abre(R, SR_API_SESION_FMT) and
    R.Contains('403') and R.Contains('CREDENCIALES') and not R.Contains(CLAVE_MALA) and (Desde(D, '', '/datos') = nil), Dice([Copy(R, 1, 500),
    Rutas(D)]));
  R := Pide(Srv, 'perdida');
  Check('S7 un login 200 sin token donde dice el operador: API-019 sin el cuerpo (traeria el token)', Abre(R, SR_API_SESION_FMT) and
    not R.Contains('tok-130-') and not R.Contains('"body"'), Copy(R, 1, 400));
  var Forma := if R.Contains(#10) then TJson.De(EnDos(R, #10)[1])['bodyShape'] else TJson.De('');
  Check('S7 ...y la forma de su JSON, sin un valor, dice donde esta el token (como la lee FindValue)', Forma.Trae('result[0].Datos.Token') and
    Forma.Trae('result[0].Otro'), Dice([Forma.Txt, Copy(R, 1, 400)]));
end;

procedure TApiSesion130.ALaVez_;
begin
  var Estados: TArray<Integer>;
  SetLength(Estados, 6);
  var Hilos := EnHilos(6, procedure(I: Integer)
    begin
      Estados[I] := TJson.De(Pide(Cliente(Puerto, TOKEN, 120, 'paralela-' + I.ToString), 'paralela'))['status'].Num;
    end);
  for var H in Hilos do
    H.Start;
  for var H in Hilos do
    H.Espera(120);
  Check('S8 seis peticiones a la vez sin token: UN login, y las seis contestadas', (Logins('paralela') = 1) and
    (Pids(Estados) = '200 200 200 200 200 200'), Dice([Logins('paralela'), Pids(Estados)]));
end;

procedure TApiSesion130.LasFormas;
begin
  var D := Length(Log);
  var R := Pide(Srv, 'portador');
  var Da := Desde(D, 'portador', '/datos');
  Check('S9 sin "send": Authorization: Bearer <token>, en lugar del Basic de auth (una sola)', (TJson.De(R)['status'].Num = 200) and
    (Length(Da) = 1) and (Length(Da[0].Autoriza) = 1) and Da[0].Autoriza[0].StartsWith('Bearer tok-130-'), Dice([Copy(R, 1, 200),
    if Da <> nil then Junta(Da[0].Autoriza) else 'no llego']));
  R := Pide(Srv, 'cabecera');
  Check('S10 el token en una cabecera de la respuesta del login', (TJson.De(R)['status'].Num = 200) and (Logins('cabecera') = 1),
    Copy(R, 1, 300));
  var Ro: TCliente := Cliente(Puerto, TOKEN_RO, 120, 'solo-lectura');
  Validos := nil;
  R := Pide(Ro, 'erp');
  Check('S11 una credencial de solo lectura: un GET hace su login (es del servidor, no del agente)', (TJson.De(R)['status'].Num = 200) and
    (Logins('erp') = 3), Dice([Copy(R, 1, 300), Logins('erp')]));
  var Todo := string.Join(#10, Respuestas);
  var Fugas := LosQue([USU, CLAVE, CLAVE_API, CLAVE_ERP, CLAVE_MALA, BASICA.Substring(6)] + Dados, function(const S: string): Boolean
    begin
      Result := Todo.Contains(S);
    end);
  Check('S12 ningun secreto (credencial, clave del login, tokens dados) en ninguna respuesta', Fugas = nil, Junta(Fugas));
end;

procedure TApiSesion130.Mide;
begin
  Api := TWeb.Create(Atiende);
  try
    var Apis := Obj(['erp', Entrada('erp', Login([])), 'mala', Entrada('mala', Login([], CLAVE_MALA)),
      'perdida', Entrada('perdida', Login(['token', Obj(['body', 'result[0].Otro.Token'])])),
      'paralela', Entrada('paralela', Login([], CLAVE_ERP, 'paralela')),
      'portador', Entrada('portador', Login(['send', Nulo, 'expired', Nulo])),
      'cabecera', Entrada('cabecera', Login(['token', Obj(['header', 'X-Token-Nuevo'])])),
      'lista', Entrada('lista', Lista([])),
      // las mal declaradas
      'sin_token', Entrada('sin_token', Login(['token', Nulo])),
      'dos_tokens', Entrada('dos_tokens', Login(['token', Obj(['body', 'result[0].Datos.Token', 'header', 'X-T'])])),
      'secreto_malo', Entrada('secreto_malo', Login(['secret', Lista(['dev.nada'])])),
      'envio_malo', Entrada('envio_malo', Login(['send', Obj(['prefix', 'x'])])),
      'caduca_mala', Entrada('caduca_mala', Login(['expired', Obj(['status', Lista([401]), 'header', 'X-Auth-Err'])])),
      'metodo_malo', Entrada('metodo_malo', Login(['method', 'FETCH'])),
      'ruta_mala', Entrada('ruta_mala', Login(['path', '../fuera']))]);
    var Srvdir := ExtractFileDir(Exe);
    CreaCarpeta(Srvdir + '\connections\apis');
    EscribeCrudo(Srvdir + '\connections\apis\api-connections.json', EnJson(Obj(['api-connections', Obj(['projects', Obj(['s', Obj(['apis',
      Apis])])])])));
    Puerto := PuertoLibre;
    EscribeDos(Srvdir + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10 +
      'ReadOnlyToken=%s'#10'Roots=%s'#10'ApiAllowedProjects=s'#10, [Puerto, TOKEN, TOKEN_RO, Jaula]));
    var Proc := ArrancaHttp(Puerto, nil, '', True);
    Srv := Cliente(Puerto, TOKEN, 120, 'sesion');
    LasConexiones;
    LaSesion;
    LasQueFallan;
    ALaVez_;
    LasFormas;
    Para(Proc);
  finally
    Api.Free;
  end;
end;

initialization
  Apunta('api_sesion_130', 'delphi_api: APIs con login y token de sesion 1.30', TApiSesion130);

end.
