unit Lsp.Rutas;

{ LAS RUTAS CANONICAS: la forma con la que el servidor compara un sitio con
  otro. LongCanonical deshace los alias 8.3, RealPath sigue junctions y
  symlinks hasta el destino de verdad, FormaLarga es la forma de COMPARAR y
  EnLugar es EL comparador de "esta en ese sitio".

  Salen de Lsp.Guard el 8-oct-2026 (la 1.18.0, la version de la limpieza),
  movidas sin cambiar una linea. El grafo de dependencias de Guard dijo que
  estas siete piezas no usan nada de la jaula y que las usan la jaula, el
  lector del settings.ini y la casa del servidor: debajo de los tres,
  ninguno tiene que pasar por Guard para canonicalizar. No usa ninguna
  unidad del servidor salvo Lsp.NetDrives (las formas de una raiz).

  Y los predicados de la FORMA de una ruta, que tampoco usan nada de la
  jaula: EsRutaAbsoluta (la ruta completa), EsUnc y EsPrefijoDeDispositivo.
  Llegan de Lsp.Guard el mismo dia, sin cambiar una linea: la segunda de
  las cuatro mudanzas que sacan de Guard la mascara de unidades. }

interface

uses
  System.Classes;

{ The SAME directory can be named more than one way, and a guard that matches a
  path segment literally is blind to every alias. NTFS keeps an 8.3 short name
  for each entry ("__delphi-patch" also answers to "__DELP~1"), and it resolves
  to the identical folder - so a path through "__DELP~1" walked straight past
  the trash guard and reopened writing into the recoverable copies (measured
  2026-08-25).

  This expands the longest existing prefix of a path back to its real names
  before any segment guard looks at it. It cannot blanket-reject "~": the
  server's own scratch and home paths legitimately contain one (ABCDEF~1).
  Siempre con barras de Windows: quien la usa no las vuelve a cambiar. }
function LongCanonical(const APath: string): string;
{ APath (completa) con la grafia que el DISCO da a cada tramo que no es ASCII: el
  nombre que devuelve FindFirstFile de ese tramo (el juez del nombre es el sistema
  de ficheros). DelphiLSP compara las rutas plegando solo ASCII y se queda con la
  grafia de la PRIMERA vez que se le nombra un proyecto: el mismo fichero nombrado
  despues con una letra no ASCII en otra caja (una enye y su mayuscula) era otro
  documento, fuera de su proyecto, y delphi_diagnostics contestaba 0 errores de un
  fichero con un E2003 (P12 del revisor del paisaje de la 1.35, medido en la
  1.34.0). Un tramo ASCII se queda como viene (el motor lo pliega) y no se
  pregunta al disco: una ruta ASCII no cuesta nada. Desde el primer tramo que no
  existe, todo como viene. }
function GrafiaDelDisco(const APath: string): string;

{ LA ruta REAL: junctions y symlinks resueltos, nombres largos (la nota
  larga, en la implementacion). Publica para COMPARAR y reconocer - una
  clave de visitados que corta un ciclo de enlaces, un "esta dentro de" -,
  nunca para decidir un permiso por tu cuenta: eso es de las puertas. }
function RealPath(const APath: string): string;
{ LA clave de "es la misma entrada": la de su ruta REAL (RealPath, sin barra final, ClaveDeRuta).
  La de los visitados de los recorredores de enlaces y la de un remoto carpeta de git que ha de
  ser su repo; lanza si RealPath no la resuelve. Estaba escrita seis veces (ronda 5 de la 1.35) }
function ClaveDeRutaReal(const APath: string): string;
{ La ruta real de un LUGAR declarado con el que compara una lista NEGRA (un
  lugar protegido, un sitio que avisa): RealPath, o su texto si RealPath no
  puede seguir un enlace de su camino (el prefijo \\?\ del fallo cerrado).
  Con ese prefijo el lugar no casaria con nada y la lista dejaria de negar;
  con el texto niega lo que negaba (V4 de la 1.23). Una lista BLANCA usa
  RealPath: lo que no se resuelve no entra. }
function RealDeLugar(const ALugar: string): string;

{ La forma con la que se COMPARA un sitio con otro: la canonica LARGA, con
  separador final. Una raiz declarada con nombres cortos (ABCDEF~1) y una
  ruta que llega con OTROS nombres cortos (DELPHI~1\RESULT~1) son el mismo
  sitio, y por el texto no casaban: la jaula decia "fuera" de una carpeta
  suya (28-sep, medido). Todas las comparaciones de sitio la usan A LA VEZ -
  contencion (PathDenied), identidad (RootItselfDenied), confinamiento,
  referencias, el vault, los lugares protegidos, lo protegido de la purga -:
  si solo la usase una, un sitio por su alias 8.3 seria "dentro" para una y
  "otro" para la de al lado, y se podria borrar (el incidente de las dos
  formas del CLAUDE.md; la sexta revision lo midio con la raiz de OTRO
  workspace, un ReadOnlyPaths, una referencia y el vault). La separacion
  final se conserva: quitarla antes convertia "D:\" en "D:", la carpeta
  actual. }
function FormaLarga(const APath: string): string;

{ APath ES ALugar o esta DENTRO, los dos en la forma larga: EL comparador
  de "esta en ese sitio". Un lugar vacio no contiene nada. Como RealPath,
  para COMPARAR, nunca para decidir un permiso por tu cuenta: con
  AResuelveAlias=False compara el texto tal cual (ni ..\ ni alias 8.3), y
  eso solo vale con dos rutas que ya llegan en la misma forma. }
function EnLugar(const APath, ALugar: string;
  AResuelveAlias: Boolean = True): Boolean;

{ La comparacion de rutas tal como la hace el SISTEMA DE FICHEROS: ordinal
  (CompareStringOrdinal con IgnoreCase), la de NTFS y la de SameFileName de la
  RTL (su fuente: AnsiCompareFileName con CheckVolumeCase=False). StartsText,
  SameText y MatchText pliegan con el LOCALE del usuario (lingueistica): dan por
  IGUALES dos nombres que NTFS trata como entradas DISTINTAS -la eszett y "ss",
  las tres grafias de la "dz"- y por ahi se leia y se escribia fuera de la jaula
  (H1, medido contra r1222ci). La IGUALDAD de dos rutas es SameFileName; "esta
  dentro de AContenedor o es el", RutaDentroDe; contra una LISTA, RutaEnLista.
  Solo yerran hacia "fuera" / "distintas": niegan de mas, nunca de menos.
  RutaDentroDe: un tramo del contenedor que en ARuta solo difiere en
  MAYUSCULAS es OTRA carpeta si la que lo contiene las distingue
  (CarpetaDistingueMayusculas): fuera (W3a de la 1.35). }
function RutaDentroDe(const AContenedor, ARuta: string): Boolean;

{ La carpeta ADir distingue mayusculas (NTFS por carpeta: `fsutil file
  setCaseSensitiveInfo`, sin administrador en una carpeta propia, o las que
  crea WSL): lo contesta Windows (FileCaseSensitiveInfo). Medido el
  17-dic-2026 (sonda_csinfo.py): una carpeta normal da 0, una que distingue 1
  (y sus hijas nacen igual); por SMB no se puede preguntar (error 50) y un
  servidor Windows ni ABRE por SMB una carpeta que distingue (error 442): una
  ruta que no es local no distingue. La que no existe contesta por la
  existente mas honda de su camino (una carpeta nueva nace como su madre); una
  que no se deja abrir por otro motivo, distingue: fallo cerrado, hacia
  "fuera" como RutaDentroDe. Es MayusculasDeCarpeta <> mcNoDistingue. }
function CarpetaDistingueMayusculas(const ADir: string): Boolean;
type
  TMayusculasDeCarpeta = (mcNoDistingue, mcDistingue, mcNoSeSabe);
{ EL lector de lo que contesta Windows de ADir, en tres: no distingue, distingue
  (lo dice Windows) o no se sabe (no se deja abrir: un permiso que falta). Una vez
  por carpeta y llamada. CarpetaDistingueMayusculas es su proyeccion con fallo
  cerrado (la contencion: no se sabe = distingue); quien NIEGA por distinguir
  (W18 de la 1.35: la jaula y el enumerador) solo cuando Windows lo dice, para no
  dar esa causa a una carpeta sin permiso, que tiene la suya (GUARD-040). }
function MayusculasDeCarpeta(const ADir: string): TMayusculasDeCarpeta;
function RutaEnLista(const ARuta: string; const ALista: TArray<string>): Boolean;
{ ...y DONDE esta: el indice en ALista de la primera igual a ARuta, -1 si
  ninguna. El elector de un perfil o un SDK del IDE: la lista sale de
  TListaDeRutas y se elegia en ella con IndexText, el locale (C5 del cierre
  de la 1.26). }
function IndiceDeRuta(const ARuta: string; const ALista: TArray<string>): Integer;
{ Si dos rutas ESCRITAS (una entrada de un .dproj y la que nombra el agente)
  son la misma: iguales (SameFileName) o, las dos con su unidad y sin macros,
  iguales una vez que Windows las normaliza (TPath.GetFullPath: junta las
  barras repetidas y resuelve . y .., sin mirar el disco). Un agente que
  escribio "N:\\X" en un sitio y "N:\X" en otro no encontraba su entrada
  (CFG-022; Hermes, test completo de la 1.30.0, 29-nov-2026). Una relativa o
  con $(...) se compara como texto: su base es la del proyecto o del build. }
function MismaRutaEscrita(const A, B: string): Boolean;
{ Unas rutas recogidas en las de ARRIBA: la que esta dentro de otra de la
  lista (RutaDentroDe) no sale y suma a la cuenta de la que la recoge, ella
  y lo que ella ya recogia, llegue antes o despues. ACimas, en el orden en que
  cada una quedo arriba; ACuentas, cuantas recogio cada una. Lo que anuncia
  delphi_workspace en readableExtra: escrito alli a mano, una que llegaba
  despues de sus hijas ponia a cero la cuenta de OTRA y perdia las de ellas
  (VM, 28-nov-2026: Steema paso de "+3" a "+1" sin que la libreria
  cambiara, al salir de la lista una carpeta que es raiz). }
procedure RecogeEnLasDeArriba(const ARutas: TArray<string>; out ACimas: TArray<string>;
  out ACuentas: TArray<Integer>);
{ La extension de ARuta es una de AExts ('.pas'...), como NTFS compara dos
  nombres (RutaEnLista). Con MatchText, el locale, 'nota.pa' + U+02E2 era un
  .pas y 'x.dpr' + U+1D3C + 'j' un proyecto del IDE: 123 caracteres asi en
  las extensiones del servidor (medido el 2-nov-2026), todos de mas: NTFS no
  iguala ningun caracter que no sea ASCII a uno que lo sea, asi que SameText
  contra una extension ASCII dice lo mismo que el disco (forma 25 de la 1.26).
  AExts abierto (toma las listas fijas, SOURCE_EXTS...) y RutaEnLista no: con
  el suyo abierto, Lsp.Changeset:1208 (un ToStringArray dentro de un and)
  daba un access violation en el commit de un move, Win64 Release, medido con
  el mapa; con TArray<string>, como estaba, no. }
function TieneExtension(const ARuta: string; const AExts: array of string): Boolean;
const
  { el nombre de los metadatos de git en un arbol (su carpeta, o el fichero
    .git de un worktree o de un submodulo) }
  NOMBRE_DE_GIT = '.git';
{ ANombre (UNA entrada, sin su carpeta) es el de los metadatos de git, como
  compara NTFS (ClaveDeRuta). Se juzgaba de dos formas: SameText en la puerta
  de los metadatos y SameFileName (el locale, que iguala de mas) en la copia y
  en delphi_git (WHEN SEEN de F1 de la 1.29) }
function EsNombreDeGit(const ANombre: string): Boolean;
{ LA lista de rutas (o de nombres de fichero) ordenada y sin repetir como las
  compara NTFS: AnsiCompareFileName, el juez de SameFileName. Un TStringList
  compara con el locale (AnsiCompareText, lingueistica): ordenado y con su
  dupIgnore por defecto juntaba dos entradas que el disco separa -la eszett y
  "ss", un guion blando- y la segunda desaparecia: de compilesAgainst, de los
  perfiles y los SDK del IDE (medido el 2-nov-2026 en un proceso Delphi, tambien
  con CaseSensitive). Sin ordenar, su IndexOf compara con el mismo juez. }
type
  TListaDeRutas = class(TStringList)
  protected
    function CompareStrings(const S1, S2: string): Integer; override;
  end;
type
  TFormaDeRaiz = reference to function(const ARaiz: string): string;
{ Las carpetas del sistema y del usuario, como las contesta Windows: su API, nunca el
  entorno (WINDIR, ProgramFiles, USERPROFILE). Con un entorno recortado, un cliente
  stdio que no los pase, la entrada salia vacia y esa proteccion desaparecia en
  silencio. '' en lo que Windows no conteste. CarpetasDelSistema, Windows y los dos
  Archivos de programa, son tambien las unicas de una maquina que un contenedor sin
  capacidades puede leer (medido el 30-oct-2026, por sus DACL y abriendo: C:\,
  ProgramData, Users, D:\, la casa y N: no). }
function CarpetasDelSistema: TArray<string>;
function PerfilDelUsuario: string;
{ Una carpeta de datos del usuario: LOCALAPPDATA o APPDATA del entorno si es una ruta
  absoluta (el operador y las baterias la cambian a proposito), y si no la que dice
  Windows: vacia, ServerCacheDir quedaba relativa a la carpeta de quien lanza (V216). }
function DatosDelUsuario(const AVariable: string): string;
{ LA raiz MAS HONDA de ARaices que contiene ARuta, en la forma AForma con la
  que se compara; '' si ninguna. La mas larga y no la primera que casa: con
  raices anidadas el confinamiento dependia del ORDEN en que se declararon (V167
  de la 1.23.1). Si llega ARutaComoLlega, una raiz tambien la contiene por el
  texto con que se declaro: la pertenencia a la jaula va por las dos formas. Una
  decision de jaula tiene UN lector: estaba escrita a mano en tres sitios (V174). }
function RaizMasHonda(const ARaices: TArray<string>; const ARuta: string;
  const AForma: TFormaDeRaiz; const ARutaComoLlega: string = ''): string;
{ Lo que sigue a AContenedor en ARuta, sin la barra de delante ('' si ARuta
  es el propio AContenedor): True si ARuta es AContenedor o esta dentro, por
  EL juez (RutaDentroDe) y cortando el MISMO texto que juzgo. Las dos llegan
  en la misma forma: con la larga en un lado y la corta 8.3 en el otro, el
  juez y el corte hablan de sitios distintos (V106 de la 1.23.1, medido:
  MOVE-021 decia que una lib movida estaba en su carpeta, sin el \lib). Eran
  diecinueve cortes a mano por el largo de la carpeta. ATrozo no puede ser
  la variable de ARuta: un out se vacia antes de la llamada. }
function TrozoBajo(const AContenedor, ARuta: string; out ATrozo: string): Boolean;
{ ARuta llevada de ADesde a AHasta: AHasta y el trozo de ARuta bajo ADesde
  (TrozoBajo); '' si ARuta no esta en ADesde. Lo que se movio o se copio, a
  donde fue, y lo que llego, de donde venia. }
function RutaTrasladada(const ARuta, ADesde, AHasta: string): string;
{ LA CLAVE de una ruta en un diccionario o en un conjunto de "ya visto": dos
  rutas tienen la misma si y solo si el sistema de ficheros las da por la
  misma entrada (el juez de RutaDentroDe y SameFileName). Se compara EXACTA
  (un TDictionary; nunca un TStringList sin mayusculas, que vuelve a comparar
  con el locale). Medido el 27-oct-2026 contra 35 nombres (V82 de la 1.23.1):
  AnsiCompareText - el de un TStringList sin mayusculas, IndexText, MatchText -
  da por iguales 22 pares que NTFS separa (ss y la eszett, k y el signo
  Kelvin, Ae y la ae ligada): WalkFiles se saltaba en silencio la segunda de
  dos carpetas enlazadas asi, y CopiaArbol no la copiaba. LowerCase (solo
  ASCII) separa lo que NTFS junta (la ene y su mayuscula). Las mayusculas
  invariantes coinciden con el disco en los 35. }
function ClaveDeRuta(const ARuta: string): string;
{ La clave de "la linea ALinea de ESE fichero": la linea y la clave de su ruta
  ("17@D:\X\U.PAS"). La forma "a|b" es la de las marcas de parametros
  (ClaveDeParam). Estaba en el changeset, y a mano con '|' en la herencia y
  en el renombrado (B9 del revisor del paisaje de la 1.28). }
function ClaveDeLinea(const ARuta: string; ALinea: Integer): string;

{ AReal (una ruta REAL, RealPath) esta en alguno de ALugares, cada uno por
  SU ruta real: la comparacion de los lugares de las puertas (Lsp.Patch) y de
  la zona de biblioteca de la jaula (Lsp.Guard.JaulaDecide, que la juzgaba
  por el TEXTO: M1 de la 1.18.0). Estaba en Lsp.Patch, donde la jaula no la
  alcanza. Mismo aviso que RealPath: para comparar. AResuelveAlias, el de
  EnLugar: False con una AReal que ya llega real. }
function EnAlgunLugar(const AReal: string; const ALugares: TArray<string>;
  AResuelveAlias: Boolean = True): Boolean;
{ ...y su pregunta por UN lugar: AReal esta en ALugar por la ruta real del
  lugar, y un lugar de RED no se resuelve para una ruta LOCAL (B-10,
  LugarDeRedParaRutaLocal). La de quien recorre su lista a mano porque quiere
  saber CUAL (Lsp.Lugares) o con otra pregunta al lado; estaba escrita dos veces
  en la jaula (M3 del revisor del paisaje de la 1.35). }
function EnLugarReal(const AReal, ALugar: string; AResuelveAlias: Boolean = True): Boolean;

{ ARuta, en una letra LOCAL de esta sesion, no puede estar en ALugar si ese
  lugar es de RED: un UNC, o una letra que no es local (de red o que no
  esta). Se dice con la tabla de unidades (ClaseDeLetra), sin mirar el lugar
  en el disco: un recurso de red caido son 21 s por pregunta, y EnLugar y
  EnAlgunLugar lo preguntaban en cada escritura por cada vault (B-10; David,
  10-oct-2026: "una ruta local no puede estar en un vault de red"). }
function LugarDeRedParaRutaLocal(const ARuta, ALugar: string): Boolean;

{ LA regla de "ruta completa": <letra>:\ (o :/) o un UNC. "\x", "/x" y "C:x"
  NO lo son, y TPath.IsPathRooted si las da por buenas: se resolvian contra
  la unidad o la carpeta del PROCESO, que el agente no nombro. Toda tool que
  pregunte "me han dado una ruta completa?" pregunta esto. }
function EsRutaAbsoluta(const AValue: string): Boolean;

{ AValor, una ruta ESCRITA en un fichero (un .dproj, un .groupproj, un .rc,
  un form, un $I) o en un valor del IDE, resuelta como la resuelve Windows
  para un proceso cuya carpeta actual es ABase: la de quien la LEE - msbuild
  corre en la del .dproj (Lsp.BuildRunner), el motor en la de su fuente
  principal, el ayudante del render en la del form, Windows sigue un enlace
  relativo desde la suya (DestinoDeEnlace) -. Completa, tal cual (sin .. ni
  barras normales); relativa, desde ABase; "\x", en la raiz de la unidad de
  ABase; "X:y", desde ABase si X es su unidad. '' si no se resuelve: "X:y"
  de OTRA unidad (su carpeta actual es la del proceso que la lea, y no la
  nombra nadie), lo que no es completo sin una ABase completa (un valor del
  registro del IDE no tiene carpeta) o lo que GetFullPath no entiende. Quien
  juzga niega lo que no se resuelve; quien busca se lo salta.
  TPath.IsPathRooted da por completas "\x" y "X:y", y GetFullPath las
  resolvia contra el PROCESO del servidor: el juez de los literales del
  render miraba en una unidad lo que el ayudante lee en otra (A9 de la 1.23,
  medido por test_rutas_a_medias_1230). Era la tripleta IsPathRooted +
  Combine + GetFullPath, a mano en una docena de sitios, cuatro de ellos en la
  puerta del build (la puerta miraba en la unidad del proceso lo que msbuild
  lee en la del proyecto: A9b, medido).
  ACarpetaActual: la carpeta actual de quien lee cuando no es la del fichero
  que la escribe - dcc abre un $I relativo desde la carpeta del fuente, y
  "\x" o "X:y" desde la suya, la del .dproj; msbuild, un Import relativo
  desde la del fichero que lo escribe -. Vacia, ABase. }
function RutaDesde(const ABase, AValor: string; const ACarpetaActual: string = ''): string;

{ La carpeta bin de una instalacion del IDE, con o sin barra en ARaiz: la
  componian a mano doce sitios, tres formas (P25 del revisor). }
function BinDelIde(const ARaiz: string): string;

{ Una ruta A MEDIAS: "\x" (o "/x"), la raiz de la unidad ACTUAL de quien la
  lea, o "X:y", la carpeta actual de esa unidad. Ni completa ni relativa a
  una carpeta: TPath.IsPathRooted la da por completa. La regla de RutaDesde,
  y la de quien niega lo que escribe el agente (CFG-109) o la puerta del
  build que no la sabe resolver (otra unidad). }
function EsRutaAMedias(const AValor: string): Boolean;
{ ...y las dos juntas, lo que TPath.IsPathRooted da por "con raiz" (completa o a medias), SIN
  lanzar: IsPathRooted valida los caracteres y lanza con un '|' o unas comillas. Un estilo de
  Custom_Styles (Nombre|VCLSTYLE|fichero) tumbaba asi la nota de la mudanza con un MOVE-024 falso
  (revisor de correccion de la 1.35, medido). Quien pregunta "es relativa a una carpeta?" sobre
  texto de un documento o del agente pregunta esto. }
function EsRutaConRaiz(const AValor: string): Boolean;
{ Lo que hace WINDOWS con AValor ESCRITO, leido desde ABase (la carpeta de quien lo lee): su
  GetFullPathNameW, que colapsa los .. por el TEXTO sin mirar los caracteres, como abren un fichero
  dcc, el compilador de recursos y las tareas de msbuild; TPath.GetFullPath (RutaDesde) lanza antes
  con un '<', un '|' o unas comillas aunque un .. los anule, y la puerta del build daba lo que no
  entendia por "no es una ruta" (revisor de confinamiento de la 1.35, medido: x<y\..\..\fuera
  metio un fichero de fuera en el exe). Una relativa, desde ABase; "\x", en la unidad de ABase;
  "X:y" de otra unidad, '' (su carpeta actual no la nombra nadie). Lo que da puede no nombrar
  ningun fichero (NombraUnFichero). }
function RutaComoLaVeWindows(const ABase, AValor: string): string;
{ ...si ARuta (ya normalizada) puede ser el nombre de un fichero que se abre: ningun caracter que
  Windows no deja en un nombre (<>"|?* y los de control) y ':' solo en la unidad o en el ultimo
  tramo (un flujo, f.txt:s). Lo que no lo es no lo abre nadie: el Debugger_Launcher que escribe el
  IDE (/usr/bin/xterm -e "%debuggee%") se negaba como ruta no verificable, BUILD-051. AComodines: un
  '*' o un '?' valen (RutaDesde: un comodin se resuelve y quien juzga lo niega con su mensaje). }
function NombraUnFichero(const ARuta: string; AComodines: Boolean = False): Boolean;
{ ...y si lo que no puede ser un nombre esta SOLO en el ultimo tramo de ARuta (sus carpetas si lo son): un
  texto que acaba en algo que no es un fichero (el Debugger_Launcher del IDE, /usr/bin/xterm -e
  "%debuggee%"), que nadie abre. Con lo ilegal en una CARPETA no se sabe que abre quien lo lea (un
  x<y\..\..\fuera::$INDEX_ALLOCATION\, que NTFS abre como la carpeta): quien juzga falla cerrado (revisor
  de confinamiento de la ronda 4 de la 1.35). }
function SoloElUltimoTramoNoNombra(const ARuta: string): Boolean;


{ Un prefijo de DISPOSITIVO o de ruta extendida (\\?\, \\.\, tambien con
  barras normales): la entrada lo niega (GUARD-022) y nadie lo resuelve en
  el disco. Estaba escrito dos veces, y NormPath resolvia un \\?\UNC\ leido
  de un .dpr: SMB hacia ese host, 21 s (novena revision). }
function EsPrefijoDeDispositivo(const APath: string): Boolean;
{ ...y la ruta sin el: \\?\C:\x -> C:\x, \\?\UNC\host\x -> \\host\x (lo que
  devuelve GetFinalPathNameByHandle, y lo que un .dproj puede traer en un
  search path: dcc abre una carpeta por ese prefijo, medido el 21-oct-2026, y
  la puerta del build lo juzga sin el). Sin prefijo, tal cual; y uno que no
  lleva detras una unidad ni un UNC (\\?\GLOBALROOT\..., un volumen por su
  GUID), con el: no hay ruta que juzgar, y queda fuera de toda raiz. }
function SinPrefijoDeDispositivo(const APath: string): string;
{ ...y la inversa, el prefijo PUESTO: APath -> \\?\APath, el formato de ruta
  extendida (para una ruta larga, o para marcar un destino de dispositivo fuera
  de toda raiz). EL compositor del prefijo; su lector es SinPrefijoDeDispositivo.
  No normaliza APath: quien llama le da la ruta ya lista. }
function ConPrefijoDeDispositivo(const APath: string): string;

{ Un UNC de verdad (\\host\...), no un prefijo de dispositivo (\\?\, \\.\).
  Con cualquiera de las dos barras (//host/x tambien lo es: A40 de la 1.23,
  medido). LA pregunta de quien mira un UNC por su texto: estaba escrita en
  cuatro sitios (tercer revisor de la 1.8.2). }
function EsUnc(const APath: string): Boolean;

{ LA subida por carpetas: ARuta tal cual y cada carpeta de encima, hasta la
  raiz de su unidad o de su recurso (\\host\recurso), que tambien va. Las de
  encima son las de TPath.GetDirectoryName, que conoce las raices - la de un
  UNC tambien: ExtractFileDir subia de \\host\recurso a \\host -; con una barra
  final, la primera de encima es ARuta sin ella. Una ruta que no admite (un
  caracter que Windows no deja) acaba la lista. ATope > 0: como mucho ese
  numero de carpetas, la de partida incluida. Solo texto, no mira el disco:
  cada uno para donde su juez diga. Estaba a mano en once sitios, cada uno con
  su parada en la raiz (A11 de la 1.23). }
function Ancestros(const ARuta: string; ATope: Integer = 0): TArray<string>;

const
  { Cuantas carpetas sube, como mucho, quien BUSCA hacia arriba (el .dproj de
    una unidad, los proyectos que la listan, el borde de una mudanza), la de
    partida incluida. Ningun juez dice a cuantos niveles esta el proyecto de
    una unidad: es regla de la casa, y UNA. Con jaula para antes su borde; sin
    ella, esto. Eran 8 en BuscaDproj y 12 en las otras dos (A11 de la 1.23). }
  NIVELES_DE_SUBIDA = 12;
  { ...y cuantas BAJA, como mucho, desde cada carpeta de esa subida, quien busca
    lo que REFERENCIA a algo (una mudanza: MOVE-023, FILE-046): quien nombra un
    fichero esta, en los proyectos reales, a 3 niveles como mucho por debajo de
    la carpeta que comparte con el (medido el 2-dic-2026 en N: y D:: 8.173
    referencias relativas de 787 proyectos - 4.116 a 0, 3.894 a 1, 147 a 2, 16
    a 3, ninguna mas -, y las 4 absolutas de N: dentro de su raiz, tambien).
    Recorria la raiz entera: con la raiz en un NAS, 15 s por borrar una carpeta
    con un .txt, y MOVE-007 nombraba carpetas de otros proyectos (Hermes, test
    completo de la 1.30.1; David: "el 2 habria que arreglarlo"). La misma banda
    para quien busca los proyectos que listan una unidad (Lsp.ProjectUnits,
    ProyectosDeLaSubida), que bajaba uno solo: un recorredor, una profundidad
    (1.31.0). }
  NIVELES_BAJO_EL_COMUN = 3;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Lsp.Reparse,          // DatosDeReparse: lo que guarda un enlace
  Lsp.NetDrives,        // RaizSiUnidad, SinBarraFinal, PrefijoSinBarra, ConBarrasDeWindows
  Lsp.Codificacion,     // IsAscii: GrafiaDelDisco solo pregunta por los tramos no ASCII
  Winapi.ShlObj,
  Winapi.KnownFolders,
  Winapi.ActiveX,
  Lsp.MemoriaDeLaLlamada;

function Ancestros(const ARuta: string; ATope: Integer): TArray<string>;
var
  D, Padre: string;
begin
  Result := [];
  D := ARuta;
  while D <> '' do
  begin
    Result := Result + [D];
    if (ATope > 0) and (Length(Result) >= ATope) then
      Break;
    try
      Padre := TPath.GetDirectoryName(D);
    except
      Break; // una ruta que GetDirectoryName no admite: de ahi no se sube
    end;
    if SameText(Padre, D) then
      Break;
    D := Padre;
  end;
end;

{ EL paseo hacia arriba, escrito UNA vez. Dada una ruta, busca el antecesor
  existente mas cercano que AResuelve sepa traducir y le vuelve a pegar el
  resto: el ultimo tramo de un create o un upload todavia no existe, y aun asi
  hay que canonicalizar el camino ANTES de que ningun guarda lo mire.

  Estaba escrito DOS veces. LongCanonical lo tenia desde siempre (8.3 ->
  nombre largo), y el 20-sep-2026, para cerrar el escape por junctions, escribi
  RealPath con el MISMO bucle y otra llamada de Windows - sin mirar si habia
  algo aprovechable, teniendolo en esta misma unidad. Entre las dos cambia UNA
  linea, el resolutor; el paseo era identico. Ahora es uno. Y la subida misma
  es la de todos (Ancestros): aun asi se escribieron otras diez (A11 de la
  1.23). }
type
  TResuelveTramo = reference to function(const ADir: string;
    out ASalida: string): Boolean;

function CanonicalSubiendo(const AFull: string;
  const AResuelve: TResuelveTramo): string;
var
  Tail, Resuelto: string;
begin
  Tail := '';
  for var Dir in Ancestros(AFull) do
  begin
    if AResuelve(Dir, Resuelto) then
    begin
      Result := Resuelto;
      if Tail <> '' then
        Result := IncludeTrailingPathDelimiter(Result) + Tail;
      Exit;
    end;
    if Tail = '' then
      Tail := TPath.GetFileName(Dir)
    else
      Tail := TPath.GetFileName(Dir) + '\' + Tail;
  end;
  Result := AFull; // nada del camino existe: se queda la forma textual
end;

{ El nombre FINAL de una ruta que existe: sigue junctions y symlinks hasta su
  destino de verdad. False si no se puede abrir (no existe, o no hay permiso
  ni para preguntar). Acceso 0 = solo consultar, y FILE_FLAG_BACKUP_SEMANTICS
  hace falta para poder abrir CARPETAS. }
function NombreFinal(const APath: string; out AReal: string): Boolean;
var
  H: THandle;
  Len: DWORD;
  Buf: array [0 .. 32767] of Char;
begin
  Result := False;
  AReal := '';
  H := CreateFile(PChar(APath), 0,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  try
    // flags 0 = FILE_NAME_NORMALIZED + VOLUME_NAME_DOS, que es lo que
    // queremos: la ruta con letra de unidad, normalizada.
    Len := GetFinalPathNameByHandle(H, Buf, Length(Buf) - 1, 0);
    if (Len = 0) or (Len >= DWORD(Length(Buf))) then
      Exit;
    SetString(AReal, PChar(@Buf[0]), Len);
    // GetFinalPathNameByHandle devuelve la forma extendida (EL quitador del
    // prefijo, el de la puerta del build tambien)
    AReal := SinPrefijoDeDispositivo(AReal);
    Result := AReal <> '';
  finally
    CloseHandle(H);
  end;
end;

{ LA RUTA REAL, que es contra la que hay que medir la jaula.

  TPath.GetFullPath normaliza el TEXTO y no sigue reparse points, asi que un
  junction o un symlink creado DENTRO del root apuntando fuera pasaba el
  control y el sistema de ficheros servia el destino de verdad. Medido el
  2026-09-20 por un agente auditor: un junction a
  C:\Windows\System32\drivers\etc dentro del root hizo que delphi_list y
  delphi_read devolvieran el hosts de la maquina. Y no hace falta consola para
  plantarlo: un git clone con core.symlinks=true mete el enlace sin salir del
  MCP, o sea que era alcanzable por el propio agente.

  Si la ruta NO existe todavia (crear un fichero nuevo, por ejemplo), se
  resuelve el ANTECESOR existente mas cercano y se le vuelve a pegar el resto:
  lo que importa es que ningun tramo del camino salte fuera. Si no existe
  nada del camino, se queda la normalizacion textual, que es lo que habia.
  Un ENLACE del camino que no se deja seguir sale con prefijo de dispositivo
  (\\?\...), fuera de toda raiz: fallo cerrado (V4 de la 1.23). Una lista
  NEGRA no compara sus lugares con esto: RealDeLugar. }
{ El DESTINO de un enlace (junction o symlink) por lo que guarda el propio
  enlace - lo que contesta Windows de su punto de reanalisis
  (FSCTL_GET_REPARSE_POINT) -, exista o no ese destino: NombreFinal tiene
  que abrirlo, y con un enlace COLGANTE no puede (TFile.GetSymLinkTarget
  tampoco: busca el destino con FindFirst). Una ruta completa con letra o
  UNC; un destino escrito de otra forma (un volumen por su GUID...) sale con
  prefijo de dispositivo (\\?\...): fuera de toda raiz, y RealPathHasta no lo
  pregunta al disco - con '' volvia el TEXTO del enlace. '' solo si no es un
  enlace que se sepa leer. Un symlink RELATIVO, contra la carpeta REAL del
  enlace, como Windows - contra la textual, con una junction de por medio,
  caia en otro sitio -, y uno que empieza por '\' contra la unidad del enlace,
  no la del proceso (2w de la 1.18.2; J3 y J4 del revisor de cierre: nunca
  lanza). }
function DestinoDeEnlace(const AEnlace: string): string;
const
  IO_REPARSE_TAG_MOUNT_POINT = $A0000003;
  IO_REPARSE_TAG_SYMLINK = $A000000C;
  SYMLINK_FLAG_RELATIVE = 1;
var
  Buf: TBytes;
  Devuelto, Tag: Cardinal;
  Base, SubOff, SubLen: Integer;
  S: string;
begin
  Result := '';
  if not DatosDeReparse(AEnlace, Buf, Devuelto) or (Devuelto < 16) then
    Exit;
  try
    // REPARSE_DATA_BUFFER: etiqueta (4), largo (2), reservado (2), y luego
    // SubstituteName offset/largo y PrintName offset/largo (2 cada uno); el
    // de un symlink lleva ademas sus Flags (4) antes del texto
    Tag := EtiquetaDelBuffer(Buf);
    if Tag = IO_REPARSE_TAG_MOUNT_POINT then
      Base := 16
    else if Tag = IO_REPARSE_TAG_SYMLINK then
      Base := 20
    else
      Exit;
    SubOff := PWord(@Buf[8])^;
    SubLen := PWord(@Buf[10])^;
    if Base + SubOff + SubLen > Integer(Devuelto) then
      Exit;
    SetString(S, PChar(@Buf[Base + SubOff]), SubLen div SizeOf(Char));
    if (Tag = IO_REPARSE_TAG_SYMLINK) and ((PCardinal(@Buf[16])^ and SYMLINK_FLAG_RELATIVE) <> 0) then
    begin
      var Carpeta := TPath.GetDirectoryName(SinBarraFinal(AEnlace));
      var CarpetaReal: string;
      if NombreFinal(Carpeta, CarpetaReal) then
        Carpeta := CarpetaReal;
      // "\x" en la raiz de la unidad del enlace, lo demas desde su carpeta:
      // la regla de Windows, la de EL resolutor
      Exit(RutaDesde(Carpeta, S));
    end;
    // la forma NT (\??\C:\... o \??\UNC\host\...) por EL quitador del prefijo, que no
    // distingue mayusculas (aqui StartsWith si: A13 de la 1.35); un volumen por su GUID
    // se queda con el suyo, fuera de toda raiz
    S := SinPrefijoDeDispositivo(S);
    if EsRutaAbsoluta(S) or EsPrefijoDeDispositivo(S) then
      Result := S
    else
      Result := ConPrefijoDeDispositivo(S.TrimLeft(['\']));
  except
    Result := ''; // un relativo que no se deja componer: Windows tampoco lo sigue
  end;
end;

const
  // los puntos de reanalisis que Windows sigue al abrir una ruta: MEDIDO el
  // 14-oct-2026 con una cadena de junctions vivas (sonda_tope_reparse.py del
  // scratchpad), 63 se abren y la de 64 no. Con un tope MENOR (habia 8) una
  // cadena de 9 colgantes que Windows si recorre se quedaba en su texto, y un
  // ReadOnlyPaths declarado a traves de ella no protegia nada (J1 del revisor
  // de cierre de la 1.18.2, medido); mas alla de este, Windows tampoco llega
  ENLACES_QUE_SIGUE_WINDOWS = 63;

{ RealPath con ANivel enlaces colgantes por seguir como mucho: una cadena
  de ellos (o un ciclo, que Windows no abre) no da vueltas para siempre. }
function RealPathHasta(const APath: string; ANivel: Integer): string;
var
  Base: string;
begin
  Result := APath;
  try
    // (la raiz de una unidad, con su barra: una unidad a secas es para
    // Windows su carpeta ACTUAL, y de ahi salia la ruta real de la carpeta
    // desde la que corre el servidor en vez de la de la raiz. Lsp.NetDrives)
    Base := RutaPlena(APath);
  except
    Exit;
  end;
  Result := CanonicalSubiendo(Base,
    function(const ADir: string; out ASalida: string): Boolean
    var
      A, Err: Cardinal;
    begin
      // Un fichero NORMAL no se abre: solo un enlace redirige, y su ruta real
      // es la real de su carpeta mas su nombre largo (LongCanonical no abre
      // el fichero). Abrirlo para pedirle el nombre final le quitaba el
      // rename a otro escritor en ese instante: con un handle abierto, aunque
      // comparta el borrado, MoveFileEx no puede reemplazarlo - "rename
      // atomico fallido" y una edicion perdida en test_concurrencia (A y C,
      // 25-sep-2026, al crecer las comparaciones por ruta real).
      A := GetFileAttributes(PChar(ADir));
      if A = INVALID_FILE_ATTRIBUTES then
        Err := GetLastError
      else
        Err := 0;
      if (A <> INVALID_FILE_ATTRIBUTES) and
         ((A and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) = 0) then
      begin
        Result := NombreFinal(TPath.GetDirectoryName(ADir), ASalida);
        if Result then
          ASalida := IncludeTrailingPathDelimiter(PrefijoSinBarra(ASalida)) +
            TPath.GetFileName(LongCanonical(ADir));
        Exit;
      end;
      Result := NombreFinal(ADir, ASalida);
      if Result then
        ASalida := SinBarraFinal(ASalida)
      else if (A <> INVALID_FILE_ATTRIBUTES) and ((A and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) and
         (ANivel > 0) then
      begin
        // un enlace COLGANTE (su destino no existe todavia): donde apunta, por
        // lo que guarda el propio enlace, y la ruta real de eso - que puede
        // pasar por otro enlace. Se quedaba el texto del enlace, y un move que
        // creaba el destino escribia DENTRO de un ReadOnlyPaths declarado a
        // traves de el (2w de la 1.18.2, medido en produccion)
        var Destino := DestinoDeEnlace(ADir);
        Result := Destino <> '';
        // un UNC o un prefijo de dispositivo se queda en su TEXTO: fuera de
        // toda raiz con letra, y preguntarlo en el disco era ir a la red con la
        // cuenta del servicio al host que escribe el enlace (J2 del revisor de
        // cierre: 21 s por una junction a \\192.0.2.1, que Windows ni sigue)
        if Result and (EsUnc(Destino) or EsPrefijoDeDispositivo(Destino)) then
          ASalida := SinBarraFinal(Destino)
        else if Result then
          ASalida := SinBarraFinal(RealPathHasta(Destino, ANivel - 1));
      end;
      // un ENLACE que no se deja seguir (ni abrirlo ni leer lo que guarda: una
      // ACE que le quita los atributos a la cuenta del servicio) lleva igual
      // adonde apunte, porque Windows lo atraviesa; quedarse con su texto era
      // fallar ABIERTA, y solo un fallo de la RTL al crear la carpeta impedia
      // escribir detras (V4 de la 1.23, medido: test_enlace_ilegible_1230).
      // Fuera de toda raiz, como un destino de dispositivo. Una carpeta normal
      // que no se abre sigue subiendo: su texto es su ruta real
      if not Result and (A <> INVALID_FILE_ATTRIBUTES) and
         ((A and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then
      begin
        ASalida := ConPrefijoDeDispositivo(SinBarraFinal(ADir));
        Result := True;
      end;
      // Si ni los atributos del tramo se dejan leer (una ACE que se los quita a
      // la cuenta del servicio: GetFileAttributes da ACCESS_DENIED), no se sabe
      // si es un enlace y Windows lo atraviesa igual: fuera de toda raiz, fallo
      // CERRADO. Pasa cuando el PADRE tampoco se puede listar (la forma del
      // ataque); una carpeta normal con su padre listable SI lee sus atributos
      // y no cae aqui. Cierra SOLO ante ACCESS_DENIED, el unico caso MEDIDO de
      // un enlace atravesable que no se deja leer; cualquier OTRO error sube y
      // se queda con el texto: no-encontrado (2, 3) porque el tramo aun no
      // existe (crear un fichero nuevo), y los demas para no negar una ruta
      // legitima por un fallo transitorio (V4 de la 1.23, variante atributos
      // ilegibles, medida en D:\SandBox-lsp; en C:\...\Temp las ACE de
      // capacidad heredadas dejaban leer los atributos)
      if not Result and (A = INVALID_FILE_ATTRIBUTES) and (Err = ERROR_ACCESS_DENIED) then
      begin
        ASalida := ConPrefijoDeDispositivo(SinBarraFinal(ADir));
        Result := True;
      end;
    end);
end;

function RealPath(const APath: string): string;
begin
  Result := RealPathHasta(APath, ENLACES_QUE_SIGUE_WINDOWS);
end;

function ClaveDeRutaReal(const APath: string): string;
begin
  Result := ClaveDeRuta(SinBarraFinal(RealPath(APath)));
end;

function RealDeLugar(const ALugar: string): string;
begin
  Result := RealPath(ALugar);
  if EsPrefijoDeDispositivo(Result) and not EsPrefijoDeDispositivo(ALugar) then
    Result := ALugar;
end;

function GrafiaDelDisco(const APath: string): string;
var
  FD: TWin32FindData;
begin
  Result := APath;
  if IsAscii(APath) then
    Exit;
  // (con las barras de Windows: un tramo con '/' dentro daria el nombre de su ultimo trozo)
  var P := ConBarrasDeWindows(APath);
  var Raiz := ExtractFileDrive(P);
  if Raiz = '' then
    Exit; // una relativa: no hay de donde preguntar
  // la ruta entera en tramos; los de la unidad ('C:', o '', '', 'srv', 'share' de una UNC: el
  // texto de Raiz es el principio del de P) no se preguntan. '' el de una barra final
  var Trozos := P.Split(['\']);
  for var I := Length(Raiz.Split(['\'])) to High(Trozos) do
  begin
    if IsAscii(Trozos[I]) or (Trozos[I].IndexOfAny(['*', '?']) >= 0) then
      Continue;
    var H := FindFirstFile(PChar(string.Join('\', Copy(Trozos, 0, I + 1))), FD);
    if H = INVALID_HANDLE_VALUE then
      Break; // lo que no existe, como viene desde aqui
    Winapi.Windows.FindClose(H);
    Trozos[I] := FD.cFileName;
  end;
  Result := string.Join('\', Trozos);
end;

function LongCanonical(const APath: string): string;
var
  Full: string;
begin
  Full := ConBarrasDeWindows(TPath.GetFullPath(RaizSiUnidad(APath)));
  if Full.IndexOf('~') < 0 then
    Exit(Full); // sin 8.3 que deshacer, no se paga el paseo
  Result := CanonicalSubiendo(Full,
    function(const ADir: string; out ASalida: string): Boolean
    var
      Buf: array [0 .. 2047] of Char;
      N: DWORD;
    begin
      N := GetLongPathName(PChar(ADir), @Buf[0], Length(Buf));
      Result := (N > 0) and (N < DWORD(Length(Buf)));
      if Result then
        SetString(ASalida, PChar(@Buf[0]), N);
    end);
end;

function FormaLarga(const APath: string): string;
begin
  Result := IncludeTrailingPathDelimiter(LongCanonical(APath));
end;

function LugarDeRedParaRutaLocal(const ARuta, ALugar: string): Boolean;
var
  LR, LL: Char;
begin
  LR := LetraDeRuta(ARuta.Trim);
  if not EsRutaLocal(ARuta.Trim) then
    Exit(False);
  if EsUnc(ALugar.Trim) then
    Exit(True);
  LL := LetraDeRuta(ALugar.Trim);
  Result := (LL <> #0) and (LL <> LR) and (ClaseDeLetra(LL) <> clLocal);
end;

function EnLugar(const APath, ALugar: string; AResuelveAlias: Boolean): Boolean;
begin
  Result := False;
  if (APath.Trim = '') or (ALugar.Trim = '') or LugarDeRedParaRutaLocal(APath, ALugar) then
    Exit;
  try
    var Ruta := IncludeTrailingPathDelimiter(APath.Trim);
    var Lugar := IncludeTrailingPathDelimiter(ALugar.Trim);
    if AResuelveAlias then
    begin
      Ruta := FormaLarga(APath.Trim);
      Lugar := FormaLarga(ALugar.Trim);
    end;
    Result := RutaDentroDe(Lugar, Ruta);
  except
    Result := False; // una ruta que no parsea no esta en ningun sitio
  end;
end;

// la de kernel32 con la clase como entero: FileCaseSensitiveInfo (23) no esta en el
// enumerado de Winapi.Windows (como SetFileInformationByHandleCrudo de Lsp.Guard)
function GetFileInformationByHandleExCrudo(hFile: THandle; AClase: Integer; AInfo: Pointer;
  ATam: DWORD): BOOL; stdcall; external kernel32 name 'GetFileInformationByHandleEx';

// lo que contesta Windows de una carpeta, en esta llamada (Lsp.MemoriaDeLaLlamada)
const
  CAJON_CARPETAS_QUE_DISTINGUEN = 'Rutas.carpetasQueDistinguen';

function MayusculasDeCarpeta(const ADir: string): TMayusculasDeCarpeta;
const
  FILE_CASE_SENSITIVE_INFO = 23;
  FILE_CS_FLAG_CASE_SENSITIVE_DIR = 1;
  // lo que se recuerda de cada valor, uno por caracter (el orden del enumerado)
  COMO_SE_RECUERDA: array [TMayusculasDeCarpeta] of string = ('0', '1', '?');
var
  Flags: DWORD;
  Recordado: TArray<string>;

  function Recuerda(AValor: TMayusculasDeCarpeta): TMayusculasDeCarpeta;
  begin
    RecuerdaEnLaLlamada(CAJON_CARPETAS_QUE_DISTINGUEN, ADir, [COMO_SE_RECUERDA[AValor]]);
    Result := AValor;
  end;

begin
  Result := mcNoDistingue;
  if not EsRutaLocal(ADir) then
    Exit;
  // una vez por carpeta y llamada, por su ruta EXACTA (la clave de ruta juntaria las dos que
  // se quieren distinguir): cada fichero de un arbol con la raiz escrita en otra caja volvia a
  // abrir la misma carpeta (M1 del revisor del paisaje de la 1.35, medido: 3.000 .pas, de 1,75 a
  // 2,45 s). Como los alias de la llamada: lo vacia el final de cada una
  if RecordadoEnLaLlamada(CAJON_CARPETAS_QUE_DISTINGUEN, ADir, Recordado) and (Length(Recordado) = 1) then
    for var V: TMayusculasDeCarpeta := Low(TMayusculasDeCarpeta) to High(TMayusculasDeCarpeta) do
      if Recordado[0] = COMO_SE_RECUERDA[V] then
        Exit(V);
  for var Dir in Ancestros(SinBarraFinal(ADir.Trim)) do
  begin
    // acceso 0 basta (medido); FILE_FLAG_BACKUP_SEMANTICS para abrir una carpeta
    var H := CreateFile(PChar(Dir), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
      nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
    if H = INVALID_HANDLE_VALUE then
    begin
      var Err := GetLastError;
      if (Err = ERROR_FILE_NOT_FOUND) or (Err = ERROR_PATH_NOT_FOUND) then
        Continue; // aun no existe: nacera como la de encima
      Exit(Recuerda(mcNoSeSabe));
    end;
    try
      Flags := 0;
      // un volumen que no sabe de esto (FAT, exFAT) no contesta: no distingue
      if GetFileInformationByHandleExCrudo(H, FILE_CASE_SENSITIVE_INFO, @Flags, SizeOf(Flags)) and
         ((Flags and FILE_CS_FLAG_CASE_SENSITIVE_DIR) <> 0) then
        Exit(Recuerda(mcDistingue));
      Exit(Recuerda(mcNoDistingue));
    finally
      CloseHandle(H);
    end;
  end;
end;

function CarpetaDistingueMayusculas(const ADir: string): Boolean;
begin
  // fallo cerrado: la que no se deja abrir, distingue (hacia "fuera", como RutaDentroDe)
  Result := MayusculasDeCarpeta(ADir) <> mcNoDistingue;
end;

{ Algun tramo de AContenedor que en AComoLlega (su prefijo del mismo largo, igual
  sin mayusculas) solo difiere en ellas esta en una carpeta que las distingue: los
  dos nombres son dos carpetas. Los cortes caen en el mismo sitio (una barra solo
  es igual a otra barra); la unidad no cuenta (C: y c: son la misma). }
function TramoQueDistingue(const AContenedor, AComoLlega: string): Boolean;
begin
  var TC := AContenedor.Split(['\']);
  var TL := AComoLlega.Split(['\']);
  for var I := 1 to (if High(TC) < High(TL) then High(TC) else High(TL)) do
    if not SameStr(TC[I], TL[I]) and
       CarpetaDistingueMayusculas(IncludeTrailingPathDelimiter(string.Join('\', Copy(TC, 0, I)))) then
      Exit(True);
  Result := False;
end;

function RutaDentroDe(const AContenedor, ARuta: string): Boolean;
var
  C, R: string;
begin
  Result := False;
  if (AContenedor.Trim = '') or (ARuta.Trim = '') then
    Exit;
  C := IncludeTrailingPathDelimiter(AContenedor.Trim);
  R := IncludeTrailingPathDelimiter(ARuta.Trim);
  // el prefijo de R, del largo de C, comparado como el disco: AnsiCompareFileName
  // con CheckVolumeCase por defecto (False) = CompareStringOrdinal(IgnoreCase),
  // el MISMO motor que SameFileName. La barra final en los dos: "casa\" no es
  // prefijo de "casa2\".
  Result := (Length(R) >= Length(C)) and
    (AnsiCompareFileName(Copy(R, 1, Length(C)), C) = 0);
  // ...y donde solo difieren en MAYUSCULAS, el juez es Windows: en una carpeta que
  // las distingue, "Root" y "root" son dos (W3a de la 1.35, medido: con la madre
  // de una raiz Root marcada por fsutil, sin administrador, un agente creo
  // root\fuga.txt, leyo root\secreto.txt y listo root; venia de antes de la
  // 1.34.0). Solo se pregunta cuando difieren: dos rutas reales no difieren
  if Result and not SameStr(Copy(R, 1, Length(C)), C) then
    Result := not TramoQueDistingue(C, Copy(R, 1, Length(C)));
end;

procedure RecogeEnLasDeArriba(const ARutas: TArray<string>; out ACimas: TArray<string>;
  out ACuentas: TArray<Integer>);
begin
  ACimas := nil;
  ACuentas := nil;
  for var Ruta in ARutas do
  begin
    var Dentro := -1;
    for var I := 0 to High(ACimas) do
      if RutaDentroDe(ACimas[I], Ruta) then
      begin
        Dentro := I;
        Break;
      end;
    if Dentro >= 0 then
    begin
      Inc(ACuentas[Dentro]);
      Continue;
    end;
    // una que llega despues de sus hijas las recoge, con lo que ellas ya
    // recogian, y no toca la cuenta de nadie mas
    var Recogidas := 0;
    for var I := High(ACimas) downto 0 do
      if RutaDentroDe(Ruta, ACimas[I]) then
      begin
        Inc(Recogidas, 1 + ACuentas[I]);
        Delete(ACimas, I, 1);
        Delete(ACuentas, I, 1);
      end;
    ACimas := ACimas + [Ruta];
    ACuentas := ACuentas + [Recogidas];
  end;
end;

function CarpetaConocida(const AId: TGUID): string;
var
  P: PWideChar;
begin
  Result := '';
  P := nil;
  if Succeeded(SHGetKnownFolderPath(AId, 0, 0, P)) then
    Result := P;
  CoTaskMemFree(P);
end;

var
  // una vez: no cambian, y las preguntan la puerta de escribir y cada literal de un form
  GCarpetasDelSistema: TArray<string>;
  GPerfilDelUsuario: string;

function CarpetasDelSistema: TArray<string>;
begin
  Result := GCarpetasDelSistema;
end;

function PerfilDelUsuario: string;
begin
  Result := GPerfilDelUsuario;
  // dentro de un contenedor no la contesta (medido): nunca menos que antes
  if Result = '' then
    Result := GetEnvironmentVariable('USERPROFILE');
end;

function DatosDelUsuario(const AVariable: string): string;
begin
  Result := GetEnvironmentVariable(AVariable);
  if not EsRutaAbsoluta(Result) then
    Result := CarpetaConocida(if SameText(AVariable, 'APPDATA') then FOLDERID_RoamingAppData else FOLDERID_LocalAppData);
end;

function RaizMasHonda(const ARaices: TArray<string>; const ARuta: string;
  const AForma: TFormaDeRaiz; const ARutaComoLlega: string): string;
begin
  Result := '';
  for var R in ARaices do
  begin
    var Forma := AForma(R);
    if (RutaDentroDe(Forma, ARuta) or RutaDentroDe(R, ARutaComoLlega)) and
       (Length(Forma) > Length(Result)) then
      Result := Forma;
  end;
end;

function TrozoBajo(const AContenedor, ARuta: string; out ATrozo: string): Boolean;
var
  C, R: string;
begin
  ATrozo := '';
  Result := RutaDentroDe(AContenedor, ARuta);
  if not Result then
    Exit;
  // el texto que juzgo RutaDentroDe: recortado, el contenedor con su barra
  C := IncludeTrailingPathDelimiter(AContenedor.Trim);
  R := ARuta.Trim;
  if Length(R) > Length(C) then
    ATrozo := Copy(R, Length(C) + 1, MaxInt);
end;

function RutaTrasladada(const ARuta, ADesde, AHasta: string): string;
var
  Trozo: string;
begin
  Result := '';
  if not TrozoBajo(ADesde, ARuta, Trozo) then
    Exit;
  if Trozo = '' then
    Result := AHasta
  else
    Result := IncludeTrailingPathDelimiter(AHasta) + Trozo;
end;

function RutaEnLista(const ARuta: string; const ALista: TArray<string>): Boolean;
begin
  Result := IndiceDeRuta(ARuta, ALista) >= 0;
end;

function IndiceDeRuta(const ARuta: string; const ALista: TArray<string>): Integer;
begin
  for var I := 0 to High(ALista) do
    if SameFileName(ARuta, ALista[I]) then
      Exit(I);
  Result := -1;
end;

function MismaRutaEscrita(const A, B: string): Boolean;
begin
  Result := SameFileName(A.Trim, B.Trim);
  if Result or A.Contains('$(') or B.Contains('$(') or (ExtractFileDrive(A.Trim) = '') or
     (ExtractFileDrive(B.Trim) = '') then
    Exit;
  try
    // y la barra del final no cuenta: N:\X\ es la carpeta N:\X. Por LA forma de la
    // casa (Lsp.NetDrives.SinBarraFinal: la raiz de una unidad conserva su barra; la
    // de la RTL solo se llama alli - test_raiz_unidad)
    Result := SameFileName(RutaPlena(A.Trim), RutaPlena(B.Trim));
  except
    Result := False; // una que Windows no normaliza no es la otra
  end;
end;

function TieneExtension(const ARuta: string; const AExts: array of string): Boolean;
var
  Lista: TArray<string>;
  I: Integer;
begin
  SetLength(Lista, Length(AExts));
  for I := 0 to High(AExts) do
    Lista[I] := AExts[I];
  Result := RutaEnLista(TPath.GetExtension(ARuta), Lista);
end;

function TListaDeRutas.CompareStrings(const S1, S2: string): Integer;
begin
  Result := AnsiCompareFileName(S1, S2);
end;

function ClaveDeRuta(const ARuta: string): string;
begin
  // LCMapString con LOCALE_INVARIANT y sin casing de ningun idioma
  Result := ARuta.ToUpperInvariant;
end;

function EsNombreDeGit(const ANombre: string): Boolean;
begin
  Result := ClaveDeRuta(ANombre) = ClaveDeRuta(NOMBRE_DE_GIT);
end;

function ClaveDeLinea(const ARuta: string; ALinea: Integer): string;
begin
  Result := IntToStr(ALinea) + '@' + ClaveDeRuta(ARuta);
end;

function EnLugarReal(const AReal, ALugar: string; AResuelveAlias: Boolean): Boolean;
begin
  Result := (ALugar.Trim <> '') and not LugarDeRedParaRutaLocal(AReal, ALugar) and
    EnLugar(AReal, RealPath(SinBarraFinal(ALugar)), AResuelveAlias);
end;

function EnAlgunLugar(const AReal: string; const ALugares: TArray<string>;
  AResuelveAlias: Boolean): Boolean;
begin
  for var L in ALugares do
    if EnLugarReal(AReal, L, AResuelveAlias) then
      Exit(True);
  Result := False;
end;

{ Una ruta ABSOLUTA de verdad: <letra>:<separador> o un UNC. A proposito NO
  cuenta "D:" a secas ni nada relativo - el suelo de Guard solo puede morder
  donde esta seguro, porque muerde ANTES de que la tool mire sus argumentos y
  un falso positivo ahi rechaza una llamada legitima sin que nadie sepa por
  que. Las formas raras (la unidad sin separador, los nombres con punto o
  espacio al final) las sigue cazando PathAnomaly dentro de PathDenied. }
function EsRutaAbsoluta(const AValue: string): Boolean;
begin
  Result := ((Length(AValue) >= 3) and (AValue[2] = ':') and
             CharInSet(AValue[1], ['A' .. 'Z', 'a' .. 'z']) and
             CharInSet(AValue[3], ['\', '/'])) or
            ((Length(AValue) >= 2) and
             (((AValue[1] = '\') and (AValue[2] = '\')) or
              ((AValue[1] = '/') and (AValue[2] = '/'))));
end;

function EsRutaAMedias(const AValor: string): Boolean;
begin
  Result := (AValor <> '') and not EsRutaAbsoluta(AValor) and
    (CharInSet(AValor[1], ['\', '/']) or ((Length(AValor) >= 2) and (AValor[2] = ':')));
end;

function EsRutaConRaiz(const AValor: string): Boolean;
begin
  Result := EsRutaAbsoluta(AValor) or EsRutaAMedias(AValor);
end;

{ EL compositor de RutaDesde y RutaComoLaVeWindows: AValor ENTERA como la abriria quien la lee - una
  relativa desde ABase; "\x" y "X:y" desde su carpeta actual (ACarpetaActual, o ABase) -, SIN normalizar;
  '' si no se sabe (a medias de otra unidad, o sin una base completa). }
function EnteraDesde(const ABase, AValor, ACarpetaActual: string): string;
var
  Actual, Unidad: string;
begin
  Result := '';
  if AValor = '' then
    Exit;
  if EsRutaAbsoluta(AValor) then
    Exit(AValor);
  if EsRutaAMedias(AValor) then
  begin
    // de la unidad o de la carpeta actual de quien la lee: sin una completa, las del proceso, que no
    // son de nadie
    Actual := ACarpetaActual;
    if Actual = '' then
      Actual := ABase;
    if not EsRutaAbsoluta(Actual) then
      Exit;
    Unidad := ExtractFileDrive(Actual);
    if CharInSet(AValor[1], ['\', '/']) then
      Result := Unidad + AValor
    else if SameText(Copy(AValor, 1, 2), Unidad) then
    begin
      // "X:" sola ES la carpeta actual, como la da Windows (sin la barra que le pondria el resto)
      if Length(AValor) = 2 then
        Result := Actual
      else
        Result := IncludeTrailingPathDelimiter(Actual) + Copy(AValor, 3, MaxInt);
    end;
    Exit;
  end;
  // relativa: desde la carpeta del fichero que la escribe
  if EsRutaAbsoluta(ABase) then
    Result := IncludeTrailingPathDelimiter(ABase) + AValor;
end;

{ ...y EL normalizador: lo que hace WINDOWS con un texto entero, GetFullPathNameW, que colapsa los .. por
  el TEXTO sin mirar los caracteres (asi abren un fichero dcc, el compilador de recursos y las tareas de
  msbuild); TPath.GetFullPath lanzaba antes con un '<' o un '|' aunque un .. los anulara. '' si no. }
function NormalizaComoWindows(const AEntera: string): string;
var
  Buf: array[0..32767] of Char;
begin
  Result := '';
  // un #0 dentro: Windows lee hasta el y la ruta seria el trozo de delante (TPath.GetFullPath lanzaba,
  // y el texto entero no es esa ruta; revisor de correccion de la ronda 5 de la 1.35)
  if (AEntera = '') or (Pos(#0, AEntera) > 0) then
    Exit;
  var Parte: PChar := nil; // (el ultimo tramo: no se usa; la RTL lo declara var)
  var N := GetFullPathNameW(PChar(AEntera), Length(Buf), @Buf[0], Parte);
  if (N > 0) and (N < Cardinal(Length(Buf))) then
    SetString(Result, PChar(@Buf[0]), N);
end;

function RutaComoLaVeWindows(const ABase, AValor: string): string;
begin
  Result := NormalizaComoWindows(EnteraDesde(ABase, AValor.Trim, ''));
end;

function SoloElUltimoTramoNoNombra(const ARuta: string): Boolean;
begin
  var Barra := ARuta.LastDelimiter('\/'); // 0-based
  Result := (Barra > 0) and not NombraUnFichero(ARuta) and NombraUnFichero(Copy(ARuta, 1, Barra + 1) + 'x');
end;

function NombraUnFichero(const ARuta: string; AComodines: Boolean): Boolean;
begin
  Result := ARuta <> '';
  var UltimaBarra := ARuta.LastDelimiter('\/');
  for var I := 1 to Length(ARuta) do
  begin
    var C := ARuta[I];
    if (C < ' ') or CharInSet(C, ['<', '>', '"', '|']) or
       (not AComodines and CharInSet(C, ['?', '*'])) then
      Exit(False);
    // ':' en la unidad (X:\) o en el ultimo tramo (un flujo); en una carpeta, no
    if (C = ':') and (I <> 2) and (I - 1 <= UltimaBarra) then
      Exit(False);
  end;
end;

function BinDelIde(const ARaiz: string): string;
begin
  Result := TPath.Combine(ARaiz, 'bin');
end;

function RutaDesde(const ABase, AValor, ACarpetaActual: string): string;
begin
  Result := '';
  // un prefijo de dispositivo (\\?\, \\.\) no se resuelve: quien lo juzga lo quita antes
  // (SinPrefijoDeDispositivo) o lo niega (GUARD-022), como cuando lo decia TPath.GetFullPath
  if (AValor = '') or EsPrefijoDeDispositivo(AValor) then
    Exit;
  // por EL compositor y EL normalizador (lo que hace Windows: un '<' en un tramo que un .. anula ya
  // no deja la ruta sin resolver, y la puerta de las directivas la daba por "no es una ruta" y dcc la
  // abria; revisor del paisaje de la ronda 4 de la 1.35, medido). Lo que no puede nombrar un fichero
  // (ni un comodin, que se juzga aparte) no se resuelve: un texto que no es ruta
  Result := NormalizaComoWindows(EnteraDesde(ABase, AValor, ACarpetaActual));
  if not NombraUnFichero(Result, True) then
    Result := '';
end;

function EsPrefijoDeDispositivo(const APath: string): Boolean;
var
  P: string;
begin
  P := ConBarrasDeWindows(APath.Trim);
  // \??\ es la forma NT (del object manager) del mismo prefijo de dispositivo:
  // dcc abre una ruta asi igual que \\?\ (medido el 22-oct-2026: un search path
  // \??\C:\fuera compilaba leyendo fuera de la jaula), y Win32 GetFullPath no la
  // entiende, asi que hay que quitarla para juzgar la ruta real (H2b)
  Result := StartsText('\\?\', P) or StartsText('\\.\', P) or StartsText('\??\', P);
end;

function SinPrefijoDeDispositivo(const APath: string): string;
begin
  Result := APath;
  if not EsPrefijoDeDispositivo(Result) then
    Exit;
  Result := ConBarrasDeWindows(Result.Trim);
  // \\?\UNC\host\x es \\host\x, y \\?\C:\x es C:\x. Lo demas (\\?\GLOBALROOT\Device\...,
  // un volumen por su GUID, \\.\PhysicalDrive0) no tiene ruta con letra ni de red: se
  // queda con su prefijo, fuera de toda raiz, como lo deja DestinoDeEnlace. Sin el
  // quedaba una ruta RELATIVA, que la puerta del build juzgaba dentro del proyecto
  // mientras dcc abria el dispositivo (revisor del paisaje de la 1.26, A; medido)
  if StartsText('\\?\UNC\', Result) or StartsText('\\.\UNC\', Result) or StartsText('\??\UNC\', Result) then
    Exit('\\' + Result.Substring(8));
  var Resto := Result.Substring(4);
  if (Length(Resto) >= 2) and CharInSet(Resto[1], ['A' .. 'Z', 'a' .. 'z']) and (Resto[2] = ':') then
    Result := Resto;
end;

function ConPrefijoDeDispositivo(const APath: string): string;
begin
  Result := '\\?\' + APath; // el formato de ruta extendida; su inversa, SinPrefijoDeDispositivo
end;

function EsUnc(const APath: string): Boolean;
begin
  Result := ConBarrasDeWindows(APath).StartsWith('\\') and not EsPrefijoDeDispositivo(APath);
end;

initialization
  GCarpetasDelSistema := [CarpetaConocida(FOLDERID_Windows), CarpetaConocida(FOLDERID_ProgramFiles),
    CarpetaConocida(FOLDERID_ProgramFilesX86)];
  GPerfilDelUsuario := CarpetaConocida(FOLDERID_Profile);

end.
