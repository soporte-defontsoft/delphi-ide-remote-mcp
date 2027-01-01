unit Bat.Prueba;

{ Lo que casi todas las baterias tienen en comun: su carpeta, su jaula (la raiz del servidor), su copia del servidor y una sesion
  con el, y dejarlo todo recogido al acabar. Cada una hereda y cuenta lo suyo en Mide. Y los ayudantes de escribir, leer y mirar. }

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.RegularExpressions, Bat.Arnes, Lsp.Casa, Lsp.Papelera;

type
  TPrueba = class abstract
  private
    FCortada: Boolean; // se ha caido a mitad: su carpeta se guarda
  strict private
    FSesiones: TArray<TCliente>;
    FServidores: TArray<TServidorHttp>;
    FOtras: TArray<string>;
    { La apunta para cerrarla al acabar; es la de la bateria si lo era esa. La piden tambien desde los hilos. }
    procedure Toma(ASesion, AEnVezDe: TCliente);
  protected
    Base, Jaula, Exe: string;
    { La sesion de casi todas: la abre Arranca. }
    Srv: TCliente;
    { En que carpeta de Base va el servidor, y con el sus logs y su settings.ini: '' es en la misma Base. }
    function SitioDelExe: string; virtual;
    { Los programas que van junto al servidor (RENDERIZADORES, CONVERSOR). }
    function Ayudantes: TArray<string>; virtual;
    { Un servidor con la jaula de raiz, y lo que se le anada. Vive hasta el final, o hasta Cierra. ANombre, el que dice el
      cliente ('', el de la bateria; SIN_NOMBRE, ninguno). AErrores, el fichero de su salida de errores. }
    function Arranca(const AEntorno: TArray<string> = nil; APlazo: Integer = 120; const ACarpeta: string = '';
      const AExe: string = ''; const ANombre: string = ''; const AProtocolo: string = ''; const AErrores: string = ''): TStdio;
    { Otra carpeta vacia, fuera de la jaula; se borra al acabar. }
    function OtraCarpeta(const ANombre: string): string;
    { El paclient de mentira (Bat.Paclient: este mismo programa, con ese nombre), fuera de la jaula: un programa en una carpeta
      donde la sesion escribe no se lanza. Su log, el que se le pida en MCP_STUB_LOG. }
    function PaclientFalso: string;
    { El servidor por HTTP, con el settings.ini que la bateria dejo a su lado; y un cliente suyo, con su token. AExe, el de
      otra carpeta (CopiaExe), con su settings.ini. ASalida, el fichero donde queda lo que escribe en su consola. ACarpeta, donde corre. }
    function ArrancaHttp(APuerto: Integer; const AEntorno: TArray<string> = nil; const AExe: string = '';
      ADelIni: Boolean = False; const ASalida: string = ''; const ACarpeta: string = ''): TServidorHttp;
    procedure Para(var AServidor: TServidorHttp);
    { Cierra todo lo abierto y borra su carpeta, para mirar que no quede; si no, lo hace el arnes al acabar. }
    procedure Recoge;
    function Cliente(APuerto: Integer; const AToken: string; APlazo: Integer = 120; const ANombre: string = ''): THttp;
    { Otra sesion en el mismo servidor de ese cliente HTTP: la identidad va atada a la sesion, y cada agente es la suya. Si era
      el de la bateria, desde aqui Llama habla por la nueva. }
    function OtraSesion(ACliente: TCliente; const ANombre: string): THttp;
    procedure Cierra(var ACliente: TCliente);
    function Llama(const ATool: string; const AArgs: array of const; APlazo: Integer = 0): string; overload;
    function Llama(const ATool: string; AArgs: TJSONObject; APlazo: Integer = 0): string; overload;
    { El MENSAJE entero de esa llamada (con su isError), no el texto que lleva dentro: ese, TextoDe. }
    function Mensaje(const ATool: string; AArgs: TJSONObject; APlazo: Integer = 0): TJson;
  public
    constructor Create(const ANombre: string); virtual;
    destructor Destroy; override;
    procedure Mide; virtual; abstract;
  end;

  TClaseDePrueba = class of TPrueba;
  TMira = reference to function(const ATexto: string): Boolean;
  TMiraJson = reference to function(const AQue: TJson): Boolean;
  TDiceJson = reference to function(const AQue: TJson): string;

procedure Apunta(const ANombre, ATitulo: string; AClase: TClaseDePrueba; AJuzgaFuentes: Boolean = False); overload; // como la de Bat.Arnes

{ ---- ficheros. Lo CRUDO de uno es un texto con un caracter por byte: se compara, se busca y se corta como cualquier otro. }
function Existe(const ARuta: string): Boolean;            // fichero o carpeta
function EsAbsoluta(const ARuta: string): Boolean;        // con su unidad y su barra, o de red; una mal escrita, tambien se mira
function TextoDe(const AMensaje: TJson): string;          // el de un Mensaje entero
function EstaElNombre(const ARuta: string): Boolean;      // tambien un enlace roto, cuyo destino no existe
procedure CreaCarpeta(const ARuta: string);               // con las que falten, y de cualquier largo
procedure Renombra(const ADe, AA: string);                // un fichero o una carpeta; si Windows no deja, la bateria se corta
{ Lo que hay escrito, en UTF-8 sin su BOM y con sus saltos; '' si no existe: un check rojo, no una bateria que se cae. }
function TalCual(const AFichero: string): string;
function Nombres(const ACarpeta: string): TArray<string>; // lo que hay dentro, sin ruta y en orden
function DeBytes(const A: TBytes): string; // un caracter por byte
function ABytes(const ACrudo: string): TBytes; // y al reves
function Azar(ACuantos: Integer): string;    // esos bytes al azar, en crudo
{ La carpeta node\ junto a la copia del servidor, con los programas del build bajo prueba; da el lanzador Win64, el que corre el
  paclient de mentira (MCP_STUB_RUNJOB_EXE). Por defecto SOLO los lanzadores: con el nodo de escritorio, un gesto por un perfil se
  hace en el escritorio REAL de esta maquina (Bat.Paclient). Quien lo necesita pide NODOS, y dice como no mueve nada. }
const
  LANZADORES: TArray<string> = ['McpRunJob', 'McpRunJob.exe'];
  NODOS: TArray<string> = ['McpRunJob', 'McpRunJob.exe', 'McpDesktopNode', 'McpDesktopNode.exe'];
  { Un id de trabajo con la forma buena que ningun servidor emitio: lo que se niega por ajeno, no por mal formado. }
  TRABAJO_AJENO = '20991231-235959999-deadbeef';
function NodoJunto(const ADonde: string; const ANodos: TArray<string> = nil): string;
function BinarioDelNodo(const ANombre: string): string; // el del build bajo prueba
{ Otro programa 'tiene' el fichero hasta que se suelte (Free): sin compartir, o con ALectura leer si, mover o escribir no. }
function Cogido(const AFichero: string; ALectura: Boolean = False): TStream;
function Crudo(const AFichero: string): string;
function BytesDe(const AFichero: string): string; // lo mismo, y '' si no existe
procedure EscribeCrudo(const AFichero, ACrudo: string);
procedure Agrega(const AFichero, ACrudo: string); // al final
function DeUtf8(const ACrudo: string): string;
function AUtf8(const ATexto: string): string;
function DeAnsi(const ACrudo: string): string;
function AAnsi(const ATexto: string): string;
{ Un fichero de texto como lo lee un programa, con los saltos en LF: en la pagina de la maquina, o en UTF-8. }
function Texto(const AFichero: string): string;
function TextoUtf8(const AFichero: string): string;
{ Los saltos LF, en CRLF. }
function Crlf(const ATexto: string): string;
{ Un fichero de texto como lo guarda un editor de Windows: CRLF y la pagina de la maquina. }
procedure EscribeDos(const AFichero, ATexto: string);

{ ---- la papelera del servidor. PAPELERA, su carpeta; el cajon, un CAJON_ de Lsp.Papelera; TEMPORALES, la de sus temporales }
function PAPELERA: string;
function TEMPORALES: string;
{ Las copias SELLADAS de un fichero en la papelera de una carpeta, de todos los dias: el lector de lo que compone TrashPathFor
  (<carpeta>\__delphi-patch\<dia>\<cajon>\<nombre>-<hhnnsszzz>). Sin nombre, las de cualquiera; sin cajon, de todos. }
function Copias(const ACarpeta: string; const ANombre: string = ''; const ACajon: string = ''; ABajo: Boolean = False): TArray<string>;

{ ---- lo que dice una respuesta }
function NoEs(const AResp, AConstante: string): Boolean;   // una respuesta de verdad, y NO trae ese mensaje
{ Dice que lo que sobra de lo enviado va con ESO ('dirs=false'), por cualquiera de sus dos formatos. }
function DiceQueVaCon(const AResp, AModos: string): Boolean;
function Compilo(const AResp: string): Boolean;            // un delphi_build que compilo: success=true
{ Las rutas de la nota SYS-048 (SN_FOTO_DEJADOS_FMT): lo que la operacion NUNCA escribio y otro cambio, que el deshacer deja como esta.
  Y si nombra ese fichero, dado con su ruta entera: por la ruta de cada fila, no el nombre por subcadena (red.txt pasaba por d.txt). }
function Dejados(const AResp: string): TArray<string>;
function DejadoNombra(const AResp, AFichero: string): Boolean;
{ delphi_git status dice arbol LIMPIO: git contesto, y tras la linea de la rama ("## ...") no hay ni un fichero. }
function ArbolLimpio(const AResp: string): Boolean;
function LlegoAGit(const AResp: string): Boolean;          // la orden llego a git, y el contesto
function TablaLista(const AResp: string): Boolean;
{ La respuesta sin la nota de esa constante, y la nota: desde su etiqueta hasta el final, '' si no la trae. }
function SinLaNota(const AResp, AConstante: string): string;
function LaNota(const AResp, AConstante: string): string;
function VersionDelExe(const AFichero: string): string; // '2.3.4.5'; '' si no la lleva
function Ids(const ATexto: string): TArray<string>;        // los de sus etiquetas, en orden

{ ---- rutas }
function Virtual(const ARuta: string): string; // como la ensena el servidor: srvd:\...
function Larga(const ARuta: string): string;
function Corta(const ARuta: string): string;   // su alias 8.3; '' si no lo hay
{ La ultima parte de ACarpeta puede llevar comodines (srv\tmp\caja-*): se mira en cada una que case. }
function Ficheros(const ACarpeta, AMasca: string; AHondo: Boolean = False): TArray<string>;
{ Lo mismo con las CARPETAS que casen tambien, como glob: para decir que no queda nada, la carpeta vacia cuenta. }
function Entradas(const ACarpeta, AMasca: string): TArray<string>;

{ ---- argumentos que son objetos o listas: ['edits', Lista([Obj(['old', A, 'new', B])])] }
function Obj(const A: array of const): TJSONObject;
function Lista(const A: array of const): TJSONArray;
function ListaDe(const A: TArray<string>): TJSONArray;
function ListaJson(const A: TArray<string>): TJSONArray; overload;  // cada uno, ya en JSON (EnJson)
function ListaJson(const A: TArray<TJson>): TJSONArray; overload;
function Nulo: TJSONNull;
function EnJson(AValor: TJSONValue): string;               // y lo libera

{ Unos argumentos y otros encima: si coincide el nombre, manda el de B. Para Llama y Call. }
function Une(const A, B: array of const): TJSONObject;
{ La tabla del disenador de ese marco ('vcl' o 'fmx'), esperada: lo que contesta, para TablaLista. }
function EsperaTabla(ACliente: TCliente; const AMarco: string): string;
{ delphi_designer con esos argumentos, otra vez mientras diga que la tabla se genera, hasta que AQuiere lo de por bueno. }
function EsperaInfoQue(ACliente: TCliente; const AArgs: TJson; AQuiere: TMira; ATope: Integer = 240): string;
{ Las dos, la de vcl y la de fmx. }
function Tablas(ACliente: TCliente): TArray<string>;
{ La carpeta no se deja listar (un deny a quien corre la bateria) hasta que se llama con False. }
procedure Ilegible(const ACarpeta: string; ASi: Boolean);
{ Letras que no son una unidad de esta sesion ni un mapeo de la cuenta: para el servidor, unidades que no existen. }
function LetrasLibres(ACuantas: Integer): TArray<string>;
{ Las unidades de disco FIJAS que hay ('C:', 'D:'), como las dice Windows: quien necesita OTRA unidad que exista, de aqui. }
function UnidadesFijas: TArray<string>;
{ Una carpeta (sin crear) en un disco fijo que no es el de las baterias; '' si no lo hay. Dentro de la que diga
  DELPHI_MCP_TEST_DISKDIR o, sin ella, de delphi-mcp-tests en ese disco, que se quita al salir si queda vacia: nada suelto en la
  raiz de un disco (David, 29-dic-2026: "dejar de hacer carpetas desperdigadas"). Alli no llega Borra: la bateria quita
  por su nombre cada cosa que deja, y la carpeta con QuitaCarpeta. }
function EnOtraUnidad(const ANombre: string): string;
{ Una unidad ('E:') que es esa carpeta, con subst; y quitarla. De una bateria en una: dos subst a la vez de la misma letra
  valen los dos, y una se queda con la carpeta de la otra. Desde la primera letra: LetrasLibres las da desde la ultima. }
function MontaUnidad(const ACarpeta: string): string;
procedure DesmontaUnidad(const AUnidad: string);
{ Las letras de unidad de verdad que se escapan en un texto (el servidor ensena srvd:\...); nil si ninguna. }
function FugaDeLetra(const ATexto: string): TArray<string>; overload;
{ Solo esas letras; sin separador, 'n:' a secas tambien. }
function FugaDeLetra(const ATexto: string; const ALetras: TArray<string>; AConSeparador: Boolean = True): TArray<string>; overload;
{ Un texto dentro de un XML, y una ruta virtual (srvd:\...) bien escrita. }
function EscapaXml(const ATexto: string): string;
function EsVirtual(const ARuta: string): Boolean;
function EnBase64(const ACrudo: string): string;
function DeBase64(const ATexto: string): string; // en crudo
{ El trozo que falta para ser UTF-16 LE, y al reves. }
function AUtf16(const ATexto: string): string;
function DeUtf16(const ACrudo: string): string;

{ Al empezar una bateria cuyos fixtures y lo que espera son de la pagina 1252: en otra maquina lo dice y no mide. }
procedure SoloEnLa1252;
{ El SDK que el IDE de esta maquina tiene por defecto para una plataforma ('zorin18'); '' si ninguno: entonces no se compila aqui. }
function SdkPorDefecto(ACliente: TCliente; const APlataforma: string): string;
{ Los segundos de un reloj que solo avanza. }
function Segundos: Double;
{ Lo que casa el formato, en orden: su parentesis, sus parentesis con | en medio, o entero si no tiene. }
function Todas(const ATexto, AFormato: string): TArray<string>;
{ Si queda media pareja de un caracter de dos (un emoji partido) en ese texto. }
function MedioCaracter(const ATexto: string): Boolean;
{ El primer grupo de lo primero que case con ese formato (el ^ y el $, los del texto entero); '' si no casa. }
function PrimerGrupo(const ATexto, AFormato: string): string;
{ Las imagenes de una respuesta entera (la de Mensaje): los bytes de cada bloque de imagen de su content, que es lo que ve el agente. }
function Imagenes(const AMensaje: TJson): TArray<string>;

{ ---- textos }
function Lineas(const ATexto: string): TArray<string>;
function Cola(const ATexto: string; ACuantos: Integer): string; // sus ultimos caracteres
function UnoUOtro(const A, B: string): string; // A, y si no dice nada, B
function Veces(const ATrozo, ATexto: string): Integer;
function TraeTodas(const ATexto: string; const ATrozos: TArray<string>): Boolean;
function TraeAlguna(const ATexto: string; const ATrozos: TArray<string>): Boolean;
function Ordena(const A: TArray<string>): TArray<string>;
function SinRepetir(const A: TArray<string>): TArray<string>; // cada uno una vez, por su orden
function Alguno(const A: TArray<string>; AMira: TMira): Boolean; overload;
function Alguno(const A: TArray<TJson>; AMira: TMiraJson): Boolean; overload;
function Todos(const A: TArray<string>; AMira: TMira): Boolean; overload;
function Todos(const A: TArray<TJson>; AMira: TMiraJson): Boolean; overload;
function LosQue(const A: TArray<string>; AMira: TMira): TArray<string>; overload;
function LosQue(const A: TArray<TJson>; AMira: TMiraJson): TArray<TJson>; overload;
{ De los hints de un build, cuantos son de la maquina y no del proyecto: el compilador da una H2675 por cada carpeta del Library path que no
  existe, a cualquier proyecto (visto en la 13.2, 30-dic-2026). }
function DeLaMaquina(const AHints: TJson): Integer;
{ Lo que lleva cada uno en esa clave, todo seguido: los hits de cada fichero. }
function Dentro(const A: TArray<TJson>; const AClave: string): TArray<TJson>;
{ Lo que le sale a cada uno; y el primero que cumple, o '' si ninguno. }
function Cada(const A: TArray<string>; AHace: TFunc<string, string>): TArray<string>; overload;
function Cada(const A: TArray<TJson>; ADice: TDiceJson): TArray<string>; overload;
function Primero(const A: TArray<string>; AMira: TMira): string; overload;
function Primero(const A: TArray<TJson>; AMira: TMiraJson): TJson; overload;
{ El primero que cumple, que TIENE que estar: si no, la bateria se corta. }
function ElPrimero(const A: TArray<string>; AMira: TMira): string; overload;
function ElPrimero(const A: TArray<TJson>; AMira: TMiraJson): TJson; overload;
{ Una lista de objetos, por una clave suya: el objeto entero, o lo que lleva en AValor. Si dos coinciden, el ultimo. }
function PorClave(const A: TArray<TJson>; const AClave: string; const AValor: string = ''): TJson;
{ Solo esos campos, para el detalle de un check. }
function SoloEsos(const AJson: TJson; const ACampos: TArray<string>): string;
{ A[ADesde:AHasta] de Python: del primero, incluido, al segundo, fuera. }
function Tajada(const A: TArray<string>; ADesde, AHasta: Integer): TArray<string>;
{ Sin los ADelante primeros ni los ADetras ultimos. }
function Recorta(const A: TArray<string>; ADelante, ADetras: Integer): TArray<string>;
function Juntos(const A: TArray<TJson>): string;
{ No la contesto nadie: se agoto el plazo, el servidor murio o la respuesta no traia texto. }
function SinRespuesta(const AResp: string): Boolean;
{ Los ficheros, o las carpetas, de todo el arbol, con su ruta. }
function Debajo(const ACarpeta: string; ACarpetas: Boolean = False): TArray<string>;
{ Si esta maquina lee en la 1252; si no, dice que eso no se mide. Y un check de lo que solo vale ahi. }
function EnLa1252(const AQue: string): Boolean;
procedure Check1252(const ANombre: string; AOk: Boolean; const ADetalle: string = '');
{ Los ficheros del repositorio (los que lleva git) de esas carpetas, copiados con su sitio a ADonde: lo que haya que compilar o tocar se
  hace alli, nunca en el repo. }
procedure CopiaDelRepo(const ADonde: string; const ACarpetas: TArray<string>);
{ Un enlace simbolico a un fichero o a una carpeta (con el modo de desarrollador, sin privilegios). }
function Symlink(const AEnlace, ADestino: string): Boolean;
procedure SoloLectura(const AFichero: string; ASi: Boolean);
procedure Envejece(const AFichero: string; ASegundos: Double); // escrito hace tantos
{ Un fichero a un sitio, o DENTRO de una carpeta que ya esta. }
procedure CopiaFichero(const ADe, ADonde: string);
{ El largo de la mas larga. }
function Largo(const A: TArray<string>): Integer;
{ Lo que sale de cada uno, por su nombre; y una ruta del servidor que es ese sitio del disco, ensenada como srvX:\. }
function DicDe(const A: TArray<string>; AHace: TFunc<string, string>): TJson;
function EsVirtualDe(const ARuta, ADisco: string): Boolean;
{ Otro nombre para el mismo fichero (un enlace duro). }
procedure EnlaceDuro(const ANuevo, AExistente: string);
{ Un numero con punto, como lo escribe un form o un JSON; y si todo son digitos. }
function Flotante(const ATexto: string): Double;
function SonDigitos(const ATexto: string): Boolean;
{ re.sub con una funcion: cada casamiento, por lo que da AHace (los primeros ACuantos; 0, todos). }
function Sustituye(const ATexto, APatron: string; AHace: TFunc<TMatch, string>; ACuantos: Integer = 0): string;
{ Sin los blancos (o los caracteres) de la izquierda cuantos lleva: su sangria. }
function Sangria(const ALinea: string): Integer;
{ ---- hilos: nace parado; con Start corre, y Espera dice si acabo en esos segundos. Lo que reviente en el corta la bateria
  cuando se le espera. }
type
  IHilo = interface
    procedure Start;
    function Vivo: Boolean;
    function Espera(ASegundos: Double = 600): Boolean;
  end;
  THilo = class(TInterfacedObject, IHilo)
  strict private
    FHilo: TThread;
    FAveria: string;
  public
    constructor Create(AHace: TProc);
    destructor Destroy; override;
    procedure Start;
    function Vivo: Boolean;
    function Espera(ASegundos: Double = 600): Boolean;
  end;
  { Los hilos que llegan a Espera siguen todos a la vez, cuando ha llegado el ultimo. }
  IBarrera = interface
    procedure Espera;
  end;
  { Algo que pasa una vez: un hilo lo Pon, y otros lo esperan o lo miran. }
  ISuceso = interface
    procedure Pon;
    function Puesto: Boolean;
    function Espera(ASegundos: Double): Boolean;
  end;
{ Los mismos, sin tener que soltarlos. EnHilos: uno por numero, de 0 a ACuantos - 1. }
function EnHilo(AHace: TProc): IHilo;
function EnHilos(ACuantos: Integer; AHace: TProc<Integer>): TArray<IHilo>;
function Barrera(ACuantos: Integer): IBarrera;
function Suceso: ISuceso;
{ Numeros en binario, en crudo, como los pone struct.pack: '<' o '>' y una letra por numero (B H I Q, y en minuscula). }
function Empaqueta(const AFormato: string; const A: array of const): string;
{ zlib.compress y zlib.crc32, de un texto en crudo. }
function Comprime(const ACrudo: string): string;
function Crc32(const ACrudo: string): Int64;
{ Dos llamadas a la vez al MISMO servidor (el de un Http: por stdio serian dos procesos): la primera en un hilo y, ARetraso
  segundos despues, la segunda. Lo que contesta cada una, lo que tarda, y si la primera seguia cuando volvio la segunda. }
type
  TALaVez = record
    R1, R2: string;
    Tardo1, Tardo2: Double;
    Seguia: Boolean;
  end;
function ALaVez(ACliente: TCliente; const ATool1: string; AArgs1: TJSONObject; const ATool2: string; AArgs2: TJSONObject;
  ARetraso: Double = 0.5; APlazo: Integer = 300): TALaVez;
{ Lo que lleva dentro un zip. }
function NombresDelZip(const AZip: string): TArray<string>;
{ El primero que no sale como dice su CRC (testzip); '' si salen todos. }
function ZipRoto(const AZip: string): string;
// Una plantilla como la rellena Python (str.format): {n} por su valor, y {{ y }} son una llave suelta. ['n', V, ...]
function Rellena(const APlantilla: string; const APares: array of string): string;
// ...y la que lleva {} o {0}: cada uno, por su orden
function Formato(const APlantilla: string; const AValores: array of string): string;
{ El texto en esa codificacion ('utf-8', 'cp1252', 'utf-16-le', 'utf-32-le'), en crudo; y al reves. }
function Codifica(const ATexto, ACod: string): string;
function Descodifica(const ACrudo, ACod: string): string;
{ Quita una carpeta VACIA, o un enlace (nunca lo de detras): lo que hace rmdir. Con algo dentro, es una excepcion. }
procedure QuitaCarpeta(const ARuta: string);
{ Un enlace (simbolico o union), aunque cuelgue. }
function EsEnlace(const ARuta: string): Boolean;
{ Lo que da AHace para cada numero, de ADesde a AHasta, los dos incluidos; y los numeros de los que cumplen. }
function CadaNumero(ADesde, AHasta: Integer; AHace: TFunc<Integer, string>): TArray<string>;
function IndicesDe(const A: TArray<string>; AMira: TMira): TArray<Integer>;
{ Los nombres de sus tools (tools/list). }
function ToolsDe(ACliente: TCliente): TArray<string>;
{ Una cosa de la maquina, de un proceso en uno: se espera el turno un minuto. Con ASiNo no se espera: si la tiene otro, se corta con eso. }
procedure DeUnoEnUno(const AQue: string; AHaz: TProc; const ASiNo: string = '');
{ La huella (sha256) de un fichero. }
function HuellaDe(const AFichero: string): string;
{ Como sale en disco el usuario de Windows de quien corre esto, en minusculas: su nombre, el de su carpeta de perfil y el alias 8.3 de esta (el de un
  %TEMP% corto). Lo dice Windows, no una lista. Y si unos bytes en crudo nombran a alguno (en minusculas), en UTF-8 o en UTF-16. }
function UsuarioDeWindows: TArray<string>;
function NombraAlguno(const ACrudo: string; const ANombres: TArray<string>): Boolean;
function Sha256De(const ACrudo: string): string; // la de unos bytes
{ Unos argumentos montados a trozos, como el entorno de un servidor: ['CLAVE=valor']. Se los queda. }
function EntornoDe(AObj: TJSONObject): TArray<string>; overload;
function EntornoDe(const A: array of const): TArray<string>; overload;
{ Los destinos y proyectos que un servidor de prueba declara para que anuncie delphi_adb, delphi_desktop, delphi_db y
  delphi_api; ninguno existe. Con SuperficieEntera, tambien un vault que se escribe, en ABase: todas sus tools. }
function DestinosDeclarados: TArray<string>;
function SuperficieEntera(const ABase: string): TArray<string>;
{ Los mismos destinos, como los declara un workspace en su settings.ini. }
function DestinosDeclaradosIni: string;
{ Unos argumentos guardados (la columna de una tabla); y los de una llamada: los guardados y lo que se les ponga encima. }
function Dic(const A: array of const): TJson;
function Mas(const A: TJson; const AMas: array of const): TJson; // ese, con eso puesto encima
function Con(const A: TJson; const AMas: array of const): TJSONObject; overload;
function Con(const A, AMas: TJson): TJSONObject; overload;
{ Cuando se escribio un fichero por ultima vez, para saber si es la misma; '' si no esta. }
function SelloDe(const AFichero: string): string;
function EsAscii(const ACrudo: string): Boolean;
{ delphi_build de un proyecto, entero: si sale bien, y sus errores. }
function Construye(ACliente: TCliente; const AProyecto: string; out AErrores: string; const APlataforma: string = 'Win64';
  const AConfig: string = 'Debug'): Boolean;
function ConstruyeBien(ACliente: TCliente; const AProyecto: string; const APlataforma: string = 'Win64';
  const AConfig: string = 'Debug'): Boolean;
{ Las pasadas del ayudante del IDE que lleva escritas el log de un servidor (el que vive en ASuya), cuando deja de escribir. }
function PasadasDelAyudante(const ASuya: string): Integer;
{ Todo lo que lleva dicho en su registro el servidor de esa carpeta (o la de sus logs), por su orden: los bloques cerrados y el vivo. Cada
  2.000 lineas actual.log pasa a llamarse por su sello, y hasta el volcado siguiente no hay otro: leido a mano, a media prueba no estaba
  (lsp_paralelo revento asi el 30-dic-2026), o lo que se buscaba se habia ido ya con el bloque. '' si no hay ninguno. }
function RegistroDelServidor(const ASuya: string): string;
function SinMarca(const ATexto: string): string; // sin el U+FEFF del principio
{ De unas rutas, sus nombres. }
function SoloNombres(const A: TArray<string>): TArray<string>;
{ Dos rutas que son la misma carpeta, preguntado a Windows. }
{ Dos trozos de JSON que valen lo mismo: el orden de los campos da igual, y 2.0 es 2. }
function MismoJson(const A, B: TJson): Boolean;
function MismaCarpeta(const A, B: string): Boolean;
{ Un texto como lo ensena Python (%r): entre comillas y con sus escapes. }
function Repr(const ATexto: string): string;
{ Los que estan en las dos. }
function Comunes(const A, B: TArray<string>): TArray<string>;
{ ---- un programa: lo que escribe (por sus dos salidas) y su codigo. El primero, el programa; ADonde, su carpeta. }
type
  TSalida = record
    Texto: string;
    Codigo: Integer;
  end;
function Ejecuta(const AOrden: TArray<string>; const ADonde: string = ''; const AEntorno: TArray<string> = nil; APlazo: Integer = 120): TSalida;
{ Lo mismo, para lo que TIENE que salir bien: si no, la bateria se corta. }
function Haz(const AOrden: TArray<string>; const ADonde: string = ''): TSalida;
{ Lo mismo, con la linea de orden ya escrita. }
function EjecutaLinea(const AOrden: string; const ADonde: string = ''): TSalida;
{ Sus palabras, sin los blancos ni los saltos que las separan. }
function Palabras(const ATexto: string): TArray<string>;
{ Lo de antes y lo de despues del primer ACorte; si no esta, todo entero. }
function EnDos(const ATexto, ACorte: string): TArray<string>;

{ Unos argumentos que se van montando: se le ponen mas, o se cambia uno. }
procedure Anade(AObj: TJSONObject; const A: array of const);
{ La posicion del primero que cumple; -1 si ninguno. }
function IndiceDe(const A: TArray<string>; AMira: TMira): Integer;
{ Varias cosas en una linea, para el detalle de un check. }
function Dice(const A: array of const): string;

implementation

uses
  Winapi.Windows, System.Hash, System.Zip, System.ZLib, System.NetEncoding, System.IOUtils, System.StrUtils, System.Generics.Collections,
  System.Generics.Defaults, System.SyncObjs, System.Character, Lsp.Texts, System.Math;

procedure Apunta(const ANombre, ATitulo: string; AClase: TClaseDePrueba; AJuzgaFuentes: Boolean);
begin
  Bat.Arnes.Apunta(ANombre, ATitulo,
    procedure
    begin
      var P := AClase.Create(ANombre);
      try
        try
          P.Mide;
        except
          on E: Exception do
          begin
            P.FCortada := not (E is EAbort); // la que dice que aqui no se mide no es una roja
            raise;
          end;
        end;
      finally
        P.Free;
      end;
    end, AJuzgaFuentes);
end;

{ TPrueba }

constructor TPrueba.Create(const ANombre: string);
begin
  inherited Create;
  Base := Carpeta('d_' + ANombre);
  Jaula := Base + '\jail';
  ForceDirectories(Jaula);
  Exe := CopiaExe(ExcludeTrailingPathDelimiter(TPath.Combine(Base, SitioDelExe.TrimLeft(['\']))), Ayudantes); // siempre DENTRO de la suya
  // una orden sin carpeta (un git) corre en lo suyo, nunca donde estuviera quien lanzo la bateria (28-dic-2026)
  SetCurrentDir(Base);
end;

procedure TPrueba.Recoge;
begin
  for var S in FSesiones do
    S.Free;
  FSesiones := nil;
  Srv := nil;
  for var S in FServidores do
    S.Free;
  FServidores := nil;
  SetCurrentDir(TPath.GetTempPath); // Windows no borra la carpeta en la que se esta
  if Base <> '' then
    BorraOAparta(Base, FCortada);
end;

destructor TPrueba.Destroy;
begin
  Recoge;
  for var C in FOtras do
    BorraOAparta(C, FCortada);
  inherited;
end;

function TPrueba.SitioDelExe: string;
begin
  Result := '\srv';
end;

function TPrueba.Ayudantes: TArray<string>;
begin
  Result := nil;
end;

function TPrueba.Arranca(const AEntorno: TArray<string>; APlazo: Integer; const ACarpeta, AExe, ANombre,
  AProtocolo, AErrores: string): TStdio;
begin
  var Suyo: TArray<string> := ['DELPHI_MCP_ROOTS=' + Jaula] + AEntorno;
  var Nombre := IfThen(ANombre = '', ClassName, ANombre);
  if ANombre = SIN_NOMBRE then
    Nombre := '';
  Result := TStdio.Create(IfThen(AExe = '', Exe, AExe), Suyo, Nombre, APlazo, ACarpeta, AProtocolo, AErrores);
  FSesiones := FSesiones + [Result];
  Srv := Result;
end;

function TPrueba.ArrancaHttp(APuerto: Integer; const AEntorno: TArray<string>; const AExe: string;
  ADelIni: Boolean; const ASalida, ACarpeta: string): TServidorHttp;
begin
  Result := TServidorHttp.Create(IfThen(AExe = '', Exe, AExe), APuerto, AEntorno, ADelIni, ASalida, ACarpeta);
  FServidores := FServidores + [Result];
end;

procedure TPrueba.Para(var AServidor: TServidorHttp);
begin
  for var I := High(FServidores) downto 0 do
    if FServidores[I] = AServidor then
      Delete(FServidores, I, 1);
  FreeAndNil(AServidor);
end;

function TPrueba.Cliente(APuerto: Integer; const AToken: string; APlazo: Integer; const ANombre: string): THttp;
begin
  Result := THttp.Create(APuerto, AToken, IfThen(ANombre = '', ClassName, ANombre), APlazo);
  Toma(Result, nil);
end;

procedure TPrueba.Toma(ASesion, AEnVezDe: TCliente);
begin
  TMonitor.Enter(Self);
  try
    FSesiones := FSesiones + [ASesion];
    if Srv = AEnVezDe then
      Srv := ASesion;
  finally
    TMonitor.Exit(Self);
  end;
end;

function TPrueba.OtraSesion(ACliente: TCliente; const ANombre: string): THttp;
begin
  Result := (ACliente as THttp).ComoOtro(ANombre);
  Toma(Result, ACliente);
end;

function TPrueba.OtraCarpeta(const ANombre: string): string;
begin
  if SameText('d_' + ANombre, ExtractFileName(Base)) then
    raise EBateria.Create('esa ya es la carpeta de la bateria: ' + ANombre);
  Result := Carpeta('d_' + ANombre);
  // de 'una\dentro' se recoge al acabar la de fuera, con todo
  FOtras := FOtras + [Result.Substring(0, Length(Result) - Length(ANombre)) + ANombre.Split(['\'])[0]];
end;

function TPrueba.PaclientFalso: string;
begin
  Result := OtraCarpeta(ExtractFileName(Base).Substring(2) + '-fuera') + '\paclient.exe';
  TFile.Copy(ParamStr(0), Result, True);
end;

procedure TPrueba.Cierra(var ACliente: TCliente);
begin
  var Esa := ACliente;
  for var I := High(FSesiones) downto 0 do
    if FSesiones[I] = Esa then
      Delete(FSesiones, I, 1);
  FreeAndNil(ACliente);
  // si era tambien la de la bateria (la abrio el ultimo Arranca), vuelve a serlo la de antes
  if Srv = Esa then
    Srv := if FSesiones <> nil then FSesiones[High(FSesiones)] else nil;
end;

function TPrueba.Llama(const ATool: string; const AArgs: array of const; APlazo: Integer): string;
begin
  Result := Srv.Call(ATool, AArgs, APlazo);
end;

function TPrueba.Llama(const ATool: string; AArgs: TJSONObject; APlazo: Integer): string;
begin
  Result := Srv.Call(ATool, AArgs, APlazo);
end;

function TPrueba.Mensaje(const ATool: string; AArgs: TJSONObject; APlazo: Integer): TJson;
begin
  Result := TJson.De(Srv.Entera('tools/call', Obj(['name', ATool, 'arguments', AArgs]), APlazo));
end;

function EsAbsoluta(const ARuta: string): Boolean;
begin
  Result := ARuta.StartsWith('\\') or TRegEx.IsMatch(ARuta, '^[A-Za-z]:[\\/]');
end;

function TextoDe(const AMensaje: TJson): string;
begin
  Result := '';
  for var Parte in AMensaje['result']['content'].Lista do
    if Parte['text'].Hay then
      Exit(Parte['text'].Txt);
end;

{ ---- ficheros ---- }

function Existe(const ARuta: string): Boolean;
begin
  Result := TFile.Exists(ParaWindows(ARuta)) or TDirectory.Exists(ParaWindows(ARuta));
end;

function EstaElNombre(const ARuta: string): Boolean;
begin
  Result := GetFileAttributes(PChar(ParaWindows(ARuta))) <> INVALID_FILE_ATTRIBUTES;
end;

procedure Renombra(const ADe, AA: string);
begin
  Exige(RenameFile(ADe, AA), Format('no se deja renombrar %s: %s', [ADe, SysErrorMessage(GetLastError)]));
end;

procedure CreaCarpeta(const ARuta: string);
begin
  if (ARuta = '') or ARuta.EndsWith(':') or EstaElNombre(ARuta) then
    Exit;
  if ARuta.EndsWith('\') then // 'una\' es 'una'
  begin
    CreaCarpeta(ExcludeTrailingPathDelimiter(ARuta));
    Exit;
  end;
  CreaCarpeta(ExtractFileDir(ARuta));
  if not CreateDirectory(PChar(ParaWindows(ARuta)), nil) then
    RaiseLastOSError;
end;

function TalCual(const AFichero: string): string;
begin
  Result := '';
  if TFile.Exists(AFichero) then
    Result := DeUtf8(Crudo(AFichero));
  if Result.StartsWith(#$FEFF) then
    Result := Result.Substring(1);
end;

function Nombres(const ACarpeta: string): TArray<string>;
begin
  Result := nil;
  if TDirectory.Exists(ACarpeta) then
    for var F in TDirectory.GetFileSystemEntries(ACarpeta) do
      Result := Result + [ExtractFileName(F)];
  Result := Ordena(Result);
end;

function BinarioDelNodo(const ANombre: string): string;
begin
  Result := ExtractFilePath(ExeBajoPrueba) + 'node\' + ANombre;
end;

function Cogido(const AFichero: string; ALectura: Boolean): TStream;
begin
  Result := TFileStream.Create(ParaWindows(AFichero), fmOpenRead or (if ALectura then fmShareDenyWrite else fmShareExclusive));
end;

function NodoJunto(const ADonde: string; const ANodos: TArray<string>): string;
begin
  CreaCarpeta(ADonde + '\node');
  for var N in (if ANodos = nil then LANZADORES else ANodos) do
    TFile.Copy(BinarioDelNodo(N), ADonde + '\node\' + N, True);
  Result := ADonde + '\node\McpRunJob.exe';
end;

function Azar(ACuantos: Integer): string;
begin
  Randomize;
  SetLength(Result, ACuantos);
  for var I := 1 to ACuantos do
    Result[I] := Char(Random(256));
end;

{ Un caracter por byte: ISO 8859-1. }
function DeBytes(const A: TBytes): string;
begin
  SetLength(Result, Length(A));
  for var I := 0 to High(A) do
    Result[I + 1] := Char(A[I]);
end;

function ABytes(const ACrudo: string): TBytes;
begin
  SetLength(Result, Length(ACrudo));
  for var I := 1 to Length(ACrudo) do
  begin
    if Ord(ACrudo[I]) > 255 then
      raise EBateria.CreateFmt('no es crudo: lleva el caracter %d', [Ord(ACrudo[I])]);
    Result[I - 1] := Ord(ACrudo[I]);
  end;
end;

function Crudo(const AFichero: string): string;
begin
  // tambien lo que otro esta escribiendo: el log de un servidor en marcha
  var S := TFileStream.Create(ParaWindows(AFichero), fmOpenRead or fmShareDenyNone);
  try
    var B: TBytes;
    SetLength(B, S.Size);
    S.ReadBuffer(B, Length(B));
    Result := DeBytes(B);
  finally
    S.Free;
  end;
end;

procedure Agrega(const AFichero, ACrudo: string);
begin
  EscribeCrudo(AFichero, (if TFile.Exists(AFichero) then Crudo(AFichero) else '') + ACrudo);
end;

function BytesDe(const AFichero: string): string;
begin
  Result := '';
  if TFile.Exists(AFichero) then
    Result := Crudo(AFichero);
end;

procedure EscribeCrudo(const AFichero, ACrudo: string);
begin
  Escribe(AFichero, ABytes(ACrudo));
end;

function DeUtf8(const ACrudo: string): string;
begin
  Result := TEncoding.UTF8.GetString(ABytes(ACrudo));
end;

function AUtf8(const ATexto: string): string;
begin
  Result := DeBytes(TEncoding.UTF8.GetBytes(ATexto));
end;

function DeAnsi(const ACrudo: string): string;
begin
  Result := Ansi.GetString(ABytes(ACrudo));
end;

function AAnsi(const ATexto: string): string;
begin
  Result := DeBytes(Ansi.GetBytes(ATexto));
end;

function ALf(const ATexto: string): string;
begin
  Result := ATexto.Replace(#13#10, #10);
end;

function Texto(const AFichero: string): string;
begin
  Result := ALf(DeAnsi(Crudo(AFichero)));
end;

function TextoUtf8(const AFichero: string): string;
begin
  Result := ALf(DeUtf8(Crudo(AFichero)));
  if Result.StartsWith(#$FEFF) then
    Result := Result.Substring(1);
end;

function Crlf(const ATexto: string): string;
begin
  Result := string.Join(#13#10, ALf(ATexto).Split([#10]));
end;

procedure EscribeDos(const AFichero, ATexto: string);
begin
  Escribe(AFichero, Crlf(ATexto), Ansi);
end;

{ ---- la papelera ---- }

function PAPELERA: string;
begin
  Result := TrashFolderName;
end;

function TEMPORALES: string;
begin
  Result := TempFolderName;
end;

function Copias(const ACarpeta, ANombre, ACajon: string; ABajo: Boolean): TArray<string>;
begin
  Result := nil;
  if not TDirectory.Exists(ACarpeta) then
    Exit;
  var Suyo := '.+';
  if ANombre <> '' then
    Suyo := TRegEx.Escape(ANombre);
  var Cajon := '[^\\]+';
  if ACajon <> '' then
    Cajon := TRegEx.Escape(ACajon);
  var Donde := '^' + TRegEx.Escape(ACarpeta) + '\\';
  if ABajo then
    Donde := '\\';
  var Copia := TRegEx.Create(Donde + TRegEx.Escape(PAPELERA) + '\\[^\\]+\\' + Cajon + '\\' + Suyo + '-\d{9}$', [roIgnoreCase]);
  for var F in TDirectory.GetFiles(ACarpeta, '*', TSearchOption.soAllDirectories) +
    TDirectory.GetDirectories(ACarpeta, '*', TSearchOption.soAllDirectories) do
    if Copia.IsMatch(F) then
      Result := Result + [F];
  Result := Ordena(Result);
end;

{ ---- lo que dice una respuesta ---- }

function NoEs(const AResp, AConstante: string): Boolean;
begin
  Result := not MatchStr(Resultado(AResp), ['NO_ANSWER', 'INTERNAL']) and not Es(AResp, AConstante);
end;

function DiceQueVaCon(const AResp, AModos: string): Boolean;
begin
  Result := AResp.Contains(TrozoDeFormato(SF_PARAMETRO_VA_CON_FMT, 1, [AModos])) or
    AResp.Contains(TrozoDeFormato(SF_LO_ENVIADO_VA_CON_FMT, 1, [AModos]));
end;

function Compilo(const AResp: string): Boolean;
begin
  Result := TJson.De(AResp)['success'].Si;
end;

function Dejados(const AResp: string): TArray<string>;
begin
  Result := nil;
  var T := AResp;
  if T.TrimLeft.StartsWith('{') then
    T := TJson.De(T)['error'].Txt;
  var Cabeza := TrozoDeFormato(SN_FOTO_DEJADOS_FMT, 0);
  var I := T.IndexOf(Cabeza);
  if I < 0 then
    Exit;
  for var L in T.Substring(I + Length(Cabeza)).Replace(#13, '').Split([#10]) do
    if not L.StartsWith('  ') then
      Break
    else if L.Contains(': ') then // dos blancos, la ruta, ': ' y el motivo
      Result := Result + [L.Substring(2, L.IndexOf(': ') - 2)];
end;

function DejadoNombra(const AResp, AFichero: string): Boolean;

  // la carpeta larga, porque el fichero puede no estar ya
  function Clave(const ARuta: string): string;
  begin
    Result := (Larga(ExtractFileDir(ARuta)) + '\' + ExtractFileName(ARuta)).ToLower;
  end;

begin
  Result := False;
  for var R in Dejados(AResp) do
    Result := Result or (Clave(RutaReal(R)) = Clave(AFichero));
end;

function ArbolLimpio(const AResp: string): Boolean;
begin
  var L := Lineas(AResp);
  Result := (L <> nil) and (L[0].Trim = 'exit=0');
  for var I := 1 to High(L) do
    Result := Result and ((L[I].Trim = '') or L[I].StartsWith('## '));
end;

function LlegoAGit(const AResp: string): Boolean;
begin
  Result := AResp.StartsWith('exit=') or Abre(AResp, SR_GIT_EXIT_FMT) or Abre(AResp, SR_GIT_NO_ES_REPO_FMT);
end;

function LaNota(const AResp, AConstante: string): string;
begin
  var Donde := AResp.IndexOf('[' + Etiqueta(AConstante) + ']');
  Result := (if Donde < 0 then '' else AResp.Substring(Donde));
end;

function SinLaNota(const AResp, AConstante: string): string;
begin
  Result := AResp.Substring(0, Length(AResp) - Length(LaNota(AResp, AConstante)));
end;

function VersionDelExe(const AFichero: string): string;
var
  Nada, Largo: DWORD;
  Fija: PVSFixedFileInfo;
begin
  Result := '';
  var B: TBytes;
  SetLength(B, GetFileVersionInfoSize(PChar(AFichero), Nada));
  if (B <> nil) and GetFileVersionInfo(PChar(AFichero), 0, Length(B), B) and VerQueryValue(B, '\', Pointer(Fija), Largo) then
    Result := Format('%d.%d.%d.%d', [HiWord(Fija.dwFileVersionMS), LoWord(Fija.dwFileVersionMS), HiWord(Fija.dwFileVersionLS),
      LoWord(Fija.dwFileVersionLS)]);
end;

function TablaLista(const AResp: string): Boolean;
begin
  // la ha dado: trae la clase por la que se pregunta. Un "no falla" a secas lo cumple tambien un servidor que no ha hecho nada
  Result := not Es(AResp, SR_DESIGNER_GENERANDOSE_FMT) and not Fallo(AResp) and AResp.Contains('"class"');
end;

function Ids(const ATexto: string): TArray<string>;
begin
  Result := nil;
  for var S in Todas(ATexto, MSG_TAG_REGEX) do
    Result := Result + [EnDos(S, '|')[0]]; // el id; lo que sigue es su resultado
end;

{ ---- rutas ---- }

function Virtual(const ARuta: string): string;
begin
  Result := ARuta;
  if (Length(ARuta) > 1) and (ARuta[2] = ':') then
    Result := 'srv' + ARuta.Substring(0, 1).ToLower + ARuta.Substring(1);
end;

function Larga(const ARuta: string): string;
var
  Sale: array[0..32767] of Char;
begin
  Result := ARuta;
  if GetLongPathName(PChar(ARuta), Sale, Length(Sale)) > 0 then
    Result := Sale;
end;

function Corta(const ARuta: string): string;
var
  Sale: array[0..32767] of Char;
begin
  Result := '';
  if GetShortPathName(PChar(ARuta), Sale, Length(Sale)) > 0 then
    Result := Sale;
end;

{ Los de un arbol que casan la mascara, sin cruzar enlaces: un enlace a una carpeta sale como carpeta, y lo de detras no. }
function DelArbol(const ACarpeta, AMasca: string; ACarpetas, AHondo: Boolean): TArray<string>;
begin
  Result := nil;
  if not TDirectory.Exists(ACarpeta) then
    Exit;
  if ACarpetas then
    Result := TDirectory.GetDirectories(ACarpeta, AMasca)
  else
    Result := TDirectory.GetFiles(ACarpeta, AMasca);
  if AHondo then
    for var D in TDirectory.GetDirectories(ACarpeta) do
      if not EsEnlace(D) then
        Result := Result + DelArbol(D, AMasca, ACarpetas, True);
end;

function Ficheros(const ACarpeta, AMasca: string; AHondo: Boolean): TArray<string>;
begin
  if ExtractFileName(ACarpeta).IndexOfAny(['*', '?']) < 0 then
    Exit(Ordena(DelArbol(ACarpeta, AMasca, False, AHondo)));
  Result := nil;
  if TDirectory.Exists(ExtractFileDir(ACarpeta)) then
    for var Una in TDirectory.GetDirectories(ExtractFileDir(ACarpeta), ExtractFileName(ACarpeta)) do
      Result := Result + DelArbol(Una, AMasca, False, AHondo);
  Result := Ordena(Result);
end;

function Entradas(const ACarpeta, AMasca: string): TArray<string>;
begin
  Result := Ordena(DelArbol(ACarpeta, AMasca, False, True) + DelArbol(ACarpeta, AMasca, True, True));
end;

{ ---- argumentos ---- }

function Obj(const A: array of const): TJSONObject;
begin
  Result := Argumentos(A);
end;

function Lista(const A: array of const): TJSONArray;
begin
  Result := TJSONArray.Create;
  for var V in A do
    Result.AddElement(ValorJson(V));
end;

function ListaJson(const A: TArray<TJson>): TJSONArray;
begin
  Result := TJSONArray.Create;
  for var J in A do
    Result.AddElement(J.Copia);
end;

function ListaJson(const A: TArray<string>): TJSONArray;
begin
  Result := TJSONArray.Create;
  for var S in A do
    Result.AddElement(TJSONObject.ParseJSONValue(S, False, True));
end;

function ListaDe(const A: TArray<string>): TJSONArray;
begin
  Result := TJSONArray.Create;
  for var S in A do
    Result.Add(S);
end;

function Nulo: TJSONNull;
begin
  Result := TJSONNull.Create;
end;

function EnJson(AValor: TJSONValue): string;
begin
  Result := AValor.ToJSON;
  AValor.Free;
end;

function Une(const A, B: array of const): TJSONObject;
begin
  Result := Argumentos(A);
  var Encima := Argumentos(B);
  try
    while Encima.Count > 0 do
    begin
      var P := Encima.RemovePair(Encima.Pairs[0].JsonString.Value);
      Result.RemovePair(P.JsonString.Value).Free;
      Result.AddPair(P);
    end;
  finally
    Encima.Free;
  end;
end;

function EsperaInfoQue(ACliente: TCliente; const AArgs: TJson; AQuiere: TMira; ATope: Integer): string;
begin
  var Fin := Segundos + ATope;
  repeat
    Result := ACliente.Call('delphi_designer', Con(AArgs, []), 120);
    if AQuiere(Result) or not Es(Result, SR_DESIGNER_GENERANDOSE_FMT) then
      Exit;
    Sleep(2000);
  until Segundos > Fin;
end;

function EsperaTabla(ACliente: TCliente; const AMarco: string): string;
begin
  var Clase := 'TButton';
  if AMarco = 'fmx' then
    Clase := 'TLabel';
  Result := EsperaInfo(ACliente, ['command', 'info', 'classname', Clase, 'framework', AMarco], '"class"');
end;

function FugaDeLetra(const ATexto: string; const ALetras: TArray<string>; AConSeparador: Boolean): TArray<string>;
begin
  Result := Todas(TRegEx.Replace(ATexto.ToLower, 'srv[a-z]:', ''), '(?:(?<![a-z0-9])|(?<=\\[nrt"]))[' +
    string.Join('', Cada(ALetras, function(L: string): string
    begin
      Result := Copy(L.Trim, 1, 1); // 'C:' es la C
    end)).ToLower + ']' + IfThen(AConSeparador, '(?::(?:\\|/|%5c|%2f)|%3a)', '(?::|%3a)'));
end;

function EscapaXml(const ATexto: string): string;
begin
  Result := ATexto.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;');
end;

function EsVirtual(const ARuta: string): Boolean;
begin
  Result := (ARuta <> '') and (RutaReal(ARuta) <> ARuta) and (Virtual(RutaReal(ARuta)) = ARuta);
end;

function FugaDeLetra(const ATexto: string): TArray<string>;
begin
  Result := Todas(ATexto.ToLower, '(?:(?<![a-z0-9])|(?<=\\[nrt"]))[a-z](?::(?:\\|/|%5c|%2f)|%3a)');
end;

function DeBase64(const ATexto: string): string;
begin
  Result := DeBytes(TNetEncoding.Base64String.DecodeStringToBytes(ATexto));
end;

function EnBase64(const ACrudo: string): string;
begin
  Result := TNetEncoding.Base64String.EncodeBytesToString(ABytes(ACrudo));
end;

function AUtf16(const ATexto: string): string;
begin
  Result := DeBytes(TEncoding.Unicode.GetBytes(ATexto));
end;

function DeUtf16(const ACrudo: string): string;
begin
  Result := TEncoding.Unicode.GetString(ABytes(ACrudo));
end;

procedure SoloEnLa1252;
begin
  if GetACP <> 1252 then
    NoMide('sus fixtures y lo que espera son de la pagina 1252, y esta maquina lee en la ' + GetACP.ToString);
end;

function SdkPorDefecto(ACliente: TCliente; const APlataforma: string): string;
begin
  Result := '';
  // el servidor siempre lo trae, aunque sea sin ninguno: si falta, no ha contestado, y "aqui no hay SDK" seria una excusa suya
  for var D in TJson.De(ACliente.Call('delphi_paserver', ['command', 'profiles'])).Debe('ideSdkDefaults').Textos do
    if SameText(D.Split(['='])[0].Trim, APlataforma) then
      Exit(TRegEx.Replace(D.Substring(D.IndexOf('=') + 1).Trim, '\.sdk$', '', [roIgnoreCase]));
end;

function Segundos: Double;
begin
  Result := GetTickCount64 / 1000;
end;

function MedioCaracter(const ATexto: string): Boolean;
begin
  var I := 1;
  while I <= Length(ATexto) do
  begin
    var Alto := (ATexto[I] >= #$D800) and (ATexto[I] <= #$DBFF);
    var Bajo := (ATexto[I] >= #$DC00) and (ATexto[I] <= #$DFFF);
    if Bajo or Alto and ((I = Length(ATexto)) or (ATexto[I + 1] < #$DC00) or (ATexto[I + 1] > #$DFFF)) then
      Exit(True);
    Inc(I, 1 + Ord(Alto));
  end;
  Result := False;
end;

function PrimerGrupo(const ATexto, AFormato: string): string;
begin
  var M := TRegEx.Match(ATexto, AFormato);
  Result := (if M.Success then M.Groups[1].Value else '');
end;

function Imagenes(const AMensaje: TJson): TArray<string>;
begin
  Result := nil;
  for var C in AMensaje['result']['content'].Lista do
    if (C['type'].Txt = 'image') and C['mimeType'].Txt.StartsWith('image/') then
      Result := Result + [DeBase64(C['data'].Txt)];
end;

function Todas(const ATexto, AFormato: string): TArray<string>;
begin
  Result := nil;
  for var M in TRegEx.Matches(ATexto, AFormato) do
  begin
    var Trozos: TArray<string> := nil;
    for var I := 1 to M.Groups.Count - 1 do
      Trozos := Trozos + [M.Groups[I].Value];
    Result := Result + [(if Trozos = nil then M.Value else string.Join('|', Trozos))];
  end;
end;

{ ---- textos ---- }

function Lineas(const ATexto: string): TArray<string>;
begin
  Result := ALf(ATexto).Split([#10]);
  if (Result <> nil) and (Result[High(Result)] = '') then
    SetLength(Result, High(Result)); // el salto del final no abre otra linea
end;

function UnoUOtro(const A, B: string): string;
begin
  Result := (if A <> '' then A else B);
end;

function Cola(const ATexto: string; ACuantos: Integer): string;
begin
  Result := RightStr(ATexto, ACuantos);
end;

function Veces(const ATrozo, ATexto: string): Integer;
begin
  Result := 0;
  var P := PosEx(ATrozo, ATexto);
  while P > 0 do
  begin
    Inc(Result);
    P := PosEx(ATrozo, ATexto, P + Length(ATrozo));
  end;
end;

function TraeTodas(const ATexto: string; const ATrozos: TArray<string>): Boolean;
begin
  Result := Todos(ATrozos,
    function(const S: string): Boolean
    begin
      Result := ATexto.Contains(S);
    end);
end;

function TraeAlguna(const ATexto: string; const ATrozos: TArray<string>): Boolean;
begin
  Result := Alguno(ATrozos,
    function(const S: string): Boolean
    begin
      Result := ATexto.Contains(S);
    end);
end;

function SinRepetir(const A: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var X in A do
    if IndexStr(X, Result) < 0 then
      Result := Result + [X];
end;

function Ordena(const A: TArray<string>): TArray<string>;
begin
  Result := Copy(A);
  TArray.Sort<string>(Result, TComparer<string>.Construct(CompareStr));
end;

function LosQue(const A: TArray<string>; AMira: TMira): TArray<string>;
begin
  Result := nil;
  for var S in A do
    if AMira(S) then
      Result := Result + [S];
end;

function DeLaMaquina(const AHints: TJson): Integer;
begin
  Result := Length(LosQue(AHints.Textos, function(const X: string): Boolean
    begin
      Result := X.Contains('H2675');
    end));
end;

function Alguno(const A: TArray<string>; AMira: TMira): Boolean;
begin
  Result := LosQue(A, AMira) <> nil;
end;

function Todos(const A: TArray<string>; AMira: TMira): Boolean;
begin
  Result := Length(LosQue(A, AMira)) = Length(A);
end;

function Cada(const A: TArray<string>; AHace: TFunc<string, string>): TArray<string>;
begin
  Result := nil;
  for var S in A do
    Result := Result + [AHace(S)];
end;

function Primero(const A: TArray<string>; AMira: TMira): string;
begin
  for var S in A do
    if AMira(S) then
      Exit(S);
  Result := '';
end;

function Dentro(const A: TArray<TJson>; const AClave: string): TArray<TJson>;
begin
  Result := nil;
  for var J in A do
    Result := Result + J[AClave].Lista;
end;

function LosQue(const A: TArray<TJson>; AMira: TMiraJson): TArray<TJson>;
begin
  Result := nil;
  for var J in A do
    if AMira(J) then
      Result := Result + [J];
end;

function Alguno(const A: TArray<TJson>; AMira: TMiraJson): Boolean;
begin
  Result := LosQue(A, AMira) <> nil;
end;

function Todos(const A: TArray<TJson>; AMira: TMiraJson): Boolean;
begin
  Result := Length(LosQue(A, AMira)) = Length(A);
end;

function Cada(const A: TArray<TJson>; ADice: TDiceJson): TArray<string>;
begin
  Result := nil;
  for var J in A do
    Result := Result + [ADice(J)];
end;

function Primero(const A: TArray<TJson>; AMira: TMiraJson): TJson;
begin
  Result := TJson.De('{}');
  for var J in A do
    if AMira(J) then
      Exit(J);
end;

function ElPrimero(const A: TArray<string>; AMira: TMira): string;
begin
  Exige(Alguno(A, AMira), 'ninguno es el que se busca: ' + Junta(A));
  Result := Primero(A, AMira);
end;

function ElPrimero(const A: TArray<TJson>; AMira: TMiraJson): TJson;
begin
  Exige(Alguno(A, AMira), Format('ninguno de los %d es el que se busca', [Length(A)]));
  Result := Primero(A, AMira);
end;

function PorClave(const A: TArray<TJson>; const AClave, AValor: string): TJson;
begin
  var Todo := TJSONObject.Create;
  try
    for var J in A do
    begin
      var V := J;
      if AValor <> '' then
        V := J[AValor];
      Todo.RemovePair(J[AClave].Txt).Free;
      Todo.AddPair(J[AClave].Txt, V.Copia);
    end;
    Result := TJson.De(Todo.ToJSON);
  finally
    Todo.Free;
  end;
end;

function SoloEsos(const AJson: TJson; const ACampos: TArray<string>): string;
begin
  var Todo := TJSONObject.Create;
  try
    for var C in ACampos do
      Todo.AddPair(C, AJson[C].Copia);
    Result := Todo.ToJSON;
  finally
    Todo.Free;
  end;
end;

function Recorta(const A: TArray<string>; ADelante, ADetras: Integer): TArray<string>;
begin
  Result := Copy(A, ADelante, Length(A) - ADelante - ADetras);
end;

function Tajada(const A: TArray<string>; ADesde, AHasta: Integer): TArray<string>;
begin
  Result := Copy(A, ADesde, AHasta - ADesde);
end;

function Juntos(const A: TArray<TJson>): string;
begin
  Result := Junta(Cada(A, function(const J: TJson): string
    begin
      Result := J.Txt;
    end));
end;

function SinRespuesta(const AResp: string): Boolean;
begin
  Result := Resultado(AResp) = 'NO_ANSWER';
end;

function Debajo(const ACarpeta: string; ACarpetas: Boolean): TArray<string>;
begin
  Result := Ordena(DelArbol(ACarpeta, '*', ACarpetas, True));
end;

function EnLa1252(const AQue: string): Boolean;
begin
  Result := GetACP = 1252;
  if not Result then
    Writeln(Format('SKIP %s: es de la pagina 1252, y esta maquina lee en la %d', [AQue, GetACP]));
end;

procedure Check1252(const ANombre: string; AOk: Boolean; const ADetalle: string);
begin
  if EnLa1252(ANombre) then
    Check(ANombre, AOk, ADetalle);
end;

procedure CopiaDelRepo(const ADonde: string; const ACarpetas: TArray<string>);
begin
  for var F in Lineas(Haz(['git', '-C', Repo, '-c', 'core.quotepath=false', 'ls-files', '--'] + ACarpetas).Texto) do
    if F <> '' then
    begin
      var Suyo := ADonde + '\' + F.Replace('/', '\');
      CreaCarpeta(ExtractFileDir(Suyo));
      TFile.Copy(Repo + '\' + F.Replace('/', '\'), Suyo);
    end;
end;

function Symlink(const AEnlace, ADestino: string): Boolean;
const
  SIN_PRIVILEGIOS = 2; // SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE
begin
  Result := CreateSymbolicLink(PChar(AEnlace), PChar(ADestino), SIN_PRIVILEGIOS or DWORD(Ord(TDirectory.Exists(ADestino))));
end;

function Tablas(ACliente: TCliente): TArray<string>;
begin
  Result := [EsperaTabla(ACliente, 'vcl'), EsperaTabla(ACliente, 'fmx')];
end;

procedure Ilegible(const ACarpeta: string; ASi: Boolean);
begin
  var Yo := GetEnvironmentVariable('USERNAME');
  if ASi then
    Haz(['icacls', ACarpeta, '/deny', Yo + ':(RD)'])
  else if TDirectory.Exists(ACarpeta) then
    Ejecuta(['icacls', ACarpeta, '/remove:d', Yo]);
end;

function LetrasLibres(ACuantas: Integer): TArray<string>;
var
  Clave: HKEY;
begin
  Result := nil;
  var Mapa := GetLogicalDrives;
  for var Letra := 'Z' downto 'C' do
    if (Length(Result) < ACuantas) and (Mapa and (1 shl (Ord(Letra) - Ord('A'))) = 0) then
      if RegOpenKeyEx(HKEY_CURRENT_USER, PChar('Network\' + Letra), 0, KEY_READ, Clave) = ERROR_SUCCESS then
        RegCloseKey(Clave)
      else
        Result := Result + [Letra];
end;

var
  CasaDelOtroDisco: string; // la de por defecto, si se ha pedido: la quita la finalization, si queda vacia

function EnOtraUnidad(const ANombre: string): string;
begin
  var La := ExtractFileDrive(Larga(TPath.GetTempPath)).ToUpper;
  var Casa := CarpetaDada(VARIABLE_DE_DISCO);
  if Casa = '' then
  begin
    var Otra := Primero(UnidadesFijas, function(const U: string): Boolean
      begin
        Result := U <> La;
      end);
    if Otra = '' then
      Exit('');
    Casa := Otra + '\' + ExtractFileName(RaizDeLasBaterias);
    CasaDelOtroDisco := Casa;
  end;
  var Letra := ExtractFileDrive(Casa).ToUpper;
  Exige((Letra <> La) and (GetDriveType(PChar(Letra + '\')) = DRIVE_FIXED),
    VARIABLE_DE_DISCO + ' no esta en otro disco fijo que el del temporal: ' + Casa);
  Result := Format('%s\%s-%d', [Casa, ANombre, GetCurrentProcessId]);
end;

function UnidadesFijas: TArray<string>;
begin
  Result := nil;
  for var Letra := 'A' to 'Z' do
    if GetDriveType(PChar(Letra + ':\')) = DRIVE_FIXED then
      Result := Result + [Letra + ':'];
end;

procedure DeUnoEnUno(const AQue: string; AHaz: TProc; const ASiNo: string);
begin
  var Cerrojo := CreateMutex(nil, False, PChar('Local\BateriasDelphi-' + AQue));
  Exige(Cerrojo <> 0, 'el cerrojo de ' + AQue);
  try
    var Va := WaitForSingleObject(Cerrojo, if ASiNo = '' then 60000 else 0);
    Exige((Va = WAIT_OBJECT_0) or (Va = WAIT_ABANDONED), if ASiNo = '' then 'el cerrojo de ' + AQue + ' no se suelta' else ASiNo);
    try
      AHaz;
    finally
      ReleaseMutex(Cerrojo);
    end;
  finally
    CloseHandle(Cerrojo);
  end;
end;

function MontaUnidad(const ACarpeta: string): string;
begin
  var Dada := '';
  DeUnoEnUno('unidades',
    procedure
    begin
      var Libres := LetrasLibres(24);
      Exige(Libres <> nil, 'ninguna letra libre para ' + ACarpeta);
      Dada := Libres[High(Libres)] + ':';
      var S := Ejecuta(['subst', Dada, ACarpeta]);
      Exige((S.Codigo = 0) and TDirectory.Exists(Dada + '\'), 'subst ' + Dada + ' ' + ACarpeta + ': ' + S.Texto);
    end);
  Result := Dada;
end;

procedure DesmontaUnidad(const AUnidad: string);
begin
  DeUnoEnUno('unidades',
    procedure
    begin
      Ejecuta(['subst', AUnidad, '/d']);
    end);
end;

procedure Envejece(const AFichero: string; ASegundos: Double);
begin
  TFile.SetLastWriteTime(ParaWindows(AFichero), Now - ASegundos / 86400);
end;

procedure SoloLectura(const AFichero: string; ASi: Boolean);
begin
  if ASi then
    SetFileAttributes(PChar(AFichero), FILE_ATTRIBUTE_READONLY)
  else
    SetFileAttributes(PChar(AFichero), FILE_ATTRIBUTE_NORMAL);
end;

procedure CopiaFichero(const ADe, ADonde: string);
begin
  if TDirectory.Exists(ADonde) then
    TFile.Copy(ADe, TPath.Combine(ADonde, ExtractFileName(ADe)), True)
  else
    TFile.Copy(ADe, ADonde, True);
end;

function Largo(const A: TArray<string>): Integer;
begin
  Result := 0;
  for var S in A do
    Result := Max(Result, Length(S));
end;

function DicDe(const A: TArray<string>; AHace: TFunc<string, string>): TJson;
begin
  var O := TJSONObject.Create;
  try
    for var S in A do
      Anade(O, [S, AHace(S)]);
    Result := TJson.De(O.ToJSON);
  finally
    O.Free;
  end;
end;

function EsVirtualDe(const ARuta, ADisco: string): Boolean;
begin
  Result := EsVirtual(ARuta) and SameText(Larga(RutaReal(ARuta)), Larga(ADisco));
end;

procedure EnlaceDuro(const ANuevo, AExistente: string);
begin
  if not CreateHardLink(PChar(ANuevo), PChar(AExistente), nil) then
    RaiseLastOSError;
end;

function Flotante(const ATexto: string): Double;
begin
  Result := StrToFloat(ATexto.Trim, TFormatSettings.Invariant);
end;

function SonDigitos(const ATexto: string): Boolean;
begin
  Result := TRegEx.IsMatch(ATexto, '\A[0-9]+\z');
end;

function Sustituye(const ATexto, APatron: string; AHace: TFunc<TMatch, string>; ACuantos: Integer): string;
begin
  Result := '';
  var Por := 1;
  var N := 0;
  for var M in TRegEx.Matches(ATexto, APatron) do
  begin
    if (ACuantos > 0) and (N = ACuantos) then
      Break;
    Inc(N);
    Result := Result + Copy(ATexto, Por, M.Index - Por) + AHace(M);
    Por := M.Index + M.Length;
  end;
  Result := Result + Copy(ATexto, Por, MaxInt);
end;

function Sangria(const ALinea: string): Integer;
begin
  Result := Length(ALinea) - Length(ALinea.TrimLeft);
end;

constructor THilo.Create(AHace: TProc);
begin
  inherited Create;
  FHilo := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        AHace;
      except
        on E: Exception do
          FAveria := E.ClassName + ': ' + E.Message;
      end;
    end);
  FHilo.FreeOnTerminate := False;
end;

destructor THilo.Destroy;
begin
  FHilo.Free;
  inherited;
end;

procedure THilo.Start;
begin
  FHilo.Start;
end;

function THilo.Vivo: Boolean;
begin
  Result := WaitForSingleObject(FHilo.Handle, 0) = WAIT_TIMEOUT;
end;

function THilo.Espera(ASegundos: Double): Boolean;
begin
  Result := WaitForSingleObject(FHilo.Handle, Round(ASegundos * 1000)) = WAIT_OBJECT_0;
  if Result and (FAveria <> '') then
    raise EBateria.Create('un hilo de la bateria: ' + FAveria);
end;

function EnHilo(AHace: TProc): IHilo;
begin
  Result := THilo.Create(AHace);
end;

function EnHilos(ACuantos: Integer; AHace: TProc<Integer>): TArray<IHilo>;

  function Uno(ANumero: Integer): IHilo;
  begin
    Result := EnHilo(
      procedure
      begin
        AHace(ANumero);
      end);
  end;

begin
  Result := nil;
  for var I := 0 to ACuantos - 1 do
    Result := Result + [Uno(I)];
end;

type
  TBarrera = class(TInterfacedObject, IBarrera)
  strict private
    FFaltan: TCountdownEvent;
  public
    constructor Create(ACuantos: Integer);
    destructor Destroy; override;
    procedure Espera;
  end;

  TSuceso = class(TInterfacedObject, ISuceso)
  strict private
    FEvento: TEvent;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Pon;
    function Puesto: Boolean;
    function Espera(ASegundos: Double): Boolean;
  end;

constructor TBarrera.Create(ACuantos: Integer);
begin
  inherited Create;
  FFaltan := TCountdownEvent.Create(ACuantos);
end;

destructor TBarrera.Destroy;
begin
  FFaltan.Free;
  inherited;
end;

procedure TBarrera.Espera;
begin
  FFaltan.Signal;
  Exige(FFaltan.WaitFor(600000) = wrSignaled, 'un hilo de la bateria no llega a la barrera');
end;

constructor TSuceso.Create;
begin
  inherited Create;
  FEvento := TEvent.Create(nil, True, False, '');
end;

destructor TSuceso.Destroy;
begin
  FEvento.Free;
  inherited;
end;

procedure TSuceso.Pon;
begin
  FEvento.SetEvent;
end;

function TSuceso.Puesto: Boolean;
begin
  Result := Espera(0);
end;

function TSuceso.Espera(ASegundos: Double): Boolean;
begin
  Result := FEvento.WaitFor(Round(ASegundos * 1000)) = wrSignaled;
end;

function Barrera(ACuantos: Integer): IBarrera;
begin
  Result := TBarrera.Create(ACuantos);
end;

function Suceso: ISuceso;
begin
  Result := TSuceso.Create;
end;

function Comprime(const ACrudo: string): string;
begin
  var Sale: TBytes;
  ZCompress(ABytes(ACrudo), Sale);
  Result := DeBytes(Sale);
end;

function Crc32(const ACrudo: string): Int64;
begin
  var B := ABytes(ACrudo);
  Result := (if B = nil then 0 else System.ZLib.crc32(0, @B[0], Length(B)));
end;

function Empaqueta(const AFormato: string; const A: array of const): string;
begin
  Result := '';
  Exige(CharInSet(AFormato[1], ['<', '>']) and (Length(AFormato) - 1 = Length(A)), 'Empaqueta ' + AFormato);
  for var K := 0 to High(A) do
  begin
    var V: Int64 := (if A[K].VType = vtInt64 then A[K].VInt64^ else A[K].VInteger);
    Exige(A[K].VType in [vtInteger, vtInt64], 'Empaqueta solo sabe de enteros');
    var Bytes := 1 shl (Pos(UpCase(AFormato[K + 2]), 'BHIQ') - 1);
    var Uno := '';
    for var I := 0 to Bytes - 1 do
    begin
      var B := Char((V shr (8 * I)) and $FF);
      Uno := (if AFormato[1] = '<' then Uno + B else B + Uno);
    end;
    Result := Result + Uno;
  end;
end;

function ALaVez(ACliente: TCliente; const ATool1: string; AArgs1: TJSONObject; const ATool2: string; AArgs2: TJSONObject;
  ARetraso: Double; APlazo: Integer): TALaVez;
begin
  var R1 := '';
  var Tardo1: Double := 0;
  var H := THilo.Create(
    procedure
    begin
      var T0 := Segundos;
      R1 := ACliente.Call(ATool1, AArgs1, APlazo);
      Tardo1 := Segundos - T0;
    end);
  try
    H.Start;
    Sleep(Round(ARetraso * 1000));
    var T1 := Segundos;
    Result.R2 := ACliente.Call(ATool2, AArgs2, APlazo);
    Result.Tardo2 := Segundos - T1;
    Result.Seguia := H.Vivo;
    Exige(H.Espera(600), 'la primera de las dos llamadas no acaba');
    Result.R1 := R1;
    Result.Tardo1 := Tardo1;
  finally
    H.Free;
  end;
end;

function ZipRoto(const AZip: string): string;
var
  B: TBytes;
begin
  Result := '';
  var Z := TZipFile.Create;
  try
    Z.Open(AZip, zmRead);
    for var I := 0 to Z.FileCount - 1 do
    begin
      Z.Read(I, B);
      if Crc32(DeBytes(B)) <> Z.FileInfos[I].CRC32 then
        Exit(Z.FileNames[I]);
    end;
  finally
    Z.Free;
  end;
end;

function NombresDelZip(const AZip: string): TArray<string>;
begin
  var Z := TZipFile.Create;
  try
    Z.Open(AZip, zmRead);
    Result := Z.FileNames;
  finally
    Z.Free;
  end;
end;

function Formato(const APlantilla: string; const AValores: array of string): string;
begin
  Result := '';
  var I := 1;
  var Orden := 0;
  while I <= Length(APlantilla) do
  begin
    var Dos := Copy(APlantilla, I, 2);
    if (Dos = '{{') or (Dos = '}}') then
    begin
      Result := Result + Dos[1];
      Inc(I, 2);
    end
    else if APlantilla[I] = '{' then
    begin
      var Fin := Pos('}', APlantilla, I);
      var Cual := Copy(APlantilla, I + 1, Fin - I - 1);
      if Cual = '' then
      begin
        Cual := Orden.ToString;
        Inc(Orden);
      end;
      Result := Result + AValores[StrToInt(Cual)];
      I := Fin + 1;
    end
    else
    begin
      Result := Result + APlantilla[I];
      Inc(I);
    end;
  end;
end;

function Rellena(const APlantilla: string; const APares: array of string): string;
begin
  Result := '';
  var I := 1;
  while I <= Length(APlantilla) do
  begin
    var Dos := Copy(APlantilla, I, 2);
    if (Dos = '{{') or (Dos = '}}') then
    begin
      Result := Result + Dos[1];
      Inc(I, 2);
      Continue;
    end;
    if APlantilla[I] = '{' then
    begin
      var Fin := Pos('}', APlantilla, I);
      Exige(Fin > 0, 'una llave sin cerrar en la plantilla: ' + Copy(APlantilla, I, 40));
      var Clave := Copy(APlantilla, I + 1, Fin - I - 1);
      var Hay := False;
      for var K := 0 to Length(APares) div 2 - 1 do
        if APares[2 * K] = Clave then
        begin
          Result := Result + APares[2 * K + 1];
          Hay := True;
        end;
      Exige(Hay, 'la plantilla pide {' + Clave + '} y nadie se lo da');
      I := Fin + 1;
      Continue;
    end;
    Result := Result + APlantilla[I];
    Inc(I);
  end;
end;

function Codifica(const ATexto, ACod: string): string;
begin
  if ACod = 'utf-8' then
    Exit(AUtf8(ATexto));
  if ACod = 'utf-8-sig' then
    Exit(#$EF#$BB#$BF + AUtf8(ATexto));
  if ACod = 'cp1252' then
    Exit(AAnsi(ATexto));
  if ACod = 'utf-16-le' then
    Exit(AUtf16(ATexto));
  Exige(MatchStr(ACod, ['utf-16-be', 'utf-32-le', 'utf-32-be']), 'no se escribir en ' + ACod);
  Result := '';
  if ACod = 'utf-16-be' then
  begin
    for var C in ATexto do
      Result := Result + Char(Ord(C) shr 8) + Char(Ord(C) and $FF);
    Exit;
  end;
  var I := 1;
  while I <= Length(ATexto) do
  begin
    var U: Cardinal := Char.ConvertToUtf32(ATexto, I - 1);
    Inc(I, 1 + Ord(U > $FFFF)); // la pareja, un solo caracter
    if ACod = 'utf-32-le' then
      Result := Result + Char(U and $FF) + Char(U shr 8 and $FF) + Char(U shr 16) + #0
    else
      Result := Result + #0 + Char(U shr 16) + Char(U shr 8 and $FF) + Char(U and $FF);
  end;
end;

function Descodifica(const ACrudo, ACod: string): string;
begin
  if ACod = 'utf-8' then
    Exit(DeUtf8(ACrudo));
  if ACod = 'utf-8-sig' then
    Exit(SinMarca(DeUtf8(ACrudo)));
  if ACod = 'cp1252' then
    Exit(DeAnsi(ACrudo));
  if ACod = 'utf-16-le' then
    Exit(DeUtf16(ACrudo));
  Result := '';
  if ACod = 'utf-16-be' then
  begin
    for var I := 0 to Length(ACrudo) div 2 - 1 do
      Result := Result + Char(Ord(ACrudo[2 * I + 1]) shl 8 or Ord(ACrudo[2 * I + 2]));
    Exit;
  end;
  Exige(ACod = 'utf-32-le', 'no se leer en ' + ACod);
  for var I := 0 to Length(ACrudo) div 4 - 1 do
    Result := Result + Char(Ord(ACrudo[4 * I + 1]) or Ord(ACrudo[4 * I + 2]) shl 8);
end;

procedure QuitaCarpeta(const ARuta: string);
begin
  if not RemoveDir(ParaWindows(ARuta)) then
    RaiseLastOSError;
end;

function EsEnlace(const ARuta: string): Boolean;
begin
  var Atr := GetFileAttributes(PChar(ParaWindows(ARuta)));
  Result := (Atr <> INVALID_FILE_ATTRIBUTES) and (Atr and FILE_ATTRIBUTE_REPARSE_POINT <> 0);
end;

function CadaNumero(ADesde, AHasta: Integer; AHace: TFunc<Integer, string>): TArray<string>;
begin
  Result := nil;
  for var I := ADesde to AHasta do
    Result := Result + [AHace(I)];
end;

function IndicesDe(const A: TArray<string>; AMira: TMira): TArray<Integer>;
begin
  Result := nil;
  for var I := 0 to High(A) do
    if AMira(A[I]) then
      Result := Result + [I];
end;

function ToolsDe(ACliente: TCliente): TArray<string>;
begin
  Result := nil;
  for var T in TJson.De(ACliente.Entera('tools/list'))['result']['tools'].Lista do
    Result := Result + [T['name'].Txt];
end;

function Sha256De(const ACrudo: string): string;
begin
  var S := TMemoryStream.Create;
  try
    var B := TEncoding.GetEncoding(28591).GetBytes(ACrudo);
    S.WriteBuffer(B, Length(B));
    S.Position := 0;
    Result := THashSHA2.GetHashString(S).ToLower;
  finally
    S.Free;
  end;
end;

function HuellaDe(const AFichero: string): string;
begin
  Result := THashSHA2.GetHashStringFromFile(ParaWindows(AFichero)).ToLower;
end;

function UsuarioDeWindows: TArray<string>;
begin
  var Perfil := GetEnvironmentVariable('USERPROFILE');
  Result := nil;
  for var N in [GetEnvironmentVariable('USERNAME'), ExtractFileName(Perfil), ExtractFileName(Corta(Perfil))] do
    if N <> '' then
      Pon(Result, N.ToLower);
end;

function NombraAlguno(const ACrudo: string; const ANombres: TArray<string>): Boolean;
begin
  var Dentro := ACrudo.ToLower;
  Result := Alguno(ANombres, function(const N: string): Boolean
    begin
      Result := Dentro.Contains(AUtf8(N)) or Dentro.Contains(AUtf16(N));
    end);
end;

function EntornoDe(AObj: TJSONObject): TArray<string>;
begin
  Result := nil;
  for var Par in AObj do
    Result := Result + [Par.JsonString.Value + '=' + Par.JsonValue.Value]; // y sigue vivo: un segundo servidor lo pide otra vez
end;

function EntornoDe(const A: array of const): TArray<string>;
begin
  var O := Argumentos(A);
  Result := EntornoDe(O);
  O.Free;
end;

function DestinosDeclarados: TArray<string>;
begin
  Result := ['DELPHI_MCP_ADB_DEVICES=baterias-sin-dispositivo', 'DELPHI_MCP_DESKTOP_VIEW_HOSTS=baterias-sin-host',
    'DELPHI_MCP_DB_PROJECTS=baterias-sin-proyecto', 'DELPHI_MCP_API_PROJECTS=baterias-sin-proyecto'];
end;

function DestinosDeclaradosIni: string;
begin
  Result := 'AdbAllowedDevices=baterias-sin-dispositivo'#10'DesktopViewHosts=baterias-sin-host'#10 +
    'DbAllowedProjects=baterias-sin-proyecto'#10'ApiAllowedProjects=baterias-sin-proyecto'#10;
end;

function SuperficieEntera(const ABase: string): TArray<string>;
begin
  var Vault := ABase + '\vault-entera';
  CreaCarpeta(Vault);
  EscribeCrudo(Vault + '\MEMORY.md', '# Indice'#10);
  Result := ['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'] + DestinosDeclarados;
end;

function Mas(const A: TJson; const AMas: array of const): TJson;
begin
  Result := TJson.De(EnJson(Con(A, AMas)));
end;

function Dic(const A: array of const): TJson;
begin
  var O := Argumentos(A);
  try
    Result := TJson.De(O.ToJSON);
  finally
    O.Free;
  end;
end;

function Con(const A: TJson; const AMas: array of const): TJSONObject;
begin
  Result := A.Copia as TJSONObject;
  var Mas := Argumentos(AMas);
  try
    for var Par in Mas do
    begin
      Result.RemovePair(Par.JsonString.Value).Free;
      Result.AddPair(Par.JsonString.Value, Par.JsonValue.Clone as TJSONValue);
    end;
  finally
    Mas.Free;
  end;
end;

function Con(const A, AMas: TJson): TJSONObject;
begin
  Result := A.Copia as TJSONObject;
  for var Clave in AMas.Textos do
  begin
    Result.RemovePair(Clave).Free;
    Result.AddPair(Clave, AMas[Clave].Copia);
  end;
end;

function SelloDe(const AFichero: string): string;
var
  D: TWin32FileAttributeData;
begin
  Result := '';
  if GetFileAttributesEx(PChar(ParaWindows(AFichero)), GetFileExInfoStandard, @D) then
    Result := IntToStr(Int64(D.ftLastWriteTime));
end;

function EsAscii(const ACrudo: string): Boolean;
begin
  Result := True;
  for var C in ACrudo do
    if Ord(C) > 127 then
      Exit(False);
end;

function Construye(ACliente: TCliente; const AProyecto: string; out AErrores: string; const APlataforma,
  AConfig: string): Boolean;
begin
  var R := ACliente.Call('delphi_build', ['project', AProyecto, 'platform', APlataforma, 'config', AConfig, 'target', 'Build'],
    600);
  var J := TJson.De(R);
  Result := J['success'].Si;
  AErrores := Copy(IfThen(J.Hay, J['errors'].Txt, R), 1, 300);
end;

function ConstruyeBien(ACliente: TCliente; const AProyecto, APlataforma, AConfig: string): Boolean;
begin
  var Errores: string;
  Result := Construye(ACliente, AProyecto, Errores, APlataforma, AConfig);
end;

function RegistroDelServidor(const ASuya: string): string;

  { Sin la extension: '<sello>' va antes que '<sello>-2', y 'actual' detras de todos. }
  function Hay: TArray<string>;
  begin
    Result := nil;
    for var F in Ficheros(ASuya, '*.log', True) do
      Result := Result + [ChangeFileExt(F, '')];
    Result := Ordena(Result);
  end;

begin
  // si gira entre que se listan y se leen, otra vez: el vivo ya no esta, o es otro y el bloque nuevo no se leyo
  for var I := 1 to 20 do
  begin
    var Suyos := Hay;
    Result := '';
    try
      for var F in Suyos do
        Result := Result + TextoUtf8(F + '.log');
      if Iguales(Hay, Suyos) then
        Exit;
    except
      on EFOpenError do
        Sleep(50);
    end;
  end;
  raise EBateria.Create('el registro del servidor no se deja leer entero: ' + ASuya);
end;

function PasadasDelAyudante(const ASuya: string): Integer;
var
  Patron: string;

  function Cuenta: Integer;
  begin
    Result := TRegEx.Matches(RegistroDelServidor(ASuya), Patron).Count;
  end;

begin
  Patron := PatronDeFormato(SL_RENDER_TIEMPOS_FMT);
  Result := Cuenta;
  var Quietas := 0;
  for var I := 1 to 40 do
  begin
    Sleep(250);
    var Ahora := Cuenta;
    Quietas := (if Ahora = Result then Quietas + 1 else 0);
    Result := Ahora;
    if Quietas >= 4 then
      Break;
  end;
end;

function SinMarca(const ATexto: string): string;
begin
  Result := ATexto;
  if Result.StartsWith(#$FEFF) then
    Result := Result.Substring(1);
end;

function SoloNombres(const A: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var F in A do
    Result := Result + [ExtractFileName(F)];
end;

function MismoJson(const A, B: TJson): Boolean;
begin
  if A.EsLista or B.EsLista then
  begin
    Result := A.EsLista and B.EsLista and (Length(A.Lista) = Length(B.Lista));
    if Result then
      for var I := 0 to High(A.Lista) do
        if not MismoJson(A.Lista[I], B.Lista[I]) then
          Exit(False);
  end
  else if A.EsObjeto or B.EsObjeto then
  begin
    Result := A.EsObjeto and B.EsObjeto and Mismos(A.Textos, B.Textos);
    if Result then
      for var I := 0 to High(A.Textos) do
        if not MismoJson(A.Valores[I], B.Valores[TArray.IndexOf<string>(B.Textos, A.Textos[I])]) then
          Exit(False);
  end
  else if A.EsTexto or B.EsTexto then
    Result := A.EsTexto and B.EsTexto and (A.Txt = B.Txt)
  else
    Result := (A.Hay = B.Hay) and (SameText(A.Txt, B.Txt) or (StrToFloatDef(A.Txt, 0, TFormatSettings.Invariant) =
      StrToFloatDef(B.Txt, 1, TFormatSettings.Invariant)));
end;

function MismaCarpeta(const A, B: string): Boolean;

  function Quien(const ARuta: string; out AInfo: TByHandleFileInformation): Boolean;
  begin
    var H := CreateFile(PChar(ARuta), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
      FILE_FLAG_BACKUP_SEMANTICS, 0);
    Result := (H <> INVALID_HANDLE_VALUE) and GetFileInformationByHandle(H, AInfo);
    if H <> INVALID_HANDLE_VALUE then
      CloseHandle(H);
  end;

var
  IA, IB: TByHandleFileInformation;
begin
  Exige(Quien(A, IA) and Quien(B, IB), 'no se puede mirar ' + A + ' o ' + B);
  Result := (IA.dwVolumeSerialNumber = IB.dwVolumeSerialNumber) and (IA.nFileIndexHigh = IB.nFileIndexHigh) and
    (IA.nFileIndexLow = IB.nFileIndexLow);
end;

function Repr(const ATexto: string): string;
begin
  Result := '';
  for var C in ATexto do
    case C of
      '\': Result := Result + '\\';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #0 .. #8, #11, #12, #14 .. #31, #127 .. #160: Result := Result + '\x' + IntToHex(Ord(C), 2).ToLower;
    else
      Result := Result + C;
    end;
  if ATexto.Contains('''') and not ATexto.Contains('"') then
    Result := '"' + Result + '"'
  else
    Result := '''' + Result.Replace('''', '\''') + '''';
end;

function Comunes(const A, B: TArray<string>): TArray<string>;
begin
  Result := Menos(A, Menos(A, B));
end;

{ Un argumento como lo lee un programa de Windows: con comillas si lleva blancos, y las suyas escapadas. }
function EntreComillas(A: string): string;
begin
  if (A <> '') and not TRegEx.IsMatch(A, '[\s"]') then
    Exit(A);
  // las barras solo cuentan si van delante de una comilla
  Result := '"' + TRegEx.Replace(TRegEx.Replace(A, '(\\*)"', '$1$1\"'), '(\\+)$', '$1$1') + '"';
end;

function Ejecuta(const AOrden: TArray<string>; const ADonde: string; const AEntorno: TArray<string>; APlazo: Integer): TSalida;
var
  Codigo: DWORD;
begin
  Result.Texto := Corre(string.Join(' ', Cada(AOrden, EntreComillas)), ADonde, AEntorno, Codigo, APlazo).Replace(#13#10, #10);
  Result.Codigo := Integer(Codigo);
end;

function Haz(const AOrden: TArray<string>; const ADonde: string): TSalida;
begin
  Result := Ejecuta(AOrden, ADonde);
  Exige(Result.Codigo = 0, string.Join(' ', AOrden) + ': ' + Result.Texto);
end;

function EjecutaLinea(const AOrden, ADonde: string): TSalida;
var
  Codigo: DWORD;
begin
  Result.Texto := Corre(AOrden, ADonde, [], Codigo, 120).Replace(#13#10, #10);
  Result.Codigo := Integer(Codigo);
end;

function Palabras(const ATexto: string): TArray<string>;
begin
  Result := ATexto.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty);
end;

function EnDos(const ATexto, ACorte: string): TArray<string>;
begin
  var I := ATexto.IndexOf(ACorte);
  if I < 0 then
    Exit(TArray<string>.Create(ATexto));
  Result := [ATexto.Substring(0, I), ATexto.Substring(I + ACorte.Length)];
end;

procedure Anade(AObj: TJSONObject; const A: array of const);
begin
  TMonitor.Enter(AObj); // dos hilos de una bateria apuntan en el mismo
  try
    for var I := 0 to Length(A) div 2 - 1 do
    begin
      var Clave := ClaveDe(A[2 * I]);
      AObj.RemovePair(Clave).Free;
      AObj.AddPair(Clave, ValorJson(A[2 * I + 1]));
    end;
  finally
    TMonitor.Exit(AObj);
  end;
end;

function IndiceDe(const A: TArray<string>; AMira: TMira): Integer;
begin
  for var I := 0 to High(A) do
    if AMira(A[I]) then
      Exit(I);
  Result := -1;
end;

function Dice(const A: array of const): string;
begin
  Result := '';
  for var V in A do
  begin
    var S: string;
    case V.VType of
      vtInteger: S := V.VInteger.ToString;
      vtInt64: S := V.VInt64^.ToString;
      vtBoolean: S := BoolToStr(V.VBoolean, True);
      vtExtended: S := FormatFloat('0.0', V.VExtended^);
      vtCurrency: S := FormatFloat('0.0', V.VCurrency^); // lo que sale de un literal con decimales
      vtUnicodeString: S := string(V.VUnicodeString);
      vtWideChar: S := V.VWideChar;
    else
      S := '?';
    end;
    if Result <> '' then
      Result := Result + ' | ';
    Result := Result + S;
  end;
end;

initialization

finalization
  // vacia o nada: RemoveDir no quita una carpeta con algo dentro
  if CasaDelOtroDisco <> '' then
    RemoveDir(PChar(CasaDelOtroDisco));

end.
