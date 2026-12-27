unit Mld.PipeWire;

{ Los OJOS DIRECTOS del nodo de Linux (Q2 de la 1.40): la pantalla en pixeles por el
  flujo de PipeWire que da la sesion ScreenCast de Mutter - la que el nodo ya abria
  para las manos -, en vez de pedir un PNG al portal en cada captura.

  Por que. El portal hace el PNG de la pantalla entera cada vez: con una app de
  colores lisos tarda 0,35 s y con una foto de fondo 2,6 (3440x1440), y un gesto pide
  dos, que ademas hay que volver a leer para compararlas. El primer cuadro del flujo
  llega en 0,14 s en el Fedora 44 y en 0,37 en el Zorin 18, en memoria (medido el
  27-dic-2026). Y el compositor manda un cuadro solo cuando algo cambia: se sabe si
  la pantalla se mueve aun cuando acaba la pausa de un gesto (EsperaCalma).

  libpipewire-0.3.so.0 se abre en ejecucion ([Mld.Dyn]), como lo demas del nodo: donde
  no esta, o el compositor no es Mutter, se sigue con el portal.

  Los formatos de aqui son los de PipeWire (spa/param/format.h, spa/pod/pod.h,
  pipewire/stream.h): sus macros componen un "pod" a mano, y no hay funcion exportada
  que lo haga. }

interface

uses
  Mld.Dyn;

type
  TFlujoDePantalla = class
  private
    FLib: TLibreria;
    FBucle, FContexto, FNucleo, FFlujo: Pointer;
    FGancho: array[0..15] of Pointer; // struct spa_hook: 6 punteros
    FBuffer: Pointer;                 // el del ultimo cuadro: se devuelve al llegar otro
    FAncho, FAlto: Integer;
    FCuadros: Integer;
    FMana: Boolean;                   // el flujo da cuadros: lo dice el compositor
    FUltimo: Int64;                   // cuando llego, en la hora de TStopwatch
    FError: string;
    function Resolver: Boolean;
  public
    destructor Destroy; override;
    { Pide el flujo del nodo ANodo de PipeWire y vuelve sin esperar: el primer cuadro
      lo espera EsperaCuadro, y mientras se pueden preparar las manos. False, con el
      motivo en Error. }
    function Abrir(ANodo: Cardinal): Boolean;
    function EsperaCuadro(AMs: Integer): Boolean;
    { Los pixeles del ultimo cuadro: AAlto filas de AAncho * 4 bytes, en orden B G R x.
      False, con el motivo en Error, si el flujo ya no da cuadros (el escritorio cerro
      la sesion, cambio de monitor): el que quedaba es de ANTES, y no es la pantalla. }
    function Cuadro(out APixeles: TArray<Byte>; out AAncho, AAlto: Integer): Boolean;
    { Tras un gesto: AMinimo ms siempre, y si entonces la pantalla se movio hace menos de
      AQuieta ms, hasta que se calme o hasta ATope. Volver ANTES del minimo cuando la
      pantalla se calmaba perdia la respuesta de la app: el realce del boton es un cambio,
      y lo que contesta llega despues (medido el 27-dic-2026 con una app FMX: de las
      respuestas a 450 y 700 ms no salia ninguna). }
    procedure EsperaCalma(AMinimo, AQuieta, ATope: Integer);
    procedure Cerrar;
    property Ancho: Integer read FAncho;
    property Alto: Integer read FAlto;
    property Error: string read FError;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Mld.Textos;

const
  PIPEWIRE = 'libpipewire-0.3.so.0';
  { pw_direction, y las banderas de pw_stream_connect }
  PW_ENTRADA = 0;
  PW_AUTOCONECTA = 1;
  PW_MAPEA_LOS_BUFFERS = 4;
  { enum pw_stream_state: PW_STREAM_STATE_STREAMING }
  PW_ESTADO_MANA = 3;
  { la version de struct pw_stream_events que se rellena }
  PW_VERSION_EVENTOS = 2;
  { spa_param_type }
  PARAM_ENUM_FORMAT = 3;
  PARAM_FORMAT = 4;
  PARAM_BUFFERS = 5;
  { los tipos de un pod (spa/utils/type.h) }
  POD_ID = 3;
  POD_ENTERO = 4;
  POD_RECTANGULO = 10;
  POD_FRACCION = 11;
  POD_OBJETO = 15;
  POD_ELECCION = 19;
  OBJETO_FORMAT = $40003;
  OBJETO_BUFFERS = $40004;
  ELECCION_RANGO = 1;
  ELECCION_LISTA = 3;
  { las claves de un formato y sus valores (spa/param/format.h, video/raw.h) }
  F_MEDIA_TYPE = 1;
  F_MEDIA_SUBTYPE = 2;
  F_VIDEO_FORMAT = $20001;
  F_VIDEO_SIZE = $20003;
  F_VIDEO_FRAMERATE = $20004;
  MEDIA_VIDEO = 2;
  MEDIA_RAW = 1;
  VIDEO_BGRX = 8;
  VIDEO_BGRA = 12;
  { la propiedad de cuantos buffers, y los que se piden: por defecto, minimo y maximo.
    Sin pedirlo Mutter prepara 16, y cada uno es una pantalla entera (20 MB a 3440x1440) }
  B_CUANTOS = 1;
  BUFFERS: array[0..2] of Cardinal = (3, 2, 4);
  { la cabecera de un pod, la de un objeto, la de una propiedad y la de una eleccion }
  CABECERA_POD = 8;
  CABECERA_OBJETO = 16;
  CABECERA_PROPIEDAD = 8;
  CABECERA_ELECCION = 16;
  { EsperaCalma: cada cuanto mira }
  SONDEO_DE_LA_CALMA = 10;

type
  { struct pw_stream_events }
  TEventosDelFlujo = record
    Version, Hueco: Cardinal;
    Destroy, StateChanged, ControlInfo, IoChanged, ParamChanged, AddBuffer, RemoveBuffer,
      Process, Drained, Command, TriggerDone: Pointer;
  end;
  { struct spa_chunk, spa_data, spa_buffer y pw_buffer }
  PTrozo = ^TTrozo;
  TTrozo = record
    Desde, Bytes: Cardinal;
    Salto, Banderas: Integer;
  end;
  PDatos = ^TDatos;
  TDatos = record
    Tipo, Banderas: Cardinal;
    Fd: Int64;
    MapaDesde, Maximo: Cardinal;
    Datos: PByte;
    Trozo: PTrozo;
  end;
  PSpaBuffer = ^TSpaBuffer;
  TSpaBuffer = record
    CuantosMetas, CuantosDatos: Cardinal;
    Metas: Pointer;
    Datos: PDatos;
  end;
  PPwBuffer = ^TPwBuffer;
  TPwBuffer = record
    Buffer: PSpaBuffer;
    DeQuien: Pointer;
    Tam, Pedido, Hora: UInt64;
  end;

var
  PwInit: procedure(AArgc, AArgv: Pointer); cdecl;
  PwBucleNuevo: function(ANombre: MarshaledAString; AProps: Pointer): Pointer; cdecl;
  PwBucleDe: function(ABucle: Pointer): Pointer; cdecl;
  PwBucleArranca: function(ABucle: Pointer): Integer; cdecl;
  PwBuclePara: procedure(ABucle: Pointer); cdecl;
  PwBucleCierra: procedure(ABucle: Pointer); cdecl;
  PwBucleAbre: procedure(ABucle: Pointer); cdecl;
  PwBucleEspera: function(ABucle: Pointer; ASegundos: Integer): Integer; cdecl;
  PwBucleAvisa: procedure(ABucle: Pointer; AEsperaAcuse: ByteBool); cdecl;
  PwBucleDestruye: procedure(ABucle: Pointer); cdecl;
  PwContextoNuevo: function(ABucle, AProps: Pointer; ATam: NativeUInt): Pointer; cdecl;
  PwContextoDestruye: procedure(AContexto: Pointer); cdecl;
  PwContextoConecta: function(AContexto, AProps: Pointer; ATam: NativeUInt): Pointer; cdecl;
  PwNucleoCierra: function(ANucleo: Pointer): Integer; cdecl;
  PwPropiedades: function(ATexto: MarshaledAString): Pointer; cdecl;
  PwFlujoNuevo: function(ANucleo: Pointer; ANombre: MarshaledAString; AProps: Pointer): Pointer; cdecl;
  PwFlujoOye: procedure(AFlujo, AGancho, AEventos, ADato: Pointer); cdecl;
  PwFlujoConecta: function(AFlujo: Pointer; ASentido, ANodo, ABanderas: Cardinal;
    AParams: Pointer; ACuantos: Cardinal): Integer; cdecl;
  PwFlujoSaca: function(AFlujo: Pointer): PPwBuffer; cdecl;
  PwFlujoDevuelve: function(AFlujo: Pointer; ABuffer: PPwBuffer): Integer; cdecl;
  PwFlujoDestruye: procedure(AFlujo: Pointer); cdecl;
  PwFlujoActualiza: function(AFlujo, AParams: Pointer; ACuantos: Cardinal): Integer; cdecl;
  // PipeWire guarda el puntero mientras vive el flujo
  GEventos: TEventosDelFlujo;

{ --------------------------------------------------------- los pods que se piden }

procedure Pon(var APod: TArray<Byte>; const AValores: array of Cardinal);
var
  Desde: Integer;
begin
  Desde := Length(APod);
  SetLength(APod, Desde + Length(AValores) * SizeOf(Cardinal));
  Move(AValores[0], APod[Desde], Length(AValores) * SizeOf(Cardinal));
  // cada propiedad, alineada a 8 (el relleno, a cero: lo pone SetLength)
  SetLength(APod, (Length(APod) + 7) and not 7);
end;

{ spa_format_video_raw_build a mano: video en crudo, cuatro bytes por pixel en orden
  B G R (lo que da Mutter en memoria), del tamano y el ritmo que quiera quien lo da. }
function PodDelFormato: TArray<Byte>;
const
  RECT = 2 * SizeOf(Cardinal);
begin
  Result := nil;
  Pon(Result, [0, POD_OBJETO, OBJETO_FORMAT, PARAM_ENUM_FORMAT]);
  Pon(Result, [F_MEDIA_TYPE, 0, 4, POD_ID, MEDIA_VIDEO]);
  Pon(Result, [F_MEDIA_SUBTYPE, 0, 4, POD_ID, MEDIA_RAW]);
  // una eleccion: el valor por defecto y despues los que valen
  Pon(Result, [F_VIDEO_FORMAT, 0, CABECERA_ELECCION + 3 * 4, POD_ELECCION, ELECCION_LISTA, 0, 4, POD_ID,
    VIDEO_BGRX, VIDEO_BGRX, VIDEO_BGRA]);
  Pon(Result, [F_VIDEO_SIZE, 0, CABECERA_ELECCION + 3 * RECT, POD_ELECCION, ELECCION_RANGO, 0, RECT,
    POD_RECTANGULO, 1920, 1080, 1, 1, 32767, 32767]);
  Pon(Result, [F_VIDEO_FRAMERATE, 0, CABECERA_ELECCION + 3 * RECT, POD_ELECCION, ELECCION_RANGO, 0, RECT,
    POD_FRACCION, 0, 1, 0, 1, 1000, 1]);
  PCardinal(@Result[0])^ := Length(Result) - CABECERA_POD;
end;

{ Cuantos buffers, en el mismo formato }
function PodDeLosBuffers: TArray<Byte>;
begin
  Result := nil;
  Pon(Result, [0, POD_OBJETO, OBJETO_BUFFERS, PARAM_BUFFERS]);
  Pon(Result, [B_CUANTOS, 0, CABECERA_ELECCION + 3 * 4, POD_ELECCION, ELECCION_RANGO, 0, 4, POD_ENTERO,
    BUFFERS[0], BUFFERS[1], BUFFERS[2]]);
  PCardinal(@Result[0])^ := Length(Result) - CABECERA_POD;
end;

{ ------------------------------------------- lo que llama PipeWire, en SU hilo }

{ Un estado nuevo: si da cuadros o no, y el error, que despierta a quien espera. }
procedure AlCambiarElEstado(AYo: Pointer; AAntes, AAhora: Integer; AError: MarshaledAString); cdecl;
begin
  TFlujoDePantalla(AYo).FMana := AAhora = PW_ESTADO_MANA;
  if AError = nil then
    Exit;
  TFlujoDePantalla(AYo).FError := string(UTF8String(AError));
  PwBucleAvisa(TFlujoDePantalla(AYo).FBucle, False);
end;

{ PipeWire se lleva un buffer (otro formato, o el flujo que se acaba): si es el que se
  guardaba, deja de valer. }
procedure AlQuitarUnBuffer(AYo: Pointer; ABuffer: PPwBuffer); cdecl;
begin
  if TFlujoDePantalla(AYo).FBuffer = ABuffer then
    TFlujoDePantalla(AYo).FBuffer := nil;
end;

{ El formato que se acordo: de el, el tamano; y se contesta con cuantos buffers. Un
  objeto es una lista de propiedades (clave, banderas y un pod), cada una alineada a 8. }
procedure AlCambiarElFormato(AYo: Pointer; AId: Cardinal; APod: PByte); cdecl;
var
  P, Fin, Valor: PByte;
  Tam: Cardinal;
  Pod: TArray<Byte>;
  Params: array[0..0] of Pointer;
begin
  if (AId <> PARAM_FORMAT) or (APod = nil) then
    Exit;
  Fin := APod + CABECERA_POD + PCardinal(APod)^;
  P := APod + CABECERA_OBJETO;
  while P + CABECERA_PROPIEDAD + CABECERA_POD <= Fin do
  begin
    Tam := PCardinal(P + 8)^;
    Valor := P + CABECERA_PROPIEDAD + CABECERA_POD;
    if PCardinal(P + 12)^ = POD_ELECCION then
      Inc(Valor, CABECERA_ELECCION);
    if PCardinal(P)^ = F_VIDEO_SIZE then
    begin
      TFlujoDePantalla(AYo).FAncho := PInteger(Valor)^;
      TFlujoDePantalla(AYo).FAlto := PInteger(Valor + 4)^;
    end;
    Inc(P, CABECERA_PROPIEDAD + CABECERA_POD + ((Tam + 7) and not Cardinal(7)));
  end;
  Pod := PodDeLosBuffers;
  Params[0] := @Pod[0];
  PwFlujoActualiza(TFlujoDePantalla(AYo).FFlujo, @Params[0], 1);
end;

{ Hay cuadro: se queda el ultimo, sin copiarlo, y se devuelve el de antes. Uno sin
  pixeles (solo mueve el cursor) no cuenta. }
procedure AlLlegarCuadro(AYo: Pointer); cdecl;
var
  Yo: TFlujoDePantalla;
  B: PPwBuffer;
begin
  Yo := TFlujoDePantalla(AYo);
  repeat
    B := PwFlujoSaca(Yo.FFlujo);
    if B = nil then
      Break;
    if (B^.Buffer^.CuantosDatos = 0) or (B^.Buffer^.Datos^.Datos = nil) or (B^.Buffer^.Datos^.Trozo^.Bytes = 0) then
    begin
      PwFlujoDevuelve(Yo.FFlujo, B);
      Continue;
    end;
    if Yo.FBuffer <> nil then
      PwFlujoDevuelve(Yo.FFlujo, Yo.FBuffer);
    Yo.FBuffer := B;
    Inc(Yo.FCuadros);
    Yo.FUltimo := TStopwatch.GetTimeStamp;
  until False;
  PwBucleAvisa(Yo.FBucle, False);
end;


{ ------------------------------------------------------------ TFlujoDePantalla }

destructor TFlujoDePantalla.Destroy;
begin
  Cerrar;
  FLib.Free;
  inherited;
end;

procedure TFlujoDePantalla.Cerrar;
begin
  if FBucle = nil then
    Exit;
  PwBuclePara(FBucle); // sin su hilo, nadie mas toca nada
  if FFlujo <> nil then
    PwFlujoDestruye(FFlujo);
  if FNucleo <> nil then
    PwNucleoCierra(FNucleo);
  if FContexto <> nil then
    PwContextoDestruye(FContexto);
  PwBucleDestruye(FBucle);
  FBucle := nil;
  FContexto := nil;
  FNucleo := nil;
  FFlujo := nil;
  FBuffer := nil;
end;

function TFlujoDePantalla.Resolver: Boolean;

  function Uno(const ASimbolo: string; out ADir: Pointer): Boolean;
  begin
    Result := FLib.SimboloOMotivo(ASimbolo, ADir, FError);
  end;

begin
  Result :=
    Uno('pw_init', Pointer(@PwInit)) and
    Uno('pw_thread_loop_new', Pointer(@PwBucleNuevo)) and
    Uno('pw_thread_loop_get_loop', Pointer(@PwBucleDe)) and
    Uno('pw_thread_loop_start', Pointer(@PwBucleArranca)) and
    Uno('pw_thread_loop_stop', Pointer(@PwBuclePara)) and
    Uno('pw_thread_loop_lock', Pointer(@PwBucleCierra)) and
    Uno('pw_thread_loop_unlock', Pointer(@PwBucleAbre)) and
    Uno('pw_thread_loop_timed_wait', Pointer(@PwBucleEspera)) and
    Uno('pw_thread_loop_signal', Pointer(@PwBucleAvisa)) and
    Uno('pw_thread_loop_destroy', Pointer(@PwBucleDestruye)) and
    Uno('pw_context_new', Pointer(@PwContextoNuevo)) and
    Uno('pw_context_destroy', Pointer(@PwContextoDestruye)) and
    Uno('pw_context_connect', Pointer(@PwContextoConecta)) and
    Uno('pw_core_disconnect', Pointer(@PwNucleoCierra)) and
    Uno('pw_properties_new_string', Pointer(@PwPropiedades)) and
    Uno('pw_stream_new', Pointer(@PwFlujoNuevo)) and
    Uno('pw_stream_add_listener', Pointer(@PwFlujoOye)) and
    Uno('pw_stream_connect', Pointer(@PwFlujoConecta)) and
    Uno('pw_stream_dequeue_buffer', Pointer(@PwFlujoSaca)) and
    Uno('pw_stream_queue_buffer', Pointer(@PwFlujoDevuelve)) and
    Uno('pw_stream_update_params', Pointer(@PwFlujoActualiza)) and
    Uno('pw_stream_destroy', Pointer(@PwFlujoDestruye));
end;

function TFlujoDePantalla.Abrir(ANodo: Cardinal): Boolean;
var
  Pod: TArray<Byte>;
  Params: array[0..0] of Pointer;
  Rc: Integer;
begin
  Result := False;
  FError := '';
  if FLib = nil then
    FLib := TLibreria.Create;
  if not FLib.Abrir(PIPEWIRE) then
  begin
    FError := MsgFmt(SF_NODE_NO_HAY_LIB_FMT, ['libpipewire', FLib.Error]);
    Exit;
  end;
  if not Resolver then
    Exit;
  IsMultiThread := True; // sus avisos llegan en un hilo que no creo la RTL
  PwInit(nil, nil);
  FBucle := PwBucleNuevo('mcp-ojos', nil);
  if FBucle = nil then
  begin
    FError := MsgFmt(SF_NODE_PIPEWIRE_PASO_FMT, ['pw_thread_loop_new']);
    Exit;
  end;
  FContexto := PwContextoNuevo(PwBucleDe(FBucle), nil, 0);
  if (FContexto = nil) or (PwBucleArranca(FBucle) < 0) then
  begin
    FError := MsgFmt(SF_NODE_PIPEWIRE_PASO_FMT, ['pw_context_new']);
    Exit;
  end;
  PwBucleCierra(FBucle);
  try
    FNucleo := PwContextoConecta(FContexto, nil, 0);
    if FNucleo = nil then
    begin
      FError := MsgFmt(SF_NODE_PIPEWIRE_PASO_FMT, ['pw_context_connect']);
      Exit;
    end;
    FFlujo := PwFlujoNuevo(FNucleo, 'mcp-ojos',
      PwPropiedades('media.type=Video media.category=Capture media.role=Screen'));
    if FFlujo = nil then
    begin
      FError := MsgFmt(SF_NODE_PIPEWIRE_PASO_FMT, ['pw_stream_new']);
      Exit;
    end;
    FillChar(GEventos, SizeOf(GEventos), 0);
    GEventos.Version := PW_VERSION_EVENTOS;
    GEventos.StateChanged := @AlCambiarElEstado;
    GEventos.ParamChanged := @AlCambiarElFormato;
    GEventos.RemoveBuffer := @AlQuitarUnBuffer;
    GEventos.Process := @AlLlegarCuadro;
    PwFlujoOye(FFlujo, @FGancho[0], @GEventos, Self);
    Pod := PodDelFormato;
    Params[0] := @Pod[0];
    Rc := PwFlujoConecta(FFlujo, PW_ENTRADA, ANodo, PW_AUTOCONECTA or PW_MAPEA_LOS_BUFFERS, @Params[0], 1);
    Result := Rc >= 0;
    if not Result then
      FError := MsgFmt(SF_NODE_PIPEWIRE_PASO_FMT, ['pw_stream_connect']);
  finally
    PwBucleAbre(FBucle);
  end;
end;

function TFlujoDePantalla.EsperaCuadro(AMs: Integer): Boolean;
var
  Reloj: TStopwatch;
begin
  Reloj := TStopwatch.StartNew;
  PwBucleCierra(FBucle);
  try
    while (FCuadros = 0) and (FError = '') and (Reloj.ElapsedMilliseconds < AMs) do
      PwBucleEspera(FBucle, 1); // en segundos; un aviso la despierta en el acto
    Result := FCuadros > 0;
  finally
    PwBucleAbre(FBucle);
  end;
  if not Result and (FError = '') then
    FError := MsgFmt(SF_NODE_PIPEWIRE_SIN_CUADRO_FMT, [AMs]);
end;

function TFlujoDePantalla.Cuadro(out APixeles: TArray<Byte>; out AAncho, AAlto: Integer): Boolean;
var
  D: PDatos;
  Fila, Linea: Integer;
  Origen: PByte;
begin
  APixeles := nil;
  PwBucleCierra(FBucle);
  try
    AAncho := FAncho;
    AAlto := FAlto;
    Result := FMana and (FError = '') and (FBuffer <> nil) and (FAncho > 0) and (FAlto > 0);
    if not Result then
    begin
      if FError = '' then
        FError := MsgText(SF_NODE_PIPEWIRE_CORTADO);
      Exit;
    end;
    D := PPwBuffer(FBuffer)^.Buffer^.Datos;
    Linea := FAncho * 4;
    Result := (D^.Trozo^.Salto >= Linea) and
      (Int64(D^.Trozo^.Desde) + Int64(D^.Trozo^.Salto) * (FAlto - 1) + Linea <= D^.Maximo);
    if not Result then
    begin
      FError := MsgText(SF_NODE_PIPEWIRE_CORTADO);
      Exit;
    end;
    SetLength(APixeles, FAlto * Linea);
    Origen := D^.Datos + D^.Trozo^.Desde;
    if D^.Trozo^.Salto = Linea then
      Move(Origen^, APixeles[0], Length(APixeles))
    else
      for Fila := 0 to FAlto - 1 do
        Move((Origen + NativeInt(Fila) * D^.Trozo^.Salto)^, APixeles[NativeInt(Fila) * Linea], Linea);
  finally
    PwBucleAbre(FBucle);
  end;
end;

procedure TFlujoDePantalla.EsperaCalma(AMinimo, AQuieta, ATope: Integer);
var
  Reloj: TStopwatch;
  Ultimo: Int64;
begin
  Reloj := TStopwatch.StartNew;
  Sleep(AMinimo);
  while Reloj.ElapsedMilliseconds < ATope do
  begin
    PwBucleCierra(FBucle);
    try
      Ultimo := FUltimo;
    finally
      PwBucleAbre(FBucle);
    end;
    if (TStopwatch.GetTimeStamp - Ultimo) * 1000 div TStopwatch.Frequency >= AQuieta then
      Exit;
    Sleep(SONDEO_DE_LA_CALMA);
  end;
end;

end.
