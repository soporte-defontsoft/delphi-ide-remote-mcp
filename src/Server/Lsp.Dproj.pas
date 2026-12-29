unit Lsp.Dproj;

{ The ONE place that reads a Delphi .dproj (tolerant XML scanning, no MSBuild
  engine). Both the LSP config fabricator and the project/platform tools use
  it - never a second parser (measured house rule: do not reinvent wheels).

  A .dproj is MSBuild XML. What matters here:
  - <Platform value="Win64">True</Platform>  under <Platforms>  -> declared platforms
  - <BuildConfiguration Include="Debug"><Key>Cfg_2</Key>...     -> build configurations
  - <FrameworkType>VCL|FMX|None</FrameworkType>                 -> which UI framework
  - <AppType>Application|Console</AppType>
  The value of a property for ONE build is read with EffectiveProperty and
  written with PonPropiedadDelBuild (the group of that build, as the IDE). }

interface

const
  { Los valores de <FrameworkType>, como los escribe el IDE: los pone la plantilla
    de un proyecto nuevo (Lsp.Scaffold) y los leen el juez de las plataformas
    (CanTarget), delphi_config view y el marco de un proyecto (ProjectFramework).
    Eran literales en cinco sitios de tres unidades (B12 de la 1.29). }
  FRAMEWORK_TYPE_VCL = 'VCL';
  FRAMEWORK_TYPE_FMX = 'FMX';
  FRAMEWORK_TYPE_NINGUNO = 'None';

type
  TDprojPlatform = record
    Name: string;     // 'Win32', 'Win64', 'Linux64', 'OSX64', 'Android64'...
    Enabled: Boolean; // the value in <Platform value="X">VALUE</Platform>
  end;

  TDprojInfo = record
    FrameworkType: string; // 'VCL' | 'FMX' | 'None' | '' (unknown)
    AppType: string;       // 'Application' | 'Console' | ''
    Configs: TArray<string>;         // 'Base','Debug','Release',...
    Platforms: TArray<TDprojPlatform>;
    DefaultPlatform: string; // el selector <Platform Condition="'$(Platform)'==''">X</Platform>
    DefaultConfig: string;   // el selector <Config Condition="'$(Config)'==''">X</Config>
    // el texto no cierra su <Project>: un upload cortado o una edicion a
    // medias (DprojIncompleto); lo que se lea de el es de un fichero a medias
    Incompleto: Boolean;
    { La plataforma que compilan el IDE y msbuild mientras nadie pide otra: la
      que el proyecto tiene por defecto, y Win32 si no dice ninguna. }
    function PlataformaPorDefecto: string;
    { La configuracion que compilan el IDE y msbuild mientras nadie pide
      otra: la seleccionada (el selector), con el nombre que declara el
      proyecto; Debug si no tiene selector (un .dproj de antes de las
      plataformas: 339 de los 3295 de esta maquina, medido el 18-oct-2026). }
    function ConfigPorDefecto: string;
    { Las configuraciones que se COMPILAN: las que declara, menos Base (de la
      que heredan las demas; el IDE no la deja activar), con su nombre y en su
      orden. Vacia si no declara ninguna. Estaba a mano en el juez del build y
      en set-active, y el manifiesto de despliegue escribia 'Debug','Release'
      a fuego (con otra configuracion no desplegaba nada y decia exito). }
    function Compilables: TArray<string>;
    { True si el proyecto DECLARA APlatform y la tiene activa: lo que el IDE
      compila sin tocar nada. Sin bloque <Platforms> (un proyecto anterior a
      las plataformas), solo la suya por defecto. }
    function Declara(const APlatform: string): Boolean;
    { Las plataformas que COMPILA: las que declara activas, en su orden; sin
      bloque <Platforms>, la suya por defecto. Puede salir vacia (todas
      desactivadas). La lista de Declara, del juez de plataforma, de lo que el
      build lee al mover y de add-searchpath: estaba a mano en dos sitios. }
    function Activas: TArray<string>;
    { CADA build que compila: sus plataformas (Activas) por sus configuraciones
      (Compilables), con la de por defecto donde una lista sale vacia. EL
      recorrido de "todos sus builds": lo que el build lee al mover,
      add-searchpath y la relectura de set-version, que solo miraba el de por
      defecto (revisor del paisaje del parche 1.26.1). }
    procedure SusBuilds(out APlataformas, AConfigs: TArray<string>);
    { True if this project's framework can target APlatform. VCL is Windows
      only; FMX and non-visual (console/None) cross platforms. }
    function CanTarget(const APlatform: string; out AReason: string): Boolean;
  end;

  { Una carpeta donde un build deja ficheros, tal como la declara el proyecto. }
  TBuildOutputDir = record
    Tag: string;   // DCC_ExeOutput, DCC_DcuOutput...
    Value: string; // el valor escrito, ya desescapado
    Dir: string;   // absoluto y resuelto; '' si no se sabe resolver
  end;

  { Un valor que el build LEE, tal como lo escribe el proyecto y como lo
    tiene msbuild donde lo lee (ValoresQueLeeElBuild). }
  TValorDelProyecto = record
    Elemento: string; // el nombre LOCAL del elemento, como esta escrito (Icon_MainIcon, RcCompile)
    Escrito: string;  // el valor entero (ya desescapado): el de la propiedad, o el Include
    // el valor con las propiedades del documento expandidas como las tiene
    // msbuild donde lo lee (las de una propiedad, en su punto; las de un
    // Include, al final) y con lo que el documento no sabe dejado escrito
    // como $(Nombre) para quien lo sabe (la tabla del build, el entorno, otro
    // documento, lo que nadie define). Puede ser una lista (;)
    Expandido: string;
    // el primer $(Nombre) cuyo valor NO se sabe donde el build lo lee (una
    // propiedad puesta bajo una Condition que no se sabe evaluar, o una
    // GLOBAL del build): '' si ninguno. Con uno, Expandido no vale
    Dudoso: string;
  end;

{ ---- tolerant XML primitives (shared) ---- }

{ Inner texts of <ATag ...>...</ATag>, in document order, como los da XML
  (ValorDeTramo): el valor de verdad, la inversa de XmlElemento. SIN distinguir
  mayusculas y con cualquier blanco tras el nombre: MSBuild no distingue
  mayusculas en el nombre de una propiedad, y una puerta lee con esta. }
function AllTagValues(const AXml, ATag: string): TArray<string>;

{ Value of one attribute across every <ATag attr="...">, in document order,
  como lo da XML (ValorDeAtributo). AConOcultos: tambien las etiquetas que hay
  dentro de un comentario o un CDATA, que para el juez no lo son - solo el
  escaner de peligros, mas estricto que el juez. }
function AllTagAttr(const AXml, ATag, AAttr: string; AConOcultos: Boolean = False): TArray<string>;

function XmlUnescape(const S: string): string;
{ Los trozos de una lista de MSBuild (a;b;c) tal como esta ESCRITA en el XML,
  con sus entidades: el ';' de un &amp; no separa. Para reescribir en su sitio
  SOLO el trozo que cambia: XmlUnescape de cada trozo da su valor, y XmlEscape
  del nuevo es lo que se escribe. Trocear la lista desescapada y escaparla
  entera de vuelta reescribia tambien lo que no se tocaba (&#38; -> &amp;#38;,
  revision del 26-sep-2026). }
function TrozosEscritos(const AEscrito: string): TArray<string>;
{ La inversa de XmlUnescape, para escribir un valor en un atributo o en el
  texto de un elemento: un & o unas comillas en una ruta (una carpeta R&D)
  rompen el fichero. }
function XmlEscape(const S: string): string;
{ ...para escribir DENTRO de un atributo ya escrito, con la comilla que lo
  cierra (AXml[AAtributo.Ini - 1]): entre comillas simples se escapa tambien
  la ' (lo que compone el servidor va siempre entre dobles: XmlAtributo). }
function XmlEscapeEn(const S: string; AComilla: Char): string;
{ EL escritor de un atributo: Nombre="valor escapado". Una ruta con & o
  comillas (una carpeta R&D) rompia el .dproj, el .deployproj o el grupo:
  nueve sitios lo componian a mano (26-sep-2026). Su lector es AllTagAttr,
  que devuelve el valor ya desescapado. }
function XmlAtributo(const ANombre, AValor: string): string;
{ EL escritor de un elemento de texto: <ATag>valor escapado</ATag>. Un & en
  una ruta (una carpeta R&D) escrito tal cual rompia el .dproj, el
  .deployproj o el .profile, y una treintena de sitios lo componian a mano
  (26-sep-2026). Sus lectores (AllTagValues, TagValue, PlatformProperty)
  devuelven el valor ya desescapado. }
function XmlElemento(const ATag, AValor: string): string;
{ UNA linea de elemento: la sangria, el elemento por su escritor
  (XmlElemento) y el salto. Se componia a mano en seis sitios de cuatro
  unidades con tres saltos distintos (V97 de la 1.23.1); lo que se inserta en
  un fichero que ya existe, su escritor lo deja con el salto del fichero
  (medido: un .dproj en LF sigue en LF). }
function LineaXml(const ASangria, ATag, AValor: string): string;

type
  { Una <Tag> que FijaPropiedadParaTodos ha reescrito: la Condition del
    PropertyGroup que la lleva, tal cual esta escrita ('' = sin condicion), el
    valor que tenia, ya desescapado, y si ese grupo es el base. }
  TValorReescrito = record
    Grupo: string;
    Antes: string;
    EnBase: Boolean;
  end;

{ Una propiedad con el MISMO valor en todas las configuraciones y plataformas
  de un .dproj - la inversa de AllTagValues para escribir, con su mismo
  analisis: cada <ATag> de un PropertyGroup, en el grupo que sea, pasa a valer
  AValor, y si el grupo base ('$(Base)'!='') no la lleva se le escribe, que es
  de donde la heredan los demas. ACambios: una entrada por cada una que ya
  estaba, en orden de documento. False, con AXml sin tocar, si habia que
  escribirla en la base y el .dproj no tiene grupo base. set-output solo
  cambiaba la primera <DCC_ExeOutput>: una config con su propia carpeta se
  quedaba con ella y el build de Debug salia alli mientras la respuesta decia
  Compiled (D4 de la auditoria de la 1.20.1, medido el 17-oct-2026: de los 296
  .dproj de los Samples de la 37.0, 192 la fijan y 5 en mas de un grupo). }
function FijaPropiedadParaTodos(var AXml: string; const ATag, AValor: string;
  out ACambios: TArray<TValorReescrito>): Boolean;

{ ---- los grupos y las etiquetas de un .dproj: UN analisis ----
  Lo leian y escribian a mano cinco sitios, cada uno a su manera: la etiqueta
  exacta sin atributos, "el ultimo <propertygroup abierto antes", el grupo por
  su Condition escrita letra a letra, una regex por vista (D4 de la auditoria
  de la 1.20.1). Uno que leia y otro que escribia distinto es como set-output
  reescribio la carpeta equivocada. }

type
  { Una <Tag>..</Tag>: el elemento entero es AXml[Abre .. Cierra - 1], y su
    valor, sin desescapar, AXml[Ini .. Fin - 1]. Vacio: era un <Tag/>, y
    Ini = Fin = Cierra. }
  TTramoXml = record
    Abre, Ini, Fin, Cierra: Integer;
    Vacio: Boolean;
  end;

  { Un <PropertyGroup> o un <ItemGroup>: el grupo entero es AXml[Abre ..
    Cierra - 1], su contenido AXml[Ini .. Fin - 1], y su Condition tal cual
    esta escrita ('' = sin condicion). Vacio: era un <Grupo .../>. }
  TGrupoXml = record
    Abre, Ini, Fin, Cierra: Integer;
    Vacio: Boolean;
    Condicion: string;
  end;

  { Un atributo de una etiqueta de apertura: su nombre tal cual esta escrito
    (empieza en AXml[Abre]) y su valor, sin comillas y sin desescapar, en
    AXml[Ini .. Fin - 1] - para reescribirlo en su sitio, o quitarlo entero
    hasta su comilla de cierre (AXml[Fin]); ValorDeAtributo da lo que vale. }
  TAtributoXml = record
    Nombre: string;
    Abre, Ini, Fin: Integer;
  end;

  { Un elemento del documento en el recorrido con pila (ElementosDe): su
    nombre LOCAL (sin prefijo de espacio de nombres) en minusculas y como
    esta escrito, los nombres de sus antepasados (Ruta[0] es la raiz) y su
    tramo, el de TramosDeEtiqueta (ValorDeTramo y AtributosDeTramo leen con
    el). }
  TElementoXml = record
    Nombre: string;
    Escrito: string;
    Ruta: TArray<string>;
    Tramo: TTramoXml;
  end;

{ Cada <ATag>..</ATag> de AXml, en orden de documento: el UNICO analisis de una
  etiqueta - sin distinguir mayusculas, con atributos y blancos tras el nombre,
  un '>' entre comillas no la cierra, cada una con SU cierre aunque lleve
  dentro otra del mismo nombre, y lo que hay en un comentario, un CDATA o una
  instruccion de proceso no es una etiqueta -, con el que lee AllTagValues y
  escriben los editores del .dproj, el .deployproj y el .groupproj. Contrastado
  con MSXML, el juez que carga el IDE, por tests/python/test_oraculo_xml.py. Una
  <ATag/> no tiene valor y solo sale si se piden (AConVacios: un grupo vacio
  que el IDE deja escrito es donde van las entradas de esa plataforma);
  AConOcultos, tambien las de dentro de un comentario o un CDATA (el escaner de
  peligros, mas estricto que el juez). }
function TramosDeEtiqueta(const AXml, ATag: string; AConVacios: Boolean = False;
  AConOcultos: Boolean = False): TArray<TTramoXml>;
{ El texto en que se buscan las etiquetas de AXml: en minusculas y, salvo
  AConOcultos, con los comentarios, los CDATA y las instrucciones de proceso
  tapados. Quien busca VARIAS etiquetas en el mismo texto lo calcula una vez
  y se lo da a TramosEnTexto: la mudanza busca veinte por fichero, y
  calcularlo veinte veces la hacia un 20% mas lenta que las regex de antes
  con una raiz de 300 proyectos (medido el 17-oct-2026). }
function TextoDeBusqueda(const AXml: string; AConOcultos: Boolean = False): string;
{ ...y TramosDeEtiqueta sobre ese texto ya calculado (ALow, el de AXml). }
function TramosEnTexto(const AXml, ALow, ATag: string; AConVacios: Boolean = False): TArray<TTramoXml>;
{ El texto de un elemento como lo da XML: los CDATA tal cual, los comentarios
  fuera, las entidades decodificadas y los saltos de linea en LF. }
function ValorDeTramo(const AXml: string; const ATramo: TTramoXml): string;
{ Los atributos de la etiqueta de apertura de ATramo, en orden y con la
  posicion de su valor: EL lector de atributos (AllTagAttr lee con el). }
function AtributosDeTramo(const AXml: string; const ATramo: TTramoXml): TArray<TAtributoXml>;
{ Lo que vale un atributo, como lo da el juez (MSXML6, el que carga el IDE):
  las entidades decodificadas y los saltos de linea en LF, como el texto. Los
  tabuladores y los saltos NO pasan a blancos, aunque XML lo pida: MSXML no lo
  hace, ni con preserveWhiteSpace ni sin el (medido el 17-oct-2026; lo vigila
  el fichero plantado de tests/python/test_oraculo_xml.py). }
function ValorDeAtributo(const AXml: string; const AAtributo: TAtributoXml): string;
{ ...las que estan dentro de AGrupo }
function TramosEnGrupo(const AXml, ATag: string; const AGrupo: TGrupoXml;
  AConVacios: Boolean = False): TArray<TTramoXml>;
{ ...las que estan dentro del elemento ADentro (las <Key> de un
  <BuildConfiguration>, las <Platform> de un <Platforms>, la <FileMask> de
  un <ProfileInclude>). }
function TramosDentro(const AXml, ATag: string; const ADentro: TTramoXml;
  AConVacios: Boolean = False): TArray<TTramoXml>;
{ El valor (ValorDeTramo, sin blancos alrededor) de la primera <ATag> que hay
  dentro de ADentro; '' si no la lleva: la <FileMask> y el <SubDirs> de una
  ruta de un SDK. }
function ValorDentro(const AXml, ATag: string; const ADentro: TTramoXml): string;
{ AXml[AIni .. AFin - 1] con su linea, para reescribirlo o quitarlo sin dejar
  un hueco: ADesde retrocede sobre los blancos de delante y AHasta, si tras
  el solo hay blancos hasta el salto de linea, llega detras del salto (o al
  final). La forma que escriben DccRefXml y los items del .groupproj, que la
  buscaban con cinco regex [ \t]*...\r?\n. }
procedure ConSuLinea(const AXml: string; AIni, AFin: Integer; out ADesde, AHasta: Integer);
{ El '<' del </Project> del elemento raiz; 0 si no lo tiene. Donde entra lo
  que va al final de un .dproj, un .deployproj o un .groupproj: eran tres
  Pos de '</Project>' a mano, uno sin mirar mayusculas. }
function CierreDelProyecto(const AXml: string): Integer;
{ El valor de un atributo del elemento de ATramo (Include, Condition...), ya
  desescapado; '' si no lo lleva. Por EL lector de atributos (AllTagAttr):
  en cualquier orden, con comillas simples o dobles. }
function AtributoDeTramo(const AXml: string; const ATramo: TTramoXml;
  const ATag, AAtributo: string): string;
{ Los grupos AElemento (PropertyGroup, ItemGroup) de AXml con su Condition,
  en orden de documento: el UNICO recorrido de los grupos, sobre
  TramosDeEtiqueta. }
function GruposDe(const AXml, AElemento: string; AConVacios: Boolean = False): TArray<TGrupoXml>;
{ ...los <PropertyGroup> con contenido. }
function GruposDePropiedades(const AXml: string): TArray<TGrupoXml>;
{ Una Condition en la forma en que se comparan: minusculas y sin blancos. }
function CondicionNormalizada(const ACondicion: string): string;
{ El primer grupo cuya Condition es ACondicion, comparadas normalizadas: el IDE
  y una mano no escriben los blancos igual. }
function GrupoConCondicion(const AXml, ACondicion: string; out AGrupo: TGrupoXml): Boolean;
{ Las Condition de los grupos que el IDE escribe para una plataforma - EL
  nombrador, y PlataformaDeGrupo su inversa -: la de sus VALORES,
  '$(Base_X)'!='' (con APlatform = '', '$(Base)'!='': la base), y la de su
  DEFINIDOR, ('$(Platform)'=='X' and '$(Base)'=='true') or '$(Base_X)'!=''.
  AClave: la de una configuracion (Cfg_1: '$(Cfg_1_X)'!='', '$(Cfg_1)'!=''),
  Base si no se dice. Las escribian a mano delphi_create y el evaluador
  (1.20.2). }
function GroupCondition(const APlatform: string; const AClave: string = 'Base'): string;
function DefinerCondition(const APlatform: string; const AClave: string = 'Base'): string;
{ ...y la del definidor de una CONFIGURACION: '$(Config)'=='Debug' or
  '$(Cfg_1)'!='' (la base: '$(Config)'=='Base' or '$(Base)'!=''). }
function ConfigDefinerCondition(const AConfig, AClave: string): string;
{ El grupo DEFINIDOR de AClave en APlatform como lo escribe el IDE, entero y
  sin el salto del final: su Condition (DefinerCondition), <AClave_X>true,
  <CfgParent>AClave y las claves de las que hereda (<Cfg_1>true si no es la
  base, y <Base>true). EL escritor: delphi_create y add-platform. }
function XmlGrupoDefinidor(const APlatform, AClave: string): string;
{ ...y el definidor de una CONFIGURACION como lo escribe el IDE, entero y sin
  el salto del final: su Condition (ConfigDefinerCondition), <AClave>true y
  <CfgParent>Base si no es la base, y <Base>true. EL escritor: delphi_create
  y los fixtures de los tests lo componian cada uno (revisor del 21-oct-2026). }
function XmlGrupoDefinidorDeConfig(const AConfig, AClave: string): string;
{ ...y el de sus VALORES: la Condition de GroupCondition y AProps dentro (sus
  lineas, cada una con su salto), entero y sin el salto del final. EL
  escritor: delphi_create y add-platform (se escribia a mano en los dos;
  revision del 18-oct-2026). }
function XmlGrupoDeValores(const APlatform, AClave, AProps: string): string;
{ La plataforma (una de las conocidas, con su grafia) de un grupo de valores
  (ADefinidor = False) o de un definidor; '' si la Condition no es la de
  ninguna - la base tampoco: esa es GroupCondition(''). }
function PlataformaDeGrupo(const ACondicion: string; ADefinidor: Boolean): string;

{ ---- el grupo de VALORES de un build y su escritor: UNA casa ----
  Donde el IDE escribe una opcion de una plataforma y una configuracion, y
  de donde msbuild la lee para ese build: '$(Base)'!='' (sin ninguna de las
  dos: todos los builds), '$(Base_X)'!='' (la plataforma, todas las configs),
  '$(Cfg_N)'!='' (la config, todas las plataformas) y '$(Cfg_N_X)'!='' (las
  dos), con Cfg_N la clave de BuildConfiguration. Lo elegia cada uno a su
  manera: set-sdk / set-profile (solo plataforma, PonPropiedadDePlataforma en
  Mcp.Tools.Config), add-searchpath y remove-searchpath (EnsurePlatformGroups
  y el grupo por su Condition), y en un grupo de configuracion no escribia
  nadie: el keystore de Android que el IDE deja en '$(Cfg_1_Android64)'!=''
  no tenia tool que lo quitase (David, 21-oct-2026: "hay que unificar
  claramente la gestion de los ficheros de proyecto"). }
type
  { Por que un build no tiene grupo de valores ni se le puede crear: la
    configuracion no la declara el proyecto; le falta el definidor que el
    IDE escribe al declararla (sin el msbuild nunca pone su clave y un grupo
    suyo no se leeria); no hay grupo de valores ni definidor del que
    colgarlo; o el .dproj quedo inconsistente al quitar lo que habia. }
  TFaltaDeGrupo = (fgNinguna, fgConfigNoDeclarada, fgSinDefinidor, fgSinGrupoBase, fgInconsistente,
    fgClaveInvalida);

{ Un nombre de etiqueta que msbuild acepta en un PropertyGroup: letra o _ y
  luego letras, digitos, _ y - (medido el 21-oct-2026 con msbuild: un '.' es
  MSB5016 "caracter no valido", un '-' compila). Gramatica propia, UNA: la
  del nombre de una propiedad que escribe set-property y la de la clave de
  una configuracion con la que se compone un definidor. Mas estricta que
  EsNombreDeMacro a proposito: DEFINIR (un elemento) no es REFERENCIAR (un
  $()) - medido el 27-oct-2026, V86 de la 1.23.1 -, y una letra no ASCII es
  MSB5016 tambien. }
function EsNombreDeEtiqueta(const ANombre: string): Boolean;

{ La clave con la que el .dproj nombra el build de AConfig: Base sin config,
  y con ella la Cfg_N de su BuildConfiguration ('' si no la declara). }
function ClaveDelBuild(const AXml, AConfig: string): string;
{ Las claves de los builds del proyecto - Base y las de sus configuraciones
  (Cfg_N o como se llamen) - en el orden de sus DEFINIDORES en el documento,
  que es el de los grupos del IDE; las que no tienen definidor, al final. Lo
  que set-property no escribe (son estructura) y el orden en que
  AseguraGrupoDelBuild coloca un grupo nuevo. }
function ClavesDelProyecto(const AXml: string): TArray<string>;
{ El grupo de valores del build APlatform/AConfig ('' = sin esa mitad), si
  lo hay: EL lector del grupo. }
function GrupoDelBuild(const AXml, APlatform, AConfig: string; out AGrupo: TGrupoXml): Boolean;
{ ...y su inversa: de que build es el grupo de valores con esa Condition - la
  plataforma ('' = todas) y la configuracion con el nombre que declara el
  proyecto ('' = todas; la base, las dos vacias). False si la Condition no es
  la de un grupo de valores de un build (un definidor, otra cosa). La vista
  de los search paths la usa para nombrar cada grupo. }
function BuildDelGrupo(const AXml, ACondicion: string; out APlatform, AConfig: string): Boolean;
{ ...creandolo si falta, con su definidor, donde los pone el IDE (medido en
  un .dproj suyo el 21-oct-2026): los definidores por clave - el de la
  configuracion y tras el los de sus plataformas - y luego los grupos de
  valores en el mismo orden, Base y las configuraciones como las declara
  BuildConfiguration. El definidor de una plataforma va tras el ultimo
  definidor de su clave; el grupo de valores de una plataforma tras el ultimo
  de valores de su clave, y el de una clave sola tras los de las claves
  anteriores (la base, sin ninguno, tras los definidores). El definidor de
  la configuracion ('$(Config)'=='X' or '$(Cfg_N)'!='') tiene que estar: lo
  escribe el IDE al declararla y sin el msbuild no lee ese grupo. }
function AseguraGrupoDelBuild(var AXml: string; const APlatform, AConfig: string;
  out AGrupo: TGrupoXml; out AFalta: TFaltaDeGrupo): Boolean;
{ EL escritor de una propiedad de un build, el gemelo de EffectiveProperty:
  <ATag>AValor</ATag> en el grupo de valores de APlatform/AConfig, creado si
  falta (AseguraGrupoDelBuild). Si ese grupo ya la lleva, cambia en SU sitio
  (la ultima, la que valia: AAntes) y las demas copias con esa Condition se
  quitan con su linea; si no, entra al FINAL del grupo (AnadeAlGrupo), como
  la pone el IDE. Asi no cambia el orden en que msbuild las evalua: se
  quitaba y volvia al principio, y DCC_UnitSearchPath=$(X) creada despues de
  X quedaba encima de X y la veia vacia (22-oct-2026). Con el mismo valor ya
  puesto una sola vez no toca nada; quitar de un grupo que no existe no lo
  crea. False, con AFalta, si no hay grupo ni se pudo crear. }
function PonPropiedadDelBuild(var AXml: string; const ATag, AValor, APlatform, AConfig: string;
  AQuitar: Boolean; out AAntes: string; out AFalta: TFaltaDeGrupo): Boolean;
{ EL sitio de una propiedad NUEVA en un grupo, como la pone el IDE: al FINAL
  de su contenido, en su linea, detras de la ultima - en el orden en que se
  crean, que es el que cuenta para msbuild (orden de documento: una que usa
  $(X) creada despues de X la ve). Medido el 22-oct-2026 con el IDE: cinco
  opciones nuevas de Project Options quedaron detras de VerInfo_Keys, en el
  orden en que se rellenaron; una que ya estaba no se movio. AElemento, el
  elemento ya compuesto (XmlElemento). AGrupo, uno con su etiqueta de cierre
  (no un <PropertyGroup/>). }
procedure AnadeAlGrupo(var AXml: string; const AGrupo: TGrupoXml; const AElemento: string);
{ Si ANombre es un evento de build o una opcion libre al compilador: texto
  que va a una linea de ordenes, que el build vacia (los eventos) o niega
  (las opciones) y que ninguna tool escribe en un .dproj (set-property lo
  niega). }
function EsTextoLibreDelBuild(const ANombre: string): Boolean;
{ Si ANombre es una propiedad del paquete de Android (APK_*): de los targets
  del IDE, que ningun proyecto escribe. El build que la lleve se niega
  (HazardScan) y set-property no la escribe (quitarla, si). }
function EsDelPaqueteDeAndroid(const ANombre: string): Boolean;
{ Quita de AXml cada <ATag> que haya, en cualquier grupo y con cualquier
  Condition, por el mismo recorrido con que HazardScan niega el build
  (ElementosDe): lo que el build niega donde este se quita donde este. Una
  dentro de otra igual se va con ella. AValores, lo que valian; False si no
  habia ninguna o el XML esta mal formado (no se toca). remove-property de
  una APK_* (2-dic-2026: la del grupo sin Condition tras los Import, la que
  mueve la carpeta del paquete, quedaba fuera del grupo de un build). }
function QuitaDondeEste(var AXml: string; const ATag: string; out AValores: TArray<string>): Boolean;
{ Quita de AXml cada <ATag> de un <PropertyGroup> que ninguna platform= ni
  config= de delphi_config nombra: la de un grupo que no es el de valores de
  un build del IDE (sin Condition, o con una propia: EsGrupoDeClave sobre las
  claves del proyecto, el juez de los grupos del IDE) y la que lleva su propia
  Condition en cualquier grupo. Es lo que remove-property sin platform ni
  config quita ademas de la base: el build la lee de ahi y no habia llamada
  que la quitara (revisor del diff de la 1.35, medido el 19-dic: CFG-139 con
  "a group with no condition"). AValores, lo que valian; False si ninguna. }
function QuitaDondeNingunBuildLlega(var AXml: string; const ATag: string; out AValores: TArray<string>): Boolean;
{ Si ANombre es una de las propiedades por las que los <Import> del IDE
  resuelven el fichero que cargan (RESERVED_IDE_IMPORT_PROPS: BDS, APPDATA,
  ProductVersion...): un proyecto nunca las define, el build que las lleve
  se niega (BUILD-019, RedefinedIdeImportProperty) y set-property no las
  escribe (la segunda barrera; revisor de seguridad del 21-oct-2026). }
function EsPropiedadReservadaDelIde(const ANombre: string): Boolean;
type
  { Lo que vale una Condition para un build: cierta, falsa, o no se sabe. }
  TVeredicto = (vSi, vNo, vNoSeSabe);

  { Lo que vale una propiedad al evaluar una Condition: sabida (puesta por un
    grupo que se aplica, o definida en el documento y aun no puesta: ''),
    dudosa (puesta por un grupo o un elemento que no se sabe si se aplica) o
    desconocida (msbuild la toma de fuera del documento: el entorno,
    rsvars.bat, la tabla del IDE, y la puerta no sabe que vale). Nunca vacia:
    dudosa, pero ninguno de sus valores posibles es '' (un '$(X)'=='' se sabe;
    revisor de correccion de la ronda 5 de la 1.35: la .hpp de un paquete que
    la declara negaba once proyectos reales). }
  TEstadoDeBandera = (eSabida, eDudosa, eDesconocida, eNuncaVacia);
  TBanderaDelBuild = record
    Valor: string;
    Estado: TEstadoDeBandera;
  end;
  TBuscaBandera = reference to function(const ANombre: string): TBanderaDelBuild;

{ Una Condition de un .dproj evaluada como la evalua msbuild para un build
  APlatform/AConfig, sobre lo PUESTO hasta ahi: '$(X)'!='' / '$(X)'=='' /
  '$(X)'=='v' / '$(X)'!='v' (sin distinguir mayusculas), 'and', 'or' y
  parentesis; $(Config) y $(Platform) valen lo pedido y las demas lo que los
  grupos anteriores dejaron en ABanderas (nombre=valor; '' si nadie la puso).
  Otra cosa - Exists(), una funcion de propiedad, un item, otro operador, otras
  comillas - es vNoSeSabe, y una bandera de ADudosas (puesta por un grupo o un
  elemento que no se sabe si se aplica) hace vNoSeSabe lo que la compare: lo
  que no se sabe se da por aplicado, una de mas es prudencia. Gramatica
  propia, UNA y declarada: el juez es msbuild, al que no se puede preguntar
  sin evaluar el proyecto antes de que la puerta lo juzgue (una Exists() en
  una condicion le haria mirar fuera de la jaula). No decide por el NOMBRE de
  la clave (Cfg_N) sino por lo que esta puesto: una bandera plantada en un
  grupo sin condicion, una configuracion hija que pone la de su madre o una
  clave renombrada en BuildConfiguration son grupos que msbuild lee
  (revisores del 21-oct-2026, medido). }
function EvaluaCondicion(const ACondicion, APlatform, AConfig: string;
  ABusca: TBuscaBandera): TVeredicto;
{ Para cada elemento de AElementos (los de ElementosDe) que esta en un
  PropertyGroup, lo que vale para el build APlatform/AConfig su Condition y
  la de su grupo, evaluadas como msbuild en orden de documento sobre lo que
  los grupos y elementos anteriores que se aplican dejan puesto (el ultimo
  gana): vNo si una de las dos es falsa, vNoSeSabe si ninguna es falsa y
  alguna no se sabe, vSi si las dos son ciertas; vSi tambien para lo que no
  esta en un PropertyGroup. Las propiedades dudosas (puestas por un grupo o
  un elemento que no se sabe si se aplica) hacen dudoso lo que las compare,
  y las que msbuild toma de fuera del documento - AExternas (la tabla con
  que el build expande) y el entorno del servidor - no se dan por vacias;
  una definida en el documento y aun no puesta vale ''; las GLOBALES del
  build (AGlobales: lo que pasa por /p:, que gana a lo escrito aun definido
  despues) son dudosas aunque el documento las ponga. Solo cuentan los
  PropertyGroup que cuelgan de la raiz: uno dentro de un Target o de
  ProjectExtensions no entra en la pasada de msbuild. Los valores se fijan
  expandidos, como msbuild al definirlos, y una comparacion coteja numeros y
  booleanos antes que texto, desescapando %XX (revisor E, medido el
  21-oct-2026 con el msbuild del IDE). EL juez de "este
  grupo se aplica a este build": para leer (EffectiveProperty: solo vSi
  cuenta) y para juzgar (la puerta del build: vNo no se juzga, lo demas si).
  Decidia por el NOMBRE de la clave (Cfg_N) y leia otra cosa que msbuild con
  una bandera plantada, una config hija o una clave renombrada (revisores
  del 21-oct-2026). }
function VeredictosDeElementos(const AXml, APlatform, AConfig: string;
  const AElementos: TArray<TElementoXml>; const AExternas, AGlobales: TArray<string>): TArray<TVeredicto>; overload;
{ Lo mismo, y ademas cada elemento EXPANDIDO como lo tiene msbuild donde lo
  lee (AExpandidos): el valor de una propiedad de un PropertyGroup con lo que
  las propiedades del documento valen EN ESE PUNTO (lo ultimo puesto antes
  por un grupo y un elemento que se aplican; vacio si el documento la define
  y aun no la puso; lo del proyecto sobre lo del entorno), y el Include de un
  item con lo que valen AL FINAL (msbuild evalua los items despues de todas
  las propiedades). Lo que el documento no sabe (AExternas, el entorno, lo
  que nadie define) queda escrito como $(Nombre) para quien lo sabe, y
  ADudosos[I] es el primer macro cuyo valor no se sabe (puesto por un grupo o
  un elemento que no se sabe si se aplica, o una global del build; '' si
  ninguno). EL expansor de lo que lee la puerta del build (1.22.0): tres
  agujeros medidos el 22-oct-2026 expandian con otro valor que el que dcc
  lee - el ultimo del documento, el de la tabla con la propiedad redefinida
  por el proyecto, el definido despues del uso. }
function VeredictosDeElementos(const AXml, APlatform, AConfig: string;
  const AElementos: TArray<TElementoXml>; const AExternas, AGlobales: TArray<string>;
  out AExpandidos, ADudosos: TArray<string>): TArray<TVeredicto>; overload;
{ True si ANombre es un nombre de propiedad de msbuild (letras ASCII, cifras, _
  y -): lo unico que vale dentro de un $() de un valor que el build lee (la lista
  blanca de la puerta, Lsp.BuildRunner.LecturasDelBuildDenegadas; 1.22.0).
  msbuild acepta el '-' en un nombre (medido el 22-oct-2026: $(My-Path) se
  expande), asi que la puerta no lo niega (H9). NO es EsNombreDeEtiqueta: una
  cifra o un '-' DELANTE valen en una referencia - $(1x) y $(-x) se expanden, a
  vacio, porque ningun elemento puede definirlos - y no en un elemento (medido
  el 27-oct-2026 con msbuild, V86 de la 1.23.1: dos preguntas, dos jueces). }
function EsNombreDeMacro(const ANombre: string): Boolean;
{ Los %XX de una cadena de msbuild como el caracter que nombran (%2E = '.'):
  msbuild desescapa un valor tras expandirlo, y la puerta de lecturas juzga lo
  desescapado (H3, 22-oct-2026). }
function DesescapaDeMsbuild(const S: string): string;
{ ...y su compositor, de lo unico que el servidor escribe asi: una opcion de dcc con su carpeta entre comillas dentro
  de un /p: que ya va entre ellas (-U%22C:\con espacios%22). ACarpeta, sin nada que msbuild lea: un % suyo, un $(,
  un ; - lo mira quien la da (Lsp.BuildRunner.DcpDeclaradaParaAparte) }
function OpcionDeDccConCarpeta(const AOpcion, ACarpeta: string): string;
{ Los trozos de un valor de lista del proyecto (a;b;c): partidos por ';', sin
  blancos alrededor y sin vacios. EL troceador de lo que lee la puerta del
  build - lo escrito y lo que expande un macro - que eran tres Split a pelo. }
function TrozosDeLista(const AValor: string): TArray<string>;
{ Las Condition de plataforma y config, como las escriben el IDE y el servidor
  en un grupo o en un elemento - EL nombrador, y CondicionDePlataformaYConfig
  su inversa -: '$(Platform)'=='X' (el ItemGroup de una plataforma en el
  .deployproj), con AConfig '$(Platform)'=='X' And '$(Config)'=='Y' (el
  manifiesto que genera el servidor), y ConfigCondition, '$(Config)'=='Y' (un
  DeployFile de una config). Se componian a mano en siete sitios. }
function DeployGroupCondition(const APlatform: string; const AConfig: string = ''): string;
function ConfigCondition(const AConfig: string): string;
{ EL escritor de una entrada <DeployFile> del .deployproj, como la escribe el
  IDE (sangrias de 8 y 12, un salto por linea, que PatchSaveConSuSalto deja
  como el del fichero); AConfig '' = sin Condition. Eran cuatro compositores
  a mano, cada uno con sus campos: el manifiesto que se genera, el de
  Android, la salida que se le anade y add-deployfile. Lo leen
  FindDeployEntries y TramosEnGrupo. }
function XmlDeployFile(const AInclude, AConfig, ARemoteDir, ARemoteName, AClase: string;
  AOperacion: Integer; ARequerido: Boolean): string;
{ EL escritor de un <ItemGroup Condition="..."> del .deployproj con sus
  entradas (las de XmlDeployFile, cada una con su salto) dentro: la apertura
  con su Condition, las entradas y el cierre con la sangria del IDE, sin la
  sangria de delante ni el salto del final (los pone quien lo coloca). Lo
  componian a mano cinco sitios: los dos manifiestos que genera el servidor,
  el hueco y el grupo nuevo de un manifiesto que se completa y add-deployfile
  (revisor del 21-oct-2026). Sin entradas, el vacio del IDE, auto-cerrado. }
function XmlGrupoDeDespliegue(const ACondicion, AEntradas: string): string;
{ AXml (un .deployproj) con AEntradas (de XmlDeployFile) en el grupo de
  APlataforma, '$(Platform)'=='X', como lo deja el IDE: el vacio que escribe
  (<ItemGroup .../>) se llena, en uno con otros ficheros van al principio, y
  sin ninguno se crea al final; '' si no tiene </Project>. Lo hacian a mano
  el completado del manifiesto (Lsp.BuildRunner.CompletaManifiesto) y
  add-deployfile, que creaba un grupo nuevo en cada llamada. }
function ConEntradasEnSuGrupo(const AXml, APlataforma, AEntradas: string): string;
{ La plataforma y la config que nombra una Condition de esas formas - la
  plataforma sola, la config sola, o las dos con And en cualquier orden, que el
  IDE escribe '$(Config)'=='Debug' And '$(Platform)'=='Win32' -, tal cual
  estan escritas ('' la que no nombra). False si la Condition es otra cosa: lo
  que no se sabe si se aplica no se da por aplicado. }
function CondicionDePlataformaYConfig(const ACondicion: string; out APlataforma, AConfig: string): Boolean;
{ La plataforma (con la grafia de las conocidas, y la que no lo es tal cual) de
  un ItemGroup del .deployproj; '' si su Condition no es de una plataforma. }
function PlataformaDeGrupoDeDespliegue(const ACondicion: string): string;

type
  { Un <DeployFile> de un .deployproj: su tramo, el ItemGroup que lo contiene,
    la plataforma de ese grupo ('' si su Condition no es de una) y la
    configuracion que lo aplica: la de su Condition, si no la de su grupo
    ('' = todas). ConfigIlegible: lleva una Condition propia que no se sabe
    leer, y entonces no es de ninguna (lo que no se sabe si se aplica no se da
    por aplicado). }
  TEntradaDelManifiesto = record
    Tramo: TTramoXml;
    Grupo: TGrupoXml;
    Plataforma, Config: string;
    ConfigIlegible: Boolean;
  end;

{ Los <DeployFile> de un .deployproj, cada uno con su grupo y la plataforma
  de este, en orden de documento. EL recorrido: estaba a mano en
  FindDeployEntries y en la vista de delphi_config, y lo pide el exe= de
  remote-run (lo que el proyecto despliega en esa plataforma). }
function EntradasDelManifiesto(const AXml: string): TArray<TEntradaDelManifiesto>;
{ El nombre con que una entrada llega al destino: su RemoteName, o el del
  fichero de su Include si no lo lleva (lo que nombra el exe= de remote-run). }
function NombreEnElDestino(const AXml: string; const AEntrada: TEntradaDelManifiesto): string;
{ Lo que el manifiesto despliega en APlataforma con OTRA configuracion y no
  con AConfig, por su sitio en el destino (RemoteDir y nombre): "nombre
  (Debug, ...)". Cada configuracion despliega su lista, como en el
  Deployment Manager, y add-deployfile anade a una (C de la 1.27). }
function SoloEnOtrasConfigs(const AXml, APlataforma, AConfig: string): TArray<string>;
{ Si A y B nombran el mismo fichero (o sitio) en un destino de APlataforma: en
  Windows como compara rutas la casa (SameFileName); fuera, tal cual, que
  Tool y tool son dos. EL juez del nombre en el destino: el sitio del
  manifiesto (SoloEnOtrasConfigs) y el exe= de remote-run, que comparaba sin
  mayusculas siempre y en Linux dejaba correr un fichero que el proyecto no
  despliega (revisor del paisaje de la 1.27, A4). }
function MismoNombreEnElDestino(const APlataforma, A, B: string): Boolean;
{ ...y la posicion de ANombre en ALista por ese juez; -1 si no esta. }
function PosicionEnElDestino(const APlataforma, ANombre: string; const ALista: TArray<string>): Integer;

{ ---- la seccion Deployment del .dproj: el Deployment Manager del IDE ----
  Lo que escribe el IDE al anadir un fichero en Project > Deployment y lo que
  lee para GENERAR el .deployproj al desplegar (medido con David el
  23-oct-2026; msbuild no la lee, lee el .deployproj): en
  ProjectExtensions/BorlandProject/<Deployment Version="5">, una <DeployFile
  LocalName Configuration Class> por fichero, configuracion y plataforma, con
  su <Platform Name>: RemoteDir solo si no es el de su clase, en la forma
  .\sub\; RemoteName; Overwrite. }
type
  { Una <Platform> de verdad (la pseudo 'All Platforms' no) de una
    <DeployFile> de la seccion, con lo de su entrada; Entrada y Plat, sus
    tramos; Plataformas, cuantas de verdad lleva la entrada. }
  TDespliegueDelProyecto = record
    LocalName, Config, Clase, Plataforma, RemoteDir, RemoteName: string;
    Entrada, Plat: TTramoXml;
    Plataformas: Integer;
  end;

{ EL lector de la seccion: cada <Platform> de verdad de cada <DeployFile>, en
  orden de documento. }
function DesplieguesDelProyecto(const AXml: string): TArray<TDespliegueDelProyecto>;
{ EL escritor de una <DeployFile> de la seccion como la escribe el Deployment
  Manager, con su <Platform>; ARemoteDir '' = el de su clase (no se
  escribe), y ARemoteName '' tampoco (el del fichero: el de un recurso, W24 de
  la 1.35). ASangria, la de la <DeployFile>; sin salto al final. }
function XmlDeployFileDelProyecto(const ALocalName, AConfig, AClase, APlataforma,
  ARemoteDir, ARemoteName, ASangria: string): string;
{ AXml con esa <DeployFile> donde la pone el IDE: entre las demas por su
  LocalName (en orden ordinal, medido), y la seccion <Deployment Version="5">
  creada al final de <BorlandProject> si no la hay (un .dproj de
  delphi_create no la trae). False si no hay <BorlandProject>. }
function ConDespliegueDelProyecto(const AXml, ALocalName, AConfig, AClase, APlataforma,
  ARemoteDir, ARemoteName: string; out AXmlNuevo: string): Boolean;
{ La carpeta del destino en que el IDE deja una entrada de APlataforma al
  generar el .deployproj, con su barra final: la raiz del proyecto en esa
  plataforma (su <ProjectRoot>, $(PROJECTNAME) = AProyecto; sin el,
  AProyecto) y la carpeta de la entrada sin su .\ o, sin ella, la de su clase
  (<DeployClass>): .\data\ -> Proyecto\data\ (medido en un .deployproj que
  genero el IDE). La comparten el .deployproj que se escribe y la vista. }
function DestinoDeDespliegue(const AXml, AProyecto, APlataforma, AClase, ARemoteDir: string): string;

type
  { Un trozo de un texto escrito: AEscrito[Ini .. Fin - 1]. }
  TTrozoEscrito = record
    Ini, Fin: Integer;
  end;

{ Las rutas de los Exists('...') de una Condition tal como esta ESCRITA (con
  sus entidades), por su posicion en ella: la otra parte de la gramatica de
  condiciones de msbuild que lee el servidor, junto a
  CondicionDePlataformaYConfig. La mudanza re-apunta asi el .optset que
  importa un .dproj; era una regex Exists\('...'\) sobre el texto entero. }
function RutasDeExists(const AEscrita: string): TArray<TTrozoEscrito>;
{ Quita AXml[AIni .. AFin - 1] y, si eso ocupaba su linea solo, la linea con
  ello: sus blancos de delante y el salto que la precede. Lo escribian a mano,
  de tres maneras, remove-searchpath, set-sdk / set-profile y
  remove-deployfile (D3 de la auditoria de la 1.20.1). }
procedure QuitaConSuLinea(var AXml: string; AIni, AFin: Integer);

{ ---- .dproj reading ---- }

{ Reads a .dproj file. Missing file / unreadable -> empty record (all fields
  blank), never raises. }
function ReadDproj(const ADprojPath: string): TDprojInfo;
{ ...lo mismo de un texto ya leido: quien lee el .dproj una vez para varias
  preguntas (los ajustes del motor) no lo lee dos. }
function InfoDeDproj(const AXml: string): TDprojInfo;
{ Un .dproj que no CIERRA su <Project>: un upload cortado (Hermes, 21-oct-2026:
  el bloque <Platforms> va al final y el build decia BUILD-046 "plataforma no
  habilitada") o una edicion a medias. GRAMATICA PROPIA, declarada: el juez
  seria MSXML, el cargador del IDE, que es oraculo en tests/python/test_oraculo_xml y
  no entra en el servidor (decision del 17-oct-2026); esta pregunta - abre la
  raiz y no la cierra - es la unica que se hace aqui, y UNA vez. }
function DprojIncompleto(const AXml: string): Boolean;
{ El SELECTOR de ATag (Config o Platform): el primer <ATag Condition="...">X</ATag>
  sin value, lo que el IDE y msbuild compilan mientras nadie pide otro. EL
  lector (ReadDproj) y el sitio donde escribe set-active. False si no hay. }
function SelectorDe(const AXml, ATag: string; out ATramo: TTramoXml): Boolean;
{ ...y su escritor: <ATag Condition="'$(ATag)'==''">AValor</ATag>, como lo
  escribe el IDE (delphi_create; set-active cambia el valor en su sitio). }
function XmlSelector(const ATag, AValor: string): string;

type
  { Una plataforma del bloque <Platforms>: <Platform value="Win64">True</Platform>.
    Nombre, su value (desescapado); su valor esta en AXml[Tramo.Ini ..
    Tramo.Fin - 1], para reescribirlo en su sitio. }
  TPlataformaDelBloque = record
    Nombre: string;
    Activa: Boolean;
    Tramo: TTramoXml;
  end;

{ El bloque <Platforms> (el primero); False si el .dproj no lo tiene. }
function BloqueDePlataformas(const AXml: string; out ABloque: TTramoXml): Boolean;
{ Las plataformas que declara el .dproj, en orden de documento: EL lector del
  bloque (ReadDproj, add-platform, remove-platform). El nombre y si esta
  activa salen del MISMO elemento (R6-A), y el selector
  <Platform Condition="...">X</Platform>, que no lleva value, no es una. Eran
  un Pos de '<platform value="' en ReadDproj y otro, con su formato, en cada
  editor de Mcp.Tools.Config. }
function PlataformasDelBloque(const AXml: string): TArray<TPlataformaDelBloque>;
{ ...y su escritor: <Platform value="X">True</Platform> (o False). }
function XmlPlataformaDelBloque(const APlatform: string; AActiva: Boolean): string;

type
  { Una clave de un <VerInfo_Keys> (FileVersion=1.0.0.0;minSdkVersion=23;...):
    su nombre tal cual y su valor, escrito, en AXml[Ini .. Fin - 1]. }
  TClaveDeVersion = record
    Nombre: string;
    Ini, Fin: Integer;
  end;

{ Las claves de cada <VerInfo_Keys> de AXml, en orden de documento: EL lector
  (set-version, el manifiesto de Android). Buscar FileVersion= en todo el
  texto no es leer una clave: set-version reescribia tambien lo que dijera un
  evento de build, y el manifiesto preguntaba por minSdkVersion en cualquier
  sitio del .dproj. }
function ClavesDeVersion(const AXml: string): TArray<TClaveDeVersion>;
{ ...si AClave es una clave de ALGUN <VerInfo_Keys> del proyecto, el de
  cualquier plataforma (sin mirar mayusculas): un nombre que el IDE escribe
  ahi no es una propiedad del .dproj. set-property (2-dic-2026: escribia un
  <FileVersion> suelto que nada lee) y el minSdkVersion del manifiesto. }
function EsClaveDeVersion(const AXml, AClave: string): Boolean;
{ ...y el valor de AClave en el <VerInfo_Keys> que lee el build APlatform /
  AConfig (EffectiveProperty, como msbuild), la primera con ese nombre; False
  si ese build no la lleva. El FileVersion de view, y get-property de una
  clave, que decia "not set" de la version recien escrita (Hermes, test
  completo de la 1.30.1). }
function ClaveDeVersionDelBuild(const AXml, AClave, APlatform, AConfig: string;
  out AValor: string): Boolean;

{ EL .dproj de lo que nombra el agente: el de al lado de un .dpr o un .dpk,
  y cualquier otra cosa tal cual (la tool decide si es un proyecto). Solo
  cambia la extension: ni completa ni normaliza la ruta, quien la necesite
  entera la pide aparte. delphi_config resolvia el .dpr y delphi_build lo
  rechazaba con BUILD-016 diciendo que no era un proyecto (Hermes, validacion
  de la 1.16.0), y la regla estaba escrita a mano en diez sitios. }
function DprojDe(const AProject: string): string;
{ Su inversa: la FUENTE PRINCIPAL de un .dproj - el .dpr de al lado, o el
  .dpk si no hay .dpr y si hay .dpk (un paquete; lo decide el disco) - y
  cualquier otra cosa tal cual. Estaba escrita a mano en tres sitios (el
  filtro de directivas del build, el de delphi_test y el lector del
  scaffold; 2.2 de la 1.18.0), y el paquete solo lo sabia
  ResolveProjectPair: un form en un paquete dado por su .dproj se juzgaba
  como el de un programa de consola (P9 de la segunda revision de la
  1.17.0). }
function DprDe(const AProject: string): string;
{ LO QUE COMPILA un proyecto: cada <MainSource> de su .dproj (con cualquier
  Condition), resuelto desde su carpeta como lo lee msbuild (RutaDesde), solo
  si es un .dpr o un .dpk (el <MainSource>MainSource</MainSource> de
  DelphiCompile es un metadato) y sin repetir; sin ninguno, el de al lado por
  su nombre (DprDe). Un .dpr o .dpk dado, el mismo. Es la pregunta de las
  puertas del build, de add-unit, de la huella del motor y de delphi_test, que
  preguntaban a DprDe (el NOMBRE del .dproj): un .dproj con
  <MainSource>Otro.dpk</MainSource> y sin AppType dejaba su .bpl y su .dcp en
  las carpetas globales del IDE, fuera de las raices (R1 de los revisores de
  la 1.33, medido: dcc64 con -LE/-LN de Public\...\Bpl). DprDe se queda para
  lo que se CREA y de respaldo de esta. }
function FuentesDelProyecto(const AProject: string): TArray<string>;
{ ...y la primera: la que compila en la practica (el IDE escribe una, sin
  Condition). }
function FuentePrincipalDe(const AProject: string): string;
{ La de UN build (APlatform y AConfig ya resueltos): el <MainSource> que ESE build
  le da a msbuild (PropiedadDelProyecto, como el nombre de su binario), si es un
  .dpr o un .dpk; si no, FuentePrincipalDe. Un .dproj escrito a mano con un
  MainSource por configuracion compilaba uno y delphi_test juzgaba y lanzaba el
  otro (C4 del revisor del paisaje de la 1.35). }
function FuentePrincipalDelBuild(const AProject, APlatform, AConfig: string): string;
{ La carpeta de un .dproj, la de su build: msbuild corre en ella y desde ella lee
  lo relativo del proyecto. Se escribia a mano (GetDirectoryName o ExtractFileDir
  de GetFullPath) unas veinte veces (C9 del revisor del paisaje de la 1.35). Lanza
  si la ruta no parsea, como GetFullPath. }
function CarpetaDelDproj(const ADproj: string): string;
{ Si el .dproj AProject y su fuente principal (FuentePrincipalDe) se llaman distinto. msbuild
  nombra lo que genera por el NOMBRE del .dproj ($(MSBuildProjectName) en
  CodeGear.Delphi.Targets: el .res, el binario, el .cmds) y la directiva R *.res de la fuente pide
  el de SU nombre: el build falla con E1026 (medido el 18-dic-2026 en el dirigido de la 1.35
  con Qwen4 por Hermes, y aqui: Uno.dproj renombrado a UnoB.dproj hace UnoB.res y Uno.dpr
  pide Uno.res; igual en la 1.34.0). El IDE no los separa: Save Project As renombra los dos
  (delphi_config save-as). AFuente, el nombre de su fichero; False sin fuente, si no se lee
  o si se llaman igual. Lo preguntan delphi_move y delphi_copy (NotaDeMudanza) y el build
  que falla }
function ProyectoConOtroNombreQueSuFuente(const AProject: string; out AFuente: string): Boolean;
{ Lo que EL PROYECTO declara para un build (PlatformSDK, Profile, MainSource...):
  la propiedad que lee ESE build, plataforma Y config, por EffectiveProperty. ''
  si no lo declara o el .dproj no se lee. EL lector de una propiedad de un build
  (vivia en Lsp.BuildRunner, para el SDK y el perfil). }
function PropiedadDelProyecto(const ADproj, APlat, AConfig, ATag: string): string;
{ El <MainSource> tal como lo escribe el proyecto cuyo nombre (sin extension)
  es ANombre; '' sin ninguno. save-as lo buscaba a mano en dos sitios (P4 de
  los revisores de la 1.33). }
function MainSourceConNombre(const AXml, ANombre: string): string;
{ La FUENTE PRINCIPAL de un proyecto por su extension: su programa (.dpr) o
  su paquete (.dpk). EL predicado de DprojDe y de quien pregunta "es el .dpr
  o el .dpk": estaba escrito a mano en cinco sitios (R1 del censo de Fable,
  depuracion de la 1.23). }
function EsFuentePrincipal(const APath: string): Boolean;
{ Lo que una tool acepta como PROYECTO: su .dproj o su fuente principal (.dpr,
  .dpk); un .groupproj es un grupo, otra cosa. Eran seis listas a mano, y la
  de delphi_test dejaba fuera el .dpk mientras su negativa (CFG-033) lo daba
  por bueno (R1 del censo de Fable). }
function EsProyectoOSuFuente(const APath: string): Boolean;

{ LA configuracion de un build, un test o lo que delphi_config escribe para
  una: la pedida (ARaw) o, sin ella, la seleccionada del proyecto
  (ConfigPorDefecto), juzgada, y con el nombre que declara en AConfig ('' o
  la negativa). Aceptar una que no tiene compilaba en Win64\<Inventada>\ con
  los ajustes de Base (medido el 2026-08-25 en test y el 27-sep en build).
  Antes que la lista, el NOMBRE (NombreDeConfigNoValido): el valor va a la
  linea de msbuild, y ni un proyecto sin configuraciones ni uno que declara
  un nombre raro lo hacen seguro (4.8, revision de la 1.18.1). Base, su
  negativa propia (CFG-120). Un proyecto que no declara ninguna (anterior a
  las plataformas) admite un nombre valido, como msbuild. La seleccionada que
  no declara lo dice (CFG-121): "no existe" de algo que el agente no habia
  pedido no se entendia (revision del 18-oct-2026). UN juez: eran
  ConfigDesconocida (build y test) y ConfigDeclarada (config), que negaba con
  la lista vacia lo que el build aceptaba, con su propio CFG-116, y
  add-deployfile tomaba la seleccionada sin juzgarla (Fable, 1.22.2). }
function ConfigDelBuild(const AInfo: TDprojInfo; const ARaw: string; out AConfig: string): string;

{ El nombre de una configuracion que puede llegar a la linea de msbuild del
  build (/p:Config=): letras, digitos, espacio, ".", "_" y "-". UNA
  definicion para la puerta (Lsp.JuecesDeArgumentos.BuildArgDenied) y el fondo
  (ConfigDelBuild); '' no es un nombre malo (es "la de por defecto"). }
{ Los cuatro targets de delphi_build, con SU nombre: la puerta los admite
  (BuildArgDenied) y el build elige entre ellos el que va a /t: (UNA lista,
  dos lectores; punto 3 del build, 1.19.0). }
const
  TARGETS_DE_BUILD: array[0..3] of string = ('Build', 'Make', 'Clean', 'Deploy');

function NombreDeConfigNoValido(const AConfig: string): Boolean;

{ La negativa de una plataforma que el proyecto no declara o tiene
  desactivada ('' = la declara activa). Lo que compila un agente lo tiene que
  compilar igual el operador al abrir el proyecto en el IDE, sin
  reconfigurar nada (David, 6-oct-2026): msbuild compilaba Linux64 de un
  proyecto que no la declaraba, sin sus ajustes de plataforma, y el IDE no la
  mostraba (medido; el GuiProbe de Hermes "perdio" asi una plataforma que
  nunca tuvo). delphi_config add-platform / remove-platform las declaran.
  ADesactivadaVale: para CONFIGURAR, una declarada y desactivada vale - queda
  con sus ajustes para cuando add-platform la active (remove-platform la deja
  asi) -; lo que no vale es escribir para una que el proyecto no tiene (un
  grupo de Android64 en un proyecto solo de Windows: A14 de la 1.23). }
function PlataformaNoDeclarada(const AInfo: TDprojInfo; const APlatform: string;
  ADesactivadaVale: Boolean = False): string;

{ Las plataformas de paclient, para los mensajes que las ensenan: las de
  PACLIENT_PLATFORMS, la misma lista que valida (estaban copiadas a mano). }
function PaclientPlatformsList: string;
{ ...y LA de la lista que es AValor, con su grafia (Linux64), o '' si no es
  ninguna: sin mayusculas y ORDINAL (SameText: solo pliega ASCII). La puerta
  (Lsp.JuecesDeArgumentos.PAServerArgDenied) la juzgaba con MatchText - el locale, que da por
  igual 'Linu' + U+02E3 + '64', la x volada - y add-profile la buscaba con
  SameText: la puerta la aprobaba, add-profile no la encontraba y el perfil
  nacia con la plataforma por defecto (C4 del cierre de la 1.28, medido: de 6 a
  15 caracteres asi por plataforma). Un juez para los dos. }
function PlataformaDePaclient(const AValor: string): string;

type
  { El sistema de una plataforma de Delphi: lo que decide la extension del
    binario, el lanzador de PAServer, si despliega por PAServer o por adb...
    Lo dice UNA tabla (PLATAFORMAS, en la implementacion); era
    StartsWith('Win'), StartsWith('Android')... en ~20 sitios (censo de
    jueces del 18-oct-2026, lote 2). }
  TSistemaDePlataforma = (spDesconocido, spWindows, spMacOS, spLinux, spAndroid, spIOS);

{ True when APlatform is one that never needs a remote profile/SDK (it builds
  natively on this Windows host): las de Windows. }
function IsLocalPlatform(const APlatform: string): Boolean;

{ La plataforma que se le da al motor para un proyecto que tiene APlatform
  seleccionada: la misma si la tabla dice que el motor la sirve (Win32,
  Win64); si no, Win32 - Code Insight es un front-end de Windows, y
  delphi_symbols parsea como el compilador de Windows. Por su nombre en la
  tabla. }
function PlataformaParaElMotor(const APlatform: string): string;

{ El sistema de APlatform; spDesconocido si no es una plataforma de Delphi. }
function SistemaDePlataforma(const APlatform: string): TSistemaDePlataforma;

{ El sistema del PAServer que despliega APlatform: el suyo, salvo iOS, que
  despliega por el PAServer de un Mac (paclient no conoce otra plataforma de
  Apple que OSX64), y Android, que no despliega por PAServer (el .apk se hace
  aqui y delphi_adb lo instala): spDesconocido. Un perfil sirve a una
  plataforma si su Profile_platform es de este sistema. }
function SistemaDelPAServer(const APlatform: string): TSistemaDePlataforma;

{ True si un binario de APlatform corre en ESTA maquina, que es lo que hace
  delphi_test: de Windows y de una arquitectura que este Windows ejecuta, y
  eso lo dice Windows (GetMachineTypeAttributes). Un WinARM64EC compila aqui
  pero no corre en un x64: reventaba con 0xC0000005 y la respuesta culpaba al
  runner (medido el 18-oct-2026). }
function CorreEnEstaMaquina(const APlatform: string): Boolean;
{ Las plataformas que CorreEnEstaMaquina deja correr aqui, unidas por ', ':
  lo que dicen TEST-001 y CFG-118, que decian "Win32 and Win64" a mano
  (Win64x corre en un x64, y WinARM64EC en un ARM; octava pasada de Fable). }
function PlataformasQueCorrenAqui: string;

{ La extension del ejecutable de APlatform, la ExeExt de los targets
  (CodeGear.Common.Targets): '.exe' en Windows, '.so' en Android, '' en el
  resto (un ELF de Linux, el binario de macOS y de iOS). }
function ExtensionDeEjecutable(const APlatform: string): string;

{ La carpeta del .apk donde van las librerias nativas de APlatform
  (library\lib\<abi>\); '' si no es de Android. La componian a mano el
  manifiesto de Android y add-deployfile, con el ABI escrito en cada uno. }
function CarpetaDeLibreriasDelApk(const APlatform: string): string;

{ El nombre con el que el .apk lleva y carga el binario de AProyecto:
  lib<proyecto>.so, el que recogen los targets ($(DllPlatformPrefix)
  $(MSBuildProjectName).so, CodeGear.Delphi.Targets). Es otro hecho que el
  fichero que deja el build (NombreDelBinario: con OutputExt, lib<p>.<ext>). }
function LibreriaDelApk(const AProyecto: string): string;

{ EL paquete que deja el Deploy de Android de APlatform/AConfig, como lo
  compone el juez (CodeGear.Deployment.targets 254-269 y 338-340,
  APK_FILENAME): la carpeta del binario de ESE build (SalidaDelBinario, el
  DCC_ExeOutput efectivo: set-output la mueve) + su PROJECTNAME (o ABase) +
  \bin\ + ABase + .aab en el build de tienda (BT_BuildType=AppStore) de la
  plataforma que lo da (AabEnTienda), .apk en el resto. Relativa si la salida
  lo es; '' fuera de Android. Se componia a mano en Plataforma\Config\: tras
  un set-output, el build declaraba el .apk VIEJO de antes (V117 de la
  1.23.1, medido). }
function PaqueteDeAndroid(const ADprojXml, ADir, ABase, APlatform, AConfig: string): string;

{ The CANONICAL set of Delphi target platforms. add-platform validates
  against this: a platform name is a fixed, known token, so anything else is
  rejected outright - which also makes it impossible to inject XML into the
  .dproj through the platform name (measured RCE vector, field round 5).
  Returns the correctly-cased canonical name, or '' if unknown. }
function CanonicalPlatform(const AName: string): string;

{ La plataforma -nombre canonico, el del .dproj, delphi_build y los .sdk
  (Profile_platform)- de una clave Library del registro del IDE. Iguales
  salvo UNA: el IDE llama Android32 a la clave Library de la plataforma que
  el proyecto, los .sdk y la carpeta lib\android llaman Android (medido en el
  registro el 14-oct-2026). '' si la clave no es una plataforma conocida.
  (M4 del revisor de cierre: platforms la preguntaba por el nombre de la clave
  y decia "needs a PAServer profile + SDK" con su .sdk puesto.) }
function PlataformaDeClaveLibrary(const AClave: string): string;

{ Como se llama, para quien lo lee, lo de una clave Library: su plataforma, o
  la clave misma si no es una plataforma conocida (platforms la escribia a
  mano; components ensenaba la clave, Android32: V198 de la 1.23.1). }
function NombreDeClaveLibrary(const AClave: string): string;

{ La lista de plataformas validas, para los mensajes que la ensenan: la
  misma que valida CanonicalPlatform (estaba copiada a mano en tres textos
  con 11 nombres mientras el validador aceptaba 13). }
function KnownPlatformsList: string;
{ Esas plataformas, una por elemento: la carpeta de salida de cada una que el
  .gitignore de un proyecto nuevo ignora (nombraba 6 de las 13 a mano: V213). }
function PlataformasConocidas: TArray<string>;
{ LA negativa de un nombre que no es una plataforma de Delphi, con las validas:
  la de toda tool que recibe una (la puerta y el build, delphi_config). Eran
  cinco textos y cinco codigos para el mismo hecho (BUILD-003, CFG-007,
  CFG-024, CFG-078, CFG-082; A14 de la 1.23). }
function NegativaDePlataforma(const ARaw: string): string;
{ ...y la pregunta entera: la plataforma que nombra ARaw (CanonicalPlatform, la
  lista blanca) en APlataforma, o esa negativa (tambien de ARaw vacio: quien
  admite que falte lo mira antes). Vivia en Mcp.Tools.Config
  (PlataformaDelComando) y estaba reescrita en delphi_components y en el build
  (C7 del revisor del paisaje de la 1.35). }
function PlataformaPedida(const ARaw: string; out APlataforma: string): string;
{ La de un build: la pedida y, sin pedirla, la del proyecto (como el IDE y
  msbuild: hasta la 1.15 era Win32 a fuego). Estaba en el build, en delphi_test
  y en delphi_config (C7 de la 1.35). }
function PlataformaDelBuild(const APedida: string; const AInfo: TDprojInfo): string;

{ Una carpeta RELATIVA al proyecto, apta para acabar escrita DENTRO de un
  .dproj o de un .dpr: nombre simple o con niveles (Compiled, bin\out,
  Dominio\Modelos), sin unidad ni ruta absoluta, sin "..", y solo con
  caracteres de una lista blanca - para que nada pueda inyectarse en el XML
  del .dproj como hizo R5-B. Devuelve el token limpio en AClean.

  Vivia en Mcp.Tools.Config, privada, para set-output. Se sube aqui el
  2026-09-21 porque delphi_create necesita EXACTAMENTE la misma regla para la
  subcarpeta donde crea una unit (su ruta acaba en DCCReference Include=".."
  y en el in '..' del .dpr): iba a escribirse una hermana a mano, SIN la
  lista blanca. Lo paro David: "cuidado que no exista ya algo parecido". }
function ValidOutputFolder(const AFolder: string; out AClean: string): Boolean;

const
  { LISTA QUE IMITA A UN JUEZ, declarada: the platforms paclient.exe accepts
    for --platform=. Its own help lists exactly these (measured 2026-10-31), but
    it answers only in prose, so asking it would be more fragile than this. A
    platform an update adds is refused here until it is written down. Narrower
    than CanonicalPlatform - Android deploys without PAServer. One definition,
    shared by the gate and delphi_paserver. }
  PACLIENT_PLATFORMS: array[0..4] of string =
    ('Win32', 'Win64', 'WinARM64EC', 'OSX64', 'Linux64');

  { LISTA QUE IMITA A UN JUEZ, declarada (test_paisaje, LISTAS_QUE_IMITAN; L8 de la
    revision 3 de la 1.35): el juez son las opciones de tipo carpeta del dcctask.xml de
    la instalacion, dentro de Borland.Build.Tasks.Delphi.dll, que no se lee desde aqui.
    Las propiedades con las que dcc decide DONDE deja lo que produce:
    -E exe/dll, -NU dcu, -LE bpl, -LN dcp, -NH hpp, -NO obj, -NB bpi. UNA
    lista: la puerta del build (BuildOutputDirs) y la mudanza, que las
    re-apunta (estaba repetida en Lsp.ProjectUnits, revision 26-sep). Y
    BRCC_OutputDir, donde los targets dejan el .res de version y el de cada
    .rc: no estaba, y un .dproj que la apuntaba fuera de las raices escribia
    alli su P.res (medido el 14-oct-2026, 1.18.3). Y -NX, DCC_XMLOutput, la de la
    documentacion XML: tampoco estaba, y dcc escribe alli un <unidad>.xml por unidad
    (medido el 17-dic-2026: F2039 al crear xmlsale\ULib.xml; revisor de build de la
    1.35). }
  BUILD_OUTPUT_TAGS: array [0 .. 8] of string = (
    'DCC_ExeOutput', 'DCC_DcuOutput', 'DCC_BplOutput', 'DCC_DcpOutput',
    'DCC_HppOutput', 'DCC_ObjOutput', 'DCC_BpiOutput', 'BRCC_OutputDir', 'DCC_XMLOutput');

  { La carpeta de salida que el IDE escribe en un proyecto nuevo (Output
    directory; la de unidades cuelga de ella): UN literal para quien la
    supone cuando el proyecto no declara nada (ResolveBuildOutput,
    BuildOutputDefault), para quien la restaura (delphi_config set-output
    default) y para quien la escribe (Lsp.Scaffold). }
  IDE_OUTPUT_DEFAULT = '.\$(Platform)\$(Config)';
  { ...y la de las .dcu que escribe la CASA (delphi_create y set-output
    default): una carpeta dcu debajo de la del binario, que delphi_package no
    empaqueta. NO es la del IDE: sus plantillas (ObjRepos de la 37.0, siete
    .dproj) dejan las .dcu en la misma carpeta que el binario (medido el
    8-nov-2026). Estaba escrita en los dos (WHEN SEEN de F1 de la 1.29) }
  SALIDA_DCU_POR_DEFECTO = IDE_OUTPUT_DEFAULT + '\dcu';

  { Las salidas que el build SUPLE cuando el proyecto no las declara para esa
    plataforma/config (David, 21-oct-2026: un proyecto real de veinte anos
    compilaba en el IDE y aqui no): sin ellas dcc deja los .dcu junto a cada
    fuente - los de un componente instalado, en su carpeta de Program Files
    (medido ese dia: 14 .dcu de un componente) - y el .bpl y el .dcp en las
    carpetas globales del
    IDE. La .hpp (salida C++) tambien, desde la 1.30 (David, 30-nov-2026): un
    paquete NUEVO del IDE trae DCC_CBuilderOutput=All y ninguno compilaba aqui
    sin tocar su .dproj (BUILD-030, informe de Fable en la VM, 27-nov). }
  SALIDAS_QUE_SUPLE_EL_BUILD: array [0 .. 3] of string = (
    'DCC_DcuOutput', 'DCC_BplOutput', 'DCC_DcpOutput', 'DCC_HppOutput');

  { La propiedad por la que los targets del IDE pasan a dcc opciones tal cual (AdditionalSwitches,
    CodeGear.Delphi.Targets). Por ella lleva --lsif una compilacion aparte (Lsp.BuildRunner.RunMsBuild con AAparte: el
    juez de un rename), como global de la orden: medido el 25-dic-2026, da el mismo indice que dcc lanzado a mano }
  PROPIEDAD_DE_OPCIONES_DE_MAS = 'DCC_AdditionalSwitches';

{ Value of <ATag>...</ATag> in a small TRUSTED XML (our own .profile/.sdk
  files, written by paclient or by this server). Not a general parser on
  purpose. One definition, shared by delphi_paserver, delphi_adb and
  remote-run. Ya desescapado, como AllTagValues: la inversa de XmlElemento. }
function TagValue(const AXml, ATag: string): string;


{ El valor EFECTIVO de ATag para un build APlatform/AConfig, como lo evalua
  msbuild: los grupos que se aplican a ese build - EL juez de la puerta,
  VeredictosDeElementos: las Condition evaluadas en orden de documento sobre
  lo que los grupos anteriores dejan puesto, no por el nombre de la clave -,
  en orden de documento, el ultimo que la fija gana, y un $(ATag) dentro del
  valor es lo que valia hasta ahi (<DCC_Define>DEBUG;$(DCC_Define)</DCC_Define>,
  como escribe el IDE los defines de cada configuracion). Para LEER solo
  cuenta lo cierto: un grupo o un elemento cuya Condition no se sabe (un
  nombre de fuera, una funcion) no se da por declarado; la puerta, en cambio,
  lo juzga. El juez de las propiedades por grupos: la salida, el SDK, el
  perfil, los paquetes, los ajustes del motor y get-property. Una
  configuracion que hereda de otra que no es Base SI lee los grupos de esa
  otra, como msbuild: su definidor pone la clave de la madre (medido el
  21-oct-2026 con msbuild, G11 de test_build_grupos_1215). }
function EffectiveProperty(const AXml, ATag, APlatform, AConfig: string): string;
{ Las propiedades del documento que AValor usa ($(X)) y que msbuild lee
  VACIAS en el elemento ATag que lo lleva (en un PropertyGroup de la raiz,
  con ese valor), para el build APlatform/AConfig: ninguna definicion de X
  que se aplique antes de el y alguna despues - msbuild lee un .dproj de
  arriba abajo y fija cada valor al definirlo -, por EL juez de la puerta
  (VeredictosDeElementos). Ni la de ATag (la herencia que escribe el IDE) ni
  lo que el documento no define. Un set-property que cambia un valor en su
  sitio lo puede dejar encima de la X que usa: F2613 sin aviso (Opus en
  Hermes, 22-oct-2026). }
function UsadasAntesDeDefinirse(const AXml, ATag, AValor, APlatform, AConfig: string): TArray<string>;

type
  { Una entrada del search path de un proyecto: tal como esta escrita (ya
    desescapada) y resuelta contra la carpeta del .dproj. Carpeta = '' si
    no se deja resolver (lleva caracteres que no son de ruta). }
  TRutaDeBusqueda = record
    Escrita: string;
    Carpeta: string;
  end;

{ Las entradas del search path (DCC_UnitSearchPath) de un .dproj, en orden
  de documento, sin las vacias ni las que llevan una macro sin resolver: una
  macro se resuelve con LA tabla del proyecto (MacrosDelProyecto, la del motor
  y de add-searchpath: $(MSBuildProjectDirectory)\..\Comun la compila dcc y
  se saltaba aqui; C2 del revisor del paisaje de la 1.35), y la plataforma y la
  configuracion, que aqui no se saben, la dejan sin resolver.
  Si existen o si se pueden leer lo decide quien llama. Era el mismo bucle
  escrito tres veces: el informe de fix-references, delphi_projects y los
  proyectos que compilan contra una carpeta (26-sep-2026). }
function RutasDeBusqueda(const ADprojPath, AXml: string): TArray<TRutaDeBusqueda>;
{ True si una entrada del search path de ADprojPath (AXml, su texto) es la
  carpeta ADir: el proyecto compila contra las unidades de alli aunque no las
  liste. La pregunta de las referencias (los proyectos que consumen una
  carpeta) y la de que proyecto sirve a una unidad (Lsp.Session.FindDproj). }
function BuscaEnCarpeta(const ADprojPath, AXml, ADir: string): Boolean;

{ Whether a project would EXECUTE a shell during a build: a custom MSBuild
  <Target> or <Exec> task (with or without an XML namespace prefix), a
  non-empty RAD Studio build-event command, or an <Import> of anything that is
  not one of the IDE's own targets files. A stock RAD Studio project has none
  of these. Their presence turns "build" into "run", which a compile-only
  server must refuse unless the operator opted into execution.

  Imports are FOLLOWED: an import that resolves to a readable file inside the
  project is scanned too, recursively. Field round 8 defeated a rule that only
  looked at the .dproj by importing "$(MSBuildProjectDirectory)\payload.targets"
  - macro-based, so it passed a naive macro check, while resolving to a file
  uploaded right next to the project. Only the IDE's own imports are trusted
  without reading them; anything unresolvable is refused rather than assumed
  harmless.

  AProjectPath is the .dproj being built (used to resolve the imports).
  Returns the offending construct, or '' when the project is safe to build. }
{ AIgnoreBuildEvents: no contar los eventos pre/post build (firma, copia):
  delphi_build los SALTA en vez de rechazar el proyecto, vaciandolos en la
  linea de msbuild, y lo dice (David, 24-sep-2026: "una cosa es compilar la
  version final, otra poder trabajar y ejecutar mientras tanto"). }
function DprojBuildHazard(const AXml, AProjectPath: string;
  AIgnoreBuildEvents: Boolean = False): string; overload;
{ ...contando como evento solo los de AEventos: si tenia texto uno de los que
  EJECUTAN los targets del IDE (el aviso BUILD-018, V18 de la 1.23.1) }
function DprojBuildHazard(const AXml, AProjectPath: string;
  const AEventos: TArray<string>): string; overload;
{ Los eventos de build de RAD Studio, como los escribe el IDE: un texto de
  shell que delphi_build vacia por /p: (BUILD-018) y DprojBuildHazard juzga;
  no son rutas. UNA lista: la orden de msbuild y sus globales salen de ella
  (V18 de la 1.23.1: eran cuatro a mano y faltaba BuildEvent). }
function EventosDeBuild: TArray<string>;
{ ...los que EJECUTAN los targets del IDE con los que compila un proyecto
  Delphi: los <Exec Command="$(Evento)"> de bin\CodeGear.Delphi.Targets de
  ARaizDelIde y de lo que importa de la instalacion. El juez es ese fichero,
  no una lista: en la 37.0, PreBuildEvent y PostBuildEvent (medido;
  PreLinkEvent solo lo ejecutan los targets de C++, y PostLinkEvent y
  BuildEvent ninguno). Sin poder leerlo, todos: lo que no se sabe se dice. }
function EventosQueEjecutaElIde(const ARaizDelIde: string): TArray<string>;
{ ...y si esos mismos targets (el mismo recorrido) declaran el <Target
  Name="ANombre">: una orden de msbuild solo pide uno que la instalacion tiene
  (pedir uno que no existe es MSB4057). False si no lo declaran o si no se
  supo leer: entonces no se pide. K2 de la 1.30.1 (CleanAndroidApkRootDir). }
function TargetDelIde(const ARaizDelIde, ANombre: string): Boolean;
{ ...y si alguno nombra ANombre, en lo que sea: una propiedad que no nombra ninguno no la lee
  nadie de la instalacion. True tambien si alguno no se supo leer: no se sabe }
function LaNombranLosTargetsDelIde(const ARaizDelIde, ANombre: string): Boolean;

type
  { Donde cae un nombre en una linea de ordenes que ejecutan los targets del IDE: el
    programa, un argumento suelto o uno entre comillas de cmd, o un argumento que una tarea
    compone en la linea de su programa (W44: la del compilador), entre sus comillas o tal cual.
    De menos a mas, y el peor gana: cada una pide lo de las de abajo y algo mas. Las dos de PAClient,
    como la de abajo y ademas un campo de la lista con comas que recibe al firmar: la ruta del almacen
    (poRutaDePAClient) y el alias y las claves (poCampoDePAClient) (A7 de la 1.37). }
  TPosicionEnOrden = (poNinguna, poCitadaPorLaTarea, poEntreComillas, poRutaDePAClient, poSuelta,
    poCampoDePAClient, poCrudaEnLaTarea, poPrograma);
  TNombreEnOrden = record
    Nombre: string;               // 'p:nombre' una propiedad, 'i:nombre' un item; en minusculas
    Escrito: string;              // el nombre como esta escrito (para decirlo)
    Posicion: TPosicionEnOrden;
  end;
  { Una orden de los targets que lleva SIN comillas una lista de items (@(X)): sus nombres los
    dan el disco y las carpetas del propio build, que la puerta no compone; corre si las
    Condition de su tarea y de su target pueden ser ciertas }
  TListaSuelta = record
    Target, Lista: string;          // el Name de su <Target> y el item, como estan escritos
    Condiciones: TArray<string>;    // la de la tarea y la del target, las que haya
  end;
  { Donde cae un nombre en una ruta que los targets ESCRIBEN o BORRAN: al principio (la ruta
    entera, la de una carpeta o un fichero) o detras de otro componente (un trozo de su nombre) }
  TPosicionEnRuta = (prNinguna, prTrozo, prEntera);
  TNombreEnRuta = record
    Nombre: string;               // 'p:x', 'i:x' (su Include) o 'm:x.meta' (un metadato suyo); en minusculas
    Posicion: TPosicionEnRuta;
  end;
  { Un arco de lo que llega a una escritura: De = '' es una SEMILLA (una tarea que escribe o borra
    esa ruta); si no, lo que lleva De (su definicion, su Include, lo que le da una tarea). Con las
    Condition de su elemento y de sus antepasados: corre en un build si ninguna es falsa. }
  TArcoDeEscritura = record
    De: string;
    Lleva: TArray<TNombreEnRuta>;
    Condiciones: TArray<string>;
  end;
  { Un nombre que llega a una opcion de LISTA de valores de la tarea del compilador o la de recursos: su
    juez (el TaskMetadata de la tarea) dice los valores que admite, y uno que no este va TAL CUAL a la
    linea (revisor del juez de la ronda 6 de la 1.35, MEDIDO: -$A8 --doc -NX... escribio fuera) }
  TValoresDeUnaOrden = record
    Nombre: string;               // 'p:nombre', en minusculas
    Atributo: string;             // el de la tarea, como esta escrito (para decirlo)
    Valores: TArray<string>;
  end;
  { Lo que dicen los targets del IDE de sus ordenes y de sus escrituras (NombresQueLleganAUnaOrden) }
  TOrdenesDelIde = record
    Posiciones: TArray<TNombreEnOrden>;
    Listas: TArray<TListaSuelta>;
    // 'Nombre=valor' de las propiedades que fijan UNA vez, sin Condition ni macros
    // (cAndroidArm64Platform=Android64): lo sabido al evaluar una Condition suya
    Constantes: TArray<string>;
    // las propiedades que definen ('p:nombre'): lo que no es constante no se sabe al evaluar
    Definidas: TArray<string>;
    Escrituras: TArray<TArcoDeEscritura>;
    // los nombres de sus <Target>, en minusculas: los que un target del proyecto no hace correr
    Targets: TArray<string>;
    // las opciones de lista de valores de DCC y BRCC32 que llegan a la linea de ESTE build
    Valores: TArray<TValoresDeUnaOrden>;
  end;

{ LA gramatica de una linea de ordenes que corre cmd.exe (el <Exec> de msbuild la
  escribe en un .cmd; el <UserTask> del IDE igual, medido): los nombres de msbuild que
  lleva ($(X) una propiedad, @(X) y %(X.M) un item) y donde cae cada uno. Los blancos
  fuera de comillas separan los trozos y la comilla doble abre y cierra; dentro de los
  parentesis de una referencia ni se separa ni se abre (@(X->'%(A) %(B)') es un trozo).
  El primer trozo es el programa. No hay juez al que preguntar (cmd no expone su
  lector): gramatica PROPIA, UNA, vigilada por test_paisaje. }
function NombresDeUnaOrden(const AOrden: string): TArray<TNombreEnOrden>;
{ Los nombres de msbuild que, en los targets de la instalacion (los de un proyecto
  Delphi y su despliegue, y los de AEntradas: $(BDS)\...), llegan a una orden que se
  EJECUTA - un <Exec> o un <UserTask> (NombresDeUnaOrden), o el programa de una tarea
  (ToolExe, ToolPath, ...Location) -, con su peor posicion. El juez son esos targets: lo
  que una definicion suya, un item, el <Output> de una tarea o un Properties="K=V" lleva
  a una orden, llega con ella (la definicion de un PROGRAMA es su linea de ordenes y se
  lee con la gramatica). Los eventos de build no estan: el build los vacia por global.
  Tambien las ordenes que llevan una lista de items sin comillas, con sus Condition, y las
  constantes con que evaluarlas. ALeidos False: algo no se pudo leer, y entonces no se sabe.
  W37 del cierre de la 1.35. Lo que DCC y BRCC32 componen en su linea, por su juez (el
  TaskMetadata de la tarea, OpcionesDelJuez): para la plataforma APlataforma. }
function NombresQueLleganAUnaOrden(const ARaizDelIde: string; const AEntradas: TArray<string>;
  const APlataforma: string; out ALeidos: Boolean): TOrdenesDelIde;
{ La puerta: lo que la cadena de ADprojPath (el .dproj y lo que importa del proyecto,
  sin mirar ninguna Condition) escribe para un nombre que llega a una orden. Un
  PROGRAMA definido se niega (BUILD-093); un argumento, por la forma de lo que vale y de
  lo que vale cada nombre que use (BUILD-094): suelto, sin lo que cmd lee como orden y
  sin un trozo que empiece por "-" o "@"; entre comillas, sin comilla doble, "%" ni un
  control. La carpeta y el nombre del .dproj, por lo que valen. Y una orden que lleva una
  lista de items sin comillas, si sus Condition pueden ser ciertas en este build
  (EvaluaCondicion, con lo que el proyecto define como dudoso: BUILD-096). '' si pasa. }
{ AAparte: el build es una compilacion APARTE (Lsp.BuildRunner.RunMsBuild con AAparte: el juez de un rename), que pone
  ella por /p: TODAS las salidas (BUILD_OUTPUT_TAGS) y las opciones de mas (PROPIEDAD_DE_OPCIONES_DE_MAS): una global
  gana a lo escrito, asi que aqui estan llenas siempre y su valor es de la orden, no del proyecto. }
function OrdenDelBuildDenegada(const ADprojPath, ARaizDelIde, APlataforma, AConfig: string;
  AAparte: Boolean = False): string;

{ Todos los elementos de AXml en orden de documento, con la pila de sus
  antepasados: EL recorrido del documento entero, el de la lista blanca del
  build (ElementoNoAdmitido) y el de lo que el build lee
  (ValoresQueLeeElBuild). Sobre el texto de busqueda SIN lo oculto: lo que
  hay en un comentario o un CDATA no es un elemento para msbuild, y negarlo
  rompia un .targets con ejemplos comentados. AMalFormado: '' o por que no
  se pudo seguir (un cierre que no casa, una etiqueta sin fin o sin cerrar),
  con lo recorrido hasta ahi: lo que no se deja seguir no se aprueba. }
function ElementosDe(const AXml: string; out AMalFormado: string): TArray<TElementoXml>;
{ Los nombres (como estan escritos) de las propiedades que definen los
  PropertyGroup de la raiz de un documento, sin repetir: lo que msbuild da
  por vacio hasta que se pone y lo que un documento importado deja puesto
  para los demas de la cadena (la puerta del build). }
function PropiedadesDefinidas(const AElementos: TArray<TElementoXml>): TArray<string>;

{ Lo que un build APlatform/AConfig LEE de un proyecto por lo que ESCRIBE
  (1.21.2): cada valor de cada propiedad de un PropertyGroup (menos los
  eventos de build, que el runner vacia y DprojBuildHazard juzga) y el
  Include de cada item de un ItemGroup, con el elemento que lo lleva, tal
  como esta escrito (Escrito, una lista entera) y EXPANDIDO como msbuild lo
  tiene donde lo lee (Expandido, por VeredictosDeElementos: lo que el
  documento no sabe queda escrito como $(Nombre) para la tabla del build, y
  Dudoso nombra el primer macro que no se sabe; 1.22.0). Quien lo juzga lo
  parte por ';' ya expandido. Lo que esta en un grupo (o un elemento con
  Condition) que este build NO evalua (la Condition es falsa, como la evalua
  msbuild en orden de documento) no lo lee y no se juzga: hasta la 1.21.4 se
  juzgaba todo, y un keystore solo de Android64 tumbaba un build Linux64
  (David, 21-oct-2026: se juzga la compilacion pedida, no las demas). Una
  condicion que no se sabe evaluar se sigue juzgando: una de mas es
  prudencia, una de menos es una puerta. Lo de ProjectExtensions no es del
  build: msbuild lo ignora. }
function ValoresQueLeeElBuild(const AXml, APlatform, AConfig: string;
  const AExternas, AGlobales: TArray<string>): TArray<TValorDelProyecto>;

{ Los campos de un DeployFile que no son rutas de aqui y viajan a paclient
  (RemoteDir, RemoteName), como estan escritos: hijos del item, asi que
  ValoresQueLeeElBuild, que lee el Include, no los ve. Solo Elemento y Escrito:
  VeredictosDeElementos no expande metadatos, y quien los juzga no se fia de una
  macro. De todos los grupos: un manifiesto del IDE pasa en cualquiera. Con
  APlatform, solo los que despliega ESE build: fuera los de un ItemGroup o un
  DeployFile cuya Condition es falsa para APlatform/AConfig (el .deployproj
  del IDE pone uno por plataforma y config, DeployGroupCondition); lo que no
  se sabe, cuenta (prudencia, como la puerta del build). }
function CamposRemotosDeDespliegue(const AXml: string; const APlatform: string = '';
  const AConfig: string = ''): TArray<TValorDelProyecto>;
{ ...su forma general: los campos ACampos (hijos, como estan escritos) de cada item AItem,
  con las mismas reglas de grupo y de Condition del item. La usan los DeployFile (arriba) y
  los RcItem (ResourceId, ResourceType: msbuild los copia TAL CUAL en el .rc que genera para
  los recursos; W31 de la 1.35). }
function CamposDeItems(const AXml, AItem: string; const ACampos: TArray<string>;
  const APlatform: string = ''; const AConfig: string = ''): TArray<TValorDelProyecto>;
{ EL juez de un nombre de recurso de un RcItem (su ResourceId o su ResourceType): un nombre,
  letras, cifras y _ (RCDATA, Resource_1). Sin juez al que preguntar antes del build (brcc32
  compila lo que le den), gramatica propia, UNA: msbuild copia el valor tal cual en una linea
  '<id> <tipo> "<fichero>"' del .rc que genera, y con un espacio, unas comillas o un salto
  (&#10; en el XML) esa linea nombra OTRO fichero, que el compilador de recursos lee y mete
  en el exe (MEDIDO el 18-dic-2026: un secreto de fuera de la jaula acabo en el .exe). Censo
  del mismo dia: los 16 proyectos con recursos de las raices la cumplen (RCDATA, ICON,
  BITMAP; Resource_1, SvgImage_3, IndicadorListo...). Lo usan la puerta del build y
  add-resource (W24). }
function EsNombreDeRecurso(const AValor: string): Boolean;
{ ...y el fichero de un RcItem, que va entre comillas en esa misma linea: sin comillas ni
  caracteres de control (un salto), que la partirian. El mismo juez para todo fichero que
  msbuild escribe entre comillas en un .rc que GENERA: el .vrc de CreateRcFile
  (CodeGear.Common.Targets) lleva el icono (Icon_MainIcon), el manifiesto y los estilos
  (MEDIDO el 19-dic-2026: un Icon_MainIcon con %22%0D%0A abrio otra linea que metio un
  secreto de fuera de la jaula en el exe; las claves de version, VerInfo_Keys, no: la tarea
  las deja dentro de su cadena). Censo del mismo dia sobre las raices: 0 de 1.707 iconos con
  comillas o saltos. }
function EsFicheroDeRecurso(const AInclude: string): Boolean;
{ El fichero de UN estilo de Custom_Styles (un trozo de la lista, ya expandido y
  desescapado), en la forma que escribe el IDE (Project Options > Application > Appearance) y
  lee CreateRcFile (VCLCustomStyles): Nombre|VCLSTYLE|fichero, entre comillas si el nombre
  lleva espacios ("Windows10 Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\Windows10Dark.vsf"; censo
  del 19-dic-2026: los 9 proyectos con estilos de las raices). La tarea mete ese fichero en el
  exe como un recurso VCLSTYLE, y la puerta del build no lo juzgaba (con el '|' no era "una
  ruta"): MEDIDO el mismo dia, la ruta de un secreto de fuera de la jaula acabo en el .res y
  en el .exe. False si el trozo no tiene esa forma o lleva lo que parte una linea del .rc
  (EsFicheroDeRecurso): lo que no se sabe leer no se aprueba. Gramatica propia, UNA: el juez
  es una tarea compilada que no se puede preguntar antes del build. }
function RutaDeEstiloPropio(const ATrozo: string; out ARuta: string): Boolean;
{ ...y DONDE esta el fichero de cada estilo en el texto ESCRITO de un Custom_Styles (con sus
  entidades: el IDE envuelve en &quot; el estilo de un nombre con espacios), por su posicion: el
  tramo [Ini, Fin) de cada uno, para quien lo re-apunta en su sitio (Lsp.Mudanzas, al mover un
  proyecto: Custom_Styles no estaba entre sus sitios; revision de la 1.35). Un estilo sin la forma
  del IDE no da tramo. }
function FicherosDeEstilosEscritos(const AEscrito: string): TArray<TTrozoEscrito>;
{ Si AValor es un <OutputExt> que solo cambia el NOMBRE de la salida: letras, cifras, '.', '_' y '-',
  sin '..' (los targets lo pegan al nombre del proyecto en FinalOutput, que Clean BORRA: con un
  separador o un .. salia de la carpeta de salida; revisor de confinamiento de la 1.35, medido con
  FinalOutput). Censo del 19-dic-2026: los 7 que hay en las raices (cpl, DPI.exe, x64DPI.Debug.exe...)
  lo cumplen. Gramatica propia, UNA: no hay juez que preguntar antes del build. }
function EsExtensionDeSalida(const AValor: string): Boolean;

{ Los textos del .dproj y de cada fichero DEL PROYECTO que importa (un
  .optset), recursivo hasta 4 niveles, con el fichero de cada texto en el
  mismo orden: lo que un build lee de este proyecto. Los del IDE no se leen
  (IsStockImport); lo que no se resuelve se salta aqui y lo rechaza
  DprojBuildHazard. UN lector para las preguntas sobre la salida
  (BuildOutputDirs, BuildOutputUndeclared) y sobre lo que lee
  (Lsp.BuildRunner.LecturasDelBuildDenegadas). }
function ProjectXmlChain(const ADprojPath: string; out AFicheros: TArray<string>): TArray<string>; overload;
function ProjectXmlChain(const ADprojPath: string): TArray<string>; overload;

{ The artifact a build just produced, found ON DISK (truth of the moment,
  never an index): candidate output dirs are every DCC_ExeOutput /
  DCC_BplOutput declared in the .dproj plus the IDE default
  .\$(Platform)\$(Config), with the common macros expanded; the newest
  existing <project>.exe/.dll/.bpl among them wins. Returns '' when nothing
  is there (build failed, macro we cannot resolve, unusual layout).
  Lo que esta sesion no lee (ReadPathDenied) no se mira: si no hay uno que se
  lea, devuelve la primera ruta compuesta FUERA, exista o no, y su lector la
  niega (delphi_test, TEST-036) sin decir si alli hay algo (K2, 7-dic-2026). }
function ResolveBuildOutput(const ADprojPath, APlatform, AConfig: string): string;
{ EL lector de las macros RESERVADAS de msbuild que dependen del proyecto que
  compila y de la CARPETA del fichero donde se escribe el valor: UNA casa (V118,
  28-oct-2026) para las tres tablas que antes las imitaban por separado y
  derivaban (ResolveImportPath, ExpandOutputMacros y la tabla de Lsp.BuildRunner).
  Devuelve 'Nombre=Valor'. Su valor lo fija la spec de msbuild y es constante en
  toda la cadena de Import, salvo $(MSBuildThisFileDirectory), que sigue a la
  carpeta del fichero (ACarpetaDelFichero); una carpeta vacia ('') no la da -no
  verificable-, para quien recorre la cadena sin saber de que documento sale el
  valor (ExpandOutputMacros, V118b). NO entra $(ProjectDir): no es
  reservada - CodeGear.Delphi.Targets la DEFINE (vacia en el cuerpo del .dproj,
  la carpeta tras su Import) y el proyecto puede redefinirla -, asi que depende
  de la posicion y quien la lleve la deja escrita, no verificable. Tampoco
  $(Platform)/$(Config), que elige quien compila, ni $(MSBuildProjectFile) /
  $(MSBuildProjectFullPath), que salen del path real del .dproj donde hacen falta
  (MacrosDelFicheroDelProyecto): aqui no se compone ningun nombre de fichero. }
function MacrosReservadasDeMsbuild(const ACarpetaProyecto, ANombreProyecto, ACarpetaDelFichero: string): TArray<string>;
{ Las dos reservadas que son el path real del propio .dproj (V160e). }
function MacrosDelFicheroDelProyecto(const ADprojPath: string): TArray<string>;
type
  { Lo que RecorreMacros hace con un $(Nombre): ponerle AValor, dejarlo escrito
    tal cual y seguir, o parar ahi }
  TAccionDeMacro = (amPon, amDeja, amPara);
  TMacroDe = reference to function(const ANombre: string; out AValor: string): TAccionDeMacro;

{ EL recorrido de los $(Nombre) de ATexto, LA gramatica de un macro: el nombre
  es lo que hay entre "$(" y el primer ")", TAL CUAL, sin recortar (msbuild no
  lo recorta: $( Config ) es otra propiedad, que nadie define y vale vacio;
  medido el 3-nov-2026), de izquierda a derecha y una sola vez: lo puesto no se
  vuelve a mirar. AMacroDe decide cada uno. Devuelve el texto con lo puesto, y
  lo de detras de donde para tal cual; AParado, si AMacroDe paro o un $( no se
  cierra. Eran seis recorridos y dos recortaban el nombre (el lector de las
  Condition y la puerta del build), aunque la puerta ya sabia que no (H12 de
  la 1.22): un grupo que msbuild aplica se daba por no aplicado y la puerta no
  juzgaba lo que pone (C18 del cierre de la 1.26). }
function RecorreMacros(const ATexto: string; const AMacroDe: TMacroDe; out AParado: Boolean): string;
{ EL expansor de $(X), el de msbuild y el de la tabla del IDE: cada $(Nombre)
  de ATexto que APares da ('Nombre=Valor'; el nombre sin mirar mayusculas, y
  el primer par que lo da) por su valor, en UNA pasada de izquierda a derecha.
  Lo insertado no se vuelve a mirar, como msbuild (medido el 3-nov-2026: en un
  proyecto en la carpeta Mide$(Config)x, $(MSBuildProjectDirectory) es esa
  carpeta tal cual), y lo que la tabla no da se queda escrito, para que lo
  niegue quien juzga. ASalvo: un nombre que no se expande (el de la propia
  entrada, al resolver una tabla). Eran dos y sustituian par a par:
  ExpandeReservadas, una pasada, e ExpandIdeMacros, cuatro, y los dos volvian
  a mirar lo insertado (C17 del cierre de la 1.26). }
function ExpandeMacros(const ATexto: string; const APares: TArray<string>;
  const ASalvo: string = ''): string;
{ EL expansor de los macros de un valor de SALIDA del .dproj: $(Platform) y
  $(Config), que elige quien compila, mas las reservadas por EL lector
  (MacrosReservadasDeMsbuild). $(ProjectDir) ya no (V118: no reservada, no
  verificable). Lo que conserva '$(' no se sabe resolver aqui. UNA copia:
  ResolveBuildOutput, BuildOutputDirs (la puerta) y el ProjectOutput del
  manifiesto de despliegue. }
function ExpandOutputMacros(const AValue, ADir, ABase, APlatform,
  AConfig: string): string;

{ El NOMBRE del binario (sin carpeta) que deja el build de APlatform/AConfig,
  como lo compone CodeGear.Delphi.Targets: <proyecto>.<OutputExt> cuando el
  .dproj declara OutputExt para ese build (Project Options > Application >
  Target file extension: App.x64.exe, App.Debug.exe, App.x64.Debug.exe, por
  plataforma y configuracion, lo que David llama
  "otro concepto": el nombre del exe), y si no, la extension de la
  plataforma (ExtensionDeEjecutable); en Android, lib<proyecto>.so, como los
  targets. UN nombrador: lo leen ResolveBuildOutput
  (el "output" de delphi_build y el exe de delphi_test) y los DeployFile del
  .deployproj (OutputDeployEntry y el manifiesto generado). Medido el
  21-oct-2026: el build Win32 de un proyecto real contesto "output" con un
  <proyecto>.exe de diciembre, el ultimo .exe que habia en la carpeta, mientras
  acababa de escribir el <proyecto>.<OutputExt> al lado; en Win64 no
  contesto ninguno. Y el de una LIBRERIA o un PAQUETE, como lo deja dcc (B1
  de la 1.29, medido el 7-nov-2026: libMideLib.so, MidePaquete370.bpl y
  bplMidePaquete370.so salian sin output): la clase la dice la cabecera del
  fuente principal (en ADir, el de ABase), el prefijo, el sufijo y la version
  sus directivas de nombre, y las extensiones y prefijos de cada plataforma la
  tabla de CodeGear.Common.Targets de la instalacion. }
function NombreDelBinario(const AXml, ADir, ABase, APlatform, AConfig: string): string;

{ El fuente principal de ESE build dice library y el .dproj no le pide a dcc
  una biblioteca (ni GenDll ni GenPackage): dcc la deja como un ejecutable
  (medido el 7-nov-2026: MideLib.exe). Un proyecto que paso a library por las
  tools se quedaba asi (A17 de la 1.29); la libreria de los Samples del IDE
  (DLL_Sharing de FireDAC) dice GenDll=true. Lo dice delphi_build. }
function LibreriaSinGenDll(const AXml, ADir, APlatform, AConfig: string): Boolean;

{ El .dproj AXml (en ADir, el del proyecto AViejo) como lo deja el "Save
  Project As" del IDE con el nombre ANuevo (medido el 7-nov-2026 con tres
  copias): MainSource, ProjectName, SanitizedProjectName y el <Source
  Name="MainSource"> del nombre viejo pasan al nuevo, y de las entradas
  ProjectOutput que llevan su <Platform>, el binario (su LocalName y su
  RemoteName) por EL nombrador (NombreDelBinario). Las vacias y lo demas,
  tal cual: lo demas va por $(MSBuildProjectName). Lo escribe delphi_config
  save-as. }
function DprojConOtroNombre(const AXml, ADir, AViejo, ANuevo: string): string;

{ TODAS las carpetas donde un build de ADprojPath (APlatform/AConfig) deja
  ficheros, tal como las declaran el .dproj y lo que importa del proyecto
  (un .optset): cada valor de cada DCC_*Output, en CUALQUIER grupo - las
  condiciones no se evaluan: una de mas es prudencia, una de menos es una
  puerta -, con las macros comunes expandidas y resuelto contra la carpeta
  del proyecto. Dir = '' cuando el valor no se sabe resolver (una macro, un
  escape): quien pregunta decide, y la puerta de build lo rechaza. Una
  etiqueta ausente o vacia no sale: es la del IDE por defecto. AVacias: las que
  algun elemento de la cadena deja VACIAS, sea cual sea su condicion. De esas no se
  puede decir que el proyecto las declare para un build: EffectiveProperty da lo
  cierto del .dproj, y una vacia detras, bajo una condicion que no se sabe o en un
  .optset, la borraba en msbuild - el .bpl de un paquete salia en la carpeta global
  del IDE, fuera de las raices (medido el 26-dic-2026, tambien con la 1.37.0). De
  4.594 .dproj de verdad, ninguno lleva una }
function BuildOutputDirs(const ADprojPath, APlatform, AConfig: string;
  out AVacias: TArray<string>): TArray<TBuildOutputDir>; overload;
function BuildOutputDirs(const ADprojPath, APlatform, AConfig: string): TArray<TBuildOutputDir>; overload;
{ La carpeta de la salida ATag (DCC_DcpOutput...) que el .dproj DECLARA para ESTE build: la que EL juez da a ese build
  (EffectiveProperty, ya expandida), por EL expansor y EL resolutor de las salidas. '' si no la declara, no se deja leer
  o no se sabe resolver. Las de arriba son las de TODOS los builds, para la puerta: quien buscaba en ellas la suya se
  quedaba con la primera escrita, o comparaba lo escrito con lo expandido, y .\$(Platform)\$(Config), lo que escribe el
  IDE, no casaba nunca (segundo lector de la 1.39, medido) }
function CarpetaDeSalidaDeclarada(const ADprojPath, ATag, APlatform, AConfig: string): string;

{ Los ficheros de recursos que los targets escriben JUNTO al .dproj cuando no
  hay BRCC_OutputDir ($(BRCC_OutputDir)<nombre>.res, CodeGear.Common.Targets):
  el de version del proyecto (<proyecto>.res y su .vrc) y el de cada .rc que
  compila (RcCompile). Siempre los de la carpeta del proyecto: con la carpeta
  declarada, uno de mas es prudencia. Rutas completas. }
function BuildResourceFiles(const ADprojPath: string): TArray<string>;
{ EL nombre del .res de version en ADir: <ADir>\<proyecto>.res, el $(BRCC_OutputDir)$(MSBuildProjectName).res
  de los targets (el de la directiva R *.res: icono, manifiesto y version). Publico desde la 1.35: add-unit de un .rc
  dice con el si la .res de ese .rc lo pisaria (CFG-175). }
function ResDeVersionEn(const ADir, ADprojPath: string): string;
{ El .res de version que el build APlatform/AConfig reescribe:
  $(BRCC_OutputDir)$(MSBuildProjectName).res (BuildVersionResource,
  CodeGear.Common.Targets), en la BRCC_OutputDir que declara o junto al
  .dproj; '' si la declarada no se sabe resolver. UNO para las plataformas
  que comparten carpeta, y cada build lo rehace con lo suyo -icono, version y
  manifiesto en Windows, nada en Linux64-, pero solo si es mas viejo que el
  .dproj o el build es completo: un Make no lo toca (medido el 24-oct-2026). }
function ResDeVersion(const ADprojPath, APlatform, AConfig: string): string;

{ Las carpetas de salida que este proyecto NO declara PARA ESTE BUILD
  (APlatform/AConfig: cada plataforma y config puede tener la suya o heredar
  la global, EffectiveProperty) y que el IDE pondria fuera de el, en orden;
  vacio si declara todas las que usa. Sin DCC_DcuOutput los .dcu caen junto a
  cada fuente (tambien los de una referencia de solo lectura y los de un
  componente instalado, en Program Files); un paquete sin
  DCC_BplOutput/DCC_DcpOutput los deja en las carpetas globales del IDE, y la
  salida C++ (DCC_CBuilderOutput) sin DCC_HppOutput deja alli los .hpp (los
  .obj y .bpi van a la del .dcp). Hasta la 1.21.2 se rechazaba la primera que
  faltaba (David, 25-sep-2026; 1 de 22 proyectos de nuestras raices); desde
  la 1.21.3 las de SALIDAS_QUE_SUPLE_EL_BUILD las pone el build
  (BuildOutputDefault), y desde la 1.30 la .hpp tambien. Un paquete lo es por
  AppType o por su fuente (EsFuenteDePaquete, el juez del build). }
function BuildOutputUndeclared(const ADprojPath, APlatform, AConfig: string): TArray<string>;

{ La carpeta que el build usa para una salida que el proyecto no declara
  (SALIDAS_QUE_SUPLE_EL_BUILD): la del binario de ESE build (DCC_ExeOutput
  efectivo del .dproj; un .optset no cuenta, se importa con su condicion),
  que es donde el IDE deja tambien los .dcu de un proyecto nuevo, o
  IDE_OUTPUT_DEFAULT si tampoco la declara. Tag vacio: quien la pide pone el
  suyo. Value tal como se escribiria; Dir resuelta como las declaradas
  (BuildOutputDirs), '' si no se sabe resolver, y la puerta la rechaza igual.
  Nunca pisa un valor declarado: solo se pregunta por lo que falta. }
function BuildOutputDefault(const ADprojPath, APlatform, AConfig: string): TBuildOutputDir;

{ LA carpeta del binario de ESTE build (plataforma y config) como la declara
  el .dproj ADprojXml: su DCC_ExeOutput efectivo, IDE_OUTPUT_DEFAULT si no lo
  declara, con sus macros por EL expansor (ADir, la carpeta del proyecto; ABase,
  su nombre). Relativa si el .dproj la da relativa ('.\Compiled\Android64\Debug').
  Ahi deja el build todo lo que se despliega: en Android tambien su
  AndroidManifest.xml y sus .xml de recursos (medido el 25-oct-2026). La
  componian BuildOutputDefault y el manifiesto de un despliegue cada uno, y los
  generadores minimo y de Android la escribian a mano como $(Platform)\$(Config):
  con una carpeta propia el Deploy no encontraba nada (A19 de la 1.23). }
function SalidaDelBinario(const ADprojXml, ADir, ABase, APlatform, AConfig: string): string;

{ True si el build APlatform/AConfig de ADprojPath enlaza con paquetes en
  tiempo de ejecucion (UsePackages=true en su valor EFECTIVO, en el .dproj o
  en lo que importa del proyecto): el exe cargara .bpl de fuera al
  arrancar. Basta con que uno de la cadena lo diga. Lo pregunta delphi_test,
  cuya jaula no deja leer esos .bpl (David, 2-oct-2026: "lo compilas entero
  o no molestes"). }
function UsaPaquetesEnEjecucion(const ADprojPath, APlatform, AConfig: string): Boolean;
{ Si el valor de una propiedad es VERDAD para msbuild, como lo lee en una
  condicion =='true' o en el parametro booleano de una tarea: true, on, yes,
  !false... sin distinguir mayusculas (BooleanoDeMsbuild, medido el
  21-oct-2026). Se comparaba con 'true' a mano en tres sitios (A33 de la 1.23). }
function EsVerdadDeMsbuild(const S: string): Boolean;

{ La propiedad de ENTORNO del IDE que este proyecto -o algo que importa-
  REDEFINE, o '' si no toca ninguna. Los <Import> de CodeGear.Common.Targets
  (EnvironmentSettings/EnvOptions/Profiles/GlobalOptionFile) y de
  CodeGear.Profiles.Targets, mas el UserTools.proj de todo .dproj, resuelven A
  TRAVES de estas propiedades el fichero que cargan; el servidor confia esos
  <Import> del IDE sin leerlos (IsStockImport), asi que redefinir una las
  desvia a un fichero elegido por el proyecto: codigo cargado y ejecutado en el
  build SIN un <Import> visible. Se mira la misma cadena que
  BuildOutputUndeclared (el .dproj y lo que importa del proyecto). Es la parte
  2 del gate del build, hermana de BuildOutputUndeclared (la 1). }
function RedefinedIdeImportProperty(const ADprojPath: string): string;

implementation

uses
  Winapi.Windows, // WindowsEjecuta: que maquinas corre este Windows (el primero: no tapa a SysUtils)
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults, // TIStringComparer: las banderas del build por nombre, sin distinguir mayusculas
  Lsp.Texts,
  Lsp.Puertas, // LeeTexto: la puerta de leer (el .dproj y sus Import, en la jaula)
  Lsp.Rutas, // RutaDesde: EL resolutor de una ruta leida de un fichero
  Lsp.Extensiones, // EsDproj: que es un fichero por su extension
  System.Character,
  Lsp.NetDrives,
  Lsp.Sandbox,
  Lsp.Pascal,
  Lsp.Lineas,
  Lsp.Discovery,
  Lsp.DesignerBin,
  Lsp.JuecesDeArgumentos,
  Lsp.Codificacion, // PaginaDeCharset: el encoding que declara un fichero del proyecto (5S3)
  Lsp.Guard, // ReadPathDenied / ExisteYSeLee: la salida del build, juzgada antes de mirarla (K2)
  Lsp.ProcessLaunch;

{ El '>' que cierra la etiqueta abierta antes de AFrom, saltando lo que va
  entre comillas: un Condition="'$(A)'>'1'" no la cierra. 0 si no hay. }
function FinDeEtiqueta(const AXml: string; AFrom: Integer): Integer;
var
  Q: Char;
begin
  Q := #0;
  Result := AFrom;
  while Result <= Length(AXml) do
  begin
    if Q <> #0 then
    begin
      if AXml[Result] = Q then
        Q := #0;
    end
    else if CharInSet(AXml[Result], ['"', '''']) then
      Q := AXml[Result]
    else if AXml[Result] = '>' then
      Exit;
    Inc(Result);
  end;
  Result := 0;
end;

{ El texto en que se buscan las etiquetas: en minusculas (LowerCase solo toca
  A..Z, asi que las posiciones valen en AXml) y, salvo AConOcultos, con los
  comentarios, los CDATA y las instrucciones de proceso tapados con blancos:
  lo que hay dentro no son etiquetas para un parser de XML - el juez, MSXML,
  no las ve. Los saltos de linea se quedan (alguien cuenta lineas). }
{ True si en AText[AAt] empieza ASub, comparando en sitio: TextoDeBusqueda
  lo pregunta en cada '<' del fichero, y un Copy por pregunta era la mitad
  de su coste (medido el 17-oct-2026). }
function HayEn(const AText: string; AAt: Integer; const ASub: string): Boolean;
begin
  Result := (AAt >= 1) and (AAt + Length(ASub) - 1 <= Length(AText)) and
    CompareMem(@AText[AAt], Pointer(ASub), Length(ASub) * SizeOf(Char));
end;

function TextoDeBusqueda(const AXml: string; AConOcultos: Boolean): string;
var
  P, Q: Integer;
  Cierre: string;
begin
  Result := LowerCase(AXml);
  if AConOcultos then
    Exit;
  P := 1;
  while True do
  begin
    P := Pos('<', Result, P);
    if P = 0 then
      Break;
    if HayEn(Result, P, '<!--') then
      Cierre := '-->'
    else if HayEn(Result, P, '<![cdata[') then
      Cierre := ']]>'
    else if HayEn(Result, P, '<?') then
      Cierre := '?>'
    else
    begin
      Inc(P);
      Continue;
    end;
    Q := Pos(Cierre, Result, P + 2);
    if Q = 0 then
      Q := Length(Result) - Length(Cierre) + 1; // sin cierre: hasta el final
    var Hasta := Q + Length(Cierre) - 1;
    if Hasta > Length(Result) then
      Hasta := Length(Result);
    for var I := P to Hasta do
      if not CharInSet(Result[I], [#13, #10]) then
        Result[I] := ' ';
    P := Q + Length(Cierre);
  end;
end;

type
  { Una etiqueta de apertura: AXml[Abre .. Cierra - 1], '>' incluido }
  TAperturaXml = record
    Abre, Cierra: Integer;
    Vacia: Boolean; // <Tag/>
  end;

const
  // lo que puede seguir al nombre en una apertura: <Platforms> no es <Platform>
  TRAS_EL_NOMBRE_DE_ETIQUETA = ['>', '/', ' ', #9, #13, #10];

{ La siguiente apertura de AOpen ('<tag', en minusculas) en ALow desde ADesde:
  la que sigue un separador, hasta su '>' (FinDeEtiqueta). False si no hay mas
  o si la siguiente no se cierra. EL reconocedor de una apertura, el de
  AperturasDe y el de CierreDe (B9 de la 1.29: estaba escrito en las dos, con
  su conjunto de separadores). }
function SiguienteApertura(const ALow, AOpen: string; ADesde: Integer;
  out AAbierta: TAperturaXml): Boolean;
var
  P, After, TagEnd: Integer;
begin
  P := ADesde;
  while True do
  begin
    P := Pos(AOpen, ALow, P);
    if P = 0 then
      Exit(False);
    After := P + Length(AOpen);
    if (After <= Length(ALow)) and CharInSet(ALow[After], TRAS_EL_NOMBRE_DE_ETIQUETA) then
      Break;
    P := After;
  end;
  TagEnd := FinDeEtiqueta(ALow, After);
  if TagEnd = 0 then
    Exit(False);
  AAbierta.Abre := P;
  AAbierta.Cierra := TagEnd + 1;
  AAbierta.Vacia := ALow[TagEnd - 1] = '/';
  Result := True;
end;

{ Cada etiqueta de apertura de ATag en ALow (TextoDeBusqueda), en orden: EL
  buscador de aperturas, el de los elementos y el de los atributos (eran dos
  bucles gemelos, uno en TramosDeEtiqueta y otro en AllTagAttr). }
function AperturasDe(const ALow, ATag: string): TArray<TAperturaXml>;
var
  Open: string;
  P: Integer;
  A: TAperturaXml;
begin
  Result := [];
  Open := '<' + LowerCase(ATag);
  P := 1;
  while SiguienteApertura(ALow, Open, P, A) do
  begin
    Result := Result + [A];
    P := A.Cierra;
  end;
end;

{ El cierre de AAbierta, contando las del mismo nombre que lleve dentro: el
  IDE escribe <VersionInfo><VersionInfo Name="..."> en ProjectExtensions, y
  cerrar en el primer </VersionInfo> perdia el de dentro (lo vio el oraculo
  contra MSXML, 17-oct-2026). AFin, el '<' de </Tag; ACierra, lo primero
  tras su '>' (que admite blancos delante: </Tag >). False si no lo tiene. }
function CierreDe(const ALow, ATag: string; const AAbierta: TAperturaXml;
  out AFin, ACierra: Integer): Boolean;
var
  Open, CloseOpen: string;
  P, C, Q, O, Nivel: Integer;
  A: TAperturaXml;
begin
  Result := False;
  Open := '<' + LowerCase(ATag);
  CloseOpen := '</' + LowerCase(ATag);
  Nivel := 1;
  P := AAbierta.Cierra;
  while True do
  begin
    // el siguiente cierre
    C := P;
    while True do
    begin
      C := Pos(CloseOpen, ALow, C);
      if C = 0 then
        Exit;
      Q := C + Length(CloseOpen);
      while (Q <= Length(ALow)) and CharInSet(ALow[Q], [' ', #9, #13, #10]) do
        Inc(Q);
      if (Q <= Length(ALow)) and (ALow[Q] = '>') then
        Break;
      C := Q;
    end;
    // las del mismo nombre que se abren antes de el (y no son <Tag/>) suben
    O := P;
    while SiguienteApertura(ALow, Open, O, A) and (A.Abre < C) do
    begin
      if not A.Vacia then
        Inc(Nivel);
      O := A.Cierra;
    end;
    Dec(Nivel);
    if Nivel = 0 then
    begin
      AFin := C;
      ACierra := Q + 1;
      Exit(True);
    end;
    P := Q + 1;
  end;
end;

{ Los atributos de la etiqueta de apertura AXml[AAbre .. ACierra - 1], con la
  posicion de su valor. Uno a uno ('Include' no casa dentro de 'XInclude'), con
  comillas simples o dobles; uno mal formado corta la lectura. }
function AtributosDeApertura(const AXml: string; AAbre, ACierra: Integer): TArray<TAtributoXml>;
var
  A, K, NombreFin, ValEnd, TagEnd: Integer;
  At: TAtributoXml;
begin
  Result := [];
  TagEnd := ACierra - 1; // el '>'
  A := AAbre + 1;
  // el nombre de la etiqueta
  while (A < TagEnd) and not CharInSet(AXml[A], [' ', #9, #13, #10, '/', '>']) do
    Inc(A);
  while A < TagEnd do
  begin
    while (A < TagEnd) and CharInSet(AXml[A], [' ', #9, #13, #10, '/']) do
      Inc(A);
    K := A;
    while (K < TagEnd) and not CharInSet(AXml[K], ['=', ' ', #9, #13, #10, '/']) do
      Inc(K);
    NombreFin := K;
    while (K < TagEnd) and CharInSet(AXml[K], [' ', #9, #13, #10]) do
      Inc(K);
    if (K >= TagEnd) or (AXml[K] <> '=') then
      Break; // no es un atributo bien formado
    Inc(K);
    while (K < TagEnd) and CharInSet(AXml[K], [' ', #9, #13, #10]) do
      Inc(K);
    if (K >= TagEnd) or not CharInSet(AXml[K], ['"', '''']) then
      Break;
    ValEnd := Pos(AXml[K], AXml, K + 1);
    if (ValEnd = 0) or (ValEnd > TagEnd) then
      Break;
    At.Nombre := Copy(AXml, A, NombreFin - A);
    At.Abre := A;
    At.Ini := K + 1;
    At.Fin := ValEnd;
    Result := Result + [At];
    A := ValEnd + 1;
  end;
end;

function TramosDeEtiqueta(const AXml, ATag: string; AConVacios: Boolean;
  AConOcultos: Boolean): TArray<TTramoXml>;
begin
  Result := TramosEnTexto(AXml, TextoDeBusqueda(AXml, AConOcultos), ATag, AConVacios);
end;

function TramosEnTexto(const AXml, ALow, ATag: string; AConVacios: Boolean): TArray<TTramoXml>;
var
  T: TTramoXml;
  Fin, Cierra: Integer;
begin
  // SIN distinguir mayusculas y con cualquier blanco tras el nombre: con esta
  // funcion lee la puerta de las carpetas de salida (BuildOutputDirs), y ni
  // <DCC_EXEOUTPUT>, ni un salto de linea antes de Condition=, ni un '>'
  // dentro de una condicion pueden saltarsela (25-sep-2026).
  Result := [];
  for var A in AperturasDe(ALow, ATag) do
  begin
    T.Abre := A.Abre;
    if A.Vacia then
    begin
      // <Tag/> o <Tag Condition="..."/>: vacia, sin valor
      if not AConVacios then
        Continue;
      T.Ini := A.Cierra;
      T.Fin := A.Cierra;
      T.Cierra := A.Cierra;
      T.Vacio := True;
    end
    else
    begin
      // sin cierre, esa no es un elemento, pero lo que sigue se sigue leyendo:
      // con AConOcultos, un comentario puede llevar una etiqueta sin cerrar y
      // el XML seguir bien formado, y cortar aqui escondia al escaner de
      // peligros el evento de verdad que venia detras (revision del diff,
      // 17-oct-2026)
      if not CierreDe(ALow, ATag, A, Fin, Cierra) then
        Continue;
      T.Ini := A.Cierra;
      T.Fin := Fin;
      T.Cierra := Cierra;
      T.Vacio := False;
    end;
    Result := Result + [T];
  end;
end;

function ValorDeTramo(const AXml: string; const ATramo: TTramoXml): string;
var
  S, L, Cierre: string;
  P, Q, Salta: Integer;
begin
  // el IDE escribe los eventos de build en CDATA, y se leian con su
  // <![CDATA[ delante (lo vio el oraculo contra MSXML, 17-oct-2026)
  S := Copy(AXml, ATramo.Ini, ATramo.Fin - ATramo.Ini);
  Result := '';
  L := LowerCase(S);
  P := 1;
  while P <= Length(S) do
  begin
    Q := Pos('<', S, P);
    while Q > 0 do
    begin
      if HayEn(L, Q, '<![cdata[') or HayEn(L, Q, '<!--') or HayEn(L, Q, '<?') then
        Break;
      Q := Pos('<', S, Q + 1);
    end;
    if Q = 0 then
    begin
      Result := Result + XmlUnescape(Copy(S, P, MaxInt));
      Break;
    end;
    Result := Result + XmlUnescape(Copy(S, P, Q - P));
    if HayEn(L, Q, '<![cdata[') then
    begin
      Cierre := ']]>';
      Salta := 9;
    end
    else if HayEn(L, Q, '<!--') then
    begin
      Cierre := '-->';
      Salta := 4;
    end
    else
    begin
      Cierre := '?>';
      Salta := 2;
    end;
    P := Pos(Cierre, S, Q + Salta);
    if P = 0 then
      P := Length(S) + 1;
    if Cierre = ']]>' then
      Result := Result + Copy(S, Q + Salta, P - Q - Salta); // literal
    P := P + Length(Cierre);
  end;
  Result := ConSalto(Result, #10);
end;

function AtributosDeTramo(const AXml: string; const ATramo: TTramoXml): TArray<TAtributoXml>;
begin
  // la etiqueta de apertura acaba donde empieza el valor ('/>' en una vacia)
  Result := AtributosDeApertura(AXml, ATramo.Abre, ATramo.Ini);
end;

function ValorDeAtributo(const AXml: string; const AAtributo: TAtributoXml): string;
begin
  Result := XmlUnescape(ConSalto(Copy(AXml, AAtributo.Ini, AAtributo.Fin - AAtributo.Ini), #10));
end;

function AllTagValues(const AXml, ATag: string): TArray<string>;
begin
  Result := [];
  for var T in TramosDeEtiqueta(AXml, ATag) do
    Result := Result + [ValorDeTramo(AXml, T)]; // el valor de verdad
end;

function TramosDentro(const AXml, ATag: string; const ADentro: TTramoXml;
  AConVacios: Boolean): TArray<TTramoXml>;
begin
  Result := [];
  for var T in TramosDeEtiqueta(AXml, ATag, AConVacios) do
    if (T.Abre >= ADentro.Ini) and (T.Cierra <= ADentro.Fin) then
      Result := Result + [T];
end;

function TramosEnGrupo(const AXml, ATag: string; const AGrupo: TGrupoXml;
  AConVacios: Boolean): TArray<TTramoXml>;
var
  T: TTramoXml;
begin
  T.Abre := AGrupo.Abre;
  T.Ini := AGrupo.Ini;
  T.Fin := AGrupo.Fin;
  T.Cierra := AGrupo.Cierra;
  T.Vacio := AGrupo.Vacio;
  Result := TramosDentro(AXml, ATag, T, AConVacios);
end;

function ValorDentro(const AXml, ATag: string; const ADentro: TTramoXml): string;
begin
  Result := '';
  for var T in TramosDentro(AXml, ATag, ADentro) do
    Exit(ValorDeTramo(AXml, T).Trim);
end;

procedure ConSuLinea(const AXml: string; AIni, AFin: Integer; out ADesde, AHasta: Integer);
var
  P: Integer;
begin
  ADesde := AIni;
  while (ADesde > 1) and CharInSet(AXml[ADesde - 1], [' ', #9]) do
    Dec(ADesde);
  AHasta := AFin;
  P := AFin;
  while (P <= Length(AXml)) and CharInSet(AXml[P], [' ', #9]) do
    Inc(P);
  // con algo mas detras en su linea, solo el elemento
  if P > Length(AXml) then
    AHasta := P
  else if AXml[P] = #10 then
    AHasta := P + 1
  else if AXml[P] = #13 then
  begin
    AHasta := P + 1;
    if (AHasta <= Length(AXml)) and (AXml[AHasta] = #10) then
      Inc(AHasta);
  end;
end;

function CierreDelProyecto(const AXml: string): Integer;
var
  T: TArray<TTramoXml>;
begin
  // el raiz es el primero en orden de documento (<ProjectExtensions> y
  // <Projects> son otras etiquetas para el analisis)
  T := TramosDeEtiqueta(AXml, 'Project');
  if Length(T) = 0 then
    Exit(0);
  Result := T[0].Fin;
end;

function AtributoDeTramo(const AXml: string; const ATramo: TTramoXml;
  const ATag, AAtributo: string): string;
begin
  // el ultimo, si lo repite
  Result := '';
  for var At in AtributosDeTramo(AXml, ATramo) do
    if SameText(At.Nombre, AAtributo) then
      Result := ValorDeAtributo(AXml, At);
end;

function GruposDe(const AXml, AElemento: string; AConVacios: Boolean): TArray<TGrupoXml>;
var
  G: TGrupoXml;
begin
  // un grupo es una etiqueta mas su Condition: era un segundo bucle, gemelo
  // del de TramosDeEtiqueta, solo para los PropertyGroup
  Result := [];
  for var T in TramosDeEtiqueta(AXml, AElemento, AConVacios) do
  begin
    G.Abre := T.Abre;
    G.Ini := T.Ini;
    G.Fin := T.Fin;
    G.Cierra := T.Cierra;
    G.Vacio := T.Vacio;
    G.Condicion := AtributoDeTramo(AXml, T, AElemento, 'Condition');
    Result := Result + [G];
  end;
end;

function GruposDePropiedades(const AXml: string): TArray<TGrupoXml>;
begin
  Result := GruposDe(AXml, 'PropertyGroup');
end;

{ Una Condition en la forma en que se comparan: minusculas y sin blancos }
function CondicionNormalizada(const ACondicion: string): string;
begin
  Result := LowerCase(ACondicion).Replace(' ', '', [rfReplaceAll])
    .Replace(#9, '', [rfReplaceAll]).Replace(#13, '', [rfReplaceAll])
    .Replace(#10, '', [rfReplaceAll]);
end;

function GrupoConCondicion(const AXml, ACondicion: string; out AGrupo: TGrupoXml): Boolean;
var
  N: string;
begin
  N := CondicionNormalizada(ACondicion);
  for var G in GruposDePropiedades(AXml) do
    if CondicionNormalizada(G.Condicion) = N then
    begin
      AGrupo := G;
      Exit(True);
    end;
  Result := False;
end;

procedure QuitaConSuLinea(var AXml: string; AIni, AFin: Integer);
var
  Linea: Integer;
begin
  Linea := InicioDeLaLinea(AXml, AIni); // (Lsp.Lineas: P5 de la 1.35)
  // sola en su linea: se va la linea, con el salto que la precede; con algo
  // delante, solo lo que se quita
  if Copy(AXml, Linea, AIni - Linea).Trim = '' then
  begin
    AIni := Linea;
    if (AIni > 1) and (AXml[AIni - 1] = #10) then
      Dec(AIni);
    if (AIni > 1) and (AXml[AIni - 1] = #13) then
      Dec(AIni);
  end;
  AXml := Copy(AXml, 1, AIni - 1) + Copy(AXml, AFin, MaxInt);
end;

function AllTagAttr(const AXml, ATag, AAttr: string; AConOcultos: Boolean): TArray<string>;
begin
  // EL buscador de aperturas y EL lector de atributos, los de TramosDeEtiqueta:
  // sin distinguir mayusculas, con cualquier blanco, el valor entre comillas
  // dobles O simples (las dos son XML) y como lo da XML (ValorDeAtributo)
  Result := [];
  for var A in AperturasDe(TextoDeBusqueda(AXml, AConOcultos), ATag) do
    for var At in AtributosDeApertura(AXml, A.Abre, A.Cierra) do
      if SameText(At.Nombre, AAttr) then
        Result := Result + [ValorDeAtributo(AXml, At)];
end;

function XmlUnescape(const S: string): string;
var
  B: TStringBuilder;
  I, J: Integer;
  Ent, Numero, Valor: string;
  N: Int64;
begin
  // Una pasada: la entidad que produce '&' no vuelve a desescaparse.
  // XML tambien admite referencias numericas, decimales y hexadecimales.
  B := TStringBuilder.Create;
  try
    I := 1;
    while I <= Length(S) do
    begin
      Valor := '';
      J := 0;
      if S[I] = '&' then
      begin
        J := Pos(';', S, I + 1);
        if J > 0 then
        begin
          Ent := Copy(S, I + 1, J - I - 1);
          if Ent = 'amp' then Valor := '&'
          else if Ent = 'lt' then Valor := '<'
          else if Ent = 'gt' then Valor := '>'
          else if Ent = 'quot' then Valor := '"'
          else if Ent = 'apos' then Valor := ''''
          else if Ent.StartsWith('#') then
          begin
            Numero := Copy(Ent, 2, MaxInt);
            if Numero.StartsWith('x') then
              Numero := '$' + Copy(Numero, 2, MaxInt);
            if TryStrToInt64(Numero, N) and
               ((N = 9) or (N = 10) or (N = 13) or
                ((N >= $20) and (N <= $D7FF)) or
                ((N >= $E000) and (N <= $FFFD)) or
                ((N >= $10000) and (N <= $10FFFF))) then
            begin
              if N <= $FFFF then
                Valor := Char(N)
              else
                Valor := Char($D800 + ((N - $10000) shr 10)) +
                         Char($DC00 + ((N - $10000) and $3FF));
            end;
          end;
        end;
      end;
      if Valor <> '' then
      begin
        B.Append(Valor);
        I := J + 1;
      end
      else
      begin
        B.Append(S[I]);
        Inc(I);
      end;
    end;
    Result := B.ToString;
  finally
    B.Free;
  end;
end;

{ EL troceador de una lista ESCRITA (con sus entidades) por sus ';': el tramo [Ini, Fin) de cada
  trozo. El ';' que cierra una entidad (&amp; &#38; &#x26; &quot;) no separa. Lo usan TrozosEscritos
  (los trozos) y FicherosDeEstilosEscritos (sus posiciones), que partia por CADA ';' y cortaba el
  &quot; de un estilo (revisor de correccion de la 1.35). }
function TramosEscritos(const AEscrito: string): TArray<TTrozoEscrito>;
var
  I, J: Integer;
  T: TTrozoEscrito;
begin
  Result := [];
  T.Ini := 1;
  I := 1;
  while I <= Length(AEscrito) do
  begin
    if AEscrito[I] = '&' then
    begin
      // una entidad (&amp; &#38; &#x26;) llega hasta su ';', que no separa
      J := I + 1;
      while (J <= Length(AEscrito)) and
            CharInSet(AEscrito[J], ['#', 'a'..'z', 'A'..'Z', '0'..'9']) do
        Inc(J);
      if (J > I + 1) and (J <= Length(AEscrito)) and (AEscrito[J] = ';') then
        I := J;
    end
    else if AEscrito[I] = ';' then
    begin
      T.Fin := I;
      Result := Result + [T];
      T.Ini := I + 1;
    end;
    Inc(I);
  end;
  T.Fin := Length(AEscrito) + 1;
  Result := Result + [T];
end;

function TrozosEscritos(const AEscrito: string): TArray<string>;
begin
  Result := [];
  for var T in TramosEscritos(AEscrito) do
    Result := Result + [Copy(AEscrito, T.Ini, T.Fin - T.Ini)];
end;

function XmlEscape(const S: string): string;
begin
  // & primero: si no, el de los &lt; que se acaban de poner se doblaria
  Result := S.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
    .Replace('"', '&quot;');
end;

function XmlEscapeEn(const S: string; AComilla: Char): string;
begin
  Result := XmlEscape(S);
  if AComilla = '''' then
    Result := Result.Replace('''', '&apos;');
end;

function XmlAtributo(const ANombre, AValor: string): string;
begin
  Result := ANombre + '="' + XmlEscape(AValor) + '"';
end;

function XmlElemento(const ATag, AValor: string): string;
begin
  Result := '<' + ATag + '>' + XmlEscape(AValor) + '</' + ATag + '>';
end;

function LineaXml(const ASangria, ATag, AValor: string): string;
begin
  Result := ASangria + XmlElemento(ATag, AValor) + sLineBreak;
end;

function FijaPropiedadParaTodos(var AXml: string; const ATag, AValor: string;
  out ACambios: TArray<TValorReescrito>): Boolean;
var
  Grupos: TArray<TGrupoXml>;
  Escrito, Nuevo: string;
  Base, Ult: Integer;
  EnBase: Boolean;
  C: TValorReescrito;
begin
  ACambios := [];
  Grupos := GruposDePropiedades(AXml);
  Base := -1;
  for var I := 0 to High(Grupos) do
    if CondicionNormalizada(Grupos[I].Condicion) = CondicionNormalizada(GroupCondition('')) then
    begin
      Base := I;
      Break;
    end;
  Escrito := XmlEscape(AValor);
  Nuevo := '';
  Ult := 1;
  EnBase := False;
  for var T in TramosDeEtiqueta(AXml, ATag) do
    for var I := 0 to High(Grupos) do
      // solo la de un PropertyGroup es una propiedad para MSBuild
      if (T.Ini >= Grupos[I].Ini) and (T.Fin <= Grupos[I].Fin) then
      begin
        C.Grupo := Grupos[I].Condicion;
        C.Antes := ValorDeTramo(AXml, T);
        C.EnBase := I = Base;
        EnBase := EnBase or C.EnBase;
        ACambios := ACambios + [C];
        Nuevo := Nuevo + Copy(AXml, Ult, T.Ini - Ult) + Escrito;
        Ult := T.Fin;
        Break;
      end;
  Nuevo := Nuevo + Copy(AXml, Ult, MaxInt);
  if not EnBase then
  begin
    if Base < 0 then
      Exit(False);
    // al FINAL del grupo base, donde pone el IDE una propiedad nueva
    // (AnadeAlGrupo; era al principio): el grupo, leido del texto ya
    // cambiado (los mismos grupos, en el mismo orden)
    AnadeAlGrupo(Nuevo, GruposDePropiedades(Nuevo)[Base], XmlElemento(ATag, AValor));
  end;
  AXml := Nuevo;
  Result := True;
end;

{ TDprojInfo }

function TDprojInfo.PlataformaPorDefecto: string;
begin
  Result := CanonicalPlatform(DefaultPlatform);
  if Result = '' then
    Result := 'Win32';
end;

function TDprojInfo.ConfigPorDefecto: string;
begin
  Result := DefaultConfig.Trim;
  if Result = '' then
    Exit('Debug');
  // con SU nombre, el que declara el proyecto (msbuild no distingue)
  for var C in Configs do
    if SameText(C, Result) then
      Exit(C);
end;

function TDprojInfo.Compilables: TArray<string>;
begin
  Result := nil;
  for var C in Configs do
    if not SameText(C, 'Base') then
      Result := Result + [C];
end;

function TDprojInfo.Declara(const APlatform: string): Boolean;
begin
  for var P in Activas do
    if SameText(P, APlatform) then
      Exit(True);
  Result := False;
end;

function TDprojInfo.Activas: TArray<string>;
begin
  Result := nil;
  if Length(Platforms) = 0 then
    Exit(TArray<string>.Create(PlataformaPorDefecto));
  for var P in Platforms do
    if P.Enabled then
      Result := Result + [P.Name];
end;

procedure TDprojInfo.SusBuilds(out APlataformas, AConfigs: TArray<string>);
begin
  APlataformas := Activas;
  if Length(APlataformas) = 0 then
    APlataformas := TArray<string>.Create(PlataformaPorDefecto);
  AConfigs := Compilables;
  if Length(AConfigs) = 0 then
    AConfigs := TArray<string>.Create(ConfigPorDefecto);
end;

function DprojDe(const AProject: string): string;
begin
  Result := AProject;
  if EsFuentePrincipal(Result) then
    Result := TPath.ChangeExtension(Result, '.dproj');
end;

function EsFuentePrincipal(const APath: string): Boolean;
begin
  Result := TieneExtension(APath, ['.dpr', '.dpk']);
end;

function EsProyectoOSuFuente(const APath: string): Boolean;
begin
  Result := EsDproj(APath) or EsFuentePrincipal(APath);
end;

function DprDe(const AProject: string): string;
begin
  Result := AProject;
  if EsDproj(Result) then
  begin
    Result := TPath.ChangeExtension(AProject, '.dpr');
    var Dpk := TPath.ChangeExtension(AProject, '.dpk');
    if not TFile.Exists(Result) and TFile.Exists(Dpk) then
      Result := Dpk;
  end;
end;

function FuentesDelProyecto(const AProject: string): TArray<string>;
begin
  Result := [];
  if not EsDproj(AProject) then
    Exit(TArray<string>.Create(AProject));
  try
    var Dir := CarpetaDelDproj(AProject);
    for var V in AllTagValues(LeeTexto(AProject, [ltJaula]), 'MainSource') do
    begin
      var Fuente := RutaDesde(Dir, V.Trim);
      // sin repetir la MISMA ruta, exacta: en una carpeta que distingue mayusculas, Main.dpr y
      // main.dpr son dos fuentes, y la puerta del build juzgaba solo una (familia de H1 de la
      // ronda de revisores de la 1.35)
      if (Fuente <> '') and EsFuentePrincipal(Fuente) and (IndexStr(Fuente, Result) < 0) then
        Result := Result + [Fuente];
    end;
  except
    // sin su .dproj legible, lo que diga su nombre (abajo)
    Result := [];
  end;
  if Length(Result) = 0 then
    Result := TArray<string>.Create(DprDe(AProject));
end;

function FuentePrincipalDe(const AProject: string): string;
begin
  Result := FuentesDelProyecto(AProject)[0];
end;

function PropiedadDelProyecto(const ADproj, APlat, AConfig, ATag: string): string;
var
  Xml: string;
begin
  Result := '';
  try
    Xml := LeeTexto(ADproj, [ltJaula]);
  except
    Exit;
  end;
  // lo que lee ESE build (plataforma Y config), con el lector del build, el
  // juez de la puerta: el primer <PlatformSDK> del fichero le daba a un build
  // OSX64 el SDK de Linux64, y el lector por plataforma no veia el grupo de
  // una config (revisor D, 21-oct-2026)
  Result := EffectiveProperty(Xml, ATag, APlat, AConfig);
end;

function CarpetaDelDproj(const ADproj: string): string;
begin
  Result := TPath.GetDirectoryName(TPath.GetFullPath(ADproj));
end;

function ProyectoConOtroNombreQueSuFuente(const AProject: string; out AFuente: string): Boolean;
var
  Fuente: string;
begin
  AFuente := '';
  try
    Fuente := FuentePrincipalDe(AProject);
  except
    Exit(False); // lo que no se lee no cuenta
  end;
  AFuente := TPath.GetFileName(Fuente);
  // los NOMBRES, como los compara Windows (SameFileName): uno de cada carpeta no importa
  Result := (Fuente <> '') and not SameFileName(TPath.GetFileNameWithoutExtension(Fuente),
    TPath.GetFileNameWithoutExtension(AProject));
end;

function FuentePrincipalDelBuild(const AProject, APlatform, AConfig: string): string;
begin
  Result := '';
  if EsDproj(AProject) then
  try
    var Escrita := PropiedadDelProyecto(AProject, APlatform, AConfig, 'MainSource').Trim;
    if Escrita <> '' then
    begin
      // desde la carpeta del .dproj, como lo lee msbuild (RutaDesde, como FuentesDelProyecto)
      var Fuente := RutaDesde(CarpetaDelDproj(AProject), Escrita);
      if (Fuente <> '') and EsFuentePrincipal(Fuente) then
        Result := Fuente;
    end;
  except
    // sin su .dproj legible, la de siempre (abajo)
    Result := '';
  end;
  if Result = '' then
    Result := FuentePrincipalDe(AProject);
end;

function MainSourceConNombre(const AXml, ANombre: string): string;
begin
  Result := '';
  for var V in AllTagValues(AXml, 'MainSource') do
    if SameText(TPath.GetFileNameWithoutExtension(V.Trim), ANombre) then
      Exit(V.Trim);
end;

function PlataformaNoDeclarada(const AInfo: TDprojInfo; const APlatform: string;
  ADesactivadaVale: Boolean): string;
var
  P: TDprojPlatform;
begin
  Result := '';
  if AInfo.Declara(APlatform) then
    Exit;
  if ADesactivadaVale then
    for P in AInfo.Platforms do
      if SameText(P.Name, APlatform) then
        Exit;
  Result := MsgFmt(SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT,
    [APlatform, ONinguno(string.Join(', ', AInfo.Activas)), APlatform]);
end;

function TDprojInfo.CanTarget(const APlatform: string; out AReason: string): Boolean;
begin
  AReason := '';
  // VCL is Windows-only: Vcl.Forms does not exist on Linux/macOS/mobile.
  if SameText(FrameworkType, FRAMEWORK_TYPE_VCL) and not IsLocalPlatform(APlatform) then
  begin
    AReason := MsgFmt(SF_CFG_VCL_SOLO_WINDOWS_FMT, [APlatform]);
    Exit(False);
  end;
  Result := True;
end;

function PaclientPlatformsList: string;
begin
  Result := string.Join(', ', PACLIENT_PLATFORMS);
end;

function PlataformaDePaclient(const AValor: string): string;
begin
  for var P in PACLIENT_PLATFORMS do
    if SameText(P, AValor) then
      Exit(P);
  Result := '';
end;

{ Una letra, cifra o marca de fuera de ASCII, de cualquier alfabeto: no inyecta nada en el XML, en msbuild
  ni en una linea de ordenes. La regla de una carpeta de salida (ValidOutputFolder) y la del nombre de una
  configuracion, que se habia quedado en ASCII: "Produccion" con su acento se negaba (C7, medido). }
function EsLetraFueraDeAscii(C: Char): Boolean;
begin
  Result := (Ord(C) >= $80) and (C.IsLetterOrDigit or (C.GetUnicodeCategory in
    [TUnicodeCategory.ucNonSpacingMark, TUnicodeCategory.ucCombiningMark]));
end;

function NombreDeConfigNoValido(const AConfig: string): Boolean;
var
  C: Char;
begin
  for C in AConfig do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_', '-', '.', ' ']) and not EsLetraFueraDeAscii(C) then
      Exit(True);
  Result := False;
end;

function ConfigDelBuild(const AInfo: TDprojInfo; const ARaw: string; out AConfig: string): string;
begin
  Result := '';
  AConfig := ARaw.Trim;
  var DeLaSeleccion := AConfig = '';
  if DeLaSeleccion then
    AConfig := AInfo.ConfigPorDefecto;
  // el nombre antes que la lista: con la lista vacia se aceptaba todo, y un
  // nombre que el proyecto declara no es por eso un nombre limpio
  if NombreDeConfigNoValido(AConfig) then
    Exit(MsgFmt(SR_BUILD_CONFIG_FMT, [AConfig]));
  // Base no es una configuracion que se compile: es de la que heredan las
  // demas, y el IDE no la deja activar (lo que se compila aqui se compila
  // igual en el IDE); compilaba con los ajustes de la base en Win64\Base\
  var Validas := AInfo.Compilables;
  if SameText(AConfig, 'Base') then
    Exit(MsgFmt(SR_CFG_BASE_NO_SE_COMPILA_FMT, [string.Join(', ', Validas)]));
  if Length(AInfo.Configs) = 0 then
    Exit;
  // con SU nombre: lo que teclea el agente solo elige
  for var C in Validas do
    if SameText(C, AConfig) then
    begin
      AConfig := C;
      Exit;
    end;
  if DeLaSeleccion then
    Result := MsgFmt(SR_CFG_SELECCIONADA_NO_DECLARADA_FMT, [AConfig, string.Join(', ', Validas)])
  else
    Result := MsgFmt(SR_TEST_CONFIG_FMT, [AConfig, string.Join(', ', Validas)]);
end;

function BloqueDePlataformas(const AXml: string; out ABloque: TTramoXml): Boolean;
var
  B: TArray<TTramoXml>;
begin
  B := TramosDeEtiqueta(AXml, 'Platforms');
  Result := Length(B) > 0;
  if Result then
    ABloque := B[0];
end;

function PlataformasDelBloque(const AXml: string): TArray<TPlataformaDelBloque>;
var
  P: TPlataformaDelBloque;
begin
  Result := [];
  for var B in TramosDeEtiqueta(AXml, 'Platforms') do
    for var T in TramosDentro(AXml, 'Platform', B) do
    begin
      P.Nombre := AtributoDeTramo(AXml, T, 'Platform', 'value').Trim;
      if P.Nombre = '' then
        Continue;
      P.Activa := SameText(ValorDeTramo(AXml, T).Trim, 'True');
      P.Tramo := T;
      Result := Result + [P];
    end;
end;

function ClavesDeVersion(const AXml: string): TArray<TClaveDeVersion>;
var
  C: TClaveDeVersion;
  Base, Igual: Integer;
begin
  Result := [];
  for var T in TramosDeEtiqueta(AXml, 'VerInfo_Keys') do
  begin
    // por trozos ESCRITOS (el ';' de un &amp; no separa), con su posicion
    // para reescribir un valor en su sitio; uno con un CDATA o un comentario
    // dentro no se sabe reescribir y no se toca
    var Escrito := Copy(AXml, T.Ini, T.Fin - T.Ini);
    if Escrito.Contains('<') then
      Continue;
    Base := T.Ini;
    for var Trozo in TrozosEscritos(Escrito) do
    begin
      Igual := Pos('=', Trozo);
      if Igual > 0 then
      begin
        C.Nombre := Copy(Trozo, 1, Igual - 1).Trim;
        C.Ini := Base + Igual;
        C.Fin := Base + Length(Trozo);
        Result := Result + [C];
      end;
      Inc(Base, Length(Trozo) + 1);
    end;
  end;
end;

function EsClaveDeVersion(const AXml, AClave: string): Boolean;
begin
  for var C in ClavesDeVersion(AXml) do
    if SameText(C.Nombre, AClave.Trim) then
      Exit(True);
  Result := False;
end;

function ClaveDeVersionDelBuild(const AXml, AClave, APlatform, AConfig: string;
  out AValor: string): Boolean;
begin
  AValor := '';
  // la cadena que ese build lee, ya resuelta (las entidades no separan), a trozos
  for var Trozo in EffectiveProperty(AXml, 'VerInfo_Keys', APlatform, AConfig).Split([';']) do
  begin
    var Igual := Pos('=', Trozo);
    if (Igual > 1) and SameText(Copy(Trozo, 1, Igual - 1).Trim, AClave.Trim) then
    begin
      AValor := Copy(Trozo, Igual + 1, MaxInt);
      Exit(True);
    end;
  end;
  Result := False;
end;

function XmlPlataformaDelBloque(const APlatform: string; AActiva: Boolean): string;
begin
  Result := '<Platform ' + XmlAtributo('value', APlatform) + '>' +
    IfThen(AActiva, 'True', 'False') + '</Platform>';
end;

function SelectorDe(const AXml, ATag: string; out ATramo: TTramoXml): Boolean;
begin
  // el selector no lleva value: <Platform value="Win64">True</Platform> es
  // una entrada del bloque <Platforms>, no el que elige
  for var T in TramosDeEtiqueta(AXml, ATag) do
    if (AtributoDeTramo(AXml, T, ATag, 'Condition') <> '') and
       (AtributoDeTramo(AXml, T, ATag, 'value') = '') then
    begin
      ATramo := T;
      Exit(True);
    end;
  Result := False;
end;

function XmlSelector(const ATag, AValor: string): string;
begin
  Result := '<' + ATag + ' ' + XmlAtributo('Condition', '''$(' + ATag + ')''==''''') + '>' +
    XmlEscape(AValor) + '</' + ATag + '>';
end;

function ReadDproj(const ADprojPath: string): TDprojInfo;
var
  Xml: string;
begin
  Result := Default(TDprojInfo);
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then
    Exit;
  try
    Xml := LeeTexto(ADprojPath, [ltJaula]);
  except
    Exit;
  end;
  Result := InfoDeDproj(Xml);
end;

function DprojIncompleto(const AXml: string): Boolean;
var
  Low: string;
begin
  // el raiz abre y no cierra (un upload cortado): por el escaner de etiquetas
  // de esta unidad, que solo da por elemento lo que cierra. Un texto sin
  // <Project> no es incompleto, es otra cosa (lo dira el cargador del IDE)
  Low := TextoDeBusqueda(AXml);
  Result := (Length(AperturasDe(Low, 'Project')) > 0) and
    (Length(TramosEnTexto(AXml, Low, 'Project')) = 0);
end;

function InfoDeDproj(const AXml: string): TDprojInfo;
var
  D: TDprojPlatform;
  T: TTramoXml;
begin
  Result := Default(TDprojInfo);
  Result.Incompleto := DprojIncompleto(AXml);
  // Build configurations: <BuildConfiguration Include="Debug">
  Result.Configs := AllTagAttr(AXml, 'BuildConfiguration', 'Include');
  // las plataformas, por EL lector del bloque
  Result.Platforms := [];
  for var P in PlataformasDelBloque(AXml) do
  begin
    D.Name := P.Nombre;
    D.Enabled := P.Activa;
    Result.Platforms := Result.Platforms + [D];
  end;
  // la plataforma y la configuracion por defecto: los selectores, los que
  // compilan el IDE y msbuild si nadie pide otra
  if SelectorDe(AXml, 'Platform', T) then
    Result.DefaultPlatform := ValorDeTramo(AXml, T).Trim;
  if SelectorDe(AXml, 'Config', T) then
    Result.DefaultConfig := ValorDeTramo(AXml, T).Trim;
  // el marco y el tipo de aplicacion, los que fija msbuild para el build por defecto
  // (EL juez, EffectiveProperty): se tomaba el PRIMERO del texto, el de un grupo que
  // no se aplica tambien (P5 de los revisores de la 1.33; ConfigFabricator ya lo
  // preguntaba asi)
  Result.FrameworkType := EffectiveProperty(AXml, 'FrameworkType', Result.DefaultPlatform,
    Result.DefaultConfig).Trim;
  Result.AppType := EffectiveProperty(AXml, 'AppType', Result.DefaultPlatform, Result.DefaultConfig).Trim;
end;

type
  TPlataformaConocida = record
    Nombre: string;
    Sistema: TSistemaDePlataforma;
    Maquina: Word; // IMAGE_FILE_MACHINE_* de un binario de Windows; 0 en el resto
    Abi: string;   // la carpeta library\lib\<abi> del .apk; '' fuera de Android
    // la que se le da tal cual al motor (DelphiLSP): las demas, como Win32.
    // POLITICA de la casa, no medida contra el motor para Win64x y
    // WinARM64EC (P9 de la revision de la 1.22.0: eran dos literales en el
    // fabricante de sus ajustes)
    DelMotor: Boolean;
    // su Deploy de tienda (BT_BuildType=AppStore) deja un .aab y no un .apk:
    // el juez, CodeGear.Deployment.targets 338-339 ($(cAndroidArm64Platform))
    AabEnTienda: Boolean;
  end;

const
  { Las plataformas de Delphi y lo que es cada una. Son las mismas 13 que las
    claves Library del registro del IDE (medido el 18-oct-2026 en el HKCU del
    servicio, iOSDevice32/iOSSimulator incluidas), pero el registro no dice
    el sistema, la maquina ni el ABI: no hay juez que los diga, y esta es la
    UNA tabla que los dice (test_paisaje la vigila). Win64x y WinARM64EC son
    de Delphi: su lib\ trae .dcu. WinARM64EC es la maquina ARM64 (un binario
    ARM64EC solo corre en un Windows ARM64). }
  PLATAFORMAS: array [0 .. 12] of TPlataformaConocida = (
    (Nombre: 'Win32'; Sistema: spWindows; Maquina: $014C; Abi: ''; DelMotor: True; AabEnTienda: False),
    (Nombre: 'Win64'; Sistema: spWindows; Maquina: $8664; Abi: ''; DelMotor: True; AabEnTienda: False),
    (Nombre: 'Win64x'; Sistema: spWindows; Maquina: $8664; Abi: ''; DelMotor: False; AabEnTienda: False),
    (Nombre: 'WinARM64EC'; Sistema: spWindows; Maquina: $AA64; Abi: ''; DelMotor: False; AabEnTienda: False),
    (Nombre: 'OSX64'; Sistema: spMacOS; Maquina: 0; Abi: ''; DelMotor: False; AabEnTienda: False),
    (Nombre: 'OSXARM64'; Sistema: spMacOS; Maquina: 0; Abi: ''; DelMotor: False; AabEnTienda: False),
    (Nombre: 'Linux64'; Sistema: spLinux; Maquina: 0; Abi: ''; DelMotor: False; AabEnTienda: False),
    (Nombre: 'Android'; Sistema: spAndroid; Maquina: 0; Abi: 'armeabi-v7a'; DelMotor: False; AabEnTienda: False),
    (Nombre: 'Android64'; Sistema: spAndroid; Maquina: 0; Abi: 'arm64-v8a'; DelMotor: False; AabEnTienda: True),
    (Nombre: 'iOSDevice32'; Sistema: spIOS; Maquina: 0; Abi: ''; DelMotor: False; AabEnTienda: False),
    (Nombre: 'iOSDevice64'; Sistema: spIOS; Maquina: 0; Abi: ''; DelMotor: False; AabEnTienda: False),
    (Nombre: 'iOSSimARM64'; Sistema: spIOS; Maquina: 0; Abi: ''; DelMotor: False; AabEnTienda: False),
    (Nombre: 'iOSSimulator'; Sistema: spIOS; Maquina: 0; Abi: ''; DelMotor: False; AabEnTienda: False));

{ La fila de APlatform en PLATAFORMAS, sin mirar mayusculas. }
function DatosDePlataforma(const APlatform: string; out AFila: TPlataformaConocida): Boolean;
begin
  for var P in PLATAFORMAS do
    if SameText(P.Nombre, APlatform.Trim) then
    begin
      AFila := P;
      Exit(True);
    end;
  Result := False;
end;

function SistemaDePlataforma(const APlatform: string): TSistemaDePlataforma;
var
  P: TPlataformaConocida;
begin
  if DatosDePlataforma(APlatform, P) then
    Result := P.Sistema
  else
    Result := spDesconocido;
end;

function IsLocalPlatform(const APlatform: string): Boolean;
begin
  Result := SistemaDePlataforma(APlatform) = spWindows;
end;

function PlataformaParaElMotor(const APlatform: string): string;
var
  P: TPlataformaConocida;
begin
  if DatosDePlataforma(APlatform, P) and P.DelMotor then
    Result := P.Nombre
  else
    Result := 'Win32';
end;

function SistemaDelPAServer(const APlatform: string): TSistemaDePlataforma;
begin
  Result := SistemaDePlataforma(APlatform);
  case Result of
    spIOS: Result := spMacOS;
    spAndroid: Result := spDesconocido;
  end;
end;

{ Si este Windows ejecuta en modo usuario un binario de AMaquina. Lo dice
  GetMachineTypeAttributes (Windows 11 y Server 2022; medido aqui: I386 5,
  AMD64 3, ARM64 0); antes, IsWow64Process2 da la maquina nativa (Windows 10
  1709), y la x86 corre siempre por WOW64. }
function WindowsEjecuta(AMaquina: Word): Boolean;
type
  TGetMachineTypeAttributes = function(Machine: Word; out Attributes: DWORD): HRESULT; stdcall;
  TIsWow64Process2 = function(hProcess: THandle; out ProcessMachine, NativeMachine: Word): BOOL; stdcall;
const
  MAQUINA_I386 = $014C;
  MAQUINA_AMD64 = $8664;
  USER_ENABLED = 1;
var
  K: HMODULE;
  Atributos: TGetMachineTypeAttributes;
  Wow64: TIsWow64Process2;
  Dato: DWORD;
  Proceso, Nativa: Word;
begin
  K := GetModuleHandle(kernel32);
  @Atributos := GetProcAddress(K, 'GetMachineTypeAttributes');
  if Assigned(Atributos) then
    Exit(Succeeded(Atributos(AMaquina, Dato)) and (Dato and USER_ENABLED <> 0));
  @Wow64 := GetProcAddress(K, 'IsWow64Process2');
  if Assigned(Wow64) and Wow64(GetCurrentProcess, Proceso, Nativa) then
    Exit((AMaquina = Nativa) or (AMaquina = MAQUINA_I386));
  // un Windows anterior: el servidor es de 64 bits, asi que x64 (y x86)
  Result := (AMaquina = MAQUINA_AMD64) or (AMaquina = MAQUINA_I386);
end;

function CorreEnEstaMaquina(const APlatform: string): Boolean;
var
  P: TPlataformaConocida;
begin
  Result := DatosDePlataforma(APlatform, P) and (P.Sistema = spWindows) and
    WindowsEjecuta(P.Maquina);
end;

function PlataformasQueCorrenAqui: string;
begin
  Result := '';
  for var P in PLATAFORMAS do
    if CorreEnEstaMaquina(P.Nombre) then
      Result := Result + IfThen(Result <> '', ', ') + P.Nombre;
end;

function ExtensionDeEjecutable(const APlatform: string): string;
begin
  case SistemaDePlataforma(APlatform) of
    spWindows: Result := '.exe';
    spAndroid: Result := '.so';
  else
    Result := '';
  end;
end;

function LibreriaDelApk(const AProyecto: string): string;
begin
  Result := 'lib' + AProyecto + '.so';
end;

function PaqueteDeAndroid(const ADprojXml, ADir, ABase, APlatform, AConfig: string): string;
var
  P: TPlataformaConocida;
  Carpeta, Ext: string;
begin
  Result := '';
  if not DatosDePlataforma(APlatform, P) or (P.Sistema <> spAndroid) then
    Exit;
  // $(APK_FolderName): $(PROJECTNAME) si lo hay, si no $(MSBuildProjectName).
  // El IDE lo escribe con Condition="'$(ProjectName)'==''", que el lector no
  // da por aplicada (un nombre de fuera): vale el del fichero, el mismo salvo
  // en un .dproj renombrado a mano
  Carpeta := EffectiveProperty(ADprojXml, 'ProjectName', APlatform, AConfig).Trim;
  if Carpeta = '' then
    Carpeta := ABase;
  // $(APK_EXT)
  if P.AabEnTienda and
     SameText(EffectiveProperty(ADprojXml, 'BT_BuildType', APlatform, AConfig).Trim, 'AppStore') then
    Ext := '.aab'
  else
    Ext := '.apk';
  // $(APK_OutputDir)$(APK_FolderName)\bin\$(MSBuildProjectName)$(APK_EXT)
  Result := TPath.Combine(SalidaDelBinario(ADprojXml, ADir, ABase, APlatform, AConfig),
    Carpeta + '\bin\' + ABase + Ext);
end;

function CarpetaDeLibreriasDelApk(const APlatform: string): string;
var
  P: TPlataformaConocida;
begin
  Result := '';
  if DatosDePlataforma(APlatform, P) and (P.Abi <> '') then
    Result := 'library\lib\' + P.Abi + '\';
end;

const
  // MSBuild tasks whose presence turns a build into arbitrary execution or an
  // out-of-tree file write. Desde la 1.21.2 la puerta es la LISTA BLANCA de
  // abajo (ElementoNoAdmitido): esta lista queda de segunda barrera (tambien
  // dentro de un comentario) y para nombrar el porque de una tarea conocida;
  // cualquiera de ellas needs AllowBuildScripts en su workspace. Local names,
  // lowercase; HasElement matches them with or without a namespace prefix.
  //   exec/usingtask/code  -> run a shell / load a task assembly / inline code
  //   copy..touch          -> plant, move or delete files by arbitrary path
  //   write*/downloadfile   -> write a file (a payload, a .targets for later)
  //   unzip/zipdirectory    -> materialise files from an archive
  //   csc/vbc/fsc/xslt/genres-> invoke a compiler / transform = run a program
  DANGER_TASKS: array [0 .. 20] of string = (
    'exec', 'usingtask', 'code', 'msbuild',
    'copy', 'move', 'delete', 'makedir', 'removedir', 'touch',
    'writelinestofile', 'writecodefragment', 'downloadfile',
    'readlinesfromfile', // Lectura de una ruta arbitraria durante el build.
    'unzip', 'zipdirectory',
    'csc', 'vbc', 'fsc', 'xslttransformation', 'generateresource');

  { LISTA BLANCA del build compile-only (1.21.2, ElementoNoAdmitido): lo que
    puede haber bajo <Project> y dentro de un <Target>; dentro de una tarea
    admitida, nada; lo demas se niega por su nombre. Nombres
    locales, en minusculas. OPACOS: lo de dentro no se mira - un
    PropertyGroup/ItemGroup lleva propiedades, items y metadatos (texto para
    msbuild, aunque se llamen Exec) y ProjectExtensions lo ignora msbuild. }
  ELEMENTOS_DE_PROJECT: array [0 .. 4] of string =
    ('propertygroup', 'itemgroup', 'import', 'projectextensions', 'target');
  { ...sin PropertyGroup (1.39): una propiedad puesta mientras el build corre no tiene un valor que la
    puerta sepa - la daba por vacia -, y con dos trozos de dentro se componia una ruta de FUERA que dcc
    leia (medido el 26-dic-2026, tambien con la 1.37.0). Por lo mismo, tampoco el <Output> de una tarea
    (CallTarget devuelve lo que diga el Returns de otro Target): la puerta de las ordenes (BUILD-094)
    niega el que llega a una linea, y Icon_MainIcon, que no llega a ninguna, pasaba. Censo de ese dia:
    0 de 5.675 ficheros de proyecto reales tienen una de las dos cosas dentro de un Target }
  ELEMENTOS_DE_TARGET: array [0 .. 5] of string =
    ('message', 'warning', 'error', 'calltarget', 'onerror', 'itemgroup');
  ELEMENTOS_OPACOS: array [0 .. 2] of string =
    ('propertygroup', 'itemgroup', 'projectextensions');
  { ...y los ATRIBUTOS de la raiz <Project>, por la misma lista blanca: el que escribe el IDE
    (xmlns, y sus xmlns:prefijo; medido el 17-dic-2026 en 5.272 ficheros de proyecto reales: ni
    un .dproj, .optset, .deployproj o .groupproj con otro), y NADA mas: DefaultTargets y
    ToolsVersion no los escribe el IDE, y "inocuos" era una teoria sin medir (ToolsVersion elige
    de que carpeta de herramientas cargan los imports; ronda 5 de la 1.35). Lo demas cambia
    lo que corre: TreatAsLocalProperty deja que el proyecto pise las globales de la orden (un
    PreBuildEvent corria con la cuenta del servicio pese a /p:PreBuildEvent=, medido: 4S1 de
    la ronda 4 de la 1.35), InitialTargets corre targets antes que los pedidos, Sdk importa. }
  ATRIBUTOS_DE_PROJECT: array [0 .. 0] of string = ('xmlns');
  { Los eventos de build de RAD Studio: un texto de shell, que el runner
    vacia (BUILD-018) y HazardScan juzga; no son rutas (ValoresQueLeeElBuild
    los salta). Como los escribe el IDE, que es como van a la orden de
    msbuild; quien los busca no distingue mayusculas (EventosDeBuild). }
  EVENTOS_DE_BUILD: TArray<string> =
    ['PreBuildEvent', 'PostBuildEvent', 'PreLinkEvent', 'PostLinkEvent', 'BuildEvent'];
  { Opciones LIBRES al compilador: su texto va tal cual a la linea de
    ordenes de dcc/brcc32 (CodeGear.Delphi.Targets), y un texto libre no se
    juzga: HazardScan las niega si no estan vacias. }
  OPCIONES_LIBRES: array [0 .. 2] of string =
    ('DCC_AdditionalSwitches', 'BRCC_UserSuppliedOptions', 'BRCC_ResponseFilename');
  { LocalCommand/RemoteCommand de un DeployFile del .deployproj: el Deploy los
    entrega a un ejecutor (en local, o en la maquina destino por PAServer). Son
    una linea de ordenes LIBRE del agente hacia un ejecutor; como las opciones
    y los eventos, HazardScan las niega si no estan vacias. Lo que generamos va
    vacio (plantilla, Lsp.Dproj:3015-3016). V1 de la 1.23. }
  DEPLOY_COMANDOS: array [0 .. 1] of string = ('LocalCommand', 'RemoteCommand');
  { Las propiedades del paquete de Android son de los targets del IDE
    (CodeGear.Deployment.Targets, APK_OutputDir, APK_RootDir, APK_BinDir...):
    ningun proyecto escribe una (0 en ~800 .dproj/.deployproj/.optset medidos
    el 2-dic-2026: ejemplos del IDE, sandbox y NAS). HazardScan niega la que
    venga, por su prefijo: regla de la casa, sin juez de "que propiedad es un
    destino" (la familia entera es de los targets). En minusculas, como da los
    nombres ElementosDe. }
  PREFIJO_DEL_PAQUETE_DE_ANDROID = 'apk_';

function EsTextoLibreDelBuild(const ANombre: string): Boolean;
begin
  Result := MatchText(ANombre.Trim, EVENTOS_DE_BUILD) or MatchText(ANombre.Trim, OPCIONES_LIBRES);
end;

function EsDelPaqueteDeAndroid(const ANombre: string): Boolean;
begin
  Result := StartsText(PREFIJO_DEL_PAQUETE_DE_ANDROID, ANombre.Trim);
end;

function QuitaDondeEste(var AXml: string; const ATag: string; out AValores: TArray<string>): Boolean;
var
  Mal: string;
  Tramos: TArray<TTramoXml>;
begin
  AValores := [];
  Tramos := [];
  for var E in ElementosDe(AXml, Mal) do
    if SameText(E.Nombre, ATag.Trim) and
       not MatchText(ATag.Trim, E.Ruta) then // la de dentro de otra igual se va con ella
    begin
      Tramos := Tramos + [E.Tramo];
      AValores := AValores + [ValorDeTramo(AXml, E.Tramo)];
    end;
  Result := (Mal = '') and (Length(Tramos) > 0);
  if not Result then
    Exit;
  // de la ultima a la primera: las de delante no se mueven
  for var K := High(Tramos) downto 0 do
    QuitaConSuLinea(AXml, Tramos[K].Abre, Tramos[K].Cierra);
end;

function EventosDeBuild: TArray<string>;
begin
  Result := Copy(EVENTOS_DE_BUILD);
end;

function ValidOutputFolder(const AFolder: string; out AClean: string): Boolean;
var
  C: Char;
  Seg: string;
begin
  Result := False;
  AClean := AFolder.Trim.Trim(['"']).Trim;
  AClean := ConBarrasDeWindows(AClean);
  while AClean.StartsWith('\') do AClean := AClean.Substring(1);
  while AClean.EndsWith('\') do AClean := AClean.Substring(0, AClean.Length - 1);
  if AClean = '' then Exit;
  if AClean.Contains('..') or AClean.Contains(':') then Exit; // no escape, no drive
  // de ASCII, la lista de siempre; fuera de ASCII, lo que Unicode llama letra,
  // cifra o marca (la tilde de una forma descompuesta), de cualquier alfabeto.
  // Lo que inyecta en el XML, en msbuild o en el literal del .dpr es ASCII y
  // sigue fuera, y tambien lo que el XML no admite (U+FFFE) o no se ve (un
  // espacio duro, un control C1). Gramatica de la casa: no hay juez de "apta
  // para nuestros escritores". "Modulos" con su acento se negaba (revisor del
  // paisaje de la 1.29, B6)
  for C in AClean do
    if not (CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_', '-', '.', ' ', '\']) or EsLetraFueraDeAscii(C)) then
      Exit;
  for Seg in AClean.Split(['\']) do
    if Seg.Trim = '' then Exit; // no empty segments (\\ , trailing, etc.)
  Result := True;
end;

function KnownPlatformsList: string;
begin
  Result := string.Join(', ', PlataformasConocidas);
end;

function PlataformasConocidas: TArray<string>;
begin
  Result := nil;
  for var P in PLATAFORMAS do
    Result := Result + [P.Nombre];
end;

function NegativaDePlataforma(const ARaw: string): string;
begin
  Result := MsgFmt(SR_PLATAFORMA_NO_VALIDA_FMT, [ARaw.Trim, KnownPlatformsList]);
end;

function PlataformaPedida(const ARaw: string; out APlataforma: string): string;
begin
  Result := '';
  APlataforma := CanonicalPlatform(ARaw);
  if APlataforma = '' then
    Result := NegativaDePlataforma(ARaw);
end;

function PlataformaDelBuild(const APedida: string; const AInfo: TDprojInfo): string;
begin
  Result := APedida;
  if Result = '' then
    Result := AInfo.PlataformaPorDefecto;
end;

function CanonicalPlatform(const AName: string): string;
var
  P: TPlataformaConocida;
begin
  Result := '';
  if DatosDePlataforma(AName, P) then
    Result := P.Nombre; // canonical casing, and proven metachar-free
end;

function PlataformaDeClaveLibrary(const AClave: string): string;
begin
  if SameText(AClave.Trim, 'Android32') then
    Exit(CanonicalPlatform('Android'));
  Result := CanonicalPlatform(AClave);
end;

function NombreDeClaveLibrary(const AClave: string): string;
begin
  Result := PlataformaDeClaveLibrary(AClave);
  if Result = '' then
    Result := AClave;
end;

function GroupCondition(const APlatform: string; const AClave: string): string;
begin
  if APlatform = '' then
    Result := '''$(' + AClave + ')''!='''''
  else
    Result := '''$(' + AClave + '_' + APlatform + ')''!=''''';
end;

function DefinerCondition(const APlatform: string; const AClave: string): string;
begin
  Result := '(''$(Platform)''==''' + APlatform + ''' and ''$(' + AClave + ')''==''true'') or ' +
    GroupCondition(APlatform, AClave);
end;

function ConfigDefinerCondition(const AConfig, AClave: string): string;
begin
  // las dos mitades, por sus nombradores (se componian aqui a mano)
  Result := ConfigCondition(AConfig) + ' or ' + GroupCondition('', AClave);
end;

function XmlGrupoDefinidor(const APlatform, AClave: string): string;
begin
  Result := '    <PropertyGroup ' + XmlAtributo('Condition', DefinerCondition(APlatform, AClave)) + '>' + sLineBreak +
    LineaXml('        ', AClave + '_' + APlatform, 'true') +
    LineaXml('        ', 'CfgParent', AClave);
  if not SameText(AClave, 'Base') then
    Result := Result + LineaXml('        ', AClave, 'true');
  Result := Result + LineaXml('        ', 'Base', 'true') + '    </PropertyGroup>';
end;

function XmlGrupoDefinidorDeConfig(const AConfig, AClave: string): string;
begin
  Result := '    <PropertyGroup ' + XmlAtributo('Condition', ConfigDefinerCondition(AConfig, AClave)) + '>' + sLineBreak;
  if not SameText(AClave, 'Base') then
    Result := Result + LineaXml('        ', AClave, 'true') + LineaXml('        ', 'CfgParent', 'Base');
  Result := Result + LineaXml('        ', 'Base', 'true') + '    </PropertyGroup>';
end;

function XmlGrupoDeValores(const APlatform, AClave, AProps: string): string;
begin
  Result := '    <PropertyGroup ' + XmlAtributo('Condition', GroupCondition(APlatform, AClave)) + '>' +
    sLineBreak + AProps + '    </PropertyGroup>';
end;

{ Lo que va entre AAntes (sin distinguir mayusculas) y ACierre en ACondicion,
  tal cual esta escrito; '' si no esta. }
function TrozoDeCondicion(const ACondicion, AAntes, ACierre: string): string;
var
  P, Q: Integer;
begin
  Result := '';
  P := Pos(LowerCase(AAntes), LowerCase(ACondicion));
  if P = 0 then
    Exit;
  Inc(P, Length(AAntes));
  Q := Pos(ACierre, ACondicion, P);
  if Q > 0 then
    Result := Copy(ACondicion, P, Q - P);
end;

{ El valor entre comillas que sigue a AClave ('$(Platform)', '$(Config)') en
  ACondicion - '$(Platform)' == 'X' -, tal cual esta escrito; '' si no esta. }
function ValorDeCondicion(const ACondicion, AClave: string): string;
var
  P: Integer;
begin
  P := Pos(LowerCase(AClave), LowerCase(ACondicion));
  if P = 0 then
    Exit('');
  // lo de detras de la clave, y en ello lo de dentro de las comillas siguientes
  Result := TrozoDeCondicion(Copy(ACondicion, P + Length(AClave), MaxInt), '''', '''');
end;

{ La plataforma leida de una Condition con la grafia de las conocidas, y la
  que no lo es tal cual esta escrita: un .deployproj del IDE lleva grupos de
  OSX32, que ya no esta entre ellas, y la vista los dejaba de ensenar }
function ConSuGrafia(const APlataforma: string): string;
begin
  Result := CanonicalPlatform(APlataforma);
  if Result = '' then
    Result := APlataforma;
end;

function EsGrupoDeClave(const ACondicion, AClave: string; ADefinidor: Boolean;
  out APlataforma: string): Boolean; forward;

function PlataformaDeGrupo(const ACondicion: string; ADefinidor: Boolean): string;
begin
  // la inversa del nombrador, por LA inversa de las claves (EsGrupoDeClave,
  // con la de Base): era una segunda inversa, con el literal '$(Base_' dentro
  // (revisor del 21-oct-2026)
  if not EsGrupoDeClave(ACondicion, 'Base', ADefinidor, Result) then
    Result := '';
end;

{ Un nombre de propiedad dentro de un $(...): letras, digitos y _ (lo demas
  -una funcion de propiedad, un registro- no se resuelve). }
function EsNombreDeMacro(const ANombre: string): Boolean;
begin
  Result := ANombre <> '';
  for var C in ANombre do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) then
      Exit(False);
end;

{ AValor con sus $(X) resueltos de izquierda a derecha y UNA sola vez, como
  msbuild expande un valor al definirlo y la cadena de una Condition al
  evaluarla (lo que entra expandido no se vuelve a expandir): Config y
  Platform valen lo pedido, las demas lo que diga ABusca. ADuda queda con el
  nombre del primer macro que no se sabe ('' si ninguno). Para una Condition
  (AParaValor False) no se sabe una dudosa, una desconocida ni una sabida
  con un $( sin resolver dentro: no se pueden comparar. Para un VALOR que el
  build lee (AParaValor True) solo no se sabe una dudosa (puesta por un grupo
  que no se sabe si se aplica, o una global del build); una desconocida (la
  tabla del build, el entorno, otro documento, lo que nadie define) se deja
  escrita como $(X) para que la expanda quien la sabe (la puerta del build,
  con su tabla). False si algo no se resuelve (una funcion de propiedad, un
  item @(, un metadato %(, un macro sin cerrar). }
function ExpandeMacrosDelBuild(var AValor: string; const APlatform, AConfig: string;
  ABusca: TBuscaBandera; var ADuda: string; AParaValor: Boolean = False): Boolean;
var
  Duda: string;
  Parado: Boolean;
begin
  Duda := ADuda;
  // por EL recorrido, con el nombre tal cual: aqui se recortaba, y
  // '$( Config )'=='' era 'Release'=='' para la puerta y ''=='' para msbuild,
  // que aplicaba el grupo (C18 del cierre de la 1.26)
  AValor := RecorreMacros(AValor,
    function(const ANombre: string; out AV: string): TAccionDeMacro
    begin
      Result := amPon;
      if not EsNombreDeMacro(ANombre) then
        Exit(amPara);
      if SameText(ANombre, 'Config') then
        AV := AConfig
      else if SameText(ANombre, 'Platform') then
        AV := APlatform
      else
      begin
        var Bandera := ABusca(ANombre);
        AV := Bandera.Valor;
        if AParaValor and (Bandera.Estado = eDesconocida) then
          Exit(amDeja) // se deja escrito tal cual
        else if (Bandera.Estado <> eSabida) or (not AParaValor and (Pos('$(', AV) > 0)) then
          if Duda = '' then
            Duda := ANombre;
      end;
    end, Parado);
  ADuda := Duda;
  Result := not Parado and (Pos('@(', AValor) = 0) and (Pos('%(', AValor) = 0);
end;

function OpcionDeDccConCarpeta(const AOpcion, ACarpeta: string): string;
begin
  Result := AOpcion + '%22' + ACarpeta + '%22';
end;

{ Los %XX de una cadena de msbuild (dos hexadecimales) como el caracter que
  nombran: msbuild desescapa la cadena de una Condition tras expandirla
  (medido el 21-oct-2026: '%74rue'=='true'). }
function DesescapaDeMsbuild(const S: string): string;

  function Hex(C: Char): Boolean;
  begin
    Result := CharInSet(C, ['0'..'9', 'A'..'F', 'a'..'f']);
  end;

var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '%') and (I + 2 <= Length(S)) and Hex(S[I + 1]) and Hex(S[I + 2]) then
    begin
      Result := Result + Char(StrToInt('$' + Copy(S, I + 1, 2)));
      Inc(I, 3);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

{ Lo que msbuild toma por numero en una comparacion: decimal con signo y
  punto, sin exponente ni blancos, o hexadecimal 0x (medido el 21-oct-2026
  con el msbuild 4.8 del IDE: '1.0', '+1', '1.', '.5' y '0X1' son numeros;
  ' 1 ', '1e3' y 'abc' no). }
function NumeroDeMsbuild(const S: string; out AValor: Double): Boolean;
var
  I: Int64;
  Cuerpo, Entera, Decimal: string;
  Punto: Integer;
begin
  Result := False;
  if S.StartsWith('0x', True) then
  begin
    Cuerpo := S.Substring(2);
    if Cuerpo = '' then
      Exit;
    for var C in Cuerpo do
      if not CharInSet(C, ['0'..'9', 'A'..'F', 'a'..'f']) then
        Exit;
    Result := TryStrToInt64('$' + Cuerpo, I);
    if Result then
      AValor := I;
    Exit;
  end;
  Cuerpo := S;
  if (Cuerpo <> '') and CharInSet(Cuerpo[1], ['+', '-']) then
    Cuerpo := Cuerpo.Substring(1);
  if Cuerpo = '' then
    Exit;
  for var C in Cuerpo do
    if not CharInSet(C, ['0'..'9', '.']) then
      Exit;
  Punto := Pos('.', Cuerpo);
  if Punto > 0 then
  begin
    Entera := Copy(Cuerpo, 1, Punto - 1);
    Decimal := Copy(Cuerpo, Punto + 1, MaxInt);
    if Pos('.', Decimal) > 0 then
      Exit;
  end
  else
  begin
    Entera := Cuerpo;
    Decimal := '';
  end;
  if (Entera = '') and (Decimal = '') then
    Exit;
  if Entera = '' then
    Entera := '0';
  if Decimal = '' then
    Decimal := '0';
  Result := TryStrToFloat(Entera + '.' + Decimal, AValor, TFormatSettings.Invariant);
  if Result and (S[1] = '-') then
    AValor := -AValor;
end;

{ Lo que msbuild toma por booleano: true/on/yes y !false/!off/!no, false/off/
  no y !true/!on/!yes, sin distinguir mayusculas (medido el 21-oct-2026);
  un numero no es un booleano ('true'=='1' es falso). }
function BooleanoDeMsbuild(const S: string; out AValor: Boolean): Boolean;
begin
  Result := True;
  if MatchText(S, ['true', 'on', 'yes', '!false', '!off', '!no']) then
    AValor := True
  else if MatchText(S, ['false', 'off', 'no', '!true', '!on', '!yes']) then
    AValor := False
  else
    Result := False;
end;

function EsVerdadDeMsbuild(const S: string): Boolean;
var
  B: Boolean;
begin
  Result := BooleanoDeMsbuild(S, B) and B;
end;

{ 'a'=='b' como lo decide msbuild: los dos numeros, como numeros; si no, los
  dos booleanos, como booleanos; si no, texto sin distinguir mayusculas
  (medido el 21-oct-2026 con el msbuild del IDE: 'yes'=='true', '1.0'=='1',
  '0x1'=='1' y 'TRUE'=='yes' son ciertas; 'abc'=='1.0' y 'true'=='1' no). }
function IgualesComoMsbuild(const A, B: string): Boolean;
var
  NA, NB: Double;
  BA, BB: Boolean;
begin
  if NumeroDeMsbuild(A, NA) and NumeroDeMsbuild(B, NB) then
    Exit(NA = NB);
  if BooleanoDeMsbuild(A, BA) and BooleanoDeMsbuild(B, BB) then
    Exit(BA = BB);
  Result := SameText(A, B);
end;

{ Un elemento de un PropertyGroup que cuelga de la raiz: lo que msbuild
  evalua en la pasada de propiedades. Uno dentro de un Target solo cuenta al
  ejecutarlo y uno en ProjectExtensions nunca (medido el 21-oct-2026): ni
  ponen banderas ni los lee el lector. }
function EsDeGrupoDeLaRaiz(const AElemento: TElementoXml): Boolean;
begin
  Result := (Length(AElemento.Ruta) = 2) and (AElemento.Ruta[1] = 'propertygroup');
end;

function PropiedadesDefinidas(const AElementos: TArray<TElementoXml>): TArray<string>;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    L.CaseSensitive := False;
    for var E in AElementos do
      if EsDeGrupoDeLaRaiz(E) and (L.IndexOf(E.Escrito) < 0) then
        L.Add(E.Escrito);
    Result := L.ToStringArray;
  finally
    L.Free;
  end;
end;

function EvaluaCondicion(const ACondicion, APlatform, AConfig: string;
  ABusca: TBuscaBandera): TVeredicto;
var
  S: string;
  P: Integer;
  Duda: string; // el primer macro dudoso o desconocido de la comparacion en curso ('' si ninguno)
  Cruda: string; // la ultima cadena que leyo Cadena, como esta escrita

  procedure SaltaBlancos;
  begin
    while (P <= Length(S)) and (S[P] <= ' ') do
      Inc(P);
  end;

  // la palabra APalabra en P, seguida de blanco, parentesis o comilla
  function EsPalabra(const APalabra: string): Boolean;
  var
    N: Integer;
  begin
    N := Length(APalabra);
    Result := SameText(Copy(S, P, N), APalabra) and
      ((P + N > Length(S)) or (S[P + N] <= ' ') or CharInSet(S[P + N], ['(', '''']));
  end;

  function Palabra(const APalabra: string): Boolean;
  begin
    Result := EsPalabra(APalabra);
    if Result then
      Inc(P, Length(APalabra));
  end;

  // lo que no se entiende se salta hasta el siguiente and / or / ')' de este
  // nivel (o el final), para que el resto de la condicion cuente igual
  procedure SaltaDesconocido;
  var
    Nivel: Integer;
    EnComillas: Boolean;
  begin
    Nivel := 0;
    EnComillas := False;
    while P <= Length(S) do
    begin
      if S[P] = '''' then
        EnComillas := not EnComillas
      else if not EnComillas then
      begin
        if S[P] = '(' then
          Inc(Nivel)
        else if S[P] = ')' then
        begin
          if Nivel = 0 then
            Exit;
          Dec(Nivel);
        end
        else if (Nivel = 0) and (P > 1) and (S[P - 1] <= ' ') and
                (EsPalabra('and') or EsPalabra('or')) then
          Exit;
      end;
      Inc(P);
    end;
  end;

  // la cadena entre comillas simples que empieza en P, con sus $(X) resueltos
  // UNA vez (ExpandeMacrosDelBuild, lo mismo que al fijar un valor: Config y
  // Platform valen lo pedido, las demas lo que diga ABusca, y una dudosa o
  // desconocida deja la comparacion en no se sabe) y desescapada despues,
  // como msbuild ('%74rue' es 'true'). False si no hay cadena o lleva algo
  // que no se resuelve (una funcion de propiedad, un item, un metadato, un
  // macro sin cerrar)
  function Cadena(out AValor: string): Boolean;
  var
    Q: Integer;
  begin
    Result := False;
    SaltaBlancos;
    if (P > Length(S)) or (S[P] <> '''') then
      Exit;
    Q := Pos('''', S, P + 1);
    if Q = 0 then
      Exit;
    AValor := Copy(S, P + 1, Q - P - 1);
    Cruda := AValor;
    P := Q + 1;
    Result := ExpandeMacrosDelBuild(AValor, APlatform, AConfig, ABusca, Duda);
    if Result then
      AValor := DesescapaDeMsbuild(AValor);
  end;

  function Expresion: TVeredicto; forward;

  // '(' expresion ')' o una comparacion 'a' == 'b' / 'a' != 'b'; msbuild
  // compara sin distinguir mayusculas
  function Comparacion: TVeredicto;

    // el nombre X si ACruda es exactamente $(X) ('' si no)
    function MacroSola(const ACruda: string): string;
    begin
      Result := '';
      if StartsStr('$(', ACruda) and EndsStr(')', ACruda) and
         EsNombreDeMacro(Copy(ACruda, 3, Length(ACruda) - 3)) then
        Result := Copy(ACruda, 3, Length(ACruda) - 3);
    end;

  var
    Izq, Der, Op, CrudaIzq: string;
  begin
    Result := vNoSeSabe;
    SaltaBlancos;
    if (P <= Length(S)) and (S[P] = '(') then
    begin
      Inc(P);
      Result := Expresion;
      SaltaBlancos;
      if (P <= Length(S)) and (S[P] = ')') then
        Inc(P)
      else
        Result := vNoSeSabe;
      Exit;
    end;
    Duda := '';
    if not Cadena(Izq) then
    begin
      SaltaDesconocido;
      Exit;
    end;
    CrudaIzq := Cruda;
    SaltaBlancos;
    Op := Copy(S, P, 2);
    if (Op <> '==') and (Op <> '!=') then
    begin
      SaltaDesconocido;
      Exit;
    end;
    Inc(P, 2);
    if not Cadena(Der) then
    begin
      SaltaDesconocido;
      Exit;
    end;
    if Duda <> '' then
    begin
      // '$(X)'=='' (o al reves) con una X que nunca esta vacia en este build: se sabe aunque su
      // valor no (eNuncaVacia); lo demas que compara una dudosa o desconocida, no se sabe
      var Sola := '';
      if Cruda = '' then
        Sola := MacroSola(CrudaIzq)
      else if CrudaIzq = '' then
        Sola := MacroSola(Cruda);
      if (Sola <> '') and (ABusca(Sola).Estado = eNuncaVacia) then
        if Op = '==' then
          Result := vNo
        else
          Result := vSi;
      Exit;
    end;
    if IgualesComoMsbuild(Izq, Der) = (Op = '==') then
      Result := vSi
    else
      Result := vNo;
  end;

  // comparaciones unidas por and: falso con cualquier cosa es falso, y lo que
  // no se sabe mancha lo demas
  function Termino: TVeredicto;
  var
    Sig: TVeredicto;
  begin
    Result := Comparacion;
    SaltaBlancos;
    while Palabra('and') do
    begin
      Sig := Comparacion;
      if (Result = vNo) or (Sig = vNo) then
        Result := vNo
      else if (Result = vNoSeSabe) or (Sig = vNoSeSabe) then
        Result := vNoSeSabe;
      SaltaBlancos;
    end;
  end;

  // terminos unidos por or: cierto con cualquier cosa es cierto
  function Expresion: TVeredicto;
  var
    Sig: TVeredicto;
  begin
    Result := Termino;
    SaltaBlancos;
    while Palabra('or') do
    begin
      Sig := Termino;
      if (Result = vSi) or (Sig = vSi) then
        Result := vSi
      else if (Result = vNoSeSabe) or (Sig = vNoSeSabe) then
        Result := vNoSeSabe;
      SaltaBlancos;
    end;
  end;

begin
  S := ACondicion;
  P := 1;
  Duda := '';
  if S.Trim = '' then
    Exit(vSi);
  Result := Expresion;
  SaltaBlancos;
  if P <= Length(S) then
    Result := vNoSeSabe; // algo que no se ha entendido
end;

function VeredictosDeElementos(const AXml, APlatform, AConfig: string;
  const AElementos: TArray<TElementoXml>; const AExternas, AGlobales: TArray<string>): TArray<TVeredicto>;
var
  Expandidos, Dudosos: TArray<string>;
begin
  Result := VeredictosDeElementos(AXml, APlatform, AConfig, AElementos, AExternas, AGlobales,
    Expandidos, Dudosos);
end;

function VeredictosDeElementos(const AXml, APlatform, AConfig: string;
  const AElementos: TArray<TElementoXml>; const AExternas, AGlobales: TArray<string>;
  out AExpandidos, ADudosos: TArray<string>): TArray<TVeredicto>;
var
  Banderas: TDictionary<string, string>;
  Dudosas, Definidas: TStringList;
  Hecho: TArray<Boolean>; // ya expandido en su punto
  Grupo, Elemento: TVeredicto;
  V, Dudoso: string;
  Resuelto: Boolean;
  D: Integer;
  Busca: TBuscaBandera;

  // el valor de AElementos[I] (el texto de una propiedad, el Include de un
  // item) expandido con lo puesto hasta ahora, para quien lo lee
  procedure Expande(I: Integer; const AValor: string);
  begin
    V := AValor;
    Dudoso := '';
    Resuelto := ExpandeMacrosDelBuild(V, APlatform, AConfig, Busca, Dudoso, True);
    AExpandidos[I] := V;
    ADudosos[I] := Dudoso;
    Hecho[I] := True;
  end;

begin
  SetLength(Result, Length(AElementos));
  SetLength(AExpandidos, Length(AElementos));
  SetLength(ADudosos, Length(AElementos));
  SetLength(Hecho, Length(AElementos));
  // lo que no esta en un PropertyGroup no es de otro build
  for var I := 0 to High(Result) do
    Result[I] := vSi;
  // las puestas, por nombre sin distinguir mayusculas y con su valor aunque
  // sea vacio (un TStringList borra la pareja al poner '', y una <X></X>
  // no dejaba a X vacia sino con lo del entorno)
  Banderas := TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  Dudosas := TStringList.Create;
  Definidas := TStringList.Create;
  try
    Dudosas.CaseSensitive := False;
    Definidas.CaseSensitive := False;
    // lo que el documento define en algun PropertyGroup de la raiz: una de
    // esas, aun no puesta, vale '' (como en msbuild); un nombre que no define
    // nadie puede venir de fuera (el entorno, rsvars, el IDE) y no se da por
    // vacio
    Definidas.AddStrings(PropiedadesDefinidas(AElementos));
    Busca := function(const ANombre: string): TBanderaDelBuild
      begin
        Result.Valor := '';
        // una GLOBAL del build (/p:) gana a lo que el documento ponga, aun
        // definida despues (medido el 21-oct-2026), y su valor no se sabe aqui
        if MatchText(ANombre, AGlobales) or (Dudosas.IndexOf(ANombre) >= 0) then
          Result.Estado := eDudosa
        else if Banderas.TryGetValue(ANombre, Result.Valor) then
          Result.Estado := eSabida
        else if MatchText(ANombre, AExternas) or (VariableQueVeElBuild(ANombre) <> '') then
          Result.Estado := eDesconocida
        else if Definidas.IndexOf(ANombre) >= 0 then
          Result.Estado := eSabida
        else
          Result.Estado := eDesconocida;
      end;
    for var G in GruposDePropiedades(AXml) do
    begin
      Grupo := EvaluaCondicion(G.Condicion, APlatform, AConfig, Busca);
      for var I := 0 to High(AElementos) do
      begin
        var E := AElementos[I];
        // solo lo de un PropertyGroup de la raiz: uno dentro de un Target o
        // de ProjectExtensions no entra en la pasada de msbuild (revisor E)
        if (E.Tramo.Abre < G.Ini) or (E.Tramo.Cierra > G.Fin) or not EsDeGrupoDeLaRaiz(E) then
          Continue;
        if Grupo = vNo then
        begin
          Result[I] := vNo;
          Hecho[I] := True; // de otro build: no se lee
          Continue;
        end;
        Elemento := EvaluaCondicion(AtributoDeTramo(AXml, E.Tramo, E.Escrito, 'Condition'),
          APlatform, AConfig, Busca);
        if Elemento = vNo then
        begin
          Result[I] := vNo;
          Hecho[I] := True;
          Continue;
        end;
        // EXPANDIDO en su punto, como msbuild fija un valor al definirlo: un
        // <Tarde>$(Antes)</Tarde> vale lo que Antes valia entonces, no lo
        // que valga despues (medido el 21-oct-2026); y asi lo lee la puerta
        // del build (22-oct-2026: expandia con otro valor)
        Expande(I, ValorDeTramo(AXml, E.Tramo).Trim);
        // lo que deja puesto para los siguientes: seguro si el grupo y el
        // elemento son ciertos (el ultimo gana, como en msbuild) y el valor
        // se resolvio sin dudas; dudoso si alguno no se sabe
        D := Dudosas.IndexOf(E.Escrito);
        if (Grupo = vSi) and (Elemento = vSi) then
        begin
          Result[I] := vSi;
          if Resuelto and (Dudoso = '') then
          begin
            Banderas.AddOrSetValue(E.Escrito, V);
            if D >= 0 then
              Dudosas.Delete(D);
          end
          else if D < 0 then
            Dudosas.Add(E.Escrito);
        end
        else
        begin
          Result[I] := vNoSeSabe;
          if D < 0 then
            Dudosas.Add(E.Escrito);
        end;
      end;
    end;
    // lo demas que el build lee, con lo que las propiedades valen AL FINAL:
    // el Include de un item (msbuild evalua los items despues de todas las
    // propiedades) y una propiedad fuera de la pasada (la de un Target, que
    // se juzga por prudencia)
    for var I := 0 to High(AElementos) do
      if not Hecho[I] and (Length(AElementos[I].Ruta) > 0) then
      begin
        var Padre := AElementos[I].Ruta[High(AElementos[I].Ruta)];
        if Padre = 'propertygroup' then
          Expande(I, ValorDeTramo(AXml, AElementos[I].Tramo).Trim)
        else if Padre = 'itemgroup' then
          for var At in AtributosDeTramo(AXml, AElementos[I].Tramo) do
            if SameText(At.Nombre, 'Include') then
              Expande(I, ValorDeAtributo(AXml, At).Trim);
      end;
  finally
    Definidas.Free;
    Dudosas.Free;
    Banderas.Free;
  end;
end;


function TrozosDeLista(const AValor: string): TArray<string>;
begin
  Result := Recortados(AValor.Split([';']));
end;
function DeployGroupCondition(const APlatform: string; const AConfig: string): string;
begin
  Result := '''$(Platform)''==''' + APlatform + '''';
  if AConfig <> '' then
    Result := Result + ' And ' + ConfigCondition(AConfig);
end;

function ConfigCondition(const AConfig: string): string;
begin
  Result := '''$(Config)''==''' + AConfig + '''';
end;

function XmlDeployFile(const AInclude, AConfig, ARemoteDir, ARemoteName, AClase: string;
  AOperacion: Integer; ARequerido: Boolean): string;
begin
  Result := '        <DeployFile ' + XmlAtributo('Include', AInclude);
  if AConfig <> '' then
    Result := Result + ' ' + XmlAtributo('Condition', ConfigCondition(AConfig));
  Result := Result + '>' + sLineBreak +
    LineaXml('            ', 'RemoteDir', ARemoteDir) +
    LineaXml('            ', 'RemoteName', ARemoteName) +
    LineaXml('            ', 'DeployClass', AClase) +
    LineaXml('            ', 'Operation', AOperacion.ToString) +
    '            <LocalCommand/>' + sLineBreak +
    '            <RemoteCommand/>' + sLineBreak +
    LineaXml('            ', 'Overwrite', 'True');
  if ARequerido then
    Result := Result + LineaXml('            ', 'Required', 'True');
  Result := Result + '        </DeployFile>' + sLineBreak;
end;

function XmlGrupoDeDespliegue(const ACondicion, AEntradas: string): string;
begin
  // sin entradas, el que el IDE escribe para cada plataforma: auto-cerrado
  // (lo que deja remove-deployfile al vaciarlo; Fable, revision de la 1.22.2)
  if AEntradas = '' then
    Exit('<ItemGroup ' + XmlAtributo('Condition', ACondicion) + '/>');
  Result := '<ItemGroup ' + XmlAtributo('Condition', ACondicion) + '>' + sLineBreak +
    AEntradas + '    </ItemGroup>';
end;

function ConEntradasEnSuGrupo(const AXml, APlataforma, AEntradas: string): string;
var
  Hueco, Suyo: TGrupoXml;
  HayHueco, HaySuyo: Boolean;
begin
  var Cond := DeployGroupCondition(APlataforma);
  // el grupo de la plataforma: el vacio que el IDE deja escrito, o el que
  // tiene otros ficheros
  HayHueco := False;
  HaySuyo := False;
  for var G in GruposDe(AXml, 'ItemGroup', True) do
    if CondicionNormalizada(G.Condicion) = CondicionNormalizada(Cond) then
      if G.Vacio and not HayHueco then
      begin
        Hueco := G;
        HayHueco := True;
      end
      else if not G.Vacio and not HaySuyo then
      begin
        Suyo := G;
        HaySuyo := True;
      end;
  // el vacio se llena (la sangria ya esta delante del hueco)
  if HayHueco then
    Exit(Copy(AXml, 1, Hueco.Abre - 1) + XmlGrupoDeDespliegue(Cond, AEntradas) +
      Copy(AXml, Hueco.Cierra, MaxInt));
  // en uno con otros ficheros, al principio
  if HaySuyo then
    Exit(Copy(AXml, 1, Suyo.Ini - 1) + #13#10 + AEntradas +
      Copy(AXml, Suyo.Ini, MaxInt).TrimLeft([#13, #10]));
  // sin grupo, uno nuevo al final
  var P := CierreDelProyecto(AXml);
  if P = 0 then
    Exit('');
  Result := Copy(AXml, 1, P - 1) + '    ' + XmlGrupoDeDespliegue(Cond, AEntradas) + #13#10 +
    Copy(AXml, P, MaxInt);
end;

const
  // la pseudo plataforma del Deployment Manager (los valores de todas): en
  // ella no se despliega
  TODAS_LAS_PLATAFORMAS = 'All Platforms';

function DesplieguesDelProyecto(const AXml: string): TArray<TDespliegueDelProyecto>;
begin
  Result := [];
  // las <Platform> del documento una vez (las de <Platforms> no estan dentro
  // de ninguna <DeployFile>)
  var Todas := TramosDeEtiqueta(AXml, 'Platform');
  for var Dep in TramosDeEtiqueta(AXml, 'Deployment') do
    for var E in TramosDentro(AXml, 'DeployFile', Dep) do
    begin
      var Suyas: TArray<TTramoXml> := [];
      for var P in Todas do
        if (P.Abre >= E.Ini) and (P.Cierra <= E.Fin) and
           not SameText(AtributoDeTramo(AXml, P, 'Platform', 'Name').Trim, TODAS_LAS_PLATAFORMAS) and
           (AtributoDeTramo(AXml, P, 'Platform', 'Name').Trim <> '') then
          Suyas := Suyas + [P];
      for var P in Suyas do
      begin
        var D := Default(TDespliegueDelProyecto);
        D.LocalName := AtributoDeTramo(AXml, E, 'DeployFile', 'LocalName');
        D.Config := AtributoDeTramo(AXml, E, 'DeployFile', 'Configuration');
        D.Clase := AtributoDeTramo(AXml, E, 'DeployFile', 'Class');
        D.Plataforma := AtributoDeTramo(AXml, P, 'Platform', 'Name').Trim;
        D.RemoteDir := ValorDentro(AXml, 'RemoteDir', P);
        D.RemoteName := ValorDentro(AXml, 'RemoteName', P);
        D.Entrada := E;
        D.Plat := P;
        D.Plataformas := Length(Suyas);
        Result := Result + [D];
      end;
    end;
end;

function XmlDeployFileDelProyecto(const ALocalName, AConfig, AClase, APlataforma,
  ARemoteDir, ARemoteName, ASangria: string): string;
begin
  Result := ASangria + '<DeployFile ' + XmlAtributo('LocalName', ALocalName) + ' ' +
    XmlAtributo('Configuration', AConfig) + ' ' + XmlAtributo('Class', AClase) + '>' + sLineBreak +
    ASangria + '    <Platform ' + XmlAtributo('Name', APlataforma) + '>' + sLineBreak;
  if ARemoteDir <> '' then
    Result := Result + LineaXml(ASangria + '        ', 'RemoteDir', ARemoteDir);
  // ...y sin RemoteName, el del fichero: el IDE no lo escribe para un recurso (ProjectFile, W24)
  if ARemoteName <> '' then
    Result := Result + LineaXml(ASangria + '        ', 'RemoteName', ARemoteName);
  Result := Result + LineaXml(ASangria + '        ', 'Overwrite', 'true') +
    ASangria + '    </Platform>' + sLineBreak +
    ASangria + '</DeployFile>';
end;

function ConDespliegueDelProyecto(const AXml, ALocalName, AConfig, AClase, APlataforma,
  ARemoteDir, ARemoteName: string; out AXmlNuevo: string): Boolean;
var
  Desde, Hasta: Integer;
begin
  AXmlNuevo := AXml;
  var Borland := TramosDeEtiqueta(AXml, 'BorlandProject');
  if Length(Borland) = 0 then
    Exit(False);
  var Deps := TramosDentro(AXml, 'Deployment', Borland[0], True);
  // sin seccion (un .dproj de delphi_create): al final de <BorlandProject>,
  // con la sangria de sus hijos
  if Length(Deps) = 0 then
  begin
    ConSuLinea(AXml, Borland[0].Fin, Borland[0].Cierra, Desde, Hasta);
    var S := SangriaDeLaLineaEn(AXml, Borland[0].Fin) + '    ';
    AXmlNuevo := Copy(AXml, 1, Desde - 1) + S + '<Deployment Version="5">' + sLineBreak +
      XmlDeployFileDelProyecto(ALocalName, AConfig, AClase, APlataforma, ARemoteDir, ARemoteName,
        S + '    ') + sLineBreak + S + '</Deployment>' + sLineBreak + Copy(AXml, Desde, MaxInt);
    Exit(True);
  end;
  var Dep := Deps[0];
  if Dep.Vacio then
  begin
    var S := SangriaDeLaLineaEn(AXml, Dep.Abre);
    AXmlNuevo := Copy(AXml, 1, Dep.Abre - 1) + '<Deployment Version="5">' + sLineBreak +
      XmlDeployFileDelProyecto(ALocalName, AConfig, AClase, APlataforma, ARemoteDir, ARemoteName,
        S + '    ') + sLineBreak + S + '</Deployment>' + Copy(AXml, Dep.Cierra, MaxInt);
    Exit(True);
  end;
  var Entradas := TramosDentro(AXml, 'DeployFile', Dep, True);
  var Sangria := SangriaDeLaLineaEn(AXml, Dep.Abre) + '    ';
  if Length(Entradas) > 0 then
    Sangria := SangriaDeLaLineaEn(AXml, Entradas[0].Abre);
  var Bloque := XmlDeployFileDelProyecto(ALocalName, AConfig, AClase, APlataforma, ARemoteDir,
    ARemoteName, Sangria);
  // delante de la primera que va detras por su LocalName: el IDE las ordena
  // por el, ordinal ('..\fuera' 'Linux64\..' 'N:\..' 'datos\..', medido)
  for var E in Entradas do
    if CompareStr(AtributoDeTramo(AXml, E, 'DeployFile', 'LocalName'), ALocalName) > 0 then
    begin
      ConSuLinea(AXml, E.Abre, E.Cierra, Desde, Hasta);
      AXmlNuevo := Copy(AXml, 1, Desde - 1) + Bloque + sLineBreak + Copy(AXml, Desde, MaxInt);
      Exit(True);
    end;
  // ...o detras de la ultima; o, la primera, tras la apertura de la seccion
  var Tras := Dep.Ini;
  if Length(Entradas) > 0 then
    Tras := Entradas[High(Entradas)].Cierra;
  AXmlNuevo := Copy(AXml, 1, Tras - 1) + sLineBreak + Bloque + Copy(AXml, Tras, MaxInt);
  Result := True;
end;

function DestinoDeDespliegue(const AXml, AProyecto, APlataforma, AClase, ARemoteDir: string): string;
var
  Sub: string;
begin
  // la raiz del proyecto en la plataforma
  Result := AProyecto;
  for var T in TramosDeEtiqueta(AXml, 'ProjectRoot', True) do
    if SameText(AtributoDeTramo(AXml, T, 'ProjectRoot', 'Platform').Trim, APlataforma) then
    begin
      // por EL expansor (una pasada, todas las veces que salga): era un
      // StringReplace de la primera sola, que la regla no veia (D8 de la 1.28)
      Result := ExpandeMacros(AtributoDeTramo(AXml, T, 'ProjectRoot', 'Name').Trim,
        ['PROJECTNAME=' + AProyecto]);
      Break;
    end;
  // la carpeta de la entrada o, sin ella, la de su clase en esa plataforma
  Sub := ARemoteDir.Trim;
  if Sub = '' then
    for var C in TramosDeEtiqueta(AXml, 'DeployClass') do
      if SameText(AtributoDeTramo(AXml, C, 'DeployClass', 'Name').Trim, AClase) then
        for var P in TramosDentro(AXml, 'Platform', C) do
          if SameText(AtributoDeTramo(AXml, P, 'Platform', 'Name').Trim, APlataforma) then
            Sub := ValorDentro(AXml, 'RemoteDir', P);
  if Sub.StartsWith('.\') then
    Sub := Sub.Substring(2)
  else if Sub = '.' then
    Sub := '';
  Result := IncludeTrailingPathDelimiter(Result);
  if Sub <> '' then
    Result := IncludeTrailingPathDelimiter(Result + Sub);
end;

function RutasDeExists(const AEscrita: string): TArray<TTrozoEscrito>;
var
  Low: string;
  P, Q, R: Integer;
  T: TTrozoEscrito;
begin
  Result := [];
  Low := LowerCase(AEscrita);
  P := 1;
  while True do
  begin
    P := Pos('exists(', Low, P);
    if P = 0 then
      Break;
    Q := P + Length('exists(');
    while (Q <= Length(Low)) and CharInSet(Low[Q], [' ', #9]) do
      Inc(Q);
    if (Q <= Length(Low)) and (Low[Q] = '''') then
    begin
      R := Pos('''', Low, Q + 1);
      if R > 0 then
      begin
        T.Ini := Q + 1;
        T.Fin := R;
        Result := Result + [T];
        P := R + 1;
        Continue;
      end;
    end;
    P := Q;
  end;
end;

function CondicionDePlataformaYConfig(const ACondicion: string; out APlataforma, AConfig: string): Boolean;
var
  N: string;
begin
  // la inversa del nombrador, como PlataformaDeGrupo: los valores que la
  // Condition da a '$(Platform)' y a '$(Config)', y que con ellos se vuelva a
  // escribir ESA Condition en una de sus formas. Era un ContainsText del texto
  // de la etiqueta en tres sitios, y una regex en la vista
  APlataforma := ValorDeCondicion(ACondicion, '''$(Platform)''').Trim;
  AConfig := ValorDeCondicion(ACondicion, '''$(Config)''').Trim;
  N := CondicionNormalizada(ACondicion);
  if (APlataforma <> '') and (AConfig <> '') then
    Result := (N = CondicionNormalizada(DeployGroupCondition(APlataforma, AConfig))) or
      (N = CondicionNormalizada(ConfigCondition(AConfig) + ' And ' + DeployGroupCondition(APlataforma)))
  else if APlataforma <> '' then
    Result := N = CondicionNormalizada(DeployGroupCondition(APlataforma))
  else if AConfig <> '' then
    Result := N = CondicionNormalizada(ConfigCondition(AConfig))
  else
    Result := False;
  if not Result then
  begin
    APlataforma := '';
    AConfig := '';
  end;
end;

function PlataformaDeGrupoDeDespliegue(const ACondicion: string): string;
var
  X, C: string;
begin
  Result := '';
  if CondicionDePlataformaYConfig(ACondicion, X, C) and (X <> '') then
    Result := ConSuGrafia(X);
end;

function EntradasDelManifiesto(const AXml: string): TArray<TEntradaDelManifiesto>;
var
  E: TEntradaDelManifiesto;
  Plat, Cfg: string;
begin
  Result := [];
  for var G in GruposDe(AXml, 'ItemGroup') do
  begin
    E.Grupo := G;
    E.Plataforma := PlataformaDeGrupoDeDespliegue(G.Condicion);
    for var T in TramosEnGrupo(AXml, 'DeployFile', G, True) do
    begin
      E.Tramo := T;
      // la de su Condition, si no la de su grupo (estaba a mano en
      // FindDeployEntries, y el aviso del Deploy la pedia otra vez). Una
      // Condition propia que no se sabe leer contaba como "todas" (revisor del
      // paisaje de la 1.27): ahora no es de ninguna
      var Propia := AtributoDeTramo(AXml, T, 'DeployFile', 'Condition');
      E.ConfigIlegible := (Propia.Trim <> '') and not CondicionDePlataformaYConfig(Propia, Plat, Cfg);
      if E.ConfigIlegible or (Propia.Trim = '') then
        Cfg := '';
      if (Cfg = '') and not E.ConfigIlegible then
        if not CondicionDePlataformaYConfig(G.Condicion, Plat, Cfg) then
          Cfg := '';
      E.Config := Cfg;
      Result := Result + [E];
    end;
  end;
end;

function NombreEnElDestino(const AXml: string; const AEntrada: TEntradaDelManifiesto): string;
begin
  // estaba a mano en el exe= de remote-run
  Result := ValorDentro(AXml, 'RemoteName', AEntrada.Tramo);
  if Result = '' then
    Result := TPath.GetFileName(AtributoDeTramo(AXml, AEntrada.Tramo, 'DeployFile', 'Include').Trim);
end;

function MismoNombreEnElDestino(const APlataforma, A, B: string): Boolean;
begin
  if SistemaDePlataforma(APlataforma) = spWindows then
    Result := SameFileName(A, B)
  else
    Result := A = B;
end;

function PosicionEnElDestino(const APlataforma, ANombre: string; const ALista: TArray<string>): Integer;
begin
  for var I := 0 to High(ALista) do
    if MismoNombreEnElDestino(APlataforma, ANombre, ALista[I]) then
      Exit(I);
  Result := -1;
end;

function SoloEnOtrasConfigs(const AXml, APlataforma, AConfig: string): TArray<string>;

  // su sitio en el destino: la carpeta con su barra y el nombre; el binario de
  // Debug y el de Release son dos Include y un mismo sitio. Se comparan por EL
  // juez del destino (MismoNombreEnElDestino): fuera de Windows, Data/x y
  // data/x son dos (revisor del paisaje de la 1.27)
  function Sitio(const AEntrada: TEntradaDelManifiesto): string;
  begin
    Result := ConBarrasDeWindows(ValorDentro(AXml, 'RemoteDir', AEntrada.Tramo));
    if (Result <> '') and not Result.EndsWith('\') then
      Result := Result + '\';
    Result := Result + NombreEnElDestino(AXml, AEntrada);
  end;

var
  Aqui, Sitios, Nombres, Configs: TArray<string>;
begin
  Result := [];
  var Entradas := EntradasDelManifiesto(AXml);
  // lo que despliega ESTA configuracion (una entrada sin la suya, todas)...
  Aqui := [];
  for var E in Entradas do
    if SameText(E.Plataforma, APlataforma) and not E.ConfigIlegible and
       ((E.Config = '') or SameText(E.Config, AConfig)) then
      Aqui := Aqui + [Sitio(E)];
  // ...y lo de las otras que no esta, con las configuraciones que lo llevan
  Sitios := [];
  Nombres := [];
  Configs := [];
  for var E in Entradas do
    if SameText(E.Plataforma, APlataforma) and not E.ConfigIlegible and (E.Config <> '') and
       not SameText(E.Config, AConfig) then
    begin
      var S := Sitio(E);
      if PosicionEnElDestino(APlataforma, S, Aqui) >= 0 then
        Continue;
      var I := PosicionEnElDestino(APlataforma, S, Sitios);
      if I < 0 then
      begin
        Sitios := Sitios + [S];
        Nombres := Nombres + [NombreEnElDestino(AXml, E)];
        Configs := Configs + [E.Config];
      end
      else if not MatchText(E.Config, Configs[I].Split([', '])) then
        Configs[I] := Configs[I] + ', ' + E.Config;
    end;
  for var I := 0 to High(Sitios) do
    Result := Result + [Nombres[I] + ' (' + Configs[I] + ')'];
end;

function TagValue(const AXml, ATag: string): string;
var
  V: TArray<string>;
begin
  // el primero, por el lector de la casa: sin distinguir mayusculas y con
  // atributos, como todos (distinguia, y un lector de regex con (?i) que
  // paso a llamarlo dejo de leer lo que leia)
  V := AllTagValues(AXml, ATag);
  if Length(V) > 0 then
    Result := V[0].Trim
  else
    Result := '';
end;

function RutasDeBusqueda(const ADprojPath, AXml: string): TArray<TRutaDeBusqueda>;
var
  Carpeta: string;

  { ARuta con las propiedades del propio proyecto que use, por cada valor que el .dproj les da (aqui se
    pregunta quien PODRIA compilar contra una carpeta, no que build), desescapada como msbuild. AProf corta
    una que se nombra a si misma. Un hermano con <SharedLib> y $(SharedLib) de ruta compilaba contra la
    carpeta y aqui no se le veia: un rename en ella lo rompia (C2 de cierre-1-37-0, medido). }
  procedure Apunta(const AEscrita, ARuta: string; AProf: Integer);
  var
    R: TRutaDeBusqueda;
  begin
    // el primer $(Nombre), por EL recorrido de los macros
    var Nombre := '';
    var Parado: Boolean;
    RecorreMacros(ARuta,
      function(const ANombre: string; out AValor: string): TAccionDeMacro
      begin
        Nombre := ANombre;
        Result := amPara;
      end, Parado);
    if not Parado then
    begin
      R.Escrita := AEscrita;
      R.Carpeta := RutaDesde(Carpeta, DesescapaDeMsbuild(ARuta)); // '' si no se resuelve
      for var Ya in Result do
        if (Ya.Escrita = R.Escrita) and SameFileName(Ya.Carpeta, R.Carpeta) then
          Exit;
      Result := Result + [R];
      Exit;
    end;
    // Platform y Config las pone el build, no el proyecto: <Platform value="Win32">True</Platform> es la
    // casilla del IDE, y salia ..\lib\True (revisor del 22-dic-2026)
    if (AProf < 4) and EsNombreDeMacro(Nombre) and not MatchText(Nombre, ['DCC_UnitSearchPath', 'Platform', 'Config']) then
      for var V in AllTagValues(AXml, Nombre) do
        for var Trozo in TrozosDeLista(V) do
          Apunta(AEscrita, ExpandeMacros(ARuta, [Nombre + '=' + Trozo]), AProf + 1);
  end;

begin
  Result := [];
  // la carpeta en la que corre msbuild: desde ella se lee cada trozo
  Carpeta := '';
  try
    Carpeta := CarpetaDelDproj(ADprojPath);
  except
    // una ruta de .dproj que no parsea: sin carpeta, EL resolutor solo
    // resuelve lo completo
  end;
  // por EL troceador de las listas del proyecto (TrozosDeLista): era un
  // Split a pelo, gemelo suyo (revisor del 21-oct-2026)
  var Tabla: TArray<string> := nil;
  var TablaPedida := False;
  for var V in AllTagValues(AXml, 'DCC_UnitSearchPath') do
    for var Seg in TrozosDeLista(V) do
    begin
      var Ruta := Seg;
      if Ruta.Contains('$(') then
      begin
        // lo que ya tenia la lista ($(DCC_UnitSearchPath), la que el IDE pone en casi
        // todos) no nombra una carpeta: sin pedir la tabla, que lee rsvars.bat y el
        // registro (delphi_projects pregunta por cada proyecto)
        if SameText(Ruta.Trim, '$(DCC_UnitSearchPath)') then
          Continue;
        if not TablaPedida then
        begin
          TablaPedida := True;
          var Vars := TStringList.Create;
          try
            try
              MacrosDelProyecto(DiscoverRadStudio, ADprojPath, '', '', Vars);
            except
              // una tabla que no se lee: lo que lleve una macro se salta, como antes
              on E: Exception do
                Vars.Clear;
            end;
            Tabla := Vars.ToStringArray;
          finally
            Vars.Free;
          end;
        end;
        Ruta := ExpandeMacros(Ruta, Tabla);
      end;
      Apunta(Seg, Ruta, 0);
    end;
end;

function BuscaEnCarpeta(const ADprojPath, AXml, ADir: string): Boolean;
var
  Target: string;
begin
  // la comparacion de ProjectsSearching (Lsp.References), sacada aqui para
  // que la haga tambien quien busca el proyecto de una unidad
  Result := False;
  if ADir = '' then
    Exit;
  // la misma carpeta, como la da el disco (SameFileName; .ToLower junta lo
  // que NTFS separa: V105 de la 1.23.1)
  Target := IncludeTrailingPathDelimiter(TPath.GetFullPath(ADir));
  for var R in RutasDeBusqueda(ADprojPath, AXml) do
    if (R.Carpeta <> '') and SameFileName(IncludeTrailingPathDelimiter(R.Carpeta), Target) then
      Exit(True);
end;

{ True when the XML contains an element whose LOCAL name is AName, with or
  without a namespace prefix (<Target>, <msb:Target>, <Target ...>). ALow must
  already be lowercase. A prefix is [A-Za-z0-9_.-]* before a ':'. }
function HasElement(const ALow, AName: string): Boolean;
var
  P, After: Integer;
begin
  Result := False;
  P := 1;
  while True do
  begin
    P := Pos(AName, ALow, P);
    if P = 0 then
      Exit;
    After := P + Length(AName);
    // Opened by '<' directly, or by a namespace prefix ("<msb:target"), and
    // closed by whitespace, '>' or '/' - so "targets" or "myTarget" do not match.
    if (P > 1) and CharInSet(ALow[P - 1], ['<', ':']) and
       ((After > Length(ALow)) or
        CharInSet(ALow[After], [' ', '>', #9, #13, #10, '/'])) then
      Exit(True);
    Inc(P);
  end;
end;

function RecorreMacros(const ATexto: string; const AMacroDe: TMacroDe; out AParado: Boolean): string;
var
  P, Q, Desde: Integer;
  Valor: string;
begin
  Result := '';
  AParado := False;
  Desde := 1;
  P := Pos('$(', ATexto);
  while P > 0 do
  begin
    Q := Pos(')', ATexto, P + 2);
    if Q = 0 then
    begin
      AParado := True;
      Break;
    end;
    case AMacroDe(Copy(ATexto, P + 2, Q - P - 2), Valor) of
      amPon:
        begin
          Result := Result + Copy(ATexto, Desde, P - Desde) + Valor;
          Desde := Q + 1;
        end;
      amPara:
        begin
          AParado := True;
          Break;
        end;
    end;
    P := Pos('$(', ATexto, Q + 1);
  end;
  Result := Result + Copy(ATexto, Desde, MaxInt);
end;

function ExpandeMacros(const ATexto: string; const APares: TArray<string>;
  const ASalvo: string): string;
var
  Parado: Boolean;
begin
  // por EL recorrido: el primer par que da el nombre, salvo ASalvo, sin mirar
  // mayusculas (las ASCII, como msbuild); lo que ninguno da se queda escrito
  Result := RecorreMacros(ATexto,
    function(const ANombre: string; out AValor: string): TAccionDeMacro
    begin
      Result := amDeja;
      if SameText(ANombre, ASalvo) then
        Exit;
      for var Par in APares do
      begin
        var Igual := Pos('=', Par);
        if (Igual > 1) and SameText(Copy(Par, 1, Igual - 1), ANombre) then
        begin
          AValor := Copy(Par, Igual + 1, MaxInt);
          Exit(amPon);
        end;
      end;
    end, Parado);
end;

function MacrosReservadasDeMsbuild(const ACarpetaProyecto, ANombreProyecto, ACarpetaDelFichero: string): TArray<string>;
begin
  Result := [
    'MSBuildProjectDirectory=' + ACarpetaProyecto,
    'MSBuildProjectName=' + ANombreProyecto,
    'SanitizedProjectName=' + ANombreProyecto];
  // $(MSBuildThisFileDirectory) sigue al fichero; quien no conoce su carpeta
  // ('' - ExpandOutputMacros recorre la cadena sin saber de que documento sale
  // cada salida) no la da, y la macro queda sin expandir -> no verificable (V118b)
  if ACarpetaDelFichero <> '' then
    Result := Result + ['MSBuildThisFileDirectory=' +
      IncludeTrailingPathDelimiter(ACarpetaDelFichero)];
end;

function MacrosDelFicheroDelProyecto(const ADprojPath: string): TArray<string>;
begin
  Result := ['MSBuildProjectFile=' + TPath.GetFileName(ADprojPath),
    'MSBuildProjectFullPath=' + TPath.GetFullPath(ADprojPath)];
end;

{ La ruta de un <Import> con sus macros expandidas por EL lector
  (MacrosReservadasDeMsbuild) y resuelta como la lee msbuild (EL resolutor,
  que corre en ACarpetaDelBuild: un "\x" o un "X:y" se leen desde ella aunque
  lo escriba un Import de otra carpeta; lo relativo, desde la del fichero que lo
  escribe). Lo que queda con una macro que el lector no da -$(ProjectDir) entre
  ellas (V118): no reservada, depende de la posicion y de quien la defina-
  devuelve '' y quien llama lo niega como no verificable. }
function ResolveImportPath(const APath, AProjectFile, ACarpetaDelBuild, ANombreRaiz: string): string;
var
  Dir: string;
begin
  Dir := ExtractFileDir(AProjectFile);
  Result := ExpandeMacros(APath,
    MacrosReservadasDeMsbuild(ACarpetaDelBuild, ANombreRaiz, Dir));
  if Result.Contains('$(') then
    Exit(''); // still macro-based (e.g. $(ProjectDir)): not verifiable here
  // msbuild DESESCAPA la ruta de un Import tras expandirla, como un valor que
  // el build lee (H3): %2E%2E es .. (medido el 3-nov-2026: sub\%2E%2E\x.targets
  // importa x.targets, tambien bajo su Exists). Se resolvia lo escrito, el
  // fichero "no estaba" y un Exists de si mismo se saltaba sin leerlo (E1 de
  // test_build_imports; revisor de la jaula del cierre de la 1.26)
  Result := RutaDesde(Dir, DesescapaDeMsbuild(Result), ACarpetaDelBuild);
end;

{ The IDE's OWN imports, trusted without reading them: they live in the RAD
  Studio installation or the user's IDE profile, not in the project. }
{ Si ARuta es la de un fichero de la instalacion del IDE escrita como la escriben
  sus targets: $(BDS)\..., sin otra macro, sin subir (..) y sin escapes (% , que
  msbuild desescapa: %2E%2E es ..). LA forma de "un import de la instalacion":
  la de los imports de un proyecto en los que se confia sin leerlos
  (IsStockImport) y la del recorrido de los targets del IDE
  (RecorreTargetsDelIde) eran dos, y la segunda no sabia de escapes (revisores
  de la 1.30.1). Cada una pone despues lo suyo. }
function EsRutaDeLaInstalacion(const ARuta: string): Boolean;
begin
  Result := StartsText('$(BDS)\', ARuta) and (Pos('$(', ARuta, 2) = 0) and
    not ARuta.Contains('..') and not ARuta.Contains('%');
end;

{ ...y donde esta: ARuta ($(BDS)\...) en la instalacion ARaizDelIde; '' si no es una suya. La
  componian a mano el recorrido de los targets (sus Import y las entradas) y el juez de las tareas }
function RutaDeLaInstalacion(const ARaizDelIde, ARuta: string): string;
begin
  Result := '';
  if (ARaizDelIde <> '') and EsRutaDeLaInstalacion(ARuta.Trim) then
    Result := TPath.Combine(ARaizDelIde, Copy(ARuta.Trim, Length('$(BDS)\') + 1, MaxInt));
end;

function IsStockImport(const APathLow: string): Boolean;
begin
  // A traversal disqualifies it outright: "$(BDS)\..\..\evil.targets" is
  // macro-based AND ends in .targets, and a looser rule trusted it (caught by
  // our own evasion test while fixing field round 8).
  if APathLow.Contains('..') then
    Exit(False);
  // ...y un escape: msbuild desescapa la ruta (%2E%2E es ..; medido el
  // 3-nov-2026), y "$(BDS)\Bin\CodeGear.x\%2E%2E\..." se fiaba sin leerlo y
  // llevaba a cualquier fichero de la unidad del IDE (E2 de test_build_imports;
  // revisor de la jaula del cierre de la 1.26). Uno del IDE no lleva ninguno
  if APathLow.Contains('%') then
    Exit(False);
  // Solo rutas del IDE: el nombre de un fichero del proyecto no da confianza.
  Result := (EsRutaDeLaInstalacion(APathLow) and APathLow.StartsWith('$(bds)\bin\codegear.') and
             APathLow.EndsWith('.targets')) or
    (APathLow = '$(appdata)\embarcadero\$(bdsappdatabasedir)\$(productversion)\usertools.proj');
end;

{ Un valor de salida, por EL expansor comun: $(Platform)/$(Config), que elige
  quien compila, y las reservadas por EL lector (MacrosReservadasDeMsbuild). }
function ExpandOutputMacros(const AValue, ADir, ABase, APlatform,
  AConfig: string): string;
begin
  Result := ExpandeMacros(AValue,
    MacrosReservadasDeMsbuild(ADir, ABase, '') +
    ['Platform=' + APlatform, 'Config=' + AConfig]);
end;

{ Un valor de salida YA expandido (ACand, de ExpandOutputMacros), resuelto a
  carpeta real contra la del proyecto; '' si no se puede comprobar: una macro
  sin resolver, un escape de MSBuild (%3A), una entidad numerica que el lector
  no supo leer (AValue llega leido: una &#58; que sigue ahi es una que no
  descodifico; la que si, la lee como msbuild) o un
  CDATA (AEscrito, el tramo tal cual) los leeria msbuild distinto que
  nosotros, y lo que no se puede comprobar no se aprueba (el lector lee ya el
  CDATA como XML, 17-oct-2026, y aqui se sigue sin aprobar lo que no esta
  escrito tal cual: la segunda barrera se queda). UNA copia: BuildOutputDirs
  (lo declarado) y BuildOutputDefault (lo suplido). }
function ResuelveSalida(const ACand, AValue, AEscrito, ADir: string): string;
begin
  Result := '';
  if ACand.Contains('$(') or ACand.Contains('@(') or ACand.Contains('%') or
     AValue.Contains('&#') or ACand.Contains('<') or AEscrito.Contains('<') then
    Exit;
  // donde la deja msbuild, que corre en ADir (EL resolutor): se juzgaba en la
  // unidad del PROCESO del servidor (A9b de la 1.23, medido)
  Result := RutaDesde(ADir, ACand);
end;

{ ProjectXmlChain: EL lector, con los ficheros; la forma sin ellos, debajo. }
function ProjectXmlChain(const ADprojPath: string; out AFicheros: TArray<string>): TArray<string>;
var
  List, Files: TList<string>;
  CarpetaDelBuild, NombreRaiz: string;

  procedure Lee(const AFile: string; ADepth: Integer);
  var
    Xml, V, Resolved: string;
  begin
    try
      // un Import fuera de las raices no se lee: DprojBuildHazard lo rechaza
      Xml := LeeTexto(AFile, [ltJaula]);
    except
      Exit;
    end;
    List.Add(Xml);
    Files.Add(AFile);
    if ADepth >= 4 then
      Exit;
    for V in AllTagAttr(Xml, 'Import', 'Project') do
    begin
      if IsStockImport(LowerCase(V.Trim)) then
        Continue;
      // sin preguntarle antes al disco (V160): lo que no se puede leer lo dice
      // la puerta de arriba, y una ruta de fuera de las raices ni se toca
      Resolved := ResolveImportPath(V.Trim, AFile, CarpetaDelBuild, NombreRaiz);
      if Resolved <> '' then
        Lee(Resolved, ADepth + 1);
    end;
  end;

begin
  Result := nil;
  AFicheros := nil;
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then
    Exit;
  CarpetaDelBuild := CarpetaDelDproj(ADprojPath);
  NombreRaiz := TPath.GetFileNameWithoutExtension(ADprojPath);
  List := TList<string>.Create;
  Files := TList<string>.Create;
  try
    Lee(TPath.GetFullPath(ADprojPath), 0);
    Result := List.ToArray;
    AFicheros := Files.ToArray;
  finally
    Files.Free;
    List.Free;
  end;
end;

function ProjectXmlChain(const ADprojPath: string): TArray<string>;
var
  Ficheros: TArray<string>;
begin
  Result := ProjectXmlChain(ADprojPath, Ficheros);
end;

function BuildOutputDirs(const ADprojPath, APlatform, AConfig: string): TArray<TBuildOutputDir>;
var
  Vacias: TArray<string>;
begin
  Result := BuildOutputDirs(ADprojPath, APlatform, AConfig, Vacias);
end;

function BuildOutputDirs(const ADprojPath, APlatform, AConfig: string;
  out AVacias: TArray<string>): TArray<TBuildOutputDir>;
var
  List: TList<TBuildOutputDir>;
  Dir, Base, Xml, V, Cand: string;
  Item: TBuildOutputDir;
begin
  Result := nil;
  AVacias := nil;
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then
    Exit;
  Dir := CarpetaDelDproj(ADprojPath);
  Base := TPath.GetFileNameWithoutExtension(ADprojPath);
  List := TList<TBuildOutputDir>.Create;
  try
    // Un valor relativo se resuelve contra la carpeta del PROYECTO aunque
    // venga de un .optset: dcc trabaja alli.
    // (con las <Tag/>: dejan la propiedad vacia igual que <Tag></Tag>)
    for Xml in ProjectXmlChain(ADprojPath) do
      for var Tag in BUILD_OUTPUT_TAGS do
        for var T in TramosDeEtiqueta(Xml, Tag, True) do
        begin
          V := ValorDeTramo(Xml, T);
          var Escrito := Copy(Xml, T.Ini, T.Fin - T.Ini);
          Item.Tag := Tag;
          Item.Value := V.Trim;
          Item.Dir := '';
          Cand := ExpandOutputMacros(Item.Value, Dir, Base,
            APlatform, AConfig).Trim;
          if Cand = '' then
          begin
            AVacias := AVacias + [Tag]; // la del IDE por defecto (BuildOutputUndeclared)
            Continue;
          end;
          // lo que no se puede comprobar queda con Dir = '' (ResuelveSalida)
          Item.Dir := ResuelveSalida(Cand, Item.Value, Escrito, Dir);
          List.Add(Item);
        end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function CarpetaDeSalidaDeclarada(const ADprojPath, ATag, APlatform, AConfig: string): string;
begin
  Result := '';
  var Dir := CarpetaDelDproj(ADprojPath);
  var Suya := '';
  try
    Suya := EffectiveProperty(LeeTexto(ADprojPath, [ltJaula]), ATag, APlatform, AConfig).Trim;
  except
    // no se deja leer: lo dira el build
  end;
  Suya := ExpandOutputMacros(Suya, Dir, TPath.GetFileNameWithoutExtension(ADprojPath), APlatform, AConfig).Trim;
  if Suya <> '' then
    Result := ResuelveSalida(Suya, Suya, Suya, Dir);
end;

{ EL nombre del .res de version en una carpeta: <carpeta>\<proyecto>.res,
  el $(BRCC_OutputDir)$(MSBuildProjectName).res de los targets; para la
  puerta de lo que escribe un build (BuildResourceFiles, siempre la carpeta
  del proyecto) y para ResDeVersion (la que declara el build) }
function ResDeVersionEn(const ADir, ADprojPath: string): string;
begin
  Result := TPath.Combine(ADir, TPath.GetFileNameWithoutExtension(ADprojPath) + '.res');
end;

function BuildResourceFiles(const ADprojPath: string): TArray<string>;
var
  Dir, Base: string;
begin
  Result := nil;
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then
    Exit;
  Dir := CarpetaDelDproj(ADprojPath);
  Base := TPath.GetFileNameWithoutExtension(ADprojPath);
  Result := [ResDeVersionEn(Dir, ADprojPath), TPath.Combine(Dir, Base + '.vrc')];
  for var Xml in ProjectXmlChain(ADprojPath) do
    for var R in AllTagAttr(Xml, 'RcCompile', 'Include') do
      if R.Trim <> '' then
        Result := Result + [TPath.Combine(Dir, TPath.GetFileNameWithoutExtension(R.Trim) + '.res')];
end;

function ResDeVersion(const ADprojPath, APlatform, AConfig: string): string;
var
  Chain: TArray<string>;
  Dir, Valor, Cand: string;
begin
  Result := '';
  Chain := ProjectXmlChain(ADprojPath);
  if Chain = nil then
    Exit;
  Dir := CarpetaDelDproj(ADprojPath);
  // el BRCC_OutputDir de ESTE build, por EL juez (EffectiveProperty), como la
  // carpeta del binario (A19): se tomaba el ULTIMO del documento, y con uno
  // por plataforma el build Win32 miraba el .res de Win64 (J16 de la 1.28).
  // Sin el, la carpeta del proyecto, la de los targets
  Valor := EffectiveProperty(Chain[0], 'BRCC_OutputDir', APlatform, AConfig).Trim;
  if Valor <> '' then
  begin
    Cand := ExpandOutputMacros(Valor, Dir, TPath.GetFileNameWithoutExtension(ADprojPath), APlatform,
      AConfig).Trim;
    if Cand <> '' then
      Dir := ResuelveSalida(Cand, Valor, Valor, Dir); // '' si no se sabe resolver
  end;
  if Dir = '' then
    Exit;
  Result := ResDeVersionEn(Dir, ADprojPath);
end;

{ La clave (Cfg_N) con la que el .dproj nombra una configuracion:
  <BuildConfiguration Include="Debug"><Key>Cfg_1</Key>. No se supone: en
  lo que escribe delphi_create desde la 1.21.0, como el IDE, Cfg_1 es Debug
  (era al reves). '' si no esta. }
function ConfigKey(const AXml, AConfig: string): string;
begin
  // por EL analisis: era un recorredor gemelo de '<buildconfiguration'
  Result := '';
  for var T in TramosDeEtiqueta(AXml, 'BuildConfiguration') do
    if SameText(AtributoDeTramo(AXml, T, 'BuildConfiguration', 'Include').Trim, AConfig) then
      for var K in TramosDentro(AXml, 'Key', T) do
        Exit(ValorDeTramo(AXml, K).Trim);
end;

function ClaveDelBuild(const AXml, AConfig: string): string;
begin
  if AConfig.Trim = '' then
    Result := 'Base'
  else
    Result := ConfigKey(AXml, AConfig.Trim);
end;

function ClavesDelProyecto(const AXml: string): TArray<string>;
var
  Configs: TArray<string>;
  X: string;
begin
  // en el orden de los DEFINIDORES de configuracion del documento, que es el
  // de los grupos del IDE: el de BuildConfiguration NO lo es (en 230 de los
  // 296 Samples de la 37.0 va Release, Base, Debug con los grupos en Base,
  // Cfg_1, Cfg_2: revisor B, 21-oct-2026, medido); con una config hija, el
  // grupo nuevo caia antes que los de la madre y la madre lo pisaba
  Result := ['Base'];
  Configs := InfoDeDproj(AXml).Configs;
  for var G in GruposDePropiedades(AXml) do
    for var C in Configs do
    begin
      var K := ConfigKey(AXml, C);
      if (K <> '') and (IndexText(K, Result) < 0) and
         EsGrupoDeClave(G.Condicion, K, True, X) and (X = '') then
        Result := Result + [K];
    end;
  // las que no tienen definidor, al final (AseguraGrupoDelBuild las niega)
  for var C in Configs do
  begin
    var K := ConfigKey(AXml, C);
    if (K <> '') and (IndexText(K, Result) < 0) then
      Result := Result + [K];
  end;
end;

{ Si ACondicion es la de un grupo de la clave AClave - de valores
  (GroupCondition) o definidor (DefinerCondition, y el de la configuracion,
  ConfigDefinerCondition) -: la inversa de los nombradores, con la plataforma
  que nombra en APlataforma ('' = el de la clave sola). }
function EsGrupoDeClave(const ACondicion, AClave: string; ADefinidor: Boolean;
  out APlataforma: string): Boolean;
var
  N, X: string;
begin
  Result := False;
  APlataforma := '';
  N := CondicionNormalizada(ACondicion);
  if N = '' then
    Exit;
  if ADefinidor then
  begin
    X := ValorDeCondicion(ACondicion, '''$(Platform)''').Trim;
    if X = '' then
      // el de la configuracion: '$(Config)'=='Debug' or '$(Cfg_1)'!=''
      Result := N = CondicionNormalizada(ConfigDefinerCondition(
        ValorDeCondicion(ACondicion, '''$(Config)''').Trim, AClave))
    else
      Result := N = CondicionNormalizada(DefinerCondition(X, AClave));
  end
  else
  begin
    // el nombre entre $( y ): Base, Base_Win64, Cfg_1, Cfg_1_Win64
    X := TrozoDeCondicion(ACondicion, '$(', ')').Trim;
    if SameText(X, AClave) then
    begin
      X := '';
      Result := N = CondicionNormalizada(GroupCondition('', AClave));
    end
    else if X.StartsWith(AClave + '_', True) then
    begin
      X := Copy(X, Length(AClave) + 2, MaxInt);
      Result := N = CondicionNormalizada(GroupCondition(X, AClave));
    end;
  end;
  if Result and (X <> '') then
    APlataforma := ConSuGrafia(X);
end;

function EsNombreDeEtiqueta(const ANombre: string): Boolean;
begin
  Result := (ANombre <> '') and CharInSet(ANombre[1], ['A'..'Z', 'a'..'z', '_']);
  for var C in ANombre do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) then
      Exit(False);
end;

{ Los grupos con esa Condition, en orden de documento: msbuild los aplica
  todos y el ULTIMO gana, asi que el de un build es el ultimo (escribir en el
  primero dejaba el valor viejo del segundo mandando; revisor D, 21-oct-2026). }
function GruposConCondicion(const AXml, ACondicion: string): TArray<TGrupoXml>;
var
  N: string;
begin
  Result := [];
  N := CondicionNormalizada(ACondicion);
  for var G in GruposDePropiedades(AXml) do
    if CondicionNormalizada(G.Condicion) = N then
      Result := Result + [G];
end;

function UltimoGrupoConCondicion(const AXml, ACondicion: string; out AGrupo: TGrupoXml): Boolean;
var
  Grupos: TArray<TGrupoXml>;
begin
  Grupos := GruposConCondicion(AXml, ACondicion);
  Result := Length(Grupos) > 0;
  if Result then
    AGrupo := Grupos[High(Grupos)];
end;

function QuitaDondeNingunBuildLlega(var AXml: string; const ATag: string; out AValores: TArray<string>): Boolean;
var
  Claves: TArray<string>;
  Tramos: TArray<TTramoXml>;
  Plat: string;
begin
  AValores := [];
  Tramos := [];
  Claves := ClavesDelProyecto(AXml);
  for var G in GruposDePropiedades(AXml) do
  begin
    // el grupo de VALORES de un build del IDE (la base, una plataforma, una configuracion o las
    // dos): el que platform= y config= nombran (PonPropiedadDelBuild, por GroupCondition)
    var DeUnBuild := False;
    for var K in Claves do
      if EsGrupoDeClave(G.Condicion, K, False, Plat) then
      begin
        DeUnBuild := True;
        Break;
      end;
    for var T in TramosEnGrupo(AXml, ATag, G, True) do
      if not DeUnBuild or (AtributoDeTramo(AXml, T, ATag, 'Condition').Trim <> '') then
      begin
        Tramos := Tramos + [T];
        AValores := AValores + [ValorDeTramo(AXml, T)];
      end;
  end;
  Result := Length(Tramos) > 0;
  // de la ultima a la primera: las de delante no se mueven (los grupos, en orden de documento)
  for var K := High(Tramos) downto 0 do
    QuitaConSuLinea(AXml, Tramos[K].Abre, Tramos[K].Cierra);
end;

function GrupoDelBuild(const AXml, APlatform, AConfig: string; out AGrupo: TGrupoXml): Boolean;
var
  Clave: string;
begin
  Clave := ClaveDelBuild(AXml, AConfig);
  Result := (Clave <> '') and UltimoGrupoConCondicion(AXml, GroupCondition(APlatform, Clave), AGrupo);
end;

function BuildDelGrupo(const AXml, ACondicion: string; out APlatform, AConfig: string): Boolean;
var
  Clave: string;
begin
  Result := False;
  APlatform := '';
  AConfig := '';
  // cada configuracion que declara el proyecto (Base la primera), por su
  // clave, contra la inversa de los nombradores (EsGrupoDeClave)
  for var C in InfoDeDproj(AXml).Configs do
  begin
    Clave := ConfigKey(AXml, C);
    if (Clave <> '') and EsGrupoDeClave(ACondicion, Clave, False, APlatform) then
    begin
      if not SameText(C, 'Base') then
        AConfig := C;
      Exit(True);
    end;
  end;
end;

function AseguraGrupoDelBuild(var AXml: string; const APlatform, AConfig: string;
  out AGrupo: TGrupoXml; out AFalta: TFaltaDeGrupo): Boolean;
var
  Clave, Nombre, X: string;
  Claves: TArray<string>;
  Mia, Tras: Integer;
  G: TGrupoXml;

  { La posicion de la clave de la Condition de un grupo (de valores o
    definidor) entre las del proyecto; -1 si no es de ninguna. }
  function IndiceDe(const ACondicion: string; ADefinidor: Boolean): Integer;
  begin
    for var I := 0 to High(Claves) do
      if EsGrupoDeClave(ACondicion, Claves[I], ADefinidor, X) then
        Exit(I);
    Result := -1;
  end;

begin
  Result := False;
  AFalta := fgNinguna;
  Clave := ClaveDelBuild(AXml, AConfig);
  if Clave = '' then
  begin
    AFalta := fgConfigNoDeclarada;
    Exit;
  end;
  if UltimoGrupoConCondicion(AXml, GroupCondition(APlatform, Clave), AGrupo) then
    Exit(True);
  // la clave va a ser NOMBRE de etiqueta en el definidor (<Cfg_1_Win64>): una
  // <Key> rara de BuildConfiguration ("Cfg 1") dejaria el XML roto (revisor D)
  if not EsNombreDeEtiqueta(Clave) then
  begin
    AFalta := fgClaveInvalida;
    Exit;
  end;
  // el definidor de la configuracion (o de la base) tiene que estar: sin el
  // msbuild nunca pone la clave y el grupo no se leeria
  Nombre := IfThen(AConfig.Trim = '', 'Base', AConfig.Trim);
  if not GrupoConCondicion(AXml, ConfigDefinerCondition(Nombre, Clave), G) then
  begin
    AFalta := fgSinDefinidor;
    Exit;
  end;
  Claves := ClavesDelProyecto(AXml);
  Mia := IndexText(Clave, Claves);
  if (APlatform <> '') and not GrupoConCondicion(AXml, DefinerCondition(APlatform, Clave), G) then
  begin
    // EL escritor del definidor (XmlGrupoDefinidor, el de delphi_create),
    // tras el ultimo definidor de mi clave o de una anterior (el de la
    // configuracion esta: Tras > 0)
    Tras := 0;
    for var D in GruposDePropiedades(AXml) do
    begin
      var I := IndiceDe(D.Condicion, True);
      if (I >= 0) and (I <= Mia) then
        Tras := D.Cierra;
    end;
    AXml := Copy(AXml, 1, Tras - 1) + sLineBreak + XmlGrupoDefinidor(APlatform, Clave) +
      Copy(AXml, Tras, MaxInt);
  end;
  // EL escritor del grupo de valores (XmlGrupoDeValores), tras el ultimo de
  // valores de mi clave (una plataforma) o de las claves anteriores (la
  // clave sola, que va delante de sus plataformas); sin ninguno (la base de
  // un .dproj sin grupos de valores), tras los definidores
  Tras := 0;
  for var V in GruposDePropiedades(AXml) do
  begin
    var I := IndiceDe(V.Condicion, False);
    if (I >= 0) and ((I < Mia) or ((I = Mia) and (APlatform <> ''))) then
      Tras := V.Cierra;
  end;
  if Tras = 0 then
    for var D in GruposDePropiedades(AXml) do
      if IndiceDe(D.Condicion, True) >= 0 then
        Tras := D.Cierra;
  if Tras = 0 then
  begin
    AFalta := fgSinGrupoBase;
    Exit;
  end;
  AXml := Copy(AXml, 1, Tras - 1) + sLineBreak + XmlGrupoDeValores(APlatform, Clave, '') +
    Copy(AXml, Tras, MaxInt);
  Result := UltimoGrupoConCondicion(AXml, GroupCondition(APlatform, Clave), AGrupo);
  if not Result then
    AFalta := fgInconsistente;
end;

procedure AnadeAlGrupo(var AXml: string; const AGrupo: TGrupoXml; const AElemento: string);
var
  P: Integer;
begin
  // delante del salto que precede a la sangria del cierre: la nueva, en su
  // linea, tras la ultima del grupo (Fin es el '<' del </PropertyGroup>)
  P := AGrupo.Fin;
  while (P > AGrupo.Ini) and CharInSet(AXml[P - 1], [' ', #9]) do
    Dec(P);
  if (P > AGrupo.Ini) and (AXml[P - 1] = #10) then
  begin
    Dec(P);
    if (P > AGrupo.Ini) and (AXml[P - 1] = #13) then
      Dec(P);
  end
  else
    P := AGrupo.Fin; // un grupo sin salto delante de su cierre: justo delante de el
  // el salto lo deja como el del fichero quien lo guarda (PatchSaveConSuSalto)
  AXml := Copy(AXml, 1, P - 1) + sLineBreak + '        ' + AElemento + Copy(AXml, P, MaxInt);
end;

function PonPropiedadDelBuild(var AXml: string; const ATag, AValor, APlatform, AConfig: string;
  AQuitar: Boolean; out AAntes: string; out AFalta: TFaltaDeGrupo): Boolean;
var
  G: TGrupoXml;
  Tramos: TArray<TTramoXml>;
begin
  Result := False;
  AAntes := '';
  AFalta := fgNinguna;
  if AQuitar then
  begin
    if ClaveDelBuild(AXml, AConfig) = '' then
    begin
      AFalta := fgConfigNoDeclarada;
      Exit;
    end;
    // sin grupo no hay nada que quitar, y no se crea
    if not GrupoDelBuild(AXml, APlatform, AConfig, G) then
      Exit(True);
  end
  else if not AseguraGrupoDelBuild(AXml, APlatform, AConfig, G, AFalta) then
    Exit;
  // lo que hubiera DENTRO de ese grupo (una <ATag/> vacia tambien), no en
  // cualquier sitio del fichero, y sin Condition propia: una con Condition es
  // de otro build y se deja (el IDE no las escribe en los grupos de valores,
  // 0 de 296 Samples; revisor B, 21-oct-2026). De la ultima a la primera,
  // para que las de delante no se muevan
  // ...y de TODOS los grupos con esa Condition (msbuild los aplica todos y
  // gana el ultimo: la nueva va al ultimo, G, y las copias de los demas se
  // quitan, que si no mandaba la del segundo grupo; revisor D)
  Tramos := [];
  for var G2 in GruposConCondicion(AXml, GroupCondition(APlatform, ClaveDelBuild(AXml, AConfig))) do
    for var T in TramosEnGrupo(AXml, ATag, G2, True) do
      if AtributoDeTramo(AXml, T, ATag, 'Condition').Trim = '' then
        Tramos := Tramos + [T];
  if Length(Tramos) > 0 then
  begin
    AAntes := ValorDeTramo(AXml, Tramos[High(Tramos)]);
    // el mismo valor, una sola vez: nada que escribir
    if not AQuitar and (Length(Tramos) = 1) and (AAntes = AValor) then
      Exit(True);
    // la que vale ya esta en G: cambia en SU sitio y se quitan las otras (las
    // de delante, de la ultima a la primera: no mueven lo de antes)
    var Ultimo := Tramos[High(Tramos)];
    if not AQuitar and (Ultimo.Abre >= G.Ini) and (Ultimo.Cierra <= G.Fin) then
    begin
      AXml := Copy(AXml, 1, Ultimo.Abre - 1) + XmlElemento(ATag, AValor) + Copy(AXml, Ultimo.Cierra, MaxInt);
      for var K := High(Tramos) - 1 downto 0 do
        QuitaConSuLinea(AXml, Tramos[K].Abre, Tramos[K].Cierra);
      Exit(True);
    end;
    for var K := High(Tramos) downto 0 do
      QuitaConSuLinea(AXml, Tramos[K].Abre, Tramos[K].Cierra);
    if not GrupoDelBuild(AXml, APlatform, AConfig, G) then
    begin
      AFalta := fgInconsistente;
      Exit;
    end;
  end;
  if not AQuitar then
    AnadeAlGrupo(AXml, G, XmlElemento(ATag, AValor)); // (XmlElemento escapa el valor)
  Result := True;
end;

{ El valor EFECTIVO de ATag para un build APlatform/AConfig: los grupos del
  .dproj que se aplican a ese build, en orden de documento, y el ultimo que
  lo fija gana, como en MSBuild: sin definicion particular se hereda la
  global, y una particular vacia la anula. Cada plataforma y config puede
  tener su carpeta (David, 25-sep-2026). Y un $(ATag) dentro del valor es lo
  que valia hasta ahi, como en MSBuild: el IDE escribe asi los defines de
  cada configuracion, y sin expandirlo el de Debug era el texto
  "DEBUG;$(DCC_Define)" (1.20.2). }
function EffectiveProperty(const AXml, ATag, APlatform, AConfig: string): string;
var
  Mal, Tag: string;
  Elementos: TArray<TElementoXml>;
  V: TArray<TVeredicto>;
  Expandidos, Dudosos: TArray<string>;
begin
  Result := '';
  // EL juez de "este grupo se aplica a este build", el de la puerta
  // (VeredictosDeElementos): las Condition evaluadas como msbuild, en orden
  // de documento, sobre lo que los grupos anteriores dejan puesto, y no por
  // el NOMBRE de la clave (los grupos del IDE elegidos por su Condition
  // escrita leian otra cosa que msbuild con una bandera plantada, una config
  // hija o una clave renombrada: revisores del 21-oct-2026). Para LEER solo
  // cuenta lo cierto: lo que no se sabe si se aplica (un nombre de fuera,
  // una funcion) no se da por declarado; la puerta, en cambio, lo juzga. Cada
  // elemento con SU Condition, y la vacia (<X/>) tambien: deja el valor
  // vacio, como en msbuild (un <Profile Condition="'$(Platform)'=='Win32'">
  // de 5 Samples del IDE se contaba para OSX64 e iOS; MSXML, 17-oct-2026)
  Elementos := ElementosDe(AXml, Mal);
  // y el MISMO valor que la puerta: VeredictosDeElementos ya expande cada
  // elemento EN SU PUNTO (ExpandeMacrosDelBuild, como msbuild al fijarlo: la
  // referencia a una propiedad definida DESPUES vale vacio, la de antes su
  // valor de entonces, y lo desconocido - de fuera, el IDE, el entorno - queda
  // escrito como $(X) para quien tenga su tabla). Aqui se re-expandia el valor
  // CRUDO con un expansor propio (solo la autorreferencia) y
  // <X>a</X><P>$(X)</P><X>b</X> daba '$(X)' donde msbuild fija 'a' (H8; medido
  // con el oraculo el 4-nov-2026: ORA_PRE_DEF=[] y ORA_POST=[tarde])
  V := VeredictosDeElementos(AXml, APlatform, AConfig, Elementos, [], [], Expandidos, Dudosos);
  Tag := LowerCase(ATag);
  // y solo de un PropertyGroup de la raiz: el de un Target o de
  // ProjectExtensions no lo lee msbuild en la pasada (revisor E, 21-oct-2026)
  for var I := 0 to High(Elementos) do
    if (V[I] = vSi) and (Elementos[I].Nombre = Tag) and EsDeGrupoDeLaRaiz(Elementos[I]) then
      Result := Expandidos[I]; // el ultimo que se aplica gana, el valor que msbuild fija
end;

function UsadasAntesDeDefinirse(const AXml, ATag, AValor, APlatform, AConfig: string): TArray<string>;
var
  Mal: string;
  Elementos: TArray<TElementoXml>;
  V: TArray<TVeredicto>;
  Definidas, Nombres: TArray<string>;
  Parado: Boolean;
begin
  Result := [];
  // los $(X) de AValor que el documento define, sin el propio (la herencia),
  // por EL recorrido
  Nombres := [];
  Elementos := ElementosDe(AXml, Mal);
  Definidas := PropiedadesDefinidas(Elementos);
  RecorreMacros(AValor,
    function(const ANombre: string; out AV: string): TAccionDeMacro
    begin
      if EsNombreDeMacro(ANombre) and not SameText(ANombre, ATag) and MatchText(ANombre, Definidas) and
         not MatchText(ANombre, Nombres) then
        Nombres := Nombres + [ANombre];
      Result := amDeja;
    end, Parado);
  if Length(Nombres) = 0 then
    Exit;
  V := VeredictosDeElementos(AXml, APlatform, AConfig, Elementos, [], []);
  for var I := 0 to High(Elementos) do
  begin
    if not SameText(Elementos[I].Escrito, ATag) or not EsDeGrupoDeLaRaiz(Elementos[I]) or
       (V[I] = vNo) or (ValorDeTramo(AXml, Elementos[I].Tramo).Trim <> AValor) then
      Continue;
    for var N in Nombres do
    begin
      // definida antes (y se aplica) o solo despues; lo de otro build no cuenta
      var Antes := False;
      var Despues := False;
      for var J := 0 to High(Elementos) do
        if SameText(Elementos[J].Escrito, N) and EsDeGrupoDeLaRaiz(Elementos[J]) and (V[J] <> vNo) then
          if Elementos[J].Tramo.Abre < Elementos[I].Tramo.Abre then
            Antes := True
          else
            Despues := True;
      if Despues and not Antes and not MatchText(N, Result) then
        Result := Result + [N];
    end;
  end;
end;

function BuildOutputUndeclared(const ADprojPath, APlatform, AConfig: string): TArray<string>;
var
  Chain: TArray<string>;

  // las que algo de la cadena puede dejar vacias (BuildOutputDirs)
  Vacias: TArray<string>;

  // Declarada PARA ESTE BUILD en el .dproj: la global o la particular que
  // se aplica. Un .optset no cuenta aqui: se importa con su condicion y no
  // se sabe si se aplica. Y nada que la pueda dejar vacia.
  function Declara(const ATag: string): Boolean;
  begin
    Result := (EffectiveProperty(Chain[0], ATag, APlatform, AConfig) <> '') and not MatchText(ATag, Vacias);
  end;

var
  Xml, V: string;
  Paquete, Cpp: Boolean;
begin
  Result := nil;
  Chain := ProjectXmlChain(ADprojPath);
  if Chain = nil then
    Exit;
  BuildOutputDirs(ADprojPath, APlatform, AConfig, Vacias);
  // Paquete o salida C++ con que UN sitio lo diga: se exige su carpeta
  // (una de mas es prudencia).
  Paquete := False;
  Cpp := False;
  for Xml in Chain do
  begin
    for V in AllTagValues(Xml, 'AppType') do
      if SameText(V.Trim, 'Package') then
        Paquete := True;
    for V in AllTagValues(Xml, 'DCC_CBuilderOutput') do
      if (V.Trim <> '') and not SameText(V.Trim, 'None') then
        Cpp := True;
  end;
  // ...y por su FUENTE, como lo compila dcc: el juez del build (EsFuenteDePaquete,
  // Lsp.BuildRunner; F1-3 de la 1.29). Un .dproj sin AppType=Package con un .dpk de
  // fuente no pedia su .bpl ni su .dcp, y dcc los dejaba en las carpetas globales
  // del IDE, fuera de las raices (revisor del paisaje de la 1.30, 30-nov-2026). Su
  // fuente es la que compila msbuild (FuentesDelProyecto, todas: prudencia), no la
  // de su nombre: con <MainSource>Otro.dpk</MainSource> seguia pasando (R1 de la 1.33)
  if not Paquete then
    for var Fuente in FuentesDelProyecto(TPath.GetFullPath(ADprojPath)) do
      try
        if TFile.Exists(Fuente) and EsFuenteDePaquete(LeeTexto(Fuente, [ltJaula])) then
          Paquete := True;
      except
        // sin su fuente legible se queda lo que diga el .dproj
      end;
  // TODAS las que faltan, en este orden: el llamante suple las que puede
  // (SALIDAS_QUE_SUPLE_EL_BUILD) y rechaza por la primera que no
  if not Declara('DCC_DcuOutput') then
    Result := Result + ['DCC_DcuOutput'];
  if Paquete and not Declara('DCC_BplOutput') then
    Result := Result + ['DCC_BplOutput'];
  if (Paquete or Cpp) and not Declara('DCC_DcpOutput') then
    Result := Result + ['DCC_DcpOutput'];
  if Cpp and not Declara('DCC_HppOutput') then
    Result := Result + ['DCC_HppOutput'];
end;

{ La salida del binario de ESTE build tal como la declara el .dproj (sin
  expandir); sin ella, la que el IDE escribe en un proyecto nuevo. La leian a
  mano BuildOutputDefault y SalidaDelBinario (WHEN SEEN de F1 de la 1.29). }
function ValorDeSalidaDelBinario(const ADprojXml, APlatform, AConfig: string): string;
begin
  Result := EffectiveProperty(ADprojXml, 'DCC_ExeOutput', APlatform, AConfig).Trim;
  if Result = '' then
    Result := IDE_OUTPUT_DEFAULT;
end;

function BuildOutputDefault(const ADprojPath, APlatform, AConfig: string): TBuildOutputDir;
var
  Chain: TArray<string>;
  Dir, Base, Cand: string;
begin
  Result.Tag := '';
  Result.Value := '';
  Result.Dir := '';
  Chain := ProjectXmlChain(ADprojPath);
  if Chain = nil then
    Exit;
  Result.Value := ValorDeSalidaDelBinario(Chain[0], APlatform, AConfig);
  Dir := CarpetaDelDproj(ADprojPath);
  Base := TPath.GetFileNameWithoutExtension(ADprojPath);
  Cand := SalidaDelBinario(Chain[0], Dir, Base, APlatform, AConfig); // EL compositor (A19)
  if Cand <> '' then
    Result.Dir := ResuelveSalida(Cand, Result.Value, Result.Value, Dir);
end;

function SalidaDelBinario(const ADprojXml, ADir, ABase, APlatform, AConfig: string): string;
begin
  Result := ExpandOutputMacros(ValorDeSalidaDelBinario(ADprojXml, APlatform, AConfig), ADir, ABase,
    APlatform, AConfig).Trim;
end;

function UsaPaquetesEnEjecucion(const ADprojPath, APlatform, AConfig: string): Boolean;
var
  Xml: string;
begin
  Result := False;
  for Xml in ProjectXmlChain(ADprojPath) do
    if EsVerdadDeMsbuild(EffectiveProperty(Xml, 'UsePackages', APlatform, AConfig)) then
      Exit(True);
end;

const
  // Las propiedades de ENTORNO con las que los <Import> propios del IDE
  // localizan lo que cargan: los cuatro punteros a fichero de
  // CodeGear.Common.Targets (<Import Project="$(EnvironmentSettings)"> y sus
  // hermanos EnvOptions/Profiles/GlobalOptionFile), y la raiz
  // $(APPDATA)\Embarcadero\$(BDSAPPDATABASEDIR)\$(ProductVersion) con la que
  // CodeGear.Profiles.Targets importa el .sdk y todo .dproj importa
  // UserTools.proj. Un proyecto NUNCA las define: las pone el entorno del IDE.
  // PlatformSDK queda fuera aposta - esa SI la fija el proyecto (delphi_config
  // set-sdk) y vive en proyectos reales; rechazarla romperia builds legitimos.
  // Y BDS: la raiz de los propios imports del IDE ($(BDS)\Bin\CodeGear.*.Targets),
  // que IsStockImport reconoce por el texto (medido el 25-sep-2026).
  // Y las dos con las que un proyecto llegaba a ese import del .sdk sin escribir
  // PlatformSDK (S1 de la revision 3 de la 1.35, medido): DefaultPlatformSDK, que
  // CodeGear.Profiles.Targets copia a PlatformSDK, con ImportEnvOptions=false, que
  // salta el EnvOptions.proj que la pone. El build ya fija PlatformSDK como global;
  // esta es la segunda barrera (ninguno de 3.177 .dproj/.optset/.props de esta
  // maquina define ninguna de las dos)
  RESERVED_IDE_IMPORT_PROPS: array [0 .. 26] of string = (
    'EnvironmentSettings', 'EnvOptions', 'Profiles', 'GlobalOptionFile',
    'APPDATA', 'BDSAPPDATABASEDIR', 'ProductVersion', 'BDS',
    'DefaultPlatformSDK', 'ImportEnvOptions',
    // ...y las del ENTORNO del IDE de las que sus targets sacan las rutas de unidades e includes de
    // dcc (EnvOptions.proj, environment.proj, rsvars; CodeGear.Delphi.Targets): redefinidas en el
    // proyecto, dcc buscaba en una carpeta que la puerta no juzga (medido, ronda 6 de la 1.35:
    // BDSUSERDIR y LANGDIR vacia + DCC_TranslatedLibraryPath abrieron win.ini). Ninguno de 4.902
    // .dproj/.optset reales de esta maquina define ninguna (DCC_DebugDCUs si: queda libre)
    'BDSUSERDIR', 'BDSLIB', 'BDSCOMMONDIR', 'BDSBIN', 'BDSINCLUDE', 'BDSCatalogRepository',
    'BDSCatalogRepositoryAllUsers', 'BDSPLATFORMSDKSDIR', 'BDSPROJECTSDIR', 'LANGDIR',
    'DCC_TranslatedLibraryPath', 'DCC_TranslatedDebugLibraryPath', 'DelphiLibraryPath',
    'DelphiDebugDCUPath', 'DelphiTranslatedLibraryPath', 'DelphiTranslatedDebugLibraryPath',
    'DelphiBrowsingPath');

function EsPropiedadReservadaDelIde(const ANombre: string): Boolean;
begin
  Result := MatchText(ANombre.Trim, RESERVED_IDE_IMPORT_PROPS);
end;

function RedefinedIdeImportProperty(const ADprojPath: string): string;
var
  Xml, Prop: string;
begin
  Result := '';
  // El .dproj y lo que importa del proyecto (ProjectXmlChain, el mismo lector
  // que BuildOutputUndeclared). Una definicion <Prop>...</Prop> en cualquier
  // fichero de la cadena cuenta, sin evaluar su condicion (una de mas es
  // prudencia); una referencia $(Prop) no es una definicion y AllTagValues no
  // la ve, asi que el $(APPDATA)\...\UserTools.proj de todo .dproj no cuenta.
  for Xml in ProjectXmlChain(ADprojPath) do
    for Prop in RESERVED_IDE_IMPORT_PROPS do
      if Length(AllTagValues(Xml, Prop)) > 0 then
        Exit(Prop);
end;

type
  // lo que dice el FUENTE del nombre de su binario, como lo lee dcc
  TNombreDelFuente = record
    Palabra: string;                // la de CabeceraDeFuente: library, package... ('' sin cabecera)
    Prefijo, Sufijo, Version: string;
    HayPrefijo: Boolean;            // {$LIBPREFIX ''} quita el de la plataforma
  end;

(* El argumento de las directivas LIBPREFIX, LIBSUFFIX o LIBVERSION: un literal
   como el de un form ('abc', con su comilla doble), o AUTO en el sufijo: el de
   los paquetes de ESTA instalacion, el de su compilador (TRadStudioInfo.
   SufijoCompilador, '370' de bin\dcc32370.dll; medido el 7-nov-2026: LIBSUFFIX
   AUTO deja MidePaquete370.bpl). Comentario entre parentesis: con llaves, la
   llave de una directiva citada lo cerraria (EDIT-091). *)
function ArgumentoDeLib(const AArg: string): string;
begin
  Result := AArg.Trim;
  if SameText(Result, 'AUTO') then
  begin
    try
      Result := DiscoverRadStudio.SufijoCompilador;
    except
      Result := '';
    end;
    Exit;
  end;
  var Texto: string;
  if LeeLiteralDeForm(Result, Texto) then
    Result := Texto;
end;

{ La clase del fuente principal y sus directivas de nombre, la ULTIMA de cada
  una. msbuild no le pasa a dcc el DllSuffix del .dproj (CodeGear.Delphi.
  Targets): el sufijo lo pone el fuente. Las ramas de un IFDEF no se evaluan:
  limite declarado. }
function NombreDelFuente(const AFuente: string): TNombreDelFuente;
var
  Texto: string;
  Cab: TCabeceraFuente;
begin
  Result := Default(TNombreDelFuente);
  if (AFuente = '') or not TFile.Exists(AFuente) then
    Exit;
  try
    Texto := LeeTexto(AFuente, [ltJaula]);
  except
    Exit;
  end;
  if CabeceraDeFuente(CodigoPascal(Texto), Cab) then
    Result.Palabra := Cab.Palabra;
  for var D in DirectivasPascal(Texto) do
    if D.Nombre = 'LIBPREFIX' then
    begin
      Result.Prefijo := ArgumentoDeLib(D.Argumento);
      Result.HayPrefijo := True;
    end
    else if D.Nombre = 'LIBSUFFIX' then
      Result.Sufijo := ArgumentoDeLib(D.Argumento)
    else if D.Nombre = 'LIBVERSION' then
      Result.Version := ArgumentoDeLib(D.Argumento);
end;

{ Una propiedad de la tabla de APlatform en CodeGear.Common.Targets de la
  instalacion (ExeExt, DllExt, BplExt, DllPlatformPrefix, BplPlatformPrefix),
  por EL evaluador, como UnitAliases (Lsp.ConfigFabricator): el juez de las
  extensiones y prefijos de cada plataforma, que aqui estaban a mano.
  AHay: False si no se pudo leer. }
function DeLaTablaDePlataforma(const AProp, APlatform, AConfig: string; out AHay: Boolean): string;
begin
  AHay := False;
  Result := '';
  try
    var Tabla := LeeTexto(TPath.Combine(BinDelIde(DiscoverRadStudio.RootDir),
      'CodeGear.Common.Targets'), [ltIde]);
    Result := EffectiveProperty(Tabla, AProp, APlatform, AConfig).Trim;
    AHay := True;
  except
  end;
end;

{ Lo que dice del binario el fuente principal de ESE build: el que el .dproj
  le da a msbuild (MainSource). }
function FuenteDelBuild(const AXml, ADir, APlatform, AConfig: string): TNombreDelFuente;
begin
  Result := NombreDelFuente(RutaDesde(ADir, EffectiveProperty(AXml, 'MainSource', APlatform, AConfig).Trim));
end;

type
  { Lo que msbuild le pide a dcc que deje (-TX de CodeGear.Delphi.Targets): un
    paquete (GenPackage), una biblioteca (GenDll) o un ejecutable }
  TClaseDeBinario = (cbEjecutable, cbBiblioteca, cbPaquete);

{ La clase de binario de ESE build, por GenPackage (gana) y GenDll. La decidian a
  mano LibreriaSinGenDll y NombreDelBinario (C11 del revisor del paisaje de la 1.35) }
function ClaseDeBinario(const AXml, APlatform, AConfig: string): TClaseDeBinario;
begin
  if EsVerdadDeMsbuild(EffectiveProperty(AXml, 'GenPackage', APlatform, AConfig)) then
    Result := cbPaquete
  else if EsVerdadDeMsbuild(EffectiveProperty(AXml, 'GenDll', APlatform, AConfig)) then
    Result := cbBiblioteca
  else
    Result := cbEjecutable;
end;

function LibreriaSinGenDll(const AXml, ADir, APlatform, AConfig: string): Boolean;
begin
  Result := (FuenteDelBuild(AXml, ADir, APlatform, AConfig).Palabra = 'library') and
    (ClaseDeBinario(AXml, APlatform, AConfig) = cbEjecutable);
end;

function DprojConOtroNombre(const AXml, ADir, AViejo, ANuevo: string): string;
type
  TCambio = record
    Ini, Fin: Integer; // AXml[Ini .. Fin - 1] pasa a ser Texto
    Texto: string;
  end;
var
  Cambios: TArray<TCambio>;
  MainViejo, MainNuevo: string;

  procedure Cambia(AIni, AFin: Integer; const ATexto: string);
  var
    C: TCambio;
  begin
    C.Ini := AIni;
    C.Fin := AFin;
    C.Texto := ATexto;
    Cambios := Cambios + [C];
  end;

  // cada <ATag> que vale AValor pasa a valer ANuevoValor
  procedure CambiaLasQueValen(const ATag, AValor, ANuevoValor: string);
  begin
    for var T in TramosDeEtiqueta(AXml, ATag) do
      if SameText(ValorDeTramo(AXml, T).Trim, AValor) then
        Cambia(T.Ini, T.Fin, XmlEscape(ANuevoValor));
  end;

begin
  Cambios := [];
  // el fuente principal como lo nombra el proyecto (la <MainSource> de la
  // compilacion vale 'MainSource' y se queda)
  MainViejo := MainSourceConNombre(AXml, AViejo);
  MainNuevo := ANuevo + TPath.GetExtension(MainViejo);
  if MainViejo <> '' then
    CambiaLasQueValen('MainSource', MainViejo, MainNuevo);
  CambiaLasQueValen('ProjectName', AViejo, ANuevo);
  CambiaLasQueValen('SanitizedProjectName', AViejo, ANuevo);
  if MainViejo <> '' then
    for var T in TramosDeEtiqueta(AXml, 'Source') do
      if SameText(AtributoDeTramo(AXml, T, 'Source', 'Name'), 'MainSource') and
         SameText(ValorDeTramo(AXml, T).Trim, MainViejo) then
        Cambia(T.Ini, T.Fin, XmlEscape(MainNuevo));
  // el binario de cada ProjectOutput con su <Platform Name="...">, por su
  // build (como el IDE: LocalName y RemoteName; una <DeployFile .../> vacia
  // se queda con el nombre viejo, medido)
  for var T in TramosDeEtiqueta(AXml, 'DeployFile') do
  begin
    if not SameText(AtributoDeTramo(AXml, T, 'DeployFile', 'Class'), 'ProjectOutput') then
      Continue;
    var Plats := TramosDentro(AXml, 'Platform', T);
    if Length(Plats) = 0 then
      Continue;
    var Plat := AtributoDeTramo(AXml, Plats[0], 'Platform', 'Name');
    if Plat = '' then
      Continue;
    var Cfg := AtributoDeTramo(AXml, T, 'DeployFile', 'Configuration');
    var BinViejo := NombreDelBinario(AXml, ADir, AViejo, Plat, Cfg);
    var BinNuevo := NombreDelBinario(AXml, ADir, ANuevo, Plat, Cfg);
    for var A in AtributosDeTramo(AXml, T) do
      if SameText(A.Nombre, 'LocalName') then
      begin
        var Incl := ValorDeAtributo(AXml, A);
        var Fich := TPath.GetFileName(Incl);
        if SameText(Fich, BinViejo) then
          Cambia(A.Ini, A.Fin, XmlEscapeEn(Incl.Substring(0, Incl.Length - Fich.Length) + BinNuevo, AXml[A.Fin]));
      end;
    for var R in TramosDentro(AXml, 'RemoteName', T) do
      if SameText(ValorDeTramo(AXml, R).Trim, BinViejo) then
        Cambia(R.Ini, R.Fin, XmlEscape(BinNuevo));
  end;
  // de atras adelante: las posiciones de delante no se mueven
  TArray.Sort<TCambio>(Cambios, TComparer<TCambio>.Construct(
    function(const A, B: TCambio): Integer
    begin
      Result := B.Ini - A.Ini;
    end));
  Result := AXml;
  for var C in Cambios do
    Result := Copy(Result, 1, C.Ini - 1) + C.Texto + Copy(Result, C.Fin, MaxInt);
end;

function NombreDelBinario(const AXml, ADir, ABase, APlatform, AConfig: string): string;
var
  Fuente: TNombreDelFuente;
  Ext, Prefijo, Version: string;
  Hay: Boolean;
begin
  Fuente := FuenteDelBuild(AXml, ADir, APlatform, AConfig);
  // la extension de ESE build: la que declara el .dproj (OutputExt, con o sin
  // punto); si no, la de su clase por la tabla de la plataforma, la que msbuild
  // le pasa a dcc (-TX): GenPackage, GenDll o un ejecutable. Medido el 7-nov-2026:
  // un fuente library sin GenDll deja MideLib.EXE
  Ext := EffectiveProperty(AXml, 'OutputExt', APlatform, AConfig).Trim.TrimLeft(['.']);
  if Ext = '' then
  begin
    case ClaseDeBinario(AXml, APlatform, AConfig) of
      cbPaquete: Ext := DeLaTablaDePlataforma('BplExt', APlatform, AConfig, Hay);
      cbBiblioteca: Ext := DeLaTablaDePlataforma('DllExt', APlatform, AConfig, Hay);
    else
      Ext := DeLaTablaDePlataforma('ExeExt', APlatform, AConfig, Hay);
    end;
    if not Hay then
      Ext := ExtensionDeEjecutable(APlatform).TrimLeft(['.']);
  end;
  if Ext <> '' then
    Ext := '.' + Ext;
  // el prefijo lo pone dcc por la CLASE del fuente (medido: un library con
  // AppType=Console deja libMideLib.so en Linux64): el de la tabla, salvo un
  // {$LIBPREFIX}; y en Android tambien a un programa (libAndExt.so, medido el
  // 23-oct-2026; R11 del censo de Fable)
  if Fuente.HayPrefijo then
    Prefijo := Fuente.Prefijo
  else if Fuente.Palabra = 'library' then
    Prefijo := DeLaTablaDePlataforma('DllPlatformPrefix', APlatform, AConfig, Hay)
  else if Fuente.Palabra = 'package' then
    Prefijo := DeLaTablaDePlataforma('BplPlatformPrefix', APlatform, AConfig, Hay)
  else if SistemaDePlataforma(APlatform) = spAndroid then
    Prefijo := 'lib'
  else
    Prefijo := '';
  Version := '';
  if Fuente.Version <> '' then
    Version := '.' + Fuente.Version;
  // el orden de CodeGear.Delphi.Targets (OutputFilename): en Linux32 y Android
  // la version va detras de la extension (libX.so.1), en el resto delante
  if MatchText(APlatform, ['Linux32', 'Android', 'Android64']) then
    Result := Prefijo + ABase + Fuente.Sufijo + Ext + Version
  else
    Result := Prefijo + ABase + Fuente.Sufijo + Version + Ext;
end;

function ResolveBuildOutput(const ADprojPath, APlatform, AConfig: string): string;
var
  Xml, Dir, Base, D, Cand, Artifact, Nombre, Fuera: string;
  Nombres, Dirs: TArray<string>;
  Best: string;
  BestTime, T: TDateTime;

  function Expand(const AValue: string): string;
  begin
    Result := ExpandOutputMacros(AValue, Dir, Base, APlatform, AConfig);
  end;

begin
  Result := '';
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then
    Exit;
  try
    Dir := CarpetaDelDproj(ADprojPath);
    Xml := LeeTexto(ADprojPath, [ltJaula]);
  except
    Exit;
  end;
  Base := TPath.GetFileNameWithoutExtension(ADprojPath);
  // (Measured 2026-08-23: a Linux64 build declared no output at all and the
  // agent had to hunt the ELF with delphi_list. Lo que deja cada plataforma lo
  // dice ahora la tabla de los targets, en el nombrador)
  // el NOMBRE es el que compone el nombrador y ninguno mas (un <proyecto>.exe
  // viejo al lado no es el de este build). Antes solo con OutputExt o en
  // Android; sin ellos se probaba el proyecto con cada extension de la
  // plataforma, y una libreria de Linux64 (libX.so) o un paquete con sufijo
  // (X370.bpl) salian sin output (B1 de la 1.29, medido)
  Nombres := [NombreDelBinario(Xml, Dir, Base, APlatform, AConfig)];
  Best := '';
  BestTime := 0;
  Fuera := '';
  // Las carpetas de ESTE build, por EL compositor y EL evaluador: se miraban
  // TODOS los DCC_ExeOutput del .dproj y ganaba el mas nuevo, y con una carpeta
  // literal por configuracion delphi_test nobuild de Release corria el binario
  // de Debug y daba sus numeros como de Release (V160f, medido el 31-oct-2026)
  Dirs := [SalidaDelBinario(Xml, Dir, Base, APlatform, AConfig),
    Expand(EffectiveProperty(Xml, 'DCC_BplOutput', APlatform, AConfig).Trim)];
  for D in Dirs do
  begin
    if D = '' then
      Continue;
    // donde la deja msbuild, que corre en la carpeta del .dproj, por EL resolutor de una
    // salida (ResuelveSalida, el de BuildOutputDirs): una macro sin resolver, un escape de
    // msbuild (out%20x, que msbuild lee 'out x') o una entidad sin leer no se resuelven
    // aqui; se miraba la carpeta del texto tal cual (C10 del revisor del paisaje de la 1.35)
    Cand := ResuelveSalida(D, D, D, Dir);
    if Cand = '' then
      Continue;
    for Nombre in Nombres do
    begin
      // (Android: lib<Project>.so por el nombrador; buscando <Project>.so el
      // build contestaba exito sin "output", field round 8)
      Artifact := TPath.Combine(Cand, Nombre);
      // EL JUEZ ANTES DE MIRAR: lo que esta sesion no lee no se mira. Se miraba
      // sin juez y la puerta de delphi_test juzgaba despues: con DCC_ExeOutput en
      // una carpeta cualquiera, nobuild contestaba TEST-036 si alli habia un
      // <proyecto>.exe y TEST-002 si no, un oraculo de existencia (K2 de la noche
      // del 7-dic-2026, medido contra la 1.31.0). La ruta compuesta, sin mirar, y
      // la primera: la respuesta no depende de lo que haya alli. Lo que si se lee
      // gana (el binario de este build); sin el, la de fuera, para su negativa
      if ReadPathDenied(Artifact) <> '' then
      begin
        if Fuera = '' then
          Fuera := Artifact;
        Continue;
      end;
      if ExisteYSeLee(Artifact) then
      begin
        T := TFile.GetLastWriteTime(Artifact);
        if (Best = '') or (T > BestTime) then
        begin
          Best := Artifact;
          BestTime := T;
        end;
      end;
    end;
  end;
  Result := Best;
  if Result = '' then
    Result := Fuera;
end;

function ElementosDe(const AXml: string; out AMalFormado: string): TArray<TElementoXml>;
var
  Low: string;
  Lista: TList<TElementoXml>;
  Pila: TList<Integer>; // indices en Lista de los elementos abiertos
  Ruta: TArray<string>;
  P, Inicio, NombreFin, TagEnd: Integer;
  Cierre: Boolean;
  Nombre: string;
  E: TElementoXml;

  // el nombre local: lo de detras del prefijo de espacio de nombres (msb:Target)
  function NombreLocal(const S: string): string;
  var
    C: Integer;
  begin
    Result := S;
    C := Result.LastIndexOf(':');
    if C >= 0 then
      Result := Result.Substring(C + 1);
  end;

begin
  AMalFormado := '';
  Low := TextoDeBusqueda(AXml, False);
  Lista := TList<TElementoXml>.Create;
  Pila := TList<Integer>.Create;
  try
    Ruta := nil;
    P := 1;
    while True do
    begin
      P := Pos('<', Low, P);
      if P = 0 then
        Break;
      Cierre := (P < Length(Low)) and (Low[P + 1] = '/');
      Inicio := P + 1;
      if Cierre then
        Inc(Inicio);
      NombreFin := Inicio;
      while (NombreFin <= Length(Low)) and
            not CharInSet(Low[NombreFin], [' ', #9, #13, #10, '/', '>', '<']) do
        Inc(NombreFin);
      Nombre := NombreLocal(Copy(Low, Inicio, NombreFin - Inicio));
      if Nombre = '' then
      begin
        AMalFormado := MsgText(SF_CFG_XML_SIN_NOMBRE);
        Break;
      end;
      // el '>' de la etiqueta, saltando lo que va entre comillas
      TagEnd := FinDeEtiqueta(Low, NombreFin);
      if TagEnd = 0 then
      begin
        AMalFormado := MsgFmt(SF_CFG_XML_SIN_FIN_FMT, [Nombre]);
        Break;
      end;
      if Cierre then
      begin
        if Pila.Count = 0 then
        begin
          AMalFormado := MsgFmt(SF_CFG_XML_CIERRE_SIN_APERTURA_FMT, [Nombre]);
          Break;
        end;
        E := Lista[Pila.Last];
        if E.Nombre <> Nombre then
        begin
          AMalFormado := MsgFmt(SF_CFG_XML_CIERRE_FMT, [Nombre, E.Nombre]);
          Break;
        end;
        E.Tramo.Fin := P;
        E.Tramo.Cierra := TagEnd + 1;
        Lista[Pila.Last] := E;
        Pila.Delete(Pila.Count - 1);
        SetLength(Ruta, Length(Ruta) - 1);
      end
      else
      begin
        E := Default(TElementoXml);
        E.Nombre := Nombre;
        E.Escrito := NombreLocal(Copy(AXml, Inicio, NombreFin - Inicio));
        E.Ruta := Copy(Ruta);
        E.Tramo.Abre := P;
        E.Tramo.Ini := TagEnd + 1;
        E.Tramo.Vacio := Low[TagEnd - 1] = '/';
        E.Tramo.Fin := E.Tramo.Ini;
        E.Tramo.Cierra := E.Tramo.Ini;
        Lista.Add(E);
        if not E.Tramo.Vacio then
        begin
          Pila.Add(Lista.Count - 1);
          Ruta := Ruta + [Nombre];
        end;
      end;
      P := TagEnd + 1;
    end;
    if (AMalFormado = '') and (Pila.Count > 0) then
      AMalFormado := MsgFmt(SF_CFG_XML_SIN_CERRAR_FMT, [Lista[Pila.Last].Nombre]);
    Result := Lista.ToArray;
  finally
    Pila.Free;
    Lista.Free;
  end;
end;

{ El primer elemento de AXml que no esta en la LISTA BLANCA del build, con su
  padre; '' si todos lo estan. Lo que un build compile-only entiende: bajo
  <Project>, ELEMENTOS_DE_PROJECT; dentro de un <Target>, ELEMENTOS_DE_TARGET;
  dentro de una tarea admitida, nada; lo de dentro de un OPACO no se
  mira. Una tarea de DANGER_TASKS se nombra como tarea (el porque que ya
  entiende el agente); lo demas, por su nombre y el de su padre. }
function ElementoNoAdmitido(const AXml: string): string;
var
  Mal, Padre: string;
  Admitido, HayRaiz: Boolean;
begin
  Result := '';
  HayRaiz := False;
  for var E in ElementosDe(AXml, Mal) do
  begin
    Admitido := False;
    for var A in E.Ruta do
      if MatchStr(A, ELEMENTOS_OPACOS) then
      begin
        Admitido := True; // dentro de un opaco: contenido, no estructura
        Break;
      end;
    if Admitido then
      Continue;
    if Length(E.Ruta) = 0 then
    begin
      if E.Nombre <> 'project' then
        Exit(MsgFmt(SF_CFG_HAZARD_RAIZ_FMT, [E.Nombre]));
      HayRaiz := True;
      // sus atributos, por su lista blanca (ATRIBUTOS_DE_PROJECT; un xmlns:prefijo es un xmlns)
      for var A in AtributosDeTramo(AXml, E.Tramo) do
        if not MatchText(A.Nombre, ATRIBUTOS_DE_PROJECT) and not StartsText('xmlns:', A.Nombre) then
          Exit(MsgFmt(SF_CFG_HAZARD_ATRIBUTO_RAIZ_FMT, [A.Nombre]));
      Continue;
    end;
    Padre := E.Ruta[High(E.Ruta)];
    if Padre = 'project' then
      Admitido := MatchStr(E.Nombre, ELEMENTOS_DE_PROJECT)
    else if Padre = 'target' then
      Admitido := MatchStr(E.Nombre, ELEMENTOS_DE_TARGET);
    if Admitido then
      Continue;
    if MatchStr(E.Nombre, DANGER_TASKS) then
      Exit(MsgFmt(SF_CFG_HAZARD_TASK_FMT, [E.Nombre]));
    // ...lo que pone un valor mientras el build corre, con su porque
    if ((Padre = 'target') and (E.Nombre = 'propertygroup')) or
       ((E.Nombre = 'output') and MatchStr(Padre, ELEMENTOS_DE_TARGET)) then
      Exit(MsgFmt(SF_CFG_HAZARD_VALOR_EN_TARGET_FMT, [IfThen(E.Nombre = 'output', '<Output>', '<PropertyGroup>')]));
    Exit(MsgFmt(SF_CFG_HAZARD_ELEMENTO_FMT, [E.Nombre, Padre]));
  end;
  if Mal <> '' then
    Exit(MsgFmt(SF_CFG_HAZARD_XML_FMT, [Mal]));
  // ...y SIN <Project> no se aprueba: lo que este recorrido no ve como elementos, msbuild puede verlo
  // (lo leyo en otra codificacion: un BOM UTF-16 con encoding="utf-8" y el cuerpo en UTF-8, medido -
  // msbuild corrio su InitialTargets - ronda 6 de la 1.35; el UTF-7 de la 5). Cierra la familia entera:
  // un fichero de proyecto siempre tiene su raiz <Project>
  if not HayRaiz then
    Result := MsgText(SF_CFG_HAZARD_SIN_RAIZ);
end;

function ValoresQueLeeElBuild(const AXml, APlatform, AConfig: string;
  const AExternas, AGlobales: TArray<string>): TArray<TValorDelProyecto>;
var
  Mal, Padre: string;
  V: TValorDelProyecto;
  Elementos: TArray<TElementoXml>;
  Veredictos: TArray<TVeredicto>;
  Expandidos, Dudosos: TArray<string>;
begin
  Result := nil;
  Elementos := ElementosDe(AXml, Mal);
  // lo que esta en un grupo que ESTE build no evalua no lo lee: se juzga la
  // compilacion pedida, no las demas (un keystore solo de Android64 tumbaba
  // un build Linux64, 21-oct-2026), decidido como msbuild sobre lo que los
  // grupos anteriores dejan puesto y no por el nombre de la clave (una
  // bandera plantada, una config hija: revisores, 21-oct-2026); de otro
  // build = su Condition o la de su grupo es FALSA, y lo que no se sabe se
  // juzga (una de mas es prudencia). Y cada valor expandido como msbuild lo
  // tiene donde lo lee (22-oct-2026), por EL recorrido
  Veredictos := VeredictosDeElementos(AXml, APlatform, AConfig, Elementos, AExternas, AGlobales,
    Expandidos, Dudosos);
  for var I := 0 to High(Elementos) do
  begin
    var E := Elementos[I];
    if (Length(E.Ruta) = 0) or MatchStr('projectextensions', E.Ruta) then
      Continue;
    Padre := E.Ruta[High(E.Ruta)];
    V.Elemento := E.Escrito;
    V.Expandido := Expandidos[I];
    V.Dudoso := Dudosos[I];
    if Padre = 'propertygroup' then
    begin
      if E.Tramo.Vacio or MatchText(E.Nombre, EVENTOS_DE_BUILD) or (Veredictos[I] = vNo) then
        Continue;
      V.Escrito := ValorDeTramo(AXml, E.Tramo).Trim;
      if V.Escrito <> '' then
        Result := Result + [V];
    end
    else if Padre = 'itemgroup' then
      // un Include es una LISTA para msbuild (a.pas;b.pas): quien lo juzga
      // lo parte (TrozosDeLista) ya expandido
      for var At in AtributosDeTramo(AXml, E.Tramo) do
        if SameText(At.Nombre, 'Include') then
        begin
          V.Escrito := ValorDeAtributo(AXml, At).Trim;
          if V.Escrito <> '' then
            Result := Result + [V];
        end;
  end;
end;

function CamposRemotosDeDespliegue(const AXml, APlatform, AConfig: string): TArray<TValorDelProyecto>;
begin
  Result := CamposDeItems(AXml, 'DeployFile', ['RemoteDir', 'RemoteName'], APlatform, AConfig);
end;

function EsNombreDeRecurso(const AValor: string): Boolean;
begin
  Result := AValor <> '';
  for var C in AValor do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      Exit(False);
end;

function EsFicheroDeRecurso(const AInclude: string): Boolean;
begin
  Result := AInclude <> '';
  for var C in AInclude do
    if (C = '"') or (C < ' ') then
      Exit(False);
end;

function RutaDeEstiloPropio(const ATrozo: string; out ARuta: string): Boolean;
var
  Estilo: string;
  Partes: TArray<string>;
begin
  ARuta := '';
  Estilo := ATrozo.Trim;
  // las comillas con que el IDE envuelve un nombre con espacios; dentro, ninguna mas
  if (Estilo.Length >= 2) and Estilo.StartsWith('"') and Estilo.EndsWith('"') then
    Estilo := Estilo.Substring(1, Estilo.Length - 2);
  Partes := Estilo.Split(['|']);
  Result := EsFicheroDeRecurso(Estilo) and (Length(Partes) = 3) and (Partes[0].Trim <> '') and
    SameText(Partes[1].Trim, 'VCLSTYLE') and (Partes[2].Trim <> '');
  if Result then
    ARuta := Partes[2].Trim;
end;

function EsExtensionDeSalida(const AValor: string): Boolean;
begin
  Result := (AValor <> '') and not AValor.Contains('..');
  for var C in AValor do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '.', '_', '-']) then
      Exit(False);
end;

function FicherosDeEstilosEscritos(const AEscrito: string): TArray<TTrozoEscrito>;

  // A..B sin la comilla que envuelve, escrita como entidad o tal cual
  procedure SinComillas(var A, B: Integer);
  begin
    for var Q in TArray<string>.Create('&quot;', '"') do
      if (B - A >= 2 * Length(Q)) and SameText(Copy(AEscrito, A, Length(Q)), Q) and
         SameText(Copy(AEscrito, B - Length(Q), Length(Q)), Q) then
      begin
        Inc(A, Length(Q));
        Dec(B, Length(Q));
        Exit;
      end;
  end;

var
  A, B: Integer;
  T: TTrozoEscrito;
  Ruta: string;
begin
  Result := [];
  // por EL troceador de lo escrito: el ';' de un &quot; no separa
  for var Tramo in TramosEscritos(AEscrito) do
  begin
    A := Tramo.Ini;
    B := Tramo.Fin;
    while (A < B) and (AEscrito[A] <= ' ') do
      Inc(A);
    while (B > A) and (AEscrito[B - 1] <= ' ') do
      Dec(B);
    SinComillas(A, B);
    // la forma, por EL juez de un estilo (RutaDeEstiloPropio); el fichero, tras el ultimo '|'
    var Barra := Copy(AEscrito, A, B - A).LastIndexOf('|');
    if (Barra >= 0) and RutaDeEstiloPropio(Copy(AEscrito, A, B - A).Replace('&quot;', '"'), Ruta) then
    begin
      T.Ini := A + Barra + 1;
      T.Fin := B;
      while (T.Ini < T.Fin) and (AEscrito[T.Ini] <= ' ') do
        Inc(T.Ini);
      Result := Result + [T];
    end;
  end;
end;

function CamposDeItems(const AXml, AItem: string; const ACampos: TArray<string>;
  const APlatform, AConfig: string): TArray<TValorDelProyecto>;
var
  Mal: string;
  V: TValorDelProyecto;
  Elementos: TArray<TElementoXml>;
  Grupos: TArray<TGrupoXml>;
  Busca: TBuscaBandera;

  // la Condition de su ItemGroup o de su item dice que es de OTRO build
  function DeOtroBuild(const E: TElementoXml): Boolean;
  begin
    Result := False;
    if APlatform = '' then
      Exit;
    for var G in Grupos do
      if (E.Tramo.Abre > G.Ini) and (E.Tramo.Cierra < G.Fin) and
         (EvaluaCondicion(G.Condicion, APlatform, AConfig, Busca) = vNo) then
        Exit(True);
    for var D in Elementos do
      if SameText(D.Nombre, AItem) and not D.Tramo.Vacio and
         (D.Tramo.Abre < E.Tramo.Abre) and (D.Tramo.Cierra > E.Tramo.Cierra) and
         (EvaluaCondicion(AtributoDeTramo(AXml, D.Tramo, D.Escrito, 'Condition'),
          APlatform, AConfig, Busca) = vNo) then
        Exit(True);
  end;

begin
  Result := nil;
  // fuera de Platform y Config (que EvaluaCondicion sabe), nada se sabe aqui
  Busca := function(const ANombre: string): TBanderaDelBuild
    begin
      Result.Valor := '';
      Result.Estado := eDesconocida;
    end;
  Elementos := ElementosDe(AXml, Mal);
  Grupos := GruposDe(AXml, 'ItemGroup');
  for var E in Elementos do
    if (Length(E.Ruta) > 0) and SameText(E.Ruta[High(E.Ruta)], AItem) and
       MatchText(E.Nombre, ACampos) and not E.Tramo.Vacio and
       not DeOtroBuild(E) then
    begin
      V := Default(TValorDelProyecto);
      V.Elemento := E.Escrito;
      V.Escrito := ValorDeTramo(AXml, E.Tramo).Trim;
      if V.Escrito <> '' then
        Result := Result + [V];
    end;
end;

function HazardScan(const AXml, AProjectFile: string; ADepth: Integer;
  const AEventos: TArray<string>; const ACarpetaDelBuild, ANombreRaiz: string): string; forward;

function DprojBuildHazard(const AXml, AProjectPath: string;
  AIgnoreBuildEvents: Boolean): string;
begin
  if AIgnoreBuildEvents then
    Result := DprojBuildHazard(AXml, AProjectPath, TArray<string>(nil))
  else
    Result := DprojBuildHazard(AXml, AProjectPath, EVENTOS_DE_BUILD);
end;

function DprojBuildHazard(const AXml, AProjectPath: string;
  const AEventos: TArray<string>): string;
begin
  Result := HazardScan(AXml, AProjectPath, 0, AEventos, ExtractFileDir(AProjectPath), TPath.GetFileNameWithoutExtension(AProjectPath));
end;

{ EL recorrido de los targets del IDE: bin\CodeGear.Delphi.Targets de
  ARaizDelIde y lo que importa de la instalacion ($(BDS)\...; una macro del
  usuario -sus opciones, sus perfiles- no se sigue), cada fichero una vez y
  hasta cuatro niveles; AVisita recibe el texto de cada uno, el de fuera antes
  que sus importados. False: algo no se pudo leer, y entonces no se sabe. Era
  el Recorre de EventosQueEjecutaElIde; desde que tambien se pregunta si un
  target existe (TargetDelIde, K2 de la 1.30.1), uno para los dos. AEntradas: otros
  ficheros de la instalacion por los que empezar ($(BDS)\..., como un <Import> suyo):
  los de despliegue que importa un .deployproj (NombresQueLleganAUnaOrden, W37). }
function RecorreTargetsDelIde(const ARaizDelIde: string; const AVisita: TProc<string>;
  const AEntradas: TArray<string> = nil): Boolean;
var
  Leidos: TArray<string>;

  function Recorre(const AFichero: string; AProfundidad: Integer): Boolean;
  var
    Xml: string;
  begin
    Result := True;
    if RutaEnLista(AFichero, Leidos) then
      Exit;
    if AProfundidad > 4 then
      Exit(False);
    Leidos := Leidos + [AFichero];
    // un Import de la instalacion que no existe no trae nada: msbuild lo salta si su Condition
    // pregunta Exists, y si no, el build falla antes de correr nada (MSB4019). Leerlo como ilegible
    // negaba el build (BUILD-095; revisor de correccion de la ronda 5 de la 1.35)
    if not FileExists(AFichero) then
      Exit;
    try
      Xml := LeeTexto(AFichero, [ltIde]);
    except
      Exit(False);
    end;
    AVisita(Xml);
    for var Ap in AperturasDe(TextoDeBusqueda(Xml), 'Import') do
      for var A in AtributosDeApertura(Xml, Ap.Abre, Ap.Cierra) do
      begin
        var Ruta := ValorDeAtributo(Xml, A).Trim;
        if SameText(A.Nombre, 'Project') and EsRutaDeLaInstalacion(Ruta) and
           not Recorre(RutaDeLaInstalacion(ARaizDelIde, Ruta), AProfundidad + 1) then
          Exit(False);
      end;
  end;

begin
  Leidos := [];
  // (los de un proyecto Delphi SI tienen que estar: sin ellos no se sabe nada, y se dice)
  Result := (ARaizDelIde <> '') and
    FileExists(TPath.Combine(BinDelIde(ARaizDelIde), 'CodeGear.Delphi.Targets')) and
    Recorre(TPath.Combine(BinDelIde(ARaizDelIde), 'CodeGear.Delphi.Targets'), 0);
  // ...y las entradas que pide quien llama, resueltas como un <Import> de la instalacion
  for var E in AEntradas do
    if Result and EsRutaDeLaInstalacion(E.Trim) then
      Result := Recorre(RutaDeLaInstalacion(ARaizDelIde, E), 0);
end;

function EventosQueEjecutaElIde(const ARaizDelIde: string): TArray<string>;
var
  Ejecutados: TArray<string>;
begin
  Ejecutados := [];
  // los Exec de cada fichero del recorrido
  if not RecorreTargetsDelIde(ARaizDelIde,
    procedure(AXml: string)
    begin
      // por EL analisis: lo comentado no lo ejecuta msbuild
      for var T in TramosDeEtiqueta(AXml, 'Exec', True) do
        for var A in AtributosDeTramo(AXml, T) do
          if SameText(A.Nombre, 'Command') then
            for var E in EVENTOS_DE_BUILD do
              if SameText(ValorDeAtributo(AXml, A).Trim, '$(' + E + ')') and not MatchText(E, Ejecutados) then
                Ejecutados := Ejecutados + [E];
    end) then
    Exit(EventosDeBuild);
  Result := Ejecutados;
end;

function TargetDelIde(const ARaizDelIde, ANombre: string): Boolean;
var
  Buscado: string;
  Esta: Boolean;
begin
  Buscado := ANombre.Trim;
  Esta := False;
  // declarado es declarado: si un importado no se pudo leer pero ya salio,
  // msbuild lo encuentra igual
  RecorreTargetsDelIde(ARaizDelIde,
    procedure(AXml: string)
    begin
      if not Esta then
        for var T in TramosDeEtiqueta(AXml, 'Target', True) do
          if SameText(AtributoDeTramo(AXml, T, 'Target', 'Name').Trim, Buscado) then
            Esta := True;
    end);
  Result := (Buscado <> '') and Esta;
end;

function LaNombranLosTargetsDelIde(const ARaizDelIde, ANombre: string): Boolean;
var
  Esta: Boolean;
begin
  Esta := False;
  // ...y los que llegan por una macro que el recorrido no sigue: $(Profiles), y el despliegue desde el .deployproj
  Result := not RecorreTargetsDelIde(ARaizDelIde,
    procedure(AXml: string)
    begin
      Esta := Esta or ContainsText(AXml, ANombre);
    end, ['$(BDS)\bin\CodeGear.Profiles.Targets', '$(BDS)\bin\CodeGear.Deployment.Targets']) or Esta;
end;

{ El nombre de msbuild que empieza en ATexto[AIndice] - una letra o "_", y letras,
  digitos, "_" o "-" (los de EsNombreDeMacro), sin el "-" de una transformacion "->" -;
  AIndice queda tras el. '' si ahi no empieza uno (una funcion de propiedad, $([...])). }
function NombreDeMsbuildEn(const ATexto: string; var AIndice: Integer): string;
var
  Ini: Integer;
begin
  Ini := AIndice;
  if (AIndice > Length(ATexto)) or not CharInSet(ATexto[AIndice], ['A'..'Z', 'a'..'z', '_']) then
    Exit('');
  while (AIndice <= Length(ATexto)) and CharInSet(ATexto[AIndice], ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) and
        not ((ATexto[AIndice] = '-') and (AIndice < Length(ATexto)) and (ATexto[AIndice + 1] = '>')) do
    Inc(AIndice);
  Result := Copy(ATexto, Ini, AIndice - Ini);
end;

function NombresDeUnaOrden(const AOrden: string): TArray<TNombreEnOrden>;
var
  I, J, Prof, Trozo: Integer;
  Comillas, Visto: Boolean;
  C: Char;
  Nombre: string;
  N: TNombreEnOrden;
begin
  Result := [];
  Prof := 0;
  Trozo := 0;
  Comillas := False;
  Visto := False;
  I := 1;
  while I <= Length(AOrden) do
  begin
    C := AOrden[I];
    if CharInSet(C, ['$', '@', '%']) and (I < Length(AOrden)) and (AOrden[I + 1] = '(') then
    begin
      // una referencia: su parentesis no separa ni abre comillas hasta cerrarse
      Visto := True;
      Inc(Prof);
      J := I + 2;
      Nombre := NombreDeMsbuildEn(AOrden, J);
      // un %(Meta) sin item no nombra ninguno: el lote es de la tarea
      if (Nombre <> '') and ((C <> '%') or ((J <= Length(AOrden)) and (AOrden[J] = '.'))) then
      begin
        N.Nombre := IfThen(C = '$', 'p:', 'i:') + LowerCase(Nombre);
        N.Escrito := Nombre;
        if Trozo = 0 then
          N.Posicion := poPrograma
        else if Comillas then
          N.Posicion := poEntreComillas
        else
          N.Posicion := poSuelta;
        Result := Result + [N];
      end;
      Inc(I, 2);
      Continue;
    end;
    if Prof > 0 then
    begin
      if C = '(' then
        Inc(Prof)
      else if C = ')' then
        Dec(Prof);
    end
    else if C = '"' then
      Comillas := not Comillas
    else if (C <= ' ') and not Comillas then
    begin
      if Visto then
        Inc(Trozo);
      Visto := False;
      Inc(I);
      Continue;
    end;
    Visto := True;
    Inc(I);
  end;
end;

{ ...los nombres sin su posicion: lo que referencia un texto cualquiera (una
  definicion, el valor de un atributo), por la misma gramatica }
function NombresDe(const ATexto: string): TArray<string>;
begin
  Result := [];
  for var N in NombresDeUnaOrden(ATexto) do
    Result := Result + [N.Nombre];
end;

{ El ')' que cierra la referencia cuyo '(' esta en ATexto[AAbre]: cuenta los parentesis y salta
  lo que va entre comillas simples (la expresion de una transformacion); 0 si no se cierra. }
function CierreDeReferencia(const ATexto: string; AAbre: Integer): Integer;
var
  Nivel: Integer;
  Comilla: Boolean;
begin
  Nivel := 0;
  Comilla := False;
  for var I := AAbre to Length(ATexto) do
    if ATexto[I] = '''' then
      Comilla := not Comilla
    else if not Comilla then
    begin
      if ATexto[I] = '(' then
        Inc(Nivel)
      else if ATexto[I] = ')' then
      begin
        Dec(Nivel);
        if Nivel = 0 then
          Exit(I);
      end;
    end;
  Result := 0;
end;

{ Las rutas de una lista de msbuild: separadas por ';' fuera de una referencia y de sus comillas }
function RutasDeUnaLista(const AValor: string): TArray<string>;
var
  Nivel, Ini: Integer;
  Comilla: Boolean;
begin
  Result := [];
  Nivel := 0;
  Comilla := False;
  Ini := 1;
  for var I := 1 to Length(AValor) do
    if AValor[I] = '''' then
      Comilla := not Comilla
    else if not Comilla then
    begin
      if AValor[I] = '(' then
        Inc(Nivel)
      else if AValor[I] = ')' then
        Dec(Nivel)
      else if (AValor[I] = ';') and (Nivel <= 0) then
      begin
        Result := Result + [Copy(AValor, Ini, I - Ini)];
        Ini := I + 1;
      end;
    end;
  Result := Result + [Copy(AValor, Ini, MaxInt)];
end;

{ LA gramatica de una ruta que componen los targets (W40): los nombres que lleva y donde cae cada
  uno - al PRINCIPIO de una ruta de la lista es la ruta entera; detras de otro componente, un trozo
  de su nombre -. Una transformacion @(X->'expr') es su expresion, con los metadatos de X: los de
  ruta (%(RootDir), %(Directory)...) dan el Include de X; los del nombre (%(Filename),
  %(Extension)) no llevan carpeta y no dan nada; los demas, el metadato del proyecto ('m:x.meta').
  Lo de dentro de una funcion de propiedad, en el sitio de la funcion. AItem: el item de la
  transformacion que se esta componiendo. }
function NombresEnUnaRuta(const AValor: string; const AItem: string = ''): TArray<TNombreEnRuta>;
const
  { Los metadatos bien conocidos de msbuild que son una RUTA del item (su Include): el resto de
    los bien conocidos sale de su nombre o es una fecha, y no lleva carpeta. Gramatica de msbuild
    (documentada; no se le puede preguntar), UNA, aqui. }
  METADATOS_DE_RUTA: array [0 .. 7] of string = ('fullpath', 'rootdir', 'directory', 'relativedir',
    'identity', 'recursivedir', 'definingprojectdirectory', 'definingprojectfullpath');
  METADATOS_DEL_NOMBRE: array [0 .. 6] of string = ('filename', 'extension', 'modifiedtime',
    'createdtime', 'accessedtime', 'definingprojectname', 'definingprojectextension');
var
  Lista: TArray<TNombreEnRuta>;

  procedure Pon(const ANombre: string; APos: TPosicionEnRuta);
  var
    N: TNombreEnRuta;
  begin
    N.Nombre := LowerCase(ANombre);
    N.Posicion := APos;
    Lista := Lista + [N];
  end;

  procedure Metadato(const AElItem, AMeta: string; APos: TPosicionEnRuta);
  begin
    // un %(Meta) sin item fuera de una transformacion: el lote es de la tarea, no nombra uno
    if (AElItem = '') or (AMeta = '') then
      Exit;
    if MatchText(AMeta, METADATOS_DE_RUTA) then
      Pon('i:' + AElItem, APos)
    else if not MatchText(AMeta, METADATOS_DEL_NOMBRE) then
      Pon('m:' + AElItem + '.' + AMeta, APos);
  end;

begin
  Lista := [];
  for var Ruta in RutasDeUnaLista(AValor) do
  begin
    var R := Ruta.Trim;
    var I := 1;
    while I <= Length(R) do
    begin
      if CharInSet(R[I], ['$', '@', '%']) and (I < Length(R)) and (R[I + 1] = '(') then
      begin
        var Fin := CierreDeReferencia(R, I + 1);
        if Fin = 0 then
          Fin := Length(R) + 1;
        var Dentro := Copy(R, I + 2, Fin - I - 2);
        var Sitio := prTrozo;
        if I = 1 then
          Sitio := prEntera;
        var J := 1;
        var Nombre := NombreDeMsbuildEn(Dentro, J);
        if R[I] = '$' then
        begin
          if Nombre = '' then
          begin
            // una funcion de propiedad: lo que nombra dentro, en su sitio
            for var N in NombresEnUnaRuta(Dentro, AItem) do
              Pon(N.Nombre, Sitio);
          end
          else
            Pon('p:' + Nombre, Sitio);
        end
        else if (R[I] = '@') and (Nombre <> '') then
        begin
          var Resto := Copy(Dentro, J, MaxInt).Trim;
          if StartsStr('->', Resto) then
          begin
            // una transformacion: la ruta es su expresion, con los metadatos de ESE item
            var Q1 := Resto.IndexOf('''');
            var Q2 := Resto.LastIndexOf('''');
            var Expr := '';
            if (Q1 >= 0) and (Q2 > Q1) then
              Expr := Resto.Substring(Q1 + 1, Q2 - Q1 - 1);
            for var N in NombresEnUnaRuta(Expr, Nombre) do
              if Sitio = prEntera then
                Pon(N.Nombre, N.Posicion)
              else
                Pon(N.Nombre, prTrozo);
          end
          else
            Pon('i:' + Nombre, Sitio);
        end
        else if (R[I] = '%') and (Nombre <> '') then
        begin
          if (J <= Length(Dentro)) and (Dentro[J] = '.') then
          begin
            var K := J + 1;
            Metadato(Nombre, NombreDeMsbuildEn(Dentro, K), Sitio);
          end
          else
            Metadato(AItem, Nombre, Sitio);
        end;
        I := Fin + 1;
        Continue;
      end;
      Inc(I);
    end;
  end;
  Result := Lista;
end;

{ LA gramatica de los parametros que ESCRIBEN o BORRAN una ruta en una tarea de los targets (W40):
  el juez seria el codigo de cada tarea, al que no se puede preguntar. Las de msbuild por su
  contrato (Delete y Touch Files, RemoveDir y MakeDir Directories, WriteLinesToFile File), el
  destino de una copia y las salidas de las tareas del IDE (lo que empieza o acaba en Output,
  ResFiles, CmdsFilename, MapFileName, StampFileName). No: el Outputs de un <Target> (la
  declaracion de su build incremental) ni OutputExt (un trozo del nombre: BUILD-092). }
function EsRutaQueEscribe(const ATarea, AAtributo: string): Boolean;
begin
  Result :=
    (SameText(AAtributo, 'Files') and MatchStr(ATarea, ['delete', 'touch'])) or
    (SameText(AAtributo, 'Directories') and MatchStr(ATarea, ['removedir', 'makedir'])) or
    (SameText(AAtributo, 'File') and StartsStr('writelinestofile', ATarea)) or
    // (y las que la auditoria de cobertura de la ronda 5 encontro fuera: las salidas de PAClient -
    // DestOutputPath, SourceOutputPath, MergedManifestFile, PackagedResFile -, la carpeta donde se
    // extraen los .aar y el ListFile de tdump; su TaskMetadata las describe como salidas)
    MatchText(AAtributo, ['DestinationFiles', 'DestinationFolder', 'ResFiles', 'CmdsFilename',
      'MapFileName', 'StampFileName', 'MergedManifestFile', 'PackagedResFile', 'AndroidLibsDir',
      'ListFile', 'DestOutputPath', 'SourceOutputPath']) or
    ((ATarea <> 'target') and (StartsStr('Output', AAtributo) or EndsStr('Output', AAtributo) or
      EndsStr('OutputARM', AAtributo)) and not MatchStr(AAtributo, ['OutputExt', 'Outputs']));
end;

type
  { Lo que dice EL JUEZ de una opcion de una tarea del IDE: su TaskMetadata, un XML que la tarea lleva
    embebido en UTF-8 en su ensamblado (el de DCC en Borland.Build.Tasks.Delphi.dll, el de BRCC32 en
    .Shared.dll: los nombra el <UsingTask> de los targets). Revisor del juez de la ronda 6 de la 1.35
    (David: "hemos estado en muchas versiones yendo a pelo"): lo que DCC y BRCC32 pasan TAL CUAL era una
    lista a mano de cuatro nombres y lo demas iba como "entre comillas"; medido, 110 opciones van sin
    ellas, y dcc escribio fuera de la jaula y brcc32 leyo de fuera de toda raiz }
  TOpcionDelJuez = record
    Nombre: string;               // el de la opcion: el del atributo de la tarea
    Citada: Boolean;              // <RequiresQuotes>: la tarea la pone entre sus comillas
    EsLista: Boolean;             // <Argument Type="valuelist">: solo admite sus <Value>
    Valores: TArray<string>;
    Plataformas: TArray<string>;  // donde llega a la linea (las suyas, o las de su grupo o su tarea); [] todas
  end;

{ Las opciones del <TaskMetadata Name=ATarea> que lleva ADll; False si no se puede leer o no lo trae (quien
  pregunta no sabe que compone la tarea, y la puerta lo niega). El XML, por sus bytes: de su
  <TaskMetadata Name="..."> a su </TaskMetadata> (leerlo como el recurso del manifiesto, por su nombre, es
  de la 1.36: plan-1-36 A21); sus elementos, por EL lector (ElementosDe). Tolera lo que el fichero trae:
  Type y type, RequiresQuotes y la errata RequireQuotes, opciones dentro de opciones y <Platform> en la
  opcion, en su grupo o en la tarea (la opcion sin las suyas tiene las del antepasado mas cercano). }
function OpcionesDelJuez(const ADll, ATarea: string; out AOpciones: TArray<TOpcionDelJuez>): Boolean;
var
  B: TBytes;
begin
  AOpciones := [];
  Result := False;
  // (por LA puerta de leer, la de la instalacion del IDE, como sus targets)
  try
    B := LeeBytes(ADll, [ltIde]);
  except
    Exit;
  end;
  // por EL buscador de bytes de la casa, sin distinguir mayusculas ASCII: el nombre de la tarea no las
  // distingue para msbuild (TaskName="DCC" y Name="dcc"; revisor del paisaje A de la ronda 7: con un
  // Name="DCC" de otro update el juez saldria ilegible y se negarian TODOS los builds)
  var Cierre := TEncoding.UTF8.GetBytes('</taskmetadata>');
  var Ini := BuscaBytes(B, TEncoding.UTF8.GetBytes('<taskmetadata name="' + LowerCase(ATarea) + '"'), 0, Length(B));
  if Ini < 0 then
    Exit;
  var Fin := BuscaBytes(B, Cierre, Ini, Length(B));
  if Fin < 0 then
    Exit;
  var Xml := TEncoding.UTF8.GetString(B, Ini, Fin + Length(Cierre) - Ini);
  // un XML que el lector no lee entero tampoco vale: las opciones de detras del corte irian como citadas
  // (revisor del diff de la ronda 7; hoy medido que se lee entero)
  var Mal: string;
  var Els := ElementosDe(Xml, Mal);
  if Mal <> '' then
    Exit;
  // por elemento: la opcion que lo contiene (-1 ninguna) y sus <Platform>; por opcion, su elemento y los
  // de sus antepasados (el ultimo visto a cada profundidad, como en ElementosDe)
  var Ultimo: TArray<Integer> := [];
  var OpcionDe: TArray<Integer>;
  var PlatsDe: TArray<TArray<string>>;
  SetLength(OpcionDe, Length(Els));
  SetLength(PlatsDe, Length(Els));
  var Linaje: TArray<TArray<Integer>> := [];
  for var K := 0 to High(Els) do
  begin
    var Prof := Length(Els[K].Ruta);
    if Length(Ultimo) <= Prof then
      SetLength(Ultimo, Prof + 1);
    Ultimo[Prof] := K;
    var Padre := -1;
    OpcionDe[K] := -1;
    if Prof > 0 then
    begin
      Padre := Ultimo[Prof - 1];
      OpcionDe[K] := OpcionDe[Padre];
    end;
    var N := Els[K].Nombre;
    if N = 'option' then
    begin
      var O := Default(TOpcionDelJuez);
      for var A in AtributosDeTramo(Xml, Els[K].Tramo) do
        if SameText(A.Nombre, 'Name') then
          O.Nombre := ValorDeAtributo(Xml, A).Trim;
      AOpciones := AOpciones + [O];
      OpcionDe[K] := High(AOpciones);
      Linaje := Linaje + [Copy(Ultimo, 0, Prof + 1)];
    end
    else if (N = 'platform') and (Padre >= 0) then
      PlatsDe[Padre] := PlatsDe[Padre] + [ValorDeTramo(Xml, Els[K].Tramo).Trim]
    else if OpcionDe[K] >= 0 then
    begin
      if MatchStr(N, ['requiresquotes', 'requirequotes']) and
         EsVerdadDeMsbuild(ValorDeTramo(Xml, Els[K].Tramo).Trim) then
        AOpciones[OpcionDe[K]].Citada := True
      else if N = 'argument' then
      begin
        for var A in AtributosDeTramo(Xml, Els[K].Tramo) do
          if SameText(A.Nombre, 'Type') and SameText(ValorDeAtributo(Xml, A).Trim, 'valuelist') then
            AOpciones[OpcionDe[K]].EsLista := True;
      end
      else if (N = 'value') and (Padre >= 0) and (Els[Padre].Nombre = 'valuelist') then
        AOpciones[OpcionDe[K]].Valores := AOpciones[OpcionDe[K]].Valores +
          [ValorDeTramo(Xml, Els[K].Tramo).Trim];
    end;
  end;
  // las plataformas de cada opcion: las suyas, o las del antepasado mas cercano que las tenga
  for var I := 0 to High(AOpciones) do
    for var J := High(Linaje[I]) downto 0 do
      if Length(PlatsDe[Linaje[I][J]]) > 0 then
      begin
        AOpciones[I].Plataformas := PlatsDe[Linaje[I][J]];
        Break;
      end;
  Result := Length(AOpciones) > 0;
end;

function NombresQueLleganAUnaOrden(const ARaizDelIde: string; const AEntradas: TArray<string>;
  const APlataforma: string; out ALeidos: Boolean): TOrdenesDelIde;
var
  Xmls: TArray<string>;
  Posiciones: TDictionary<string, TPosicionEnOrden>;
  Lineas, Aristas: TDictionary<string, TArray<string>>;
  Fijas: TDictionary<string, string>; // nombre -> 'Nombre=valor', o '' si no es una constante
  Cambio: Boolean;
  Arcos: TArray<TArcoDeEscritura>;    // W40: lo que llega a una escritura, con sus Condition
  Definidas: TArray<string>;          // las propiedades que definen los targets ('p:nombre')
  Ensamblados: TArray<string>;        // 'tarea=ruta del ensamblado', por su <UsingTask>
  JuecesTarea: TArray<string>;        // las tareas cuyo juez ya se leyo...
  JuecesOpciones: TArray<TArray<TOpcionDelJuez>>; // ...y lo que dice
  JuezIlegible: Boolean;              // el de una tarea que compone su linea no se pudo leer

  // lo que dice el juez de la tarea ATarea (en minusculas: dcc, brcc32) de su atributo AAtributo; el
  // juez, una vez por tarea, del ensamblado que nombra su <UsingTask>. Sin el, JuezIlegible: no se sabe
  // que compone la tarea, y la puerta lo niega
  function OpcionDe(const ATarea, AAtributo: string; out AOpcion: TOpcionDelJuez): Boolean;
  begin
    Result := False;
    var I := IndexStr(ATarea, JuecesTarea);
    if I < 0 then
    begin
      var Opciones: TArray<TOpcionDelJuez> := [];
      var Dll := '';
      for var E in Ensamblados do
        if SameText(Copy(E, 1, E.IndexOf('=')), ATarea) then
          Dll := E.Substring(E.IndexOf('=') + 1);
      if (Dll = '') or not OpcionesDelJuez(Dll, ATarea, Opciones) then
        JuezIlegible := True;
      JuecesTarea := JuecesTarea + [ATarea];
      JuecesOpciones := JuecesOpciones + [Opciones];
      I := High(JuecesTarea);
    end;
    for var O in JuecesOpciones[I] do
      if SameText(O.Nombre, AAtributo) then
      begin
        AOpcion := O;
        Exit(True);
      end;
  end;

  procedure Arco(const ADe: string; const ALleva: TArray<TNombreEnRuta>; const AConds: TArray<string>);
  var
    A: TArcoDeEscritura;
  begin
    if Length(ALleva) = 0 then
      Exit;
    A.De := ADe;
    A.Lleva := ALleva;
    A.Condiciones := AConds;
    Arcos := Arcos + [A];
  end;

  function AtributoDe(const AXml: string; const ATramo: TTramoXml; const ANombre: string): string;
  begin
    Result := '';
    for var A in AtributosDeTramo(AXml, ATramo) do
      if SameText(A.Nombre, ANombre) then
        Exit(ValorDeAtributo(AXml, A).Trim);
  end;

  procedure Sube(const AClave: string; APos: TPosicionEnOrden);
  var
    Antes: TPosicionEnOrden;
  begin
    if not Posiciones.TryGetValue(AClave, Antes) then
      Antes := poNinguna;
    if APos > Antes then
    begin
      Posiciones.AddOrSetValue(AClave, APos);
      Cambio := True;
    end;
  end;

  procedure Anade(ATabla: TDictionary<string, TArray<string>>; const AClave: string;
    const AValores: TArray<string>);
  var
    Hay: TArray<string>;
  begin
    if not ATabla.TryGetValue(AClave, Hay) then
      Hay := [];
    ATabla.AddOrSetValue(AClave, Hay + AValores);
  end;

begin
  Result := Default(TOrdenesDelIde);
  Arcos := [];
  Xmls := [];
  ALeidos := RecorreTargetsDelIde(ARaizDelIde,
    procedure(AXml: string)
    begin
      Xmls := Xmls + [AXml];
    end, AEntradas);
  // el ensamblado de cada tarea, por su <UsingTask> (de la instalacion: $(BDS)\...)
  Ensamblados := [];
  JuecesTarea := [];
  JuecesOpciones := [];
  JuezIlegible := False;
  for var Xml in Xmls do
    for var Ap in AperturasDe(TextoDeBusqueda(Xml), 'UsingTask') do
    begin
      var Tarea := '';
      var Dll := '';
      for var A in AtributosDeApertura(Xml, Ap.Abre, Ap.Cierra) do
        if SameText(A.Nombre, 'TaskName') then
          Tarea := LowerCase(ValorDeAtributo(Xml, A).Trim)
        else if SameText(A.Nombre, 'AssemblyFile') then
          Dll := RutaDeLaInstalacion(ARaizDelIde, ValorDeAtributo(Xml, A));
      if (Tarea <> '') and (Dll <> '') then
        Ensamblados := Ensamblados + [Tarea + '=' + Dll];
    end;
  Posiciones := TDictionary<string, TPosicionEnOrden>.Create;
  Lineas := TDictionary<string, TArray<string>>.Create;
  Aristas := TDictionary<string, TArray<string>>.Create;
  Fijas := TDictionary<string, string>.Create;
  try
    Cambio := False;
    for var Xml in Xmls do
    begin
      var Mal: string;
      var Els := ElementosDe(Xml, Mal);
      // el ultimo elemento visto a cada profundidad: el padre de uno es el de la suya menos uno
      var Ultimo: TArray<Integer> := [];
      for var K := 0 to High(Els) do
      begin
        var Prof := Length(Els[K].Ruta);
        if Length(Ultimo) <= Prof then
          SetLength(Ultimo, Prof + 1);
        Ultimo[Prof] := K;
        var Padre := '';
        if Prof > 0 then
          Padre := Els[K].Ruta[Prof - 1];
        var Atrs := AtributosDeTramo(Xml, Els[K].Tramo);
        if Els[K].Nombre = 'target' then
          Result.Targets := Result.Targets + [LowerCase(AtributoDe(Xml, Els[K].Tramo, 'Name'))];
        // las tareas que COMPONEN la linea de su programa con sus atributos y se juzgan por su juez: las
        // del compilador y de recursos, que corren en todo build (W44; las demas, plan-1-36 A16)
        var Compone := MatchStr(Els[K].Nombre, ['dcc', 'brcc32']);
        // las semillas: las ordenes y los programas de las tareas
        for var A in Atrs do
        begin
          var V := ValorDeAtributo(Xml, A);
          // el PROGRAMA de una tarea: el nombre que lo elige (ToolExe, ToolPath, ...Location,
          // ...Executable, ...ExePath, InstallPackages) y el PlatformTarget de DCC, que elige el
          // compilador (revisor del diff de la ronda 7, MEDIDO: DCC_PlatformTarget=Android64 en un build
          // Win64 corrio dccaarm64 y su --linker: ejecuto el .bat del agente; ningun proyecto real la
          // define). Detras de una Condition o fuera de su plataforma, igual: se juzga siempre
          var EsPrograma := SameText(A.Nombre, 'ToolExe') or SameText(A.Nombre, 'ToolPath') or
            EndsStr('Location', A.Nombre) or EndsStr('Executable', A.Nombre) or
            EndsStr('ExePath', A.Nombre) or SameText(A.Nombre, 'InstallPackages') or
            (Compone and SameText(A.Nombre, 'PlatformTarget'));
          // DCC, por su juez: lo que no llega a su linea en esta plataforma no llega a nada (su juez lo
          // dice, y medido: DCC_macOSMinimumVersion y DCC_ImageBase no salen en un Win64; asi
          // DCC_LinkerOptions, del enlazador de Android/Linux/iOS/macOS, ya no niega un Win64). Su
          // plataforma es la pedida: PlatformTarget es un programa (arriba) y Platform, una global. BRCC32
          // NO: pasa su CodePage tambien fuera de las suyas (MEDIDO, ronda 7: -i..\..\fuera en Android64
          // metio el secreto en el .res)
          var Juez := Default(TOpcionDelJuez);
          var EnJuez := Compone and OpcionDe(Els[K].Nombre, A.Nombre, Juez);
          if EnJuez and not EsPrograma and (Els[K].Nombre = 'dcc') and (APlataforma <> '') and
             (Length(Juez.Plataformas) > 0) and (IndexText(APlataforma, Juez.Plataformas) < 0) then
            Continue;
          if MatchStr(Els[K].Nombre, ['exec', 'usertask']) and SameText(A.Nombre, 'Command') then
          begin
            for var N in NombresDeUnaOrden(V.Trim) do
            begin
              Sube(N.Nombre, N.Posicion);
              // una lista de items sin comillas: sus nombres los dan el disco y las carpetas del
              // build; la orden corre si su Condition y la de su target pueden ser ciertas
              if StartsStr('i:', N.Nombre) and (N.Posicion = poSuelta) then
              begin
                var L := Default(TListaSuelta);
                L.Lista := N.Escrito;
                var Cond := AtributoDe(Xml, Els[K].Tramo, 'Condition');
                if Cond <> '' then
                  L.Condiciones := [Cond];
                for var D := Prof - 1 downto 0 do
                  if Els[K].Ruta[D] = 'target' then
                  begin
                    L.Target := AtributoDe(Xml, Els[Ultimo[D]].Tramo, 'Name');
                    Cond := AtributoDe(Xml, Els[Ultimo[D]].Tramo, 'Condition');
                    if Cond <> '' then
                      L.Condiciones := L.Condiciones + [Cond];
                    Break;
                  end;
                Result.Listas := Result.Listas + [L];
              end;
            end;
          end
          // ...Location como la escribe el IDE (JavaLocation, Aapt2Location): con mayusculas, porque el
          // permiso Android ACCESS_COARSE_LOCATION tambien acaba asi y no es un programa (lo nego todo
          // FMX para Android, medido por test_build_carpeta_1231)
          // ...e InstallPackages: lo que GetItCmd instala en el IDE aceptando su licencia, en todo
          // build que no lanza el IDE (BDSHost vacio en los del servidor, medido el 19-dic): el
          // proyecto elegiria que se descarga y corre en esta maquina
          // ...y las opciones LIBRES de una tarea (AdditionalSwitches, UserSuppliedOptions,
          // ResponseFilename): eligen lo que hace su programa (W44; OPCIONES_LIBRES las tenia a
          // mano y se dejaba GENTLB_UserSuppliedOptions)
          // ...y ...Executable y ...ExePath: el enlazador que lanza dcc (LinkerExecutable, en todo build de
          // Android64) y el strip de PAClient (StripExePath, en su Deploy) EJECUTARON el .bat del agente
          // (medido en la ronda 5; el inventario del TaskMetadata de las tareas del IDE - su descripcion,
          // "tool location", "executable file" - da esos y los ...Location, y nada mas)
          // ...y lo que ELIGE que pasos corren (DependsOnTargets, BeforeTargets, AfterTargets, el Targets
          // de un CallTarget o un MSBuild): un proyecto que lo redefine enciende targets del IDE que su
          // build no corre (auditoria de cobertura de la ronda 5; ninguno de 3.329 proyectos lo define)
          // ...y LinkerOptions, las opciones libres que dcc pasa al enlazador (--linker-option:): un
          // --Map=..\..\x ESCRIBIO fuera de la jaula en un build de Android64 (medido en la ronda 5); las
          // usan 4 proyectos de pruebas de Skia4Delphi (--version-script), que dejan de compilar aqui
          else if EsPrograma or
                  MatchText(A.Nombre, ['AdditionalSwitches', 'UserSuppliedOptions', 'ResponseFilename',
                    'AdditionalNotarizeOptions', 'LinkerOptions', 'DependsOnTargets', 'BeforeTargets',
                    'AfterTargets', 'Targets']) then
          begin
            for var N in NombresDe(V) do
              Sube(N, poPrograma);
          end
          // W44: la linea que COMPONEN con sus atributos las tareas del compilador y del de
          // recursos (DCC, BRCC32: su linea sale en el log del build). Lo que la tarea pasa TAL CUAL
          // (medido en esa linea: -DA B parte en dos y dcc compila B.dpr; -NS y -A igual) no lleva un
          // blanco; lo demas, ni una comilla ni un control, que cierran las suyas (-U"...",
          // --description:"..."). Que va tal cual y que entre comillas lo dice su juez (abajo)
          else if Compone and not SameText(A.Nombre, 'Condition') then
          begin
            // POR SU JUEZ (el TaskMetadata de la tarea; revisor del juez de la ronda 6, MEDIDO: era una
            // lista a mano de cuatro nombres y 110 opciones van sin comillas): entre sus comillas lo que
            // la tarea cita (RequiresQuotes); lo demas TAL CUAL, sin un blanco que abra otra opcion; y
            // una lista de valores, solo los suyos (uno que no lo es va tal cual: -$A8 --doc -NX...
            // escribio fuera). Lo que el juez no tiene es de la propia tarea (el fichero que compila, el
            // del proyecto, sus salidas: rutas con blancos en 1.037 proyectos reales): entre comillas
            var Donde := poCitadaPorLaTarea;
            if EnJuez and not Juez.Citada then
              Donde := poCrudaEnLaTarea;
            for var N in NombresDe(V) do
            begin
              Sube(N, Donde);
              if EnJuez and Juez.EsLista then
              begin
                var L := Default(TValoresDeUnaOrden);
                L.Nombre := N;
                L.Atributo := Els[K].Escrito + '.' + A.Nombre;
                L.Valores := Juez.Valores;
                Result.Valores := Result.Valores + [L];
              end;
            end;
          end
          // el alias, el almacen y las contrasenas que la tarea PAClient mete en --apppackage="...,alias,almacen,clave,
          // clave": una coma desplaza los campos, y con <AliasKey>a,..\..\x</AliasKey> java abrio un almacen
          // de fuera de la jaula (A7 de la 1.37, medido). Una de verdad con coma tampoco funciona: la corta ahi
          else if (Els[K].Nombre = 'paclient') and
                  MatchText(A.Nombre, ['AliasKey', 'KeyStorePass', 'AliasKeyPass', 'KeyStoreFile']) then
          begin
            for var N in NombresDe(V) do
              if SameText(A.Nombre, 'KeyStoreFile') then
                Sube(N, poRutaDePAClient) // una ruta: ' - ' o '&' dentro no molestan, van entre comillas
              else
                Sube(N, poCampoDePAClient);
          end
          else if SameText(A.Nombre, 'Properties') then
            // lo que un <MSBuild> le da a otro build: K llega con lo que le dan
            for var Par in V.Split([';']) do
              if Par.IndexOf('=') > 0 then
                Anade(Aristas, 'p:' + LowerCase(Par.Substring(0, Par.IndexOf('=')).Trim),
                  NombresDe(Par.Substring(Par.IndexOf('=') + 1)));
        end;
        // W40, las ESCRITURAS: las Condition de este elemento y de sus antepasados...
        var Conds: TArray<string> := [];
        for var D := 0 to Prof do
        begin
          var C := AtributoDe(Xml, Els[Ultimo[D]].Tramo, 'Condition');
          if C <> '' then
            Conds := Conds + [C];
        end;
        // ...las semillas: una tarea que escribe o borra esa ruta...
        for var A in Atrs do
          if EsRutaQueEscribe(Els[K].Nombre, A.Nombre) then
            Arco('', NombresEnUnaRuta(ValorDeAtributo(Xml, A)), Conds);
        // ...y lo que nombra un Exists('...') de la Condition de una orden: la orden lo crea si no existe
        // (el almacen de claves de keytool) o lo usa; se juzga como escritura (de mas es prudencia), por
        // EL lector de esos Exists (RutasDeExists; revisor del paisaje, ronda 5: estaba a mano)
        if Els[K].Nombre = 'exec' then
        begin
          var Cond := AtributoDe(Xml, Els[K].Tramo, 'Condition');
          for var T in RutasDeExists(Cond) do
            Arco('', NombresEnUnaRuta(Copy(Cond, T.Ini, T.Fin - T.Ini)), Conds);
        end;
        // ...y lo que lleva cada nombre a una ruta: su definicion, su Include, un metadato suyo, lo que
        // le da una tarea (un CreateItem su Include y sus metadatos, un CreateProperty su Value, otra
        // todo lo que se le dio) y lo que un <MSBuild> le da a otro build
        if Padre = 'propertygroup' then
          Arco('p:' + LowerCase(Els[K].Escrito), NombresEnUnaRuta(ValorDeTramo(Xml, Els[K].Tramo)), Conds)
        else if Padre = 'itemgroup' then
          Arco('i:' + LowerCase(Els[K].Escrito), NombresEnUnaRuta(AtributoDe(Xml, Els[K].Tramo, 'Include')), Conds)
        else if (Prof >= 2) and (Els[K].Ruta[Prof - 2] = 'itemgroup') then
          Arco('m:' + LowerCase(Els[Ultimo[Prof - 1]].Escrito) + '.' + LowerCase(Els[K].Escrito),
            NombresEnUnaRuta(ValorDeTramo(Xml, Els[K].Tramo)), Conds)
        else if (Els[K].Nombre = 'output') and (Prof > 0) then
        begin
          var Tarea := Els[Ultimo[Prof - 1]];
          var Da := '';
          if AtributoDe(Xml, Els[K].Tramo, 'PropertyName') <> '' then
            Da := 'p:' + LowerCase(AtributoDe(Xml, Els[K].Tramo, 'PropertyName'))
          else if AtributoDe(Xml, Els[K].Tramo, 'ItemName') <> '' then
            Da := 'i:' + LowerCase(AtributoDe(Xml, Els[K].Tramo, 'ItemName'));
          if (Da <> '') and (Tarea.Nombre = 'createitem') then
          begin
            Arco(Da, NombresEnUnaRuta(AtributoDe(Xml, Tarea.Tramo, 'Include')), Conds);
            for var Par in AtributoDe(Xml, Tarea.Tramo, 'AdditionalMetadata').Split([';']) do
              if Par.IndexOf('=') > 0 then
                Arco('m:' + Copy(Da, 3, MaxInt) + '.' + LowerCase(Par.Substring(0, Par.IndexOf('=')).Trim),
                  NombresEnUnaRuta(Par.Substring(Par.IndexOf('=') + 1)), Conds);
          end
          else if (Da <> '') and (Tarea.Nombre = 'createproperty') then
            Arco(Da, NombresEnUnaRuta(AtributoDe(Xml, Tarea.Tramo, 'Value')), Conds)
          else if Da <> '' then
            for var A in AtributosDeTramo(Xml, Tarea.Tramo) do
              if not SameText(A.Nombre, 'Condition') then
                Arco(Da, NombresEnUnaRuta(ValorDeAtributo(Xml, A)), Conds);
        end;
        for var A in Atrs do
          if SameText(A.Nombre, 'Properties') then
            for var Par in ValorDeAtributo(Xml, A).Split([';']) do
              if Par.IndexOf('=') > 0 then
                Arco('p:' + LowerCase(Par.Substring(0, Par.IndexOf('=')).Trim),
                  NombresEnUnaRuta(Par.Substring(Par.IndexOf('=') + 1)), Conds);
        // y lo que lleva a cada nombre
        if Padre = 'propertygroup' then
        begin
          var Valor := ValorDeTramo(Xml, Els[K].Tramo);
          var Clave := LowerCase(Els[K].Escrito);
          Anade(Lineas, 'p:' + Clave, [Valor]);
          // una constante: fijada UNA vez, sin Condition (ni la suya ni la de su grupo) y sin macros
          if Fijas.ContainsKey(Clave) or (AtributoDe(Xml, Els[K].Tramo, 'Condition') <> '') or
             (AtributoDe(Xml, Els[Ultimo[Prof - 1]].Tramo, 'Condition') <> '') or Valor.Contains('$(') or
             Valor.Contains('@(') or Valor.Contains('%(') then
            Fijas.AddOrSetValue(Clave, '')
          else
            Fijas.Add(Clave, Els[K].Escrito + '=' + Valor.Trim);
        end
        else if Padre = 'itemgroup' then
        begin
          for var A in Atrs do
            if not SameText(A.Nombre, 'Condition') then
              Anade(Aristas, 'i:' + LowerCase(Els[K].Escrito), NombresDe(ValorDeAtributo(Xml, A)));
        end
        else if (Prof >= 2) and (Els[K].Ruta[Prof - 2] = 'itemgroup') then
          // un metadato llega con su item
          Anade(Aristas, 'i:' + LowerCase(Els[Ultimo[Prof - 1]].Escrito),
            NombresDe(ValorDeTramo(Xml, Els[K].Tramo)))
        else if (Els[K].Nombre = 'output') and (Prof > 0) then
        begin
          // lo que da una tarea lleva todo lo que se le dio
          var Da := '';
          for var A in Atrs do
            if SameText(A.Nombre, 'PropertyName') then
              Da := 'p:' + LowerCase(ValorDeAtributo(Xml, A).Trim)
            else if SameText(A.Nombre, 'ItemName') then
              Da := 'i:' + LowerCase(ValorDeAtributo(Xml, A).Trim);
          if Da <> '' then
            for var A in AtributosDeTramo(Xml, Els[Ultimo[Prof - 1]].Tramo) do
              if not SameText(A.Nombre, 'Condition') then
                Anade(Aristas, Da, NombresDe(ValorDeAtributo(Xml, A)));
        end;
      end;
    end;
    // el cierre: cada nombre con una posicion se la da a lo que lo compone
    Cambio := True;
    while Cambio do
    begin
      Cambio := False;
      for var Par in Posiciones.ToArray do
      begin
        var Ts: TArray<string>;
        if Lineas.TryGetValue(Par.Key, Ts) then
          for var T in Ts do
            if Par.Value = poPrograma then
            begin
              // la definicion de un programa es su linea de ordenes
              for var N in NombresDeUnaOrden(T.Trim) do
                Sube(N.Nombre, N.Posicion);
            end
            else
              for var N in NombresDe(T) do
                Sube(N, Par.Value);
        if Aristas.TryGetValue(Par.Key, Ts) then
          for var N in Ts do
            Sube(N, Par.Value);
      end;
    end;
    // los eventos los vacia el build por global (EventArg): no los escribe nadie
    for var E in EventosDeBuild do
      Posiciones.Remove('p:' + LowerCase(E));
    // ...y Platform y Config las pone SIEMPRE la orden del build por /p: (las pedidas; Lsp.BuildRunner):
    // msbuild no hace caso a lo que el proyecto escriba para ellas, y todo .dproj del IDE escribe su
    // <Platform> por defecto. Llegan a un programa por el PlatformTarget de DCC ($(Platform))
    Posiciones.Remove('p:platform');
    Posiciones.Remove('p:config');
    for var Par in Posiciones do
    begin
      var N := Default(TNombreEnOrden);
      N.Nombre := Par.Key;
      N.Posicion := Par.Value;
      Result.Posiciones := Result.Posiciones + [N];
    end;
    for var F in Fijas.Values do
      if F <> '' then
        Result.Constantes := Result.Constantes + [F];
    // las que definen, constantes o no (Fijas tiene todas: lo que no es constante, con '')
    for var F in Fijas.Keys do
      Result.Definidas := Result.Definidas + ['p:' + F];
    Result.Escrituras := Arcos;
    // sin el juez de una tarea que compone su linea, no se sabe que le llega: como unos targets ilegibles
    if JuezIlegible then
      ALeidos := False;
  finally
    Posiciones.Free;
    Lineas.Free;
    Aristas.Free;
    Fijas.Free;
  end;
end;

{ Lo escrito en AValor fuera de sus $(...), cada una hasta su cierre (CierreDeReferencia); False si
  una $( no se cierra. Lo usan el juicio de un trozo de nombre y el de un valor que nunca esta vacio. }
function LiteralSinMacros(const AValor: string; out ALiteral: string): Boolean;
begin
  ALiteral := '';
  var I := 1;
  while I <= Length(AValor) do
    if (AValor[I] = '$') and (I < Length(AValor)) and (AValor[I + 1] = '(') then
    begin
      var Fin := CierreDeReferencia(AValor, I + 1);
      if Fin = 0 then
        Exit(False);
      I := Fin + 1;
    end
    else
    begin
      ALiteral := ALiteral + AValor[I];
      Inc(I);
    end;
  Result := True;
end;

function OrdenDelBuildDenegada(const ADprojPath, ARaizDelIde, APlataforma, AConfig: string;
  AAparte: Boolean): string;
type
  TDefinicion = record
    Clave, Escrito, Fichero, Valor: string;
    DeTarea: Boolean; // la da el <Output> de una tarea: no se sabe que vale
  end;
var
  Ficheros, Xmls, Entradas, Reservadas: TArray<string>;
  Defs: TArray<TDefinicion>;
  Pedidos: TArray<TDefinicion>; // los targets que nombra un <Target> del proyecto (Clave: el nombre)
  Leidos: Boolean;

  function Definicion(const AClave, AEscrito, AFichero, AValor: string; ADeTarea: Boolean): TDefinicion;
  begin
    Result.Clave := AClave;
    Result.Escrito := AEscrito;
    Result.Fichero := AFichero;
    Result.Valor := AValor;
    Result.DeTarea := ADeTarea;
  end;

  // lo que vale en este proyecto una reservada de msbuild (su carpeta, su nombre)
  function Reservada(const AClave: string; out ANombre, AValor: string): Boolean;
  begin
    for var R in Reservadas do
    begin
      var Igual := R.IndexOf('=');
      if (Igual > 0) and SameText('p:' + R.Substring(0, Igual), AClave) then
      begin
        ANombre := R.Substring(0, Igual);
        AValor := R.Substring(Igual + 1);
        Exit(True);
      end;
    end;
    Result := False;
  end;

  // como se deshace lo que niegan BUILD-093/094, segun de donde viene ADef (como BUILD-050): una
  // propiedad del .dproj, con delphi_config (que la alcanza en cualquier grupo); lo que sale de la
  // carpeta o el nombre del proyecto, renombrandolos; un item, un metadato, la salida de una tarea o lo
  // de otro fichero de la cadena, a mano. Decia remove-property para todo, y en esos caminos no habia
  // salida (revisor del diff de la 1.35, medido el 19-dic). AUnValor: BUILD-094 (un valor se puede
  // cambiar); BUILD-093, quitarla
  function ComoSeDeshace(const ADef: TDefinicion; AUnValor: Boolean): string;
  var
    NombreR, ValorR, Que: string;
  begin
    if Reservada(ADef.Clave, NombreR, ValorR) then
      Exit(SF_BUILD_DESHAZ_RESERVADA);
    Que := '';
    if ADef.DeTarea then
      Que := SF_BUILD_DESHAZ_ES_DE_TAREA
    else if ADef.Clave.StartsWith('m:') or (ADef.Clave.StartsWith('i:') and ADef.Escrito.Contains('.')) then
      Que := SF_BUILD_DESHAZ_ES_METADATO
    else if ADef.Clave.StartsWith('i:') then
      Que := SF_BUILD_DESHAZ_ES_ITEM
    else if not SameText(TPath.GetExtension(ADef.Fichero), '.dproj') then
      Que := SF_BUILD_DESHAZ_EN_OTRO_FICHERO;
    if Que <> '' then
      Exit(MsgFmt(SF_BUILD_DESHAZ_A_MANO_FMT, [ADef.Escrito, Que, ADef.Fichero]));
    if AUnValor then
      Result := MsgFmt(SF_BUILD_DESHAZ_CAMBIALA_FMT, [ADef.Escrito])
    else
      Result := MsgFmt(SF_BUILD_DESHAZ_QUITALA_FMT, [ADef.Escrito]);
  end;

  // cada $(...) de AValor encierra un nombre simple (EsNombreDeMacro), por EL recorrido de macros
  // (RecorreMacros: el nombre TAL CUAL hasta el primer ')'): una funcion de propiedad - $([..]),
  // $( [..]), $(X.Metodo()) - o un $( sin cerrar no se sabe que da (revisor del paisaje, ronda 5)
  function MacrosSimples(const AValor: string): Boolean;
  var
    Parado: Boolean;
  begin
    RecorreMacros(AValor,
      function(const ANombre: string; out AValorMacro: string): TAccionDeMacro
      begin
        if EsNombreDeMacro(ANombre) then
          Result := amDeja
        else
          Result := amPara;
      end, Parado);
    Result := not Parado;
  end;

  // por que ADef no puede ir en APos ('' si puede): lo que escribe y, por cada nombre que
  // usa, lo que el proyecto escribe para el o lo que vale si es una reservada. ACulpa: la
  // definicion donde esta lo que no puede ir.
  function Juzga(const ADef: TDefinicion; APos: TPosicionEnOrden; const AVistos: TArray<string>;
    out ACulpa: TDefinicion): string;
  begin
    ACulpa := ADef;
    if ADef.DeTarea or not MacrosSimples(ADef.Valor) then
      Exit(SF_BUILD_ORDEN_NO_JUZGABLE);
    // lo que ve el programa: los %XX descodificados, como los pasa msbuild (un %22 es una comilla;
    // medido en la ronda 5: compilaba entre las comillas de -U)
    var Visto := DesescapaDeMsbuild(ADef.Valor);
    if (APos in [poRutaDePAClient, poCampoDePAClient]) and Visto.Contains(',') then
      Exit(SF_BUILD_ORDEN_COMA);
    // cada posicion pide lo de las de abajo y algo mas: una comilla o un control, ninguna; un %, ni
    // entre comillas de cmd; lo que cmd lee como orden, ni suelto; un blanco, ni crudo en una tarea
    for var C in Visto do
      if (C < ' ') or (C = '"') or ((APos >= poEntreComillas) and (C = '%')) or
         ((APos >= poSuelta) and CharInSet(C, ['&', '|', '<', '>', '^'])) or
         ((APos = poCrudaEnLaTarea) and (C = ' ')) then
        case APos of
          poCitadaPorLaTarea: Exit(SF_BUILD_ORDEN_CITADA);
          poEntreComillas, poRutaDePAClient: Exit(SF_BUILD_ORDEN_ENTRE_COMILLAS);
          poCrudaEnLaTarea: Exit(SF_BUILD_ORDEN_CRUDA);
        else
          Exit(SF_BUILD_ORDEN_CARACTER_DE_CMD);
        end;
    // (suelta y lo de encima: cruda en una tarea pide lo de suelta, como dice su tipo; un nombre que
    // llega a un Exec sin comillas y a una tarea tal cual queda en cruda y perdia esto: revisor del
    // diff de la ronda 7)
    if APos >= poSuelta then
      // los trozos como los parte el programa (EL troceador, el de CommandLineToArgvW)
      for var Trozo in TrocearArgs(Visto) do
        if StartsStr('-', Trozo) or StartsStr('@', Trozo) then
          Exit(SF_BUILD_ORDEN_OPCION);
    Result := '';
    for var N in NombresDe(ADef.Valor) do
      if not MatchStr(N, AVistos) then
      begin
        for var D in Defs do
          if D.Clave = N then
          begin
            Result := Juzga(D, APos, AVistos + [N], ACulpa);
            if Result <> '' then
              Exit;
          end;
        var Nombre, Valor: string;
        if Reservada(N, Nombre, Valor) then
        begin
          Result := Juzga(Definicion(N, Nombre, TPath.GetFileName(ADprojPath), Valor, False),
            APos, AVistos + [N], ACulpa);
          if Result <> '' then
            Exit;
        end;
      end;
  end;

  // puede correr en este build: ninguna de sus Condition es falsa (EL evaluador; cada texto, una vez)
  function PuedeCorrer(const AConds: TArray<string>; ABusca: TBuscaBandera;
    ACache: TDictionary<string, TVeredicto>): Boolean;
  begin
    for var C in AConds do
    begin
      var V: TVeredicto;
      if not ACache.TryGetValue(C, V) then
      begin
        V := EvaluaCondicion(C, APlataforma, AConfig, ABusca);
        ACache.Add(C, V);
      end;
      if V = vNo then
        Exit(False);
    end;
    Result := True;
  end;

  function SubeEnRuta(ADic: TDictionary<string, TPosicionEnRuta>; const ANombre: string;
    APos: TPosicionEnRuta): Boolean;
  var
    Antes: TPosicionEnRuta;
  begin
    if not ADic.TryGetValue(ANombre, Antes) then
      Antes := prNinguna;
    Result := APos > Antes;
    if Result then
      ADic.AddOrSetValue(ANombre, APos);
  end;

  // un TROZO de un nombre: sin separadores, "..", ":" ni lo que Windows no admite en un nombre, y lo
  // que nombra del proyecto, igual; un item, un metadato o una funcion de propiedad, no se sabe
  function EsTrozoDeNombre(const AValor: string; ADeTarea: Boolean; const AVistos: TArray<string>): Boolean;
  begin
    if ADeTarea or AValor.Contains('@(') or AValor.Contains('%(') or not MacrosSimples(AValor) then
      Exit(False);
    // lo escrito, sin sus $(X)
    var Literal: string;
    if not LiteralSinMacros(AValor, Literal) then
      Exit(False);
    // lo que ve msbuild: los %XX descodificados (%2E%2E%5C es ..\)
    Literal := DesescapaDeMsbuild(Literal);
    if Literal.Contains('..') or (Literal.IndexOfAny(['\', '/', ':']) >= 0) then
      Exit(False);
    // ...y lo que Windows no admite en un nombre, por EL juez de la casa (Lsp.Rutas.NombraUnFichero)
    if (Literal <> '') and not NombraUnFichero(Literal, False) then
      Exit(False);
    for var N in NombresDe(AValor) do
      if not MatchStr(N, AVistos) then
        for var D in Defs do
          if (D.Clave = N) and not EsTrozoDeNombre(D.Valor, D.DeTarea, AVistos + [N]) then
            Exit(False);
    Result := True;
  end;

  // por que una ruta ENTERA que escribe el proyecto no puede ir donde los targets escriben o borran
  // ('' si puede): cada entrada, con los macros de una salida resueltos (ExpandOutputMacros), por la
  // puerta de escribir y lo protegido que contiene, como una salida de SalidaDenegada
  function EscrituraDenegadaDe(const ADef: TDefinicion): string;
  begin
    if ADef.DeTarea then
      Exit(SF_BUILD_ESCRITURA_NO_RESUELTA);
    var Dir := CarpetaDelDproj(ADprojPath);
    for var Entrada in RutasDeUnaLista(ADef.Valor) do
    begin
      var E := Entrada.Trim;
      if E = '' then
        Continue;
      var X := ExpandOutputMacros(E, Dir, TPath.GetFileNameWithoutExtension(ADprojPath), APlataforma, AConfig);
      // resuelta como una salida, por EL resolutor de una (ResuelveSalida: sin macros sin resolver, sin
      // %XX ni entidades ni '<'), y por la pregunta de un destino (DestinoDenegado, la de SalidaDenegada)
      var Ruta := ResuelveSalida(X, ADef.Valor, ADef.Valor, Dir);
      if Ruta = '' then
        Exit(SF_BUILD_ESCRITURA_NO_RESUELTA);
      Result := DestinoDenegado(Ruta);
      if Result <> '' then
        Exit;
    end;
    Result := '';
  end;

begin
  Result := '';
  Xmls := ProjectXmlChain(ADprojPath, Ficheros);
  // por donde empiezan los targets: los de un proyecto Delphi (RecorreTargetsDelIde) y cada <Import>
  // de la instalacion que nombre la cadena: el juez es ella (el .deployproj importa los de despliegue,
  // y un Deploy pasa otra vez por aqui con el manifiesto ya escrito)
  Entradas := [];
  Defs := [];
  Pedidos := [];
  // lo que escribe la cadena, sin mirar ninguna Condition: msbuild las evalua, no esta puerta (A1 de la
  // ronda 4 de la 1.35: una Condition escondia un grupo)
  for var I := 0 to High(Xmls) do
  begin
    var Xml := Xmls[I];
    var Fichero := TPath.GetFileName(Ficheros[I]);
    for var Ap in AperturasDe(TextoDeBusqueda(Xml), 'Import') do
      for var A in AtributosDeApertura(Xml, Ap.Abre, Ap.Cierra) do
        if SameText(A.Nombre, 'Project') and EsRutaDeLaInstalacion(ValorDeAtributo(Xml, A).Trim) then
          Entradas := Entradas + [ValorDeAtributo(Xml, A).Trim];
    var Mal: string;
    var Els := ElementosDe(Xml, Mal);
    var Ultimo: TArray<Integer> := [];
    for var K := 0 to High(Els) do
    begin
      var Prof := Length(Els[K].Ruta);
      if Length(Ultimo) <= Prof then
        SetLength(Ultimo, Prof + 1);
      Ultimo[Prof] := K;
      // lo de un ProjectExtensions no lo lee msbuild
      if (Prof = 0) or MatchStr('projectextensions', Els[K].Ruta) then
        Continue;
      var Padre := Els[K].Ruta[Prof - 1];
      var Atrs := AtributosDeTramo(Xml, Els[K].Tramo);
      // los targets que el proyecto hace correr (el DependsOnTargets de un <Target> suyo, el Targets de un
      // <CallTarget>, el ExecuteTargets de un <OnError>) o reemplaza (su Name), separados por ';' como los
      // lee msbuild
      for var A in Atrs do
        if ((Els[K].Nombre = 'target') and MatchText(A.Nombre, ['Name', 'DependsOnTargets'])) or
           ((Els[K].Nombre = 'calltarget') and SameText(A.Nombre, 'Targets')) or
           ((Els[K].Nombre = 'onerror') and SameText(A.Nombre, 'ExecuteTargets')) then
          for var T in ValorDeAtributo(Xml, A).Split([';']) do
            if T.Trim <> '' then
              Pedidos := Pedidos + [Definicion(LowerCase(DesescapaDeMsbuild(T.Trim)), Els[K].Escrito + '.' +
                A.Nombre, Fichero, T.Trim, False)];
      if Padre = 'propertygroup' then
        Defs := Defs + [Definicion('p:' + LowerCase(Els[K].Escrito), Els[K].Escrito, Fichero,
          ValorDeTramo(Xml, Els[K].Tramo), False)]
      else if Padre = 'itemgroup' then
      begin
        for var A in Atrs do
          if not SameText(A.Nombre, 'Condition') then
            Defs := Defs + [Definicion('i:' + LowerCase(Els[K].Escrito), Els[K].Escrito, Fichero,
              ValorDeAtributo(Xml, A), False)];
      end
      else if (Prof >= 2) and (Els[K].Ruta[Prof - 2] = 'itemgroup') then
      begin
        Defs := Defs + [Definicion('i:' + LowerCase(Els[Ultimo[Prof - 1]].Escrito),
          Els[Ultimo[Prof - 1]].Escrito + '.' + Els[K].Escrito, Fichero, ValorDeTramo(Xml, Els[K].Tramo), False)];
        // ...y con su clave de metadato, la de las rutas que componen los targets (W40)
        Defs := Defs + [Definicion('m:' + LowerCase(Els[Ultimo[Prof - 1]].Escrito) + '.' + LowerCase(Els[K].Escrito),
          Els[Ultimo[Prof - 1]].Escrito + '.' + Els[K].Escrito, Fichero, ValorDeTramo(Xml, Els[K].Tramo), False)];
      end
      else if Els[K].Nombre = 'output' then
        // lo que da una tarea de un target del proyecto (un <CallTarget>): no se sabe que vale
        for var A in Atrs do
          if SameText(A.Nombre, 'PropertyName') then
            Defs := Defs + [Definicion('p:' + LowerCase(ValorDeAtributo(Xml, A).Trim),
              ValorDeAtributo(Xml, A).Trim, Fichero, '', True)]
          else if SameText(A.Nombre, 'ItemName') then
            Defs := Defs + [Definicion('i:' + LowerCase(ValorDeAtributo(Xml, A).Trim),
              ValorDeAtributo(Xml, A).Trim, Fichero, '', True)];
    end;
  end;
  Reservadas := MacrosReservadasDeMsbuild(CarpetaDelDproj(ADprojPath),
    TPath.GetFileNameWithoutExtension(ADprojPath), '') + MacrosDelFicheroDelProyecto(ADprojPath);
  var Del := NombresQueLleganAUnaOrden(ARaizDelIde, Entradas, APlataforma, Leidos);
  if not Leidos then
    Exit(MsgFmt(SR_BUILD_TARGETS_ILEGIBLES_FMT, [ARaizDelIde]));
  // una orden que lleva sin comillas una lista de items, que esta puerta no compone (la javac del
  // servicio Android: la carpeta de salida, que puede poner el propio build con las carpetas del
  // workspace -82 reales con "&"-, y el nombre del proyecto). Corre si sus Condition pueden ser
  // ciertas en este build, por EL evaluador: lo que el proyecto define, dudoso (sin mirar su
  // Condition) salvo si siempre lo deja vacio; lo que fijan los targets, sabido; lo demas, vacio
  // como para msbuild, o no se sabe si lo trae el entorno
  var Constantes := Del.Constantes;
  var DefinidasEnTargets := Del.Definidas;
  var Proyecto := Defs;
  var Busca: TBuscaBandera :=
    function(const ANombre: string): TBanderaDelBuild
    begin
      Result.Valor := '';
      Result.Estado := eSabida;
      var Vaciada := False;
      // nunca vacia: lo que el proyecto escribe lleva siempre algo suyo fuera de sus $(X) y, si no se
      // aplica ninguno, el build la suple (la .hpp de un paquete que la declara, revisor de correccion
      // de la ronda 5: '$(DCC_HppOutput)'=='' no se sabia y se negaban once proyectos reales)
      // (una compilacion aparte las pone ELLA por /p:, y una global gana a lo que el proyecto escriba: llenas
      // siempre, y con un valor que no es del proyecto. Dudosa y nunca vacia: lo que dependa de que tengan algo
      // se juzga, como en un build que si las usa)
      if AAparte and (MatchText(ANombre, BUILD_OUTPUT_TAGS) or SameText(ANombre, PROPIEDAD_DE_OPCIONES_DE_MAS)) then
      begin
        Result.Valor := ANombre;
        Result.Estado := eNuncaVacia;
        Exit;
      end;
      var Llena := MatchText(ANombre, SALIDAS_QUE_SUPLE_EL_BUILD);
      for var D in Proyecto do
        if SameText(D.Clave, 'p:' + ANombre) then
        begin
          var Literal: string;
          if D.DeTarea or not LiteralSinMacros(D.Valor, Literal) or (Literal.Trim = '') then
            Llena := False;
          if D.DeTarea or (D.Valor.Trim <> '') then
          begin
            if Result.Estado = eSabida then
            begin
              Result.Valor := D.Valor;
              Result.Estado := eDudosa;
            end;
          end
          else
            Vaciada := True;
        end;
      if Result.Estado = eDudosa then
      begin
        if Llena then
          Result.Estado := eNuncaVacia;
        Exit;
      end;
      for var C in Constantes do
        if SameText(Copy(C, 1, C.IndexOf('=')), ANombre) then
        begin
          Result.Valor := C.Substring(C.IndexOf('=') + 1);
          // vaciada por el proyecto: gana el ultimo, y depende de donde este
          if Vaciada then
            Result.Estado := eDudosa;
          Exit;
        end;
      // lo que el build SUPLE cuando el proyecto no lo declara nunca esta vacio en un build suyo
      if MatchText(ANombre, SALIDAS_QUE_SUPLE_EL_BUILD) then
      begin
        Result.Valor := ANombre;
        Exit;
      end;
      // lo que definen los targets y no es constante no se sabe aqui (darlo por vacio abria en falso)
      if MatchText('p:' + ANombre, DefinidasEnTargets) then
        Result.Estado := eDesconocida
      // (el entorno, el que ve msbuild: EL lector, Lsp.Sandbox.VariableQueVeElBuild)
      else if not Vaciada and (VariableQueVeElBuild(ANombre) <> '') then
        Result.Estado := eDesconocida;
    end;
  for var L in Del.Listas do
  begin
    var Puede := True;
    for var C in L.Condiciones do
      if EvaluaCondicion(C, APlataforma, AConfig, Busca) = vNo then
        Puede := False;
    if Puede then
    begin
      // lo que la enciende desde el proyecto: los nombres de sus Condition que el proyecto define
      var Enciende := '';
      for var C in L.Condiciones do
        for var N in NombresDe(C) do
          for var D in Defs do
            if (D.Clave = N) and not ContainsText(Enciende, MsgFmt(SF_BUILD_NOMBRE_EN_FICHERO_FMT, [D.Escrito, D.Fichero])) then
            begin
              Enciende := Enciende + IfThen(Enciende <> '', ', ') +
                MsgFmt(SF_BUILD_NOMBRE_EN_FICHERO_FMT, [D.Escrito, D.Fichero]);
              Break;
            end;
      if Enciende <> '' then
        Enciende := MsgFmt(SF_BUILD_LISTA_LA_ENCIENDE_FMT, [Enciende]);
      Exit(MsgFmt(SR_BUILD_LISTA_SIN_COMILLAS_FMT, [L.Target, APlataforma, L.Lista, Enciende]));
    end;
  end;
  for var P in Del.Posiciones do
  begin
    var Culpa: TDefinicion;
    var Por: string;
    for var D in Defs do
      if D.Clave = P.Nombre then
      begin
        if P.Posicion = poPrograma then
          Exit(MsgFmt(SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT, [D.Escrito, D.Fichero, ComoSeDeshace(D, False)]));
        Por := Juzga(D, P.Posicion, [P.Nombre], Culpa);
        if Por <> '' then
          Exit(MsgFmt(SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, [Culpa.Escrito, Culpa.Fichero, Por, ComoSeDeshace(Culpa, True)]));
      end;
    // la carpeta y el nombre del .dproj, por lo que valen
    var Nombre, Valor: string;
    if Reservada(P.Nombre, Nombre, Valor) then
    begin
      var R := Definicion(P.Nombre, Nombre, TPath.GetFileName(ADprojPath), Valor, False);
      if P.Posicion = poPrograma then
        Exit(MsgFmt(SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, [R.Escrito, R.Fichero, SF_BUILD_ORDEN_PROGRAMA_DEL_PROYECTO,
          SF_BUILD_DESHAZ_RESERVADA]));
      Por := Juzga(R, P.Posicion, [P.Nombre], Culpa);
      if Por <> '' then
        Exit(MsgFmt(SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, [Culpa.Escrito, Culpa.Fichero, Por, ComoSeDeshace(Culpa, True)]));
    end;
  end;
  // una opcion de LISTA de valores de DCC o BRCC32 (su juez, el TaskMetadata de la tarea): lo que el
  // proyecto escribe para ella, uno de los suyos. Otro va TAL CUAL y SOLO a la linea (revisor del juez de
  // la ronda 6 de la 1.35, MEDIDO: -$A8 --doc -NX... escribio fuera de la jaula; y DCC_DebugInformation=
  // false, como lo escriben 82 proyectos reales de un IDE antiguo, deja 'false' en la linea de dcc64, que
  // lo compila como un fichero: F1026 false.dpr): por eso, fuera de su lista, solo un nombre suelto - un
  // fichero de la carpeta del proyecto -, por EL juicio de un trozo de nombre; una opcion ('-', '@') o una
  // ruta, no. Lo que esta puerta no resuelve ($(X), un item, lo que da una tarea), tampoco
  for var L in Del.Valores do
    for var D in Defs do
      if (D.Clave = L.Nombre) and (D.DeTarea or (D.Valor.Trim <> '')) then
      begin
        var V := D.Valor.Trim;
        if not D.DeTarea and not V.Contains('$(') and not V.Contains('@(') and not V.Contains('%(') then
        begin
          var Literal := DesescapaDeMsbuild(V);
          if (IndexText(Literal, L.Valores) >= 0) or
             ((Literal <> '') and not CharInSet(Literal[1], ['-', '@']) and EsTrozoDeNombre(V, False, [L.Nombre])) then
            Continue;
        end;
        Exit(MsgFmt(SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, [D.Escrito, D.Fichero,
          MsgFmt(SF_BUILD_ORDEN_FUERA_DE_SU_LISTA_FMT, [L.Atributo, string.Join(', ', L.Valores)]), ComoSeDeshace(D, True)]));
      end;
  // las ESCRITURAS de los targets (W40): lo que llega, en ESTE build, a una ruta que escriben o
  // borran - las semillas y los arcos cuya Condition puede ser cierta, por EL evaluador; el icono de
  // macOS es el ejemplo: su Delete corre solo en macOS y su CreateItem solo fuera, y sin mirarlas
  // se negaba el icono de todo proyecto -, y lo que el proyecto escribe para cada nombre (sin mirar
  // SU Condition): un TROZO de un nombre, por su forma (BUILD-098); una ruta ENTERA, por la puerta de
  // escribir (BUILD-097), salvo las salidas que juzga SalidaDenegada con su valor de este build
  var CacheCond := TDictionary<string, TVeredicto>.Create;
  var Activas := TDictionary<string, TPosicionEnRuta>.Create;
  try
    for var A in Del.Escrituras do
      if (A.De = '') and PuedeCorrer(A.Condiciones, Busca, CacheCond) then
        for var L in A.Lleva do
          SubeEnRuta(Activas, L.Nombre, L.Posicion);
    var Cambia := True;
    while Cambia do
    begin
      Cambia := False;
      for var A in Del.Escrituras do
      begin
        var Desde: TPosicionEnRuta;
        if (A.De <> '') and Activas.TryGetValue(A.De, Desde) and PuedeCorrer(A.Condiciones, Busca, CacheCond) then
          for var L in A.Lleva do
          begin
            // lo de detras de un trozo es trozo; lo de una ruta entera, segun su sitio
            var Nueva := prTrozo;
            if Desde = prEntera then
              Nueva := L.Posicion;
            if SubeEnRuta(Activas, L.Nombre, Nueva) then
              Cambia := True;
          end;
      end;
    end;
    for var Par in Activas do
    begin
      if (Par.Value = prEntera) and StartsStr('p:', Par.Key) and
         MatchText(Copy(Par.Key, 3, MaxInt), BUILD_OUTPUT_TAGS) then
        Continue;
      for var D in Defs do
        if D.Clave = Par.Key then
        begin
          if Par.Value = prTrozo then
          begin
            if not EsTrozoDeNombre(D.Valor, D.DeTarea, [Par.Key]) then
              Exit(MsgFmt(SR_BUILD_TROZO_DE_NOMBRE_FMT, [D.Escrito, D.Fichero, D.Valor]));
          end
          else
          begin
            var Por := EscrituraDenegadaDe(D);
            if Por <> '' then
              Exit(MsgFmt(SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT, [D.Escrito, D.Fichero, Por]));
          end;
        end;
    end;
  finally
    Activas.Free;
    CacheCond.Free;
  end;
  // un <Target> del proyecto no hace correr ni reemplaza uno del IDE: cuales corren es el build que se pidio
  // (ronda 5 de la 1.35, MEDIDO: un Clean con un target propio que corria CleanReadFiles borro lo que listaba
  // el .filelist.txt, fuera de las raices; lo que un target del IDE lee de un fichero no lo ve esta puerta).
  // El juez, los targets del IDE (sus nombres, del mismo recorrido); un nombre con $( @( %( no se sabe cual es
  for var P in Pedidos do
    if P.Valor.Contains('$(') or P.Valor.Contains('@(') or P.Valor.Contains('%(') then
      Exit(MsgFmt(SR_BUILD_TARGET_DEL_IDE_FMT, [P.Escrito, P.Fichero, P.Valor, SF_BUILD_TARGET_NO_JUZGABLE]))
    else if MatchStr(P.Clave, Del.Targets) then
      Exit(MsgFmt(SR_BUILD_TARGET_DEL_IDE_FMT, [P.Escrito, P.Fichero, P.Valor, SF_BUILD_TARGET_DEL_IDE]));
end;

{ El encoding que declara la cabecera <?xml ... ?> con que empieza AXml ('' si no la hay o no lo
  dice): con el lee el resto el lector XML de .NET, el de msbuild (5S3 de la ronda 5 de la 1.35) }
function EncodingDeclarado(const AXml: string): string;
begin
  Result := '';
  var I := 1;
  // (el BOM y los blancos de delante)
  while (I <= Length(AXml)) and ((AXml[I] = #$FEFF) or AXml[I].IsWhiteSpace) do
    Inc(I);
  if not SameText(Copy(AXml, I, 5), '<?xml') then
    Exit;
  var Fin := Pos('?>', AXml, I);
  if Fin = 0 then
    Exit;
  var Cab := Copy(AXml, I, Fin - I);
  var P := Pos('encoding', LowerCase(Cab));
  if P = 0 then
    Exit;
  P := P + Length('encoding');
  while (P <= Length(Cab)) and (Cab[P].IsWhiteSpace or (Cab[P] = '=')) do
    Inc(P);
  if (P > Length(Cab)) or not CharInSet(Cab[P], ['"', '''']) then
    Exit;
  var Cierra := Pos(Cab[P], Cab, P + 1);
  if Cierra > 0 then
    Result := Copy(Cab, P + 1, Cierra - P - 1).Trim;
end;

{ LISTA BLANCA (1.21.2): lo que un build compile-only entiende, y nada mas
  (ElementoNoAdmitido); las funciones de propiedad, los eventos, las
  opciones libres y los Import se juzgan aparte. DANGER_TASKS queda de
  segunda barrera (tambien dentro de un comentario) y para nombrar el porque
  de una tarea conocida. No es un interprete de MSBuild; AllowBuildScripts lo
  decide el operador. }
function HazardScan(const AXml, AProjectFile: string; ADepth: Integer;
  const AEventos: TArray<string>; const ACarpetaDelBuild, ANombreRaiz: string): string;
var
  Low, V, Resolved, Imported: string;
begin
  Result := '';
  // EL encoding que declara: msbuild (el lector XML de .NET) lee el fichero en el que diga su
  // <?xml ... encoding=?>, y este escaneo en el que lo leyo LeeTexto (BOM, UTF-8 o ANSI). Medido
  // (5S3 de la ronda 5 de la 1.35): un .targets importado en UTF-7 ('<' escrito +ADw-) no tenia
  // elementos para el escaneo y msbuild corrio su InitialTargets con la cuenta del servicio. El
  // IDE no declara otro que utf-8 (medido en 5.255 ficheros de proyecto reales: utf-8 o ninguno)
  // (la etiqueta, por EL juez de una etiqueta: la base MIME de Windows, PaginaDeCharset; UTF-8 es la
  // pagina 65001)
  var Declarado := EncodingDeclarado(AXml);
  if (Declarado <> '') and (PaginaDeCharset(Declarado) <> CP_UTF8) then
    Exit(MsgFmt(SF_CFG_HAZARD_ENCODING_FMT, [Declarado]));
  // The whole scan is CASE-INSENSITIVE on purpose. MSBuild itself is picky
  // about element casing, but a guard must not depend on that subtlety: the
  // cost of being insensitive is nil (no real project has a <PreBuildEvent>
  // in odd casing) and the cost of being wrong is arbitrary execution.
  Low := LowerCase(AXml);

  // Las funciones de propiedad se evaluan antes de los targets: tambien
  // pueden leer disco. Desescapar UNA vez es la misma regla del lector XML.
  var Evaluado := XmlUnescape(AXml);
  var Funcion := Pos('$(', Evaluado);
  while Funcion > 0 do
  begin
    var Inicio := Funcion + 2;
    while (Inicio <= Length(Evaluado)) and
          Evaluado[Inicio].IsWhiteSpace do
      Inc(Inicio);
    if (Inicio <= Length(Evaluado)) and (Evaluado[Inicio] = '[') then
      Exit(MsgText(SF_CFG_HAZARD_PROPERTY_FUNCTION));
    Funcion := Pos('$(', Evaluado, Funcion + 2);
  end;

  // LISTA BLANCA (1.21.2): un elemento que no es de la estructura de un
  // proyecto se niega por su nombre y el de su padre, y una tarea conocida
  // por el suyo (ElementoNoAdmitido). Un <Target> inerte (Message,
  // ItemGroup, CallTarget...) sigue compilando: negar todo
  // Target fue un falso positivo tan grave como un agujero (ronda 9: la
  // firma Authenticode). Antes era una LISTA NEGRA (DANGER_TASKS) que solo
  // conocia 21 tareas, y la deuda solo podia encoger.
  Result := ElementoNoAdmitido(AXml);
  if Result <> '' then
    Exit;
  // DANGER_TASKS, segunda barrera: tambien lo de dentro de un comentario o
  // un CDATA, mas estricto que el juez, y con o sin prefijo de espacio de
  // nombres (<msb:Exec> paso una busqueda literal en la ronda 8).
  for var Danger in DANGER_TASKS do
    if HasElement(Low, Danger) then
      Exit(MsgFmt(SF_CFG_HAZARD_TASK_FMT,
        [Danger]));

  // RAD Studio build-event commands: only a NON-EMPTY one runs a shell.
  // Solo los de AEventos: sin ninguno (AIgnoreBuildEvents) no cuentan, el
  // runner los vacia al compilar.
  for var Tag in AEventos do
    // por EL analisis, pero mas estricto que el juez: tambien dentro de un
    // comentario, y el texto ESCRITO (un CDATA vacio o un comentario dentro
    // cuentan). Buscaba '<prebuildevent' como prefijo, y el
    // <PreBuildEventIgnoreExitCode> que el IDE escribe junto a cada evento
    // contaba como un evento con texto (oraculo, 17-oct-2026)
    for var T in TramosDeEtiqueta(AXml, Tag, False, True) do
      if Copy(AXml, T.Ini, T.Fin - T.Ini).Trim <> '' then
        Exit(MsgFmt(SF_CFG_HAZARD_SHELL_COMMAND_FMT, [Tag]));

  // Opciones LIBRES al compilador (1.21.2): un texto que va tal cual a la
  // linea de ordenes de dcc o brcc32 no se juzga, se niega (el proyecto de
  // confianza, con AllowBuildScripts, como las tareas). Lo escrito, y
  // tambien dentro de un comentario, como los eventos.
  for var Tag in OPCIONES_LIBRES do
    for var T in TramosDeEtiqueta(AXml, Tag, False, True) do
      if Copy(AXml, T.Ini, T.Fin - T.Ini).Trim <> '' then
        Exit(MsgFmt(SF_CFG_HAZARD_OPCIONES_FMT, [Tag]));

  // LocalCommand/RemoteCommand de un DeployFile (.deployproj, que el .dproj
  // importa y este escaner recorre): una linea de ordenes libre que el Deploy
  // entrega a un ejecutor (local, o el destino por PAServer). Como los eventos
  // y las opciones: el texto ESCRITO, tambien dentro de un comentario. Lo
  // nuestro va vacio (plantilla); un agente que lo llene, negado (V1 de la 1.23)
  for var Tag in DEPLOY_COMANDOS do
    for var T in TramosDeEtiqueta(AXml, Tag, False, True) do
      if Copy(AXml, T.Ini, T.Fin - T.Ini).Trim <> '' then
        Exit(MsgFmt(SF_CFG_HAZARD_DEPLOY_CMD_FMT, [Tag]));

  // Una propiedad del paquete de Android (APK_*) mueve adonde ESCRIBE y BORRA
  // el Deploy de Android (CleanAndroidApkRootDir es un RemoveDir de
  // $(APK_RootDir), y el paquete se copia alli), y la puerta de lo que el build
  // lee la juzga como LECTURA: una carpeta de solo lectura, una raiz de solo
  // lectura o la biblioteca del IDE pasaban. Medido el 2-dic-2026 con
  // <APK_RootDir> tras los Import: la carpeta de solo lectura, vaciada con rd /s
  // /q (la 1.30.0 ya escribia dentro su debug\lib<P>.so). Se niega por el
  // nombre, sea cual sea su valor; el XML ya esta bien formado (lo juzgo
  // ElementoNoAdmitido)
  // ...y su otro emisor: $(APK_RootDir) es $(APK_OutputDir)$(APK_FolderName), y
  // APK_FolderName es $(PROJECTNAME). CodeGear.Delphi.Targets lo pone al nombre
  // del fichero, pero un <ProjectName> entre ese import y el del .deployproj
  // (que trae CodeGear.Deployment.targets) le gana, y la puerta de lo que el
  // build LEE lo resolvia desde la carpeta del proyecto, no desde la salida:
  // ..\..\solo paso y el Deploy de Android borro una carpeta de SOLO LECTURA de
  // la raiz (medido el 4-dic-2026, sonda_apk_nombre4 de c5363b2c; revisor del
  // paisaje de la 1.31). Vale el nombre del proyecto (el que escribe el IDE, el
  // de su fichero) o un nombre que pase como carpeta (NombreRompeCampoDePaclient:
  // la regla del nombre que va de carpeta a paclient, que tambien lo limpia en
  // el destino, $(RemoteDirToClean)); su Condition no cuenta, la evalua msbuild
  var MalApk: string;
  for var E in ElementosDe(AXml, MalApk) do
    if EsDelPaqueteDeAndroid(E.Nombre) then
      Exit(MsgFmt(SF_CFG_HAZARD_APK_FMT, [E.Escrito]))
    else if SameText(E.Nombre, 'ProjectName') and (Length(E.Ruta) > 0) and
            SameText(E.Ruta[High(E.Ruta)], 'propertygroup') then
    begin
      var Nombre := ValorDeTramo(AXml, E.Tramo).Trim;
      if (Nombre <> '') and not SameText(Nombre, ANombreRaiz) and NombreRompeCampoDePaclient(Nombre) then
        Exit(MsgFmt(SF_CFG_HAZARD_PROJECTNAME_FMT, [Nombre]));
      // ...ni uno de los que el servidor guarda en el destino para si (el del nodo, la carpeta de los
      // trabajos de otro: EL juez del nombre, Lsp.JuecesDeArgumentos): el Deploy limpia alli la
      // carpeta $(PROJECTNAME) (revisor de confinamiento de la 1.35)
      if (Nombre <> '') and not SameText(Nombre, ANombreRaiz) and (NombreParaPaclientDenegado(Nombre) <> '') then
        Exit(MsgFmt(SF_CFG_HAZARD_PROJECTNAME_RESERVADO_FMT, [Nombre]));
    end;

  // <Import> brings in another MSBuild file, which carries its own targets -
  // so the payload can sit one file away from the project. Being macro-based
  // proves nothing: "$(MSBuildProjectDirectory)\payload.targets" is a macro
  // AND resolves next to the project (field round 8, confirmed execution).
  // Rule: trust ONLY the IDE's own imports without reading them; resolve and
  // SCAN anything else; refuse what cannot be resolved.
  // UN lector de atributos XML: comillas, blancos y entidades compartidos.
  // (tambien los de dentro de un comentario: mas estricto que el juez)
  // El Project y la Condition del MISMO <Import>, por las piezas de ese lector
  // (AperturasDe + AtributosDeApertura, las de AllTagAttr)
  for var Apertura in AperturasDe(TextoDeBusqueda(AXml, True), 'Import') do
  begin
    var Importado := '';
    var Condicion := '';
    var ConProject := False;
    for var At in AtributosDeApertura(AXml, Apertura.Abre, Apertura.Cierra) do
      if SameText(At.Nombre, 'Project') then
      begin
        Importado := ValorDeAtributo(AXml, At);
        ConProject := True;
      end
      else if SameText(At.Nombre, 'Condition') then
        Condicion := ValorDeAtributo(AXml, At);
    if not ConProject then
      Continue;
    V := Importado.Trim;
    // deny AMPLIO por los jueces (sin estrecharse): un UNC o un prefijo de
    // dispositivo o NT en un <Import> se niegan igual (SF_CFG_HAZARD_IMPORT_UNC),
    // tambien escrito con escapes, que msbuild desescapa (%5C%5C es \\)
    if EsUnc(V) or EsPrefijoDeDispositivo(V) or EsUnc(DesescapaDeMsbuild(V)) or
       EsPrefijoDeDispositivo(DesescapaDeMsbuild(V)) then
      Exit(MsgFmt(SF_CFG_HAZARD_IMPORT_UNC_FMT, [V]));
    if IsStockImport(LowerCase(V)) then
      Continue;
    if ADepth >= 4 then
      Exit(MsgFmt(SF_CFG_HAZARD_IMPORT_PROFUNDO_FMT, [V]));
    Resolved := ResolveImportPath(V, AProjectFile, ACarpetaDelBuild, ANombreRaiz);
    if Resolved = '' then
      Exit(MsgFmt(SF_CFG_HAZARD_IMPORT_NO_VERIFICABLE_FMT, [V]));
    if not TFile.Exists(Resolved) then
    begin
      // el que el IDE escribe para el manifiesto de despliegue lleva
      // Condition="Exists('<su mismo Project>')": sin el fichero msbuild -el
      // juez- no lo importa, y se negaba todo proyecto recien creado en el IDE
      // hasta su primer despliegue (BUILD-017; 17-oct y 19-oct-2026, medido).
      // Solo ESA forma, literal: otra condicion no se evalua aqui (frontera:
      // se le pregunta a msbuild, no se amplia el evaluador). Que aparezca
      // entre este escaneo y msbuild no se puede por el MCP: los dos van bajo
      // el cerrojo de escritura (Lsp.BuildRunner, EscaneoCompileOnly)
      if SameText(Condicion.Trim, 'Exists(''' + Importado + ''')') then
        Continue;
      Exit(MsgFmt(SF_CFG_HAZARD_IMPORT_NO_ESTA_FMT, [V]));
    end;
    // lo que no es del IDE se escanea si esta en las raices (o en la zona de
    // biblioteca); de fuera, se rechaza: el build lo cargaria de alli
    if LugarDeLecturaDenegado(Resolved, [ltJaula]) <> '' then
      Exit(MsgFmt(SF_CFG_HAZARD_IMPORT_FUERA_FMT, [V]));
    Imported := '';
    try
      Imported := LeeTexto(Resolved, [ltJaula]);
    except
      Exit(MsgFmt(SF_CFG_HAZARD_IMPORT_ILEGIBLE_FMT, [V]));
    end;
    Result := HazardScan(Imported, Resolved, ADepth + 1, AEventos, ACarpetaDelBuild, ANombreRaiz);
    if Result <> '' then
      Exit(MsgFmt(SF_CFG_HAZARD_POR_IMPORT_FMT, [Result, V]));
  end;
end;

end.
