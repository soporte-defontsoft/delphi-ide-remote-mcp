unit Bat.ApiLoginPorApi135;

{ W3m de la 1.35 (Z6#6 de las revisiones del 17-dic, medido el 18-dic por un agente): el inicio de
  sesion de delphi_api llevaba UN cerrojo para todas las API, workspaces y agentes (GInicioDeSesion,
  Mcp.Tools.Api): con el login lento de una API, la llamada a OTRA esperaba a que acabase (medido: 11,5 s
  con un login de 12 s), hasta el plazo de su conexion (300 s como mucho). Ahora es un cerrojo por login
  (la huella de su token): dos peticiones sin token del MISMO login siguen haciendo un login.

  Una API falsa en el loopback, con credenciales de prueba: 'lenta' tarda LENTO segundos en su login.

    L1 la peticion a 'rapida' lanzada 1 s despues de la de 'lenta': su login llega a la API sin esperar
       al de 'lenta', y la llamada acaba mucho antes. ROJA contra el build sin el arreglo: su login llega
       cuando acaba el de 'lenta' (t ~ LENTO).
    L2 control: dos peticiones a la vez y sin token del MISMO login ('media', 2 s de login) hacen UN
       login: el cerrojo por login mantiene la doble comprobacion.

  De tests\python\test_api_login_por_api_135.py. }

interface

implementation

uses
  Bat.Web, IdCustomHTTPServer, System.JSON, System.SysUtils, Bat.Arnes, Bat.Prueba;

const
  TITULO = '1.35: W3m, un cerrojo de inicio de sesion por login de delphi_api';
  TOKEN = 'bateria-z66-token';

type
  { Lo que ha llegado a la API de mentira: cuando, a cual, y que. }
  TLlegada = record
    Cuando: Double;
    Entrada, Ruta: string;
  end;
  TPedida = record
    Api, Respuesta: string;
    Tardo: Double;
  end;
  TApiLoginPorApi135 = class(TPrueba)
  strict private
    T0: Double;
    Puerto: Integer;
    Llegadas: TArray<TLlegada>;
    Pedidas: TArray<TPedida>;
    function Atiende(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;
    function Logins(const Entrada: string): TArray<Double>;
    function Pide(const Api, Sesion: string): IHilo;
    function LasDe(const Api: string): TArray<TPedida>;
    function Dichas: string;
  public
    procedure Mide; override;
  end;

const
  LENTO = 8.0;

{ La API: /<entrada>/login da su token, y lo demas lo pide. Los login de lenta y de media tardan. }
function TApiLoginPorApi135.Atiende(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;
var
  L: TLlegada;
begin
  L.Cuando := Segundos - T0;
  L.Entrada := APide.Ruta.Trim(['/']).Split(['/'])[0];
  L.Ruta := APide.Ruta;
  TMonitor.Enter(Self);
  Llegadas := Llegadas + [L];
  TMonitor.Exit(Self);
  ASale.ContentType := 'application/json';
  if L.Ruta.EndsWith('/login') then
  begin
    if L.Entrada = 'lenta' then
      Sleep(Round(LENTO * 1000))
    else if L.Entrada = 'media' then
      Sleep(2000);
    Exit(EnJson(Obj(['tok', 'tok-' + L.Entrada])));
  end;
  if APide.Mensaje.RawHeaders.Values['X-Sesion'] <> 'tok-' + L.Entrada then
  begin
    ASale.ResponseNo := 401;
    Exit('{"e": "sin sesion"}');
  end;
  Result := EnJson(Obj(['ok', True, 'entrada', L.Entrada]));
end;

function TApiLoginPorApi135.Logins(const Entrada: string): TArray<Double>;
begin
  Result := nil;
  for var L in Llegadas do
    if (L.Entrada = Entrada) and L.Ruta.EndsWith('/login') then
      Result := Result + [L.Cuando];
end;

function TApiLoginPorApi135.Pide(const Api, Sesion: string): IHilo;
begin
  Result := EnHilo(procedure
    var
      P: TPedida;
    begin
      var C: TCliente := Cliente(Puerto, TOKEN, 120, Sesion);
      var T := Segundos;
      P.Api := Api;
      P.Respuesta := C.Call('delphi_api', ['command', 'request', 'api', 's/' + Api, 'method', 'GET', 'path', 'datos']);
      P.Tardo := Segundos - T;
      TMonitor.Enter(Self);
      Pedidas := Pedidas + [P];
      TMonitor.Exit(Self);
    end);
end;

function TApiLoginPorApi135.LasDe(const Api: string): TArray<TPedida>;
begin
  Result := nil;
  for var P in Pedidas do
    if (P.Api = Api) and P.Respuesta.Replace(' ', '').Contains('"entrada":"' + Api + '"') then
      Result := Result + [P];
end;

function TApiLoginPorApi135.Dichas: string;
begin
  Result := '';
  for var L in Llegadas do
    Result := Result + Format('%.2f %s; ', [L.Cuando, L.Ruta]);
  for var P in Pedidas do
    Result := Result + Format('%s %.2f s %s; ', [P.Api, P.Tardo, Copy(P.Respuesta, 1, 160)]);
end;

procedure TApiLoginPorApi135.Mide;
var
  Api: TWeb;
begin
  T0 := Segundos;
  Api := TWeb.Create(Atiende);
  try
    var Apis := TJSONObject.Create;
    for var Nombre in ['lenta', 'rapida', 'media'] do
      Anade(Apis, [Nombre, Obj(['baseUrl', Format('http://127.0.0.1:%d/%s', [Api.Puerto, Nombre]), 'methods', Lista(['GET', 'POST']),
        'auth', Lista([Obj(['type', 'header', 'name', 'X-Api-Key', 'value', 'clave-de-prueba'])]),
        'login', Obj(['method', 'POST', 'path', 'login', 'body', Obj(['u', 'x']), 'token', Obj(['body', 'tok']),
        'send', Obj(['header', 'X-Sesion', 'prefix', ''])])])]);
    var Srvdir := ExtractFileDir(Exe);
    CreaCarpeta(Srvdir + '\connections\apis');
    EscribeCrudo(Srvdir + '\connections\apis\api-connections.json', EnJson(Obj(['api-connections', Obj(['projects', Obj(['s',
      Obj(['apis', Apis])])])])));
    Puerto := PuertoLibre;
    EscribeDos(Srvdir + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10 +
      'Roots=%s'#10'ApiAllowedProjects=s'#10, [Puerto, TOKEN, Jaula]));
    ArrancaHttp(Puerto, nil, '', True);
    T0 := Segundos;
    var A := Pide('lenta', 'p-lenta');
    A.Start;
    Sleep(1000);
    var B := Pide('rapida', 'p-rapida');
    B.Start;
    A.Espera(150);
    B.Espera(150);
    var LoginRapida := Logins('rapida');
    var LoginLenta := Logins('lenta');
    Check('L1 el login de "rapida", lanzado 1 s despues del lento de "lenta", llega sin esperarlo', (LoginRapida <> nil) and
      (LoginRapida[0] < LENTO / 2) and
      // ...con el de lenta en curso de verdad: sin el no habia a quien esperar
      (LoginLenta <> nil) and (LoginLenta[0] < LoginRapida[0]), Dichas);
    var Rapida := LasDe('rapida');
    Check('L1 ...y su llamada acaba antes que el login lento (y bien)', (Rapida <> nil) and (Rapida[0].Tardo < LENTO / 2), Dichas);
    // control: dos a la vez y sin token del MISMO login: uno lo hace y el otro, que espera en SU cerrojo, encuentra el token
    // guardado
    var Hilos: TArray<IHilo> := [Pide('media', 'p-m0'), Pide('media', 'p-m1')];
    for var H in Hilos do
      H.Start;
    for var H in Hilos do
      H.Espera(150);
    Check('L2 control: dos peticiones a la vez y sin token del mismo login hacen UN login, y las dos van', (Length(Logins('media')) = 1) and
      (Length(LasDe('media')) = 2), Dichas);
  finally
    Api.Free;
  end;
end;

initialization
  Apunta('api_login_por_api_135', '1.35: W3m, un cerrojo de inicio de sesion por login de delphi_api', TApiLoginPorApi135);

end.
