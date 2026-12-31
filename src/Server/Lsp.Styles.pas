unit Lsp.Styles;

// FMX style files (.style) for delphi_styles: the TEXT form ("object
// TStyleContainer" ... ) that the Bitmap Style Designer exports and a style
// pipeline keeps as source of truth.
//
// - A tolerant parser of the DFM-like text: objects, their StyleName, line
// ranges and nesting (collections <item...end> and binary {...} blocks are
// skipped as opaque).
// - Operations by StyleName, never by line: view, get, set (a property of a
// style or of one of its parts), clone (a new style from an existing one).
// - lint: duplicated StyleNames; StyleLookup values used by the project's
// .fmx files that no project style (nor the platform default style)
// defines; design tokens missing in one theme.
// - build: text -> binary (.bin.style) through the DelphiStyleConvert helper
// shipped next to the server, then the .rc -> .res with brcc32.
//
// Binary styles (FMX_STYLE signature / $FF) are never edited: they are the
// product of build, and a text<->binary round trip is what build is for.
// Edits go through Lsp.Patch (encoding kept, __delphi-patch copy).

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  Lsp.Puertas, // TLugaresDeTexto: donde puede leer quien compila un .rc
  Lsp.DesignerBin; // EL lector de las lineas de un designer de texto (LineasDeForm)

type
  { Las lineas de UNA propiedad del nivel propio de un objeto, Ini..Fin
    (0-based: una lista, un bloque, una coleccion o una cadena partida ocupan
    varias), con su nombre como esta escrito. }
  TRangoDeLineas = record
    Prop: string;
    Ini, Fin: Integer;
  end;

  { Una propiedad de un VALOR de AObj, del nivel propio o de un item de sus
    colecciones, con su CLAVE (TStyleDoc.PropiedadesConItems), su linea
    (0-based) y su valor entero (ValorEnteroDe). }
  TPropiedadConClave = record
    Clave, Valor: string;
    Linea: Integer;
    // la de una COLECCION (su linea '<'): solo para el lector de una clave de item
    // (ClavesConItems); PropiedadesConItems no las da (C5 de la 1.34)
    EsColeccion: Boolean;
  end;

  TStyleObj = class
    ClassName_: string;   // TLayout, TRectangle...
    ObjName: string;      // the name before ':' when present
    Clave: string;        // object | inherited | inline (Lsp.DesignerForma.LineaDeObjeto)
    StyleName: string;    // '' when the object has none
    StartLine: Integer;   // 1-based, the 'object' line
    EndLine: Integer;     // 1-based, the matching 'end'
    Depth: Integer;       // 0 = TStyleContainer, 1 = a style, 2+ = parts
    Parent: TStyleObj;
    Children: TObjectList<TStyleObj>;
    // un bloque inherited que es un frame puesto en linea en un ancestro: lo
    // marca TStyleDoc.MarcaFramesHeredados (A2 de la 1.29)
    FrameHeredado: Boolean;
    constructor Create;
    destructor Destroy; override;
    { The part named AName (StyleName or object name), direct child: the FIRST one, so two side by side with
      a name cannot be told apart by a child= path. AExcepto: another than that one (a rename asks). }
    function Child(const AName: string; AExcepto: TStyleObj = nil): TStyleObj;
    { Una parte de este style, a CUALQUIER profundidad y que no sea AExcepto, cuyo StyleName es AName
      para FMX: su TStyleIndexer (FMX.Types, Rebuild) indexa TODOS los descendientes del style por
      StyleName.ToLowerInvariant (ClaveDeEstilo) y con dos se queda el ULTIMO; el nombre de objeto no
      cuenta (FMX lo tira al cargar un style). Es lo que dice la NOTA de insert y de renombrar
      (STYLE-089), no una negativa: quien recorre las partes las ve todas (informe de campo de fable,
      20-dic-2026; se negaba desde la 1.35). Lo que se niega es la HERMANA (Child) }
    function ParteConNombre(const AName: string; AExcepto: TStyleObj = nil): TStyleObj;
    { Los nombres (claves, ClaveDeEstilo) por los que FMX encuentra lo que hay dentro de este, el
      contenedor de un .style: ese mismo indice - el StyleName de cada uno, a cualquier profundidad, y
      'padre.hijo' con el del que lo contiene -. Un StyleLookup a una parte se daba por no definido, y FMX
      la encuentra (Z3b#5 de la 1.35, medido con un TRectangle dentro de un TLayout; LC5 de la 1.38). Una
      diferencia, dicha: FMX no entra en un control con estilo (TStyledControl.SearchInto), y saber cual lo
      es pide sus clases; en el estilo de Windows, 0 de las 576 partes estan en uno }
    function NombresParaFmx: TArray<string>;
    { Su nombre como lo toma TStyleDoc.ObjetoDeNombre, la inversa: el suyo,
      o su RUTA si esta dentro de un frame en linea (Frame11.Edit1: los frames
      en linea que lo contienen, de fuera a dentro). EL compositor de esa ruta
      (1.22.2: set de Frame11.Edit1 la perdia por el camino y cambiaba el
      Edit1 del form, medido) }
    function Ruta: string;
    { ...y como se le NOMBRA al agente: su Ruta, o su clase si no tiene nombre
      (un objeto sin Name). Eran NombreDe de Lsp.DesignerEdit y tres copias en
      Mcp.Tools.Designer, y tree daba otra cosa (F7 del cierre de la 1.34) }
    function Nombrado: string;
    { EL predicado de "frame puesto en linea": su bloque inline o, en un form
      heredado, el inherited que TWriter escribe por el (medido el 7-nov-2026:
      inherited Frame11: TFrame1 con inherited Edit1 dentro). Lo de dentro es
      del frame y se nombra por su ruta. Los sitios que miraban la palabra
      'inline' lo preguntan aqui: con un inherited sin marcar, lo de siempre. }
    function EsFrameIncrustado: Boolean;
    { Los Name desde la raiz (sin ella) hasta el suyo, con punto: la clave con
      la que se marca un frame heredado (la Ruta ya depende de los frames). }
    function CadenaDesdeLaRaiz: string;
  end;

  TStyleDoc = class
  private
    FLines: TArray<string>;
    FRoot: TStyleObj;
    FEnc: string;
    FPath: string;
    FEol: string;
    FBinaryOnDisk: Boolean;
    // que es cada linea (Lsp.DesignerBin.LineasDeForm), de las FLines que
    // FFormDe es por identidad: cada edicion pone un array nuevo
    FForm: TArray<TLineaForm>;
    FFormDe: TArray<string>;
    // las lineas como se leyeron (Reload): Guarda dice con ellas si el
    // fichero ya no se leia ANTES del cambio
    FLeidas: TArray<string>;
    // las CadenaDesdeLaRaiz de los inherited que son frames (MarcaFramesHeredados)
    FFramesHeredados: TArray<string>;
    function Clasificadas: TArray<TLineaForm>;
    procedure Parse;
    procedure AplicaFramesHeredados;
    // las lineas de AProp en AObj, las que compone ACompone con su sangria, en su
    // sitio (SetPropTrozos y SetPropLineas)
    function PonLineasDePropiedad(AObj: TStyleObj; const AProp: string;
      const ACompone: TFunc<string, TArray<string>>; out AWasThere: Boolean): string;
    constructor CreateVacio;
  public
    constructor Create(const APath: string);
    { A document from a TEXT with no file behind it (the DUnitX tests of
      Lsp.DesignerEdit): it reads like any other; Guarda has nowhere to go. }
    class function DeTexto(const AText: string): TStyleDoc;
    { ...y el de un .style que aun NO esta en el disco, con su TStyleContainer vacio: Guarda lo
      crea (insert sin style, R4 de la 1.38). El contenedor, como empiezan los de texto de la
      maquina (68 de 70) }
    class function Nuevo(const APath: string): TStyleDoc;
    { EL abridor de quien lee o escribe un fichero por sus lineas: el
      documento de APath, como Create, SOLO si el parser del IDE lee sus
      lineas como las lee este (FormaDistinta); si no, ADoc nil y la
      negativa DSGN-160. Lanza, como Create, si no se puede leer. Lo usan
      delphi_designer (tree, get, layout, set, insert, delete) y
      delphi_styles (view, get, set, clone, delete). }
    class function Lee(const APath: string; out ADoc: TStyleDoc): string;
    { El documento de APath por EL abridor (Lee), o nil si no se deja leer:
      la negativa DSGN-160, o una excepcion (fuera de lo que se lee,
      ilegible). Para quien solo lo consulta y no tiene nada que decir de por
      que no (una linea que citar, una clase que buscar): estaba escrito a
      mano cinco veces (B1 del paisaje de la 1.32.0). }
    class function LeeONil(const APath: string): TStyleDoc;
    { '' si EL parser del IDE lee las lineas leidas (Leidas) como las lee
      este documento (Lsp.DesignerBin.LineasDeForm); si no, la negativa
      DSGN-160 con la primera linea en que no. Un set sobre un form con el
      '>' de una coleccion en su propia linea, que el IDE carga, escribia
      un Left nuevo en vez de cambiar el que habia (3b del censo de
      jueces, 1.20.2). }
    function FormaDistinta: string;
    destructor Destroy; override;
    property Root: TStyleObj read FRoot;
    property Lines: TArray<string> read FLines;
    { Las lineas como se leyeron del disco (Reload), sin las ediciones en
      memoria: con ellas se pregunta a un juez como estaba el fichero ANTES
      del cambio (Guarda al parser; CargaLoPuesto de Lsp.DesignerEdit al
      lector del IDE). }
    property Leidas: TArray<string> read FLeidas;
    property Path: string read FPath;
    { Top-level styles (children of the container) - the ones StyleLookup
      resolves. }
    function Styles: TArray<TStyleObj>;
    function FindStyle(const AStyleName: string): TStyleObj;
    { Resolves 'style' then an optional 'a/b/c' path of parts. }
    function Resolve(const AStyleName, AChildPath: string; out AErr: string): TStyleObj;
    { Las lineas de AObj, cada una numerada como las numera delphi_read
      (Lsp.Mascara.CitaDeLinea): el get de delphi_designer y el de delphi_styles }
    function BlockText(AObj: TStyleObj): string;
    { Sets (or adds) a property line of AObj. AValue is written verbatim, as
      it would appear in the file. Returns the resulting line. }
    function SetProp(AObj: TStyleObj; const AProp, AValue: string; out AWasThere: Boolean): string;
    { The same with a value in pieces, as the IDE writes a long string
      (Lsp.DesignerBin.TrozosDeLiteral): one piece on the property's line,
      several below it. Returns the property's line. Con su nombre y no como
      sobrecarga de SetProp: dos de igual aridad que solo difieren en
      TArray<string> frente a string tumban a DelphiLSP con una copia suelta
      de esta unidad (-32603, medido el 9-oct-2026; test_paisaje). }
    function SetPropTrozos(AObj: TStyleObj; const AProp: string; const ATrozos: TArray<string>;
      out AWasThere: Boolean): string;
    { ...and with a value of several lines - a list ( ... ) or a collection < ... >, as
      the IDE writes them -: ALineas, the property's lines without the property's own
      indentation ('Prop = (', then the value's, with theirs); each gets it (P4 and C8
      of 1.32.0). Returns the property's line. }
    function SetPropLineas(AObj: TStyleObj; const AProp: string; const ALineas: TArray<string>;
      out AWasThere: Boolean): string;
    { Removes a property line of AObj; False when absent. }
    function DeleteProp(AObj: TStyleObj; const AProp: string): Boolean;
    { Copies ASrc right after itself with the new StyleName. }
    procedure CloneStyle(ASrc: TStyleObj; const ANewName: string);
    { The lines AProp's value takes at AObj's own level (0-based, AIni..AFin:
      a list, a binary block, a collection or a string split with '+' run
      over several); False when absent. Si esta mas de una vez (una clase
      con DefineProperties del mismo nombre, ImageIndex de una accion FMX),
      la ULTIMA, la que guarda el lector del IDE; SetProp y DeleteProp
      cambian todas (RangosDePropiedad). }
    function PropLines(AObj: TStyleObj; const AProp: string; out AIni, AFin: Integer): Boolean;
    { TODAS las propiedades del nivel propio de AObj, en el orden del fichero,
      por el lector de PropLines; ADesde..AHasta (0-based), las lineas de ese
      nivel, de detras de su cabecera a delante de su primer hijo o su end: lo
      que queda ahi fuera de los rangos no es una propiedad. Lo pide la mezcla
      con lo que guarda el IDE (Lsp.DesignerEdit, 1.22.1). }
    function Propiedades(AObj: TStyleObj; out ADesde, AHasta: Integer): TArray<TRangoDeLineas>;
    { Las propiedades de un valor de AObj, en el orden del fichero, CON las de
      los items de sus colecciones (Propiedades se las salta). La CLAVE es el
      nombre en el nivel propio (Fill.Color) y, dentro de un item, su ruta: la
      coleccion, el numero del item desde 0 y la propiedad
      (Fill.Gradient.Points[0].Color; anidadas, una tras otra). EL compositor
      de esa clave: la comparan dos recorridos del mismo objeto, el fichero y
      lo que guarda su escritor (ColoresSinAlfaEntre). La linea de una
      coleccion no va: su valor es su '<'. V173g de la 1.23.1. }
    function PropiedadesConItems(AObj: TStyleObj): TArray<TPropiedadConClave>;
    { El VALOR de AProp en el nivel propio de AObj, entero (una cadena partida,
      sus trozos en uno: ValorEnteroDe; de una lista o un bloque, su primera
      linea); '' y AFound False si no esta. EL lector del valor de una
      propiedad: Mcp.Tools.Designer (PropRaw) lo leia con su propia regex
      (2.2 de la 1.18.0). }
    function ValorDe(AObj: TStyleObj; const AProp: string; out AFound: Boolean): string;
    { ...y el TEXTO del literal que es ese valor ('' si no esta o no es un
      literal): lo que ya habia, para la cuenta por valor de los sustitutos
      sueltos (Lsp.DesignerBin.SueltoEnLiteral) de designer set y styles set. }
    function LiteralDe(AObj: TStyleObj; const AProp: string): string;
    { The object named AName at any depth of the FORM (a form's component, by
      its Name; the same identifier as dcc sees it); nil when there is none.
      Un nombre a secas es del form, como lo busca su FindComponent: lo de
      dentro de un frame en linea es del frame y se nombra por su ruta (los
      dos pueden tener su Edit1; 1.22.2, Opus en Hermes: get daba el del
      frame y set cambiaba el del form). ATambienEnFrames: si el form no lo
      tiene, el primero de dentro de sus frames - para lo que nombra el
      lector del IDE en sus errores, que da el Name a secas. Una RUTA
      (Frame11.Edit1) se resuelve como el cargador (FindNestedComponent): cada
      trozo dentro del frame en linea del anterior, sin bajar a otro frame en
      linea de dentro (Frame11.Frame21.Edit1 es el de Frame21). }
    function ObjetoDeNombre(const AName: string; ATambienEnFrames: Boolean = False): TStyleObj;
    { The file text these lines would make, with the file's own line break:
      what Guarda writes. A caller that writes several files at once
      (delphi_designer insert/delete: the form and its unit, all or
      nothing) composes with it and writes with PatchSaveText + Encoding. }
    function TextoDe(const ALines: TArray<string>): string;
    { Replaces every line (an edit composed outside); Guarda or TextoDe next. }
    procedure SetLines(const ALines: TArray<string>);
    property Encoding: string read FEnc;
    { Removes a whole object, its block object..end: a top-level style, or a
      component of a form with everything inside it. }
    procedure DeleteStyle(AObj: TStyleObj);
    { Writes the document, ONLY if THE IDE's form parser reads the result
      (Lsp.DesignerBin.ParserDeForm, with the file's own encoding): '' when
      written; if not, nothing is written and the refusal says the parser's
      message and line - DSGN-124 when this change breaks it, DSGN-125 when
      the file was already unreadable before. Era Save, que escribia lo que
      una gramatica propia daba por bueno (9.B de la 1.18.0): EL guardado de
      delphi_designer y de delphi_styles, sin otra puerta. }
    function Guarda: string;
    { EL juicio de Guarda sobre el TEXTO que se va a escribir (TextoDe: con el
      salto de linea del fichero): '' si el parser del IDE lo lee; si no,
      DSGN-124 o DSGN-125. Lo pregunta tambien quien escribe el form junto a
      su unidad (Lsp.DesignerEdit, EscribeFormYUnidad: insert, delete,
      rename), que no pasa por Guarda. }
    function JuicioDelParser(const ATexto: string): string;
    { Los bloques inherited de AClaves (CadenaDesdeLaRaiz) son frames puestos
      en linea en un ancestro: se recuerda y vale tras Reparsea y Reload, que
      rehacen el arbol. Lo dice el lector del IDE (Lsp.DesignerEdit,
      FramesSegunElIde); el texto del form heredado no lo dice (A2 de la 1.29). }
    procedure MarcaFramesHeredados(const AClaves: TArray<string>);
    property FramesHeredados: TArray<string> read FFramesHeredados;
    { Re-parses after an edit (line numbers moved). }
    procedure Reload;
    { Re-reads the TREE from the lines as they are now, without the disk:
      SetProp, SetPropTrozos and DeleteProp move lines and do not touch the
      line numbers of the objects, so a second edit composed in memory on
      the same document needs this first - and an object read before it is
      gone: look it up again by name (3.10 de la 1.18.0: set de varias
      propiedades, insert con propiedades). }
    procedure Reparsea;
  end;

{ Does this look like a value a text DFM (.style, .dfm, .fmx) can hold? The
  streaming grammar: number, $hex, 'string', identifier, [set], and the
  block forms. Measured field round 8: `Fill.Color = no soy un color` was
  written happily and only surfaced later as `EParserError` from build. It
  lived in delphi_styles; delphi_designer set is its second caller. }
function ValidStyleValue(const AValue: string): Boolean;

{ EL prefijo de un ITEM de una coleccion en la clave de una propiedad: 'Columns[5].'
  (Columns[5].Header.Text, Panels[0].Width). Lo compone UN sitio, el recorrido de
  las propiedades con sus items (ClavesConItems: loadWritten, othersWritten), y lo
  leen PropDeSuLinea (su inversa: el nombre de la linea) y ClaveNormal (para
  comparar). Gramatica propia porque el formato es NUESTRO: no hay otro juez; la
  vigila test_paisaje (C5 de la 1.34, informe de campo). }
function PrefijoDeItem(const AColeccion: string; AIndice: Integer): string;
// ...si AProp es una propiedad DENTRO de un item, por su clave: algun trozo es
// Coleccion[N] (N en cifras) y el ultimo es la propiedad
function EsClaveDeItem(const AProp: string): Boolean;
// ...y el nombre que lleva en SU linea, dentro del item: Header.Text de
// Columns[5].Header.Text (otra propiedad, tal cual)
function PropDeSuLinea(const AProp: string): string;
// ...y EL comparador de dos claves de propiedad (con item o sin el): como compara
// Pascal sus nombres (ClaveDeIdentificador) y el indice por su valor (Panels[01] es
// Panels[1]). Eran SameText en cuatro sitios y ClaveDeIdentificador en otro
function MismaClaveDePropiedad(const A, B: string): Boolean;
// ...y si AClave es de un item de la coleccion AColeccion (Columns[0].Width de Columns):
// lo puesto con un set de la coleccion entera (EsPuesta de Lsp.DesignerEdit lo leia a mano)
function EsDeLaColeccion(const AClave, AColeccion: string): Boolean;

{ True for the binary forms (FMX_STYLE signature or the $FF wrapper). }
const
  { La cola del binario de un .style de texto: <nombre>.bin.style. La escriben
    el convertidor y BinDeEstilo, y la lee quien lista los de texto. }
  COLA_DE_ESTILO_BINARIO = '.bin.style';

function IsBinaryStyle(const APath: string): Boolean;

{ The text .style files of a folder (binary ones and *.bin.style excluded). }
function TextStylesIn(const ADir: string): TArray<string>;
{ ...y su juez de uno: de TEXTO, ni el .bin.style del conversor ni uno binario
  por su contenido. Tambien el de la nota de una carpeta (STYLE-002; D3 de los
  revisores de la 1.33). }
function EsEstiloDeTexto(const AFichero: string): Boolean;
{ ...y los de sus SUBCARPETAS, que lint y build no miran: la nota STYLE-070 con
  cuantos son y en que carpetas estan, o '' si no hay ninguno. No lo decia nadie
  (Hermes, 10-nov-2026: 6 .style en origen\ y styleFiles 1; A13 de
  cierre-final-1-29-1), y despues decia cuantos pero no donde, pidiendo pasar
  una subcarpeta sin decir cual (Hermes, dirigido de la 1.30.1, 2-dic-2026).
  La escriben lint y build. Por EL recorredor de la casa: sin la papelera y sin
  cruzar enlaces. }
function NotaDeEstilosEnSubcarpetas(const ADir: string): string;

const
  { EL campo de la respuesta que lleva esa nota, en el exito de lint y build y en
    su negativa (NingunEstiloDeTexto): estaba escrito a mano en los dos exitos, y
    la negativa la llevaba solo en el texto (Hermes, dirigido de la 1.30.1,
    2-dic-2026: "un consumidor que parsee JSON solo vera la nota en el exito"). }
  CAMPO_NOTA_SUBCARPETAS = 'subfolderNote';

{ La negativa de lint y build a una carpeta sin ningun .style de texto (STYLE-008),
  y si sus subcarpetas tienen alguno, con la nota STYLE-070 en su campo
  (CAMPO_NOTA_SUBCARPETAS), como en el exito: es quien mas la necesita (pide "point
  to the right folder", y la nota dice cual). Medido en vivo el 2-dic-2026 al
  probar la nota que nombra las carpetas. }
function NingunEstiloDeTexto(const ADir: string): string;

{ EL nombre del conversor de estilos: el que se lanza (StyleConverterExe) y el
  que la caja de los contenedores copia (Lsp.FormRender.CajaDePaquetes), que lo
  tenia escrito aparte (C1 del cierre de la 1.26). }
function NombreDelConversor: string;
{ Path of the DelphiStyleConvert helper next to the server exe ('' if absent). }
function StyleConverterExe: string;

{ El binario de un .style de texto (tobin) por LA llamada al conversor, en su
  contenedor (CorreStyleConvert, aqui dentro: las ordenes y las rutas las pone
  ella). AFuente, sus bytes; ANombre, como se llama el estilo en lo que diga el
  conversor. ABinario, lo que escribio; ACodigo, el del conversor (0 = hecho).
  Devuelve lo que dijo. }
function EstiloEnBinario(const AFuente: TArray<Byte>; const ANombre: string;
  out ABinario: TArray<Byte>; out ACodigo: Cardinal): string;

type
  { Una cosa que FMX ignoro de un estilo, en sus partes: el conversor las manda
    partidas por el formato del RTL que lo leyo (LecturaEnPartes, el compositor de
    los renderizadores) y aqui las lee PartesDeLectura. Clase, la del objeto (un
    estilo no tiene nombres: el RTL nombra su clase); Propiedad, su ruta
    (Fill.Color); Texto, el mensaje entero, el que se ensena. Clase y Propiedad
    vacias si no se supo partir. Se partia a mano en Mcp.Tools.Styles con el
    formato ingles (DH6 de la 1.29). }
  TIgnoradoPorFmx = record
    Clase, Propiedad, Texto: string;
  end;
  { Un estilo de primer nivel que FMX NO devuelve por su nombre (SC_SHADOWED del
    check): Nombre, el suyo; Clase y Ruta (padre.nombre), las del objeto que su
    indice devuelve en su lugar. El control que lo pida sale vacio sin error
    (D9 de la 1.29.3) }
  TPisadoPorFmx = record
    Nombre, Clase, Ruta: string;
  end;

{ Lo que el cargador de estilos de FMX IGNORA de un .style de texto: su
  lector se traga cada error - una propiedad que la clase no publica, un valor
  que no lee, una clase que no conoce con todo lo de dentro - y el estilo carga
  sin ello, en la app y en el .bin.style de build (medido el 17-oct-2026: un
  Fill.Color en un TLayout salia del binario con ok:true; Hermes, completo de
  la 1.20.1). Lo dice el conversor (check: la misma lectura, apuntando), con
  el mensaje del RTL - "Error reading TLayout.Fill.Color: Property Fill.Color
  does not exist" -, en el orden en que FMX los encuentra. AFichero: el .style
  tal cual esta. False si no hay conversor o no contesto: no se sabe, y
  AIgnorado viene vacio. ANoCarga: el error con el que FMX NO PUDO cargarlo
  (el conversor corrio y su lectura lanzo: 'EReadError: Invalid property
  value' de un TextSettings.FontColor = $FFFF0000), '' si cargo. Es el juicio
  mas fuerte y se tomaba por "no se sabe": set lo escribia, lint decia clean
  y solo build lo negaba (Hermes, test completo de la 1.21.0). }
function IgnoradoPorFmx(const AFichero: string; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string): Boolean; overload;
{ ...y en la MISMA pasada del conversor, los estilos que FMX no devuelve por su
  nombre (APisados; el lint, D9 de la 1.29.3) }
function IgnoradoPorFmx(const AFichero: string; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string; out APisados: TArray<TPisadoPorFmx>): Boolean; overload;
{ ...de un texto que aun no esta en disco (lo que set va a escribir), con la
  codificacion AEnc de su fichero: la copia que se pregunta va a la temporal
  del servidor, no a la jaula. }
function IgnoradoPorFmxDeTexto(const ATexto, AEnc: string; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string): Boolean; overload;
{ ...y los estilos que FMX no devolveria por su nombre en ese texto (APisados), de la MISMA
  pasada: lo que deja un escritor de .style (W22 de la 1.35) }
function IgnoradoPorFmxDeTexto(const ATexto, AEnc: string; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string; out APisados: TArray<TPisadoPorFmx>): Boolean; overload;
{ Los estilos que FMX no devuelve por su nombre (SC_SHADOWED) en AFichero como lo deja un
  ESCRITOR de .style, como nota; '' si ninguno. Solo los veia el lint: set, insert, delete,
  clone o delphi_textedit podian crear uno y contestaban ok (R13; W22 de la 1.35). }
function NotaDeEstilosPisados(const AFichero: string; const APisados: TArray<TPisadoPorFmx>): string;
{ ...apuntada en la llamada (la ultima de cada fichero), y las de esta llamada juntas: quien
  escribe en dos pasadas (set) la apunta en la que pregunta y la dice la que contesta. }
procedure ApuntaEstilosPisados(const AFichero: string; const APisados: TArray<TPisadoPorFmx>);
function NotaDeEstilosPisadosDeLaLlamada: string;
{ Lo que dijo FMX (AIgnorado, uno de los de IgnoradoPorFmx) es de la propiedad
  AProp de un objeto de la clase AClase: por sus partes, como identificadores
  (MismoIdentificador). Mcp.Tools.Styles lo reconstruia a mano, 'Clase.Prop:'
  (DH6 de la 1.29). }
function IgnoradoDeLaPropiedad(const AIgnorado: TIgnoradoPorFmx; const AClase, AProp: string): Boolean;
{ El error con el que FMX no cargo un estilo (el ANoCarga de IgnoradoPorFmx) es
  del PARSER del texto (EParserError, la conversion a binario) y no de su lector:
  por el separador del protocolo del conversor (SC_CLASE_SEP), que se leia a mano. }
function NoCargaDelParser(const ANoCarga: string): Boolean;

{ Como ESCRIBE el escritor de FMX - el del IDE: el conversor de 32 bits,
  totext, que carga el estilo como FMX y lo guarda con TStyleStreaming - el
  texto ATexto (en AEnc, la codificacion de su fichero): lo que escribiria el
  IDE al guardarlo, en AEscrito. False si no hay conversor o no contesto. Lo
  pregunta delphi_styles set (V141 de la 1.23.1): escribia el valor tal cual
  y en su sitio, y un color de 6 cifras (xF7DFC6) es para FMX x00F7DFC6, alfa
  00, invisible. }
function ComoLoEscribeFmxDeTexto(const ATexto, AEnc: string; out AEscrito: string): Boolean;

type
  { Un color escrito con menos de 8 cifras en un .style o un .fmx: su linea
    (1-based, como la numera delphi_read), su objeto (el n-esimo del fichero
    en preorden: con el se empareja con lo escrito), el estilo de nivel
    superior que lo contiene (en un .style), su componente (la ruta del
    objeto con nombre mas cercano, en un form), la propiedad, el valor
    escrito y como lo carga FMX (lo que guarda su escritor; '' si no lo
    guarda: el valor que ya da su clase) }
  TColorSinAlfa = record
    Linea, Obj: Integer;
    Estilo, Componente, Prop, Valor, ComoLoCarga: string;
  end;

{ LA gramatica de un color sin alfa: x o $ y de 1 a 7 cifras hex (xF7DFC6,
  xFF7DFC6, $F7DFC6 - el $ es como lo escribe Pascal; solo veia x, V173h de
  la 1.23.1). FMX lo carga sin error tomando las cifras que faltan como 0 por
  la izquierda, y el alfa queda en 00 o casi - invisible o casi. Gramatica
  propia (el escritor del IDE escribe siempre 8, o un nombre); como se carga
  lo dice el escritor (ColoresSinAlfaEntre). V152 y V154 de la 1.23.1. }
function EsColorSinAlfa(const AValor: string): Boolean;
{ Los candidatos de ADoc: cada propiedad cuyo valor es EsColorSinAlfa, las de
  los items de sus colecciones tambien (Prop = su clave, PropiedadesConItems;
  V173g), sin juzgar (ComoLoCarga vacio). Barato: sin ellos no se pregunta a
  ningun escritor (un proceso aparte). }
function CandidatosSinAlfa(ADoc: TStyleDoc): TArray<TColorSinAlfa>;
{ De ACandidatos (de ADoc), los que el escritor guarda de otra forma en
  AEscrito (lo que escribio, ya leido), con como lo guarda. Lo demas que un
  escritor reescribe no se dice: en tres temas reales, ~190 propiedades por
  fichero, todo benigno (defectos, colores con nombre, TabOrder). Los
  objetos de los dos van en el mismo orden (medido: 558 de 558); si no
  cuadran, False y nada: no se sabe. EL emparejado de los dos escritores: el
  de FMX para un .style (ColoresSinAlfa) y el del IDE para un form
  (Lsp.FormRender.ColoresSinAlfaDeForm). }
function ColoresSinAlfaEntre(ADoc, AEscrito: TStyleDoc; const ACandidatos: TArray<TColorSinAlfa>;
  out AColores: TArray<TColorSinAlfa>): Boolean;
{ EL emparejado de los objetos de ADoc con los de AEscrito, lo que escribio su
  escritor (que quita los nombres de un .style y reescribe lo demas): por su
  posicion en preorden (ObjetosEnPreorden), con los dos arboles del mismo
  tamano; si no cuadran, False y nada: no se sabe. Lo usan ColoresSinAlfaEntre
  y el juicio del escritor de delphi_styles set, que emparejaba por NOMBRE y
  no encontraba un hijo con nombre sin StyleName (V173d de la 1.23.1). }
function ObjetosEmparejados(ADoc, AEscrito: TStyleDoc; out AObjs, AObjsE: TArray<TStyleObj>): Boolean;
{ ...y de UNO: el objeto de AA que ocupa en su arbol el sitio de AObj en el de
  ADe; nil si no cuadran o AObj no esta. "Su objeto en lo escrito" se buscaba a
  mano tres veces en delphi_styles (B10 del revisor del paisaje de la 1.35). }
function ObjetoEmparejado(ADe, AA: TStyleDoc; AObj: TStyleObj): TStyleObj;
{ Los objetos de ADoc en preorden: el indice con el que un candidato se
  empareja con lo escrito (CandidatosSinAlfa, ColoresSinAlfaEntre) }
function ObjetosEnPreorden(ADoc: TStyleDoc): TArray<TStyleObj>;
{ ALineas de ADoc como las escribe el escritor de FMX (ComoLoEscribeFmxDeTexto),
  leidas; nil si no hay escritor o no contesto. Quien lo recibe lo libera. Eran
  cuatro copias de escribir y leer (B10 de la 1.35). }
function ComoLoEscribeFmx(ADoc: TStyleDoc; const ALineas: TArray<string>): TStyleDoc;
{ Los colores sin alfa del .style de texto AFichero, por el escritor de FMX
  (ComoLoEscribeFmxDeTexto). delphi_styles lint no lo veia: xFF7DFC6 por
  xFFF7DFC6 en un tema real, que solo enseno la vista previa (V152 de la
  1.23.1, medido). Sin candidatos no se lanza el conversor. False si no hay
  escritor, no contesto o no cuadran: no se sabe. }
function ColoresSinAlfa(const AFichero: string; out AColores: TArray<TColorSinAlfa>): Boolean;

{ StyleNames of the Windows platform default style, extracted once through the
  helper and cached under LOCALAPPDATA. Empty when the helper is missing.
  Ya como claves (ClaveDeEstilo). Vacio, con AMotivo el porque (un SF_ESTILO_
  DEFECTO_): sin el, un StyleLookup no se juzga, y se dice (A21 de la 1.29). }
function PlatformDefaultStyleNames(out AMotivo: string): TArray<string>;

{ LA clave del nombre de un estilo, la de FMX: su TStyleIndexer
  (FMX.Types) indexa StyleName.ToLowerInvariant, asi que 'BOTON' y 'Boton'
  con su acento son el MISMO estilo para quien lo busca. FindStyle y Child
  comparaban con SameText (solo pliega ASCII) y el lint con ToLower (el del
  idioma): con 'Boton' acentuado en el fichero, clone aceptaba la version
  en mayusculas como nueva (P7 de la segunda revision de la 1.17.0). }
function ClaveDeEstilo(const ANombre: string): string;

type
  { Un StyleLookup con valor de un form FMX: su componente, el valor y su
    linea (1-based, como la numera delphi_read) }
  TLookupDeForm = record
    Componente, Lookup: string;
    Linea: Integer;
  end;

  { De lo que dice una nota tras una edicion, solo lo que ella trae: lo que ya
    estaba en AAntes no se repite. Por su clave, que elige quien llama (si las
    mayusculas cuentan o no). Tres notas lo hacian cada una a su manera: los
    StyleLookup, los colores sin alfa y los literales que preview niega. }
  TLoQueTraeLaEdicion = class
  public
    class function Filtra<T>(const ALista, AAntes: TArray<T>; const AClave: TFunc<T, string>): TArray<T>;
  end;

{ Lo que la cabecera de esas notas anade tras una edicion, '' en el lint }
function SufijoDeLaEdicion(AHayAntes: Boolean): string;

{ EL lector de los StyleLookup de un form FMX (sus lineas): los que llevan
  valor (vacio es el estilo de su clase, sin buscar ninguno por nombre).
  AStyleBookQueNoSeLee: el form puede tomar sus estilos de un StyleBook que
  estas lineas no dejan leer - uno suyo (TStyleBook: sus estilos van en
  binario), el de otro form (StyleBook = DM.StyleBook1) o el de su ancestro
  (una raiz inherited, una vista FMX) -; quien juzga contra los estilos que
  conoce no juzga entonces ninguno. La nota del disenador y delphi_styles
  lint leian cada uno los suyos y solo la nota sabia de un StyleBook: el lint
  daba por falta un lookup del StyleBook del form, y la nota decia "the form
  has no StyleBook" de uno con StyleBook = DM.StyleBook1 (V123 de la 1.23.1,
  medido). Gramatica propia: ningun juez dice que StyleBook carga la app. }
function LookupsDeForm(const ALineas: TArray<string>; out AStyleBookQueNoSeLee: Boolean): TArray<TLookupDeForm>;
{ LookupsDeForm del designer ADesigner (sus lineas, ALineas), y ademas un
  FRAME: toma los estilos del StyleBook de la form que lo aloja (FMX.Controls:
  un control los busca en Scene.StyleBook, y el padre le pasa su Scene al
  alojarlo), que su .fmx no dice; la nota decia de el "the form takes no
  StyleBook" (V151 de la 1.23.1, medido). Que la raiz es un frame lo dice su
  cadena de clases (Lsp.ProjectUnits.RaizDeDesigner, el de preview), y solo
  se le pregunta si hay algo que juzgar: lo del form, o con ASiempre lo del
  codigo de su unidad (StyleLookup := en el .pas, V153). Lo usan la nota del
  disenador y delphi_styles lint. }
function LookupsDeDesigner(const ADesigner: string; const ALineas: TArray<string>;
  out AStyleBookQueNoSeLee: Boolean; ASiempre: Boolean = False): TArray<TLookupDeForm>;

{ El juicio de un form FMX (sus lineas, como las numera delphi_read) contra los
  estilos que ve: los StyleLookup (LookupsDeDesigner) que ninguno define, ni el
  estilo por defecto de la plataforma (PlatformDefaultStyleNames, el juez de
  delphi_styles lint) ni un StyleBook (con uno no se juzga). AAntes: las
  lineas del form ANTES de la edicion que lo juzga; solo se dicen los que
  esa edicion trae ([] en el lint: todos). Tras cada edicion iba la lista
  entera, 91 lineas por cambiar una Opacity (V143 de la 1.23.1, medido). Su
  nota entera (DSGN-175 y una linea por lookup), o [] si no hay ninguno, si
  no hay juez (sin el conversor) o si ningun StyleLookup lleva valor (entonces
  ni se le pregunta). ADesigner: el fichero, cuyo nombre da la nota. V75 de
  la 1.23.1. AEstilos: los estilos que el agente dice que ve el form
  (EstilosDeclarados, delphi_designer lint styles=; nil = ninguno): se juzga
  contra ellos y el de la plataforma AUNQUE tome un StyleBook que no se lee o
  sea un frame, con su cabecera (DSGN-192; C3 de la 1.29). }
function NotaDeLookupsSinEstilo(const ADesigner: string; const ALineas, AAntes: TArray<string>;
  const AEstilos: TArray<string> = nil): TArray<string>;
{ Los estilos que un agente dice que ve un form (delphi_designer lint styles=):
  ARuta, un .style de texto o una carpeta con ellos (TextStylesIn, los de
  delphi_styles lint), por la puerta de leer. '' y en ANombres sus StyleName
  como claves (ClaveDeEstilo), por EL lector de un .style (TStyleDoc.Lee); uno
  que el parser del IDE no leeria por lineas como ese lector (FormaDistinta) no
  se cuenta y va en ASinLeer. Si no, la negativa: la puerta, que no exista, que
  no sea un .style de texto o que no salga ningun nombre (DSGN-193). Un frame y
  un form con un StyleBook que no se lee no tenian quien juzgara sus lookups
  (informe del 7-nov: 167 sin juzgar). C3 de la 1.29 }
function EstilosDeclarados(const ARuta: string; out ANombres, ASinLeer: TArray<string>): string;

type
  TClaseRc = (crRecurso, crInclude);
  { Lo que un .rc hace leer a brcc32: un recurso NOMBRE TIPO [banderas]
    FICHERO, o un #include / RCINCLUDE (Tipo dice cual). Linea, 1-based;
    Fichero tal cual lo escribe el .rc, sin comillas. PorMacro: el fichero
    de un recurso es el nombre de un #define de antes (X RCDATA F), que
    brcc32 expande y esta lectura no: no se sabe que fichero es. }
  TEntradaRc = record
    Clase: TClaseRc;
    Linea: Integer;
    Nombre, Tipo, Fichero: string;
    Banderas: TArray<string>; // las de memoria (DISCARDABLE...) de una entrada de lista
    PorMacro: Boolean;
    Citado: Boolean; // el fichero vino entre comillas (lista), no como macro o palabra
  end;
  TLecturaRc = record
    Entradas: TArray<TEntradaRc>;
    { todo lo que podria nombrar un fichero: el de cada entrada, y cada
      cadena o palabra con forma de ruta - la puerta de leer no apuesta por
      la gramatica: la de brcc32 es mas rica que esta }
    Rutas: TArray<string>;
    { La primera cosa que NO es una entrada de lista (NOMBRE TIPO [banderas] mas
      un fichero entre comillas): una directiva, un #include o RCINCLUDE, un
      bloque, LANGUAGE...; o un recurso cuyo fichero es una macro o no va entre
      comillas. '' si todo el .rc es una lista. Solo lo mira delphi_styles (V54,
      lista blanca); el build de un proyecto admite un .rc completo. }
    Rechazo: string;
    RechazoLinea: Integer;
  end;

{ LA lectura de un .rc: la de la segunda barrera de delphi_styles build
  (RcPathsDenied) y la del lint de estilos. La puerta es brcc32 en su
  contenedor (CompilaRcEnContenedor): esto es una gramatica nuestra, porque
  brcc32 no dice que va a leer. La suya, medida el 18-oct-2026: lee por
  TOKENS - el fichero puede ir en otra linea, con banderas de memoria delante
  (PRELOAD LOADONCALL FIXED MOVEABLE DISCARDABLE PURE IMPURE; SHARED y
  NONSHARED las toma por fichero), dos recursos en una linea, RCINCLUDE con y
  sin comillas -, los comentarios // y /* */ no lo son dentro de una cadena,
  no decodifica escapes, y tiene preprocesador (#define, ##...), que esta
  lectura no sigue (lo que nombra una directiva si va a Rutas). Eran dos
  regex de linea, una por lector: 'LOGO RCDATA
  DISCARDABLE "falta.png"' no lo veia ninguna (3c del censo de jueces). }
function LeeRc(const ATexto: string): TLecturaRc;

{ LA segunda barrera sobre un .rc: cada fichero que nombra (LeeRc: los
  recursos, los #include y RCINCLUDE, y lo que parece una ruta), resuelto
  contra la carpeta del .rc, por la puerta de leer con ALugares (la jaula; el
  build, Lsp.Puertas.LUGARES_DEL_BUILD: lo que lee porque lo dice el proyecto),
  siguiendo los #include hasta 8 niveles. ACarpetaDentro, si va: ademas,
  DENTRO de esa carpeta por las rutas reales (STYLE-052: delphi_styles build
  compila una COPIA de la carpeta de estilos y fuera de ella no hay nada).
  '' = limpio. La escribio delphi_styles (Mcp.Tools.Styles.RcPathsDenied,
  25-ago-2026, medido con win.ini y el settings.ini del servidor dentro de un
  .res); el build pregunta por el .rc de cada RcCompile con ella (1.21.2).
  ATextoTope: si va, es el texto del .rc TOPE ya en memoria (no se relee de
  ARc); ARc solo da la carpeta base y el nombre. Lo usa CompilaRcEnContenedor
  para juzgar el .rc que COMPONE el servidor (RcCompuesto) antes de compilarlo
  -lo que de verdad ve brcc32-, sin una tercera lectura del original que abriria
  una carrera (revisor V54, TOCTOU). }
function RcLecturasDenegadas(const ARc: string; const ACarpetaDentro: string = '';
  const ATextoTope: string = ''; const ALugares: TLugaresDeTexto = [ltJaula];
  const AOtrasBases: TArray<string> = nil): string;

{ EL escritor del .rc que compila brcc32 en delphi_styles: la inversa de LeeRc,
  una linea de lista (NOMBRE TIPO [banderas] fichero-entre-comillas) por cada
  entrada. V54 de la 1.23. }
function RcCompuesto(const ALectura: TLecturaRc): string;

implementation

uses
  Lsp.Busqueda,
  System.IOUtils,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  Lsp.BuildRunner,
  Lsp.Guard,
  Lsp.Pascal, // EL identificador: ValidStyleValue
  Lsp.DesignerForma, // DesignerShapeOf: la forma en disco de un designer, y de un .style
  Lsp.Texts,
  Lsp.Casa,
  Lsp.Mascara,
  Lsp.Codificacion,
  Lsp.Deteccion, // EncDeFicheroNuevo: la codificacion de un .style que no estaba
  Lsp.Args, // PrimerTrozo: el nombre de una macro del .rc
  Lsp.Rutas, // RutaDesde: EL resolutor de una ruta leida de un fichero
  Lsp.DesignerMeta, // TRaizDeDiseno: un frame (LookupsDeDesigner)
  Lsp.ProjectUnits, // RaizDeDesigner: EL lector de la raiz de un designer
  Lsp.ProcessLaunch,
  Lsp.Sandbox,      // el contenedor del conversor de estilos
  Lsp.FormRender,   // CajaDeLosAyudantes: la caja desde la que corre
  Lsp.ShaCache,     // DiskStamp y HuellaParaNombre: la huella del conversor, en el nombre de su cache
  MCPServer.Logger,
  Lsp.Listas,
  Lsp.NetDrives, // SinBarraFinal: la raiz de una unidad conserva su barra
  Lsp.References, // WalkBajoLaRaiz: EL paseo de un arbol de codigo, sin papelera ni artefactos
  Lsp.Lineas,
  Lsp.MemoriaDeLaLlamada;

{ TStyleObj }

constructor TStyleObj.Create;
begin
  inherited;
  Children := TObjectList<TStyleObj>.Create(True);
end;

destructor TStyleObj.Destroy;
begin
  Children.Free;
  inherited;
end;

function TStyleObj.Child(const AName: string; AExcepto: TStyleObj): TStyleObj;
var
  C: TStyleObj;
begin
  for C in Children do
    if (C <> AExcepto) and ((ClaveDeEstilo(C.StyleName) = ClaveDeEstilo(AName)) or
       ((C.ObjName <> '') and MismoIdentificador(C.ObjName, AName))) then
      Exit(C);
  Result := nil;
end;

function TStyleObj.ParteConNombre(const AName: string; AExcepto: TStyleObj): TStyleObj;
begin
  for var C in Children do
  begin
    if (C <> AExcepto) and (C.StyleName <> '') and (ClaveDeEstilo(C.StyleName) = ClaveDeEstilo(AName)) then
      Exit(C);
    Result := C.ParteConNombre(AName, AExcepto);
    if Result <> nil then
      Exit;
  end;
  Result := nil;
end;

function TStyleObj.NombresParaFmx: TArray<string>;
var
  L: TList<string>;

  // TStyleIndexer.Rebuild (FMX.Types): uno sin nombre no presta prefijo a los suyos
  procedure Recorre(O: TStyleObj; const APadre: string);
  begin
    for var C in O.Children do
    begin
      var Suyo := ClaveDeEstilo(C.StyleName);
      if Suyo <> '' then
      begin
        L.Add(Suyo);
        if APadre <> '' then
          L.Add(APadre + '.' + Suyo);
      end;
      Recorre(C, Suyo);
    end;
  end;

begin
  L := TList<string>.Create;
  try
    Recorre(Self, '');
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

function TStyleObj.Nombrado: string;
begin
  if ObjName <> '' then
    Result := Ruta
  else
    Result := ClassName_;
end;

function TStyleObj.Ruta: string;
begin
  Result := ObjName;
  var P := Parent;
  while P <> nil do
  begin
    if P.EsFrameIncrustado then
      Result := P.ObjName + '.' + Result;
    P := P.Parent;
  end;
end;

function TStyleObj.EsFrameIncrustado: Boolean;
begin
  Result := (Clave = 'inline') or FrameHeredado;
end;

function TStyleObj.CadenaDesdeLaRaiz: string;
begin
  Result := ObjName;
  var P := Parent;
  while (P <> nil) and (P.Parent <> nil) do
  begin
    Result := P.ObjName + '.' + Result;
    P := P.Parent;
  end;
end;

{ TStyleDoc }

constructor TStyleDoc.Create(const APath: string);
begin
  inherited Create;
  FPath := TPath.GetFullPath(APath);
  Reload;
end;

constructor TStyleDoc.CreateVacio;
begin
  inherited Create;
end;

class function TStyleDoc.Nuevo(const APath: string): TStyleDoc;
begin
  Result := DeTexto('object TStyleContainer'#13#10'end'#13#10);
  Result.FPath := TPath.GetFullPath(APath);
  Result.FEnc := EncDeFicheroNuevo(APath);
end;

class function TStyleDoc.DeTexto(const AText: string): TStyleDoc;
begin
  Result := TStyleDoc.CreateVacio;
  Result.FPath := '';
  Result.FEnc := EncName(ekUtf8);
  Result.FEol := SaltoDominante(AText);
  Result.FLines := SplitToLines(AText);
  Result.FLeidas := Copy(Result.FLines);
  Result.Parse;
end;

class function TStyleDoc.Lee(const APath: string; out ADoc: TStyleDoc): string;
begin
  ADoc := nil;
  ADoc := TStyleDoc.Create(APath);
  try
    Result := ADoc.FormaDistinta;
  except
    FreeAndNil(ADoc);
    raise;
  end;
  if Result <> '' then
    FreeAndNil(ADoc);
end;

class function TStyleDoc.LeeONil(const APath: string): TStyleDoc;
begin
  Result := nil;
  try
    if Lee(APath, Result) <> '' then
      Result := nil; // (Lee ya lo libero)
  except
    Result := nil; // Lee no deja nada vivo al lanzar
  end;
end;

function TStyleDoc.FormaDistinta: string;
begin
  Result := FormaDistintaDeLineas(FLeidas, TPath.GetFileName(FPath));
end;

destructor TStyleDoc.Destroy;
begin
  FRoot.Free;
  inherited;
end;

procedure TStyleDoc.Reparsea;
begin
  FreeAndNil(FRoot);
  Parse;
end;

procedure TStyleDoc.Reload;
var
  Text, Err: string;
begin
  FreeAndNil(FRoot);
  // Un .dfm BINARIO se lee al vuelo como texto (la conversion del IDE) y se
  // recuerda: Guarda lo rechaza, que guardar texto sobre un binario sin decirlo
  // es cambiarle el formato a escondidas; to-text lo hace a la vista.
  FBinaryOnDisk := IsBinaryDesignerFile(FPath);
  // por EL lector de designers (Lsp.Puertas.TextoDeDesigner): binario o texto
  Err := TextoDeDesigner(FPath, Text, FEnc);
  if Err <> '' then
    raise Exception.Create(Err);
  if FBinaryOnDisk then
    FEnc := 'binario';
  FEol := SaltoDominante(Text);
  FLines := SplitToLines(Text); // el troceador de todos: un CR suelto es salto
  FLeidas := Copy(FLines); // copia: un array dinamico se comparte, no se copia al escribir
  Parse;
end;

function TStyleDoc.Clasificadas: TArray<TLineaForm>;
begin
  if (FLines = nil) or (Pointer(FFormDe) <> Pointer(FLines)) then
  begin
    FForm := LineasDeForm(FLines);
    FFormDe := FLines;
  end;
  Result := FForm;
end;

procedure TStyleDoc.Parse;
var
  I, Depth: Integer;
  Cur, O: TStyleObj;
  Form: TArray<TLineaForm>;
  Estilo: string;
begin
  FRoot := nil;
  Cur := nil;
  Depth := -1;
  // EL lector de las lineas: lo de dentro de un valor - una coleccion con sus
  // items, una cadena partida, una lista, un bloque binario - no abre ni
  // cierra objetos. Aqui se cerraba una coleccion con cualquier linea acabada
  // en '>' y un '= {' dentro de una cadena abria un bloque binario hasta el
  // final (revision de la 1.17.0, medido en vivo)
  Form := Clasificadas;
  for I := 0 to High(FLines) do
    case Form[I].Clase of
      clfObjeto:
        begin
          // un segundo objeto de fuera: no es un fichero de una raiz, y lo de
          // detras no se lee (se reasignaba la raiz y la anterior se perdia)
          if (Cur = nil) and (FRoot <> nil) then
            Break;
          O := TStyleObj.Create;
          O.ObjName := Form[I].Nombre;
          O.ClassName_ := Form[I].ClaseObj;
          O.Clave := Form[I].Clave;
          O.StartLine := I + 1;
          O.EndLine := I + 1;
          O.Parent := Cur;
          Inc(Depth);
          O.Depth := Depth;
          if Cur = nil then
            FRoot := O
          else
            Cur.Children.Add(O);
          Cur := O;
        end;
      clfFin:
        if Cur <> nil then
        begin
          Cur.EndLine := I + 1;
          Cur := Cur.Parent;
          Dec(Depth);
        end;
      clfPropiedad:
        if (Cur <> nil) and (Cur.StyleName = '') and (Form[I].Coleccion = 0) and
           SameText(Form[I].Prop, 'StyleName') and
           // el valor ENTERO: uno largo va en trozos en las lineas de debajo,
           // como lo escribe el IDE y set/clone (segunda revision de la 1.17.0)
           LeeLiteralDeForm(ValorEnteroDe(FLines, Form, I), Estilo) then
          Cur.StyleName := Estilo;
    end;
  if FRoot = nil then
  begin
    FRoot := TStyleObj.Create;
    FRoot.ClassName_ := '';
  end;
  AplicaFramesHeredados;
end;

procedure TStyleDoc.AplicaFramesHeredados;

  procedure Marca(O: TStyleObj);
  begin
    if (O.Parent <> nil) and SameText(O.Clave, 'inherited') and (O.ObjName <> '') then
    begin
      var Clave := O.CadenaDesdeLaRaiz;
      O.FrameHeredado := False;
      for var S in FFramesHeredados do
        if MismoIdentificador(S, Clave) then
          O.FrameHeredado := True;
    end;
    for var K in O.Children do
      Marca(K);
  end;

begin
  if (FRoot <> nil) and (Length(FFramesHeredados) > 0) then
    Marca(FRoot);
end;

procedure TStyleDoc.MarcaFramesHeredados(const AClaves: TArray<string>);
begin
  FFramesHeredados := Copy(AClaves);
  AplicaFramesHeredados;
end;

function TStyleDoc.Styles: TArray<TStyleObj>;
begin
  Result := FRoot.Children.ToArray;
end;

function TStyleDoc.FindStyle(const AStyleName: string): TStyleObj;
var
  O: TStyleObj;
begin
  for O in FRoot.Children do
    if ClaveDeEstilo(O.StyleName) = ClaveDeEstilo(AStyleName) then
      Exit(O);
  Result := nil;
end;

function TStyleDoc.Resolve(const AStyleName, AChildPath: string; out AErr: string): TStyleObj;
var
  Seg: string;
begin
  AErr := '';
  Result := FindStyle(AStyleName);
  if Result = nil then
  begin
    // un objeto con ESE nombre y sin StyleName: FMX tira el nombre al cargar
    // un estilo (TStyleReader.SetName, medido en su fuente) y su indice solo
    // mira StyleName, asi que nadie lo encuentra; se dice, en vez de "no hay"
    // (informe de Hermes, 1.18.2: entradas 'inherited cardstyle: TLayout')
    for var O in FRoot.Children do
      if (O.StyleName = '') and (O.ObjName <> '') and SameText(O.ObjName, AStyleName) then
      begin
        AErr := MsgFmt(SR_STYLE_SOLO_NOMBRE_FMT, [AStyleName, TPath.GetFileName(FPath), O.ObjName,
          O.StartLine, O.EndLine, O.ObjName]);
        Exit;
      end;
    AErr := MsgFmt(SR_STYLE_NINGUN_ESTILO_STYLENAME_FMT, [AStyleName, TPath.GetFileName(FPath)]);
    Exit;
  end;
  var Tramos := AChildPath.Split(['\', '/'], TStringSplitOptions.ExcludeEmpty);
  // un child= de solo barras no nombra ninguna parte: se tomaba por el estilo entero, y delete lo borraba
  // contestando que era una parte (revisor final de la 1.37)
  if (AChildPath.Trim <> '') and (Length(Tramos) = 0) then
  begin
    AErr := MsgFmt(SR_STYLE_NO_TIENE_UNA_PARTE_FMT, [AStyleName, AChildPath.Trim, AChildPath]);
    Exit(nil);
  end;
  for Seg in Tramos do
  begin
    Result := Result.Child(Seg.Trim);
    if Result = nil then
    begin
      AErr := MsgFmt(SR_STYLE_NO_TIENE_UNA_PARTE_FMT, [AStyleName, Seg.Trim, AChildPath]);
      Exit;
    end;
  end;
end;

function TStyleDoc.BlockText(AObj: TStyleObj): string;
const
  // un bloque binario de hasta estas lineas se ensena entero: no estorba (un color, una fuente)
  BINARIO_CORTO = 4;
var
  I: Integer;
  L: TStringList;
  Form: TArray<TLineaForm>;
begin
  Form := Clasificadas;
  L := TStringList.Create;
  try
    // cada linea con su numero, como delphi_read (CitaDeLinea): es lo que se
    // copia para un ancla, y el filtro la deja tal cual. Salia sin numero y
    // enmascarada: una ruta de un valor (Picture.FileName) salia srvd: y el
    // ancla no casaba con el disco (revision de la 1.13.0; David: el get de
    // delphi_designer como delphi_read - y el de delphi_styles, su gemelo)
    // ...menos el hexadecimal de una imagen: el get de un TImage con un fondo de 2,5 MB eran 39.000 lineas
    // que a nadie le dicen nada (V25 de la 1.41). Su primera linea si, y en lugar de las demas, cuantas son
    I := AObj.StartLine - 1;
    while I < AObj.EndLine do
    begin
      L.Add(CitaDeLinea(I + 1, FLines[I]));
      if (Form[I].Clase = clfPropiedad) and Form[I].Valor.StartsWith('{') and (Form[I].Fin - I > BINARIO_CORTO) then
      begin
        var Cifras := 0;
        for var K := I + 1 to Form[I].Fin do
          Inc(Cifras, Length(FLines[K].Trim.TrimRight(['}'])));
        L.Add(MsgFmt(SN_DSGN_BINARIO_SIN_ENSENAR_FMT, [I + 2, Form[I].Fin + 1, Cifras div 2]));
        I := Form[I].Fin;
      end;
      Inc(I);
    end;
    Result := string.Join(#10, L.ToStringArray);
  finally
    L.Free;
  end;
end;

// la linea (0-based) donde acaba el nivel propio de AObj: la de su primer
// hijo o la de su end
function FinDePropiedades(AObj: TStyleObj): Integer;
begin
  Result := AObj.EndLine - 1;
  if AObj.Children.Count > 0 then
    Result := AObj.Children[0].StartLine - 1;
end;

{ La propiedad AProp del nivel PROPIO de AObj - las lineas tras su cabecera
  y antes de su primer hijo, fuera de sus colecciones - y las lineas que
  ocupa su valor, AIni y AFin (0-based), por EL lector de las lineas
  (AForm): una lista, un bloque binario, una coleccion o una cadena partida
  ocupan varias, y lo de dentro de un valor no es del nivel propio (el
  'Caption =' de un item pasaba por el del objeto, y un set dejaba debajo el
  resto de un valor partido: delphi_designer set, 1.17.0). False si no esta. }

{ ...cada vez que esta: dos, cuando su clase la define con DefineProperties
  ademas de publicarla - ImageIndex de una accion FMX (FMX.ActnList), Left y
  Top de un form FMX: 14 forms de los Samples, medido el 18-oct-2026 - o
  cuando se escribio a mano. El lector del IDE las lee todas en orden y se
  queda con la ULTIMA: set cambiaba la primera y contestaba ok sin efecto. }
function ClavesConItems(AObj: TStyleObj; const AForm: TArray<TLineaForm>): TArray<TPropiedadConClave>; forward;

function RangosDePropiedad(AObj: TStyleObj; const AForm: TArray<TLineaForm>;
  const AProp: string): TArray<TRangoDeLineas>;
var
  I, Stop: Integer;
  R: TRangoDeLineas;
begin
  Result := [];
  // una propiedad de un ITEM, por su clave (Columns[5].Header.Text): la linea que
  // compone EL recorrido de los items con esa clave (C5 de la 1.34)
  if EsClaveDeItem(AProp) then
  begin
    for var P in ClavesConItems(AObj, AForm) do
      if MismaClaveDePropiedad(P.Clave, AProp) then
      begin
        R.Prop := AForm[P.Linea].Prop;
        R.Ini := P.Linea;
        R.Fin := AForm[P.Linea].Fin;
        Result := Result + [R];
      end;
    Exit;
  end;
  Stop := FinDePropiedades(AObj);
  // AProp '' = todas (TStyleDoc.Propiedades)
  for I := AObj.StartLine to Min(Stop, Length(AForm)) - 1 do
    if (AForm[I].Clase = clfPropiedad) and (AForm[I].Coleccion = 0) and
       ((AProp = '') or SameText(AForm[I].Prop, AProp)) then
    begin
      R.Prop := AForm[I].Prop;
      R.Ini := I;
      R.Fin := AForm[I].Fin;
      Result := Result + [R];
    end;
end;

// la que cuenta, si esta mas de una vez: la ultima, la que guarda el lector
function RangoDePropiedad(AObj: TStyleObj; const AForm: TArray<TLineaForm>;
  const AProp: string; out AIni, AFin: Integer): Boolean;
var
  Rangos: TArray<TRangoDeLineas>;
begin
  Rangos := RangosDePropiedad(AObj, AForm, AProp);
  Result := Length(Rangos) > 0;
  AIni := -1;
  AFin := -1;
  if Result then
  begin
    AIni := Rangos[High(Rangos)].Ini;
    AFin := Rangos[High(Rangos)].Fin;
  end;
end;

function TStyleDoc.SetProp(AObj: TStyleObj; const AProp, AValue: string; out AWasThere: Boolean): string;
begin
  Result := SetPropTrozos(AObj, AProp, [AValue], AWasThere);
end;

function TStyleDoc.SetPropTrozos(AObj: TStyleObj; const AProp: string; const ATrozos: TArray<string>;
  out AWasThere: Boolean): string;
begin
  Result := PonLineasDePropiedad(AObj, AProp,
    function(ASangria: string): TArray<string>
    begin
      // (la de un item, con el nombre de SU linea: Header.Text de Columns[5].Header.Text)
      Result := LineasDePropiedad(ASangria, PropDeSuLinea(AProp), ATrozos);
    end, AWasThere);
end;

function TStyleDoc.SetPropLineas(AObj: TStyleObj; const AProp: string; const ALineas: TArray<string>;
  out AWasThere: Boolean): string;
begin
  Result := PonLineasDePropiedad(AObj, AProp,
    function(ASangria: string): TArray<string>
    begin
      Result := [];
      for var L in ALineas do
        Result := Result + [ASangria + L];
    end, AWasThere);
end;

function TStyleDoc.PonLineasDePropiedad(AObj: TStyleObj; const AProp: string;
  const ACompone: TFunc<string, TArray<string>>; out AWasThere: Boolean): string;
var
  Ini, Fin, InsertAt, K: Integer;
  Sangria: string;
  Nuevas: TArray<string>;
  L: TList<string>;
  Rangos: TArray<TRangoDeLineas>;
begin
  Rangos := RangosDePropiedad(AObj, Clasificadas, AProp);
  AWasThere := Length(Rangos) > 0;
  // la de un item solo se cambia donde esta: insertada iria al nivel del objeto, fuera
  // de su item (quien llama mira antes que esta; segunda barrera, C5 de la 1.34)
  if not AWasThere and EsClaveDeItem(AProp) then
    raise Exception.Create(MsgFmt(SR_DESIGNER_SET_ITEM_NO_ESCRITA_FMT, [AObj.Nombrado, AProp]));
  // la sangria de la casa de esa linea (Lsp.Lineas); la del nivel si es nueva
  if AWasThere then
    Sangria := LeadingWhite(FLines[Rangos[High(Rangos)].Ini])
  else
    Sangria := SangriaDeNivel(AObj.Depth + 1);
  Nuevas := ACompone(Sangria);
  L := TList<string>.Create;
  try
    L.AddRange(FLines);
    if AWasThere then
      // el valor entero fuera, el nuevo con sus lineas; en CADA una si esta
      // mas de una vez (el lector se queda con la ultima, y el IDE las
      // guarda iguales), de abajo arriba: las de arriba no se mueven
      for K := High(Rangos) downto 0 do
      begin
        L.DeleteRange(Rangos[K].Ini, Rangos[K].Fin - Rangos[K].Ini + 1);
        L.InsertRange(Rangos[K].Ini, Nuevas);
      end
    else
    begin
      // detras de su StyleName si lo tiene (el SUYO: se buscaba en todo el
      // bloque, hijos incluidos), si no justo detras de la cabecera
      InsertAt := AObj.StartLine; // 0-based: la linea DETRAS de la cabecera
      if RangoDePropiedad(AObj, Clasificadas, 'StyleName', Ini, Fin) then
        InsertAt := Fin + 1;
      L.InsertRange(InsertAt, Nuevas);
    end;
    FLines := L.ToArray;
  finally
    L.Free;
  end;
  Result := Nuevas[0];
end;

function TStyleDoc.DeleteProp(AObj: TStyleObj; const AProp: string): Boolean;
var
  K: Integer;
  L: TList<string>;
  Rangos: TArray<TRangoDeLineas>;
begin
  // todas las veces que esta (RangosDePropiedad), de abajo arriba
  Rangos := RangosDePropiedad(AObj, Clasificadas, AProp);
  Result := Length(Rangos) > 0;
  if not Result then
    Exit;
  L := TList<string>.Create;
  try
    L.AddRange(FLines);
    for K := High(Rangos) downto 0 do
      L.DeleteRange(Rangos[K].Ini, Rangos[K].Fin - Rangos[K].Ini + 1);
    FLines := L.ToArray;
  finally
    L.Free;
  end;
end;

procedure TStyleDoc.CloneStyle(ASrc: TStyleObj; const ANewName: string);
var
  Block: TList<string>;
  I, Ini, Fin: Integer;
  L: TList<string>;
  Nuevas: TArray<string>;
begin
  Block := TList<string>.Create;
  L := TList<string>.Create;
  try
    // su StyleName, el SUYO y entero (uno largo va en trozos), por los
    // compositores de la casa: se escribia a mano entre comillas, sin #N ni
    // trozos, y se tomaba la primera linea StyleName del bloque aunque fuera
    // la de un hijo (revision de la 1.17.0)
    Nuevas := LineasDePropiedad(SangriaDeNivel(ASrc.Depth + 1), 'StyleName',
      TrozosDeLiteral(ANewName));
    if RangoDePropiedad(ASrc, Clasificadas, 'StyleName', Ini, Fin) then
      Nuevas := LineasDePropiedad(LeadingWhite(FLines[Ini]), 'StyleName', TrozosDeLiteral(ANewName))
    else
    begin
      Ini := -1;
      Fin := -1;
    end;
    for I := ASrc.StartLine - 1 to ASrc.EndLine - 1 do
      if I = Ini then
        Block.AddRange(Nuevas)
      else if (Ini < 0) or (I < Ini) or (I > Fin) then
        Block.Add(FLines[I]);
    if Ini < 0 then
      Block.InsertRange(1, Nuevas);
    L.AddRange(FLines);
    L.InsertRange(ASrc.EndLine, Block); // right after the source block
    FLines := L.ToArray;
  finally
    L.Free;
    Block.Free;
  end;
end;

function TStyleDoc.ObjetoDeNombre(const AName: string; ATambienEnFrames: Boolean): TStyleObj;

  function Busca(O: TStyleObj): TStyleObj;
  begin
    if (O.ObjName <> '') and MismoIdentificador(O.ObjName, AName) then
      Exit(O);
    for var K in O.Children do
    begin
      Result := Busca(K);
      if Result <> nil then
        Exit;
    end;
    Result := nil;
  end;

  // ANombre debajo de O, sin bajar a un frame en linea (el suyo lo nombra la
  // ruta: es del frame)
  function BuscaEnSuDueno(O: TStyleObj; const ANombre: string): TStyleObj;
  begin
    for var K in O.Children do
    begin
      if (K.ObjName <> '') and MismoIdentificador(K.ObjName, ANombre) then
        Exit(K);
      if not K.EsFrameIncrustado then
      begin
        Result := BuscaEnSuDueno(K, ANombre);
        if Result <> nil then
          Exit;
      end;
    end;
    Result := nil;
  end;

begin
  Result := nil;
  if (FRoot = nil) or (AName = '') then
    Exit;
  // a secas, el del form: el mismo, o uno de su dueno (sin bajar a un frame
  // en linea); los de dentro de un frame, solo si se piden
  if Pos('.', AName) = 0 then
  begin
    if (FRoot.ObjName <> '') and MismoIdentificador(FRoot.ObjName, AName) then
      Exit(FRoot);
    Result := BuscaEnSuDueno(FRoot, AName);
    if (Result = nil) and ATambienEnFrames then
      Result := Busca(FRoot);
    Exit;
  end;
  // una ruta: cada trozo en el dueno del anterior, y todos menos el ultimo,
  // frames en linea
  Result := FRoot;
  var Trozos := AName.Split(['.']);
  for var I := 0 to High(Trozos) do
  begin
    Result := BuscaEnSuDueno(Result, Trozos[I].Trim);
    if (Result = nil) or ((I < High(Trozos)) and not Result.EsFrameIncrustado) then
      Exit(nil);
  end;
end;

function TStyleDoc.TextoDe(const ALines: TArray<string>): string;
begin
  Result := string.Join(FEol, ALines);
end;

procedure TStyleDoc.SetLines(const ALines: TArray<string>);
begin
  FLines := Copy(ALines);
end;

function TStyleDoc.PropLines(AObj: TStyleObj; const AProp: string; out AIni, AFin: Integer): Boolean;
begin
  Result := RangoDePropiedad(AObj, Clasificadas, AProp, AIni, AFin);
end;

function TStyleDoc.Propiedades(AObj: TStyleObj; out ADesde, AHasta: Integer): TArray<TRangoDeLineas>;
begin
  ADesde := AObj.StartLine;
  AHasta := FinDePropiedades(AObj) - 1;
  Result := RangosDePropiedad(AObj, Clasificadas, '');
end;

function PrefijoDeItem(const AColeccion: string; AIndice: Integer): string;
begin
  Result := AColeccion + '[' + IntToStr(AIndice) + '].';
end;

{ Una clave de propiedad como se compara: cada Coleccion[N] recompuesta por SU
  compositor (PrefijoDeItem: el indice por su valor) y todo plegado como un nombre de
  Pascal (ClaveDeIdentificador). }
function ClaveNormal(const AProp: string): string;
begin
  Result := '';
  var Trozos := AProp.Trim.Split(['.']);
  for var I := 0 to High(Trozos) do
  begin
    var T := Trozos[I];
    var A := T.IndexOf('[');
    if (A > 0) and T.EndsWith(']') then
      Result := Result + PrefijoDeItem(T.Substring(0, A), StrToIntDef(T.Substring(A + 1, T.Length - A - 2), -1))
    else
      Result := Result + T + (if I < High(Trozos) then '.' else '');
  end;
  Result := ClaveDeIdentificador(Result);
end;

function MismaClaveDePropiedad(const A, B: string): Boolean;
begin
  Result := ClaveNormal(A) = ClaveNormal(B);
end;

function EsDeLaColeccion(const AClave, AColeccion: string): Boolean;
begin
  Result := EsClaveDeItem(AClave) and ClaveNormal(AClave).StartsWith(ClaveNormal(AColeccion) + '[');
end;

function EsClaveDeItem(const AProp: string): Boolean;
var
  Trozos: TArray<string>;
begin
  Result := False;
  Trozos := AProp.Trim.Split(['.']);
  if Length(Trozos) < 2 then
    Exit;
  for var I := 0 to High(Trozos) do
  begin
    var T := Trozos[I];
    var A := T.IndexOf('[');
    if A < 0 then
    begin
      if not EsIdentificador(T, False) then
        Exit(False);
      Continue;
    end;
    // Coleccion[N]: nunca el ultimo trozo (la propiedad es la de dentro del item)
    if (I = High(Trozos)) or not T.EndsWith(']') or not EsIdentificador(T.Substring(0, A), False) then
      Exit(False);
    var N := T.Substring(A + 1, T.Length - A - 2);
    if N = '' then
      Exit(False);
    for var C in N do
      if not CharInSet(C, ['0'..'9']) then
        Exit(False);
    Result := True;
  end;
end;

function PropDeSuLinea(const AProp: string): string;
begin
  var P := AProp.LastIndexOf('].');
  if P < 0 then
    Result := AProp
  else
    Result := AProp.Substring(P + 2);
end;

{ EL recorrido de las propiedades de AObj con las de los items de sus colecciones,
  cada una con su CLAVE (PrefijoDeItem: Columns[2].Title.Caption) y su linea; Valor
  vacio. Las COLECCIONES tambien, marcadas (EsColeccion): las de dentro de un item
  tienen su linea, y su set la niega por lo que es (DSGN-252; sin ella decia "no hay
  linea", revisores del cierre de la 1.34). Lo pregunta PropiedadesConItems (que le
  pone el valor y deja fuera las colecciones) y el lector de una clave de item
  (RangosDePropiedad: set de Columns[5].Header.Text, C5 de la 1.34): la clave que se
  lee es la que se compone aqui, por construccion. }
function ClavesConItems(AObj: TStyleObj; const AForm: TArray<TLineaForm>): TArray<TPropiedadConClave>;
var
  Abiertas: TArray<string>;   // las colecciones abiertas, de fuera a dentro (su propiedad)
  Fines, Items: TArray<Integer>; // la linea de su '>' y el item en que se va (-1: ninguno)
  P: TPropiedadConClave;
begin
  Result := [];
  Abiertas := [];
  Fines := [];
  Items := [];
  for var I := AObj.StartLine to Min(FinDePropiedades(AObj), Length(AForm)) - 1 do
  begin
    // las que ya se cerraron: su '>' quedo atras (su Fin, por EL lector)
    while (Length(Fines) > 0) and (I > Fines[High(Fines)]) do
    begin
      SetLength(Abiertas, Length(Abiertas) - 1);
      SetLength(Fines, Length(Fines) - 1);
      SetLength(Items, Length(Items) - 1);
    end;
    case AForm[I].Clase of
      clfItem:
        if Length(Items) > 0 then
          Items[High(Items)] := Items[High(Items)] + 1;
      clfPropiedad:
        begin
          var Prefijo := '';
          for var K := 0 to High(Abiertas) do
            Prefijo := Prefijo + PrefijoDeItem(Abiertas[K], Items[K]);
          if AForm[I].Valor.StartsWith('<') then
          begin
            P.Clave := Prefijo + AForm[I].Prop;
            P.Valor := '';
            P.Linea := I;
            P.EsColeccion := True;
            Result := Result + [P];
            // una coleccion: sus items, por dentro ('<>', vacia, no abre nada)
            if AForm[I].Fin > I then
            begin
              Abiertas := Abiertas + [AForm[I].Prop];
              Fines := Fines + [AForm[I].Fin];
              Items := Items + [-1];
            end;
          end
          else
          begin
            P.Clave := Prefijo + AForm[I].Prop;
            P.Valor := '';
            P.Linea := I;
            P.EsColeccion := False;
            Result := Result + [P];
          end;
        end;
    end;
  end;
end;

function TStyleDoc.PropiedadesConItems(AObj: TStyleObj): TArray<TPropiedadConClave>;
var
  Form: TArray<TLineaForm>;
begin
  Form := Clasificadas;
  // las colecciones no: sus items van por su clave (lo de siempre, loadWritten)
  Result := [];
  for var P in ClavesConItems(AObj, Form) do
    if not P.EsColeccion then
      Result := Result + [P];
  for var N := 0 to High(Result) do
  begin
    var I := Result[N].Linea;
    Result[N].Valor := ValorEnteroDe(FLines, Form, I);
    // una lista o un bloque binario: su valor ENTERO, no su primera linea, que
    // es '(' en todas - lo que comparan quienes preguntan si cambio algo (set
    // de una lista que ya habia: 'nada cambia', P4 y C8 de la 1.32.0)
    // (EL juez de un valor de bloque, Lsp.DesignerBin.EsValorDeBloque: aqui se
    // preguntaba a mano y la fila de paisaje no lo veia; F6 del cierre de la
    // 1.34. Una coleccion ya va por su rama, en ClavesConItems)
    if EsValorDeBloque(Result[N].Valor) then
      for var K := I + 1 to Form[I].Fin do
        Result[N].Valor := Result[N].Valor + ' ' + FLines[K].Trim;
  end;
end;

function TStyleDoc.ValorDe(AObj: TStyleObj; const AProp: string; out AFound: Boolean): string;
var
  Ini, Fin: Integer;
begin
  Result := '';
  AFound := PropLines(AObj, AProp, Ini, Fin);
  if AFound then
    Result := ValorEnteroDe(FLines, Clasificadas, Ini);
end;

function TStyleDoc.LiteralDe(AObj: TStyleObj; const AProp: string): string;
var
  Hay: Boolean;
begin
  if not LeeLiteralDeForm(ValorDe(AObj, AProp, Hay), Result) then
    Result := '';
end;

procedure TStyleDoc.DeleteStyle(AObj: TStyleObj);
var
  L: TList<string>;
begin
  L := TList<string>.Create;
  try
    L.AddRange(FLines);
    L.DeleteRange(AObj.StartLine - 1, AObj.EndLine - AObj.StartLine + 1);
    FLines := L.ToArray;
  finally
    L.Free;
  end;
end;

function TStyleDoc.Guarda: string;
begin
  if FBinaryOnDisk then
    Exit(MsgFmt(SR_STYLE_BINARIO_NO_SE_GUARDA_FMT, [TPath.GetFileName(FPath)]));
  // los bytes que se juzgan son los que se escriben
  var Texto := TextoDe(FLines);
  Result := JuicioDelParser(Texto);
  if Result <> '' then
    Exit;
  PatchSaveText(FPath, Texto, FEnc);
  Reload;
end;

function TStyleDoc.JuicioDelParser(const ATexto: string): string;
begin
  // lo LEIDO, por lineas como lo lee el parser del IDE: si no, lo que se va
  // a escribir se compuso sobre otras lineas (DSGN-160). La segunda barrera
  // de quien abre con Lee, y la de quien no
  Result := FormaDistinta;
  if Result <> '' then
    Exit;
  // EL juez de antes de escribir (Lsp.DesignerBin.NegativaDelParser); si ya
  // no se leia, se dice asi (el arreglo es otro: delphi_edit)
  // ...en la codificacion en que lo ESCRIBIRA su escritor (EncAlEscribir: un form
  // ASCII que recibe un nombre con acento pasa a UTF-8 con BOM, T6 de la 1.34), no
  // en la leida: con ella el parser negaba lo que el escritor iba a dejar bien
  var Enc := FEnc;
  if TFile.Exists(FPath) then
    try
      Enc := EncName(EncAlEscribir(FPath, EncKindOf(FEnc), LeeBytes(FPath, [ltJaula]), True, ATexto));
    except
      // fuera de la jaula no se escribe (lo niega el escritor): se juzga en la leida
    end;
  Result := NegativaDelParser(TPath.GetFileName(FPath), TextoDe(FLeidas), ATexto, Enc, True);
end;

{ ---- files ---- }

function ValidStyleValue(const AValue: string): Boolean;
begin
  // LO que lee EL parser del IDE como valor de una linea (Lsp.DesignerBin.
  // EsValorDeUnaLinea): numero, cadena, identificador, conjunto, y una lista, un
  // binario o una coleccion cerrados. Eran regex propias junto a sus jueces, y
  // '[a,,b]' pasaba para que el parser lo negara despues con otro mensaje (F11 del
  // cierre de la 1.34); antes, un 1e3 no era numero y un 'abc sin cerrar era
  // cadena (1.17.0), y '(a, b' o '{ 0102' dejaban el .style sin abrir (E10, 1.18.0).
  // Una CADENA, por EL lector de literales (LeeLiteralDeForm): el parser tiene un tope
  // de 4095 por linea y el escritor la parte en trozos de 64 (un Hint de 5000, R1 de
  // test_designer_edit: lo nego el parser en la primera version de F11, medido)
  Result := EsLiteralDeForm(AValue.Trim) or EsValorDeUnaLinea(AValue.Trim);
end;

function IsBinaryStyle(const APath: string): Boolean;
var
  B: TBytes;
begin
  // su cabecera por EL lector de cabeceras (Lsp.DesignerForma)
  B := PrimerosBytes(APath, 9);
  if Length(B) < 9 then
    Exit(False);
  // La forma la dice DesignerShapeOf (la cabecera de recurso FF 0A 00, el
  // flujo TPF0): solo $FF tomaba por binario un .style de TEXTO guardado en
  // UTF-16 (FF FE), y un TPF0 a pelo por texto (2.2 de la 1.18.0). FMX_STYLE
  // es la firma propia de un estilo FMX compilado: nueve bytes ASCII, que no
  // piden ninguna pagina ANSI (aqui habia otra definicion, TEncoding.ANSI; r5
  // de la 1.18.0).
  Result := (DesignerShapeOf(B) <> dsText) or (TEncoding.ASCII.GetString(B) = 'FMX_STYLE');
end;

{ Si un .style es de TEXTO (lo que lint y build trabajan): ni el .bin.style que
  escribe el conversor ni uno binario por su contenido. Estaba dos veces, en la lista
  de una carpeta y en la cuenta de sus subcarpetas (revisor del paisaje de la 1.29.1) }
function EsEstiloDeTexto(const AFichero: string): Boolean;
begin
  // la cola de una RUTA, por la clave de las rutas (ClaveDeRuta), no por el pliegue
  // del idioma de lo que no es ruta (test_paisaje, V105)
  // su contenido, solo tras LA puerta de leer: uno que la puerta niega (un enlace
  // duro a un estilo de fuera) cuenta por su nombre, y quien lo lee lo dice
  // ilegible. Mirado a pelo, desaparecia si era binario y salia ilegible si era de
  // texto: el oraculo de F1 (revisores de la 1.30.1)
  Result := not ClaveDeRuta(AFichero).EndsWith(ClaveDeRuta(COLA_DE_ESTILO_BINARIO)) and
    ((ReadPathDenied(AFichero) <> '') or not IsBinaryStyle(AFichero));
end;

function TextStylesIn(const ADir: string): TArray<string>;
var
  F: string;
  L: TList<string>;
begin
  L := TList<string>.Create;
  try
    if TDirectory.Exists(ADir) then
      for F in TDirectory.GetFiles(ADir, '*.style') do
        if EsEstiloDeTexto(F) then
          L.Add(F);
    L.Sort;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

function NotaDeEstilosEnSubcarpetas(const ADir: string): string;
const
  // las carpetas que nombra la nota; las demas, contadas
  TOPE = 10;
begin
  Result := '';
  if not TDirectory.Exists(ADir) then
    Exit;
  // SinBarraFinal y no la de la RTL: de 'N:\' dejaba 'N:', y GetFullPath('N:') es la carpeta
  // ACTUAL de esa unidad (test_raiz_unidad); los estilos de la raiz contaban como de debajo
  var Aqui := TPath.GetFullPath(SinBarraFinal(ADir));
  // EL paseo de un arbol de codigo (WalkBajoLaRaiz), no WalkFiles a pelo: WalkFiles ENTRA en
  // la papelera, y la copia que deja un set o un clone conserva su nombre; contaba como "1 more
  // text .style" (Hermes, test completo de la 1.30.1, 2-dic-2026, medido en vivo)
  var N := 0;
  var Carpetas: TArray<string> := [];
  for var F in WalkBajoLaRaiz(ADir, ['*.style']) do
  begin
    var Suya := TPath.GetFullPath(ExtractFileDir(F));
    if not SameFileName(Suya, Aqui) and EsEstiloDeTexto(F) then
    begin
      Inc(N);
      if not RutaEnLista(Suya, Carpetas) then
        Carpetas := Carpetas + [Suya];
    end;
  end;
  if N > 0 then
  begin
    TArray.Sort<string>(Carpetas);
    Result := MsgFmt(SN_STYLES_SUBCARPETAS_FMT, [N, ConTope(Carpetas, '; ', TOPE)]);
  end;
end;

function NingunEstiloDeTexto(const ADir: string): string;
begin
  Result := MsgFmt(SR_STYLES_NO_TEXT_FMT, [ADir]);
  var Debajo := NotaDeEstilosEnSubcarpetas(ADir);
  if Debajo = '' then
    Exit;
  // una negativa con campos: su "error" declara el resultado (ToolsManager,
  // ErrorDelObjeto), como la de delphi_styles build que no convierte
  var O := TJSONObject.Create;
  try
    O.AddPair('error', Result);
    O.AddPair(CAMPO_NOTA_SUBCARPETAS, Debajo);
    Result := O.ToJSON;
  finally
    O.Free;
  end;
end;

const
  {$I ..\StyleConvert\StyleConvertProtocolo.inc}
  // la entrada y la salida del conversor, relativas a la etapa de cada llamada
  CONVERSOR_ENTRADA = 'e.style';
  CONVERSOR_SALIDA = 's.style';
  { la temporal del servidor donde corre cada llamada al conversor }
  ESTILOS_CHECK_SUB = 'styles-check';
  // el conversor no corrio, o no se le entendio: ni SC_RC_OK ni SC_RC_ERROR
  SC_NO_CORRIO = High(Cardinal);
  // lo que puede tardar una orden; un binario, el doble
  CONVERSOR_TIEMPO_MS = 60000;

{ LA llamada al conversor de estilos (DelphiStyleConvert): dentro de un
  contenedor sin capacidades, con ventanas como el renderizador (sin ellas el
  contenedor le niega COM, que en STA crea una ventana oculta, FMX no lee los PNG
  de un estilo -WIC- y en la sesion 0 del servicio reventaba al salir a veces,
  runtime error 216 con su OK ya dicho: medido el 2-nov-2026, 2 de 5 sin ellas y
  0 de 15 con ellas), desde la caja de los ayudantes (Lsp.FormRender), en una
  etapa de ESTA llamada en la casa del
  servidor. Corria fuera, sobre el fichero del agente y en su carpeta (forma 6
  del revisor del paisaje de la 1.26). AEntrada escribe lo que lee en la ruta que
  recibe, en su etapa, por SU escritor (EscribeBytes, EscribeTexto; nil: nada);
  AOrden, la suya (SC_*), y las rutas las pone esto; lo que escribe vuelve en
  AProducido (vacio si nada). Devuelve lo que dijo, sin su PROTOCOL= y con
  ANombre por su entrada; ACodigo, su codigo (SC_RC_*), o SC_NO_CORRIO con el
  motivo si no corrio o es de otra version. }
function CorreStyleConvert(const AOrden: string; const AEntrada: TProc<string>;
  const ANombre: string; ATimeoutMs: Integer; out AProducido: TArray<Byte>;
  out ACodigo: Cardinal): string;
var
  AC: TContenedor;
  Etapa, Caja, PathHijo, Orden, Dijo: string;
  Err: Cardinal;
  Vencido: Boolean;
begin
  AProducido := nil;
  ACodigo := SC_NO_CORRIO;
  if StyleConverterExe = '' then
    Exit(MsgText(SR_STYLES_NO_CONVERTER));
  Result := '';
  Caja := '';
  Etapa := NuevaCarpetaEnCasa(ESTILOS_CHECK_SUB);
  try
    try
      Err := AbreEtapa(Etapa, True, AC); // con ventanas: FMX, ver arriba
      if Err <> 0 then
        Exit(MsgFmt(SR_STYLES_CONVERSOR_CONTENEDOR_FMT, [IntToHex(Err, 8) + ' ' + SysErrorMessage(Err)]));
      Result := CajaDeLosAyudantes(Caja, PathHijo);
      if Result <> '' then
        Exit(MsgFmt(SR_STYLES_CONVERSOR_CONTENEDOR_FMT, [Result]));
      Orden := ComillasSinEscape(TPath.Combine(Caja, TPath.GetFileName(StyleConverterExe))) + ' ' + AOrden;
      if Assigned(AEntrada) then
      begin
        // lo que lee, en su etapa: el conversor no ve nada fuera de ella
        AEntrada(TPath.Combine(Etapa, CONVERSOR_ENTRADA));
        Orden := Orden + ' ' + CONVERSOR_ENTRADA;
      end;
      if AOrden <> SC_CHECK then
        Orden := Orden + ' ' + CONVERSOR_SALIDA;
      Result := CorreAyudante(Orden, Etapa, AC, PathHijo, ATimeoutMs, ACodigo, Vencido);
      // su protocolo: uno de otra version se leeria mal y sin ruido. Uno que murio sin
      // decir nada, o por el plazo, sigue con su codigo
      Dijo := '';
      var Resto: TArray<string> := [];
      for var Linea in SplitToLines(Result) do
        if (Dijo = '') and Linea.StartsWith(SC_PROTOCOL) then
          Dijo := Linea.Substring(Length(SC_PROTOCOL)).Trim
        else
          Resto := Resto + [Linea];
      if DijoOtraVersion(Dijo, SC_PROTOCOLO_VERSION, Result, ACodigo, SC_RC_USO, Vencido) then
      begin
        ACodigo := SC_NO_CORRIO;
        Exit(MsgFmt(SR_STYLES_CONVERSOR_OTRA_VERSION_FMT, [ONinguno(Dijo), SC_PROTOCOLO_VERSION]));
      end;
      Result := string.Join(#10, Resto);
      if ANombre <> '' then
        Result := Result.Replace(CONVERSOR_ENTRADA, ANombre, [rfReplaceAll]);
      if (ACodigo = SC_RC_OK) and (AOrden <> SC_CHECK) and TFile.Exists(TPath.Combine(Etapa, CONVERSOR_SALIDA)) then
        AProducido := LeeBytes(TPath.Combine(Etapa, CONVERSOR_SALIDA), [ltTemporal]);
    except
      // sin Job no corre (fail-closed), o no arranco: no corrio
      on E: Exception do
      begin
        ACodigo := SC_NO_CORRIO;
        Result := MsgFmt(SR_STYLES_CONVERSOR_CONTENEDOR_FMT, [SinNuestraCasa(E.Message)]);
      end;
    end;
  finally
    // lo que no contesto, con su por que, al log: la respuesta solo dice "no se pudo
    // preguntar" (STYLE-060), y un estilo que FMX no carga (SC_RC_ERROR) no es de aqui
    try
      if (ACodigo <> SC_RC_OK) and (ACodigo <> SC_RC_ERROR) then
        TLogger.Warning(MsgFmt(SL_STYLES_CONVERSOR_SIN_RESPUESTA_FMT,
          [AOrden, UIntToStr(ACodigo), PrincipioDeTexto(Result.Trim, 400)]));
      if Caja <> '' then
        SueltaCaja(Caja);
    finally
      // SIEMPRE, aunque lo de arriba lance: con ella va el puesto del contenedor
      CierraEtapa(AC, Etapa); // limpiar no tumba la respuesta
    end;
  end;
end;

{ Lo que FMX ignora de un .style (check), que AEntrada escribe en la etapa del
  conversor, o el error con el que no lo pudo cargar: IgnoradoPorFmx, para un
  fichero y para un texto }
function IgnoradoDe(const AEntrada: TProc<string>; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string; out APisados: TArray<TPisadoPorFmx>): Boolean;
var
  Code: Cardinal;
  Nada: TArray<Byte>;
  L: TList<TIgnoradoPorFmx>;
begin
  AIgnorado := [];
  ANoCarga := '';
  APisados := [];
  var Salida := CorreStyleConvert(SC_CHECK, AEntrada, '', CONVERSOR_TIEMPO_MS, Nada, Code);
  if Code <> SC_RC_OK then
  begin
    // lo que escribe el conversor cuando la lectura lanza (SC_ERROR, SC_RC_ERROR);
    // otro codigo es que no se pudo preguntar (el uso, el plazo, el contenedor)
    if Code = SC_RC_ERROR then
      for var Linea in SplitToLines(Salida) do
        if Linea.StartsWith(SC_ERROR) then
          ANoCarga := Linea.Substring(Length(SC_ERROR)).Trim;
    Exit(ANoCarga <> '');
  end;
  L := TList<TIgnoradoPorFmx>.Create;
  try
    for var Linea in SplitToLines(Salida) do
      if Linea.StartsWith(SC_IGNORED) then
      begin
        // en partes (LecturaEnPartes), por EL lector de las del lector
        var P := PartesDeLectura(Linea.Substring(Length(SC_IGNORED)).Trim);
        var I: TIgnoradoPorFmx;
        I.Clase := P.Componente;
        I.Propiedad := P.Propiedad;
        I.Texto := P.Texto;
        L.Add(I);
      end
      else if Linea.StartsWith(SC_SHADOWED) then
      begin
        // nombre, clase y ruta del que gana, por tabuladores (el protocolo)
        var Partes := Linea.Substring(Length(SC_SHADOWED)).Split([SC_CAMPOS_SEP]);
        if Length(Partes) >= 3 then
        begin
          var Pisado: TPisadoPorFmx;
          Pisado.Nombre := Partes[0];
          Pisado.Clase := Partes[1];
          Pisado.Ruta := Partes[2];
          APisados := APisados + [Pisado];
        end;
      end;
    AIgnorado := L.ToArray;
  finally
    L.Free;
  end;
  Result := True;
end;

function IgnoradoPorFmx(const AFichero: string; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string): Boolean;
var
  Pisados: TArray<TPisadoPorFmx>;
begin
  Result := IgnoradoPorFmx(AFichero, AIgnorado, ANoCarga, Pisados);
end;

function IgnoradoPorFmx(const AFichero: string; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string; out APisados: TArray<TPisadoPorFmx>): Boolean;
var
  Bytes: TArray<Byte>;
begin
  AIgnorado := [];
  ANoCarga := '';
  APisados := [];
  if StyleConverterExe = '' then
    Exit(False);
  try
    // por la puerta de leer: el de un agente o una copia nuestra
    Bytes := LeeBytes(AFichero, [ltJaula, ltTemporal]);
  except
    Exit(False); // sin leerlo no se sabe
  end;
  Result := IgnoradoDe(
    procedure(ARuta: string)
    begin
      EscribeBytes(ARuta, Bytes, ltTemporal);
    end, AIgnorado, ANoCarga, APisados);
end;

{ La copia de un texto que solo se le pregunta al conversor: en la codificacion
  de su fichero, por EL escritor, y sin estricto (un sustituto suelto no tumba la
  pregunta) }
function EscribeLaCopia(const ATexto, AEnc: string): TProc<string>;
var
  Texto: string;
  K: TEncKind;
begin
  Texto := ATexto;
  K := EncKindOf(AEnc);
  Result :=
    procedure(ARuta: string)
    begin
      EscribeTexto(ARuta, Texto, ltTemporal, K, False);
    end;
end;

function IgnoradoPorFmxDeTexto(const ATexto, AEnc: string; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string): Boolean;
begin
  var Pisados: TArray<TPisadoPorFmx>;
  Result := IgnoradoDe(EscribeLaCopia(ATexto, AEnc), AIgnorado, ANoCarga, Pisados);
end;

function IgnoradoPorFmxDeTexto(const ATexto, AEnc: string; out AIgnorado: TArray<TIgnoradoPorFmx>;
  out ANoCarga: string; out APisados: TArray<TPisadoPorFmx>): Boolean;
begin
  Result := IgnoradoDe(EscribeLaCopia(ATexto, AEnc), AIgnorado, ANoCarga, APisados);
end;

const
  CAJON_ESTILOS_PISADOS = 'Styles.pisados';

function NotaDeEstilosPisados(const AFichero: string; const APisados: TArray<TPisadoPorFmx>): string;
begin
  Result := '';
  if Length(APisados) = 0 then
    Exit;
  var Cuales: TArray<string> := [];
  for var P in APisados do
    Cuales := Cuales + [MsgFmt(SF_STYLES_PISADO_FMT, [P.Nombre, P.Ruta, P.Clase])];
  Result := MsgFmt(SN_STYLES_PISADOS_AL_ESCRIBIR_FMT, [Length(APisados), TPath.GetFileName(AFichero),
    string.Join('; ', Cuales)]);
end;

procedure ApuntaEstilosPisados(const AFichero: string; const APisados: TArray<TPisadoPorFmx>);
var
  Ya, Quedan: TArray<string>;
begin
  // una por fichero (su clave y un tabulador delante): la ultima pasada manda
  RecordadoEnLaLlamada(CAJON_ESTILOS_PISADOS, '', Ya);
  var Clave := ClaveDeRuta(AFichero) + #9;
  Quedan := [];
  for var E in Ya do
    if not E.StartsWith(Clave) then
      Quedan := Quedan + [E];
  var Nota := NotaDeEstilosPisados(AFichero, APisados);
  if Nota <> '' then
    Quedan := Quedan + [Clave + Nota];
  RecuerdaEnLaLlamada(CAJON_ESTILOS_PISADOS, '', Quedan);
end;

function NotaDeEstilosPisadosDeLaLlamada: string;
var
  Ya: TArray<string>;
begin
  Result := '';
  RecordadoEnLaLlamada(CAJON_ESTILOS_PISADOS, '', Ya);
  for var E in Ya do
    Result := Result + IfThen(Result <> '', ' ', '') + Copy(E, Pos(#9, E) + 1, MaxInt);
end;

function IgnoradoDeLaPropiedad(const AIgnorado: TIgnoradoPorFmx; const AClase, AProp: string): Boolean;
begin
  Result := (AIgnorado.Clase <> '') and MismoIdentificador(AIgnorado.Clase, AClase) and
    MismoIdentificador(AIgnorado.Propiedad, AProp.Trim);
end;

function NoCargaDelParser(const ANoCarga: string): Boolean;
begin
  Result := ANoCarga.StartsWith(EParserError.ClassName + SC_CLASE_SEP);
end;

function ComoLoEscribeFmxDeTexto(const ATexto, AEnc: string; out AEscrito: string): Boolean;
var
  Code: Cardinal;
  Escrito: TArray<Byte>;
  Enc: string;
begin
  AEscrito := '';
  CorreStyleConvert(SC_TOTEXT, EscribeLaCopia(ATexto, AEnc), '', CONVERSOR_TIEMPO_MS, Escrito, Code);
  Result := (Code = SC_RC_OK) and (Escrito <> nil);
  if Result then
    AEscrito := TextoDeBytes(Escrito, False, Enc);
end;

function EstiloEnBinario(const AFuente: TArray<Byte>; const ANombre: string;
  out ABinario: TArray<Byte>; out ACodigo: Cardinal): string;
begin
  var Fuente := AFuente;
  Result := CorreStyleConvert(SC_TOBIN,
    procedure(ARuta: string)
    begin
      EscribeBytes(ARuta, Fuente, ltTemporal);
    end, ANombre, 2 * CONVERSOR_TIEMPO_MS, ABinario, ACodigo);
end;

function ObjetosEnPreorden(ADoc: TStyleDoc): TArray<TStyleObj>;
var
  L: TList<TStyleObj>;

  procedure Aplana(O: TStyleObj);
  begin
    L.Add(O);
    for var K in O.Children do
      Aplana(K);
  end;

begin
  Result := [];
  if (ADoc = nil) or (ADoc.Root = nil) then
    Exit;
  L := TList<TStyleObj>.Create;
  try
    Aplana(ADoc.Root);
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

function EsColorSinAlfa(const AValor: string): Boolean;
begin
  Result := TRegEx.IsMatch(AValor.Trim, '^[x$][0-9A-Fa-f]{1,7}$');
end;

function CandidatosSinAlfa(ADoc: TStyleDoc): TArray<TColorSinAlfa>;
var
  Objs: TArray<TStyleObj>;

  // el estilo de nivel superior que contiene a O; '' en el contenedor
  function EstiloDe(O: TStyleObj): string;
  begin
    while (O <> nil) and (O.Depth > 1) do
      O := O.Parent;
    if (O <> nil) and (O.Depth = 1) then
      Result := O.StyleName
    else
      Result := '';
  end;

  // el objeto con nombre mas cercano, por su ruta (Frame11.Edit1)
  function ComponenteDe(O: TStyleObj): string;
  begin
    while (O <> nil) and (O.ObjName = '') do
      O := O.Parent;
    if O <> nil then
      Result := O.Ruta
    else
      Result := '';
  end;

begin
  Result := [];
  Objs := ObjetosEnPreorden(ADoc);
  for var I := 0 to High(Objs) do
  begin
    // con los items de sus colecciones: el color de un punto de un degradado
    // no era candidato (V173g de la 1.23.1, medido)
    for var Pr in ADoc.PropiedadesConItems(Objs[I]) do
    begin
      var Valor := Pr.Valor.Trim;
      if not EsColorSinAlfa(Valor) then
        Continue;
      var C: TColorSinAlfa;
      C.Linea := Pr.Linea + 1;
      C.Obj := I;
      C.Estilo := EstiloDe(Objs[I]);
      C.Componente := ComponenteDe(Objs[I]);
      C.Prop := Pr.Clave;
      C.Valor := Valor;
      C.ComoLoCarga := '';
      Result := Result + [C];
    end;
  end;
end;

function ColoresSinAlfaEntre(ADoc, AEscrito: TStyleDoc; const ACandidatos: TArray<TColorSinAlfa>;
  out AColores: TArray<TColorSinAlfa>): Boolean;
var
  Objs, ObjsE: TArray<TStyleObj>;
begin
  AColores := [];
  Result := ObjetosEmparejados(ADoc, AEscrito, Objs, ObjsE);
  if not Result then
    Exit;
  for var C in ACandidatos do
  begin
    // por su CLAVE, la del mismo recorredor (PropiedadesConItems): la ultima
    // que esta, como ValorDe en el nivel propio
    var Esta := False;
    var ComoLoCarga := '';
    for var Pr in AEscrito.PropiedadesConItems(ObjsE[C.Obj]) do
      if MismaClaveDePropiedad(Pr.Clave, C.Prop) then
      begin
        Esta := True;
        ComoLoCarga := Pr.Valor.Trim;
      end;
    if Esta and SameText(ComoLoCarga, C.Valor) then
      Continue;
    var J := C;
    J.ComoLoCarga := IfThen(Esta, ComoLoCarga, '');
    AColores := AColores + [J];
  end;
end;

function ObjetosEmparejados(ADoc, AEscrito: TStyleDoc; out AObjs, AObjsE: TArray<TStyleObj>): Boolean;
begin
  AObjs := ObjetosEnPreorden(ADoc);
  AObjsE := ObjetosEnPreorden(AEscrito);
  Result := (Length(AObjs) > 0) and (Length(AObjs) = Length(AObjsE));
end;

function ObjetoEmparejado(ADe, AA: TStyleDoc; AObj: TStyleObj): TStyleObj;
var
  ObjsDe, ObjsA: TArray<TStyleObj>;
begin
  Result := nil;
  if (AObj = nil) or not ObjetosEmparejados(ADe, AA, ObjsDe, ObjsA) then
    Exit;
  for var K := 0 to High(ObjsDe) do
    if ObjsDe[K] = AObj then
      Exit(ObjsA[K]);
end;

function ComoLoEscribeFmx(ADoc: TStyleDoc; const ALineas: TArray<string>): TStyleDoc;
var
  Escrito: string;
begin
  Result := nil;
  if ComoLoEscribeFmxDeTexto(ADoc.TextoDe(ALineas), ADoc.Encoding, Escrito) then
    Result := TStyleDoc.DeTexto(Escrito);
end;

function ColoresSinAlfa(const AFichero: string; out AColores: TArray<TColorSinAlfa>): Boolean;
var
  Doc, DocE: TStyleDoc;
begin
  AColores := [];
  Result := False;
  Doc := nil;
  DocE := nil;
  try
    // por EL abridor: unas lineas que el parser del IDE lee de otra forma
    // (DSGN-160) no se emparejan con las del escritor
    Doc := TStyleDoc.LeeONil(AFichero);
    if Doc = nil then
      Exit; // uno que no se deja leer: no se sabe
    var Candidatos := CandidatosSinAlfa(Doc);
    // sin candidatos no hay nada que preguntar: el conversor no se lanza
    if Length(Candidatos) = 0 then
      Exit(True);
    DocE := ComoLoEscribeFmx(Doc, Doc.Lines);
    if DocE = nil then
      Exit;
    Result := ColoresSinAlfaEntre(Doc, DocE, Candidatos, AColores);
  finally
    DocE.Free;
    Doc.Free;
  end;
end;

function NombreDelConversor: string;
begin
  Result := 'DelphiStyleConvert.exe';
end;

function StyleConverterExe: string;
begin
  Result := ServerDir(NombreDelConversor);
  if not TFile.Exists(Result) then
    Result := '';
end;

{ EL nombre de la cache del estilo por defecto: lo produce el CONVERSOR (el FMX
  que lleva enlazado), asi que su huella va en el nombre y un conversor nuevo
  -otro Delphi, otra version- es otra cache. Era 'win10-default.style', sin
  clave, para la vida de la maquina (R15 del revisor del paisaje de la 1.27).
  '' sin conversor. }
const
  CACHE_ESTILOS_SUB = 'estilos';
  // la forma del nombre: prefijo, huella y extension (NombreDeCacheDelEstilo y
  // su inversa; la bateria los lee de aqui)
  PREFIJO_CACHE_ESTILO = 'defecto-';
  EXT_CACHE_ESTILO = '.style';
  // la de antes de R15, sin clave y en la raiz de la cache: ya solo se purga
  CACHE_ESTILO_SIN_CLAVE = 'win10-default.style';

{ EL nombre de una cache del estilo por defecto con esa huella del conversor, y
  su inversa: si un nombre (o una ruta) es el de una cache, y su huella. }
function NombreDeCacheDelEstilo(const AHuella: string): string;
begin
  Result := PREFIJO_CACHE_ESTILO + AHuella + EXT_CACHE_ESTILO;
end;

function LeeNombreDeCacheDelEstilo(const ANombre: string; out AHuella: string): Boolean;
var
  N: string;
begin
  AHuella := '';
  N := ExtractFileName(ANombre);
  // sin el locale: el prefijo, ASCII como lo escribe su nombrador, y la
  // extension como la compara el disco (A6 del revisor del paisaje de la 1.28)
  Result := SameText(Copy(N, 1, Length(PREFIJO_CACHE_ESTILO)), PREFIJO_CACHE_ESTILO) and
    TieneExtension(N, [EXT_CACHE_ESTILO]) and
    (Length(N) > Length(PREFIJO_CACHE_ESTILO) + Length(EXT_CACHE_ESTILO));
  if Result then
    AHuella := Copy(N, Length(PREFIJO_CACHE_ESTILO) + 1,
      Length(N) - Length(PREFIJO_CACHE_ESTILO) - Length(EXT_CACHE_ESTILO));
end;

function CacheDelEstiloPorDefecto: string;
begin
  Result := '';
  if StyleConverterExe = '' then
    Exit;
  // la huella del conversor (DiskStamp, la de todos) hecha nombre: la escribia a
  // mano, tamano en hex y fecha al segundo (C30 de la 1.28)
  var Huella := DiskStamp(StyleConverterExe);
  if not HasStamp(Huella) then
    Exit;
  Result := ServerCacheDir(TPath.Combine(CACHE_ESTILOS_SUB, NombreDeCacheDelEstilo(HuellaParaNombre(Huella))));
end;

{ Las caches de conversores anteriores (y la vieja sin clave): ya no las lee
  nadie. Por el recorredor INTERNO (EntradasDeCarpeta, como la caja de
  paquetes) y no por WalkFiles: la cache es de la casa, no algo que nombre un
  agente, y la jaula de la sesion la niega - con raices que no la contienen no
  se purgaba nada (medido). Solo lo que EL lector del nombre da por nuestro, y
  por EL borrador de la casa; limpiar nunca tumba nada, y lo que no se deja
  borrar no para a las demas. }
procedure PurgaOtrasCachesDelEstilo(const ALaBuena: string);
var
  Viejas: TArray<string>;
  Huella: string;
begin
  try
    Viejas := [ServerCacheDir(CACHE_ESTILO_SIN_CLAVE)];
    for var V in EntradasDeCarpeta(TPath.GetDirectoryName(ALaBuena)) do
      if LeeNombreDeCacheDelEstilo(V, Huella) and not SameFileName(V, ALaBuena) then
        Viejas := Viejas + [V];
  except
    // la carpeta no se deja listar: queda la vieja sin clave
  end;
  for var V in Viejas do
    if TFile.Exists(V) then
      try
        BorraFichero(V, ltCasa);
      except
        // la cache buena ya esta escrita
      end;
end;

function PlatformDefaultStyleNames(out AMotivo: string): TArray<string>;
var
  Cache: string;
  Code: Cardinal;
  Producido: TArray<Byte>;
begin
  Result := [];
  AMotivo := '';
  Cache := CacheDelEstiloPorDefecto;
  if Cache = '' then
  begin
    AMotivo := MsgText(SF_ESTILO_DEFECTO_SIN_CONVERSOR); // sin conversor no hay juez
    Exit;
  end;
  if not TFile.Exists(Cache) then
  begin
    CorreStyleConvert(SC_DEFAULTS, nil, '', CONVERSOR_TIEMPO_MS, Producido, Code);
    if (Code <> SC_RC_OK) or (Producido = nil) then
    begin
      AMotivo := MsgFmt(SF_ESTILO_DEFECTO_NO_SALIO_FMT, [Code]);
      Exit;
    end;
    // lo escribio en su etapa: a la cache, por la puerta de la casa
    CrearCarpeta(TPath.GetDirectoryName(Cache));
    EscribeBytes(Cache, Producido, ltCasa);
    PurgaOtrasCachesDelEstilo(Cache);
  end;
  // por EL lector de un .style: tambien las partes, y 'padre.hijo' (NombresParaFmx)
  var Doc := TStyleDoc.DeTexto(LeeTexto(Cache, [ltCasa]));
  try
    if Doc.Root <> nil then
      Result := Doc.Root.NombresParaFmx;
  finally
    Doc.Free;
  end;
  if Length(Result) = 0 then
    AMotivo := MsgText(SF_ESTILO_DEFECTO_SIN_NOMBRES);
end;

function ClaveDeEstilo(const ANombre: string): string;
begin
  Result := ANombre.ToLowerInvariant;
end;

function LookupsDeForm(const ALineas: TArray<string>; out AStyleBookQueNoSeLee: Boolean): TArray<TLookupDeForm>;
var
  Clave, Nombre, Clase, Prop, Valor, Lookup, Componente: string;
  Objetos: Integer;
  L: TLookupDeForm;
begin
  Result := [];
  AStyleBookQueNoSeLee := False;
  Componente := '';
  Objetos := 0;
  // por EL lector de una linea de objeto (Lsp.DesignerForma) y EL de una de
  // propiedad y su literal: las propiedades de un objeto van antes que sus
  // hijos, asi que la ultima cabecera es la suya (antes de la segunda, la raiz). Sus
  // regex, compiladas una vez por recorrido (Z3b#2 de la 1.35)
  var RObj := RegexDeLineaDeObjeto;
  var RProp := RegexDeLineaDePropiedad;
  var Resto: string;
  for var I := 0 to High(ALineas) do
    if LineaDeObjeto(RObj, ALineas[I], Clave, Nombre, Clase, Resto) then
    begin
      Inc(Objetos);
      if SameText(Clase, 'TStyleBook') or ((Objetos = 1) and (Clave = 'inherited')) then
        AStyleBookQueNoSeLee := True;
      Componente := Nombre;
    end
    else if LineaDePropiedadCon(RProp, ALineas[I], Prop, Valor) then
    begin
      // el de la raiz, aunque sea el de otro form (DM.StyleBook1)
      if (Objetos = 1) and SameText(Prop, 'StyleBook') then
        AStyleBookQueNoSeLee := True
      // vacio: el estilo de su clase, sin buscar ninguno por nombre
      // (TStyledControl.GetStyleObject va a DefaultStyleLookup); el lint lo
      // daba por un lookup sin estilo (StyleLookup = '' de un TTabItem que
      // escribe el IDE, 18-oct-2026)
      else if SameText(Prop, 'StyleLookup') and LeeLiteralDeForm(Valor, Lookup) and (Lookup <> '') then
      begin
        L.Componente := Componente;
        L.Lookup := Lookup;
        L.Linea := I + 1;
        Result := Result + [L];
      end;
    end;
end;

function LookupsDeDesigner(const ADesigner: string; const ALineas: TArray<string>;
  out AStyleBookQueNoSeLee: Boolean; ASiempre: Boolean): TArray<TLookupDeForm>;
begin
  Result := LookupsDeForm(ALineas, AStyleBookQueNoSeLee);
  if not AStyleBookQueNoSeLee and ((Length(Result) > 0) or ASiempre) then
    AStyleBookQueNoSeLee := RaizDeDesigner(ADesigner) = rdFrame;
end;

function NotaDeLookupsSinEstilo(const ADesigner: string; const ALineas, AAntes: TArray<string>;
  const AEstilos: TArray<string>): TArray<string>;
var
  Lookups, Nuevos: TArray<TLookupDeForm>;
  Defecto: TArray<string>;
  ConStyleBook: Boolean;
  Motivo: string;
begin
  Result := [];
  Lookups := LookupsDeDesigner(ADesigner, ALineas, ConStyleBook);
  // con los estilos que el agente dice que ve, se juzga aunque tome un StyleBook
  if (ConStyleBook and (Length(AEstilos) = 0)) or (Length(Lookups) = 0) then
    Exit;
  // los que ya estaban (el componente y su lookup) no los trae la edicion
  Nuevos := TLoQueTraeLaEdicion.Filtra<TLookupDeForm>(Lookups, LookupsDeForm(AAntes, ConStyleBook),
    function(AL: TLookupDeForm): string
    begin
      Result := AL.Componente + #0 + ClaveDeEstilo(AL.Lookup);
    end);
  if Length(Nuevos) = 0 then
    Exit;
  // sin el juez no se juzgan, y se dice: el lint daba CLEAN de un lookup que
  // nadie miro (A21 de la 1.29, medido sin el conversor junto al servidor)
  Defecto := PlatformDefaultStyleNames(Motivo);
  if Length(Defecto) = 0 then
  begin
    Result := [MsgFmt(SN_DESIGNER_LOOKUPS_SIN_DEFECTO_FMT, [Length(Nuevos), ExtractFileName(ADesigner), Motivo])];
    Exit;
  end;
  Defecto := Defecto + AEstilos;
  for var L in Nuevos do
    if IndexStr(ClaveDeEstilo(L.Lookup), Defecto) < 0 then
    begin
      // y el mas parecido de los que SI define un estilo que ve, por EL de los nombres casi
      // bien escritos (Hermes, dirigido de la 1.29: tarjetaestilo, y el estilo dado tenia
      // tarjetastyle); ninguno si hay empate o queda lejos
      var Parecido := NombreParecido(L.Lookup, Defecto);
      Result := Result + [MsgFmt(SF_DESIGNER_LOOKUP_SIN_ESTILO_FMT, [L.Componente, L.Lookup, L.Linea]) +
        IfThen(Parecido <> '', MsgFmt(SF_DESIGNER_QUIZAS_FMT, ['''' + Parecido + '''']), '')];
    end;
  if Length(Result) = 0 then
    Exit;
  if Length(AEstilos) > 0 then
    Result := [MsgFmt(SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT, [ExtractFileName(ADesigner), Length(Result)])] + Result
  else
    Result := [MsgFmt(SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT, [ExtractFileName(ADesigner), Length(Result),
      SufijoDeLaEdicion(Length(AAntes) > 0)])] + Result;
end;

function EstilosDeclarados(const ARuta: string; out ANombres, ASinLeer: TArray<string>): string;
var
  Ruta: string;
  Ficheros: TArray<string>;
  Doc: TStyleDoc;
begin
  ANombres := [];
  ASinLeer := [];
  Ruta := TPath.GetFullPath(ARuta.Trim);
  Result := ReadPathDenied(Ruta);
  if Result <> '' then
    Exit;
  if TDirectory.Exists(Ruta) then
  begin
    Ficheros := TextStylesIn(Ruta);
    if Length(Ficheros) = 0 then
      Exit(MsgFmt(SR_DESIGNER_STYLES_NO_VALE_FMT, [Ruta, MsgText(SF_DESIGNER_STYLES_SIN_ESTILOS)]));
  end
  else if not TFile.Exists(Ruta) then
    Exit(MsgFmt(SR_NO_EXISTE_FMT, [Ruta]))
  else if not TieneExtension(Ruta, ['.style']) or IsBinaryStyle(Ruta) then
    Exit(MsgFmt(SR_DESIGNER_STYLES_NO_VALE_FMT, [Ruta, MsgText(SF_DESIGNER_STYLES_NO_ES_ESTILO)]))
  else
    Ficheros := [Ruta];
  for var F in Ficheros do
  begin
    // cada uno por la puerta: uno de la carpeta puede ser un enlace a otro sitio
    if ReadPathDenied(F) <> '' then
    begin
      ASinLeer := ASinLeer + [F];
      Continue;
    end;
    var Forma: string;
    try
      Forma := TStyleDoc.Lee(F, Doc);
    except
      // uno que no se deja leer no tumba el lint: va con los que no se leen
      Forma := '-';
      Doc := nil;
    end;
    if Forma <> '' then
    begin
      ASinLeer := ASinLeer + [F];
      Continue;
    end;
    try
      if Doc.Root <> nil then
        ANombres := ANombres + Doc.Root.NombresParaFmx;
    finally
      Doc.Free;
    end;
  end;
  if Length(ANombres) = 0 then
    Result := MsgFmt(SR_DESIGNER_STYLES_NO_VALE_FMT, [Ruta, MsgText(SF_DESIGNER_STYLES_SIN_NOMBRES)]);
end;

class function TLoQueTraeLaEdicion.Filtra<T>(const ALista, AAntes: TArray<T>; const AClave: TFunc<T, string>): TArray<T>;
begin
  Result := [];
  var Estaban := TDictionary<string, Boolean>.Create;
  try
    for var X in AAntes do
      Estaban.AddOrSetValue(AClave(X), True);
    for var X in ALista do
      if not Estaban.ContainsKey(AClave(X)) then
        Result := Result + [X];
  finally
    Estaban.Free;
  end;
end;

function SufijoDeLaEdicion(AHayAntes: Boolean): string;
begin
  Result := (if AHayAntes then MsgText(SF_DESIGNER_LOOKUPS_DE_LA_EDICION) else '');
end;

const
  // las banderas de memoria que brcc32 toma por banderas (SHARED y
  // NONSHARED no: las toma por el fichero; medido el 18-oct-2026)
  BANDERAS_RC: array[0..6] of string =
    ('PRELOAD', 'LOADONCALL', 'FIXED', 'MOVEABLE', 'DISCARDABLE', 'PURE', 'IMPURE');
  // los tipos que no nombran un fichero: su bloque, con lo de antes de su BEGIN
  TIPOS_DE_BLOQUE_RC: array[0..9] of string =
    ('DIALOG', 'DIALOGEX', 'MENU', 'MENUEX', 'ACCELERATORS', 'VERSIONINFO', 'TEXTINCLUDE',
     'DLGINIT', 'TOOLBAR', 'STRINGTABLE');

type
  TClaseTokRc = (ctrCadena, ctrPalabra, ctrSigno, ctrDirectiva);
  TTokRc = record
    Clase: TClaseTokRc;
    Texto: string;
    Linea: Integer;
  end;

(* Los tokens de un .rc como los separa brcc32: cadenas entre comillas (""
  dentro es una comilla; sin escapes), palabras hasta un blanco, una coma,
  una llave o un comentario, los signos , { } y cada directiva # entera, la
  de su linea. Los comentarios fuera de una cadena no son tokens. *)
function TokensDeRc(const ATexto: string): TArray<TTokRc>;
var
  I, N, Linea, Ini, LineaIni: Integer;
  AlEmpezar: Boolean;
  C: Char;
  S: string;
  L: TList<TTokRc>;

  procedure Pon(AClase: TClaseTokRc; const AToken: string; ALinea: Integer);
  var
    T: TTokRc;
  begin
    T.Clase := AClase;
    T.Texto := AToken;
    T.Linea := ALinea;
    L.Add(T);
  end;

  function Comentario(K: Integer): Boolean;
  begin
    Result := (ATexto[K] = '/') and (K < N) and CharInSet(ATexto[K + 1], ['/', '*']);
  end;

begin
  L := TList<TTokRc>.Create;
  try
    I := 1;
    N := Length(ATexto);
    Linea := 1;
    AlEmpezar := True; // al principio de una linea: una # ahi es una directiva
    while I <= N do
    begin
      C := ATexto[I];
      if C = #10 then
      begin
        Inc(Linea);
        AlEmpezar := True;
        Inc(I);
        Continue;
      end;
      if CharInSet(C, [#9, #11, #12, #13, ' ']) then
      begin
        Inc(I);
        Continue;
      end;
      if Comentario(I) then
      begin
        if ATexto[I + 1] = '/' then
          while (I <= N) and (ATexto[I] <> #10) do
            Inc(I)
        else
        begin
          Inc(I, 2);
          while (I <= N) and not ((ATexto[I] = '*') and (I < N) and (ATexto[I + 1] = '/')) do
          begin
            if ATexto[I] = #10 then
            begin
              Inc(Linea);
              AlEmpezar := True;
            end;
            Inc(I);
          end;
          Inc(I, 2);
        end;
        Continue;
      end;
      if (C = '#') and AlEmpezar then
      begin
        Ini := I;
        while (I <= N) and not CharInSet(ATexto[I], [#10, #13]) do
          Inc(I);
        Pon(ctrDirectiva, Copy(ATexto, Ini, I - Ini).Trim, Linea);
        Continue;
      end;
      AlEmpezar := False;
      if C = '"' then
      begin
        LineaIni := Linea;
        S := '';
        Inc(I);
        while I <= N do
        begin
          if ATexto[I] = '"' then
          begin
            if (I < N) and (ATexto[I + 1] = '"') then
            begin
              S := S + '"';
              Inc(I, 2);
              Continue;
            end;
            Break;
          end;
          if ATexto[I] = #10 then
            Inc(Linea);
          S := S + ATexto[I];
          Inc(I);
        end;
        Inc(I); // su comilla de cierre
        Pon(ctrCadena, S, LineaIni);
        Continue;
      end;
      if CharInSet(C, [',', '{', '}']) then
      begin
        Pon(ctrSigno, C, Linea);
        Inc(I);
        Continue;
      end;
      Ini := I;
      while (I <= N) and not CharInSet(ATexto[I], [#9, #10, #11, #12, #13, ' ', ',', '{', '}', '"']) and
        not Comentario(I) do
        Inc(I);
      Pon(ctrPalabra, Copy(ATexto, Ini, I - Ini), Linea);
    end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

// lo que tiene forma de ruta: con una barra, una unidad o una extension
function PareceRutaDeRc(const AToken: string): Boolean;
var
  Punto: Integer;
begin
  if AToken.Contains('\') or AToken.Contains('/') or ((AToken.Length > 1) and (AToken[2] = ':')) then
    Exit(True);
  Punto := AToken.LastIndexOf('.');
  Result := not AToken.Contains(' ') and (Punto > 0) and (Punto < AToken.Length - 1);
end;

function LeeRc(const ATexto: string): TLecturaRc;
var
  T: TArray<TTokRc>;
  I, J: Integer;
  Lectura: TLecturaRc;
  Macros: TArray<string>;

  function Es(K: Integer; const APalabra: string): Boolean;
  begin
    Result := (K <= High(T)) and (T[K].Clase = ctrPalabra) and SameText(T[K].Texto, APalabra);
  end;

  function Signo(K: Integer; const ASigno: string): Boolean;
  begin
    Result := (K <= High(T)) and (T[K].Clase = ctrSigno) and (T[K].Texto = ASigno);
  end;

  function Abre(K: Integer): Boolean;
  begin
    Result := Es(K, 'BEGIN') or Signo(K, '{');
  end;

  // desde K, lo de antes de su BEGIN y el bloque entero, con los de dentro:
  // la K de detras de su END
  function SaltaBloque(K: Integer): Integer;
  var
    Nivel: Integer;
  begin
    while (K <= High(T)) and not Abre(K) do
      Inc(K);
    Nivel := 0;
    while K <= High(T) do
    begin
      if Abre(K) then
        Inc(Nivel)
      else if Es(K, 'END') or Signo(K, '}') then
        Dec(Nivel);
      Inc(K);
      if Nivel <= 0 then
        Break;
    end;
    Result := K;
  end;

  procedure Entrada(AClase: TClaseRc; ALinea: Integer; const ANombre, ATipo, AFichero: string;
    APorMacro: Boolean; const ABanderas: TArray<string>; ACitado: Boolean);
  var
    E: TEntradaRc;
  begin
    E.Clase := AClase;
    E.Linea := ALinea;
    E.Nombre := ANombre;
    E.Tipo := ATipo;
    E.Fichero := AFichero;
    E.PorMacro := APorMacro;
    E.Banderas := ABanderas;
    E.Citado := ACitado;
    Lectura.Entradas := Lectura.Entradas + [E];
  end;

  // La primera cosa que NO es una entrada de lista (V54): se recuerda la
  // primera, para el juicio de delphi_styles (lista blanca del .rc del agente).
  procedure Rechaza(ALinea: Integer; const AQue: string);
  begin
    if Lectura.Rechazo = '' then
    begin
      Lectura.Rechazo := AQue;
      Lectura.RechazoLinea := ALinea;
    end;
  end;

begin
  Lectura := Default(TLecturaRc);
  T := TokensDeRc(ATexto);
  I := 0;
  while I <= High(T) do
  begin
    if T[I].Clase = ctrDirectiva then
    begin
      Rechaza(T[I].Linea, T[I].Texto);
      // '#include "x"', '#include <x>' (con -x, de su carpeta), '# include'; lo
      // demas del preprocesador (#define, #if, #pragma) no se sigue aqui, pero
      // lo que nombra (#define F "C:\...") lo juzga la puerta igual (H1 de la
      // 1.20.2). brcc32 expande una macro en el fichero de un recurso
      // (X RCDATA F), no en un #include ni en un RCINCLUDE (medido)
      var D := T[I].Texto.Substring(1).TrimLeft;
      if D.StartsWith('include', True) then
      begin
        // el fichero, por los tokens: una cadena sin sus comillas, un <x> sin
        // los picos, y un comentario detras no es parte de el ('#include "x"
        // // c' se negaba con STYLE-025; revisor de la 1.20.2)
        var Toks := TokensDeRc(D.Substring(7));
        var F := '';
        if Length(Toks) > 0 then
          F := Toks[0].Texto;
        if (F.Length >= 2) and (F[1] = '<') and F.EndsWith('>') then
          F := Copy(F, 2, F.Length - 2);
        Entrada(crInclude, T[I].Linea, '', '#include', F, False, nil, False);
      end
      else
      begin
        var Toks := TokensDeRc(D);
        for var Tok in Toks do
          if (Tok.Clase <> ctrSigno) and PareceRutaDeRc(Tok.Texto) then
            Lectura.Rutas := Lectura.Rutas + [Tok.Texto];
        if (Length(Toks) > 1) and SameText(Toks[0].Texto, 'define') then
          Macros := Macros + [PrimerTrozo(Toks[1].Texto, ['('])]; // F de F(a, b)
      end;
      Inc(I);
      Continue;
    end;
    if T[I].Clase = ctrSigno then
    begin
      Rechaza(T[I].Linea, T[I].Texto);
      // un bloque suelto, o la coma de un LANGUAGE x, y
      if Abre(I) then
        I := SaltaBloque(I)
      else
        Inc(I);
      Continue;
    end;
    if Es(I, 'RCINCLUDE') then
    begin
      Rechaza(T[I].Linea, 'RCINCLUDE');
      if I < High(T) then
        Entrada(crInclude, T[I].Linea, '', 'RCINCLUDE', T[I + 1].Texto, False, nil, False);
      Inc(I, 2);
      Continue;
    end;
    // los que no nombran ningun fichero: LANGUAGE p, s; VERSION n;
    // CHARACTERISTICS n; STRINGTABLE [banderas] y su bloque
    if Es(I, 'LANGUAGE') then
    begin
      Rechaza(T[I].Linea, 'LANGUAGE');
      Inc(I, 2);
      while Signo(I, ',') do
        Inc(I, 2);
      Continue;
    end;
    if Es(I, 'VERSION') or Es(I, 'CHARACTERISTICS') then
    begin
      Rechaza(T[I].Linea, T[I].Texto);
      Inc(I, 2);
      Continue;
    end;
    if Es(I, 'STRINGTABLE') then
    begin
      Rechaza(T[I].Linea, 'STRINGTABLE');
      I := SaltaBloque(I + 1);
      Continue;
    end;
    // NOMBRE TIPO [banderas] FICHERO, o un recurso de bloque
    if I = High(T) then
    begin
      Rechaza(T[I].Linea, T[I].Texto);
      Break;
    end;
    J := I + 2;
    while (J <= High(T)) and (T[J].Clase = ctrPalabra) and MatchText(T[J].Texto, BANDERAS_RC) do
      Inc(J);
    if MatchText(T[I + 1].Texto, TIPOS_DE_BLOQUE_RC) or Abre(J) then
    begin
      Rechaza(T[I].Linea, T[I + 1].Texto);
      I := SaltaBloque(J);
      Continue;
    end;
    if J > High(T) then
    begin
      Rechaza(T[I].Linea, T[I].Texto);
      Break;
    end;
    var Bnd: TArray<string> := nil;
    for var K := I + 2 to J - 1 do
      Bnd := Bnd + [T[K].Texto];
    var EsMacro := (T[J].Clase = ctrPalabra) and (IndexStr(T[J].Texto, Macros) >= 0);
    var Citado := T[J].Clase = ctrCadena;
    Entrada(crRecurso, T[I].Linea, T[I].Texto, T[I + 1].Texto, T[J].Texto, EsMacro, Bnd, Citado);
    // una entrada de lista es NOMBRE TIPO [banderas] con el fichero ENTRE
    // COMILLAS (no una macro ni una palabra): si no, el .rc no es lista (V54)
    if (T[I].Clase <> ctrPalabra) or (T[I + 1].Clase <> ctrPalabra) or EsMacro or not Citado then
      Rechaza(T[I].Linea, T[I].Texto);
    I := J + 1;
  end;
  for var E in Lectura.Entradas do
    Lectura.Rutas := Lectura.Rutas + [E.Fichero];
  for var K := 0 to High(T) do
    if (T[K].Clase in [ctrCadena, ctrPalabra]) and PareceRutaDeRc(T[K].Texto) then
      Lectura.Rutas := Lectura.Rutas + [T[K].Texto];
  Result := Lectura;
end;

{ EL escritor del .rc que compila brcc32 en delphi_styles: una linea
  NOMBRE TIPO [banderas] fichero-entre-comillas por cada entrada de lista de
  ALectura (la inversa de LeeRc). Al preprocesador de brcc32 no le llega texto
  del agente, solo esta lista, ya verificada como tal (Rechazo vacio). Una
  comilla dentro del nombre se dobla, como la lee TokensDeRc. V54 de la 1.23. }
function RcCompuesto(const ALectura: TLecturaRc): string;
var
  SB: TStringBuilder;
begin
  SB := TStringBuilder.Create;
  try
    for var E in ALectura.Entradas do
    begin
      if (E.Clase <> crRecurso) or not E.Citado then
        Continue;
      SB.Append(E.Nombre).Append(' ').Append(E.Tipo);
      for var B in E.Banderas do
        SB.Append(' ').Append(B);
      SB.Append(' ').Append(#34).Append(E.Fichero.Replace(#34, #34#34)).Append(#34).Append(#13#10);
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

function RcLecturasDenegadas(const ARc: string; const ACarpetaDentro: string;
  const ATextoTope: string; const ALugares: TLugaresDeTexto; const AOtrasBases: TArray<string>): string;
var
  // los ya juzgados, por su ruta EXACTA (un diccionario: un TStringList compara con el idioma
  // tambien con CaseSensitive). Con la clave de ruta, en una carpeta que distingue mayusculas
  // un A.txt inocente tapaba al a.txt con lo de fuera (familia de H1 de la ronda de revisores
  // de la 1.35); un ciclo de #include se sigue cortando: cada texto escribe sus rutas siempre
  // igual, y ADepth lo acota
  Seen: TDictionary<string, Boolean>;

  // One file of the closure. Recurses through #include, because a .rc whose
  // own lines are all legal can still pull in a second file that is not -
  // and that is exactly how the guard was walked around the day after it was
  // written (measured 2026-08-25: settings.ini, with the token, embedded in a
  // downloadable .res through an #include of a .txt).
  function Walk(const AFile: string; ADepth: Integer): string;
  var
    Txt, Enc, Cand, Base: string;
    Lectura: TLecturaRc;
  begin
    Result := '';
    if ADepth > 8 then
      Exit(MsgText(SR_STYLES_RC_DEEP));
    if Seen.ContainsKey(AFile) then
      Exit; // already checked (and it stops an include cycle dead)
    Seen.Add(AFile, True);
    if LugarDeLecturaDenegado(AFile, ALugares) <> '' then
      Exit(MsgFmt(SR_STYLES_RC_OUTSIDE_FMT,
        [TPath.GetFileName(AFile), TPath.GetFileName(ARc)]));
    // el TOPE ya leido en memoria (ATextoTope) no se relee: asi se juzga el
    // texto que de verdad se va a compilar, no una lectura distinta (TOCTOU)
    if (ADepth = 0) and (ATextoTope <> '') then
      Txt := ATextoTope
    else
      try
        Txt := LeeTexto(AFile, ALugares, Enc);
      except
        Exit(MsgFmt(SR_STYLES_RC_UNREADABLE_FMT, [TPath.GetFileName(AFile)]));
      end;
    Base := TPath.GetDirectoryName(TPath.GetFullPath(AFile));
    // EL lector del .rc (LeeRc), por tokens como brcc32: la regex de linea
    // de antes no veia 'X RCDATA DISCARDABLE "f"', un fichero en la linea de
    // debajo ni dos recursos en una (3c del censo de jueces)
    Lectura := LeeRc(Txt);
    for var Raw in Lectura.Rutas do
    begin
      Cand := Raw.Trim;
      if Cand = '' then
        Continue;
      // desde la carpeta del .rc, por EL resolutor: "\x" y "X:y" se juzgaban
      // contra el PROCESO del servidor; lo que no se resuelve se niega
      Cand := RutaDesde(Base, Cand);
      if Cand = '' then
        Exit(MsgFmt(SR_STYLES_RC_BADPATH_FMT, [Raw]));
      if LugarDeLecturaDenegado(Cand, ALugares) <> '' then
        Exit(MsgFmt(SR_STYLES_RC_OUTSIDE_FMT, [Raw, TPath.GetFileName(AFile)]));
      // ...y desde las OTRAS carpetas donde lo busca el compilador de recursos (AOtrasBases: la del
      // proyecto, su carpeta actual, y las de include), lo que EXISTE desde ellas, como dcc con el
      // search path (Lsp.BuildRunner.LosQueAbreDcc): el orden en que las recorre no esta medido, y
      // un relativo que desde la del .rc quedaba dentro salia desde otra (revisor del paisaje de la
      // 1.35, medido: un fichero de fuera en el exe por el search path y por la del proyecto)
      for var Otra in AOtrasBases do
      begin
        var DeOtra := RutaDesde(Otra, Raw.Trim);
        if (DeOtra <> '') and (DeOtra <> Cand) and TFile.Exists(DeOtra) and
           (LugarDeLecturaDenegado(DeOtra, ALugares) <> '') then
          Exit(MsgFmt(SR_STYLES_RC_OUTSIDE_FMT, [Raw, TPath.GetFileName(AFile)]));
      end;
      // LA barrera de lo que un .rc NOMBRA (David, 18-oct-2026; nacio como
      // temporal hasta un token LPAC, y no lo es: la LPAC no cerraba esto,
      // medido el 24-oct - V5 de la 1.23): delphi_styles build compila una
      // COPIA de la carpeta de estilos
      // (la etapa de CompilaRcEnContenedor) y fuera de ella no funciona
      // nada; un .. que desde la jaula se quedaba dentro subia desde la
      // etapa, y un fichero que el SO deja leer a todos los paquetes
      // (etc\hosts) entraba en el .res (medido). Dentro, por las rutas
      // REALES (un enlace de dentro que lleva fuera, fuera). Solo para quien
      // compila asi (ACarpetaDentro): el build de un RcCompile no copia nada
      if ACarpetaDentro <> '' then
      begin
        var Dentro := False;
        try
          Dentro := DentroDeSiMismo(ACarpetaDentro, Cand);
        except
          Exit(MsgFmt(SR_STYLES_RC_BADPATH_FMT, [Raw]));
        end;
        if not Dentro then
          Exit(MsgFmt(SR_STYLES_RC_FUERA_DE_CARPETA_FMT, [Raw, TPath.GetFileName(AFile)]));
      end;
    end;
    // an #include (or RCINCLUDE) brings a whole new file's worth of
    // references with it
    for var E in Lectura.Entradas do
    begin
      if E.Clase <> crInclude then
        Continue;
      // desde la del .rc y desde las otras bases (las de include): cada uno que exista (ya pasaron
      // arriba por la puerta); se seguia solo si existia junto al .rc, y brcc lo encuentra tambien en
      // una carpeta de include (revisor del paisaje de la 1.35, medido)
      for var B in [Base] + AOtrasBases do
      begin
        Cand := RutaDesde(B, E.Fichero.Trim);
        if (Cand <> '') and TFile.Exists(Cand) then
        begin
          Result := Walk(Cand, ADepth + 1);
          if Result <> '' then
            Exit;
        end;
      end;
    end;
  end;

begin
  Seen := TDictionary<string, Boolean>.Create;
  try
    Result := Walk(TPath.GetFullPath(ARc), 0);
  finally
    Seen.Free;
  end;
end;

end.
