unit Lsp.FormRender;

{ delphi_designer command=preview, la mitad del SERVIDOR: lanza los
  renderizadores de forms (src\Render: DelphiFormRenderVcl y
  DelphiFormRenderFmx, junto al exe del servidor como DelphiStyleConvert) y
  lee lo que contestan. Cada pieza, una vez:

    FormRenderExe          donde esta el renderizador de un framework: el
                           nombre del exe solo se compone aqui
    ComponeOrdenDeRender   LA orden, un interruptor por parametro de preview
                           (test_paisaje vigila que nadie mas la componga),
                           con los nombres FR_ARG_* de FormRenderProtocolo.inc;
                           su inversa es ParseaArgumentos del ayudante
    LeeRespuestaDeRender   la inversa de FormRenderProtocolo.inc, que incluyen
                           el ayudante (el escritor, FormRender.Comun.Responde)
                           y este lector
    CorreRender            lo lanza por CorreAyudante, en SU contenedor (un
                           AppContainer sin capacidades ni red desde la 1.24;
                           el de la 1.17 corria fuera, y el de delphi_test no
                           dejaba crear ventanas) y con el tiempo limite de la
                           llamada; trae la cadena de ancestros de otras
                           carpetas (FormsLejanos). El ayudante lleva ademas su
                           propio vigia, un poco antes, para contestar el por
                           que.

  Por que procesos aparte y no una unidad del servidor: los paquetes de
  diseno del IDE se cargan EN el renderizador; si uno revienta muere el
  renderizador y el servidor contesta el error (src\Render\README.md). }

interface

uses
  System.Classes,   // TStrings: la tabla de macros del IDE (RutaDePaqueteDelIde)
  Lsp.Styles,       // TStyleDoc: la linea de lo que dijo el lector (LineaDeLoLeido)
  Lsp.Sandbox,      // TContenedor: donde corre un ayudante (CorreAyudante)
  Lsp.DesignerMeta; // TPropiedadDelUsuario: lo que publica una clase del usuario

const
  { Lo que una llamada SIN latidos puede tardar en contestar (con ellos, mas: EsperaDelCliente):
    hay clientes MCP que se rinden al minuto, y lo que llega despues no lo lee nadie y el
    reintento lo repite. Lo usan el juicio de una edicion (DSGN-185) y la fase de los paquetes del
    renderizador (RENDER-027, 1.26) }
  ESPERA_DEL_CLIENTE_MS = 50000;

{ EL plazo de lo que espera un cliente (R4 y A3 del revisor del paisaje de la
  1.27): ADesde, el instante en que empezo la llamada que espera
  (EmpiezaLaEspera); 0 = ninguna, sin plazo ('' y AQuedaMs 0). Con tiempo, '' y
  en AQuedaMs lo que le queda; sin el, AFmt con AQue (lo que se juzgaba) y los
  segundos pasados: DSGN-185 si es una edicion que ya no se escribe (DSGN-290 si fue por esperar su
  turno, EdicionSinTiempo), y
  SR_DSGN_JUEZ_SIN_TIEMPO_FMT (DSGN-188) si lo juzgado ya esta escrito o es un lint. Lo
  preguntan el juez del IDE antes de lanzarse (JuezDelIde: el de una edicion del
  disenador, el de lo que delphi_edit, el changeset o una subida acaban de
  escribir y el de un lint) y el disenador antes de escribir
  (Lsp.DesignerEdit.JuezQueTardo). Sin tiempo tambien si una carga de ESTA llamada agoto su tope: algo
  del form espera al cargar, y la siguiente esperaria lo mismo (GCargaAgotada). }
function PlazoDelCliente(ADesde: UInt64; const AFmt, AQue: string; out AQuedaMs: Integer): string;
{ ...y su reloj: el ADesde de una llamada que empieza ahora. Lo toma la tool al
  empezar y viaja hasta el juez }
function EmpiezaLaEspera: UInt64;
{ Los ms que la llamada que empezo en ADesde lleva con LO SUYO: sin lo que espero su turno de escribir
  (Lsp.MemoriaDeLaLlamada.EsperoSuTurno), que no es de lo que juzga }
function LlevaConLoSuyo(ADesde: UInt64): Int64;
{ DSGN-290 con AQue (el form) si, esperando su turno, a esa llamada no le queda ni MINIMO_PARA_JUZGAR_MS; '' si
  le queda. Se pregunta al coger el turno, antes de cargar nada: con lo que sobraba se cargaba a medias }
function EsperoDemasiado(ADesde: UInt64; const AQue: string): string;

type
  TPeticionRender = record
    Framework: string;         // vcl | fmx
    Path: string;              // el .dfm/.fmx, ya pasado por la puerta de lectura
    Salida: string;            // el .png que deja CorreRender, en la casa del servidor
    Estados: TArray<string>;   // Componente.Propiedad=Valor, uno por entrada
    Componente: string;        // '' = la form entera
    // ...y con Escribe, otros cuyo ORDER=, UNSTORED= y BYCODE= se piden con el suyo (otro
    // --component cada uno): una tanda de set juzgada en UNA carga (F2 de la 1.35)
    OtrosComponentes: TArray<string>;
    Estilo: string;            // fichero (ya por la puerta), plataforma, none o ''
    NoVisuales: Boolean;       // dibujar los no visuales
    Bds: string;               // la version del Delphi del servidor (37.0)
    RaizBds: string;           // su carpeta: el contenedor no lee el registro
    SufijoBpl: string;         // el de sus paquetes ('370'), del dcc32<sufijo>.dll de su bin (F1-2 de la 1.29)
    FicheroPaquetes: string;   // los .bpl que puede cargar, una ruta por linea (lo pone CorreRender)
    Raiz: string;              // form | frame, por el lector de clases del servidor; '' = que mire el ayudante
    // el JUEZ de lo que guarda el IDE (3.11 de la 1.18.0): sin png, el form
    // cargado y escrito por TWriter (WRITTEN=); Carpeta, la del form de verdad
    // cuando Path es una propuesta escrita en otra (sus hermanos y su .pas: se le
    // copian de ahi)
    Escribe: Boolean;
    Carpeta: string;
    // con Escribe, el que se acaba de soltar (insert, set parent=): el juez lo
    // deja como el disenador al soltarlo (FMX: el ultimo de su tabulador, V72)
    Soltado: string;
    // con Escribe, el que acaba de crear su constructor (insert, no set parent=):
    // en un .dfm a otro PPI, la VCL lo escala del de su constructor al del
    // fichero, como al soltarlo en el disenador (A16 de cierre-final-1-29-1)
    Nuevo: string;
    // ...y un insert de VARIOS juzgado en UNA carga (insert items=, 1.38), en vez de Nuevo y
    // Soltado: todos los nuevos en el orden en que se piden, y los que ademas se sueltan
    Nuevos, Soltados: TArray<string>;
    // ...y los ejes de los nuevos sin sitio pedido (SinSitioPedido, --unplaced): alineado arriba o
    // a la izquierda, va detras de los que ya hay en ese lado (1.38)
    SinSitio: TArray<string>;
    // con Escribe y Componente, lo que piden los editores de seleccion de su clase
    // (--askeditors, REQUIRES=): insert (1.32.0) y el cambio de clase (D8 de la 1.35), que
    // ponen una clase nueva en el form; un set de una propiedad, no
    PreguntaEditores: Boolean;
    // ...y el %CLASSGROUP de su unidad (--classgroup): lo que el IDE da a esos editores
    // por ActiveClassGroup (un data module neutro no es de ningun marco)
    GrupoDeClases: string;
    // con Soltado de uno no visual, lo que el agente puso y viaja en el texto (--textprops):
    // el ayudante lo rehace por su constructor y se lo copia del leido (cierre de la 1.32.0)
    PropsDelTexto: TArray<string>;
    // con Escribe, el que el agente borra (delete, --removed): el ayudante lo libera en el
    // form ya cargado, y lo que escribe es lo que su quitada hizo en los demas (K15 del
    // cierre de la 1.32.0)
    Quitado: string;
    // con Escribe, Componente.Propiedad=Valor que el ayudante aplica sobre el form
    // YA cargado antes de escribirlo (--set), como el Inspector del IDE: lo que
    // puso el agente, que leido con el form no hacia lo que hace su clase
    // (B2 de la 1.28). Lo pone JuezDelIde
    Puestas: TArray<string>;
    // EL conversor del IDE (V71): text (binario -> texto) o binary (texto ->
    // binario), los bytes de Path escritos en Salida; sin form ni paquetes.
    // Lo pone ConversionDelIde
    Convierte: string;
    // --unreadableclasses: la pregunta al hacer la caja de paquetes; nada mas en la orden
    ClasesSinLeer: Boolean;
    // --boxes: sin png, donde queda cada control (BOX=). Lo pone delphi_designer layout
    Cajas: Boolean;
    // --orders, con Escribe: ORDER= de CADA componente, no solo del de Componente. Lo pide el
    // aplanado (JuicioDeLaCarga AOrdenes; P5 de la 1.32.0)
    Ordenes: Boolean;
    // --scale: la escala de pantalla de Windows a la que se pinta, en porcentaje
    // (FR_ESCALA_MIN..MAX); 0 = la de siempre. Lo pone preview scale= (C2 de la 1.29)
    Escala: Integer;
    // cuanto puede tardar la llamada, todas sus vueltas, si no es RENDER_TIEMPO_MS:
    // quien tiene otra respuesta que dar no espera lo que espera un preview. El
    // vigia del ayudante sale de el (VigiaDelAyudante)
    PlazoMs: Integer;
    // forms del proyecto, de otra carpeta, de las clases que el ayudante dijo que le
    // faltaban (ancestros y frames, V120b de la 1.24). Lo pone CorreRender
    Lejanos: TArray<string>;
    // ...y los forms de SU carpeta (los hermanos, con sus unidades), A DEMANDA como los
    // lejanos: juzgar y copiar todos en cada pasada costaba 1,46 s de los 1,65 de un form
    // de 416 bytes en una carpeta real de 102 forms, y el ayudante solo los usa para
    // resolver una clase que le falta (D4 de la 1.35). Lo pone CorreRender
    ConHermanos: Boolean;
    // la unidad del form como QUEDARA, para el juez de un insert: su uses nombra ya
    // el frame que se mete, y sin el la regla de la copia sola (FicheroDeClase del
    // ayudante) no lo toma (dirigido de Hermes de la 1.24, punto 2). Lo pone JuezDelIde
    UnidadPropuesta: string;
  end;

  { Una propiedad que el lector se salto (IGNORED=, el OnError de TReader que
    el ayudante contesta Ignore), o el error que lo paro (NOTLOADED=): lo que
    dijo tal cual y sus partes, que da el ayudante con el formato que lo
    compuso (SPropertyException, en SU idioma: PartesDeLectura). Uno de otra
    forma queda solo en Texto (David, 7-oct-2026: que guien al modelo). }
  TIgnorada = record
    Texto: string;
    Componente, Propiedad, Motivo: string; // '' si no casa
    // la clase de la excepcion si NO era del lector (el codigo de un
    // componente: IBX sin gds32.dll, un AV de un bpl); '' si era del lector
    // (EFilerError, EParserError: el fichero). Lo dice el ayudante (IGNORED=)
    Origen: string;
    // el fichero que leia el lector: el form, o el de un frame en linea o un
    // ancestro si fue ahi (IGNORED=, NOTLOADED=; 1.26). '' si no lo dijo
    Fichero: string;
  end;

  { Un no visual de la raiz (NONVISUALS=<Nombre:Clase,...>): el ayudante lo
    escribe 'Nombre:Clase' y aqui se lee en sus partes - lo troceaba la tool
    (segunda revision de la 1.17.0, 2.3 de la 1.18.0). }
  TNoVisual = record
    Nombre, Clase: string;
  end;

  { Un fichero que el ayudante leyo para cargar el form (READ=<sha256>|<ruta>):
    un ancestro, un frame, el .pas de la cadena, con la huella de los bytes
    que uso (B5 rev6 de la 1.18.2). }
  TLeidoPorElJuez = record
    Huella, Ruta: string;
  end;

  { El orden del escritor de UN componente (ORDER=<ruta>=<prop>,...): la raiz por su
    nombre, lo de dentro de un frame en linea por su ruta. Con --orders, uno por
    componente (P5 de la 1.32.0); OrdenDelEscritorDe lo busca }
  TOrdenDelEscritor = record
    Componente: string;
    Props: TArray<string>;
  end;

  { El Align de un control como lo tiene su clase cargada (ALIGNED=<ruta>=<Align>): el que
    el form no escribe por ser el valor por defecto de su clase tambien (B4 del revisor de
    la 1.32.0). En la VCL, DijoVentana y DeVentana: si su clase cargada es de ventana o grafica
    (P4 del revisor del diff de la 1.32.0); FMX no lo dice }
  TAlineadoCargado = record
    Componente, Align: string;
    DijoVentana, DeVentana: Boolean;
  end;

  { Un control donde queda de verdad (BOX=), en coordenadas del form }
  TCajaDeRender = record
    Ruta, Clase, Padre: string; // Padre: su ruta, '' si es la raiz
    X, Y, W, H: Integer;
    Visible: Boolean;
    // donde esta de verdad, si no es su padre: el contenido de un TTabItem o un TScrollBox
    EnContenido: Boolean;
    CX, CY, CW, CH: Integer;
    // el fichero que lo escribe (el de un frame en linea o un ancestro, si es ahi)
    // y su ruta desde la raiz de ese fichero (1.26)
    Fichero, EnFichero: string;
    // lo que FMX pinta de su caja, en las del form: lo que dejan los que recortan a
    // sus hijos (ClipChildren) y el form, dicho por la clase (B11 de la 1.28). La
    // VCL no lo mide: ConPintada = False
    ConPintada: Boolean;
    PinX, PinY, PinW, PinH: Integer;
  end;

  TRespuestaRender = record
    Fallo: string;             // '' = hay imagen; si no, el mensaje para el agente
    Error: string;             // ERROR= del ayudante, tal cual
    Protocolo: string;         // PROTOCOL= del ayudante, tal cual; '' si no lo dijo
    // NOTLOADED=: lo que fallo fue el LECTOR mientras cargaba el form - el
    // fichero, no el ayudante (DSGN-061 de la 1.20)
    NoCarga: Boolean;
    Parada: TIgnorada;         // ...y el error con el que paro, en sus partes
    ClaseDeLaParada: string;   // ...y la clase de su excepcion (NOTLOADED=)
    LineaDeLaParada: Integer;  // LINE=: con --convert, la linea que nombra el parser (0, ninguna)
    Codigo: Cardinal;          // su codigo de salida
    Vencida: Boolean;          // la paro el tiempo: su vigia (FR_RC_TIMEOUT) o nosotros
    Captura: string;           // CAPTURE=
    Ancho, Alto: Integer;      // SIZE=
    Dpi, Sesion: Integer;      // DPI=, SESSION=
    RaizNombre, RaizClase, RaizTipo: string; // ROOT=<nombre>:<clase>:<form|frame>
    Fidelidad, Estilo, Paquetes: string;     // FIDELITY=, STYLE=, PACKAGES=
    // ...de PACKAGES=<cargados>/<conocidos>, los cargados, y si lo dijo: uno que fallo
    // antes de cargar el form no lo dice, y el juez vivo no sabria que lleva (A4 del
    // revisor de la 1.32.0)
    PaquetesCargados: Integer;
    PaquetesFallidos: TArray<string>; // PACKAGEFAILED=: instalados que no se dejan cargar fuera del IDE, y por que
    DijoPaquetes: Boolean;
    // RECYCLE=: el ayudante quedo tocado y no atiende otra peticion (el juez vivo)
    Reciclar: Boolean;
    Fase: string;              // PHASE=: la ultima (FR_FASE_*); '' si no cargo paquetes
    Componentes: Integer;      // COMPONENTS=
    Sustituidas, Avisos: TArray<string>;
    Ignoradas: TArray<TIgnorada>;
    NoVisuales: TArray<TNoVisual>; // NONVISUALS=
    NoVisualesDibujados: Integer; // NONVISUAL=
    HayRect: Boolean;          // RECT= del componente pedido, en pixeles del png
    RectX, RectY, RectW, RectH: Integer;
    // SCALE=: cuantos pixeles del png por cuantas unidades del fichero (1/1 si no lo
    // dijo). EnUnidadesDelFichero y UnidadesPorPixel, los que las usan (C2 de la 1.29)
    EscalaPixeles, EscalaUnidades: Integer;
    MsCarga, MsPintado: Integer; // MS=
    MsTotal: Int64;            // lo que tardo de verdad, lanzamiento incluido
    Escrito: TArray<string>;   // WRITTEN=: el form como lo guarda el IDE, con sus blancos
    // ORDER=: del componente pedido, sus propiedades publicadas en el orden en
    // que las escribe su escritor (1.22.1)
    Orden: TArray<string>;
    // ...y con --orders, el de cada componente (OrdenDelEscritorDe)
    Ordenes: TArray<TOrdenDelEscritor>;
    // ...y el UNSTORED= y el BYCODE= de CADA componente pedido, por su nombre (con varios
    // --component: F2 de la 1.35); los de arriba son los del ultimo (DelComponente los busca)
    NuncaGuardadasDe, PorCodigoDe: TArray<TOrdenDelEscritor>;
    // ...y el PARENTOF= de cada uno: en que padre quedo cargado (Props, uno o vacio: ninguno);
    // el que no lo dice no vive dentro de otro (el cambio de clase, C1 de la 1.35)
    PadresDe: TArray<TOrdenDelEscritor>;
    // ALIGNED=: el Align cargado de cada control con uno (con --writeback); DijoAlineados, si
    // el escritor contesto (sin ninguno alineado, la lista va vacia y dicha)
    Alineados: TArray<TAlineadoCargado>;
    DijoAlineados: Boolean;
    // UNSTORED=: del componente pedido, las publicadas que su clase declara
    // stored False - el escritor no las escribe nunca por su nombre (1.22.1)
    NuncaGuardadas: TArray<string>;
    // BYCODE=: del componente pedido, lo que su clase define POR CODIGO sin
    // escritor - tampoco se escribe por su nombre, y su lector lo pone donde
    // quiere (FontColor de un TEdit FMX va a TextSettings; C9 de la 1.28)
    PorCodigo: TArray<string>;
    // REQUIRES=: del componente pedido, las unidades que piden los editores de
    // seleccion de su clase (RequiresUnits: el IDE las pone en el uses al soltarlo)
    // y NOTASKED=, los que no se dejaron preguntar (sus nombres), con --askeditors
    // (insert, 1.32.0)
    UnidadesQuePide, EditoresSinPreguntar: TArray<string>;
    // ...y los de CADA componente pedido, por su nombre (DelComponente): el cambio de clase de
    // una tanda pregunta a los editores de todas sus clases nuevas en UNA carga (D8 de la 1.35)
    UnidadesQuePideDe, EditoresSinPreguntarDe: TArray<TOrdenDelEscritor>;
    // con Error: las Componente.Prop de APuestas que no se dejaron poner sobre el form cargado
    // (NOTSET=; un evento, una de otro modulo)
    NoPuestas: TArray<string>;
    // UNDONE=: las Componente.Prop de APuestas que otra puesta de despues dejo con otro valor
    Deshechas: TArray<string>;
    // PLACED=: ...y los sitios de hermanos con el mismo Align, que dicen su orden
    Colocadas: TArray<string>;
    // de un componente pedido de la VCL. COVEREDBY=: lo que se pinta encima y lo tapa entero. NOTSHOWN=: lo que no
    // se pinta, el o uno de los suyos hacia arriba, y el state que lo ensena
    TapadoPor: TArray<string>;
    NoSePinta, ComoSePinta: string;
    // PARENTOF=: del componente pedido, si SU clase dice que vive dentro de otro
    // (HasParent) y en cual quedo ('' = en ninguno); sin la clave, no vive en otro
    ViveDentro: Boolean;
    SuPadre: string;
    // UNAPPLIED=: lo que el lector leyo y no pudo aplicar - el metodo de un
    // evento, una referencia que no resolvio -, por su valor (1.22.1)
    NoAplicados: TArray<string>;
    SinLeer: TArray<string>;   // PARTIAL=: sin que ancestro (o fichero) se leyo el form
    ClasesSinLeer: TArray<string>; // UNREADABLECLASS=: las clases COM que su contenedor no busca
    Cajas: TArray<TCajaDeRender>;  // BOX=
    Leidos: TArray<TLeidoPorElJuez>; // READ=: lo que leyo para cargarlo, con su huella
  end;

  { Lo que un juez NO escribe porque su ayudante no pudo aplicarlo al form cargado,
    no porque el IDE no lo guarde: el valor de cada evento y de cada referencia que
    no resolvio o que nombra a un sustituto (UNAPPLIED=) y lo que su lector se salto
    (IGNORED=). Quien escribe lo conserva del fichero (1.22.1; Lsp.DesignerEdit,
    LaConservaDelFichero). Y las clases que cargo con un sustituto, que no hace lo suyo.
    De una respuesta, NoAplicadoPor }
  TNoAplicadoPorElJuez = record
    Valores: TArray<string>;
    Ignoradas: TArray<TIgnorada>;
    Sustituidas: TArray<string>;
  end;

  { Los documentos de lo que el ayudante leyo para un form: el del form (de quien
    llama, que lo libera) y, uno por fichero, el de cada frame en linea o ancestro
    que nombra lo que dijo (IGNORED=, NOTLOADED=, BOX=). EL sitio donde se busca lo
    que no esta escrito en el form pedido (Hermes, dirigido de la 1.26: salia sin
    linea, o con line=0, y sin decir donde estaba). }
  TFicherosDelForm = class
  private
    FForm: string;
    FDoc: TStyleDoc;
    FRutas: TArray<string>;
    FDocs: TArray<TStyleDoc>; // los de FRutas, en su orden; nil el que no se lee
  public
    { ADoc, el documento de AForm (puede ser el de una propuesta, la del juez) }
    constructor Create(ADoc: TStyleDoc; const AForm: string);
    destructor Destroy; override;
    { El documento de AFichero: el del form si es el o si es ''; nil si no se lee
      (la puerta de lectura de la jaula, la de todo designer). AOtro, AFichero si
      no es el form; '' si lo es }
    function Doc(const AFichero: string; out AOtro: string): TStyleDoc;
  end;

{ El renderizador de AFramework (vcl|fmx) junto al exe del servidor; '' si
  no esta. ANombre sale siempre, para decir cual falta. }
function FormRenderExe(const AFramework: string; out ANombre: string): string;

{ LA orden de un render: '' y AOrden, o el rechazo. Un valor con comillas o
  con un caracter de control se niega: el lector de argumentos de Delphi no
  tiene escape para una comilla, y lo que fuera detras seria OTRO
  interruptor (un --out fuera de la jaula). }
function ComponeOrdenDeRender(const AExe: string; const APeticion: TPeticionRender;
  out AOrden: string): string;

{ Una medida del png (RECT=) en unidades del fichero, por el SCALE= de su render:
  la inversa de la escala que aplico el ayudante (C2 de la 1.29) }
function EnUnidadesDelFichero(const ARespuesta: TRespuestaRender; APixeles: Integer): Integer;
{ ...y las unidades del fichero por pixel del png, para el frame de la entrega }
function UnidadesPorPixel(const ARespuesta: TRespuestaRender): Double;
{ '' si AEscala (porcentaje; 0 = sin ella) es una escala que el renderizador pinta
  (FR_ESCALA_MIN..MAX, las del protocolo); si no, DSGN-190. El juez de preview scale=,
  antes de lanzar nada; el renderizador lo vuelve a juzgar (RENDER-030) }
function EscalaDenegada(AEscala: Integer): string;

{ El --root de un render (form | frame): lo que es la raiz de la unidad para
  el IDE, por sus jueces (Lsp.ProjectUnits.RaizDeDesigner, EL lector: su cadena
  contra la tabla del marco, sin esperarla, y si no llega, el registro del
  IDE en un .dproj que la lista), y solo si su designer es el form pedido (un X.fmx al lado
  de un X.dfm: la unidad es del .dfm). Un modulo se lee en la form. Si no se
  sabe, '': que mire el ayudante. La unidad, ya por la puerta de lectura de
  quien llama. Nunca lanza (segunda revision de la 1.17.0: un sufijo
  adivinado viajaba como un hecho; despues, una lista de nombres). }
function RaizParaElRender(const ARuta: string): string;

{ La clase en la que el lector del IDE (el ayudante) lee la raiz, por la
  clase de raiz que dijo (RaizTipo: frame o form): su frame o su form. La
  componian igual, a mano, lo que no cargo (LoQueNoCargo) y preview. }
function ClaseDelSustituto(const ARaizTipo: string): string;
{ Si el ayudante pinto por WM_PRINT (su FIDELITY=, la palabra del protocolo):
  la nota de preview lo dice. Se comparaba con un 'print' a mano (C2-3 de la
  1.28) }
function EsFidelidadDeImpresion(const AFidelidad: string): Boolean;

{ Un mensaje del lector EN PARTES (FR_PARTES_SEP, de IGNORED= y NOTLOADED=)
  -> TIgnorada: EL lector, inverso de FormRender.Partes.LecturaEnPartes (el de los
  renderizadores y el del conversor de estilos).
  Componente es el Name del objeto (o su clase, el de un item de una
  coleccion: lo que pone TReader) y Propiedad su ruta (Font.Size). Aqui se
  partia el texto con el formato INGLES, y el RTL del ayudante habla el idioma
  de Windows (medido el 18-oct-2026: en aleman no nombraba nada). }
function PartesDeLectura(const AValor: string): TIgnorada;

{ La linea (1-based) que nombra lo que dijo el lector en AI - su componente y
  su propiedad - en el fichero que leia (AI.Fichero: el form, o el de un frame
  en linea o un ancestro), o 0 si no nombra ninguna. ADoc, el documento en el que
  esta (de AFicheros, que lo libera; nil si no se lee); AFichero, ese fichero si
  no es el form ('' si lo es). EL localizador: lo hacia a mano el preview para
  sus ignored, y lo piden tambien LoQueNoCargo y lint. }
function LineaDeLoLeido(AFicheros: TFicherosDelForm; const AI: TIgnorada; out ADoc: TStyleDoc;
  out AFichero: string): Integer;

{ Si el fichero que leia el lector cuando dijo algo (AFichero: el Fichero de una
  TIgnorada) es el form AForm, y no un frame en linea ni un ancestro; '' (no lo
  dijo) o sin AForm cuentan como el form. EL juicio: lo hacia a mano
  TFicherosDelForm.Doc, y lo piden los que atribuyen lo que dijo el lector a un
  componente del form por su nombre (C9 de la 1.28, medido: el Edit1 de un frame
  o de un ancestro con un valor que no carga se tomaba por el Edit1 del form). }
function LeidoEnElForm(const AFichero, AForm: string): Boolean;

{ Si lo que el lector se salto (AI) es una propiedad de la RAIZ (ARaizNombre)
  que publica una clase del USUARIO (APublicadas: las Propias de RaizParaElLector): el
  renderizador no carga las clases del usuario y no la conoce, asi que no es
  un error del form (DSGN-152); ASuya, cual. EL juicio de preview, que dice
  cuales son, y de LoQueNoCargo, que no las da por lo que no carga. }
function IgnoradaDelUsuario(const ARaizNombre: string; const AI: TIgnorada;
  const APublicadas: TArray<TPropiedadDelUsuario>; out ASuya: TPropiedadDelUsuario): Boolean;

{ Lo que el LECTOR del IDE no cargo de un form (R: lo que se salto y, si fue
  suyo - NoCarga -, el error que lo paro), uno por linea, lo que dijo TAL
  CUAL con la linea de ADoc que nombra (SF_DSGN_LINEA_AVISO_FMT, la forma de
  los avisos del lint), o la del fichero que leia el lector, con su nombre (el de
  un frame en linea o un ancestro: SF_DSGN_LINEA_AVISO_EN_FMT); sin linea, solo lo
  que dijo, y el fichero si no es el form. Sin repetir: el error
  que lo paro suele ser el ultimo que se salto. ADoc nil: todo sin linea.
  AForm, el form de verdad (su .pas dice lo que publica el usuario).
  ANoConfirmado: el motivo de DSGN-154 por lo que NO va entre lo que no carga,
  porque no se puede afirmar del fichero: algo de la RAIZ que es de su clase y
  no de la form en la que la lee el lector (DeLaRaizQueElLectorNoVe), una
  excepcion del codigo de un componente (DelCodigoDeUnComponente) o las partes de un
  componente de una clase que no esta instalada (PartesDeClaseNoInstalada). }
function LoQueNoCargo(const R: TRespuestaRender; ADoc: TStyleDoc; const AForm: string;
  out ANoConfirmado: string): TArray<string>;

{ Lo que el lector se salto por una excepcion que NO era suya (Origen: la
  clase, que dice el ayudante por la jerarquia de la RTL): la lanzo el codigo
  de un componente - IBX sin gds32.dll, un TActionManager sin su unidad de
  estilo, un AV de un bpl -, no la lectura de una linea. No es del fichero,
  que se sepa: DSGN-154 con el motivo, no un aviso (corpus del 18-oct-2026).
  Un "Ancestor for X not found" si es del lector (EReadError) y sigue siendo
  aviso: lo mide V3 de test_lint_vistas_1202. }
function DelCodigoDeUnComponente(const AI: TIgnorada): Boolean;

{ Lo que el lector salto de un objeto cuya clase el ayudante SUSTITUYO
  (ASustituidas: no esta instalada, y su sustituto no publica sus
  propiedades): la nota de una clase de terceros (DSGN-039), no un valor malo
  del form. EL juicio de LoQueNoCargo (el lint) y del preview, que lo contaba en
  DSGN-114 y mandaba quitarlo (revisor del paisaje de la 1.28, J2). }
function DeClaseSustituida(AFicheros: TFicherosDelForm; const AI: TIgnorada;
  const ASustituidas: TArray<string>): Boolean;

{ Lo que se salto es un frame que se contiene a si mismo (RENDER-026): del fichero,
  no del codigo de un componente. }
function EsFrameCiclico(const AI: TIgnorada): Boolean;

{ Lo que se salto NO salio de la lectura de un fichero: lo dijo un padre al soltarsele un control con el form ya
  cargado (FormRender.Vcl.AdoptaLosNuevos lo escribe SIN fichero; el lector dice siempre el que leia). Con el
  escrito el form carga, y el IDE lo quita al guardar (DSGN-280) }
function EsDeAlSoltarlo(const AI: TIgnorada): Boolean;

{ El componente de AI elige sus PARTES por una clase que esta instalacion no
  tiene: una propiedad suya '...ClassName' con un nombre de clase que la tabla
  del marco no conoce (ItemAppearanceClassName = 'TMultiDetailItemAppearance',
  que registra una unidad del proyecto y el lector no carga): lo que el lector
  salto debajo no se puede confirmar. AProp y AClase, cuales. Sin tabla, o sin
  documento, no se sabe: False (y queda como aviso). }
function PartesDeClaseNoInstalada(ADoc: TStyleDoc; const AI: TIgnorada; AFmx: Boolean;
  out AProp, AClase: string): Boolean;

{ Lo que dijo el lector de AI, con la clase de la excepcion delante si no era
  suya ('EIBClientError: ...'): EL compositor, para el lint (LoQueNoCargo) y
  el preview (revisor de la 1.20.2: dos emisores). }
function TextoDeIgnorada(const AI: TIgnorada): string;

type
  { Lo que es cada cosa que el lector del IDE se salto de un form, por EL juicio
    (ClaseDeIgnorada) del lint (LoQueNoCargo) y del preview: lo escribian los dos
    a mano, cada uno en su orden y con su comparacion (DH5 de la 1.29). }
  TClaseDeIgnorada = (
    ciDelUsuario,   // la publica en la raiz una clase del usuario (DSGN-152)
    ciSustituida,   // de un objeto cuya clase sustituyo el ayudante (DSGN-039)
    ciRaizNoVista,  // de la clase de la raiz, que el lector lee en otra (DSGN-157)
    ciDelCodigo,    // una excepcion del codigo de un componente, no del lector
    ciDelProyecto,  // bajo las partes de una clase que esta instalacion no tiene
    ciFrameCiclico, // un frame que se contiene a si mismo (RENDER-026)
    // una propiedad que el FUENTE de su clase publica y el paquete INSTALADO no:
    // el IDE no abre el form, un programa compilado con ese fuente si (DSGN-206)
    ciPaqueteAtrasado,
    ciDelForm);     // del fichero: lo que no carga

  { Lo que hace falta para juzgar lo que se salto de UN form: sus documentos (de
    quien llama, que los libera), el Name de su raiz, lo que publica la cadena
    del usuario (RaizParaElLector), la clase en la que el lector la lee
    (ClaseDelSustituto), las clases que sustituyo el ayudante y el marco. }
  TJuicioDeIgnoradas = record
    Ficheros: TFicherosDelForm;
    RaizNombre: string;
    Raiz: TRaizParaElLector;
    Sustituto: string;
    Sustituidas: TArray<string>;
    EsFmx: Boolean;
  end;

{ Lo que es AI (TClaseDeIgnorada), en ESTE orden: lo del usuario, lo sustituido,
  lo de la raiz que el lector no ve, lo del codigo de un componente, lo de las
  partes de una clase del proyecto, un frame ciclico, lo de un paquete instalado
  mas viejo que su fuente y, si no, del form. ASuya, la propiedad del usuario
  (ciDelUsuario); APropCn y AClaseCn, la propiedad que elige las partes y su
  clase (ciDelProyecto), o AClaseCn la del componente (ciPaqueteAtrasado). La raiz se compara como
  identificador (MismoIdentificador, la regla de B-C4: el lint tenia SameText). }
function ClaseDeIgnorada(const AJ: TJuicioDeIgnoradas; const AI: TIgnorada;
  out ASuya: TPropiedadDelUsuario; out APropCn, AClaseCn: string): TClaseDeIgnorada;

type
  // las partes de un componente de una clase que no esta instalada: que
  // propiedad las elige, con que clase, y lo que el lector salto debajo
  TPartesDelProyecto = record
    Componente, Prop, Clase, Saltado: string;
  end;

  { Lo que el lector del IDE se salto de UN form, juzgado por ClaseDeIgnorada y
    agrupado UNA vez para el lint (LoQueNoCargo) y el preview. Cada uno lo
    resumia a mano: de las partes de una clase del proyecto el preview decia
    solo lo que dijo el lector, sin el componente, la propiedad ni la clase que
    el lint nombraba, y la clase de un paquete atrasado se contaba "una vez" con
    un bucle propio en cada lado (S2 de la revision del preview, 7-dic-2026). }
  TResumenDeIgnoradas = record
    // lo que publica en la raiz una clase del usuario, 'Prop (Clase, fichero)':
    // el preview lo nombra (DSGN-152: su imagen no lo pinta); el lint lo calla
    // a proposito, que el form real lo lee: ni es un aviso ni un "no se sabe"
    Suyas: TArray<string>;
    // de la clase de la raiz, que el lector lee en otra: las propiedades
    NoVistas: TArray<string>;
    // una excepcion del codigo de un componente: lo que dijo (TextoDeIgnorada)
    DelCodigo: TArray<string>;
    // bajo las partes de una clase del proyecto: por componente (B-C4)
    Proyecto: TArray<TPartesDelProyecto>;
    // lo que es del fichero, en el orden en que se lo salto el lector: del form,
    // un frame ciclico y lo de un paquete atrasado (el lint lo dice con su linea)
    ConLinea: TArray<TIgnorada>;
    // cuantas son del form (ciDelForm): las de "no abrira" del preview (DSGN-114)
    DelForm: Integer;
    // las clases de un paquete instalado mas viejo que su fuente, una vez como
    // identificador, y cuantas propiedades suyas se salto el lector (DSGN-206)
    Atrasadas: TArray<string>;
    NAtrasadas: Integer;
  end;

{ EL resumen de lo que el lector se salto (AIgnoradas), juzgado por AJ: lo leen el
  lint (LoQueNoCargo) y el preview, que no lo rehacen. }
function ResumenDeIgnoradas(const AJ: TJuicioDeIgnoradas;
  const AIgnoradas: TArray<TIgnorada>): TResumenDeIgnoradas;

{ Los motivos de lo que no se puede afirmar del fichero: el codigo de un
  componente (SF_DSGN_LECTOR_DEL_CODIGO_FMT) y las partes de una clase del
  proyecto, con el componente, la propiedad y la clase
  (SF_DSGN_LECTOR_CLASE_DEL_PROYECTO_FMT). UN compositor para el DSGN-154 del
  lint y el DSGN-163 del preview. Lo de la raiz que el lector no ve no va: cada
  uno lo dice con su texto (el lint en su motivo, el preview en DSGN-157). }
function MotivosNoConfirmados(const AR: TResumenDeIgnoradas): TArray<string>;

{ La salida del renderizador -> sus campos (las lineas '#' son traza). }
function LeeRespuestaDeRender(const ASalida: string): TRespuestaRender;

{ AEstilo (el style= de preview) es la palabra del protocolo que pide sin
  estilo (FR_ESTILO_NINGUNO, sin mayusculas, como la lee el renderizador): la
  tenia a mano delphi_designer (DH4 de la 1.29). }
function EsEstiloNinguno(const AEstilo: string): Boolean;

{ Lanza el renderizador y lee lo que contesta. Fallo = '' si hay imagen en
  APeticion.Salida; si no, el mensaje que toca (el ERROR= del ayudante tal
  cual si ya lleva su etiqueta). Nunca lanza.
  Siempre DENTRO de un contenedor por llamada (V65 de la 1.24; Lsp.Sandbox): el
  codigo de diseno de los paquetes lee y escribe lo que un form le pida, y ahi
  no alcanza nada de las raices, del servidor ni de la red. Sus ficheros van
  COPIADOS a la carpeta de esta llamada, lo que dice se traduce de vuelta a las
  rutas de verdad, y sin contenedor no se dibuja (DSGN-177). }
function CorreRender(const APeticion: TPeticionRender): TRespuestaRender;

{ LA caja de los ayudantes que corren en un contenedor (los paquetes del IDE, los
  dos renderizadores y el conversor de estilos, CajaDePaquetes) y el PATH con el
  que encuentran lo suyo; '' si esta, si no el motivo, sin etiqueta: quien la
  pide lo dice con su mensaje (DSGN-177, STYLE-065). Quien la toma la suelta
  con SueltaCaja cuando su ayudante acaba: una caja en uso no se purga. }
function CajaDeLosAyudantes(out ACaja, APath: string): string;
procedure SueltaCaja(const ACaja: string);
{ LA ejecucion de un ayudante de la caja (los renderizadores, el conversor de
  estilos) en su contenedor AC, con su carpeta AEtapa: su consola, y el entorno
  sin la configuracion del servidor y con el PATH de la caja (APathHijo, el de
  CajaDeLosAyudantes). La escribian a mano los tres que lanzan uno (R5 del
  revisor del paisaje de la 1.27). Lanza como RunCapturedEnContenedor. }
function CorreAyudante(const AOrden, AEtapa: string; const AC: TContenedor;
  const APathHijo: string; ATimeoutMs: Integer; out ACodigo: Cardinal;
  out AVencido: Boolean): string;
{ Si un ayudante dijo OTRA version de su protocolo que AVersion (ADijo, lo de su
  PROTOCOL=; '' si no lo dijo) en una salida con algo, sin que el servidor lo
  parara por el plazo y con un codigo de los suyos (hasta AUltimoCodigo): lo que
  diga se leeria mal y sin ruido. Uno que murio sin decir nada, al que paro el
  servidor o con un codigo que no es suyo no es eso, y sigue por su rama. LA
  puerta de version de los ayudantes: el renderizador y el conversor de estilos
  la escribian cada uno (C13 del revisor del paisaje del cierre de la 1.26). }
function DijoOtraVersion(const ADijo: string; AVersion: Integer; const ASalida: string;
  ACodigo, AUltimoCodigo: Cardinal; AVencido: Boolean): Boolean;
{ Un mensaje sin la casa del servidor por dentro (su temporal): lo que dice un
  ayudante o una excepcion de su lanzamiento puede nombrarla }
function SinNuestraCasa(const AMensaje: string): string;
{ Si esos bytes son un programa o una biblioteca, por su cabecera y no por su nombre:
  de eso no se copia nada al lado del ayudante. }
function EsEjecutable(const ABytes: TArray<Byte>): Boolean;

{ La ruta de un paquete de la lista del IDE (AValor, el nombre del valor en
  Known Packages: $(BDSBIN)\x.bpl o una ruta) con sus macros resueltas; una sin
  valor se queda, y el paquete sale como que falta: vacia daria \Bpl\x.bpl, la
  raiz de la unidad actual. }
{ La carpeta del form que pidio el agente y ese form. Con Carpeta, lo que se le
  da a leer al ayudante (Path) es la propuesta del juez, escrita en otro sitio:
  lo escribian a mano seis sitios (P14 del revisor). }
function CarpetaDelFormDeVerdad(const APeticion: TPeticionRender): string;
function FormDeVerdad(const APeticion: TPeticionRender): string;
{ Un paquete del IDE como lo escribe su registro (Known Packages), con sus
  macros por EL expansor (Lsp.Dproj.ExpandeMacros con AVars, la tabla de
  IdeMacroVars); una que no conoce se queda, y el paquete sale como que falta.
  Sabia tres a mano ($(BDS), $(BDSBIN), $(BDSCOMMONDIR)): uno de GetIt o del
  usuario salia como que faltaba (forma 21 del revisor del paisaje de la 1.26). }
function RutaDePaqueteDelIde(const AValor: string; AVars: TStrings): string;

type
  { Una clase COM en proceso: su CLSID, su biblioteca y su modelo de hilos }
  TClaseCom = record
    Clsid, Dll, Hilos: string;
  end;

{ El manifiesto con el que un ayudante tiene AClases sin buscarlas en el
  registro: un <file> por biblioteca, con su ruta. De dos bibliotecas de igual
  nombre, la primera: un manifiesto no distingue un <file> de otro por su
  carpeta. Dentro de ABase, el que el ayudante ya lleva (delante de su cierre:
  lo suyo se queda), o uno con ellas solas sin el. '' si no hay clases. }
function ManifiestoDeClases(const AClases: TArray<TClaseCom>; const ABase: string = ''): string;

{ EL JUEZ de lo que guarda el IDE (3.11 de la 1.18.0; norma 6: lo que dice un
  juez real se le pregunta): ATexto, un form PROPUESTO para APath (en AEnc),
  cargado por el renderizador de su framework como lo carga el designer -
  modo diseno, los paquetes del IDE, sus frames y ancestros desde la carpeta
  de APath - y escrito por TWriter, lo que hace el IDE al guardar: AEscrito.
  ASustituidas, las clases que no pudo cargar (su sustituto no sabe como las
  escribe el IDE); ASinLeer, los ancestros sin los que leyo el form (PARTIAL=:
  un juicio a medias); ALeidos, los ficheros que leyo para cargarlo (READ=:
  quien escribe lo juzgado los vuelve a mirar, CambioEnLoLeido). '' si bien;
  si no, el fallo, en AError el ERROR= del ayudante tal cual ('' si se paro
  por tiempo: no juzgo, como uno que no contesto) y, si lo que
  fallo fue el lector (NOTLOADED=), en AParada su error en partes. La
  propuesta se escribe en una carpeta de descarga del temporal del disenador
  y se borra siempre. ASoltado: el componente que se acaba de soltar en el
  form (TPeticionRender.Soltado). ADesde: el GetTickCount64 en que empezo a
  juzgarse la edicion, que tiene ESPERA_DEL_CLIENTE_MS desde ahi; 0 = el
  plazo de un preview (JuezDelIde). AQuitado: el que se borra, liberado en el
  form cargado antes de escribirlo (TPeticionRender.Quitado; delete). }
function ComoLoEscribeElIde(const APath, ATexto, AEnc: string; out AEscrito: string;
  out ASustituidas, AAvisos, ASinLeer: TArray<string>; out ALeidos: TArray<TLeidoPorElJuez>;
  out AError: string; out AParada: TIgnorada; const ASoltado: string = '';
  const AUnidad: string = ''; ADesde: UInt64 = 0; const AQuitado: string = ''): string;
{ ...y EL juicio que da, con la respuesta entera: Error sin el de un plazo vencido y
  Parada con un ciclo de frames, como ComoLoEscribeElIde, que es lo que saca de aqui.
  Para quien necesita mas: lo que no aplico (NoAplicadoPor), el CON de
  LoQueHizoEnOtros (K13 de la 1.32.0). AOrdenes: ademas, el orden del escritor de
  CADA componente (Ordenes, OrdenDelEscritorDe): el aplanado (P5 de la 1.32.0).
  ASinSitio (SinSitioPedido): el soltado al que nadie dio sitio, para que vaya detras de los de
  su lado - el de un FRAME, que solo pasa por este juicio (1.38) }
function JuicioDeLaCarga(const APath, ATexto, AEnc: string; const ASoltado: string = '';
  const AUnidad: string = ''; ADesde: UInt64 = 0; const AQuitado: string = '';
  AOrdenes: Boolean = False; const ASinSitio: string = ''): TRespuestaRender;
{ Si el lector del IDE no pudo cargar alguna propuesta de AForm en esta llamada (una excepcion suya, no un
  plazo): barato, y lo que hace falta para preguntarlo de verdad antes de escribir (Lsp.DesignerEdit.NoSeAbriria) }
function ElLectorNoPudo(const AForm: string): Boolean;
{ Del juicio ARespuesta (con AOrdenes), el orden del escritor del componente ARuta (la
  raiz por su nombre, lo de un frame en linea por su ruta); [] si no lo dijo }
function OrdenDelEscritorDe(const ARespuesta: TRespuestaRender; const ARuta: string): TArray<string>;
{ La lista de ARuta en ALista (Ordenes, NuncaGuardadasDe, PorCodigoDe de un juicio): la
  ruta como compara Pascal sus nombres; [] si no la dijo. EL buscador de las tres }
function DelComponente(const ALista: TArray<TOrdenDelEscritor>; const ARuta: string): TArray<string>;
{ Lo que el juez de ARespuesta no aplico (UNAPPLIED=, IGNORED=) }
function NoAplicadoPor(const ARespuesta: TRespuestaRender): TNoAplicadoPorElJuez;
{ Donde queda cada control de ATexto, un form PROPUESTO para APath, cargado como lo
  carga el disenador (Cajas, BOX=), sin escribirlo: el juez del orden A LA VISTA de
  los alineados (P6 de la 1.32.0). ADesde, como en ComoLoEscribeElIde }
function CajasDeLaPropuesta(const APath, ATexto, AEnc: string; ADesde: UInt64): TRespuestaRender;

{ EL JUEZ de las propiedades de UN componente (1.22.1): ATexto, un form
  PROPUESTO para APath, cargado y escrito como lo guarda el IDE (el de
  ComoLoEscribeElIde) y, del componente AComponente, el orden en que su
  escritor escribe sus propiedades (Orden). La respuesta entera, con lo que
  sustituyo, salto o no leyo; Fallo si no se pudo preguntar. ADesde, el de
  ComoLoEscribeElIde. ANuevo: AComponente lo acaba de crear su constructor
  (insert): en un .dfm a otro PPI, escalado como al soltarlo (A16). ASoltado:
  el que se acaba de soltar, como en ComoLoEscribeElIde (insert: el form entero
  como lo deja el disenador, para LoQueHizoEnOtros; 1.32). AUnidad: la unidad
  como quedara, la de ComoLoEscribeElIde ('' = la del disco): en una tanda, el
  frame del proyecto de un item anterior solo lo nombra la propuesta. APreguntaEditores:
  ademas, lo que piden los editores de seleccion de su clase y de las de AOtros (--askeditors:
  insert, 1.32.0, y el cambio de clase, D8 de la 1.35 - codigo de diseno de terceros que un set
  de una propiedad no necesita). APropsDelTexto:
  con ASoltado de uno no visual, lo que el agente puso y va en el texto, que el
  rehecho copia del leido (--textprops). AOtros: otros componentes del mismo juicio, con su
  orden, sus stored False y lo suyo por codigo como el de AComponente (Ordenes,
  NuncaGuardadasDe, PorCodigoDe; DelComponente los busca): una tanda de set juzgada en
  UNA carga (F2 de la 1.35). }
function PropiedadesComoLasEscribeElIde(const APath, ATexto, AEnc, AComponente: string;
  ADesde: UInt64 = 0; const APuestas: TArray<string> = nil; ANuevo: Boolean = False;
  const ASoltado: string = ''; const AUnidad: string = ''; APreguntaEditores: Boolean = False;
  const APropsDelTexto: TArray<string> = nil; const AOtros: TArray<string> = nil;
  const ASinSitio: string = ''): TRespuestaRender;
{ Lo que se le dice al ayudante de uno nuevo sin sitio pedido en X o en Y: alineado a ese lado, va
  detras de los que ya hay (--unplaced; el porque, en FormRender.Comun.EjeDetras). '' si lo tiene
  en los dos. El ASinSitio de este juicio y el de JuicioDeVariosNuevos }
function SinSitioPedido(const ANuevo: string; AEnX, AEnY: Boolean): string;
{ Un insert de VARIOS juzgado en UNA carga (insert items=, 1.38): el form PROPUESTO, con todos
  ANuevos dentro, como lo guarda el IDE tras ponerlos uno detras de otro en ese orden - los de
  ASoltados, soltados como el disenador - y cada uno con lo suyo de APuestas antes del
  siguiente (FormRender.Comun.CadaNuevo). ASusPropiedades: ademas, de cada uno, lo de
  PropiedadesComoLasEscribeElIde (Ordenes, NuncaGuardadasDe, PorCodigoDe) y, con AConEditores,
  UnidadesQuePideDe (DelComponente los busca); sin el, solo el form escrito: el orden. Con
  Error y NoPuestas, las que han de ir en ATexto en vez de en APuestas }
function JuicioDeVariosNuevos(const APath, ATexto, AEnc: string; const ANuevos, ASoltados: TArray<string>;
  const AUnidad: string; ADesde: UInt64; const APuestas: TArray<string>; ASusPropiedades: Boolean;
  AConEditores: Boolean = True; const ASinSitio: TArray<string> = nil): TRespuestaRender;

{ Los colores sin alfa del form FMX APath con el texto ATexto (en AEnc): los
  candidatos de la gramatica (Lsp.Styles.CandidatosSinAlfa) que no estaban
  ya en AAntes (el texto de antes de una edicion; '' = todos), juzgados por
  el escritor del IDE (ComoLoEscribeElIde: el ayudante, un proceso aparte,
  FUERA de los cerrojos) con EL emparejado de Lsp.Styles. Sin candidatos
  nuevos no se le pregunta: un form normal no lo paga. delphi_edit escribia
  Fill.Color = xFF7DFC6 y el lint decia CLEAN (V154 de la 1.23.1, medido).
  False si no se pudo preguntar, o si el ayudante sustituyo una clase o leyo
  sin un ancestro (lo que escribe no seria lo que guarda el IDE). Nunca
  lanza. ADesde: el de la llamada que espera (PlazoDelCliente); 0, sin plazo. }
function ColoresSinAlfaDeForm(const APath, ATexto, AEnc, AAntes: string;
  out AColores: TArray<TColorSinAlfa>; ADesde: UInt64): Boolean;
{ ...y su nota (DSGN-176 y una linea por color), o []: la del lint y la de
  tras una edicion (Lsp.JuicioDeForms.LintDeForm, con el lector) }
function NotaDeColoresSinAlfa(const APath, ATexto, AEnc, AAntes: string; ADesde: UInt64): TArray<string>;

{ CON el cerrojo, justo antes de escribir lo que juzgo el ayudante: '' si
  cada fichero que leyo para cargar el form (ALeidos) sigue con los bytes de
  su huella; si no, el nombre del primero que cambio (o que ya no se deja
  leer). La huella, por EL hash de la casa (Sha256DeBytes), el mismo con el
  que la compone el ayudante; los bytes, por la puerta de leer. }
function CambioEnLoLeido(const ALeidos: TArray<TLeidoPorElJuez>): string;

{ EL JUEZ de un form ENTERO por el lector del IDE (DSGN-061 de la 1.20):
  ATexto cargado como lo carga el designer - el mismo ayudante y la misma
  carpeta de ComoLoEscribeElIde - y lo que no cargo, con las lineas de ATexto
  (LoQueNoCargo). Lo piden el lint y el juicio de lo escrito cuando las
  tablas callan: el valor de una propiedad que la clase guarda por codigo no
  tiene tipo en la tabla, y solo lo juzga el lector (FontColor = -65536 en un
  TEdit FMX: delphi_edit lo escribia sin avisar y el lint decia CLEAN de un
  form que no abria). ANoPregunto: por que no se le pudo preguntar (sin
  renderizador, el tiempo, un paquete que revento al cargar): entonces no hay
  lineas y no se sabe. Nunca lanza. ADesde: el de la llamada que espera
  (PlazoDelCliente); 0, sin plazo. Tras una escritura el juez llegaba con su
  propio plazo, el de un preview: dos jueces de 75 s con lo escrito ya en disco
  y el cliente rendido al minuto (A3 del revisor del paisaje de la 1.27). }
function LoQueNoCargaElIde(const APath, ATexto, AEnc: string; out ANoPregunto: string;
  ADesde: UInt64): TArray<string>;

{ La nota DSGN-183 de un form: los literales de ALineas que preview negaria,
  por EL juez de preview y desde la carpeta del form, sin ensenar su valor, o
  []. AAntes: las lineas de antes de una edicion ([] en el lint o en un form
  nuevo): solo los que ella trae. Lo piden el lint y el juicio de lo escrito: el
  form es valido, y sin esto solo se sabia al pedir la imagen. Nunca lanza. }
function NotaDeLiteralesQuePreviewNiega(const ADesigner: string; const ALineas, AAntes: TArray<string>): TArray<string>;

{ LO COMUN de una peticion de render para el form APath (ya por la puerta de
  lectura): el framework (AFramework, o el del fichero si va vacio), la ruta,
  el Delphi del servidor y form o frame por EL lector de clases si su .pas se
  deja leer. Lo componian a mano preview y el juez (revisor 5 de la noche,
  B3); el resto (salida, estado, estilo...) lo pone cada uno. }
function PeticionDeRender(const APath, AFramework: string): TPeticionRender;

{ EL CONVERSOR del IDE (V71 de la 1.23.1): ABytes, un form binario (AATexto)
  o de texto, en la otra forma - el texto que ensena "Ver como texto" (sus
  bytes en UTF-8, sin BOM) o el binario de disco con su cabecera de recurso -
  por el ayudante de 32 bits (--convert), como el IDE: el servidor es Win64,
  donde Extended es Double, y un flotante convertido aqui perdia sus ultimas
  cifras (to-text escribia 17 decimales y otras cifras, to-binary otros
  bytes; medido con convert.exe el 27-oct-2026). '' si se le pudo preguntar:
  con ASalida, o con AClase, AMensaje y ALinea (la que nombra el parser, 0 si
  ninguna) si el CONTENIDO no se convierte; si no (sin ayudante, el tiempo),
  el fallo. Los bytes van y vuelven por una carpeta de descarga de ESTA
  llamada en el temporal del servidor, que se borra siempre. Nunca lanza. }
function ConversionDelIde(const ABytes: TArray<Byte>; AATexto: Boolean; out ASalida: TArray<Byte>;
  out AClase, AMensaje: string; out ALinea: Integer): string;

implementation

uses
  Lsp.Busqueda,
  System.SysUtils,
  System.Math,      // Max y Min; antes que System.StrUtils, cuyo IfThen es el de texto
  System.IOUtils,
  System.Diagnostics,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON,      // la peticion al juez vivo: un array JSON de argumentos
  System.SyncObjs,  // el vigia de los jueces vivos ociosos
  Winapi.Windows,
  MCPServer.Logger,
  System.RegularExpressions,
  System.Win.Registry,
  System.RTLConsts, // SUnknownProperty: lo que dice TReader de una propiedad que la clase no tiene
  Lsp.Dproj,        // XmlEscape: las rutas del manifiesto de la caja
  Lsp.Guard,
  Lsp.BuildRunner,  // RunCapturedEnContenedor: el lanzador de los programas externos
  Lsp.ProjectUnits, // RaizDeDesigner: a que raiz llega la unidad de un designer
  Lsp.DesignerForma, // UnidadDeDesigner
  Lsp.Texts,
  Lsp.DesignerBin,
  Lsp.Casa,         // ServerDir: la carpeta del exe del servidor
  Lsp.Puertas,      // EscribeTexto: la puerta de escribir, la propuesta del juez
  Lsp.Codificacion, // EncKindOf
  Lsp.Discovery,    // DiscoverRadStudio: el Delphi del servidor
  Lsp.ShaCache,     // Sha256DeBytes: la huella de READ=, la misma que compone el ayudante; HuellaDeFichero,
  // DiskStamp y HuellaParaNombre: el tamano de lo junto y el nombre de la caja de paquetes
  Lsp.Rutas,        // RutaDesde: EL resolutor de una ruta leida de un fichero
  Lsp.NetDrives,    // PrefijoSinBarra y ConBarrasDeWindows: la forma de una ruta del IDE
  Lsp.Listas,
  System.StrUtils,
  Lsp.ProcessLaunch,
  Lsp.Pascal,
  Lsp.Mascara,
  Lsp.PascalDecl,
  Lsp.Lineas,
  Lsp.Capturas,
  Lsp.Args,
  Lsp.MemoriaDeLaLlamada;

const
  {$I ..\Render\FormRenderProtocolo.inc}

  // Lo que espera el servidor, y el vigia del ayudante un poco antes: asi es
  // el ayudante quien contesta por que se paro (RENDER-007). Medido el
  // 7-oct-2026: una form estandar 20 ms, FichaCliente con 112 paquetes del
  // IDE ~1,2 s (9,4 s la primera vez, con la cache de disco fria).
  RENDER_TIEMPO_MS = 75000;
  MARGEN_DEL_VIGIA_MS = 15000;

  // Windows no pudo cargar el exe o sus paquetes de ejecucion (rtl/vcl/fmx
  // del Delphi): no hay ERROR= porque no llego a correr nada suyo
  STATUS_DLL_NOT_FOUND_ = $C0000135;
  STATUS_ENTRYPOINT_NOT_FOUND_ = $C0000139;
  STATUS_INVALID_IMAGE_FORMAT_ = $C000007B;

function FormRenderExe(const AFramework: string; out ANombre: string): string;
begin
  if SameText(AFramework, MARCO_FMX) then
    ANombre := 'DelphiFormRenderFmx.exe'
  else
    ANombre := 'DelphiFormRenderVcl.exe';
  Result := ServerDir(ANombre);
  if not TFile.Exists(Result) then
    Result := '';
end;

function RaizParaElRender(const ARuta: string): string;
begin
  // EL lector de la raiz de un designer (Lsp.ProjectUnits); lo que no sabe,
  // que lo mire el ayudante
  case RaizDeDesigner(ARuta) of
    rdFrame: Result := FR_RAIZ_FRAME;
    rdForm, rdModulo: Result := FR_RAIZ_FORM;
  else
    Result := '';
  end;
end;

function ClaseDelSustituto(const ARaizTipo: string): string;
begin
  // el frame que crea el ayudante es el del marco (Lsp.DesignerMeta), y su
  // form oculta, una TForm
  if SameText(ARaizTipo, FR_RAIZ_FRAME) then
    Result := DesignClassDeFrame(False)
  else
    Result := 'TForm';
end;

function EsFidelidadDeImpresion(const AFidelidad: string): Boolean;
begin
  Result := AFidelidad = FR_FIDELIDAD_PRINT;
end;

function PlazoDeRender(const APeticion: TPeticionRender): Integer;
begin
  Result := APeticion.PlazoMs;
  if Result <= 0 then
    Result := RENDER_TIEMPO_MS;
end;

{ El vigia del ayudante para un plazo: MARGEN_DEL_VIGIA_MS antes que el
  servidor, para que sea el ayudante quien diga por que se paro (RENDER-007,
  RENDER-027); con un plazo corto, la mitad. Salia fijo, 60 s, y un layout
  espera 30: su vigia no hablaba nunca y lo paraba el servidor sin el por que
  (forma 7 del revisor del paisaje de la 1.26) }
function VigiaDelAyudante(APlazoMs: Integer): Integer;
begin
  Result := Max(APlazoMs - MARGEN_DEL_VIGIA_MS, APlazoMs div 2);
end;

function EnUnidadesDelFichero(const ARespuesta: TRespuestaRender; APixeles: Integer): Integer;
begin
  Result := Round(APixeles * UnidadesPorPixel(ARespuesta));
end;

function EscalaDenegada(AEscala: Integer): string;
begin
  Result := '';
  if (AEscala <> 0) and ((AEscala < FR_ESCALA_MIN) or (AEscala > FR_ESCALA_MAX)) then
    Result := MsgFmt(SR_DESIGNER_ESCALA_FUERA_FMT, [AEscala, FR_ESCALA_MIN, FR_ESCALA_MAX]);
end;

function UnidadesPorPixel(const ARespuesta: TRespuestaRender): Double;
begin
  Result := 1;
  if (ARespuesta.EscalaPixeles > 0) and (ARespuesta.EscalaUnidades > 0) then
    Result := ARespuesta.EscalaUnidades / ARespuesta.EscalaPixeles;
end;

function DijoOtraVersion(const ADijo: string; AVersion: Integer; const ASalida: string;
  ACodigo, AUltimoCodigo: Cardinal; AVencido: Boolean): Boolean;
begin
  Result := (ADijo <> IntToStr(AVersion)) and (ASalida.Trim <> '') and not AVencido and
    (ACodigo <= AUltimoCodigo);
end;

{ Si esta lo que se le pidio al ayudante, salvo la escritura (Escribe, que mira lo
  escrito): las cajas solas (layout, sin salida) o la imagen. Con cajas Y salida
  (preview component=, D7 de la 1.29.3) hace falta la imagen. Era la misma
  condicion escrita dos veces en CorreRender, con "las cajas bastan" siempre }
function HayLoQueSePidio(const APeticion: TPeticionRender): Boolean;
begin
  Result := (APeticion.Cajas and (APeticion.Salida = '')) or TFile.Exists(APeticion.Salida);
end;

type
  { Un argumento de una peticion al ayudante: un interruptor o un numero (va tal
    cual) o un VALOR (en la linea de ordenes, entre comillas) }
  TArgDeRender = record
    Texto: string;
    EsValor: Boolean;
  end;

{ LOS argumentos de una peticion al ayudante, en orden, compuestos UNA vez: viajan
  como linea de ordenes (ComponeOrdenDeRender) o, al juez vivo, como array JSON
  (P3 de la 1.32.0). '' o por que no se pueden mandar. }
function ArgumentosDeRender(const APeticion: TPeticionRender; out AArgs: TArray<TArgDeRender>): string;
var
  NoLlega: string;
  Lista: TArray<TArgDeRender>;

  procedure Pon(const ATexto: string; AEsValor: Boolean = False);
  var
    A: TArgDeRender;
  begin
    A.Texto := ATexto;
    A.EsValor := AEsValor;
    Lista := Lista + [A];
  end;

  // LA puerta de todo valor que viaja: el que no llega (ValorDeLaCasaLlega) deja la
  // orden sin componer. La lista de abajo se olvido de --dropped en la 1.27 (A4) y de
  // --classgroup en la 1.32.0 (revisor): un valor nuevo pasa por aqui sin acordarse
  procedure Arg(const AInterruptor, AValor: string);
  begin
    if (NoLlega = '') and not ValorDeLaCasaLlega(AValor) then
      NoLlega := AValor;
    Pon(AInterruptor);
    Pon(AValor, True);
  end;

begin
  Result := '';
  AArgs := nil;
  Lista := nil;
  NoLlega := '';
  if APeticion.ClasesSinLeer then
  begin
    Pon(FR_ARG_UNREADABLE_CLASSES);
    AArgs := Lista;
    Exit;
  end;
  // un valor vacio no se pasa nunca: el lector de Delphi se salta un "" y
  // tomaria el interruptor siguiente como valor. Cada valor que viaja, por EL
  // juez de los nuestros (ValorDeLaCasaLlega); --dropped no estaba (A4 de la 1.27)
  for var V in TArray<string>.Create(APeticion.Path, APeticion.Salida,
    APeticion.Componente, APeticion.Estilo, APeticion.Bds, APeticion.RaizBds, APeticion.SufijoBpl,
    APeticion.FicheroPaquetes, APeticion.Soltado, APeticion.Nuevo) + APeticion.Estados + APeticion.Puestas +
    APeticion.Nuevos + APeticion.Soltados + APeticion.SinSitio do
    if not ValorDeLaCasaLlega(V) then
      Exit(MsgFmt(SR_DESIGNER_VALOR_CON_COMILLAS_FMT, [V, CaracterQueNoLlega(V)])); // y CUAL, como TEST-037 (B7)
  Arg(FR_ARG_PATH, APeticion.Path);
  // el conversor (V71) ni carga ni pinta: los bytes de --path, en --out
  if APeticion.Convierte <> '' then
  begin
    Pon(FR_ARG_CONVERT);
    Pon((if APeticion.Convierte = FR_CONVIERTE_TEXTO then FR_CONVIERTE_TEXTO else FR_CONVIERTE_BINARIO));
    Arg(FR_ARG_OUT, APeticion.Salida);
  end
  // el juez no pinta: sin --out (3.11)
  else if APeticion.Escribe then
  begin
    Pon(FR_ARG_WRITEBACK);
    Pon(FR_ARG_SI);
  end
  else if APeticion.Cajas and (APeticion.Salida = '') then
  begin
    Pon(FR_ARG_BOXES);
    Pon(FR_ARG_NONVISUAL);
    Pon(FR_ARG_NO);
  end
  else
  begin
    // ...y con una salida, las cajas del MISMO render si se piden (preview component=,
    // D7 de la 1.29.3: el ayudante desde el protocolo 16)
    if APeticion.Cajas then
      Pon(FR_ARG_BOXES);
    Arg(FR_ARG_OUT, APeticion.Salida);
    Pon(FR_ARG_NONVISUAL);
    Pon((if APeticion.NoVisuales then FR_ARG_SI else FR_ARG_NO));
  end;
  // el vigia y la fase de los paquetes, del plazo de ESTA peticion
  var Vigia := VigiaDelAyudante(PlazoDeRender(APeticion));
  Pon(FR_ARG_TIMEOUT);
  Pon(IntToStr(Vigia));
  if APeticion.Convierte = '' then
  begin
    Pon(FR_ARG_PACKAGES_TIMEOUT);
    Pon(IntToStr(Min(EsperaDelCliente(ESPERA_DEL_CLIENTE_MS), Vigia)));
  end;
  if APeticion.Bds <> '' then
    Arg(FR_ARG_BDS, APeticion.Bds);
  if APeticion.RaizBds <> '' then
    Arg(FR_ARG_BDSROOT, APeticion.RaizBds);
  if APeticion.SufijoBpl <> '' then
    Arg(FR_ARG_BPLSUFFIX, APeticion.SufijoBpl);
  if APeticion.FicheroPaquetes <> '' then
    Arg(FR_ARG_KNOWNFILE, APeticion.FicheroPaquetes);
  for var E in APeticion.Estados do
    if E <> '' then
      Arg(FR_ARG_STATE, E);
  if APeticion.Componente <> '' then
  begin
    Arg(FR_ARG_COMPONENT, APeticion.Componente);
    if APeticion.Escribe then
      for var Otro in APeticion.OtrosComponentes do
        Arg(FR_ARG_COMPONENT, Otro);
  end;
  if APeticion.Escribe and (APeticion.Soltado <> '') then
  begin
    Arg(FR_ARG_DROPPED, APeticion.Soltado);
    if Length(APeticion.PropsDelTexto) > 0 then
      Arg(FR_ARG_TEXT_PROPS, string.Join(FR_LISTA_SEP, APeticion.PropsDelTexto));
  end;
  if APeticion.Escribe and (APeticion.Nuevo <> '') then
    Arg(FR_ARG_NEW, APeticion.Nuevo);
  if APeticion.Escribe then
  begin
    for var N in APeticion.Nuevos do
      Arg(FR_ARG_NEW, N);
    for var N in APeticion.Soltados do
      Arg(FR_ARG_DROPPED, N);
    for var N in APeticion.SinSitio do
      if N <> '' then
        Arg(FR_ARG_UNPLACED, N);
  end;
  if APeticion.Escribe and (APeticion.Quitado <> '') then
    Arg(FR_ARG_REMOVED, APeticion.Quitado);
  // el orden del escritor de cada componente (el aplanado, P5 de la 1.32.0)
  if APeticion.Escribe and APeticion.Ordenes then
    Pon(FR_ARG_ORDERS);
  if APeticion.Escribe and APeticion.PreguntaEditores and (APeticion.Componente <> '') then
  begin
    Pon(FR_ARG_ASK_EDITORS);
    Pon(FR_ARG_SI);
    if APeticion.GrupoDeClases <> '' then
      Arg(FR_ARG_CLASS_GROUP, APeticion.GrupoDeClases);
  end;
  if APeticion.Escribe then
    for var P in APeticion.Puestas do
      if P <> '' then
        Arg(FR_ARG_SET, P);
  if (APeticion.Raiz = FR_RAIZ_FORM) or (APeticion.Raiz = FR_RAIZ_FRAME) then
  begin
    Pon(FR_ARG_ROOT);
    Pon(APeticion.Raiz);
  end;
  if APeticion.Escala > 0 then
  begin
    Pon(FR_ARG_SCALE);
    Pon(IntToStr(APeticion.Escala));
  end;
  if APeticion.Estilo <> '' then
    Arg(FR_ARG_STYLE, APeticion.Estilo);
  // (la puerta de Arg, con la orden ya entera: lo que no llega no se manda)
  if NoLlega <> '' then
    Exit(MsgFmt(SR_DESIGNER_VALOR_CON_COMILLAS_FMT, [NoLlega, CaracterQueNoLlega(NoLlega)]));
  AArgs := Lista;
end;

function ComponeOrdenDeRender(const AExe: string; const APeticion: TPeticionRender;
  out AOrden: string): string;
var
  Args: TArray<TArgDeRender>;
begin
  AOrden := '';
  Result := ArgumentosDeRender(APeticion, Args);
  if Result <> '' then
    Exit;
  // los interruptores tal cual, los valores entre comillas: la linea de siempre
  AOrden := ComillasSinEscape(AExe);
  for var A in Args do
    AOrden := AOrden + ' ' + (if A.EsValor then ComillasSinEscape(A.Texto) else A.Texto);
end;

function PartesDeLectura(const AValor: string): TIgnorada;
var
  P1, P2, P3: Integer;
begin
  Result := Default(TIgnorada);
  Result.Texto := AValor;
  // las tres partes no llevan el separador (el ayudante no parte si lo
  // llevaran) y el texto si puede: Split con tope tira lo que sobra
  P1 := AValor.IndexOf(FR_PARTES_SEP);
  if P1 < 0 then
    Exit;
  P2 := AValor.IndexOf(FR_PARTES_SEP, P1 + 1);
  if P2 < 0 then
    Exit;
  P3 := AValor.IndexOf(FR_PARTES_SEP, P2 + 1);
  if P3 < 0 then
    Exit;
  Result.Componente := AValor.Substring(0, P1);
  Result.Propiedad := AValor.Substring(P1 + 1, P2 - P1 - 1);
  Result.Motivo := AValor.Substring(P2 + 1, P3 - P2 - 1);
  Result.Texto := AValor.Substring(P3 + 1);
end;

{ EL lector de un valor <cabeza>|<fichero>|<mensaje en partes> (IGNORED=,
  NOTLOADED=), la inversa de EnCabezaYPartes (FormRender.Comun): la cabeza en
  ACabeza, el fichero en Fichero y el mensaje en sus partes. Sin separador no hay
  cabeza y todo es el texto: lo que no se sabe partir no se pierde. V106 de la
  1.23.1: eran dos lectores, y el de NOTLOADED= no leia nada sin cabeza o sin
  separador. Ni la cabeza ni una ruta llevan el separador. }
function DeCabezaYPartes(const AValor: string; out ACabeza: string): TIgnorada;
var
  P, Q: Integer;
begin
  ACabeza := '';
  P := AValor.IndexOf(FR_PARTES_SEP);
  if P < 0 then
    Exit(PartesDeLectura(AValor));
  ACabeza := AValor.Substring(0, P);
  Q := AValor.IndexOf(FR_PARTES_SEP, P + 1);
  if Q < 0 then
    Exit(PartesDeLectura(AValor.Substring(P + 1)));
  Result := PartesDeLectura(AValor.Substring(Q + 1));
  Result.Fichero := AValor.Substring(P + 1, Q - P - 1);
end;

{ <x>,<y>,<ancho>,<alto>, la inversa de FormRender.Comun.MedidasEnTexto }
function LeeCuatroEnteros(const ATexto: string; out AX, AY, AAncho, AAlto: Integer): Boolean;
var
  Trozos: TArray<string>;
begin
  Trozos := ATexto.Split([FR_LISTA_SEP]);
  Result := Length(Trozos) = 4;
  if Result then
  begin
    AX := StrToIntDef(Trozos[0], 0);
    AY := StrToIntDef(Trozos[1], 0);
    AAncho := StrToIntDef(Trozos[2], 0);
    AAlto := StrToIntDef(Trozos[3], 0);
  end;
end;

function EsEstiloNinguno(const AEstilo: string): Boolean;
begin
  Result := SameText(AEstilo.Trim, FR_ESTILO_NINGUNO);
end;

function LeeRespuestaDeRender(const ASalida: string): TRespuestaRender;
var
  L, V: string;
  Trozos: TArray<string>;
  P: Integer;

  function Es(const AClave: string): Boolean;
  begin
    Result := L.StartsWith(AClave);
    if Result then
      V := L.Substring(Length(AClave));
  end;

  // <Nombre>=<prop>,<prop>,... (ORDER=, UNSTORED=, BYCODE=; ALIGNED=, con un valor): el
  // nombre no lleva '='. La inversa de FormRender.Comun.ListaDelComponente
  function ListaDelComponente: TArray<string>;
  begin
    Result := [];
    P := V.IndexOf(FR_NOMBRE_SEP);
    if P > 0 then
      Result := V.Substring(P + 1).Split([FR_LISTA_SEP], TStringSplitOptions.ExcludeEmpty);
  end;

  // ...y el componente de delante (la ruta de ORDER= con --orders)
  function NombreDelComponente: string;
  begin
    Result := '';
    P := V.IndexOf(FR_NOMBRE_SEP);
    if P > 0 then
      Result := V.Substring(0, P);
  end;

  // ...las dos: la lista con su componente (ORDER=, UNSTORED=, BYCODE= de cada uno)
  function DeUnComponente: TOrdenDelEscritor;
  begin
    Result.Componente := NombreDelComponente;
    Result.Props := ListaDelComponente;
  end;

begin
  Result := Default(TRespuestaRender);
  Result.Sesion := -1;
  Result.EscalaPixeles := 1;
  Result.EscalaUnidades := 1;
  for var Linea in LineasDelTexto(ASalida) do
  begin
    L := Linea;
    if (L = '') or L.StartsWith('#') then
      Continue;
    if Es(FR_PROTOCOL) then
      Result.Protocolo := V
    else if Es(FR_CAPTURE) then
      Result.Captura := V
    else if Es(FR_SIZE) then
    begin
      Trozos := V.Split([FR_TAMANO_SEP]);
      if Length(Trozos) = 2 then
      begin
        Result.Ancho := StrToIntDef(Trozos[0], 0);
        Result.Alto := StrToIntDef(Trozos[1], 0);
      end;
    end
    else if Es(FR_DPI) then
      Result.Dpi := StrToIntDef(V, 0)
    else if Es(FR_SESSION) then
      Result.Sesion := StrToIntDef(V, -1)
    else if Es(FR_ROOT) then
    begin
      Trozos := V.Split([FR_RAIZ_SEP]);
      if Length(Trozos) = 3 then
      begin
        Result.RaizNombre := Trozos[0];
        Result.RaizClase := Trozos[1];
        Result.RaizTipo := Trozos[2];
      end;
    end
    else if Es(FR_FIDELITY) then
      Result.Fidelidad := V
    else if Es(FR_PACKAGES) then
    begin
      Result.Paquetes := V;
      Result.DijoPaquetes := True;
      // <cargados>/<conocidos>, la inversa de FormRender.Comun.RespondeLoCargado: el
      // juez vivo lo leia a mano de la salida (C1 del revisor de la 1.32.0)
      Result.PaquetesCargados := StrToIntDef(Copy(V, 1, Pos(FR_RAZON_SEP, V + FR_RAZON_SEP) - 1), 0);
    end
    else if Es(FR_PACKAGE_FAILED) then
      Result.PaquetesFallidos := Result.PaquetesFallidos + [V]
    else if Es(FR_RECYCLE) then
      Result.Reciclar := True
    else if Es(FR_ALIGNED) then
    begin
      // <ruta>=<Align>, compuesto por FormRender.Comun.ListaDelComponente: se lee con su
      // inversa (se partia a mano aqui; revisor del diff de la 1.32.0)
      var Al := Default(TAlineadoCargado);
      Al.Componente := NombreDelComponente;
      var Valores := ListaDelComponente;
      if Length(Valores) > 0 then
        Al.Align := Valores[0];
      if Length(Valores) > 1 then
      begin
        Al.DeVentana := SameText(Valores[1], FR_ALIGNED_VENTANA);
        Al.DijoVentana := Al.DeVentana or SameText(Valores[1], FR_ALIGNED_GRAFICO);
      end;
      Result.Alineados := Result.Alineados + [Al];
    end
    else if Es(FR_PHASE) then
      Result.Fase := V
    else if Es(FR_COMPONENTS) then
      Result.Componentes := StrToIntDef(V, 0)
    else if Es(FR_SUBSTITUTED) then
      Result.Sustituidas := V.Split([FR_LISTA_SEP], TStringSplitOptions.ExcludeEmpty)
    else if Es(FR_IGNORED) then
    begin
      // <de quien>|<mensaje en partes> (FR_ORIGEN_LECTOR = del lector)
      var Cabeza: string;
      var Ig := DeCabezaYPartes(V, Cabeza);
      if Cabeza <> FR_ORIGEN_LECTOR then
        Ig.Origen := Cabeza;
      Result.Ignoradas := Result.Ignoradas + [Ig];
    end
    else if Es(FR_NONVISUALS) then
      for var Item in V.Split([FR_NOVISUALES_SEP], TStringSplitOptions.ExcludeEmpty) do
      begin
        var NV: TNoVisual;
        P := Item.LastIndexOf(FR_NOVISUAL_CLASE_SEP);
        NV.Nombre := Item;
        NV.Clase := '';
        if P >= 0 then
        begin
          NV.Nombre := Item.Substring(0, P);
          NV.Clase := Item.Substring(P + 1);
        end;
        Result.NoVisuales := Result.NoVisuales + [NV];
      end
    else if Es(FR_NONVISUAL) then
      Result.NoVisualesDibujados := StrToIntDef(V, 0)
    else if Es(FR_RECT) then
    begin
      // <Nombre>=<izq>,<arriba>,<ancho>,<alto>: el nombre no lleva '='
      P := V.LastIndexOf(FR_NOMBRE_SEP);
      Result.HayRect := (P > 0) and LeeCuatroEnteros(V.Substring(P + 1), Result.RectX, Result.RectY,
        Result.RectW, Result.RectH);
    end
    else if Es(FR_STYLE) then
      Result.Estilo := V
    else if Es(FR_SCALE) then
    begin
      // <pixeles>/<unidades>, la inversa de FormRender.Comun.RespondeEscala; lo que no
      // sean dos enteros positivos se queda en 1/1
      Trozos := V.Split([FR_RAZON_SEP]);
      if (Length(Trozos) = 2) and (StrToIntDef(Trozos[0], 0) > 0) and (StrToIntDef(Trozos[1], 0) > 0) then
      begin
        Result.EscalaPixeles := StrToInt(Trozos[0]);
        Result.EscalaUnidades := StrToInt(Trozos[1]);
      end;
    end
    else if Es(FR_WARNING) then
      Result.Avisos := Result.Avisos + [V]
    else if Es(FR_MS) then
    begin
      Trozos := V.Split([FR_LISTA_SEP]);
      if Length(Trozos) = 2 then
      begin
        Result.MsCarga := StrToIntDef(Trozos[0], 0);
        Result.MsPintado := StrToIntDef(Trozos[1], 0);
      end;
    end
    else if Es(FR_WRITTEN) then
      Result.Escrito := Result.Escrito + [V]
    else if Es(FR_UNREADABLE_CLASS) then
      Result.ClasesSinLeer := Result.ClasesSinLeer + [V]
    else if Es(FR_BOX) then
    begin
      // <ruta>|<clase>|<padre>|<x>,<y>,<ancho>,<alto>|<visible>|<contenido>|<fichero>|<ruta en
      // el fichero>|<pintada>: ni un nombre ni una ruta llevan '|'
      Trozos := V.Split([FR_CAMPOS_SEP]);
      if Length(Trozos) = FR_BOX_CAMPOS then
      begin
        // a cero: lo que un campo vacio no dice (el contenido, lo pintado en la VCL) no queda al azar
        var Caja := Default(TCajaDeRender);
        if LeeCuatroEnteros(Trozos[3], Caja.X, Caja.Y, Caja.W, Caja.H) then
        begin
          Caja.Ruta := Trozos[0];
          Caja.Clase := Trozos[1];
          Caja.Padre := Trozos[2];
          Caja.Visible := Trozos[4] = '1';
          Caja.EnContenido := LeeCuatroEnteros(Trozos[5], Caja.CX, Caja.CY, Caja.CW, Caja.CH);
          Caja.Fichero := Trozos[6];
          Caja.EnFichero := Trozos[7];
          Caja.ConPintada := LeeCuatroEnteros(Trozos[8], Caja.PinX, Caja.PinY, Caja.PinW, Caja.PinH);
          Result.Cajas := Result.Cajas + [Caja];
        end;
      end;
    end
    else if Es(FR_ORDER) then
    begin
      Result.Orden := ListaDelComponente;
      // ...y con --orders, el de cada uno, por su ruta (P5 de la 1.32.0)
      Result.Ordenes := Result.Ordenes + [DeUnComponente];
    end
    else if Es(FR_BYCODE) then
    begin
      Result.PorCodigo := ListaDelComponente;
      Result.PorCodigoDe := Result.PorCodigoDe + [DeUnComponente];
    end
    else if Es(FR_UNSTORED) then
    begin
      Result.NuncaGuardadas := ListaDelComponente;
      Result.NuncaGuardadasDe := Result.NuncaGuardadasDe + [DeUnComponente];
    end
    else if Es(FR_REQUIRES) then
    begin
      Result.UnidadesQuePide := ListaDelComponente;
      Result.UnidadesQuePideDe := Result.UnidadesQuePideDe + [DeUnComponente];
    end
    else if Es(FR_NOT_ASKED) then
    begin
      // <editor>:<clase para la que se registro>: el editor (FR_EDITOR_CLASE_SEP; se
      // partia a mano en Lsp.DesignerEdit, revisor de la 1.32.0)
      Result.EditoresSinPreguntar := [];
      for var E in ListaDelComponente do
        Result.EditoresSinPreguntar := Result.EditoresSinPreguntar + [PrimerTrozo(E, [FR_EDITOR_CLASE_SEP])];
      var De := DeUnComponente;
      De.Props := Result.EditoresSinPreguntar;
      Result.EditoresSinPreguntarDe := Result.EditoresSinPreguntarDe + [De];
    end
    else if Es(FR_PARENT_OF) then
    begin
      var Padre := ListaDelComponente;
      Result.ViveDentro := True;
      Result.SuPadre := (if Length(Padre) > 0 then Padre[0] else '');
      Result.PadresDe := Result.PadresDe + [DeUnComponente];
    end
    else if Es(FR_UNAPPLIED) then
      Result.NoAplicados := Result.NoAplicados + [V]
    else if Es(FR_NOT_SET) then
      Result.NoPuestas := Result.NoPuestas + [V]
    else if Es(FR_UNDONE) then
      Result.Deshechas := Result.Deshechas + [V]
    else if Es(FR_PLACED) then
      Result.Colocadas := Result.Colocadas + [V]
    else if Es(FR_COVERED_BY) then
      Result.TapadoPor := V.Split([FR_LISTA_SEP])
    else if Es(FR_NOT_SHOWN) then
    begin
      Result.NoSePinta := PrimerTrozo(V, [FR_ESTADO_SEP]);
      Result.ComoSePinta := V.Substring(Length(Result.NoSePinta) + Length(FR_ESTADO_SEP));
    end
    else if Es(FR_PARTIAL) then
      Result.SinLeer := Result.SinLeer + [V]
    else if Es(FR_READ) then
    begin
      // <sha256>|<ruta>: la huella es hexadecimal, y una ruta no lleva '|'
      P := V.IndexOf(FR_CAMPOS_SEP);
      if P > 0 then
      begin
        var Leido: TLeidoPorElJuez;
        Leido.Huella := V.Substring(0, P);
        Leido.Ruta := V.Substring(P + 1);
        Result.Leidos := Result.Leidos + [Leido];
      end;
    end
    else if Es(FR_ERROR) then
      Result.Error := V
    else if Es(FR_NOT_LOADED) then
    begin
      // <clase>|<su mensaje en partes>
      Result.NoCarga := True;
      Result.Parada := DeCabezaYPartes(V, Result.ClaseDeLaParada);
    end
    else if Es(FR_LINE) then
      Result.LineaDeLaParada := StrToIntDef(V, 0);
  end;
  // el escritor contesto (WRITTEN=): los controles que no dijo en ALIGNED= no se alinean
  Result.DijoAlineados := Length(Result.Escrito) > 0;
end;

{ TFicherosDelForm }

constructor TFicherosDelForm.Create(ADoc: TStyleDoc; const AForm: string);
begin
  inherited Create;
  FDoc := ADoc;
  FForm := AForm;
end;

destructor TFicherosDelForm.Destroy;
begin
  for var D in FDocs do
    D.Free;
  inherited;
end;

function TFicherosDelForm.Doc(const AFichero: string; out AOtro: string): TStyleDoc;
begin
  AOtro := '';
  if LeidoEnElForm(AFichero, FForm) then
    Exit(FDoc);
  AOtro := AFichero;
  // por EL elector de una ruta en una lista (Lsp.Rutas; A10 de la 1.35)
  var Ya := IndiceDeRuta(AFichero, FRutas);
  if Ya >= 0 then
    Exit(FDocs[Ya]);
  // uno por fichero, tambien el que no se lee (fuera de lo que se lee, o
  // ilegible: sin linea): no se vuelve a intentar
  Result := TStyleDoc.LeeONil(AFichero);
  FRutas := FRutas + [AFichero];
  FDocs := FDocs + [Result];
end;

function LeidoEnElForm(const AFichero, AForm: string): Boolean;
begin
  Result := (AFichero = '') or (AForm = '') or SameFileName(AFichero, AForm);
end;

function LineaDeLoLeido(AFicheros: TFicherosDelForm; const AI: TIgnorada; out ADoc: TStyleDoc;
  out AFichero: string): Integer;
var
  Ini, Fin: Integer;
begin
  Result := 0;
  ADoc := AFicheros.Doc(AI.Fichero, AFichero);
  if (ADoc = nil) or (AI.Componente = '') then
    Exit;
  // el lector nombra a secas, tambien a uno de dentro de un frame en linea
  var Obj := ADoc.ObjetoDeNombre(AI.Componente, True);
  if (Obj <> nil) and ADoc.PropLines(Obj, AI.Propiedad, Ini, Fin) then
    Result := Ini + 1;
end;

{ Lo que dijo el lector en AI es de la raiz ARaizNombre: su nombre como
  identificador (MismoIdentificador, la regla de B-C4 de la 1.29; aqui y en el
  lint era SameText, que solo pliega A-Z). EL de IgnoradaDelUsuario y de
  ClaseDeIgnorada. }
function EsDeLaRaiz(const ARaizNombre: string; const AI: TIgnorada): Boolean;
begin
  Result := (ARaizNombre <> '') and MismoIdentificador(AI.Componente, ARaizNombre);
end;

function IgnoradaDelUsuario(const ARaizNombre: string; const AI: TIgnorada;
  const APublicadas: TArray<TPropiedadDelUsuario>; out ASuya: TPropiedadDelUsuario): Boolean;
begin
  ASuya := Default(TPropiedadDelUsuario);
  Result := EsDeLaRaiz(ARaizNombre, AI) and
    PropiedadDelUsuarioLlamada(APublicadas, AI.Propiedad, ASuya);
end;

function EsFrameCiclico(const AI: TIgnorada): Boolean;
begin
  Result := AI.Origen = FR_ORIGEN_FRAME_CICLICO;
end;

function DelCodigoDeUnComponente(const AI: TIgnorada): Boolean;
begin
  Result := (AI.Origen <> '') and not EsFrameCiclico(AI);
end;

function EsDeAlSoltarlo(const AI: TIgnorada): Boolean;
begin
  Result := (AI.Fichero = '') and DelCodigoDeUnComponente(AI);
end;

function DeClaseSustituida(AFicheros: TFicherosDelForm; const AI: TIgnorada;
  const ASustituidas: TArray<string>): Boolean;
var
  Otro: string;
begin
  Result := False;
  if (AFicheros = nil) or (AI.Componente = '') then
    Exit;
  var D := AFicheros.Doc(AI.Fichero, Otro);
  if D = nil then
    Exit;
  var Obj := D.ObjetoDeNombre(AI.Componente, True);
  if Obj <> nil then
    for var S in ASustituidas do
      if MismoIdentificador(S, Obj.ClassName_) then
        Exit(True);
end;

function TextoDeIgnorada(const AI: TIgnorada): string;
begin
  Result := AI.Texto;
  if AI.Origen <> '' then
    Result := AI.Origen + ': ' + AI.Texto;
end;

function PartesDeClaseNoInstalada(ADoc: TStyleDoc; const AI: TIgnorada; AFmx: Boolean;
  out AProp, AClase: string): Boolean;
var
  Falta: TFaltaTabla;
  Id, Nombre: string;
  Nivel: Integer;
begin
  Result := False;
  AProp := '';
  AClase := '';
  if (ADoc = nil) or (AI.Componente = '') or (AI.Propiedad = '') then
    Exit;
  var Obj := ADoc.ObjetoDeNombre(AI.Componente, True);
  if Obj = nil then
    Exit;
  var M := MetaTable(AFmx, Falta, 0);
  if M = nil then
    Exit;
  // las propiedades del nivel propio del objeto (ni las de sus hijos ni las
  // de un item de coleccion) que acaban en ClassName, por EL lector de lineas.
  // '...ClassName' es gramatica NUESTRA, declarada (test_paisaje) y sin juez:
  // lo decide el setter de cada clase con GetClass. Y solo cuenta lo saltado
  // que cuelga de esas partes (ItemAppearance -> ItemAppearanceObjects...):
  // una errata en otra propiedad del mismo componente sigue siendo aviso
  // (revisor de la 1.20.2)
  var Lineas := LineasDeForm(ADoc.Lines);
  Nivel := 0;
  for var I := Obj.StartLine to Obj.EndLine - 2 do // 0-based: de debajo del object a encima del end
  begin
    if I > High(Lineas) then
      Break;
    case Lineas[I].Clase of
      clfObjeto: Inc(Nivel);
      clfFin: Dec(Nivel);
      clfPropiedad:
        if (Nivel = 0) and (Lineas[I].Coleccion = 0) and Lineas[I].Prop.EndsWith('ClassName', True) and
           AI.Propiedad.StartsWith(Lineas[I].Prop.Substring(0, Lineas[I].Prop.Length - Length('ClassName')), True) and
           LeeLiteralDeForm(Lineas[I].Valor, Nombre) and (Nombre <> '') and not M.ClaseDeNombre(Nombre, Id) then
        begin
          AProp := Lineas[I].Prop;
          AClase := Nombre;
          Exit(True);
        end;
    end;
  end;
end;

{ El paquete INSTALADO va por detras de su fuente: el lector (que carga los
  paquetes del IDE) se salto AI.Propiedad de un componente cuya clase, en la
  tabla - leida del FUENTE de la libreria -, la publica entera (LlegaALaHoja,
  EL juez de la tabla). El IDE no abre el form hasta que ese paquete se
  reinstale, pero un programa compilado con ese fuente la tiene: EDIT-127
  decia que la app moria (VM, 28-nov-2026: 54 lineas de DataField de un
  TDFSDBEdit, y la app abria el form en Linux64). AClase, la del componente.
  Lo que lanzo el codigo de un componente (Origen) ya es ciDelCodigo. Y solo
  si el lector dijo que la clase NO TIENE la propiedad: un valor que no carga
  (Width = abc, Color = Rojo) es de una propiedad que existe, y es del form.
  Lo dice EL juez, el texto de la RTL (SUnknownProperty, el de TReader con el
  trozo de la ruta que no encontro: la misma RTL que la del ayudante). }
function DeUnPaqueteAtrasado(ADoc: TStyleDoc; const AI: TIgnorada; AFmx: Boolean;
  out AClase: string): Boolean;
var
  Falta: TFaltaTabla;
  Id: string;
begin
  Result := False;
  AClase := '';
  if (ADoc = nil) or (AI.Componente = '') or (AI.Propiedad = '') then
    Exit;
  var Obj := ADoc.ObjetoDeNombre(AI.Componente, True);
  if Obj = nil then
    Exit;
  var NoLaTiene := False;
  for var Trozo in AI.Propiedad.Split(['.']) do
    if (Trozo <> '') and SameText(AI.Motivo.Trim, Format(SUnknownProperty, [Trozo])) then
      NoLaTiene := True;
  if not NoLaTiene then
    Exit;
  var M := MetaTable(AFmx, Falta, 0);
  if (M = nil) or not M.ClaseDeNombre(Obj.ClassName_, Id) then
    Exit;
  Result := LlegaALaHoja(M, Id, AI.Propiedad);
  if Result then
    AClase := Obj.ClassName_;
end;

function ClaseDeIgnorada(const AJ: TJuicioDeIgnoradas; const AI: TIgnorada;
  out ASuya: TPropiedadDelUsuario; out APropCn, AClaseCn: string): TClaseDeIgnorada;
var
  Otro: string;
  Doc: TStyleDoc;
begin
  APropCn := '';
  AClaseCn := '';
  // el preview decia las del usuario antes que las sustituidas, y el lint las
  // saltaba juntas: este orden es el de los dos
  if IgnoradaDelUsuario(AJ.RaizNombre, AI, AJ.Raiz.Propias, ASuya) then
    Exit(ciDelUsuario);
  if DeClaseSustituida(AJ.Ficheros, AI, AJ.Sustituidas) then
    Exit(ciSustituida);
  if EsDeLaRaiz(AJ.RaizNombre, AI) and DeLaRaizQueElLectorNoVe(AJ.Raiz, AJ.Sustituto, AI.Propiedad) then
    Exit(ciRaizNoVista);
  if DelCodigoDeUnComponente(AI) then
    Exit(ciDelCodigo);
  // en el documento en el que esta escrito lo saltado (el form, un frame, un ancestro)
  Doc := nil;
  if AJ.Ficheros <> nil then
    Doc := AJ.Ficheros.Doc(AI.Fichero, Otro);
  if PartesDeClaseNoInstalada(Doc, AI, AJ.EsFmx, APropCn, AClaseCn) then
    Exit(ciDelProyecto);
  if EsFrameCiclico(AI) then
    Exit(ciFrameCiclico);
  if DeUnPaqueteAtrasado(Doc, AI, AJ.EsFmx, AClaseCn) then
    Exit(ciPaqueteAtrasado);
  Result := ciDelForm;
end;

function ResumenDeIgnoradas(const AJ: TJuicioDeIgnoradas;
  const AIgnoradas: TArray<TIgnorada>): TResumenDeIgnoradas;
var
  Suya: TPropiedadDelUsuario;
  PropCn, ClaseCn: string;
begin
  Result := Default(TResumenDeIgnoradas);
  for var I in AIgnoradas do
    case ClaseDeIgnorada(AJ, I, Suya, PropCn, ClaseCn) of
      ciDelUsuario:
        Result.Suyas := Result.Suyas + [I.Propiedad + ' (' + Suya.Clase + ', ' +
          TPath.GetFileName(Suya.Fichero) + ')'];
      // la nota de una clase de terceros (DSGN-039): nada que resumir
      ciSustituida:
        ;
      ciRaizNoVista:
        Result.NoVistas := Result.NoVistas + [I.Propiedad];
      ciDelCodigo:
        Result.DelCodigo := Result.DelCodigo + [TextoDeIgnorada(I)];
      ciDelProyecto:
      begin
        // el componente, como identificador (B-C4)
        var K := -1;
        for var J := 0 to High(Result.Proyecto) do
          if MismoIdentificador(Result.Proyecto[J].Componente, I.Componente) then
            K := J;
        if K < 0 then
        begin
          var Nueva: TPartesDelProyecto;
          Nueva.Componente := I.Componente;
          Nueva.Prop := PropCn;
          Nueva.Clase := ClaseCn;
          Nueva.Saltado := I.Propiedad;
          Result.Proyecto := Result.Proyecto + [Nueva];
        end
        else
          Result.Proyecto[K].Saltado := Result.Proyecto[K].Saltado + ', ' + I.Propiedad;
      end;
      ciPaqueteAtrasado:
      begin
        Result.ConLinea := Result.ConLinea + [I];
        Inc(Result.NAtrasadas);
        // la clase, como identificador (B-C4), una vez
        if not IdentificadorEnLista(ClaseCn, Result.Atrasadas) then
          Result.Atrasadas := Result.Atrasadas + [ClaseCn];
      end;
      ciDelForm:
      begin
        Result.ConLinea := Result.ConLinea + [I];
        Inc(Result.DelForm);
      end;
      // un frame que se contiene a si mismo: del fichero, con su linea en el lint;
      // el preview no lo cuenta, RENDER-026 ya dice su fichero y que hacer
      ciFrameCiclico:
        Result.ConLinea := Result.ConLinea + [I];
    end;
end;

function MotivosNoConfirmados(const AR: TResumenDeIgnoradas): TArray<string>;
begin
  Result := [];
  if Length(AR.DelCodigo) > 0 then
    Result := Result + [MsgFmt(SF_DSGN_LECTOR_DEL_CODIGO_FMT, [string.Join(' | ', AR.DelCodigo)])];
  for var Pr in AR.Proyecto do
    Result := Result + [MsgFmt(SF_DSGN_LECTOR_CLASE_DEL_PROYECTO_FMT,
      [Pr.Componente, Pr.Prop, Pr.Clase, Pr.Saltado])];
end;

function LoQueNoCargo(const R: TRespuestaRender; ADoc: TStyleDoc; const AForm: string;
  out ANoConfirmado: string): TArray<string>;
var
  Vistos: TArray<string>;
  Lineas: TArray<string>;
  RaizNombre, RaizClase, Sustituto: string;
  Raiz: TRaizParaElLector;
  Ficheros: TFicherosDelForm;

  procedure Pon(const AI: TIgnorada);
  var
    D: TStyleDoc;
    Otro: string;
  begin
    for var V in Vistos do
      if V = AI.Texto then
        Exit;
    Vistos := Vistos + [AI.Texto];
    // en el fichero que leia: el de un frame o un ancestro se nombra
    var N := LineaDeLoLeido(Ficheros, AI, D, Otro);
    if (N > 0) and (Otro <> '') then
      Lineas := Lineas + [MsgFmt(SF_DSGN_LINEA_AVISO_EN_FMT, [Otro, N, ExtractoDeLinea(D.Lines, N), AI.Texto])]
    else if N > 0 then
      Lineas := Lineas + [MsgFmt(SF_DSGN_LINEA_AVISO_FMT, [N, ExtractoDeLinea(D.Lines, N), AI.Texto])]
    else if Otro <> '' then
      Lineas := Lineas + [MsgFmt(SF_DSGN_LECTOR_EN_FICHERO_FMT, [Otro, AI.Texto])]
    else
      Lineas := Lineas + [MsgFmt(SF_DSGN_LECTOR_SIN_LINEA_FMT, [AI.Texto])];
  end;

begin
  // los documentos de lo leido, el form y los ficheros que nombra el lector (el
  // cuerpo, sin reindentar)
  Ficheros := TFicherosDelForm.Create(ADoc, AForm);
  try
  Vistos := [];
  Lineas := [];
  // la raiz: la que dijo el ayudante, o (si fallo antes de decirla) la del
  // fichero; lo que publica su cadena del usuario no lo conoce el lector
  RaizNombre := R.RaizNombre;
  RaizClase := R.RaizClase;
  if (RaizNombre = '') and (ADoc <> nil) and (ADoc.Root <> nil) then
  begin
    RaizNombre := ADoc.Root.ObjName;
    RaizClase := ADoc.Root.ClassName_;
  end;
  Raiz := Default(TRaizParaElLector);
  if (AForm <> '') and (RaizClase <> '') then
    Raiz := RaizParaElLector(AForm, RaizClase, EsDesignerFmx(AForm));
  // la clase en la que el lector lee la raiz
  Sustituto := ClaseDelSustituto(R.RaizTipo);
  // EL juicio de lo saltado, el del preview (ClaseDeIgnorada, DH5 de la 1.29)
  var Juicio := Default(TJuicioDeIgnoradas);
  Juicio.Ficheros := Ficheros;
  Juicio.RaizNombre := RaizNombre;
  Juicio.Raiz := Raiz;
  Juicio.Sustituto := Sustituto;
  Juicio.Sustituidas := R.Sustituidas;
  Juicio.EsFmx := EsDesignerFmx(AForm);
  // EL resumen, el del preview (S2 de la revision del preview: cada uno lo
  // agrupaba a mano). Lo que es del fichero, con su linea y en el orden del
  // lector: el del form, un frame ciclico y lo de un paquete atrasado, que el
  // IDE no abre (detras, por que y que un programa compilado con ese fuente si
  // lo carga: DSGN-206). Lo del usuario y lo sustituido no es un aviso
  var Res := ResumenDeIgnoradas(Juicio, R.Ignoradas);
  for var I in Res.ConLinea do
    Pon(I);
  // lo que no se sabe (DSGN-154): de la raiz, y de su clase y no de la form en
  // la que la lee el lector (un TQuickRep, un TForm3D, un modulo de datos FMX),
  // una excepcion del codigo de un componente y las partes de una clase del proyecto
  ANoConfirmado := '';
  if Length(Res.NoVistas) > 0 then
    ANoConfirmado := MsgFmt(SF_DSGN_LECTOR_RAIZ_NO_VISTA_FMT, [Sustituto, Raiz.Clase,
      string.Join(', ', Res.NoVistas)]);
  for var M in MotivosNoConfirmados(Res) do
    ANoConfirmado := ANoConfirmado + (if ANoConfirmado <> '' then '; ' else '') + M;
  if R.NoCarga then
  begin
    // el error que lo paro, sin la clase delante: como lo dice el lector, y
    // como lo dicen las que se salto
    var E := R.Parada;
    if E.Texto = '' then
      E.Texto := R.Error;
    Pon(E);
  end;
  if Res.NAtrasadas > 0 then
    Lineas := Lineas + [MsgFmt(SN_DSGN_LECTOR_PAQUETE_ATRASADO_FMT,
      [Res.NAtrasadas, string.Join(', ', Res.Atrasadas)])];
  Result := Lineas;
  finally
    Ficheros.Free;
  end;
end;

{ Lo que el contenedor SI puede leer: gramatica de la casa, porque el juez (que
  abra el fichero) diria tambien si existe. Por su texto y sin preguntar por el
  fichero. }
function LoLeeElContenedor(const ARuta: string): Boolean;
begin
  Result := False;
  for var C in CarpetasDelSistema do
    if (C <> '') and EnLugar(ARuta, C) then
      Exit(True);
end;

{ La forma del VALOR decide, nunca una lista de propiedades.
  El contenedor ya no deja leer las raices, la casa ni la red, asi que aqui solo
  queda lo que si leeria (las carpetas del sistema), juzgado por el unico juez
  de lectura; y por el TEXTO, exista el fichero o no: mirar si existia decia a
  un agente, por la respuesta, que ficheros hay en el servidor (V65 de la 1.24).
  El ayudante interpreta relativos desde su cwd, AEtapa.
  AJunto, de paso: lo que los literales nombran por debajo de la carpeta del form
  y la sesion puede leer (un .avi de un TAnimate), relativo a ella y con su tope,
  para copiarselo: alli donde esta ya no lo alcanza. Solo se pregunta si existe
  por lo que la puerta deja leer, asi que no dice nada de fuera. }
function EsEjecutable(const ABytes: TArray<Byte>): Boolean;
begin
  Result := (Length(ABytes) >= 2) and (ABytes[0] = Ord('M')) and (ABytes[1] = Ord('Z'));
end;

{ EL juez de un literal: lo que el ayudante no llegaria a leer, interpretado
  desde ABases. Por su texto antes de alargarlo o preguntar si existe. }
function LiteralQueElContenedorNiega(const ABases: TArray<string>; const AValor: string): Boolean;
var
  Ruta: string;
begin
  if RutaSinTocarElDisco(AValor) then
    Exit(True);
  Result := False;
  if AValor = '' then
    Exit;
  for var Base in ABases do
  begin
    // como lo lee el ayudante, cuya carpeta actual es AEtapa (EL resolutor).
    // "X:y" de OTRA unidad, por la carpeta de esa unidad que el ayudante
    // hereda del servidor con su entorno: la de este proceso
    Ruta := RutaDesde(Base, AValor);
    if Ruta = '' then
    try
      Ruta := TPath.GetFullPath(AValor);
    except
      Continue; // una cadena que no es ruta no nombra un fichero
    end;
    // lo normal, un texto: se queda en esa carpeta y no nombra el sistema.
    // Por su texto y antes de tocar el disco: un form trae miles, y por cada uno
    // de los hermanos en el NAS tardaba 80 s en lugar de 15 (medido)
    var Trozo: string;
    if not TrozoBajo(Base, Ruta, Trozo) and LoLeeElContenedor(Ruta) and (ReadPathDenied(Ruta) <> '') then
      Exit(True);
  end;
end;

type
  TLiteralDeForm = record
    Prop, Texto: string;
    Linea: Integer;
  end;

{ Los literales de cadena de las lineas de un form: el valor de una propiedad y
  cada elemento de una lista de cadenas. Por las lineas de LineasDeForm, las del
  parser del IDE. }
function LiteralesDeLineas(const ALineas: TArray<string>): TArray<TLiteralDeForm>;
var
  Form: TArray<TLineaForm>;
  Lista: TList<TLiteralDeForm>;
  Texto: string;

  procedure Pon(const AProp: string; ALinea: Integer);
  var
    L: TLiteralDeForm;
  begin
    L.Prop := AProp;
    L.Texto := Texto;
    L.Linea := ALinea + 1;
    Lista.Add(L);
  end;

begin
  Form := LineasDeForm(ALineas);
  Lista := TList<TLiteralDeForm>.Create;
  try
    for var I := 0 to High(ALineas) do
      if Form[I].Clase = clfPropiedad then
      begin
        var Valor := ValorEnteroDe(ALineas, Form, I);
        if LeeLiteralDeForm(Valor, Texto) then
          Pon(Form[I].Prop, I)
        else if Valor = '(' then
          // Strings de una lista: sus elementos por SU lector (Lsp.DesignerBin)
          // y cada uno por el mismo lector de literales. A mano se saltaba el
          // ultimo, el del ')' que el IDE escribe detras (V109 de la 1.23.1)
          for var Elem in ElementosDeLista(ALineas, I, Form[I].Fin) do
            if LeeLiteralDeForm(Elem, Texto) then
              Pon(Form[I].Prop, I);
      end;
    Result := Lista.ToArray;
  finally
    Lista.Free;
  end;
end;

function NotaDeLiteralesQuePreviewNiega(const ADesigner: string; const ALineas, AAntes: TArray<string>): TArray<string>;
var
  Bases: TArray<string>;
  Marcados: TArray<TLiteralDeForm>;
begin
  Result := [];
  try
    Bases := [TPath.GetDirectoryName(ADesigner)];
    Marcados := [];
    for var L in LiteralesDeLineas(ALineas) do
      if LiteralQueElContenedorNiega(Bases, L.Texto) then
        Marcados := Marcados + [L];
    if Length(Marcados) = 0 then
      Exit; // lo normal, y corre en cada edicion de un form: lo de antes ni se lee
    // los que ya estaban no los trae la edicion
    for var L in TLoQueTraeLaEdicion.Filtra<TLiteralDeForm>(Marcados, LiteralesDeLineas(AAntes),
      function(AL: TLiteralDeForm): string
      begin
        Result := AL.Prop + #0 + AL.Texto;
      end) do
      Result := Result + [MsgFmt(SF_DESIGNER_LITERAL_QUE_PREVIEW_NIEGA_FMT, [L.Prop, L.Linea])];
    if Length(Result) > 0 then
      Result := [MsgFmt(SN_DESIGNER_LITERAL_QUE_PREVIEW_NIEGA_FMT, [ExtractFileName(ADesigner), Length(Result),
        SufijoDeLaEdicion(Length(AAntes) > 0)])] + Result;
  except
    Result := []; // sin poder juzgarlo no se dice nada: preview sigue siendo el juez
  end;
end;

{ El documento del form ARuta de una peticion de render. La propuesta del juez
  (AEnTemporal: la peticion trae Carpeta) vive en el temporal del servidor, que
  la puerta de la jaula no lee: por su lugar, y es texto (la escribio el
  servidor); el form de un preview, por el lector existente (tambien el
  binario). Lanza si no se puede leer. LA lectura de los dos que la piden: la
  pasada de los literales y las lineas de lo que el lector no cargo, que leia
  la propuesta por la jaula y salia sin su linea (B1 del paisaje de la 1.32.0,
  medido con un insert en un form que el lector no carga). }
function DocDelFormDeLaPeticion(const ARuta: string; AEnTemporal: Boolean): TStyleDoc;
begin
  if AEnTemporal then
    Result := TStyleDoc.DeTexto(LeeTexto(ARuta, [ltTemporal]))
  else
    Result := TStyleDoc.Create(ARuta);
end;

const
  // el cajon de la memoria de la llamada (Lsp.MemoriaDeLaLlamada): el veredicto de los
  // literales de un form del disco y lo que paso sus comprobaciones de disco
  CAJON_LITERALES = 'FormRender.literales';
  // ...y lo que el disco dijo de un fichero que nombra un literal (por la ClaveDeRuta de la
  // carpeta del form y la suya): ['tam|trozo'] si paso las comprobaciones, [] si no
  CAJON_DISCO_DE_LITERALES = 'FormRender.literales.disco';

{ Los OTROS forms de la carpeta del form de verdad (sus hermanos: los de su extension, sin el
  ni su propuesta, sin enlaces): los que se juzgan y se le dan al ayudante con ConHermanos, y
  si hay alguno que traer cuando le falta una clase o no sale (CorreRender: una carpeta sin
  ellos pagaba otra vuelta del ayudante igual que la primera; medido con R7 y H1 de la
  regresion de la 1.35). El filtro estaba en LiteralesDeRenderDenegados }
function HermanosDelForm(const APeticion: TPeticionRender): TArray<string>;
begin
  Result := [];
  var ElDeVerdad := FormDeVerdad(APeticion);
  for var Hermano in WalkFiles(CarpetaDelFormDeVerdad(APeticion), ['*' + ExtractFileExt(APeticion.Path)], False, False) do
    if not EsEnlace(Hermano) and not SameFileName(Hermano, APeticion.Path) and
       not SameFileName(Hermano, ElDeVerdad) then
      Result := Result + [Hermano];
end;

function LiteralesDeRenderDenegados(const APeticion: TPeticionRender; const AEtapa: string;
  out AJunto: TArray<string>): string;
const
  TOPE_JUNTO_BYTES = 64 * 1024 * 1024;
var
  Bases: TArray<string>;
  Hermanos: string;
  BytesLeidos, BytesJunto: Int64;
  Doc: TStyleDoc;
  Texto, Valor, Prop, Cual: string;
  // 'tam|trozo' de lo que paso las comprobaciones de disco en el form que se juzga
  Anotados: TArray<string>;

  // EL formato de lo anotado ('tam|trozo') y su lector, la inversa
  function Anotado(ATam: Int64; const ATrozo: string): string;
  begin
    Result := IntToStr(ATam) + '|' + ATrozo;
  end;

  procedure LeeAnotado(const AAnotado: string; out ATam: Int64; out ATrozo: string);
  begin
    var Corte := AAnotado.IndexOf('|');
    ATam := StrToInt64(AAnotado.Substring(0, Corte));
    ATrozo := AAnotado.Substring(Corte + 1);
  end;

  // un fichero que este form ya nombro y paso las comprobaciones de disco: no se vuelven a
  // hacer (cada una es un viaje al disco, y sobre un NAS cuenta; revisor de la memoria de
  // los literales, 1.35)
  function YaAnotado(const ATrozo: string): Boolean;
  var
    Tam: Int64;
    Trozo: string;
  begin
    for var A in Anotados do
    begin
      LeeAnotado(A, Tam, Trozo);
      if RutaEnLista(ATrozo, [Trozo]) then
        Exit(True);
    end;
    Result := False;
  end;

  // lo que pasa a la copia de lo que el ayudante lee: sin repetir y hasta el tope
  procedure Admite(const ATrozo: string; ATam: Int64);
  begin
    if not RutaEnLista(ATrozo, AJunto) and (BytesJunto + ATam <= TOPE_JUNTO_BYTES) then
    begin
      Inc(BytesJunto, ATam);
      AJunto := AJunto + [ATrozo];
    end;
  end;

  function Comprueba(const AProp, AValor: string): string;
  var
    Ruta: string;
  begin
    Result := '';
    if LiteralQueElContenedorNiega(Bases, AValor) then
      Exit(MsgFmt(SR_DESIGNER_LITERAL_FUERA_FMT, [AProp]));
    if AValor = '' then
      Exit;
    // ...y solo uno con forma de fichero, con su extension, se busca al lado del form
    if ExtractFileExt(AValor).Length < 2 then // (TPath.GetExtension lanza con un | o un <)
      Exit;
    Ruta := RutaDesde(Hermanos, AValor);
    var Trozo: string;
    if (Ruta <> '') and TrozoBajo(Hermanos, Ruta, Trozo) and not YaAnotado(Trozo) then
    begin
      // lo que el disco dijo de ESTE fichero, una vez por llamada: cada pasada vuelve a
      // juzgar la propuesta (cambia en cada una) y sus literales con forma de fichero
      // volvian a preguntar, tambien los repetidos ("Dto. 1"). Sobre un NAS, 400-450 ms
      // por pasada en el frame de campo y 3-6 s en un insert con props; en local, 16
      // (medido, punto 10 de la 1.35). Lo que se copia lo vuelve a mirar Copia
      // (CopiaLoQueLee) por la puerta de leer: esto solo decide que se intenta copiar.
      // La carpeta del form en la clave: el trozo es relativo a ella, y en una llamada
      // pueden juzgarse forms de dos carpetas que nombren el mismo fichero
      var Visto: TArray<string>;
      var ClaveDisco := ClaveDeRuta(Hermanos) + '|' + ClaveDeRuta(Ruta);
      if not RecordadoEnLaLlamada(CAJON_DISCO_DE_LITERALES, ClaveDisco, Visto) then
      begin
        Visto := [];
        // si existe, por LA pregunta de quien no lo va a escribir (ExisteYSeLee): la puerta de
        // leer primero; aqui iba al reves, partido en dos lineas que la regla del paisaje no veia
        if ExisteYSeLee(Ruta) and not EsEnlace(Ruta) then
        begin
          var Tam: Int64;
          var Fecha: UInt64;
          // un programa no es lo que un form lee: el ayudante no carga nada que no sea del IDE.
          // Su cabecera son 2 bytes: se leia el fichero entero, hasta el tope (revisor del
          // paisaje de la 1.27, menores)
          var Entero: Int64;
          if HuellaDeFichero(Ruta, Tam, Fecha) and
             not EsEjecutable(LeeTrozoDeBytes(Ruta, LUGARES_DEL_MOTOR, 0, 2, Entero)) then
            Visto := [Anotado(Tam, Trozo)];
        end;
        RecuerdaEnLaLlamada(CAJON_DISCO_DE_LITERALES, ClaveDisco, Visto);
      end;
      // lo que paso las comprobaciones de disco, para que la memoria de la llamada lo
      // vuelva a admitir sin repetirlas (CompruebaForm)
      for var A in Visto do
      begin
        var Tam: Int64;
        var DeLaLista: string;
        LeeAnotado(A, Tam, DeLaLista);
        Anotados := Anotados + [A];
        Admite(DeLaLista, Tam);
      end;
    end;
  end;

  function CompruebaForm(const ARuta: string; AEnTemporal: Boolean = False): string;
  var
    Clave, Sello: string;
    Recordado: TArray<string>;
  begin
    Result := '';
    // 65 MiB de texto costaron 416 MiB en el servidor; la pasada previa
    // sucede antes del job. El presupuesto total se mira ANTES de cargar.
    const TOPE_LITERAL_BYTES = 16 * 1024 * 1024;
    // (el de lo que se LEE: de un enlace, lo de detras, por EL lector del tamano; Z6#7 de la 1.35)
    var TamLeido: Int64;
    var FechaLeida: UInt64;
    if HuellaDeFichero(ARuta, TamLeido, FechaLeida, ehDetras) then
      Inc(BytesLeidos, TamLeido);
    if BytesLeidos > TOPE_LITERAL_BYTES then
      Exit(MsgFmt(SR_DESIGNER_LITERAL_TOPE_FMT, [TOPE_LITERAL_BYTES div (1024 * 1024)]));
    // Un form del disco que no cambio da lo mismo en cada pasada de la llamada: un insert
    // hace tres, y juzgar los hermanos de un frame de 747 componentes eran ~650 ms cada
    // vez (F1 de la 1.35, medido; en una VM y sobre un NAS, x4). Su veredicto y lo que
    // paso las comprobaciones de disco, por la memoria de la llamada; lo que se admite a
    // la copia se vuelve a decidir (sin repetir, hasta el tope) igual que la primera vez.
    // La propuesta del temporal, por su CONTENIDO (la misma en dos pasadas da lo mismo;
    // su nombre va en la clave porque una negativa lo dice); y un sello que no se pudo
    // preguntar no vigila nada: entonces no se recuerda
    Clave := '';
    if AEnTemporal then
      Clave := 'T|' + ClaveDeRuta(Hermanos) + '|' + TPath.GetFileName(ARuta) + '|' +
        Sha256DeBytes(LeeBytes(ARuta, [ltTemporal])) + '|' + ClaveDeRuta(TPath.GetDirectoryName(AEtapa))
    else
    begin
      Sello := DiskStamp(ARuta);
      if HasStamp(Sello) then
        Clave := ClaveDeRuta(Hermanos) + '|' + ClaveDeRuta(ARuta) + '|' + Sello + '|' +
          ClaveDeRuta(TPath.GetDirectoryName(AEtapa));
    end;
    if (Clave <> '') and RecordadoEnLaLlamada(CAJON_LITERALES, Clave, Recordado) and
       (Length(Recordado) > 0) then
    begin
      for var K := 1 to High(Recordado) do
      begin
        var Tam: Int64;
        var Trozo: string;
        LeeAnotado(Recordado[K], Tam, Trozo);
        Admite(Trozo, Tam);
      end;
      Exit(Recordado[0]);
    end;
    Anotados := [];
    Doc := DocDelFormDeLaPeticion(ARuta, AEnTemporal);
    try
      // los literales se juzgan por las lineas de LineasDeForm, y el ayudante
      // carga el form con el lector del IDE: uno que el parser no lee por
      // lineas como LineasDeForm no se juzga, y no se dibuja (DSGN-160, 3b
      // del censo de jueces)
      Result := FormaDistintaDeLineas(Doc.Lines, TPath.GetFileName(ARuta));
      if Result = '' then
        for var L in LiteralesDeLineas(Doc.Lines) do
        begin
          Result := Comprueba(L.Prop, L.Texto);
          if Result <> '' then
            Break;
        end;
    finally
      Doc.Free;
    end;
    if Clave <> '' then
      RecuerdaEnLaLlamada(CAJON_LITERALES, Clave, [Result] + Anotados);
  end;

begin
  Result := '';
  AJunto := [];
  BytesLeidos := 0;
  BytesJunto := 0;
  // la carpeta en la que el ayudante resuelve un relativo: su cwd, la de esta
  // llamada, y de ahi nombra lo que quiera subiendo con ..\. Sus hermanos, los
  // de la carpeta del form de verdad: se le copian (CopiaLoQueLee). Una base que
  // no mira es un relativo que pasa la puerta (revisor 3 de la noche, A-1)
  Hermanos := CarpetaDelFormDeVerdad(APeticion);
  Bases := [AEtapa];
  try
    // lo que se le da a leer al ayudante, TAMBIEN la propuesta del juez
    // (Carpeta): el form de verdad se leyo en otro momento y un escritor que
    // esperaba el cerrojo pudo cambiarlo (revisor 6 del 3.11, M1)
    // el que se esta leyendo, para decirlo si no se puede (el form del agente, nunca
    // la propuesta del temporal)
    Cual := FormDeVerdad(APeticion);
    Result := CompruebaForm(APeticion.Path, APeticion.Carpeta <> '');
    if Result <> '' then
      Exit;
    // Los frames y ancestros que el ayudante puede resolver son hermanos.
    // (con Carpeta, el form de verdad no es un hermano: el ayudante lee su
    // propuesta, que ya se miro arriba; mirarlo otra vez dependia de que no
    // lo borrasen mientras - medido con O20)
    // (solo si van: un hermano que no se copia no se lee, y su literal no niega un form que
    // no lo usa; D4 de la 1.35)
    if APeticion.ConHermanos then
      for var Hermano in HermanosDelForm(APeticion) do
      begin
        Cual := Hermano;
        Result := CompruebaForm(Hermano);
        if Result <> '' then
          Exit;
      end;
    for var Lejano in APeticion.Lejanos do
    begin
      Cual := Lejano;
      Result := CompruebaForm(Lejano);
      if Result <> '' then
        Exit;
    end;
    Cual := '';
    for var Estado in APeticion.Estados do
    begin
      // 'Ruta=Valor' por SU lector (LeePuestaDeRuta: se partia a mano aqui, F3 de los
      // revisores de la 1.33); lo que no tiene esa forma, el lector de state dara su
      // diagnostico
      if not LeePuestaDeRuta(Estado, Prop, Valor) then
        Continue;
      Result := Comprueba(Prop, Valor); // state se entrega crudo al ayudante (AplicaEstado)
      if Result = '' then
        if LeeLiteralDeForm(Valor, Texto) then
          Result := Comprueba(Prop, Texto);
      if Result <> '' then
        Exit;
    end;
  except
    if Cual <> '' then
      Result := MsgFmt(SR_DESIGNER_LITERAL_NO_VERIFICABLE_FMT, [Cual, MsgText(SF_DESIGNER_NO_VERIFICABLE_FORM)])
    else
      Result := MsgFmt(SR_DESIGNER_LITERAL_NO_VERIFICABLE_FMT, [MsgText(SF_DESIGNER_NO_VERIFICABLE_STATE), '.']);
  end;
end;

function CarpetaDelFormDeVerdad(const APeticion: TPeticionRender): string;
begin
  Result := APeticion.Carpeta;
  if Result = '' then
    Result := TPath.GetDirectoryName(APeticion.Path);
end;

function FormDeVerdad(const APeticion: TPeticionRender): string;
begin
  Result := TPath.Combine(CarpetaDelFormDeVerdad(APeticion), TPath.GetFileName(APeticion.Path));
end;

function RutaDePaqueteDelIde(const AValor: string; AVars: TStrings): string;
begin
  Result := ExpandeMacros(ConBarrasDeWindows(AValor), AVars.ToStringArray);
end;

{ Los paquetes del IDE de 32 bits del usuario, sin los desactivados (V124, por el
  nombre del fichero: el registro no escribe igual la misma ruta). }
function PaquetesDelIde(const AInfo: TRadStudioInfo): TArray<string>;
begin
  Result := [];
  var Off := IdeBplsDesactivados32(AInfo.Version);
  var Vars := TStringList.Create;
  try
    IdeMacroVars(AInfo, Vars);
    for var V in IdeValoresDeClave(AInfo.Version, CLAVE_DE_LOS_PAQUETES, False) do
      if not EsBplDesactivado(V.Nombre, Off) then
        Result := Result + [RutaDePaqueteDelIde(V.Nombre, Vars)];
  finally
    Vars.Free;
  end;
end;

{ El manifiesto que AExe ya lleva (RT_MANIFEST 1), como texto; '' si no lleva o
  no se lee. El de los ayudantes lo pone su build como el IDE a una aplicacion
  (default_app.manifest: Common Controls 6, la de bds.exe; 1.27): sin el, un
  control nativo de FMX (ControlType = Platform) no se creaba. Solo recursos:
  no se ejecuta nada del exe. }
function ManifiestoDelExe(const AExe: string): string;
begin
  Result := '';
  var H := LoadLibraryEx(PChar(AExe), 0, LOAD_LIBRARY_AS_DATAFILE);
  if H = 0 then
    Exit;
  try
    // el ID con el nombre que le da Windows, el mismo que escribe PonManifiesto (B9)
    var R := FindResource(H, CREATEPROCESS_MANIFEST_RESOURCE_ID, RT_MANIFEST);
    if R = 0 then
      Exit;
    var D := LoadResource(H, R);
    var N := SizeofResource(H, R);
    if (D = 0) or (N = 0) then
      Exit;
    var Bytes: TArray<Byte>;
    SetLength(Bytes, N);
    Move(LockResource(D)^, Bytes[0], N);
    Result := TEncoding.UTF8.GetString(Bytes);
  finally
    FreeLibrary(H);
  end;
end;

{ El manifiesto de la copia de un ayudante: el suyo (ABase, ManifiestoDelExe) con
  las clases COM que el contenedor no alcanza DENTRO, delante de su cierre;
  sin el suyo, un manifiesto con ellas solas. '' si no hay clases. Escribia
  siempre uno con SOLO las clases, que sustituia al del ayudante y se llevaba
  su Common Controls 6 (1.27). }
function ManifiestoDeClases(const AClases: TArray<TClaseCom>; const ABase: string): string;

  function SuModelo(const AHilos: string): string;
  begin
    Result := '';
    // los que entiende un manifiesto, como los escribe; el resto (Single, nada): sin atributo
    for var M in TArray<string>.Create('Apartment', 'Both', 'Free', 'Neutral') do
      if SameText(M, AHilos) then
        Result := ' threadingModel="' + M + '"';
  end;

begin
  Result := '';
  var Nombres: TArray<string> := [];
  for var C in AClases do
  begin
    var Nombre := TPath.GetFileName(C.Dll);
    if MatchText(Nombre, Nombres) then
      Continue;
    Nombres := Nombres + [Nombre];
    Result := Result + '<file name="' + XmlEscape(Nombre) + '" loadFrom="' + XmlEscape(C.Dll) + '">';
    for var D in AClases do
      if SameFileName(D.Dll, C.Dll) then
        Result := Result + '<comClass clsid="' + XmlEscape(D.Clsid) + '"' + SuModelo(D.Hilos) + '/>';
    Result := Result + '</file>';
  end;
  if Result = '' then
    Exit;
  var Cierre := ABase.LastIndexOf('</assembly>');
  if Cierre >= 0 then
    Result := ABase.Substring(0, Cierre) + Result + ABase.Substring(Cierre)
  else
    Result := '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
      '<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">' + Result + '</assembly>';
end;

{ De las clases ACLSIDs, las que el contenedor puede cargar si se las dan: su
  biblioteca, en lo que el contenedor lee. La vista de 32 bits, la del ayudante. }
function ClasesDeBibliotecaLegible(const ACLSIDs: TArray<string>): TArray<TClaseCom>;
var
  Expandida: array[0..MAX_PATH * 2] of Char;
begin
  Result := [];
  var Reg := TRegistry.Create(KEY_READ or KEY_WOW64_32KEY);
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    for var C in ACLSIDs do
      if Reg.OpenKeyReadOnly('SOFTWARE\Classes\CLSID\' + C + '\InprocServer32') then
      begin
        var Clase: TClaseCom;
        Clase.Clsid := C;
        try
          Clase.Dll := Reg.ReadString('');
          Clase.Hilos := Reg.ReadString('ThreadingModel');
        except
          Clase.Dll := ''; // una clave que no es de texto: esa clase, no todas
        end;
        Reg.CloseKey;
        var N := ExpandEnvironmentStrings(PChar(Clase.Dll), Expandida, Length(Expandida));
        if (N > 0) and (N <= DWORD(Length(Expandida))) then
          Clase.Dll := Expandida;
        if LoLeeElContenedor(Clase.Dll) and TFile.Exists(Clase.Dll) then
          Result := Result + [Clase];
      end;
  finally
    Reg.Free;
  end;
end;

{ Las clases COM que el contenedor no puede buscar donde estan, dadas a los
  ayudantes de ACaja (AAyudantes, sus originales) en el manifiesto de su copia:
  ese contexto lo crea quien crea el proceso, fuera del contenedor, que dentro
  no puede ni CreateActCtx ni CoRegisterClassObject (acceso denegado; medido el
  30-oct-2026). Quien las carga sigue siendo el proceso del contenedor, con lo
  que este lee y nada mas. Sin ellas un form con un TADOQuery perdia el
  componente y el juez del orden no lo juzgaba. Que clases, lo dice el contenedor
  (--unreadableclasses); si el manifiesto vale, Windows al crear el proceso. Si
  algo falla, la copia vuelve a ser la del ayudante, con su propio manifiesto y
  sin esas clases (con su aviso en el log), que es solo perder esas clases. }
procedure DaSusClasesAlContenedor(const ACaja, APath: string; const AAyudantes: TArray<string>);
const
  PREGUNTA_TIEMPO_MS = 30000;

  // lo que responde o, si no acaba bien o ni arranca, por que
  function Pregunta(const AExe: string; out ASalida: string): Boolean;
  var
    AC: TContenedor;
    Orden: string;
    Codigo: Cardinal;
    Vencido: Boolean;
  begin
    Result := False;
    try
      var Pet := Default(TPeticionRender);
      Pet.ClasesSinLeer := True;
      ASalida := ComponeOrdenDeRender(AExe, Pet, Orden);
      if ASalida <> '' then
        Exit;
      var Err := CreaContenedor(AC);
      if Err <> 0 then
        RaiseLastOSError(Err);
      try
        AC.ConVentanas := True;
        ASalida := CorreAyudante(Orden, ACaja, AC, APath, PREGUNTA_TIEMPO_MS, Codigo, Vencido);
        Result := not Vencido and (Codigo = FR_RC_OK);
      finally
        BorraContenedor(AC);
      end;
    except
      on E: Exception do
        ASalida := E.Message;
    end;
  end;

  procedure PonManifiesto(const AExe: string; const ABytes: TArray<Byte>);
  begin
    var H := BeginUpdateResource(PChar(AExe), False);
    Win32Check(H <> 0);
    if not UpdateResource(H, RT_MANIFEST, CREATEPROCESS_MANIFEST_RESOURCE_ID, 0, @ABytes[0], Length(ABytes)) then
    begin
      var Err := GetLastError;
      EndUpdateResource(H, True);
      RaiseLastOSError(Err);
    end;
    Win32Check(EndUpdateResource(H, False));
  end;

begin
  try
    if Length(AAyudantes) = 0 then
      Exit;
    var Salida: string;
    if not Pregunta(TPath.Combine(ACaja, TPath.GetFileName(AAyudantes[0])), Salida) then
      raise Exception.Create(Salida);
    var Clases := ClasesDeBibliotecaLegible(LeeRespuestaDeRender(Salida).ClasesSinLeer);
    if Length(Clases) = 0 then
      Exit;
    for var A in AAyudantes do
    begin
      var Copia := TPath.Combine(ACaja, TPath.GetFileName(A));
      // dentro del manifiesto que el ayudante ya lleva (el de su build, como el
      // IDE), no en su lugar: cada uno el suyo
      PonManifiesto(Copia, TEncoding.UTF8.GetBytes(ManifiestoDeClases(Clases, ManifiestoDelExe(A))));
      // el juez de un manifiesto es Windows, al crear el proceso
      if not Pregunta(Copia, Salida) then
      begin
        TFile.Copy(A, Copia, True);
        TLogger.Warning(MsgFmt(SL_RENDER_CLASES_SIN_DAR_FMT, [Salida]));
      end;
    end;
  except
    on E: Exception do
      TLogger.Warning(MsgFmt(SL_RENDER_CLASES_SIN_DAR_FMT, [E.Message]));
  end;
end;

{ El mensaje de un fallo de disco, de camino al agente, sin nuestra casa: es lo
  unico de ella que podria nombrar una respuesta. Solo para mensajes: un texto
  del form la puede llevar de verdad. }
function SinNuestraCasa(const AMensaje: string): string;
begin
  // EL nombrador de la casa, el del filtro de salida: aqui la temporal salia
  // como '(server)' y alli como '<server>\__delphi-temp' (J6 de la 1.27). La
  // llamada se queda: un mensaje compuesto aqui puede ir a otro sitio que la
  // respuesta, y es la segunda barrera
  Result := CasaEnTexto(AMensaje);
end;

const
  PREFIJO_CAJA_DE_PAQUETES = 'render-paquetes-';
  // la carpeta de la casa de cada juez vivo (su contenedor y su directorio de
  // trabajo): APARTE de la de las etapas de cada llamada (CAPTURE_SUB_DESIGNER),
  // que es lo que se borra al acabar una; la de un juez vive lo que vive el. La
  // diferencia, en la carpeta y no en el nombre (un solo nombrador: NuevaCarpetaDescarga)
  CASAS_DE_JUECES_SUB = 'designer-vivos';

var
  GCajaDePaquetes: TObject;
  GUsosDeCaja: TDictionary<string, Integer>; // los ayudantes que usan cada generacion, bajo ese cerrojo

{ Un uso MAS de ACaja, la que ya dio CajaDePaquetes: el de un juez vivo, que la lee
  mientras vive (P3 de la 1.32.0); lo devuelve SueltaCaja. Una generacion en uso no
  se borra. }
procedure UsaCaja(const ACaja: string);
begin
  System.TMonitor.Enter(GCajaDePaquetes);
  try
    var Usos: Integer;
    if not GUsosDeCaja.TryGetValue(ClaveDeRuta(ACaja), Usos) then
      Usos := 0;
    GUsosDeCaja.AddOrSetValue(ClaveDeRuta(ACaja), Usos + 1);
  finally
    System.TMonitor.Exit(GCajaDePaquetes);
  end;
end;

{ El ayudante que usaba ACaja ya acabo. }
procedure SueltaCaja(const ACaja: string);
begin
  System.TMonitor.Enter(GCajaDePaquetes);
  try
    var Usos: Integer;
    if GUsosDeCaja.TryGetValue(ClaveDeRuta(ACaja), Usos) then
      if Usos > 1 then
        GUsosDeCaja[ClaveDeRuta(ACaja)] := Usos - 1
      else
        GUsosDeCaja.Remove(ClaveDeRuta(ACaja));
  finally
    System.TMonitor.Exit(GCajaDePaquetes);
  end;
end;

{ LA CAJA DE PAQUETES: los .bpl y .dll que un contenedor no leeria donde estan
  (la carpeta publica del IDE, las de terceros; las del sistema si las lee: es
  LoLeeElContenedor) y el propio ayudante (con DaSusClasesAlContenedor), copiados
  a una carpeta de la casa que todos los contenedores leen y ninguno escribe. La
  misma para todas las llamadas: su nombre es la huella de lo que lleva, asi que un paquete nuevo o
  cambiado es otra caja y la vieja se va. Lo copia todo una vez; 102 MB, 0,4 s
  (medido el 30-oct-2026). '' si esta, y APaquetes ya con las rutas que tiene
  que leer el ayudante; si no, el motivo. }
function CajaDePaquetes(const AInfo: TRadStudioInfo; out ACaja, APath: string;
  out APaquetes: TArray<string>): string;
var
  Fuentes: TDictionary<string, string>;
  Vistas, Ayudantes, PathDelServidor, Claves: TArray<string>;
  Paso: string; // el paso de la caja en curso: cual fallo (DSGN-177)

  // los ficheros de ACarpeta con esa mascara. Por EntradasDeCarpeta y no por
  // WalkFiles: esto es trabajo del servidor con la instalacion, no lo que nombra
  // un agente, y su jaula niega la casa y el IDE. Una carpeta que no se deja
  // listar (una del PATH): la que falte sale como cualquier paquete que falta
  function Lista(const ACarpeta, AMascara: string): TArray<string>;
  begin
    Result := [];
    try
      for var F in EntradasDeCarpeta(ACarpeta) do
        if TPath.MatchesPattern(TPath.GetFileName(F), AMascara, False) and not EsEnlace(F) then
          Result := Result + [F];
    except
    end;
  end;

  procedure Mira(const ACarpeta, AMascara: string);
  begin
    for var F in Lista(ACarpeta, AMascara) do
      if not Fuentes.ContainsKey(ClaveDeRuta(TPath.GetFileName(F))) then
        Fuentes.Add(ClaveDeRuta(TPath.GetFileName(F)), F);
  end;

  procedure MiraCarpeta(const ACarpeta: string);
  begin
    if (ACarpeta = '') or LoLeeElContenedor(ACarpeta) or RutaEnLista(ACarpeta, Vistas) then
      Exit;
    Vistas := Vistas + [ACarpeta];
    Mira(ACarpeta, '*.bpl');
    Mira(ACarpeta, '*.dll');
  end;

  // el que no se pueda copiar sale como cualquier paquete que falta, y se vuelve a
  // intentar en la llamada siguiente: no es de esta generacion dejarlo fuera
  procedure CopiaLoQueFalta(const ACarpeta: string);
  begin
    for var K in Claves do
      if not TFile.Exists(TPath.Combine(ACarpeta, TPath.GetFileName(Fuentes[K]))) then
        try
          TFile.Copy(Fuentes[K], TPath.Combine(ACarpeta, TPath.GetFileName(Fuentes[K])));
        except
          on E: Exception do
            TLogger.Warning(MsgFmt(SL_RENDER_PAQUETE_SIN_COPIAR_FMT, [Fuentes[K], E.Message]));
        end;
  end;

  // lo que un contenedor con el ayudante en ACarpeta encuentra por el PATH: esa
  // carpeta y lo del PATH del servidor que el contenedor lee
  function SuPath(const ACarpeta: string): string;
  begin
    Result := ACarpeta;
    for var D in PathDelServidor do
      if LoLeeElContenedor(D) then
        Result := Result + ';' + D;
  end;

begin
  Result := '';
  ACaja := '';
  APath := '';
  Paso := '';
  APaquetes := PaquetesDelIde(AInfo);
  Vistas := [];
  Ayudantes := [];
  Fuentes := TDictionary<string, string>.Create;
  try
    try
      // los ayudantes, con los recursos de idioma que lleven a su lado
      for var Fw in TArray<string>.Create(MARCO_VCL, MARCO_FMX) do
      begin
        var Nombre: string;
        var Ayudante := FormRenderExe(Fw, Nombre);
        Mira(ServerDir, ChangeFileExt(Nombre, '.*'));
        if Ayudante <> '' then
          Ayudantes := Ayudantes + [Ayudante];
      end;
      // y el conversor de estilos, que corre en un contenedor como ellos (Lsp.Styles)
      Mira(ServerDir, ChangeFileExt(NombreDelConversor, '.*'));
      // donde el IDE deja lo compilado, los paquetes declarados, y lo que el
      // PATH le da a sus dependencias (por donde las busca Windows). Un nombre
      // repetido: el primero, como el cargador
      // la de lo compilado, la que el IDE dice para Win32 (la de los
      // ayudantes): era $(BDSCOMMONDIR)\Bpl compuesto aqui (C15 de la 1.26)
      var Bpls := IdePlatformLibraryPaths(AInfo, PLATAFORMA_DE_LOS_PAQUETES_DEL_IDE, 'Package DPL Output');
      // sin ese valor (o uno que no se resuelve), la que usa el IDE sin el:
      // $(BDSCOMMONDIR)\Bpl, la que se miraba antes (revisor de correccion del
      // cierre de la 1.26)
      if (Length(Bpls) = 0) and (BdsCommonDir(AInfo) <> '') then
        Bpls := [TPath.Combine(BdsCommonDir(AInfo), 'Bpl')];
      for var D in Bpls do
        MiraCarpeta(D);
      for var P in APaquetes do
        MiraCarpeta(TPath.GetDirectoryName(P));
      PathDelServidor := CarpetasDelPath(GetEnvironmentVariable('PATH'));
      for var D in PathDelServidor do
        if not LoLeeElContenedor(D) and (Length(Lista(D, '*.bpl')) > 0) then
          MiraCarpeta(D);
      // la generacion: nombre y huella (DiskStamp) de lo que lleva
      Claves := Fuentes.Keys.ToArray;
      TArray.Sort<string>(Claves);
      var Sello := '';
      for var K in Claves do
      begin
        var Huella := DiskStamp(Fuentes[K]);
        if HasStamp(Huella) then
          Sello := Sello + K + '|' + Huella + #10;
      end;
      ACaja := ServerTempDir(PREFIJO_CAJA_DE_PAQUETES + HuellaParaNombre(Sello));
      System.TMonitor.Enter(GCajaDePaquetes);
      try
        if not TDirectory.Exists(ACaja) then
        begin
          // entera o ninguna: se llena al lado y entra de un renombre
          var Nueva := ACaja + '.' + FragmentoUnico;
          try
            Paso := SF_RENDER_CAJA_CARPETA;
            CrearCarpeta(Nueva);
            Paso := SF_RENDER_CAJA_ACE;
            var Err := PreparaCarpetaParaLosContenedores(Nueva);
            if Err <> 0 then
              RaiseLastOSError(Err);
            Paso := SF_RENDER_CAJA_COPIA;
            CopiaLoQueFalta(Nueva);
            Paso := SF_RENDER_CAJA_CLASES;
            DaSusClasesAlContenedor(Nueva, SuPath(Nueva), Ayudantes);
            // una carpeta recien llena de copias que un lector de un instante (el
            // escaner, que las abre al nacer) tiene abierta no se deja renombrar
            // (5, medido el 31-oct-2026): se insiste como el escritor atomico
            Paso := SF_RENDER_CAJA_RENOMBRE;
            var Codigo: Cardinal;
            if not RenombraConReintentos(Nueva, ACaja, 0, Codigo) then
              RaiseLastOSError(Codigo);
          except
            try
              BorraArbol(Nueva);
            except
              // la purga del arranque se la lleva
            end;
            raise;
          end;
          Paso := '';
          // las generaciones viejas, las que ningun ayudante usa: borrar una en uso
          // la dejaba a medias, y si volvia ese conjunto se usaba con agujeros
          for var D in EntradasDeCarpeta(ServerTempDir) do
            if TPath.GetFileName(D).StartsWith(PREFIJO_CAJA_DE_PAQUETES) and not SameFileName(D, ACaja) and
               not GUsosDeCaja.ContainsKey(ClaveDeRuta(D)) then
              try
                BorraArbol(D); // sin cruzar enlaces: ver Lsp.Guard
              except
              end;
        end
        else
          // lo que no se pudo copiar otra vez, o lo que se llevo una purga a medias
          CopiaLoQueFalta(ACaja);
        // (el cerrojo es el mismo y TMonitor entra otra vez: un uso, por UsaCaja)
        UsaCaja(ACaja);
      finally
        System.TMonitor.Exit(GCajaDePaquetes);
      end;
      // lo que el ayudante lee: lo del sistema donde esta, lo demas en la caja
      for var I := 0 to High(APaquetes) do
        if not LoLeeElContenedor(APaquetes[I]) then
          APaquetes[I] := TPath.Combine(ACaja, TPath.GetFileName(APaquetes[I]));
      // y sus dependencias: la caja y lo del PATH que el contenedor lee
      APath := SuPath(ACaja);
    except
      on E: Exception do
      begin
        // sin caja: quien la pidio no suelta (SueltaCaja) un uso que no se apunto, el
        // de OTRA llamada que si la usa
        ACaja := '';
        // el motivo, sin etiqueta: lo envuelve quien pidio la caja (CajaDeLosAyudantes)
        if Paso <> '' then
          Result := MsgFmt(SF_RENDER_CAJA_PASO_FMT, [Paso, SinNuestraCasa(E.Message)])
        else
          Result := SinNuestraCasa(E.Message);
      end;
    end;
  finally
    Fuentes.Free;
  end;
end;

function CajaDeLosAyudantes(out ACaja, APath: string): string;
var
  Paquetes: TArray<string>;
begin
  Result := CajaDePaquetes(DiscoverRadStudio, ACaja, APath, Paquetes);
end;

function CorreAyudante(const AOrden, AEtapa: string; const AC: TContenedor;
  const APathHijo: string; ATimeoutMs: Integer; out ACodigo: Cardinal;
  out AVencido: Boolean): string;
begin
  // el entorno del contenedor, no el de la cuenta del servicio: el ayudante corre el codigo de
  // los paquetes que carga (EntornoDelContenedor, Z4#2 de la 1.35)
  Result := RunCapturedEnContenedor(AOrden, AEtapa, AC, ATimeoutMs, ACodigo, AVencido,
    phConsola, EntornoDelContenedor(['PATH=' + APathHijo]));
end;

{ Lo que el ayudante lee de las raices, COPIADO a AEtapa: el form (APeticion.Path,
  a veces una propuesta en la casa), sus hermanos del mismo tipo por sus frames y
  ancestros, y las unidades de todos, que dicen de que clase hereda cada uno. Por
  la puerta de leer: un hermano que la sesion no lee no va, ni un enlace, como
  no los leia el ayudante. AJunto, lo que sus literales nombran junto a el, en su
  sitio bajo AEtapa. La propuesta del juez va la ultima, encima del form de
  verdad de la Carpeta. Devuelve la ruta del form en AEtapa. Lanza si no puede
  con el form. }
function CopiaLoQueLee(const APeticion: TPeticionRender; const AEtapa: string;
  const AJunto: TArray<string>): string;
var
  Hermanos: string;

  procedure Copia(const AOrigen, ADestino: string);
  begin
    // un lejano no pisa a un hermano del mismo nombre: la propuesta si, abajo
    if EsEnlace(AOrigen) or not TFile.Exists(AOrigen) or TFile.Exists(ADestino) then
      Exit;
    try
      var Bytes := LeeBytes(AOrigen, LUGARES_DEL_MOTOR);
      // un programa no es lo que un form lee: lo que se acaba de LEER, no lo que dijo
      // una pasada anterior (la memoria de los literales repite sin volver a mirarlo; y
      // entre comprobar y copiar ya habia una ventana: revisor de la jaula de la 1.35)
      if EsEjecutable(Bytes) then
        Exit;
      CrearCarpeta(TPath.GetDirectoryName(ADestino));
      EscribeBytes(ADestino, Bytes, ltTemporal);
    except
      // lo que la sesion no lee no va: para el ayudante, un fichero que no esta
    end;
  end;

  procedure CopiaAlLado(const AOrigen: string);
  begin
    Copia(AOrigen, TPath.Combine(AEtapa, TPath.GetFileName(AOrigen)));
  end;

begin
  Hermanos := CarpetaDelFormDeVerdad(APeticion);
  for var R in AJunto do
    Copia(TPath.Combine(Hermanos, R), TPath.Combine(AEtapa, R));
  // los hermanos, cuando van (ConHermanos: a demanda, D4 de la 1.35)
  if APeticion.ConHermanos then
    for var F in WalkFiles(Hermanos, ['*' + ExtractFileExt(APeticion.Path)], False, False) do
    begin
      CopiaAlLado(F);
      CopiaAlLado(UnidadDeDesigner(F));
    end;
  CopiaAlLado(UnidadDeDesigner(TPath.Combine(Hermanos, TPath.GetFileName(APeticion.Path))));
  for var L in APeticion.Lejanos do
  begin
    CopiaAlLado(L);
    CopiaAlLado(UnidadDeDesigner(L));
  end;
  Result := TPath.Combine(AEtapa, TPath.GetFileName(APeticion.Path));
  // el pedido, por su lugar: una propuesta de la casa o un form ya juzgado
  EscribeBytes(Result, LeeBytes(APeticion.Path, LUGARES_DEL_MOTOR + [ltTemporal]), ltTemporal);
  // y su unidad como quedara, encima de la de verdad
  if APeticion.UnidadPropuesta <> '' then
    EscribeBytes(TPath.Combine(AEtapa, TPath.GetFileName(APeticion.UnidadPropuesta)),
      LeeBytes(APeticion.UnidadPropuesta, [ltTemporal]), ltTemporal);
end;

{ UNA ejecucion del ayudante en su contenedor: la carpeta de esta llamada, lo que
  lee copiado dentro, la orden sobre esas copias y, si dibujo, la imagen en
  APeticion.Salida. Lo que dice sale ya con las rutas de verdad: ni un agente ve
  nuestra casa ni CambioEnLoLeido relee una copia. '' o el fallo; lo demas lo
  juzga quien llama. }
{ ---- EL JUEZ VIVO (P3 de la 1.32.0) ----

  Un ayudante que sigue vivo entre llamadas (--serve): su arranque y sus paquetes
  se pagan una vez. Medido en un form FMX de 180 KB: de cada juicio, el ayudante
  entero eran 1,0-2,4 s y el form 0,6, y un set lanza unos 5 juicios y un insert
  unos 8. Solo los juicios de una edicion (ParaElJuezVivo): no pintan ni ponen un
  estilo global, que se quedaria para el siguiente. Cada juez vive en su contenedor
  (AbreEtapa) y cada peticion en una etapa suya DENTRO de su casa (AbreEtapaEn), que
  se borra al acabar; el ayudante la toma por directorio de trabajo, como el de una
  vez (FormRender.Comun.ArrancaAyudanteCon).

  Cargar los paquetes del IDE solo cuando el form los pide es lo que hace el de una
  vez (--packages auto: sin ellos, y con ellos si faltan clases); uno vivo que ya
  los cargo daria a un form sin ellos otro estado. Por eso hay dos clases de juez:
  el VIRGEN y el CON PAQUETES. Un form va a un virgen hasta que su respuesta dice que
  los cargo (PACKAGES=<n>/..., n > 0): ese juez pasa a con paquetes, el form se
  apunta (GFormsConPaquetes) y sus juicios siguientes van a uno con paquetes. El que
  pregunta a los editores (los carga todos), siempre a uno con paquetes.

  Un juez se apaga si contesta con un fallo o sin contestar (murio, su vigia, el
  plazo), tras PETICIONES_POR_JUEZ, ocioso JUEZ_OCIOSO_MS o al cerrar el servidor.
  Como mucho MAX_JUECES_VIVOS: sin sitio, el de una vez, como siempre. }

type
  TJuezVivo = class
    Proceso: TProcesoVivo;
    AC: TContenedor;
    Casa, Caja, Exe: string;  // su carpeta, la caja que lee y el ayudante en ella
    CajaUsada: Boolean;       // tiene su uso de la caja (UsaCaja)
    ConPaquetes, Ocupado: Boolean;
    UltimoUso: UInt64;
  end;

const
  MAX_JUECES_VIVOS = 4;
  PETICIONES_POR_JUEZ = 50;
  // los forms que se apuntan como "pide los paquetes" (GFormsConPaquetes): llegado aqui la
  // lista se vacia y cada form lo vuelve a decir en su siguiente juicio (A9 del revisor de
  // la 1.32.0: crecia sin tope mientras viviera el servicio)
  MAX_FORMS_CON_PAQUETES = 1000;
  JUEZ_OCIOSO_MS = 5 * 60 * 1000;

var
  GJuecesLock: TObject;
  GJueces: TList<TJuezVivo>;
  GFormsConPaquetes: TDictionary<string, Boolean>; // por ClaveDeRuta del form de verdad
  GVigiaDeJueces: TThread = nil;
  GParaVigiaDeJueces: TEvent = nil;

{ Los juicios que van al juez vivo: los de una edicion, sin pintar ni estilo, escala,
  cajas o estados de vista }
function ParaElJuezVivo(const APeticion: TPeticionRender): Boolean;
begin
  Result := APeticion.Escribe and (APeticion.Convierte = '') and not APeticion.ClasesSinLeer and
    (APeticion.Salida = '') and (APeticion.Estilo = '') and (APeticion.Escala = 0) and not APeticion.Cajas and
    (Length(APeticion.Estados) = 0);
end;

{ Apaga AJuez fuera del cerrojo: su proceso primero (sale solo al cerrarle la
  entrada), luego su contenedor con su carpeta y su uso de la caja. Nunca lanza. }
procedure ApagaJuez(AJuez: TJuezVivo);
begin
  try
    try
      FreeAndNil(AJuez.Proceso);
    finally
      if AJuez.AC.Nombre <> '' then
        CierraEtapa(AJuez.AC, AJuez.Casa)
      else
        CierraEtapaEn(AJuez.Casa);
      if AJuez.CajaUsada then
        SueltaCaja(AJuez.Caja);
    end;
  except
    // apagar no tumba a nadie: la purga del arranque se lleva lo que quede
  end;
  AJuez.Free;
end;

{ Los libres que llevan ociosos JUEZ_OCIOSO_MS (o todos, ATodos), fuera de la lista:
  se apagan fuera del cerrojo }
function SacaOciosos(ATodos: Boolean): TArray<TJuezVivo>;
begin
  Result := [];
  System.TMonitor.Enter(GJuecesLock);
  try
    for var I := GJueces.Count - 1 downto 0 do
      if not GJueces[I].Ocupado and (ATodos or (GetTickCount64 - GJueces[I].UltimoUso >= JUEZ_OCIOSO_MS)) then
      begin
        Result := Result + [GJueces[I]];
        GJueces.Delete(I);
      end;
  finally
    System.TMonitor.Exit(GJuecesLock);
  end;
end;

{ El vigia de los ociosos, uno, desde el primer juez (con el cerrojo tomado) }
procedure ArrancaVigiaDeJueces;
begin
  if GVigiaDeJueces <> nil then
    Exit;
  GParaVigiaDeJueces := TEvent.Create(nil, True, False, '');
  GVigiaDeJueces := TThread.CreateAnonymousThread(
    procedure
    begin
      while GParaVigiaDeJueces.WaitFor(60000) = wrTimeout do
        for var J in SacaOciosos(False) do
          ApagaJuez(J);
    end);
  GVigiaDeJueces.FreeOnTerminate := False;
  GVigiaDeJueces.Start;
end;

{ El juez de APeticion: de los que su form pide los paquetes (o pregunta a los
  editores), uno con paquetes; si no, uno virgen }
function PideLosPaquetes(const APeticion: TPeticionRender): Boolean;
begin
  Result := APeticion.PreguntaEditores;
  if Result then
    Exit;
  System.TMonitor.Enter(GJuecesLock);
  try
    Result := GFormsConPaquetes.ContainsKey(ClaveDeRuta(FormDeVerdad(APeticion)));
  finally
    System.TMonitor.Exit(GJuecesLock);
  end;
end;

{ Un juez libre de AExe en ACaja de su clase, o uno nuevo; nil si no hay sitio (todos
  ocupados) o no arranca: entonces el de una vez. El nuevo nace ya ocupado. }
function TomaJuezVivo(const AExe, ACaja, APathHijo: string; AConPaquetes: Boolean): TJuezVivo;
var
  Apagar: TArray<TJuezVivo>;
begin
  Result := nil;
  Apagar := [];
  var Nuevo := False;
  System.TMonitor.Enter(GJuecesLock);
  try
    // uno libre que murio (lo mataron, se cayo estando libre) no ocupa sitio hasta
    // el vigia: se apaga ya (uno ocupado aun puede no tener proceso: nace ocupado)
    for var I := GJueces.Count - 1 downto 0 do
      if not GJueces[I].Ocupado and not GJueces[I].Proceso.Vivo then
      begin
        Apagar := Apagar + [GJueces[I]];
        GJueces.Delete(I);
      end;
    for var J in GJueces do
      if not J.Ocupado and SameFileName(J.Exe, AExe) and SameFileName(J.Caja, ACaja) and
         (J.ConPaquetes = AConPaquetes) then
      begin
        J.Ocupado := True;
        Result := J;
        Break;
      end;
    if Result = nil then
    begin
      // sin sitio: fuera el libre que lleva mas sin usarse (de otra caja o clase); todos
      // ocupados, el de una vez (nil)
      var Viejo := -1;
      if GJueces.Count >= MAX_JUECES_VIVOS then
        for var I := 0 to GJueces.Count - 1 do
          if not GJueces[I].Ocupado and ((Viejo < 0) or (GJueces[I].UltimoUso < GJueces[Viejo].UltimoUso)) then
            Viejo := I;
      if Viejo >= 0 then
      begin
        Apagar := Apagar + [GJueces[Viejo]];
        GJueces.Delete(Viejo);
      end;
      if GJueces.Count < MAX_JUECES_VIVOS then
      begin
        Result := TJuezVivo.Create;
        Result.Exe := AExe;
        Result.Caja := ACaja;
        Result.ConPaquetes := AConPaquetes;
        Result.Ocupado := True;
        GJueces.Add(Result);
        ArrancaVigiaDeJueces;
        Nuevo := True;
      end;
    end;
  finally
    System.TMonitor.Exit(GJuecesLock);
  end;
  // lo que sale, fuera del cerrojo (apagar espera a su proceso), salga por donde salga
  for var J in Apagar do
    ApagaJuez(J);
  // uno libre, o ninguno (todos ocupados): nada que arrancar
  if not Nuevo then
    Exit;
  // su proceso, fuera del cerrojo (arrancar cuesta)
  try
    Result.Casa := NuevaCarpetaEnCasa(CASAS_DE_JUECES_SUB);
    var Err := AbreEtapa(Result.Casa, True, Result.AC);
    if Err <> 0 then
      raise Exception.Create(IntToHex(Err, 8) + ' ' + SysErrorMessage(Err));
    UsaCaja(ACaja);
    Result.CajaUsada := True;
    Result.Proceso := TProcesoVivo.Create(ComillasSinEscape(AExe) + ' ' + FR_ARG_SERVE, Result.Casa, Result.AC,
      EntornoDelContenedor(['PATH=' + APathHijo])); // como CorreAyudante (Z4#2)
  except
    on E: Exception do
    begin
      try
        TLogger.Warning(MsgFmt(SL_JUEZ_VIVO_NO_ARRANCA_FMT, [TPath.GetFileName(AExe), SinNuestraCasa(E.Message)]));
      except
      end;
      System.TMonitor.Enter(GJuecesLock);
      try
        GJueces.Remove(Result);
      finally
        System.TMonitor.Exit(GJuecesLock);
      end;
      ApagaJuez(Result);
      Result := nil;
    end;
  end;
end;

{ AJuez vuelve libre, o se apaga si ya no sirve (contesto con un fallo o no
  contesto, murio, o lleva PETICIONES_POR_JUEZ) }
procedure SueltaJuezVivo(AJuez: TJuezVivo; ASirve: Boolean);
begin
  System.TMonitor.Enter(GJuecesLock);
  try
    if ASirve and AJuez.Proceso.Vivo and (AJuez.Proceso.Peticiones < PETICIONES_POR_JUEZ) then
    begin
      AJuez.Ocupado := False;
      AJuez.UltimoUso := GetTickCount64;
      Exit;
    end;
    GJueces.Remove(AJuez);
  finally
    System.TMonitor.Exit(GJuecesLock);
  end;
  ApagaJuez(AJuez);
end;

{ Lo que dice la respuesta AR de los paquetes que cargo (PACKAGES=, por EL lector,
  LeeRespuestaDeRender): si los cargo, el juez ya es con paquetes; y el form de
  APeticion los pide si los cargo el por su cuenta (--packages auto). Un insert que
  pregunta a sus editores los carga TODOS a la fuerza: eso no dice nada de su form,
  que se quedaba apuntado para siempre (A3 del revisor de la 1.32.0) }
procedure ApuntaLosPaquetes(AJuez: TJuezVivo; const APeticion: TPeticionRender; const AR: TRespuestaRender);
begin
  if AR.PaquetesCargados <= 0 then
    Exit;
  System.TMonitor.Enter(GJuecesLock);
  try
    AJuez.ConPaquetes := True;
    if not APeticion.PreguntaEditores then
    begin
      if GFormsConPaquetes.Count >= MAX_FORMS_CON_PAQUETES then
        GFormsConPaquetes.Clear;
      GFormsConPaquetes.AddOrSetValue(ClaveDeRuta(FormDeVerdad(APeticion)), True);
    end;
  finally
    System.TMonitor.Exit(GJuecesLock);
  end;
end;

function CorreEnSuContenedor(const APeticion: TPeticionRender; const AExe: string;
  out ASalida: string; out ACodigo: Cardinal; out AVencido: Boolean;
  ASinJuezVivo: Boolean = False): string;
var
  AC: TContenedor;
  Etapa, Caja, PathHijo, Orden, Origen: string;
  Paquetes, Junto: TArray<string>;
  Err: DWORD;
  Juez: TJuezVivo;
  Reintenta, Pedido, SirveElJuez: Boolean;
begin
  Result := '';
  ASalida := '';
  ACodigo := 0;
  AVencido := False;
  Caja := '';
  Juez := nil;
  Reintenta := False;
  Pedido := False;
  SirveElJuez := False;
  // lo que cuesta cada paso, al registro (P3 de la 1.32.0: un juicio de un form FMX
  // de 180 KB tardaba 2,9 s y el form, 0,7)
  var Reloj := TStopwatch.StartNew;
  var MsEtapa, MsCaja, MsCopia: Int64;
  MsEtapa := 0;
  MsCaja := 0;
  MsCopia := 0;
  Etapa := '';
  try
    try
      // la caja primero: de ella sale el juez vivo que la lee (y el contenedor de su
      // etapa); iba tras la etapa, y nada de lo que se juzga depende del orden
      Result := CajaDePaquetes(DiscoverRadStudio, Caja, PathHijo, Paquetes);
      if Result <> '' then
        Exit(MsgFmt(SR_DESIGNER_SIN_CONTENEDOR_FMT, [Result]));
      MsCaja := Reloj.ElapsedMilliseconds;
      var ExeEnCaja := TPath.Combine(Caja, TPath.GetFileName(AExe));
      if not ASinJuezVivo and ParaElJuezVivo(APeticion) then
        Juez := TomaJuezVivo(ExeEnCaja, Caja, PathHijo, PideLosPaquetes(APeticion));
      // la etapa: con un juez vivo, una mas en SU contenedor y DENTRO de su casa - una
      // que no se deje borrar se queda en ella, y al apagarlo CierraEtapa no devuelve su
      // puesto mientras quede algo: el SID del juez no pasa a otro contenedor (el de un
      // delphi_test) con acceso a ella (A1 del revisor de la 1.32.0) -; si no, con el
      // suyo nuevo, con ventanas (el ayudante las crea aunque no se vean)
      if Juez <> nil then
      begin
        Etapa := NuevaCarpetaDescarga(Juez.Casa);
        Err := AbreEtapaEn(Juez.AC, Etapa);
      end
      else
      begin
        Etapa := NuevaCarpetaEnCasa(CAPTURE_SUB_DESIGNER);
        Err := AbreEtapa(Etapa, True, AC);
      end;
      if Err <> 0 then
        Exit(MsgFmt(SR_DESIGNER_SIN_CONTENEDOR_FMT, [IntToHex(Err, 8) + ' ' + SysErrorMessage(Err)]));
      // el conversor (V71) no carga el form: ningun literal suyo se resuelve, y
      // juzgarlos leeria la copia por TStyleDoc, que de un binario le pregunta a
      // el mismo - medido con el mutante: una recursion de cientos de carpetas de
      // descarga hasta el plazo
      if APeticion.Convierte = '' then
        Result := LiteralesDeRenderDenegados(APeticion, Etapa, Junto);
      if Result <> '' then
        Exit;
      MsEtapa := Reloj.ElapsedMilliseconds;
      var Pet := APeticion;
      Pet.Path := CopiaLoQueLee(APeticion, Etapa, Junto);
      MsCopia := Reloj.ElapsedMilliseconds;
      Pet.Carpeta := '';
      Pet.RaizBds := PrefijoSinBarra(DiscoverRadStudio.RootDir);
      Pet.FicheroPaquetes := TPath.Combine(Etapa, 'paquetes.lst');
      // en UTF-8 CON su BOM (el TStringList del ayudante sin BOM lee ANSI), por
      // EL escritor de un texto nuestro: el BOM se ponia a mano (WHEN SEEN de F1
      // de la 1.29). No estricto, como el GetBytes que habia
      EscribeTexto(Pet.FicheroPaquetes, string.Join(#13#10, Paquetes), ltTemporal, ekUtf8Bom, False);
      if APeticion.Salida <> '' then
        Pet.Salida := TPath.Combine(Etapa, TPath.GetFileName(APeticion.Salida));
      // un estilo por fichero, ya por su puerta: lo que no se ve tampoco se lee
      if EsRutaAbsoluta(APeticion.Estilo) then
      begin
        // en una carpeta SUYA de la etapa: en la raiz, con el nombre que elige el
        // agente y escrito el ultimo, pisaba lo que el servidor ya habia puesto -la
        // lista de paquetes que carga el ayudante ("packages 0/6104" con un estilo
        // llamado paquetes.lst, medido el 17-dic-2026) o la copia ya juzgada del
        // form- (revisor de render de la 1.35)
        Pet.Estilo := TPath.Combine(TPath.Combine(Etapa, 'estilo'), TPath.GetFileName(APeticion.Estilo));
        CrearCarpeta(TPath.GetDirectoryName(Pet.Estilo));
        EscribeBytes(Pet.Estilo, LeeBytes(APeticion.Estilo, LUGARES_DEL_MOTOR), ltTemporal);
      end;
      if Juez <> nil then
      begin
        // los MISMOS argumentos (ArgumentosDeRender), en una linea: un array JSON
        var Args: TArray<TArgDeRender>;
        Result := ArgumentosDeRender(Pet, Args);
        if Result <> '' then
          Exit;
        var Lista := TJSONArray.Create;
        var Linea: string;
        try
          for var A in Args do
            Lista.Add(A.Texto);
          Linea := Lista.ToJSON;
        finally
          Lista.Free;
        end;
        Pedido := True;
        var Contesto := Juez.Proceso.Pide(Linea, FR_END, PlazoDeRender(APeticion), ASalida, ACodigo, AVencido);
        // muerto sin decir nada de ESTA peticion (se fue estando libre, o al leerla):
        // no es su respuesta; otra vez, con el de una vez
        if not Contesto and (ASalida.Trim = '') and not AVencido then
        begin
          Reintenta := True;
          Exit;
        end;
        var Dijo := LeeRespuestaDeRender(ASalida);
        ApuntaLosPaquetes(Juez, APeticion, Dijo);
        // sirve si contesto entero, no dijo que quedo tocado (RECYCLE=, una excepcion
        // del procesador) y dijo que paquetes lleva (PACKAGES=: uno que fallo antes de
        // decirlo pudo cargarlos y seguiria de virgen; A4 del revisor de la 1.32.0): un
        // codigo 1 es una respuesta normal (el lector no cargo todo), y por ese
        // criterio un form que lo da siempre arrancaba un juez nuevo en cada juicio,
        // mas lento que el de una vez (medido en un frame de 70 KB)
        SirveElJuez := Contesto and not Dijo.Reciclar and Dijo.DijoPaquetes;
      end
      else
      begin
        Result := ComponeOrdenDeRender(ExeEnCaja, Pet, Orden);
        if Result <> '' then
          Exit;
        ASalida := CorreAyudante(Orden, Etapa, AC, PathHijo, PlazoDeRender(APeticion), ACodigo, AVencido);
      end;
      TLogger.Info(MsgFmt(SL_RENDER_TIEMPOS_FMT, [TPath.GetFileName(AExe) + (if Juez <> nil then ' (live)' else ''),
        TPath.GetFileName(APeticion.Path), MsEtapa - MsCaja, MsCaja, MsCopia - MsEtapa,
        Reloj.ElapsedMilliseconds - MsCopia, Integer(ACodigo),
        (if Juez <> nil then Juez.Proceso.Peticiones else 1)]));
      Origen := CarpetaDelFormDeVerdad(APeticion);
      // un lejano vuelve a su carpeta, no a la del form: CambioEnLoLeido lo relee
      for var L in APeticion.Lejanos do
      begin
        ASalida := StringReplace(ASalida, TPath.Combine(Etapa, TPath.GetFileName(L)), L, [rfReplaceAll, rfIgnoreCase]);
        var Unidad := UnidadDeDesigner(L);
        ASalida := StringReplace(ASalida, TPath.Combine(Etapa, TPath.GetFileName(Unidad)), Unidad, [rfReplaceAll, rfIgnoreCase]);
      end;
      ASalida := StringReplace(ASalida, Etapa, Origen, [rfReplaceAll, rfIgnoreCase]);
      // un paquete o un componente que nombre su ruta: su nombre lleva la huella,
      // ningun texto de un form la trae
      ASalida := StringReplace(ASalida, Caja, '(packages)', [rfReplaceAll, rfIgnoreCase]);
      if (APeticion.Salida <> '') and TFile.Exists(Pet.Salida) then
        ColocaProducto(Pet.Salida, APeticion.Salida, ltTemporal);
    except
      // sin Job no corre: fail-closed, y no es cosa de delphi_test
      on E: ETestNoConfinado do
        Result := MsgFmt(SR_DESIGNER_SIN_CONTENEDOR_FMT, [SinNuestraCasa(E.Message)]);
      on E: Exception do
        Result := MsgFmt(SR_DESIGNER_RENDER_NO_ARRANCA_FMT, [TPath.GetFileName(AExe), SinNuestraCasa(E.Message)]);
    end;
  finally
    try
      if Caja <> '' then
        SueltaCaja(Caja);
    finally
      // la etapa, recuperada (una carpeta que dejo cerrada el codigo de un paquete) y
      // borrada, aunque soltar la caja lance: con ella va el puesto del contenedor;
      // limpiar no tumba la respuesta: la purga del arranque se la lleva. La de un
      // juez vivo, sola: su contenedor sigue, y el juez vuelve libre o se apaga
      if Juez <> nil then
      begin
        CierraEtapaEn(Etapa);
        SueltaJuezVivo(Juez, (not Pedido) or SirveElJuez);
      end
      else
        CierraEtapa(AC, Etapa);
    end;
  end;
  if Reintenta then
    Result := CorreEnSuContenedor(APeticion, AExe, ASalida, ACodigo, AVencido, True);
end;

{ El ancestro de la clase raiz de AForm como lo escribe su unidad (el nombre
  simple; '' si no se lee o desciende de TObject): EL lector de las
  declaraciones (AnotaAncestros, el de check-binding), por la puerta de leer. }
function AncestroDelForm(const AForm: TFormDelProyecto): string;
begin
  Result := '';
  try
    var U := LeeFuentePascal(LeeTexto(UnidadDeDesigner(AForm.Designer), [ltJaula]));
    try
      // el mismo que el renderizador (AncestroDeClase): C30 de la 1.28
      Result := AncestroSimple(U, AForm.Clase);
    finally
      U.Free;
    end;
  except
    // lo que no se lee no se sigue
    Result := '';
  end;
end;

{ Los forms del proyecto de APeticion, fuera de la carpeta que el ayudante ve, cuya
  raiz es de una de AClases (lo que dijo que le faltaba: un ancestro o un frame)
  o de un ancestro de esas, por la cadena entera: de cada form encontrado, el de
  su ancestro, si el proyecto lo tiene (AncestroDelForm). Era una vuelta del
  ayudante por eslabon, con tope de tres, y una cadena de cuatro en otras
  carpetas se quedaba a medias (los ejemplos de FireDAC y de Skia4Delphi, 1.27). El
  ayudante sigue siendo el juez: lo que se traiga y no entre, lo dice.
  El proyecto, el .dpr o .dpk que lista la unidad del form (ProjectsUsingUnit),
  porque ahi dcc encuentra esas unidades; a cuales llega lo dice FormsDeLasClases.
  Nunca lanza: sin proyecto, el form sigue a medias y lo dice. }
function FormsLejanos(const APeticion: TPeticionRender; const AClases: TArray<string>): TArray<string>;
var
  Lejanos, Halladas: TArray<string>;
begin
  Result := [];
  Lejanos := [];
  Halladas := [];
  if Length(AClases) = 0 then
    Exit;
  try
    var Form := FormDeVerdad(APeticion);
    var Carpeta := TPath.GetDirectoryName(Form);
    // proyecto a proyecto, los de al lado primero, hasta tener las que pidio el ayudante
    VisitaProyectosDeLaUnidad(UnidadDeDesigner(Form),
    function(P: string): Boolean
    begin
      var Vistas: TArray<string> := [];
      var Pendientes := AClases;
      while Length(Pendientes) > 0 do
      begin
        Vistas := Vistas + Pendientes;
        var Siguientes: TArray<string> := [];
        for var F in FormsDeLasClases(P, Pendientes, ExtractFileExt(Form)) do
        begin
          Halladas := Halladas + [F.Clase];
          if not SameFileName(TPath.GetDirectoryName(F.Designer), Carpeta) and not RutaEnLista(F.Designer, Lejanos) then
            Lejanos := Lejanos + [F.Designer];
          // tambien desde uno de la carpeta del form: su ancestro puede no estarlo
          var Ancestro := AncestroDelForm(F);
          if (Ancestro <> '') and (IndexText(Ancestro, Vistas) < 0) and (IndexText(Ancestro, Siguientes) < 0) then
            Siguientes := Siguientes + [Ancestro];
        end;
        Pendientes := Siguientes;
      end;
      Result := False;
      for var C in AClases do
        if IndexText(C, Halladas) < 0 then
          Result := True;
    end);
  except
    // lo que no se lee no se trae
  end;
  Result := Lejanos;
end;

const
  // el cajon de la memoria de la llamada (Lsp.MemoriaDeLaLlamada): los lejanos que
  // necesito un form (ClaveDeRuta del de verdad) en la llamada en curso. Nunca entre
  // llamadas: lo que una sesion lee no lo lee otra
  CAJON_LEJANOS = 'FormRender.lejanos';

function LejanosRecordados(const AForm: string): TArray<string>;
begin
  if not RecordadoEnLaLlamada(CAJON_LEJANOS, AForm, Result) then
    Result := nil;
end;

procedure RecuerdaLejanos(const AForm: string; const ALejanos: TArray<string>);
begin
  RecuerdaEnLaLlamada(CAJON_LEJANOS, AForm, ALejanos);
end;

const
  // ...y si necesito sus hermanos (ConHermanos), en el mismo cajon de la llamada: una
  // escritura juzga el form varias veces, y cada una pagaba la vuelta sin ellos
  CAJON_HERMANOS = 'FormRender.hermanos';

function HermanosRecordados(const AForm: string): Boolean;
var
  Nada: TArray<string>;
begin
  Result := RecordadoEnLaLlamada(CAJON_HERMANOS, AForm, Nada);
end;

procedure RecuerdaHermanos(const AForm: string);
begin
  RecuerdaEnLaLlamada(CAJON_HERMANOS, AForm, [AForm]);
end;

const
  // los forms cuya propuesta no pudo cargar el lector del IDE en esta llamada (JuezDelIde)
  CAJON_NO_CARGO = 'FormRender.noCargo';

function ElLectorNoPudo(const AForm: string): Boolean;
var
  Nada: TArray<string>;
begin
  Result := RecordadoEnLaLlamada(CAJON_NO_CARGO, ClaveDeRuta(AForm), Nada);
end;

function CorreRender(const APeticion: TPeticionRender): TRespuestaRender;
var
  Exe, Nombre, Salida, Fallo: string;
  Codigo: Cardinal;
  Reloj: TStopwatch;
  Pet: TPeticionRender;
  Vencido: Boolean;

  function Salio(const AR: TRespuestaRender): Boolean;
  begin
    Result := (Codigo = FR_RC_OK) and (AR.Error = '') and not AR.NoCarga and
      (if APeticion.Escribe then Length(AR.Escrito) > 0 else HayLoQueSePidio(APeticion));
  end;

  // el fallo del ayudante con su por que: no dibujo el form o, con --convert,
  // no lo convirtio (V71: ahi el form es una copia nuestra, y se nombra el
  // ayudante); uno que ya lleva etiqueta sale tal cual
  function FalloDelAyudante(const APorQue: string): string;
  begin
    if APeticion.Convierte <> '' then
      Result := MsgEnvuelve(SR_DSGN_CONVERSOR_FALLO_FMT, SinNuestraCasa(APorQue), [Nombre, SinNuestraCasa(APorQue)])
    else
      Result := MsgEnvuelve(SR_DESIGNER_RENDER_FALLO_FMT, APorQue, [TPath.GetFileName(APeticion.Path), APorQue]);
  end;

  // lo que queda del plazo de la llamada no llega a lo que tardo la vuelta que empezo en
  // AInicio (la siguiente lleva mas): otra arrancaria con milisegundos, su vigia la pararia al
  // momento y ese fallo seria la respuesta entera (Z4#6 de la 1.35). La pregunta de las dos
  // vueltas que hay: la de lo que falto y el reintento sin lo recordado (L3 del revisor de
  // correccion de la 1.35: este no la hacia)
  function SinTiempoParaOtra(AInicio: Int64): Boolean;
  begin
    Result := Reloj.ElapsedMilliseconds + (Reloj.ElapsedMilliseconds - AInicio) >= PlazoDeRender(APeticion);
  end;

begin
  Result := Default(TRespuestaRender);
  Exe := FormRenderExe(APeticion.Framework, Nombre);
  if Exe = '' then
  begin
    Result.Fallo := MsgFmt(SR_DESIGNER_SIN_RENDER_FMT, [Nombre]);
    Exit;
  end;
  Reloj := TStopwatch.StartNew;
  Pet := APeticion;
  // lo que este form necesito de lejos en esta llamada, ya en la primera vuelta: cada
  // juicio de una edicion de un form con frames en otra carpeta corria dos ayudantes,
  // uno sin ellos y otro con ellos (medido el 7-dic-2026: 24 vueltas en un insert de 4
  // items en un form FMX de 180 KB, 12 juicios). Si con ello no sale, otra vez sin ello
  var Clave := ClaveDeRuta(FormDeVerdad(APeticion));
  var Recordados: TArray<string> := [];
  if APeticion.Convierte = '' then
    for var F in LejanosRecordados(Clave) do
      // uno que ya no esta o no se lee (otra llamada lo movio o lo borro a mitad de
      // esta) no va: su copia fallaba entera en vez de la vuelta sin el (A6 del revisor
      // de la 1.32.0). La pregunta de quien no escribe, por la puerta de leer
      if not RutaEnLista(F, Pet.Lejanos) and ExisteYSeLee(F) then
        Recordados := Recordados + [F];
  Pet.Lejanos := Pet.Lejanos + Recordados;
  // ...y sus hermanos, si ya le hicieron falta en esta llamada (D4 de la 1.35)
  var HermanosDeMemoria := (APeticion.Convierte = '') and not APeticion.ConHermanos and HermanosRecordados(Clave);
  if HermanosDeMemoria then
    Pet.ConHermanos := True;
  var HermanosDeLaBuena := False;
  var TrajoHermanos := False;
  var Buena := Default(TRespuestaRender);
  var HayBuena := False;
  var CodigoBueno: Cardinal := 0;
  var LejanosDeLaBuena: TArray<string> := [];
  var LoTraido: TArray<string> := [];
  // cada vuelta es un ayudante entero con lo que le falto la anterior (la cadena
  // de ancestros entera la trae FormsLejanos de una vez; otra vuelta es para lo
  // que solo el ayudante descubre, un frame de un form traido). Sin tope de
  // vueltas: era 3, y no media nada; las acotan el plazo de la llamada y que no
  // quede nada nuevo que traer (cada vuelta trae al menos un form del proyecto)
  var Vuelta := 0;
  while True do
  begin
    // cada vuelta, con lo que QUEDA del plazo de la llamada: con el entero, las
    // vueltas por lo lejano costaban hasta el doble (forma 7 de la 1.26)
    if Vuelta > 0 then
      Pet.PlazoMs := Max(1, PlazoDeRender(APeticion) - Integer(Reloj.ElapsedMilliseconds));
    var InicioVuelta := Reloj.ElapsedMilliseconds;
    Fallo := CorreEnSuContenedor(Pet, Exe, Salida, Codigo, Vencido);
    if Fallo <> '' then
    begin
      // la negativa es la respuesta ENTERA: en una vuelta posterior (lo traido: un lejano, los
      // hermanos) salia con lo de la anterior, y su SinLeer hacia decir al lint "falta su
      // ancestro" en vez del literal de fuera que la nego (D4 de la 1.35, medido con una vista)
      Result := Default(TRespuestaRender);
      Result.Fallo := Fallo;
      Exit;
    end;
    Result := LeeRespuestaDeRender(Salida);
    // un ayudante de otra version: lo que diga se leeria mal y sin ruido, y salia
    // como un paquete que fallo (DSGN-061). Uno que murio sin decir nada o con un
    // codigo que no es de los suyos no es eso, y sigue por su rama
    if DijoOtraVersion(Result.Protocolo, FR_PROTOCOLO_VERSION, Salida, Codigo, FR_RC_TIMEOUT, Vencido) then
    begin
      var Dijo := ONinguno(Result.Protocolo);
      Result := Default(TRespuestaRender);
      Result.Fallo := MsgFmt(SR_DESIGNER_RENDER_OTRA_VERSION_FMT, [Nombre, Dijo, FR_PROTOCOLO_VERSION]);
      Exit;
    end;
    // lo puesto que no se deja poner sobre el form cargado (un evento: NoPuestas) no lo arregla otra vuelta sin lo
    // recordado: quien lo pidio lo da en el texto y vuelve a preguntar. Eran dos ayudantes de mas por cada tanda con
    // un OnClick (1.38, medido)
    if ((Length(Recordados) > 0) or HermanosDeMemoria) and (Length(Result.NoPuestas) > 0) then
      Break;
    // con lo recordado no salio: la vuelta otra vez sin ello, como si no se recordara
    if ((Length(Recordados) > 0) or HermanosDeMemoria) and not Salio(Result) and
       not SinTiempoParaOtra(InicioVuelta) then
    begin
      Pet.Lejanos := APeticion.Lejanos;
      Pet.ConHermanos := APeticion.ConHermanos;
      Recordados := [];
      HermanosDeMemoria := False;
      Inc(Vuelta);
      Continue;
    end;
    Recordados := [];
    HermanosDeMemoria := False;
    // lo que se trajo hizo fallar al ayudante: el form a medias que ya salio es mejor
    // respuesta que un fallo, y dice que no entro. Para DIBUJAR: el juez de lo que guarda el
    // IDE (Escribe) se queda con el fallo, porque el IDE carga el form CON su ancestro o su
    // frame, y a medias el set se juzgaba sin el y se escribia sin decirlo (O3 de
    // test_lector_otro_fichero_128 en la regresion de la 1.35: DSGN-159 "ya no cargaba")
    if HayBuena and not Salio(Result) then
    begin
      if APeticion.Escribe then
        Break;
      Result := Buena;
      Codigo := CodigoBueno;
      Vencido := False;
      if Length(LoTraido) > 0 then
        Result.Avisos := Result.Avisos + [MsgFmt(SN_DESIGNER_LEJANO_NO_ENTRO_FMT, [string.Join(', ', LoTraido)])];
      if TrajoHermanos then
        Result.Avisos := Result.Avisos + [MsgFmt(SN_DESIGNER_HERMANOS_NO_ENTRARON_FMT, [ExtractFileExt(APeticion.Path)])];
      Break;
    end;
    if Salio(Result) then
    begin
      Buena := Result;
      HayBuena := True;
      CodigoBueno := Codigo;
      LejanosDeLaBuena := Pet.Lejanos;
      HermanosDeLaBuena := Pet.ConHermanos;
    end;
    // lo que le falto y el proyecto tiene en otra carpeta: otra vuelta con ello, si
    // queda tiempo: el plazo es de la llamada y no de cada vuelta. Y si lo que queda no
    // llega a lo que tardo ESTA vuelta (la siguiente lleva mas), tampoco: arrancaba con
    // milisegundos, su vigia la paraba al momento y ese fallo era la respuesta entera,
    // sin el dibujo de esta (Z4#6 de la 1.35; con D4 y c00ab268 un juicio de escritura
    // se quedaba con el)
    if (APeticion.Convierte <> '') or SinTiempoParaOtra(InicioVuelta) then
      Break;
    // ...y, si le falto una clase o no salio, y aun no los tenia, los forms de su carpeta: la
    // primera vuelta va sin ellos (D4 de la 1.35); con ellos, es la vuelta de siempre. "No salio"
    // tambien: una VISTA FMX sin su maestro (un hermano, por su nombre) no la dice el lector como
    // una clase que falta sino como un form que no carga, y el lint decia "falta su ancestro" en vez
    // del literal de fuera de su maestro (medido con un ejemplo de los Samples)
    var Falta := Result.SinLeer + Result.Sustituidas;
    // (y si los hay: sin ninguno, la vuelta era la misma que la primera)
    var ConEllos := ((Length(Falta) > 0) or not Salio(Result)) and not Pet.ConHermanos and
      (Length(HermanosDelForm(APeticion)) > 0);
    var Nuevos: TArray<string> := [];
    for var F in FormsLejanos(APeticion, Falta) do
      if not RutaEnLista(F, Pet.Lejanos) then
        Nuevos := Nuevos + [F];
    if (Length(Nuevos) = 0) and not ConEllos then
      Break;
    Pet.Lejanos := Pet.Lejanos + Nuevos;
    if ConEllos then
      Pet.ConHermanos := True;
    TrajoHermanos := ConEllos;
    LoTraido := [];
    for var F in Nuevos do
      LoTraido := LoTraido + [TPath.GetFileName(F)];
    Inc(Vuelta);
  end;
  // ...y lo que necesito la que salio, para el siguiente juicio de este form en la llamada
  if HayBuena and (APeticion.Convierte = '') then
  begin
    var Suyos: TArray<string> := [];
    for var F in LejanosDeLaBuena do
      if not RutaEnLista(F, APeticion.Lejanos) then
        Suyos := Suyos + [F];
    RecuerdaLejanos(Clave, Suyos);
    if HermanosDeLaBuena and not APeticion.ConHermanos then
      RecuerdaHermanos(Clave);
  end;
  Result.Codigo := Codigo;
  Result.Vencida := Vencido or (Codigo = FR_RC_TIMEOUT);
  Result.MsTotal := Reloj.ElapsedMilliseconds;
  if (Codigo = FR_RC_OK) and (Result.Error = '') and
     (if APeticion.Escribe then Length(Result.Escrito) > 0 else HayLoQueSePidio(APeticion)) then
    Exit;
  // (no por Salio: un NOTLOADED con codigo bueno y sin imagen sale por su rama)
  // el LECTOR no cargo el form (NOTLOADED=): es el fichero, y se dice con lo
  // que dijo y su linea. Salia como DSGN-061 INTERNAL, y con un valor que el
  // Ignore se saltaba, solo "Stream read error" (DSGN-061 de la 1.20, Hermes)
  if Result.NoCarga then
  begin
    // con --convert, lo que no se convirtio es el contenido: lo dice quien la
    // pidio, con la clase, el mensaje y la linea (ConversionDelIde)
    if APeticion.Convierte <> '' then
      Exit;
    var Doc: TStyleDoc := nil;
    try
      try
        // la propuesta del juez, por su lugar (como la pasada de los literales)
        Doc := DocDelFormDeLaPeticion(APeticion.Path, APeticion.Carpeta <> '');
      except
        Doc := nil; // sin lineas: lo que dijo el lector, tal cual
      end;
      // el form de verdad: el del juez es una propuesta escrita en otra
      // carpeta, y su .pas (lo que publica el usuario) esta en Carpeta
      var Form := FormDeVerdad(APeticion);
      // (lo de la raiz que el lector no ve no va en la lista; el error que lo
      // paro, si)
      var NoVista: string;
      Result.Fallo := MsgFmt(SR_DESIGNER_NO_CARGA_FMT, [TPath.GetFileName(APeticion.Path),
        #10 + string.Join(#10, LoQueNoCargo(Result, Doc, Form, NoVista))]);
    finally
      Doc.Free;
    end;
  end
  else if (APeticion.Convierte <> '') and (Vencido or (Codigo = FR_RC_TIMEOUT)) then
    // el conversor no carga el form: "algo del form espera" no es su causa (V102),
    // tampoco cuando lo para su propio vigia (RENDER-007)
    Result.Fallo := FalloDelAyudante(MsgFmt(SF_DSGN_CONVERSOR_TIEMPO_FMT,
      [(if Vencido then PlazoDeRender(APeticion) else VigiaDelAyudante(PlazoDeRender(APeticion))) div 1000]))
  else if Result.Error <> '' then
    // con etiqueta (un estado que no existe, el vigia) sale tal cual
    Result.Fallo := FalloDelAyudante(Result.Error)
  else if (Codigo = STATUS_DLL_NOT_FOUND_) or (Codigo = STATUS_ENTRYPOINT_NOT_FOUND_) or
    (Codigo = STATUS_INVALID_IMAGE_FORMAT_) then
    Result.Fallo := MsgFmt(SR_DESIGNER_RENDER_SIN_BPL_FMT, [Nombre, Round(CompilerVersion * 10), Codigo])
  else if Vencido and (Result.Fase = FR_FASE_PAQUETES) then
    // lo paramos nosotros mientras cargaba los paquetes del IDE: no es el form
    Result.Fallo := MsgFmt(SR_DESIGNER_RENDER_PAQUETES_TIEMPO_FMT, [Nombre, PlazoDeRender(APeticion) div 1000])
  else if Vencido then
    Result.Fallo := MsgFmt(SR_DESIGNER_RENDER_TIEMPO_FMT, [Nombre, PlazoDeRender(APeticion) div 1000])
  else
    Result.Fallo := FalloDelAyudante(MsgFmt(SF_DESIGNER_RENDER_SIN_RESPUESTA_FMT,
      [Codigo, PrincipioDeTexto(Salida.Trim, 300)]));
end;

function PeticionDeRender(const APath, AFramework: string): TPeticionRender;
begin
  Result := Default(TPeticionRender);
  Result.Framework := AFramework;
  if Result.Framework = '' then
    Result.Framework := MarcoDe(EsDesignerFmx(APath));
  Result.Path := APath;
  var Rad := DiscoverRadStudio;
  Result.Bds := Rad.Version;
  // ...y el sufijo de sus paquetes, medido (Lsp.Discovery.SufijoDelCompilador):
  // el ayudante lo deducia del numero de Bds (F1-2 de la 1.29)
  Result.SufijoBpl := Rad.SufijoCompilador;
  // form o frame lo dice EL lector de clases (RaizParaElRender): el ayudante
  // lo adivinaba con su regex. Sin .pas legible, o sin saberlo, que mire el
  var Pas := UnidadDeDesigner(APath);
  if ExisteYSeLee(Pas) then
    Result.Raiz := RaizParaElRender(APath);
end;

function ConversionDelIde(const ABytes: TArray<Byte>; AATexto: Boolean; out ASalida: TArray<Byte>;
  out AClase, AMensaje: string; out ALinea: Integer): string;
var
  Pet: TPeticionRender;
  Dir: string;
  R: TRespuestaRender;
begin
  Result := '';
  ASalida := nil;
  AClase := '';
  AMensaje := '';
  ALinea := 0;
  // una carpeta de descarga de ESTA llamada en el temporal del servidor (EL
  // nombrador, como la propuesta del juez): los bytes los da quien llama, ya
  // leidos por su puerta, y el ayudante solo ve esta copia
  Dir := NuevaCarpetaEnCasa(CAPTURE_SUB_DESIGNER);
  try
    try
      CrearCarpeta(Dir);
      // la peticion por SU nombrador (PeticionDeRender): compuesta a mano iba sin
      // la version del IDE, y DSGN-063 salia sin ella (V102 de la 1.23.1). El
      // conversor es la RTL de 32 bits, la misma en los dos ayudantes; junto a
      // la copia no hay .pas que leer
      Pet := PeticionDeRender(TPath.Combine(Dir, 'form.dfm'), MARCO_VCL);
      Pet.Salida := TPath.Combine(Dir, 'convertido');
      Pet.Convierte := (if AATexto then FR_CONVIERTE_TEXTO else FR_CONVIERTE_BINARIO);
      EscribeBytes(Pet.Path, ABytes, ltTemporal);
      R := CorreRender(Pet);
      if R.NoCarga then
      begin
        AClase := R.ClaseDeLaParada;
        AMensaje := R.Parada.Texto;
        ALinea := R.LineaDeLaParada;
        Exit;
      end;
      if R.Fallo <> '' then
        Exit(R.Fallo);
      ASalida := LeeBytes(Pet.Salida, [ltTemporal]);
    except
      on E: Exception do
        Result := MsgExcepcion(E.ClassName, E.Message);
    end;
  finally
    try
      BorraArbol(Dir); // SIEMPRE, sin cruzar enlaces: ver Lsp.Guard
    except
      // limpiar no puede tumbar la respuesta
    end;
  end;
end;

threadvar
  // el ADesde de la llamada de este hilo en la que una carga del form agoto su tope (JuezDelIde); 0, ninguna
  GCargaAgotada: UInt64;

function EmpiezaLaEspera: UInt64;
begin
  Result := GetTickCount64;
end;

const
  // una carga normal del form son 1 a 3 s, y 9,4 la primera con la cache de disco fria (RENDER_TIEMPO_MS, abajo)
  MINIMO_PARA_JUZGAR_MS = 10000;
  // una espera mas corta no le quita a nadie el tiempo de juzgarse
  COLA_QUE_SE_DICE_MS = 5000;

{ Lo que se le dice a la edicion de AQue que se quedo sin el tiempo de su cliente (AEspera): que fue su turno de
  escribir (DSGN-290) si sin esperarlo habria tenido mas - todo su plazo, o la carga entera que no le dieron -; si no,
  lo que tardo en juzgarse (DSGN-185). Un form que se cuelga al cargar gasta una carga entera, espere o no }
function EdicionSinTiempo(ADesde: UInt64; const AQue: string; AEspera: Integer): string;
begin
  var Cola := EsperoSuTurno(ADesde);
  var Suyo := LlevaConLoSuyo(ADesde);
  var LeTocaba := (if GCargaAgotada = ADesde then Min(AEspera, RENDER_TIEMPO_MS - MARGEN_DEL_VIGIA_MS) else AEspera);
  if (Cola >= COLA_QUE_SE_DICE_MS) and (Suyo < LeTocaba) then
    Result := MsgFmt(SR_DESIGNER_ESPERO_SU_TURNO_FMT, [AQue, Cola div 1000])
  else
    Result := MsgFmt(SR_DESIGNER_JUEZ_TARDO_FMT, [AQue, Suyo div 1000]);
end;

function PlazoDelCliente(ADesde: UInt64; const AFmt, AQue: string; out AQuedaMs: Integer): string;
begin
  Result := '';
  AQuedaMs := 0;
  if ADesde = 0 then
    Exit;
  var Pasado := GetTickCount64 - ADesde;
  var Espera := EsperaDelCliente(ESPERA_DEL_CLIENTE_MS);
  if (Pasado >= UInt64(Espera)) or (GCargaAgotada = ADesde) then
    if EsMsg(AFmt, SR_DESIGNER_JUEZ_TARDO_FMT) then
      Exit(EdicionSinTiempo(ADesde, AQue, Espera))
    else
      Exit(MsgFmt(AFmt, [AQue, Pasado div 1000]));
  AQuedaMs := Integer(UInt64(Espera) - Pasado);
end;

function LlevaConLoSuyo(ADesde: UInt64): Int64;
begin
  Result := Max(Int64(0), Int64(GetTickCount64 - ADesde) - EsperoSuTurno(ADesde));
end;

function EsperoDemasiado(ADesde: UInt64; const AQue: string): string;
begin
  Result := '';
  var Espera := EsperaDelCliente(ESPERA_DEL_CLIENTE_MS);
  if (ADesde <> 0) and (EsperoSuTurno(ADesde) >= COLA_QUE_SE_DICE_MS) and
     (GetTickCount64 - ADesde > UInt64(Espera - MINIMO_PARA_JUZGAR_MS)) then
    Result := EdicionSinTiempo(ADesde, AQue, Espera);
end;

{ La propuesta ATexto para APath, escrita en una carpeta de descarga de ESTA
  llamada y cargada por el ayudante de su framework en modo juez (--writeback:
  el form como lo carga el designer, sin pintar): lo que contesto, con Fallo
  si ni se pudo escribir. La carpeta se borra siempre. EL juez de
  ComoLoEscribeElIde y de LoQueNoCargaElIde. Con ADesde, el de la llamada que
  espera: tiene lo que le queda al cliente (PlazoDelCliente), y su vigia salta
  al acabarse (el servidor lo para MARGEN_DEL_VIGIA_MS despues, si ni el
  contesta); sin tiempo, ni se lanza y Fallo lo dice (PlazoDelCliente): DSGN-188
  con AYaEscrito (lo juzgado ya esta escrito, o es un lint), DSGN-185 sin el (una
  edicion que no se escribe). Tenia el plazo de un preview: uno colgado contestaba a los
  75 s, con el cliente rendido al minuto, y el segundo juez de la misma edicion
  otros 75 (R4 del revisor del paisaje de la 1.27, medido). UNA carga nunca tiene mas que la de un
  preview: con los cuatro minutos de una llamada con latidos (EsperaDelCliente), un form que espera al
  cargar los gastaba enteros en decirlo. }
function JuezDelIde(const APath, ATexto, AEnc: string; const AComponente: string = '';
  const ASoltado: string = ''; const AUnidad: string = ''; ADesde: UInt64 = 0;
  AYaEscrito: Boolean = False; const APuestas: TArray<string> = nil;
  const ANuevo: string = ''; APreguntaEditores: Boolean = False;
  const APropsDelTexto: TArray<string> = nil; const AQuitado: string = '';
  ACajas: Boolean = False; AOrdenes: Boolean = False; const AOtros: TArray<string> = nil;
  const ANuevos: TArray<string> = nil; const ASoltados: TArray<string> = nil;
  const ASinSitio: TArray<string> = nil): TRespuestaRender;
var
  Pet: TPeticionRender;
  Dir, Cand: string;
  Plazo: Integer;
begin
  Result := Default(TRespuestaRender);
  if AYaEscrito then
    Result.Fallo := PlazoDelCliente(ADesde, SR_DSGN_JUEZ_SIN_TIEMPO_FMT, TPath.GetFileName(APath), Plazo)
  else
    Result.Fallo := PlazoDelCliente(ADesde, SR_DESIGNER_JUEZ_TARDO_FMT, TPath.GetFileName(APath), Plazo);
  if Result.Fallo <> '' then
  begin
    Result.Codigo := FR_RC_TIMEOUT;
    Exit;
  end;
  // con los editores (todos los paquetes del IDE), la mitad de lo que queda: si no
  // contesta, el juicio sin ellos tiene la otra mitad (revisor de la 1.32.0)
  if APreguntaEditores and (Plazo > 0) then
    Plazo := Plazo div 2;
  // sin llamada que espere, 0: el plazo de un preview
  if Plazo > 0 then
    Plazo := Min(Plazo + MARGEN_DEL_VIGIA_MS, RENDER_TIEMPO_MS);
  // una carpeta de descarga de ESTA llamada en el temporal del SERVIDOR (EL
  // nombrador: el guard del borrado la reconoce), con la propuesta bajo el
  // nombre del form de verdad: su .pas y sus hermanos los lee el ayudante de
  // la carpeta de APath (--folder). Es del servidor, no un entregable del
  // agente: en el __delphi-temp de la raiz la escritura pasaba por la puerta
  // del agente y el confinamiento la negaba (revisor 5 de la noche, M1)
  Dir := NuevaCarpetaEnCasa(CAPTURE_SUB_DESIGNER);
  try
    try
      CrearCarpeta(Dir);
      Cand := TPath.Combine(Dir, TPath.GetFileName(APath));
      // LAXO: es la copia que se le PREGUNTA al ayudante, no la escritura del
      // form - como ParserDeForm (Lsp.DesignerBin), "juzgar el parseo, no
      // escribir". En estricto, un sustituto suelto que ya estaba en un .dfm
      // UTF-16 tumbaba el juicio con EDIT-078 "nothing written" cuando el
      // escritor de verdad (PatchSaveText) si escribia (revisor propio de la
      // 1.18.1); lo NUEVO lo sigue negando ese escritor
      // ...en la codificacion en que la ESCRIBIRA ese escritor, no en la que se leyo: un form
      // recien creado es ASCII sin BOM, y con su primer nombre con acento se guarda en UTF-8 con BOM. En la de
      // antes el lector no lo leia, y DSGN-289 lo negaba (regresion de la 1.41.0; hasta la 1.40, sin juez)
      EscribeTexto(Cand, ATexto, ltTemporal, EncKindOf(EncDelFormAlEscribir(APath, AEnc, ATexto)), False);
      // la unidad como quedara (un insert anade su campo y su uses): el ayudante la
      // lee con su detector, asi que va en UTF-8 con BOM, quepa lo que quepa
      if AUnidad <> '' then
        EscribeTexto(TPath.Combine(Dir, TPath.GetFileName(UnidadDeDesigner(APath))), AUnidad, ltTemporal,
          ekUtf8Bom, False);
    except
      on E: Exception do
      begin
        Result.Fallo := MsgExcepcion(E.ClassName, E.Message);
        Exit;
      end;
    end;
    Pet := PeticionDeRender(APath, '');
    Pet.Path := Cand;
    Pet.Carpeta := TPath.GetDirectoryName(APath);
    // ACajas: donde queda cada control de la propuesta (BOX=), sin escribirla - el
    // ayudante que escribe sale sin cajas - (P6 de la 1.32.0, CajasDeLaPropuesta)
    Pet.Escribe := not ACajas;
    Pet.Cajas := ACajas;
    // ...y el orden del escritor de cada componente (el aplanado, P5 de la 1.32.0)
    Pet.Ordenes := AOrdenes;
    Pet.Componente := AComponente; // con el, tambien su orden (ORDER=)
    Pet.OtrosComponentes := AOtros; // ...y el de estos (una tanda de set: F2 de la 1.35)
    Pet.Soltado := ASoltado;
    Pet.Nuevo := ANuevo;
    Pet.Nuevos := ANuevos; // ...o los de una tanda de insert, con los que se sueltan (1.38)
    Pet.Soltados := ASoltados;
    Pet.SinSitio := ASinSitio;
    Pet.PreguntaEditores := APreguntaEditores;
    Pet.PropsDelTexto := APropsDelTexto;
    Pet.Quitado := AQuitado;
    // el grupo de clases de la unidad como quedara, por SU lector (Lsp.Pascal): el
    // ayudante solo distingue el neutro, y lo que viaja es la constante, no lo que
    // diga el .pas del agente (revisor de la 1.32.0)
    if APreguntaEditores and (AUnidad <> '') and SameText(GrupoDeClasesDe(AUnidad), FR_GRUPO_NEUTRO) then
      Pet.GrupoDeClases := FR_GRUPO_NEUTRO;
    Pet.Puestas := APuestas;
    Pet.PlazoMs := Plazo;
    if AUnidad <> '' then
      Pet.UnidadPropuesta := TPath.Combine(Dir, TPath.GetFileName(UnidadDeDesigner(APath)));
    Result := CorreRender(Pet);
    // el lector del IDE no pudo con lo propuesto (no que tardara, ni un --set que no se deja poner sobre el form cargado,
    // un evento: eso va en el texto): quien va a escribir lo pregunta
    if (Result.Error <> '') and not Result.Vencida and (Length(Result.NoPuestas) = 0) then
      RecuerdaEnLaLlamada(CAJON_NO_CARGO, ClaveDeRuta(APath), [Result.Error]);
    // agoto el tope de una carga: lo que quede de la llamada no se gasta en otra igual (con los editores no
    // cuenta: el juicio sin ellos puede contestar). La que VENCIO, no la que tardo: una de dos vueltas que contesta
    // rozando el tope dejaba sin juez los tres minutos que le quedaban a la llamada (revisor de la 1.38)
    if (Plazo > 0) and not APreguntaEditores and Result.Vencida then
      GCargaAgotada := ADesde;
    // lo que leyo de esa unidad fue la propuesta, no el disco: no cuenta como lectura
    // (CambioEnLoLeido compararia su huella con la unidad de verdad y negaria DSGN-144)
    if AUnidad <> '' then
    begin
      var Reales: TArray<TLeidoPorElJuez> := [];
      for var L in Result.Leidos do
        if not SameFileName(L.Ruta, UnidadDeDesigner(APath)) then
          Reales := Reales + [L];
      Result.Leidos := Reales;
    end;
  finally
    try
      BorraArbol(Dir); // SIEMPRE, sin cruzar enlaces: ver Lsp.Guard
    except
      // limpiar no puede tumbar la respuesta
    end;
  end;
end;

function ComoLoEscribeElIde(const APath, ATexto, AEnc: string; out AEscrito: string;
  out ASustituidas, AAvisos, ASinLeer: TArray<string>; out ALeidos: TArray<TLeidoPorElJuez>;
  out AError: string; out AParada: TIgnorada; const ASoltado: string;
  const AUnidad: string; ADesde: UInt64; const AQuitado: string): string;
begin
  AEscrito := '';
  ASustituidas := [];
  AAvisos := [];
  ASinLeer := [];
  ALeidos := [];
  var R := JuicioDeLaCarga(APath, ATexto, AEnc, ASoltado, AUnidad, ADesde, AQuitado);
  AError := R.Error;
  AParada := R.Parada;
  Result := R.Fallo;
  if Result <> '' then
    Exit;
  AEscrito := string.Join(#13#10, R.Escrito);
  ASustituidas := R.Sustituidas;
  AAvisos := R.Avisos;
  ASinLeer := R.SinLeer;
  ALeidos := R.Leidos;
end;

function JuicioDeLaCarga(const APath, ATexto, AEnc: string; const ASoltado: string;
  const AUnidad: string; ADesde: UInt64; const AQuitado: string; AOrdenes: Boolean;
  const ASinSitio: string): TRespuestaRender;
begin
  var SinSitio: TArray<string> := nil;
  if ASinSitio <> '' then
    SinSitio := [ASinSitio];
  Result := JuezDelIde(APath, ATexto, AEnc, '', ASoltado, AUnidad, ADesde, False, nil, '', False, nil, AQuitado,
    False, AOrdenes, nil, nil, nil, SinSitio);
  // el que se paro por tiempo (su vigia: RENDER-027, RENDER-007) no juzgo nada.
  // CargaLoPuesto lo tomaba por un juicio, juzgaba el form de antes y, si ese
  // cargaba ya con los paquetes revisados, negaba DSGN-158 un valor sano
  // (revisor del paisaje de la 1.26)
  if Result.Codigo = FR_RC_TIMEOUT then
    Result.Error := '';
  // un ciclo de frames no para al lector, que lo salta, y el form propuesto no se
  // cargaria nunca en el IDE: quien juzga una edicion lo tiene que ver
  for var I in Result.Ignoradas do
    if EsFrameCiclico(I) then
      Result.Parada := I;
end;

function CajasDeLaPropuesta(const APath, ATexto, AEnc: string; ADesde: UInt64): TRespuestaRender;
begin
  Result := JuezDelIde(APath, ATexto, AEnc, '', '', '', ADesde, False, nil, '', False, nil, '', True);
end;

function DelComponente(const ALista: TArray<TOrdenDelEscritor>; const ARuta: string): TArray<string>;
begin
  // la ruta como compara Pascal sus nombres (MismoIdentificador; F6 de la 1.33)
  for var Od in ALista do
    if MismoIdentificador(Od.Componente, ARuta) then
      Exit(Od.Props);
  Result := [];
end;

function OrdenDelEscritorDe(const ARespuesta: TRespuestaRender; const ARuta: string): TArray<string>;
begin
  Result := DelComponente(ARespuesta.Ordenes, ARuta);
end;

function NoAplicadoPor(const ARespuesta: TRespuestaRender): TNoAplicadoPorElJuez;
begin
  Result.Valores := ARespuesta.NoAplicados;
  Result.Ignoradas := ARespuesta.Ignoradas;
  Result.Sustituidas := ARespuesta.Sustituidas;
end;

function PropiedadesComoLasEscribeElIde(const APath, ATexto, AEnc, AComponente: string;
  ADesde: UInt64; const APuestas: TArray<string>; ANuevo: Boolean; const ASoltado: string;
  const AUnidad: string; APreguntaEditores: Boolean; const APropsDelTexto: TArray<string>;
  const AOtros: TArray<string>; const ASinSitio: string): TRespuestaRender;
begin
  Result := JuezDelIde(APath, ATexto, AEnc, AComponente, ASoltado, AUnidad, ADesde, False, APuestas,
    (if ANuevo then AComponente else ''), APreguntaEditores, APropsDelTexto, '', False, False, AOtros, nil, nil,
    [ASinSitio]);
end;

function SinSitioPedido(const ANuevo: string; AEnX, AEnY: Boolean): string;
begin
  Result := '';
  if AEnX or AEnY then
    Result := PuestaDeRuta(ANuevo + '.' + FR_SIN_SITIO, (if AEnX then FR_EJE_X else '') + (if AEnY then FR_EJE_Y else ''));
end;

function JuicioDeVariosNuevos(const APath, ATexto, AEnc: string; const ANuevos, ASoltados: TArray<string>;
  const AUnidad: string; ADesde: UInt64; const APuestas: TArray<string>; ASusPropiedades: Boolean;
  AConEditores: Boolean; const ASinSitio: TArray<string>): TRespuestaRender;
begin
  if ASusPropiedades then
    Result := JuezDelIde(APath, ATexto, AEnc, ANuevos[0], '', AUnidad, ADesde, False, APuestas, '', AConEditores, nil, '',
      False, False, Copy(ANuevos, 1, MaxInt), ANuevos, ASoltados, ASinSitio)
  else
    Result := JuezDelIde(APath, ATexto, AEnc, '', '', AUnidad, ADesde, False, APuestas, '', False, nil, '',
      False, False, nil, ANuevos, ASoltados);
end;

function ColoresSinAlfaDeForm(const APath, ATexto, AEnc, AAntes: string;
  out AColores: TArray<TColorSinAlfa>; ADesde: UInt64): Boolean;
var
  Doc, DocAntes, DocE: TStyleDoc;
begin
  AColores := [];
  Result := False;
  Doc := nil;
  DocAntes := nil;
  DocE := nil;
  try
    try
      Doc := TStyleDoc.DeTexto(ATexto);
      var Candidatos := CandidatosSinAlfa(Doc);
      // los que ya estaban (su componente, su propiedad y su valor) no los
      // trae la edicion, como la nota de los StyleLookup (V143)
      if (Length(Candidatos) > 0) and (AAntes <> '') then
      begin
        DocAntes := TStyleDoc.DeTexto(AAntes);
        Candidatos := TLoQueTraeLaEdicion.Filtra<TColorSinAlfa>(Candidatos, CandidatosSinAlfa(DocAntes),
          function(AC: TColorSinAlfa): string
          begin
            Result := SinMayusculas(AC.Componente + #0 + AC.Prop + #0 + AC.Valor);
          end);
      end;
      if Length(Candidatos) = 0 then
        Exit(True);
      var Escrito, Error: string;
      var Sustituidas, Avisos, SinLeer: TArray<string>;
      var Leidos: TArray<TLeidoPorElJuez>;
      var Parada: TIgnorada;
      if (ComoLoEscribeElIde(APath, ATexto, AEnc, Escrito, Sustituidas, Avisos, SinLeer, Leidos,
            Error, Parada, '', '', ADesde) <> '') or (Length(Sustituidas) > 0) or (Length(SinLeer) > 0) then
        Exit;
      DocE := TStyleDoc.DeTexto(Escrito);
      Result := ColoresSinAlfaEntre(Doc, DocE, Candidatos, AColores);
    except
      Result := False; // un juicio que no se pudo hacer no dice nada
      AColores := [];
    end;
  finally
    DocE.Free;
    DocAntes.Free;
    Doc.Free;
  end;
end;

function NotaDeColoresSinAlfa(const APath, ATexto, AEnc, AAntes: string; ADesde: UInt64): TArray<string>;
var
  Colores: TArray<TColorSinAlfa>;
begin
  Result := [];
  if not ColoresSinAlfaDeForm(APath, ATexto, AEnc, AAntes, Colores, ADesde) or (Length(Colores) = 0) then
    Exit;
  Result := [MsgFmt(SN_DESIGNER_COLORES_SIN_ALFA_FMT, [ExtractFileName(APath), Length(Colores),
    SufijoDeLaEdicion(AAntes <> '')])];
  for var C in Colores do
    Result := Result + [MsgFmt(SF_DESIGNER_COLOR_SIN_ALFA_FMT, [C.Componente, C.Prop, C.Valor, C.Linea,
      IfThen(C.ComoLoCarga <> '', C.ComoLoCarga, MsgText(SF_COLOR_NO_GUARDADO))])];
end;

function CambioEnLoLeido(const ALeidos: TArray<TLeidoPorElJuez>): string;
var
  HuellaHoy: TDictionary<string, string>; // ClaveDeRuta -> su huella AHORA ('' si no se pudo leer)
begin
  Result := '';
  // cada fichero se lee y se hashea UNA vez: la lista lleva una entrada por pasada del
  // juez, y el mismo fichero se releia en cada una (2 en un set, 3-4 en un insert: el
  // mapa del revisor de la 1.35; sobre un NAS, cada una un viaje). Cada entrada se
  // compara con la huella de ahora, como antes
  HuellaHoy := TDictionary<string, string>.Create;
  try
    for var L in ALeidos do
    begin
      var Clave := ClaveDeRuta(L.Ruta);
      var Hoy: string;
      if not HuellaHoy.TryGetValue(Clave, Hoy) then
      begin
        Hoy := '';
        try
          Hoy := Sha256DeBytes(LeeBytes(L.Ruta, [ltJaula]));
        except
          // borrado, renombrado o negado mientras se juzgaba: cambio
        end;
        HuellaHoy.Add(Clave, Hoy);
      end;
      if (Hoy = '') or not SameText(Hoy, L.Huella) then
        Exit(TPath.GetFileName(L.Ruta));
    end;
  finally
    HuellaHoy.Free;
  end;
end;

function LoQueNoCargaElIde(const APath, ATexto, AEnc: string; out ANoPregunto: string;
  ADesde: UInt64): TArray<string>;
var
  Doc: TStyleDoc;
begin
  Result := [];
  ANoPregunto := '';
  try
    // sin tiempo, por que no se pregunto sin el DSGN-185 de una edicion que no se
    // escribe: aqui lo juzgado ya esta escrito, o es un lint
    var R := JuezDelIde(APath, ATexto, AEnc, '', '', '', ADesde, True);
    // leido SIN un ancestro (PARTIAL=): cada 'inherited' sin el dice "Ancestor
    // for X not found", y eso es de NUESTRA lectura, no del form - una vista
    // FMX sin el .pas de su maestro al lado, o con uno que no la declara, "no
    // cargaba" (medido el 18-oct-2026). No se sabe, y se dice por que
    if Length(R.SinLeer) > 0 then
    begin
      ANoPregunto := MsgFmt(SF_DSGN_LECTOR_SIN_ANCESTRO_FMT, [string.Join(', ', R.SinLeer)]);
      Exit;
    end;
    // lo cargo, o fallo por otra cosa (sin renderizador, el tiempo, un
    // paquete): de lo suyo el lector no dijo nada
    if not R.NoCarga and (Length(R.Ignoradas) = 0) then
    begin
      ANoPregunto := R.Fallo;
      Exit;
    end;
    Doc := nil;
    try
      try
        Doc := TStyleDoc.DeTexto(ATexto);
      except
        Doc := nil; // sin lineas: lo que dijo el lector, tal cual
      end;
      var NoVista: string;
      Result := LoQueNoCargo(R, Doc, APath, NoVista);
      // lo no confirmado (la raiz que el lector no ve, una excepcion del codigo
      // de un componente, las partes de una clase del proyecto) se dice
      // TAMBIEN cuando hay avisos de verdad: el lint imprime las dos partes
      // (se tiraba si habia aviso; revisor de la 1.20.2)
      if NoVista <> '' then
        ANoPregunto := NoVista;
    finally
      Doc.Free;
    end;
  except
    on E: Exception do
    begin
      Result := [];
      ANoPregunto := MsgExcepcion(E.ClassName, E.Message);
    end;
  end;
end;

initialization
  GCajaDePaquetes := TObject.Create;
  GUsosDeCaja := TDictionary<string, Integer>.Create;
  GJuecesLock := TObject.Create;
  GJueces := TList<TJuezVivo>.Create;
  GFormsConPaquetes := TDictionary<string, Boolean>.Create;

finalization
  // los jueces vivos, antes que la caja (sueltan su uso de ella): el vigia parado,
  // y cada uno sale solo al cerrarle la entrada (sus atomos se van con el)
  if GParaVigiaDeJueces <> nil then
    GParaVigiaDeJueces.SetEvent;
  if GVigiaDeJueces <> nil then
  begin
    GVigiaDeJueces.WaitFor;
    GVigiaDeJueces.Free;
  end;
  GParaVigiaDeJueces.Free;
  for var J in SacaOciosos(True) do
    ApagaJuez(J);
  // uno ocupado es de una llamada que aun corre y lo soltara (SueltaJuezVivo entra en
  // el cerrojo): la lista y el cerrojo se quedan, el proceso acaba y su Job mata al
  // juez (A8 del revisor de la 1.32.0: se liberaban con la llamada en vuelo)
  var Ocupados := 0;
  System.TMonitor.Enter(GJuecesLock);
  try
    Ocupados := GJueces.Count;
  finally
    System.TMonitor.Exit(GJuecesLock);
  end;
  if Ocupados = 0 then
  begin
    GFormsConPaquetes.Free;
    GJueces.Free;
    GJuecesLock.Free;
  end;
  GUsosDeCaja.Free;
  GCajaDePaquetes.Free;

end.
