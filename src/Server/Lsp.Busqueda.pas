unit Lsp.Busqueda;

{ LA BUSQUEDA DE FICHEROS: el unico sitio que recorre las carpetas que nombra un agente (David,
  22-dic-2026: "una unit especifica, especializada en la busqueda de ficheros, con sus normas de
  uso"). Vivia repartida: el paseo que lee y el que no cruza enlaces en Lsp.Guard, el de la mudanza
  en Lsp.Mudanzas, el de un arbol de codigo y lo que se salta en Lsp.References.

  QUE USAR
    LEER (buscar, listar, juzgar, empaquetar): WalkFiles, y WalkBajoLaRaiz si es un arbol de
      CODIGO (sin artefactos, temporales, .git ni papelera). Siguen un enlace si lo de detras se
      puede leer en esta sesion, y cada sitio real una vez.
    ESCRIBIR en lo que se encuentra (etiquetar, reescribir, medir para borrar): RecorreSinEnlaces, y
      FicherosBajo con ceNoCruza si lo que se quiere son ficheros por su nombre. No cruzan un enlace
      NUNCA (CLAUDE.md, "Nothing outside the workspace is ever written"). Borrar y copiar un arbol son
      de Lsp.Guard (BorraArbol, CopiaArbol).
    UNA carpeta, sin bajar: EntradasDeCarpeta, o EntradasConDatos si hace falta saber que es cada una.

  NORMAS
    - Fuera de esta unit nadie recorre un arbol del agente (test_paisaje). La casa del servidor y la
      instalacion del IDE, que no son del agente, pueden listarse con la RTL.
    - Lo que una sesion puede ver lo decide el hilo de la LLAMADA: sus raices y su memoria van por hilo.
    - El orden de lo encontrado es el de Windows y no cambia: las paginas de list y search cuentan con el.
    - Una carpeta que no se deja listar se DICE (CarpetasSaltadas, o la excepcion de GUARD-040); no se
      calla ni pasa por vacia.
    - Lo que se salta, y por que, lo dice SkipReason; quien lo esconde a un agente lo cuenta (THiddenCount). }

interface

uses
  System.SysUtils, // TFunc: el filtro de FicherosBajo
  System.Classes,
  System.JSON,
  System.Generics.Collections, // TEnlacesSeguidos: lo visto, por clave exacta
  Lsp.Guard; // TOmiteAlCopiar: lo que un recorrido no mira

type
  TVisitaRuta = reference to procedure(const APath: string);

{ Visita cada fichero y carpeta DEBAJO de ADir (no ADir) sin cruzar NUNCA un
  enlace: un enlace ni se visita ni se entra - tocarlo seria tocar lo de
  detras (SetFileSecurity sobre un junction etiqueta su destino). EL
  recorrido de quien tiene que tocar cada entrada de un arbol y no es borrar
  ni copiar (esos son BorraArbol y CopiaArbol): el etiquetado de integridad
  de delphi_test cruzaba un junction con soAllDirectories y bajaba la
  etiqueta de un fichero de FUERA de la jaula (medido en vivo, 25-sep-2026).
  Una rama ilegible se salta; con AFallaSiIlegible, lanza (GUARD-040: lo
  que no se puede revisar no se da por revisado).

  AAlEnlace (opcional) recibe cada enlace que se encuentra, sin entrar
  en el: para quien necesita SABER que hay uno antes de hacer algo que
  si lo cruzaria (quitar un worktree: git lo atraviesa, medido el
  26-sep-2026). Un parametro del recorredor, no otro recorredor.

  AAlIlegible (opcional): ante una carpeta que no se deja listar, se llama con
  ella y se reintenta el listado UNA vez - para quien, en SU casa, puede
  reclamarla antes de seguir (ReclamaArbol, V9). Sin el, nada cambia: se salta
  o lanza segun AFallaSiIlegible. }
procedure RecorreSinEnlaces(const ADir: string; const AVisita: TVisitaRuta;
  const AAlEnlace: TVisitaRuta = nil; const AOmite: TOmiteAlCopiar = nil;
  AFallaSiIlegible: Boolean = False; const AAlIlegible: TVisitaRuta = nil);

{ LAS entradas de una carpeta (un nivel), o la negativa si Windows no deja
  listarla (GUARD-040, lanzada). TDirectory.GetFileSystemEntries devuelve
  VACIO cuando FindFirst falla (System.IOUtils, WalkThroughDirectory): una
  carpeta sin permiso de listar parecia vacia, la puerta de los metadatos la
  pasaba sin mirar, la copia la copiaba vacia contestando COPIED y la purga
  borraba a medias (2g de la 1.18.x, medido el 14-oct). El juez es Windows:
  el error de FindFirstFile. }
function EntradasDeCarpeta(const ADir: string): TArray<string>;
{ Lo que se le pide a Windows para LISTAR ADir (FindFirstFile): la carpeta y
  su comodin. UNA forma: la compone EntradasDeCarpeta y la mide quien tiene que
  saber si una carpeta se podra listar (la copia de la papelera,
  CopiaQueNoSeAbriria): una carpeta de 258 caracteres no se lista aunque su
  ruta quepa (medido el 3-dic-2026: la purga del 14-nov se quedo atascada en
  una de 258 de la papelera de N:, GUARD-040 "no se encuentra la ruta"). }
function PatronDeListar(const ADir: string): string;
{ La carpeta existe y no tiene nada. False si no se deja listar: lo que no
  se sabe vacio no se trata como vacio. }
function CarpetaVacia(const ADir: string): Boolean;

{ Una entrada de una carpeta con lo que Windows dijo de ella al LISTARLA: su
  ruta (la carpeta y su nombre, como los junta la RTL), su nombre, si es una
  carpeta, si es un punto de reparse (su atributo, sin preguntar mas) y si es un
  enlace. }
type
  TEntradaListada = record
    Ruta: string;
    Nombre: string;
    EsCarpeta: Boolean;
    EsPuntoDeReparse: Boolean;
    EsEnlace: Boolean;
    { Ni carpeta ni punto de reparse al listarla: un fichero llano, y preguntar si es
      una carpeta (TDirectory.Exists) diria que no. Los recorredores que lo preguntaban
      por cada entrada (RecorreSinEnlaces, CopiaArbol, MezclaArbol) se lo ahorran con
      los ficheros: sobre un NAS cada pregunta es un viaje (R1b#5 de la revision de la
      1.35). Lo que si se sigue preguntando en el momento de usarla es si es un ENLACE:
      el listado es de antes, y un cambio entre medias solo puede hacer que se recorra
      de MENOS (un fichero que paso a carpeta no se entra), nunca que se cruce un enlace. }
    function EsFicheroLlano: Boolean;
  end;

{ LAS entradas de una carpeta (un nivel) en UNA enumeracion, con sus datos: si
  es carpeta, de sus atributos; si es un enlace, sin punto de reparse no lo es y
  con el lo decide su etiqueta (EsEnlace, el de siempre). Lo de cada entrada sale
  de la misma lista y no de una pregunta por entrada: sobre un NAS cada pregunta
  es un viaje de ida y vuelta (R1 de la 1.35: delphi_list sobre el NAS por la VPN
  hacia 26,7 peticiones por carpeta). Vacia si la carpeta no tiene nada; lanza
  (GUARD-040) si Windows no deja listarla. EL enumerador de un nivel:
  EntradasDeCarpeta es su proyeccion (P2 de los revisores de la 1.35: eran dos,
  cada uno con su GUARD-040). AConEnlaces False: quien no lo necesita no paga la
  pregunta de cada punto de reparse (un fichero en la nube lo es), y EsEnlace va
  False. }
function EntradasConDatos(const ADir: string; AConEnlaces: Boolean = True): TArray<TEntradaListada>;

{ Si AMascara es una mascara de nombre de fichero que GetFiles aceptaba: no vacia y con
  los caracteres de un nombre, comodines incluidos (sin carpeta ni unidad, ni < > | ").
  Gramatica de la casa DECLARADA (test_paisaje): imita CheckGetFilesParameters, que es
  privado de la RTL y no se puede preguntar. EL juez de una mascara: lo escribian el
  recorredor (WalkFiles) y el lector del pattern de list y search (MascarasDelPatron),
  cada uno el suyo (P1 de los revisores de la 1.35) }
function EsMascaraValida(const AMascara: string): Boolean;

{ LA regla de enlaces de quien RECORRE un arbol: se sigue solo si lo de
  detras se puede LEER en esta sesion. La usan el copiador, la decision de
  la copia y el recorredor de ficheros (delphi_search, delphi_list,
  delphi_projects, el zip de delphi_package): lo que se ensena, se busca o
  se empaqueta es lo que se podia leer. }
function EnlaceLegible(const P: string): Boolean;

{ LO QUE un recorredor que LEE ya siguio: un enlace se sigue (Sigue) si lo de
  detras se lee (EnlaceLegible) y su ruta REAL no se recorrio ya - un ciclo, u
  otro enlace al mismo sitio -, y entonces se apunta; lo que no se deja juzgar
  no se sigue. Apunta: una ruta que ya se recorre (la raiz). Por ClaveDeRuta
  (NTFS separa ss de la eszett, V82). Estaba en WalkFiles y en FicherosBajo
  (Lsp.Mudanzas), cada uno con su diccionario (J4 de los revisores de la 1.33). }
type
  TEnlacesSeguidos = class
  private
    // claves ya plegadas (ClaveDeRuta), comparadas EXACTAS: un TStringList compara con
    // el idioma tambien con CaseSensitive (AnsiCompareStr) y daba por la misma la
    // carpeta del signo Kelvin y la de la k (test_claves_ruta_1231 R1/R2, 10-dic-2026)
    FVistos: TDictionary<string, Boolean>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Apunta(const ADir: string);
    function Sigue(const P: string): Boolean;
  end;

{ EL enlace del arbol de ADir que esta sesion no puede seguir, o '' si no
  hay ninguno: para LEER, uno cuyo destino no pasa la puerta de lectura
  (EnlaceLegible, la regla de arriba); con AEscribe, uno cuyo destino REAL
  no pasa la puerta del escritor (EscrituraDenegada). Mira a cualquier
  profundidad y tambien DETRAS de cada enlace admitido -un enlace a una
  carpeta de las raices que a su vez tiene uno hacia fuera-, con los ciclos
  cortados por la ruta real; una carpeta que no se deja listar lanza
  (GUARD-040: lo que no se revisa no se da por revisado). AOmite salta lo
  que no es del arbol (los metadatos de git). Para quien va a dejar que
  OTRO programa recorra o reescriba el arbol entero: git atraviesa un
  junction como una carpeta -add mete lo de detras en el indice; switch,
  merge, pull y stash lo reescriben o lo borran- y la puerta del repo solo
  mira sus tres carpetas (medido el 14-oct-2026 contra la 1.18.3+, revision
  A del cierre de la 1.19.0). }
function EnlaceAjenoEn(const ADir: string; AEscribe: Boolean;
  const AOmite: TOmiteAlCopiar = nil): string;

type
  { Una carpeta en la que entra un paseo y su sello (Lsp.ShaCache.FolderStamp), tomado ANTES de
    listarla: lo que cambie despues lo mueve }
  TCarpetaSellada = reference to procedure(const ACarpeta, ASello: string);

{ Cuantos hilos leen a la vez lo de ese lugar: LECTORES_EN_RED en una unidad de red, ninguno en un disco
  local (lo lee quien pregunta). Una variable para que las pruebas unitarias comparen el mismo arbol de
  las dos formas (LspTests.Busqueda); el servidor no la cambia }
var
  LectoresPara: TFunc<string, Integer>;

{ ATrabajo de 0 a ACuantas - 1: varias a la vez si ALugar esta en una unidad de red, y seguidas en este
  mismo hilo si no (en un disco local repartirlas cuesta mas que hacerlas, medido). Vuelve cuando
  acaban todas. Los hilos llevan la LLAMADA - quien llama, su workspace y su solo lectura
  (Lsp.Identidad.PonLlamadaDelHilo) -: la puerta de leer decide alli lo mismo que aqui.
  Es para LEER muchos ficheros y juzgar cada uno (los proyectos de una raiz, los de una busqueda): cada
  trabajo escribe SOLO en su hueco de un array y recoge sus excepciones (una que se le escape se
  traga). Nunca para escribir en el disco. Lo que uno recuerde en la memoria de la llamada
  (Lsp.MemoriaDeLaLlamada) muere con su hilo. }
procedure VariasALaVez(const ALugar: string; ACuantas: Integer; const ATrabajo: TProc<Integer>);

{ Recorrido de lectura compartido: solo enlaces legibles, ciclos cortados y
  carpetas ilegibles toleradas. Las tools deciden sus filtros de artefactos
  (el de un arbol de codigo es WalkBajoLaRaiz, Lsp.References).
  AAlEntrar, si va: cada carpeta del paseo, al ENTRAR en ella, con su sello de
  antes de listarla (quien guarda lo que decidio - el proyecto de una unidad,
  FindDproj - lo guarda con el: lo que cambie despues mueve el sello).
  AOmite, si va: una carpeta de debajo por la que diga True no se recorre (ni
  se lista ni se entra en ella, ni se sella); una papelera se purga al pasar
  igual. Un parametro del recorredor, como el de CopiaArbol. }
function WalkFiles(const ADir: string; const AMasks: TArray<string>;
  AConPapelera: Boolean = False; ARecursivo: Boolean = True;
  const AAlEntrar: TCarpetaSellada = nil;
  AIncluyeEnlacesFuera: Boolean = False;
  const AOmite: TOmiteAlCopiar = nil): TArray<string>; overload;
function WalkFiles(const ADir, AMask: string;
  AConPapelera: Boolean = False): TArray<string>; overload;
{ Las carpetas que los recorridos de ESTA llamada no pudieron mirar (WalkFiles las
  tolera: una mala no esconde el resto), con su negativa: GUARD-040 (no se deja
  listar) o GUARD-049 (distingue mayusculas). Lo que no se mira se dice, y lo que
  no se pudo revisar no se compila (la puerta del build). W18 de la 1.35. Una
  entrada CADA vez que se salta (dos recorridos, dos): la cuenta de un recorrido
  es lo que crece mientras dura. }
function CarpetasSaltadas: TArray<string>;
{ ...como nota para una respuesta, las de ADesde en adelante (ADesde: cuantas habia
  antes del recorrido que se cuenta), cada carpeta una vez; '' si ninguna. }
function NotaDeCarpetasSaltadas(ADesde: Integer = 0): string;

{ True for IDE artifacts that must never be scanned/edited/reasoned about. }
function SkipIdeArtifacts(const APath: string): Boolean; overload;

{ WHY a path is skipped: 'artifacts' (build output, __history), 'temp' (the
  server's own __delphi-temp), 'git' (the repository's own plumbing),
  'trash' (this tool's recoverable copies) or '' when it is not skipped at
  all - the SKIP_* constants below. delphi_list used to count every one of them
  as "IDE build/artifact folders", so a listing that hid 42 files of .git
  sent the reader looking for build output that did not exist (2026-08-25). }
function SkipReason(const APath: string; AAllowTrash: Boolean): string;

{ Same, but when AAllowTrash the recoverable trash (__delphi-patch, the
  server's own) is NOT treated as a skip reason - so delphi_list can, on
  explicit request, show what was deleted for a restore (field round 6, R6-B).
  Every other artifact (__history, Win32/Win64, .git...) is still skipped. }
function SkipIdeArtifacts(const APath: string; AAllowTrash: Boolean): Boolean; overload;

{ AFull relativo a ARoot en la forma '\seg\...' que mira SkipReason (AFull tal
  cual si no cuelga de ARoot). Estaba dentro de Mcp.Tools.Workspace, solo para
  delphi_list. }
function RelToRoot(const AFull, ARoot: string): string;

{ SkipIdeArtifacts juzgado en lo que hay DEBAJO de ARaiz, la carpeta que se
  recorre: una de ENCIMA que se llame Debug, Release, Win32... no es un
  artefacto. Por la ruta absoluta, un proyecto en ...\Release\ no recorria
  nada y adduses en un .dpr de jail\Debug\ metia su unidad como de biblioteca
  (M1 del revisor de cierre de la 1.18.2, medido). Nombrar una carpeta de
  artefactos como raiz es pedir ver dentro, como en delphi_list. }
function SkipBajoLaRaiz(const APath, ARaiz: string; AAllowTrash: Boolean = False): Boolean;

{ EL paseo de un arbol de CODIGO: WalkFiles sin ENTRAR en lo que
  SkipBajoLaRaiz salta bajo ARaiz (artefactos, temporales, .git y la
  papelera). Para quien lee el arbol; quien cuenta los FICHEROS escondidos (delphi_list,
  delphi_search) recorre y juzga cada uno. Cada lector
  escribia el paseo y luego el filtro, nueve veces, y dos lo olvidaron: el
  proyecto de una unidad era la copia del dia de la papelera tras un
  remove-unit, y discover no veia nada bajo un antepasado llamado Release
  (V114 de la 1.23.1, medido). AAlEntrar, el de WalkFiles. AOmiteAdemas, si va:
  otra carpeta de debajo que no se recorre (la que quien llama ya recorrio). AAlOmitir, si
  va: cada carpeta en la que no se entra (delphi_projects dice cuantas son). }
function WalkBajoLaRaiz(const ARaiz: string; const AMasks: TArray<string>;
  const AAlEntrar: TCarpetaSellada = nil; const AOmiteAdemas: TOmiteAlCopiar = nil;
  const AAlOmitir: TVisitaRuta = nil): TArray<string>;

const
  SKIP_ARTIFACTS = 'artifacts';
  SKIP_TEMP = 'temp';
  SKIP_GIT = 'git';
  SKIP_TRASH = 'trash';
  { No sale de SkipReason: son las carpetas de otras herramientas (.vs,
    .github) que solo esconde el modo dirs de delphi_list. }
  SKIP_FOLDERS = 'folders';
  { No sale de SkipReason: el vault dentro de una raiz es de las tools vault_*
    (InVault); delphi_list y delphi_search lo escondian SIN contarlo, y la
    descripcion de list promete contar lo escondido (revision del paisaje de
    Fable, H6, 26-oct-2026). }
  SKIP_VAULT = 'vault';

type
  { Lo que un recorrido NO ensena, contado POR MOTIVO (los SKIP_*), y UNA
    cosa que lo cuenta y se lo dice al lector. delphi_list llevaba dos
    cuentas a mano (dirs y ficheros) y ninguna acertaba del todo:
    __delphi-temp salia como "carpeta de compilacion" con el consejo de
    pasarla como root, __history como papelera, .vs como git y Win64 en
    ningun cajon; y delphi_search escondia lo mismo sin decirlo (revision
    de baterias, 26-sep-2026). Se empieza con Default(THiddenCount). }
  THiddenCount = record
    Artifacts, Temp, Git, Trash, Folders, Vault: Integer;
    { las carpetas de compilacion que escondio (tres como mucho), para que
      LIST-003 las NOMBRE: decia "pasa esa carpeta como root" sin decir cual,
      y Hermes probo dos que no eran antes de recompilar para verla (A10 de
      cierre-final-1-29-1, 10-nov-2026). ACarpeta: LA carpeta que se nombra - la
      de un fichero escondido, o la carpeta escondida misma (el modo dirs de
      delphi_list: con ExtractFileDir aqui nombraba a su padre, la raiz; revisor
      del paisaje de la 1.29.1) }
    CarpetasDeArtefactos: TArray<string>;
    procedure Add(const AReason: string; const ACarpeta: string = '');
    function Total: Integer;
    { hidden, un campo por cada motivo que no sea cero y la nota que dice
      que es cada cosa y como verla. Si no se escondio nada, nada. }
    procedure Report(AObj: TJSONObject);
  end;

type
  { Que hace FicherosBajo con un enlace (un junction, un symlink), la raiz
    del recorrido incluida. ceNoCruza: no lo cruza nunca - quien recorre para
    ESCRIBIR (la mudanza, fix-references): lo de detras de un junction no es
    parte de lo que se reescribe -. ceSiSeLee: lo cruza si lo de detras se
    puede LEER en esta sesion (Lsp.Guard.EnlaceLegible, la regla de quien
    recorre un arbol para leer), con los ciclos cortados por la ruta real -
    quien solo LEE: los proyectos que listan una unidad (K5 de la 1.31.1: la
    1.30 los buscaba en las subcarpetas que se leian, junctions de la jaula
    incluidos, y al pasar por este recorredor dejo de verlos). }
  TCruceDeEnlaces = (ceNoCruza, ceSiSeLee);

{ LOS ficheros bajo ARaiz que AAcepta admite, hasta ANiveles por debajo (0 =
  todos), sin cruzar enlaces (AEnlaces) ni entrar en artefactos del IDE,
  papelera, temporales o .git (el detalle, en la implementacion). Lo pide
  tambien quien busca los proyectos que listan una unidad (Lsp.ProjectUnits),
  que bajaba UN nivel con su propio listado mientras la mudanza bajaba tres
  (NIVELES_BAJO_EL_COMUN): dos recorredores con alcances distintos (Hermes,
  test completo de la 1.30.1; medido el 2-dic-2026). El filtro lo pone quien
  llama, con el juez de su casa (EsFuentePrincipal para .dpr/.dpk). }
function FicherosBajo(const ARaiz: string; const AAcepta: TFunc<string, Boolean>;
  ATope: Integer; var ASaltadas: TArray<string>; ANiveles: Integer = 0;
  AEnlaces: TCruceDeEnlaces = ceNoCruza): TArray<string>;

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  System.IOUtils,
  System.SyncObjs, // los hilos que leen carpetas por adelantado
  System.Diagnostics,
  System.Math,
  Lsp.ShaCache,  // FolderStamp
  Lsp.Identidad, // la llamada de quien pide, a los hilos que leen por ella
  Lsp.Extensiones,
  Lsp.Texts,
  Lsp.Rutas,
  Lsp.Reparse,
  Lsp.Casa,
  Lsp.Settings,
  Lsp.Mascara,
  Lsp.Papelera,
  Lsp.NetDrives,
  Lsp.Lugares,
  Lsp.Dproj,
  Lsp.Listas,
  Lsp.MemoriaDeLaLlamada;

function EntradasDeCarpeta(const ADir: string): TArray<string>;
begin
  // la proyeccion de EL enumerador de un nivel: sus rutas, sin preguntar por los
  // enlaces (la RTL tampoco lo hacia). Era TDirectory.GetFileSystemEntries y, si
  // salia vacio, otra pregunta a Windows para saber si era vacia de verdad: dos
  // viajes en una carpeta vacia de un NAS, y un GUARD-040 escrito dos veces
  var Es := EntradasConDatos(ADir, False);
  SetLength(Result, Length(Es));
  for var I := 0 to High(Es) do
    Result[I] := Es[I].Ruta;
end;

function PatronDeListar(const ADir: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ADir) + '*';
end;

function TEntradaListada.EsFicheroLlano: Boolean;
begin
  Result := not EsCarpeta and not EsPuntoDeReparse;
end;

function EntradasConDatos(const ADir: string; AConEnlaces: Boolean): TArray<TEntradaListada>;
const
  // winbase.h: pide al sistema de ficheros listas mas grandes por viaje
  FIND_FIRST_EX_LARGE_FETCH = 2;
var
  FD: TWin32FindData;
  H: THandle;
  Err: Cardinal;
  E: TEntradaListada;
  Lista: TList<TEntradaListada>;
begin
  // sin carpeta no hay nada que listar: PatronDeListar('') es '\*', la raiz de la unidad
  // del proceso (GetFiles('') lanzaba; revisor de correccion de la 1.35)
  if ADir = '' then
    Exit(nil);
  // una carpeta que distingue mayusculas no se lista (W18 de la 1.35, David: "la a"): dentro, dos
  // nombres pueden diferir solo en ellas y el servidor compara sin ellas. Como GUARD-040, un
  // recorrido no la cruza a ciegas: quien escribe niega el arbol entero. La pregunta se recuerda
  // en la llamada, y por red no cuesta: una ruta que no es local no distingue. Solo cuando Windows
  // lo DICE: la que no se deja abrir tiene su causa, la de abajo (GUARD-040)
  if MayusculasDeCarpeta(ADir) = mcDistingue then
    raise EInOutError.Create(MsgFmt(SR_GUARD_DISTINGUE_MAYUSCULAS_FMT, [ADir, SinBarraFinal(ADir)]));
  // el MISMO patron que EntradasDeCarpeta y que FindFirst de la RTL; FindExInfoBasic:
  // sin el nombre corto 8.3, que nadie de aqui usa y que un NAS tiene que fabricar
  H := FindFirstFileEx(PChar(PatronDeListar(ADir)), FindExInfoBasic, @FD,
    FindExSearchNameMatch, nil, FIND_FIRST_EX_LARGE_FETCH);
  if H = INVALID_HANDLE_VALUE then
  begin
    Err := GetLastError;
    if (Err = ERROR_FILE_NOT_FOUND) or (Err = ERROR_NO_MORE_FILES) then
      Exit(nil);
    raise EInOutError.Create(MsgFmt(SR_GUARD_CARPETA_ILEGIBLE_FMT,
      [ADir, SysErrorMessage(Err).Trim]));
  end;
  Err := ERROR_NO_MORE_FILES;
  Lista := TList<TEntradaListada>.Create;
  try
    try
      repeat
        E.Nombre := FD.cFileName;
        if (E.Nombre = '.') or (E.Nombre = '..') then
          Continue;
        // la ruta como la compone GetFiles (TPath.DoCombine): la misma cadena de antes
        E.Ruta := TPath.Combine(ADir, E.Nombre, False);
        E.EsCarpeta := (FD.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0;
        E.EsPuntoDeReparse := (FD.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0;
        // sin punto de reparse no es un enlace (lo primero que mira EsEnlace, aqui
        // sin preguntar otra vez); con el, su ETIQUETA, la que trae el propio listado
        // (dwReserved0; medido el 17-dic-2026 con FindExInfoBasic: junction A0000003,
        // symlink A000000C, alias de WindowsApps 8000001B) por EL juez de la etiqueta
        // (EtiquetaDeEnlace, el de EsEnlace). EsEnlace la volvia a pedir al disco por cada
        // uno, case o no la mascara, y en OneDrive cada fichero es un punto de reparse
        // (R1b#7 de la revision de la 1.35). Si el listado no la trae (0), al disco, como antes
        if AConEnlaces and E.EsPuntoDeReparse then
          E.EsEnlace := (if FD.dwReserved0 <> 0 then EtiquetaDeEnlace(FD.dwReserved0) else EsEnlace(E.Ruta))
        else
          E.EsEnlace := False;
        Lista.Add(E);
      until not FindNextFile(H, FD);
      // por que se acabo, al momento: solo ERROR_NO_MORE_FILES es el final. Otro (un NAS que se
      // corta a mitad) daba un listado A MEDIAS como entero, y las puertas que lo recorren pasaban
      // (S9 de la revision 3 de la 1.35)
      Err := GetLastError;
    finally
      Winapi.Windows.FindClose(H);
    end;
    if Err <> ERROR_NO_MORE_FILES then
      raise EInOutError.Create(MsgFmt(SR_GUARD_CARPETA_ILEGIBLE_FMT,
        [ADir, SysErrorMessage(Err).Trim]));
    Result := Lista.ToArray;
  finally
    Lista.Free;
  end;
end;

function EsMascaraValida(const AMascara: string): Boolean;
begin
  Result := (Trim(AMascara) <> '') and TPath.HasValidFileNameChars(AMascara, True);
end;

function CarpetaVacia(const ADir: string): Boolean;
begin
  try
    Result := TDirectory.Exists(ADir) and (Length(EntradasDeCarpeta(ADir)) = 0);
  except
    Result := False;
  end;
end;

procedure RecorreSinEnlaces(const ADir: string; const AVisita: TVisitaRuta;
  const AAlEnlace: TVisitaRuta; const AOmite: TOmiteAlCopiar;
  AFallaSiIlegible: Boolean; const AAlIlegible: TVisitaRuta);
var
  Entradas: TArray<TEntradaListada>;
  E: string;
begin
  try
    Entradas := EntradasConDatos(ADir, False);
  except
    // una carpeta que no se deja listar: quien puede reclamarla (en su casa)
    // lo hace aqui y se reintenta UNA vez; si no, se salta o se lanza
    if Assigned(AAlIlegible) then
    begin
      try
        AAlIlegible(ADir);
      except
      end;
      try
        Entradas := EntradasConDatos(ADir, False);
      except
        if AFallaSiIlegible then
          raise;
        Exit;
      end;
    end
    else
    begin
      if AFallaSiIlegible then
        raise;
      Exit; // quien no pide cierre tolera ramas ilegibles
    end;
  end;
  for var Entrada in Entradas do
  begin
    E := Entrada.Ruta;
    if Assigned(AOmite) and AOmite(E) then
      Continue;
    // el enlace, en el momento de usarla (TEntradaListada.EsFicheroLlano)
    if EsEnlace(E) then
    begin
      // ni se visita ni se entra: lo de detras no es de este arbol. Quien
      // necesita saber que esta aqui, lo recibe.
      if Assigned(AAlEnlace) then
        try
          AAlEnlace(E);
        except
        end;
      Continue;
    end;
    try
      AVisita(E);
    except
      // una entrada que no se deja tocar no para las demas
    end;
    if not Entrada.EsFicheroLlano and TDirectory.Exists(E) and (not Assigned(AOmite) or not AOmite(E)) then
      RecorreSinEnlaces(E, AVisita, AAlEnlace, AOmite, AFallaSiIlegible, AAlIlegible);
  end;
end;

{ LA regla de enlaces de la copia: se sigue solo si lo de detras se puede
  LEER en esta sesion. Dos veredictos de la MISMA puerta de lectura: el
  destino real (una referencia, la zona de biblioteca) o el camino por el
  enlace (un enlace a tus propias raices). Ninguno abre nada que no se lea
  ya. La usan CopiaArbol y CopiaDenegada: lo que se mira es lo que se copia. }
function EnlaceLegible(const P: string): Boolean;
begin
  Result := (ReadPathDenied(RealPath(P)) = '') or (ReadPathDenied(P) = '');
end;

constructor TEnlacesSeguidos.Create;
begin
  inherited Create;
  FVistos := TDictionary<string, Boolean>.Create;
end;

destructor TEnlacesSeguidos.Destroy;
begin
  FVistos.Free;
  inherited;
end;

procedure TEnlacesSeguidos.Apunta(const ADir: string);
begin
  try
    FVistos.AddOrSetValue(ClaveDeRutaReal(ADir), True);
  except
    // sin ruta real que apuntar: los enlaces de debajo se cortan por los suyos
  end;
end;

function TEnlacesSeguidos.Sigue(const P: string): Boolean;
begin
  Result := False;
  try
    if not EnlaceLegible(P) then
      Exit;
    var Clave := ClaveDeRutaReal(P);
    if FVistos.ContainsKey(Clave) then
      Exit; // un ciclo, o un destino que ya se recorrio por otro enlace
    FVistos.Add(Clave, True);
    Result := True;
  except
    Result := False;
  end;
end;

const
  CAJON_CARPETAS_SALTADAS = 'Guard.carpetasSaltadas';
  // ...y la de cada una para la NOTA: la carpeta con su causa, ya en palabras (NotaDeCarpetasSaltadas)
  CAJON_SALTADAS_PARA_LA_NOTA = 'Guard.saltadasParaLaNota';

// la negativa de una carpeta que un recorrido salto, CADA vez (CarpetasSaltadas): quien cuenta
// las de su recorrido (la puerta del build) no puede perder una que otro recorrido de la misma
// llamada ya apunto (revisor de correccion de la 1.35); las repetidas las quita la nota
// AMotivo: la negativa entera (la de la puerta del build); ACarpeta y ADistingue, lo que dice la nota
procedure ApuntaCarpetaSaltada(const AMotivo, ACarpeta: string; ADistingue: Boolean);
var
  Ya: TArray<string>;
begin
  RecordadoEnLaLlamada(CAJON_CARPETAS_SALTADAS, '', Ya);
  RecuerdaEnLaLlamada(CAJON_CARPETAS_SALTADAS, '', Ya + [AMotivo]);
  RecordadoEnLaLlamada(CAJON_SALTADAS_PARA_LA_NOTA, '', Ya);
  // (el id de la negativa, por EL lector de etiquetas: MsgIds; como texto, no como etiqueta)
  var Ids := MsgIds(AMotivo);
  RecuerdaEnLaLlamada(CAJON_SALTADAS_PARA_LA_NOTA, '', Ya + [MsgFmt(
    (if ADistingue then SF_RECORRIDO_SALTADA_DISTINGUE_FMT else SF_RECORRIDO_SALTADA_ILEGIBLE_FMT),
    [ACarpeta, (if Length(Ids) > 0 then Ids[0] else '')])]);
end;

function CarpetasSaltadas: TArray<string>;
begin
  RecordadoEnLaLlamada(CAJON_CARPETAS_SALTADAS, '', Result);
end;

function NotaDeCarpetasSaltadas(ADesde: Integer): string;
const
  // las primeras: cada negativa ya es larga
  CUANTAS_SE_NOMBRAN = 5;
begin
  var Todas: TArray<string>;
  RecordadoEnLaLlamada(CAJON_SALTADAS_PARA_LA_NOTA, '', Todas);
  if ADesde >= Length(Todas) then
    Exit('');
  // cada carpeta una vez, aunque la saltaran dos recorridos (ApuntaCarpetaSaltada)
  var Estas: TArray<string> := [];
  for var I := ADesde to High(Todas) do
    if IndexStr(Todas[I], Estas) < 0 then
      Estas := Estas + [Todas[I]];
  // las que no se nombran se cuentan: decia "7 folder(s)" con cinco detras y nada mas (el completo de Fable
  // sobre la r14 de la 1.38, 25-dic-2026)
  var Nombradas := string.Join(' | ', Copy(Estas, 0, CUANTAS_SE_NOMBRAN));
  if Length(Estas) > CUANTAS_SE_NOMBRAN then
    Nombradas := Nombradas + MsgFmt(SF_FILE_Y_MAS_FMT, [Length(Estas) - CUANTAS_SE_NOMBRAN]);
  Result := MsgFmt(SN_RECORRIDO_CARPETAS_SALTADAS_FMT, [Length(Estas), Nombradas]);
end;

{ ---- el motor del paseo que LEE: las carpetas, pedidas por adelantado ---- }

{ En una unidad de red listar una carpeta son unos 6-8 ms de espera con la CPU parada, una detras de
  otra: 4.861 carpetas, 38 s; de ocho en ocho, 1,2 ms cada una (medido el 23-dic-2026 contra un NAS).
  Quien recorre pide las de debajo en cuanto llega la lista de una, y unos hilos las van listando. Esos
  hilos SOLO leen: que se entra y que no, los enlaces, los vaults, lo que se omite y el orden los
  decide el hilo de la llamada (Pasea).
  En un disco local no hay hilos: listar una son 0,04 ms y pasarsela de un hilo a otro costaba mas (de
  1,0 a 4,1 s en 15.500 carpetas, medido: el gestor de memoria duerme cuando dos hilos coinciden). }
type
  { Una carpeta pedida y lo que dijo Windows de ella }
  TCarpetaPedida = class
    Ruta: string;
    // su ruta real, si hay vaults que comparar; '' si no
    Real: string;
    Nivel: Integer;
    // aunque sea un enlace: quien la pide ya lo juzgo (la raiz del paseo, un enlace que se sigue)
    Cruza: Boolean;
    Entradas: TArray<TEntradaListada>;
    Sello: string;       // de ANTES de listarla, si el paseo lo pide (AlEntrar)
    Fallo: string;       // la negativa de listarla (GUARD-040, GUARD-049); '' si se listo
    EraEnlace: Boolean;  // al ir a listarla era un enlace: NO se listo, la juzga quien recorre
    Empezada: Boolean;
  end;

  TLectorDeCarpetas = class
  private
    FCerrojo: TCriticalSection;
    FHayTrabajo, FHayLeida: TConditionVariableCS;
    FPedidas: TObjectList<TCarpetaPedida>; // todas: se liberan al final
    FCola, FLeidas: TQueue<TCarpetaPedida>;
    FHilos: TObjectList<TThread>;
    FTope: Integer;
    FSella, FFin: Boolean;
    procedure Lista(APedida: TCarpetaPedida);
    procedure Trabaja;
  public
    constructor Create(const ARaiz: string; ASella: Boolean = False);
    destructor Destroy; override;
    { La carpeta ARuta, para leerla cuando se pueda. Con ACruza la lee quien la espera }
    function Pide(const ARuta, AReal: string; ANivel: Integer; ACruza: Boolean = False): TCarpetaPedida;
    { Una ya leida, para quien espera APedida: la que haya leido un hilo, o APedida si nadie la ha
      empezado - la lee aqui mismo -; si no, espera a que llegue alguna }
    function Leida(APedida: TCarpetaPedida): TCarpetaPedida;
  end;

const
  // a la vez contra una unidad de red. Con 16 la sonda bajaba de 5,3 a 4,2 s, y son el doble de
  // peticiones al NAS de los demas
  LECTORES_EN_RED = 8;

constructor TLectorDeCarpetas.Create(const ARaiz: string; ASella: Boolean);
begin
  inherited Create;
  FSella := ASella;
  FCerrojo := TCriticalSection.Create;
  FHayTrabajo := TConditionVariableCS.Create;
  FHayLeida := TConditionVariableCS.Create;
  FPedidas := TObjectList<TCarpetaPedida>.Create(True);
  FCola := TQueue<TCarpetaPedida>.Create;
  FLeidas := TQueue<TCarpetaPedida>.Create;
  FHilos := TObjectList<TThread>.Create(True);
  FTope := LectoresPara(ARaiz);
end;

destructor TLectorDeCarpetas.Destroy;
begin
  FCerrojo.Enter;
  FFin := True;
  FCerrojo.Leave;
  FHayTrabajo.ReleaseAll;
  for var H in FHilos do
    H.WaitFor;
  FHilos.Free;
  FLeidas.Free;
  FCola.Free;
  FPedidas.Free;
  FHayLeida.Free;
  FHayTrabajo.Free;
  FCerrojo.Free;
  inherited;
end;

procedure TLectorDeCarpetas.Lista(APedida: TCarpetaPedida);
begin
  try
    // si es un enlace, JUSTO antes de listarla: lo que dijo el listado de la madre puede tener lo que
    // tardan las hermanas de antes, y una carpeta cambiada por una union entre medias se recorreria
    // sin la regla de enlaces (revisor de la jaula de la 1.35)
    if not APedida.Cruza and EsEnlace(APedida.Ruta) then
      APedida.EraEnlace := True
    else
    begin
      if FSella then
        APedida.Sello := FolderStamp(APedida.Ruta);
      APedida.Entradas := EntradasConDatos(APedida.Ruta);
    end;
  except
    on E: Exception do
      APedida.Fallo := E.Message;
  end;
end;

procedure TLectorDeCarpetas.Trabaja;
begin
  try
    while True do
    begin
      var P: TCarpetaPedida := nil;
      FCerrojo.Enter;
      try
        while not FFin and (P = nil) do
          if FCola.Count = 0 then
            FHayTrabajo.WaitFor(FCerrojo)
          else
          begin
            P := FCola.Dequeue;
            if P.Empezada then
              P := nil; // la leyo quien la esperaba
          end;
        if FFin then
          Exit;
        P.Empezada := True;
      finally
        FCerrojo.Leave;
      end;
      Lista(P);
      FCerrojo.Enter;
      FLeidas.Enqueue(P);
      FCerrojo.Leave;
      FHayLeida.Release;
    end;
  finally
    // lo que recordo ESTE hilo (Lsp.MemoriaDeLaLlamada): un threadvar no se libera solo
    OlvidaLaLlamada;
  end;
end;

function TLectorDeCarpetas.Pide(const ARuta, AReal: string; ANivel: Integer; ACruza: Boolean): TCarpetaPedida;
begin
  Result := TCarpetaPedida.Create;
  FPedidas.Add(Result);
  Result.Ruta := ARuta;
  Result.Real := AReal;
  Result.Nivel := ANivel;
  Result.Cruza := ACruza;
  if ACruza or (FTope = 0) then
    Exit;
  FCerrojo.Enter;
  try
    FCola.Enqueue(Result);
    // un lector mas solo si lo pendiente lo pide: un paseo de cuatro carpetas no abre ocho hilos
    if (FHilos.Count < FTope) and (FCola.Count > FHilos.Count) then
    try
      var H := TThread.CreateAnonymousThread(Trabaja);
      H.FreeOnTerminate := False;
      FHilos.Add(H);
      H.Start;
    except
      // Windows no da mas hilos: se sigue con los que haya, que lo que nadie lee lo lee quien lo espera
      FTope := Max(1, FHilos.Count);
    end;
  finally
    FCerrojo.Leave;
  end;
  FHayTrabajo.Release;
end;

function TLectorDeCarpetas.Leida(APedida: TCarpetaPedida): TCarpetaPedida;
begin
  if FTope > 0 then
  begin
    FCerrojo.Enter;
    try
      while (FLeidas.Count = 0) and APedida.Empezada do
        FHayLeida.WaitFor(FCerrojo);
      if FLeidas.Count > 0 then
        Exit(FLeidas.Dequeue);
      APedida.Empezada := True;
    finally
      FCerrojo.Leave;
    end;
  end;
  Lista(APedida);
  Result := APedida;
end;

procedure VariasALaVez(const ALugar: string; ACuantas: Integer; const ATrabajo: TProc<Integer>);
var
  Siguiente: Integer;
  Hilos: TObjectList<TThread>;

  function UnHilo(const ALlamada: TLlamadaDelHilo): TThread;
  begin
    Result := TThread.CreateAnonymousThread(
      procedure
      begin
        PonLlamadaDelHilo(ALlamada);
        try
          while True do
          begin
            var I := TInterlocked.Increment(Siguiente);
            if I >= ACuantas then
              Break;
            try
              ATrabajo(I);
            except
              // la recoge el trabajo; una que se le escapa no se lleva por delante a los demas
            end;
          end;
        finally
          // lo que recordo ESTE hilo y de quien era: un threadvar no se libera solo
          OlvidaLaLlamada;
          ClearThreadIdentity;
        end;
      end);
    Result.FreeOnTerminate := False;
  end;

  // las que queden, en este hilo: todas si no hay otros
  procedure LasQueQueden;
  begin
    while True do
    begin
      var I := TInterlocked.Increment(Siguiente);
      if I >= ACuantas then
        Break;
      try
        ATrabajo(I);
      except
        // como en los hilos: la recoge el trabajo
      end;
    end;
  end;

begin
  Siguiente := -1;
  var Lectores := Min(LectoresPara(ALugar), ACuantas);
  if Lectores < 2 then
  begin
    LasQueQueden;
    Exit;
  end;
  Hilos := TObjectList<TThread>.Create(True);
  try
    try
      for var K := 1 to Lectores do
        Hilos.Add(UnHilo(LlamadaDelHilo));
    except
      // Windows no da mas hilos: con los que haya
    end;
    for var H in Hilos do
      H.Start;
    if Hilos.Count = 0 then
      LasQueQueden;
    for var H in Hilos do
      H.WaitFor;
  finally
    Hilos.Free;
  end;
end;

{ Por el lector de carpetas, segun van llegando: en una unidad de red, LECTORES_EN_RED a la vez. Que es un enlace
  lo dice el LISTADO de su carpeta (TEntradaListada.EsEnlace). Se le preguntaba a Windows por cada entrada, y en un
  NAS era casi todo lo que tardaba git (Windows guarda los datos de unas decenas de ficheros, y una carpeta con mas
  los pide otra vez): en un repositorio de 1.122 carpetas y 17.030 entradas, 31,6 s; solo listarlas 7,8, y de ocho en
  ocho 1,3; en cada status, diff y commit (medido el 27-dic-2026; E14 de la 1.39). La carpeta que se cambia por un
  enlace despues de listar a su madre la ve quien la lista a ella (EraEnlace). Es una foto, como siempre: git corre
  despues }
function EnlaceAjenoEn(const ADir: string; AEscribe: Boolean;
  const AOmite: TOmiteAlCopiar): string;
var
  // rutas REALES ya recorridas, por ClaveDeRuta: corta los ciclos de enlaces
  Vistos: TDictionary<string, Boolean>;
  Lector: TLectorDeCarpetas;
  Esperan: TQueue<TCarpetaPedida>;
  Leidas: TDictionary<TCarpetaPedida, Boolean>;
  Ajeno: string;

  // lo de detras de un enlace, por la puerta que toca: la del escritor sobre su ruta real, o la regla de
  // lectura del copiador. Lo que no se deja juzgar (una ruta que no parsea) NO se sigue: seria admitirlo
  procedure Juzga(const AEnlace: string);
  var
    Sigue: Boolean;
  begin
    try
      if AEscribe then
        Sigue := EscrituraDenegada(RealPath(AEnlace)) = ''
      else
        Sigue := EnlaceLegible(AEnlace);
      if Sigue then
      begin
        // detras de un enlace admitido puede haber otro: se mira tambien
        var Real := SinBarraFinal(RealPath(AEnlace));
        if TDirectory.Exists(Real) and not Vistos.ContainsKey(ClaveDeRuta(Real)) then
        begin
          Vistos.Add(ClaveDeRuta(Real), True);
          Esperan.Enqueue(Lector.Pide(Real, '', 0));
        end;
      end;
    except
      Sigue := False;
    end;
    if not Sigue then
      Ajeno := AEnlace;
  end;

  procedure Mira(const AEntradas: TArray<TEntradaListada>);
  begin
    for var E in AEntradas do
    begin
      if Assigned(AOmite) and AOmite(E.Ruta) then
        Continue;
      if E.EsEnlace then
        Juzga(E.Ruta)
      else if E.EsCarpeta then
        Esperan.Enqueue(Lector.Pide(E.Ruta, '', 0));
      if Ajeno <> '' then
        Exit;
    end;
  end;

begin
  Ajeno := '';
  Lector := nil;
  Esperan := nil;
  Leidas := nil;
  Vistos := TDictionary<string, Boolean>.Create;
  try
    Lector := TLectorDeCarpetas.Create(ADir);
    Esperan := TQueue<TCarpetaPedida>.Create;
    Leidas := TDictionary<TCarpetaPedida, Boolean>.Create;
    Vistos.Add(ClaveDeRutaReal(ADir), True);
    // (la raiz, aunque se llegue a ella por un enlace: la juzgo quien la pide)
    Esperan.Enqueue(Lector.Pide(ADir, '', 0, True));
    while (Ajeno = '') and (Esperan.Count > 0) do
    begin
      if Leidas.ContainsKey(Esperan.Peek) then
      begin
        Esperan.Dequeue;
        Continue;
      end;
      // la que este leida, que no siempre es la que mas espera
      var C := Lector.Leida(Esperan.Peek);
      Leidas.Add(C, True);
      if C.EraEnlace then
        Juzga(C.Ruta)
      else if C.Fallo <> '' then
      begin
        // lo que no se puede revisar no se da por revisado (GUARD-040, GUARD-049); la que ya no esta - un build
        // o el IDE borran sus temporales mientras se recorre - no tiene nada que revisar
        if TDirectory.Exists(C.Ruta) then
          raise EInOutError.Create(C.Fallo);
      end
      else
        Mira(C.Entradas);
      C.Entradas := nil;
    end;
  finally
    Leidas.Free;
    Esperan.Free;
    Lector.Free;
    Vistos.Free;
  end;
  Result := Ajeno;
end;

type
  { Lo que cambia de un paseo a otro }
  TOpcionesDePaseo = record
    // un enlace a una carpeta se sigue si lo de detras se lee, una vez cada sitio real (quien LEE);
    // sin ella no se cruza ninguno
    Cruza: Boolean;
    // la papelera por la que pasa, purgada
    Purga: Boolean;
    // cuantos niveles baja por debajo de la raiz (0 = todos), o ninguno
    Niveles: Integer;
    SoloLaRaiz: Boolean;
    // cada carpeta en la que entra, con su sello de antes de listarla
    AlEntrar: TCarpetaSellada;
    // la que no se recorre
    Omite: TOmiteAlCopiar;
    // ...y cada una de esas, en el orden del paseo (Omite se pregunta en cuanto llega la lista de la
    // madre, y por la red llegan en cualquier orden)
    AlOmitir: TVisitaRuta;
  end;
  { Una carpeta leida, en el orden del paseo; False: ya basta }
  TCarpetaLeida = reference to function(const ACarpeta: string;
    const AEntradas: TArray<TEntradaListada>): Boolean;

const
  // lo que un paseo por la red gasta como mucho en purgar papeleras: cada una son unos 40 ms, y 624
  // eran 25 s de cada listado (medido el 23-dic-2026). La que no toca, en el paseo siguiente
  PRESUPUESTO_DE_PURGA_MS = 2000;

{ EL paseo de quien LEE: ARaiz y lo de debajo, cada carpeta antes que las suyas y estas en el orden
  en que las da Windows. ASeguidos: los sitios reales ya vistos (la raiz, ya apuntada por quien
  llama). ARaizReal: su ruta real, o '' si no hay vaults que comparar. Una carpeta que no se deja
  listar se apunta (CarpetasSaltadas) y se sigue con las demas.
  Dos ordenes: que se hace con las de debajo de una se decide en cuanto llega su lista (Decide), para
  pedirlas cuanto antes; lo leido se entrega en el del paseo (Entra). Lo que depende de lo visto antes
  - un enlace: cada sitio real una vez - espera a su turno. }
procedure Pasea(const ARaiz, ARaizReal: string; const AOpciones: TOpcionesDePaseo;
  ASeguidos: TEnlacesSeguidos; const ALeida: TCarpetaLeida);
type
  THija = record
    E: TEntradaListada;
    Omitida: Boolean;       // no se entra: se dice a su turno (AlOmitir)
    Pedida: TCarpetaPedida; // nil: se juzga entera a su turno
  end;
var
  Lector: TLectorDeCarpetas;
  // las de debajo en las que se entra, de cada carpeta ya decidida y no entregada
  Decididas: TDictionary<TCarpetaPedida, TArray<THija>>;
  Basta: Boolean;
  Purgando: TStopwatch;

  // Un vault alcanzado por un camino que no lo nombra (detras de un enlace que se sigue) no se
  // recorre: delphi_list ensenaba sus notas (revisor del paisaje de la 1.27, medido). El que el
  // texto nombra lo cuenta como oculto quien llama, por InVault
  function EnUnVaultSinNombrarlo(const ARuta, AReal: string): Boolean;
  begin
    Result := (AReal <> '') and not InVault(ARuta) and InVault(IncludeTrailingPathDelimiter(AReal));
  end;

  function SeOmite(const ARuta: string): Boolean;
  begin
    Result := Assigned(AOpciones.Omite) and AOpciones.Omite(ARuta);
  end;

  procedure Omitida(const ARuta: string);
  begin
    if Assigned(AOpciones.AlOmitir) then
      AOpciones.AlOmitir(ARuta);
  end;

  // la ruta real de una carpeta que no es un enlace es la de su madre y su nombre, sin preguntar
  function RealDeLlana(const E: TEntradaListada; const ARealDeSuMadre: string): string;
  begin
    Result := (if ARealDeSuMadre = '' then '' else TPath.Combine(ARealDeSuMadre, E.Nombre, False));
  end;

  { La papelera se purga al pasar, aunque no se entre en ella. AEnlace: ya se admitio leer lo de detras }
  procedure PurgaSiToca(const E: TEntradaListada; AEnlaceAdmitido: Boolean);
  begin
    if not AOpciones.Purga or not EsNombreDePapelera(E.Nombre) then
      Exit;
    if not EsRutaLocal(E.Ruta) then
      if PurgadaHoy(E.Ruta) or (Purgando.ElapsedMilliseconds > PRESUPUESTO_DE_PURGA_MS) then
        Exit;
    Purgando.Start;
    try
      if AEnlaceAdmitido or not EsEnlace(E.Ruta) then
        PurgaAlPasar(E.Ruta);
    finally
      Purgando.Stop;
    end;
  end;

  { Que se hace con cada carpeta de debajo de una que acaba de llegar; las llanas se piden ya }
  procedure Decide(APedida: TCarpetaPedida);
  begin
    var Hijas: TArray<THija> := [];
    if (APedida.Fallo = '') and not APedida.EraEnlace and not AOpciones.SoloLaRaiz and
       ((AOpciones.Niveles = 0) or (APedida.Nivel < AOpciones.Niveles)) then
      for var E in APedida.Entradas do
        if E.EsCarpeta then
        try
          var H := Default(THija);
          H.E := E;
          if not E.EsPuntoDeReparse then
          begin
            var Real := RealDeLlana(E, APedida.Real);
            if EnUnVaultSinNombrarlo(E.Ruta, Real) then
              Continue;
            PurgaSiToca(E, False);
            H.Omitida := SeOmite(E.Ruta);
            if not H.Omitida then
              H.Pedida := Lector.Pide(E.Ruta, Real, APedida.Nivel + 1);
          end;
          Hijas := Hijas + [H];
        except
          // una que no se deja juzgar no esconde a las demas; y se decide siempre: quien espera a
          // APedida la espera en Decididas
        end;
    Decididas.Add(APedida, Hijas);
  end;

  procedure Entra(APedida: TCarpetaPedida); forward;

  { Un punto de reparse, o una carpeta que era llana en el listado y ya no lo es }
  procedure EntraASuTurno(const E: TEntradaListada; const ARealDeSuMadre: string; ANivel: Integer);
  begin
    var Enlace := EsEnlace(E.Ruta);
    if Enlace and not (AOpciones.Cruza and ASeguidos.Sigue(E.Ruta)) then
      Exit; // lo de detras no se lee, o un ciclo de enlaces
    var Real := RealDeLlana(E, ARealDeSuMadre);
    if Enlace and (Real <> '') then
      Real := RealPath(E.Ruta);
    if EnUnVaultSinNombrarlo(E.Ruta, Real) then
      Exit;
    PurgaSiToca(E, True);
    if SeOmite(E.Ruta) then
    begin
      Omitida(E.Ruta);
      Exit;
    end;
    Entra(Lector.Pide(E.Ruta, Real, ANivel, True));
  end;

  procedure Entra(APedida: TCarpetaPedida);
  var
    Hijas: TArray<THija>;
  begin
    // mientras llega la que toca, se decide lo que vaya llegando
    while not Decididas.TryGetValue(APedida, Hijas) do
      Decide(Lector.Leida(APedida));
    Decididas.Remove(APedida);
    if APedida.EraEnlace then
      Exit; // no se listo: a su turno (EntraASuTurno)
    if Assigned(AOpciones.AlEntrar) then
      AOpciones.AlEntrar(APedida.Ruta, APedida.Sello);
    if APedida.Fallo <> '' then
    begin
      // ni sus ficheros ni sus hijas, y se apunta con su negativa
      ApuntaCarpetaSaltada(APedida.Fallo, APedida.Ruta,
        EsMsg(APedida.Fallo, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT));
      Exit;
    end;
    var Entradas := APedida.Entradas;
    APedida.Entradas := nil;
    if not ALeida(APedida.Ruta, Entradas) then
      Basta := True;
    for var H in Hijas do
    begin
      if Basta then
        Exit;
      try
        if H.Omitida then
        begin
          Omitida(H.E.Ruta);
          Continue;
        end;
        if H.Pedida <> nil then
          Entra(H.Pedida);
        if (H.Pedida = nil) or H.Pedida.EraEnlace then
          EntraASuTurno(H.E, APedida.Real, APedida.Nivel + 1);
      except
        // una que no se deja juzgar no esconde a las demas
      end;
    end;
  end;

begin
  Basta := False;
  Purgando := TStopwatch.Create;
  Decididas := nil;
  Lector := TLectorDeCarpetas.Create(ARaiz, Assigned(AOpciones.AlEntrar));
  try
    Decididas := TDictionary<TCarpetaPedida, TArray<THija>>.Create;
    Entra(Lector.Pide(ARaiz, ARaizReal, 0, True));
  finally
    Decididas.Free;
    Lector.Free;
  end;
end;

type
  { Los ficheros que un paseo (Pasea) va dejando, por sus mascaras: WalkFiles }
  TRecogedor = class
  private
    // Cada fichero UNA vez: dos mascaras que se solapan ("*;*.pas") o la
    // pasada de la papelera (mascara + '-*', que "*" ya cubre) lo contaban dos
    // veces - total 7 para 3 ficheros (quinta revision). Acc guarda el orden
    // del paseo; esto solo responde "ya esta", en O(1): un arbol como el NDK
    // tiene decenas de miles de ficheros.
    Unicos: TDictionary<string, Boolean>;
    procedure Anade(const F: string);
    function CasaConMascara(const ANombre, AMascara: string): Boolean;
    procedure CompruebaMascara(const AMascara: string);
  public
    Mascaras: TArray<string>;
    ConPapelera, EnlacesFuera: Boolean;
    Acc: TStringList;
    constructor Create;
    destructor Destroy; override;
    { Los de la carpeta D, de su lista. True siempre: el paseo sigue }
    function Recoge(const D: string; const AEntradas: TArray<TEntradaListada>): Boolean;
  end;

constructor TRecogedor.Create;
begin
  inherited Create;
  Acc := TStringList.Create;
  Unicos := TDictionary<string, Boolean>.Create;
end;

destructor TRecogedor.Destroy;
begin
  Unicos.Free;
  Acc.Free;
  inherited;
end;

// por la ruta EXACTA, como la da el disco: el mismo fichero llega escrito igual por las dos
// mascaras. Con su clave (sin mayusculas), en una carpeta que las distingue B.pas tapaba a
// b.pas, un enlace a fuera, y la puerta del build no lo juzgaba (H2 de la ronda de revisores
// de la 1.35, medido)
procedure TRecogedor.Anade(const F: string);
begin
  if not Unicos.ContainsKey(F) then
  begin
    Unicos.Add(F, True);
    Acc.Add(F);
  end;
end;

// si Nombre casa con Mascara como lo decide GetFiles: EL juez de la RTL, publico
// (TPath.MatchesPattern: la de GetFiles, DoMatchesPattern, con una pregunta mas, el
// nombre; ya la preguntan FileOps, FormRender y BuildRunner); se reescribia a mano
// (revisor del paisaje de la 1.35)
function TRecogedor.CasaConMascara(const ANombre, AMascara: string): Boolean;
begin
  try
    Result := TPath.MatchesPattern(ANombre, AMascara, False);
  except
    // un nombre con caracteres que la publica no admite (HasValidFileNameChars:
    // #1-#31, "<>|...): ESE no casa. Lanzaba, y el except del recorrido tiraba los
    // ficheros de la carpeta entera; GetFiles, que usa la privada sin esa pregunta
    // (DoMatchesPattern, leido en la RTL 37.0), si los listaba (revisor de la 1.35)
    Result := False;
  end;
end;

// la mascara que GetFiles aceptaba (CheckGetFilesParameters): con otra lanzaba, y se
// saltaban los ficheros de esa carpeta
procedure TRecogedor.CompruebaMascara(const AMascara: string);
begin
  if not EsMascaraValida(AMascara) then
    raise EInOutError.Create(AMascara);
end;

// los ficheros de D, de su lista: por cada mascara, en su orden. Antes, un GetFiles por mascara y
// otro GetDirectories (una comprobacion de la carpeta y un listado entero cada uno) y una pregunta
// por entrada: sobre un NAS, 26,7 peticiones por carpeta (R1 de la 1.35)
function TRecogedor.Recoge(const D: string; const AEntradas: TArray<TEntradaListada>): Boolean;
var
  E: TEntradaListada;
begin
  Result := True;
  try
    // Un enlace de fichero se sigue solo si lo de detras se puede LEER: EnlaceLegible, la regla del
    // copiador. Un junction a cualquier sitio ensenaba, buscaba y empaquetaba lo que la puerta de
    // lectura no deja leer (auditoria 25-sep-2026).
    for var Mascara in Mascaras do
    begin
      CompruebaMascara(Mascara);
      for E in AEntradas do
        // EnlacesFuera: la puerta del build quiere VER un fichero que
        // es un enlace cuyo destino sale (dcc lo seguiria), no saltarlo como
        // el copiador; lo juzga quien llama (ReadPathDenied). V3 de la 1.23
        if not E.EsCarpeta and CasaConMascara(E.Nombre, Mascara) and
          (not E.EsEnlace or EnlaceLegible(E.Ruta) or EnlacesFuera) then
          Anade(E.Ruta);
    end;
  except
    // una mascara que no vale: sin los ficheros de aqui; las hijas, si
  end;
  // Dentro de la papelera cada copia lleva el sello de hora DETRAS de la
  // extension ("UFicha.pas-215825250"), asi que la mascara "*.pas" no casa
  // con ella. Resultado medido el 2026-09-20: includetrash=true ensenaba
  // las copias de seguridad -que SI conservan su nombre- y escondia justo
  // lo BORRADO, que es lo unico que ese flag promete. La mascara se abre
  // solo aqui y solo cuando lo piden: los demas que llaman no se enteran.
  if ConPapelera and EnPapelera(D) then
  try
    for var Mascara in Mascaras do
    begin
      CompruebaMascara(MascaraDeCopias(Mascara));
      for E in AEntradas do
        if not E.EsCarpeta and CasaConMascara(E.Nombre, MascaraDeCopias(Mascara)) and
          not EsMarcaDeDueno(E.Ruta) and (not E.EsEnlace or EnlaceLegible(E.Ruta)) then
          Anade(E.Ruta);
    end;
  except
    // idem
  end;
end;

{ Recursive file walk that TOLERATES unreadable subdirectories. Delphi's
  TDirectory.GetFiles(soAllDirectories) aborts the WHOLE enumeration on the
  first failure - measured on the Android NDK, whose deep paths exceed the
  classic limit and killed an entire delphi_list. One bad folder must never
  hide the rest of the tree - but it is SAID (CarpetasSaltadas, W18 de la 1.35). }
function WalkFiles(const ADir: string; const AMasks: TArray<string>;
  AConPapelera, ARecursivo: Boolean; const AAlEntrar: TCarpetaSellada;
  AIncluyeEnlacesFuera: Boolean; const AOmite: TOmiteAlCopiar): TArray<string>;
var
  // los enlaces ya seguidos, por su ruta REAL: corta ciclos (TEnlacesSeguidos; V82:
  // ss y la eszett son dos carpetas para NTFS)
  Seguidos: TEnlacesSeguidos;
  Recogidos: TRecogedor;
begin
  if ReadPathDenied(ADir) <> '' then
    Exit(nil);
  // la ruta real de la raiz del paseo, una vez y solo si hay vaults que comparar; si
  // no se puede saber, no se recorre (sin ella no se distingue un vault alcanzado por
  // un enlace; WalkFiles nunca lanzaba: revisor de correccion de la 1.35)
  var RaizReal := '';
  if HayVaults then
    try
      RaizReal := RealPath(ADir);
    except
      Exit(nil);
    end;
  Seguidos := TEnlacesSeguidos.Create;
  Recogidos := TRecogedor.Create;
  try
    Recogidos.Mascaras := AMasks;
    Recogidos.ConPapelera := AConPapelera;
    Recogidos.EnlacesFuera := AIncluyeEnlacesFuera;
    Seguidos.Apunta(ADir);
    var O := Default(TOpcionesDePaseo);
    O.Cruza := True;
    O.Purga := True;
    O.SoloLaRaiz := not ARecursivo; // (el renderizador solo indexa hermanos)
    O.AlEntrar := AAlEntrar;
    O.Omite := AOmite;
    Pasea(ADir, RaizReal, O, Seguidos, Recogidos.Recoge);
    Result := Recogidos.Acc.ToStringArray;
  finally
    Recogidos.Free;
    Seguidos.Free;
  end;
end;

function WalkFiles(const ADir, AMask: string;
  AConPapelera: Boolean): TArray<string>;
begin
  Result := WalkFiles(ADir, [AMask], AConPapelera);
end;

{ LAS CARPETAS QUE NO SON CODIGO, en UN solo sitio.

  Estaban escritas dos veces, identicas, en las dos funciones de aqui abajo:
  el mismo olor que todo lo demas de este repo una talla mas pequena. Anadir
  una carpeta nueva obligaba a acordarse de las dos, y la que se olvidase
  haria que delphi_list la ocultase y delphi_search la ensenase (o al reves).

  Y no son una lista, porque no se tratan igual:

    ARTEFACTO  se salta SIEMPRE. Compilacion, historicos del IDE...
    TEMPORAL   tambien SIEMPRE: los temporales del servidor cuando caen
               dentro de un workspace (una captura que el agente tiene que
               poder bajarse con delphi_fetch). De un temporal no se
               restaura nada, asi que ni con includeTrash tiene sentido
               ensenarlo. Va APARTE de los artefactos porque quien lee el
               recuento tiene que saber cual de los dos es: la nota lo
               llamaba carpeta de compilacion (26-sep-2026).
    PAPELERA   se salta salvo que te lo pidan (includeTrash=true), porque de
               ahi SI se restaura.

  Los nombres de la temporal y de la papelera los ponen sus nombradores
  (TempFolderName y TrashFolderName, Lsp.Casa) y SkipReason compone con
  ellos. Eran literales aqui, que test_round44 (T6c, T6f) comparaba con los
  nombradores, y la papelera llevaba al lado otro nombre: las copias de una
  tool que no es del servidor, escondidas como papelera sin serlo para nadie
  mas (forma 9 de la 1.26). }
const
  // __pycache__ es compilado (el de Python): el modo ficheros de delphi_list
  // lo ensenaba entero con pattern=* y solo el modo dirs lo escondia
  // (en vivo, 6-oct-2026)
  // (las copias muertas del IDE por sus nombres, los de Lsp.Guard)
  // (las de cada PLATAFORMA, la salida del IDE por defecto ($(Platform)\$(Config)),
  // salen de su lista en SkipReason: aqui solo estaban Win32 y Win64, y
  // Linux64\Prod se recorria como fuente; F1-5 de la 1.29. Medido: ni en D: ni
  // en los Samples del IDE hay una carpeta de fuentes con nombre de plataforma)
  CARPETAS_ARTEFACTO: array [0 .. 5] of string = (
    '\' + CARPETA_HISTORIA_DEL_IDE + '\', '\' + CARPETA_RECUPERACION_DEL_IDE + '\',
    '\debug\', '\release\', '\dcu\', '\__pycache__\');

{ Saltar y el motivo de saltar son UNA decision: la toma SkipReason. }
function SkipIdeArtifacts(const APath: string; AAllowTrash: Boolean): Boolean;
begin
  Result := SkipReason(APath, AAllowTrash) <> '';
end;

function SkipIdeArtifacts(const APath: string): Boolean;
begin
  Result := SkipIdeArtifacts(APath, False);
end;

function RelToRoot(const AFull, ARoot: string): string;
var
  R, Trozo: string;
begin
  R := IncludeTrailingPathDelimiter(ARoot);
  // "dentro de" por EL juez de rutas (Lsp.Rutas, el del disco): con
  // .ToLower.StartsWith un P<Kelvin> se daba por la raiz Pk, que es otra
  // carpeta (V81 de la 1.23.1, medido)
  if (ARoot <> '') and TrozoBajo(ARoot, AFull, Trozo) and (Length(AFull) >= Length(R)) then
    Result := '\' + Trozo
  else
    Result := AFull;
end;

function SkipBajoLaRaiz(const APath, ARaiz: string; AAllowTrash: Boolean): Boolean;
begin
  Result := SkipIdeArtifacts(RelToRoot(APath, ARaiz), AAllowTrash);
end;

function WalkBajoLaRaiz(const ARaiz: string; const AMasks: TArray<string>;
  const AAlEntrar: TCarpetaSellada; const AOmiteAdemas: TOmiteAlCopiar; const AAlOmitir: TVisitaRuta): TArray<string>;
var
  Raiz: string;
begin
  Raiz := ARaiz;
  // la carpeta con su barra: SkipReason busca SEGMENTOS ('\win64\'), y sin
  // ella el ultimo no lo es
  Result := WalkFiles(ARaiz, AMasks, False, True, AAlEntrar, False,
    function(const ACarpeta: string): Boolean
    begin
      Result := SkipBajoLaRaiz(IncludeTrailingPathDelimiter(ACarpeta), Raiz) or
        (Assigned(AOmiteAdemas) and AOmiteAdemas(ACarpeta));
      if Result and Assigned(AAlOmitir) then
        AAlOmitir(ACarpeta);
    end);
end;

function SkipReason(const APath: string; AAllowTrash: Boolean): string;
var
  B, Low: string;
begin
  Result := '';
  // las carpetas por su nombre, con la clave del disco en los dos lados
  // (ClaveDeRuta): con .ToLower y el turco, \WIN32\ no era Win32 (V105)
  Low := ClaveDeRuta(APath);
  if Low.Contains(ClaveDeRuta('\' + NOMBRE_DE_GIT + '\')) then
    Exit(SKIP_GIT);
  if Low.Contains(ClaveDeRuta('\' + TempFolderName + '\')) then
    Exit(SKIP_TEMP);
  for B in CARPETAS_ARTEFACTO do
    if Low.Contains(ClaveDeRuta(B)) then
      Exit(SKIP_ARTIFACTS);
  for B in PlataformasConocidas do
    if Low.Contains(ClaveDeRuta('\' + B + '\')) then
      Exit(SKIP_ARTIFACTS);
  if not AAllowTrash and Low.Contains(ClaveDeRuta('\' + TrashFolderName + '\')) then
    Exit(SKIP_TRASH);
end;

{ THiddenCount }

procedure THiddenCount.Add(const AReason, ACarpeta: string);
begin
  if AReason = SKIP_ARTIFACTS then
  begin
    Inc(Artifacts);
    if (ACarpeta <> '') and (Length(CarpetasDeArtefactos) < 3) then
    begin
      var Dir := ACarpeta;
      for var C in CarpetasDeArtefactos do
        if SameFileName(C, Dir) then
          Exit;
      CarpetasDeArtefactos := CarpetasDeArtefactos + [Dir];
    end;
  end
  else if AReason = SKIP_TEMP then
    Inc(Temp)
  else if AReason = SKIP_GIT then
    Inc(Git)
  else if AReason = SKIP_TRASH then
    Inc(Trash)
  else if AReason = SKIP_FOLDERS then
    Inc(Folders)
  else if AReason = SKIP_VAULT then
    Inc(Vault)
  else
    // Un motivo nuevo en SkipReason sin su cajon aqui se perderia de la
    // cuenta en silencio: mejor que se vea en la primera bateria.
    raise Exception.Create(MsgFmt(SE_LSP_THIDDENCOUNT_MOTIVO_SIN_CAJON_FMT, [AReason]));
end;

function THiddenCount.Total: Integer;
begin
  Result := Artifacts + Temp + Git + Trash + Folders + Vault;
end;

procedure THiddenCount.Report(AObj: TJSONObject);
var
  Partes: TArray<string>;

  procedure Motivo(ACuantos: Integer; const ACampo, AFmt: string);
  begin
    if ACuantos = 0 then
      Exit;
    AObj.AddPair(ACampo, TJSONNumber.Create(ACuantos));
    Partes := Partes + [Format(AFmt, [ACuantos])];
  end;

begin
  if Total = 0 then
    Exit;
  AObj.AddPair('hidden', TJSONNumber.Create(Total));
  Motivo(Artifacts, 'hiddenBuildArtifacts', MsgText(SN_HIDDEN_ARTIFACTS_FMT));
  // ...y cuales: la carpeta que hay que pasar como root, dicha (A10). Con su
  // unidad virtual AQUI, donde se compone: delphi_search es de TOOLS_ECO y el
  // filtro de salida no la toca, y salia la letra REAL del disco (D6 de la
  // 1.29.3, 16-nov). delphi_list pasa ademas por el filtro: enmascarar dos
  // veces no cambia nada (srvd: lleva una letra delante de la d y el barrido
  // no la toma por unidad)
  if (Artifacts > 0) and (Length(CarpetasDeArtefactos) > 0) then
  begin
    var Vistas: TArray<string> := nil;
    for var C in CarpetasDeArtefactos do
      Vistas := Vistas + [MaskDriveText('', C)];
    Partes[High(Partes)] := Partes[High(Partes)] +
      MsgFmt(SF_HIDDEN_ARTIFACTS_EN_FMT, [string.Join(', ', Vistas)]);
  end;
  Motivo(Temp, 'hiddenServerTemp', MsgText(SN_HIDDEN_TEMP_FMT));
  Motivo(Git, 'hiddenGitInternals', MsgText(SN_HIDDEN_GIT_FMT));
  Motivo(Trash, 'hiddenTrash', MsgText(SN_HIDDEN_TRASH_FMT));
  Motivo(Folders, 'hiddenToolFolders', MsgText(SN_HIDDEN_FOLDERS_FMT));
  Motivo(Vault, 'hiddenVault', MsgText(SN_HIDDEN_VAULT_FMT));
  // un solo motivo: su parte sola, que ya dice cuantas son y como verlas; la
  // cabecera LIST-012 repetia la cifra (fila 16 de la revision de mensajes, 1.29.4)
  if Length(Partes) = 1 then
    AObj.AddPair('note', Partes[0] + '.')
  else
    AObj.AddPair('note', MsgFmt(SN_HIDDEN_HEAD_FMT, [Total]) + ' ' +
      string.Join('; ', Partes) + '.');
end;

{ Los fuentes, proyectos y grupos de un arbol, SIN cruzar un enlace (un
  junction dentro de lo movido no hace de lo de detras parte de la mudanza)
  y sin artefactos, papelera ni temporales. Un fichero suelto es el mismo. }
{ LOS ficheros bajo ARaiz que AAcepta admite, sin entrar en artefactos del
  IDE, papelera, temporales o .git (SkipIdeArtifacts). Para en ATope (0 = sin
  tope). Una carpeta que se salta por su NOMBRE de artefacto (Win32,
  Debug...) y tiene fuentes dentro va a ASaltadas, para decirlo: se saltaba en
  silencio (una vez cada una, aunque dos recorridos la vean). El recorredor de
  la mudanza y de fix-references (eran dos casi iguales, revision 26-sep).
  ANiveles: cuantos niveles baja por debajo de ARaiz (0 = todos; la banda de
  quien referencia, NIVELES_BAJO_EL_COMUN). AEnlaces: con ceNoCruza (quien
  escribe) no cruza un enlace, tampoco si ARaiz lo es: lo de detras de un
  junction no se recorre ni se reescribe. Con ceSiSeLee (quien solo lee) lo
  cruza si lo de detras se lee (EnlaceLegible), y cada destino REAL una vez:
  la raiz y los enlaces cruzados se apuntan por su ruta real (como WalkFiles),
  y un enlace que vuelve a uno de ellos - un ciclo - no se recorre. }
function FicherosBajo(const ARaiz: string; const AAcepta: TFunc<string, Boolean>;
  ATope: Integer; var ASaltadas: TArray<string>; ANiveles: Integer;
  AEnlaces: TCruceDeEnlaces): TArray<string>;
var
  Acc, Saltables, Saltadas: TArray<string>;
  // con ceSiSeLee: la raiz y los enlaces ya cruzados, por su ruta REAL (EL de
  // WalkFiles, Lsp.Guard.TEnlacesSeguidos; aqui habia una copia, J4 de la 1.33)
  Seguidos: TEnlacesSeguidos;

  // un enlace se cruza solo si quien recorre LEE, lo de detras se lee y no se
  // cruzo ya (Seguidos)
  function CruzaEnlace(const P: string): Boolean;
  begin
    Result := (AEnlaces = ceSiSeLee) and Seguidos.Sigue(P);
  end;

  { Las de ASaltables con un .pas dentro, en su orden: una carpeta de compilacion con fuentes se dice }
  function ConFuentes(const ASaltables: TArray<string>): TArray<string>;
  begin
    Result := [];
    if Length(ASaltables) = 0 then
      Exit;
    var Lector := TLectorDeCarpetas.Create(ARaiz);
    try
      var Pedidas: TArray<TCarpetaPedida> := [];
      for var C in ASaltables do
        Pedidas := Pedidas + [Lector.Pide(C, '', 0)];
      for var P in Pedidas do
        Lector.Leida(P); // una lectura por cada una, lleguen en el orden que lleguen
      for var P in Pedidas do
      begin
        for var E in P.Entradas do
          if not E.EsCarpeta and TieneExtension(E.Ruta, ['.pas']) then
          begin
            Result := Result + [P.Ruta];
            Break;
          end;
      end;
    finally
      Lector.Free;
    end;
  end;

begin
  Acc := [];
  Saltables := [];
  Seguidos := TEnlacesSeguidos.Create;
  try
    if not EsEnlace(ARaiz) or CruzaEnlace(ARaiz) then
      if TFile.Exists(ARaiz) then
      begin
        if AAcepta(ARaiz) then
          Acc := [ARaiz];
      end
      else if TDirectory.Exists(ARaiz) then
      begin
        // la raiz, por su ruta real: un enlace de debajo que vuelve a ella es un
        // ciclo (si ARaiz es un enlace, CruzaEnlace ya la apunto)
        if AEnlaces = ceSiSeLee then
          Seguidos.Apunta(ARaiz);
        var O := Default(TOpcionesDePaseo);
        O.Cruza := AEnlaces = ceSiSeLee;
        O.Niveles := ANiveles;
        O.Omite :=
          function(const ACarpeta: string): Boolean
          begin
            Result := SkipIdeArtifacts('\' + TPath.GetFileName(ACarpeta) + '\');
          end;
        O.AlOmitir :=
          procedure(const ACarpeta: string)
          begin
            if SkipReason('\' + TPath.GetFileName(ACarpeta) + '\', False) = SKIP_ARTIFACTS then
              Saltables := Saltables + [ACarpeta];
          end;
        Pasea(ARaiz, (if HayVaults then RealPath(ARaiz) else ''), O, Seguidos,
          function(const ACarpeta: string; const AEntradas: TArray<TEntradaListada>): Boolean
          begin
            // AAcepta (el nombre) antes que nada: por SMB eran 8.152 preguntas en N:\ para 2.372
            for var E in AEntradas do
              if not E.EsCarpeta and ((ATope = 0) or (Length(Acc) < ATope)) and AAcepta(E.Ruta) and
                 (not E.EsEnlace or ((AEnlaces = ceSiSeLee) and Seguidos.Sigue(E.Ruta))) then
                Acc := Acc + [E.Ruta];
            Result := (ATope = 0) or (Length(Acc) < ATope);
          end);
      end;
  finally
    Seguidos.Free;
  end;
  Saltadas := ConFuentes(Saltables);
  Result := Acc;
  for var S in Saltadas do
    if not RutaEnLista(S, ASaltadas) then
      ASaltadas := ASaltadas + [S];
end;

initialization
  LectoresPara :=
    function(ALugar: string): Integer
    begin
      Result := (if EsRutaLocal(ALugar) then 0 else LECTORES_EN_RED);
    end;

end.
