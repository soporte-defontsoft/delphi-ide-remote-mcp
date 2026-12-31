unit Mcp.Tools.Desktop;

{ delphi_desktop: el escritorio de la maquina de un perfil PAServer -Linux o
  Windows, incluida ESTA misma si su PAServer corre en la sesion del usuario-,
  como delphi_adb da el de un Android. Ver la pantalla y actuar sobre ella.
  Hasta 1.0.15 se llamaba delphi_adb_linux y habia otra tool, delphi_desktop,
  que corria el nodo en LOCAL con un interruptor propio (AllowDesktopControl):
  dos caminos y dos modelos de permiso para lo mismo. Decision de David
  (21-sep-2026): un solo camino, por PAServer y perfil. El nombre viejo quedo
  dos releases como ALIAS en desuso y se retiro (22-sep-2026).

  La forma es la de adb, de arriba abajo: el agente habla con ESTE servidor,
  este habla con el nodo que vive en la maquina de destino, y el nodo habla
  con el escritorio. El nodo es un programa Delphi que este mismo servidor
  compila y despliega (delphi_build target=Deploy); en el Linux no se instala
  NADA mas - se apoya solo en las librerias que el escritorio ya trae.

  EL FLUJO, que es todo el truco (medido el 18-sep, y la simplificacion que
  lo hizo posible fue de David): se captura el ESCRITORIO ENTERO, se mira la
  imagen, se mide el pixel que interesa y se pulsa ahi. Sin geometrias de
  ventana, sin identificadores, sin tres espacios de coordenadas peleandose:
  el agente actua sobre LO QUE VE, y la conversion de escala la hace el nodo
  por dentro. Cuando una ventana tapa a otra, command=overview las ensena
  todas en miniatura y vuelve a ser un clic sobre algo visible.

  El target se nombra SIEMPRE por su perfil PAServer: el escritorio es el de
  ESA maquina, nunca el del agente ni el de este servidor. }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts,
  Lsp.Attributes;  // [RutaDelServidor]: que parametro es una ruta NUESTRA

type
  TDesktopLinuxParams = class
  private
    FCommand: string;
    FProfile: string;
    FProject: string;
    FX: string;
    FY: string;
    FToX: string;
    FToY: string;
    FHoldMs: string;
    FVia: string;
    FClicks: string;
    FCode: string;
    FModifiers: string;
    FText: string;
    FOut: string;
    FRegion: string;
    FWindow: string;
    FInline: Boolean;
    FMaxWidth: Integer;
    FFrame: string;
  public
    // inline: Boolean, true si no llega (el de delphi_designer)
    constructor Create;
    [SchemaDescription(SP_ADBLINUX_COMMAND)]
    property Command: string read FCommand write FCommand;
    [SchemaDescription(SP_ADBLINUX_PROFILE)]
    [Required]
    property Profile: string read FProfile write FProfile;
    // Ruta de un .dproj de ESTE servidor cuando se da (PathDenied la
    // comprueba 139 lineas mas abajo, como en cualquier tool); vacio = el
    // nodo incluido junto al exe. Aqui ponia "es un NOMBRE, no una ruta",
    // que era FALSO - y ademas contaba "dos excepciones" enumerando tres.
    // La clasificacion falsa que la puerta central habria heredado
    // (auditoria 2026-09-21).
    [SchemaDescription(SP_ADBLINUX_PROJECT)]
    [RutaDelServidor]
    property Project: string read FProject write FProject;
    // numeros por contrato, publicados como number (C3 de cierre-final-1-29-1)
    [SchemaDescription(SP_ADBLINUX_X)]
    [NumeroComoTexto]
    property X: string read FX write FX;
    [SchemaDescription(SP_ADBLINUX_Y)]
    [NumeroComoTexto]
    property Y: string read FY write FY;
    [SchemaDescription(SP_DESKTOP_TOX)]
    [NumeroComoTexto]
    property ToX: string read FToX write FToX;
    [SchemaDescription(SP_DESKTOP_TOY)]
    [NumeroComoTexto]
    property ToY: string read FToY write FToY;
    [SchemaDescription(SP_DESKTOP_HOLDMS)]
    [NumeroComoTexto]
    property HoldMs: string read FHoldMs write FHoldMs;
    [SchemaDescription(SP_ARRASTRE_VIA)]
    property Via: string read FVia write FVia;
    [SchemaDescription(SP_DESKTOP_CLICKS)]
    [NumeroComoTexto(CON_SIGNO)] // hacia los dos lados: sin minimum 0
    property Clicks: string read FClicks write FClicks;
    [SchemaDescription(SP_ADBLINUX_CODE)]
    property Code: string read FCode write FCode;
    [SchemaDescription(SP_ADBLINUX_MODIFIERS)]
    property Modifiers: string read FModifiers write FModifiers;
    [SchemaDescription(SP_ADBLINUX_TEXT)]
    property Text: string read FText write FText;
    // Donde se guarda en LOCAL la captura del destino (la de screenshot y la de cada gesto, overview
    // y raise): una carpeta, o un fichero con la extension real de la captura, por EL resolutor de
    // las dos tools (Lsp.Capturas.CaptureTargetYTrabajo). Ruta NUESTRA, aunque la imagen venga de
    // otra maquina.
    [SchemaDescription(SP_ADBLINUX_OUT)]
    [RutaDelServidor]
    property Out_: string read FOut write FOut;
    [SchemaDescription(SP_ADBLINUX_REGION)]
    property Region: string read FRegion write FRegion;
    [SchemaDescription(SP_ADBLINUX_WINDOW)]
    property Window: string read FWindow write FWindow;
    [SchemaDescription(SP_ADBLINUX_INLINE)]
    property Inline_: Boolean read FInline write FInline;
    [SchemaDescription(SP_DESKTOP_MAXWIDTH)]
    property MaxWidth: Integer read FMaxWidth write FMaxWidth;
    [SchemaDescription(SP_DESKTOP_FRAME)]
    property Frame: string read FFrame write FFrame;
  end;

  TDesktopLinuxTool = class(TMCPToolBase<TDesktopLinuxParams>)
  protected
    function ExecuteWithParams(const Params: TDesktopLinuxParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.JSON,
  System.SyncObjs,
  System.Generics.Collections,
  System.IOUtils,
  System.StrUtils,
  MCPServer.Registration,
  Lsp.Guard,
  Lsp.Imagen,
  Mcp.Tools.PAServer,
  Lsp.InlineImages, // DeliverCapture: como se entrega una captura, la misma en toda tool
  Lsp.Puertas,      // ColocaProducto / ColocaContenido: la captura bajada o su recorte, sobre el out=
  Lsp.RemoteRun,
  Lsp.Dproj,     // DprojDe: un .dpr vale por su .dproj, como en delphi_build
  Lsp.Discovery, // PerfilConSuNombre: el perfil con el nombre del IDE
  Lsp.Pascal,    // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.Casa,
  Lsp.TextoDelNodo,
  Lsp.Lineas,
  Lsp.PuertaDeLaLlamada, // ComandoQueLee: que comandos solo miran, la tabla de la puerta
  Lsp.Png,       // TamanoPngBytes: el escritorio entero de una captura (D17)
  Lsp.Settings,  // CurrentWorkspaceName: de quien es lo que el servidor recuerda (D17)
  System.Math,   // Min/Max: el recuadro del hover (D20)
  Lsp.Capturas,
  Lsp.Cerrojos,
  System.Types;

const
  // lo que puede tardar el nodo en una llamada (el plazo de su remote-run, y lo que dice DESK-029)
  PLAZO_DEL_NODO_MS = 60000;
  // la superficie de la que no pasa una captura sin maxwidth (AnchoQueCabe): a un modelo le
  // cuesta por pixeles, y una ventana casi cuadrada a 1280 de ancho eran 1.450 tokens de los
  // de Claude contra 915 de la pantalla ancha entera. Con esta, 1.050, y la letra se lee
  // (medido con dos modelos el 28-dic-2026)
  PIXELES_DE_UNA_CAPTURA = 1024 * 768;

{ type: el plazo del nodo para un texto de ACaracteres - el de siempre mas lo
  que tarda el nodo de Linux en teclearlo en el peor caso (cada caracter por
  tecla muerta, dos pulsaciones: NODO_MS_POR_TECLA, NodeProtocolo.inc) -, y el
  texto mas largo cuyo plazo cabe en el tope de remote-run, que lo acotaria
  (F4 de la 1.30.1). }
function PlazoDeType(ACaracteres: Integer): Integer;
begin
  Result := PLAZO_DEL_NODO_MS + ACaracteres * 2 * NODO_MS_POR_TECLA;
end;

function TextoMaximoDeType: Integer;
begin
  Result := (StrToInt(TOPE_REMOTE_RUN) - PLAZO_DEL_NODO_MS) div (2 * NODO_MS_POR_TECLA);
end;

// (ParseRegion, el lector de "x,y,w,h", vive en Lsp.InlineImages desde la 1.30:
// delphi_adb screenshot tambien lo lee, informes de Fable)


// (el tamano de un escritorio como lo recuerda el servidor, 'WxH', y su lector:
// TamanoEnTexto / LeeTamanoEnTexto, en Lsp.InlineImages desde la 1.33, J6)

{ EL escritorio de un perfil cambio de tamano (D17 de la 1.29.3): el de esta captura,
  AW x AH, contra el de la ultima que ESTE workspace vio por APerfil, que el
  servidor recuerda en su casa (FicheroDeEscritorioVisto). Lo apunta, y devuelve la
  nota si cambio; '' la primera vez, si es el mismo o si no se pudo leer (0: sin
  tamano no se dice nada). Caso de campo, 17-nov: de
  1920x1080 a 3440x1440 por un escritorio remoto, y un agente siguio con las
  posiciones de antes y tardo veinte minutos en abrir un panel. }
{ El tamano del escritorio que ESTE workspace vio por APerfil en su ultima captura,
  si el servidor lo recuerda (FicheroDeEscritorioVisto); False si no hay o no se lee }
function TamanoRecordado(const APerfil: string; out AW, AH: Integer): Boolean;
var
  Fichero: string;
begin
  Result := False;
  AW := 0;
  AH := 0;
  Fichero := FicheroDeEscritorioVisto(CurrentWorkspaceName, APerfil);
  try
    Result := TFile.Exists(Fichero) and LeeTamanoEnTexto(LeeTexto(Fichero, [ltCasa]), AW, AH);
  except
    Result := False; // un recuerdo que no se lee es como no tenerlo
  end;
end;

{ La negativa ANTES de pulsar (D17 de la 1.29.3, b): el frame del gesto lleva el
  escritorio en que se midio (FrameOf, su '/<W>x<H>') y no es el de la ultima
  captura que este workspace hizo por APerfil. Solo cuando se SABE: un frame sin
  escritorio (de antes, de adb) o sin nada recordado, se pulsa como siempre ('') }
function FrameDeOtroEscritorio(const APerfil, AFrame: string): string;
var
  FW, FH, RW, RH: Integer;
begin
  Result := '';
  if EscritorioDelFrame(AFrame, FW, FH) and TamanoRecordado(APerfil, RW, RH) and
     ((FW <> RW) or (FH <> RH)) then
    Result := MsgFmt(SR_DESKTOP_FRAME_OTRO_ESCRITORIO_FMT, [FW, FH, RW, RH]);
end;

{ Lo que mide la imagen ACaptura, 0 x 0 si no se lee: solo su cabecera, la imagen
  entera la leen despues el recorte y la entrega }
procedure TamanoDeLaImagen(const ACaptura: string; out AW, AH: Integer);
var
  TamanoFichero: Int64;
begin
  try
    if TamanoPngBytes(LeeTrozoDeBytes(ACaptura, LUGARES_DE_UNA_CAPTURA, 0, BYTES_DE_CABECERA_PNG,
       TamanoFichero), AW, AH) then
      Exit;
  except
    // sin tamano no se dice nada
  end;
  AW := 0;
  AH := 0;
end;

{ El escritorio de esta captura: lo que dijo el nodo si la mando reducida (NODO_TAMANO),
  y si no, lo que mide la imagen (AImgW x AImgH) }
procedure TamanoDelEscritorio(const ASalida: string; AImgW, AImgH: Integer; out AW, AH: Integer);
var
  V: string;
begin
  AW := AImgW;
  AH := AImgH;
  for var L in LineasDelTexto(ASalida) do
    if LineaDelNodo(L, NODO_TAMANO, V) and LeeLineaDeTamano(V, AW, AH) then
      Exit;
  AW := AImgW;
  AH := AImgH;
end;

{ El trozo del escritorio que trajo el nodo, ya recortado por el (NODO_TROZO; Q2 de la
  1.40). False: la imagen es el escritorio entero }
function TrozoDelNodo(const ASalida: string; out AX, AY, AW, AH: Integer): Boolean;
var
  V: string;
begin
  Result := False;
  for var L in LineasDelTexto(ASalida) do
    if LineaDelNodo(L, NODO_TROZO, V) and LeeTrozo(V, AX, AY, AW, AH) then
      Exit(True);
end;

function NotaDeTamanoDelEscritorio(const APerfil: string; AW, AH: Integer): string;
var
  Fichero, Ahora: string;
  W0, H0: Integer;
begin
  Result := '';
  if (AW <= 0) or (AH <= 0) then
    Exit; // sin tamano no se dice nada
  var HabiaAntes := TamanoRecordado(APerfil, W0, H0);
  if HabiaAntes and (W0 = AW) and (H0 = AH) then
    Exit;
  Ahora := TamanoEnTexto(AW, AH);
  Fichero := FicheroDeEscritorioVisto(CurrentWorkspaceName, APerfil);
  try
    CrearCarpeta(TPath.GetDirectoryName(Fichero));
    EscribeEnCasaDelServidor(Fichero, Ahora);
  except
    // no poder recordarlo no tumba la captura
  end;
  if HabiaAntes then
    Result := MsgFmt(SN_DESKTOP_CAMBIO_DE_TAMANO_FMT, [W0, H0, AW, AH]);
end;

{ Las lineas "VENTANA x y w h titulo" que el nodo Windows escribe con
  command=overview, como JSON, y de paso la primera que casa con AWindow. }
function VentanasDeLaSalida(const ASalida, AWindow: string;
  out X, Y, W, H: Integer; out AHay: Boolean): TJSONArray;
var
  L: string;
  O: TJSONObject;
  Titulo, V: string;
  VX, VY, VW, VH: Integer;
  Lineas: TArray<string>;
  Desde, I: Integer;
begin
  Result := TJSONArray.Create;
  AHay := False;
  // La lista de la ULTIMA captura: el nodo imprime una detras de cada
  // CAPTURA= (24-sep), y la que describe la imagen devuelta es la ultima
  Lineas := LineasDelTexto(ASalida);
  Desde := 0;
  for I := 0 to High(Lineas) do
    if EsCabeceraDeVentanas(Lineas[I]) then
      Desde := I;
  for I := Desde to High(Lineas) do
  begin
    L := Lineas[I];
    // "WINDOW x y w h <titulo con espacios>", por EL lector de esa linea, la
    // inversa de su compositor (Lsp.TextoDelNodo; aqui se troceaba a mano: E7
    // del revisor de la 1.28)
    if not LineaDelNodo(L, NODO_VENTANA, V) or not LeeLineaDeVentana(V, VX, VY, VW, VH, Titulo) then
      Continue;
    O := TJSONObject.Create;
    Result.AddElement(O);
    O.AddPair('title', Titulo);
    O.AddPair('x', TJSONNumber.Create(VX));
    O.AddPair('y', TJSONNumber.Create(VY));
    O.AddPair('w', TJSONNumber.Create(VW));
    O.AddPair('h', TJSONNumber.Create(VH));
    // EL juez del titulo, el mismo que usa el nodo para raise (Lsp.TextoDelNodo)
    if (not AHay) and TituloCasa(Titulo, AWindow) then
    begin
      AHay := True;
      X := VX;
      Y := VY;
      W := VW;
      H := VH;
    end;
  end;
end;

{ Lo que un gesto cambio en la pantalla, como DATO (W23 de la 1.35: de 2.936 toques
  el 3 % repetidos, y un drag costo 11 minutos sin saber si habia hecho algo): la
  linea CHANGED= que el nodo escribe comparando la captura de antes con la de
  despues, por EL lector de esa linea (Lsp.TextoDelNodo). screenChanged y, si
  cambio, cuantos pixeles y su rectangulo en pixeles del escritorio, 'x,y,w,h',
  lo que lee region=. Sin la linea (una captura sin gesto, un nodo de antes, una
  que no se comparo) no se dice nada: no se midio. }
procedure DiceLoQueCambio(const ASalida: string; AReturn: TJSONObject);
var
  V: string;
  N, Pixeles: Int64;
  X, Y, W, H, CX, CY, CW, CH: Integer;
  Hay: Boolean;
begin
  Hay := False;
  Pixeles := 0;
  CX := 0; CY := 0; CW := 0; CH := 0;
  // la ultima, la del gesto
  for var L in LineasDelTexto(ASalida) do
    if LineaDelNodo(L, NODO_CAMBIO, V) and LeeLineaDeCambio(V, N, X, Y, W, H) then
    begin
      Hay := True;
      Pixeles := N;
      CX := X; CY := Y; CW := W; CH := H;
    end;
  if not Hay then
    Exit;
  AReturn.AddPair('screenChanged', TJSONBool.Create(Pixeles > 0));
  if Pixeles = 0 then
    Exit;
  AReturn.AddPair('changedPixels', TJSONNumber.Create(Pixeles));
  // por EL nombrador de una region, la inversa de ParseRegion: lo que lee region= (Lsp.InlineImages)
  AReturn.AddPair('changedBox', RegionComoTexto(CX, CY, CW, CH));
end;

{ El recorte de un hover (D20 de la 1.29.3), en pixeles de la captura: un
  recuadro fijo alrededor del puntero, con mas sitio abajo y a la derecha, que
  es donde sale un tooltip, y ENTERA cada ventana de "windows" que lo toca y
  cabe en el (el tooltip de FMX en Linux es una ventana propia, 165x59 junto al
  puntero: medido en el Fedora el 17-nov). Regla de la casa, sin juez: que
  ventana es un tooltip no lo dice nadie. RecortaPngBytes lo ajusta al lienzo. }
procedure RecuadroDelPuntero(APX, APY: Integer; AVentanas: TJSONArray; out AX, AY, AW, AH: Integer);
const
  IZQUIERDA = 160;
  ARRIBA = 80;
  ANCHO = 640;
  ALTO = 240;
var
  L, T, R, B, VX, VY, VW, VH: Integer;
begin
  L := APX - IZQUIERDA;
  T := APY - ARRIBA;
  R := L + ANCHO;
  B := T + ALTO;
  if AVentanas <> nil then
    for var E in AVentanas do
      if (E is TJSONObject) and TJSONObject(E).TryGetValue<Integer>('x', VX) and
         TJSONObject(E).TryGetValue<Integer>('y', VY) and TJSONObject(E).TryGetValue<Integer>('w', VW) and
         TJSONObject(E).TryGetValue<Integer>('h', VH) and (VW > 0) and (VH > 0) and
         (VW <= ANCHO) and (VH <= ALTO) and (VX < R) and (VX + VW > L) and (VY < B) and (VY + VH > T) then
      begin
        L := Min(L, VX);
        T := Min(T, VY);
        R := Max(R, VX + VW);
        B := Max(B, VY + VH);
      end;
  AX := L;
  AY := T;
  AW := R - L;
  AH := B - T;
end;

constructor TDesktopLinuxParams.Create;
begin
  inherited Create;
  FInline := True;
end;

constructor TDesktopLinuxTool.Create;
begin
  inherited;
  FName := 'delphi_desktop';
  FDescription := SD_ADBLINUX;
end;

var
  { UN gesto por MAQUINA a la vez - no uno por servidor: dos Linux distintos
    pueden ir en paralelo (es justo para lo que existe el parametro profile),
    pero dos agentes sobre EL MISMO target se interleavan las pulsaciones y se
    pisan el captura.png que el nodo escribe en su carpeta de despliegue. Un
    cerrojo por perfil, creado la primera vez que ese perfil se usa: EL cerrojo por
    clave (Lsp.Cerrojos; M4 del revisor del paisaje de la 1.35). }
  GPerfiles: TCerrojosPorClave;

function CerrojoDePerfil(const APerfil: string): TCriticalSection;
begin
  Result := GPerfiles.De(ClaveDePerfilEnMemoria(APerfil));
end;

{ La linea CAPTURA=<ruta> que el nodo escribe al guardar una captura: la
  ULTIMA, salvo que DESPUES diga que no pudo capturar. Un gesto de Linux
  captura antes y despues, y si la de despues fallaba se entregaba la de ANTES
  con ok (F3 de la 1.30.1): sin captura, SinCaptura dice por que. Si el nodo
  dijo que no pudo lo decide EL lector de esa linea (MotivoDelNodo, que sin
  nada que contar da SN_DESKTOP_MOTIVO_NINGUNO): leerla aqui era un segundo
  lector, y test_paisaje lo paro en la regresion. }
function RutaDeCaptura(const ASalida: string): string;
var
  L, V, Despues: string;
begin
  Result := '';
  Despues := '';
  for L in LineasDelTexto(ASalida) do
    if LineaDelNodo(L, NODO_CAPTURA, V) then
    begin
      Result := V;
      Despues := '';
    end
    else
      Despues := Despues + L + sLineBreak;
  if (Result <> '') and (MotivoDelNodo(Despues, '') <> MsgText(SN_DESKTOP_MOTIVO_NINGUNO)) then
    Result := '';
end;

{ El nombre del perfil, apto para un nombre de fichero (lo eligio el operador
  en el IDE: puede traer espacios y acentos), por EL normalizador de lo que se
  nombra y acaba en el disco (Lsp.Casa.Slug): tenia su propia regla (WHEN SEEN
  de F1 de la 1.29). }
function NombreSeguro(const S: string): string;
begin
  Result := Slug(S);
  if Result = '' then
    Result := 'perfil';
end;

{ Una tecla de Windows se nombra (escape, enter, f4) o es una cifra SOLA, que
  el nodo pulsa como su tecla (VK_0..VK_9: Mld.Win.TeclaPorNombre); un NUMERO
  seria un codigo de OTRO sistema y pulsaria otra tecla. La cifra sola se
  negaba aqui y el nodo la sabia pulsar (J19 del revisor de la 1.28).
  AGuionBajo: el nombre XKB de Linux lo lleva (Super_R, KP_Enter, ISO_Level3_Shift). }
function NombreDeTeclaValido(const ACode: string; AGuionBajo: Boolean = False): Boolean;
begin
  // una cifra sola, o un NOMBRE: letras y cifras empezando por letra. Se miraba
  // solo el primer caracter, y '+5', '$1B' o '-1' llegaban al nodo, que los
  // leia como un codigo virtual (StrToIntDef acepta signo, $ y x): '+5' era el
  // boton "atras" del raton (R2 del revisor del paisaje de la 1.29)
  Result := ACode <> '';
  if not Result or ((Length(ACode) = 1) and CharInSet(ACode[Low(ACode)], ['0'..'9'])) then
    Exit;
  Result := CharInSet(ACode[Low(ACode)], ['A'..'Z', 'a'..'z']);
  for var C in ACode do
    if not (CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9']) or (AGuionBajo and (C = '_'))) then
      Exit(False);
end;

{ En Linux una tecla es su codigo evdev, en CIFRAS, o su NOMBRE, que el nodo
  resuelve con el mapa de teclado del escritorio (Mld.Teclado.CodigoDe, DK de la
  1.29.4). Devuelve lo que viaja al nodo, que distingue los dos por el primer
  caracter, o '' si no vale. El codigo se leia con StrToIntDef, que acepta signo,
  $ y x: un '$1B' (el Escape de Windows) pulsaba la evdev 27, la "]". }
function TeclaDeLinux(const ACode: string): string;
begin
  Result := '';
  if ACode = '' then
    Exit;
  if CharInSet(ACode[Low(ACode)], ['0'..'9']) then
  begin
    for var C in ACode do
      if not CharInSet(C, ['0'..'9']) then
        Exit;
    if StrToIntDef(ACode, 0) > 0 then
      Result := IntToStr(StrToIntDef(ACode, 0));
  end
  else if NombreDeTeclaValido(ACode, True) then
    Result := ACode;
end;

{ El gesto que se pide: vacio es screenshot. "windows" se leia como el
  sistema operativo, y desde el 24-sep es el nombre de la LISTA que trae cada
  captura: el gesto paso a llamarse overview (David, 24-sep-2026) y "windows"
  siguio aceptado sin anunciarse. Fuera desde la 1.30.0 (David, 29-nov-2026): un
  agente que pedia la lista abria en Linux la vista de actividades (pulsaba
  Super en el escritorio). Ahora es un comando que no existe (DESK-011). Lo
  leen el gesto y lo que se decide antes del cerrojo. }
function ComandoDeEscritorio(const ACommand: string): string;
begin
  Result := SinMayusculas(ACommand.Trim);
  if Result = '' then
    Result := 'screenshot';
end;


{ El gesto; ExecuteWithParams lo envuelve en el cerrojo de SU maquina. }
function GestoEnElTarget(const Params: TDesktopLinuxParams): string;
var
  Cmd, Salida, Destino, Local, Fallo, Remota, Proj, Nota: string;
  Args: TArray<string>;
  Bajada, Propia, SuNombre: string; // SuNombre: el de sus capturas, que dice de que maquina son
  Res: TJSONObject;
  Return: TJSONObject;
  // RegionConFrame: la region vino medida en la imagen de un frame (1.33); como Apunta,
  // pide que ese frame sea de ESTE escritorio, pero no es un gesto (sin PX,PY)
  // YaRecortada: el trozo lo hizo el nodo, y la imagen que bajo es ese trozo
  // Mismo: el gesto se midio sobre un trozo del escritorio (MX, MY, MW, MH, el de su frame,
  // en una imagen de MImagen de ancho) y se le pide al nodo de vuelta (NODO_OPCION_MISMO)
  // DelFoco: se teclea sin decir sobre que imagen, y lo que vuelve es la ventana del foco
  EsWin, HayVentana, ConRecorte, YaRecortada, Apunta, RegionConFrame, Mismo, DelFoco: Boolean;
  RX, RY, RW, RH, TX, TY, TW, TH, MX, MY, MW, MH, MImagen, AnchoOrig, AltoOrig, PX, PY, QX, QY, Plazo,
    LargoDelType: Integer;
  Recorte: TArray<Byte>;
  Ventanas: TJSONArray;

  { Sin captura: en screenshot/overview la llamada FALLO y va en "error"
    (como "screenshotError" salia ok:true); en un gesto la captura es un
    anadido - el gesto si se hizo - y se queda en screenshotError. Un sitio
    para los tres caminos sin captura (revision 27-sep-2026). }
  procedure SinCaptura(const AMotivo: string);
  begin
    if ((Cmd = 'screenshot') or (Cmd = 'overview')) and (Return.GetValue('error') = nil) then
      Return.AddPair('error', AMotivo)
    else
      Return.AddPair('screenshotError', AMotivo);
  end;

  { El x,y de un gesto en pixeles de la captura: con frame, los de la imagen que
    el agente miro (FramePoint). '' = valen. Estaba en tap, drag y type, y scroll
    era la cuarta copia (D19 de la 1.29.3). Apunta lo recuerda: el frame de OTRO
    escritorio se niega DESPUES de la puerta, una vez (D17, b), y DESK-032 sale
    solo de un gesto que apunto (lo decia una lista de gestos escrita a mano, y
    salia con un type sin x,y; revisor del paisaje de la 1.29.3) }
  function PuntoDelGesto(const AX, AY: string; out APX, APY: Integer): string;
  begin
    Result := FramePoint(Params.Frame, AX, AY, APX, APY);
    if Result = '' then
      Apunta := True;
  end;

  { Si un punto del escritorio cae fuera del recorte que vuelve (RX..RH, ya ajustados al
    lienzo por RecortaPngBytes). UN juez para el hover y para los gestos con region= (1.29.4):
    el hover lo tenia escrito a mano y los demas gestos no lo miraban }
  function FueraDelRecorte(AX, AY: Integer): Boolean;
  begin
    Result := ConRecorte and ((AX < RX) or (AY < RY) or (AX >= RX + RW) or (AY >= RY + RH));
  end;
begin
  Cmd := ComandoDeEscritorio(Params.Command);
  if not MatchStr(Cmd, ['screenshot', 'tap', 'double-tap', 'drag', 'scroll', 'hover', 'type', 'key', 'raise', 'overview', 'status']) then
    Exit(MsgText(SR_ADBLINUX_CMD));

  { "out" es una ruta LOCAL que elige QUIEN LLAMA -donde baja la captura del
    destino- y no pasaba por la jaula: el servidor creaba la carpeta y
    escribia el PNG donde le dijeran. Se comprueba lo PROPIO antes que lo
    remoto: es un argumento del que llama y no depende de ningun perfil, asi
    que falla rapido y no hace falta un destino vivo para verlo fallar.
    Justo debajo se comprueba "project" con esta misma llamada desde siempre:
    era uno de dos. Su gemela de Windows tenia el mismo hueco (2026-09-21), y
    delphi_adb -misma idea, mismo nombre de parametro- si lo comprobaba.
    Era la jaula a secas (PathDenied): un out= en la papelera la pasaba, el
    gesto iba al destino y la negativa llegaba despues. Ahora la pregunta de
    CaptureTarget, la de todo destino del agente (V6 de la 1.23). }
  if Params.Out_.Trim <> '' then
  begin
    Result := WriteTargetDenied(Params.Out_.Trim);
    if Result <> '' then
      Exit;
  end;
  // (por stdio, inline=false sin out= no tendria por donde salir: screenshot
  // y overview se niegan en ExecuteWithParams, ANTES del cerrojo - 2ai y 2ai-B
  // e de la 1.18.2; la de un gesto no se baja: abajo)

  { La region/window y los argumentos del gesto son PROPIOS de la llamada (sin
    red ni disco): se validan ANTES de la puerta, para que un error de la
    peticion se diga sin un destino vivo. Lo que necesita el perfil -"key", que
    habla el idioma del destino- va DESPUES de la puerta. }
  ConRecorte := False;
  Apunta := False;
  RegionConFrame := False;
  RX := 0; RY := 0; RW := 0; RH := 0;
  Plazo := PLAZO_DEL_NODO_MS; // type lo alarga por su texto, en Linux
  LargoDelType := 0;
  if (Params.Region.Trim <> '') and (Params.Window.Trim <> '') then
    Exit(MsgText(SR_ADBLINUX_REGION_OR_WINDOW));
  // screenshot no lleva x,y: su frame va con region, o no convierte nada (D8). El de key y
  // el de un type sin x,y dicen que miraba el agente, y es lo que se le devuelve (Mismo):
  // solo tiene que ser un frame
  if Cmd = 'screenshot' then
  begin
    var SinRegion := FrameSinRegion(Params.Frame, Params.Region);
    if SinRegion <> '' then
      Exit(SinRegion);
  end
  else if MatchStr(Cmd, ['key', 'type']) and (Params.Frame.Trim <> '') then
  begin
    var MalFrame := FramePoint(Params.Frame, '0', '0', PX, PY);
    if MalFrame <> '' then
      Exit(MalFrame);
  end;
  if Params.Region.Trim <> '' then
  begin
    // region tambien en los gestos (1.29.4): recorta la captura que VUELVE, y el gesto
    // va donde dicen x,y; no la llevan las dos ordenes cuya respuesta no es una captura
    // del escritorio que recortar (overview es la vista de actividades). window es de
    // screenshot, que recorta, y de raise, que la sube (abajo)
    if MatchStr(Cmd, ['overview', 'status']) then
      Exit(MsgText(SR_ADBLINUX_CROP_ONLY_SHOT));
    if not ParseRegion(Params.Region.Trim, RX, RY, RW, RH) then
      Exit(MsgText(SR_ADBLINUX_REGION_BAD));
    // con frame, la region es de la imagen que el agente miro, como x,y: el servidor la
    // lleva al escritorio (FrameRegion, EL conversor de la familia; David, 9-dic-2026)
    if Params.Frame.Trim <> '' then
    begin
      var FR := FrameRegion(Params.Frame, RX, RY, RW, RH);
      if FR <> '' then
        Exit(FR);
      RegionConFrame := True;
    end;
    ConRecorte := True;
  end;
  if Params.Window.Trim <> '' then
  begin
    if not MatchStr(Cmd, ['screenshot', 'raise']) then
      Exit(MsgText(SR_ADBLINUX_CROP_ONLY_SHOT));
  end;

  { Los argumentos del nodo van como argv, uno a uno: no hay shell en medio
    (hasta el 2026-09-22 el texto viajaba por un /bin/sh y un "hola; lo que
    sea" ejecutaba la segunda mitad; el lanzador lo entrega tal cual). }
  Args := [NODE_KEY];
  // double-tap: el doble clic del escritorio, en el nodo (dos tap seguidos no lo son:
  // cada uno es una ejecucion del nodo, de 1 a 2 s; C1 de la 1.29.1)
  // hover (D20 de la 1.29.3): el puntero alli SIN pulsar; su respuesta, un recorte (abajo)
  if MatchStr(Cmd, ['tap', 'double-tap', 'hover']) then
  begin
    if (Params.X.Trim = '') or (Params.Y.Trim = '') then
      Exit(MsgFmt(SR_DESKTOP_NEEDXY_FMT, [Cmd]));
    if Cmd = 'double-tap' then
      Args := Args + [NODO_ORDEN_DOBLE]
    else if Cmd = 'hover' then
      Args := Args + [NODO_ORDEN_PASA];
    // Con frame, x,y son de la imagen que el agente miro y el servidor los
    // pasa a pixeles de captura (Lsp.InlineImages.FramePoint).
    var FP := PuntoDelGesto(Params.X, Params.Y, PX, PY);
    if FP <> '' then
      Exit(FP);
    Args := Args + [IntToStr(PX), IntToStr(PY)];
  end
  else if Cmd = 'drag' then
  begin
    if (Params.X.Trim = '') or (Params.Y.Trim = '') or (Params.ToX.Trim = '') or (Params.ToY.Trim = '') then
      Exit(MsgText(SR_DESKTOP_DRAG_NEEDXY));
    // los dos puntos, de la MISMA imagen: un frame convierte los dos (QX,QY son de la
    // funcion: el juez del recorte mira tambien donde se suelta)
    var FD := PuntoDelGesto(Params.X, Params.Y, PX, PY);
    if FD = '' then
      FD := PuntoDelGesto(Params.ToX, Params.ToY, QX, QY);
    var Camino: TArray<TPoint> := [];
    var Espera := 0;
    if FD = '' then
      FD := CaminoDelArrastre(Params.Frame, Params.Via, Params.ToX, Params.ToY, Params.HoldMs, Camino, Espera);
    if FD <> '' then
      Exit(FD);
    Args := Args + [NODO_ORDEN_ARRASTRA, IntToStr(PX), IntToStr(PY), IntToStr(QX), IntToStr(QY)];
    // lo quieto tras pulsar y los puntos por los que pasa, detras y solo si los hay: sin
    // ellos la orden es la de siempre (NodeProtocolo.inc)
    if (Espera > 0) or (Length(Camino) > 1) then
      Args := Args + [IntToStr(Espera)];
    for var I := 0 to High(Camino) - 1 do
      Args := Args + [IntToStr(Camino[I].X), IntToStr(Camino[I].Y)];
  end
  else if Cmd = 'scroll' then
  begin
    // la rueda (D19 de la 1.29.3): las muescas, con signo y dentro del tope que
    // tambien mira el nodo (NodeProtocolo.inc)
    var Clics := StrToIntDef(Params.Clicks.Trim, 0);
    if (Params.X.Trim = '') or (Params.Y.Trim = '') or (Clics = 0) or (Abs(Clics) > NODO_RUEDA_MAX) then
      Exit(MsgFmt(SR_DESKTOP_SCROLL_NEED_FMT, [NODO_RUEDA_MAX, NODO_RUEDA_MAX]));
    var FS := PuntoDelGesto(Params.X, Params.Y, PX, PY);
    if FS <> '' then
      Exit(FS);
    Args := Args + [NODO_ORDEN_RUEDA, IntToStr(PX), IntToStr(PY), IntToStr(Clics)];
  end
  else if Cmd = 'type' then
  begin
    // vacio de verdad: unos blancos o un salto se teclean, como lo demas (se
    // negaban con DESK-002 aunque el texto va tal cual; R5 de la 1.29)
    if Params.Text = '' then
      Exit(MsgText(SR_ADBLINUX_NEEDTEXT));
    // Un salto de linea, como venga (CRLF, LF o CR suelto), es UNA pulsacion
    // de Intro: se deja en LF (ConSalto, EL normalizador) y viaja codificado
    // con el resto (TextoParaElNodo); el nodo lo teclea. Lo que no viaja es
    // un NUL, y eso lo dice EL juez de lo que cabe en el fichero de trabajo
    // (ArgumentoCabeEnElTrabajo): salia como RUN-026 nombrando un "Argument 3"
    // que el agente nunca mando. Lo pedido se escribe tal cual: el Trim
    // quitaba sin decirlo los blancos de delante y de detras (revisor del
    // paisaje de la 1.28, J10; el salto, en el nodo desde la 1.29)
    var Llano := ConSalto(Params.Text, #10);
    // su tope y su plazo, tras la puerta: dependen del sistema del destino
    LargoDelType := Length(Llano);
    var Texto := TextoParaElNodo(Llano);
    if not ArgumentoCabeEnElTrabajo(Texto) then
      Exit(MsgText(SR_DESKTOP_TYPE_NUL));
    { Con coordenadas es UN solo viaje: pulsa para dar el foco y escribe. Una sola de las dos no
      se ignora en silencio (tecleaba donde estuviera el foco): se niega, como en delphi_adb type
      (revisor del paisaje C de la ronda 7) }
    if (Params.X.Trim <> '') <> (Params.Y.Trim <> '') then
      Exit(MsgFmt(SR_DESKTOP_NEEDXY_FMT, [Cmd]));
    if (Params.X.Trim <> '') and (Params.Y.Trim <> '') then
    begin
      var FT := PuntoDelGesto(Params.X, Params.Y, PX, PY);
      if FT <> '' then
        Exit(FT);
      Args := Args + [NODO_ORDEN_ESCRIBE, IntToStr(PX), IntToStr(PY), Texto];
    end
    else
      // codificado: el nodo lo lee con ParamStr, que no recibe una comilla (Lsp.TextoDelNodo)
      Args := Args + [NODO_ORDEN_TEXTO, Texto];
  end
  else if Cmd = 'overview' then
    Args := Args + [NODO_ORDEN_VENTANAS]
  else if Cmd = 'raise' then
  begin
    { raise (1.30): la ventana al frente y con el foco, por el gestor de ventanas del
      destino (Linux, EWMH) o por el foreground de Windows; el nodo la busca en SU
      lista con el mismo juez que window= de un screenshot (TituloCasa). Viaja
      codificado, como el texto de type (TextoParaElNodo) }
    if Params.Window.Trim = '' then
      Exit(MsgText(SR_DESKTOP_RAISE_NEEDWINDOW));
    Args := Args + [NODO_ORDEN_SUBE, TextoParaElNodo(Params.Window.Trim)];
  end;

  { Ejecutar en el destino es remote-run con otro volante: la MISMA puerta que
    delphi_paserver (EjecucionRemotaDenegada): AllowRemoteRun, perfil, host del
    perfil y el proyecto del agente, si lo hay, en RemoteRunProjects. Y lo que
    es solo de esta tool, ver o actuar en ESE escritorio, por el host del perfil
    (ProfileDesktopDenied, V90): screenshot y status miran, lo demas actua, y
    project= ejecuta ese proyecto en el destino, asi que tampoco es mirar (la misma
    cuenta que la tabla de accesos de Lsp.Guard). Va AQUI, tras validar los argumentos
    propios y ANTES de leer el perfil, marcar o escribir. Que comandos solo
    MIRAN lo dice la tabla de accesos de la puerta (ComandoQueLee), la que
    juzga la credencial de solo lectura: estaba escrito aqui otra vez (E4 del
    revisor del paisaje de la 1.28). }
  Proj := DprojDe(Params.Project.Trim);
  Result := EjecucionRemotaDenegada(Params.Profile.Trim, Proj,
    MsgText(SR_ADBLINUX_NEEDPROFILE));
  if Result <> '' then
    Exit;
  Result := ProfileDesktopDenied(Params.Profile.Trim, (Proj <> '') or not ComandoQueLee('delphi_desktop', Cmd));
  if Result <> '' then
    Exit;
  // el frame de OTRO escritorio, antes de pulsar y DESPUES de la puerta: lee lo que
  // este workspace vio (la casa), y lo propio de la llamada se valida sin disco
  // (arriba). Iba antes, y un perfil que el operador niega contestaba DESK-031 en vez
  // de su negativa (revisor del paisaje de la 1.29.3)
  if Apunta or RegionConFrame then
  begin
    Result := FrameDeOtroEscritorio(Params.Profile.Trim, Params.Frame);
    if Result <> '' then
      Exit;
  end;
  { El destino dice que nodo y que teclas espera: lo lee el .profile, nunca el
    nombre del perfil (que no significa nada). "key" habla el idioma del destino
    (codigo evdev en Linux, nombre en Windows), por eso su validacion va DESPUES
    de la puerta. }
  EsWin := SistemaDePlataforma(PlataformaDelPerfil(Params.Profile.Trim)) = spWindows;
  // lo que cabe en un type y lo que tarda (PlazoDeType) es del nodo de LINUX, que
  // teclea tecla a tecla (NODO_MS_POR_TECLA): con 60 s fijos un texto largo pasaba
  // el plazo con el nodo tecleando (F4 de la 1.30.1). El de Windows manda el texto
  // entero de una vez (SendInput) y se queda con el plazo de siempre y sin tope: se
  // le aplicaba tambien (revisores de la 1.30.1). Aqui, tras la puerta: el sistema
  // lo dice el perfil
  if (Cmd = 'type') and not EsWin then
  begin
    if LargoDelType > TextoMaximoDeType then
      Exit(MsgFmt(SR_DESKTOP_TYPE_LARGO_FMT, [LargoDelType, TextoMaximoDeType,
        1000 div NODO_MS_POR_TECLA]));
    Plazo := PlazoDeType(LargoDelType);
  end;
  if Cmd = 'key' then
  begin
    { Cada nodo habla el idioma de su sistema: en Linux un codigo evdev (una
      POSICION del teclado), en Windows el NOMBRE de la tecla. Un numero en
      Windows no es la misma tecla que en Linux, asi que no se traduce: se
      rechaza diciendo lo que ese destino espera. }
    { Modificadores (Ctrl+K, Alt+Tab, Ctrl+Shift+S): por nombre en la tool, y
      el nodo los recibe DELANTE de la tecla, que es el orden en que se pulsan
      (y se sueltan al reves). En Linux viajan como codigos evdev; en Windows
      por su nombre, que el nodo ya conoce. Hasta 1.0.17 no habia forma (informe
      de Hermes 2026-09-22: un campo que solo abre Ctrl+K). }
    var Mods: TArray<string> := nil;
    for var M in SinMayusculas(Params.Modifiers).Split([',', '+', ' '], TStringSplitOptions.ExcludeEmpty) do
    begin
      var Mo := M.Trim;
      if Mo = 'control' then Mo := 'ctrl';
      if Mo = 'win' then Mo := 'super';
      // la lista de sus textos (MODIFICADORES, Lsp.Texts): estaba aqui a mano
      if not MatchText(Mo, MODIFICADORES.Split([', '])) then
        Exit(MsgFmt(SR_ADBLINUX_MODIFIERS_BAD_FMT, [M.Trim]));
      // en Linux, sus codigos evdev: los del protocolo, que son los que
      // pulsa el nodo por su cuenta (NodeProtocolo.inc; estaban en los dos)
      if EsWin then
        Mods := Mods + [Mo]
      else if Mo = 'ctrl' then Mods := Mods + [IntToStr(EVDEV_CTRL)]
      else if Mo = 'shift' then Mods := Mods + [IntToStr(EVDEV_MAYUS)]
      else if Mo = 'alt' then Mods := Mods + [IntToStr(EVDEV_ALT)]
      else Mods := Mods + [IntToStr(EVDEV_SUPER)];
    end;
    if EsWin then
    begin
      if not NombreDeTeclaValido(Params.Code.Trim) then
        Exit(MsgText(SR_DESKTOP_NEEDCODE));
      Args := Args + [NODO_ORDEN_TECLA] + Mods + [Params.Code.Trim];
    end
    else
    begin
      var Tecla := TeclaDeLinux(Params.Code.Trim);
      if Tecla = '' then
        Exit(MsgText(SR_ADBLINUX_NEEDCODE));
      Args := Args + [NODO_ORDEN_TECLA] + Mods + [Tecla];
    end;
  end;
  { La lista de ventanas viaja con CADA captura (24-sep), y de ella sale el trozo de
    window=: lo recorta el nodo del servidor (NODO_OPCION_VENTANA, abajo); la de un
    nodo de project=, se recorta aqui con la lista que trae. }
  { status corre el nodo sin orden, y screenshot con la suya (NODO_ORDEN_MIRA, mas
    abajo, con las opciones de la captura): el nodo siempre
    captura al arrancar y cuenta el estado del escritorio. }

  { Sin project (lo normal): el nodo EMPAQUETADO junto al servidor. El
    primer gesto de la sesion por perfil comprueba el sello node.ver y, si
    falta o difiere, despliega/actualiza el nodo sin compilar nada. }
  Nota := '';
  // sin project, el nodo lo pone y lo corre el SERVIDOR: su carpeta es suya
  var DelServidor := Proj = '';
  if Proj = '' then
  begin
    Result := EnsureNodeCurrent(Params.Profile.Trim, Nota);
    if Result <> '' then
    begin
      // status promete "is the desktop reachable, and what to ask for if
      // not": un destino que no contesta (paclient no pudo mandar el trabajo,
      // RUN-010, ya pasadas las puertas de permisos) es SU respuesta y no una
      // negativa, como en su gemela test-connection (test completo de Opus de
      // la 1.22.0: DENIED). Lo demas (un permiso que falta) sigue negado
      if (Cmd = 'status') and (EsMsg(Result, SR_REMOTERUN_PUT_FMT) or EsMsg(Result, SR_FETCHTARGET_FAIL_FMT)) then
      begin
        Return := TJSONObject.Create;
        try
          Return.AddPair('command', Cmd);
          Return.AddPair('profile', Params.Profile.Trim);
          Return.AddPair('reachable', TJSONBool.Create(False));
          Return.AddPair('hint', Result);
          Result := Return.ToJSON;
        finally
          Return.Free;
        end;
      end;
      Exit;
    end;
    Proj := NODE_PROJECT;
  end;
  { El nodo del target solo obedece al servidor: la clave (NodeKey.inc) va
    delante de la orden, igual que en el escritorio local. Un nodo ya
    desplegado por un servidor viejo no la pide, pero EnsureNodeCurrent lo
    habra sustituido antes de llegar aqui. }
  // la salida ENTERA: de ella se lee el protocolo del nodo (CAPTURE=, sus
  // ventanas, WINERR=); la cola es de lo que se da al agente (V99)
  // la captura baja en el MISMO viaje que la salida, a una carpeta propia de la casa
  // de las capturas: con un destino comun, dos maquinas a la vez se pisaban la imagen
  // (Q2 de la 1.40; era un viaje mas, cuando la salida ya habia dicho su nombre)
  SuNombre := 'desktop-' + NombreSeguro(Params.Profile.Trim);
  Bajada := '';
  if (Cmd <> 'status') and (CapturaSinSalidaDenegada(Params.Inline_, Params.Out_) = '') then
  begin
    var PropiaDeAntes, EnCasaDeAntes: string;
    var EnLaCasaDeAntes: Boolean;
    if CaptureTargetYTrabajo('', CAPTURE_SUB_DESKTOP, SuNombre, CAPTURE_EXT, CAPTURE_EXT, PropiaDeAntes,
       EnCasaDeAntes, EnLaCasaDeAntes) = '' then
    begin
      Bajada := NuevaCarpetaDescarga(TPath.GetDirectoryName(EnCasaDeAntes));
      CrearCarpeta(Bajada);
    end;
  end;
  { Al nodo del servidor, COMO quiere la captura (NodeProtocolo.inc): el trozo que pidio
    el agente y, si la ve en la respuesta, ya reducida a lo que va a ver - viajaba el
    escritorio entero, 8 MB con una foto de fondo, para recortarlo y encogerlo aqui -; un
    out= la guarda a toda su resolucion. El hover sin region= va entero: su recorte sale
    de las ventanas que toca (RecuadroDelPuntero). Y un screenshot pide la captura sola,
    sin lo que cuenta status. El de un project= habla el protocolo que tenga }
  // un gesto medido sobre una ventana o una region la devuelve otra vez, y no la pantalla
  // entera encogida, que no se lee: tras cada gesto venia otra captura (1.40). Con out= o
  // inline=false el agente quiere la captura, no mirar: entera, como siempre
  Mismo := DelServidor and not ConRecorte and Params.Inline_ and (Params.Out_.Trim = '') and
    MatchStr(Cmd, ['tap', 'double-tap', 'drag', 'scroll', 'type', 'key']) and
    TrozoDelFrame(Params.Frame, MX, MY, MW, MH, MImagen) and
    // el que apunta ya se nego arriba; una tecla o un texto con el frame de OTRO escritorio
    // se teclea igual, y ese trozo ya no es el que miraba: el escritorio entero
    (Apunta or (FrameDeOtroEscritorio(Params.Profile.Trim, Params.Frame) = ''));
  // sin frame, lo que se teclea va a la ventana que tiene el foco: esa es la que se ensena
  DelFoco := DelServidor and not ConRecorte and Params.Inline_ and (Params.Out_.Trim = '') and
    MatchStr(Cmd, ['type', 'key']) and not Apunta and (Params.Frame.Trim = '');
  if DelServidor then
  begin
    var Como: TArray<string> := [];
    if Mismo then
    begin
      Como := [NODO_OPCION_MISMO + TrozoEnTexto(MX, MY, MW, MH)];
      // al ancho que pide ahora o, si no lo dice, al de la imagen en que midio
      if Params.MaxWidth <= 0 then
        Como := Como + [NODO_OPCION_ANCHO_MISMO + IntToStr(MImagen)];
    end
    else if DelFoco then
      Como := [NODO_OPCION_MISMO + NODO_MISMO_FOCO]
    else if ConRecorte then
      Como := [NODO_OPCION_TROZO + TrozoEnTexto(RX, RY, RW, RH)]
    else if (Cmd = 'screenshot') and (Params.Window.Trim <> '') then
      Como := [NODO_OPCION_VENTANA + TextoParaElNodo(Params.Window.Trim)];
    if Params.Inline_ and (Params.Out_.Trim = '') and (Cmd <> 'status') and
       ((Cmd <> 'hover') or ConRecorte) then
    begin
      Como := Como + [NODO_OPCION_ANCHO + IntToStr(AnchoEnLinea(Params.MaxWidth))];
      if Params.MaxWidth <= 0 then
        Como := Como + [NODO_OPCION_PIXELES + IntToStr(PIXELES_DE_UNA_CAPTURA)];
    end;
    if Cmd = 'screenshot' then
      Args := Args + [NODO_ORDEN_MIRA];
    Insert(Como, Args, 1);
  end;
  Res := nil;
  try
  Res := RemoteRun(Params.Profile.Trim, Proj, '', Args, Plazo, False, False, DelServidor, '',
    IfThen(Bajada <> '', NODO_FICHERO_DE_LA_CAPTURA), Bajada);
    Salida := '';
    if Res.GetValue('output') <> nil then
      Salida := Res.GetValue<string>('output');

    Return := TJSONObject.Create;
    try // su gemela de Windows ya lo protegia; esta no (auditoria 2026-09-21)
    { Un gesto que el nodo NO pudo hacer (no pulso, no escribio, una tecla
      que no conoce, una excepcion) lo dice con su etiqueta de fallo en una
      linea: va a "error". Salia ok:true con el motivo enterrado en
      nodeOutput (segunda revision, 27-sep-2026). Si RemoteRun ya trae su
      "error", manda ese (una sola clave). }
    if Res.GetValue('error') = nil then
      for var L in LineasDelTexto(Salida) do
        if EsFallo(L.Trim) then
        begin
          Return.AddPair('error', L.Trim);
          Break;
        end;
    Return.AddPair('command', Cmd);
    Return.AddPair('profile', Params.Profile.Trim);
    if Nota <> '' then
      Return.AddPair('nodeDeploy', Nota);
    if Res.GetValue('success') <> nil then
      Return.AddPair('ran', TJSONBool.Create(Res.GetValue<Boolean>('success')));
    if Res.GetValue('error') <> nil then
      Return.AddPair('error', Res.GetValue<string>('error'));
    { ran=false SIN error: el porque que ya trae RemoteRun - el nodo acabo con un codigo
      distinto de 0, o seguia vivo al plazo -, con la captura hecha si la hubo. Salia
      ran:false a secas y el agente no sabia por que (dirigido final de Hermes de la
      1.29.1: una captura perfecta con ran:false justo tras reiniciar el Fedora) }
    if (Res.GetValue('success') <> nil) and not Res.GetValue<Boolean>('success') and
       (Return.GetValue('error') = nil) then
      if (Res.GetValue('stillRunning') <> nil) and Res.GetValue<Boolean>('stillRunning') then
      begin
        Return.AddPair('stillRunning', TJSONBool.Create(True));
        Return.AddPair('ranNote', MsgFmt(SN_DESKTOP_NODO_SIGUE_FMT, [Plazo div 1000]));
      end
      else if Res.GetValue('exitCode') <> nil then
      begin
        Return.AddPair('exitCode', TJSONNumber.Create(Res.GetValue<Integer>('exitCode')));
        Return.AddPair('ranNote', MsgFmt(SN_DESKTOP_NODO_CODIGO_FMT, [Res.GetValue<Integer>('exitCode')]));
        // el nodo muerto por una senal, como cualquier trabajo (RUN-036, D14 de la 1.29.3)
        if Res.GetValue('signalNote') <> nil then
          Return.AddPair('signalNote', Res.GetValue<string>('signalNote'));
      end;
    // en que sesion/entorno grafico corrio el nodo: lo cuenta remote-run y
    // aqui es lo primero que explica una captura negra o denegada
    if Res.GetValue('graphicalEnv') <> nil then
      Return.AddPair('graphicalEnv', Res.GetValue<string>('graphicalEnv'));
    // lo que el agente ve del nodo (Lsp.RemoteRun.SalidaParaElAgente): nunca el
    // protocolo ni el uso de consola; de un gesto o captura que salio, solo lo
    // de ESTA llamada (el arranque del nodo iba entero en cada tap; 1.20)
    // la captura que trajo el nodo, leida UNA vez (RutaDeCaptura recorre la salida
    // entera, y se le preguntaba cinco veces: revisores de la 1.30.1)
    Remota := RutaDeCaptura(Salida);
    var ParaElAgente := SalidaParaElAgente(Salida, (Cmd <> 'status') and
      (Return.GetValue('error') = nil) and (Remota <> ''));
    if ParaElAgente <> '' then
      Return.AddPair('nodeOutput', ParaElAgente);
    { Un Windows con la sesion bloqueada, desconectada o sin escritorio
      niega cualquier captura (ERROR_ACCESS_DENIED, que el nodo dice por su
      codigo y no por la frase de su idioma: V85 de la 1.23.1): se nombra, que despista.
      Solo cuando NO hubo captura: desde 1.0.16 el nodo tiene un respaldo
      (PrintWindow) y su linea RESPALDO cita el mismo error con captura hecha. }
    if (Remota = '') and CapturaDenegada(Salida) then
      Return.AddPair('hint', MsgText(SN_DESKTOP_LOCKED));
    { status promete "is the desktop reachable, and what to ask for if not":
      el motivo del nodo Linux (Could not capture: ...) no lleva etiqueta y se
      quedaba enterrado en nodeOutput mientras el gemelo Windows lo ponia en
      hint (revisor C de la 1.19.0). Sin captura en un status: reachable=false
      y el mismo motivo que ensenan los gestos, como pista. }
    if Cmd = 'status' then
    begin
      // ...y si el trabajo del nodo no llego (RUN-010), lo mismo: es el motivo
      var ErrorDelTrabajo := '';
      if Return.GetValue('error') <> nil then
        ErrorDelTrabajo := Return.GetValue('error').Value;
      if EsMsg(ErrorDelTrabajo, SR_REMOTERUN_PUT_FMT) then
      begin
        if Return.GetValue('hint') = nil then
          Return.AddPair('hint', ErrorDelTrabajo);
        Return.RemovePair('error').Free;
      end;
      Return.AddPair('reachable', TJSONBool.Create(Remota <> ''));
      if (Remota = '') and (Return.GetValue('hint') = nil) and
         (Return.GetValue('error') = nil) then
      begin
        var Env := '';
        if Res.GetValue('graphicalEnv') <> nil then
          Env := Res.GetValue<string>('graphicalEnv');
        Return.AddPair('hint', MotivoDelNodo(Salida, Env));
      end;
    end;

    { La captura vive en la carpeta que el nodo desplego; se trae aqui por el
      mismo transporte que lo llevo alli. }
    if (Cmd <> 'status') and (Remota <> '') and
       (CapturaSinSalidaDenegada(Params.Inline_, Params.Out_) <> '') then
      // la de un gesto sin por donde salir (inline=false por stdio, sin out=)
      // no se baja: se bajaba a nuestra casa solo para borrarla, y su ruta
      // salia en screenshot (2ai-B d de la 1.18.2); se dice lo de siempre
      Return.AddPair('downloadNote', MsgText(SN_CAPTURE_SIN_ENLACE))
    else if (Cmd <> 'status') and (Remota <> '') then
    begin
      // Lo mismo que su gemela de Windows, y por la MISMA funcion: donde cae
      // la captura y como se llama lo decide CaptureTarget (Lsp.Capturas), con
      // el formato que trae la captura remota. Se resuelve ANTES de bajar
      // nada: un "out" con la extension equivocada no merece el viaje.
      var EnLaCasa: Boolean;
      // se baja SIEMPRE a nuestra casa de capturas: bajar es trabajo nuestro,
      // y con out= se bajaba a un __tmp- DENTRO de la carpeta que nombro el
      // agente (2z/2af de la 1.18.2); el out= se coloca despues (Coloca), como
      // en adb y el disenador. Los dos por EL que lo decide
      // (CaptureTargetYTrabajo): de la bajada solo cuenta su CARPETA, y lo que
      // se queda es el out= del agente, con su formato; aqui el de lo que
      // viaja, CAPTURE_EXT
      var EnCasa: string;
      Fallo := CaptureTargetYTrabajo(Params.Out_, CAPTURE_SUB_DESKTOP, SuNombre,
        TPath.GetExtension(Remota), CAPTURE_EXT, Propia, EnCasa, EnLaCasa);
      { Con un "out" rechazado Propia viene VACIA, y calcular su carpeta
        reventaba con "File name is empty" en vez de dar la negativa - lo
        cazo la primera prueba en vivo contra el Fedora (2026-09-21); en
        Windows no pasaba porque alli el rechazo sale por excepcion. Todo lo
        que depende del destino va DENTRO del if. }
      if Fallo = '' then
        Destino := TPath.GetDirectoryName(EnCasa);
      if Fallo = '' then
      begin
        // ya bajo con la salida; si no (el nodo de un project= la llama de otra
        // manera, o ese viaje no la trajo), se pide aparte. Con SU nombre remoto, a
        // una carpeta propia, y se queda con un nombre que dice de quien es
        Local := '';
        if Bajada <> '' then
          Local := TPath.Combine(Bajada, TPath.GetFileName(Remota));
        if not SameText(TPath.GetFileName(Remota), NODO_FICHERO_DE_LA_CAPTURA) or not TFile.Exists(Local) then
        begin
          if Bajada = '' then
            Bajada := NuevaCarpetaDescarga(Destino); // EL nombrador: el guard del borrado la reconoce
          Fallo := FetchFromTarget(Params.Profile.Trim, Proj, TPath.GetFileName(Remota), Bajada, Local);
        end;
      end;
      if Fallo = '' then
      begin
        // el escritorio ENTERO de esta captura, antes de recortarla, contra el
        // ultimo que este workspace vio por este perfil (D17 de la 1.29.3)
        var EscW, EscH, ImgW, ImgH: Integer;
        TamanoDeLaImagen(Local, ImgW, ImgH);
        TamanoDelEscritorio(Salida, ImgW, ImgH, EscW, EscH);
        var NotaTam := NotaDeTamanoDelEscritorio(Params.Profile.Trim, EscW, EscH);
        if NotaTam <> '' then
          Return.AddPair('desktopSizeNote', NotaTam);
        { La lista de ventanas viaja CON cada captura (David, 24-sep), en los
          dos sistemas y en pixeles del escritorio entero (los de la captura: ni
          los de la imagen escalada ni los de un recorte): titulo y rectangulo. En
          Linux son las X11/Xwayland (toda aplicacion FMX; las nativas
          Wayland no salen) y la nota lo dice. window= recorta por ella. }
        // window= recorta solo en screenshot; en raise es la ventana que se subio
        Ventanas := VentanasDeLaSalida(Salida, IfThen(Cmd = 'screenshot', Params.Window.Trim),
          RX, RY, RW, RH, HayVentana);
        Return.AddPair('windows', Ventanas);
        DiceLoQueCambio(Salida, Return); // lo que el gesto cambio, si el nodo lo midio (W23)
        // su nota, con las capturas que se piden para MIRAR (screenshot, overview), y
        // no con cada gesto: era el 6,2 % de todo lo que se le mandaba a Hermes
        // (1.29.4, revision de mensajes del 23-nov)
        if MatchStr(Cmd, ['screenshot', 'overview']) then
          Return.AddPair('windowsNote', IfThen(EsWin, MsgText(SN_DESKTOP_WINDOWS_WIN), MsgText(SN_DESKTOP_WINDOWS_LINUX)));
        { En Linux "windows" abre la vista de actividades y la captura es ESA
          vista: se dice como leerla (un agente la tomo por el escritorio a
          secas, 24-sep). }
        if (Cmd = 'overview') and not EsWin then
          Return.AddPair('overviewNote', MsgText(SN_DESKTOP_OVERVIEW_LINUX));
        if (Cmd = 'screenshot') and (Params.Window.Trim <> '') then
        begin
          if not HayVentana then
            Fallo := MsgFmt(SR_ADBLINUX_WINDOW_NOMATCH_FMT, [Params.Window.Trim])
          else
            ConRecorte := True;
        end;
        // el recorte, sobre la captura BAJADA (la carpeta de descarga es de esta
        // llamada) y ANTES de colocarla: recortaba EN SITIO el out= ya colocado,
        // una escritura cruda por detras de la puerta y del cerrojo (P4 de la
        // 1.18.0). Lo que se coloca ya es el recorte, como en el designer: EN
        // MEMORIA, leido por la puerta y colocado desde ella - la bajada ya no
        // se reescribe en sitio, sin ninguna (1.18.2, 2b)
        // el hover (D20 de la 1.29.3) viaja como un recorte 1:1 alrededor del puntero, con
        // el tooltip si "windows" lo lista: la captura entera de un 3440 llenaba el contexto
        // (Hermes compacto dos veces en 70 minutos, 17-nov)
        // ...salvo que el agente pida su region (1.29.4): manda la suya
        if (Fallo = '') and (Cmd = 'hover') and (Params.Region.Trim = '') then
        begin
          RecuadroDelPuntero(PX, PY, Ventanas, RX, RY, RW, RH);
          ConRecorte := True;
        end;
        if (Mismo or DelFoco) and TrozoDelNodo(Salida, TX, TY, TW, TH) then
          ConRecorte := True;
        // el trozo que hizo el nodo, ya ajustado al lienzo por EL mismo (Lsp.Png.AjustaAlLienzo)
        YaRecortada := (Fallo = '') and ConRecorte and TrozoDelNodo(Salida, TX, TY, TW, TH);
        if YaRecortada then
        begin
          RX := TX;
          RY := TY;
          RW := TW;
          RH := TH;
          AnchoOrig := EscW;
          AltoOrig := EscH;
        end
        else if (Fallo = '') and ConRecorte then
          try
            Fallo := RecortaPngBytes(LeeBytes(Local, LUGARES_DE_UNA_CAPTURA), RX, RY, RW, RH,
              AnchoOrig, AltoOrig, Recorte);
          except
            on E: Exception do
              Fallo := E.Message;
          end;
        if Fallo = '' then
        try
          // un out= que ya estaba: su contenido, sellado, y se sustituye, como
          // hace su gemela de adb (sexta revision: aqui fallaba el Move y la
          // captura no se colocaba), con el cerrojo de escritura como todo
          // escritor: EL escritor de un producto (Lsp.Patch), el de preview,
          // adb, logcat y package
          // sin out=, Propia es de la casa de los entregables (lo dice
          // CaptureTarget), que juzga su nombrador: la jaula se la negaba a un
          // agente confinado y, sin raiz escribible, la casa es la temporal
          // del servidor - DESK-019 en los dos (1.18.2, 2i, medido en el Zorin)
          var Lugar := ltJaula;
          if EnLaCasa then
            Lugar := ltEntregables;
          if ConRecorte and not YaRecortada then
            ColocaContenido(Propia, Recorte, Lugar) // la bajada entera se va con su carpeta
          else
            ColocaProducto(Local, Propia, Lugar);
          Local := Propia;
        except
          // Antes la imagen se quedaba 'donde cayo', dentro de la .tmp-, y la
          // .tmp- se quedaba para siempre (una de Hermes, 25-sep-2026). Ahora
          // se dice y no queda nada.
          on E: Exception do
            Fallo := MsgFmt(SN_DESK_COLOCAR_CAPTURA_BAJADA_FMT, [E.Message]);
        end;
        // el origen del recorte, solo si el recorte quedo colocado: con el fallo
        // de colocarlo iban juntos (revisor de la noche, B-9)
        if (Fallo = '') and ConRecorte then
          AnotaRecorte(Return, RX, RY, RW, RH, AnchoOrig, AltoOrig); // EL de la familia (Lsp.InlineImages)
        if Fallo <> '' then
          SinCaptura(Fallo)
        else
        // (una excepcion de aqui a la entrega -el tamano- dejaba la captura
        // NUESTRA en la casa: se consume y se relanza; 2ai-B b de la 1.18.2)
        try
          // ('screenshot' y su tamano los pone DeliverCapture, para toda
          // tool que capture; A20)
          // UN SOLO PASO (David, 25-sep-2026): la imagen viaja en esta misma
          // respuesta, o fichero + enlace con inline=false. Lo decide
          // DeliverCapture, el mismo para toda tool que capture.
          // El frame lleva el origen del recorte: el agente no suma nada.
          var OX := 0;
          var OY := 0;
          if ConRecorte then
          begin
            OX := RX;
            OY := RY;
          end;
          // la que vino reducida del nodo: cada pixel suyo son TapX x TapY del escritorio, de
          // el entero o del trozo
          var TapX := 1.0;
          var TapY := 1.0;
          var DeW := IfThen(YaRecortada, RW, EscW);
          var DeH := IfThen(YaRecortada, RH, EscH);
          if (ImgW > 0) and (ImgH > 0) and (DeW <> ImgW) then
          begin
            TapX := DeW / ImgW;
            TapY := DeH / ImgH;
          end;
          // la del mismo trozo vuelve al ancho de la imagen en que midio, que pudo ser mayor
          // que el de la casa: no se reduce otra vez
          var Tope := AnchoEnLinea(Params.MaxWidth);
          if Mismo and YaRecortada and (Params.MaxWidth <= 0) then
            Tope := Max(Tope, MImagen);
          // el frame lleva el escritorio ENTERO de la captura (D17, a): el de una con
          // region= o window= no es su srcW x srcH
          var EnLinea := DeliverCapture('delphi_desktop', Local, Params.Inline_,
            Tope, OX, OY, TapX, TapY, Return, '', '', EscW, EscH, 1 / TapX);
          // ...y la de un gesto apuntado con el frame de OTRO escritorio: se dice, como
          // hecho (D17, c: lo que (b) no pudo ver, un cambio sin captura en medio)
          var FW, FH: Integer;
          // donde quedo el puntero, en pixeles del recorte del hover (RecortaPngBytes ya ajusto el origen)
          // (con region= el puntero puede quedar FUERA del recorte: entonces, sus pixeles
          // del escritorio; RX..RH ya son los del recorte ajustado al lienzo)
          if Cmd = 'hover' then
            if FueraDelRecorte(PX, PY) then
              Return.AddPair('hoverNote', MsgFmt(SN_DESKTOP_HOVER_FUERA_FMT, [PX, PY]))
            else
              Return.AddPair('hoverNote', MsgFmt(SN_DESKTOP_HOVER_FMT, [PX - OX, PY - OY]))
          // un gesto que pulso fuera de la region que pidio el agente: su recorte no ensena
          // ese punto, y se dice (en un drag, tambien donde se suelta)
          else if Apunta and not Mismo then
            if FueraDelRecorte(PX, PY) then
              Return.AddPair('gestureNote', MsgFmt(SN_DESKTOP_GESTO_FUERA_FMT, [Cmd, PX, PY]))
            else if (Cmd = 'drag') and FueraDelRecorte(QX, QY) then
              Return.AddPair('gestureNote', MsgFmt(SN_DESKTOP_GESTO_FUERA_FMT, [Cmd, QX, QY]));
          if Apunta and (EscW > 0) and
             EscritorioDelFrame(Params.Frame, FW, FH) and ((FW <> EscW) or (FH <> EscH)) then
            Return.AddPair('gestureFrameNote', MsgFmt(SN_DESKTOP_GESTO_OTRO_ESCRITORIO_FMT,
              [EscW, EscH, FW, FH]))
          // ...y la de una region medida con el frame de otro escritorio, como la
          // comprobacion de antes (D13 de los revisores de la 1.33)
          else if RegionConFrame and (EscW > 0) and
             EscritorioDelFrame(Params.Frame, FW, FH) and ((FW <> EscW) or (FH <> EscH)) then
            Return.AddPair('gestureFrameNote', MsgFmt(SN_DESKTOP_REGION_OTRO_ESCRITORIO_FMT,
              [EscW, EscH, FW, FH]));
          if Mismo and ConRecorte then
            Return.AddPair('note', MsgText(SN_DESKTOP_EL_MISMO_TROZO))
          else if DelFoco and ConRecorte then
            Return.AddPair('note', MsgText(SN_DESKTOP_VENTANA_DEL_FOCO))
          else if Mismo and (Return.GetValue('changedBox') <> nil) then
            Return.AddPair('note', MsgText(SN_DESKTOP_CAMBIO_FUERA))
          else if ConRecorte then
            Return.AddPair('note', MsgFmt(SN_ADBLINUX_CROP_NOTE_FMT, [RX, RY]))
          // "mide sobre esta imagen": solo si el agente la va a tener (la de
          // un gesto por stdio, sin enlace, se consume: consumed; 2ai)
          else if not EnLinea and (Return.GetValue('consumed') = nil) then
            Return.AddPair('note', MsgText(SN_DESK_MIDE_PIXEL_SOBRE_IMAGEN));
        except
          if CapturaConsumible(Local) then
            ConsumeAgentCapture(Local);
          raise;
        end;
      end
      else
        SinCaptura(Fallo);
    end
    else if (Cmd <> 'status') and (Remota = '') then
    begin
      // Toda respuesta menos status TRAE su captura en esta misma llamada:
      // sin ella se dice POR QUE, y en todo gesto, no solo en screenshot
      // (un tap sin captura no decia nada).
      var Entorno := '';
      if Res.GetValue('graphicalEnv') <> nil then
        Entorno := Res.GetValue<string>('graphicalEnv');
      SinCaptura(MotivoSinCaptura(Salida, Entorno));
    end;

      Result := Return.ToJSON;
    finally
      Return.Free;
    end;
  finally
    Res.Free;
    // la carpeta de ESTA bajada, por el camino que sea (tambien sin captura) y sin
    // cruzar enlaces: solo la quitaba la rama buena (2ai-B a de la 1.18.2)
    if Bajada <> '' then
      try
        BorraArbol(Bajada);
      except
        // limpiar no puede tumbar la respuesta
      end;
  end;
end;

function TDesktopLinuxTool.ExecuteWithParams(const Params: TDesktopLinuxParams): string;
var
  Cerrojo: TCriticalSection;
begin
  // lo que no es del comando se dice (Lsp.Guard.ParametroQueNoVa), como en
  // delphi_adb: se ignoraba en silencio, y sin command la llamada es una
  // captura - siete key/tap/type de un agente con command fuera de sus
  // argumentos fueron siete capturas que el tomo por gestos (perfil opus-5
  // de Hermes, 19-oct-2026). Antes del cerrojo: no necesita al destino.
  // region y window los dice DESK-004 (abajo); profile y project van con todos
  var Cmd := ComandoDeEscritorio(Params.Command);
  var Suyos, VaCon: string;
  var Sobra := ParametroQueNoVa(Cmd, [
      // frame tambien con region en screenshot y key (1.33): la convierte FrameRegion
      'screenshot', 'out region frame window inline maxwidth',
      // region tambien en los gestos desde la 1.29.4 (la juzga DESK-004, arriba): aqui
      // solo es lo que dice "va con" a quien se equivoca, y no lo decia
      'tap', 'x y frame region out inline maxwidth',
      'double-tap', 'x y frame region out inline maxwidth',
      'drag', 'x y tox toy holdms via frame region out inline maxwidth',
      'scroll', 'x y clicks frame region out inline maxwidth',
      'hover', 'x y frame region out inline maxwidth',
      'type', 'text x y frame region out inline maxwidth',
      'key', 'code modifiers region frame out inline maxwidth',
      'raise', 'window out inline maxwidth',
      'overview', 'out inline maxwidth',
      'status', ''],
    ['x', Params.X, '', 'y', Params.Y, '', 'tox', Params.ToX, '', 'toy', Params.ToY, '',
     'holdms', Params.HoldMs, '', 'via', Params.Via, '',
     'clicks', Params.Clicks, '',
     'frame', Params.Frame, '',
     'code', Params.Code, '', 'modifiers', Params.Modifiers, '', 'text', Params.Text, '',
     'out', Params.Out_, '', 'inline', IfThen(Params.Inline_, 'true', 'false'), 'true',
     'maxwidth', IfThen(Params.MaxWidth <> 0, IntToStr(Params.MaxWidth)), ''], Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_DESKTOP_NO_VA_CON_COMANDO_FMT, [Sobra, Cmd, Cmd, Suyos, VaCon,
      IfThen(Params.Command.Trim = '', MsgText(SF_DESKTOP_SIN_COMANDO))]));
  // por stdio, inline=false sin out= no tendria por donde salir: screenshot
  // y overview, cuya respuesta ES la captura, se niegan antes de ir al
  // destino (2ai de la 1.18.2) y antes del cerrojo de SU maquina: CAPT-012
  // esperaba a que acabase el gesto de otro (2ai-B e)
  if MatchStr(ComandoDeEscritorio(Params.Command), ['screenshot', 'overview']) then
  begin
    Result := CapturaSinSalidaDenegada(Params.Inline_, Params.Out_);
    if Result <> '' then
      Exit;
  end;
  // el perfil con SU nombre, el del IDE (el que uso el deploy), ANTES del
  // cerrojo de su maquina: Zorin-Desktop y zorin-desktop cogian dos (R12)
  Params.Profile := PerfilConSuNombre(DiscoverRadStudio.Version, Params.Profile);
  Cerrojo := CerrojoDePerfil(Params.Profile);
  Cerrojo.Enter;
  try
    Result := GestoEnElTarget(Params);
  finally
    Cerrojo.Leave;
  end;
end;

initialization
  GPerfiles := TCerrojosPorClave.Create;
  TMCPRegistry.RegisterTool('delphi_desktop',
    function: IMCPTool begin Result := TDesktopLinuxTool.Create; end);

finalization
  GPerfiles.Free;

end.
