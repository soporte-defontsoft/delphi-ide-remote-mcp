unit Bat.V012;

{ E2E battery for v0.12.0-beta:
  - virtual drive units (srvX:) round trip, byte-fidelity exemptions, masking
    of jail rejections, 8.3-immune single rule, boundary false positives;
  - delphi_edit: delete mode, blank-line message, insert rutina-global in .dpr
    (between uses and the main begin), insert metodo into the implicit
    published section of a form class;
  - acentos= metric without the BOM;
  - git commit/tag messages via -F (double quotes survive);
  - Roots parsing: surrounding quotes tolerated, invalid roots fail CLOSED.

  De tests\python\test_v012.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Lsp.Papelera, Bat.Ide, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba,
    Lsp.Texts;

{$TEXTBLOCK LF}

const
  SRC = 'unit Dentro;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
      'Uno;'#13#10#13#10'implementation'#13#10#13#10'procedure Uno;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  DPR = 'program Mini;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10'  ' +
      'System.SysUtils;'#13#10#13#10'begin'#13#10'  Writeln(1);'#13#10'end.'#13#10;
  FORM = 'unit UF;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes;'#13#10#13#10'type'#13#10'  ' +
      'TFormPrueba = class(TObject)'#13#10'    Nombre: string;'#13#10'  private'#13#10'    FDato: Integer;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  DFM = 'object FormPrueba: TFormPrueba'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'end'#13#10;

type
  TV012 = class(TPrueba)
  strict private
    Dep: string;
    Deployproj: string;
    function Start(const Envroots: string; const ExtraEnv: TArray<string> = nil): TCliente;
    function DepsIn(const Xml: string): Integer;
    function OneShot(const Envroots: string; const Tool: string; const Args: array of const; const ExtraEnv: TArray<string> = nil): string;
  public
    procedure Mide; override;
  end;

function TV012.Start(const Envroots: string; const ExtraEnv: TArray<string> = nil): TCliente;
begin
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Envroots] + ExtraEnv;
  var S: TCliente := Arranca(Env, 90, '', '', 'v012-battery');
  Exige(S.Inicio <> '', 'no initialize response');
  Result := S;
end;

function TV012.DepsIn(const Xml: string): Integer;
begin
  var Rel := ExtractRelativePath(ExtractFileDir(Deployproj) + '\', Dep);
  Result := Veces('<DeployFile Include="' + Dep + '"', Xml) + Veces('<DeployFile Include="' + Rel + '"', Xml);
end;

function TV012.OneShot(const Envroots: string; const Tool: string; const Args: array of const; const ExtraEnv: TArray<string> = nil): string;
begin
  var S: TCliente := Start(Envroots, ExtraEnv);
  var Sale := S.Call(Tool, Args);
  Cierra(S);
  Result := Sale;
end;

{ Los value= de cada <Platform> de un .dproj, leido por un lector de XML de verdad; uno que dice que esta roto, si lo esta. }
function PlataformasDe(const AXml: string): TArray<string>;
begin
  try
    Result := NodosXml(AXml, '//*[local-name()="Platform"][@value]', function(N: Variant): string
      begin
        Result := AtributoXml(N, 'value');
      end);
  except
    on E: Exception do
      Result := ['XML ROTO: ' + E.Message];
  end;
end;

function Cuantas(const ALista: TArray<string>; const AUna: string): Integer;
begin
  Result := 0;
  for var X in ALista do
    Inc(Result, Ord(X = AUna));
end;

procedure TV012.Mide;
var
  Ps: TArray<string>;
  Fd: TJson;
  Txt: string;
begin
  // mc.carpeta vacia tambien los objetos de SOLO LECTURA del .git que deja una pasada
  // su propia copia, fuera de la jaula: el compilado no se ejecuta en su sitio
  var Inside := Base + '\permitido';
  CreaCarpeta(Inside);
  // the real drive of the jail
  var Drive := Copy(Inside, 1, 1).ToUpper;
  // its virtual form
  var Vjail := Virtual(Inside);
  EscribeCrudo(Inside + '\Dentro.pas', AAnsi(SRC));
  // file whose CONTENT carries a real path + a boundary false-positive bait
  var Bait := 'linea con ruta real ' + Drive + ':\carpeta\f.txt'#13#10'refspec HEA' + Drive + ':\no-es-ruta'#13#10;
  EscribeCrudo(Inside + '\contenido.txt', AAnsi(Bait));
  EscribeCrudo(Inside + '\Mini.dpr', AAnsi(DPR));
  EscribeCrudo(Inside + '\UF.pas', AAnsi(FORM));
  // ...y su .dfm: C1 mide la seccion published IMPLICITA de una FORM, y desde la 1.34 (C2) esa seccion es la published solo en
  // la clase raiz de un designer de su unidad (sin el, se crea la seccion: test_published_134)
  EscribeCrudo(Inside + '\UF.dfm', AAnsi(DFM));
  var Srv_: TCliente := Start(Inside);
  var INPAS := Inside + '\Dentro.pas';
  var VPAS := Virtual(INPAS);
  // virtual drive units: outbound masking
  var Sale := Llama('delphi_workspace', []);
  var Ws := TJson.Cargado(Sale);
  Check('workspace: roots salen con unidad virtual', Ws.Debe('roots').Algo and
    Ws.Debe('roots').Debe('[0]').Txt.ToLower.StartsWith(Virtual(Drive + ':')), Sale);
  Check('workspace: la unidad real no viaja', not Sale.Contains(Drive + ':\'), Sale);
  Check('workspace: la nota explica las unidades virtuales', Es(Ws['note'].Txt, SN_WORKSPACE_NOTE_FMT), Sale);
  Sale := Llama('delphi_read', ['path', Inside + '\nada.pas']);
  Check('read: rechazo "no existe" enmascarado (la exencion es solo para contenido)', Sale.Contains(Virtual(Drive + ':')) and
    not Sale.Contains(Drive + ':\'), Sale);
  var Outside := Base + '\prohibido';
  CreaCarpeta(Outside);
  Sale := Llama('delphi_edit', ['path', Outside + '\x.pas', 'old', 'a', 'new', 'b']);
  Check('rechazo enjaulado: roots del mensaje enmascarados', Es(Sale, SR_JAIL_FMT) and Sale.Contains(Virtual(Drive + ':')) and
    not Sale.Contains(Drive + ':\'), Sale);
  // inbound expansion: whole cycle through the virtual unit
  Sale := Llama('delphi_read', ['path', VPAS]);
  Check('read por unidad virtual', Sale.Contains('unit Dentro'), Sale);
  Sale := Llama('delphi_edit', ['path', VPAS, 'old', 'unit Dentro;', 'new', 'unit Dentro; // virtual']);
  Check('edit por unidad virtual', Abre(Sale, SK_EDIT_ESCRITO_EN_FMT), Sale);
  // byte fidelity: read/fetch content is NEVER masked
  Sale := Llama('delphi_read', ['path', Inside + '\contenido.txt']);
  Check('read: contenido con ruta real intacto (sin enmascarar)', Sale.Contains(Drive + ':\carpeta\f.txt'), Sale);
  Check('read: cebo de falso positivo intacto', Sale.Contains('HEA' + Drive + ':\no-es-ruta'), Sale);
  // search DOES mask its result lines, but must not touch the bait (letter before the drive letter = not a path start) pattern
  // *.txt: el cebo vive en contenido.txt, y el juego de Delphi por defecto no lo mira (total 0: el check pasaba sin un solo
  // acierto; revisor de baterias de la 1.27)
  Sale := Llama('delphi_search', ['root', Inside, 'query', 'refspec', 'pattern', '*.txt']);
  // con su control: el acierto SALE y trae el cebo entero (un search que fallara tampoco traia 'HEAsrv') (revisor de baterias
  // de la 1.27)
  Check('search: falso positivo NO enmascarado', not Sale.Contains('HEAsrv') and not Fallo(Sale) and
    Alguno(Aciertos(TJson.De(Sale)), function(const H: TJson): Boolean
    begin
      Result := H['text'].Trae('HEA' + Drive + ':\no-es-ruta');
end), Sale);
  // ...pero el TEXTO de un acierto viaja verbatim desde la 1.0.4 (no pasa por el enmascarador), asi que el limite de la regla
  // (una letra delante de la unidad no abre una ruta) se mide en un texto que SI se enmascara: el eco de una negativa (revisor
  // de baterias de la 1.27)
  Sale := Llama('delphi_test', ['command', 'refspec HEA' + Drive + ':\no-es-ruta']);
  Check('mascara: una letra pegada delante de la unidad no la abre (el eco sale intacto)', Abre(Sale, SR_TEST_CMD_FMT) and
    Sale.Contains('HEA' + Drive + ':\no-es-ruta') and not Sale.Contains('HEAsrv'), Copy(Sale, 1, 200));
  // delete / blank
  Sale := Llama('delphi_edit', ['path', VPAS, 'old', 'procedure Uno;', 'new', '', 'atline', 5]);
  Check('blanquear linea: mensaje claro', Abre(Sale, SK_EDIT_BLANQUEADA_LINEA_FMT) and (Sale.Split([#10])[0]).Contains(' 5 '),
    Sale);
  Sale := Llama('delphi_edit', ['path', VPAS, 'old', '  Nombre: string;', 'delete', True]);
  Check('delete: rechaza ancla inexistente en este fichero', Rechazado(Sale) and Es(Sale, SR_ANCLA_NO_ESTA_FMT), Sale);
  Sale := Llama('delphi_read', ['path', VPAS]);
  var LinesBefore := Veces(#10, Sale);
  Sale := Llama('delphi_edit', ['path', VPAS, 'old', 'unit Dentro; // virtual', 'delete', True]);
  Check('delete: borra la linea entera', Abre(Sale, SK_EDIT_BORRADA_LINEA_FMT) and (Sale.Split([#10])[0]).Contains(' 1 '),
    Sale);
  Sale := Llama('delphi_read', ['path', VPAS]);
  Check('delete: la linea ya no existe', not Sale.Contains('unit Dentro; // virtual') and (Veces(#10, Sale) = LinesBefore - 1),
    Sale);
  // restore sanity: put the unit header back so the file stays a unit
  Llama('delphi_edit', ['path', VPAS, 'old', 'interface', 'new', 'unit Dentro;'#10'interface', 'atline', 2]);
  Sale := Llama('delphi_edit', ['path', VPAS, 'old', 'implementation', 'new', 'algo', 'delete', True]);
  Check('delete: new junto a delete rechazado', Rechazado(Sale) and Es(Sale, SR_EDIT_DELETE_TRUE_LLEVA_NEW), Sale);
  // B3: rutina-global inside a .dpr
  var DPRPath := Inside + '\Mini.dpr';
  Sale := Llama('delphi_edit', ['path', DPRPath, 'insert', 'rutina-global', 'code', '''
    procedure Saluda;
    begin
      Writeln('hola');
    end;
    ''']);
  Check('dpr: insert rutina-global aceptado', Es(Sale, SK_EDIT_INSERT_RUTINA_DPR_FMT), Sale);
  var Raw := DeAnsi(Crudo(DPRPath));
  var Iuses := Raw.IndexOf('System.SysUtils;');
  var Iproc := Raw.IndexOf('procedure Saluda;');
  var Imain := Raw.IndexOf('begin'#13#10'  Writeln(1);');
  Check('dpr: rutina entre uses y begin principal', (-1 < Iuses) and (Iuses < Iproc) and (Iproc < Imain),
    Dice([Iuses, Iproc, Imain]));
  Sale := Llama('delphi_edit', ['path', DPRPath, 'insert', 'metodo', 'inclass', 'TX', 'code',
    'procedure Nada;'#10'begin'#10'end;']);
  Check('dpr: insert metodo rechazado con guia', Es(Sale, SR_EDIT_INSERT_METODO_APLICA_DPR), Sale);
  // C1: metodo en la seccion published implicita
  var UF := Inside + '\UF.pas';
  Sale := Llama('delphi_edit', ['path', UF, 'insert', 'metodo', 'inclass', 'TFormPrueba', 'visibility', 'published', 'code', '''
    procedure BotonClick(Sender: TObject);
    begin
      FDato := 1;
    end;
    ''']);
  Check('published implicita: aceptado', Es(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT), Sale);
  Raw := DeAnsi(Crudo(UF));
  var Icls := Raw.IndexOf('TFormPrueba = class(TObject)');
  var Idecl := Raw.IndexOf('procedure BotonClick(Sender: TObject);');
  var Ipriv := Raw.IndexOf('private');
  Check('published implicita: declaracion tras la cabecera de la clase', (-1 < Icls) and (Icls < Idecl) and (Idecl < Ipriv),
    Dice([Icls, Idecl, Ipriv]));
  var Iimpl := Raw.IndexOf('procedure TFormPrueba.BotonClick');
  Check('published implicita: implementacion cualificada presente', Iimpl > Ipriv, Cola(Raw, 200));
  // C7 del cierre de la 1.32.0: la seccion que la clase no tiene se CREA (era EDIT-055, una negativa), donde la guarda el IDE:
  // delante de la primera de rango mayor (strict private, private, strict protected, protected, public, published), o al final
  // de la clase
  Sale := Llama('delphi_edit', ['path', UF, 'insert', 'metodo', 'inclass', 'TFormPrueba', 'visibility', 'protected', 'code',
    'procedure Otra;'#10'begin'#10'end;']);
  Raw := DeAnsi(Crudo(UF));
  Ipriv := Raw.IndexOf('  private'#13#10);
  var Iprot := Raw.IndexOf('  protected'#13#10);
  var Iotra := Raw.IndexOf('    procedure Otra;');
  var Ifin := Raw.IndexOf('  end;', Iotra);
  Check('C7 protected en una clase sin ella: se crea al final, tras private, con la sangria de la seccion (ROJO contra ' +
      'la 1.31.0: EDIT-055)', Es(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and Es(Sale, SN_EDIT_SECCION_CREADA_FMT) and
    (-1 < Ipriv) and (Ipriv < Iprot) and (Iprot < Iotra) and (Iotra < Ifin),
    Dice([Copy(Sale, 1, 300), Ipriv, Iprot, Iotra, Ifin]));
  Sale := Llama('delphi_edit', ['path', UF, 'insert', 'metodo', 'inclass', 'TFormPrueba', 'visibility', 'strict  private',
    'code', 'procedure Escondida;'#10'begin'#10'end;']);
  Raw := DeAnsi(Crudo(UF));
  var Istr := Raw.IndexOf('  strict private'#13#10);
  var Iesc := Raw.IndexOf('    procedure Escondida;');
  Ipriv := Raw.IndexOf('  private'#13#10);
  Check('C7 strict private (con dos espacios): se crea ANTES de private, escrita como el IDE',
    Es(Sale, SN_EDIT_SECCION_CREADA_FMT) and Sale.Contains('before its ''private'' section') and (-1 < Istr) and
    (Istr < Iesc) and (Iesc < Ipriv), Dice([Copy(Sale, 1, 300), Istr, Iesc, Ipriv]));
  var UP := Inside + '\UP.pas';
  EscribeCrudo(UP, 'unit UP;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TSoloPublica = class'#13#10'  ' +
      'public'#13#10'    procedure Uno;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'procedure ' +
      'TSoloPublica.Uno;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_edit', ['path', UP, 'insert', 'metodo', 'inclass', 'TSoloPublica', 'visibility', 'private', 'code',
    'procedure Dos;'#10'begin'#10'end;']);
  Raw := DeAnsi(Crudo(UP));
  Ipriv := Raw.IndexOf('  private'#13#10);
  var Idos := Raw.IndexOf('    procedure Dos;');
  var Ipub := Raw.IndexOf('  public'#13#10);
  Check('C7 private en una clase que solo tiene public: se crea ANTES de public', Es(Sale, SN_EDIT_SECCION_CREADA_FMT) and
    (-1 < Ipriv) and (Ipriv < Idos) and (Idos < Ipub) and Raw.Contains('procedure TSoloPublica.Dos;'),
    Dice([Copy(Sale, 1, 300), Ipriv, Idos, Ipub]));
  var Antes := Crudo(UP);
  Sale := Llama('delphi_edit', ['path', UP, 'insert', 'metodo', 'inclass', 'TSoloPublica', 'visibility', 'protectd', 'code',
    'procedure Tres;'#10'begin'#10'end;']);
  Check('C7 una palabra que no es una visibilidad no crea nada: EDIT-142 y el fichero como estaba', Rechazado(Sale) and
    Es(Sale, SR_EDIT_VISIBILIDAD_NO_ES_FMT) and (Crudo(UP) = Antes), Sale);
  // B2: acentos= sin contar el BOM
  var NU := Inside + '\Nueva.Unidad.pas';
  // (era delphi_edit createunit, que salio en la 1.28: la unit suelta de delphi_create dice su encoding)
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'Nueva.Unidad', 'dir', Inside]);
  Check('unit nueva: informa el encoding', Abre(Sale, SN_CREATE_UNIT_SUELTA_FMT) and Sale.Contains(', encoding '), Sale);
  Sale := Llama('delphi_read', ['path', NU]);
  Check('accents=0 en unit nueva sin acentos (BOM fuera de la cuenta)', Sale.Contains('accents=0'), Sale);
  // B1: git commit con comillas
  var Gitdir := Inside + '\repo';
  CreaCarpeta(Gitdir);
  // 1.19.0: sin args; config por name, add por paths y el cuerpo entero del ultimo commit con log format=full count=1
  Sale := Llama('delphi_git', ['repo', Gitdir, 'command', 'init']);
  if Sale.Contains('exit=0') then
  begin
    Llama('delphi_git', ['repo', Gitdir, 'command', 'config', 'name', 'user.name', 'message', 'Test Bot']);
    Llama('delphi_git', ['repo', Gitdir, 'command', 'config', 'name', 'user.email', 'message', 'bot@test.local']);
    Llama('delphi_textedit', ['path', Gitdir + '\a.txt', 'create', True, 'content', 'hola'#10]);
    Llama('delphi_git', ['repo', Gitdir, 'command', 'add', 'paths', Lista(['.'])]);
    var MSG := 'fix: "comillas dobles" y ''simples'' con acentos (ó)';
    Sale := Llama('delphi_git', ['repo', Gitdir, 'command', 'commit', 'message', MSG]);
    Check('commit con comillas: exit=0', Sale.Contains('exit=0'), Sale);
    Sale := Llama('delphi_git', ['repo', Gitdir, 'command', 'log', 'format', 'full', 'count', 1]);
    Check('commit con comillas: el mensaje sobrevive byte a byte', Sale.Contains('"comillas dobles"') and Sale.Contains('(ó)'),
      Sale);
  end
  else
    Check('git disponible para la prueba de commit', False, Sale);
  // R3-1: LSP URIs must not leak the real drive (file:///D%3A/...)
  Sale := Llama('delphi_symbols', ['path', VPAS]);
  // sobre un arbol de simbolos que CONTESTO: una negativa tampoco traia %3A (revisor de baterias de la 1.27)
  Check('LSP: la URI no filtra la unidad real (%3A)', not Fallo(Sale) and not Sale.Contains(Drive + '%3A') and
    not Sale.Contains(Drive + '%3a'), Copy(Sale, 1, 200));
  // C1-bis: published declaration AFTER the fields, never before
  var Form2 := Inside + '\UF2.pas';
  EscribeCrudo(Form2, AAnsi(FORM.Replace('TFormPrueba', 'TFormDos')));
  EscribeCrudo(Form2.Substring(0, Length(Form2) - 4) + '.dfm', AAnsi(DFM.Replace('FormPrueba', 'FormDos')));
  Sale := Llama('delphi_edit', ['path', Form2, 'insert', 'metodo', 'inclass', 'TFormDos', 'visibility', 'published', 'code',
    'procedure BotonClick(Sender: TObject);'#10'begin'#10'end;']);
  Check('C1-bis: insert aceptado', Es(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) or
    Es(Sale, SK_EDIT_INSERT_METODO_SOLO_IMPL_FMT), Copy(Sale, 1, 150));
  Raw := DeAnsi(Crudo(Form2));
  var Icampo := Raw.IndexOf('Nombre: string;');
  Idecl := Raw.IndexOf('procedure BotonClick(Sender: TObject);');
  Ipriv := Raw.IndexOf('private');
  Check('C1-bis: declaracion DESPUES del campo y antes de private (no E2169)', (-1 < Icampo) and (Icampo < Idecl) and
    (Idecl < Ipriv), Dice([Icampo, Idecl, Ipriv]));
  // delphi_report: works at every level, one .md per report
  // el del proceso local: sin workspace
  var Rdir := Buzon(ExtractFileDir(Exe) + '\' + INFORMES);
  // F1-9 (1.29): sin agent=, la carpeta del nombre que dio el cliente al saludar (el de start), como delphi_messages; la raiz,
  // solo para quien no dio ninguno (abajo, con su propio servidor)
  var Sdir := Rdir + '\v012-battery';
  var Before := Ficheros(Sdir, '*.md');
  Sale := Llama('delphi_report', ['message', 'Al usar delphi_x paso Y, esperaba Z.', 'title', 'Prueba de la bateria', 'kind',
    'bug', 'from', 'test_v012']);
  Check('report: aceptado y guardado', Abre(Sale, SN_REPORT_OK_FMT) and Sale.Contains('.md'), Copy(Sale, 1, 150));
  var NewFiles := Menos(Ficheros(Sdir, '*.md'), Before);
  Check('report: creo exactamente 1 fichero .md', Length(NewFiles) = 1, Junta(NewFiles));
  if NewFiles <> nil then
  begin
    Txt := TextoUtf8(NewFiles[0]);
    // la version y la fecha por su VALOR (la del fuente y la de hoy), no por la etiqueta en ingles
    Check('report: lleva version, fecha y mensaje',
      Txt.Contains(CadenaDelFuente('Server/Lsp.Texts.pas', 'SERVER_VERSION')) and
      Txt.Contains(FormatDateTime('yyyy-mm-dd', Now)) and Txt.Contains('esperaba Z'), Copy(Txt, 1, 200));
  end;
  Sale := Llama('delphi_report', ['message', '']);
  Check('report: mensaje vacio rechazado', Rechazado(Sale) and Es(Sale, SR_REPORT_EMPTY), Copy(Sale, 1, 120));
  // delphi_report: "agent" groups reports in a folder per emitter
  var Adir := Rdir + '\bateria-v012';
  Sale := Llama('delphi_report', ['message', 'reporte con carpeta de agente', 'title', 'agente', 'kind', 'question', 'agent',
    'Bateria V012!']);
  Check('report agent: aceptado y cita la subcarpeta', Abre(Sale, SN_REPORT_OK_FMT) and Sale.Contains('bateria-v012/'),
    Copy(Sale, 1, 150));
  var Afiles := Ficheros(Adir, '*.md');
  Check('report agent: el .md cae en reports/<agente>/ (slug normalizado)', Length(Afiles) = 1, Junta(Afiles));
  if Afiles <> nil then
  begin
    Txt := TextoUtf8(Afiles[0]);
    Check('report agent: la cabecera lleva Agent', Txt.Contains('**Agent**: bateria-v012'), Copy(Txt, 1, 250));
    Borra(Afiles[0]);
  end;
  try
    QuitaCarpeta(Adir);
  except
  end;
  Sale := Llama('delphi_report', ['message', 'sin agente, el del saludo', 'title', 'saludo', 'kind', 'question']);
  // el nombre del .md por SU forma, no por la frase que lo rodea; None si no lo trae (antes '?', y el check de abajo pasaba
  // sin mirar nada)
  var M := TRegEx.Match(Sale, '\S+\.md\b');
  var SavedName: string;
  if M.Success then
    SavedName := M.Value
  else
    SavedName := '';
  Check('report sin agent: en la carpeta del nombre del saludo (v012-battery/), como delphi_messages',
    Abre(Sale, SN_REPORT_OK_FMT) and (SavedName <> '') and SavedName.StartsWith('v012-battery/'), Copy(Sale, 1, 150));
  // git dangerous options refused at the GATE (both access levels) 1.19.0: sin args; una opcion de git ni se puede escribir
  // (args, GIT-068: lo mide UNA vez test_git_argfilter; con un token de solo lectura, test_http_auth). El campo donde una
  // revision viaja suelta (ref) lo juzga git (rev-parse: GIT-070), con la segunda barrera detras (empieza por '-': GIT-075)
  var PWN := Inside + '\PWNED.txt';
  Sale := Llama('delphi_git', ['repo', Gitdir, 'command', 'diff', 'ref', '--output=' + PWN]);
  Check('git: una opcion en ref no es una revision: la para el juez (GIT-070), no la segunda barrera', Rechazado(Sale) and
    Es(Sale, SR_GIT_REF_NO_VALE_FMT) and not Sale.Contains('exit='), Copy(Sale, 1, 150));
  Check('git: la opcion en ref no escribio nada', not Existe(PWN), PWN);
  Sale := Llama('delphi_git', ['repo', Inside, 'command', 'log', 'count', 3]);
  Check('git: log normal sigue funcionando (sin falso positivo)', LlegoAGit(Sale), Copy(Sale, 1, 120));
  // R4-A: fetch virtualizes its path, base64 payload untouched
  Sale := Llama('delphi_fetch', ['path', VPAS, 'offset', 0, 'maxbytes', 64]);
  try
    Fd := TJson.Cargado(Sale);
  except
    Fd := TJson.De('{}');
  end;
  Check('R4-A: fetch devuelve el path virtualizado', Fd['path'].Txt.ToLower.StartsWith(Virtual(Drive + ':')),
    Copy(Sale, 1, 150));
  var OkB64 := TRegEx.IsMatch(Fd['chunkBase64'].Txt, '\A(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?\z');
  Check('R4-A: el base64 sigue siendo decodificable (mascara inocua)', OkB64, Copy(Sale, 1, 120));
  // R4-B: workspace announces the readable library zone
  Sale := Llama('delphi_workspace', []);
  var Ws2 := TJson.Cargado(Sale);
  Check('R4-B: workspace publica readableExtra', Ws2['readableExtra'].EsLista and
    (Length(Ws2.Debe('readableExtra').Lista) > 0), Copy(Sale, 1, 200));
  Check('R4-B: readableExtra tambien virtualizado', not Sale.Contains(Drive + ':\'), Copy(Sale, 1, 200));
  // R4-C: list canonicalizes, no '..' echoed back
  Sale := Llama('delphi_list', ['root', Inside + '\sub\..', 'pattern', '*.pas']);
  // sobre un listado que CONTESTO y trae lo de INSIDE: 'sub' no existe, y una negativa tampoco arrastraba '..' (revisor de
  // baterias de la 1.27)
  Check('R4-C: la salida de list no arrastra ".."', not Sale.Contains('..') and
    Alguno(DeCadaGrupo(TJson.De(Sale)), function(const E: TJson): Boolean
    begin
      Result := E.Debe('path').Txt.EndsWith('Dentro.pas');
end), Copy(Sale, 1, 150));
  // delphi_config: view + add-platform with the VCL/FMX rule Both fixtures are derived from the ONE real project (there is a
  // single one since the hosts merged): the VCL copy verbatim, and a FrameworkType=None copy for the non-VCL case. Deriving
  // them keeps the test honest about the real .dproj shape without needing a second project to exist just to be test data.
  var Real_ := FuenteEntero('Server/DelphiLspMcp.dproj').Replace(#13#10, #10);
  var Vclp := Inside + '\VclProj.dproj';
  // VCL
  Escribe(Vclp, Crlf(Real_));
  var CON_ := Inside + '\ConfProj.dproj';
  // no framework
  Escribe(CON_, Crlf(Real_.Replace('<FrameworkType>VCL</FrameworkType>', '<FrameworkType>None</FrameworkType>')));
  Sale := Llama('delphi_config', ['project', CON_, 'section', 'all']);
  var Cfg := TJson.Cargado(Sale);
  Check('config: view lista configuraciones', Cfg['configurations'].Trae('Debug'), Copy(Sale, 1, 150));
  Check('config: view lista plataformas con estado', Alguno(Cfg['platforms'].Lista, function(const P: TJson): Boolean
    begin
      Result := (P['name'].Txt = 'Win64');
end), Copy(Sale, 1, 150));
  Sale := Llama('delphi_config', ['project', Vclp, 'command', 'add-platform', 'platform', 'Linux64']);
  // la regla del framework por su texto del catalogo, no "VCL" suelto (revisor de baterias, 18-oct-2026)
  Check('config: add-platform Linux64 en VCL RECHAZADO (regla VCL!=FMX)', Rechazado(Sale) and
    Sale.Contains(TrozoDeFormato(SF_CFG_VCL_SOLO_WINDOWS_FMT, 0)), Copy(Sale, 1, 150));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-platform', 'platform', 'Linux64']);
  // shape, not data: the fixture is a copy of the live .dproj, so Linux64 may arrive undeclared (ANADIDA) or declared-but-
  // disabled (HABILITADA) - both mean "the console project accepted the platform"
  Check('config: add-platform Linux64 en consola aceptado', Abre(Sale, SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT) or
    Abre(Sale, SN_CFG_HABILITADA_PLATAFORMA_ESTABA_DECLARAD_FMT), Copy(Sale, 1, 150));
  // Un .dproj editado a mano, con otra etiqueta delante de </Platforms> en su linea: la "sangria" era TODO lo de delante y la
  // entrada nueva duplicaba esa etiqueta (revisor de la 1.15.0; el gemelo, el manifiesto de despliegue)
  var Con2 := Inside + '\ConfMano.dproj';
  var T2 := TRegEx.Replace(Real_.Replace('<FrameworkType>VCL</FrameworkType>', '<FrameworkType>None</FrameworkType>'),
    '[ \t]*<Platform value="Linux64">False</Platform>\r?\n', '');
  T2 := TRegEx.Replace(T2, '(<Platform value="Win64">True</Platform>)\r?\n[ \t]*(</Platforms>)', '$1$2');
  Exige(not T2.Contains('Linux64') and T2.Contains('True</Platform></Platforms>'),
    'el fixture no quedo como un .dproj editado a mano');
  Escribe(Con2, Crlf(T2));
  Sale := Llama('delphi_config', ['project', Con2, 'command', 'add-platform', 'platform', 'Linux64']);
  var D2 := TextoUtf8(Con2);
  Ps := PlataformasDe(D2);
  Check('config: add-platform con </Platforms> detras de otra etiqueta: la entrada DENTRO del bloque, sin duplicar la ' +
      'de delante', Abre(Sale, SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT) and (Cuantas(Ps, 'Win64') = 1) and
    (Cuantas(Ps, 'Linux64') = 1) and (Veces('<Platform value="Win64">', D2) = 1), Dice([Copy(Sale, 1, 120), Junta(Ps)]));
  // R5-B: platform name is whitelisted - XML injection into the .dproj refused
  var Inj := 'Win64"/><Import Project=' + #34 + 'evilshare' + #34 + '/><X y=';
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-platform', 'platform', Inj]);
  Check('R5-B: inyeccion XML por el nombre de plataforma RECHAZADA', Rechazado(Sale) and Es(Sale, SR_PLATAFORMA_NO_VALIDA_FMT),
    Copy(Sale, 1, 150));
  Check('R5-B: el payload no se escribio en el .dproj', not TextoUtf8(CON_).Contains('evilshare'), 'injected!');
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-platform', 'platform', 'NoExiste99']);
  Check('R5-B: plataforma inventada RECHAZADA', Rechazado(Sale) and Es(Sale, SR_PLATAFORMA_NO_VALIDA_FMT), Copy(Sale, 1, 120));
  // before removing: R6-A - view must report Linux64 as ENABLED (it was just added)
  var Plats := PorClave(TJson.Cargado(Llama('delphi_config', ['project', CON_, 'section', 'all']))['platforms'].Lista, 'name');
  Check('R6-A: view reporta enabled=True para una plataforma activa (Linux64)', Plats['Linux64']['enabled'].Si, Plats.Txt);
  Check('R6-A: view reporta enabled=True para Win64 (value=True en el .dproj)', Plats['Win64']['enabled'].Si, Plats.Txt);
  // R5-C: remove-platform (with backup)
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'remove-platform', 'platform', 'Linux64']);
  Check('R5-C: remove-platform deshabilita', Abre(Sale, SN_CFG_DESHABILITADA_PLATAFORMA_QUEDA_DECLAR_FMT), Copy(Sale, 1, 120));
  Sale := Llama('delphi_config', ['project', CON_, 'section', 'all']);
  Plats := PorClave(TJson.Cargado(Sale)['platforms'].Lista, 'name');
  Check('R6-A: Linux64 queda DECLARADA pero enabled=False tras remove-platform', Plats.Trae('Linux64') and Plats['Linux64']['enabled'].No,
    Plats.Txt);
  // delphi_config set-output: all binaries under one folder
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'set-output', 'output', 'Compiled']);
  Check('set-output: fija la carpeta Compiled', Sale.Contains('DCC_ExeOutput') and
    Sale.Contains('.\Compiled\$(Platform)\$(Config)'), Copy(Sale, 1, 150));
  var Dproj := TextoUtf8(CON_);
  Check('set-output: DCC_ExeOutput escrito en el .dproj',
    Dproj.Contains('<DCC_ExeOutput>.\Compiled\$(Platform)\$(Config)</DCC_ExeOutput>'), 'not written');
  Check('set-output: DCC_DcuOutput bajo Compiled\Dcu',
    Dproj.Contains('<DCC_DcuOutput>.\Compiled\Dcu\$(Platform)\$(Config)</DCC_DcuOutput>'), 'not written');
  // injection through the folder name is refused (no XML metacharacters reach the file)
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'set-output', 'output', 'x</DCC_ExeOutput><Import Project=' +
    #34 + 'evilshare' + #34 + '/>']);
  Check('set-output: inyeccion por el nombre de carpeta RECHAZADA', Rechazado(Sale) and Es(Sale, SR_CONFIG_OUTPUT_INVALID),
    Copy(Sale, 1, 120));
  Check('set-output: el payload no se escribio en el .dproj', not TextoUtf8(CON_).Contains('evilshare'), 'injected!');
  // absolute path refused
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'set-output', 'output', 'C:\Temp\out']);
  Check('set-output: ruta absoluta RECHAZADA', Rechazado(Sale) and Es(Sale, SR_CONFIG_OUTPUT_INVALID), Copy(Sale, 1, 120));
  // delphi_config set-version: los cuatro sitios que deben coincidir Subir de version era lo UNICO del ritual de release que
  // obligaba a salir del MCP: las dos tools de edicion vetan el .dproj, y con razon - es XML con grupos de propiedades
  // repetidos por plataforma y un ancla acierta en el grupo equivocado sin avisar. La respuesta no es abrir la mano, es la
  // operacion CURADA (David, 2026-09-20).
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'set-version', 'version', '3.4.5-beta']);
  var D := TextoUtf8(CON_);
  Check('set-version: escribe los cuatro numeros del VERSIONINFO', D.Contains('<VerInfo_MajorVer>3</VerInfo_MajorVer>') and
    D.Contains('<VerInfo_MinorVer>4</VerInfo_MinorVer>') and D.Contains('<VerInfo_Release>5</VerInfo_Release>') and
    D.Contains('<VerInfo_Build>0</VerInfo_Build>'), Copy(Sale, 1, 200));
  Check('set-version: FileVersion y ProductVersion dicen lo MISMO', D.Contains('FileVersion=3.4.5.0;') and
    D.Contains('ProductVersion=3.4.5.0'), Copy(Sale, 1, 200));
  Check('set-version: el sufijo -beta no entra en el .dproj', not D.Contains('-beta') and
    Sale.Contains(Format(SF_CFG_SUFIJO_NO_VA_DPROJ_FMT, ['-beta'])), Copy(Sale, 1, 200));
  Check('set-version: no toca Android ni iOS', D.Contains('versionCode=1;') and D.Contains('CFBundleVersion=1.0.0'),
    'la numeracion de las tiendas es otra cosa');
  for var Mala in ['', '1', 'uno.dos', '1.2.3.4.5', '1.2.99999'] do
  begin
    Sale := Llama('delphi_config', ['project', CON_, 'command', 'set-version', 'version', Mala]);
    Check(Format('set-version: version "%s" RECHAZADA', [Mala]), Rechazado(Sale) and
      (Es(Sale, SR_CONFIG_VERSION_VACIA) or Es(Sale, SR_CONFIG_VERSION_FORMATO_FMT)), Copy(Sale, 1, 120));
  end;
  Sale := Llama('delphi_config', ['project', CON_, 'section', 'all']);
  Check('set-version: el .dproj sigue siendo valido despues', TJson.Cargado(Sale)['configurations'].Trae('Debug'),
    Copy(Sale, 1, 150));
  // restore to the RAD Studio default layout
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'set-output', 'output', 'default']);
  Check('set-output: restaurar default', TextoUtf8(CON_).Contains('<DCC_ExeOutput>.\$(Platform)\$(Config)</DCC_ExeOutput>'),
    Copy(Sale, 1, 150));
  // delphi_config add-searchpath / remove-searchpath Field 2026-08-21: a real FMX app built for Linux64 except ONE unit - the
  // component's folder was in the IDE library path for Win/Android only. The .dproj had no DCC_UnitSearchPath and no
  // Base_Linux64 groups at all.
  var Spdir := Inside + '\libs-extra';
  CreaCarpeta(Spdir);
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-searchpath', 'platform', 'Linux64', 'path', Spdir]);
  Check('searchpath: anadido a Linux64', Abre(Sale, SN_CONFIG_PATH_ADDED_FMT), Copy(Sale, 1, 160));
  var X := TextoUtf8(CON_);
  Check('searchpath: grupo DEFINER Base_Linux64 creado como el IDE',
    X.Contains('(''$(Platform)''==''Linux64'' and ''$(Base)''==''true'') or ''$(Base_Linux64)''!=''''') and
    X.Contains('<Base_Linux64>true</Base_Linux64>'), 'definer missing');
  // la ruta queda en su forma LARGA: la entrada alarga las de los argumentos (el alias 8.3 de %TEMP% no se escribe en un
  // proyecto)
  Check('searchpath: DCC_UnitSearchPath (SINGULAR, el nombre real) en el grupo de valores',
    X.Contains('<DCC_UnitSearchPath>' + Larga(Spdir) + ';$(DCC_UnitSearchPath)</DCC_UnitSearchPath>') and
    not X.Contains('DCC_UnitSearchPaths'), 'tag missing or misspelt');
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-searchpath', 'platform', 'Linux64', 'path', Spdir]);
  Check('searchpath: repetir = ya estaba, sin cambios', Es(Sale, SN_CONFIG_PATH_PRESENT_FMT), Copy(Sale, 1, 120));
  var V := TJson.Cargado(Llama('delphi_config', ['project', CON_, 'section', 'all']));
  Check('searchpath: view lo ensena por plataforma (ruta enmascarada srvX:)',
    Alguno(V['searchPaths']['Linux64'].Textos, function(const E: string): Boolean
    begin
      Result := EsVirtualDe(E, Spdir);
end), Copy(V['searchPaths'].Txt, 1, 160));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-searchpath', 'platform', 'Linux64', 'path', Inside +
    '\no-existe-zz']);
  Check('searchpath: carpeta inexistente RECHAZADA', (Resultado(Sale) = 'NOT_FOUND') and Es(Sale, SR_CONFIG_PATH_MISSING_FMT),
    Copy(Sale, 1, 140));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-searchpath', 'platform', 'Linux64', 'path',
    'C:\Windows\System32']);
  Check('searchpath: fuera de la jaula RECHAZADO', Rechazado(Sale) and Es(Sale, SR_JAIL_FMT), Copy(Sale, 1, 140));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-searchpath', 'platform', 'Linux64', 'path', Spdir +
    '"><Import Project="evil"/>']);
  Check('searchpath: inyeccion XML por el path RECHAZADA', Rechazado(Sale) and Es(Sale, SR_GUARD_RUTA_INVALIDA_FMT),
    Copy(Sale, 1, 140));
  Check('searchpath: el payload no toco el .dproj', not TextoUtf8(CON_).Contains('evil'), 'injected!');
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-searchpath', 'platform', 'Commodore64', 'path', Spdir]);
  Check('searchpath: plataforma invalida RECHAZADA', Rechazado(Sale) and Es(Sale, SR_PLATAFORMA_NO_VALIDA_FMT),
    Copy(Sale, 1, 120));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'remove-searchpath', 'platform', 'Linux64', 'path', Spdir]);
  Check('searchpath: quitado', Abre(Sale, SN_CONFIG_PATH_REMOVED_FMT), Copy(Sale, 1, 120));
  Check('searchpath: elemento eliminado del .dproj', not TextoUtf8(CON_).Contains('DCC_UnitSearchPath'), 'still there');
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'remove-searchpath', 'platform', 'Linux64', 'path', Spdir]);
  Check('searchpath: quitar lo que no esta responde honesto', Es(Sale, SN_CONFIG_PATH_ABSENT_FMT), Copy(Sale, 1, 120));
  // delphi_config add-deployfile / remove-deployfile Field 2026-08-22: a component's runtime library (OBR's libzbar.so on
  // Linux) must travel with the binary - the IDE's Deployment Manager. CON has no .deployproj: the standard one must be
  // generated first.
  Dep := Inside + '\libs-extra\libfake.so';
  EscribeCrudo(Dep, #127'ELF fake');
  Deployproj := CON_.Substring(0, Length(CON_) - 6) + '.deployproj';
  Check('deployfile: CON no tiene manifiesto de despliegue al empezar', not Existe(Deployproj), Deployproj);
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-deployfile', 'platform', 'Linux64', 'path', Dep]);
  Check('deployfile: anadido (manifiesto generado primero)', Abre(Sale, SN_CONFIG_DEPLOY_ADDED_FMT) and
    Sale.Contains(SF_CONFIG_DEPLOY_GENERATED), Copy(Sale, 1, 200));
  X := TextoUtf8(Deployproj);
  // v0.62: la entrada va RELATIVA al proyecto cuando el fichero cuelga de el, y absoluta cuando no; el IDE hace lo mismo.
  // Cuenta las dos formas.
  // 1.22.2: como el Deployment Manager del IDE, UNA config (la activa) y en el .dproj tambien (su seccion Deployment, de la
  // que el IDE regenera el .deployproj); antes, Debug y Release solo en el .deployproj
  Check('deployfile: una entrada, la de la config activa, con la forma del IDE, en el .deployproj y en el .dproj',
    (DepsIn(X) = 1) and X.Contains('<DeployClass>File</DeployClass>') and
    X.Contains('<RemoteDir>ConfProj' + #92 + '</RemoteDir>') and X.Contains('''$(Config)''==''Debug''') and
    TextoUtf8(CON_).Contains('<DeployFile LocalName="' + ExtractRelativePath(ExtractFileDir(CON_) + '\', Dep) +
    '" Configuration="Debug" Class="File">'), 'shape mismatch');
  Check('deployfile: el .dproj importa el manifiesto', TextoUtf8(CON_).Contains('$(MSBuildProjectName).deployproj'),
    'import line missing');
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-deployfile', 'platform', 'Linux64', 'path', Dep]);
  Check('deployfile: repetir = ya viaja, sin cambios', Es(Sale, SN_CONFIG_DEPLOY_PRESENT_FMT), Copy(Sale, 1, 120));
  V := TJson.Cargado(Llama('delphi_config', ['project', CON_, 'section', 'all']));
  Check('deployfile: view lo ensena por plataforma, del .dproj (una linea por fichero, y donde lo deja)',
    (Length(LosQue(V['deployFiles']['Linux64'].Textos, function(const E: string): Boolean
    begin
      Result := E.Contains('libfake.so');
    end)) = 1) and
    Alguno(V['deployFiles']['Linux64'].Textos, function(const E: string): Boolean
    begin
      Result := E.EndsWith('-> ConfProj' + #92 + 'libfake.so');
end), Copy(V['deployFiles'].Txt, 1, 160));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-deployfile', 'platform', 'Android64', 'path', Dep]);
  Check('deployfile: .so en Android64 va a library/lib/arm64-v8a por defecto', Sale.Contains('arm64-v8a'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-deployfile', 'platform', 'Linux64', 'path', Inside +
    '\libs-extra']);
  Check('deployfile: una carpeta RECHAZADA', Rechazado(Sale) and Es(Sale, SR_CONFIG_DEPLOY_NOT_FILE_FMT), Copy(Sale, 1, 120));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-deployfile', 'platform', 'Linux64', 'path', Dep + '.nope']);
  Check('deployfile: fichero inexistente RECHAZADO', (Resultado(Sale) = 'NOT_FOUND') and
    Es(Sale, SR_CONFIG_DEPLOY_MISSING_FMT), Copy(Sale, 1, 120));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-deployfile', 'platform', 'Linux64', 'path',
    'C:\Windows\System32\kernel32.dll']);
  Check('deployfile: fuera de la jaula RECHAZADO', Rechazado(Sale) and Es(Sale, SR_JAIL_FMT), Copy(Sale, 1, 120));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-deployfile', 'platform', 'Linux64', 'path', Dep,
    'remotedir', '..' + #92 + '..' + #92 + 'etc' + #92]);
  Check('deployfile: remotedir con .. RECHAZADO', Rechazado(Sale) and Es(Sale, SR_CONFIG_REMOTEDIR_CHARS) and
    Sale.Contains('remotedir'), Copy(Sale, 1, 120));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'add-deployfile', 'platform', '', 'path', Dep]);
  Check('deployfile: sin plataforma RECHAZADO', Rechazado(Sale) and Es(Sale, SR_PLATAFORMA_NO_VALIDA_FMT), Copy(Sale, 1, 120));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'remove-deployfile', 'platform', 'Linux64', 'path', Dep]);
  Check('deployfile: quitado (la del .dproj y la del .deployproj)', Abre(Sale, SN_CONFIG_DEPLOY_REMOVED_FMT) and
    Sale.Contains('(entries removed: 1 in the project, 1 in its .deployproj)'), Copy(Sale, 1, 160));
  X := TextoUtf8(Deployproj);
  // Desde v0.62 la entrada se escribe RELATIVA al proyecto, como la escribe el IDE (una ruta absoluta hacia que el .deployproj
  // no fuese portable, y ademas remove-deployfile no encontraba sus propias entradas).
  var Relname := ExtractFileName(Dep);
  Check('deployfile: Linux64 limpio, Android64 intacto', X.Contains('libfake.so') and (DepsIn(X) = 1) and
    X.Contains('''$(Platform)''==''Android64'''), 'unexpected manifest state');
  Check('deployfile: la entrada NO lleva ruta absoluta (portable)', not X.Contains('<DeployFile Include="' + Dep + '"') and
    not X.Contains('<DeployFile Include="' + Larga(Dep) + '"'), Cola(X, 300));
  Sale := Llama('delphi_config', ['project', CON_, 'command', 'remove-deployfile', 'platform', 'Linux64', 'path', Dep]);
  Check('deployfile: quitar lo que no esta responde honesto', Es(Sale, SN_CONFIG_DEPLOY_ABSENT_FMT), Copy(Sale, 1, 120));
  // delphi_paserver: read subcommands
  Sale := Llama('delphi_paserver', ['command', 'packages']);
  var Pk := TJson.Cargado(Sale);
  Check('paserver: packages lista los instaladores', Alguno(DeCadaGrupo(Pk, 'packages'), function(const P: TJson): Boolean
    begin
      Result := P['path'].Txt.ToLower.Contains('linux');
end), Copy(Sale, 1, 150));
  Sale := Llama('delphi_paserver', ['command', 'platforms']);
  var Pf := TJson.Cargado(Sale);
  Check('paserver: platforms distingue local vs remoto', Alguno(Pf['platforms'].Lista, function(const P: TJson): Boolean
    begin
      Result := (P.Debe('platform').Txt = 'Win64') and P.Debe('buildsLocally').Algo;
end) and Alguno(Pf['platforms'].Lista, function(const P: TJson): Boolean
    begin
      Result := not P.Debe('buildsLocally').Algo;
end), Copy(Sale, 1, 150));
  // ...y una con su SDK tambien se compila aqui (delphi_build compila contra el SDK en local): Linux64 con su SDK salia
  // buildsLocally=false (test completo de Opus de la 1.22.0) sin ninguna plataforma con SDK, all([]) daba PASS sin mirar nada:
  // entonces se dice y no se cuenta (revisor de baterias de la 1.27)
  var ConSdk := LosQue(Pf['platforms'].Lista, function(const P: TJson): Boolean
    begin
      Result := (P['status'].Txt = SF_PAS_STATUS_READY_SDK);
end);
  if ConSdk <> nil then
    Check('paserver: platforms, la que tiene su SDK se compila aqui (buildsLocally)',
      Todos(ConSdk, function(const P: TJson): Boolean
    begin
      Result := P.Debe('buildsLocally').Algo;
end), Copy(Sale, 1, 400))
  else
    Writeln('NOTA: paserver platforms sin ninguna plataforma con su SDK en esta maquina: buildsLocally no medido');
  Sale := Llama('delphi_paserver', ['command', 'profiles']);
  Check('paserver: profiles responde', TJson.De(Sale)['profiles'].EsLista, Copy(Sale, 1, 120));
  // delphi_move / delphi_delete with recoverable trash
  var Mvsrc := Inside + '\Mover.pas';
  EscribeCrudo(Mvsrc, AAnsi(SRC.Replace('Dentro', 'Mover')));
  var Mvdst := Inside + '\movidos\Mover.pas';
  Sale := Llama('delphi_move', ['path', Mvsrc, 'dest', Mvdst]);
  Check('move: aceptado y crea carpeta destino', Abre(Sale, SK_MOVE_MOVIDO_FMT) and Existe(Mvdst) and not Existe(Mvsrc),
    Copy(Sale, 1, 120));
  Sale := Llama('delphi_move', ['path', Mvdst, 'dest', Outside + '\x.pas']);
  Check('move: destino fuera de la jaula rechazado', Es(Sale, SR_JAIL_FMT), Copy(Sale, 1, 120));
  Sale := Llama('delphi_delete', ['path', Mvdst]);
  Check('delete: mueve a papelera (no borrado duro)', Abre(Sale, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(Mvdst),
    Copy(Sale, 1, 120));
  // el lector de la papelera: sin las marcas .by (trash[0] acertaba por el orden alfabetico frente a la marca) la del DELETE,
  // en la papelera junto al fichero: bajo=True encontraba tambien la copia de seguridad del move de arriba, y el check pasaba
  // por ella (y R5-A restauraba esa; octava revision)
  var Trash := Copias(Inside + '\movidos', 'Mover.pas', CAJON_BORRADOS);
  Check('delete: el fichero esta recuperable en la papelera', Length(Trash) = 1, Junta(Trash));
  // R5-A: restore from the trash via delphi_move (the path delete's message names)
  if Trash <> nil then
  begin
    var Rec := Inside + '\Recuperado.pas';
    Sale := Llama('delphi_move', ['path', Trash[0], 'dest', Rec]);
    Check('R5-A: restaurar desde la papelera con delphi_move PERMITIDO', Abre(Sale, SK_MOVE_MOVIDO_FMT) and Existe(Rec),
      Copy(Sale, 1, 120));
    Sale := Llama('delphi_move', ['path', Rec, 'dest', Inside + '\' + PAPELERA + '\x.pas']);
    Check('R5-A: meter ficheros DENTRO de la papelera a mano rechazado', Rechazado(Sale) and Es(Sale, SR_GUARD_DEAD_TRASH),
      Copy(Sale, 1, 120));
  end;
  Sale := Llama('delphi_delete', ['path', Outside + '\Fuera.pas']);
  Check('delete: fuera de la jaula rechazado', Es(Sale, SR_JAIL_FMT), Copy(Sale, 1, 120));
  Sale := Llama('delphi_delete', ['path', Inside + '\movidos\' + PAPELERA]);
  Check('delete: no se puede borrar la propia papelera', Rechazado(Sale) and Es(Sale, SR_FILE_PAPELERA_NO_SE_BORRA_FMT),
    Copy(Sale, 1, 120));
  // R6-B: the trash is hidden from delphi_list by default, but discoverable with includeTrash=true so a deleted file can be
  // found and restored.
  Sale := Llama('delphi_list', ['root', Inside, 'pattern', '*.pas']);
  // no vacia: si no, no mide nada
  Check('R6-B: delphi_list normal NO muestra __delphi-patch', TJson.Cargado(Sale).Trae('folders') and
    (DeCadaGrupo(TJson.De(Sale)) <> nil) and not Alguno(DeCadaGrupo(TJson.De(Sale)), function(const E: TJson): Boolean
    begin
      Result := E['path'].Trae(PAPELERA);
end), Copy(Sale, 1, 200));
  Sale := Llama('delphi_list', ['root', Inside, 'pattern', '*.pas', 'includeTrash', True]);
  Check('R6-B: delphi_list includeTrash=true SI muestra la papelera',
    Alguno(DeCadaGrupo(TJson.De(Sale)), function(const E: TJson): Boolean
    begin
      Result := E['path'].Trae(PAPELERA);
end), Copy(Sale, 1, 200));
  // an exception that escapes a tool is NOT content delphi_read/vault_read/vault_search are exempt from drive masking so their
  // payload keeps byte fidelity for anchors. But the dispatcher wraps any escaped exception as "Error executing tool: <msg>",
  // and a Delphi I/O exception embeds the REAL absolute path - which the exemption used to let through unmasked (the exemption
  // only cancelled on lower-case 'error').
  var Locked := Inside + '\Bloqueado.pas';
  EscribeCrudo(Locked, AAnsi(SRC.Replace('Dentro', 'Bloqueado')));
  // sin dejar que nadie lo lea
  var H := Cogido(Locked, False);
  Check('fichero bloqueado para la prueba', H <> nil, Locked);
  if H <> nil then
  begin
    try
      Sale := Llama('delphi_read', ['path', Locked]);
      // either it fails (the interesting case) or it read anyway; in BOTH cases the real drive letter must not appear EL lector de la fuga
      // (mc.fuga_de_letra: la letra con cualquier separador y en minuscula), y que la ruta viajo, enmascarada, o que se leyo: un texto vacio tampoco
      // la traia (revisor de baterias de la 1.27)
      Check('read de fichero bloqueado: la unidad real NO viaja', (FugaDeLetra(Sale, [Drive]) = nil) and
        (Sale.Contains('unit Bloqueado') or Sale.Contains(Virtual(Drive + ':'))), Copy(Sale, 1, 200));
    finally
      H.Free;
    end;
  end;
  // ...and the fence in the other direction: real CONTENT that merely starts with "Error" must stay verbatim (a case-
  // insensitive test would mask it and silently break every anchored write built on that text).
  var Errpas := Inside + '\Error.txt';
  EscribeCrudo(Errpas, AAnsi('Error: algo fallo en ' + Drive + ':\carpeta\f.txt'#13#10));
  Sale := Llama('delphi_read', ['path', Errpas]);
  Check('read: contenido que empieza por "Error" sigue verbatim', Sale.Contains(Drive + ':\carpeta\f.txt') and
    not Sale.Contains(Virtual(Drive + ':')), Copy(Sale, 1, 200));
  // argument types: a wrong value is an ERROR, never a silent default 'abc' used to become 0 (StrToIntDef) and any boolean but
  // "true" became False: the agent believed it had filtered and had not.
  Sale := Llama('delphi_read', ['path', INPAS, 'fromline', 'abc']);
  Check('tipos: fromline no numerico rechazado con el nombre del parametro', (Resultado(Sale) = 'INVALID_PARAM') and
    Sale.ToLower.Contains('fromline') and Sale.Contains(Format(SF_SYS_EXPECTED_WHOLE_FMT, ['abc'])), Copy(Sale, 1, 200));
  Sale := Llama('delphi_list', ['root', Inside, 'dirs', 'quiza']);
  Check('tipos: booleano invalido rechazado', (Resultado(Sale) = 'INVALID_PARAM') and
    Sale.Contains(Format(SF_SYS_EXPECTED_BOOL_FMT, ['quiza'])), Copy(Sale, 1, 200));
  // ...but what parses cleanly is still accepted (clients that send text)
  Sale := Llama('delphi_read', ['path', INPAS, 'fromline', '2', 'toline', '4']);
  Check('tipos: numero en texto ("2") sigue valiendo', not Fallo(Sale), Copy(Sale, 1, 200));
  Sale := Llama('delphi_list', ['root', Inside, 'dirs', 'TRUE']);
  Check('tipos: booleano en texto ("TRUE") sigue valiendo', Sale.Contains('"dirs"') and not Fallo(Sale), Copy(Sale, 1, 150));
  // JSON null means "not provided", never the string 'null' nor 0
  Sale := Llama('delphi_read', ['path', INPAS, 'fromline', Nulo]);
  Check('tipos: null se trata como ausente (no como 0 ni "null")', Sale.Contains('unit Dentro'), Copy(Sale, 1, 150));
  // delphi_report: the only write a read-only client may do, now bounded
  Sale := Llama('delphi_report', ['kind', 'bug', 'title', 'cap', 'message', StringOfChar('x', 300 * 1024)]);
  Check('report: un reporte gigante se rechaza', Rechazado(Sale) and Es(Sale, SR_REPORT_TOO_BIG_FMT) and Sale.Contains('KB'),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_report', ['kind', 'bug', 'title', 'cap-ok', 'message', 'prueba de la bateria']);
  Check('report: un reporte normal sigue pasando', Abre(Sale, SN_REPORT_OK_FMT), Copy(Sale, 1, 150));
  // unserved virtual units: no drive enumeration (field round 10) "srvz:" used to expand to the REAL "Z:\", so the rejection
  // echoed a drive of the host - and the outbound mask covers SERVED letters only, so it came back raw. Probing srva: .. srvz:
  // told the client which drives the machine has.
  var Free := LetrasLibres(2);
  Check('prueba viable: quedan letras sin unidad real', Length(Free) >= 2, Junta(Free));
  var Ghost := '';
  if Free <> nil then
    Ghost := Free[0];
  if Ghost <> '' then
  begin
    var GV := Virtual(Ghost + ':\secreto\x.pas');
    var LosTool1: TArray<string> := ['delphi_read', 'delphi_edit', 'delphi_list'];
    var LosArgs1: TArray<TJson> := [Dic(['path', GV]), Dic(['path', GV, 'old', 'a', 'new', 'b']),
      Dic(['root', GV, 'dirs', True])];
    for var N1 := 0 to 2 do
    begin
      var Tool := LosTool1[N1];
      var Args := LosArgs1[N1];
      // delphi_list with dirs=true was the exact vector of the field report - the parameter is 'root', not 'path'
      Sale := Llama(Tool, Con(Args, []));
      Check(Tool + ': unidad no servida rechazada por nombre', Es(Sale, SR_UNIT_UNKNOWN_FMT), Sale);
      // (revisor de baterias, 18-oct-2026) EL lector de la fuga: el de aqui solo veia la letra con barra invertida detras
      Check(Tool + ': la letra real NO viaja de vuelta', FugaDeLetra(Sale, [Ghost]) = nil, Sale);
    end;
    // rule 4: a rejection always names the legitimate way in
    Sale := Llama('delphi_read', ['path', GV]);
    Check('unidad no servida: el rechazo ofrece las unidades validas', Sale.Contains(Virtual(Drive + ':')), Sale);
    // and a SERVED unit keeps working (the fix must not close the door)
    Sale := Llama('delphi_read', ['path', VPAS]);
    Check('unidad servida: sigue resolviendo (sin falso positivo)', Sale.Contains('unit Dentro'), Sale);
  end;
  // shutdown main server
  Cierra(Srv_);
  // delphi_report de un cliente SIN nombre: la raiz de reports (F1-9)
  var Anon: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Inside], 90, '', '', SIN_NOMBRE);
  Sale := Anon.Call('delphi_report', ['message', 'sin agente ni nombre: la raiz', 'title', 'raiz', 'kind', 'question']);
  M := TRegEx.Match(Sale, '\S+\.md\b');
  if M.Success then
    SavedName := M.Value
  else
    SavedName := '';
  Check('report sin agent y sin nombre en el saludo: sigue en la raiz de reports', Abre(Sale, SN_REPORT_OK_FMT) and
    (SavedName <> '') and not SavedName.Contains('/') and not SavedName.Contains('\') and TFile.Exists(Rdir + '\' + SavedName),
    Copy(Sale, 1, 150));
  // Roots con comillas / roots invalidos (servidores propios)
  var Qdir := Base + '\con espacios en nombre';
  CreaCarpeta(Qdir);
  EscribeCrudo(Qdir + '\X.pas', AAnsi(SRC.Replace('Dentro', 'X')));
  Sale := OneShot('"' + Qdir + '"', 'delphi_read', ['path', Qdir + '\X.pas']);
  Check('roots entrecomillados + espacios: jaula funcional', Sale.Contains('unit X;'), Sale);
  Sale := OneShot('C:\<invalido>|malo', 'delphi_read', ['path', Qdir + '\X.pas']);
  Check('roots invalidos: fallo CERRADO (todo rechazado)', Es(Sale, SR_ROOTS_INVALID), Sale);
  // the vault is a served root of its OWN subst gives a drive that is neither workspace root nor library zone, so the only
  // thing that can make it served is the vault itself.
  var Vroot := Base + '\vault-en-otra-unidad';
  CreaCarpeta(Vroot);
  var Vdrv := MontaUnidad(Vroot);
  try
    Sale := OneShot(Inside, 'delphi_read', ['path', Virtual(Vdrv + '\nota.md')], ['DELPHI_MCP_VAULT_PATH=' + Vdrv + '\']);
    // la letra se EXPANDIO y lo que contesta es la regla del vault (las tools de codigo no lo tocan): cualquier negativa salvo UNIT_UNKNOWN pasaba
    // tambien con la de la jaula (revisor de baterias de la 1.27)
    Check('vault en otra unidad: su letra ES una unidad servida', not Es(Sale, SR_UNIT_UNKNOWN_FMT) and Abre(Sale, SR_VAULT_NOT_CODE), Sale);
    Check('vault en otra unidad: la letra real no viaja', FugaDeLetra(Sale, [Vdrv.Substring(0, 1)]) = nil, Sale);
  finally
    DesmontaUnidad(Vdrv);
  end;
end;

initialization
  Apunta('v012', 'v012 battery', TV012);

end.
