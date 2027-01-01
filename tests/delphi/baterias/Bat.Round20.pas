unit Bat.Round20;

{ E2E battery for v0.83.0-beta - hermes' P1.4: tool-surface profiles.

  tools/list measured 62.7k chars / 41 tools (~15k tokens) before an agent had
  done anything - the #1 wall for small models. Opt-in trim, OFF by default:
  [Tools] Profile=reader|coder|full (or env DELPHI_MCP_TOOLS_PROFILE), plus an
  explicit allowlist Only= that overrides the profile. LISTING only: hidden
  tools stay callable - permissions remain the access levels and the jail.
  delphi_help / delphi_messages / delphi_report are always listed.

    T1  default: the whole census listed (no behavior change)
    T2  reader: only the reading/navigation set; edit/build/adb absent; and it
        is exactly what tools/list announces as access read-only (ONE table)
    T3  reader: a HIDDEN tool is still callable (delphi_textedit works)
    T4  coder: everything except adb/paserver/package
    T5  Only= allowlist wins over the profile and keeps the always-set
    T6  unknown profile name hides nothing (fails open, it is not security)

  De tests\python\test_round20.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'bateria-workspace';

type
  TRound20 = class(TPrueba)
  strict private
    procedure Start(out ASale1: string; out ASale2: TCliente; out ASale3: TServidorHttp; const Etiqueta_: string; const ExtraEnv: array of const; const ExtraIni: string = '');
  public
    procedure Mide; override;
  end;

procedure TRound20.Start(out ASale1: string; out ASale2: TCliente; out ASale3: TServidorHttp; const Etiqueta_: string; const ExtraEnv: array of const; const ExtraIni: string = '');
begin
  // Carpeta FIJA por prueba. Antes era hash(entorno) % 1000, y el hash de Python cambia en cada ejecucion: la carpeta tambien.
  var LaBase := OtraCarpeta('round20\' + Etiqueta_);
  var Exe_ := CopiaExe(LaBase, []);
  var Port := PuertoLibre;
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS='];
  Env := Env + ['DELPHI_MCP_ROOTS=' + LaBase];
  // loopback: sin avisos del firewall
  Env := Env + ['DELPHI_MCP_BIND_IP=127.0.0.1'];
  Env := Env + EntornoDe(ExtraEnv);
  // v0.98: o workspace o nada (los perfiles de [Tools] siguen siendo fontaneria global y entran por el entorno igual que
  // antes)
  EscribeDos(LaBase + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, LaBase]) +
    DestinosDeclaradosIni + ExtraIni);
  // espera a que ESCUCHE (antes un sleep fijo de 2,3 s: con la maquina cargada la puerta de release salio roja por eso,
  // 26-sep-2026)
  var Proc := ArrancaHttp(Port, Env, Exe_);
  ASale1 := LaBase;
  ASale2 := Cliente(Port, TOKEN);
  ASale3 := Proc;
end;

procedure TRound20.Mide;
begin
  // el contrato a mano (segunda barrera): delphi_components lee y faltaba en la lista del servidor, que ahora es la tabla de
  // accesos (depuracion de la 1.23)
  var Reader: TArray<string> := ['delphi_read', 'delphi_list', 'delphi_search', 'delphi_symbols', 'delphi_definition',
    'delphi_hover', 'delphi_signature', 'delphi_completion', 'delphi_diagnostics', 'delphi_references', 'delphi_projects',
    'delphi_installs', 'delphi_workspace', 'delphi_fetch', 'delphi_help', 'delphi_messages', 'delphi_report', 'vault_read',
    'vault_search', 'delphi_docs', 'delphi_components'];
  var Deploy: TArray<string> := ['delphi_adb', 'delphi_paserver', 'delphi_package'];
  // T1 default (the test jail has no vault, so vault_* are not registered: every expectation below is relative to THIS
  // server's own census)
  var LaBase: string;
  var Cli: TCliente;
  var Proc: TServidorHttp;
  Start(LaBase, Cli, Proc, 't1', []);
  var ALL := ToolsDe(Cli);
  // lo que tools/list anuncia como de solo lectura (_meta.access, de LA tabla)
  var M := TJson.De(Cli.Entera('tools/list'));
  var Leen := Cada(LosQue(M['result']['tools'].Lista, function(const X: TJson): Boolean
begin
  Result := (X['_meta']['access'].Txt = 'read-only');
end), function(const X: TJson): string
begin
  Result := X.Debe('name').Txt;
end);
  Check('T1 sin perfil: el censo completo, con las de escribir dentro', MatchStr('delphi_edit', ALL) and
    MatchStr('delphi_adb', ALL) and (Length(ALL) >= 36), IntToStr(Length(ALL)));
  // T2/T3 reader
  Start(LaBase, Cli, Proc, 't2', ['DELPHI_MCP_TOOLS_PROFILE', 'reader']);
  var Names := ToolsDe(Cli);
  Check('T2 reader: exactamente el conjunto de lectura/navegacion', Mismos(Names, Comunes(Reader, ALL)),
    Dice([Copy(Junta(Names), 1, 400), Copy(Junta(Reader), 1, 400), Copy(Junta(ALL), 1, 400)]));
  Check('T2 reader: lo que tools/list anuncia como read-only, ni mas ni menos', (Leen <> nil) and Mismos(Names, Leen),
    Dice([Copy(Junta(Names), 1, 400), Copy(Junta(Leen), 1, 400)]));
  var R := Cli.Call('delphi_textedit', ['path', LaBase + '\x.txt', 'create', True, 'content', 'x']);
  Check('T3 reader: una tool oculta sigue siendo llamable (no es un permiso)', Abre(R, SK_TEXT_CREADO_ENCODING_FINALES_FMT) or
    Existe(LaBase + '\x.txt'), Copy(R, 1, 160));
  // T4 coder
  Start(LaBase, Cli, Proc, 't4', ['DELPHI_MCP_TOOLS_PROFILE', 'coder']);
  Names := ToolsDe(Cli);
  Check('T4 coder: todo menos el trio de deploy', Mismos(Names, Menos(ALL, Deploy)),
    Dice([Copy(Junta(Names), 1, 400), Copy(Junta(ALL), 1, 400), Copy(Junta(Deploy), 1, 400)]));
  // T5 allowlist
  Start(LaBase, Cli, Proc, 't5', ['DELPHI_MCP_TOOLS_ONLY', 'delphi_read,delphi_search']);
  Names := ToolsDe(Cli);
  Check('T5 Only= gana al perfil y conserva help/messages/report',
    Mismos(Names, ['delphi_read', 'delphi_search', 'delphi_help', 'delphi_messages', 'delphi_report']), Junta(Ordena(Names)));
  // T6 unknown profile
  Start(LaBase, Cli, Proc, 't6', ['DELPHI_MCP_TOOLS_PROFILE', 'marciano']);
  Names := ToolsDe(Cli);
  Check('T6 perfil desconocido no oculta nada (no es seguridad)', Iguales(Names, ALL),
    Dice([Copy(Junta(Names), 1, 400), Copy(Junta(ALL), 1, 400)]));
  // T7 (C6 del revisor del paisaje de la 1.35): el entorno gana al ini TAMBIEN cuando dice full. Con [Tools] Profile=reader en
  // el ini y DELPHI_MCP_TOOLS_PROFILE=full salia reader: 'full' era a la vez el defecto y la marca de "el entorno no dijo
  // nada"
  Start(LaBase, Cli, Proc, 't7', ['DELPHI_MCP_TOOLS_PROFILE', 'full'], '[Tools]'#10'Profile=reader'#10);
  Names := ToolsDe(Cli);
  Check('T7 DELPHI_MCP_TOOLS_PROFILE=full gana a [Tools] Profile=reader: el censo completo (ROJA contra 78a0b9d2: reader)',
    Iguales(Names, ALL), Dice([Copy(Junta(Names), 1, 400), Copy(Junta(ALL), 1, 400)]));
  // ...y el control: sin la variable, el ini manda
  Start(LaBase, Cli, Proc, 't7b', [], '[Tools]'#10'Profile=reader'#10);
  Names := ToolsDe(Cli);
  Check('T7b control: sin DELPHI_MCP_TOOLS_PROFILE, [Tools] Profile=reader del ini', Mismos(Names, Comunes(Reader, ALL)),
    Dice([Copy(Junta(Names), 1, 400), Copy(Junta(Reader), 1, 400), Copy(Junta(ALL), 1, 400)]));
end;

initialization
  Apunta('round20', 'round-20 battery', TRound20);

end.
