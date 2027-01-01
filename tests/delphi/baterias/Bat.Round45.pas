unit Bat.Round45;

{ E2E battery: EL GUARDIAN de la jaula, parametro a parametro.

  La regla de la jaula vive en DOS preguntas (JaulaDenegada al leer, PathDenied al
  escribir; desde la 1.7.4). Lo que
  no esta centralizado es acordarse de llamarla: ~60 llamadas a mano repartidas
  por una veintena de units, y nada obliga a una tool nueva -ni a un parametro
  nuevo de una vieja- a pasar por ahi. Medido el 2026-09-21: de los cinco
  parametros de "destino que elige quien llama", tres comprobaban y dos no, y con
  el nodo de escritorio real eso dejo que una llamada escribiera una captura del
  escritorio del operador FUERA de la jaula.

  Esta bateria no arregla eso: lo VIGILA. Y tiene dos mitades, de las cuales la
  segunda es la que de verdad importa:

    1. A cada parametro que sea una ruta LOCAL se le mete una ruta de fuera de
       la jaula y se exige el rechazo de la jaula.
    2. Se comprueba que NINGUN parametro del contrato vivo con pinta de ruta se
       haya quedado sin clasificar. Esta mitad no sabe probar un parametro que
       no conoce - pero sabe decir "esto parece una ruta y nadie lo ha mirado",
       y eso es lo que caza la tool que se escriba manana.

  POR QUE UNA LISTA REVISADA Y NO UN REGEX: no todo lo que parece ruta lo es, y
  equivocarse aqui es exigir un rechazo que seria un bug. Medido sobre el
  contrato vivo (38 tools, 200 parametros):

    delphi_paserver exe      un fichero de la carpeta desplegada EN EL TARGET
    delphi_config   remotedir  carpeta EN EL TARGET
        -> son rutas, pero de OTRA maquina: nuestra jaula no aplica.
    delphi_search   pattern    una MASCARA de fichero

  (la lista viva, cada una con su motivo, es EXCLUIDOS; delphi_adb_linux project y
  delphi_git args, que estaban aqui, se retiraron el 22-sep y en la 1.19.0)

  De tests\python\test_round45.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  DEV = '127.0.0.1:5555';
  TOK = 'r45';
  LA_JAULA = SR_JAIL_FMT;

type
  TRound45 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TRound45.Mide;
var
  T: TJson;
  Dijo: string;
begin
  var Exedir := Base + '\srv';
  // El vault de mentira: sin VaultPath las cinco vault_* (el unico registro CONDICIONAL del repo) no salen en tools/list y G1
  // no las ve - asi quedaron sus 'path' sin clasificar hasta la auditoria del 21-sep.
  var Vault := Base + '\vault';
  CreaCarpeta(Vault);
  // FUERA de la jaula y FUERA de la zona de biblioteca (leer la RTL SI es legitimo, asi que un path de Embarcadero no valdria
  // de prueba). Y dentro del arbol de la bateria, que no se deja nada en la maquina.
  var Fuera := Base + '\ajeno';
  for var D in [Exedir, Jaula, Fuera] do
    CreaCarpeta(D);
  var NodoSRC := BinarioDelNodo('McpDesktopNode.exe');
  if TFile.Exists(NodoSRC) then
    NodoJunto(Exedir, ['McpDesktopNode.exe']);
  // Ficheros de verdad ahi fuera: un rechazo tiene que ser POR LA JAULA, no por "no existe". Si el fichero no estuviera, media
  // bateria mediria otra cosa.
  var AjenoPAS := Fuera + '\Ajena.pas';
  EscribeDos(AjenoPAS, '''
    unit Ajena;

    interface

    implementation

    end.

    ''');
  var AjenoDproj := Fuera + '\Ajeno.dproj';
  EscribeDos(AjenoDproj, '<?xml version="1.0" ' +
      'encoding="utf-8"?>'#10'<Project><PropertyGroup><MainSource>Ajeno.dpr</MainSource></PropertyGroup></Project>'#10);
  EscribeDos(Fuera + '\Ajeno.dpr', '''
    program Ajeno;
    begin
    end.

    ''');
  var AjenoDFM := Fuera + '\Ajena.dfm';
  EscribeDos(AjenoDFM, 'object Form1: TForm1'#10'end'#10);
  var AjenoEXE := Fuera + '\ajeno.exe';
  EscribeCrudo(AjenoEXE, 'MZ');
  // Y uno DENTRO, para poder probar "workdir" sin que el "path" falle antes.
  EscribeCrudo(Jaula + '\propio.exe', 'MZ');
  // ...y una form DENTRO para preview: el path pasa y la negativa es la de out/style
  var PropioDFM := Jaula + '\Propia.dfm';
  EscribeDos(PropioDFM, 'object Form1: TForm1'#10'end'#10);
  // ...y una FMX DENTRO para lint styles= (1.29, C3): en un .dfm la negativa es la de VCL (DSGN-193), no la de styles
  var PropioFMX := Jaula + '\Propia.fmx';
  EscribeDos(PropioFMX, 'object Form1: TForm1'#10'end'#10);
  // ...y un proyecto DENTRO para que la negativa de 'paths' sea la de paths (1.21.4)
  var PropioDproj := Jaula + '\Propio.dproj';
  EscribeDos(PropioDproj, '<?xml version="1.0" ' +
      'encoding="utf-8"?>'#10'<Project><PropertyGroup><MainSource>Propio.dpr</MainSource></PropertyGroup></Project>'#10);
  EscribeDos(Jaula + '\Propio.dpr', '''
    program Propio;
    begin
    end.

    ''');
  var AjenoTXT := Fuera + '\ajeno.txt';
  EscribeDos(AjenoTXT, 'hola'#10);
  var AjenoStyle := Fuera + '\ajeno.style';
  EscribeDos(AjenoStyle, 'object TStyleContainer'#10'end'#10);
  var AjenoPNG := Fuera + '\ajena.png';
  var AjenoZIP := Fuera + '\ajeno.zip';
  var AjenoAPK := Fuera + '\ajena.apk';
  EscribeCrudo(AjenoAPK, 'PK'#3#4);
  // LA LISTA CLASIFICADA. Cada entrada: (tool, parametro, argumentos completos). Los argumentos llevan lo OBLIGATORIO de esa
  // tool ademas del parametro que se prueba, porque si falta algo obligatorio el rechazo que llega es otro y la comprobacion
  // mediria el orden de dos negativas (me paso el 2026-09-21).  1.29.3 (B): el FICHERO del log entero, con un proyecto de
  // DENTRO: la negativa tiene que ser la de out, no la de project 1.21.4: una LISTA de carpetas; el suelo mira cada una, como
  // paths de delphi_git 1.19.0: una LISTA de rutas; el suelo mira cada una (CadenasDeValor) 1.29: el FICHERO donde se guarda
  // el cuerpo de una respuesta LA PRUEBA DE QUE EL SUELO DE LA PUERTA VIVE (v1.0.14). Dentro de la tool el rechazo del profile
  // llega ANTES que el PathDenied de project, asi que sin un PAServer vivo esta sonda era imposible. El suelo
  // (ArgPathOutsideDenied, que lee [RutaDelServidor]) muerde en la puerta, antes que la tool: si esto contesta JAULA, es el
  // suelo quien contesta. 1.0.16: delphi_desktop ES la tool (el alias delphi_adb_linux ya no existe), asi que su project es la
  // sonda. OJO: en delphi_paserver el perfil se llama "name", no "profile". Un parametro inventado contesta "Unknown
  // parameter" y la comprobacion mediria eso en vez de la jaula. 1.29.1: el FICHERO donde va entera la salida (RUN-028), con
  // un proyecto de DENTRO: la negativa tiene que ser la de out, no la de project
  // NO son rutas locales. Cada exclusion lleva SU MOTIVO: una exclusion sin motivo escrito es por donde se cuela la siguiente.
  // Las vault_* existen porque el settings declara VaultPath: sus rutas son RELATIVAS al vault y las vigila la guarda del
  // vault, no la jaula.
  var Excluidos := Dic([Junta(['delphi_paserver', 'exe']), 'fichero de la carpeta desplegada EN EL TARGET',
    Junta(['delphi_paserver', 'job']), 'el jobId que dio remote-run (su texto nombra el .dproj de project): compone un ' +
        'fichero local (<job>.out en Lsp.RemoteRun) y lo guarda JobIdValido, hex y guiones; lo prueba test_remoterun',
    Junta(['delphi_move', 'copy']), 'booleano (copiar en vez de mover); la ruta es path/dest, probados arriba',
    Junta(['delphi_api', 'headers']), 'las cabeceras del agente, pares nombre/valor; el "path" de su descripcion es la ' +
        'ruta HTTP que reescribe X-Original-URL (CH5 de la 1.29), no un fichero', Junta(['delphi_desktop', 'inline']),
    'booleano (imagen en la respuesta o fichero); la ruta es out, probada aparte', Junta(['delphi_adb', 'inline']),
    'idem delphi_desktop: la entrega de la captura (Lsp.InlineImages)', Junta(['delphi_designer', 'inline']),
    'idem: la entrega del PNG de preview; la ruta es out, probada arriba', Junta(['delphi_designer', 'state']),
    'estado de vista Componente.Propiedad=Valor (su "file" es "never written to the file"); viaja al renderizador como ' +
        'un valor, comillas negadas (DSGN-065)', Junta(['delphi_designer', 'index']),
    'entero: la posicion del componente entre sus hermanos (3.11; su descripcion habla del orden del FICHERO); lo ' +
        'prueba test_designer_orden', Junta(['delphi_config', 'remotedir']), 'carpeta EN EL TARGET, no de esta maquina',
    Junta(['delphi_edit', 'adduses']), 'NOMBRES de unidad (System.SysUtils;UCustomer), no rutas: su descripcion dice ' +
        'que en un .dpr van "no path" (11.6 de la 1.18.0, 3822d39); lo prueba test_delphi_patch',
    Junta(['delphi_search', 'pattern']), 'mascara de fichero, no una ruta', Junta(['delphi_search', 'exclude']),
    'mascara de fichero, no una ruta (V44)', Junta(['delphi_changeset', 'ops']),
    'lista de operaciones: cada una vuelve a entrar por ToolCallDenied con su path y su dest (V41); lo prueba ' +
        'test_capacidades_125', Junta(['delphi_list', 'pattern']), 'mascara de fichero, no una ruta',
    Junta(['delphi_list', 'sizes']), 'booleano (dirs=true con el tamano de cada subcarpeta); la ruta es root',
    Junta(['delphi_list', 'hash']), 'booleano (el sha256 de cada fichero); la ruta es root', Junta(['delphi_build', 'files']),
    'mascaras de NOMBRE de fichero (UMain.pas;*.Maestro*.pas), no rutas: las lee MascarasDelPatron, que niega una ' +
        'carpeta (WS-005); filtra los avisos por el fichero que nombran (informes de Fable, 1.30); lo prueba ' +
        'test_informes_fable_130', Junta(['delphi_config', 'output']), 'nombre relativo de carpeta de salida; vetado aparte',
    Junta(['delphi_config', 'path']), 'search path: puede apuntar a la zona de biblioteca, que es legitima',
    Junta(['delphi_styles', 'project']), 'acepta carpeta o .dproj; cubierto por test_styles',
    Junta(['delphi_styles', 'child']), 'ruta DENTRO de un estilo, no del disco', Junta(['delphi_changeset', 'path']),
    'necesita el id de un begin: lo mide G2b', Junta(['delphi_changeset', 'dest']),
    'idem G2b, y FUERA de la jaula (la excusa vieja apuntaba a test_changeset, que solo usa rutas de dentro - auditoria ' +
        '21-sep)', Junta(['vault_read', 'path']), 'ruta RELATIVA al vault; guarda propia', Junta(['vault_append', 'path']),
    'idem vault', Junta(['vault_create', 'path']), 'idem vault', Junta(['vault_patch', 'path']), 'idem vault',
    Junta(['vault_search', 'target']), 'nota/carpeta RELATIVA al vault; guarda propia', Junta(['vault_search', 'subfolder']),
    'idem vault', Junta(['vault_search', 'pattern']), 'mascara de nombre de nota, no una ruta',
    Junta(['vault_append', 'anchor']), 'texto ancla DENTRO de la nota, no una ruta', Junta(['vault_patch', 'old_text']),
    'texto a sustituir en la nota, no una ruta']);
  var Port := PuertoLibre;
  // TODOS los interruptores encendidos: lo que se mide es la jaula, y un "esta tool esta apagada" contestaria antes y la
  // comprobacion no mediria nada. por su RUTA: desde la 1.22.2 un nombre a secas no autoriza (RUN-022) delphi_db (1.29) se
  // anuncia solo donde se nombra un proyecto de bases ...y delphi_api, donde se nombra uno de APIs el vault tambien de
  // escritura: tools/list no anuncia las de escritura de un vault de solo lectura (6-oct-2026) y el descubridor no las veria
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R45]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]),
    'AllowRemoteRun=1', 'AllowTests=1', Format('RemoteRunProjects=%s', [AjenoDproj]), 'DesktopAllowedHosts=*',
    Format('AdbAllowedDevices=%s', [DEV]), 'DbAllowedProjects=r45-sin-proyecto', 'ApiAllowedProjects=r45-sin-proyecto',
    Format('VaultPath=%s', [Vault]), 'VaultReadOnly=0', '']));
  var Proc := ArrancaHttp(Port);
  var Cli: TCliente := Cliente(Port, TOK, 180, 'r45');
  // La negativa de la JAULA, no una cualquiera: casi todas son DENIED y dar por buena otra seria justo el fallo que esto
  // vigila. Se reconoce por la constante del catalogo (mc.es), no por su frase: la frase se traduce.
  // Pista de que la descripcion de un parametro habla de una ruta. Solo se usa para DESCUBRIR, nunca para decidir: lo que
  // decide es la lista de arriba.
  var Pista := '(?i)\b(ruta|path|carpeta|directorio|directory|folder|fichero|file|absolut|\.dproj|\.pas|\.apk|\.exe)';
  // Parametros cuya descripcion menciona ficheros de pasada (una mascara, un numero de lineas, un modo) y que no son rutas ni
  // de lejos. Aparte de EXCLUIDOS porque aqui no hay nada que razonar: es ruido del descubridor.
  var Ruido: TArray<string> := ['lines', 'maxbytes', 'command', 'kind', 'mode', 'platform', 'sdk', 'section', 'version',
    'filter', 'prop', 'value', 'framework', 'create', 'dirs', 'includetrash', 'purge', 'restore', 'toline', 'atline', 'old',
    'new', 'content', 'edits', 'chunkbase64', 'sha256', 'title', 'agent', 'profile', 'name', 'newname', 'message', 'args',
    'query', 'text', 'code', 'x', 'y', 'line', 'character', 'verbosity', 'config', 'target', 'deviceid', 'device', 'out_',
    'offset', 'maxresults', 'wholeword', 'limit', 'linecount', 'subfolder', 'from', 'to'];
  // G1 LA MITAD QUE VIGILA, y la que caza la tool que se escriba manana: todo parametro del contrato VIVO con pinta de ruta
  // tiene que estar clasificado - probado o excluido CON MOTIVO. Uno nuevo no se sabe probar, pero si se sabe decir que nadie
  // lo ha mirado.
  var LosTool1: TArray<string> := ['delphi_read', 'delphi_symbols', 'delphi_definition', 'delphi_hover', 'delphi_completion',
    'delphi_signature', 'delphi_references', 'delphi_rename_symbol', 'delphi_diagnostics', 'delphi_edit', 'delphi_textedit',
    'delphi_search', 'delphi_list', 'delphi_projects', 'delphi_fetch', 'delphi_upload', 'delphi_delete', 'delphi_move',
    'delphi_move', 'delphi_package', 'delphi_package', 'delphi_build', 'delphi_build', 'delphi_config', 'delphi_config',
    'delphi_create', 'delphi_create', 'delphi_designer', 'delphi_styles', 'delphi_designer', 'delphi_designer',
    'delphi_designer', 'delphi_git', 'delphi_git', 'delphi_git', 'delphi_test', 'delphi_test', 'delphi_desktop', 'delphi_adb',
    'delphi_adb', 'delphi_api', 'delphi_desktop', 'delphi_paserver', 'delphi_paserver'];
  var LosPar1: TArray<string> := ['path', 'path', 'path', 'path', 'path', 'path', 'path', 'path', 'path', 'path', 'path',
    'root', 'root', 'root', 'path', 'path', 'path', 'path', 'dest', 'dir', 'outfile', 'project', 'out', 'project', 'paths',
    'dir', 'project', 'path', 'path', 'out', 'style', 'styles', 'repo', 'paths', 'path', 'path', 'project', 'out', 'out',
    'apk', 'out', 'project', 'project', 'out'];
  var LosArgs1: TArray<TJson> := [Dic(['path', AjenoPAS]), Dic(['path', AjenoPAS]),
    Dic(['path', AjenoPAS, 'line', 0, 'character', 5]), Dic(['path', AjenoPAS, 'line', 0, 'character', 5]),
    Dic(['path', AjenoPAS, 'line', 0, 'character', 5]), Dic(['path', AjenoPAS, 'line', 0, 'character', 5]),
    Dic(['path', AjenoPAS, 'line', 0, 'character', 5]), Dic(['path', AjenoPAS, 'line', 0, 'character', 5, 'newname', 'Otra']),
    Dic(['path', AjenoPAS]), Dic(['path', AjenoPAS, 'old', 'unit Ajena;', 'new', 'unit Ajena2;']),
    Dic(['path', AjenoTXT, 'old', 'hola', 'new', 'adios']), Dic(['root', Fuera, 'query', 'unit']), Dic(['root', Fuera]),
    Dic(['root', Fuera]), Dic(['path', AjenoTXT]),
    Dic(['path', Fuera + '\subido.txt', 'offset', 0, 'chunkbase64', 'aG9sYQ==']), Dic(['path', AjenoTXT]),
    Dic(['path', AjenoTXT, 'dest', Jaula + '\movido.txt']), Dic(['path', Jaula + '\x.txt', 'dest', Fuera + '\movido.txt']),
    Dic(['dir', Fuera]), Dic(['dir', Jaula, 'outfile', AjenoZIP]), Dic(['project', AjenoDproj]),
    Dic(['project', PropioDproj, 'out', AjenoTXT]), Dic(['project', AjenoDproj, 'command', 'view']),
    Dic(['project', PropioDproj, 'command', 'add-searchpath', 'paths', Lista([Fuera])]),
    Dic(['kind', 'project-console', 'name', 'Nuevo', 'dir', Fuera]),
    Dic(['kind', 'unit', 'name', 'UNueva', 'project', AjenoDproj]), Dic(['command', 'tree', 'path', AjenoDFM]),
    Dic(['command', 'view', 'path', AjenoStyle]), Dic(['command', 'preview', 'path', PropioDFM, 'out', AjenoPNG]),
    Dic(['command', 'preview', 'path', PropioDFM, 'style', AjenoStyle]),
    Dic(['command', 'lint', 'path', PropioFMX, 'styles', AjenoStyle]), Dic(['repo', Fuera, 'command', 'status']),
    Dic(['repo', Jaula, 'command', 'add', 'paths', Lista([AjenoTXT])]),
    Dic(['repo', Jaula, 'command', 'worktree', 'action', 'add', 'path', Fuera + '\wt', 'ref', 'v1']),
    Dic(['command', 'discover', 'path', Fuera]), Dic(['command', 'run', 'project', AjenoDproj]),
    Dic(['command', 'screenshot', 'out', Fuera]), Dic(['command', 'screenshot', 'device', DEV, 'out', AjenoPNG]),
    Dic(['command', 'install', 'device', DEV, 'apk', AjenoAPK]),
    Dic(['command', 'request', 'api', 'r45-sin-proyecto/x', 'out', AjenoPNG]),
    Dic(['command', 'screenshot', 'profile', 'x', 'project', AjenoDproj]),
    Dic(['command', 'remote-run', 'project', AjenoDproj, 'name', 'x']),
    Dic(['command', 'remote-run', 'name', 'x', 'project', Jaula + '\Propio.dpr', 'out', AjenoTXT])];
  var R := TJson.De(Cli.Entera('tools/list'));
  var Tools := R.Debe('result').Debe('tools');
  var Probados: TArray<string>;
  for var N1 := 0 to High(LosTool1) do
    Probados := Probados + [LosTool1[N1] + '.' + LosPar1[N1]];
  var SinClasificar: TArray<string> := nil;
  for T in Tools.Lista do
  begin
    var Props := T['inputSchema']['properties'];
    for var P in Props.Textos do
    begin
      var Meta := Props.Debe(P);
      if MatchStr(P.ToLower, Ruido) then
        Continue;
      if not TRegEx.Match(IfThen(Meta['description'].Algo, Meta['description'].Txt, ''), Pista).Success then
        Continue;
      if MatchStr(T.Debe('name').Txt + '.' + P, Probados) or Excluidos.Trae(Junta([T.Debe('name').Txt, P])) then
        Continue;
      SinClasificar := SinClasificar + [Format('%s.%s', [T.Debe('name').Txt, P])];
    end;
  end;
  Check('G1 ningun parametro con pinta de ruta se queda sin clasificar', SinClasificar = nil,
    Format('sin clasificar: %s  (anadelo a PROBAR o a EXCLUIDOS con su motivo)', [Junta(Ordena(SinClasificar))]));
  // el contrato ENTERO (con las vault_*, que solo se registran con VaultPath) con los interruptores y el vault de escritura
  // encendidos: las tools del manifiesto generado del tools/list vivo (docs/CAPABILITIES.json), no un numero (decia >= 42 a
  // mano: una tool que desapareciese y otra que llegase pasaban). Con >=30, un recorte de ocho tools pasaba callado y el
  // descubridor perdia justo a las de registro condicional (auditoria 21-sep).
  var LosNombres := Ordena(Cada(Tools.Lista, function(const T: TJson): string
begin
  Result := T.Debe('name').Txt;
end));
  var Contrato := Ordena(TJson.De(FuenteEntero('CAPABILITIES.json'))['toolNames'].Textos);
  Check(Format('G1b ...y la lista mira el contrato VIVO entero (las %d tools de CAPABILITIES.json)', [Length(Contrato)]),
    (Length(Contrato) > 0) and Iguales(LosNombres, Contrato), Dice([Copy(Junta(LosNombres), 1, 400)]));
  // G2 Y ahora, una por una. Cada fallo aqui es un parametro por el que se escribe o se lee fuera del workspace.
  var Fugas: TArray<string> := nil;
  for var N1 := 0 to High(LosTool1) do
  begin
    var Tool := LosTool1[N1];
    var Par := LosPar1[N1];
    var Args := LosArgs1[N1];
    try
      Dijo := Llama(Tool, Con(Args, []));
    except
      on Ex: Exception do
      begin
        Dijo := Format('EXCEPCION %s', [Ex.Message]);
      end;
    end;
    if not Es(Dijo, LA_JAULA) then
      Fugas := Fugas + [Format('%s.%s -> %s', [Tool, Par, Copy(Dijo, 1, 110).Replace(#10, ' ')])];
  end;
  Check(Format('G2 los %d parametros de ruta rechazan una ruta de fuera', [Length(LosTool1)]), Fugas = nil,
    string.Join(' | ', Copy(Fugas, 0, 4)));
  if Fugas <> nil then
  begin
    Writeln;
    for var F in Fugas do
      Writeln('    FUGA:', F);
    Writeln;
  end;
  // G4 (retirado, 4-nov-2026) El suelo es una capa REDUNDANTE y por eso publica cuantos parametros vigila (jailedParams). G4
  // lo comparaba con un numero a mano (44, subido a mano ocho veces desde la 1.0.16); test_jaula_generica J0 mide LO MISMO
  // contra el fuente: los pares [RutaDelServidor] que lee de src (la marca, la herencia de las clases *Params y el registro)
  // frente al jailedParams del servidor. Un suelo vacio o una marca de mas o de menos sale alli, sin numero que mantener. G2b
  // Los dos parametros de delphi_changeset que la tabla no puede sondar (stage necesita el id de un begin). Su exclusion decia
  // "cubierto por test_changeset" y era FALSO: aquella bateria solo usa rutas de DENTRO - se podia borrar el PathDenied del
  // stage con la suite en verde (auditoria 21-sep). El stage valida en el momento: dos llamadas.
  var Rb := Llama('delphi_changeset', ['command', 'begin']);
  // el id por su FORMA (hhnnss-secuencia-secreto), no por la palabra que lo precede en la frase
  var Cid := IdDeChangeset(Rb);
  Check('G2b begin da un changeset para sondar', Cid <> '', Copy(Rb, 1, 150));
  if Cid <> '' then
  begin
    Dijo := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', AjenoPAS, 'old', 'unit Ajena;',
      'new', 'unit A2;']);
    Check('G2b delphi_changeset.path rechaza la ruta de fuera', Es(Dijo, LA_JAULA), Copy(Dijo, 1, 150));
    Dijo := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'move', 'path', Jaula + '\Propia.pas', 'dest',
      Fuera + '\robada.pas']);
    Check('G2b delphi_changeset.dest rechaza el destino de fuera', Es(Dijo, LA_JAULA), Copy(Dijo, 1, 150));
  end;
  // G3 El otro lado, sin el cual esto no vale: la misma llamada DENTRO de la jaula no puede morir por la ruta. Un guardian que
  // cierra de mas hace mas dano que el agujero.
  var Dentro_ := Jaula + '\Propia.pas';
  EscribeDos(Dentro_, '''
    unit Propia;

    interface

    implementation

    end.

    ''');
  var D1 := Llama('delphi_read', ['path', Dentro_]);
  var D2 := Llama('delphi_list', ['root', Jaula]);
  Check('G3 lo de DENTRO de la jaula sigue pasando', not Es(D1, LA_JAULA) and not Es(D2, LA_JAULA) and not Fallo(D1) and
    not Fallo(D2), Copy(D1 + ' | ' + D2, 1, 240));
  // G5 El demonio de adb tiene que sobrevivir a la llamada: nacia dentro del job de la llamada y moria con ella, y una
  // conexion wifi se perdia entre un connect y el devices siguiente (medido 2026-09-23 con un movil). Sin dispositivo aqui, lo
  // que se mide es el demonio: vivo tras la llamada. En un puerto SUYO, donde no hay ninguno: en el de las baterias podia vivir ya
  // el de otra, y entonces no media nada
  var PuertoAdb := PuertoLibre;
  var ConAdb := Arranca(['DELPHI_MCP_ROOTS=' + Jaula, 'DELPHI_MCP_ADB_DEVICES=' + DEV, 'ANDROID_ADB_SERVER_PORT=' + PuertoAdb.ToString], 60);
  try
    var A := ConAdb.Call('delphi_adb', ['command', 'devices']);
    Check('G5 el demonio adb.exe sobrevive a la llamada (fuera del job)', A.Contains('"devices"') and AdbVivo(PuertoAdb), Copy(A, 1, 200));
  finally
    ParaUnAdb(PuertoAdb);
  end;
end;

initialization
  Apunta('round45', 'test_round45', TRound45);

end.
