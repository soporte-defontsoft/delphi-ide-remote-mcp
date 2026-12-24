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
  carpeta de red cada fichero es un viaje }
function FindDelphiReferences(const AFilePath: string;
  ALine, ACharacter: Integer; ATodasLasRaices: Boolean = False;
  AMaxFiles: Integer = 40; AMaxCandidates: Integer = 400;
  ASoloSuProyecto: Boolean = False; const ANuevo: string = '';
  AConElNuevo: TStrings = nil): TJSONObject;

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
    Duda: Boolean;            // su .dproj o su .dpr no se dejo leer: todo cuenta
    { Las carpetas donde hay algo suyo: Carpetas y las de lo que lista, cada una una vez }
    function CarpetasConLoSuyo: TArray<string>;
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
  posicion declara un campo es el motor mismo, su documentSymbol (AClient;
  nil = sin esta correccion); antes, un filtro barato que no juzga: detras
  del nombre, ':' (no ':=') o ','.

  Y con AEsElAncla, el nombre de la CLASE en la cabecera de uno de sus metodos
  (el cursor en TCalc de 'function TCalc.Doble'): el motor contesta el metodo, y
  references decia que la clase solo salia ahi y daba su declaracion por
  homonima (Haiku, 24-dic-2026, medido). Solo la pregunta del agente: lee la
  unidad entera, y los candidatos ya tienen su regla (un miembro de la clase
  objetivo es ella). }
function DefinicionCorregida(AResp: TJSONObject; const APath: string;
  ALine, ACharacter: Integer; const ALineText: string; AClient: TLspClient;
  AEsElAncla: Boolean = False): TJSONObject;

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
  Lsp.MemoriaDeLaLlamada;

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

const
  // el cajon de la memoria de la llamada (Lsp.MemoriaDeLaLlamada): los proyectos que
  // compilan contra una carpeta (ClaveDeRuta de la carpeta) en la llamada en curso.
  // Nunca entre llamadas: un proyecto nuevo con esa carpeta en su search path se
  // veria tarde
  CAJON_PROYECTOS_QUE_BUSCAN = 'References.proyectosQueBuscan';
  // ...y los de TODAS las raices (allroots=true): otro alcance, otro cajon
  CAJON_PROYECTOS_QUE_BUSCAN_TODAS = 'References.proyectosQueBuscanTodas';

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
    Result := TRegEx.IsMatch(AVista[ALinea], PatronIdentEntero(AIdent), [roIgnoreCase]);
end;

{ La cabecera de la rutina AIdent si la linea ALinea cae DENTRO de sus parentesis:
  su linea, y en ACol donde empieza el nombre; -1 si no. De una llamada a una
  rutina con la cabecera en varias lineas, el motor contesta una linea interior
  (medido el 31-oct-2026: la de A en 'procedure Larga(X: Integer;' + 'A: Integer);',
  columna 2; en este repo y en test_capacidades_125), que no la nombra (V224 de la 1.25). }
function CabeceraQueContiene(const AVista: TArray<string>; ALeida: Boolean; ALinea: Integer;
  const AIdent: string; out ACol: Integer): Integer;
const
  TOPE_DE_CABECERA = 60; // las lineas que se miran hacia arriba
begin
  Result := -1;
  ACol := 0;
  if not ALeida or (ALinea < 1) or (ALinea >= Length(AVista)) then
    Exit;
  var Abiertos := 0;
  var K := ALinea - 1;
  while (K >= 0) and (K >= ALinea - TOPE_DE_CABECERA) do
  begin
    var L := AVista[K];
    Abiertos := Abiertos + L.CountChar('(') - L.CountChar(')');
    if ColumnaDelNombreDeRutina(L) >= 0 then
    begin
      var M := TRegEx.Match(L, PatronIdentEntero(AIdent), [roIgnoreCase]);
      if M.Success and (Abiertos > 0) then
      begin
        ACol := M.Index - 1;
        Result := K;
      end;
      Exit; // la primera cabecera hacia arriba: la suya, u otra y no cae en ella
    end;
    Dec(K);
  end;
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

{ La DECLARACION de un campo en el arbol de documentSymbol del motor
  (ASimbolos, su result): un nodo de kind Field cuyo rango empieza en
  (ALinea, ACol), a cualquier profundidad (V181 de la 1.23.1). }
function DeclaraUnCampo(ASimbolos: TJSONValue; ALinea, ACol: Integer): Boolean;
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
      if (N.GetValue<Integer>('kind', 0) = SYMBOL_KIND_FIELD) and (Rango <> nil) and
         (Rango.GetValue<Integer>('start.line', -1) = ALinea) and
         (Rango.GetValue<Integer>('start.character', -1) = ACol) then
        Exit(True);
      if DeclaraUnCampo(SymChildren(N), ALinea, ACol) then
        Exit(True);
    end;
end;

function DefinicionCorregida(AResp: TJSONObject; const APath: string;
  ALine, ACharacter: Integer; const ALineText: string; AClient: TLspClient;
  AEsElAncla: Boolean): TJSONObject;
var
  Texto, Ident, Uri: string;
  Col, ColRutina, Linea: Integer;
  Vista: TStringList;
  Cabecera, Campo, Parametro, DeDeclaracion: Boolean;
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
      VistaDestino := LineasDelTexto(TLspClient.LoadSourceCode(TLspClient.UriToPath(Uri)));
      DestinoLeido := True;
    except
      DestinoLeido := False;
    end;
  end;

  { La respuesta del motor, con otro sitio }
  function Respuesta(const AUriDe: string; ALineaDe, ACaracter: Integer): TJSONObject;

    function Posicion(ACol: Integer): TJSONObject;
    begin
      Result := TJSONObject.Create;
      Result.AddPair('line', TJSONNumber.Create(ALineaDe));
      Result.AddPair('character', TJSONNumber.Create(ACol));
    end;

  begin
    Result := TJSONObject.Create;
    var Lugar := TJSONObject.Create;
    Result.AddPair('result', Lugar);
    Lugar.AddPair('uri', AUriDe);
    var Rango := TJSONObject.Create;
    Lugar.AddPair('range', Rango);
    Rango.AddPair('start', Posicion(ACaracter));
    Rango.AddPair('end', Posicion(ACaracter + Length(Ident)));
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
      if (T = nil) or not MismoIdentificador(T.Nombre, Ident) or (T.Linea > High(Lineas)) then
        Exit;
      var M := TRegEx.Match(Lineas[T.Linea], PatronIdentEntero(Ident), [roIgnoreCase]);
      if M.Success then
      begin
        AColClase := M.Index - 1;
        Result := T.Linea;
      end;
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
  Texto := ALineText;
  if Texto = '' then
  begin
    Vista := TStringList.Create;
    try
      try
        Vista.Text := TLspClient.LoadSourceText(APath);
      except
        Exit;
      end;
      if (ALine < 0) or (ALine >= Vista.Count) then
        Exit;
      Texto := Vista[ALine];
    finally
      Vista.Free;
    end;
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
  if DestinoPedido and not LineaNombra(VistaDestino, DestinoLeido, Linea, Ident) then
  begin
    var ColDeCabecera: Integer;
    var DeCabecera := CabeceraQueContiene(VistaDestino, DestinoLeido, Linea, Ident, ColDeCabecera);
    if DeCabecera >= 0 then
    begin
      Result := Respuesta(Uri, DeCabecera, ColDeCabecera);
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
      Result := Respuesta(TLspClient.PathToUri(TPath.GetFullPath(APath)), LaClase, ColClase);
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
  Campo := not Cabecera and not Parametro and (AClient <> nil) and SigueUnTipo(Texto) and
    not (DefinitionLocation(AResp, Uri, Linea) and (Linea = ALine) and
         SameFileName(TLspClient.UriToPath(Uri), TPath.GetFullPath(APath)));
  if not Cabecera and not Campo and not Parametro then
    Exit;
  // ...que lo sea en la vista del CODIGO (no una linea de un comentario largo)
  Vista := TStringList.Create;
  try
    try
      Vista.Text := TLspClient.LoadSourceCode(APath);
    except
      Exit;
    end;
    if (ALine < 0) or (ALine >= Vista.Count) then
      Exit;
    if Cabecera then
      Cabecera := ColumnaDelNombreDeRutina(Vista[ALine]) = ColRutina
    else if Parametro then
      Parametro := (ColumnaDelNombreDeRutina(Vista[ALine]) = ColRutina) and SigueUnTipo(Vista[ALine])
    else
      Campo := SigueUnTipo(Vista[ALine]);
  finally
    Vista.Free;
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
  else if Campo or Parametro then
  begin
    // EL juez: el arbol de simbolos del motor dice si esa posicion declara un
    // campo, o si la rutina que empieza en esa linea tiene un parametro de ese
    // nombre; si no contesta, nada se corrige
    try
      var Simbolos := AClient.DocumentSymbols(TLspClient.PathToUri(TPath.GetFullPath(APath)));
      try
        if (Simbolos = nil) or
           (Campo and not DeclaraUnCampo(Simbolos.GetValue('result'), ALine, Col)) or
           (Parametro and not DeclaraUnParametro(Simbolos.GetValue('result'), ALine, Ident, DeDeclaracion)) then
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
  // usos por otros (la r7 de la 1.38). Si el motor no la da o el parametro no esta en esa linea, la declaracion
  if Parametro and DeDeclaracion then
  begin
    var Imp := AClient.Definition(TLspClient.PathToUri(TPath.GetFullPath(APath)), ALine, ColRutina + 1);
    try
      var UriImp: string;
      var LineaImp: Integer;
      if DefinitionLocation(Imp, UriImp, LineaImp) and (LineaImp <> ALine) and
         SameFileName(TLspClient.UriToPath(UriImp), TPath.GetFullPath(APath)) then
      begin
        Vista := TStringList.Create;
        try
          try
            Vista.Text := TLspClient.LoadSourceCode(APath);
          except
            Vista.Clear;
          end;
          if (LineaImp >= 0) and (LineaImp < Vista.Count) then
          begin
            var ColImp := ColumnaDelNombreDeRutina(Vista[LineaImp]);
            var M := TRegEx.Match(Vista[LineaImp].Substring(if ColImp > 0 then ColImp else 0), PatronIdentEntero(Ident), [roIgnoreCase]);
            if (ColImp >= 0) and M.Success and (Vista[LineaImp].IndexOf('(', ColImp) >= 0) and
               (M.Index - 1 + ColImp > Vista[LineaImp].IndexOf('(', ColImp)) then
            begin
              Result := Respuesta(UriImp, LineaImp, M.Index - 1 + ColImp);
              AResp.Free;
              Exit;
            end;
          end;
        finally
          Vista.Free;
        end;
      end;
    finally
      Imp.Free;
    end;
  end;
  Result := Respuesta(TLspClient.PathToUri(TPath.GetFullPath(APath)), ALine, Col);
  AResp.Free;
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

{ ARuta (una carpeta o un fichero) es de lo NUESTRO: se lee y no es del IDE ni de su biblioteca, salvo que
  este en una raiz donde se escribe. LA pregunta de donde se buscan los usos. Con la puerta de ESCRIBIR, una
  carpeta de solo lectura del search path se saltaba sin decirlo y el rename se aplicaba con un uso alli
  (revisor de la r3, 22-dic-2026, medido); con la de leer a secas entraba la RTL }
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

function LoQueCompila(const AFichero: string): TLoQueCompila;
begin
  Result := LoQueCompilaElProyecto(TLspSession.Instance.FindDproj(AFichero));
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
    for var C in IdePlatformLibraryPaths(DiscoverRadStudio, Info.PlataformaPorDefecto, VALOR_SEARCH_PATH,
      Info.ConfigPorDefecto) do
      if PathDenied(C) = '' then
        Result.Carpetas := Result.Carpetas + [C];
    for var I := 0 to High(Result.Carpetas) do
      Result.Carpetas[I] := SinBarraFinal(LongCanonical(Result.Carpetas[I]));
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

type
  TTextoLeido = record
    Leido: Boolean; // False: otro proceso lo tiene cogido
    Texto: string;
  end;

{ Los textos de unos ficheros de ACarpeta: varios a la vez si es de red }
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

function FindDelphiReferences(const AFilePath: string;
  ALine, ACharacter: Integer; ATodasLasRaices: Boolean;
  AMaxFiles, AMaxCandidates: Integer; ASoloSuProyecto: Boolean; const ANuevo: string;
  AConElNuevo: TStrings): TJSONObject;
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
  Confirmed, Unverified: TJSONArray;
  Menciones: TList<TCandidate>;   // el nombre aparece, pero en prosa
  // ...y de ellas, las que caen dentro de una CADENA (FindComponent('X'), RTTI
  // por nombre): para un rename no son prosa (stringMentionsCount, 1.20)
  MencionesEnCadena: Integer;
  // ...y de ellas, las que ademas SON un nombre de codigo ('X', 'Unidad.TX',
  // 'A;B'; Lsp.Pascal.CadenaQueNombra): las que bloquean un rename (RENAME-020).
  // La prosa ('Rutina: %s ...') ya no (un proyecto FMX real, 10-dic-2026), y van con su
  // fichero y linea: el bloqueo decia cuantas, no donde
  NombresEnCadena: TList<TCandidate>;
  VistaLines: TStringList;        // las lineas de su CODIGO (Lsp.Pascal)
  VistaLine: string;
  Rejected, Scanned: Integer;
  RejectedArr: TJSONArray;
  Juzgados: TList<TJuzgado>;     // los que resolvio un motor (B1 de la 1.28)
  ScopeDirs: TArray<string>;
  RaicesSaltadas: TArray<string>; // las de otra unidad de disco, que no se miraron (LSP-057)
  OpenedFiles: TDictionary<string, Boolean>;
  Entry: TJSONObject;
  Ilegibles: TArray<string>;      // del alcance, sin leer: se dicen, no se tiran
  SinLeer: Integer;               // los del barrido que no se leyeron (no se cuentan)
  CursorTexto: string;            // la linea del cursor (DefinicionCorregida)
  TargetPath: string;
  TargetTwin: Integer;
  ClaseObjetivoLinea: Integer;    // la declaracion, en TargetPath, de la clase del metodo objetivo; -1 = no es un metodo
  Familia: Boolean;
  Cadena: TCadenaPorElMotor;      // la cadena de ancestros por el motor (Lsp.Herencia): sus textos, clases y saltos
  Nuestro: TLoQueCompila;         // lo que compila el proyecto desde el que se pregunta
  SinNombrarla: TArray<string>;   // de su search path, con el nombre pero sin nombrar la unidad del simbolo
  Consumidores: TArray<TLoQueCompila>; // ...y los demas que usan la unidad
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
    ACalentando: un motor recien llegado contesta null mientras indexa, y
    DefinitionResolved espera a que resuelva (su "todavia no" queda en sin
    resolver). ACadena: la de ESE motor. Con la del nuestro, el override de otro
    proyecto a traves de una clase que solo compila el salia de homonimo: el
    rename lo dejaba, diciendo que era otro simbolo, y ese proyecto no compilaba
    (E2137; revisor de la 1.38, medido) }
  function Juzga(AMotor: TLspClient; ACadena: TCadenaPorElMotor; const C: TCandidate; ACalentando: Boolean;
    out AUri: string; out ALinea: Integer): TVeredicto;
  var
    R: TJSONObject;
    Pendiente: Boolean;
  begin
    if ACalentando then
      R := AMotor.DefinitionResolved(TLspClient.PathToUri(C.Path), C.Line, C.Col + 1, Pendiente)
    else
      R := AMotor.Definition(TLspClient.PathToUri(C.Path), C.Line, C.Col + 1);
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
      Result := vOtro;
    finally
      R.Free;
    end;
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
  Session := TLspSession.Instance;
  FullPath := TPath.GetFullPath(AFilePath);
  SinLeer := 0;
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
    CursorTexto := Lines[ALine];
  finally
    Lines.Free;
  end;
  if Ident = '' then
    raise Exception.Create(MsgText(SR_LSP_NO_IDENTIFIER));

  // Resolve the target location the compiler engine assigns to that symbol.
  var Pending: Boolean;
  // ...con LA correccion de la cabecera de una anidada (DefinicionCorregida)
  Resp := DefinicionCorregida(Client.DefinitionResolved(TLspClient.PathToUri(FullPath),
    ALine, ACharacter, Pending), FullPath, ALine, ACharacter, CursorTexto, Client, True);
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
        var MTwin := TRegEx.Match(TwinLines[TargetLine], PatronIdentEntero(Ident), [roIgnoreCase]);
        if MTwin.Success then
        begin
          TwinCol := MTwin.Index;
          // el character0 de la definicion: el del identificador, como el de
          // un hit (el motor da donde EMPIEZA la declaracion: 0; V210)
          TargetCol := TwinCol - 1;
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
            if DefinitionLocation(Resp, TwinUri, TwinLine) and
               TLspClient.MismaUri(TwinUri, TargetUri) and (TwinLine <> TargetLine) then
            begin
              TargetTwin := TwinLine;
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
          for var C in Quien.Carpetas do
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
      if ASoloSuProyecto and TRegEx.IsMatch(Text, PatronIdentEntero(Ident), [roIgnoreCase]) and
         not RutaEnLista(F, [TargetPath, FullPath]) and not Nuestro.Compila(F) then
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
    FilesOpened := 0;
    OpenedFiles := TDictionary<string, Boolean>.Create;
    var ListaMiProyecto := TDictionary<string, Boolean>.Create; // fichero -> lo lista el proyecto del objetivo
    var SinAbrir := 0; // los de "unverified" que no se preguntaron: su fichero paso del tope
    var SinResolver := 0; // ...y los que si, y el motor no contesto nada (R6 de la 1.38: no se decia por que)
    try
      // el proyecto del objetivo: con el se compara el de cada candidato
      var MiProyecto := Session.FindDproj(FullPath);
      for Cand in Candidates do
      begin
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
        var DeOtro := DelConsumidor(Cand.Path);
        if DeOtro >= 0 then
        begin
          var Suya := Default(TJuzgado);
          Suya.C := Cand;
          Suya.Veredicto := vSinResolver;
          Suya.Suyo := Consumidores[DeOtro].Dproj;
          Juzgados.Add(Suya);
          Continue;
        end;
        if not OpenedFiles.ContainsKey(ClaveDeRuta(Cand.Path)) then
        begin
          if FilesOpened >= AMaxFiles then
          begin
            Unverified.Add(CandidateJson(Cand));
            Inc(SinAbrir);
            Continue;
          end;
          // didOpen + warm, en el motor AL QUE SE PREGUNTA: AcquireFor buscaba
          // el del candidato, y una unidad compartida arrancaba el de otro
          // proyecto para nada (menor de la ronda 16, medido)
          Session.AbreEn(Client, Cand.Path);
          OpenedFiles.Add(ClaveDeRuta(Cand.Path), True);
          Inc(FilesOpened);
        end;
        var J: TJuzgado;
        J.C := Cand;
        // (esperando a que resuelva: un fichero recien abierto contesta null mientras se indexa, y una
        // llamada que el motor confirma medio segundo despues salia en "unverified"; R6 de la 1.38)
        J.Veredicto := Juzga(Client, Cadena, Cand, True, J.Uri, J.Linea);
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
          Unverified.Add(CandidateJson(Cand));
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
          Veredicto := Juzga(Motor, SuCadena, J.C, True, Uri, Linea);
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
            if RejectedArr.Count < 25 then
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
  finally
    Client.Suelta;
  end;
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
      for var C in Quien.CarpetasConLoSuyo do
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

  { True si este uso cambiaria de destino: queda apuntado en Salida }
  function MiraElUso(const AFile, ALinea: string; ALine, ACol: Integer; AEnInterface: Boolean): Boolean;
  begin
    Result := False;
    var Ves := UsesEnOrden(Texto, AEnInterface);
    // (en el nuestro, UNO: el de un fichero que nadie lista recorre la raiz entera para saber de quien es)
    var Resolutor := (if ASoloSuProyecto then ElNuestro else ResolutorDeUnidades(AFile));
    var PosNueva := PosicionEn(Ves, Resolutor, Unidad);
    if PosNueva < 0 then
      Exit; // no ve la unidad renombrada: sigue con lo suyo
    var Pending: Boolean;
    var Resp := Client.DefinitionResolved(TLspClient.PathToUri(AFile), ALine, ACol + 1, Pending);
    var Destino := '';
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
    var Uso := TJSONObject.Create;
    Salida.AddElement(Uso);
    Uso.AddPair('path', AFile);
    PonPosicion(Uso, ALine, ACol);
    Uso.AddPair('text', ALinea);
    if Destino <> '' then
      PonResuelto(Uso, Destino, -1);
    Result := True;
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
    // (AFicheros, lo ultimo: casi todos estan ya en las carpetas)
    for var K := 0 to Length(ACarpetas) do
      for var F in (if K < Length(ACarpetas) then WalkBajoLaRaiz(ACarpetas[K], MascarasDe(SOURCE_EXTS)) else AFicheros) do
      begin
        if Salida.Count >= TOPE_FICHEROS then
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
            Hecho := (Mirados > TOPE_POR_FICHERO) or
              MiraElUso(F, Reales[I].TrimRight([#13, #10]), I, M.Index - 1, EnInterface);
            if Hecho then
              Break;
          end;
          if Hecho then
            Break;
        end;
      end;
  except
    Salida.Free;
    raise;
  end;
end;

end.
