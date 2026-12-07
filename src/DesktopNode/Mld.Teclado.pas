unit Mld.Teclado;

{ EL MAPA DE TECLADO del escritorio: que tecla hay que pulsar para que salga
  un caracter, preguntandoselo a quien lo sabe.

  Un codigo evdev es una POSICION del teclado, no un caracter. El nodo tecleaba
  con una tabla fija de teclado AMERICANO, y en un escritorio en espanol la
  tecla 12 no es '-' sino la comilla: "1015-14" salia "1015'14" y el nodo
  contestaba que lo habia escrito bien (medido contra el Fedora de David el
  2026-09-21). El teclado numerico, que parecia la salida barata, tampoco
  vale: el teclado virtual de libei no entrega esas teclas y el caracter se
  PIERDE sin aviso (medido el mismo dia).

  Lo que si vale: el propio canal de entrada (libei) entrega el mapa de
  teclado del escritorio como texto XKB, y libxkbcommon -que esta en todo
  escritorio Wayland, porque el compositor depende de ella- sabe leerlo. Se
  recorre una vez y se apunta, para cada caracter, la tecla y el NIVEL en que
  aparece: 0 = sola, 1 = con Mayusculas, 2 = con AltGr, 3 = con las dos.

  Nada se instala en el destino: las dos librerias se abren en caliente, como
  el resto del nodo, y si alguna falta el nodo sigue con la tabla de siempre. }

interface

uses
  System.Generics.Collections,
  Mld.Dyn;

type
  TPulsacion = record
    Codigo: Cardinal;  // evdev (el keycode de XKB menos 8)
    Nivel: Integer;    // 0 sola, 1 Mayus, 2 AltGr, 3 Mayus+AltGr
  end;

  { Lo que da cada tecla SOLA (nivel 0) en UNA distribucion del teclado: codigo
    evdev -> su nombre XKB (j, Return, dead_acute...) y su keysym. }
  TNivel0 = record
    Nombre: TDictionary<Cardinal, string>;
    Simbolo: TDictionary<Cardinal, Cardinal>;
  end;

  TMapaTeclado = class
  private
    FLib: TLibreria;
    FTeclas: TDictionary<Cardinal, TPulsacion>; // por punto de codigo Unicode
    FMuertas: TDictionary<Cardinal, TPulsacion>; // por keysym XKB de tecla MUERTA (dead_acute...)
    FSimboloDe: TDictionary<Cardinal, Cardinal>; // punto de codigo -> su keysym en el mapa
    // lo que da cada tecla SOLA en cada distribucion de la lista del usuario, en su
    // orden: [0] la primera, la de NombreDe y del texto que se teclea
    FNivel0: TArray<TNivel0>;
    // xkb_keysym_from_name (opcional): el juez de un nombre XKB que no es el canonico
    // (Page_Down es el keysym de Next; Cargar lo resuelve, nil si la libreria no lo tiene)
    FDeNombre: Pointer;
    // lo que COMPONE el escritorio con una muerta y otra tecla, por punto de codigo: lo
    // dice su tabla de composicion (AprendeLoQueCompone); FConTabla, si se pudo leer
    FCompuestas: TDictionary<Cardinal, TArray<TPulsacion>>;
    FConTabla: Boolean;
    FError: string;
    FDistribucion: string;
    { LO QUE COMPONE ESTE ESCRITORIO con sus teclas muertas, preguntado a su tabla de
      composicion (la del locale de la sesion, la que usa al teclear una persona):
      muerta + espacio ("^" en un teclado espanol, que no lo tiene de otra forma) y
      muerta + cada caracter del mapa ("a" con su tilde). Medido el 10-nov-2026 en el
      Fedora de David: muerta + espacio da ^ y ` con el circunflejo y el grave, pero ' y
      " con la aguda y la dieresis - lo dice la tabla, no Unicode (C10 de
      cierre-final-1-29-1). Sin tabla, DESCOMPOSICION (Secuencia). AUnicode: el
      xkb_keysym_to_utf32 ya resuelto en Cargar }
    procedure AprendeLoQueCompone(ACtx: Pointer; AUnicode: Pointer);
  public
    constructor Create;
    destructor Destroy; override;
    { ATexto: el mapa XKB tal como lo entrega el escritorio (acabado en #0). }
    function Cargar(ATexto: Pointer): Boolean;
    { Las pulsaciones que dan un caracter: una si el teclado lo tiene directo,
      DOS si sale por tecla muerta (la muerta y luego la base: "´" + "i" =
      "í"), como lo teclea una persona en un teclado espanol. False si no
      hay forma. Medido: hasta el 2026-09-22 "í" se rechazaba en el layout
      Spanish, que la tiene por tecla muerta (informe de Hermes). }
    function Secuencia(ACaracter: Cardinal; out APulsaciones: TArray<TPulsacion>): Boolean;
    function Cuantas: Integer;
    function CuantasMuertas: Integer;
    { Lo que da la tecla del codigo evdev ACodigo SOLA en este escritorio, por su
      nombre XKB (j, Return, comma, dead_acute...); '' si el mapa no la tiene. Para
      decir que tecla fue la de un `key`: el 18-nov-2026 un agente pulso el 36
      creyendo que era Enter (36 es el Return de X11, evdev + 8) y escribio dos J
      (D22 de la 1.29.3). }
    function NombreDe(ACodigo: Cardinal): string;
    { La inversa de NombreDe: el codigo evdev de la tecla que da SOLA el simbolo
      que la tool llama ANombre (escape, enter, f4, a... los mismos que en Windows),
      sin mayusculas; False si el mapa no la tiene. Para un `key` por NOMBRE en
      Linux (DK de la 1.29.4): buscando Alt+F4 un agente pulso Alt+111, que era
      Delete, y Alt+3, un 2. Donde esta cada tecla lo dice el escritorio. }
    function CodigoDe(const ANombre: string; out ACodigo: Cardinal): Boolean;
    property Distribucion: string read FDistribucion;
    property Error: string read FError;
  end;

implementation

uses
  System.SysUtils,
  Mld.Textos;

const
  XKB_FORMATO_TEXTO_V1 = 1;
  { el keycode de XKB es el codigo evdev mas 8 (estaba escrito siete veces en Cargar) }
  XKB_MAS_EVDEV = 8;
  { los nombres de tecla de la tool cuyo simbolo XKB se llama de otra forma; los
    demas son el suyo sin mayusculas (Escape, BackSpace, F4, a) }
  { ...y los alias que el nodo de Windows acepta (Mld.Win.TeclaPorNombre: esc,
    return, win, back): en Linux daban NODE-011 (revisor del paisaje de la 1.30).
    La tabla unica de nombres y alias para los dos nodos es N2 de plan-1-31 }
  NOMBRE_XKB: array[0..10, 0..1] of string = (('enter', 'Return'), ('super', 'Super_L'),
    ('alt', 'Alt_L'), ('ctrl', 'Control_L'), ('shift', 'Shift_L'), ('pageup', 'Prior'),
    ('pagedown', 'Next'), ('esc', 'Escape'), ('return', 'Return'), ('win', 'Super_L'),
    ('back', 'BackSpace'));
  { xkb_keysym_flags: XKB_KEYSYM_CASE_INSENSITIVE (xkbcommon.h) }
  XKB_KEYSYM_SIN_MAYUSCULAS = 1;

type
  TXkbCtxNuevo = function(AFlags: Integer): Pointer; cdecl;
  TXkbCtxUnref = procedure(ACtx: Pointer); cdecl;
  TXkbMapaDeTexto = function(ACtx: Pointer; ATexto: Pointer;
    AFormato, AFlags: Integer): Pointer; cdecl;
  TXkbMapaUnref = procedure(AMapa: Pointer); cdecl;
  TXkbMapaCodigo = function(AMapa: Pointer): Cardinal; cdecl;
  TXkbNiveles = function(AMapa: Pointer; ATecla, ADistrib: Cardinal): Cardinal; cdecl;
  TXkbSimbolos = function(AMapa: Pointer; ATecla, ADistrib, ANivel: Cardinal;
    out ASimbolos: PCardinal): Integer; cdecl;
  TXkbAUnicode = function(ASimbolo: Cardinal): Cardinal; cdecl;
  TXkbNombreDistrib = function(AMapa: Pointer; AIdx: Cardinal): MarshaledAString; cdecl;
  // xkb_keymap_num_layouts: cuantas distribuciones tiene el mapa ("ru,us" = 2)
  TXkbCuantasDistrib = function(AMapa: Pointer): Cardinal; cdecl;
  // xkb_keysym_get_name: el nombre de un keysym (ASCII: j, Return, ntilde); su largo o -1
  TXkbNombreSimbolo = function(ASimbolo: Cardinal; ABuffer: Pointer; ATam: NativeUInt): Integer; cdecl;
  // xkb_keysym_from_name: el keysym de un nombre XKB, canonico o no (Page_Down = Next); 0 si no existe
  TXkbSimboloDeNombre = function(ANombre: MarshaledAString; AFlags: Integer): Cardinal; cdecl;
  // el API de composicion de libxkbcommon (xkbcommon-compose.h, desde la 0.5)
  TXkbTablaDeLocale = function(ACtx: Pointer; ALocale: MarshaledAString; AFlags: Integer): Pointer; cdecl;
  TXkbTablaUnref = procedure(ATabla: Pointer); cdecl;
  TXkbEstadoNuevo = function(ATabla: Pointer; AFlags: Integer): Pointer; cdecl;
  TXkbEstadoUnref = procedure(AEstado: Pointer); cdecl;
  TXkbEstadoDa = function(AEstado: Pointer; ASimbolo: Cardinal): Integer; cdecl;
  TXkbEstadoReinicia = procedure(AEstado: Pointer); cdecl;
  TXkbEstadoComoVa = function(AEstado: Pointer): Integer; cdecl;
  TXkbEstadoSimbolo = function(AEstado: Pointer): Cardinal; cdecl;

const
  { Keysyms XKB de las teclas muertas (xkbcommon-keysyms.h). }
  XKB_DEAD_MIN = $FE50;
  XKB_DEAD_MAX = $FE5D;
  { xkb_compose_status: XKB_COMPOSE_COMPOSED (xkbcommon-compose.h) }
  XKB_COMPOSE_COMPOSED = 2;

  { Signo diacritico combinante (Unicode) -> keysym de la tecla muerta que lo
    pone. }
  DIACRITICOS: array[0..12] of array[0..1] of Cardinal = (
    ($0300, $FE50),  // grave
    ($0301, $FE51),  // agudo (acute)
    ($0302, $FE52),  // circunflejo
    ($0303, $FE53),  // virgulilla (tilde)
    ($0304, $FE54),  // macron
    ($0306, $FE55),  // breve
    ($0307, $FE56),  // punto superior
    ($0308, $FE57),  // dieresis
    ($030A, $FE58),  // anillo
    ($030B, $FE59),  // doble agudo
    ($030C, $FE5A),  // caron
    ($0327, $FE5B),  // cedilla
    ($0328, $FE5C)); // ogonek

  { Caracter precompuesto -> letra base + diacritico combinante. Latin-1
    Supplement y Latin Extended-A (U+00C0..U+017F), 161 filas GENERADAS de
    la descomposicion canonica de Unicode (unicodedata, Python), no
    escritas a mano: (precompuesto, base, combinante). Solo cuando el escritorio no
    deja leer su tabla de composicion (AprendeLoQueCompone): ella es el juez, y esta
    tabla nuestra, deuda declarada que solo encoge (C10 de cierre-final-1-29-1). Partida
    en lineas: dcc no lee una de mas de 1023 caracteres (F2069), y la unidad se
    compilaba de su .dcu hasta que cambio. }
  DESCOMPOSICION: array[0..160] of array[0..2] of Cardinal = (
    (192, 65, $0300), (193, 65, $0301), (194, 65, $0302), (195, 65, $0303), (196, 65, $0308), (197, 65, $030A), (199, 67, $0327), (200, 69, $0300), (201, 69, $0301), (202, 69, $0302),
    (203, 69, $0308), (204, 73, $0300), (205, 73, $0301), (206, 73, $0302), (207, 73, $0308), (209, 78, $0303), (210, 79, $0300), (211, 79, $0301), (212, 79, $0302), (213, 79, $0303),
    (214, 79, $0308), (217, 85, $0300), (218, 85, $0301), (219, 85, $0302), (220, 85, $0308), (221, 89, $0301), (224, 97, $0300), (225, 97, $0301), (226, 97, $0302), (227, 97, $0303),
    (228, 97, $0308), (229, 97, $030A), (231, 99, $0327), (232, 101, $0300), (233, 101, $0301), (234, 101, $0302), (235, 101, $0308), (236, 105, $0300), (237, 105, $0301), (238, 105, $0302),
    (239, 105, $0308), (241, 110, $0303), (242, 111, $0300), (243, 111, $0301), (244, 111, $0302), (245, 111, $0303), (246, 111, $0308), (249, 117, $0300), (250, 117, $0301), (251, 117, $0302),
    (252, 117, $0308), (253, 121, $0301), (255, 121, $0308), (256, 65, $0304), (257, 97, $0304), (258, 65, $0306), (259, 97, $0306), (260, 65, $0328), (261, 97, $0328), (262, 67, $0301),
    (263, 99, $0301), (264, 67, $0302), (265, 99, $0302), (266, 67, $0307), (267, 99, $0307), (268, 67, $030C), (269, 99, $030C), (270, 68, $030C), (271, 100, $030C), (274, 69, $0304),
    (275, 101, $0304), (276, 69, $0306), (277, 101, $0306), (278, 69, $0307), (279, 101, $0307), (280, 69, $0328), (281, 101, $0328), (282, 69, $030C), (283, 101, $030C), (284, 71, $0302),
    (285, 103, $0302), (286, 71, $0306), (287, 103, $0306), (288, 71, $0307), (289, 103, $0307), (290, 71, $0327), (291, 103, $0327), (292, 72, $0302), (293, 104, $0302), (296, 73, $0303),
    (297, 105, $0303), (298, 73, $0304), (299, 105, $0304), (300, 73, $0306), (301, 105, $0306), (302, 73, $0328), (303, 105, $0328), (304, 73, $0307), (308, 74, $0302), (309, 106, $0302),
    (310, 75, $0327), (311, 107, $0327), (313, 76, $0301), (314, 108, $0301), (315, 76, $0327), (316, 108, $0327), (317, 76, $030C), (318, 108, $030C), (323, 78, $0301), (324, 110, $0301),
    (325, 78, $0327), (326, 110, $0327), (327, 78, $030C), (328, 110, $030C), (332, 79, $0304), (333, 111, $0304), (334, 79, $0306), (335, 111, $0306), (336, 79, $030B), (337, 111, $030B),
    (340, 82, $0301), (341, 114, $0301), (342, 82, $0327), (343, 114, $0327), (344, 82, $030C), (345, 114, $030C), (346, 83, $0301), (347, 115, $0301), (348, 83, $0302), (349, 115, $0302),
    (350, 83, $0327), (351, 115, $0327), (352, 83, $030C), (353, 115, $030C), (354, 84, $0327), (355, 116, $0327), (356, 84, $030C), (357, 116, $030C), (360, 85, $0303), (361, 117, $0303),
    (362, 85, $0304), (363, 117, $0304), (364, 85, $0306), (365, 117, $0306), (366, 85, $030A), (367, 117, $030A), (368, 85, $030B), (369, 117, $030B), (370, 85, $0328), (371, 117, $0328),
    (372, 87, $0302), (373, 119, $0302), (374, 89, $0302), (375, 121, $0302), (376, 89, $0308), (377, 90, $0301), (378, 122, $0301), (379, 90, $0307), (380, 122, $0307), (381, 90, $030C),
    (382, 122, $030C));

constructor TMapaTeclado.Create;
begin
  inherited Create;
  FLib := TLibreria.Create;
  FTeclas := TDictionary<Cardinal, TPulsacion>.Create;
  FMuertas := TDictionary<Cardinal, TPulsacion>.Create;
  FSimboloDe := TDictionary<Cardinal, Cardinal>.Create;
  FNivel0 := nil;
  FCompuestas := TDictionary<Cardinal, TArray<TPulsacion>>.Create;
end;

{ Suelta lo de cada distribucion (Cargar lo rehace). }
procedure SueltaNivel0(var ANivel0: TArray<TNivel0>);
begin
  for var D in ANivel0 do
  begin
    D.Nombre.Free;
    D.Simbolo.Free;
  end;
  ANivel0 := nil;
end;

destructor TMapaTeclado.Destroy;
begin
  FCompuestas.Free;
  SueltaNivel0(FNivel0);
  FSimboloDe.Free;
  FMuertas.Free;
  FTeclas.Free;
  FLib.Free;
  inherited;
end;

function TMapaTeclado.CuantasMuertas: Integer;
begin
  Result := FMuertas.Count;
end;

function TMapaTeclado.Secuencia(ACaracter: Cardinal;
  out APulsaciones: TArray<TPulsacion>): Boolean;
var
  Directa, Muerta, Base: TPulsacion;
  I, J: Integer;
  Combinante, Keysym: Cardinal;
begin
  APulsaciones := nil;
  if FTeclas.TryGetValue(ACaracter, Directa) then
  begin
    APulsaciones := [Directa];
    Exit(True);
  end;
  // lo que compone ESTE escritorio, si su tabla se pudo leer: ella manda, y lo que no
  // compone no sale de otra forma (con otra tabla, la muerta y la letra de Unicode
  // dan otro caracter: la aguda y la c, una c con cedilla en un portugues)
  if FConTabla then
    Exit(FCompuestas.TryGetValue(ACaracter, APulsaciones));
  Result := False;
  if FMuertas.Count = 0 then
    Exit;
  for I := Low(DESCOMPOSICION) to High(DESCOMPOSICION) do
    if DESCOMPOSICION[I][0] = ACaracter then
    begin
      Combinante := DESCOMPOSICION[I][2];
      Keysym := 0;
      for J := Low(DIACRITICOS) to High(DIACRITICOS) do
        if DIACRITICOS[J][0] = Combinante then
          Keysym := DIACRITICOS[J][1];
      if (Keysym <> 0) and FMuertas.TryGetValue(Keysym, Muerta) and
         FTeclas.TryGetValue(DESCOMPOSICION[I][1], Base) then
      begin
        APulsaciones := [Muerta, Base];
        Exit(True);
      end;
      Exit;
    end;
end;

function TMapaTeclado.Cuantas: Integer;
begin
  Result := FTeclas.Count;
end;

function TMapaTeclado.NombreDe(ACodigo: Cardinal): string;
begin
  if (Length(FNivel0) = 0) or not FNivel0[0].Nombre.TryGetValue(ACodigo, Result) then
    Result := '';
end;

function TMapaTeclado.CodigoDe(const ANombre: string; out ACodigo: Cardinal): Boolean;
var
  Xkb: string;
begin
  Xkb := ANombre;
  for var I := Low(NOMBRE_XKB) to High(NOMBRE_XKB) do
    if SameText(ANombre, NOMBRE_XKB[I, 0]) then
      Xkb := NOMBRE_XKB[I, 1];
  Result := False;
  ACodigo := 0;
  // Un nombre XKB que no es el CANONICO del keysym: xkb_keysym_get_name da Next y
  // el agente escribe Page_Down, que es el mismo keysym (NODE-011 en el Fedora,
  // 30-nov-2026). Lo dice libxkbcommon, el juez, y se busca la tecla por el keysym;
  // solo cuando el nombre no casa, asi que lo que ya casaba no cambia.
  var Ks: Cardinal := 0;
  if FDeNombre <> nil then
  begin
    var NombreA: UTF8String := UTF8String(Xkb);
    Ks := TXkbSimboloDeNombre(FDeNombre)(MarshaledAString(NombreA), 0);
    if Ks = 0 then
      Ks := TXkbSimboloDeNombre(FDeNombre)(MarshaledAString(NombreA), XKB_KEYSYM_SIN_MAYUSCULAS);
  end;
  // Distribucion a distribucion, en el orden de la lista del usuario: la primera,
  // y solo si no la tiene, las otras. Con "ru,us" la tecla de la s da ы en la
  // primera y s en la segunda, y un key ctrl+s contestaba NODE-010 (N2 del cierre
  // de la 1.32.0, medido en el Zorin el 7-dic-2026): un atajo es esa TECLA, y la
  // aplicacion lo casa por la distribucion que lo tenga. La de codigo mas bajo si
  // el simbolo esta en varias teclas: la misma cada vez
  for var D in FNivel0 do
  begin
    for var Par in D.Nombre do
      if SameText(Par.Value, Xkb) and (not Result or (Par.Key < ACodigo)) then
      begin
        ACodigo := Par.Key;
        Result := True;
      end;
    if Result then
      Exit;
    if Ks <> 0 then
      for var Par in D.Simbolo do
        if (Par.Value = Ks) and (not Result or (Par.Key < ACodigo)) then
        begin
          ACodigo := Par.Key;
          Result := True;
        end;
    if Result then
      Exit;
  end;
end;

procedure TMapaTeclado.AprendeLoQueCompone(ACtx: Pointer; AUnicode: Pointer);
var
  TablaDeLocale: TXkbTablaDeLocale;
  TablaUnref: TXkbTablaUnref;
  EstadoNuevo: TXkbEstadoNuevo;
  EstadoUnref: TXkbEstadoUnref;
  Da: TXkbEstadoDa;
  Reinicia: TXkbEstadoReinicia;
  ComoVa: TXkbEstadoComoVa;
  Simbolo: TXkbEstadoSimbolo;
  Tabla, Estado, Dir: Pointer;
  Motivo, Locale: string;

  function Uno(const ANombre: string): Boolean;
  begin
    Result := FLib.SimboloOMotivo(ANombre, Dir, Motivo);
  end;

begin
  // sin el API (una libxkbcommon anterior a la 0.5) no se sabe: queda DESCOMPOSICION
  if not Uno('xkb_compose_table_new_from_locale') then Exit;
  TablaDeLocale := TXkbTablaDeLocale(Dir);
  if not Uno('xkb_compose_table_unref') then Exit;
  TablaUnref := TXkbTablaUnref(Dir);
  if not Uno('xkb_compose_state_new') then Exit;
  EstadoNuevo := TXkbEstadoNuevo(Dir);
  if not Uno('xkb_compose_state_unref') then Exit;
  EstadoUnref := TXkbEstadoUnref(Dir);
  if not Uno('xkb_compose_state_feed') then Exit;
  Da := TXkbEstadoDa(Dir);
  if not Uno('xkb_compose_state_reset') then Exit;
  Reinicia := TXkbEstadoReinicia(Dir);
  if not Uno('xkb_compose_state_get_status') then Exit;
  ComoVa := TXkbEstadoComoVa(Dir);
  if not Uno('xkb_compose_state_get_one_sym') then Exit;
  Simbolo := TXkbEstadoSimbolo(Dir);
  // el locale de la sesion, en el orden en que lo mira libxkbcommon
  Locale := GetEnvironmentVariable('LC_ALL');
  if Locale = '' then
    Locale := GetEnvironmentVariable('LC_CTYPE');
  if Locale = '' then
    Locale := GetEnvironmentVariable('LANG');
  if Locale = '' then
    Locale := 'C';
  Tabla := TablaDeLocale(ACtx, MarshaledAString(UTF8String(Locale)), 0);
  if Tabla = nil then
    Exit;
  try
    Estado := EstadoNuevo(Tabla, 0);
    if Estado = nil then
      Exit;
    try
      for var Muerta in FMuertas do
        for var Base in FTeclas do
        begin
          var SimboloBase: Cardinal;
          if not FSimboloDe.TryGetValue(Base.Key, SimboloBase) then
            Continue;
          Reinicia(Estado);
          Da(Estado, Muerta.Key);
          Da(Estado, SimboloBase);
          if ComoVa(Estado) <> XKB_COMPOSE_COMPOSED then
            Continue;
          var Car := TXkbAUnicode(AUnicode)(Simbolo(Estado));
          // (uno que da varios simbolos no tiene uno solo: 0, y se salta)
          if (Car >= 32) and (Car <> 127) and not FTeclas.ContainsKey(Car) and
             not FCompuestas.ContainsKey(Car) then
            FCompuestas.Add(Car, [Muerta.Value, Base.Value]);
        end;
      // juez solo si compone algo: una tabla vacia (un locale sin la suya, el "C" de un
      // servicio sin LANG) dejaria sin tildes a quien las tenia por DESCOMPOSICION
      FConTabla := FCompuestas.Count > 0;
    finally
      EstadoUnref(Estado);
    end;
  finally
    TablaUnref(Tabla);
  end;
end;

function TMapaTeclado.Cargar(ATexto: Pointer): Boolean;
var
  CtxNuevo: TXkbCtxNuevo;
  CtxUnref: TXkbCtxUnref;
  MapaDeTexto: TXkbMapaDeTexto;
  MapaUnref: TXkbMapaUnref;
  CodigoMin, CodigoMax: TXkbMapaCodigo;
  Niveles: TXkbNiveles;
  Simbolos: TXkbSimbolos;
  AUnicode: TXkbAUnicode;
  NombreDistrib: TXkbNombreDistrib;
  CuantasDistrib: TXkbCuantasDistrib;
  NombreSimbolo: TXkbNombreSimbolo;
  Ctx, Mapa, Dir: Pointer;
  Tecla, Nivel, Cuantos, Car, Evdev: Cardinal;
  N: Integer;
  Lista: PCardinal;
  P: TPulsacion;

  function Uno(const ASimbolo: string; out ADir: Pointer): Boolean;
  begin
    Result := FLib.SimboloOMotivo(ASimbolo, ADir, FError);
  end;

  // el nombre XKB de un keysym, ASCII siempre (j, Return, ntilde, dead_acute);
  // sin esa funcion, el caracter si es ASCII imprimible, si no su U+XXXX
  function NombreDeSimbolo(ASimbolo: Cardinal): string;
  var
    Buf: array[0..63] of Byte;
    C: Cardinal;
  begin
    FillChar(Buf, SizeOf(Buf), 0);
    if Assigned(NombreSimbolo) and (NombreSimbolo(ASimbolo, @Buf[0], SizeOf(Buf) - 1) > 0) then
      Exit(string(UTF8String(MarshaledAString(@Buf[0]))));
    C := AUnicode(ASimbolo);
    if (C > 32) and (C < 127) then
      Exit(Char(C));
    if C <> 0 then
      Exit(Format('U+%.4X', [C]));
    Result := '';
  end;

begin
  Result := False;
  FTeclas.Clear;
  FMuertas.Clear;
  FSimboloDe.Clear;
  SueltaNivel0(FNivel0);
  FDeNombre := nil;
  FCompuestas.Clear;
  FConTabla := False;
  if ATexto = nil then
  begin
    FError := MsgText(SF_NODE_ESCRITORIO_SIN_MAPA_TECLADO);
    Exit;
  end;
  if not FLib.Abierta and not FLib.Abrir('libxkbcommon.so.0') then
  begin
    FError := MsgFmt(SF_NODE_NO_ABRIR_LIBXKBCOMMON_FMT, [FLib.Error]);
    Exit;
  end;
  if not (Uno('xkb_context_new', Dir)) then Exit;
  CtxNuevo := TXkbCtxNuevo(Dir);
  if not (Uno('xkb_context_unref', Dir)) then Exit;
  CtxUnref := TXkbCtxUnref(Dir);
  if not (Uno('xkb_keymap_new_from_string', Dir)) then Exit;
  MapaDeTexto := TXkbMapaDeTexto(Dir);
  if not (Uno('xkb_keymap_unref', Dir)) then Exit;
  MapaUnref := TXkbMapaUnref(Dir);
  if not (Uno('xkb_keymap_min_keycode', Dir)) then Exit;
  CodigoMin := TXkbMapaCodigo(Dir);
  if not (Uno('xkb_keymap_max_keycode', Dir)) then Exit;
  CodigoMax := TXkbMapaCodigo(Dir);
  if not (Uno('xkb_keymap_num_levels_for_key', Dir)) then Exit;
  Niveles := TXkbNiveles(Dir);
  if not (Uno('xkb_keymap_key_get_syms_by_level', Dir)) then Exit;
  Simbolos := TXkbSimbolos(Dir);
  if not (Uno('xkb_keysym_to_utf32', Dir)) then Exit;
  AUnicode := TXkbAUnicode(Dir);
  if not (Uno('xkb_keymap_layout_get_name', Dir)) then Exit;
  NombreDistrib := TXkbNombreDistrib(Dir);
  // opcional: solo para decir que tecla es un codigo (NODE-044); sin ella, NombreDeSimbolo se apana
  NombreSimbolo := nil;
  if FLib.Simbolo('xkb_keysym_get_name', Dir) then
    NombreSimbolo := TXkbNombreSimbolo(Dir);
  // opcional tambien: sin ella, un `key` por nombre solo casa con el canonico
  if FLib.Simbolo('xkb_keysym_from_name', Dir) then
    FDeNombre := Dir;
  // y esta: sin ella, solo la primera distribucion (como hasta la 1.32.0)
  CuantasDistrib := nil;
  if FLib.Simbolo('xkb_keymap_num_layouts', Dir) then
    CuantasDistrib := TXkbCuantasDistrib(Dir);

  Ctx := CtxNuevo(0);
  if Ctx = nil then
  begin
    FError := MsgText(SF_NODE_XKB_CONTEXT_NEW_NIL);
    Exit;
  end;
  try
    Mapa := MapaDeTexto(Ctx, ATexto, XKB_FORMATO_TEXTO_V1, 0);
    if Mapa = nil then
    begin
      FError := MsgText(SF_NODE_XKB_NO_ENTENDIO_MAPA);
      Exit;
    end;
    try
      if NombreDistrib(Mapa, 0) <> nil then
        FDistribucion := string(UTF8String(NombreDistrib(Mapa, 0)));
      var NumDistrib: Cardinal := 1;
      if Assigned(CuantasDistrib) and (CuantasDistrib(Mapa) > 1) then
        NumDistrib := CuantasDistrib(Mapa);
      SetLength(FNivel0, NumDistrib);
      for var I := 0 to High(FNivel0) do
      begin
        FNivel0[I].Nombre := TDictionary<Cardinal, string>.Create;
        FNivel0[I].Simbolo := TDictionary<Cardinal, Cardinal>.Create;
      end;
      // Solo la distribucion 0, la primera de la lista del usuario. Los
      // niveles, del mas simple al mas rebuscado: si un caracter sale en
      // varias teclas gana la que menos modificadores pide.
      for Nivel := 0 to 3 do
        for Tecla := CodigoMin(Mapa) to CodigoMax(Mapa) do
        begin
          if Tecla < XKB_MAS_EVDEV then
            Continue;
          Evdev := Tecla - XKB_MAS_EVDEV;
          Cuantos := Niveles(Mapa, Tecla, 0);
          if Nivel >= Cuantos then
            Continue;
          Lista := nil;
          N := Simbolos(Mapa, Tecla, 0, Nivel, Lista);
          if (N <> 1) or (Lista = nil) then
            Continue; // ninguno, o una tecla que emite varios simbolos
          // lo que da SOLA, por su nombre, sea caracter o no (Return, Shift_L, dead_acute):
          // para decir que tecla fue la de un `key` (NODE-044)
          if (Nivel = 0) and not FNivel0[0].Simbolo.ContainsKey(Evdev) then
            FNivel0[0].Simbolo.Add(Evdev, Lista^);
          if (Nivel = 0) and not FNivel0[0].Nombre.ContainsKey(Evdev) then
          begin
            var Nombre := NombreDeSimbolo(Lista^);
            if Nombre <> '' then
              FNivel0[0].Nombre.Add(Evdev, Nombre);
          end;
          // Una tecla MUERTA no da caracter (xkb_keysym_to_utf32 = 0): se
          // apunta por su keysym, para componer tildes con ella.
          if (Lista^ >= XKB_DEAD_MIN) and (Lista^ <= XKB_DEAD_MAX) then
          begin
            if not FMuertas.ContainsKey(Lista^) then
            begin
              P.Codigo := Evdev;
              P.Nivel := Nivel;
              FMuertas.Add(Lista^, P);
            end;
            Continue;
          end;
          Car := AUnicode(Lista^);
          if (Car < 32) or (Car = 127) then
            Continue; // sin caracter (modificadores, flechas...) o de control
          // El teclado NUMERICO se salta: repite cifras y signos, y el
          // teclado virtual de libei no entrega sus teclas (medido).
          if (Evdev >= 71) and (Evdev <= 83) then
            Continue;
          if (Evdev = 55) or (Evdev = 98) or (Evdev = 96) or (Evdev = 117) then
            Continue;
          if FTeclas.ContainsKey(Car) then
            Continue;
          P.Codigo := Evdev;
          P.Nivel := Nivel;
          FTeclas.Add(Car, P);
          FSimboloDe.Add(Car, Lista^);
        end;
      // ...y lo que da cada tecla SOLA en las OTRAS distribuciones de la lista: para
      // un key por su nombre que la primera no tiene (CodigoDe, N2 del cierre de la
      // 1.32.0). El texto que se teclea sigue siendo el de la primera
      for var Dis := 1 to High(FNivel0) do
        for Tecla := CodigoMin(Mapa) to CodigoMax(Mapa) do
        begin
          if (Tecla < XKB_MAS_EVDEV) or (Niveles(Mapa, Tecla, Dis) = 0) then
            Continue;
          Lista := nil;
          N := Simbolos(Mapa, Tecla, Dis, 0, Lista);
          if (N <> 1) or (Lista = nil) then
            Continue;
          Evdev := Tecla - XKB_MAS_EVDEV;
          FNivel0[Dis].Simbolo.AddOrSetValue(Evdev, Lista^);
          var Nombre := NombreDeSimbolo(Lista^);
          if Nombre <> '' then
            FNivel0[Dis].Nombre.AddOrSetValue(Evdev, Nombre);
        end;
      AprendeLoQueCompone(Ctx, @AUnicode);
      Result := FTeclas.Count > 0;
      if not Result then
        FError := MsgText(SF_NODE_MAPA_SIN_CARACTERES);
    finally
      MapaUnref(Mapa);
    end;
  finally
    CtxUnref(Ctx);
  end;
end;

end.
