unit Bat.Round11;

{ E2E battery for v0.64.0-beta - the field round-11 findings.

  The fifth wave: a security audit of the surfaces nobody had attacked yet, and
  a MAINTENANCE job on code another agent had written. Two things came out of
  it that a reviewer would call the same mistake in two places: a tool doing
  work on the caller's behalf without asking the jail first.

    S1  a .rc cannot make the resource compiler read outside the jail
        (it read C:\Windows\win.ini, and then the server's own settings.ini -
        the file the AuthToken lives in - into a downloadable .res)
    S2  add-profile goes through the same host gate as the raw probe
        (writing a profile and then "testing" it was a port scanner)
    S3  remove-profile exists, because profiles live outside the workspace and
        nothing else here could clean one up
    R1  rename says WHERE it looked, and refuses when a lookalike resolves
        elsewhere (it said applicable:true and left a sibling project broken)
    R2  the definition change carries an anchor, like every other change
    C1  delphi_test with only "project" means run
    C2  delphi_config accepts unit= as well as path=
    C3  delphi_projects says which folders a project compiles against

  De tests\python\test_round11.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRound11 = class(TPrueba)
  strict private
    LA_BASE: string;
    function Spawn(const ExtraEnv: array of const): TCliente;
    function J(const TLeido: string): TJson;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRound11.SitioDelExe: string;
begin
  Result := '';
end;

function TRound11.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TRound11.Spawn(const ExtraEnv: array of const): TCliente;
begin
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + LA_BASE, 'DELPHI_MCP_ALLOW_TESTS=1'];
  Env := Env + EntornoDe(ExtraEnv);
  // plazo de 900 s: aqui se compila
  Result := Arranca(Env, 900);
end;

function TRound11.J(const TLeido: string): TJson;
begin
  try
    Exit(TJson.Cargado(TLeido));
  except
    Exit(TJson.De('{}'));
  end;
end;

procedure TRound11.Mide;
begin
  var SRC := ExeBajoPrueba;
  // la carpeta de la bateria; la JAULA es una subcarpeta, para que lo que tiene que estar FUERA de ella (S4) quede tambien
  // dentro de la carpeta de la bateria y no suelto en la raiz comun
  LA_BASE := Base + '\jaula';
  // el conversor de estilos vive junto al servidor: sin el, command=build para antes de llegar al .rc y no se puede comprobar
  // su jaula
  var A: TCliente := Spawn([]);
  // S1: the .rc as a file reader
  var ST := LA_BASE + '\styles';
  CreaCarpeta(ST);
  Escribe(ST + '\a.style', Crlf('object TStyleContainer'#13#10'  object TRectangle'#13#10'    StyleName = ''x'''#13#10' ' +
      ' end'#13#10'end'#13#10));
  var RC := ST + '\a.rc';
  Escribe(RC, Crlf('AUDSEC RCDATA "C:\Windows\win.ini"'#13#10));
  var R := A.Call('delphi_styles', ['command', 'build', 'path', ST], 300);
  Check('S1 un .rc que apunta FUERA de la jaula: no se compila', Abre(R, SR_STYLES_RC_OUTSIDE_FMT), Copy(R, 1, 300));
  Check('S1 ...y no queda ningun .res con eso dentro', not Existe(ST + '\a.res'), Junta(Nombres(ST)));
  Escribe(RC, Crlf('MIESTILO RCDATA "a.bin.style"'#13#10));
  R := A.Call('delphi_styles', ['command', 'build', 'path', ST], 300);
  // (el conversor de estilos vive junto al servidor desplegado, no junto a esta copia; lo que se comprueba aqui es que el
  // rechazo NO es por la jaula)
  Check('S1 un .rc con rutas de dentro no lo veta la jaula (y el build de estilos SI corre)',
    not Es(R, SR_STYLES_RC_OUTSIDE_FMT) and not Es(R, SR_JAIL_FMT) and not Abre(R, SR_STYLES_NO_CONVERTER) and
    (Resultado(R) <> 'NO_ANSWER') and Existe(ST + '\a.res'), Dice([Copy(R, 1, 250), Junta(Nombres(ST))]));
  Escribe(RC, Crlf('ESCAPE RCDATA "..\..\..\..\Windows\win.ini"'#13#10));
  R := A.Call('delphi_styles', ['command', 'build', 'path', ST], 300);
  Check('S1 ...y un ..\..\ tampoco cuela', Abre(R, SR_STYLES_RC_OUTSIDE_FMT), Copy(R, 1, 250));
  // S2/S3: los perfiles Sin tocar lo real (revisor de baterias de la 1.27): un perfil creado de verdad deja su .profile en el
  // APPDATA y su asiento en el HKCU del IDE, y una prueba no los toca (S2 lo hacia con el IDE cerrado). Lo que se mide es la
  // PUERTA del host, contra el paclient de mentira y un APPDATA de prueba: con el host permitido la llamada LLEGA a paclient
  // (su registro lo dice) y el falso no crea el .profile, asi que el servidor no escribe asiento (Mcp.Tools.PAServer: solo con
  // exit 0 y el fichero en disco). El borrado de verdad, con la copia del asiento, lo mide test_get_sdk_1230
  R := A.Call('delphi_paserver', ['command', 'add-profile', 'name', 'r11probe', 'host', '198.51.100.9', 'port', '64211',
    'password', 'x', 'platform', 'Linux64'], 300);
  Check('S2 crear un perfil hacia un host no permitido: RECHAZADO', Rechazado(R) and Es(R, SR_PASERVER_HOST_DENIED_FMT) and
    R.Contains('RemoteHosts'), Copy(R, 1, 250));
  var ADR11 := AppdataPerfil(Base, 'otro-r11', '192.0.2.1', 'Linux64');
  var SCRR11 := Base + '\scratch-r11';
  CreaCarpeta(SCRR11);
  var LOGR11 := Base + '\paclient-r11.log';
  var B: TCliente := Spawn(['DELPHI_MCP_REMOTE_HOSTS', '198.51.100.9', 'APPDATA', ADR11, 'DELPHI_MCP_PACLIENT', PaclientFalso,
    'MCP_STUB_SCRATCH', SCRR11, 'MCP_STUB_LOG', LOGR11]);
  R := B.Call('delphi_paserver', ['command', 'add-profile', 'name', 'r11probe', 'host', '198.51.100.9', 'port', '64211',
    'password', 'x', 'platform', 'Linux64'], 300);
  var Llamadas: string;
  if TFile.Exists(LOGR11) then
    Llamadas := TextoUtf8(LOGR11)
  else
    Llamadas := '';
  var Nacidos := Cada(LosQue(Debajo(ADR11), function(const Ruta: string): Boolean
begin
  Result := (ExtractFileName(Ruta).ToLower = 'r11probe.profile');
end), function(Ruta: string): string
begin
  Result := ExtractFileName(Ruta);
end);
  // con el IDE abierto el servidor lo dice antes de llamar (PAS-029): un SALTO que se ve
  if Es(R, SR_PASERVER_IDE_OPEN) then
    Writeln('SKIP S2 (control): el IDE esta abierto en esta maquina (PAS-029)')
  else
    Check('S2 con el host permitido la puerta deja pasar: llega a paclient (el de mentira, que no crea el perfil) y no ' +
        'nace nada', not Es(R, SR_PASERVER_HOST_DENIED_FMT) and Llamadas.Contains('r11probe') and (Nacidos = nil),
      Dice([Copy(R, 1, 250), Cola(Llamadas, 300), Junta(Nacidos)]));
  R := B.Call('delphi_paserver', ['command', 'remove-profile', 'name', 'no-existe-r11'], 120);
  Check('S3 borrar un perfil que no existe se explica', Rechazado(R) and Es(R, SR_PASERVER_NO_PROFILE_FMT), Copy(R, 1, 200));
  // R1/R2: el rename honesto
  var P1 := LA_BASE + '\Lib';
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'Lib', 'dir', P1]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var Ucalc := P1 + '\UCalc.pas';
  Escribe(Ucalc, Crlf('''
    unit UCalc;

    interface

    type
      TCalc = class
      public
        function Doble(A: Integer): Integer;
      end;

    implementation

    function TCalc.Doble(A: Integer): Integer;
    begin
        Result := A * 2;
    end;

    end.

    '''));
  R := A.Call('delphi_config', ['project', P1 + '\Lib.dproj', 'command', 'add-unit', 'unit', Ucalc]);
  Check('C2 delphi_config acepta unit= como alias de path= (y la unit ENTRA en el proyecto)', not Fallo(R) and
    TextoUtf8(P1 + '\Lib.dpr').Contains('UCalc') and TextoUtf8(P1 + '\Lib.dproj').Contains('UCalc.pas'), Copy(R, 1, 250));
  var JLeido := J(A.Call('delphi_rename_symbol', ['path', Ucalc, 'line', 7, 'character', 14, 'newname', 'Triple'], 600));
  Check('R1 el rename dice DONDE ha buscado', JLeido['scope'].Algo, Copy(JLeido.Txt, 1, 300));
  var Defchg := LosQue(Aciertos(JLeido, 'changes'), function(const C: TJson): Boolean
begin
  Result := (C['kind'].Txt = 'definition');
end);
  if Defchg <> nil then
    Check('R2 el cambio de la definicion trae su linea tal cual (text), como los demas',
      Todos(Defchg, function(const C: TJson): Boolean
begin
  Result := C['text'].Algo and not C.Trae('anchor');
end), Copy(Juntos(Defchg), 1, 250))
  else
    Writeln('NOTA: R2 no se mide: el motor devolvio la definicion entre los usos (no hay cambio "definition")');
  // C1/C3
  var T := LA_BASE + '\MiTest';
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'MiTest', 'dir', T]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  EscribeCrudo(T + '\MiTest.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
    program MiTest;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils;

    begin
      Writeln('PASS uno');
    end.

    ''')));
  R := A.Call('delphi_test', ['project', T + '\MiTest.dproj'], 900);
  // el JSON de un run, con su campo result ('result' suelto lo traia cualquier texto; revisor de baterias, 18-oct-2026)
  Check('C1 delphi_test con solo "project" se entiende como run', not Es(R, SR_TEST_NEED_PATH) and TJson.De(R).Trae('result'),
    Copy(R, 1, 250));
  A.Call('delphi_config', ['project', T + '\MiTest.dproj', 'command', 'add-searchpath', 'path', P1]);
  JLeido := J(A.Call('delphi_projects', []));
  var Mit := LosQue(DeCadaGrupo(JLeido, 'projects'), function(const P: TJson): Boolean
begin
  Result := (P['name'].Txt = 'MiTest.dproj');
end);
  Check('C3 delphi_projects dice contra que carpetas compila', (Mit <> nil) and Mit[0]['compilesAgainst'].Algo,
    Copy(Juntos(Mit), 1, 300));
  // los dos MUROS derribados W1: coser un cambio que toca N sitios del MISMO fichero era N llamadas sin atomicidad, o N+3 con
  // ella. Ahora es una, y con red.
  var W := LA_BASE + '\UCose.pas';
  Escribe(W, Crlf('''
    unit UCose;
    interface
    type
      TCosa = class
      private
        FA: Integer;
      public
        procedure Uno;
        procedure Dos;
      end;
    implementation
    end.

    '''));
  var Edits := EnJson(Lista([Obj(['old', '    FA: Integer;', 'new', '    FA: Integer;'#13#10'    FB: string;']),
    Obj(['old', '    procedure Uno;', 'new', '    procedure Uno(A: Integer);']),
    Obj(['old', '    procedure Dos;', 'new', '    procedure Dos(B: string);'])]));
  R := A.Call('delphi_edit', ['path', W, 'edits', Edits]);
  var Disk := TextoUtf8(W);
  Check('W1 tres ediciones sobre un fichero en UNA llamada', Abre(R, SN_PATCH_EDITS_OK_FMT) and
    (EnDos(R, #10)[0]).Contains(' 3 ') and Disk.Contains('FB: string;') and Disk.Contains('Uno(A: Integer)'), Copy(R, 1, 250));
  var Bad := EnJson(Lista([Obj(['old', '    procedure Uno(A: Integer);', 'new', '    procedure Uno(A, C: Integer);']),
    Obj(['old', 'ESTA LINEA NO EXISTE', 'new', 'x'])]));
  R := A.Call('delphi_edit', ['path', W, 'edits', Bad]);
  Check('W1 si una falla, se deshacen TODAS (byte a byte)', Abre(R, SR_PATCH_EDITS_ROLLED_FMT) and (TextoUtf8(W) = Disk),
    Copy(R, 1, 250));
  R := A.Call('delphi_edit', ['path', W, 'edits', 'esto no es json']);
  Check('W1 un "edits" que no es JSON se explica', Rechazado(R) and Es(R, SR_PATCH_EDITS_JSON_FMT), Copy(R, 1, 200));
  // W2: orientarse en codigo ajeno costaba un delphi_read por fichero
  var Jd := J(A.Call('delphi_symbols', ['path', P1]));
  Check('W2 delphi_symbols sobre una CARPETA resume todas sus units', (Jd['total'].Num(0) >= 1) and
    (DeCadaGrupo(Jd, 'units') <> nil), Copy(Jd.Txt, 1, 250));
  var UcalcLeido := LosQue(DeCadaGrupo(Jd, 'units'), function(const U: TJson): Boolean
begin
  Result := (U['unit'].Txt = 'UCalc');
end);
  // Cada declaracion es un objeto: el texto ENTERO (aunque ocupe varias lineas), a que clase pertenece y en que linea esta.
  var Decls: TJson;
  if UcalcLeido <> nil then
    Decls := UcalcLeido[0]['declares']
  else
    Decls := TJson.De('');
  Check('W2 ...con lo que cada una declara, miembros incluidos', Alguno(Decls.Lista, function(const D: TJson): Boolean
begin
  Result := D['decl'].Trae('Doble') or D['decl'].Trae('Triple');
end), Copy(Juntos(UcalcLeido), 1, 250));
  Check('W2 ...diciendo de que clase es cada miembro y en que linea', Alguno(Decls.Lista, function(const D: TJson): Boolean
begin
  Result := (D['of'].Txt = 'TCalc') and D['line'].Algo;
end), Copy(Decls.Txt, 1, 250));
  // S4: la MISMA puerta, otro compilador {$I} y {$R} meten un fichero en la compilacion. El compilador lo abre con los
  // permisos del servidor, y lo que entra sale por dos sitios: dentro del binario (que se descarga) y citado palabra por
  // palabra en los errores si no es Pascal. Medido: un .txt de fuera volvio como "Undeclared identifier: 'esto'". fuera de la
  // jaula, dentro de la bateria
  var Fuera := Base + '\FUERA-R11.inc';
  Escribe(Fuera, Crlf('SECRETO_UNO = 1;'#10));
  var PF := LA_BASE + '\Incl';
  R := A.Call('delphi_create', ['kind', 'project-console', 'name', 'Incl', 'dir', PF]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  EscribeCrudo(PF + '\Incl.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
    program Incl;

    {$APPTYPE CONSOLE}

    const
    {$I '
    ''' + Fuera + '''
    '}

    begin
      Writeln(SECRETO_UNO);
    end.

    ''')));
  R := A.Call('delphi_build', ['project', PF + '\Incl.dproj', 'platform', 'Win64', 'config', 'Debug'], 900);
  Check('S4 un {$I} que apunta FUERA de la jaula: no se compila', Rechazado(R) and Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and
    R.Contains('{$I'), Copy(R, 1, 250));
  Check('S4 ...y no viene ni una palabra del fichero de fuera', not R.Contains('SECRETO_UNO'), Copy(R, 1, 250));
  Check('S4 ...y es un RECHAZO, no un "Error executing tool"', Resultado(R) <> 'INTERNAL', Copy(R, 1, 120));
  // S4b: {$R a.res a.rc} - el .rc del que sale el .res es la SEGUNDA ruta de la directiva, y brcc32 tambien lo abre con los
  // permisos del servidor (V2 de la 1.23: la puerta solo juzgaba la primera hasta el 26-sep-2026; aqui no la vigilaba nadie).
  // Y el control: la misma forma con el .rc DENTRO no se niega
  var RCFuera := Base + '\FUERA-R11.rc';
  Escribe(RCFuera, Crlf('1 RCDATA "FUERA-R11.inc"'#10));
  Escribe(PF + '\dentro.rc', Crlf('1 RCDATA "dentro.rc"'#10));
  var LosRcLeido1: TArray<string> := [RCFuera, 'dentro.rc'];
  var LosFueraLeido1: TArray<Boolean> := [True, False];
  for var N1 := 0 to 1 do
  begin
    var RcLeido := LosRcLeido1[N1];
    var FueraLeido := LosFueraLeido1[N1];
    EscribeCrudo(PF + '\Incl.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
      program Incl;

      {$APPTYPE CONSOLE}
      {$R *.res}
      {$R Recurso.res '
      ''' + RcLeido + '''
      '}

      begin
      end.

      ''')));
    R := A.Call('delphi_build', ['project', PF + '\Incl.dproj', 'platform', 'Win64', 'config', 'Debug'], 900);
    if FueraLeido then
      Check('S4b un {$R a.res a.rc} con el .rc FUERA de la jaula: no se compila', Rechazado(R) and
        Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and R.Contains('FUERA-R11.rc'), Copy(R, 1, 250))
    else
    begin
      // (revisor de baterias de la 1.27) `not mc.es(...)` pasaba con cualquier otro fallo (un timeout, otra negativa): dejarlo
      // pasar es que el build LLEGA a msbuild y contesta con su resultado (aqui falla, medido: el .rc no es un RcCompile del
      // .dproj y Recurso.res no se genera; da igual, la puerta ya lo dejo pasar)
      Check('S4b ...y con el .rc DENTRO la puerta lo deja pasar', not Fallo(R) and J(R).Trae('success') and
        not Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT), Copy(R, 1, 250));
    end;
  end;
  // lo normal sigue compilando: {$R *.res} y un include de dentro
  Escribe(PF + '\dentro.inc', Crlf('SECRETO_UNO = 1;'#10));
  EscribeCrudo(PF + '\Incl.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
    program Incl;

    {$APPTYPE CONSOLE}
    {$R *.res}

    const
    {$I 'dentro.inc'}

    begin
      Writeln(SECRETO_UNO);
    end.

    ''')));
  R := A.Call('delphi_build', ['project', PF + '\Incl.dproj', 'platform', 'Win64', 'config', 'Debug'], 900);
  Check('S4 un include de DENTRO, y el {$R *.res} de siempre, compilan igual', J(R)['success'].Si, Copy(R, 1, 250));
  // lo que pidio el refactor (ronda 12)
  var BLK := LA_BASE + '\UBloque.pas';
  Escribe(BLK, Crlf('''
    unit UBloque;
    interface
    implementation

    procedure Uno;
    begin
      Writeln(1);
      Writeln(2);
    end;

    procedure Dos;
    begin
      Writeln(1);
      Writeln(2);
    end;

    end.

    '''));
  var BlkLeido := EnJson(Lista([Obj(['old', '  Writeln(1);'#10'  Writeln(2);', 'new', '  Writeln(9);', 'occurrence', 2])]));
  R := A.Call('delphi_edit', ['path', BLK, 'edits', BlkLeido]);
  Disk := TextoUtf8(BLK);
  Check('M1 un ancla de VARIAS lineas dentro de edits', Abre(R, SN_PATCH_EDITS_OK_FMT) and
    (EnDos(R, #10)[0]).Contains(' 1 ') and (Veces('Writeln(9);', Disk) = 1), Copy(R, 1, 200));
  Check('M1 ...y "occurrence" elige cual, sin contar lineas', Disk.IndexOf('Writeln(9);') > Disk.IndexOf('procedure Dos;'),
    Disk);
  var Amb := EnJson(Lista([Obj(['old', 'procedure Uno;'#10'begin', 'new', 'procedure Uno;'#10'begin'#10'  // tocado']),
    Obj(['old', '  ESTO(1);'#10'  NO EXISTE(2);', 'new', 'x'])]));
  var Antes := Crudo(BLK);
  R := A.Call('delphi_edit', ['path', BLK, 'edits', Amb]);
  Check('M1 un bloque que no existe se rechaza y se deshace todo (la primera, que SI cambiaba, tambien)',
    Abre(R, SR_PATCH_EDITS_ROLLED_FMT) and (Resultado(R) = 'NOT_FOUND') and (Crudo(BLK) = Antes), Copy(R, 1, 200));
  R := A.Call('delphi_help', []);
  // (revisor de baterias de la 1.27) 'content' a secas salia en cualquier texto: es el mapa (HELP-005) y su frase de
  // command=tool name=, con el ejemplo de "content" entre comillas
  Check('M3 el mapa dice COMO averiguar los parametros de una tool', Abre(R, SN_HELP_TASKS) and
    R.Contains('command=tool name=') and R.Contains('"content"'), Cola(R, 400));
  R := A.Call('delphi_test', ['command', 'run', 'project', 'MiTest']);
  Check('C9 un NOMBRE de proyecto se explica como tal, no como jaula', Es(R, SR_TEST_NAME_NOT_PATH_FMT) and
    R.Contains('delphi_projects'), Copy(R, 1, 250));
  // la MISMA raiz, dos puertas mas (ronda 12) S5: el guard del .rc miraba solo las lineas del fichero de arriba. Un .rc legal
  // que hace #include de otro colaba cualquier fichero - y por ahi salio el settings.ini del servidor, con el token, dentro de
  // un .res descargable.
  var ST2 := LA_BASE + '\styles2';
  CreaCarpeta(ST2);
  Escribe(ST2 + '\b.style', Crlf('object TStyleContainer'#13#10'  object TRectangle'#13#10'    StyleName = ' +
      '''x'''#13#10'  end'#13#10'end'#13#10));
  Escribe(ST2 + '\inner.txt', Crlf('ROBADO RCDATA "C:\Windows\win.ini"'#13#10));
  Escribe(ST2 + '\b.rc', Crlf('LEGIT RCDATA "b.bin.style"'#13#10'#include "inner.txt"'#13#10));
  R := A.Call('delphi_styles', ['command', 'build', 'path', ST2], 300);
  // (desde V54 de la 1.23 el .rc de delphi_styles es una LISTA: el #include lo para antes el juez de lista, STYLE-056; la
  // segunda barrera, STYLE-023, sigue detras)
  Check('S5 un #include que trae una ruta de fuera: RECHAZADO',
    (Es(R, SR_STYLES_RC_OUTSIDE_FMT) or Abre(R, SR_STYLES_RC_NO_LISTA_FMT)) and R.Contains('inner.txt'), Copy(R, 1, 300));
  Check('S5 ...y no queda .res con nada dentro', not Existe(ST2 + '\b.res'), Junta(Nombres(ST2)));
  // S6: symbols distinguia "existe fuera" de "no existe" - un mapa del disco, una llamada cada vez. Ahora el rechazo de jaula
  // es el mismo en los dos casos.
  var R1 := A.Call('delphi_symbols', ['path', 'C:\Windows\NoExisteJamas.pas']);
  var R2 := A.Call('delphi_symbols', ['path', SRC]);
  Check('S6 fuera de la jaula: el MISMO rechazo exista o no', Es(R1, SR_JAIL_FMT) and Es(R2, SR_JAIL_FMT),
    Dice([Copy(R1, 1, 90), Copy(R2, 1, 90)]));
  // el ultimo muro: borrar de verdad Cinco agentes en un dia dejaron 112 MB de copias que ninguno podia quitar, y un .res que
  // no debia existir sobrevivio a su propio borrado, dentro de la jaula y descargable. purge=true borra de verdad, y SOLO
  // dentro de la papelera.
  var PU := LA_BASE + '\purgar.txt';
  Escribe(PU, Crlf('x'));
  R := A.Call('delphi_delete', ['path', PU, 'purge', True]);
  Check('P1 purge sobre un fichero VIVO: RECHAZADO (la papelera no se salta)', Rechazado(R) and
    Es(R, SR_FILE_PURGE_ONLY_TRASH) and Existe(PU), Copy(R, 1, 200));
  R := A.Call('delphi_delete', ['path', PU]);
  var Cop := Copias(LA_BASE, 'purgar.txt', CAJON_BORRADOS);
  Check('P1 el borrado normal sigue dejando copia', Length(Cop) = 1, Copy(R, 1, 150));
  if Cop <> nil then
  begin
    R := A.Call('delphi_delete', ['path', Cop[0], 'purge', True]);
    Check('P2 purge de la copia: se va de verdad', Abre(R, SN_FILE_PURGED_FMT) and not Existe(Cop[0]), Copy(R, 1, 200));
  end;
  R := A.Call('delphi_delete', ['path', LA_BASE + '\' + PAPELERA, 'purge', True]);
  Check('P3 la papelera ENTERA no se purga de una (ahi hay copias de otros)', Rechazado(R) and Es(R, SR_FILE_PURGE_NOT_ROOT),
    Copy(R, 1, 200));
  Cierra(A);
end;

initialization
  Apunta('round11', 'round-11 battery', TRound11);

end.
