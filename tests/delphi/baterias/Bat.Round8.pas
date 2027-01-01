unit Bat.Round8;

{ E2E battery for v0.60.0-beta - the field round-8 findings.

  Three agents worked the server through nothing but MCP on 2026-08-25 (a
  security auditor, a contract prober and one doing a real programming job) and
  came back with 30+ findings. This battery is those findings turned into
  checks, so none of them can come back quietly.

  What it covers, by the number the reports used:
    #1  delphi_create is atomic (no orphan .dpr when a file is in the way)
    #2  reserved words refused as unit names
    #3  RTL unit names refused
    #4  a form of the wrong framework refused
    #5  delphi_upload with no chunk NEVER truncates
    #6  delphi_config view on a bare .dpr says what it cannot know
    #7  the real drive letter does not leak through a JSON-escaped newline
    #8  vault_read's footer reports the range it actually showed
    #9  the mailbox notice never names another agent's box
    #10 a missing required parameter is a refusal, not an internal error
    #11 remove-platform is idempotent and will not leave a project with none
    #12 delphi_styles set refuses a value the file could not hold
    #13 renaming a style to a name already there is refused
    #17 delphi_designer prop gives the members of a SET
    #22 delphi_fetch's maxbytes parameter tells the truth about itself
    #26 an upload whose sha does not match is quarantined, not published
    #27 vault_search refuses a target it does not know
    M1  changeset stage validates against the BATCH, not just the disk
    M1b changeset unstage takes one operation back out
    C1  delphi_create kind=unit content=... creates AND fills in one call

  De tests\python\test_round8.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  CONT = 'unit ULlena;'#13#10#13#10'interface'#13#10#13#10'function Doble(A: Integer): ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Doble(A: Integer): Integer;'#13#10'begin'#13#10'  ' +
      'Result := A * 2;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  TRound8 = class(TPrueba)
  strict private
    Vault: string;
    function Spawn(const ExtraEnv: TArray<string> = nil): TCliente;
    function RawResult(const Srv_: TCliente; const Name: string; const Args: array of const; TLeido: Integer = 0): string;
    function J(const TLeido: string): TJson;
    function ToolsSchema(const Srv_: TCliente): TJson;
    function Tope(const Nombre: string): Integer;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRound8.SitioDelExe: string;
begin
  Result := '';
end;

function TRound8.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRound8.Spawn(const ExtraEnv: TArray<string> = nil): TCliente;
begin
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'];
  Env := Env + ExtraEnv;
  // "r8": la identidad que mira #9; plazo de 600 s: aqui se compila
  Result := Arranca(Env, 600, '', '', 'r8');
end;

{ The whole tools/call result as it travels: what the client really sees. }
function TRound8.RawResult(const Srv_: TCliente; const Name: string; const Args: array of const; TLeido: Integer = 0): string;
begin
  Result := UnoUOtro(Srv_.Entera('tools/call', Obj(['name', Name, 'arguments', Obj(Args)]), TLeido), '(timeout)');
end;

function TRound8.J(const TLeido: string): TJson;
begin
  // json.loads ESTRICTO (no mc.como_json): #9 mide que la respuesta siga siendo JSON valido
  try
    Exit(TJson.Cargado(TLeido));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TRound8.ToolsSchema(const Srv_: TCliente): TJson;
begin
  var R := TJson.De(Srv_.Entera('tools/list', Obj([])));
  Result := PorClave(R.Debe('result').Debe('tools').Lista, 'name');
end;

function TRound8.Tope(const Nombre: string): Integer;
begin
  var M := TRegEx.Match(FuenteEntero('Server/Mcp.Tools.Workspace.pas'), '\b' + Nombre + '\s*=\s*([\d\s*]+);');
  if not M.Success then
    Exit(0);
  Result := 1;
  for var F in M.Groups[1].Value.Split(['*']) do
    Result := Result * StrToInt(F.Trim);
end;

procedure TRound8.Mide;
begin
  // con sus renderizadores, como en el zip: desde la 1.20 el lint dice CLEAN solo si el lector del IDE carga lo que la tabla
  // no juzga (DSGN-061, DSGN-154)
  Vault := Base + '\vault';
  CreaCarpeta(Vault + '\projects');
  Escribe(Vault + '\projects\nota.md', Crlf(string.Join('', CadaNumero(1, 40, function(I: Integer): string
begin
  Result := Format('linea %d'#10, [I]);
end))));
  var A: TCliente := Spawn;
  // #5, #26
  var UP := Base + '\subida';
  CreaCarpeta(UP);
  var Victim := UP + '\victima.pas';
  Escribe(Victim, Crlf('''
    unit victima;
    interface
    implementation
    end.

    '''));
  var Orig := Crudo(Victim);
  var R := A.Call('delphi_upload', ['path', Victim]);
  Check('#5 upload sin chunk: RECHAZADO, no truncado', Abre(R, SR_SYS_MISSING_PARAM_FMT) and (Crudo(Victim) = Orig),
    Copy(R, 1, 200));
  R := A.Call('delphi_upload', ['path', Victim, 'chunkbase64', '']);
  Check('#5 chunk vacio explicito tampoco vacia el fichero', Rechazado(R) and Es(R, SR_UPLOAD_NO_CHUNK_FMT) and
    (Crudo(Victim) = Orig), Copy(R, 1, 200));
  R := A.Call('delphi_upload', ['path', UP + '\nuevo.bin']);
  Check('#5 sin chunk sobre fichero que no existe: tambien rechazado', Abre(R, SR_SYS_MISSING_PARAM_FMT) and
    not Existe(UP + '\nuevo.bin'), Copy(R, 1, 200));
  R := A.Call('delphi_upload', ['path', UP + '\nuevo.bin', 'chunkbase64', '']);
  Check('#5 chunk vacio sobre fichero que no existe: rechazado con su motivo', Abre(R, SR_UPLOAD_NO_CHUNK_NEW) and
    not Existe(UP + '\nuevo.bin'), Copy(R, 1, 200));
  var JLeido := J(A.Call('delphi_upload', ['path', Victim, 'chunkbase64', DeUtf8(EnBase64('X')), 'offset', 0]));
  Check('upload que sustituye lo DICE y dice donde esta la copia', JLeido['replaced'].Si and
    (JLeido['previousSize'].Num = Length(Orig)) and JLeido['backup'].Algo, Copy(JLeido.Txt, 1, 300));
  // ...y la nota SYS-045 no la repite: su "backup" ya la nombra, en JSON con las barras dobladas, y el filtro la buscaba en el
  // texto sin escapar (salia dos veces; revisor del paisaje de la 1.29.1)
  Check('...y la nota SYS-045 no repite la copia que ya nombra "backup" (ROJO: salia dos veces)',
    not JLeido.Trae('backups') and not Es(JLeido.Txt, SN_COPIAS_DE_LA_LLAMADA_FMT), Copy(JLeido.Txt, 1, 400));
  // la copia la NOMBRA la respuesta: el glob con la forma de antes era otro nombrador escrito a mano (sexta revision: la copia
  // va a su cajon)
  var Copia := RutaReal(JLeido['backup'].Txt);
  // ...y esta en SU papelera (en su cajon): una copia escrita en otro sitio pasaria el check de antes las dos en su forma
  // LARGA: UP viene de %TEMP% en 8.3 y la respuesta, larga
  Check('la copia recuperable existe, es el contenido de antes y esta en su papelera', (Copia <> '') and
    TFile.Exists(Copia) and (Crudo(Copia) = Orig) and
    MatchStr(Larga(Copia).ToLower, Cada(Copias(UP, 'victima.pas', CAJON_SUSTITUIDOS), function(C: string): string
begin
  Result := Larga(C).ToLower;
end)), JLeido['backup'].Txt);
  var BAD := UP + '\corrupto.bin';
  // a trozos: con el fichero entero en una llamada no se escribe nada (UPLOAD-015, 1.22.0)
  for var ALeido in SubidaEnDos(BAD, 'abc', StringOfChar('0', 64)) do
    JLeido := J(A.Call('delphi_upload', ALeido));
  Check('#26 sha que no cuadra: NO queda publicado con su nombre', JLeido['verified'].No and not Existe(BAD),
    Copy(JLeido.Txt, 1, 300));
  // ...en la papelera, en su cajon (A de la 1.19.2: era <nombre>.corrupt al lado, en la carpeta viva, y se quedaba para
  // siempre)
  var Q := RutaReal(JLeido['quarantined'].Txt);
  Check('#26 ...y se dice donde ha quedado apartado: en su cajon de la papelera, con sus bytes', (Q <> '') and
    MatchStr(Larga(Q).ToLower, Cada(Copias(UP, 'corrupto.bin', CAJON_CORRUPTOS), function(C: string): string
begin
  Result := Larga(C).ToLower;
end)) and (Crudo(Q) = 'abc') and not Existe(BAD + '.corrupt'), Copy(JLeido.Txt, 1, 300));
  // #7 A build error carries the IDE's own path at the START of a line. Inside the JSON string that newline is the two chars \
  // and n, which used to make the masker treat the drive letter as part of a word.
  var Proj := Base + '\FugaTest';
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'FugaTest', 'dir', Proj]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var DPR := Proj + '\FugaTest.dpr';
  // El error va en una unidad que el .dpr nombra por su ruta ABSOLUTA: dcc la escribe entera al principio de la linea del
  // error. Desde la 1.15.0 el sufijo [ruta del .dproj] ya no viaja en cada linea, y era la unica ruta de un error del propio
  // .dpr: sin esto el check de la fuga no media nada.
  var Fugau := Base + '\FugaLib\FugaU.pas';
  CreaCarpeta(ExtractFileDir(Fugau));
  EscribeCrudo(Fugau, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit FugaU;

    interface

    implementation

    initialization
      esto no compila;
    end.

    ''')));
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(Crlf('''
    program FugaTest;

    {$APPTYPE CONSOLE}

    uses
      FugaU in '
    ''' + Fugau + '''
    ';

    begin
    end.

    ''')));
  var Raw := RawResult(A, 'delphi_build', ['project', Proj + '\FugaTest.dproj', 'platform', 'Win64', 'config', 'Debug'], 900);
  // EL lector de la fuga (mc.fuga_de_letra): el de aqui, que vio el \n escapado, era uno de siete (revisor de baterias,
  // 18-oct-2026)
  var Leaked := FugaDeLetra(Raw);
  Check('#7 ninguna unidad REAL viaja en la respuesta del build (ni tras un \n)', Leaked = nil,
    Dice([Junta(Leaked), Copy(Raw, 1, 400)]));
  Check('#7 ...y las virtuales si estan (la respuesta no viene vacia)', Raw.ToLower.Contains('srv'), Copy(Raw, 1, 300));
  // ...y lo que se mide TIENE ruta: el error es el de FugaU con su unidad virtual. 'srv' en la respuesta lo cumplia cualquier
  // campo enmascarado (el exe, el proyecto), y sin errores las dos de aqui pasaban vacias (revisor de baterias de la 1.15.0)
  var B7 := J(TJson.Cargado(Raw).Debe('result').Debe('content').Debe('[0]').Debe('text').Txt);
  Check('#7 ...y hay de que hablar: el error es el de FugaU, con su ruta virtual',
    Alguno(B7['errors'].Textos, function(const E: string): Boolean
begin
  Result := E.ToLower.Contains(Virtual(Fugau).ToLower);
end), B7['errors'].Txt);
  Check('#7 ...y la ruta del .dproj no se repite al final de cada linea (1.15.0)', not Raw.ToLower.Contains('.dproj]'),
    Copy(Raw, 1, 300));
  // #1 #2 #3 #4
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'begin', 'project', Proj + '\FugaTest.dproj']);
  Check('#2 palabra reservada como nombre de unit: RECHAZADO', Rechazado(R) and Es(R, SR_CREATE_RESERVED_FMT), Copy(R, 1, 200));
  Check('#2 ...y no ha creado el fichero', not Existe(Proj + '\begin.pas'));
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'System', 'project', Proj + '\FugaTest.dproj']);
  Check('#3 nombre de unit de la RTL: RECHAZADO', Rechazado(R) and Es(R, SR_CREATE_RTLNAME_FMT), Copy(R, 1, 200));
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'MiApp.Datos', 'project', Proj + '\FugaTest.dproj']);
  Check('un nombre con espacio de nombres SI se acepta', Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT) or
    Abre(R, SR_CREATE_CREADA_NO_REGISTRADA_FMT), Copy(R, 1, 200));
  var Vcldir := Base + '\ProyVcl';
  R := A.Call('delphi_create', ['kind', 'project-vcl', 'name', 'ProyVcl', 'dir', Vcldir]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  R := A.Call('delphi_create', ['kind', 'project-fmx', 'name', 'OtroFmx', 'dir', Vcldir]);
  Check('#1 colision: RECHAZADO y NADA creado', Rechazado(R) and Es(R, SR_CREATE_CLASH_FMT) and
    not Existe(Vcldir + '\OtroFmx.dpr'), Copy(R, 1, 250));
  // ('#1 ...y el mensaje dice que no ha creado nada' RETIRADA en la 1.27: repetia la misma condicion, mc.es
  // SR_CREATE_CLASH_FMT, que ya mide el check de arriba; revisor de baterias)
  R := A.Call('delphi_create', ['kind', 'form-fmx', 'name', 'UCruzado', 'project', Vcldir + '\ProyVcl.dproj']);
  Check('#4 form FMX en un proyecto VCL: RECHAZADO', Rechazado(R) and Es(R, SR_CREATE_FRAMEWORK_FMT) and R.Contains('VCL'),
    Copy(R, 1, 250));
  Check('#4 ...y no ha dejado el .pas', not Existe(Vcldir + '\UCruzado.pas'));
  R := A.Call('delphi_create', ['kind', 'form-vcl', 'name', 'UBueno', 'project', Vcldir + '\ProyVcl.dproj']);
  Check('#4 el form del framework que toca SI entra', Abre(R, SK_CREATE_CREADO_FORM_FMT), Copy(R, 1, 200));
  // el marco lo dicen las UNIDADES del uses (EL lector), no un comentario: una regex sobre el texto crudo tomaba este proyecto
  // por FMX (medido el 10-oct-2026)
  var DprLeido := Vcldir + '\ProyVcl.dpr';
  var T := Crudo(DprLeido);
  EscribeCrudo(DprLeido, StringReplace(T, 'program ProyVcl;', 'program ProyVcl;'#13#10#13#10'// antes era FMX: FMX.Forms', []));
  R := A.Call('delphi_create', ['kind', 'form-vcl', 'name', 'UTrasComentario', 'project', Vcldir + '\ProyVcl.dproj']);
  Check('#4b un FMX.Forms en un COMENTARIO del .dpr no lo hace FMX: el form VCL entra (y se ve VCL: sin la nota de consola)',
    Crudo(DprLeido).Contains('// antes era FMX') and Abre(R, SK_CREATE_CREADO_FORM_FMT) and not Es(R, SN_CREATE_CONSOLE_FORM),
    Copy(R, 1, 300));
  // unit scope names: 'uses Forms' sin prefijo no dice el marco; lo dice el .dproj del IDE (FrameworkType) y no sale una nota
  // de consola falsa (revisor 7, B6)
  T := Crudo(DprLeido);
  EscribeCrudo(DprLeido, StringReplace(T, 'Vcl.Forms', 'Forms', []));
  R := A.Call('delphi_create', ['kind', 'form-vcl', 'name', 'UConScope', 'project', Vcldir + '\ProyVcl.dproj']);
  Check('#4c con unit scope names (uses Forms) el marco lo dice el .dproj: el form VCL entra sin nota de consola',
    Crudo(DprLeido).Contains('  Forms,') and Abre(R, SK_CREATE_CREADO_FORM_FMT) and not Es(R, SN_CREATE_CONSOLE_FORM),
    Copy(R, 1, 300));
  // #10
  R := A.Call('delphi_package', []);
  Check('#10 delphi_package sin dir: refusal, no error interno', Abre(R, SR_SYS_MISSING_PARAM_FMT) and
    (Resultado(R) = 'INVALID_PARAM'), Copy(R, 1, 200));
  R := A.Call('delphi_package', ['dir', '']);
  Check('#10 delphi_package con dir vacio: su motivo, INVALID_PARAM', Abre(R, SR_PACKAGE_NEED_DIR) and
    (Resultado(R) = 'INVALID_PARAM'), Copy(R, 1, 200));
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'Suelto']);
  Check('#10 delphi_create de proyecto sin dir: refusal con la pista', Rechazado(R) and Es(R, SR_CREATE_NEED_DIR) and
    R.Contains('dir') and (Resultado(R) <> 'INTERNAL'), Copy(R, 1, 200));
  // #C1
  var Sano := Base + '\Sano';
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'Sano', 'dir', Sano]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var Sanodproj := Sano + '\Sano.dproj';
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'ULlena', 'content', CONT, 'project', Sanodproj]);
  var Disk := SinMarca(DeUtf8(Crudo(Sano + '\ULlena.pas')));
  Check('#C1 create con content: crea CON el contenido y lo registra', Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and
    Disk.Contains('Result := A * 2;') and not Es(R, SR_CREATE_CREADA_NO_REGISTRADA_FMT),
    Dice([Copy(R, 1, 200), Copy(Disk, 1, 80)]));
  Check('#C1 el contenido llega entero y en CRLF', (Veces(#13#10, Disk) >= 10) and Disk.EndsWith('end.'#13#10), Cola(Disk, 20));
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'UOtra', 'content', 'unit NoCoincide;'#10'end.'#10, 'project', Proj +
    '\FugaTest.dproj']);
  // en PROJ, la carpeta del FugaTest.dproj que se nombra: la de SANO no la iba a tener nunca y la negativa "no la crea" no
  // podia caer (revisor de baterias de la 1.27)
  Check('#C1 content cuyo "unit" no casa con el nombre: RECHAZADO', Rechazado(R) and Es(R, SR_CREATE_CONTENT_NAME_FMT) and
    not Existe(Proj + '\UOtra.pas'), Copy(R, 1, 200));
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'UCorta', 'content', 'unit UCorta;'#10'interface'#10, 'project',
    Proj + '\FugaTest.dproj']);
  Check('#C1 content cortado (sin end.): RECHAZADO', Rechazado(R) and Es(R, SR_CREATE_CONTENT_NOEND), Copy(R, 1, 200));
  // (completo de Hermes de la 1.38) los saltos escapados dos veces llegan como texto: "looks cut off" no era verdad, y el
  // modelo repitio tres veces. Con un comentario delante, todo el fichero es comentario
  var Filas1: TArray<TArray<string>> := [
    ['USaltos', 'unit USaltos;\n\ninterface\n\nimplementation\n\nend.\n'],
    ['USaltosN', '// una nota\r\nunit USaltosN;\r\n\r\ninterface\r\nimplementation\r\nend.']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var ElTexto := Fila[1];
    R := A.Call('delphi_create', ['kind', 'unit', 'name', Nombre, 'content', ElTexto, 'project', Sanodproj]);
    Check(Format('#C1 %s, con los saltos escritos como texto: RECHAZADO por eso y no por cortado (ROJO)', [Nombre]),
      Rechazado(R) and Es(R, SR_CREATE_CONTENT_SALTOS_ESCRITOS) and not Existe(Sano + '\' + Nombre + '.pas'), Copy(R, 1, 300));
  end;
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'UUnaLinea', 'project', Sanodproj, 'content',
    'unit UUnaLinea; interface const S = ''a\nb''; implementation end.']);
  Check('#C1 una unit de una linea con un \n en una cadena es una unit: creada', not Fallo(R) and
    Existe(Sano + '\UUnaLinea.pas'), Copy(R, 1, 300));
  // la cabecera y el end. se leen en el CODIGO (revisor de codigo de la 1.10.0, medido con una sonda): un 'unit Vieja;'
  // comentado encima negaba la unit por su nombre, y un end. comentado pasaba por el final
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'UConNota', 'project', Sanodproj, 'content',
    '{'#13#10'unit Vieja;'#13#10'}'#13#10'unit ' +
        'UConNota;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10]);
  Check('#C1 un "unit" comentado encima de la cabecera no es la cabecera', Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and
    Existe(Sano + '\UConNota.pas'), Copy(R, 1, 200));
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'UFinNota', 'project', Sanodproj, 'content',
    'unit UFinNota;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'{'#13#10'end.'#13#10'}'#13#10]);
  Check('#C1 un end. comentado no es el final: RECHAZADO', Rechazado(R) and Es(R, SR_CREATE_CONTENT_NOEND) and
    not Existe(Sano + '\UFinNota.pas'), Copy(R, 1, 200));
  // #6
  var Solo := Base + '\soloDpr';
  CreaCarpeta(Solo);
  var Solodpr := Solo + '\Solo.dpr';
  Escribe(Solodpr, Crlf('program Solo;'#13#10#13#10'uses'#13#10'  System.SysUtils,'#13#10'  UAlgo in ' +
      '''UAlgo.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10));
  Escribe(Solo + '\UAlgo.pas', Crlf('unit UAlgo;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
  JLeido := J(A.Call('delphi_config', ['project', Solodpr]));
  Check('#6 view de un .dpr suelto: dice que NO hay .dproj', JLeido['hasDproj'].No, Copy(JLeido.Txt, 1, 300));
  Check('#6 ...no inventa framework ni plataformas', not JLeido.Trae('frameworkType') and not JLeido.Trae('platforms') and
    not JLeido.Trae('crossPlatform'), Copy(JLeido.Txt, 1, 300));
  Check('#6 ...pero SI da las units', Alguno(JLeido['units'].Lista, function(const U: TJson): Boolean
begin
  Result := (U['unit'].Txt = 'UAlgo');
end), Copy(JLeido.Txt, 1, 300));
  R := A.Call('delphi_config', ['project', Solodpr, 'command', 'add-platform', 'platform', 'Win64']);
  Check('#6 un comando que necesita .dproj sobre un .dpr: refusal clara', Rechazado(R) and Es(R, SR_CONFIG_NO_DPROJ_FMT) and
    R.Contains('.dproj'), Copy(R, 1, 250));
  JLeido := J(A.Call('delphi_config', ['project', Vcldir + '\ProyVcl.dpr']));
  Check('#6 con .dproj al lado, el .dpr se resuelve solo', (JLeido['frameworkType'].Txt <> '') and not JLeido['hasDproj'].No,
    Copy(JLeido.Txt, 1, 250));
  // El gemelo de #6 con un GRUPO: view de un .groupproj contestaba como un proyecto vacio (sin plataformas ni configuraciones,
  // crossPlatform "yes"), y una orden de escritura lo habria tocado como un .dproj (26-sep-2026).
  var Grupo := Base + '\grupo';
  CreaCarpeta(Grupo);
  var Gproj := Grupo + '\Todo.groupproj';
  var Rel := ExtractRelativePath(Grupo + '\', Vcldir + '\ProyVcl.dproj');
  Escribe(Gproj, Crlf(Format('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  ' +
      '<ItemGroup>'#13#10'    <Projects Include="%s"><Dependencies/></Projects>'#13#10'    <Projects ' +
      'Include="Falta\Falta.dproj"><Dependencies/></Projects>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10, [Rel])));
  var AntesG := Crudo(Gproj);
  JLeido := J(A.Call('delphi_config', ['project', Gproj]));
  var Ps := JLeido['projects'];
  Check('#6b view de un .groupproj: lista SUS proyectos, sin inventar plataformas', (Length(Ps.Lista) = 2) and
    Iguales(Cada(Ps.Lista, function(const P: TJson): string
begin
  Result := P['exists'].Txt;
end), ['true', 'false']) and not JLeido.Trae('platformsEnabled') and
  not JLeido.Trae('frameworkType') and Es(JLeido['note'].Txt, SN_CONFIG_GROUP_VIEW_FMT), Copy(JLeido.Txt, 1, 300));
  R := A.Call('delphi_config', ['project', Gproj, 'command', 'add-platform', 'platform', 'Win64']);
  Check('#6b ...una orden de escritura sobre el grupo: rechazada (INVALID_PARAM) y sin tocarlo',
    (Resultado(R) = 'INVALID_PARAM') and Es(R, SR_CONFIG_GROUP_FMT) and (Crudo(Gproj) = AntesG), Copy(R, 1, 250));
  R := A.Call('delphi_config', ['project', Solo + '\UAlgo.pas']);
  Check('#6b ...y lo que no es un proyecto no se lee como si lo fuera',
    MatchStr(Resultado(R), ['INVALID_PARAM', 'NOT_FOUND']) and Es(R, SR_CONFIG_NOT_PROJECT_FMT), Copy(R, 1, 250));
  // #11
  R := A.Call('delphi_config', ['project', Vcldir + '\ProyVcl.dproj', 'command', 'add-platform', 'platform', 'Win32']);
  R := A.Call('delphi_config', ['project', Vcldir + '\ProyVcl.dproj', 'command', 'remove-platform', 'platform', 'Win32']);
  Check('#11 remove-platform funciona con otra habilitada', Abre(R, SN_CFG_DESHABILITADA_PLATAFORMA_QUEDA_DECLAR_FMT),
    Copy(R, 1, 200));
  // el .dproj tal cual estaba, bytes y fecha: el mensaje solo no decia que el no-op no escribiera (revisor de baterias de la
  // 1.27)
  var Pv := Vcldir + '\ProyVcl.dproj';
  var Antes11: TArray<string> := [Crudo(Pv), SelloDe(Pv)];
  var R2 := A.Call('delphi_config', ['project', Vcldir + '\ProyVcl.dproj', 'command', 'remove-platform', 'platform', 'Win32']);
  Check('#11 repetirlo es idempotente y NO hace copia de un no-op', Abre(R2, SN_CONFIG_PLAT_ALREADY_FMT) and
    Iguales([Crudo(Pv), SelloDe(Pv)], Antes11), Copy(R2, 1, 200));
  R := A.Call('delphi_config', ['project', Vcldir + '\ProyVcl.dproj', 'command', 'remove-platform', 'platform', 'Win64']);
  Check('#11 quitar la ULTIMA plataforma: RECHAZADO', Rechazado(R) and Es(R, SR_CONFIG_PLAT_LAST_FMT), Copy(R, 1, 250));
  // #12 #13
  var STY := Base + '\estilos';
  CreaCarpeta(STY);
  Escribe(STY + '\Mi.style', Crlf('object TStyleContainer'#13#10'  object TRectangle'#13#10'    StyleName = ' +
      '''cardstyle'''#13#10'    Fill.Color = xFF2A2A2A'#13#10'  end'#13#10'  object TRectangle'#13#10'    StyleName = ' +
      '''buttonstyle'''#13#10'    Fill.Color = xFF3A3A3A'#13#10'  end'#13#10'end'#13#10));
  var Sfile := STY + '\Mi.style';
  R := A.Call('delphi_styles', ['command', 'set', 'path', Sfile, 'style', 'cardstyle', 'prop', 'Fill.Color', 'value',
    'no soy un color']);
  Check('#12 valor imposible en un .style: RECHAZADO antes de escribir', Rechazado(R) and
    Es(R, SR_STYLES_VALUE_GRAMMAR_FMT) and not TextoUtf8(Sfile).Contains('no soy un color'), Copy(R, 1, 250));
  R := A.Call('delphi_styles', ['command', 'set', 'path', Sfile, 'style', 'cardstyle', 'prop', 'Fill.Color', 'value',
    'xFF112233']);
  Check('#12 un valor legal SI se escribe', Abre(R, SN_STYLES_PROP_SET_FMT), Copy(R, 1, 200));
  R := A.Call('delphi_styles', ['command', 'set', 'path', Sfile, 'style', 'cardstyle', 'prop', 'StyleName', 'value',
    '''buttonstyle''']);
  Check('#13 renombrar a un StyleName que ya existe: RECHAZADO', Rechazado(R) and Es(R, SR_STYLES_RENAME_DUP_FMT) and
    (Veces('''buttonstyle''', TextoUtf8(Sfile)) = 1), Copy(R, 1, 250));
  R := A.Call('delphi_styles', ['command', 'set', 'path', Sfile, 'style', 'cardstyle', 'prop', 'StyleName', 'value',
    '''tarjeta''']);
  Check('#13 un rename limpio se permite y se DICE que es un rename', Abre(R, SN_STYLES_RENAMED_FMT) and
    TextoUtf8(Sfile).Contains('''tarjeta'''), Copy(R, 1, 250));
  // #17
  JLeido := J(A.Call('delphi_designer', ['command', 'prop', 'class', 'TStringGrid', 'prop', 'Options']));
  Check('#17 prop de un SET trae sus miembros', (JLeido['kind'].Txt = 'set') and JLeido['members'].Trae('goEditing'),
    Copy(JLeido.Txt, 1, 300));
  JLeido := J(A.Call('delphi_designer', ['command', 'prop', 'class', 'TButton', 'prop', 'Align']));
  Check('#17 los enums siguen igual', JLeido['members'].Trae('alNone'), Copy(JLeido.Txt, 1, 200));
  // designer
  var DFM := Base + '\Form1.dfm';
  Escribe(DFM, Crlf('object Form1: TForm1'#13#10'  Caption = ''x'''#13#10'  object Grid: TNoExisteJamas'#13#10'    Left ' +
      '= 8'#13#10'  end'#13#10'end'#13#10));
  R := A.Call('delphi_designer', ['command', 'lint', 'path', DFM]);
  // por SU aviso (DSGN-039): el nombre a secas tambien salia en cualquier negativa que citara el fichero, y "no acusa a
  // TForm1" sobre una negativa no media nada (revisor de baterias de la 1.27)
  Check('#15 lint nombra la clase que no conoce', Es(R, SN_LINT_UNKNOWN_CLASS_FMT) and R.Contains('TNoExisteJamas'),
    Copy(R, 1, 300));
  Check('#15 ...y no acusa a la clase del propio form', Es(R, SN_LINT_UNKNOWN_CLASS_FMT) and not R.Contains('TForm1'),
    Copy(R, 1, 300));
  var FMX := Base + '\Vista.fmx';
  Escribe(FMX, Crlf('object Vista: TVista'#13#10'  object Lista: TVertScrollBox'#13#10'    Viewport.Width = ' +
      '530.000000000000000000'#13#10'    Viewport.Height = 200.000000000000000000'#13#10'  end'#13#10'end'#13#10));
  R := A.Call('delphi_designer', ['command', 'lint', 'path', FMX]);
  Check('#16 Viewport.* (lo escribe el propio IDE) NO se denuncia', Abre(R, SN_DESIGNER_LINT_OK_FMT) and
    not R.Contains('Viewport'), Copy(R, 1, 300));
  // #8 #27
  R := A.Call('vault_read', ['path', 'projects/nota.md', 'offset', 5, 'limit', 3]);
  // 40 lineas, las que escribe el fixture: decia 41, la fantasma del salto final
  Check('#8 el pie dice el rango REAL mostrado', Alguno(LosQue(Lineas(R), function(const L: string): Boolean
begin
  Result := Es(L, SN_VAULT_MORE_FMT);
end), function(const L: string): Boolean
begin
  Result := L.Contains('5..7 of 40');
end), Cola(R, 200));
  Check('#8 ...y el cuerpo es ese rango', R.Contains('linea 5') and not R.Contains('linea 8'), Copy(R, 1, 300));
  R := A.Call('vault_read', ['path', 'projects/nota.md', 'offset', 99999]);
  Check('#28 offset pasado del final: se explica, no se calla', Es(R, SR_VAULT_PAST_END_FMT) and R.Contains('has 40 lines'),
    Copy(R, 1, 200));
  R := A.Call('vault_search', ['target', 'contents', 'pattern', 'linea']);
  Check('#27 target invalido: RECHAZADO en vez de caer a files en silencio', (Resultado(R) = 'INVALID_PARAM') and
    Es(R, SR_VAULT_TARGET_FMT) and R.Contains('files') and R.Contains('content'), Copy(R, 1, 250));
  R := A.Call('vault_search', ['target', 'content', 'pattern', 'linea 3']);
  Check('#27 el target bueno sigue funcionando', R.Contains('nota.md'), Copy(R, 1, 200));
  // #22
  var Schema := ToolsSchema(A);
  var Desc := Schema.Debe('delphi_fetch').Debe('inputSchema').Txt;
  // (revisor de baterias, 18-oct-2026) los limites, del FUENTE (el juez): '4' in desc era cierto con solo '1048576' (lleva un
  // 4), y el tope ya no es de 4 MB
  var Max := Tope('MAX_CHUNK');
  var Small := Tope('SMALL_CHUNK');
  Check(Format('#22 maxbytes documenta el limite REAL de los trozos inline (los del fuente: %d y %d)', [Small, Max]),
    (Max > 0) and (Small > 0) and Desc.Contains(IntToStr(Small)) and Desc.Contains(IntToStr(Max)), Copy(Desc, 1, 400));
  // M1 / unstage
  var CS := Base + '\tanda';
  CreaCarpeta(CS);
  var UNO := CS + '\Uno.pas';
  Escribe(UNO, Crlf('unit Uno;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
  R := A.Call('delphi_changeset', ['command', 'begin']);
  // The id by its own shape (ChangesetBegin: hhnnss-seq-8 hex), not by the words around it: the message now OPENS with its
  // tag, which also has a '-'.
  var CID := IdDeChangeset(R);
  R := A.Call('delphi_changeset', ['command', 'stage', 'id', CID, 'kind', 'delete', 'path', UNO]);
  Check('M1 delete se apila', Abre(R, SN_CHANGESET_STAGED_FMT), Copy(R, 1, 200));
  R := A.Call('delphi_changeset', ['command', 'stage', 'id', CID, 'kind', 'create', 'path', UNO, 'content',
    'unit Uno;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10]);
  Check('M1 create del MISMO fichero tras el delete: se acepta (la tanda es un plan)', not Fallo(R), Copy(R, 1, 250));
  R := A.Call('delphi_changeset', ['command', 'stage', 'id', CID, 'kind', 'create', 'path', CS + '\Dos.pas', 'content',
    'unit Dos;'#13#10'end.'#13#10]);
  R := A.Call('delphi_changeset', ['command', 'stage', 'id', CID, 'kind', 'create', 'path', CS + '\Dos.pas', 'content', 'x']);
  Check('M1 crear DOS veces el mismo fichero en la misma tanda: RECHAZADO', Rechazado(R) and
    Es(R, SR_CHANGESET_VIRT_EXISTS_FMT), Copy(R, 1, 250));
  R := A.Call('delphi_changeset', ['command', 'unstage', 'id', CID]);
  Check('M1b unstage quita la ultima y dice cuantas quedan', Abre(R, SN_CHANGESET_UNSTAGED_FMT) and R.Contains(' 2 '),
    Copy(R, 1, 250));
  R := A.Call('delphi_changeset', ['command', 'unstage', 'id', CID, 'n', 99]);
  Check('M1b unstage con n imposible: RECHAZADO con el numero bueno', Rechazado(R) and Es(R, SR_CHANGESET_UNSTAGE_N_FMT) and
    R.Contains('2'), Copy(R, 1, 250));
  R := A.Call('delphi_changeset', ['command', 'preview', 'id', CID]);
  Check('M1 preview aguanta una operacion sobre algo que aun no existe', not Fallo(R), Copy(R, 1, 250));
  R := A.Call('delphi_changeset', ['command', 'commit', 'id', CID]);
  Check('M1 la tanda delete+create se aplica entera (el Uno.pas NUEVO en el disco)', not Fallo(R) and Existe(UNO) and
    Crudo(UNO).Contains('unit Uno;'#13#10'interface'#13#10'implementation'), Copy(R, 1, 250));
  // #9 el del proceso local: sin workspace
  var Mbox := Buzon(Base + '\messages');
  CreaCarpeta(Mbox + '\otro');
  Escribe(Mbox + '\otro\20260825-privado.md', Crlf('''
    # privado

    solo para otro

    '''));
  var MSG: TCliente := Spawn;
  var TLeido := MSG.Call('delphi_workspace', []);
  Check('#9 el aviso NO nombra el buzon ajeno', not TLeido.Contains('otro'), Cola(TLeido, 250));
  // v1.0.4-beta: y ya NO lo dice en cada respuesta. Contar el correo ajeno era la otra mitad del mismo arreglo y envejecio
  // igual de mal: seis mensajes para otros ids, que quien lee no puede ni leer ni limpiar, dejaban la linea clavada en TODAS
  // sus respuestas para siempre (medido sobre 40 llamadas seguidas). Un aviso que grita en cada respuesta ensena a los agentes
  // a saltarse la unica linea que importara cuando el correo si sea suyo. Ese recuento vive ahora en delphi_workspace, que es
  // la llamada de orientacion.
  Check('#9 ...y NO anuncia el correo ajeno en cada respuesta', not Es(TLeido, SN_MESSAGES_PENDING_FMT) and
    not MatchStr(Resultado(TLeido), ['INTERNAL', 'NO_ANSWER']), Cola(TLeido, 250));
  Check('#9b ...pero se puede saber que lo hay, en la ficha del servidor',
    TJson.Cargado(TLeido)['server']['mailboxes'].Num = 1, Cola(TLeido, 250));
  // Desde 2026-09-25 no hay buzon "para todos": el aviso que va en cada respuesta es el del correo PROPIO (la identidad del
  // handshake, aqui "r8").
  CreaCarpeta(Mbox + '\r8');
  Escribe(Mbox + '\r8\20260825-general.md', Crlf('''
    # general

    para ti

    '''));
  TLeido := MSG.Call('delphi_workspace', []);
  Check('#9 el correo PROPIO si se anuncia como tuyo', Es(TLeido, SN_MESSAGES_PENDING_FMT) and TLeido.Contains('(r8)'),
    Cola(TLeido, 250));
  // El aviso se pegaba DETRAS del resultado: con correo esperando, cualquier respuesta JSON dejaba de poder parsearse
  // (json.loads reventaba de la nada, y solo mientras hubiera correo). Ahora entra DENTRO del objeto.
  var Jw := J(TLeido);
  Check('#9 con correo esperando, una respuesta JSON SIGUE siendo JSON', (Jw.Txt <> TJson.De('{}').Txt) and Jw.Trae('roots'),
    Copy(TLeido, 1, 120));
  Check('#9 ...y el aviso viaja dentro, en "mailbox"', Es(Jw['mailbox'].Txt, SN_MESSAGES_PENDING_FMT) and
    Jw['mailbox'].Trae('(r8)'), Copy(Jw['mailbox'].Txt, 1, 150));
  Cierra(MSG);
  // #19 add-deployfile escribia rutas ABSOLUTAS donde el IDE escribe relativas, y luego remove-deployfile no encontraba sus
  // propias entradas.
  var Extra := Sano + '\datos.txt';
  Escribe(Extra, Crlf('x' + #10));
  R := A.Call('delphi_config', ['project', Sanodproj, 'command', 'add-deployfile', 'platform', 'Win32', 'path', Extra], 600);
  if Rechazado(R) or MatchStr(Resultado(R), ['INVALID_PARAM', 'NOT_FOUND']) then
    Check('#19 add-deployfile disponible en esta maquina', False, Copy(R, 1, 200))
  else
  begin
    var Dep := Sano + '\Sano.deployproj';
    var Xml: string;
    if Existe(Dep) then
      Xml := TextoUtf8(Dep)
    else
      Xml := '';
    Check('#19 la entrada se escribe RELATIVA, como el IDE', Xml.Contains('Include="datos.txt"') and not Xml.Contains(Sano),
      (if (Xml <> '') then Cola(Xml, 400) else '(sin .deployproj)'));
    R2 := A.Call('delphi_config', ['project', Sanodproj, 'command', 'remove-deployfile', 'platform', 'Win32', 'path', Extra]);
    Check('#19 ...y remove-deployfile la encuentra', Abre(R2, SN_CONFIG_DEPLOY_REMOVED_FMT), Copy(R2, 1, 200));
  end;
  // M4: delphi_help
  R := A.Call('delphi_help', []);
  Check('M4 help por defecto: la tabla tarea -> tool', R.Contains('delphi_edit') and R.Contains('delphi_test') and
    R.Contains('delphi_changeset'), Copy(R, 1, 200));
  Check('M4 ...y cabe en poco: es un atajo, no el catalogo', Length(R) < 4000, IntToStr(Length(R)));
  R := A.Call('delphi_help', ['command', 'conventions']);
  Check('M4 conventions dice lo que vale para todas', R.Contains('srvd:') and Es(R, SN_HELP_CONVENTIONS) and
    R.Contains(PAPELERA), Copy(R, 1, 200));
  JLeido := J(A.Call('delphi_help', ['command', 'tool', 'name', 'edit']));
  Check('M4 una tool suelta: descripcion + parametros', (JLeido['tool'].Txt = 'delphi_edit') and
    JLeido['parameters'].Trae('properties'), Copy(JLeido.Txt, 1, 200));
  JLeido := J(A.Call('delphi_help', ['name', 'delphi_changeset']));
  Check('M4 con solo name, la intencion es obvia', JLeido['tool'].Txt = 'delphi_changeset', Copy(JLeido.Txt, 1, 200));
  R := A.Call('delphi_help', ['command', 'tool', 'name', 'noexiste']);
  Check('M4 tool inventada: RECHAZADO diciendo cuales hay', Rechazado(R) and Es(R, SR_HELP_NO_TOOL_ALL_FMT) and
    R.Contains('delphi_edit'), Copy(R, 1, 200));
  // #24 el schema decia classname_/create_ y la prosa class=/create=true
  var Sc := ToolsSchema(A);
  var Props := Menos(Menos(Sc.Debe('delphi_designer').Debe('inputSchema').Debe('properties').Textos, nil) +
    Menos(Sc.Debe('delphi_textedit').Debe('inputSchema').Debe('properties').Textos, nil), nil);
  Check('#24 ningun parametro se anuncia con guion bajo final', not Alguno(Props, function(const K: string): Boolean
begin
  Result := K.EndsWith('_');
end), Junta(Ordena(Props)));
  Check('#24 ...y los nombres son los de la prosa', MatchStr('classname', Props) and MatchStr('create', Props),
    Junta(Ordena(Props)));
  R := A.Call('delphi_help', ['command', 'volar']);
  // por SU negativa (SR_HELP_CMD): 'tasks' y 'conventions' salen tambien en la tabla de tasks (revisor de baterias de la 1.27)
  Check('M4 command invalido: los tres validos', Abre(R, SR_HELP_CMD) and R.Contains('tasks') and R.Contains('conventions'),
    Copy(R, 1, 200));
  // C2/C4/F2 del campo (C2 RETIRADA en la 1.27: aqui no hay repositorio, repos=[] y all() sobre una lista vacia daba PASS con
  // o sin el arreglo de la 1.15.0. Lo mide, con un repositorio de verdad, test_listas_1150 L7; revisor de baterias) (revisor
  // de baterias, 18-oct-2026) VARIOS errores de verdad: FugaU tenia uno, y "menos de dos" pasaba sin mirar nada
  EscribeCrudo(Fugau, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit FugaU;

    interface

    implementation

    initialization
      NoExisteUno := 1;
      NoExisteDos := 2;
    end.

    ''')));
  Raw := RawResult(A, 'delphi_build', ['project', Proj + '\FugaTest.dproj', 'platform', 'Win64', 'config', 'Debug'], 900);
  var B := TJson.Cargado(Raw).Debe('result').Debe('content').Debe('[0]').Debe('text');
  var Jb := J(B.Txt);
  var Errs := Jb['errors'];
  Check('F2 (preparacion) el build tiene varios errores', Length(Errs.Lista) >= 2, Copy(Jb.Txt, 1, 250));
  Check('F2 un build con varios errores nombra el PRIMERO', Jb['firstError'].Algo and Jb['firstErrorNote'].Algo and
    Errs.Algo and (Jb['firstError'].Trae('NoExisteUno') or Errs.Debe('[0]').Trae(Jb['firstError'].Txt) or
    Jb['firstError'].Trae(Errs.Debe('[0]').Txt)), Copy(Jb.Txt, 1, 250));
  Cierra(A);
  // con el servidor va su caja de paquetes: cien megas (V65 de la 1.24)
end;

initialization
  Apunta('round8', 'round-8 battery', TRound8);

end.
