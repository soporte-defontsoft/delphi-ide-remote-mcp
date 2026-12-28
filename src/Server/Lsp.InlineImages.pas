unit Lsp.InlineImages;

{ Una imagen en la MISMA respuesta de la tool: captura en UN SOLO PASO (David,
  25-sep-2026: "1 solo paso es lo logico"). Antes el agente capturaba y luego
  bajaba el fichero en una segunda llamada, y los ficheros se acumulaban.

  Tres piezas, cada una una vez:
    - AttachImage: una tool deja una imagen para la respuesta de ESTA llamada.
    - WrapWithAttachedImages: el host la envuelve junto al texto (lo llama el
      gestor de tools, en el mismo punto que el filtro de salida). Vale para
      cualquier tool, hoy y manana.
    - DeliverCapture: como se ENTREGA una captura, la misma en toda tool que
      capture (delphi_desktop, delphi_adb): o inline, escalada en memoria y con
      su temporal consumido al momento, o fichero + enlace de descarga.
  La proxima tool que capture algo llama a DeliverCapture y ya esta. }

interface

uses
  System.Types, // TPoint: los puntos de un arrastre
  System.JSON;

const
  // Lo que pesa como mucho una imagen en linea. Con SSE la respuesta entera
  // viaja en UN evento, y el cliente MCP de Python 2.x (httpx2) corta uno de
  // mas de 1 MiB contando los bytes de sus lineas (medido en el de Hermes,
  // 16-oct-2026: "SSE stream ended without a response"). El base64 mide
  // 4/3 y no lleva escapes (la RTL no escapa '/'): 1 MiB menos 64 KiB para el
  // texto y el sobre = 983.040 de base64 = 737.280 bytes de imagen.
  INLINE_MAX_BYTES = 737280;

{ Descarta lo adjuntado en este hilo: el host lo llama al empezar cada
  llamada (los hilos del servidor HTTP se reutilizan). }
procedure ClearAttachedImages;

{ Deja una imagen para la respuesta de la llamada en curso. }
procedure AttachImage(const ABytes: TArray<Byte>; const AMime: string);

{ El texto de la tool + las imagenes adjuntas, como array de contenido MCP
  (item text + items image en base64). nil si no hay nada adjunto. Se lleva
  los adjuntos: una segunda llamada devuelve nil. }
function WrapWithAttachedImages(const AText: string): TJSONArray;

{ Entrega una captura ya en disco (AFile) en AReturn. AInline = el parametro
  inline de la tool (False = fichero + enlace; Boolean en el esquema desde
  la 1.18.0, true por defecto en el constructor de sus params), AMaxWidth = el
  maxwidth (0 = el de la casa). True si viajo inline. El anuncio de la
  captura lo pone ESTA en AReturn, no la tool: 'screenshot' (la ruta, solo si
  es la del agente) y 'screenshotBytes' (A20 de la 1.23; solo de un fichero que el
  agente tiene o va a bajar: fila 9 de la 1.29.4). Nunca modifica AFile:
  si es una captura NUESTRA (CapturaConsumible) la consume y su ruta no sale
  en la respuesta - ni en 'screenshot' ni en el enlace, que la pide por su
  nombre (2af de la 1.18.2) -; un out= es del agente y se queda.
  ANotaEnLineaFmt (con un %s: la escala) y ANotaFrame son las notas de la
  tool cuando las de la familia de escritorio no le valen: esas hablan de
  pulsar con tap, y lo que mide un agente en un preview del disenador se
  escribe en el .dfm (1.17.0). Vacias = las de siempre. AYaReducida: la escala a la que
  AFile ya viene (la redujo el nodo en el destino, Q2 de la 1.40): la que se dice en
  inlineScale es la de la imagen contra el escritorio, la redujera quien la redujera. }
function DeliverCapture(const AToolName, AFile: string; AInline: Boolean;
  AMaxWidth, AOriginX, AOriginY: Integer; ATapScaleX, ATapScaleY: Double;
  AReturn: TJSONObject; const ANotaEnLineaFmt: string = '';
  const ANotaFrame: string = ''; AEscW: Integer = 0; AEscH: Integer = 0;
  AYaReducida: Double = 1.0): Boolean;
{ El ancho de una imagen en linea pedida con maxwidth=AMaxWidth: 0, el de la casa. Lo
  preguntan DeliverCapture y quien pide la captura ya reducida. }
function AnchoEnLinea(AMaxWidth: Integer): Integer;

{ '' si una captura pedida con AInline y AOut tiene por donde salir; si no,
  la negativa CAPT-012, para darla ANTES de capturar. Por stdio no hay enlace
  de descarga (DownloadLinkFor), y con inline=false sin out= la captura se
  quedaba en nuestra casa sin nadie que la recogiera (2ai de la 1.18.2,
  David: negar antes de capturar). La llama cada tool que captura antes de
  su CaptureTarget; la captura de un gesto la consume DeliverCapture. }
function CapturaSinSalidaDenegada(AInline: Boolean; const AOut: string): string;

{ EL nombrador del frame y su inversa. Un frame es la geometria de la imagen
  que el agente mira, dentro del token: '<imgW>x<imgH>@<srcW>x<srcH>+<ox>+<oy>'
  = la imagen mide imgW x imgH y cubre srcW x srcH del espacio de tap,
  empezando en (ox,oy). Sin estado: el token lo lleva todo, el agente lo
  copia y el servidor convierte. Absorbe las TRES cuentas que el agente hacia
  a mano: dividir por la escala inline, sumar el origen de un recorte y
  multiplicar por el tapScale de Android (David, 25-sep-2026: 'arregla la
  fuga'; un modelo pequeno se salta la cuenta y pulsa donde no es). }
{ ...y con AEscW x AEscH > 0, el ESCRITORIO entero de la captura detras, '/<W>x<H>'
  (D17 de la 1.29.3): el de una con region= o window= no es el srcW x srcH. Lo pone
  quien lo sabe (delphi_desktop); sin el, el frame de siempre. }
function FrameOf(AImgW, AImgH, ASrcW, ASrcH, AOX, AOY: Integer; AEscW: Integer = 0; AEscH: Integer = 0): string;
{ El escritorio que lleva AFrame (su '/<W>x<H>'); False si no lo lleva - un frame
  de antes, de adb, del disenador - o no es un frame. La inversa de FrameOf, con
  EL mismo patron que FramePoint. }
function EscritorioDelFrame(const AFrame: string; out AW, AH: Integer): Boolean;
{ El trozo del escritorio que cubre la imagen de AFrame, en sus pixeles; False si es el
  escritorio entero, si el frame no lo lleva o si no es un frame: el que miraba el agente
  al medir un gesto sobre una ventana o una region (1.40). AImagen, el ancho de la imagen }
function TrozoDelFrame(const AFrame: string; out X, Y, W, H, AImagen: Integer): Boolean;

{ x,y medidos sobre la imagen de AFrame -> pixeles del espacio de tap. Sin
  frame, AX/AY tal cual (pixeles de la captura, como siempre). '' = bien;
  si no, el rechazo: frame mal formado o punto fuera de su imagen. }
function FramePoint(const AFrame, AX, AY: string; out AOutX, AOutY: Integer): string;

{ EL lector de una region "x,y,w,h" (pixeles de la captura entera) -> cuatro
  enteros; w y h > 0. Lo usan delphi_desktop y delphi_adb (estaba en el primero:
  informes de Fable, 1.30). }
function ParseRegion(const ATexto: string; out X, Y, W, H: Integer): Boolean;
{ ...y su escritor, su inversa: lo que se le da al agente para que lo pase a region= (un
  recorte, el rechazo de uno que no cabe, lo que cambio un gesto: changedBox, W23) }
function RegionComoTexto(AX, AY, AW, AH: Integer): string;
{ EL tamano 'WxH' de una imagen o de un escritorio, y su lector (w y h > 0): el
  croppedFrom de un recorte, el image de delphi_adb, el escritorio que recuerda el
  servidor (FicheroDeEscritorioVisto). La pareja vivia privada en delphi_desktop y
  los demas lo componian a mano (J6 de los revisores de la 1.33). }
function TamanoEnTexto(AW, AH: Integer): string;
function LeeTamanoEnTexto(const ATexto: string; out AW, AH: Integer): Boolean;
{ Una region (ya leida por ParseRegion) medida sobre la imagen de AFrame -> el mismo
  rectangulo en el espacio de FramePoint (el escritorio en delphi_desktop, la pantalla
  en delphi_adb). Sin frame, tal cual. '' = bien; si no, el rechazo: frame mal formado
  (CAPT-004) o region que no cabe en su imagen (CAPT-018). Con frame, TODAS las
  coordenadas de una llamada son de esa imagen: x,y (FramePoint) y region (esta);
  David, 9-dic-2026: recortar lo visto en una imagen reducida obligaba a dividir, lo
  que CAPT-003 prohibe. }
function FrameRegion(const AFrame: string; var X, Y, W, H: Integer): string;
{ frame convierte lo que se midio en su imagen: x,y (FramePoint) o region
  (FrameRegion). En una orden que solo lleva region (screenshot, key), un frame
  sin ella no convertia nada y se ignoraba sin decirlo, aunque estuviera mal
  escrito (D8 de los revisores de la 1.33). '' = bien; si no, CAPT-019. }
function FrameSinRegion(const AFrame, ARegion: string): string;
{ El camino de un drag (A2 de la 1.36), para delphi_desktop y delphi_adb: en ACamino, los
  puntos de via="x,y;x,y" en su orden y al final el de soltar, convertidos por el frame
  como x,y; en AEspera, los ms de holdms= que se queda quieto tras apretar (0 si no
  llega). Un drag de UN tramo no prueba un fallo que depende del camino (ir a un tope y
  volver sin soltar; Fable, 26-nov-2026), y sin una espera una app Android no lo toma por
  arrastre: medido el 24-dic-2026 en una Tab S6 Lite con una app FMX, input swipe da 29
  movimientos y ninguna pulsacion larga. '' = bien; si no, CAPT-020 (via), CAPT-021
  (holdms) o el rechazo de un punto fuera de su imagen (CAPT-005). }
function CaminoDelArrastre(const AFrame, AVia, AToX, AToY, AHoldMs: string;
  out ACamino: TArray<TPoint>; out AEspera: Integer): string;
// ...y su inversa en una respuesta: los campos de una captura recortada - origin
// (x, y), region "x,y,w,h" (lo que lee ParseRegion) y croppedFrom, el tamano de la
// entera -, los de delphi_desktop y delphi_adb (estaban escritos en los dos; 1.30).
procedure AnotaRecorte(AReturn: TJSONObject; AX, AY, AW, AH, AAnchoOrig, AAltoOrig: Integer);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  Lsp.Base64,   // BytesToBase64: EL codificador de la casa
  Lsp.Imagen,   // EscalaPngBytes y CabeEnLineaBytes: escalar y caber, en memoria
  Lsp.Png,      // TamanoPngBytes: LA cabecera de un PNG, la del nodo tambien
  Lsp.Puertas,  // LeeBytes: la puerta de leer, con LUGARES_DE_UNA_CAPTURA
  Lsp.Capturas, // CapturaConsumible / IsAgentCapture / ConsumeAgentCapture
  Lsp.Files,    // DownloadLinkFor: el enlace, el mismo que da delphi_fetch
  Lsp.Regex,    // GrupoDe: el grupo opcional del frame (EscritorioDelFrame)
  Lsp.Texts,
  System.Math;

const
  // legible: el ancho; el PESO no lo da el ancho (medido el 16-oct-2026: un
  // escritorio de 3440 con un fondo de foto, 972 KB en PNG a 1280)
  INLINE_MAXWIDTH = 1280; // y su peso, INLINE_MAX_BYTES (interface)
  // las capturas nuestras que esperan su descarga por enlace, por carpeta: las
  // mas nuevas que se guardan, y la edad tras la que ya no se espera (2ab-R3)
  CAPTURAS_EN_ESPERA_MAX = 50;
  CAPTURAS_EN_ESPERA_MIN = 60;

type
  TAdjunto = record
    Bytes: TArray<Byte>;
    Mime: string;
  end;

threadvar
  // Por hilo, nunca en un campo: las tools son singletons y el servidor HTTP
  // atiende varias llamadas a la vez.
  TAdjuntos: TArray<TAdjunto>;

procedure ClearAttachedImages;
begin
  TAdjuntos := nil;
end;

procedure AttachImage(const ABytes: TArray<Byte>; const AMime: string);
var
  A: TAdjunto;
begin
  A.Bytes := ABytes;
  A.Mime := AMime;
  TAdjuntos := TAdjuntos + [A];
end;

function WrapWithAttachedImages(const AText: string): TJSONArray;
var
  Item: TJSONObject;
  Lista: TArray<TAdjunto>;
  I: Integer;
begin
  Result := nil;
  Lista := TAdjuntos;
  TAdjuntos := nil;
  if Length(Lista) = 0 then
    Exit;
  Result := TJSONArray.Create;
  Item := TJSONObject.Create;
  Item.AddPair('type', 'text');
  Item.AddPair('text', AText);
  Result.AddElement(Item);
  for I := 0 to High(Lista) do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('type', 'image');
    Item.AddPair('data', BytesToBase64(Lista[I].Bytes));
    Item.AddPair('mimeType', Lista[I].Mime);
    Result.AddElement(Item);
  end;
end;

const
  // EL patron de un frame, para sus dos lectores (FramePoint, EscritorioDelFrame): el
  // de siempre y, opcional, el escritorio detras (D17 de la 1.29.3)
  FRAME_PATRON = '^(\d{1,6})x(\d{1,6})@(\d{1,6})x(\d{1,6})\+(-?\d{1,6})\+(-?\d{1,6})(?:/(\d{1,6})x(\d{1,6}))?$';

function FrameOf(AImgW, AImgH, ASrcW, ASrcH, AOX, AOY: Integer; AEscW: Integer; AEscH: Integer): string;
begin
  Result := Format('%dx%d@%dx%d+%d+%d', [AImgW, AImgH, ASrcW, ASrcH, AOX, AOY]);
  if (AEscW > 0) and (AEscH > 0) then
    Result := Result + Format('/%dx%d', [AEscW, AEscH]);
end;


{ EL que escribe una region "x,y,w,h", la inversa de ParseRegion: la respuesta de un
  recorte (AnotaRecorte), el rechazo de una que no cabe en su frame (FrameRegion) y el
  changedBox de un gesto (Mcp.Tools.Desktop, W23 de la 1.35) }
function RegionComoTexto(AX, AY, AW, AH: Integer): string;
begin
  Result := Format('%d,%d,%d,%d', [AX, AY, AW, AH]);
end;

function TamanoEnTexto(AW, AH: Integer): string;
begin
  Result := Format('%dx%d', [AW, AH]);
end;

function LeeTamanoEnTexto(const ATexto: string; out AW, AH: Integer): Boolean;
var
  P: TArray<string>;
begin
  P := ATexto.Trim.Split(['x']);
  Result := (Length(P) = 2) and TryStrToInt(P[0], AW) and TryStrToInt(P[1], AH) and (AW > 0) and (AH > 0);
end;

{ EL lector de un frame, para sus dos conversores (FramePoint, FrameRegion) y
  el escritorio que lleva detras (EscritorioDelFrame: EW, EH; 0 si no lo lleva).
  Era el unico con EscritorioDelFrame, que leia el patron por su cuenta (D10 de
  los revisores de la 1.33). '' = bien; si no, CAPT-004 }
function LeeFrame(const AFrame: string; out IW, IH, SW, SH, OX, OY, EW, EH: Integer): string;
var
  M: TMatch;
begin
  Result := '';
  IW := 0; IH := 0; SW := 0; SH := 0; OX := 0; OY := 0; EW := 0; EH := 0;
  M := TRegEx.Match(AFrame.Trim, FRAME_PATRON);
  if not M.Success then
    Exit(MsgFmt(SR_CAPTURE_FRAME_BAD_FMT, [AFrame.Trim]));
  IW := StrToInt(M.Groups[1].Value);
  IH := StrToInt(M.Groups[2].Value);
  SW := StrToInt(M.Groups[3].Value);
  SH := StrToInt(M.Groups[4].Value);
  OX := StrToInt(M.Groups[5].Value);
  OY := StrToInt(M.Groups[6].Value);
  // el grupo que no esta, por EL juez de la casa (GrupoDe: vacio si no esta)
  EW := StrToIntDef(GrupoDe(M, 7), 0);
  EH := StrToIntDef(GrupoDe(M, 8), 0);
  if (IW <= 0) or (IH <= 0) or (SW <= 0) or (SH <= 0) then
    Exit(MsgFmt(SR_CAPTURE_FRAME_BAD_FMT, [AFrame.Trim]));
end;

function EscritorioDelFrame(const AFrame: string; out AW, AH: Integer): Boolean;
var
  IW, IH, SW, SH, OX, OY: Integer;
begin
  Result := (LeeFrame(AFrame, IW, IH, SW, SH, OX, OY, AW, AH) = '') and (AW > 0) and (AH > 0);
end;

function TrozoDelFrame(const AFrame: string; out X, Y, W, H, AImagen: Integer): Boolean;
var
  IH, EW, EH: Integer;
begin
  Result := (LeeFrame(AFrame, AImagen, IH, W, H, X, Y, EW, EH) = '') and (EW > 0) and ((W < EW) or (H < EH));
end;

{ UN punto de la imagen de un frame (AV, de 0 a AImagen) en pixeles de lo
  capturado: AOrigen + AV * AFuente / AImagen, con el producto en Int64 (seis
  cifras por seis desbordaban un Integer: D7 de los revisores de la 1.33). EL de
  FramePoint y FrameRegion, que lo escribian seis veces (D10) }
function AlCapturado(AV, AImagen, AFuente, AOrigen: Integer): Integer;
begin
  Result := AOrigen + Round(Int64(AV) * AFuente / AImagen);
end;

function FrameSinRegion(const AFrame, ARegion: string): string;
begin
  Result := '';
  if (AFrame.Trim <> '') and (ARegion.Trim = '') then
    Result := MsgText(SR_CAPTURE_FRAME_SIN_REGION);
end;

function ParseRegion(const ATexto: string; out X, Y, W, H: Integer): Boolean;
var
  P: TArray<string>;
begin
  P := ATexto.Replace(' ', '').Split([',']);
  Result := (Length(P) = 4) and TryStrToInt(P[0], X) and TryStrToInt(P[1], Y) and
    TryStrToInt(P[2], W) and TryStrToInt(P[3], H) and (W > 0) and (H > 0);
end;

function CaminoDelArrastre(const AFrame, AVia, AToX, AToY, AHoldMs: string;
  out ACamino: TArray<TPoint>; out AEspera: Integer): string;
var
  X, Y: Integer;
begin
  ACamino := [];
  AEspera := 0;
  if (AHoldMs.Trim <> '') and (not TryStrToInt(AHoldMs.Trim, AEspera) or (AEspera < 0) or
     (AEspera > StrToInt(ARRASTRE_ESPERA_MAX))) then
    Exit(MsgFmt(SR_CAPTURE_HOLDMS_FMT, [ARRASTRE_ESPERA_MAX]));
  var Puntos: TArray<string> := [];
  if AVia.Trim <> '' then
    Puntos := AVia.Replace(' ', '').TrimRight([';']).Split([';']);
  if Length(Puntos) > StrToInt(ARRASTRE_PUNTOS_MAX) then
    Exit(MsgFmt(SR_CAPTURE_VIA_FMT, [ARRASTRE_PUNTOS_MAX]));
  for var P in Puntos do
  begin
    var XY := P.Split([',']);
    if (Length(XY) <> 2) or not TryStrToInt(XY[0], X) or not TryStrToInt(XY[1], Y) or (X < 0) or (Y < 0) then
      Exit(MsgFmt(SR_CAPTURE_VIA_FMT, [ARRASTRE_PUNTOS_MAX]));
    Result := FramePoint(AFrame, XY[0], XY[1], X, Y);
    if Result <> '' then
      Exit;
    ACamino := ACamino + [Point(X, Y)];
  end;
  Result := FramePoint(AFrame, AToX, AToY, X, Y);
  if Result = '' then
    ACamino := ACamino + [Point(X, Y)];
end;

procedure AnotaRecorte(AReturn: TJSONObject; AX, AY, AW, AH, AAnchoOrig, AAltoOrig: Integer);
begin
  var Origen := TJSONObject.Create;
  Origen.AddPair('x', TJSONNumber.Create(AX));
  Origen.AddPair('y', TJSONNumber.Create(AY));
  AReturn.AddPair('origin', Origen);
  AReturn.AddPair('region', RegionComoTexto(AX, AY, AW, AH));
  AReturn.AddPair('croppedFrom', TamanoEnTexto(AAnchoOrig, AAltoOrig));
end;

function FramePoint(const AFrame, AX, AY: string; out AOutX, AOutY: Integer): string;
var
  IW, IH, SW, SH, OX, OY, EW, EH, X, Y: Integer;
begin
  Result := '';
  AOutX := StrToIntDef(AX.Trim, -1);
  AOutY := StrToIntDef(AY.Trim, -1);
  if AFrame.Trim = '' then
    Exit; // sin frame: pixeles de la captura, el contrato de siempre
  Result := LeeFrame(AFrame, IW, IH, SW, SH, OX, OY, EW, EH);
  if Result <> '' then
    Exit;
  X := AOutX;
  Y := AOutY;
  if (X < 0) or (Y < 0) or (X >= IW) or (Y >= IH) then
    Exit(MsgFmt(SR_CAPTURE_FRAME_OUT_FMT, [AX.Trim, AY.Trim, IW, IH]));
  AOutX := AlCapturado(X, IW, SW, OX);
  AOutY := AlCapturado(Y, IH, SH, OY);
end;

function FrameRegion(const AFrame: string; var X, Y, W, H: Integer): string;
var
  IW, IH, SW, SH, OX, OY, EW, EH, X1, Y1: Integer;
begin
  Result := '';
  if AFrame.Trim = '' then
    Exit; // sin frame: la region en los pixeles de siempre
  Result := LeeFrame(AFrame, IW, IH, SW, SH, OX, OY, EW, EH);
  if Result <> '' then
    Exit;
  // entera dentro de la imagen del frame: una region medida en otro espacio (el del
  // escritorio, como hasta la 1.32) que no cabe se niega en vez de recortar otra cosa; la que
  // cabe no se distingue de una buena, y eso lo dice el CHANGELOG
  // (X > IW - W y no X + W > IW: con un W de diez cifras la suma desbordaba y la
  // region pasaba; D7 de los revisores de la 1.33)
  if (X < 0) or (Y < 0) or (W <= 0) or (H <= 0) or (X > IW - W) or (Y > IH - H) then
    Exit(MsgFmt(SR_CAPTURE_FRAME_REGION_OUT_FMT, [RegionComoTexto(X, Y, W, H), IW, IH]));
  // las dos esquinas, como FramePoint convierte un punto; el ancho, de su diferencia
  X1 := AlCapturado(X + W, IW, SW, OX);
  Y1 := AlCapturado(Y + H, IH, SH, OY);
  X := AlCapturado(X, IW, SW, OX);
  Y := AlCapturado(Y, IH, SH, OY);
  W := Max(1, X1 - X);
  H := Max(1, Y1 - Y);
end;

function AnchoEnLinea(AMaxWidth: Integer): Integer;
begin
  Result := AMaxWidth;
  if Result <= 0 then
    Result := INLINE_MAXWIDTH;
end;

function DeliverCapture(const AToolName, AFile: string; AInline: Boolean;
  AMaxWidth, AOriginX, AOriginY: Integer; ATapScaleX, ATapScaleY: Double;
  AReturn: TJSONObject; const ANotaEnLineaFmt: string;
  const ANotaFrame: string; AEscW: Integer; AEscH: Integer; AYaReducida: Double): Boolean;
var
  Leidos, Bytes: TArray<Byte>;
  Escala: Double;
  MaxW, W, H, W0, H0, SrcW, SrcH: Integer;
  Fallo, FalloLectura, Enlace: string;
  Nuestra: Boolean;

  // El frame de la imagen que el agente va a mirar (IW x IH): cubre la
  // region del fichero en el espacio de tap, desde el origen.
  // el tamano, solo de un fichero que el agente TIENE (su out=) o va a bajar (el
  // enlace): el de una captura nuestra que viajo en linea y se consumio no le
  // dice nada (fila 9 de la revision de mensajes, 1.29.4)
  procedure PonTamano;
  begin
    if FalloLectura = '' then
      AReturn.AddPair('screenshotBytes', TJSONNumber.Create(Length(Leidos)));
  end;

  procedure PonFrame(IW, IH: Integer);
  begin
    if (IW <= 0) or (SrcW <= 0) then
      Exit;
    AReturn.AddPair('frame', FrameOf(IW, IH, SrcW, SrcH, AOriginX, AOriginY, AEscW, AEscH));
    if ANotaFrame <> '' then
      AReturn.AddPair('frameNote', ANotaFrame)
    else
      AReturn.AddPair('frameNote', MsgText(SN_CAPTURE_FRAME_NOTE));
  end;

begin
  Result := False;
  // La ruta de una captura NUESTRA no se ensena nunca: es de nuestra casa
  // (David, 12-oct-2026: "nuestros procesos internos y nuestro temp, los
  // agentes no deben ni olerlo"): cada tool la anunciaba como 'screenshot' y
  // se quitaba aqui (se quedaba con inline=false, 2af de la 1.18.2). Ahora el
  // anuncio lo compone ESTA, para toda tool que capture: la ruta solo si es la
  // del agente (su out=), y su tamano con UN nombre, 'screenshotBytes' (adb
  // decia 'size' y desktop y designer 'screenshotBytes': A20 de la 1.23)
  Nuestra := CapturaConsumible(AFile);
  if not Nuestra then
    AReturn.AddPair('screenshot', AFile);
  // los bytes UNA vez, por la puerta de leer (el out= del agente o su casa de
  // entregables): el tamano y la imagen en linea salen de ellos. Se leian
  // dos veces y sin puerta (1.18.2, 2b)
  Leidos := nil;
  FalloLectura := '';
  try
    Leidos := LeeBytes(AFile, LUGARES_DE_UNA_CAPTURA);
  except
    on E: Exception do
      FalloLectura := E.Message;
  end;
  if not Nuestra then
    PonTamano;
  if not TamanoPngBytes(Leidos, W0, H0) then
  begin
    W0 := 0;
    H0 := 0;
  end;
  SrcW := Round(W0 * ATapScaleX);
  SrcH := Round(H0 * ATapScaleY);
  if AInline and TFile.Exists(AFile) then
  begin
    MaxW := AnchoEnLinea(AMaxWidth);
    // lo que no se dejo leer no se escala: se dice como cualquier fallo
    Fallo := FalloLectura;
    if Fallo = '' then
      Fallo := EscalaPngBytes(Leidos, MaxW, Bytes, Escala, W, H);
    // y que quepa en UNA respuesta (Lsp.Imagen.CabeEnLineaBytes): mismo ancho
    // y alto, asi que el frame y los toques de abajo no cambian
    var Cabe: TArray<Byte> := nil;
    var Mime := '';
    if Fallo = '' then
      Fallo := CabeEnLineaBytes(Bytes, INLINE_MAX_BYTES, Cabe, Mime);
    if Fallo = '' then
    begin
      Escala := Escala * AYaReducida;
      Bytes := Cabe;
      AttachImage(Bytes, Mime);
      PonFrame(W, H);
      // sin inlineImage ni inlineBytes (la imagen ya va adjunta) y la escala a
      // 3 decimales: con 15 acabo en el nombre de una tool, delphi_fetch_372093023255814
      // (fila 9 de la revision de mensajes, 1.29.4)
      AReturn.AddPair('inlineWidth', TJSONNumber.Create(W));
      AReturn.AddPair('inlineHeight', TJSONNumber.Create(H));
      AReturn.AddPair('inlineScale', TJSONNumber.Create(SimpleRoundTo(Escala, -3)));
      // consumida = borrada de verdad: lo dice quien borra (duodecima revision)
      if Nuestra then
        AReturn.AddPair('consumed', TJSONBool.Create(ConsumeAgentCapture(AFile)))
      else if IsAgentCapture(AFile) then
        AReturn.AddPair('consumed', TJSONBool.Create(False)); // no era nuestra: se queda
      var EscalaTexto := FormatFloat('0.000', Escala, TFormatSettings.Invariant);
      // la cola dice que pasa con EL fichero: el temporal nuestro se consumio,
      // el out= del agente se queda (una frase para los dos, 1.20.0, se leia
      // como "perdiste la imagen" con out=)
      var Cola: string;
      if Nuestra then
        Cola := MsgText(SN_CAPTURE_TEMPORAL_CONSUMIDO)
      else
        Cola := MsgText(SN_CAPTURE_OUT_SE_QUEDA);
      if ANotaEnLineaFmt <> '' then
        AReturn.AddPair('inlineNote', MsgFmt(ANotaEnLineaFmt, [EscalaTexto]) + ' ' + Cola)
      else
        AReturn.AddPair('inlineNote', MsgFmt(SN_CAPTURE_INLINE_NOTE_FMT, [EscalaTexto]) + ' ' + Cola);
      Exit(True);
    end;
    // no se pudo escalar: se dice y se entrega como fichero (por stdio, sin
    // enlace, se consume: la rama de abajo)
    AReturn.AddPair('inlineWarning', Fallo);
  end;
  // fichero + enlace listo para copiar: un agente que recompone la ruta a
  // mano se inventa carpetas (hermes, 25-sep-2026)
  Enlace := DownloadLinkFor(AFile);
  // el frame mide una imagen que el agente va a TENER (por el enlace, o la
  // suya de out=); la nuestra sin enlace se consume abajo y no hay que medir
  // (revisor del 2ai)
  if (Enlace <> '') or not Nuestra then
    PonFrame(W0, H0);
  if Enlace <> '' then
  begin
    AReturn.AddPair('download', Enlace);
    if Nuestra then
      PonTamano; // lo que va a bajar
    AReturn.AddPair('downloadNote', MsgText(SN_FETCH_DOWNLOAD));
    if Nuestra then
    begin
      AReturn.AddPair('consumedOnDownload', TJSONBool.Create(True)); // se borra al recogerla
      // las que esperan su descarga no se acumulan: una credencial (tambien
      // de solo lectura) llenaba el disco capturando sin descargar (2ab-R3)
      PurgaCapturasEnEspera(AFile, CAPTURAS_EN_ESPERA_MAX, CAPTURAS_EN_ESPERA_MIN);
    end;
  end
  else if Nuestra then
  begin
    // sin la ruta /files (stdio) una captura nuestra no tiene por donde
    // salir y su ruta no se ensena. Las que se piden asi se niegan antes de
    // capturar (CapturaSinSalidaDenegada); la que llega aqui - la de un
    // gesto, o una en linea que no se pudo escalar - se consume, que no se
    // quede en nuestra casa sin nadie que la recoja, y se dice (2ai)
    AReturn.AddPair('consumed', TJSONBool.Create(ConsumeAgentCapture(AFile)));
    AReturn.AddPair('downloadNote', MsgText(SN_CAPTURE_SIN_ENLACE));
  end;
end;

function CapturaSinSalidaDenegada(AInline: Boolean; const AOut: string): string;
begin
  Result := '';
  if AInline or (AOut.Trim <> '') or GFilesServed then
    Exit;
  Result := MsgText(SR_CAPTURE_SIN_SALIDA);
end;

end.
