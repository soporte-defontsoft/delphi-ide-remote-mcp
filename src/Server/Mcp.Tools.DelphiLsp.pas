unit Mcp.Tools.DelphiLsp;

{ MCP tools backed by DelphiLSP: delphi_symbols, delphi_definition,
  delphi_hover, delphi_completion. All positions are 0-based (LSP style).
  Property names surface lowercased in the JSON schema (path, line, ...). }

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts,   // SchemaDescription texts: attributes live in the interface
  Lsp.Attributes,  // [RutaDelServidor]: que parametro es una ruta NUESTRA
  Lsp.Client,
  Lsp.Session;

type
  { El "path" de las tools de POSICION. Llevaba la descripcion de
    delphi_symbols porque symbols heredaba de esta misma clase, asi que las
    SEIS anunciaban que aceptan una CARPETA y ninguna la acepta. Compartir la
    clase base hizo compartir una descripcion que solo era verdad en una de
    ellas; por eso symbols ya no hereda de aqui: su "path" es OTRO parametro,
    acepta fichero o carpeta, y decirlo una vez para las siete era decirlo mal
    en seis. }
  TDelphiFileParams = class
  private
    FPath: string;
  public
    [SchemaDescription(SP_LSP_FILE_PATH)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
  end;

  TDelphiSymbolsParams = class
  private
    FPath: string;
    FMode: string;
    FFilter: string;
  public
    [SchemaDescription(SP_SYMBOLS_PATH)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_SYMBOLS_MODE)]
    property Mode: string read FMode write FMode;
    [SchemaDescription(SP_SYMBOLS_FILTER)]
    property Filter: string read FFilter write FFilter;
  end;

  TDelphiPositionParams = class(TDelphiFileParams)
  private
    FLine: Integer;
    FCharacter: Integer;
  public
    [SchemaDescription(SP_LSP_LINE)]
    [Required]
    property Line: Integer read FLine write FLine;
    [SchemaDescription(SP_LSP_CHARACTER)]
    [Required]
    property Character: Integer read FCharacter write FCharacter;
  end;

  { Los de delphi_signature: su columna va DENTRO de los parentesis de la
    llamada, no en un identificador; con la generica, su parametro decia lo
    contrario que su descripcion (V182 de la 1.23.1, Hermes). Line y
    Character en la MISMA clase, como en TDelphiPositionParams: la RTTI da
    primero las de la clase derivada, y partida en dos el orden publicado de
    hover, definition y completion pasaba a path, character, line. }
  TDelphiSignatureParams = class(TDelphiFileParams)
  private
    FLine: Integer;
    FCharacter: Integer;
  public
    [SchemaDescription(SP_LSP_LINE)]
    [Required]
    property Line: Integer read FLine write FLine;
    [SchemaDescription(SP_LSP_SIGNATURE_CHARACTER)]
    [Required]
    property Character: Integer read FCharacter write FCharacter;
  end;

  { Los de delphi_completion: su columna es la del CURSOR tecleando, detras de
    las letras ya escritas; con la generica ("inside the identifier, a hit's
    character0") el prefijo quedaba vacio y salia el ambito entero (14.769
    candidatos y LSP-042, que decia lo contrario que el parametro: S3 de la
    1.32, test completo de Hermes con qwen4-35b). Como V182 de signature:
    clase y texto propios. Trigger primero, Line y Character despues: el orden
    publicado se queda en trigger, line, character, path. }
  TDelphiCompletionParams = class(TDelphiFileParams)
  private
    FTrigger: string;
    FLine: Integer;
    FCharacter: Integer;
  public
    [SchemaDescription(SP_LSP_TRIGGER)]
    property Trigger: string read FTrigger write FTrigger;
    [SchemaDescription(SP_LSP_LINE)]
    [Required]
    property Line: Integer read FLine write FLine;
    [SchemaDescription(SP_LSP_COMPLETION_CHARACTER)]
    [Required]
    property Character: Integer read FCharacter write FCharacter;
  end;

  TDelphiDefinitionParams = class(TDelphiPositionParams)
  private
    FKind: string;
  public
    [SchemaDescription(SP_LSP_KIND)]
    property Kind: string read FKind write FKind;
  end;

  TDelphiSymbolsTool = class(TMCPToolBase<TDelphiSymbolsParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiSymbolsParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiDefinitionTool = class(TMCPToolBase<TDelphiDefinitionParams>)
  private
    // la respuesta de UNA pasada; ARepite (solo en la primera): lo citado es de otro texto que el que contesto
    function Contesta(const Params: TDelphiDefinitionParams; APrimera: Boolean; out ARepite: Boolean): string;
  protected
    function ExecuteWithParams(const Params: TDelphiDefinitionParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiSignatureTool = class(TMCPToolBase<TDelphiSignatureParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiSignatureParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiHoverTool = class(TMCPToolBase<TDelphiPositionParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiPositionParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiCompletionTool = class(TMCPToolBase<TDelphiCompletionParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiCompletionParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  Lsp.Busqueda,
  System.Math,
  System.RegularExpressions,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Defaults,
  MCPServer.Registration,
  Lsp.Guard,
  Lsp.References,
  Lsp.Listas, // AgrupaPorCarpeta: las unidades de una carpeta, por carpeta
  Lsp.Patch,
  Lsp.NetDrives,
  Lsp.Pascal,
  Lsp.PascalDecl, // EL lector de clases: de quien es cada declaracion
  Lsp.Rutinas, // CuerposDelFuente
  Lsp.ConfigFabricator, // NotaDeRecorte, UnitsDeFueraDelProyecto
  Lsp.Mascara,
  Lsp.Rutas,
  Lsp.ClausulaUses,
  Lsp.Lineas,
  Lsp.Puertas,
  Lsp.BuildRunner, // IncludeDeFuera: el juez de la puerta del build
  Lsp.DesignerMetaGen, // NoExisteConFuenteParecida: LSP-011 con lo que el IDE tiene (WS-025)
  Lsp.Regex;

const
  MAX_COMPLETION_ITEMS = 50;

type
  TLoc = record
    Uri: string;
    Line, Ch: Integer;
  end;

{ The first Location (or LocationLink) of a textDocument/* result, by THE
  reader (Lsp.References.UbicacionDeLsp: its twin here did not canonicalise
  the uri; point 6 of 1.18.2). False = nothing usable. }
function ParseLoc(AResult: TJSONValue; out ALoc: TLoc): Boolean;
begin
  Result := UbicacionDeLsp(AResult, ALoc.Uri, ALoc.Line, ALoc.Ch);
end;

{ 0-based column of the routine name on a header line ("procedure
  TClass.Name(...)" -> the column of Name). DelphiLSP's definition range
  starts at column 0 (the keyword), so to chain a second lookup we must aim
  at the identifier ourselves. Falls back to the first identifier. }
function RoutineIdentCol(const APath: string; ALine: Integer): Integer;
var
  L: string;
  Lines: TArray<string>;
  M: TMatch;
begin
  Result := 0;
  try
    // el destino que dio el MOTOR, ya juzgado (NegativaDeFuera): con los
    // lugares del motor, como lo abre AbreEn - la RTL con la zona de
    // biblioteca apagada no es de la jaula, y la columna salia 0 en silencio.
    // Su vista de CODIGO por EL lector (LoadSourceCode; se componia aqui en
    // dos sentencias: P3 de los revisores de la 1.33)
    L := TLspClient.LoadSourceCode(APath);
  except
    Exit;
  end;
  // las del LSP (CR, LF y CRLF son saltos), en el CODIGO: con '{ x }
  // procedure TFoo.Bar;' la columna caia dentro del comentario (revision de
  // la 1.10.0); la vista guarda las columnas
  Lines := LineasDelTexto(L);
  if (ALine < 0) or (ALine > High(Lines)) then
    Exit;
  L := Lines[ALine];
  // la cabecera, por SU lector (Lsp.Pascal, con EL identificador: con
  // [A-Za-z_]\w* la columna de un nombre con enye caia en su primer trozo);
  // si la linea no es una cabecera, el primer identificador
  Result := ColumnaDelNombreDeRutina(L);
  if Result < 0 then
  begin
    Result := 0;
    M := TRegEx.Match(L, PATRON_IDENT);
    if M.Success then
      Result := M.Groups[0].Index - 1;
  end;
end;

{ Cada ubicacion de AResp (result: un Location o una lista), con el range de
  AIdent, lo preguntado, en esa linea (ColumnaDelNombrado): el motor da la columna 0, o la
  del nombre de la rutina si es una cabecera, y siempre un rango vacio (medido, 11 de 11). Si no lo nombra
  (un nombre del compilador, System.pas), la 0 pasa al primer identificador (RoutineIdentCol). El final, detras
  del nombre que hay ahi: salia igual que el principio (V1 de la 1.41). Solo
  sobre lo que ya paso por NegativaDeFuera: leer el destino antes de juzgarlo es la
  lectura escondida (medida M1). }
procedure ColumnaEnElNombre(AResp: TJSONObject; const AIdent: string);

  procedure Una(AV: TJSONValue);
  begin
    if not (AV is TJSONObject) then
      Exit;
    var Uri := TJSONObject(AV).GetValue('uri');
    var Rng := TJSONObject(AV).GetValue('range');
    if (Uri = nil) or not (Rng is TJSONObject) then
      Exit;
    var Start := TJSONObject(Rng).GetValue('start');
    if not (Start is TJSONObject) then
      Exit;
    var L := TJSONObject(Start).GetValue('line');
    var C := TJSONObject(Start).GetValue('character');
    if (L = nil) or (C = nil) then
      Exit;
    var Ruta := TLspClient.UriToPath(Uri.Value);
    var Col := -1;
    var LaLinea := '';
    try
      var Lineas := LineasDelTexto(TLspClient.LoadSourceCode(Ruta));
      if (L.GetValue<Integer> >= 0) and (L.GetValue<Integer> <= High(Lineas)) then
        LaLinea := Lineas[L.GetValue<Integer>];
      if (LaLinea <> '') and (AIdent <> '') and
         not MismoIdentificador(IdentifierAt(LaLinea, C.GetValue<Integer>), AIdent) then
        Col := ColumnaDelNombrado(LaLinea, AIdent);
    except
      // sin leerlo no hay columna que poner
    end;
    if (Col < 0) and (C.GetValue<Integer> = 0) then
      Col := RoutineIdentCol(Ruta, L.GetValue<Integer>);
    if Col < 0 then
      Col := C.GetValue<Integer>;
    // uno que no es vacio (el del cuerpo entero de una rutina) se queda, con su principio en el nombre
    var Fin := TJSONObject(Rng).GetValue('end');
    if Fin is TJSONObject then
    begin
      var FL := TJSONObject(Fin).GetValue('line');
      var FC := TJSONObject(Fin).GetValue('character');
      if (FL <> nil) and (FC <> nil) and ((FL.GetValue<Integer> > L.GetValue<Integer>) or
         (FC.GetValue<Integer> > Col)) then
      begin
        TJSONObject(Start).RemovePair('character').Free;
        TJSONObject(Start).AddPair('character', TJSONNumber.Create(Col));
        Exit;
      end;
    end;
    var Empieza := -1;
    var Nombre := IdentifierAt(LaLinea, Col, Empieza); // el que hay en la columna que se contesta
    if Empieza <> Col then
      Nombre := '';
    var Linea := L.GetValue<Integer>; // lo de dentro del range se libera con el
    TJSONObject(AV).RemovePair('range').Free;
    TJSONObject(AV).AddPair('range', RangoDeNombre(Linea, Col, Nombre));
  end;

begin
  if AResp = nil then
    Exit;
  var V := AResp.GetValue('result');
  if V is TJSONArray then
    for var Item in TJSONArray(V) do
      Una(Item)
  else
    Una(V);
end;

{ Si la linea ALine (0-based) de APath es la cabecera de una rutina CON
  cuerpo, del implementation o de un programa: por EL lector de cuerpos
  (Lsp.PascalDecl, TUnidadPas.Cuerpos). False si no se deja leer. Con AChar,
  ademas, que el identificador de ahi sea el NOMBRE de la rutina (no un
  parametro, ni el tipo de uno, ni la clase que la cualifica). }
function EsCabeceraDeCuerpo(const APath: string; ALine: Integer; AChar: Integer = -1): Boolean;
begin
  Result := False;
  var Fuente: string;
  try
    Fuente := TLspClient.LoadSourceText(APath); // EL texto del motor (P3 de la 1.33)
  except
    Exit;
  end;
  // lo barato primero, sobre esa linea: el analisis de los cuerpos es de toda la unidad
  if AChar >= 0 then
  begin
    var Lineas := LineasDelTexto(Fuente);
    var Col: Integer;
    if (ALine < 0) or (ALine > High(Lineas)) or (IdentifierAt(Lineas[ALine], AChar, Col) = '') or
       (Col <> ColumnaDelNombreDeRutina(Lineas[ALine])) then
      Exit;
  end;
  for var C in CuerposDelFuente(Fuente) do
    if C.Linea = ALine then
      Exit(True);
end;

{ kind=definition promete el CUERPO, y sobre el nombre de la cabecera de un
  cuerpo el motor contesta su declaracion, la del interface o la de la clase
  (Mistral por Hermes, 24-dic-2026, tambien con kind=implementation; medido con
  una global, un metodo, un constructor, uno de clase y dos sobrecargas). Se le
  pregunta desde ESA declaracion, y contesta el cuerpo de su sobrecarga (de una
  global con su rango entero, de un metodo su cabecera, como desde cualquier
  otro sitio); si no vuelve a esta cabecera, se queda lo que vino. La
  declaracion esta en el mismo fichero (una unidad), que ya paso la puerta.
  Consume AResp y devuelve la que vale. }
function ElCuerpoDeSuCabecera(AResp: TJSONObject; AClient: TLspClient; const APath: string;
  ALine, AChar: Integer): TJSONObject;

  function EsDeAqui(const ALoc: TLoc): Boolean;
  begin
    Result := SameFileName(TLspClient.UriToPath(ALoc.Uri), TPath.GetFullPath(APath));
  end;

begin
  Result := AResp;
  var Decl, Cuerpo: TLoc;
  if (AResp = nil) or not ParseLoc(AResp.GetValue('result'), Decl) or (Decl.Line = ALine) or
     not EsDeAqui(Decl) or not EsCabeceraDeCuerpo(APath, ALine, AChar) then
    Exit;
  var DelCuerpo := AClient.Definition(Decl.Uri, Decl.Line, RoutineIdentCol(APath, Decl.Line));
  if (DelCuerpo <> nil) and ParseLoc(DelCuerpo.GetValue('result'), Cuerpo) and
     (Cuerpo.Line = ALine) and EsDeAqui(Cuerpo) then
  begin
    AResp.Free;
    Result := DelCuerpo;
  end
  else
    DelCuerpo.Free;
end;

{ kind=declaration de una rutina o de un parametro es la OTRA cabecera: desde la de
  su cuerpo (ADesde), el motor da la del interface o la de la clase. Es lo unico que
  sabe hacer su peticion declaration: en cualquier otro sitio contesta la rutina que lo
  contiene, y pedirsela siempre daba una linea falsa en 1 de cada 3 respuestas en codigo
  real (medido el 24-dic-2026). Asi que se pide solo sobre una cabecera, y vale solo si
  contesta otra que nombra AIdent. nil = no hay otra: la definicion es la declaracion. }
function LaOtraCabecera(AClient: TLspClient; const ADesde: TLoc; const AIdent: string): TJSONObject;

  // la columna de AIdent si esa linea es una cabecera que lo nombra; -1 si no
  function EnCabecera(const ALoc: TLoc): Integer;
  begin
    Result := -1;
    try
      var Lineas := LineasDelTexto(TLspClient.LoadSourceCode(TLspClient.UriToPath(ALoc.Uri)));
      if (ALoc.Line >= 0) and (ALoc.Line <= High(Lineas)) and
         (ColumnaDelNombreDeRutina(Lineas[ALoc.Line]) >= 0) then
        Result := ColumnaDelNombrado(Lineas[ALoc.Line], AIdent);
    except
      // la que no se deja leer no se juzga
    end;
  end;

begin
  var Col := EnCabecera(ADesde);
  if Col < 0 then
    Exit(nil);
  // al MISMO motor, que es el que ha llevado hasta ahi (Lsp.Session.AbreEn): con AcquireFor, una
  // unidad de la RTL o de otro proyecto arrancaba el suyo (revision de la 1.13.0)
  TLspSession.Instance.AbreEn(AClient, TLspClient.UriToPath(ADesde.Uri));
  Result := AClient.Declaration(ADesde.Uri, ADesde.Line, Col);
  var Otra: TLoc;
  if (Result <> nil) and ParseLoc(Result.GetValue('result'), Otra) and
     MotorPuedeEnsenar(TLspClient.UriToPath(Otra.Uri)) and
     not ((Otra.Line = ADesde.Line) and TLspClient.MismaUri(Otra.Uri, ADesde.Uri)) and
     (EnCabecera(Otra) >= 0) then
    Exit;
  FreeAndNil(Result);
end;

{ Shared helpers }

function NoSettingsNote(const ASettings: string): string;
begin
  if ASettings = '' then
    Result := MsgText(SN_LSP_NO_SETTINGS_WARNING)
  else
    // unos ajustes recortados lo dicen (LSP-037): las units de las carpetas
    // que esta sesion no puede leer no estan para el motor
    Result := NotaDeRecorte(ASettings);
end;

{ LO QUE EL MOTOR DICE DE FUERA (David, 9-oct-2026: "recortar y negar",
  coherente con LSP-014 de references). Los ajustes del motor ya no llevan
  las carpetas del proyecto que esta sesion no puede leer
  (Lsp.ConfigFabricator); lo que aun llega - una unit que el .dpr nombra con
  ruta de fuera - se niega aqui, donde la respuesta del motor entra en
  nuestro mundo, nombrando el identificador y nunca la ruta. }

{ Alguna ubicacion de una respuesta del motor (uri o targetUri, a cualquier
  nivel) es de algo que el motor no puede ensenar (MotorPuedeEnsenar: ni de
  la jaula ni del IDE; la RTL y los componentes instalados salen como
  siempre, este o no encendida la zona de biblioteca). }
// las uri / targetUri de una respuesta del motor, a cualquier profundidad:
// EL recorrido de quien juzga sus ubicaciones (de fuera, sin carpeta)
function UrisDeLaRespuesta(V: TJSONValue): TArray<string>;
begin
  Result := [];
  if V is TJSONArray then
  begin
    for var Item in TJSONArray(V) do
      Result := Result + UrisDeLaRespuesta(Item);
  end
  else if V is TJSONObject then
    for var Pair in TJSONObject(V) do
      if MatchText(Pair.JsonString.Value, ['uri', 'targetUri']) and
         (Pair.JsonValue is TJSONString) then
        Result := Result + [Pair.JsonValue.Value]
      else
        Result := Result + UrisDeLaRespuesta(Pair.JsonValue);
end;

function UbicacionDeFuera(V: TJSONValue): Boolean;
begin
  Result := False;
  for var U in UrisDeLaRespuesta(V) do
    if not MotorPuedeEnsenar(TLspClient.UriToPath(U)) then
      Exit(True);
end;

{ El identificador bajo el cursor, para nombrarlo en una negativa. }
function IdentificadorEn(const APath: string; ALine, AChar: Integer): string;
var
  Enc: string;
  Lines: TArray<string>;
begin
  Result := '';
  try
    Lines := LineasDelTexto(PatchLoadText(APath, Enc));
    if (ALine >= 0) and (ALine <= High(Lines)) then
      Result := IdentifierAt(Lines[ALine], AChar);
  except
  end;
end;

{ EL juez de una respuesta del motor que trae UBICACIONES: la negativa
  LSP-038 si alguna es de fuera (nombrando el identificador de APath en esa
  posicion, nunca la ruta), '' si no. Una regla, una salida: la llaman las
  cuatro respuestas que entran (observacion de Fable, 9-oct-2026). Son cuatro
  y no una porque son cuatro PETICIONES distintas al motor, cada una juzgada
  antes de que nadie la lea o la pinte: la definition de la cadena de
  kind=declaration (ANTES de leer el destino con RoutineIdentCol y de
  abrirlo en el motor: medida M1), la declaration directa del caso sin
  definicion, la respuesta plana de definition/implementation, y la
  definition con la que hover sabe DONDE esta lo que va a ensenar. }
function NegativaDeFuera(AResp: TJSONObject; const APath: string;
  ALine, AChar: Integer): string;
begin
  Result := '';
  if AResp = nil then
    Exit;
  // ...y antes, una uri SIN carpeta: el motor la pierde con un emoji en la
  // ruta, y LSP-038 decia "de fuera" de una unidad que estaba al lado
  for var U in UrisDeLaRespuesta(AResp.GetValue('result')) do
    if UriSinCarpeta(U) then
      Exit(MsgFmt(SR_LSP_MOTOR_SIN_CARPETA_FMT, [IdentificadorEn(APath, ALine, AChar),
        TLspClient.UriToPath(U)]));
  if UbicacionDeFuera(AResp.GetValue('result')) then
    Result := MsgFmt(SR_LSP_DEF_FUERA_FMT, [IdentificadorEn(APath, ALine, AChar)]);
end;

{ La negativa LSP-038 si la definicion que el motor da en esa posicion cae
  fuera; '' si no (o si no la da). El juez de DONDE esta un simbolo es su
  definicion: hover trae su firma y un enlace a su fichero. ASitio: la que da, tal cual (AHaySitio) }
function DefinicionDeFueraEn(AClient: TLspClient; const APath: string;
  ALine, AChar: Integer; out AHaySitio: Boolean; out ASitio: TLoc): string;
var
  Pending: Boolean;
  Resp: TJSONObject;
begin
  Resp := AClient.DefinitionResolved(TLspClient.PathToUri(APath), ALine, AChar, Pending);
  try
    AHaySitio := ParseLoc(Resp.GetValue('result'), ASitio);
    Result := NegativaDeFuera(Resp, APath, ALine, AChar);
  finally
    Resp.Free;
  end;
end;

{ Las carpetas donde se busca un include de APath, como dcc: la suya y las de su proyecto (ASuyo: la de su fuente
  principal y las de busqueda), cada una una vez y solo las que el motor puede ensenar. De NombresDeFuera y de
  delphi_symbols }
function CarpetasDeInclude(const APath: string; const ASuyo: TLoQueCompila): TArray<string>;
begin
  Result := [];
  for var C in [TPath.GetDirectoryName(TPath.GetFullPath(APath))] + ASuyo.Carpetas do
    if not RutaEnLista(C, Result) and TDirectory.Exists(C) and MotorPuedeEnsenar(C) then
      Result := Result + [C];
end;

{ La negativa LSP-039 si el proyecto de APath nombra en su .dpr units de
  FUERA: completion y signature contestan nombres sin decir de donde, y no
  hay a quien preguntar por cada uno (medido el 9-oct-2026: sus elementos
  traen label, kind, detail y sortText, nada mas). '' si no. }
function NombresDeFuera(const APath, ATool: string): string;
var
  Dproj: string;
  Units: TArray<string>;
begin
  Result := '';
  Dproj := TLspSession.Instance.FindDproj(APath);
  if Dproj <> '' then
  begin
    Units := UnitsDeFueraDelProyecto(Dproj);
    if Length(Units) > 0 then
      Exit(MsgFmt(SR_LSP_NOMBRES_FUERA_FMT, [string.Join(', ', Units), ATool]));
  end;
  // ...ni una directiva de include, suya o de otra unidad que el motor compile (IncludeDeFuera): lo que lista su .dpr
  // y las fuentes de las carpetas donde dcc busca; sin proyecto, las de su carpeta
  var Suyo := LoQueCompilaElProyecto(Dproj);
  // (la carpeta del fuente, desde la que se resuelve lo relativo: va la primera si se puede ensenar, y si no,
  // no se lista pero sigue siendo la suya - con Carpetas[0] reventaba el dia que no entrase en la lista)
  var SuCarpeta := TPath.GetDirectoryName(TPath.GetFullPath(APath));
  var Carpetas := CarpetasDeInclude(APath, Suyo);
  var Ficheros: TArray<string> := [TPath.GetFullPath(APath)] + Suyo.Listadas;
  if Suyo.Principal <> '' then
    Ficheros := Ficheros + [Suyo.Principal];
  for var C in Carpetas do
    Ficheros := Ficheros + WalkFiles(C, ['*.pas'], False, False);
  Result := IncludeDeFuera(Ficheros, Carpetas, SuCarpeta, ATool);
end;

{ Every object carrying a "uri" also gets the path in the format the rest of
  this server speaks, and the 1-based line next to the LSP 0-based one.
  Field 2026-08-25: definition was the ONE tool answering
  file:///srvd%3A/... with forward slashes, so an agent had to un-escape and
  re-slash by hand before it could chain the next call; and hover printed
  1-based lines while definition printed 0-based ones, in the same session. }
procedure DecorateLocations(V: TJSONValue);
var
  Obj: TJSONObject;
  Pair: TJSONPair;
  Item: TJSONValue;
  Rng, Start: TJSONObject;
  L: TJSONValue;
begin
  if V is TJSONArray then
  begin
    for Item in TJSONArray(V) do
      DecorateLocations(Item);
    Exit;
  end;
  if not (V is TJSONObject) then
    Exit;
  Obj := TJSONObject(V);
  // un LocationLink (targetUri + targetSelectionRange) como un Location (uri
  // + range): DelphiLSP no lo manda en lo medido, y habria salido crudo (M7
  // de los revisores de cierre)
  var KUri := 'uri';
  var KRng := 'range';
  if (Obj.GetValue(KUri) = nil) and (Obj.GetValue('targetUri') <> nil) then
  begin
    KUri := 'targetUri';
    KRng := 'targetSelectionRange';
  end;
  if (Obj.GetValue(KUri) <> nil) and (Obj.GetValue('path') = nil) then
  begin
    Obj.AddPair('path', TLspClient.UriToPath(Obj.GetValue(KUri).Value));
    Rng := Obj.GetValue(KRng) as TJSONObject;
    if Rng <> nil then
    begin
      Start := Rng.GetValue('start') as TJSONObject;
      if Start <> nil then
      begin
        L := Start.GetValue('line');
        // 'line', la 1-based de toda la casa (era 'line1': las tools del
        // motor y las de ficheros contaban con nombres distintos, 1.15.0)
        if L <> nil then
        begin
          // ...y las 0-based que toman las tools del motor, con el nombre de
          // los aciertos de search/references: se encadena sin hacer cuentas
          // (revisor de contrato de la 1.15.0)
          PonPosicion(Obj, L.GetValue<Integer>, Start.GetValue<Integer>('character', -1));
        end;
      end;
    end;
    // ...y el uri se va: es la MISMA ruta (file:///srvd%3A/...), que ninguna
    // tool acepta como argumento; iba dos veces en cada ubicacion (1.15.0)
    Obj.RemovePair(KUri).Free;
  end;
  for Pair in Obj do
    DecorateLocations(Pair.JsonValue);
end;

const
  // los campos de una respuesta del motor que son TEXTO del fuente (la firma de
  // signature, las etiquetas de completion, el markdown de hover): van tal
  // cual (Lsp.Mascara.EnmascaraJsonSalvo), y una constante con una ruta salia
  // con la letra virtual; uri, path y lo demas, enmascarados
  CONTENIDO_DEL_MOTOR: array [0 .. 9] of string = ('label', 'detail',
    'documentation', 'value', 'insertText', 'filterText', 'sortText', 'newText',
    'name', 'text');
  // ...y los de symbols: la declaracion leida del fuente, sus etiquetas del
  // resumen y los uses del digest
  CONTENIDO_DE_SYMBOLS: array [0 .. 5] of string = ('decl', 'name', 'detail',
    'ident', 'symbols', 'uses');

{ EL error del motor con su nota: LSP-022 y, si revento (-32603) con un
  fichero sin proyecto (la nota trae LSP-021), la pista LSP-036 - junto a su
  .dproj suele contestar (8-oct-2026). Lo componian a mano RenderResult y
  symbols. }
{ El error del motor es que revento por DENTRO (-32603, "Internal server error"):
  no habla de lo que se le pidio. LA pregunta de ErrorDelMotor y de signature,
  que con el no culpa a la posicion (S6 de la 1.32). }
function EsFalloInternoDelMotor(AErr: TJSONValue): Boolean;
begin
  Result := (AErr is TJSONObject) and (TJSONObject(AErr).GetValue<Integer>('code', 0) = -32603);
end;

function ErrorDelMotor(AErr: TJSONValue; const ANote: string): string;
begin
  Result := MsgFmt(SR_LSP_ERROR_FMT, [AErr.ToJSON]);
  // reventado DENTRO (-32603): sin proyecto, LSP-036; con el, LSP-056 - medido con
  // varias peticiones a la vez sobre un proyecto recien cargado (S6 de la 1.32)
  if EsFalloInternoDelMotor(AErr) then
    if HasMsg(ANote, SN_LSP_NO_SETTINGS_WARNING) then
      Result := Result + MsgText(SN_LSP_HINT_SIN_PROYECTO)
    else
      Result := Result + MsgText(SN_LSP_HINT_MOTOR_CARGANDO);
  Result := Result + ANote;
end;

{ Extracts "result" from a full JSON-RPC response and renders it, adding a
  filesystem path next to any "uri" for agent convenience. Frees AResp. Un null
  contesta ANulo si llega: una tool con sus propias causas lo dice ella. }
function RenderResult(AResp: TJSONObject; const ANote: string; const ANulo: string = ''): string;
var
  V: TJSONValue;
  Err: TJSONValue;
begin
  try
    Err := AResp.GetValue('error');
    if Err <> nil then
      Exit(ErrorDelMotor(Err, ANote));
    V := AResp.GetValue('result');
    if (V = nil) or (V is TJSONNull) then
      Exit(if ANulo <> '' then ANulo else MsgText(SN_LSP_NULL_NOTE) + ANote);
    DecorateLocations(V);
    Result := EnmascaraJsonSalvo(V.ToJSON, CONTENIDO_DEL_MOTOR, ANote);
  finally
    AResp.Free;
  end;
end;

const
  // LSP SymbolKind 1..26, as short lower-case labels
  SYMBOL_KIND_NAMES: array[1..26] of string = (
    'file', 'module', 'namespace', 'package', 'class', 'method', 'property',
    'field', 'constructor', 'enum', 'interface', 'function', 'variable',
    'constant', 'string', 'number', 'boolean', 'array', 'object', 'key',
    'null', 'enum-member', 'struct', 'event', 'operator', 'type-param');

function SymKindName(const ANode: TJSONObject): string;
var
  K: Integer;
begin
  K := ANode.GetValue<Integer>('kind', 0);
  if (K >= Low(SYMBOL_KIND_NAMES)) and (K <= High(SYMBOL_KIND_NAMES)) then
    Result := SYMBOL_KIND_NAMES[K]
  else
    Result := 'symbol';
end;

{ La declaracion REAL, leida del FUENTE, que empieza en la linea 0-based
  ADesde; AHasta devuelve la ultima linea usada. Une las lineas siguientes
  mientras la sentencia no ha terminado -un ';' con todos los parentesis
  cerrados-, porque una firma partida en varias lineas no dice nada leida a
  medias.

  Por que vive suelta y no dentro del digest de carpeta, que es donde nacio:
  la necesitan DOS caminos. El digest lee el fuente y acierta; el camino de UN
  fichero se fiaba del "name" que da DelphiLSP, que NO es un nombre sino una
  FIRMA RENDERIZADA, y pierde cosas. Medido el 2026-09-20 con una unidad
  sonda:

    fuente:   function Alta(const A: string; B: Integer = 0): Boolean;
    DelphiLSP: Alta(const A: string; B: Integer): Boolean
    fuente:   FBuffer: array [0 .. 7] of Byte;
    DelphiLSP: FBuffer: Byte

  Un parametro opcional pasa por obligatorio y un array desaparece. Un agente
  que respeta esa firma escribe una llamada que no compila, y lo peor que
  puede hacer una tool de lectura es contestar algo FALSO con seguridad. El
  arbol, los kinds y las lineas siguen siendo del LSP: lo unico que se deja de
  creer es su forma de escribir una declaracion. }
function StatementAt(const ALines, AVista: TArray<string>; AUnidad: TUnidadPas;
  ADesde: Integer; out AHasta: Integer): string;
const
  // el tope de lineas que une una declaracion: de seguridad (un fuente mal
  // formado no se une entero), no de forma
  MAX_LINEAS_SENTENCIA = 400;

  // Cuantos '(' quedan abiertos en AText (la vista: sin comentarios), fuera
  // de sus cadenas: el '(' de una cadena no abre nada
  function Unbalanced(const AText: string): Integer;
  var
    I, N: Integer;
  begin
    Result := 0;
    I := 1;
    while I <= Length(AText) do
    begin
      N := QuoteLen(AText, I);
      if N > 0 then
      begin
        Inc(I, N);
        Continue;
      end;
      // ...y '[': los parametros de una property indexada (Items[AIndex: Integer;
      // ASub: Integer]) tambien llevan ';' dentro, como el lector (LeeFirma) los cuenta
      // (P10 del cierre de la 1.34: el digest la cortaba en su primer ';')
      if CharInSet(AText[I], ['(', '[']) then
        Inc(Result)
      else if CharInSet(AText[I], [')', ']']) then
        Dec(Result);
      Inc(I);
    end;
    if Result < 0 then
      Result := 0;
  end;

var
  K, J: Integer;
  Vista: string;
  Ventana: TArray<string>;      // las lineas que se pueden unir, desde ADesde
  Clases: TArray<TClasePascal>; // las de la ventana unida con #10
  Ini: TArray<Integer>;         // donde empieza cada linea de la ventana
  Incluida: TArray<Boolean>;
  Partes: TArray<Integer>;      // las lineas que van, en orden

  // la linea J de la ventana empieza dentro de un comentario (o de una cadena
  // de varias lineas) que viene de la de antes
  function EmpiezaDentro(AJ: Integer): Boolean;
  begin
    Result := (AJ > 0) and (Clases[Ini[AJ] - 1] <> cpCodigo);
  end;

  // lo que se une de la linea J: el fuente, sin el resto de un comentario
  // que no va (el de una linea saltada) y sin su // si detras va otra (unido
  // en una linea, el // comentaba lo que siguiera: medido en la revision de
  // la 1.10.0, 'function Baz(X: Integer; // la x Y: Integer)...')
  function Pieza(AJ: Integer; AUltima: Boolean): string;
  var
    Desde, Hasta: Integer;
  begin
    Desde := 1;
    Hasta := Length(Ventana[AJ]);
    if EmpiezaDentro(AJ) and not Incluida[AJ - 1] then
      while (Desde <= Hasta) and (Clases[Ini[AJ] + Desde - 1] <> cpCodigo) do
        Inc(Desde);
    if not AUltima then
      for var C := Desde to Hasta do
        if Clases[Ini[AJ] + C - 1] = cpLinea then
        begin
          Hasta := C - 1;
          Break;
        end;
    Result := Copy(Ventana[AJ], Desde, Hasta - Desde + 1).Trim;
  end;

begin
  AHasta := ADesde;
  if (ADesde < 0) or (ADesde > High(ALines)) then
    Exit('');
  // las lineas que la union puede tocar (ADesde y hasta MAX_LINEAS_SENTENCIA
  // mas), leidas por EL lexico con el estado que traen: que linea sigue
  // dentro de un comentario. Eran ocho: un enum de doce miembros, una rutina
  // de diez parametros uno por linea (sin su tipo de retorno) o un uses largo
  // salian cortados (revisor 7, M4: se arreglo el uses y no el punto)
  Ventana := Copy(ALines, ADesde, Min(High(ALines), ADesde + MAX_LINEAS_SENTENCIA) - ADesde + 1);
  Clases := ClasesPascal(string.Join(#10, Ventana));
  SetLength(Ini, Length(Ventana));
  SetLength(Incluida, Length(Ventana));
  Ini[0] := 1;
  for J := 1 to High(Ventana) do
    Ini[J] := Ini[J - 1] + Length(Ventana[J - 1]) + 1;
  Incluida[0] := True;
  Partes := [0];
  // lo que se DEVUELVE es el fuente tal cual (ALines); lo que DECIDE es su
  // vista sin comentarios (AVista: BlankComments, alineada con ALines). Un
  // '// la nota' detras de una firma la dejaba sin su ';' final y se pegaba
  // la declaracion de la linea siguiente, que desaparecia del digest
  // (medido con la sonda del lexico, 2-oct-2026)
  Result := ALines[ADesde].Trim;
  Vista := AVista[ADesde].Trim;
  K := ADesde;
  // Una cabecera de class/record/interface ABRE un bloque; no es una
  // sentencia a medias, y unirle lo que viene detras pegaba el primer campo
  // a la linea de la clase. Cual lo es lo dice EL lector de clases: con una
  // regex, la de un generico (TFoo<T: class> = class) no lo era y se pegaba
  // (revision de la 1.13.0, medido en vendor\src\Resources)
  var Tipo := AUnidad.TipoQueEmpiezaEn(ADesde);
  if (Tipo <> nil) and (Tipo.Clase in [ctClase, ctRegistro, ctInterfaz, ctAyudante]) and
     not Tipo.SinCuerpo and not Vista.EndsWith(';') then
    Exit;
  // Un ';' DENTRO de la lista de parametros es un separador, no el final de
  // nada: "function Alta(const A, B: string; C: Integer;" parece terminada y
  // no lo esta, asi que se perdian el tipo de retorno y el valor por defecto.
  while (K < High(ALines)) and (K - ADesde < MAX_LINEAS_SENTENCIA) and
        (not Vista.EndsWith(';') or (Unbalanced(Vista) > 0)) and
        not Vista.EndsWith('=') do
  begin
    Inc(K);
    if ALines[K].Trim = '' then
      Break;
    // Una linea que es SOLO comentario o directiva se salta al unir: una
    // property partida en tres con una nota en medio volvia como
    // "property Cosa: string read FCosa { la nota } write FCosa;". No es
    // falso, pero es ruido dentro de lo unico que el lector va a copiar.
    // Solo la linea ENTERA (la que en la vista queda en blanco): los
    // comentarios de dentro se quedan, que lo que se devuelve es el fuente.
    // Y la que CIERRA un comentario abierto en una linea que si va, va: se
    // saltaba, y 'function Tres(A: Integer { the a' salia sin su cierre
    // (revision de la 1.10.0, medido)
    J := K - ADesde;
    Incluida[J] := (AVista[K].Trim <> '') or (EmpiezaDentro(J) and Incluida[J - 1]);
    if not Incluida[J] then
      Continue;
    Partes := Partes + [J];
    Vista := Vista + ' ' + AVista[K].Trim;
  end;
  AHasta := K;
  Result := '';
  for J := 0 to High(Partes) do
    Result := Result + IfThen(J > 0, ' ', '') + Pieza(Partes[J], J = High(Partes));
end;

{ El identificador, sacado del "name" del LSP: lo que hay antes del primer
  '(' o ':'. Filtrar sobre el nombre entero era filtrar sobre una firma
  renderizada - filter="string" casaba con todo lo que DEVUELVE un string, en
  una tool cuyo parametro se llama "busca por nombre". }
function IdentOf(const AName: string): string;
var
  I: Integer;
begin
  Result := AName.Trim;
  I := Result.IndexOfAny(['(', ':']);
  if I >= 0 then
    Result := Result.Substring(0, I).Trim;
end;

{ La linea del simbolo EN BASE 1, que es como cuenta delphi_read y como
  cuenta el campo "line" de delphi_search. El motor LSP las da en base 0 y
  este digest las publicaba tal cual en modo FICHERO ("@30" para la linea 31)
  mientras el modo CARPETA publicaba base 1 - misma tool, mismo nombre de
  campo, dos convenios, y nada que lo dijera. Un agente que llevara una linea
  del digest a delphi_read o a un ancla caia una linea desplazada (medido
  2026-09-20). Se unifican en base 1 y el 0 viaja aparte en "line0", que es
  el convenio que ya usa delphi_search para las tools de LSP. }
function SymLine(const ANode: TJSONObject): Integer;
var
  R, S: TJSONValue;
begin
  Result := -1;
  R := ANode.GetValue('selectionRange');
  if R = nil then
    R := ANode.GetValue('range');
  if R is TJSONObject then
  begin
    S := TJSONObject(R).GetValue('start');
    if S is TJSONObject then
      Result := TJSONObject(S).GetValue<Integer>('line', -1);
  end;
end;

function SymLine1(const ANode: TJSONObject): Integer;
begin
  Result := SymLine(ANode);
  if Result >= 0 then
    Inc(Result);
end;

function SymCountDeep(const AArr: TJSONArray): Integer;
var
  V: TJSONValue;
begin
  Result := 0;
  if AArr = nil then
    Exit;
  for V in AArr do
    if V is TJSONObject then
      Result := Result + 1 + SymCountDeep(SymChildren(TJSONObject(V)));
end;

{ 'function PathDenied(const APath: string): string @40', containers add
  ' (+N inside)', a uses clause collapses to 'uses (12 units) @1'. }
function SymLabel(const ANode: TJSONObject): string;
var
  Ch: TJSONArray;
  Nm: string;
begin
  Nm := ANode.GetValue<string>('name', '?');
  Ch := SymChildren(ANode);
  if SameText(Nm, 'uses') and (Ch <> nil) then
    Exit(Format('uses (%d units) @%d', [Ch.Count, SymLine1(ANode)]));
  // La declaracion del FUENTE manda sobre la firma renderizada del LSP, y
  // ademas ya dice ella sola si es function, procedure o property: poner
  // delante la palabra del kind sobraba, y encima mentia - DelphiLSP marca
  // como "method" una rutina GLOBAL, porque para el kind 6 es cualquier
  // rutina. Cuando no hay declaracion legible se vuelve a lo de antes.
  var Decl := ANode.GetValue<string>('decl', '');
  if Decl <> '' then
  begin
    // El resumen existe para ser BARATO: decir la verdad cuesta (una firma
    // real es mas larga que la que renderiza el LSP, que se come la mitad),
    // y eso esta bien pagado, pero sin tope una firma monstruosa se lleva el
    // ahorro por delante. El ';' final tampoco aporta nada aqui. Quien
    // necesite la firma COMPLETA tiene filter="nombre" y mode="full", que es
    // exactamente para lo que estan.
    if Decl.EndsWith(';') then
      Decl := Decl.Substring(0, Decl.Length - 1);
    Decl := LineaCitada(Decl, 110); // EL corte con su marca (Lsp.Listas)
    Result := Format('%s @%d', [Decl, SymLine1(ANode)]);
  end
  else
    Result := Format('%s %s @%d', [SymKindName(ANode), Nm, SymLine1(ANode)]);
  if (Ch <> nil) and (Ch.Count > 0) then
    Result := Result + MsgFmt(SF_SYMBOLS_DENTRO_FMT, [Ch.Count]);
end;

{ Le pone a cada simbolo del arbol su declaracion REAL y su identificador
  limpio, en UNA pasada de la que comen los tres modos (full, summary y
  filter). Si cada modo lo sacase por su cuenta acabarian diciendo cosas
  distintas del mismo simbolo, que es como nacieron los gemelos de este mes.

  Solo los kinds que SON una declaracion: en la clausula uses cada unit es un
  simbolo de kind "file" y unir desde su linea se tragaria la clausula entera. }
procedure DecorateSymbolDecls(V: TJSONValue; const ALines, AVista: TArray<string>;
  AUnidad: TUnidadPas);
const
  DECLARAN = [5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 22, 23];
var
  Obj: TJSONObject;
  Item: TJSONValue;
  Ln, Fin: Integer;
  Nm, Decl: string;
begin
  if V is TJSONArray then
  begin
    for Item in TJSONArray(V) do
      DecorateSymbolDecls(Item, ALines, AVista, AUnidad);
    Exit;
  end;
  if not (V is TJSONObject) then
    Exit;
  Obj := TJSONObject(V);
  Nm := Obj.GetValue<string>('name', '');
  if (Nm <> '') and (Obj.GetValue('range') <> nil) then
  begin
    if Obj.GetValue('ident') = nil then
      Obj.AddPair('ident', IdentOf(Nm));
    Ln := SymLine(Obj);
    if (Obj.GetValue<Integer>('kind', 0) in DECLARAN) and (Ln >= 0) and
       (Obj.GetValue('decl') = nil) then
    begin
      Decl := StatementAt(ALines, AVista, AUnidad, Ln, Fin);
      if Decl <> '' then
        Obj.AddPair('decl', Decl);
    end;
  end;
  DecorateSymbolDecls(SymChildren(Obj), ALines, AVista, AUnidad);
end;

{ El arbol de un fichero tal como sale (mode=full, o el automatico de uno
  pequeno): lo que el motor repite sin decir nada se quita - el
  selectionRange igual al range (DelphiLSP los da iguales; SymLine cae al
  range), los children vacios y el detail vacio (revisor de tokens,
  4-oct-2026: casi la mitad del arbol). }
procedure AdelgazaArbol(V: TJSONValue);
var
  Obj: TJSONObject;
  C: TJSONArray;
begin
  if V is TJSONArray then
  begin
    for var Item in TJSONArray(V) do
      AdelgazaArbol(Item);
    Exit;
  end;
  if not (V is TJSONObject) then
    Exit;
  Obj := TJSONObject(V);
  if (Obj.GetValue('selectionRange') <> nil) and (Obj.GetValue('range') <> nil) and
     (Obj.GetValue('selectionRange').ToJSON = Obj.GetValue('range').ToJSON) then
    Obj.RemovePair('selectionRange').Free;
  C := SymChildren(Obj);
  if (C <> nil) and (C.Count = 0) then
    Obj.RemovePair('children').Free
  else if C <> nil then
    AdelgazaArbol(C);
  if (Obj.GetValue('detail') <> nil) and (Obj.GetValue<string>('detail', '') = '') then
    Obj.RemovePair('detail').Free;
end;

{ The compact skeleton: each top-level section with its direct members as
  one-line labels; grandchildren stay as counts. }
function SummaryOfSymbols(const AArr: TJSONArray; AFullLen: Integer;
  AAuto: Boolean): string;
var
  Ret, SecObj: TJSONObject;
  Sections, Syms: TJSONArray;
  V, CV: TJSONValue;
  N: TJSONObject;
begin
  Ret := TJSONObject.Create;
  try
    Ret.AddPair('mode', 'summary');
    Sections := TJSONArray.Create;
    Ret.AddPair('sections', Sections);
    // Un .dpr no tiene secciones: DelphiLSP devuelve el arbol PLANO, cada
    // rutina en la raiz y sin hijos. Tratar la raiz como "secciones" sacaba
    // trece secciones con "symbols": [] - que se lee como "esta rutina no
    // tiene nada dentro", justo lo contrario de la verdad (medido el
    // 2026-09-20 sobre DelphiLspMcp.dpr). Lo que no tiene hijos no es una
    // seccion: es un simbolo de primer nivel.
    var Sueltos := TJSONArray.Create;
    Ret.AddPair('symbols', Sueltos);
    for V in AArr do
    begin
      if not (V is TJSONObject) then
        Continue;
      N := TJSONObject(V);
      if (SymChildren(N) = nil) or (SymChildren(N).Count = 0) then
      begin
        Sueltos.Add(SymLabel(N));
        Continue;
      end;
      SecObj := TJSONObject.Create;
      Sections.AddElement(SecObj);
      SecObj.AddPair('section', N.GetValue<string>('name', '?'));
      PonPosicion(SecObj, SymLine(N));
      Syms := TJSONArray.Create;
      SecObj.AddPair('symbols', Syms);
      if SymChildren(N) <> nil then
        for CV in SymChildren(N) do
          if CV is TJSONObject then
            Syms.Add(SymLabel(TJSONObject(CV)));
    end;
    if Sections.Count = 0 then
      Ret.RemovePair('sections').Free;
    if Sueltos.Count = 0 then
      Ret.RemovePair('symbols').Free;
    Ret.AddPair('totalSymbols', TJSONNumber.Create(SymCountDeep(AArr)));
    if AAuto then
      Ret.AddPair('autoNote', MsgFmt(SN_SYMBOLS_AUTO_FMT, [AFullLen]));
    Ret.AddPair('note', MsgText(SN_SYMBOLS_SUMMARY_NOTE));
    Result := Ret.ToJSON;
  finally
    Ret.Free;
  end;
end;

{ Name search inside the tree: only what matches, with kind, line and the
  container it lives in. AFilter arrives lower-case. }
function FilterSymbols(const AArr: TJSONArray; const AFilter: string): string;
var
  Ret: TJSONObject;
  Hits: TJSONArray;
  Total: Integer;

  procedure Walk(const Arr: TJSONArray; const APath: string);
  var
    V: TJSONValue;
    N, H: TJSONObject;
    Nm, Sub: string;
    Ch: TJSONArray;
  begin
    if Arr = nil then
      Exit;
    for V in Arr do
    begin
      if not (V is TJSONObject) then
        Continue;
      N := TJSONObject(V);
      Nm := N.GetValue<string>('name', '');
      Ch := SymChildren(N);
      // Se busca por NOMBRE, que es lo que promete el parametro. Antes se
      // buscaba dentro del "name" del LSP, que es una FIRMA renderizada: con
      // filter="string" casaba todo lo que devuelve un string o recibe uno.
      var Id := N.GetValue<string>('ident', '');
      if Id = '' then
        Id := IdentOf(Nm);
      if SinMayusculas(Id).Contains(AFilter) then
      begin
        Inc(Total);
        if Hits.Count < 100 then
        begin
          H := TJSONObject.Create;
          Hits.AddElement(H);
          H.AddPair('name', Id);
          // Y la declaracion, tal y como esta escrita en el fuente.
          var D := N.GetValue<string>('decl', '');
          if D = '' then
            D := Nm;
          H.AddPair('decl', D);
          H.AddPair('kind', SymKindName(N));
          PonPosicion(H, SymLine(N));
          if APath <> '' then
            H.AddPair('in', APath);
          if (Ch <> nil) and (Ch.Count > 0) then
            H.AddPair('members', TJSONNumber.Create(Ch.Count));
        end;
      end;
      if APath = '' then
        Sub := Id
      else
        Sub := APath + ' > ' + Id;
      Walk(Ch, Sub);
    end;
  end;

begin
  Total := 0;
  Ret := TJSONObject.Create;
  try
    Hits := TJSONArray.Create;
    Ret.AddPair('filter', AFilter);
    Ret.AddPair('matches', Hits);
    Walk(AArr, '');
    Ret.AddPair('total', TJSONNumber.Create(Total));
    if Total > Hits.Count then
      Ret.AddPair('truncated', TJSONBool.Create(True));
    if Total = 0 then
      Ret.AddPair('note', MsgText(SN_SYMBOLS_FILTER_NONE));
    Result := Ret.ToJSON;
  finally
    Ret.Free;
  end;
end;

{ TDelphiSymbolsTool }

constructor TDelphiSymbolsTool.Create;
begin
  inherited;
  FName := 'delphi_symbols';
  FDescription := SD_LSP_SYMBOLS;
end;

// PositionOutOfRange vivia AQUI, en la implementation, o sea invisible para
// las otras unidades - y por eso cuatro tools validaban la posicion y dos no.
// Se mudo a Lsp.Patch, que es donde ya miran todas. Ver alli el porque.

{ Whether this is a file DelphiLSP can say anything about at all. Answering
  `[]` for a .txt reads as "this unit has no symbols" (measured 2026-08-25). }
function NotDelphiSource(const APath: string): string;
begin
  // la guarda PRIMERO: sin ruta decia "() no es un fuente Delphi"; ahora
  // GUARD-018 (falta la ruta), y fuera de la jaula su negativa de siempre
  Result := ReadPathDenied(APath);
  if Result <> '' then
    Exit;
  // la regla de las siete (Lsp.Patch): carpeta, no esta, no es Pascal
  Result := NoEsFuenteDelphi(APath);
end;

{ What a unit OFFERS, from its interface section alone: the declarations a
  caller can use, without a single body. Read as text, no language server
  involved - it has to stay cheap enough to run over a whole folder.

  Why: orienting yourself in somebody else's code cost one delphi_read per
  file, and 90% of what you need is in the interface sections (measured
  2026-08-25, a maintenance job on another agent's project: 12 calls to get
  the picture, 7 of them reads). }
function InterfaceDigest(const APath: string): TJSONObject;
var
  Text, Enc, L, Seccion: string;
  Lines, Vista: TArray<string>;
  Arr: TJSONArray;
  Obj: TJSONObject;
  I, J, Kept, LinInt, ColInt, LinImp, ColImp, Nada: Integer;
  U: TUnidadPas;
  Dueno: TTipoPas;

  // Una declaracion puede ocupar varias lineas y quien lee la necesita
  // ENTERA. El como vive ahora en StatementAt, ahi arriba, porque el camino
  // de UN fichero tambien lo necesita: el digest de carpeta acertaba con las
  // firmas y el otro camino las daba mal, leyendo lo MISMO de sitios
  // distintos (medido 2026-09-20).
  function WholeStatement(var AIdx: Integer): string;
  var
    Fin: Integer;
  begin
    Result := StatementAt(Lines, Vista, U, AIdx, Fin);
    AIdx := Fin;
  end;

begin
  Result := TJSONObject.Create;
  Result.AddPair('unit', TPath.GetFileNameWithoutExtension(APath));
  Result.AddPair('path', APath);
  try
    Text := PatchLoadText(APath, Enc);
  except
    Result.AddPair('error', MsgText(SN_LSP_NO_SE_PUEDE_LEER));
    Exit;
  end;
  Lines := LineasDelTexto(Text); // las del LSP: CR, LF y CRLF son saltos
  // la estructura (interface, uses, la clase, su end;, cada declaracion) se
  // lee en la vista sin comentarios, alineada con Lines: un 'procedure
  // Vieja;' dentro de un comentario de llave salia como declaracion (medido
  // con la sonda del lexico, 2-oct-2026)
  Vista := LineasDelTexto(BlankComments(Text));
  // de quien es cada declaracion: EL lector de clases (Lsp.PascalDecl), con
  // la linea donde empieza y acaba cada tipo. Aqui se abria con una regex y
  // se cerraba en el primer 'end;': un record anidado cerraba la clase y lo
  // de detras quedaba sin dueno (censo del 4-oct-2026)
  try
    U := LeeFuentePascal(Text);
  except
    Result.Free;
    raise;
  end;
  try
  Arr := TJSONArray.Create;
  Result.AddPair('declares', Arr);
  // LA regla de la seccion (Lsp.ClausulaUses.FinDeSeccion, por lineas): la
  // primera vez que la palabra sale entera en el codigo, este donde este en
  // su linea. Se buscaba una linea que solo dijera 'interface' o
  // 'implementation': con 'implementation uses X;' las rutinas del
  // implementation salian como de la interfaz, y con 'unit X; interface' no
  // salia nada (revisor del paisaje de la 1.27, B2). Solo en una unit: un
  // programa no tiene secciones, y su 'IX = interface' no es una
  var Codigo := CodigoPascal(Text);
  if (U.Nombre = '') or not SeccionEnLineas(Codigo, 'interface', LinInt, Nada, ColInt) then
    LinInt := MaxInt;
  if (U.Nombre = '') or not SeccionEnLineas(Codigo, 'implementation', LinImp, ColImp, Nada) then
    LinImp := MaxInt;
  Seccion := '';
  Kept := 0;
  I := 0;
  // las de cada linea, compiladas UNA vez por unidad: eran seis por linea de la interfaz, y
  // un delphi_symbols de una carpeta las pagaba en todas sus unidades (W2 de la 1.35)
  var RUses := TRegEx.Create('(?i)^uses\b');
  var RSeccion := TRegEx.Create('(?i)^(type|const|var|threadvar|resourcestring)\b[ ]*(.*)$');
  var RRutina := TRegEx.Create('(?i)^' + PatronInicioDeRutina(True) + '\b');
  var RTipo := TRegEx.Create('^' + PATRON_IDENT + '\s*=\s*(class|record|interface|packed|\()');
  var RIgual := TRegEx.Create('(?i)^' + PATRON_IDENT + '\s*=\s*');
  var RCampo := TRegEx.Create('^' + PATRON_IDENT + '\s*:\s*' + PATRON_IDENT);
  while (I <= High(Lines)) and (I <= LinImp) do
  begin
    if I < LinInt then
    begin
      Inc(I);
      Continue;
    end;
    // de la linea, lo que es del interface: detras de su palabra y delante
    // de la del implementation
    var Desde := 1;
    var Hasta := Length(Vista[I]);
    if I = LinInt then
      Desde := ColInt;
    if I = LinImp then
      Hasta := ColImp - 1;
    L := Copy(Vista[I], Desde, Hasta - Desde + 1).Trim;
    if ((I = LinInt) or (I = LinImp)) and (L = '') then
    begin
      Inc(I);
      Continue;
    end;
    if RUses.IsMatch(L) then
    begin
      // los nombres, de EL lector (Lsp.PascalDecl): unir lineas cortaba un
      // uses de mas de nueve - StatementAt une como mucho nueve - (medido el
      // 10-oct-2026: doce unidades salian ocho y una coma colgando). Las dos
      // ramas de un {$IFDEF} que comparten clausula van, una vez cada nombre
      // (las que cierran cada una con su ';' no: el lector para en el
      // primero). Y una vez la clave: dos clausulas en ramas la repetian
      // (revisor 7, B4/B5)
      if Result.GetValue('uses') = nil then
      begin
        var Usos: TArray<string> := [];
        for var N in U.UsesInterface do
          if IndexText(N, Usos) < 0 then
            Usos := Usos + [N];
        Result.AddPair('uses', string.Join(', ', Usos));
      end;
      // ...y la clausula entera se salta, hasta su ';'
      while (I < High(Lines)) and not Vista[I].TrimRight.EndsWith(';') do
        Inc(I);
      Inc(I);
      Continue;
    end;
    // la seccion en curso, y la palabra con una declaracion en la MISMA linea
    // (const MAX = 1;): se lee la declaracion. Se perdian, y las constantes
    // con tipo y las variables de la interfaz, que solo se aceptaban dentro
    // de un tipo (Opus en Hermes, 1.22.1)
    var MSec := RSeccion.Match(L);
    if MSec.Success then
    begin
      Seccion := LowerCase(MSec.Groups[1].Value);
      if GrupoDe(MSec, 2).Trim = '' then
      begin
        Inc(I);
        Continue;
      end;
      L := MSec.Groups[2].Value.Trim;
    end;
    // which type we are inside: a flat list left the reader guessing which
    // member belonged to which class, and hid the private fields entirely -
    // one of them being the subject of a refactor. (La linea del nombre de un
    // tipo es de donde se declara; un helper es un tipo con bloque tambien)
    Dueno := U.TipoEnLinea(I, [ctClase, ctRegistro, ctInterfaz, ctAyudante, ctOtro], True);
    J := I;
    // la cabecera de un tipo, del lector: la de un generico (TFoo<T: class,
    // constructor> = class) no casaba con las regex y no salia. Los blancos,
    // \s: con [ ] un fuente con tabuladores perdia class<TAB>procedure y
    // X<TAB>=<TAB>1 (A26 de la 1.23, medido)
    if (U.TipoQueEmpiezaEn(I) <> nil) or
       RRutina.IsMatch(L) or RTipo.IsMatch(L) or RIgual.IsMatch(L) or
       (((Dueno <> nil) or MatchText(Seccion, ['const', 'var', 'threadvar', 'resourcestring'])) and
        RCampo.IsMatch(L)) then
    begin
      Inc(Kept);
      if Arr.Count < 300 then
      begin
        Obj := TJSONObject.Create;
        Arr.AddElement(Obj);
        Obj.AddPair('decl', WholeStatement(J));
        if Dueno <> nil then
          Obj.AddPair('of', Dueno.NombreCompleto);
        PonPosicion(Obj, I);
      end
      else
        J := I;
    end;
    if J > I then
      I := J;
    Inc(I);
  end;
  Result.AddPair('total', TJSONNumber.Create(Kept));
  if Kept > Arr.Count then
    Result.AddPair('truncated', TJSONBool.Create(True));
  finally
    U.Free;
  end;
end;

const
  // el resumen de una carpeta, por TAMANO (~6K tokens) y no por numero de
  // unidades: con 60 unidades src\Server daba 40K (revisor de tokens,
  // 4-oct-2026); lo que no entra se NOMBRA, hasta tantos nombres
  TOPE_DIGEST_CARPETA = 24000;
  MAX_NOMBRES_FUERA = 200;

function TDelphiSymbolsTool.ExecuteWithParams(const Params: TDelphiSymbolsParams): string;
var
  Client: TLspClient;
  Settings, Folder: string;
begin
  // A FOLDER means "what is in here", answered from the interface sections of
  // every unit at once: the question somebody arriving at unfamiliar code
  // actually has, and it used to cost one call per file.
  // "...\dev4\" is the same folder as "...\dev4": answering "no es un fuente
  // Delphi ()" - with an empty extension - for a trailing separator cost a
  // call and read as "folders are not supported", which is the opposite of
  // what this now does (field round 12).
  Folder := SinBarraFinal(Params.Path.Trim);
  if TDirectory.Exists(Folder) then
  begin
    Result := ReadPathDenied(Folder);
    if Result <> '' then
      Exit;
    // mode y filter son de un FICHERO: con una carpeta se ignoraban en
    // silencio (test completo de Opus de la 1.22.0); se dice, como en las
    // tools de varios comandos (Lsp.Guard.ParametroQueNoVa)
    var Suyos, VaCon: string;
    var Sobra := ParametroQueNoVa('folder', ['folder', 'path', 'file', 'path mode filter'],
      ['path', Params.Path, '', 'mode', Params.Mode, '', 'filter', Params.Filter, ''], Suyos, VaCon);
    if Sobra <> '' then
      Exit(MsgFmt(SR_SYMBOLS_NO_VA_CON_CARPETA_FMT, [Sobra, Suyos, VaCon]));
    var Ret := TJSONObject.Create;
    try
      var Units := TJSONArray.Create;
      Ret.AddPair('folder', Folder);
      Ret.AddPair('units', Units);
      var Fuera := TJSONArray.Create;
      Ret.AddPair('notShown', Fuera);
      var N := 0;
      var Peso := 0;
      for var F in WalkBajoLaRaiz(Folder, ['*.pas']) do
      begin
        Inc(N);
        // en orden y hasta el tope (la primera entra siempre); a partir de la
        // primera que no cabe, solo su nombre, relativo a la carpeta
        if Fuera.Count = 0 then
        begin
          var D := InterfaceDigest(F);
          var Largo := D.ToJSON.Length;
          if (Units.Count = 0) or (Peso + Largo <= TOPE_DIGEST_CARPETA) then
          begin
            Units.AddElement(D);
            Inc(Peso, Largo);
            Continue;
          end;
          D.Free;
        end;
        if Fuera.Count < MAX_NOMBRES_FUERA then
        begin
          var Rel: string;
          TrozoBajo(Folder, F, Rel); // relativo a la carpeta, por EL corte
          Fuera.Add(Rel);
        end;
      end;
      Ret.AddPair('total', TJSONNumber.Create(N));
      if N > Units.Count then
        Ret.AddPair('notShownNote', MsgFmt(SN_SYMBOLS_DIGEST_FUERA_FMT,
          [TOPE_DIGEST_CARPETA, N - Units.Count, Fuera.Count]))
      else
        Ret.RemovePair('notShown').Free;
      Ret.AddPair('note', MsgText(SN_SYMBOLS_DIGEST_NOTE));
      // las unidades por carpeta (el organizador): la ruta de cada una
      // repetia la carpeta (6-oct-2026)
      AgrupaPorCarpeta(Ret, 'units');
      Exit(EnmascaraJsonSalvo(Ret.ToJSON, CONTENIDO_DE_SYMBOLS));
    finally
      Ret.Free;
    end;
  end;
  // The JAIL first, and the same refusal whether the file is there or not.
  // Checking existence first told a caller which Delphi files exist anywhere
  // on the disk: "outside the workspaces" for one that is there, "does not
  // exist" for one that is not - a map of the machine, one call at a time
  // (measured 2026-08-25). delphi_read has always answered the same either
  // way; this now does too.
  Result := ReadPathDenied(Params.Path);
  if Result = '' then
    Result := NotDelphiSource(Params.Path);
  if (Result = '') and not TFile.Exists(Params.Path) then
    Result := NoExisteConFuenteParecida(SR_LSP_NO_FILE_FMT, Params.Path);
  if Result <> '' then
    Exit;
  var Mode := SinMayusculas(Params.Mode.Trim);
  if (Mode <> '') and (Mode <> 'summary') and (Mode <> 'full') then
    Exit(MsgText(SR_LSP_MODE_DEBE_SER_SUMMARY));
  // lo que trae un include de fuera sale en el arbol como suyo. Buscado donde lo busca dcc, en su carpeta y en las
  // de su proyecto: se preguntaba con la lista vacia, y el include que no estaba junto a la unidad - en la carpeta
  // del proyecto, o en una de su search path - no se juzgaba (rev7 de la 1.38, medido). Las del proyecto, solo si
  // el fuente puede llevar un include: casi ninguno lleva, y leer su .dproj y su .dpr cuesta en cada llamada
  var Completa := TPath.GetFullPath(Params.Path);
  var PuedeIncluir := True;
  try
    PuedeIncluir := PuedeLlevarUnInclude(LeeBytes(Completa, [ltJaula]));
  except
    // (el que no se deja leer va al juez, que dice lo suyo)
  end;
  var DondeBusca: TArray<string> := [];
  if PuedeIncluir then
    DondeBusca := CarpetasDeInclude(Completa, LoQueCompila(Completa));
  Result := IncludeDeFuera([Completa], DondeBusca, TPath.GetDirectoryName(Completa), 'delphi_symbols');
  if Result <> '' then
    Exit;
  Client := TLspSession.Instance.AcquireFor(Params.Path, Settings);
  var Resp := Client.DocumentSymbols(TLspClient.PathToUri(Params.Path));
  var Note := NoSettingsNote(Settings);
  // The full tree of a real unit measured 37.5k chars (hermes, release audit
  // 2026-08-26): the ranges are the fat, the names are the value. Big trees
  // now answer with the skeleton unless full is asked for by name.
  try
    var Err := Resp.GetValue('error');
    if Err <> nil then
      Exit(ErrorDelMotor(Err, Note));
    var V := Resp.GetValue('result');
    if (V = nil) or (V is TJSONNull) then
      Exit(MsgText(SN_LSP_NULL_NOTE) + Note);
    DecorateLocations(V);
    // La VERDAD de cada declaracion, leida del fuente, UNA vez y para los
    // tres modos. DelphiLSP renderiza las firmas perdiendo los valores por
    // defecto y los rangos de los arrays; el arbol, los kinds y las lineas
    // siguen siendo suyos, pero como se escribe una declaracion lo dice el
    // fichero. Si no se puede leer, no se decora nada y todo sigue como
    // antes: esto anade verdad, no la sustituye.
    try
      var EncSim: string;
      var TextoSim := PatchLoadText(Params.Path, EncSim);
      var USim := LeeFuentePascal(TextoSim);
      try
        DecorateSymbolDecls(V, LineasDelTexto(TextoSim), LineasDelTexto(BlankComments(TextoSim)), USim);
      finally
        USim.Free;
      end;
    except
      // un fichero que el LSP si pudo abrir y nosotros no: mejor el arbol
      // pelado que ningun arbol
    end;
    // la declaracion de cada simbolo es TEXTO del fuente: tal cual
    // (EnmascaraJsonSalvo); las rutas, enmascaradas
    if not (V is TJSONArray) then
      Exit(EnmascaraJsonSalvo(V.ToJSON, CONTENIDO_DE_SYMBOLS, Note));
    var Filt := SinMayusculas(Params.Filter.Trim);
    if Filt <> '' then
      Exit(EnmascaraJsonSalvo(FilterSymbols(TJSONArray(V), Filt), CONTENIDO_DE_SYMBOLS, Note));
    AdelgazaArbol(V);
    var Full := V.ToJSON;
    if (Mode = 'full') or ((Mode = '') and (Length(Full) <= 6000)) then
      Exit(EnmascaraJsonSalvo(Full, CONTENIDO_DE_SYMBOLS, Note));
    Result := EnmascaraJsonSalvo(SummaryOfSymbols(TJSONArray(V), Length(Full), Mode = ''),
      CONTENIDO_DE_SYMBOLS, Note);
  finally
    Resp.Free;
  end;
end;

{ TDelphiDefinitionTool }

constructor TDelphiDefinitionTool.Create;
begin
  inherited;
  FName := 'delphi_definition';
  FDescription := SD_LSP_DEFINITION;
end;

{ Lo que hay en el destino, para no gastar otra llamada: el nombre y la linea tal
  cual, con la puerta de leer y los lugares del motor. Se llama con la ubicacion
  ya juzgada (LSP-038). Lo que no se deja leer se queda sin ellos: la posicion
  sigue siendo la respuesta (V190b de la 1.25). }
procedure ConLoQueHayEnElDestino(AResp: TJSONObject);
begin
  try
    var V := AResp.GetValue('result');
    if (V is TJSONArray) and (TJSONArray(V).Count > 0) then
      V := TJSONArray(V).Items[0];
    var Loc: TLoc;
    if not (V is TJSONObject) or not ParseLoc(V, Loc) then
      Exit;
    var Lineas := SplitToLines(TLspClient.LoadSourceText(TLspClient.UriToPath(Loc.Uri)));
    if (Loc.Line < 0) or (Loc.Line >= Length(Lineas)) then
      Exit;
    var Linea := Lineas[Loc.Line].TrimRight([#13, #10]);
    var Rango := TJSONObject(V).GetValue('range');
    var Ident := '';
    if Rango <> nil then
      Ident := IdentifierAt(Linea, Rango.GetValue<Integer>('start.character', 0));
    if Ident <> '' then
      TJSONObject(V).AddPair('name', Ident);
    TJSONObject(V).AddPair('text', Linea);
  except
    // la posicion sigue siendo la respuesta
  end;
end;

{ Un nombre que el compilador lleva dentro (Integer, string, Length) no esta declarado
  en ningun fuente: el motor da la cabecera de System.pas, y "unit System;" se leia
  como su declaracion (Haiku, 24-dic-2026). El de la unidad misma (en un uses, o
  delante de un punto) si es esa linea. Con lo que ya puso ConLoQueHayEnElDestino. }
function NotaDeLoDelCompilador(AResp: TJSONObject; const APath: string; ALine, AChar: Integer): string;
begin
  Result := '';
  var V := AResp.GetValue('result');
  if (V is TJSONArray) and (TJSONArray(V).Count > 0) then
    V := TJSONArray(V).Items[0];
  var Loc: TLoc;
  if not (V is TJSONObject) or not ParseLoc(V, Loc) or
     not SameText(TPath.GetFileName(TLspClient.UriToPath(Loc.Uri)), 'System.pas') or
     not SameText(TJSONObject(V).GetValue<string>('name', ''), 'unit') then
    Exit;
  var Ident := IdentificadorEn(APath, ALine, AChar);
  if (Ident <> '') and not SameText(Ident, 'System') then
    Result := MsgFmt(SN_DEF_DEL_COMPILADOR_FMT, [Ident]);
end;

{ El nombre de la unidad (o del programa, la libreria, el paquete) en su propia cabecera, tambien cada nivel de
  uno con puntos: el motor no lo contesta, y se declara ahi. Solo aqui: references y rename no lo toman por ancla,
  que renombrar una unidad es renombrar su fichero. nil = no es eso. }
function ElNombreDeLaUnidad(const APath: string; ALine, AChar: Integer): TJSONObject;
begin
  Result := nil;
  try
    var Codigo := TLspClient.LoadSourceCode(APath);
    var Lineas := LineasDelTexto(Codigo);
    var Cab: TCabeceraFuente;
    if (ALine < 0) or (ALine > High(Lineas)) or not CabeceraDeFuente(Codigo, Cab) then
      Exit;
    var Col: Integer;
    var Ident := IdentifierAt(Lineas[ALine], AChar, Col);
    var Antes := LineasDelTexto(Copy(Codigo, 1, Cab.NombreIni - 1));
    if (Ident <> '') and (ALine = High(Antes)) and (Col >= Length(Antes[ALine])) and
       (Col < Length(Antes[ALine]) + Cab.NombreLen) then
      Result := RespuestaEn(TLspClient.PathToUri(TPath.GetFullPath(APath)), ALine, Col, Ident);
  except
    // la que no se deja leer se queda con lo que dijo el motor
  end;
end;

{ Lo citado (ConLoQueHayEnElDestino) esta en OTRO fichero donde esta sesion escribe, y esa linea no nombra lo
  preguntado: lo escribieron entre la respuesta del motor y la cita - otro agente, a la vez -. Si es eso, lo deja
  abierto en el motor como esta en el disco (que pone al dia lo demas que tiene abierto) para preguntar otra vez.
  Medido el 24-dic-2026 con un agente editando la unidad cada segundo: 19 de 769 definiciones citaban una linea
  corrida ('begin', 'Result := ...'). El compilador no nombra lo suyo en System.pas, y donde no se escribe nadie
  lo mueve: ahi no se repite }
function ElDestinoSeEscribio(AClient: TLspClient; AResp: TJSONObject; const APath, AIdent: string): Boolean;
begin
  Result := False;
  var V := AResp.GetValue('result');
  if (V is TJSONArray) and (TJSONArray(V).Count > 0) then
    V := TJSONArray(V).Items[0];
  var Loc: TLoc;
  if (AIdent = '') or not (V is TJSONObject) or not ParseLoc(V, Loc) then
    Exit;
  var Destino := TLspClient.UriToPath(Loc.Uri);
  // (sin 'text' no se dejo leer: la posicion es la respuesta)
  if SameFileName(Destino, TPath.GetFullPath(APath)) or (TJSONObject(V).GetValue('text') = nil) or
     MismoIdentificador(TJSONObject(V).GetValue<string>('name', ''), AIdent) or (PathDenied(Destino) <> '') then
    Exit;
  try
    TLspSession.Instance.AbreEn(AClient, Destino);
    Result := True;
  except
    // ahora no se deja abrir: lo que dijo el motor
  end;
end;

function TDelphiDefinitionTool.ExecuteWithParams(const Params: TDelphiDefinitionParams): string;
var
  Repite: Boolean;
begin
  Result := Contesta(Params, True, Repite);
  // UNA vez: no es un cerrojo, y si se vuelve a escribir durante la repeticion sale lo que salga
  if Repite then
    Result := Contesta(Params, False, Repite);
end;

function TDelphiDefinitionTool.Contesta(const Params: TDelphiDefinitionParams; APrimera: Boolean;
  out ARepite: Boolean): string;
var
  Client: TLspClient;
  Settings, Kind: string;
  Resp: TJSONObject;
begin
  ARepite := False;
  Result := PosicionQueNoSePregunta(Params.Path, Params.Line, Params.Character);
  if Result <> '' then
    Exit;
  Kind := SinMayusculas(Params.Kind.Trim);
  if (Kind <> '') and (Kind <> 'definition') and (Kind <> 'declaration') and
     (Kind <> 'implementation') then
    Exit(MsgText(SR_LSP_KIND_DEBE_SER_DEFINITION));
  Client := TLspSession.Instance.AcquireFor(Params.Path, Settings);
  // justo detras de un nombre es ese nombre, como en el editor: el motor lo contesta asi, y sin saber cual era
  // salia el primero de la linea (24-dic-2026: 'var' por la L de 'L.Text')
  // (y el & de un nombre escapado es de ese nombre: ColumnaDelNombre)
  var Caracter := ColumnaDelNombre(Params.Path, Params.Line, Params.Character);
  var Ident := IdentificadorEn(Params.Path, Params.Line, Caracter);
  if (Ident = '') and (Caracter > 0) then
  begin
    Ident := IdentificadorEn(Params.Path, Params.Line, Caracter - 1);
    if Ident <> '' then
      Dec(Caracter);
  end;
  var Pending: Boolean;
  Resp := DefinicionDeLoPreguntado(Client, Params.Path, Params.Line, Caracter, Pending);
  // (antes que el "todavia no": de un nombre con puntos, 'unit A.B;', hover conoce el A)
  var Cabecera: TLoc;
  if not ParseLoc(Resp.GetValue('result'), Cabecera) then
  begin
    var DeLaUnidad := ElNombreDeLaUnidad(Params.Path, Params.Line, Caracter);
    if DeLaUnidad <> nil then
    begin
      Resp.Free;
      Resp := DeLaUnidad;
      Pending := False;
    end;
  end;
  if Pending then
  begin
    Resp.Free;
    Exit(MsgText(SR_LSP_WARMING) + NoSettingsNote(Settings));
  end;
  // FUERA de lo que esta sesion puede leer: ni se lee (se leia ANTES de que nadie
  // preguntase: medida M1), ni se abre en el motor, ni se dice donde (LSP-038)
  Result := NegativaDeFuera(Resp, Params.Path, Params.Line, Caracter);
  if Result <> '' then
  begin
    Resp.Free;
    Exit;
  end;
  if Kind = 'declaration' then
  begin
    // sobre el nombre de la CABECERA de un cuerpo, definition ya contesta su declaracion
    // (la de la interfaz, la de la clase: medido el 22-oct-2026 con una global y con un
    // metodo). De lo demas, la otra cabecera si la hay; sin definicion (el T de un
    // generico), desde la linea del cursor
    if not EsCabeceraDeCuerpo(Params.Path, Params.Line, Caracter) then
    begin
      var Desde: TLoc;
      if not ParseLoc(Resp.GetValue('result'), Desde) then
      begin
        Desde.Uri := TLspClient.PathToUri(TPath.GetFullPath(Params.Path));
        Desde.Line := Params.Line;
      end;
      var Otra := LaOtraCabecera(Client, Desde, Ident);
      if Otra <> nil then
      begin
        Resp.Free;
        Resp := Otra;
      end;
    end;
  end
  else
    // kind=implementation es definition: la implementacion de un simbolo es su
    // CUERPO. textDocument/implementation de DelphiLSP contesta, sobre una
    // llamada, la declaracion del metodo que la CONTIENE (medido en 13.1 y,
    // por Hermes, en 13.2: ShowMessage -> TFormMain.Greet), y la descripcion
    // decia "como declaration" desde que declaration se encadena (1.20). Sobre el
    // nombre de la cabecera de un cuerpo da su declaracion: el cuerpo es el mismo
    Resp := ElCuerpoDeSuCabecera(Resp, Client, Params.Path, Params.Line, Caracter);
  // ya juzgada, la columna de lo preguntado: con la 0 del motor, un hover o un
  // rename alli caian en "procedure" (Opus en Hermes, 1.22.1)
  ColumnaEnElNombre(Resp, Ident);
  ConLoQueHayEnElDestino(Resp);
  if APrimera and ElDestinoSeEscribio(Client, Resp, Params.Path, Ident) then
  begin
    Resp.Free;
    ARepite := True;
    Exit('');
  end;
  var Nota := NotaDeLoDelCompilador(Resp, Params.Path, Params.Line, Caracter) + NoSettingsNote(Settings);
  Result := RenderResult(Resp, Nota);
end;

{ TDelphiSignatureTool }

constructor TDelphiSignatureTool.Create;
begin
  inherited;
  FName := 'delphi_signature';
  FDescription := SD_LSP_SIGNATURE;
end;

{ Que hay en la posicion de una llamada que el motor no contesta: la linea con la
  "|" donde cae (SF_LSP_DONDE_CAE_FMT; '' si no se lee). Con la pista de LSP-052
  y la de LSP-023 el agente veia "pon la posicion dentro de los parentesis" y no
  donde habia caido la suya: conto mal las columnas tres veces, y con una buena
  la pista le culpaba igual (menores y S6 del test completo de Hermes con
  qwen4-35b, 1.32). Lo de la linea es CONTENIDO del fichero: ContenidoTalCual. }
function DondeCae(const APath: string; ALinea, ACaracter: Integer): string;
begin
  Result := '';
  try
    var Enc: string;
    var Lineas := LineasDelTexto(PatchLoadText(APath, Enc));
    if (ALinea >= 0) and (ALinea <= High(Lineas)) then
      Result := MsgFmt(SF_LSP_DONDE_CAE_FMT, [ALinea, ACaracter,
        ContenidoTalCual(LineaConCursor(Lineas[ALinea], ACaracter))]);
  except
    Result := ''; // sin la linea, la nota de siempre
  end;
end;

function TDelphiSignatureTool.ExecuteWithParams(const Params: TDelphiSignatureParams): string;
var
  Client: TLspClient;
  Settings: string;
  Resp: TJSONObject;
  V: TJSONValue;
begin
  // Validar la posicion ANTES de preguntarle al motor, igual que hacen
  // delphi_definition y delphi_hover. Sin esto, line=9999 sobre un fichero de
  // 519 lineas contestaba el hint de "pon el cursor dentro de los parentesis"
  // - un diagnostico FALSO: el problema no era el parentesis, era que la
  // linea no existe. Medido 2026-09-20 por un agente auditor.
  Result := PosicionQueNoSePregunta(Params.Path, Params.Line, Params.Character);
  if Result <> '' then
    Exit;
  // la firma de una rutina de FUERA salia entera (medido el 9-oct-2026)
  Result := NombresDeFuera(Params.Path, 'delphi_signature');
  if Result <> '' then
    Exit;
  Client := TLspSession.Instance.AcquireFor(Params.Path, Settings);
  Resp := Client.SignatureHelp(TLspClient.PathToUri(Params.Path), Params.Line, Params.Character);
  V := Resp.GetValue('result');
  if (V = nil) or (V is TJSONNull) then
    // sus propias causas: la 1 de LSP-029, "dentro de un identificador", es lo contrario de
    // lo que aqui hace falta (Hermes, V190); si el motor fallo, la nota con su pista
    // ...y si revento por dentro, sin la pista de LSP-023: no es la posicion (S6)
    Result := RenderResult(Resp, NoSettingsNote(Settings) +
      IfThen(not EsFalloInternoDelMotor(Resp.GetValue('error')), MsgText(SN_LSP_HINT_INSIDE_CALL)) +
      DondeCae(Params.Path, Params.Line, Params.Character),
      MsgText(SN_LSP_NULL_SIGNATURE_NOTE) + DondeCae(Params.Path, Params.Line, Params.Character) +
      NoSettingsNote(Settings))
  else
    Result := RenderResult(Resp, NoSettingsNote(Settings));
end;

{ TDelphiHoverTool }

constructor TDelphiHoverTool.Create;
begin
  inherited;
  FName := 'delphi_hover';
  FDescription := SD_LSP_HOVER;
end;

{ Los enlaces del motor en un hover ([System.SysUtils.pas:8766](file:///C%3A/
  .../System.SysUtils.pas#8766)) como la ruta de la casa y su linea: ninguna
  tool toma un URI, y enmascarado salia file:///srvc%3A/..., que delphi_read
  negaba por los dos puntos (Opus en Hermes, 1.22.1). La ruta, por EL lector
  de URIs (TLspClient.UriToPath); el #N es la linea como la cuenta
  delphi_read (medido: #8766, la de IntToStr en System.SysUtils.pas). }
const
  // [texto](file:///ruta#linea): su texto, su URI y su linea
  PATRON_ENLACE_DEL_HOVER = '\[([^\]]*)\]\((file:///[^)#\s]+)(?:#(\d+))?\)';

function EnlacesComoRutas(const AMarkdown: string): string;
var
  Desde: Integer;
begin
  Result := '';
  Desde := 1;
  for var M in TRegEx.Matches(AMarkdown, PATRON_ENLACE_DEL_HOVER) do
  begin
    Result := Result + Copy(AMarkdown, Desde, M.Index - Desde);
    var Ruta := TLspClient.UriToPath(M.Groups[2].Value);
    // un grupo opcional que no casa no esta en Groups (Index out of bounds):
    // EL lector que lo sabe, GrupoDe (B5 del revisor de la 1.28)
    if GrupoDe(M, 3) <> '' then
      Result := Result + MsgFmt(SF_LSP_ENLACE_CON_LINEA_FMT, [M.Groups[1].Value, Ruta, GrupoDe(M, 3)])
    else
      Result := Result + MsgFmt(SF_LSP_ENLACE_FMT, [M.Groups[1].Value, Ruta]);
    Desde := M.Index + M.Length;
  end;
  Result := Result + Copy(AMarkdown, Desde, MaxInt);
end;

{ El hover del motor describe la declaracion que senala SU definicion (ACruda), la de su enlace. Si la de este sitio
  es OTRA linea de este fichero - la definicion corregida: el segundo 'on E:' de un except, que el motor da por el
  primero; un parametro que se llama como un campo -, lo que dice es de otra declaracion, y su tipo puede no ser el
  de esta: se da el sitio de esta y su linea tal cual, y se dice (revisor de la 1.38: 14 de 846 sitios de la
  matriz). '' si el hover del motor vale: la mayoria, y siempre que su enlace no sea el de su definicion (de una
  rutina da la declaracion y la definicion el cuerpo, y las dos son ella) }
function HoverDeLaDeAqui(AClient: TLspClient; const APath: string; ALine, AChar: Integer; const AMarkdown: string;
  const ACruda: TLoc): string;
begin
  Result := '';
  var Ruta := TPath.GetFullPath(APath);
  var M := TRegEx.Match(AMarkdown, PATRON_ENLACE_DEL_HOVER);
  // (la linea del enlace es la de delphi_read, 1-based)
  if not M.Success or not SameFileName(TLspClient.UriToPath(ACruda.Uri), Ruta) or
     not SameFileName(TLspClient.UriToPath(M.Groups[2].Value), Ruta) or
     (StrToIntDef(GrupoDe(M, 3), 0) - 1 <> ACruda.Line) then
    Exit;
  var Pendiente: Boolean;
  var Resp := DefinicionDeLoPreguntado(AClient, APath, ALine, AChar, Pendiente);
  if Resp = nil then
    Exit;
  try
    var DeAqui: TLoc;
    if not ParseLoc(Resp.GetValue('result'), DeAqui) or (DeAqui.Line = ACruda.Line) or
       not SameFileName(TLspClient.UriToPath(DeAqui.Uri), Ruta) then
      Exit;
    var Lineas := SplitToLines(TLspClient.LoadSourceText(Ruta));
    if (DeAqui.Line < 0) or (DeAqui.Line > High(Lineas)) then
      Exit;
    // la linea del motor cae DENTRO de la cabecera en varias lineas que es la de aqui: es la misma declaracion (de
    // una rutina con la cabecera partida el motor enlaza una linea interior, y la definicion corregida da la
    // primera). Su hover vale, con la firma entera: se quedaba en la primera linea de la cabecera, con un LSP-067
    // que decia "otra del mismo nombre" (rev6 de la 1.38, medido contra lo de antes)
    // ...con el sitio de esa primera linea, la de su nombre: decia la interior, y delphi_definition la primera (la
    // matriz del motor, 25-dic-2026: cuatro sitios)
    var Enlace := MsgFmt(SF_LSP_ENLACE_CON_LINEA_FMT, [TPath.GetFileName(Ruta) + ':' + IntToStr(DeAqui.Line + 1), Ruta,
      IntToStr(DeAqui.Line + 1)]);
    if CabeceraPartida(LineasDelTexto(TLspClient.LoadSourceCode(Ruta)), ACruda.Line) = DeAqui.Line then
      Exit(EnlacesComoRutas(Copy(AMarkdown, 1, M.Index - 1)) + Enlace +
        EnlacesComoRutas(Copy(AMarkdown, M.Index + M.Length, MaxInt)));
    Result := Enlace + sLineBreak + '```' + sLineBreak + Lineas[DeAqui.Line].Trim + sLineBreak + '```' +
      sLineBreak + MsgFmt(SN_HOVER_DE_OTRA_DECLARACION_FMT, [ACruda.Line + 1]);
  finally
    Resp.Free;
  end;
end;

function TDelphiHoverTool.ExecuteWithParams(const Params: TDelphiPositionParams): string;
var
  Client: TLspClient;
  Settings: string;
  Resp: TJSONObject;
  V: TJSONValue;
begin
  Result := PosicionQueNoSePregunta(Params.Path, Params.Line, Params.Character);
  if Result <> '' then
    Exit;
  Client := TLspSession.Instance.AcquireFor(Params.Path, Settings);
  var Columna := ColumnaDelNombre(Params.Path, Params.Line, Params.Character); // en un &Type, su nombre
  // la firma y la ruta de un simbolo de FUERA salian (medido el 9-oct-2026)
  var HaySitio: Boolean;
  var Cruda: TLoc;
  Result := DefinicionDeFueraEn(Client, Params.Path, Params.Line, Columna, HaySitio, Cruda);
  if Result <> '' then
    Exit;
  Resp := Client.Hover(TLspClient.PathToUri(Params.Path), Params.Line, Columna);
  // lo que hover sabe y definition calla (el campo T de una clase generica) no se sabe de donde es: si el
  // proyecto trae algo de fuera, se niega (revisor de la 1.38: daba la firma de un campo de una unidad de fuera)
  if not HaySitio and (Resp.FindValue('result.contents.value') <> nil) then
  begin
    Result := NombresDeFuera(Params.Path, 'delphi_hover');
    if Result <> '' then
    begin
      Resp.Free;
      Exit;
    end;
  end;
  // Prefer the markdown payload alone: it is what an agent wants to read.
  V := Resp.FindValue('result.contents.value');
  if V <> nil then
  begin
    // la declaracion, entre ```, es TEXTO del fuente: tal cual; el enlace (ya
    // como ruta) y la nota, enmascarados (Lsp.Mascara.EnmascaraSalvoCodigo)
    var Texto := '';
    if HaySitio then
      Texto := HoverDeLaDeAqui(Client, Params.Path, Params.Line, Columna, V.Value, Cruda);
    if Texto = '' then
      Texto := EnlacesComoRutas(V.Value);
    Result := EnmascaraSalvoCodigo(Texto + NoSettingsNote(Settings));
    Resp.Free;
  end
  else
    Result := RenderResult(Resp, NoSettingsNote(Settings) +
      MsgText(SN_LSP_HINT_HOVER_USAGES));
end;

{ TDelphiCompletionTool }

constructor TDelphiCompletionTool.Create;
begin
  inherited;
  FName := 'delphi_completion';
  FDescription := SD_LSP_COMPLETION;
end;

function TDelphiCompletionTool.ExecuteWithParams(const Params: TDelphiCompletionParams): string;
var
  Client: TLspClient;
  Settings, AdjNote: string;
  Resp, Return, ItemObj: TJSONObject;
  Items, OutItems: TJSONArray;
  I, EffChar: Integer;
begin
  // Lo mismo aqui, y era lo mas enganoso de todo: delphi_completion no
  // validaba nada y contestaba ok:true a posiciones imposibles. line=9999
  // sobre un fichero de 519 lineas devolvia dos items (nil, not), y
  // character=-5 devolvia DIECISEIS MIL candidatos - respuestas verosimiles
  // para posiciones que no existen. Un agente que calcula mal una linea (por
  // ejemplo dandole el numero 1-based de delphi_read a una tool 0-based)
  // recibia una lista con pinta de buena en vez del error que le habria
  // dicho donde se equivoco. Medido 2026-09-20 por un agente auditor.
  Result := PosicionQueNoSePregunta(Params.Path, Params.Line, Params.Character);
  // los nombres - y el VALOR de una constante - de una unit de FUERA salian
  // (medido el 9-oct-2026)
  if Result = '' then
    Result := NombresDeFuera(Params.Path, 'delphi_completion');
  if Result <> '' then
    Exit;
  Client := TLspSession.Instance.AcquireFor(Params.Path, Settings);

  // Member completion happens AFTER the dot, and "after ServicioEventos." is
  // the column past the dot, not the last letter of the name. An agent that
  // cannot see the cursor lands a column or two short and gets the whole global
  // scope (5157 symbols) with no hint it aimed at the wrong place - measured
  // 2026-08-25 by a frontier agent dogfooding a real FMX form. When the caller
  // says trigger='.', snap the position to just past the dot that ends the
  // identifier under the cursor, and say so.
  EffChar := Params.Character;
  AdjNote := '';
  var Enc: string;
  var Lines := LineasDelTexto(PatchLoadText(Params.Path, Enc));
  if Params.Trigger = '.' then
  begin
    if (Params.Line >= 0) and (Params.Line <= High(Lines)) then
    begin
      var LineTxt := Lines[Params.Line];
      // el punto del IDENTIFICADOR bajo el cursor, no el mas cercano: era el
      // punto mas proximo en -3..+2 columnas, que no llegaba al de un nombre
      // largo (el ambito global entero) y movia hacia atras un cursor que ya
      // escribia un miembro (Rect1.Op|: perdia el prefijo y decia LSP-027 de
      // una columna buena; V169 de la 1.23.1, medido). Las letras, por la
      // regla de la casa (EsCaracterDeIdent). 1-based: LineTxt[EffChar] es la
      // letra de antes del cursor
      var Ini := InicioDelIdentificador(LineTxt, Min(EffChar, Length(LineTxt))) - 1;
      // ...tras un punto (o escribiendo un miembro tras el): el prefijo filtra
      var TrasPunto := (Ini >= 1) and (LineTxt[Ini] = '.');
      if not TrasPunto then
      begin
        var Fin := EffChar + 1;
        while (Fin <= Length(LineTxt)) and EsCaracterDeIdent(LineTxt[Fin]) do
          Inc(Fin);
        // en un identificador (letras antes o despues del cursor) que acaba en
        // un punto: justo detras de el
        if (Fin <= Length(LineTxt)) and (LineTxt[Fin] = '.') and
           ((Ini < Min(EffChar, Length(LineTxt))) or (Fin > EffChar + 1)) then
        begin
          AdjNote := MsgFmt(SN_COMPLETION_SNAPPED_FMT, [Params.Character, Fin]);
          EffChar := Fin; // 0-based col past the dot = 1-based index of the dot
        end;
      end;
    end;
  end;

  // EL PREFIJO que se esta escribiendo: las letras de identificador justo
  // antes del cursor (EsCaracterDeIdent, la regla de la casa). El motor
  // contesta el ambito ENTERO y filtra el cliente, como el IDE al teclear: sin
  // filtrar, con el cursor dentro de Writeln salian 1164 candidatos y Writeln
  // no estaba en los 50 primeros (Hermes, punto 9 de la 1.18.2)
  var Prefijo := '';
  if (Params.Line >= 0) and (Params.Line <= High(Lines)) then
  begin
    var T := Lines[Params.Line];
    var Hasta := Min(EffChar, Length(T));
    var K := InicioDelIdentificador(T, Hasta);
    Prefijo := Copy(T, K, Hasta - K + 1);
    // un numero no es un nombre a medias
    if (Prefijo <> '') and not EsLetraDeIdent(Prefijo[1]) then
      Prefijo := '';
  end;

  // Un trigger que el motor no anuncia no cambia nada: lo ignora en silencio,
  // y una letra (S, Z) se leyo como un fallo dos veces (Hermes). Lo juzga EL
  // MOTOR, con lo que anuncio en su initialize; si no anuncio nada, no se dice
  var TriggerNota := '';
  var Disparos := Client.TriggersDeCompletion;
  if (Params.Trigger <> '') and (Length(Disparos) > 0) and (IndexStr(Params.Trigger, Disparos) < 0) then
    TriggerNota := MsgFmt(SN_COMPLETION_TRIGGER_NO_ES_FMT, [Params.Trigger, string.Join(' ', Disparos)]);

  Resp := Client.Completion(TLspClient.PathToUri(Params.Path), Params.Line,
    EffChar, Params.Trigger);
  try
    Items := Resp.FindValue('result.items') as TJSONArray;
    // sin items (un null o un error del motor), las notas de la posicion y del
    // trigger viajan igual: eran de la PREGUNTA, no de la respuesta
    if Items = nil then
    begin
      var Notas := '';
      for var N in TArray<string>.Create(AdjNote, TriggerNota) do
        if N <> '' then
          Notas := Notas + ' ' + N;
      Exit(RenderResult(Resp.Clone as TJSONObject, Notas + NoSettingsNote(Settings)));
    end;

    // Order by the LSP sortText (then label): DelphiLSP marks the relevant
    // candidates to sort first, and slicing the top 50 in raw order buried them.
    var Order := TList<Integer>.Create;
    try
      for I := 0 to Items.Count - 1 do Order.Add(I);
      Order.Sort(TComparer<Integer>.Construct(
        function(const L, R: Integer): Integer
        var LO, RO: TJSONObject; LS, RS: TJSONValue; LK, RK: string;
        begin
          LO := Items.Items[L] as TJSONObject; RO := Items.Items[R] as TJSONObject;
          LS := LO.GetValue('sortText'); if LS = nil then LS := LO.GetValue('label');
          RS := RO.GetValue('sortText'); if RS = nil then RS := RO.GetValue('label');
          LK := ''; if LS <> nil then LK := LS.Value;
          RK := ''; if RS <> nil then RK := RS.Value;
          Result := CompareStr(LK, RK);
          if Result = 0 then Result := CompareText(
            LO.GetValue('label').Value, RO.GetValue('label').Value);
        end));

    Return := TJSONObject.Create;
    try
      Return.AddPair('total', TJSONNumber.Create(Items.Count));
      if AdjNote <> '' then
        Return.AddPair('positionNote', AdjNote);
      if Prefijo <> '' then
        Return.AddPair('prefix', Prefijo);
      if TriggerNota <> '' then
        Return.AddPair('triggerNote', TriggerNota);
      OutItems := TJSONArray.Create;
      Return.AddPair('items', OutItems);
      // el tope cuenta lo que SE DEVUELVE: contaba indices de la lista cruda,
      // los <error> saltados incluidos, y salian menos sin decir por que
      var Casan := 0;
      for I := 0 to Items.Count - 1 do
      begin
        var Src := Items.Items[Order[I]] as TJSONObject;
        // El motor devuelve el TOKEN que se esta escribiendo como candidato,
        // con tipo "<error>" porque aun no resuelve ({label:'C', kind:6,
        // detail:': <error>;'}): ruido, no un simbolo. Fuera (Hermes,
        // bateria 1.2 caso C.14, 2026-09-23).
        var DetErr := Src.GetValue('detail');
        if (DetErr <> nil) and DetErr.Value.Contains('<error>') then
          Continue;
        // por su filterText (lo que el LSP dice que se compara), o su label
        if Prefijo <> '' then
        begin
          var Filtro := Src.GetValue('filterText');
          if Filtro = nil then
            Filtro := Src.GetValue('label');
          if (Filtro = nil) or not StartsText(Prefijo, Filtro.Value) then
            Continue;
        end;
        Inc(Casan);
        if Casan > MAX_COMPLETION_ITEMS then
          Continue; // se cuentan todos: matching dice cuantos casan
        ItemObj := TJSONObject.Create;
        OutItems.Add(ItemObj);
        ItemObj.AddPair('label', Src.GetValue('label').Value);
        var Kind := Src.GetValue('kind');
        if Kind <> nil then
          ItemObj.AddPair('kind', Kind.Clone as TJSONValue);
        var Detail := Src.GetValue('detail');
        if (Detail <> nil) and (Detail.Value <> '') then
          ItemObj.AddPair('detail', Detail.Value);
      end;
      Return.AddPair('matching', TJSONNumber.Create(Casan));
      // con prefijo y ninguno que empiece por el, items=[] sin decir por que
      // (Luna, 20-oct-2026: un turno perdido); el motor si ofrecia candidatos
      if (Casan = 0) and (Prefijo <> '') and (Items.Count > 0) then
        Return.AddPair('matchingNote', MsgFmt(SN_COMPLETION_NINGUNO_FMT, [Items.Count, Prefijo]));
      if Casan > MAX_COMPLETION_ITEMS then
      begin
        Return.AddPair('truncated', TJSONBool.Create(True));
        if Prefijo <> '' then
          Return.AddPair('truncatedNote', MsgFmt(SN_COMPLETION_RECORTE_PREFIJO_FMT,
            [Casan, Prefijo, MAX_COMPLETION_ITEMS]))
        else
          Return.AddPair('truncatedNote', MsgFmt(SN_COMPLETION_RECORTE_FMT,
            [Casan, MAX_COMPLETION_ITEMS]));
      end;
      Result := EnmascaraJsonSalvo(Return.ToJSON, CONTENIDO_DEL_MOTOR, NoSettingsNote(Settings));
    finally
      Return.Free;
    end;
    finally
      Order.Free;
    end;
  finally
    Resp.Free;
  end;
end;

initialization
  TMCPRegistry.RegisterTool('delphi_symbols',
    function: IMCPTool begin Result := TDelphiSymbolsTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_definition',
    function: IMCPTool begin Result := TDelphiDefinitionTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_hover',
    function: IMCPTool begin Result := TDelphiHoverTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_completion',
    function: IMCPTool begin Result := TDelphiCompletionTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_signature',
    function: IMCPTool begin Result := TDelphiSignatureTool.Create; end);

end.
