unit Mcp.Tools.DelphiExtra;

{ Value tools: delphi_diagnostics (Error Insight on demand via LSP linter
  mode), delphi_references (hybrid text-scan + definition validation) and
  delphi_build (real MSBuild on the machine that owns the compiler). }

interface

uses
  System.SysUtils,
  System.JSON,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Client,
  Lsp.Session,
  Lsp.Texts, // los textos de los parametros viven ahi, y son de interface
  Lsp.Attributes;  // [RutaDelServidor]: que parametro es una ruta NUESTRA

type
  TDelphiDiagnosticsParams = class
  private
    FPath: string;
  public
    [SchemaDescription(SP_BUILD_PATH)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
  end;

  TDelphiReferencesParams = class
  private
    FPath: string;
    FLine: Integer;
    FCharacter: Integer;
    FAllRoots: Boolean;
  public
    [SchemaDescription(SP_BUILD_PATH_2)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_BUILD_LINE)]
    [Required]
    property Line: Integer read FLine write FLine;
    [SchemaDescription(SP_BUILD_CHARACTER)]
    [Required]
    property Character: Integer read FCharacter write FCharacter;
    [SchemaDescription(SP_ALLROOTS)]
    property AllRoots: Boolean read FAllRoots write FAllRoots;
  end;

  TDelphiBuildParams = class
  private
    FProject: string;
    FPlatform: string;
    FConfig: string;
    FTarget: string;
    FProfile: string;
    FDeviceId: string;
    FSdk: string;
    FVerbosity: string;
    FOut: string;
    FFiles: string;
  public
    [SchemaDescription(SP_BUILD_PROJECT)]
    [Required]
    [RutaDelServidor]
    property Project: string read FProject write FProject;
    [SchemaDescription(SP_BUILD_PLATFORM)]
    property Platform: string read FPlatform write FPlatform;
    // sin default en el esquema: sin config, la que el proyecto tiene
    // seleccionada (TDprojInfo.ConfigPorDefecto), no Debug
    [SchemaDescription(SP_BUILD_CONFIG)]
    property Config: string read FConfig write FConfig;
    [SchemaDescription(SP_BUILD_TARGET)]
    [SchemaDefault(BUILD_TARGET_POR_DEFECTO)]
    property Target: string read FTarget write FTarget;
    [SchemaDescription(SP_BUILD_PROFILE)]
    property Profile: string read FProfile write FProfile;
    [SchemaDescription(SP_BUILD_SDK)]
    property Sdk: string read FSdk write FSdk;
    [SchemaDescription(SP_BUILD_VERBOSITY)]
    [SchemaDefault(BUILD_VERBOSIDAD_POR_DEFECTO)]
    property Verbosity: string read FVerbosity write FVerbosity;
    [SchemaDescription(SP_BUILD_DEVICEID)]
    property DeviceId: string read FDeviceId write FDeviceId;
    // el fichero, en ESTE servidor, donde va entera la salida de msbuild: ruta
    // NUESTRA, como el out de remote-run y el del logcat (B de la 1.29.3)
    [SchemaDescription(SP_BUILD_OUT)]
    [RutaDelServidor]
    property Out: string read FOut write FOut;
    // mascaras de NOMBRE (no rutas): warnings y hints solo de esos ficheros
    [SchemaDescription(SP_BUILD_FILES)]
    property Files: string read FFiles write FFiles;
  end;

  TDelphiDiagnosticsTool = class(TMCPToolBase<TDelphiDiagnosticsParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiDiagnosticsParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiReferencesTool = class(TMCPToolBase<TDelphiReferencesParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiReferencesParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiBuildTool = class(TMCPToolBase<TDelphiBuildParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiBuildParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  MCPServer.Registration,
  Lsp.References,
  Lsp.Patch,      // PositionOutOfRange: la misma validacion que las otras cinco
  Lsp.BuildRunner,
  Lsp.Listas,     // AgrupaPorFichero: los usos por carpeta y fichero
  Lsp.Guard,      // ReadPathDenied: la guarda antes que nada (ruta vacia)
  Lsp.ConfigFabricator, // NotaDeRecorte, ProyectoDeLosAjustes
  Lsp.Pascal,           // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.Preproceso,       // NombreDeInclude
  Lsp.Dproj,            // RutasDeBusqueda
  Lsp.Puertas,          // LeeTexto
  Lsp.Mascara,
  Mcp.Tools.Workspace;  // MascarasDelPatron: EL lector de las mascaras (files=)

const
  DIAG_WAIT_MS = 40000; // under the 60 s most MCP clients allow per call

{ Los includes de AUnidad que traen CODIGO, por como los escribe: de su carpeta o del search path de AProyecto, que se
  dejen leer. Uno de solo directivas no cuenta, y uno que no esta lo dice el motor en la propia unidad (F1026) }
function IncludesConCodigo(const AUnidad, AProyecto: string): TArray<string>;
begin
  Result := nil;
  try
    var Carpetas: TArray<string> := nil;
    for var D in DirectivasPascal(LeeTexto(AUnidad, [ltJaula])) do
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
    // (es un aviso: lo que no se deja leer no estropea el lint)
  end;
end;

{ TDelphiDiagnosticsTool }

constructor TDelphiDiagnosticsTool.Create;
begin
  inherited;
  FName := 'delphi_diagnostics';
  FDescription := SD_BUILD_DIAGNOSTICS;
end;

function TDelphiDiagnosticsTool.ExecuteWithParams(
  const Params: TDelphiDiagnosticsParams): string;
var
  Settings: string;
  P, Return: TJSONObject;
  Diags, OutArr: TJSONArray;
  V: TJSONValue;
  Errors, WarningsC, Hints: Integer;
  Sev: Integer;
begin
  // A file the linter will never have an opinion about (a .txt, a .json) used
  // to answer "in progress, call again" forever, and the note SAID the next
  // call would bring the result. An obedient agent stayed in that loop until
  // it ran out of budget (measured 2026-08-25). It never was a Delphi source:
  // say so once.
  Result := ReadPathDenied(Params.Path); // la guarda primero: ruta vacia = GUARD-018
  if Result <> '' then
    Exit;
  // la regla de las otras siete tools del LSP (Lsp.Patch.NoEsFuenteDelphi):
  // tenia su copia, con otros ids (LSP-001/EDIT-027; sexta revision)
  Result := NoEsFuenteDelphi(Params.Path);
  if Result <> '' then
    Exit;
  // Answer well inside the usual MCP client timeout (60 s): a slow lint keeps
  // running on the LSP, and the next call on the same text collects it.
  P := TLspSession.Instance.LintFile(Params.Path, DIAG_WAIT_MS, Settings);
  if P = nil then
    Exit(MsgText(SF_DIAG_IN_PROGRESS));
  try
    Diags := P.GetValue('diagnostics') as TJSONArray;
    Return := TJSONObject.Create;
    try
      Errors := 0;
      WarningsC := 0;
      Hints := 0;
      var SoloE2250 := True; // B de la 1.29.4: todos los errores, E2250
      OutArr := TJSONArray.Create;
      if Diags <> nil then
        for V in Diags do
        begin
          Sev := (V as TJSONObject).GetValue<Integer>('severity');
          // 3 (information) y 4 (hint) de la escala LSP se cuentan juntos en
          // "hints": son los dos "ni error ni aviso". Lo que NO puede pasar
          // es que el numero llegue sin estar documentado, que es lo que
          // ocurria con el 4 (medido 2026-09-20).
          case Sev of
            1:
              begin
                Inc(Errors);
                var Codigo := (V as TJSONObject).GetValue('code');
                if (Codigo = nil) or not SameText(Codigo.Value, 'E2250') then
                  SoloE2250 := False;
              end;
            2: Inc(WarningsC);
          else
            Inc(Hints);
          end;
          // La 1-based al lado del range 0-based del motor, como en
          // definition/hover/references: diagnostics era la ultima tool del
          // motor sin gemela (Hermes, 2026-09-23). 'line', como toda la casa
          // (era 'line1', 1.15.0).
          var D := V.Clone as TJSONObject;
          // lo que no dice nada: source es siempre el motor (DelphiLSP) y
          // tags va vacio; los dos iban en CADA diagnostico (censo de
          // respuestas de la 1.15.0: el 15% de la respuesta)
          if (D.GetValue('source') <> nil) and SameText(D.GetValue('source').Value, 'DelphiLSP') then
            D.RemovePair('source').Free;
          if (D.GetValue('tags') is TJSONArray) and (TJSONArray(D.GetValue('tags')).Count = 0) then
            D.RemovePair('tags').Free;
          var L0 := D.FindValue('range.start.line');
          if L0 <> nil then
            D.AddPair('line', TJSONNumber.Create(L0.GetValue<Integer> + 1));
          OutArr.Add(D);
        end;
      Return.AddPair('errors', TJSONNumber.Create(Errors));
      Return.AddPair('warnings', TJSONNumber.Create(WarningsC));
      Return.AddPair('hints', TJSONNumber.Create(Hints));
      Return.AddPair('diagnostics', OutArr);
      // solo E2250: la raiz puede estar en una unidad usada, y aqui no sale
      if (Errors > 0) and SoloE2250 then
        Return.AddPair('errorsNote', MsgText(SN_DIAG_SOLO_E2250));
      // CON QUE proyecto se linteo: una unidad que no lista nadie toma el de
      // mas arriba (FindDproj), y lo que el motor dice de ella depende de
      // donde cuelga de el (H7 de la 1.19.1: Hermes no podia saberlo)
      var Proyecto := ProyectoDeLosAjustes(Settings);
      if Proyecto <> '' then
      begin
        Return.AddPair('project', Proyecto);
        // ...y que solo es el mas cercano, si no la lista ni llega a su carpeta: se tomaba por
        // suya (Hermes en la 1.19.1 y sobre la r4 de la 1.38, dos modelos distintos)
        if ProyectoSoloPorCercania(Proyecto, Params.Path) then
          Return.AddPair('projectNote', MsgText(SN_DIAG_PROYECTO_CERCANO));
      end;
      // ...y lo que el motor no publica: un error dentro de un include suyo
      var ConCodigo := IncludesConCodigo(Params.Path, Proyecto);
      if Length(ConCodigo) > 0 then
        Return.AddPair('includesNote', MsgFmt(SN_DIAG_INCLUDES_FMT, [string.Join(', ', ConCodigo)]));
      // unos ajustes recortados lo dicen (LSP-037): por eso hay units que el
      // motor no encuentra aqui y que delphi_build si compila
      var Nota := NotaDeRecorte(Settings);
      if Nota <> '' then
        Return.AddPair('note', Nota.Trim);
      // (sin ajustes de proyecto ya no se llega aqui: LintFile lo dice antes,
      // LSP-035 - el motor sin ellos no publica nunca, medido 2026-10-06)
      Result := Return.ToJSON;
    finally
      Return.Free;
    end;
  finally
    P.Free;
  end;
end;

{ TDelphiReferencesTool }

constructor TDelphiReferencesTool.Create;
begin
  inherited;
  FName := 'delphi_references';
  FDescription := SD_BUILD_REFERENCES;
end;

function TDelphiReferencesTool.ExecuteWithParams(
  const Params: TDelphiReferencesParams): string;
var
  R: TJSONObject;
begin
  // La misma validacion que definition, hover, signature y completion. Sin
  // ella, una linea que no existe salia como "Error executing tool: Line 9999
  // out of range" - una excepcion cruda, en ingles, y que en las reglas de
  // este servidor significa "me he roto por dentro". Era el caller el que se
  // equivoco, y el mensaje rico ya existia: solo estaba en una unidad que
  // esta no podia ver.
  Result := PosicionQueNoSePregunta(Params.Path, Params.Line, Params.Character);
  if Result <> '' then
    Exit;
  R := FindDelphiReferences(Params.Path, Params.Line, Params.Character, Params.AllRoots);
  try
    // cada lista de usos por carpeta y fichero (el organizador), al
    // contestar: por dentro sigue plana, que es como la consume el rename.
    // La ruta repetida en cada uso era el 20% de la respuesta (6-oct-2026)
    for var Campo in TArray<string>.Create('confirmed', 'unverified', 'mentions', 'rejected', 'designer') do
      AgrupaPorFichero(R, Campo);
    // la linea de cada uso, tal cual (un ancla); lo demas, enmascarado
    Result := EnmascaraJsonSalvo(R.ToJSON, CONTENIDO_DE_UN_USO);
  finally
    R.Free;
  end;
end;

{ TDelphiBuildTool }

constructor TDelphiBuildTool.Create;
begin
  inherited;
  FName := 'delphi_build';
  FDescription := SD_BUILD_BUILD;
end;

function TDelphiBuildTool.ExecuteWithParams(const Params: TDelphiBuildParams): string;
var
  R: TJSONObject;
  Ficheros: TArray<string>;
begin
  // files=, por EL lector de las mascaras (el de delphi_list y delphi_search),
  // antes de compilar: una mascara mala no gasta un build
  Ficheros := nil;
  if Params.Files.Trim <> '' then
  begin
    Result := MascarasDelPatron(Params.Files, Ficheros, 'files');
    if Result <> '' then
      Exit;
  end;
  // The engine refuses three things by POLICY (a project that would run a shell
  // during the build, a {$I}/{$R} pointing outside the jail, and an output
  // folder the session may not write or does not declare) and it does
  // it by raising. Raising means the dispatcher labels it "Error executing
  // tool", which this server's own rules define as an internal failure worth
  // reporting as a bug. A refusal is not a crash: it goes out as itself.
  try
    // quiet por defecto, como el bat de la casa: la mayoria de los builds de
    // un agente son "?sigue compilando?" y pagar los warnings enteros en cada
    // uno se lo come el contexto.
    R := RunMsBuild(Params.Project, Params.Platform, Params.Config, Params.Target,
      Params.Profile, Params.DeviceId, PLAZO_DEL_BUILD_MS, Params.Sdk,
      IfThen(Params.Verbosity.Trim = '', BUILD_VERBOSIDAD_POR_DEFECTO, SinMayusculas(Params.Verbosity.Trim)),
      Params.Out, Ficheros);
  except
    on E: Exception do
      // "error:" tambien, no solo "RECHAZADO": desde v1.0.4-beta el motor
      // rechaza con ese prefijo lo que no es un proyecto (regla 11: corrige
      // y repite), y ese mensaje se estaba re-lanzando y saliendo disfrazado
      // de averia interna - justo lo que este try/except existe para evitar.
      if EsRechazo(E.Message) then
        Exit(E.Message)
      else
        raise;
  end;
  try
    Result := R.ToJSON;
  finally
    R.Free;
  end;
end;

initialization
  TMCPRegistry.RegisterTool('delphi_diagnostics',
    function: IMCPTool begin Result := TDelphiDiagnosticsTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_references',
    function: IMCPTool begin Result := TDelphiReferencesTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_build',
    function: IMCPTool begin Result := TDelphiBuildTool.Create; end);

end.
