unit Mcp.Tools.Help;

// delphi_help: the map an agent arriving cold does not have.
//
// Measured 2026-08-25, in an agent's own words after doing a real job through
// nothing but this server: "no hay forma de preguntarle al servidor como se
// usa". Forty tools is a lot of surface; tools/list answers with every schema
// at once (about 14k tokens) and answers the question "what exists", not the
// question an agent actually has, which is "what do I use for THIS, and what
// are the house rules". Both of those cost calls, and calls cost context.
//
// Three commands, all read-only and all cheap:
//   tasks       (default) task -> tool, one line each
//   tool        one tool: its full description and its parameters
//   conventions the rules that are the same for every tool (paths, the jail,
//               anchored editing, backups, encodings)
//
// Deliberately NOT a duplicate of tools/list: this is the shortcut, not the
// catalogue. Whatever a tool's own description says is authoritative; this
// only points at it.

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts;

type
  TDelphiHelpParams = class
  private
    FCommand: string;
    FName: string;
  public
    [SchemaDescription(SP_HELP_COMMAND)]
    property Command: string read FCommand write FCommand;
    [SchemaDescription(SP_HELP_NAME)]
    property Name: string read FName write FName;
  end;

  TDelphiHelpTool = class(TMCPToolBase<TDelphiHelpParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiHelpParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.StrUtils,
  System.Math,
  System.Generics.Collections, // TArray.Sort: los nombres de las tools, en orden
  System.JSON,
  MCPServer.Registration,
  Lsp.Guard, // ParametroQueNoVa: lo que no es del comando
  Lsp.Pascal, // EditDistance
  Lsp.Settings, // IsReadOnlyNow
  Lsp.PuertaDeLaLlamada; // ToolHiddenFromList: la tabla dice lo que tools/list anuncia

constructor TDelphiHelpTool.Create;
begin
  inherited;
  FName := 'delphi_help';
  FDescription := SD_HELP;
end;

function OneTool(const AName: string): string; forward;

// (EditDistance, Levenshtein: vive en Lsp.Pascal desde la 1.17.0, cuando
// delphi_designer set la necesito para la propiedad casi bien escrita)

{ Las tools que tools/list anuncia a ESTA sesion (el mismo filtro,
  ToolHiddenFromList): las negativas de command=tool listaban el registro
  entero, y en un workspace sin vault ofrecian vault_* como "las que hay"
  (Hermes, validacion previa de la 1.20). }
function NombresVisibles: TArray<string>;
begin
  Result := [];
  for var T in TMCPRegistry.GetToolNames do
    if not ToolHiddenFromList(T) then
      Result := Result + [T];
  // en orden alfabetico: salian en el del registro y en HELP-007 no se
  // encontraba una (menor del test completo de Hermes con qwen4-35b, 1.32)
  TArray.Sort<string>(Result);
end;

{ Por que no se anuncia una tool sin nada declarado a donde ir (moSinDestino):
  la clave que la abre. Cada una por su nombre: con un else, delphi_db (1.29)
  habria dicho la clave del escritorio, y delphi_api la de las bases. Por LA
  tabla de la puerta (ClaveQueAbreLaTool): los nombres estaban aqui otra vez
  (B12 del revisor del paisaje de la 1.29). }
function SinDestinoDe(const ATool: string): string;
begin
  Result := ClaveQueAbreLaTool(ATool);
end;

{ One tool in full: what tools/list would say about it, alone. }
function OneTool(const AName: string): string;
var
  Tool: IMCPTool;
  Ret: TJSONObject;
  Schema: TJSONObject;
  Names: TArray<string>;
  N, Close, BestName: string;
begin
  N := SinMayusculas(AName.Trim).Replace(' ', '_').Replace('-', '_');
  if (N <> '') and not N.StartsWith('delphi_') and not N.StartsWith('vault_') then
    N := 'delphi_' + N;
  if not TMCPRegistry.HasTool(N) then
  begin
    // Say which ones DO exist rather than just "no": a wrong guess about a
    // tool name should cost one call, not three.
    Close := '';
    Names := NombresVisibles;
    for var Cand in Names do
      if (N <> '') and (Cand.Contains(N) or N.Contains(Cand)) then
        Close := Close + IfThen(Close <> '', ', ', '') + Cand;
    // Substring matching finds "buil" but not "delphi_edt", and a slip of one
    // letter on a name you almost got right is the commonest miss there is
    // (field round 10). When ONE name is closer than every other, that is
    // what was meant: answer it and say so, instead of handing back a list
    // and charging another call for the obvious.
    // EL mas parecido de la casa (Lsp.Pascal): este bucle era su copia
    // (revision de la 1.17.0)
    BestName := ElMasParecido(N, Names, 1);
    if BestName <> '' then
      Exit(MsgFmt(SN_HELP_ASSUMED_FMT, [AName.Trim, BestName]) + #10 +
        OneTool(BestName));
    if Close = '' then
      for var Cand in Names do
        if EditDistance(N, Cand) <= 2 then
          Close := Close + IfThen(Close <> '', ', ', '') + Cand;
    if Close = '' then
      Exit(MsgFmt(SR_HELP_NO_TOOL_ALL_FMT,
        [AName.Trim, string.Join(', ', Names)]));
    Exit(MsgFmt(SR_HELP_NO_TOOL_FMT, [AName.Trim, Close]));
  end;
  // una que ESTA sesion no puede usar no se describe como si pudiera: la
  // llamada se negaria (V199 de la 1.23.1). La de un perfil si: sigue llamable
  case MotivoToolOculta(N) of
    moCredencialLectura:
      Exit(MsgFmt(SR_HELP_TOOL_NO_DISPONIBLE_FMT, [N, MsgText(SF_HELP_TASKS_SOLO_LECTURA)]));
    moSinVault:
      Exit(MsgFmt(SR_HELP_TOOL_NO_DISPONIBLE_FMT, [N, MsgText(SF_HELP_TASKS_SIN_VAULT)]));
    moVaultLectura:
      Exit(MsgFmt(SR_HELP_TOOL_NO_DISPONIBLE_FMT, [N, MsgText(SF_HELP_TASKS_VAULT_LECTURA)]));
    moSinDestino:
      Exit(MsgFmt(SR_HELP_TOOL_NO_DISPONIBLE_FMT, [N, MsgFmt(SF_HELP_TASKS_SIN_DESTINO_FMT,
        [SinDestinoDe(N)])]));
  end;
  Tool := TMCPRegistry.CreateTool(N);
  Ret := TJSONObject.Create;
  try
    Ret.AddPair('tool', N);
    Ret.AddPair('description', Tool.Description);
    // GetInputSchema BUILDS a fresh object on every call, so the caller owns
    // it: hand it straight to the result (which frees it) instead of cloning
    // and leaking the original.
    Schema := Tool.InputSchema;
    if Assigned(Schema) then
      Ret.AddPair('parameters', Schema);
    Ret.AddPair('note', MsgText(SN_HELP_TOOL_NOTE));
    Result := Ret.ToJSON;
  finally
    Ret.Free;
  end;
end;

function TDelphiHelpTool.ExecuteWithParams(const Params: TDelphiHelpParams): string;
var
  Cmd: string;
begin
  Cmd := SinMayusculas(Params.Command.Trim);
  if (Cmd = '') and (Params.Name.Trim <> '') then
    Cmd := 'tool'; // name given, intent obvious
  if Cmd = '' then
    Cmd := 'tasks';
  // lo que no es del comando se dice (Lsp.Guard.ParametroQueNoVa), como en las
  // demas tools de varios comandos: name con conventions se ignoraba en
  // silencio (20-oct-2026). Los alias, con lo suyo
  var Suyos, VaCon: string;
  var Sobra := ParametroQueNoVa(Cmd, ['tasks', '', 'task', '', 'index', '',
      'conventions', '', 'rules', '', 'reglas', '', 'tool', 'name', 'tools', 'name'],
    ['name', Params.Name, ''], Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_HELP_NO_VA_CON_COMANDO_FMT, [Sobra, Cmd, Cmd, Suyos, VaCon]));
  if MatchText(Cmd, ['tasks', 'task', 'index']) then
  begin
    // las filas del vault, las que tools/list anuncia a ESTE workspace: se le
    // pregunta al mismo filtro (ToolHiddenFromList), no se repite su regla -
    // repetida, no siguio a la de la credencial de solo lectura (revision del
    // 6-oct-2026)
    Result := MsgFmt(SN_HELP_TASKS, [IfThen(not ToolHiddenFromList('vault_read'),
      MsgText(SF_HELP_TASKS_VAULT_LEER) + IfThen(not ToolHiddenFromList('vault_append'),
      MsgText(SF_HELP_TASKS_VAULT_ESCRIBIR), ''), '')]);
    // y a una credencial de solo lectura, lo mismo que tools/list: las de
    // escritura no se le anuncian, y la tabla se las nombraria
    if IsReadOnlyNow then
      Result := Result + MsgText(SF_HELP_TASKS_SOLO_LECTURA);
    // y lo que falta y POR QUE, con la misma regla (MotivoToolOculta): sin
    // decirlo, un agente conto 37 tools donde la documentacion dice 42 y creyo
    // que se habian fusionado (Hermes, validacion de la 1.16.0: la VM no
    // declara vault). vault_read se pregunta aunque no este registrada: sin
    // vault en ningun workspace no se registra, y es justo cuando falta.
    case MotivoToolOculta('vault_read') of
      moSinVault: Result := Result + MsgText(SF_HELP_TASKS_SIN_VAULT);
    else
      if MotivoToolOculta('vault_append') = moVaultLectura then
        Result := Result + MsgText(SF_HELP_TASKS_VAULT_LECTURA);
    end;
    var PorPerfil := '';
    var SinDestino := '';
    for var T in TMCPRegistry.GetToolNames do
      case MotivoToolOculta(T) of
        moPerfil: PorPerfil := PorPerfil + IfThen(PorPerfil <> '', ', ', '') + T;
        moSinDestino: SinDestino := SinDestino + IfThen(SinDestino <> '', ', ', '') + SinDestinoDe(T);
      end;
    if SinDestino <> '' then
      Result := Result + MsgFmt(SF_HELP_TASKS_SIN_DESTINO_FMT, [SinDestino]);
    if PorPerfil <> '' then
      Result := Result + MsgFmt(SF_HELP_TASKS_PERFIL_FMT, [PorPerfil]);
  end
  else if MatchText(Cmd, ['conventions', 'rules', 'reglas']) then
    Result := MsgText(SN_HELP_CONVENTIONS)
  else if MatchText(Cmd, ['tool', 'tools']) then
  begin
    if Params.Name.Trim = '' then
      Exit(MsgText(SR_HELP_NEED_NAME) + #10#10 +
        string.Join(', ', NombresVisibles));
    Result := OneTool(Params.Name);
  end
  else
    Result := MsgText(SR_HELP_CMD);
end;

initialization
  TMCPRegistry.RegisterTool('delphi_help',
    function: IMCPTool begin Result := TDelphiHelpTool.Create; end);

end.
