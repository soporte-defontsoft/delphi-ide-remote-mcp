unit Bat.DocsStatic;

{ Static docs gate - NO server executable needed (hermes' P2.10: the old
  docs battery mixed static checks with launching the EXE, so a Linux CI box
  failed before checking a single doc).

  The tool census comes from docs/CAPABILITIES.json (the generated manifest).
  The LIVE battery (test_docs_consistency.py) keeps proving that the manifest
  matches the real tools/list of the built exe; this one proves the DOCS match
  the manifest. It needs no server, but it needs Windows: it imports
  mcp_cliente, which imports winreg (A15 of the external audit of 1.35):

    - every "N tools" / "N core tools" / "the other N" figure in README.md;
    - every manifest tool has its section in docs/TOOLS.md, and none extra;
    - CHANGELOG's newest entry matches src/Lsp.Texts.pas SERVER_VERSION;
    - CHANGELOG.md holds only the minor line in course, and its index links
      every docs/changelog/*.md (and nothing that does not exist);
    - tests/ compiles without SyntaxWarnings (Python 3.12+ escape hygiene).

  De tests\python\test_docs_static.py. }

interface

implementation

uses
  Bat.Autocontrol, System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDocsStatic = class(TPrueba)
  strict private
    function Constante(const ATextos, ANombre: string): string;
    function DeEsa(const ADice, APublicada: string): Boolean;
    function EnLosQue(const AFicheros, ANombres: TArray<string>): TArray<string>;
    function ElArnes(const ANombre: string; out ACodigo: Integer): string;
  public
    procedure Mide; override;
  end;

{ El valor de esa constante de Lsp.Texts, tal como esta escrito. }
function TDocsStatic.Constante(const ATextos, ANombre: string): string;
begin
  var M := TRegEx.Match(ATextos, '^  ' + TRegEx.Escape(ANombre) + ' =\r?\n(.*?);\r?$', [roMultiLine, roSingleLine]);
  Result := (if M.Success then M.Groups[1].Value else '');
end;

{ Lo que dice el servidor frente a la ultima PUBLICADA que dice un documento: la misma, o - una candidata, 1.39.0-r2 - una
  posterior. Publicar con ese apellido no lo deja release_check. }
function TDocsStatic.DeEsa(const ADice, APublicada: string): Boolean;

  function Num(const A: string): string;
  begin
    Result := '';
    for var N in Todas(A.Split(['-'])[0], '\d+') do
      Result := Result + Format('%.6d', [StrToInt(N)]);
  end;

begin
  if TRegEx.IsMatch(ADice, '^\d+\.\d+\.\d+-r\d+$') then
    Result := CompareStr(Num(ADice), Num(APublicada)) > 0
  else
    Result := (ADice <> '') and (ADice = APublicada);
end;

{ De esos ficheros, los que llevan alguno de esos nombres, en UTF-8 o en UTF-16. }
function TDocsStatic.EnLosQue(const AFicheros, ANombres: TArray<string>): TArray<string>;
begin
  Result := LosQue(AFicheros, function(const F: string): Boolean
    begin
      Result := NombraAlguno(Crudo(Repo + '\' + F.Replace('/', '\')), ANombres);
    end);
end;

{ Lo que dice este mismo programa al correr una bateria de Bat.Autocontrol. }
function TDocsStatic.ElArnes(const ANombre: string; out ACodigo: Integer): string;
begin
  var S := Ejecuta([ParamStr(0), ExeBajoPrueba, '--una', ANombre], '', nil, 60);
  ACodigo := S.Codigo;
  Result := S.Texto;
end;

procedure TDocsStatic.Mide;
var
  Codigo: Integer;
begin
  var CapPath := Repo + '\docs\CAPABILITIES.json';
  Check('docs/CAPABILITIES.json existe', Existe(CapPath));
  if not Existe(CapPath) then
    Exit;
  var Cap := TJson.De(TextoUtf8(CapPath));
  var Tools_ := Ordena(Cap['toolNames'].Textos);
  var Total := Length(Tools_);
  var VaultTools := LosQue(Tools_, function(const T: string): Boolean
    begin
      Result := T.StartsWith('vault_');
    end);
  var Core := Total - Length(VaultTools);
  var LspBacked := Length(Cap['lspBacked'].Textos);
  Check('manifest coherente consigo mismo', (Total > 0) and (Cap['tools'].Num = Total) and (Cap['coreTools'].Num = Core) and
    (Cap['optionalTools'].Num = Length(VaultTools)), Dice([Cap['tools'].Txt, Cap['coreTools'].Txt, Cap['optionalTools'].Txt]));
  // README
  var Readme := TextoUtf8(Repo + '\README.md');
  for var M in Todas(Readme, '\b(\d+) tools\b') do
    Check(Format('README "%d tools" == %d del manifest', [StrToInt(M), Total]), StrToInt(M) = Total);
  for var M in Todas(Readme, '\b(\d+) core tools\b') do
    Check(Format('README "%d core tools" == %d', [StrToInt(M), Core]), StrToInt(M) = Core);
  for var M in Todas(Readme, 'the other (\d+)\b') do
    Check(Format('README "the other %d" cuadra', [StrToInt(M)]), (StrToInt(M) = Total - LspBacked) or (StrToInt(M) = Core - LspBacked));
  Check(Format('README nombra los %d vault_* como opcionales', [Length(VaultTools)]), (VaultTools <> nil) and
    Readme.Contains(Format('%d optional `vault_*`', [Length(VaultTools)])), Junta(VaultTools));
  // lo que se publica no nombra proyectos internos nuestros (David, 21 y 30-oct-2026): UNA lista privada (una bateria publica no
  // puede nombrarlos), sobre TODO lo versionado; sin ella, no se mide
  var Lista_ := UnoUOtro(GetEnvironmentVariable('DELPHI_MCP_NOMBRES_INTERNOS'),
    'D:\Vaults\AI-Memory\projects\lsp-mcp-server\nombres-internos.txt');
  var Versionados := LosQue(Lineas(Haz(['git', '-C', Repo, 'ls-files']).Texto), function(const F: string): Boolean
    begin
      Result := (F <> '') and TFile.Exists(Repo + '\' + F.Replace('/', '\'));
    end);
  Exige(Length(Versionados) > 100, 'git no da los ficheros del repo');
  if TFile.Exists(Lista_) then
  begin
    var Internos := LosQue(Cada(Lineas(TextoUtf8(Lista_)), function(N: string): string
      begin
        Result := N.Trim.ToLower;
      end), function(const N: string): Boolean
      begin
        Result := N <> '';
      end);
    var Nombrados := EnLosQue(Versionados, Internos);
    Check(Format('lo versionado no nombra proyectos internos nuestros (%d nombres, %d ficheros)', [Length(Internos), Length(Versionados)]),
      (Internos <> nil) and (Nombrados = nil), Junta(Nombrados));
  end
  else
    Writeln('NOTA: sin la lista privada de nombres internos no se mide que el repo no los nombre');
  // ...ni una direccion de la red en lo que se lee (192.0.2.x es la de los ejemplos)
  var LasIp := LosQue(Versionados, function(const F: string): Boolean
    begin
      Result := TRegEx.IsMatch(Crudo(Repo + '\' + F.Replace('/', '\')), '192\.168\.\d+\.\d+');
    end);
  Check('lo versionado no lleva direcciones de la red (192.168.x.x)', LasIp = nil, Junta(LasIp));
  // ...ni el usuario de Windows de quien la pasa (David, 3-nov-2026: "no me gusta")
  var Usuario := UsuarioDeWindows;
  var ConUsuario := EnLosQue(Versionados, Usuario);
  Check('lo versionado no lleva el usuario de Windows de quien la pasa', (Usuario <> nil) and (ConUsuario = nil), Junta(ConUsuario));
  // TOOLS.md
  var Toolsmd := TextoUtf8(Repo + '\docs\TOOLS.md');
  var Documented := Menos(Todas(Toolsmd, '(?m)^### `([a-z_]+)`'), nil);
  Check('TOOLS.md documenta TODAS las tools del manifest', Menos(Tools_, Documented) = nil, Junta(Menos(Tools_, Documented)));
  Check('TOOLS.md no documenta tools inexistentes', (Documented <> nil) and (Menos(Documented, Tools_) = nil),
    Junta(Menos(Documented, Tools_)));
  // CHANGELOG vs SERVER_VERSION. Con una linea nueva recien abierta (solo [Unreleased]) la version mas reciente es la primera de la
  // linea anterior, entera en docs/changelog/<linea>.md: el primer enlace de "Earlier versions" (21-oct-2026)
  var Texts := TextoUtf8(Repo + '\src\Server\Lsp.Texts.pas');
  var Dice_ := TRegEx.Match(Texts, 'SERVER_VERSION = ''([^'']+)''').Groups[1].Value;
  var Ch := TextoUtf8(Repo + '\CHANGELOG.md');
  var Fechadas := Todas(Ch, '(?m)^## \[([^\]]+)\] - ');
  var Indice := Todas(Ch, '(?m)^- \[[^\]]+\]\((docs/changelog/[^)]+)\)');
  if (Fechadas = nil) and (Indice <> nil) then
    Fechadas := Todas(TextoUtf8(Repo + '\' + Indice[0].Replace('/', '\')), '(?m)^## \[([^\]]+)\] - ');
  var Ultima := string.Join('', Copy(Fechadas, 0, 1));
  Check(Format('CHANGELOG mas reciente == SERVER_VERSION, o una candidata de la que viene (%s)', [Dice_]), DeEsa(Dice_, Ultima),
    Dice([Dice_, Ultima]));
  // el badge de descarga del README es ESTATICO desde la 1.20.0 (el dinamico pintaba un error cuando se le agotaban los permisos).
  // La version escrita es una copia: este check la ata a SERVER_VERSION en el ritual
  var Badge := string.Join('', Copy(Todas(Readme, 'img\.shields\.io/badge/download-v([0-9.]+)-'), 0, 1));
  Check(Format('el badge de descarga del README == SERVER_VERSION, o una candidata de la que viene (%s)', [Dice_]), DeEsa(Dice_, Badge),
    Dice([Dice_, Badge]));
  // CHANGELOG por linea menor: lleva SOLO la linea menor en curso; cada linea anterior vive entera en docs/changelog/<linea>.md y el
  // indice del final la enlaza (David, 9-oct-2026). [Unreleased] no lleva fecha y no cuenta. Una candidata, 1.39.0-r2, no ha
  // abierto su linea: la anterior sale de aqui al publicar
  var LaDe := (if Dice_.Contains('-') then Ultima else Dice_);
  var Linea := string.Join('.', Copy(LaDe.Split(['.']), 0, 2));
  var Ajenas := LosQue(Todas(Ch, '(?m)^## \[([^\]]+)\] - '), function(const V: string): Boolean
    begin
      Result := string.Join('.', Copy(V.Split(['.']), 0, 2)) <> Linea;
    end);
  Check(Format('CHANGELOG.md solo lleva la linea en curso (%s); las anteriores, en docs/changelog', [Linea]), Ajenas = nil, Junta(Ajenas));
  var Faltan := LosQue(Indice, function(const F: string): Boolean
    begin
      Result := not Existe(Repo + '\' + F.Replace('/', '\'));
    end);
  var SinIndice := Menos(Cada(Ficheros(Repo + '\docs\changelog', '*.md'), function(F: string): string
    begin
      Result := 'docs/changelog/' + ExtractFileName(F);
    end), Indice);
  Check('el indice del CHANGELOG enlaza cada docs/changelog/*.md y cada enlace existe', (Indice <> nil) and (Faltan = nil) and
    (SinIndice = nil), Dice(['faltan', Junta(Faltan), 'sin indice', Junta(SinIndice)]));
  // get-sdk: una vez por MAQUINA destino, y quien dice si ya esta. 1.20.1: los textos daban el paso ("get-sdk once") sin nombrar la
  // llamada que dice si ya esta hecho; Hermes lo repitio el 14-oct con el SDK ya traido
  var SkillMd := TextoUtf8(Repo + '\skills\SKILL.md');
  for var Donde in ['SD_PASERVER', 'SP_BUILD_PLATFORM', 'SKILL.md'] do
  begin
    var T := (if Donde = 'SKILL.md' then Copy(SkillMd, SkillMd.IndexOf('`get-sdk`') + 1, 400) else Constante(Texts, Donde));
    var Plano := TRegEx.Replace(T, '''\s*\+\s*''', '').Replace('''''', '''');
    Check(Format('get-sdk en %s: una vez por maquina destino (no por proyecto) y command=platforms dice si ya esta', [Donde]),
      Plano.Contains('get-sdk') and Plano.Contains('platforms') and Plano.Replace(#13, '').Replace(#10, ' ').Contains('not per project'),
      Copy(Plano, 1, 300));
  end;
  // settings.example.ini vs docs/CONFIGURATION.md: toda seccion y toda clave ACTIVA del ejemplo, en la referencia (2026-09-01: la
  // documentacion forma parte de cada actualizacion). Por PALABRA: 'Roots' se encontraba dentro de 'ReadOnlyRoots' y una clave sin
  // documentar pasaba (18-oct-2026)
  var ConfigMd := TextoUtf8(Repo + '\docs\CONFIGURATION.md');
  var Need: TArray<string> := nil;
  for var Ln in Lineas(TextoUtf8(Repo + '\settings.example.ini')) do
  begin
    var M := TRegEx.Match(Ln.Trim, '^\[([A-Za-z0-9_.<>]+)\]');
    if M.Success then
      Need := Need + [M.Groups[1].Value.Split(['.'])[0]]
    else
    begin
      M := TRegEx.Match(Ln.Trim, '^([A-Za-z][A-Za-z0-9_]*)=');
      if M.Success then
        Need := Need + [M.Groups[1].Value];
    end;
  end;
  var MissingCfg := LosQue(Menos(Need, nil), function(const K: string): Boolean
    begin
      Result := not TRegEx.IsMatch(ConfigMd, '\b' + TRegEx.Escape(K) + '\b');
    end);
  Check('docs/CONFIGURATION.md menciona TODA seccion y clave activa de settings.example.ini (regla: la documentacion forma parte de cada ' +
    'actualizacion)', (Need <> nil) and (MissingCfg = nil), Junta(MissingCfg));
  // (en Python hay aqui una mas: que las baterias en Python compilen sin avisos. Las de Delphi las compila el proyecto)
  // el veredicto del arnes: una bateria que no mide nada no sale verde (26-sep-2026). Se prueba con las de Bat.Autocontrol
  var Sale := ElArnes(AUTO_VACIA, Codigo);
  Check('arnes: una bateria con 0 checks sale ROJA', (Codigo = 1) and Sale.Contains('FAIL'), Cola(Sale, 200));
  Sale := ElArnes(AUTO_DICHA, Codigo);
  Check('arnes: ...salvo que diga por que (sin_checks), y lo deja escrito', (Codigo = 0) and SinChecksDe(Sale), Cola(Sale, 200));
  // ...y lo dice TAMBIEN con checks ya contados: un autocontrol antes del salto se comia el motivo, y la bateria que salto lo que
  // venia a medir salia verde sin decirlo (E02 de la auditoria diferencial de la 1.36.1)
  Sale := ElArnes(AUTO_CON_UNO, Codigo);
  Check('arnes: ...y con checks ya contados tambien dice por que salto (E02 de la 1.36.1)', (Codigo = 0) and SinChecksDe(Sale) and
    Sale.Contains('se salta el resto'), Cola(Sale, 200));
  Check('arnes: la marca se LEE como se escribe (una linea que empieza por ella), no en cualquier parte: una respuesta que la citase ' +
    'no vale', SinChecksDe('x'#10 + SIN_CHECKS + ' motivo'#10) and not SinChecksDe('  PASS algo que cita ' + SIN_CHECKS + ' por dentro'), '');
end;

initialization
  Apunta('docs_static', 'docs static', TDocsStatic, True);

end.
