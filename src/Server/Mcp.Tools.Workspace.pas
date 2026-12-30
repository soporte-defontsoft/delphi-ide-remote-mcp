unit Mcp.Tools.Workspace;

{ Remote-work toolset: delphi_search, delphi_list, delphi_projects,
  delphi_installs, delphi_workspace, delphi_fetch, delphi_upload and
  delphi_package (delphi_git has a unit of its own since 8-oct-2026:
  Mcp.Tools.Git). Together with delphi_read/delphi_edit/delphi_build they
  give an agent on ANOTHER machine (e.g. Linux) full control of the Delphi
  projects living on this Windows box - no file share, no shell access.
  Paths in results are 1-based lines to match delphi_read numbering. }

interface

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.StrUtils,
  System.NetEncoding,
  System.Zip,
  System.Generics.Collections,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts,   // SchemaDescription texts live there, and attributes are interface-level
  Lsp.Attributes;  // [RutaDelServidor]: que parametro es una ruta NUESTRA

type
  TDelphiSearchParams = class
  private
    FRoot: string;
    FQuery: string;
    FMaxResults: Integer;
    FOffset: Integer;
    FWholeWord: Boolean;
    FPattern: string;
    FRegex: Boolean;
    FContext: Integer;
    FExclude: string;
    FRoutine: string;
  public
    [SchemaDescription(SP_WS_ROOT)]
    [Required]
    [ConAlias] // path (C2 de la 1.29.4)
    [RutaDelServidor]
    property Root: string read FRoot write FRoot;
    [SchemaDescription(SP_WS_QUERY)]
    [Required]
    [ConAlias] // text
    property Query: string read FQuery write FQuery;
    [SchemaDescription(SP_WS_MAXRESULTS)]
    [SchemaDefault(PAGINA_SEARCH)]
    property MaxResults: Integer read FMaxResults write FMaxResults;
    [SchemaDescription(SP_WS_OFFSET)]
    [SchemaDefault('0')]
    property Offset: Integer read FOffset write FOffset;
    [SchemaDescription(SP_WS_WHOLEWORD)]
    property WholeWord: Boolean read FWholeWord write FWholeWord;
    [SchemaDescription(SP_WS_PATTERN)]
    property Pattern: string read FPattern write FPattern;
    [SchemaDescription(SP_WS_REGEX)]
    property Regex: Boolean read FRegex write FRegex;
    [SchemaDescription(SP_WS_CONTEXT)]
    property Context: Integer read FContext write FContext;
    [SchemaDescription(SP_WS_EXCLUDE)]
    property Exclude: string read FExclude write FExclude;
    [SchemaDescription(SP_WS_ROUTINE)]
    property Routine: string read FRoutine write FRoutine;
  end;

  TDelphiListParams = class
  private
    FRoot: string;
    FPattern: string;
    FDirs: Boolean;
    FIncludeTrash: Boolean;
    FMaxResults: Integer;
    FOffset: Integer;
    FSizes: Boolean;
    FHash: Boolean;
  public
    [SchemaDescription(SP_WS_ROOT_2)]
    [Required]
    [ConAlias] // path, dir
    [RutaDelServidor]
    property Root: string read FRoot write FRoot;
    [SchemaDescription(SP_WS_PATTERN_2)]
    property Pattern: string read FPattern write FPattern;
    [SchemaDescription(SP_WS_DIRS)]
    property Dirs: Boolean read FDirs write FDirs;
    [SchemaDescription(SP_WS_INCLUDETRASH)]
    property IncludeTrash: Boolean read FIncludeTrash write FIncludeTrash;
    [SchemaDescription(SP_WS_LIST_MAXRESULTS)]
    [SchemaDefault(PAGINA_LIST)]
    property MaxResults: Integer read FMaxResults write FMaxResults;
    [SchemaDescription(SP_WS_LIST_OFFSET)]
    [SchemaDefault('0')]
    property Offset: Integer read FOffset write FOffset;
    // los dos del informe de Fable del 26-nov-2026 (10 GB que reorganizar y
    // duplicados que borrar: du, find y SHA-256 fuera del MCP)
    [SchemaDescription(SP_WS_LIST_SIZES)]
    property Sizes: Boolean read FSizes write FSizes;
    [SchemaDescription(SP_WS_LIST_HASH)]
    property Hash: Boolean read FHash write FHash;
  end;

  TDelphiProjectsParams = class
  private
    FRoot: string;
    FName: string;
    FMaxResults: Integer;
    FOffset: Integer;
  public
    [SchemaDescription(SP_WS_ROOT_3)]
    [RutaDelServidor]
    property Root: string read FRoot write FRoot;
    [SchemaDescription(SP_WS_NAME)]
    property Name: string read FName write FName;
    [SchemaDescription(SP_WS_MAXRESULTS_2)]
    [SchemaDefault(PAGINA_PROJECTS)]
    property MaxResults: Integer read FMaxResults write FMaxResults;
    [SchemaDescription(SP_WS_OFFSET_2)]
    [SchemaDefault('0')]
    property Offset: Integer read FOffset write FOffset;
  end;

  TDelphiSearchTool = class(TMCPToolBase<TDelphiSearchParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiSearchParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiListTool = class(TMCPToolBase<TDelphiListParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiListParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiProjectsTool = class(TMCPToolBase<TDelphiProjectsParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiProjectsParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiInstallsParams = class
  end;

  TDelphiInstallsTool = class(TMCPToolBase<TDelphiInstallsParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiInstallsParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiWorkspaceParams = class
  end;

  TDelphiWorkspaceTool = class(TMCPToolBase<TDelphiWorkspaceParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiWorkspaceParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiFetchParams = class
  private
    FPath: string;
    FOffset: Integer;
    FMaxBytes: Integer;
  public
    [SchemaDescription(SP_WS_PATH_2)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_WS_OFFSET_3)]
    property Offset: Integer read FOffset write FOffset;
    [SchemaDescription(SP_FETCH_MAXBYTES)]
    property MaxBytes: Integer read FMaxBytes write FMaxBytes;
  end;

  TDelphiFetchTool = class(TMCPToolBase<TDelphiFetchParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiFetchParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiUploadParams = class
  private
    FPath: string;
    FChunkBase64: string;
    FOffset: Integer;
    FSha256: string;
    FChunkSha256: string;
  public
    [SchemaDescription(SP_WS_PATH_3)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_WS_CHUNKBASE64)]
    [Required]
    property ChunkBase64: string read FChunkBase64 write FChunkBase64;
    [SchemaDescription(SP_WS_OFFSET_4)]
    property Offset: Integer read FOffset write FOffset;
    [SchemaDescription(SP_WS_SHA256)]
    property Sha256: string read FSha256 write FSha256;
    [SchemaDescription(SP_WS_CHUNKSHA256)]
    property ChunkSha256: string read FChunkSha256 write FChunkSha256;
  end;

  TDelphiUploadTool = class(TMCPToolBase<TDelphiUploadParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiUploadParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiPackageParams = class
  private
    FDir: string;
    FOutFile: string;
  public
    [Required]
    [SchemaDescription(SP_WS_DIR)]
    [RutaDelServidor]
    property Dir: string read FDir write FDir;
    [SchemaDescription(SP_WS_OUTFILE)]
    [RutaDelServidor]
    property OutFile: string read FOutFile write FOutFile;
  end;

  TDelphiPackageTool = class(TMCPToolBase<TDelphiPackageParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiPackageParams): string; override;
  public
    constructor Create; override;
  end;

const
  { Los modos de GModoServidor que no son el servicio (Lsp.Service.SERVICE_MODE):
    con nombre, que los escribe el .dpr y los lee SYS-001 para decir como se
    reinicia (mandaba a sc.exe tambien en la bandeja: VM, 27-nov-2026) }
  MODO_CONSOLA = 'console';
  MODO_BANDEJA = 'tray';
  { el transporte http, y su interruptor (--http PUERTO): estaba escrito a mano
    tres veces en el .dpr (revisores de la 1.30.1) }
  TRANSPORTE_HTTP = 'http';

var
  { Como arranco ESTE proceso: lo fija el .dpr en la rama que elige (un solo
    lector de la linea de ordenes) y lo cuenta delphi_workspace. }
  GModoServidor: string = MODO_CONSOLA;  // console | service | tray
  GTransporteServidor: string = 'stdio'; // stdio | http

{ En que MAQUINA corre este proceso: lo cuenta delphi_workspace ("host") y
  Lsp.Host lo pasa al vendor para serverInfo. Un solo lector para los dos. }
function NombreDeMaquina: string;

{ EL lector de una lista de mascaras de nombre de fichero (*.pas;*.dfm): el
  pattern de delphi_list y delphi_search, el exclude de search y el files de
  delphi_build. '' y AMascaras, o la negativa (WS-005/WS-006), que nombra
  AParametro. }
function MascarasDelPatron(const APatron: string; out AMascaras: TArray<string>;
  const AParametro: string): string;

implementation

uses
  Lsp.Busqueda,
  System.RegularExpressions,
  System.DateUtils,
  Winapi.Windows,
  MCPServer.Registration,
  Lsp.Client,
  Lsp.Discovery,
  Lsp.References,
  Lsp.Listas, // TPagina, TPorCarpeta y el organizador de listas de ficheros
  Lsp.Guard,
  Lsp.JuicioDeForms,
  Lsp.ShaCache,
  Lsp.Base64,     // BytesToBase64 / Base64ToBytes: el codificador de la casa
  Lsp.Dproj,      // RutasDeBusqueda: el search path de un .dproj, resuelto
  Lsp.Files,
  Mcp.Tools.Messages,
  Mcp.Tools.Git, // TieneGit / RamaDelRepo: el repo y la rama de delphi_projects
  Lsp.DesignerBin,
  Lsp.NetDrives, // SinBarraFinal
  Lsp.Pascal,
  Lsp.PascalDecl,
  Lsp.Rutinas, // las rutinas de un fuente (routine= de delphi_search)
  Lsp.Regex, // TExprDelAgente: la expresion de delphi_search regex=true
  Lsp.Rutas,
  Lsp.Casa,
  Lsp.Settings,
  Lsp.Identidad,
  Lsp.Lugares,
  Lsp.Mascara,
  Lsp.DesignerForma,
  Lsp.Sandbox,
  Lsp.Json,
  Lsp.FormRender, // EmpiezaLaEspera: el reloj de lo que espera el cliente
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.Papelera,
  Lsp.Puertas,
  Lsp.PuertaDeLaLlamada,
  Lsp.DesignerMetaGen, // NoExisteConFuenteParecida: WS-008 con lo que el IDE tiene (WS-025)
  Lsp.Args; // PrimerTrozo: la primera linea de una negativa (hash=true)

// WalkFiles vive en Lsp.Guard: la misma lectura para todas las tools.

{ Lo que buscan delphi_search y delphi_list sin mascara: LAS listas del motor
  (Lsp.Patch), fuentes, designers y proyectos. Era una copia a mano de las
  tres (revisor propio de la 4.1, 9-oct-2026). }
function MascarasPorDefecto: TArray<string>;
begin
  // ...y el manifiesto de despliegue del IDE, el otro fichero del proyecto:
  // una busqueda sin pattern escaneaba 2 de los 3 ficheros de un proyecto y no
  // veia sus RemoteDir (WATCH del 6-nov, cerrado en la 1.29)
  Result := MascarasDe(SOURCE_EXTS) + MascarasDe(DESIGNER_EXTS) + MascarasDe(PROJECT_EXTS) +
    MascarasDe([EXT_MANIFIESTO]);
end;

{ EL lector del "pattern" de delphi_list y delphi_search: una mascara de
  nombre de fichero, o varias separadas por ';' (*.pas;*.dfm). Search pedia
  UNA y list partia por ';' sin mirar los trozos (Opus sobre la 1.22.2, v):
  dos hermanas, una gramatica. Cada trozo lo juzga el juez de quien lo usa,
  el recorredor, con su misma pregunta (EsMascaraValida, Lsp.Guard: la de
  GetFiles, sin carpeta ni unidad, ni < > | "); WalkFiles se traga su
  excepcion carpeta a carpeta, y por eso se pregunta antes. La gramatica de
  la casa (letras, digitos, espacios y * ? . - _) negaba nombres que Windows
  da por buenos: Unit1 (copia).pas, O'Brien.pas (V17 de la 1.23). Las llaves
  de una expansion de la shell, WS-006: son legales en un nombre, pero un
  agente que las escribe pide otra cosa (varias extensiones), y no casaban
  nada, en silencio. '' y AMascaras, o la negativa, que nombra AParametro (el
  pattern de list y search, el exclude de search, el files de build). }
function MascarasDelPatron(const APatron: string; out AMascaras: TArray<string>;
  const AParametro: string): string;
begin
  Result := '';
  AMascaras := [];
  if APatron.Contains('{') or APatron.Contains('}') then
    Exit(MsgFmt(SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT, [AParametro]));
  for var Trozo in APatron.Split([';']) do
  begin
    var M := Trozo.Trim;
    if M = '' then
      Continue;
    if not EsMascaraValida(M) then
      Exit(MsgFmt(SR_WS_PATTERN_DEBE_SER_MASCARA_FMT, [AParametro]));
    AMascaras := AMascaras + [M];
  end;
  if Length(AMascaras) = 0 then
    Result := MsgFmt(SR_WS_PATTERN_DEBE_SER_MASCARA_FMT, [AParametro]);
end;

{ La carpeta que NOMBRA quien llama y que no es una: un fichero (LIST-002,
  con la tool ATool, que anda carpetas) o nada (ANoEsta, el texto de cada
  tool). '' si es una carpeta. Eran tres copias: list y package decian LIST-002
  con el nombre de list, y projects contestaba de un fichero que "no existe"
  (W1, A17 de la 1.23). AFmtNoEsta, el "no existe" de cada tool (su %s, ADir):
  se compone AQUI, solo cuando no esta, con la pista de un fuente del IDE
  parecido (NoExisteConFuenteParecida). Llegaba compuesto por quien llamaba, y
  esa pista recorria las carpetas de la biblioteca en CADA list y package, aunque
  la carpeta existiera (revisor del paisaje de la 1.31.1). }
function CarpetaQueNoEs(const ADir, ATool, AFmtNoEsta: string): string;
begin
  Result := '';
  if TDirectory.Exists(ADir) then
    Exit;
  if TFile.Exists(ADir) then
    Exit(MsgFmt(SR_LIST_IS_FILE_FMT, [ADir, ATool]));
  Result := NoExisteConFuenteParecida(AFmtNoEsta, ADir);
end;

{ TDelphiSearchTool }

constructor TDelphiSearchTool.Create;
begin
  inherited;
  FName := 'delphi_search';
  FDescription := SD_WS_SEARCH;
end;



const
  // lo que una busqueda lee de un fichero: uno mayor (un volcado, un log
  // dentro del arbol) se salta y se dice; se leia entero en memoria (muro de
  // la lista del 4-oct-2026)
  TOPE_BUSQUEDA_MB = 8;

  // los ficheros de una carpeta de red que se leen de una vez (cada uno, hasta TOPE_BUSQUEDA_MB)
  TANDA_DE_LECTURA = 16;

type
  TLeidoParaBuscar = record
    Tam: Int64;
    Texto: string; // '' si pasa del tope: no se lee
    Fallo: string; // por que no se pudo leer
  end;

function LeeParaBuscar(const AFicheros: TArray<string>): TArray<TLeidoParaBuscar>;
begin
  var Leidos: TArray<TLeidoParaBuscar>;
  SetLength(Leidos, Length(AFicheros));
  if Length(AFicheros) > 0 then
    VariasALaVez(AFicheros[0], Length(AFicheros),
      procedure(I: Integer)
      begin
        var Fecha: UInt64;
        try
          if not HuellaDeFichero(AFicheros[I], Leidos[I].Tam, Fecha, ehDetras) then
            Leidos[I].Fallo := MsgFmt(SN_SEARCH_ILEGIBLES_FMT, [1, MaskDriveText('', AFicheros[I])])
          else if Leidos[I].Tam <= Int64(TOPE_BUSQUEDA_MB) * 1024 * 1024 then
            Leidos[I].Texto := TLspClient.LoadSourceText(AFicheros[I]);
        except
          on E: Exception do
            Leidos[I].Fallo := E.Message;
        end;
      end);
  Result := Leidos;
end;

// (las carpetas que los recorridos de la llamada no miraron, skippedNote: las pone el filtro de
// salida de TODAS las tools, Lsp.Host; aqui lo hacian search, list, projects y package, L4 de la 1.35)

function TDelphiSearchTool.ExecuteWithParams(const Params: TDelphiSearchParams): string;
var
  Return: TJSONObject;
  Hits: TJSONArray;
  I, P, Len, ScanFrom, FilesScanned: Integer;
  F, Text, Q, LineText, GrupoDe: string;
  Lines: TArray<string>;
  Entry, Grupo: TJSONObject;
begin
  Result := ReadPathDenied(Params.Root); // searching may enter the library zone
  if Result <> '' then
    Exit;
  // A single FILE as root: "find X in this .dproj" used to cost 3-6
  // delphi_read calls of 400 lines (field 2026-08-22, a 1909-line .dproj).
  var SingleFile := TFile.Exists(Params.Root) and not TDirectory.Exists(Params.Root);
  if not SingleFile and not TDirectory.Exists(Params.Root) then
    Exit(NoExisteConFuenteParecida(SR_WS_DIR_NOT_FOUND_FMT, Params.Root));
  if Params.Query = '' then
    Exit(MsgText(SR_WS_EMPTY_QUERY));
  // linea a linea: una consulta con un salto no casaria con nada
  if Params.Query.Contains(#10) or Params.Query.Contains(#13) then
    Exit(MsgText(SR_SEARCH_VARIAS_LINEAS));
  // la pagina, con su defecto y su tope escritos una vez (TPagina, la de las listas)
  var Pag := PaginaDe(Params.Offset, Params.MaxResults, PAGINA_SEARCH, TOPE_SEARCH);
  Q := SinMayusculas(Params.Query);
  // regex=true: la consulta es una expresion (PCRE, sin distinguir
  // mayusculas, como la literal), que se aplica linea a linea; una que no
  // compila se dice antes de leer nada. Es del AGENTE: Lsp.Regex.
  // TExprDelAgente, que dice tambien cuando el motor se rinde (TRegEx lo
  // tomaba por "no casa" y la busqueda daba cero en silencio)
  var Expr: TExprDelAgente := nil;
  if Params.Regex then
  begin
    var ErrRx: string;
    Expr := TExprDelAgente.Create(Params.Query, ErrRx);
    if ErrRx <> '' then
    begin
      Expr.Free;
      Exit(MsgFmt(SR_SEARCH_REGEX_INVALID_FMT, [ErrRx]));
    end;
  end;


  Return := TJSONObject.Create;
  // los aciertos AGRUPADOS por fichero: la ruta iba repetida en cada uno
  // (revisor de tokens, 4-oct-2026: el mayor ahorro de una sesion tipica);
  // y los ficheros por carpeta, con el organizador de todas las listas
  // (1.15.0). Se libera en el finally: un Exit a media busqueda -SEARCH-005-
  // no la deja suelta.
  var Lista := TListaDeFicheros.Create;
  GrupoDe := '';
  Grupo := nil;
  Hits := nil;
  FilesScanned := 0;
  try
    var Masks: TArray<string> := MascarasPorDefecto;
    if Params.Pattern.Trim <> '' then
    begin
      // EL lector del pattern, el de delphi_list (MascarasDelPatron)
      var MalPatron := MascarasDelPatron(Params.Pattern, Masks, 'pattern');
      if MalPatron <> '' then
        Exit(MalPatron);
      // con UN fichero por raiz que la mascara no elige se buscaba en el igual,
      // en silencio (Opus en Hermes, 1.22.1); si lo elige, por el MISMO juez
      // que el paseo (GetFiles, la mascara de Windows), vale
      if SingleFile then
      begin
        var Elegido := False;
        try
          for var Mk in Masks do
            for var Elegible in TDirectory.GetFiles(TPath.GetDirectoryName(Params.Root), Mk,
              TSearchOption.soTopDirectoryOnly) do
              if SameFileName(TPath.GetFileName(Elegible), TPath.GetFileName(Params.Root)) then
                Elegido := True;
        except
          // una carpeta que no se deja listar: la mascara no lo elige
        end;
        if not Elegido then
          Exit(MsgFmt(SR_SEARCH_PATTERN_CON_FICHERO_FMT, [Params.Pattern.Trim, Params.Root]));
      end;
    end;
    // lo que se deja fuera lo elige el MISMO juez que el paseo (WalkFiles, la mascara
    // de Windows) y el mismo lector de pattern: ninguna regla de mascaras nuestra
    var Excluidos: TArray<string> := [];
    if Params.Exclude.Trim <> '' then
    begin
      if SingleFile then
        Exit(MsgFmt(SR_SEARCH_EXCLUDE_CON_FICHERO_FMT, [Params.Root]));
      var MasksFuera: TArray<string>;
      var MalFuera := MascarasDelPatron(Params.Exclude, MasksFuera, 'exclude');
      if MalFuera <> '' then
        Exit(MalFuera);
      Excluidos := WalkFiles(Params.Root, MasksFuera);
      TArray.Sort<string>(Excluidos);
    end;
    // routine=: solo las lineas de las rutinas de ese nombre (R7 de la 1.38)
    var EnRutina := Params.Routine.Trim;
    if SingleFile and (EnRutina <> '') and not EsRutaDeFuente(Params.Root) then
      Exit(MsgFmt(SR_READ_RUTINA_NO_ES_PASCAL_FMT, [TPath.GetFileName(Params.Root)]));
    var HayEsaRutina := False;
    // los ficheros con una de ese nombre que routine= no mira (SEARCH-013), y donde, los primeros
    const TOPE_SIN_MIRAR = 5;
    var FicherosSinMirar := 0;
    var RutinasSinMirar: TArray<string> := [];
    // (el nombre como lo apunta el lector: 'procedure TBase.Guarda;' buscaba 'guarda;')
    var UltimoTrozoPedido := SinMayusculas(UltimoTrozo(NombreDeRutina(EnRutina)));
    var FueraContados := 0;
    var Contexto := EnsureRange(Params.Context, 0, 10);
    var Targets: TArray<string> := [];
    if SingleFile then
      Targets := [Params.Root]
    else
      Targets := WalkFiles(Params.Root, Masks); // un paseo, cada fichero una vez
    // La MISMA regla que delphi_list, su gemela: los artefactos se filtran
    // sobre la ruta RELATIVA a la raiz, y si quien llama nombro una carpeta
    // de compilacion, es que la quiere ver. Aqui se filtraba la ABSOLUTA y
    // sin consentimiento: buscar en ...\Win64\Release (o en una jaula que
    // cuelga de una carpeta llamada Debug) devolvia cero, en silencio
    // (auditoria 2026-09-21).
    var RaizEnArtefactos := (not SingleFile) and
      SkipIdeArtifacts(IncludeTrailingPathDelimiter(Params.Root));
    // Y lo saltado se CUENTA, como en delphi_list: esconder sin decirlo
    // contestaba "total 0" con medio arbol sin mirar (revision de
    // baterias, 26-sep-2026).
    var Ocultos := Default(THiddenCount);
    var Ilegibles: TArray<string> := [];
    var Grandes: TArray<string> := [];
    // lo que se mira de cada fichero ANTES de buscar en el (LeeParaBuscar), por tandas: varios a la
    // vez si la carpeta es de red (Lsp.Busqueda.VariasALaVez), uno a uno si no
    var Leidos: TArray<TLeidoParaBuscar>;
    var DesdeLeido := 0;
    var Elegidos: TArray<string>;
    SetLength(Elegidos, Length(Targets)); // de una vez: anadir de uno en uno copia la lista cada vez
    var CuantosElegidos := 0;
    for F in Targets do
      begin
        var EnFuera: Integer;
        if TArray.BinarySearch<string>(Excluidos, F, EnFuera) then
        begin
          Inc(FueraContados);
          Continue;
        end;
        // el vault es de las tools vault_*: se esconde CONTADO (H6 de Fable)
        if not SingleFile and InVault(F) then
        begin
          Ocultos.Add(SKIP_VAULT);
          Continue;
        end;
        if not SingleFile and not RaizEnArtefactos then
        begin
          var Motivo := SkipReason(RelToRoot(F, Params.Root), False);
          if Motivo <> '' then
          begin
            Ocultos.Add(Motivo, ExtractFileDir(F)); // su carpeta: LIST-003 la nombra (A10)
            Continue;
          end;
        end;
        Elegidos[CuantosElegidos] := F;
        Inc(CuantosElegidos);
      end;
    SetLength(Elegidos, CuantosElegidos);
    for var IndiceDeF := 0 to High(Elegidos) do
      begin
        F := Elegidos[IndiceDeF];
        if IndiceDeF >= DesdeLeido + Length(Leidos) then
        begin
          DesdeLeido := IndiceDeF;
          Leidos := LeeParaBuscar(Copy(Elegidos, IndiceDeF, (if LectoresPara(F) < 2 then 1 else TANDA_DE_LECTURA)));
        end;
        // UN fichero que no se deja leer no tumba la busqueda de toda la
        // carpeta: se salta y se dice (sexta revision). En la de UN
        // fichero, el fallo es la respuesta.
        try
          // el tope, ANTES de leerlo: uno nombrado a solas se dice; en una
          // carpeta, se salta y se cuenta
          // el de lo que se LEE: de un enlace de fichero, el de lo de detras (EL lector del
          // tamano, HuellaDeFichero). TFile.GetSize daba el del enlace (0) y uno a un .pas de
          // 15 MB se leia entero (Z6#7 de la 1.35, medido). Lo que no se deja preguntar no se
          // lee a ciegas: con el tamano en 0 se leia entero y el tope fallaba ABIERTO (revisor de
          // seguridad de la 1.35). En una carpeta es un ilegible mas (SEARCH-003); nombrado a
          // solas, el fallo es la respuesta
          var Leido := Leidos[IndiceDeF - DesdeLeido];
          Leidos[IndiceDeF - DesdeLeido] := Default(TLeidoParaBuscar); // su texto, una vez
          if Leido.Fallo <> '' then
            raise EInOutError.Create(Leido.Fallo);
          if Leido.Tam > Int64(TOPE_BUSQUEDA_MB) * 1024 * 1024 then
          begin
            if SingleFile then
              Exit(MsgFmt(SR_SEARCH_FICHERO_GRANDE_FMT,
                [MaskDriveText('', F), Leido.Tam div (1024 * 1024), TOPE_BUSQUEDA_MB]));
            Grandes := Grandes + [MaskDriveText('', F)];
            Continue;
          end;
          Text := Leido.Texto;
        except
          if SingleFile then
            raise;
          Ilegibles := Ilegibles + [MaskDriveText('', F)];
          Continue;
        end;
        Inc(FilesScanned);
        // las rutinas del fichero, leidas UNA vez y solo si hacen falta: para mirar solo en la que
        // se pide, o para decir en cual cae un acierto
        var Cuerpos: TArray<TCuerpoPas> := [];
        var CuerposLeidos := False;
        var Suyas: TArray<TCuerpoPas> := [];
        if EnRutina <> '' then
        begin
          if not EsRutaDeFuente(F) or not SinMayusculas(Text).Contains(UltimoTrozoPedido) then
            Continue;
          Cuerpos := CuerposDelFuente(Text);
          CuerposLeidos := True;
          Suyas := RutinasDelNombre(Cuerpos, EnRutina, True);
          // las de ese nombre que NO se miran (una anidada en otra, una rama sin delimitar): se dicen
          var DentroDe: TArray<string>;
          var SinMirar := CabecerasSinMirar(Text, EnRutina, Cuerpos, Suyas, DentroDe);
          if Length(SinMirar) > 0 then
          begin
            Inc(FicherosSinMirar);
            if Length(RutinasSinMirar) < TOPE_SIN_MIRAR then
              RutinasSinMirar := RutinasSinMirar + [MaskDriveText('', F) + ':' +
                (if DentroDe[0] = '' then IntToStr(SinMirar[0] + 1)
                 else MsgFmt(SF_READ_RUTINA_DENTRO_DE_FMT, [SinMirar[0] + 1, DentroDe[0]]))];
          end;
          if Length(Suyas) = 0 then
            Continue;
          HayEsaRutina := True;
        end;
        if not Params.Regex and not SinMayusculas(Text).Contains(Q) then
          Continue;
        Lines := LineasDelTexto(Text); // numeradas como delphi_read (un CR suelto es salto)
        // el after del acierto anterior de ESTE fichero y su linea: el contexto no
        // repite lineas (fila 10 de la revision de mensajes, 1.29.4)
        var PrevDespues: TJSONArray := nil;
        var PrevLinea := -1;
        for I := 0 to High(Lines) do
        begin
          LineText := Lines[I];
          if (EnRutina <> '') and (RutinaDeLaLinea(Suyas, I) = '') then
            Continue;
          // la linea plegada UNA vez: plegarla en cada vuelta era cuadratico en
          // una linea larga con wholeword, que rechaza y sigue (medido en la
          // 1.29: 7 s en 100.000 caracteres, x4 al doblarla)
          var LineaPlegada := '';
          if not Params.Regex then
            LineaPlegada := SinMayusculas(LineText);
          ScanFrom := 1;
          repeat
            if Params.Regex then
            begin
              // una expresion que se dispara (backtracking) agota el limite de
              // pasos del motor: se dice donde, en vez de un cero falso
              case Expr.Busca(LineText, ScanFrom, P, Len) of
                rbNoCasa:
                  Break;
                rbSeRinde:
                  Exit(MsgFmt(SR_SEARCH_REGEX_CARA_FMT, [I + 1, MaskDriveText('', F)]));
              end;
            end
            else
            begin
              P := Pos(Q, LineaPlegada, ScanFrom);
              Len := Length(Q);
            end;
            if P = 0 then
              Break;
            // la palabra entera es la de EL identificador (Lsp.Pascal): con
            // A-Z a mano, el trozo de un nombre que sigue con una enye o un
            // acento contaba como palabra entera (censo del 4-oct-2026)
            if (not Params.WholeWord) or EsIdentificadorEnteroEn(LineText, P, Len) then
            begin
              if Pag.Entra then
              begin
                // el grupo de ESTE fichero: los aciertos de uno van seguidos
                if (Grupo = nil) or (GrupoDe <> F) then
                begin
                  GrupoDe := F;
                  // This tool's answer is exempt from the blanket outbound
                  // filter (the delphi_search note in MaskDriveText): the
                  // organizer masks the folder it writes. Any OTHER path field
                  // added from now on MUST go through MaskDriveText too, or
                  // a real drive letter walks out.
                  Grupo := Lista.Add(F);
                  Hits := TJSONArray.Create;
                  Grupo.AddPair('hits', Hits);
                end;
                Entry := TJSONObject.Create;
                Hits.Add(Entry);
                // The LSP tools want a 0-based line:character, and the hit
                // used to arrive Trim'ed - so the column could not be derived
                // and every navigation cost an extra delphi_read just to
                // count spaces (field 2026-08-25). Now the line travels
                // VERBATIM and the position of the match comes with it.
                PonPosicion(Entry, I, P - 1);
                // en que rutina cae (R7 de la 1.38): con ese nombre la lee delphi_read routine=, sin un
                // tramo a ojo. En CADA acierto: dicho solo al cambiar de rutina ahorraba un 5 % y un
                // modelo pequeno no supo de quien eran los demas (prueba de cliente con Haiku)
                if EsRutaDeFuente(F) then
                begin
                  if not CuerposLeidos then
                  begin
                    Cuerpos := CuerposDelFuente(Text);
                    CuerposLeidos := True;
                  end;
                  var Donde := RutinaDeLaLinea(Cuerpos, I);
                  if Donde <> '' then
                    Entry.AddPair('in', Donde);
                end;
                Entry.AddPair('text', LineText);
                if Contexto > 0 then
                begin
                  // una linea va UNA vez: con dos aciertos cerca, lo de entre los dos
                  // va en el after del primero y el before del segundo empieza tras lo
                  // ya dado (1,28 % de lo que se le mandaba a Hermes; simulado sobre
                  // 1.050 respuestas reales: ni una linea perdida ni repetida)
                  var Desde := System.Math.Max(0, I - Contexto);
                  if PrevDespues <> nil then
                  begin
                    while (PrevDespues.Count > 0) and (PrevLinea + PrevDespues.Count >= I) do
                      PrevDespues.Remove(PrevDespues.Count - 1).Free;
                    Desde := System.Math.Max(Desde, PrevLinea + PrevDespues.Count + 1);
                  end;
                  var Antes := TJSONArray.Create;
                  for var K := Desde to I - 1 do
                    Antes.Add(Lines[K]);
                  Entry.AddPair('before', Antes);
                  var Despues := TJSONArray.Create;
                  for var K := I + 1 to System.Math.Min(High(Lines), I + Contexto) do
                    Despues.Add(Lines[K]);
                  Entry.AddPair('after', Despues);
                  PrevDespues := Despues;
                  PrevLinea := I;
                end;
              end;
              Break; // one hit per line is enough
            end;
            ScanFrom := P + System.Math.Max(Len, 1); // (una coincidencia vacia avanza igual)
          until False;
        end;
      end;
    Pag.Report(Return);
    Return.AddPair('filesScanned', TJSONNumber.Create(FilesScanned));
    // "total 0" se leeria como que el texto no esta en esa rutina
    if (EnRutina <> '') and not HayEsaRutina and (FilesScanned > 0) then
      Return.AddPair('routineNote', MsgFmt(SN_SEARCH_RUTINA_NO_ESTA_FMT, [EnRutina]));
    if FicherosSinMirar > 0 then
      Return.AddPair('notSearchedNote', MsgFmt(SN_SEARCH_RUTINA_SIN_MIRAR_FMT, [FicherosSinMirar, EnRutina,
        string.Join(', ', RutinasSinMirar), (if FicherosSinMirar > Length(RutinasSinMirar)
          then MsgFmt(SF_FILE_Y_MAS_FMT, [FicherosSinMirar - Length(RutinasSinMirar)]) else '')]));
    if FueraContados > 0 then
      Return.AddPair('excluded', TJSONNumber.Create(FueraContados));
    if Length(Ilegibles) > 0 then
      Return.AddPair('unreadableNote', MsgFmt(SN_SEARCH_ILEGIBLES_FMT,
        [Length(Ilegibles), string.Join(', ', Copy(Ilegibles, 0, 5))]));
    if Length(Grandes) > 0 then
      Return.AddPair('bigFilesNote', MsgFmt(SN_SEARCH_GRANDES_FMT,
        [Length(Grandes), TOPE_BUSQUEDA_MB, string.Join(', ', Copy(Grandes, 0, 5))]));
    // un "pattern" que no casa con ningun fichero: "total 0" se leia como
    // "el texto no esta" (delphi_list ya lo decia; verificacion de la
    // tercera ronda)
    // ...y los que casaron pero no se dejaron leer (SEARCH-003) SI casaron: la
    // mascara estaba bien (septima revision)
    if (FilesScanned = 0) and (Length(Ilegibles) = 0) and (FueraContados = 0) and
       (Params.Pattern.Trim <> '') and not SingleFile then
      // enmascarada como lo demas que compone esta tool de eco (su vault_search
      // hermana enseno C:\ con un patron srvd:\, revisor de B-9)
      Return.AddPair('maskNote', MsgFmt(SN_SEARCH_MASK_NO_MATCH_FMT, [MaskDriveText('', Params.Pattern.Trim)]));
    // una query que es un comodin suelto ('*', '*.fmx') busca esos caracteres, no
    // ficheros: un modelo la mando 6 veces creyendo que listaba (D35 de la 1.29.4). Es
    // una forma nuestra, no hay juez: lo que quiso el agente; la nota solo informa
    if not Params.Regex and TRegEx.IsMatch(Params.Query.Trim, '^\*(\.[\w*?]+)?$') then
      Return.AddPair('queryNote', MsgFmt(SN_SEARCH_QUERY_COMODIN_FMT, [Params.Query.Trim, Params.Query.Trim]));
    Ocultos.Report(Return);
    // la lista, detras de los contadores y las notas, como iba
    Lista.Cuelga(Return);
    Result := Return.ToJSON;
  finally
    Lista.Free;
    Return.Free;
    Expr.Free;
  end;
end;

{ TDelphiListTool }

constructor TDelphiListTool.Create;
begin
  inherited;
  FName := 'delphi_list';
  FDescription := SD_WS_LIST;
end;

{ (RelToRoot, la ruta relativa a la raiz del listado en la forma '\seg\' que
  mira SkipIdeArtifacts, vive ahora en Lsp.References con SkipBajoLaRaiz: el
  filtro de artefactos de delphi_list va sobre ESO, no sobre la ruta absoluta -
  nombrar una carpeta de compilacion como raiz es pedir ver dentro (un agente
  persiguio un exe recien compilado 20 llamadas porque Compiled\Win32\Release
  contestaba vacio) -, y los demas recorridos lo usan tambien: M1 del revisor
  de cierre de la 1.18.2.) }

{ delphi_list dirs=true sizes=true (informes de Fable, 26-nov-2026: para decidir
  que mover de casi 10 GB hicieron falta du y find fuera del MCP): de ACarpeta,
  cuantos ficheros, cuantos bytes y la fecha del mas reciente, TODO lo de dentro;
  y aparte cuanto de eso esconde un listado de ficheros con raiz ARaiz (lo
  compilado, la papelera, el vault: casi todo el peso de un proyecto es su
  salida), por la misma pregunta que ese listado (SkipReason, InVault; con la
  raiz dentro de lo compilado, nada se esconde). Por EL paseo de lectura
  (WalkFiles: solo enlaces legibles, ciclos cortados, carpetas ilegibles
  toleradas), y un fichero cuyo tamano no se lee cuenta sin bytes, como en el
  modo ficheros. }
procedure TamanoDeCarpeta(const ACarpeta, ARaiz: string; ARaizEnCompilado: Boolean; AEntrada: TJSONObject);
var
  Ficheros, Ocultos: Integer;
  Bytes, BytesOcultos: Int64;
  Ultima: TDateTime;
begin
  Ficheros := 0;
  Ocultos := 0;
  Bytes := 0;
  BytesOcultos := 0;
  Ultima := 0;
  for var F in WalkFiles(ACarpeta, ['*'], True) do
  begin
    var Tam: Int64 := 0;
    try
      Tam := TFile.GetSize(F);
      var Fecha := TFile.GetLastWriteTime(F);
      if Fecha > Ultima then
        Ultima := Fecha;
    except
      // una ruta pasada del limite clasico no tumba la cuenta (modo ficheros)
    end;
    Inc(Ficheros);
    Inc(Bytes, Tam);
    if InVault(F) or (not ARaizEnCompilado and (SkipReason(RelToRoot(F, ARaiz), False) <> '')) then
    begin
      Inc(Ocultos);
      Inc(BytesOcultos, Tam);
    end;
  end;
  AEntrada.AddPair('files', TJSONNumber.Create(Ficheros));
  AEntrada.AddPair('bytes', TJSONNumber.Create(Bytes));
  if Ocultos > 0 then
  begin
    AEntrada.AddPair('hiddenFiles', TJSONNumber.Create(Ocultos));
    AEntrada.AddPair('hiddenBytes', TJSONNumber.Create(BytesOcultos));
  end;
  if Ultima > 0 then
    AEntrada.AddPair('modified', FechaParaAgente(Ultima));
end;

function TDelphiListTool.ExecuteWithParams(const Params: TDelphiListParams): string;
var
  Return: TJSONObject;
  F, Root, Reason: string;
  Masks: TArray<string>;
  Entry: TJSONObject;
  ShownTrash, ShownMarcas: Integer;
  Ocultos: THiddenCount;
  RootInArtifacts: Boolean;
begin
  Result := ReadPathDenied(Params.Root); // listing may enter the library zone
  if Result <> '' then
    Exit;
  // Canonicalize before walking: otherwise a root carrying "..\" segments is
  // echoed literally in every returned path (field round 4, R4-C).
  try
    Root := TPath.GetFullPath(Params.Root);
  except
    Root := Params.Root;
  end;
  // "No esta" y "no es una carpeta" no son lo mismo, y contestar la primera
  // cuando pasa la segunda manda al agente a buscar un fichero que tiene
  // delante (medido 2026-09-20 sobre README.md).
  Result := CarpetaQueNoEs(Root, FName, SR_WS_DIR_NOT_FOUND_FMT);
  if Result <> '' then
    Exit;
  // Shell-style brace expansion is NOT a mask: *.{pas,dfm} matched nothing
  // silently (field 2026-08-22). Say so instead of returning an empty list.
  // EL lector del pattern, el de delphi_search (MascarasDelPatron): aqui se
  // partia por ';' sin mirar los trozos
  Masks := MascarasPorDefecto;
  if Params.Pattern.Trim <> '' then
  begin
    Result := MascarasDelPatron(Params.Pattern, Masks, 'pattern');
    if Result <> '' then
      Exit;
  end;

  // lo que no va con lo que se lista se dice (Lsp.Guard.ParametroQueNoVa),
  // como en las tools de varios comandos: pattern con dirs=true se ignoraba en
  // silencio (test completo de Opus de la 1.22.0). El modo, como se pide
  // (dirs=false): con el valor suelto el "con que va" decia "goes with: false"
  // (dirigido de Opus de la 1.22.1)
  var Suyos, VaCon: string;
  var Modo := IfThen(Params.Dirs, 'dirs=true', 'dirs=false');
  var Sobra := ParametroQueNoVa(Modo, [
      'dirs=false', 'root pattern dirs includetrash maxresults offset hash',
      'dirs=true', 'root dirs includetrash maxresults offset sizes'],
    ['root', Params.Root, '', 'pattern', Params.Pattern, '',
     'includetrash', IfThen(Params.IncludeTrash, 'true'), '',
     'sizes', IfThen(Params.Sizes, 'true'), '', 'hash', IfThen(Params.Hash, 'true'), '',
     'maxresults', IfThen(Params.MaxResults <> 0, IntToStr(Params.MaxResults)), '500',
     'offset', IfThen(Params.Offset <> 0, IntToStr(Params.Offset)), ''], Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_LIST_NO_VA_CON_MODO_FMT, [Sobra, Modo, Modo, Suyos, VaCon]));
  if Params.Dirs then
  begin
    Return := TJSONObject.Create;
    // la carpeta una vez y sus subcarpetas por su nombre (el organizador):
    // la raiz repetida en cada una era el 80% de la respuesta (6-oct-2026)
    var ListaDirs := TListaDeFicheros.Create('dirs');
    // por paginas, como su hermana delphi_search: cortaba en 500 y las de
    // detras no se alcanzaban
    var PagDirs := PaginaDe(Params.Offset, Params.MaxResults, PAGINA_LIST, PAGINA_LIST);
    Ocultos := Default(THiddenCount);
    try
      // A root already inside artifact territory was asked for by name:
      // hiding its Debug/Release children would recreate the trap.
      RootInArtifacts := SkipIdeArtifacts(IncludeTrailingPathDelimiter(Root));
      // por EL enumerador de un nivel: una carpeta que no se deja listar salia como vacia (total 0) y en el
      // modo de ficheros se decia (GUARD-040; A6 de cierre-1-37-0)
      for var Entrada in EntradasConDatos(Root, True) do
      begin
        if not Entrada.EsCarpeta then
          Continue;
        F := Entrada.Ruta;
        if InVault(F) then
        begin
          Ocultos.Add(SKIP_VAULT); // contado, como lo demas (H6 de Fable)
          Continue;
        end;
        // These were skipped WITHOUT being counted, so a folder holding .git
        // and __delphi-patch answered "total: 1" and said nothing about the
        // other two (measured 2026-08-25). Silence is not the same as saying
        // there is nothing there.
        // El motivo lo pone SkipReason, el mismo que en el modo ficheros:
        // aqui habia tres reglas a mano y cada una contaba en otro cajon
        // (__delphi-temp como compilacion, __history como papelera, .vs
        // como git, Win64 en ninguno; revision de baterias, 26-sep-2026).
        var Nombre := TPath.GetFileName(F);
        Reason := SkipReason(RelToRoot(F, Root) + '\', Params.IncludeTrash);
        if RootInArtifacts and (Reason = SKIP_ARTIFACTS) and
           not Nombre.StartsWith('__') then
          Reason := '';
        // Explorador: las carpetas de otras herramientas (.vs, .github,
        // .idea) tampoco salen en este modo; la papelera, si se pidio
        // (__pycache__ es compilado: lo esconde SkipReason en los dos modos).
        if (Reason = '') and (Nombre.StartsWith('.') or Nombre.StartsWith('__')) and
           (SkipReason(RelToRoot(F, Root) + '\', False) <> SKIP_TRASH) then
          Reason := SKIP_FOLDERS;
        if Reason <> '' then
        begin
          Ocultos.Add(Reason, F); // la carpeta escondida misma: LIST-003 la nombra (A10)
          Continue;
        end;
        if PagDirs.Entra then
          if Params.Sizes then
            TamanoDeCarpeta(F, Root, RootInArtifacts, ListaDirs.Add(F))
          else
            ListaDirs.AddNombre(F);
      end;
      if Params.Sizes then
        Return.AddPair('sizesNote', MsgText(SN_LIST_SIZES));
      PagDirs.Report(Return);
      // el recorte se dice, como en el modo ficheros (callaba)
      if PagDirs.HayMas then
        Return.AddPair('shownNote', PagDirs.NotaDeRecorte(SN_LIST_DIRS_CAPPED_FMT));
      // ninguna subcarpeta y si ficheros: se dice (total:0 a secas parecia
      // una carpeta vacia; Flash, 1.20)
      if PagDirs.Total = 0 then
      begin
        var NFicheros := Length(TDirectory.GetFiles(Root));
        if NFicheros > 0 then
          // 'note' ya puede llevarlo Ocultos (LIST-012): una clave propia
          Return.AddPair('filesNote', MsgFmt(SN_LIST_DIRS_SOLO_FICHEROS_FMT, [MsgCuenta(SF_CUENTA_FICHEROS, NFicheros)]));
      end;
      Ocultos.Report(Return);
      ListaDirs.Cuelga(Return);
      Result := Return.ToJSON;
    finally
      ListaDirs.Free;
      Return.Free;
    end;
    Exit;
  end;
  Return := TJSONObject.Create;
  // la carpeta una vez y debajo sus ficheros (el organizador): la ruta
  // repetida en cada entrada era el 42% de una pagina (6-oct-2026)
  var Lista := TListaDeFicheros.Create;
  // por paginas, y lo que no cabe dice DONDE esta (byFolder): las 500
  // primeras de la raiz de referencia de un ERP eran copias de backups\ y lo
  // vivo no se alcanzaba (Hermes, 5-oct-2026)
  var Pag := PaginaDe(Params.Offset, Params.MaxResults, PAGINA_LIST, PAGINA_LIST);
  var PorCarpeta := Default(TPorCarpeta);
  Ocultos := Default(THiddenCount);
  ShownTrash := 0;
  ShownMarcas := 0;
  RootInArtifacts := SkipIdeArtifacts(IncludeTrailingPathDelimiter(Root));
  try
    // Un paseo con todas las mascaras: cada fichero sale UNA vez aunque dos
    // mascaras casen con el ("*;*.pas") o la papelera lo vea dos veces
    var Limpias := Recortados(Masks);
      for F in WalkFiles(Root, Limpias, Params.IncludeTrash) do
      begin
        // The vault is the vault_* tools' business, even when it sits inside a
        // root: listing its notes would invite edits behind its back. Counted,
        // like everything else that is hidden (H6 de Fable)
        if InVault(F) then
        begin
          Ocultos.Add(SKIP_VAULT);
          Continue;
        end;
        // The advice was "pass that folder as root", and it only worked for
        // the DEEPEST one: asking for Win64 still hid everything, because the
        // path relative to the root still said "\debug\". If the caller
        // named a build folder, the caller means it (measured 2026-08-25).
        if RootInArtifacts then
          Reason := ''
        else
          Reason := SkipReason(RelToRoot(F, Root), Params.IncludeTrash);
        if Reason <> '' then
        begin
          Ocultos.Add(Reason, ExtractFileDir(F)); // su carpeta: LIST-003 la nombra (A10)
          Continue;
        end;
        var Entra := Pag.Entra;
        PorCarpeta.Add(F, Root);
        // Con includetrash la papelera entra en el listado y deja de contarse
        // como oculta; el lector sigue queriendo saber cuantas de las entradas
        // son copias y cuantas ficheros vivos (Hermes, 2026-09-22).
        // ...copias: la marca de dueno de una copia (.by) no es otra copia
        // (septima revision)
        // ...por EL lector de la papelera, sobre la ruta entera: con la raiz
        // DENTRO de una papelera, la ruta relativa ya no la nombraba y sus
        // copias se contaban como vivas (Opus en Hermes, 1.22.2)
        if Params.IncludeTrash and EnPapelera(F) then
          if EsMarcaDeDueno(F) then
            Inc(ShownMarcas)
          else
            Inc(ShownTrash);
        if Entra then
        begin
          Entry := Lista.Add(F);
          // Size/date can fail on paths past the classic length limit (the
          // Android NDK is full of them) - measured: one such file aborted
          // the whole listing. The entry still goes out, just without them.
          try
            Entry.AddPair('size', TJSONNumber.Create(TFile.GetSize(F)));
            Entry.AddPair('modified',
              FechaParaAgente(TFile.GetLastWriteTime(F)));
          except
            Entry.AddPair('note', MsgText(SN_WS_SIZE_DATE_UNAVAILABLE));
          end;
          // hash=true: su SHA-256, leido por LA puerta de leer (un enlace duro
          // con un nombre que no se lee, GUARD-042, no se abre), con la cache
          // de los sellos (Lsp.ShaCache): dos ficheros son el mismo si su sha
          // lo es, no su tamano (informes de Fable, 26-nov-2026)
          if Params.Hash then
          begin
            var Neg := LugarDeLecturaDenegado(F, [ltJaula]);
            if Neg = '' then
              try
                Entry.AddPair('sha256', CachedFileSha256(F));
              except
                on E: Exception do
                  Neg := E.Message;
              end;
            if Neg <> '' then
              Entry.AddPair('sha256Note', PrimerTrozo(Neg, [#10]).Trim);
          end;
        end;
      end;
    Pag.Report(Return);
    if ShownTrash + ShownMarcas > 0 then
    begin
      Return.AddPair('shownTrash', TJSONNumber.Create(ShownTrash));
      // las marcas, en su campo tambien: solo estaban dentro del texto
      Return.AddPair('shownMarkers', TJSONNumber.Create(ShownMarcas));
      Return.AddPair('trashNote', MsgFmt(SN_LIST_SHOWN_TRASH_FMT,
        [Pag.Total, ShownTrash, ShownMarcas]));
    end;
    // Una sola nota de lo que falta: con mas de 500 salian DOS claves
    // "shownNote" en el mismo objeto (revision 27-sep-2026)
    if Pag.HayMas then
    begin
      Return.AddPair('shownNote', Pag.NotaDeRecorte(SN_LIST_CAPPED_FMT));
      PorCarpeta.Report(Return);
    end;
    // Say WHICH, because "42 hidden" plus the wrong reason sends the reader
    // hunting for build output that is not there (measured 2026-08-25).
    Ocultos.Report(Return);
    // Without "pattern" only Delphi files are listed. That is a filter, and a
    // filter nobody mentioned reads as "there is nothing else here".
    if Params.Pattern.Trim = '' then
      Return.AddPair('maskNote', MsgText(SN_LIST_DEFAULT_MASK))
    // ...y "no caso con nada" solo si no se escondio nada: con *.pyc los 125
    // de __pycache__ casaban, salian contados en LIST-003 y esta nota decia
    // a la vez que la mascara no habia casado (en vivo, 6-oct-2026)
    else if (Pag.Total = 0) and (Ocultos.Total = 0) then
    begin
      // Solo el primer nivel, que es barato y basta para probar que la
      // carpeta no esta vacia: recorrerla entera otra vez para dar una cifra
      // mas bonita seria pagar dos veces el paseo justo en el caso malo.
      var Cuantas := 0;
      try
        Cuantas := Length(EntradasDeCarpeta(Root));
      except
        Cuantas := 0;
      end;
      if Cuantas > 0 then
        Return.AddPair('maskNote', MsgFmt(SN_LIST_MASK_NO_MATCH_FMT,
          [Params.Pattern.Trim, Cuantas]));
    end;
    Lista.Cuelga(Return);
    Result := Return.ToJSON;
  finally
    Lista.Free;
    Return.Free;
  end;
end;

{ TDelphiInstallsTool }

constructor TDelphiInstallsTool.Create;
begin
  inherited;
  FName := 'delphi_installs';
  FDescription := SD_WS_INSTALLS;
end;

function TDelphiInstallsTool.ExecuteWithParams(const Params: TDelphiInstallsParams): string;
var
  Return: TJSONObject;
  Arr: TJSONArray;
  Entry: TJSONObject;
  Info, Active: TRadStudioInfo;
  All: TArray<TRadStudioInfo>;
begin
  All := DiscoverAllRadStudios;
  Active := DiscoverRadStudio;
  Return := TJSONObject.Create;
  try
    Return.AddPair('total', TJSONNumber.Create(Length(All)));
    // la del servidor: sin ella no arranca (ExigeElDelphiDelServidor)
    Return.AddPair('activeForLsp', Active.Version);
    // la que fija su settings.ini ([Server] DelphiVersion; el servidor la
    // escribe al arrancar si no estaba)
    if ServerDelphiVersion <> '' then
      Return.AddPair('requested', ServerDelphiVersion);
    // el update que declara el operador ([Server] DelphiUpdate): hoy no
    // decide nada, es la prevision para lo que traiga uno concreto
    if ServerDelphiUpdate <> '' then
      Return.AddPair('requestedUpdate', ServerDelphiUpdate);
    Arr := TJSONArray.Create;
    Return.AddPair('installs', Arr);
    for Info in All do
    begin
      Entry := TJSONObject.Create;
      Arr.AddElement(Entry);
      Entry.AddPair('version', Info.Version);
      // lo que la instalacion dice de si misma (registro y bds.exe), nada
      // compuesto aqui: ausente = no lo tenemos
      if Info.ProductName <> '' then
        Entry.AddPair('name', Info.ProductName);
      if Info.DelphiName <> '' then
        Entry.AddPair('personality', Info.DelphiName);
      if Info.Edition <> '' then
        Entry.AddPair('edition', Info.Edition);
      // el texto que apunto su instalador: una etiqueta para el operador
      if Info.InstalledUpdate <> '' then
        Entry.AddPair('installedUpdate', Info.InstalledUpdate);
      if Info.Build <> '' then
        Entry.AddPair('build', Info.Build);
      Entry.AddPair('rootdir', Info.RootDir);
      Entry.AddPair('delphilsp', TJSONBool.Create(Info.DelphiLspExe <> ''));
      Entry.AddPair('msbuild', TJSONBool.Create(Info.RsVarsBat <> ''));
      Entry.AddPair('active', TJSONBool.Create(
        (Info.Version = Active.Version) and (Info.Version <> '')));
    end;
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

var
  GArranque: TDateTime; // cuando empezo a vivir ESTE proceso

{ Cuanto lleva en marcha, en algo que se lee de un vistazo. }
function TiempoEnMarcha(const ADesde: TDateTime): string;
var
  Segs: Int64;
begin
  Segs := SecondsBetween(Now, ADesde);
  if Segs < 60 then
    Exit(MsgFmt(SF_WS_UPTIME_S_FMT, [Segs]));
  if Segs < 3600 then
    Exit(MsgFmt(SF_WS_UPTIME_M_S_FMT, [Segs div 60, Segs mod 60]));
  if Segs < 86400 then
    Exit(MsgFmt(SF_WS_UPTIME_H_M_FMT, [Segs div 3600, (Segs mod 3600) div 60]));
  Result := MsgFmt(SF_WS_UPTIME_D_H_FMT, [Segs div 86400, (Segs mod 86400) div 3600]);
end;

{ QUIEN esta contestando: version, como se arranco este proceso y cuanto lleva
  vivo. Ninguna tool lo decia: la version vivia en el titulo de la bandeja y
  dentro de un delphi_report, asi que comprobar un despliegue obligaba a mirar
  el proceso DESDE FUERA del MCP (medido el 2026-09-20 usando el servidor como
  agente). Esto es autoconocimiento, no listar procesos: nada de aqui sale de
  este proceso. }
{ Con que cuenta de Windows corre ESTE proceso. No es curiosidad: el IDE guarda
  su Library Path, sus paquetes, sus SDK y sus perfiles en HKCU, asi que un
  servicio instalado con la cuenta por defecto (LocalSystem) arranca, contesta,
  dice activeDelphi y falla con F2613 en cuanto un proyecto toca un componente
  instalado (medido el 2026-09-20: 11 raices de biblioteca como el usuario del
  IDE, 1 como LocalSystem). Estaba escrito en el README y en ningun sitio que
  el servidor pudiera DECIR. }
function CuentaDelProceso(out AEsSistema: Boolean): string;
begin
  // DOMINIO\cuenta por el SID del proceso (Lsp.Sandbox): con USERDOMAIN del entorno
  // salia el dominio que dijera quien lanzo el proceso (revisor del paisaje, 13)
  Result := CuentaDeEsteProceso;
  if Result = '' then
    Result := NombreDeEstaCuenta;
  // el juez es el SID, que no depende del idioma de Windows ni del entorno
  // (P11 del revisor: por el nombre de la cuenta y el texto de USERPROFILE)
  AEsSistema := SidDeEstaCuenta = SID_DE_LOCALSYSTEM;
end;

{ En que MAQUINA corre ESTE proceso. Con dos servidores del mismo nombre y
  version (28-sep-2026: el 13.1 de este PC y el 13.2 de la VM, mismo token)
  ninguna respuesta decia cual contestaba: serverInfo identico, el workspace
  con el mismo nombre y la cuenta como unica pista. Es el dato que los separa.
  GetComputerName es el lector oficial (el nombre NetBIOS, el mismo que
  USERDOMAIN muestra sin dominio); COMPUTERNAME solo de reserva. }
function NombreDeMaquina: string;
var
  Buf: array[0..256] of Char;
  Len: DWORD;
begin
  Len := Length(Buf);
  if GetComputerName(Buf, Len) then
    Result := Buf
  else
    Result := GetEnvironmentVariable('COMPUTERNAME');
end;

procedure AnadirFichaDelServidor(ADestino: TJSONObject);
var
  Srv: TJSONObject;
  Modo, Transporte, P: string;
  I: Integer;
begin
  // Lo fija el .dpr en la rama que elige al arrancar: releer la linea de
  // ordenes aqui, con otras reglas, decia transport=http con un "/http"
  // suelto sirviendo por stdio (segunda revision, 27-sep-2026)
  Modo := GModoServidor;
  Transporte := GTransporteServidor;
  Srv := TJSONObject.Create;
  ADestino.AddPair('server', Srv);
  Srv.AddPair('version', SERVER_VERSION);
  Srv.AddPair('mode', Modo);
  Srv.AddPair('transport', Transporte);
  Srv.AddPair('pid', TJSONNumber.Create(GetCurrentProcessId));
  Srv.AddPair('exe', ParamStr(0));
  Srv.AddPair('startedAt', FechaParaAgente(GArranque));
  Srv.AddPair('uptime', TiempoEnMarcha(GArranque));
  // El ini se lee UNA vez al arrancar y no se recarga en caliente (decision
  // de David, 24-sep-2026: cambiar la jaula bajo sesiones vivas es una
  // superficie nueva). Lo que si se dice es que el fichero en disco es mas
  // nuevo que el que tiene cargado: lo tocado no esta cargado, hay que
  // reiniciar. Lo decide Lsp.Settings, el dueno del ini, que sabe lo que
  // escribio el mismo.
  var IniEn: TDateTime;
  if SettingsIniMasNuevoQueElCargado(IniEn) then
  begin
    // como se reinicia ESTE proceso: el servicio por sc.exe, la bandeja
    // saliendo de ella, uno de consola su cliente
    var Reinicio := MsgText(SF_SERVER_REINICIO_SERVICIO);
    if Modo = MODO_BANDEJA then
      Reinicio := MsgText(SF_SERVER_REINICIO_BANDEJA)
    else if Modo = MODO_CONSOLA then
      Reinicio := MsgText(SF_SERVER_REINICIO_CONSOLA);
    Srv.AddPair('settingsChangedNote', MsgFmt(SN_SERVER_INI_CHANGED_FMT,
      [FechaParaAgente(IniEn), FechaParaAgente(GArranque), Reinicio]));
  end;
  // ...y si el que esta no se pudo leer: nada de el esta en vigor (David,
  // 9-oct-2026: cerrado y nunca callado; lo decide Lsp.Settings)
  if IniSinLeer <> '' then
    Srv.AddPair('settingsUnreadable', IniSinLeer);
  // La maquina y la cuenta, juntas: son lo que distingue dos despliegues del
  // mismo binario (el mismo dato va en serverInfo.host, por Lsp.Host).
  Srv.AddPair('host', NombreDeMaquina);
  var EsSistema: Boolean;
  Srv.AddPair('account', CuentaDelProceso(EsSistema));
  if EsSistema then
    Srv.AddPair('accountWarning', MsgText(SN_SERVER_LOCALSYSTEM));
  // Cuantos parametros vigila el suelo de la jaula en la puerta. Un cero
  // aqui es un suelo muerto, y siendo redundante nadie mas lo notaria.
  Srv.AddPair('jailedParams', TJSONNumber.Create(ServerPathParamCount));
  // Sesiones HTTP vivas y cuando caducan: lo primero que mira un operador
  // cuando un agente dice que "le han cerrado la sesion". En stdio, 0.
  Srv.AddPair('sessions', TJSONNumber.Create(LiveSessionCount));
  Srv.AddPair('sessionTimeoutMinutes', TJSONNumber.Create(SessionTimeoutMinutes));
  // Mail waiting in NAMED agent boxes. It lives here, in the orientation
  // call, and nowhere else: it is server state, not a message for whoever is
  // asking. Announced at the end of EVERY tool answer it was 90 bytes of
  // noise about other people's post - unreadable and unclearable by the
  // reader, so it never went away (measured 2026-09-20).
  var Correo := DirectedMessagesPending;
  if Correo > 0 then
    Srv.AddPair('mailboxes', TJSONNumber.Create(Correo));
end;

{ TDelphiWorkspaceTool }

constructor TDelphiWorkspaceTool.Create;
begin
  inherited;
  FName := 'delphi_workspace';
  FDescription := MsgFmt(SD_WS_WORKSPACE_FMT, [MsgText(SF_VIRTUAL_DRIVES)]);
end;

function TDelphiWorkspaceTool.ExecuteWithParams(const Params: TDelphiWorkspaceParams): string;
var
  Return: TJSONObject;
  RootsArr: TJSONArray;
  R: string;
  Roots: TArray<string>;
  Info: TRadStudioInfo;
begin
  Return := TJSONObject.Create;
  try
    Return.AddPair('note', MsgFmt(SN_WORKSPACE_NOTE_FMT, [ONinguno(UnidadesServidas)]));
    Roots := WorkspaceRoots;
    RootsArr := TJSONArray.Create;
    Return.AddPair('roots', RootsArr);
    // La raiz que es la unidad entera sale CON su barra (srvn:\), que es lo
    // que el agente puede devolver: sin ella - "srvn:" - la respuesta era
    // GUARD-021, y para Windows "N:" a secas es otra carpeta (1.9.0,
    // SinBarraFinal).
    // Aqui NO se enmascara nada. El enmascarado es UN solo punto de salida
    // (MaskDriveText, montado como ResultFilter en Lsp.Host) y esa es la
    // arquitectura: un sitio, una regla. La primera version de este arreglo
    // (20-sep-2026) apano el sintoma AQUI - le ponia una barra final a una
    // raiz de unidad entera para que "D:" tuviera la forma que el
    // enmascarador sabia reconocer - y eso dejo la fuga viva en todas las
    // demas tools, que echoan rutas en sus negativas. La regla central ya
    // cubre "D:" a secas; parchear los emisores uno a uno es exactamente
    // como sobrevive esta clase de fallo.
    for R in Roots do
      RootsArr.Add(SinBarraFinal(R));
    // Proyectos de REFERENCIA (ReadOnlyRoots): se leen, nunca se escriben,
    // no son raices (la jaula de escritura no los ve) y mandan sobre Roots.
    if Length(WorkspaceReadOnlyRoots) > 0 then
    begin
      var RefArr := TJSONArray.Create;
      Return.AddPair('readOnlyRoots', RefArr);
      for R in WorkspaceReadOnlyRoots do
        RefArr.Add(SinBarraFinal(R));
      Return.AddPair('readOnlyRootsNote', MsgText(SN_WORKSPACE_REFERENCE_NOTE));
    end;
    // Las declaradas que el servidor no alcanza AHORA, con su motivo (sin
    // salir a la red: MotivoRaizNoDisponible). Una referencia en una letra
    // sin montar salia aqui como si estuviera, y el agente se estrellaba
    // contra WS-008 en cada tool (Hermes, 5-oct-2026).
    var NoEstan: TJSONArray := nil;
    for var NoEsta in RaicesNoDisponibles(Roots + WorkspaceReadOnlyRoots) do
    begin
      if NoEstan = nil then
      begin
        NoEstan := TJSONArray.Create;
        Return.AddPair('unavailableRoots', NoEstan);
      end;
      var Una := TJSONObject.Create;
      NoEstan.AddElement(Una);
      Una.AddPair('root', NoEsta.Raiz);
      Una.AddPair('reason', NoEsta.Motivo);
    end;
    if NoEstan <> nil then
      Return.AddPair('unavailableRootsNote', MsgText(SN_WS_RAICES_NO_DISPONIBLES));
    if ModoLocalCerrado <> '' then
      // el modo local cerrado al cargar: decia "may look at any path" y cada
      // llamada contestaba GUARD-030 (segunda revision de la 1.9.0)
      Return.AddPair('jail', MsgFmt(SF_WS_JAIL_CERRADA_FMT, [ModoLocalCerrado]))
    else if Length(Roots) = 0 then
      // Sin Roots solo queda el proceso local sin token: mira, no toca. Decir
      // "unrestricted" al lado de access=read-only era contradecirse (22-sep).
      Return.AddPair('jail', MsgText(SF_WS_JAIL_NONE))
    else
      Return.AddPair('jail', 'active');
    // El NOMBRE de la seccion [Workspace.<nombre>] que autentico esta
    // sesion. Ninguna tool lo decia y el operador no podia saber que seccion
    // del ini es la de cada agente (Hermes, 2026-09-23): CurrentWorkspaceName
    // existia desde v0.98 "para delphi_workspace" y nadie la llamaba.
    if CurrentWorkspaceName <> '' then
      Return.AddPair('workspace', CurrentWorkspaceName);
    // ...y el nombre de ESTE agente, el de su carpeta en delphi_messages y
    // delphi_report (el que declaro su cliente o el agent= de la llamada): solo
    // lo decia el buzon, y Hermes no sabia que el suyo era "hermes-agent"
    // (P11 de la 1.29.1). EL lector, el mismo de las dos (AgenteDeLaLlamada)
    var Agente := AgenteDeLaLlamada('');
    if Agente <> '' then
      Return.AddPair('agent', Agente);
    // What may be READ beyond the roots: the RAD Studio installations, the
    // IDE library search paths and the GetIt catalog repositories. Announced
    // because "anything outside is refused" was not the whole truth for
    // reading tools (field round 4, R4-B).
    // COMPRESSED to the unique top-level trees: the raw list is ~145
    // registered folders and cost every agent ~3.5k tokens on its FIRST
    // call of every session (measured 2026-08-24 while hunting what filled
    // a local model's context). Subfolders of an announced tree add a
    // counter, not a line.
    var ExtraArr := TJSONArray.Create;
    Return.AddPair('readableExtra', ExtraArr);
    var Fuera: TArray<string> := nil;
    for R in LibraryReadRoots do
    begin
      var Full := IncludeTrailingPathDelimiter(R);
      // una carpeta de la biblioteca que es raiz (o esta dentro de una) no
      // es "lo que se lee FUERA de las raices": ya sale en roots y la jaula
      // la mira antes. Salia en las dos listas, con la nota de que nadie
      // escribe en ella, y el agente la daba por de solo lectura (Fable, VM,
      // 27-nov-2026). EL juez de rutas, el mismo con el que se recogen abajo
      var EsDeUnaRaiz := False;
      for var Raiz in Roots do
        if RutaDentroDe(Raiz, Full) then
        begin
          EsDeUnaRaiz := True;
          Break;
        end;
      if not EsDeUnaRaiz then
        Fuera := Fuera + [Full];
    end;
    // las subcarpetas de una ya anunciada suman a su contador, no a una linea
    // (EL que las recoge, Lsp.Rutas; aqui a mano ponia a cero la cuenta de
    // otra: VM, 28-nov-2026)
    var Cimas: TArray<string>;
    var Cuentas: TArray<Integer>;
    RecogeEnLasDeArriba(Fuera, Cimas, Cuentas);
    for var I := 0 to High(Cimas) do
      if Cuentas[I] > 0 then
        ExtraArr.Add(MsgFmt(SF_WS_SUBCARPETAS_REGISTRADAS_FMT,
          [SinBarraFinal(Cimas[I]), Cuentas[I]]))
      else
        ExtraArr.Add(SinBarraFinal(Cimas[I]));
    if LibraryZoneEnabled then
      Return.AddPair('readableExtraNote', MsgText(SN_WS_READONLY_TERRITORY))
    else
      Return.AddPair('readableExtraNote', MsgText(SN_WORKSPACE_LIBZONE_OFF));
    if IsReadOnlyNow then
      Return.AddPair('access', 'read-only')
    else
      Return.AddPair('access', 'read-write');
    // el VAULT de este workspace, si lo tiene y sus tools se anuncian: lo dicen las
    // instrucciones del servidor, pero un cliente con tools diferidas no las ensena.
    // En el arnes de 92 preguntas de Hermes con qwen3.8-flash-next (5-dic-2026) el
    // vault se uso 0 veces y esta era la primera llamada en 78: no lo decia.
    // Lo que se ANUNCIA, por EL juez de tools/list (ToolHiddenFromList: lo declarado,
    // sin ir al disco; de escritura si se anuncian las de escritura). Miraba la carpeta
    // dos veces (VaultConfigured, VaultWritable): un vault en una unidad caida hacia
    // esperar a la primera llamada de cada sesion (revisor del paisaje de la 1.31.1)
    if not ToolHiddenFromList('vault_read') then
      Return.AddPair('vault', MsgFmt(SN_WS_VAULT_FMT,
        [IfThen(not ToolHiddenFromList('vault_append'), 'read-write', 'read-only')]));
    Info := DiscoverRadStudio;
    if Info.Found then
    begin
      Return.AddPair('activeDelphi', Info.Version);
      // El numero de BDS no le dice nada a un agente; el nombre si, y sin
      // el no puede buscar documentacion de SU version (David, 22-sep-2026).
      // Todo sale de la instalacion misma (registro, bds.exe): lo que no
      // este ahi no se inventa.
      if Info.ProductName <> '' then
        Return.AddPair('activeDelphiName', Info.ProductName);
      if Info.DelphiName <> '' then
        Return.AddPair('activeDelphiPersonality', Info.DelphiName);
      if Info.Edition <> '' then
        Return.AddPair('activeDelphiEdition', Info.Edition);
      if Info.Build <> '' then
        Return.AddPair('activeDelphiBuild', Info.Build);
      Return.AddPair('activeDelphiRoot', Info.RootDir);
    end
    else
      Return.AddPair('activeDelphi', '');
    // La version que fija su settings.ini ([Server] DelphiVersion): un
    // servidor es un Delphi y sin el no arranca (5-oct-2026).
    if ServerDelphiVersion <> '' then
      Return.AddPair('delphiVersionRequested', ServerDelphiVersion);
    // el update que declara el operador ([Server] DelphiUpdate=13.2): hoy
    // no decide nada, es la prevision para lo que traiga uno concreto
    if ServerDelphiUpdate <> '' then
      // ...con el nombre de su hermano delphiVersionRequested (1.33: era delphiUpdate,
      // y delphi_installs dice requestedUpdate/installedUpdate)
      Return.AddPair('delphiUpdateRequested', ServerDelphiUpdate);
    AnadirFichaDelServidor(Return);
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ TDelphiProjectsTool }

constructor TDelphiProjectsTool.Create;
begin
  inherited;
  FName := 'delphi_projects';
  FDescription := SD_WS_PROJECTS;
end;

{ The git repository a path belongs to: the nearest folder upwards with its
  .git (Mcp.Tools.Git.TieneGit, a folder or a worktree's file), '' when none.
  An agent arriving cold has to know whether what it is about to edit is
  under version control and on which branch BEFORE it edits: asking for it
  cost a call and some guessing (field round 7). The branch is git's answer
  (RamaDelRepo), once per repo: read from .git\HEAD by hand it cut fix/x to x
  and gave none in a linked worktree. }
function RepoOf(const APath: string): string;
var
  Dir: string;
begin
  Result := '';
  Dir := APath;
  if TFile.Exists(Dir) then
    Dir := TPath.GetDirectoryName(Dir);
  for var D in Ancestros(Dir) do
  begin
    if not TDirectory.Exists(D) then
      Break;
    // el repo mas cercano; uno cuya raiz no se lee (por encima de las raices)
    // no se nombra: era una carpeta de fuera en la respuesta, y delphi_git lo
    // niega igual (GIT-041; quinta ronda de Fable)
    if TieneGit(D) then
    begin
      if ReadPathDenied(D, True) <> '' then
        Exit('');
      Exit(D);
    end;
  end;
end;

{ The folders a .dproj adds to its unit search path, resolved and only when
  they exist. Not the whole compiler path - just what makes a project see
  sources that are not its own. }
function ProjectSearchDirs(const ADproj: string): TArray<string>;
var
  Xml: string;
  L: TStringList;
begin
  Result := nil;
  try
    Xml := LeeTexto(ADproj, [ltJaula]);
  except
    Exit;
  end;
  L := TListaDeRutas.Create; // como las compara NTFS: el locale juntaba dos (Lsp.Rutas)
  try
    L.Duplicates := dupIgnore;
    L.Sorted := True;
    for var R in RutasDeBusqueda(ADproj, Xml) do
      // la jaula PRIMERO, que niega un UNC ajeno por texto: mirar antes si
      // existe conectaba por SMB con el host del search path de un .dproj (P2
      // del revisor del paisaje de la 1.29, medido: 21 s con \\192.0.2.1)
      if (R.Carpeta <> '') and (ReadPathDenied(R.Carpeta) = '') and
         TDirectory.Exists(R.Carpeta) then
        L.Add(R.Carpeta);
    Result := L.ToStringArray;
  finally
    L.Free;
  end;
end;

{ Los proyectos bajo ARaiz; en AOcultas, cuantas carpetas no se han mirado: copias, artefactos,
  temporales, .git y el vault. NO se entra en ellas, y se dice cuantas son. Se recorrian enteras
  para contar los .dproj que escondian: en un NAS, 15.605 carpetas de 17.612, y la respuesta tardaba
  66 y 100 s, con el cliente ya rendido (uso real, dic-2026) }
function ProyectosBajo(const ARaiz: string; out AOcultas: Integer): TArray<string>;
var
  Cuantas: Integer;
begin
  Cuantas := 0;
  // UN paseo con las dos mascaras (8.3 de la 1.18.0): eran dos, uno por
  // extension, y los .groupproj de una carpeta salian lejos de sus .dproj
  var Mascaras := MascarasDe(PROJECT_EXTS);
  // Si quien llama NOMBRA la papelera (o una carpeta de artefactos) como
  // raiz, es que la quiere: misma regla que delphi_list. Apuntar aqui a
  // __delphi-patch contestaba total 0 teniendo dos .dproj dentro - "no
  // hay nada" cuando la verdad era "hay, y no te los enseno".
  if SkipIdeArtifacts(IncludeTrailingPathDelimiter(ARaiz)) then
    Result := WalkFiles(ARaiz, Mascaras)
  else
    Result := WalkBajoLaRaiz(ARaiz, Mascaras, nil,
      function(const ACarpeta: string): Boolean
      begin
        Result := InVault(IncludeTrailingPathDelimiter(ACarpeta));
      end,
      // Contadas, no tragadas: un cero sin explicacion es la mentira
      // que llevamos todo el dia quitando de este servidor.
      procedure(const ACarpeta: string)
      begin
        Inc(Cuantas);
      end);
  AOcultas := Cuantas;
end;

function TDelphiProjectsTool.ExecuteWithParams(const Params: TDelphiProjectsParams): string;
var
  Return: TJSONObject;
  Roots: TArray<string>;
  RootDir, F, Filt: string;
  Entry: TJSONObject;
  Repo: string;
  Ocultas: Integer;
begin
  if Params.Root <> '' then
  begin
    Result := ReadPathDenied(Params.Root); // listar es leer: una referencia vale
    if Result <> '' then
      Exit;
    Roots := TArray<string>.Create(Params.Root);
  end
  else
  begin
    // The jail's own list (env DELPHI_MCP_ROOTS or settings.ini) - the ONE
    // source of truth. This tool used to re-read the ini itself and a server
    // configured by environment variable answered "no roots configured"
    // while every other tool was correctly jailed (measured 2026-08-24).
    Roots := WorkspaceRoots;
    // el modo local cerrado no tiene raices, y lo dice con SU motivo: "no
    // roots configured" mandaba a configurarlas (tercera revision, 1.9.0)
    Result := NegativaDeCierre;
    if Result <> '' then
      Exit;
    if Length(Roots) = 0 then
      Exit(MsgText(SR_WS_NO_ROOT_GIVEN));
    // ...y los proyectos de REFERENCIA, marcados abajo como readOnly. Si se
    // solapan (una raiz dentro de una referencia o al reves) se recorre UNA
    // vez: la referencia manda y la marca sale por fichero.
    var Unicas: TArray<string> := nil;
    for var Rz in Roots do
      if ReadOnlyRootOf(Rz) = '' then
        Unicas := Unicas + [Rz];
    for var Rf in WorkspaceReadOnlyRoots do
    begin
      var Dentro := False;
      for var Rz in Unicas do // solo las raices que siguen vivas: una en los dos sitios entra como referencia
        if RutaDentroDe(Rz, Rf) then // EL juez de rutas (H1 de la 1.23)
          Dentro := True;
      if not Dentro then
        Unicas := Unicas + [Rf];
    end;
    Roots := Unicas;
  end;

  // A root that is not there answered {"total":0}, which reads as "there are
  // no projects" instead of "you mistyped the path" - delphi_list says
  // "directory not found" for the same thing (measured 2026-08-25).
  // Eso vale para la carpeta que NOMBRA quien llama. Una raiz del workspace
  // que no esta (una letra sin montar) se salta y se dice: la primera que
  // faltaba cortaba la lista ENTERA con PROJ-003, y el agente creyo que esa
  // era la carpeta por defecto (Hermes, 5-oct-2026).
  var Saltadas := '';
  for RootDir in Roots do
    if (RootDir.Trim <> '') and not TDirectory.Exists(RootDir.Trim) then
    begin
      if Params.Root <> '' then
        Exit(CarpetaQueNoEs(RootDir.Trim, FName, SR_PROJECTS_NO_ROOT_FMT));
      if Saltadas <> '' then
        Saltadas := Saltadas + ', ';
      Saltadas := Saltadas + SinBarraFinal(RootDir.Trim);
    end;
  Filt := SinMayusculas(Params.Name.Trim);
  // Paginado como delphi_search: una maquina de trabajo tiene miles de .dproj
  // y la lista entera no cabe en una respuesta (medido: 7025 proyectos = 82 KB
  // = limite del cliente reventado, o sea la tool inservible sin "root").
  var Pag := PaginaDe(Params.Offset, Params.MaxResults, PAGINA_PROJECTS, TOPE_PROJECTS);
  Return := TJSONObject.Create;
  // la carpeta una vez y debajo sus proyectos (el organizador): 'project' y
  // 'dir' repetian la carpeta, el 30% de la respuesta (6-oct-2026)
  var Lista := TListaDeFicheros.Create;
  // cada repositorio UNA vez, con su rama: repo y branch iban en cada
  // proyecto, la misma ruta otra vez (1.15.0). El de un proyecto es el que
  // empieza su carpeta, y delphi_git acepta cualquier ruta de dentro
  var Repos := TListaDeRutas.Create; // como las compara NTFS (Lsp.Rutas)
  var Ramas: TArray<string> := nil; // la de Repos[I]
  // Donde estan, no solo cuantos: en una maquina de trabajo la lista la
  // COPAN los componentes de terceros y sus copias de seguridad (medido el
  // 2026-09-20 en este servidor: de 7025 proyectos, 6420 eran backups de
  // componentes y fuentes de SecureBlackbox, y los del operador eran 73).
  // Una pagina de 50 de esos no vale para nada; el reparto por carpeta si,
  // porque dice a que "root" volver a llamar.
  var Ocultos := 0;
  var Todos := 0; // tambien los que no casan con el nombre pedido
  var Pagina: TArray<string> := nil;
  var PorCarpeta := Default(TPorCarpeta);
  try
    for RootDir in Roots do
    begin
      if (RootDir.Trim = '') or not TDirectory.Exists(RootDir.Trim) then
        Continue;
      for F in ProyectosBajo(RootDir.Trim, Ocultas) do
        begin
          Inc(Todos);
          if (Filt <> '') and not SinMayusculas(TPath.GetFileName(F)).Contains(Filt) then
            Continue;
          PorCarpeta.Add(F, RootDir.Trim);
          if Pag.Entra then
            Pagina := Pagina + [F];
        end;
      Inc(Ocultos, Ocultas);
    end;
    // lo que se dice de cada uno de la pagina, de varios a la vez si alguno vive en una unidad de red
    // (VariasALaVez): leer su .dproj y subir buscando su repositorio son decenas de preguntas al disco,
    // y en un NAS eran 0,3 s por proyecto, uno detras de otro
    var Lugar := '';
    for F in Pagina do
      if not EsRutaLocal(F) then
        Lugar := F;
    var ContraQue: TArray<TArray<string>>;
    var SusRepos: TArray<string>;
    SetLength(ContraQue, Length(Pagina));
    SetLength(SusRepos, Length(Pagina));
    VariasALaVez(Lugar, Length(Pagina),
      procedure(I: Integer)
      begin
        // Which OTHER folders this project compiles against. Without it
        // nobody can explain how a test project with two units in its
        // uses builds against three from next door - it cost an agent a
        // call to delphi_config to find out (field round 11).
        if EsDproj(Pagina[I]) then
          ContraQue[I] := ProjectSearchDirs(Pagina[I]);
        SusRepos[I] := RepoOf(Pagina[I]);
      end);
    for var K := 0 to High(Pagina) do
    begin
      Entry := Lista.Add(Pagina[K]);
      Entry.AddPair('kind', LowerCase(TPath.GetExtension(Pagina[K])).Substring(1));
      if ReadOnlyRootOf(Pagina[K]) <> '' then
        Entry.AddPair('readOnly', TJSONBool.Create(True)); // referencia: se lee, no se toca
      if Length(ContraQue[K]) > 0 then
      begin
        var SPArr := TJSONArray.Create;
        Entry.AddPair('compilesAgainst', SPArr);
        for var SDir in ContraQue[K] do
          SPArr.Add(SDir);
      end;
      Repo := SusRepos[K];
      if (Repo <> '') and (Repos.IndexOf(Repo) < 0) then
        Repos.Add(Repo);
    end;
    // ...y la rama de cada repositorio, igual: son dos o tres git por cada uno
    SetLength(Ramas, Repos.Count);
    VariasALaVez(Lugar, Repos.Count,
      procedure(I: Integer)
      begin
        Ramas[I] := RamaDelRepo(Repos[I]);
      end);
    Pag.Report(Return);
    if Pag.HayMas then
    begin
      Return.AddPair('note', Pag.NotaDeRecorte(SN_PROJECTS_PAGE_FMT));
      // Las 10 carpetas que mas acumulan, ordenadas: con esto el agente elige
      // "root" y deja de pasear paginas de cosas que no son suyas.
      PorCarpeta.Report(Return);
    end;
    if (Pag.Total = 0) and (Filt <> '') then
    begin
      // {"total":0} for a name that matches nothing reads as "this server has
      // no projects" (field round 10). Say how many there are without it (se
      // recorria todo otra vez para contarlos).
      Return.AddPair('note', MsgFmt(SN_PROJECTS_NO_MATCH_FMT,
        [Params.Name.Trim, Todos]));
    end;
    if Ocultos > 0 then
    begin
      Return.AddPair('hidden', TJSONNumber.Create(Ocultos));
      // el vault, por sus tools solo donde estan (las que anuncia tools/list)
      Return.AddPair('hiddenNote', MsgFmt(SN_PROJECTS_HIDDEN_FMT, [Ocultos,
        IfThen(ToolHiddenFromList('vault_read'), '', MsgText(SF_PROJECTS_VAULT_TOOLS))]));
    end;
    if Saltadas <> '' then
      Return.AddPair('skippedRootsNote', MsgFmt(SN_PROJECTS_RAICES_SALTADAS_FMT, [Saltadas]));
    if Repos.Count > 0 then
    begin
      var RepoArr := TJSONArray.Create;
      Return.AddPair('repos', RepoArr);
      for var K := 0 to Repos.Count - 1 do
      begin
        var RO := TJSONObject.Create;
        RepoArr.AddElement(RO);
        RO.AddPair('dir', Repos[K]);
        if Ramas[K] <> '' then
          RO.AddPair('branch', Ramas[K]);
      end;
    end;
    // la lista conserva su nombre ('projects', como la de delphi_test
    // discover): solo files y dirs pasan a 'folders', porque se repetirian
    // dentro de cada carpeta (revisor de contrato de la 1.15.0)
    Lista.Cuelga(Return, 'projects');
    Result := Return.ToJSON;
  finally
    Repos.Free;
    Lista.Free;
    Return.Free;
  end;
end;

{ TDelphiFetchTool }

constructor TDelphiFetchTool.Create;
begin
  inherited;
  FName := 'delphi_fetch';
  FDescription := SD_FETCH;
end;

function TDelphiFetchTool.ExecuteWithParams(const Params: TDelphiFetchParams): string;
const
  MAX_CHUNK = 8 * 1024 * 1024;
  // Above SMALL_CHUNK the offset=0 answer carries the download link and NO
  // chunk (field 2026-08-21: a 72 MB installer pulled as base64 through a
  // 262K-token context). An explicit maxbytes <= SMALL_CHUNK is the opt-in
  // for inline chunks anyway (a client without a shell) - the parameter that
  // already exists doubles as the switch; nothing new to learn.
  // Era un umbral aparte de 4 MB: un zip de 1,37 MB llegaba entero en base64,
  // 3,6 millones de caracteres en la respuesta de un modelo (Hermes,
  // 5-oct-2026). Una medida para las dos cosas: lo que no cabe en un trozo
  // pequeno va por el enlace.
  SMALL_CHUNK = 1024 * 1024;
var
  FullPath, Sha: string;
  Size, ChunkLen: Int64;
  MaxB, Pide: Integer;
  Buf: TBytes;
  Return: TJSONObject;
  PorEnlace, LinkOnly: Boolean;
begin
  // la guarda PRIMERO: con path vacio, GetFullPath lanzaba el texto de la
  // RTL ("Invalid characters in path"); la guarda dice que falta la ruta
  // descargar es leer, y delphi_fetch es para los ficheros del agente: una
  // captura nuestra sale en la respuesta o por su enlace, que la pide por su
  // nombre (Lsp.Files; 2af de la 1.18.2)
  Result := ReadPathDenied(Params.Path); // downloading is reading
  if Result <> '' then
    Exit;
  FullPath := TPath.GetFullPath(Params.Path);
  Result := CarpetaEnVezDeFichero(FullPath);
  if Result <> '' then
    Exit;
  if not TFile.Exists(FullPath) then
    Exit(NoEsFichero(FullPath, NoExisteConFuenteParecida(SR_WS_NO_EXISTE_FMT, FullPath)));
  MaxB := Params.MaxBytes;
  if (MaxB <= 0) or (MaxB > MAX_CHUNK) then
    MaxB := MAX_CHUNK;
  // con enlace (HTTP), un trozo sin maxbytes es el PEQUENO tambien pasado el principio: la
  // medida de arriba solo valia en offset=0, y un offset>0 sin maxbytes traia hasta 8 MB en
  // base64 en la respuesta (medido al contrastar la auditoria externa de la 1.35)
  if GFilesServed and (Params.MaxBytes <= 0) and (Params.Offset > 0) then
    MaxB := SMALL_CHUNK;
  if Params.Offset < 0 then
    Exit(MsgText(SR_WS_OFFSET_NEGATIVO));

  // el trozo y el tamano, de UNA lectura por LA puerta de leer (LeeTrozoDeBytes, la
  // de remote-run): era un TFileStream a mano, declarado como excepcion de la puerta
  // (forma 10 de la 1.26). Lo grande va por el enlace y sin trozo: se pide como mucho
  // un byte mas que el trozo pequeno, lo justo para saber si se pasa
  PorEnlace := GFilesServed and (Params.Offset = 0) and
    ((Params.MaxBytes <= 0) or (Params.MaxBytes > SMALL_CHUNK));
  Pide := MaxB;
  if PorEnlace then
    Pide := SMALL_CHUNK + 1;
  Buf := LeeTrozoDeBytes(FullPath, [ltJaula], Params.Offset, Pide, Size);
  if Params.Offset > Size then
    Exit(MsgFmt(SR_WS_OFFSET_MAS_ALLA_FINAL_FMT, [Size]));
  LinkOnly := PorEnlace and (Size > SMALL_CHUNK);
  if LinkOnly then
    Buf := [];
  ChunkLen := Length(Buf);
  Sha := '';
  if Params.Offset = 0 then
    // Whole-file hash so the client can verify the reassembly. Cached by
    // (path, mtime, size): the /files download recomputed this same hash
    // right after, so one big zip was read end-to-end three times for one
    // download (hermes, release audit 2026-08-26).
    // No sale del handle del trozo: si alguien escribe entre los dos, lo
    // recompuesto no cuadra con el y el cliente lo ve (entre trozos, que
    // son llamadas aparte, tampoco lo impedia el handle)
    Sha := CachedFileSha256(FullPath);

  Return := TJSONObject.Create;
  try
    Return.AddPair('path', FullPath);
    Return.AddPair('size', TJSONNumber.Create(Size));
    Return.AddPair('offset', TJSONNumber.Create(Params.Offset));
    Return.AddPair('bytes', TJSONNumber.Create(ChunkLen));
    Return.AddPair('eof', TJSONBool.Create(Params.Offset + ChunkLen >= Size));
    if Sha <> '' then
      Return.AddPair('sha256', Sha);
    if GFilesServed then
    begin
      // Relative on purpose: the client already knows the host:port it
      // talks to, and the server never guesses its own public address.
      // The path travels in its VIRTUAL form, URL-encoded (no real drive
      // letter ever leaves, encoded or not).
      Return.AddPair('download', DownloadLinkFor(FullPath));
      Return.AddPair('downloadNote', MsgText(SN_FETCH_DOWNLOAD));
    end;
    if LinkOnly then
      Return.AddPair('inline', TJSONBool.Create(False));
    if LinkOnly then
      Return.AddPair('note', MsgFmt(SN_FETCH_BIG_FMT,
        [FormatFloat('0.0', Size / (1024 * 1024), TFormatSettings.Invariant) + ' MB']))
    else
      Return.AddPair('chunkBase64', BytesToBase64(Buf)); // EL codificador de la casa
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ TDelphiUploadTool }

constructor TDelphiUploadTool.Create;
begin
  inherited;
  FName := 'delphi_upload';
  FDescription := SD_WS_UPLOAD;
end;

function SubirNucleo(const Params: TDelphiUploadParams): string; forward;

{ La respuesta de una subida (ARespuesta, el JSON de SubirNucleo) con el
  juicio del form de texto subido en "designer": el de delphi_edit al
  escribirlo - el parser del IDE, las tablas, el enlace (JuicioDeForm) - y el
  del LECTOR del IDE (AvisosDelLector). Subido, entraba sin mirar (DSGN-061 de
  la 1.20, medido: TextSettings.FontColor = $FF00A152 con ok y nada mas). Solo
  cuando ya esta ENTERO: lo lee el parser del IDE, o el trozo trae sha256 (el
  ultimo); uno a medias no es un form. FUERA del cerrojo: el lector es un
  proceso de segundos y dentro paraba las escrituras de todos. Una negativa o
  un fallo salen tal cual. ADesde: el de la llamada (AvisosDelLector). }
function ConJuicioDeFormSubido(const Params: TDelphiUploadParams; const ARespuesta: string;
  ADesde: UInt64): string;
var
  J: TJSONObject;
begin
  Result := ARespuesta;
  J := nil;
  try
    try
      if not ARespuesta.TrimLeft.StartsWith('{') then
        Exit;
      J := ObjetoJson(ARespuesta); // EL lector de un JSON que tiene que ser un objeto (C11 del cierre)
      if (J = nil) or (J.GetValue('error') <> nil) or (J.GetValue('path') = nil) then
        Exit;
      var Ruta := J.GetValue('path').Value;
      if not EsRutaDeDesigner(Ruta) or not TFile.Exists(Ruta) then
        Exit;
      var Texto, Enc: string;
      if TextoDeDesigner(Ruta, Texto, Enc) <> '' then
        Exit;
      var LinP: Integer;
      var CitaP: string;
      if (Params.Sha256.Trim = '') and (ParserDeForm(Texto, Enc, LinP, CitaP) <> '') then
      begin
        // a medias no se juzga, pero se DICE, con lo que dijo el parser: uno
        // entero con el BOM mal transcrito contestaba ok:true y nada mas
        // (Hermes, hermes-120 de la 1.20)
        J.AddPair('designerNote', MsgText(SN_UPLOAD_FORM_SIN_JUZGAR) + ' ' +
          AvisoDelParserDeForm(Texto, Enc));
        Exit(J.ToJSON);
      end;
      var Juicio := JuicioDeForm(Ruta, Texto, Enc) + AvisosDelLector(Ruta, '', ADesde);
      if Length(Juicio) = 0 then
        Exit;
      var Avisos := TJSONArray.Create;
      for var A in Juicio do
        Avisos.Add(A);
      J.AddPair('designer', Avisos);
      Result := J.ToJSON;
    except
      // un juicio que no se pudo hacer no tumba una subida ya hecha
      Result := ARespuesta;
    end;
  finally
    J.Free;
  end;
end;

type
  { Una subida en curso a una ruta (F06 de la auditoria externa de la 1.35, GPT Astra 6.3): quien la
    empezo con offset=0 y el sello en disco (Lsp.ShaCache.DiskStamp) de lo que dejo su ultimo trozo. }
  TSubidaEnCurso = record
    Dueno, Sello: string;
    Cuando: TDateTime;
    // ...y su ULTIMO trozo: donde empezo y su huella. El sello (fecha y tamano) no ve una reescritura
    // del mismo tamano en el mismo tic del reloj (la de F08); releer ese trozo cuesta lo que un trozo
    UltimoDesde: Int64;
    UltimoSha: string;
  end;

var
  // por la clave de su ruta; bajo EL cerrojo de escritura (SubirNucleo corre bajo EnterFileEdit)
  GSubidas: TDictionary<string, TSubidaEnCurso>;

{ Lo que impide CONTINUAR una subida a APath ('' = nada): otra subida la empezo de nuevo despues (otro
  agente), o el fichero cambio desde el ultimo trozo de esta. A aaaa, B bbbb, A cccc en 4 dejaba
  bbbbcccc con ok, y la cuarentena de A se llevaba el fichero que B ya habia verificado (medido). Sin
  nada apuntado (el servidor se reinicio), como siempre. }
function ContinuacionAjena(const APath: string; AOffset: Int64): string;
var
  S: TSubidaEnCurso;
  Tam: Int64;
begin
  Result := '';
  if (GSubidas = nil) or not GSubidas.TryGetValue(ClaveDeRuta(APath), S) then
    Exit;
  // por EL juez de "es de otro" (Lsp.Identidad): sin dueno o sin identidad (stdio) no lo es.
  // Una peticion SUELTA (sin nombre ni sesion) tiene una identidad nueva en cada una: entre
  // dos sueltas la identidad no dice de quien es la subida, y le negaba su propio segundo
  // trozo (revisor del paisaje de la 1.36, medido); para ellas deciden, como en stdio, el
  // sello y la huella del ultimo trozo. Solo si LAS DOS son sueltas, la que empezo y la que
  // sigue: la excepcion miraba solo al dueno, y A con nombre seguia la subida que una suelta
  // (o una sesion sin nombre) habia rehecho y verificado, bbbbcccc con ok (D01 de la
  // auditoria diferencial de la 1.36.0, medido)
  if EsDeOtroAgente(S.Dueno) and not (EsPeticionSuelta(S.Dueno) and EsPeticionSuelta(CurrentAgent)) then
    Exit(MsgText(SF_UPLOAD_LA_EMPEZO_OTRO));
  if DiskStamp(APath) <> S.Sello then
    Exit(MsgText(SF_UPLOAD_CAMBIO_DESDE_TU_TROZO));
  // el ultimo trozo, releido por LA puerta de leer: lo que dejo, o lo cambio otro
  if (AOffset > S.UltimoDesde) and (S.UltimoSha <> '') then
  begin
    var Ultimo := LeeTrozoDeBytes(APath, [ltJaula], S.UltimoDesde, AOffset - S.UltimoDesde, Tam);
    // (un offset que no es el final del fichero no es un cambio: lo niega quien llama, con el que toca)
    if (AOffset = Tam) and (Sha256DeBytes(Ultimo) <> S.UltimoSha) then
      Result := MsgText(SF_UPLOAD_CAMBIO_DESDE_TU_TROZO);
  end;
end;

{ Lo que acaba de dejar un trozo en APath: con AEmpieza (offset=0) la subida pasa a ser de quien llama;
  si no, sigue siendo de quien la empezo. Lo de mas de un dia se olvida. }
procedure ApuntaTrozoSubido(const APath: string; AEmpieza: Boolean; ADesde: Int64; const ATrozo: TBytes);
var
  S: TSubidaEnCurso;
begin
  if GSubidas = nil then
    GSubidas := TDictionary<string, TSubidaEnCurso>.Create;
  for var K in GSubidas.Keys.ToArray do
    if Now - GSubidas[K].Cuando > 1 then
      GSubidas.Remove(K);
  var Clave := ClaveDeRuta(APath);
  if AEmpieza or not GSubidas.TryGetValue(Clave, S) then
    S.Dueno := CurrentAgent;
  S.Sello := DiskStamp(APath);
  S.Cuando := Now;
  S.UltimoDesde := ADesde;
  S.UltimoSha := Sha256DeBytes(ATrozo);
  GSubidas.AddOrSetValue(Clave, S);
end;

procedure OlvidaSubida(const APath: string);
begin
  if GSubidas <> nil then
    GSubidas.Remove(ClaveDeRuta(APath));
end;

function TDelphiUploadTool.ExecuteWithParams(const Params: TDelphiUploadParams): string;
begin
  // la llamada empieza: lo que espera su cliente cuenta desde aqui, y viaja hasta
  // los jueces del IDE del form subido (A3 de la 1.27)
  var Desde := EmpiezaLaEspera;
  // El cerrojo de escritura, como toda tool que escribe: un commit de
  // changeset que fallaba a mitad deshacia lo que esta tool escribia
  // entre medias, contestando OK a los dos (verificacion de la tercera
  // revision, 27-sep-2026, medido). Perder una edicion con OK es peor que
  // esperar (David).
  EnterFileEdit;
  try
    Result := SubirNucleo(Params);
  finally
    LeaveFileEdit;
  end;
  // el form subido se juzga ya FUERA del cerrojo (DSGN-061 de la 1.20)
  Result := ConJuicioDeFormSubido(Params, Result, Desde);
end;

function SubirNucleo(const Params: TDelphiUploadParams): string;
var
  FullPath, Dir, Sha, Backup, Quarantine: string;
  Bytes: TBytes;
  Stream: TFileStream;
  Return: TJSONObject;
  Size, OldSize: Int64;
  Replaced: Boolean;
begin
  FullPath := TPath.GetFullPath(Params.Path);
  Result := WriteTargetDenied(FullPath); // writing: the strict jail + dead folders, never the library zone
  if Result <> '' then
    Exit;
  Result := CarpetaEnVezDeFichero(FullPath); // un fmCreate sobre una carpeta era un INTERNAL
  // ...y LA puerta de "sustituir un fichero" de los demas escritores
  // (SustitucionDenegada): la de escritura sobre la ruta real, la carpeta REAL
  // donde nace lo escrito y el +R (uno de solo lectura era SYS-006 INTERNAL
  // "Cannot create file", sexta revision). upload la componia a mano y sin la
  // carpeta real: por una union afuera con un enlace de vuelta, offset=0 se
  // negaba tarde (GUARD-001 de la papelera, envuelto en el fallo de la copia) y
  // offset>0 escribia a traves de la union (S9 del 7-dic-2026, medido)
  if Result = '' then
    Result := SustitucionDenegada(FullPath);
  // ...y uno con OTRO nombre (un enlace duro): upload escribe DENTRO del
  // fichero, con cualquier offset, y los bytes cambiaban bajo todos sus
  // nombres - el de fuera de las raices tambien (medido el 20-oct-2026)
  if Result = '' then
    Result := EscrituraEnElFicheroDenegada(FullPath);
  if Result <> '' then
    Exit;
  if Params.Offset < 0 then
    Exit(MsgText(SR_WS_OFFSET_NEGATIVO));
  // lo que hay DEBAJO de su raiz: una carpeta de encima llamada Release no es
  // un artefacto, y se negaba subir a todo un proyecto bajo ella (M1b del
  // revisor de cierre de la 1.18.2)
  if SkipBajoLaRaiz(LongCanonical(FullPath), RaizQueContiene(FullPath)) then
    Exit(MsgText(SR_WS_RUTA_ARTEFACTOS_IDE_HISTORY));
  // (las carpetas muertas: WriteTargetDenied, arriba)
  // An upload with no bytes is not an upload: the schema only demanded "path",
  // so a half-typed call landed here, opened the file with fmCreate and left
  // it at 0 bytes reporting success (field round 8). Nothing destructive may
  // ride on a call that carries no content.
  // (los dos por EL lector de un sha, Lsp.ShaCache.EsSha256: era una regex aqui
  // dos veces)
  if (Params.Sha256.Trim <> '') and not EsSha256(Params.Sha256.Trim) then
    Exit(MsgFmt(SR_UPLOAD_BAD_SHA_FMT, [Params.Sha256.Trim]));
  if (Params.ChunkSha256.Trim <> '') and not EsSha256(Params.ChunkSha256.Trim) then
    Exit(MsgFmt(SR_UPLOAD_BAD_SHA_FMT, [Params.ChunkSha256.Trim]));
  if Params.ChunkBase64.Trim = '' then
  begin
    if TFile.Exists(FullPath) then
      Exit(MsgFmt(SR_UPLOAD_NO_CHUNK_FMT, [TFile.GetSize(FullPath)]));
    Exit(MsgText(SR_UPLOAD_NO_CHUNK_NEW));
  end;

  // EL decodificador de la casa (Lsp.Base64): alfabeto, longitud en grupos
  // de 4 y decodificacion, con el motivo si no. Delphi's decoder SKIPS
  // invalid characters instead of failing and takes any length: both wrote
  // a corrupt file that only the final sha caught (hermes, 2026-09-25).
  Result := Base64ToBytes(Params.ChunkBase64, 'chunkBase64', Bytes);
  if Result <> '' then
    Exit;

  // Per-chunk verification: a slip is caught at the chunk that carried it,
  // with nothing written, instead of at the end with the file in
  // quarantine (hermes, 2026-09-25).
  if Params.ChunkSha256.Trim <> '' then
  begin
    Sha := Sha256DeBytes(Bytes);
    if not SameText(Sha, Params.ChunkSha256.Trim) then
      Exit(MsgFmt(SR_UPLOAD_CHUNK_SHA_MISMATCH_FMT,
        [Sha, Params.ChunkSha256.Trim, Length(Bytes)]));
  end;

  // ...y el fichero ENTERO en una sola llamada (offset=0 con su sha256): se
  // comprueba aqui, ANTES de escribir, y si no casa no se escribe nada. Se
  // escribia, el de antes iba a la papelera y lo subido se apartaba despues:
  // el fichero que existia dejaba de estar con su nombre (Hermes, test
  // completo de la 1.22.0; David: verificar antes). Con varios trozos el
  // sha256 final se juzga sobre lo ensamblado, abajo (UPLOAD-011)
  if (Params.Offset = 0) and (Params.Sha256.Trim <> '') then
  begin
    Sha := Sha256DeBytes(Bytes);
    if not SameText(Sha, Params.Sha256.Trim) then
      Exit(MsgFmt(SR_UPLOAD_SHA_ENTERO_MISMATCH_FMT,
        [Sha, Params.Sha256.Trim, Length(Bytes)]));
  end;

  // A designer this server cannot read is a designer nobody here can fix.
  // Measured 2026-08-25: upload was the one writer with no designer rule, and
  // an agent replaced a LIVE text .dfm of a compiling project with a 19-byte
  // TPF0 stream - lint then refused the file it had just written and the build
  // died in RLINK32. Every other writer refuses both binary shapes; this one
  // shipped them.
  if EsRutaDeDesigner(FullPath) and
     IsBinaryDesignerBytes(Bytes) then // el nombrador de la forma: Lsp.DesignerBin
    Exit(MsgText(SR_UPLOAD_BINARY_DESIGNER));

  // un trozo con offset CONTINUA un fichero que ya esta: se niega antes de
  // crear su carpeta, que se quedaba vacia (P6 del revisor del paisaje de la
  // 1.29). La pregunta de abajo, al abrirlo, se queda: segunda barrera
  if (Params.Offset > 0) and not TFile.Exists(FullPath) then
    Exit(MsgText(SR_WS_OFFSET_FICHERO_NO_EXISTE));
  Dir := TPath.GetDirectoryName(FullPath);
  if (Dir <> '') and not TDirectory.Exists(Dir) then
    CrearCarpeta(Dir);

  // Non-destructive: a fresh upload (offset 0) TRUNCATES the target. If a file
  // is already there, copy it to the recoverable trash first - upload was the
  // only writer that could overwrite with no undo (field round 7). Skip the
  // trash's own tree so a backup never triggers another backup.
  Backup := '';
  // Solo se asignaban si el fichero ya existia: una subida NUEVA (o un
  // trozo con offset) podia contestar replaced=true con un previousSize
  // basura (W1036 en cada build, 26-sep).
  Replaced := False;
  OldSize := 0;
  if (Params.Offset = 0) and TFile.Exists(FullPath) then
  begin
    Replaced := True;
    OldSize := 0;
    try
      OldSize := TFile.GetSize(FullPath);
    except
    end;
    // Sin la copia de antes NO se escribe: se sustituia el fichero igual,
    // contestando exito con "backup FAILED" en un campo (quinta revision,
    // medido; sus gemelas se niegan). Perder es peor que no subir.
    // (debajo de su raiz: por la ruta absoluta, en un proyecto bajo una
    // carpeta llamada Release se sobrescribia SIN copia; M1b)
    if not SkipBajoLaRaiz(LongCanonical(FullPath), RaizQueContiene(FullPath)) then
      try
        // la copia del contenido ACTUAL, sellada: la diaria (BackupFile) es
        // la de la primera version del dia y lo de despues se perdia (sexta revision)
        Backup := MaskDriveText('', GuardaContenidoActual(FullPath));
      except
        on E: Exception do
          Exit(MsgEnvuelve(SR_WS_FALLO_COPIA_SEGURIDAD_FMT, E.Message, [E.Message]));
      end;
  end;

  if Params.Offset = 0 then
    Stream := TFileStream.Create(FullPath, fmCreate)
  else
  begin
    if not TFile.Exists(FullPath) then
      Exit(MsgText(SR_WS_OFFSET_FICHERO_NO_EXISTE));
    // la continuacion es de quien empezo la subida y sobre lo que dejo su ultimo trozo: una
    // transferencia fallida nunca altera ni retira el resultado verificado de otra (F06 de la
    // auditoria externa de la 1.35, su invariante 4)
    var Ajena := ContinuacionAjena(FullPath, Params.Offset);
    if Ajena <> '' then
      Exit(MsgFmt(SR_UPLOAD_CONTINUACION_AJENA_FMT, [TPath.GetFileName(FullPath), Ajena, Params.Offset]));
    Stream := TFileStream.Create(FullPath, fmOpenReadWrite or fmShareDenyWrite);
  end;
  try
    if Params.Offset > Stream.Size then
      Exit(MsgFmt(SR_WS_OFFSET_ENVIA_EN_ORDEN_FMT, [Params.Offset, Stream.Size]));
    // ...and an offset that lands INSIDE the file is just as wrong: the write
    // truncates whatever came after it, with no copy taken (this is not
    // offset=0, so the backup above did not run). Measured 2026-08-25: a
    // 14-byte file resumed at offset 5 came back 8 bytes long, six of them
    // gone and unrecoverable. Resuming means continuing at the END.
    if (Params.Offset > 0) and (Params.Offset < Stream.Size) then
      Exit(MsgFmt(SR_UPLOAD_OFFSET_INSIDE_FMT,
        [Params.Offset, Stream.Size, Stream.Size]));
    Stream.Position := Params.Offset;
    if Length(Bytes) > 0 then
      Stream.WriteBuffer(Bytes[0], Length(Bytes));
    Stream.Size := Stream.Position; // truncate any leftover from a previous file
    Size := Stream.Size;
  finally
    Stream.Free;
  end;
  ApuntaTrozoSubido(FullPath, Params.Offset = 0, Params.Offset, Bytes); // de quien es y como quedo (F06)
  ApuntaParaElIde(FullPath); // ...y si alguien lo tiene a medias en el IDE (SYS-050)

  Return := TJSONObject.Create;
  try
    Return.AddPair('path', FullPath);
    Return.AddPair('written', TJSONNumber.Create(Length(Bytes)));
    if Params.ChunkSha256.Trim <> '' then
      Return.AddPair('chunkVerified', TJSONBool.Create(True));
    Return.AddPair('size', TJSONNumber.Create(Size));
    Return.AddPair('nextOffset', TJSONNumber.Create(Size));
    // A fresh upload over an existing file REPLACES it. Say so, and say where
    // the previous content went: an agent that cannot see the copy assumes
    // there is none (measured, field round 8).
    if Replaced then
    begin
      Return.AddPair('replaced', TJSONBool.Create(True));
      Return.AddPair('previousSize', TJSONNumber.Create(OldSize));
      if Backup <> '' then
        Return.AddPair('backup', Backup);
      Return.AddPair('note', MsgFmt(SN_UPLOAD_REPLACED_FMT, [OldSize]));
    end;
    if Params.Sha256.Trim <> '' then
    begin
      Sha := FileSha256(FullPath); // lo recien escrito, sin la cache (V129)
      Return.AddPair('sha256', Sha);
      Return.AddPair('verified', TJSONBool.Create(
        SameText(Sha, Params.Sha256.Trim)));
      if not SameText(Sha, Params.Sha256.Trim) then
      begin
        // The file on disk is now KNOWN to be wrong. Leaving it in place under
        // its real name means the next reader takes corruption for content:
        // park it aside and say where (field round 8).
        // A LA PAPELERA, sellada en su cajon (CAJON_CORRUPTOS) por el
        // nombrador de las copias - que pasa la puerta de escribir sobre la
        // ruta REAL (TrashPathFor) -, y fuera de la carpeta viva: el
        // "<nombre>.corrupt" de al lado, compuesto a mano, se quedaba para
        // siempre, salia en delphi_list como un fichero mas y git add . se lo
        // llevaba (Hermes, 15-oct-2026; A de la 1.19.2). Cada subida mala, su
        // copia: la de antes ya no hay que apartarla
        var SinCuarentena := '';
        try
          Quarantine := GuardaContenidoActual(FullPath, CAJON_CORRUPTOS);
          // '' = un temporal, donde no hay papelera: se queda con su nombre
          if Quarantine = '' then
            SinCuarentena := MsgText(SF_UPLOAD_SIN_PAPELERA)
          else
          begin
            TFile.Delete(FullPath); // la ruta que la puerta del upload aprobo
            OlvidaSubida(FullPath);
            Return.AddPair('quarantined', Quarantine);
            // ya no esta con su nombre: size y nextOffset 0, como dice el
            // mensaje ("resend from offset=0"); decian lo ensamblado, que
            // invitaba a seguir por ahi (ronda 2 de Opus de la 1.22.1)
            Return.RemovePair('size').Free;
            Return.RemovePair('nextOffset').Free;
            Return.AddPair('size', TJSONNumber.Create(0));
            Return.AddPair('nextOffset', TJSONNumber.Create(0));
          end;
        except
          on E: Exception do
          begin
            // nunca vacio: vacio es "apartado"
            SinCuarentena := E.Message.Trim;
            if SinCuarentena = '' then
              SinCuarentena := E.ClassName;
          end;
        end;
        // sin apartar, el error lo dice: decia "lo aparte en" con la ruta
        // de siempre
        // y si la suma que mando es la de ESTE trozo, se dice: el fichero
        // puede estar bien y la suma ir en el campo que no es (dirigido de Opus
        // de la 1.22.1)
        var DelTrozo := IfThen(SameText(Sha256DeBytes(Bytes), Params.Sha256.Trim),
          MsgText(SF_UPLOAD_SHA_ES_DEL_TROZO), '');
        if SinCuarentena = '' then
          Return.AddPair('error', MsgFmt(SR_UPLOAD_SHA_MISMATCH_FMT, [Quarantine]) + DelTrozo)
        else
          Return.AddPair('error', MsgFmt(SR_UPLOAD_SHA_MISMATCH_SIN_CUARENTENA_FMT,
            [SinCuarentena, FullPath]) + DelTrozo);
      end;
    end;
    // un fichero de proyecto llega crudo por aqui a proposito (edit y textedit
    // lo niegan con EDIT-128): quien lo juzga es el build. Se dice (deep-test
    // de Hermes sobre la 1.21.2, 21-oct-2026: "upload lo bordea"). La familia:
    // EL predicado del proyecto (EsRutaDeProyecto) y el fuente principal
    if EsRutaDeProyecto(FullPath) or EsFuentePrincipal(FullPath) then
      Return.AddPair('projectNote', MsgText(SN_UPLOAD_FICHERO_DE_PROYECTO));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ TDelphiPackageTool }

constructor TDelphiPackageTool.Create;
begin
  inherited;
  FName := 'delphi_package';
  FDescription := SD_WS_PACKAGE;
end;

function TDelphiPackageTool.ExecuteWithParams(const Params: TDelphiPackageParams): string;
var
  Dir, OutZip, EnProceso, F, Rel: string;
  Zip: TZipFile;
  Return: TJSONObject;
  Count: Integer;
  TotalBytes: Int64;
begin
  // Without this the empty string reached TPath.GetFullPath and the dispatcher
  // wrapped an EArgumentException as "Error executing tool: Invalid characters
  // in path" - a crash where a missing parameter belonged (field round 8).
  if Params.Dir.Trim = '' then
    Exit(MsgText(SR_PACKAGE_NEED_DIR));
  Dir := TPath.GetFullPath(Params.Dir);
  // la carpeta solo se LEE (lo que se escribe es el zip, que juzga la puerta
  // de destino abajo): por la puerta de leer, como el origen de delphi_move
  // copy=true. La de escribir negaba empaquetar una referencia (revisor del
  // paisaje de la 1.27, medido)
  Result := ReadPathDenied(Dir);
  if Result <> '' then
    Exit;
  Result := CarpetaQueNoEs(Dir, FName, SR_WS_DIR_NOT_FOUND_FMT);
  if Result <> '' then
    Exit;

  if Params.OutFile <> '' then
    OutZip := TPath.GetFullPath(Params.OutFile)
  // la raiz de una unidad no tiene "al lado": el nombre por defecto quedaba
  // en "-deploy.zip" a secas y la negativa era la de una ruta relativa
  // (GUARD-021), que no decia que hacer (revision de la 1.9.0)
  else if TPath.GetFileName(SinBarraFinal(Dir)) = '' then
    Exit(MsgFmt(SR_PACKAGE_RAIZ_SIN_OUTFILE_FMT, [SinBarraFinal(Dir)]))
  else
    OutZip := TPath.Combine(TPath.GetDirectoryName(SinBarraFinal(Dir)),
      TPath.GetFileName(SinBarraFinal(Dir)) + '-deploy.zip');
  // el zip es un destino: la puerta de destino (jaula + carpetas muertas)
  Result := WriteTargetDenied(OutZip);
  if Result <> '' then
    Exit;
  // un outfile que es una CARPETA acababa en "alguien lo tiene abierto,
  // reintenta" - un bucle sin fin para quien obedece
  Result := CarpetaEnVezDeFichero(OutZip);
  if Result <> '' then
    Exit;
  // outfile=notas.txt la sustituia por un zip, sin copia y contestando exito
  // (tercera revision, 27-sep-2026, medido en vivo): el paquete es un .zip
  if not SameText(TPath.GetExtension(OutZip), '.zip') then
    Exit(MsgFmt(SR_PACKAGE_OUTFILE_ZIP_FMT, [OutZip]));
  // un zip con el atributo de solo lectura no se sustituye: se dice ANTES de
  // empaquetar, no despues de todo el trabajo (revisor de P4). Y LA pregunta de
  // colocar entera (ColocacionDenegada: la carpeta REAL donde nace el zip en
  // proceso, la de sustituir y el +R), no solo el +R: el intermedio nace junto al
  // destino REAL, y por una union afuera con un enlace de vuelta a un .zip de la
  // raiz se armaba FUERA de las raices; solo la colocacion lo negaba, despues
  // (S9b del cierre de la 1.32.0, medido: .P.zip.<n>.delphi-patch-tmp en la victima)
  Result := ColocacionDenegada(OutZip);
  if Result <> '' then
    Exit;
  // La carpeta del zip se crea (abajo, bajo el cerrojo), como en toda tool que
  // escribe: una que no existia o un FICHERO en el camino salian INTERNAL (GUARD-019
  // ahora, desde CrearCarpeta). Y un .zip que ya estaba se copia antes de pisarlo:
  // perder es peor que una copia de mas (verificacion de la tercera ronda, David)
  // El zip se arma con nombre propio y se pone en su sitio de un golpe al
  // final. Empaquetar sobre el nombre definitivo hacia que dos llamadas a la
  // vez sobre la misma carpeta se estorbasen - una borraba el zip que la otra
  // estaba escribiendo y saltaba "el proceso no tiene acceso al archivo"
  // (medido 2026-09-20). Ahora cada una arma el suyo y la ultima gana, entero.
  EnProceso := TemporalDeSustitucion(OutZip); // EL nombrador del intermedio (Lsp.Puertas)

  Count := 0;
  TotalBytes := 0;
  var Elfs := 0; // ejecutables de Linux (cabecera #$7F'ELF') que van dentro
  var FueraDelPaquete := 0; // lo que la puerta de leer no admite
  // Un zip que se cae a medias (SYS-027: un fichero que otro tiene abierto)
  // no deja su .tmp en el workspace: cada reintento dejaba otro (quinta
  // revision). El paquete es desechable; el temporal, mas.
  try
  Zip := TZipFile.Create;
  try
    // La pregunta de colocar y el intermedio, de un golpe y bajo el cerrojo de
    // escritura, como todo escritor: entre la pregunta de arriba y abrirlo, otra
    // llamada podia cambiar la carpeta del destino por una union afuera (J4, la
    // carrera estrecha de los revisores de la 1.34). Ya abierto, el intermedio
    // SUJETA su carpeta mientras se empaqueta fuera del cerrojo: ni ella ni las de
    // encima se renombran, se borran ni se cambian (medido el 16-dic-2026 en NTFS y
    // en el NAS: 5, 5, 145 y 5; un handle de la carpeta sola, en el NAS, no sujeta a
    // las de encima). Si se pierde, ColocaProducto vuelve a preguntar al colocar
    EnterFileEdit;
    try
      Result := ColocacionDenegada(OutZip);
      if Result = '' then
      begin
        // la carpeta, tambien aqui: entre la pregunta de arriba y el cerrojo, un camino
        // cambiado por una union creaba sus carpetas FUERA (revisor de la jaula de la 1.35)
        CrearCarpeta(TPath.GetDirectoryName(OutZip));
        Zip.Open(EnProceso, zmWrite);
      end;
    finally
      LeaveFileEdit;
    end;
    if Result <> '' then
      Exit;
    for F in WalkFiles(Dir, '*') do
    begin
      // Los temporales del servidor no son parte de ningun entregable:
      // ahi caen las capturas del escritorio del OPERADOR desde 1.0.12, y
      // este era el unico recorredor que las COPIABA fuera del workspace.
      // El formato se excluyo en cinco sitios y se olvido aqui
      // (auditoria 2026-09-21).
      if EnTemporal(F) then
        Continue;
      // un vault (de cualquier workspace) no va en un entregable: los otros
      // recorredores ya lo saltaban (octava revision)
      if InVault(F) then
        Continue;
      // ...ni la papelera: no es contenido (la regla de list y del copiador),
      // y un enlace aparcado en ella hacia que el zip se leyera a si mismo
      // (SYS-027 "repite" para siempre; octava revision)
      if EnPapelera(F) then
        Continue;
      // ...ni las copias muertas del IDE (__history, __recovery: versiones
      // viejas de las fuentes), por SU reconocedor; entraban en el zip (H11 de
      // la revision del paisaje de Fable, 26-oct-2026)
      if EnCopiaDelIde(F) then
        Continue;
      if SameText(TPath.GetExtension(F), '.dcu') then
        Continue;
      // la clave del disco (V105), DEBAJO de la carpeta (RelToRoot): por la ruta
      // absoluta, una carpeta de encima llamada dcu vaciaba el zip (V114, medido)
      if ClaveDeRuta(RelToRoot(F, Dir)).Contains(ClaveDeRuta('\dcu\')) then
        Continue;
      // ni el zip ni ningun intermedio: el suyo y el de otra llamada a la vez
      if SameFileName(TPath.GetFullPath(F), OutZip) or
         EsTemporalDeSustitucion(TPath.GetFileName(F)) then
        Continue;
      // lo que la puerta de leer no admite no va en un paquete: los metadatos
      // de git (GUARD-033, solo delphi_git los toca) y lo que la jaula niegue
      // por su ruta real. El zip leia cada fichero por su cuenta y el .git
      // entero salia en el paquete - .git\config, los hooks - para bajarlo con
      // delphi_fetch (revisor de version de la 1.18.0, medido)
      if LugarDeLecturaDenegado(F, [ltJaula]) <> '' then
      begin
        Inc(FueraDelPaquete);
        Continue;
      end;
      TrozoBajo(Dir, F, Rel); // su nombre en el zip, por EL corte
      Rel := ConBarrasNormales(Rel);
      Zip.Add(F, Rel);
      // Un zip hecho en Windows NO guarda permisos Unix: el binario de
      // Linux64 (un ELF, sin extension) sale del unzip sin el bit de
      // ejecucion y "no arranca" sin decir por que. Se cuentan para
      // avisarlo en la respuesta.
      // Su firma, por EL lector de cabeceras (Lsp.DesignerForma); uno que no
      // se pudo mirar no cuenta: el aviso es una ayuda, no una condicion.
      if TPath.GetExtension(F) = '' then
      begin
        var Cab := PrimerosBytes(F, 4);
        if (Length(Cab) = 4) and (Cab[0] = $7F) and (Cab[1] = Ord('E')) and
           (Cab[2] = Ord('L')) and (Cab[3] = Ord('F')) then
          Inc(Elfs);
      end;
      Inc(Count);
      Inc(TotalBytes, TFile.GetSize(F));
    end;
    Zip.Close;
  finally
    Zip.Free;
  end;
  except
    try
      if TFile.Exists(EnProceso) then
        TFile.Delete(EnProceso);
    except
    end;
    raise;
  end;
  // Un solo gesto del sistema: nadie ve nunca un zip a medias con el nombre
  // bueno (packages are disposable artifacts, always fresh). Lo coloca EL
  // escritor de un producto (Lsp.Patch): la puerta, que la de la entrada
  // quedaba atras lo que tardase el empaquetado (P4 de la segunda revision
  // de la 1.17.0); la copia sellada del .zip que habia y el rename, bajo el
  // cerrojo, sin que otro escritor se cuele entre los dos (sexta revision:
  // dos empaquetados al mismo out= sellaban la misma copia y el zip de en
  // medio se perdia), y los reintentos de un lector de un instante. Solo la
  // colocacion: el empaquetado, que tarda, no bloquea a nadie. Si no se
  // puede, el zip en proceso no se queda y la causa se dice.
  try
    ColocaProducto(EnProceso, OutZip);
  except
    on E: Exception do
      Exit(MsgExcepcion(E.ClassName, E.Message)); // con su etiqueta: sin ella cuenta como exito
  end;

  Return := TJSONObject.Create;
  try
    Return.AddPair('zip', OutZip);
    Return.AddPair('filesCount', TJSONNumber.Create(Count)); // una cuenta: 'files' es una lista en la casa (1.15.0)
    Return.AddPair('uncompressedBytes', TJSONNumber.Create(TotalBytes));
    Return.AddPair('zipBytes', TJSONNumber.Create(TFile.GetSize(OutZip)));
    if Elfs > 0 then
      Return.AddPair('linuxNote', MsgFmt(SN_WS_LINUX_EXECUTABLES_FMT, [Elfs]));
    if FueraDelPaquete > 0 then
    begin
      Return.AddPair('leftOut', TJSONNumber.Create(FueraDelPaquete));
      Return.AddPair('leftOutNote', MsgFmt(SN_WS_FUERA_DEL_PAQUETE_FMT, [FueraDelPaquete]));
    end;
    // The next step used to be prose and a model had to GUESS the zip
    // name (one invented Win64-Release-deploy.zip - hermes' blind eval).
    // Hand it the exact call instead.
    var NextCall := TJSONObject.Create;
    Return.AddPair('nextCall', NextCall);
    NextCall.AddPair('tool', 'delphi_fetch');
    var NextArgs := TJSONObject.Create;
    NextCall.AddPair('arguments', NextArgs);
    NextArgs.AddPair('path', OutZip);
    Return.AddPair('next', MsgText(SN_WS_DOWNLOAD_WITH_FETCH));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

initialization
  TMCPRegistry.RegisterTool('delphi_package',
    function: IMCPTool begin Result := TDelphiPackageTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_fetch',
    function: IMCPTool begin Result := TDelphiFetchTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_upload',
    function: IMCPTool begin Result := TDelphiUploadTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_search',
    function: IMCPTool begin Result := TDelphiSearchTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_projects',
    function: IMCPTool begin Result := TDelphiProjectsTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_installs',
    function: IMCPTool begin Result := TDelphiInstallsTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_workspace',
    function: IMCPTool begin Result := TDelphiWorkspaceTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_list',
    function: IMCPTool begin Result := TDelphiListTool.Create; end);
  GArranque := Now; // la unidad se inicializa al arrancar el proceso

finalization
  GSubidas.Free;

end.
