unit FormRender.Comun;

{ Lo COMUN a los dos renderizadores de forms (DelphiFormRenderVcl y
  DelphiFormRenderFmx): la linea de comandos, la respuesta (el protocolo de
  FormRenderProtocolo.inc, UN escritor), el vigia del tiempo limite, los
  paquetes de diseno del IDE cargados fuera del IDE, el lector de .dfm/.fmx
  con frames inline y forms heredadas, el estado de vista y los iconos de
  los no visuales. Sin Vcl.* ni FMX.*: lo que pinta vive en cada renderizador.

  Lo que pinta cada uno ES lo que ensena el designer del IDE, no la
  aplicacion en marcha: la form se crea en modo diseno (csDesigning), los
  eventos no existen y nada sale al escritorio del servidor (RenderForm,
  medidas del 6-oct-2026 en el vault). }

interface

uses
  System.Types, Winapi.Windows, System.Classes, System.SysUtils, System.Generics.Collections;

const
  {$I FormRenderProtocolo.inc}

type
  { Un rechazo nuestro (estado, estilo, argumentos): su mensaje ya lleva la
    etiqueta del catalogo y sale tal cual en ERROR=, sin la clase delante }
  ERender = class(Exception);
  EFrameCiclico = class(ERender);

  { Un control alineado y donde estaba antes de que la peticion tocara el form (TomaLosSitios) }
  TSitioDeAntes = record
    Comp: TComponent;
    X, Y: Double;
  end;

  { Lo que un form dice de Connected o Active de un componente suyo }
  TPideAbrir = record
    Raiz: TComponent;    // la instancia sobre la que se leyo: la del form, o la de un frame
    Nombre, Prop: string;
    Si: Boolean;
  end;

  TPeticion = record
    Path: string;        // --path <dfm|fmx>
    Salida: string;      // --out <png>
    Estilo: string;      // --style <fichero> | <plataforma> | none | '' (lo que traiga el fichero)
    Componente: string;  // --component <Nombre>: RECT= de ese componente (el primero, si se repite)
    // ...y TODOS los --component, en su orden: con --writeback, el ORDER=, UNSTORED=, BYCODE= y
    // PARENTOF= de cada uno (una tanda de set juzgada en UNA carga, F2 de la 1.35)
    Componentes: TArray<string>;
    Bds: string;         // --bds 37.0
    RaizBds: string;     // --bdsroot: la carpeta del IDE; la dice el servidor, el contenedor no lee el registro
    SufijoBpl: string;   // --bplsuffix 370: el de sus paquetes, medido por el servidor (F1-2 de la 1.29)
    FicheroPaquetes: string; // --knownfile: los paquetes que puede cargar, una ruta por linea; sin el, ninguno
    Paquetes: string;    // --packages auto | none | all
    Fidelidad: string;   // --fidelity auto | window | print (VCL)
    Raiz: string;        // --root auto | form | frame
    Estados: TArray<string>; // --state Comp.Prop=Valor (repetible)
    NoVisuales: Boolean; // --nonvisual on|off (off, como la tool: la imagen es el form como se vera; 3.4)
    TiempoMs: Integer;   // --timeout <ms>
    // --packagestimeout <ms>: el plazo de la fase de los paquetes del IDE, dentro de lo
    // que espera un cliente; pasado, RENDER-027 en vez de seguir (1.26)
    TiempoPaquetesMs: Integer;
    Verbose: Boolean;    // --verbose: trazas '#'
    // --writeback on: EL JUEZ de lo que guarda el IDE (3.11 de la 1.18.0) -
    // la form cargada como la carga el designer y escrita por TWriter, sin
    // pintar nada (sin --out). Sus hermanos - frames, ancestros - y su .pas, junto
    // a --path: el servidor se lo copia todo a la carpeta de la llamada
    Escribe: Boolean;
    // --dropped <Nombre>: el que se acaba de soltar (insert, set parent=): el
    // juez lo deja como lo deja el disenador al soltarlo (FMX: el ultimo de
    // la lista de tabulacion de su padre, V72)
    // Repetido (un insert items=, 1.38), todos en Soltados; Soltado, el primero
    Soltado: string;
    Soltados: TArray<string>;
    // --new <Nombre>: el que acaba de crear su constructor (insert): la VCL lo
    // escala del PPI del constructor al del fichero, como SetParent al soltarlo
    // Repetido, un insert de VARIOS en UNA carga (1.38): todos en Nuevos, en el orden en que se
    // piden; cada renderizador hace con cada uno lo de uno suelto (CadaNuevo). Nuevo, el primero
    Nuevo: string;
    Nuevos: TArray<string>;
    // --unplaced <Nombre>=<ejes> (repetible): los ejes de uno nuevo sin sitio pedido (EjeDetras)
    SinSitio: TArray<string>;
    // --askeditors on: los editores de seleccion de --component, preguntados (insert)
    PreguntaEditores: Boolean;
    // --classgroup <grupo>: el %CLASSGROUP de la unidad del form, el que el IDE da por
    // ActiveClassGroup de su disenador (un data module neutro: System.Classes.TPersistent)
    GrupoDeClases: string;
    // --textprops: lo que el agente puso y viaja en el texto, que el soltado rehecho copia del leido
    PropsDelTexto: TArray<string>;
    // --removed <ruta>: el que el agente borra (delete), liberado en el form ya cargado
    Quitado: string;
    // --set Comp.Prop=Valor (repetible), con --writeback: lo que puso el agente,
    // aplicado sobre el form YA CARGADO (AplicaEstado), como el IDE lo pone desde
    // el Inspector. Leido con el form, el componente estaba en csReading y su
    // clase no hacia lo suyo: FMX no sacaba de StyledSettings lo que se cambiaba
    // y el estilo lo tapaba (B2 de la 1.28, medido)
    Puestas: TArray<string>;
    PorQueFalto: string; // el motivo de la primera que no se dejo poner (PonLasPuestas)
    Dejadas: TArray<string>; // cada una con el valor que tenia recien puesta (ApuntaComoQueda)
    Sitios: TArray<TSitioDeAntes>; // los alineados, donde estaban antes de la primera (TomaLosSitios)
    SitiosTomados: Boolean;
    // lo que los ficheros leidos dicen de Connected y Active, en su orden (los ancestros, antes), y las que puso el agente
    // y solo fallaron porque aqui no se conecta (Con.Connected): ReponLoSinAbrir
    PidenAbrir: TArray<TPideAbrir>;
    AbiertasEnFalso: TArray<string>;
    // --convert text|binary: EL conversor del IDE, sin cargar el form (V71):
    // los bytes de --path en la otra forma, escritos en --out
    Convierte: string;
    // --unreadableclasses: la pregunta del servidor al hacer la caja de paquetes:
    // que clases COM no se dejan buscar desde este contenedor (ListaClasesSinLeer)
    ClasesSinLeer: Boolean;
    // --boxes: donde queda cada control (BOX=), sin png: lo pide delphi_designer layout
    Cajas: Boolean;
    // --orders, con --writeback: ORDER= de cada componente (el aplanado, P5 de la 1.32.0)
    Ordenes: Boolean;
    // --scale <porcentaje>: la escala de pantalla a la que se pinta (FR_ESCALA_MIN..MAX); 0 = sin
    // ella, la de siempre (C2 de la 1.29)
    Escala: Integer;
  end;

  { Donde esta escrito un componente: el fichero que lo nombro y la raiz en la que
    se leia ese fichero (la del form, o la de un frame en linea) }
  TEscritoEn = record
    Fichero: string;
    Raiz: TComponent;
  end;

  { El lector comun de un .dfm/.fmx, texto o binario, sobre una instancia ya
    creada en modo diseno. Clases que no existen -> sustituto del framework
    con el nombre de la clase; eventos ignorados; errores del lector apuntados
    y saltados; un frame 'inline' se crea con la clase base del framework y
    se le lee su propio fichero (buscado por el nombre de su clase en la
    carpeta de la form); una form 'inherited' se lee tras sus ancestros (la
    cadena sale del .pas: 'TX = class(TY)'). }
  TCargador = class
  private
    FSustituidas: TStringList;
    FIgnoradas: TStringList;
    FAvisos: TStringList;
    FSinLeer: TStringList;
    FLeidos: TStringList;
    FNoAplicados: TStringList;
    FEventos: Integer;
    FCarpeta: string;
    FDesconocida: string;
    FFramePendiente: string;      // el fichero del frame inline que toca crear
    FFramesEnCurso: TStringList;  // los ficheros de los frames que se estan leyendo, del de fuera al de dentro
    FLeyendo: string;             // el fichero que se esta leyendo, el que nombra las clases
    FClaseFrame: string;          // y la clase con la que lo escribe el fichero
    FPorClase: TDictionary<string, TArray<string>>; // clase raiz -> sus ficheros, en la carpeta
    FNoCargan: TStringList;       // los de la carpeta que el lector del IDE no toma por texto (A28 de la 1.23)
    // lo creado con OTRA clase que la escrita (un sustituto, un frame inline):
    // la escrita, la que el agente conoce (ClaseEscrita)
    FEscritas: TDictionary<TComponent, string>;
    // donde esta escrito cada componente que nombro el lector (OnSetName): lo pide
    // layout para su linea (Hermes, dirigido de la 1.26: line=0 sin fichero)
    FEscritoEn: TDictionary<TComponent, TEscritoEn>;
    FRaizLeyendo: TComponent;     // la instancia en la que se lee FLeyendo
    // el fichero donde nacio la excepcion que aun no se ha dicho: la de un frame
    // llega al OnError del lector de fuera con FLeyendo ya devuelto al de fuera
    FFalloEn: string;
    procedure FindComponentClass(Reader: TReader; const ClassName: string; var ComponentClass: TComponentClass);
    procedure CreateComponent(Reader: TReader; ComponentClass: TComponentClass; var Component: TComponent);
    procedure FindMethod(Reader: TReader; const MethodName: string; var Address: Pointer; var Error: Boolean);
    procedure FindComponentInstance(Reader: TReader; const Name: string; var Instance: Pointer);
    procedure ReferenceName(Reader: TReader; var Name: string);
    procedure ReaderError(Reader: TReader; const Message: string; var Handled: Boolean);
    procedure SetName(Reader: TReader; Component: TComponent; var Name: string);
    procedure AncestorNotFound(Reader: TReader; const ComponentName: string;
      ComponentClass: TPersistentClass; var Component: TComponent);
    procedure IndexaCarpeta(const ACarpeta: string);
  protected
    { Cada framework pone su sustituto (un panel/rectangulo con el nombre de
      la clase que falta) y su clase de frame }
    function ClaseSustituto: TComponentClass; virtual; abstract;
    function CreaSustituto(AOwner: TComponent; const AClase: string): TComponent; virtual; abstract;
    function ClaseFrame: TComponentClass; virtual; abstract;
    { ...y quien alinea a un control (su Parent; nil si no es un control o no lo tiene) y que deje de
      hacerlo un momento: al volver, coloca a todos de una vez (ReponLosSitios) }
    function QuienLoAlinea(AComp: TComponent): TComponent; virtual; abstract;
    procedure ParaDeAlinear(AQuien: TComponent; APara: Boolean); virtual; abstract;
    { Un control al que el estado de vista le puso Visible=False, escondido de verdad aunque el form este en
      diseno (AplicaEstadoDeVista) }
    procedure Esconde(AObj: TPersistent); virtual; abstract;
  public
    constructor Create;
    destructor Destroy; override;
    { El fichero de la carpeta cuya raiz es de la clase AClase ('' si no hay) }
    { El fichero de AClase en ACarpeta para quien la nombra (AQuienLaNombra, un
      form; su .pas decide si hay varios). '' si no hay ninguno. }
    function FicheroDeClase(const ACarpeta, AClase, AQuienLaNombra: string): string;
    { Lee AFichero (y antes sus ancestros, si su raiz es 'inherited') en AInstancia }
    procedure Lee(const AFichero: string; AInstancia: TComponent);
    { Los sustitutos de lo que en su fichero es NO visual (EscritoComoNoVisual), por uno que tampoco se ve: al
      crearlos no se sabia (el lector solo da la clase), y una caja rosa de 185 x 41 tapaba lo que hubiera
      debajo de su icono (informe de campo del 30-dic-2026). Solo para ensenar el form: el juez de lo que
      guarda el IDE (--write) no lo pide }
    procedure RehazLosNoVisuales(ARaiz: TComponent);
    { Solo ese fichero, sin ancestros }
    procedure LeeUno(const AFichero: string; AInstancia: TComponent);
    property Sustituidas: TStringList read FSustituidas;
    property Ignoradas: TStringList read FIgnoradas;
    { Apunta algo que el lector no supo leer: de quien es (FR_ORIGEN_*, o la clase de una excepcion del codigo de un
      componente), el fichero que se leia y que dijo. Tambien para lo que un componente se traga en diseno y sin lo
      que no se guardaria igual (FormRender.Vcl.TEstilosDeAccion) }
    procedure NoSupoLeer(const AOrigen, AMensaje: string);
    property Avisos: TStringList read FAvisos;
    { Lo que Lee NO pudo leer y sin lo que leyo el form: un ancestro sin .pas
      que lo diga o sin fichero en la carpeta (PARTIAL=) }
    property SinLeer: TStringList read FSinLeer;
    { Lo que Lee leyo para cargar el form - ancestros, frames, el .pas de la
      cadena -, 'sha256|ruta' (READ=): lo de ESTE cargador, que con
      --packages auto el form se vuelve a leer con otro }
    property Leidos: TStringList read FLeidos;
    { Lo que el lector leyo y NO pudo aplicar (UNAPPLIED=): el nombre de cada
      metodo de un evento (aqui no hay codigo: FindMethod) y cada referencia a
      un componente que no resolvio en el form (OnFindComponentInstance,
      System.Classes DoFixupReferences: la de otro modulo, que no esta
      cargado) o que nombra a un sustituto (ReferenceName). El escritor no las
      escribe, y no es porque el IDE no las guarde: el servidor las conserva
      (1.22.1) }
    property NoAplicados: TStringList read FNoAplicados;
    { El fichero en el que esta escrito AComp ('' si no se sabe) y su ruta en el
      (ARuta: desde la raiz de ese fichero) }
    function EscritoEn(AComp: TComponent; out ARuta: string): string;
    { El fichero en el que paro el lector, si paro sin decirlo ('' si no): NOTLOADED= }
    property ParoEn: string read FFalloEn;
    property Eventos: Integer read FEventos;
    { La clase de AObj como la escribe el fichero, la que el agente conoce:
      la de la cabecera para la raiz ARaiz (que se crea como una form o un
      frame NUESTROS: TFormOculta...), la escrita para un sustituto o un frame
      inline, y la suya para lo demas. Un mensaje que nombraba ClassName
      ensenaba nuestra clase interna (RENDER-012 decia TFormOculta: Hermes,
      test completo de la 1.21.0) }
    function ClaseEscrita(AObj: TObject; ARaiz: TComponent): string;
    { Lee (ancestros incluidos) la RAIZ de la peticion con ANombre, el de la
      cabecera del fichero: el que dicen sus errores y el que se le queda }
    procedure LeeRaiz(const AFichero, ANombre: string; ARaiz: TComponent);
  end;

  { La primera linea de un .dfm/.fmx de texto (o la cabecera de uno binario):
    palabra (object|inherited|inline), nombre y clase de la raiz }
  TCabecera = record
    Palabra, Nombre, Clase: string;
    Binario: Boolean;
    NoLaCargaElIde: Boolean; // no la toma por texto: un UTF-16 o un UTF-32 (A28 de la 1.23)
  end;

var
  GPeticion: TPeticion;
  // la clase de los controles de VENTANA de este marco (la VCL: TWinControl), que pone su
  // ayudante al prepararse: ALIGNED= dice por ella si cada control alineado es de ventana o
  // grafico, por su clase CARGADA (P4 del revisor del diff de la 1.32.0: lo decia la tabla,
  // y una clase sin fuente no contaba). FMX no la pone: no tiene esa distincion
  GClaseDeVentana: TClass = nil;

{ Los argumentos de una peticion -> GPeticion (de nuevo, entera). '' si bien; si no,
  el error de uso. Son los del proceso (ArgumentosDelProceso) o, con --serve, los de
  cada linea de la entrada. }
function ParseaArgumentosDe(const AArgs: TArray<string>; out AUso: string): string;
function ArgumentosDelProceso: TArray<string>;
function TextoDeUso(const AExe: string): string;
{ El arranque de una peticion de los dos renderizadores: la peticion, lo que no carga
  ningun form (--convert, --unreadableclasses) y el vigia. False = ya se contesto, con
  ACodigo. }
function ArrancaAyudanteCon(const AArgs: TArray<string>; out ACodigo: Integer): Boolean;
{ EL bucle de los dos ayudantes (P3 de la 1.32.0, el juez vivo). Con --serve, y solo
  con el: APrepara UNA vez y AAtiende por cada peticion de la entrada - una linea, un
  array JSON con los argumentos de siempre, en UTF-8 -, cada respuesta acabada en
  END=<codigo>; sin entrada (EOF) sale con 0. Sin --serve, AAtiende una vez con los
  argumentos del proceso, y su codigo es el de salida. AAtiende llama a APrepara
  tambien (lo que ya se hizo no se repite). Al final, ParaGuardaDeVentanas. }
type
  TAtiendePeticion = reference to function(const AArgs: TArray<string>): Integer;
function SirveOAtiende(const APrepara: TProc; const AAtiende: TAtiendePeticion): Integer;

{ EL escritor del protocolo: una linea CLAVE=valor en stdout }
procedure Responde(const AClave, AValor: string);
procedure Aviso(const S: string);
{ EL escritor de un valor de IGNORED= y NOTLOADED= (su comentario, donde se implementa): tambien para lo que un
  ayudante salta fuera de la lectura (FormRender.Vcl.AdoptaLosNuevos) }
function EnCabezaYPartes(const ACabeza, AFichero, AMensaje: string): string;
{ ...y EL escritor de su linea IGNORED=: lo que el lector salto (RespondeLoLeido) y lo que un padre no quiso al
  soltarselo fuera de la lectura (FormRender.Vcl.AdoptaLosNuevos), que quien llama lee igual }
procedure RespondeIgnorada(const ACompuesta: string);
procedure Traza(const S: string);      // '# ...' solo con --verbose
procedure SinDesbordar(var S: string); // una linea: sin saltos
// (EL compositor de un mensaje del lector en partes, LecturaEnPartes, vive en
// FormRender.Partes desde DH6 de la 1.29: lo usa tambien el conversor de estilos)

{ El vigia: pasado AMs (o --packagestimeout, si sigue cargando los paquetes del IDE)
  el proceso escribe ERROR= (RENDER-007, o RENDER-027) y se mata con FR_RC_TIMEOUT }
procedure ArrancaVigia(AMs: Integer);
procedure ParaVigia;

{ La guarda de ventanas del renderizador: un gancho CBT del hilo principal
  con el que NINGUN cuadro de dialogo nace (la clase '#32770' - MessageBox,
  TaskDialog, los dialogos comunes - y TMessageForm, el de la VCL) y NINGUNA
  ventana se activa. Nada llega al escritorio ni roba el foco, y el codigo
  de un componente que abre un cuadro sigue como si se hubiera aceptado;
  cada cuadro bloqueado se avisa (RENDER-022). Medido el 19-oct-2026: los
  demos de FireDAC de los Samples llevan conexiones activas contra
  definiciones que no existen en el ini de la maquina, y al cargarlos en
  modo diseno FireDAC abria un cuadro MODAL en el escritorio de David - uno
  por lint, robando el foco - y el renderizador se quedaba ahi hasta el
  plazo. Y una ventana de aplicacion de FMX (TFMAppClass) que se vaya a
  crear - la de la copia de FMX del IDE, dentro de la inicializacion de
  dclfmxstd<nnn>, donde ningun gancho nuestro llega - nace ya como tool
  window, sin WS_EX_APPWINDOW y sin activarse: nunca pisa la barra de tareas
  (medido el 19-oct-2026: nacia visible y activada - CreateAppHandle la
  ensena con SW_SHOWNORMAL - y la escondiamos 19 ms despues). }
procedure ArrancaGuardaDeVentanas;
procedure ParaGuardaDeVentanas;

{ Un pixel = una unidad del dfm: el proceso se declara ajeno al DPI ANTES de
  crear ventana alguna; devuelve el DPI que ve. }
function DeclaraAjenoAlDpi: Integer;

function SesionActual: Cardinal;
{ El juez de lo que guarda el IDE: ARaiz, ya cargada en modo diseno, escrita
  por TWriter (WriteComponent + ObjectBinaryToText, lo que hace el IDE al
  guardar) y devuelta linea a linea en WRITTEN= }
procedure EscribeComoElIde(ARaiz: TComponent);
{ --dropped de un componente NO visual (no es AClaseControl): lo que hace
  soltarlo en el disenador, ANTES de lo puesto (--set). El IDE lo CREA con el form
  ya cargado (TDesigner.CreateComponent: su constructor en diseno, Owner.
  InsertComponent -> Notification(opInsert), su padre si lo tiene) y la clase y el
  form hacen lo suyo: un TFDQuery toma la conexion del form (TFDRdbmsDataSet.Create,
  FDIsDesigning exige el dueno sin csLoading), la VCL pone el primer TMainMenu en el
  Menu del form (TCustomForm.Notification). Leido con el form, todo eso llegaba con
  csLoading y no hacia nada. Aqui se rehace: uno nuevo por el constructor de SU
  clase, con su nombre, su sitio y su padre, y el leido se va; lo que haga lo dice su
  clase, no una lista nuestra (1.32.0, revisores). Lo puesto viaja en --set (detras,
  sobre el nuevo); lo que el agente puso y va en el texto (una cadena, un bloque) se
  copia del leido (--textprops). Un sustituto (la
  clase no se cargo) o un constructor que falla: se queda el leido y se repite el
  aviso de su creacion. Un control no: sus avisos ya llegan al leerlo y lo suyo es
  el tabulador (cada renderizador) }
procedure RehazElSoltadoNoVisual(ACargador: TCargador; ARaiz: TComponent; AClaseControl: TClass);
{ --new repetido: un insert de VARIOS juzgado en UNA carga del form (insert items=, 1.38). Por
  cada uno, en el orden en que se piden: AEntra (su sitio en GPeticion.Nuevos y si se suelta,
  --dropped), SUS propiedades puestas (--set) y ATrasLoSuyo; es la secuencia de quien los suelta
  en el IDE uno detras de otro, el primero ya colocado cuando llega el segundo. False si no hay
  varios, y entonces lo de siempre }
function CadaNuevo(ACargador: TCargador; ARaiz: TComponent; const AEntra: TProc<Integer, Boolean>;
  const ATrasLoSuyo: TProc): Boolean;
{ Las puestas de --set, sobre el form ya cargado, en su orden. Una que no se deja poner (un evento,
  que aqui no tiene codigo; una referencia a otro modulo) no para a las demas: se dicen TODAS
  (NOTSET=) y RemataLasPuestas falla al final, con el motivo de la primera; el servidor repite con
  SOLO esas en el texto. Se paraba en la primera y todo iba al texto: un insert con un OnClick
  perdia el TabOrder y los Anchors pedidos con el (LC1 de la 1.38) }
procedure PonLasPuestas(ACargador: TCargador; ARaiz: TComponent; const APuestas: TArray<string>);
{ Tras la ultima: coloca a los hermanos alineados por los sitios pedidos (ReponLosSitios), falla si
  alguna no se dejo poner, y dice las que cambio OTRA puesta despues
  (UNDONE=): dos TRadioButton marcados en la misma tanda, y el segundo desmarca al primero. Se mide,
  el valor de recien puesta contra el de ahora, sin saber que clases lo hacen (LC3 de la 1.38) }
procedure RemataLasPuestas(ACargador: TCargador; ARaiz: TComponent);
{ --unplaced: si ANuevo va a quedar alineado arriba o a la izquierda - por su --set de Align o, sin
  el, por AAhora, el que ya tiene - y ese eje no tiene sitio pedido, FR_EJE_Y o FR_EJE_X, y AAlign
  el suyo: el renderizador lo pone detras de los que ya hay en ese lado. Los dos marcos ordenan a
  los alineados por su posicion, y en su sitio de recien puesto (10,10) el nuevo se colaba delante
  de todos menos el primero: cinco filas Align=Top quedaban 1 5 4 3 2 (prueba de cliente de la
  1.38; medido igual en la 1.37, sueltas y en tanda). Abajo y a la derecha no: el primero, pegado
  al borde, y los demas hacia dentro. FR_EJE_NINGUNO si no toca. Que lado es el de un Align lo dice
  su marco (AEje, con SUS constantes): una lista de nombres aqui se dejaba TopLeft, LeftCenter y tres mas }
function EjeDetras(const ANuevo, AAhora: string; const AEje: TFunc<string, Char>; out AAlign: string): Char;
{ El de un insert de uno que se pide sin sitio (--unplaced), venga o no como --new: con un evento
  va sin el, y sus propiedades en el texto. '' si no hay }
function ElUnicoSinSitio: string;
{ --removed: el que el agente borra, liberado en el form ya cargado como lo quita el
  disenador. Su destructor avisa al dueno y a los suyos (Notification opRemove) y
  cada clase hace lo suyo - un control cuya Action se va se queda su Caption, que ya
  no da la accion; el vecino alClient de un alTop que se va se realinea -, y con el
  se van los de dentro. Lo que hace lo dice su clase, no una lista nuestra (K15 del
  cierre de la 1.32.0). Uno que no esta se niega (el juicio no seria del borrado); la
  raiz no se toca: no la manda el servidor }
procedure QuitaElBorrado(ARaiz: TComponent);
{ --convert: los bytes de --path por EL conversor de la casa
  (Lsp.DesignerForma) en ESTE proceso de 32 bits, el del IDE - el servidor es
  Win64, donde Extended es Double, y un flotante convertido alli perdia sus
  ultimas cifras (V71 de la 1.23.1) -, escritos en --out. Lo que no convierte
  es el contenido: LINE= y NOTLOADED=, con ERROR=. Devuelve el codigo de
  salida. Sin form, sin paquetes y sin ventanas. }
function ConvierteComoElIde: Integer;
{ --unreadableclasses: las clases COM en proceso cuya clave InprocServer32 no
  abre ESTE proceso, UNREADABLECLASS= por cada una. El juez es el propio
  contenedor abriendola, no una lectura de sus permisos. Quien no se deja leer
  esta aqui: CoCreateInstance responderia acceso denegado, aunque la biblioteca
  se lea (medido el 30-oct-2026: 4 de 5181 clases de 32 bits, las de ADO de
  msado15.dll). Sin form, sin paquetes y sin ventanas. }
function ListaClasesSinLeer: Integer;
{ La ruta de AComp como lee la RTL una referencia, desde ARaiz (Marco1.LblAviso, uno
  de dentro de un frame inline; la inversa de ComponenteDeRuta). '' si no tiene nombre:
  lo de dentro de un control, que el form no escribe. }
function RutaDeComponente(ARaiz, AComp: TComponent): string;
{ EL escritor de BOX=, el que lee Lsp.FormRender.LeeRespuestaDeRender }
procedure RespondeCaja(const ARuta, AClase, APadre: string; AX, AY, AAncho, AAlto: Integer; AVisible: Boolean;
  const AContenido, AFichero, AEnFichero, APintada: string);
{ Los escritores de ROOT=, PACKAGES=, RECT=, SIZE= y MS=, los que lee
  Lsp.FormRender.LeeRespuestaDeRender: cada renderizador los escribia a mano, y
  si uno deriva el lector deja los campos vacios sin decir nada (P7 del revisor). }
procedure RespondeRaiz(const ANombre, AClase: string; AEsFrame: Boolean);
procedure RespondePaquetes(ACargados, AConocidos: Integer);
procedure RespondeRect(const ANombre: string; AX, AY, AAncho, AAlto: Integer);
procedure RespondeTamano(AAncho, AAlto: Integer);
{ SCALE=<pixeles>/<unidades>: cuantos pixeles del png por unidades del fichero }
procedure RespondeEscala(APixeles, AUnidades: Integer);
procedure RespondeMs(ACarga, APintado: Int64);
{ <x>,<y>,<ancho>,<alto>: EL formato de una medida, el de RECT= y BOX=; lo lee
  Lsp.FormRender.LeeCuatroEnteros }
function MedidasEnTexto(AX, AY, AAncho, AAlto: Integer): string;
{ Lo leido, igual en los dos renderizadores: ROOT=, PACKAGES=, COMPONENTS=, lo del
  cargador (RespondeLoLeido) y NONVISUALS=. AYaLeido se pone en cuanto lo del
  cargador se dijo, para que RespondeFallo no lo repita. }
procedure RespondeLoCargado(ACargador: TCargador; ARaiz: TComponent; AEsFrame: Boolean;
  ACargados, AConocidos: Integer; AClaseControl: TClass; var AYaLeido: Boolean);
{ El final de un render: FIDELITY=, SIZE=, CAPTURE= y MS= }
procedure RespondeElPintado(const AFidelidad: string; AAncho, AAlto: Integer; AMsCarga, AMsPintado: Int64);
{ Lo que el cargador dice de lo leido, igual en los dos renderizadores:
  SUBSTITUTED=, IGNORED=, WARNING=, PARTIAL= y READ= }
procedure RespondeLoLeido(ACargador: TCargador);
{ El fallo de un render, igual en los dos renderizadores: lo que el cargador
  ya habia apuntado (lo que se salto, lo que leyo) sale TAMBIEN cuando falla,
  si no lo dijo ya (AYaLeido); NOTLOADED= si lo que fallo fue el LECTOR
  mientras se cargaba el form (ACargando, y la excepcion un EFilerError o un
  EParserError: la jerarquia de la RTL); y ERROR=. Devuelve el codigo de
  salida. Un valor que el Ignore se saltaba sin consumirlo dejaba al lector a
  mitad del flujo, y lo unico que salia era "Stream read error", sin la
  propiedad que lo habia causado (DSGN-061 de la 1.20, medido). }
function RespondeFallo(E: Exception; ACargador: TCargador; ACargando, AYaLeido: Boolean): Integer;
{ csDesigning en un componente recien creado (y en lo que se le inserte) }
procedure PonEnDiseno(AComp: TComponent);
function Cabecera(const AFichero: string): TCabecera;
{ Un ENLACE (Lsp.Reparse: no lo es un marcador de OneDrive): no se lee. El servidor paso por su
  puerta el fichero PEDIDO, por su ruta real; los hermanos que este ayudante
  lee por su cuenta (los .dfm/.fmx de la carpeta, para frames y ancestros, y
  el .pas) no, y uno enlazado sacaria al PNG algo de fuera de las raices
  (revision de Fable, 7-oct-2026). }
function EsEnlace(const AFichero: string): Boolean;
{ 'TX = class(TY' en el .pas hermano de AFichero: TY ('' si no hay). Con
  ALeidos, el .pas leido se anota ahi con su huella (READ=) }
function AncestroDeClase(const AFichero, AClase: string; ALeidos: TStrings = nil): string;
{ Es un frame: lo dice --root (el servidor, por sus jueces) o, sin el, la
  clase CARGADA del ancestro que escribe el .pas, que desciende de AFrame (el
  frame del marco) }
function EsFrame(const AFichero, AClase: string; AFrame: TClass): Boolean;

type
  { Crea la form del renderizador y lee en ella el fichero de la peticion }
  TCreaYLee = reference to function(ACargador: TCargador; out ARaiz: TComponent): TComponent;

var
  { El cargador que esta leyendo un fichero (LeeUno); nil si ninguno }
  GCargadorLeyendo: TCargador = nil;
  { Una unidad que un componente ya cargado necesita en el uses del form y que ningun editor de seleccion pide: la dice
    el, por su marco ('' = ninguna; sin asignar, no hay). La VCL: la del estilo de una ActionBand (UnidadDeSuEstilo) }
  GUnidadQueUsa: function(AObj: TComponent): string;

{ La form de la peticion leida con su modo de paquetes, IGUAL en los dos
  renderizadores: con 'auto', una pasada con lo estandar y, si sustituyo
  alguna clase, otra con los paquetes del IDE y un cargador nuevo (ANuevo) -
  tambien cuando la primera CAYO. Sin los paquetes, la propiedad de una clase
  que falta leida en el sustituto puede dejar al lector a mitad del flujo: el
  Size de un TStringField en el sustituto FMX daba "Stream read error" y el
  form "no cargaba" sin haber probado con ellos (GridDemo, la corpus del
  18-oct-2026). Estaba escrito en los dos Main, sin ese reintento. }
function LeeConLosPaquetes(var ACargador: TCargador; const ANuevo: TFunc<TCargador>;
  const ALee: TCreaYLee; out ARaiz: TComponent; var ACargados, AConocidos: Integer): TComponent;

{ Los Known Packages del IDE de 32 bits (HKCU\...\BDS\<Bds>\Known Packages),
  con el Register de cada unidad llamado como lo hace el IDE; los expertos se
  saltan. ACargados/AConocidos para PACKAGES=. Solo carga una vez. }
procedure CargaPaquetesDelIde(out ACargados, AConocidos: Integer);
function RaizDelIde(const ABds: string): string;
{ La ventana de aplicacion que se le da a FMX en vez de la suya. Sin ella FMX
  se crea una (TFMAppClass: WS_EX_APPWINDOW, VISIBLE y ACTIVADA, en
  TPlatformWin.CreateAppHandle) en cuanto alguien pide Application.Handle -
  un paquete de diseno del IDE al cargarse -, y sale en la barra de tareas
  como "Delphiformrenderfmx" o "Delphiformrendervcl" robando el foco (David
  vio siete a la vez el 18-oct-2026, los ocho hilos del corpus; medido con
  EnumWindows: sin paquetes no aparece). RegisterApplicationHWNDProc es el
  gancho con el que el IDE le da la suya al designer; esta es una STATIC
  oculta (sin WS_VISIBLE, tool window: nunca en la barra), que vive lo que el
  proceso y que FMX no destruye porque es "de fuera". El renderizador FMX se
  la da a su copia estatica de FMX; a la copia de los paquetes se la da
  EnganchaVentanaEnFmxDelIde, en los dos renderizadores. }
function VentanaDeAplicacionOculta: HWND;

{ La OTRA copia de FMX, en los DOS renderizadores: los paquetes de diseno del
  IDE van con paquetes de ejecucion y traen al proceso fmx<nnn>.bpl, una
  segunda FMX.Platform.Win con su TPlatformWin, que se hace su propia ventana
  de aplicacion en cuanto un paquete pide Application.Handle. Medido el
  19-oct-2026: la ventana era del modulo fmx370.bpl y nacia dentro de la
  inicializacion de dclfmxstd370.bpl, que IMPORTA RegisterApplicationHWNDProc
  e instala el gancho del IDE (fuera del IDE devuelve 0). Se le da la misma
  ventana oculta por ese gancho, que el bpl exporta (buscado por el nombre de
  la rutina: el decorado lleva los tipos), en los tres pasos de la carga de
  cada paquete (antes, tras inicializarlo, tras su Register), en cuanto un
  paquete lo haya traido (nunca lo traemos nosotros: un bpl cargado con
  LoadLibrary no finaliza al salir y perdia sus atomos); si sus unidades no
  estan inicializadas todavia (su TPlatformWin es nil: el gancho lanza), al
  paso siguiente; y la ventana que naciera entre dos ganchos se esconde. La
  guarda de ventanas (abajo) hace ademas que toda TFMAppClass nazca ya
  oculta. }
procedure EnganchaVentanaEnFmxDelIde;
{ El modulo YA cargado en este proceso cuyo nombre de fichero casa con la regex
  APatron (0 si ninguno), por EnumProcessModules como VariableDeModulos }
function ModuloCargado(const APatron: string): HMODULE;
{ La direccion de un export de AModulo por el NOMBRE de la rutina (o de la
  variable) dentro del decorado (@Unidad@Rutina$<tipos>, @Unidad@Variable: los
  tipos cambian de una version a otra, el nombre no), recorriendo su tabla de
  exports; nil si no lo exporta }
function ExportDe(AModulo: HMODULE; const ARutina: string): Pointer;

{ Registro de clases como lo haria RegisterComponents }
procedure Apunta(const AClases: array of TComponentClass);

{ El componente de ARaiz que nombra ARuta como lee la RTL una referencia
  (FindNestedComponent: Marco1.LblAviso, dentro de un frame en linea), y
  tambien con el nombre de la raiz delante (FrameX.PanelFrame en un frame
  suelto) o la raiz misma; nil si no hay. UN lector para component= y
  state= (segunda revision de la 1.17.0: el estado con la raiz delante no
  llegaba en un frame suelto). }
function ComponenteDeRuta(ARaiz: TComponent; const ARuta: string): TComponent;

{ Estado de vista "Comp.Prop=Valor" por RTTI sobre un componente de ARoot;
  tkClass resuelve Valor como nombre de componente. Comp y Valor se resuelven
  como lee la RTL una referencia (ComponenteDeRuta): Marco1.LblAviso, uno
  dentro de un frame inline. Lanza si no existe. }
procedure AplicaEstado(ACargador: TCargador; ARoot: TComponent; const AEspec: string);
{ ...el de --state: ademas, un Visible=False esconde. En diseno la VCL pinta lo oculto, y pedirlo no cambiaba el
  dibujo ni se decia (informe de campo del 30-dic-2026) }
procedure AplicaEstadoDeVista(ACargador: TCargador; ARoot: TComponent; const AEspec: string);

{ El icono de una clase como lo tiene el paquete de diseno: RCDATA
  '<CLASE>128_PNG' (el IDE actual) en los paquetes cargados o, si no, en los
  Known Packages abiertos como datos. PNG en bytes; False si no hay. }
function IconoPngDeClase(const AClase: string; out APng: TBytes): Boolean;

{ Left/Top de un no visual, como los guarda el dfm (DesignInfo) }
const
  LADO_DE_NO_VISUAL = 28; // el icono de un no visual, en los dos renderizadores (P17)

function PosicionDeNoVisual(AComp: TComponent): TPoint;

type
  { Lo que ocupa un no visual como lo ensena el designer: su icono
    (LADO_DE_NO_VISUAL) en su Left/Top y su nombre centrado debajo, del ancho
    y el alto que MIDE el canvas que lo pinta (el juez: cada renderizador, con
    su fuente). UNA cuenta para lo que pinta DibujaNoVisuales y la caja que da
    RectDe en los dos renderizadores: eran el icono y una altura a mano (+12 en
    la VCL, +14 en FMX), 28 de ancho, y el recorte de component= cortaba el
    nombre ("ctionLis": R1 de la revision del preview, 7-dic-2026). }
  TCajaDeNoVisual = record
    Icono: TRectF;  // el recuadro del icono
    Nombre: TRectF; // el del nombre, centrado bajo el icono
    Caja: TRectF;   // los dos: lo que se da a component=
  end;

{ AIcono, el recuadro del icono en las unidades en las que pinta el canvas;
  AAnchoNombre y AAltoNombre, lo que ese canvas mide del nombre; ASeparacion,
  entre el icono y el nombre. }
function CajaDeNoVisual(const AIcono: TRectF; AAnchoNombre, AAltoNombre,
  ASeparacion: Single): TCajaDeNoVisual;

{ AR por AEscala, en pixeles enteros HACIA FUERA: lo que se pinta dentro de AR
  queda dentro del rectangulo (un redondeo podia dejar fuera medio pixel) }
function RectHaciaFuera(const AR: TRectF; AEscala: Single = 1): TRect;

{ Los no visuales de ARaiz como los ensena el designer: componentes suyos
  (no los de un frame metido) que no son un control del framework
  (AClaseControl: el TControl de la VCL o el de FMX), y con posicion de
  diseno: DesignInfo distinto de cero (un item de menu o una columna no la
  tienen y el designer no los ensena sueltos). UN criterio para dibujarlos y
  para listarlos: estaba escrito en los dos renderizadores. }
function NoVisualesDe(ARaiz: TComponent; AClaseControl: TClass): TArray<TComponent>;
{ La clase de uno de ellos, la que escribe el form (la de uno sustituido es la nuestra) }
function ClaseDeNoVisual(AComp: TComponent): string;
{ 'Nombre:Clase,Nombre:Clase' para NONVISUALS=, con sus separadores del protocolo }
function ListaDeNoVisuales(const ALista: TArray<TComponent>): string;

implementation

uses
  System.Math,       // Floor y Ceil (RectHaciaFuera); el primero: los de detras ganan
  System.TypInfo,
  System.Generics.Defaults,
  System.IOUtils,
  System.RegularExpressions,
  System.RTLConsts,
  System.Actions,
  System.Variants,
  System.SyncObjs,
  System.Diagnostics,
  Lsp.Json,          // la peticion de --serve: un array JSON de argumentos por linea (ListaDeTextos)
  Winapi.PsAPI,      // EnumProcessModules: el paquete que exporta el registro de modulos
  FormRender.Textos,
  Lsp.DesignerForma, // la forma del fichero, la misma que lee el servidor
  Lsp.Pascal,        // EL lexico Pascal: que es codigo y que comentario
  Lsp.PascalDecl,    // EL lector de declaraciones: el ancestro de una clase, los uses
  Lsp.ShaCache,      // Sha256DeBytes: la huella de READ=, la misma con la que compara el servidor
  Lsp.Reparse,
  Lsp.AtomosRtl,
  FormRender.Partes, // LecturaEnPartes: EL compositor de un mensaje del lector en partes
  System.StrUtils;

type
  TComponentCrack = class(TComponent);
  TPersistentCrack = class(TPersistent);

  { Un TFiler que no lee ni escribe: se le da a DefineProperties de un objeto y
    apunta lo que define sin escritor (WriteData nil) - TWriter no lo escribe
    nunca por su nombre: en FMX, FontColor o Font.Size de un TEdit solo se leen,
    por compatibilidad, y el lector los pone en TextSettings. EL juez es la
    clase cargada (norma 6), no una lista (C9 de la 1.28). }
  TEspiaDeDefinidas = class(TFiler)
  private
    FSinEscritor: TArray<string>;
  public
    procedure DefineProperty(const Name: string; ReadData: TReaderProc; WriteData: TWriterProc;
      HasData: Boolean); override;
    procedure DefineBinaryProperty(const Name: string; ReadData, WriteData: TStreamProc;
      HasData: Boolean); override;
    procedure FlushBuffer; override;
    // lo de AObj; [] si su DefineProperties no se deja preguntar (uno que da por
    // hecho un TReader o un TWriter): de ese objeto no se sabe
    class function SinEscritor(AObj: TPersistent): TArray<string>; static;
  end;

procedure TEspiaDeDefinidas.DefineProperty(const Name: string; ReadData: TReaderProc;
  WriteData: TWriterProc; HasData: Boolean);
begin
  if not Assigned(WriteData) then
    FSinEscritor := FSinEscritor + [Name];
end;

procedure TEspiaDeDefinidas.DefineBinaryProperty(const Name: string; ReadData, WriteData: TStreamProc;
  HasData: Boolean);
begin
  if not Assigned(WriteData) then
    FSinEscritor := FSinEscritor + [Name];
end;

procedure TEspiaDeDefinidas.FlushBuffer;
begin
  // no escribe nada
end;

class function TEspiaDeDefinidas.SinEscritor(AObj: TPersistent): TArray<string>;
begin
  Result := [];
  var Flujo := TMemoryStream.Create;
  try
    var Espia := TEspiaDeDefinidas.Create(Flujo, 16);
    try
      try
        TPersistentCrack(AObj).DefineProperties(Espia);
        Result := Espia.FSinEscritor;
      except
        Result := [];
      end;
    finally
      Espia.Free;
    end;
  finally
    Flujo.Free;
  end;
end;

var
  GVerbose: Boolean = False;
  // la peticion en curso acabo en una excepcion que puede dejar tocado el proceso
  // (RespondeFallo, y cualquiera que el RTL convierte o ve: VigilaLoQueToca): con
  // --serve, RECYCLE= y fuera
  GReciclar: Boolean = False;
  // con --serve (SirveOAtiende): el juez vivo, que atiende una peticion tras otra
  GSirviendo: Boolean = False;
  GVigia: TThread = nil;
  GVigiaPara: TEvent = nil;
  // por la CLASE, no por su nombre: la VCL y FMX tienen clases con el mismo
  // (TCalendar, TMediaPlayer, TWebBrowser...), cada una en su grupo de la RTL,
  // y por el nombre la segunda no se registraba (18-oct-2026)
  GRegistradas: TDictionary<TClass, Boolean>;
  GModulos: TList<HMODULE>;          // paquetes cargados de verdad (su codigo corre)
  GModulosDatos: TDictionary<string, HMODULE>; // paquetes abiertos solo como datos (iconos)
  GConocidos: TStringList;           // rutas de los Known Packages
  GNoSeDejaron: TArray<string>;      // los que fallaron al cargar, con su excepcion
  GPaquetesCargados: Boolean = False;
  // la fase de los paquetes, para el vigia (otro hilo: solo los lee)
  GCargandoPaquetes: Boolean = False;
  GPaquetesHechos, GPaquetesListados: Integer;
  // ...y el paquete en el que esta: un INDICE de GConocidos, que no cambia en
  // el bucle (-1, ninguno). El nombre que reescribe el hilo principal no se
  // puede leer desde el del vigia (C2 del cierre de la 1.26)
  GPaqueteEnCurso: Integer = -1;

{ ---- respuesta ---- }

procedure SinDesbordar(var S: string);
begin
  S := S.Replace(#13#10, ' ').Replace(#10, ' ').Replace(#13, ' ');
end;

procedure Responde(const AClave, AValor: string);
var
  V: string;
begin
  V := AValor;
  SinDesbordar(V);
  Writeln(AClave + V);
  Flush(Output);
end;

procedure Aviso(const S: string);
begin
  Responde(FR_WARNING, S);
end;

procedure RespondeIgnorada(const ACompuesta: string);
begin
  Responde(FR_IGNORED, ACompuesta);
end;


{ EL escritor de un valor <cabeza>|<fichero>|<mensaje en partes> (IGNORED=, NOTLOADED=):
  la cabeza (de quien, o la clase de la excepcion), el fichero que se leia (el de un
  frame o un ancestro, si fue ahi; '' si no hay fichero) y el mensaje en sus partes.
  Su lector es DeCabezaYPartes (Lsp.FormRender). V106 de la 1.23.1: se
  componia a mano en tres sitios. }
function EnCabezaYPartes(const ACabeza, AFichero, AMensaje: string): string;
begin
  Result := ACabeza + FR_PARTES_SEP + AFichero + FR_PARTES_SEP + LecturaEnPartes(AMensaje);
end;

{ EL escritor de ERROR= para una excepcion: 'Clase: mensaje', y la del ayudante
  (ERender) tal cual, que ya lleva su etiqueta. Se componia a mano en tres sitios
  (F2 de los revisores de la 1.33). }
procedure RespondeExcepcion(E: Exception);
begin
  if E is ERender then
    Responde(FR_ERROR, E.Message)
  else
    Responde(FR_ERROR, E.ClassName + ': ' + E.Message);
end;

procedure Traza(const S: string);
begin
  if GVerbose then
  begin
    Writeln('# ' + S);
    Flush(Output);
  end;
end;

{ ---- argumentos ---- }

function TextoDeUso(const AExe: string): string;
begin
  // cinco formas de uso, cada una con el nombre del programa: con uno solo
  // salia "%s --path ..." y el "(No argument for format)" de MsgFmt
  Result := MsgFmt(SF_RENDER_USO_FMT, [AExe, AExe, AExe, AExe, AExe]);
end;

function ArgumentosDelProceso: TArray<string>;
begin
  Result := [];
  for var I := 1 to ParamCount do
    Result := Result + [ParamStr(I)];
end;

function ParseaArgumentosDe(const AArgs: TArray<string>; out AUso: string): string;
var
  I: Integer;
  P: string;

  function Valor: string;
  begin
    if I >= High(AArgs) then
      raise ERender.Create(MsgFmt(SR_RENDER_ARG_SIN_VALOR_FMT, [P]));
    Inc(I);
    Result := AArgs[I];
  end;

  function Entre(const AValor: string; const AOpciones: array of string): string;
  begin
    for var O in AOpciones do
      if SameText(O, AValor) then
        Exit(O);
    raise ERender.Create(MsgFmt(SR_RENDER_ARG_FUERA_FMT, [P, AValor, string.Join('|', AOpciones)]));
  end;

  // el valor de un interruptor si/no (on|off; true|false y 1|0 tambien), UN lector
  function Interruptor: Boolean;
  begin
    var Vi := Entre(Valor, [FR_ARG_SI, FR_ARG_NO, 'true', 'false', '1', '0']);
    Result := (Vi = FR_ARG_SI) or (Vi = 'true') or (Vi = '1');
  end;

begin
  Result := '';
  // antes que nada que pueda fallar: un argumento que este ayudante no conoce
  // tambien es otra version
  Responde(FR_PROTOCOL, IntToStr(FR_PROTOCOLO_VERSION));
  AUso := TextoDeUso(ExtractFileName(ParamStr(0)));
  GPeticion := Default(TPeticion);
  GPeticion.Bds := '37.0';
  GPeticion.Paquetes := FR_AUTO;
  GPeticion.Fidelidad := FR_AUTO;
  GPeticion.Raiz := FR_AUTO;
  // UN solo defecto, el de delphi_designer: off (era on, como el designer, y
  // la tool off - dos defectos para lo mismo: 3.4 de la 1.18.0)
  GPeticion.NoVisuales := False;
  GPeticion.TiempoMs := 60000;
  try
    I := 0;
    while I <= High(AArgs) do
    begin
      P := AArgs[I];
      if P = FR_ARG_PATH then GPeticion.Path := Valor
      else if P = FR_ARG_OUT then GPeticion.Salida := Valor
      else if P = FR_ARG_STYLE then GPeticion.Estilo := Valor
      else if P = FR_ARG_COMPONENT then
      begin
        // Valor avanza al siguiente argumento: se lee UNA vez
        var Comp := Valor;
        GPeticion.Componentes := GPeticion.Componentes + [Comp];
        if Length(GPeticion.Componentes) = 1 then
          GPeticion.Componente := Comp;
      end
      else if P = FR_ARG_BDS then GPeticion.Bds := Valor
      else if P = FR_ARG_BDSROOT then GPeticion.RaizBds := Valor
      else if P = FR_ARG_BPLSUFFIX then GPeticion.SufijoBpl := Valor
      else if P = FR_ARG_KNOWNFILE then GPeticion.FicheroPaquetes := Valor
      else if P = FR_ARG_PACKAGES then GPeticion.Paquetes := Entre(Valor, [FR_AUTO, FR_PAQUETES_NINGUNO, FR_PAQUETES_TODOS])
      else if P = FR_ARG_FIDELITY then GPeticion.Fidelidad := Entre(Valor, [FR_AUTO, FR_FIDELIDAD_WINDOW, FR_FIDELIDAD_PRINT])
      else if P = FR_ARG_ROOT then GPeticion.Raiz := Entre(Valor, [FR_AUTO, FR_RAIZ_FORM, FR_RAIZ_FRAME])
      else if P = FR_ARG_STATE then GPeticion.Estados := GPeticion.Estados + [Valor]
      else if P = FR_ARG_NONVISUAL then GPeticion.NoVisuales := Interruptor
      else if P = FR_ARG_WRITEBACK then GPeticion.Escribe := Interruptor
      else if P = FR_ARG_DROPPED then
      begin
        GPeticion.Soltados := GPeticion.Soltados + [Valor];
        GPeticion.Soltado := GPeticion.Soltados[0];
      end
      else if P = FR_ARG_NEW then
      begin
        GPeticion.Nuevos := GPeticion.Nuevos + [Valor];
        GPeticion.Nuevo := GPeticion.Nuevos[0];
      end
      else if P = FR_ARG_UNPLACED then GPeticion.SinSitio := GPeticion.SinSitio + [Valor]
      else if P = FR_ARG_ASK_EDITORS then GPeticion.PreguntaEditores := Interruptor
      else if P = FR_ARG_CLASS_GROUP then GPeticion.GrupoDeClases := Valor
      else if P = FR_ARG_TEXT_PROPS then GPeticion.PropsDelTexto := Valor.Split([FR_LISTA_SEP], TStringSplitOptions.ExcludeEmpty)
      else if P = FR_ARG_REMOVED then GPeticion.Quitado := Valor
      else if P = FR_ARG_SET then GPeticion.Puestas := GPeticion.Puestas + [Valor]
      else if P = FR_ARG_CONVERT then GPeticion.Convierte := Entre(Valor, [FR_CONVIERTE_TEXTO, FR_CONVIERTE_BINARIO])
      else if P = FR_ARG_UNREADABLE_CLASSES then GPeticion.ClasesSinLeer := True
      else if P = FR_ARG_BOXES then GPeticion.Cajas := True
      else if P = FR_ARG_ORDERS then GPeticion.Ordenes := True
      else if P = FR_ARG_TIMEOUT then GPeticion.TiempoMs := StrToInt(Valor)
      else if P = FR_ARG_PACKAGES_TIMEOUT then GPeticion.TiempoPaquetesMs := StrToInt(Valor)
      else if P = FR_ARG_VERBOSE then GPeticion.Verbose := True
      else if P = FR_ARG_SCALE then
      begin
        // la segunda barrera: el servidor ya la juzga (delphi_designer preview scale=)
        GPeticion.Escala := StrToIntDef(Valor, 0);
        if (GPeticion.Escala < FR_ESCALA_MIN) or (GPeticion.Escala > FR_ESCALA_MAX) then
          raise ERender.Create(MsgFmt(SR_RENDER_ESCALA_FUERA_FMT, [AArgs[I], FR_ESCALA_MIN, FR_ESCALA_MAX]));
      end
      else
        raise ERender.Create(MsgFmt(SR_RENDER_ARG_DESCONOCIDO_FMT, [P]));
      Inc(I);
    end;
    // preguntar a los editores pide sus paquetes: los de una clase estandar se
    // registran en un paquete de diseno, y sin cargarlos (--packages auto con todas
    // las clases conocidas) REQUIRES= salia vacio - un TListView de FMX, al que el IDE
    // le pone tres unidades; medido: 2,1 s mas por juicio (revisor de la 1.32.0)
    if GPeticion.PreguntaEditores and (GPeticion.Paquetes = FR_AUTO) then
      GPeticion.Paquetes := FR_PAQUETES_TODOS;
    if GPeticion.ClasesSinLeer then
      Exit;
    if GPeticion.Path = '' then
      raise ERender.Create(MsgFmt(SR_RENDER_FALTA_ARG_FMT, [FR_ARG_PATH]));
    // el juez no pinta: sin png
    if (GPeticion.Salida = '') and not GPeticion.Escribe and not GPeticion.Cajas then
      raise ERender.Create(MsgFmt(SR_RENDER_FALTA_ARG_FMT, [FR_ARG_OUT]));
    if not TFile.Exists(GPeticion.Path) then
      raise ERender.Create(MsgFmt(SR_RENDER_NO_EXISTE_FMT, [GPeticion.Path]));
    // ...y con una propiedad detras del ultimo punto: Button1.=x llegaba a
    // ObjetoDeRuta con la ruta vacia y leia fuera del array (EAccessViolation,
    // medido en vivo el 18-oct-2026)
    // (por EL lector de la forma, el del servidor: Lsp.DesignerForma; DH7 de la 1.29)
    for var E in GPeticion.Estados do
    begin
      var RutaE, ValorE: string;
      if not LeePuestaDeRuta(E, RutaE, ValorE) then
        raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_FORMA_FMT, [E]));
    end;
    GVerbose := GPeticion.Verbose;
  except
    on E: Exception do
      Result := E.Message;
  end;
end;

function RutaDeComponente(ARaiz, AComp: TComponent): string;
begin
  Result := AComp.Name;
  var O := AComp.Owner;
  while (Result <> '') and (O <> nil) and (O <> ARaiz) and (O.Name <> '') do
  begin
    Result := O.Name + '.' + Result;
    O := O.Owner;
  end;
end;

procedure RespondeCaja(const ARuta, AClase, APadre: string; AX, AY, AAncho, AAlto: Integer; AVisible: Boolean;
  const AContenido, AFichero, AEnFichero, APintada: string);
begin
  Responde(FR_BOX, string.Join(FR_CAMPOS_SEP, [ARuta, AClase, APadre, MedidasEnTexto(AX, AY, AAncho, AAlto),
    IntToStr(Ord(AVisible)), AContenido, AFichero, AEnFichero, APintada]));
end;

procedure RespondeRaiz(const ANombre, AClase: string; AEsFrame: Boolean);
begin
  Responde(FR_ROOT, string.Join(FR_RAIZ_SEP, [ANombre, AClase, (if AEsFrame then FR_RAIZ_FRAME else FR_RAIZ_FORM)]));
end;

procedure RespondePaquetes(ACargados, AConocidos: Integer);
begin
  Responde(FR_PACKAGES, IntToStr(ACargados) + FR_RAZON_SEP + IntToStr(AConocidos));
  for var S in GNoSeDejaron do
    Responde(FR_PACKAGE_FAILED, S);
end;

procedure RespondeRect(const ANombre: string; AX, AY, AAncho, AAlto: Integer);
begin
  Responde(FR_RECT, ANombre + FR_NOMBRE_SEP + MedidasEnTexto(AX, AY, AAncho, AAlto));
end;

procedure RespondeTamano(AAncho, AAlto: Integer);
begin
  Responde(FR_SIZE, IntToStr(AAncho) + FR_TAMANO_SEP + IntToStr(AAlto));
end;

procedure RespondeEscala(APixeles, AUnidades: Integer);
begin
  Responde(FR_SCALE, IntToStr(APixeles) + FR_RAZON_SEP + IntToStr(AUnidades));
end;

procedure RespondeMs(ACarga, APintado: Int64);
begin
  Responde(FR_MS, IntToStr(ACarga) + FR_LISTA_SEP + IntToStr(APintado));
end;

function MedidasEnTexto(AX, AY, AAncho, AAlto: Integer): string;
begin
  Result := string.Join(FR_LISTA_SEP, [IntToStr(AX), IntToStr(AY), IntToStr(AAncho), IntToStr(AAlto)]);
end;

procedure RespondeLoCargado(ACargador: TCargador; ARaiz: TComponent; AEsFrame: Boolean;
  ACargados, AConocidos: Integer; AClaseControl: TClass; var AYaLeido: Boolean);
begin
  if not GPeticion.Escribe then
    ACargador.RehazLosNoVisuales(ARaiz);
  RespondeRaiz(ARaiz.Name, Cabecera(GPeticion.Path).Clase, AEsFrame);
  RespondePaquetes(ACargados, AConocidos);
  Responde(FR_COMPONENTS, IntToStr(ARaiz.ComponentCount));
  RespondeLoLeido(ACargador);
  AYaLeido := True;
  // los no visuales, SIEMPRE: se dibujen o no, el agente sabe que estan
  Responde(FR_NONVISUALS, ListaDeNoVisuales(NoVisualesDe(ARaiz, AClaseControl)));
end;

procedure RespondeElPintado(const AFidelidad: string; AAncho, AAlto: Integer; AMsCarga, AMsPintado: Int64);
begin
  Responde(FR_FIDELITY, AFidelidad);
  RespondeTamano(AAncho, AAlto);
  Responde(FR_CAPTURE, GPeticion.Salida);
  RespondeMs(AMsCarga, AMsPintado);
end;

{ Lo que deja tocado el proceso aunque alguien se lo trague (A5 del revisor de la
  1.32.0): RECYCLE= salia solo de RespondeFallo, y un AV que se tragaba ReaderError
  (el de un paquete), un except nuestro o un doble Free (EInvalidPointer, que no es
  EExternal) dejaban al juez vivo atendiendo a otros. El juez es el RTL, no una
  lista de nuestros except: avisa de CADA excepcion del procesador al convertirla
  (ExceptObjProc) y de cada error de puntero o de memoria (ErrorProc). Con --serve
  se envuelven los dos (VigilaLoQueToca, desde SirveOAtiende) y la peticion acaba
  con RECYCLE=. Los ayudantes son de 32 bits: ahi ExceptObjProc es la funcion de
  SysUtils que da el objeto de una excepcion del sistema. Es el RTL de ESTE exe: la
  que un paquete atrapa y trata dentro, con su copia del RTL (rtl370.bpl), no llega;
  la que sube a un except nuestro (ReaderError, la carga, los editores) si }
type
  TObjetoDeExcepcion = function(P: PExceptionRecord): Exception;
var
  GObjetoDeExcepcionDelRtl: Pointer = nil;
  GErrorDelRtl: procedure(ErrorCode: Byte; ErrorAddr: Pointer) = nil;

// (lo que pasa mientras se cargan los paquetes del IDE, GCargandoPaquetes, no cuenta: la
// carga va UNA vez por proceso y es la de siempre, la del de una vez; contada, un juez
// con paquetes no pasaba de su primera peticion - medido el 7-dic-2026, test_juez_vivo_132
// J1-J3 con los paquetes de esta maquina)
function ObjetoDeExcepcionQueToca(P: PExceptionRecord): Exception;
begin
  if not GCargandoPaquetes then
    GReciclar := True;
  Result := TObjetoDeExcepcion(GObjetoDeExcepcionDelRtl)(P);
end;

procedure ErrorQueToca(ErrorCode: Byte; ErrorAddr: Pointer);
begin
  if not GCargandoPaquetes and (TRuntimeError(ErrorCode) in [reOutOfMemory, reInvalidPtr, reAccessViolation,
     rePrivInstruction, reStackOverflow]) then
    GReciclar := True;
  GErrorDelRtl(ErrorCode, ErrorAddr);
end;

procedure VigilaLoQueToca;
begin
  if GObjetoDeExcepcionDelRtl <> nil then
    Exit;
  GObjetoDeExcepcionDelRtl := ExceptObjProc;
  if GObjetoDeExcepcionDelRtl <> nil then
    ExceptObjProc := @ObjetoDeExcepcionQueToca;
  GErrorDelRtl := ErrorProc;
  if Assigned(GErrorDelRtl) then
    ErrorProc := ErrorQueToca;
end;

function ArrancaAyudanteCon(const AArgs: TArray<string>; out ACodigo: Integer): Boolean;
var
  Uso, Error: string;
begin
  Result := False;
  Error := ParseaArgumentosDe(AArgs, Uso);
  if Error <> '' then
  begin
    Responde(FR_ERROR, Error);
    Writeln(ErrOutput, Uso);
    ACodigo := FR_RC_USAGE;
    Exit;
  end;
  // el juez vivo corre cada peticion en la carpeta de SU etapa, como el de una vez
  // (que arranca en ella): su directorio era la casa del juez, que vive entre
  // peticiones de cualquier sesion, y una ruta relativa del codigo de un componente
  // leia o escribia ahi (A2 del revisor de la 1.32.0). La etapa es la carpeta del
  // form que se pide (CopiaLoQueLee lo pone en su raiz)
  if GSirviendo and (GPeticion.Path <> '') then
    SetCurrentDir(ExtractFilePath(GPeticion.Path));
  // el conversor del IDE no carga ningun form (V71)
  if GPeticion.Convierte <> '' then
  begin
    ACodigo := ConvierteComoElIde;
    Exit;
  end;
  if GPeticion.ClasesSinLeer then
  begin
    ACodigo := ListaClasesSinLeer;
    Exit;
  end;
  ACodigo := FR_RC_OK;
  ArrancaVigia(GPeticion.TiempoMs);
  Result := True;
end;

{ Una linea de la entrada, sin su salto y en UTF-8 (las rutas con acentos llegan
  enteras); False al acabarse (EOF o tubo roto). Por ReadFile: un THandleStream
  sobre un tubo roto devuelve -1, y TStreamReader no lo espera }
function LineaDeLaEntrada(out ALinea: string): Boolean;
var
  B: Byte;
  Leidos: DWORD;
  Bytes: TBytesStream;
begin
  Bytes := TBytesStream.Create;
  try
    Result := True;
    while True do
    begin
      if not ReadFile(GetStdHandle(STD_INPUT_HANDLE), B, 1, Leidos, nil) or (Leidos = 0) then
      begin
        Result := Bytes.Size > 0;
        Break;
      end;
      if B = 10 then
        Break;
      if B <> 13 then
        Bytes.Write(B, 1);
    end;
    ALinea := TEncoding.UTF8.GetString(Bytes.Bytes, 0, Bytes.Size);
  finally
    Bytes.Free;
  end;
end;

function SirveOAtiende(const APrepara: TProc; const AAtiende: TAtiendePeticion): Integer;
var
  Linea: string;
begin
  try
    if (ParamCount <> 1) or (ParamStr(1) <> FR_ARG_SERVE) then
      Exit(AAtiende(ArgumentosDelProceso));
    GSirviendo := True;
    VigilaLoQueToca;
    // su casa: cada peticion corre en su etapa (ArrancaAyudanteCon) y vuelve aqui al
    // acabar - Windows no borra el directorio actual de un proceso vivo, y la etapa se
    // quedaba (medido en el run_all de la candidata, test_designer_orden O15)
    var Casa := GetCurrentDir;
    APrepara();
    Result := FR_RC_OK;
    while LineaDeLaEntrada(Linea) do
    begin
      if Linea.Trim = '' then
        Continue;
      // por EL lector de una lista de textos (Lsp.Json): lo que no lo es no es una
      // peticion, y sin argumentos AAtiende contesta el uso (ERROR=) con su codigo
      var Args: TArray<string>;
      if not ListaDeTextos(Linea, Args) then
        Args := [];
      GReciclar := False;
      var Codigo := AAtiende(Args);
      SetCurrentDir(Casa);
      if GReciclar then
        Responde(FR_RECYCLE, '1');
      Responde(FR_END, IntToStr(Codigo));
      if GReciclar then
        Break;
    end;
  finally
    ParaGuardaDeVentanas;
  end;
end;

function ListaClasesSinLeer: Integer;
var
  Clases, H: HKEY;
  Nombre: array[0..63] of Char;
  N, I, R: DWORD;
begin
  Result := FR_RC_OK;
  if RegOpenKeyEx(HKEY_LOCAL_MACHINE, 'SOFTWARE\Classes\CLSID', 0, KEY_READ, Clases) <> ERROR_SUCCESS then
    Exit(FR_RC_ERROR);
  try
    I := 0;
    while True do
    begin
      N := Length(Nombre);
      R := RegEnumKeyEx(Clases, I, Nombre, N, nil, nil, nil, nil);
      Inc(I);
      if R = ERROR_NO_MORE_ITEMS then
        Break;
      if R <> ERROR_SUCCESS then
        Continue; // un nombre que no cabe no es un CLSID
      R := RegOpenKeyEx(Clases, PChar(string(Nombre) + '\InprocServer32'), 0, KEY_READ, H);
      if R = ERROR_ACCESS_DENIED then
        Responde(FR_UNREADABLE_CLASS, Nombre)
      else if R = ERROR_SUCCESS then
        RegCloseKey(H);
    end;
  finally
    RegCloseKey(Clases);
  end;
end;

{ ---- la ventana de aplicacion de FMX ---- }

var
  GVentanaApp: HWND = 0;
  GFmxDelIde: HMODULE = 0;
  GRegistraDelIde: Pointer = nil;
  GFmxDelIdeSinGancho: Boolean = False; // no exporta el gancho: se queda con la suya
  GFmxDelIdeTrazado: Boolean = False;

function VentanaDeAplicacionOculta: HWND;
begin
  if GVentanaApp = 0 then
    GVentanaApp := CreateWindowEx(WS_EX_TOOLWINDOW, 'STATIC', nil,
      WS_POPUP, 0, 0, 0, 0, 0, 0, HInstance, nil);
  Result := GVentanaApp;
end;

{ La ventana de aplicacion que el fmx del IDE llego a crearse (TFMAppClass)
  mientras su gancho era el del designer: se esconde y deja de ser una
  ventana de aplicacion (segunda barrera de la guarda). No se destruye: es suya. }
function EscondeVentanaDeApp(AVentana: HWND; AParam: LPARAM): BOOL; stdcall;
var
  Clase: array[0..63] of Char;
begin
  Result := True;
  if (GetClassName(AVentana, Clase, Length(Clase)) > 0) and (string(Clase) = 'TFMAppClass') and
     (IsWindowVisible(AVentana) or (GetWindowLong(AVentana, GWL_EXSTYLE) and WS_EX_APPWINDOW <> 0)) then
  begin
    ShowWindow(AVentana, SW_HIDE);
    SetWindowLong(AVentana, GWL_EXSTYLE,
      (GetWindowLong(AVentana, GWL_EXSTYLE) and not WS_EX_APPWINDOW) or WS_EX_TOOLWINDOW);
    Inc(PInteger(AParam)^);
  end;
end;

procedure EnganchaVentanaEnFmxDelIde;
type
  // la forma de FMX.Platform.Win.RegisterApplicationHWNDProc (TApplicationHWNDProc = function: HWND)
  TRegistra = procedure(const Proc: Pointer);
var
  H: HMODULE;
  Escondidas: Integer;
begin
  if GFmxDelIdeSinGancho then
    Exit;
  // lo que naciera entre dos ganchos (dclfmxstd<nnn> pone el suyo al
  // inicializarse y FMX se crea la ventana ahi mismo): escondido ya
  Escondidas := 0;
  EnumThreadWindows(MainThreadID, @EscondeVentanaDeApp, LPARAM(@Escondidas));
  if Escondidas > 0 then
    Traza(Format('%d ventana(s) de aplicacion del fmx del IDE escondida(s)', [Escondidas]));
  // solo cuando un paquete ya lo trajo: traerlo nosotros con LoadLibrary (fuera
  // de LoadPackage) dejaba sus unidades SIN finalizar al salir y cada render
  // con paquetes perdia los 6 atomos de las copias de VCL/FMX (medido el
  // 19-oct-2026: +6 por render; sin la precarga, 0). Lo que nazca antes del
  // gancho ya nace oculto por la guarda de ventanas
  H := GFmxDelIde;
  if H = 0 then
    H := ModuloCargado('^fmx\d+\.bpl$');
  if H = 0 then
    Exit;
  if GFmxDelIde <> H then
  begin
    GFmxDelIde := H;
    GRegistraDelIde := ExportDe(H, 'RegisterApplicationHWNDProc');
  end;
  if GRegistraDelIde = nil then
  begin
    Traza('el fmx del IDE no exporta RegisterApplicationHWNDProc: se queda con su ventana');
    GFmxDelIdeSinGancho := True;
    Exit;
  end;
  try
    TRegistra(GRegistraDelIde)(@VentanaDeAplicacionOculta);
    if not GFmxDelIdeTrazado then
      Traza('ventana de aplicacion enganchada al fmx del IDE');
    GFmxDelIdeTrazado := True;
  except
    on E: Exception do
      Traza('el fmx del IDE aun sin inicializar (' + E.Message + '): al paso siguiente');
  end;
end;

{ ---- guarda de ventanas ---- }

var
  GGuardaCbt: HHOOK = 0;

function CbtGuardaDeVentanas(ACodigo: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
var
  Clase, Titulo: string;
  EsDialogo: Boolean;
begin
  case ACodigo of
    HCBT_CREATEWND:
      begin
        var CS := PCBTCreateWnd(ALParam).lpcs;
        // lpszClass es un nombre o un atomo (la palabra alta a cero): el de
        // los dialogos del sistema es 32770, como nombre '#32770'
        if HiWord(NativeUInt(CS.lpszClass)) <> 0 then
          Clase := string(CS.lpszClass)
        else
          Clase := '#' + IntToStr(LoWord(NativeUInt(CS.lpszClass)));
        EsDialogo := SameText(Clase, '#32770') or SameText(Clase, 'TMessageForm');
        if EsDialogo then
        begin
          if CS.lpszName <> nil then
            Titulo := string(CS.lpszName);
          Aviso(MsgFmt(SN_RENDER_CUADRO_BLOQUEADO_FMT, [Clase, Titulo]));
          Exit(1); // no nace: CreateWindow devuelve 0 y quien lo abria sigue
        end;
        // la ventana de aplicacion de FMX: fuera de la barra y sin activarse.
        // Sobre la VENTANA (AWParam: ya existe, aun sin mostrar), no sobre el
        // CREATESTRUCT: Windows ignora un dwExStyle cambiado en el gancho
        // (medido el 20-oct-2026 con una sonda: nacia con WS_EX_APPWINDOW y
        // se veia en la barra hasta que EscondeVentanaDeApp la escondia; las
        // 3 muestras de 4.043 del corpus y las 2 del 19-oct eran eso)
        if SameText(Clase, 'TFMAppClass') then
          SetWindowLong(AWParam, GWL_EXSTYLE,
            (GetWindowLong(AWParam, GWL_EXSTYLE) and not WS_EX_APPWINDOW) or
            WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE);
      end;
    HCBT_ACTIVATE:
      Exit(1); // ninguna ventana de este proceso se activa: nada roba el foco
  end;
  Result := CallNextHookEx(GGuardaCbt, ACodigo, AWParam, ALParam);
end;

procedure ArrancaGuardaDeVentanas;
begin
  if GGuardaCbt = 0 then
    GGuardaCbt := SetWindowsHookEx(WH_CBT, @CbtGuardaDeVentanas, 0, GetCurrentThreadId);
end;

procedure ParaGuardaDeVentanas;
begin
  if GGuardaCbt <> 0 then
    UnhookWindowsHookEx(GGuardaCbt);
  GGuardaCbt := 0;
end;

{ ---- vigia ---- }

type
  TVigia = class(TThread)
  private
    FMs: Integer;
  protected
    procedure Execute; override;
  end;

procedure TVigia.Execute;
var
  Reloj: TStopwatch;
  Espera: Integer;
begin
  Reloj := TStopwatch.StartNew;
  // la fase de los paquetes con su plazo (--packagestimeout); acabada, lo que
  // queda del render entero
  Espera := FMs;
  if (GPeticion.TiempoPaquetesMs > 0) and (GPeticion.TiempoPaquetesMs < FMs) then
    Espera := GPeticion.TiempoPaquetesMs;
  if GVigiaPara.WaitFor(Espera) <> wrTimeout then
    Exit;
  if (Espera < FMs) and not GCargandoPaquetes and (GVigiaPara.WaitFor(FMs - Espera) <> wrTimeout) then
    Exit;
  if GCargandoPaquetes then
  begin
    var En := GPaqueteEnCurso;
    var Paquete: string := '?';
    if (En >= 0) and (En < GConocidos.Count) then
      Paquete := ExtractFileName(GConocidos[En]);
    Responde(FR_ERROR, MsgFmt(SR_RENDER_PAQUETES_CARGANDO_FMT,
      [Reloj.ElapsedMilliseconds div 1000, GPaquetesHechos, GPaquetesListados, Paquete]));
  end
  else
    Responde(FR_ERROR, MsgFmt(SR_RENDER_TIEMPO_FMT, [FMs]));
  // lo que matamos, lo limpiamos: este proceso no va a finalizar, y sus
  // atomos globales (los del exe y los de cada bpl cargado) se quedarian
  // en la tabla de la sesion para siempre (Lsp.AtomosRtl; 18-oct-2026)
  BorraAtomosPropios;
  TerminateProcess(GetCurrentProcess, FR_RC_TIMEOUT);
end;

procedure ArrancaVigia(AMs: Integer);
begin
  if AMs <= 0 then
    Exit;
  GVigiaPara := TEvent.Create(nil, True, False, '');
  var V := TVigia.Create(True);
  V.FMs := AMs;
  V.FreeOnTerminate := False;
  GVigia := V;
  V.Start;
end;

procedure ParaVigia;
begin
  if GVigiaPara <> nil then
    GVigiaPara.SetEvent;
  if GVigia <> nil then
  begin
    GVigia.WaitFor;
    FreeAndNil(GVigia);
  end;
  FreeAndNil(GVigiaPara);
end;

{ ---- DPI y sesion ---- }

const
  DPI_AWARENESS_CONTEXT_UNAWARE_ = THandle(-1);

function DeclaraAjenoAlDpi: Integer;
type
  TSetCtx = function(ctx: THandle): BOOL; stdcall;
var
  U: HMODULE;
  P: TSetCtx;
  DC: HDC;
begin
  U := GetModuleHandle(user32);
  P := GetProcAddress(U, 'SetProcessDpiAwarenessContext');
  if Assigned(P) then
    P(DPI_AWARENESS_CONTEXT_UNAWARE_);
  DC := GetDC(0);
  try
    Result := GetDeviceCaps(DC, LOGPIXELSX);
  finally
    ReleaseDC(0, DC);
  end;
end;

procedure PonEnDiseno(AComp: TComponent);
begin
  TComponentCrack(AComp).SetDesigning(True);
end;

function SesionActual: Cardinal;
begin
  if not ProcessIdToSessionId(GetCurrentProcessId, Result) then
    Result := High(Cardinal);
end;

{ ---- cabecera, ancestros, frames ---- }

{ Un fichero leido para cargar el form, con la huella de los bytes que se
  usaron, en ALeidos (READ=; B5 rev6 de la 1.18.2): el servidor juzga sin
  el cerrojo y, antes de escribir lo juzgado, vuelve a mirar cada uno - un
  ancestro que otro escritor cambie mientras tanto dejaria un juicio viejo.
  El pedido no se anota: con el juez es la propuesta del servidor, y el
  form de verdad ya lo compara el servidor por sus bytes. Sin ALeidos, nada. }
procedure AnotaLeido(ALeidos: TStrings; const AFichero: string; const ABytes: TBytes);
begin
  if (ALeidos <> nil) and not SameFileName(AFichero, GPeticion.Path) then
    ALeidos.Add(Sha256DeBytes(ABytes) + FR_CAMPOS_SEP + AFichero);
end;

{ El texto de un .pas que decide lo que se carga, anotado en ALeidos: la huella
  ANTES que el texto (que lo decodifica la RTL, sin imitarla): si cambia entre
  las dos lecturas, la huella es la vieja y el servidor da DSGN-144 de mas; al
  reves, aceptaria un juicio de un .pas que ya no esta. }
function TextoDeUnidadAnotada(const APas: string; ALeidos: TStrings): string;
begin
  if ALeidos <> nil then
    AnotaLeido(ALeidos, APas, TFile.ReadAllBytes(APas));
  Result := TFile.ReadAllText(APas);
end;

{ Las lineas de un designer como texto, sea el fichero texto o binario; [] si el IDE no lo toma por un form }
function LineasDelDesigner(const AFichero: string; out ANoLaCargaElIde, ABinario: Boolean): TArray<string>;
var
  Bytes: TBytes;
  Lineas: TStringList;
begin
  Result := [];
  ANoLaCargaElIde := False;
  ABinario := False;
  Lineas := TStringList.Create;
  try
    Bytes := TFile.ReadAllBytes(AFichero);
    // uno que el lector de forms del IDE no toma por texto (un UTF-16 o un
    // UTF-32: el juez de la casa, Lsp.DesignerForma) no tiene raiz que leer, y
    // quien indexa la carpeta lo nombra. TStringList si lee el UTF-16: el
    // ancestro se cargaba convertido, o en UTF-32 salia "sin fichero en la
    // carpeta" (A28 de la 1.23)
    if ElIdeNoLoTomaPorForm(Bytes) then
    begin
      ANoLaCargaElIde := True;
      Exit;
    end;
    // la forma por el lector de la casa (Lsp.DesignerForma): el binario del
    // IDE lleva cabecera de recurso, y un texto UTF-16 empieza por FF FE
    if DesignerShapeOf(Bytes) <> dsText then
    begin
      ABinario := True;
      // EL conversor de la casa, el del servidor (P10 de la segunda revision
      // de la 1.17.0: este ayudante tenia el suyo)
      Lineas.Text := DesignerBinarioATexto(Bytes);
    end
    else
      Lineas.LoadFromFile(AFichero);
    Result := Lineas.ToStringArray;
  finally
    Lineas.Free;
  end;
end;

function Cabecera(const AFichero: string): TCabecera;
begin
  Result := Default(TCabecera);
  var Lineas := LineasDelDesigner(AFichero, Result.NoLaCargaElIde, Result.Binario);
  if Result.NoLaCargaElIde then
    Exit;
  // EL lector de la raiz (Lsp.DesignerForma), el del servidor: la primera
  // linea no vacia, si es de objeto - aqui se tomaba la primera linea de
  // objeto de CUALQUIER sitio, la de uno anidado tambien (P10); y por
  // LineaDeObjeto: con \w un nombre con acento se cortaba (1.17.0)
  LineaRaizDeDesigner(Lineas, Result.Palabra, Result.Nombre, Result.Clase);
end;

function AncestroDeClase(const AFichero, AClase: string; ALeidos: TStrings): string;
var
  Pas: string;
begin
  Result := '';
  Pas := UnidadDeDesigner(AFichero);
  if not TFile.Exists(Pas) or EsEnlace(Pas) then
    Exit;
  // por EL lector de declaraciones del servidor (Lsp.PascalDecl), el de
  // check-binding y el de la cadena de ancestros del servidor: era una regex
  // propia de 'TX = class(TY)' (R7 del revisor del paisaje de la 1.27). Con la
  // unidad delante (Vcl.Forms.TForm), su ultimo trozo; la raiz, form o frame, ya
  // la manda el servidor con --root (revision de la 1.17.0)
  var U := LeeFuentePascal(TextoDeUnidadAnotada(Pas, ALeidos));
  try
    // el mismo que el servidor (AncestroDelForm): C30 de la 1.28
    Result := AncestroSimple(U, AClase);
  finally
    U.Free;
  end;
end;

{ La VISTA de un form FMX (<unidad>.<Vista>.fmx): su ancestro es el maestro
  (<unidad>.fmx), y eso lo DICE el IDE en el .pas del maestro, con
  la directiva R '*.<Vista>.fmx ...' - por EL lector de directivas (Lsp.Pascal.
  DirectivasPascal: una comentada no cuenta). El IDE carga la vista ENCIMA de
  su maestro; leida sola, cada 'inherited' daba "Ancestor for X not found" y el
  lint decia que no cargaba (31 de las 78 vistas de los Samples, medido el
  18-oct-2026). '' si no es una vista que el .pas del maestro declare. Con
  ALeidos, el .pas leido se anota con su huella (READ=). }
function MaestroDeVista(const AFichero: string; ALeidos: TStrings): string;
var
  Maestro, Pas: string;
begin
  Result := '';
  Maestro := MaestroPorNombre(AFichero);
  if Maestro = '' then
    Exit;
  Pas := UnidadDeDesigner(Maestro);
  if not TFile.Exists(Maestro) or EsEnlace(Maestro) or not TFile.Exists(Pas) or EsEnlace(Pas) then
    Exit;
  // EL juez de "es una vista", el mismo del servidor (Lsp.DesignerForma.
  // VistasDeUnidad, V122 de la 1.23.1)
  for var V in VistasDeUnidad(Pas, TextoDeUnidadAnotada(Pas, ALeidos)) do
    if SameText(ExtractFileName(V), ExtractFileName(AFichero)) then
      Exit(Maestro);
end;

function EsFrame(const AFichero, AClase: string; AFrame: TClass): Boolean;
var
  C: TPersistentClass;
begin
  if GPeticion.Raiz = FR_RAIZ_FRAME then
    Exit(True);
  if GPeticion.Raiz = FR_RAIZ_FORM then
    Exit(False);
  // sin --root (el servidor no lo sabe, o llama otro): la clase CARGADA del
  // ancestro - la del marco o la de un paquete -, no su nombre ('frame' en
  // el nombre era un frame, y un TMainframeForm tambien). Una base que no
  // esta cargada (del usuario, de otra unidad) no se sabe: se lee en la form
  C := GetClass(AncestroDeClase(AFichero, AClase));
  Result := (C <> nil) and C.InheritsFrom(AFrame);
end;

{ ---- paquetes del IDE ---- }

var
  GPaqueteActual: string;

procedure Apunta(const AClases: array of TComponentClass);
begin
  for var C in AClases do
  begin
    if (C = nil) or GRegistradas.ContainsKey(C) then
      Continue;
    try
      System.Classes.RegisterClass(C);
      GRegistradas.Add(C, True);
    except
      on E: Exception do
        Traza(Format('%s: RegisterClass(%s): %s', [GPaqueteActual, C.ClassName, E.Message]));
    end;
  end;
end;

procedure ApuntaComponentes(const Page: string; const ComponentClasses: array of TComponentClass);
begin
  Apunta(ComponentClasses);
end;

procedure ApuntaSinIcono(const ComponentClasses: array of TComponentClass);
begin
  Apunta(ComponentClasses);
end;

procedure ApuntaNoActiveX(const ComponentClasses: array of TComponentClass; AxRegType: TActiveXRegType);
begin
end;

procedure ApuntaAcciones(const CategoryName: string; const AClasses: array of TBasicActionClass;
  Resource: TComponentClass);
begin
  for var C in AClasses do
    if (C <> nil) and not GRegistradas.ContainsKey(C) then
    begin
      System.Classes.RegisterClass(C);
      GRegistradas.Add(C, True);
    end;
end;

procedure DesapuntaAcciones(const AClasses: array of TBasicActionClass);
begin
end;

function RaizDelIde(const ABds: string): string;
begin
  if GPeticion.RaizBds = '' then
    raise ERender.Create(MsgFmt(SR_RENDER_SIN_IDE_FMT, [ABds]));
  Result := IncludeTrailingPathDelimiter(GPeticion.RaizBds);
end;

{ Los paquetes, de la lista que da el servidor (Lsp.FormRender.PaquetesDelIde:
  los de su IDE sin los desactivados, ya con su ruta): dentro del contenedor
  no se lee el registro del usuario (V65 de la 1.24, medido) }
procedure LeeConocidos;
begin
  if GConocidos <> nil then
    Exit;
  GConocidos := TStringList.Create;
  if GPeticion.FicheroPaquetes <> '' then
    GConocidos.LoadFromFile(GPeticion.FicheroPaquetes);
end;

{ Lo que hace el IDE tras LoadPackage y nadie mas hace: llamar al Register de
  cada unidad del paquete por su simbolo decorado '@Unidad@Register$qqrv'
  (los puntos de la unidad son '@', cada tramo Mayuscula-minusculas). }
procedure ApuntaUnidad(const Name: string; NameType: TNameType; Flags: Byte; Param: Pointer);
begin
  if NameType = ntContainsUnit then
    TStringList(Param).Add(Name);
end;

function NombreDecorado(const AUnidad: string): string;
begin
  Result := '@';
  for var Seg in AUnidad.Split(['.']) do
    if Seg <> '' then
      // la decoracion de dcc, en ASCII (UpperCase/LowerCase): con .ToUpper/
      // .ToLower y el turco, System.UITypes daba @System@U<i sin punto>types@ y
      // el Register no se encontraba (V108 de la 1.23.1)
      Result := Result + UpperCase(Seg.Substring(0, 1)) + LowerCase(Seg.Substring(1)) + '@';
  Result := Result + 'Register$qqrv';
end;

procedure LlamaRegisters(H: HMODULE);
var
  Unidades: TStringList;
  Flags: Integer;
  P: Pointer;
begin
  Unidades := TStringList.Create;
  try
    GetPackageInfo(H, Unidades, Flags, ApuntaUnidad);
    for var U in Unidades do
    begin
      P := GetProcAddress(H, PAnsiChar(AnsiString(NombreDecorado(U))));
      if P = nil then
        Continue;
      try
        TProcedure(P)();
      except
        on E: Exception do
          Traza(Format('%s: %s.Register: %s: %s', [GPaqueteActual, U, E.ClassName, E.Message]));
      end;
    end;
  finally
    Unidades.Free;
  end;
end;

var
  // 'TClaseBase=TClaseDelModulo' de cada RegisterCustomModule de los paquetes
  GModulosDeDiseno: TStringList;

{ El RegisterCustomModuleProc del IDE (DesignIntf.TRegisterCustomModuleProc):
  lo que un paquete registra como raiz de un designer propio - un TWebModule,
  un modulo remoto -, con la clase de su modulo de diseno (AModulo, un
  TCustomModuleClass: aqui no se enlaza DesignIntf) }
type
  TApuntaModulo = procedure(AGrupo: Integer; ABase: TComponentClass; AModulo: TClass);
  TApuntaEditorDeSeleccion = procedure(AClase: TClass; AEditor: TClass);
var
  // los ganchos que ya tenia DesignIntf al poner los nuestros (PonGanchos): el de
  // designide (DesignEditors) llena SU lista de editores de seleccion, la que lee su
  // GetSelectionEditors; pisado sin mas, esa lista quedaba a nil en el ayudante
  // (revisor de la 1.32.0). Los nuestros apuntan y siguen con el
  GModuloDelIde: TApuntaModulo;
  GEditorDeSeleccionDelIde: TApuntaEditorDeSeleccion;

procedure ApuntaModulo(AGrupo: Integer; ABase: TComponentClass; AModulo: TClass);
begin
  if (ABase <> nil) and (AModulo <> nil) then
    GModulosDeDiseno.Values[ABase.ClassName] := AModulo.ClassName;
  if Assigned(GModuloDelIde) then
    GModuloDelIde(AGrupo, ABase, AModulo);
end;

{ La variable RegisterCustomModuleProc de DesignIntf, por el simbolo que
  exporta el paquete que la tiene (designide, que llega como dependencia de
  los de diseno): el ayudante no enlaza DesignIntf. nil si no esta cargado. }
{ Los modulos cargados en este proceso (EnumProcessModules), TODOS: en Bytes
  devuelve lo que NECESITA, no lo que copio, y un bucle hasta ahi sobre un
  array fijo leia fuera de el con mas de 1024 modulos (revision 19-oct-2026);
  aqui se vuelve a pedir con sitio para todos y se recorta a lo copiado }
function ModulosDelProceso: TArray<HMODULE>;
var
  Bytes: DWORD;
begin
  SetLength(Result, 1024);
  if not EnumProcessModules(GetCurrentProcess, @Result[0], Length(Result) * SizeOf(HMODULE), Bytes) then
    Exit(nil);
  if Bytes > DWORD(Length(Result) * SizeOf(HMODULE)) then
  begin
    SetLength(Result, Bytes div SizeOf(HMODULE));
    if not EnumProcessModules(GetCurrentProcess, @Result[0], Length(Result) * SizeOf(HMODULE), Bytes) then
      Exit(nil);
    if Bytes > DWORD(Length(Result) * SizeOf(HMODULE)) then
      Bytes := Length(Result) * SizeOf(HMODULE);
  end;
  SetLength(Result, Bytes div SizeOf(HMODULE));
end;

function VariableDeDesignIntf(const ASimbolo: AnsiString): PPointer;
begin
  for var M in ModulosDelProceso do
  begin
    Result := GetProcAddress(M, PAnsiChar(ASimbolo));
    if Result <> nil then
      Exit;
  end;
  Result := nil;
end;

type
  { La forma de DesignIntf.TBaseSelectionEditor sin enlazar DesignIntf: su
    constructor virtual, el PRIMERO que declara sobre TInterfacedObject, recibe
    el IDesigner. Llamado por la referencia a la clase que se registro, el VMT
    despacha al suyo; aqui el IDesigner va nil (no hay disenador) }
  TEditorDeSeleccion = class(TInterfacedObject)
  public
    constructor Create(const ADesigner: IInterface); virtual;
  end;
  TClaseEditorDeSeleccion = class of TEditorDeSeleccion;

  { DesignIntf.ISelectionEditor, por su GUID y el orden de sus metodos (sus
    parametros de interfaz, como IInterface: el mismo puntero) }
  IEditorDeSeleccion = interface
    ['{B91F7A78-BB2C-45D9-957A-8A45A2D30435}']
    procedure ExecuteVerb(Index: Integer; const List: IInterface);
    function GetVerb(Index: Integer): string;
    function GetVerbCount: Integer;
    procedure PrepareItem(Index: Integer; const AItem: IInterface);
    procedure RequiresUnits(Proc: TGetStrProc);
  end;

  { Lo que dice RequiresUnits (un TGetStrProc es un metodo), cada una una vez }
  TUnidadesPedidas = class
    Lista: TStringList;
    procedure Apunta(const S: string);
  end;

  { DesignIntf.IDesigner ENTERO, interfaz a interfaz (IDesigner60, 70, 80, 100,
    170, 200, 290 e IDesigner), con sus GUID y sus metodos con sus firmas, en su
    orden (copiados de ToolsAPI\DesignIntf.pas; un tipo de DesignIntf, por uno de
    su tamano y su paso: una interfaz, IInterface; un objeto, TObject; un metodo de
    objeto, TGetStrProc). Es el vtable que ve un editor de seleccion en su
    Designer, y un Supports por cualquiera de sus GUID lo encuentra. Lo que leen
    los de RequiresUnits: Designer.Root (el de LiveBindings, los componentes del
    form, Property Editors\BindCompReg.pas; el de FireDAC, su GetDefaultProvider;
    sin disenador, acceso a nil), Designer.ActiveClassGroup y DesignerExtention
    (el framework: los de LiveBindings, y el de FireDAC para un TFDConnection o un
    TFDQuery). Hasta GetRoot solo, un TFDConnection saltaba a la entrada 52 de una
    tabla de 47: "Execution of address", medido el 7-dic-2026 }
  IDisenador60 = interface
    ['{A29C6480-D4AF-11D3-BA96-0080C78ADCDB}']
    procedure Activate;
    procedure Modified;
    function CreateMethod(const Name: string; TypeData: PTypeData): TMethod; overload;
    function GetMethodName(const Method: TMethod): string;
    procedure GetMethods(TypeData: PTypeData; Proc: TGetStrProc); overload;
    function GetPathAndBaseExeName: string;
    function GetPrivateDirectory: string;
    function GetBaseRegKey: string;
    function GetIDEOptions: TObject;
    procedure GetSelections(const List: IInterface);
    function MethodExists(const Name: string): Boolean;
    procedure RenameMethod(const CurName, NewName: string);
    procedure SelectComponent(Instance: TPersistent); overload;
    procedure SetSelections(const List: IInterface);
    procedure ShowMethod(const Name: string);
    procedure GetComponentNames(TypeData: PTypeData; Proc: TGetStrProc);
    function GetComponent(const Name: string): TComponent;
    function GetComponentName(Component: TComponent): string;
    function GetObject(const Name: string): TPersistent;
    function GetObjectName(Instance: TPersistent): string;
    procedure GetObjectNames(TypeData: PTypeData; Proc: TGetStrProc);
    function MethodFromAncestor(const Method: TMethod): Boolean;
    function CreateComponent(ComponentClass: TComponentClass; Parent: TComponent;
      Left, Top, Width, Height: Integer): TComponent;
    function CreateCurrentComponent(Parent: TComponent; const Rect: TRect): TComponent;
    function IsComponentLinkable(Component: TComponent): Boolean;
    function IsComponentHidden(Component: TComponent): Boolean;
    procedure MakeComponentLinkable(Component: TComponent);
    procedure Revert(Instance: TPersistent; PropInfo: PPropInfo);
    function GetIsDormant: Boolean;
    procedure GetProjectModules(Proc: TGetStrProc);
    function GetAncestorDesigner: IInterface;
    function IsSourceReadOnly: Boolean;
    function GetScrollRanges(const ScrollPosition: TPoint): TPoint;
    procedure Edit(const Component: TComponent);
    procedure ChainCall(const MethodName, InstanceName, InstanceMethod: string;
      TypeData: PTypeData); overload;
    procedure ChainCall(const MethodName, InstanceName, InstanceMethod: string;
      const AEventInfo: IInterface); overload;
    procedure CopySelection;
    procedure CutSelection;
    function CanPaste: Boolean;
    procedure PasteSelection;
    procedure DeleteSelection(ADoAll: Boolean);
    procedure ClearSelection;
    procedure NoSelection;
    procedure ModuleFileNames(var ImplFileName, IntfFileName, FormFileName: string);
    function GetRootClassName: string;
    function UniqueName(const BaseName: string): string;
    function GetRoot: TComponent;
    function GetShiftState: TShiftState;
    procedure ModalEdit(EditKey: Char; const ReturnWindow: IInterface);
    procedure SelectItemName(const PropertyName: string);
    procedure Resurrect;
  end;
  IDisenador70 = interface(IDisenador60)
    ['{2F704CE2-7614-4AAF-B177-357D00D9634B}']
    function GetActiveClassGroup: TPersistentClass;
    function FindRootAncestor(const AClassName: string): TComponent;
  end;
  IDisenador80 = interface(IDisenador70)
    ['{BCE34322-B22A-4494-BEA5-5B2B9754DE36}']
    function CreateMethod(const Name: string; const AEventInfo: IInterface): TMethod; overload;
    procedure GetMethods(const AEventInfo: IInterface; Proc: TGetStrProc); overload;
    procedure SelectComponent(const ADesignObject: IInterface); overload;
  end;
  IDisenador100 = interface(IDisenador80)
    ['{55501C77-FE8D-4844-A407-A7F90F7D5303}']
    function GetDesignerExtension: string;
  end;
  IDisenador170 = interface(IDisenador100)
    ['{17ACD4A3-ED00-483E-8480-B5FBD4589440}']
    function GetAppDataDirectory(Local: Boolean = False): string;
  end;
  IDisenador200 = interface(IDisenador170)
    ['{4B854DD8-2C2C-455A-B1DC-08AAED7370A6}']
    function GetCurrentParent: TComponent;
  end;
  IDisenador290 = interface(IDisenador200)
    ['{15F03ED4-C151-4401-818E-057CB227C042}']
    function CreateCurrentComponentScaled(Parent: TComponent; const Rect: TRect; ScaleRect: Boolean): TComponent;
  end;
  IDisenadorMinimo = interface(IDisenador290)
    ['{93F3FCBC-968E-45A9-9641-609E8FB3AC60}']
    function CreateChild(ComponentClass: TComponentClass; Parent: TComponent): TComponent;
  end;

  { Un disenador que solo sabe del form cargado (ARaiz): lo que pregunta contesta
    sobre el; lo que haria algo (crear, borrar, seleccionar, renombrar) no hace nada.
    Para preguntar a un editor de seleccion lo que pide (UnidadesQuePide) }
  TDisenadorMinimo = class(TInterfacedObject, IDisenadorMinimo, IDisenador290, IDisenador200,
    IDisenador170, IDisenador100, IDisenador80, IDisenador70, IDisenador60)
  private
    FRaiz: TComponent;
  public
    constructor Create(ARaiz: TComponent);
    procedure Activate;
    procedure Modified;
    function CreateMethod(const Name: string; TypeData: PTypeData): TMethod; overload;
    function GetMethodName(const Method: TMethod): string;
    procedure GetMethods(TypeData: PTypeData; Proc: TGetStrProc); overload;
    function GetPathAndBaseExeName: string;
    function GetPrivateDirectory: string;
    function GetBaseRegKey: string;
    function GetIDEOptions: TObject;
    procedure GetSelections(const List: IInterface);
    function MethodExists(const Name: string): Boolean;
    procedure RenameMethod(const CurName, NewName: string);
    procedure SelectComponent(Instance: TPersistent); overload;
    procedure SetSelections(const List: IInterface);
    procedure ShowMethod(const Name: string);
    procedure GetComponentNames(TypeData: PTypeData; Proc: TGetStrProc);
    function GetComponent(const Name: string): TComponent;
    function GetComponentName(Component: TComponent): string;
    function GetObject(const Name: string): TPersistent;
    function GetObjectName(Instance: TPersistent): string;
    procedure GetObjectNames(TypeData: PTypeData; Proc: TGetStrProc);
    function MethodFromAncestor(const Method: TMethod): Boolean;
    function CreateComponent(ComponentClass: TComponentClass; Parent: TComponent;
      Left, Top, Width, Height: Integer): TComponent;
    function CreateCurrentComponent(Parent: TComponent; const Rect: TRect): TComponent;
    function IsComponentLinkable(Component: TComponent): Boolean;
    function IsComponentHidden(Component: TComponent): Boolean;
    procedure MakeComponentLinkable(Component: TComponent);
    procedure Revert(Instance: TPersistent; PropInfo: PPropInfo);
    function GetIsDormant: Boolean;
    procedure GetProjectModules(Proc: TGetStrProc);
    function GetAncestorDesigner: IInterface;
    function IsSourceReadOnly: Boolean;
    function GetScrollRanges(const ScrollPosition: TPoint): TPoint;
    procedure Edit(const Component: TComponent);
    procedure ChainCall(const MethodName, InstanceName, InstanceMethod: string;
      TypeData: PTypeData); overload;
    procedure ChainCall(const MethodName, InstanceName, InstanceMethod: string;
      const AEventInfo: IInterface); overload;
    procedure CopySelection;
    procedure CutSelection;
    function CanPaste: Boolean;
    procedure PasteSelection;
    procedure DeleteSelection(ADoAll: Boolean);
    procedure ClearSelection;
    procedure NoSelection;
    procedure ModuleFileNames(var ImplFileName, IntfFileName, FormFileName: string);
    function GetRootClassName: string;
    function UniqueName(const BaseName: string): string;
    function GetRoot: TComponent;
    function GetShiftState: TShiftState;
    procedure ModalEdit(EditKey: Char; const ReturnWindow: IInterface);
    procedure SelectItemName(const PropertyName: string);
    procedure Resurrect;
    function GetActiveClassGroup: TPersistentClass;
    function FindRootAncestor(const AClassName: string): TComponent;
    function CreateMethod(const Name: string; const AEventInfo: IInterface): TMethod; overload;
    procedure GetMethods(const AEventInfo: IInterface; Proc: TGetStrProc); overload;
    procedure SelectComponent(const ADesignObject: IInterface); overload;
    function GetDesignerExtension: string;
    function GetAppDataDirectory(Local: Boolean = False): string;
    function GetCurrentParent: TComponent;
    function CreateCurrentComponentScaled(Parent: TComponent; const Rect: TRect; ScaleRect: Boolean): TComponent;
    function CreateChild(ComponentClass: TComponentClass; Parent: TComponent): TComponent;
  end;

constructor TDisenadorMinimo.Create(ARaiz: TComponent);
begin
  inherited Create;
  FRaiz := ARaiz;
end;

procedure TDisenadorMinimo.Activate; begin end;
procedure TDisenadorMinimo.Modified; begin end;
function TDisenadorMinimo.CreateMethod(const Name: string; TypeData: PTypeData): TMethod;
begin
  Result := Default(TMethod);
end;
function TDisenadorMinimo.GetMethodName(const Method: TMethod): string; begin Result := ''; end;
procedure TDisenadorMinimo.GetMethods(TypeData: PTypeData; Proc: TGetStrProc); begin end;
function TDisenadorMinimo.GetPathAndBaseExeName: string; begin Result := ''; end;
function TDisenadorMinimo.GetPrivateDirectory: string; begin Result := ''; end;
function TDisenadorMinimo.GetBaseRegKey: string; begin Result := ''; end;
function TDisenadorMinimo.GetIDEOptions: TObject; begin Result := nil; end;
procedure TDisenadorMinimo.GetSelections(const List: IInterface); begin end;
function TDisenadorMinimo.MethodExists(const Name: string): Boolean; begin Result := False; end;
procedure TDisenadorMinimo.RenameMethod(const CurName, NewName: string); begin end;
procedure TDisenadorMinimo.SelectComponent(Instance: TPersistent); begin end;
procedure TDisenadorMinimo.SetSelections(const List: IInterface); begin end;
procedure TDisenadorMinimo.ShowMethod(const Name: string); begin end;
procedure TDisenadorMinimo.GetComponentNames(TypeData: PTypeData; Proc: TGetStrProc); begin end;
function TDisenadorMinimo.GetComponent(const Name: string): TComponent;
begin
  Result := nil;
  if FRaiz <> nil then
    Result := FRaiz.FindComponent(Name);
end;
function TDisenadorMinimo.GetComponentName(Component: TComponent): string;
begin
  Result := '';
  if Component <> nil then
    Result := Component.Name;
end;
function TDisenadorMinimo.GetObject(const Name: string): TPersistent; begin Result := GetComponent(Name); end;
function TDisenadorMinimo.GetObjectName(Instance: TPersistent): string;
begin
  Result := '';
  if Instance is TComponent then
    Result := TComponent(Instance).Name;
end;
procedure TDisenadorMinimo.GetObjectNames(TypeData: PTypeData; Proc: TGetStrProc); begin end;
function TDisenadorMinimo.MethodFromAncestor(const Method: TMethod): Boolean; begin Result := False; end;
function TDisenadorMinimo.CreateComponent(ComponentClass: TComponentClass; Parent: TComponent;
  Left, Top, Width, Height: Integer): TComponent;
begin
  Result := nil;
end;
function TDisenadorMinimo.CreateCurrentComponent(Parent: TComponent; const Rect: TRect): TComponent;
begin
  Result := nil;
end;
function TDisenadorMinimo.IsComponentLinkable(Component: TComponent): Boolean; begin Result := False; end;
function TDisenadorMinimo.IsComponentHidden(Component: TComponent): Boolean; begin Result := False; end;
procedure TDisenadorMinimo.MakeComponentLinkable(Component: TComponent); begin end;
procedure TDisenadorMinimo.Revert(Instance: TPersistent; PropInfo: PPropInfo); begin end;
function TDisenadorMinimo.GetIsDormant: Boolean; begin Result := False; end;
procedure TDisenadorMinimo.GetProjectModules(Proc: TGetStrProc); begin end;
function TDisenadorMinimo.GetAncestorDesigner: IInterface; begin Result := nil; end;
function TDisenadorMinimo.IsSourceReadOnly: Boolean; begin Result := True; end;
function TDisenadorMinimo.GetScrollRanges(const ScrollPosition: TPoint): TPoint; begin Result := ScrollPosition; end;
procedure TDisenadorMinimo.Edit(const Component: TComponent); begin end;
procedure TDisenadorMinimo.ChainCall(const MethodName, InstanceName, InstanceMethod: string;
  TypeData: PTypeData);
begin
end;
procedure TDisenadorMinimo.ChainCall(const MethodName, InstanceName, InstanceMethod: string;
  const AEventInfo: IInterface);
begin
end;
procedure TDisenadorMinimo.CopySelection; begin end;
procedure TDisenadorMinimo.CutSelection; begin end;
function TDisenadorMinimo.CanPaste: Boolean; begin Result := False; end;
procedure TDisenadorMinimo.PasteSelection; begin end;
procedure TDisenadorMinimo.DeleteSelection(ADoAll: Boolean); begin end;
procedure TDisenadorMinimo.ClearSelection; begin end;
procedure TDisenadorMinimo.NoSelection; begin end;
procedure TDisenadorMinimo.ModuleFileNames(var ImplFileName, IntfFileName, FormFileName: string); begin end;
function TDisenadorMinimo.GetRootClassName: string;
begin
  Result := '';
  if FRaiz <> nil then
    Result := FRaiz.ClassName;
end;
function TDisenadorMinimo.UniqueName(const BaseName: string): string; begin Result := BaseName; end;
function TDisenadorMinimo.GetRoot: TComponent; begin Result := FRaiz; end;
function TDisenadorMinimo.GetShiftState: TShiftState; begin Result := []; end;
procedure TDisenadorMinimo.ModalEdit(EditKey: Char; const ReturnWindow: IInterface); begin end;
procedure TDisenadorMinimo.SelectItemName(const PropertyName: string); begin end;
procedure TDisenadorMinimo.Resurrect; begin end;
{ El grupo de clases del form, el que el IDE da por el de su disenador: el de la
  clase de la raiz (el framework la agrupa: StartClassGroup de Vcl.Controls o de
  FMX.Types). Un data module cae en el grupo por defecto (TPersistent, TRegGroups);
  el IDE le da el de su directiva %CLASSGROUP, que el servidor lee y pasa
  (--classgroup): uno neutro, TPersistent; si no, el activo de este proceso, el de su
  framework, con el que el servidor eligio este ayudante (el VCL o el FMX) }
function TDisenadorMinimo.GetActiveClassGroup: TPersistentClass;
begin
  if SameText(GPeticion.GrupoDeClases, FR_GRUPO_NEUTRO) then
    Exit(TPersistent);
  Result := nil;
  if FRaiz <> nil then
    Result := ClassGroupOf(FRaiz);
  if (Result = nil) or (Result = TPersistent) then
    Result := ActiveClassGroup;
end;
function TDisenadorMinimo.FindRootAncestor(const AClassName: string): TComponent; begin Result := nil; end;
function TDisenadorMinimo.CreateMethod(const Name: string; const AEventInfo: IInterface): TMethod;
begin
  Result := Default(TMethod);
end;
procedure TDisenadorMinimo.GetMethods(const AEventInfo: IInterface; Proc: TGetStrProc); begin end;
procedure TDisenadorMinimo.SelectComponent(const ADesignObject: IInterface); begin end;
{ La extension del fichero del form, sin el punto, como la da el IDE (dfm, fmx);
  quien la pregunta la compara sin mayusculas (SameText en BindCompReg) }
function TDisenadorMinimo.GetDesignerExtension: string;
begin
  Result := ExtractFileExt(GPeticion.Path).TrimLeft(['.']);
end;
function TDisenadorMinimo.GetAppDataDirectory(Local: Boolean): string; begin Result := ''; end;
function TDisenadorMinimo.GetCurrentParent: TComponent; begin Result := FRaiz; end;
function TDisenadorMinimo.CreateCurrentComponentScaled(Parent: TComponent; const Rect: TRect;
  ScaleRect: Boolean): TComponent;
begin
  Result := nil;
end;
function TDisenadorMinimo.CreateChild(ComponentClass: TComponentClass; Parent: TComponent): TComponent;
begin
  Result := nil;
end;

constructor TEditorDeSeleccion.Create(const ADesigner: IInterface);
begin
  inherited Create;
end;

procedure TUnidadesPedidas.Apunta(const S: string);
begin
  if (S.Trim <> '') and (Lista.IndexOf(S.Trim) < 0) then
    Lista.Add(S.Trim);
end;

var
  // cada RegisterSelectionEditor de los paquetes: la clase y su editor, en orden
  GEditoresDeSeleccion: TList<TPair<TClass, TClass>>;

{ El RegisterSelectionEditorProc del IDE (DesignIntf.TRegisterSelectionEditorProc):
  el editor de seleccion de una clase, el que dice por RequiresUnits las unidades
  que el IDE pone en el uses al soltar uno (los tipos de sus eventos: FireDAC pide
  las suyas). AEditor es un TSelectionEditorClass: aqui no se enlaza DesignIntf }
procedure ApuntaEditorDeSeleccion(AClase: TClass; AEditor: TClass);
begin
  if (AClase <> nil) and (AEditor <> nil) then
    GEditoresDeSeleccion.Add(TPair<TClass, TClass>.Create(AClase, AEditor));
  if Assigned(GEditorDeSeleccionDelIde) then
    GEditorDeSeleccionDelIde(AClase, AEditor);
end;

{ LISTA QUE IMITA A UN JUEZ, declarada (revisor de la 1.32.0): que editores se le
  preguntan a una clase lo decide en el IDE DesignEditors.GetSelectionEditors (de
  designide, en este proceso); aqui se repite su regla - el orden de registro y
  InheritsFrom, TSelectionEditorDefinition.Matches - porque llamarlo pide enlazar
  DesignIntf o su nombre decorado, y porque el suyo es todo o nada: un editor que
  falla tumbaba a los demas. Si el IDE cambia su regla, esta se queda atras.
  Las unidades que piden los editores de seleccion registrados para la clase de
  AObj o para una antecesora (RequiresUnits), sin repetir, separadas por
  FR_LISTA_SEP: lo que el IDE anade al uses al soltarlo, ademas de la unidad de su
  clase (DesignIntf lo documenta). Un editor que no se deja crear ni preguntar va
  en ASinPreguntar (<editor>:<clase para la que se registro>, separados por
  FR_LISTA_SEP) y en la traza: el IDE le pasa su IDesigner, aqui nil, y el de
  FireDAC lo usa (medido el 7-dic-2026: acceso a nil en su RequiresUnits). Por eso
  se le da uno minimo (TDisenadorMinimo) cuyo Root es el form cargado, ARaiz. Los
  que se preguntan, con la regla del IDE: su orden de registro y InheritsFrom
  (DesignEditors, TSelectionEditorDefinition.Matches) }
function UnidadesQuePide(AObj, ARaiz: TComponent; out ASinPreguntar: string): string;
var
  Pedidas: TUnidadesPedidas;
  Disenador: IDisenadorMinimo;
begin
  Disenador := TDisenadorMinimo.Create(ARaiz);
  ASinPreguntar := '';
  Pedidas := TUnidadesPedidas.Create;
  Pedidas.Lista := TStringList.Create;
  try
    for var P in GEditoresDeSeleccion do
      if AObj.ClassType.InheritsFrom(P.Key) then
      try
        // vivo por su cuenta de referencias, no por Free: un Supports que no lo
        // encuentra lo libera al soltar su IUnknown (System.SysUtils), y un Free detras
        // lo liberaba dos veces (revisor de la 1.32.0)
        var Vivo: IInterface := TClaseEditorDeSeleccion(P.Value).Create(Disenador);
        var Ed: IEditorDeSeleccion;
        if Supports(Vivo, IEditorDeSeleccion, Ed) then
          Ed.RequiresUnits(Pedidas.Apunta);
      except
        on E: Exception do
        begin
          Traza(Format('%s: RequiresUnits de %s: %s: %s', [AObj.ClassName, P.Value.ClassName,
            E.ClassName, E.Message]));
          ASinPreguntar := ASinPreguntar + (if ASinPreguntar <> '' then FR_LISTA_SEP else '') +
            P.Value.ClassName + FR_EDITOR_CLASE_SEP + P.Key.ClassName;
        end;
      end;
    if Assigned(GUnidadQueUsa) then
      Pedidas.Apunta(GUnidadQueUsa(AObj));
    Result := String.Join(FR_LISTA_SEP, Pedidas.Lista.ToStringArray);
  finally
    Pedidas.Lista.Free;
    Pedidas.Free;
  end;
end;

{ Los ganchos de registro del IDE, apuntados a los nuestros }
procedure PonGanchos;
begin
  RegisterComponentsProc := ApuntaComponentes;
  RegisterNoIconProc := ApuntaSinIcono;
  RegisterNonActiveXProc := ApuntaNoActiveX;
  RegisterActionsProc := ApuntaAcciones;
  UnRegisterActionsProc := DesapuntaAcciones;
  // los de DesignIntf, encadenados al que ya estuviera (el de designide)
  var V := VariableDeDesignIntf('@Designintf@RegisterCustomModuleProc');
  if (V <> nil) and (V^ <> @ApuntaModulo) then
  begin
    GModuloDelIde := TApuntaModulo(V^);
    V^ := @ApuntaModulo;
  end;
  // ...y el de los editores de seleccion: las unidades que pide una clase (REQUIRES=)
  V := VariableDeDesignIntf('@Designintf@RegisterSelectionEditorProc');
  if (V <> nil) and (V^ <> @ApuntaEditorDeSeleccion) then
  begin
    GEditorDeSeleccionDelIde := TApuntaEditorDeSeleccion(V^);
    V^ := @ApuntaEditorDeSeleccion;
  end;
end;

procedure CargaPaquetesDelIde(out ACargados, AConocidos: Integer);
const
  { LISTA QUE IMITA A UN JUEZ, declarada (WHEN SEEN de F1 de la 1.29): los
    expertos del IDE, que no registran componentes y tocan BorlandIDEServices.
    Una lista de la casa por el nombre del bpl: no hay juez sin cargarlo (el
    registro no los distingue, Known IDE Packages no tiene ninguno de estos;
    medido el 25-oct-2026). Las integraciones de control de versiones (gitide,
    hgide, svnide) por 'ide' y su version, sin clavarla: 'ide370' dejaba de
    casar con el IDE siguiente. Sin 'wizard': solo casaba JvWizardsDesign370,
    el paquete de diseno de TJvWizard (sus forms salian sustituidos), y
    MobileWizardExpert370, que ya casa 'expert' (V17 de la 1.23). El juez
    seria cargar solo los paquetes que registran las clases que faltan; hasta
    entonces solo puede encoger }
  EXPERTOS = '(?i)(ide\d+\.bpl$|expert|explorer|visualizer|applet|quickedit|emacsedit|smpedit|mlwiz|netwiz|styledesigner|^svn)';
var
  H: HMODULE;
  Antes: Integer;
  Reloj: TStopwatch;
begin
  ACargados := 0;
  LeeConocidos;
  AConocidos := GConocidos.Count;
  if GPaquetesCargados then
  begin
    ACargados := GModulos.Count;
    Exit;
  end;
  GPaquetesCargados := True;
  PonGanchos;
  GPaquetesListados := AConocidos;
  GPaquetesHechos := 0;
  Responde(FR_PHASE, FR_FASE_PAQUETES);
  GCargandoPaquetes := True;
  for var I := 0 to GConocidos.Count - 1 do
  begin
    var Ruta := GConocidos[I];
    // antes del Exists: lo que tarda puede ser el (una carpeta de red)
    GPaqueteEnCurso := I;
    if not TFile.Exists(Ruta) then
    begin
      Traza('falta ' + Ruta);
      Continue;
    end;
    if TRegEx.IsMatch(ExtractFileName(Ruta), EXPERTOS) then
      Continue;
    GPaqueteActual := ExtractFileName(Ruta);
    Antes := GRegistradas.Count;
    Reloj := TStopwatch.StartNew;
    try
      EnganchaVentanaEnFmxDelIde;
      H := LoadPackage(Ruta);
      GModulos.Add(H);
      EnganchaVentanaEnFmxDelIde; // tras su inicializacion, antes de su Register
      // OTRA vez, antes de su Register: ActionEditors (designide, que llega
      // como dependencia del primer paquete de diseno) pone a nil los de las
      // acciones al inicializarse (ToolsAPI\ActionEditors.pas:1613) y el IDE
      // pone los suyos despues. Sin esto cada RegisterActions daba "Invalid
      // action registration" y el Register entero se cortaba ahi: las acciones
      // de FMX, de LiveBindings y de datos salian sustituidas (18-oct-2026)
      PonGanchos;
      LlamaRegisters(H);
      EnganchaVentanaEnFmxDelIde; // y tras su Register
      Inc(ACargados);
      GPaquetesHechos := ACargados;
      Traza(Format('%s: %d clases, %d ms', [GPaqueteActual, GRegistradas.Count - Antes, Reloj.ElapsedMilliseconds]));
    except
      // de un acceso a nil (los servicios del IDE, que aqui no hay) su direccion no le dice nada a nadie
      on E: EAccessViolation do
        GNoSeDejaron := GNoSeDejaron + [GPaqueteActual + ': ' + E.ClassName];
      on E: Exception do
        GNoSeDejaron := GNoSeDejaron + [Format('%s: %s: %s', [GPaqueteActual, E.ClassName, E.Message])];
    end;
  end;
  GCargandoPaquetes := False;
  GPaqueteEnCurso := -1;
  Responde(FR_PHASE, FR_FASE_FORM);
  for var I := 0 to GModulosDeDiseno.Count - 1 do
    Traza('modulo de diseno: ' + GModulosDeDiseno.Names[I] + ' -> ' + GModulosDeDiseno.ValueFromIndex[I]);
end;

{ Al salir del proceso, tras TODAS las finalizaciones (System.ExitProcessProc,
  justo antes de ExitProcess): los atomos del RTL que aun lleven este pid o
  este hilo son los de las copias de VCL y FMX de los bpl de ejecucion
  (vcl<nnn>.bpl, fmx<nnn>.bpl) que traen los paquetes de diseno. Las unidades
  de un bpl cargado con LoadPackage solo finalizan con UnloadPackage, y
  descargar los de diseno fuera del IDE revienta (AV en dclstd, rtl; medido
  el 19-oct-2026); asi que al salir del proceso quedaban sus 6 atomos
  (Delphi<pid>, FIREMONKEY, ControlOfs x2, WndProcPtr x2) POR CADA RENDER con
  paquetes, +6 medido a mano y 0 sin paquetes: eran los ~1.000
  "renderizadores matados" del censo del 18-oct, que eran renders normales.
  Los del exe ya los borro su finalizacion: aqui no queda ninguno suyo. }
procedure LimpiaAtomosAlSalir;
begin
  BorraAtomosPropios;
end;


function LeeConLosPaquetes(var ACargador: TCargador; const ANuevo: TFunc<TCargador>;
  const ALee: TCreaYLee; out ARaiz: TComponent; var ACargados, AConocidos: Integer): TComponent;

  function ConPaquetes: Boolean;
  begin
    Result := (GPeticion.Paquetes = FR_AUTO) and (ACargador.Sustituidas.Count > 0);
  end;

begin
  Result := nil;
  ARaiz := nil;
  try
    Result := ALee(ACargador, ARaiz);
  except
    if not ConPaquetes then
      raise;
  end;
  if ConPaquetes then
  begin
    Traza('clases sin registrar: ' + string.Join(',', ACargador.Sustituidas.ToStringArray) + ' -> paquetes del IDE');
    FreeAndNil(Result);
    ACargador.Free;
    ACargador := ANuevo();
    CargaPaquetesDelIde(ACargados, AConocidos);
    Result := ALee(ACargador, ARaiz);
  end;
end;

{ ---- estado de vista ---- }

function ComponenteDeRuta(ARaiz: TComponent; const ARuta: string): TComponent;
begin
  if (ARaiz.Name <> '') and SameText(ARuta, ARaiz.Name) then
    Exit(ARaiz);
  Result := FindNestedComponent(ARaiz, ARuta);
  if (Result = nil) and (ARaiz.Name <> '') and ARuta.StartsWith(ARaiz.Name + '.', True) then
    Result := FindNestedComponent(ARaiz, ARuta.Substring(Length(ARaiz.Name) + 1));
end;

{ El objeto que tiene la ULTIMA propiedad de una ruta con punto (Font.Size,
  TextSettings.FontColor, Fill.Color) y esa propiedad en AHoja, recorrida
  como la recorre TReader.ReadProperty al leer el form: cada tramo menos el
  ultimo es una propiedad de clase y se entra en su objeto. Un objeto PROPIO
  (TFont, TTextSettings, TBrush) se cruza; una referencia a un componente
  no, juzgada por el TIPO de la propiedad (vacia o no): en el fichero se
  escribe su Name, no sus propiedades - la misma regla que set y prop en el
  servidor (EsObjetoPropio). Antes solo se miraba un nivel: Font.Size salia
  RENDER-012 (Flash, ronda del filtro de la 1.20, 16-oct). }
function ObjetoDeRuta(ACargador: TCargador; ARaiz, AComp: TComponent; const ARuta: string;
  out AHoja: string): TPersistent;
var
  Tramos: TArray<string>;
  PI: PPropInfo;
  Obj: TObject;
  Tramo, Ahora: string;
begin
  Result := AComp;
  Tramos := ARuta.Split(['.']);
  for var I := 0 to High(Tramos) - 1 do
  begin
    Tramo := Tramos[I].Trim;
    PI := GetPropInfo(Result, Tramo);
    if PI = nil then
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_NO_PUBLICA_FMT, [ACargador.ClaseEscrita(Result, ARaiz), Tramo]));
    if PI.PropType^.Kind <> tkClass then
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_NO_OBJETO_FMT, [Tramo, ACargador.ClaseEscrita(Result, ARaiz)]));
    Obj := GetObjectProp(Result, PI);
    if GetTypeData(PI.PropType^).ClassType.InheritsFrom(TComponent) then
    begin
      Ahora := 'nil';
      if Obj <> nil then
        Ahora := TComponent(Obj).Name;
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_REFERENCIA_FMT, [Tramo, ACargador.ClaseEscrita(Result, ARaiz), Ahora]));
    end;
    if not (Obj is TPersistent) then
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_NO_OBJETO_FMT, [Tramo, ACargador.ClaseEscrita(Result, ARaiz)]));
    Result := TPersistent(Obj);
  end;
  AHoja := Tramos[High(Tramos)].Trim;
end;

{ El objeto y la propiedad que nombra una puesta ("Comp.Prop=Valor", AEspec), AComp su ruta - que
  sale sin la propiedad si no hay tal componente - y AHoja la ultima propiedad. Lanza si no existe }
function PropiedadDePuesta(ACargador: TCargador; ARoot: TComponent; const AEspec: string; var AComp: string;
  out AHoja: string; out API: PPropInfo): TPersistent;
var
  Prop: string;
  Partes: TArray<string>;
  C: TComponent;
begin
  // el componente es el prefijo MAS LARGO que nombra uno, como lee la RTL una
  // referencia: Marco1.LblAviso.Caption, dentro de un frame inline; lo que
  // sigue es la propiedad (revision de la 1.17.0: no se llegaba a los hijos
  // de un frame)
  Partes := AComp.Split(['.']);
  C := nil;
  for var N := High(Partes) downto 1 do
  begin
    C := ComponenteDeRuta(ARoot, string.Join('.', Partes, 0, N).Trim);
    if C <> nil then
    begin
      Prop := string.Join('.', Partes, N, Length(Partes) - N).Trim;
      Break;
    end;
  end;
  if C = nil then
  begin
    if AComp.Contains('.') then
      AComp := AComp.Substring(0, AComp.LastIndexOf('.')).Trim;
    raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_SIN_COMPONENTE_FMT, [AComp]));
  end;
  // la segunda barrera, donde nace: sin propiedad no hay ruta que seguir
  if Prop = '' then
    raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_FORMA_FMT, [AEspec]));
  Result := ObjetoDeRuta(ACargador, ARoot, C, Prop, AHoja);
  API := GetPropInfo(Result, AHoja);
  if API = nil then
    raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_NO_PUBLICA_FMT, [ACargador.ClaseEscrita(Result, ARoot), AHoja]));
end;

procedure AplicaEstado(ACargador: TCargador; ARoot: TComponent; const AEspec: string);
var
  Comp, Valor, Hoja: string;
  Ref: TComponent;
  Obj: TPersistent;
  PI: PPropInfo;
  N64: Int64;
  Entero: Longint;
  Flotante: Extended;
begin
  // por EL lector de la forma: las de --state ya las juzgo ParseaArgumentos, y
  // las de --set las compone el servidor (PuestaDeRuta); sin propiedad, la
  // segunda barrera de PropiedadDePuesta
  LeePuestaDeRuta(AEspec, Comp, Valor);
  Obj := PropiedadDePuesta(ACargador, ARoot, AEspec, Comp, Hoja, PI);
  if PI.PropType^.Kind = tkClass then
  begin
    Ref := ComponenteDeRuta(ARoot, Valor);
    if Ref = nil then
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_SIN_REFERIDO_FMT, [Valor, Comp]));
    SetObjectProp(Obj, PI, Ref);
  end
  // un entero: como lo lee EL parser de forms (LeeEnteroDeForm: 10, -5, $1F),
  // o con NOMBRE (clRed en un TColor, crHandPoint en un TCursor, claRed en un
  // TAlphaColor), como lo lee TReader: el lector que registra su tipo
  // (RegisterIntegerConsts). SetPropValue con el texto salia DSGN-061,
  // EVariantTypeCastError (3.5 de la 1.18.0, Hermes), y con lo que no es
  // ninguna de las dos (--5) tambien (prueba en vivo de la 1.29)
  else if PI.PropType^.Kind in [tkInteger, tkInt64] then
  begin
    if LeeEnteroDeForm(Valor, N64) then
    begin
      if PI.PropType^.Kind = tkInt64 then
        SetInt64Prop(Obj, PI, N64)
      else if (N64 >= Low(Integer)) and (N64 <= High(Cardinal)) then
        SetOrdProp(Obj, PI, N64)
      else
        raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_ENTERO_FMT, [Valor, Hoja]));
    end
    else if Assigned(FindIdentToInt(PI.PropType^)) and FindIdentToInt(PI.PropType^)(Valor, Entero) then
      SetOrdProp(Obj, PI, Entero)
    else
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_ENTERO_FMT, [Valor, Hoja]));
  end
  // un numero de coma flotante como lo escribe un form, por EL lector
  // (Lsp.DesignerForma.LeeFlotanteDeForm: el parser de forms, punto decimal
  // siempre): SetPropValue lo convertia por un Variant con el LOCALE del
  // usuario, y en es-ES Position.X=10.5 era 105 (V121 de la 1.23.1, medido)
  else if PI.PropType^.Kind = tkFloat then
  begin
    // ...y uno que ese parser no lee se niega: caia a SetPropValue, con el
    // locale, y 0,5 se pintaba en es-ES lo que designer set niega (DSGN-092):
    // dos jueces del mismo valor (V173k de la 1.23.1, medido)
    if not LeeFlotanteDeForm(Valor, Flotante) then
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_FLOTANTE_FMT, [Valor, Hoja]));
    SetFloatProp(Obj, PI, Flotante);
  end
  else
  try
    SetPropValue(Obj, Hoja, Valor);
  except
    // lo que la RTL no convierte al tipo (un enumerado que no es suyo, un
    // conjunto mal escrito) es el valor del agente, no un fallo nuestro: salia
    // DSGN-061 INTERNAL (prueba en vivo de la 1.29)
    on E: Exception do
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_VALOR_FMT, [Valor, Hoja, E.Message]));
  end;
end;

procedure AplicaEstadoDeVista(ACargador: TCargador; ARoot: TComponent; const AEspec: string);
var
  Comp, Valor, Hoja: string;
  PI: PPropInfo;
begin
  AplicaEstado(ACargador, ARoot, AEspec);
  LeePuestaDeRuta(AEspec, Comp, Valor);
  var Obj := PropiedadDePuesta(ACargador, ARoot, AEspec, Comp, Hoja, PI);
  if SameText(Hoja, 'Visible') and (PI.PropType^ = TypeInfo(Boolean)) and (GetOrdProp(Obj, PI) = 0) then
    ACargador.Esconde(Obj);
end;

{ ---- iconos de los no visuales ---- }

function PosicionDeNoVisual(AComp: TComponent): TPoint;
begin
  Result.X := LongRec(AComp.DesignInfo).Lo;
  Result.Y := LongRec(AComp.DesignInfo).Hi;
end;

function CajaDeNoVisual(const AIcono: TRectF; AAnchoNombre, AAltoNombre,
  ASeparacion: Single): TCajaDeNoVisual;
begin
  Result.Icono := AIcono;
  // el nombre centrado en el icono, como lo pinta el designer: el de un nombre
  // mas ancho que el icono sale por los dos lados
  var Centro := (AIcono.Left + AIcono.Right) / 2;
  Result.Nombre := TRectF.Create(Centro - AAnchoNombre / 2, AIcono.Bottom + ASeparacion,
    Centro + AAnchoNombre / 2, AIcono.Bottom + ASeparacion + AAltoNombre);
  Result.Caja := TRectF.Union(Result.Icono, Result.Nombre);
end;

function RectHaciaFuera(const AR: TRectF; AEscala: Single): TRect;
begin
  Result := Rect(Floor(AR.Left * AEscala), Floor(AR.Top * AEscala), Ceil(AR.Right * AEscala),
    Ceil(AR.Bottom * AEscala));
end;

type
  { El sitio de un no visual cuya clase no esta instalada }
  TNoVisualSustituto = class(TComponent)
  public
    Clase: string;
  end;

function ClaseDeNoVisual(AComp: TComponent): string;
begin
  Result := (if AComp is TNoVisualSustituto then TNoVisualSustituto(AComp).Clase else AComp.ClassName);
end;

{ Si ALineas, un form, escribe a ANombre: AClase, un hijo directo de su raiz, como a un componente NO visual: con su
  Left y su Top (el sitio de su icono, DesignInfo) y ningun tamano. Un control escribe siempre los suyos; medido el
  31-dic-2026: en 3.097 forms VCL, los 85.293 controles con Left y Top llevan Width y Height (sin ellos, solo no
  visuales y los TToolButton de su barra), y en 1.316 de FMX los 1.330 con Left y Top solos son no visuales (un control
  lleva Position o Size) }
function EscritoComoNoVisual(const ALineas: TArray<string>; const ANombre, AClase: string): Boolean;

  function Sangria(const ALinea: string): Integer;
  begin
    Result := Length(ALinea) - Length(ALinea.TrimLeft);
  end;

var
  Clave, Nombre, Clase: string;
begin
  Result := False;
  for var I := 1 to High(ALineas) do
    if LineaDeObjeto(ALineas[I], Clave, Nombre, Clase) and SameText(Nombre, ANombre) and SameText(Clase, AClase) then
    begin
      var Suya := Sangria(ALineas[I]);
      if Suya <> Sangria(ALineas[0]) + 2 then
        Exit;
      var Izquierda := False;
      var Arriba := False;
      for var J := I + 1 to High(ALineas) do
      begin
        // sus propiedades acaban en su primer hijo o en su end
        if (Sangria(ALineas[J]) <= Suya) or LineaDeObjeto(ALineas[J], Clave, Nombre, Clase) then
          Break;
        if Sangria(ALineas[J]) <> Suya + 2 then
          Continue; // de dentro de un bloque
        var Prop := ALineas[J].Trim;
        if StartsText('Width =', Prop) or StartsText('Height =', Prop) or StartsText('Position.', Prop) or
           StartsText('Size.', Prop) then
          Exit;
        Izquierda := Izquierda or StartsText('Left =', Prop);
        Arriba := Arriba or StartsText('Top =', Prop);
      end;
      Exit(Izquierda and Arriba);
    end;
end;

procedure TCargador.RehazLosNoVisuales(ARaiz: TComponent);
var
  Clase, Ruta: string;
begin
  var Leidos := TDictionary<string, TArray<string>>.Create; // cada fichero, una vez
  try
    for var I := ARaiz.ComponentCount - 1 downto 0 do
    begin
      var C := ARaiz.Components[I];
      if (C.ClassType <> ClaseSustituto) or not FEscritas.TryGetValue(C, Clase) then
        Continue;
      var Fichero := EscritoEn(C, Ruta);
      if Fichero = '' then
        Fichero := GPeticion.Path;
      var Lineas: TArray<string>;
      if not Leidos.TryGetValue(Fichero, Lineas) then
      begin
        try
          var NoCarga, Binario: Boolean;
          Lineas := LineasDelDesigner(Fichero, NoCarga, Binario);
        except
          Lineas := nil; // sin leerlo no se sabe: se queda como esta
        end;
        Leidos.Add(Fichero, Lineas);
      end;
      if not EscritoComoNoVisual(Lineas, C.Name, Clase) then
        Continue;
      var Sitio := C.DesignInfo; // en FMX, el Left y el Top que lee TComponent; en la VCL, los del panel
      if IsPublishedProp(C, 'Left') then
        Sitio := MakeLong(Word(GetOrdProp(C, 'Left')), Word(GetOrdProp(C, 'Top')));
      var Nuevo := TNoVisualSustituto.Create(ARaiz);
      Nuevo.Clase := Clase;
      Nuevo.DesignInfo := Sitio;
      var Nombre := C.Name;
      FEscritas.Remove(C);
      C.Free;
      Nuevo.Name := Nombre;
      Nuevo.ComponentIndex := Min(I, ARaiz.ComponentCount - 1);
      FEscritas.AddOrSetValue(Nuevo, Clase);
    end;
  finally
    Leidos.Free;
  end;
end;

function NoVisualesDe(ARaiz: TComponent; AClaseControl: TClass): TArray<TComponent>;
begin
  Result := [];
  for var I := 0 to ARaiz.ComponentCount - 1 do
  begin
    var C := ARaiz.Components[I];
    if C.InheritsFrom(AClaseControl) or (C.Owner <> ARaiz) then
      Continue;
    // sin posicion de diseno Y viviendo DENTRO de otro (un item de menu, una
    // accion, un campo): lo muestra su contenedor. Solo con DesignInfo = 0
    // se saltaba tambien un no visual de la raiz sin Left/Top: ni se dibujaba
    // ni se listaba (3.6 de la 1.18.0, Hermes); va en 0,0, como en el IDE.
    // La raiz como padre cuenta como ninguno: en FMX un no visual de la form
    // tiene la form de Parent (TFmxObject.HasParent es Parent <> nil)
    var Padre := C.GetParentComponent;
    if (C.DesignInfo = 0) and (Padre <> nil) and (Padre <> ARaiz) then
      Continue;
    Result := Result + [C];
  end;
end;

function EsEnlace(const AFichero: string): Boolean;
begin
  Result := Lsp.Reparse.EsEnlace(AFichero);
end;

function ListaDeNoVisuales(const ALista: TArray<TComponent>): string;
begin
  Result := '';
  for var C in ALista do
  begin
    if Result <> '' then
      Result := Result + FR_NOVISUALES_SEP;
    Result := Result + C.Name + FR_NOVISUAL_CLASE_SEP + ClaseDeNoVisual(C);
  end;
end;

function PngDeModulo(H: HMODULE; const ANombre: string; out APng: TBytes): Boolean;
var
  R: TResourceStream;
begin
  Result := FindResource(H, PChar(ANombre), RT_RCDATA) <> 0;
  if not Result then
    Exit;
  R := TResourceStream.Create(H, ANombre, RT_RCDATA);
  try
    SetLength(APng, R.Size);
    if R.Size > 0 then
      R.ReadBuffer(APng[0], R.Size);
  finally
    R.Free;
  end;
end;

function IconoPngDeClase(const AClase: string; out APng: TBytes): Boolean;
var
  Nombre: string;
  H: HMODULE;
begin
  // el nombre del recurso, en ASCII: con .ToUpper y el turco, TEdit era
  // TED<I con punto>T y el icono no salia (V108)
  Nombre := UpperCase(AClase) + '128_PNG';
  for var M in GModulos do
    if PngDeModulo(M, Nombre, APng) then
      Exit(True);
  // sin paquetes cargados (una form estandar): los Known Packages como DATOS,
  // nada suyo se ejecuta; se abren una vez y se quedan abiertos
  LeeConocidos;
  for var Ruta in GConocidos do
  begin
    if not GModulosDatos.TryGetValue(Ruta, H) then
    begin
      H := 0;
      if TFile.Exists(Ruta) then
        H := LoadLibraryEx(PChar(Ruta), 0, LOAD_LIBRARY_AS_DATAFILE);
      GModulosDatos.Add(Ruta, H);
    end;
    if (H <> 0) and PngDeModulo(H, Nombre, APng) then
      Exit(True);
  end;
  Result := False;
end;

{ ---- TCargador ---- }

constructor TCargador.Create;
begin
  inherited;
  FSustituidas := TStringList.Create;
  FSustituidas.Duplicates := dupIgnore;
  FSustituidas.Sorted := True;
  FIgnoradas := TStringList.Create;
  FAvisos := TStringList.Create;
  FSinLeer := TStringList.Create;
  FLeidos := TStringList.Create;
  FLeidos.Sorted := True; // un frame dos veces en el form es UN fichero leido
  FLeidos.Duplicates := dupIgnore;
  FNoAplicados := TStringList.Create;
  FNoAplicados.Sorted := True;
  FNoAplicados.Duplicates := dupIgnore;
  FPorClase := TDictionary<string, TArray<string>>.Create;
  FNoCargan := TStringList.Create;
  FFramesEnCurso := TStringList.Create;
  FEscritas := TDictionary<TComponent, string>.Create;
  FEscritoEn := TDictionary<TComponent, TEscritoEn>.Create;
end;

destructor TCargador.Destroy;
begin
  FEscritoEn.Free;
  FEscritas.Free;
  FNoCargan.Free;
  FFramesEnCurso.Free;
  FPorClase.Free;
  FNoAplicados.Free;
  FLeidos.Free;
  FAvisos.Free;
  FSinLeer.Free;
  FIgnoradas.Free;
  FSustituidas.Free;
  inherited;
end;

procedure TCargador.IndexaCarpeta(const ACarpeta: string);
var
  Ext: string;
begin
  if SameText(FCarpeta, ACarpeta) then
    Exit;
  FCarpeta := ACarpeta;
  FPorClase.Clear;
  FNoCargan.Clear;
  Ext := ExtractFileExt(GPeticion.Path);
  for var F in TDirectory.GetFiles(ACarpeta, '*' + Ext) do
  if not EsEnlace(F) then // un hermano enlazado no se lee: ver EsEnlace
  try
    // uno que el lector del IDE no carga no es el ancestro de nadie: se
    // anota, y si falta uno, el aviso lo nombra (A28 de la 1.23)
    var C := Cabecera(F);
    if C.NoLaCargaElIde then
      FNoCargan.Add(ExtractFileName(F))
    else if C.Clase <> '' then
    begin
      var Ficheros: TArray<string>;
      if not FPorClase.TryGetValue(ClaveDeIdentificador(C.Clase), Ficheros) then
        Ficheros := nil;
      FPorClase.AddOrSetValue(ClaveDeIdentificador(C.Clase), Ficheros + [F]);
    end;
  except
    // un fichero que no se deja leer no es de este renderizador
  end;
end;

{ Las unidades de los uses de un fuente, por su clave: por EL lector de
  declaraciones del servidor (Lsp.PascalDecl), las del interface y las del
  implementation. Era una regex propia de 'uses ... ;' (R7 del revisor del
  paisaje de la 1.27). }
function UnidadesEnUses(const AFuente: string): TArray<string>;
begin
  Result := nil;
  var U := LeeFuentePascal(AFuente);
  try
    for var N in U.UsesInterface + U.UsesImplementation do
      Result := Result + [ClaveDeIdentificador(N)];
  finally
    U.Free;
  end;
end;

function TCargador.FicheroDeClase(const ACarpeta, AClase, AQuienLaNombra: string): string;
var
  Candidatos: TArray<string>;
  Pas: string;
begin
  IndexaCarpeta(ACarpeta);
  if not FPorClase.TryGetValue(ClaveDeIdentificador(AClase), Candidatos) then
    Exit('');
  Result := Candidatos[0];
  // la copia que deja el Explorador ("UBase - copia.dfm", con la misma clase) no es
  // la que enlaza el exe (V120 de la 1.24, medido). Lo dice el uses del que la nombra,
  // por el NOMBRE del fichero: la copia sigue diciendo "unit UBase;" y dcc la busca por
  // el suyo. Sin .pas no decide. Y una sola que el uses no nombra tampoco es: lo que
  // el proyecto enlaza esta en otra carpeta, y el servidor lo trae
  Pas := UnidadDeDesigner(AQuienLaNombra);
  if TFile.Exists(Pas) and not EsEnlace(Pas) then
  begin
    var Usadas := UnidadesEnUses(TextoDeUnidadAnotada(Pas, FLeidos)) +
      [ClaveDeIdentificador(TPath.GetFileNameWithoutExtension(Pas))];
    for var F in Candidatos do
      if IndexStr(ClaveDeIdentificador(TPath.GetFileNameWithoutExtension(F)), Usadas) >= 0 then
        Exit(F);
    if Length(Candidatos) = 1 then
      Exit('');
  end
  else if Length(Candidatos) = 1 then
    Exit;
  var Nombres: TArray<string> := nil;
  for var F in Candidatos do
    Nombres := Nombres + [ExtractFileName(F)];
  var Aviso := MsgFmt(SN_RENDER_CLASE_EN_VARIOS_FMT, [AClase, string.Join(', ', Nombres), ExtractFileName(Result)]);
  if FAvisos.IndexOf(Aviso) < 0 then
    FAvisos.Add(Aviso);
end;

procedure TCargador.FindComponentClass(Reader: TReader; const ClassName: string;
  var ComponentClass: TComponentClass);
begin
  if ComponentClass <> nil then
    Exit;
  // un frame inline (o una form metida en otra): su fichero esta en la carpeta
  FFramePendiente := FicheroDeClase(ExtractFilePath(GPeticion.Path), ClassName, FLeyendo);
  if FFramePendiente <> '' then
  begin
    FClaseFrame := ClassName;
    ComponentClass := ClaseFrame;
    Exit;
  end;
  FDesconocida := ClassName;
  FSustituidas.Add(ClassName);
  ComponentClass := ClaseSustituto;
end;

procedure TCargador.CreateComponent(Reader: TReader; ComponentClass: TComponentClass;
  var Component: TComponent);
var
  Fichero: string;
begin
  if (FFramePendiente <> '') and (ComponentClass = ClaseFrame) then
  begin
    Fichero := FFramePendiente;
    FFramePendiente := '';
    // el que ya se esta leyendo, o el form pedido: la lectura no acabaria nunca
    if SameFileName(Fichero, GPeticion.Path) or (FFramesEnCurso.IndexOf(Fichero) >= 0) then
    begin
      // lo lleva el ultimo de la cadena; se dice su clase y su fichero, porque
      // OnCreateComponent no recibe el nombre del componente
      var Cadena := ExtractFileName(GPeticion.Path);
      var LoLleva := Cadena;
      for var EnCurso in FFramesEnCurso do
      begin
        LoLleva := ExtractFileName(EnCurso);
        Cadena := Cadena + ' > ' + LoLleva;
      end;
      raise EFrameCiclico.Create(MsgFmt(SR_RENDER_FRAME_CICLICO_FMT,
        [FClaseFrame, Cadena + ' > ' + ExtractFileName(Fichero), LoLleva]));
    end;
    Component := ClaseFrame.Create(Reader.Owner);
    FEscritas.AddOrSetValue(Component, FClaseFrame);
    PonEnDiseno(Component);
    // su propio fichero, con sus ancestros; luego el lector exterior aplica
    // los 'inherited' del inline sobre lo que ya tiene. Para eso el lector
    // tiene que buscar los hijos EN el frame (FLookupRoot): solo lo hace si el
    // componente lleva csInline, y cuando lo crea OnCreateComponent el lector
    // no se lo pone (System.Classes 11869-11873: solo en su propio camino).
    FFramesEnCurso.Add(Fichero);
    try
      Lee(Fichero, Component);
    finally
      FFramesEnCurso.Delete(FFramesEnCurso.Count - 1);
    end;
    TComponentCrack(Component).SetInline(True);
    Exit;
  end;
  if ComponentClass = ClaseSustituto then
  begin
    Component := CreaSustituto(Reader.Owner, FDesconocida);
    FEscritas.AddOrSetValue(Component, FDesconocida);
  end;
end;

function TCargador.ClaseEscrita(AObj: TObject; ARaiz: TComponent): string;
begin
  if (AObj = ARaiz) and (GPeticion.Path <> '') then
  begin
    Result := Cabecera(GPeticion.Path).Clase;
    if Result <> '' then
      Exit;
  end;
  if (AObj is TComponent) and FEscritas.TryGetValue(TComponent(AObj), Result) then
    Exit;
  Result := AObj.ClassName;
end;

procedure TCargador.FindMethod(Reader: TReader; const MethodName: string; var Address: Pointer; var Error: Boolean);
begin
  Address := nil;
  Error := False;
  Inc(FEventos);
  FNoAplicados.Add(MethodName);
end;

procedure TCargador.FindComponentInstance(Reader: TReader; const Name: string; var Instance: Pointer);
begin
  // la de un sustituto ya se apunto con su nombre (ReferenceName); un form no
  // escribe una referencia vacia: su parser la niega
  if Name = '' then
    Exit;
  // el lector no la encontro en el form: Instance sigue nil, como sin este
  // manejador, y se apunta
  FNoAplicados.Add(Name);
end;

procedure TCargador.ReferenceName(Reader: TReader; var Name: string);
begin
  // Una referencia a un SUSTITUTO no se resuelve: se queda en nil, como en el
  // IDE, que no crea el componente de una clase que no tiene (Ignore). La RTL
  // la pondria sin mirar su clase (System.Classes, TPropFixup.ResolveReference:
  // SetOrdProp), y el sustituto no es de la que la propiedad espera: el
  // DataSet de un TDataSource con el rectangulo de un dataset de una clase sin
  // registrar ejecutaba basura - AV en el ayudante FMX y en dbrtl, y el form no
  // se dibujaba ni se editaba (medido el 7-dic-2026: sin esa linea, se dibuja).
  // Lo busca EL lector de una ruta de componente del ayudante (ComponenteDeRuta:
  // lo que hace el lector justo despues, DoFixupReferences, FindNestedComponent
  // desde la raiz con la que se creo la referencia, Root; y la raiz por su nombre,
  // que nunca es un sustituto), y se apunta como una que no resolvio (UNAPPLIED=):
  // el servidor la conserva. Con '' el lector no encuentra nada y la pone a nil
  // (sin raiz no hay a que referirse: la RTL siempre la pone en ReadRootComponent)
  if Reader.Root = nil then
    Exit;
  var C := ComponenteDeRuta(Reader.Root, Name);
  if (C <> nil) and C.InheritsFrom(ClaseSustituto) then
  begin
    FNoAplicados.Add(Name);
    Name := '';
  end;
end;

procedure TCargador.ReaderError(Reader: TReader; const Message: string; var Handled: Boolean);
var
  Origen: string;
begin
  // de quien es la excepcion que TReader nos deja ignorar: la suya (EFilerError,
  // EParserError: el fichero) o la del codigo de un componente (IBX sin
  // gds32.dll al CREARLO, un TActionManager sin su unidad de estilo, un AV de
  // un bpl): OnError corre dentro de un except de TReader con ExceptObject
  // vivo. La MISMA regla que RespondeFallo para NOTLOADED=. LIMITE medido
  // (System.Classes 12220: ReadProperty): la excepcion de un SETTER llega ya
  // envuelta en el EReadError de SPropertyException y sale como del lector;
  // la clase original solo se ve al crear o nombrar el componente
  // (ReadComponent.Recover) y en los fixups (revisor de la 1.20.2)
  Origen := FR_ORIGEN_LECTOR;
  var E := ExceptObject;
  if E is EFrameCiclico then
    Origen := FR_ORIGEN_FRAME_CICLICO
  else if (E <> nil) and not ((E is EFilerError) or (E is EParserError)) then
    Origen := E.ClassName;
  NoSupoLeer(Origen, Message);
  Handled := True;
end;

procedure TCargador.NoSupoLeer(const AOrigen, AMensaje: string);
begin
  // el fichero que se leia: el de un frame si la excepcion salio de su lectura
  // (su Lee ya devolvio FLeyendo al de fuera), y si no, el que se lee
  var Fichero := (if FFalloEn <> '' then FFalloEn else FLeyendo);
  FFalloEn := '';
  // la linea de IGNORED= ya compuesta, por SU escritor: se guardaba
  // 'origen|fichero|mensaje' a mano para partirlo al responder (F4 de los
  // revisores de la 1.33)
  FIgnoradas.Add(EnCabezaYPartes(AOrigen, Fichero, AMensaje));
end;

type
  { El BeforeConnect de toda conexion que se lee: aqui no se conecta a ninguna base. El ayudante corre sin red (desde la
    1.24) y casi nunca lo conseguia: lo intentaba hasta agotar el plazo, 50 s por cada orden del disenador sobre un form
    con una conexion abierta en diseno (medido el 1-ene-2027). Y el BeforeOpen de un conjunto de datos que lleva la suya
    en una cadena (ADO). Un EAbort, que la VCL, FMX y FireDAC callan }
  TSinConectar = class
    class var Veces: Integer; // las que se han parado: PonLasPuestas
    class procedure Antes(Sender: TObject);
    class procedure AntesDeAbrir(Sender: TObject);
    class procedure Pon(AComp: TComponent);
  end;

class procedure TSinConectar.Antes(Sender: TObject);
begin
  // una SQLite en memoria no pide red ni ficheros: esa si se abre, y el preview ensena sus datos
  var PI := GetPropInfo(Sender, 'Params', [tkClass]);
  if (PI <> nil) and (GetObjectProp(Sender, PI) is TStrings) then
  begin
    var Params := TStrings(GetObjectProp(Sender, PI));
    if SameText(Params.Values['DriverID'], 'SQLite') and MatchText(Params.Values['Database'], ['', ':memory:']) then
      Exit;
  end;
  Inc(Veces);
  Abort;
end;

class procedure TSinConectar.AntesDeAbrir(Sender: TObject);
begin
  if GetStrProp(Sender, 'ConnectionString') = '' then
    Exit;
  Inc(Veces);
  Abort;
end;

class procedure TSinConectar.Pon(AComp: TComponent);
begin
  var M: TNotifyEvent := Antes;
  var PI := GetPropInfo(AComp, 'BeforeConnect', [tkMethod]);
  if PI = nil then
  begin
    M := AntesDeAbrir;
    if GetPropInfo(AComp, 'ConnectionString', [tkString, tkLString, tkWString, tkUString]) <> nil then
      PI := GetPropInfo(AComp, 'BeforeOpen', [tkMethod]);
  end;
  if PI <> nil then
    SetMethodProp(AComp, PI, TMethod(M));
end;

procedure TCargador.SetName(Reader: TReader; Component: TComponent; var Name: string);
var
  E: TEscritoEn;
begin
  TSinConectar.Pon(Component);
  // el nombre no se toca: se apunta donde esta escrito
  E.Fichero := FLeyendo;
  E.Raiz := FRaizLeyendo;
  FEscritoEn.AddOrSetValue(Component, E);
end;

function TCargador.EscritoEn(AComp: TComponent; out ARuta: string): string;
var
  E: TEscritoEn;
begin
  ARuta := '';
  if not FEscritoEn.TryGetValue(AComp, E) then
    Exit('');
  Result := E.Fichero;
  ARuta := RutaDeComponente(E.Raiz, AComp);
end;

procedure TCargador.AncestorNotFound(Reader: TReader; const ComponentName: string;
  ComponentClass: TPersistentClass; var Component: TComponent);
begin
  // un 'inherited X' sin ancestro cargado: con nil TReader SALTA su bloque (no
  // lo crea: System.Classes, Recover/SkipComponent) y la form se carga sin el;
  // el juez del orden lo nota porque falta en lo escrito (DSGN-143)
  Component := nil;
end;

const
  // las que la VCL y FireDAC intentan al acabar la carga y, en diseno, se tragan si fallan
  LAS_QUE_ABREN: array [0 .. 1] of string = ('Connected', 'Active');

{ Cuantos blancos lleva delante una linea }
function SangriaDe(const ALinea: string): Integer;
begin
  Result := 0;
  while (Result < Length(ALinea)) and (ALinea[Result + 1] = ' ') do
    Inc(Result);
end;

{ Lo que un form (AFichero) leido sobre ARaiz dice de Connected y Active de sus componentes, en
  GPeticion.PidenAbrir. Solo lo del propio componente - el 'Active = True' de un agregado de un TClientDataSet es de
  dentro de un item - y del propio form: lo de dentro de un frame en linea vive en su fichero. UNA pasada, y hacia atras
  solo desde esas lineas: un modulo de datos lleva cientos de consultas cerradas (segundo lector de la 1.41) }
procedure ApuntaLoQuePideAbrir(ARaiz: TComponent; const AFichero: string);
var
  Lineas: TArray<string>;
  NoCarga, Binario: Boolean;

  // de quien es la linea AIdx; '' si de un item o de algo de dentro de un frame
  function DeQuien(AIdx: Integer): string;
  var
    Clave, Nombre, Clase: string;
  begin
    Result := '';
    var Hasta := SangriaDe(Lineas[AIdx]);
    var J := AIdx - 1;
    while (J >= 0) and (Hasta > 0) do
    begin
      if (Lineas[J] <> '') and (SangriaDe(Lineas[J]) < Hasta) then
      begin
        Hasta := SangriaDe(Lineas[J]);
        if not LineaDeObjeto(Lineas[J], Clave, Nombre, Clase) or ((Result <> '') and SameText(Clave, 'inline')) then
          Exit('');
        if Result = '' then
          Result := Nombre;
      end;
      Dec(J);
    end;
  end;

begin
  Lineas := LineasDelDesigner(AFichero, NoCarga, Binario);
  for var I := 0 to High(Lineas) do
    for var Prop in LAS_QUE_ABREN do
      if Lineas[I].EndsWith('e', True) then // True o False
      begin
        var Linea := Lineas[I].Trim;
        if not StartsText(Prop + ' = ', Linea) then
          Continue;
        var P: TPideAbrir;
        P.Raiz := ARaiz;
        P.Nombre := DeQuien(I);
        P.Prop := Prop;
        P.Si := SameText(Linea, Prop + ' = True');
        if P.Nombre <> '' then
          GPeticion.PidenAbrir := GPeticion.PidenAbrir + [P];
      end;
end;

procedure TCargador.LeeUno(const AFichero: string; AInstancia: TComponent);
var
  Texto, Bin: TMemoryStream;
  Reader: TReader;
begin
  Texto := TMemoryStream.Create;
  Bin := TMemoryStream.Create;
  try
    Texto.LoadFromFile(AFichero);
    // la huella de ESTOS bytes, los que se cargan (READ=)
    var Bytes: TBytes;
    SetLength(Bytes, Texto.Size);
    if Texto.Size > 0 then
      Move(Texto.Memory^, Bytes[0], Texto.Size);
    AnotaLeido(FLeidos, AFichero, Bytes);
    ApuntaLoQuePideAbrir(AInstancia, AFichero);
    // texto, flujo TPF0 o el recurso del IDE: el flujo que lee TReader
    DesignerAFlujo(Texto, Bin);
    Bin.Position := 0;
    Reader := TReader.Create(Bin, 4096);
    try
      Reader.OnFindComponentClass := FindComponentClass;
      Reader.OnCreateComponent := CreateComponent;
      Reader.OnFindMethod := FindMethod;
      Reader.OnFindComponentInstance := FindComponentInstance;
      Reader.OnReferenceName := ReferenceName;
      Reader.OnError := ReaderError;
      Reader.OnSetName := SetName;
      Reader.OnAncestorNotFound := AncestorNotFound;
      var DeFuera := GCargadorLeyendo; // (un frame se lee dentro de la lectura de su form)
      GCargadorLeyendo := Self;
      try
        Reader.ReadRootComponent(AInstancia);
      finally
        GCargadorLeyendo := DeFuera;
      end;
    finally
      Reader.Free;
    end;
  finally
    Bin.Free;
    Texto.Free;
  end;
end;

procedure RespondeLoLeido(ACargador: TCargador);
begin
  if ACargador.Sustituidas.Count > 0 then
    Responde(FR_SUBSTITUTED, string.Join(FR_LISTA_SEP, ACargador.Sustituidas.ToStringArray));
  // <de quien>|<fichero>|<mensaje en partes>: ReaderError la guarda ya compuesta
  for var S in ACargador.Ignoradas do
    RespondeIgnorada(S);
  for var S in ACargador.Avisos do
    Aviso(S);
  for var S in ACargador.SinLeer do
    Responde(FR_PARTIAL, S);
  for var S in ACargador.Leidos do
    Responde(FR_READ, S);
  for var S in ACargador.NoAplicados do
    Responde(FR_UNAPPLIED, S);
end;

function RespondeFallo(E: Exception; ACargador: TCargador; ACargando, AYaLeido: Boolean): Integer;
begin
  // una excepcion del procesador (EExternal: un acceso invalido, una instruccion
  // privilegiada, la pila) o sin memoria: el proceso puede haber quedado tocado, y
  // con --serve no atiende otra (RECYCLE=, SirveOAtiende)
  if (E is EExternal) or (E is EOutOfMemory) then
    GReciclar := True;
  if not AYaLeido and (ACargador <> nil) then
    RespondeLoLeido(ACargador);
  if ACargando and ((E is EFilerError) or (E is EParserError)) then
    Responde(FR_NOT_LOADED, EnCabezaYPartes(E.ClassName, (if ACargador <> nil then ACargador.ParoEn else ''),
      E.Message));
  RespondeExcepcion(E);
  Result := FR_RC_ERROR;
end;

{ Las propiedades publicadas de la clase de AObj en el orden en que las
  escribe TWriter.WriteProperties (GetPropInfos: el NameIndex, el de la clase
  que la publico primero), separadas por coma. Solo la RTTI. }
function OrdenDelEscritor(AObj: TPersistent): string;
var
  Lista: PPropList;
  N: Integer;
begin
  Result := '';
  N := GetTypeData(AObj.ClassInfo)^.PropCount;
  if N = 0 then
    Exit;
  GetMem(Lista, N * SizeOf(Pointer));
  try
    GetPropInfos(AObj.ClassInfo, Lista);
    for var I := 0 to N - 1 do
    begin
      if Lista^[I] = nil then
        Break;
      Result := Result + (if Result <> '' then FR_LISTA_SEP else '') + GetPropName(Lista^[I]);
    end;
  finally
    FreeMem(Lista);
  end;
end;

{ Las publicadas de la clase de AObj que esa clase declara stored False, la
  CONSTANTE: TWriter no las escribe nunca por su nombre (en FMX, Width y Height
  van en Size). La regla es la de la RTL (TypInfo.IsStoredPropRTTI: un
  StoredProc sin nada por encima del byte bajo es una constante, y ese byte su
  valor); un stored con metodo depende de la instancia - el valor por defecto -
  y no entra. Separadas por coma. Tambien las de sus SUBOBJETOS, por su ruta:
  TWriter escribe en linea un TPersistent que no es un componente
  (TextSettings.Font), y la TFont de FMX guarda Style como StyleExt
  (DefineProperties) - se decia "no se guarda" de lo que el IDE escribio
  (Fable sobre la 1.22.2, B2). Un componente al que apunta una propiedad es
  una referencia, no un subobjeto: no se baja. En APorCodigo, de los mismos
  objetos, lo que su DefineProperties define sin escritor (TEspiaDeDefinidas):
  tampoco se escribe nunca por su nombre (C9 de la 1.28). }
function NuncaGuardadas(AObj: TPersistent; out APorCodigo: string): string;
var
  Juntas, PorCodigo: string;

  procedure Junta(AO: TPersistent; const APrefijo: string; ANivel: Integer);
  var
    Lista: PPropList;
    N: Integer;
  begin
    for var Nombre in TEspiaDeDefinidas.SinEscritor(AO) do
      PorCodigo := PorCodigo + (if PorCodigo <> '' then FR_LISTA_SEP else '') + APrefijo + Nombre;
    N := GetTypeData(AO.ClassInfo)^.PropCount;
    if N = 0 then
      Exit;
    GetMem(Lista, N * SizeOf(Pointer));
    try
      GetPropInfos(AO.ClassInfo, Lista);
      for var I := 0 to N - 1 do
      begin
        if Lista^[I] = nil then
          Break;
        var Nombre := APrefijo + GetPropName(Lista^[I]);
        var Guarda := UIntPtr(Lista^[I]^.StoredProc);
        if ((Guarda and not NativeUInt($FF)) = 0) and ((Guarda and $FF) = 0) then
          Juntas := Juntas + (if Juntas <> '' then FR_LISTA_SEP else '') + Nombre
        // tres niveles bastan (TextSettings.Font.Style) y cortan un ciclo
        else if (ANivel < 3) and (Lista^[I]^.PropType^.Kind = tkClass) then
        try
          var Sub := GetObjectProp(AO, Lista^[I]);
          if (Sub is TPersistent) and not (Sub is TComponent) then
            Junta(TPersistent(Sub), Nombre + '.', ANivel + 1);
        except
          // un getter que no se deja leer: de ese subobjeto no se sabe
        end;
      end;
    finally
      FreeMem(Lista);
    end;
  end;

begin
  Juntas := '';
  PorCodigo := '';
  Junta(AObj, '', 0);
  Result := Juntas;
  APorCodigo := PorCodigo;
end;

{ <Nombre>=<prop>,<prop>,... de ORDER=, UNSTORED= y BYCODE=, y <ruta>=<Align> de
  ALIGNED= (ALista ya va separada por comas). La inversa: Lsp.FormRender.LeeRespuestaDeRender }
function ListaDelComponente(const ANombre, ALista: string): string;
begin
  Result := ANombre + FR_NOMBRE_SEP + ALista;
end;

{ El Align de los que no lo tienen, por su nombre, en la VCL y en FMX }
function SinAlinear(const AAlign: string): Boolean;
begin
  Result := MatchText(AAlign, ['alNone', 'None']);
end;

type
  // Notification y SetParentComponent son protegidos en TComponent
  TComponenteAvisable = class(TComponent);

{ La propiedad ARuta (como la escribe el form: UpdateOptions.UpdateTableName,
  SQL.Strings) de ADe a AA, como la pone el Inspector: la HOJA, bajando por sus
  objetos (un Assign de UpdateOptions entero pisaria lo que el constructor de diseno
  pone en el nuevo); un tramo que no es una propiedad (el Strings de un TStrings,
  que su clase guarda por codigo), el objeto entero por su Assign. En la hoja: un
  objeto suyo por su Assign, una referencia a un componente la misma, lo demas su
  valor; un evento no (el ayudante no los liga). Lo que no se puede, lanza }
procedure CopiaPropiedad(ADe, AA: TObject; const ARuta: string);
var
  Info: PPropInfo;
begin
  var Tramos := ARuta.Split(['.']);
  var De := ADe;
  var A := AA;
  for var I := 0 to High(Tramos) do
  begin
    Info := GetPropInfo(De, Tramos[I]);
    if Info = nil then
    begin
      if (I > 0) and (De is TPersistent) and (A is TPersistent) then
      begin
        TPersistent(A).Assign(TPersistent(De));
        Exit;
      end;
      raise ERender.Create(ARuta);
    end;
    if I < High(Tramos) then
    begin
      if Info^.PropType^.Kind <> tkClass then
        raise ERender.Create(ARuta);
      De := GetObjectProp(De, Info);
      A := GetObjectProp(A, Info);
      if (De = nil) or (A = nil) then
        raise ERender.Create(ARuta);
      Continue;
    end;
    case Info^.PropType^.Kind of
      tkMethod: ;
      tkClass:
        begin
          var O := GetObjectProp(De, Info);
          if (O = nil) or (O is TComponent) then
            SetObjectProp(A, Info, O)
          else
          begin
            var Suyo := GetObjectProp(A, Info);
            if not (O is TPersistent) or not (Suyo is TPersistent) then
              raise ERender.Create(ARuta);
            TPersistent(Suyo).Assign(TPersistent(O));
          end;
        end;
    else
      SetPropValue(A, Info, GetPropValue(De, Info));
    end;
  end;
end;

procedure RehazElSoltadoNoVisual(ACargador: TCargador; ARaiz: TComponent; AClaseControl: TClass);
begin
  if GPeticion.Soltado = '' then
    Exit;
  var Viejo := ComponenteDeRuta(ARaiz, GPeticion.Soltado);
  if (Viejo = nil) or Viejo.InheritsFrom(AClaseControl) or (Viejo.Owner = nil) then
    Exit;
  var Dueno := Viejo.Owner;
  var Rehecho := False;
  if SameText(ACargador.ClaseEscrita(Viejo, ARaiz), Viejo.ClassName) then
  try
    var Nombre := Viejo.Name;
    var Padre: TComponent := nil;
    if Viejo.HasParent then
      Padre := Viejo.GetParentComponent;
    var Nuevo := TComponentClass(Viejo.ClassType).Create(Dueno);
    try
      Nuevo.DesignInfo := Viejo.DesignInfo;
      if Padre <> nil then
        TComponenteAvisable(Nuevo).SetParentComponent(Padre);
      // lo que el agente puso y viajo en el texto (--textprops), del leido: una que no
      // se deja copiar deja el leido como estaba (la perderia el rehecho)
      for var P in GPeticion.PropsDelTexto do
        CopiaPropiedad(Viejo, Nuevo, P);
      // el nombre pasa del leido al nuevo: dos con el mismo en un dueno no caben
      Viejo.Name := '';
      Nuevo.Name := Nombre;
    except
      Nuevo.Free;
      if Viejo.Name = '' then
        Viejo.Name := Nombre;
      raise;
    end;
    // desde aqui el leido ya no esta: su destructor no vuelve atras
    Rehecho := True;
    Viejo.Free;
  except
    on E: Exception do
      Traza(Format('%s: no se rehizo por su constructor: %s: %s', [GPeticion.Soltado, E.ClassName, E.Message]));
  end;
  if not Rehecho then
    TComponenteAvisable(Dueno).Notification(Viejo, opInsert);
end;

{ La puesta APuesta con el valor que su propiedad tiene AHORA (PuestaDeRuta), para compararla: una
  referencia, por el nombre de su componente; un objeto, un evento o una que no se deja leer, sin
  valor: esa no se compara, y ni aqui ni en ApuntaComoQueda falla la peticion }
function ComoQueda(ACargador: TCargador; ARaiz: TComponent; const APuesta: string): string;
var
  Ruta, Valor, Hoja: string;
  PI: PPropInfo;
begin
  LeePuestaDeRuta(APuesta, Ruta, Valor);
  Valor := '';
  try
    var Comp := Ruta;
    var Obj := PropiedadDePuesta(ACargador, ARaiz, APuesta, Comp, Hoja, PI);
    if PI.PropType^.Kind = tkClass then
    begin
      if GetObjectProp(Obj, PI) is TComponent then
        Valor := TComponent(GetObjectProp(Obj, PI)).Name;
    end
    else if PI.PropType^.Kind <> tkMethod then
      Valor := VarToStr(GetPropValue(Obj, PI));
  except
    Valor := '';
  end;
  Result := PuestaDeRuta(Ruta, Valor);
end;

procedure ApuntaComoQueda(ACargador: TCargador; ARaiz: TComponent; const APuesta: string);
var
  Ruta, Otra, Valor: string;
begin
  LeePuestaDeRuta(APuesta, Ruta, Valor);
  var Queda := ComoQueda(ACargador, ARaiz, APuesta);
  for var I := 0 to High(GPeticion.Dejadas) do
    if LeePuestaDeRuta(GPeticion.Dejadas[I], Otra, Valor) and SameText(Otra, Ruta) then
    begin
      GPeticion.Dejadas[I] := Queda;
      Exit;
    end;
  GPeticion.Dejadas := GPeticion.Dejadas + [Queda];
end;

procedure TomaLosSitios(ARaiz: TComponent); forward;

function CadaNuevo(ACargador: TCargador; ARaiz: TComponent; const AEntra: TProc<Integer, Boolean>;
  const ATrasLoSuyo: TProc): Boolean;
begin
  Result := Length(GPeticion.Nuevos) > 1;
  if not Result then
    Exit;
  TomaLosSitios(ARaiz);
  for var I := 0 to High(GPeticion.Nuevos) do
  begin
    AEntra(I, MatchText(GPeticion.Nuevos[I], GPeticion.Soltados));
    var Suyas: TArray<string> := [];
    for var P in GPeticion.Puestas do
      if StartsText(GPeticion.Nuevos[I] + '.', P) then
        Suyas := Suyas + [P];
    PonLasPuestas(ACargador, ARaiz, Suyas);
    if Assigned(ATrasLoSuyo) then
      ATrasLoSuyo();
    // lo que hicieron en ella su clase y su propio Align (el ancho de una barra que nace arriba) es
    // suyo, no de otra: cuenta lo que tiene cuando le toca a la siguiente
    for var P in Suyas do
      ApuntaComoQueda(ACargador, ARaiz, P);
  end;
  RemataLasPuestas(ACargador, ARaiz);
end;

procedure PonLasPuestas(ACargador: TCargador; ARaiz: TComponent; const APuestas: TArray<string>);
begin
  TomaLosSitios(ARaiz);
  for var P in APuestas do
  begin
    var Ruta, Valor: string;
    LeePuestaDeRuta(P, Ruta, Valor);
    var Punto := Ruta.LastIndexOf('.');
    var EsDeAbrir := SameText(Valor, 'True') and MatchText(Ruta.Substring(Punto + 1), LAS_QUE_ABREN);
    // (el recien creado de un insert no ha pasado por el lector)
    if EsDeAbrir and (ComponenteDeRuta(ARaiz, Ruta.Substring(0, Punto)) <> nil) then
      TSinConectar.Pon(ComponenteDeRuta(ARaiz, Ruta.Substring(0, Punto)));
    var Paradas := TSinConectar.Veces;
    try
      AplicaEstado(ACargador, ARaiz, P);
      ApuntaComoQueda(ACargador, ARaiz, P);
    except
      on E: Exception do
      begin
        // Connected o Active: si solo ha fallado porque aqui no se conecta, es lo que pide el agente y va al form
        // (ReponLoSinAbrir); si no se puede abrir por otra cosa (un conjunto de datos sin consulta), se queda sin poner,
        // como en el IDE: en el texto, el programa no crearia el form
        if EsDeAbrir then
        begin
          if TSinConectar.Veces > Paradas then
            GPeticion.AbiertasEnFalso := GPeticion.AbiertasEnFalso + [Ruta];
          Continue;
        end;
        Responde(FR_NOT_SET, Ruta);
        if GPeticion.PorQueFalto = '' then
          GPeticion.PorQueFalto := E.Message;
      end;
    end;
  end;
end;

{ El sitio de un control, en la VCL (Left, Top) y en FMX (Position); False si no es uno }
function LeeSitio(AComp: TComponent; out AX, AY: Double): Boolean;
begin
  Result := IsPublishedProp(AComp, 'Position') and (GetObjectProp(AComp, 'Position') <> nil) and
    IsPublishedProp(GetObjectProp(AComp, 'Position'), 'X');
  if Result then
  begin
    AX := GetFloatProp(GetObjectProp(AComp, 'Position'), 'X');
    AY := GetFloatProp(GetObjectProp(AComp, 'Position'), 'Y');
    Exit;
  end;
  Result := IsPublishedProp(AComp, 'Left') and IsPublishedProp(AComp, 'Top');
  if Result then
  begin
    AX := GetOrdProp(AComp, 'Left');
    AY := GetOrdProp(AComp, 'Top');
  end;
end;

procedure PonSitio(AComp: TComponent; AX, AY: Double);
begin
  if IsPublishedProp(AComp, 'Position') then
  begin
    SetFloatProp(GetObjectProp(AComp, 'Position'), 'X', AX);
    SetFloatProp(GetObjectProp(AComp, 'Position'), 'Y', AY);
    Exit;
  end;
  SetOrdProp(AComp, 'Left', Round(AX));
  SetOrdProp(AComp, 'Top', Round(AY));
end;

{ Si AComp esta alineado, a su Align escrito }
function EstaAlineado(AComp: TComponent): Boolean;
begin
  var PI := GetPropInfo(AComp, 'Align');
  Result := (PI <> nil) and (PI.PropType^.Kind = tkEnumeration) and not SinAlinear(GetEnumProp(AComp, PI));
end;

procedure CadaComponenteConRuta(ARaiz: TComponent; const AHaz: TProc<TComponent, string>); forward;

{ Donde esta cada alineado del form antes de que esta peticion toque nada, una vez: con el primero que se pone
  se corren, y ReponLosSitios los necesita donde estaban }
procedure TomaLosSitios(ARaiz: TComponent);
begin
  if GPeticion.SitiosTomados then
    Exit;
  GPeticion.SitiosTomados := True;
  CadaComponenteConRuta(ARaiz,
    procedure(C: TComponent; ARuta: string)
    begin
      var S: TSitioDeAntes;
      S.Comp := C;
      if EstaAlineado(C) and LeeSitio(C, S.X, S.Y) then
        GPeticion.Sitios := GPeticion.Sitios + [S];
    end);
end;

{ Los hermanos alineados a los que esta peticion les pidio sitio, otra vez en el suyo y todos a la
  vez, y los que ya estaban, donde estaban (TomaLosSitios). Uno alineado se recoloca con cada sitio que se le pone,
  y a los de alrededor con el: puestos uno detras de otro, el tercero (Left=20) se comparaba con el segundo ya
  apretado (pidio 10 y estaba en 60) y se colaba delante. Nueve botones de una barra salian en otro orden que el de
  sus Left (informe de campo del 30-dic-2026; en la VCL, igual); y con otros ya en la barra, uno viejo acababa entre
  dos nuevos pedidos detras de el (segundo lector de la 1.41). Leidos de un fichero los ordena su sitio escrito, y
  eso es lo que se pide. Todos los de un padre, sea cual sea su Align: Left y LeftTop van en la misma fila. De uno
  solo, nada }
procedure ReponLosSitios(ACargador: TCargador; ARaiz: TComponent);
const
  SITIOS: array [0 .. 3] of string = ('.Left', '.Top', '.Position.X', '.Position.Y');
type
  TGrupo = record
    Quien: TComponent;
    Suyos: TArray<TComponent>;
    Puestas: TArray<string>;
  end;
var
  Grupos: TArray<TGrupo>;

  procedure Apunta(AComp: TComponent; const APuesta: string);
  begin
    var Quien := ACargador.QuienLoAlinea(AComp);
    if (Quien = nil) or not EstaAlineado(AComp) then
      Exit;
    var G := 0;
    while (G <= High(Grupos)) and (Grupos[G].Quien <> Quien) do
      Inc(G);
    if G > High(Grupos) then
    begin
      SetLength(Grupos, G + 1);
      Grupos[G].Quien := Quien;
    end;
    if TArray.IndexOf<TComponent>(Grupos[G].Suyos, AComp) < 0 then
      Grupos[G].Suyos := Grupos[G].Suyos + [AComp];
    Grupos[G].Puestas := Grupos[G].Puestas + [APuesta];
  end;

var
  Ruta, Valor: string;
begin
  Grupos := nil;
  for var P in GPeticion.Puestas do
    if LeePuestaDeRuta(P, Ruta, Valor) then
      for var S in SITIOS do
        if EndsText(S, Ruta) then
        begin
          // (Margins.Left no nombra a nadie: su componente seria "Boton.Margins")
          var C := ComponenteDeRuta(ARaiz, Ruta.Substring(0, Ruta.Length - S.Length));
          if C <> nil then
            Apunta(C, P);
        end;
  for var G in Grupos do
    if Length(G.Suyos) > 1 then
    begin
      ACargador.ParaDeAlinear(G.Quien, True);
      try
        for var S in GPeticion.Sitios do
          if ACargador.QuienLoAlinea(S.Comp) = G.Quien then
            PonSitio(S.Comp, S.X, S.Y);
        for var P in G.Puestas do
          AplicaEstado(ACargador, ARaiz, P);
      finally
        ACargador.ParaDeAlinear(G.Quien, False);
      end;
      for var P in G.Puestas do
      begin
        ApuntaComoQueda(ACargador, ARaiz, P);
        LeePuestaDeRuta(P, Ruta, Valor);
        Responde(FR_PLACED, Ruta);
      end;
    end;
end;

procedure RemataLasPuestas(ACargador: TCargador; ARaiz: TComponent);
begin
  if GPeticion.PorQueFalto <> '' then
    raise ERender.Create(GPeticion.PorQueFalto);
  ReponLosSitios(ACargador, ARaiz);
  for var D in GPeticion.Dejadas do
    if ComoQueda(ACargador, ARaiz, D) <> D then
    begin
      var Ruta, Valor: string;
      LeePuestaDeRuta(D, Ruta, Valor);
      Responde(FR_UNDONE, Ruta);
    end;
end;

function EjeDetras(const ANuevo, AAhora: string; const AEje: TFunc<string, Char>; out AAlign: string): Char;
var
  Ruta, Valor: string;
begin
  AAlign := AAhora;
  for var P in GPeticion.Puestas do
    if LeePuestaDeRuta(P, Ruta, Valor) and SameText(Ruta, ANuevo + '.Align') then
      AAlign := Valor.Trim;
  Result := AEje(AAlign);
  for var S in GPeticion.SinSitio do
    if LeePuestaDeRuta(S, Ruta, Valor) and SameText(Ruta, ANuevo + '.' + FR_SIN_SITIO) and
       (Valor.IndexOf(Result) >= 0) then
      Exit;
  Result := FR_EJE_NINGUNO;
end;

function ElUnicoSinSitio: string;
var
  Ruta, Valor: string;
begin
  Result := '';
  if (Length(GPeticion.SinSitio) = 1) and LeePuestaDeRuta(GPeticion.SinSitio[0], Ruta, Valor) then
    Result := Ruta.Substring(0, Ruta.LastIndexOf('.'));
end;

procedure QuitaElBorrado(ARaiz: TComponent);
begin
  if GPeticion.Quitado = '' then
    Exit;
  var Quitado := ComponenteDeRuta(ARaiz, GPeticion.Quitado);
  if Quitado = nil then
    raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_SIN_COMPONENTE_FMT, [GPeticion.Quitado]));
  if Quitado <> ARaiz then
    Quitado.Free;
end;

{ Cada componente con nombre que posee ARaiz, y los que poseen ellos (los de un frame
  en linea), con su ruta por EL nombrador (RutaDeComponente: Frame11.Edit1, como los
  lee ComponenteDeRuta). Uno sin nombre no se puede nombrar: ni el ni los suyos. EL
  recorrido de ORDER= y de ALIGNED=: estaba dos veces, cada una con su prefijo a mano
  (F5 de los revisores de la 1.33). }
procedure CadaComponenteConRuta(ARaiz: TComponent; const AHaz: TProc<TComponent, string>);

  procedure DeLosSuyos(ADueno: TComponent);
  begin
    for var I := 0 to ADueno.ComponentCount - 1 do
    begin
      var C := ADueno.Components[I];
      if C.Name = '' then
        Continue;
      AHaz(C, RutaDeComponente(ARaiz, C));
      DeLosSuyos(C);
    end;
  end;

begin
  DeLosSuyos(ARaiz);
end;

{ EL escritor de ORDER=: el orden del escritor de AObj, con su ruta (F5 de la 1.33:
  estaba en tres sitios) }
procedure RespondeOrden(const ARuta: string; AObj: TPersistent);
begin
  Responde(FR_ORDER, ListaDelComponente(ARuta, OrdenDelEscritor(AObj)));
end;

{ ORDER= de la raiz (por su nombre) y de cada componente que posee, por su ruta
  (CadaComponenteConRuta) }
procedure RespondeOrdenes(ARaiz: TComponent);
begin
  RespondeOrden(ARaiz.Name, ARaiz);
  CadaComponenteConRuta(ARaiz,
    procedure(C: TComponent; ARuta: string)
    begin
      RespondeOrden(ARuta, C);
    end);
end;

{ ALIGNED= de cada control con Align, por su ruta (la de RespondeOrdenes): el de su clase
  CARGADA, por la RTTI - tambien el que el form no escribe por ser el valor por defecto de
  su clase (un TSplitter alLeft, un TStatusBar alBottom), que el texto no dice y la tabla
  no guarda -; los de ninguno (alNone, None) no salen. El orden a la vista de los alineados
  agrupaba por el texto (B4 del revisor de la 1.32.0). En la VCL, tambien si es de ventana o
  grafico (GClaseDeVentana): el escritor guarda los graficos delante, y el servidor coloca
  por su posicion a uno de un grupo mixto }
procedure RespondeAlineados(ARaiz: TComponent);
begin
  CadaComponenteConRuta(ARaiz,
    procedure(C: TComponent; ARuta: string)
    begin
      var PI := GetPropInfo(C, 'Align');
      if (PI <> nil) and (PI.PropType^.Kind = tkEnumeration) then
      begin
        var A := GetEnumProp(C, PI);
        if not SinAlinear(A) then
        begin
          if GClaseDeVentana <> nil then
            A := A + FR_LISTA_SEP + (if C.InheritsFrom(GClaseDeVentana) then FR_ALIGNED_VENTANA
              else FR_ALIGNED_GRAFICO);
          Responde(FR_ALIGNED, ListaDelComponente(ARuta, A));
        end;
      end;
    end);
end;

{ Las propiedades del componente ANombre en ALineas, un form en texto: de APrimera a la linea de delante de ADetras, con
  ASangria. Solo los del propio form: lo de dentro de un frame en linea vive en su fichero. False si no esta }
function SusPropiedades(ALineas: TStrings; const ANombre: string; out APrimera, ADetras, ASangria: Integer): Boolean;
var
  Clave, Nombre, Clase: string;
begin
  Result := False;
  var DelFrame := -1; // la sangria del frame en linea en el que se esta; -1 si en ninguno
  for var I := 0 to ALineas.Count - 1 do
  begin
    var Linea := ALineas[I];
    if (DelFrame >= 0) and (SangriaDe(Linea) <= DelFrame) then
      DelFrame := -1;
    // (la regla de la linea de objeto cuesta: solo a las que pueden serlo)
    if (DelFrame >= 0) or not (Linea.Contains(' ' + ANombre + ':') or Linea.Contains('inline ')) or
       not LineaDeObjeto(Linea, Clave, Nombre, Clase) then
      Continue;
    if SameText(Nombre, ANombre) then
    begin
      APrimera := I + 1;
      ADetras := APrimera;
      ASangria := SangriaDe(Linea) + 2;
      while (ADetras < ALineas.Count) and (SangriaDe(ALineas[ADetras]) >= ASangria) and
            not ((SangriaDe(ALineas[ADetras]) = ASangria) and LineaDeObjeto(ALineas[ADetras], Clave, Nombre, Clase)) do
        Inc(ADetras);
      Exit(True);
    end;
    if SameText(Clave, 'inline') then
      DelFrame := SangriaDe(Linea);
  end;
end;

{ Lo que el form pide que este abierto y cargado no lo esta (Connected y Active de una conexion o un conjunto de datos),
  otra vez en lo escrito (AEscrito), en su sitio. El escritor no lo da, y quien tocaba otra cosa de ese componente se lo
  quitaba al form, con "nothing to undo": el programa dejaba de conectar sin que nada lo dijera (segundo lector de la
  1.41; asi desde antes de la 1.40). Lo que pide: lo que dicen sus ficheros, del primer ancestro a el (el ultimo que lo
  nombra), y lo que acaba de poner el agente, que manda }
procedure ReponLoSinAbrir(ARaiz: TComponent; AEscrito: TStrings);
var
  Pedidas: TDictionary<string, Boolean>;
  Primera, Detras, Sangria: Integer;
begin
  if (GPeticion.PidenAbrir = nil) and (GPeticion.AbiertasEnFalso = nil) then
    Exit;
  // (por como los nombra Pascal: el agente puede escribir connected)
  Pedidas := TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  try
    for var P in GPeticion.PidenAbrir do
      if P.Raiz = ARaiz then
        Pedidas.AddOrSetValue(P.Nombre + '.' + P.Prop, P.Si);
    for var P in GPeticion.Puestas do
    begin
      var Cual, Valor: string;
      LeePuestaDeRuta(P, Cual, Valor);
      if MatchText(Cual.Substring(Cual.LastIndexOf('.') + 1), LAS_QUE_ABREN) then
        Pedidas.AddOrSetValue(Cual, MatchText(Cual, GPeticion.AbiertasEnFalso));
    end;
    for var P in Pedidas do
    begin
      if not P.Value then
        Continue;
      var Punto := P.Key.LastIndexOf('.');
      var Prop := P.Key.Substring(Punto + 1);
      var Comp := ARaiz.FindComponent(P.Key.Substring(0, Punto));
      if Comp = nil then
        Continue;
      var PI := GetPropInfo(Comp, Prop, [tkEnumeration]);
      if (PI = nil) or (GetOrdProp(Comp, PI) <> 0) or not SusPropiedades(AEscrito, Comp.Name, Primera, Detras, Sangria) then
        Continue;
      // delante de la primera que el escritor pone detras: una publicada posterior, o las que se escriben por codigo
      // (Left y Top de un no visual), que van al final
      var Orden := OrdenDelEscritor(Comp).Split([FR_LISTA_SEP]);
      while Primera < Detras do
      begin
        if SangriaDe(AEscrito[Primera]) = Sangria then
        begin
          var La := IndexText(AEscrito[Primera].Trim.Split([' ', '.'])[0], Orden);
          if (La < 0) or (La > IndexText(Prop, Orden)) then
            Break;
        end;
        Inc(Primera);
      end;
      AEscrito.Insert(Primera, StringOfChar(' ', Sangria) + GetPropName(PI) + ' = True');
    end;
  finally
    Pedidas.Free;
  end;
end;

procedure EscribeComoElIde(ARaiz: TComponent);
var
  Bin: TMemoryStream;
  Bytes: TBytes;
  Lineas: TStringList;
begin
  Bin := TMemoryStream.Create;
  Lineas := TStringList.Create;
  try
    Bin.WriteComponent(ARaiz); // el flujo TPF0, lo que guarda el IDE
    SetLength(Bytes, Bin.Size);
    if Bin.Size > 0 then
      Move(Bin.Memory^, Bytes[0], Bin.Size);
    // a texto por EL conversor de la casa (Lsp.DesignerForma), el del servidor
    Lineas.Text := DesignerBinarioATexto(Bytes);
    ReponLoSinAbrir(ARaiz, Lineas);
    for var L in Lineas do
      Responde(FR_WRITTEN, L);
    // ...y con --orders, el orden del escritor de CADA componente (ORDER=, uno por
    // componente): el aplanado coloca ahi lo que este escritor no da de toda la
    // cadena (P5 de la 1.32.0)
    if GPeticion.Ordenes then
      RespondeOrdenes(ARaiz);
    // ...y el Align cargado de cada control (B4 del revisor de la 1.32.0)
    RespondeAlineados(ARaiz);
    // ...y de cada componente pedido, el orden de su escritor (ORDER=): ahi coloca
    // el servidor lo que este escritor no puede dar (1.22.1). Cada uno con su nombre
    // delante: una tanda de set se juzga en UNA carga (F2 de la 1.35)
    for var Comp in GPeticion.Componentes do
    begin
      var C := ComponenteDeRuta(ARaiz, Comp);
      if C <> nil then
      begin
        RespondeOrden(Comp, C);
        // ...y las que su clase no guarda nunca por su nombre (UNSTORED=), y lo
        // que define por codigo sin escritor (BYCODE=)
        var PorCodigo: string;
        Responde(FR_UNSTORED, ListaDelComponente(Comp, NuncaGuardadas(C, PorCodigo)));
        Responde(FR_BYCODE, ListaDelComponente(Comp, PorCodigo));
        // ...si vive dentro de otro (PARENTOF=): lo dice SU clase (HasParent), y en cual
        // quedo, la suya (GetParentComponent), leido donde lo pone el fichero
        if C.HasParent then
        begin
          var Padre := C.GetParentComponent;
          Responde(FR_PARENT_OF, ListaDelComponente(Comp, (if Padre <> nil then Padre.Name else '')));
        end;
        // ...y las unidades que su clase pide al soltarla (REQUIRES=, sus editores de
        // seleccion), si se pregunta (--askeditors: insert)
        if GPeticion.PreguntaEditores then
        begin
          var SinPreguntar: string;
          Responde(FR_REQUIRES, ListaDelComponente(Comp, UnidadesQuePide(C, ARaiz, SinPreguntar)));
          Responde(FR_NOT_ASKED, ListaDelComponente(Comp, SinPreguntar));
        end;
      end;
    end;
  finally
    Lineas.Free;
    Bin.Free;
  end;
end;

function ConvierteComoElIde: Integer;
var
  Bytes, Salida: TBytes;
begin
  Result := FR_RC_OK;
  ArrancaVigia(GPeticion.TiempoMs);
  try
    try
      Bytes := TFile.ReadAllBytes(GPeticion.Path);
      try
        if GPeticion.Convierte = FR_CONVIERTE_TEXTO then
          Salida := TEncoding.UTF8.GetBytes(DesignerBinarioATexto(Bytes))
        else
          Salida := DesignerTextoARecurso(Bytes);
      except
        on E: Exception do
        begin
          // el conversor solo lee esos bytes: lo que lanza es del contenido,
          // y la linea la dice el formato de ESTE proceso (su idioma)
          Responde(FR_LINE, IntToStr(LineaDeErrorDelParser(E.Message)));
          Responde(FR_NOT_LOADED, EnCabezaYPartes(E.ClassName, '', E.Message)); // bytes, sin fichero
          RespondeExcepcion(E);
          Exit(FR_RC_ERROR);
        end;
      end;
      TFile.WriteAllBytes(GPeticion.Salida, Salida);
    except
      on E: Exception do
      begin
        // leer --path o escribir --out: del ayudante, no del form
        RespondeExcepcion(E);
        Result := FR_RC_ERROR;
      end;
    end;
  finally
    ParaVigia;
  end;
end;

procedure TCargador.Lee(const AFichero: string; AInstancia: TComponent);
var
  Cab: TCabecera;
  Ancestro, Fichero: string;
  Cadena: TStringList;

  // una clase del MARCO (TForm, TCustomForm, TFrame, TDataModule...): la
  // dicen las cadenas de herencia de las raices que disena el IDE - la clase
  // de la raiz que se acaba de crear, el frame de este marco y el modulo de
  // datos, que se carga en la form oculta (revisor 7, M1: con la raiz sola se
  // perdia TDataModule) - y no una lista (norma 6; habia cuatro nombres a
  // mano). Esas no tienen fichero ni componentes que leer
  function DelMarco(const AClase: string): Boolean;

    function EnCadena(C: TClass): Boolean;
    begin
      while C <> nil do
      begin
        if SameText(C.ClassName, AClase) then
          Exit(True);
        C := C.ClassParent;
      end;
      Result := False;
    end;

  begin
    Result := EnCadena(AInstancia.ClassType) or EnCadena(ClaseFrame) or EnCadena(TDataModule);
  end;

begin
  // la cadena de ancestros, del mas lejano al propio fichero
  Cadena := TStringList.Create;
  try
    Cadena.Add(AFichero);
    Cab := Cabecera(AFichero);
    Fichero := AFichero;
    while SameText(Cab.Palabra, 'inherited') do
    begin
      Ancestro := AncestroDeClase(Fichero, Cab.Clase, FLeidos);
      if Ancestro = '' then
      begin
        // una VISTA FMX: ningun .pas declara su clase (la crea el IDE al
        // disenar), y su ancestro es el maestro que el .pas de este declara
        var Maestro := MaestroDeVista(Fichero, FLeidos);
        if (Maestro <> '') and (Cadena.IndexOf(Maestro) < 0) then
        begin
          Fichero := Maestro;
          Cadena.Insert(0, Fichero);
          Cab := Cabecera(Fichero);
          Continue;
        end;
        FAvisos.Add(MsgFmt(SN_RENDER_HEREDA_SIN_PAS_FMT, [ExtractFileName(Fichero)]));
        FSinLeer.Add(ExtractFileName(Fichero));
        Break;
      end;
      Fichero := FicheroDeClase(ExtractFilePath(AFichero), Ancestro, Fichero);
      if Fichero = '' then
      begin
        if not DelMarco(Ancestro) then
        begin
          if FNoCargan.Count > 0 then
            FAvisos.Add(MsgFmt(SN_RENDER_ANCESTRO_NO_CARGA_FMT, [Ancestro,
              string.Join(', ', FNoCargan.ToStringArray)]))
          else
            FAvisos.Add(MsgFmt(SN_RENDER_ANCESTRO_SIN_FICHERO_FMT, [Ancestro]));
          FSinLeer.Add(Ancestro);
        end;
        Break;
      end;
      if Cadena.IndexOf(Fichero) >= 0 then
        Break; // un ciclo no es una cadena
      Cadena.Insert(0, Fichero);
      Cab := Cabecera(Fichero);
    end;
    // quien nombra una clase es el fichero que se esta leyendo, no el form pedido
    var Antes := FLeyendo;
    var RaizAntes := FRaizLeyendo;
    try
      try
        for var F in Cadena do
        begin
          FLeyendo := F;
          FRaizLeyendo := AInstancia;
          LeeUno(F, AInstancia);
        end;
      except
        // el fichero donde nacio: el de mas dentro, el primero que lo apunta
        if FFalloEn = '' then
          FFalloEn := FLeyendo;
        raise;
      end;
    finally
      FLeyendo := Antes;
      FRaizLeyendo := RaizAntes;
    end;
  finally
    Cadena.Free;
  end;
end;

procedure TCargador.LeeRaiz(const AFichero, ANombre: string; ARaiz: TComponent);
begin
  // el nombre de la cabecera ANTES de leer: en modo diseno TReader lee el de
  // la raiz y lo descarta (ReadRootComponent), y el error de una propiedad de
  // un componente sin nombre lleva su ClassName - "ignored" decia nuestra
  // clase (TFormOculta, form_XXXX, TFrame) y sin linea (H9 de la 1.19.2).
  // Fuera de diseno lo pone el propio lector, unico entre los globales
  if (ANombre <> '') and (csDesigning in ARaiz.ComponentState) then
    ARaiz.Name := ANombre;
  Lee(AFichero, ARaiz);
  if ANombre <> '' then
    ARaiz.Name := ANombre;
end;


function ModuloCargado(const APatron: string): HMODULE;
var
  Nombre: array[0..MAX_PATH] of Char;
begin
  Result := 0;
  for var M in ModulosDelProceso do
    if (GetModuleFileName(M, Nombre, Length(Nombre)) > 0) and
       TRegEx.IsMatch(ExtractFileName(string(Nombre)), '(?i)' + APatron) then
      Exit(M);
end;

function ExportDe(AModulo: HMODULE; const ARutina: string): Pointer;
var
  Dos: PImageDosHeader;
  Nt: PImageNtHeaders;
  Dir: PImageExportDirectory;
  Nombres, Funciones: PDWORD;
  Ordinales: PWord;
  Base: NativeUInt;
begin
  Result := nil;
  if AModulo = 0 then
    Exit;
  Base := NativeUInt(AModulo);
  Dos := Pointer(Base);
  if Dos._lfanew <= 0 then
    Exit;
  Nt := Pointer(Base + NativeUInt(Dos._lfanew));
  if Nt.Signature <> IMAGE_NT_SIGNATURE then
    Exit;
  var Rva := Nt.OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_EXPORT].VirtualAddress;
  if Rva = 0 then
    Exit;
  Dir := Pointer(Base + Rva);
  Nombres := Pointer(Base + Dir.AddressOfNames);
  Ordinales := Pointer(Base + Dir.AddressOfNameOrdinals);
  Funciones := Pointer(Base + Dir.AddressOfFunctions);
  for var I := 0 to Integer(Dir.NumberOfNames) - 1 do
  begin
    var Nombre := string(PAnsiChar(Base + PDWORD(NativeUInt(Nombres) + NativeUInt(I) * SizeOf(DWORD))^));
    // '@Unidad@Rutina$<tipos>': la rutina entera, entre '@' y '$'; una
    // VARIABLE se exporta sin tipos: '@Unidad@Variable'
    if Nombre.Contains('@' + ARutina + '$') or Nombre.EndsWith('@' + ARutina) then
    begin
      var Ordinal := PWord(NativeUInt(Ordinales) + NativeUInt(I) * SizeOf(Word))^;
      Exit(Pointer(Base + PDWORD(NativeUInt(Funciones) + NativeUInt(Ordinal) * SizeOf(DWORD))^));
    end;
  end;
end;

initialization
  // lo que matamos, lo limpiamos; y lo que nunca finaliza (los bpl), tambien
  ExitProcessProc := LimpiaAtomosAlSalir;
  // el protocolo, en UTF-8: con stdout en un pipe la RTL escribia en la ANSI y
  // el servidor lo leia con otra pagina - un nombre con acento llegaba roto en
  // WRITTEN=, ROOT=, NONVISUALS= e IGNORED= (revisor 5 de la noche, A1: el
  // juez del orden perdia al hermano y aceptaba en falso)
  SetTextCodePage(Output, CP_UTF8);
  GRegistradas := TDictionary<TClass, Boolean>.Create;
  GModulosDeDiseno := TStringList.Create;
  GEditoresDeSeleccion := TList<TPair<TClass, TClass>>.Create;
  GModulos := TList<HMODULE>.Create;
  GModulosDatos := TDictionary<string, HMODULE>.Create;

finalization
  GModulosDatos.Free;
  GModulos.Free;
  GRegistradas.Free;
  GModulosDeDiseno.Free;
  GEditoresDeSeleccion.Free;
  GConocidos.Free;

end.
