unit Bat.Round10;

{ E2E battery for v0.63.0-beta - the field round-10 findings.

  The fourth wave of agents (security, contracts, a real programming job) went
  at the 0.62 server through nothing but MCP. What they found, turned into
  checks. The one that matters most is P2: a runner printing "Fail: x" was
  counted as nothing at all, so a RED suite came back green - the only time
  this server has ever called broken code working.

    R1  paserver test-connection dials only allowed hosts (SSRF, second door)
    R3  changeset commit refuses on a changed file instead of crashing
    B2  a dotted RTL namespace cannot hijack the compiler's own units
    B3  deleting a folder tells the truth: whole, or - with somebody inside -
        not at all, and a retry leaves no copy either
    B4  a bad project kind names the kinds that exist
    B5  a caller's mistake is never "Error executing tool:"
    B6  commit reports the delta once per FILE, with the right sign
    P1  naming a build folder as root lists what is inside it
    P2  PASS/FAIL counting is case-insensitive and near misses are declared
    P3  the timeout note does not contradict its own answer
    P4  nobuild with no binary does not claim it compiled
    P6  the changeset kind refusal includes delete-line
    P7  hover/definition on a non-Delphi file say so
    P8  an invented test platform is refused
    D1  rename gives an anchor that can be pasted, and a column
    D3  changeset create normalises line endings like delphi_create
    D5  preview says which line each anchor resolved to
    F5  an IPv6 git URL parses as a host, not as "["
    ..  help survives a one-letter typo; a bad sha256 does not punish the file

  De tests\python\test_round10.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRound10 = class(TPrueba)
  strict private
    function Spawn(const ExtraEnv: TArray<string> = nil): TCliente;
    function J(const TLeido: string): TJson;
    function CidDe(const R: string): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound10.SitioDelExe: string;
begin
  Result := '';
end;

function TRound10.Spawn(const ExtraEnv: TArray<string> = nil): TCliente;
begin
  // hasta 900 s por llamada: compila y ejecuta tests
  Result := Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_ALLOW_TESTS=1'] + ExtraEnv, 900);
end;

function TRound10.J(const TLeido: string): TJson;
begin
  try
    Exit(TJson.Cargado(TLeido));
  except
    Exit(TJson.De('{}'));
  end;
end;

{ El id de un changeset recien abierto, por SU forma (hhnnss-secuencia- 8 hex, ChangesetBegin), no por la frase que lo rodea; '' si no se abrio. }
function TRound10.CidDe(const R: string): string;
begin
  if Abre(R, SN_CHANGESET_BEGUN_FMT) then
    Result := IdDeChangeset(R)
  else
    Result := '';
end;

procedure TRound10.Mide;
var
  Nombre: string;
begin
  var A: TCliente := Spawn;
  // R1: paserver 198.51.100.x es rango de documentacion: ninguna maquina real tiene un perfil ahi, asi que el test mide la
  // puerta y no el estado de este ordenador.
  var R := A.Call('delphi_paserver', ['command', 'test-connection', 'host', '198.51.100.9', 'port', '3131'], 120);
  Check('R1 sondear un host a mano: RECHAZADO (era el mismo SSRF que git)', Rechazado(R) and
    Es(R, SR_PASERVER_HOST_DENIED_FMT) and R.Contains('RemoteHosts'), Copy(R, 1, 250));
  R := A.Call('delphi_paserver', ['command', 'test-connection', 'host', 'example.com', 'port', '80'], 120);
  Check('R1 ...y a Internet tambien', Rechazado(R) and Es(R, SR_PASERVER_HOST_DENIED_FMT), Copy(R, 1, 200));
  var B: TCliente := Spawn(['DELPHI_MCP_REMOTE_HOSTS=198.51.100.9']);
  R := B.Call('delphi_paserver', ['command', 'test-connection', 'host', '198.51.100.9', 'port', '59999'], 120);
  Check('R1 el host que el operador permite SI se sondea', not Es(R, SR_PASERVER_HOST_DENIED_FMT) and
    R.Contains('tcpReachable'), Copy(R, 1, 200));
  Cierra(B);
  // R3: commit
  var CS := Base + '\cs';
  CreaCarpeta(CS);
  var N := CS + '\Nota.txt';
  Escribe(N, Crlf('''
    uno
    dos
    tres

    '''));
  R := A.Call('delphi_changeset', ['command', 'begin']);
  var CID := CidDe(R);
  A.Call('delphi_changeset', ['command', 'stage', 'id', CID, 'kind', 'edit', 'path', N, 'old', 'dos', 'new', 'DOS']);
  A.Call('delphi_changeset', ['command', 'preview', 'id', CID]);
  A.Call('delphi_textedit', ['path', N, 'old', 'tres', 'new', 'TRES']);
  R := A.Call('delphi_changeset', ['command', 'commit', 'id', CID]);
  Check('R3 fichero cambiado tras el preview: RECHAZADO, sin Access Violation', Rechazado(R) and
    Es(R, SR_CHANGESET_FILE_CHANGED_FMT) and not R.Contains('Access violation'), Copy(R, 1, 250));
  Check('R3 ...y el fichero sigue como lo dejo el de fuera', Veces('TRES', TextoUtf8(N)) = 1, TextoUtf8(N));
  A.Call('delphi_changeset', ['command', 'rollback', 'id', CID]);
  // B2: RTL
  var PRJ := Base + '\App';
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', PRJ]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var Dproj := PRJ + '\App.dproj';
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'System.SysUtils', 'project', Dproj]);
  Check('B2 un nombre CUALIFICADO de la RTL: RECHAZADO (es el de una unidad de la biblioteca)', Rechazado(R) and
    Es(R, SR_CREATE_RTLNAME_FMT) and not Existe(PRJ + '\System.SysUtils.pas'), Copy(R, 1, 250));
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'Vcl.Forms', 'project', Dproj]);
  Check('B2 ...y cualquier otra unidad de la biblioteca', Rechazado(R) and Es(R, SR_CREATE_RTLNAME_FMT), Copy(R, 1, 200));
  // V33 de la 1.23: el juez es la biblioteca que resuelve dcc (las .dcu de su Search Path), no dos listas a mano: colgar de
  // uno de sus espacios se niega aunque la unidad no exista, tambien por un ambito (Generics.Collections es
  // System.Generics.Collections: pasaba), y una unidad de un componente registrado (Indy) es tan de la biblioteca como la RTL
  // (pasaba)
  var Filas1: TArray<TArray<string>> := [
    ['Vcl.NoExisteNunca', SR_CREATE_RTLNS_FMT],
    ['Generics.Collections', SR_CREATE_RTLNS_FMT],
    ['IdHTTP', SR_CREATE_RTLNAME_FMT]];
  for var Fila in Filas1 do
  begin
    Nombre := Fila[0];
    var Msg := Fila[1];
    R := A.Call('delphi_create', ['kind', 'unit', 'name', Nombre, 'project', Dproj]);
    Check(Format('B2 %s: RECHAZADO (%s)', [Nombre, IfThen(Msg = SR_CREATE_RTLNS_FMT, 'SR_CREATE_RTLNS_FMT',
      'SR_CREATE_RTLNAME_FMT')]), Rechazado(R) and Es(R, Msg) and
      not Existe(PRJ + '\' + Nombre + '.pas'), Copy(R, 1, 250));
  end;
  // ...y un nombre corto que solo tapa por un AMBITO (SysUtils es System.SysUtils, Consts es Vcl.Consts) se crea con una NOTA,
  // no se niega (David, 25-oct-2026): solo afecta a codigo que escriba el nombre sin cualificar. SysUtils se negaba. Los
  // ambitos son los de SU proyecto (V106 de la 1.23.1): esta consola no tiene Vcl, y en ella "uses Consts" no encuentra nada
  // (F2613, medido con dcc); la nota le decia que tapaba Vcl.Consts, y esta bateria lo daba por bueno
  var Prjv := Base + '\AppV';
  R := A.Call('delphi_create', ['kind', 'project-vcl', 'name', 'AppV', 'dir', Prjv]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var Filas2: TArray<TArray<string>> := [
    ['SysUtils', Dproj, PRJ, 'System.SysUtils'],
    ['Consts', Dproj, PRJ, ''],
    ['Consts', Prjv + '\AppV.dproj', Prjv, 'Vcl.Consts']];
  for var Fila in Filas2 do
  begin
    Nombre := Fila[0];
    var DprojLeido := Fila[1];
    var Dir := Fila[2];
    var Tapa := Fila[3];
    R := A.Call('delphi_create', ['kind', 'unit', 'name', Nombre, 'project', DprojLeido]);
    var Creada := Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and Existe(Dir + '\' + Nombre + '.pas');
    if Tapa <> '' then
      Check(Format('B2 %s en %s: se crea con la nota de lo que tapa por SUS ambitos (%s)',
        [Nombre, ExtractFileName(DprojLeido), Tapa]), Creada and Es(R, SN_CREATE_NOMBRE_TAPADO_FMT) and R.Contains(Tapa) and
        R.Contains(ExtractFileName(DprojLeido)), Copy(R, 1, 400))
    else
      Check(Format('B2 %s en %s: sin nota, sus ambitos no la tapan', [Nombre, ExtractFileName(DprojLeido)]), Creada and
        not Es(R, SN_CREATE_NOMBRE_TAPADO_FMT), Copy(R, 1, 400));
  end;
  R := A.Call('delphi_create', ['kind', 'unit', 'name', 'MiEmpresa.Datos', 'project', Dproj]);
  Check('B2 un espacio de nombres PROPIO sigue valiendo, y sin nota', Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and
    not Es(R, SN_CREATE_NOMBRE_TAPADO_FMT), Copy(R, 1, 200));
  R := A.Call('delphi_create', ['kind', 'project-web', 'name', 'X', 'dir', Base + '\X']);
  // (revisor de baterias de la 1.27) B4 y P6 con su id: los nombres los traia tambien cualquier eco o nota
  Check('B4 un kind de proyecto inventado nombra los que existen', Abre(R, SR_CREATE_PROJECT_KIND) and
    R.Contains('project-console') and R.Contains('project-vcl'), Copy(R, 1, 250));
  // B3: rm
  var D := Base + '\paraborrar';
  CreaCarpeta(D + '\sub');
  EscribeDos(D + '\sub\a.txt', 'a');
  // con un programa dentro (su carpeta actual) Windows no deja llevarsela: ni la mitad, ni una copia por intento
  var Antes := Length(Copias(Base, '', CAJON_BORRADOS));
  var Dentro := TPrograma.Create('ping -n 60 127.0.0.1', D);
  try
    for var Intento := 1 to 2 do
    begin
      R := A.Call('delphi_delete', ['path', D]);
      Check(Format('B3 una carpeta en uso, intento %d: se niega, sigue entera y no hay copia', [Intento]),
        Abre(R, SR_FILE_DELETE_LOCKED_FMT) and TFile.Exists(D + '\sub\a.txt') and (Length(Copias(Base, '', CAJON_BORRADOS)) = Antes),
        Copy(R, 1, 300));
    end;
  finally
    Dentro.Free;
  end;
  R := A.Call('delphi_delete', ['path', D]);
  Check('B3 ya sin nadie dentro: borrada de verdad, con UNA copia', Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and not TDirectory.Exists(D) and
    (Length(Copias(Base, '', CAJON_BORRADOS)) = Antes + 1), Copy(R, 1, 300));
  // B5
  var Ghost := PRJ + '\NoExiste.pas';
  for var Tool in ['delphi_symbols'] do
  begin
    R := A.Call(Tool, ['path', Ghost]);
    // v1.0.4-beta: el prefijo pasa a "error:". La regla 11 de las propias convenciones lo dice: "RECHAZADO:" es "te lo he
    // denegado a proposito, no insistas" y "error:" es "no he podido (no existe...): corrige y repite" - con un fichero que
    // falta como ejemplo literal. Lo que esta linea vigila de verdad (que no salga como fallo interno) no cambia.
    Check(Format('B5 %s con un fichero que no esta: "error:", no fallo interno', [Tool]), (Resultado(R) = 'NOT_FOUND') and
      Es(R, SR_LSP_NO_FILE_FMT), Copy(R, 1, 200));
  end;
  R := A.Call('delphi_hover', ['path', Ghost, 'line', 0, 'character', 0]);
  Check('B5 hover igual', (Resultado(R) = 'NOT_FOUND') and Es(R, SR_LSP_NO_FILE_FMT), Copy(R, 1, 200));
  // (era name=X; desde la 1.22.0 name es un parametro de delphi_config -set-property- y la respuesta es CFG-110 "no va con
  // este comando", que es otra cosa)
  R := A.Call('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'nombre', 'X']);
  Check('B5 un parametro que no existe es "error:", no "Error executing tool:"', (Resultado(R) = 'INVALID_PARAM') and
    Abre(R, SR_SYS_UNKNOWN_PARAM_FMT), Copy(R, 1, 200));
  // B6/D3/D5
  var Delta := CS + '\Delta.txt';
  Escribe(Delta, Crlf('''
    a
    b
    c
    d

    '''));
  R := A.Call('delphi_changeset', ['command', 'begin']);
  var Cid2 := CidDe(R);
  A.Call('delphi_changeset', ['command', 'stage', 'id', Cid2, 'kind', 'edit', 'path', Delta, 'old', 'a', 'new', 'A']);
  // con su old: sin el, delete-line solo borra una linea EN BLANCO (M-4 del revisor de la noche del 10-oct; la 'c' tiene
  // texto)
  A.Call('delphi_changeset', ['command', 'stage', 'id', Cid2, 'kind', 'delete-line', 'path', Delta, 'atline', 3, 'old', 'c']);
  var Nuevo := CS + '\Nuevo.pas';
  A.Call('delphi_changeset', ['command', 'stage', 'id', Cid2, 'kind', 'create', 'path', Nuevo, 'content', '''
    unit Nuevo;
    interface
    implementation
    end.

    ''']);
  var Pv := J(A.Call('delphi_changeset', ['command', 'preview', 'id', Cid2]));
  var Ops := Pv['operations'];
  Check('D5 preview dice en que linea resolvio el ancla', Alguno(LosQue(Ops.Lista, function(const O: TJson): Boolean
begin
  Result := (O['kind'].Txt = 'edit');
end), function(const O: TJson): Boolean
begin
  Result := O['atline'].Algo;
end), Copy(Pv.Txt, 1, 300));
  R := A.Call('delphi_changeset', ['command', 'commit', 'id', Cid2]);
  // el delta se cuenta SIN la nota SYS-045 (1.29.1): esa nombra la copia de la papelera, y su ruta repite 'Delta.txt'
  var Corte := R.IndexOf('[' + Etiqueta(SN_COPIAS_DE_LA_LLAMADA_FMT) + ']');
  var Cuerpo := IfThen(Corte < 0, R, Copy(R, 1, Corte));
  var Nota := IfThen(Corte < 0, '', R.Substring(Corte));
  Check('B6 el commit da el delta UNA vez por fichero', Veces('Delta.txt', Cuerpo) = 1, Copy(R, 1, 400));
  Check('B6c ...y la nota SYS-045 nombra la copia de Delta.txt en la papelera (Nuevo.pas no tenia antes)',
    Nota.Contains(Format('\%s\', [PAPELERA])) and Nota.Contains('Delta.txt') and not Nota.Contains('Nuevo.pas'), Cola(R, 300));
  Check('B6 ...y no le pone "+" a lo que quita', Alguno(Lineas(R), function(const LLeido: string): Boolean
begin
  Result := LLeido.Contains('Delta.txt') and LLeido.Contains('(-1 lines in total)');
end), Copy(R, 1, 400));
  var Raw := Crudo(Nuevo);
  // ni un LF suelto
  Check('D3 un create dentro de un changeset nace en CRLF, como delphi_create', (Veces(#13#10, Raw) >= 4) and
    not Raw.Replace(#13#10, '').Contains(#10), Copy(Raw, 1, 60));
  // P1
  var OUT_ := PRJ + '\Win64\Debug';
  CreaCarpeta(OUT_);
  EscribeCrudo(OUT_ + '\App.exe', 'MZ');
  var JLeido := J(A.Call('delphi_list', ['root', PRJ + '\Win64', 'pattern', '*']));
  Check('P1 nombrar Win64 como root SI lista lo que hay debajo', JLeido['total'].Num(0) >= 1, Copy(JLeido.Txt, 1, 250));
  JLeido := J(A.Call('delphi_list', ['root', PRJ]));
  Check('P1b sin pattern se dice que solo salen ficheros Delphi', JLeido.Trae('maskNote'), Copy(JLeido.Txt, 1, 250));
  // P2/P3/P4
  var T := Base + '\MiTest';
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'MiTest', 'dir', T]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  EscribeCrudo(T + '\MiTest.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
    program MiTest;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils;

    begin
      Writeln('PASS uno');
      Writeln('Fail dos capitalizado');
      Writeln('FAILED tres');
      Writeln('pass cuatro en minusculas');
      Writeln('[ OK ] cinco no debe contar');
      Halt(1);
    end.

    ''')));
  JLeido := J(A.Call('delphi_test', ['command', 'run', 'project', T + '\MiTest.dproj'], 900));
  Check('P2 "Fail" y "FAILED" CUENTAN como fallo (un rojo ya no sale verde)', (JLeido['failed'].Num(0) >= 2) and
    (JLeido['result'].Txt = 'fail'), Copy(JLeido.Txt, 1, 350));
  Check('P2 "pass" en minusculas cuenta', JLeido['passed'].Num(0) >= 2, Copy(JLeido.Txt, 1, 300));
  Check('P2 el senuelo entre corchetes NO cuenta pero SE DECLARA', JLeido['linesNotCounted'].Num(0) >= 1,
    Copy(JLeido.Txt, 1, 350));
  R := A.Call('delphi_test', ['command', 'run', 'project', T + '\MiTest.dproj', 'platform', 'Marte'], 300);
  // (la negativa sola, como las demas de delphi_test: llevaba project y framework porque se juzgaba despues de leer su fuente,
  // y la fuente de un build se elige ya con su plataforma y su config - C4 de la 1.35)
  Check('P8 una plataforma inventada: RECHAZADA', Rechazado(R) and Es(R, SR_TEST_PLATFORM_UNKNOWN_FMT), Copy(R, 1, 200));
  R := A.Call('delphi_test', ['command', 'run', 'project', T + '\MiTest.dproj', 'config', 'Release', 'nobuild', True], 300);
  Check('P4 nobuild sin binario no dice que compilo: dice que NO hay binario', Abre(R, SR_TEST_NOBINARY_NOBUILD) and
    not Es(R, SR_TEST_NOBINARY), Copy(R, 1, 250));
  // P6/P7
  var RLeido := A.Call('delphi_changeset', ['command', 'begin']);
  var Cid3 := CidDe(RLeido);
  R := A.Call('delphi_changeset', ['command', 'stage', 'id', Cid3, 'kind', 'chapuza', 'path', Delta]);
  Check('P6 el rechazo de kind incluye delete-line', Abre(R, SR_CHANGESET_KIND) and R.Contains('delete-line'), Copy(R, 1, 200));
  var TXT := Base + '\Nota2.txt';
  Escribe(TXT, Crlf('esto no es pascal'#10));
  R := A.Call('delphi_hover', ['path', TXT, 'line', 0, 'character', 1]);
  Check('P7 hover sobre algo que no es Delphi lo dice', Rechazado(R) and Es(R, SR_LSP_NOT_SOURCE_FMT), Copy(R, 1, 200));
  R := A.Call('delphi_definition', ['path', TXT, 'line', 0, 'character', 1]);
  Check('P7 definition igual', Rechazado(R) and Es(R, SR_LSP_NOT_SOURCE_FMT), Copy(R, 1, 200));
  // D1
  var Upas := PRJ + '\UCalc.pas';
  // dos apariciones en UNA linea sangrada: lo que prometen los dos D1
  Escribe(Upas, Crlf('''
    unit UCalc;

    interface

    function Doble(A: Integer): Integer;

    implementation

    function Doble(A: Integer): Integer;
    begin
        Result := A * 2;
    end;

    function Cuadruple(A: Integer): Integer;
    begin
        Result := Doble(Doble(A));
    end;

    end.

    '''));
  A.Call('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Upas]);
  JLeido := J(A.Call('delphi_rename_symbol', ['path', Upas, 'line', 4, 'character', 9, 'newname', 'Triple'], 600));
  var Chg := Aciertos(JLeido, 'changes');
  var Disco := DeUtf8(Crudo(Upas)).Split([#13#10]);
  // 1-based, como 'line'
  var L := IndexStr('    Result := Doble(Doble(A));', Disco) + 1;
  var Doble := LosQue(Chg, function(const C: TJson): Boolean
begin
  Result := (C['line'].Num = L);
end);
  Check('D1 cada cambio trae su linea tal cual (el ancla, con su indentacion), no el texto recortado', (Length(Chg) = 4) and
    Todos(Chg, function(const C: TJson): Boolean
begin
  Result := (C['text'].Txt = Disco[C.Debe('line').Num - 1]);
end) and Alguno(Doble, function(const C: TJson): Boolean
begin
  Result := C.Debe('text').Txt.StartsWith('    ');
end) and not Alguno(Chg, function(const C: TJson): Boolean
begin
  Result := C.Trae('anchor');
end), Copy(Juntos(Chg), 1, 300));
  Check('D1 ...y la columna, para dos apariciones en una misma linea',
    Iguales(Ordena(Cada(Doble, function(const C: TJson): string
begin
  Result := C['character0'].Txt;
end)), [IntToStr(14), IntToStr(20)]), Copy(Juntos(Chg), 1, 300));
  // F5 / varios
  R := A.Call('delphi_git', ['repo', Base + '\clon6', 'command', 'clone', 'message', 'http://[::1]:3131/mcp']);
  Check('F5 una URL IPv6 se lee como host, no como "["', Rechazado(R) and Es(R, SR_GIT_REMOTE_OFF_FMT) and R.Contains('::1'),
    Copy(R, 1, 250));
  Check('F5b un clone rechazado no deja la carpeta destino', not TDirectory.Exists(Base + '\clon6'),
    BoolToStr(TDirectory.Exists(Base + '\clon6'), True));
  R := A.Call('delphi_help', ['command', 'tool', 'name', 'delphi_edt']);
  Check('help aguanta una errata de una letra', R.Contains('delphi_edit') and
    (Es(R, SN_HELP_ASSUMED_FMT) or R.Contains('"tool"')), Copy(R, 1, 250));
  // ...pero no una de DOS: delphi_nope contestaba el contrato de delphi_move
  R := A.Call('delphi_help', ['command', 'tool', 'name', 'delphi_nope']);
  Check('help NO asume una tool a dos letras', (Resultado(R) = 'NOT_FOUND') and not Es(R, SN_HELP_ASSUMED_FMT),
    Copy(R, 1, 250));
  R := A.Call('delphi_upload', ['path', Base + '\x.bin', 'chunkbase64', DeUtf8(EnBase64('abc')), 'sha256', 'no-es-un-hash']);
  Check('un sha256 mal escrito rechaza el PARAMETRO, no castiga al fichero', Rechazado(R) and Es(R, SR_UPLOAD_BAD_SHA_FMT) and
    not Existe(Base + '\x.bin.corrupt'), Copy(R, 1, 250));
  JLeido := J(A.Call('delphi_projects', ['name', 'no-hay-nada-asi']));
  Check('projects sin coincidencias dice cuantos hay', JLeido.Trae('note'), Copy(JLeido.Txt, 1, 200));
  Cierra(A);
end;

initialization
  Apunta('round10', 'round-10 battery', TRound10);

end.
