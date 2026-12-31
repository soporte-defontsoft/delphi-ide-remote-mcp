unit Mcp.Tools.Vault;

{ vault_*: remote access to a KNOWLEDGE VAULT - a folder of Markdown notes
  linked with [[wikilinks]] (an Obsidian vault), so an agent working through
  this MCP has persistent memory besides the source tree.

  The split of responsibilities is deliberate:
  - the SERVER provides the mechanism (search, read, append, create, patch)
    and enforces every rule that CAN be enforced by code - jail, .md only,
    governance files protected, automatic backup before any modification;
  - the VAULT provides the doctrine: its own rules live inside it
    (AGENTS-VAULT.md) and its index (MEMORY.md) says what each note is for.
    Nothing about a particular vault's conventions is hardcoded here.

  Lazy loading is the protocol: an agent calls vault_read with NO path to get
  rules + index in one call, and only then decides which notes to load. The
  vault is never read in bulk.

  Registration is conditional: the read tools appear only when [Vault] Path
  points at an existing folder, and the write tools only when [Vault]
  ReadOnly=0 as well. Writing is additionally refused for a read-only
  credential at the single entry gate (Lsp.Guard).

  Encoding: a vault is UTF-8 (unlike Delphi sources, which are often CP1252),
  so none of the Delphi encoding machinery applies here. Written back as
  UTF-8 WITHOUT BOM, which is what Obsidian and git expect. }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Attributes, // [Contenido]: lo que lleva el texto de una nota
  Lsp.Texts;

type
  TVaultSearchParams = class
  private
    FTarget: string;
    FPattern: string;
    FSubfolder: string;
    FMaxResults: Integer;
    FOffset: Integer;
  public
    [SchemaDescription(SP_VAULT_TARGET)]
    property Target: string read FTarget write FTarget;
    [SchemaDescription(SP_VAULT_PATTERN)]
    [Required]
    [ConAlias] // query, filter (C2 de la 1.29.4)
    property Pattern: string read FPattern write FPattern;
    [SchemaDescription(SP_VAULT_SUBFOLDER)]
    property Subfolder: string read FSubfolder write FSubfolder;
    [SchemaDescription(SP_VAULT_MAXRESULTS)]
    [SchemaDefault(PAGINA_VAULT)]
    property MaxResults: Integer read FMaxResults write FMaxResults;
    [SchemaDescription(SP_VAULT_SEARCH_OFFSET)]
    [SchemaDefault('0')]
    property Offset: Integer read FOffset write FOffset;
  end;

  TVaultReadParams = class
  private
    FPath: string;
    FOffset: Integer;
    FLimit: Integer;
    FTail: Integer;
  public
    [SchemaDescription(SP_VAULT_PATH)]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_VAULT_OFFSET)]
    property Offset: Integer read FOffset write FOffset;
    [SchemaDescription(SP_VAULT_LIMIT)]
    property Limit: Integer read FLimit write FLimit;
    [SchemaDescription(SP_VAULT_TAIL)]
    property Tail: Integer read FTail write FTail;
  end;

  TVaultAppendParams = class
  private
    FPath: string;
    FContent: string;
    FAnchor: string;
  public
    [SchemaDescription(SP_VAULT_PATH_2)]
    [Required]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_VAULT_CONTENT)]
    [Required]
    [Contenido]
    property Content: string read FContent write FContent;
    [SchemaDescription(SP_VAULT_ANCHOR)]
    [Contenido]
    property Anchor: string read FAnchor write FAnchor;
  end;

  TVaultCreateParams = class
  private
    FPath: string;
    FContent: string;
  public
    [SchemaDescription(SP_VAULT_PATH_3)]
    [Required]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_VAULT_CONTENT_2)]
    [Required]
    [Contenido]
    property Content: string read FContent write FContent;
  end;

  TVaultPatchParams = class
  private
    FPath: string;
    FOldText: string;
    FNewText: string;
  public
    [SchemaDescription(SP_VAULT_PATH_4)]
    [Required]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_VAULT_OLD_TEXT)]
    [Required]
    [Contenido]
    property Old_Text: string read FOldText write FOldText;
    [SchemaDescription(SP_VAULT_NEW_TEXT)]
    [Required]
    [Contenido]
    property New_Text: string read FNewText write FNewText;
  end;

  TVaultSearchTool = class(TMCPToolBase<TVaultSearchParams>)
  protected
    function ExecuteWithParams(const Params: TVaultSearchParams): string; override;
  public
    constructor Create; override;
  end;

  TVaultReadTool = class(TMCPToolBase<TVaultReadParams>)
  protected
    function ExecuteWithParams(const Params: TVaultReadParams): string; override;
  public
    constructor Create; override;
  end;

  TVaultAppendTool = class(TMCPToolBase<TVaultAppendParams>)
  protected
    function ExecuteWithParams(const Params: TVaultAppendParams): string; override;
  public
    constructor Create; override;
  end;

  TVaultCreateTool = class(TMCPToolBase<TVaultCreateParams>)
  protected
    function ExecuteWithParams(const Params: TVaultCreateParams): string; override;
  public
    constructor Create; override;
  end;

  TVaultPatchTool = class(TMCPToolBase<TVaultPatchParams>)
  protected
    function ExecuteWithParams(const Params: TVaultPatchParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  System.StrUtils,
  System.Masks,
  System.Generics.Collections,
  MCPServer.Registration,
  MCPServer.Logger,
  Lsp.Guard,
  Lsp.Puertas, // ReescrituraDenegada: la regla de los escritores de la casa
  Lsp.Codificacion, // DecodeBytes y TEncKind: los bytes ya leidos, en su codificacion
  Mcp.Vault.Session,
  Lsp.NetDrives,
  Lsp.Regex,
  Lsp.Listas, // TPagina: la pagina de una lista, como delphi_list y delphi_search
  Lsp.Rutas,
  Lsp.Settings,
  Lsp.Mascara,
  System.Character,
  Mcp.Vault.Seed,
  Lsp.Lineas;

const
  // Per-result budget. A client caps what one tool result may carry (~25K
  // tokens in Claude Code). Measured against a real vault: the rules (22 KB)
  // and the index (63 KB) each fit comfortably on their own; the two
  // CONCATENATED (85 KB) did not, and the client had to spill the answer to
  // disk (field round 8). So the budget is sized to pass a whole note, and
  // the bootstrap splits BETWEEN FILES rather than mid-file - which is also
  // how the same vault is read locally: one complete file per read.
  MAX_READ_CHARS = 70000;
  BACKUP_SUB = 'backups';

var
  GSessionStamp: string = ''; // one backup folder per work session (4 h idle rolls it)
  GLastBackup: TDateTime = 0;
  // Serializes the read->backup->write of ANY note. A knowledge vault is
  // shared by SEVERAL remote agents (the server's declared architecture), so
  // two of them appending to the same note at once is normal, not exotic. The
  // read-modify-write was not atomic: both read the same base and the last save
  // erased the other's addition, SILENTLY (each got an "ANADIDO ... copia
  // previa" success) - and two backups of one note in the same second collided
  // at the copy step (field round 9). One global lock closes both. Writes to a
  // vault are rare enough that a single lock costs nothing; reads stay lock-free.
  GVaultWrite: TCriticalSection = nil;

{ ---------------------------------------------------------------- helpers -- }

{ Las carpetas de metadatos de git y de las herramientas: nunca son
  conocimiento, a cualquier profundidad. Las copias del servidor son otra
  regla: BACKUP_SUB, solo en la raiz (VaultExcluded). }
const
  VAULT_METADATOS: array [0 .. 3] of string = ('.git', '.obsidian', '.claude', '.trash');

{ La negativa de lo excluido, con las carpetas de la lista que lo decide. }
function MsgExcluida(const ARel: string): string;
var
  Nombres: string;
begin
  Nombres := BACKUP_SUB;
  for var D in VAULT_METADATOS do
    Nombres := Nombres + ', ' + D;
  Result := MsgFmt(SR_VAULT_ESTA_CARPETA_EXCLUIDA_BACKUPS_FMT, [ARel, Nombres]);
end;

{ Una copia .bak por su nombre: un trozo ".bak" que no sigue con una letra
  (notas.bak.md, progress.md.bak-20260605 como las deja el vault, viejo.bak,
  a.bak1.md); x.bakery.md no lo es. }
function EsCopiaBak(const ANombre: string): Boolean;
begin
  var P := ANombre.IndexOf(ClaveDeRuta('.bak'));
  while P >= 0 do
  begin
    var Tras := P + Length('.bak');
    if (Tras >= ANombre.Length) or not ANombre.Chars[Tras].IsLetter then
      Exit(True);
    P := ANombre.IndexOf(ClaveDeRuta('.bak'), P + 1);
  end;
  Result := False;
end;

{ Lo que el vault no sirve, por TROZOS de la ruta y con la clave del disco en
  los dos lados (ClaveDeRuta: .ToLower junta lo que NTFS separa, V105 de la
  1.23.1): las copias del servidor (BACKUP_SUB en la raiz, donde las escribe
  VaultBackup), los metadatos (VAULT_METADATOS) y una copia .bak. Era una
  SUBCADENA: x.bakery.md y projects\nas\backups\estrategia.md quedaban ocultos
  a read y a search (V127 de la 1.23.1, medido). Gramatica propia: que no es
  conocimiento lo dice la casa, no un juez. }
function VaultExcluded(const ARel: string): Boolean;
var
  Trozos: TArray<string>;
begin
  Trozos := ClaveDeRuta(ConBarrasDeWindows(ARel)).Split(['\'], TStringSplitOptions.ExcludeEmpty);
  for var I := 0 to High(Trozos) do
  begin
    if ((I = 0) and (Trozos[I] = ClaveDeRuta(BACKUP_SUB))) or EsCopiaBak(Trozos[I]) then
      Exit(True);
    for var D in VAULT_METADATOS do
      if Trozos[I] = ClaveDeRuta(D) then
        Exit(True);
  end;
  Result := False;
end;

{ The vault's own governance files: its rules and its index. A human curates
  these; an agent may READ them (that is the bootstrap) but never write them.

  Takes the RESOLVED full path, never the caller's raw string. Asking for
  "MEMORY.md " (trailing space) used to slip through: the path resolution
  trimmed it and opened the real file, while this check compared the untrimmed
  text and saw a different name (field round 9, critical). Deciding on the
  resolved path means the comparison is made against the file that will
  actually be written. }
function VaultGovernance(const AFullPath: string): Boolean;
begin
  // EL juez de los cuatro (Mcp.Vault.Seed): este conocia tres y
  // VAULT-INSTRUCTIONS.md, las instrucciones del servidor, se escribia (V191)
  Result := EsFicheroDeGobierno(TPath.GetFileName(AFullPath));
end;

{ Resolves a vault-relative path to a full path inside the vault. Returns ''
  on success (AFull set), or the rejection message. The jail is strict: no
  absolute paths, no drive letters, no ".." escape, .md only. }
{ La ruta REAL (enlaces resueltos) sigue dentro del vault: UNA regla para la
  nota (VaultResolve) y para su copia (VaultBackup), que escribia por un
  enlace en backups\ sin mirar (quinta revision). La pregunta es la del vault
  como lugar de las puertas (Lsp.Puertas): UNA, para leer y para escribir. }
function DentroDelVault(const AFull: string): Boolean;
begin
  Result := LugarDeLecturaDenegado(AFull, [ltVault]) = '';
end;

function VaultRelative(const AFull: string): string; forward;

function VaultResolve(const ARel: string; out AFull: string): string;
var
  Rel, Full, Root: string;
begin
  AFull := '';
  // Quotes only - do NOT trim whitespace yet. Trimming first is precisely
  // what hid the attack: "MEMORY.md " became "MEMORY.md" here, opened the
  // real governance file, while the caller's raw string still read as a
  // different name to every later check (field round 9, critical).
  Rel := ConBarrasDeWindows(ARel.Trim(['"']));
  if Rel.Trim = '' then
    Exit(MsgText(SR_VAULT_FALTA_PATH_RUTA_RELATIVA));
  while Rel.StartsWith('\') do
    Rel := Rel.Substring(1);
  if Rel.Contains(':') then
    Exit(MsgText(SR_VAULT_JAIL));
  for var Seg in Rel.Split(['\']) do
    if Seg.Trim = '..' then
      Exit(MsgText(SR_VAULT_JAIL));
  // The Windows name rule lives in Lsp.Guard and is shared with the workspace
  // jail: a segment ending in a dot or a space normalizes to a DIFFERENT file
  // when opened. One rule, one place - not re-derived per toolset.
  Result := PathAnomaly(Rel);
  if Result <> '' then
    Exit;
  if not TieneExtension(Rel, ['.md']) then
    Exit(MsgFmt(SR_VAULT_NOTA_MD_VAULT_SOLO_FMT, [ARel]));
  if VaultExcluded(Rel) then
    Exit(MsgExcluida(ARel));
  Root := VaultPath;
  try
    Full := TPath.GetFullPath(TPath.Combine(Root, Rel));
  except
    Exit(MsgText(SR_VAULT_JAIL));
  end;
  // Belt and braces: whatever the input did, the result must live in the vault.
  // por EL juez de rutas (el del sistema de ficheros, H1 de la 1.23), DENTRO y no
  // la raiz misma: el juez dice "dentro o es", y una nota no es la carpeta del vault
  if not RutaDentroDe(Root, Full) or MismaSinBarraFinal(Full, Root) then
    Exit(MsgText(SR_VAULT_JAIL));
  // ...y por la ruta REAL: un enlace dentro del vault no saca la nota fuera.
  // Nada fuera de su sitio se escribe, por ningun camino (norma de David,
  // 25-sep-2026; el vault no tiene enlaces propios: 'Obsidian no toca el vault').
  if not DentroDelVault(Full) then
    Exit(MsgText(SR_VAULT_JAIL));
  // ...y lo excluido, por la ruta RESUELTA bajo el vault, la que lee el
  // listado (VaultRelative): por el texto, './backups/x.md' tenia '.' de
  // primer trozo y backups\ de la raiz se servia (V170 de la 1.23.1, medido;
  // la regla por trozos de V127 lo dejo pasar)
  if VaultExcluded(VaultRelative(Full)) then
    Exit(MsgExcluida(ARel));
  // La forma LARGA de lo que nombra el agente: el alias 8.3 es el mismo
  // fichero y las reglas de NOMBRE (gobierno, carpetas excluidas, .md) se
  // miraban en su texto: vault_patch AGENTS~1.MD reescribio AGENTS-VAULT.md
  // y vault_create OBSIDI~1\x.md escribio en .obsidian (septima revision,
  // medido). La raiz queda en su forma de siempre (VaultRelative la usa).
  if Rel.IndexOf('~') >= 0 then
  begin
    try
      var RaizLarga := IncludeTrailingPathDelimiter(
        LongCanonical(SinBarraFinal(Root)));
      var Largo := LongCanonical(Full);
      if not TrozoBajo(RaizLarga, Largo, Rel) or MismaSinBarraFinal(Largo, RaizLarga) then
        Exit(MsgText(SR_VAULT_JAIL));
      Full := IncludeTrailingPathDelimiter(Root) + Rel;
    except
      Exit(MsgText(SR_VAULT_JAIL));
    end;
    if not TieneExtension(Rel, ['.md']) then
      Exit(MsgFmt(SR_VAULT_NOTA_MD_VAULT_SOLO_FMT, [ARel]));
    if VaultExcluded(Rel) then
      Exit(MsgExcluida(ARel));
  end;
  AFull := Full;
  Result := '';
end;

function VaultRelative(const AFull: string): string;
begin
  // por EL corte (TrozoBajo); lo de fuera, entero: una regla de nombre lo
  // juzga entero, nunca por un trozo vacio
  if not TrozoBajo(VaultPath, AFull, Result) then
    Result := AFull;
end;

{ Vault rule 11 made mechanical: the ORIGINAL of any note we are about to
  modify is copied to backups\mcp\<stamp>\<relative path> inside the vault,
  before the change. One folder per working window of the server PROCESS (a new
  one after 4 h without writes; all its agents share it), and the FIRST copy of
  a file is kept (never overwritten by a later edit in that window), so what is
  preserved is the state before that window touched it - not per client session
  (A14 of the external audit of 1.35). }
function VaultBackup(const AFull: string): string;
var
  Dest, DestDir: string;
begin
  Result := '';
  if not TFile.Exists(AFull) then
    Exit; // nothing to preserve (vault_create)
  // One backup folder per WORK SESSION, not per server run: a tray server
  // lives for days and a folder stamped at 06:00 confuses whoever checks a
  // 14:25 backup (field 2026-08-23). A new stamp after 4 h without writes.
  if (GSessionStamp = '') or (Now - GLastBackup > 4 / 24) then
    GSessionStamp := FormatDateTime('yyyymmdd_hhnnss', Now);
  GLastBackup := Now;
  Dest := TPath.Combine(TPath.Combine(TPath.Combine(VaultPath, BACKUP_SUB),
    'mcp\' + GSessionStamp), VaultRelative(AFull));
  if TFile.Exists(Dest) then
    Exit(Dest); // already preserved earlier in this run: keep the original
  // la copia tampoco sale del vault por un enlace; sin copia no se escribe
  // la nota (la excepcion corta antes de VaultSave)
  if not DentroDelVault(Dest) then
    raise Exception.Create(MsgText(SR_VAULT_JAIL));
  DestDir := TPath.GetDirectoryName(Dest);
  if not TDirectory.Exists(DestDir) then
    CrearCarpeta(DestDir);
  // por EL escritor de la casa con el vault como lugar: la puerta de ESCRIBIR,
  // entera o nada. Era TFile.Copy tras la pregunta de leer (P7 del revisor del
  // paisaje de la 1.29); la de arriba se queda de segunda barrera
  EscribeBytes(Dest, LeeBytes(AFull, [ltVault]), ltVault);
  Result := Dest;
end;

function VaultLoad(const AFull: string): string;
begin
  // El vault ESCRIBE siempre UTF-8, pero LEER no lo puede exigir: una nota
  // guardada en CP1252 por un editor viejo mataba vault_read con "No mapping
  // for the Unicode character" y, peor, vault_search se la saltaba EN
  // SILENCIO - "sin resultados" de algo que estaba ahi (medido 2026-09-21,
  // test_round51). La puerta de leer con el vault como lugar (por la ruta
  // REAL: una nota que es un enlace hacia fuera no se lee) y EL detector:
  // BOM, UTF-8 estricto, y la ANSI de la maquina solo cuando algun byte alto
  // no forma secuencia valida.
  Result := LeeTexto(AFull, [ltVault]);
end;

procedure VaultSave(const AFull, AText: string);
begin
  // UTF-8 WITHOUT BOM. Por la puerta de escribir, con el vault como lugar:
  // ENTERA o nada (David, 9-oct-2026), un temporal junto a la nota y el
  // renombrado - se escribia encima, y un fallo a medias dejaba la nota rota
  EscribeTexto(AFull, AText, ltVault, ekUtf8);
end;

type
  { Says what changes in the CURRENT text of a note (in LF): the piece from
    ADesde (0-based) of ALargo characters becomes ANuevo. Returns '' on success
    or a ready-to-return error message. It runs INSIDE the write lock, so the
    text it receives is the text that will be saved - no other writer can slip
    in between. Un tramo y no el texto entero: lo de fuera se queda byte a
    byte, cada linea con su salto (EmpalmaEnSuTexto, 1.18.2). }
  TNoteEdit = reference to function(const ACurrent: string; out ADesde, ALargo: Integer;
    out ANuevo: string): string;

{ The one serialized read->transform->backup->write for an existing note, shared
  by vault_append and vault_patch so the locking, the rule-11 backup and the
  empty-note guard live in ONE place instead of being copied per verb. The note
  must already exist (vault_create takes its own path). On success returns '' and
  sets ABackup to the copy that was kept (or '' if none). }
function EditNoteLocked(const AFull: string; const ATransform: TNoteEdit;
  out ABackup: string): string;
var
  Text, NewText: string;
  B: TArray<Byte>;
  K: TEncKind;
begin
  ABackup := '';
  NewText := '';
  GVaultWrite.Enter;
  try
    try
      B := LeeBytes(AFull, [ltVault]);
    except
      on E: Exception do
        Exit(MsgEnvuelve(SR_VAULT_NO_PUDO_LEER_NOTA_FMT, E.Message));
    end;
    // la regla de ida y vuelta de los escritores (ReescrituraDenegada): una
    // nota cuyos bytes no vuelven iguales por su codificacion -un BOM de
    // UTF-8 con el cuerpo en CP1252- no se reescribe: con el lector tolerante
    // volveria a disco con U+FFFD donde estan sus acentos, diciendo OK (el
    // estricto de la 1.17 no la dejaba ni leer; revisor propio de la 4.1). El
    // vault escribe UTF-8: lo que se lee entero se convierte; lo que no, se niega
    Result := ReescrituraDenegada(AFull, B, K);
    if Result <> '' then
      Exit;
    Text := DecodeBytes(B, K);
    // el transform trabaja en LF (un old de varias lineas no casaba en una
    // nota CRLF: decima revision) y dice el tramo que cambia; lo nuevo lleva
    // el salto dominante (un new de varias lineas metia LF) y lo de fuera, el
    // suyo: una nota mixta salia entera al dominante (1.18.2, el compositor
    // de los editores)
    var Eol := SaltoDominante(Text);
    var Desde, Largo: Integer;
    var Nuevo: string;
    Result := ATransform(ConSalto(Text, #10), Desde, Largo, Nuevo);
    if Result <> '' then
      Exit;
    NewText := EmpalmaEnSuTexto(Text, Desde, Largo, Nuevo, Eol);
    // A replacement that leaves nothing behind is a disguised delete, and
    // deleting knowledge is not on offer here (field round 9). Uniform for both
    // verbs: append only ever grows, so this never fires for it.
    if NewText.Trim = '' then
      Exit(MsgText(SR_VAULT_WOULD_EMPTY));
    // una nota con el atributo de solo lectura se dice ANTES de copiarla (salia
    // SYS-028 del WriteAllBytes, tras dejar la copia; septima revision)
    Result := SoloLecturaDenegado(AFull);
    if Result <> '' then
      Exit;
    ABackup := VaultBackup(AFull); // rule 11, inside the lock: no same-second race
    VaultSave(AFull, NewText);
    Result := '';
  finally
    GVaultWrite.Leave;
  end;
end;

{ Every .md note under ADir (recursive), excluding the non-knowledge folders.
  Tolerant: an unreadable subtree is skipped, never fatal. }
procedure CollectNotes(const ADir: string; AAcc: TStrings);
var
  F, Sub: string;
begin
  try
    for F in TDirectory.GetFiles(ADir, '*.md') do
      // un ENLACE no se sigue: cruzaba FUERA del vault y listaba/leia .md que la
      // jaula del vault no deja leer, y una union a un antepasado era recursion
      // sin fin (no habia corte de ciclos). El vault es un arbol de notas y no
      // usa enlaces; el operador los planta (V166 de la 1.23.1, medido). Como
      // WalkFiles, pero el vault es OTRA jaula (su recorredor es propio).
      if not EsEnlace(F) and not VaultExcluded(VaultRelative(F)) then
        AAcc.Add(F);
  except
  end;
  try
    for Sub in TDirectory.GetDirectories(ADir) do
      if not EsEnlace(Sub) and not VaultExcluded(VaultRelative(Sub) + '\') then
        CollectNotes(Sub, AAcc);
  except
  end;
end;

{ Numbered rendering, same shape as delphi_read: "N|line". Stops early once
  the character budget is spent, and reports the last line actually included
  so the caller can tell the agent exactly where to continue. Paging by LINE
  (not by character) is what makes the continuation offset usable. }
function Numbered(const AText: string; AOffset, ALimit: Integer;
  out ATotalLines, ALastLine: Integer): string;
var
  Lines: TArray<string>;
  Sb: TStringBuilder;
  I, First, Last: Integer;
begin
  // Normalize line endings FIRST: a vault edited on Windows is CRLF, and
  // String.Replace without rfReplaceAll only ever touches the FIRST match -
  // which left a stray CR at the end of every line (measured against a real
  // CRLF vault; an LF-only test fixture hid it).
  // ...y sin la linea fantasma del salto final: la MISMA regla que
  // delphi_read (Lsp.Lineas.LineasDelTexto; sexta revision: 5 lineas salian 6)
  Lines := LineasDelTexto(AText);
  ATotalLines := Length(Lines);
  First := 1;
  if AOffset > 0 then
    First := AOffset;
  Last := ATotalLines;
  if ALimit > 0 then
    Last := UltimaDelTramo(First, ALimit); // sin desbordar (F13 de la auditoria externa de la 1.35)
  if Last > ATotalLines then
    Last := ATotalLines;
  ALastLine := First - 1;
  Sb := TStringBuilder.Create;
  try
    for I := First to Last do
    begin
      if (Sb.Length > 0) and (Sb.Length + Length(Lines[I - 1]) > MAX_READ_CHARS) then
        Break; // budget spent: stop on a line boundary
      Sb.AppendLine(CitaDeLinea(I, Lines[I - 1])); // LA cita (Lsp.Mascara)
      ALastLine := I;
    end;
    Result := Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ La primera linea del final (tail) desde la que TODAS caben en una respuesta,
  medidas como las escribe Numbered (su cita y su salto): las ULTIMAS, no las
  primeras de ese tramo, que es lo que el recorte de Numbered dejaria - se perdia
  justo el final pedido (revisor del paisaje de la 1.31; delphi_read lo hace por
  lineas, READ-014). ACortado: no cabian todas las pedidas. }
function PrimeraDelFinalQueCabe(const AText: string; ATail: Integer; out ACortado: Boolean): Integer;
var
  Lines: TArray<string>;
  Acum, Tam, I: Integer;
begin
  Lines := LineasDelTexto(AText);
  Result := PrimeraDelFinal(Length(Lines), ATail);
  if Result < 1 then
    Result := 1;
  ACortado := False;
  Acum := 0;
  for I := Length(Lines) downto Result do
  begin
    Tam := Length(CitaDeLinea(I, Lines[I - 1])) + Length(sLineBreak);
    if (Acum > 0) and (Acum + Tam > MAX_READ_CHARS) then
    begin
      ACortado := True;
      Exit(I + 1);
    end;
    Inc(Acum, Tam);
  end;
end;

{ ------------------------------------------------------------ vault_search - }

constructor TVaultSearchTool.Create;
begin
  inherited;
  FName := 'vault_search';
  FDescription := SD_VAULT_SEARCH;
end;

function TVaultSearchTool.ExecuteWithParams(const Params: TVaultSearchParams): string;
const
  TOPE_DE_LINEA = 300; // caracteres de cada acierto
var
  Notes: TStringList;
  Root, Rel, Pat, Line: string;
  LineNo: Integer;
  Pag: TPagina;
  Sb: TStringBuilder;
  ByContent: Boolean;
  Expr: TExprDelAgente;
  F: string;
  Largas: Boolean; // alguna linea va cortada
begin
  Largas := False;
  // EL juez: sin declarar (VAULT-035) o declarado e inalcanzable (VAULT-043)
  Result := VaultNoDisponible;
  if Result <> '' then
    Exit;
  Pat := Params.Pattern.Trim;
  if Pat = '' then
    Exit(MsgText(SR_VAULT_FALTA_PATTERN));
  // A target nobody recognises used to fall back to "files" in silence, so
  // `target=contents` (plural) answered with a list of note NAMES and the
  // caller concluded the vault had nothing inside (field round 8).
  if not MatchText(Params.Target.Trim, ['', 'files', 'content']) then
    Exit(MsgFmt(SR_VAULT_TARGET_FMT, [Params.Target.Trim]));
  ByContent := SameText(Params.Target.Trim, 'content');
  // por paginas, como delphi_search: cortaba en el maximo con un "(limit
  // reached)" y lo de detras no se alcanzaba (6-oct-2026)
  Pag := PaginaDe(Params.Offset, Params.MaxResults, PAGINA_VAULT, TOPE_VAULT);

  Root := VaultPath;
  if Params.Subfolder.Trim <> '' then
  begin
    // Reuse the jail by resolving a dummy note inside the subfolder.
    var Probe := '';
    Result := VaultResolve(IncludeTrailingPathDelimiter(
      ConBarrasDeWindows(Params.Subfolder.Trim)) + 'x.md', Probe);
    if Result <> '' then
      Exit;
    Root := TPath.GetDirectoryName(Probe);
    if not TDirectory.Exists(Root) then
      Exit(MsgFmt(SR_VAULT_SUBCARPETA_NO_EXISTE_FMT,
        [Params.Subfolder.Trim]));
  end;

  // la expresion es del AGENTE: Lsp.Regex, que la compila antes de leer nada
  // y dice tambien cuando el motor se rinde. Con TRegEx, una que agota los
  // pasos del motor ((a+)+$ en una linea larga) daba "sin resultados" en
  // silencio: el gemelo de delphi_search (revision de la 1.13.0)
  Expr := nil;
  if ByContent then
  begin
    var ErrRx: string;
    Expr := TExprDelAgente.Create(Pat, ErrRx);
    if ErrRx <> '' then
    begin
      Expr.Free;
      Exit(MsgFmt(SR_VAULT_PATTERN_REGEX_INVALIDA_FMT, [ErrRx]));
    end;
  end;
  // el gemelo para target=files: una mascara rota ("[a-") reventaba en el
  // primer MatchesMask (INTERNAL) (verificacion de la tercera ronda)
  if not ByContent then
    try
      MatchesMask('x', Pat);
    except
      on E: Exception do
        Exit(MsgFmt(SR_VAULT_PATTERN_MASCARA_INVALIDA_FMT, [E.Message]));
    end;

  Notes := TStringList.Create;
  Sb := TStringBuilder.Create;
  try
    CollectNotes(Root, Notes);
    Notes.Sort;
    // se recorre entero: el total dice cuantas paginas hay
    for F in Notes do
    begin
      Rel := VaultRelative(F);
      if ByContent then
      begin
        var Text := '';
        try
          Text := VaultLoad(F);
        except
          Continue;
        end;
        LineNo := 0;
        for Line in LineasDelTexto(Text) do // numeradas como vault_read
        begin
          Inc(LineNo);
          var Ini, Lon: Integer;
          case Expr.Busca(Line, 1, Ini, Lon) of
            rbCasa:
              if Pag.Entra then
              begin
                Sb.AppendLine(Format('%s:%d: %s', [Rel, LineNo, LineaCitadaEn(Line, Ini, Lon, TOPE_DE_LINEA)]));
                Largas := Largas or (Length(Line.Trim) > TOPE_DE_LINEA);
              end;
            rbSeRinde:
              Exit(MsgFmt(SR_SEARCH_REGEX_CARA_FMT, [LineNo, Rel]));
          end;
        end;
      end
      else if MatchesMask(TPath.GetFileName(F), Pat) or
              MatchesMask(Rel, Pat) then
        if Pag.Entra then
          Sb.AppendLine(Rel);
    end;
    if Pag.Total = 0 then
      Result := MsgFmt(SN_VAULT_SIN_RESULTADOS_RECUERDA_INDICE_FMT,
        // el patron, ya expandido por la puerta, vuelve ENMASCARADO: el eco de
        // esta tool no pasa por el filtro de salida (TOOLS_ECO) y lo que ella
        // compone es suyo (revisor de B-9: "No results for C:\...")
        [MaskDriveText('', Pat), IfThen(ByContent, MsgText(SF_VAULT_CONTENIDO), MsgText(SF_VAULT_NOMBRES)),
         IfThen(ByContent, '', MsgText(SF_VAULT_SOLO_NOMBRES_NOTAS))])
    else
    begin
      // de cuantos y desde donde, y la pagina siguiente si la hay
      var Donde := '';
      if (Pag.Desde > 0) or Pag.HayMas then
        Donde := MsgFmt(SF_VAULT_PAGINA_FMT, [Pag.Total, Pag.Desde]);
      if Pag.HayMas then
        Donde := Donde + MsgFmt(SF_VAULT_SIGUIENTE_FMT, [Pag.Siguiente]);
      Result := MsgFmt(SN_VAULT_RESULTADOS_FMT, [Pag.Mostrados, Donde]);
      // el tope, si es el que corto (la nota de TPagina, la de toda lista)
      if Pag.NotaDeTope <> '' then
        Result := Result + #10 + Pag.NotaDeTope;
      if Largas then
        Result := Result + #10 + MsgFmt(SN_VAULT_LINEAS_LARGAS_FMT, [TOPE_DE_LINEA]);
      Result := Result + #10#10 + Sb.ToString;
    end;
  finally
    Sb.Free;
    Notes.Free;
    Expr.Free;
  end;
end;

{ -------------------------------------------------------------- vault_read - }

constructor TVaultReadTool.Create;
begin
  inherited;
  FName := 'vault_read';
  FDescription := SD_VAULT_READ;
end;

function TVaultReadTool.ExecuteWithParams(const Params: TVaultReadParams): string;
var
  Full, Text, Rel: string;
  Total, LastLine, First, Offset: Integer;
begin
  Result := VaultNoDisponible; // EL juez (VAULT-035 / VAULT-043)
  if Result <> '' then
    Exit;
  // tail, el final de una nota (un log), solo: como delphi_read (READ-013)
  if (Params.Tail > 0) and ((Params.Offset > 0) or (Params.Limit > 0)) then
    Exit(MsgText(SR_VAULT_TAIL_SOLO));

  // Bootstrap: no path = the vault's own rules + its index, in one call. The
  // names of these two files are a vault convention, not something a remote
  // agent should have to know.
  if Params.Path.Trim = '' then
  begin
    // offset, limit y tail leen un trozo de UNA nota: sin path se ignoraban en silencio. offset=1 es el principio
    // ("1 = beginning", dice su descripcion): lo mismo que no pedirlo, y la primera llamada del protocolo del vault
    // no se niega por llevarlo (rev8 de la 1.38: se negaba)
    if (Params.Offset > 1) or (Params.Limit > 0) or (Params.Tail > 0) then
      Exit(MsgText(SR_VAULT_TROZO_SIN_PATH));
    // Verbatim, NOT numbered: this is documentation to be read, not a file to
    // be edited by anchor - and reading it whole is what the same vault gives
    // you locally. If the two files do not fit in one result, the split
    // happens between them (the second is fetched by name), never mid-file.
    Result := MsgText(SN_VAULT_BOOTSTRAP) + VaultBootstrapText(MAX_READ_CHARS);
    Exit;
  end;

  Result := VaultResolve(Params.Path, Full);
  if Result <> '' then
    Exit;
  if not TFile.Exists(Full) then
    Exit(MsgFmt(SR_VAULT_NOTA_EXISTE_VAULT_LOCALIZALA_FMT, [Params.Path.Trim]));
  try
    Text := VaultLoad(Full);
  except
    on E: Exception do
      Exit(MsgEnvuelve(SR_VAULT_NO_PUDO_LEER_NOTA_FMT, E.Message));
  end;
  Rel := VaultRelative(Full);
  // An offset past the end used to answer with a header and NOTHING else -
  // no body, no explanation - while delphi_fetch says so plainly in the same
  // situation (field round 8).
  Offset := Params.Offset;
  var Cortado := False;
  if Params.Tail > 0 then
    Offset := PrimeraDelFinalQueCabe(Text, Params.Tail, Cortado);
  First := Offset;
  if First < 1 then
    First := 1;
  Result := Numbered(Text, Offset, Params.Limit, Total, LastLine);
  if (First > 1) and (First > Total) then
    Exit(MsgFmt(SR_VAULT_PAST_END_FMT, [First, Rel, Total]));
  Result := MsgFmt(SN_VAULT_CABECERA_NOTA_FMT, [Rel, Total]) + #10#10 + Result;
  // The footer used to say "lineas 1..N" whatever the offset was, so a reader
  // asking for 20..21 was told it had seen 1..21 and stopped asking for the
  // rest. It reports what it actually showed.
  if LastLine < Total then
    Result := Result + #10 + MsgFmt(SN_VAULT_MORE_FMT,
      [First, LastLine, Total, LastLine + 1])
  else if First > 1 then
    Result := Result + #10 + MsgFmt(SN_VAULT_SHOWN_FMT, [First, LastLine, Total]);
  if Cortado then
    Result := Result + #10 + MsgFmt(SN_VAULT_TAIL_CORTADO_FMT, [Params.Tail, LastLine - First + 1]);
end;

{ ------------------------------------------------------------ vault_append - }

constructor TVaultAppendTool.Create;
begin
  inherited;
  FName := 'vault_append';
  FDescription := SD_VAULT_APPEND;
end;

{ LA puerta de escritura del vault, UNA para las tools que escriben (append,
  create, patch; D6 de la auditoria de duplicados, 1.21.4 - estaba a mano en
  las tres): hay vault, se deja escribir, la ruta resuelve dentro
  (VaultResolve) y no es un fichero de gobierno. '' y AFull si se puede; si
  no, la negativa. La cuarta tool que escriba la llama, no la copia;
  test_paisaje lo vigila. "Sin vault" y "vault de solo lectura" son dos cosas
  distintas, y decir la segunda cuando pasaba la primera mandaba al agente a
  quitar un ReadOnly que no existia (medido el 2026-09-20 desde un workspace
  con token de ESCRITURA y sin VaultPath). }
function VaultEscrituraDenegada(const ARel: string; out AFull: string): string;
begin
  AFull := '';
  Result := VaultNoDisponible; // EL juez (VAULT-035 / VAULT-043)
  if Result <> '' then
    Exit;
  if not VaultWritable then
    Exit(MsgText(SR_VAULT_READONLY));
  Result := VaultResolve(ARel, AFull);
  if Result <> '' then
    Exit;
  if VaultGovernance(AFull) then
    Exit(MsgText(SR_VAULT_GOVERNANCE));
end;

{ Donde esta AQue en ATexto si esta UNA vez (1-based); 0 si no esta, -1 si esta
  mas de una. Los dos en LF, lo que da EditNoteLocked: el ancla de append no se
  pasaba y una de varias lineas en CRLF no casaba nunca (revisor del paisaje
  de la 1.26); el old de patch, si. Una busqueda para los dos }
function PosicionUnica(const AQue, ATexto: string): Integer;
begin
  Result := Pos(AQue, ATexto);
  if (Result > 0) and (Pos(AQue, ATexto, Result + Length(AQue)) > 0) then
    Result := -1;
end;

function TVaultAppendTool.ExecuteWithParams(const Params: TVaultAppendParams): string;
var
  Full, Add, Anchor, Backup: string;
begin
  Result := VaultEscrituraDenegada(Params.Path, Full);
  if Result <> '' then
    Exit;
  if not TFile.Exists(Full) then
    Exit(MsgFmt(SR_VAULT_NOTA_EXISTE_VAULT_APPEND_FMT,
      [Params.Path.Trim]));
  Add := ConSalto(Params.Content, #10); // el transform trabaja en LF (EditNoteLocked)
  if Add.Trim = '' then
    Exit(MsgText(SR_VAULT_FALTA_CONTENT_APPEND));
  Anchor := ConSalto(Params.Anchor, #10);

  // The read, the anchor search and the write happen as one atomic step under
  // the lock: the base this append reads is the base it writes back.
  Result := EditNoteLocked(Full,
    function(const ACurrent: string; out ADesde, ALargo: Integer; out ANuevo: string): string
    var
      P: Integer;
    begin
      Result := '';
      ALargo := 0; // anadir no quita nada: el tramo es un punto
      if Anchor.Trim <> '' then
      begin
        P := PosicionUnica(Anchor, ACurrent);
        if P = 0 then
          Exit(MsgText(SR_VAULT_ANCHOR_APARECE_NOTA_LEE));
        if P < 0 then
          Exit(MsgText(SR_VAULT_ANCHOR_APARECE_VARIAS_VECES));
        ADesde := P - 1 + Length(Anchor);
        ANuevo := #10 + Add.TrimRight + #10;
      end
      else
      begin
        ADesde := Length(ACurrent);
        ANuevo := Add.TrimRight + #10;
        if not ACurrent.EndsWith(#10) then
          ANuevo := #10 + ANuevo;
      end;
    end,
    Backup);
  if Result <> '' then
    Exit;
  TLogger.Info(MsgFmt(SL_VAULT_APPEND_FMT, [VaultRelative(Full)]));
  Result := MsgFmt(SK_VAULT_ANADIDO_COPIA_PREVIA_FMT,
    [VaultRelative(Full),
     IfThen(Anchor.Trim <> '', MsgText(SF_VAULT_TRAS_EL_ANCHOR), MsgText(SF_VAULT_AL_FINAL)),
     IfThen(Backup = '', MsgText(SF_VAULT_SIN_COPIA), VaultRelative(Backup))]);
end;

{ ------------------------------------------------------------ vault_create - }

constructor TVaultCreateTool.Create;
begin
  inherited;
  FName := 'vault_create';
  FDescription := SD_VAULT_CREATE;
end;

function TVaultCreateTool.ExecuteWithParams(const Params: TVaultCreateParams): string;
var
  Full, Dir: string;
begin
  Result := VaultEscrituraDenegada(Params.Path, Full);
  if Result <> '' then
    Exit;
  if Params.Content.Trim = '' then
    Exit(MsgText(SR_VAULT_FALTA_CONTENT_NOTA_NUEVA));

  // The exists-check and the save are one atomic step: two agents racing to
  // create the same note can no longer both pass the check and both "succeed".
  GVaultWrite.Enter;
  try
    if TFile.Exists(Full) then
      Exit(MsgFmt(SR_VAULT_NOTA_EXISTE_VAULT_CREATE_FMT, [Params.Path.Trim]));
    Dir := TPath.GetDirectoryName(Full);
    if (Dir <> '') and not TDirectory.Exists(Dir) then
      CrearCarpeta(Dir);
    VaultSave(Full, Params.Content.TrimRight + #10);
  finally
    GVaultWrite.Leave;
  end;
  TLogger.Info(MsgFmt(SL_VAULT_CREATE_FMT, [VaultRelative(Full)]));
  Result := MsgFmt(SK_VAULT_CREADA_NOTA_RECUERDA_ENLAZARLA_FMT,
    [VaultRelative(Full)]);
end;

{ ------------------------------------------------------------- vault_patch - }

constructor TVaultPatchTool.Create;
begin
  inherited;
  FName := 'vault_patch';
  FDescription := SD_VAULT_PATCH;
end;

function TVaultPatchTool.ExecuteWithParams(const Params: TVaultPatchParams): string;
var
  Full, Backup: string;
begin
  Result := VaultEscrituraDenegada(Params.Path, Full);
  if Result <> '' then
    Exit;
  if not TFile.Exists(Full) then
    Exit(MsgFmt(SR_VAULT_NOTA_EXISTE_FMT, [Params.Path.Trim]));
  if Params.Old_Text = '' then
    Exit(MsgText(SR_VAULT_FALTA_OLD_TEXT));

  // find-once + replace + empty-note guard all run atomically under the lock;
  // the empty-note guard lives in EditNoteLocked so both verbs share it.
  Result := EditNoteLocked(Full,
    function(const ACurrent: string; out ADesde, ALargo: Integer; out ANuevo: string): string
    var
      P: Integer;
    begin
      Result := '';
      // ACurrent llega en LF (EditNoteLocked): old y new, igual
      var Viejo := ConSalto(Params.Old_Text, #10);
      P := PosicionUnica(Viejo, ACurrent);
      if P = 0 then
        Exit(MsgText(SR_VAULT_OLD_TEXT_APARECE_NOTA));
      if P < 0 then
        Exit(MsgText(SR_VAULT_OLD_TEXT_APARECE_VARIAS));
      ADesde := P - 1;
      ALargo := Length(Viejo);
      ANuevo := ConSalto(Params.New_Text, #10);
    end,
    Backup);
  if Result <> '' then
    Exit;
  TLogger.Info(MsgFmt(SL_VAULT_PATCH_FMT, [VaultRelative(Full)]));
  Result := MsgFmt(SN_VAULT_MODIFICADA_SUSTITUCION_COPIA_PREVIA_FMT,
    [VaultRelative(Full), IfThen(Backup = '', MsgText(SF_VAULT_SIN_COPIA), VaultRelative(Backup))]);
end;

initialization
  // The write lock exists for the whole process life, whether or not writing is
  // enabled in this deployment (cheap, and it keeps the write path unconditional).
  GVaultWrite := TCriticalSection.Create;
  // Conditional registration: ningun workspace con vault, ninguna tool
  // vault_* en tools/list. Desde v0.98 el vault es del workspace ACTIVO,
  // que al arrancar aun no existe: se registra si CUALQUIER workspace
  // declara vault y cada peticion decide con el suyo (VaultConfigured /
  // VaultWritable resuelven el workspace activo y las de escritura se
  // rechazan por peticion cuando su vault es de solo lectura). tools/list
  // anuncia a cada workspace solo las que le sirven (ToolHiddenFromList).
  // Por lo DECLARADO (HayVaults), como todo lo que anuncia (A4): miraba la carpeta, y
  // con la unidad del vault caida al arrancar sus tools no existian en toda la vida del
  // proceso y VAULT-043 no llegaba nunca (revisor del paisaje de la 1.29.1)
  if HayVaults then
  begin
    TMCPRegistry.RegisterTool('vault_search',
      function: IMCPTool begin Result := TVaultSearchTool.Create; end);
    TMCPRegistry.RegisterTool('vault_read',
      function: IMCPTool begin Result := TVaultReadTool.Create; end);
    begin
      TMCPRegistry.RegisterTool('vault_append',
        function: IMCPTool begin Result := TVaultAppendTool.Create; end);
      TMCPRegistry.RegisterTool('vault_create',
        function: IMCPTool begin Result := TVaultCreateTool.Create; end);
      TMCPRegistry.RegisterTool('vault_patch',
        function: IMCPTool begin Result := TVaultPatchTool.Create; end);
    end;
  end;

finalization
  GVaultWrite.Free;

end.
