unit Bat.ReadonlyRoots;

{ E2E battery for ReadOnlyRoots (2026-09-25): REFERENCE projects outside the
  jail that a workspace reads as its own and never writes.

  David, 2026-09-25: "que un agente trabaje con sus roots pero pueda ver otros
  proyectos, solo para aprender como se hacen las cosas" - and "manda
  ReadOnlyRoots sobre Roots: si duplican carpetas, readonly".

  Two servers: the FIRST owns the reference folder as a root and fabricates a
  real console project there with delphi_create (a read-only root cannot be
  written by the server under test, by definition). The SECOND is the one under
  test: Roots=A, ReadOnlyRoots=B, plus a third folder declared in BOTH lists to
  measure the precedence.

  De tests\python\test_readonly_roots.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TReadonlyRoots = class(TPrueba)
  strict private
    Otra: string;
    function Server(const Env: array of const): TCliente;
    function RefusedAsReference(const Sale: string): Boolean;
  public
    destructor Destroy; override;
    procedure Mide; override;
  end;

destructor TReadonlyRoots.Destroy;
begin
  inherited;
  // fuera de la carpeta de las baterias: lo que deja, por su nombre, y las carpetas solo si quedan vacias
  if TFile.Exists(Otra + '\viajera\v.txt') then
    DeleteFile(PChar(Otra + '\viajera\v.txt'));
  for var Suya in [Otra + '\viajera', Otra] do
    if (Otra <> '') and TDirectory.Exists(Suya) then
      QuitaCarpeta(Suya);
end;



function TReadonlyRoots.Server(const Env: array of const): TCliente;
begin
  // el handshake con el que esta bateria se presento siempre
  Result := Arranca(['DELPHI_MCP_ROOTS='] + EntornoDe(Env), 120, '', '', '', '2025-03-26');
end;

function TReadonlyRoots.RefusedAsReference(const Sale: string): Boolean;
begin
  Result := Rechazado(Sale) and Es(Sale, SR_REFERENCE_ROOT_FMT);
end;



procedure TReadonlyRoots.Mide;
var
  D: string;
begin
  // carpeta propia en vez de mc.carpeta(): la barre borra(), que quita antes los junctions y los ficheros de solo lectura del
  // repo git de la referencia
  var LA_BASE := Base + '\readonly-roots';
  // su propia copia del servidor, fuera de toda raiz (antes corria el compilado EN SU SITIO: logs y __delphi-temp en la
  // carpeta de build)
  // Roots
  var Mine := LA_BASE + '\mio';
  // ReadOnlyRoots
  var REF := LA_BASE + '\referencia';
  // in Roots AND ReadOnlyRoots: read-only wins
  var Both := LA_BASE + '\ambos';
  // neither: the plain jail
  var OUT_ := LA_BASE + '\fuera';
  for D in [Mine, REF, Both, OUT_] do
    CreaCarpeta(D);
  EscribeDos(OUT_ + '\Fuera.pas', '''
    unit Fuera;

    interface

    implementation

    end.

    ''');
  EscribeDos(Mine + '\Mio.pas', '''
    unit Mio;

    interface

    implementation

    end.

    ''');
  // a reference declared INSIDE a write root: moving or trashing its parent would take it along (the hole of 2026-09-25)
  var Nest := Mine + '\conref\RefDentro';
  CreaCarpeta(Nest);
  EscribeDos(Nest + '\dentro.txt', 'referencia');
  EscribeDos(Mine + '\conref\mio.txt', 'mio');
  // a second write root on ANOTHER drive, when the machine has one (the repo)
  Otra := EnOtraUnidad('mudanza-otra-unidad');
  var HAYOtra := Otra <> '';
  if HAYOtra then
  begin
    // tiene que estar en OTRA unidad, asi que vive en el repo: se barre al empezar (lo que dejo una pasada rota) y al salir
    // PASE LO QUE PASE
    CreaCarpeta(Otra);
  end;
  // 1) the reference project, made for real by a server that OWNS the folder
  var Maker: TCliente := Server(['DELPHI_MCP_ROOTS', REF + ';' + Both]);
  var Sale := Maker.Call('delphi_create', ['kind', 'project-console', 'dir', REF + '\Ref', 'name', 'Ref']);
  Check('fixture: proyecto de referencia creado', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 200));
  Sale := Maker.Call('delphi_create', ['kind', 'unit', 'name', 'URefUtil', 'project', REF + '\Ref\Ref.dpr']);
  Check('fixture: unit de referencia creada', Abre(Sale, SK_CREATE_CREADA_UNIT_LINEAS_FMT), Copy(Sale, 1, 200));
  Sale := Maker.Call('delphi_create', ['kind', 'project-console', 'dir', Both + '\Ambos', 'name', 'Ambos']);
  Check('fixture: proyecto en la carpeta doble creado', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 200));
  Cierra(Maker);
  var REFPAS := REF + '\Ref\URefUtil.pas';
  var REFDproj := REF + '\Ref\Ref.dproj';
  // the reference is a git repository with one commit: query must work, writes not
  var REFGIT := REF + '\Ref';
  Haz(['git', 'init', '-q'], REFGIT);
  Haz(['git', '-c', 'user.name=bateria', '-c', 'user.email=b@t', 'add', '-A'], REFGIT);
  Haz(['git', '-c', 'user.name=bateria', '-c', 'user.email=b@t', 'commit', '-q', '-m', 'ref'], REFGIT);
  // 2) the server under test
  var Srv_: TCliente := Server(['DELPHI_MCP_ROOTS', Mine + ';' + Both + IfThen(HAYOtra, ';' + Otra, ''),
    'DELPHI_MCP_READONLY_ROOTS', REF + ';' + Both + ';' + Nest]);
  // workspace announces them
  Sale := Llama('delphi_workspace', []);
  try
    D := TJson.Cargado(Sale).Txt;
    Check('workspace: readOnlyRoots listados', Alguno(TJson.De(D)['readOnlyRoots'].Textos, function(const R: string): Boolean
begin
  Result := R.ToLower.EndsWith('referencia');
end), Copy(Sale, 1, 300));
    Check('workspace: nota de referencia', Es(TJson.De(D)['readOnlyRootsNote'].Txt, SN_WORKSPACE_REFERENCE_NOTE),
      Copy(Sale, 1, 300));
    Check('workspace: la referencia NO esta entre los roots',
      not Alguno(TJson.De(D)['roots'].Textos, function(const R: string): Boolean
begin
  Result := R.ToLower.EndsWith('referencia');
end), Copy(Sale, 1, 300));
  except
    on E: Exception do
    begin
      Check('workspace: parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 200)]));
    end;
  end;
  // projects: listed, flagged, and the doubled folder walked once
  Sale := Llama('delphi_projects', []);
  try
    D := TJson.Cargado(Sale).Txt;
    var Items := DeCadaGrupo(TJson.De(D), 'projects');
    var RefLeido := LosQue(Items, function(const P: TJson): Boolean
begin
  Result := (P['name'].Txt = 'Ref.dproj');
end);
    var Amb := LosQue(Items, function(const P: TJson): Boolean
begin
  Result := (P['name'].Txt = 'Ambos.dproj');
end);
    Check('projects: el proyecto de referencia aparece', Length(RefLeido) = 1, Copy(Sale, 1, 400));
    Check('projects: ...marcado readOnly:true', (RefLeido <> nil) and RefLeido[0]['readOnly'].Si,
      Copy(Juntos(RefLeido), 1, 200));
    Check('projects: carpeta en Roots Y ReadOnlyRoots: UNA vez y readOnly', (Length(Amb) = 1) and Amb[0]['readOnly'].Si,
      Copy(Juntos(Amb), 1, 200));
  except
    on E: Exception do
    begin
      Check('projects: parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 300)]));
    end;
  end;
  Sale := Llama('delphi_projects', ['root', REF]);
  Check('projects root=referencia: listar es leer, no se rechaza', (TJson.De(Sale)['total'].Num = 1) and
    Iguales(Cada(DeCadaGrupo(TJson.De(Sale), 'projects'), function(const P: TJson): string
begin
  Result := P['name'].Txt;
end), ['Ref.dproj']), Copy(Sale, 1, 200));
  // reading works exactly like in the roots
  Sale := Llama('delphi_read', ['path', REFPAS]);
  Check('read en la referencia', Sale.Contains('unit URefUtil'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_search', ['root', REF, 'query', 'URefUtil']);
  Check('search en la referencia', Sale.Contains('URefUtil') and not Fallo(Sale), Copy(Sale, 1, 200));
  Sale := Llama('delphi_list', ['path', REF + '\Ref']);
  Check('list en la referencia', Sale.Contains('URefUtil.pas'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_symbols', ['path', REFPAS]);
  Check('symbols (LSP) en la referencia', Sale.TrimLeft.StartsWith('[') and Sale.Contains('"name":"interface"') and
    Sale.Contains('"range"'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_fetch', ['path', REFPAS, 'offset', 0]);
  Check('fetch en la referencia', Sale.Contains('"chunkBase64"') or Sale.Contains('"download"'), Copy(Sale, 1, 200));
  // every write is refused, with the reference message, and nothing changes
  var Before := Crudo(REFPAS);
  Sale := Llama('delphi_edit', ['path', REFPAS, 'old', 'unit URefUtil;', 'new', 'unit URefUtil2;']);
  Check('edit en la referencia: RECHAZADO como referencia', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  Sale := Llama('delphi_textedit', ['path', REF + '\nota.txt', 'create', True, 'content', 'x']);
  Check('textedit create en la referencia: RECHAZADO', RefusedAsReference(Sale) and not Existe(REF + '\nota.txt'),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_create', ['kind', 'unit', 'dir', REF + '\Ref', 'name', 'UNueva', 'project', REF + '\Ref\Ref.dpr']);
  Check('create en la referencia: RECHAZADO', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  Sale := Llama('delphi_move', ['path', REFPAS, 'dest', REF + '\Ref\UOtra.pas']);
  Check('move en la referencia: RECHAZADO', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  // copy only READS its source (David, 2026-09-25): a unit comes in from a reference, a whole project too (V19 of 1.23: it was
  // MOVE-004), and outside everything stays outside
  Sale := Llama('delphi_move', ['path', REFPAS, 'dest', Mine + '\UCopia.pas', 'copy', True]);
  Check('copy DESDE la referencia a mis roots: COPIADO (copiar solo LEE el origen)', Abre(Sale, SK_MOVE_COPIADO_FMT) and
    Existe(Mine + '\UCopia.pas'), Copy(Sale, 1, 200));
  // la copia es la del operador (V19: no se reescribe su cabecera) y es MIA: se edita
  var Ucopia := Mine + '\UCopia.pas';
  Check('...la copia trae los bytes del origen (su cabecera, como un operador)', Existe(Ucopia) and
    (Crudo(Ucopia) = Crudo(REFPAS)), Copy(Sale, 1, 200));
  Sale := Llama('delphi_edit', ['path', Ucopia, 'old', 'unit URefUtil;', 'new', 'unit UCopia;']);
  Check('...y es mia: su cabecera se edita', Abre(Sale, SK_EDIT_ESCRITO_EN_FMT) and TextoUtf8(Ucopia).Contains('unit UCopia;'),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_move', ['path', REF + '\Ref', 'dest', Mine + '\RefCopia', 'copy', True]);
  Check('copy del PROYECTO de referencia entero, un repo con su git dentro: COPIADO (V19)',
    Abre(Sale, SK_MOVE_COPIADO_FMT) and Existe(Mine + '\RefCopia\Ref.dproj') and TFile.Exists(Mine + '\RefCopia\.git\HEAD'),
    Copy(Sale, 1, 200));
  if TDirectory.Exists(Mine + '\RefCopia') then
    Borra(Mine + '\RefCopia');
  Sale := Llama('delphi_move', ['path', OUT_ + '\Fuera.pas', 'dest', Mine + '\UFuera.pas', 'copy', True]);
  Check('copy desde FUERA de todo: RECHAZADO (no se puede leer)', Rechazado(Sale) and Es(Sale, SR_JAIL_FMT) and
    not Existe(Mine + '\UFuera.pas'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_delete', ['path', REFPAS]);
  Check('delete en la referencia: RECHAZADO', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  Sale := Llama('delphi_build', ['project', REFDproj]);
  Check('build de la referencia: RECHAZADO (compilar escribe)', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  // (revisor de baterias, 18-oct-2026) un form de VERDAD en la referencia y una conversion que lo escribiria (to-binary de uno
  // de texto): X.dfm no existia y un NOT_FOUND valia; ahora la negativa es la de la referencia y los bytes siguen
  var Xdfm := REF + '\Ref\X.dfm';
  EscribeCrudo(Xdfm, 'object X: TX'#13#10'  Caption = ''x'''#13#10'end'#13#10);
  var Xantes := Crudo(Xdfm);
  Sale := Llama('delphi_designer', ['command', 'to-binary', 'path', Xdfm]);
  Check('to-binary en la referencia: RECHAZADO como referencia, nunca escrito', RefusedAsReference(Sale) and
    (Crudo(Xdfm) = Xantes), Copy(Sale, 1, 200));
  Check('la referencia sigue byte a byte', Crudo(REFPAS) = Before, '');
  // precedence: the doubled folder is read-only although it is a root
  Sale := Llama('delphi_edit', ['path', Both + '\Ambos\Ambos.dpr', 'old', 'program Ambos;', 'new', 'program Ambos2;']);
  Check('carpeta en Roots Y ReadOnlyRoots: escribir RECHAZADO (manda la referencia)', RefusedAsReference(Sale),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_read', ['path', Both + '\Ambos\Ambos.dpr']);
  Check('carpeta en Roots Y ReadOnlyRoots: leer OK', Sale.Contains('program Ambos'), Copy(Sale, 1, 200));
  // git: the QUERY half works on a reference repository, the writing half does not
  Sale := Llama('delphi_git', ['repo', REFGIT, 'command', 'status']);
  Check('git status en la referencia: consulta OK', Sale.StartsWith('exit=0') and not Fallo(Sale), Copy(Sale, 1, 200));
  Sale := Llama('delphi_git', ['repo', REFGIT, 'command', 'log']);
  Check('git log en la referencia: consulta OK', Sale.StartsWith('exit=0') and Sale.TrimRight.EndsWith(' ref'),
    Copy(Sale, 1, 200));
  // 1.19.0: sin args; add toma paths
  Sale := Llama('delphi_git', ['repo', REFGIT, 'command', 'add', 'paths', Lista(['.'])]);
  Check('git add en la referencia: RECHAZADO como referencia', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  // 1.19.0: branch solo lista; una rama nueva se crea con switch create=true
  Sale := Llama('delphi_git', ['repo', REFGIT, 'command', 'switch', 'branch', 'rama-nueva', 'create', True]);
  Check('git switch create=true en la referencia: RECHAZADO (crea)', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  // config: view reads, everything else writes
  Sale := Llama('delphi_config', ['project', REFDproj, 'command', 'view']);
  Check('config view en la referencia: OK', (TJson.De(Sale)['appType'].Txt = 'Console') and Sale.Contains('Ref.dproj'),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_config', ['project', REFDproj, 'command', 'set-version', 'version', '9.9.9']);
  Check('config set-version en la referencia: RECHAZADO', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  // add-unit / remove-unit only NAME the unit: one from the reference goes into MY project (its .dcu lands in my output) and
  // the reference is never written; one from outside everything is still refused (12th review: the gate asked the WRITE
  // question for a path nobody writes)
  Sale := Llama('delphi_create', ['kind', 'project-console', 'dir', Mine + '\MioApp', 'name', 'MioApp']);
  Check('fixture: proyecto propio para listar units', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 200));
  var MIODproj := Mine + '\MioApp\MioApp.dproj';
  var MIODPR := Mine + '\MioApp\MioApp.dpr';
  Sale := Llama('delphi_config', ['project', MIODproj, 'command', 'add-unit', 'path', REFPAS]);
  Check('config add-unit de una unit de la REFERENCIA en mi proyecto: OK (solo se nombra)', not Fallo(Sale) and
    TextoUtf8(MIODPR).Contains('URefUtil'), Copy(Sale, 1, 200));
  Check('...y la referencia sigue byte a byte', Crudo(REFPAS) = Before, '');
  Sale := Llama('delphi_config', ['project', MIODproj, 'command', 'remove-unit', 'path', REFPAS]);
  Check('config remove-unit de la misma: OK', not Fallo(Sale) and not TextoUtf8(MIODPR).Contains('URefUtil'),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_config', ['project', MIODproj, 'command', 'add-unit', 'path', OUT_ + '\Fuera.pas']);
  Check('config add-unit de una unit de FUERA de todo: RECHAZADO (jaula)', Rechazado(Sale) and Es(Sale, SR_JAIL_FMT) and
    not TextoUtf8(MIODPR).Contains('Fuera'), Copy(Sale, 1, 200));
  // rename: preview reads, apply writes
  Sale := Llama('delphi_rename_symbol', ['path', REFPAS, 'line', 1, 'character', 6, 'newname', 'UOtra', 'mode', 'apply']);
  Check('rename apply en la referencia: RECHAZADO', RefusedAsReference(Sale), Copy(Sale, 1, 200));
  // folder copies never leak what the session cannot read (25-sep-2026): a junction to a REFERENCE project is followed
  // (readable anyway); one to a folder outside everything is not, and the answer says so. The same for the safety copy a move
  // takes into the trash.
  var CE := Mine + '\conenlaces';
  CreaCarpeta(CE);
  EscribeDos(CE + '\propio.txt', 'mio');
  // a folder of the reference WITHOUT a project (with one, the copy is refused first: a project never lives in two places)
  CreaCarpeta(REF + '\docs');
  EscribeDos(REF + '\docs\nota.txt', 'de la casa');
  Ejecuta(['cmd', '/c', 'mklink', '/J', CE + '\aRef', REF + '\docs']);
  Ejecuta(['cmd', '/c', 'mklink', '/J', CE + '\aFuera', OUT_]);
  Check('fixture: dos junctions (a la referencia y a fuera)', TDirectory.Exists(CE + '\aRef') and
    TDirectory.Exists(CE + '\aFuera'), CE);
  Sale := Llama('delphi_move', ['path', CE, 'dest', Mine + '\copia', 'copy', True]);
  Check('copy: COPIADO', Abre(Sale, SK_MOVE_COPIADO_FMT), Copy(Sale, 1, 200));
  Check('copy: lo propio se copia', Existe(Mine + '\copia\propio.txt'), Copy(Sale, 1, 200));
  Check('copy: el junction a la REFERENCIA se sigue (se podia leer)', Existe(Mine + '\copia\aRef\nota.txt'),
    Copy(Sale, 1, 300));
  Check('copy: el junction a FUERA no se sigue: nada de fuera entra', not Existe(Mine + '\copia\aFuera'), Copy(Sale, 1, 300));
  Check('copy: la respuesta dice que enlace no se siguio', Es(Sale, SN_COPY_LINKS_NOT_FOLLOWED_FMT) and
    Sale.Contains('aFuera'), Copy(Sale, 1, 400));
  Sale := Llama('delphi_move', ['path', CE, 'dest', Mine + '\movida']);
  var Fuga := LosQue(Debajo(Mine + '\' + PAPELERA), function(const Ruta: string): Boolean
begin
  Result := ExtractFileName(Ruta).StartsWith('Fuera');
end);
  Check('move: la copia de seguridad en la papelera tampoco se trae lo de fuera', Abre(Sale, SK_MOVE_MOVIDO_FMT) and
    (Fuga = nil), Copy(Junta(Fuga), 1, 200) + ' ' + Copy(Sale, 1, 200));
  // the hole of v0.16..v1.3.0: TDirectory.Move walked the junctions, brought what was behind them into the jail and DELETED it
  // from its place
  Check('move: lo de detras del junction a FUERA sigue en su sitio', Existe(OUT_ + '\Fuera.pas'), Junta(Nombres(OUT_)));
  Check('move: lo de detras del junction a la REFERENCIA sigue en su sitio', Existe(REF + '\docs\nota.txt'),
    Junta(Nombres(REF + '\docs')));
  Check('move: los junctions viajan como ENLACES', EsEnlace(Mine + '\movida\aFuera') and EsEnlace(Mine + '\movida\aRef'),
    Junta(Nombres(Mine + '\movida')));
  Check('move: la referencia sigue siendo un repo entero', TDirectory.Exists(REFGIT + '\.git\objects') and Existe(REFPAS), '');
  for var J in [Mine + '\movida\aRef', Mine + '\movida\aFuera'] do
  begin
    if TDirectory.Exists(J) then
    begin
      // quita el junction, nunca lo de detras
      QuitaCarpeta(J);
    end;
  end;
  // a folder that HOLDS a reference is refused whole; what is mine next to it is not
  Sale := Llama('delphi_delete', ['path', Mine + '\conref']);
  Check('delete de la carpeta que CONTIENE una referencia: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_MUDANZA_PROTEGIDA_FMT),
    Copy(Sale, 1, 300));
  Sale := Llama('delphi_move', ['path', Mine + '\conref', 'dest', Mine + '\conref2']);
  Check('move de la carpeta que CONTIENE una referencia: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_MUDANZA_PROTEGIDA_FMT),
    Copy(Sale, 1, 300));
  Check('...y la referencia de dentro sigue en su sitio', Existe(Nest + '\dentro.txt') and not Existe(Mine + '\conref2'), '');
  Check('...sin copias en la papelera de un move rechazado', not Existe(Mine + '\' + PAPELERA) or
    not Alguno(Debajo(Mine + '\' + PAPELERA) + Debajo(Mine + '\' + PAPELERA, True), function(const Ruta2: string): Boolean
begin
  Result := ExtractFileName(Ruta2).Contains('conref');
end), '');
  Sale := Llama('delphi_delete', ['path', Mine + '\conref\mio.txt']);
  Check('lo mio de al lado de la referencia SI se borra', Abre(Sale, SK_FILE_BORRADO_PAPELERA_FMT), Copy(Sale, 1, 200));
  // a folder moves only as a rename: to another drive it is refused whole
  if HAYOtra then
  begin
    var VIA := Mine + '\viajera';
    CreaCarpeta(VIA);
    EscribeDos(VIA + '\v.txt', 'v');
    Sale := Llama('delphi_move', ['path', VIA, 'dest', Otra + '\viajera']);
    Check('move de carpeta a OTRA unidad: RECHAZADO con el camino (copy + delete)', Rechazado(Sale) and
      Es(Sale, SR_MUDANZA_OTRA_UNIDAD_FMT) and Sale.Contains('copy=true'), Copy(Sale, 1, 300));
    Check('...y no se ha movido ni copiado nada', Existe(VIA + '\v.txt') and not Existe(Otra + '\viajera'), '');
    Sale := Llama('delphi_move', ['path', VIA, 'dest', Otra + '\viajera', 'copy', True]);
    Check('copy=true a otra unidad: COPIADO (el camino legitimo)', Abre(Sale, SK_MOVE_COPIADO_FMT) and
      Existe(Otra + '\viajera\v.txt'), Copy(Sale, 1, 200));
    // ...y un FICHERO igual (V19 de la 1.23: un move es un rename en su unidad; hasta la 1.22, TFile.Move lo copiaba y lo
    // borraba, siguiendo un symlink)
    var VF := Mine + '\viajero.txt';
    EscribeDos(VF, 'v');
    Sale := Llama('delphi_move', ['path', VF, 'dest', Otra + '\viajero.txt']);
    Check('move de un FICHERO a OTRA unidad: RECHAZADO con el camino, y sigue en su sitio (V19)', Rechazado(Sale) and
      Es(Sale, SR_MUDANZA_OTRA_UNIDAD_FMT) and Existe(VF) and not Existe(Otra + '\viajero.txt'), Copy(Sale, 1, 300));
  end
  else
    Writeln('NOTA: sin otra unidad en esta maquina: el rechazo entre unidades no se mide');
  // my own roots still work, and outside is still outside
  Sale := Llama('delphi_edit', ['path', Mine + '\Mio.pas', 'old', 'unit Mio;', 'new', 'unit Mio; // mio']);
  Check('mis roots: escribir sigue OK', Abre(Sale, SK_EDIT_ESCRITO_EN_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_read', ['path', OUT_ + '\Fuera.pas']);
  Check('fuera de todo: sigue vetado', Rechazado(Sale) and Es(Sale, SR_JAIL_FMT), Copy(Sale, 1, 200));
  Cierra(Srv_);
end;

initialization
  Apunta('readonly_roots', 'readonly-roots battery', TReadonlyRoots);

end.
