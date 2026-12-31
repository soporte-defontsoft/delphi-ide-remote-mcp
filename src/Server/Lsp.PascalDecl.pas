unit Lsp.PascalDecl;

{ Las DECLARACIONES de una unidad Pascal, leidas del texto que ve el
  compilador (Lsp.Preproceso.TextoActivo: solo codigo, las ramas inactivas y
  los comentarios ya en blanco): su nombre, sus uses, sus tipos - clases con
  sus propiedades y la visibilidad de cada una, enumerados, conjuntos,
  alias, subrangos, tipos de metodo -, los de las clases (anidados) y los
  del implementation, y las constantes simples del interface.

  No resuelve nombres ni compila nada: lo que pone es lo que esta ESCRITO
  ('TCaption', 'System.UITypes.TColor', 'property Caption;' sin tipo). Que
  tipo es cada nombre lo decide quien lo usa con el alcance de cada unidad
  (Lsp.DesignerMetaGen). Lo que no sabe leer lo salta hasta el ';' que lo
  cierra: una declaracion rara no se lleva por delante la siguiente.

  Por que una unidad: el disenador necesita lo PUBLICADO de cada clase y eso
  solo lo dice la seccion del fuente donde se declara (el LSP no lo da:
  medido el 3-oct-2026 en crudo contra DelphiLSP, ni el completado ni el
  hover traen la visibilidad).

  Es tambien EL lector de clases de los que trabajan por lineas (check-binding,
  insert=metodo, references, add-unit, el resumen de symbols): LeeFuentePascal
  les da cada tipo con la linea de su nombre y la de su 'end', y cada clase
  con sus secciones, sus campos y sus rutinas. Cada uno leia las clases con su
  propia regex y decidia a su manera donde acababa una (el primer 'end;', o
  contando profundidad): un record anidado, una clase sin cuerpo o una de una
  linea los enganaban, y la regla de 'abre bloque' estaba escrita dos veces
  (censo del 4-oct-2026). }

interface

uses
  System.Generics.Collections;

type
  TVisibilidadPas = (vpDefecto, vpPrivada, vpProtegida, vpPublica,
    vpPublicada, vpAutomatizada);

  TPropiedadPas = record
    Nombre: string;
    // tal como va escrito, sin argumentos genericos; '' = redeclarada sin
    // tipo (property Caption;): el tipo es el del ancestro
    Tipo: string;
    Visibilidad: TVisibilidadPas;
    ConIndices: Boolean; // property X[I: Integer]: nunca va a un form
    DeClase: Boolean;    // class property: tampoco
    Linea: Integer;      // 0-based, la de su nombre
  end;

  // una palabra de visibilidad del cuerpo de una clase, donde empieza su seccion
  TSeccionPas = record
    Visibilidad: TVisibilidadPas;
    Palabra: string; // en minusculas, como va: 'public', 'strict private'
    Linea: Integer;  // 0-based, la de la palabra ('strict' si la lleva)
  end;

  // un campo o una rutina declarados en una clase
  TMiembroPas = record
    Nombre: string;
    // campo: su tipo cuando es un nombre (Vcl.StdCtrls.TButton), sin <...>;
    // '' si es otra cosa (array, record, procedure...). Rutina: ''
    Tipo: string;
    Generico: Boolean; // el tipo lleva argumentos genericos (TList<X>)
    Rutina: string;    // 'procedure', 'function', 'constructor'...; '' = campo
    DeClase: Boolean;  // class procedure, class var
    Visibilidad: TVisibilidadPas;
    Linea: Integer;    // 0-based, la de su nombre
    // 0-based, la declaracion entera: la palabra de la rutina (o su 'class')
    // y el ';' que la cierra con sus directivas; en un campo, su nombre y el
    // ';' de la declaracion ('A, B: TButton;' lo comparten). Para quitarla
    LineaIni: Integer;
    LineaFin: Integer;
    // rutina: su firma (FirmaNormalizada: 'procedure(:TObject)'); '' en un campo
    Firma: string;
  end;

  // una rutina CON CUERPO del implementation (o de un programa), de las de la
  // unidad (las anidadas van dentro de la suya): donde esta y que tiene, para
  // quien tiene que saber si un metodo esta vacio o quitarlo entero (el
  // delete de delphi_designer). Las posiciones, en el texto leido, que en
  // LeeFuentePascal es el del fichero
  TCuerpoPas = record
    // como va escrito tras la palabra, sin espacios ni genericos:
    // 'TForm1.Button1Click', 'Rutina'
    Nombre: string;
    Rutina: string;    // 'procedure', 'function', 'constructor'...
    DeClase: Boolean;  // class procedure / class function
    // 0-based: la linea de la palabra (o de su 'class') y la del 'end' del
    // cuerpo
    Linea: Integer;
    LineaFin: Integer;
    // 1-based: el primer caracter de la palabra (o de 'class') y el ultimo de
    // la rutina (el ';' de detras del end, o el end)
    PosIni: Integer;
    PosFin: Integer;
    // 1-based: lo que hay entre el begin (o el asm) y su end, de CuerpoIni a
    // CuerpoFin (vacio si CuerpoFin < CuerpoIni)
    CuerpoIni: Integer;
    CuerpoFin: Integer;
    // declara algo antes del begin: var, const, type, label o una rutina
    ConLocales: Boolean;
  end;

  // ctAyudante: un 'class helper for TX' (Base = TX). Sus metodos se leen como
  // los de una clase (insert=metodo, el dueno de un miembro), pero no es una
  // clase de un form ni de las tablas del disenador
  TClaseTipoPas = (ctEnumerado, ctConjunto, ctSubrango, ctAlias, ctMetodo,
    ctClase, ctRegistro, ctInterfaz, ctReferenciaClase, ctProcedimiento, ctOtro,
    ctAyudante);
  TClasesTipoPas = set of TClaseTipoPas;

  TTipoPas = class
  public
    Nombre: string;            // el simple: 'TButtonStyle'
    Contenedor: string;        // la clase donde se declara ('TCustomButton'; con
                               // puntos si va anidada en otra); '' = de la unidad
    Clase: TClaseTipoPas;
    Fuerte: Boolean;           // 'X = type Y': un tipo con su propia informacion
    Miembros: TArray<string>;  // enumerado; conjunto de un enumerado en linea
    Base: string;              // alias: el destino; conjunto: su base; subrango: el bajo
    Alto: string;              // subrango: el alto
    Ancestro: string;          // clase: el primero de su lista, sin <...>; '' = TObject
    Interfaces: TArray<string>; // clase: las de su lista, detras del ancestro, sin <...>
    Propiedades: TArray<TPropiedadPas>;
    Generica: Boolean;
    // los nombres de sus parametros genericos, como van escritos: TFoo<K, V:
    // class> = ['K', 'V'] (las restricciones no); [] si no es generico
    ParametrosGenericos: TArray<string>;
    // cuantos parametros genericos tiene (0 = ninguno) y cuantos lleva su
    // ancestro: TFoo y TFoo<T, U> son DOS tipos en la misma unidad
    // (REST.Backend.BindSource: el generico desciende del que no lo es)
    Aridad: Integer;
    AncestroAridad: Integer;
    // donde esta ESCRITO el ancestro (su ultimo trozo: el TForm de
    // Vcl.Forms.TForm), linea y columna 0-based en el texto leido; -1 sin
    // ancestro. Para preguntarle al MOTOR que clase es: references juzgaba
    // el parentesco por el nombre simple y juntaba dos TFoo de dos unidades
    // (R1 de la 1.19.2)
    AncestroLinea: Integer;
    AncestroColumna: Integer;
    EnImplementation: Boolean;
    // donde esta, en lineas del texto leido (0-based): la de su nombre y la de
    // su 'end' (clase, record, interfaz, object con cuerpo; -1 si su bloque no
    // se cierra: un fuente a medio escribir) o la de su ';'
    Linea: Integer;
    LineaFin: Integer;
    SinCuerpo: Boolean; // una clase declarada sin bloque: 'EMio = class(Exception);'
    // las de una clase con cuerpo, en orden; las de sus tipos anidados van en
    // los suyos
    Secciones: TArray<TSeccionPas>;
    Campos: TArray<TMiembroPas>;
    Rutinas: TArray<TMiembroPas>;
    // ctMetodo y ctProcedimiento: la firma de su declaracion (FirmaNormalizada:
    // TNotifyEvent = 'procedure(:TObject)'); el juez de un manejador (C7 de la 1.29)
    Firma: string;
    // 'TCustomButton.TButtonStyle' o 'TButton': el nombre con su contenedor
    function NombreCompleto: string;
    // ALinea esta dentro: entre la linea de su nombre y la de su fin
    function Contiene(ALinea: Integer): Boolean;
  end;

  TUnidadPas = class
  public
    Nombre: string;                 // '' = el texto no es una unidad
    UsesInterface: TArray<string>;
    UsesImplementation: TArray<string>;
    Tipos: TObjectList<TTipoPas>;   // todos: interface, implementation, anidados
    // las constantes sin tipo del interface con su valor, los tokens juntos
    // como la base de un tipo ('High(Integer)', '-2'), por la clave de su
    // nombre: lo que puede preguntar un IF de otra unidad (RTLVersion131 =
    // True) y el limite de un subrango de las tablas del disenador
    Constantes: TDictionary<string, string>;
    // un programa o una biblioteca: su nombre (Nombre se queda en '': no es
    // una unidad); sus tipos se leen igual
    Programa: string;
    // las rutinas con cuerpo del implementation, en orden (TCuerpoPas)
    Cuerpos: TArray<TCuerpoPas>;
    // donde acaban las declaraciones del implementation (las de un programa):
    // la posicion, en el texto leido, de lo que las cierra - initialization,
    // el begin del bloque principal o el end final -; 0 si no se llega. La
    // frontera de lo que se inserta: con una regex de 'initialization' y de
    // 'end.', una unidad con 'begin ... end.' recibia la rutina DENTRO de ese
    // bloque (revisor 8, 10-oct-2026; medido: E2070)
    FinDeclaraciones: Integer;
    constructor Create;
    destructor Destroy; override;
    // LA clase llamada ANombre: por su nombre completo (TOuter.TInner) o por el
    // simple, la de la unidad antes que una anidada; las declaraciones
    // adelantadas no estan. nil si no hay. AClases: de que clases de tipo
    // (insert=metodo tambien toma un class helper)
    function Clase(const ANombre: string;
      AClases: TClasesTipoPas = [ctClase]): TTipoPas;
    // ATipo y los tipos que lo contienen, del de fuera al suyo
    function Niveles(ATipo: TTipoPas): TArray<TTipoPas>;
    // como se cualifica en el implementation un metodo de ATipo: cada nivel
    // con sus parametros genericos (TOuter<T>.TInner). Y la regex que lo lee,
    // con otros nombres de parametro o espacios: su inversa
    function NombreDeImplementacion(ATipo: TTipoPas): string;
    function PatronDeImplementacion(ATipo: TTipoPas): string;
    // el tipo mas de dentro de los de AClases que contiene ALinea; nil si
    // ninguno. ASinCabecera: la linea del nombre de un tipo no es suya, es de
    // donde se declara (el dueno de una declaracion)
    function TipoEnLinea(ALinea: Integer; AClases: TClasesTipoPas;
      ASinCabecera: Boolean = False): TTipoPas;
    // el tipo cuyo nombre se declara en ALinea (con bloque antes que sin el:
    // dos en una linea); nil si ninguno. Que una linea es la cabecera de un
    // tipo lo sabe el lector: TFoo<T: class> = class no lo veia una regex
    function TipoQueEmpiezaEn(ALinea: Integer): TTipoPas;
  end;

{ ATiposEnCuerpos: un tipo declarado DENTRO de un cuerpo (el record local de un metodo anonimo, un var en linea de
  tipo record) se salta con su propio end. Solo para quien da UNA rama de los condicionales (Lsp.Rutinas): con las
  dos a la vez - LeeFuentePascal - a una rutina con un begin en cada rama le sobra uno, y el end de un tipo del
  implementation de detras es lo que la cierra; saltado entero, la rutina llegaba al end. de la unidad (segunda
  pasada de revisores de la 1.38, medido en las fuentes del IDE: System.pas, de 930 cuerpos a 84) }
function LeeUnidadPascal(const ATextoActivo: string; ATiposEnCuerpos: Boolean = False): TUnidadPas;

{ Un fuente TAL CUAL (el de un fichero, el de un editor): sus comentarios,
  cadenas y directivas no cuentan, y las dos ramas de un IFDEF se leen, como
  las ve quien lo edita. Las lineas de lo que devuelve son las de AFuente (un
  CR suelto, un LF o un CRLF, un salto). Es el de los que trabajan por lineas. }
function LeeFuentePascal(const AFuente: string): TUnidadPas;

{ Las rutinas CON CUERPO de un bloque de codigo suelto (el code de un INSERT
  de delphi_edit), por su nombre tal como va escrito y en orden; las anidadas
  van dentro de la suya y no cuentan. El bloque se lee como el implementation
  de una unidad, con EL lector. [] si no se puede leer: quien pregunta sigue
  con sus propias comprobaciones. }
function RutinasDeUnBloque(const ACodigo: string): TArray<string>;

{ Las clases de AUnidad y su ancestro como esta escrito ('' = TObject), por
  ClaveDeIdentificador de su nombre simple: el mapa de CadenaDeAncestros. Se
  puede llenar con varias unidades; una clase de la unidad gana a una anidada
  del mismo nombre. }
procedure AnotaAncestros(const AUnidad: TUnidadPas; AMapa: TDictionary<string, string>);

{ El ancestro de AClase en AUnidad por su nombre simple (Vcl.Forms.TForm ->
  TForm, UltimoTrozo); '' si la unidad no la declara o desciende de TObject. Una
  clase de la unidad gana a una anidada del mismo nombre (TUnidadPas.Clase). Lo
  preguntan el renderizador (el ancestro de una raiz) y el servidor
  (AncestroDelForm): eran dos caminos para lo mismo (C30 de la 1.28). }
function AncestroSimple(const AUnidad: TUnidadPas; const AClase: string): string;
{ La base de ATipo declarada ANTES en la misma AUnidad, sin cualificar: el
  compilador mira primero lo que declara la propia unidad, y para eso no hace
  falta el motor. nil si no la hay (cualificada, de otra unidad, o despues).
  EL paso de la cadena de una raiz sin proyecto: lo daban el juez de la raiz
  (Lsp.DesignerMeta) y no los nombres heredados de insert, que proponian el
  Button1 de la base (B4 del revisor del paisaje de la 1.35). }
function BaseDeLaMismaUnidad(const AUnidad: TUnidadPas; ATipo: TTipoPas): TTipoPas;

{ LA cadena de ancestros: AClase, su ancestro, el de este... por AMapa. Para en
  una clase sin ancestro escrito (desciende de TObject), en un ciclo o a los
  ATope eslabones; y en el primero que AMapa no tiene, que va el ultimo y deja
  ASale = True: es por donde la cadena sale de lo leido. Un ancestro
  cualificado (Vcl.Forms.TForm) se busca por su ultimo trozo y va en la cadena
  como esta escrito; si su nombre es el de una ya vista, es otra clase (la de
  fuera de una interpuesta) y la cadena sale por ella. Habia tres recorridos,
  cada uno con sus topes y sus raices (check-binding, add-unit, references;
  este ultimo pregunta al motor desde la 1.19.2: AncestroLinea/AncestroColumna). }
function CadenaDeAncestros(const AMapa: TDictionary<string, string>;
  const AClase: string; out ASale: Boolean; ATope: Integer = 32): TArray<string>;

{ La clase de la cabecera de un metodo en el implementation, por su nombre
  simple ('procedure TOuter<T>.TInner.Pinta;' -> 'TInner'); '' si ALinea no
  es ARutina cualificada. El lector de lo que escribe
  TUnidadPas.NombreDeImplementacion, para un tipo cualquiera: con UN
  identificador delante del punto, references no veia la clase de un metodo
  de una generica ni de una anidada, y la llamada a un override suyo salia
  como un homonimo (medido el 4-oct-2026). }
function ClaseDeImplementacion(const ALinea, ARutina: string): string;

{ LA firma de una rutina o de un tipo de rutina, desde los tokens de su lista
  de parametros (sin los parentesis) y su tipo de resultado: la palabra, y por
  cada parametro su modo y su tipo, sin nombres ni valores por defecto -
  'procedure(Sender: TObject; var Done: Boolean)' = 'procedure(:TObject,
  var:Boolean)'; 'A, B: Integer' son dos; const [ref] es constref; el tipo,
  su ultimo tramo (System.TObject = TObject); un array abierto, 'X[]'. Sin
  espacios: viaja en un hecho de las tablas del disenador. Para un manejador
  de evento no hay juez (el compilador no lo mira: el .dfm se enlaza al
  ejecutar, por el nombre), asi que esta es LA gramatica, una (C7 de la 1.29). }
function FirmaNormalizada(const APalabra: string; const AParams: TArray<string>;
  const AResultado: string): string;

{ AFirma como se lee: 'procedure(TObject; var Boolean)'. }
function FirmaLegible(const AFirma: string): string;

{ Las dos firmas tienen la misma FORMA: la palabra, cuantos parametros, el
  modo de cada uno, si es un array abierto y si hay resultado; los nombres de
  los tipos no. Es lo que se juzga de un manejador: que dos tipos son el mismo
  lo sabe el compilador, que aqui no se pregunta, y el IDE escribe el nombre
  de RTTI donde la declaracion dice otro (medido el 7-nov-2026: TKeyEvent de
  FMX declara var KeyChar: WideChar y los 12 manejadores de los Samples, que
  escribio el IDE, dicen Char). }
function MismaFirma(const A, B: string): Boolean;

{ LA gramatica de las secciones de una clase. No hay juez que preguntar (el
  compilador no se consulta): gramatica PROPIA y UNA, vigilada por test_paisaje.
  La visibilidad de una palabra de seccion ('private', 'strict protected',
  'published'...), sin mayusculas y con cualquier blanco entre 'strict' y la
  otra; False si no lo es. La leen el lector de clases y el insert de un metodo. }
function VisibilidadDePalabra(const APalabra: string; out AVis: TVisibilidadPas;
  out AEstricta: Boolean): Boolean;
{ ...su inversa: la palabra como la escribe el IDE ('' de vpDefecto) }
function PalabraDeVisibilidad(AVis: TVisibilidadPas; AEstricta: Boolean): string;
{ ...y el orden de las secciones en una clase: strict private, private, strict
  protected, protected, public, published, automated - el de la plantilla de un
  form del IDE y el de la visibilidad del lenguaje. Donde va una seccion que se
  CREA (EDIT-055 de la 1.32.0): delante de la primera de rango mayor. }
function RangoDeSeccion(AVis: TVisibilidadPas; AEstricta: Boolean): Integer;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  Lsp.Pascal;

function VisibilidadDePalabra(const APalabra: string; out AVis: TVisibilidadPas;
  out AEstricta: Boolean): Boolean;
var
  P: string;
begin
  AVis := vpDefecto;
  AEstricta := False;
  P := LowerCase(APalabra.Trim);
  // 'strict' y un blanco: la otra palabra va detras ('strict' solo no es nada)
  if (Length(P) > 6) and P.StartsWith('strict') and (P[7] <= ' ') then
  begin
    AEstricta := True;
    P := Copy(P, 7, MaxInt).Trim;
  end;
  Result := True;
  if P = 'private' then
    AVis := vpPrivada
  else if P = 'protected' then
    AVis := vpProtegida
  else if not AEstricta and (P = 'public') then
    AVis := vpPublica
  else if not AEstricta and (P = 'published') then
    AVis := vpPublicada
  else if not AEstricta and (P = 'automated') then
    AVis := vpAutomatizada
  else
  begin
    AVis := vpDefecto;
    AEstricta := False;
    Result := False;
  end;
end;

function PalabraDeVisibilidad(AVis: TVisibilidadPas; AEstricta: Boolean): string;
begin
  case AVis of
    vpPrivada: Result := 'private';
    vpProtegida: Result := 'protected';
    vpPublica: Result := 'public';
    vpPublicada: Result := 'published';
    vpAutomatizada: Result := 'automated';
  else
    Exit('');
  end;
  if AEstricta then
    Result := 'strict ' + Result;
end;

function RangoDeSeccion(AVis: TVisibilidadPas; AEstricta: Boolean): Integer;
begin
  Result := Ord(AVis) * 2 - Ord(AEstricta);
end;

type
  // ttIdentEsc: un identificador escrito con & (&Object, &End): nunca es la
  // palabra reservada que deletrea
  TClaseTok = (ttIdent, ttIdentEsc, ttNumero, ttSimbolo);

  TLectorPas = class
  private
    FTxt, FLow: string;
    FIni, FLen: TArray<Integer>;
    FKind: TArray<TClaseTok>;
    FN, FI: Integer;
    FUnidad: TUnidadPas;
    FEnImpl: Boolean;
    FTiposEnCuerpos: Boolean; // un tipo dentro de un cuerpo se salta con su end (LeeUnidadPascal, ATiposEnCuerpos)
    FUltimaAridad: Integer; // la de los <...> del ultimo LeeNombreDeTipo
    FUltimoIdent: Integer;  // el indice del ultimo identificador que tomo
    FUltimaFirma: string;   // la de la ultima cabecera de SaltaCabeceraDeRutina
    // donde empieza cada linea de FTxt (1-based): la linea de un token
    FLineas: TArray<Integer>;
    // las rutinas con cuerpo del implementation (LeeRutinaConCuerpo)
    FCuerpos: TList<TCuerpoPas>;
    procedure Tokeniza;
    function LineaDeTok(AIdx: Integer): Integer;
    function FinDeBloque: Integer;
    function Mira(AK: Integer = 0): string;
    function EsIdent(AK: Integer = 0): Boolean;
    function EsIdentEn(AIdx: Integer): Boolean;
    function AbreRecord: Boolean;
    function SaltaGenericos: Integer;
    function LeeParametrosGenericos: TArray<string>;
    function Texto(AIdx: Integer): string;
    function Toma: string;
    function Fin: Boolean;
    procedure SaltaBalanceado(const AAbre, ACierra: string);
    procedure SaltaHastaPuntoYComa;
    procedure SaltaHastaEnd;
    function EsAperturaDeClase(AIdx: Integer): Boolean;
    function LeeNombreDeTipo: string;
    function LeeUses: TArray<string>;
    function SaltaCabeceraDeRutina: Boolean;
    function LeeFirma(const APalabra: string): string;
    function SaltaDirectivas: Boolean;
    procedure SaltaRutina(out ACuerpo: Integer; out ALocales: Boolean);
    procedure LeeRutinaConCuerpo;
    procedure SaltaBloque;
    procedure LeeDeclaraciones(AInterface: Boolean);
    procedure LeeSeccionType(const AContenedor: string);
    procedure LeeSeccionConst(AGuarda: Boolean);
    procedure SaltaSeccionVar;
    procedure LeeDefinicionDeTipo(const ANombre, AContenedor: string;
      AGenerica, AFuerte: Boolean; const AParametros: TArray<string>; ALinea: Integer);
    function LeeCuerpoDeClase(ATipo: TTipoPas): Boolean;
    procedure LeeCuerpoDeRegistro(ATipo: TTipoPas);
    function LeeMiembrosDeEnumerado: TArray<string>;
    function AbreBloque(const T, Ant: string): Boolean;
  public
    constructor Create(const ATexto: string; AUnidad: TUnidadPas);
    destructor Destroy; override;
    procedure Lee;
  end;

const
  // las palabras de una cabecera de rutina y sus directivas: PALABRAS_DE_RUTINA
  // y DIRECTIVAS_DE_RUTINA, del lexico (Lsp.Pascal)
  DIRECTIVAS_DE_TIPO: array [0 .. 3] of string = ('deprecated', 'platform',
    'experimental', 'library');
  CONVENCIONES: array [0 .. 5] of string = ('stdcall', 'cdecl', 'safecall',
    'register', 'pascal', 'winapi');

function EnLista(const S: string; const ALista: array of string): Boolean;
begin
  for var X in ALista do
    if S = X then
      Exit(True);
  Result := False;
end;

function FirmaNormalizada(const APalabra: string; const AParams: TArray<string>;
  const AResultado: string): string;
var
  Partes: TArray<string>;
  I, Nombres, Prof: Integer;
  Modo, Tipo, T: string;

  function Es(const APalabraDe: string): Boolean;
  begin
    Result := (I <= High(AParams)) and SameText(AParams[I], APalabraDe);
  end;

begin
  Partes := [];
  I := 0;
  while I <= High(AParams) do
  begin
    // el modo, y el atributo [ref] (const [ref] es constref)
    Modo := '';
    if Es('const') or Es('var') or Es('out') or Es('constref') then
    begin
      Modo := LowerCase(AParams[I]);
      Inc(I);
    end;
    if (I <= High(AParams)) and (AParams[I] = '[') then
    begin
      while (I <= High(AParams)) and (AParams[I] <> ']') do
      begin
        if Es('ref') and (Modo = 'const') then
          Modo := 'constref';
        Inc(I);
      end;
      Inc(I);
    end;
    // los nombres del grupo: cuantos parametros son
    Nombres := 0;
    while (I <= High(AParams)) and (AParams[I] <> ':') and (AParams[I] <> ';') do
    begin
      if AParams[I] <> ',' then
        Inc(Nombres);
      Inc(I);
    end;
    // su tipo (ninguno en un var o un const sin tipo): el ultimo tramo de
    // A.B.C, con lo generico tal cual; un array abierto, 'X[]'
    Tipo := '';
    if (I <= High(AParams)) and (AParams[I] = ':') then
    begin
      Inc(I);
      var Abierto := False;
      if Es('array') and (I + 1 <= High(AParams)) and SameText(AParams[I + 1], 'of') then
      begin
        Abierto := True;
        Inc(I, 2);
      end;
      T := '';
      Prof := 0;
      while (I <= High(AParams)) and not ((Prof = 0) and ((AParams[I] = ';') or (AParams[I] = '='))) do
      begin
        if AParams[I] = '<' then
          Inc(Prof)
        else if AParams[I] = '>' then
          Dec(Prof);
        if (Prof = 0) and (AParams[I] = '.') then
          T := ''
        else
          T := T + AParams[I];
        Inc(I);
      end;
      Tipo := T;
      if Abierto then
        Tipo := Tipo + '[]';
    end;
    // su valor por defecto, hasta el ';' del grupo
    Prof := 0;
    while (I <= High(AParams)) and not ((Prof = 0) and (AParams[I] = ';')) do
    begin
      if (AParams[I] = '(') or (AParams[I] = '[') then
        Inc(Prof)
      else if (AParams[I] = ')') or (AParams[I] = ']') then
        Dec(Prof);
      Inc(I);
    end;
    Inc(I);
    for var K := 1 to Nombres do
      Partes := Partes + [Modo + ':' + Tipo];
  end;
  Result := LowerCase(APalabra) + '(' + string.Join(',', Partes) + ')';
  if AResultado <> '' then
    Result := Result + ':' + AResultado;
end;

{ LA inversa de FirmaNormalizada: la palabra con su '(' ('procedure('), cada
  parametro ('var:Boolean'; las comas de un tipo generico no parten) y lo de
  detras del ')' (':Integer'; '' en un procedimiento). False si AFirma no es
  una firma. La leen FirmaLegible y la forma de MismaFirma. }
function PartesDeFirma(const AFirma: string; out ACabeza, ACola: string;
  out AParams: TArray<string>): Boolean;
var
  Abre, Cierra, Prof, Ini: Integer;
  Dentro: string;
begin
  AParams := [];
  ACabeza := '';
  ACola := '';
  Abre := Pos('(', AFirma);
  Cierra := LastDelimiter(')', AFirma);
  Result := (Abre > 0) and (Cierra > Abre);
  if not Result then
    Exit;
  ACabeza := Copy(AFirma, 1, Abre);
  ACola := Copy(AFirma, Cierra + 1, MaxInt);
  Dentro := Copy(AFirma, Abre + 1, Cierra - Abre - 1);
  Prof := 0;
  Ini := 1;
  for var I := 1 to Length(Dentro) do
    if Dentro[I] = '<' then
      Inc(Prof)
    else if Dentro[I] = '>' then
      Dec(Prof)
    else if (Dentro[I] = ',') and (Prof = 0) then
    begin
      AParams := AParams + [Copy(Dentro, Ini, I - Ini)];
      Ini := I + 1;
    end;
  if Dentro <> '' then
    AParams := AParams + [Copy(Dentro, Ini, MaxInt)];
end;

function FirmaLegible(const AFirma: string): string;
var
  Cabeza, Cola: string;
  Partes: TArray<string>;
begin
  if not PartesDeFirma(AFirma, Cabeza, Cola, Partes) then
    Exit(AFirma);
  for var I := 0 to High(Partes) do
    Partes[I] := Partes[I].Replace(':', ' ').Trim;
  Result := Cabeza + string.Join('; ', Partes) + ')' + Cola.Replace(':', ': ');
end;

{ La forma de AFirma (MismaFirma): 'procedure(:TObject,var:X[])' es
  'procedure(:,var:[])'. }
function FormaDeFirma(const AFirma: string): string;
var
  Cabeza, Cola, Forma: string;
  Partes: TArray<string>;
begin
  // EL pliegue de lo que no es una ruta (Lsp.Pascal)
  if not PartesDeFirma(AFirma, Cabeza, Cola, Partes) then
    Exit(SinMayusculas(AFirma));
  for var I := 0 to High(Partes) do
  begin
    // el modo, hasta su ':', y la marca de un array abierto
    Forma := Copy(Partes[I], 1, Pos(':', Partes[I]));
    if Partes[I].EndsWith('[]') then
      Forma := Forma + '[]';
    Partes[I] := Forma;
  end;
  Result := SinMayusculas(Cabeza) + string.Join(',', Partes) + ')';
  if Cola.StartsWith(':') then
    Result := Result + ':';
end;

function MismaFirma(const A, B: string): Boolean;
begin
  Result := (A <> '') and (FormaDeFirma(A) = FormaDeFirma(B));
end;

{ TTipoPas }

function TTipoPas.NombreCompleto: string;
begin
  if Contenedor = '' then
    Result := Nombre
  else
    Result := Contenedor + '.' + Nombre;
end;

function TTipoPas.Contiene(ALinea: Integer): Boolean;
begin
  Result := (ALinea >= Linea) and (ALinea <= LineaFin);
end;

{ TUnidadPas }

constructor TUnidadPas.Create;
begin
  inherited Create;
  Tipos := TObjectList<TTipoPas>.Create(True);
  Constantes := TDictionary<string, string>.Create;
end;

destructor TUnidadPas.Destroy;
begin
  Constantes.Free;
  Tipos.Free;
  inherited;
end;

function TUnidadPas.Clase(const ANombre: string; AClases: TClasesTipoPas): TTipoPas;
var
  T: TTipoPas;
begin
  Result := nil;
  for T in Tipos do
    if (T.Clase in AClases) and (MismoIdentificador(T.NombreCompleto, ANombre) or
       MismoIdentificador(T.Nombre, ANombre)) then
    begin
      if (T.Contenedor = '') or MismoIdentificador(T.NombreCompleto, ANombre) then
        Exit(T);
      if Result = nil then
        Result := T; // una anidada, si no hay otra
    end;
end;

function TUnidadPas.TipoQueEmpiezaEn(ALinea: Integer): TTipoPas;
begin
  Result := nil;
  for var T in Tipos do
    if (T.Linea = ALinea) and ((Result = nil) or (T.LineaFin > Result.LineaFin)) then
      Result := T;
end;

function TUnidadPas.Niveles(ATipo: TTipoPas): TArray<TTipoPas>;
var
  Cur, Padre: TTipoPas;
begin
  Result := [ATipo];
  Cur := ATipo;
  while Cur.Contenedor <> '' do
  begin
    // el que se llama como su contenedor y lo contiene (dos del mismo nombre,
    // las ramas de un IFDEF: el suyo)
    Padre := nil;
    for var T in Tipos do
      if (T <> Cur) and MismoIdentificador(T.NombreCompleto, Cur.Contenedor) and
         T.Contiene(Cur.Linea) then
      begin
        Padre := T;
        Break;
      end;
    if Padre = nil then
      Break;
    Result := [Padre] + Result;
    Cur := Padre;
  end;
end;

function TUnidadPas.NombreDeImplementacion(ATipo: TTipoPas): string;
var
  N: TArray<TTipoPas>;
begin
  N := Niveles(ATipo);
  // un contenedor que no se encontro: como esta escrito
  if N[0].Contenedor <> '' then
    Result := N[0].Contenedor + '.'
  else
    Result := '';
  for var K := 0 to High(N) do
  begin
    if K > 0 then
      Result := Result + '.';
    Result := Result + N[K].Nombre;
    if Length(N[K].ParametrosGenericos) > 0 then
      Result := Result + '<' + string.Join(', ', N[K].ParametrosGenericos) + '>';
  end;
end;

function TUnidadPas.PatronDeImplementacion(ATipo: TTipoPas): string;
var
  N: TArray<TTipoPas>;
begin
  N := Niveles(ATipo);
  Result := '';
  // (el contenedor, por EL patron de un nombre con puntos de Lsp.Pascal, y su punto)
  if N[0].Contenedor <> '' then
    Result := PatronDeNombreConPuntos(N[0].Contenedor) + '\s*\.\s*';
  for var K := 0 to High(N) do
  begin
    if K > 0 then
      Result := Result + '\s*\.\s*';
    Result := Result + PatronIdentEntero(N[K].Nombre);
    // tantos parametros como tiene, se llamen como se llamen; uno sin ellos
    // no lleva '<' (TFoo y TFoo<T> son dos tipos)
    if Length(N[K].ParametrosGenericos) > 0 then
    begin
      Result := Result + '\s*<\s*' + PATRON_IDENT;
      for var J := 2 to Length(N[K].ParametrosGenericos) do
        Result := Result + '\s*,\s*' + PATRON_IDENT;
      Result := Result + '\s*>';
    end
    else
      Result := Result + '(?!\s*<)';
  end;
end;

function TUnidadPas.TipoEnLinea(ALinea: Integer; AClases: TClasesTipoPas;
  ASinCabecera: Boolean): TTipoPas;
var
  T: TTipoPas;
begin
  Result := nil;
  // el de mas dentro empieza despues que los que lo contienen
  for T in Tipos do
    if (T.Clase in AClases) and T.Contiene(ALinea) and
       (not ASinCabecera or (ALinea > T.Linea)) and
       ((Result = nil) or (T.Linea > Result.Linea) or
        ((T.Linea = Result.Linea) and (T.LineaFin < Result.LineaFin))) then
      Result := T;
end;

{ TLectorPas }

constructor TLectorPas.Create(const ATexto: string; AUnidad: TUnidadPas);
begin
  inherited Create;
  FTxt := ATexto;
  FLow := LowerCase(ATexto);
  FUnidad := AUnidad;
  FCuerpos := TList<TCuerpoPas>.Create;
  // las lineas como las cuentan los que leen por lineas: CRLF, LF o un CR
  // suelto, un salto
  var N := 1;
  SetLength(FLineas, 64);
  FLineas[0] := 1;
  var I := 1;
  while I <= Length(FTxt) do
  begin
    if (FTxt[I] = #13) or (FTxt[I] = #10) then
    begin
      if (FTxt[I] = #13) and (I < Length(FTxt)) and (FTxt[I + 1] = #10) then
        Inc(I);
      if N = Length(FLineas) then
        SetLength(FLineas, N * 2);
      FLineas[N] := I + 1;
      Inc(N);
    end;
    Inc(I);
  end;
  SetLength(FLineas, N);
  Tokeniza;
end;

destructor TLectorPas.Destroy;
begin
  FCuerpos.Free;
  inherited;
end;

procedure TLectorPas.Tokeniza;
var
  I, J, L, Cap: Integer;
  C: Char;

  procedure Pon(AIni, ALen: Integer; AKind: TClaseTok);
  begin
    if FN = Cap then
    begin
      Cap := Cap * 2 + 64;
      SetLength(FIni, Cap);
      SetLength(FLen, Cap);
      SetLength(FKind, Cap);
    end;
    FIni[FN] := AIni;
    FLen[FN] := ALen;
    FKind[FN] := AKind;
    Inc(FN);
  end;

begin
  FN := 0;
  Cap := 0;
  L := Length(FTxt);
  I := 1;
  while I <= L do
  begin
    C := FTxt[I];
    if C <= ' ' then
    begin
      Inc(I);
      Continue;
    end;
    // EL identificador (Lsp.Pascal): aqui ya contaba como letra cualquier
    // caracter no ASCII, y es lo que hace dcc (medido el 4-oct-2026: un euro o
    // un espacio duro dentro de un nombre compilan); habia tres clasificadores
    // de caracter en el servidor, cada uno con su regla
    if EsLetraDeIdent(C) or ((C = '&') and (I < L) and EsLetraDeIdent(FTxt[I + 1])) then
    begin
      var Esc := C = '&';
      if Esc then
        Inc(I); // &Type es el identificador Type
      J := I;
      while (J <= L) and EsCaracterDeIdent(FTxt[J]) do
        Inc(J);
      if Esc then
        Pon(I, J - I, ttIdentEsc)
      else
        Pon(I, J - I, ttIdent);
      I := J;
    end
    else if CharInSet(C, ['0'..'9']) then
    begin
      J := I;
      while (J <= L) and (CharInSet(FTxt[J], ['0'..'9', 'A'..'Z', 'a'..'z', '_']) or
            ((FTxt[J] = '.') and (J < L) and CharInSet(FTxt[J + 1], ['0'..'9']))) do
        Inc(J);
      Pon(I, J - I, ttNumero);
      I := J;
    end
    else if CharInSet(C, ['$', '#', '%']) then
    begin
      J := I + 1;
      while (J <= L) and CharInSet(FTxt[J], ['0'..'9', 'A'..'F', 'a'..'f', '$']) do
        Inc(J);
      Pon(I, J - I, ttNumero);
      I := J;
    end
    else
    begin
      // los de dos caracteres que importan aqui; el resto, de uno. '>=' no:
      // en TFoo<T>=class es el cierre de los genericos y un '=' (Steema,
      // Tee.GridData.Rtti), y una comparacion no se lee en una declaracion
      if (I < L) and ((Copy(FTxt, I, 2) = '..') or (Copy(FTxt, I, 2) = ':=') or
         (Copy(FTxt, I, 2) = '<=') or (Copy(FTxt, I, 2) = '<>')) then
      begin
        Pon(I, 2, ttSimbolo);
        Inc(I, 2);
      end
      else
      begin
        Pon(I, 1, ttSimbolo);
        Inc(I);
      end;
    end;
  end;
  FI := 0;
end;

// Recien leido un bloque hasta su 'end' (consumido): la linea de ese 'end';
// -1 si el texto se acabo sin el
function TLectorPas.FinDeBloque: Integer;
begin
  if (FI > 0) and (FKind[FI - 1] = ttIdent) and SameText(Texto(FI - 1), 'end') then
    Result := LineaDeTok(FI - 1)
  else
    Result := -1;
end;

// La linea (0-based) del token AIdx; la del ultimo si AIdx se pasa
function TLectorPas.LineaDeTok(AIdx: Integer): Integer;
var
  Lo, Hi, Mid, P: Integer;
begin
  if AIdx >= FN then
    AIdx := FN - 1;
  if AIdx < 0 then
    Exit(0);
  P := FIni[AIdx];
  Lo := 0;
  Hi := High(FLineas);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi + 1) div 2;
    if FLineas[Mid] <= P then
      Lo := Mid
    else
      Hi := Mid - 1;
  end;
  Result := Lo;
end;

function TLectorPas.Mira(AK: Integer): string;
var
  K: Integer;
begin
  K := FI + AK;
  if (K < 0) or (K >= FN) then
    Exit('');
  Result := Copy(FLow, FIni[K], FLen[K]);
  // &Object no es la palabra object: un campo &Object de un record cortaba
  // la unidad (uMakerAi.Chat.Mistral; revision de la 1.12.0)
  if FKind[K] = ttIdentEsc then
    Result := '&' + Result
  // ...ni detras de un punto lo es una reservada: Range['A1'].End.Row, de un OleVariant, compila (medido)
  // y cerraba la rutina ahi (D2 de cierre-1-37-0). Las que abren un bloque, igual: tras Obj.Begin o
  // Selection.Range.Case la rutina no cerraba y llegaba al end. de la unidad (rev6 de la 1.38, medido)
  else if ((Result = 'end') or (Result = 'begin') or (Result = 'case') or (Result = 'try') or (Result = 'asm')) and
          (K > 0) and (Copy(FLow, FIni[K - 1], FLen[K - 1]) = '.') then
    Result := '&' + Result;
end;

function TLectorPas.EsIdent(AK: Integer): Boolean;
begin
  Result := EsIdentEn(FI + AK);
end;

function TLectorPas.EsIdentEn(AIdx: Integer): Boolean;
begin
  Result := (AIdx >= 0) and (AIdx < FN) and (FKind[AIdx] in [ttIdent, ttIdentEsc]);
end;

{ 'record' aqui abre un record (con su end), y no es la restriccion de un
  generico (<T: record> o <T: record, IFoo>), que no tiene end. }
function TLectorPas.AbreRecord: Boolean;
begin
  Result := (Mira = 'record') and (Mira(1) <> '>') and (Mira(1) <> ',');
end;

{ Desde un '<' hasta su '>' (consumido): cuantos argumentos o parametros
  genericos hay a su nivel (TFoo<A, B> = 2). }
function TLectorPas.SaltaGenericos: Integer;
var
  Prof: Integer;
  T: string;
begin
  Result := 0;
  Prof := 0;
  while not Fin do
  begin
    T := Mira;
    Toma;
    if T = '<' then
    begin
      Inc(Prof);
      if (Prof = 1) and (Result = 0) then
        Result := 1;
    end
    else if T = '>' then
    begin
      Dec(Prof);
      if Prof <= 0 then
        Exit;
    end
    else if (T = ',') and (Prof = 1) then
      Inc(Result);
  end;
end;

{ Desde el '<' de la cabecera de un tipo generico hasta su '>' (consumido):
  los nombres de sus parametros. En TFoo<K, V: class; T: constructor> son K,
  V y T: detras de ':' las comas separan restricciones, no parametros, y el
  ';' empieza otro grupo. Contadas como SaltaGenericos (que es para los
  ARGUMENTOS: TList<A, B>), TFoo<T: class, constructor> tenia dos y su
  descendiente class(TFoo<X>) buscaba otro (revision de la 1.13.0). }
function TLectorPas.LeeParametrosGenericos: TArray<string>;
var
  Prof: Integer;
  EnRestriccion: Boolean;
  T: string;
begin
  Result := [];
  Prof := 0;
  EnRestriccion := False;
  while not Fin do
  begin
    if (Prof = 1) and not EnRestriccion and EsIdent then
      Result := Result + [Texto(FI)];
    T := Mira;
    Toma;
    if T = '<' then
      Inc(Prof)
    else if T = '>' then
    begin
      Dec(Prof);
      if Prof <= 0 then
        Exit;
    end
    else if (Prof = 1) and (T = ':') then
      EnRestriccion := True
    else if (Prof = 1) and (T = ';') then
      EnRestriccion := False
    else if (Prof = 1) and (T = '[') then
      SaltaBalanceado('[', ']'); // un atributo del parametro
  end;
end;

function TLectorPas.Texto(AIdx: Integer): string;
begin
  if (AIdx < 0) or (AIdx >= FN) then
    Exit('');
  Result := Copy(FTxt, FIni[AIdx], FLen[AIdx]);
end;

function TLectorPas.Toma: string;
begin
  Result := Texto(FI);
  if FI < FN then
    Inc(FI);
end;

function TLectorPas.Fin: Boolean;
begin
  Result := FI >= FN;
end;

// Desde un AAbre, hasta su ACierra (consumido), contando los de dentro
procedure TLectorPas.SaltaBalanceado(const AAbre, ACierra: string);
var
  Prof: Integer;
  T: string;
begin
  Prof := 0;
  while not Fin do
  begin
    T := Mira;
    Toma;
    if T = AAbre then
      Inc(Prof)
    else if T = ACierra then
    begin
      Dec(Prof);
      if Prof <= 0 then
        Exit;
    end;
  end;
end;

{ Hasta el ';' que cierra lo que empieza aqui (consumido), a profundidad 0
  de parentesis, corchetes y records. Un 'end' a profundidad 0 lo cierra
  tambien SIN consumirlo: el ultimo campo de un record o de una clase puede
  ir sin ';'. }
procedure TLectorPas.SaltaHastaPuntoYComa;
var
  Prof: Integer;
  T: string;
begin
  Prof := 0;
  while not Fin do
  begin
    T := Mira;
    if (T = '(') or (T = '[') or AbreRecord then
      Inc(Prof)
    else if (T = ')') or (T = ']') then
      Dec(Prof)
    else if T = 'end' then
    begin
      if Prof <= 0 then
        Exit;
      Dec(Prof);
    end
    else if (T = ';') and (Prof <= 0) then
    begin
      Toma;
      Exit;
    end;
    Toma;
  end;
end;

{ 'class' en AIdx abre un bloque con su 'end' (la declaracion de una clase
  con cuerpo), y no es 'class of', 'class;', 'class function', 'class var',
  ni 'class(TX);' sin cuerpo. }
function TLectorPas.EsAperturaDeClase(AIdx: Integer): Boolean;
var
  K, Prof: Integer;
  S: string;
begin
  K := AIdx + 1;
  S := LowerCase(Texto(K));
  // ni 'class>' / 'class,': la restriccion de un generico (<T: class>)
  if (S = 'of') or (S = ';') or EnLista(S, PALABRAS_DE_RUTINA) or (S = 'var') or
     (S = 'threadvar') or (S = 'property') or (S = '>') or (S = ',') then
    Exit(False);
  while (S = 'abstract') or (S = 'sealed') do
  begin
    Inc(K);
    S := LowerCase(Texto(K));
  end;
  if S = '(' then
  begin
    Prof := 0;
    while K < FN do
    begin
      S := Texto(K);
      if S = '(' then
        Inc(Prof)
      else if S = ')' then
      begin
        Dec(Prof);
        if Prof = 0 then
          Break;
      end;
      Inc(K);
    end;
    Exit(Texto(K + 1) <> ';');
  end;
  Result := True;
end;

{ Desde justo detras de lo que abre un record, una interfaz, un object o un
  helper, hasta su 'end' (consumido), contando los bloques de dentro. }
procedure TLectorPas.SaltaHastaEnd;
var
  Prof: Integer;
  T, Ant: string;
begin
  Prof := 1;
  Ant := '';
  while not Fin do
  begin
    T := Mira;
    if AbreBloque(T, Ant) then
      Inc(Prof)
    else if T = 'end' then
    begin
      Dec(Prof);
      if Prof = 0 then
      begin
        Toma;
        Exit;
      end;
    end;
    Ant := T;
    Toma;
  end;
end;

// Un nombre de tipo: Ident(.Ident)*, sin sus argumentos genericos
function TLectorPas.LeeNombreDeTipo: string;
begin
  Result := '';
  if not EsIdent then
    Exit;
  FUltimoIdent := FI;
  Result := Toma;
  FUltimaAridad := 0;
  if Mira = '<' then
    FUltimaAridad := SaltaGenericos;
  while (Mira = '.') and EsIdent(1) do
  begin
    Toma;
    FUltimoIdent := FI;
    Result := Result + '.' + Toma;
    FUltimaAridad := 0;
    if Mira = '<' then
      FUltimaAridad := SaltaGenericos;
  end;
end;

// La lista de un uses (ya pasado 'uses'), hasta su ';'
function TLectorPas.LeeUses: TArray<string>;
var
  Lista: TList<string>;
  N: string;
begin
  Lista := TList<string>.Create;
  try
    while not Fin do
    begin
      if EsIdent then
      begin
        N := Toma;
        while (Mira = '.') and EsIdent(1) do
        begin
          Toma;
          N := N + '.' + Toma;
        end;
        Lista.Add(N);
        // 'in' con su cadena (ya en blanco): hasta la coma o el ';'
        while not Fin and (Mira <> ',') and (Mira <> ';') do
          Toma;
      end;
      if Mira = ',' then
        Toma
      else
      begin
        if Mira = ';' then
          Toma;
        Break;
      end;
    end;
    Result := Lista.ToArray;
  finally
    Lista.Free;
  end;
end;

{ Lo de detras del ';' de una cabecera que es suyo (virtual; overload;
  message WM_X; external 'x' name 'y';...). True si dice que no hay cuerpo
  (forward, external). Un campo que se llama como una directiva (Message:
  string) no lo es: le sigue ':' o ','. }
function TLectorPas.SaltaDirectivas: Boolean;
var
  T: string;
begin
  Result := False;
  repeat
    T := Mira;
    if not EnLista(T, DIRECTIVAS_DE_RUTINA) or (Mira(1) = ':') or (Mira(1) = ',') then
      Exit;
    if (T = 'forward') or (T = 'external') then
      Result := True;
    SaltaHastaPuntoYComa;
  until Fin;
end;

{ Una cabecera de rutina: procedure|function|... Nombre[<T>](.Nombre)*
  [(params)] [: tipo]; y sus directivas. True si no lleva cuerpo. La
  clausula de resolucion (procedure IFoo.Bar = Baz;) tambien. }
function TLectorPas.SaltaCabeceraDeRutina: Boolean;
var
  Palabra: string;
begin
  FUltimaFirma := '';
  Palabra := Toma; // la palabra de la rutina
  while EsIdent do
  begin
    Toma;
    if Mira = '<' then
      SaltaBalanceado('<', '>');
    if Mira = '.' then
      Toma
    else
      Break;
  end;
  if Mira = '=' then
  begin
    SaltaHastaPuntoYComa;
    Exit(True);
  end;
  // sus parametros y su resultado, por LA firma (C7 de la 1.29: el juez de un
  // manejador de evento); el ';' y lo que quede, como antes
  FUltimaFirma := LeeFirma(Palabra);
  SaltaHastaPuntoYComa;
  Result := SaltaDirectivas;
end;

{ La firma de una cabecera desde aqui: sus parametros si Mira = '(' y su tipo
  de resultado si sigue ':', consumidos (FirmaNormalizada); lo de detras - el
  ';', 'of object', las directivas - se queda. }
function TLectorPas.LeeFirma(const APalabra: string): string;
var
  Params: TArray<string>;
  Prof: Integer;
  Resultado: string;
begin
  Params := [];
  if Mira = '(' then
  begin
    Toma;
    Prof := 0;
    while not Fin do
    begin
      if (Mira = ')') and (Prof = 0) then
      begin
        Toma;
        Break;
      end;
      if (Mira = '(') or (Mira = '[') then
        Inc(Prof)
      else if ((Mira = ')') or (Mira = ']')) and (Prof > 0) then
        Dec(Prof);
      Params := Params + [Toma];
    end;
  end;
  Resultado := '';
  if Mira = ':' then
  begin
    Toma;
    while EsIdent do
    begin
      Resultado := Toma;
      if Mira = '<' then
        SaltaBalanceado('<', '>');
      if Mira = '.' then
        Toma
      else
        Break;
    end;
  end;
  Result := FirmaNormalizada(APalabra, Params, Resultado);
end;

{ Un bloque de sentencias desde su begin/asm/try/case hasta su end. Dentro
  de un asm no hay Pascal: lo cierra el primer end que no es una etiqueta.
  La de Vcl.Graphics y Vcl.Imaging.GIFImg en su rama de 32 bits se llama
  @@END: contada como un end, la rutina acababa ahi y las clases que venian
  detras no salian en la tabla (medido el 4-oct-2026 leyendo como Win32). }
procedure TLectorPas.SaltaBloque;
var
  Prof: Integer;
  T, Ant: string;
  EnAsm: Boolean;
begin
  Prof := 0;
  EnAsm := False;
  Ant := '';
  while not Fin do
  begin
    T := Mira;
    // un tipo declarado DENTRO del cuerpo - el record local de un metodo anonimo, un var en linea de tipo record -
    // trae su propio end: contado como el de un bloque, la rutina acababa ahi y las de detras no se leian (rev6 de
    // la 1.38, medido). Por EL predicado de lo que abre un tipo con su end y EL que lo salta
    // (detras de un punto no abre nada: System.Object(X), en la rama de CLR de Vcl.Controls - medido con las fuentes
    // del IDE: se perdian tres rutinas)
    if FTiposEnCuerpos and not EnAsm and (Ant <> '.') and AbreBloque(T, Ant) then
    begin
      Toma;
      SaltaHastaEnd;
      Ant := 'end';
      Continue;
    end;
    Ant := T;
    Toma;
    if EnAsm then
    begin
      // Mira(-2): lo que va delante del end recien tomado
      if (T = 'end') and (Mira(-2) <> '@') then
      begin
        EnAsm := False;
        Dec(Prof);
        if Prof <= 0 then
          Exit;
      end;
    end
    else if T = 'asm' then
    begin
      EnAsm := True;
      Inc(Prof);
    end
    else if (T = 'begin') or (T = 'try') or (T = 'case') then
      Inc(Prof)
    else if T = 'end' then
    begin
      Dec(Prof);
      if Prof <= 0 then
        Exit;
    end;
  end;
end;

{ Una rutina del implementation: cabecera, declaraciones locales (sus
  tipos se leen: una clase local tambien es una clase) y cuerpo. ACuerpo, el
  token de su begin (o asm); -1 si no tiene (forward, external) o si lo que
  viene no es de una rutina. ALocales: declara algo antes del begin. }
procedure TLectorPas.SaltaRutina(out ACuerpo: Integer; out ALocales: Boolean);
var
  T: string;
  Anidado: Integer;
  SusLocales: Boolean;
begin
  ACuerpo := -1;
  ALocales := False;
  if SaltaCabeceraDeRutina then
    Exit;
  while not Fin do
  begin
    T := Mira;
    if (T = 'begin') or (T = 'asm') then
    begin
      ACuerpo := FI;
      SaltaBloque;
      if Mira = ';' then
        Toma;
      Exit;
    end
    else if T = 'type' then
    begin
      ALocales := True;
      Toma;
      LeeSeccionType('');
    end
    else if (T = 'const') or (T = 'resourcestring') then
    begin
      ALocales := True;
      Toma;
      LeeSeccionConst(False);
    end
    else if (T = 'var') or (T = 'threadvar') then
    begin
      ALocales := True;
      Toma;
      SaltaSeccionVar;
    end
    else if EnLista(T, PALABRAS_DE_RUTINA) then
    begin
      ALocales := True;
      SaltaRutina(Anidado, SusLocales);
    end
    else if T = 'class' then
      Toma
    else if T = 'label' then
    begin
      ALocales := True;
      SaltaHastaPuntoYComa;
    end
    else
      Exit; // algo que no es de una rutina: la deja el que llamo
  end;
end;

{ Una rutina de la unidad en el implementation (o en un programa): se salta
  como cualquiera y, si tiene cuerpo, se apunta en Cuerpos con su nombre y
  donde esta. Mira = su palabra; un 'class' delante ya lo tomo el que llama. }
procedure TLectorPas.LeeRutinaConCuerpo;
var
  Ini, K, Prof, Cuerpo, FinTok: Integer;
  Locales: Boolean;
  C: TCuerpoPas;
  Nombre: string;
begin
  C := Default(TCuerpoPas);
  C.Rutina := Mira;
  Ini := FI;
  if (FI > 0) and SameText(Texto(FI - 1), 'class') then
  begin
    Ini := FI - 1;
    C.DeClase := True;
  end;
  // el nombre como va escrito: los niveles con sus puntos, sin <...>
  Nombre := '';
  K := FI + 1;
  while EsIdentEn(K) do
  begin
    Nombre := Nombre + Texto(K);
    Inc(K);
    if Texto(K) = '<' then
    begin
      Prof := 0;
      while K < FN do
      begin
        if Texto(K) = '<' then
          Inc(Prof)
        else if Texto(K) = '>' then
          Dec(Prof);
        Inc(K);
        if Prof <= 0 then
          Break;
      end;
    end;
    if Texto(K) <> '.' then
      Break;
    Nombre := Nombre + '.';
    Inc(K);
  end;
  SaltaRutina(Cuerpo, Locales);
  if (Cuerpo < 0) or (FI <= Cuerpo + 1) then
    Exit;
  // lo ultimo tomado: el ';' de detras del end, o el end; un texto que se
  // acaba sin el end no apunta nada
  FinTok := FI - 1;
  C.PosFin := FIni[FinTok] + FLen[FinTok] - 1;
  if Texto(FinTok) = ';' then
    Dec(FinTok);
  if not SameText(Texto(FinTok), 'end') or (FinTok <= Cuerpo) then
    Exit;
  C.Nombre := Nombre;
  C.Linea := LineaDeTok(Ini);
  C.LineaFin := LineaDeTok(FinTok);
  C.PosIni := FIni[Ini];
  C.CuerpoIni := FIni[Cuerpo] + FLen[Cuerpo];
  C.CuerpoFin := FIni[FinTok] - 1;
  C.ConLocales := Locales;
  FCuerpos.Add(C);
end;

procedure TLectorPas.SaltaSeccionVar;
begin
  while not Fin do
  begin
    if Mira = '[' then
    begin
      SaltaBalanceado('[', ']');
      Continue;
    end;
    if not EsIdent or not ((Mira(1) = ':') or (Mira(1) = ',')) then
      Exit;
    SaltaHastaPuntoYComa;
    // la convencion de un tipo de rutina va detras de su ';': P: function(A: Integer): Integer; stdcall;
    // Se tomaba por el final de la seccion, la variable siguiente ('Q: function(...)') por una rutina sin
    // nombre, y todas las de detras por anidadas suyas (1.38: 667 metodos de System.SysUtils)
    while EnLista(Mira, CONVENCIONES) and (Mira(1) = ';') do
      SaltaHastaPuntoYComa;
  end;
end;

procedure TLectorPas.LeeSeccionConst(AGuarda: Boolean);
var
  Nombre, Valor: string;
  Ini: Integer;
begin
  while not Fin do
  begin
    if Mira = '[' then
    begin
      SaltaBalanceado('[', ']');
      Continue;
    end;
    if not EsIdent or not ((Mira(1) = '=') or (Mira(1) = ':')) then
      Exit;
    Nombre := Toma;
    if Mira = '=' then
    begin
      Toma;
      Ini := FI;
      SaltaHastaPuntoYComa;
      // su valor, hasta su ';' (antes solo el de un token: el -2 de
      // LVSCW_AUTOSIZE_USEHEADER, donde acaba el limite de TWidth =
      // ColumnHeaderWidth..MaxInt, no llegaba; V17 de la 1.23)
      if AGuarda and (Texto(FI - 1) = ';') then
      begin
        Valor := '';
        for var K := Ini to FI - 2 do
          Valor := Valor + Texto(K);
        FUnidad.Constantes.AddOrSetValue(ClaveDeIdentificador(Nombre), Valor);
      end;
    end
    else
      SaltaHastaPuntoYComa; // con tipo: no es de las que mira un IF
  end;
end;

function TLectorPas.LeeMiembrosDeEnumerado: TArray<string>;
var
  Lista: TList<string>;
  Prof: Integer;
begin
  Lista := TList<string>.Create;
  try
    Toma; // '('
    while not Fin do
    begin
      if EsIdent then
        Lista.Add(Toma);
      // un valor (= expr): hasta la coma o el ')' de fuera
      Prof := 0;
      while not Fin do
      begin
        if Mira = '(' then
          Inc(Prof)
        else if Mira = ')' then
        begin
          if Prof = 0 then
            Break;
          Dec(Prof);
        end
        else if (Mira = ',') and (Prof = 0) then
          Break;
        Toma;
      end;
      if Mira = ',' then
        Toma
      else
      begin
        if Mira = ')' then
          Toma;
        Break;
      end;
    end;
    Result := Lista.ToArray;
  finally
    Lista.Free;
  end;
end;

procedure TLectorPas.LeeDefinicionDeTipo(const ANombre, AContenedor: string;
  AGenerica, AFuerte: Boolean; const AParametros: TArray<string>; ALinea: Integer);
var
  T: TTipoPas;
  P: string;
  Ini, Fin_, K, Prof, Puntos: Integer;
  EsNombre, FinLeido: Boolean;
begin
  FinLeido := False; // la linea de su 'end' (los de bloque); si no, la de su ';'
  T := TTipoPas.Create;
  T.AncestroLinea := -1;
  T.AncestroColumna := -1;
  T.Nombre := ANombre;
  T.Linea := ALinea;
  T.LineaFin := ALinea;
  T.Contenedor := AContenedor;
  T.Generica := AGenerica;
  T.ParametrosGenericos := AParametros;
  T.Aridad := Length(AParametros);
  T.Fuerte := AFuerte;
  T.EnImplementation := FEnImpl;
  T.Clase := ctOtro;
  try
    if Mira = 'packed' then
      Toma;
    P := Mira;
    if P = 'class' then
    begin
      Toma;
      P := Mira;
      if P = 'of' then
      begin
        Toma;
        T.Clase := ctReferenciaClase;
        T.Base := LeeNombreDeTipo;
        SaltaHastaPuntoYComa;
      end
      else if P = ';' then
      begin
        Toma; // la declaracion adelantada: el cuerpo viene despues
        FreeAndNil(T);
      end
      else
      begin
        if P = 'helper' then
        begin
          // class helper [(TOtroHelper)] for TX: su cuerpo, como el de una
          // clase. Se saltaba entero (ctOtro) e insert=metodo contestaba que
          // no encontraba la clase (revision de la 1.13.0)
          Toma;
          T.Clase := ctAyudante;
          if Mira = '(' then
            SaltaBalanceado('(', ')');
          if Mira = 'for' then
          begin
            Toma;
            T.Base := LeeNombreDeTipo;
          end;
        end
        else
          while (Mira = 'abstract') or (Mira = 'sealed') do
            Toma;
        if T.Clase <> ctAyudante then
          T.Clase := ctClase;
        if (T.Clase = ctClase) and (Mira = '(') then
        begin
          Toma;
          T.Ancestro := LeeNombreDeTipo;
          T.AncestroAridad := FUltimaAridad;
          // donde esta escrito, por el lexico (FIni y FLineas son 1-based en
          // FTxt: la resta es la columna 0-based)
          if T.Ancestro <> '' then // (sin ancestro, FUltimoIdent es de otro nombre)
          begin
            T.AncestroLinea := LineaDeTok(FUltimoIdent);
            T.AncestroColumna := FIni[FUltimoIdent] - FLineas[T.AncestroLinea];
          end;
          // las interfaces de la lista, hasta el ')'
          while Mira = ',' do
          begin
            Toma;
            var Una := LeeNombreDeTipo;
            if Una <> '' then
              T.Interfaces := T.Interfaces + [Una];
          end;
          Prof := 1;
          while not Fin do
          begin
            if Mira = '(' then
              Inc(Prof)
            else if Mira = ')' then
            begin
              Dec(Prof);
              if Prof = 0 then
              begin
                Toma;
                Break;
              end;
            end;
            Toma;
          end;
        end;
        if Mira = ';' then
        begin
          Toma; // sin cuerpo: class(TX);
          T.SinCuerpo := True;
        end
        else
        begin
          // sin su end (un fuente a medio escribir: empezo otro tipo antes),
          // LineaFin -1 y lo que sigue es de la seccion
          if LeeCuerpoDeClase(T) then
          begin
            T.LineaFin := FinDeBloque;
            SaltaHastaPuntoYComa; // 'end' ya pasado; sus directivas y el ';'
          end
          else
            T.LineaFin := -1;
          FinLeido := True;
        end;
      end;
    end
    else if P = 'record' then
    begin
      Toma;
      T.Clase := ctRegistro;
      if Mira = 'helper' then
        SaltaHastaEnd
      else
        LeeCuerpoDeRegistro(T);
      T.LineaFin := FinDeBloque;
      FinLeido := True;
      SaltaHastaPuntoYComa;
    end
    else if (P = 'interface') or (P = 'dispinterface') then
    begin
      Toma;
      if Mira = ';' then
      begin
        Toma;
        FreeAndNil(T);
      end
      else
      begin
        T.Clase := ctInterfaz;
        if Mira = '(' then
          SaltaBalanceado('(', ')');
        SaltaHastaEnd;
        T.LineaFin := FinDeBloque;
        FinLeido := True;
        SaltaHastaPuntoYComa;
      end;
    end
    else if P = 'object' then
    begin
      Toma;
      T.Clase := ctRegistro;
      if Mira = '(' then
        SaltaBalanceado('(', ')');
      SaltaHastaEnd;
      T.LineaFin := FinDeBloque;
      FinLeido := True;
      SaltaHastaPuntoYComa;
    end
    else if P = '(' then
    begin
      T.Clase := ctEnumerado;
      T.Miembros := LeeMiembrosDeEnumerado;
      SaltaHastaPuntoYComa;
    end
    else if P = 'set' then
    begin
      Toma;
      if Mira = 'of' then
        Toma;
      T.Clase := ctConjunto;
      if Mira = '(' then
        T.Miembros := LeeMiembrosDeEnumerado
      else
      begin
        Ini := FI;
        T.Base := LeeNombreDeTipo;
        if Mira = '..' then
        begin
          // set of A..B: la base es el subrango
          FI := Ini;
          T.Base := '';
          Toma;
          if Mira = '..' then
          begin
            Toma;
            T.Alto := Toma;
          end;
          T.Base := Texto(Ini) + '..' + T.Alto;
          T.Alto := '';
        end;
      end;
      SaltaHastaPuntoYComa;
    end
    else if (P = 'procedure') or (P = 'function') then
    begin
      Toma;
      // sus parametros y su resultado: la firma que un manejador tiene que tener
      T.Firma := LeeFirma(P);
      T.Clase := ctProcedimiento;
      // el tipo de resultado y 'of object', hasta el ';'
      while not Fin and (Mira <> ';') do
      begin
        if (Mira = 'of') and (Mira(1) = 'object') then
        begin
          Toma;
          T.Clase := ctMetodo;
        end;
        Toma;
      end;
      if Mira = ';' then
        Toma;
      // la convencion de llamada puede ir detras del ';'
      while EnLista(Mira, CONVENCIONES) and (Mira(1) = ';') do
      begin
        Toma;
        Toma;
      end;
    end
    else if P = 'reference' then
    begin
      T.Clase := ctProcedimiento;
      SaltaHastaPuntoYComa;
    end
    else
    begin
      // una expresion hasta el ';': alias, subrango, puntero, array...
      Ini := FI;
      Prof := 0;
      Puntos := -1;
      while not Fin do
      begin
        // un record dentro (TX = array[..] of record ... end;) tambien: con
        // solo parentesis, el primer ';' del record cortaba la unidad
        // (JvProfilerForm, SynPdf; revision de la 1.12.0)
        if (Mira = '(') or (Mira = '[') or AbreRecord then
          Inc(Prof)
        else if (Mira = ')') or (Mira = ']') then
          Dec(Prof)
        else if (Mira = ';') and (Prof <= 0) then
          Break
        else if Mira = 'end' then
        begin
          if Prof <= 0 then
            Break;
          Dec(Prof);
        end
        else if (Mira = '..') and (Prof <= 0) and (Puntos < 0) then
          Puntos := FI;
        Toma;
      end;
      Fin_ := FI; // el ';' (o el end)
      // sin las directivas del final (TX = Integer deprecated;)
      while (Fin_ > Ini) and EnLista(LowerCase(Texto(Fin_ - 1)), DIRECTIVAS_DE_TIPO) do
        Dec(Fin_);
      if Puntos >= 0 then
      begin
        T.Clase := ctSubrango;
        T.Base := '';
        for K := Ini to Puntos - 1 do
          T.Base := T.Base + Texto(K);
        T.Alto := '';
        for K := Puntos + 1 to Fin_ - 1 do
          T.Alto := T.Alto + Texto(K);
      end
      else
      begin
        // Ident(.Ident)* (con sus <...> fuera) es un alias
        EsNombre := (Fin_ > Ini) and EsIdentEn(Ini) and
          (LowerCase(Texto(Ini)) <> 'array') and (LowerCase(Texto(Ini)) <> 'file');
        K := Ini + 1;
        while EsNombre and (K < Fin_) do
        begin
          if (Texto(K) = '.') and (K + 1 < Fin_) and EsIdentEn(K + 1) then
            Inc(K, 2)
          else if Texto(K) = '<' then
          begin
            // los argumentos genericos, hasta el '>' de fuera
            Prof := 0;
            while K < Fin_ do
            begin
              if Texto(K) = '<' then
                Inc(Prof)
              else if Texto(K) = '>' then
              begin
                Dec(Prof);
                if Prof = 0 then
                  Break;
              end;
              Inc(K);
            end;
            Inc(K);
          end
          else
            EsNombre := False;
        end;
        if EsNombre then
        begin
          T.Clase := ctAlias;
          T.Base := Texto(Ini);
          K := Ini + 1;
          while (K + 1 < Fin_) and (Texto(K) = '.') do
          begin
            T.Base := T.Base + '.' + Texto(K + 1);
            Inc(K, 2);
          end;
        end;
      end;
      if Mira = ';' then
        Toma;
    end;
    if T <> nil then
    begin
      if not FinLeido then
      begin
        T.LineaFin := LineaDeTok(FI - 1);
        if T.LineaFin < ALinea then
          T.LineaFin := ALinea;
      end;
      FUnidad.Tipos.Add(T);
    end;
  except
    T.Free;
    raise;
  end;
end;

{ El cuerpo de una clase (o de un class helper), desde detras de su cabecera
  hasta su 'end' (consumido): True. False si no se cierra: empieza otro tipo
  de la seccion antes (un fuente a medio escribir), que queda sin consumir. }
function TLectorPas.LeeCuerpoDeClase(ATipo: TTipoPas): Boolean;
var
  Vis: TVisibilidadPas;
  Props: TList<TPropiedadPas>;
  Secs: TList<TSeccionPas>;
  LosCampos, LasRutinas: TList<TMiembroPas>;
  T: string;
  DeClase: Boolean;
  // los campos de detras de un 'class var', hasta otra seccion o miembro
  EnClassVar: Boolean;

  procedure LeePropiedad;
  var
    P: TPropiedadPas;
  begin
    Toma; // 'property'
    P := Default(TPropiedadPas);
    P.Linea := LineaDeTok(FI);
    P.Nombre := Toma;
    P.Visibilidad := Vis;
    P.DeClase := DeClase;
    if Mira = '[' then
    begin
      P.ConIndices := True;
      SaltaBalanceado('[', ']');
    end;
    if Mira = ':' then
    begin
      Toma;
      P.Tipo := LeeNombreDeTipo;
    end;
    SaltaHastaPuntoYComa;
    // la propiedad por defecto de un array: 'default;' detras
    if (Mira = 'default') and (Mira(1) = ';') then
    begin
      Toma;
      Toma;
    end;
    while EnLista(Mira, DIRECTIVAS_DE_TIPO) and (Mira(1) <> ':') and (Mira(1) <> ',') do
      SaltaHastaPuntoYComa;
    Props.Add(P);
  end;

  // UNA palabra (un token): 'strict' y la suya van aparte, abajo
  function EsVisibilidad(const S: string; out AVis: TVisibilidadPas): Boolean;
  var
    Estricta: Boolean;
  begin
    Result := VisibilidadDePalabra(S, AVis, Estricta) and not Estricta;
  end;

  procedure AnotaSeccion(AVis: TVisibilidadPas; const APalabra: string; ALinea: Integer);
  var
    S: TSeccionPas;
  begin
    S.Visibilidad := AVis;
    S.Palabra := APalabra;
    S.Linea := ALinea;
    Secs.Add(S);
  end;

  // la rutina que empieza aqui (Mira = su palabra) y su cabecera entera,
  // saltada; 'procedure IFoo.Bar = Baz;' (la clausula de resolucion de una
  // interfaz) no declara ninguna
  procedure LeeRutina;
  var
    M: TMiembroPas;
    Anota: Boolean;
  begin
    Anota := EsIdent(1) and (Mira(2) <> '.');
    M := Default(TMiembroPas);
    if Anota then
    begin
      M.Nombre := Texto(FI + 1);
      M.Rutina := Mira;
      M.DeClase := DeClase;
      M.Visibilidad := Vis;
      M.Linea := LineaDeTok(FI + 1);
      // la de su 'class', que el que llama ya tomo
      if DeClase then
        M.LineaIni := LineaDeTok(FI - 1)
      else
        M.LineaIni := LineaDeTok(FI);
    end;
    SaltaCabeceraDeRutina;
    if Anota then
    begin
      M.LineaFin := LineaDeTok(FI - 1);
      M.Firma := FUltimaFirma;
      LasRutinas.Add(M);
    end;
  end;

  // 'A, B: TButton;': los campos de una declaracion, con su tipo si es un
  // nombre ('' si es un array, un record, un procedure...)
  procedure LeeCampos;
  var
    Nuevos: TArray<TMiembroPas>;
    M: TMiembroPas;
    Tipo: string;
    Generico: Boolean;
    Ini: Integer;
  begin
    Nuevos := [];
    while EsIdent do
    begin
      M := Default(TMiembroPas);
      M.Linea := LineaDeTok(FI);
      M.Nombre := Toma;
      M.Visibilidad := Vis;
      M.DeClase := EnClassVar;
      Nuevos := Nuevos + [M];
      if Mira = ',' then
        Toma
      else
        Break;
    end;
    if Mira <> ':' then
    begin
      SaltaHastaPuntoYComa; // no es un campo: lo que no se sabe leer
      Exit;
    end;
    Toma;
    // el tipo es un nombre si detras viene el ';' (o el end del ultimo); si
    // no, se vuelve atras: un 'record' consumido aqui desbalanceaba el salto
    Ini := FI;
    Tipo := LeeNombreDeTipo;
    Generico := FUltimaAridad > 0;
    if (Tipo = '') or ((Mira <> ';') and (Mira <> 'end')) then
    begin
      FI := Ini;
      Tipo := '';
      Generico := False;
    end;
    SaltaHastaPuntoYComa;
    for M in Nuevos do
    begin
      var C := M;
      C.Tipo := Tipo;
      C.Generico := Generico;
      // la declaracion entera: su nombre y el ';' que comparte con las demas
      C.LineaIni := C.Linea;
      C.LineaFin := LineaDeTok(FI - 1);
      LosCampos.Add(C);
    end;
  end;

var
  NuevaVis: TVisibilidadPas;
begin
  Result := True;
  Vis := vpDefecto;
  EnClassVar := False;
  Props := TList<TPropiedadPas>.Create;
  Secs := TList<TSeccionPas>.Create;
  LosCampos := TList<TMiembroPas>.Create;
  LasRutinas := TList<TMiembroPas>.Create;
  try
    while not Fin do
    begin
      T := Mira;
      DeClase := False;
      if T = 'end' then
      begin
        Toma;
        Break;
      end;
      // 'strict' delante de private/protected; un campo Strict: Boolean no
      var Estricta: Boolean;
      if (T = 'strict') and VisibilidadDePalabra(T + ' ' + Mira(1), Vis, Estricta) then
      begin
        EnClassVar := False;
        var LineaStrict := LineaDeTok(FI);
        Toma;
        AnotaSeccion(Vis, PalabraDeVisibilidad(Vis, True), LineaStrict);
        Toma;
        Continue;
      end;
      if EsVisibilidad(T, NuevaVis) and (Mira(1) <> ':') and (Mira(1) <> ',') and
         (Mira(1) <> '=') then
      begin
        Vis := NuevaVis;
        EnClassVar := False;
        AnotaSeccion(Vis, T, LineaDeTok(FI));
        Toma;
        Continue;
      end;
      if T = '[' then
      begin
        SaltaBalanceado('[', ']');
        Continue;
      end;
      if T = 'class' then
      begin
        Toma;
        DeClase := True;
        T := Mira;
        if T = 'property' then
          LeePropiedad
        else if EnLista(T, PALABRAS_DE_RUTINA) then
        begin
          LeeRutina
        end
        else if (T = 'var') or (T = 'threadvar') then
        begin
          Toma;
          EnClassVar := True;
          Continue;
        end;
        EnClassVar := False;
        Continue;
      end;
      if EnLista(T, PALABRAS_DE_RUTINA) then
      begin
        EnClassVar := False;
        LeeRutina;
        Continue;
      end;
      if T = 'property' then
      begin
        EnClassVar := False;
        LeePropiedad;
        Continue;
      end;
      if T = 'type' then
      begin
        EnClassVar := False;
        Toma;
        LeeSeccionType(ATipo.NombreCompleto);
        Continue;
      end;
      if (T = 'const') or (T = 'resourcestring') then
      begin
        EnClassVar := False;
        Toma;
        LeeSeccionConst(False);
        Continue;
      end;
      if (T = 'var') or (T = 'threadvar') then
      begin
        EnClassVar := False;
        Toma;
        Continue;
      end;
      if T = ';' then
      begin
        Toma;
        Continue;
      end;
      if EsIdent then
      begin
        // 'Nombre =' fuera de una seccion type no es un tipo anidado (esos van
        // detras de su 'type', y LeeSeccionType los lee todos). Con el nombre
        // de esta clase es su cabecera otra vez: la otra rama de un IFDEF
        // ({$IFDEF A} TFoo = class(TA) {$ELSE} TFoo = class(TB) {$ENDIF}),
        // que el lector de las dos ramas ve aqui; se salta y lo de detras
        // sigue siendo suyo. Con otro, la clase no se cerro: acaba aqui sin su
        // end y ese tipo es el siguiente de la seccion. Leidos como anidados,
        // todo lo de detras quedaba dentro de esta clase e insert=metodo
        // escribia TFoo.TBar.X (revision de la 1.13.0)
        if (Mira(1) = '=') or (Mira(1) = '<') then
        begin
          if not MismoIdentificador(Texto(FI), ATipo.Nombre) then
          begin
            Result := False;
            Break;
          end;
          Toma;
          if Mira = '<' then
            SaltaBalanceado('<', '>');
          if Mira = '=' then
            Toma;
          if Mira = 'packed' then
            Toma;
          if Mira = 'class' then
          begin
            Toma;
            while (Mira = 'abstract') or (Mira = 'sealed') do
              Toma;
            if Mira = '(' then
              SaltaBalanceado('(', ')');
          end;
        end
        else
          LeeCampos;
        Continue;
      end;
      Toma; // lo que no se sabe leer
    end;
    ATipo.Propiedades := Props.ToArray;
    ATipo.Secciones := Secs.ToArray;
    ATipo.Campos := LosCampos.ToArray;
    ATipo.Rutinas := LasRutinas.ToArray;
  finally
    LasRutinas.Free;
    LosCampos.Free;
    Secs.Free;
    Props.Free;
  end;
end;

{ Un record avanzado, desde detras de 'record' hasta su 'end' (consumido):
  sus campos y sus metodos se saltan, sus tipos anidados se leen
  (TArchitectures = set of TOSVersion.TArchitecture: el enumerado vive en
  un record de System.SysUtils). }
procedure TLectorPas.LeeCuerpoDeRegistro(ATipo: TTipoPas);
var
  Prof: Integer;
  T, Ant: string;
begin
  Prof := 1;
  Ant := '';
  while not Fin do
  begin
    T := Mira;
    if (Prof = 1) and (T = 'type') then
    begin
      Toma;
      LeeSeccionType(ATipo.NombreCompleto);
      Ant := '';
      Continue;
    end;
    if AbreBloque(T, Ant) then
      Inc(Prof)
    else if T = 'end' then
    begin
      Dec(Prof);
      if Prof = 0 then
      begin
        Toma;
        Exit;
      end;
    end;
    Ant := T;
    Toma;
  end;
end;

{ Una seccion type: Nombre[<T>] = [type] definicion; hasta lo que no es una
  declaracion de tipo (otra seccion, un miembro de la clase, el end). }
procedure TLectorPas.LeeSeccionType(const AContenedor: string);
var
  Nombre: string;
  Generica, Fuerte: Boolean;
  Parametros: TArray<string>;
  LineaNombre: Integer;
begin
  while not Fin do
  begin
    if Mira = '[' then
    begin
      SaltaBalanceado('[', ']');
      Continue;
    end;
    if Mira = ';' then
    begin
      Toma;
      Continue;
    end;
    if not EsIdent or not ((Mira(1) = '=') or (Mira(1) = '<')) then
      Exit;
    LineaNombre := LineaDeTok(FI);
    Nombre := Toma;
    Generica := False;
    Parametros := [];
    if Mira = '<' then
    begin
      Parametros := LeeParametrosGenericos;
      Generica := True;
    end;
    if Mira <> '=' then
    begin
      SaltaHastaPuntoYComa;
      Continue;
    end;
    Toma;
    Fuerte := False;
    if Mira = 'type' then
    begin
      Toma;
      Fuerte := True;
    end;
    LeeDefinicionDeTipo(Nombre, AContenedor, Generica, Fuerte, Parametros, LineaNombre);
  end;
end;

procedure TLectorPas.LeeDeclaraciones(AInterface: Boolean);
var
  T: string;
begin
  while not Fin do
  begin
    T := Mira;
    if (T = 'implementation') or (T = 'initialization') or (T = 'finalization') or
       (T = 'end') or (AInterface and (T = 'begin')) then
      Exit;
    if (T = 'begin') or (T = 'asm') then
    begin
      // el bloque principal (begin..end.) o el cuerpo de una rutina otra vez:
      // la otra rama de un IFDEF ({$IFDEF PUREPASCAL} begin..end; {$ELSE}
      // asm..end; {$ENDIF}), que el lector de las dos ramas ve suelto. Si
      // detras de su end no viene el punto, era eso: se salta y se sigue.
      // Paraba aqui, y las clases del implementation que venian detras no
      // estaban (revision de la 1.13.0)
      var Ini := FI;
      SaltaBloque;
      if Fin or (Mira = '.') then
      begin
        FI := Ini;
        Exit;
      end;
      Continue;
    end;
    if T = 'uses' then
    begin
      Toma;
      if AInterface then
        FUnidad.UsesInterface := FUnidad.UsesInterface + LeeUses
      else
        FUnidad.UsesImplementation := FUnidad.UsesImplementation + LeeUses;
    end
    else if T = 'type' then
    begin
      Toma;
      LeeSeccionType('');
    end
    else if (T = 'const') or (T = 'resourcestring') then
    begin
      Toma;
      LeeSeccionConst(AInterface and (T = 'const'));
    end
    else if (T = 'var') or (T = 'threadvar') then
    begin
      Toma;
      SaltaSeccionVar;
    end
    else if EnLista(T, PALABRAS_DE_RUTINA) then
    begin
      if AInterface then
        SaltaCabeceraDeRutina
      else
        LeeRutinaConCuerpo;
    end
    else if T = '[' then
      SaltaBalanceado('[', ']')
    else if (T = 'exports') or (T = 'label') then
      SaltaHastaPuntoYComa
    else
      Toma; // 'class' de 'class procedure TX.Y', o lo que no se sabe leer
  end;
end;

procedure TLectorPas.Lee;
begin
  // un programa o una biblioteca: sus tipos tambien (una clase de un .dpr de
  // consola es tan clase como la de una unidad); sus rutinas llevan cuerpo
  if (Mira = 'program') or (Mira = 'library') then
  begin
    Toma;
    FUnidad.Programa := Toma;
    while (Mira = '.') and EsIdent(1) do
    begin
      Toma;
      FUnidad.Programa := FUnidad.Programa + '.' + Toma;
    end;
    SaltaHastaPuntoYComa;
    FEnImpl := True;
    LeeDeclaraciones(False);
    if not Fin then
      FUnidad.FinDeclaraciones := FIni[FI];
    Exit;
  end;
  if Mira <> 'unit' then
    Exit;
  Toma;
  FUnidad.Nombre := Toma;
  while (Mira = '.') and EsIdent(1) do
  begin
    Toma;
    FUnidad.Nombre := FUnidad.Nombre + '.' + Toma;
  end;
  SaltaHastaPuntoYComa;
  if Mira = 'interface' then
    Toma;
  FEnImpl := False;
  LeeDeclaraciones(True);
  if Mira = 'implementation' then
  begin
    Toma;
    FEnImpl := True;
    LeeDeclaraciones(False);
    if not Fin then
      FUnidad.FinDeclaraciones := FIni[FI];
  end;
end;

function LeeUnidadPascal(const ATextoActivo: string; ATiposEnCuerpos: Boolean): TUnidadPas;
var
  L: TLectorPas;
begin
  Result := TUnidadPas.Create;
  try
    L := TLectorPas.Create(ATextoActivo, Result);
    try
    L.FTiposEnCuerpos := ATiposEnCuerpos;
    L.Lee;
    Result.Cuerpos := L.FCuerpos.ToArray;
    finally
      L.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function LeeFuentePascal(const AFuente: string): TUnidadPas;
begin
  // CodigoPascal: comentarios, cadenas y directivas en blanco, con el mismo
  // largo y los saltos en su sitio (las lineas del lector son las del fuente)
  Result := LeeUnidadPascal(CodigoPascal(AFuente));
end;

function RutinasDeUnBloque(const ACodigo: string): TArray<string>;
var
  U: TUnidadPas;
begin
  Result := [];
  try
    U := LeeFuentePascal('unit Bloque; interface implementation' + sLineBreak + ACodigo +
      sLineBreak + 'end.');
    try
      for var C in U.Cuerpos do
        Result := Result + [C.Nombre];
    finally
      U.Free;
    end;
  except
    Result := [];
  end;
end;

function ClaseDeImplementacion(const ALinea, ARutina: string): string;
const
  // un nivel: su nombre y, si es generico, sus parametros (EL patron de
  // Lsp.Pascal, el mismo que lee ColumnaDelNombreDeRutina)
  NIVEL = PATRON_NIVEL_DE_CABECERA;
var
  M: TMatch;
begin
  Result := '';
  M := TRegEx.Match(ALinea, '(?i)\b' + PatronPalabraDeRutina + '\s+(' + NIVEL +
    '(?:\s*\.\s*' + NIVEL + ')*?)\s*\.\s*' + PatronIdentEntero(ARutina));
  if not M.Success then
    Exit;
  Result := TRegEx.Replace(M.Groups[1].Value, PATRON_PARAMS_GENERICOS, '');
  Result := UltimoTrozo(TRegEx.Replace(Result, '\s', ''));
end;

function AncestroSimple(const AUnidad: TUnidadPas; const AClase: string): string;
begin
  Result := '';
  var T := AUnidad.Clase(AClase);
  if T <> nil then
    Result := UltimoTrozo(T.Ancestro);
end;

function BaseDeLaMismaUnidad(const AUnidad: TUnidadPas; ATipo: TTipoPas): TTipoPas;
begin
  Result := nil;
  if (AUnidad = nil) or (ATipo = nil) or (UltimoTrozo(ATipo.Ancestro) = '') or ATipo.Ancestro.Contains('.') then
    Exit;
  var Local := AUnidad.Clase(UltimoTrozo(ATipo.Ancestro));
  // (antes en el fichero: un ciclo de un fuente a medio escribir no da vueltas)
  if (Local <> nil) and (Local <> ATipo) and (Local.Linea < ATipo.Linea) then
    Result := Local;
end;

procedure AnotaAncestros(const AUnidad: TUnidadPas; AMapa: TDictionary<string, string>);
var
  T: TTipoPas;
  K: string;
begin
  for T in AUnidad.Tipos do
    if T.Clase = ctClase then
    begin
      K := ClaveDeIdentificador(T.Nombre);
      if (T.Contenedor = '') or not AMapa.ContainsKey(K) then
        AMapa.AddOrSetValue(K, T.Ancestro);
    end;
end;

function CadenaDeAncestros(const AMapa: TDictionary<string, string>;
  const AClase: string; out ASale: Boolean; ATope: Integer): TArray<string>;
var
  Cur, Anc, K: string;
  Vistas: TArray<string>;
begin
  ASale := False;
  Result := [];
  Vistas := [];
  Cur := AClase;
  while (Cur <> '') and (Length(Result) < ATope) do
  begin
    K := ClaveDeIdentificador(UltimoTrozo(Cur));
    // un ciclo (un fuente a medio escribir): se para. Pero uno cualificado
    // con el nombre de una ya vista es OTRA clase, la de fuera de una
    // interpuesta (TBaseForm = class(UBase.TBaseForm)): una clase no es su
    // propio ancestro, y la cadena sale por ahi. Se tomaba por un ciclo y la
    // cadena quedaba completa: check-binding daba por sobrantes los
    // componentes heredados (revision de la 1.13.0)
    for var V in Vistas do
      if V = K then
      begin
        if Pos('.', Cur) > 0 then
        begin
          Result := Result + [Cur];
          ASale := True;
        end;
        Exit;
      end;
    Vistas := Vistas + [K];
    Result := Result + [Cur];
    if not AMapa.TryGetValue(K, Anc) then
    begin
      ASale := True;
      Exit;
    end;
    Cur := Anc;
  end;
end;

function TLectorPas.AbreBloque(const T, Ant: string): Boolean;
begin
  // lo que abre un bloque que acaba en su 'end': un record, un object (no el
  // 'of object' de un tipo de metodo), una interfaz (no su declaracion
  // adelantada) o una clase. EL predicado de SaltaHastaEnd y de
  // LeeCuerpoDeRegistro: eran dos conjuntos, y solo uno contaba las
  // interfaces (W13; B9 de la 1.29, con UnInterfaceDentroDeUnRecord de guarda)
  Result := AbreRecord or ((T = 'object') and (Ant <> 'of')) or
    (T = 'dispinterface') or ((T = 'interface') and (Mira(1) <> ';')) or
    ((T = 'class') and EsAperturaDeClase(FI));
end;

end.
