unit Lsp.References;

{ Hybrid find-references. DelphiLSP does not implement textDocument/references
  (-32601, measured), so we combine a text scan with compiler-grade
  validation:

    1. resolve the target: definition() at the requested position;
    2. text-scan the project tree for word-boundary candidates of the
       identifier (case-insensitive - it's Pascal), skipping IDE artifacts;
    3. for each candidate, ask definition() at that exact spot: only the
       candidates that resolve to the SAME location as the target are
       confirmed - homonyms die here, killed by the compiler engine itself.

  Bounded: at most AMaxFiles files are opened for validation; candidates in
  files beyond that are reported as unverified rather than silently dropped. }

interface

uses
  System.Classes, // TStrings: AConElNuevo
  System.JSON,
  Lsp.Client, // TLspClient: el motor al que DefinicionCorregida pregunta sus simbolos
  Lsp.Guard; // TVisitaRuta: el AAlEntrar de WalkBajoLaRaiz

type
  { un uso de un nombre: el fichero, su linea y su columna (0-based) y la
    linea tal cual }
  TCandidate = record
    Path: string;
    Line, Col: Integer;
    Text: string;
  end;

{ ATodasLasRaices (allroots=true): los proyectos que compilan la unidad se
  buscan tambien en las raices de otras unidades de disco (ProjectsCompiling).
  ASoloSuProyecto (rename; David, 22-dic-2026: "nos centramos en nuestro
  proyecto"): ni se buscan los demas ni se miran sus ficheros - los que asoman en
  las carpetas del nuestro con ese nombre van en otherFiles -, y juzga solo nuestro
  motor.
  AConElNuevo (rename): recibe los fuentes de las carpetas de busqueda que
  escriben ANuevo, para UsosQueCambiariaDeDestino: ya se leen aqui, y en una
  carpeta de red cada fichero es un viaje.
  ADelGrupo (rename, 1.38; David, 24-dic-2026: "un proyecto de Delphi es un proyecto suelto o es un proyecto que
  pertenece a un project group. Nada mas"): los demas proyectos de su project group. Con ellos, los que usan la
  unidad se buscan SOLO entre ellos - ninguna raiz se recorre - y cada uno lo juzga su motor }
function FindDelphiReferences(const AFilePath: string;
  ALine, ACharacter: Integer; ATodasLasRaices: Boolean = False;
  AMaxFiles: Integer = 40; AMaxCandidates: Integer = 400;
  ASoloSuProyecto: Boolean = False; const ANuevo: string = '';
  AConElNuevo: TStrings = nil; const ADelGrupo: TArray<string> = nil): TJSONObject;

type
  { Lo que compila UN proyecto, leido una vez: su fuente principal, lo que lista, su
    carpeta y las de su search path - dcc no encuentra una unidad en otro sitio
    (medido, V107: Lsp.ProjectUnits.ResolutorDeUnidades) -. No pregunta de quien es
    un fichero, solo si es NUESTRO: averiguar el proyecto de una unidad que nadie
    lista recorre la raiz entera (con 30 en una carpeta de red, mas de 9 minutos;
    medido el 22-dic-2026) }
  TLoQueCompila = record
    Dproj, Principal: string; // '' = una unidad de ningun proyecto
    Listadas, Carpetas: TArray<string>;
    { De Carpetas, las que solo son de la Library del IDE (el proyecto no las escribe en su search path): cuentan
      para Compila - dcc compila la fuente de un componente de la casa - y solo se RECORREN por un simbolo que se
      declara o se usa en una de ellas (DondeBuscar) }
    DeLaBiblioteca: TArray<string>;
    Duda: Boolean;            // su .dproj o su .dpr no se dejo leer: todo cuenta
    { Las carpetas donde hay algo suyo: Carpetas y las de lo que lista, cada una una vez }
    function CarpetasConLoSuyo: TArray<string>;
    { Donde se BUSCA un simbolo: ACarpetas (Carpetas o CarpetasConLoSuyo) sin las de DeLaBiblioteca, salvo que
      alguno de ASuyos - el fichero donde se declara, o las unidades donde ya se sabe que se usa - este en una de
      ellas. Una biblioteca no usa lo que declara un proyecto, y recorrerla en cada rename de el ponia su carpeta
      en "scope" y sus cadenas entre las menciones, con una nota al lado que decia que fuera del proyecto no se
      mira (34 ficheros de una biblioteca que el proyecto ni usaba; prueba parcial de la 1.38, 25-dic-2026) }
    function DondeBuscar(const ACarpetas, ASuyos: TArray<string>): TArray<string>;
    { Una unidad compartida es de cada uno que la compila. Un .inc es de quien lo
      incluye, que no lo dice ningun .dpr: siempre cuenta - se quedaba sin renombrar
      el uso de uno, con applied, y el proyecto no compilaba (revisor del
      22-dic-2026) -. Sin proyecto: lo que no tiene un .dproj al lado }
    function Compila(const AFichero: string): Boolean;
  end;

{ ...el del fichero AFichero (FindDproj) }
function LoQueCompila(const AFichero: string): TLoQueCompila;
{ ...y el de un .dproj; '' = una unidad de ningun proyecto }
function LoQueCompilaElProyecto(const ADproj: string): TLoQueCompila;

{ Si ningun proyecto COMPILA AFichero: ni lo lista ni llega a su carpeta por el search path. Uno que solo es el mas
  cercano no lo compila (ProyectoSoloPorCercania), y quien si puede ser de otra carpeta: un rename con el cercano se
  aplicaba y rompia al que la compila (revisor de la 1.38). De un programa nadie usa nada; un .inc es de quien lo
  incluye, que no lo dice ningun .dpr }
function NingunoLaCompila(const AFichero: string): Boolean;

{ Donde se declara lo que hay en un sitio, en su JSON (resolvedTo, y la linea si ALinea >= 0; de lo que esta sesion
  no puede leer, que es de fuera): EL que lo pone, tambien para lo que el compilador dice de un rename (Lsp.Rename) }
procedure PonResuelto(O: TJSONObject; const ARuta: string; ALinea: Integer);

{ ARuta (una carpeta o un fichero) es de lo NUESTRO: se lee y no es del IDE ni de su biblioteca, salvo que
  este en una raiz donde se escribe. LA pregunta de donde se buscan los usos. Con la puerta de ESCRIBIR, una
  carpeta de solo lectura del search path se saltaba sin decirlo y el rename se aplicaba con un uso alli
  (revisor de la r3, 22-dic-2026, medido); con la de leer a secas entraba la RTL }
function EsNuestro(const ARuta: string): Boolean;

type
  TTextoLeido = record
    Leido: Boolean; // False: otro proceso lo tiene cogido
    Texto: string;
  end;

{ Los textos de unos ficheros de ACarpeta: varios a la vez si es de red }
function TextosDe(const ACarpeta: string; const AFicheros: TArray<string>): TArray<TTextoLeido>;

{ Un uso en un form (UsosEnDisenadores) que cae dentro de una CADENA: texto, como un Caption igual a un
  metodo. Un form ata por un nombre suelto (OnClick = X), nunca por una cadena. }
function EnCadenaDeForm(const AUso: TCandidate): Boolean;

{ Los usos de AIdent en los ficheros de diseno (.dfm/.fmx): los hermanos de
  AUnidades y todos los de la raiz del motor de AFilePath, uno por aparicion,
  por TEXTO y palabra entera - en un .dfm no hay otro juez. Un form enlaza por
  NOMBRE (OnClick = Button1Click, un componente por su campo): el compilador
  no lo ve y el cargador del form si, al ejecutar. EL paseo de rename (que
  bloquea con ellos, RENAME-019) y de references (que los lista). AIlegibles:
  los que no se pudieron leer (cogidos por otro proceso: no se sabe si lo
  nombran). ALosDemas: los .dproj de los otros proyectos que usan la unidad
  (LosQueLaUsan), si tambien cuentan los suyos. }
function UsosEnDisenadores(const AFilePath, AIdent: string; const AUnidades: TArray<string>;
  out AIlegibles: TArray<string>; const ALosDemas: TArray<string> = nil): TArray<TCandidate>;

{ Los .dproj que compilan AUnidad (la listan, o su search path la alcanza), en
  las raices de su unidad de disco o en todas. UNA vez por llamada }
function LosQueLaUsan(const AUnidad: string; ATodas: Boolean): TArray<string>;

{ Los usos de ANuevo que cambiarian de destino si AIdent, de ADefPath, pasara a
  llamarse asi: en una unidad que no se escribe (AEscritos) de ACarpetas, un
  nombre sin calificar que hoy resuelve a una global de otra unidad, cuando la
  de ADefPath va DESPUES en lo que ese codigo ve de sus uses: compila, y llama a
  otra cosa. Lista de usos (path, line, line0, character0, text, resolvedTo); vacia si
  AIdent no es una global de su interface. Lo que el motor no sabe resolver
  cuenta (rename es estricto a proposito).
  AFicheros: ademas de los de ACarpetas, los de las carpetas de busqueda que
  escriben ANuevo (FindDelphiReferences, AConElNuevo): ACarpetas solo lleva las
  que escriben el nombre VIEJO, y una que solo llama al nuevo se quedaba sin
  mirar - el programa compilaba y llamaba a otra funcion (M01 de la auditoria de
  la 1.37, medido: imprimia 19 7 y paso a 19 19) }
function UsosQueCambiariaDeDestino(const AFilePath, ADefPath, AIdent, ANuevo: string;
  const AEscritos, ACarpetas, AFicheros: TArray<string>; ASoloSuProyecto: Boolean = False): TJSONArray;

const
  // los campos de un uso (references, rename_symbol) que son la LINEA del
  // fichero tal cual: contenido, no van enmascarados (Lsp.Mascara.
  // EnmascaraJsonSalvo); un ancla copiada de ahi casaba con 'srvd:' y no con
  // el disco (revision del 4-oct-2026)
  // (y 'new', la linea como queda en un rename: RespuestaDeRename tenia su copia,
  // D11 del cierre de la 1.34)
  CONTENIDO_DE_UN_USO: array [0 .. 1] of string = ('text', 'new');

{ El identificador que contiene la columna ACol (0-based, la del LSP) de
  una linea, con EL identificador de Lsp.Pascal; '' si no hay ninguno ahi.
  Lo usan references y las negativas de las tools del motor (LSP-038). }
function IdentifierAt(const ALineText: string; ACol: Integer): string; overload;
{ ...y la columna (0-based) donde EMPIEZA, en AInicio (-1 si no hay ninguno). }
function IdentifierAt(const ALineText: string; ACol: Integer; out AInicio: Integer): string; overload;

{ LA columna (0-based) de AIdent en ALinea, la linea del codigo que contesta el motor: la del nombre
  de la rutina si es el, si no la primera vez que sale entero; -1 si no lo nombra. DelphiLSP da la
  LINEA y la columna 0 (medido a pelo el 24-dic-2026: 521 de 1.120): la columna la pone quien sabe
  que nombre se pregunto. Con 'el primer identificador de la linea', el segundo de 'A, B: Integer'
  salia A, y el de 'for var I', 'for': 1 de cada 4 respuestas de delphi_definition en codigo real.
  Un atributo se nombra sin su 'Attribute', y esa es su clase. }
function ColumnaDelNombrado(const ALinea, AIdent: string): Integer;

{ La cabecera de rutina cuya lista de parametros sigue abierta al empezar la linea ALinea de AVista (la vista del
  CODIGO de un fichero): su linea, o -1. Para quien compara la linea que da el motor con la de la definicion
  corregida: de una rutina con la cabecera partida en varias, las dos son la misma declaracion (hover) }
function CabeceraPartida(const AVista: TArray<string>; ALinea: Integer): Integer;

{ Si la linea ALinea (0-based) de APath declara AIdent con su var o su const delante, fuera de una cabecera de rutina: una
  variable o una constante EN LINEA ('var AIdent := ', 'var A, AIdent: T', 'for var AIdent in'). Para quien ya sabe por
  el motor que se declara AHI: solo lo confirma por su forma. GRAMATICA PROPIA: de una asi no hay a quien preguntar - dcc
  no apunta nada en su indice y el arbol del motor no la lleva -. False si el fichero no se deja leer }
function LaDeclaraEnLinea(const APath: string; ALinea: Integer; const AIdent: string): Boolean;

{ LA correccion de lo que contesta el motor sobre la CABECERA de una rutina
  ANIDADA: sobre su nombre, en su cabecera, DelphiLSP contesta la rutina que
  la CONTIENE (medido el 10-oct-2026). AResp es su respuesta a una definicion
  pedida en (APath, ALine, ACharacter), y ALineText esa linea ('' = se lee).
  Si el caracter cae en el NOMBRE de una cabecera de rutina
  (ColumnaDelNombreDeRutina, tambien en la vista del codigo) y la linea que
  contesta el motor no nombra ese identificador, la definicion es esa
  cabecera: devuelve una respuesta nueva que la dice y libera AResp; si no,
  AResp tal cual. UNA para todo el que toma esa respuesta como identidad:
  delphi_definition y, en references (y en rename, que va por references), el
  cursor, el gemelo y cada candidato. Corregia solo el cursor: el gemelo
  salia la rutina de fuera, una homonima hermana se confirmaba y rename la
  renombraba (revisor de version de la 1.18.1).
  Y la DECLARACION de un campo (V181 de la 1.23.1): sobre ella el motor
  contesta a veces una var o una const de la unidad del mismo nombre, o nada
  (medido a pelo el 29-oct-2026), y references de esa const confirmaba el
  campo: rename lo renombraba. Un campo no tiene declaracion adelantada ni
  gemelo, asi que su declaracion es su definicion. Quien dice que esa
  posicion declara algo es el motor mismo, su documentSymbol (AClient;
  nil = sin esta correccion); antes, un filtro barato que no juzga: detras
  del nombre, ':' (no ':=') o ','. Desde la 1.38 no solo un campo: una variable
  de la unidad que se llama como un campo PRIVADO sale como el campo (el motor
  no mira la visibilidad; con uno public acierta), y un tipo array o una
  propiedad, sin respuesta, y el arbol los tiene a todos. Lo que el arbol no
  lleva y el lenguaje solo deja escribir para declarar ('on E:', 'for var I'),
  por su forma (DeclaraSuForma): del segundo 'on E:' de un except el motor da el
  primero.

  Y con AEsElAncla, el nombre de la CLASE en la cabecera de uno de sus metodos
  (el cursor en TCalc de 'function TCalc.Doble'): el motor contesta el metodo, y
  references decia que la clase solo salia ahi y daba su declaracion por
  homonima (Haiku, 24-dic-2026, medido). Solo la pregunta del agente: lee la
  unidad entera, y los candidatos ya tienen su regla (un miembro de la clase
  objetivo es ella). }
function DefinicionCorregida(AResp: TJSONObject; const APath: string;
  ALine, ACharacter: Integer; const ALineText: string; AClient: TLspClient;
  AEsElAncla: Boolean = False): TJSONObject;

{ LA definicion de lo que pregunta el agente (delphi_definition y el cursor de references y rename):
  la del motor, corregida (DefinicionCorregida), y juzgada: tiene que NOMBRAR lo preguntado. Medido el
  24-dic-2026 con el motor a pelo: en la declaracion de ciertas formas calla (o da la rutina que la
  contiene), y desde otra aparicion del mismo nombre senala esa linea. Asi que se le pregunta desde las
  otras de la unidad, y si una senala la del cursor, se declara ahi. Una linea del mismo fichero que no lo
  nombra no sale: es la rutina de alrededor, no su declaracion. APendiente: hover lo conoce y definition no,
  preguntado otra vez (aun indexa, o no lo dira nunca). El resultado puede venir sin sitio, y es del que llama. }
function DefinicionDeLoPreguntado(AClient: TLspClient; const APath: string;
  ALine, ACharacter: Integer; out APendiente: Boolean): TJSONObject;

{ La respuesta de una definition con OTRO sitio: AIdent en la columna ACol de la linea ALinea de AUri }
function RespuestaEn(const AUri: string; ALinea, ACol: Integer; const AIdent: string): TJSONObject;
{ El range de un nombre AIdent en su linea, como lo da un LSP: del primero de sus caracteres a detras del
  ultimo. EL compositor (RespuestaEn, y el que completa el vacio del motor en delphi_definition) }
function RangoDeNombre(ALinea, ACol: Integer; const AIdent: string): TJSONObject;

{ LA primera ubicacion del result de una respuesta textDocument/* del motor:
  un Location o un LocationLink (targetUri, targetSelectionRange o
  targetRange), suelto o el primero de un array (DelphiLSP contesta las dos
  formas: definition, un objeto suelto), con la uri en la forma que se compara
  (UriCanonica). False = nada usable (sin uri o sin linea). La leian dos
  gemelos: DefinitionLocation (sin LocationLink, y lanzaba sin
  range.start.line) y ParseLoc de Mcp.Tools.DelphiLsp (sin canonizar la uri:
  la declaracion bajo una carpeta con enye salia homonima de si misma) -
  punto 6 de la 1.18.2. }
function UbicacionDeLsp(AResult: TJSONValue; out AUri: string;
  out ALinea, ACol: Integer): Boolean;
{ Si la uri que contesta el motor viene SIN carpeta (file:///UEmo.pas):
  DelphiLSP pierde la de una ruta con un caracter mas alla de U+FFFF - un
  emoji -, medido en crudo el 14-oct (punto 5 de la 1.18.2). Se pregunta
  ANTES que "de fuera": la unidad no esta fuera, es el motor (LSP-043). }
function UriSinCarpeta(const AUri: string): Boolean;

implementation

uses
  Lsp.Busqueda,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Lsp.Session,
  Lsp.Texts,
  System.RegularExpressions,
  Lsp.Dproj,        // RutasDeBusqueda: el search path de un .dproj, resuelto
  Lsp.ProjectUnits,
  Lsp.Pascal,
  Lsp.PascalDecl, // EL lector de clases y LA cadena de ancestros
  Lsp.ConfigFabricator, // MotorPuedeEnsenar: EL juez de "fuera" de lo que dice el motor
  Lsp.Settings,
  Lsp.Rutas,            // EsRutaAbsoluta: LA regla de ruta completa
  Lsp.Lugares,          // EnOtraUnidad: que raices no se miran
  Lsp.NetDrives,        // SinBarraFinal: las carpetas de un proyecto, para compararlas
  Lsp.Discovery,        // DiscoverRadStudio: el search path resuelto (LoQueCompila)
  Lsp.Mascara,          // MaskDriveText: las carpetas de la nota, con su unidad virtual
  Lsp.Herencia,         // LA cadena de ancestros por el motor (TCadenaPorElMotor)
  Lsp.Listas,
  Lsp.Casa,
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.Puertas,
  Lsp.JuicioDeForms,
  Lsp.DesignerForma,    // UnidadDeDesigner: de que unidad es un form
  Lsp.ClausulaUses,
  Lsp.MemoriaDeLaLlamada,
  Lsp.ShaCache, // DiskStamp: si un fichero cambio mientras se contestaba
  Lsp.Json;

function IdentifierAt(const ALineText: string; ACol: Integer; out AInicio: Integer): string;
var
  S, E: Integer;
begin
  AInicio := -1;
  // ACol is 0-based; string is 1-based. EL identificador (Lsp.Pascal): con
  // A-Z a mano, el de debajo del cursor en un nombre con enye era un trozo
  // (censo del 4-oct-2026)
  S := ACol + 1;
  if (S < 1) or (S > Length(ALineText)) or not EsCaracterDeIdent(ALineText[S]) then
    Exit('');
  S := InicioDelIdentificador(ALineText, S);
  E := ACol + 1;
  while (E < Length(ALineText)) and EsCaracterDeIdent(ALineText[E + 1]) do
    Inc(E);
  AInicio := S - 1;
  Result := Copy(ALineText, S, E - S + 1);
end;

function IdentifierAt(const ALineText: string; ACol: Integer): string;
var
  Inicio: Integer;
begin
  Result := IdentifierAt(ALineText, ACol, Inicio);
end;

{ Si ALinea (codigo) declara AIdent con un '=' detras de el, o de sus parametros de tipo: un tipo, una constante. El de un
  parametro por defecto (Cuenta<T>(const A: TArray<T> = nil), Pon(Estado: Estado = nil)) no es suyo }
function DeclaraConIgual(const ALinea, AIdent: string): Boolean;
begin
  var Col := ColumnaDelNombrado(ALinea, AIdent);
  Result := (Col >= 0) and TRegEx.IsMatch(ALinea.Substring(Col + Length(AIdent)), '^\s*(<[^=()]*>)?\s*=');
end;

{ Si de dos lineas que declaran AIdent una es de un tipo, y la otra ni de un tipo ni la cabecera de una rutina }
function UnTipoYOtraCosa(const AUna, AOtra, AIdent: string): Boolean;
begin
  Result := (DeclaraConIgual(AUna, AIdent) <> DeclaraConIgual(AOtra, AIdent)) and
    not TRegEx.IsMatch(IfThen(DeclaraConIgual(AUna, AIdent), AOtra, AUna), '^\s*' + PatronInicioDeRutina + '\s', [roIgnoreCase]);
end;

function ColumnaDelNombrado(const ALinea, AIdent: string): Integer;
begin
  Result := ColumnaDelNombreDeRutina(ALinea);
  if (Result >= 0) and MismoIdentificador(IdentifierAt(ALinea, Result), AIdent) then
    Exit;
  for var Nombre in [AIdent, AIdent + 'Attribute'] do
  begin
    var M := TRegEx.Match(ALinea, PatronIdentEntero(Nombre), [roIgnoreCase]);
    if M.Success then
      Exit(M.Index - 1);
  end;
  Result := -1;
end;

const
  // el cajon de la memoria de la llamada (Lsp.MemoriaDeLaLlamada): los proyectos que
  // compilan contra una carpeta (ClaveDeRuta de la carpeta) en la llamada en curso.
  // Nunca entre llamadas: un proyecto nuevo con esa carpeta en su search path se
  // veria tarde
  CAJON_PROYECTOS_QUE_BUSCAN = 'References.proyectosQueBuscan';
  // ...y los de TODAS las raices (allroots=true): otro alcance, otro cajon
  CAJON_PROYECTOS_QUE_BUSCAN_TODAS = 'References.proyectosQueBuscanTodas';
  // ...y las declaraciones que el motor se inventa (LoInventaElMotor)
  CAJON_INVENTADAS = 'References.inventadas';
  // ...la vista del codigo de un fichero y el arbol del motor (VistaDelCodigo, ArbolDelMotor)
  CAJON_VISTAS = 'References.vistas';
  CAJON_ARBOLES = 'References.arboles';
  // ...y el sello del fichero que declara lo preguntado, de ANTES de mirar que su linea lo nombre (DeOtroQueNoLoNombra)
  CAJON_SELLOS = 'References.sellos';

{ LOS jueces de la sesion para saber que proyecto sirve a una unidad: compila contra su carpeta
  (Lsp.Dproj) o la lista (Lsp.ProjectUnits). Uno que no se deja leer, no. }
function LaCompila(const ADproj, AFichero, ACarpeta: string): Boolean;
begin
  try
    Result := BuscaEnCarpeta(ADproj, LeeTexto(ADproj, [ltJaula]), ACarpeta);
  except
    Exit(False);
  end;
  if not Result then
    try
      Result := ProyectoListaUnidad(ADproj, AFichero);
    except
      Result := False; // un .dpr que no se deja leer no la lista
    end;
end;

{ The .dproj of the projects that compile AFichero: those that LIST it (their
  .dpr names it by its path, what the IDE writes when a unit is added) and
  those whose SEARCH PATH points at its folder. A test project beside the code
  it exercises is the everyday case. Only the second was looked for: a unit
  listed by two projects showed the uses of one, and a rename broke the other
  saying applicable (asked by David, measured 2026-12-22, the same in 1.36.2).
  R2 de la 1.35 (David, 17-dic-2026: "no comparto units de distintos
  proyectos entre unidades"): solo se miran las raices de la UNIDAD DE DISCO del
  fichero (EnOtraUnidad), salvo ATodas (allroots=true); ASaltadas dice cuales no
  se miraron. Hasta la 1.37 solo se saltaban las de red para una unidad local
  (David, 22-dic-2026: era "no buscar en unidades distintas a la del proyecto,
  sean de red o no"). Medido el 17-dic con el NAS de segunda raiz: 69,5 s por
  references y por preview de rename, que eran 0,3 s sin el. }
function ProjectsCompiling(const AFichero: string; ATodas: Boolean;
  out ASaltadas: TArray<string>): TArray<string>;
var
  L: TStringList;
  Root: string;
begin
  Result := nil;
  ASaltadas := nil;
  var ADir := TPath.GetDirectoryName(AFichero);
  if ADir = '' then
    Exit;
  // las que no se miran, antes de la memoria: se dicen en cada respuesta
  var Miradas: TArray<string> := nil;
  for Root in WorkspaceRoots do
    if Root.Trim <> '' then
      if not ATodas and EnOtraUnidad(ADir, Root.Trim) then
        ASaltadas := ASaltadas + [Root.Trim]
      else
        Miradas := Miradas + [Root.Trim];
  // UNA vez por llamada: recorre TODAS las raices leyendo cada .dproj, y el
  // renombrado de una raiz pregunta por la misma carpeta en cada pasada (la clase,
  // la variable). Medido el 15-dic-2026 con N:\ de raiz (el NAS al otro lado de la
  // VPN, 26 ms por carpeta): 75 s por pasada, la raiz de un form 227-326 s
  var Clave := ClaveDeRuta(TPath.GetFullPath(AFichero));
  var Cajon := if ATodas then CAJON_PROYECTOS_QUE_BUSCAN_TODAS else CAJON_PROYECTOS_QUE_BUSCAN;
  if RecordadoEnLaLlamada(Cajon, Clave, Result) then
    Exit;
  L := TListaDeRutas.Create; // como las compara NTFS: el locale juntaba dos (Lsp.Rutas)
  try
    L.Duplicates := dupIgnore;
    L.Sorted := True;
    for Root in Miradas do
    begin
      if not TDirectory.Exists(Root) then
        Continue;
      // varios a la vez si la raiz es de red (Lsp.Busqueda.VariasALaVez): eran 560 seguidos
      var Dprojs := WalkBajoLaRaiz(Root, ['*.dproj']);
      var LaCompilan: TArray<Boolean>;
      SetLength(LaCompilan, Length(Dprojs));
      VariasALaVez(Root, Length(Dprojs),
        procedure(I: Integer)
        begin
          LaCompilan[I] := LaCompila(Dprojs[I], AFichero, ADir);
        end);
      for var I := 0 to High(Dprojs) do
        if LaCompilan[I] then
          L.Add(Dprojs[I]);
    end;
    Result := L.ToStringArray;
  finally
    L.Free;
  end;
  RecuerdaEnLaLlamada(Cajon, Clave, Result);
end;

function LosQueLaUsan(const AUnidad: string; ATodas: Boolean): TArray<string>;
begin
  var Saltadas: TArray<string>;
  Result := ProjectsCompiling(AUnidad, ATodas, Saltadas);
end;

{ ------------------------------------------------- codigo, o solo prosa - }

{ Un candidato dentro de un COMENTARIO o de un LITERAL de cadena no es una
  referencia. El motor contesta ahi lo mismo que cuando la validacion se
  queda sin presupuesto -nada- y los dos acababan en el mismo saco,
  "unverified". Pero "no lo se" y "se que no" no son lo mismo, y confundirlos
  se pagaba caro: delphi_rename_symbol bloquea el rename con UN solo
  unverified, asi que cualquier identificador nombrado en un comentario -en
  codigo documentado, casi todos- dejaba esa tool inservible. Medido el
  2026-09-21 sobre MaskDriveText de este mismo repo: 18 confirmadas y 6
  unverified, las SEIS comentarios.

  Se decide por lexico y no preguntando al motor, porque el motor ya ha dicho
  lo unico que sabe decir: por EL lexico de la casa (Lsp.Pascal), sobre el
  fichero entero, porque un comentario de bloque cruza lineas y el estado
  tiene que viajar con ellas. Aqui vivia su propia copia (MarcaCodigo); el
  censo del 2-oct-2026 las junto en una. }

{ LA SEGUNDA CLASE DE GEMELO.

  Un metodo virtual y el que lo sobrescribe no son homonimos: son el MISMO
  metodo visto desde dos alturas de la jerarquia, y una llamada a traves de
  una variable de la hija resuelve SIEMPRE a la hija. Preguntando por
  TBase.Pinta, la tool contestaba "no lo llama nadie" y mandaba a la lista de
  homonimos el override y LAS DOS LLAMADAS REALES (medido 2026-09-20). Un
  agente lee eso, concluye que el virtual es codigo muerto y borra la base de
  la jerarquia: el mismo desenlace que el bug de la v1.0.4, un nivel mas
  arriba.

  Se resuelve con una condicion estricta: mismo identificador Y clases
  emparentadas por herencia. El parentesco lo dice EL MOTOR, salto a salto:
  la definicion del ancestro escrito en class(...) de cada clase (la posicion
  la anota el lector de clases, AncestroLinea/AncestroColumna). Iba por la
  CADENA DE NOMBRES de lo escaneado (CadenaDeAncestros), y una clase contaba
  como pariente de si misma: dos TFoo de dos unidades sin relacion, dos
  jerarquias TBase/TDer copiadas y una SOBRECARGA salian "via override", y
  rename las escribia (R1 de la 1.19.2, medido el 15-oct-2026). }

{ La clase a la que pertenece el METODO llamado AIdent cuya cabecera esta en
  ALine; nil cuando ALine no es la cabecera de una rutina llamada asi (una
  clase, un campo o una rutina global no tienen familia: la de una clase daba
  la propia clase, y dos clases del mismo nombre salian parientes). Dos
  formas: "procedure TBase.Pinta;" lo dice en su propia linea, y "procedure
  Pinta; virtual;" vive DENTRO de la clase: el tipo que contiene esa linea,
  de EL lector de clases (AUnidad, leida de ALines; un record no tiene
  familia). Se subia linea a linea hasta un "X = class" y se paraba en un
  "end;" de cuatro espacios: un record anidado o una clase de una linea lo
  enganaban (censo del 4-oct-2026). }
function ClaseDeMetodo(const ALines: TStringList; AUnidad: TUnidadPas; ALine: Integer;
  const AIdent: string): TTipoPas;
var
  Col: Integer;
  Nombre: string;
begin
  Result := nil;
  if (ALine < 0) or (ALine >= ALines.Count) or (AIdent = '') then
    Exit;
  Col := ColumnaDelNombreDeRutina(ALines[ALine]);
  if (Col < 0) or not MismoIdentificador(IdentifierAt(ALines[ALine], Col), AIdent) then
    Exit;
  // la cabecera cualificada, por SU lector (Lsp.PascalDecl): con un solo
  // identificador delante del punto, la de un metodo de una generica
  // (THija<T>.Pinta) o de una anidada no casaba, y la llamada a un override
  // suyo salia rechazada como homonimo (medido el 4-oct-2026)
  Nombre := ClaseDeImplementacion(ALines[ALine], AIdent);
  if Nombre <> '' then
    Exit(AUnidad.Clase(Nombre));
  Result := AUnidad.TipoEnLinea(ALine, [ctClase, ctInterfaz, ctRegistro, ctAyudante]);
  if (Result <> nil) and (Result.Clase = ctRegistro) then
    Result := nil;
end;

function UbicacionDeLsp(AResult: TJSONValue; out AUri: string;
  out ALinea, ACol: Integer): Boolean;
var
  Obj, Rng, St: TJSONValue;
begin
  AUri := '';
  ALinea := -1;
  ACol := 0;
  Result := False;
  Obj := AResult;
  if Obj is TJSONArray then
  begin
    if TJSONArray(Obj).Count = 0 then
      Exit;
    Obj := TJSONArray(Obj).Items[0];
  end;
  if not (Obj is TJSONObject) then
    Exit;
  if not TJSONObject(Obj).TryGetValue<string>('uri', AUri) then
    TJSONObject(Obj).TryGetValue<string>('targetUri', AUri);
  Rng := TJSONObject(Obj).GetValue('range');
  if Rng = nil then
    Rng := TJSONObject(Obj).GetValue('targetSelectionRange');
  if Rng = nil then
    Rng := TJSONObject(Obj).GetValue('targetRange');
  if Rng is TJSONObject then
  begin
    St := TJSONObject(Rng).GetValue('start');
    if St is TJSONObject then
    begin
      TJSONObject(St).TryGetValue<Integer>('line', ALinea);
      TJSONObject(St).TryGetValue<Integer>('character', ACol);
    end;
  end;
  if (AUri = '') or (ALinea < 0) then
    Exit;
  // en la forma que se compara (UriCanonica): la declaracion de un proyecto
  // bajo una carpeta con enye salia homonima de si misma (1.18.1)
  AUri := TLspClient.UriCanonica(AUri);
  Result := True;
end;

function UriSinCarpeta(const AUri: string): Boolean;
begin
  Result := (AUri <> '') and not EsRutaAbsoluta(TLspClient.UriToPath(AUri));
end;

// la respuesta entera: su result, por EL lector (UbicacionDeLsp)
function DefinitionLocation(AResp: TJSONObject; out AUri: string;
  out ALine: Integer): Boolean;
var
  Col: Integer;
begin
  Result := UbicacionDeLsp(AResp.GetValue('result'), AUri, ALine, Col);
end;

{ Si la linea ALinea de AVista (la vista del CODIGO de un fichero, ALeida si se
  dejo leer) nombra AIdent. Lo que no se deja leer cuenta como que si: no se
  corrige lo que dijo el motor. La vista la lee una vez quien pregunta
  (DefinicionCorregida): este y CabeceraQueContiene leian el fichero cada uno, hasta
  tres veces por candidato (P9 del revisor del paisaje de la 1.35). }
function LineaNombra(const AVista: TArray<string>; ALeida: Boolean; ALinea: Integer;
  const AIdent: string): Boolean;
begin
  Result := True;
  if ALeida and (ALinea >= 0) and (ALinea < Length(AVista)) then
    Result := ColumnaDelNombrado(AVista[ALinea], AIdent) >= 0;
end;

function RangoDeNombre(ALinea, ACol: Integer; const AIdent: string): TJSONObject;

  function Posicion(AColumna: Integer): TJSONObject;
  begin
    Result := TJSONObject.Create;
    Result.AddPair('line', TJSONNumber.Create(ALinea));
    Result.AddPair('character', TJSONNumber.Create(AColumna));
  end;

begin
  Result := TJSONObject.Create;
  Result.AddPair('start', Posicion(ACol));
  Result.AddPair('end', Posicion(ACol + Length(AIdent)));
end;

function RespuestaEn(const AUri: string; ALinea, ACol: Integer; const AIdent: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  var Lugar := TJSONObject.Create;
  Result.AddPair('result', Lugar);
  Lugar.AddPair('uri', AUri);
  Lugar.AddPair('range', RangoDeNombre(ALinea, ACol, AIdent));
end;

{ Si lo de ACol en ALinea se declara ahi por su FORMA: el nombre de un 'on E:' o de un 'for var I'. No hay a
  quien preguntarselo: el arbol del motor no los lleva, y su definition da el 'on E:' anterior o la rutina de
  alrededor. El lenguaje no deja escribir eso para otra cosa. Con sus dos puntos: el de 'on EMio do' es la CLASE, y
  se tomaba por una declaracion (revisor de la 1.38: regresion) }
function DeclaraSuForma(const ALinea: string; ACol: Integer): Boolean;
begin
  Result := (ACol >= 0) and (ACol < Length(ALinea)) and
    (TRegEx.IsMatch(ALinea.Substring(0, ACol), '(?i)' + PATRON_NO_IDENT_ANTES + 'for\s+var\s+$') or
    (TRegEx.IsMatch(ALinea.Substring(0, ACol), '(?i)' + PATRON_NO_IDENT_ANTES + 'on\s+$') and
    TRegEx.IsMatch(ALinea.Substring(ACol), '^' + PATRON_IDENT + '\s*:')));
end;

{ La linea del 'on AIdent:' cuyo manejador contiene (ALinea, ACol); -1 si no lo hay. Hacia arriba, saltando los
  bloques que ya se han cerrado, hasta la cabecera de la rutina. GRAMATICA PROPIA, declarada: el juez se equivoca. De
  un nombre usado en el segundo manejador de un except el motor da el del primero, y su arbol no los lleva (52 de los
  903 'on X:' de este servidor son un segundo con el mismo nombre; medido el 24-dic-2026). }
function ManejadorQueContiene(const AVista: TArray<string>; ALinea, ACol: Integer; const AIdent: string): Integer;
begin
  Result := -1;
  if ALinea > High(AVista) then
    Exit;
  var Patron := TRegEx.Create('(?i)' + PATRON_NO_IDENT_ANTES + '(?:on\s+' + TRegEx.Escape(AIdent) + '\s*:|(?:end|begin|try|case|asm)' +
    PATRON_NO_IDENT_DESPUES + ')');
  var Cerrados := 0;
  for var L := ALinea downto 0 do
  begin
    var Hallados := Patron.Matches((if L = ALinea then AVista[L].Substring(0, ACol) else AVista[L]));
    for var K := Hallados.Count - 1 downto 0 do
      if SameText(Hallados[K].Value, 'end') then
        Inc(Cerrados)
      else if Hallados[K].Value.EndsWith(':') then
      begin
        if Cerrados = 0 then
          Exit(L);
      end
      else if Cerrados > 0 then
        Dec(Cerrados);
    if ColumnaDelNombreDeRutina(AVista[L]) >= 0 then
      Exit;
  end;
end;

{ La cabecera de rutina cuya lista de parametros sigue abierta al empezar la linea ALinea
  (una cabecera partida en varias): su linea, o -1. Hacia arriba hasta la primera cabecera,
  y desde ella hacia abajo con SUS parentesis: sumados con los de en medio, una llamada
  partida del cuerpo ('Pon(A,' + 'B);') pasaba por la cabecera de su rutina. }
function CabeceraPartida(const AVista: TArray<string>; ALinea: Integer): Integer;
const
  TOPE_DE_CABECERA = 60; // las lineas que se miran hacia arriba
begin
  Result := -1;
  if (ALinea < 1) or (ALinea >= Length(AVista)) then
    Exit;
  var K := ALinea - 1;
  while (K >= 0) and (K >= ALinea - TOPE_DE_CABECERA) and (ColumnaDelNombreDeRutina(AVista[K]) < 0) do
    Dec(K);
  if (K < 0) or (K < ALinea - TOPE_DE_CABECERA) then
    Exit;
  var Abiertos := 0;
  for var L := K to ALinea - 1 do
  begin
    Abiertos := Abiertos + AVista[L].CountChar('(') - AVista[L].CountChar(')');
    if Abiertos <= 0 then
      Exit;
  end;
  Result := K;
end;

{ Donde nombra AIdent la lista de parametros de la cabecera que empieza en ACabecera, este en esa
  linea o en las de debajo; False si no lo nombra }
function ParametroEnCabecera(const AVista: TArray<string>; ACabecera: Integer; const AIdent: string;
  out ALinea, ACol: Integer): Boolean;
begin
  Result := False;
  ALinea := ACabecera;
  ACol := -1;
  if (ACabecera < 0) or (ACabecera >= Length(AVista)) or (ColumnaDelNombreDeRutina(AVista[ACabecera]) < 0) then
    Exit;
  var Desde := AVista[ACabecera].IndexOf('(', ColumnaDelNombreDeRutina(AVista[ACabecera]));
  if Desde < 0 then
    Exit;
  while (ALinea < Length(AVista)) and ((ALinea = ACabecera) or (CabeceraPartida(AVista, ALinea) = ACabecera)) do
  begin
    var M := TRegEx.Match(AVista[ALinea].Substring(Desde), PatronIdentEntero(AIdent), [roIgnoreCase]);
    if M.Success then
    begin
      ACol := M.Index - 1 + Desde;
      Exit(True);
    end;
    Desde := 0;
    Inc(ALinea);
  end;
end;

{ La cabecera de la rutina AIdent si la linea ALinea cae DENTRO de sus parentesis:
  su linea, y en ACol donde empieza el nombre; -1 si no. De una llamada a una
  rutina con la cabecera en varias lineas, el motor contesta una linea interior
  (medido el 31-oct-2026: la de A en 'procedure Larga(X: Integer;' + 'A: Integer);',
  columna 2; en este repo y en test_capacidades_125), que no la nombra (V224 de la 1.25). }
function CabeceraQueContiene(const AVista: TArray<string>; ALeida: Boolean; ALinea: Integer;
  const AIdent: string; out ACol: Integer): Integer;
begin
  Result := (if ALeida then CabeceraPartida(AVista, ALinea) else -1);
  ACol := (if Result >= 0 then ColumnaDelNombrado(AVista[Result], AIdent) else -1);
  if ACol < 0 then
    Result := -1;
end;

{ Si el nombre de una rutina como lo da el motor en su documentSymbol ('Calc(A, Nivel: Integer; B: Integer): Integer',
  'TP.Pon(const Nivel: Integer)') declara entre sus parametros a AIdent. Lo de delante de cada ':' de su lista, sin
  const/var/out/constref, partido por comas. }
function NombraParametro(const ANombre, AIdent: string): Boolean;
begin
  Result := False;
  var Ini := ANombre.IndexOf('(');
  if Ini < 0 then
    Exit;
  var Prof := 0;
  var Fin := -1;
  for var I := Ini to ANombre.Length - 1 do
  begin
    if ANombre.Chars[I] = '(' then
      Inc(Prof)
    else if ANombre.Chars[I] = ')' then
    begin
      Dec(Prof);
      if Prof = 0 then
      begin
        Fin := I;
        Break;
      end;
    end;
  end;
  if Fin < 0 then
    Exit;
  for var Grupo in ANombre.Substring(Ini + 1, Fin - Ini - 1).Split([';']) do
  begin
    var Nombres := Grupo;
    if Nombres.IndexOf(':') >= 0 then
      Nombres := Nombres.Substring(0, Nombres.IndexOf(':'));
    for var Nombre in Nombres.Split([',']) do
    begin
      var N := Nombre.Trim;
      for var Modo in ['const ', 'var ', 'out ', 'constref '] do
        if N.StartsWith(Modo, True) then
          N := N.Substring(Length(Modo)).Trim;
      if SameText(N, AIdent) then
        Exit(True);
    end;
  end;
end;

{ ...y la de un PARAMETRO en la cabecera de su rutina: un nodo del arbol de documentSymbol del motor que empieza en
  ALinea y lleva AIdent entre los parametros de su nombre (NombraParametro), a cualquier profundidad. Sobre ese nombre
  el motor contesta a veces el campo de la clase que se llama igual (medido el 23-dic-2026 con definition y hover, un
  campo private: "var TP.Nivel"), y references daba la cabecera por un uso del campo (Haiku sobre la r5 de la 1.38);
  con uno public no contestaba nada. Un parametro se declara ahi: su definicion es esa. }
function DeclaraUnParametro(ASimbolos: TJSONValue; ALinea: Integer; const AIdent: string;
  out ADeclaracion: Boolean): Boolean;
var
  V, Rango: TJSONValue;
  N: TJSONObject;
begin
  Result := False;
  ADeclaracion := False;
  if not (ASimbolos is TJSONArray) then
    Exit;
  for V in TJSONArray(ASimbolos) do
    if V is TJSONObject then
    begin
      N := TJSONObject(V);
      Rango := N.GetValue('range');
      if (Rango <> nil) and (Rango.GetValue<Integer>('start.line', -1) = ALinea) and
         NombraParametro(N.GetValue<string>('name', ''), AIdent) then
      begin
        // la cabecera de una DECLARACION (el interface, la clase, un forward): lo dice el motor en su detail
        ADeclaracion := SameText(N.GetValue<string>('detail', ''), 'declaration');
        Exit(True);
      end;
      if DeclaraUnParametro(SymChildren(N), ALinea, AIdent, ADeclaracion) then
        Exit(True);
    end;
end;

{ El identificador de un nodo del arbol del motor, que da '&Type: Integer' de un campo que se llama Type: sin el '&', la
  declaracion de uno asi no se encontraba (en la 1.37.0 si; 26-dic-2026, medido) }
function NombreDelNodo(ANodo: TJSONObject): string;
begin
  Result := IdentifierAt(ANodo.GetValue<string>('name', '').TrimLeft(['&']), 0);
end;

{ Si el arbol de documentSymbol del motor (ASimbolos, su result) declara AIdent en
  ALinea, a cualquier profundidad: un nodo que se llama asi y empieza en esa linea y en
  ACol, o en otra columna si es la primera vez que la linea lo nombra (AEsElPrimero: de
  una clase da donde acaba la palabra class). Un campo, una variable, un tipo, una
  propiedad; no una rutina, que tiene su regla y su gemelo, salvo el metodo de una INTERFAZ (ADeInterfaz: los hijos de
  una), que no se declara en ningun otro sitio. Solo miraba los campos
  (V181 de la 1.23.1). }
function DeclaraElArbol(ASimbolos: TJSONValue; ALinea, ACol: Integer; const AIdent: string;
  AEsElPrimero: Boolean; ADeInterfaz: Boolean = False): Boolean;
const
  CLASE_INTERFAZ = 11; // SymbolKind.Interface
var
  V, Rango: TJSONValue;
  N: TJSONObject;
begin
  Result := False;
  if not (ASimbolos is TJSONArray) then
    Exit;
  for V in TJSONArray(ASimbolos) do
    if V is TJSONObject then
    begin
      N := TJSONObject(V);
      Rango := N.GetValue('selectionRange');
      if Rango = nil then
        Rango := N.GetValue('range');
      if (ADeInterfaz or not (N.GetValue<Integer>('kind', 0) in SYMBOL_KINDS_DE_RUTINA_O_UNIDAD)) and (Rango <> nil) and
         (Rango.GetValue<Integer>('start.line', -1) = ALinea) and
         (AEsElPrimero or (Rango.GetValue<Integer>('start.character', -1) = ACol)) and
         MismoIdentificador(NombreDelNodo(N), AIdent) then
        Exit(True);
      if DeclaraElArbol(SymChildren(N), ALinea, ACol, AIdent, AEsElPrimero, N.GetValue<Integer>('kind', 0) = CLASE_INTERFAZ) then
        Exit(True);
    end;
end;

{ El nombre de una clase generica como lo comparan el arbol del motor y su hover: con sus parametros, sin blancos ni
  restricciones ('TLista<T: class>' es TLista<T>) }
function GenericaSinAdornos(const ANombre: string): string;
begin
  Result := SinMayusculas(TRegEx.Replace(TRegEx.Replace(ANombre, ':[^,;>]*', ''), '\s+', '').Replace(';', ','));
end;

{ Donde declara el arbol del motor al miembro AIdent de la clase (o record) AClase (GenericaSinAdornos; con las que la
  contienen: TLista<T>.TNodo), a cualquier profundidad. ARuta: los nodos por los que se ha bajado.
  ACuantos: en cuantas clases de ese nombre lo hay; con mas de una no se sabe cual es }
procedure MiembroEnElArbol(ASimbolos: TJSONValue; const ARuta, AClase, AIdent: string; var ACuantos, ALinea, ACol: Integer);
begin
  if not (ASimbolos is TJSONArray) then
    Exit;
  for var V in TJSONArray(ASimbolos) do
  begin
    if not (V is TJSONObject) then
      Continue;
    var Hijos := SymChildren(TJSONObject(V));
    var Ruta := ARuta + '.' + GenericaSinAdornos(TJSONObject(V).GetValue<string>('name', ''));
    if (Hijos <> nil) and Ruta.EndsWith('.' + AClase) then
      for var H in Hijos do
        if (H is TJSONObject) and
           not (TJSONObject(H).GetValue<Integer>('kind', 0) in SYMBOL_KINDS_DE_RUTINA_O_UNIDAD) and
           MismoIdentificador(NombreDelNodo(TJSONObject(H)), AIdent) then
        begin
          Inc(ACuantos);
          ALinea := H.GetValue<Integer>('selectionRange.start.line', -1);
          ACol := H.GetValue<Integer>('selectionRange.start.character', -1);
        end;
    MiembroEnElArbol(Hijos, Ruta, AClase, AIdent, ACuantos, ALinea, ACol);
  end;
end;

{ La vista del CODIGO de un fichero, y el arbol de simbolos del motor, una vez por llamada: preguntados por cada
  aparicion de un nombre que no se resuelve, 4,6 s en una unidad de 9.000 lineas (revisor de la 1.38; 0,07 en la
  1.37). VistaDelCodigo lanza si no se deja leer; el arbol es de quien lo pide, y nil si el motor no lo da }
function VistaDelCodigo(const APath: string): TArray<string>;
begin
  var Clave := ClaveDeRuta(APath);
  if RecordadoEnLaLlamada(CAJON_VISTAS, Clave, Result) then
    Exit;
  Result := LineasDelTexto(TLspClient.LoadSourceCode(APath));
  RecuerdaEnLaLlamada(CAJON_VISTAS, Clave, Result);
end;

function LaDeclaraEnLinea(const APath: string; ALinea: Integer; const AIdent: string): Boolean;
begin
  var Vista: TArray<string>;
  try
    Vista := VistaDelCodigo(APath);
  except
    Exit(False);
  end;
  Result := (ALinea >= 0) and (ALinea < Length(Vista)) and (ColumnaDelNombreDeRutina(Vista[ALinea]) < 0) and
    (CabeceraPartida(Vista, ALinea) < 0) and
    TRegEx.IsMatch(Vista[ALinea], '(?i)' + PATRON_NO_IDENT_ANTES + '(?:var|const)\s+(?:&?' + PATRON_IDENT + '\s*,\s*)*' +
      PatronIdentEntero(AIdent) + '\s*(?:[:=,]|in' + PATRON_NO_IDENT_DESPUES + ')');
end;

function ArbolDelMotor(AClient: TLspClient; const AUri: string): TJSONObject;
begin
  var Clave := IntToStr(NativeInt(AClient)) + '|' + AUri;
  var Texto: TArray<string>;
  if RecordadoEnLaLlamada(CAJON_ARBOLES, Clave, Texto) then
    Exit(if Length(Texto) > 0 then ObjetoJson(Texto[0]) else nil);
  Result := AClient.DocumentSymbols(AUri);
  Texto := nil;
  if Result <> nil then
    Texto := [Result.ToJSON];
  RecuerdaEnLaLlamada(CAJON_ARBOLES, Clave, Texto);
end;

{ El texto de hover en una posicion; '' si calla }
function LoQueDiceHover(AClient: TLspClient; const AUri: string; ALinea, ACol: Integer): string;
begin
  Result := '';
  var H := AClient.Hover(AUri, ALinea, ACol);
  try
    if H <> nil then
      Result := H.GetValue<string>('result.contents.value', '');
  finally
    H.Free;
  end;
end;

{ Si la declaracion que da el motor (la linea ALineaDe) se la INVENTA: un nombre que no encuentra (falta su unidad, o
  el motor no la ve y dcc si) lo da por declarado en su primer uso, y desde otros senala ese. En el fuente de un
  programa y tambien en una unidad: alli, cuando va dentro de un Writeln, un Inc, un SizeOf y otras del compilador (de
  una llamada normal calla). Lo dice el mismo: hover contesta 'var Duplica: <error>', y su arbol no lo lleva (el de
  una variable de verdad cuyo tipo no existe, si). Medido a pelo el 24-dic-2026. Creerselo dejaba un rename aplicado y
  el proyecto sin compilar (revisor de la 1.38: una const local y un Writeln). Se pregunta una vez por declaracion y
  llamada: todos los usos que la senalan son del mismo }
function LoInventaElMotor(AClient: TLspClient; const AUri: string; ALinea, ACol, ALineaDe: Integer;
  const AIdent: string): Boolean;
begin
  var Clave := Format('%d|%s|%d|%s', [NativeInt(AClient), AUri, ALineaDe, ClaveDeIdentificador(AIdent)]);
  var Sabido: TArray<string>;
  if RecordadoEnLaLlamada(CAJON_INVENTADAS, Clave, Sabido) then
    Exit(Length(Sabido) > 0);
  Result := LoQueDiceHover(AClient, AUri, ALinea, ACol).Contains(': <error>');
  if Result then
  begin
    var Simbolos := ArbolDelMotor(AClient, AUri);
    try
      Result := (Simbolos = nil) or not DeclaraElArbol(Simbolos.GetValue('result'), ALineaDe, -1, AIdent, True);
    finally
      Simbolos.Free;
    end;
  end;
  Sabido := nil;
  if Result then
    Sabido := [AIdent];
  RecuerdaEnLaLlamada(CAJON_INVENTADAS, Clave, Sabido);
end;

{ Una respuesta de definition sin sitio }
function SinSitio: TJSONObject;
begin
  Result := TJSONObject.Create.AddPair('result', TJSONNull.Create);
end;

{ El campo de una clase GENERICA usado dentro de ella: definition calla y hover lo conoce ('var TLista<T>.FItem: T').
  Hover dice la clase y no donde; el arbol del motor, donde (ASimbolos, el de ESTA unidad). Medido el 24-dic-2026 con
  el motor a pelo: de 1.420 posiciones, hover sabe algo que definition calla en 13, y son estas, el de una instancia y
  el parametro de tipo de un metodo. La clase, por su nombre ENTERO, con sus parametros: por el corto, el Key de un
  TPair<K,V> de la RTL era el de un TPair de la unidad, y el rename de uno cambiaba el otro (revisor de la 1.38). El
  de una instancia ('TLista<System.Integer>.FItem') no se sabe de que clase es: se queda sin decir }
function MiembroSegunHover(AClient: TLspClient; const AUri: string; ALinea, ACol: Integer; const AIdent: string;
  ASimbolos: TJSONValue; out ALineaDe, AColDe: Integer): Boolean;
begin
  Result := False;
  ALineaDe := -1;
  AColDe := -1;
  var M := TRegEx.Match(LoQueDiceHover(AClient, AUri, ALinea, ACol), '(?im)^\S+[ \t]+(\S.*)\.' + TRegEx.Escape(AIdent) +
    PATRON_NO_IDENT_DESPUES);
  if not M.Success or not M.Groups[1].Value.Contains('<') then
    Exit;
  var Cuantos := 0;
  MiembroEnElArbol(ASimbolos, '', GenericaSinAdornos(M.Groups[1].Value), AIdent, Cuantos, ALineaDe, AColDe);
  Result := (Cuantos = 1) and (ALineaDe >= 0) and (AColDe >= 0);
end;

function DefinicionCorregida(AResp: TJSONObject; const APath: string;
  ALine, ACharacter: Integer; const ALineText: string; AClient: TLspClient;
  AEsElAncla: Boolean): TJSONObject;
var
  Texto, Ident, Uri: string;
  Col, ColRutina, Linea, LineaCab: Integer;
  Vista: TArray<string>;
  Cabecera, Campo, Parametro, DeDeclaracion, Calla, PorSuForma, EsElPrimero: Boolean;
  VistaDestino: TArray<string>;
  DestinoPedido, DestinoLeido: Boolean;

  { La vista del CODIGO del fichero que contesto el motor (Uri), leida UNA vez para
    LineaNombra y CabeceraQueContiene (P9 de la 1.35) }
  procedure LeeElDestino;
  begin
    if DestinoPedido then
      Exit;
    DestinoPedido := True;
    try
      VistaDestino := VistaDelCodigo(TLspClient.UriToPath(Uri));
      DestinoLeido := True;
    except
      DestinoLeido := False;
    end;
  end;

  { La clase (o el record, o el ayudante) que nombra el cursor DELANTE del nombre de la
    rutina en su cabecera: la linea de su declaracion, y en AColClase donde empieza su
    nombre; -1 si no es eso. Por EL lector de clases y en esta unidad: Pascal implementa
    los metodos en la unidad que declara la clase }
  function ClaseDelCualificador(out AColClase: Integer): Integer;
  begin
    Result := -1;
    AColClase := 0;
    var Codigo := '';
    try
      Codigo := TLspClient.LoadSourceCode(APath);
    except
      Exit;
    end;
    var Lineas := LineasDelTexto(Codigo);
    if (ALine < 0) or (ALine > High(Lineas)) then
      Exit;
    // los niveles hasta el del cursor, sin sus genericos: TOuter.TInner
    var Hasta := TRegEx.Replace(Lineas[ALine].Substring(0, Col + Length(Ident)), PATRON_PARAMS_GENERICOS, '');
    Hasta := Hasta.Substring(Hasta.LastIndexOfAny([' ', #9]) + 1);
    var U := LeeFuentePascal(Codigo);
    try
      var T := U.Clase(Hasta, [ctClase, ctRegistro, ctAyudante]);
      // ...la de los parametros de tipo que lleva escritos (por EL patron de los de una cabecera): TPar y TPar<K, V>
      // son dos clases de la unidad, y por el nombre a secas salia la primera (revisor de la 1.38; la 1.37 daba
      // el metodo, tambien falso)
      var Escritos := 0;
      var Suyos := TRegEx.Match(Lineas[ALine].Substring(Col + Length(Ident)), '^' + PATRON_PARAMS_GENERICOS);
      if Suyos.Success then
        Escritos := Suyos.Value.CountChar(',') + 1;
      if (T <> nil) and (T.Aridad <> Escritos) then
        for var Otro in U.Tipos do
          if (Otro.Clase in [ctClase, ctRegistro, ctAyudante]) and (Otro.Aridad = Escritos) and
             MismoIdentificador(Otro.NombreCompleto, T.NombreCompleto) then
          begin
            T := Otro;
            Break;
          end;
      if (T = nil) or not MismoIdentificador(T.Nombre, Ident) or (T.Linea > High(Lineas)) then
        Exit;
      AColClase := ColumnaDelNombrado(Lineas[T.Linea], Ident);
      if AColClase >= 0 then
        Result := T.Linea;
    finally
      U.Free;
    end;
  end;

  { Detras del nombre que empieza en ACol, ':' (no ':=') o ',': la forma de
    una declaracion con su tipo. El filtro barato del campo: no juzga, decide
    si se le pregunta al juez (documentSymbol). }
  function SigueUnTipo(const ALinea: string): Boolean;
  var
    K: Integer;
  begin
    K := Col + Length(Ident) + 1;
    while (K <= Length(ALinea)) and CharInSet(ALinea[K], [' ', #9]) do
      Inc(K);
    Result := (K <= Length(ALinea)) and ((ALinea[K] = ',') or
      ((ALinea[K] = ':') and ((K = Length(ALinea)) or (ALinea[K + 1] <> '='))));
  end;

begin
  Result := AResp;
  if AResp = nil then
    Exit;
  DestinoPedido := False;
  DestinoLeido := False;
  PorSuForma := False;
  EsElPrimero := False;
  Texto := ALineText;
  if Texto = '' then
  begin
    try
      Vista := LineasDelTexto(TLspClient.LoadSourceText(APath));
    except
      Exit;
    end;
    if (ALine < 0) or (ALine > High(Vista)) then
      Exit;
    Texto := Vista[ALine];
  end;
  // lo barato primero, en cada candidato y sobre la linea tal cual: que
  // parezca una cabecera de rutina y el caracter caiga en su nombre (la
  // anidada), o la declaracion de un campo que el motor no resuelve a si
  // misma (V181)
  Ident := IdentifierAt(Texto, ACharacter, Col);
  if Ident = '' then
    Exit;
  // una linea de dentro de una cabecera en varias lineas: la cabecera (V224)
  if DefinitionLocation(AResp, Uri, Linea) and MotorPuedeEnsenar(TLspClient.UriToPath(Uri)) then
    LeeElDestino;
  // (tambien en la linea del cursor: 'Writeln(Resta(1, 2), Resta(3, 4))', con el segundo)
  // ...salvo que la linea que da SEA su declaracion por su forma - la cabecera de una rutina con ese nombre, un
  // 'on E:' o un 'for var' -: lo que el motor se inventa lo pone en un USO. Con un tipo que no resuelve (codigo que
  // aun no compila) hover dice '<error>' tambien de una declaracion de verdad, y definition dejo de contestar desde
  // sus usos (rev6 de la 1.38, medido contra lo de antes: una rutina con un parametro o un resultado de un tipo que
  // falta, y un 'on E:' de una clase que falta)
  var LaDeclaraPorSuForma := DestinoPedido and DestinoLeido and (Linea >= 0) and (Linea < Length(VistaDestino)) and
    (ColumnaDelNombrado(VistaDestino[Linea], Ident) >= 0) and
    ((ColumnaDelNombreDeRutina(VistaDestino[Linea]) = ColumnaDelNombrado(VistaDestino[Linea], Ident)) or
     DeclaraSuForma(VistaDestino[Linea], ColumnaDelNombrado(VistaDestino[Linea], Ident)));
  if DestinoPedido and (AClient <> nil) and not LaDeclaraPorSuForma and
     SameFileName(TLspClient.UriToPath(Uri), TPath.GetFullPath(APath)) and
     LoInventaElMotor(AClient, Uri, ALine, Col + 1, Linea, Ident) then
  begin
    AResp.Free;
    Exit(SinSitio);
  end;
  if DestinoPedido and not LineaNombra(VistaDestino, DestinoLeido, Linea, Ident) then
  begin
    var ColDeCabecera: Integer;
    var DeCabecera := CabeceraQueContiene(VistaDestino, DestinoLeido, Linea, Ident, ColDeCabecera);
    if DeCabecera >= 0 then
    begin
      Result := RespuestaEn(Uri, DeCabecera, ColDeCabecera, Ident);
      AResp.Free;
      Exit;
    end;
  end;
  // un nombre de 'on E:' usado en su manejador: el del suyo, no el del primero del except
  if DestinoPedido and DestinoLeido and (Linea >= 0) and (Linea < Length(VistaDestino)) and
     DeclaraSuForma(VistaDestino[Linea], ColumnaDelNombrado(VistaDestino[Linea], Ident)) and
     SameFileName(TLspClient.UriToPath(Uri), TPath.GetFullPath(APath)) and not DeclaraSuForma(Texto, Col) then
  begin
    var DelSuyo := ManejadorQueContiene(VistaDestino, ALine, Col, Ident);
    if (DelSuyo >= 0) and (DelSuyo <> Linea) then
    begin
      Result := RespuestaEn(Uri, DelSuyo, ColumnaDelNombrado(VistaDestino[DelSuyo], Ident), Ident);
      AResp.Free;
      Exit;
    end;
  end;
  ColRutina := ColumnaDelNombreDeRutina(Texto);
  if AEsElAncla and (Col < ColRutina) then
  begin
    var ColClase: Integer;
    var LaClase := ClaseDelCualificador(ColClase);
    if LaClase >= 0 then
    begin
      Result := RespuestaEn(TLspClient.PathToUri(TPath.GetFullPath(APath)), LaClase, ColClase, Ident);
      AResp.Free;
      Exit;
    end;
  end;
  // sobre su nombre: el identificador del cursor EMPIEZA donde el nombre. Con la longitud del del cursor, un
  // parametro largo tras un nombre corto ('procedure Pon(Saldo') caia dentro y pasaba por el nombre (la r6 de la 1.38)
  Cabecera := (ColRutina >= 0) and (Col = ColRutina);
  // ...o un parametro en la cabecera de su rutina, detras de su nombre: un nombre con su tipo, como el campo
  Parametro := not Cabecera and (AClient <> nil) and (ColRutina >= 0) and (ACharacter > ColRutina) and
    SigueUnTipo(Texto);
  // ...o cualquier otra declaracion: por la forma de su linea, o sin respuesta
  Calla := not DefinitionLocation(AResp, Uri, Linea);
  Campo := not Cabecera and not Parametro and (AClient <> nil) and
    (Calla or SigueUnTipo(Texto) or DeclaraSuForma(Texto, Col)) and
    (Calla or (Linea <> ALine) or
     not SameFileName(TLspClient.UriToPath(Uri), TPath.GetFullPath(APath)));
  if not Cabecera and not Campo and not Parametro then
    Exit;
  // ...que lo sea en la vista del CODIGO (no una linea de un comentario largo)
  try
    Vista := VistaDelCodigo(APath);
  except
    Exit;
  end;
  if (ALine < 0) or (ALine > High(Vista)) then
    Exit;
  LineaCab := ALine;
  if Cabecera then
    Cabecera := ColumnaDelNombreDeRutina(Vista[ALine]) = ColRutina
  else if Parametro then
    Parametro := (ColumnaDelNombreDeRutina(Vista[ALine]) = ColRutina) and SigueUnTipo(Vista[ALine])
  else
  begin
    // (en el codigo: el nombre dentro de un comentario o de una cadena no declara nada)
    Campo := MismoIdentificador(IdentifierAt(Vista[ALine], Col), Ident);
    PorSuForma := Campo and DeclaraSuForma(Vista[ALine], Col);
    EsElPrimero := ColumnaDelNombrado(Vista[ALine], Ident) = Col;
    // un parametro en otra linea de una cabecera partida
    if Campo and SigueUnTipo(Vista[ALine]) and (CabeceraPartida(Vista, ALine) >= 0) then
    begin
      LineaCab := CabeceraPartida(Vista, ALine);
      Parametro := True;
      Campo := False;
    end;
  end;
  if Cabecera then
  begin
    // ...y que la linea que contesta el motor no lo nombre. Lo que el motor no
    // puede ensenar no se lee para saberlo (EL juez de LSP-038): se queda como
    // vino y la negativa de quien llama lo dice
    if not DefinitionLocation(AResp, Uri, Linea) or
       not MotorPuedeEnsenar(TLspClient.UriToPath(Uri)) then
      Exit;
    LeeElDestino;
    if LineaNombra(VistaDestino, DestinoLeido, Linea, Ident) then
      Exit;
    Col := ColRutina;
  end
  else if Campo and PorSuForma then
  begin
    // se declara ahi: no hay mas que preguntar
  end
  else if Campo or Parametro then
  begin
    // EL juez: el arbol de simbolos del motor dice si esa posicion declara ese
    // nombre, o si la rutina que empieza en esa linea tiene un parametro que se
    // llama asi; si no contesta, nada se corrige
    try
      var Simbolos := ArbolDelMotor(AClient, TLspClient.PathToUri(TPath.GetFullPath(APath)));
      try
        if (Simbolos <> nil) and Campo and
           not DeclaraElArbol(Simbolos.GetValue('result'), ALine, Col, Ident, EsElPrimero) then
        begin
          var LineaDe, ColDe: Integer;
          if Calla and MiembroSegunHover(AClient, TLspClient.PathToUri(TPath.GetFullPath(APath)), ALine, Col + 1,
             Ident, Simbolos.GetValue('result'), LineaDe, ColDe) then
          begin
            Result := RespuestaEn(TLspClient.PathToUri(TPath.GetFullPath(APath)), LineaDe, ColDe, Ident);
            AResp.Free;
          end;
          Exit;
        end;
        if (Simbolos = nil) or
           (Parametro and not DeclaraUnParametro(Simbolos.GetValue('result'), LineaCab, Ident, DeDeclaracion)) then
          Exit;
      finally
        Simbolos.Free;
      end;
    except
      Exit;
    end;
  end
  else
    Exit;
  // el parametro de una DECLARACION es el de su implementacion, donde el cuerpo lo usa: la que el motor da del
  // nombre de la rutina, y en esa cabecera el parametro de ese nombre. Desde el interface, references daba sus
  // usos por otros (la r7 de la 1.38). Si el motor no la da o el parametro no esta en ella, la declaracion
  if Parametro and DeDeclaracion then
  begin
    var Imp := AClient.Definition(TLspClient.PathToUri(TPath.GetFullPath(APath)), LineaCab,
      ColumnaDelNombreDeRutina(Vista[LineaCab]) + 1);
    try
      var UriImp: string;
      var LineaImp, LineaDelParametro, ColDelParametro: Integer;
      if DefinitionLocation(Imp, UriImp, LineaImp) and (LineaImp <> LineaCab) and
         SameFileName(TLspClient.UriToPath(UriImp), TPath.GetFullPath(APath)) and
         ParametroEnCabecera(Vista, LineaImp, Ident, LineaDelParametro, ColDelParametro) then
      begin
        Result := RespuestaEn(UriImp, LineaDelParametro, ColDelParametro, Ident);
        AResp.Free;
        Exit;
      end;
    finally
      Imp.Free;
    end;
  end;
  Result := RespuestaEn(TLspClient.PathToUri(TPath.GetFullPath(APath)), ALine, Col, Ident);
  AResp.Free;
end;

function DefinicionDeLoPreguntado(AClient: TLspClient; const APath: string;
  ALine, ACharacter: Integer; out APendiente: Boolean): TJSONObject;
const
  TOPE_DE_APARICIONES = 40; // desde cuantas otras se pregunta: a unos 10 ms cada una
  // ...y en cuantas puede CALLAR el motor antes de dejarlo: el que calla en varias apariciones de un nombre no lo
  // conoce (uno sin declarar, una unidad sin proyecto), y ninguna va a senalar nada. Medido el 24-dic-2026 en la
  // matriz del motor y el banco del rename: de 105 declaraciones que otra aparicion senala, 92 sin ninguna callada
  // antes y 13 con una; nunca dos. Sin este tope, un nombre asi que sale mucho costaba las 40 preguntas en cada
  // llamada: 1,8 s en una unidad de 12.000 lineas (0,09 en la 1.37; revisores de la 1.38)
  TOPE_DE_CALLADAS = 3;
var
  Ruta, EstaUri, Ident: string;
  Vista: TArray<string>;
  Col: Integer;

  function EsDeAqui(const AUri: string): Boolean;
  begin
    Result := SameFileName(TLspClient.UriToPath(AUri), Ruta);
  end;

  { Lo que se devuelve tal cual: la linea nombra lo preguntado, o es de otro fichero (lo de fuera
    lo niega quien llama; un nombre del compilador da System.pas, y lo dice una nota) }
  function Vale(AResp: TJSONObject): Boolean;
  begin
    var Uri: string;
    var Linea: Integer;
    Result := DefinitionLocation(AResp, Uri, Linea) and
      (not EsDeAqui(Uri) or LineaNombra(Vista, True, Linea, Ident));
  end;

  { Lo da en OTRO fichero de los nuestros - los que un agente puede estar editando - que se deja leer, y esa
    linea no nombra lo preguntado. ADestino, cual }
  function DeOtroQueNoLoNombra(AResp: TJSONObject; out ADestino: string): Boolean;
  begin
    ADestino := '';
    var Uri: string;
    var Linea: Integer;
    if not DefinitionLocation(AResp, Uri, Linea) or EsDeAqui(Uri) then
      Exit(False);
    ADestino := TLspClient.UriToPath(Uri);
    if not EsNuestro(ADestino) then
      Exit(False);
    try
      RecuerdaEnLaLlamada(CAJON_SELLOS, ClaveDeRuta(ADestino), [DiskStamp(ADestino)]);
      // (leida AHORA, y desde aqui es la vista de esta llamada: la de antes puede ser de otro texto)
      var VistaDeAhora := LineasDelTexto(TLspClient.LoadSourceCode(ADestino));
      RecuerdaEnLaLlamada(CAJON_VISTAS, ClaveDeRuta(ADestino), VistaDeAhora);
      Result := not LineaNombra(VistaDeAhora, True, Linea, Ident);
    except
      Result := False; // no se deja leer: no se corrige lo que dijo el motor
    end;
  end;

  { Si preguntado desde otra aparicion del mismo nombre el motor senala la linea del cursor: las de debajo
    primero, que es donde se usa lo que se declara }
  function LaSenalaOtra: Boolean;
  var
    Preguntadas, Calladas: Integer;
    Parar: Boolean; // un tope alcanzado: no se pregunta mas

    // la aparicion de la linea L en AIndice (1-based): si el motor, preguntado ahi, senala la linea del cursor
    function Senala(L, AIndice: Integer): Boolean;
    begin
      Result := False;
      Inc(Preguntadas);
      if Preguntadas > TOPE_DE_APARICIONES then
      begin
        Parar := True;
        Exit;
      end;
      // (la que calla no senala nada, y corregirla cuesta)
      var Cruda := AClient.Definition(EstaUri, L, AIndice);
      var UriCruda: string;
      var LineaCruda: Integer;
      if not DefinitionLocation(Cruda, UriCruda, LineaCruda) then
      begin
        Cruda.Free;
        Inc(Calladas);
        Parar := Calladas >= TOPE_DE_CALLADAS;
        Exit;
      end;
      var Resp := DefinicionCorregida(Cruda, Ruta, L, AIndice - 1, Vista[L], AClient, True);
      try
        var Uri: string;
        var Linea: Integer;
        Result := (Resp <> nil) and DefinitionLocation(Resp, Uri, Linea) and (Linea = ALine) and EsDeAqui(Uri);
      finally
        Resp.Free;
      end;
    end;

  begin
    Result := False;
    // solo la declaracion se senala: en 'var A := 1; Pon(A)' el segundo es un uso
    if ColumnaDelNombrado(Vista[ALine], Ident) <> Col then
      Exit;
    Preguntadas := 0;
    Calladas := 0;
    Parar := False;
    // las apariciones, en dos tandas: primero los USOS y luego lo que su linea DECLARA con ese nombre. Otra
    // declaracion del mismo nombre - el metodo de otra interfaz, la propiedad de otra clase de la unidad - calla, y
    // con tres delante el tope de calladas cortaba antes de llegar al uso que senala a esta: definition, references
    // y rename desde la declaracion contestaban LSP-003 con tres tocayos declarados detras, y antes del tope
    // contestaban (rev6 de la 1.38, medido contra lo de antes: cinco interfaces con el mismo metodo).
    // Los usos se preguntan SEGUN SE RECORRE, y las declaraciones se apartan para despues: se recogian todas las
    // apariciones de la unidad, en dos recorridos y con cuatro patrones compilados en cada linea, antes de preguntar
    // la primera, y el uso que la senala suele estar justo debajo (segunda pasada de revisores de la 1.38, medido:
    // de 0,03-0,09 s a 4,5-4,9 s en una unidad de 4.024 lineas donde el nombre sale como trozo de otros). Las mismas
    // preguntas, en el mismo orden
    var Entero := TRegEx.Create(PatronIdentEntero(Ident), [roIgnoreCase]);
    var AntesDeDeclarar := TRegEx.Create('(?i)^\s*((class\s+)?(const|var)|threadvar|type)?\s*$');
    var TrasDeclarar := TRegEx.Create('^\s*(:(?!=)|=|,)');
    var DeclaranLinea: TArray<Integer> := nil;  // de cada aparicion que declara, su linea...
    var DeclaranIndice: TArray<Integer> := nil; // ...y su indice (1-based) en ella
    for var K := 1 to High(Vista) do
    begin
      var LK := (ALine + K) mod Length(Vista);
      if not ContainsText(Vista[LK], Ident) then
        Continue;
      var Apariciones := Entero.Matches(Vista[LK]);
      if Apariciones.Count = 0 then
        Continue;
      // lo que la linea declara con ese nombre, por su forma: el de la cabecera de una rutina o de una propiedad
      // (EL patron de Lsp.Pascal), o lo primero de la linea - tras su const, var o type, si lo lleva - seguido de
      // dos puntos, de un igual o de una coma: un campo, una constante, una variable. Solo ORDENA las preguntas:
      // no decide nada
      var DeCabecera := ColumnaDelNombreDeRutina(Vista[LK]);
      for var MK in Apariciones do
        if (MK.Index - 1 = DeCabecera) or
           (AntesDeDeclarar.IsMatch(Vista[LK].Substring(0, MK.Index - 1)) and
            TrasDeclarar.IsMatch(Vista[LK].Substring(MK.Index - 1 + MK.Length))) then
        begin
          DeclaranLinea := DeclaranLinea + [LK];
          DeclaranIndice := DeclaranIndice + [MK.Index];
        end
        else if Senala(LK, MK.Index) then
          Exit(True)
        else if Parar then
          Exit;
    end;
    for var N := 0 to High(DeclaranLinea) do
      if Senala(DeclaranLinea[N], DeclaranIndice[N]) then
        Exit(True)
      else if Parar then
        Exit;
  end;

  { Lo del cursor se declara ahi segun el arbol del motor: una propiedad o el metodo de una interfaz que su unidad no usa.
    El motor calla en su declaracion y no hay otra aparicion que la senale; el mismo la da en su arbol, con su sitio.
    Se contestaba que ahi no hay ningun simbolo en la posicion que acababa de dar delphi_symbols (revisor del
    25-dic-2026, y la prueba en vivo de la candidata: la primera propiedad que se renombro desde su clase) }
  function LaDeclaraElArbol: Boolean;
  begin
    Result := False;
    var Simbolos := ArbolDelMotor(AClient, EstaUri);
    try
      if Simbolos <> nil then
        Result := DeclaraElArbol(Simbolos.GetValue('result'), ALine, Col, Ident, False);
    finally
      Simbolos.Free;
    end;
  end;

  function AquiMismo(AResp: TJSONObject): TJSONObject;
  begin
    AResp.Free;
    Result := RespuestaEn(EstaUri, ALine, Col, Ident);
  end;

  { Contesto, y no es eso: la rutina que lo contiene (de Result da su 'var'). Sin sitio }
  function SinLoQueNoEs(AResp: TJSONObject): TJSONObject;
  begin
    var Uri: string;
    var Linea: Integer;
    if not DefinitionLocation(AResp, Uri, Linea) then
      Exit(AResp);
    AResp.Free;
    Result := SinSitio;
  end;

begin
  APendiente := False;
  Ruta := TPath.GetFullPath(APath);
  EstaUri := TLspClient.PathToUri(Ruta);
  Result := DefinicionCorregida(AClient.Definition(EstaUri, ALine, ACharacter), APath, ALine, ACharacter, '',
    AClient, True);
  if Result = nil then
    Exit;
  try
    Vista := VistaDelCodigo(Ruta);
  except
    Exit;
  end;
  if (ALine < 0) or (ALine > High(Vista)) then
    Exit;
  Ident := IdentifierAt(Vista[ALine], ACharacter, Col);
  // En otro fichero nuestro, a una linea que no lo nombra: el motor lo tenia de antes de una edicion - otro agente
  // lo escribio entre que el motor lo leyo y esta respuesta -. Se le abre como esta en el disco, que pone al dia
  // todo lo que tiene abierto, y se repite UNA vez (medido el 24-dic-2026 con un agente editando la unidad cada
  // segundo: 19 de 769 definiciones daban una linea corrida, 'begin' o 'Result := ...'). No es un cerrojo: si
  // se vuelve a escribir durante la repeticion, sale lo que salga
  var Destino: string;
  if (Ident <> '') and DeOtroQueNoLoNombra(Result, Destino) then
  begin
    var Abierto := True;
    try
      TLspSession.Instance.AbreEn(AClient, Destino);
    except
      Abierto := False; // ahora no se deja abrir: lo que dijo el motor
    end;
    if Abierto then
    begin
      Result.Free;
      Result := nil;
      Result := DefinicionCorregida(AClient.Definition(EstaUri, ALine, ACharacter), APath, ALine, ACharacter, '',
        AClient, True);
      if Result = nil then
        Exit;
    end;
  end;
  if Ident = '' then
    Exit;
  // una propiedad que se llama como su tipo (property Estado: Estado): en su nombre el motor contesta el TIPO, que nombra lo
  // preguntado y valia; y un rename desde ahi renombraba el tipo, no la propiedad (cuarta pasada de revisores de la 1.38,
  // medido; la 1.37.0 daba la misma definicion). Si la linea lo nombra otra vez, lo dice su arbol. Un tipo no: de una clase
  // con su forward, escrita entera en una linea que se nombra, el motor sabe que las dos son una
  if not DeclaraConIgual(Vista[ALine], Ident) and
     TRegEx.IsMatch(Vista[ALine].Substring(Col + Length(Ident)), PatronIdentEntero(Ident), [roIgnoreCase]) and
     LaDeclaraElArbol then
    Exit(AquiMismo(Result));
  if Vale(Result) then
    Exit;
  // (con el proyecto recien abierto y un paquete que falta en sus ajustes el motor contesta un error, -32603, a la
  // primera: es que aun no puede, y lo que toca es repetir, abajo; medido el 24-dic-2026 en 5 de 7 proyectos de los
  // ejemplos del IDE)
  var PreguntadoALasDemas := Result.GetValue('error') = nil;
  if PreguntadoALasDemas and (LaSenalaOtra or LaDeclaraElArbol) then
    Exit(AquiMismo(Result));
  var Uri: string;
  var Linea: Integer;
  if DefinitionLocation(Result, Uri, Linea) then
    Exit(SinLoQueNoEs(Result));
  // ...o aun indexa: se repite SIEMPRE si hover lo conoce. Que ya conteste otra cosa de la unidad no dice que
  // tenga las que ella usa (medido el 24-dic-2026: null en un TObjectList recien abierto el proyecto, y la
  // siguiente llamada lo daba)
  Result.Free;
  Result := DefinicionCorregida(AClient.DefinitionResolved(EstaUri, ALine, ACharacter, APendiente), APath, ALine,
    ACharacter, '', AClient, True);
  if Vale(Result) then
    APendiente := False
  else if not PreguntadoALasDemas and (Result.GetValue('error') = nil) and (LaSenalaOtra or LaDeclaraElArbol) then
  begin
    APendiente := False;
    Result := AquiMismo(Result);
  end
  else
    Result := SinLoQueNoEs(Result);
end;

type
  { lo que dice UN motor de un candidato (Juzga, en FindDelphiReferences) }
  TVeredicto = (vMismo, vPariente, vSinResolver, vOtro);

  { un candidato que el motor del objetivo resolvio (Veredicto, Uri, Linea;
    nunca vSinResolver, que va a unverified). Suyo: el proyecto de su fichero
    cuando es OTRO ('' = el del objetivo, o ninguno). Juez: Suyo cuando el
    motor de ese proyecto contesto (B1 de la 1.28), y entonces Veredicto, Uri
    y Linea son lo que dijo ese, el que compila esa linea }
  TJuzgado = record
    C: TCandidate;
    Veredicto: TVeredicto;
    Uri: string;
    Linea: Integer;
    Suyo: string;
    Juez: string;
    MatoAlMotor: Boolean; // el motor se murio al preguntarle por el (JuzgaYSigue)
    SinPreguntar: Boolean; // ...y a este ya no se le pregunto: iban demasiados
  end;

{ Donde se declara lo que hay en un sitio (ARuta, la linea ALinea 0-based; -1 = sin ella), en su JSON. De una
  unit que esta sesion no puede leer (el .dpr la nombra con su ruta: el motor la resuelve igual) se dice que es
  de fuera, ni donde ni que linea: EL juez de LSP-038 (revisor de la r3 de la 1.38: "rejected" y "keptPlaces"
  daban la ruta; eran tres a mano) }
procedure PonResuelto(O: TJSONObject; const ARuta: string; ALinea: Integer);
begin
  if not MotorPuedeEnsenar(ARuta) then
  begin
    O.AddPair('resolvedTo', MsgText(SF_REFS_DE_FUERA));
    Exit;
  end;
  O.AddPair('resolvedTo', ARuta);
  // las dos de la casa, como line/line0 (1.15.0)
  if ALinea >= 0 then
  begin
    O.AddPair('resolvedLine', TJSONNumber.Create(ALinea + 1));
    O.AddPair('resolvedLine0', TJSONNumber.Create(ALinea));
  end;
end;

function EnCadenaDeForm(const AUso: TCandidate): Boolean;
begin
  // (EL lexico: las cadenas de un form son las de Pascal, y no tiene comentarios)
  var Codigo := CodigoPascal(AUso.Text);
  Result := (AUso.Col < Length(Codigo)) and (Codigo[AUso.Col + 1] = ' ');
end;

function EsNuestro(const ARuta: string): Boolean;
begin
  Result := (PathDenied(ARuta) = '') or
    ((LugarDeLecturaDenegado(ARuta, [ltJaula]) = '') and
     (LugarDeLecturaDenegado(ARuta, [ltIde, ltBiblioteca]) <> ''));
end;

{ Las rutas de lo que lista ADproj, desde la carpeta del .dproj: la del build, y dcc solo abre un in desde
  ella, tambien con un MainSource en otra (medido el 22-dic-2026). Lanza como ProjectUnits. }
function RutasQueLista(const ADproj: string): TArray<string>;
begin
  Result := nil;
  for var PU in ProjectUnits(ADproj, False) do
  begin
    var Suya := RutaDeInclude(ADproj, PU.Include);
    if Suya <> '' then
      Result := Result + [Suya];
  end;
end;

function TLoQueCompila.Compila(const AFichero: string): Boolean;
begin
  if Duda or TieneExtension(AFichero, ['.inc']) then
    Exit(True);
  // (en la forma larga, la de sus carpetas y su lista: un 8.3 seria otra ruta)
  var Ruta := LongCanonical(AFichero);
  var Carpeta := TPath.GetDirectoryName(Ruta);
  if Dproj = '' then
  begin
    for var E in EntradasDeCarpeta(Carpeta) do
      if EsDproj(E) then
        Exit(False);
    Exit(True);
  end;
  // la fuente de OTRO programa de la misma carpeta no la compila el nuestro
  if EsFuentePrincipal(Ruta) then
    Exit(RutaEnLista(Ruta, [Principal]));
  Result := RutaEnLista(SinBarraFinal(Carpeta), Carpetas) or RutaEnLista(Ruta, Listadas);
end;

function TLoQueCompila.CarpetasConLoSuyo: TArray<string>;
begin
  Result := Carpetas;
  for var L in Listadas do
    if not RutaEnLista(TPath.GetDirectoryName(L), Result) then
      Result := Result + [TPath.GetDirectoryName(L)];
end;

function TLoQueCompila.DondeBuscar(const ACarpetas, ASuyos: TArray<string>): TArray<string>;
begin
  if Length(DeLaBiblioteca) = 0 then
    Exit(ACarpetas);
  for var S in ASuyos do
    if (S <> '') and RutaEnLista(SinBarraFinal(TPath.GetDirectoryName(LongCanonical(S))), DeLaBiblioteca) then
      Exit(ACarpetas);
  Result := [];
  for var C in ACarpetas do
    if not RutaEnLista(C, DeLaBiblioteca) then
      Result := Result + [C];
end;

function LoQueCompila(const AFichero: string): TLoQueCompila;
begin
  Result := LoQueCompilaElProyecto(TLspSession.Instance.FindDproj(AFichero));
end;

function NingunoLaCompila(const AFichero: string): Boolean;
begin
  if EsFuentePrincipal(AFichero) then
    Exit(False);
  var Dproj := TLspSession.Instance.FindDproj(AFichero);
  Result := (Dproj = '') or (not TieneExtension(AFichero, ['.inc']) and ProyectoSoloPorCercania(Dproj, AFichero));
end;

function LoQueCompilaElProyecto(const ADproj: string): TLoQueCompila;
begin
  Result := Default(TLoQueCompila);
  Result.Dproj := ADproj;
  if Result.Dproj = '' then
    Exit;
  Result.Carpetas := [CarpetaDelDproj(Result.Dproj)];
  try
    Result.Principal := LongCanonical(FuentePrincipalDe(Result.Dproj));
    // (una unidad sin in la busca dcc tambien en la carpeta de la fuente, la primera: R1 de la 1.33)
    Result.Carpetas := Result.Carpetas + [TPath.GetDirectoryName(Result.Principal)];
    for var Suya in RutasQueLista(Result.Dproj) do
      Result.Listadas := Result.Listadas + [LongCanonical(Suya)];
    // el search path: lo escrito en cualquier configuracion, y el del build por
    // defecto (que resuelve $(Platform) y $(Config))
    var Xml := LeeTexto(Result.Dproj, [ltJaula]);
    for var B in RutasDeBusqueda(Result.Dproj, Xml) do
      if B.Carpeta <> '' then
        Result.Carpetas := Result.Carpetas + [B.Carpeta];
    var Info := InfoDeDproj(Xml);
    var Dentro, Fuera: TArray<string>;
    CarpetasDelProyecto(Xml, Result.Dproj, Info.PlataformaPorDefecto, Info.ConfigPorDefecto, DiscoverRadStudio,
      Dentro, Fuera);
    Result.Carpetas := Result.Carpetas + Dentro;
    // ...y las de la Library del IDE que estan en NUESTRAS raices (la fuente de un componente de la casa):
    // dcc las compila igual, y salian como ficheros que el proyecto no compila. La puerta a secas y no
    // EsNuestro: de estas ya se sabe que son de la biblioteca, asi que solo son nuestras donde se escribe; y
    // EsNuestro las comparaba una a una con las ~60, por su ruta real: 1,6 s en CADA rename (22-dic-2026)
    var Suyas := Length(Result.Carpetas);
    for var C in IdePlatformLibraryPaths(DiscoverRadStudio, Info.PlataformaPorDefecto, VALOR_SEARCH_PATH,
      Info.ConfigPorDefecto) do
      if PathDenied(C) = '' then
        Result.Carpetas := Result.Carpetas + [C];
    for var I := 0 to High(Result.Carpetas) do
    begin
      Result.Carpetas[I] := SinBarraFinal(LongCanonical(Result.Carpetas[I]));
      // (la que el proyecto ya escribe en su search path es suya, no de la biblioteca)
      if (I >= Suyas) and not RutaEnLista(Result.Carpetas[I], Copy(Result.Carpetas, 0, Suyas)) then
        Result.DeLaBiblioteca := Result.DeLaBiblioteca + [Result.Carpetas[I]];
    end;
  except
    Result.Duda := True;
  end;
end;

{ Los ficheros que valen como destino de un salto de la cadena de ancestros de
  un proyecto: los nuestros que el compila (nunca la RTL: leer System.pas para
  saberlo cuesta segundos) }
function AlcanceDelProyecto(const AQuien: TLoQueCompila): TFunc<string, Boolean>;
begin
  var Quien := AQuien;
  Result :=
    function(AFile: string): Boolean
    begin
      Result := Quien.Compila(AFile) and EsNuestro(AFile);
    end;
end;

function TextosDe(const ACarpeta: string; const AFicheros: TArray<string>): TArray<TTextoLeido>;
begin
  var Textos: TArray<TTextoLeido>;
  SetLength(Textos, Length(AFicheros));
  VariasALaVez(ACarpeta, Length(AFicheros),
    procedure(N: Integer)
    begin
      try
        Textos[N].Texto := TLspClient.LoadSourceText(AFicheros[N]);
        Textos[N].Leido := True;
      except
        // Leido se queda en False
      end;
    end);
  Result := Textos;
end;

{ Los usos, de UNA pasada (FindDelphiReferences, debajo). ASeMovio: el fichero que se pregunta o el que declara el
  simbolo cambio mientras se contestaba }
function ReferenciasDeUnaVez(const AFilePath: string;
  ALine, ACharacter: Integer; ATodasLasRaices: Boolean;
  AMaxFiles, AMaxCandidates: Integer; ASoloSuProyecto: Boolean; const ANuevo: string;
  AConElNuevo: TStrings; const ADelGrupo: TArray<string>; out ASeMovio: Boolean): TJSONObject;
var
  Session: TLspSession;
  Client: TLspClient;
  Settings, RootDir, FullPath, Ident, TargetUri: string;
  Lines: TStringList;
  Resp: TJSONObject;
  TargetLine, TargetCol: Integer;
  Candidates: TList<TCandidate>;
  Cand: TCandidate;
  Files: TArray<string>;
  F, Text, LineText: string;
  AllFiles: TList<string>;
  I, P, ScanCol, FilesOpened: Integer;
  MotoresMuertos: Integer; // los que se murieron juzgando candidatos (JuzgaYSigue)
  Confirmed, Unverified: TJSONArray;
  Menciones: TList<TCandidate>;   // el nombre aparece, pero en prosa
  // ...y de ellas, las que caen dentro de una CADENA (FindComponent('X'), RTTI
  // por nombre): para un rename no son prosa (stringMentionsCount, 1.20)
  MencionesEnCadena: Integer;
  // ...y de ellas, las que ademas SON un nombre de codigo ('X', 'Unidad.TX',
  // 'A;B'; Lsp.Pascal.CadenaQueNombra): las que un rename pone para mirar (RENAME-051),
  // con su fichero y su linea. La prosa ('Rutina: %s ...') no (un proyecto FMX real, 10-dic-2026)
  NombresEnCadena: TList<TCandidate>;
  VistaLines: TStringList;        // las lineas de su CODIGO (Lsp.Pascal)
  VistaLine: string;
  Rejected, Scanned: Integer;
  RejectedArr: TJSONArray;
  Juzgados: TList<TJuzgado>;     // los que resolvio un motor (B1 de la 1.28)
  Vistos: TList<TJuzgado>;       // los que se preguntan, en el orden del barrido
  ScopeDirs: TArray<string>;
  RaicesSaltadas: TArray<string>; // las de otra unidad de disco, que no se miraron (LSP-057)
  OpenedFiles: TDictionary<string, Boolean>;
  Entry: TJSONObject;
  Ilegibles: TArray<string>;      // del alcance, sin leer: se dicen, no se tiran
  SinLeer: Integer;               // los del barrido que no se leyeron (no se cuentan)
  TargetPath: string;
  TargetTwin, TwinDeclCol: Integer; // su linea, y donde empieza ahi el nombre
  ClaseObjetivoLinea: Integer;    // la declaracion, en TargetPath, de la clase del metodo objetivo; -1 = no es un metodo
  Familia: Boolean;
  Cadena: TCadenaPorElMotor;      // la cadena de ancestros por el motor (Lsp.Herencia): sus textos, clases y saltos
  Nuestro: TLoQueCompila;         // lo que compila el proyecto desde el que se pregunta
  SinNombrarla: TArray<string>;   // de su search path, con el nombre pero sin nombrar la unidad del simbolo
  Consumidores: TArray<TLoQueCompila>; // ...y los demas que usan la unidad
  DeSuGrupo: TArray<TLoQueCompila>;    // lo que compila cada proyecto de su project group (AlgunoDeSuGrupoLaCompila)
  DeQuienEs: TDictionary<string, Integer>; // fichero -> cual de ellos lo compila (DelConsumidor)
  CadenasDeOtros: TObjectDictionary<Integer, TCadenaPorElMotor>; // ...y la cadena de ancestros por SU motor

  { Cual de Consumidores compila AFichero, que el nuestro no; -1 = ninguno, o el nuestro tambien. Lo juzga SU
    motor: el nuestro no tiene con que resolverlo, y un uso de su .dpr por una variable de una unidad suya se
    quedaba sin confirmar y negaba el rename. Y no se pregunta de quien es (FindDproj): eso recorre todos los
    proyectos de la raiz }
  function DelConsumidor(const AFichero: string): Integer;
  begin
    var Clave := ClaveDeRuta(AFichero);
    if DeQuienEs.TryGetValue(Clave, Result) then
      Exit;
    Result := -1;
    if (Length(Consumidores) > 0) and not Nuestro.Compila(AFichero) then
      for var N := 0 to High(Consumidores) do
        if (Consumidores[N].Principal <> '') and not Consumidores[N].Duda and Consumidores[N].Compila(AFichero) then
        begin
          Result := N;
          Break;
        end;
    DeQuienEs.Add(Clave, Result);
  end;

  { Si alguno de los proyectos de su project group (ADelGrupo) compila AFichero, use o no la unidad del simbolo: lo
    de un proyecto del grupo lo juzga SU motor (B1 de la 1.28: test_rename_su_proyecto_128), y lo que no compila
    ninguno no es de este rename. Uno cuyo .dproj no se deja leer lo compila todo (Duda): no se aparta nada. Lo que
    compila cada uno se lee una vez, y solo si hace falta }
  function AlgunoDeSuGrupoLaCompila(const AFichero: string): Boolean;
  begin
    if Length(DeSuGrupo) <> Length(ADelGrupo) then
    begin
      DeSuGrupo := nil;
      for var G in ADelGrupo do
        DeSuGrupo := DeSuGrupo + [LoQueCompilaElProyecto(G)];
    end;
    for var Q in DeSuGrupo do
      if Q.Compila(AFichero) then
        Exit(True);
    Result := False;
  end;

  function CandidateJson(const C: TCandidate): TJSONObject;
  begin
    Result := TJSONObject.Create;
    Result.AddPair('path', C.Path);
    // Como toda la casa (delphi_search, symbols, rename): line la 1-based de
    // delphi_read, line0 y character0 las 0-based que toman las tools del
    // motor. references era la unica hermana con line 0-based y line1 al
    // lado (1.15.0: las dos convenciones en tools que se encadenan).
    PonPosicion(Result, C.Line, C.Col);
    // La linea TAL CUAL, sangria incluida: es el ancla que pide delphi_edit
    // (recortada no lo era: cinco llamadas releyendo el fichero, 2026-08-25).
    // Iba dos veces, recortada en text y entera en anchor; como en
    // delphi_search, una (1.15.0).
    Result.AddPair('text', C.Text.TrimRight([#13, #10]));
  end;

  { ...y el de uno que es OTRO simbolo, con el que es }
  function DeOtroJson(const J: TJuzgado): TJSONObject;
  begin
    Result := CandidateJson(J.C);
    PonResuelto(Result, TLspClient.UriToPath(J.Uri), J.Linea);
  end;

  { true si una de las dos clases desciende de la otra, subiendo por los
    ancestros que contesta el motor (EL recorredor, Lsp.Herencia.Siguiente,
    con su tope de saltos). Una clase NO es pariente
    de si misma (una sobrecarga no es un override), y dos clases son la misma
    por su fichero y su linea, nunca por su nombre. ACadena: la del motor que
    juzga. }
  function EsPariente(ACadena: TCadenaPorElMotor; const AFile1: string; ALinea1: Integer; const AFile2: string;
    ALinea2: Integer): Boolean;

    function Desciende(const AHijo: string; ALinea: Integer; const AAbuelo: string;
      ALineaAbuelo: Integer): Boolean;
    var
      F: string;
      L, Salto: Integer;
    begin
      F := AHijo;
      L := ALinea;
      Salto := 0;
      while ACadena.Siguiente(F, L, Salto) do
        if SameText(F, AAbuelo) and (L = ALineaAbuelo) then
          Exit(True);
      Result := False;
    end;

  begin
    Result := Desciende(AFile1, ALinea1, AFile2, ALinea2) or
      Desciende(AFile2, ALinea2, AFile1, ALinea1);
  end;

  { EL juicio de un candidato por UN motor: el mismo simbolo (la linea del
    objetivo o la de su gemelo, o un miembro de la propia clase objetivo), un
    metodo de la misma familia (override), sin resolver, u OTRA definicion
    (AUri, ALinea). Lo pregunta el motor del objetivo de todos, y el del
    proyecto de un parecido que es de OTRO proyecto (B1 de la 1.28).
    Un null se repite una vez (DefinitionResolved; su "todavia no" queda en sin
    resolver). ACadena: la de ESE motor. Con la del nuestro, el override de otro
    proyecto a traves de una clase que solo compila el salia de homonimo: el
    rename lo dejaba, diciendo que era otro simbolo, y ese proyecto no compilaba
    (E2137; revisor de la 1.38, medido) }
  function Juzga(AMotor: TLspClient; ACadena: TCadenaPorElMotor; const C: TCandidate; out AUri: string;
    out ALinea: Integer): TVeredicto;
  var
    R: TJSONObject;
    Pendiente: Boolean;
  begin
    // la declaracion misma, o su gemela, no se pregunta: en la de ciertas formas (un tipo array, una
    // propiedad, 'on E:') el motor calla o da la rutina que la contiene, y rename se negaba por ella
    // (36 de 162 simbolos, medido el 24-dic-2026)
    if (((C.Line = TargetLine) and (C.Col = TargetCol)) or ((C.Line = TargetTwin) and (C.Col = TwinDeclCol))) and
       SameFileName(C.Path, TargetPath) then
    begin
      AUri := TargetUri;
      ALinea := C.Line;
      Exit(vMismo);
    end;
    R := AMotor.DefinitionResolved(TLspClient.PathToUri(C.Path), C.Line, C.Col + 1, Pendiente);
    // con LA correccion: la cabecera de una anidada resuelve a si misma, y
    // una homonima hermana a la suya, no a la rutina que la contiene
    // (la correccion, con la columna donde EMPIEZA, como el gemelo)
    R := DefinicionCorregida(R, C.Path, C.Line, C.Col, C.Text, AMotor);
    try
      var Resuelto := DefinitionLocation(R, AUri, ALinea);
      if Resuelto and TLspClient.MismaUri(AUri, TargetUri) and
         ((ALinea = TargetLine) or (ALinea = TargetTwin)) then
        Exit(vMismo);
      // ...o a un MIEMBRO de la propia clase objetivo: en la cabecera
      // 'procedure TFoo.Pinta;' el motor resuelve el TFoo al metodo
      // Pinta (medido el 15-oct-2026), y ese TFoo es la clase misma, no
      // un pariente (salia "via override", y sin parentesco se quedaba
      // fuera del rename de la clase)
      if Resuelto and TLspClient.MismaUri(AUri, TargetUri) then
      begin
        var Propia := ACadena.TipoEn(TargetPath, TargetLine);
        if (Propia <> nil) and Propia.Contiene(ALinea) then
          Exit(vMismo);
      end;
      // El parentesco: el candidato resolvio a OTRA linea, pero a un
      // metodo del mismo nombre en una clase de la misma familia. Eso no
      // es un homonimo: es el mismo metodo a otra altura de la jerarquia.
      // La familia la dice el motor (EsPariente), entre la declaracion de
      // la clase del objetivo y la de la clase del candidato
      if Resuelto and (ClaseObjetivoLinea >= 0) then
      begin
        var CandPath := TLspClient.UriToPath(AUri);
        var ClaseCand := ClaseDeMetodo(ACadena.LineasDe(CandPath), ACadena.UnidadDe(CandPath), ALinea, Ident);
        if (ClaseCand <> nil) and
           EsPariente(ACadena, TargetPath, ClaseObjetivoLinea, CandPath, ClaseCand.Linea) then
          Exit(vPariente);
      end;
      if AUri = '' then
        Exit(vSinResolver);
      // una linea de su fichero que no lo nombra es la rutina que lo contiene: no dice que sea otro. (La clase
      // que cualifica una cabecera si da su metodo: esa es la clase, y no este simbolo)
      if SameFileName(TLspClient.UriToPath(AUri), C.Path) and (C.Col >= ColumnaDelNombreDeRutina(C.Text)) then
      begin
        var SuLinea := ACadena.LineasDe(C.Path);
        if (ALinea < SuLinea.Count) and (ColumnaDelNombrado(SuLinea[ALinea], Ident) < 0) then
          Exit(vSinResolver);
      end;
      Result := vOtro;
    finally
      R.Free;
    end;
  end;

  { Juzga un candidato y, si el motor se muere con esa pregunta, sigue con otro: ese uso queda sin verificar, con su
    motivo. DelphiLSP revienta por dentro en ciertos usos ('X.Lista.Tope := X.Lista.Tope + 1', X de otra unidad) y, tras
    dos o tres, se cuelga: references y rename de ese simbolo perdian la respuesta entera a los 20 s y contestaban LSP-033,
    "repite", siempre (15 de 15 en el ImageListDemo de los ejemplos del IDE; tandas al azar, 1-ene-2027). Si se paro a
    proposito (su carpeta se mueve, git reescribe el arbol) AcquireFor no da otro, y lo dice. AAbre: su fichero aun
    no esta abierto en el motor al que se pregunta }
  procedure JuzgaYSigue(var AJ: TJuzgado; AAbre: Boolean);
  const
    TOPE_DE_MOTORES_MUERTOS = 3; // unos 25 s cada uno: los de detras quedan sin preguntar, con lo ya juzgado

    function MotorCaido: Boolean;
    begin
      Result := Client.Stopped or not Client.EngineAlive;
    end;

  begin
    AJ.SinPreguntar := MotoresMuertos >= TOPE_DE_MOTORES_MUERTOS;
    if AJ.SinPreguntar then
      Exit;
    try
      // didOpen + warm, en el motor AL QUE SE PREGUNTA: AcquireFor buscaba el del candidato, y una unidad compartida
      // arrancaba el de otro proyecto para nada (menor de la ronda 16, medido)
      if AAbre then
        Session.AbreEn(Client, AJ.C.Path);
      AJ.Veredicto := Juzga(Client, Cadena, AJ.C, AJ.Uri, AJ.Linea);
      // un motor que cae subiendo por la familia no lanza (AncestroDe se lo traga, y dice "sin ancestro"): de uno caido
      // solo se cree lo que confirma
      if (AJ.Veredicto in [vMismo, vPariente]) or not MotorCaido then
        Exit;
    except
      on ELspClient do
        if not MotorCaido then
          raise;
    end;
    AJ.Veredicto := vSinResolver;
    AJ.MatoAlMotor := True;
    Inc(MotoresMuertos);
    // la reserva de la operacion entera, del uno al otro (el finally suelta el que quede)
    var Otro := Session.AcquireFor(FullPath, Settings);
    Otro.Reserva;
    Client.Suelta;
    Client := Otro;
    Cadena.CambiaDeMotor(Client);
    OpenedFiles.Clear;
    FilesOpened := 0;
  end;

  { Si otra aparicion resolvio justo a la linea de AC: ahi se declara ESE otro simbolo, y el motor calla
    en su propia declaracion (la misma regla que DefinicionDeLoPreguntado, sin preguntar otra vez) }
  function LaSenalaOtro(const AC: TCandidate): Boolean;
  begin
    for var V in Vistos do
      if (V.Veredicto = vOtro) and (V.Linea = AC.Line) and SameFileName(TLspClient.UriToPath(V.Uri), AC.Path) then
        Exit(True);
    Result := False;
  end;

  // un pariente confirmado (via override), con la cabecera si lo es
  function ParienteJson(const C: TCandidate; const AUri: string; ALinea: Integer): TJSONObject;
  begin
    Result := CandidateJson(C);
    Result.AddPair('via', 'override');
    PonResuelto(Result, TLspClient.UriToPath(AUri), ALinea);
    // la CABECERA de ese pariente (su declaracion o su implementacion,
    // por EL lector de cabeceras), no una llamada: la nota las contaba
    // a todas como usos (medido: procedure Q; override; y
    // procedure TDer.Q; salian igual que D.Q)
    if ColumnaDelNombreDeRutina(CodigoPascal(C.Text)) = C.Col then
      Result.AddPair('header', TJSONBool.Create(True));
  end;

  { Sin un proyecto que la compile, el motor no resuelve casi nada de una unidad: LSP-021, el aviso
    que ya daba delphi_definition (R2 de la 1.38, medido: 6 de 6 simbolos de una unidad suelta sin
    renombrar, y ni references ni rename decian por que) }
  function SinProyecto: string;
  begin
    Result := '';
    if Settings = '' then
      Result := MsgText(SN_LSP_NO_SETTINGS_WARNING);
  end;

begin
  ASeMovio := False;
  Session := TLspSession.Instance;
  FullPath := TPath.GetFullPath(AFilePath);
  SinLeer := 0;
  // (el sello ANTES de darselo al motor: una escritura entre los dos se ve al final)
  var SelloPedido := DiskStamp(FullPath);
  var SelloObjetivo := '';
  Client := Session.AcquireFor(FullPath, Settings);
  // reservado mientras juzga: pedir el motor de OTRO proyecto (los juzgados de fuera) lo
  // retiraba por el tope de motores, y las familias se quedaban sin juez (F03 de la
  // auditoria externa de la 1.35; antes se degradaba a SinJuez)
  Client.Reserva;
  try
  RootDir := Session.RaizDelMotor(FullPath); // la raiz, sin hacer otra vez los ajustes

  // Identify the symbol under the cursor.
  Lines := TStringList.Create;
  try
    Lines.Text := TLspClient.LoadSourceText(FullPath);
    if (ALine < 0) or (ALine >= Lines.Count) then
      raise Exception.Create(MsgFmt(SR_LSP_LINE_OUT_RANGE_FMT, [ALine]));
    Ident := IdentifierAt(Lines[ALine], ACharacter);
  finally
    Lines.Free;
  end;
  if Ident = '' then
    raise Exception.Create(MsgText(SR_LSP_NO_IDENTIFIER));

  // Resolve the target location the compiler engine assigns to that symbol.
  var Pending: Boolean;
  Resp := DefinicionDeLoPreguntado(Client, FullPath, ALine, ACharacter, Pending);
  try
    // por EL lector, con su columna: la definicion sale con character0 como
    // cada hit (V210 de la 1.23.1)
    if not UbicacionDeLsp(Resp.GetValue('result'), TargetUri, TargetLine, TargetCol) then
    begin
      // Hover knows the symbol but definition is not indexed yet: that is
      // "not yet", not "not a symbol" (measured by Hermes, 2026-09-22).
      if Pending then
        raise Exception.CreateFmt(MsgText(SR_REFS_WARMING_FMT), [Ident]);
      // This fires whenever the position is not on something the compiler
      // can resolve - inside a string literal, in a comment, on a keyword -
      // and it used to blame "project settings" and quote the name of an
      // internal function, which sent the reader looking in the wrong place
      // (measured 2026-08-25).
      raise Exception.Create(MsgFmt(SR_REFS_NO_DEFINITION_FMT, [Ident]) + SinProyecto);
    end;
  finally
    Resp.Free;
  end;

  // El motor contesta con un FICHERO, y ese fichero puede no ser de aqui: el
  // indice le sobrevive al servidor y una unit sin configurar se resuelve
  // contra otra del mismo nombre vista en otra sesion (y en otra jaula).
  // Hasta ahora esa ruta ajena viajaba hasta el primer sitio que tocaba la
  // jaula y reventaba la llamada entera con un RECHAZADO... que escupia la
  // ruta. Se corta AQUI, que es donde la respuesta del motor entra en
  // nuestro mundo, y el mensaje nombra el identificador y no el sitio.
  // La zona de biblioteca (RTL/VCL, componentes instalados) NO cae aqui, y
  // tampoco con ella APAGADA: "fuera" es lo que el motor no puede ensenar,
  // EL juez de LSP-038 (MotorPuedeEnsenar, la jaula + el IDE + su
  // biblioteca). Con ReadPathDenied, la RTL con la zona apagada daba LSP-014
  // y sus dos causas, falsas las dos (revisor de P2b, B4; medido, F8d)
  // ...y antes, una uri SIN carpeta: el motor la pierde con un emoji en la
  // ruta, y daba LSP-014 "de fuera" de una unidad que estaba al lado (LSP-043)
  if UriSinCarpeta(TargetUri) then
    raise Exception.CreateFmt(MsgText(SR_LSP_MOTOR_SIN_CARPETA_FMT),
      [Ident, TLspClient.UriToPath(TargetUri)]);
  if not MotorPuedeEnsenar(TLspClient.UriToPath(TargetUri)) then
    raise Exception.CreateFmt(MsgText(SR_REFS_TARGET_OUTSIDE_FMT), [Ident]);

  // A Pascal routine has TWO definition lines: the interface (or forward)
  // declaration and the implementation. The engine answers one or the other
  // depending on WHERE you ask, and the two never compare equal - so asking
  // "who uses this" from the BODY confirmed the body and threw every real
  // call site away as a homonym. Measured 2026-09-20 on OneTool: 4 real
  // uses, 1 reported from the body, 3 from a call site. An agent that goes
  // delphi_symbols (which hands you DECLARATION lines) -> delphi_references
  // lands exactly on the bad side and reads "nobody uses this" about a
  // routine with two callers - a wrong answer, not a missing one.
  // So resolve the counterpart ONCE, here, and accept both as one symbol.
  TargetTwin := -1;
  TwinDeclCol := -1;
  ClaseObjetivoLinea := -1;
  Familia := False;
  // la cadena de ancestros por el motor (Lsp.Herencia), con el texto y las
  // clases de cada fichero leidos UNA vez
  Cadena := TCadenaPorElMotor.Create(Client);
  // solo los ficheros del barrido valen como destino de un salto: un
  // parentesco de aqui nunca pasa por la RTL, y leer System.pas para
  // saberlo cuesta segundos
  Cadena.Alcance :=
    function(AFile: string): Boolean
    begin
      Result := False;
      for var A in AllFiles do
        if SameFileName(A, AFile) then
          Exit(True);
      // ...y una unidad nuestra que no escribe el nombre: el barrido no la guarda, y por ella pasa la herencia.
      // El override de una hija suya salia de homonimo, y el rename se aplicaba sin el (E2137, medido)
      Result := (Nuestro.Dproj <> '') and not Nuestro.Duda and Nuestro.Compila(AFile) and EsNuestro(AFile);
    end;
  // lo que abre en el motor se anota con lo de los candidatos, sin contar en
  // su presupuesto (acotado por clases)
  Cadena.Abre :=
    procedure(AFile: string)
    begin
      if not OpenedFiles.ContainsKey(ClaveDeRuta(AFile)) then
      begin
        Session.AbreEn(Client, AFile);
        OpenedFiles.Add(ClaveDeRuta(AFile), True);
      end;
    end;
  TargetPath := TLspClient.UriToPath(TargetUri);
  // (el de cuando se miro que la linea del motor nombra lo preguntado: tomado aqui, lo escrito entre los dos no se veia,
  // y los usos salian de "otro simbolo" sin decirlo; medido el 26-dic-2026, 3 de unas 480)
  var Sellado: TArray<string>;
  if SameFileName(TargetPath, FullPath) then
    SelloObjetivo := SelloPedido
  else if RecordadoEnLaLlamada(CAJON_SELLOS, ClaveDeRuta(TargetPath), Sellado) then
    SelloObjetivo := Sellado[0]
  else
    SelloObjetivo := DiskStamp(TargetPath);
  // la rutina de una LOCAL: su alcance entero, y ni otro fichero ni otra rutina
  // pueden nombrarla. Sin esto, cada I del proyecto era un candidato: gastaba el
  // tope, y los de otras rutinas bloqueaban su rename como homonimos (V40 de la
  // 1.25). Los candidatos de dentro los sigue juzgando el motor
  var LocalDe := '';
  var LocalIni := -1;
  var LocalFin := -1;
  if TFile.Exists(TargetPath) then
  begin
    var TwinLines := TStringList.Create;
    var TwinU: TUnidadPas := nil;
    try
      // la vista del codigo: lo que se busca aqui es estructura (la clase
      // del metodo) y la columna del identificador en codigo. La unidad de
      // la DEFINICION cogida por otro proceso tumbaba la llamada: se dice
      // como el resto (revisor 7, M2) y el gemelo queda sin buscar
      var TwinTexto := '';
      try
        TwinTexto := TLspClient.LoadSourceText(TargetPath);
      except
        Ilegibles := Ilegibles + [TargetPath];
      end;
      TwinLines.Text := CodigoPascal(TwinTexto);
      TwinU := LeeFuentePascal(TwinLines.Text);
      // la clase del metodo objetivo: su declaracion (la linea, en TargetPath)
      var ClaseDecl := ClaseDeMetodo(TwinLines, TwinU, TargetLine, Ident);
      if ClaseDecl <> nil then
        ClaseObjetivoLinea := ClaseDecl.Linea;
      // dentro de una rutina y fuera de los parentesis de su cabecera: un
      // parametro de un metodo o de una global vive tambien en su declaracion
      for var C in TwinU.Cuerpos do
        if (TargetLine > C.Linea) and (TargetLine <= C.LineaFin) and (TargetLine < TwinLines.Count) then
        begin
          var Abiertos := 0;
          for var K := C.Linea to TargetLine - 1 do
            Abiertos := Abiertos + TwinLines[K].CountChar('(') - TwinLines[K].CountChar(')');
          if Abiertos <= 0 then
          begin
            LocalDe := C.Nombre;
            LocalIni := C.Linea;
            LocalFin := C.LineaFin;
          end;
          Break;
        end;
      if (TargetLine >= 0) and (TargetLine < TwinLines.Count) then
      begin
        // Same 1-based-Pos-as-character convention the candidate loop uses
        // below: a position one char into the identifier, never its edge.
        // El identificador ENTERO (EL patron de Lsp.Pascal): en
        // 'procedure TFooBar.Bar;' un Pos a secas caia dentro de TFooBar y el
        // gemelo salia la clase (medido el 10-oct-2026; no cambiaba la
        // respuesta: ningun candidato de 'Bar' resuelve a la clase)
        var TwinCol := 0;
        var ColDelNombre := TargetCol;
        if not MismoIdentificador(IdentifierAt(TwinLines[TargetLine], ColDelNombre), Ident) then
          ColDelNombre := ColumnaDelNombrado(TwinLines[TargetLine], Ident);
        if ColDelNombre >= 0 then
        begin
          TwinCol := ColDelNombre + 1;
          // el character0 de la definicion: el del identificador, como el de
          // un hit (el motor da donde EMPIEZA la declaracion: 0; V210)
          TargetCol := ColDelNombre;
        end;
        if TwinCol > 0 then
        begin
          // con LA correccion: en la cabecera de una anidada el motor contesta
          // la de fuera, y salia de gemelo (revisor de version de la 1.18.1)
          // (la correccion, con la columna donde EMPIEZA: TwinCol, uno dentro
          // para el motor, cae DETRAS de un nombre de una letra y no la veia;
          // revisor de version de la 1.18.1)
          Resp := DefinicionCorregida(Client.Definition(TargetUri, TargetLine, TwinCol),
            TargetPath, TargetLine, TwinCol - 1, TwinLines[TargetLine], Client);
          try
            var TwinUri: string;
            var TwinLine: Integer;
            // (un TIPO no es la otra mitad de una propiedad que se llama como el, property Estado: Estado: salia de gemelo, y
            // sus usos con los de ella; cuarta pasada de revisores de la 1.38, medido. De una clase si lo es la cabecera de un
            // metodo suyo, que es lo que el motor da de una con un solo metodo)
            if DefinitionLocation(Resp, TwinUri, TwinLine) and
               TLspClient.MismaUri(TwinUri, TargetUri) and (TwinLine <> TargetLine) and
               (TwinLine < TwinLines.Count) and (ColumnaDelNombrado(TwinLines[TwinLine], Ident) >= 0) and
               not UnTipoYOtraCosa(TwinLines[TwinLine], TwinLines[TargetLine], Ident) then
            begin
              TargetTwin := TwinLine;
              TwinDeclCol := ColumnaDelNombrado(TwinLines[TwinLine], Ident);
              // La mitad declarada dentro de la clase no siempre dice de
              // quien es; la implementacion SIEMPRE lo dice, cualificada.
              if ClaseObjetivoLinea < 0 then
              begin
                var ClaseImpl := ClaseDeMetodo(TwinLines, TwinU, TwinLine, Ident);
                if ClaseImpl <> nil then
                  ClaseObjetivoLinea := ClaseImpl.Linea;
              end;
            end;
          finally
            Resp.Free;
          end;
        end;
      end;
    finally
      TwinU.Free;
      TwinLines.Free;
    end;
  end;

  // Text scan for candidates.
  Candidates := TList<TCandidate>.Create;
  Menciones := TList<TCandidate>.Create;
  MencionesEnCadena := 0;
  NombresEnCadena := TList<TCandidate>.Create;
  AllFiles := TList<string>.Create;
  DeQuienEs := TDictionary<string, Integer>.Create;
  CadenasDeOtros := TObjectDictionary<Integer, TCadenaPorElMotor>.Create([doOwnsValues]);
  try
    // The project folder is not the whole project: units living in sibling
    // folders (SharedSource\ next to codigofuente\, measured 2026-08-23 on a
    // real project) were never scanned, so a symbol used twice in its own
    // file reported zero references. Scan the project folder, the folder of
    // the file itself and the folder of every unit the .dpr lists.
    var Dirs := TList<string>.Create;
    try
      // Con el MISMO filtro que los otros dos sitios que anaden carpetas
      // aqui abajo. Era uno de tres y era el unico sin comprobar, que es
      // como se cuelan estas cosas: RootDir no lo elige quien llama, lo
      // decide la busqueda de configuracion, y esa podia traerlo de FUERA
      // del workspace (un .dproj suelto por encima de la raiz). El barrido
      // se llevaba entonces todo lo que colgase de ahi - medido el
      // 2026-09-21: 168 fuentes de otros workspaces - y la llamada moria
      // publicando sus rutas. La causa se corto ademas en Lsp.Session
      // (PuedoSubirA); esto es el cinturon, porque el ambito del barrido es
      // cosa de aqui.
      // (todas por su forma LARGA, FormaLarga: la raiz llega como la declaro el
      // operador y lo que lista un proyecto como cuelga de el; con un 8.3 en una de
      // las dos, el mismo fichero se miraba dos veces y era homonimo de si mismo)
      var Raiz := FormaLarga(RootDir);
      if ReadPathDenied(Raiz) = '' then
        Dirs.Add(Raiz);
      var Extra: TArray<string> := [TPath.GetDirectoryName(FullPath)];
      // ...y la de la unidad que lo declara: preguntado desde un uso, no se miraba
      if EsNuestro(TargetPath) then
        Extra := Extra + [TPath.GetDirectoryName(TargetPath)];
      // ...y los ficheros mismos: una unidad del proyecto en una carpeta que se
      // llama como un artefacto (debug\, release\, win32\) se la saltaba el paseo
      // de la raiz que la cubre, y un rename dejaba alli la referencia vieja (EH3
      // del revisor del paisaje de la 1.29, medido). Lo que el proyecto lista es
      // suyo, este donde este
      var DelProyecto: TArray<string> := [];
      var Dproj := Session.FindDproj(FullPath);
      if Dproj <> '' then
        for var Suya in RutasQueLista(Dproj) do
        begin
          Extra := Extra + [TPath.GetDirectoryName(Suya)];
          DelProyecto := DelProyecto + [Suya];
        end;
      for var D in Extra do
      begin
        if (D = '') or not TDirectory.Exists(D) then
          Continue;
        var DD := FormaLarga(D);
        var Covered := False;
        for var K in Dirs do
          if RutaDentroDe(K, DD) then // EL juez de rutas (H1 de la 1.23)
          begin
            Covered := True;
            Break;
          end;
        if not Covered and (ReadPathDenied(DD) = '') then
          Dirs.Add(DD);
      end;
      // ...and the projects that CONSUME this folder. A test project sitting
      // next door with `..\Inventario` in its search path is not "somewhere
      // else": it compiles against these very units, and a rename that
      // ignores it breaks its build. Measured 2026-08-25: the reference in
      // the sibling test WAS seen and then filed as a homonym, so the rename
      // came back applicable and the next build failed.
      // Los de la unidad que DECLARA el simbolo: preguntado desde un uso, eran los
      // de la carpeta del uso. Una local no sale de su rutina: ninguno
      var Declara := FullPath;
      // (solo una NUESTRA: con una de la RTL se miraba el disco de Delphi, no el suyo)
      if TieneExtension(TargetPath, ['.pas']) and EsNuestro(TargetPath) then
        Declara := TargetPath;
      var Consumen: TArray<string> := nil;
      if (LocalIni < 0) and not ASoloSuProyecto then
        if ADelGrupo <> nil then
        begin
          // los de su project group que la compilan, y ninguno mas: no se recorre ninguna raiz
          for var DelGrupo in ADelGrupo do
            if LaCompila(DelGrupo, Declara, TPath.GetDirectoryName(Declara)) then
              Consumen := Consumen + [DelGrupo];
        end
        else
          Consumen := ProjectsCompiling(Declara, ATodasLasRaices, RaicesSaltadas);
      for var Sib in Consumen do
      begin
        // ...y lo que cada uno lista, este donde este
        try
          DelProyecto := DelProyecto + RutasQueLista(Sib);
        except
          // su lista no se deja leer: su carpeta si
        end;
        var SD := FormaLarga(TPath.GetDirectoryName(Sib));
        var Have := False;
        for var K in Dirs do
          if RutaDentroDe(K, SD) then
          begin
            Have := True;
            Break;
          end;
        if not Have and (ReadPathDenied(SD) = '') then
          Dirs.Add(SD);
      end;
      for var D in Dirs do
      begin
        ScopeDirs := ScopeDirs + [D];
        // UN paseo con las mascaras de los FUENTES (8.3 de la 1.18.0): eran
        // tres, uno por extension, cada uno con su purga de la papelera al
        // pasar. Las de LA lista de la casa (SOURCE_EXTS): la escrita aqui a
        // mano no llevaba .dpk, y el contains de un paquete no se veia (punto 8
        // de la 1.18.2)
        for F in WalkBajoLaRaiz(D, MascarasDe(SOURCE_EXTS)) do
          if not AllFiles.Contains(F) then
            AllFiles.Add(F);
      end;
      // como el disco: el .dpr puede escribirla con otras mayusculas que el
      // paseo (391 de 36.737 'in' de D:, medido por el revisor de
      // regresiones de la 1.29), y se leia dos veces. LA lista de rutas como
      // las compara NTFS (Lsp.Rutas), ordenada: una busqueda por unidad, no un
      // recorrido de todo lo visto
      Nuestro := LoQueCompila(FullPath);
      var Vistas := TListaDeRutas.Create;
      var CarpetasVistas := TListaDeRutas.Create; // las de un proyecto suelen ser tambien las del otro
      try
        Vistas.Sorted := True;
        Vistas.Duplicates := dupIgnore;
        CarpetasVistas.Sorted := True;
        CarpetasVistas.Duplicates := dupIgnore;
        for var Vista in AllFiles do
          Vistas.Add(Vista);
        for var Suya in DelProyecto do
        begin
          var Ruta := LongCanonical(Suya);
          if (Vistas.IndexOf(Ruta) < 0) and ExisteYSeLee(Ruta) then
          begin
            AllFiles.Add(Ruta);
            Vistas.Add(Ruta);
            // su carpeta no va en el alcance: UsosQueCambiariaDeDestino no lo miraba (M01 con la unidad LISTADA
            // por el otro proyecto; revisor de la 1.38, medido: imprimia 19 7 y paso a 19 19)
            if AConElNuevo <> nil then
              AConElNuevo.Add(Ruta);
          end;
        end;
        // ...y los fuentes de las carpetas de su search path, sin entrar en las de debajo: dcc los compila
        // sin que nadie los liste. Los que escriben el nombre; y los que ademas no nombran la unidad del
        // simbolo, aparte (SinNombrarla): pueden usar un miembro suyo por una variable de otra unidad
        // (Cliente.Nombre), pero lo suyo casi siempre es un homonimo. Un .inc no: nunca la nombra, la nombra
        // quien lo incluye (el rename se aplicaba y el proyecto no compilaba, medido).
        // Las del nuestro y las de cada proyecto que usa la unidad: el search path de los otros no se miraba, y
        // un rename con allroots=true decia applicable, con su carpeta en scope, y lo dejaba sin compilar (M02
        // de la auditoria de la 1.37, medido). Una local no sale de su rutina: ninguna
        var SuUnidad := (if TieneExtension(TargetPath, ['.pas']) then
          PatronIdentEntero(UltimoTrozo(TPath.GetFileNameWithoutExtension(TargetPath))) else '');
        for var K := -1 to (if LocalIni < 0 then High(Consumen) else -2) do
        begin
          if (K >= 0) and RutaEnLista(Consumen[K], [Nuestro.Dproj]) then
            Continue;
          var Quien := (if K < 0 then Nuestro else LoQueCompilaElProyecto(Consumen[K]));
          if K >= 0 then
            Consumidores := Consumidores + [Quien];
          for var C in Quien.DondeBuscar(Quien.Carpetas, [TargetPath]) do
          begin
            if CarpetasVistas.IndexOf(C) >= 0 then
              Continue;
            CarpetasVistas.Add(C);
            if not EsNuestro(C) or not TDirectory.Exists(C) then
              Continue;
            var Suyos: TArray<string> := [];
            for var E in EntradasConDatos(C, False) do
              if E.EsFicheroLlano and EsRutaDeFuente(E.Ruta) and (Vistas.IndexOf(E.Ruta) < 0) then
              begin
                Vistas.Add(E.Ruta);
                Suyos := Suyos + [E.Ruta];
              end;
            var Textos := TextosDe(C, Suyos);
            var Alguno := False;
            for var N := 0 to High(Suyos) do
            begin
              // (uno que no se lee cuenta: abajo se dice)
              if Textos[N].Leido then
              begin
                if (AConElNuevo <> nil) and TRegEx.IsMatch(Textos[N].Texto, PatronIdentEntero(ANuevo), [roIgnoreCase]) then
                  AConElNuevo.Add(Suyos[N]);
                if not TRegEx.IsMatch(Textos[N].Texto, PatronIdentEntero(Ident), [roIgnoreCase]) then
                  Continue;
                if (SuUnidad <> '') and not TieneExtension(Suyos[N], ['.inc']) and
                   not TRegEx.IsMatch(Textos[N].Texto, SuUnidad, [roIgnoreCase]) then
                  SinNombrarla := SinNombrarla + [Suyos[N]];
              end;
              AllFiles.Add(Suyos[N]);
              Alguno := True;
            end;
            if Alguno then
              ScopeDirs := ScopeDirs + [C];
          end;
        end;
      finally
        Vistas.Free;
        CarpetasVistas.Free;
      end;
    finally
      Dirs.Free;
    end;
    if LocalIni >= 0 then
    begin
      AllFiles.Clear;
      AllFiles.Add(TargetPath);
      ScopeDirs := [TPath.GetDirectoryName(TargetPath)];
    end;
    Scanned := AllFiles.Count;
    // los usos que pasan del tope de candidatos: ni se preguntan ni se callan. Se cortaba el paseo ahi
    // sin decirlo, y un rename de 450 usos cambio 400 con applicable (D1 de cierre-1-37-0, medido)
    var SinJuzgar := 0;
    // (ASoloSuProyecto) los ficheros con ese nombre que no son nuestros
    var Ajenos: TArray<string> := nil;
    // ...y (al renombrar) los sitios con ese nombre de los nuestros que no nombran la unidad del simbolo: los que
    // el motor no supo decir y los que son otro
    var Aparte: TArray<TJuzgado> := nil;

    for F in AllFiles do
    begin
      // uno que no se deje leer (cogido por otro proceso) tumbaba la llamada
      // entera: se salta y se DICE, que una referencia ahi no estaria
      try
        Text := TLspClient.LoadSourceText(F);
      except
        Ilegibles := Ilegibles + [F];
        Inc(SinLeer);
        Continue;
      end;
      // lo que no es de este rename: con un proyecto solo, lo que el no compila; con su project group, lo que no
      // compila NINGUNO del grupo. Con grupo este filtro no corria: un fuente suelto bajo la carpeta del proyecto
      // que escribia el nombre se le preguntaba al motor, y negaba el rename (RENAME-018, RENAME-017) lo que sin
      // grupo iba a otherFiles (rev6 de la 1.38, medido contra lo de antes). Lo de otro proyecto del grupo sigue
      // como estaba: lo juzga su motor
      if (ASoloSuProyecto or (ADelGrupo <> nil)) and
         TRegEx.IsMatch(Text, PatronIdentEntero(Ident), [roIgnoreCase]) and
         not RutaEnLista(F, [TargetPath, FullPath]) and not Nuestro.Compila(F) and
         (ASoloSuProyecto or not AlgunoDeSuGrupoLaCompila(F)) then
      begin
        Ajenos := Ajenos + [F];
        Continue;
      end;
      // lo que es codigo lo dice EL lexico (Lsp.Pascal): la vista del codigo
      // tiene el mismo largo y los mismos saltos, y un identificador es
      // codigo si su primera letra sigue en ella. Aqui habia una copia del
      // lexico (MarcaCodigo, 2026-09-21); el censo del 2-oct-2026 las junto
      var Vista := CodigoPascal(Text);
      // la vista de sus CADENAS, solo si el fichero trae una mencion
      var Cadenas: TStringList := nil;
      Lines := TStringList.Create;
      VistaLines := TStringList.Create;
      try
        Lines.Text := Text;
        VistaLines.Text := Vista;
        var IdentPlegado := SinMayusculas(Ident);
        for I := 0 to Lines.Count - 1 do
        begin
          if (LocalIni >= 0) and ((I < LocalIni) or (I > LocalFin)) then
            Continue;
          LineText := Lines[I];
          VistaLine := VistaLines[I];
          // plegada UNA vez por linea, como en delphi_search: en cada vuelta
          // era cuadratico en una linea larga (revisor de regresiones de la 1.29)
          var LineaPlegada := SinMayusculas(LineText);
          ScanCol := 1;
          repeat
            P := Pos(IdentPlegado, LineaPlegada, ScanCol);
            if P = 0 then
              Break;
            // word boundaries; y si el identificador es una palabra reservada
            // (&Begin), sin su & - ni un punto delante - es la PALABRA: cada
            // begin del proyecto salia candidato sin verificar (medido el
            // 14-oct, punto 6 de la 1.18.2). EL lexico (EsPalabraReservada); la
            // palabra entera, EL de Lsp.Pascal (P6 de la 1.33)
            if EsIdentificadorEnteroEn(LineText, P, Length(Ident)) and
               not (EsPalabraReservada(Ident) and
                    ((P = 1) or not CharInSet(LineText[P - 1], ['&', '.']))) then
            begin
              Cand.Path := F;
              Cand.Line := I;
              Cand.Col := P - 1;
              Cand.Text := LineText;
              // Codigo, o solo una mencion. Y una mencion ya no gasta
              // presupuesto de candidatos ni hace abrir un fichero para
              // validarla: ese era el otro coste, callado, de meterlas en
              // el mismo saco que lo que no se pudo comprobar.
              if (P <= Length(VistaLine)) and (VistaLine[P] <> ' ') then
              begin
                if Candidates.Count < AMaxCandidates then
                  Candidates.Add(Cand)
                else
                  Inc(SinJuzgar);
              end
              else
              begin
                // en una cadena lo dice EL lexico (VistaPascal de cpCadena):
                // rename solo miraba las cadenas de los ficheros que tocaba, y
                // una en OTRA unidad pasaba como prosa (Hermes, 1.20)
                if Cadenas = nil then
                begin
                  Cadenas := TStringList.Create;
                  Cadenas.Text := VistaPascal(Text, [cpCadena]);
                end;
                var EnCadena := (I < Cadenas.Count) and (P <= Length(Cadenas[I])) and (Cadenas[I][P] <> ' ');
                // (un COMENTARIO de un fichero que ni nombra la unidad no habla de este simbolo: 19 "doble clic"
                // de una libreria del search path eran menciones de TCalc.Doble, y el rename avisaba de ellas)
                if EnCadena or not RutaEnLista(F, SinNombrarla) then
                  Menciones.Add(Cand);
                if EnCadena then
                begin
                  Inc(MencionesEnCadena);
                  // la cadena entera de esa linea, como la lee el compilador, lexada
                  // con su CONTEXTO: la linea de la vista de cadenas, no la cruda (D2 de
                  // los revisores de la 1.33: tras un comentario { de varias lineas con
                  // un apostrofo, FindComponent('Edit1') salia como codigo)
                  // (la de uno que no nombra la unidad es una mencion: FieldByName('Nombre') en una carpeta
                  // comun negaba el rename de una propiedad Nombre que no tiene que ver)
                  if CadenaQueNombra(CadenaDeLaColumna(Cadenas[I], P), Ident) and not RutaEnLista(F, SinNombrarla) then
                    NombresEnCadena.Add(Cand);
                end;
              end;
            end;
            ScanCol := P + Length(Ident);
          until False;
        end;
      finally
        Lines.Free;
        VistaLines.Free;
        Cadenas.Free;
      end;
    end;

    // Validate candidates with definition(), bounded by AMaxFiles.
    Confirmed := TJSONArray.Create;
    Unverified := TJSONArray.Create;
    Rejected := 0;
    RejectedArr := TJSONArray.Create;
    Juzgados := TList<TJuzgado>.Create;
    Vistos := TList<TJuzgado>.Create;
    FilesOpened := 0;
    MotoresMuertos := 0;
    OpenedFiles := TDictionary<string, Boolean>.Create;
    var ListaMiProyecto := TDictionary<string, Boolean>.Create; // fichero -> lo lista el proyecto del objetivo
    var SinAbrir := 0; // los de "unverified" que no se preguntaron: su fichero paso del tope
    var SinResolver := 0; // ...y los que si, y el motor no contesto nada (R6 de la 1.38: no se decia por que)
    try
      // el proyecto del objetivo: con el se compara el de cada candidato
      var MiProyecto := Session.FindDproj(FullPath);
      for var Va := 0 to Candidates.Count - 1 do
      begin
        Cand := Candidates[Va];
        VaPor(MsgFmt(SF_VA_USO_FMT, [Va + 1, Candidates.Count]));
        // un candidato cuya ruta no se le puede NOMBRAR al motor (medio
        // caracter: LSP-044) se queda sin verificar, con su motivo, y los
        // demas siguen; el nombrador escribia U+FFFD y el motor contestaba de
        // otra ruta (W5 del revisor de cierre)
        var SinUri := TLspClient.RutaSinUri(Cand.Path);
        if SinUri <> '' then
        begin
          var UObj := CandidateJson(Cand);
          UObj.AddPair('note', SinUri);
          Unverified.Add(UObj);
          Continue;
        end;
        // el que solo compila otro proyecto lo juzga el motor del suyo, abajo
        var J := Default(TJuzgado);
        J.C := Cand;
        J.Veredicto := vSinResolver;
        var DeOtro := DelConsumidor(Cand.Path);
        if DeOtro >= 0 then
        begin
          J.Suyo := Consumidores[DeOtro].Dproj;
          Vistos.Add(J);
          Continue;
        end;
        var SinAbrirlo := not OpenedFiles.ContainsKey(ClaveDeRuta(Cand.Path));
        if SinAbrirlo then
        begin
          if FilesOpened >= AMaxFiles then
          begin
            Unverified.Add(CandidateJson(Cand));
            Inc(SinAbrir);
            Continue;
          end;
          OpenedFiles.Add(ClaveDeRuta(Cand.Path), True);
          Inc(FilesOpened);
        end;
        JuzgaYSigue(J, SinAbrirlo);
        Vistos.Add(J);
      end;
      VaPor('');
      // ...y el que calla, si otra aparicion lo senala, es la declaracion de esa (abajo)
      for var Visto in Vistos do
      begin
        var J := Visto;
        // (los de un consumidor los juzga el motor de su proyecto, abajo)
        if J.Suyo <> '' then
        begin
          Juzgados.Add(J);
          Continue;
        end;
        Cand := J.C;
        if (J.Veredicto = vSinResolver) and LaSenalaOtro(Cand) then
        begin
          J.Veredicto := vOtro;
          J.Uri := TLspClient.PathToUri(Cand.Path);
          J.Linea := Cand.Line;
        end;
        // en uno que no nombra la unidad, un homonimo no estorba (no niega un rename); y lo que el motor no
        // sabe decir no lo niega: el fichero se nombra
        if (J.Veredicto in [vOtro, vSinResolver]) and RutaEnLista(Cand.Path, SinNombrarla) and
           (ASoloSuProyecto or (J.Veredicto = vOtro)) then
        begin
          if ANuevo <> '' then
            Aparte := Aparte + [J];
          Continue;
        end;
        if J.Veredicto = vSinResolver then
        begin
          // ...salvo en un fichero que el nuestro NO compila y otro de su project group si: nuestro motor no tiene
          // con que resolverlo, y lo juzga el del suyo, abajo. Un miembro de una clase de ese proyecto que se
          // llamaba igual negaba el rename (RENAME-018), y sin el grupo no (segunda pasada de revisores de la 1.38,
          // medido; con la 1.37.0 se renombraba)
          if (ADelGrupo <> nil) and not Nuestro.Compila(Cand.Path) then
          begin
            J.Suyo := Session.FindDproj(Cand.Path);
            if (J.Suyo <> '') and not RutaEnLista(J.Suyo, [MiProyecto]) then
            begin
              Juzgados.Add(J);
              Continue;
            end;
          end;
          var UObj := CandidateJson(Cand);
          if J.MatoAlMotor then
            UObj.AddPair('note', MsgText(SN_REFS_EL_MOTOR_MURIO))
          else if J.SinPreguntar then
            UObj.AddPair('note', MsgText(SN_REFS_SIN_PREGUNTAR));
          Unverified.Add(UObj);
          if not J.SinPreguntar then
            Inc(SinResolver);
          Continue;
        end;
        // su proyecto, cuando es OTRO: lo juzga ademas su motor, abajo
        J.Suyo := (if ASoloSuProyecto then '' else Session.FindDproj(Cand.Path));
        if RutaEnLista(J.Suyo, [MiProyecto]) then
          J.Suyo := '';
        // ...salvo si el proyecto del objetivo LISTA ese fichero (su .dpr lo
        // nombra por su ruta, EL juez de FindDproj): una unidad compartida es
        // de los dos y el motor que pregunta ya es el de un proyecto suyo.
        // FindDproj da el primero que la nombra, y arrancaba ese motor para
        // nada (R2 de test_ronda16_menores, de la 1.13.0, roja desde B1). Uno
        // que no se deja leer no la lista: se pregunta al suyo
        if (J.Suyo <> '') and (MiProyecto <> '') then
        begin
          var Lista: Boolean;
          if not ListaMiProyecto.TryGetValue(ClaveDeRuta(Cand.Path), Lista) then
          begin
            try
              Lista := ProyectoListaUnidad(MiProyecto, Cand.Path);
            except
              Lista := False;
            end;
            ListaMiProyecto.Add(ClaveDeRuta(Cand.Path), Lista);
          end;
          if Lista then
            J.Suyo := '';
        end;
        J.Juez := '';
        Juzgados.Add(J);
      end;

      // B1 de la 1.28 (Hermes, luna y Qwen el 4-nov: dos proyectos con
      // nombres por defecto, el segundo en una subcarpeta del primero). Una
      // linea de OTRO proyecto la resolvio el motor del objetivo con unos
      // ajustes que no son los suyos: un parecido podia ser este simbolo visto
      // desde su proyecto (rename lo negaba siempre, RENAME-017), y una
      // confirmada podia ser OTRO para el (en vivo el 5-nov: AppTres compila su
      // propia copia de UCalc y el motor de AppUno daba su llamada a Doble por
      // nuestra: el rename la habria renombrado y AppTres no compilaria). EL
      // juez de una linea es el motor de SU proyecto, el que le da la sesion
      // (FindDproj, como a toda tool), y su respuesta manda. Uno del MISMO
      // proyecto o de ninguno se queda con la del motor del objetivo, el unico
      // juez que tiene (y sus parecidos siguen negando un rename). Medido el
      // 5-nov (B1Rename del sandbox): el motor de AppDos dice de su Doble lo
      // mismo que el de AppUno.
      var SinJuez: TArray<string> := [];        // proyectos cuyo motor no se pudo tener
      var AbiertosFuera: TArray<string> := [];  // ficheros abiertos en el motor de su proyecto
      for I := 0 to Juzgados.Count - 1 do
      begin
        var J := Juzgados[I];
        if (J.Suyo = '') or RutaEnLista(J.Suyo, SinJuez) then
          Continue;
        // con su propio tope (AMaxFiles), aparte del de arriba: cada fichero, una vez
        if not RutaEnLista(J.C.Path, AbiertosFuera) then
        begin
          if Length(AbiertosFuera) >= AMaxFiles then
            Continue;
          AbiertosFuera := AbiertosFuera + [J.C.Path];
        end;
        var Ajustes: string;
        var Motor: TLspClient := nil;
        var DeOtro := DelConsumidor(J.C.Path);
        try
          if DeOtro >= 0 then
          begin
            Motor := Session.AcquireFor(Consumidores[DeOtro].Principal, Ajustes);
            Session.AbreEn(Motor, J.C.Path);
          end
          else
            Motor := Session.AcquireFor(J.C.Path, Ajustes);
        except
          // el motor de su proyecto no se pudo tener (no arranca, su carpeta
          // se va): sin juez, y no se le vuelve a pedir
          SinJuez := SinJuez + [J.Suyo];
          Continue;
        end;
        // el MISMO motor es el mismo proyecto, se escriba como se escriba su
        // ruta: su respuesta es la de arriba
        if (Motor = Client) and (DeOtro < 0) then
        begin
          J.Suyo := '';
          Juzgados[I] := J;
          Continue;
        end;
        var SuCadena := Cadena;
        if DeOtro >= 0 then
          // (el motor de un proyecto se puede retirar y volver: la cadena es de UNO)
          if not CadenasDeOtros.TryGetValue(DeOtro, SuCadena) or (SuCadena.Client <> Motor) then
          begin
            SuCadena := TCadenaPorElMotor.Create(Motor);
            SuCadena.Alcance := AlcanceDelProyecto(Consumidores[DeOtro]);
            CadenasDeOtros.AddOrSetValue(DeOtro, SuCadena);
          end;
        var Uri: string;
        var Linea: Integer;
        var Veredicto := vSinResolver;
        try
          Veredicto := Juzga(Motor, SuCadena, J.C, Uri, Linea);
        except
          // un motor parado a medias: con un tope de motores ([Server]
          // MaxEngines) tener el suyo puede retirar el del objetivo, que es el
          // que juzga la familia. Sin juez
          SinJuez := SinJuez + [J.Suyo];
          Continue;
        end;
        if Veredicto <> vSinResolver then
        begin
          J.Veredicto := Veredicto;
          J.Uri := Uri;
          J.Linea := Linea;
          J.Juez := J.Suyo;
          Juzgados[I] := J;
        end;
      end;

      // lo que queda de cada uno, en el orden del barrido (los parecidos, abajo)
      for var J in Juzgados do
        if J.Veredicto in [vMismo, vPariente] then
        begin
          if (J.Suyo <> '') and (J.Juez = '') then
          begin
            // de OTRO proyecto, y el motor de ese no contesto: "es este" lo
            // dijo el del objetivo, con unos ajustes que no son los suyos
            var UObj := CandidateJson(J.C);
            UObj.AddPair('note', MsgFmt(SN_REFS_SU_PROYECTO_NO_CONTESTA_FMT, [J.Suyo]));
            Unverified.Add(UObj);
            Continue;
          end;
          var CObj: TJSONObject;
          if J.Veredicto = vPariente then
          begin
            CObj := ParienteJson(J.C, J.Uri, J.Linea);
            Familia := True;
          end
          else
            CObj := CandidateJson(J.C);
          if J.Juez <> '' then
            CObj.AddPair('project', J.Juez);
          Confirmed.Add(CObj);
        end
        else if J.Veredicto = vSinResolver then
        begin
          // (solo los de un consumidor llegan aqui sin veredicto: su motor no contesto)
          var SObj := CandidateJson(J.C);
          SObj.AddPair('note', MsgFmt(SN_REFS_SOLO_DE_OTRO_SIN_JUZGAR_FMT, [J.Suyo]));
          Unverified.Add(SObj);
        end;

      Result := TJSONObject.Create;
      Result.AddPair('identifier', Ident);
      Entry := TJSONObject.Create;
      Result.AddPair('definition', Entry);
      Entry.AddPair('path', TLspClient.UriToPath(TargetUri));
      // como cada hit (CandidateJson): SP_LSP_CHARACTER manda usar el
      // character0 de un hit, y la definicion no lo traia (V210)
      PonPosicion(Entry, TargetLine, TargetCol);
      Result.AddPair('confirmed', Confirmed);
      Result.AddPair('unverified', Unverified);
      // Menciones: el nombre esta escrito ahi, pero en prosa. No son
      // referencias y NO bloquean un rename - que es exactamente lo que
      // hacian mientras caian en "unverified". Se listan igual, acotadas:
      // quien renombra suele querer repasar los comentarios a mano, y el
      // "nunca se tiran en silencio" que promete la tool vale tambien aqui.
      Result.AddPair('mentionsCount', TJSONNumber.Create(Menciones.Count));
      if MencionesEnCadena > 0 then
        Result.AddPair('stringMentionsCount', TJSONNumber.Create(MencionesEnCadena));
      if NombresEnCadena.Count > 0 then
      begin
        Result.AddPair('nameStringsCount', TJSONNumber.Create(NombresEnCadena.Count));
        var NomArr := TJSONArray.Create;
        Result.AddPair('nameStrings', NomArr);
        for var Nom in NombresEnCadena do
        begin
          if NomArr.Count >= 25 then
            Break;
          NomArr.AddElement(CandidateJson(Nom));
        end;
      end;
      if Menciones.Count > 0 then
      begin
        var MenArr := TJSONArray.Create;
        Result.AddPair('mentions', MenArr);
        for var Men in Menciones do
        begin
          if MenArr.Count >= 25 then
            Break;
          MenArr.AddElement(CandidateJson(Men));
        end;
        Result.AddPair('mentionsNote', MsgFmt(SN_REFS_MENTIONS_FMT,
          [Menciones.Count, MenArr.Count]));
      end;
      if Familia then
        Result.AddPair('familyNote', MsgText(SN_REFS_FAMILY_NOTE));
      // Every rejection is LISTED, never just counted. The tool's own
      // description promises leftovers are never silently dropped, and
      // a bare count is precisely what hid the bug above from view
      // (rejectedHomonyms: 3, rejected: []).
      // ...pero LISTADOS, no VOLCADOS. Con un identificador corto (una
      // variable local "F") salen cientos: 212 homonimos con su ruta y
      // su texto entero hicieron una respuesta de 78 KB que el cliente
      // MCP rechazo ENTERA por pasarse de tokens - o sea que el agente
      // no vio ni las 8 referencias buenas. Medido el 2026-09-20 por un
      // agente auditor. Se listan los primeros y se dice cuantos hay.
      // Un rechazado lo es porque resolvio a OTRA definicion; uno declarado
      // en el interface e implementado abajo resuelve a dos lineas de su
      // fichero, y las dos son el simbolo (el gemelo, en Juzga): tomarlo por
      // parecido dejaba todo rename sin aplicar (lo cazo la bateria).
      // Primero los que solo juzgo un motor: son los que niegan un rename
      // (RENAME-017), y con mas de 25 tienen que ser ellos los que se vean;
      // luego los que confirma su proyecto (B1 de la 1.28)
      Rejected := 0;
      var PorSuProyecto := 0;
      for var Vuelta := 0 to 1 do
        for var J in Juzgados do
          if (J.Veredicto = vOtro) and ((J.Juez = '') = (Vuelta = 0)) then
          begin
            Inc(Rejected);
            if J.Juez <> '' then
              Inc(PorSuProyecto);
            // (a quien renombra, TODOS: se los da al compilador, y los de detras del corte seguian negando sin que
            // nadie los mirase - un metodo con mas de 25 tocayos, Add o Clear en cualquier proyecto; rev5 de la 1.38)
            if (RejectedArr.Count < 25) or (ANuevo <> '') then
            begin
              var RObj := DeOtroJson(J);
              if J.Juez <> '' then
                RObj.AddPair('project', J.Juez);
              RejectedArr.AddElement(RObj);
            end;
          end;
      Result.AddPair('rejectedHomonyms', TJSONNumber.Create(Rejected));
      if PorSuProyecto > 0 then
        Result.AddPair('rejectedByTheirProject', TJSONNumber.Create(PorSuProyecto));
      Result.AddPair('rejected', RejectedArr);
      if Rejected > RejectedArr.Count then
        Result.AddPair('rejectedNote', MsgFmt(SN_REFS_REJECTED_CAP_FMT,
          [RejectedArr.Count, Rejected]));
      // los leidos de verdad, como delphi_search (revisor 7, B1)
      Result.AddPair('filesScanned', TJSONNumber.Create(Scanned - SinLeer));
      // ...y los usos en los FORMS: un .dfm/.fmx enlaza por NOMBRE (OnClick =
      // Button1Click) y el compilador no lo ve. rename los veia y bloqueaba
      // (RENAME-019) mientras references no los listaba, y quien media el
      // impacto con references contaba de menos (Sonnet, validacion de la
      // 1.21.1). EL paseo de rename (UsosEnDisenadores), sobre la unidad de la
      // definicion y las de los confirmados
      var UnidadesConUsos: TArray<string> := [TLspClient.UriToPath(TargetUri)];
      for var V in Confirmed do
        if (V is TJSONObject) and (TJSONObject(V).GetValue('path') <> nil) and
           not RutaEnLista(TJSONObject(V).GetValue('path').Value, UnidadesConUsos) then
          UnidadesConUsos := UnidadesConUsos + [TJSONObject(V).GetValue('path').Value];
      var IlegiblesDeForms: TArray<string>;
      var LosDemas: TArray<string> := nil;
      for var Otro in Consumidores do
        LosDemas := LosDemas + [Otro.Dproj];
      var EnForms := UsosEnDisenadores(FullPath, Ident, UnidadesConUsos, IlegiblesDeForms, LosDemas);
      Ilegibles := Ilegibles + IlegiblesDeForms;
      if Length(EnForms) > 0 then
      begin
        var DsgArr := TJSONArray.Create;
        Result.AddPair('designer', DsgArr);
        for var U in EnForms do
          if DsgArr.Count < 25 then
          begin
            var Fila := CandidateJson(U);
            DsgArr.AddElement(Fila);
            if EnCadenaDeForm(U) then
              Fila.AddPair('inString', TJSONBool.Create(True));
          end;
        Result.AddPair('designerNote', MsgFmt(SN_REFS_DESIGNER_FMT, [Length(EnForms), DsgArr.Count]));
      end;
      // ...y lo que la cadena no pudo leer (un fichero al que llevo el motor)
      Ilegibles := Ilegibles + Cadena.Ilegibles;
      if Length(Ilegibles) > 0 then
      begin
        var IleArr := TJSONArray.Create;
        Result.AddPair('unreadable', IleArr);
        // una vez cada uno, y acotada como mentions (revisor 7, B2): la nota
        // dice cuantos son
        var Distintos: TArray<string> := [];
        for var Ile in Ilegibles do
          if not RutaEnLista(Ile, Distintos) then
            Distintos := Distintos + [Ile];
        for var Ile in Distintos do
          if IleArr.Count < 25 then
            IleArr.Add(Ile);
        Result.AddPair('unreadableNote', MsgFmt(SN_REFS_ILEGIBLES_FMT, [Length(Distintos)]));
      end;
      Result.AddPair('candidates', TJSONNumber.Create(Candidates.Count));
      if SinAbrir > 0 then
        Result.AddPair('unverifiedNote', MsgFmt(SN_REFS_SIN_ABRIR_FMT, [SinAbrir, AMaxFiles]));
      if SinResolver > 0 then
        Result.AddPair('unresolvedNote', MsgFmt(SN_REFS_SIN_RESOLVER_FMT, [SinResolver]) + SinProyecto);
      if (LocalIni < 0) and (LugarDeLecturaDenegado(TargetPath, [ltJaula]) = '') and NingunoLaCompila(TargetPath) then
        Result.AddPair('noProjectNote', MsgText(SN_REFS_SIN_PROYECTO));
      if SinJuzgar > 0 then
      begin
        Result.AddPair('notChecked', TJSONNumber.Create(SinJuzgar));
        Result.AddPair('notCheckedNote', MsgFmt(SN_REFS_SIN_JUZGAR_FMT, [SinJuzgar, Candidates.Count]));
      end;
      if LocalIni >= 0 then
        Result.AddPair('localTo', TJSONObject.Create
          .AddPair('routine', LocalDe)
          .AddPair('fromLine', TJSONNumber.Create(LocalIni + 1))
          .AddPair('toLine', TJSONNumber.Create(LocalFin + 1)));
      // WHERE we looked. "filesScanned: 4" says how many, never which, and a
      // caller cannot tell a complete answer from one that stopped at the
      // project's own folder (field round 11).
      var ScopeArr := TJSONArray.Create;
      Result.AddPair('scope', ScopeArr);
      for var SD in ScopeDirs do
        ScopeArr.Add(SD);
      // ...y donde NO: las raices de otra unidad de disco (R2 de la 1.35)
      if Length(RaicesSaltadas) > 0 then
      begin
        var SaltArr := TJSONArray.Create;
        Result.AddPair('skippedRoots', SaltArr);
        for var RS in RaicesSaltadas do
          SaltArr.Add(RS);
        Result.AddPair('skippedRootsNote', MsgFmt(SN_REFS_RAICES_DE_RED_FMT, [Length(RaicesSaltadas)]));
      end;
      // ...y CON QUE proyecto: el motor resuelve con los ajustes de uno, y el
      // alcance sale de el (lista de pendientes de la 1.21: salia el scope y
      // no de quien era)
      var Proyecto := ProyectoDeLosAjustes(Settings);
      if Proyecto <> '' then
        Result.AddPair('project', Proyecto);
      // de uno que SI lleva usos confirmados se dice el sitio, no el fichero: otherFiles es lo que no se toca, y
      // el fichero salia ahi y en changes a la vez (dirigido de Hermes de la r2 de la 1.38: Pon(Saldo: Integer)
      // en el interface, con Cliente.Saldo := Saldo debajo). Y TODOS los de ese fichero: primero los que no se
      // saben, luego los que son otro, con el que son (la r3: el segundo Saldo de esa linea, que es el parametro,
      // no salia, y RENAME-039 decia que quedaban dos)
      var Quedan := TJSONArray.Create;
      Result.AddPair('keptPlaces', Quedan);
      var Cuantos := 0;
      for var Vuelta in [vSinResolver, vOtro] do
      for var A in Aparte do
      begin
        if A.Veredicto <> Vuelta then
          Continue;
        var SeEscribe := False;
        for var J in Juzgados do
          if (J.Veredicto in [vMismo, vPariente]) and SameFileName(J.C.Path, A.C.Path) then
          begin
            SeEscribe := True;
            Break;
          end;
        if SeEscribe then
        begin
          Inc(Cuantos);
          if Quedan.Count < 25 then
            Quedan.AddElement(if Vuelta = vOtro then DeOtroJson(A) else CandidateJson(A.C));
        end
        else if (Vuelta = vSinResolver) and not RutaEnLista(A.C.Path, Ajenos) then
          Ajenos := Ajenos + [A.C.Path];
      end;
      if Cuantos = 0 then
        Result.RemovePair('keptPlaces').Free
      else
        Result.AddPair('keptPlacesNote', MsgFmt(SN_RENAME_SITIOS_QUE_QUEDAN_FMT, [Cuantos, Quedan.Count]));
      if Length(Ajenos) > 0 then
      begin
        var AjenosArr := TJSONArray.Create;
        Result.AddPair('otherFiles', AjenosArr);
        // (los primeros: es un aviso, y una carpeta comun puede tener cientos)
        for var A in Copy(Ajenos, 0, 25) do
          AjenosArr.Add(A);
        Result.AddPair('otherFilesCount', TJSONNumber.Create(Length(Ajenos)));
      end;
    finally
      OpenedFiles.Free;
      ListaMiProyecto.Free;
      Juzgados.Free;
      Vistos.Free;
    end;
  finally
    Candidates.Free;
    Menciones.Free;
    NombresEnCadena.Free;
    AllFiles.Free;
    DeQuienEs.Free;
    CadenasDeOtros.Free;
    Cadena.Free;
  end;
  ASeMovio := (DiskStamp(FullPath) <> SelloPedido) or (DiskStamp(TargetPath) <> SelloObjetivo);
  finally
    Client.Suelta;
  end;
end;

{ Si el fichero que se pregunta o el que declara el simbolo cambio mientras se contestaba - otro agente lo edito -,
  se contesta OTRA vez, una: los candidatos se leyeron de un texto y el motor los juzgo con otro, y salian todos de
  "otro simbolo" (medido el 24-dic-2026 con un agente editando la unidad cada segundo: 10 de 155 llamadas). No es
  un cerrojo: lo que se escriba durante la repeticion se queda como salga, y los demas ficheros no se miran }
function FindDelphiReferences(const AFilePath: string;
  ALine, ACharacter: Integer; ATodasLasRaices: Boolean;
  AMaxFiles, AMaxCandidates: Integer; ASoloSuProyecto: Boolean; const ANuevo: string;
  AConElNuevo: TStrings; const ADelGrupo: TArray<string>): TJSONObject;
var
  SeMovio: Boolean;
begin
  Result := ReferenciasDeUnaVez(AFilePath, ALine, ACharacter, ATodasLasRaices, AMaxFiles, AMaxCandidates,
    ASoloSuProyecto, ANuevo, AConElNuevo, ADelGrupo, SeMovio);
  if not SeMovio then
    Exit;
  FreeAndNil(Result);
  if AConElNuevo <> nil then
    AConElNuevo.Clear;
  Result := ReferenciasDeUnaVez(AFilePath, ALine, ACharacter, ATodasLasRaices, AMaxFiles, AMaxCandidates,
    ASoloSuProyecto, ANuevo, AConElNuevo, ADelGrupo, SeMovio);
  if SeMovio then
    Result.AddPair('changedNote', MsgText(SN_REFS_SE_MOVIO));
end;

function UsosEnDisenadores(const AFilePath, AIdent: string; const AUnidades: TArray<string>;
  out AIlegibles: TArray<string>; const ALosDemas: TArray<string>): TArray<TCandidate>;
var
  Lista, Lineas: TStringList;
  Texto, Enc, Root, Patron: string;
  Uso: TCandidate;
begin
  Result := [];
  AIlegibles := [];
  Patron := '(?i)' + PatronIdentEntero(AIdent);
  // compilada UNA vez por llamada: TRegEx.Matches con el patron como texto la compilaba
  // en CADA linea de cada form de la raiz - medido el 16-dic-2026, 20 forms y 42.121
  // lineas: leerlos 16-32 ms y la regex 9,3 s, casi todo un delphi_references (la
  // trampa de F1 de la 1.35, en otro sitio). Local: una TRegEx no se comparte entre hilos
  var RUso := TRegEx.Create(Patron);
  // sin repetir COMO NTFS: un TStringList compara con el locale y juntaba dos
  // designers que el disco separa, y el rename se saltaba el segundo (C5 del
  // cierre de la 1.26)
  Lista := TListaDeRutas.Create;
  Lineas := TStringList.Create;
  try
    // el hermano de cada unidad con usos...
    for var U in AUnidades do
      for var D in DesignersDeUnidad(U) do
        if TFile.Exists(D) and (Lista.IndexOf(D) < 0) then
          Lista.Add(D);
    // ...y todos los de la raiz del motor: UN paseo con las dos mascaras (8.3
    // de la 1.18.0: eran dos, uno por extension, cada uno con su purga de la
    // papelera al pasar)
    Root := TLspSession.Instance.RaizDelMotor(TPath.GetFullPath(AFilePath));
    if (Root <> '') and TDirectory.Exists(Root) then
      for var D in WalkBajoLaRaiz(Root, MascarasDe(DESIGNER_EXTS)) do
        if Lista.IndexOf(D) < 0 then
          Lista.Add(D);
    // ...y los de las otras carpetas del proyecto (App\ con el .dproj y sus forms en ..\Source\): un form
    // HEREDADO ata un metodo de su base (OnClick = X) sin que su unidad lo escriba, y el rename lo dejaba
    // sin cargar diciendo applied (revisor de la 1.37, medido)
    // (y los de los demas proyectos que la usan: con allroots=true se quedaba en su form el DataSource = DM.DS1
    // de un modulo de datos compartido, sin decirlo, y la rejilla salia vacia al ejecutar; revisor de la 1.38)
    var Quienes: TArray<TLoQueCompila> := [LoQueCompila(TPath.GetFullPath(AFilePath))];
    for var Otro in ALosDemas do
      if not RutaEnLista(Otro, [Quienes[0].Dproj]) then
        Quienes := Quienes + [LoQueCompilaElProyecto(Otro)];
    for var Quien in Quienes do
      for var C in Quien.DondeBuscar(Quien.CarpetasConLoSuyo, AUnidades + [AFilePath]) do
        if EsNuestro(C) and TDirectory.Exists(C) and ((Root = '') or not RutaDentroDe(Root, C)) then
          for var E in EntradasConDatos(C, False) do
            if E.EsFicheroLlano and EsRutaDeDesigner(E.Ruta) and (Lista.IndexOf(E.Ruta) < 0) and
               Quien.Compila(UnidadDeDesigner(E.Ruta)) then
              Lista.Add(E.Ruta);
    for var P in Lista do
    begin
      // un designer cogido por otro proceso tumbaba el rename: no se sabe si
      // lo nombra (revisor 7, M3)
      try
        // EL lector de un designer (TextoDeDesigner): un .dfm binario se leia
        // como texto y sus usos salian con los bytes del binario por texto, o
        // no salian si el byte de al lado era una letra (EH5 del revisor de
        // la 1.29). Su linea es la del texto que da to-text; un binario danado
        // no se sabe si lo nombra
        if TextoDeDesigner(P, Texto, Enc) <> '' then
        begin
          AIlegibles := AIlegibles + [P];
          Continue;
        end;
      except
        AIlegibles := AIlegibles + [P];
        Continue;
      end;
      Lineas.Text := Texto;
      for var I := 0 to Lineas.Count - 1 do
        for var M in RUso.Matches(Lineas[I]) do
        begin
          Uso.Path := P;
          Uso.Line := I;
          Uso.Col := M.Index - 1;
          Uso.Text := Lineas[I];
          Result := Result + [Uso];
        end;
    end;
  finally
    Lineas.Free;
    Lista.Free;
  end;
end;

{ Si AIdent es de lo que APath ensena a quien la usa: un hijo directo de su
  seccion interface en el arbol del motor (un metodo cuelga de su clase, y una
  rutina solo de implementation no esta). Lo que el motor no dice, cuenta. }
function EnSuInterface(AClient: TLspClient; const APath, AIdent: string): Boolean;
begin
  Result := True;
  try
    var Simbolos := AClient.DocumentSymbols(TLspClient.PathToUri(APath));
    try
      if (Simbolos = nil) or not (Simbolos.GetValue('result') is TJSONArray) then
        Exit;
      for var V in TJSONArray(Simbolos.GetValue('result')) do
        if (V is TJSONObject) and SameText(TJSONObject(V).GetValue<string>('name', ''), 'interface') then
        begin
          Result := False;
          var Hijos := SymChildren(TJSONObject(V));
          if Hijos <> nil then
            for var H in Hijos do
              if (H is TJSONObject) and MismoIdentificador(
                 TRegEx.Match(TJSONObject(H).GetValue<string>('name', ''), PATRON_IDENT).Value, AIdent) then
                Exit(True);
          Exit;
        end;
    finally
      Simbolos.Free;
    end;
  except
    // sigue contando: esto no puede tumbar el rename
  end;
end;

function UsosQueCambiariaDeDestino(const AFilePath, ADefPath, AIdent, ANuevo: string;
  const AEscritos, ACarpetas, AFicheros: TArray<string>; ASoloSuProyecto: Boolean): TJSONArray;
const
  TOPE_FICHEROS = 20;
  TOPE_POR_FICHERO = 5;
var
  Session: TLspSession;
  Client: TLspClient;
  Settings, Texto, Enc, Unidad, Patron: string;
  Vistos: TArray<string>;
  Salida: TJSONArray;
  ElNuestro: TResolutorDeUnidades;

  function PosicionEn(const AUses: TArray<string>; const AResolutor: TResolutorDeUnidades;
    const ANombre: string): Integer;
  begin
    Result := -1;
    for var K := 0 to High(AUses) do
      if AResolutor.MismaUnidad(AUses[K], ANombre) then
        Result := K;
  end;

  { El uso, si con el nombre nuevo cambiaria de destino; nil si no. ASinDestino: hoy no va a ninguna declaracion }
  function MiraElUso(const AFile, ALinea: string; ALine, ACol: Integer; AEnInterface: Boolean;
    out ASinDestino: Boolean): TJSONObject;
  begin
    Result := nil;
    ASinDestino := False;
    var Ves := UsesEnOrden(Texto, AEnInterface);
    // (en el nuestro, UNO: el de un fichero que nadie lista recorre la raiz entera para saber de quien es)
    var Resolutor := (if ASoloSuProyecto then ElNuestro else ResolutorDeUnidades(AFile));
    var PosNueva := PosicionEn(Ves, Resolutor, Unidad);
    if PosNueva < 0 then
      Exit; // no ve la unidad renombrada: sigue con lo suyo
    var Pending: Boolean;
    var Resp := Client.DefinitionResolved(TLspClient.PathToUri(AFile), ALine, ACol + 1, Pending);
    var Destino := '';
    var Reventado := EsFalloInternoDelMotor(Resp.GetValue('error'));
    try
      var Uri: string;
      var LineaDef: Integer;
      if DefinitionLocation(Resp, Uri, LineaDef) then
        Destino := TLspClient.UriToPath(Uri);
    finally
      Resp.Free;
    end;
    if Destino <> '' then
    begin
      if SameFileName(Destino, AFile) then
        Exit; // una declaracion suya gana a cualquier uses
      // un miembro heredado no va por los uses; lo que hoy va por ellos, si la
      // renombrada queda delante, se queda como esta
      Session.AbreEn(Client, Destino);
      if not EnSuInterface(Client, Destino, ANuevo) then
        Exit;
      if PosicionEn(Ves, Resolutor, TPath.GetFileNameWithoutExtension(Destino)) > PosNueva then
        Exit;
    end;
    Result := TJSONObject.Create;
    Result.AddPair('path', AFile);
    PonPosicion(Result, ALine, ACol);
    Result.AddPair('text', ALinea);
    // Pending: el motor lo conoce y no sabe donde se declara (una unidad de la que solo hay .dcu): va a algo. Y si
    // revento por dentro no ha dicho que no vaya a nada: no se sabe
    ASinDestino := (Destino = '') and not Pending and not Reventado;
    if Reventado and (Destino = '') then
      Result.AddPair('resolvedTo', MsgText(SF_REFS_NO_SE_SABE))
    else if not ASinDestino then
      PonResuelto(Result, Destino, -1);
  end;

begin
  Salida := TJSONArray.Create;
  Result := Salida;
  try
    Session := TLspSession.Instance;
    Client := Session.AcquireFor(TPath.GetFullPath(AFilePath), Settings);
    Session.AbreEn(Client, ADefPath);
    if not EnSuInterface(Client, ADefPath, AIdent) then
      Exit;
    var Nuestro := Default(TLoQueCompila);
    if ASoloSuProyecto then
    begin
      Nuestro := LoQueCompila(TPath.GetFullPath(AFilePath));
      ElNuestro := ResolutorDeUnidades(TPath.GetFullPath(AFilePath));
    end;
    Unidad := TPath.GetFileNameWithoutExtension(ADefPath);
    Patron := '(?i)' + PatronIdentEntero(ANuevo);
    // compilada UNA vez por llamada, no en cada linea de cada fuente (como UsosEnDisenadores)
    var RNuevo := TRegEx.Create(Patron);
    Vistos := nil;
    // los ficheros con un uso que hoy va a otra declaracion, que son los que niegan: el tope es de ellos. Con el de
    // todos, veinte de usos sin declarar callaban al veintiuno, que si se la llevaba (segundo lector de la 1.41)
    var ConDestino := 0;
    // (AFicheros, lo ultimo: casi todos estan ya en las carpetas)
    for var K := 0 to Length(ACarpetas) do
      for var F in (if K < Length(ACarpetas) then WalkBajoLaRaiz(ACarpetas[K], MascarasDe(SOURCE_EXTS)) else AFicheros) do
      begin
        if ConDestino >= TOPE_FICHEROS then
          Exit;
        if RutaEnLista(F, Vistos) or RutaEnLista(F, AEscritos) then
          Continue;
        Vistos := Vistos + [F];
        if ASoloSuProyecto and not Nuestro.Compila(F) then
          Continue; // uno que no compila nuestro proyecto no es de este rename
        try
          Texto := PatchLoadText(F, Enc);
        except
          Continue; // references ya lo cuenta como sin leer (RENAME-022)
        end;
        var Codigo := CodigoPascal(Texto);
        if not RNuevo.IsMatch(Codigo) then
          Continue;
        Session.AbreEn(Client, F);
        var Lineas := SplitToLines(Codigo);
        var Reales := SplitToLines(Texto);
        var EnInterface := True;
        var Mirados := 0;
        var Hecho := False;
        var ElSinDestino: TJSONObject := nil; // el primero de este fichero; cuenta si ninguno va a otra declaracion
        for var I := 0 to High(Lineas) do
        begin
          // LA regla de la seccion (FinDeSeccion): aqui estaba otra vez, con
          // el \b ASCII que un acento engana (EH2 del revisor de la 1.29)
          if EnInterface and (FinDeSeccion(Lineas[I], 'implementation') > 0) then
            EnInterface := False;
          for var M in RNuevo.Matches(Lineas[I]) do
          begin
            // calificado (UCalc.Sumar, X.Sumar): no va por los uses
            if Copy(Lineas[I], 1, M.Index - 1).TrimRight.EndsWith('.') then
              Continue;
            Inc(Mirados);
            Hecho := Mirados > TOPE_POR_FICHERO;
            if Hecho then
              Break;
            var SinDestino: Boolean;
            var Uso := MiraElUso(F, Reales[I].TrimRight([#13, #10]), I, M.Index - 1, EnInterface, SinDestino);
            if Uso = nil then
              Continue;
            // uno sin destino no acaba el fichero: el siguiente puede ir a otra unidad
            if not SinDestino then
            begin
              Salida.AddElement(Uso);
              Inc(ConDestino);
              FreeAndNil(ElSinDestino);
              Hecho := True;
              Break;
            end;
            if ElSinDestino = nil then
              ElSinDestino := Uso
            else
              Uso.Free;
          end;
          if Hecho then
            Break;
        end;
        if (ElSinDestino <> nil) and (Salida.Count - ConDestino < TOPE_FICHEROS) then
          Salida.AddElement(ElSinDestino)
        else
          ElSinDestino.Free;
      end;
  except
    Salida.Free;
    raise;
  end;
end;

end.
