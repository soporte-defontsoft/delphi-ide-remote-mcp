unit Lsp.DesignerMeta;

{ Resolves designer property paths against the framework tables of the
  ACTIVE Delphi, generated from ITS source (Lsp.DesignerMetaGen): classes,
  published properties (what TReader streams against), enum and set
  members, and who inherits from whom. The class a class-typed property
  REALLY holds at runtime is chosen by code (TLabel.TextSettings declares
  TTextSettings and holds a TLabelTextSettings), so going down such a
  property, what a descendant of the declared type publishes is not
  denied. The framework describes itself; the server hardcodes no error
  rules.

  Silence policy (a lint false positive would poison trust): unknown
  classes (user forms, third-party components), classes without table
  data, collection items, binary blocks and list values are NOT judged.

  Field origin (Fase 3): a hand-edited .fmx with VCL-isms packaged
  cleanly - the compiler only checks a form resource's text grammar - and
  crashed at form-load on the device, silently. Hours of blind debugging
  that these warnings turn into seconds at edit time. }

interface

uses
  System.Generics.Collections,
  Lsp.DesignerBin; // TReferenciaDeObjeto: lo que da ReferenciasDeObjeto

type
  // lo que RecorreFamilia hace con cada clase (su identidad); True = parar
  TVisitaClase = reference to function(const AClase: string): Boolean;

  TPropRec = record
    Kind: Char;         // c=class e=enum s=set m=method r=record o=other
    TypeName: string;   // el que se ensena: 'TButtonLayout'
    // la clave de su enumerado o conjunto en Enums/Sets, con su unidad
    // ('Vcl.Buttons:TButtonLayout', Lsp.DesignerMetaGen.IdDeTipo): dos
    // unidades declaran tipos con el mismo nombre y otros miembros (el
    // TIBProtocol de FireDAC y el de IBX), y por el nombre solo ganaba el
    // primero (2.121 avisos falsos en los forms de David: revision de la 1.12.0)
    TypeId: string;
    // su nombre como se declara ('Caption'): la clave va en minusculas, y un
    // diccionario aparte solo para esto repetia las 138.000 claves de la
    // tabla VCL (memoria: revision de la 1.12.0)
    Name: string;
  end;

  // una propiedad que publica una clase del USUARIO en la cadena de la raiz
  // de un form (ClaseDeJuezDeRaiz): la tabla no la conoce; su tipo, tal como
  // va escrito, lo juzga HojaDelUsuario (set, 1.19.2)
  TPropiedadDelUsuario = record
    Nombre: string;
    Tipo: string;    // '' = redeclarada sin tipo (property Caption;): el del ancestro
    Clase: string;   // la clase que la publica
    Fichero: string; // la unidad de esa clase
  end;

  TMetaTable = class
  public
    // las clases por su IDENTIDAD, con su unidad ('vcl.graphics:tfont' ->
    // 'TFont'): el TFont de la VCL y el de TeeChart son dos (revision de la
    // 1.12.0); todas las claves de abajo que son de una clase, igual
    Classes: TDictionary<string, string>;
    // el NOMBRE que escribe un form ('tfont') -> la identidad de la primera
    // (la de la instalacion antes que la de terceros: Lsp.DesignerMetaGen)
    PorNombre: TDictionary<string, string>;
    // la identidad como se escribe ('Vcl.StdCtrls:TButton'), por la clave
    IdEscrito: TDictionary<string, string>;
    Props: TDictionary<string, TPropRec>;    // ClaveProp(clase, prop)
    PropNames: TDictionary<string, string>;  // class lower -> 'A, B...' cap
    Enums: TDictionary<string, string>;      // enum lower -> ',a,b,' lower
    EnumShow: TDictionary<string, string>;   // enum lower -> 'A, B, C'
    Sets: TDictionary<string, string>;       // set lower -> ',a,b,' lower
    SetShow: TDictionary<string, string>;    // set lower -> 'A, B, C'
    Padres: TDictionary<string, string>;     // clase lower -> su padre lower (H)
    Hijas: TObjectDictionary<string, TList<string>>; // padre lower -> sus hijas
    // lo que una clase guarda por codigo (D): ClaveProp(clase, nombre) -> el
    // nombre original; ClaveProp(clase, '*') = nombres que se construyen al
    // vuelo; ClaveProp('*', nombre) = de alguna clase (un ayudante suelto)
    Definidas: TDictionary<string, string>;
    // clase que varias unidades declaran con otras publicadas (X): lower ->
    // 'Nombre|Unidad1,Unidad2'. No esta en Classes: no se juzga
    Ambiguas: TDictionary<string, string>;
    // clase lower -> su SetName pone el Text desde el nombre (T)
    TextoEsNombre: TDictionary<string, Boolean>;
    // clase lower -> su unidad la registra al ejecutar (R): TReader la crea
    // aunque ningun campo publicado la nombre
    Registradas: TDictionary<string, Boolean>;
    // clase lower -> las unidades que registran su presentacion estilada y que
    // la de la clase no arrastra, separadas por ',' (U)
    Presentaciones: TDictionary<string, string>;
    // tipo 'o' lower -> su base: integer, int64, char, single, float, string
    // o variant (B, Lsp.DesignerMetaGen: lo que TReader mira de un valor)
    Bases: TDictionary<string, string>;
    // tipo entero lower -> sus constantes con nombre, ',a,b,' lower, o '*'
    // si acepta cualquier identificador (I: RegisterIntegerConsts); y como
    // se ensenan ('clBlack, clMaroon')
    Constantes: TDictionary<string, string>;
    ConstantesShow: TDictionary<string, string>;
    // tipo entero lower -> lo que su IdentTo ABIERTA lee ademas de sus
    // nombres, sacado de su cuerpo: ';hex=x' (x y un hexadecimal) y
    // ';ins=2a' (una 'a' en el sitio 2 y otra vez al mapa: clRed es claRed).
    // Sin entrada, no se sabe que mas lee (generacion 12)
    FormasAbiertas: TDictionary<string, string>;
    // clase lower -> el ControlStyle de su constructor (K): 'AS', A de
    // csAcceptsControls y S de csSetCaption, '+', '-', '?' o '.'
    Estilos: TDictionary<string, string>;
    // tipo de evento, por su identidad lower ('system.classes:tnotifyevent') ->
    // su firma (F, Lsp.PascalDecl.FirmaNormalizada: 'procedure(:TObject)'): la
    // que tiene que tener su manejador (C7 de la 1.29)
    Firmas: TDictionary<string, string>;
    // el marco de una tabla de la instalacion ('VCL' o 'FMX': lo pone
    // MetaTable); '' en una hecha a mano (las pruebas), que no tiene otro
    // marco al que preguntar (PistaDelOtroMarco)
    Marco: string;
    constructor Create(const AFacts: array of string);
    // AClase y sus ancestros por Padres, de ella hacia arriba (claves, 64
    // eslabones a lo sumo): EL recorrido de la herencia de los de abajo, que
    // eran cuatro bucles iguales (revision de la 1.17.0)
    function CadenaDe(const AClase: string): TArray<string>;
    // la tabla de un fichero generado (una linea por hecho)
    class function DeFichero(const AFichero: string): TMetaTable;
    { Una hija, nieta... de AClase que publica AProp (la primera que se
      encuentra, por generaciones): la instancia de una propiedad objeto
      puede ser de un descendiente del tipo declarado. ANoCoinciden: dos de
      ellas la publican con tipos distintos, y no se sabe cual es la de aqui. }
    function PublicadaEnDescendiente(const AClase, AProp: string;
      out ADescendiente: string; out ANoCoinciden: Boolean): Boolean;
    // Lo que publican AClase y todos sus descendientes, sin repetir, para el
    // aviso de lo que no publica nadie de la familia (cortado como PropNames)
    function PublicadasDeLaFamilia(const AClase: string): string;
    { AClase y sus descendientes por generaciones, ella la primera: EL
      recorrido de la familia, que AVisita corta devolviendo True. Eran dos
      bucles iguales (los dos de arriba) y el filtro de info iba a ser el
      tercero (1.20). }
    procedure RecorreFamilia(const AClase: string; const AVisita: TVisitaClase);
    { Una propiedad de tipo ATipo guarda un OBJETO suyo (TFont, TTextSettings,
      TStrings), que el form escribe por sus sub-propiedades con punto, y no
      una REFERENCIA a un componente (PopupMenu, que toma un Name). LA regla:
      vivia dentro de TipoQueNoCasa (set), y prop decia de un PopupMenu "set
      writes them dotted" (1.20). }
    function EsObjetoPropio(const ATipo: string): Boolean;
    { AClase o un ancestro suyo guarda ANombre por codigo (DefineProperties:
      Left/Top de TComponent, los Explicit* de TControl...), o guarda nombres
      que no se pueden leer ('*'): el form lo escribe sin publicarlo. }
    function DefinidaPorCodigo(const AClase, ANombre: string): Boolean;
    { La clase que nombra un form o quien pregunta: su nombre ('TButton') o
      su identidad ('Vcl.StdCtrls:TButton'). AId, la identidad en minusculas;
      False si no esta o si es ambigua (Ambiguas). }
    function ClaseDeNombre(const ANombre: string; out AId: string): Boolean;
    { La clase tal como la ESCRIBE un fuente (un ancestro, el tipo de un campo, la
      clase de un objeto): entera primero - la unidad que desambigua una que declaran
      dos (UnidadB.TFoo), el contenedor de una anidada (TOuter.TInner) - y, si la
      tabla no la conoce asi, su ultimo trozo (Forms.TForm: una unidad sin su espacio
      de nombres, que dcc resuelve con los de la unidad). Siete sitios preguntaban
      solo por el ultimo trozo: la unidad que el juez sabe usar se tiraba (B16 del
      revisor del paisaje de la 1.35). }
    function ClaseDeNombreEscrito(const ANombre: string; out AId: string): Boolean;
    { AClase (su identidad, 'vcl.stdctrls:tbutton') es AAncestro o desciende
      de el, por Padres. AAncestro, otra identidad ('Vcl.Controls:TWinControl'):
      el TControl de la VCL no es el de FMX. Lo que pregunta delphi_designer
      insert/set: un padre VCL es un TWinControl, el Text de un control FMX
      nuevo es de los TTextControl, insert solo pone controles. }
    function Desciende(const AClase, AAncestro: string): Boolean;
    { Al nacer, el Text (Caption en la VCL) de AClase es su Name: lo decide
      el SetName mas cercano de su cadena que el fuente sobrescribe (hecho T,
      Lsp.DesignerMetaGen.SetNamesDeTexto). Lo que escribe insert. }
    function TextoSigueAlNombre(const AClase: string): Boolean;
    { La unidad de AClase la registra al ejecutar (RegisterClass, RegisterClasses,
      RegisterFmxClasses: hecho R, Lsp.DesignerMetaGen.RegistradasAlEjecutar):
      TReader la crea sin campo publicado (GetClass). De ELLA, no de su cadena:
      el registro va por nombre de clase. Lo que pregunta check-binding. }
    function RegistradaAlEjecutar(const AClase: string): Boolean;
    { Las unidades que registran la presentacion ESTILADA de AClase y que su
      unidad no arrastra (hecho U, Lsp.DesignerMetaGen.PresentacionesEstiladas):
      sin ellas en el programa, FMX pinta su aviso en lugar del control
      (FMX.Grid.Style de un TStringGrid). De ELLA, no de su cadena: el registro
      va por su clase. Lo que anade insert y lo que pregunta check-binding. }
    function UnidadesDePresentacion(const AClase: string): TArray<string>;
    { Las unidades que el IDE pone en el uses de la INTERFAZ por un componente
      de la clase AClase (su identidad) al GUARDAR su form: la de cada clase de
      su cadena, de la mas alta a ella (FMX.Controls.Presentation por un TButton,
      la de su TPresentedTextControl; Data.DB y FireDAC.Comp.DataSet por un
      TFDMemTable), y las de su presentacion estilada. Medido con David en el
      IDE el 18-dic-2026 (W12 de la 1.35): las anade sin mirar la
      implementacion, y la que estaba alli da E2004 al compilar. Sin la
      implicita ni repetidas; las de una clase que la tabla no sabe, no. Lo que
      anaden insert, el cambio de clase y flatten, lo que pide check-binding y
      donde pone adduses las que el form pide }
    function UnidadesQuePoneElIde(const AClase: string): TArray<string>;
    { La unidad que declara la clase AId (su identidad, la de ClaseDeNombre) como se
      escribe ('Vcl.Buttons'); '' si AId no es una identidad Unidad:Clase. La que anaden
      al uses insert y el cambio de clase, la que dice info y la que pide check-binding
      para el campo de otra clase (se escribia a mano en tres sitios) }
    function UnidadDe(const AId: string): string;
    { El valor ABandera (0 csAcceptsControls, 1 csSetCaption) del ControlStyle
      de AClase: lo dice el constructor mas cercano de su cadena que lo toca
      (hecho K); '.' si ninguno, '?' si no se sabe. }
    function EstiloDe(const AClase: string; ABandera: Integer): Char;
    { El disenador deja soltar controles dentro de AClase: su ControlStyle
      tiene csAcceptsControls (un TPanel si; un TPageControl no, sus paginas
      si; un TButton no). Lo que no se sabe, si: no se niega por ello. }
    function AceptaControles(const AClase: string): Boolean;
    // Lo que AClase y sus ancestros guardan por codigo ('*' incluido)
    function DefinidasDeLaCadena(const AClase: string): TArray<string>;
    destructor Destroy; override;
  end;

{ LA clave de una propiedad, o de un nombre guardado por codigo, de una clase
  en las tablas (Props, Definidas): su identidad y el nombre, en minusculas,
  con un '|' en medio, que no sale ni en una identidad ('Unidad:Clase', con
  puntos en las anidadas: TGridPanelLayout.TCellItem) ni en un nombre
  (Viewport.Width). Con un '.' compuesto a mano en ocho sitios, buscar por
  'clase.' cogia tambien lo de sus clases anidadas (info TGridPanelLayout
  listaba lo de TCellItem; revision de la 1.12.0). ClaveProp(AClase, '') es
  el prefijo de todas las de una clase. }
function ClaveProp(const AClase, ANombre: string): string;
{ La inversa de ClaveProp: la identidad de la clase de una clave de Props. }
function ClaseDeClaveProp(const AClave: string): string;

const
  { Lo que espera una llamada del disenador (info, prop, lint) a una tabla
    que se esta generando: la primera tras instalar, actualizar o tocar las
    rutas del IDE tarda segundos. El lint que va detras de cada edicion de
    un form no espera (0): dice que no valido. }
  ESPERA_TABLA_MS = 30000; // sin latidos: hay clientes MCP que se rinden al minuto (EsperaDelCliente)
  { Las identidades de las clases que se preguntan por su nombre con
    TMetaTable.Desciende (unidad:clase: el TControl de la VCL no es el de
    FMX): las RAICES del marco - que es un control, que es un padre VCL. Lo
    que hace una clase concreta (si su Text sigue al nombre) no va aqui: lo
    dice el fuente (hecho T, TextoSigueAlNombre). }
  ID_VCL_CONTROL = 'Vcl.Controls:TControl';
  ID_VCL_WINCONTROL = 'Vcl.Controls:TWinControl';
  ID_FMX_CONTROL = 'FMX.Controls:TControl';
  // el que toma piezas del estilo por StyleLookup (PistaDeEstilo)
  ID_FMX_STYLEDCONTROL = 'FMX.Controls:TStyledControl';
  // un frame en linea (inline) de un form: su clase es del proyecto, no de
  // la tabla, y es un TFrame (lo que set juzga de su tamano y su sitio)
  ID_VCL_FRAME = 'Vcl.Forms:TFrame';
  // una pagina y su control: TTabSheet.ReadState toma su PageControl del
  // padre que la lee - "if Reader.Parent is TPageControl" (Vcl.ComCtrls,
  // medido en la 37.0) -; la regla de insert y de set parent=
  ID_VCL_TABSHEET = 'Vcl.ComCtrls:TTabSheet';
  ID_VCL_PAGECONTROL = 'Vcl.ComCtrls:TPageControl';
  // una opcion de menu de FMX es un control, y va en un menu, que no lo es (E1 de la 1.39)
  ID_FMX_MENUITEM = 'FMX.Menus:TMenuItem';
  ID_FMX_MAINMENU = 'FMX.Menus:TMainMenu';
  ID_FMX_POPUPMENU = 'FMX.Menus:TPopupMenu';
  ID_FMX_FRAME = 'FMX.Forms:TFrame';
  // un form FMX no es un control: es de esta (revision de la 1.17.0, la raiz
  // de un insert)
  ID_FMX_FORMA = 'FMX.Forms:TCommonCustomForm';
  // lo que es la raiz de un designer para el IDE (RaizDeDiseno): un frame
  // VCL desciende de esta (el de FMX, de ID_FMX_FRAME) y una form VCL de la
  // otra (la de FMX, de ID_FMX_FORMA: TForm3D tambien)
  ID_VCL_CUSTOM_FRAME = 'Vcl.Forms:TCustomFrame';
  ID_VCL_FORMA = 'Vcl.Forms:TCustomForm';
  // ...y la de un data module, en los dos marcos: ni este ni un form son lo que
  // insert suelta en un form (1.32.0, revisor)
  ID_MODULO_DE_DATOS = 'System.Classes:TDataModule';
  // un objeto 3D de FMX tambien es un control para FMX (IControl, como TControl):
  // no es uno no visual que insert ponga en el form (1.32.0, revisor)
  ID_FMX_CONTROL3D = 'FMX.Controls3D:TControl3D';
  // lo que una propiedad de clase guarda: un componente (una referencia) o un
  // objeto suyo (TFont, una lista de cadenas)
  ID_COMPONENTE = 'System.Classes:TComponent';
  ID_CADENAS = 'System.Classes:TStrings';
  // ...y una coleccion (Columns, Items de un TStatusBar...): su valor es < item ... end >
  ID_COLECCION = 'System.Classes:TCollection';

{ La raiz de los controles y la clase de un frame de un marco (FMX o VCL): las
  componian a mano seis sitios con IfThen (B12 del revisor del paisaje de la 1.35) }
function IdDelControl(AFmx: Boolean): string;
function IdDelFrame(AFmx: Boolean): string;

type
  { Por que no hay tabla, de las dos formas que hacen falta: la respuesta
    entera de info/prop/lint (DSGN-050/051/053/054) y la razon de la nota
    que va tras una edicion (DSGN-052), que nunca dice "vuelve a llamar": la
    edicion ya esta escrita. Vacio = hay tabla. }
  TFaltaTabla = record
    Negativa: string;
    Razon: string;
    { ...y con tabla: la nota de que contesta la de ANTES de un cambio en el
      fuente (DSGN-205; Lsp.DesignerMetaGen.TablaDeInstalacion), '' si es la
      de ahora. Lo que la tabla dice que NO hay puede estar en el cambio. }
    Anterior: string;
  end;

{ El lint de las lineas de un form contra la tabla del framework del Delphi
  activo: los avisos. Nunca lanza: sin tabla, o con un fallo, no juzga y
  AFalta dice por que (antes, una excepcion aqui salia por delphi_edit como
  fallo de una edicion YA escrita: revision de la 1.12.0). ANotas, lo que NO
  ha podido comprobar (un objeto de una clase que no esta en la tabla o que
  es ambigua): no son avisos, y una edicion no los pone bajo "the app
  CRASHES" (un form con el TSslContext de ICS lo decia en cada edicion:
  revision de la 1.12.0). }
function DesignerMetaLint(const AIsFmx: Boolean; const ALines: TArray<string>;
  out ANotas: TArray<string>; out AFalta: TFaltaTabla; out ASinJuez: Integer;
  AEsperaMs: Cardinal = ESPERA_TABLA_MS; const APas: string = ''): TArray<string>;

{ EL juez de una linea de propiedad de un form, ALhs = ARhs en un objeto de
  la clase AClase (su identidad): si la clase publica (o guarda por codigo)
  esa ruta y si el valor es de los que existen. '' = nada que decir - o no
  se puede saber, y entonces calla (la politica de silencio de arriba); si
  no, el aviso. AHoja, la propiedad final cuando se llego a ella (AHayHoja):
  su tipo. Estaba dentro del bucle del lint; delphi_designer set le pregunta
  ANTES de escribir (1.17.0). }
function JuzgaPropiedad(M: TMetaTable; const AClase, ALhs, ARhs: string;
  out AHoja: TPropRec; out AHayHoja: Boolean): string;
{ Una referencia a un componente de la clase ARefId (su identidad en M) NO cabe en una
  propiedad de tipo AHoja (una referencia, 'c'): su clase no es la del tipo ni una que
  descienda de ella. Lo que la tabla no conoce (el tipo) no se juzga. EL juez de una
  referencia: lo preguntan set y el cambio de clase (Lsp.DesignerEdit.TipoQueNoCasa) y el
  lint, que no lo preguntaba y decia CLEAN de un PopupMenu que apuntaba a un TMainMenu -
  el lector del IDE asigna la referencia sin mirar su clase (TPropFixup.ResolveReference)
  - (Z3a#5 de la revision de la 1.35). }
function ReferenciaQueNoCabe(M: TMetaTable; const ARefId: string; const AHoja: TPropRec): Boolean;
{ Si se llega a la hoja de ARuta (Font.Color) en un objeto de AClase (su
  identidad en M): una ruta publicada entera. Lo que la clase guarda por
  codigo, o un tipo que el fuente no deja leer, no llega. }
function LlegaALaHoja(M: TMetaTable; const AClase, ARuta: string): Boolean;
{ La pista de que ARuta es de la OTRA plataforma: la clase del MISMO nombre
  que AClase (su identidad en M), en la tabla del otro marco de la misma
  instalacion (VCL para un form FMX y al reves), la publica - Alignment en un
  TLabel FMX, Position.X en un TLabel VCL, Caption en un TButton FMX. Medido
  en Hermes (DSGN-087 de la 1.20): de los "no existe" de verdad, la mayoria
  eran de la otra plataforma, y la parecida por distancia decia Action por
  Caption y Hint.Color por Font.Color. La tabla del otro marco, sin esperar:
  si no esta, nada. '' si no. La dice el juez (JuzgaPropiedad: set, insert,
  el lint) y la mira la parecida de set. }
function PistaDelOtroMarco(M: TMetaTable; const AClase, ARuta: string): string;
{ La pista de que StyleLookup no va en AClase (su identidad en M): un objeto
  FMX que no desciende de TStyledControl (TRectangle, TLayout) se dibuja con
  sus propiedades y no toma piezas del estilo. Medido en Hermes (D8 de la
  1.29.3, 16-nov): con el DSGN-087 a secas probo StyleName, que se escribe
  pero solo NOMBRA el objeto dentro de un estilo, y tres ventanas salieron
  grises con borde negro. El juez es la cadena de ancestros de la tabla,
  nunca una lista de clases. '' si no es eso (otra ruta, la VCL, una clase
  con estilo o sin datos). La dicen JuzgaPropiedad (set, insert, el lint) y
  la mira la parecida de set, para no ofrecer StyleName. }
function PistaDeEstilo(M: TMetaTable; const AClase, ARuta: string): string;
type
  { LAS propiedades con las que un control guarda su sitio y su tamano, y el Align que no
    alinea: VCL Left, Top, Width, Height y alNone; FMX Position.X, Position.Y, Size.Width,
    Size.Height y None (el IDE escribe el tamano de FMX en Size: Width y Height son stored
    False). Gramatica nuestra, UNA, de lo que publica TControl en cada marco: lo dice su
    fuente, y ningun juez dice cual de sus propiedades es "su sitio". La nombraban a mano
    insert (el 10,10) y el orden de los alineados; la usa el cambio de clase (C1 de la 1.35) }
  TPropsDeSitio = record
    X, Y, W, H, SinAlinear: string;
  end;
{ (estaba en Lsp.DesignerEdit; aqui la pregunta tambien SitioFmxDeLeftTop, que la escribia
  a mano: R1b#8 de la 1.35) }
function PropsDeSitio(AFmx: Boolean): TPropsDeSitio;
{ EL sitio de un control FMX que AProp pide por Left o Top: Position.X o
  Position.Y; '' si no es eso (la VCL, otra propiedad, o una clase que no es
  un TControl FMX: en un no visual Left/Top son el sitio de su icono, que
  guarda TComponent). Lo preguntan set (DSGN-118) y el lint
  (SF_DSGN_FMX_LEFT_TOP_FMT); lo decidian los dos (3.7 de la 1.18.0, Hermes;
  R9 del revisor del paisaje de la 1.27). }
function SitioFmxDeLeftTop(M: TMetaTable; AIsFmx: Boolean; const AClase, AProp: string): string;
{ Si la ruta ALhs (PopupMenu.AutoPopup) pasa por una propiedad de clase que
  en el bloque de su objeto guarda una REFERENCIA a otro componente (ARefs:
  Lsp.DesignerBin.ReferenciasDeObjeto): esa propiedad (APrefijo) y el
  componente (ARef). Lo de detras es de ESE componente: el cargador lee la
  ruta antes de resolver las referencias - la propiedad aun esta vacia y el
  form no carga, o es el subcomponente que la referencia sustituye. Lo
  preguntan set y el lint (3.3 de la 1.18.0, medido: set lo escribia y el
  lint decia CLEAN). Sin la tabla, False: no se sabe. }
function RutaPorReferencia(M: TMetaTable; const AClase, ALhs: string;
  const ARefs: TArray<TReferenciaDeObjeto>; out APrefijo, ARef: string): Boolean;

{ Lo que toma una propiedad de tipo 'o' por su base (hecho B), como la lee
  TReader.ReadPropValue: un entero, o una de las constantes que registra su
  tipo (hecho I: clRed en un TColor); un Int64; un caracter; un numero; una
  cadena. '' si AValor (escrito como en el form) vale, o si la base no se
  sabe (calla); si no, lo que toma, para el mensaje, y AParecida la
  constante que quiso decir (' Did you mean clRed?'). Lo pregunta
  delphi_designer set antes de escribir. }
function BaseQueNoCasa(M: TMetaTable; const AHoja: TPropRec; const AValor: string;
  out AAviso: string;
  out AParecida: string): string;

{ Lo que toma el TIPO de una propiedad 'o' con constantes con nombre (un
  TColor, un TAlphaColor, un TCursor), sin mirar ningun valor: sus nombres
  y lo que su lector tambien carga. EL texto que da BaseQueNoCasa al negar
  uno, y el que da prop al describirla (1.20.1: prop decia solo el tipo y
  Flash tuvo que provocar DSGN-093 para saber cla*/cl*/xNN). '' si el tipo
  no registra constantes o la base no se sabe. }
function LoQueToma(M: TMetaTable; const AHoja: TPropRec): string;

// El mismo lint contra una tabla dada (las pruebas le dan la suya). APas, el
// .pas del form: con el se juzga tambien su raiz (ClaseDeJuezDeRaiz)
function LintConTabla(M: TMetaTable; const AIsFmx: Boolean;
  const ALines: TArray<string>; out ANotas: TArray<string>;
  const APas: string = ''): TArray<string>;
{ ...y cuantas lineas dejo SIN juicio (ASinJuez): sin aviso y sin hoja de
  tipo - lo que la clase guarda POR CODIGO (DefineProperties) o un tipo que el
  fuente no deja leer -. Su valor solo lo juzga el lector del IDE: con alguna,
  LintDeForm le pregunta (DSGN-061 de la 1.20; medido el 16-oct: en 4.938
  forms reales casi todos tienen alguna, y todas son de las guardadas por
  codigo). }
function LintConTablaYSinJuez(M: TMetaTable; const AIsFmx: Boolean;
  const ALines: TArray<string>; out ANotas: TArray<string>; out ASinJuez: Integer;
  const APas: string = ''): TArray<string>;

{ La clase contra la que se juzga la RAIZ de un form (su identidad en M): la
  primera de su cadena de ancestros que M conoce - TForm, TFrame,
  TDataModule... -, leida de APas (su texto, APasTexto, si ya se tiene); la
  suya propia no, que un TForm1 de una demo se llama igual. Una base del
  USUARIO (TBaseForm) la localiza EL MOTOR (Lsp.Herencia), nunca un barrido
  de la carpeta por nombre: con dos TBaseForm en la carpeta elegia el orden
  de ficheros, no el uses (medido el 15-oct-2026); y asi la base puede vivir
  en otra carpeta del proyecto; la que el mismo fichero declara antes, sin
  cualificar, es la suya sin preguntar. '' si no se llega (sin ajustes de proyecto
  no hay motor): no se juzga. APropias, las propiedades que publican las
  clases del USUARIO de esa cadena (la raiz incluida: un TBaseForm con su
  property Foo): la clase real las lee y la tabla no las conoce. La juzgan
  set y el lint (H8 de la 1.19.2). AConMotor False: sin el motor, la cadena
  para en una base del usuario de otra unidad (quien la pide tras cada
  escritura no espera a un motor). El lint que corre con el cerrojo de escribir
  cogido lo veda entero, se pida o no (Lsp.JuicioDeForms.LintDeForm: VedaElMotor; V173a
  de la 1.23.1, dos de sus jueces no pasaban el False). Nunca lanza. }
function ClaseDeJuezDeRaiz(M: TMetaTable; const APas, APasTexto, AClase: string;
  out APropias: TArray<TPropiedadDelUsuario>; AConMotor: Boolean = True): string;

type
  { Lo que el IDE disena en la raiz de un designer: una form, un frame u otro
    modulo (TDataModule, TWebModule, TService, TQuickRep...); rdDesconocida
    si no se pudo juzgar. }
  TRaizDeDiseno = (rdDesconocida, rdForm, rdFrame, rdModulo);

{ Lo que es para el IDE la raiz de AClase (de APas; su texto, APasTexto, si
  ya se tiene): la categoria de su clase juez (ClaseDeJuezDeRaiz: la primera
  de su cadena que M conoce, por el motor si sale de la unidad) por la
  jerarquia de M - desciende del frame o de la form del marco, o es otro
  modulo -, y ADesignClass, lo que el IDE escribe en el <DesignClass> del
  .dproj y en el comentario Form: X de su entrada del .dpr: '' en una form, DesignClassDeFrame en
  un frame, la clase juez en un modulo. Medido el 18-oct-2026 contra las 654
  unidades con designer de los .dproj de los Samples: coincide en 640; en 6
  el IDE nombra la base del usuario (TdmlMainComp por TDataModule), en 1
  TDataModule por TDSServerModule, y las 8 de TAndroidService, que la tabla
  no tiene, no se juzgan. rdDesconocida si la cadena no llega a ninguna que
  M conozca, o la que llega no es un componente: ACorte, la clase en la que
  se acaba lo que se sabe. Nunca lanza. }
function RaizDeDiseno(M: TMetaTable; const APas, APasTexto, AClase: string;
  out ADesignClass, ACorte: string): TRaizDeDiseno;
{ El <DesignClass> que escribe el IDE en un frame, el de todos (los 7 de los
  Samples): el TFrame del marco, no su base. Su lector, RaizDeDesignClass. }
function DesignClassDeFrame(AFmx: Boolean): string;
{ La inversa de lo que escribe RaizDeDiseno: lo que es una raiz por el
  <DesignClass> que el IDE ya escribio ('' = una form). }
function RaizDeDesignClass(const ADesignClass: string): TRaizDeDiseno;

{ Entre las que publica el usuario (ClaseDeJuezDeRaiz), la llamada ANombre. }
function PropiedadDelUsuarioLlamada(const APropias: TArray<TPropiedadDelUsuario>;
  const ANombre: string; out AProp: TPropiedadDelUsuario): Boolean;
function PublicaElUsuario(const APropias: TArray<TPropiedadDelUsuario>; const ANombre: string): Boolean;

{ La hoja con la que set juzga el VALOR de una propiedad que publica una clase
  del USUARIO (AProp): su tipo escrito, resuelto por los mismos jueces que
  los de la tabla - un tipo del compilador (TipoIntrinseco: Integer, string,
  Boolean...), uno que la tabla conoce por su nombre (TAlign, TColor, TFont;
  si lo declaran varias unidades no se sabe cual), o un enumerado o conjunto
  declarado en la unidad de esa clase (sus miembros, por el lector). '' con
  AHoja lista para el resto del juicio de set (su base, su clase); AJuzgado =
  el valor ya se juzgo aqui (un enumerado del usuario: la tabla no lo tiene)
  y AHoja.Kind queda en '?' para que nadie lo vuelva a juzgar. Si no, lo que
  se dice: el valor no es de ese tipo, o el tipo no lo puede juzgar nadie
  (una clase del usuario: delphi_edit). Se negaba todo como "no existe en
  TForm" (1.19.2). Nunca lanza. }
function HojaDelUsuario(M: TMetaTable; const AProp: TPropiedadDelUsuario; const AValor: string;
  out AHoja: TPropRec; out AJuzgado: Boolean): string;

type
  { Lo que el LECTOR del IDE (el renderizador: lee la raiz en su form, o en su
    frame) no ve de la RAIZ de un designer: la clase juez de la raiz
    (ClaseDeJuezDeRaiz), lo que publican las clases del usuario de su cadena
    y, si la cadena se corto sin juez, la clase en la que se corto. }
  TRaizParaElLector = record
    Tabla: TMetaTable;
    Juez: string;          // su identidad en Tabla; '' si no se llego
    Desconocida: string;   // el ancestro en el que se corto sin juez
    Clase: string;         // para decirla: el nombre del juez, o la desconocida
    Propias: TArray<TPropiedadDelUsuario>;
  end;

{ La raiz de ADesigner para el lector: su .pas por el nombrador y la tabla
  de su marco, sin esperarla. Vacia sin .pas o sin tabla. Nunca lanza. }
function RaizParaElLector(const ADesigner, AClaseRaiz: string; AIsFmx: Boolean): TRaizParaElLector;

{ Si lo que el lector se salto de la RAIZ, la propiedad AProp (ruta con
  punto), es de su clase y no de ASustituto, la clase en la que la lee (TForm,
  TFrame): su "no existe" es del lector, no del form - la raiz de un
  TQuickRep, un TForm3D, un TWebModule, un modulo de datos FMX (la corpus del
  18-oct-2026). Lo juzga la tabla: la clase juez la publica o la guarda por
  codigo, y el sustituto no. Si la cadena se corto en una clase que la tabla
  no conoce (un TAndroidService), no se puede juzgar: tambien es del lector. }
function DeLaRaizQueElLectorNoVe(const R: TRaizParaElLector; const ASustituto, AProp: string): Boolean;

{ Por que una clase no esta en la tabla M: no existe para ella (DSGN-015),
  o dos unidades la declaran con otras publicadas (DSGN-056). Lo dicen info,
  prop e insert de delphi_designer. AAnterior: la nota de que M es la tabla
  de ANTES de un cambio en el fuente (TFaltaTabla.Anterior, DSGN-205), que va
  detras: una unidad recien escrita es justo lo que esa tabla aun no tiene. }
function ClaseQueNoEsta(M: TMetaTable; const AClass, AFramework: string;
  const AAnterior: string = ''): string;

{ Una negativa que sale de la tabla, con la nota de que esa tabla es de antes
  del ultimo cambio del fuente (DSGN-205, AAnterior) cuando lo es: la nota dice
  que un "not in the table", "does not publish" o "no unit registers" puede ser
  viejo, y solo la llevaba el primero (revisor del paisaje de la 1.31). La
  componen la clase que no esta, prop y set. La nota, por
  NotaDeHallazgoConLaTablaDeAntes (que pide la tabla de ahora). }
function ConLaTablaDeAntes(const ANegativa, AAnterior: string): string;

{ La nota DSGN-205 de un HALLAZGO juzgado con la tabla de antes (AAnterior, la
  de TFaltaTabla.Anterior; '' si contesto la vigente) y, con ella, la tabla de
  ahora pedida sin esperar a la pausa (PideLaTablaDeAhora): lo que la de antes
  dice que no hay puede ser lo que trajo el cambio (una clase nueva en un .pas
  que ya estaba no cambia la cuenta de unidades). O una errata, y entonces la
  generacion sobra: una por cambio del fuente, la de ahora ya no es "de antes".
  UNA casa para quien pega la nota a un hallazgo: la negativa de info, prop,
  insert y set (ConLaTablaDeAntes), el lint de un form (Lsp.JuicioDeForms) y
  check-binding con algo que no cuadra (revisores del paisaje de la 1.31.1: el
  lint la pegaba sin pedir nada y su negativa se repetia diez minutos). }
function NotaDeHallazgoConLaTablaDeAntes(const AAnterior: string): string;

{ The framework table of the ACTIVE Delphi - what delphi_designer asks about
  classes, published properties and enum members. nil when there is none
  (that install has no source, it is still being generated after
  AEsperaMs, its generation failed or it cannot be read): AFalta then says
  which, ready for the agent. Never raises. }
function MetaTable(const AIsFmx: Boolean; out AFalta: TFaltaTabla;
  AEsperaMs: Cardinal = ESPERA_TABLA_MS): TMetaTable;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.RegularExpressions,
  System.IOUtils,
  Lsp.Texts,
  Lsp.Discovery,       // DiscoverRadStudio: el Delphi activo
  Lsp.DesignerMetaGen, // la tabla de ese Delphi, sacada de su fuente
  Lsp.Guard, // ReadPathDenied: la puerta de leer el .pas del form
  Lsp.PascalDecl, // EL lector de clases: la raiz y sus bases
  Lsp.Pascal,
  Lsp.Herencia, // LA cadena de ancestros por el motor (la base de la raiz)
  Lsp.DesignerForma, // UnidadDeDesigner: el .pas de un designer (RaizParaElLector)
  Lsp.Args,
  Lsp.Listas, // ExtractoDeLinea: la cita de una linea en una respuesta
  Lsp.Lineas,
  Lsp.MemoriaDeLaLlamada, // EsperaDelCliente
  Lsp.Puertas; // LeeTexto: la puerta de leer

type
  TJubilada = record
    Tabla: TMetaTable;
    Tick: UInt64;
  end;

const
  { Lo que vive una tabla sustituida (otra huella del mismo Delphi y marco)
    despues de sustituirse: quien la tuviera en la mano la usa unos
    milisegundos (un lint, un info). La de VCL ocupa ~95 MB leida (medido el
    3-oct-2026): se quedaban todas hasta el final, una mas por regeneracion. }
  VIDA_JUBILADA_MS = 5 * 60000;

var
  GMetaLock: TObject;
  // las tablas ya leidas, por su fichero (una huella nueva es otro fichero),
  // y las sustituidas que esperan su hora; todo bajo GMetaLock
  GTablas: TObjectDictionary<string, TMetaTable>;
  GJubiladas: TList<TJubilada>;

// Bajo GMetaLock: las leidas de esa instalacion y marco que no son AFichero
// se retiran, y se liberan las retiradas que ya cumplieron
procedure JubilaLocked(const AFichero: string);
var
  V, B, H, V2, B2, H2: string;
  M, M2: TMarcoDisenador;
  G, G2: Integer;
  J: TJubilada;
begin
  if LeeNombreDeTabla(AFichero, V, B, M, H, G) then
    for var K in GTablas.Keys.ToArray do
      if not SameText(K, AFichero) and LeeNombreDeTabla(K, V2, B2, M2, H2, G2) and
         SameText(V, V2) and (M = M2) then
      begin
        J.Tabla := GTablas.ExtractPair(K).Value;
        J.Tick := TThread.GetTickCount64;
        GJubiladas.Add(J);
      end;
  for var I := GJubiladas.Count - 1 downto 0 do
    if TThread.GetTickCount64 - GJubiladas[I].Tick > VIDA_JUBILADA_MS then
    begin
      GJubiladas[I].Tabla.Free;
      GJubiladas.Delete(I);
    end;
end;

function MetaTable(const AIsFmx: Boolean; out AFalta: TFaltaTabla;
  AEsperaMs: Cardinal): TMetaTable;
var
  Info: TRadStudioInfo;
  Fichero, Detalle, Nombre: string;
  Marco: TMarcoDisenador;
  Anterior: Boolean;
begin
  Result := nil;
  AFalta := Default(TFaltaTabla);
  try
    Info := DiscoverRadStudio;
    Nombre := Trim(Info.DelphiName + ' ' + Info.Version);
    if Nombre = '' then
      Nombre := 'RAD Studio';
    if AIsFmx then
      Marco := mdFmx
    else
      Marco := mdVcl;
    case TablaDeInstalacion(Info, Marco, (if AEsperaMs = 0 then 0 else Cardinal(EsperaDelCliente(AEsperaMs))),
      Fichero, Detalle, Anterior) of
      etSinFuente:
        begin
          AFalta.Negativa := MsgFmt(SR_DESIGNER_SIN_FUENTE_FMT, [Nombre]);
          AFalta.Razon := MsgFmt(SF_DSGN_RAZON_SIN_FUENTE_FMT, [Nombre]);
          Exit;
        end;
      etGenerandose:
        begin
          AFalta.Negativa := MsgFmt(SR_DESIGNER_GENERANDOSE_FMT, [Nombre]);
          AFalta.Razon := MsgFmt(SF_DSGN_RAZON_GENERANDOSE_FMT, [Nombre]);
          Exit;
        end;
      etFallo:
        begin
          AFalta.Negativa := MsgFmt(SR_DESIGNER_TABLA_FALLO_FMT,
            [Nombre, Detalle, MINUTOS_REINTENTO_TABLA]);
          AFalta.Razon := MsgFmt(SF_DSGN_RAZON_FALLO_FMT, [Nombre, Detalle]);
          Exit;
        end;
    end;
    if Anterior then
      AFalta.Anterior := MsgFmt(SN_DSGN_TABLA_ANTERIOR_FMT, [Nombre]);
    // Lazy: the facts become dictionaries once per table file, on the first
    // designer call that needs them, never at startup (hermes, release audit
    // 2026-08-26, P2.9), under a lock
    TMonitor.Enter(GMetaLock);
    try
      // (AnsiLowerCase y no ClaveDeRuta, a proposito: las claves son NUESTROS
      // ficheros de tablas, con nombres ASCII de su nombrador, y JubilaLocked las
      // vuelve a leer con LeeNombreDeTabla; ninguna ruta del agente pasa por aqui)
      if not GTablas.TryGetValue(AnsiLowerCase(Fichero), Result) then
      begin
        Result := TMetaTable.DeFichero(Fichero);
        Result.Marco := UpperCase(MarcoDe(AIsFmx));
        GTablas.Add(AnsiLowerCase(Fichero), Result);
        JubilaLocked(AnsiLowerCase(Fichero));
      end;
    finally
      TMonitor.Exit(GMetaLock);
    end;
  except
    // el fichero purgado por otro proceso entre mirarlo y leerlo, un disco...
    on E: Exception do
    begin
      Result := nil;
      AFalta.Negativa := MsgFmt(SR_DESIGNER_TABLA_ERROR_FMT, [E.Message]);
      AFalta.Razon := MsgFmt(SF_DSGN_RAZON_ERROR_FMT, [E.Message]);
    end;
  end;
end;

const
  SEP_CLAVE_PROP = '|';

function ClaveProp(const AClase, ANombre: string): string;
begin
  Result := ClaveDeIdentificador(AClase) + SEP_CLAVE_PROP + ClaveDeIdentificador(ANombre);
end;

function ClaseDeClaveProp(const AClave: string): string;
var
  P: Integer;
begin
  P := Pos(SEP_CLAVE_PROP, AClave);
  if P = 0 then
    Exit('');
  Result := Copy(AClave, 1, P - 1);
end;

const
  { una clase AMBIGUA en la tabla en memoria (Ambiguas): su nombre y las
    unidades que la declaran, juntos por este separador al cargarla y leidos
    por AmbiguaEnPartes. Se partian a mano en dos sitios (WHEN SEEN de F1 de
    la 1.29) }
  SEP_AMBIGUA = '|';

function AmbiguaEnPartes(const A: string; out ANombre, AUnidades: string): Boolean;
begin
  var P := A.IndexOf(SEP_AMBIGUA);
  Result := P >= 0;
  if Result then
  begin
    ANombre := A.Substring(0, P);
    AUnidades := A.Substring(P + 1);
  end
  else
  begin
    ANombre := A;
    AUnidades := '';
  end;
end;

function UnidadesDeAmbigua(const A: string): string;
var
  Nombre: string;
begin
  AmbiguaEnPartes(A, Nombre, Result);
end;

constructor TMetaTable.Create(const AFacts: array of string);
var
  F, Names, Formas: string;
  P: TArray<string>;
  R: TPropRec;
  L: TList<string>;
begin
  inherited Create;
  Classes := TDictionary<string, string>.Create;
  PorNombre := TDictionary<string, string>.Create;
  IdEscrito := TDictionary<string, string>.Create;
  Props := TDictionary<string, TPropRec>.Create;
  PropNames := TDictionary<string, string>.Create;
  Enums := TDictionary<string, string>.Create;
  EnumShow := TDictionary<string, string>.Create;
  Sets := TDictionary<string, string>.Create;
  SetShow := TDictionary<string, string>.Create;
  Padres := TDictionary<string, string>.Create;
  Hijas := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  Definidas := TDictionary<string, string>.Create;
  Ambiguas := TDictionary<string, string>.Create;
  TextoEsNombre := TDictionary<string, Boolean>.Create;
  Registradas := TDictionary<string, Boolean>.Create;
  Presentaciones := TDictionary<string, string>.Create;
  Bases := TDictionary<string, string>.Create;
  Constantes := TDictionary<string, string>.Create;
  ConstantesShow := TDictionary<string, string>.Create;
  FormasAbiertas := TDictionary<string, string>.Create;
  Estilos := TDictionary<string, string>.Create;
  Firmas := TDictionary<string, string>.Create;
  for F in AFacts do
  begin
    P := F.Split([' ']);
    if Length(P) < 2 then
      Continue;
    if (P[0] = 'C') then
    begin
      Classes.AddOrSetValue(ClaveDeIdentificador(P[1]), NombreDeIdDeTipo(P[1]));
      IdEscrito.AddOrSetValue(ClaveDeIdentificador(P[1]), P[1]);
      if not PorNombre.ContainsKey(ClaveDeIdentificador(NombreDeIdDeTipo(P[1]))) then
        PorNombre.Add(ClaveDeIdentificador(NombreDeIdDeTipo(P[1])), ClaveDeIdentificador(P[1]));
    end
    else if (P[0] = 'P') and (Length(P) >= 4) then
    begin
      R.Kind := P[3][1];
      if Length(P) >= 5 then
        R.TypeId := P[4]
      else
        R.TypeId := '?';
      R.TypeName := NombreDeIdDeTipo(R.TypeId);
      R.Name := P[2];
      Props.AddOrSetValue(ClaveProp(P[1], P[2]), R);
      if PropNames.TryGetValue(ClaveDeIdentificador(P[1]), Names) then
      begin
        if Length(Names) < 200 then
          PropNames[ClaveDeIdentificador(P[1])] := Names + ', ' + P[2]
        else if not Names.EndsWith('...') then
          PropNames[ClaveDeIdentificador(P[1])] := Names + '...';
      end
      else
        PropNames.Add(ClaveDeIdentificador(P[1]), P[2]);
    end
    else if (P[0] = 'E') and (Length(P) >= 3) then
    begin
      Enums.AddOrSetValue(ClaveDeIdentificador(P[1]), ',' + ClaveDeIdentificador(P[2]) + ',');
      EnumShow.AddOrSetValue(ClaveDeIdentificador(P[1]), P[2].Replace(',', ', '));
    end
    else if (P[0] = 'S') and (Length(P) >= 3) then
    begin
      Sets.AddOrSetValue(ClaveDeIdentificador(P[1]), ',' + ClaveDeIdentificador(P[2]) + ',');
      SetShow.AddOrSetValue(ClaveDeIdentificador(P[1]), P[2].Replace(',', ', '));
    end
    else if (P[0] = 'N') and (Length(P) >= 3) then
      // el nombre que escribe un form es de OTRA que la primera C (la
      // registrada en la paleta, la que no es un modulo...): van al final
      PorNombre.AddOrSetValue(ClaveDeIdentificador(P[1]), ClaveDeIdentificador(P[2]))
    else if (P[0] = 'T') and (Length(P) >= 3) then
      TextoEsNombre.AddOrSetValue(ClaveDeIdentificador(P[1]), P[2] = '1')
    else if (P[0] = 'R') and (Length(P) >= 2) then
      Registradas.AddOrSetValue(ClaveDeIdentificador(P[1]), True)
    else if (P[0] = 'U') and (Length(P) >= 3) then
    begin
      var Antes: string;
      if Presentaciones.TryGetValue(ClaveDeIdentificador(P[1]), Antes) then
        Presentaciones[ClaveDeIdentificador(P[1])] := Antes + ',' + P[2]
      else
        Presentaciones.Add(ClaveDeIdentificador(P[1]), P[2]);
    end
    else if (P[0] = 'B') and (Length(P) >= 3) then
      Bases.AddOrSetValue(ClaveDeIdentificador(P[1]), LowerCase(P[2]))
    else if (P[0] = 'I') and (Length(P) >= 3) then
    begin
      // '*' cualquiera; '*a,b' abierta (esos nombres y algo mas); 'a,b' esos;
      // detras de ';', las formas de la abierta
      Names := P[2];
      // por EL que las separa (Lsp.DesignerMetaGen.SeparaFormas)
      SeparaFormas(Names, Formas);
      if Formas <> '' then
        FormasAbiertas.AddOrSetValue(ClaveDeIdentificador(P[1]), Formas);
      if Names.StartsWith('*') then
        Delete(Names, 1, 1);
      if Names = '' then
        Constantes.AddOrSetValue(ClaveDeIdentificador(P[1]), '*')
      else
        Constantes.AddOrSetValue(ClaveDeIdentificador(P[1]),
          IfThen(P[2].StartsWith('*'), '*', '') + ',' + ClaveDeIdentificador(Names) + ',');
      ConstantesShow.AddOrSetValue(ClaveDeIdentificador(P[1]), Names.Replace(',', ', '));
    end
    else if (P[0] = 'K') and (Length(P) >= 3) and (Length(P[2]) = 2) then
      Estilos.AddOrSetValue(ClaveDeIdentificador(P[1]), P[2])
    else if (P[0] = 'F') and (Length(P) >= 3) then
      Firmas.AddOrSetValue(ClaveDeIdentificador(P[1]), P[2])
    else if (P[0] = 'X') and (Length(P) >= 3) then
      Ambiguas.AddOrSetValue(ClaveDeIdentificador(P[1]), P[1] + SEP_AMBIGUA + P[2])
    else if (P[0] = 'D') and (Length(P) >= 3) then
      Definidas.AddOrSetValue(ClaveProp(P[1], P[2]), P[2])
    else if (P[0] = 'H') and (Length(P) >= 3) then
    begin
      Padres.AddOrSetValue(ClaveDeIdentificador(P[1]), ClaveDeIdentificador(P[2]));
      if not Hijas.TryGetValue(ClaveDeIdentificador(P[2]), L) then
      begin
        L := TList<string>.Create;
        Hijas.Add(ClaveDeIdentificador(P[2]), L);
      end;
      L.Add(ClaveDeIdentificador(P[1]));
    end;
  end;
end;

destructor TMetaTable.Destroy;
begin
  Estilos.Free;
  Firmas.Free;
  FormasAbiertas.Free;
  ConstantesShow.Free;
  Constantes.Free;
  Bases.Free;
  TextoEsNombre.Free;
  Presentaciones.Free;
  Registradas.Free;
  Ambiguas.Free;
  Definidas.Free;
  Hijas.Free;
  Padres.Free;
  Sets.Free;
  SetShow.Free;
  EnumShow.Free;
  Enums.Free;
  PropNames.Free;
  Props.Free;
  IdEscrito.Free;
  PorNombre.Free;
  Classes.Free;
  inherited;
end;

function TMetaTable.PublicadasDeLaFamilia(const AClase: string): string;
var
  Nombres: TDictionary<string, Boolean>;
  Lista: string;
begin
  Lista := '';
  Nombres := TDictionary<string, Boolean>.Create;
  try
    RecorreFamilia(AClase,
      function(const C: string): Boolean
      var
        L: string;
      begin
        if PropNames.TryGetValue(C, L) then
          for var X in L.Split([', ']) do
          begin
            // PropNames va cortada con '...' PEGADO al ultimo nombre ('Foo...')
            var N := X;
            if N.EndsWith('...') then
              N := N.Substring(0, N.Length - 3);
            if (N <> '') and not Nombres.ContainsKey(ClaveDeIdentificador(N)) then
            begin
              Nombres.Add(ClaveDeIdentificador(N), True);
              if Lista = '' then
                Lista := N
              else
                Lista := Lista + ', ' + N;
            end;
          end;
        Result := Length(Lista) >= 200;
      end);
    Result := Lista;
    if Length(Result) >= 200 then
      Result := Result + '...';
  finally
    Nombres.Free;
  end;
end;

procedure TMetaTable.RecorreFamilia(const AClase: string; const AVisita: TVisitaClase);
var
  Cola: TQueue<string>;
  Vistas: TDictionary<string, Boolean>;
  Hs: TList<string>;
  C: string;
begin
  Cola := TQueue<string>.Create;
  Vistas := TDictionary<string, Boolean>.Create;
  try
    C := ClaveDeIdentificador(AClase);
    Cola.Enqueue(C);
    Vistas.Add(C, True);
    while Cola.Count > 0 do
    begin
      C := Cola.Dequeue;
      if AVisita(C) then
        Exit;
      if Hijas.TryGetValue(C, Hs) then
        for var H in Hs do
          if not Vistas.ContainsKey(H) then
          begin
            Vistas.Add(H, True);
            Cola.Enqueue(H);
          end;
    end;
  finally
    Vistas.Free;
    Cola.Free;
  end;
end;

function TMetaTable.EsObjetoPropio(const ATipo: string): Boolean;
begin
  Result := Classes.ContainsKey(ClaveDeIdentificador(ATipo)) and not Desciende(ATipo, ID_COMPONENTE);
end;

function TMetaTable.ClaseDeNombre(const ANombre: string; out AId: string): Boolean;
var
  L: string;
begin
  AId := '';
  L := ClaveDeIdentificador(ANombre.Trim);
  if EsIdDeTipo(L) then
  begin
    Result := Classes.ContainsKey(L);
    if Result then
      AId := L;
    Exit;
  end;
  // con su unidad delante, como lo escribe Pascal (FMX.Grid.TColumn): la
  // identidad Unidad:Clase (IdDeTipo). El nombre de una clase no lleva puntos y
  // el de una unidad si; asi se pedia la que dos unidades declaran (DSGN-056) y
  // salia DSGN-015 (informe de campo del 3-dic-2026, Tee.Grid.Columns.TColumn).
  // Pero una clase ANIDADA tambien lleva puntos (TGridPanelLayout.TColumnCollection,
  // el nombre con su contenedor que escribe la tabla y que DSGN-155 manda pedir):
  // cada punto se prueba como frontera unidad/clase contra la tabla, que es el
  // juez, y si ninguno casa, el nombre entero (revisor del paisaje de la 1.31:
  // partir siempre por el ultimo dejo sin encontrar las anidadas)
  var Punto := L.IndexOf('.');
  while Punto > 0 do
  begin
    var Id := IdDeTipo(L.Substring(0, Punto), L.Substring(Punto + 1));
    if Classes.ContainsKey(Id) then
    begin
      AId := Id;
      Exit(True);
    end;
    Punto := L.IndexOf('.', Punto + 1);
  end;
  if Ambiguas.ContainsKey(L) then
    Exit(False);
  Result := PorNombre.TryGetValue(L, AId);
end;

function IdDelControl(AFmx: Boolean): string;
begin
  Result := (if AFmx then ID_FMX_CONTROL else ID_VCL_CONTROL);
end;

function IdDelFrame(AFmx: Boolean): string;
begin
  Result := (if AFmx then ID_FMX_FRAME else ID_VCL_FRAME);
end;

function TMetaTable.ClaseDeNombreEscrito(const ANombre: string; out AId: string): Boolean;
begin
  Result := ClaseDeNombre(ANombre, AId);
  if not Result and (UltimoTrozo(ANombre.Trim) <> ANombre.Trim) then
    Result := ClaseDeNombre(UltimoTrozo(ANombre.Trim), AId);
end;

function TMetaTable.DefinidaPorCodigo(const AClase, ANombre: string): Boolean;
var
  C: string;
begin
  // los que lee un ayudante para alguna clase del marco ('D * Font.Size')
  if Definidas.ContainsKey(ClaveProp('*', ANombre)) then
    Exit(True);
  for C in CadenaDe(AClase) do
    if Definidas.ContainsKey(ClaveProp(C, ANombre)) or Definidas.ContainsKey(ClaveProp(C, '*')) then
      Exit(True);
  Result := False;
end;

function TMetaTable.CadenaDe(const AClase: string): TArray<string>;
var
  C: string;
begin
  Result := [];
  C := ClaveDeIdentificador(AClase);
  while (C <> '') and (Length(Result) < 64) do
  begin
    Result := Result + [C];
    // la clave y la salida en variables distintas: un out de string se vacia
    // ANTES de la llamada, y con la misma la clave llegaria vacia
    var Padre: string;
    if not Padres.TryGetValue(C, Padre) then
      Break;
    C := Padre;
  end;
end;

function TMetaTable.TextoSigueAlNombre(const AClase: string): Boolean;
begin
  Result := False;
  for var C in CadenaDe(AClase) do
    if TextoEsNombre.TryGetValue(C, Result) then
      Break;
  // el SetName de TControl solo lo hace con csSetCaption en su ControlStyle
  // (TControlListButton lo quita y publica Caption: revision de la 1.17.0)
  if Result and Desciende(AClase, ID_VCL_CONTROL) then
    Result := EstiloDe(AClase, 1) <> '-';
end;

function TMetaTable.RegistradaAlEjecutar(const AClase: string): Boolean;
begin
  Result := Registradas.ContainsKey(ClaveDeIdentificador(AClase));
end;

function TMetaTable.UnidadesDePresentacion(const AClase: string): TArray<string>;
var
  L: string;
begin
  if Presentaciones.TryGetValue(ClaveDeIdentificador(AClase), L) then
    Result := L.Split([','])
  else
    Result := [];
end;

function TMetaTable.UnidadesQuePoneElIde(const AClase: string): TArray<string>;
var
  Cadena, Todas: TArray<string>;
begin
  Result := [];
  // la cadena por EL recorrido (CadenaDe), de su ancestro mas alto hacia ella: el orden en que
  // las escribe el IDE (FMX.Controls.Presentation, FMX.StdCtrls)
  Cadena := CadenaDe(AClase);
  Todas := [];
  for var I := High(Cadena) downto 0 do
    Todas := Todas + [UnidadDe(Cadena[I])];
  Todas := Todas + UnidadesDePresentacion(AClase);
  for var U in Todas do
    if (U <> '') and not SameText(U, UNIDAD_IMPLICITA) and not MatchText(U, Result) then
      Result := Result + [U];
end;

function TMetaTable.UnidadDe(const AId: string): string;
var
  Escrito: string;
begin
  if EsIdDeTipo(AId) and IdEscrito.TryGetValue(AId, Escrito) then
    Result := UnidadDeIdDeTipo(Escrito)
  else
    Result := '';
end;

function TMetaTable.EstiloDe(const AClase: string; ABandera: Integer): Char;
var
  E: string;
begin
  for var C in CadenaDe(AClase) do
    if Estilos.TryGetValue(C, E) and (E[ABandera + 1] <> '.') then
      Exit(E[ABandera + 1]);
  Result := '.';
end;

function TMetaTable.AceptaControles(const AClase: string): Boolean;
begin
  Result := EstiloDe(AClase, 0) <> '-';
end;

function TMetaTable.Desciende(const AClase, AAncestro: string): Boolean;
var
  Meta: string;
begin
  Meta := ClaveDeIdentificador(AAncestro);
  for var C in CadenaDe(AClase) do
    if C = Meta then
      Exit(True);
  Result := False;
end;

function TMetaTable.DefinidasDeLaCadena(const AClase: string): TArray<string>;
var
  C: string;
  Lista: TList<string>;
begin
  Lista := TList<string>.Create;
  try
    for C in CadenaDe(AClase) do
      for var Par in Definidas do
        if Par.Key.StartsWith(ClaveProp(C, '')) and not Lista.Contains(Par.Value) then
          Lista.Add(Par.Value);
    Result := Lista.ToArray;
  finally
    Lista.Free;
  end;
end;

class function TMetaTable.DeFichero(const AFichero: string): TMetaTable;
begin
  // la tabla la escribe el generador en la casa del servidor (Lsp.DesignerMetaGen)
  Result := TMetaTable.Create(LineasDelTexto(LeeTexto(AFichero, [ltCasa])));
end;

function TMetaTable.PublicadaEnDescendiente(const AClase, AProp: string;
  out ADescendiente: string; out ANoCoinciden: Boolean): Boolean;
var
  Raiz, Prop, Hallada, Tipo: string;
  Varios: Boolean;
begin
  // la primera por generaciones, sin contar a AClase (la de la clave, para
  // el cierre: un parametro const no se captura)
  Raiz := ClaveDeIdentificador(AClase);
  Prop := AProp;
  Hallada := '';
  Varios := False;
  RecorreFamilia(AClase,
    function(const C: string): Boolean
    begin
      var P: TPropRec;
      if (C <> Raiz) and Props.TryGetValue(ClaveProp(C, Prop), P) then
      begin
        if Hallada = '' then
        begin
          Hallada := C;
          Tipo := ClaveDeIdentificador(P.TypeId);
        end
        else
          Varios := ClaveDeIdentificador(P.TypeId) <> Tipo;
      end;
      Result := Varios;
    end);
  ADescendiente := Hallada;
  ANoCoinciden := Varios;
  Result := Hallada <> '';
end;

function ClaseQueNoEsta(M: TMetaTable; const AClass, AFramework: string;
  const AAnterior: string): string;
var
  A: string;
begin
  var Nombre, Unidades, Id: string;
  // con una unidad delante que no la declara (Vcl.Foo.TButton): la clase sola, la
  // que tiene la tabla, dice donde esta - salia DSGN-015, "un typo o una clase que no
  // esta instalada", de una que si lo esta (K16 del cierre de la 1.32.0). Lo de
  // detras del ultimo punto, por la tabla, que es el juez: una anidada que no esta
  // sigue en DSGN-015
  // (por EL lector del ultimo trozo, Lsp.Pascal.UltimoTrozo: P8 de la 1.35)
  var Sola := UltimoTrozo(AClass.Trim).Trim;
  if M.Ambiguas.TryGetValue(ClaveDeIdentificador(AClass.Trim), A) and AmbiguaEnPartes(A, Nombre, Unidades) then
    Result := MsgFmt(SR_DESIGNER_CLASE_AMBIGUA_FMT, [Nombre, UpperCase(AFramework), Unidades])
  else if (Sola <> AClass.Trim) and M.Ambiguas.TryGetValue(ClaveDeIdentificador(Sola), A) and
    AmbiguaEnPartes(A, Nombre, Unidades) then
    Result := MsgFmt(SR_DESIGNER_CLASE_AMBIGUA_FMT, [Nombre, UpperCase(AFramework), Unidades])
  else if (Sola <> AClass.Trim) and (Sola <> '') and M.ClaseDeNombre(Sola, Id) and M.IdEscrito.TryGetValue(Id, A) and
    EsIdDeTipo(A) then
    Result := MsgFmt(SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT, [AClass.Trim, UpperCase(AFramework),
      NombreDeIdDeTipo(A), UnidadDeIdDeTipo(A)])
  else
    Result := MsgFmt(SR_DESIGNER_CLASS_FMT, [AClass, UpperCase(AFramework)]);
  // la tabla que contesto es de antes del ultimo cambio en el fuente: la clase
  // de una unidad recien escrita aun no esta, y se dice (sin la nota, un agente
  // lo tomo por "la tabla no ve unidades nuevas hasta reiniciar"; informe de
  // campo del 3-dic-2026: DSGN-015 a los 84 s de crear la unidad)
  Result := ConLaTablaDeAntes(Result, AAnterior);
end;

function ConLaTablaDeAntes(const ANegativa, AAnterior: string): string;
begin
  Result := ANegativa;
  var Nota := NotaDeHallazgoConLaTablaDeAntes(AAnterior);
  if Nota <> '' then
    Result := Result + ' ' + Nota;
end;

function NotaDeHallazgoConLaTablaDeAntes(const AAnterior: string): string;
begin
  Result := AAnterior;
  if AAnterior <> '' then
    PideLaTablaDeAhora(DiscoverRadStudio); // no espera ni lanza
end;

function DesignerMetaLint(const AIsFmx: Boolean; const ALines: TArray<string>;
  out ANotas: TArray<string>; out AFalta: TFaltaTabla; out ASinJuez: Integer;
  AEsperaMs: Cardinal; const APas: string): TArray<string>;
var
  M: TMetaTable;
begin
  Result := nil;
  ANotas := nil;
  ASinJuez := 0;
  M := MetaTable(AIsFmx, AFalta, AEsperaMs);
  if M = nil then
    Exit;
  try
    Result := LintConTablaYSinJuez(M, AIsFmx, ALines, ANotas, ASinJuez, APas);
  except
    on E: Exception do
    begin
      Result := nil;
      ANotas := nil;
      ASinJuez := 0;
      AFalta.Negativa := MsgFmt(SR_DESIGNER_TABLA_ERROR_FMT, [E.Message]);
      AFalta.Razon := MsgFmt(SF_DSGN_RAZON_ERROR_FMT, [E.Message]);
    end;
  end;
end;

{ EL juicio del valor de un enumerado (ASet False) o de un conjunto de tipo
  ATipo, con sus miembros como se ensenan (AMiembros; [] = no se saben: solo
  la forma). Un enumerado es UN identificador, o Tipo.valor con el nombre del
  tipo; un conjunto va entre corchetes, de miembros sueltos. La tabla
  (JuzgaHoja) y un tipo de una clase del usuario (HojaDelUsuario) lo juzgaban
  cada uno a su modo, y la pista de un conjunto sin corchetes era el valor en
  uno y el primer miembro en el otro (S19, A32 de la 1.23). '' = vale. }
function JuzgaMiembros(ASet: Boolean; const AValor, ATipo: string;
  const AMiembros: TArray<string>): string;

  function EnLista(const AV: string): Boolean;
  begin
    if Length(AMiembros) = 0 then
      Exit(True); // no se saben: no se puede decir que no
    for var Mi in AMiembros do
      if MismoIdentificador(Mi, AV) then
        Exit(True);
    Result := False;
  end;

  function Lista: string;
  begin
    if Length(AMiembros) = 0 then
      Exit('?');
    Result := string.Join(', ', AMiembros);
  end;

var
  V: string;
begin
  Result := '';
  if not ASet then
  begin
    // Tipo.valor, con el nombre del tipo (GetEnumValue tambien lo lee)
    V := AValor;
    if (Pos('.', V) > 0) and MismoIdentificador(Copy(V, 1, Pos('.', V) - 1), UltimoTrozo(ATipo)) then
      V := Copy(V, Pos('.', V) + 1, MaxInt);
    if not EsIdentificador(V, False) or not EnLista(V) then
      Result := MsgFmt(SF_DSGN_NO_ES_VALOR_FMT, [AValor, ATipo, Lista]);
    Exit;
  end;
  if not (AValor.StartsWith('[') and AValor.EndsWith(']')) then
  begin
    // la pista: el valor entre corchetes si es un nombre; si no, el primero
    V := AValor;
    if not EsIdentificador(V, False) and (Length(AMiembros) > 0) then
      V := AMiembros[0];
    Exit(MsgFmt(SF_DSGN_ES_UN_SET_FMT, [ATipo, V]));
  end;
  if AValor.Substring(1, Length(AValor) - 2).Trim <> '' then
    for V in AValor.Substring(1, Length(AValor) - 2).Split([',']) do
      if not EsIdentificador(V.Trim, False) or not EnLista(V.Trim) then
        Exit(MsgFmt(SF_DSGN_NO_ES_ELEMENTO_FMT, [IfThen(V.Trim = '', AValor, V.Trim), ATipo, Lista]));
end;

// los miembros de un tipo de la tabla, como se ensenan ('A, B, C' -> [A, B, C])
function MiembrosDeLaTabla(ADic: TDictionary<string, string>; const ATypeId: string): TArray<string>;
var
  S: string;
begin
  Result := [];
  if ADic.TryGetValue(ClaveDeIdentificador(ATypeId), S) then
    Result := Recortados(S.Split([',']));
end;

{ EL juicio del VALOR de una hoja (la propiedad final, por su TPropRec) con lo
  que la tabla sabe: un enumerado es UN identificador (ReadIdent) - su valor,
  o Tipo.valor con el nombre del tipo, que GetEnumValue tambien lee; un
  numero, una cadena o Vcl.Controls.TAlign.alClient no los lee -, y un
  conjunto va entre corchetes y de nombres sueltos (ReadSet): un numero, una
  cadena o [fsBold,] no los lee (revision de la 1.17.0). '' si vale o si no
  se puede saber. Vivia dentro de JuzgaPropiedad; una propiedad que publica
  una clase del USUARIO con un tipo de la tabla se juzga con el mismo
  (HojaDelUsuario, 1.19.2). }
function JuzgaHoja(M: TMetaTable; const AHoja: TPropRec; const ARhs: string): string;
begin
  Result := '';
  if AHoja.Kind = 'e' then
    Result := JuzgaMiembros(False, ARhs, AHoja.TypeName, MiembrosDeLaTabla(M.EnumShow, AHoja.TypeId))
  else if AHoja.Kind = 's' then
    Result := JuzgaMiembros(True, ARhs, AHoja.TypeName, MiembrosDeLaTabla(M.SetShow, AHoja.TypeId));
end;

{ EL juez de JuzgaPropiedad; AConPista, si lo que no existe lleva la pista
  del otro marco (la pista pregunta a la otra tabla por aqui, sin ella: si
  no, cada una preguntaria a la otra) }
function JuzgaRuta(M: TMetaTable; const AClase, ALhs, ARhs: string;
  out AHoja: TPropRec; out AHayHoja: Boolean; AConPista: Boolean): string;
var
  SIdx: Integer;
  Cur, CurShow, Seg, Key, Have, Desc: string;
  Segs: TArray<string>;
  R: TPropRec;

  // lo que queda de la ruta desde el trozo AIdx, que no existe, en la otra
  // tabla (el indice por parametro: el del for no se lee desde aqui)
  function Pista(AIdx: Integer): string;
  begin
    Result := '';
    if AConPista then
    begin
      Result := PistaDelOtroMarco(M, Cur, string.Join('.', Segs, AIdx, Length(Segs) - AIdx));
      // StyleLookup en un objeto sin estilo: se dice como seguir (D8)
      if (Result = '') and (AIdx = 0) then
        Result := PistaDeEstilo(M, Cur, ALhs);
    end;
  end;

begin
  Result := '';
  AHayHoja := False;
  AHoja := Default(TPropRec);
  Cur := AClase;
  if not M.Classes.TryGetValue(Cur, CurShow) then
    Exit;
  Segs := ALhs.Split(['.']);
  for SIdx := 0 to High(Segs) do
  begin
    Seg := ClaveDeIdentificador(Segs[SIdx]);
    Key := ClaveProp(Cur, Seg);
    // going down a class-typed property, the instance may be of a
    // DESCENDANT of the declared type (TLabel.TextSettings declares
    // TTextSettings and holds a TLabelTextSettings, chosen by code): what
    // a descendant publishes is not denied. The object of a form line is
    // its exact class: no such leeway at segment 0.
    var NoCoinciden := False;
    if not M.Props.TryGetValue(Key, R) and (SIdx > 0) and
       M.PublicadaEnDescendiente(Cur, Seg, Desc, NoCoinciden) then
    begin
      // dos descendientes la publican con tipos distintos (EnhancedCode de las respuestas de Indy: un texto en POP3, un
      // objeto en SMTP): cual es el de aqui lo sabe el codigo del componente. Con el primero, lint avisaba de lo que
      // escribe el IDE en un TIdSMTPServer recien puesto, y set lo negaba (1-ene-2027, la paleta entera)
      if NoCoinciden then
        Exit;
      Cur := Desc;
      Key := ClaveProp(Cur, Seg);
      M.Classes.TryGetValue(Cur, CurShow);
    end;
    if not M.Props.TryGetValue(Key, R) then
    begin
      // lo que la clase guarda POR CODIGO (Filer.DefineProperty) lo
      // escribe el IDE sin publicarlo: Left/Top de un no visual, los
      // Explicit*, TextHeight, Viewport.Width (con su punto: es UN
      // nombre de la clase del objeto), y bajando por una propiedad objeto
      // lo que guarda ESA clase (FMX TPosition guarda Point). DESPUES de
      // lo publicado: preguntado antes, el 'TCustomScrollBox *' callaba
      // todo TListBox, valores incluidos (Align = alClient; revision)
      if M.DefinidaPorCodigo(Cur, string.Join('.', Segs, SIdx, Length(Segs) - SIdx)) or
         ((SIdx > 0) and M.DefinidaPorCodigo(AClase, ALhs)) then
        Exit;
      // down a class-typed property whose type has descendants: what no
      // class of the family publishes (TTextSettings publishes nothing;
      // its descendants do)
      if (SIdx > 0) and M.Hijas.ContainsKey(Cur) then
      begin
        Have := M.PublicadasDeLaFamilia(Cur);
        if Have <> '' then
          Result := MsgFmt(SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT,
            [Segs[SIdx], CurShow, Have]) + Pista(SIdx);
        Exit;
      end;
      if not M.PropNames.TryGetValue(Cur, Have) then
        Exit; // class without data: silence, never guess
      // (What the DESIGNER writes without publishing it - Left/Top of a
      // non-visual component, the VCL's Explicit* and DesignSize, FMX's
      // Viewport.Width - was a hand list here until 1.12.0, after field
      // reports of 2026-08-24 and round 8. It is streamed by the class's
      // own DefineProperties, and the table now reads those names from
      // the source: DefinidaPorCodigo, at the top of this branch.)
      // La lista llega cortada de la tabla ('...'): el enlace a la entera,
      // la que da info con sus tipos (1.20)
      if Have.EndsWith('...') then
        Have := Have + MsgFmt(SF_DSGN_LISTA_ENTERA_FMT, [CurShow, LowerCase(M.Marco)]);
      Exit(MsgFmt(SF_DSGN_NO_EXISTE_SEGUN_FRAMEWORK_FMT,
        [Segs[SIdx], CurShow, Have]) + Pista(SIdx));
    end;
    if SIdx < High(Segs) then
    begin
      if R.Kind = '?' then
        Exit; // a type the source did not let us read: silence
      if R.Kind <> 'c' then
        Exit(MsgFmt(SF_DSGN_SIN_SUBPROPIEDADES_FMT, [Segs[SIdx], R.TypeName]));
      // descend into the declared type (its descendants, above): one that
      // publishes nothing but has descendants is not "no data". By its
      // IDENTITY: TeeChart's TFont is not the VCL's
      Cur := ClaveDeIdentificador(R.TypeId);
      if (not M.Classes.TryGetValue(Cur, CurShow)) or
         (not M.PropNames.ContainsKey(Cur) and not M.Hijas.ContainsKey(Cur)) then
        Exit; // no data for the subtree: silence
    end
    else
    begin
      AHoja := R;
      AHayHoja := True;
      // leaf value checks, only where the table can KNOW (EL juicio de una
      // hoja: JuzgaHoja, que juzga tambien las del usuario)
      Result := JuzgaHoja(M, R, ARhs);
    end;
  end;
end;

function JuzgaPropiedad(M: TMetaTable; const AClase, ALhs, ARhs: string;
  out AHoja: TPropRec; out AHayHoja: Boolean): string;
begin
  Result := JuzgaRuta(M, AClase, ALhs, ARhs, AHoja, AHayHoja, True);
end;

function ReferenciaQueNoCabe(M: TMetaTable; const ARefId: string; const AHoja: TPropRec): Boolean;
begin
  Result := (ARefId <> '') and M.Classes.ContainsKey(ClaveDeIdentificador(AHoja.TypeId)) and
    not M.Desciende(ARefId, AHoja.TypeId);
end;

function LlegaALaHoja(M: TMetaTable; const AClase, ARuta: string): Boolean;
var
  Hoja: TPropRec;
begin
  JuzgaRuta(M, AClase, ARuta, '', Hoja, Result, False);
end;

function PropsDeSitio(AFmx: Boolean): TPropsDeSitio;
begin
  if AFmx then
  begin
    Result.X := 'Position.X';
    Result.Y := 'Position.Y';
    Result.W := 'Size.Width';
    Result.H := 'Size.Height';
    Result.SinAlinear := 'None';
  end
  else
  begin
    Result.X := 'Left';
    Result.Y := 'Top';
    Result.W := 'Width';
    Result.H := 'Height';
    Result.SinAlinear := 'alNone';
  end;
end;

function SitioFmxDeLeftTop(M: TMetaTable; AIsFmx: Boolean; const AClase, AProp: string): string;
begin
  Result := '';
  // los nombres, por LA gramatica de su sitio (PropsDeSitio): los escribia a mano
  var Vcl := PropsDeSitio(False);
  var Fmx := PropsDeSitio(True);
  if AIsFmx and MatchText(AProp, [Vcl.X, Vcl.Y]) and M.Desciende(AClase, ID_FMX_CONTROL) then
    Result := (if SameText(AProp, Vcl.X) then Fmx.X else Fmx.Y);
end;

function PistaDelOtroMarco(M: TMetaTable; const AClase, ARuta: string): string;
var
  Falta: TFaltaTabla;
  Otra: TMetaTable;
  Nombre, Id: string;
begin
  Result := '';
  if (M = nil) or (M.Marco = '') or (ARuta = '') or not M.Classes.TryGetValue(AClase, Nombre) then
    Exit;
  // la del otro marco de la misma instalacion, sin esperar a que se genere
  Otra := MetaTable(SameText(M.Marco, MARCO_VCL), Falta, 0);
  if (Otra = nil) or (Otra = M) or not Otra.ClaseDeNombre(Nombre, Id) or
     not LlegaALaHoja(Otra, Id, ARuta) then
    Exit;
  Result := MsgFmt(SF_DSGN_EN_EL_OTRO_MARCO_FMT, [ARuta, Otra.Marco, Nombre, M.Marco]);
end;

function PistaDeEstilo(M: TMetaTable; const AClase, ARuta: string): string;
var
  Nombre: string;
begin
  Result := '';
  if (M = nil) or not SameText(M.Marco, MARCO_FMX) or not SameText(ARuta, 'StyleLookup') or
     not M.Classes.TryGetValue(AClase, Nombre) or M.Desciende(AClase, ID_FMX_STYLEDCONTROL) then
    Exit;
  Result := MsgFmt(SF_DSGN_PISTA_ESTILO_FMT, [Nombre]);
end;

function RutaPorReferencia(M: TMetaTable; const AClase, ALhs: string;
  const ARefs: TArray<TReferenciaDeObjeto>; out APrefijo, ARef: string): Boolean;
var
  Segs: TArray<string>;
  Hoja: TPropRec;
  Hay: Boolean;
begin
  Result := False;
  APrefijo := '';
  ARef := '';
  Segs := ALhs.Split(['.']);
  for var N := 1 to High(Segs) do
  begin
    var Pre := string.Join('.', Segs, 0, N);
    for var Par in ARefs do
      if SameText(Par.Prop, Pre) then
      begin
        JuzgaPropiedad(M, AClase, Pre, '', Hoja, Hay);
        if Hay and (Hoja.Kind = 'c') then
        begin
          APrefijo := Pre;
          ARef := Par.Valor;
          Exit(True);
        end;
      end;
  end;
end;

{ Si AValor carga por una de las formas de una lista abierta (AFormas, las
  de FormasAbiertas) con sus nombres ALista (',a,b,' en minusculas). }
function CargaPorSusFormas(const AFormas, AValor, ALista: string): Boolean;
begin
  Result := False;
  // por EL lector de las formas (FormasDeLaLista; WHEN SEEN de F1 de la 1.29)
  for var F in FormasDeLaLista(AFormas) do
    if F.Hex then
    begin
      // la letra como la compara su cuerpo (Chars[0] = 'x', con su caja) y un
      // hexadecimal que quepa en 64 bits (StrToInt64 de '$' y el resto)
      if (Length(AValor) >= 2) and (Length(AValor) <= 17) and (AValor[1] = F.Letra) and
         TRegEx.IsMatch(Copy(AValor, 2, MaxInt), '\A[0-9A-Fa-f]+\z') then
        Exit(True);
    end
    else if (Length(AValor) > F.Sitio) and ALista.Contains(',' +
         ClaveDeIdentificador(Copy(AValor, 1, F.Sitio) + F.Letra + Copy(AValor, F.Sitio + 1, MaxInt)) + ',') then
      Exit(True);
end;

{ Como se ensenan esas formas: la letra y un hexadecimal; los nombres sin la
  letra que inserta, con un ejemplo de los suyos (clAliceblue por
  claAliceblue). }
function FormasQueSeEnsenan(const AFormas: string; const ANombres: TArray<string>): string;
var
  Ejemplo: string;
begin
  Result := '';
  for var F in FormasDeLaLista(AFormas) do
    if F.Hex then
      Result := Result + IfThen(Result <> '', '; ') + MsgFmt(SF_DESIGNER_FORMA_HEX_FMT, [F.Letra])
    else
    begin
      Ejemplo := '';
      for var Nm in ANombres do
        if (Length(Nm) > F.Sitio) and (Nm[F.Sitio + 1] = F.Letra) then
        begin
          Ejemplo := MsgFmt(SF_DESIGNER_FORMA_INSERTA_EJEMPLO_FMT,
            [Copy(Nm, 1, F.Sitio) + Copy(Nm, F.Sitio + 2, MaxInt), Nm]);
          Break;
        end;
      Result := Result + IfThen(Result <> '', '; ') + MsgFmt(SF_DESIGNER_FORMA_INSERTA_FMT, [F.Letra, Ejemplo]);
    end;
end;

function BaseQueNoCasa(M: TMetaTable; const AHoja: TPropRec; const AValor: string;
  out AAviso: string;
  out AParecida: string): string;
var
  Base, K, Lista, Formas: string;
  Nombres: TArray<string>;
  N: Int64;
  Abierta: Boolean;
begin
  Result := '';
  AParecida := '';
  AAviso := '';
  if AHoja.Kind <> 'o' then
    Exit;
  K := ClaveDeIdentificador(AHoja.TypeId);
  if not M.Bases.TryGetValue(K, Base) then
    Exit;
  if (Base = BASE_INTEGER) or (Base = BASE_INT64) then
  begin
    // y que quepa donde lo lee el cargador: ReadInteger lee 32 bits (un
    // $FFFF0000 sale del texto como Int64 y el form no carga), ReadInt64 64
    // (revision de la 1.17.0)
    if EsEnteroDeForm(AValor) then
    begin
      if TryStrToInt64(AValor, N) and
         ((Base = BASE_INT64) or ((N >= Low(Integer)) and (N <= High(Integer)))) then
        Exit;
      if Base = BASE_INT64 then
        Exit(MsgText(SF_DESIGNER_TOMA_ENTERO64));
      Result := MsgText(SF_DESIGNER_TOMA_ENTERO32);
      // los mismos 32 bits que no caben con signo ($FF00A152 en un TAlphaColor:
      // el ARGB escrito a mano) caben de otra forma, CALCULADA: con su signo, y
      // si su IdentTo toma x y un hexadecimal (FormasAbiertas; la forma que
      // escriben los forms del IDE: xFF414141), asi. Decia solo el tope y
      // Hermes tardo 6 llamadas en salir (A5 de hermes-120, 16-oct-2026)
      if TryStrToInt64(AValor, N) and (N > High(Integer)) and (N <= $FFFFFFFF) then
      begin
        var Hex := '';
        if M.FormasAbiertas.TryGetValue(K, Formas) then
          for var F in FormasDeLaLista(Formas) do
            if F.Hex then
              Hex := F.Letra + IntToHex(N, 8);
        if Hex <> '' then
          Result := Result + MsgFmt(SF_DESIGNER_MISMOS_32_BITS_HEX_FMT, [Hex, N - $100000000])
        else
          Result := Result + MsgFmt(SF_DESIGNER_MISMOS_32_BITS_FMT, [N - $100000000]);
      end;
      Exit;
    end;
    // un identificador solo si el tipo registra constantes, y entonces una
    // de las suyas (ReadPropValue le pregunta a su IdentToInt); un Int64 no
    if (Base = BASE_INTEGER) and M.Constantes.TryGetValue(K, Lista) then
    begin
      if Lista = '*' then
      begin
        if EsIdentificador(AValor, False) then
          Exit;
        Exit(MsgText(SF_DESIGNER_TOMA_CONSTANTE));
      end;
      if EsIdentificador(AValor, False) and Lista.Contains(',' + ClaveDeIdentificador(AValor) + ',') then
        Exit;
      Abierta := Lista.StartsWith('*');
      // los nombres por EL lector de una lista de la tabla (MiembrosDeLaTabla):
      // se partia aqui por ', ' a mano (WHEN SEEN de F1 de la 1.29)
      Nombres := MiembrosDeLaTabla(M.ConstantesShow, AHoja.TypeId);
      if EsIdentificador(AValor, False) then
      begin
        var Cerca := NombreParecido(AValor, Nombres);
        if Cerca <> '' then
          AParecida := MsgFmt(SF_DESIGNER_QUIZAS_FMT, [Cerca]);
      end;
      // ABIERTA (su IdentTo lee mas que sus nombres): con sus formas leidas
      // del fuente (generacion 12) el juicio es exacto - 'Rojo' en un
      // TAlphaColor se escribia y el form no abria; clRed y xFF00FF00 si
      // cargan (segunda revision de la 1.17.0) -; sin ellas no se sabe que
      // mas lee: se escribe, y con su aviso siempre
      // ...y lo que su lector tambien toma se ensena SIEMPRE, sea cual sea el
      // valor: con uno que no era un nombre ('rojo' entre comillas) solo se
      // daban los nombres (3.9 de la 1.18.0, Hermes)
      if Abierta and M.FormasAbiertas.TryGetValue(K, Formas) then
      begin
        if EsIdentificador(AValor, False) and CargaPorSusFormas(Formas, AValor, Lista) then
        begin
          AParecida := '';
          Exit;
        end;
        Exit(LoQueToma(M, AHoja));
      end;
      if Abierta and EsIdentificador(AValor, False) then
      begin
        AAviso := MsgFmt(SN_DESIGNER_CONSTANTE_ABIERTA_FMT, [AValor, AHoja.TypeName, AParecida]);
        AParecida := '';
        Exit;
      end;
      Exit(LoQueToma(M, AHoja));
    end;
    Exit(MsgText(SF_DESIGNER_TOMA_ENTERO));
  end;
  if (Base = BASE_FLOAT) or (Base = BASE_SINGLE) then
  begin
    // lo que lee ReadFloat, por el parser del IDE (Lsp.DesignerBin): con
    // exponente, y un $hex tambien, que lee como entero; el sufijo s/c/d no
    // (cae a ReadInt64 y el form no carga)
    if not EsNumeroDeFloat(AValor) then
      Result := MsgText(SF_DESIGNER_TOMA_NUMERO);
  end
  else if Base = BASE_CHAR then
  begin
    if not EsCaracterDeForm(AValor) then
      Result := MsgText(SF_DESIGNER_TOMA_CARACTER);
  end
  else if Base = BASE_STRING then
  begin
    if not EsLiteralDeForm(AValor) then
      Result := MsgText(SF_DESIGNER_TOMA_CADENA);
  end
  // un Variant: lo que ReadVariant lee - un numero, una cadena, True, False,
  // Null o nil; un identificador cualquiera, no (Valor = Hola pasaba). Lo dice
  // ReadVariant mismo (EsVarianteDeForm): aqui iba su lista de nombres (Z3b#10 de la 1.35)
  else if Base = BASE_VARIANT then
  begin
    if not EsVarianteDeForm(AValor) then
      Result := MsgText(SF_DESIGNER_TOMA_VARIANTE);
  end;
end;

function LoQueToma(M: TMetaTable; const AHoja: TPropRec): string;
const
  MAX_MUESTRA = 12;
var
  K, Base, Lista, Show, Formas: string;
  Nombres: TArray<string>;
begin
  Result := '';
  if AHoja.Kind <> 'o' then
    Exit;
  K := ClaveDeIdentificador(AHoja.TypeId);
  if not (M.Bases.TryGetValue(K, Base) and (Base = BASE_INTEGER)) then
    Exit;
  // sin constantes que el lector de forms entienda: el numero, y se dice. prop
  // callaba de TModalResult, y el agente probaba mrOk para enterarse (Hermes, 1.25)
  if not M.Constantes.TryGetValue(K, Lista) then
    Exit(MsgText(SF_DESIGNER_TOMA_ENTERO));
  if Lista = '*' then
    Exit(MsgText(SF_DESIGNER_TOMA_CONSTANTE));
  Show := M.ConstantesShow[K];
  Nombres := MiembrosDeLaTabla(M.ConstantesShow, AHoja.TypeId); // EL lector, como en BaseQueNoCasa
  if Length(Nombres) > MAX_MUESTRA then
    Show := string.Join(', ', Copy(Nombres, 0, MAX_MUESTRA)) + ', ...';
  if Lista.StartsWith('*') and M.FormasAbiertas.TryGetValue(K, Formas) then
    Exit(MsgFmt(SF_DESIGNER_TOMA_ABIERTA_FMT, [Show, FormasQueSeEnsenan(Formas, Nombres)]));
  Result := MsgFmt(SF_DESIGNER_TOMA_CONSTANTES_FMT, [Show]);
end;

// una propiedad publicada por una clase del usuario, con su clase y su unidad
// (definida mas abajo, con los demas lectores de esas propiedades)
function PropiedadDelUsuario(const AProp: TPropiedadPas; ATipo: TTipoPas;
  const AFichero: string): TPropiedadDelUsuario; forward;

{ ClaseDeJuezDeRaiz, y ACorte: la clase de la cadena en la que se paro sin
  juez (ni la conoce la tabla ni se pudo seguir); '' si llego o si la cadena
  acaba en TObject }
function JuezDeRaizConCorte(M: TMetaTable; const APas, APasTexto, AClase: string;
  out APropias: TArray<TPropiedadDelUsuario>; out ACorte: string; AConMotor: Boolean = True): string;
var
  Texto, Enc, Fichero, Nombre, Id: string;
  U, UActual: TUnidadPas;
  T, Local: TTipoPas;
  Cadena: TCadenaPorElMotor;
  Linea2, Salto: Integer;
begin
  Result := '';
  APropias := [];
  ACorte := '';
  if (M = nil) or (APas = '') or (AClase = '') then
    Exit;
  Texto := APasTexto;
  if Texto = '' then
  try
    // por la puerta de leer
    if not ExisteYSeLee(APas) then
      Exit;
    Texto := PatchLoadText(APas, Enc);
  except
    Exit;
  end;
  U := nil;
  Cadena := nil;
  try
    try
      U := LeeFuentePascal(Texto);
      UActual := U;
      T := U.Clase(AClase);
      Fichero := APas;
      Salto := 0;
      while True do
      begin
        if T = nil then
          Break;
        // lo que publica esta clase del USUARIO (la raiz incluida: lo que no
        // lleva seccion, en un form, tambien es published): la clase real lo
        // lee y la tabla no lo conoce
        for var P in T.Propiedades do
          if (P.Visibilidad in [vpDefecto, vpPublicada]) and not P.DeClase and not P.ConIndices then
            APropias := APropias + [PropiedadDelUsuario(P, T, Fichero)];
        Nombre := UltimoTrozo(T.Ancestro);
        if Nombre = '' then
          Break; // desciende de TObject: ninguna de la tabla
        // la suya propia nunca (un TForm1 de una demo se llama igual): la
        // primera de su cadena que la tabla conoce es el juez
        if M.ClaseDeNombreEscrito(T.Ancestro, Id) then
          Exit(Id);
        // si no se puede seguir, ahi se corto
        ACorte := Nombre;
        // una base declarada ANTES en el mismo fichero, sin cualificar, es la
        // suya: el compilador mira primero lo que declara la propia unidad, y
        // para eso no hace falta el motor (sin proyecto no lo hay, y la
        // cadena se cortaba aqui; la lista de nombres de Lsp.ProjectUnits que
        // esto sustituye si la seguia)
        // (por EL paso de la cadena, Lsp.PascalDecl.BaseDeLaMismaUnidad: B4 de la 1.35)
        Local := BaseDeLaMismaUnidad(UActual, T);
        if Local <> nil then
        begin
          T := Local;
          ACorte := '';
          Continue;
        end;
        // una base del USUARIO: donde esta la dice el MOTOR, no la carpeta
        // del form (dos TBaseForm en la carpeta: elegia el orden de
        // ficheros, no el uses; medido el 15-oct-2026)
        if Cadena = nil then
        begin
          if not AConMotor then
            Break;
          Cadena := CadenaPara(APas);
          if Cadena = nil then
            Break; // sin ajustes de proyecto no hay motor: la raiz, sin juzgar
        end;
        // por EL recorredor (Lsp.Herencia.Siguiente): el tope de saltos es suyo
        Linea2 := T.Linea;
        if not Cadena.Siguiente(Fichero, Linea2, Salto) then
          Break;
        UActual := Cadena.UnidadDe(Fichero);
        T := Cadena.TipoEn(Fichero, Linea2);
        if T <> nil then
          ACorte := '';
      end;
    except
      // un fuente que no se deja leer, un motor que no contesta: la raiz,
      // sin juzgar
    end;
  finally
    Cadena.Free;
    U.Free;
  end;
end;

function ClaseDeJuezDeRaiz(M: TMetaTable; const APas, APasTexto, AClase: string;
  out APropias: TArray<TPropiedadDelUsuario>; AConMotor: Boolean): string;
var
  Corte: string;
begin
  Result := JuezDeRaizConCorte(M, APas, APasTexto, AClase, APropias, Corte, AConMotor);
end;

function DesignClassDeFrame(AFmx: Boolean): string;
begin
  Result := NombreDeIdDeTipo(IdDelFrame(AFmx));
end;

function RaizDeDesignClass(const ADesignClass: string): TRaizDeDiseno;
begin
  if ADesignClass.Trim = '' then
    Result := rdForm
  else if SameText(ADesignClass.Trim, DesignClassDeFrame(False)) or
          SameText(ADesignClass.Trim, DesignClassDeFrame(True)) then
    Result := rdFrame
  else
    Result := rdModulo;
end;

function RaizDeDiseno(M: TMetaTable; const APas, APasTexto, AClase: string;
  out ADesignClass, ACorte: string): TRaizDeDiseno;
var
  Juez: string;
  Propias: TArray<TPropiedadDelUsuario>;
begin
  ADesignClass := '';
  Result := rdDesconocida;
  Juez := JuezDeRaizConCorte(M, APas, APasTexto, AClase, Propias, ACorte);
  if Juez = '' then
  begin
    // una cadena que acaba en TObject sin pasar por ninguna de la tabla, o
    // una clase que su unidad no declara: se corto en ella
    if ACorte = '' then
      ACorte := AClase;
    Exit;
  end;
  ACorte := '';
  if M.Desciende(Juez, ID_VCL_CUSTOM_FRAME) or M.Desciende(Juez, ID_FMX_FRAME) then
  begin
    ADesignClass := DesignClassDeFrame(M.Desciende(Juez, ID_FMX_FRAME));
    Result := rdFrame;
  end
  else if M.Desciende(Juez, ID_VCL_FORMA) or M.Desciende(Juez, ID_FMX_FORMA) then
    Result := rdForm
  else
  begin
    // el nombre como lo da la tabla (la identidad va en minusculas)
    if not M.Classes.TryGetValue(Juez, ADesignClass) then
      ADesignClass := NombreDeIdDeTipo(Juez);
    // la raiz de un modulo es un componente (lo que crea el IDE al disenarlo):
    // un TStringList no lo es, y ahi se acaba lo que se puede decir
    if M.Desciende(Juez, ID_COMPONENTE) then
      Result := rdModulo
    else
    begin
      ACorte := ADesignClass;
      ADesignClass := '';
    end;
  end;
end;

function PropiedadDelUsuario(const AProp: TPropiedadPas; ATipo: TTipoPas;
  const AFichero: string): TPropiedadDelUsuario;
begin
  Result.Nombre := AProp.Nombre;
  Result.Tipo := AProp.Tipo;
  Result.Clase := ATipo.Nombre;
  Result.Fichero := AFichero;
end;

function PropiedadDelUsuarioLlamada(const APropias: TArray<TPropiedadDelUsuario>;
  const ANombre: string; out AProp: TPropiedadDelUsuario): Boolean;
begin
  for var P in APropias do
    if MismoIdentificador(P.Nombre, ANombre) then
    begin
      AProp := P;
      Exit(True);
    end;
  AProp := Default(TPropiedadDelUsuario);
  Result := False;
end;

function PublicaElUsuario(const APropias: TArray<TPropiedadDelUsuario>; const ANombre: string): Boolean;
var
  P: TPropiedadDelUsuario;
begin
  Result := PropiedadDelUsuarioLlamada(APropias, ANombre, P);
end;

function HojaDelUsuario(M: TMetaTable; const AProp: TPropiedadDelUsuario; const AValor: string;
  out AHoja: TPropRec; out AJuzgado: Boolean): string;
var
  Kind: Char;
  Id, Base, Enc, Texto, Nombre, Clave: string;
  Miembros, Hallados: TArray<string>;
  U: TUnidadPas;
  T: TTipoPas;

  function NoSeJuzga: string;
  begin
    Result := MsgFmt(SF_DESIGNER_TIPO_DEL_USUARIO_FMT, [AProp.Nombre, AProp.Clase,
      TPath.GetFileName(AProp.Fichero), AProp.Tipo]);
  end;

begin
  Result := '';
  AJuzgado := False;
  AHoja := Default(TPropRec);
  AHoja.Kind := '?';
  AHoja.Name := AProp.Nombre;
  AHoja.TypeName := AProp.Tipo;
  Nombre := UltimoTrozo(AProp.Tipo);
  if Nombre = '' then
    Exit(NoSeJuzga);
  // un tipo del compilador: la misma identidad que le da el generador
  if TipoIntrinseco(Nombre, Kind, Id, Base, Miembros) then
  begin
    AHoja.Kind := Kind;
    AHoja.TypeId := Id;
    if Kind = 'e' then
    begin
      // EL juicio de un enumerado (JuzgaMiembros, A32)
      Result := JuzgaMiembros(False, AValor, AProp.Tipo, Miembros);
      if Result <> '' then
        Exit;
      AJuzgado := True;
      AHoja.Kind := '?';
    end;
    Exit;
  end;
  // uno que la tabla conoce por su nombre (su identidad lleva la unidad): un
  // enumerado, un conjunto, un tipo con base o una clase; sus valores los
  // juzga EL juez de una hoja, como en un componente
  // el nombre de cada identidad por LA inversa de su nombrador (NombreDeIdDeTipo;
  // B28 de la 1.29: se cortaba a mano con EndsWith(':' + ...))
  Clave := ClaveDeIdentificador(Nombre);
  Hallados := [];
  for var K in M.Enums.Keys do
    if NombreDeIdDeTipo(K) = Clave then
      Hallados := Hallados + ['e' + K];
  for var K in M.Sets.Keys do
    if NombreDeIdDeTipo(K) = Clave then
      Hallados := Hallados + ['s' + K];
  for var K in M.Bases.Keys do
    if NombreDeIdDeTipo(K) = Clave then
      Hallados := Hallados + ['o' + K];
  for var K in M.Classes.Keys do
    if EsIdDeTipo(K) and (NombreDeIdDeTipo(K) = Clave) then
      Hallados := Hallados + ['c' + K];
  // ...o un tipo de evento: set lo enlaza por EL juez de un manejador (C7 de
  // la 1.29); se escribia sin juzgar
  for var K in M.Firmas.Keys do
    if EsIdDeTipo(K) and (NombreDeIdDeTipo(K) = Clave) then
      Hallados := Hallados + ['m' + K];
  if Length(Hallados) = 1 then
  begin
    AHoja.Kind := Hallados[0][1];
    AHoja.TypeId := Hallados[0].Substring(1);
    Exit(JuzgaHoja(M, AHoja, AValor));
  end;
  if Length(Hallados) > 1 then
    Exit(MsgFmt(SF_DESIGNER_TIPO_DEL_USUARIO_AMBIGUO_FMT, [AProp.Nombre, AProp.Clase,
      TPath.GetFileName(AProp.Fichero), AProp.Tipo]));
  // un enumerado o un conjunto declarado en la unidad de esa clase: sus
  // miembros, por EL lector (un conjunto 'set of TTono', los de su base)
  U := nil;
  try
    try
      Texto := PatchLoadText(AProp.Fichero, Enc);
      U := LeeFuentePascal(Texto);
    except
      U := nil;
    end;
    T := nil;
    if U <> nil then
      for var X in U.Tipos do
        if (X.Clase in [ctEnumerado, ctConjunto]) and MismoIdentificador(X.Nombre, Nombre) then
        begin
          T := X;
          Break;
        end;
    if T = nil then
      Exit(NoSeJuzga);
    Miembros := T.Miembros;
    if (T.Clase = ctConjunto) and (Length(Miembros) = 0) and (T.Base <> '') then
      for var X in U.Tipos do
        if (X.Clase = ctEnumerado) and MismoIdentificador(X.Nombre, UltimoTrozo(T.Base)) then
          Miembros := X.Miembros;
    if Length(Miembros) = 0 then
      Exit(NoSeJuzga);
    AJuzgado := True;
    // EL juicio de un enumerado o un conjunto, el de la tabla (JuzgaMiembros, A32)
    Result := JuzgaMiembros(T.Clase = ctConjunto, AValor, AProp.Tipo, Miembros);
  finally
    U.Free;
  end;
end;

function RaizParaElLector(const ADesigner, AClaseRaiz: string; AIsFmx: Boolean): TRaizParaElLector;
var
  Pas: string;
  Falta: TFaltaTabla;
begin
  Result := Default(TRaizParaElLector);
  try
    Pas := UnidadDeDesigner(ADesigner);
    if (Pas = '') or not TFile.Exists(Pas) then
      Exit;
    Result.Tabla := MetaTable(AIsFmx, Falta, 0); // sin esperar: sin tabla no se dice nada
    if Result.Tabla = nil then
      Exit;
    Result.Juez := JuezDeRaizConCorte(Result.Tabla, Pas, '', AClaseRaiz, Result.Propias, Result.Desconocida);
    if (Result.Juez = '') or not Result.Tabla.Classes.TryGetValue(Result.Juez, Result.Clase) then
      Result.Clase := Result.Desconocida;
  except
    Result := Default(TRaizParaElLector);
  end;
end;

function DeLaRaizQueElLectorNoVe(const R: TRaizParaElLector; const ASustituto, AProp: string): Boolean;

  // la acepta como el juez del lint (JuzgaRuta): llega a la hoja publicada
  // (sin valor, lo que diga del valor no cuenta), o calla sin hoja - guardada
  // por codigo en algun tramo de la ruta (TQRPage guarda Values de
  // Page.Values) o sin que la tabla sepa decir
  function LaTiene(const AId: string): Boolean;
  var
    Hoja: TPropRec;
    Hay: Boolean;
  begin
    Result := (JuzgaRuta(R.Tabla, AId, AProp, '', Hoja, Hay, False) = '') or Hay;
  end;

var
  Sustituto: string;
begin
  Result := False;
  if (R.Tabla = nil) or (AProp = '') then
    Exit;
  if R.Juez = '' then
    Exit(R.Desconocida <> '');
  Result := R.Tabla.ClaseDeNombre(ASustituto, Sustituto) and LaTiene(R.Juez) and not LaTiene(Sustituto);
end;

type
  { Los avisos (o las notas) del lint por su TEXTO, en el orden en que salen: el
    mismo en varias lineas - una propiedad de una clase, en cada componente de esa
    clase - es UNA entrada con sus lineas (SF_DSGN_LINEAS_AVISO_FMT); uno solo, su
    linea citada como siempre (SF_DSGN_LINEA_AVISO_FMT). Plan de la 1.35: 28 avisos
    iguales, ~12 KB, en la respuesta de cada set de un form }
  TAvisosDeLint = class
  private
    FOrden: TList<string>;
    FLineas: TDictionary<string, TArray<Integer>>; // 0-based
    FCita: TDictionary<string, string>;            // la de la primera
  public
    constructor Create;
    destructor Destroy; override;
    procedure Anade(const ALines: TArray<string>; AIdx: Integer; const AMsg: string);
    function Lineas: TArray<string>;
  end;

constructor TAvisosDeLint.Create;
begin
  inherited Create;
  FOrden := TList<string>.Create;
  FLineas := TDictionary<string, TArray<Integer>>.Create;
  FCita := TDictionary<string, string>.Create;
end;

destructor TAvisosDeLint.Destroy;
begin
  FCita.Free;
  FLineas.Free;
  FOrden.Free;
  inherited;
end;

procedure TAvisosDeLint.Anade(const ALines: TArray<string>; AIdx: Integer; const AMsg: string);
var
  Ls: TArray<Integer>;
begin
  if FLineas.TryGetValue(AMsg, Ls) then
  begin
    // el mismo aviso dos veces en la misma linea (dos jueces con el mismo texto) es una
    // linea, no dos: salia "2 lines (5, 5)" (revisor de correccion de la 1.35)
    if Ls[High(Ls)] <> AIdx then
      FLineas[AMsg] := Ls + [AIdx];
  end
  else
  begin
    FOrden.Add(AMsg);
    FLineas.Add(AMsg, [AIdx]);
    FCita.Add(AMsg, ExtractoDeLinea(ALines, AIdx + 1));
  end;
end;

function TAvisosDeLint.Lineas: TArray<string>;
begin
  Result := [];
  for var Msg in FOrden do
  begin
    var Ls := FLineas[Msg];
    if Length(Ls) = 1 then
      Result := Result + [MsgFmt(SF_DSGN_LINEA_AVISO_FMT, [Ls[0] + 1, FCita[Msg], Msg])]
    else
    begin
      // cuantas y CUALES, con tope: 700 componentes de una clase eran 700 numeros
      // (revisor del paisaje de la 1.35); el "y N mas", por EL compositor de las listas
      // con tope (ConTope, Lsp.Texts)
      const TOPE_LINEAS_DE_UN_AVISO = 30;
      var Numeros: TArray<string>;
      SetLength(Numeros, Length(Ls));
      for var K := 0 to High(Ls) do
        Numeros[K] := IntToStr(Ls[K] + 1);
      Result := Result + [MsgFmt(SF_DSGN_LINEAS_AVISO_FMT,
        [Length(Ls), ConTope(Numeros, ', ', TOPE_LINEAS_DE_UN_AVISO), Msg])];
    end;
  end;
end;

function LintConTabla(M: TMetaTable; const AIsFmx: Boolean;
  const ALines: TArray<string>; out ANotas: TArray<string>;
  const APas: string): TArray<string>;
var
  SinJuez: Integer;
begin
  Result := LintConTablaYSinJuez(M, AIsFmx, ALines, ANotas, SinJuez, APas);
end;

function LintConTablaYSinJuez(M: TMetaTable; const AIsFmx: Boolean;
  const ALines: TArray<string>; out ANotas: TArray<string>; out ASinJuez: Integer;
  const APas: string): TArray<string>;
var
  Propias: TArray<TPropiedadDelUsuario>;  // las que publica el usuario en la cadena de la raiz
  Stack: TStack<string>;    // owner class per nesting level ('' = unknown)
  Heads: TStack<Integer>;   // ...y la linea de la cabecera de ese objeto
  RefsDe: TDictionary<Integer, TArray<TReferenciaDeObjeto>>; // ReferenciasDeObjeto, por cabecera
  Refs: TArray<TReferenciaDeObjeto>;
  Pre, Ref: string;
  Warns, Notas: TAvisosDeLint;
  I: Integer;
  Lhs, Rhs, Cur, Have: string;
  OClave, OClase: string;
  R: TPropRec;
  Hoja: Boolean;
  Unknown: string;
  Form: TArray<TLineaForm>;
  // la clase de cada componente del form por su nombre (ClaveDeIdentificador), como la escribe su
  // cabecera: los del form, no la raiz ni lo de dentro de un frame en linea (un nombre a secas es
  // del form, como lo busca su FindComponent). Para el juez de una referencia
  ClaseDe: TDictionary<string, string>;

  procedure Warn(const AMsg: string);
  begin
    Warns.Anade(ALines, I, AMsg);
  end;

  // lo que no se ha podido comprobar, con la misma forma de linea
  procedure Nota(const AMsg: string);
  begin
    Notas.Anade(ALines, I, AMsg);
  end;

begin
  ANotas := nil;
  ASinJuez := 0;
  Propias := [];
  Stack := TStack<string>.Create;
  Heads := TStack<Integer>.Create;
  RefsDe := TDictionary<Integer, TArray<TReferenciaDeObjeto>>.Create;
  Warns := TAvisosDeLint.Create;
  Notas := TAvisosDeLint.Create;
  ClaseDe := TDictionary<string, string>.Create;
  Unknown := ',';
  // EL lector de las lineas (Lsp.DesignerBin.LineasDeForm), el mismo del
  // arbol: lo de dentro de una coleccion (las clases de sus items no salen en
  // el texto), de una lista o de un bloque binario no se juzga, y una cadena
  // partida se juzga entera. Aqui habia un salto propio, uno de los cuatro
  try
    Form := LineasDeForm(ALines);
    // (las cabeceras, por EL lector de las lineas: Nombre y ClaseObj) la clase de cada
    // componente del form: ni la raiz, ni un frame en linea ni lo de dentro (EL recorrido de
    // la profundidad, DuenosDeLineas; aqui llevaba su pila a mano, L1 de la 1.35)
    var Duenos := DuenosDeLineas(Form);
    for I := 0 to High(Form) do
      if (Form[I].Clase = clfObjeto) and (Duenos[I] = ddForm) and (Form[I].Clave <> 'inline') and
         (Form[I].Nombre <> '') then
        ClaseDe.AddOrSetValue(ClaveDeIdentificador(Form[I].Nombre), Form[I].ClaseObj);
    for I := 0 to High(ALines) do
      case Form[I].Clase of
        clfObjeto:
          begin
            OClave := Form[I].Clave;
            OClase := Form[I].ClaseObj;
            // the name is optional: 'object TMemo' is an unnamed component, and
            // without it its properties went to the PARENT (and its end popped the
            // parent: 1.12.0 review, a FireDAC sample). THE reader of that line
            // (Lsp.DesignerBin), shared with binding, tree and the rename
            Cur := ClaveDeIdentificador(OClase);
            // The ROOT object and an inline frame are user classes by definition
            // (a form, a frame, a data module): never judged BY THEIR NAME. With
            // the tables read from the library paths a user's TForm1 can share
            // its name with a demo's (202 form classes there: TForm1,
            // TAboutBox...), and judging it said TextHeight/PixelsPerInch did
            // not exist (1.12.0 review: 33 Samples forms). The root IS judged by
            // the first class of its chain the table knows, read from its .pas
            // (ClaseDeJuezDeRaiz, the judge of set): a ModalResult on a TForm or
            // a colour that does not exist said CLEAN and the form did not open
            // (H8 of 1.19.2). No .pas, or no way there: not judged, as before
            if (Stack.Count = 0) or (OClave = 'inline') then
            begin
              Cur := '';
              if (Stack.Count = 0) and (APas <> '') then
                Cur := ClaseDeJuezDeRaiz(M, APas, '', OClase, Propias);
              Stack.Push(Cur);
              Heads.Push(I);
              Continue;
            end;
            // the NAME a form writes -> the class identity (with its unit)
            if not M.ClaseDeNombre(OClase, Cur) then
            begin
              Cur := ClaveDeIdentificador(OClase);
              // Not judging an unknown class is right (a user form or a
              // third-party component is not an error), but saying NOTHING was
              // read as "checked and fine" - and lint's own description promises
              // unknown classes (field round 8). One honest line, no verdict:
              // it says why that whole subtree went unchecked.
              // ...but NOT for the root object, nor for inherited/inline: a form,
              // a frame and a data module are user classes by definition and no
              // table will ever hold them. Only a nested `object` of an unknown
              // class is worth a word (a third-party component, or a typo).
              if (Stack.Count > 0) and (OClave = 'object') and
                 not Unknown.Contains(',' + Cur + ',') then
              begin
                Unknown := Unknown + Cur + ',';
                if M.Ambiguas.TryGetValue(Cur, Have) then
                  Nota(MsgFmt(SN_LINT_CLASE_AMBIGUA_FMT, [OClase,
                    UpperCase(MarcoDe(AIsFmx)), UnidadesDeAmbigua(Have)]))
                else
                  Nota(MsgFmt(SN_LINT_UNKNOWN_CLASS_FMT,
                    [OClase, UpperCase(MarcoDe(AIsFmx))]));
              end;
              Cur := '';
            end;
            Stack.Push(Cur);
            Heads.Push(I);
          end;
        clfFin:
          if Stack.Count > 0 then
          begin
            Stack.Pop;
            Heads.Pop;
          end;
        clfPropiedad:
          begin
            // lo de un item de una coleccion: su clase no sale en el texto
            if Form[I].Coleccion > 0 then
              Continue;
            Lhs := Form[I].Prop;
            Rhs := ValorEnteroDe(ALines, Form, I);
            // una coleccion, una lista o un bloque binario (lo que guarda la
            // clase por codigo, DefineProperties): no se juzgan
            if EsValorDeBloque(Rhs) then
              Continue;
            if Stack.Count = 0 then
              Continue;
            Cur := Stack.Peek;
            if Cur = '' then
              Continue;
            // en la raiz, lo que publica una clase del usuario de su cadena
            // (TBaseForm.Foo): la clase real lo lee y la tabla no lo conoce
            if (Stack.Count = 1) and PublicaElUsuario(Propias, PrimerTrozo(Lhs, ['.'])) then
              Continue;
            // en FMX Left/Top no colocan un control: los guarda TComponent, el
            // sitio del icono de un no visual (3.7 de la 1.18.0, Hermes)
            var SitioFmx := SitioFmxDeLeftTop(M, AIsFmx, Cur, Lhs);
            if SitioFmx <> '' then
            begin
              Warn(MsgFmt(SF_DSGN_FMX_LEFT_TOP_FMT, [Lhs, SitioFmx]));
              Continue;
            end;
            // una ruta por una propiedad que en este bloque guarda una
            // referencia (PopupMenu.AutoPopup con PopupMenu = PopupMenu1): el
            // juez de set, que la negaba (3.3 de la 1.18.0)
            if Lhs.Contains('.') then
            begin
              if not RefsDe.TryGetValue(Heads.Peek, Refs) then
              begin
                Refs := ReferenciasDeObjeto(Form, Heads.Peek);
                RefsDe.Add(Heads.Peek, Refs);
              end;
              if RutaPorReferencia(M, Cur, Lhs, Refs, Pre, Ref) then
              begin
                Warn(MsgFmt(SF_DSGN_POR_REFERENCIA_FMT, [Pre, Pre, Ref,
                  Copy(Lhs, Length(Pre) + 2, MaxInt), Pre, Copy(Lhs, Length(Pre) + 2, MaxInt), Ref]));
                Continue;
              end;
            end;
            // EL juez de una linea, el mismo que pregunta delphi_designer set
            Have := JuzgaPropiedad(M, Cur, Lhs, Rhs, R, Hoja);
            if Have <> '' then
              Warn(Have)
            // ...y el juez de tipos de set, con la hoja: un numero, una cadena,
            // un entero o una constante suya. Decia CLEAN de Color = 'hola'
            // (3.1 de la 1.18.0); lo que no se puede saber (una lista abierta
            // sin sus formas) va a las notas
            else if Hoja then
            begin
              // una referencia a un componente de ESTE form, de su clase o de una hija: por EL juez
              // de una referencia (ReferenciaQueNoCabe, el de set). Una de otro modulo o de un
              // ancestro no esta en el texto: no se juzga
              var RefClase, RefId: string;
              if (R.Kind = 'c') and ClaseDe.TryGetValue(ClaveDeIdentificador(Rhs), RefClase) and
                 M.ClaseDeNombre(RefClase, RefId) and ReferenciaQueNoCabe(M, RefId, R) then
              begin
                Warn(MsgFmt(SF_DSGN_REFERENCIA_TIPO_FMT, [Lhs, R.TypeName, Rhs, RefClase]));
                Continue;
              end;
              var Aviso, Parecida: string;
              var Toma := BaseQueNoCasa(M, R, Rhs, Aviso, Parecida);
              if Toma <> '' then
                Warn(MsgFmt(SF_DSGN_LINT_TIPO_FMT, [Lhs, R.TypeName, Toma, Rhs, Parecida]))
              else if Aviso <> '' then
                Nota(Aviso);
            end
            // ...sin aviso y sin hoja: la tabla no sabe su tipo (la clase lo
            // guarda por codigo); lo juzga el lector del IDE (LintDeForm)
            else
              Inc(ASinJuez);
          end;
      end;
    Result := Warns.Lineas;
    ANotas := Notas.Lineas;
  finally
    ClaseDe.Free;
    Notas.Free;
    Warns.Free;
    RefsDe.Free;
    Heads.Free;
    Stack.Free;
  end;
end;

initialization
  GMetaLock := TObject.Create;
  GTablas := TObjectDictionary<string, TMetaTable>.Create([doOwnsValues]);
  GJubiladas := TList<TJubilada>.Create;

finalization
  for var J in GJubiladas do
    J.Tabla.Free;
  GJubiladas.Free;
  GTablas.Free;
  GMetaLock.Free;

end.
