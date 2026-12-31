unit Mcp.Tools.Adb;

{ delphi_adb: the Android side of remote targets. The IDE's Project Manager
  lists deployable Android devices by asking adb; this is that list without
  the IDE - see the devices hanging off THIS server (USB or wifi adb),
  attach one over the network (adb connect ip:port), and install a built
  .apk on one. The adb binary is the IDE's own Android SDK's (SDKAdbPath in
  the .sdk files the SDK Manager writes), discovered per install - never
  hardcoded.

  The point (the deploy "matiz"): the agent programs from anywhere, but the
  DEVICES hang off this server's machine/network. A deploy target is always
  a parameter (a PAServer profile, an adb serial) - never the agent's own
  machine. Arguments are vetted at the gate (AdbArgDenied) like every other
  command-line sink; connect/disconnect/install are write-level. }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts,
  Lsp.Attributes;  // [RutaDelServidor]: que parametro es una ruta NUESTRA

type
  TDelphiAdbParams = class
  private
    FCommand: string;
    FAddress: string;
    FDevice: string;
    FApk: string;
    FApp: string;
    FOut: string;
    FX: string;
    FY: string;
    FKey: string;
    FFilter: string;
    FLines: string;
    FInline: Boolean;
    FMaxWidth: Integer;
    FFrame: string;
    FToX: string;
    FToY: string;
    FHoldMs: string;
    FVia: string;
    FText: string;
    FRegion: string;
  public
    // inline: Boolean, true si no llega (el de delphi_designer)
    constructor Create;
    [SchemaDescription(SP_ADB_COMMAND)]
    property Command: string read FCommand write FCommand;
    [SchemaDescription(SP_ADB_ADDRESS)]
    property Address: string read FAddress write FAddress;
    [SchemaDescription(SP_ADB_DEVICE)]
    property Device: string read FDevice write FDevice;
    [SchemaDescription(SP_ADB_APK)]
    [RutaDelServidor]
    property Apk: string read FApk write FApk;
    [SchemaDescription(SP_ADB_APP)]
    property App: string read FApp write FApp;
    // Donde se guarda, en LOCAL: una captura, como en delphi_desktop, por EL mismo resolutor
    // (Lsp.Capturas.CaptureTarget: una carpeta, o un fichero con la extension real de la
    // captura); el logcat, un fichero .txt o .log. Ruta nuestra (decia "aqui un FICHERO y alli una
    // CARPETA": desde la 1.0.13 no, revisor del paisaje C de la ronda 7 de la 1.35)
    [SchemaDescription(SP_ADB_OUT)]
    [RutaDelServidor]
    property Out: string read FOut write FOut;
    // numeros por contrato, publicados como number (C3 de cierre-final-1-29-1)
    [SchemaDescription(SP_ADB_X)]
    [NumeroComoTexto]
    property X: string read FX write FX;
    [SchemaDescription(SP_ADB_Y)]
    [NumeroComoTexto]
    property Y: string read FY write FY;
    [SchemaDescription(SP_ADB_KEY)]
    property Key: string read FKey write FKey;
    [SchemaDescription(SP_ADB_FILTER)]
    property Filter: string read FFilter write FFilter;
    [SchemaDescription(SP_ADB_LINES)]
    [NumeroComoTexto]
    property Lines: string read FLines write FLines;
    [SchemaDescription(SP_ADB_INLINE)]
    property Inline_: Boolean read FInline write FInline;
    [SchemaDescription(SP_ADBLINUX_MAXWIDTH)] // la de delphi_desktop: decia "a tap" (revisor 1.30)
    property MaxWidth: Integer read FMaxWidth write FMaxWidth;
    [SchemaDescription(SP_CAPTURE_FRAME)]
    property Frame: string read FFrame write FFrame;
    // los gestos de delphi_desktop en Android (informes de Fable, 27-nov-2026)
    [SchemaDescription(SP_ADB_TOX)]
    [NumeroComoTexto]
    property ToX: string read FToX write FToX;
    [SchemaDescription(SP_ADB_TOY)]
    [NumeroComoTexto]
    property ToY: string read FToY write FToY;
    [SchemaDescription(SP_ADB_HOLDMS)]
    [NumeroComoTexto]
    property HoldMs: string read FHoldMs write FHoldMs;
    [SchemaDescription(SP_ARRASTRE_VIA)]
    property Via: string read FVia write FVia;
    [SchemaDescription(SP_ADB_TEXT)]
    property Text: string read FText write FText;
    [SchemaDescription(SP_ADB_REGION)]
    property Region: string read FRegion write FRegion;
  end;

  TDelphiAdbTool = class(TMCPToolBase<TDelphiAdbParams>)
  private
    function Ejecuta(const Params: TDelphiAdbParams): string;
  protected
    function ExecuteWithParams(const Params: TDelphiAdbParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.Classes,
  System.JSON,
  System.IOUtils,
  System.StrUtils,
  MCPServer.Registration,
  Lsp.Discovery,
  Lsp.Dproj,
  Lsp.Guard,
  Lsp.Puertas,   // ColocaContenido: un out= se coloca con la puerta, sellando lo que habia
  Lsp.ProcessLaunch, // EnComillas: un valor en una linea de orden
  Lsp.Png,       // TamanoPngBytes: LA cabecera de un PNG; y si llego entero
  Lsp.Imagen,    // RecortaPngBytes: EL recortador de la familia de capturas (region=)
  Lsp.InlineImages, // DeliverCapture: la entrega de una captura, la de toda la casa
  Lsp.BuildRunner,
  Lsp.Codificacion,
  Lsp.Pascal, // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.Listas,
  Lsp.Lineas,
  Lsp.Capturas,
  Lsp.JuecesDeArgumentos,
  Lsp.Rutas,
  System.Math,
  System.Types;

{ El valor de una linea "<clave>: <valor>" de la salida de `wm size` / `wm
  density` ("Physical size: 1080x1920", "Override density: 320"); '' si no
  esta. Un solo lector para las cuatro claves. }
function ValorWm(const ASalida, AClave: string): string;
var
  L: string;
begin
  Result := '';
  for L in LineasDelTexto(ASalida) do
    if L.Trim.StartsWith(AClave + ':', True) then
      Exit(L.Trim.Substring(Length(AClave) + 1).Trim);
end;

{ "1080x1920" -> 1080, 1920. }
function PartirTamano(const S: string; out W, H: Integer): Boolean;
var
  P: TArray<string>;
begin
  P := SinMayusculas(S).Split(['x']);
  Result := (Length(P) = 2) and TryStrToInt(P[0].Trim, W) and
    TryStrToInt(P[1].Trim, H) and (W > 0) and (H > 0);
end;

constructor TDelphiAdbParams.Create;
begin
  inherited Create;
  FInline := True;
end;

constructor TDelphiAdbTool.Create;
begin
  inherited;
  FName := 'delphi_adb';
  FDescription := SD_ADB;
end;

{ The SDK Manager's own adb, recorded in the Android .sdk files it writes
  (SDKAdbPath) - those of THIS server's Delphi, never another install's
  (5-oct-2026). '' con AMotivo cuando no hay SDK de Android o cuando el adb
  que nombra esta en una carpeta donde esta sesion escribe: seria el del
  agente, lanzado como el servicio. El juicio vive aqui y no en el llamador
  (revisor del paisaje de la 1.27; la regla del programa por su ruta,
  ProgramaDelOperador, como PaClientPath). }
function FindAdb(out AMotivo: string): string;
var
  Info: TRadStudioInfo;
  F, P: string;
begin
  Result := '';
  AMotivo := MsgText(SR_ADB_NO_SDK);
  Info := DiscoverRadStudio;
  if not Info.Found then
    Exit;
  for F in SdksDelIde(Info.Version) do // EL lector de la lista
  begin
    P := TagValue(LeeTexto(F, [ltIde]), 'SDKAdbPath');
    if (P <> '') and TFile.Exists(P) then
    begin
      Result := ProgramaFueraDelAgente(P);
      if Result = '' then
        AMotivo := MsgFmt(SR_ADB_DONDE_ESCRIBE_FMT, [P])
      else
        AMotivo := '';
      Exit;
    end;
  end;
end;

{ El demonio de adb (puerto 5037) tiene que sobrevivir a UNA llamada: lanzado desde
  dentro del job moria con ella y cada conexion wifi se perdia entre una llamada y la
  siguiente - connect decia "connected" y el devices siguiente no veia nada (medido
  2026-09-23, con el movil de David). start-server es idempotente y barato; fuera del
  job se queda. }
procedure ArrancaAdb(const AAdb: string);
begin
  RunDetached(ComillasSinEscape(AAdb) + ' start-server', 15000);
end;

function RunAdb(const AAdb, AArgs: string; ATimeoutMs: Integer;
  out AExitCode: Cardinal): string; overload;
begin
  ArrancaAdb(AAdb);
  Result := RunCaptured(ComillasSinEscape(AAdb) + ' ' + AArgs, ATimeoutMs, AExitCode);
end;

{ ...y si lo paro nuestro plazo, aparte (ACortado): la linea que lo dice detras de la salida (SYS-049)
  la quitaba el filter del logcat, y salia como un fallo de adb }
function RunAdb(const AAdb, AArgs: string; ATimeoutMs: Integer; out AExitCode: Cardinal;
  out ACortado: Boolean): string; overload;
begin
  ArrancaAdb(AAdb);
  Result := DecodificaHijo(RunCapturedBytes(ComillasSinEscape(AAdb) + ' ' + AArgs, ATimeoutMs, AExitCode,
    ACortado), phConsola);
end;

const
  { La captura y lo que mide la pantalla, en UN viaje: wm contesta mientras el
    dispositivo hace el PNG, y sus lineas van delante. Eran cinco ordenes (un fichero en
    /sdcard, su pull, su rm y las dos de wm): 1,64 s contra 1,03 en una Tab S6 Lite. La
    imagen cruda con gzip, para hacer aqui el PNG, no gana nada: 0,99 (27-dic-2026) }
  ADB_ORDEN_DE_CAPTURA = 'screencap -p | { wm size </dev/null; wm density </dev/null; cat; }';
  { lo que tarde en hacerse y en llegar: por una wifi mala son segundos }
  ADB_PLAZO_DE_CAPTURA_MS = 90000;
  { el log ENTERO del dispositivo: 32 MB en 4,7 s por la wifi de aqui (31-dic-2026). Si no llega, lo
    ultimo: 20.000 lineas son 1,1 s por la misma. Entre los dos, los 45 s que esperaba antes }
  ADB_PLAZO_DEL_LOG_MS = 30000;
  ADB_PLAZO_DE_LO_ULTIMO_MS = 15000;
  ADB_LO_ULTIMO = 20000;

{ La pantalla del dispositivo: su PNG, ENTERO, en APng, y lo que vino delante en ATexto:
  las lineas de wm; sin imagen, por que no la hay. Por exec-out, que da los bytes tal
  cual (el estropicio que se midio una vez era de la consola, no de una tuberia), y no
  dice el codigo de alli: el juez es la imagen. }
function CapturaDeAdb(const AAdb, ADevArg: string; out APng: TArray<Byte>;
  out ATexto: string; out AExitCode: Cardinal): Boolean;
var
  Todo: TArray<Byte>;
  Cortado: Boolean;
  Desde: Integer;
begin
  ArrancaAdb(AAdb);
  Todo := RunCapturedBytes(ComillasSinEscape(AAdb) + ' ' + ADevArg + 'exec-out ' +
    EnComillas(ADB_ORDEN_DE_CAPTURA), ADB_PLAZO_DE_CAPTURA_MS, AExitCode, Cortado);
  Desde := DondeEmpiezaElPng(Todo);
  APng := nil;
  if Desde >= 0 then
    APng := Copy(Todo, Desde, MaxInt)
  else
    Desde := Length(Todo);
  // por EL decodificador de la casa: una cortada en su firma no es texto, y la RTL lanzaba
  ATexto := DecodificaHijo(Copy(Todo, 0, Desde), phConsola);
  Result := PngEntero(APng);
  if Result then
    Exit;
  // el porque es lo que dijo screencap, no lo que mide la pantalla
  var Porque := '';
  for var L in LineasDelTexto(ATexto) do
    if (L.Trim <> '') and not L.StartsWith('Physical ') and not L.StartsWith('Override ') then
      AnadeLinea(Porque, L.Trim);
  if APng <> nil then
    AnadeLinea(Porque, MsgFmt(SF_ADB_CAPTURA_A_MEDIAS_FMT, [Length(APng)]));
  if Cortado then
    AnadeLinea(Porque, MsgFmt(SN_PROCESO_CORTADO_FMT, [ADB_PLAZO_DE_CAPTURA_MS div 1000]));
  ATexto := Porque;
end;

{ LISTA QUE IMITA A UN JUEZ, declarada (WHEN SEEN de F1 de la 1.29): las
  frases con las que adb dice que perdio el dispositivo. adb solo lo dice en
  prosa (el codigo de salida no separa "no esta" de otro fallo), asi que es una
  gramatica nuestra, UNA, aqui; solo puede encoger. Field report (EDA51):
  Android switches wireless debugging OFF on its own after a while, and the
  port changes on re-enable. Nothing to auto-reconnect server-side - it takes
  a hand on the device - so the honest move is to RECOGNIZE adb's device-loss
  messages and append the recovery path. }
function DeviceGone(const AOutput: string): Boolean;
var
  L: string;
begin
  L := SinMayusculas(AOutput);
  Result := L.Contains('not found') or L.Contains('offline') or
    L.Contains('no devices/emulators') or L.Contains('failed to connect') or
    L.Contains('cannot connect') or L.Contains('connection refused') or
    L.Contains('waiting for device');
end;

{ EL fallo de una orden de adb: sin dispositivo (adb lo dice con sus
  palabras), ADB-007 con el camino de vuelta; si no, ADB-027 con su salida.
  Lo llaman ResultadoAdb y los que YA decidieron que fallo aunque adb saliera
  con 0 (el get-state previo del logcat, el screencap, la captura que no
  llego): por ResultadoAdb, un exit 0 volvia a salir como EXITO (V63 de la
  1.23). }
function FalloDeAdb(const AOutput: string; AExitCode: Integer): string;
begin
  if DeviceGone(AOutput) then
    Exit(MsgFmt(SR_ADB_GONE_FMT, [AOutput.Trim]));
  // sin una palabra de adb (exit 255 tras apagarse sola la depuracion
  // inalambrica: informes de Fable, 27-nov-2026), su negativa propia: la
  // reconoce la salida de la tool y le pregunta a adb como esta el dispositivo
  if AOutput.Trim = '' then
    Exit(MsgFmt(SR_ADB_FALLO_SIN_TEXTO_FMT, [AExitCode]));
  Result := MsgFmt(SR_ADB_FALLO_FMT, [AExitCode, AOutput.Trim]);
end;

{ LO que contesta una orden de adb: si el dispositivo no esta (adb lo dice
  con sus palabras) o adb acabo con error, un FALLO con su salida detras;
  si no, AExito (o la salida tal cual). Un sitio: GoneHint pegaba una NOTA a
  la salida cruda y un screenshot, un install o un tap sin dispositivo
  salian como exito sin haberse hecho (segunda revision, 27-sep-2026). }
function ResultadoAdb(const AOutput: string; AExitCode: Integer;
  const AExito: string = ''): string;
begin
  // solo con adb acabado en ERROR: las siete frases de DeviceGone sobre toda
  // la salida ganaban a un exit 0 (una linea de logcat con "offline" daba un
  // falso "dispositivo perdido"; lote 4 del censo de jueces, 18-oct-2026)
  if AExitCode <> 0 then
    Exit(FalloDeAdb(AOutput, AExitCode));
  if AExito <> '' then
    Result := AExito
  else
    Result := AOutput.Trim;
end;

{ La orden del dispositivo de un drag con holdms o via (Lsp.InlineImages.CaminoDelArrastre):
  apretar, quedarse quieto, pasar por cada punto en pasos -un salto no empieza un arrastre- y
  soltar en el ultimo, todo en UNA orden. Cada input tarda ~100 ms (medido el 24-dic-2026 en
  una Tab S6 Lite): esa es la pausa entre pasos, y APlazo crece con ellos. Solo numeros. }
function OrdenDeArrastre(AX, AY: Integer; const ACamino: TArray<TPoint>; AEspera: Integer;
  var APlazo: Integer): string;
const
  PASOS_POR_TRAMO = 5;
  MS_POR_ORDEN = 400; // holgado: en una maquina lenta tarda mas
begin
  Result := Format('input motionevent DOWN %d %d', [AX, AY]);
  if AEspera > 0 then
    Result := Result + Format('; sleep %d.%.3d', [AEspera div 1000, AEspera mod 1000]);
  var DX := AX;
  var DY := AY;
  for var P in ACamino do
  begin
    for var I := 1 to PASOS_POR_TRAMO do
      Result := Result + Format('; input motionevent MOVE %d %d',
        [DX + (P.X - DX) * I div PASOS_POR_TRAMO, DY + (P.Y - DY) * I div PASOS_POR_TRAMO]);
    DX := P.X;
    DY := P.Y;
  end;
  Result := Result + Format('; input motionevent UP %d %d', [DX, DY]);
  Inc(APlazo, AEspera + (Length(ACamino) * PASOS_POR_TRAMO + 2) * MS_POR_ORDEN);
end;

{ Si adb dice con SUS palabras que NO hizo lo pedido aunque saliera con 0. Su
  codigo miente en dos ordenes (medido con adb 37.0.0, V63 de la 1.23):
  connect sale con 0 sin conectar ("cannot connect to <ip:port>: ...") y am
  start sin arrancar ("Error type 3", "Error: Activity class ... does not
  exist."); disconnect no (sale con 1) y lo juzga su codigo. Ahi no hay otro
  juez que sus palabras: esta es LA gramatica nuestra de ellas, y la siguiente
  orden que mienta va aqui. connect: lo hizo solo si dice "connected to"
  (tambien "already connected to"); am start: no lo hizo si una linea empieza
  por "Error" (un "Warning: Activity not started..." de una app que ya corre
  es exito). Las demas ordenes: lo dice su codigo. }
function NoLoHizoConCero(const AOrden, AOutput: string): Boolean;
begin
  Result := False;
  if AOrden = 'connect' then
    Exit(not AOutput.Contains('connected to'));
  if AOrden = 'am start' then
    for var L in LineasDelTexto(AOutput) do
      if L.TrimLeft.StartsWith('Error') then
        Exit(True);
end;

const
  // la actividad de toda app FMX de Delphi: la plantilla del AndroidManifest la nombra
  ACTIVIDAD_FMX = 'com.embarcadero.firemonkey.FMXNativeActivity';
  // command=key: the whole vocabulary - fixed navigation keys, no free
  // keycodes. Text goes only by command=type (1.30): printable ASCII, quoted
  // for sh (EnComillasDeSh). Sus NOMBRES, en el orden de estos codigos:
  // TECLAS_DE_ADB (Lsp.Texts), la misma lista que dicen sus textos
  KEY_CODES: array[0..9] of string = ('KEYCODE_BACK', 'KEYCODE_HOME',
    'KEYCODE_ENTER', 'KEYCODE_APP_SWITCH', 'KEYCODE_WAKEUP',
    'KEYCODE_DPAD_UP', 'KEYCODE_DPAD_DOWN', 'KEYCODE_DPAD_LEFT',
    'KEYCODE_DPAD_RIGHT', 'KEYCODE_TAB');

{ El paquete APedido entre los que lista el dispositivo (la salida de "pm
  list packages": una linea "package:<nombre>" por paquete), con el nombre
  que da el: el exacto, o el UNICO que solo difiere en mayusculas (Android las
  distingue, y am start tambien). '' si no esta o hay mas de uno. Lo tecleado
  solo elige (V8 de la 1.23). }
function PaqueteInstalado(const ALista, APedido: string): string;
var
  Parecidos: TArray<string>;
begin
  Result := '';
  Parecidos := nil;
  for var L in LineasDelTexto(ALista) do
  begin
    var P := L.Trim;
    if not P.StartsWith('package:') then
      Continue;
    P := P.Substring(Length('package:')).Trim;
    if P = APedido then
      Exit(P);
    if SameText(P, APedido) then
      Parecidos := Parecidos + [P];
  end;
  if Length(Parecidos) = 1 then
    Result := Parecidos[0];
end;

{ Si el dispositivo lanza AApp por la actividad de una app FMX, en la salida de
  resolve-activity --brief: su ultima linea es paquete/clase, y la clase va en forma
  corta (.FMXNativeActivity) si empieza por el paquete (medido en una tablet con
  com.embarcadero.firemonkey). }
function LanzaLaActividadFmx(const ASalida, AApp: string): Boolean;
begin
  Result := False;
  for var L in LineasDelTexto(ASalida) do
  begin
    var Trozos := L.Trim.Split(['/']);
    if (Length(Trozos) = 2) and (Trozos[0] = AApp) then
      Exit((Trozos[1] = ACTIVIDAD_FMX) or (AApp + Trozos[1] = ACTIVIDAD_FMX));
  end;
end;

{ El paquete que pide el agente, ELEGIDO entre los que lista el dispositivo
  (PaqueteInstalado): '' y su negativa si no se pudo preguntar o no esta. }
function PaqueteDelDispositivo(const AAdb, ADevArg, AApp: string; out ANegativa: string): string;
var
  Salida: string;
  Codigo: Cardinal;
begin
  Result := '';
  ANegativa := '';
  Salida := RunAdb(AAdb, ADevArg + 'shell pm list packages', 30000, Codigo);
  if Codigo <> 0 then
  begin
    ANegativa := ResultadoAdb(Salida, Codigo);
    Exit;
  end;
  Result := PaqueteInstalado(Salida, AApp);
  if Result = '' then
    ANegativa := MsgFmt(SR_ADB_APP_NO_INSTALADA_FMT, [AApp]);
end;

{ Una linea de adb (discover, devices) como se lee en una consola: adb separa
  sus columnas con un tabulador, que en el JSON salia como \t dentro del texto
  (P7 de la 1.29.1, Hermes 8-nov). Dos blancos y no uno: un nombre mDNS
  numerado lleva uno dentro ("adb-X (2)"). }
function LineaDeAdb(const ALinea: string): string;
begin
  Result := ALinea.Trim.Replace(#9, '  ');
end;

{ La orden de dispositivo que escribe ATexto (delphi_adb type): "input text" por
  trozos, cada uno entre comillas de sh (EnComillasDeSh) y con sus blancos como %s,
  que es como input text los recibe; un salto de linea (LF, CRLF o CR) pulsa Enter
  una vez y un tabulador, Tab, como teclas (input text se los comia: medido). Un
  "%s" del propio texto se parte entre dos input text: dentro de uno seria un
  blanco. ATexto ya paso la puerta: ASCII imprimible, saltos y tabulador. }
{ El KEYCODE de una tecla de delphi_adb por su NOMBRE (TECLAS_DE_ADB, en el orden
  de KEY_CODES): el Enter y el Tab que pulsa type, sin escribir sus codigos otra vez. }
function TeclaDeAdb(const ANombre: string): string;
begin
  Result := KEY_CODES[IndexText(ANombre, TECLAS_DE_ADB.Split([SEPARADOR_DE_TECLAS_DE_ADB]))];
end;

function OrdenDeTexto(const ATexto: string): string;
var
  Trozo: string;
  I: Integer;

  procedure Anade(const S: string);
  begin
    if Result <> '' then
      Result := Result + '; ';
    Result := Result + S;
  end;

  procedure Suelta;
  begin
    if Trozo <> '' then
      Anade('input text ' + EnComillasDeSh(Trozo.Replace(' ', '%s')));
    Trozo := '';
  end;

begin
  Result := '';
  Trozo := '';
  I := 1;
  while I <= Length(ATexto) do
  begin
    var C := ATexto[I];
    if CharInSet(C, [#10, #13]) then
    begin
      Suelta;
      Anade('input keyevent ' + TeclaDeAdb('enter'));
      if (C = #13) and (I < Length(ATexto)) and (ATexto[I + 1] = #10) then
        Inc(I);
    end
    else if C = #9 then
    begin
      Suelta;
      Anade('input keyevent ' + TeclaDeAdb('tab'));
    end
    else
    begin
      if (C = 's') and Trozo.EndsWith('%') then
        Suelta;
      Trozo := Trozo + C;
    end;
    Inc(I);
  end;
  Suelta;
end;

{ adb fallo sin decir por que (ADB-037): con un dispositivo nombrado, se le
  pregunta a adb como esta AHORA (get-state, su juez) y se dice: un fallo de la
  captura y una conexion que se fue no se distinguian (informes de Fable,
  27-nov-2026). Lo que hizo la orden no cambia. }
{ El trozo de la orden de adb que elige el dispositivo (adb -s <serial>, DELANTE del
  subcomando), con su espacio detras; '' sin dispositivo. Entre comillas: un nombre mDNS
  numerado lleva un blanco ("adb-X (2)._adb-tls-connect._tcp"). La puerta ya juzgo el
  nombre. Estaba a mano dos veces (E11 del revisor del paisaje de la 1.35). }
function ArgDelDispositivo(const ADevice: string): string;
begin
  Result := '';
  if ADevice.Trim <> '' then
    Result := '-s ' + EnComillas(ADevice.Trim) + ' ';
end;

function TDelphiAdbTool.ExecuteWithParams(const Params: TDelphiAdbParams): string;
begin
  Result := Ejecuta(Params);
  if (Params.Device.Trim = '') or not EsMsg(Result, SR_ADB_FALLO_SIN_TEXTO_FMT) then
    Exit;
  var SinAdb: string;
  var Adb := FindAdb(SinAdb);
  if Adb = '' then
    Exit;
  var Codigo: Cardinal;
  var Estado := RunAdb(Adb, ArgDelDispositivo(Params.Device) + 'get-state', 10000, Codigo).Trim;
  if Estado = '' then
    Estado := MsgText(SF_ADB_NADA);
  Result := Result + #10 + MsgFmt(SN_ADB_ESTADO_AHORA_FMT, [Params.Device.Trim, Estado]);
end;

function TDelphiAdbTool.Ejecuta(const Params: TDelphiAdbParams): string;
var
  Cmd, Adb, Args, Output, L, Denied, DevArg: string;
  ExitCode: Cardinal;
  Return: TJSONObject;
  Devices: TJSONArray;
  N: Integer;
begin
  Cmd := SinMayusculas(Params.Command.Trim);
  // lo que no es del comando se dice (Lsp.Guard.ParametroQueNoVa): aqui se
  // ignoraba en silencio (decima revision). device va con los que hablan con
  // UN dispositivo (adb -s): discover, devices, connect y disconnect lo
  // callaban (Opus en Hermes, 1.22.1)
  var Suyos, VaCon: string;
  var Sobra := ParametroQueNoVa(IfThen(Cmd = '', 'devices', Cmd), ADB_CAMPOS,
    ['device', Params.Device, '',
     'address', Params.Address, '', 'apk', Params.Apk, '', 'app', Params.App, '',
     'out', Params.Out, '', 'x', Params.X, '', 'y', Params.Y, '', 'key', Params.Key, '',
     'filter', Params.Filter, '', 'lines', Params.Lines, '', 'inline', IfThen(Params.Inline_, 'true', 'false'), 'true',
     'maxwidth', IfThen(Params.MaxWidth <> 0, IntToStr(Params.MaxWidth)), '',
     'frame', Params.Frame, '', 'tox', Params.ToX, '', 'toy', Params.ToY, '',
     'holdms', Params.HoldMs, '', 'via', Params.Via, '',
     'text', Params.Text, '', 'region', Params.Region, ''], Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_ADB_NO_VA_CON_COMANDO_FMT, [Sobra, IfThen(Cmd = '', 'devices', Cmd),
      IfThen(Cmd = '', 'devices', Cmd), Suyos]) + VaCon);
  var SinAdb: string;
  Adb := FindAdb(SinAdb);
  if Adb = '' then
    Exit(SinAdb);
  // a serial goes BEFORE the subcommand (adb -s <serial> <cmd>). The gate
  // already vetted the device token. Entre comillas: un nombre mDNS numerado
  // lleva un blanco ("adb-X (2)._adb-tls-connect._tcp").
  DevArg := ArgDelDispositivo(Params.Device);
  if Cmd = 'discover' then
  begin
    // mDNS: the devices ANNOUNCING wireless debugging, each with its ip:port.
    // "adb-XXXX  _adb-tls-connect._tcp  192.0.2.163:5556" (or _adb._tcp).
    Output := RunAdb(Adb, 'mdns services', 20000, ExitCode);
    // un adb que fallo no es "no hay ninguno" (E5 de cierre-1-37-0), como en las demas ordenes
    if ExitCode <> 0 then
      Exit(FalloDeAdb(Output, ExitCode));
    Return := TJSONObject.Create;
    Devices := TJSONArray.Create;
    Return.AddPair('discovered', Devices);
    try
      for L in LineasDelTexto(Output) do
        if L.Contains('_adb') and L.Contains(':') then
          Devices.Add(LineaDeAdb(L));
      Return.AddPair('note', MsgText(SN_ADB_DISCOVER));
      Result := Return.ToJSON;
    finally
      Return.Free;
    end;
  end
  else if (Cmd = '') or (Cmd = 'devices') then
  begin
    Output := RunAdb(Adb, 'devices -l', 30000, ExitCode);
    if ExitCode <> 0 then
      Exit(FalloDeAdb(Output, ExitCode));
    Return := TJSONObject.Create;
    Devices := TJSONArray.Create;
    Return.AddPair('devices', Devices);
    try
      for L in LineasDelTexto(Output) do
        if (L.Trim <> '') and not L.StartsWith('List of devices') and
           not L.Contains('daemon') then
          Devices.Add(LineaDeAdb(L));
      Return.AddPair('note', MsgText(SN_ADB_DEVICES));
      Result := Return.ToJSON;
    finally
      Return.Free;
    end;
  end
  else if Cmd = 'logcat' then
  begin
    // A bounded DUMP (-d), never a stream: a request/response tool cannot
    // tail. -t N is the last N lines; filter is applied here, not as an adb
    // tag spec, so it matches anywhere in the line.
    if (Params.Lines.Trim <> '') and not TryStrToInt(Params.Lines.Trim, N) then
      Exit(MsgFmt(SR_ADB_LINES_FMT, [Params.Lines.Trim])); // 'abc' pasaba como el defecto
    N := StrToIntDef(Params.Lines.Trim, StrToInt(LINEAS_LOGCAT));
    // clients that type every parameter send lines=0 for "unset" (measured
    // in the field: hermes' client fills all fields with zero defaults) -
    // 0 means the default, same as an absent param
    if N = 0 then
      N := StrToInt(LINEAS_LOGCAT);
    if Params.Lines.Trim <> '' then
      if (N < 1) or (N > StrToInt(TOPE_LOGCAT)) then
        Exit(MsgFmt(SR_ADB_LINES_FMT, [Params.Lines.Trim]));
    // out= vetted BEFORE touching adb (fail fast)
    if Params.Out.Trim <> '' then
    begin
      // out= ESCRIBE: lo que EL escritor (ColocaContenido) negaria al colocar,
      // por SU pregunta y no tras el logcat - la puerta de escribir (solo
      // lectura incluida), las carpetas muertas, una CARPETA donde va el
      // fichero, el atributo de solo lectura, una ruta que con su temporal no
      // cabe (revisor de P4; 2s de la 1.18.2). Se componia aqui a mano y
      // admitia la temporal vieja de una raiz (V6 de la 1.23). Y .txt o .log:
      // EL juez de un volcado, el mismo de remote-run (VolcadoDenegado)
      Denied := VolcadoDenegado(Params.Out.Trim, MsgText(SR_ADB_OUT_LOG));
      if Denied <> '' then
        Exit(Denied);
    end;
    // logcat on a missing device WAITS instead of erroring (measured:
    // "- waiting for device -" until the timeout); get-state answers the
    // absence instantly.
    if DevArg <> '' then
    begin
      Output := RunAdb(Adb, DevArg + 'get-state', 10000, ExitCode);
      // lo decide AQUI: con exit 0 tambien es un fallo (por ResultadoAdb salia
      // como respuesta buena; V63 de la 1.23)
      if DeviceGone(Output) or (ExitCode <> 0) then
        Exit(FalloDeAdb(Output, ExitCode));
    end;
    // con filter, en el log ENTERO del dispositivo, y de lo que case las N mas
    // recientes: -t N recortaba ANTES de filtrar y la linea de la app quedaba
    // fuera (A20 de la 1.29, medido en la tablet: 302.624 lineas, las de la
    // app 27.000 atras; el volcado entero, 32,8 MB en 4,8 s). El -e de logcat
    // filtraria en el dispositivo, pero solo el MENSAJE: la etiqueta que el
    // contrato de filter nombra dejaria de casar. Sin filter, las N ultimas
    const UN_LOG = 'logcat -d -v time';
    var Cortado := False;
    var Incompleto := '';
    if Params.Filter.Trim = '' then
      Output := RunAdb(Adb, DevArg + UN_LOG + ' -t ' + IntToStr(N), ADB_PLAZO_DEL_LOG_MS +
        ADB_PLAZO_DE_LO_ULTIMO_MS, ExitCode, Cortado)
    else
    begin
      Output := RunAdb(Adb, DevArg + UN_LOG, ADB_PLAZO_DEL_LOG_MS, ExitCode, Cortado);
      // adb manda lo VIEJO primero: lo que no llego es lo reciente, que es lo que se busca. Solo eso, otra vez
      if Cortado then
      begin
        Output := RunAdb(Adb, DevArg + UN_LOG + ' -t ' + IntToStr(ADB_LO_ULTIMO), ADB_PLAZO_DE_LO_ULTIMO_MS,
          ExitCode, Cortado);
        if not Cortado and (ExitCode = 0) then
          Incompleto := MsgFmt(SN_ADB_LOGCAT_LO_ULTIMO_FMT, [ADB_PLAZO_DEL_LOG_MS div 1000, ADB_LO_ULTIMO]);
      end;
    end;
    // a lost device must say so, not hide as "(logcat vacio)" - but only
    // when adb ITSELF failed. The dump's content is the device's own system
    // log, which naturally carries "failed to connect"/"offline" noise:
    // field 2026-08-21 (hermes report), a 5000-line dump false-positived
    // the marker scan and Exit'ed the RAW dump inline - 611KB past the
    // filter, the out= file and the 400-line cap in one move. The get-state
    // precheck above already answers for a device gone BEFORE the call.
    // Un exit distinto de 0 SIN nada recibido es el fallo de adb; CON algo,
    // un volcado que adb no acabo: lo que llego va como siempre (filtro, out=,
    // cola) y la nota lo dice con su exit. Antes, sin las palabras de un
    // dispositivo perdido, salia como el log entero, y con ellas (el log del
    // propio dispositivo las trae) el volcado crudo dentro del fallo (A10 de
    // la 1.29, medido con la tablet: exit 255 y 3.788 de unas 5.300 lineas)
    if Cortado then // lo paramos nosotros: su codigo no es un error de adb
      Incompleto := MsgFmt(SN_ADB_LOGCAT_CORTADO_FMT, [(ADB_PLAZO_DEL_LOG_MS + ADB_PLAZO_DE_LO_ULTIMO_MS) div 1000])
    else if ExitCode <> 0 then
    begin
      if Output.Trim = '' then
        Exit(FalloDeAdb(Output, ExitCode));
      Incompleto := MsgFmt(SN_ADB_LOGCAT_INCOMPLETO_FMT, [ExitCode]);
    end;
    var Txt: string;
    if Params.Filter.Trim <> '' then
    begin
      // en una lista (un log entero son cientos de miles de lineas: sumar a un
      // array lo copiaba entero a cada coincidencia), y de ella las N mas
      // recientes de las que casan (lines, como sin filtro)
      var Casan := TStringList.Create;
      var Filtered := TStringBuilder.Create;
      try
        for L in LineasDelTexto(Output) do
          if L.Contains(Params.Filter.Trim) then
            Casan.Add(L.TrimRight);
        for var K := Max(0, Casan.Count - N) to Casan.Count - 1 do
          Filtered.AppendLine(Casan[K]);
        Txt := Filtered.ToString.TrimRight;
      finally
        Filtered.Free;
        Casan.Free;
      end;
    end
    else
      Txt := Output.TrimRight;
    if Txt.Trim = '' then
      if Incompleto <> '' then // no llego entero: "vacio" seria decir de mas
        Txt := MsgText(SN_ADB_LOGCAT_NO_EN_LO_QUE_LLEGO)
      else
        Txt := IfThen(Params.Filter.Trim <> '', MsgFmt(SN_ADB_LOGCAT_VACIO_CONTENGAN_FMT,
          [Params.Filter.Trim]), MsgText(SN_ADB_LOGCAT_VACIO_SIN_LINEAS));
    if Params.Out.Trim <> '' then
    begin
      // The dump goes to a FILE the agent reads in ranges (delphi_read
      // pages at 400): a thousands-of-lines inline dump drowned a
      // 200k-context client in the field (312k tokens, 4 compressions).
      // un fichero que ya estaba (unas notas.txt) se pisaba sin copia (septima
      // revision), y la puerta de la entrada quedaba 55 s atras, los del
      // logcat (P4 de la segunda revision de la 1.17.0): EL escritor de un
      // producto, que la pregunta al escribir, sella lo que habia y sustituye
      // de un solo gesto bajo el cerrojo, como su gemela la captura. El
      // UTF-8 con su BOM, como lo escribia TFile.WriteAllText, por EL
      // codificador de la casa (lo componia aqui a mano; punto 4 de la
      // 1.18.2): laxo, porque el texto es del DISPOSITIVO, no del agente, y
      // medio caracter en su logcat no puede tumbar el volcado. Todo eso es EL
      // volcado de un texto (ColocaVolcado), el de delphi_build out= tambien
      var LineasDelVolcado: Int64 := 0;
      try
        LineasDelVolcado := ColocaVolcado(Params.Out.Trim, Txt);
      except
        on E: Exception do
          Exit(MsgExcepcion(E.ClassName, E.Message));
      end;
      Return := TJSONObject.Create;
      try
        // su ruta, sus lineas como delphi_read cuenta el fichero y sus bytes,
        // por EL que lo dice (el de remote-run, R8 del 10-nov-2026)
        PonElVolcado(Return, Params.Out.Trim, LineasDelVolcado, TFile.GetSize(Params.Out.Trim));
        Return.AddPair('note', MsgText(SN_ADB_LOGFILE));
        if Incompleto <> '' then
          Return.AddPair('incompleteNote', Incompleto);
        Result := Return.ToJSON;
      finally
        Return.Free;
      end;
    end
    else
    begin
      // inline: never more than the newest lines - protecting the client's
      // context is the server's job too. Por EL recorte de la casa
      // (ColaDeSalida, V80 de la 1.23.1: el tope estaba escrito a mano aqui,
      // en el build y en delphi_test), que acota tambien los caracteres
      var Cola := ColaDeSalida(Txt, LineasDeSalida);
      Result := Cola.Texto;
      if Cola.Cortada then
        Result := MsgFmt(SN_ADB_TAIL_FMT, [Cola.Total, Cola.Mostradas]) + #10 + Result;
      if Incompleto <> '' then
        Result := Incompleto + #10 + Result;
    end;
  end
  else if (Cmd = 'connect') or (Cmd = 'disconnect') then
  begin
    if Params.Address.Trim = '' then
      Exit(MsgText(SR_ADB_NEED_ADDRESS));
    // adb's own output line already says connected/failed - pass it through
    // por EL compositor de un argumento, como el dispositivo: la puerta ya la filtra
    // (BadDeviceToken), y esto no la deja suelta en la orden (E11 de la 1.35)
    Output := RunAdb(Adb, Cmd + ' ' + EnComillas(Params.Address.Trim), 30000, ExitCode);
    // ...pero connect sale con 0 aunque no conecte: lo dicen sus palabras
    // (NoLoHizoConCero), y la negativa da el camino de Android 11+ (V63)
    if (ExitCode = 0) and NoLoHizoConCero(Cmd, Output) then
      Exit(MsgFmt(SR_ADB_CONNECT_FALLO_FMT, [Params.Address.Trim, Output.Trim]));
    Result := ResultadoAdb(Output, ExitCode);
  end
  else if Cmd = 'install' then
  begin
    if Params.Apk.Trim = '' then
      Exit(MsgText(SR_ADB_NEED_APK));
    Denied := ReadPathDenied(Params.Apk);
    if Denied <> '' then
      Exit(Denied);
    if not TFile.Exists(Params.Apk) then
      Exit(NoEsFichero(Params.Apk, MsgFmt(SR_ADB_NO_EXISTE_APK_FMT, [Params.Apk])));
    Output := RunAdb(Adb, DevArg + 'install -r ' + EnComillas(Params.Apk),
      180000, ExitCode);
    Result := ResultadoAdb(Output, ExitCode);
  end
  else if Cmd = 'run' then
  begin
    if Params.App.Trim = '' then
      Exit(MsgText(SR_ADB_NEED_APP));
    // The IDE's "Deploy and Run": am start on the FMX native activity -
    // every Delphi app's activity (the AndroidManifest template names it).
    // This executes on the DEVICE, sandboxed by Android - nothing runs on
    // the server machine. Vetted at the gate.
    // Y el paquete, ELEGIDO entre los instalados (PaqueteInstalado): a am
    // start va el nombre que da el dispositivo, nunca lo tecleado (V8 de la
    // 1.23; era deuda declarada en el CLAUDE.md del repo)
    var App := PaqueteDelDispositivo(Adb, DevArg, Params.App.Trim, Result);
    if App = '' then
      Exit;
    Output := RunAdb(Adb, DevArg + 'shell am start -n ' + App + '/' + ACTIVIDAD_FMX, 30000, ExitCode);
    // am start sale con 0 aunque no arranque (la actividad no existe: no es
    // una app Delphi FMX): lo dicen sus palabras (NoLoHizoConCero, V63)
    if (ExitCode = 0) and NoLoHizoConCero('am start', Output) then
      Exit(MsgFmt(SR_ADB_RUN_FALLO_FMT, [App, Output.Trim]));
    Result := ResultadoAdb(Output, ExitCode);
  end
  else if Cmd = 'stop' then
  begin
    if Params.App.Trim = '' then
      Exit(MsgText(SR_ADB_NEED_APP));
    // lo unico que para una app colgada (key=back no la cierra; V64 de la 1.24), y
    // solo lo que run puede arrancar: la actividad de una app FMX, la que dice el
    // dispositivo. Nada de los Ajustes ni de lo que el usuario tenga abierto. El
    // nombre, el que da el, como en run
    var App := PaqueteDelDispositivo(Adb, DevArg, Params.App.Trim, Result);
    if App = '' then
      Exit;
    Output := RunAdb(Adb, DevArg + 'shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER ' + App,
      30000, ExitCode);
    if ExitCode <> 0 then
      Exit(ResultadoAdb(Output, ExitCode));
    if not LanzaLaActividadFmx(Output, App) then
      Exit(MsgFmt(SR_ADB_STOP_NO_ES_FMX_FMT, [App]));
    Output := RunAdb(Adb, DevArg + 'shell am force-stop ' + App, 30000, ExitCode);
    if ExitCode = 0 then
      Exit(MsgFmt(SK_ADB_PARADA_FMT, [App]));
    Result := ResultadoAdb(Output, ExitCode);
  end
  else if Cmd = 'screenshot' then
  begin
    // The agent's remote eyes (read-level, like logcat), in one trip (CapturaDeAdb).
    // "out" ya no es obligatorio ni tiene que acabar en ".png" a mano: lo
    // resuelve CaptureTarget (Lsp.Capturas), el mismo para toda la familia de
    // capturas. Se resuelve ANTES de tocar el dispositivo: un argumento malo de
    // quien llama se contesta sin preguntarle a nadie.
    const DevExt = '.png'; // lo que da screencap -p
    var Destino: string;
    var EnLaCasa: Boolean;
    // por stdio, inline=false sin out= no tendria por donde salir: se niega
    // antes de tocar el dispositivo (2ai de la 1.18.2)
    Denied := CapturaSinSalidaDenegada(Params.Inline_, Params.Out);
    if Denied <> '' then
      Exit(Denied);
    // region= (informes de Fable, 27-nov-2026: para leer un detalle habia que traer
    // la pantalla entera), por EL lector de la familia (ParseRegion), antes de
    // tocar el dispositivo
    var RX, RY, RW, RH, AnchoOrig, AltoOrig: Integer;
    // screenshot no lleva x,y: su frame va con region, o no convierte nada (D8 de los
    // revisores de la 1.33: se ignoraba sin decirlo)
    Denied := FrameSinRegion(Params.Frame, Params.Region);
    if Denied <> '' then
      Exit(Denied);
    var ConRecorte := Params.Region.Trim <> '';
    if ConRecorte and not ParseRegion(Params.Region.Trim, RX, RY, RW, RH) then
      Exit(MsgText(SR_ADB_REGION_BAD));
    // con frame, la region es de la imagen que el agente miro, como x,y: FrameRegion
    // (EL conversor de la familia) la lleva a pixeles de la PANTALLA, y al PNG se pasa
    // tras medir la escala, abajo (David, 9-dic-2026: obligaba a dividir a mano)
    var RegionConFrame := ConRecorte and (Params.Frame.Trim <> '');
    if RegionConFrame then
    begin
      Denied := FrameRegion(Params.Frame, RX, RY, RW, RH);
      if Denied <> '' then
        Exit(Denied);
    end;
    Denied := CaptureTarget(Params.Out, CAPTURE_SUB_ANDROID, 'android', DevExt, Destino, EnLaCasa);
    if Denied <> '' then
      Exit(Denied);
    var Imagen: TArray<Byte>;
    if not CapturaDeAdb(Adb, DevArg, Imagen, Output, ExitCode) then
      Exit(FalloDeAdb(Output, ExitCode));
    { La pantalla REAL del dispositivo, de `wm size` y `wm density`: lo
      que `input tap` entiende son pixeles de la pantalla en vigor (la
      Override si la hay, la Physical si no). Normalmente el PNG de
      screencap mide exactamente eso y las coordenadas medidas sobre la
      imagen valen tal cual; si no coinciden (un dispositivo que captura
      a otra escala), se da el factor y la nota lo dice, en vez de dejar
      que el agente pulse donde no es. Girado (WxH frente a HxW) no es
      escala: screencap e input miran la misma orientacion. Se mide ANTES
      del recorte (1.33): una region con frame llega en pixeles de la
      pantalla y el recorte es del PNG. }
    var Fisica := ValorWm(Output, 'Physical size');
    var Forzada := ValorWm(Output, 'Override size');
    var Densidad := ValorWm(Output, 'Override density');
    if Densidad = '' then
      Densidad := ValorWm(Output, 'Physical density');
    var ImgW, ImgH, DW, DH: Integer;
    // el tamano de la captura ENTERA, antes de recortar: con ella se compara la escala
    var HayImagen := TamanoPngBytes(Imagen, ImgW, ImgH);
    // del PNG a la pantalla en vigor: lo lleva el frame, el agente no multiplica
    var TSX: Double := 1.0;
    var TSY: Double := 1.0;
    var ConEscala := False;
    var EnVigor := Forzada;
    if EnVigor = '' then
      EnVigor := Fisica;
    if (Fisica <> '') and HayImagen and PartirTamano(EnVigor, DW, DH) then
    begin
      { misma orientacion que la imagen antes de comparar }
      if (ImgW > ImgH) <> (DW > DH) then
      begin
        var T := DW; DW := DH; DH := T;
      end;
      if (ImgW <> DW) or (ImgH <> DH) then
      begin
        ConEscala := True;
        TSX := DW / ImgW;
        TSY := DH / ImgH;
      end;
    end;
    // la region con frame, de la pantalla al PNG: la escala que el agente ya no conoce
    if RegionConFrame then
    begin
      var X1 := Round((RX + RW) / TSX);
      var Y1 := Round((RY + RH) / TSY);
      RX := Round(RX / TSX);
      RY := Round(RY / TSY);
      RW := Max(1, X1 - RX);
      RH := Max(1, Y1 - RY);
    end;
    // el recorte, en memoria, por EL recortador de la familia (RecortaPngBytes, el de
    // delphi_desktop), que lo ajusta al lienzo y dice el tamano de la entera
    if ConRecorte then
    begin
      var Recorte: TArray<Byte>;
      var Fallo := '';
      try
        Fallo := RecortaPngBytes(Imagen, RX, RY, RW, RH, AnchoOrig, AltoOrig, Recorte);
      except
        on E: Exception do
          Fallo := E.Message;
      end;
      if Fallo <> '' then
        Exit(MsgFmt(SR_ADB_RECORTE_FMT, [Fallo]));
      Imagen := Recorte;
    end;
    // y a su sitio, una vez, ya como se entrega: la casa de las capturas o el out= del
    // agente, con la puerta en el momento de escribir, la copia sellada de lo que habia y
    // el cerrojo (ColocaContenido)
    var Lugar := ltJaula;
    if EnLaCasa then
      Lugar := ltEntregables;
    try
      ColocaContenido(Destino, Imagen, Lugar);
    except
      on E: Exception do
        Exit(MsgExcepcion(E.ClassName, E.Message));
    end;
    Return := TJSONObject.Create;
    try
      // ('screenshot' y su tamano los pone DeliverCapture, para toda tool
      // que capture: aqui era 'size' y en las otras 'screenshotBytes'; A20)
      // la pantalla y su escala, medidas ANTES del recorte (arriba): aqui solo se dicen
      if HayImagen then
        Return.AddPair('image', TamanoEnTexto(ImgW, ImgH));
      var Nota := MsgText(SN_ADB_SCREENSHOT);
      if Fisica <> '' then
      begin
        var Pantalla := TJSONObject.Create;
        Return.AddPair('display', Pantalla);
        Pantalla.AddPair('physical', Fisica);
        if Forzada <> '' then
          Pantalla.AddPair('override', Forzada);
        if Densidad <> '' then
          Pantalla.AddPair('density', TJSONNumber.Create(StrToIntDef(Densidad, 0)));
        if ConEscala then
        begin
          var Escala := TJSONObject.Create;
          Return.AddPair('tapScale', Escala);
          Escala.AddPair('x', TJSONNumber.Create(TSX));
          Escala.AddPair('y', TJSONNumber.Create(TSY));
          Nota := MsgFmt(SN_ADB_TAP_SCALE_FMT, [ImgW, ImgH, DW, DH,
            FormatFloat('0.###', TSX, TFormatSettings.Invariant),
            FormatFloat('0.###', TSY, TFormatSettings.Invariant)]);
        end;
      end;
      Return.AddPair('note', Nota);
      // UN SOLO PASO: la misma entrega que delphi_desktop (Lsp.InlineImages).
      // Antes una captura de Android se quedaba en la carpeta temporal para
      // siempre y no traia enlace de descarga.
      // con region=, el origen del recorte, como delphi_desktop: el frame lo lleva en
      // pixeles de la pantalla (los de input tap), y el agente no suma nada
      var OX := 0;
      var OY := 0;
      if ConRecorte then
      begin
        OX := Round(RX * TSX);
        OY := Round(RY * TSY);
        AnotaRecorte(Return, RX, RY, RW, RH, AnchoOrig, AltoOrig); // EL de la familia (Lsp.InlineImages)
      end;
      DeliverCapture('delphi_adb', Destino, Params.Inline_, Params.MaxWidth, OX, OY,
        TSX, TSY, Return);
      Result := Return.ToJSON;
    finally
      Return.Free;
    end;
  end
  else if Cmd = 'tap' then
  begin
    if (Params.X.Trim = '') or (Params.Y.Trim = '') then
      Exit(MsgText(SR_ADB_NEED_XY));
    // coordinates vetted digits-only at the gate; with frame, measured on
    // that image and converted here to DISPLAY pixels (Lsp.InlineImages)
    var PX, PY: Integer;
    var FP := FramePoint(Params.Frame, Params.X, Params.Y, PX, PY);
    if FP <> '' then
      Exit(FP);
    Output := RunAdb(Adb, DevArg + 'shell input tap ' + IntToStr(PX) + ' ' +
      IntToStr(PY), 15000, ExitCode);
    Result := ResultadoAdb(Output, ExitCode, MsgFmt(SK_ADB_TAP_EN_FMT, [PX, PY, Output.Trim]).Trim);
  end
  else if MatchStr(Cmd, ['double-tap', 'drag']) then
  begin
    // los gestos de delphi_desktop, en Android (informes de Fable, 27-nov-2026: dos tap
    // en dos llamadas no hacian un doble toque, y no habia arrastre). Medidos en una
    // Tab S6 Lite con una app FMX: dos input tap en UNA orden llegan a 87 ms y FMX da
    // dblclick; input swipe con su duracion da pulsar, moverse (16 veces en 300 ms) y soltar
    if (Params.X.Trim = '') or (Params.Y.Trim = '') then
      Exit(MsgFmt(SR_ADB_GESTO_NEED_XY_FMT, [Cmd]));
    var PX, PY: Integer;
    var FP := FramePoint(Params.Frame, Params.X, Params.Y, PX, PY);
    if FP <> '' then
      Exit(FP);
    var Orden: string;
    var Camino: TArray<TPoint> := [];
    var Espera := 0;
    var Plazo := 15000;
    if Cmd = 'double-tap' then
      Orden := Format('input tap %d %d; input tap %d %d', [PX, PY, PX, PY])
    else
    begin
      if (Params.ToX.Trim = '') or (Params.ToY.Trim = '') then
        Exit(MsgText(SR_ADB_DRAG_NEED_TO));
      FP := CaminoDelArrastre(Params.Frame, Params.Via, Params.ToX, Params.ToY, Params.HoldMs, Camino, Espera);
      if FP <> '' then
        Exit(FP);
      if (Espera = 0) and (Length(Camino) = 1) then
        Orden := Format('input swipe %d %d %d %d %s', [PX, PY, Camino[0].X, Camino[0].Y, ADB_ARRASTRE_MS])
      else
        Orden := OrdenDeArrastre(PX, PY, Camino, Espera, Plazo);
    end;
    // la orden del dispositivo, UN argumento de adb (EnComillas: el CRT de Windows la
    // vuelve a trocear entera); son numeros del servidor
    Output := RunAdb(Adb, DevArg + 'shell ' + EnComillas(Orden), Plazo, ExitCode);
    if Cmd = 'double-tap' then
      Result := ResultadoAdb(Output, ExitCode, MsgFmt(SK_ADB_DOBLE_TOQUE_FMT, [PX, PY, Output.Trim]).Trim)
    else if Output.Contains('Unknown command') then
      Result := MsgText(SR_ADB_SIN_MOTIONEVENT) // solo lo dice motionevent: swipe esta desde siempre
    else
    begin
      var Como := '';
      if Espera > 0 then
        Como := MsgFmt(SF_ADB_ARRASTRE_QUIETO_FMT, [Espera]);
      if Length(Camino) > 1 then
      begin
        var Pasos: TArray<string> := [];
        for var I := 0 to High(Camino) - 1 do
          Pasos := Pasos + [Format('(%d,%d)', [Camino[I].X, Camino[I].Y])];
        Como := Como + MsgFmt(SF_ADB_ARRASTRE_PASANDO_FMT, [string.Join(' ', Pasos)]);
      end;
      var Suelta := Camino[High(Camino)];
      Result := ResultadoAdb(Output, ExitCode, MsgFmt(SK_ADB_ARRASTRE_FMT, [PX, PY, Suelta.X, Suelta.Y,
        Como, Output.Trim]).Trim);
    end;
  end
  else if Cmd = 'type' then
  begin
    // escribir: input text, con el texto entre comillas de sh (EnComillasDeSh: medido,
    // llega tal cual, metacaracteres incluidos) y los saltos y el tabulador como teclas;
    // la puerta ya nego lo que no es ASCII imprimible (ADB-039). Con x,y pulsa antes,
    // en la misma orden (como delphi_desktop type)
    if Params.Text = '' then
      Exit(MsgText(SR_ADB_NEED_TEXT));
    var Orden := '';
    var PX, PY: Integer;
    var Pulsa := (Params.X.Trim <> '') or (Params.Y.Trim <> '');
    if Pulsa then
    begin
      if (Params.X.Trim = '') or (Params.Y.Trim = '') then
        Exit(MsgFmt(SR_ADB_GESTO_NEED_XY_FMT, [Cmd]));
      var FP := FramePoint(Params.Frame, Params.X, Params.Y, PX, PY);
      if FP <> '' then
        Exit(FP);
      Orden := Format('input tap %d %d; ', [PX, PY]);
    end;
    Orden := Orden + OrdenDeTexto(Params.Text);
    Output := RunAdb(Adb, DevArg + 'shell ' + EnComillas(Orden), 15000 + 60 * Length(Params.Text), ExitCode);
    if Pulsa then
      Result := ResultadoAdb(Output, ExitCode, MsgFmt(SK_ADB_ESCRITO_EN_FMT,
        [MsgCuenta(SF_CUENTA_CARACTERES, Length(Params.Text)), PX, PY, Output.Trim]).Trim)
    else
      Result := ResultadoAdb(Output, ExitCode, MsgFmt(SK_ADB_ESCRITO_FMT,
        [MsgCuenta(SF_CUENTA_CARACTERES, Length(Params.Text)), Output.Trim]).Trim);
  end
  else if Cmd = 'key' then
  begin
    var Nombres := TECLAS_DE_ADB.Split([SEPARADOR_DE_TECLAS_DE_ADB]);
    N := IndexText(Params.Key.Trim, Nombres);
    // (un nombre del texto sin su KEYCODE no se pulsa: se niega como uno que no esta)
    if (N < 0) or (N > High(KEY_CODES)) then
      Exit(MsgFmt(SR_ADB_KEY_FMT, [Params.Key.Trim]));
    Output := RunAdb(Adb, DevArg + 'shell input keyevent ' + KEY_CODES[N],
      15000, ExitCode);
    Result := ResultadoAdb(Output, ExitCode, MsgFmt(SK_ADB_KEY_ENVIADA_FMT, [Nombres[N], Output.Trim]).Trim);
  end
  else
    Result := MsgText(SR_ADB_CMD);
end;

initialization
  TMCPRegistry.RegisterTool('delphi_adb',
    function: IMCPTool begin Result := TDelphiAdbTool.Create; end);

end.
