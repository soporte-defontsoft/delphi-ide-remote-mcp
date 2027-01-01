unit Bat.WorkspaceTools;

{ E2E battery for delphi_search / delphi_list / delphi_git over MCP stdio.

  De tests\python\test_workspace_tools.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba,
    Bat.Web, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TWorkspaceTools = class(TPrueba)
  strict private
    function Fixed(const Name: string): string;
    function Stat(const T: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TWorkspaceTools.Fixed(const Name: string): string;
begin
  // mc.carpeta empties it even with read-only files (a clone leaves them under .git\objects) and says so if it cannot: the
  // next run must never find a repo already there (git clone refused and three checks quietly stopped running).
  Result := Base + '\' + Name;
  CreaCarpeta(Result);
end;

function TWorkspaceTools.Stat(const T: string): TArray<string>;
begin
  Result := Cada(LosQue(Lineas(T), function(const L: string): Boolean
    begin
      Result := (L.Trim <> '');
    end), function(L: string): string
    begin
      Result := L.Trim;
    end);
end;

{ Lo que suman las filas 'carpeta = cuantos' de una lista; -1 si alguna no es de esas. }
function SumaDe(const AFilas: TJson): Integer;
begin
  Result := 0;
  for var F in AFilas.Textos do
  begin
    var N := StrToIntDef(PrimerGrupo(F, ' = (\d+)$'), -1);
    if N < 0 then
      Exit(-1);
    Inc(Result, N);
  end;
end;

procedure TWorkspaceTools.Mide;
var
  DLeido: TJson;
  D: TJson;
  ILeido: Integer;
  IdentChar: Integer;
  Ln: string;
  MChar: Integer;
  Names: TArray<string>;
  Ok: Boolean;
  ParenChar: Integer;
begin
  // Every scratch folder this battery needs lives under ITS folder, with FIXED names. mkdtemp gave each run a new random path,
  // which scatters leftovers all over %TEMP% and - for anything that opens a port - makes Windows Firewall treat each run as a
  // brand-new program and ask again.
  var Repo_ := Repo;
  // la carpeta del servidor: units, .dproj y Compiled (reorganizacion 24-sep)
  var SRC := Repo_ + '\src\Server';
  // Its OWN copy, in a folder that IS build output by name (Compiled\Win64\ Release): 'list: root explicito DENTRO de build
  // output' lists that folder, not the repo's.
  // La forma de un checkout (rama y .git comun) no condiciona estas pruebas.
  var GITRepo := Base + '\git-fixture';
  Haz(['git', 'init', '-b', 'main', GITRepo]);
  for var I := 0 to 4 do
  begin
    Agrega(GITRepo + '\dato.txt', AUtf8(Format('dato %d'#10, [I]).Replace(#10, #13#10)));
    Haz(['git', '-C', GITRepo, 'add', 'dato.txt']);
    Haz(['git', '-C', GITRepo, '-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid', 'commit', '-m',
      Format('Fixture %d', [I])]);
  end;
  // Explicit git URLs need the operator's allowlist since v0.62 (an arbitrary URL made the SERVER open the connection). The
  // clone check below is about cloning, not about the allowlist, so allow the host it uses. v0.98: sin jaula = solo lectura.
  // Escribe en SU carpeta; el repo lo LEE (busca, lista, el motor), y entra como raiz de solo lectura: con escritura, los
  // vetos de textedit de abajo apuntaban al Lsp.Guard.pas y al .dproj DEL REPO, y si el veto volviera atras la bateria los
  // reescribiria (revisor de baterias de la 1.27)
  // 'servidor' y no 'srv': mas abajo 'srv' es la ficha de delphi_workspace
  Exige(Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_READONLY_ROOTS=' + Repo_, 'DELPHI_MCP_GIT_REMOTES=127.0.0.1'], 90, '', '',
    'ws-battery').Inicio <> '', 'no initialize response');
  // search
  var Sale := Llama('delphi_search', ['root', SRC, 'query', 'RequestWithRetry', 'wholeword', True]);
  try
    D := TJson.Cargado(Sale);
    Ok := (D.Debe('total').Num >= 3) and Alguno(Aciertos(D), function(const H: TJson): Boolean
    begin
      Result := H.Debe('path').Trae('Lsp.Client.pas');
    end);
    Check('search: encuentra en Lsp.Client', Ok, Copy(Sale, 1, 200));
    Check('search: linea 1-based y texto', Todos(Aciertos(D), function(const H: TJson): Boolean
    begin
      Result := (H.Debe('line').Num >= 1) and H.Debe('text').Algo;
    end), '');
  except
    on E: Exception do
    begin
      Check('search: parsea', False, Copy(Sale, 1, 200));
    end;
  end;
  Sale := Llama('delphi_search', ['root', SRC, 'query', 'retry', 'wholeword', True]);
  // search: el texto que devuelve es el REAL, no mojibake Sin BOM no significa CP1252. Darlo por hecho convertia en basura
  // todo fichero UTF-8 sin BOM, y ese texto corrupto es justo el que un agente copia para construir un ancla de delphi_edit
  // (medido el 2026-09-20 buscando en los .md de este repo: cada raya volvia como tres caracteres raros).
  var Enc := Fixed('encodings');
  var U8 := Enc + '\utf8_sin_bom.md';
  var Cp := Enc + '\legacy_cp1252.pas';
  var Texto_ := 'La gestoria envio la accion - con acentos: aeiou ' + 'áéíóúñ — fin';
  // UTF-8 SIN BOM
  Escribe(U8, '# titulo'#10 + Texto_ + #10);
  var CP_2 := 'unit legacy; // la accion se ejecuto: ' + 'áéíóúñ';
  // CP1252 de siempre
  Escribe(Cp, CP_2 + #10'interface'#10'implementation'#10'end.'#10, Ansi);
  var Filas1: TArray<TArray<string>> := [
    ['utf-8 sin BOM', U8, Texto_, 'acentos'],
    ['cp1252 legacy', Cp, CP_2, 'accion']];
  for var Fila in Filas1 do
  begin
    var Nom := Fila[0];
    var Ruta := Fila[1];
    var Esperado := Fila[2];
    var Aguja := Fila[3];
    DLeido := TJson.Cargado(Llama('delphi_search', ['root', Ruta, 'query', Aguja]));
    var Hit := Aciertos(DLeido)[0]['text'];
    var Que := 'search: devuelve el texto real de un fichero ' + Nom;
    var Detalle := Repr(Copy(Hit.Txt, 1, 70)) + ' != ' + Repr(Copy(Esperado, 1, 70));
    if Ruta = Cp then
      Check1252(Que, Hit.Txt = Esperado, Detalle)
    else
      Check(Que, Hit.Txt = Esperado, Detalle);
  end;
  D := TJson.Cargado(Sale);
  var Out2 := Llama('delphi_search', ['root', SRC, 'query', 'retry', 'wholeword', False]);
  var D2 := TJson.Cargado(Out2);
  Check('search: wholeword filtra', D2.Debe('total').Num > D.Debe('total').Num,
    Format('%s vs %s', [D.Debe('total').Txt, D2.Debe('total').Txt]));
  // search: regex=true y el tope de tamano (muros del 4-oct-2026)
  var Rx := Fixed('regex');
  Escribe(Rx + '\URx.pas', Crlf('''
    unit URx;
    interface
    procedure Pinta1;
    procedure PintaDos;
    function Pinta3: Integer;
    implementation
    end.

    '''));
  DLeido := TJson.Cargado(Llama('delphi_search', ['root', Rx, 'query', '^PROCEDURE\s+pinta\d+;', 'regex', True]));
  Check('search regex: casa por linea (^ es el principio de una linea), sin distinguir mayusculas',
    (DLeido['total'].Num = 1) and (Aciertos(DLeido)[0].Debe('text').Txt = 'procedure Pinta1;') and
    (Aciertos(DLeido)[0].Debe('character0').Num = 0), Copy(DLeido.Txt, 1, 300));
  // (revision de la 1.13.0) con pinta\w* wholeword no media nada: \w* acaba siempre en un borde. Un prefijo no es la palabra
  // entera
  DLeido := TJson.Cargado(Llama('delphi_search', ['root', Rx, 'query', 'PINTA\w*', 'regex', True, 'wholeword', True]));
  Check('search regex + wholeword: la palabra entera de lo que caso', DLeido['total'].Num = 3, Copy(DLeido.Txt, 1, 300));
  DLeido := TJson.Cargado(Llama('delphi_search', ['root', Rx, 'query', 'pinta', 'regex', True, 'wholeword', True]));
  Check('search regex + wholeword: un prefijo (pinta de Pinta1) no es la palabra entera', DLeido['total'].Num = 0,
    Copy(DLeido.Txt, 1, 300));
  var R := Llama('delphi_search', ['root', Rx, 'query', 'procedure Pinta1;'#10'procedure PintaDos;']);
  Check('search con una consulta de dos lineas: rechazada, no un total 0 en silencio (SEARCH-008)', Rechazado(R) and
    Es(R, SR_SEARCH_VARIAS_LINEAS), Copy(R, 1, 200));
  R := Llama('delphi_search', ['root', Rx, 'query', '(sin cerrar', 'regex', True]);
  Check('search regex mal escrita: rechazada antes de buscar (SEARCH-004)', Rechazado(R) and
    Es(R, SR_SEARCH_REGEX_INVALID_FMT), Copy(R, 1, 200));
  Escribe(Rx + '\larga.txt', Crlf(StringOfChar('a', 40) + 'b'#10));
  R := Llama('delphi_search', ['root', Rx, 'query', '(a+)+$', 'regex', True, 'pattern', '*.txt']);
  Check('search regex que se dispara: se dice donde y no cuelga el servidor (SEARCH-005)', Rechazado(R) and
    Es(R, SR_SEARCH_REGEX_CARA_FMT) and R.Contains('larga.txt'), Copy(R, 1, 300));
  var Grande := Rx + '\grande.txt';
  EscribeDos(Grande, DupeString(StringOfChar('x', 1023) + #10, 9 * 1024));
  DLeido := TJson.Cargado(Llama('delphi_search', ['root', Rx, 'query', 'x', 'pattern', '*.txt']));
  Check('search: un fichero de mas de 8 MB en la carpeta se salta y se nombra (SEARCH-006)',
    MatchStr('SEARCH-006', Ids(DLeido['bigFilesNote'].Txt)) and DLeido['bigFilesNote'].Trae('grande.txt'),
    Copy(DLeido.Txt, 1, 300));
  R := Llama('delphi_search', ['root', Grande, 'query', 'x']);
  Check('search: ...y nombrado a solas, se dice por que no (SEARCH-007)', Rechazado(R) and Es(R, SR_SEARCH_FICHERO_GRANDE_FMT),
    Copy(R, 1, 200));
  // projects: por paginas Sin paginar, una maquina de trabajo (7025 .dproj) contestaba 82 KB y reventaba el limite del
  // cliente: la tool era inservible sin "root" (medido el 2026-09-20 usando el servidor como agente).
  var P1 := TJson.Cargado(Llama('delphi_projects', ['root', Repo_, 'maxresults', 5]));
  Check('projects: la pagina respeta maxresults', (P1['shown'].Num = 5) and (Length(DeCadaGrupo(P1, 'projects')) = 5),
    P1['shown'].Txt);
  Check('projects: dice que hay mas y por donde seguir', P1['hasMore'].Si and (P1['nextOffset'].Num = 5) and
    P1['note'].Trae('offset=5'), Dice([P1['hasMore'].Txt, P1['nextOffset'].Txt, Copy(P1['note'].Txt, 1, 80)]));
  Check('projects: cuando hay mas, dice en que carpetas estan', P1['byFolder'].EsLista and
    (Length(P1.Debe('byFolder').Lista) >= 1) and (SumaDe(P1['byFolder']) = P1.Debe('total').Num),
  Copy(P1['byFolder'].Txt, 1, 200));
  Check('projects: un proyecto en la propia raiz sale como "." y no como otra carpeta',
    Alguno(P1['byFolder'].Textos, function(const FLeido: string): Boolean
    begin
      Result := FLeido.StartsWith('. = ');
    end), Copy(P1['byFolder'].Txt, 1, 200));
  var P2 := TJson.Cargado(Llama('delphi_projects', ['root', Repo_, 'maxresults', 5, 'offset', 5]));
  Check('projects: la siguiente pagina es OTRA y dice su offset', (P2['offset'].Num = 5) and
    (DeCadaGrupo(P2, 'projects')[0].Debe('path').Txt <> DeCadaGrupo(P1, 'projects')[0].Debe('path').Txt),
    Dice([P2['offset'].Txt, DeCadaGrupo(P2, 'projects')[0].Debe('name').Txt, DeCadaGrupo(P1, 'projects')[0].Debe('name').Txt]));
  var Vistos: TArray<string> := nil;
  var OffLeido := 0;
  var Vueltas := 0;
  while Vueltas < 20 do
  begin
    var Pg := TJson.Cargado(Llama('delphi_projects', ['root', Repo_, 'maxresults', 5, 'offset', OffLeido]));
    Vistos := Vistos + Cada(DeCadaGrupo(Pg, 'projects'), function(const P: TJson): string
    begin
      Result := P.Debe('path').Txt;
    end);
    Inc(Vueltas);
    if not Pg['hasMore'].Si then
      Break;
    OffLeido := Pg.Debe('nextOffset').Num;
  end;
  Check('projects: recorrer nextOffset llega a TODOS y sin repetir', (Length(Vistos) = P1.Debe('total').Num) and
    (Length(SinRepetir(Vistos)) = Length(Vistos)), Format('%d vistos / total %d', [Length(Vistos), P1.Debe('total').Num]));
  var Pd := TJson.Cargado(Llama('delphi_projects', ['root', Repo_]));
  Check('projects: por defecto no vuelca la lista entera', Pd['shown'].Num(0) <= 50, Pd['shown'].Txt);
  // list
  Sale := Llama('delphi_list', ['root', SRC, 'pattern', '*.pas']);
  try
    D := TJson.Cargado(Sale);
    var Fs := DeCadaGrupo(D);
    Names := Cada(Fs, function(const FLeido: TJson): string
    begin
      Result := ExtractFileName(FLeido.Debe('path').Txt);
    end);
    Check('list: unidades presentes', MatchStr('Lsp.Patch.pas', Names) and MatchStr('Lsp.Client.pas', Names),
      Junta(Copy(Names, 0, 10)));
    Check('list: sin artefactos', (Fs <> nil) and not Alguno(Fs, function(const FLeido: TJson): Boolean
    begin
      Result := FLeido.Debe('path').Trae('Win64');
    end), '');
  except
    Check('list: parsea', False, Copy(Sale, 1, 200));
  end;
  // list dirs (explorer mode)
  Sale := Llama('delphi_list', ['root', Repo_, 'dirs', True]);
  try
    D := TJson.Cargado(Sale);
    Names := Cada(DeCadaGrupo(D, 'folders', 'dirs'), function(const FLeido: TJson): string
    begin
      Result := FLeido.Debe('name').Txt;
    end);
    Check('list dirs: carpetas de primer nivel', MatchStr('src', Names) and MatchStr('docs', Names) and
      MatchStr('vendor', Names), Junta(Names));
    Check('list dirs: oculta artefactos', not MatchStr('.git', Names), Junta(Names));
  except
    Check('list dirs: parsea', False, Copy(Sale, 1, 200));
  end;
  // list: artifact filtering is RELATIVE to the root (v0.29) from above, build output stays hidden but the result SAYS so
  Sale := Llama('delphi_list', ['root', SRC, 'pattern', '*.exe']);
  try
    D := TJson.Cargado(Sale);
    Check('list: build output oculto pero DECLARADO (hidden+note)', (D['hidden'].Num(0) >= 1) and
      D['note'].Trae('delphi_package'), Copy(Sale, 1, 200));
  except
    Check('list: parsea (hidden)', False, Copy(Sale, 1, 200));
  end;
  // naming the build-output folder itself as root serves its contents
  var Reldir := ExtractFileDir(ExpandFileName(Exe));
  Sale := Llama('delphi_list', ['root', Reldir, 'pattern', '*.exe']);
  try
    D := TJson.Cargado(Sale);
    Check('list: root explicito DENTRO de build output lista el exe',
      Alguno(DeCadaGrupo(D), function(const FLeido: TJson): Boolean
    begin
      Result := (ExtractFileName(Exe).ToLower = FLeido.Debe('name').Txt.ToLower);
    end), Copy(Sale, 1, 200));
  except
    Check('list: parsea (root en build output)', False, Copy(Sale, 1, 200));
  end;
  // dirs browse of the folder holding the platform dirs: hidden children counted
  Sale := Llama('delphi_list', ['root', SRC + '\Compiled', 'dirs', True]);
  try
    D := TJson.Cargado(Sale);
    Check('list dirs: hijos de build output contados en hidden con nota', (D['hidden'].Num(0) >= 1) and D.Trae('note'),
      Copy(Sale, 1, 200));
  except
    Check('list dirs: parsea (hidden)', False, Copy(Sale, 1, 200));
  end;
  // dirs browse INSIDE artifact territory serves the children (explicit root)
  Sale := Llama('delphi_list', ['root', ExtractFileDir(Reldir), 'dirs', True]);
  try
    D := TJson.Cargado(Sale);
    Names := Cada(DeCadaGrupo(D, 'folders', 'dirs'), function(const FLeido: TJson): string
    begin
      Result := FLeido.Debe('name').Txt;
    end);
    Check('list dirs: root dentro de build output muestra sus hijos', MatchStr(ExtractFileName(Reldir), Names),
      Copy(Sale, 1, 200));
  except
    Check('list dirs: parsea (root en build output)', False, Copy(Sale, 1, 200));
  end;
  // projects locator
  Sale := Llama('delphi_projects', ['root', Repo_]);
  try
    D := TJson.Cargado(Sale);
    Names := Ordena(Cada(DeCadaGrupo(D, 'projects'), function(const P: TJson): string
    begin
      Result := ChangeFileExt(P.Debe('name').Txt, '');
    end));
    // ONE server project now: the terminal, the service and the tray are three modes of the same executable, not three
    // projects.
    Check('projects: encuentra los del repo', MatchStr('DelphiLspMcp', Names) and MatchStr('LspUnitTests', Names),
      Junta(Names));
    Check('projects: el proyecto del tray ya no existe por separado', not MatchStr('DelphiLspMcpTray', Names), Junta(Names));
  except
    Check('projects: parsea', False, Copy(Sale, 1, 200));
  end;
  Sale := Llama('delphi_projects', ['root', Repo_, 'name', 'unittests']);
  D := TJson.Cargado(Sale);
  Check('projects: filtro por nombre', (D.Debe('total').Num = 1) and
    (DeCadaGrupo(D, 'projects')[0].Debe('name').Txt = 'LspUnitTests.dproj'), Copy(Sale, 1, 150));
  Sale := Llama('delphi_projects', []);
  // v0.98: la bateria declara su jaula, asi que sin root explicito descubre DENTRO de ella (el estado "sin configurar" ya no
  // existe: o jaula o RO)
  Check('projects: sin root explicito descubre dentro de la jaula', Sale.Contains('"total"') and not Fallo(Sale),
    Copy(Sale, 1, 200));
  // fetch (chunked download with sha256)
  var LIC := Repo_ + '\LICENSE';
  var Blob: string := '';
  var Off := 0;
  var Sha: string := '';
  while True do
  begin
    Sale := Llama('delphi_fetch', ['path', LIC, 'offset', Off, 'maxbytes', 400]);
    D := TJson.Cargado(Sale);
    if Off = 0 then
      Sha := D['sha256'].Txt;
    Blob := Blob + DeBase64(D.Debe('chunkBase64').Txt);
    if D.Debe('eof').Si then
      Break;
    Inc(Off, D.Debe('bytes').Num);
  end;
  var Local := Crudo(LIC);
  Check('fetch: reensamblado identico byte a byte', Blob = Local, Format('%d vs %d', [Length(Blob), Length(Local)]));
  Check('fetch: sha256 cuadra', (Sha <> '') and (Sha.ToLower = Sha256De(Local)), Sha);
  Check('fetch: fue en varios chunks', Length(Local) > 400, IntToStr(Length(Local)));
  // delphi_fetch is for the AGENT's files and never consumes anything (2af of 1.18.2). Captures are the server's own work,
  // live in ITS house (Lsp.Casa.CasaDeCapturas) and travel in the answer or through their link, which asks for them by name
  // (test_captura_puertas_1182 F1-F2, E0-E5). Here the battery's exe sits inside a root (BASE), the case the operator owns (a
  // root that contains the server): a png in our house is read like any file of the jail, whole, and stays.
  var Capdir := CasaDeCapturas(ExtractFileDir(ExpandFileName(Exe)), 'ws-battery', '') + '\desktop';
  CreaCarpeta(Capdir);
  var Cap := Capdir + '\desktop-bateria-20260925-000000000-cafe01.png';
  var Payload := #$0089'PNG' + Azar(3000);
  EscribeCrudo(Cap, Payload);
  try
    var D1 := TJson.Cargado(Llama('delphi_fetch', ['path', Cap, 'offset', 0, 'maxbytes', 2000]));
    D2 := TJson.Cargado(Llama('delphi_fetch', ['path', Cap, 'offset', D1.Debe('bytes').Copia, 'maxbytes', 2000]));
    var Got := DeBase64(D1.Debe('chunkBase64').Txt) + DeBase64(D2.Debe('chunkBase64').Txt);
    Check('fetch: servir un png entero no lo consume ni habla de consumo', D2['eof'].Si and (Got = Payload) and
      Existe(Cap) and not D1.Trae('consumedOnServer') and not D2.Trae('consumedOnServer'), Copy(D2.Txt, 1, 200));
    var D3 := TJson.Cargado(Llama('delphi_fetch', ['path', LIC, 'offset', 0, 'maxbytes', 400]));
    Check('un fichero normal no se consume', not D3.Trae('consumedOnServer') and Existe(LIC), Copy(D3.Txt, 1, 120));
  finally
    Borra(Capdir);
  end;
  // git (repo independiente dentro de la jaula)
  Sale := Llama('delphi_git', ['repo', GITRepo, 'command', 'status']);
  Check('git: status', Sale.StartsWith('exit=0') and Sale.Contains('## main'), Copy(Sale, 1, 150));
  Sale := Llama('delphi_git', ['repo', GITRepo, 'command', 'log']);
  // --oneline -20: assert on the SHAPE (hash + subject lines), never on a specific old commit message - it scrolls out of the
  // window as we release.
  Check('git: log', Sale.StartsWith('exit=0') and
    (Length(LosQue(Copy(Lineas(Sale), 1, MaxInt), function(const L: string): Boolean
    begin
      Result := (L.Trim <> '');
    end)) >= 5), Copy(Sale, 1, 150));
  Sale := Llama('delphi_git', ['repo', GITRepo, 'command', 'branch']);
  Check('git: branch', Sale.StartsWith('exit=0') and Sale.Contains('main'), Copy(Sale, 1, 150));
  // The stat of the LAST COMMIT, not of the working tree: the working tree is being edited while the battery runs, the commit
  // is fixed. And it has to be the SAME stat git gives here - until 2026-09-26 any "exit=" passed, a fatal "exit=128"
  // included.
  Sale := Llama('delphi_git', ['repo', GITRepo, 'command', 'diff', 'ref', 'HEAD~1', 'to', 'HEAD', 'format', 'stat']);
  var Git := Ejecuta(['git', '-C', GITRepo, 'diff', '--stat', 'HEAD~1', 'HEAD']);
  Check('git: diff --stat', Sale.StartsWith('exit=0') and (Stat(Git.Texto) <> nil) and
    Iguales(Copy(Stat(Sale), 1, MaxInt), Stat(Git.Texto)) and (Stat(Sale)[High(Stat(Sale))]).Contains('changed'),
    Dice([Copy(Sale, 1, 120), Cola(Git.Texto, 120)]));
  Sale := Llama('delphi_git', ['repo', GITRepo, 'command', 'rebase']);
  Check('git: comando fuera de whitelist rechaza', MatchStr(Resultado(Sale), ['INVALID_PARAM', 'NOT_FOUND']) and
    Es(Sale, SR_GIT_UNKNOWN_COMMAND_FMT), Copy(Sale, 1, 120));
  // 1.19.0: sin args, no hay linea donde colar metacaracteres (args, GIT-068: lo mide UNA vez test_git_argfilter); y lo que si
  // viaja suelto (una ruta de paths) lo juzgan los jueces de cualquier ruta (el comodin)
  Sale := Llama('delphi_git', ['repo', GITRepo, 'command', 'log', 'paths', Lista(['; del *'])]);
  Check('git: una ruta de paths con metacaracteres la para el juez de rutas (GUARD-024, el comodin)', Rechazado(Sale) and
    Es(Sale, SR_GUARD_COMODIN_FMT) and not Sale.Contains('exit='), Copy(Sale, 1, 120));
  // delphi_signature + definition kind variants (real LSP semantics)
  var Guard := SRC + '\Lsp.Guard.pas';
  var Lines := SinMarca(DeUtf8(Crudo(Guard))).Replace(#13#10, #10).Split([#10]);
  ParenChar := 0;
  IdentChar := 0;
  var SigLine := -1;
  for ILeido := 0 to High(Lines) do
  begin
    Ln := Lines[ILeido];
    // la llamada es PathDenied(APath) (hasta la 1.7.3 llevaba un motivo); el ancla acepta las dos formas para no casarse con
    // una firma.
    if Ln.Contains('Result := PathDenied(APath') then
    begin
      SigLine := ILeido;
      ParenChar := Ln.IndexOf('PathDenied(') + Length('PathDenied(');
      IdentChar := Ln.IndexOf('PathDenied') + 3;
      Break;
    end;
  end;
  if SigLine >= 0 then
  begin
    Sale := Llama('delphi_signature', ['path', Guard, 'line', SigLine, 'character', ParenChar], 180);
    Check('signature: firma de PathDenied en la llamada', Sale.Contains('PathDenied') or Sale.Contains('APath'),
      Copy(Sale, 1, 200));
    Sale := Llama('delphi_definition', ['path', Guard, 'line', SigLine, 'character', IdentChar, 'kind', 'xx']);
    // the refusal OF THE PARAMETER, naming the valid kinds - not any RECHAZADO (a jail refusal passed too)
    Check('definition: kind invalido rechaza', Rechazado(Sale) and Es(Sale, SR_LSP_KIND_DEBE_SER_DEFINITION) and
      Sale.Contains('definition | declaration | implementation'), Copy(Sale, 1, 120));
  end
  else
    Check('signature: ancla de test encontrada en Lsp.Guard.pas', False, 'no anchor');
  // decl vs impl only split for METHODS (measured: for global routines both return the interface declaration) - so test on a
  // TLspClient method usage.
  var Client := SRC + '\Lsp.Client.pas';
  var Clines := SinMarca(DeUtf8(Crudo(Client))).Replace(#13#10, #10).Split([#10]);
  var MLine := -1;
  MChar := 0;
  for ILeido := 0 to High(Clines) do
  begin
    Ln := Clines[ILeido];
    // (un metodo de TLspClient: PideAlMotor desde la 1.35, RequestWithRetry antes)
    if Ln.Contains('Result := PideAlMotor(''textDocument/hover''') then
    begin
      MLine := ILeido;
      MChar := Ln.IndexOf('PideAlMotor') + 4;
      Break;
    end;
  end;
  if MLine >= 0 then
  begin
    var OutDecl := Llama('delphi_definition', ['path', Client, 'line', MLine, 'character', MChar, 'kind', 'declaration'], 180);
    var OutDef := Llama('delphi_definition', ['path', Client, 'line', MLine, 'character', MChar], 180);
    // measured semantics: definition = the body, declaration = the interface declaration (two different lines of the same
    // unit)
    Ok := OutDecl.Contains('Lsp.Client.pas') and OutDef.Contains('Lsp.Client.pas') and (OutDecl <> OutDef) and
      not Es(OutDecl, SN_LSP_NULL_NOTE);
    Check('definition: kind declaration vs default (las dos mitades)', Ok,
      Format('decl=%s | def=%s', [Copy(OutDecl, 1, 90), Copy(OutDef, 1, 90)]));
  end
  else
    Check('definition: ancla de metodo encontrada en Lsp.Client.pas', False, 'no anchor');
  // workspace: roots as the round-trip variable (server vs own paths)
  Sale := Llama('delphi_workspace', []);
  try
    D := TJson.Cargado(Sale);
    Check('workspace: expone roots', D['roots'].EsLista, Copy(Sale, 1, 200));
    Check('workspace: avisa que son rutas del servidor', Es(D['note'].Txt, SN_WORKSPACE_NOTE_FMT), Copy(Sale, 1, 200));
    Check('workspace: nivel de acceso', MatchStr(D['access'].Txt, ['read-write', 'read-only']), Copy(Sale, 1, 200));
    // QUIEN contesta: sin esto, comprobar un despliegue obligaba a mirar el proceso desde FUERA del MCP (medido el 2026-09-20
    // usando el servidor como agente: la version solo vivia en el titulo de la bandeja y dentro de un delphi_report).
    var Srv_ := D['server'];
    Check('workspace: ficha del servidor (version, modo, transporte, pid)', (Srv_['version'].Txt <> '') and
      MatchStr(Srv_['mode'].Txt, ['console', 'tray', 'service']) and MatchStr(Srv_['transport'].Txt, ['stdio', 'http']) and
      Srv_['pid'].EsEntero and (Srv_.Debe('pid').Num > 0), Copy(Srv_.Txt, 1, 200));
    Check('workspace: lanzado por la bateria = consola por stdio', (Srv_['mode'].Txt = 'console') and
      (Srv_['transport'].Txt = 'stdio'), Copy(Srv_.Txt, 1, 200));
    Check('workspace: dice desde cuando vive y con que exe', Srv_['startedAt'].Txt.StartsWith('20') and
      Srv_['exe'].Txt.ToLower.EndsWith('delphilspmcp.exe') and (Srv_['uptime'].Txt <> ''), Copy(Srv_.Txt, 1, 200));
    // 28-sep-2026: dos servidores del mismo nombre y version (13.1 aqui, 13.2 en la VM, mismo token) contestaban sin nada que
    // los distinguiera
    Check('workspace: dice en que maquina corre (host = COMPUTERNAME)', EsEstaMaquina(Srv_['host'].Txt),
      Copy(Srv_.Txt, 1, 200));
  except
    Check('workspace: parsea', False, Copy(Sale, 1, 200));
  end;
  // installs: every Delphi on the machine, as a list
  Sale := Llama('delphi_installs', []);
  try
    D := TJson.Cargado(Sale);
    Check('installs: al menos una instalacion', D.Debe('total').Num >= 1, Copy(Sale, 1, 200));
    Check('installs: la activa tiene DelphiLSP', (D.Debe('activeForLsp').Txt <> '') and
      Alguno(D.Debe('installs').Lista, function(const ILeido: TJson): Boolean
    begin
      Result := ILeido.Debe('active').Si and ILeido.Debe('delphilsp').Algo;
    end), Copy(Sale, 1, 200));
    Check('installs: rootdir descubierto no vacio', Todos(D.Debe('installs').Lista, function(const ILeido: TJson): Boolean
    begin
      Result := ILeido.Debe('rootdir').Algo;
    end), Copy(Sale, 1, 200));
  except
    Check('installs: parsea', False, Copy(Sale, 1, 200));
  end;
  // git init / tag / push (in a THROWAWAY dir - never against this repo)
  var Tmpgit := Fixed('git');
  try
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'init']);
    Check('git: init crea repo', Sale.StartsWith('exit=0'), Copy(Sale, 1, 150));
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'status']);
    Check('git: status tras init', Sale.StartsWith('exit=0'), Copy(Sale, 1, 150));
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'tag']);
    Check('git: tag sin args lista (permitido)', Sale.StartsWith('exit=0'), Copy(Sale, 1, 150));
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'push']);
    // sin remotos lo dice el servidor desde la 1.38 (GIT-106), y solo a una orden de red que la lista admite: antes llegaba a
    // git, que fallaba con su mensaje
    Check('git: push permitido (sin remotos lo dice el servidor, GIT-106; NO por whitelist)',
      Es(Sale, SR_GIT_SIN_REMOTOS_FMT) and not Es(Sale, SR_GIT_UNKNOWN_COMMAND_FMT), Copy(Sale, 1, 150));
    // identity via whitelisted config + commit with normal punctuation
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'config', 'name', 'user.name', 'message', 'Agente Remoto']);
    Check('git: config user.name', Sale.StartsWith('exit=0'), Copy(Sale, 1, 150));
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'config', 'name', 'user.email', 'message', 'agente@test.local']);
    Check('git: config user.email', Sale.StartsWith('exit=0'), Copy(Sale, 1, 150));
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'config', 'name', 'core.sshCommand', 'message', 'evil']);
    Check('git: config fuera de user.name/email rechazado', MatchStr(Resultado(Sale), ['INVALID_PARAM', 'NOT_FOUND']) and
      Es(Sale, SR_GIT_CONFIG_ONLY_ACCEPTS_USER), Copy(Sale, 1, 150));
    EscribeDos(Tmpgit + '\nota.txt', 'hola'#10);
    Llama('delphi_git', ['repo', Tmpgit, 'command', 'add', 'paths', Lista(['.'])]);
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'commit', 'message',
      'Commit de prueba (con parentesis), ''comillas'' y ¡signos!']);
    Check('git: commit con puntuacion normal en message', Sale.StartsWith('exit=0'), Copy(Sale, 1, 200));
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'log']);
    Check('git: log muestra el commit', Sale.Contains('parentesis'), Copy(Sale, 1, 200));
    Check('git: acentos del mensaje SIN mojibake (utf-8 bien decodificado)', Sale.Contains('¡signos!') and
      not Sale.Contains('Ã'), Copy(Sale, 1, 200));
    // la respuesta por paginas (muro del 4-oct-2026: un diff de mas de 30000 caracteres salia cortado y no habia forma de ver
    // el resto)
    EscribeDos(Tmpgit + '\nota.txt', string.Join('', CadaNumero(0, 1199, function(ILeido: Integer): string
    begin
      Result := Format('linea %.4d %s'#10, [ILeido, StringOfChar('x', 60)]);
    end)));
    Sale := Llama('delphi_git', ['repo', Tmpgit, 'command', 'diff']);
    Check('git diff largo: una pagina, y la nota dice que lineas son y como seguir (GIT-053)', Es(Sale, SN_GIT_PAGINA_FMT) and
      (PrimerGrupo(Sale, 'offset=(\d+)') <> '') and Sale.Contains('+linea 0000') and not Sale.Contains('+linea 1199'), Cola(Sale, 300));
    // pagina a pagina hasta la ultima: juntas, las 1200 lineas en orden, sin huecos ni repetidas
    var Vistas: TArray<string> := nil;
    var Pag := Sale;
    var N := 0;
    while True do
    begin
      Vistas := Vistas + Todas(Pag, '\+linea (\d{4})');
      var M2: string;
      if Es(Pag, SN_GIT_PAGINA_FMT) then
        M2 := PrimerGrupo(Pag, 'offset=(\d+)')
      else
        M2 := '';
      Inc(N);
      if (M2 = '') or (N > 10) then
        Break;
      Pag := Llama('delphi_git', ['repo', Tmpgit, 'command', 'diff', 'offset', StrToInt(M2)]);
    end;
    Check('git diff offset: pagina a pagina, todas las lineas, en orden y una vez',
      Iguales(Vistas, CadaNumero(0, 1199, function(ILeido: Integer): string
    begin
      Result := Format('%.4d', [ILeido]);
    end)) and (N > 1), Format('%d paginas, %d lineas', [N, Length(Vistas)]));
    var Out3 := Llama('delphi_git', ['repo', Tmpgit, 'command', 'diff', 'offset', 99999]);
    Check('git diff offset pasado del final: se dice cuantas lineas tiene (GIT-054)', Es(Out3, SN_GIT_OFFSET_FUERA_FMT),
      Copy(Out3, 1, 200));
    var Out4 := Llama('delphi_git', ['repo', Tmpgit, 'command', 'add', 'paths', Lista(['.']), 'offset', 5]);
    Check('git offset con una orden que escribe: no va con ella (repetirla la volveria a ejecutar)', Rechazado(Out4) and
      Es(Out4, SR_GIT_NO_VA_CON_COMANDO_FMT), Copy(Out4, 1, 200));
    // (revision de la 1.13.0) una linea mas larga que la pagina sale cortada y se DICE: la pagina siguiente empieza en la otra
    // y su cola no se veia
    EscribeDos(Tmpgit + '\nota.txt', 'corta'#10 + StringOfChar('L', 40000) + 'FINAL'#10 + 'otra'#10);
    // (no cabe con las de antes: va sola en la pagina siguiente)
    var Out5 := Llama('delphi_git', ['repo', Tmpgit, 'command', 'diff']);
    var M5: string;
    if Es(Out5, SN_GIT_PAGINA_FMT) then
      M5 := PrimerGrupo(Out5, 'offset=(\d+)')
    else
      M5 := '';
    var Out5b: string;
    if M5 <> '' then
      Out5b := Llama('delphi_git', ['repo', Tmpgit, 'command', 'diff', 'offset', StrToInt(M5)])
    else
      Out5b := '';
    Check('git diff con una linea mas larga que la pagina: cortada y dicho (GIT-055)', Es(Out5b, SN_GIT_LINEA_CORTADA_FMT) and
      Out5b.Contains('LLLL') and not Out5b.Contains('LFINAL'), Cola(Out5, 200) + ' | ' + Cola(Out5b, 400));
    // branch y tag sin argumentos son consultas: su nota GIT-053 ofrece offset y el parametro se rechazaba; con argumentos
    // escriben, y ahi no va
    var Out6 := Llama('delphi_git', ['repo', Tmpgit, 'command', 'branch', 'offset', 5]);
    Check('git branch (consulta) admite offset: pasado del final, GIT-054', Es(Out6, SN_GIT_OFFSET_FUERA_FMT) and
      not Es(Out6, SR_GIT_NO_VA_CON_COMANDO_FMT), Copy(Out6, 1, 200));
    var Out7 := Llama('delphi_git', ['repo', Tmpgit, 'command', 'tag', 'name', 'v9.9', 'message', 'x', 'offset', 5]);
    var Out8 := Llama('delphi_git', ['repo', Tmpgit, 'command', 'tag']);
    Check('git tag que escribe con offset: GIT-056 y la etiqueta NO se crea', Rechazado(Out7) and
      Es(Out7, SR_GIT_OFFSET_SOLO_CONSULTA_FMT) and not Out8.Contains('v9.9'), Copy(Out7, 1, 200) + ' | ' + Copy(Out8, 1, 200));
  finally
    Borra(Tmpgit);
  end;
  // delphi_upload: mirror of fetch, byte-identical reassembly
  var Tmpup := Fixed('upload');
  try
    Blob := Azar(120000);
    Sha := Sha256De(Blob);
    var Dst := Tmpup + '\sub\Artefacto.res';
    var Half := Length(Blob) div 2;
    var O1 := Llama('delphi_upload', ['path', Dst, 'offset', 0, 'chunkbase64', (EnBase64(Copy(Blob, 1, Half)))]);
    try
      var D1 := TJson.Cargado(O1);
      var O2 := Llama('delphi_upload', ['path', Dst, 'offset', D1.Debe('nextOffset').Copia, 'chunkbase64',
        (EnBase64(Blob.Substring(Half))), 'sha256', Sha]);
      D2 := TJson.Cargado(O2);
      Check('upload: dos chunks, tamano final correcto', D2.Debe('size').Num = Length(Blob), Copy(O2, 1, 150));
      Check('upload: sha256 verificado por el servidor', D2['verified'].Si, Copy(O2, 1, 150));
      Check('upload: fichero byte-identico en disco', Crudo(Dst) = Blob, 'mismatch');
      Check('upload: crea subcarpetas', TDirectory.Exists(ExtractFileDir(Dst)), Dst);
    except
      on E: Exception do
      begin
        Check('upload: parsea', False, E.Message + ' | ' + Copy(O1, 1, 150));
      end;
    end;
    Sale := Llama('delphi_upload', ['path', Tmpup + '\X.bin', 'offset', 99, 'chunkbase64', 'AAAA']);
    Check('upload: offset>0 sobre fichero inexistente rechaza', MatchStr(Resultado(Sale), ['INVALID_PARAM', 'NOT_FOUND']) and
      Es(Sale, SR_WS_OFFSET_FICHERO_NO_EXISTE), Copy(Sale, 1, 120));
    // P6 (revisor del paisaje de la 1.29): la carpeta se creaba ANTES de negar el trozo, y se quedaba
    Sale := Llama('delphi_upload', ['path', Tmpup + '\nueva_p6\mas\X.bin', 'offset', 99, 'chunkbase64', 'AAAA']);
    Check('upload P6: offset>0 en una carpeta que no existe: negado y la carpeta no se crea',
      Es(Sale, SR_WS_OFFSET_FICHERO_NO_EXISTE) and not Existe(Tmpup + '\nueva_p6'), Copy(Sale, 1, 120));
    Sale := Llama('delphi_upload', ['path', Tmpup + '\Y.bin', 'offset', 0, 'chunkbase64', 'no-es-base64!!']);
    Check('upload: base64 invalido rechaza (no escribe basura)', MatchStr(Resultado(Sale), ['INVALID_PARAM', 'NOT_FOUND']) and
      Es(Sale, SR_B64_ALPHABET_FMT) and not Existe(Tmpup + '\Y.bin'), Copy(Sale, 1, 120));
    // 2026-09-25 (hermes): a chunk with a character lost or gained in transit decoded to 2 extra bytes and only the whole-file
    // sha at the END caught it, file already in quarantine. Now the length is checked per chunk and chunkSha256 verifies a
    // chunk BEFORE it is written.
    var Zb := Tmpup + '\Z.bin';
    var Good := (EnBase64('0123456789abcdef'));
    Sale := Llama('delphi_upload', ['path', Zb, 'offset', 0, 'chunkbase64', Good.Substring(0, Length(Good) - 1)]);
    Check('upload: base64 con longitud no multiplo de 4 rechaza sin escribir', Rechazado(Sale) and
      Es(Sale, SR_B64_LEN_FMT) and not Existe(Zb), Copy(Sale, 1, 160));
    Sale := Llama('delphi_upload', ['path', Zb, 'offset', 0, 'chunkbase64', Good, 'chunksha256', StringOfChar('0', 64)]);
    Check('upload: chunkSha256 que no coincide rechaza sin escribir', Rechazado(Sale) and
      Es(Sale, SR_UPLOAD_CHUNK_SHA_MISMATCH_FMT) and not Existe(Zb), Copy(Sale, 1, 160));
    Sale := Llama('delphi_upload', ['path', Zb, 'offset', 0, 'chunkbase64', Good, 'chunksha256', Sha256De('0123456789abcdef')]);
    try
      var Dz := TJson.Cargado(Sale);
      Check('upload: chunkSha256 correcto -> chunkVerified true y escrito', Dz['chunkVerified'].Si and
        (Crudo(Zb) = '0123456789abcdef'), Copy(Sale, 1, 160));
    except
      on E: Exception do
      begin
        Check('upload: chunkSha256 correcto parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 160)]));
      end;
    end;
    Sale := Llama('delphi_upload', ['path', Zb, 'offset', 0, 'chunkbase64', Good, 'chunksha256', 'zz']);
    Check('upload: chunkSha256 con forma mala rechaza el parametro, el fichero sigue', Rechazado(Sale) and
      Es(Sale, SR_UPLOAD_BAD_SHA_FMT) and (Crudo(Zb) = '0123456789abcdef'), Copy(Sale, 1, 160));
  finally
    Borra(Tmpup);
  end;
  // git clone: whole repo in one call. El repo, el de arriba, servido aqui: antes era el nuestro de GitHub, que contaba un clon por pasada y
  // sin red no media nada
  var Tmpcl := Fixed('clone');
  var Web := TWebDeRepo.Create(GITRepo, Tmpcl);
  try
    var Dest := Tmpcl + '\repo';
    Sale := Llama('delphi_git', ['repo', Dest, 'command', 'clone', 'message', Web.Url], 600);
    Check('git clone: repo entero en una llamada', Sale.Contains('exit=0') and TextoUtf8(Dest + '\dato.txt').Contains('dato 4') and
      (Haz(['git', '-C', Dest, 'rev-list', '--count', 'HEAD']).Texto.Trim = '5'), Copy(Sale, 1, 150));
    Out2 := Llama('delphi_git', ['repo', Dest, 'command', 'clone', 'message', Web.Url]);
    Check('git clone: no re-clona sobre un repo existente', (Resultado(Out2) = 'DENIED') and Abre(Out2, SR_GIT_YA_ES_REPOSITORIO_FMT),
      Copy(Out2, 1, 120));
    var Out3 := Llama('delphi_git', ['repo', Dest, 'command', 'pull'], 300);
    Check('git pull: permitido', LlegoAGit(Out3) and Out3.Contains('exit=0'), Copy(Out3, 1, 120));
    Sale := Llama('delphi_git', ['repo', Dest, 'command', 'clone', 'message', 'file:///C:/Windows']);
    Check('git clone: URL no http/ssh rechazada', MatchStr(Resultado(Sale), ['INVALID_PARAM', 'NOT_FOUND']) and
      Es(Sale, SR_GIT_CLONE_URLS_ACCEPTED), Copy(Sale, 1, 120));
  finally
    Web.Free;
    Borra(Tmpcl);
  end;
  // delphi_textedit (non-Delphi text files)
  var Tmptxt := Fixed('textedit');
  try
    var Md := Tmptxt + '\README.md';
    Sale := Llama('delphi_textedit', ['path', Md, 'create', True, 'content',
      '# Titulo'#13#10'linea con acentos: gestoria admision'#13#10'fin'#13#10]);
    Check('textedit: create .md', Abre(Sale, SK_TEXT_CREADO_ENCODING_FINALES_FMT), Copy(Sale, 1, 150));
    Sale := Llama('delphi_textedit', ['path', Md, 'create', True, 'content', 'x']);
    Check('textedit: create nunca sobreescribe', Rechazado(Sale) and Es(Sale, SR_TEXT_YA_EXISTE_NUNCA_SOBREESCRIBE_FMT),
      Copy(Sale, 1, 150));
    Sale := Llama('delphi_textedit', ['path', Md, 'old', 'linea con acentos: gestoria admision', 'new',
      'linea EDITADA por MCP']);
    Check('textedit: edit con ancla', Abre(Sale, SK_TEXT_OK_LINEA_FMT), Copy(Sale, 1, 200));
    var Body := DeUtf8(Crudo(Md));
    Check('textedit: contenido correcto en disco', Body.Contains('linea EDITADA por MCP') and Body.Contains('# Titulo') and
      Body.Contains('fin'), Copy(Body, 1, 120));
    Check('textedit: CRLF preservado', Body.Contains(#13#10), Copy(Body, 1, 40));
    // la copia diaria, con SU ruta, como delphi_edit (backup=...): decia "backup in __delphi-patch\" sin el fichero (test
    // completo de Hermes, 10-nov-2026). ROJO contra c11bcc4e
    var MLeido := TRegEx.Match(Sale, 'backup=[^\n]*\\' + TRegEx.Escape(PAPELERA) + '\\(\d{8})\\README\.md$', [roMultiLine]);
    var Copia: string;
    if MLeido.Success then
      Copia := Tmptxt + '\' + PAPELERA + '\' + MLeido.Groups[1].Value + '\README.md'
    else
      Copia := '';
    Check('textedit: dice la ruta de su copia diaria (backup=...), y esa copia es el original', MLeido.Success and
      TFile.Exists(Copia) and Crudo(Copia).Contains('gestoria admision'), Copy(Sale, 1, 200));
    // SYS-045 (R6 del revisor del 10-nov-2026): el filtro de salida nombra las copias que dejo la llamada, y la que la
    // respuesta ya nombra (este backup=) no se repite
    Check('textedit: la copia que ya nombra backup= no se repite en la nota SYS-045',
      not Es(Sale, SN_COPIAS_DE_LA_LLAMADA_FMT), Cola(Sale, 300));
    Sale := Llama('delphi_textedit', ['path', Md, 'old', 'linea EDITADA por MCP', 'new', 'linea EDITADA por MCP, otra vez']);
    Check('textedit: la segunda del dia dice que la copia ya existia (se queda la primera), como delphi_edit',
      Abre(Sale, SK_TEXT_OK_LINEA_FMT) and Sale.Contains('backup=' + SF_EDIT_COPIA_YA_EXISTIA), Copy(Sale, 1, 200));
    Check('textedit: ...y la nota SYS-045 no la repite: la nombro la primera del dia (test_docs_tokens T6)',
      not Es(Sale, SN_COPIAS_DE_LA_LLAMADA_FMT), Cola(Sale, 300));
    // varias ediciones en UNA llamada, y todo o nada Sin esto, cambiar tres lineas eran tres llamadas y tres oportunidades de
    // dejar el fichero a medias (medido el 2026-09-20 usando el servidor como agente para trabajar en su propio repo).
    var Lote := Tmptxt + '\lote.md';
    Llama('delphi_textedit', ['path', Lote, 'create', True, 'content', '''
      uno
      dos
      tres
      cuatro

      ''', 'eol', 'lf']);
    Sale := Llama('delphi_textedit', ['path', Lote, 'edits',
      EnJson(Lista([Obj(['old', 'uno', 'new', 'UNO']), Obj(['old', 'dos', 'delete', True]),
      Obj(['old', 'cuatro', 'new', 'CUATRO'])]))]);
    var Cuerpo := DeUtf8(Crudo(Lote));
    Check('textedit: varias ediciones en una sola llamada', Abre(Sale, SN_PATCH_EDITS_OK_FMT) and (Cuerpo = '''
      UNO
      tres
      CUATRO

      '''), Dice([Copy(Sale, 1, 90), Cuerpo]));
    Sale := Llama('delphi_textedit', ['path', Lote, 'edits',
      EnJson(Lista([Obj(['old', 'UNO', 'new', 'roto']), Obj(['old', 'esta linea no existe', 'new', 'x'])]))]);
    Cuerpo := DeUtf8(Crudo(Lote));
    Check('textedit: si una falla, el fichero vuelve byte a byte', Es(Sale, SR_PATCH_EDITS_ROLLED_FMT) and (Cuerpo = '''
      UNO
      tres
      CUATRO

      '''), Dice([Copy(Sale, 1, 90), Cuerpo]));
    // Ancla de BLOQUE dentro del lote: sin esto, un parrafo largo no se podia tocar - TOOLS.md tiene parrafos de 3 KB en UNA
    // linea y el ancla es "una linea completa", asi que habia que pegar los 3 KB (medido el 2026-09-20 trabajando en el propio
    // repo por el MCP).
    var Bloque := Tmptxt + '\bloque.md';
    Llama('delphi_textedit', ['path', Bloque, 'create', True, 'eol', 'lf', 'content', '''
      cabecera
      uno
      dos
      tres
      pie

      ''']);
    Sale := Llama('delphi_textedit', ['path', Bloque, 'edits',
      EnJson(Lista([Obj(['old', 'uno'#10'dos'#10'tres', 'new', 'UNO Y DOS Y TRES'])]))]);
    Cuerpo := DeUtf8(Crudo(Bloque));
    Check('textedit: un ancla de VARIAS lineas sustituye el bloque entero', Sale.Contains(Format(SF_EDIT_OK_BLOQUE_LINEAS_FMT, [1, 3]).Trim) and (Cuerpo = '''
      cabecera
      UNO Y DOS Y TRES
      pie

      '''), Dice([Copy(Sale, 1, 90), Cuerpo]));
    // "occurrence" desempata donde atline no sirve: los numeros se mueven
    var Rep := Tmptxt + '\repes.md';
    Llama('delphi_textedit', ['path', Rep, 'create', True, 'eol', 'lf', 'content', '''
      x
      igual
      y
      igual
      z

      ''']);
    Sale := Llama('delphi_textedit', ['path', Rep, 'edits',
      EnJson(Lista([Obj(['old', 'igual', 'new', 'SEGUNDA', 'occurrence', 2])]))]);
    Cuerpo := DeUtf8(Crudo(Rep));
    Check('textedit: "occurrence" elige cual de las lineas repetidas', Cuerpo = '''
      x
      igual
      y
      SEGUNDA
      z

      ''', Dice([Copy(Sale, 1, 90), Cuerpo]));
    Sale := Llama('delphi_textedit', ['path', Lote, 'old', 'tres', 'delete', True]);
    Cuerpo := DeUtf8(Crudo(Lote));
    Check('textedit: delete quita la linea ENTERA (no la deja en blanco)', Abre(Sale, SK_TEXT_OK_BORRADA_LINEA_FMT) and
      (Cuerpo = 'UNO'#10'CUATRO'#10), Dice([Copy(Sale, 1, 90), Cuerpo]));
    Sale := Llama('delphi_textedit', ['path', Md, 'old', 'no existe esta linea', 'new', 'x']);
    Check('textedit: ancla inexistente rechaza', Rechazado(Sale) and Es(Sale, SR_ANCLA_NO_ESTA_FMT), Copy(Sale, 1, 150));
    Sale := Llama('delphi_textedit', ['path', Md, 'new', 'reescritura entera']);
    Check('textedit: reescritura sin ancla rechaza', Rechazado(Sale) and Es(Sale, SR_TEXT_FALTA_ANCLA_OLD_ESTA),
      Copy(Sale, 1, 150));
    // los vetos, sobre COPIAS en la carpeta de la bateria: el veto es del TIPO de fichero
    var PasCopia := Tmptxt + '\Lsp.Guard.pas';
    var DprojCopia := Tmptxt + '\DelphiLspMcp.dproj';
    CopiaFichero(SRC + '\Lsp.Guard.pas', PasCopia);
    CopiaFichero(SRC + '\DelphiLspMcp.dproj', DprojCopia);
    var PasAntes := Crudo(PasCopia);
    var DprojAntes := Crudo(DprojCopia);
    Sale := Llama('delphi_textedit', ['path', PasCopia, 'old', 'interface', 'new', 'x']);
    Check('textedit: .pas vetado (usa delphi_edit)', Rechazado(Sale) and
      Es(Sale, SR_TEXT_FICHERO_DELPHI_FUENTES_DESIGNERS_FMT) and Sale.Contains('delphi_edit') and (Crudo(PasCopia) = PasAntes),
      Copy(Sale, 1, 150));
    Sale := Llama('delphi_textedit', ['path', DprojCopia, 'old', 'x', 'new', 'y']);
    Check('textedit: .dproj vetado, y manda a delphi_config (no al IDE)', Rechazado(Sale) and
      Es(Sale, SR_EDIT_FICHERO_DE_PROYECTO_FMT) and Sale.Contains('delphi_config') and (Crudo(DprojCopia) = DprojAntes),
      Copy(Sale, 1, 150));
    var Html := Tmptxt + '\index.html';
    Sale := Llama('delphi_textedit', ['path', Html, 'create', True, 'content', '<html><body>hola</body></html>'#13#10]);
    Check('textedit: crea .html (proyectos web)', Abre(Sale, SK_TEXT_CREADO_ENCODING_FINALES_FMT), Copy(Sale, 1, 120));
    Sale := Llama('delphi_textedit', ['path', Html, 'old', '<html><body>hola</body></html>', 'new',
      '<html><body>hola MCP</body></html>']);
    Check('textedit: edita .html', Abre(Sale, SK_TEXT_OK_LINEA_FMT), Copy(Sale, 1, 150));
    // backup exists next to the file
    var Bdir := Tmptxt + '\' + PAPELERA;
    Check('textedit: backup automatico creado', TDirectory.Exists(Bdir), Bdir);
  finally
    Borra(Tmptxt);
  end;
  Sale := Llama('delphi_git', ['repo', GITRepo, 'command', 'commit']);
  Check('git: commit sin message rechaza', Es(Sale, SR_GIT_COMMIT_NEEDS_MESSAGE), Copy(Sale, 1, 120));
  Cierra(Srv);
end;

initialization
  Apunta('workspace_tools', 'workspace battery', TWorkspaceTools, True); // busca, lista y pregunta al motor en ellos

end.
