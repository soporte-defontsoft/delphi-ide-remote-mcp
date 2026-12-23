unit Mcp.Tools.DelphiPatch;

{ delphi_read + delphi_edit: encoding-correct reading and SAFE editing of
  Delphi sources, so any model - large or small - can modify code through
  this MCP without corrupting it. Engine in Lsp.Patch. }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts,
  Lsp.Attributes,  // [RutaDelServidor]: que parametro es una ruta NUESTRA
  Lsp.Patch;

type
  TDelphiReadParams = class
  private
    FPath: string;
    FFromLine: Integer;
    FToLine: Integer;
    FLimit: Integer;
    FTail: Integer;
    FRoutine: string;
  public
    [SchemaDescription(SP_EDIT_PATH)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_EDIT_FROMLINE)]
    property FromLine: Integer read FFromLine write FFromLine;
    [SchemaDescription(SP_EDIT_TOLINE)]
    property ToLine: Integer read FToLine write FToLine;
    [SchemaDescription(SP_EDIT_LIMIT)]
    property Limit: Integer read FLimit write FLimit;
    [SchemaDescription(SP_EDIT_TAIL)]
    property Tail: Integer read FTail write FTail;
    [SchemaDescription(SP_EDIT_ROUTINE)]
    property Routine: string read FRoutine write FRoutine;
  end;

  TDelphiPatchParams = class
  private
    FPath: string;
    FOld: string;
    FNew: string;
    FAtLine: Integer;
    FToLine: Integer;
    FEdits: string;
    FFragment: string;
    FDelete: Boolean;
    FInsert: string;
    FCode: string;
    FInClass: string;
    FVisibility: string;
    FVisible: Boolean;
    FRestore: Boolean;
    FConfirm: Boolean;
    FAddUses: string;
    FSection: string;
    FRemoveUses: string;
  public
    [SchemaDescription(SP_EDIT_PATH_2)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_EDIT_OLD)]
    [Contenido]
    property Old: string read FOld write FOld;
    [SchemaDescription(SP_EDIT_NEW + SP_NEW_SALTO_FINAL)]
    [Contenido]
    property New: string read FNew write FNew;
    [SchemaDescription(SP_EDIT_ATLINE)]
    property AtLine: Integer read FAtLine write FAtLine;
    [SchemaDescription(SP_PATCH_TOLINE)]
    property ToLine: Integer read FToLine write FToLine;
    [SchemaDescription(SP_PATCH_EDITS)]
    [JsonComoTexto]
    [Contenido]
    property Edits: string read FEdits write FEdits;
    [SchemaDescription(SP_PATCH_FRAGMENT)]
    [Contenido]
    property Fragment: string read FFragment write FFragment;
    [SchemaDescription(SP_EDIT_DELETE)]
    property Delete: Boolean read FDelete write FDelete;
    [SchemaDescription(SP_EDIT_INSERT)]
    property Insert: string read FInsert write FInsert;
    [SchemaDescription(SP_EDIT_CODE)]
    [Contenido]
    property Code: string read FCode write FCode;
    [SchemaDescription(SP_EDIT_INCLASS)]
    property InClass: string read FInClass write FInClass;
    [SchemaDescription(SP_EDIT_VISIBILITY)]
    property Visibility: string read FVisibility write FVisibility;
    [SchemaDescription(SP_EDIT_VISIBLE)]
    property Visible: Boolean read FVisible write FVisible;
    [SchemaDescription(SP_EDIT_RESTORE)]
    property Restore: Boolean read FRestore write FRestore;
    [SchemaDescription(SP_EDIT_CONFIRM)]
    property Confirm: Boolean read FConfirm write FConfirm;
    [SchemaDescription(SP_EDIT_ADDUSES)]
    property AddUses: string read FAddUses write FAddUses;
    [SchemaDescription(SP_EDIT_SECTION)]
    property Section: string read FSection write FSection;
    [SchemaDescription(SP_EDIT_REMOVEUSES)]
    property RemoveUses: string read FRemoveUses write FRemoveUses;
  end;

  TDelphiReadTool = class(TMCPToolBase<TDelphiReadParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiReadParams): string; override;
  public
    constructor Create; override;
  end;

  TDelphiPatchTool = class(TMCPToolBase<TDelphiPatchParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiPatchParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.Math,
  System.IOUtils,
  System.JSON,
  Lsp.Guard,
  Lsp.ProjectUnits,
  System.StrUtils, // IfThen: la lista de modos de ModosQueNoCombinan
  Lsp.Pascal,      // SinMayusculas: EL pliegue de lo que no es una ruta
  MCPServer.Registration,
  Lsp.FormRender,  // EmpiezaLaEspera: el reloj de lo que espera el cliente
  Lsp.JuicioDeForms,
  Lsp.ClausulaUses,
  Lsp.AliasDeLaLlamada, // NotaDeAlias: el rango con el nombre que tecleo el agente (1.31.1)
  Lsp.DesignerBinding,  // UnidadesQuePideSuForm: lo que el IDE pone en la interfaz al guardar
  Lsp.TodoONada,        // FicherosTodoONada: las dos escrituras de adduses segun su form
  Lsp.Lineas;

{ TDelphiReadTool }

constructor TDelphiReadTool.Create;
begin
  inherited;
  FName := 'delphi_read';
  FDescription := SD_EDIT_READ;
end;

function TDelphiReadTool.ExecuteWithParams(const Params: TDelphiReadParams): string;
var
  Hasta: Integer;
begin
  // una rutina entera, por su nombre (R7 de la 1.38): sola
  if (Params.Routine.Trim <> '') and ((Params.Tail > 0) or (Params.FromLine > 0) or (Params.ToLine > 0) or
     (Params.Limit > 0)) then
    Exit(MsgText(SR_READ_RUTINA_SOLA) + NotaDeAlias(['routine', 'tail', 'fromline', 'toline', 'limit']));
  // tail, el final: solo (B de la 1.29.3); lo resuelve ReadNumbered, que sabe
  // cuantas lineas tiene el fichero
  if (Params.Tail > 0) and ((Params.FromLine > 0) or (Params.ToLine > 0) or (Params.Limit > 0)) then
    Exit(MsgText(SR_READ_TAIL_SOLO) + NotaDeAlias(['tail', 'fromline', 'toline', 'limit']));
  // limit cuenta desde fromline (desde la 1 sin el): otra forma de decir toline
  Hasta := Params.ToLine;
  if Params.Limit > 0 then
  begin
    if Params.ToLine > 0 then
      Exit(MsgText(SR_READ_LIMIT_Y_TOLINE) + NotaDeAlias(['toline', 'limit']));
    // sin desbordar con un limit enorme: lo que pase de la ultima linea lo
    // recorta ReadNumbered, con su nota (EDIT-064) si pasa del tope
    Hasta := UltimaDelTramo(Params.FromLine, Params.Limit); // EL de vault_read tambien (Lsp.Lineas)
  end;
  Result := ReadNumbered(Params.Path, Params.FromLine, Hasta, Params.Tail, Params.Routine);
end;

{ TDelphiPatchTool }

constructor TDelphiPatchTool.Create;
begin
  inherited;
  FName := 'delphi_edit';
  FDescription := SD_EDIT_PATCH;
end;

// Several anchored edits on ONE file, in one call, all or nothing.
//
// Why: stitching a new unit into an existing class took thirteen separate
// delphi_edit calls (uses, a field, two declarations, a property, constructor,
// destructor, four bodies), every anchor resolving first time. The anchor
// contract was never the problem - the granularity was. A changeset does give
// atomicity but costs begin + N stages + preview + commit, so for a SINGLE
// file the cheap road was the unsafe one and the safe road was the expensive
// one (measured 2026-08-25). This is the cheap road, made safe: the file is
// snapshotted before the first edit and restored whole if any of them fails.
//
// Format: a JSON array, [{"old": "...", "new": "...", "atline": 12}, ...],
// applied IN ORDER, each one with exactly the semantics of a single edit.
// Un ancla de VARIAS lineas se sustituye entera con ApplyBlockEdit, y
// "occurrence" se resuelve con IniciosDelAncla UNA vez, contra el fichero
// de ANTES de la tanda (AplicaTanda), y se arrastra segun las entradas
// anteriores anaden o quitan lineas (decia "en el momento en que corre la
// entrada": era el bug de occurrence, arreglado el 2026-09-20). Las dos
// viven en Lsp.Patch desde 2026-09-20 para que delphi_textedit tenga lo
// mismo: son genericas, no tienen nada de Pascal.
function ApplyEdits(const APath, AEditsJson: string): string;
begin
  // El motor de tandas vive en Lsp.Patch (AplicaTanda) y lo comparten las DOS
  // tools de escritura. Aqui solo queda lo que es de delphi_edit: como se
  // aplica UNA edicion suelta sobre un fuente Pascal. Eran 132 lineas con un
  // 78% identico a las de delphi_textedit, y esa duplicacion se cobro el bug
  // de "occurrence" DOS veces el mismo dia.
  // Lo que delphi_edit edita, para TODAS las entradas: las de bloque no pasan
  // por ExecutePatch (10-oct-2026: una tanda de un bloque escribia un .md)
  Result := FicheroQueNoEditaDelphiEdit(APath);
  if Result <> '' then
    Exit;
  Result := AplicaTanda(APath, AEditsJson,
    function(const AOld, ANew: string; AAtLine, AToLine: Integer;
      ADelete: Boolean): string
    var
      A: TPatchArgs;
    begin
      A := Default(TPatchArgs);
      A.Path := APath;
      A.OldLine := AOld;
      A.NewText := ANew;
      SignificadoDeOldNew(AOld, ANew, A.HasOld, A.HasNew); // UNA regla (D7)
      A.AtLine := AAtLine;
      A.ToLine := AToLine;
      A.DeleteLine := ADelete;
      Result := ExecutePatch(A);
    end);
end;

{ adduses SIN section en la unidad de un form (W12 de la 1.35, medido con David): las que su
  form pide - las que el IDE pone en el uses de la interfaz al guardarlo, la cadena de la
  clase de un componente (UnidadesQuePideSuForm) - van a la interfaz, y USES-029 lo dice; las
  demas, a la implementacion, como siempre. Con section, sin form o sin ninguna que el form
  pida, lo de siempre. Si se mezclan, dos escrituras de la unidad, TODO O NADA: si la segunda
  falla, la primera se deshace y el fallo abre la respuesta (revisor de correccion de la 1.35,
  medido: con un IFDEF en el uses de la implementacion, USES-026, la interfaz se quedaba
  escrita y la respuesta, que empezaba por USES-029, no era un fallo). Informe de campo:
  adduses dejo FireDAC.Comp.Client en la implementacion de un frame con un TFDMemTable, y el
  primer guardado del IDE la anadio a la interfaz: E2004 }
function AddUsesSegunSuForm(const APas: string; const ANames: TArray<string>; const ASection: string): string;
var
  DelForm, AInterfaz, Resto: TArray<string>;
begin
  if ASection.Trim <> '' then
    Exit(AddUsesToUnit(APas, ANames, ASection));
  DelForm := UnidadesQuePideSuForm(APas);
  AInterfaz := [];
  Resto := [];
  // "es la misma unidad" por EL juez de dcc (StdCtrls es Vcl.StdCtrls con sus ambitos)
  var Resolutor := ResolutorDeUnidades(APas);
  for var N in ANames do
    if Resolutor.EnUses(DelForm, N) then
      AInterfaz := AInterfaz + [N]
    else
      Resto := Resto + [N];
  if Length(AInterfaz) = 0 then
    Exit(AddUsesToUnit(APas, ANames, ASection));
  Result := FicherosTodoONada([APas],
    function: string
    begin
      Result := AddUsesToUnit(APas, AInterfaz, 'interface');
      if EsFallo(Result) then
        Exit;
      Result := MsgFmt(SN_ADDUSES_LAS_PIDE_EL_FORM_FMT, [string.Join(', ', AInterfaz),
        TPath.GetFileName(APas)]) + Result;
      if Length(Resto) > 0 then
      begin
        var DelResto := AddUsesToUnit(APas, Resto, ASection);
        if EsFallo(DelResto) then
          Exit(DelResto);
        AnadeLinea(Result, DelResto);
      end;
    end);
end;

function TDelphiPatchTool.ExecuteWithParams(const Params: TDelphiPatchParams): string;
var
  A: TPatchArgs;
begin
  // la llamada empieza: lo que espera su cliente cuenta desde aqui, y viaja hasta
  // los jueces del IDE de lo escrito (ConAvisosDelLector; A3 de la 1.27)
  var Desde := EmpiezaLaEspera;
  // los modos que no combinan: uno por llamada (Lsp.Patch.ModosQueNoCombinan)
  Result := ModosQueNoCombinan([
    IfThen(Params.Edits.Trim <> '', 'edits'),
    IfThen(Params.AddUses.Trim <> '', 'adduses'),
    IfThen(Params.RemoveUses.Trim <> '', 'removeuses'),
    IfThen(Params.Insert.Trim <> '', 'insert'),
    IfThen(Params.Restore, 'restore'),
    IfThen((Params.Old <> '') or (Params.New <> '') or (Params.Fragment <> '') or Params.Delete,
      'old/new/fragment/delete')]);
  if Result <> '' then
    Exit;
  // lo que no es del modo de la llamada se dice (Lsp.Guard.ParametroQueNoVa):
  // code sin insert, atline con
  // edits, section con un old/new... se ignoraban (septima)
  var Modo: string;
  if Params.Edits.Trim <> '' then Modo := 'edits'
  else if Params.AddUses.Trim <> '' then Modo := 'adduses'
  else if Params.RemoveUses.Trim <> '' then Modo := 'removeuses'
  else if Params.Insert.Trim <> '' then Modo := 'insert=' + SinMayusculas(Params.Insert.Trim)
  // un modo que es un BOOLEANO, como se pide (restore=true; C2 de la 1.29.2, la
  // gemela de create=true en delphi_textedit)
  else if Params.Restore then Modo := 'restore=true'
  else Modo := 'old/new';
  var Suyos, VaCon: string;
  var Sobra := ParametroQueNoVa(Modo, [
      'edits', 'edits',
      'adduses', 'adduses section',
      'removeuses', 'removeuses section',
      'insert=rutina-global', 'insert code visible',
      'insert=metodo', 'insert code inclass visibility',
      'restore=true', 'restore confirm',
      'old/new', 'old new fragment delete atline toline'],
    ['atline', IfThen(Params.AtLine <> 0, IntToStr(Params.AtLine)), '',
     'toline', IfThen(Params.ToLine <> 0, IntToStr(Params.ToLine)), '',
     'code', Params.Code, '', 'inclass', Params.InClass, '',
     'visibility', Params.Visibility, '', 'visible', IfThen(Params.Visible, 'true'), '',
     'confirm', IfThen(Params.Confirm, 'true'), '', 'section', Params.Section, ''],
    Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_EDIT_NO_VA_CON_MODO_FMT, [Sobra, Modo, Modo, Suyos]) + VaCon);
  if Params.Edits.Trim <> '' then
  begin
    Result := WriteTargetDenied(Params.Path);
    if Result <> '' then
      Exit;
    // lo que el lector del IDE dice del form escrito, ya FUERA del cerrojo
    // (AvisosDelLector: DSGN-061 de la 1.20), y los colores sin alfa que la
    // edicion trae: con el texto de antes (V154 de la 1.23.1)
    var Antes := TextoAntesDeEditar(Params.Path);
    Exit(ConAvisosDelLector(ApplyEdits(TPath.GetFullPath(Params.Path), Params.Edits), Params.Path, Antes, Desde));
  end;
  // ADDUSES: la clausula la escribe el motor de clausulas (Lsp.ProjectUnits),
  // el mismo del .dpr y el .dpk; aqui solo la jaula y el reparto de nombres.
  if Params.AddUses.Trim <> '' then
  begin
    Result := WriteTargetDenied(Params.Path);
    if Result <> '' then
      Exit;
    Exit(AddUsesSegunSuForm(TPath.GetFullPath(Params.Path), NombresDeUnidades(Params.AddUses), Params.Section));
  end;
  if Params.RemoveUses.Trim <> '' then
  begin
    Result := WriteTargetDenied(Params.Path);
    if Result <> '' then
      Exit;
    Exit(RemoveUsesFromUnit(TPath.GetFullPath(Params.Path), NombresDeUnidades(Params.RemoveUses), Params.Section));
  end;
  // un ancla de VARIAS lineas es un BLOQUE: la tanda de una entrada, como en
  // edits (Lsp.Patch.TandaDeUnBloque, EDIT-001 de la 1.20)
  var Negativa: string;
  var Tanda := TandaDeUnBloque(Params.Old, Params.New, Params.Fragment, Params.AtLine,
    Params.ToLine, Params.Delete, Negativa);
  if Negativa <> '' then
    Exit(Negativa);
  if Tanda <> '' then
  begin
    Result := WriteTargetDenied(Params.Path);
    if Result <> '' then
      Exit;
    var Antes := TextoAntesDeEditar(Params.Path);
    Exit(ConAvisosDelLector(ApplyEdits(TPath.GetFullPath(Params.Path), Tanda), Params.Path, Antes, Desde));
  end;
  A := Default(TPatchArgs);
  A.Path := Params.Path;
  A.OldLine := Params.Old;
  A.NewText := Params.New;
  // old dado con new vacio = dejar la linea en blanco: UNA regla, en Lsp.Patch (D7)
  SignificadoDeOldNew(Params.Old, Params.New, A.HasOld, A.HasNew);
  A.AtLine := Params.AtLine;
  A.ToLine := Params.ToLine;
  A.DeleteLine := Params.Delete;
  A.Fragment := Params.Fragment;
  A.Insert := SinMayusculas(Params.Insert.Trim);
  A.Code := Params.Code;
  A.ClassName_ := Params.InClass;
  A.Visibility := Params.Visibility;
  A.Visible := Params.Visible;
  A.Restore := Params.Restore;
  A.Confirm := Params.Confirm;
  // ExecutePatch suelta el cerrojo al volver: el lector, despues
  var Antes := TextoAntesDeEditar(Params.Path);
  Result := ConAvisosDelLector(ExecutePatch(A), Params.Path, Antes, Desde);
end;

initialization
  TMCPRegistry.RegisterTool('delphi_read',
    function: IMCPTool begin Result := TDelphiReadTool.Create; end);
  TMCPRegistry.RegisterTool('delphi_edit',
    function: IMCPTool begin Result := TDelphiPatchTool.Create; end);

end.
