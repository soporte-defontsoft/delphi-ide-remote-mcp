unit Bat.DocsConsistency;

{ Docs-vs-reality battery (v0.50.0-beta): the numbers the docs claim must
  match what tools/list actually returns. Field 2026-08-24: an external review
  found the README still saying 29/28 tools while the server registered 36 -
  not a server bug, but it paints the project wrong. This battery makes that
  drift a test failure.

  Checks:
    - every "N tools" figure in EVERY versioned .md that describes the server as it is
      (README, QUICKSTART, the READMEs of src, ROADMAP...; the history is declared below),
      and every "N core tools" / "the other N" figure in README.md;
    - every tool has its "### `name`" section in docs/TOOLS.md, and none extra;
    - docs/CAPABILITIES.json (the generated manifest) matches tools/list.

  De tests\python\test_docs_consistency.py. }

interface

implementation

uses
  Bat.ToolsMd, System.SysUtils, System.JSON, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDocsConsistency = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

const
  LSP_BACKED: TArray<string> = ['delphi_symbols', 'delphi_definition', 'delphi_hover', 'delphi_completion', 'delphi_signature',
    'delphi_diagnostics', 'delphi_references', 'delphi_rename_symbol'];
  { Declarado (solo encoge): un campo de una RESPUESTA que se escribe asi y coincide con un parametro. nonVisual: la lista de no
    visuales de la respuesta de preview (DSGN-069). }
  CAMPOS_DE_RESPUESTA: TArray<string> = ['nonVisual'];
  { "N tools" en todos los .md de hoy, salvo la HISTORIA, declarada aqui y que solo encoge: lo que cuenta lo que habia en una
    version pasada no se reescribe. REVIEW-2026-08, foto de la 0.56.0-beta; TOOL-DESCRIPTIONS, tablas medidas de cada pasada. }
  HISTORIA: TArray<string> = ['CHANGELOG.md', 'docs/changelog/', 'docs/REVIEW-2026-08.md', 'docs/TOOL-DESCRIPTIONS.md'];

function TDocsConsistency.SitioDelExe: string;
begin
  Result := '';
end;

procedure TDocsConsistency.Mide;
begin
  var Vault := Base + '\vault';
  CreaCarpeta(Vault);
  EscribeDos(Vault + '\MEMORY.md', '# MEMORY'#10);
  // la superficie ENTERA: con vault que se escribe, y con destinos para delphi_adb y delphi_desktop (B10 de la 1.28)
  Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'] + DestinosDeclarados, 60, '', '', 'docs');
  var Full := TJson.De(Srv.Entera('tools/list'))['result']['tools'].Lista;
  var Tools_ := Ordena(Cada(Full, function(const T: TJson): string
    begin
      Result := T['name'].Txt;
    end));
  // la tabla de tareas de delphi_help, la primera llamada que el manual pide
  var Tareas := Llama('delphi_help', ['command', 'tasks']);
  Cierra(Srv);
  var Total := Length(Tools_);
  var VaultTools := LosQue(Tools_, function(const T: string): Boolean
    begin
      Result := T.StartsWith('vault_');
    end);
  var Core := Total - Length(VaultTools);
  var NonLspCore := Core - Length(LSP_BACKED);
  Check('tools/list responde', Total > 0, IntToStr(Total));
  Check('las LSP-backed existen todas', Menos(LSP_BACKED, Tools_) = nil, Junta(Menos(LSP_BACKED, Tools_)));
  // delphi_help tasks (1.10.0): cada tool del servidor sale en la tabla de tareas: una tool que no esta ahi no la encuentra el
  // agente que empieza por donde el manual le dice
  var Fuera := LosQue(Tools_, function(const T: string): Boolean
    begin
      Result := not TRegEx.IsMatch(Tareas, '\b' + T + '\b');
    end);
  Check('delphi_help tasks nombra TODAS las tools de tools/list', Abre(Tareas, SN_HELP_TASKS) and (Fuera = nil), UnoUOtro(Junta(Fuera),
    Copy(Tareas, 1, 200)));
  // ...y COPIAR un fichero tambien sale (delphi_move copy=true): la tabla decia "delete / move (rename) a file", y un agente
  // (Fable 5.2, sesion de otro proyecto, 23-dic-2026) no lo encontro y copio con el sistema de ficheros
  Check('delphi_help tasks dice donde se copia un fichero (delphi_move, que dice copy=true en su descripcion)',
    TRegEx.IsMatch(Tareas, '(?im)^\s*\S.*\bcopy\b.*\.\.\s.*\bdelphi_move\b'), Copy(Tareas, 1, 1200));
  if SinFuentes('lo que dicen los textos del servidor y los .md del repo') then
    Exit;
  // un parametro se nombra como lo publica el esquema (1.32.0): el juez es tools/list. Un texto que nombra un parametro con otras
  // mayusculas (chunkSha256 por chunksha256) hace teclear a un cliente que valida contra el esquema un nombre que no existe.
  // Hermes perdio dos llamadas en delphi_upload en el completo de la 1.32.0. Se miran las palabras camelCase de los literales de
  // Lsp.Texts. No ve (declarado): un nombre que empieza por mayuscula, uno partido entre dos literales, los textos fuera de
  // Lsp.Texts, los parametros ANIDADOS del esquema, ni un texto en minusculas frente a un parametro camelCase.
  var Params: TArray<string> := nil;
  for var T in Full do
    Params := Params + T['inputSchema']['properties'].Textos;
  Params := Menos(Params, nil);
  var EnMinusculas := Menos(Cada(Params, function(P: string): string
    begin
      Result := P.ToLower;
    end), nil);
  var Literales := 0;
  var Mal: TArray<string> := nil;
  var Vistas: TArray<string> := nil;
  var N := 0;
  for var Linea in Lineas(TextoUtf8(Repo + '\src\Server\Lsp.Texts.pas')) do
  begin
    Inc(N);
    for var Lit in Todas(Linea, '''((?:[^'']|'''')*)''') do
    begin
      Inc(Literales);
      for var W in Todas(Lit, '\b[a-z][a-z0-9]*[A-Z][A-Za-z0-9]*\b') do
      begin
        if MatchStr(W, CAMPOS_DE_RESPUESTA) then
          Vistas := Vistas + [W]
        else if MatchStr(W.ToLower, EnMinusculas) and not MatchStr(W, Params) then
          Mal := Mal + [Format('%s:%d', [W, N])];
      end;
    end;
  end;
  Check(Format('ningun texto de Lsp.Texts nombra un parametro con otras mayusculas que tools/list (%d parametros, %d literales)',
    [Length(EnMinusculas), Literales]), (Length(EnMinusculas) > 100) and (Literales > 5000) and (Mal = nil), Junta(Mal));
  // el control positivo: lo declarado lo encuentra EL MISMO escaner dentro de un literal (si dejara de leerlos, el de arriba daria
  // verde en vacio; revisor del diff de la 1.32.0)
  Check('lo declarado lo ve el mismo escaner en un literal y sigue coincidiendo con un parametro', Todos(CAMPOS_DE_RESPUESTA,
    function(const K: string): Boolean
    begin
      Result := MatchStr(K, Vistas) and MatchStr(K.ToLower, EnMinusculas);
    end), Junta(CAMPOS_DE_RESPUESTA));
  var Vigentes := LosQue(Lineas(Haz(['git', '-C', Repo, 'ls-files', '*.md']).Texto), function(const F: string): Boolean
    begin
      Result := (F <> '') and not Alguno(HISTORIA, function(const H: string): Boolean
        begin
          Result := F.StartsWith(H);
        end);
    end);
  Check('hay .md vigentes que mirar (git ls-files)', MatchStr('README.md', Vigentes) and (Length(Vigentes) > 5), Junta(Copy(Vigentes, 0, 8)));
  for var Doc in Vigentes do
    for var M in Todas(TextoUtf8(Repo + '\' + Doc.Replace('/', '\')), '\b(\d+) tools\b') do
      Check(Format('%s "%d tools" == %d reales', [Doc, StrToInt(M), Total]), StrToInt(M) = Total);
  // README
  var Readme := TextoUtf8(Repo + '\README.md');
  for var M in Todas(Readme, '\b(\d+) core tools\b') do
    Check(Format('README "%d core tools" == %d', [StrToInt(M), Core]), StrToInt(M) = Core);
  for var M in Todas(Readme, 'the other (\d+)\b') do
    Check(Format('README "the other %d" cuadra (no-LSP: %d con vault, %d core)', [StrToInt(M), Total - Length(LSP_BACKED), NonLspCore]),
      (StrToInt(M) = Total - Length(LSP_BACKED)) or (StrToInt(M) = NonLspCore));
  Check(Format('README nombra los %d vault_* como opcionales', [Length(VaultTools)]), (VaultTools <> nil) and
    Readme.Contains(Format('%d optional `vault_*`', [Length(VaultTools)])), Junta(VaultTools));
  // TOOLS.md
  var Toolsmd := TextoUtf8(Repo + '\docs\TOOLS.md').Replace(#13#10, #10);
  var Documented := Menos(Todas(Toolsmd, '(?m)^### `([a-z_]+)`'), nil);
  Check('TOOLS.md documenta TODAS las tools', Menos(Tools_, Documented) = nil, Junta(Menos(Tools_, Documented)));
  Check('TOOLS.md no documenta tools inexistentes', (Documented <> nil) and (Menos(Documented, Tools_) = nil),
    Junta(Menos(Documented, Tools_)));
  // ...y el CONTRATO de cada una (description + tabla de parametros) es el bloque que genera scripts/tools_md.py desde tools/list:
  // medido el 28-sep-2026, a mano, 35 de 41 descripciones y 127 parametros decian otra cosa que el servidor
  var SinBloque: TArray<string> := nil;
  var Drift: TArray<string> := nil;
  for var T in Full do
  begin
    var Hoy := BloqueEnElDoc(Toolsmd, T['name'].Txt);
    if Hoy = '' then
      SinBloque := SinBloque + [T['name'].Txt]
    else if Hoy <> BloqueDeTool(T) then
      Drift := Drift + [T['name'].Txt];
  end;
  Check('TOOLS.md: cada tool tiene su bloque de contrato generado (scripts/tools_md.py)', (Full <> nil) and (SinBloque = nil),
    Junta(SinBloque));
  Check('TOOLS.md: ningun bloque de contrato difiere del tools/list vivo (python scripts/tools_md.py)', (Full <> nil) and (Drift = nil),
    Junta(Drift));
  // ...y la cabecera: la columna Required y la lista de alias (A10 y A11 de la auditoria externa de la 1.35); y ningun grupo
  // "(read-write only)" con una tool que no lo es (A18)
  Check('TOOLS.md: el bloque de alias es el que compone scripts/tools_md.py (tabla del fuente + tools/list)',
    AliasEnElDoc(Toolsmd) = BloqueDeAlias(Full), Copy(UnoUOtro(AliasEnElDoc(Toolsmd), 'sin marcas'), 1, 200));
  var Mienten := GruposQueMienten(Toolsmd, Full);
  Check('TOOLS.md: un grupo "(read-write only)" solo tiene tools read-write (_meta.access)', Mienten = nil, Junta(Mienten));
  // el control: el mismo juez ve un grupo que miente (si dejara de leer los grupos, el de arriba daria verde en vacio)
  Check('...y el juez de los grupos ve uno que miente (control)', Iguales(GruposQueMienten('## X  (read-write only)'#10#10 +
    '### `delphi_help`'#10, Full), ['X  (read-write only): delphi_help (read-only)']));
  // CAPABILITIES.json
  var CapPath := Repo + '\docs\CAPABILITIES.json';
  Check('docs/CAPABILITIES.json existe', Existe(CapPath));
  if not Existe(CapPath) then
    Exit;
  var Cap := TJson.De(TextoUtf8(CapPath));
  Check('manifest: total', Cap['tools'].Num = Total, Cap['tools'].Txt);
  Check('manifest: lista identica a tools/list', Iguales(Ordena(Cap['toolNames'].Textos), Tools_), Junta(Menos(Tools_, Cap['toolNames'].Textos)));
  Check('manifest: core/optional', (Cap['coreTools'].Num = Core) and (Cap['optionalTools'].Num = Length(VaultTools)),
    Dice([Cap['coreTools'].Txt, Cap['optionalTools'].Txt]));
  Check('manifest: lspBacked', Iguales(Ordena(Cap['lspBacked'].Textos), Ordena(LSP_BACKED)), Cap['lspBacked'].Txt);
  // el mapa access del manifiesto es el anuncio vivo (nadie lo media; r11c H7)
  var Otras: TArray<string> := nil;
  for var T in Full do
    if Cap['access'][T['name'].Txt].Txt <> T['_meta']['access'].Txt then
      Otras := Otras + [T['name'].Txt];
  Check('manifest: access == _meta.access de tools/list', (Otras = nil) and (Length(Cap['access'].Textos) = Total), Junta(Otras));
end;

initialization
  Apunta('docs_consistency', 'docs consistency', TDocsConsistency);

end.
