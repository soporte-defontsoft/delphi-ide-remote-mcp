unit Lsp.Pascal;

{ EL LEXICO PASCAL de la casa: que es codigo, que es cadena, que es comentario
  y que es directiva en un texto Pascal. Todo lo que lee texto Pascal se lo
  pregunta a esta unidad y no lleva su propia regla.

  La regla, entera:
  - un // fuera de una cadena y de otro comentario comenta hasta el final de
    su linea, haya lo que haya detras (una llave, una comilla, una directiva);
  - una llave abre un comentario hasta la PRIMERA llave que cierra (no se
    anidan), y parentesis-asterisco hasta el primer asterisco-parentesis; los
    dos son una directiva si lo primero de dentro es un dolar;
  - una comilla abre una cadena hasta la comilla que la cierra en la MISMA
    linea (dos seguidas son una comilla dentro): una cadena no pasa de su
    linea, y la que no se cierra acaba ahi, como para el compilador;
  - tres o mas comillas (en numero impar) con el salto de linea JUSTO detras
    abren una cadena de varias lineas (Delphi 12), que acaba en la primera
    linea que empieza por las mismas comillas; con un blanco detras no la
    abren, que dcc dice E2052 (cadena sin cerrar; medido en la revision de
    la 1.10.0);
  - dentro de un comentario o de una cadena no hay nada mas: ni otro
    comentario, ni una cadena, ni una directiva.

  Por que una unidad: el 2-oct-2026 el censo por lo que HACE el codigo dio una
  docena de lectores de texto Pascal, cada uno con su trozo de la regla, y una
  sonda midio nueve fallos en cuatro tools: adduses caia con un indice fuera de
  rango tras un comentario de llave con 'https://' dentro, un rename dejaba
  sin renombrar la referencia que iba detras de un comentario de llave con un
  apostrofo, INSERT negaba una firma con 'http://' en un valor por defecto y
  otra con un parentesis en un comentario, un end.
  comentado negaba INSERT, y dos escrituras caian DENTRO de un comentario
  diciendo que se habian hecho (INSERT en un .dpr, add-unit), y el digest
  listaba una declaracion comentada y perdia otra. Antes, el 27-sep, cuatro
  lectores de directivas con su regex veian las comentadas. Y dos revisores,
  antes del tag, los sitios que el censo no vio: el CreateForm de un .dpr,
  la directiva de detras de una entrada, lo que se escribe detras de una
  linea que abre un comentario, el rename de un simbolo.
  David: "El paisaje querido, el paisaje, es la parte mas importante de la
  programacion sana". }

interface

type
  // Lo que es cada caracter de un texto Pascal. cpComentario es el de llave
  // o de parentesis-asterisco; cpLinea, el de //.
  TClasePascal = (cpCodigo, cpCadena, cpComentario, cpLinea, cpDirectiva);
  TClasesPascal = set of TClasePascal;

  // Una directiva de compilacion DE VERDAD de un texto Pascal, en sus dos
  // formas (llave-dolar y parentesis-asterisco-dolar): nunca la que va dentro
  // de un comentario (llaves, parentesis-asterisco o //) ni de una cadena.
  TDirectivaPascal = record
    Nombre: string;         // en mayusculas: I, INCLUDE, IFDEF, APPTYPE...
    Argumento: string;      // lo que va detras del nombre, tal cual
    Inicio, Largo: Integer; // la directiva entera en el texto (1-based)
    InicioArg: Integer;     // donde empieza Argumento en el texto
  end;

  // Que hace con su bloque una directiva condicional (lo dice CondicionalDe):
  // lo abre (IF, IFDEF, IFNDEF, IFOPT), pasa a otra rama con su condicion
  // (ELSEIF) o a la de lo demas (ELSE), o lo cierra (ENDIF, IFEND); cdNinguno,
  // cualquier otra directiva.
  TCondicional = (cdNinguno, cdAbre, cdRama, cdSiNo, cdCierra);

  // Que fichero nombra una directiva de FICHERO (lo dice DirectivaDeFicheroDe):
  // un fuente que incluye (I, INCLUDE), un recurso que enlaza (R, RESOURCE) o un
  // objeto que enlaza (L, LINK); dfNinguna, cualquier otra directiva.
  TDirectivaDeFichero = (dfNinguna, dfInclude, dfRecurso, dfObjeto);

  // Un trozo del argumento de una directiva de FICHERO (I, R, L): una ruta
  // entre comillas, o hasta el primer blanco si va sin ellas.
  TTrozoDeDirectiva = record
    Texto: string;   // sin sus comillas
    Comilla: Char;   // la que lo abre; #0 si va sin
    Inicio: Integer; // donde empieza Texto en el argumento (1-based)
  end;

// Largo del comentario o directiva que empieza en S[I] (0 si no empieza uno)
function CommentLen(const S: string; I: Integer): Integer;
// Largo de la cadena que empieza en S[I] (0 si no empieza una)
function QuoteLen(const S: string; I: Integer): Integer;

// El salto de linea que de verdad ACABA la linea en la que esta APos: el
// primero desde APos que es codigo. Uno de dentro de un comentario de bloque
// o de una cadena de varias lineas que se abrio en ella no la acaba, y lo
// que se escribe "detras de la linea" caia ahi, DENTRO del comentario: un
// INSERT en un .dpr detras de 'System.SysUtils; { las units', un uses creado
// detras de 'interface { la parte' (revision de la 1.10.0, medido).
// Length(ATexto) + 1 si no hay ninguno.
function FinDeLinea(const ATexto: string; APos: Integer): Integer;
// Lo mismo por lineas (sin sus saltos): la linea donde acaba la ALinea
// (0-based) de ALineas.
function LineaQueCierra(const ALineas: TArray<string>; ALinea: Integer): Integer;

// La clase de cada caracter de ATexto: Result[I] es la de ATexto[I] (1-based;
// Result[0] no se usa). EL recorrido: lo demas de esta unidad sale de aqui.
function ClasesPascal(const ATexto: string): TArray<TClasePascal>;

// ATexto con lo que NO es de AConserva en blancos: el mismo largo y los
// saltos en su sitio, asi que una posicion o un numero de linea de la vista
// vale en el texto. [cpCodigo] = solo el codigo; [cpCadena] = solo las cadenas.
function VistaPascal(const ATexto: string; AConserva: TClasesPascal): string;

// El codigo y las cadenas; comentarios y directivas, en blanco (la vista de
// los que buscan codigo sin leer el comentado: un StyleLookup mencionado en
// un comentario fue un "hallazgo" del lint, 2026-08-23)
function BlankComments(const S: string): string;

// El CODIGO solo: cadenas, comentarios y directivas en blanco. La vista de
// los que buscan estructura (end., uses, program, una clase, una firma, el
// ';' que la cierra): un end. comentado negaba INSERT, y un 'program viejo;
// uses X;' comentado se tomaba por la cabecera (sonda del 2-oct-2026)
function CodigoPascal(const S: string): string;

{ S con cada '<' de COMPARACION como '>', y cada '<=' como '>=': la misma longitud y las mismas
  columnas. Para el texto que se le da al motor al que se le PREGUNTA (Lsp.Session): DelphiLSP
  contesta null por el nombre escrito justo antes de un '<' o un '<=' sin parentesis (if Total <
  10), y contesta con '=', con '>' y con '<>' (medido el 22-dic-2026 en 13.1 y en 13.2, 10 de 10):
  ese uso quedaba "unverified" y un rename se negaba. A quien se refiere un nombre no depende de
  cual de las dos comparaciones lleve detras. Con '>' y no con '=': quien define como se compara con
  '<' lo define tambien con '>', y si eso no da un Boolean (un criterio de consulta) el tipo de lo que
  sigue sale del operador (revisor de la 1.38). NUNCA para el que lee errores (el lint).
  Tampoco donde el motor CALCULA el valor y lo ensena: en una constante (const X = 5 < 20) y en el
  valor por defecto de un parametro. Hover decia False de una que es True (revisor de la 1.38); alli
  el nombre de delante de un '<' sigue sin respuesta, como antes.
  GRAMATICA PROPIA, declarada: no hay juez a quien preguntar -el motor es quien no contesta-. Lo que
  PUEDE ser un generico (TList<Integer>, Foo<T>(X)) se deja como esta, y en la duda tambien
  (AbreGenerico): lo que se pierde es lo de antes }
function ComparacionesAlReves(const S: string): string;

// Donde empieza, 1-based en su linea, el comentario // de cada una de
// ALineas (0 si no lleva), con el estado que traen las de antes: un // dentro
// de una llave o de una cadena no es un comentario de linea. Las lineas, sin
// sus saltos.
function ComentariosDeLinea(const ALineas: TArray<string>): TArray<Integer>;

// LAS directivas reales de ATexto, en orden: el UNICO lector de directivas
// (las de fichero I/R/L de la mudanza y de la puerta del build, los
// condicionales de un uses partido en ramas, el detector de tests, lo que una
// entrada quitada de un uses deja detras). Cuatro lectores con su regex sobre
// el texto crudo veian una directiva COMENTADA -tambien con //- o dentro de
// una cadena, y no la forma parentesis-asterisco (revision del 27-sep-2026,
// David: "incluso //"). AMarca, lo que sigue a la llave: '$' las del
// compilador; '%' las marcas que escribe el IDE y el compilador no lee
// ({%CLASSGROUP 'FMX.Controls.TControl'} de un modulo de datos).
// AConListas: ademas, los elementos de detras de una LISTA de directivas escrita en un comentario (un Q-, una coma
// y una I con su fichero: dcc la incluye), cada uno como una directiva mas CON EL MISMO Inicio y Largo, los del
// comentario. Solo para quien lee directivas de FICHERO o lo que cambia donde escribe el compilador (la puerta del
// build): los demas cuentan con una entrada por comentario (el uses partido en ramas avanza por ellas, y quitar
// una entrada de un uses copia lo de detras una vez por entrada: segunda pasada de revisores de la 1.38).
function DirectivasPascal(const ATexto: string; AMarca: Char = '$';
  AConListas: Boolean = False): TArray<TDirectivaPascal>;

// LA gramatica de los condicionales de Pascal, la unica: la clase de la
// directiva de nombre ANombre (el de DirectivasPascal, en mayusculas). No hay
// juez a quien preguntarselo -ni dcc ni el motor dicen que nombres abren un
// condicional-: es gramatica propia, UNA. Estaba dos veces, en las constantes
// de los lectores de un uses partido (Lsp.ProjectUnits) y en linea en el
// evaluador de ramas (Lsp.Preproceso): forma 4 de la 1.26.
function CondicionalDe(const ANombre: string): TCondicional;

// ...y la de las directivas de FICHERO, la gemela: que nombra la de nombre
// ANombre (el de DirectivasPascal, en mayusculas). Gramatica propia, UNA: la
// tenian a mano la mudanza y la puerta del build (Lsp.ProjectUnits), el
// evaluador de ramas (Lsp.Preproceso) y las vistas de un form (Lsp.DesignerForma):
// C12 del revisor del paisaje del cierre de la 1.26.
function DirectivaDeFicheroDe(const ANombre: string): TDirectivaDeFichero;

// Si los bytes de un fuente PUEDEN llevar una directiva de include: el dolar y, pegado a el, su nombre (I a
// secas, o INCLUDE; en mayusculas o no), que toda directiva de include lleva escrito tal cual en ANSI y en
// UTF-8. Con un byte a cero (UTF-16, UTF-32) no se sabe, y es que si. NO lee directivas ni decide nada: solo
// descarta, sin decodificar ni analizar, el fuente que no puede llevar ninguna (el nombre de una directiva es
// lo que DirectivasPascal lee tras el dolar: letras, cifras y _); lo que no descarta lo lee EL lector. Para
// quien mira muchos fuentes por si alguno incluye algo (Lsp.BuildRunner.IncludeDeFuera).
function PuedeLlevarUnInclude(const ABytes: TArray<Byte>): Boolean;

// Si en ATexto[I] empieza una directiva, llave-dolar o parentesis-asterisco-
// dolar: LA forma de abrir una, la de ClasesPascal y DirectivasPascal. Un
// comentario que empieza asi no es un comentario de nadie (Lsp.ProjectUnits lo
// miraba a mano, C12). AMarca: la de DirectivasPascal ('%' para {%CLASSGROUP};
// el lector de directivas la miraba a mano, revisor del paisaje del cierre).
function AbreDirectiva(const ATexto: string; I: Integer; AMarca: Char = '$'): Boolean;

// Los primeros AMaximo trozos de AArgumento, el argumento de una directiva de
// fichero: {$R a.res a.rc} da dos, y {$R *.iPad.fmx IOS} el comodin y la
// plataforma. EL troceador de la mudanza y la puerta del build
// (DirectivasDeFichero) y de la vista FMX del renderizador; un argumento
// vacio no da ninguno (un Split()[0] leia ahi fuera del array, 18-oct-2026).
function TrozosDeDirectiva(const AArgumento: string; AMaximo: Integer): TArray<TTrozoDeDirectiva>;

// El grupo de clases que el IDE escribe en la unidad de un modulo de datos,
// {%CLASSGROUP 'FMX.Controls.TControl'}: de que marco es su designer (un .dfm
// de un proyecto FMX es de FMX: Property Editors\FMX.ActnRes del propio IDE,
// medido el 18-oct-2026). '' si no lo lleva. EL lector, y su compositor el que
// escribe Lsp.Scaffold.
function GrupoDeClasesDe(const ATexto: string): string;
function PseudoDirectivaGrupoDeClases(const AGrupo: string): string;

// Las lineas (1-based) de ATexto donde empieza un comentario de LLAVE que
// lleva otra llave abierta dentro. Pascal no anida llaves: el primer cierre
// acaba el comentario y lo que sigue es codigo, o una directiva de verdad
// si citaba una de llave-dolar (la trampa en la que se cayo cuatro veces
// entre el 25 y el 27-sep-2026). Solo lo mira; quien lo usa decide. AFines:
// la linea de cada uno donde lo cierra la primera llave de cierre (la que
// toma dcc), para saber si TOCA unas lineas dadas: un comentario abierto en
// otra linea no se ve mirando solo el texto nuevo (medido el 9-oct-2026).
function LlavesAnidadas(const ATexto: string; out AFines: TArray<Integer>): TArray<Integer>;

// UN IDENTIFICADOR Pascal, como lo lee dcc: una letra ASCII, '_' o CUALQUIER
// caracter no ASCII del plano basico, y detras tambien los digitos. Medido el
// 4-oct-2026 compilando una funcion con cada clase de caracter: AñadirLinea,
// lblDirección, Col·lecció (el punto volado catalan), una marca combinante,
// un numeral romano, Precio€, Marca©, un espacio duro y hasta un BOM dentro
// del nombre compilan, tambien al principio; una letra fuera del plano basico
// (un par sustituto) no (E2038). La primera version de esta regla fue \p{L}
// y no se habia medido: el punto volado partia el nombre en dos. El TRegEx
// del RTL compila sin PCRE_UCP y su \w, su \b y [A-Za-z] solo ven ASCII
// (medido: '\w' no casa con 'ñ', '\bÚltimo\b' no casa en ' Último '). Nadie
// escribe su propio patron ni su propio bucle de identificador: se compone
// con estos (censo del 4-oct: una sesentena de regex con \w ASCII y tres
// clasificadores de caracter, cada uno con su regla, en catorce unidades).
const
  // un caracter de dentro: el \w de un identificador (los sustitutos fuera)
  PATRON_CAR_IDENT = '[A-Za-z0-9_\x{80}-\x{D7FF}\x{E000}-\x{FFFF}]';
  PATRON_LETRA_IDENT = '[A-Za-z_\x{80}-\x{D7FF}\x{E000}-\x{FFFF}]'; // el primero: sin digitos
  PATRON_IDENT = PATRON_LETRA_IDENT + PATRON_CAR_IDENT + '*';
  // varios unidos por puntos: Vcl.Forms, Font.Name, TForm1.Button1Click
  PATRON_IDENT_PUNTOS = PATRON_IDENT + '(?:\.' + PATRON_IDENT + ')*';
  // un nivel del nombre cualificado de una CABECERA: su nombre y, si es
  // generico, sus parametros (en el implementation son nombres: TFoo<K, V>).
  // UNO para las dos lecturas de una cabecera, ColumnaDelNombreDeRutina y
  // Lsp.PascalDecl.ClaseDeImplementacion: la primera no cruzaba '<T>.' y en
  // TGen<T>.Bar tomaba TGen por el nombre (revisor de version de la 1.18.1)
  PATRON_PARAMS_GENERICOS = '\s*<[^<>()]*>'; // ...y el que los QUITA lee este mismo
  PATRON_NIVEL_DE_CABECERA = PATRON_IDENT + '(?:' + PATRON_PARAMS_GENERICOS + ')?';
  // el \b de delante y el de detras de un identificador
  PATRON_NO_IDENT_ANTES = '(?<!' + PATRON_CAR_IDENT + ')';
  PATRON_NO_IDENT_DESPUES = '(?!' + PATRON_CAR_IDENT + ')';
  // el nombre de un TIPO por la convencion de Delphi: T y una mayuscula (con
  // T[A-Za-z_] entraban True o TextHeight)
  PATRON_NOMBRE_TIPO = 'T\p{Lu}';
  // LAS palabras que abren la cabecera de una rutina: las de una clase o
  // global, y operator (el de un record). Y las directivas que pueden ir
  // detras de su firma (virtual; overload; message WM_X;...; no las del
  // compilador, {$...}, que son DirectivasPascal). Las palabras estaban
  // escritas a mano en once sitios, unos con operator y otros sin el, y las
  // directivas dos veces con listas distintas: la de insert=metodo no conocia
  // noreturn ni unsafe (censo del 4-oct-2026). Su patron: PatronPalabraDeRutina
  PALABRAS_DE_RUTINA: array [0 .. 4] of string = ('procedure', 'function',
    'constructor', 'destructor', 'operator');
  DIRECTIVAS_DE_RUTINA: array [0 .. 30] of string = ('virtual', 'override',
    'overload', 'reintroduce', 'abstract', 'dynamic', 'static', 'inline',
    'final', 'message', 'stdcall', 'cdecl', 'safecall', 'register', 'pascal',
    'winapi', 'deprecated', 'platform', 'experimental', 'library', 'dispid',
    'varargs', 'export', 'far', 'near', 'assembler', 'unsafe', 'forward',
    'external', 'local', 'noreturn');

// PALABRAS_DE_RUTINA como patron, sin grupo: (?:procedure|function|...)
function PatronPalabraDeRutina: string;

// EL principio de una cabecera de rutina: un 'class' opcional y la palabra
// (AConProperty: o property), sin grupo y sin ancla. Estaba escrito en seis
// regex, y la del digest de delphi_symbols, con [ ]+, no veia class<TAB>
// procedure (A26 de la 1.23, medido)
function PatronInicioDeRutina(AConProperty: Boolean = False): string;

// La misma regla caracter a caracter, para los que recorren un texto: el
// primero (letra ASCII, '_' o no ASCII) y los demas (tambien un digito)
function EsLetraDeIdent(C: Char): Boolean;
function EsCaracterDeIdent(C: Char): Boolean;
// Donde empieza (1-based) el identificador que acaba en la posicion AHasta de
// ATexto: AHasta + 1 si ahi no hay ninguno
function InicioDelIdentificador(const ATexto: string; AHasta: Integer): Integer;
// S entero es UN identificador; con APuntos, uno o varios unidos por puntos
// (el nombre de una unit con su espacio de nombres)
function EsIdentificador(const S: string; APuntos: Boolean = False): Boolean;
// La cadena de ALinea (UNA linea) que contiene la columna ACol (1-based) como
// la lee el compilador: sin sus comillas y con las dobles deshechas ('' -> ');
// '' si ACol no cae en una cadena que empiece y acabe en esa linea. EL lexico
// (ClasesPascal / QuoteLen): una de varias lineas da '', que es prosa. La linea
// de un fichero va con su CONTEXTO: la de VistaPascal(Texto, [cpCadena]) (una
// cadena no pasa de su linea, y en la vista solo quedan sus literales): lexada
// sola, una linea que empieza dentro de un comentario { abierto arriba con un
// apostrofo dentro abria una cadena falsa (D2 de los revisores de la 1.33)
function CadenaDeLaColumna(const ALinea: string; ACol: Integer): string;
// Un literal Pascal ENTERO ('abc''d', con sus comillas) como lo lee el
// compilador: abc'd. Y lo de dentro de uno, ya sin sus comillas, con las dobles
// deshechas. Estaba a mano en cuatro sitios (D11 de los revisores de la 1.33)
function ContenidoDeCadena(const ALiteral: string): string;
function DeshazComillasDobles(const AContenido: string): string;
// Si la cadena ACadena NOMBRA a ANombre como lo nombra el codigo que lo busca
// AL EJECUTAR - FindComponent('X'), MethodAddress, RTTI, FindClass('TX'),
// FindType('Unidad.TX'), una lista 'A;B' que alguien trocea, una expresion
// 'Owner.X()' -: solo nombres de codigo (con puntos), uno o varios separados
// por , ; o |, con () opcional detras de cada uno, y un tramo es ANombre. Lo
// demas (espacios entre palabras, %s, :, otra puntuacion) es PROSA: un mensaje,
// un log. Gramatica PROPIA y declarada: no hay juez (ni el compilador ni el IDE
// saben que cadena se busca por nombre). La de RENAME-051 (hasta la 1.41, la
// negativa RENAME-020, que contaba cualquier cadena que llevara la palabra: en un proyecto FMX real (
// 10-dic-2026, 103 ficheros, 24 mensajes 'Rutina: ...' impedian renombrar 19
// rutinas); el agente renombraba a mano, que es peor (delphi_report de 9-dic).
function CadenaQueNombra(const ACadena, ANombre: string): Boolean;
// Si ANombre[AIni..AIni+ALargo-1] es una PALABRA del nombre, como se escribe un
// identificador o el nombre de un fichero: delante el principio, algo que no es
// letra ni cifra ('_', '.', '-', un blanco), o la palabra empieza en mayuscula o
// no por letra; detras el final, algo que no es letra ni cifra, o una
// mayuscula (una marca que acentua cuenta como la letra que acentua). Ok no es
// de Lookup ni de OkayClick, Edit1 no es de Edit10Change, test no es de Latest
// ni spec de Inspector. LA regla del disenador (que eventos son de un
// componente) y de delphi_test (que nombre dice test: B4 de la 1.29, donde una
// regex sin bordes se comia Latest); estaba escrita en el primero.
function EsPalabraDelNombre(const ANombre: string; AIni, ALargo: Integer): Boolean;
// El patron de AIdent como PALABRA entera, escapado: ni delante ni detras
// puede seguir el identificador. Es el '\b' + Escape + '\b' de antes, que no
// casaba con un acento al principio o al final del nombre.
function PatronIdentEntero(const AIdent: string): string;
// ...y el de un nombre con puntos (Vcl.StdCtrls.TLabel): cada trozo como palabra entera
// (PatronIdentEntero) y espacios posibles alrededor de cada punto, como los lee dcc. Lo
// componian a mano el cambio de clase de un campo y el de una implementacion (L9 de la
// revision 3 de la 1.35)
function PatronDeNombreConPuntos(const ANombre: string): string;
// ...y la misma regla sin regex, sobre un trozo ya encontrado: ATexto[AIni..
// AIni+ALargo-1] (1-based) es un identificador ENTERO, ni delante ni detras sigue
// uno (EsCaracterDeIdent: un acento o una enye tambien). False si el trozo no cabe
// en ATexto. Estaba a mano en references, delphi_search y el lector del uses de un
// .dpr (P6 de los revisores de la 1.33).
function EsIdentificadorEnteroEn(const ATexto: string; AIni, ALargo: Integer): Boolean;
// La columna (0-based, la del LSP) del NOMBRE de la rutina en una linea de
// cabecera de la vista del CODIGO ('procedure TClase.Nombre(...)' -> la de
// Nombre; tambien 'property Nombre'), -1 si la linea no es una cabecera. La
// leia a mano delphi_definition (RoutineIdentCol); references es el segundo:
// el cursor sobre la cabecera de una rutina anidada (1.18.1)
function ColumnaDelNombreDeRutina(const ALinea: string): Integer;
// El ultimo trozo de un nombre con puntos (Vcl.Forms.TForm -> TForm): el
// lector de PATRON_IDENT_PUNTOS. Estaba dos veces con este cuerpo y en linea
// en otros siete sitios (revision de paisaje del 4-oct-2026)
function UltimoTrozo(const ANombre: string): string;
// ...y su complemento, lo de delante del ultimo punto (TClase.Metodo -> TClase,
// Vcl.Forms.TForm -> Vcl.Forms); '' sin punto. Estaba a mano como
// Copy(X, 1, X.LastIndexOf('.')) en el generador de la tabla (P8 de la 1.35)
function Cualificador(const ANombre: string): string;
// Una palabra reservada de Delphi (begin, unit, string...): no vale de
// identificador ni de nombre de unit. La lista estaba dos veces
function EsPalabraReservada(const S: string): Boolean;
// Un nombre NUEVO que da el agente (un form, un componente): UN identificador
// que no es palabra reservada, la regla entera. Con la mitad, formname=Begin
// escribia una unit que no compila (A23 de la 1.23). Un nombre de unit, con
// sus puntos y las de la RTL, es Lsp.Scaffold.BadUnitName
function EsNombreNuevo(const S: string): Boolean;
// Los dos son el MISMO identificador. Pascal no distingue mayusculas, y dcc
// tampoco en las letras acentuadas (medido el 4-oct-2026: 'uses UaRBOL' con
// su a acentuada compila contra 'unit UArbol' con su A acentuada, y TAMANO
// en mayusculas llama a Tamano); SameText, CompareText y LowerCase solo
// pliegan A-Z. Para nombres de unit, de clase, de metodo: esta.
function MismoIdentificador(const A, B: string): Boolean;
// uno de ALista que sea ANombre, por MismoIdentificador (eran dos bucles a mano)
function IdentificadorEnLista(const ANombre: string; const ALista: array of string): Boolean;
// ...y donde: el indice del primero, -1 si ninguno (el orden de los hermanos de
// un form lo comparaba con SameText: B-C4 de la 1.29)
function IndiceDeIdentificador(const ANombre: string; const ALista: array of string): Integer;
// LA clase de la raiz de un designer, como la escribe el IDE: T + su Name (el
// Object Inspector la compone asi aun cuando la vieja no lo era, medido el
// 14-dic-2026). Once sitios la componian a mano (P8 del cierre de la 1.34)
function ClaseDeRaiz(const AName: string): string;
// ...y su inversa: el Name de una clase de raiz que se pide ('' si no empieza
// por T, la del IDE: RENAME-025)
function NameDeClaseDeRaiz(const AClase: string): string;
// (si una unidad ya esta en un uses lo dice EL juez de dcc, con los ambitos
// del proyecto: Lsp.ProjectUnits.TResolutorDeUnidades, V79 de la 1.23.1)
// La CLAVE de un identificador para un diccionario o un conjunto: dos tienen
// la misma clave si son el mismo (MismoIdentificador es su lector)
function ClaveDeIdentificador(const S: string): string;
// EL pliegue de mayusculas de todo lo que no es una RUTA (una ruta es
// Lsp.Rutas.ClaveDeRuta): las palabras del contrato que manda el agente
// (command, kind, mode...), lo que se compara con un literal ASCII (un
// esquema, una cabecera, una extension), lo que se busca sin mayusculas y las
// claves de un nombre. Las minusculas INVARIANTES: .ToLower lleva el casing
// del idioma del usuario, y con el turco 'I' es la i sin punto - INIT no era
// init y una busqueda de items no encontraba Items -, y LowerCase solo pliega
// A-Z (GESTORIA con su I acentuada no era gestoria). Medido el 28-oct-2026
// con LCMapStringEx (V108 de la 1.23.1).
function SinMayusculas(const S: string): string;
// Los trozos de AL recortados (Trim), sin los que quedan vacios: lo que de una
// lista escrita a mano - un Split, unas lineas, unas mascaras que dio el agente -
// entra en una lista de verdad. Estaba escrito a mano ocho veces (C8 del cierre
// de la 1.28, del revisor del paisaje de la 1.27).
function Recortados(const AL: array of string): TArray<string>;
// ANombre es un fichero de ACarpeta (ruta completa) con ESE nombre, y nada mas,
// como lo resuelve Windows (GetFullPathName, por ExpandFileName): ni separador,
// ni unidad, ni stream, ni '..', ni lo que Windows recorta. EL juez de "es un
// nombre suelto": eran dos, y uno por el texto (V178). Aqui y no en Lsp.Rutas
// porque el ayudante de render lo usa, sin arrastrar los mensajes.
function EsNombreSueltoEn(const ACarpeta, ANombre: string): Boolean;
// La distancia de edicion (Levenshtein) entre dos textos, tal cual: quien la
// quiera sin mayusculas los pliega antes. Vivia dentro de delphi_help (el
// nombre de una tool casi bien escrito); delphi_designer set es su segundo
// usuario (la propiedad casi bien escrita, 1.17.0)
function EditDistance(const A, B: string): Integer;
// El candidato MAS parecido a A, sin mayusculas: el UNICO a la menor
// distancia, si esa distancia no pasa de ATope; '' si no lo hay (empate,
// demasiado lejos, o A ya esta entre ellos). En un empate, el unico con las
// mismas letras en otro orden: RadiusX, XRadius y no YRadius (LC5 de la 1.38)
function ElMasParecido(const A: string; const ACandidatos: array of string;
  ATope: Integer): string;
// El candidato casi bien escrito de un NOMBRE (una propiedad, una constante, un
// StyleLookup): ElMasParecido con el tope de la casa, un tercio de su largo y al
// menos 2. Estaba a mano en el set del disenador y en su juez de valores, y el
// lint de StyleLookup era el tercero (Hermes, dirigido de la 1.29)
function NombreParecido(const A: string; const ACandidatos: array of string): string;
// La linea (1-based) de la posicion APos (1-based) de ATexto: un salto es
// CRLF, LF o un CR suelto, como en el troceador (Lsp.Lineas.SplitToLines).
// Estaba a mano en LlavesAnidadas; el analizador de impacto de
// delphi_designer (los usos de un componente en su unidad) es el segundo
{ Si el caracter K de ATexto acaba una linea: LF, o un CR que no va delante de un
  LF. La condicion estaba dos veces (P19 del revisor). }
function EsFinDeLinea(const ATexto: string; K: Integer): Boolean;
function LineaDePosicion(const ATexto: string; APos: Integer): Integer;
{ ...y para MUCHAS posiciones del mismo texto: sus inicios de linea (la posicion 1-based
  del primer caracter de cada una, con los saltos de EsFinDeLinea), una vez, y LineaEnTabla
  da lo mismo que LineaDePosicion buscando en ellos. LineaDePosicion cuenta desde el
  principio en cada llamada: en un bucle por los cuerpos de una unidad, cuadratico (Z2#4
  de la 1.35, medido: +1,58 s por rutina insertada en una unidad de 30.000 lineas). }
function IniciosDeLinea(const ATexto: string): TArray<Integer>;
function LineaEnTabla(const AInicios: TArray<Integer>; APos: Integer): Integer;

{ LA cabecera de un fuente (unit, program, library o package), leida en
  ACodigo - la vista del codigo, CodigoPascal: mismo largo y mismos saltos
  que el texto, sin comentarios ni cadenas -: la palabra en minusculas, el
  nombre como lo lee dcc (con puntos y sin los blancos de alrededor de ellos:
  'unit A . B;' compila y es A.B, medido el 10-oct-2026), donde empieza y
  cuanto mide lo ESCRITO, donde empieza la palabra (Ini) y donde acaba
  la cabecera, detras de su ';' (Fin). Si lo escrito no es un nombre ('unit
  U-Mal;'), el nombre es lo escrito hasta el primer blanco, para que quien
  lo use diga por que no vale. False si no hay o no se cierra. Eran
  cinco lectores (inventario del 10-oct-2026): solo uno veia package, solo
  uno daba posicion y otro la queria en una sola linea. }
type
  TCabeceraFuente = record
    Palabra, Nombre: string;
    Ini, NombreIni, NombreLen, Fin: Integer;
  end;
function CabeceraDeFuente(const ACodigo: string; out ACab: TCabeceraFuente): Boolean;
{ ...y su escritor: ATexto con ANuevo en lugar del nombre de su cabecera, en
  su sitio (lo que lee CabeceraDeFuente, fuera de comentarios), el resto tal
  cual. False sin cabecera con nombre. El "Save Project As" del IDE deja el
  .dpr con program Nuevo (medido el 7-nov-2026; delphi_config save-as). }
function TextoConNombreDeCabecera(const ATexto, ANuevo: string; out AResultado: string): Boolean;
{ El fuente ATexto es un PAQUETE: su cabecera dice package. Lo decide la
  cabecera, no la extension: dcc compila un .dpr que empieza por package en un
  .bpl y un .dpk que empieza por program en un .exe (medido el 24-oct-2026).
  Tres sitios lo preguntaban por la extension .dpk (A30 de la 1.23). }
function EsFuenteDePaquete(const ATexto: string): Boolean;
{ ...y un PROGRAMA: su cabecera dice program (lo que se lanza; un test lo es).
  delphi_test lo decidia por la extension .dpr, y un .dpr que empieza por
  package se compilaba en un .bpl y se lanzaba: error 193 (F1-3 de la 1.29) }
function EsFuenteDePrograma(const ATexto: string): Boolean;

{ LOS 'end.' de un fuente, leidos en ACodigo (la vista del codigo, como la
  cabecera), en orden: donde empieza su 'end' (Ini) y donde acaba, detras de
  su punto (Fin). El primero es el final: el compilador no lee mas alla.
  Como los lee dcc: la palabra, blancos (tambien saltos) y el punto -
  'program P; begin end.' y un 'end' con su '.' en la linea de abajo
  compilan (medido con delphi_build el 10-oct-2026) -, y no un '&end'. Eran
  siete lectores con dos ortografias; la de "solo en su linea" hacia que la
  auditoria de estructura gritase BROKEN STRUCTURE sobre un fuente que
  compila (inventario y sonda del 10-oct-2026). }
type
  TEndPunto = record
    Ini, Fin: Integer;
  end;
function EndsConPunto(const ACodigo: string): TArray<TEndPunto>;
{ ATexto (un fuente o un bloque, tal cual) tiene un end. en su CODIGO
  (CodigoPascal: no en un comentario ni en una cadena), por EL lector. Estaba a
  mano cuatro veces en Lsp.Patch (P7 del revisor del paisaje de la 1.35). }
function TieneEndFinal(const ATexto: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Character,
  System.Generics.Collections,
  System.RegularExpressions;

function PatronPalabraDeRutina: string;
begin
  Result := '(?:' + string.Join('|', PALABRAS_DE_RUTINA) + ')';
end;

function PatronInicioDeRutina(AConProperty: Boolean): string;
begin
  Result := '(?:class\s+)?(?:' + string.Join('|', PALABRAS_DE_RUTINA);
  if AConProperty then
    Result := Result + '|property';
  Result := Result + ')';
end;

function EsLetraDeIdent(C: Char): Boolean;
begin
  Result := CharInSet(C, ['A'..'Z', 'a'..'z', '_']) or ((Ord(C) >= $80) and not C.IsSurrogate);
end;

function InicioDelIdentificador(const ATexto: string; AHasta: Integer): Integer;
begin
  Result := AHasta + 1;
  while (Result > 1) and EsCaracterDeIdent(ATexto[Result - 1]) do
    Dec(Result);
end;

function EsCaracterDeIdent(C: Char): Boolean;
begin
  Result := EsLetraDeIdent(C) or CharInSet(C, ['0'..'9']);
end;

function EsPalabraDelNombre(const ANombre: string; AIni, ALargo: Integer): Boolean;

  function DeLaPalabra(C: Char): Boolean;
  begin
    Result := C.IsLetterOrDigit or
      (C.GetUnicodeCategory in [TUnicodeCategory.ucNonSpacingMark, TUnicodeCategory.ucCombiningMark]);
  end;

var
  Detras: Integer;
begin
  Detras := AIni + ALargo;
  Result := (AIni >= 1) and (ALargo > 0) and (Detras - 1 <= Length(ANombre)) and
    ((AIni = 1) or not DeLaPalabra(ANombre[AIni - 1]) or ANombre[AIni].IsUpper or
     not ANombre[AIni].IsLetter) and
    ((Detras > Length(ANombre)) or not DeLaPalabra(ANombre[Detras]) or ANombre[Detras].IsUpper);
end;

function CadenaDeLaColumna(const ALinea: string; ACol: Integer): string;
var
  Clases: TArray<TClasePascal>;
  Ini, Fin: Integer;
begin
  Result := '';
  if (ACol < 1) or (ACol > Length(ALinea)) then
    Exit;
  Clases := ClasesPascal(ALinea);
  if Clases[ACol] <> cpCadena then
    Exit; // la abrio otra linea (una de varias lineas): prosa
  Ini := ACol;
  while (Ini > 1) and (Clases[Ini - 1] = cpCadena) do
    Dec(Ini);
  Fin := ACol;
  while (Fin < Length(ALinea)) and (Clases[Fin + 1] = cpCadena) do
    Inc(Fin);
  // 'abc' entera: sin la de abrir y la de cerrar (si no cierra, hasta el final)
  if (ALinea[Ini] <> '''') or (Copy(ALinea, Ini, 3) = '''''''') then
    Exit; // no empieza por una comilla, o es una de varias lineas
  if (Fin > Ini) and (ALinea[Fin] = '''') then
    Result := ContenidoDeCadena(Copy(ALinea, Ini, Fin - Ini + 1))
  else
    Result := DeshazComillasDobles(Copy(ALinea, Ini + 1, Fin - Ini));
end;

function ContenidoDeCadena(const ALiteral: string): string;
begin
  Result := ALiteral;
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
    Result := Copy(Result, 2, Length(Result) - 2);
  Result := DeshazComillasDobles(Result);
end;

function DeshazComillasDobles(const AContenido: string): string;
begin
  Result := StringReplace(AContenido, '''''', '''', [rfReplaceAll]);
end;

function CadenaQueNombra(const ACadena, ANombre: string): Boolean;
begin
  Result := False;
  var Trozos := ACadena.Split([',', ';', '|']);
  for var K := 0 to High(Trozos) do
  begin
    var T := Trozos[K].Trim;
    // un separador al final ('A;B;') no deja un trozo que sea prosa
    if (T = '') and (K = High(Trozos)) and (K > 0) then
      Continue;
    if T.EndsWith('()') then
      T := T.Substring(0, T.Length - 2).TrimRight;
    if not EsIdentificador(T, True) then
      Exit(False); // un trozo que no es un nombre: la cadena es prosa
    for var Tramo in T.Split(['.']) do
      if MismoIdentificador(Tramo, ANombre) then
        Result := True;
  end;
end;

function EsIdentificador(const S: string; APuntos: Boolean): Boolean;
var
  AlPrincipio: Boolean;
begin
  // PATRON_IDENT / PATRON_IDENT_PUNTOS caracter a caracter (EsLetraDeIdent y
  // EsCaracterDeIdent son la misma regla, ElCaracterYElPatronDicenLoMismo lo
  // vigila): la forma de clase de TRegEx compilaba el patron en CADA llamada, y
  // la llaman el lint y medio centenar de sitios (Z3b#4 de la revision de la 1.35)
  AlPrincipio := True; // del nombre o de un trozo tras un punto
  for var C in S do
    if AlPrincipio then
    begin
      if not EsLetraDeIdent(C) then
        Exit(False);
      AlPrincipio := False;
    end
    else if C = '.' then
    begin
      if not APuntos then
        Exit(False);
      AlPrincipio := True;
    end
    else if not EsCaracterDeIdent(C) then
      Exit(False);
  Result := not AlPrincipio; // vacio o acabado en un punto: no lo es
end;

function PatronIdentEntero(const AIdent: string): string;
begin
  Result := PATRON_NO_IDENT_ANTES + TRegEx.Escape(AIdent) + PATRON_NO_IDENT_DESPUES;
end;

function PatronDeNombreConPuntos(const ANombre: string): string;
begin
  Result := '';
  for var Trozo in ANombre.Split(['.']) do
    Result := Result + (if Result <> '' then '\s*\.\s*' else '') + PatronIdentEntero(Trozo);
end;

function EsIdentificadorEnteroEn(const ATexto: string; AIni, ALargo: Integer): Boolean;
begin
  Result := (AIni >= 1) and (ALargo >= 0) and (AIni + ALargo - 1 <= Length(ATexto)) and
    ((AIni = 1) or not EsCaracterDeIdent(ATexto[AIni - 1])) and
    ((AIni + ALargo > Length(ATexto)) or not EsCaracterDeIdent(ATexto[AIni + ALargo]));
end;

function ColumnaDelNombreDeRutina(const ALinea: string): Integer;
var
  M: TMatch;
begin
  // los niveles con sus genericos (TGen<T>.Bar) y el nombre con su '&' de
  // palabra reservada (TFoo.&Begin): la columna es la del nombre. Con su
  // 'class' delante (class procedure, class operator, class property): sin
  // el, las cabeceras de un metodo de clase no eran cabeceras y references
  // las contaba como llamadas (M2 del revisor de cierre de la 1.18.2, medido)
  M := TRegEx.Match(ALinea, '^\s*' + PatronInicioDeRutina(True) + '\s+(?:' +
    PATRON_NIVEL_DE_CABECERA + '\s*\.\s*)*&?(' + PATRON_IDENT + ')', [roIgnoreCase]);
  if M.Success then
    Result := M.Groups[1].Index - 1 // TMatch es 1-based; las columnas del LSP, 0-based
  else
    Result := -1;
end;

function UltimoTrozo(const ANombre: string): string;
begin
  Result := ANombre;
  if Result.LastIndexOf('.') >= 0 then
    Result := Result.Substring(Result.LastIndexOf('.') + 1);
end;

function Cualificador(const ANombre: string): string;
begin
  Result := Copy(ANombre, 1, ANombre.LastIndexOf('.'));
end;

function ClaveDeIdentificador(const S: string): string;
begin
  // en minusculas e invariante (sin el idioma del usuario: con el turco, la I
  // no plegaba a i): en ASCII da lo mismo que LowerCase, y las claves que ya
  // estaban escritas en minusculas (las tablas del disenador) no cambian
  Result := SinMayusculas(S);
end;

function SinMayusculas(const S: string): string;
begin
  // LCMapString con LOCALE_INVARIANT y sin casing de ningun idioma
  Result := S.ToLowerInvariant;
end;

function Recortados(const AL: array of string): TArray<string>;
begin
  Result := [];
  for var S in AL do
    if S.Trim <> '' then
      Result := Result + [S.Trim];
end;

function EsNombreSueltoEn(const ACarpeta, ANombre: string): Boolean;
var
  Carpeta, Full: string;
begin
  Carpeta := IncludeTrailingPathDelimiter(ACarpeta);
  Full := ExpandFileName(Carpeta + ANombre);
  Result := (ANombre <> '') and SameFileName(ExtractFilePath(Full), Carpeta) and
    (ExtractFileName(Full) = ANombre);
end;

function EditDistance(const A, B: string): Integer;
var
  I, J, Cost, Prev, Cur: Integer;
  Row: TArray<Integer>;
begin
  if A = B then
    Exit(0);
  if (A = '') or (B = '') then
    Exit(Max(Length(A), Length(B)));
  SetLength(Row, Length(B) + 1);
  for J := 0 to Length(B) do
    Row[J] := J;
  for I := 1 to Length(A) do
  begin
    Prev := Row[0];
    Row[0] := I;
    for J := 1 to Length(B) do
    begin
      Cost := IfThen(A[I] = B[J], 0, 1);
      Cur := Row[J];
      Row[J] := Min(Min(Row[J] + 1, Row[J - 1] + 1), Prev + Cost);
      Prev := Cur;
    end;
  end;
  Result := Row[Length(B)];
end;

function ElMasParecido(const A: string; const ACandidatos: array of string;
  ATope: Integer): string;
var
  Mejor, D: Integer;
  Empatados: TArray<string>;

  // las letras de un nombre, ordenadas: RadiusX y XRadius son las mismas en otro sitio
  function Letras(const ANombre: string): string;
  begin
    var L := ClaveDeIdentificador(ANombre).ToCharArray;
    TArray.Sort<Char>(L);
    Result := string.Create(L);
  end;

begin
  Result := '';
  Mejor := MaxInt;
  Empatados := [];
  for var C in ACandidatos do
  begin
    D := EditDistance(ClaveDeIdentificador(A), ClaveDeIdentificador(C));
    if D < Mejor then
    begin
      Mejor := D;
      Result := C;
      Empatados := [C];
    end
    else if (D = Mejor) and not IdentificadorEnLista(C, Empatados) then
      Empatados := Empatados + [C];
  end;
  // empatados, el UNICO con las mismas letras (RadiusX: XRadius y no YRadius); si no, ninguno
  if (Length(Empatados) > 1) and (Mejor <= ATope) then
  begin
    Result := '';
    var Suyas := Letras(A);
    for var C in Empatados do
      if Letras(C) = Suyas then
        if Result = '' then
          Result := C
        else
          Exit('');
  end;
  if (Mejor = 0) or (Mejor > ATope) then
    Result := '';
end;

function NombreParecido(const A: string; const ACandidatos: array of string): string;
begin
  Result := ElMasParecido(A, ACandidatos, Max(2, Length(A) div 3));
end;

function MismoIdentificador(const A, B: string): Boolean;
begin
  Result := (Length(A) = Length(B)) and (ClaveDeIdentificador(A) = ClaveDeIdentificador(B));
end;

function IdentificadorEnLista(const ANombre: string; const ALista: array of string): Boolean;
begin
  Result := IndiceDeIdentificador(ANombre, ALista) >= 0;
end;

function ClaseDeRaiz(const AName: string): string;
begin
  Result := 'T' + AName;
end;

function NameDeClaseDeRaiz(const AClase: string): string;
begin
  if (Length(AClase) > 1) and (AClase[1] = 'T') then
    Result := Copy(AClase, 2, MaxInt)
  else
    Result := '';
end;

function IndiceDeIdentificador(const ANombre: string; const ALista: array of string): Integer;
begin
  for var I := 0 to High(ALista) do
    if MismoIdentificador(ALista[I], ANombre) then
      Exit(I);
  Result := -1;
end;


function EsPalabraReservada(const S: string): Boolean;
const
  { LISTA QUE IMITA A UN JUEZ, declarada (WHEN SEEN de F1 de la 1.29): las
    palabras que dcc no admite como identificador. Su juez es el compilador, y
    solo contesta compilando; preguntarle por cada nombre que se propone (un
    rename, una unit, un proyecto) cuesta un build. Medida el 8-nov-2026 con
    dcc32 de la 37.0, una por una ('var <palabra>: Integer;'): las 64 las niega
    con E2029; 'out' estaba y compila (es una directiva, como operator u
    override), y se fue - references saltaba los usos de una variable Out. Una
    palabra que una version nueva reserve se anade cuando se mida. }
  RESERVADAS: array [0 .. 63] of string = ('and', 'array', 'as', 'asm', 'begin',
    'case', 'class', 'const', 'constructor', 'destructor', 'dispinterface',
    'div', 'do', 'downto', 'else', 'end', 'except', 'exports', 'file',
    'finalization', 'finally', 'for', 'function', 'goto', 'if',
    'implementation', 'in', 'inherited', 'initialization', 'inline',
    'interface', 'is', 'label', 'library', 'mod', 'nil', 'not', 'object',
    'of', 'or', 'packed', 'procedure', 'program', 'property',
    'raise', 'record', 'repeat', 'resourcestring', 'set', 'shl', 'shr',
    'string', 'then', 'threadvar', 'to', 'try', 'type', 'unit', 'until',
    'uses', 'var', 'while', 'with', 'xor');
begin
  Result := False;
  for var W in RESERVADAS do
    if SameText(S, W) then
      Exit(True);
end;

function EsNombreNuevo(const S: string): Boolean;
begin
  Result := EsIdentificador(S) and not EsPalabraReservada(S);
end;

function CommentLen(const S: string; I: Integer): Integer;
var
  J: Integer;
begin
  Result := 0;
  if I > Length(S) then
    Exit;
  if (S[I] = '/') and (I < Length(S)) and (S[I + 1] = '/') then
  begin
    J := I;
    while (J <= Length(S)) and (S[J] <> #10) and (S[J] <> #13) do
      Inc(J);
    Exit(J - I);
  end;
  if (S[I] = '(') and (I < Length(S)) and (S[I + 1] = '*') then
  begin
    J := Pos('*)', S, I + 2);
    if J = 0 then
      Exit(Length(S) - I + 1);
    Exit(J + 2 - I);
  end;
  if S[I] = '{' then
  begin
    J := Pos('}', S, I + 1);
    if J = 0 then
      Exit(Length(S) - I + 1);
    Exit(J + 1 - I);
  end;
end;

function QuoteLen(const S: string; I: Integer): Integer;
var
  J, K, N: Integer;
  Cierre: string;
begin
  Result := 0;
  if (I > Length(S)) or (S[I] <> '''') then
    Exit;
  // tres o mas comillas, en numero impar, y el salto JUSTO detras: la cadena
  // de varias lineas, hasta la linea que empieza por las mismas. Con un
  // blanco detras es una de una linea, la de '' y lo que siga: dcc dice
  // E2052 (revision de la 1.10.0: el lexico la abria y escondia a quien lo
  // mira las lineas que el compilador lee como codigo)
  N := 0;
  while (I + N <= Length(S)) and (S[I + N] = '''') do
    Inc(N);
  if (N >= 3) and Odd(N) then
  begin
    J := I + N;
    if (J > Length(S)) or CharInSet(S[J], [#10, #13]) then
    begin
      Cierre := StringOfChar('''', N);
      while J <= Length(S) do
      begin
        while (J <= Length(S)) and CharInSet(S[J], [#10, #13]) do
          Inc(J);
        K := J;
        while (K <= Length(S)) and CharInSet(S[K], [' ', #9]) do
          Inc(K);
        if Copy(S, K, N) = Cierre then
          Exit(K + N - I);
        while (J <= Length(S)) and not CharInSet(S[J], [#10, #13]) do
          Inc(J);
      end;
      Exit(Length(S) - I + 1);
    end;
  end;
  J := I + 1;
  while J <= Length(S) do
  begin
    if S[J] = '''' then
    begin
      if (J < Length(S)) and (S[J + 1] = '''') then
        Inc(J, 2)
      else
        Exit(J + 1 - I);
    end
    else if CharInSet(S[J], [#10, #13]) then
      Exit(J - I) // una cadena no pasa de su linea
    else
      Inc(J);
  end;
  Result := Length(S) - I + 1;
end;

function ClasesPascal(const ATexto: string): TArray<TClasePascal>;
var
  I, N: Integer;
  Clase: TClasePascal;
begin
  SetLength(Result, Length(ATexto) + 1);
  Result[0] := cpCodigo;
  I := 1;
  while I <= Length(ATexto) do
  begin
    N := QuoteLen(ATexto, I);
    if N > 0 then
      Clase := cpCadena
    else
    begin
      N := CommentLen(ATexto, I);
      if N = 0 then
      begin
        Result[I] := cpCodigo;
        Inc(I);
        Continue;
      end;
      if ATexto[I] = '/' then
        Clase := cpLinea
      else if AbreDirectiva(ATexto, I) then
        Clase := cpDirectiva
      else
        Clase := cpComentario;
    end;
    for var K := I to I + N - 1 do
      Result[K] := Clase;
    Inc(I, N);
  end;
end;

function VistaPascal(const ATexto: string; AConserva: TClasesPascal): string;
var
  Clases: TArray<TClasePascal>;
begin
  Clases := ClasesPascal(ATexto);
  Result := ATexto;
  for var I := 1 to Length(Result) do
    if not (Clases[I] in AConserva) and not CharInSet(Result[I], [#10, #13]) then
      Result[I] := ' ';
end;

function BlankComments(const S: string): string;
begin
  Result := VistaPascal(S, [cpCodigo, cpCadena]);
end;

function CodigoPascal(const S: string): string;
begin
  Result := VistaPascal(S, [cpCodigo]);
end;

{ El '<' de AVista (codigo, sin cadenas ni comentarios) en AEn puede abrir los parametros de un
  generico: hasta su '>' solo hay lo que cabe en ellos - nombres con sus puntos, comas, otros <...>,
  y las restricciones de una declaracion (T: class, constructor; U: record) -. Un numero, un
  parentesis, un operador o una palabra como then o and dicen que es una comparacion }
function AbreGenerico(const AVista: string; AEn: Integer): Boolean;
begin
  var Dentro := 0;
  var I := AEn;
  while I <= Length(AVista) do
  begin
    var C := AVista[I];
    if (C = '&') or EsLetraDeIdent(C) then
    begin
      var Desde := I;
      Inc(I);
      while (I <= Length(AVista)) and EsCaracterDeIdent(AVista[I]) do
        Inc(I);
      var Palabra := Copy(AVista, Desde, I - Desde);
      if EsPalabraReservada(Palabra) and
         not MatchText(Palabra, ['class', 'record', 'constructor', 'string', 'interface']) then
        Exit(False);
      Continue;
    end;
    case C of
      '<': Inc(Dentro);
      '>': // (tambien el de TFoo<T>=class, sin blanco)
        begin
          Dec(Dentro);
          if Dentro = 0 then
            Exit(True);
        end;
      '.', ',', ';', ' ', #9, #10, #13: ;
      ':':
        if (I < Length(AVista)) and (AVista[I + 1] = '=') then
          Exit(False);
    else
      Exit(False);
    end;
    Inc(I);
  end;
  Result := False;
end;

function ComparacionesAlReves(const S: string): string;
var
  // donde esta I: en una seccion const (o en un const de dentro de un begin, hasta su ';'), en la
  // cabecera de una rutina (hasta su ';' de fuera de los parentesis), y cuantos begin hay abiertos
  EnConst, EnCabecera: Boolean;
  Bloques, Parentesis: Integer;

  procedure Palabra(const P: string);
  begin
    if MatchText(P, ['begin', 'try', 'case', 'asm']) then
      Inc(Bloques)
    else if SameText(P, 'end') then
      Bloques := Max(0, Bloques - 1);
    // (el const de un parametro es de la cabecera, no abre una seccion)
    if SameText(P, 'const') and not EnCabecera then
      EnConst := True
    else if MatchText(P, ['procedure', 'function', 'constructor', 'destructor', 'operator']) then
    begin
      EnCabecera := True;
      EnConst := False;
      Parentesis := 0;
    end
    else if MatchText(P, ['begin', 'asm', 'var', 'threadvar', 'type', 'label', 'property', 'implementation',
      'initialization', 'finalization', 'if', 'while', 'until', 'for', 'case', 'repeat', 'try', 'with', 'raise',
      'exit', 'end']) and
      not (EnCabecera and (Parentesis > 0)) then
    begin
      EnConst := False;
      EnCabecera := False;
    end;
  end;

begin
  Result := S;
  if Pos('<', S) = 0 then
    Exit;
  var Vista := CodigoPascal(S);
  EnConst := False;
  EnCabecera := False;
  Bloques := 0;
  Parentesis := 0;
  var I := 1;
  while I <= Length(Vista) do
  begin
    var C := Vista[I];
    if EsLetraDeIdent(C) then
    begin
      var Desde := I;
      while (I <= Length(Vista)) and EsCaracterDeIdent(Vista[I]) do
        Inc(I);
      // (&begin es un nombre)
      if (Desde = 1) or (Vista[Desde - 1] <> '&') then
        Palabra(Copy(Vista, Desde, I - Desde));
      Continue;
    end;
    case C of
      '(': Inc(Parentesis);
      ')': Dec(Parentesis);
      ';':
        begin
          if Parentesis <= 0 then
            EnCabecera := False;
          if Bloques > 0 then
            EnConst := False;
        end;
      '<':
        begin
          var Detras: Char := (if I < Length(Vista) then Vista[I + 1] else #0);
          if Detras = '>' then
            Inc(I) // <>: el motor contesta
          else if not EnConst and not EnCabecera and ((Detras = '=') or not AbreGenerico(Vista, I)) then
            Result[I] := '>';
        end;
    end;
    Inc(I);
  end;
end;

function ComentariosDeLinea(const ALineas: TArray<string>): TArray<Integer>;
var
  Clases: TArray<TClasePascal>;
  Ini: Integer;
begin
  SetLength(Result, Length(ALineas));
  Clases := ClasesPascal(string.Join(#10, ALineas));
  Ini := 1; // donde empieza la linea en el texto unido
  for var L := 0 to High(ALineas) do
  begin
    Result[L] := 0;
    for var K := 1 to Length(ALineas[L]) do
      if Clases[Ini + K - 1] = cpLinea then
      begin
        Result[L] := K;
        Break;
      end;
    Inc(Ini, Length(ALineas[L]) + 1);
  end;
end;

function DirectivasPascal(const ATexto: string; AMarca: Char; AConListas: Boolean): TArray<TDirectivaPascal>;
var
  I, N, P, Q, Fin: Integer;
  D: TDirectivaPascal;
begin
  Result := [];
  I := 1;
  while I <= Length(ATexto) do
  begin
    N := QuoteLen(ATexto, I);
    if N > 0 then
    begin
      Inc(I, N); // una cadena: nada de dentro es una directiva
      Continue;
    end;
    N := CommentLen(ATexto, I);
    if N = 0 then
    begin
      Inc(I);
      Continue;
    end;
    // un comentario de llave o de parentesis-asterisco que empieza por $ es
    // una directiva; uno de // nunca lo es, y lo de dentro de un comentario
    // tampoco
    P := 0;
    if AbreDirectiva(ATexto, I, AMarca) then
      P := I + (if ATexto[I] = '{' then 2 else 3);
    if P > 0 then
    begin
      Q := P;
      while (Q <= Length(ATexto)) and
            CharInSet(ATexto[Q], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
        Inc(Q);
      // el contenido acaba antes del cierre: la llave, o el '*' de '*)'; sin
      // cerrar, hasta el final (la de parentesis-asterisco sin cerrar perdia
      // su ultimo caracter; revision de la 1.10.0)
      Fin := I + N - 1;
      if ATexto[I] = '(' then
      begin
        if (N >= 5) and (Copy(ATexto, Fin - 1, 2) = '*)') then
          Dec(Fin)
        else
          Inc(Fin);
      end
      else if ATexto[Fin] <> '}' then
        Inc(Fin);
      D.Nombre := UpperCase(Copy(ATexto, P, Q - P));
      D.InicioArg := Q;
      D.Argumento := Copy(ATexto, Q, Fin - Q);
      D.Inicio := I;
      D.Largo := N;
      Result := Result + [D];
      // UNA LISTA en el mismo comentario: tras un elemento CORTO - una letra y un + o un -, o una letra y cifras
      // (Q-, A8) - seguido INMEDIATAMENTE de una coma, lo de detras es otra directiva, y la ultima puede llevar
      // argumento: un Q- y, tras la coma, una I con un fichero lo incluye. Medido con dcc64 el 25-dic-2026 (veinte
      // formas: con un espacio antes o despues de la coma, con punto y coma o tras un nombre largo, no). Cada
      // elemento de detras sale como una directiva mas, en el mismo comentario: sin esto la de fichero no la veia
      // nadie - la puerta del build, la de los includes de fuera, el juez de un rename (rev7 de la 1.38) -. Solo
      // para quien las pide (AConListas)
      var E := (if AConListas then P else Fin);
      while (E < Fin) and CharInSet(ATexto[E], ['A'..'Z', 'a'..'z']) do
      begin
        var T := E + 1;
        if (T < Fin) and CharInSet(ATexto[T], ['+', '-']) then
          Inc(T)
        else
        begin
          var Cifras := T;
          while (T < Fin) and CharInSet(ATexto[T], ['0'..'9']) do
            Inc(T);
          if T = Cifras then
            Break;
        end;
        if (T >= Fin) or (ATexto[T] <> ',') then
          Break;
        E := T + 1;
        var S := E;
        while (S < Fin) and CharInSet(ATexto[S], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
          Inc(S);
        if S = E then
          Break;
        D.Nombre := UpperCase(Copy(ATexto, E, S - E));
        D.InicioArg := S;
        D.Argumento := Copy(ATexto, S, Fin - S);
        Result := Result + [D];
      end;
    end;
    Inc(I, N);
  end;
end;

function CondicionalDe(const ANombre: string): TCondicional;
begin
  if (ANombre = 'IF') or (ANombre = 'IFDEF') or (ANombre = 'IFNDEF') or (ANombre = 'IFOPT') then
    Result := cdAbre
  else if ANombre = 'ELSEIF' then
    Result := cdRama
  else if ANombre = 'ELSE' then
    Result := cdSiNo
  else if (ANombre = 'ENDIF') or (ANombre = 'IFEND') then
    Result := cdCierra
  else
    Result := cdNinguno;
end;

function DirectivaDeFicheroDe(const ANombre: string): TDirectivaDeFichero;
begin
  if (ANombre = 'I') or (ANombre = 'INCLUDE') then
    Result := dfInclude
  else if (ANombre = 'R') or (ANombre = 'RESOURCE') then
    Result := dfRecurso
  else if (ANombre = 'L') or (ANombre = 'LINK') then
    Result := dfObjeto
  else
    Result := dfNinguna;
end;

function PuedeLlevarUnInclude(const ABytes: TArray<Byte>): Boolean;
const
  // lo que sigue a la I en INCLUDE
  RESTO: array[0..5] of Byte = (Ord('N'), Ord('C'), Ord('L'), Ord('U'), Ord('D'), Ord('E'));
begin
  var N := Length(ABytes);
  for var I := 0 to N - 1 do
  begin
    if ABytes[I] = 0 then
      Exit(True);
    // (con el bit $20 puesto, la I mayuscula es la minuscula; sin el, al reves). Tras el dolar, o tras la coma de
    // una lista de directivas (DirectivasPascal: un Q- y, pegada a la coma, la I)
    if ((ABytes[I] <> Ord('$')) and (ABytes[I] <> Ord(','))) or (I + 1 >= N) or
       ((ABytes[I + 1] or $20) <> Ord('i')) then
      Continue;
    // I a secas: detras, algo que no sigue un nombre, o nada
    if (I + 2 >= N) or
       not (ABytes[I + 2] in [Ord('A')..Ord('Z'), Ord('a')..Ord('z'), Ord('0')..Ord('9'), Ord('_')]) then
      Exit(True);
    var K := 0;
    while (K <= High(RESTO)) and (I + 2 + K < N) and ((ABytes[I + 2 + K] and $DF) = RESTO[K]) do
      Inc(K);
    if K > High(RESTO) then
      Exit(True);
  end;
  Result := False;
end;

function AbreDirectiva(const ATexto: string; I: Integer; AMarca: Char): Boolean;
begin
  Result := (Copy(ATexto, I, 2) = '{' + AMarca) or (Copy(ATexto, I, 3) = '(*' + AMarca);
end;

function TrozosDeDirectiva(const AArgumento: string; AMaximo: Integer): TArray<TTrozoDeDirectiva>;
var
  P, Q: Integer;
  T: TTrozoDeDirectiva;
begin
  Result := [];
  P := 1;
  for var N := 1 to AMaximo do
  begin
    while (P <= Length(AArgumento)) and CharInSet(AArgumento[P], [' ', #9, #13, #10]) do
      Inc(P);
    if P > Length(AArgumento) then
      Break;
    T.Comilla := #0;
    if CharInSet(AArgumento[P], ['''', '"']) then
    begin
      T.Comilla := AArgumento[P];
      Inc(P);
      Q := P;
      while (Q <= Length(AArgumento)) and (AArgumento[Q] <> T.Comilla) do
        Inc(Q);
    end
    else
    begin
      Q := P;
      while (Q <= Length(AArgumento)) and not CharInSet(AArgumento[Q], [' ', #9, #13, #10]) do
        Inc(Q);
    end;
    T.Texto := Copy(AArgumento, P, Q - P);
    T.Inicio := P;
    Result := Result + [T];
    P := Q;
    if T.Comilla <> #0 then
      Inc(P);
  end;
end;

const
  PSEUDO_GRUPO_DE_CLASES = 'CLASSGROUP';

function GrupoDeClasesDe(const ATexto: string): string;
begin
  Result := '';
  for var D in DirectivasPascal(ATexto, '%') do
    if D.Nombre = PSEUDO_GRUPO_DE_CLASES then
      for var T in TrozosDeDirectiva(D.Argumento, 1) do
        Exit(T.Texto);
end;

function PseudoDirectivaGrupoDeClases(const AGrupo: string): string;
begin
  Result := '{%' + PSEUDO_GRUPO_DE_CLASES + ' ''' + AGrupo + '''}';
end;

function FinDeLinea(const ATexto: string; APos: Integer): Integer;
var
  Clases: TArray<TClasePascal>;
begin
  Clases := ClasesPascal(ATexto);
  Result := Max(APos, 1);
  while Result <= Length(ATexto) do
  begin
    if CharInSet(ATexto[Result], [#10, #13]) and (Clases[Result] = cpCodigo) then
      Exit;
    Inc(Result);
  end;
end;

function LineaQueCierra(const ALineas: TArray<string>; ALinea: Integer): Integer;
var
  Unido: string;
  Ini, Fin: Integer;
begin
  Result := ALinea;
  if (ALinea < 0) or (ALinea >= High(ALineas)) then
    Exit;
  Unido := string.Join(#10, ALineas);
  Ini := 1;
  for var L := 0 to ALinea - 1 do
    Inc(Ini, Length(ALineas[L]) + 1);
  Fin := FinDeLinea(Unido, Ini);
  for var K := Ini to Min(Fin, Length(Unido)) - 1 do
    if Unido[K] = #10 then
      Inc(Result);
end;

function EsFinDeLinea(const ATexto: string; K: Integer): Boolean;
begin
  Result := (ATexto[K] = #10) or ((ATexto[K] = #13) and ((K = Length(ATexto)) or (ATexto[K + 1] <> #10)));
end;

function LineaDePosicion(const ATexto: string; APos: Integer): Integer;
begin
  Result := 1;
  for var K := 1 to Min(APos, Length(ATexto) + 1) - 1 do
    if EsFinDeLinea(ATexto, K) then
      Inc(Result);
end;

function IniciosDeLinea(const ATexto: string): TArray<Integer>;
begin
  var N := 1;
  for var K := 1 to Length(ATexto) do
    if EsFinDeLinea(ATexto, K) then
      Inc(N);
  SetLength(Result, N);
  Result[0] := 1;
  N := 1;
  for var K := 1 to Length(ATexto) do
    if EsFinDeLinea(ATexto, K) then
    begin
      Result[N] := K + 1;
      Inc(N);
    end;
end;

function LineaEnTabla(const AInicios: TArray<Integer>; APos: Integer): Integer;
begin
  // cuantos inicios hay en APos o antes (ninguno pasa de Length + 1, el mismo tope que
  // LineaDePosicion); al menos la 1
  var Lo := 0;
  var Hi := Length(AInicios);
  while Lo < Hi do
  begin
    var Mitad := (Lo + Hi) div 2;
    if AInicios[Mitad] <= APos then
      Lo := Mitad + 1
    else
      Hi := Mitad;
  end;
  Result := Max(1, Lo);
end;

{ La palabra de la cabecera del fuente es APalabra: EL juez de EsFuenteDePaquete
  y EsFuenteDePrograma }
function FuenteEmpiezaPor(const ATexto, APalabra: string): Boolean;
var
  Cab: TCabeceraFuente;
begin
  Result := CabeceraDeFuente(CodigoPascal(ATexto), Cab) and (Cab.Palabra = APalabra);
end;

function EsFuenteDePaquete(const ATexto: string): Boolean;
begin
  Result := FuenteEmpiezaPor(ATexto, 'package');
end;

function EsFuenteDePrograma(const ATexto: string): Boolean;
begin
  Result := FuenteEmpiezaPor(ATexto, 'program');
end;

function CabeceraDeFuente(const ACodigo: string; out ACab: TCabeceraFuente): Boolean;
var
  M, MN: TMatch;
  Tras, P: Integer;
begin
  ACab := Default(TCabeceraFuente);
  M := TRegEx.Match(ACodigo, '^\s*(unit|program|library|package)\b', [roIgnoreCase, roMultiline]);
  if not M.Success then
    Exit(False);
  ACab.Palabra := LowerCase(M.Groups[1].Value);
  ACab.Ini := M.Groups[1].Index;
  Tras := M.Index + M.Length;
  P := Pos(';', ACodigo, Tras);
  if P = 0 then
    Exit(False);
  ACab.Fin := P + 1;
  // el nombre: un identificador o varios unidos por puntos (Vcl.Forms,
  // tambien 'A . B'); detras, platform/deprecated/library/experimental
  var Resto := Copy(ACodigo, Tras, P - Tras);
  MN := TRegEx.Match(Resto,
    '\A\s+(' + PATRON_IDENT + '(?:\s*\.\s*' + PATRON_IDENT + ')*)(?=[\s(]|\z)');
  // lo que no es un nombre, tal cual: cortado en el primer caracter que no
  // es de identificador, 'U-Mal' era 'U' y add-unit decia que no casaba con
  // el fichero en vez de la causa real (CFG-038; test_project_units)
  if not MN.Success then
    MN := TRegEx.Match(Resto, '\A\s+(\S+)');
  if MN.Success then
  begin
    ACab.NombreIni := Tras + MN.Groups[1].Index - 1;
    ACab.NombreLen := MN.Groups[1].Length;
    // (sin blancos: los de alrededor de un punto no son del nombre; el '(' de
    // 'program P(Input, Output);' tampoco)
    ACab.Nombre := TRegEx.Replace(MN.Groups[1].Value, '\s+', '');
  end;
  Result := True;
end;

function TextoConNombreDeCabecera(const ATexto, ANuevo: string; out AResultado: string): Boolean;
var
  Cab: TCabeceraFuente;
begin
  AResultado := ATexto;
  // la vista del codigo guarda las posiciones del texto: lo que lee el
  // lector se reescribe ahi mismo
  Result := CabeceraDeFuente(CodigoPascal(ATexto), Cab) and (Cab.NombreLen > 0);
  if Result then
    AResultado := Copy(ATexto, 1, Cab.NombreIni - 1) + ANuevo + Copy(ATexto, Cab.NombreIni + Cab.NombreLen, MaxInt);
end;

function TieneEndFinal(const ATexto: string): Boolean;
begin
  Result := Length(EndsConPunto(CodigoPascal(ATexto))) > 0;
end;

function EndsConPunto(const ACodigo: string): TArray<TEndPunto>;
var
  E: TEndPunto;
begin
  Result := [];
  // (ni escapado ni detras de un punto: V.Range['A1'].End.Row no es el final de la unidad, D2 de la 1.37)
  for var M in TRegEx.Matches(ACodigo, PATRON_NO_IDENT_ANTES + '(?<![&.])end\s*\.', [roIgnoreCase]) do
  begin
    E.Ini := M.Index;
    E.Fin := M.Index + M.Length;
    Result := Result + [E];
  end;
end;

function LlavesAnidadas(const ATexto: string; out AFines: TArray<Integer>): TArray<Integer>;
var
  I, N, Dentro, Linea: Integer;
begin
  Result := [];
  AFines := [];
  I := 1;
  while I <= Length(ATexto) do
  begin
    N := QuoteLen(ATexto, I);
    if N = 0 then
      N := CommentLen(ATexto, I);
    if N = 0 then
    begin
      Inc(I);
      Continue;
    end;
    if ATexto[I] = '{' then
    begin
      // otra llave abierta ANTES del cierre de esta
      Dentro := Pos('{', ATexto, I + 1);
      if (Dentro > 0) and (Dentro < I + N - 1) then
      begin
        // un salto es CRLF, LF o un CR suelto, como en el troceador (contaba
        // solo los LF: un texto en CR daba la linea 1 a todo)
        Linea := LineaDePosicion(ATexto, I);
        Result := Result + [Linea];
        AFines := AFines + [LineaDePosicion(ATexto, I + N - 1)];
      end;
    end;
    Inc(I, N);
  end;
end;

end.
