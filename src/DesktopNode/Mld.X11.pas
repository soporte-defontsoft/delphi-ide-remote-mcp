unit Mld.X11;

{ Los OJOS: enumerar las ventanas del escritorio por X11, cargando libX11 en
  ejecucion (ver [Mld.Dyn]). Sustituye a xdotool - una dependencia menos que
  instalar en la maquina destino.

  Dos lecciones del campo (18-sep) van incrustadas aqui:
   - PAServer NO hereda DISPLAY ni XAUTHORITY, asi que el nodo se las pone
     solo: las de la sesion grafica, por su juez (Mld.Sesion).
   - Los dialogos de una aplicacion FMX son ventanas SIN NOMBRE. Buscarlas por
     titulo NO las encuentra: hay que enumerar por PROCESO. Por eso se lee
     _NET_WM_PID de cada ventana. }

interface

uses
  Mld.Dyn;

type
  TVentana = record
    Id: NativeUInt;
    Titulo: string;
    Pid: Cardinal;
    X, Y, Ancho, Alto: Integer;
    Visible: Boolean;
    // la ventana que lleva el titulo: la propia, o -bajo Mutter, donde la de
    // primer nivel es el MARCO- el cliente de dentro. A ella va _NET_ACTIVE_WINDOW
    Cliente: NativeUInt;
    // override_redirect: el gestor de ventanas NO la gestiona (ni la apila ni la activa)
    SinGestor: Boolean;
  end;

  TOjos = class
  private
    FLib: TLibreria;
    FDisp: Pointer;
    FError: string;
    function Resolver: Boolean;
    procedure PrepararEntorno;
    { Hasta AMax enteros (CARDINAL, formato 32) de la propiedad ANombre de
      AVentana; vacio si no la tiene. Los lee LeerPid y el marco de GTK. }
    function Cardinales(AVentana: NativeUInt; const ANombre: string; AMax: Integer): TArray<Cardinal>;
    { ...los mismos de una propiedad de otro tipo (WINDOW, para _NET_ACTIVE_WINDOW) }
    function Valores32(AVentana: NativeUInt; const ANombre: string; AMax: Integer;
      ATipo: NativeUInt): TArray<Cardinal>;
    function LeerPid(AVentana: NativeUInt): Cardinal;
    function LeerTitulo(AVentana: NativeUInt): string;
  public
    constructor Create;
    destructor Destroy; override;
    function Abrir: Boolean;
    { Las ventanas PRINCIPALES: las hijas de la raiz que se ven y tienen
      nombre, con titulo y PID propios o -si no los llevan: bajo Mutter el
      marco y el cliente son ventanas distintas- los del primer descendiente
      que los tenga. Es la lista que viaja con cada captura (24-sep-2026).
      Coordenadas de X11, relativas a la raiz. }
    function Principales(out AVentanas: TArray<TVentana>): Boolean;
    { El tamano de la raiz de X11: con el de la captura da el factor para
      pasar un rectangulo de X11 a pixeles de la imagen (bajo Xwayland la
      raiz no mide lo que el monitor: 5504x2304 frente a 3440x1440, medido). }
    function TamanoRaiz(out AAncho, AAlto: Integer): Boolean;
    { SUBE una ventana de la lista al frente y le da el foco, por el gestor de
      ventanas: la peticion _NET_ACTIVE_WINDOW de EWMH, como paginador (fuente 2).
      Lo que diga despues _NET_ACTIVE_WINDOW de la raiz es el juez: True solo si
      el gestor la activo. Una ventana nativa de Wayland no esta en la lista. Una
      ventana de Wayland de otro tapaba la de la app y window= ensenaba lo suyo
      (sesion de Opus en la VM, 30-nov-2026). }
    function Subir(const AVentana: TVentana): Boolean;
    { Cual de ALista (la de Principales) tiene el foco, o -1: la ventana activa que publica
      el gestor, por la de primer nivel que la lleva dentro y, si esa no esta en la lista,
      por su titulo (una app FMX en GNOME: la que Mutter gestiona es otra que la que lleva el
      dibujo; lo mismo que hace Subir) }
    function ConFoco(const ALista: TArray<TVentana>): Integer;
    { Lo que publica el gestor en la raiz (EWMH): la ventana activa (0 si ninguna)
      y las que gestiona en su orden de apilado, de abajo arriba }
    function Activa: Cardinal;
    function Apiladas: TArray<Cardinal>;
    { Por que no hay ojos, en palabras que el AGENTE pueda repetirle al
      operador para que abra sesion grafica. }
    function Diagnostico: string;
    property Error: string read FError;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Posix.Stdlib,
  Mld.Sesion,
  Mld.Textos; // EL detector de sesion, el mismo que usa el lanzador

const
  IsViewable = 2;
  X_INPUT_ONLY = 2; // class de XWindowAttributes: recibe el raton y no se pinta (X.h)
  XA_CARDINAL = 6;
  XA_WINDOW = 33;
  { un XClientMessageEvent (Xlib.h) }
  X_CLIENT_MESSAGE = 33;
  X_SUBSTRUCTURE_NOTIFY_MASK = 1 shl 19;
  X_SUBSTRUCTURE_REDIRECT_MASK = 1 shl 20;
  { _NET_ACTIVE_WINDOW: la peticion viene de un paginador (EWMH, "source indication") }
  EWMH_FUENTE_PAGINADOR = 2;
  { las pausas de una mano: aqui, el sondeo del juez de Subir, el mismo que el
    de Windows (Mld.Win.Subir) }
  {$I NodeMano.inc}

type
  TXWindowAttributes = record
    X, Y, Ancho, Alto: Integer;
    BorderWidth, Depth: Integer;
    Visual: Pointer;
    Root: NativeUInt;
    Clase, BitGravity, WinGravity, BackingStore: Integer;
    BackingPlanes, BackingPixel: NativeUInt;
    SaveUnder: Integer;
    Colormap: NativeUInt;
    MapInstalled, MapState: Integer;
    AllEventMasks, YourEventMask, DoNotPropagateMask: NativeInt;
    OverrideRedirect: Integer;
    Screen: Pointer;
  end;

  TXOpenDisplay = function(ANombre: MarshaledAString): Pointer; cdecl;
  TXCloseDisplay = function(ADisp: Pointer): Integer; cdecl;
  TXDefaultRootWindow = function(ADisp: Pointer): NativeUInt; cdecl;
  TXQueryTree = function(ADisp: Pointer; AVent: NativeUInt;
    out ARaiz, APadre: NativeUInt; out AHijos: PNativeUInt;
    out ANum: Cardinal): Integer; cdecl;
  TXGetWindowAttributes = function(ADisp: Pointer; AVent: NativeUInt;
    out AAtrib: TXWindowAttributes): Integer; cdecl;
  TXFetchName = function(ADisp: Pointer; AVent: NativeUInt;
    out ANombre: MarshaledAString): Integer; cdecl;
  TXFree = function(ADato: Pointer): Integer; cdecl;
  TXInternAtom = function(ADisp: Pointer; ANombre: MarshaledAString;
    ASoloSiExiste: Integer): NativeUInt; cdecl;
  TXGetWindowProperty = function(ADisp: Pointer; AVent: NativeUInt;
    APropiedad: NativeUInt; ADesde, ALargo: NativeInt; ABorrar: Integer;
    ATipoPedido: NativeUInt; out ATipoReal: NativeUInt; out AFormato: Integer;
    out ANum, ARestan: NativeUInt; out ADatos: Pointer): Integer; cdecl;
  TXSendEvent = function(ADisp: Pointer; AVent: NativeUInt; APropagar: Integer;
    AMascara: NativeInt; AEvento: Pointer): Integer; cdecl;
  TXFlush = function(ADisp: Pointer): Integer; cdecl;
  TXErrorHandler = function(ADisp, AEvento: Pointer): Integer; cdecl;
  TXSetErrorHandler = function(AManejador: TXErrorHandler): Pointer; cdecl;

var
  XOpenDisplay: TXOpenDisplay;
  XCloseDisplay: TXCloseDisplay;
  XDefaultRootWindow: TXDefaultRootWindow;
  XQueryTree: TXQueryTree;
  XGetWindowAttributes: TXGetWindowAttributes;
  XFetchName: TXFetchName;
  XFree: TXFree;
  XInternAtom: TXInternAtom;
  XGetWindowProperty: TXGetWindowProperty;
  XSendEvent: TXSendEvent;
  XFlush: TXFlush;
  XSetErrorHandler: TXSetErrorHandler;

{ Un error del servidor X (BadWindow) no es el fin del nodo: el manejador de Xlib acaba el
  PROGRAMA con codigo 1, y una ventana que se cierra entre el arbol y sus atributos es lo
  normal tras un clic que cierra un dialogo o un globo de ayuda (cuatro toques reales en
  el Fedora, DESK-028, con la lista de antes del clic; reproducido el 27-dic-2026). La
  llamada que fallo ya lo dice con lo que devuelve, y quien la hizo lo mira. }
function ErrorDeX(ADisp, AEvento: Pointer): Integer; cdecl;
begin
  Result := 0;
end;

function Texto(A: MarshaledAString): string;
begin
  if A = nil then
    Result := ''
  else
    Result := string(UTF8String(A));
end;

function Cadena(const S: string): UTF8String;
begin
  Result := UTF8String(S);
end;

constructor TOjos.Create;
begin
  inherited Create;
  FLib := TLibreria.Create;
end;

destructor TOjos.Destroy;
begin
  if (FDisp <> nil) and Assigned(XCloseDisplay) then
    XCloseDisplay(FDisp);
  FLib.Free;
  inherited;
end;

function TOjos.Resolver: Boolean;

  function Uno(const ASimbolo: string; out ADir: Pointer): Boolean;
  begin
    Result := FLib.SimboloOMotivo(ASimbolo, ADir, FError);
  end;

begin
  Result :=
    Uno('XOpenDisplay', Pointer(@XOpenDisplay)) and
    Uno('XCloseDisplay', Pointer(@XCloseDisplay)) and
    Uno('XDefaultRootWindow', Pointer(@XDefaultRootWindow)) and
    Uno('XQueryTree', Pointer(@XQueryTree)) and
    Uno('XGetWindowAttributes', Pointer(@XGetWindowAttributes)) and
    Uno('XFetchName', Pointer(@XFetchName)) and
    Uno('XFree', Pointer(@XFree)) and
    Uno('XInternAtom', Pointer(@XInternAtom)) and
    Uno('XGetWindowProperty', Pointer(@XGetWindowProperty)) and
    Uno('XSendEvent', Pointer(@XSendEvent)) and
    Uno('XFlush', Pointer(@XFlush)) and
    Uno('XSetErrorHandler', Pointer(@XSetErrorHandler));
end;

procedure TOjos.PrepararEntorno;
var
  S: TSesionGrafica;
begin
  if (GetEnvironmentVariable('DISPLAY') <> '') and (GetEnvironmentVariable('XAUTHORITY') <> '') then
    Exit;
  S := SesionGrafica;
  var SinAutorizacion := GetEnvironmentVariable('XAUTHORITY') = '';
  // LA regla, la del lanzador (Mld.Sesion): el X de ESTE usuario (no siempre es
  // :0, un xrdp es :10) y su autorizacion; sin el de su sesion no se adivina
  // ninguno (aqui se ponia ':0': N6 del cierre de la 1.32.0), y XOpenDisplay
  // falla con su diagnostico
  CompletaEntornoX(S);
  if SinAutorizacion and (S.NoPudeMirar <> '') then
    FError := MsgFmt(SF_NODE_NO_PUDE_MIRAR_FMT, [RuntimeDelUsuario, S.NoPudeMirar]);
end;

function TOjos.Abrir: Boolean;
begin
  FError := '';
  if not FLib.Abierta then
    if not FLib.Abrir('libX11.so.6') then
    begin
      FError := MsgFmt(SF_NODE_NO_HAY_LIB_FMT, ['libX11', FLib.Error]);
      Exit(False);
    end;
  if not Resolver then
    Exit(False);
  XSetErrorHandler(ErrorDeX);
  PrepararEntorno;
  FDisp := XOpenDisplay(nil);
  Result := FDisp <> nil;
  { El motivo en palabras del catalogo y nada mas: el DISPLAY y la ruta del
    XAUTHORITY que el nodo se puso a si mismo (PrepararEntorno) son su fontaneria,
    y viajaban en un texto a mano al agente, que no puede hacer nada con ellos (B2
    de la 1.31) }
  if not Result then
    FError := Diagnostico;
end;

{ El titulo como lo pone la aplicacion: _NET_WM_NAME (EWMH), en UTF-8; y si no
  lo lleva, WM_NAME (ICCCM), que es Latin-1. Se leia solo WM_NAME y como UTF-8:
  una 'o' con tilde salia '?' (medido en Plasma, 4-nov-2026, con el puente de
  Xwayland de KDE) y un window= con acentos no encontraba su ventana. }
function TOjos.LeerTitulo(AVentana: NativeUInt): string;
var
  P: MarshaledAString;
  Atomo, Utf8, TipoReal, Num, Restan: NativeUInt;
  Formato: Integer;
  Datos: Pointer;
  N: UTF8String;
  Bytes: RawByteString;
begin
  Result := '';
  N := Cadena('_NET_WM_NAME');
  Atomo := XInternAtom(FDisp, MarshaledAString(PAnsiChar(N)), 1);
  N := Cadena('UTF8_STRING');
  Utf8 := XInternAtom(FDisp, MarshaledAString(PAnsiChar(N)), 1);
  if (Atomo <> 0) and (Utf8 <> 0) then
  begin
    Datos := nil;
    // 1024 de 32 bits: 4 KB, mas que cualquier titulo
    if (XGetWindowProperty(FDisp, AVentana, Atomo, 0, 1024, 0, Utf8,
         TipoReal, Formato, Num, Restan, Datos) = 0) and (Datos <> nil) then
    begin
      if (TipoReal = Utf8) and (Formato = 8) and (Num > 0) then
      begin
        SetString(Bytes, PAnsiChar(Datos), Num);
        SetCodePage(Bytes, CP_UTF8, False);
        Result := string(Bytes);
      end;
      XFree(Datos);
    end;
    if Result <> '' then
      Exit;
  end;
  P := nil;
  if (XFetchName(FDisp, AVentana, P) <> 0) and (P <> nil) then
  begin
    Bytes := RawByteString(PAnsiChar(P));
    SetCodePage(Bytes, 28591, False); // ISO-8859-1, el STRING de ICCCM
    Result := string(Bytes);
    XFree(P);
  end;
end;

function TOjos.Cardinales(AVentana: NativeUInt; const ANombre: string; AMax: Integer): TArray<Cardinal>;
begin
  Result := Valores32(AVentana, ANombre, AMax, XA_CARDINAL);
end;

function TOjos.Valores32(AVentana: NativeUInt; const ANombre: string; AMax: Integer;
  ATipo: NativeUInt): TArray<Cardinal>;
var
  Atomo, TipoReal, Num, Restan: NativeUInt;
  Formato, I: Integer;
  Datos: Pointer;
  N: UTF8String;
begin
  Result := nil;
  N := Cadena(ANombre);
  Atomo := XInternAtom(FDisp, MarshaledAString(PAnsiChar(N)), 1);
  if Atomo = 0 then
    Exit;
  Datos := nil;
  if XGetWindowProperty(FDisp, AVentana, Atomo, 0, AMax, 0, ATipo,
       TipoReal, Formato, Num, Restan, Datos) <> 0 then
    Exit;
  if Datos <> nil then
  try
    { el formato 32 llega como long de C: 8 bytes por valor en Linux64 }
    if Formato = 32 then
      for I := 0 to Integer(Num) - 1 do
      begin
        if I >= AMax then
          Break;
        Result := Result + [Cardinal(PNativeUInt(PByte(Datos) + I * SizeOf(NativeUInt))^)];
      end;
  finally
    XFree(Datos);
  end;
end;

function TOjos.LeerPid(AVentana: NativeUInt): Cardinal;
begin
  var C := Cardinales(AVentana, '_NET_WM_PID', 1);
  if Length(C) = 1 then
    Result := C[0]
  else
    Result := 0;
end;

function TOjos.TamanoRaiz(out AAncho, AAlto: Integer): Boolean;
var
  At: TXWindowAttributes;
begin
  AAncho := 0;
  AAlto := 0;
  Result := False;
  if FDisp = nil then
    Exit;
  FillChar(At, SizeOf(At), 0);
  if XGetWindowAttributes(FDisp, XDefaultRootWindow(FDisp), At) = 0 then
    Exit;
  AAncho := At.Ancho;
  AAlto := At.Alto;
  Result := (AAncho > 0) and (AAlto > 0);
end;

function TOjos.Principales(out AVentanas: TArray<TVentana>): Boolean;
var
  Raiz, Padre: NativeUInt;
  Hijos, P: PNativeUInt;
  Num, I: Cardinal;
  At: TXWindowAttributes;
  V: TVentana;

  { Titulo y PID del primer descendiente que los tenga (pocos niveles: un
    marco lleva dentro al cliente, no un arbol). }
  procedure Completar(AVentana: NativeUInt; var AV: TVentana; ANivel: Integer);
  var
    R, Pa: NativeUInt;
    H, Q: PNativeUInt;
    N, K: Cardinal;
  begin
    if (ANivel > 4) or ((AV.Titulo <> '') and (AV.Pid <> 0)) then
      Exit;
    H := nil;
    N := 0;
    if XQueryTree(FDisp, AVentana, R, Pa, H, N) = 0 then
      Exit;
    if H = nil then
      Exit;
    try
      Q := H;
      for K := 1 to N do
      begin
        if AV.Titulo = '' then
        begin
          AV.Titulo := LeerTitulo(Q^);
          if AV.Titulo <> '' then
            AV.Cliente := Q^;
        end;
        if AV.Pid = 0 then
          AV.Pid := LeerPid(Q^);
        Completar(Q^, AV, ANivel + 1);
        if (AV.Titulo <> '') and (AV.Pid <> 0) then
          Break;
        Inc(Q);
      end;
    finally
      XFree(H);
    end;
  end;

begin
  AVentanas := nil;
  FError := '';
  if FDisp = nil then
  begin
    FError := MsgText(SF_NODE_SIN_CONEXION_X11);
    Exit(False);
  end;
  Hijos := nil;
  Num := 0;
  if XQueryTree(FDisp, XDefaultRootWindow(FDisp), Raiz, Padre, Hijos, Num) = 0 then
  begin
    FError := MsgText(SF_NODE_NO_LEER_ARBOL_X11);
    Exit(False);
  end;
  if Hijos <> nil then
  try
    P := Hijos;
    for I := 1 to Num do
    begin
      FillChar(At, SizeOf(At), 0);
      if (XGetWindowAttributes(FDisp, P^, At) <> 0) and
         (At.MapState = IsViewable) and (At.Ancho > 1) and (At.Alto > 1) then
      begin
        V := Default(TVentana);
        V.Id := P^;
        V.X := At.X;
        V.Y := At.Y;
        V.Ancho := At.Ancho;
        V.Alto := At.Alto;
        V.Visible := True;
        V.SinGestor := At.OverrideRedirect <> 0;
        V.Titulo := LeerTitulo(P^);
        if V.Titulo <> '' then
          V.Cliente := P^;
        V.Pid := LeerPid(P^);
        Completar(P^, V, 0);
        { Una ventana que se dibuja su propio marco (GTK con CSD: una app FMX
          en GNOME) lleva su sombra DENTRO de la ventana X11, y no se ve: el
          rectangulo salia 25 px mas grande por cada lado (medido el
          5-nov-2026 en el Fedora con GNOME). GTK dice cuanto mide en
          _GTK_FRAME_EXTENTS (izquierda, derecha, arriba, abajo), el juez:
          se resta para dar el rectangulo VISIBLE. }
        var Marco := Cardinales(P^, '_GTK_FRAME_EXTENTS', 4);
        if Length(Marco) = 4 then
        begin
          Inc(V.X, Marco[0]);
          Inc(V.Y, Marco[2]);
          Dec(V.Ancho, Marco[0] + Marco[1]);
          Dec(V.Alto, Marco[2] + Marco[3]);
        end
        { ...y la que NO se lo dibuja lleva el marco del gestor de ventanas
          por FUERA: KWin en Plasma Wayland no reparenta, y la barra de titulo
          no es de la ventana X11 - el rectangulo salia 35 px mas bajo (medido
          el 9-nov-2026 en el Fedora 45 con Plasma, P15 de la 1.29.1). El
          gestor lo declara en _NET_FRAME_EXTENTS de la propia ventana
          (izquierda, derecha, arriba, abajo), el juez de EWMH: se suma. En
          GNOME la ventana de primer nivel es el marco de Mutter, que no la
          lleva: nada que sumar, y una con CSD ya salio arriba. }
        else
        begin
          var Borde := Cardinales(P^, '_NET_FRAME_EXTENTS', 4);
          if Length(Borde) = 4 then
          begin
            Dec(V.X, Borde[0]);
            Dec(V.Y, Borde[2]);
            Inc(V.Ancho, Borde[0] + Borde[1]);
            Inc(V.Alto, Borde[2] + Borde[3]);
          end;
        end;
        { Una ventana TRANSPARENTE del todo no se ve aunque X11 la de por
          visible: el puente de video de Xwayland en Plasma
          (xwaylandvideobridge) salia en la lista, 800x450 en medio de la
          pantalla, y en la captura no habia nada (medido el 5-nov-2026 en el
          Fedora con Plasma). Lo dice la propia ventana en
          _NET_WM_WINDOW_OPACITY (0 = transparente, $FFFFFFFF = opaca), el
          juez que aplica el compositor; sin ella, opaca. Gemela de las
          encapotadas de Windows (DWMWA_CLOAKED, Mld.Win). }
        var Opacidad := Cardinales(P^, '_NET_WM_WINDOW_OPACITY', 1);
        var Transparente := (Length(Opacidad) = 1) and (Opacidad[0] = 0);
        { Sin nombre no es una ventana para quien mira (un menu, un tooltip).
          Y la ventana GUARDIA de Mutter lleva nombre ("mutter guard window",
          medido 24-sep) pero no se ve: es de SOLO ENTRADA, y eso lo dice el
          servidor X. Se la reconocia por tapar la raiz entera, y con escala en el
          escritorio no la tapa: salia en cada lista del Fedora (28-dic-2026) }
        if (V.Titulo <> '') and not Transparente and (At.Clase <> X_INPUT_ONLY) then
          AVentanas := AVentanas + [V];
      end;
      Inc(P);
    end;
  finally
    XFree(Hijos);
  end;
  Result := True;
end;

function TOjos.Activa: Cardinal;
begin
  Result := 0;
  if FDisp = nil then
    Exit;
  var A := Valores32(XDefaultRootWindow(FDisp), '_NET_ACTIVE_WINDOW', 1, XA_WINDOW);
  if Length(A) = 1 then
    Result := A[0];
end;

function TOjos.ConFoco(const ALista: TArray<TVentana>): Integer;
var
  Arriba, Raiz, Padre: NativeUInt;
  Hijos: PNativeUInt;
  Num: Cardinal;
begin
  Result := -1;
  var A: NativeUInt := Activa;
  if A = 0 then
    Exit;
  Arriba := A;
  for var Nivel := 1 to 8 do
  begin
    Hijos := nil;
    if XQueryTree(FDisp, Arriba, Raiz, Padre, Hijos, Num) = 0 then
      Break;
    if Hijos <> nil then
      XFree(Hijos);
    if (Padre = 0) or (Padre = Raiz) then
      Break;
    Arriba := Padre;
  end;
  for var I := 0 to High(ALista) do
    if (ALista[I].Id = Arriba) or (ALista[I].Id = A) or (ALista[I].Cliente = A) then
      Exit(I);
  var Titulo := LeerTitulo(A);
  if Titulo <> '' then
    // de abajo arriba: la ultima es la que se ve
    for var I := High(ALista) downto 0 do
      if ALista[I].Titulo = Titulo then
        Exit(I);
end;

function TOjos.Apiladas: TArray<Cardinal>;
begin
  Result := nil;
  if FDisp <> nil then
    Result := Valores32(XDefaultRootWindow(FDisp), '_NET_CLIENT_LIST_STACKING', 1024, XA_WINDOW);
end;

function TOjos.Subir(const AVentana: TVentana): Boolean;
var
  Ev: array[0..23] of NativeInt; // un XEvent: 24 long de C
  Cliente, Atomo: NativeUInt;
  N: UTF8String;
begin
  Result := False;
  FError := '';
  if FDisp = nil then
  begin
    FError := MsgText(SF_NODE_SIN_CONEXION_X11);
    Exit;
  end;
  Cliente := AVentana.Cliente;
  if Cliente = 0 then
    Cliente := AVentana.Id;
  { La que GESTIONA el gestor no es siempre la de la lista: una app FMX en GNOME
    (Xwayland) lleva su titulo en una ventana X11 y Mutter gestiona y publica la
    de primer nivel que crea GTK, con el mismo titulo (medido el 30-nov-2026: la
    peticion a la de FMX subio la otra, y _NET_ACTIVE_WINDOW dijo la otra). Se le
    pide a la de la lista del gestor (_NET_CLIENT_LIST_STACKING) con ese titulo,
    la de mas arriba si hay varias; sin ninguna, a la de la lista. }
  for var W in Apiladas do
    if (W <> 0) and (LeerTitulo(W) = AVentana.Titulo) then
      Cliente := W;
  N := Cadena('_NET_ACTIVE_WINDOW');
  Atomo := XInternAtom(FDisp, MarshaledAString(PAnsiChar(N)), 0);
  // XClientMessageEvent en LP64: type (int), serial, send_event (Bool), display,
  // window, message_type, format (int) y data.l[5], cada uno en su long
  FillChar(Ev, SizeOf(Ev), 0);
  PInteger(@Ev[0])^ := X_CLIENT_MESSAGE;
  PInteger(@Ev[2])^ := 1;
  Ev[3] := NativeInt(FDisp);
  Ev[4] := NativeInt(Cliente);
  Ev[5] := NativeInt(Atomo);
  PInteger(@Ev[6])^ := 32;
  Ev[7] := EWMH_FUENTE_PAGINADOR; // data.l[0]; l[1] = 0, CurrentTime; l[2] = 0
  if XSendEvent(FDisp, XDefaultRootWindow(FDisp), 0,
       X_SUBSTRUCTURE_REDIRECT_MASK or X_SUBSTRUCTURE_NOTIFY_MASK, @Ev[0]) = 0 then
  begin
    FError := MsgText(SF_NODE_X11_NO_ENVIO);
    Exit;
  end;
  XFlush(FDisp);
  // el juez: la ventana activa que publica el gestor en la raiz, cuando la activa
  for var I := 1 to SONDEOS_DE_LA_SUBIDA do
  begin
    Sleep(SONDEO_DE_LA_SUBIDA);
    var Activa := Valores32(XDefaultRootWindow(FDisp), '_NET_ACTIVE_WINDOW', 1, XA_WINDOW);
    if (Length(Activa) = 1) and ((Activa[0] = Cliente) or (Activa[0] = AVentana.Id)) then
      Exit(True);
  end;
  FError := MsgText(SF_NODE_GESTOR_NO_LA_ACTIVO);
end;

function TOjos.Diagnostico: string;
var
  S: TSesionGrafica;
begin
  S := SesionGrafica;
  if not S.Hay then
    Exit(S.Motivo);
  if S.NoPudeMirar <> '' then
    Exit(MsgFmt(SF_NODE_NO_PUDE_MIRAR_FMT, [RuntimeDelUsuario, S.NoPudeMirar]));
  // la autorizacion la dice la sesion (su juez); se miraba solo la de mutter,
  // y en Plasma, que tiene la suya (xauth_*), se decia que no habia ninguna
  if (S.WaylandDisplay <> '') and (S.Xauthority = '') then
    Exit(MsgText(SF_NODE_XWAYLAND_SIN_AUTORIZACION));
  Result := MsgText(SF_NODE_SESION_SIN_CONECTAR);
end;

end.
