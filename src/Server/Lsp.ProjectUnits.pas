unit Lsp.ProjectUnits;

{ The ONE place that registers a unit in a Delphi project - what the IDE does
  on "Add to project" / "Remove from project" / rename:

  - .dpr  : the "Name in 'path.pas' (Form)" entry in the program's uses
            clause, plus `Application.CreateForm(TForm, Form)` for forms and
            data modules (never for frames).
  - .dproj: the <DCCReference Include="path.pas"> item (with <Form>,
            <FormType>, <DesignClass> for designer units), the IDE's shape.

  delphi_create, delphi_config add-unit/remove-unit, delphi_delete and
  delphi_move all go through here, so the agent never edits the .dpr/.dproj
  by hand. Edits are curated (only the affected entry moves), encoding-
  preserving and backed up through Lsp.Patch. }

interface

uses
  System.SysUtils, System.Classes, System.JSON,
  Lsp.DesignerMeta; // TRaizDeDiseno: lo que es la raiz de un designer para el IDE

type
  { What a .pas is to the project: a plain unit or a designer unit. }
  TUnitInfo = record
    UnitName: string;    // from the `unit X;` header (dotted allowed)
    PasPath: string;     // absolute
    Designer: string;    // '' | absolute path of the .dfm/.fmx
    FormName: string;    // variable name (Form1), '' for plain units
    // la variable global de su clase raiz que la unidad DECLARA (la de ese nombre, o la que haya); '' si
    // ninguna: entonces no hay a quien dar el CreateForm (InspectUnit)
    Variable: string;
    ClassName: string;   // TForm1
    Ancestor: string;    // TForm / TDataModule / TFrame / ...
    FormType: string;    // 'dfm' | 'fmx' | ''
    // lo que es la raiz para el IDE y lo que escribe en su <DesignClass> y en
    // el Form: X de la entrada del .dpr ('' en una form); los pone
    // JuzgaRaizDeDiseno, no InspectUnit: remove-unit no los necesita y su juez
    // puede esperar a la tabla y arrancar el motor. rdDesconocida, con el
    // porque en RaizSinJuez, si no se pudo juzgar
    Raiz: TRaizDeDiseno;
    DesignClass: string;
    RaizSinJuez: string;
    function IsDesigner: Boolean;
    // un designer con su variable (Form1): el .dpr lo lista con su {Form1}, el
    // .dproj con su <Form>, y su raiz se juzga. La condicion estaba escrita
    // cinco veces a mano
    function DesignerConNombre: Boolean;
    function NeedsCreateForm: Boolean; // forms and data modules, not frames
  end;
  PUnitInfo = ^TUnitInfo;

  { Lo que add-unit y el rename de una unidad juzgan FUERA del cerrojo de
    escritura (PrejuzgaRaiz) y viaja a su nucleo, que lo coge dentro: el
    registro del IDE en los OTROS proyectos que listan la unidad - buscarlos
    sube hasta el borde de la jaula y baja tres niveles en cada carpeta
    (ProjectsUsingUnit) - y su raiz por su cadena. El .dproj que se toca no
    viaja: se relee dentro, que es lo que se escribe (K5 de la 1.31.1). }
  TPreviaDeRaiz = record
    RegistroDe: string;    // la ruta por la que se busco el registro
    OtrosMirados: Boolean; // los otros proyectos se miraron: Otros es lo que dijeron
    Otros: string;         // su <DCCReference> con <Form>; '' si ninguno lo tiene
    Info: TUnitInfo;       // la unidad con su raiz por su cadena; vacia si no hizo falta
  end;
  PPreviaDeRaiz = ^TPreviaDeRaiz;

  TProjectUnit = record
    UnitName: string;
    Include: string;     // as written in the .dpr ('Unit1.pas', 'src\X.pas')
    FormName: string;    // from the {Form} comment, '' for plain units
    InDproj: Boolean;    // has its <DCCReference>
  end;

{ EL escritor de la sentencia que crea un form al arrancar:
  Application.CreateForm(TForm1, Form1); su lector es CreateFormsDe. }
function LineaCreateForm(const AClase, AVariable: string): string;

{ Resolves a .dpr or .dproj to the pair (both absolute). Either may be given.
  Returns '' when OK, else a refusal text. }
function ResolveProjectPair(const AProject: string; out ADpr, ADproj: string): string;

{ Inspects a .pas (header, designer pair, class/ancestor/variable). Returns ''
  when OK, else a refusal text (no header, header/file mismatch...). }
function InspectUnit(const APasPath: string; out AInfo: TUnitInfo): string;

{ Lo que es para el IDE la raiz del designer de AInfo (ya inspeccionada):
  AInfo.Raiz y AInfo.DesignClass, por sus jueces en orden. Quien la CREO
  (delphi_create) lo sabe: ARaizDelCreador, y el nombre de su fuente. Si no,
  el registro del IDE (ARegistro, de RegistroDelIde), que es exacto - el
  IDE nombra a veces la base del usuario de un modulo (TdmlMainComp) -; y
  sin registro, la clase de la unidad por su cadena contra la tabla de su
  marco (Lsp.DesignerMeta.RaizDeDiseno), esperando AEsperaMs a una tabla
  que se esta generando. Lo que no se sepa, rdDesconocida con el porque en
  AInfo.RaizSinJuez. Era una lista de nombres y un sufijo (TBaseFrame =
  frame) que fallaba en todo modulo cuya cadena sale de la unidad: 39 de las
  654 unidades con designer de los Samples (medido el 18-oct-2026). Con el
  cerrojo de escritura cogido, AEsperaMs = 0: la tabla se espera FUERA, como
  la del disenador (delphi_config add-unit), que dentro se paraban todas las
  ediciones del servidor mientras se generaba. Nunca lanza. }
procedure JuzgaRaizDeDiseno(var AInfo: TUnitInfo; const ARegistro: string;
  AEsperaMs: Cardinal; ARaizDelCreador: TRaizDeDiseno = rdDesconocida; APrevia: PUnitInfo = nil);
{ Lo que es la raiz de APasPath para el IDE, juzgado FUERA del cerrojo de
  escritura (TPreviaDeRaiz): el registro del IDE de ARegistroDe en los OTROS
  proyectos que la listan, si AProject no la registra ya (buscarlos recorre la
  subida entera: K5 de la 1.31.1), y su raiz por su CADENA (el paso 3 de
  JuzgaRaizDeDiseno) si ninguno contesta: la cadena puede arrancar el motor, y
  dentro paraba TODAS las escrituras del servidor (V177 de la 1.23.1, medido:
  1,91 s de los 2,33 de un add-unit). Solo cuando el paso 1 no contesta (el
  creador) y la unidad tiene designer: con el registro no hay motor, y juzgar
  antes lo arrancaba (medido: un fix-references de 0,13 s pasaba a 2,34, con
  el cerrojo cogido). Quien escribe la pasa a su nucleo, que la toma si es de
  la misma unidad. Vacia si no hace falta o no se pudo. Nunca lanza. }
function PrejuzgaRaiz(const AProject, APasPath, ARegistroDe: string;
  ARaizDelCreador: TRaizDeDiseno = rdDesconocida): TPreviaDeRaiz;
{ EL lector de lo que es la raiz de un designer (ARuta, un .dfm/.fmx): su
  unidad (UnidadDeDesigner) inspeccionada y, si su designer es ese fichero (un
  X.fmx al lado de un X.dfm: la unidad es del .dfm), JuzgaRaizDeDiseno - su
  cadena primero, sin esperar a la tabla, y si no llega, el registro del IDE
  en un .dproj que la lista. rdDesconocida si no se sabe (sin .pas, una unidad
  que no se deja leer). Lo preguntan preview (Lsp.FormRender.RaizParaElRender)
  y los StyleLookup de un frame, que toma el StyleBook de la form que lo aloja
  (Lsp.Styles.LookupsDeDesigner, V151 de la 1.23.1). Nunca lanza. }
function RaizDeDesigner(const ARuta: string): TRaizDeDiseno;
{ El <DCCReference> con el que el IDE registro APasPath como designer (con
  su <Form>), por la RUTA que resuelve su Include desde la carpeta de cada
  .dproj: primero en ADproj (el proyecto que se toca; '' ninguno), luego en
  los que la listan (ProjectsUsingUnit). '' si ninguno. Nunca lanza. }
function RegistroDelIde(const APasPath, ADproj: string): string;
{ EL escritor de una <DCCReference> del .dproj, como la escribe el IDE: a
  secas para una unit cualquiera, y con su <Form>, <FormType> y <DesignClass>
  para un designer (AInfo.IsDesigner con FormName). Lo usan add-unit, el
  rename y delphi_create (que la componia a mano, dos veces; revisor del
  21-oct-2026). Compone en CRLF. }
function DccRefXml(const AInfo: TUnitInfo; const AInclude: string): string;
{ EL lector de la <DCCReference> de AInclude (relativa al .dpr ADpr) en el
  .dproj ADproj, cuyo texto es Xml: la que nombra el MISMO fichero
  (ClaveDeIncludeDe). Su [AStart, ALen) en Xml, con el salto de detras. Lo
  usan los escritores de ese elemento y el renombrado de la raiz de un form
  (1.34: su <Form>). }
function FindDccRef(const Xml, ADproj, ADpr, AInclude: string; out AStart, ALen: Integer): Boolean;
{ La variable global de la clase de un designer, 'Nombre: AClase;' como la
  escribe el IDE para un form o un modulo (un frame no la lleva): en el
  interface de ASrc, DETRAS de la clase - un campo de la propia clase o un
  parametro en su linea con ese tipo no son ella. Su nombre y su posicion,
  linea y columna 0-based; False si no hay. La leen InspectUnit (un designer
  cuya cabecera no se deja leer) y el renombrado de la raiz (1.34); era una
  regex dentro de la primera, sobre el texto entero. Ni un campo de OTRO tipo
  declarado detras ('FOwner: TForm1;' de un TWorker: D4 del cierre de la
  1.34, la tomaba y la variable no se renombraba); de una lista ('Form1,
  Form2: TForm1;'), APreferido si esta en ella, si no la primera. }
function VariableDeLaClase(const ASrc, AClase: string; out ANombre: string;
  out ALinea, AColumna: Integer; const APreferido: string = ''): Boolean;
{ EL lector de la RAIZ de un designer (texto o binario, por la puerta de
  leer): su Name y su clase; False sin cabecera que leer (danado, un frame
  inline). La leen InspectUnit y, desde la 1.34, insert=metodo con
  visibility=published (Lsp.Patch: la seccion implicita es la published del
  IDE solo en la clase raiz de un form). }
function DesignerHeaderName(const ADesigner: string; out AName, AClass: string): Boolean;

{ Adds the unit to the .dpr uses (+ CreateForm) and the .dproj. Idempotent:
  an entry already present is left alone and reported. ARaizDelCreador: what
  its root is, when the caller wrote it (delphi_create); otherwise it is
  judged (JuzgaRaizDeDiseno) with the table as it is - who waits for it does
  so before taking the write lock. AAutoCreate: False = un form o un data
  module que el proyecto NO crea al arrancar (sin su Application.CreateForm:
  los "Available forms" del IDE); lo crea el codigo del usuario (informe de un
  agente, 7-nov-2026: lo creaba a demanda una funcion y con los dos caminos se
  creaba dos veces, EComponentError). }
function AddProjectUnit(const AProject, APasPath: string;
  ARaizDelCreador: TRaizDeDiseno = rdDesconocida; AAutoCreate: Boolean = True): string;
{ ...y VARIAS en una llamada (add-unit con paths, W21 de la 1.35: preparar un proyecto pedia una
  llamada por unidad, y dos en paralelo se pisaban el .dpr y el .dproj): cada una como en
  AddProjectUnit (un .pas o un .rc), bajo UN cerrojo y TODO O NADA (ProyectoTodoONada: una que
  falla deja el .dpr y el .dproj como estaban, y lo dice); lo que es cada raiz por su cadena,
  antes del cerrojo (PrejuzgaRaiz), como en una. }
function AddProjectUnits(const AProject: string; const APaths: TArray<string>;
  AAutoCreate: Boolean = True): string;

{ Takes the unit out of the .dpr (uses + CreateForm) and the .dproj. The
  file itself stays on disk. }
function RemoveProjectUnit(const AProject, APasPath: string;
  AFileGoesToo: Boolean = False): string;

{ Resources and Images del IDE (W24 de la 1.35): AFile como recurso del proyecto - su RcItem con
  AId (Resource_<n> si viene vacio) y ATipo (RCDATA si vacio), la directiva de los recursos en el
  .dpr y su DeployFile en la configuracion y la plataforma activas -, como lo deja el IDE; y su
  inversa. Bajo el cerrojo de las ediciones y TODO O NADA, como add-unit. }
function AddProjectResource(const AProject, AFile, AId, ATipo: string): string;
function RemoveProjectResource(const AProject, AFile: string): string;
{ Libraries de una plataforma Android en el IDE (V34 de la 1.41, de David): AFile, un .jar propio,
  como JavaReference del .dproj; o quitarlo. msbuild lo mete en classes.dex. Coge el cerrojo. }
function ProjectJar(const AProject, AFile: string; AQuita: Boolean): string;

{ Re-points an existing entry to where its file is now (fix-references: the
  file found by its name; the file's header decides the unit name). }
function RenameProjectUnit(const AProject, AOldPasPath, ANewPasPath: string): string;

{ Anade nombres de paquete a la clausula requires de un .dpk (la crea antes
  de contains / end. si no existe). Idempotente: los que ya estan no se
  repiten. Es lo que el IDE ofrece tras un build con W1033. }
function AddPackageRequires(const AProject, ANames: string): string;
{ La clausula requires de un paquete, leida sobre el texto con los
  comentarios en blanco (las posiciones son las del texto): True si la hay,
  con sus nombres y donde esta (AIni 1-based y ALargo). La leen quien la
  amplia (AddPackageRequires) y el scaffold (de que marco es un paquete). }
function ClausulaRequires(const ATexto: string; out ANombres: TArray<string>;
  out AIni, ALargo: Integer): Boolean;

{ The units a project lists (from the .dpr uses, cross-checked with the
  .dproj). Never raises; empty on unreadable input. }
function ProjectUnits(const AProject: string): TArray<TProjectUnit>; overload;
{ ANeedDproj=False skips the .dproj read (InDproj is then True): for callers
  that only need the .dpr's list. }
function ProjectUnits(const AProject: string; ANeedDproj: Boolean): TArray<TProjectUnit>; overload;

{ Adds a "units" array to AReturn (for delphi_config view). }
procedure AddUnitsView(const ADproj: string; AReturn: TJSONObject);

{ Los proyectos (.dpr/.dpk) que listan APasPath por su ruta, subiendo desde su
  carpeta hasta el borde de la jaula y bajando en cada nivel la banda de quien
  referencia, por los enlaces que se leen (ProyectosDeLaSubida). Lo pregunta
  RegistroDelIde (el <DCCReference> de un designer); hasta V19 tambien delete y
  move, para re-apuntarlos. }
function ProjectsUsingUnit(const APasPath: string): TArray<string>;
{ ...y uno a uno, los de la carpeta de la unidad primero, hasta que AVisita conteste False: quien se queda con
  el primero que le sirve no recorre el resto de la jaula. Con una raiz de 31.000 ficheros en red, un insert
  de un frame del proyecto de al lado la recorria entera en cada pregunta y no entraba nunca (78 s,
  DSGN-185; Hermes sobre la 1.37, igual en la 1.36.2) }
procedure VisitaProyectosDeLaUnidad(const APasPath: string; const AVisita: TFunc<string, Boolean>);

type
  TFormDelProyecto = record
    Clase, Designer, Unidad: string; // su clase raiz, su .dfm o .fmx, y su unidad como la lista el proyecto
  end;

{ Los forms y frames que AProyecto (.dpr, .dpk) lista con raiz de una de AClases,
  con la extension AExt y que la sesion puede leer. De cada entrada se mira su
  comentario de form, T + nombre como la llama el IDE, y si casa se abre el form
  y manda su raiz: quien pregunta por una clase de un paquete que no esta no lee
  el proyecto entero en ese paso. Si ninguno casa, la raiz de los demas, que es
  la que manda (J4 de la 1.28). Lo que falte o no se lea no sale. Puede lanzar, como
  ProjectUnits, si el proyecto no se deja leer. Lo piden el render (un ancestro o
  un frame de otra carpeta), insert (un frame) y delphi_create (un ancestro). }
function FormsDeLasClases(const AProyecto: string; const AClases: TArray<string>;
  const AExt: string): TArray<TFormDelProyecto>;
{ El camino contrario: los forms que AProyecto lista cuya unidad declara una clase que HEREDA de
  AClase - directa, o por otra de ellas -, con su designer de extension AExt; Clase, la que hereda.
  Sin la unidad AExcepto, la del propio form. Lo dice la unidad de cada form, por EL lector de
  clases: se leen TODAS las de los forms del proyecto, una vez (en red, varias a la vez), asi que
  es caro y lo pide solo quien no tiene otra forma de saberlo (el nombre que pone el servidor en
  un insert). La que no se lee no dice nada; puede lanzar, como ProjectUnits. }
function FormsQueHeredanDe(const AProyecto, AClase, AExt, AExcepto: string): TArray<TFormDelProyecto>;

{ True si el .dpr o el .dpk de AProyecto (un .dproj se mira por su fuente
  principal) nombra APasPath por su RUTA (in '...'): la unidad es de ese
  proyecto. EL juez de ProjectsUsingUnit y el de que proyecto sirve a una
  unidad (Lsp.Session.FindDproj): el nombre en el texto del .dproj casaba
  con la copia de al lado (medido el 18-oct-2026). Lanza, como
  UnitsParaBuscar, si el proyecto no se deja leer. AConSuFuente: su fuente
  principal cuenta tambien como suya - el proyecto de un .dpr es el suyo, y
  con varios .dproj en su carpeta se le daban los ajustes del primero
  (revision del 18-oct-2026). }
function ProyectoListaUnidad(const AProyecto, APasPath: string;
  AConSuFuente: Boolean = False): Boolean;

{ Paquetes (.dpk) del workspace cuya clausula contains lista la unit
  AUnitName, subiendo desde la carpeta de ADpkPath hasta el borde de la jaula
  (el MISMO buscador que ProjectsUsingUnit); el propio ADpkPath no cuenta.
  Es la pista de requires de delphi_build cuando la unit no esta en ningun
  BPL de la instalacion (punto 8 de Hermes; David, 24-sep-2026): solo pista,
  sin comprobar dcp ni instalacion - compilar el paquete es cosa del agente. }
function WorkspacePackagesWithUnit(const ADpkPath, AUnitName: string): TArray<string>;

{ La cabecera "unit X;" de un .pas: el nombre como lo lee dcc ('unit A . B;'
  es A.B), donde empieza (1-based) y cuanto mide lo escrito (lo que reescribe
  quien mueve), fuera de comentarios y con las directivas que admite detras
  (platform, deprecated, library, experimental). False si no la hay. UN
  lector: InspectUnit la leia con una regex que solo casaba "unit X;" y
  delphi_move la reescribia con otra igual - "unit X platform;" ni se
  registraba ni se reescribia, y MOVE-015 decia que si (decima revision). }
function CabeceraDeUnit(const ASrc: string; out ANombre: string;
  out AInicio, ALargo: Integer): Boolean;

type
  { EL juez de "es la misma unidad" en un uses, como lo resuelve dcc (V79 de
    la 1.23.1): un nombre TAL CUAL si esa unidad existe - del proyecto (la
    lista su fuente principal, o esta en su carpeta o en su search path: V107)
    o de la biblioteca (Lsp.Discovery.UnidadesDeLaBiblioteca) -; si no, con
    el primero de los ambitos del
    proyecto (su DCC_Namespace, ConfigFabricator.AmbitosDelProyecto) con el
    que exista: en un proyecto VCL StdCtrls es Vcl.StdCtrls. Medido con dcc:
    adduses=StdCtrls sobre un uses con Vcl.StdCtrls daba E2004 "Identifier
    redeclared" (26-oct), y un proyecto con SU unidad Messages compila "uses
    Winapi.Messages, Messages" (27-oct): el nombre tal cual va primero. Habia
    tres reglas: el nombre exacto (LocateEntry: adduses, add-unit, removeuses,
    el renombrado), un bucle propio en el .dpr y el ultimo trozo de CUALQUIER
    ambito (UnidadEnUses: insert y check-binding). }
  TResolutorDeUnidades = record
    Proyecto: string; // el .dproj de donde salen los ambitos ('' si no hay)
    Ambitos: TArray<string>;
    // las que dcc encuentra en el proyecto, por su clave (ClaveDeIdentificador):
    // las que lista su fuente principal y las de su carpeta y su search path
    Propias: TArray<string>;
    Biblioteca: TArray<string>; // las de la biblioteca (UnidadesDeLaBiblioteca)
    { El nombre con el que dcc la encuentra; tal cual si no la encuentra }
    function Resuelve(const ANombre: string): string;
    function MismaUnidad(const A, B: string): Boolean;
    { AUnidad ya esta en esa lista de un uses (o de nombres) }
    function EnUses(const AUses: TArray<string>; const AUnidad: string): Boolean;
  end;

{ El juez para el fuente AFuente (un .pas, o la fuente principal de un
  proyecto): los ambitos y las unidades de SU proyecto (FindDproj de la
  sesion; el .dproj de al lado para un .dpr o un .dpk); sin proyecto, los
  ambitos del compilador. ADeUnFichero: la unidad de un FICHERO que se nombra
  (remove-unit, el renombrado), que existe - es ese fichero - y no se resuelve
  por los ambitos. No lanza: lo que no se lee no cuenta. }
function ResolutorDeUnidades(const AFuente: string; const ADeUnFichero: string = ''): TResolutorDeUnidades;

{ adduses de delphi_edit: nombres de unit al uses de una seccion (interface o
  implementation) de un .pas; la clausula la escribe el motor. }
function AddUsesToUnit(const APasPath: string; const ANames: TArray<string>;
  const ASection: string): string;
{ El nucleo de adduses sobre un TEXTO: ANames (identificadores ya
  validados) entran en el uses de ASec (interface|implementation) y AText
  sale con la clausula reescrita. '' = hecho, o la negativa (sin esa
  seccion, una clausula en ramas IFDEF). AFaltan entran; AYaEstan ya
  estaban; AEnOtra estan en la otra seccion y no entran (E2004); ACreada,
  la clausula nacio. AFichero, solo para los mensajes. "Ya esta" lo dice
  AResolutor, el juez de dcc (V79): StdCtrls ya esta si esta Vcl.StdCtrls,
  y dos nombres de la misma unidad en ANames entran una vez. }
function UsesConUnidades(var AText: string; const ANames: TArray<string>;
  const ASec, AFichero: string; const AResolutor: TResolutorDeUnidades;
  out AFaltan, AYaEstan, AEnOtra: TArray<string>;
  out ACreada: Boolean): string;
{ Si AUnitName esta en el uses de ASec de AText SOLO dentro de un condicional
  abierto de su clausula (un IFDEF DEBUG con Data.DB dentro): en unas
  configuraciones si y en otras no. Por EL lector de directivas, sobre lo que va
  delante de su nombre. P2 de los revisores de la 1.33, medido: un insert la daba
  por puesta (y adduses por "ya esta") y Release no compilaba (E2003). Una
  clausula partida en ramas es otra pregunta (USES-001). }
function UnidadSoloEnCondicional(const AText, ASec, AUnitName: string;
  const AResolutor: TResolutorDeUnidades): Boolean;
{ Si AUnitName FALTA para un tipo de la interfaz de AText (el campo publicado de un
  componente): no esta en AUsesInterfaz (el uses de la interfaz, por EL lector) o solo
  dentro de un condicional. Lo que preguntan PonEnElUses (insert, el cambio de clase) y
  check-binding para el campo de otra clase: este miraba los dos uses, y una unidad solo
  en la implementacion no se nombraba (B14 de la 1.35) }
function FaltaEnElUsesDeLaInterfaz(const AText: string; const AUsesInterfaz: TArray<string>;
  const AUnitName: string; const AResolutor: TResolutorDeUnidades): Boolean;
{ removeuses de delphi_edit: la inversa; la clausula se va entera si queda vacia. }
function RemoveUsesFromUnit(const APasPath: string; const ANames: TArray<string>;
  const ASection: string): string;
{ El nucleo de removeuses sobre un TEXTO (la inversa de UsesConUnidades): las de
  ANames que estan en el uses de ASec de AText salen de su clausula - la entrada que
  se encuentra, como esta escrita: Forms quita Vcl.Forms -, y si se queda vacia, la
  clausula entera. AQuitadas, las de ANames que estaban. '' = hecho, tambien sin nada
  que quitar (sin esa seccion, sin clausula o sin ninguna), o la negativa de una
  clausula que no se reescribe (ClausulaQueNoSeReescribe). La de removeuses y la de
  mover a la interfaz una unidad de la implementacion (W12 de la 1.35) }
function QuitaDeLaClausula(var AText: string; const ANames: TArray<string>;
  const ASec, AFichero: string; const AResolutor: TResolutorDeUnidades;
  out AQuitadas: TArray<string>): string;

{ La ruta de APas vista desde la carpeta de ADpr, en la forma que escribe el
  IDE (Sub\X.pas, ..\..\shared\X.pas; absoluta solo en otra unidad). EL
  nombrador de rutas relativas: las units de un proyecto, los proyectos de
  un grupo, los search paths y las directivas que re-apunta una mudanza. }
function IncludeFor(const ADpr, APas: string): string;
{ La inversa: la ruta COMPLETA de lo que un .dpr lista como AInclude (Sub\X.pas,
  ..\shared\X.pas, o absoluta), vista desde su carpeta. EL lector de lo que
  escribe IncludeFor. '' si no se resuelve (Lsp.Rutas.RutaDesde: "X:y" de
  otra unidad, lo que no es una ruta); "\x" es de la unidad del .dpr, la de
  la carpeta en la que corre el compilador. }
function RutaDeInclude(const ADpr, AInclude: string): string;
{ LA forma en que aqui se comparan dos rutas (la larga, salvo un UNC ajeno o
  un prefijo de dispositivo) y su clave del disco: con ellas se juzga
  "dentro de" y "el mismo fichero". Si el Include AInclude de AFichero (un
  .dpr, .dproj o .groupproj) es APath. Y la subida por carpetas desde ADesde
  hasta el borde de la jaula, acumulando en ADirs sin repetir. Publicas para
  Lsp.Mudanzas, que vivia aqui (B6 de la 1.28). }
function FormaDeComparar(const P: string): string;
function NormPath(const P: string): string;
function MismoInclude(const AFichero, AInclude, APath: string): Boolean;
procedure SubeCarpetas(const ADesde: string; var ADirs: TArray<string>);
{ Lo que el compilador LEE por el in '...' de la fuente principal de un
  proyecto (el uses de un .dpr, el contains de un .dpk), en TODAS sus ramas:
  por cada unidad, su nombre (AUnidades), la ruta como va escrita (AEscritas)
  y como la abre dcc (ARutas, RutaDeInclude; '' si no se resuelve: una "X:y"
  de otra unidad). '' o la negativa de una clausula con una entrada que no se
  lee (USES-026: su ';' no es el suyo, y lo que dcc lea no se sabe). EL
  lector de las entradas (LeeEntradaDeUses), el de los que las escriben; la
  pregunta de la puerta del build (V14 de la 1.23: un uses X in 'fuera.pas'
  compilaba). Lanza si el fichero no se lee. }
function LecturasDelIn(const AFuente: string; out AUnidades, AEscritas, ARutas: TArray<string>): string; overload;
{ ...y ASinIn, las que nombra SIN in (las busca dcc por su nombre: su carpeta,
  su search path, la biblioteca), con el mismo lector. Las pide el lint de
  estilos de un proyecto (revisores de la 1.31.1). }
function LecturasDelIn(const AFuente: string; out AUnidades, AEscritas, ARutas, ASinIn: TArray<string>): string; overload;

type
  { Un in '...' escrito en un texto: la unidad que nombra y su ruta como la lee dcc ('' = no se sabe: la
    cadena no es una sola entre comillas, o la trae un include) }
  TInEscrito = record
    Unidad, Ruta: string;
  end;

{ TODOS los in '...' del CODIGO de un texto (ni comentarios ni directivas), sin leer clausulas: el de una
  segunda clausula, el de otra rama de un condicional, el de un trozo de clausula que trae un include.
  LecturasDelIn lee la clausula, la primera, para quien la edita; esta es la pregunta de la puerta del build,
  que no puede dejarse ninguno: los tres compilaban uno de fuera de las raices (medido el 22-dic-2026). Un
  for C in 'abc' tambien sale, y su cadena se juzga como una ruta: es una de dentro. }
function InsDelTexto(const ATexto: string): TArray<TInEscrito>;

type
  { Una directiva que mete un FICHERO en el build, con la posicion (1-based)
    y el largo de su ruta en el texto, para poder reescribirla en su sitio. }
  TDirectivaFichero = record
    Texto: string;          // la directiva entera: {$I ..\x.inc}
    Ruta: string;           // la ruta, sin comillas
    Comilla: Char;          // con la que va escrita, o #0 si va sin
    Inicio, Largo: Integer; // donde esta la ruta en el texto
    DeInclude: Boolean;     // un $I/$INCLUDE (DirectivaDeFicheroDe = dfInclude): dcc lo
                            // lee como fuente, y sus propias directivas tambien cuentan
    DeObjeto: Boolean;      // un $L/$LINK (dfObjeto): dcc lo busca tambien por su ObjPath y,
                            // sin extension, con la de un objeto
  end;

{ Las directivas $I/$INCLUDE, $R/$RESOURCE y $L/$LINK de un fuente, sin
  comodines (R *.res) ni interruptores; de R a.res a.rc las dos (el .rc es la
  segunda). EL
  lector: la jaula del build (Lsp.BuildRunner) y la mudanza lo comparten. }
function DirectivasDeFichero(const ATexto: string): TArray<TDirectivaFichero>;
{ Los includes de AUnidad que traen CODIGO, por como los escribe: de su carpeta o del search path de AProyecto, que se
  dejen leer. Uno de solo directivas no cuenta, y uno que no esta lo dice el motor en la propia unidad (F1026). Para
  el aviso del lint (LSP-051) y para el juez de un rename: dcc apunta los usos de un include en el documento de la
  unidad con el numero de linea de DENTRO del include (vivia en Mcp.Tools.DelphiExtra, solo para el lint) }
function IncludesConCodigo(const AUnidad, AProyecto: string): TArray<string>;

implementation

uses
  Lsp.Busqueda,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Character,
  Lsp.JuicioDeForms,
  Lsp.Texts,
  Lsp.Guard,
  System.Generics.Defaults,
  Lsp.DesignerBin, // ReadPathDenied: hasta donde se puede subir buscando un .dpr
  Lsp.DesignerForma, // LineaDeObjeto: la raiz del designer
  Lsp.Dproj,       // XmlUnescape: el lector de la casa
  Lsp.References,
  Lsp.NetDrives,  // SkipIdeArtifacts: una mudanza no entra en artefactos
  Lsp.Pascal,
  Lsp.Preproceso, // NombreDeInclude
  Lsp.PascalDecl, // EL lector de clases y LA cadena de ancestros
  Lsp.Rutas,
  Lsp.TodoONada,
  Lsp.ConfigFabricator, // AmbitosDelProyecto y los del compilador: el juez de un uses
  Lsp.Discovery,        // UnidadesDeLaBiblioteca: la que existe tal cual
  Lsp.Session,          // FindDproj: el proyecto de un fuente
  Lsp.Lineas,
  Lsp.Puertas,
  Lsp.PackageMap, // DcpDePaquete: la referencia de un requires en el .dproj
  // la ultima: lo suyo pesaba mas que lo de cualquier otra unidad cuando
  // vivia aqui, y asi sigue
  Lsp.ClausulaUses,
  Lsp.Mudanzas,  // FicherosBajo: EL recorredor de quien referencia
  Lsp.Lugares,   // HayJaula: sin jaula no hay borde
  Lsp.Extensiones;

{ TUnitInfo }

function TUnitInfo.IsDesigner: Boolean;
begin
  Result := Designer <> '';
end;

function TUnitInfo.DesignerConNombre: Boolean;
begin
  Result := IsDesigner and (FormName <> '');
end;

function TUnitInfo.NeedsCreateForm: Boolean;
begin
  Result := DesignerConNombre and (Raiz <> rdFrame);
end;

{ ---- paths ---- }

{ LA forma en que aqui se comparan dos rutas, la de NormPath sin su clave:
  con ella se juzga "dentro de" Y se corta (Trasladada). }
function FormaDeComparar(const P: string): string;
begin
  // la forma LARGA (Lsp.Rutas.LongCanonical): UPROVE~1.PAS y
  // UProveedorModelo.pas son el mismo fichero (sexta revision). Salvo un
  // UNC que no es de ningun sitio declarado: estas rutas salen de lo que
  // dice un .dpr, y alargarla abria SMB hacia ese host (octava revision)
  // ...ni uno con prefijo de dispositivo (\\?\UNC\host\...): la pregunta de
  // todos (Lsp.Guard.RutaSinTocarElDisco; novena revision)
  if RutaSinTocarElDisco(P) then
    Exit(P);
  Result := LongCanonical(P);
end;

function NormPath(const P: string): string;
begin
  // ...y por la clave del disco (ClaveDeRuta): .ToLower junta lo que NTFS
  // separa (V105 de la 1.23.1)
  Result := ClaveDeRuta(FormaDeComparar(P));
end;

function ResolveProjectPair(const AProject: string; out ADpr, ADproj: string): string;
begin
  Result := '';
  ADpr := '';
  ADproj := '';
  if AProject.Trim = '' then
    Exit(MsgText(SR_UNIT_NEED_PROJECT));
  // (una carpeta: lo que lleva dentro, NoEsProyecto; D12 de la 1.33)
  Result := NoEsProyecto(AProject, TPath.GetFileName(AProject));
  if Result <> '' then
    Exit;
  // Un paquete es un proyecto: su fuente principal es el .dpk (con clausula
  // contains en vez de uses) y el .dproj es el mismo. Desde un .dproj se
  // decide por lo que hay en disco: el .dpr si existe, si no el .dpk - la
  // regla de DprDe, que es quien la sabe (P9 de la segunda revision de la
  // 1.17.0). (Hermes, bateria 1.2 caso 1: sin esto un paquete propio no se
  // podia trabajar por tools.)
  ADpr := FuentePrincipalDe(TPath.GetFullPath(AProject)); // lo que compila (R1 de la 1.33)
  ADproj := DprojDe(TPath.GetFullPath(AProject)); // el nombrador de la casa (Lsp.Dproj)
  if not TFile.Exists(ADpr) then
    // una carpeta, o ...\X.dproj con el proyecto en ...\X\: los nombra (D12 de la 1.33)
    Exit(NoEsFichero(ADpr, MsgFmt(SR_UNIT_NO_DPR_FMT, [ADpr]), DPROJ_EXTS));
  // a missing .dproj is tolerated: the .dpr alone still builds with dcc, and
  // the IDE regenerates a .dproj on open. The dproj edits are then skipped.
end;

{ Relative path from the .dpr folder to APas, with backslashes - the form the
  IDE writes in both files. Outside the tree: absolute (the IDE does the same
  for ..\ up to a point; absolute is unambiguous). }
function IncludeFor(const ADpr, APas: string): string;
var
  Base, Full: string;
begin
  Base := IncludeTrailingPathDelimiter(TPath.GetDirectoryName(TPath.GetFullPath(ADpr)));
  Full := TPath.GetFullPath(APas);
  // "dentro de" por EL juez de rutas (Lsp.Rutas, el del disco): con
  // .ToLower.StartsWith la unidad de Pk se escribia 'U.pas' junto a un .dpr de
  // P<Kelvin>, que es otra carpeta (V81 de la 1.23.1, medido)
  if TrozoBajo(Base, Full, Result) then
    Exit; // y lo de dentro, por SU corte
  if SameFileName(TPath.GetPathRoot(Full), TPath.GetPathRoot(Base)) then
    Result := ExtractRelativePath(Base, Full) // ..\..\shared\X.pas, the IDE's form
  else
    Result := Full; // another drive: no relative form exists
end;

function RutaDeInclude(const ADpr, AInclude: string): string;
begin
  Result := '';
  try
    Result := RutaDesde(TPath.GetDirectoryName(TPath.GetFullPath(ADpr)), AInclude);
  except
    // un .dpr sin ruta valida no tiene carpeta desde la que leer
  end;
end;

{ El Include de un .dpr, .dproj o .groupproj nombra APath: por EL resolutor
  (RutaDeInclude). Tres sitios lo resolvian con TPath.Combine, que deja
  '\Comun\U.pas' o 'D:Comun\U.pas' al directorio del PROCESO: el motor, move,
  delete y el registro del IDE no veian que el proyecto lista la unidad, y
  fix-references si (V204 de la 1.23.1). }
function MismoInclude(const AFichero, AInclude, APath: string): Boolean;
begin
  var Full := RutaDeInclude(AFichero, AInclude);
  Result := (Full <> '') and (NormPath(Full) = NormPath(APath));
end;

{ ---- unit inspection ---- }

function DesignerHeaderName(const ADesigner: string; out AName, AClass: string): Boolean;
var
  B: TBytes;
  Enc, Clave, Nombre, Clase: string;
  Lines: TArray<string>;
begin
  Result := False;
  AName := '';
  AClass := '';
  // por LA puerta de leer, como el texto de abajo (PatchLoadText): el designer
  // es de la jaula
  B := LeeBytes(ADesigner, [ltJaula]);
  if Length(B) < 4 then
    Exit;
  // Un designer BINARIO tambien tiene nombre y clase: se lee al vuelo como
  // texto (Lsp.DesignerBin); si esta danado, no hay cabecera que leer.
  if IsBinaryDesignerBytes(B) then
  begin
    if DesignerBinaryToText(B, Enc) <> '' then
      Exit;
    Lines := SplitToLines(Enc); // el troceador de todos: un CR suelto es salto
  end
  else
    Lines := SplitToLines(PatchLoadText(ADesigner, Enc));
  // EL lector de la raiz (Lsp.DesignerForma), el del renderizador tambien;
  // aqui, la raiz nunca es un frame inline y siempre tiene nombre
  Result := LineaRaizDeDesigner(Lines, Clave, Nombre, Clase) and
    (Clave <> 'inline') and (Nombre <> '');
  if Result then
  begin
    AName := Nombre;
    AClass := Clase;
  end;
end;

{ ---- lo que es la raiz de un designer para el IDE ---- }

{ Lo barato de RegistroDelIde: el <DCCReference> con <Form> con que ADproj
  registra APasPath; '' si no hay .dproj, no la lista o la lista sin designer.
  Lanza si el .dproj no se deja leer (quien pregunta decide: sin registro). }
function RegistroEnDproj(const APasPath, ADproj: string): string;
var
  Xml, Enc: string;
begin
  Result := '';
  if (ADproj = '') or not TFile.Exists(ADproj) then
    Exit;
  Xml := PatchLoadText(ADproj, Enc);
  // por EL analisis del .dproj, y por la ruta que resuelve el Include (como
  // ProyectoListaUnidad), no por como va escrito
  // EL resolutor del Include (RutaDeInclude): un TPath.Combine resolvia
  // '\Comun\U.pas' o 'D:Comun\U.pas' contra el PROCESO del servidor (V204)
  for var T in TramosDeEtiqueta(Xml, 'DCCReference', True) do
    if MismoInclude(ADproj, AtributoDeTramo(Xml, T, 'DCCReference', 'Include'), APasPath) then
    begin
      Result := Copy(Xml, T.Abre, T.Cierra - T.Abre);
      if Length(AllTagValues(Result, 'Form')) = 0 then
        Result := ''; // la registro como unit sin designer
      Exit;
    end;
end;

{ Lo caro de RegistroDelIde: el registro de APasPath en los OTROS proyectos que
  la listan (ProjectsUsingUnit, que sube hasta el borde de la jaula y baja tres
  niveles en cada carpeta), el del primero que lo tenga; '' si ninguno o si uno
  no se deja leer. Quien escribe lo pregunta FUERA del cerrojo (PrejuzgaRaiz).
  Nunca lanza. }
function RegistroDeOtros(const APasPath: string): string;
begin
  Result := '';
  try
    var Registro := '';
    VisitaProyectosDeLaUnidad(APasPath,
      function(P: string): Boolean
      begin
        Registro := RegistroEnDproj(APasPath, DprojDe(P));
        Result := Registro = '';
      end);
    Result := Registro;
  except
    Result := ''; // un proyecto que no se deja leer: sin registro
  end;
end;

function RegistroDelIde(const APasPath, ADproj: string): string;
begin
  Result := '';
  try
    Result := RegistroEnDproj(APasPath, ADproj);
    if Result = '' then
      Result := RegistroDeOtros(APasPath);
  except
    Result := ''; // un proyecto que no se deja leer: sin registro
  end;
end;

procedure JuzgaRaizDeDiseno(var AInfo: TUnitInfo; const ARegistro: string;
  AEsperaMs: Cardinal; ARaizDelCreador: TRaizDeDiseno; APrevia: PUnitInfo);
var
  M: TMetaTable;
  Falta: TFaltaTabla;
  Clase, Corte: string;
  Fmx: Boolean;
begin
  AInfo.Raiz := rdDesconocida;
  AInfo.DesignClass := '';
  AInfo.RaizSinJuez := '';
  if not AInfo.DesignerConNombre then
    Exit; // nada de designer que escribir
  Fmx := EsDesignerFmx(AInfo.Designer);
  // 1) quien la creo sabe lo que escribio; el nombre, el de su fuente
  if ARaizDelCreador <> rdDesconocida then
  begin
    AInfo.Raiz := ARaizDelCreador;
    if ARaizDelCreador = rdFrame then
      AInfo.DesignClass := DesignClassDeFrame(Fmx)
    else if ARaizDelCreador = rdModulo then
      AInfo.DesignClass := UltimoTrozo(AInfo.Ancestor);
    Exit;
  end;
  // 2) lo que el IDE ya escribio: exacto
  if ARegistro <> '' then
  begin
    for var V in AllTagValues(ARegistro, 'DesignClass') do
    begin
      AInfo.DesignClass := V.Trim;
      Break;
    end;
    AInfo.Raiz := RaizDeDesignClass(AInfo.DesignClass);
    Exit;
  end;
  // 3) la clase de la unidad por su cadena, contra la tabla de su marco: la
  // que se juzgo FUERA del cerrojo (PrejuzgaRaiz), si es de esta misma unidad
  // - la misma ruta, clase, ancestro y designer -; si cambio entre medias, aqui
  // (V177 de la 1.23.1)
  if (APrevia <> nil) and (APrevia.Raiz <> rdDesconocida) and
     SameFileName(APrevia.PasPath, AInfo.PasPath) and SameFileName(APrevia.Designer, AInfo.Designer) and
     SameText(APrevia.ClassName, AInfo.ClassName) and SameText(APrevia.Ancestor, AInfo.Ancestor) then
  begin
    AInfo.Raiz := APrevia.Raiz;
    AInfo.DesignClass := APrevia.DesignClass;
    Exit;
  end;
  try
    M := MetaTable(Fmx, Falta, AEsperaMs);
    if M = nil then
      AInfo.RaizSinJuez := Falta.Razon
    else
    begin
      AInfo.Raiz := RaizDeDiseno(M, AInfo.PasPath, '', AInfo.ClassName, Clase, Corte);
      if AInfo.Raiz = rdDesconocida then
        AInfo.RaizSinJuez := MsgFmt(SF_UNIT_RAIZ_CORTE_FMT, [Corte])
      else
        AInfo.DesignClass := Clase;
    end;
  except
    on E: Exception do
    begin
      AInfo.Raiz := rdDesconocida;
      AInfo.DesignClass := '';
      AInfo.RaizSinJuez := E.Message;
    end;
  end;
end;

function PrejuzgaRaiz(const AProject, APasPath, ARegistroDe: string;
  ARaizDelCreador: TRaizDeDiseno): TPreviaDeRaiz;
var
  Dpr, Dproj: string;
  Info: TUnitInfo;
  ConSuDproj: Boolean;
begin
  Result := Default(TPreviaDeRaiz);
  // el paso 1 contesta sin registro ni cadena: nada que juzgar antes
  if ARaizDelCreador <> rdDesconocida then
    Exit;
  try
    // sin designer no hay raiz que juzgar: ni registro ni cadena. Se buscaba el
    // registro igual, aqui y otra vez dentro del cerrojo, recorriendo la subida
    if (ResolveProjectPair(AProject, Dpr, Dproj) <> '') or (InspectUnit(APasPath, Info) <> '') or
       not Info.DesignerConNombre then
      Exit;
    // 2) el registro del IDE: si el .dproj que se toca ya lo tiene, contesta el
    // (el nucleo lo relee dentro); si no, los OTROS proyectos, aqui, y viaja
    ConSuDproj := True;
    try
      if RegistroEnDproj(ARegistroDe, Dproj) <> '' then
        Exit;
    except
      ConSuDproj := False; // un .dproj que no se deja leer: sin registro, como RegistroDelIde
    end;
    if ConSuDproj then
    begin
      Result.RegistroDe := ARegistroDe;
      Result.Otros := RegistroDeOtros(ARegistroDe);
      Result.OtrosMirados := True;
      if Result.Otros <> '' then
        Exit;
    end;
    // 3) sin registro, la cadena
    JuzgaRaizDeDiseno(Info, '', 0);
    Result.Info := Info;
  except
    Result := Default(TPreviaDeRaiz); // una unidad que no se deja leer: se juzga dentro, como antes
  end;
end;

{ Lo que es la raiz de AInfo para el IDE, DENTRO del cerrojo de escritura (los
  nucleos de add-unit y del rename): JuzgaRaizDeDiseno con el registro del IDE
  de ARegistroDe, releido en el .dproj que se toca (ADproj: es lo que se
  escribe, y es barato) y, si no lo tiene, el de los OTROS proyectos que la
  previa miro FUERA (PrejuzgaRaiz). Buscarlos sube hasta el borde de la jaula y
  baja tres niveles en cada carpeta (ProjectsUsingUnit), y dentro paraba todas
  las escrituras del servidor; con una .pas sin designer se buscaban igual, dos
  veces, para nada (K5 de la 1.31.1). Lo que un agente cambie entre la previa y
  el cerrojo en OTRO proyecto - un .dpr nuevo que la lista - no se ve: el
  cerrojo no ordena lo que el IDE escribe en otros proyectos, que tampoco veia
  el recorrido de dentro si llegaba un instante despues, y ese registro es una
  pista de lo que el IDE escribiria; lo que se ESCRIBE, el par del proyecto, se
  lee dentro. Sin previa que los mirase - el .dproj perdio la entrada entre
  medias, o la unidad no tenia designer cuando se miro - se miran aqui, como
  antes. A una unidad sin designer, o con la raiz que dice quien la creo, no se
  le busca registro: JuzgaRaizDeDiseno no lo usa. }
procedure JuzgaRaizEnElCerrojo(var AInfo: TUnitInfo; const ARegistroDe, ADproj: string;
  ARaizDelCreador: TRaizDeDiseno; APrevia: PPreviaDeRaiz);
var
  Registro: string;
  DeLaPrevia: PUnitInfo;
begin
  Registro := '';
  DeLaPrevia := nil;
  if APrevia <> nil then
    DeLaPrevia := @APrevia.Info;
  if AInfo.DesignerConNombre and (ARaizDelCreador = rdDesconocida) then
  try
    Registro := RegistroEnDproj(ARegistroDe, ADproj);
    if Registro = '' then
    begin
      if (APrevia <> nil) and APrevia.OtrosMirados and (NormPath(APrevia.RegistroDe) = NormPath(ARegistroDe)) then
        Registro := APrevia.Otros
      else
        Registro := RegistroDeOtros(ARegistroDe);
    end;
  except
    Registro := ''; // un .dproj que no se deja leer: sin registro, como RegistroDelIde
  end;
  JuzgaRaizDeDiseno(AInfo, Registro, 0, ARaizDelCreador, DeLaPrevia);
end;

function RaizDeDesigner(const ARuta: string): TRaizDeDiseno;
var
  Unidad: TUnitInfo;
begin
  Result := rdDesconocida;
  try
    if (InspectUnit(UnidadDeDesigner(ARuta), Unidad) <> '') or (Unidad.ClassName = '') or
       not SameFileName(Unidad.Designer, TPath.GetFullPath(ARuta)) then
      Exit;
    // la cadena primero (el lint pregunta lo mismo para la raiz: el motor, si
    // hace falta, ya esta): aqui solo cuenta la categoria, y el registro del
    // IDE sube por las carpetas leyendo cada .dpr. Solo si la cadena no llega
    JuzgaRaizDeDiseno(Unidad, '', 0);
    if Unidad.Raiz = rdDesconocida then
    begin
      var Registro := RegistroDelIde(Unidad.PasPath, '');
      if Registro <> '' then
        JuzgaRaizDeDiseno(Unidad, Registro, 0);
    end;
    Result := Unidad.Raiz;
  except
    Result := rdDesconocida; // una unidad que no se deja leer
  end;
end;

{ Lo que se dice cuando la raiz de un designer que se registra no se pudo
  juzgar (JuzgaRaizDeDiseno): se escribe como una form, y por que. '' si se
  juzgo o no hay designer que escribir. }
function NotaDeRaiz(const AInfo: TUnitInfo): string;
begin
  Result := '';
  if AInfo.DesignerConNombre and (AInfo.Raiz = rdDesconocida) then
    Result := MsgFmt(SN_UNIT_RAIZ_SIN_JUEZ_FMT, [AInfo.ClassName, AInfo.RaizSinJuez]);
end;

function VariableDeLaClase(const ASrc, AClase: string; out ANombre: string;
  out ALinea, AColumna: Integer; const APreferido: string): Boolean;
var
  U: TUnidadPas;
  Codigo: string;
  Lineas: TArray<string>;
  LImpl, C1, C2, Desde: Integer;
begin
  Result := False;
  ANombre := '';
  ALinea := -1;
  AColumna := -1;
  Codigo := CodigoPascal(ASrc);
  // la clase, por EL lector: la variable va detras de su end
  U := LeeFuentePascal(ASrc);
  try
    var T := U.Clase(AClase);
    if (T = nil) or T.EnImplementation or (T.LineaFin < 0) then
      Exit;
    Desde := T.LineaFin + 1;
    // ...y antes del implementation (su linea, por SeccionEnLineas)
    Lineas := SplitToLines(Codigo);
    if not SeccionEnLineas(Codigo, 'implementation', LImpl, C1, C2) or (LImpl > Length(Lineas)) then
      LImpl := Length(Lineas);
    for var L := Desde to LImpl - 1 do
    begin
      // una linea de un tipo (el campo de otra clase) no es una variable global
      var DeUnTipo := False;
      for var Tipo in U.Tipos do
        if Tipo.Contiene(L) then
          DeUnTipo := True;
      if DeUnTipo then
        Continue;
      var V := TRegEx.Match(Lineas[L], '^\s*(?:var\s+)?((?:' + PATRON_IDENT + '\s*,\s*)*' + PATRON_IDENT +
        ')\s*:\s*' + TRegEx.Escape(AClase) + '\s*;', [roIgnoreCase]);
      if not V.Success then
        Continue;
      // de una lista, la preferida si esta; si no, la primera
      var Elegido := TRegEx.Match(V.Groups[1].Value, PATRON_IDENT);
      if APreferido <> '' then
        for var M in TRegEx.Matches(V.Groups[1].Value, PATRON_IDENT) do
          if MismoIdentificador(M.Value, APreferido) then
            Elegido := M;
      ANombre := Elegido.Value;
      ALinea := L;
      AColumna := V.Groups[1].Index - 1 + Elegido.Index - 1;
      Exit(True);
    end;
  finally
    U.Free;
  end;
end;

function InspectUnit(const APasPath: string; out AInfo: TUnitInfo): string;
var
  Enc, Src, Stem, DName, DClass, Cab, DC, Corte: string;
  Ini, Largo: Integer;
  U: TUnidadPas;
  M: TMetaTable;
  Falta: TFaltaTabla;
begin
  Result := '';
  AInfo := Default(TUnitInfo);
  if not TFile.Exists(APasPath) then
    Exit(NoEsFichero(APasPath, MsgFmt(SR_UNIT_PAS_MISSING_FMT, [APasPath])));
  if SinMayusculas(TPath.GetExtension(APasPath)) <> '.pas' then
    Exit(MsgFmt(SR_UNIT_NOT_PAS_FMT, [TPath.GetFileName(APasPath)]));
  AInfo.PasPath := TPath.GetFullPath(APasPath);
  Src := PatchLoadText(AInfo.PasPath, Enc);
  if not CabeceraDeUnit(Src, Cab, Ini, Largo) then
    Exit(MsgFmt(SR_UNIT_NO_HEADER_FMT, [TPath.GetFileName(APasPath)]));
  // Hay cabecera, pero su nombre no es un nombre de unit. Decir "no tiene
  // cabecera" era falso y mandaba al agente a buscar un fallo que no existia
  // (Hermes, bateria 1.2). Uno con acentos SI lo es (dcc lo compila, medido
  // el 23-sep) y se negaba aqui porque el servidor no lo sabia leer: EL
  // identificador (Lsp.Pascal) lo lee desde el censo del 4-oct-2026.
  if not EsIdentificador(Cab, True) then
    Exit(MsgFmt(SR_UNIT_HEADER_NONASCII_FMT, [TPath.GetFileName(APasPath), Cab]));
  AInfo.UnitName := Cab;
  Stem := TPath.GetFileNameWithoutExtension(AInfo.PasPath);
  if not MismoIdentificador(Stem, AInfo.UnitName) then
    Exit(MsgFmt(SR_UNIT_HEADER_MISMATCH_FMT, [AInfo.UnitName, TPath.GetFileName(APasPath)]));

  // designer pair? el primero que exista, en el orden de DESIGNER_EXTS (.dfm
  // antes que .fmx), por su nombrador
  for var Form in DesignersDeUnidad(AInfo.PasPath) do
    if TFile.Exists(Form) then
    begin
      AInfo.Designer := Form;
      AInfo.FormType := SinMayusculas(TPath.GetExtension(Form).Substring(1));
      Break;
    end;
  if AInfo.Designer = '' then
    Exit;

  // the designer's root object names the form; the .pas gives the ancestor,
  // read by THE class reader (Lsp.PascalDecl) on its CODE: a commented class
  // ('TViejo = class(TForm)' between braces) is not the form's (censo del
  // lexico, 2-oct-2026)
  U := LeeFuentePascal(Src);
  try
    if DesignerHeaderName(AInfo.Designer, DName, DClass) then
    begin
      AInfo.FormName := DName;
      AInfo.ClassName := DClass;
      var VL, VC: Integer;
      VariableDeLaClase(Src, DClass, AInfo.Variable, VL, VC, DName);
      var T := U.Clase(DClass);
      if T <> nil then
        AInfo.Ancestor := T.Ancestro;
    end
    else
    begin
      // un designer cuya cabecera no se deja leer (danado): la primera clase
      // de la unidad que SU juez dice que es una raiz del IDE (una form, un
      // frame o un modulo: Lsp.DesignerMeta.RaizDeDiseno, la tabla sin
      // esperar), y su variable. Era una regex del nombre del ancestro
      // (TForm*, TDataModule*, TFrame*): un TFormatter = class(TFormatBase)
      // era la form
      M := MetaTable(EsDesignerFmx(AInfo.Designer), Falta, 0);
      if M <> nil then
        for var T in U.Tipos do
          if (T.Clase = ctClase) and (T.Contenedor = '') and
             (RaizDeDiseno(M, AInfo.PasPath, Src, T.Nombre, DC, Corte) <> rdDesconocida) then
          begin
            AInfo.ClassName := T.Nombre;
            AInfo.Ancestor := T.Ancestro;
            Break;
          end;
      if AInfo.ClassName <> '' then
      begin
        var VLinea, VCol: Integer;
        VariableDeLaClase(Src, AInfo.ClassName, AInfo.FormName, VLinea, VCol);
        AInfo.Variable := AInfo.FormName;
      end;
    end;
  finally
    U.Free;
  end;
end;

{ ---- .dpr uses clause ---- }

function CabeceraDeUnit(const ASrc: string; out ANombre: string;
  out AInicio, ALargo: Integer): Boolean;
var
  Cab: TCabeceraFuente;
begin
  ANombre := '';
  AInicio := 0;
  ALargo := 0;
  // EL lector de la cabecera (Lsp.Pascal): aqui habia una regex que no
  // leia 'unit A . B;' (inventario del 10-oct-2026)
  Result := CabeceraDeFuente(CodigoPascal(ASrc), Cab) and (Cab.Palabra = 'unit') and
    (Cab.NombreLen > 0);
  if Result then
  begin
    AInicio := Cab.NombreIni;
    ALargo := Cab.NombreLen;
    ANombre := Cab.Nombre;
  end;
end;

function BuildEntry(const AInfo: TUnitInfo; const AInclude: string): string;
begin
  if AInfo.IsDesigner then
    Result := EntradaDelUses(AInfo.UnitName, AInclude, AInfo.FormName, AInfo.DesignClass)
  else
    Result := EntradaDelUses(AInfo.UnitName, AInclude, '', '');
end;

function LecturasDelIn(const AFuente: string; out AUnidades, AEscritas, ARutas: TArray<string>): string;
var
  SinIn: TArray<string>;
begin
  Result := LecturasDelIn(AFuente, AUnidades, AEscritas, ARutas, SinIn);
end;

function LecturasDelIn(const AFuente: string; out AUnidades, AEscritas, ARutas, ASinIn: TArray<string>): string;
var
  Enc: string;
  U: TUsesClause;
  L: TEntradaDeUses;
begin
  Result := '';
  AUnidades := nil;
  AEscritas := nil;
  ARutas := nil;
  ASinIn := nil;
  U := FindUses(PatchLoadText(AFuente, Enc));
  if not U.Found then
    Exit;
  // las de todas las ramas: dcc lee la que este activa, y la puerta no sabe
  // cual sera (una rama partida no se reescribe, pero se compila)
  for var E in TodasLasEntradas(U) do
  begin
    Result := NegativaDeEntradaIlegible(U.Keyword, TPath.GetFileName(AFuente), E);
    if Result <> '' then
      Exit;
    L := LeeEntradaDeUses(E);
    if L.Include = '' then
    begin
      ASinIn := ASinIn + [L.Nombre];
      Continue; // una de la biblioteca: la busca dcc en sus rutas, juzgadas aparte
    end;
    AUnidades := AUnidades + [L.Nombre];
    AEscritas := AEscritas + [L.Include];
    ARutas := ARutas + [RutaDeInclude(AFuente, L.Include)];
  end;
end;

function LineaCreateForm(const AClase, AVariable: string): string;
begin
  Result := 'Application.CreateForm(' + AClase + ', ' + AVariable + ');';
end;

function CreateFormLine(const AInfo: TUnitInfo): string;
begin
  // (con la variable que la unidad declara: casi siempre la del Name de su designer)
  Result := LineaCreateForm(AInfo.ClassName, AInfo.Variable);
end;

type
  TCreateFormLeido = record
    Ini, Lon: Integer;    // la sentencia en el texto (1-based), con su ';'
    Clase, Variable: string;
  end;

{ Los CreateForm(Clase, Variable) del CODIGO de ATexto, en orden, aunque
  vayan partidos en varias lineas: EL lector de lo que escribe
  LineaCreateForm. Eran cuatro regex linea a linea en InsertCreateForm y
  RemoveCreateForm, y uno partido no se quitaba: remove-unit lo dejaba y el
  .dpr no compilaba (medido el 25-oct-2026). Lo de detras del ')' solo en
  su linea: con un \s* que cruzaba el salto, quitar la sentencia pegaba la
  linea siguiente. }
function CreateFormsDe(const ATexto: string): TArray<TCreateFormLeido>;
var
  C: TCreateFormLeido;
begin
  Result := [];
  for var M in TRegEx.Matches(CodigoPascal(ATexto), '(?:' + PATRON_NO_IDENT_ANTES + 'Application\s*\.\s*)?' +
    PATRON_NO_IDENT_ANTES + 'CreateForm\s*\(\s*(' + PATRON_IDENT_PUNTOS + ')\s*,\s*(' + PATRON_IDENT +
    ')\s*\)[ \t]*;?', [roIgnoreCase]) do
  begin
    C.Ini := M.Index;
    C.Lon := M.Length;
    C.Clase := M.Groups[1].Value;
    C.Variable := M.Groups[2].Value;
    Result := Result + [C];
  end;
end;

{ Inserts the CreateForm after the last existing CreateForm, else right
  before Application.Run. Returns False when neither anchor exists. Lo que
  busca, en el CODIGO: un Application.Run comentado encima del de verdad
  se llevaba el CreateForm DENTRO del comentario, y uno comentado de la
  misma clase pasaba por "ya esta" (revision de la 1.10.0, medido con
  delphi_create form-vcl). }
function InsertCreateForm(var Dpr: string; const AInfo: TUnitInfo): Boolean;
var
  Lines, Vista: TArray<string>;
  Leidos: TArray<TCreateFormLeido>;
  I, Last, RunAt: Integer;
  NL, Indent: string;
begin
  Result := False;
  Leidos := CreateFormsDe(Dpr);
  for var C in Leidos do
    if MismoIdentificador(C.Clase, AInfo.ClassName) then
      Exit(True); // already there
  NL := SaltoDominante(Dpr);
  Lines := SplitToLines(Dpr); // el troceador del motor: un CR suelto es salto
  Vista := SplitToLines(CodigoPascal(Dpr));
  // la linea donde ACABA el ultimo: uno partido en dos acaba en la segunda
  Last := -1;
  if Length(Leidos) > 0 then
    Last := LineaDePosicion(Dpr, Leidos[High(Leidos)].Ini + Leidos[High(Leidos)].Lon - 1) - 1;
  RunAt := -1;
  for I := 0 to High(Lines) do
    if TRegEx.IsMatch(Vista[I], '^\s*Application\.Run\b', [roIgnoreCase]) then
    begin
      RunAt := I;
      Break;
    end;
  if (Last = -1) and (RunAt = -1) then
    Exit;
  // La linea entra con el compositor de todos (CambiaLineasEnSuTexto): las
  // demas, con SU salto. Unidas todas al dominante, un .dpr mixto salia
  // entero a ese salto (1.18.2)
  // right before Application.Run, like the IDE: a CreateForm placed after
  // the last one could land inside that one's conditional block
  if RunAt <> -1 then
  begin
    // la sangria, con el lector de la casa (Lsp.Lineas.LeadingWhite):
    // habia cinco copias a mano con TrimLeft, que se lleva tambien los
    // caracteres de control (#0..#31) a la linea nueva (1.15.0)
    Indent := LeadingWhite(Lines[RunAt]);
    Dpr := CambiaLineasEnSuTexto(Dpr, RunAt, 0, [Indent + CreateFormLine(AInfo)], NL);
  end
  else
  begin
    Indent := LeadingWhite(Lines[Last]);
    Dpr := CambiaLineasEnSuTexto(Dpr, Last + 1, 0, [Indent + CreateFormLine(AInfo)], NL);
  end;
  Result := True;
end;

{ Drops every Application.CreateForm naming AClass or AVar - del CODIGO
  (CreateFormsDe): uno comentado se queda; uno partido en varias lineas se
  va entero; y de una linea que lleva algo mas (el cierre de un comentario
  de encima) se va la sentencia sola: la llave que cerraba el comentario
  detras de un CreateForm se iba con el, y el comentario quedaba abierto
  hasta el final (revision de la 1.10.0, medido con remove-unit). }
function RemoveCreateForm(var Dpr: string; const AClassName, AFormName: string): Integer;
var
  Leidos: TArray<TCreateFormLeido>;
  Lines: TArray<string>;
  NL: string;
begin
  Result := 0;
  if (AClassName = '') and (AFormName = '') then
    Exit;
  NL := SaltoDominante(Dpr);
  Leidos := CreateFormsDe(Dpr);
  // De abajo arriba: quitar una sentencia no mueve lo de delante, donde
  // estan las que quedan por mirar. Cada una con el compositor de todos
  // (CambiaLineasEnSuTexto): las demas lineas, con SU salto. Unidas todas al
  // dominante, un .dpr mixto salia entero a ese salto (1.18.2)
  for var K := High(Leidos) downto 0 do
  begin
    var C := Leidos[K];
    if AClassName <> '' then
    begin
      if not MismoIdentificador(C.Clase, AClassName) then
        Continue;
    end
    else if not MismoIdentificador(C.Variable, AFormName) then
      Continue;
    Inc(Result);
    // la sentencia sola: lo de delante en su primera linea y lo de detras en
    // la ultima se quedan (entre ello puede ir el cierre del comentario de
    // encima: con la linea entera se iba la llave)
    var Fin := C.Ini + C.Lon - 1;
    var L1 := LineaDePosicion(Dpr, C.Ini) - 1;
    var L2 := LineaDePosicion(Dpr, Fin) - 1;
    Lines := SplitToLines(Dpr);
    var Resto := Copy(Lines[L1], 1, C.Ini - InicioDeLaLinea(Dpr, C.Ini)) +
      Copy(Lines[L2], Fin - InicioDeLaLinea(Dpr, Fin) + 2, MaxInt);
    if Resto.Trim <> '' then
      Dpr := CambiaLineasEnSuTexto(Dpr, L1, L2 - L1 + 1, [Resto.TrimRight], NL)
    else
      Dpr := CambiaLineasEnSuTexto(Dpr, L1, L2 - L1 + 1, nil, NL);
  end;
end;

{ ---- .dproj DCCReference ---- }

function DccRefXml(const AInfo: TUnitInfo; const AInclude: string): string;
const
  CRLF = #13#10;
begin
  if AInfo.DesignerConNombre then
  begin
    Result := '        <DCCReference ' + XmlAtributo('Include', AInclude) + '>' + CRLF +
      LineaXml('            ', 'Form', AInfo.FormName);
    if AInfo.FormType <> '' then
      Result := Result + LineaXml('            ', 'FormType', AInfo.FormType);
    if AInfo.DesignClass <> '' then
      Result := Result + LineaXml('            ', 'DesignClass', AInfo.DesignClass);
    Result := Result + '        </DCCReference>' + CRLF;
  end
  else
    Result := '        <DCCReference ' + XmlAtributo('Include', AInclude) + '/>' + CRLF;
end;

{ LA clave con la que se comparan dos Include (de un .dproj o de un uses): la
  del disco (ClaveDeRuta) y con barras de Windows. El IDE escribe '\', y un
  agente o una herramienta pueden escribir '/' (estaba a mano en cuatro sitios). }
function ClaveDeInclude(const AInclude: string): string;
begin
  Result := ClaveDeRuta(ConBarrasDeWindows(AInclude));
end;

{ LA clave del FICHERO que nombra el Include AInclude de AFichero (un .dpr o
  un .dproj), resuelto desde el (RutaDeInclude, EL resolutor); el texto
  (ClaveDeInclude) si no se resuelve. Comparando el TEXTO, '.\U.pas' en el
  .dproj no era 'U.pas' del .dpr: remove-unit dejaba huerfana la
  DCCReference, add-unit anadia otra y view decia dproj:false (revisor del
  paisaje de la 1.28, J5). }
function ClaveDeIncludeDe(const AFichero, AInclude: string): string;
begin
  var Full := RutaDeInclude(AFichero, AInclude);
  if Full <> '' then
    Result := ClaveDeRuta(NormPath(Full))
  else
    Result := ClaveDeInclude(AInclude);
end;

{ Finds the element for AInclude - relative to the .dpr ADpr - in the .dproj
  ADproj (Xml): the DCCReference that names the SAME file (ClaveDeIncludeDe).
  Returns its [Start, Len) in Xml including the trailing newline. }
function FindDccRef(const Xml, ADproj, ADpr, AInclude: string; out AStart, ALen: Integer): Boolean;
var
  Want: string;
  Hasta: Integer;
begin
  // por EL analisis del .dproj (TramosDeEtiqueta, AtributoDeTramo): era una
  // regex con el Include el primero, entre comillas dobles, y la etiqueta
  // sola en su linea
  Result := False;
  Want := ClaveDeIncludeDe(ADpr, AInclude);
  for var T in TramosDeEtiqueta(Xml, 'DCCReference', True) do
    if ClaveDeIncludeDe(ADproj, AtributoDeTramo(Xml, T, 'DCCReference', 'Include')) = Want then
    begin
      ConSuLinea(Xml, T.Abre, T.Cierra, AStart, Hasta);
      ALen := Hasta - AStart;
      Exit(True);
    end;
end;

{ Inserts the element after the last DCCReference; else after </DelphiCompile>;
  else before the first <BuildConfiguration; else before the first </ItemGroup>.
  ADeRequires: the .dcp of a requires goes where the IDE writes it, after the
  last .dcp and the first right after </DelphiCompile>, ahead of the units (the
  17 packages of the Samples, measured 8-nov-2026). }
function InsertDccRef(const Xml, AElement: string; ADeRequires: Boolean = False): string;
var
  At, Desde, Hasta: Integer;
begin
  // los mismos cuatro sitios, por EL analisis (eran cuatro regex)
  var Refs := TramosDeEtiqueta(Xml, 'DCCReference', True);
  if ADeRequires then
  begin
    // las de .dcp solas: si no hay ninguna, el primer sitio es </DelphiCompile>
    var Dcps: TArray<TTramoXml> := [];
    for var T in Refs do
      if SameText(TPath.GetExtension(AtributoDeTramo(Xml, T, 'DCCReference', 'Include')), '.dcp') then
        Dcps := Dcps + [T];
    Refs := Dcps;
  end;
  var Compila := TramosDeEtiqueta(Xml, 'DelphiCompile', True);
  var Configs := TramosDeEtiqueta(Xml, 'BuildConfiguration', True);
  var Grupos := TramosDeEtiqueta(Xml, 'ItemGroup');
  if Length(Refs) > 0 then
    ConSuLinea(Xml, Refs[High(Refs)].Abre, Refs[High(Refs)].Cierra, Desde, At)
  else if Length(Compila) > 0 then
    ConSuLinea(Xml, Compila[0].Abre, Compila[0].Cierra, Desde, At)
  else if Length(Configs) > 0 then
    ConSuLinea(Xml, Configs[0].Abre, Configs[0].Cierra, At, Hasta)
  else if Length(Grupos) > 0 then
    ConSuLinea(Xml, Grupos[0].Fin, Grupos[0].Cierra, At, Hasta)
  else
    Exit(Xml); // no ItemGroup at all: the caller reports "not in .dproj"
  Result := Copy(Xml, 1, At - 1) + AElement + Copy(Xml, At, MaxInt);
end;

{ ---- public operations ---- }

// (definidas mas abajo, con SoloEnUnCondicional: las preguntan tambien add-unit y requires)
function EntradaSoloEnCondicional(const U: TUsesClause; AIndice: Integer): Boolean; forward;
function NegativaEnCondicional(const U: TUsesClause; const ANombres: TArray<string>;
  const ASec, AFichero: string): string; forward;

function AddProjectUnitNucleo(const AProject, APasPath: string;
  ARaizDelCreador: TRaizDeDiseno; APrevia: PPreviaDeRaiz; AAutoCreate: Boolean): string;
var
  Dpr, Dproj, Enc, Text, Include, Entry, Note: string;
  Info: TUnitInfo;
  U: TUsesClause;
  E: string;
  Present, Completada, Estrenada, EsPaquete, ConCreateForm: Boolean;
  Entries: TArray<string>;
  S, L: Integer;
begin
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result <> '' then
    Exit;
  Result := InspectUnit(APasPath, Info);
  if Result <> '' then
    Exit;
  // lo que es su raiz para el IDE, con la tabla como este: quien la espera lo
  // hace antes de coger el cerrojo; y su cadena y el registro de los otros
  // proyectos, juzgados antes tambien (APrevia, PrejuzgaRaiz: V177 de la 1.23.1,
  // K5 de la 1.31.1)
  JuzgaRaizEnElCerrojo(Info, Info.PasPath, Dproj, ARaizDelCreador, APrevia);
  Include := IncludeFor(Dpr, Info.PasPath);

  // .dpr
  Text := PatchLoadText(Dpr, Enc);
  U := FindUses(Text);
  Estrenada := False;
  if not U.Found then
  begin
    // Un paquete recien creado no tiene clausula contains (una vacia no es
    // legal): la primera unit la estrena, justo antes del end. final.
    if SameText(U.Keyword, 'contains') then
    begin
      Estrenada := True;
      // el end. final, por EL lector (Lsp.Pascal)
      var Ends := EndsConPunto(CodigoPascal(Text));
      if Length(Ends) = 0 then
        Exit(MsgFmt(SR_UNIT_NO_USES_FMT, [TPath.GetFileName(Dpr)]));
      // por EL escritor de una clausula nueva (D9 del revisor de la 1.28)
      EstrenaClausulaDelante(Text, Ends[0].Ini, 'contains', BuildEntry(Info, Include));
      PatchSaveText(Dpr, Text, Enc);
      Text := PatchLoadText(Dpr, Enc);
      U := FindUses(Text);
    end
    else
    begin
      // Un programa al que se le quito su ULTIMA unit tampoco la tiene (se va
      // entera: decima revision): la estrena justo tras la cabecera.
      if EstrenaUsesTrasCabecera(Text, BuildEntry(Info, Include)) then
      begin
        Estrenada := True;
        PatchSaveText(Dpr, Text, Enc);
        Text := PatchLoadText(Dpr, Enc);
        U := FindUses(Text);
      end;
    end;
    if not U.Found then
      Exit(MsgFmt(SR_UNIT_NO_USES_FMT, [TPath.GetFileName(Dpr)]));
  end;
  var NoSe := ClausulaQueNoSeReescribe(U, TPath.GetFileName(Dpr));
  if NoSe <> '' then
    Exit(NoSe);
  Present := False;
  Completada := False;
  Entries := U.Entries;
  for var I := 0 to High(Entries) do
    if MismoIdentificador(EntryUnitName(Entries[I]), Info.UnitName) then
    begin
      // la que la clausula lleva SOLO dentro de un condicional no esta en todas las
      // configuraciones: USES-027, como adduses (NegativaEnCondicional; 4L de la ronda 4)
      if EntradaSoloEnCondicional(U, I) then
        Exit(NegativaEnCondicional(U, [Info.UnitName], '', TPath.GetFileName(Dpr)));
      Present := True;
      if EntryInclude(Entries[I]) <> '' then
        Include := EntryInclude(Entries[I]) // the .dproj element follows the .dpr entry
      else
      begin
        // Presente por el NOMBRE pero sin clausula in: se daba por hecha
        // ("ya estaba, nada que cambiar"), se refrescaba el .dproj y el .dpr
        // se quedaba sin la ruta, asi que dcc no encontraba una unit de otra
        // carpeta (F2613). Medido 2026-09-23 (Hermes, bateria 1.2). Se
        // completa la entrada como la escribiria el IDE, conservando la
        // directiva o comentario que la preceda.
        Entries[I] := EntradaReescrita(Entries[I], BuildEntry(Info, Include));
        Completada := True;
      end;
    end;
  Note := '';
  if not Present then
  begin
    // (lo nuevo no va a una clausula entera dentro de un condicional: L12)
    Result := ClausulaQueNoAdmiteNuevas(U, '', TPath.GetFileName(Dpr), [Info.UnitName]);
    if Result <> '' then
      Exit;
    Entries := Entries + [BuildEntry(Info, Include)];
    Text := ReplaceUses(Text, U, Entries);
  end
  else if Completada then
    Text := ReplaceUses(Text, U, Entries);
  // un paquete no lleva CreateForm (no tiene programa principal): se
  // intentaba, contestaba CFG-046 y el mensaje decia "+ CreateForm" (P9)
  // ...y lo es por su cabecera, como lo compila dcc (EsFuenteDePaquete, A30)
  EsPaquete := EsFuenteDePaquete(Text);
  // ...ni el de un programa sin Application.Run ni otro CreateForm (una
  // consola): el mensaje dice lo que QUEDO en el .dpr, no lo que el form
  // pediria. Anunciaba "+ Application.CreateForm" y CFG-046 lo desmentia en
  // la linea siguiente (Hermes, 15-oct-2026, informe 1938c; gemelo de P9)
  ConCreateForm := False;
  if Info.NeedsCreateForm and not EsPaquete and AAutoCreate then
  begin
    // sin una variable de su clase no hay a quien crearlo: la linea no compilaria (revisor de la 1.38)
    if Info.Variable = '' then
      Note := MsgFmt(SN_UNIT_SIN_VARIABLE_FMT, [Info.UnitName, Info.ClassName])
    else
    begin
      ConCreateForm := InsertCreateForm(Text, Info);
      if not ConCreateForm then
        Note := MsgText(SN_UNIT_NO_RUN_ANCHOR);
    end;
  end
  else if Info.NeedsCreateForm and not EsPaquete then
    // sin crear al arrancar, como "Available forms" en las opciones del
    // proyecto: el que ya tenia (una unit que se registra otra vez) se va
    RemoveCreateForm(Text, Info.ClassName, Info.FormName);
  PatchSaveText(Dpr, Text, Enc);

  // .dproj
  if TFile.Exists(Dproj) then
  begin
    Text := PatchLoadText(Dproj, Enc);
    if FindDccRef(Text, Dproj, Dpr, Include, S, L) then
    begin
      // refresh the element (a plain unit that gained a form, for instance)
      Text := Copy(Text, 1, S - 1) + DccRefXml(Info, Include) + Copy(Text, S + L, MaxInt);
    end
    else
    begin
      Entry := InsertDccRef(Text, DccRefXml(Info, Include));
      if Entry = Text then
        Note := Note + IfThen(Note <> '', ' ', '') + MsgText(SN_UNIT_NO_ITEMGROUP)
      else
        Text := Entry;
    end;
    // con el salto del .dproj (DccRefXml compone en CRLF): add-unit metia
    // CRLF en un .dproj en LF (novena revision)
    PatchSaveConSuSalto(Dproj, Text, Enc);
  end
  else
    Note := Note + IfThen(Note <> '', ' ', '') + MsgFmt(SN_UNIT_NO_DPROJ_FMT, [TPath.GetFileName(Dpr)]);
  if NotaDeRaiz(Info) <> '' then
    Note := Note + IfThen(Note <> '', ' ', '') + NotaDeRaiz(Info);

  if Completada then
    Result := MsgFmt(SN_UNIT_COMPLETED_FMT, [Info.UnitName, TPath.GetFileName(Dpr),
      Info.UnitName, Include])
  else if Present and not Estrenada then
    Result := MsgFmt(SN_UNIT_PRESENT_FMT, [Info.UnitName, TPath.GetFileName(Dpr)])
  else if Info.IsDesigner then
    Result := MsgFmt(SN_UNIT_ADDED_FORM_FMT, [Info.UnitName, Include, Info.FormName,
      Info.ClassName, TPath.GetFileName(Dpr), U.Keyword, TPath.GetFileName(Dpr),
      IfThen(ConCreateForm, MsgText(SN_UNIT_CREATEFORM),
        IfThen(Info.NeedsCreateForm and not EsPaquete and not AAutoCreate, MsgText(SN_UNIT_SIN_CREATEFORM), ''))])
  else
    Result := MsgFmt(SN_UNIT_ADDED_FMT, [Info.UnitName, Include, TPath.GetFileName(Dpr),
      U.Keyword, TPath.GetFileName(Dpr)]);
  if Note <> '' then
    Result := Result + #10 + Note;
end;

{ Un cambio del proyecto (el .dpr/.dpk y su .dproj) TODO O NADA: si la accion
  lanza o falla a mitad (un .dproj que otro proceso tiene abierto), lo ya
  escrito vuelve. Registrar una unit escribia el .dpr y contestaba "repite"
  con el .dproj sin tocar (quinta revision). }
function ProyectoTodoONada(const AProject: string; const AMas: TArray<string>;
  const AAccion: TFunc<string>): string; overload;
var
  Dpr, Dproj: string;
  Rutas: TArray<string>;
begin
  if ResolveProjectPair(AProject, Dpr, Dproj) <> '' then
    Exit(AAccion()); // la accion dira lo que no cuadra; no hay que deshacer
  // AMas: lo que la accion reescribe ADEMAS del par (un rename, las units)
  Rutas := [Dpr, Dproj];
  Rutas := Rutas + AMas;
  // la foto y su vuelta atras, las de todos (Lsp.TodoONada.FicherosTodoONada)
  Result := FicherosTodoONada(Rutas,
    function: string
    begin
      Result := AAccion();
    end);
end;

function ProyectoTodoONada(const AProject: string; const AAccion: TFunc<string>): string; overload;
begin
  Result := ProyectoTodoONada(AProject, [], AAccion);
end;

{ ---- W20 de la 1.35: un .rc en el build, como lo pone el IDE ---- }
{ El juez, medido el 18-dic-2026 con el IDE (Proyecto > Anadir al proyecto > un .rc > Guardar todo):
  en el .dpr, tras la cabecera y su linea en blanco, la directiva R con el .res y el .rc y otra linea
  en blanco; en el .dproj, su RcCompile detras del DelphiCompile. msbuild compila ESE, no la
  directiva: con ella sola, E1026 (el MURO .rc de vigilar, medido el 17-dic). }

{ La clave del .rc de la directiva X de ADpr - una de recurso con dos rutas, el .res y el .rc: la
  SEGUNDA, por EL troceador (TrozosDeDirectiva) - como la del fichero que nombra
  (ClaveDeIncludeDe); '' si no es de recurso o no lleva un .rc. }
function ClaveDelRcDe(const ADpr: string; const X: TDirectivaPascal): string;
begin
  Result := '';
  if DirectivaDeFicheroDe(X.Nombre) <> dfRecurso then
    Exit;
  var Trozos := TrozosDeDirectiva(X.Argumento, 2);
  if (Length(Trozos) = 2) and SameText(TPath.GetExtension(Trozos[1].Texto), '.rc') then
    Result := ClaveDeIncludeDe(ADpr, Trozos[1].Texto);
end;

{ EL escritor del RcCompile de un .rc, como lo escribe el IDE: su Include y dentro el .res que sale
  de el, con el sangrado de sus hermanos y el salto AEol del fichero. }
function RcCompileXml(const AIncludeRc, AIncludeRes, AEol: string): string;
begin
  Result := '        <RcCompile ' + XmlAtributo('Include', AIncludeRc) + '>' + AEol +
    StringReplace(LineaXml('            ', 'Form', AIncludeRes), #13#10, AEol, [rfReplaceAll]) +
    '        </RcCompile>' + AEol;
end;

{ El RcCompile del .rc de clave AClave en el .dproj ADproj (Xml), con su linea: [AStart, ALen). }
function FindRcCompile(const Xml, ADproj, AClave: string; out AStart, ALen: Integer): Boolean;
var
  Hasta: Integer;
begin
  Result := False;
  for var T in TramosDeEtiqueta(Xml, 'RcCompile', True) do
    if ClaveDeIncludeDe(ADproj, AtributoDeTramo(Xml, T, 'RcCompile', 'Include')) = AClave then
    begin
      ConSuLinea(Xml, T.Abre, T.Cierra, AStart, Hasta);
      ALen := Hasta - AStart;
      Exit(True);
    end;
end;

{ Donde el IDE pone un RcCompile: tras el ultimo que haya; si no, tras el DelphiCompile (antes de
  las unidades); sin el, donde iria una unidad (InsertDccRef). }
function InsertRcCompile(const Xml, AElement: string): string;
var
  Desde, At: Integer;
begin
  var Rcs := TramosDeEtiqueta(Xml, 'RcCompile', True);
  var Compila := TramosDeEtiqueta(Xml, 'DelphiCompile', True);
  if Length(Rcs) > 0 then
    ConSuLinea(Xml, Rcs[High(Rcs)].Abre, Rcs[High(Rcs)].Cierra, Desde, At)
  else if Length(Compila) > 0 then
    ConSuLinea(Xml, Compila[0].Abre, Compila[0].Cierra, Desde, At)
  else
    Exit(InsertDccRef(Xml, AElement));
  Result := Copy(Xml, 1, At - 1) + AElement + Copy(Xml, At, MaxInt);
end;

{ El principio de la linea que sigue a la de ADesde en ATexto y, si es una linea en blanco, a ella:
  donde va una directiva de un .rc (tras la cabecera o tras la ultima de otro .rc). }
function TrasSuLineaYLaBlanca(const ATexto: string; ADesde: Integer; const AEol: string): Integer;
begin
  // el fin de linea por EL de Lsp.Pascal, que no corta un comentario de varias lineas: 'program P; { mi
  // app' + 'version 2 }' recibia la directiva dentro y el .dpr dejaba de compilar (D4 de la 1.37, medido)
  Result := FinDeLinea(ATexto, ADesde);
  if Result > Length(ATexto) then
    Exit(Length(ATexto) + 1);
  // el salto que HAY, no el del fichero: con un LF suelto en uno de CRLF caia dentro de la palabra siguiente
  Inc(Result, (if Copy(ATexto, Result, 2) = #13#10 then 2 else 1));
  var Q := Pos(AEol, ATexto, Result);
  if (Q > 0) and (Trim(Copy(ATexto, Result, Q - Result)) = '') then
    Result := Q + Length(AEol);
end;

{ EL sitio de una directiva de recursos NUEVA en el .dpr ATexto (la del .dres, la de un .rc): tras
  la linea de ADesde - la cabecera o la ultima directiva de otro .rc - y su blanca. 0 si ahi sigue
  abierto un condicional (se abre en esa misma linea: "program X;" y detras un IFDEF): la directiva
  caeria dentro y el compilador la enlazaria solo donde se cumple. add-resource y add-unit la
  ponian alli con CFG-167, y el Release salia sin el recurso (D08 de la auditoria diferencial de la
  1.36.0, medido con FindResource). Por EL lector de directivas (PrimerCondicionalAbierto). }
function SitioDeDirectivaDeRecursos(const ATexto: string; ADesde: Integer; const AEol: string): Integer;
begin
  Result := TrasSuLineaYLaBlanca(ATexto, ADesde, AEol);
  if PrimerCondicionalAbierto(Copy(ATexto, 1, Result - 1)) > 0 then
    Result := 0;
end;

function AddProjectRcNucleo(const AProject, ARcPath: string): string;
var
  Dpr, Dproj, Enc, EncX, Text, Xml: string;
  Cab: TCabeceraFuente;
  S, L: Integer;
begin
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result <> '' then
    Exit;
  if not TFile.Exists(ARcPath) then
    Exit(MsgFmt(SR_UNIT_RC_MISSING_FMT, [ARcPath]));
  Text := PatchLoadText(Dpr, Enc);
  if EsFuenteDePaquete(Text) then
    Exit(MsgFmt(SR_UNIT_RC_PAQUETE_FMT, [TPath.GetFileName(ARcPath), TPath.GetFileName(Dpr)]));
  // las rutas como las escribe el proyecto (IncludeFor: relativa a su .dpr), el .res al lado
  var IncRc := IncludeFor(Dpr, ARcPath);
  // dcc lee la directiva solo hasta la primera comilla, y QuotedStr la doblaba: dos ADDED, una
  // directiva que nadie lee y E1026 (revisor del paisaje de la 1.35, medido)
  if IncRc.Contains('''') then
    Exit(MsgFmt(SR_UNIT_RC_COMILLA_FMT, [TPath.GetFileName(ARcPath), TPath.GetFileName(Dpr), IncRc]));
  // la .res, en la carpeta del PROYECTO aunque el .rc este en otra: ahi la deja msbuild
  // ($(BRCC_OutputDir) vacio + el nombre del .rc) y asi la escribe el IDE (MEDIDO el 19-dic-2026
  // con David, vivo135rc-sub: {$R 'Mis Recursos.res' 'sub dir\Mis Recursos.rc'} y
  // <Form>Mis Recursos.res</Form>). Con la carpeta del .rc, E1026 (revisor de correccion de la 1.35)
  var IncRes := TPath.ChangeExtension(TPath.GetFileName(IncRc), '.res');
  var Clave := ClaveDeIncludeDe(Dpr, IncRc);
  var Directiva := '{$R ' + QuotedStr(IncRes) + ' ' + QuotedStr(IncRc) + '}';
  // (si este .rc aun no lo compila el proyecto) su .res no puede ser la de otra cosa del MISMO build,
  // por EL nombrador de lo que escribe un build (BuildResourceFiles): la de version o la de otro .rc
  // del mismo nombre; una pisaria a la otra sin un error (revisores de la 1.35, medido)
  if not FindRcCompile(PatchLoadText(Dproj, EncX), Dproj, Clave, S, L) then
    for var Ya in BuildResourceFiles(Dproj) do
      if SameText(TPath.GetExtension(Ya), '.res') and
         (ClaveDeRuta(TPath.GetFileName(Ya)) = ClaveDeRuta(IncRes)) then
        Exit(MsgFmt(SR_UNIT_RC_RES_CHOCA_FMT, [TPath.GetFileName(ARcPath), TPath.GetFileName(Dproj), IncRes,
          (if ClaveDeRuta(Ya) = ClaveDeRuta(ResDeVersionEn(TPath.GetDirectoryName(Ya), Dproj))
           then MsgText(SF_UNIT_RC_RES_DE_VERSION) else MsgText(SF_UNIT_RC_RES_DE_OTRO))]));
  var Escrito := False;
  var EnDpr := False;
  var SoloBajoCondicion := False;
  var TrasUltima := 0;
  for var X in DirectivasPascal(Text) do
    if ClaveDelRcDe(Dpr, X) <> '' then
    begin
      // la que esta dentro de un condicional ni cuenta como enlazada siempre ni da sitio a la nueva:
      // detras de ella caeria dentro del bloque (F22 de la auditoria externa de la 1.35; por EL
      // lector de directivas)
      if PrimerCondicionalAbierto(Copy(Text, 1, X.Inicio - 1)) > 0 then
      begin
        SoloBajoCondicion := SoloBajoCondicion or (ClaveDelRcDe(Dpr, X) = Clave);
        Continue;
      end;
      EnDpr := EnDpr or (ClaveDelRcDe(Dpr, X) = Clave);
      TrasUltima := X.Inicio + X.Largo;
    end;
  if not EnDpr and SoloBajoCondicion then
    Exit(MsgFmt(SR_DIRECTIVA_SOLO_BAJO_CONDICION_FMT, [Directiva, TPath.GetFileName(Dpr), 'add-unit']));
  if not EnDpr then
  begin
    if not CabeceraDeFuente(CodigoPascal(Text), Cab) or not MatchText(Cab.Palabra, ['program', 'library']) then
      Exit(MsgFmt(SR_UNIT_RC_SIN_CABECERA_FMT, [TPath.GetFileName(Dpr)]));
    var Eol := SaltoDominante(Text); // EL salto de un texto (Lsp.Lineas)
    var At := SitioDeDirectivaDeRecursos(Text, (if TrasUltima > 0 then TrasUltima else Cab.Fin), Eol);
    if At = 0 then
      Exit(MsgFmt(SR_DIRECTIVA_SITIO_BAJO_CONDICION_FMT, [Directiva, TPath.GetFileName(Dpr), 'add-unit']));
    Text := Copy(Text, 1, At - 1) + Directiva + Eol + Eol + Copy(Text, At, MaxInt);
    PatchSaveText(Dpr, Text, Enc);
    Escrito := True;
  end;
  Xml := PatchLoadText(Dproj, EncX);
  if not FindRcCompile(Xml, Dproj, Clave, S, L) then
  begin
    Xml := InsertRcCompile(Xml, RcCompileXml(IncRc, IncRes, SaltoDominante(Xml)));
    PatchSaveText(Dproj, Xml, EncX);
    Escrito := True;
  end;
  if Escrito then
    Result := MsgFmt(SN_UNIT_RC_ADDED_FMT, [TPath.GetFileName(ARcPath), TPath.GetFileName(Dproj), Directiva,
      TPath.GetFileName(Dpr), IncRes])
  else
    Result := MsgFmt(SN_UNIT_RC_PRESENT_FMT, [TPath.GetFileName(ARcPath), TPath.GetFileName(Dproj)]);
end;

function RemoveProjectRcNucleo(const AProject, ARcPath: string): string;
var
  Dpr, Dproj, Enc, EncX, Text, Xml: string;
  S, L: Integer;
begin
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result <> '' then
    Exit;
  var Clave := ClaveDeIncludeDe(Dpr, ARcPath);
  var Quitado := False;
  Text := PatchLoadText(Dpr, Enc);
  // TODAS las suyas, de detras adelante (cada una mueve a las que la siguen): una en cada rama de un
  // condicional dejaba la segunda, y el build seguia enlazando el .rc quitado (F22 de la auditoria
  // externa de la 1.35)
  var Directivas := DirectivasPascal(Text);
  var QuitadoDelDpr := False;
  for var K := High(Directivas) downto 0 do
    if ClaveDelRcDe(Dpr, Directivas[K]) = Clave then
    begin
      // solo la directiva: su linea se queda, VACIA si estaba sola. Es lo que hace el IDE (Project
      // Manager > Remove from Project, medido el 18-dic-2026 con la gemela vivo135rc-quita, como al
      // quitar el ultimo recurso de W24); aqui se borraban la linea y la blanca de detras
      Delete(Text, Directivas[K].Inicio, Directivas[K].Largo);
      QuitadoDelDpr := True;
    end;
  if QuitadoDelDpr then
  begin
    PatchSaveText(Dpr, Text, Enc);
    Quitado := True;
  end;
  Xml := PatchLoadText(Dproj, EncX);
  if FindRcCompile(Xml, Dproj, Clave, S, L) then
  begin
    Delete(Xml, S, L);
    PatchSaveText(Dproj, Xml, EncX);
    Quitado := True;
  end;
  if Quitado then
    Result := MsgFmt(SN_UNIT_RC_REMOVED_FMT, [TPath.GetFileName(ARcPath), TPath.GetFileName(Dproj),
      TPath.GetFileName(Dpr)])
  else
    Result := MsgFmt(SN_UNIT_RC_ABSENT_FMT, [TPath.GetFileName(ARcPath), TPath.GetFileName(Dproj)]);
end;

// un .rc va por su nucleo (W20): todo lo de una unidad -su cabecera, su raiz, su uses- no es suyo
function EsRc(const APath: string): Boolean;
begin
  Result := SinMayusculas(TPath.GetExtension(APath)) = '.rc';
end;

// ---- Resources and Images (W24 de la 1.35) ----
// Un fichero como recurso del proyecto, como lo hace el IDE (Proyecto > Resources and Images,
// medido el 18-dic-2026 con dos guardados de David: vivo135res y su gemela que lo quita): en el
// .dproj su <RcItem> (ContainerId ResourceItem, su tipo y su identificador) detras de las
// unidades, y un <DeployFile> del fichero (clase ProjectFile, carpeta .\) en la configuracion y
// la plataforma activas; en el .dpr {$R *.dres} tras la cabecera y su linea en blanco. msbuild
// genera de los RcItem <Proyecto>Resource.rc y lo compila al .dres que va en el exe. Quitar el
// ultimo deja VACIA la linea de {$R *.dres} (el IDE no la borra, medido).

const
  // la clase del Deployment Manager de un fichero del proyecto: la del DeployFile de un recurso
  CLASE_DEL_RECURSO = 'ProjectFile';

// {$R *.dres}: la directiva de los recursos del proyecto
function EsDirectivaDeRecursos(const X: TDirectivaPascal): Boolean;
begin
  Result := (DirectivaDeFicheroDe(X.Nombre) = dfRecurso) and SameText(X.Argumento.Trim, '*.dres');
end;

{ EL escritor del RcItem de un recurso, como lo escribe el IDE: su Include y dentro su contenedor,
  su tipo y su identificador, con el sangrado de sus hermanos y el salto AEol del fichero. }
function RcItemXml(const AInclude, ATipo, AId, AEol: string): string;
begin
  Result := '        <RcItem ' + XmlAtributo('Include', AInclude) + '>' + AEol +
    StringReplace(LineaXml('            ', 'ContainerId', 'ResourceItem') +
      LineaXml('            ', 'ResourceType', ATipo) +
      LineaXml('            ', 'ResourceId', AId), #13#10, AEol, [rfReplaceAll]) +
    '        </RcItem>' + AEol;
end;

{ Donde el IDE pone un item AEtiqueta del proyecto (RcItem, JavaReference): tras el ultimo que
  haya; si no, tras las unidades (las DCCReference) y antes de las BuildConfiguration, medido; sin
  ellas, tras el DelphiCompile; sin el, donde iria una unidad (InsertDccRef). }
function InsertItem(const Xml, AEtiqueta, AElement: string): string;
var
  Desde, At: Integer;
begin
  var Tras := TramosDeEtiqueta(Xml, AEtiqueta, True);
  if Length(Tras) = 0 then
    Tras := TramosDeEtiqueta(Xml, 'DCCReference', True);
  if Length(Tras) = 0 then
    Tras := TramosDeEtiqueta(Xml, 'DelphiCompile', True);
  if Length(Tras) = 0 then
    Exit(InsertDccRef(Xml, AElement));
  ConSuLinea(Xml, Tras[High(Tras)].Abre, Tras[High(Tras)].Cierra, Desde, At);
  Result := Copy(Xml, 1, At - 1) + AElement + Copy(Xml, At, MaxInt);
end;

{ El item AEtiqueta del fichero de clave AClave (ClaveDeIncludeDe) en Xml, el .dproj ADproj }
function FindItem(const Xml, ADproj, AEtiqueta, AClave: string; out ATramo: TTramoXml): Boolean;
begin
  Result := False;
  for var T in TramosDeEtiqueta(Xml, AEtiqueta, True) do
    if ClaveDeIncludeDe(ADproj, AtributoDeTramo(Xml, T, AEtiqueta, 'Include')) = AClave then
    begin
      ATramo := T;
      Exit(True);
    end;
end;

function AddProjectResourceNucleo(const AProject, AFile, AId, ATipo: string): string;
var
  Dpr, Dproj, Enc, EncX, Text, Xml: string;
  Cab: TCabeceraFuente;
  T: TTramoXml;
begin
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result <> '' then
    Exit;
  if not TFile.Exists(AFile) then
    Exit(MsgFmt(SR_UNIT_RC_MISSING_FMT, [AFile]));
  Text := PatchLoadText(Dpr, Enc);
  if EsFuenteDePaquete(Text) then
    Exit(MsgFmt(SR_UNIT_RC_PAQUETE_FMT, [TPath.GetFileName(AFile), TPath.GetFileName(Dpr)]));
  // el tipo y el identificador, por EL juez de un nombre de recurso: el de la puerta del build
  // (W31: msbuild los copia tal cual en el .rc que genera)
  var Tipo := ATipo.Trim;
  if Tipo = '' then
    Tipo := 'RCDATA';
  if not EsNombreDeRecurso(Tipo) then
    Exit(MsgFmt(SR_RECURSO_NO_ES_NOMBRE_FMT, ['value', Tipo]));
  // lo que pide se juzga antes de mirar lo que hay: con un nombre malo, "ya estaba" lo callaba
  var Id := AId.Trim;
  if (Id <> '') and not EsNombreDeRecurso(Id) then
    Exit(MsgFmt(SR_RECURSO_NO_ES_NOMBRE_FMT, ['name', Id]));
  Xml := PatchLoadText(Dproj, EncX);
  var Incluido := IncludeFor(Dproj, AFile);
  var Clave := ClaveDeIncludeDe(Dproj, Incluido);
  if FindItem(Xml, Dproj, 'RcItem', Clave, T) then
    Exit(MsgFmt(SN_RECURSO_PRESENT_FMT, [TPath.GetFileName(AFile), TPath.GetFileName(Dproj),
      ValorDentro(Xml, 'ResourceId', T)]));
  var Usados: TArray<string> := [];
  for var R in TramosDeEtiqueta(Xml, 'RcItem', True) do
    Usados := Usados + [ValorDentro(Xml, 'ResourceId', R)];
  if Id <> '' then
  begin
    if IndexText(Id, Usados) >= 0 then
      Exit(MsgFmt(SR_RECURSO_ID_USADO_FMT, [Id, TPath.GetFileName(Dproj)]));
  end
  else
  begin
    // el del IDE: Resource_<n>, el primero libre (el primero, Resource_1: medido)
    var N := 1;
    while IndexText('Resource_' + IntToStr(N), Usados) >= 0 do
      Inc(N);
    Id := 'Resource_' + IntToStr(N);
  end;
  // el .dpr antes de escribir nada: sin cabecera no hay donde poner {$R *.dres}
  var EnDpr := False;
  var SoloBajoCondicion := False;
  for var X in DirectivasPascal(Text) do
    if EsDirectivaDeRecursos(X) then
      // la que esta dentro de un condicional no se enlaza en toda configuracion: el Release salia
      // sin el recurso con CFG-167 (F22 de la auditoria externa de la 1.35, medido)
      if PrimerCondicionalAbierto(Copy(Text, 1, X.Inicio - 1)) > 0 then
        SoloBajoCondicion := True
      else
        EnDpr := True;
  if not EnDpr and SoloBajoCondicion then
    Exit(MsgFmt(SR_DIRECTIVA_SOLO_BAJO_CONDICION_FMT, ['{$R *.dres}', TPath.GetFileName(Dpr), 'add-resource']));
  if not EnDpr then
  begin
    if not CabeceraDeFuente(CodigoPascal(Text), Cab) or not MatchText(Cab.Palabra, ['program', 'library']) then
      Exit(MsgFmt(SR_UNIT_RC_SIN_CABECERA_FMT, [TPath.GetFileName(Dpr)]));
    var Eol := SaltoDominante(Text);
    var At := SitioDeDirectivaDeRecursos(Text, Cab.Fin, Eol);
    if At = 0 then
      Exit(MsgFmt(SR_DIRECTIVA_SITIO_BAJO_CONDICION_FMT, ['{$R *.dres}', TPath.GetFileName(Dpr), 'add-resource']));
    Text := Copy(Text, 1, At - 1) + '{$R *.dres}' + Eol + Eol + Copy(Text, At, MaxInt);
  end;
  // el .dproj: el RcItem y el DeployFile del fichero en la configuracion y la plataforma ACTIVAS
  // (las del proyecto, como el IDE las tiene seleccionadas), por EL escritor de add-deployfile
  var Info := ReadDproj(Dproj);
  var Cfg := Info.ConfigPorDefecto;
  var Plat := Info.PlataformaPorDefecto;
  Xml := InsertItem(Xml, 'RcItem', RcItemXml(Incluido, Tipo, Id, SaltoDominante(Xml)));
  var YaSeDespliega := False;
  var ClaseQueYa := '';
  for var D in DesplieguesDelProyecto(Xml) do
    if SameText(D.Plataforma, Plat) and SameText(D.Config, Cfg) and
       (ClaveDeIncludeDe(Dproj, D.LocalName) = Clave) then
    begin
      YaSeDespliega := True;
      ClaseQueYa := D.Clase;
    end;
  if not YaSeDespliega then
  begin
    var Nuevo: string;
    if not ConDespliegueDelProyecto(Xml, Incluido, Cfg, CLASE_DEL_RECURSO, Plat, '.\', '', Nuevo) then
      Exit(MsgFmt(SR_CFG_DEPLOY_SIN_BORLANDPROJECT_FMT, [TPath.GetFileName(Dproj)]));
    Xml := Nuevo;
  end;
  // por EL escritor de quien inserta bloques en un .dproj: lo nuevo con el salto del fichero (el bloque
  // del despliegue sale en CRLF; revisor del paisaje B de la ronda 7, MEDIDO: un .dproj en LF quedaba con
  // ocho lineas CRLF)
  PatchSaveConSuSalto(Dproj, Xml, EncX);
  if not EnDpr then
    PatchSaveText(Dpr, Text, Enc);
  // ...diciendo lo que se hizo con su despliegue: uno de otra clase que ya lo llevaba se queda, y
  // CFG-167 decia que anadia el suyo (F23 de la auditoria externa de la 1.35, medido)
  Result := MsgFmt(SN_RECURSO_ADDED_FMT, [TPath.GetFileName(AFile), Id, Tipo, TPath.GetFileName(Dproj),
    TPath.GetFileName(Dpr), Cfg, Plat, TPath.GetFileNameWithoutExtension(Dproj) + '.dres',
    (if YaSeDespliega then MsgFmt(SF_RECURSO_DESPLIEGUE_YA_FMT, [ClaseQueYa])
     else MsgText(SF_RECURSO_DESPLIEGUE_NUEVO))]);
  // por la red, cgrc (el compilador de recursos del IDE) no abre una ruta que sube: el build falla con
  // BadPathName, y CFG-167 acababa de decir que lo compila (R3 de la 1.38; medido a mano con cgrc en
  // 13.1 y 13.2: en un disco local si, y por la red si con una subcarpeta o la ruta absoluta)
  if Incluido.StartsWith('..') and EsRutaDeRed(Dproj) then
    AnadeLinea(Result, MsgFmt(SN_RECURSO_FUERA_POR_LA_RED_FMT, [Incluido]));
end;

function RemoveProjectResourceNucleo(const AProject, AFile: string): string;
var
  Dpr, Dproj, Enc, EncX, Text, Xml: string;
  T: TTramoXml;
  Desde, Hasta: Integer;
begin
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result <> '' then
    Exit;
  Xml := PatchLoadText(Dproj, EncX);
  var Clave := ClaveDeIncludeDe(Dproj, AFile);
  if not FindItem(Xml, Dproj, 'RcItem', Clave, T) then
    Exit(MsgFmt(SN_RECURSO_ABSENT_FMT, [TPath.GetFileName(AFile), TPath.GetFileName(Dproj)]));
  var Id := ValorDentro(Xml, 'ResourceId', T);
  ConSuLinea(Xml, T.Abre, T.Cierra, Desde, Hasta);
  Delete(Xml, Desde, Hasta - Desde);
  // ...y su DeployFile de recurso, en toda configuracion y plataforma (el IDE quito el suyo,
  // medido), de detras adelante: cada uno mueve a los que lo siguen
  var Suyos: TArray<TTramoXml> := [];
  for var D in DesplieguesDelProyecto(Xml) do
    if SameText(D.Clase, CLASE_DEL_RECURSO) and (ClaveDeIncludeDe(Dproj, D.LocalName) = Clave) then
      Suyos := Suyos + [D.Entrada];
  // ...contando los que se van: CFG-169 decia "its deploy entry" sin haber quitado ninguno (F23)
  var Quitados := 0;
  for var K := High(Suyos) downto 0 do
    if (K = High(Suyos)) or (Suyos[K].Abre <> Suyos[K + 1].Abre) then
    begin
      ConSuLinea(Xml, Suyos[K].Abre, Suyos[K].Cierra, Desde, Hasta);
      Delete(Xml, Desde, Hasta - Desde);
      Inc(Quitados);
    end;
  PatchSaveText(Dproj, Xml, EncX);
  // sin ningun recurso, la directiva se va y su linea queda VACIA, como la deja el IDE
  if Length(TramosDeEtiqueta(Xml, 'RcItem', True)) = 0 then
  begin
    Text := PatchLoadText(Dpr, Enc);
    // TODAS, de detras adelante: una en cada rama de un condicional dejaba la segunda, y el Release
    // seguia enlazando el .dres viejo con el recurso "quitado" dentro (F22 de la auditoria externa
    // de la 1.35, medido)
    var Directivas := DirectivasPascal(Text);
    var QuitadaAlguna := False;
    for var K := High(Directivas) downto 0 do
      if EsDirectivaDeRecursos(Directivas[K]) then
      begin
        Delete(Text, Directivas[K].Inicio, Directivas[K].Largo);
        QuitadaAlguna := True;
      end;
    if QuitadaAlguna then
      PatchSaveText(Dpr, Text, Enc);
  end;
  Result := MsgFmt(SN_RECURSO_REMOVED_FMT, [TPath.GetFileName(AFile), Id, TPath.GetFileName(Dproj),
    (if Quitados > 0 then MsgFmt(SF_RECURSO_DESPLIEGUES_QUITADOS_FMT, [Quitados])
     else MsgText(SF_RECURSO_SIN_DESPLIEGUE_PROPIO))]);
end;

function AddProjectResource(const AProject, AFile, AId, ATipo: string): string;
begin
  EnterFileEdit;
  try
    Result := ProyectoTodoONada(AProject,
      function: string
      begin
        Result := AddProjectResourceNucleo(AProject, AFile, AId, ATipo);
      end);
  finally
    LeaveFileEdit;
  end;
end;

function RemoveProjectResource(const AProject, AFile: string): string;
begin
  EnterFileEdit;
  try
    Result := ProyectoTodoONada(AProject,
      function: string
      begin
        Result := RemoveProjectResourceNucleo(AProject, AFile);
      end);
  finally
    LeaveFileEdit;
  end;
end;

{ EL escritor del JavaReference de un .jar, como lo escribe el IDE (medido en cuatro ejemplos de
  Embarcadero, 31-dic-2026): Disabled vacio, que es que si se usa. }
function JavaReferenceXml(const AInclude, AEol: string): string;
begin
  Result := '        <JavaReference ' + XmlAtributo('Include', AInclude) + '>' + AEol +
    '            <Disabled/>' + AEol +
    '        </JavaReference>' + AEol;
end;

function ProjectJar(const AProject, AFile: string; AQuita: Boolean): string;
var
  Dpr, Dproj, Enc, EncX, Xml: string;
  T: TTramoXml;
  Desde, Hasta: Integer;
begin
  EnterFileEdit;
  try
    Result := ResolveProjectPair(AProject, Dpr, Dproj);
    if Result <> '' then
      Exit;
    Xml := PatchLoadText(Dproj, EncX);
    var Incluido := IncludeFor(Dproj, AFile);
    var Esta := FindItem(Xml, Dproj, 'JavaReference', ClaveDeIncludeDe(Dproj, Incluido), T);
    if AQuita then
    begin
      if not Esta then
      begin
        var Hay: TArray<string> := [];
        for var J in TramosDeEtiqueta(Xml, 'JavaReference', True) do
          Hay := Hay + [AtributoDeTramo(Xml, J, 'JavaReference', 'Include')];
        Exit(MsgFmt(SR_JAR_NO_ESTA_FMT, [TPath.GetFileName(AFile), TPath.GetFileName(Dproj),
          ONinguno(string.Join(', ', Hay))]));
      end;
      ConSuLinea(Xml, T.Abre, T.Cierra, Desde, Hasta);
      Delete(Xml, Desde, Hasta - Desde);
      PatchSaveText(Dproj, Xml, EncX);
      Exit(MsgFmt(SN_JAR_REMOVED_FMT, [TPath.GetFileName(AFile), TPath.GetFileName(Dproj)]));
    end;
    if not SameText(TPath.GetExtension(AFile), '.jar') then
      Exit(MsgFmt(SR_JAR_NO_ES_JAR_FMT, [TPath.GetFileName(AFile)]));
    if not TFile.Exists(AFile) then
      Exit(MsgFmt(SR_JAR_MISSING_FMT, [AFile]));
    // en el IDE, Libraries cuelga de una plataforma Android: sin ella, o en un paquete, msbuild no
    // hace classes.dex (CodeGear.Common.Targets, BuildClassesDex) y el .jar no iria a ningun sitio
    var EsDeAndroid := False;
    for var P in ReadDproj(Dproj).Activas do
      EsDeAndroid := EsDeAndroid or (SistemaDePlataforma(P) = spAndroid);
    if not EsDeAndroid or EsFuenteDePaquete(PatchLoadText(Dpr, Enc)) then
      Exit(MsgFmt(SR_JAR_SIN_ANDROID_FMT, [TPath.GetFileName(Dproj)]));
    var Suyo := JavaReferenceXml(Incluido, SaltoDominante(Xml));
    if Esta then
    begin
      // el que el IDE tiene desmarcado (Disabled a True) se marca; el que ya va, se queda como esta
      if not EsVerdadDeMsbuild(ValorDentro(Xml, 'Disabled', T)) then
        Exit(MsgFmt(SN_JAR_PRESENT_FMT, [TPath.GetFileName(AFile), TPath.GetFileName(Dproj)]));
      ConSuLinea(Xml, T.Abre, T.Cierra, Desde, Hasta);
      Xml := Copy(Xml, 1, Desde - 1) + Suyo + Copy(Xml, Hasta, MaxInt);
    end
    else
      Xml := InsertItem(Xml, 'JavaReference', Suyo);
    PatchSaveText(Dproj, Xml, EncX);
    Result := MsgFmt(SN_JAR_ADDED_FMT, [TPath.GetFileName(AFile), TPath.GetFileName(Dproj)]);
  finally
    LeaveFileEdit;
  end;
end;

function AddProjectUnit(const AProject, APasPath: string;
  ARaizDelCreador: TRaizDeDiseno; AAutoCreate: Boolean): string;
begin
  if EsRc(APasPath) then
  begin
    EnterFileEdit;
    try
      Exit(ProyectoTodoONada(AProject,
        function: string
        begin
          Result := AddProjectRcNucleo(AProject, APasPath);
        end));
    finally
      LeaveFileEdit;
    end;
  end;
  // Registrar una unidad es leer el .dpr, modificarlo y escribirlo: dos
  // agentes creando unidades en el MISMO proyecto a la vez perdian entradas
  // dando exito (medido 2026-09-20, bateria de concurrencia). Con el cerrojo
  // de escritura por delante, el .dpr deja de ser una carrera. Lo que es su
  // raiz por su cadena (el motor, si sale de la unidad), ANTES: dentro paraba
  // todas las escrituras del servidor (V177 de la 1.23.1, medido)
  var Previa := PrejuzgaRaiz(AProject, APasPath, APasPath, ARaizDelCreador);
  EnterFileEdit;
  try
    Result := ProyectoTodoONada(AProject,
      function: string
      begin
        Result := AddProjectUnitNucleo(AProject, APasPath, ARaizDelCreador, @Previa, AAutoCreate);
      end);
  finally
    LeaveFileEdit;
  end;
end;

function AddProjectUnits(const AProject: string; const APaths: TArray<string>;
  AAutoCreate: Boolean): string;
var
  Previas: TArray<TPreviaDeRaiz>;
begin
  // lo que es cada raiz por su cadena, ANTES del cerrojo (V177 de la 1.23.1), como en una
  SetLength(Previas, Length(APaths));
  for var I := 0 to High(APaths) do
    if not EsRc(APaths[I]) then
      Previas[I] := PrejuzgaRaiz(AProject, APaths[I], APaths[I], rdDesconocida);
  EnterFileEdit;
  try
    Result := ProyectoTodoONada(AProject,
      function: string
      var
        Una: string;
      begin
        Result := '';
        for var I := 0 to High(APaths) do
        begin
          if EsRc(APaths[I]) then
            Una := AddProjectRcNucleo(AProject, APaths[I])
          else
            Una := AddProjectUnitNucleo(AProject, APaths[I], rdDesconocida, @Previas[I], AAutoCreate);
          // una que falla: ninguna (ProyectoTodoONada deja los dos como estaban), y se dice
          if EsFallo(Una) then
            Exit(Una + ' ' + MsgFmt(SN_UNIT_PATHS_NADA_FMT, [Length(APaths)]));
          AnadeLinea(Result, Una); // EL que une las lineas de una respuesta (Lsp.Texts)
        end;
      end);
  finally
    LeaveFileEdit;
  end;
end;

function TResolutorDeUnidades.Resuelve(const ANombre: string): string;

  // por la clave con que se escribieron (Lsp.Discovery.EnLaBiblioteca): .ToLower
  // lleva el casing del idioma y con el turco no casaba (V98 de la 1.23.1)
  function Existe(const N: string): Boolean;
  begin
    Result := (IndexStr(ClaveDeIdentificador(N), Propias) >= 0) or EnLaBiblioteca(Biblioteca, N);
  end;

begin
  Result := ANombre;
  if Existe(ANombre) then
    Exit;
  for var S in Ambitos do
    if Existe(S + '.' + ANombre) then
      Exit(S + '.' + ANombre);
end;

function TResolutorDeUnidades.MismaUnidad(const A, B: string): Boolean;
begin
  Result := MismoIdentificador(A, B) or MismoIdentificador(Resuelve(A), Resuelve(B));
end;

function TResolutorDeUnidades.EnUses(const AUses: TArray<string>; const AUnidad: string): Boolean;
begin
  for var E in AUses do
    if MismaUnidad(E, AUnidad) then
      Exit(True);
  Result := False;
end;

function ResolutorDeUnidades(const AFuente: string; const ADeUnFichero: string): TResolutorDeUnidades;
var
  Dproj, Xml: string;
begin
  Result := Default(TResolutorDeUnidades);
  Result.Ambitos := DEFAULT_NAMESPACES.Split([';'], TStringSplitOptions.ExcludeEmpty);
  Result.Biblioteca := UnidadesDeLaBiblioteca;
  // la de un fichero es ESE fichero: Graphics.pas es Graphics, nunca
  // Vcl.Graphics (V107: remove-unit de un Graphics.pas que no listaba nadie
  // quitaba Vcl.Graphics del .dpr y decia "REMOVED unit Graphics")
  if ADeUnFichero <> '' then
    Result.Propias := [ClaveDeIdentificador(ADeUnFichero)];
  try
    if EsProyectoOSuFuente(AFuente) then
      Dproj := DprojDe(AFuente)
    else
      Dproj := TLspSession.Instance.FindDproj(AFuente);
    if (Dproj = '') or not TFile.Exists(Dproj) then
      Exit;
    // lo que compila el IDE mientras nadie pide otra cosa (sus selectores)
    Xml := LeeTexto(Dproj, [ltJaula]);
    var Info := InfoDeDproj(Xml);
    Result.Ambitos := AmbitosDelProyecto(Xml, Info.PlataformaPorDefecto, Info.ConfigPorDefecto).Split([';'],
      TStringSplitOptions.ExcludeEmpty);
    Result.Proyecto := Dproj;
    // las que lista su fuente principal, por EL lector de sus entradas
    var Unidades, Escritas, Rutas: TArray<string>;
    if LecturasDelIn(FuentePrincipalDe(Dproj), Unidades, Escritas, Rutas) = '' then
      for var N in Unidades do
        Result.Propias := Result.Propias + [ClaveDeIdentificador(N)];
    // y las que dcc encuentra por su NOMBRE sin que nadie las liste: las de la
    // carpeta del proyecto y las de su search path (medido con dcc, V107: un
    // Graphics.pas sin listar al lado del .dpr, o en una carpeta del search
    // path, es Graphics y no Vcl.Graphics - "uses Vcl.Graphics, Graphics"
    // compila -; un .dcu en la carpeta del proyecto cuenta; en una subcarpeta
    // que no esta en el search path, o al lado de la unidad que lo usa, no lo
    // encuentra, ni un .dcu viejo en la carpeta de salida). Lo que el motor no
    // puede ensenar no se mira: el build lo niega (BUILD-050)
    var Dentro, Fuera: TArray<string>;
    CarpetasDelProyecto(Xml, Dproj, Info.PlataformaPorDefecto, Info.ConfigPorDefecto, DiscoverRadStudio, Dentro, Fuera);
    Result.Propias := Result.Propias + UnidadesEnCarpetas([TPath.GetDirectoryName(Dproj)] + Dentro);
  except
    // lo que no se lee no cuenta: se queda lo que ya se sabe
  end;
end;

{ The entry and the .dproj include for a unit, by unit name or by file stem
  (the .pas may already be gone when delete calls us): the SAME unit, as dcc
  resolves it (TResolutorDeUnidades, V79 de la 1.23.1). }
function LocateEntry(const U: TUsesClause; const AUnitName: string; const AResolutor: TResolutorDeUnidades;
  out AEntry: string): Boolean;
var
  E: string;
begin
  for E in U.Entries do
    if AResolutor.MismaUnidad(EntryUnitName(E), AUnitName) then
    begin
      AEntry := E;
      Exit(True);
    end;
  Result := False;
end;

// EL juicio de una entrada de una clausula ya leida, la AIndice de U: esta SOLO dentro de un
// condicional si no esta fuera de todos ni en cada rama de uno (EstaEnCadaRama), o si la clausula
// entera esta dentro de uno (EnCondicional, Z2#2 de la 1.35). Quien
// busca la entrada (su identidad: el resolutor de dcc, un nombre exacto) es de cada escritor
function EntradaSoloEnCondicional(const U: TUsesClause; AIndice: Integer): Boolean;
begin
  var Nombre := EntryUnitName(U.Entries[AIndice]);
  Result := U.EnCondicional or not EstaEnCadaRama(U,
    function(AOtra: string): Boolean
    begin
      Result := MismoIdentificador(AOtra, Nombre);
    end);
end;

// la de UnidadSoloEnCondicional sobre una clausula ya leida, la unidad por EL resolutor de dcc
function SoloEnUnCondicional(const U: TUsesClause; const AUnitName: string;
  const AResolutor: TResolutorDeUnidades): Boolean;
begin
  var EsElla: TEsEsaUnidad :=
    function(AOtra: string): Boolean
    begin
      Result := AResolutor.MismaUnidad(AOtra, AUnitName);
    end;
  Result := False;
  for var E in UnaAUna(U.Entries) do
    if EsElla(EntryUnitName(E)) then
      Exit(U.EnCondicional or not EstaEnCadaRama(U, EsElla));
end;

// LA negativa USES-027 de ANombres, que la clausula U de AFichero lleva SOLO dentro de un
// condicional: ni "ya esta" (en las otras configuraciones no) ni se pone fuera sin duplicarla.
// ASec: su seccion, la de una unidad ('' en un programa o un paquete); la clausula se nombra por
// su palabra, como USES-001 y USES-028. '' si no hay ninguna. La de TODOS los que anaden: solo la
// preguntaba adduses de una unidad, y add-unit, requires y adduses de un .dpr decian "ya esta"
// (4L de la ronda 4 de la 1.35)
function NegativaEnCondicional(const U: TUsesClause; const ANombres: TArray<string>;
  const ASec, AFichero: string): string;
begin
  Result := '';
  if Length(ANombres) > 0 then
    Result := MsgFmt(SR_USES_EN_CONDICIONAL_FMT, [string.Join(', ', ANombres), NombreDeClausula(U, ASec),
      AFichero]);
end;

function UnidadSoloEnCondicional(const AText, ASec, AUnitName: string;
  const AResolutor: TResolutorDeUnidades): Boolean;
begin
  var PosSec := FinDeSeccion(CodigoPascal(AText), ASec);
  if PosSec = 0 then
    Exit(False);
  var U := FindUses(AText, PosSec);
  Result := U.Found and not U.EnRamas and SoloEnUnCondicional(U, AUnitName, AResolutor);
end;

function FaltaEnElUsesDeLaInterfaz(const AText: string; const AUsesInterfaz: TArray<string>;
  const AUnitName: string; const AResolutor: TResolutorDeUnidades): Boolean;
begin
  Result := not AResolutor.EnUses(AUsesInterfaz, AUnitName) or
    UnidadSoloEnCondicional(AText, 'interface', AUnitName, AResolutor);
end;

function RemoveProjectUnitNucleo(const AProject, APasPath: string;
  AFileGoesToo: Boolean): string;
var
  Dpr, Dproj, Enc, Text, UnitName, Entry, Include, FormName, ClassName: string;
  U: TUsesClause;
  Entries: TArray<string>;
  E: string;
  S, L, N: Integer;
  Info: TUnitInfo;
  InDpr, InDproj: Boolean;
begin
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result <> '' then
    Exit;
  if SinMayusculas(TPath.GetExtension(APasPath)) <> '.pas' then
    Exit(MsgFmt(SR_UNIT_NOT_PAS_FMT, [TPath.GetFileName(APasPath)]));
  UnitName := TPath.GetFileNameWithoutExtension(APasPath);
  // la ENTRADA como la lista el proyecto: una relativa es desde su .dpr (EL
  // lector de lo que escribe IncludeFor). Se juzgaba desde la carpeta de
  // trabajo del servidor, y una que estaba dentro se daba por de fuera de lo
  // legible (Opus en Hermes, 1.22.2)
  var Pas := RutaDeInclude(Dpr, APasPath);
  ClassName := '';
  FormName := '';
  // una ruta de FUERA de lo legible no se abre: la entrada se quita por su
  // nombre, como una que no existe (remove-unit de una <DCCReference> que
  // BUILD-050 pide quitar, 21-oct-2026)
  var DadoFuera := ReadPathDenied(Pas) <> '';
  if (not DadoFuera) and (InspectUnit(Pas, Info) = '') then
  begin
    UnitName := Info.UnitName;
    ClassName := Info.ClassName;
    FormName := Info.FormName;
  end;

  Text := PatchLoadText(Dpr, Enc);
  U := FindUses(Text);
  if not U.Found then
    Exit(MsgFmt(SR_UNIT_NO_USES_FMT, [TPath.GetFileName(Dpr)]));
  var NoSe := ClausulaQueNoSeReescribe(U, TPath.GetFileName(Dpr));
  if NoSe <> '' then
    Exit(NoSe);
  InDpr := LocateEntry(U, UnitName, ResolutorDeUnidades(Dpr, UnitName), Entry);
  Include := IncludeFor(Dpr, Pas);
  if InDpr then
  begin
    if EntryInclude(Entry) <> '' then
      Include := EntryInclude(Entry);
    if FormName = '' then
      FormName := EntryFormName(Entry);
    // la entrada que se encontro, como esta escrita
    Entries := EntriesWithout(U.Entries, EntryUnitName(Entry));
    Text := ReplaceUses(Text, U, Entries);
    // the .pas gone: only the {Form} variable is known, match on it
    N := RemoveCreateForm(Text, ClassName, FormName);
    PatchSaveText(Dpr, Text, Enc);
  end
  else
    N := 0;

  InDproj := False;
  if TFile.Exists(Dproj) then
  begin
    Text := PatchLoadText(Dproj, Enc);
    if FindDccRef(Text, Dproj, Dpr, Include, S, L) then
    begin
      Text := Copy(Text, 1, S - 1) + Copy(Text, S + L, MaxInt);
      PatchSaveConSuSalto(Dproj, Text, Enc);
      InDproj := True;
    end;
  end;

  if not (InDpr or InDproj) then
    Exit(MsgFmt(SN_UNIT_ABSENT_FMT, [UnitName, TPath.GetFileName(Dpr)]));
  // The "the file is still on disk, delete it if you no longer want it" tail
  // belongs to command=remove-unit. It was also landing inside delphi_delete's
  // own answer, three lines under "BORRADO ... moved to the trash", and made
  // the reader doubt what had happened (measured 2026-08-25).
  // (con una ruta que no existe, la unidad se encontro por su nombre: decia
  // "still on disk" de un fichero que no estaba; punto 8 de la 1.18.2)
  var Plantilla := MsgText(SN_UNIT_REMOVED_FMT);
  // la entrada como la lista el proyecto (Lib\UX.pas): decia solo el fichero
  // (rondas de Opus de la 1.22.2)
  var Dado := Include;
  // lo que se dice del fichero (de fuera, en disco o no) es de la ENTRADA
  // que se quito: Include es lo que la listaba (o la ruta dada, si no la
  // listaba nadie). Se juzgaba sobre lo DADO: una ruta rara con la entrada
  // legible decia CFG-125 "the path given ... lies outside" nombrando el
  // Include, que si se lee, y una entrada de fuera dada por su nombre se
  // miraba en disco, un oraculo de existencia fuera de las raices (K6 del
  // cierre de la 1.31, medido en produccion)
  var Listado := RutaDeInclude(Dpr, Include);
  if AFileGoesToo then
    Plantilla := MsgText(SN_UNIT_REMOVED_GONE_FMT)
  else if (Listado <> '') and (ReadPathDenied(Listado) <> '') then
    // de fuera no se dice ni si existe: nada se abre alli
    Plantilla := MsgText(SN_UNIT_REMOVED_FUERA_FMT)
  else if not TFile.Exists(Listado) then
    Plantilla := MsgText(SN_UNIT_REMOVED_SIN_FICHERO_FMT)
  else if (not DadoFuera) and not TFile.Exists(Pas) then
  begin
    // ...la listada sigue en disco y la dada no esta: se nombran las dos, la
    // dada entera al lado (CFG-112 negaba un fichero que estaba, M5 de los
    // revisores de cierre). De una dada que no se lee no se dice si existe
    Plantilla := MsgText(SN_UNIT_REMOVED_OTRA_RUTA_FMT);
    Dado := Pas;
  end;
  // (Format ignora el septimo argumento en las plantillas de seis)
  Result := Format(Plantilla, [UnitName, TPath.GetFileName(Dpr),
    IfThen(InDpr, U.Keyword, '-'), IfThen(N > 0, ' + CreateForm', ''),
    IfThen(InDproj, MsgText(SF_USES_DCCREFERENCE_DEL_DPROJ), ''), Dado, Listado]);
end;

function RemoveProjectUnit(const AProject, APasPath: string;
  AFileGoesToo: Boolean): string;
begin
  EnterFileEdit;
  try
    Result := ProyectoTodoONada(AProject,
      function: string
      begin
        // un .rc, por su nucleo (W20): su directiva y su RcCompile; el fichero se queda
        if EsRc(APasPath) then
          Result := RemoveProjectRcNucleo(AProject, APasPath)
        else
          Result := RemoveProjectUnitNucleo(AProject, APasPath, AFileGoesToo);
      end);
  finally
    LeaveFileEdit;
  end;
end;

function RenameProjectUnitNucleo(const AProject, AOldPasPath, ANewPasPath: string;
  APrevia: PPreviaDeRaiz): string;
var
  Dpr, Dproj, Enc, Text, OldName, OldInclude, Entry, NewInclude: string;
  U: TUsesClause;
  Entries: TArray<string>;
  E: string;
  Info: TUnitInfo;
  S, L, I: Integer;
  Found: Boolean;
begin
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result <> '' then
    Exit;
  Result := InspectUnit(ANewPasPath, Info);
  if Result <> '' then
    Exit;
  // su raiz: la registro el IDE con la ruta VIEJA; su cadena y el registro de
  // los otros proyectos, juzgados antes del cerrojo (APrevia, V177 de la 1.23.1,
  // K5 de la 1.31.1)
  JuzgaRaizEnElCerrojo(Info, AOldPasPath, Dproj, rdDesconocida, APrevia);
  OldName := TPath.GetFileNameWithoutExtension(AOldPasPath);
  NewInclude := IncludeFor(Dpr, Info.PasPath);

  Text := PatchLoadText(Dpr, Enc);
  U := FindUses(Text);
  if not U.Found then
    Exit(MsgFmt(SR_UNIT_NO_USES_FMT, [TPath.GetFileName(Dpr)]));
  var NoSe := ClausulaQueNoSeReescribe(U, TPath.GetFileName(Dpr));
  if NoSe <> '' then
    Exit(NoSe);
  Found := LocateEntry(U, OldName, ResolutorDeUnidades(Dpr, OldName), Entry);
  if not Found then
    Exit(MsgFmt(SN_UNIT_ABSENT_FMT, [OldName, TPath.GetFileName(Dpr)]));
  OldInclude := EntryInclude(Entry);
  if OldInclude = '' then
    OldInclude := IncludeFor(Dpr, TPath.GetFullPath(AOldPasPath));
  Entries := U.Entries;
  for I := 0 to High(Entries) do
    // la entrada que encontro el resolutor, como esta escrita (como sus
    // hermanas): con OldName, una entrada que casa por un ambito no se
    // reescribia y se anadia un DCCReference (V104 de la 1.23.1)
    if MismoIdentificador(EntryUnitName(Entries[I]), EntryUnitName(Entry)) then
    begin
      Entries[I] := EntradaReescrita(Entries[I], BuildEntry(Info, NewInclude));
    end;
  Text := ReplaceUses(Text, U, Entries);
  PatchSaveText(Dpr, Text, Enc);

  if TFile.Exists(Dproj) then
  begin
    Text := PatchLoadText(Dproj, Enc);
    // la entrada vieja es la del fichero que se dijo: el .dpr puede nombrar ya el nuevo (arreglado a mano, que su
    // .dproj no se deja), y se anadia otra a cada llamada sin quitar esa (segundo lector de la 1.41)
    var ElQueHabia := IncludeFor(Dpr, TPath.GetFullPath(AOldPasPath));
    if (ClaveDeIncludeDe(Dpr, ElQueHabia) <> ClaveDeIncludeDe(Dpr, NewInclude)) and
       FindDccRef(Text, Dproj, Dpr, NewInclude, S, L) and FindDccRef(Text, Dproj, Dpr, ElQueHabia, S, L) then
      Text := Copy(Text, 1, S - 1) + Copy(Text, S + L, MaxInt)
    else if FindDccRef(Text, Dproj, Dpr, OldInclude, S, L) or FindDccRef(Text, Dproj, Dpr, ElQueHabia, S, L) then
      Text := Copy(Text, 1, S - 1) + DccRefXml(Info, NewInclude) + Copy(Text, S + L, MaxInt)
    // (la nueva ya esta: otra seria la misma dos veces)
    else if not FindDccRef(Text, Dproj, Dpr, NewInclude, S, L) then
    begin
      E := InsertDccRef(Text, DccRefXml(Info, NewInclude));
      Text := E;
    end;
    PatchSaveConSuSalto(Dproj, Text, Enc);
  end;
  // (un RENAME reescribia ademas los uses y los UnitVieja.X de las otras
  // units: ninguna tool renombra una unit desde V19, y fix-references
  // re-apunta por el MISMO nombre)
  Result := MsgFmt(SN_UNIT_RENAMED_FMT, [OldName, OldInclude, Info.UnitName, NewInclude,
    TPath.GetFileName(Dpr), U.Keyword]);
  if NotaDeRaiz(Info) <> '' then
    Result := Result + #10 + NotaDeRaiz(Info);
end;

function RenameProjectUnit(const AProject, AOldPasPath, ANewPasPath: string): string;
begin
  // su cadena, ANTES del cerrojo, como add-unit (V177 de la 1.23.1)
  var Previa := PrejuzgaRaiz(AProject, ANewPasPath, AOldPasPath);
  EnterFileEdit;
  try
    // TODO O NADA, como registrar y quitar (ProyectoTodoONada): con el .dproj
    // en +R el .dpr quedaba re-apuntado y el DCCReference no, y la respuesta
    // decia "nothing was written" (medido en vivo, 28-sep-2026)
    Result := ProyectoTodoONada(AProject,
      function: string
      begin
        Result := RenameProjectUnitNucleo(AProject, AOldPasPath, ANewPasPath, @Previa);
      end);
  finally
    LeaveFileEdit;
  end;
end;

{ El nucleo de add-requires, con el cerrojo y TODO O NADA por delante: el requires
  del .dpk y, en su .dproj, la DCCReference al .dcp de cada paquete pedido que no
  la tenga, donde la escribe el IDE (B7 de la 1.29: entraba solo en el .dpk, y el
  .dproj se quedaba sin lo que el IDE pone en el, medido en los 17 paquetes de los
  Samples). Uno ya en el requires y sin la suya en el .dproj, tambien se le pone. }
function RequiresNucleo(const ADpr, ADproj: string; const APedidos: TArray<string>): string;
var
  Enc, Text, NL, N, E, Note: string;
  Nuevos, Entradas, Existentes, EnDproj: TArray<string>;
  Ya: Boolean;
  U: TUsesClause;
  S, L: Integer;
begin
  Text := PatchLoadText(ADpr, Enc);
  // un paquete por su cabecera, como lo compila dcc, no por ser un .dpk
  // (EsFuenteDePaquete, A30 de la 1.23)
  if not EsFuenteDePaquete(Text) then
    Exit(MsgFmt(SR_REQUIRES_NOT_PACKAGE_FMT, [TPath.GetFileName(ADpr)]));
  NL := SaltoDominante(Text);
  // EL lector y EL escritor de las clausulas (FindUses / ReplaceUses, los
  // de contains): se reescribia entera, un nombre por linea, y se perdian
  // sus comentarios y sus {$IFDEF} - en 'rtl, dbrtl{$IFDEF MSWINDOWS},
  // vcl{$ENDIF}' vcl pasaba a ser de todas las plataformas (medido el
  // 18-oct-2026). Partida en ramas no se toca, como contains
  U := FindUses(Text, 0, 'requires');
  var NoSe := ClausulaQueNoSeReescribe(U, TPath.GetFileName(ADpr));
  if NoSe <> '' then
    Exit(NoSe);
  Entradas := U.Entries;
  Nuevos := [];
  // la que el requires lleva SOLO dentro de un condicional no esta en todas las configuraciones:
  // USES-027, como adduses (NegativaEnCondicional; 4L de la ronda 4 de la 1.35)
  var Condicionales: TArray<string> := [];
  for N in APedidos do
    for var I := 0 to High(U.Entries) do
      if MismoIdentificador(EntryUnitName(U.Entries[I]), N) and EntradaSoloEnCondicional(U, I) then
        Condicionales := Condicionales + [N];
  Result := NegativaEnCondicional(U, Condicionales, '', TPath.GetFileName(ADpr));
  if Result <> '' then
    Exit;
  for N in APedidos do
  begin
    Ya := False;
    for E in Entradas do
      if MismoIdentificador(EntryUnitName(E), N) then
        Ya := True;
    if not Ya then
    begin
      Entradas := Entradas + [N];
      Nuevos := Nuevos + [N];
    end;
  end;
  Existentes := [];
  for E in Entradas do
    Existentes := Existentes + [EntryUnitName(E)];
  // (lo nuevo no va a una clausula entera dentro de un condicional: L12)
  Result := ClausulaQueNoAdmiteNuevas(U, '', TPath.GetFileName(ADpr), Nuevos);
  if Result <> '' then
    Exit;
  if Length(Nuevos) > 0 then
  begin
    if U.Found then
      Text := ReplaceUses(Text, U, Entradas)
    else
    begin
      // por EL escritor de una clausula nueva (D9 del revisor de la 1.28)
      // delante de contains (EL lector de la clausula: FindUses) o del end.
      // final (EL suyo: Lsp.Pascal). contains se buscaba al principio de una
      // linea, y en un .dpk de una linea el requires caia DETRAS de el
      // (revisor 8, 10-oct-2026)
      var Donde := 0;
      var Contains := FindUses(Text);
      if Contains.Found then
        Donde := Contains.StartPos;
      var Ends := EndsConPunto(CodigoPascal(Text));
      if (Length(Ends) > 0) and ((Donde = 0) or (Ends[0].Ini < Donde)) then
        Donde := Ends[0].Ini;
      if Donde = 0 then
        Exit(MsgFmt(SR_UNIT_NO_USES_FMT, [TPath.GetFileName(ADpr)]));
      EstrenaClausulaDelante(Text, Donde, 'requires', string.Join(',' + NL + '  ', Existentes));
    end;
    PatchSaveText(ADpr, Text, Enc);
  end;
  // .dproj: la referencia de cada pedido que no la tenga, por LOS de add-unit
  // (FindDccRef, DccRefXml) y con el sitio de un requires (InsertDccRef)
  Note := '';
  EnDproj := [];
  if TFile.Exists(ADproj) then
  begin
    Text := PatchLoadText(ADproj, Enc);
    var Antes := Text;
    for N in APedidos do
      if not FindDccRef(Text, ADproj, ADpr, DcpDePaquete(N), S, L) then
      begin
        var Con := InsertDccRef(Text, DccRefXml(Default(TUnitInfo), DcpDePaquete(N)), True);
        if Con = Text then
        begin
          Note := MsgText(SN_UNIT_NO_ITEMGROUP);
          Break;
        end;
        Text := Con;
        EnDproj := EnDproj + [DcpDePaquete(N)];
      end;
    // con el salto del .dproj (DccRefXml compone en CRLF), como add-unit
    if Text <> Antes then
      PatchSaveConSuSalto(ADproj, Text, Enc);
  end
  else
    Note := MsgFmt(SN_UNIT_NO_DPROJ_FMT, [TPath.GetFileName(ADpr)]);
  if Length(Nuevos) > 0 then
  begin
    Result := MsgFmt(SN_REQUIRES_ADDED_FMT, [TPath.GetFileName(ADpr),
      string.Join(', ', Nuevos), string.Join(', ', Existentes)]);
    // y lo que recibio el .dproj, como lo dice add-unit
    if Length(EnDproj) > 0 then
      Result := Result + #10 + MsgFmt(SN_REQUIRES_DPROJ_TAMBIEN_FMT, [string.Join(', ', EnDproj)]);
  end
  else if Length(EnDproj) > 0 then
    Result := MsgFmt(SN_REQUIRES_EN_DPROJ_FMT, [TPath.GetFileName(ADpr), string.Join(', ', EnDproj)])
  else
    Exit(MsgFmt(SN_REQUIRES_PRESENT_FMT, [TPath.GetFileName(ADpr)]));
  if Note <> '' then
    Result := Result + #10 + Note;
end;

function AddPackageRequires(const AProject, ANames: string): string;
var
  Dpr, Dproj: string;
  Pedidos: TArray<string>;
begin
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result <> '' then
    Exit;
  Pedidos := [];
  for var N in NombresDeUnidades(ANames) do
  begin
    if not EsIdentificador(N, True) then
      Exit(MsgFmt(SR_REQUIRES_BAD_NAME_FMT, [N]));
    Pedidos := Pedidos + [N];
  end;
  if Length(Pedidos) = 0 then
    Exit(MsgText(SR_REQUIRES_NEED_NAMES));
  EnterFileEdit;
  try
    // TODO O NADA, como add-unit (ProyectoTodoONada): desde que escribe tambien
    // el .dproj, uno que no se deja escribir no deja el .dpk a medias
    Result := ProyectoTodoONada(AProject,
      function: string
      begin
        Result := RequiresNucleo(Dpr, Dproj, Pedidos);
      end);
  finally
    LeaveFileEdit;
  end;
end;

function ClausulaRequires(const ATexto: string; out ANombres: TArray<string>;
  out AIni, ALargo: Integer): Boolean;
var
  U: TUsesClause;
begin
  ANombres := [];
  AIni := 0;
  ALargo := 0;
  if not EsFuenteDePaquete(ATexto) then
    Exit(False);
  // EL lector de las clausulas (FindUses, el de contains): lo PRIMERO detras
  // de la cabecera, con sus comentarios y sus ramas; los nombres, de todas.
  // Era una regex sobre el codigo con las directivas en blanco
  U := FindUses(ATexto, 0, 'requires');
  Result := U.Found;
  if not Result then
    Exit;
  AIni := U.StartPos;
  ALargo := U.EndPos - U.StartPos + 1;
  for var E in TodasLasEntradas(U) do
    if EntryUnitName(E) <> '' then
      ANombres := ANombres + [EntryUnitName(E)];
end;

function ProjectUnits(const AProject: string; ANeedDproj: Boolean): TArray<TProjectUnit>;
var
  Dpr, Dproj, Enc, Text, E: string;
  U: TUsesClause;
  P: TProjectUnit;
  Includes: TDictionary<string, Boolean>;
begin
  Result := [];
  if ResolveProjectPair(AProject, Dpr, Dproj) <> '' then
    Exit;
  Includes := TDictionary<string, Boolean>.Create;
  try
    try
      Text := PatchLoadText(Dpr, Enc);
      U := FindUses(Text);
      if not U.Found then
        Exit;
      if ANeedDproj and TFile.Exists(Dproj) then
        // one sweep of the .dproj, then O(1) per entry
        for var Incl in AllTagAttr(PatchLoadText(Dproj, Enc), 'DCCReference', 'Include') do
          Includes.AddOrSetValue(ClaveDeIncludeDe(Dproj, Incl), True);
      // las de TODAS las ramas de un uses partido: la vista, fix-references
      // y la mudanza veian solo la primera
      for E in TodasLasEntradas(U) do
      begin
        P.Include := EntryInclude(E);
        if P.Include = '' then
          Continue; // library units (no `in`) are not project files
        P.UnitName := EntryUnitName(E);
        P.FormName := EntryFormName(E);
        P.InDproj := (not ANeedDproj) or Includes.ContainsKey(ClaveDeIncludeDe(Dpr, P.Include));
        Result := Result + [P];
      end;
    except
      // un proyecto que otro proceso tiene abierto NO es "no lista nada":
      // borrar una unit contestaba "ningun .dpr la listaba" y el build
      // siguiente fallaba con F1026 (quinta revision). Ese error sube; lo
      // demas (un proyecto que no se entiende) sigue siendo "nada"
      // ...por la CLASE que llega de verdad: TFile.ReadAllBytes lanza
      // EInOutError, y el arreglo esperaba EFOpenError y no corria nunca (un
      // .dpr bloqueado: "ningun .dpr la listaba"; novena revision)
      on E: EInOutError do
        raise;
      on E: EFileStreamError do
        raise;
      on E: Exception do
        Result := [];
    end;
  finally
    Includes.Free;
  end;
end;

function ProjectUnits(const AProject: string): TArray<TProjectUnit>;
begin
  Result := ProjectUnits(AProject, True);
end;

procedure AddUnitsView(const ADproj: string; AReturn: TJSONObject);
var
  Arr: TJSONArray;
  O: TJSONObject;
  P: TProjectUnit;
begin
  Arr := TJSONArray.Create;
  for P in ProjectUnits(ADproj) do
  begin
    O := TJSONObject.Create;
    O.AddPair('unit', P.UnitName);
    O.AddPair('file', P.Include);
    if P.FormName <> '' then
      O.AddPair('form', P.FormName);
    if not P.InDproj then
      O.AddPair('dproj', TJSONBool.Create(False));
    Arr.AddElement(O);
  end;
  AReturn.AddPair('units', Arr);
end;

{ El eco de adduses y removeuses: la clausula de ASec de APasPath tal y como
  quedo, releida del disco; ASinElla si no hay seccion o clausula. ASec = ''
  es el uses de un programa, que tiene uno solo. Estaba dos veces, una en
  cada una, y otra en el adduses del .dpr }
function ClausulaReleida(const APasPath, ASec, ASinElla: string): string;
var
  Text, Enc: string;
  PosSec: Integer;
  U: TUsesClause;
begin
  Result := ASinElla;
  Text := PatchLoadText(APasPath, Enc);
  PosSec := 0;
  if ASec <> '' then
  begin
    PosSec := FinDeSeccion(CodigoPascal(Text), ASec);
    if PosSec = 0 then
      Exit;
  end;
  U := FindUses(Text, PosSec);
  if U.Found then
  begin
    // con el comentario que la ultima entrada lleva detras del ;, en su
    // misma linea (11.3): sigue en el disco y es parte de lo que quedo. La
    // copia acababa en el ; y el eco lo daba por perdido (B16 de la 1.28,
    // medido el 5-nov-2026)
    var Fin := U.EndPos;
    var PC, LC: Integer;
    if ComentarioTrasElCierre(Text, U.EndPos, True, PC, LC) then
      Fin := PC + LC - 1;
    Result := Copy(Text, U.StartPos, Fin - U.StartPos + 1);
  end;
end;

{ El nucleo de adduses sobre un TEXTO (ver AddUsesToUnit): estaba dentro de
  ella, y el insert de delphi_designer escribe la unidad JUNTO con su form,
  todo o nada (1.17.0). }
function UsesConUnidades(var AText: string; const ANames: TArray<string>;
  const ASec, AFichero: string; const AResolutor: TResolutorDeUnidades;
  out AFaltan, AYaEstan, AEnOtra: TArray<string>;
  out ACreada: Boolean): string;
var
  Blank, OtraSec, Nombre, E: string;
  U, UOtra: TUsesClause;
  Entries: TArray<string>;
  PosSec, FinLinea: Integer;
begin
  Result := '';
  AFaltan := [];
  AYaEstan := [];
  AEnOtra := [];
  ACreada := False;
  Blank := CodigoPascal(AText);
  PosSec := FinDeSeccion(Blank, ASec);
  if PosSec = 0 then
    Exit(MsgFmt(SR_ADDUSES_NO_SECTION_FMT, [ASec, AFichero]));
  U := FindUses(AText, PosSec);
  if U.Found then
  begin
    var NoSe := ClausulaQueNoSeReescribe(U, AFichero);
    if NoSe <> '' then
      Exit(NoSe);
  end;
  Entries := U.Entries;
  // La OTRA seccion tambien cuenta: una unit no puede ir en interface e
  // implementation a la vez (E2004 Identifier redeclared; Hermes lo midio
  // el 2026-09-23 con UPkgA en las dos).
  UOtra := UsesDeLaOtraSeccion(AText, Blank, ASec, OtraSec);
  // la que esta SOLO dentro de un condicional no esta en todas las configuraciones, y
  // ponerla fuera la duplicaria en las otras: se dice y no se escribe (P2 de la 1.33)
  var Condicionales: TArray<string> := [];
  if U.Found then
    for Nombre in ANames do
      if SoloEnUnCondicional(U, Nombre, AResolutor) then
        Condicionales := Condicionales + [Nombre];
  Result := NegativaEnCondicional(U, Condicionales, ASec, AFichero);
  if Result <> '' then
    Exit;
  // ...y la que la INTERFAZ lleva solo dentro de un condicional, pedida para la
  // implementacion: la interfaz sirve a la implementacion, y "ya esta en la otra"
  // (USES-009) callaba que en las demas configuraciones no esta (medido el 11-dic-2026
  // recorriendo el dirigido de la 1.33: adduses sin section). Al reves no: la
  // implementacion nunca sirve a la interfaz, y USES-009 ya dice que se mueva
  if UOtra.Found and not UOtra.EnRamas and SameText(OtraSec, 'interface') then
  begin
    for Nombre in ANames do
      if SoloEnUnCondicional(UOtra, Nombre, AResolutor) then
        Condicionales := Condicionales + [Nombre];
    Result := NegativaEnCondicional(UOtra, Condicionales, OtraSec, AFichero);
    if Result <> '' then
      Exit;
  end;
  for Nombre in ANames do
    if (U.Found and LocateEntry(U, Nombre, AResolutor, E)) or AResolutor.EnUses(AFaltan, Nombre) then
      AYaEstan := AYaEstan + [Nombre]
    else if UOtra.Found and LocateEntry(UOtra, Nombre, AResolutor, E) then
      AEnOtra := AEnOtra + [Nombre]
    else
    begin
      AFaltan := AFaltan + [Nombre];
      Entries := Entries + [Nombre];
    end;
  if Length(AFaltan) = 0 then
    Exit;
  // una clausula ENTERA dentro de un condicional: lo que se le anade solo estaria con el, y
  // una seccion no lleva otra clausula fuera (Z2#2 de la 1.35, medido: se escribia dentro y
  // contestaba ADDED). Renombrar o quitar una entrada de ella si sigue (otros escritores)
  Result := ClausulaQueNoAdmiteNuevas(U, ASec, AFichero, AFaltan);
  if Result <> '' then
    Exit;
  ACreada := not U.Found;
  if U.Found then
    AText := ReplaceUses(AText, U, Entries)
  else
  begin
    // sin clausula: nace justo debajo de la palabra de seccion, con la
    // separacion que la palabra ya tenia (EstrenaClausula: la del IDE es una
    // linea en blanco); debajo de donde ACABA esa linea, que un comentario
    // abierto en ella se la llevaba dentro (revision de la 1.10.0, medido)
    FinLinea := FinDeLinea(AText, PosSec);
    // ...salvo si detras de la palabra, en su linea, sigue el CODIGO (una unit
    // de una linea: 'unit X; interface implementation end.', que FinDeSeccion
    // encuentra desde el 18-oct-2026): ahi va pegada a la palabra; debajo
    // caia detras del end. final
    if Trim(Copy(Blank, PosSec, FinLinea - PosSec)) <> '' then
      EstrenaClausula(AText, PosSec, string.Join(', ', AFaltan), True)
    else
      EstrenaClausula(AText, FinLinea, string.Join(', ', AFaltan));
  end;
end;

{ Las unidades de ANames que son del PROYECTO de ADpr: para cada nombre, en
  su mismo indice, la ruta relativa de la .pas de ese nombre al lado del .dpr
  o en cualquier carpeta de su arbol (EL recorredor: enlaces legibles; sin
  artefactos del IDE ni la papelera), o '' si no lo es. Solo se miraba la de
  al lado: una en Domain\ entraba como unidad de biblioteca, sin su ruta
  (punto 8 de la 1.18.2). El juez de adduses y de removeuses en un .dpr, uno
  para los dos (D8, 1.20.1). }
function UnidadesDelProyecto(const ADpr: string; const ANames: TArray<string>): TArray<string>;
begin
  var Dir := TPath.GetDirectoryName(ADpr);
  // UN paseo del arbol, no uno por nombre (M10 del revisor de cierre; que
  // siga los enlaces legibles es la regla del recorredor, la del copiador:
  // dcc los sigue igual)
  var Pas := WalkBajoLaRaiz(Dir, ['*.pas']);
  SetLength(Result, Length(ANames));
  for var I := 0 to High(ANames) do
  begin
    Result[I] := '';
    for var F in Pas do
      if SameFileName(TPath.GetFileNameWithoutExtension(F), ANames[I]) then
      begin
        Result[I] := ExtractRelativePath(IncludeTrailingPathDelimiter(Dir), F);
        Break;
      end;
  end;
end;

{ ...las de ANames como las toma dcc: cada nombre resuelto antes por EL juez
  de que unidad es un nombre en un uses (ResolutorDeUnidades: los ambitos y el
  search path del proyecto). EL juez de adduses y de removeuses en un .dpr:
  removeuses preguntaba asi (V107) y adduses con el nombre crudo, y un
  Graphics.pas de una subcarpeta que dcc no mira mandaba Graphics a add-unit
  cuando dcc toma Vcl.Graphics (J17 de la 1.28, medido). }
function UnidadesDelProyectoComoDcc(const ADpr: string; const ANames: TArray<string>;
  const AResolutor: TResolutorDeUnidades): TArray<string>;
var
  Resueltas: TArray<string>;
begin
  Resueltas := nil;
  for var N in ANames do
    Resueltas := Resueltas + [AResolutor.Resuelve(N)];
  Result := UnidadesDelProyecto(ADpr, Resueltas);
end;

{ adduses en un .dpr (11.6, David 10-oct-2026: un muro medido moviendo
  SondaOrdenFmx): unidades de BIBLIOTECA - sin ruta: las encuentra el
  compilador por su search path - al uses del programa, por el mismo
  escritor que add-unit (FindUses/ReplaceUses, y EstrenaUsesTrasCabecera si
  no lo tiene). Una unidad del PROYECTO - su .pas junto al .dpr - va por
  add-unit, que escribe su in '...' y su DCCReference: se niega y se dice.
  Idempotente. }
function AddUsesToProgram(const ADpr: string; const ANames: TArray<string>): string;
var
  Text, Enc: string;
  U: TUsesClause;
  Faltan, YaEstan: TArray<string>;
begin
  // una unidad del PROYECTO va por add-unit, con su ruta: la que dcc toma por
  // ese nombre, como en removeuses
  var Propias := UnidadesDelProyectoComoDcc(ADpr, ANames, ResolutorDeUnidades(ADpr));
  for var I := 0 to High(ANames) do
    if Propias[I] <> '' then
      Exit(MsgFmt(SR_ADDUSES_UNIDAD_DEL_PROYECTO_FMT, [ANames[I], Propias[I]]));
  EnterFileEdit;
  try
    if not TFile.Exists(ADpr) then
      Exit(NoEsFichero(ADpr, MsgFmt(SR_ADDUSES_NO_FILE_FMT, [ADpr])));
    Text := PatchLoadText(ADpr, Enc);
    U := FindUses(Text);
    var NoSe := ClausulaQueNoSeReescribe(U, TPath.GetFileName(ADpr));
    if NoSe <> '' then
      Exit(NoSe);
    Faltan := [];
    YaEstan := [];
    // "ya esta" por EL juez de dcc (V79): tenia su propio bucle, el nombre exacto
    var R := ResolutorDeUnidades(ADpr);
    // la que el uses lleva SOLO dentro de un condicional no "ya esta": USES-027, como adduses de
    // una unidad (NegativaEnCondicional; 4L de la ronda 4 de la 1.35)
    var Condicionales: TArray<string> := [];
    if U.Found then
      for var N in ANames do
        if SoloEnUnCondicional(U, N, R) then
          Condicionales := Condicionales + [N];
    Result := NegativaEnCondicional(U, Condicionales, '', TPath.GetFileName(ADpr));
    if Result <> '' then
      Exit;
    for var N in ANames do
    begin
      var E: string;
      if (U.Found and LocateEntry(U, N, R, E)) or R.EnUses(Faltan, N) then
        YaEstan := YaEstan + [N]
      else
        Faltan := Faltan + [N];
    end;
    if Length(Faltan) = 0 then
      Exit(MsgFmt(SN_ADDUSES_PRESENT_FMT, [string.Join(', ', ANames), 'program',
        TPath.GetFileName(ADpr)]));
    // (lo nuevo no va a una clausula entera dentro de un condicional: L12)
    Result := ClausulaQueNoAdmiteNuevas(U, '', TPath.GetFileName(ADpr), Faltan);
    if Result <> '' then
      Exit;
    var Creada := not U.Found;
    if U.Found then
      Text := ReplaceUses(Text, U, U.Entries + Faltan)
    else if not EstrenaUsesTrasCabecera(Text, string.Join(', ', Faltan)) then
      Exit(MsgFmt(SR_UNIT_NO_USES_FMT, [TPath.GetFileName(ADpr)]));
    PatchSaveText(ADpr, Text, Enc);
    // el eco, releido del disco: la clausula tal y como ha quedado
    var Clausula := ClausulaReleida(ADpr, '', '(?)');
    Result := MsgFmt(SN_ADDUSES_ADDED_FMT, ['program', TPath.GetFileName(ADpr),
      string.Join(', ', Faltan),
      IfThen(Length(YaEstan) > 0, MsgFmt(SN_ADDUSES_SOME_PRESENT_FMT, [string.Join(', ', YaEstan)]), ''),
      IfThen(Creada, MsgText(SN_ADDUSES_CREADA_PROGRAMA), ''),
      Clausula]);
  finally
    LeaveFileEdit;
  end;
end;

const
  // los ficheros cuyo uses editan adduses y removeuses (un .dpk lleva
  // contains/requires: add-unit y add-requires); cada puerta tenia su copia
  // de la lista (C15 de la 1.26)
  EXTS_CON_USES: array[0..1] of string = ('.pas', '.dpr');

{ El preambulo de adduses y removeuses, que eran dos copias (B20 de la 1.29): la
  extension, los nombres (recortados, al menos uno, cada uno un identificador) y
  la seccion (implementation si no se dice). Un .dpr tiene UN uses y la seccion
  no aplica: AEsPrograma, sin juzgarla. '' si vale, o la negativa; lo propio de
  cada puerta son sus dos negativas, ya compuestas por su helper (MsgFmt /
  MsgText: test_catalogo C9). }
function PreambuloDeUses(const APasPath: string; const ANames: TArray<string>;
  const ASection, ANoEsPas, ASinNombres: string; out ANombres: TArray<string>;
  out ASec: string; out AEsPrograma: Boolean): string;
var
  Nombre: string;
begin
  ANombres := [];
  ASec := '';
  AEsPrograma := False;
  if not TieneExtension(APasPath, EXTS_CON_USES) then
    Exit(ANoEsPas);
  ANombres := Recortados(ANames);
  if Length(ANombres) = 0 then
    Exit(ASinNombres);
  for Nombre in ANombres do
    if not EsIdentificador(Nombre, True) then
      Exit(MsgFmt(SR_ADDUSES_BAD_NAME_FMT, [Nombre]));
  Result := '';
  AEsPrograma := SameText(TPath.GetExtension(APasPath), '.dpr');
  // ...pero un .dpr que empieza por package es un PAQUETE (dcc lo compila en un .bpl): no tiene uses,
  // y su unidad entraba en el contains. Lo decide la cabecera (EsFuenteDePaquete, EL juez; medido en
  // la 1.34.0, P2 del revisor del paisaje de la 1.35): la negativa de un .dpk. Uno que no se lee
  // aqui sigue su camino: lo que no existe o no se deja leer lo dice quien lo abre
  if AEsPrograma and TFile.Exists(APasPath) then
  begin
    var EsPaquete := False;
    try
      var Enc: string;
      EsPaquete := EsFuenteDePaquete(PatchLoadText(APasPath, Enc));
    except
      on E: Exception do
        EsPaquete := False;
    end;
    if EsPaquete then
      Exit(ANoEsPas);
  end;
  if AEsPrograma then
    Exit;
  ASec := LowerCase(ASection.Trim);
  if ASec = '' then
    ASec := 'implementation';
  if not MatchText(ASec, ['interface', 'implementation']) then
    Exit(MsgFmt(SR_ADDUSES_BAD_SECTION_FMT, [ASection]));
end;

{ adduses de delphi_edit (David, 2026-09-23): una unit entra en el uses de
  OTRA unit, en la seccion que se diga, y la clausula la escribe el motor:
  comas, terminador y, si no existia, la clausula entera bajo la palabra de
  seccion. Es el espejo de add-unit para el .dpr: alli membresia de
  proyecto, aqui una dependencia entre units. Idempotente. Un solo escritor
  del formato: FindUses/ReplaceUses, los mismos del .dpr y el .dpk. }
function AddUsesToUnit(const APasPath: string; const ANames: TArray<string>;
  const ASection: string): string;
var
  Text, Enc, Sec, OtraSec, Clausula: string;
  Names, Faltan, YaEstan, EnOtra: TArray<string>;
  Creada, EsPrograma: Boolean;
begin
  Result := PreambuloDeUses(APasPath, ANames, ASection,
    MsgFmt(SR_ADDUSES_NOT_PAS_FMT, [TPath.GetFileName(APasPath)]), MsgText(SR_ADDUSES_NEED_NAMES),
    Names, Sec, EsPrograma);
  if Result <> '' then
    Exit;
  // un programa tiene UN uses: section no aplica
  if EsPrograma then
    Exit(AddUsesToProgram(APasPath, Names));
  OtraSec := IfThen(Sec = 'interface', 'implementation', 'interface');
  EnterFileEdit;
  try
    if not TFile.Exists(APasPath) then
      Exit(NoEsFichero(APasPath, MsgFmt(SR_ADDUSES_NO_FILE_FMT, [APasPath])));
    Text := PatchLoadText(APasPath, Enc);
    Result := UsesConUnidades(Text, Names, Sec, TPath.GetFileName(APasPath), ResolutorDeUnidades(APasPath),
      Faltan, YaEstan, EnOtra, Creada);
    if Result <> '' then
      Exit;
    if (Length(Faltan) = 0) and (Length(EnOtra) > 0) then
      Exit(MsgFmt(SN_ADDUSES_PRESENT_OTHER_FMT, [string.Join(', ', EnOtra), OtraSec,
        TPath.GetFileName(APasPath)]));
    if Length(Faltan) = 0 then
      Exit(MsgFmt(SN_ADDUSES_PRESENT_FMT, [string.Join(', ', Names), Sec,
        TPath.GetFileName(APasPath)]));
    PatchSaveText(APasPath, Text, Enc);
    // el eco, releido del disco: la clausula tal y como ha quedado
    Clausula := ClausulaReleida(APasPath, Sec, '(?)');
    Result := MsgFmt(SN_ADDUSES_ADDED_FMT, [Sec, TPath.GetFileName(APasPath),
      string.Join(', ', Faltan),
      IfThen(Length(YaEstan) > 0, MsgFmt(SN_ADDUSES_SOME_PRESENT_FMT, [string.Join(', ', YaEstan)]), '') +
      IfThen(Length(EnOtra) > 0, MsgFmt(SN_ADDUSES_IN_OTHER_FMT, [OtraSec, string.Join(', ', EnOtra)]), ''),
      IfThen(Creada, MsgFmt(SN_ADDUSES_CREATED_FMT, [Sec]), ''),
      Clausula]);
  finally
    LeaveFileEdit;
  end;
end;

{ removeuses en un .dpr: la inversa de AddUsesToProgram (D8 de la auditoria
  de la 1.20.1, medido: adduses System.JSON entraba en el .dpr y nada la
  sacaba - removeuses contestaba USES-014 y remitia a remove-unit, que pide
  un .pas). Solo unidades de BIBLIOTECA: una del PROYECTO - su .pas en el
  arbol del .dpr, el juez de adduses, o una entrada con su in '...' aunque el
  .pas viva fuera - va por remove-unit, que quita tambien su CreateForm y su
  DCCReference. Si la clausula se queda vacia se va entera. }
function RemoveUsesFromProgram(const ADpr: string; const ANames: TArray<string>): string;
var
  Text, Enc, E: string;
  U: TUsesClause;
  Entries, Quitadas, NoEstaban: TArray<string>;
begin
  // el arbol se recorre FUERA del cerrojo, como en adduses; y solo cuenta
  // para las que estan en el uses: la que no esta es USES-017, no remove-unit.
  // Se mira la unidad que dcc toma por ese nombre - la de la entrada que se
  // encuentra -, no el nombre dicho: removeuses=Graphics sobre un Vcl.Graphics,
  // con un Graphics.pas en una subcarpeta que dcc no mira, mandaba a
  // remove-unit una unidad de la biblioteca (V107)
  var R := ResolutorDeUnidades(ADpr);
  var Propias := UnidadesDelProyectoComoDcc(ADpr, ANames, R);
  EnterFileEdit;
  try
    if not TFile.Exists(ADpr) then
      Exit(NoEsFichero(ADpr, MsgFmt(SR_ADDUSES_NO_FILE_FMT, [ADpr])));
    Text := PatchLoadText(ADpr, Enc);
    U := FindUses(Text);
    if not U.Found then
      Exit(MsgFmt(SN_REMOVEUSES_NO_CLAUSE_FMT, ['program', TPath.GetFileName(ADpr)]));
    var NoSe := ClausulaQueNoSeReescribe(U, TPath.GetFileName(ADpr));
    if NoSe <> '' then
      Exit(NoSe);
    Entries := U.Entries;
    Quitadas := [];
    NoEstaban := [];
    for var I := 0 to High(ANames) do
      if LocateEntry(U, ANames[I], R, E) then
      begin
        // del proyecto: con su in '...' aunque el .pas viva fuera del arbol,
        // o con su .pas en el
        if EntryInclude(E) <> '' then
          Exit(MsgFmt(SR_REMOVEUSES_UNIDAD_DEL_PROYECTO_FMT, [ANames[I], EntryInclude(E)]));
        if Propias[I] <> '' then
          Exit(MsgFmt(SR_REMOVEUSES_UNIDAD_DEL_PROYECTO_FMT, [ANames[I], Propias[I]]));
        Quitadas := Quitadas + [ANames[I]];
        // la entrada que se encontro, como esta escrita (Forms quita Vcl.Forms)
        Entries := EntriesWithout(Entries, EntryUnitName(E));
      end
      else
        NoEstaban := NoEstaban + [ANames[I]];
    if Length(Quitadas) = 0 then
      Exit(MsgFmt(SN_REMOVEUSES_ABSENT_FMT, [string.Join(', ', ANames), 'program',
        TPath.GetFileName(ADpr)]));
    Text := ReplaceUses(Text, U, Entries); // vacia: la clausula entera fuera
    PatchSaveText(ADpr, Text, Enc);
    // el eco, releido del disco
    Result := MsgFmt(SN_REMOVEUSES_REMOVED_FMT, ['program', TPath.GetFileName(ADpr),
      string.Join(', ', Quitadas),
      IfThen(Length(NoEstaban) > 0, MsgFmt(SN_REMOVEUSES_SOME_ABSENT_FMT, [string.Join(', ', NoEstaban)]), ''),
      ClausulaReleida(ADpr, '', MsgFmt(SN_REMOVEUSES_GONE_FMT, ['program']))]);
  finally
    LeaveFileEdit;
  end;
end;

function QuitaDeLaClausula(var AText: string; const ANames: TArray<string>;
  const ASec, AFichero: string; const AResolutor: TResolutorDeUnidades;
  out AQuitadas: TArray<string>): string;
var
  U: TUsesClause;
  Entries: TArray<string>;
  E: string;
begin
  Result := '';
  AQuitadas := [];
  var PosSec := FinDeSeccion(CodigoPascal(AText), ASec);
  if PosSec = 0 then
    Exit;
  U := FindUses(AText, PosSec);
  if not U.Found then
    Exit;
  Result := ClausulaQueNoSeReescribe(U, AFichero);
  if Result <> '' then
    Exit;
  Entries := U.Entries;
  for var Nombre in ANames do
    if LocateEntry(U, Nombre, AResolutor, E) then
    begin
      AQuitadas := AQuitadas + [Nombre];
      // la entrada que se encontro, como esta escrita (Forms quita Vcl.Forms)
      Entries := EntriesWithout(Entries, EntryUnitName(E));
    end;
  if Length(AQuitadas) > 0 then
    AText := ReplaceUses(AText, U, Entries); // vacia: la clausula entera fuera
end;

{ removeuses: la inversa de adduses. Si la clausula se queda vacia se va
  entera, con el salto de linea que la seguia: un `uses ;` no compila. }
function RemoveUsesFromUnit(const APasPath: string; const ANames: TArray<string>;
  const ASection: string): string;
var
  Text, Enc, Sec, Nombre, Clausula, Blank: string;
  U: TUsesClause;
  Names, Quitadas, NoEstaban: TArray<string>;
  PosSec: Integer;
  EsPrograma: Boolean;
  Resolutor: TResolutorDeUnidades; // EL juez de "es la misma unidad" (V79)

  // lo de ANombres que esta en la uses de la OTRA seccion, dicho con la
  // section que lo quita; '' si alli no esta nada (Hermes, 1.18.0). Lee Text
  // y Blank como estan: se llama antes de reescribir la clausula.
  function EnLaOtra(const ANombres: TArray<string>): string;
  var
    Otra, N, Ent: string;
    UO: TUsesClause;
    Estan: TArray<string>;
  begin
    Result := '';
    UO := UsesDeLaOtraSeccion(Text, Blank, Sec, Otra);
    if not UO.Found then
      Exit;
    Estan := [];
    for N in ANombres do
      if LocateEntry(UO, N, Resolutor, Ent) then
        Estan := Estan + [N];
    if Length(Estan) > 0 then
      Result := MsgFmt(SN_REMOVEUSES_EN_LA_OTRA_FMT, [string.Join(', ', Estan), Otra, Otra]);
  end;

begin
  Result := PreambuloDeUses(APasPath, ANames, ASection,
    MsgFmt(SR_REMOVEUSES_NOT_PAS_FMT, [TPath.GetFileName(APasPath)]), MsgText(SR_REMOVEUSES_NEED_NAMES),
    Names, Sec, EsPrograma);
  if Result <> '' then
    Exit;
  // un programa tiene UN uses: section no aplica
  if EsPrograma then
    Exit(RemoveUsesFromProgram(APasPath, Names));
  Resolutor := ResolutorDeUnidades(APasPath);
  EnterFileEdit;
  try
    if not TFile.Exists(APasPath) then
      Exit(NoEsFichero(APasPath, MsgFmt(SR_ADDUSES_NO_FILE_FMT, [APasPath])));
    Text := PatchLoadText(APasPath, Enc);
    Blank := CodigoPascal(Text);
    PosSec := FinDeSeccion(Blank, Sec);
    if PosSec = 0 then
      Exit(MsgFmt(SR_ADDUSES_NO_SECTION_FMT, [Sec, TPath.GetFileName(APasPath)]));
    U := FindUses(Text, PosSec);
    if not U.Found then
      Exit(MsgFmt(SN_REMOVEUSES_NO_CLAUSE_FMT, [Sec, TPath.GetFileName(APasPath)]) +
        EnLaOtra(Names));
    var NoSe := ClausulaQueNoSeReescribe(U, TPath.GetFileName(APasPath));
    if NoSe <> '' then
      Exit(NoSe);
    // por EL nucleo sobre el texto (QuitaDeLaClausula), sobre una copia: EnLaOtra lee Text
    // como estaba
    var SinEllas := Text;
    Result := QuitaDeLaClausula(SinEllas, Names, Sec, TPath.GetFileName(APasPath), Resolutor, Quitadas);
    if Result <> '' then
      Exit;
    NoEstaban := [];
    for Nombre in Names do
      if not MatchText(Nombre, Quitadas) then
        NoEstaban := NoEstaban + [Nombre];
    if Length(Quitadas) = 0 then
      Exit(MsgFmt(SN_REMOVEUSES_ABSENT_FMT, [string.Join(', ', Names), Sec,
        TPath.GetFileName(APasPath)]) + EnLaOtra(Names));
    var EnOtra := EnLaOtra(NoEstaban); // antes de reescribir: lee Text
    Text := SinEllas; // vacia: la clausula entera fuera
    PatchSaveText(APasPath, Text, Enc);
    // el eco, releido del disco
    Clausula := ClausulaReleida(APasPath, Sec, MsgFmt(SN_REMOVEUSES_GONE_FMT, [Sec]));
    Result := MsgFmt(SN_REMOVEUSES_REMOVED_FMT, [Sec, TPath.GetFileName(APasPath),
      string.Join(', ', Quitadas),
      IfThen(Length(NoEstaban) > 0, MsgFmt(SN_REMOVEUSES_SOME_ABSENT_FMT, [string.Join(', ', NoEstaban)]) + EnOtra, ''),
      Clausula]);
  finally
    LeaveFileEdit;
  end;
end;

{ La subida por carpetas, compartida: desde ADesde hasta el borde de la jaula
  (ReadPathDenied) y con el tope de la casa para el modo sin jaula
  (Ancestros, NIVELES_DE_SUBIDA), acumulando en ADirs sin repetir. Un solo
  buscador para ProjectsUsingUnit y WorkspacePackagesWithUnit (24-sep-2026),
  no dos. }
procedure SubeCarpetas(const ADesde: string; var ADirs: TArray<string>);
begin
  for var D in Ancestros(ADesde, NIVELES_DE_SUBIDA) do
  begin
    if ReadPathDenied(D) <> '' then
      Break;
    if not RutaEnLista(D, ADirs) then
      ADirs := ADirs + [D];
  end;
end;

{ Las units de un proyecto (.dpr/.dpk) para BUSCAR una entre ellas, sin leer
  el .dproj: si el proyecto no se puede leer (ACL, otro proceso), la negativa
  dice que se leia para saber si lista la unit - salia el SYS-028 pelado y el
  agente lo tomaba por un intento de escribirlo (decima revision). Los dos
  buscadores eran gemelos. }
function UnitsParaBuscar(const AProyecto, AUnit: string): TArray<TProjectUnit>;
begin
  try
    Result := ProjectUnits(AProyecto, False);
  except
    on E: Exception do
    begin
      var Causa := MotivoDelSistema(E.Message);
      if Causa = '' then
        Causa := E.Message;
      raise Exception.Create(MsgConCausa(SR_PROYECTO_NO_LEIDO_AL_BUSCAR_FMT, Causa,
        [TPath.GetFileName(AProyecto), AUnit, Causa]));
    end;
  end;
end;

{ Los proyectos que AAcepta admite (EsFuentePrincipal, o solo los .dpk) donde
  buscar quien lista una unidad: bajo cada carpeta de la subida (SubeCarpetas),
  hasta la banda de quien referencia (NIVELES_BAJO_EL_COMUN, Lsp.Rutas), por EL
  recorredor de la mudanza (FicherosBajo) en su modo de LEER (ceSiSeLee): un
  enlace se cruza solo si lo de detras se lee - un enlace a fuera dejaba leer sus
  .dpk de detras, medida M1 -, y sin entrar en artefactos, papelera o .git. Aqui
  solo se lee; la mudanza, que escribe, no cruza ninguno. En la 1.31.0 tampoco
  cruzaba los de la jaula, que la 1.30 si miraba: un form alcanzado por un
  junction no encontraba el .dpr de su lado, ni su frame (K5 de la 1.31.1).
  Dos trabajos viven en carpetas HERMANAS (app\ y scratch\, pkgA\ y pkgB\), no
  una encima de otra (H5-02 de Hermes, 1.19.2), y bajaba UN nivel con su propio
  listado mientras la mudanza bajaba tres: los proyectos a 2 y 3 niveles de la
  carpeta comun no se veian (163 de 8.173 referencias, medido el 2-dic-2026;
  Hermes, test completo de la 1.30.1). Sin jaula no hay borde y la subida llega
  a la raiz del disco: alli se queda en uno, como antes (bajo C:\ son 24.590
  carpetas a 3 niveles, 6 s; medido el 3-dic-2026), igual que la mudanza sin
  jaula se queda en la carpeta de encima. Cada proyecto una vez, y solo si esta
  sesion lo puede leer. }
procedure VisitaProyectosDeLaSubida(const ADirs: TArray<string>;
  const AAcepta, AVisita: TFunc<string, Boolean>);
var
  Niveles: Integer;
  Saltadas, Vistos: TArray<string>;
begin
  Vistos := [];
  Saltadas := [];
  Niveles := NIVELES_BAJO_EL_COMUN;
  if not HayJaula then
    Niveles := 1;
  for var D in ADirs do
    for var F in FicherosBajo(D, AAcepta, 0, Saltadas, Niveles, ceSiSeLee) do
      if not RutaEnLista(F, Vistos) and (ReadPathDenied(F) = '') then
      begin
        Vistos := Vistos + [F];
        if not AVisita(F) then
          Exit;
      end;
end;

function ProyectosDeLaSubida(const ADirs: TArray<string>;
  const AAcepta: TFunc<string, Boolean>): TArray<string>;
var
  Lista: TArray<string>;
begin
  Lista := [];
  VisitaProyectosDeLaSubida(ADirs, AAcepta,
    function(F: string): Boolean
    begin
      Lista := Lista + [F];
      Result := True;
    end);
  Result := Lista;
end;

function WorkspacePackagesWithUnit(const ADpkPath, AUnitName: string): TArray<string>;
var
  Dirs: TArray<string>;
  F: string;
  P: TProjectUnit;
begin
  Result := [];
  Dirs := [];
  SubeCarpetas(TPath.GetDirectoryName(TPath.GetFullPath(ADpkPath)), Dirs);
  for F in ProyectosDeLaSubida(Dirs,
    function(P: string): Boolean
    begin
      Result := TieneExtension(P, ['.dpk']);
    end) do
  begin
    if SameFileName(TPath.GetFullPath(F), TPath.GetFullPath(ADpkPath)) then
      Continue;
    for P in UnitsParaBuscar(F, AUnitName) do // el .dpk decide; sin leer .dproj
      if MismoIdentificador(P.UnitName, AUnitName) then
      begin
        Result := Result + [TPath.GetFullPath(F)];
        Break;
      end;
  end;
end;

function ProyectoListaUnidad(const AProyecto, APasPath: string;
  AConSuFuente: Boolean): Boolean;
var
  F, Stem: string;
begin
  Result := False;
  F := AProyecto;
  if EsDproj(F) then
    F := FuentePrincipalDe(F);
  if not EsFuentePrincipal(F) or not TFile.Exists(F) then
    Exit;
  // DESDE DONDE LEE dcc UN in '...' (medido con dcc el 22 y el 25-dic-2026, con la fuente principal en otra carpeta
  // que el .dproj): desde su carpeta de trabajo, que en un build es la del .dproj; una ruta con carpeta que no
  // esta ahi es F1026. Un nombre A SECAS (UA in 'UA.pas') que no esta ahi lo busca como a una unidad sin in, y lo
  // encuentra junto a la fuente principal. Se leia siempre desde la de la fuente: FindDproj no veia que el proyecto
  // lista la unidad, y un rename desde ella la daba por suelta - aplicado en su carpeta, con el uso de otra sin
  // cambiar y el proyecto sin compilar (S7 de test_unidad_compartida_137; el otro caso, c11/main_en_otra_carpeta
  // del banco del rename)
  if AConSuFuente and (NormPath(F) = NormPath(APasPath)) then
    Exit(True);
  // el nombre de la unit sale del nombre LARGO: el de UPROVE~1.PAS no es UPROVE~1
  Stem := TPath.GetFileNameWithoutExtension(LongCanonical(APasPath));
  for var P in UnitsParaBuscar(F, Stem) do
    if MismoIdentificador(P.UnitName, Stem) and
      (MismoInclude(AProyecto, P.Include, APasPath) or // EL resolutor (V204)
       ((ExtractFilePath(P.Include) = '') and not TFile.Exists(RutaDeInclude(AProyecto, P.Include)) and
        MismoInclude(F, P.Include, APasPath))) then
      Exit(True);
end;

function ProjectsUsingUnit(const APasPath: string): TArray<string>;
var
  Lista: TArray<string>;
begin
  Lista := [];
  VisitaProyectosDeLaUnidad(APasPath,
    function(P: string): Boolean
    begin
      Lista := Lista + [P];
      Result := True;
    end);
  Result := Lista;
end;

procedure VisitaProyectosDeLaUnidad(const APasPath: string; const AVisita: TFunc<string, Boolean>);
var
  Dir: string;
  Dirs: TArray<string>;
begin
  Dir := TPath.GetDirectoryName(TPath.GetFullPath(APasPath));
  // Se sube desde la carpeta de la unit HASTA EL BORDE DE LA JAULA. Solo
  // miraba la carpeta y su madre, asi que en cuanto un proyecto tenia
  // profundidad de verdad (Dominio\Modelos\UCliente.pas) mover esa unit
  // contestaba "ningun .dpr lo listaba" y dejaba el proyecto sin compilar
  // (medido en vivo el 2026-09-21). La estructura la decide el programador:
  // el buscador no puede suponer que es plana. El freno es el mismo que el
  // de Lsp.Session al buscar un .dproj - nunca mas alla de lo que este
  // workspace puede leer - y un tope de niveles para el modo sin jaula, que
  // si no subiria hasta la raiz del disco. Cada nivel es UN listado de *.dpr
  // sin recursion: barato.
  Dirs := [];
  SubeCarpetas(Dir, Dirs);
  // ...y lo de debajo de cada nivel (ProyectosDeLaSubida): el .dpr de app\
  // que lista ..\scratch\U.pas no esta en la subida desde scratch\
  VisitaProyectosDeLaSubida(Dirs,
    function(P: string): Boolean
    begin
      Result := EsFuentePrincipal(P); // .dpr y .dpk; no .dproj
    end,
    function(P: string): Boolean
    begin
      Result := not ProyectoListaUnidad(P, APasPath) or AVisita(P); // the .dpr decides; no .dproj read
    end);
end;

function FormsDeLasClases(const AProyecto: string; const AClases: TArray<string>;
  const AExt: string): TArray<TFormDelProyecto>;
var
  Unidades: TArray<TProjectUnit>;

  // la raiz del designer de U, por su lector: si es de AClases, va
  procedure Mira(const U: TProjectUnit);
  begin
    // EL resolutor de un Include (RutaDeInclude: '' si no se resuelve, sin lanzar;
    // un X:y tumbaba create y preview con RutaDesde a mano, P11 del cierre de la 1.34)
    var Ruta := RutaDeInclude(AProyecto, U.Include);
    if Ruta = '' then
      Exit;
    Ruta := ChangeFileExt(Ruta, AExt);
    if not TFile.Exists(Ruta) or EsEnlace(Ruta) or (ReadPathDenied(Ruta) <> '') then
      Exit;
    var Texto, Enc: string;
    if TextoDeDesigner(Ruta, Texto, Enc) <> '' then
      Exit;
    for var L in LineasDeForm(SplitToLines(Texto)) do
      if L.Clase = clfObjeto then
      begin
        if IdentificadorEnLista(L.ClaseObj, AClases) then // EL juez de identificadores (P11)
        begin
          var F: TFormDelProyecto;
          F.Clase := L.ClaseObj;
          F.Designer := Ruta;
          F.Unidad := U.UnitName;
          Result := Result + [F];
        end;
        Break;
      end;
  end;

begin
  Result := [];
  Unidades := ProjectUnits(AProyecto, False);
  // primero los que el IDE llamaria asi (T + su {Form}): quien pregunta por
  // una clase de un paquete que no esta no abre el proyecto entero...
  for var U in Unidades do
    if (U.FormName <> '') and IdentificadorEnLista(ClaseDeRaiz(U.FormName), AClases) then
      Mira(U);
  // ...pero el nombre no es el juez: la raiz del designer si. Un form llamado
  // FormMain de clase TBaseForm no existia para create ancestor= (CREATE-038),
  // el frame de insert ni los forms lejanos del preview (revisor del paisaje
  // de la 1.28, J4). Sin nada por el nombre, se lee la raiz de los demas
  if Length(Result) = 0 then
    for var U in Unidades do
      if (U.FormName <> '') and not IdentificadorEnLista(ClaseDeRaiz(U.FormName), AClases) then
        Mira(U);
end;

function FormsQueHeredanDe(const AProyecto, AClase, AExt, AExcepto: string): TArray<TFormDelProyecto>;
type
  TSuUnidad = record
    Pas, Unidad: string;
    Clases: TArray<string>; // cada clase que declara con su ancestro: 'TDer=TBase'
  end;
var
  Suyas: TArray<TSuUnidad>;
  Una: TSuUnidad;
  Familia: TArray<string>;
  Nuevas: Boolean;
begin
  Result := [];
  Suyas := [];
  for var U in ProjectUnits(AProyecto, False) do
  begin
    if (U.FormName = '') or MismoInclude(AProyecto, U.Include, AExcepto) then
      Continue;
    Una.Pas := RutaDeInclude(AProyecto, U.Include);
    Una.Unidad := U.UnitName;
    Una.Clases := [];
    if Una.Pas <> '' then
      Suyas := Suyas + [Una];
  end;
  if Length(Suyas) = 0 then
    Exit;
  // cada trabajo escribe SOLO en su hueco
  VariasALaVez(AProyecto, Length(Suyas),
    procedure(I: Integer)
    begin
      try
        var Fuente := LeeFuentePascal(LeeTexto(Suyas[I].Pas, [ltJaula]));
        try
          for var T in Fuente.Tipos do
            if (T.Clase = ctClase) and (UltimoTrozo(T.Ancestro) <> '') then
              Suyas[I].Clases := Suyas[I].Clases + [T.Nombre + '=' + UltimoTrozo(T.Ancestro)];
        finally
          Fuente.Free;
        end;
      except
        // la que no se lee (negada, borrada, a medio escribir) no dice nada
      end;
    end);
  // la familia, por pasadas hasta que una no anada nada: un nieto listado antes que su padre
  // entra en la siguiente
  Familia := [AClase];
  repeat
    Nuevas := False;
    for var S in Suyas do
      for var Par in S.Clases do
      begin
        var Clase := Par.Substring(0, Par.IndexOf('='));
        if IdentificadorEnLista(Clase, Familia) or
           not IdentificadorEnLista(Par.Substring(Par.IndexOf('=') + 1), Familia) then
          Continue;
        Familia := Familia + [Clase];
        Nuevas := True;
        var F: TFormDelProyecto;
        F.Clase := Clase;
        F.Designer := ChangeFileExt(S.Pas, AExt);
        F.Unidad := S.Unidad;
        Result := Result + [F];
      end;
  until not Nuevas;
end;

{ ================================================ rutas que cruzan un borde }

function InsDelTexto(const ATexto: string): TArray<TInEscrito>;
var
  Uno: TInEscrito;

  { Hay un include entre AIni y AFin: lo que sigue al in viene de otro fichero }
  function TraeUnInclude(const ADirectivas: TArray<TDirectivaPascal>; AIni, AFin: Integer): Boolean;
  begin
    for var X in ADirectivas do
      if (X.Inicio >= AIni) and (X.Inicio < AFin) and (DirectivaDeFicheroDe(X.Nombre) = dfInclude) then
        Exit(True);
    Result := False;
  end;

begin
  Result := nil;
  // la palabra, en el CODIGO; su cadena, en la vista que ademas las tiene (las dos, del largo del texto)
  var Codigo := CodigoPascal(ATexto);
  var Lugares := TRegEx.Matches(Codigo, PatronIdentEntero('in'), [roIgnoreCase]);
  if Lugares.Count = 0 then
    Exit;
  var ConCadenas := VistaPascal(ATexto, [cpCodigo, cpCadena]);
  var Directivas := DirectivasPascal(ATexto);
  for var M in Lugares do
  begin
    // (la unidad, para el mensaje: lo que el in tiene delante)
    var Ini := (if M.Index > 300 then M.Index - 300 else 1);
    var Antes := Copy(Codigo, Ini, M.Index - Ini);
    Uno.Unidad := TRegEx.Match(Antes, '(' + PATRON_IDENT_PUNTOS + ')\s*$').Value.Trim;
    // todas las cadenas que lo siguen: una por rama de un condicional
    var J := M.Index + M.Length;
    var Alguna := False;
    repeat
      var Desde := J;
      while (J <= Length(ConCadenas)) and ConCadenas[J].IsWhiteSpace do
        Inc(J);
      var EsCadena := (J <= Length(ConCadenas)) and CharInSet(ConCadenas[J], ['''', '#']);
      if not EsCadena then
      begin
        // el fichero acaba en el in, o detras va un include: la cadena esta en otro, y no se sabe cual
        if not Alguna and ((J > Length(ConCadenas)) or TraeUnInclude(Directivas, Desde, J)) then
        begin
          Uno.Ruta := '';
          Result := Result + [Uno];
        end;
        Break;
      end;
      Alguna := True;
      Uno.Ruta := '';
      var N := QuoteLen(ConCadenas, J);
      if (N >= 2) and (ConCadenas[J + N - 1] = '''') then
        Uno.Ruta := ContenidoDeCadena(Copy(ConCadenas, J, N));
      Inc(J, (if N > 0 then N else 1));
      // (con otro trozo pegado, '..'#92'x', no es una cadena sola: no se sabe la ruta)
      while (J <= Length(ConCadenas)) and not ConCadenas[J].IsWhiteSpace and not CharInSet(ConCadenas[J], [',', ';', ')']) do
      begin
        Uno.Ruta := '';
        Inc(J);
      end;
      Result := Result + [Uno];
    until False;
  end;
end;
function IncludesConCodigo(const AUnidad, AProyecto: string): TArray<string>;
begin
  Result := nil;
  try
    var Carpetas: TArray<string> := nil;
    for var D in DirectivasPascal(LeeTexto(AUnidad, [ltJaula]), '$', True) do
    begin
      if DirectivaDeFicheroDe(D.Nombre) <> dfInclude then
        Continue;
      var Nombre := NombreDeInclude(D.Argumento);
      if (Nombre = '') or MatchText(Nombre, Result) then
        Continue;
      if Carpetas = nil then
      begin
        Carpetas := [TPath.GetDirectoryName(TPath.GetFullPath(AUnidad))];
        if AProyecto <> '' then
          for var R in RutasDeBusqueda(AProyecto, LeeTexto(AProyecto, [ltJaula])) do
            if R.Carpeta <> '' then
              Carpetas := Carpetas + [R.Carpeta];
      end;
      for var C in Carpetas do
      begin
        var F := TPath.GetFullPath(TPath.Combine(C, Nombre));
        if (ReadPathDenied(F) <> '') or not FileExists(F) then
          Continue;
        if CodigoPascal(LeeTexto(F, [ltJaula])).Trim <> '' then
          Result := Result + [Nombre];
        Break;
      end;
    end;
  except
    // (es un aviso: lo que no se deja leer no estropea a quien pregunta)
  end;
end;

function DirectivasDeFichero(const ATexto: string): TArray<TDirectivaFichero>;
var
  D: TDirectivaFichero;
  Maximo: Integer;
begin
  Result := [];
  // por el lector UNICO de directivas: una comentada (tambien con //) o
  // dentro de una cadena ya no cuenta, y la forma parentesis-asterisco si
  // (con las de una LISTA: un Q-, una coma y la I con su fichero)
  for var X in DirectivasPascal(ATexto, '$', True) do
  begin
    if DirectivaDeFicheroDe(X.Nombre) = dfNinguna then
      Continue;
    // {$R a.res a.rc}: el .rc del que sale el .res es la SEGUNDA ruta de la
    // misma directiva, y tambien es un fichero (revision 26-sep-2026)
    Maximo := 1;
    if DirectivaDeFicheroDe(X.Nombre) = dfRecurso then
      Maximo := 2;
    // los trozos, por EL troceador (Lsp.Pascal, el que lee tambien la vista
    // FMX del renderizador)
    for var T in TrozosDeDirectiva(X.Argumento, Maximo) do
      // Un comodin es el andamiaje del IDE ({$R *.res}, {$R *.dfm}); un
      // caracter suelto, un interruptor ({$I +}), no un fichero.
      if not ((T.Texto = '') or T.Texto.Contains('*') or
         ((T.Comilla = #0) and ((Length(T.Texto) <= 1) or CharInSet(T.Texto[1], ['+', '-'])))) then
      begin
        D.Texto := Copy(ATexto, X.Inicio, X.Largo);
        D.Ruta := T.Texto;
        D.Comilla := T.Comilla;
        D.Inicio := X.InicioArg + T.Inicio - 1;
        D.Largo := Length(T.Texto);
        D.DeInclude := DirectivaDeFicheroDe(X.Nombre) = dfInclude;
        D.DeObjeto := DirectivaDeFicheroDe(X.Nombre) = dfObjeto;
        Result := Result + [D];
      end;
  end;
end;

end.
