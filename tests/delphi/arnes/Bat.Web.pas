unit Bat.Web;

{ El servidor web de una bateria: solo en 127.0.0.1, en un puerto libre, y con lo que ella quiera contestar. }

interface

uses
  System.SysUtils, System.SyncObjs, IdHTTPServer, IdCustomHTTPServer, IdContext, IdTCPServer, Bat.Maquina;

type
  { Lo que llega, ya leido: el cuerpo, en crudo. }
  TPideWeb = record
    Metodo, Ruta, Consulta, Cuerpo: string;
    Mensaje: TIdHTTPRequestInfo; // para una cabecera: Mensaje.RawHeaders.Values['X-Una']
  end;
  { El estado, el tipo y las cabeceras van en ASale; el cuerpo, en crudo, es lo que devuelve. Corre en el hilo de su cliente. El tipo que haya que mandar
    TAL CUAL (Indy reescribe el suyo: sus blancos, sus comillas), en ASale.CustomHeaders. }
  TRespondeWeb = reference to function(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string;

  TWeb = class
  strict private
    FServidor: TIdHTTPServer;
    FResponde: TRespondeWeb;
    FCerrojo: TCriticalSection;
    FPedidas: TArray<string>;
    procedure Atiende(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure Autoriza(AContext: TIdContext; const AAuthType, AAuthData: string; var VUsername, VPassword: string;
      var VHandled: Boolean);
  public
    constructor Create(AResponde: TRespondeWeb); overload;
    { Los ficheros de una carpeta, como http.server de Python. }
    constructor Create(const ACarpeta: string); overload;
    destructor Destroy; override;
    function Puerto: Integer;
    { 'GET /ruta?consulta' de cada peticion, por orden de llegada. }
    function Pedidas: TArray<string>;
  end;

  { Un repositorio de git servido en 127.0.0.1, para clonarlo sin salir a Internet: el servidor bajo prueba lleva ese host en sus GitRemotes. }
  TWebDeRepo = class(TWeb)
  strict private
    FCarpeta: string;
  public
    { Su copia sin arbol de trabajo, en ACarpeta\rem.git. }
    constructor Create(const ARepo, ACarpeta: string);
    function Url: string;
  end;

  { Un HTTPS en 127.0.0.1, con un certificado autofirmado suyo que Windows no acepta, que pasa lo que le llega, ya descifrado, a ese otro puerto (el de un
    TWeb): quien no acaba el saludo no llega alli. Lo hace un PowerShell con el SslStream de .NET, que va en todo Windows. Pin, el de su clave
    ('sha256/<base64>'). }
  TTunelTls = class
  strict private
    FPrograma: TPrograma;
    FCarpeta, FPin: string;
    FPuerto: Integer;
  public
    constructor Create(AHacia: Integer; const ACarpeta: string);
    destructor Destroy; override; // le pide que acabe: la clave de su certificado se va con el
    property Puerto: Integer read FPuerto;
    property Pin: string read FPin;
  end;

  { Quien escucha en 127.0.0.1 y no entiende a nadie: acepta, dice lo suyo (en crudo) y cuelga. Con puerto 0, uno libre. }
  TOyente = class
  strict private
    FServidor: TIdTCPServer;
    FDice: string;
    FLlegadas: Integer;
    procedure Atiende(AContext: TIdContext);
  public
    constructor Create(const ADice: string = ''; APuerto: Integer = 0);
    destructor Destroy; override;
    function Puerto: Integer;
    property Llegadas: Integer read FLlegadas;
  end;

  { Un cliente HTTP a mano: manda su peticion tal cual, lee lo que quiere, y se va cuando quiere. }
  TClienteCrudo = class
  strict private
    FSocket: NativeUInt;
    FLeido: string;
  public
    constructor Create(APuerto: Integer; const APeticion: string);
    destructor Destroy; override;
    { Lo leido hasta ahora, en crudo, cuando ya lleva ese trozo; o lo que haya, pasado el plazo. }
    function LeeHasta(const ATrozo: string; ASegundos: Integer = 30): string;
    { ADeGolpe: con un RST, y no con el cierre de siempre: lo que el otro escriba despues falla a la primera. }
    procedure Cuelga(ADeGolpe: Boolean = False);
  end;

implementation

uses
  Winapi.Windows, Winapi.Winsock2, System.Classes, System.IOUtils, System.NetEncoding, IdGlobal, IdSocketHandle, IdCustomTCPServer, IdYarn,
  IdSchedulerOfThread, IdSchedulerOfThreadDefault, Bat.Arnes, Bat.Prueba;

type
  { Los hilos de un servidor de prueba. Con el de Indy, cerrar justo cuando ha aceptado a alguien y su hilo aun no ha empezado no acababa nunca: el hilo
    termina sin haber corrido, nadie quita su conexion de la lista, y el cierre espera a que se vacie (29-dic-2026, medido con la pila de paserver). }
  THilos = class(TIdSchedulerOfThreadDefault)
  public
    procedure TerminateYarn(AYarn: TIdYarn); override;
  end;

procedure THilos.TerminateYarn(AYarn: TIdYarn);
begin
  // el que corrio la quita el antes de acabar: acabado y aun en la lista es el que no llego a correr
  var Hilo := (AYarn as TIdYarnOfThread).Thread;
  if (Hilo <> nil) and Hilo.Finished then
    AYarn.Free
  else
    inherited;
end;

{ Abre ese servidor en 127.0.0.1; con puerto 0, en uno libre. }
procedure Abre(AServidor: TIdCustomTCPServer; APuerto: Integer);
begin
  AServidor.Scheduler := THilos.Create(AServidor);
  var Donde := AServidor.Bindings.Add;
  Donde.IP := '127.0.0.1';
  Donde.Port := APuerto;
  AServidor.Active := True;
end;

constructor TOyente.Create(const ADice: string; APuerto: Integer);
begin
  inherited Create;
  FDice := ADice;
  FServidor := TIdTCPServer.Create(nil);
  FServidor.OnExecute := Atiende;
  Abre(FServidor, APuerto);
end;

destructor TOyente.Destroy;
begin
  if FServidor <> nil then
    FServidor.Active := False;
  FServidor.Free;
  inherited;
end;

function TOyente.Puerto: Integer;
begin
  Result := FServidor.Bindings[0].Port;
end;

procedure TOyente.Atiende(AContext: TIdContext);
begin
  TInterlocked.Increment(FLlegadas);
  if FDice <> '' then
    AContext.Connection.IOHandler.Write(TIdBytes(ABytes(FDice)));
  AContext.Connection.Disconnect;
end;

const
  // el tunel: <a donde> <carpeta> <pid de la bateria>. Deja en la carpeta tunel.txt ('puerto pin') y acaba cuando ve para.txt o la bateria se va
  TUNEL_PS1 = '''
    param([int]$Hacia, [string]$Carpeta, [int]$Padre)
    Add-Type -ReferencedAssemblies System, System.Core -TypeDefinition @'
    using System; using System.IO; using System.Net; using System.Net.Sockets; using System.Net.Security; using System.Security.Authentication;
    using System.Security.Cryptography; using System.Security.Cryptography.X509Certificates; using System.Threading;
    public static class Tunel {
      static X509Certificate2 cert;
      static byte[] Relleno(byte[] b) { var r = new byte[32]; Array.Copy(b, 0, r, 32 - b.Length, b.Length); return r; }
      static string Pin(ECDsa clave) {
        var p = clave.ExportParameters(false);
        var spki = new MemoryStream();
        var delante = new byte[] { 0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01, 0x06, 0x08, 0x2A, 0x86, 0x48, 0xCE, 0x3D,
          0x03, 0x01, 0x07, 0x03, 0x42, 0x00, 0x04 };
        spki.Write(delante, 0, delante.Length); spki.Write(Relleno(p.Q.X), 0, 32); spki.Write(Relleno(p.Q.Y), 0, 32);
        using (var h = SHA256.Create()) return "sha256/" + Convert.ToBase64String(h.ComputeHash(spki.ToArray()));
      }
      static void Pasa(Stream de, Stream a, Action alAcabar) {
        try { var b = new byte[16384]; int n; while ((n = de.Read(b, 0, b.Length)) > 0) { a.Write(b, 0, n); a.Flush(); } }
        catch (Exception) { }
        alAcabar();
      }
      static void Atiende(TcpClient c, int hacia) {
        var otro = new TcpClient();
        Action cierra = () => { try { c.Close(); } catch (Exception) { } try { otro.Close(); } catch (Exception) { } };
        try {
          var s = new SslStream(c.GetStream());
          s.AuthenticateAsServer(cert, false, SslProtocols.Tls12, false);
          var b = new byte[16384];
          int n = s.Read(b, 0, b.Length); // sin una peticion no se llama a nadie
          if (n <= 0) { cierra(); return; }
          otro.Connect(IPAddress.Loopback, hacia);
          var o = otro.GetStream();
          o.Write(b, 0, n); o.Flush();
          var vuelta = new Thread(() => Pasa(o, s, cierra)); vuelta.IsBackground = true; vuelta.Start();
          Pasa(s, o, cierra);
        }
        catch (Exception) { cierra(); }
      }
      public static void Corre(int hacia, string carpeta, int padre) {
        using (var clave = ECDsa.Create(ECCurve.NamedCurves.nistP256)) {
          var ahora = DateTimeOffset.UtcNow;
          using (var suyo = new CertificateRequest("CN=prueba-baterias", clave, HashAlgorithmName.SHA256).CreateSelfSigned(ahora.AddDays(-1), ahora.AddDays(2)))
            cert = new X509Certificate2(suyo.Export(X509ContentType.Pfx, "x"), "x");
          var oye = new TcpListener(IPAddress.Loopback, 0);
          oye.Start();
          var acepta = new Thread(() => {
            try { while (true) { var c = oye.AcceptTcpClient(); var t = new Thread(() => Atiende(c, hacia)); t.IsBackground = true; t.Start(); } }
            catch (Exception) { } });
          acepta.IsBackground = true; acepta.Start();
          var hecho = Path.Combine(carpeta, "tunel.txt");
          File.WriteAllText(hecho + ".tmp", ((IPEndPoint)oye.LocalEndpoint).Port + " " + Pin(clave));
          File.Move(hecho + ".tmp", hecho);
          var fin = Path.Combine(carpeta, "para.txt");
          var bateria = System.Diagnostics.Process.GetProcessById(padre);
          while (!File.Exists(fin) && !bateria.HasExited) Thread.Sleep(100);
          oye.Stop();
          cert.Dispose();
        }
      }
    }
    '@
    [Tunel]::Corre($Hacia, $Carpeta, $Padre)
    ''';

constructor TTunelTls.Create(AHacia: Integer; const ACarpeta: string);
begin
  inherited Create;
  FCarpeta := ACarpeta;
  CreaCarpeta(FCarpeta);
  Escribe(FCarpeta + '\tunel.ps1', TUNEL_PS1);
  FPrograma := TPrograma.Create(Format('powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%s\tunel.ps1" %d "%0:s" %2:d', [FCarpeta,
    AHacia, GetCurrentProcessId]));
  var Fin := Segundos + 60;
  while FPrograma.Vivo and not Existe(FCarpeta + '\tunel.txt') and (Segundos < Fin) do
    Sleep(50);
  Exige(Existe(FCarpeta + '\tunel.txt'), 'el HTTPS de prueba no arranco');
  var Dicho := Texto(FCarpeta + '\tunel.txt').Trim.Split([' ']);
  FPuerto := StrToInt(Dicho[0]);
  FPin := Dicho[1];
end;

destructor TTunelTls.Destroy;
begin
  if FPrograma <> nil then
  begin
    EscribeCrudo(FCarpeta + '\para.txt', '');
    var Fin := Segundos + 10;
    while FPrograma.Vivo and (Segundos < Fin) do
      Sleep(50);
  end;
  FPrograma.Free; // si no acabo solo, aqui
  inherited;
end;

constructor TWeb.Create(AResponde: TRespondeWeb);
begin
  inherited Create;
  FCerrojo := TCriticalSection.Create;
  FResponde := AResponde;
  FServidor := TIdHTTPServer.Create(nil);
  FServidor.OnCommandGet := Atiende;
  FServidor.OnCommandOther := Atiende;
  FServidor.OnParseAuthentication := Autoriza;
  FServidor.KeepAlive := True;
  Abre(FServidor, 0);
end;

constructor TWeb.Create(const ACarpeta: string);
begin
  Create(
    function(const APide: TPideWeb; ASale: TIdHTTPResponseInfo): string
    begin
      Result := '';
      var Fichero := TPath.GetFullPath(ACarpeta + TNetEncoding.URL.Decode(APide.Ruta, []).Replace('/', '\'));
      if Fichero.ToLower.StartsWith(ACarpeta.ToLower) and TFile.Exists(Fichero) then
      begin
        ASale.ContentType := 'application/octet-stream';
        Result := DeBytes(TFile.ReadAllBytes(Fichero));
      end
      else
        ASale.ResponseNo := 404;
    end);
end;

destructor TWeb.Destroy;
begin
  if FServidor <> nil then
    FServidor.Active := False;
  FServidor.Free;
  FCerrojo.Free;
  inherited;
end;

constructor TWebDeRepo.Create(const ARepo, ACarpeta: string);
begin
  FCarpeta := ACarpeta + '\rem.git';
  Haz(['git', 'clone', '-q', '--bare', ARepo, FCarpeta]);
  Haz(['git', '-C', FCarpeta, 'update-server-info']);
  inherited Create(ACarpeta);
end;

function TWebDeRepo.Url: string;
begin
  Result := Format('http://127.0.0.1:%d/%s', [Puerto, ExtractFileName(FCarpeta)]);
end;

function TWeb.Puerto: Integer;
begin
  Result := FServidor.Bindings[0].Port;
end;

function TWeb.Pedidas: TArray<string>;
begin
  FCerrojo.Enter;
  try
    Result := Copy(FPedidas);
  finally
    FCerrojo.Leave;
  end;
end;

{ Cualquiera pasa: la autorizacion la mira la bateria, si quiere, en su cabecera. }
procedure TWeb.Autoriza(AContext: TIdContext; const AAuthType, AAuthData: string; var VUsername, VPassword: string;
  var VHandled: Boolean);
begin
  VHandled := True;
end;

procedure TWeb.Atiende(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  Pide: TPideWeb;
  Cuerpo: TBytes;
begin
  Pide.Mensaje := ARequestInfo;
  Pide.Metodo := ARequestInfo.Command;
  Pide.Ruta := ARequestInfo.URI;
  Pide.Consulta := ARequestInfo.QueryParams;
  Pide.Cuerpo := '';
  if ARequestInfo.PostStream <> nil then
  begin
    ARequestInfo.PostStream.Position := 0;
    SetLength(Cuerpo, ARequestInfo.PostStream.Size);
    ARequestInfo.PostStream.ReadBuffer(Cuerpo, Length(Cuerpo));
    Pide.Cuerpo := DeBytes(Cuerpo);
  end
  else
    Pide.Cuerpo := ARequestInfo.UnparsedParams;
  FCerrojo.Enter;
  try
    FPedidas := FPedidas + [Pide.Metodo + ' ' + Pide.Ruta + (if Pide.Consulta <> '' then '?' + Pide.Consulta else '')];
  finally
    FCerrojo.Leave;
  end;
  AResponseInfo.ResponseNo := 200;
  var Sale := FResponde(Pide, AResponseInfo);
  var TalCualEl := AResponseInfo.CustomHeaders.Values['Content-Type'];
  if TalCualEl <> '' then
  begin
    AContext.Connection.IOHandler.Write(TIdBytes(ABytes(Format('HTTP/1.1 %d OK'#13#10'Content-Type: %s'#13#10'Content-Length: %d'#13#10 +
      'Connection: close'#13#10#13#10, [AResponseInfo.ResponseNo, TalCualEl, Length(Sale)]) + Sale)));
    AContext.Connection.Disconnect;
    Exit;
  end;
  AResponseInfo.ContentStream := TBytesStream.Create(ABytes(Sale));
  AResponseInfo.FreeContentStream := True;
end;

{ TClienteCrudo }

constructor TClienteCrudo.Create(APuerto: Integer; const APeticion: string);
var
  Donde: TSockAddrIn;
  Datos: TWSAData;
  Plazo: Cardinal;
begin
  inherited Create;
  WSAStartup($0202, Datos);
  FSocket := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  Donde := Default(TSockAddrIn);
  Donde.sin_family := AF_INET;
  Donde.sin_addr.S_addr := htonl(INADDR_LOOPBACK);
  Donde.sin_port := htons(APuerto);
  Exige(connect(FSocket, TSockAddr(Donde), SizeOf(Donde)) = 0, 'el servidor no acepta la conexion');
  Plazo := 1000;
  setsockopt(FSocket, SOL_SOCKET, SO_RCVTIMEO, @Plazo, SizeOf(Plazo));
  var B := ABytes(APeticion);
  send(FSocket, B[0], Length(B), 0);
end;

destructor TClienteCrudo.Destroy;
begin
  Cuelga;
  WSACleanup;
  inherited;
end;

function TClienteCrudo.LeeHasta(const ATrozo: string; ASegundos: Integer): string;
var
  Lee: array[0..8191] of Byte;
  B: TBytes;
begin
  var Hasta := Segundos + ASegundos;
  while not FLeido.Contains(ATrozo) and (Segundos < Hasta) do
  begin
    var N := recv(FSocket, Lee, SizeOf(Lee), 0);
    if N = 0 then
      Break; // el servidor ha cerrado
    if N < 0 then
      Continue; // aun nada
    SetLength(B, N);
    Move(Lee, B[0], N);
    FLeido := FLeido + DeBytes(B);
  end;
  Result := FLeido;
end;

procedure TClienteCrudo.Cuelga(ADeGolpe: Boolean);
var
  L: TLinger;
begin
  if FSocket = INVALID_SOCKET then
    Exit;
  if ADeGolpe then
  begin
    L.l_onoff := 1;
    L.l_linger := 0;
    setsockopt(FSocket, SOL_SOCKET, SO_LINGER, @L, SizeOf(L));
  end;
  closesocket(FSocket);
  FSocket := INVALID_SOCKET;
end;

end.
