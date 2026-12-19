unit Lsp.DesignerMetaGen;

{ LAS TABLAS DEL DISENADOR, sacadas del FUENTE de cada Delphi instalado.

  Lo que dicen: las clases persistentes (las que pueden ir en un .dfm/.fmx),
  sus propiedades PUBLICADAS con su clase de tipo, los miembros de los
  enumerados y de los conjuntos, y de quien hereda cada clase. Es lo que
  leen delphi_designer info/prop/lint y el lint que va detras de cada
  edicion de un form (Lsp.DesignerMeta), en el formato de hechos de siempre:
    C TButton                     la clase
    H TButton TCustomButton       su padre
    P TButton Caption o TCaption  una propiedad publicada: clase y tipo (un
                                  enumerado o un conjunto, con su unidad:
                                  'e Vcl.Controls:TAlign', IdDeTipo)
    D TComponent Left             lo que guarda POR CODIGO (DefineProperties);
                                  'D TClase *': nombres que no se pueden leer
    X TDuplo UnoA:TDuplo,UnoB:TDuplo  varias la declaran con otras publicadas
                                  y ninguna gana el nombre: no se juzga
    N THttpServer OverbyteIcsHttpSrv:THttpServer  el nombre que escribe un
                                  form es de esta, no de la primera C
    E Vcl.Controls:TAlign alNone,alTop,...   los miembros de un enumerado
    S Vcl.Controls:TAnchors akLeft,akTop,... los de un conjunto

  De donde: hasta la 1.11 eran dos unidades Pascal GENERADAS a mano con la
  RTTI de UNA build de RAD Studio y compiladas dentro del exe; con otro
  Delphi "no esta en la tabla" dejaba de querer decir "no existe" (DSGN-049).
  David, 3-oct-2026: "no podemos depender de un pas hardcodeado a una
  version concreta". Ahora cada Delphi tiene la suya, leida de SU fuente:
  el Library Search Path y el Browsing Path de su IDE (Win32 y Win64),
  carpeta a carpeta sin bajar, como el compilador - asi entran tambien los
  componentes de terceros instalados desde su fuente (medido el 3-oct en
  este PC: QuickReport, ICS, ZipMaster, TeeChart... estan en el
  Search Path, no en el Browsing). Sin compilar ni ejecutar nada (David).

  Como: cada unidad pasa por EL preprocesador (Lsp.Preproceso, con los
  simbolos derivados de la version del compilador) y por el lector de
  declaraciones (Lsp.PascalDecl); los nombres se resuelven con el alcance
  de cada unidad (sus uses, del ultimo al primero, y System), los tipos
  anidados en su clase y sus ancestros. Lo PUBLICADO lo dice la seccion
  del fuente; el LSP no lo da (medido en crudo el 3-oct-2026).

  Medido el 3-oct-2026 con el prototipo contra las tablas de la RTTI: VCL
  99,93 % de las propiedades identicas, FMX 98,8 %. Lo que no se puede
  sacar del fuente es la clase REAL de una propiedad objeto (TLabel.
  TextSettings declara TTextSettings y guarda un TLabelTextSettings, que
  elige el codigo): por eso la herencia (H) - el lint busca en los
  descendientes del tipo declarado antes de decir que algo no existe.

  Cuando: al arrancar el servidor, la de SU Delphi (un servidor es un
  Delphi, 5-oct-2026), en el hilo del generador (CalientaTablasDelDisenador); y si se
  instala o se toca algo en esas carpetas (cambia la huella del fuente), al
  primer uso, en ese mismo hilo - quien pregunta nunca genera, y mientras
  vale la de antes. En la cache del servidor (ServerCacheDir), con la huella
  en el nombre; la vieja se borra pasada una hora. }

interface

uses
  Lsp.Discovery;

type
  TMarcoDisenador = (mdVcl, mdFmx);
  TMarcosDisenador = set of TMarcoDisenador;

  TTablasDeFuente = record
    Hechos: array [TMarcoDisenador] of TArray<string>;
    Unidades: Integer; // las que se leyeron
    Ms: Integer;       // lo que tardo
    // las clases que dos unidades declaran con otras publicadas (X)
    Ambiguas: array [TMarcoDisenador] of TArray<string>;
  end;

  TEstadoTabla = (etLista, etSinFuente, etGenerandose, etFallo);

const
  { Sube cuando cambian las reglas del generador: una tabla de otra
    generacion no se reutiliza aunque el fuente sea el mismo.
    14 (1.20.2): lo que registra cada unidad al ejecutar (hecho R): check-binding
    no avisa de un componente sin campo cuya clase se registra.
    15 (1.23): lo guardado por codigo y lo registrado se buscan en el texto
    ACTIVO, con sus includes: un DefineProperties o un Register de un .inc no
    se veia (V17).
    16 (1.23): un limite de subrango con signo es un numero, y uno que es una
    constante con nombre lo dice su valor (THelpContext = -MaxInt..MaxInt, el
    HelpContext de todos los controles; TWidth = ColumnHeaderWidth..MaxInt):
    sin base, set escribia HelpContext = abc (lint lo veia por el lector del
    IDE; V17).
    17 (1.23): los cuerpos de lo guardado por codigo, por EL lector, y la
    cabecera de un DefineProperty no es una llamada: la de TReader daba un
    '*' a quien nombra TReader en su DefineProperties (THeaderStrings; V17).
    18 (1.23.1): la unidad que registra la presentacion estilada de una clase
    y que la de la clase no arrastra (hecho U): insert la anade al uses y
    check-binding avisa si falta (FMX.Grid.Style de un TStringGrid; V69).
    19 (1.29): la firma de cada tipo de evento (hecho F, FirmaNormalizada): set
    enlaza un manejador y check-binding lo juzga por ella (C7).
    20 (1.29): un tipo de evento es por su identidad con la unidad, como un
    enumerado: la tabla FMX lee tambien editores VCL, y su TKeyEvent y el de
    FMX.Types eran uno con dos firmas, que no se juzgaba (C7, medido). }
  GENERACION_TABLAS = 20; // 13: un subrango Low(T)..High(T) toma la base de T (TModalResult; 1.19.1, Hermes 15-oct); 3: constantes del cuerpo, '?', ayudantes (revision de la 1.12.0); 4: los tipos de un DefineProperties, T y mayuscula (1.12.1); 5: EL identificador de Lsp.Pascal, con letras de cualquier alfabeto; Declared() de los tipos del compilador; la plataforma del IDE; una etiqueta @@END de un asm no cierra la rutina; 6: las comas de las restricciones de un generico no son parametros (su aridad), los class helpers aparte (revision de la 1.13.0); 7: el SetName de cada clase (T), si el Text sigue al nombre (delphi_designer insert, 1.17.0); 8: la base de cada tipo 'o' (B) y las constantes con nombre de los tipos enteros (I): set juzga un valor por lo que acepta TReader (delphi_designer set, 1.17.0); 9: la base single aparte de float (se escribe redondeada a Single, FlotanteDeForm; 1.17.0)
  // (10: las listas ABIERTAS de constantes - I *a,b: la de TAlphaColor, con
  // sus nombres - y el ControlStyle de los constructores - K: csAcceptsControls,
  // el padre de un insert; csSetCaption, si el texto sigue al nombre en la
  // VCL -; revision de la 1.17.0. 11: la lista abierta tambien con locales,
  // como el IdentToAlphaColor real: la 10 la saltaba y dejaba '*' sin nombres,
  // medido en la tabla de la bateria. 12: el hecho T solo con el Text o el
  // Caption PROPIOS - el FEditLabel.Caption := Value de TCustomLabeledEdit es
  // el de su etiqueta, y su Text lo vacia -; y las FORMAS de una lista
  // abierta, leidas de su IdentTo - ';hex=x;ins=2a' en I: xFF00FF00 y clRed
  // cargan en un TAlphaColor, Rojo no -; segunda revision de la 1.17.0)
  // lo que se recuerda un fallo del generador antes de intentarlo otra vez
  MINUTOS_REINTENTO_TABLA = 10;
  // los nombres de las BASES de la tabla (la familia con que se juzga y se escribe
  // un valor: TInfoTipo.Base). Los compone el generador (InfoBase, Clasifica) y los
  // leen el juez de un valor (Lsp.DesignerMeta) y el escritor (Lsp.DesignerEdit):
  // eran literales en las tres unidades (B19 de la 1.29)
  BASE_STRING = 'string';
  BASE_CHAR = 'char';
  BASE_INTEGER = 'integer';
  BASE_INT64 = 'int64';
  BASE_SINGLE = 'single';
  BASE_FLOAT = 'float';
  BASE_VARIANT = 'variant';
  // La unidad que dcc pone sola en toda unidad y no deja nombrar en un uses: la ultima del orden
  // de busqueda del generador, y la que nunca se pide en un uses (Lsp.DesignerMeta,
  // UnidadesQuePoneElIde). Estaba en las dos unidades, aqui como la clave 'system' (L2 del
  // revisor del paisaje de la 1.35)
  UNIDAD_IMPLICITA = 'System';

// 'vcl' / 'fmx': el trozo del nombre de una tabla
function NombreDeMarco(AMarco: TMarcoDisenador): string;

{ EL nombrador de la identidad de un enumerado o un conjunto en los hechos
  P/E/S, con su unidad ('Vcl.Buttons:TButtonLayout'; sin unidad, los del
  compilador: 'Boolean'): dos unidades declaran tipos con el mismo nombre y
  otros miembros (el TIBProtocol de FireDAC y el de IBX, el TButtonLayout de
  Vcl.Buttons y el de un componente de terceros), y por el nombre solo
  ganaba el primero - el lint daba por malos valores buenos (revision de la
  1.12.0). Y su lector: el nombre que se ensena. }
function IdDeTipo(const AUnidad, ANombre: string): string;
function NombreDeIdDeTipo(const AId: string): string;
// Sus otros dos lectores: si es una identidad con unidad, y su unidad ('' sin
// ella). El ':' se leia a mano en cuatro sitios (revision de la 1.12.0)
function EsIdDeTipo(const AId: string): Boolean;
function UnidadDeIdDeTipo(const AId: string): string;

{ Un tipo que pone el compilador, por su nombre (Integer, string, Boolean,
  Double...): su clase para el juez ('o', 'e'), su identidad en la tabla (la
  que le da el generador: el nombre, sin unidad), su base ('integer',
  'string'...) y sus miembros (Boolean: False, True). False si no lo es -
  NativeInt y NativeUInt tambien: su tamano es de la plataforma y la tabla no
  la guarda. Para una propiedad que publica una clase del USUARIO (set,
  1.19.2): su tipo escrito se juzga con lo mismo que juzgo los de la tabla. }
function TipoIntrinseco(const ANombre: string; out AKind: Char; out AId, ABase: string;
  out AMiembros: TArray<string>): Boolean;

{ Lo que una clase guarda en el form POR CODIGO, sin publicarlo: los
  nombres de Filer.DefineProperty / DefineBinaryProperty de cada
  'procedure TClase.DefineProperties' de ATexto (con las cadenas: TextoActivo
  con AConCadenas), como 'TClase Nombre' - un literal, una suma de literales
  y constantes de su cuerpo o una lista constante con indice
  (NombresDelArgumento) -; 'TClase *' si alguno se construye de otra forma
  y no se puede leer. TComponent guarda asi Left y Top, TControl
  los Explicit*, TCustomForm TextHeight y PixelsPerInch, TField Lookup,
  QuickReport FontSize: sin ellos el lint daba por inexistente lo que el IDE
  escribe (230 avisos falsos en los Samples; revision de la 1.12.0). Y los
  nombres que van FUERA de un DefineProperties: en un metodo de un ayudante
  ('~Ayudante Nombre', o '~Ayudante *' si no se lee: FMX lee asi los nombres
  viejos Font.Size, WordWrap, TextAlign, en TTextSettingsInfo.TTextPropLoader),
  que son de las clases que lo nombran (ResuelveAyudantes); en una rutina
  suelta, '* Nombre': los guarda alguna clase del marco, no se sabe cual. }
function PropiedadesDefinidasPorCodigo(const ATexto: string): TArray<string>;

{ Los nombres de clase que ATexto registra en la paleta del IDE
  (RegisterComponents('Pagina', [TA, TB]) y RegisterNoIcon([TC])), tal como
  van escritos: quien se queda el nombre de una linea 'object X: TFoo'
  cuando dos unidades tienen un TFoo (el THttpServer de ICS, registrado, y
  el THTTPServer de HTTPIntr, un modulo). }
function RegistradosEnPaleta(const ATexto: string): TArray<string>;

{ Los nombres de clase que ATexto registra AL EJECUTAR - RegisterClass(TA),
  RegisterClasses([TA, TB]) y RegisterFmxClasses([...]) de su initialization
  (sin initialization, nada: un RegisterClass de un Register de diseno no
  corre en el programa; revisor de la 1.20.2) -: lo que TReader encuentra con GetClass
  para crear un componente sin campo publicado (System.Classes,
  FindComponentClass). Lo de RegisterComponents no: eso es la paleta del IDE y
  un programa no lo ejecuta. Hecho R de la tabla; el juez de verdad es la
  clase cargada en el ayudante (lote 5 del censo de jueces). }
function RegistradasAlEjecutar(const ATexto: string): TArray<string>;

{ Las clases cuya presentacion ESTILADA registra ATexto al ejecutar -
  TPresentationProxyFactory.Current.Register(TStringGrid, TControlType.Styled,
  ...) de su initialization -: la que carga un control FMX con su estilo. Su
  DefinePresentationName es el nombre de SU clase (el registro no se hereda:
  FMX.Controls.Presentation, LoadPresentation). Sin ella el programa compila,
  carga el form y FMX pinta su aviso en lugar del control (FMX.Grid: "Maybe it
  is necessary to add the FMX.Grid.Style module"). Hecho U de la tabla (V69 de
  la 1.23.1). }
function PresentacionesEstiladas(const ATexto: string): TArray<string>;

{ Las clases de ATexto (un texto ACTIVO) que sobrescriben SetName, como
  'TClase 1' si con su SetName el Text sigue al nombre (el TTextControl y el
  TPresentedTextControl de FMX, el TControl de la VCL: Text := Value) o
  'TClase 0' si no (el TEditButton de FMX lo vacia). Una clase hereda el del
  SetName mas cercano de su cadena (hecho T; TMetaTable.TextoSigueAlNombre).
  Un comportamiento de clases concretas sale del fuente, no de una lista: la
  de Delphi 13.1 (7-oct-2026) se queda como caso medido en las pruebas. }
function SetNamesDeTexto(const ATexto: string): TArray<string>;

{ El ControlStyle que pone el constructor Create de cada clase de ATexto,
  para dos valores: csAcceptsControls (el disenador deja soltar controles
  dentro: el padre de un insert; un TPageControl no, sus paginas si) y
  csSetCaption (el SetName de TControl solo pone el texto con el). 'TClase
  AS', cada letra '+' lo pone, '-' lo quita, '?' no se sabe (un valor que no
  se lee, ramas que no coinciden: no se niega nada por el), '.' no lo toca
  (lo hereda). Hecho K; TMetaTable.AceptaControles. }
function EstilosDeTexto(const ATexto: string): TArray<string>;

{ Las constantes con nombre de los tipos enteros que registra el fuente
  ATexto para los forms: RegisterIntegerConsts, lo
  que TReader.ReadPropValue acepta como identificador en una propiedad
  entera (clRed en un TColor, crHandPoint en un TCursor). Una linea por
  cosa: 'R <Tipo> <Funcion>' cada registro; 'L <funcion> a,b,c' una funcion
  IdentTo que solo busca en su mapa (Result := IdentToInt(I, V, Mapa)), con
  los nombres del mapa; 'D <funcion> <Otra>' una que solo llama a otra con
  lo mismo (Vcl.Controls.IdentToCursor llama a la de System.UIConsts). Una
  que hace mas que eso (IdentToAlphaColor acepta tambien xFF00FF00) y llama
  a IdentToInt con un mapa, 'A <funcion> a,b,c': lista ABIERTA, sus nombres
  y algo mas que no se adivina (set avisa de uno que no esta, no lo niega). }
function ConstantesDeTexto(const ATexto: string): TArray<string>;

{ Las tablas sacadas del fuente que hay en ACarpetas (cada una sin bajar;
  las primeras ganan cuando dos tienen la misma unidad), con los simbolos
  del compilador AVersionCompilador para APlataforma, la del IDE de esa
  instalacion (PlataformaDelIde): lo publicado sale de la RTTI de su
  disenador. ARaizBds: la carpeta de la instalacion; lo suyo gana a lo de
  terceros cuando dos clases se llaman igual. Pura: no mira el registro ni
  escribe nada. }
function GeneraTablasDeFuente(const ACarpetas: TArray<string>;
  const AVersionCompilador, ARaizBds: string;
  const APlataforma: string = 'Win64'): TTablasDeFuente;

{ Las carpetas de fuente de una instalacion: el Library Search Path y el
  Browsing Path de su IDE, de Win32 y de Win64, expandidas con sus macros,
  las que existen, sin repetir y en ese orden. }
function CarpetasDeFuente(const AInfo: TRadStudioInfo): TArray<string>;

{ Donde tiene el IDE el fuente que nombra APath, una ruta que NO existe DENTRO de su
  instalacion o de su zona de biblioteca (lo que el agente lee y nunca escribe; en
  sus raices no se le adivina nada): los ficheros de esas carpetas de fuente
  (CarpetasDeFuente: donde lo encuentran el compilador y Ctrl+Click, carpeta a
  carpeta sin bajar), como mucho tres; [] si no cae ahi o no hay nada. Medido el
  5-dic-2026 en el informe del arnes de 92 preguntas (Hermes con
  qwen3.8-flash-next-unsloth-ud-q4_k_xl): 28 WS-008 adivinando el fuente
  (rtl\common\System.SysUtils.pas, FMX\Types.pas), 50 llamadas hasta dar con el
  fichero, y las 19 pausas de su cortacircuitos empezaron por tres seguidos. Lo que
  el agente QUISO decir no tiene juez: es UNA gramatica de la casa, esta: (1) el
  nombre tal cual; (2) la carpeta que escribio como espacio de nombres
  (FMX\Types.pas, o la carpeta FMX\Types, es FMX.Types.pas); (3) si no, las
  unidades de la biblioteca (UnidadesDeLaBiblioteca, las que resuelve dcc) que
  acaban en ".<nombre>", solo si son tres o menos. Resolvia 25 de las 28. Vigilada
  en test_paisaje: la gramatica de "el fuente que el agente quiso decir", aqui sola. }
function FuenteDelIdeParecida(const APath: string): TArray<string>;
{ La nota de una ruta que no existe con lo que el IDE SI tiene (FuenteDelIdeParecida,
  SN_WS_FUENTE_PARECIDA_FMT); '' si nada. La pegan los "no existe" de las tools que
  LEEN: search, list, read, fetch, el origen de una copia, los forms del designer. }
function NotaDeFuenteParecida(const APath: string): string;
{ EL "no existe" de una ruta que se LEE (AFmt, con APath por su %s: WS-008 de search,
  list y package; LSP-011 de read y de las tools del motor; WS-013 de fetch; FILE-024
  del origen de una COPIA; SYS-012 de un form que el designer LEE) con esa nota
  detras: UNA composicion para los sitios que la dicen (Lsp.Patch, Lsp.Session,
  Mcp.Tools.DelphiLsp, Mcp.Tools.Workspace, Mcp.Tools.FileOps, Mcp.Tools.Designer:
  delphi_search la busca). Las que ESCRIBEN no la llevan: el move, el delete con
  comodin, set e insert del designer dicen su "no existe" a secas, que la pista
  les llevaria al fuente del IDE (revisores del paisaje de la 1.31.1). Solo en el
  camino del "no existe": recorre las carpetas de la biblioteca. }
function NoExisteConFuenteParecida(const AFmt, APath: string): string;

{ La version del compilador de una instalacion ('37.0'), la que vale
  CompilerVersion: el RTLVersion que declara su System.pas (en cada Delphi
  moderno valen lo mismo; CompilerVersion lo pone el compilador y en el
  fuente vale 0.0); si no se encuentra, la de su dcc32.exe; si tampoco, la
  clave de la instalacion. La clave no sirve sola: la 12 es la 23.0 y su
  compilador el 36.0. }
function VersionDelCompilador(const AInfo: TRadStudioInfo;
  const ACarpetas: TArray<string>): string;

{ La huella del fuente de esas carpetas: cambia si se anade, se quita o se
  toca un .pas o un .inc de cualquiera de ellas. Y con la plataforma con la
  que se lee (APlataforma): la misma instalacion con el IDE de 64 bits
  anadido despues es otra tabla. }
function HuellaDeCarpetas(const ACarpetas: TArray<string>;
  const APlataforma: string = ''): string; overload;
{ ...y cuantos .pas e .inc cuenta en todas (AUnidades): EsperaLaRegeneracion }
function HuellaDeCarpetas(const ACarpetas: TArray<string>; const APlataforma: string;
  out AUnidades: Integer): string; overload;

{ Si una instalacion con una tabla anterior que sirve espera para regenerarla:
  ADesdeMs desde la ultima generacion. Guardar un .pas de la biblioteca cambia
  la huella cada vez, y regenerar a cada guardado no compensa (la pausa); una
  unidad que ENTRA o SALE si (AUnidadesEntonces, las de la ultima generacion,
  distintas de AUnidadesAhora): puede traer o quitar clases. P12 de la 1.31: un
  componente recien escrito daba DSGN-015 durante minutos (informe de campo,
  3-dic-2026; la 1.31.0 solo lo dijo, DSGN-205). Lo que trae un .pas que ya
  estaba no cambia la cuenta: lo pide la negativa de la tabla de antes
  (PideLaTablaDeAhora, 1.31.1) }
function EsperaLaRegeneracion(ADesdeMs: UInt64; AUnidadesEntonces, AUnidadesAhora: Integer): Boolean;

{ EL nombrador de una tabla en la cache, y su lector (la inversa): de que
  instalacion es, de que build, de que marco, de que fuente y de que
  generacion del generador. }
function NombreDeTabla(const AVersion, ABuild: string; AMarco: TMarcoDisenador;
  const AHuella: string; AGeneracion: Integer = GENERACION_TABLAS): string;
function LeeNombreDeTabla(const ANombre: string; out AVersion, ABuild: string;
  out AMarco: TMarcoDisenador; out AHuella: string; out AGeneracion: Integer): Boolean;

{ El fichero de la tabla de AMarco de la instalacion AInfo. Quien pregunta
  NUNCA la genera: si no esta se pide al hilo del generador (las dos de esa
  instalacion, de una en una para todo el servidor) y, mientras, vale la de
  antes (otra huella de la misma build); sin ninguna, se espera AEsperaMs
  (0 = nada). etSinFuente: esa instalacion no trae fuente; etGenerandose:
  no acabo a tiempo; etFallo: la generacion fallo hace poco, y ADetalle
  dice por que. AAnterior: la que contesta es esa de antes, la de un fuente
  que ya cambio (lo que el cambio trajo no esta en ella: un RegisterFmxClasses
  recien escrito salia como que nadie registraba la clase, VM 28-nov-2026). }
function TablaDeInstalacion(const AInfo: TRadStudioInfo; AMarco: TMarcoDisenador;
  AEsperaMs: Cardinal; out AFichero, ADetalle: string; out AAnterior: Boolean): TEstadoTabla;

{ La tabla de ANTES de AInfo no sirvio: algo que se le pregunto no estaba (una
  clase, una propiedad, un registro: DSGN-205). Puede ser lo que trajo el
  cambio del fuente, y la de ahora se pide sin esperar a la pausa
  (EsperaLaRegeneracion), que solo veia unidades que entran o salen: una clase
  nueva en un .pas que ya estaba esperaba hasta diez minutos (revisores del
  paisaje de la 1.31.1); o una errata, y entonces sobra. Una vez por cambio:
  generada, la tabla es la vigente y deja de ser "de antes"; la que fallo con
  esa huella no se repite (DSGN-053). La pide Lsp.DesignerMeta.
  NotaDeHallazgoConLaTablaDeAntes. No espera ni lanza. }
procedure PideLaTablaDeAhora(const AInfo: TRadStudioInfo);

{ Al arrancar: las tablas del Delphi de ESTE servidor, en el hilo del
  generador (prioridad baja), y fuera las de los que ya no estan instalados.
  Lo que tarda se apunta en el log. No espera. }
procedure CalientaTablasDelDisenador;

type
  { UNA forma de una IdentTo ABIERTA, como la apunta la tabla (FormasDeAbierta):
    Hex, la letra delante de un hexadecimal (';hex=x'); si no, la letra que
    inserta en Sitio antes de buscar otra vez en el mapa (';ins=2a') }
  TFormaDeAbierta = record
    Hex: Boolean;
    Letra: Char;
    Sitio: Integer;
  end;

{ ...y su lector, la inversa de FormasDeAbierta: las de AFormas en su orden;
  lo que no tiene su forma se salta. Se leian a mano en tres sitios de
  Lsp.DesignerMeta (WHEN SEEN de F1 de la 1.29). }
function FormasDeLaLista(const AFormas: string): TArray<TFormaDeAbierta>;
{ ...y donde empiezan en una lista de constantes: ALista se queda con los
  nombres y AFormas con las formas (con su primer separador), '' si no hay.
  Lo partian a mano el cargador de la tabla y la union de dos registros }
procedure SeparaFormas(var ALista: string; out AFormas: string);

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  Lsp.Preproceso,
  Lsp.PascalDecl,
  Lsp.Pascal,           // CodigoPascal: el RTLVersion de System.pas
  Lsp.Guard,            // CrearCarpeta
  Lsp.ConfigFabricator, // DEFAULT_NAMESPACES
  Lsp.NetDrives,        // NotaAlLog
  Lsp.Texts,
  Lsp.Casa,             // ServerCacheDir (EscribeEnCasaDelServidor vive en Lsp.Puertas)
  Lsp.Rutas,            // RutaDesde: EL resolutor de una ruta leida de un fichero
  Lsp.Puertas,          // PatchLoadText: el fuente con su codificacion real
  Lsp.Lugares,          // InstalacionDelIde, LugaresDeLaBiblioteca: la zona de FuenteDelIdeParecida
  Lsp.DesignerForma;

var
  // el servidor se cierra: el generador lo mira entre unidad y unidad
  GCerrando: Boolean;

function NombreDeMarco(AMarco: TMarcoDisenador): string;
begin
  // EL nombre de un marco (MarcoDe, Lsp.DesignerForma; B12 de la 1.29)
  Result := MarcoDe(AMarco = mdFmx);
end;

const
  SEP_ID_TIPO = ':';

function IdDeTipo(const AUnidad, ANombre: string): string;
begin
  if AUnidad = '' then
    Result := ANombre
  else
    Result := AUnidad + SEP_ID_TIPO + ANombre;
end;

function NombreDeIdDeTipo(const AId: string): string;
begin
  Result := AId.Substring(AId.IndexOf(SEP_ID_TIPO) + 1);
end;

function EsIdDeTipo(const AId: string): Boolean;
begin
  Result := AId.Contains(SEP_ID_TIPO);
end;

function UnidadDeIdDeTipo(const AId: string): string;
begin
  if EsIdDeTipo(AId) then
    Result := AId.Substring(0, AId.IndexOf(SEP_ID_TIPO))
  else
    Result := '';
end;

{ Los identificadores del argumento de cada llamada de ATexto a una rutina
  de registro, APatron su nombre como regex ('Register(?:Components|NoIcon)'):
  la lista entre corchetes ([TA, TB]) si la hay, o el argumento a secas
  (RegisterClass(TA)). UN lector para las tres familias de Register*: la
  paleta y el registro al ejecutar eran dos regex iguales (18-oct-2026). }
function NombresRegistrados(const ATexto, APatron: string): TArray<string>;
var
  Lista: TList<string>;
  Arg: string;
  Corchetes: TMatch;
begin
  Lista := TList<string>.Create;
  try
    for var Mt in TRegEx.Matches(ATexto, '(?is)' + PATRON_NO_IDENT_ANTES + APatron + '\s*\((.*?)\)\s*;') do
    begin
      Corchetes := TRegEx.Match(Mt.Groups[1].Value, '\[([^\]]*)\]');
      if Corchetes.Success then
        Arg := Corchetes.Groups[1].Value
      else
        Arg := Mt.Groups[1].Value;
      for var N in Arg.Split([',']) do
        if EsIdentificador(N.Trim, True) and not Lista.Contains(N.Trim) then
          Lista.Add(N.Trim);
    end;
    Result := Lista.ToArray;
  finally
    Lista.Free;
  end;
end;

function RegistradosEnPaleta(const ATexto: string): TArray<string>;
begin
  Result := NombresRegistrados(ATexto, 'Register(?:Components|NoIcon)');
end;

// ATexto desde su initialization, lo que corre al arrancar el programa: un
// Register dentro de un Register (de diseno) no corre en el. '' sin ella. EL
// recorte de RegistradasAlEjecutar y de PresentacionesEstiladas
function DesdeInitialization(const ATexto: string): string;
var
  Mi: TMatch;
begin
  Mi := TRegEx.Match(ATexto, '(?im)^\s*initialization\b');
  if Mi.Success then
    Result := ATexto.Substring(Mi.Index - 1)
  else
    Result := '';
end;

function RegistradasAlEjecutar(const ATexto: string): TArray<string>;
begin
  var Ini := DesdeInitialization(ATexto);
  if Ini <> '' then
    Result := NombresRegistrados(Ini, 'Register(?:Fmx)?Class(?:es)?')
  else
    Result := nil; // sin initialization nada corre al arrancar: callar seria tapar un EClassNotFound
end;

function PresentacionesEstiladas(const ATexto: string): TArray<string>;
begin
  Result := [];
  // la del tipo Styled: la Platform (Windows, iOS...) es otra presentacion
  for var M in TRegEx.Matches(DesdeInitialization(ATexto), '(?i)' + PATRON_NO_IDENT_ANTES +
    'TPresentationProxyFactory\s*\.\s*Current\s*\.\s*Register\s*\(\s*(' + PATRON_IDENT_PUNTOS +
    ')\s*,\s*TControlType\s*\.\s*Styled\s*,') do
    if not MatchText(M.Groups[1].Value, Result) then
      Result := Result + [M.Groups[1].Value];
end;

{ Los nombres que da el primer argumento de un Filer.DefineProperty, que
  empieza en AP de ATexto: un literal; una suma de literales y de constantes
  de cadena de ACuerpo (FMX TCustomScrollBox: const VP = 'Viewport' y
  VP + '.Width'); o una constante lista de cadenas con un indice (FMX
  TColumn: OldPropertyNames[I]). nil si se construye de otra forma: no se
  adivina. Con 'TCustomScrollBox *' el lint aceptaba CUALQUIER propiedad en
  39 clases FMX (TListBox, TTreeView...; revision de la 1.12.0). }
function NombresDelArgumento(const ATexto: string; AP: Integer;
  const ACuerpo: string): TArray<string>;
var
  I, Prof, Ini: Integer;
  Expr, Nombre: string;
  Terminos: TArray<string>;
  EnCadena: Boolean;
  Mt: TMatch;
begin
  Result := nil;
  // la expresion hasta la coma (o el parentesis que cierra) de su nivel, y
  // sus sumandos, sin mirar dentro de las cadenas
  I := AP;
  Ini := AP;
  Prof := 0;
  EnCadena := False;
  Terminos := nil;
  while I <= Length(ATexto) do
  begin
    if ATexto[I] = '''' then
      EnCadena := not EnCadena
    else if not EnCadena then
    begin
      if CharInSet(ATexto[I], ['(', '[']) then
        Inc(Prof)
      else if CharInSet(ATexto[I], [')', ']']) then
      begin
        if Prof = 0 then
          Break;
        Dec(Prof);
      end
      else if (ATexto[I] = ',') and (Prof = 0) then
        Break
      else if (ATexto[I] = '+') and (Prof = 0) then
      begin
        Terminos := Terminos + [Copy(ATexto, Ini, I - Ini).Trim];
        Ini := I + 1;
      end;
    end;
    Inc(I);
  end;
  Terminos := Terminos + [Copy(ATexto, Ini, I - Ini).Trim];
  Expr := Copy(ATexto, AP, I - AP).Trim;
  // una constante lista de cadenas con su indice
  Mt := TRegEx.Match(Expr, '^(' + PATRON_IDENT + ')\s*\[[^\]]*\]$');
  if Mt.Success then
  begin
    Mt := TRegEx.Match(ACuerpo, '(?is)' + PatronIdentEntero(Mt.Groups[1].Value) +
      '\s*:\s*array\b[^=;]*?\bof\s+string\s*=\s*[\[(](.*?)[\])]\s*;');
    if Mt.Success then
      for var L in TRegEx.Matches(Mt.Groups[1].Value, '''((?:[^'']|'''')*)''') do
        Result := Result + [DeshazComillasDobles(L.Groups[1].Value)]; // (D11 de la 1.33)
    Exit;
  end;
  // una suma de literales y constantes de cadena (const X = '...' o
  // X: string = '...'; una asignacion X := no es una constante)
  Nombre := '';
  for var T in Terminos do
  begin
    Mt := TRegEx.Match(T, '^''((?:[^'']|'''')*)''$');
    if not Mt.Success and EsIdentificador(T) then
      Mt := TRegEx.Match(ACuerpo, '(?i)' + PatronIdentEntero(T) +
        '\s*(?::\s*string\s*)?=\s*''((?:[^'']|'''')*)''\s*;');
    if not Mt.Success then
      Exit(nil);
    Nombre := Nombre + DeshazComillasDobles(Mt.Groups[1].Value);
  end;
  if Nombre <> '' then
    Result := [Nombre];
end;

{ PropiedadesDefinidasPorCodigo sobre un texto activo y su lector: cada
  DefineProperties, y la rutina de cada llamada de fuera, los da EL lector
  (TUnidadPas.Cuerpos). Un cuerpo acababa en la siguiente rutina de la
  COLUMNA 0: una vecina sangrada, o la seccion type de detras (el TOpenReader
  de FMX TImage), pasaba a ser suya (V17-5a de la 1.23) }
{ El cuerpo C es el metodo ANombre de una clase, de instancia (TClase.ANombre) y de
  la clase de rutina ARutina (procedure, constructor): su clase en AClase. "Los
  cuerpos del metodo M de cada clase" estaba escrito tres veces (DefineProperties,
  SetName, Create) y el de DefineProperties no miraba si era de clase ni si era un
  procedure (B13 del revisor del paisaje de la 1.35) }
function EsElMetodo(const C: TCuerpoPas; const ARutina, ANombre: string; out AClase: string): Boolean;
begin
  Result := not C.DeClase and SameText(C.Rutina, ARutina) and (Pos('.', C.Nombre) > 0) and
    MismoIdentificador(UltimoTrozo(C.Nombre), ANombre);
  AClase := Cualificador(C.Nombre);
end;

function DefinidasDeUnidad(const ATexto: string; ADecl: TUnidadPas): TArray<string>;
var
  Lista: TList<string>;
  Clase, Rutina, Cuerpo: string;
  Base, P: Integer;
  Dentro: Boolean;
  Nombres: TArray<string>;
  Cab: TMatch;

  procedure Anade(const AEntrada: string);
  begin
    if not Lista.Contains(AEntrada) then
      Lista.Add(AEntrada);
  end;

  // la CABECERA de un DefineProperty no es una llamada (TReader y TWriter lo
  // implementan en System.Classes; una rutina local se llama asi en FMX): su
  // "argumento" es un parametro, y daba un '*' a quien nombra TReader en su
  // DefineProperties (THeaderStrings, if Filer is TReader). AIdx: donde
  // empieza el nombre; delante, la palabra de rutina (Lsp.Pascal) y quiza
  // la clase
  function EsCabecera(AIdx: Integer): Boolean;
  var
    Desde: Integer;
  begin
    Desde := Max(1, AIdx - 200);
    Result := TRegEx.IsMatch(Copy(ATexto, Desde, AIdx - Desde), '(?i)' + PATRON_NO_IDENT_ANTES +
      PatronPalabraDeRutina + '\s+(?:' + PATRON_IDENT_PUNTOS + '\s*\.\s*)?$');
  end;

  function EsDefineProperties(const AC: TCuerpoPas): Boolean;
  var
    SuClase: string;
  begin
    Result := EsElMetodo(AC, 'procedure', 'DefineProperties', SuClase);
  end;

begin
  Lista := TList<string>.Create;
  try
    for var C in ADecl.Cuerpos do
    begin
      if not EsDefineProperties(C) then
        Continue;
      Clase := Cualificador(C.Nombre);
      // la rutina entera tras su nombre: sus locales (las constantes de un
      // nombre, una rutina local que llama al Filer) y su cuerpo
      Rutina := Copy(ATexto, C.PosIni, C.PosFin - C.PosIni + 1);
      Cab := TRegEx.Match(Rutina, '(?i)' + PATRON_NO_IDENT_ANTES + 'DefineProperties' + PATRON_NO_IDENT_DESPUES);
      if not Cab.Success then
        Continue;
      Cuerpo := Copy(Rutina, Cab.Index + Cab.Length, MaxInt);
      Base := C.PosIni + Cab.Index + Cab.Length - 1; // Cuerpo[1] en ATexto
      for var M in TRegEx.Matches(Cuerpo, '(?i)' + PATRON_NO_IDENT_ANTES + 'Define(?:Binary)?Property\s*\(\s*') do
      begin
        if EsCabecera(Base + M.Index - 1) then
          Continue;
        Nombres := NombresDelArgumento(Cuerpo, M.Index + M.Length, Cuerpo);
        if Length(Nombres) = 0 then
          Nombres := ['*']; // un nombre que se construye al vuelo
        for var N in Nombres do
          Anade(Clase + ' ' + N);
      end;
      // los tipos que nombra: un ayudante que lee por ella (FMX:
      // TTextControl.DefineProperties crea un TTextSettingsInfo.TTextPropLoader)
      // (T y una MAYUSCULA, como se nombra un tipo: con T[A-Za-z_] entraban
      // True o TextHeight como si fueran tipos; ruido, revision de la 1.12.0).
      // La mayuscula y lo de detras, de cualquier alfabeto (EL identificador,
      // Lsp.Pascal)
      for var M in TRegEx.Matches(Cuerpo, PATRON_NO_IDENT_ANTES + PATRON_NOMBRE_TIPO + PATRON_CAR_IDENT +
        '*(?:\.' + PATRON_NOMBRE_TIPO + PATRON_CAR_IDENT + '*)*' + PATRON_NO_IDENT_DESPUES) do
        Anade('>' + Clase + ' ' + M.Value);
    end;
    // los nombres FUERA de esos cuerpos: los lee un AYUDANTE, en un metodo de
    // su clase ('~Ayudante Nombre'); a que clases sirve lo dice quien lo
    // nombra en su DefineProperties (Lsp.DesignerMetaGen, ResuelveAyudantes).
    // En una rutina suelta, de alguna clase ('* Nombre'): antes no contaba
    // como cabecera y sus literales iban a la clase del metodo de antes
    // (Data.Bind.Components ReadBufferProperties; revision)
    for var M in TRegEx.Matches(ATexto, '(?i)' + PATRON_NO_IDENT_ANTES + 'Define(?:Binary)?Property\s*\(\s*') do
    begin
      if EsCabecera(M.Index) then
        Continue;
      P := M.Index + M.Length;
      // la rutina de la llamada, por EL lector; la de un DefineProperties ya
      // se conto arriba
      Clase := '';
      Dentro := False;
      for var C in ADecl.Cuerpos do
        if (P >= C.PosIni) and (P <= C.PosFin) then
        begin
          Dentro := EsDefineProperties(C);
          if Pos('.', C.Nombre) > 0 then
            Clase := Cualificador(C.Nombre);
          Break;
        end;
      if Dentro then
        Continue;
      Nombres := NombresDelArgumento(ATexto, P, ATexto);
      if Length(Nombres) = 0 then
      begin
        // uno que no se lee vale solo para las clases que nombran al
        // ayudante ('~Ayudante *'); en una rutina suelta, para nadie
        if Clase = '' then
          Continue;
        Nombres := ['*'];
      end;
      for var N in Nombres do
        if Clase <> '' then
          Anade('~' + Clase + ' ' + N)
        else
          Anade('* ' + N);
    end;
    Result := Lista.ToArray;
  finally
    Lista.Free;
  end;
end;

function PropiedadesDefinidasPorCodigo(const ATexto: string): TArray<string>;
var
  D: TUnidadPas;
begin
  D := LeeFuentePascal(ATexto);
  try
    Result := DefinidasDeUnidad(ATexto, D);
  finally
    D.Free;
  end;
end;

{ El SetName que sobrescribe cada clase de una unidad: 'TClase 1' si con el
  el Text sigue al nombre (asigna Text, o Caption, desde su parametro: lo que
  hace el IDE al nombrar un control nuevo), 'TClase 0' si no. Sobre los
  Cuerpos que apunta EL lector (Lsp.PascalDecl) en el texto activo. }
function SetNamesDeUnidad(const ATexto: string; ADecl: TUnidadPas): TArray<string>;
var
  M: TMatch;
  Clase, Param: string;
begin
  Result := [];
  for var C in ADecl.Cuerpos do
  begin
    if not EsElMetodo(C, 'procedure', 'SetName', Clase) then
      Continue;
    // el parametro del nombre nuevo, en su cabecera
    M := TRegEx.Match(Copy(ATexto, C.PosIni, C.CuerpoIni - C.PosIni),
      '(?i)\bSetName\s*\(\s*(?:const\s+)?(' + PATRON_IDENT + ')\s*:');
    if not M.Success then
      Continue;
    Param := M.Groups[1].Value;
    if TRegEx.IsMatch(Copy(ATexto, C.CuerpoIni, C.CuerpoFin - C.CuerpoIni + 1),
         // el suyo: sin nada delante, o Self.; el FEditLabel.Caption := Value
         // de TCustomLabeledEdit es el de otro objeto (segunda revision de la
         // 1.17.0: insert le ponia un Text que el IDE deja vacio)
         '(?i)(?<![\w.])(?:Self\s*\.\s*)?(?:Text|Caption)\s*:=\s*' + PatronIdentEntero(Param) +
         '\s*(?:;|end\b|else\b|$)') then
      Result := Result + [Clase + ' 1']
    else
      Result := Result + [Clase + ' 0'];
  end;
end;

{ El texto que lee el generador de un fuente suelto - el de las pruebas -:
  el ACTIVO de este Delphi en Win64 (TextoActivo), con sus cadenas o sin
  ellas, el mismo que ve LeeUnidades. Las pruebas leian otro (CodigoPascal,
  con las dos ramas de un IFDEF; el texto crudo, comentarios incluidos) y
  podian pasar en lo que la tabla no ve (segunda revision de la 1.17.0). }
function TextoDelGenerador(const ATexto: string; AConCadenas: Boolean): string;
var
  Sim: TSimbolosPascal;
begin
  Sim := SimbolosDeDelphi(FloatToStrF(CompilerVersion, ffFixed, 4, 1, TFormatSettings.Invariant), 'Win64');
  try
    Result := TextoActivo(ATexto, Sim, nil, AConCadenas);
  finally
    Sim.Free;
  end;
end;

function SetNamesDeTexto(const ATexto: string): TArray<string>;
var
  D: TUnidadPas;
  Act: string;
begin
  // sobre el texto activo, como el generador (un 'Text := Value' comentado
  // contaba en la prueba y no en la tabla: revision de la 1.17.0)
  Act := TextoDelGenerador(ATexto, False);
  D := LeeUnidadPascal(Act);
  try
    Result := SetNamesDeUnidad(Act, D);
  finally
    D.Free;
  end;
end;

// EstilosDeTexto sobre un texto activo y su lector
function EstilosDeUnidad(const ATexto: string; ADecl: TUnidadPas): TArray<string>;
const
  BANDERAS: array[0..1] of string = ('csAcceptsControls', 'csSetCaption');
var
  Clase, Cuerpo: string;
  Marca: array[0..1] of Char;
  B: Integer;

  // dos marcas de lo mismo: si no coinciden, no se sabe
  function Junta(A, X: Char): Char;
  begin
    if X = '.' then
      Exit(A);
    if (A = '.') or (A = X) then
      Exit(X);
    Result := '?';
  end;

  // los valores de un conjunto escrito ([a, b]) o de una constante de la
  // unidad (EditStyle = [a, b], la de un constructor de Vcl.StdCtrls)
  function Conjunto(const ATermino: string; out AValores: string): Boolean;
  var
    M: TMatch;
  begin
    AValores := '';
    if ATermino.StartsWith('[') and ATermino.EndsWith(']') then
    begin
      AValores := ATermino;
      Exit(True);
    end;
    Result := False;
    if not EsIdentificador(ATermino, False) then
      Exit;
    M := TRegEx.Match(ATexto, PATRON_NO_IDENT_ANTES + TRegEx.Escape(ATermino) +
      '\s*=\s*(\[[^\]]*\])', [roIgnoreCase]);
    if M.Success then
    begin
      AValores := M.Groups[1].Value;
      Result := True;
    end;
  end;

  // la marca de 'ControlStyle := AExpr' para la bandera AB
  function DeExpresion(const AExpr: string; AB: Integer): Char;
  var
    Terminos: TArray<string>;
    Ops, T, Vals: string;
    Prof, K, Ini: Integer;
    Tiene: Boolean;
  begin
    // los terminos de fuera de los corchetes, separados por + y -
    Terminos := [];
    Ops := '+';
    Prof := 0;
    Ini := 1;
    for K := 1 to Length(AExpr) do
      if AExpr[K] = '[' then
        Inc(Prof)
      else if AExpr[K] = ']' then
        Dec(Prof)
      else if CharInSet(AExpr[K], ['+', '-']) and (Prof = 0) then
      begin
        Terminos := Terminos + [Trim(Copy(AExpr, Ini, K - Ini))];
        Ops := Ops + AExpr[K];
        Ini := K + 1;
      end;
    Terminos := Terminos + [Trim(Copy(AExpr, Ini, MaxInt))];
    Result := '?';
    for K := 0 to High(Terminos) do
    begin
      T := Terminos[K];
      if MatchText(T, ['ControlStyle', 'FControlStyle', 'Self.ControlStyle']) then
      begin
        if K > 0 then
          Exit('?');
        Result := '.';
        Continue;
      end;
      if not Conjunto(T, Vals) then
        Exit('?');
      Tiene := TRegEx.IsMatch(Vals, PATRON_NO_IDENT_ANTES + BANDERAS[AB] + PATRON_NO_IDENT_DESPUES,
        [roIgnoreCase]);
      if K = 0 then
      begin
        if Tiene then
          Result := '+'
        else
          Result := '-';
      end
      else if Tiene then
        Result := Ops[K + 1];
    end;
  end;

begin
  Result := [];
  for var C in ADecl.Cuerpos do
  begin
    if not EsElMetodo(C, 'constructor', 'Create', Clase) then
      Continue;
    Cuerpo := Copy(ATexto, C.CuerpoIni, C.CuerpoFin - C.CuerpoIni + 1);
    Marca[0] := '.';
    Marca[1] := '.';
    // ControlStyle := ... (hasta el ';', o el else / end de su rama)
    for var M in TRegEx.Matches(Cuerpo, '(?i)(?<![\w.])(?:Self\.)?F?ControlStyle\s*:=\s*(.+?)\s*(?=;|\belse\b|\bend\b|$)',
        [roSingleLine]) do
      for B := 0 to 1 do
        Marca[B] := Junta(Marca[B], DeExpresion(M.Groups[1].Value.Replace(#13, ' ').Replace(#10, ' '), B));
    // Include / Exclude (FControlStyle, csSetCaption)
    for var M in TRegEx.Matches(Cuerpo, '(?i)\b(Include|Exclude)\s*\(\s*F?ControlStyle\s*,\s*(\w+)\s*\)') do
      for B := 0 to 1 do
        if SameText(M.Groups[2].Value, BANDERAS[B]) then
          if SameText(M.Groups[1].Value, 'Include') then
            Marca[B] := Junta(Marca[B], '+')
          else
            Marca[B] := Junta(Marca[B], '-');
    if (Marca[0] <> '.') or (Marca[1] <> '.') then
      Result := Result + [Clase + ' ' + Marca[0] + Marca[1]];
  end;
end;

function EstilosDeTexto(const ATexto: string): TArray<string>;
var
  D: TUnidadPas;
  Act: string;
begin
  Act := TextoDelGenerador(ATexto, False);
  D := LeeUnidadPascal(Act);
  try
    Result := EstilosDeUnidad(Act, D);
  finally
    D.Free;
  end;
end;

{ Los nombres (Name: 'clBlack') del mapa AMapa de ATexto: su declaracion
  'AMapa: array[...] of TIdentMapEntry = (...);', recorrida por sus
  parentesis sin entrar en cadenas ni comentarios. [] si no esta. }
function NombresDeMapa(const ATexto, AMapa: string): TArray<string>;
var
  M: TMatch;
  I, Prof, Fin: Integer;
  N: string;
begin
  Result := [];
  M := TRegEx.Match(ATexto, '(?i)\b' + TRegEx.Escape(AMapa) +
    '\s*:\s*array\s*\[[^\]]*\]\s*of\s+TIdentMapEntry\s*=\s*\(');
  if not M.Success then
    Exit;
  I := M.Index + M.Length; // detras del '(' que abre la lista
  Prof := 1;
  Fin := 0;
  while (I <= Length(ATexto)) and (Fin = 0) do
  begin
    case ATexto[I] of
      '''':
        begin
          Inc(I);
          while (I <= Length(ATexto)) and (ATexto[I] <> '''') do
            Inc(I);
        end;
      '{':
        while (I <= Length(ATexto)) and (ATexto[I] <> '}') do
          Inc(I);
      '/':
        if (I < Length(ATexto)) and (ATexto[I + 1] = '/') then
          while (I <= Length(ATexto)) and not CharInSet(ATexto[I], [#10, #13]) do
            Inc(I);
      '(':
        if (I < Length(ATexto)) and (ATexto[I + 1] = '*') then
        begin
          Inc(I, 2);
          while (I < Length(ATexto)) and not ((ATexto[I] = '*') and (ATexto[I + 1] = ')')) do
            Inc(I);
          Inc(I);
        end
        else
          Inc(Prof);
      ')':
        begin
          Dec(Prof);
          if Prof = 0 then
            Fin := I;
        end;
    end;
    Inc(I);
  end;
  if Fin = 0 then
    Exit;
  for var Nm in TRegEx.Matches(Copy(ATexto, M.Index + M.Length, Fin - M.Index - M.Length),
      '(?i)\bName\s*:\s*''((?:[^'']|'''')*)''') do
  begin
    N := Nm.Groups[1].Value;
    // un nombre que no es un identificador no lo escribe un form
    if EsIdentificador(N, False) then
      Result := Result + [N];
  end;
end;

{ Lo que una IdentTo ABIERTA lee ademas de su mapa, leido de su cuerpo (con
  sus cadenas): un primer caracter que la manda a convertir un numero
  (IdentToAlphaColor: Chars[0] = 'x' y StringToAlphaColor, xFF00FF00:
  ';hex=x'), y una letra que inserta antes de buscar otra vez en el mapa
  (Insert(2, 'a'): clRed es claRed, ';ins=2a'). Lo que no se reconoce no se
  apunta, y entonces set no sabe que mas lee y avisa (DSGN-110). Generacion
  12, segunda revision de la 1.17.0: 'Rojo' en un TAlphaColor se escribia y
  el form no abria. }
const
  // la forma de cada una en la tabla: FormasDeAbierta la escribe y
  // FormasDeLaLista la lee
  FORMA_SEP = ';';
  FORMA_HEX = 'hex=';
  FORMA_INSERTA = 'ins=';

function FormasDeAbierta(const ACuerpo: string): string;
var
  M: TMatch;
begin
  Result := '';
  M := TRegEx.Match(ACuerpo, '(?i)\.Chars\s*\[\s*0\s*\]\s*=\s*''([A-Za-z])''');
  if M.Success and TRegEx.IsMatch(ACuerpo, '(?i)\b(?:StringTo\w+|StrToInt(?:64)?|HexToInt)\s*\(') then
    Result := Result + FORMA_SEP + FORMA_HEX + M.Groups[1].Value;
  M := TRegEx.Match(ACuerpo, '(?i)\.Insert\s*\(\s*(\d+)\s*,\s*''([A-Za-z])''\s*\)');
  if M.Success then
    Result := Result + FORMA_SEP + FORMA_INSERTA + M.Groups[1].Value + M.Groups[2].Value;
end;

procedure SeparaFormas(var ALista: string; out AFormas: string);
begin
  AFormas := '';
  var P := Pos(FORMA_SEP, ALista);
  if P > 0 then
  begin
    AFormas := Copy(ALista, P, MaxInt);
    ALista := Copy(ALista, 1, P - 1);
  end;
end;

function FormasDeLaLista(const AFormas: string): TArray<TFormaDeAbierta>;
begin
  Result := [];
  for var F in AFormas.Split([FORMA_SEP], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Forma := Default(TFormaDeAbierta);
    if F.StartsWith(FORMA_HEX) and (Length(F) = Length(FORMA_HEX) + 1) then
    begin
      Forma.Hex := True;
      Forma.Letra := F[Length(F)];
    end
    else if F.StartsWith(FORMA_INSERTA) and (Length(F) >= Length(FORMA_INSERTA) + 2) then
    begin
      // el sitio, las cifras entre el '=' y la letra del final
      Forma.Sitio := StrToIntDef(Copy(F, Length(FORMA_INSERTA) + 1, Length(F) - Length(FORMA_INSERTA) - 1), -1);
      Forma.Letra := F[Length(F)];
      if Forma.Sitio < 0 then
        Continue;
    end
    else
      Continue;
    Result := Result + [Forma];
  end;
end;

{ Lo de ConstantesDeTexto sobre un texto CON sus cadenas (los nombres de un
  mapa son cadenas) y ADecl leida de otro con las mismas posiciones sin
  ellas (LeeUnidadPascal pide un texto activo: una cadena con un '(' le
  descoloca las rutinas de detras; medido el 7-oct-2026). }
function ConstantesDeUnidad(const ATexto: string; ADecl: TUnidadPas): TArray<string>;
var
  M: TMatch;
  Cuerpo: string;
  Nombres: TArray<string>;
begin
  Result := [];
  for M in TRegEx.Matches(ATexto, '(?i)\bRegisterIntegerConsts\s*\(\s*Type(?:Info|Of)\s*\(\s*(' +
      PATRON_IDENT_PUNTOS + ')\s*\)\s*,\s*@?(' + PATRON_IDENT_PUNTOS + ')') do
    Result := Result + ['R ' + M.Groups[1].Value + ' ' + M.Groups[2].Value];
  for var C in ADecl.Cuerpos do
  begin
    if C.DeClase or not SameText(C.Rutina, 'function') or
       (Pos('.', C.Nombre) > 0) then
      Continue;
    Cuerpo := Trim(Copy(ATexto, C.CuerpoIni, C.CuerpoFin - C.CuerpoIni + 1));
    // Result := IdentToInt(Ident, Color, Colors), con un molde si lo lleva:
    // la busqueda simple, sin locales (una funcion con locales hace algo mas)
    if not C.ConLocales then
    begin
      M := TRegEx.Match(Cuerpo, '(?i)^Result\s*:=\s*IdentToInt\s*\(\s*' + PATRON_IDENT +
        '\s*,\s*(?:' + PATRON_IDENT + '\s*\(\s*)?' + PATRON_IDENT + '\s*\)?\s*,\s*(' +
        PATRON_IDENT + ')\s*\)\s*;?$');
      if M.Success then
      begin
        Nombres := NombresDeMapa(ATexto, M.Groups[1].Value);
        if Length(Nombres) > 0 then
          Result := Result + ['L ' + C.Nombre + ' ' + string.Join(',', Nombres)];
        Continue;
      end;
      // Result := System.UIConsts.IdentToCursor(Ident, Cursor)
      M := TRegEx.Match(Cuerpo, '(?i)^Result\s*:=\s*(' + PATRON_IDENT_PUNTOS + ')\s*\(\s*' +
        PATRON_IDENT + '\s*,\s*' + PATRON_IDENT + '\s*\)\s*;?$');
      if M.Success then
      begin
        Result := Result + ['D ' + C.Nombre + ' ' + M.Groups[1].Value];
        Continue;
      end;
    end;
    // una que hace mas que buscar en su mapa, pero busca en uno
    // (IdentToAlphaColor: xFF00FF00, y los de AlphaColors): ABIERTA, con los
    // nombres de ese mapa - un claRedd se avisa, no se calla; con sus locales,
    // como la real (var LIdent) - (revision de la
    // 1.17.0: con '*' pasaba cualquier identificador)
    M := TRegEx.Match(Cuerpo, '(?i)\bIdentToInt\s*\(\s*' + PATRON_IDENT +
      '\s*,\s*(?:' + PATRON_IDENT + '\s*\(\s*)?' + PATRON_IDENT + '\s*\)?\s*,\s*(' +
      PATRON_IDENT + ')\s*\)');
    if M.Success then
    begin
      Nombres := NombresDeMapa(ATexto, M.Groups[1].Value);
      if Length(Nombres) > 0 then
        Result := Result + ['A ' + C.Nombre + ' ' + string.Join(',', Nombres) + FormasDeAbierta(Cuerpo)];
    end;
  end;
end;

function ConstantesDeTexto(const ATexto: string): TArray<string>;
var
  D: TUnidadPas;
begin
  // como LeeUnidades: la unidad del texto activo y las constantes del mismo
  // texto con sus cadenas (los nombres de un mapa son cadenas)
  D := LeeUnidadPascal(TextoDelGenerador(ATexto, False));
  try
    Result := ConstantesDeUnidad(TextoDelGenerador(ATexto, True), D);
  finally
    D.Free;
  end;
end;

{ ---- el generador ---- }

type
  TInfoTipo = record
    Kind: Char;               // c e s m o ?: como lo daba la RTTI
    Nombre: string;           // el nombre de su informacion de tipo
    Miembros: TArray<string>; // enumerado o conjunto
    Unidad: string;           // donde se declara ('' = del compilador): IdDeTipo
    // 'o': a que tipo del lenguaje se reduce, lo que mira TReader al leer su
    // valor: integer, int64, char, single, float, string o variant; '' = no
    // se sabe (single aparte: el IDE lo escribe redondeado a Single)
    Base: string;
    // 'm': la firma de su declaracion (Lsp.PascalDecl.FirmaNormalizada), la
    // que tiene que tener un manejador (hecho F; C7 de la 1.29)
    FirmaDeMetodo: string;
  end;

  TUnidadLeida = class
  public
    Clave: string;      // el nombre de la unidad en minusculas
    Ruta: string;
    Prioridad: Integer; // 0 = de la instalacion, 1 = de terceros
    Orden: Integer;     // el de su carpeta en la lista
    Decl: TUnidadPas;
    UsesI, UsesImpl: TArray<string>; // claves de las unidades resueltas
    // donde se busca lo que no declara (Prepara): [False] desde su interface,
    // [True] desde su implementation
    Usadas: array[Boolean] of TArray<string>;
    TiposI, TiposImpl, Anidados: TDictionary<string, TTipoPas>;
    MarcosEstado: Integer; // 0 sin mirar, 1 mirandose (un ciclo), 2 hecho
    Marcos: TMarcosDisenador;
    Definidas: TArray<string>; // PropiedadesDefinidasPorCodigo: 'TClase Nombre'
    Registra: TArray<string>;  // RegistradosEnPaleta: los nombres, sin resolver
    RegistraEjecucion: TArray<string>; // RegistradasAlEjecutar: los nombres (hecho R)
    Presenta: TArray<string>;  // PresentacionesEstiladas: los nombres (hecho U)
    SetNames: TArray<string>;  // SetNamesDeUnidad: 'TClase 1' / 'TClase 0'
    Estilos: TArray<string>;   // EstilosDeUnidad: 'TClase AS' (hecho K)
    Constantes: TArray<string>; // ConstantesDeTexto: 'R Tipo Funcion' / 'L ...' / 'D ...'
    constructor Create;
    destructor Destroy; override;
  end;

  TCandidata = record
    Ruta: string;
    Orden: Integer;
  end;

  TGenerador = class
  private
    FBase: TSimbolosPascal;
    FPlataforma: string;
    FRaizBds: string;
    FCarpetas: TArray<string>;
    FCandidatas: TList<TCandidata>;
    FFicheros: TDictionary<string, string>;  // nombre de fichero (ClaveDeRuta) -> ruta
    FTextos: TDictionary<string, string>;    // includes ya leidos, por ruta
    FUnidades: TObjectDictionary<string, TUnidadLeida>;
    FDueno: TDictionary<TTipoPas, TUnidadLeida>;
    FCadenas: TDictionary<TTipoPas, TArray<TTipoPas>>;
    FMiembro: TDictionary<string, TTipoPas>; // miembro de enumerado -> el enumerado
    FResueltas: TDictionary<string, string>; // ResuelveUnidad
    FIncluidos: TDictionary<string, string>; // TextoDeInclude: carpeta|nombre -> texto
    FEnCarpetas: TDictionary<string, string>; // include con subcarpeta -> su ruta
    FRegistradas: TDictionary<TTipoPas, Boolean>; // en la paleta (RegisterComponents)
    // clase -> las unidades (claves) que registran su presentacion estilada (U)
    FPresentadas: TDictionary<TTipoPas, TArray<string>>;
    // unidad -> las que arrastra: sus uses, de las dos partes, hasta el fondo
    FAlcance: TObjectDictionary<string, TDictionary<string, Boolean>>;
    procedure Indexa(const ACarpetas: TArray<string>);
    function TextoDeInclude(const ANombre, ADir: string): string;
    function LeeFuente(const ARuta: string): string;
    procedure LeeConstantesDeSystem;
    procedure LeeUnidades;
    procedure Prepara;
    function ResuelveUnidad(const ANombre: string): string;
    function ResuelveUnidadSinCache(const L: string): string;
    function ContenedorDe(ATipo: TTipoPas): TTipoPas;
    { Donde se busca el destino de un alias: fuera de su clase si se llama como el
      (TTouchInterceptingLayout.TOverlayMode = TOverlayMode, el global: dentro se
      encontraria a si mismo), y si no en la suya. Estaba en la cadena y en Clasifica
      (B20 del revisor del paisaje de la 1.35) }
    function ContextoDelDestino(AAlias: TTipoPas): TTipoPas;
    { La clave de un tipo GENERICO por su aridad (TFoo<A, B> es TFoo`2, no TFoo): la
      componia a mano quien indexa y la volvia a componer quien busca un ancestro
      (B20 de la 1.35): un nombrador, el de los dos }
    class function ConSuAridad(const ANombre: string; AAridad: Integer): string; static;
    function AnidadoEn(AClase: TTipoPas; const ANombre: string;
      out ADonde: TUnidadLeida): TTipoPas;
    function ResuelveTipo(const ANombre: string; AUnidad: TUnidadLeida;
      AContexto: TTipoPas; AEnImpl: Boolean; out ADonde: TUnidadLeida): TTipoPas;
    function Cadena(AClase: TTipoPas): TArray<TTipoPas>;
    function EsPersistente(const ACadena: TArray<TTipoPas>): Boolean;
    function Clasifica(const ATexto: string; AUnidad: TUnidadLeida;
      AContexto: TTipoPas; AEnImpl: Boolean; AProf: Integer = 0): TInfoTipo;
    function MiembrosDeBase(ATipo: TTipoPas; AUnidad: TUnidadLeida;
      AProf: Integer): TArray<string>;
    function ValorDeConstante(const ANombre: string; AUnidad: TUnidadLeida;
      AEnImpl: Boolean; out AValor: string; out ADonde: TUnidadLeida): Boolean;
    function BaseDeLimite(const ALimite: string; AUnidad: TUnidadLeida;
      AContexto: TTipoPas; AEnImpl: Boolean; AProf: Integer): string;
    function MarcosDe(AUnidad: TUnidadLeida): TMarcosDisenador;
    function IdDeClase(ATipo: TTipoPas): string;
    function EsRaiz(const ACadena: TArray<TTipoPas>): Boolean;
    procedure ResuelveRegistradas;
    procedure ResuelvePresentaciones;
    function Arrastra(const ADesde, AUnidad: string): Boolean;
    procedure ResuelveAyudantes;
    function HechosDeClase(ATipo: TTipoPas; const ACadena: TArray<TTipoPas>;
      AEnums, ASets: TDictionary<string, TArray<string>>;
      ABases, AFirmas: TDictionary<string, string>): TArray<string>;
    function NombresDeConstantes(AUnidad: TUnidadLeida; const AFuncion: string;
      AProf: Integer): string;
  public
    constructor Create(const AVersionCompilador, ARaizBds, APlataforma: string);
    destructor Destroy; override;
    function Genera(const ACarpetas: TArray<string>): TTablasDeFuente;
  end;

{ TUnidadLeida }

constructor TUnidadLeida.Create;
begin
  inherited Create;
  TiposI := TDictionary<string, TTipoPas>.Create;
  TiposImpl := TDictionary<string, TTipoPas>.Create;
  Anidados := TDictionary<string, TTipoPas>.Create;
end;

destructor TUnidadLeida.Destroy;
begin
  Anidados.Free;
  TiposImpl.Free;
  TiposI.Free;
  Decl.Free;
  inherited;
end;

{ TGenerador }

constructor TGenerador.Create(const AVersionCompilador, ARaizBds, APlataforma: string);
begin
  inherited Create;
  FPlataforma := APlataforma;
  FBase := SimbolosDeDelphi(AVersionCompilador, APlataforma);
  FRaizBds := IncludeTrailingPathDelimiter(ARaizBds);
  FCandidatas := TList<TCandidata>.Create;
  FFicheros := TDictionary<string, string>.Create;
  FTextos := TDictionary<string, string>.Create;
  FUnidades := TObjectDictionary<string, TUnidadLeida>.Create([doOwnsValues]);
  FDueno := TDictionary<TTipoPas, TUnidadLeida>.Create;
  FCadenas := TDictionary<TTipoPas, TArray<TTipoPas>>.Create;
  FMiembro := TDictionary<string, TTipoPas>.Create;
  FResueltas := TDictionary<string, string>.Create;
  FIncluidos := TDictionary<string, string>.Create;
  FEnCarpetas := TDictionary<string, string>.Create;
  FRegistradas := TDictionary<TTipoPas, Boolean>.Create;
  FPresentadas := TDictionary<TTipoPas, TArray<string>>.Create;
  FAlcance := TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
end;

destructor TGenerador.Destroy;
begin
  FAlcance.Free;
  FPresentadas.Free;
  FRegistradas.Free;
  FEnCarpetas.Free;
  FIncluidos.Free;
  FResueltas.Free;
  FMiembro.Free;
  FCadenas.Free;
  FDueno.Free;
  FUnidades.Free;
  FTextos.Free;
  FFicheros.Free;
  FCandidatas.Free;
  FBase.Free;
  inherited;
end;

procedure TGenerador.Indexa(const ACarpetas: TArray<string>);
var
  Ficheros: TArray<string>;
  N: string;
  C: TCandidata;
begin
  FCarpetas := ACarpetas;
  for var I := 0 to High(ACarpetas) do
  begin
    try
      Ficheros := TDirectory.GetFiles(ACarpetas[I]);
    except
      Continue; // una carpeta ilegible no para las demas
    end;
    for var F in Ficheros do
    begin
      // por la clave del disco: AnsiLowerCase junta lo que NTFS separa (V105)
      N := ClaveDeRuta(ExtractFileName(F));
      if FFicheros.ContainsKey(N) then
        Continue; // la misma unidad (o include) en otra carpeta: gana la primera
      FFicheros.Add(N, F);
      if TieneExtension(F, ['.pas']) then
      begin
        C.Ruta := F;
        C.Orden := I;
        FCandidatas.Add(C);
      end;
    end;
  end;
end;

function TGenerador.LeeFuente(const ARuta: string): string;
begin
  try
    // las fuentes de los componentes viven en la biblioteca del IDE (su
    // Library Search Path), no en la jaula: por la puerta con los lugares
    // del motor (medida M1: se leian sin puerta)
    Result := LeeTexto(ARuta, LUGARES_DEL_MOTOR);
  except
    Result := ''; // un fichero que no se deja leer es como si no estuviera
  end;
end;

{ El texto de un $I: junto a la unidad que lo pide, y si no, en cualquiera
  de las carpetas (con '.inc' detras si no lleva extension). Leido una vez:
  jvcl.inc lo piden 646 unidades. }
function TGenerador.TextoDeInclude(const ANombre, ADir: string): string;
var
  Candidatos: TArray<string>;
  Ruta, Clave: string;
begin
  Result := '';
  // lo ya buscado desde esa carpeta: jedi\jedi.inc lo piden cientos de
  // unidades, y cada busqueda son decenas de FileExists
  Clave := ClaveDeRuta(ADir) + '|' + ClaveDeRuta(ANombre);
  if FIncluidos.TryGetValue(Clave, Result) then
    Exit;
  try
    // una completa o a medias ("\x", "X:y"), por EL resolutor desde la
    // carpeta de la unidad: se miraban en la unidad del PROCESO
    if TPath.IsPathRooted(ANombre) then
      Candidatos := [RutaDesde(ADir, ANombre), RutaDesde(ADir, ANombre + '.inc')]
    else
    begin
      Candidatos := [TPath.Combine(ADir, ANombre), TPath.Combine(ADir, ANombre + '.inc')];
      // con subcarpeta ({$I jedi\jedi.inc}, el de JVCL), tambien desde cada
      // carpeta, como el compilador: sin el, jvcl.inc dejaba unidades enteras
      // en blanco (TJvZlibMultiple; revision de la 1.12.0). Esa busqueda no
      // depende de quien la pide: una vez por nombre
      if ExtractFilePath(ANombre) <> '' then
      begin
        if not FEnCarpetas.TryGetValue(ClaveDeRuta(ANombre), Ruta) then
        begin
          Ruta := '';
          for var C in FCarpetas do
            for var X in [TPath.Combine(C, ANombre), TPath.Combine(C, ANombre + '.inc')] do
              if (Ruta = '') and FileExists(X) then
                Ruta := X;
          FEnCarpetas.Add(ClaveDeRuta(ANombre), Ruta);
        end;
        if Ruta <> '' then
          Candidatos := Candidatos + [Ruta];
      end;
    end;
    if FFicheros.TryGetValue(ClaveDeRuta(ExtractFileName(ANombre)), Ruta) then
      Candidatos := Candidatos + [Ruta];
    if FFicheros.TryGetValue(ClaveDeRuta(ExtractFileName(ANombre) + '.inc'), Ruta) then
      Candidatos := Candidatos + [Ruta];
    for var C in Candidatos do
    begin
      if FTextos.TryGetValue(ClaveDeRuta(C), Result) then
        Break;
      if FileExists(C) then
      begin
        Result := LeeFuente(C);
        FTextos.Add(ClaveDeRuta(C), Result);
        Break;
      end;
    end;
  except
    Result := ''; // un nombre imposible ("<>|...): como si no estuviera
  end;
  FIncluidos.AddOrSetValue(Clave, Result);
end;

{ Las constantes simples del interface de System (RTLVersion131 = True...):
  lo que pregunta Declared() en un IF. CompilerVersion no: en el fuente vale
  0.0 y la pone el compilador. }
procedure TGenerador.LeeConstantesDeSystem;
var
  Ruta, Act: string;
  Sim: TSimbolosPascal;
  U: TUnidadPas;
  V: Double;
begin
  if not FFicheros.TryGetValue(ClaveDeRuta('System.pas'), Ruta) then
    Exit;
  Sim := FBase.Copia;
  try
    Act := TextoActivo(LeeFuente(Ruta), Sim,
      function(const N: string): string
      begin
        Result := TextoDeInclude(N, ExtractFilePath(Ruta));
      end);
  finally
    Sim.Free;
  end;
  U := LeeUnidadPascal(Act);
  try
    for var C in U.Constantes do
    begin
      if SameText(C.Key, 'CompilerVersion') then
        Continue;
      if SameText(C.Value, 'True') then
        FBase.PonConstante(C.Key, 1)
      else if SameText(C.Value, 'False') then
        FBase.PonConstante(C.Key, 0)
      else if TryStrToFloat(C.Value, V, TFormatSettings.Invariant) then
        FBase.PonConstante(C.Key, V);
    end;
  finally
    U.Free;
  end;
end;

procedure TGenerador.LeeUnidades;
var
  Txt, Act, Dir: string;
  Sim: TSimbolosPascal;
  Decl: TUnidadPas;
  U: TUnidadLeida;
begin
  for var C in FCandidatas do
  begin
    if GCerrando then
      Abort;
    Txt := LeeFuente(C.Ruta);
    if Txt = '' then
      Continue;
    Dir := ExtractFilePath(C.Ruta);
    Sim := FBase.Copia; // cada unidad empieza con los simbolos del proyecto
    try
      try
        Act := TextoActivo(Txt, Sim,
          function(const N: string): string
          begin
            Result := TextoDeInclude(N, Dir);
          end);
      except
        // un include con un nombre imposible, una expresion rara: esa unidad
        // no, pero la tabla si (revision de la 1.12.0: tumbaba la generacion)
        Continue;
      end;
    finally
      Sim.Free;
    end;
    try
      Decl := LeeUnidadPascal(Act);
    except
      Continue; // lo que no se sabe leer no tumba la tabla
    end;
    if (Decl.Nombre = '') or FUnidades.ContainsKey(ClaveDeIdentificador(Decl.Nombre)) then
    begin
      Decl.Free;
      Continue;
    end;
    U := TUnidadLeida.Create;
    U.Clave := ClaveDeIdentificador(Decl.Nombre);
    U.Ruta := C.Ruta;
    U.Orden := C.Orden;
    if RutaDentroDe(FRaizBds, C.Ruta) then // EL juez de rutas (H1 de la 1.23)
      U.Prioridad := 0
    else
      U.Prioridad := 1;
    U.Decl := Decl;
    FUnidades.Add(U.Clave, U);
    // el SetName de sus clases: si con el el Text sigue al nombre (lo que
    // escribe el insert de delphi_designer, 1.17.0)
    if ContainsText(Act, 'SetName') then
      U.SetNames := SetNamesDeUnidad(Act, Decl);
    // y el ControlStyle de sus constructores: quien recibe controles en el
    // disenador, y csSetCaption (revision de la 1.17.0)
    if ContainsText(Act, 'ControlStyle') then
      U.Estilos := EstilosDeUnidad(Act, Decl);
    // y la presentacion estilada que registra al ejecutar (hecho U, V69)
    if ContainsText(Act, 'TPresentationProxyFactory') then
      U.Presenta := PresentacionesEstiladas(Act);
    // lo que guarda por codigo (Filer.DefineProperty): otra pasada que deja
    // las cadenas, solo en las que lo nombran (unas cien de 4.000). Se
    // pregunta al texto ACTIVO, con sus includes y sin comentarios, como lo
    // que se lee despues: con el crudo, un DefineProperties o un Register de
    // un .inc no se veia (lote 5 del censo de jueces; V17 de la 1.23)
    if ContainsText(Act, 'DefineProperty') or ContainsText(Act, 'DefineBinaryProperty') or
       ContainsText(Act, 'RegisterComponents') or ContainsText(Act, 'RegisterNoIcon') or
       ContainsText(Act, 'RegisterClass') or ContainsText(Act, 'RegisterFmxClasses') or
       ContainsText(Act, 'RegisterIntegerConsts') or ContainsText(Act, 'IdentToInt') then
    begin
      Sim := FBase.Copia;
      try
        try
          var ConCadenas := TextoActivo(Txt, Sim,
            function(const N: string): string
            begin
              Result := TextoDeInclude(N, Dir);
            end, True);
          U.Definidas := DefinidasDeUnidad(ConCadenas, Decl);
          // y lo que registra en la paleta (quien se queda un nombre)
          U.Registra := RegistradosEnPaleta(ConCadenas);
          // y lo que registra al ejecutar (hecho R: TReader lo crea sin campo)
          U.RegistraEjecucion := RegistradasAlEjecutar(ConCadenas);
          // y las constantes con nombre de sus tipos enteros (hecho I)
          if ContainsText(Act, 'RegisterIntegerConsts') or ContainsText(Act, 'IdentToInt') then
            U.Constantes := ConstantesDeUnidad(ConCadenas, Decl);
        except
          U.Definidas := nil; // lo que no se sabe leer no tumba la tabla
          U.Registra := nil;
          U.RegistraEjecucion := nil;
          U.Constantes := nil;
        end;
      finally
        Sim.Free;
      end;
    end;
  end;
end;

{ El nombre de unidad de un uses, resuelto contra las que se leyeron: el
  exacto; si no, con los prefijos del compilador (DEFAULT_NAMESPACES:
  'Classes' es System.Classes); si no, la unica que acaba en '.Nombre', y
  entre varias la de Vcl (un nombre sin prefijo es de antes de FMX). '' si
  no esta. }
function TGenerador.ResuelveUnidad(const ANombre: string): string;
var
  L: string;
begin
  L := ClaveDeIdentificador(ANombre);
  if FUnidades.ContainsKey(L) then
    Exit(L);
  // lo ya resuelto (los nombres con punto la preguntan mucho, y abajo se
  // recorren todas las unidades)
  if FResueltas.TryGetValue(L, Result) then
    Exit;
  Result := ResuelveUnidadSinCache(L);
  FResueltas.Add(L, Result);
end;

function TGenerador.ResuelveUnidadSinCache(const L: string): string;
var
  Sufijo: string;
  Vistas: TList<string>;
begin
  for var NS in DEFAULT_NAMESPACES.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    if FUnidades.ContainsKey(ClaveDeIdentificador(NS) + '.' + L) then
      Exit(ClaveDeIdentificador(NS) + '.' + L);
  Result := '';
  Sufijo := '.' + L;
  Vistas := TList<string>.Create;
  try
    for var K in FUnidades.Keys do
      if K.EndsWith(Sufijo) then
        Vistas.Add(K);
    if Vistas.Count = 0 then
      Exit;
    Vistas.Sort;
    Result := Vistas[0];
    for var K in Vistas do
      if K.StartsWith('vcl.') then
        Exit(K);
  finally
    Vistas.Free;
  end;
end;

procedure TGenerador.Prepara;
var
  K: string;

  { TFoo y TFoo<A, B> son dos tipos en la misma unidad: el generico va con
    su aridad ('tfoo`2'), y con el nombre solo si no lo tiene ya uno que no
    es generico (REST.Backend.BindSource: el generico desciende del que no
    lo es, y por el nombre se encontraba a si mismo; revision de la 1.12.0) }
  procedure Pon(ADic: TDictionary<string, TTipoPas>; const AClave: string; T: TTipoPas);
  var
    Otro: TTipoPas;
  begin
    if T.Aridad > 0 then
    begin
      ADic.AddOrSetValue(ConSuAridad(AClave, T.Aridad), T);
      if not ADic.TryGetValue(AClave, Otro) then
        ADic.Add(AClave, T);
    end
    else
      ADic.AddOrSetValue(AClave, T);
  end;

begin
  for var U in FUnidades.Values do
  begin
    for var T in U.Decl.Tipos do
    begin
      FDueno.AddOrSetValue(T, U);
      if T.Contenedor <> '' then
        Pon(U.Anidados, ClaveDeIdentificador(T.NombreCompleto), T)
      else if T.EnImplementation then
        Pon(U.TiposImpl, ClaveDeIdentificador(T.Nombre), T)
      else
        Pon(U.TiposI, ClaveDeIdentificador(T.Nombre), T);
    end;
    SetLength(U.UsesI, Length(U.Decl.UsesInterface));
    for var I := 0 to High(U.Decl.UsesInterface) do
      U.UsesI[I] := ResuelveUnidad(U.Decl.UsesInterface[I]);
    SetLength(U.UsesImpl, Length(U.Decl.UsesImplementation));
    for var I := 0 to High(U.Decl.UsesImplementation) do
      U.UsesImpl[I] := ResuelveUnidad(U.Decl.UsesImplementation[I]);
    // donde se busca lo que no declara, en el orden del compilador: los uses
    // del implementation (desde alli), los del interface, del ultimo al
    // primero (el ultimo gana), y System. Lo leen ResuelveTipo y
    // ValorDeConstante: un orden, una casa
    U.Usadas[False] := nil;
    for var I := High(U.UsesI) downto 0 do
      U.Usadas[False] := U.Usadas[False] + [U.UsesI[I]];
    if U.Clave <> ClaveDeIdentificador(UNIDAD_IMPLICITA) then
      U.Usadas[False] := U.Usadas[False] + [ClaveDeIdentificador(UNIDAD_IMPLICITA)];
    U.Usadas[True] := nil;
    for var I := High(U.UsesImpl) downto 0 do
      U.Usadas[True] := U.Usadas[True] + [U.UsesImpl[I]];
    U.Usadas[True] := U.Usadas[True] + U.Usadas[False];
  end;
  // los miembros de los enumerados, para los subrangos de enumerado
  // (TBorderStyle = bsNone..bsSingle): primero los de la instalacion
  for var Pase := 0 to 1 do
    for var U in FUnidades.Values do
      if U.Prioridad = Pase then
        for var T in U.TiposI.Values do
          if T.Clase = ctEnumerado then
            for var M in T.Miembros do
            begin
              K := ClaveDeIdentificador(M);
              if not FMiembro.ContainsKey(K) then
                FMiembro.Add(K, T);
            end;
end;

class function TGenerador.ConSuAridad(const ANombre: string; AAridad: Integer): string;
begin
  Result := ANombre + '`' + IntToStr(AAridad);
end;

function TGenerador.ContextoDelDestino(AAlias: TTipoPas): TTipoPas;
begin
  if MismoIdentificador(UltimoTrozo(AAlias.Base), AAlias.Nombre) then
    Result := nil
  else
    Result := ContenedorDe(AAlias);
end;

function TGenerador.ContenedorDe(ATipo: TTipoPas): TTipoPas;
var
  U: TUnidadLeida;
begin
  Result := nil;
  if (ATipo = nil) or (ATipo.Contenedor = '') or not FDueno.TryGetValue(ATipo, U) then
    Exit;
  if ATipo.Contenedor.Contains('.') then
    U.Anidados.TryGetValue(ClaveDeIdentificador(ATipo.Contenedor), Result)
  else if not (ATipo.EnImplementation and
               U.TiposImpl.TryGetValue(ClaveDeIdentificador(ATipo.Contenedor), Result)) then
    U.TiposI.TryGetValue(ClaveDeIdentificador(ATipo.Contenedor), Result);
end;

// Un tipo anidado en AClase o en uno de sus ancestros
function TGenerador.AnidadoEn(AClase: TTipoPas; const ANombre: string;
  out ADonde: TUnidadLeida): TTipoPas;
var
  U: TUnidadLeida;
begin
  Result := nil;
  ADonde := nil;
  for var X in Cadena(AClase) do
    if FDueno.TryGetValue(X, U) and
       U.Anidados.TryGetValue(ClaveDeIdentificador(X.NombreCompleto + '.' + ANombre), Result) then
    begin
      ADonde := U;
      Exit;
    end;
end;

{ Que tipo es ANombre escrito en AUnidad: dentro de AContexto (la clase
  donde se escribe: sus anidados y los de sus ancestros, y los de las que
  la contienen), en el implementation de la unidad si la referencia esta
  alli (AEnImpl), en su interface, en sus uses del ultimo al primero (el
  ultimo gana, como en el compilador) y en System. Con puntos:
  Unidad.Tipo o Clase.Anidado. nil si no se encuentra. }
function TGenerador.ResuelveTipo(const ANombre: string; AUnidad: TUnidadLeida;
  AContexto: TTipoPas; AEnImpl: Boolean; out ADonde: TUnidadLeida): TTipoPas;
var
  L, Pre, Resto: string;
  K: Integer;
  C: TTipoPas;
  UX: TUnidadLeida;

  function EnUnidad(const AClave: string): Boolean;
  var
    UU: TUnidadLeida;
  begin
    Result := (AClave <> '') and FUnidades.TryGetValue(AClave, UU) and
      UU.TiposI.TryGetValue(L, C);
    if Result then
      ADonde := UU;
  end;

begin
  Result := nil;
  ADonde := nil;
  if (ANombre = '') or (AUnidad = nil) then
    Exit;
  L := ClaveDeIdentificador(ANombre);
  if L.Contains('.') then
  begin
    // Unidad.Tipo (o Unidad.Clase.Anidado): el prefijo mas largo que es una unidad
    K := L.LastIndexOf('.');
    while K > 0 do
    begin
      Pre := L.Substring(0, K);
      Resto := L.Substring(K + 1);
      // la unidad, tambien sin su namespace (StdCtrls.TEdit es
      // Vcl.StdCtrls.TEdit), como en un uses
      if not FUnidades.ContainsKey(Pre) and (ResuelveUnidad(Pre) <> '') then
        Pre := ResuelveUnidad(Pre);
      if FUnidades.TryGetValue(Pre, UX) then
      begin
        if (not Resto.Contains('.') and UX.TiposI.TryGetValue(Resto, Result)) or
           UX.Anidados.TryGetValue(Resto, Result) then
        begin
          ADonde := UX;
          Exit;
        end;
      end;
      K := L.LastIndexOf('.', K - 1);
    end;
    // Clase.Anidado (o Record.Anidado): la clase en este alcance, y el
    // anidado en ella
    K := L.IndexOf('.');
    C := ResuelveTipo(ANombre.Substring(0, K), AUnidad, AContexto, AEnImpl, UX);
    if (C <> nil) and ((C.Clase = ctClase) or (C.Clase = ctRegistro)) then
      Result := AnidadoEn(C, L.Substring(K + 1), ADonde);
    Exit;
  end;
  // los anidados PROPIOS de la clase donde se escribe y de las que la
  // contienen...
  C := AContexto;
  while C <> nil do
  begin
    if FDueno.TryGetValue(C, UX) and
       UX.Anidados.TryGetValue(ClaveDeIdentificador(C.NombreCompleto) + '.' + L, Result) then
    begin
      ADonde := UX;
      Exit;
    end;
    C := ContenedorDe(C);
  end;
  // ...despues los tipos de la unidad, y solo despues los anidados de los
  // ancestros: TBitBtn.Style es el TButtonStyle de Vcl.Buttons y no el
  // TCustomButton.TButtonStyle (publico) que hereda - lo dice la RTTI
  if AEnImpl and AUnidad.TiposImpl.TryGetValue(L, Result) then
  begin
    ADonde := AUnidad;
    Exit;
  end;
  if AUnidad.TiposI.TryGetValue(L, Result) then
  begin
    ADonde := AUnidad;
    Exit;
  end;
  C := AContexto;
  while C <> nil do
  begin
    Result := AnidadoEn(C, L, ADonde);
    if Result <> nil then
      Exit;
    C := ContenedorDe(C);
  end;
  // y en las que usa, en el orden del compilador (Usadas)
  for var Clave in AUnidad.Usadas[AEnImpl] do
    if EnUnidad(Clave) then
      Exit(C);
  Result := nil;
end;

{ La clase y sus ancestros, del hijo al ultimo que se encuentra. Una
  marca mientras se calcula: un ciclo (o un anidado que se mira a si mismo
  desde su ancestro) no cuelga. }
function TGenerador.Cadena(AClase: TTipoPas): TArray<TTipoPas>;
var
  Lista: TList<TTipoPas>;
  X, A: TTipoPas;
  UX, UA: TUnidadLeida;
begin
  if FCadenas.TryGetValue(AClase, Result) then
    Exit;
  FCadenas.Add(AClase, [AClase]);
  Lista := TList<TTipoPas>.Create;
  try
    Lista.Add(AClase);
    X := AClase;
    while (X.Ancestro <> '') and (Lista.Count < 64) and FDueno.TryGetValue(X, UX) do
    begin
      // un ancestro generico, por su aridad (TFoo<A, B> no es TFoo)
      A := nil;
      if X.AncestroAridad > 0 then
        A := ResuelveTipo(ConSuAridad(X.Ancestro, X.AncestroAridad), UX,
          ContenedorDe(X), X.EnImplementation, UA);
      if A = nil then
        A := ResuelveTipo(X.Ancestro, UX, ContenedorDe(X), X.EnImplementation, UA);
      // un ancestro que es un ALIAS de clase es su destino (JVCL:
      // TJvGraphicControl = TJvExGraphicControl; con el alias la cadena se
      // cortaba y faltaban 232 clases: revision de la 1.12.0)
      var Saltos := 0;
      var UB: TUnidadLeida;
      while (A <> nil) and (A.Clase = ctAlias) and (Saltos < 8) and
            FDueno.TryGetValue(A, UB) do
      begin
        // el que se llama como su destino se busca fuera (como en Clasifica)
        A := ResuelveTipo(A.Base, UB, ContextoDelDestino(A), A.EnImplementation, UA);
        Inc(Saltos);
      end;
      if (A = nil) or (A.Clase <> ctClase) or Lista.Contains(A) then
        Break;
      Lista.Add(A);
      X := A;
    end;
    Result := Lista.ToArray;
    FCadenas[AClase] := Result;
  finally
    Lista.Free;
  end;
end;

// Desciende de System.Classes.TPersistent: puede ir en un form, y su
// visibilidad por defecto es published ($M+)
function TGenerador.EsPersistente(const ACadena: TArray<TTipoPas>): Boolean;
var
  U: TUnidadLeida;
begin
  for var X in ACadena do
    if SameText(X.Nombre, 'TPersistent') and FDueno.TryGetValue(X, U) and
       (U.Clave = 'system.classes') then
      Exit(True);
  Result := False;
end;

function Info(AKind: Char; const ANombre: string;
  const AMiembros: TArray<string> = nil): TInfoTipo;
begin
  Result.Kind := AKind;
  Result.Nombre := ANombre;
  Result.Miembros := AMiembros;
  Result.Unidad := '';
  Result.Base := '';
  Result.FirmaDeMetodo := '';
end;

// un tipo 'o' y su base: lo que es para TReader (integer, char, string...)
function InfoBase(const ANombre, ABase: string): TInfoTipo;
begin
  Result := Info('o', ANombre);
  Result.Base := ABase;
end;

{ Los tipos que pone el compilador (no estan declarados en System.pas) con
  el nombre que les da su informacion de tipo en la plataforma: un alias
  debil toma el de su destino (LongInt es Integer; NativeInt, Int64 con un
  puntero de 8 bytes e Integer con uno de 4). ATamanoNativo, el SizeOf de
  NativeInt de la tabla de simbolos de esa plataforma (Lsp.Preproceso, que
  decide que es Win64): se decidia aqui otra vez por el nombre (WHEN SEEN de
  F1 de la 1.29); 0, sin plataforma. }
function Intrinseco(const L: string; ATamanoNativo: Integer; out AInfo: TInfoTipo): Boolean;
begin
  Result := True;
  if (L = 'string') or (L = 'unicodestring') then
    AInfo := InfoBase('string', BASE_STRING)
  else if L = 'ansistring' then
    AInfo := InfoBase('AnsiString', BASE_STRING)
  else if L = 'widestring' then
    AInfo := InfoBase('WideString', BASE_STRING)
  else if L = 'shortstring' then
    AInfo := InfoBase('ShortString', BASE_STRING)
  else if (L = 'char') or (L = 'widechar') then
    AInfo := InfoBase('Char', BASE_CHAR)
  else if L = 'ansichar' then
    AInfo := InfoBase('AnsiChar', BASE_CHAR)
  else if (L = 'integer') or (L = 'longint') then
    AInfo := InfoBase('Integer', BASE_INTEGER)
  else if (L = 'cardinal') or (L = 'longword') then
    AInfo := InfoBase('Cardinal', BASE_INTEGER)
  else if L = 'shortint' then
    AInfo := InfoBase('ShortInt', BASE_INTEGER)
  else if L = 'smallint' then
    AInfo := InfoBase('SmallInt', BASE_INTEGER)
  else if L = 'byte' then
    AInfo := InfoBase('Byte', BASE_INTEGER)
  else if L = 'word' then
    AInfo := InfoBase('Word', BASE_INTEGER)
  else if (L = 'nativeint') and (ATamanoNativo <> 8) then
    AInfo := InfoBase('Integer', BASE_INTEGER)
  else if (L = 'nativeuint') and (ATamanoNativo <> 8) then
    AInfo := InfoBase('Cardinal', BASE_INTEGER)
  else if (L = 'int64') or (L = 'nativeint') then
    AInfo := InfoBase('Int64', BASE_INT64)
  else if (L = 'uint64') or (L = 'nativeuint') then
    AInfo := InfoBase('UInt64', BASE_INT64)
  else if L = 'single' then
    AInfo := InfoBase('Single', BASE_SINGLE) // se escribe redondeado a Single (FlotanteDeForm)
  else if (L = 'double') or (L = 'real') then
    AInfo := InfoBase('Double', BASE_FLOAT)
  else if L = 'extended' then
    AInfo := InfoBase('Extended', BASE_FLOAT)
  else if L = 'currency' then
    AInfo := InfoBase('Currency', BASE_FLOAT)
  else if L = 'comp' then
    AInfo := InfoBase('Comp', BASE_FLOAT)
  else if L = 'variant' then
    AInfo := InfoBase('Variant', BASE_VARIANT)
  else if L = 'olevariant' then
    AInfo := InfoBase('OleVariant', BASE_VARIANT)
  else if L = 'pointer' then
    AInfo := Info('o', 'Pointer')
  else if L = 'boolean' then
    AInfo := Info('e', 'Boolean', ['False', 'True'])
  // los booleanos de otro tamano son enumerados para la RTTI, como Boolean
  else if L = 'bytebool' then
    AInfo := Info('e', 'ByteBool', ['False', 'True'])
  else if L = 'wordbool' then
    AInfo := Info('e', 'WordBool', ['False', 'True'])
  else if L = 'longbool' then
    AInfo := Info('e', 'LongBool', ['False', 'True'])
  else
    Result := False;
end;

function TipoIntrinseco(const ANombre: string; out AKind: Char; out AId, ABase: string;
  out AMiembros: TArray<string>): Boolean;
var
  L: string;
  I: TInfoTipo;
begin
  AKind := '?';
  AId := '';
  ABase := '';
  AMiembros := nil;
  L := ClaveDeIdentificador(ANombre);
  Result := (L <> 'nativeint') and (L <> 'nativeuint') and Intrinseco(L, 0, I);
  if not Result then
    Exit;
  AKind := I.Kind;
  AId := I.Nombre;
  ABase := I.Base;
  AMiembros := I.Miembros;
end;

{ Los dos limites de un subrango (o de la base de un conjunto escrita como
  uno, set of 1..10: la lleva entera en Base) }
procedure LimitesDeSubrango(ATipo: TTipoPas; out ABajo, AAlto: string);
begin
  if ATipo.Base.Contains('..') then
  begin
    ABajo := Trim(ATipo.Base.Substring(0, ATipo.Base.IndexOf('..')));
    AAlto := Trim(ATipo.Base.Substring(ATipo.Base.IndexOf('..') + 2));
  end
  else
  begin
    ABajo := Trim(ATipo.Base);
    AAlto := Trim(ATipo.Alto);
  end;
end;

{ Los miembros del enumerado de la base de un conjunto (o de un subrango
  de enumerado): los de su enumerado en linea, los de su base resuelta, o
  los que van de un miembro a otro. }
function TGenerador.MiembrosDeBase(ATipo: TTipoPas; AUnidad: TUnidadLeida;
  AProf: Integer): TArray<string>;
var
  Bajo, Alto: string;
  E: TTipoPas;
  I, J: Integer;
begin
  Result := nil;
  if Length(ATipo.Miembros) > 0 then
    Exit(ATipo.Miembros);
  if ATipo.Base.Contains('..') or (ATipo.Clase = ctSubrango) then
    LimitesDeSubrango(ATipo, Bajo, Alto)
  else
  begin
    Result := Clasifica(ATipo.Base, AUnidad, ContenedorDe(ATipo),
      ATipo.EnImplementation, AProf + 1).Miembros;
    Exit;
  end;
  if not FMiembro.TryGetValue(ClaveDeIdentificador(UltimoTrozo(Bajo)), E) then
    Exit;
  I := -1;
  J := -1;
  for var K := 0 to High(E.Miembros) do
  begin
    if MismoIdentificador(E.Miembros[K], UltimoTrozo(Bajo)) then
      I := K;
    if MismoIdentificador(E.Miembros[K], UltimoTrozo(Alto)) then
      J := K;
  end;
  if (I >= 0) and (J >= I) then
    Result := Copy(E.Miembros, I, J - I + 1);
end;

{ El valor de la constante ANombre escrita en AUnidad, buscada como un tipo
  (ResuelveTipo): en la unidad y en las que usa (Usadas) o, con puntos, en
  la unidad que la nombra (Unidad.Constante); ADonde, la que la declara. Las
  del interface, las que guarda el lector (TUnidadPas.Constantes). }
function TGenerador.ValorDeConstante(const ANombre: string; AUnidad: TUnidadLeida;
  AEnImpl: Boolean; out AValor: string; out ADonde: TUnidadLeida): Boolean;
var
  L: string;
  K: Integer;
begin
  AValor := '';
  ADonde := nil;
  if AUnidad = nil then
    Exit(False);
  L := ClaveDeIdentificador(ANombre);
  K := L.LastIndexOf('.');
  if K > 0 then
  begin
    Result := FUnidades.TryGetValue(ResuelveUnidad(L.Substring(0, K)), ADonde) and
      ADonde.Decl.Constantes.TryGetValue(L.Substring(K + 1), AValor);
    if not Result then
      ADonde := nil;
    Exit;
  end;
  if AUnidad.Decl.Constantes.TryGetValue(L, AValor) then
  begin
    ADonde := AUnidad;
    Exit(True);
  end;
  for var Clave in AUnidad.Usadas[AEnImpl] do
    if FUnidades.TryGetValue(Clave, ADonde) and ADonde.Decl.Constantes.TryGetValue(L, AValor) then
      Exit(True);
  ADonde := nil;
  Result := False;
end;

{ La base de un subrango por uno de sus limites, ALimite, escrito en
  AUnidad: 'integer' si es un numero - un literal; uno con signo, que solo
  va delante de un numero (THelpContext = -MaxInt..MaxInt); Low(T) o High(T)
  de un entero -, 'char' si es un caracter (el texto activo deja las cadenas
  en blanco: 'a'..'z' llega con el limite vacio) y, si es una constante con
  nombre, lo que diga su valor en la unidad que la declara (TWidth =
  ColumnHeaderWidth..MaxInt, de Vcl.ComCtrls: ColumnHeaderWidth =
  LVSCW_AUTOSIZE_USEHEADER, y esa -2 en Winapi.CommCtrl). '' si no se sabe:
  nada se adivina, y un enumerado lo dicen sus miembros (MiembrosDeBase). }
function TGenerador.BaseDeLimite(const ALimite: string; AUnidad: TUnidadLeida;
  AContexto: TTipoPas; AEnImpl: Boolean; AProf: Integer): string;
var
  Valor: string;
  Donde: TUnidadLeida;
  Limite: TMatch;
begin
  Result := '';
  if AProf > 16 then
    Exit;
  if TRegEx.IsMatch(ALimite, '^(?:[-+]|\$[0-9A-Fa-f]|\d)') then
    Exit(BASE_INTEGER);
  if (ALimite = '') or ALimite.StartsWith('#') or ALimite.StartsWith('''') then
    Exit(BASE_CHAR);
  // Low(T)..High(T) (TModalResult = Low(Integer)..High(Integer),
  // System.UITypes): la base la dice T, preguntada al MISMO clasificador. Sin
  // ella el tipo quedaba sin base y set y lint dejaban pasar "mrOK", que el
  // cargador rechaza (Hermes, 15-oct-2026: DSGN-114 en el preview, el form no
  // abre)
  Limite := TRegEx.Match(ALimite, '^(?i:low|high)\s*\(\s*(' + PATRON_IDENT + ')\s*\)\s*$');
  if Limite.Success then
  begin
    if Clasifica(Limite.Groups[1].Value, AUnidad, AContexto, AEnImpl, AProf + 1).Base = BASE_INTEGER then
      Result := BASE_INTEGER;
  end
  else if TRegEx.IsMatch(ALimite, '^' + PATRON_IDENT + '(?:\.' + PATRON_IDENT + ')*$') and
          ValorDeConstante(ALimite, AUnidad, AEnImpl, Valor, Donde) then
    Result := BaseDeLimite(Valor, Donde, nil, False, AProf + 1);
end;

{ Que es un tipo escrito como ATexto, como lo diria su informacion de
  tipo: la clase de tipo (c clase, e enumerado, s conjunto, m metodo, o
  lo demas) y su nombre. Un alias debil es su destino; uno fuerte ('type
  X') conserva su nombre. Lo que no se encuentra se queda con su nombre y
  'o'. }
function TGenerador.Clasifica(const ATexto: string; AUnidad: TUnidadLeida;
  AContexto: TTipoPas; AEnImpl: Boolean; AProf: Integer): TInfoTipo;
var
  T: TTipoPas;
  UT: TUnidadLeida;
  Destino: TInfoTipo;
begin
  if (ATexto = '') or (AProf > 16) then
    Exit(Info('?', '?'));
  if not ATexto.Contains('.') and Intrinseco(ClaveDeIdentificador(ATexto), FBase.Tamano('NativeInt'), Result) then
    Exit;
  T := ResuelveTipo(ATexto, AUnidad, AContexto, AEnImpl, UT);
  if T = nil then
  begin
    if Intrinseco(ClaveDeIdentificador(UltimoTrozo(ATexto)), FBase.Tamano('NativeInt'), Result) then
      Exit;
    // un tipo que el fuente no deja leer (su unidad no esta en las rutas: el
    // TUniConnection de UniDAC) es '?', no 'o': con 'o' el lint decia que no
    // tiene subpropiedades, y lo que no se sabe se calla (revision)
    Exit(Info('?', UltimoTrozo(ATexto)));
  end;
  // el nombre de la informacion de tipo de un anidado lleva su clase
  // (TCustomButton.TButtonStyle): medido en las tablas de la RTTI
  case T.Clase of
    ctClase:
      Result := Info('c', T.NombreCompleto);
    ctEnumerado:
      Result := Info('e', T.NombreCompleto, T.Miembros);
    ctConjunto:
      Result := Info('s', T.NombreCompleto, MiembrosDeBase(T, UT, AProf));
    ctSubrango:
      begin
        Result := Info('o', T.NombreCompleto);
        Result.Miembros := MiembrosDeBase(T, UT, AProf);
        if Length(Result.Miembros) > 0 then
          Result.Kind := 'e'
        else
        begin
          // uno de numeros (TColor, TCursor) es un entero, uno de
          // caracteres un caracter: lo dice cualquiera de sus dos limites
          var Bajo, Alto: string;
          LimitesDeSubrango(T, Bajo, Alto);
          Result.Base := BaseDeLimite(Bajo, UT, ContenedorDe(T), T.EnImplementation, AProf);
          if Result.Base = '' then
            Result.Base := BaseDeLimite(Alto, UT, ContenedorDe(T), T.EnImplementation, AProf);
        end;
      end;
    ctAlias:
      begin
        // un anidado que se llama como su destino (TTouchInterceptingLayout.
        // TOverlayMode = TOverlayMode, el global): el destino se busca fuera
        // de la clase, o se encontraria a si mismo
        Destino := Clasifica(T.Base, UT, ContextoDelDestino(T), T.EnImplementation, AProf + 1);
        if T.Fuerte then
        begin
          // un tipo nuevo con lo del destino: su clase y sus miembros, su nombre
          Result := Destino;
          Result.Nombre := T.NombreCompleto;
          if Result.Kind = '?' then
            Result.Kind := 'o';
        end
        else
          Result := Destino;
      end;
    ctMetodo:
      begin
        Result := Info('m', T.NombreCompleto);
        Result.FirmaDeMetodo := T.Firma;
      end;
  else
    Result := Info('o', T.NombreCompleto);
  end;
  // la unidad de su identidad (IdDeTipo); un alias debil es su destino, con
  // la suya
  if ((T.Clase <> ctAlias) or T.Fuerte) and (UT <> nil) and (UT.Decl <> nil) then
    Result.Unidad := UT.Decl.Nombre;
end;

// Una raiz: un form, un frame o un modulo de datos (nunca va anidada en un form)
function TGenerador.EsRaiz(const ACadena: TArray<TTipoPas>): Boolean;
var
  U: TUnidadLeida;
begin
  for var X in ACadena do
    if MatchText(X.Nombre, ['TCustomForm', 'TCommonCustomForm', 'TCustomFrame', 'TFrame',
         'TDataModule']) and FDueno.TryGetValue(X, U) and
       MatchText(U.Clave, ['vcl.forms', 'fmx.forms', 'system.classes']) then
      Exit(True);
  Result := False;
end;

// Las clases que alguna unidad registra en la paleta, resueltas con el
// alcance de esa unidad (su uses dice de cual de los homonimos es)
// dos registros del mismo tipo: '*' si alguno lo es; si no, los nombres de los dos
function UneConstantes(const A, B: string): string;
var
  LA, LB, FA, FB: string;

begin
  if (A = '*') or (B = '*') then
    Exit('*');
  // una abierta (*a,b) deja abierta la union
  LA := A;
  LB := B;
  // las formas de una abierta van detras de su separador (SeparaFormas)
  SeparaFormas(LA, FA);
  SeparaFormas(LB, FB);
  if LA.StartsWith('*') then
    Delete(LA, 1, 1);
  if LB.StartsWith('*') then
    Delete(LB, 1, 1);
  Result := LA;
  for var N in LB.Split([',']) do
    if not (',' + LowerCase(Result) + ',').Contains(',' + LowerCase(N) + ',') then
      Result := Result + ',' + N;
  if A.StartsWith('*') or B.StartsWith('*') then
    Result := '*' + Result;
  // y las formas de las dos, cada una una vez
  for var F in FB.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    if not (FA + ';').Contains(';' + F + ';') then
      FA := FA + ';' + F;
  Result := Result + FA;
end;

{ Los nombres que acepta la funcion IdentTo AFuncion de AUnidad: los de su
  mapa, siguiendo las que solo llaman a otra (Vcl.Controls.IdentToCursor ->
  System.UIConsts.IdentToCursor); '*' si hace otra cosa o no se encuentra:
  cualquier identificador vale, no se adivina. }
function TGenerador.NombresDeConstantes(AUnidad: TUnidadLeida; const AFuncion: string;
  AProf: Integer): string;
var
  X: TUnidadLeida;
  Fn: string;
  Partes: TArray<string>;
begin
  Result := '*';
  if AProf > 4 then
    Exit;
  X := AUnidad;
  Fn := AFuncion;
  if Pos('.', Fn) > 0 then
  begin
    if not FUnidades.TryGetValue(ClaveDeIdentificador(Cualificador(Fn)), X) then
      Exit;
    Fn := UltimoTrozo(Fn);
  end;
  for var L in X.Constantes do
  begin
    Partes := L.Split([' ']);
    if (Length(Partes) < 3) or not MismoIdentificador(Partes[1], Fn) then
      Continue;
    if Partes[0] = 'L' then
      Exit(Partes[2]);
    if Partes[0] = 'D' then
      Exit(NombresDeConstantes(X, Partes[2], AProf + 1));
    if Partes[0] = 'A' then
      Exit('*' + Partes[2]);
  end;
end;

procedure TGenerador.ResuelveRegistradas;
var
  T: TTipoPas;
  UX: TUnidadLeida;
begin
  for var U in FUnidades.Values do
    for var N in U.Registra do
    begin
      T := ResuelveTipo(N, U, nil, True, UX);
      if (T <> nil) and (T.Clase = ctClase) then
        FRegistradas.AddOrSetValue(T, True);
    end;
end;

{ Las clases cuya presentacion estilada registra cada unidad (hecho U),
  resueltas desde la unidad que las registra, como las de la paleta }
procedure TGenerador.ResuelvePresentaciones;
var
  T: TTipoPas;
  UX: TUnidadLeida;
  L: TArray<string>;
begin
  for var U in FUnidades.Values do
    for var N in U.Presenta do
    begin
      T := ResuelveTipo(N, U, nil, True, UX);
      if (T = nil) or (T.Clase <> ctClase) then
        Continue;
      if not FPresentadas.TryGetValue(T, L) then
        L := nil;
      if not MatchText(U.Clave, L) then
        FPresentadas.AddOrSetValue(T, L + [U.Clave]);
    end;
end;

{ ADesde arrastra AUnidad: la usa, por su interface o por su implementation,
  ella o alguna de las que usa - lo que el compilador enlaza con ella -. Por
  clave; el cierre de cada unidad se calcula una vez }
function TGenerador.Arrastra(const ADesde, AUnidad: string): Boolean;
var
  Cierre: TDictionary<string, Boolean>;
  Pila: TStack<string>;
  U: TUnidadLeida;
begin
  if not FAlcance.TryGetValue(ADesde, Cierre) then
  begin
    Cierre := TDictionary<string, Boolean>.Create;
    FAlcance.Add(ADesde, Cierre);
    Pila := TStack<string>.Create;
    try
      Pila.Push(ADesde);
      while Pila.Count > 0 do
        if FUnidades.TryGetValue(Pila.Pop, U) then
          for var K in U.UsesI + U.UsesImpl do
            if (K <> '') and not Cierre.ContainsKey(K) then
            begin
              Cierre.Add(K, True);
              Pila.Push(K);
            end;
    finally
      Pila.Free;
    end;
  end;
  Result := Cierre.ContainsKey(AUnidad);
end;

{ Lo que lee un AYUDANTE ('~Ayudante Nombre', PropiedadesDefinidasPorCodigo)
  es de las clases que lo nombran en su DefineProperties ('>Clase Tipo'),
  con lo de los ayudantes de los que hereda (FMX: TText usa un
  TTextPropLoaderEx que anade Color a lo del TTextPropLoader de
  TTextControl). Con 'D *' a secas, Color valia en cualquier control FMX, y
  es justo el VCL-ismo que el lint esta para cazar. Lo que no nombra nadie,
  de alguna clase de su marco ('* Nombre'). }
procedure TGenerador.ResuelveAyudantes;
var
  Nombres: TObjectDictionary<string, TList<string>>; // ayudante -> lo que lee
  Padres: TObjectDictionary<string, TList<string>>;  // ayudante -> sus ayudantes ancestros
  Usados: TDictionary<string, Boolean>;
  L, LA: TList<string>;
  K: string;

  function ClaveDe(const AClase: string): string;
  begin
    Result := ClaveDeIdentificador(UltimoTrozo(AClase));
  end;

  procedure Usa(const AClave: string);
  var
    P: TList<string>;
  begin
    Usados.AddOrSetValue(AClave, True);
    if Padres.TryGetValue(AClave, P) then
      for var X in P do
        Usados.AddOrSetValue(X, True);
  end;

begin
  Nombres := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  Padres := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  Usados := TDictionary<string, Boolean>.Create;
  try
    for var U in FUnidades.Values do
      for var Def in U.Definidas do
        if Def.StartsWith('~') then
        begin
          K := ClaveDe(Def.Substring(1, Def.IndexOf(' ') - 1));
          if not Nombres.TryGetValue(K, L) then
          begin
            L := TList<string>.Create;
            Nombres.Add(K, L);
          end;
          if not L.Contains(Def.Substring(Def.IndexOf(' ') + 1)) then
            L.Add(Def.Substring(Def.IndexOf(' ') + 1));
        end;
    if Nombres.Count = 0 then
      Exit;
    // lo de los ayudantes de los que hereda cada uno
    for var U in FUnidades.Values do
      for var T in U.Decl.Tipos do
        if (T.Clase = ctClase) and Nombres.TryGetValue(ClaveDeIdentificador(T.Nombre), L) then
          for var A in Cadena(T) do
            if (A <> T) and Nombres.TryGetValue(ClaveDeIdentificador(A.Nombre), LA) and (LA <> L) then
            begin
              for var N in LA do
                if not L.Contains(N) then
                  L.Add(N);
              if not Padres.ContainsKey(ClaveDeIdentificador(T.Nombre)) then
                Padres.Add(ClaveDeIdentificador(T.Nombre), TList<string>.Create);
              Padres[ClaveDeIdentificador(T.Nombre)].Add(ClaveDeIdentificador(A.Nombre));
            end;
    // quien lo nombra en su DefineProperties se lo queda
    for var U in FUnidades.Values do
    begin
      var Nuevas: TArray<string> := nil;
      for var Def in U.Definidas do
        if Def.StartsWith('>') then
        begin
          K := ClaveDe(Def.Substring(Def.IndexOf(' ') + 1));
          if Nombres.TryGetValue(K, L) then
          begin
            Usa(K);
            for var N in L do
              Nuevas := Nuevas + [Def.Substring(1, Def.IndexOf(' ') - 1) + ' ' + N];
          end;
        end;
      U.Definidas := U.Definidas + Nuevas;
    end;
    // el que no nombra nadie: de alguna clase de su marco
    for var U in FUnidades.Values do
    begin
      var Nuevas: TArray<string> := nil;
      for var Def in U.Definidas do
        // ...menos un '*' (uno que no se lee): sin clase que lo nombre no vale
        // para nadie, o el lint lo aceptaria todo
        if Def.StartsWith('~') and (Def.Substring(Def.IndexOf(' ') + 1) <> '*') and
           not Usados.ContainsKey(ClaveDe(Def.Substring(1, Def.IndexOf(' ') - 1))) then
          Nuevas := Nuevas + ['* ' + Def.Substring(Def.IndexOf(' ') + 1)];
      U.Definidas := U.Definidas + Nuevas;
    end;
  finally
    Usados.Free;
    Padres.Free;
    Nombres.Free;
  end;
end;

// La identidad de una clase (IdDeTipo): con la unidad que la declara
function TGenerador.IdDeClase(ATipo: TTipoPas): string;
var
  U: TUnidadLeida;
begin
  if FDueno.TryGetValue(ATipo, U) then
    Result := IdDeTipo(U.Decl.Nombre, ATipo.NombreCompleto)
  else
    Result := ATipo.NombreCompleto;
end;

{ Que marco tiene una unidad: la de Vcl.* es VCL, la de FMX.* es FMX, y las
  demas lo heredan de lo que usan (su interface entera, y lo que nombra su
  implementation). Sin ninguno, de los dos (System.Classes, Data.DB...). }
function TGenerador.MarcosDe(AUnidad: TUnidadLeida): TMarcosDisenador;
var
  X: TUnidadLeida;
begin
  if AUnidad.MarcosEstado = 2 then
    Exit(AUnidad.Marcos);
  if AUnidad.MarcosEstado = 1 then
    Exit([]); // un ciclo de uses: lo de esta vuelta lo pone quien la empezo
  AUnidad.MarcosEstado := 1;
  Result := [];
  if StartsText('vcl.', AUnidad.Clave) then
    Result := [mdVcl]
  else if StartsText('fmx.', AUnidad.Clave) then
    Result := [mdFmx]
  else
  begin
    for var K in AUnidad.UsesI do
      if (K <> '') and FUnidades.TryGetValue(K, X) then
        Result := Result + MarcosDe(X);
    for var K in AUnidad.UsesImpl do
      if StartsText('vcl.', K) then
        Include(Result, mdVcl)
      else if StartsText('fmx.', K) then
        Include(Result, mdFmx);
  end;
  AUnidad.Marcos := Result;
  AUnidad.MarcosEstado := 2;
end;

type
  TRefTipo = record
    Tipo: string;
    Clase: TTipoPas;
  end;

{ Los hechos de una clase persistente: C, H y sus propiedades publicadas,
  heredadas incluidas, en el orden en que se declaran desde la raiz. Una
  redeclarada sin tipo (property Caption;) toma el de la declaracion mas
  cercana; una con indices no va nunca a un form, tampoco redeclarada. Los
  enumerados y los conjuntos que usa van a AEnums/ASets. }
function TGenerador.HechosDeClase(ATipo: TTipoPas; const ACadena: TArray<TTipoPas>;
  AEnums, ASets: TDictionary<string, TArray<string>>;
  ABases, AFirmas: TDictionary<string, string>): TArray<string>;
var
  Lineas, Orden: TList<string>;
  Pub: TDictionary<string, string>;
  TipoDe, PubTipo: TDictionary<string, TRefTipo>;
  ConIndices: TDictionary<string, Boolean>;
  Ref: TRefTipo;
  K, Padre, Id: string;
  C: TTipoPas;
  I: TInfoTipo;
  U: TUnidadLeida;
begin
  Lineas := TList<string>.Create;
  Orden := TList<string>.Create;
  Pub := TDictionary<string, string>.Create;
  TipoDe := TDictionary<string, TRefTipo>.Create;
  PubTipo := TDictionary<string, TRefTipo>.Create;
  ConIndices := TDictionary<string, Boolean>.Create;
  try
    // una clase anidada con su contenedor (TGridPanelLayout.TColumnCollection),
    // como la nombra la RTTI y como la escribe el tipo de una propiedad
    // ...con su unidad: su identidad (IdDeTipo), la de su padre tambien
    Lineas.Add('C ' + IdDeClase(ATipo));
    // el padre es el primer ancestro NO generico: los genericos no van a la
    // tabla, y por ellos la herencia se cortaba (TLocationSensor =
    // class(TSensor<...>): no llegaba a TComponent, que guarda Left y Top)
    Padre := 'TObject';
    for var N := 1 to High(ACadena) do
      if not ACadena[N].Generica then
      begin
        Padre := IdDeClase(ACadena[N]);
        Break;
      end;
    Lineas.Add('H ' + IdDeClase(ATipo) + ' ' + Padre);
    for var N := High(ACadena) downto 0 do
    begin
      C := ACadena[N];
      for var P in C.Propiedades do
      begin
        K := ClaveDeIdentificador(P.Nombre);
        // una declaracion con tipo es una propiedad NUEVA que tapa a la del
        // ancestro (TCustomColorListBox.Selected: TColor tapa a
        // TCustomListBox.Selected[Index]: Boolean); solo la redeclarada sin
        // tipo hereda los indices
        if P.Tipo <> '' then
        begin
          if P.ConIndices then
            ConIndices.AddOrSetValue(K, True)
          else
            ConIndices.Remove(K);
          Ref.Tipo := P.Tipo;
          Ref.Clase := C;
          TipoDe.AddOrSetValue(K, Ref);
        end;
        if P.DeClase then
          Continue;
        // la cadena es de una persistente: lo que va sin seccion es published.
        // Su tipo es el que tiene AL publicarse: una redeclaracion no
        // publicada de despues es otra propiedad (TInternetExplorer tapa
        // Name con un WideString publico, y la publicada sigue siendo la
        // TComponentName de TComponent)
        if (P.Visibilidad = vpPublicada) or (P.Visibilidad = vpDefecto) then
        begin
          if not Pub.ContainsKey(K) then
          begin
            Pub.Add(K, P.Nombre);
            Orden.Add(K);
          end;
          if TipoDe.TryGetValue(K, Ref) then
            PubTipo.AddOrSetValue(K, Ref);
        end;
      end;
    end;
    for K in Orden do
    begin
      if ConIndices.ContainsKey(K) then
        Continue;
      if PubTipo.TryGetValue(K, Ref) and FDueno.TryGetValue(Ref.Clase, U) then
        I := Clasifica(Ref.Tipo, U, Ref.Clase, Ref.Clase.EnImplementation)
      else
        I := Info('?', '?');
      // una clase, un enumerado, un conjunto o un tipo de evento, por su
      // identidad con la unidad: el de otra unidad con el mismo nombre es OTRO
      // tipo (el TKeyEvent de la VCL y el de FMX: C7 de la 1.29)
      Id := I.Nombre;
      if CharInSet(I.Kind, ['c', 'e', 's', 'm']) then
        Id := IdDeTipo(I.Unidad, I.Nombre);
      Lineas.Add(Format('P %s %s %s %s', [IdDeClase(ATipo), Pub[K], I.Kind, Id]));
      // y la base de un tipo 'o', una vez por tipo (B); dos con el mismo
      // nombre y otra base no se juzgan
      if (I.Kind = 'o') and (I.Base <> '') then
      begin
        var Ya: string;
        if not ABases.TryGetValue(ClaveDeIdentificador(Id), Ya) then
          ABases.Add(ClaveDeIdentificador(Id), Id + ' ' + I.Base)
        else if not SameText(Ya, Id + ' ' + I.Base) then
          ABases[ClaveDeIdentificador(Id)] := Id + ' ?';
      end;
      // y la firma de un tipo de metodo (F), como la base: lo que tiene que
      // tener un manejador del evento (C7 de la 1.29); dos con el mismo
      // nombre y otra firma no se juzgan
      if (I.Kind = 'm') and (I.FirmaDeMetodo <> '') then
      begin
        var Ya: string;
        if not AFirmas.TryGetValue(ClaveDeIdentificador(Id), Ya) then
          AFirmas.Add(ClaveDeIdentificador(Id), Id + ' ' + I.FirmaDeMetodo)
        else if not SameText(Ya, Id + ' ' + I.FirmaDeMetodo) then
          AFirmas[ClaveDeIdentificador(Id)] := Id + ' ?';
      end;
      if (I.Kind = 'e') and (Length(I.Miembros) > 0) and not AEnums.ContainsKey(Id) then
        AEnums.Add(Id, I.Miembros)
      else if (I.Kind = 's') and (Length(I.Miembros) > 0) and not ASets.ContainsKey(Id) then
        ASets.Add(Id, I.Miembros);
    end;
    Result := Lineas.ToArray;
  finally
    ConIndices.Free;
    PubTipo.Free;
    TipoDe.Free;
    Pub.Free;
    Orden.Free;
    Lineas.Free;
  end;
end;

{ Lo que una clase publica y guarda por codigo, sin su nombre ni su padre:
  dos homonimas con la misma firma son la misma para un form. }
function FirmaDeClase(const AHechos: TArray<string>): string;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    for var H in AHechos do
      if (H.StartsWith('P ') or H.StartsWith('D ')) and (H.IndexOf(' ', 2) > 0) then
        L.Add(H.Substring(0, 2) + ClaveDeIdentificador(H.Substring(H.IndexOf(' ', 2) + 1)));
    L.Sort;
    Result := L.Text;
  finally
    L.Free;
  end;
end;

type
  // una clase que tiene un nombre que escribe un form
  TPrimera = record
    Id, Firma: string;
    Prioridad, Pase: Integer;
    Raiz, Registrada: Boolean;
  end;
  TCriterioPrimera = reference to function(const C: TPrimera): Boolean;

// Las que cumplen el criterio; si no lo cumple ninguna, todas (es una
// preferencia, no un filtro: sin ninguna registrada, no se quita nada)
function Filtra(const ALista: TArray<TPrimera>; const ACriterio: TCriterioPrimera): TArray<TPrimera>;
begin
  Result := nil;
  for var C in ALista do
    if ACriterio(C) then
      Result := Result + [C];
  if Result = nil then
    Result := ALista;
end;

function TGenerador.Genera(const ACarpetas: TArray<string>): TTablasDeFuente;
var
  T0: UInt64;
  Orden: TList<TUnidadLeida>;
  Emitidas: array [TMarcoDisenador] of TDictionary<string, Boolean>;
  Lineas: array [TMarcoDisenador] of TList<string>;
  Primeras: array [TMarcoDisenador] of TDictionary<string, TArray<TPrimera>>;
  Enums, Sets: array [TMarcoDisenador] of TDictionary<string, TArray<string>>;
  Bases, Consts, Firmas: array [TMarcoDisenador] of TDictionary<string, string>;
  Ms: TMarcosDisenador;
  Hechos, Pres: TArray<string>;
  Cad: TArray<TTipoPas>;
  K, Id, Nombre, Amb: string;
  Pri: TPrimera;
  M: TMarcoDisenador;
begin
  T0 := GetTickCount64;
  Result := Default(TTablasDeFuente);
  Indexa(ACarpetas);
  LeeConstantesDeSystem;
  LeeUnidades;
  Prepara;
  ResuelveRegistradas;
  ResuelvePresentaciones;
  ResuelveAyudantes;
  Result.Unidades := FUnidades.Count;
  Orden := TList<TUnidadLeida>.Create;
  for M := Low(TMarcoDisenador) to High(TMarcoDisenador) do
  begin
    Emitidas[M] := TDictionary<string, Boolean>.Create;
    Lineas[M] := TList<string>.Create;
    Primeras[M] := TDictionary<string, TArray<TPrimera>>.Create;
    Enums[M] := TDictionary<string, TArray<string>>.Create;
    Sets[M] := TDictionary<string, TArray<string>>.Create;
    Bases[M] := TDictionary<string, string>.Create;
    Consts[M] := TDictionary<string, string>.Create;
    Firmas[M] := TDictionary<string, string>.Create;
  end;
  try
    Orden.AddRange(FUnidades.Values);
    // lo de la instalacion antes que lo de terceros, por el orden de sus
    // carpetas: la primera de un nombre es la que nombra un form
    Orden.Sort(TComparer<TUnidadLeida>.Construct(
      function(const A, B: TUnidadLeida): Integer
      begin
        Result := CompareValue(A.Prioridad, B.Prioridad);
        if Result = 0 then
          Result := CompareValue(A.Orden, B.Orden);
        if Result = 0 then
          Result := CompareStr(A.Clave, B.Clave);
      end));
    // las del interface primero: una clase privada de un implementation no
    // le quita el nombre a una publica
    for var Pase := 0 to 1 do
      for var U in Orden do
      begin
        Ms := MarcosDe(U);
        if Ms = [] then
          Ms := [mdVcl, mdFmx];
        // lo que guarda por codigo un ayudante de la unidad ('* Nombre'): de
        // alguna clase de su marco
        if Pase = 0 then
          for var Def in U.Definidas do
            if Def.StartsWith('* ') then
              for M in Ms do
                if not Emitidas[M].ContainsKey('d|' + ClaveDeIdentificador(Def)) then
                begin
                  Lineas[M].Add('D ' + Def);
                  Emitidas[M].Add('d|' + ClaveDeIdentificador(Def), True);
                end;
        for var T in U.Decl.Tipos do
        begin
          if (T.Clase <> ctClase) or T.Generica or
             (T.EnImplementation <> (Pase = 1)) then
            Continue;
          // cada clase por su IDENTIDAD, con su unidad: el TFont de
          // Vcl.Graphics y el de TeeChart (Tee.Format) son dos clases, y una
          // propiedad sabe de cual es (revision de la 1.12.0: por el nombre,
          // la primera tapaba a la otra)
          Id := IdDeClase(T);
          K := ClaveDeIdentificador(Id);
          Cad := Cadena(T);
          if not EsPersistente(Cad) then
            Continue;
          for M in Ms do
          begin
            if Emitidas[M].ContainsKey(K) then
              Continue;
            Hechos := HechosDeClase(T, Cad, Enums[M], Sets[M], Bases[M], Firmas[M]);
            // lo que guarda por codigo, en ELLA (no en cada descendiente: el
            // lint sube por la herencia, y la tabla no engorda)
            for var Def in U.Definidas do
              if MismoIdentificador(Def.Substring(0, Def.IndexOf(' ')), T.NombreCompleto) then
                Hechos := Hechos + ['D ' + Id + Def.Substring(Def.IndexOf(' '))];
            // y si su SetName hace que el Text siga al nombre: tambien en
            // ELLA, que lo heredan sus descendientes
            for var SN in U.SetNames do
              if MismoIdentificador(SN.Substring(0, SN.IndexOf(' ')), T.NombreCompleto) then
                Hechos := Hechos + ['T ' + Id + SN.Substring(SN.IndexOf(' '))];
            // y su ControlStyle, en ELLA tambien
            for var E in U.Estilos do
              if MismoIdentificador(E.Substring(0, E.IndexOf(' ')), T.NombreCompleto) then
                Hechos := Hechos + ['K ' + Id + E.Substring(E.IndexOf(' '))];
            // y si su unidad la registra al ejecutar: en ELLA sola, que el
            // registro es por nombre de clase y no se hereda (hecho R)
            for var Rg in U.RegistraEjecucion do
              if MismoIdentificador(Rg, T.NombreCompleto) then
                Hechos := Hechos + ['R ' + Id];
            // y la unidad que registra su presentacion estilada, si la suya no
            // la arrastra: sin ella FMX no lo pinta (FMX.Grid.Style de un
            // TStringGrid; hecho U, en ELLA sola: el registro es por su clase)
            if FPresentadas.TryGetValue(T, Pres) then
              for var V in Pres do
                if (V <> U.Clave) and not Arrastra(U.Clave, V) then
                  Hechos := Hechos + ['U ' + Id + ' ' + FUnidades[V].Decl.Nombre];
            Lineas[M].AddRange(Hechos);
            Emitidas[M].Add(K, True);
            // ...pero un form escribe el NOMBRE ('object X: TScrollBar'):
            // quien se lo queda se decide abajo, con todas las que lo tienen
            Nombre := ClaveDeIdentificador(T.NombreCompleto);
            Pri.Id := Id;
            Pri.Firma := FirmaDeClase(Hechos);
            Pri.Prioridad := U.Prioridad;
            Pri.Pase := Pase;
            Pri.Raiz := EsRaiz(Cad);
            Pri.Registrada := FRegistradas.ContainsKey(T);
            if not Primeras[M].ContainsKey(Nombre) then
              Primeras[M].Add(Nombre, nil);
            Primeras[M][Nombre] := Primeras[M][Nombre] + [Pri];
          end;
        end;
      end;
    // las constantes con nombre de los tipos enteros (hecho I), en el marco
    // de la unidad que las registra: lo que el cargador acepta como
    // identificador en una propiedad de ese tipo
    for var U in Orden do
      for var R in U.Constantes do
      begin
        var Partes := R.Split([' ']);
        if (Length(Partes) < 3) or (Partes[0] <> 'R') then
          Continue;
        var Inf := Clasifica(Partes[1], U, nil, True);
        var Tipo := IfThen(Inf.Kind = '?', UltimoTrozo(Partes[1]), Inf.Nombre);
        var Lista := NombresDeConstantes(U, Partes[2], 0);
        Ms := MarcosDe(U);
        if Ms = [] then
          Ms := [mdVcl, mdFmx];
        for M in Ms do
        begin
          var Une := Lista;
          var Viejo: string;
          if Consts[M].TryGetValue(ClaveDeIdentificador(Tipo), Viejo) then
            Une := UneConstantes(Viejo.Substring(Viejo.IndexOf(' ') + 1), Lista);
          Consts[M].AddOrSetValue(ClaveDeIdentificador(Tipo), Tipo + ' ' + Une);
        end;
      end;
    for M := Low(TMarcoDisenador) to High(TMarcoDisenador) do
    begin
      { Quien se queda el NOMBRE que escribe un form, entre las clases del
        marco que lo tienen: las del interface antes que las del
        implementation; una raiz (form, frame, modulo: nunca va anidada) no
        compite (el THTTPServer de HTTPIntr es un TWebModule, el de ICS un
        componente); la que el fuente registra en la paleta
        (RegisterComponents) gana; si todas publican lo mismo, la primera; si
        no, la de la instalacion gana a las de terceros; y entre iguales el
        form no dice cual: AMBIGUA, no se juzga (X). Si no es la primera que
        se escribio, N lo dice (TMetaTable toma la primera C de un nombre). }
      for var Par in Primeras[M] do
      begin
        var Cs := Par.Value;
        Cs := Filtra(Cs, function(const C: TPrimera): Boolean begin Result := C.Pase = 0; end);
        Cs := Filtra(Cs, function(const C: TPrimera): Boolean begin Result := not C.Raiz; end);
        Cs := Filtra(Cs, function(const C: TPrimera): Boolean begin Result := C.Registrada; end);
        var Iguales := True;
        for var C in Cs do
          if C.Firma <> Cs[0].Firma then
            Iguales := False;
        if not Iguales then
          Cs := Filtra(Cs, function(const C: TPrimera): Boolean begin Result := C.Prioridad = 0; end);
        Iguales := True;
        for var C in Cs do
          if C.Firma <> Cs[0].Firma then
            Iguales := False;
        if not Iguales then
        begin
          Amb := NombreDeIdDeTipo(Par.Value[0].Id) + ' ';
          for var I := 0 to High(Cs) do
            Amb := Amb + IfThen(I > 0, ',') + Cs[I].Id;
          Lineas[M].Add('X ' + Amb);
          Result.Ambiguas[M] := Result.Ambiguas[M] + [Amb];
        end
        else if Cs[0].Id <> Par.Value[0].Id then
          Lineas[M].Add('N ' + NombreDeIdDeTipo(Cs[0].Id) + ' ' + Cs[0].Id);
      end;
      for var E in Enums[M] do
        Lineas[M].Add('E ' + E.Key + ' ' + string.Join(',', E.Value));
      for var S in Sets[M] do
        Lineas[M].Add('S ' + S.Key + ' ' + string.Join(',', S.Value));
      // la base de los tipos 'o' (B) y las constantes de los enteros (I):
      // lo que set mira de un valor
      for var Bs in Bases[M].Values do
        if not Bs.EndsWith(' ?') then
          Lineas[M].Add('B ' + Bs);
      for var Cn in Consts[M].Values do
        Lineas[M].Add('I ' + Cn);
      // la firma de cada tipo de evento (F): el juez de un manejador
      for var Fi in Firmas[M].Values do
        if not Fi.EndsWith(' ?') then
          Lineas[M].Add('F ' + Fi);
      Result.Hechos[M] := Lineas[M].ToArray;
    end;
  finally
    for M := Low(TMarcoDisenador) to High(TMarcoDisenador) do
    begin
      Firmas[M].Free;
      Consts[M].Free;
      Bases[M].Free;
      Sets[M].Free;
      Enums[M].Free;
      Primeras[M].Free;
      Lineas[M].Free;
      Emitidas[M].Free;
    end;
    Orden.Free;
  end;
  Result.Ms := Integer(GetTickCount64 - T0);
end;

function GeneraTablasDeFuente(const ACarpetas: TArray<string>;
  const AVersionCompilador, ARaizBds, APlataforma: string): TTablasDeFuente;
var
  G: TGenerador;
begin
  G := TGenerador.Create(AVersionCompilador, ARaizBds, APlataforma);
  try
    Result := G.Genera(ACarpetas);
  finally
    G.Free;
  end;
end;

{ ---- de donde sale el fuente de una instalacion ---- }

function CarpetasDeFuente(const AInfo: TRadStudioInfo): TArray<string>;
var
  Vistas: TDictionary<string, Boolean>;
  Lista: TList<string>;
begin
  Vistas := TDictionary<string, Boolean>.Create;
  Lista := TList<string>.Create;
  try
    // el Search Path primero: lo que el compilador encontraria
    for var Valor in [VALOR_SEARCH_PATH, VALOR_BROWSING_PATH] do
      for var Plat in ['Win32', 'Win64'] do
        for var C in IdePlatformLibraryPaths(AInfo, Plat, Valor) do
          if not Vistas.ContainsKey(ClaveDeRuta(C)) and TDirectory.Exists(C) then
          begin
            Vistas.Add(ClaveDeRuta(C), True);
            Lista.Add(C);
          end;
    Result := Lista.ToArray;
  finally
    Lista.Free;
    Vistas.Free;
  end;
end;

function FuenteDelIdeParecida(const APath: string): TArray<string>;
const
  POCOS = 3;
var
  Info: TRadStudioInfo;
  Ruta, Nombre, ConEspacio: string;
  EnZona: Boolean;
  Carpetas, Sufijo: TArray<string>;

  { Los que hay de ANombre en las carpetas, cada uno una vez, como mucho POCOS, y
    solo los que ESTA sesion lee (ExisteYSeLee, la puerta de lectura): el Browsing
    Path no esta en la zona de la biblioteca, y una pista hacia lo que se le niega
    al agente era ademas un oraculo de lo que hay fuera (revisores del paisaje de
    la 1.31.1) }
  function Con(const ANombre: string): TArray<string>;
  begin
    Result := [];
    if ANombre = '' then
      Exit;
    for var C in Carpetas do
      if (Length(Result) < POCOS) and ExisteYSeLee(TPath.Combine(C, ANombre)) then
        Result := Result + [TPath.Combine(C, ANombre)];
  end;

begin
  Result := [];
  Ruta := SinBarraFinal(APath.Trim); // LA forma de quitar la barra (Lsp.NetDrives)
  if Ruta = '' then
    Exit;
  // solo en la instalacion del IDE o en su zona de biblioteca, por EL comparador
  // de "esta en ese sitio" (EnLugar)
  EnZona := (InstalacionDelIde <> '') and EnLugar(Ruta, InstalacionDelIde);
  if not EnZona then
    for var L in LugaresDeLaBiblioteca do
      if EnLugar(Ruta, L) then
      begin
        EnZona := True;
        Break;
      end;
  if not EnZona then
    Exit;
  Nombre := ExtractFileName(Ruta);
  // una mascara no es un nombre: el paso 3 la hacia *.*.pas sobre cada carpeta
  if Nombre.IndexOfAny(['*', '?']) >= 0 then
    Exit;
  Info := DiscoverRadStudio;
  if not Info.Found then
    Exit;
  Carpetas := CarpetasDeFuente(Info);
  // (2) la carpeta que escribio como espacio de nombres: de un fichero,
  // <carpeta>.<nombre>; de una carpeta (sin extension), la unidad <carpeta>.<nombre>.pas
  ConEspacio := ExtractFileName(ExtractFileDir(Ruta)) + '.' + Nombre;
  if ExtractFileExt(Nombre) = '' then
  begin
    ConEspacio := ConEspacio + '.pas';
    Nombre := '';
  end;
  // (1) el nombre tal cual
  Result := Con(Nombre);
  if Length(Result) = 0 then
    Result := Con(ConEspacio);
  if (Length(Result) > 0) or (Nombre = '') then
    Exit;
  // (3) las unidades que acaban en ".<nombre>", solo si son pocas: Types.pas acaba
  // en FMX.Types, System.Types, System.JSON.Types... y una lista larga no orienta.
  // Las unidades las dice EL listador de la biblioteca, con su cache
  // (UnidadesDeLaBiblioteca: lo que dcc resuelve), y su fuente sale como en (1);
  // aqui se recorria cada carpeta con un comodin (revisor del paisaje de la 1.31.1)
  var Cola := '.' + ClaveDeIdentificador(TPath.GetFileNameWithoutExtension(Nombre));
  Sufijo := [];
  for var U in UnidadesDeLaBiblioteca do
    if U.EndsWith(Cola) then
    begin
      for var F in Con(U + ExtractFileExt(Nombre)) do
        Sufijo := Sufijo + [ComoEnDisco(F)];
      // pasado de POCOS ya no se dice ninguno: no se mira mas
      if Length(Sufijo) > POCOS then
        Break;
    end;
  if Length(Sufijo) <= POCOS then
    Result := Sufijo;
end;

function NotaDeFuenteParecida(const APath: string): string;
begin
  Result := '';
  try
    var Hay := FuenteDelIdeParecida(APath);
    if Length(Hay) > 0 then
      Result := MsgFmt(SN_WS_FUENTE_PARECIDA_FMT, [string.Join(', ', Hay)]);
  except
    Result := ''; // sin la pista, la negativa de siempre
  end;
end;

function NoExisteConFuenteParecida(const AFmt, APath: string): string;
begin
  Result := MsgFmt(AFmt, [APath]) + NotaDeFuenteParecida(APath);
end;

function VersionDelCompilador(const AInfo: TRadStudioInfo;
  const ACarpetas: TArray<string>): string;
var
  M: TMatch;
  V: string;
begin
  for var C in ACarpetas do
    if FileExists(TPath.Combine(C, 'System.pas')) then
    begin
      try
        M := TRegEx.Match(CodigoPascal(LeeTexto(TPath.Combine(C, 'System.pas'), [ltIde, ltJaula])),
          '(?i)\bRTLVersion\s*=\s*([0-9]+(\.[0-9]+)?)\s*;');
        if M.Success then
          Exit(FormatFloat('0.0', StrToFloat(M.Groups[1].Value, TFormatSettings.Invariant),
            TFormatSettings.Invariant));
      except
        // ilegible: lo que sigue
      end;
      Break;
    end;
  V := VersionDeFichero(TPath.Combine(BinDelIde(AInfo.RootDir), 'dcc32.exe'));
  if V.CountChar('.') >= 1 then
  begin
    var Partes := V.Split(['.']);
    Exit(Partes[0] + '.' + Partes[1]);
  end;
  Result := AInfo.Version;
end;

function HuellaDeCarpetas(const ACarpetas: TArray<string>; const APlataforma: string): string;
var
  Unidades: Integer;
begin
  Result := HuellaDeCarpetas(ACarpetas, APlataforma, Unidades);
end;

function HuellaDeCarpetas(const ACarpetas: TArray<string>; const APlataforma: string;
  out AUnidades: Integer): string;
var
  Sb: TStringBuilder;
  Sr: TSearchRec;
  N: Integer;
  Tam, Ultima, T: Int64;
  Ext: string;
begin
  AUnidades := 0;
  Sb := TStringBuilder.Create;
  try
    for var C in ACarpetas do
    begin
      N := 0;
      Tam := 0;
      Ultima := 0;
      // UNA pasada por carpeta: el tamano y la fecha vienen en la entrada del
      // directorio (antes, la lista y despues una consulta por fichero: ~8.000
      // llamadas por minuto en el camino de las peticiones; revision de la
      // 1.12.0). La fecha en UTC, tal cual: el cambio de hora no la mueve.
      if FindFirst(TPath.Combine(C, '*'), faAnyFile, Sr) = 0 then
      try
        repeat
          if (Sr.Attr and faDirectory) <> 0 then
            Continue;
          Ext := LowerCase(ExtractFileExt(Sr.Name));
          if (Ext <> '.pas') and (Ext <> '.inc') then
            Continue;
          Inc(N);
          Inc(Tam, Sr.Size);
          T := Int64(Sr.FindData.ftLastWriteTime.dwHighDateTime) shl 32 or
            Sr.FindData.ftLastWriteTime.dwLowDateTime;
          if T > Ultima then
            Ultima := T;
        until FindNext(Sr) <> 0;
      finally
        FindClose(Sr);
      end;
      // (la HUELLA de lo leido, no una comparacion de rutas: AnsiLowerCase se
      // queda a proposito, cambiarlo regeneraria todas las tablas; V105)
      Sb.Append(AnsiLowerCase(C)).Append('|').Append(N).Append('|').Append(Tam)
        .Append('|').Append(Ultima).Append(#10);
      Inc(AUnidades, N);
    end;
    if APlataforma <> '' then
      Sb.Append(APlataforma);
    Result := SinMayusculas(THashMD5.GetHashString(Sb.ToString).Substring(0, 12));
  finally
    Sb.Free;
  end;
end;

{ ---- la cache ---- }

const
  PREFIJO_TABLA = 'tabla';
  EXT_TABLA = '.txt';

function NombreDeTabla(const AVersion, ABuild: string; AMarco: TMarcoDisenador;
  const AHuella: string; AGeneracion: Integer): string;
begin
  Result := Format('%s_%s_%s_%s_%s_g%d%s', [PREFIJO_TABLA, AVersion, ABuild,
    NombreDeMarco(AMarco), AHuella, AGeneracion, EXT_TABLA]);
end;

function LeeNombreDeTabla(const ANombre: string; out AVersion, ABuild: string;
  out AMarco: TMarcoDisenador; out AHuella: string; out AGeneracion: Integer): Boolean;
var
  Partes: TArray<string>;
  N: string;
begin
  Result := False;
  AVersion := '';
  ABuild := '';
  AMarco := mdVcl;
  AHuella := '';
  AGeneracion := 0;
  N := ExtractFileName(ANombre);
  if not SameText(ExtractFileExt(N), EXT_TABLA) then
    Exit;
  Partes := ChangeFileExt(N, '').Split(['_']);
  if (Length(Partes) <> 6) or not SameText(Partes[0], PREFIJO_TABLA) or
     not Partes[5].StartsWith('g') or
     not TryStrToInt(Partes[5].Substring(1), AGeneracion) then
    Exit;
  if SameText(Partes[3], NombreDeMarco(mdFmx)) then
    AMarco := mdFmx
  else if not SameText(Partes[3], NombreDeMarco(mdVcl)) then
    Exit;
  AVersion := Partes[1];
  ABuild := Partes[2];
  AHuella := Partes[4];
  Result := True;
end;

type
  // lo que se sabe de una instalacion sin leer su fuente, por un rato
  TDatosInstalacion = record
    Carpetas: TArray<string>;
    Huella: string;
    VersionCompilador: string;
    Plataforma: string;  // la del IDE: PlataformaDelIde
    Unidades: Integer;   // los .pas e .inc de Carpetas (EsperaLaRegeneracion)
    ConFuente: Boolean;
    Tick: UInt64;
  end;

  // la ultima generacion de una version: cuando, y con cuantas unidades
  TUltimaGen = record
    Tick: UInt64;
    Unidades: Integer;
  end;

  // un fallo del generador: se recuerda un rato, y no se repite en cada
  // llamada (cada intento son segundos de CPU)
  TFalloTabla = record
    Huella: string;
    Mensaje: string;
    Tick: UInt64;
  end;

const
  // la huella recorre ~120 carpetas: se mira, como mucho, una vez por minuto
  VIDA_DATOS_MS = 60000;
  // la clave del mutex de la generacion (NombreDeMutex)
  CLAVE_GENERACION = 'tablas-disenador';
  // lo que se recuerda un fallo (DSGN-053)
  VIDA_FALLO_MIN = MINUTOS_REINTENTO_TABLA;
  // una instalacion con una tabla anterior que sirve no se regenera mas de una
  // vez cada tanto: guardar un .pas de una carpeta del Search Path (los
  // componentes que uno escribe) cambia la huella cada vez
  PAUSA_REGENERAR_MS = 10 * 60000;
  // lo que se espera a que OTRO proceso acabe la suya
  ESPERA_MUTEX_MS = 10 * 60000;
  // lo que no es vigente se borra con mas de una hora: otro proceso (que vea
  // otras carpetas: el servicio no conecta las letras de red de la sesion)
  // puede estar usandolo, y la hora corta cualquier ping-pong entre los dos
  EDAD_PURGA = 1 / 24;

var
  { La cola del generador. UN hilo genera, de una en una; quien pide una
    tabla nunca la genera el mismo (con el cerrojo de las ediciones cogido
    paraba el servidor diez segundos: revision de la 1.12.0) - la pide y, si
    puede, espera con TMonitor.Wait. Todo lo de abajo, bajo GGenLock. }
  GGenLock: TObject;
  GCola: TList<TRadStudioInfo>;
  GCalentar: Boolean;     // la vuelta del arranque: todas las instalaciones
  GEnCurso: string;       // la version que se esta generando
  GTrabajando: Boolean;   // GHilo esta dando vueltas
  GHilo: TThread;
  GUltimaGen: TDictionary<string, TUltimaGen>; // por version
  GFallos: TDictionary<string, TFalloTabla>;  // por version
  GDatosLock: TObject;
  GDatos: TDictionary<string, TDatosInstalacion>;

function EsperaLaRegeneracion(ADesdeMs: UInt64; AUnidadesEntonces, AUnidadesAhora: Integer): Boolean;
begin
  Result := (ADesdeMs < PAUSA_REGENERAR_MS) and (AUnidadesEntonces = AUnidadesAhora);
end;

function DatosDeInstalacion(const AInfo: TRadStudioInfo; AFresco: Boolean = False): TDatosInstalacion;
var
  Ahora: UInt64;
begin
  Ahora := GetTickCount64;
  if not AFresco then
  begin
    TMonitor.Enter(GDatosLock);
    try
      if GDatos.TryGetValue(AInfo.Version, Result) and (Ahora - Result.Tick < VIDA_DATOS_MS) then
        Exit;
    finally
      TMonitor.Exit(GDatosLock);
    end;
  end;
  Result := Default(TDatosInstalacion);
  Result.Carpetas := CarpetasDeFuente(AInfo);
  for var C in Result.Carpetas do
    if FileExists(TPath.Combine(C, 'System.pas')) then
    begin
      Result.ConFuente := True;
      Break;
    end;
  if Result.ConFuente then
  begin
    Result.VersionCompilador := VersionDelCompilador(AInfo, Result.Carpetas);
    Result.Plataforma := PlataformaDelIde(AInfo.RootDir);
    Result.Huella := HuellaDeCarpetas(Result.Carpetas, Result.Plataforma, Result.Unidades);
  end;
  Result.Tick := Ahora;
  TMonitor.Enter(GDatosLock);
  try
    GDatos.AddOrSetValue(AInfo.Version, Result);
  finally
    TMonitor.Exit(GDatosLock);
  end;
end;

{ Un fichero de la cache del disenador fuera, por la puerta de borrar con la
  casa como lugar (borraban con DeleteFile por su cuenta: detras de una union
  en la cache borrarian fuera; P3-L3 de la 1.18.0). Limpiar nunca tumba nada:
  lo que no se deja borrar se queda. }
procedure QuitaDeLaCache(const F: string);
begin
  try
    BorraFichero(F, ltCasa);
  except
  end;
end;

{ Lo que hay que borrar de la cache del disenador: de esa instalacion, las
  tablas que no son las de ahora (otra huella, otra build, una generacion MAS
  VIEJA - la de un servidor mas nuevo no es de este) con mas de una hora, y
  los intermedios de un escritor que murio a medias. }
procedure PurgaTablasViejas(const ADir, AVersion: string; const AVigentes: array of string);
var
  V, B, H: string;
  M: TMarcoDisenador;
  G: Integer;
  Vigente: Boolean;
  Edad: TDateTime;
begin
  // los intermedios de un escritor que murio a medias, por SU lector (aqui
  // se buscaba '.tmp', que ya no escribe nadie: el escritor atomico deja
  // .<nombre>.<8 hex>.delphi-patch-tmp)
  PurgaIntermediosViejos(ADir);
  try
    for var F in TDirectory.GetFiles(ADir) do
    begin
      if not FileAge(F, Edad) or (Now - Edad < EDAD_PURGA) then
        Continue;
      if not LeeNombreDeTabla(F, V, B, M, H, G) or not SameText(V, AVersion) or
         (G > GENERACION_TABLAS) then
        Continue;
      Vigente := False;
      for var X in AVigentes do
        if SameFileName(ExtractFileName(F), ExtractFileName(X)) then
          Vigente := True;
      if not Vigente then
        QuitaDeLaCache(F);
    end;
  except
    // limpiar nunca tumba nada
  end;
end;

// Las tablas de una instalacion que ya no esta (desinstalada): no las va a
// leer nadie
procedure PurgaTablasDeLoQueNoEsta(const ADir: string; const AInstaladas: TArray<TRadStudioInfo>);
var
  V, B, H: string;
  M: TMarcoDisenador;
  G: Integer;
  Esta: Boolean;
begin
  try
    if not TDirectory.Exists(ADir) then
      Exit;
    for var F in TDirectory.GetFiles(ADir) do
    begin
      if not LeeNombreDeTabla(F, V, B, M, H, G) then
        Continue;
      Esta := False;
      for var I in AInstaladas do
        if SameText(I.Version, V) then
          Esta := True;
      if not Esta then
        QuitaDeLaCache(F);
    end;
  except
    // limpiar nunca tumba nada
  end;
end;

{ La tabla de antes de esa instalacion y marco (la misma build y generacion,
  otra huella), la mas reciente: la que vale mientras se genera la nueva.
  '' si no hay. }
function TablaAnterior(const ADir: string; const AInfo: TRadStudioInfo;
  AMarco: TMarcoDisenador): string;
var
  V, B, H: string;
  M: TMarcoDisenador;
  G: Integer;
  Edad, Mejor: TDateTime;
begin
  Result := '';
  Mejor := 0;
  try
    if not TDirectory.Exists(ADir) then
      Exit;
    for var F in TDirectory.GetFiles(ADir) do
      if LeeNombreDeTabla(F, V, B, M, H, G) and SameText(V, AInfo.Version) and
         SameText(B, AInfo.Build) and (M = AMarco) and (G = GENERACION_TABLAS) and
         FileAge(F, Edad) and (Edad > Mejor) then
      begin
        Mejor := Edad;
        Result := F;
      end;
  except
    Result := '';
  end;
end;

const
  { La primera linea de un fichero de tablas: que marco, de que instalacion y como
    se genero. No la lee el servidor; con nombre, para que test_designer_tablas la
    lea del fuente }
  CABECERA_DE_TABLA_FMT = '# designer table %s of RAD Studio %s (build %s, compiler %s, %s): ' +
    '%d units read from %d source folders in %d ms by DelphiLspMcp %s (generation %d)';

{ Las dos tablas de una instalacion, si no estan: en el hilo del generador.
  Un fallo se recuerda (GFallos); el cierre del servidor la corta (EAbort).
  Devuelve cuantas unidades conto su lectura FRESCA de las carpetas (0 si no
  llego a leerlas): las de la ultima generacion, EsperaLaRegeneracion. Se
  releian de la cache despues, y una generacion de mas de un minuto las media
  otra vez: una unidad que entrara mientras contaba como que ya estaba
  (revisor del paisaje de la 1.31.1). }
function GeneraYGuarda(const AInfo: TRadStudioInfo): Integer;
var
  D: TDatosInstalacion;
  Dir, Cabecera: string;
  Ficheros: array [TMarcoDisenador] of string;
  Tablas: TTablasDeFuente;
  M: TMarcoDisenador;
  Mutex: THandle;
  Espera: UInt64;
  R: DWORD;
  Mio: Boolean;
  Fallo: TFalloTabla;
begin
  Result := 0;
  D := Default(TDatosInstalacion);
  try
    // la huella FRESCA: con la de hace un minuto un proceso podia generar (y
    // dejar vigente) una tabla que ya no era la del fuente, y purgar la buena
    D := DatosDeInstalacion(AInfo, True);
    Result := D.Unidades;
    if not D.ConFuente then
      Exit;
    Dir := ServerCacheDir('designer');
    for M := Low(TMarcoDisenador) to High(TMarcoDisenador) do
      Ficheros[M] := TPath.Combine(Dir, NombreDeTabla(AInfo.Version, AInfo.Build, M, D.Huella));
    if FileExists(Ficheros[mdVcl]) and FileExists(Ficheros[mdFmx]) then
      Exit;
    // ...y de una en una entre PROCESOS: el servicio y las instancias de las
    // baterias comparten la cache, y cada generacion son segundos de CPU. Un
    // mutex que creo otra cuenta puede no dejarse crear: se abre con lo justo
    // para esperarlo y soltarlo; sin el, se genera igual (es solo CPU)
    Mutex := CreateMutex(nil, False, PChar(NombreDeMutex(CLAVE_GENERACION)));
    if Mutex = 0 then
      Mutex := OpenMutex(SYNCHRONIZE or MUTEX_MODIFY_STATE, False,
        PChar(NombreDeMutex(CLAVE_GENERACION)));
    Mio := False;
    try
      if Mutex <> 0 then
      begin
        Espera := GetTickCount64;
        repeat
          R := WaitForSingleObject(Mutex, 1000);
        until (R <> WAIT_TIMEOUT) or GCerrando or (GetTickCount64 - Espera > ESPERA_MUTEX_MS);
        if (R <> WAIT_OBJECT_0) and (R <> WAIT_ABANDONED) then
          Exit; // otro proceso no acaba, o el servidor se cierra: ya se pedira
        Mio := True;
      end;
      if FileExists(Ficheros[mdVcl]) and FileExists(Ficheros[mdFmx]) then
        Exit; // la genero otro mientras se esperaba
      Tablas := GeneraTablasDeFuente(D.Carpetas, D.VersionCompilador, AInfo.RootDir, D.Plataforma);
      CrearCarpeta(Dir);
      for M := Low(TMarcoDisenador) to High(TMarcoDisenador) do
      begin
        Cabecera := Format(CABECERA_DE_TABLA_FMT,
          [UpperCase(NombreDeMarco(M)), AInfo.Version, AInfo.Build, D.VersionCompilador, D.Plataforma,
          Tablas.Unidades, Length(D.Carpetas), Tablas.Ms, SERVER_VERSION, GENERACION_TABLAS]);
        EscribeEnCasaDelServidor(Ficheros[M],
          Cabecera + sLineBreak + string.Join(sLineBreak, Tablas.Hechos[M]) + sLineBreak);
      end;
      PurgaTablasViejas(Dir, AInfo.Version, [Ficheros[mdVcl], Ficheros[mdFmx]]);
      NotaAlLog(MsgFmt(SL_DESIGNER_TABLAS_GENERADAS_FMT, [AInfo.Version, AInfo.Build,
        Tablas.Unidades, Tablas.Ms, Length(Tablas.Hechos[mdVcl]), Length(Tablas.Hechos[mdFmx])]));
    finally
      if Mio then
        ReleaseMutex(Mutex);
      if Mutex <> 0 then
        CloseHandle(Mutex);
    end;
  except
    on EAbort do
      ; // el servidor se cierra: no es un fallo
    on E: Exception do
    begin
      NotaAlLog(MsgFmt(SL_DESIGNER_TABLAS_FALLO_FMT, [AInfo.Version, E.Message]));
      Fallo.Huella := D.Huella;
      Fallo.Mensaje := E.Message;
      Fallo.Tick := GetTickCount64;
      TMonitor.Enter(GGenLock);
      try
        GFallos.AddOrSetValue(AInfo.Version, Fallo);
      finally
        TMonitor.Exit(GGenLock);
      end;
    end;
  end;
end;

// La vuelta del arranque: lo de las instalaciones que ya no estan se borra -
// con TODAS: la cache es de todos los servidores de la maquina y la purga de
// uno no puede llevarse las tablas de otro -, y a la cola SOLO la del Delphi
// de este servidor. Hasta el 5-oct-2026 entraban todas: unos 22 s de CPU por
// cada version ajena (revisores R1 y R2).
procedure PideLocked(const AInfo: TRadStudioInfo); forward;

procedure Calienta;
var
  Todas: TArray<TRadStudioInfo>;
  LaMia: TRadStudioInfo;
begin
  try
    Todas := DiscoverAllRadStudios;
    PurgaTablasDeLoQueNoEsta(ServerCacheDir('designer'), Todas);
    LaMia := DiscoverRadStudio;
    TMonitor.Enter(GGenLock);
    try
      // por el que pide (PideLocked): una que ya estaba en la cola no entra otra
      // vez y se generaba dos veces (revisor de baterias de la 1.31.1)
      if LaMia.Found then
        PideLocked(LaMia);
    finally
      TMonitor.Exit(GGenLock);
    end;
  except
    on E: Exception do
      NotaAlLog(MsgFmt(SL_DESIGNER_TABLAS_FALLO_FMT, ['*', E.Message]));
  end;
end;

// Bajo GGenLock: esa version esta en la cola o generandose
function EnColaLocked(const AVersion: string): Boolean;
begin
  if SameText(GEnCurso, AVersion) then
    Exit(True);
  for var I in GCola do
    if SameText(I.Version, AVersion) then
      Exit(True);
  Result := False;
end;

// El cuerpo del hilo del generador: hasta que no queda nada
procedure Trabaja;
var
  Info: TRadStudioInfo;
  Calentar: Boolean;
begin
  repeat
    TMonitor.Enter(GGenLock);
    try
      if GCerrando or ((GCola.Count = 0) and not GCalentar) then
      begin
        GTrabajando := False;
        GEnCurso := '';
        TMonitor.PulseAll(GGenLock);
        Exit;
      end;
      Calentar := GCalentar;
      GCalentar := False;
      if not Calentar then
      begin
        Info := GCola[0];
        GCola.Delete(0);
        GEnCurso := Info.Version;
      end;
    finally
      TMonitor.Exit(GGenLock);
    end;
    // las unidades con que se genero: las de la lectura fresca del generador, fuera del
    // cerrojo (la huella mira carpetas); leidas antes eran las de hasta un minuto atras, y
    // de la cache despues, otra medida (revisores del paisaje de la 1.31.1)
    var Ultima := Default(TUltimaGen);
    if Calentar then
      Calienta
    else
      Ultima.Unidades := GeneraYGuarda(Info);
    TMonitor.Enter(GGenLock);
    try
      if not Calentar then
      begin
        Ultima.Tick := GetTickCount64;
        GUltimaGen.AddOrSetValue(Info.Version, Ultima);
      end;
      GEnCurso := '';
      TMonitor.PulseAll(GGenLock);
    finally
      TMonitor.Exit(GGenLock);
    end;
  until False;
end;

// Bajo GGenLock: que el hilo del generador este dando vueltas
procedure ArrancaLocked;
begin
  if GTrabajando or GCerrando then
    Exit;
  if GHilo <> nil then
  begin
    // ya dijo que no trabaja (GTrabajando lo pone el bajo este cerrojo): le
    // queda salir del procedimiento, un instante, y no vuelve a pedir el cerrojo
    GHilo.WaitFor;
    FreeAndNil(GHilo);
  end;
  GHilo := TThread.CreateAnonymousThread(Trabaja);
  GHilo.FreeOnTerminate := False;
  GHilo.Priority := tpLower;
  GTrabajando := True;
  GHilo.Start;
end;

// Bajo GGenLock: la generacion de AVersion fallo hace poco con la huella AHuella
// (DSGN-053): no se repite en cada llamada. La preguntan TablaDeInstalacion y
// PideLaTablaDeAhora
function FalloVigenteLocked(const AVersion, AHuella: string; out AFallo: TFalloTabla): Boolean;
begin
  Result := GFallos.TryGetValue(AVersion, AFallo) and (AFallo.Huella = AHuella) and
    (GetTickCount64 - AFallo.Tick < VIDA_FALLO_MIN * 60000);
end;

// Bajo GGenLock: la de AInfo a la cola del generador, si no esta ya en ella o
// generandose, y el hilo dando vueltas
procedure PideLocked(const AInfo: TRadStudioInfo);
begin
  if EnColaLocked(AInfo.Version) then
    Exit;
  GCola.Add(AInfo);
  ArrancaLocked;
end;

function TablaDeInstalacion(const AInfo: TRadStudioInfo; AMarco: TMarcoDisenador;
  AEsperaMs: Cardinal; out AFichero, ADetalle: string; out AAnterior: Boolean): TEstadoTabla;
var
  D: TDatosInstalacion;
  Dir, Anterior: string;
  Fallo: TFalloTabla;
  Ultima: TUltimaGen;
  T0: UInt64;
  Resto: Int64;

  function FalloLocked: Boolean;
  begin
    Result := FalloVigenteLocked(AInfo.Version, D.Huella, Fallo);
    if Result then
      ADetalle := Fallo.Mensaje;
  end;

begin
  AFichero := '';
  ADetalle := '';
  AAnterior := False;
  D := DatosDeInstalacion(AInfo);
  if not D.ConFuente then
    Exit(etSinFuente);
  Dir := ServerCacheDir('designer');
  AFichero := TPath.Combine(Dir, NombreDeTabla(AInfo.Version, AInfo.Build, AMarco, D.Huella));
  if FileExists(AFichero) then
    Exit(etLista);
  AFichero := '';
  Anterior := TablaAnterior(Dir, AInfo, AMarco);
  TMonitor.Enter(GGenLock);
  try
    // un fallo de la de AHORA: sin otra, eso; con una anterior que sirve, esa, como
    // mientras se genera (abajo). El fallo iba primero y la escondia 10 min en cada
    // reintento fallido (revisor de lectores de la 1.35)
    if FalloLocked then
    begin
      if Anterior = '' then
        Exit(etFallo);
    end
    // se pide; con una anterior que sirve, no mas de una vez cada tanto (hasta
    // que no sirva: PideLaTablaDeAhora)
    else if not ((Anterior <> '') and GUltimaGen.TryGetValue(AInfo.Version, Ultima) and
            EsperaLaRegeneracion(GetTickCount64 - Ultima.Tick, Ultima.Unidades, D.Unidades)) then
      PideLocked(AInfo);
  finally
    TMonitor.Exit(GGenLock);
  end;
  // mientras, vale la de antes: no se espera, y se dice
  if Anterior <> '' then
  begin
    AFichero := Anterior;
    AAnterior := True;
    Exit(etLista);
  end;
  // sin ninguna: un rato, a la que se esta generando
  T0 := GetTickCount64;
  TMonitor.Enter(GGenLock);
  try
    while EnColaLocked(AInfo.Version) do
    begin
      Resto := Int64(AEsperaMs) - Int64(GetTickCount64 - T0);
      if Resto <= 0 then
        Break;
      TMonitor.Wait(GGenLock, Cardinal(Resto));
    end;
  finally
    TMonitor.Exit(GGenLock);
  end;
  // el generador recalculo la huella: puede ser otra que la de hace un minuto
  D := DatosDeInstalacion(AInfo);
  AFichero := TPath.Combine(Dir, NombreDeTabla(AInfo.Version, AInfo.Build, AMarco, D.Huella));
  if FileExists(AFichero) then
    Exit(etLista);
  AFichero := '';
  TMonitor.Enter(GGenLock);
  try
    if FalloLocked then
      Exit(etFallo);
  finally
    TMonitor.Exit(GGenLock);
  end;
  Result := etGenerandose;
end;

procedure PideLaTablaDeAhora(const AInfo: TRadStudioInfo);
var
  D: TDatosInstalacion;
  Fallo: TFalloTabla;
begin
  try
    D := DatosDeInstalacion(AInfo);
    if not D.ConFuente then
      Exit;
    TMonitor.Enter(GGenLock);
    try
      if not FalloVigenteLocked(AInfo.Version, D.Huella, Fallo) then
        PideLocked(AInfo);
    finally
      TMonitor.Exit(GGenLock);
    end;
  except
    // pedirla es una mejora: la negativa que la pidio sale igual
  end;
end;

procedure CalientaTablasDelDisenador;
begin
  TMonitor.Enter(GGenLock);
  try
    GCalentar := True;
    ArrancaLocked;
  finally
    TMonitor.Exit(GGenLock);
  end;
end;

const
  { lo que la finalizacion espera al hilo de las tablas antes de dejarlo; con
    nombre, para que test_atomos_1202 lo lea del fuente }
  ESPERA_HILO_TABLAS_MS = 5000;

initialization
  GGenLock := TObject.Create;
  GCola := TList<TRadStudioInfo>.Create;
  GUltimaGen := TDictionary<string, TUltimaGen>.Create;
  GFallos := TDictionary<string, TFalloTabla>.Create;
  GDatosLock := TObject.Create;
  GDatos := TDictionary<string, TDatosInstalacion>.Create;

finalization
  { El hilo del generador puede seguir vivo al cerrar (una instancia corta de
    las baterias vive menos que una generacion): se le avisa (el generador lo
    mira entre unidad y unidad y sale con EAbort) y se le espera un momento,
    mientras las unidades que usa siguen vivas. Lo suyo NO se libera: si no
    ha salido todavia lo esta usando (antes, la finalization lo liberaba
    debajo de el: revision de la 1.12.0), y la memoria la devuelve el
    proceso al terminar. }
  GCerrando := True;
  if GHilo <> nil then
  begin
    // a prioridad NORMAL antes de esperarlo: el generador va a tpLower y, con
    // la CPU llena, Windows no le daba tiempo ni para ver GCerrando hasta que
    // rescataba al hilo hambriento (unos 4 s): la parada se comia los 5 s
    // (B1 de test_atomos_1202, rojo dos veces en run_all; medido el
    // 25-oct-2026 con 12 procesos quemando CPU: 5,3 s, y 0,1 s con esto).
    // SetThreadPriority y no TThread.Priority, que lanza si el hilo ya acabo
    SetThreadPriority(GHilo.Handle, THREAD_PRIORITY_NORMAL);
    WaitForSingleObject(GHilo.Handle, ESPERA_HILO_TABLAS_MS);
  end;

end.
