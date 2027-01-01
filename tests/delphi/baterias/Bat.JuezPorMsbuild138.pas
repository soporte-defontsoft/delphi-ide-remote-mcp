unit Bat.JuezPorMsbuild138;

{ 1.38: el juez de un rename compila por EL lanzador de msbuild (RunMsBuild, el de delphi_build), y lo que la puerta
  del build no veia.

  David, 25-dic-2026: "tendrias que revisar que hacer un MS Build este unificado en un sitio del proyecto y lo usen
  todas las herramientas que lo necesiten, porque no vamos a estar manteniendo 2 o 3 compiladores distintos". Del 24 al
  25-dic el juez lanzaba dcc por su cuenta, con la linea que el servidor compone para el motor: no compilaba lo que
  compila delphi_build (revisores rev5 y rev7 de la 1.38, cada caso medido). Desde entonces es UN build, aparte: lo que
  escribe va a la casa del servidor.

    U1 un search path largo (24 carpetas): el compilador juzga. ROJO antes: "CreateProcess failed (206)" - las carpetas
       iban cuatro veces en la linea de dcc -, y delphi_build lo compilaba
    U2 una opcion del proyecto que la linea del motor no lleva (DCC_WriteableConstants): juzga. ROJO antes: RENAME-045
       "the project did not build as it is" (E2064) de un proyecto que compila
    U3 un recurso del proyecto (un RcItem, con su directiva de recursos *.dres) sin ningun build previo: juzga. ROJO
       antes: E1026, el .dres lo genera msbuild
    U4 un primer MainSource bajo una Condition falsa, de FUERA de las raices: se compila el de SU build y de lo de
       fuera no sale nada. ROJO antes: lo compilaba dcc y RENAME-045 citaba su contenido
    U5 un preview no deja nada en la carpeta del proyecto, ni una carpeta vacia (lo que escribe msbuild va a la casa del
       servidor); con su carpeta de .dcu declarada, como todo proyecto del IDE. (Miraba solo los ficheros, de un proyecto
       que no la declara, y no podia ver lo que cuenta test_compilacion_aparte_138 T1)
    J1 la directiva de la extension del binario con una ruta dentro: BUILD-100 en delphi_build y en el rename, y nada
       fuera. ROJO antes: el binario salia fuera de las raices (por delphi_build, tambien con la 1.37.0)
    J2 un include de FUERA escrito en una LISTA de directivas (un interruptor corto, una coma y la I): BUILD-028 en el
       build y LSP-065 en completion. ROJO antes: el lector de directivas no la veia y dcc lo incluia
    J3 (guarda) una lista de interruptores sin fichero y una extension llana compilan, y el compilador juzga
    J4 un espacio de nombres del .dproj con una ruta que desde el PROYECTO queda dentro y desde la carpeta de los .dcu, o
       desde una del search path, sale: BUILD-102. ROJO (tambien la 1.37.0): dejaba un .dcu fuera de las raices, y citaba en
       su error un fichero de alli

  De tests\python\test_juez_por_msbuild_138.py. }

interface

implementation

uses
  Bat.BancoRename.Proyectos, System.IOUtils, System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PROG = '''
    program %s;
    {$APPTYPE CONSOLE}
    uses
      %s;
    begin
    %s
    end.

    ''';
  UNI = '''
    unit %s;
    interface
    %s
    implementation
    %s
    end.

    ''';

type
  TJuezPorMsbuild138 = class(TPrueba)
  strict private
    B, Dp, Fuera, Victima: string;
    procedure Caso(const Nombre: string; const Mas: TArray<TArray<string>> = nil; const Dpr: string = '';
      const Busca: TArray<string> = nil);
    procedure Cambia(const Viejo, Nuevo: string);
    function Renombra: string;
    function Juzgo(const R: string): Boolean;
    function Compila: string;
    function Compilado(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

{ El caso Nombre: App/P.dpr con UA (y lo de Mas) y su .dproj; deja su carpeta en B y el .dproj en Dp. }
procedure TJuezPorMsbuild138.Caso(const Nombre: string; const Mas: TArray<TArray<string>>; const Dpr: string; const Busca: TArray<string>);
begin
  B := Jaula + '\' + Nombre;
  Dp := B + '\App\P.dproj';
  Esc(B + '\App\P.dpr', UnoUOtro(Dpr, Format(PROG, ['P', 'UA in ''UA.pas''', '  Writeln(Suma(1, 2));'])));
  Esc(B + '\App\UA.pas', Format(UNI, ['UA', 'function Suma(A, B: Integer): Integer;',
    'function Suma(A, B: Integer): Integer;'#10'begin'#10'  Result := A + B;'#10'end;']));
  for var F in Mas do
    Esc(B + '\' + F[0].Replace('/', '\'), F[1]);
  EscribeElDproj(B, 'App/P.dpr', Busca);
end;

procedure TJuezPorMsbuild138.Cambia(const Viejo, Nuevo: string);
begin
  var X := Crudo(Dp);
  Exige(X.Contains(Viejo), Viejo);
  EscribeCrudo(Dp, StringReplace(X, Viejo, Nuevo, []));
end;

function TJuezPorMsbuild138.Renombra: string;
begin
  Result := Llama('delphi_rename_symbol', Con(DondeEsta(B, 'App/UA.pas', 'function Suma', 'Suma'), ['newname', 'Total', 'mode', 'preview']),
    200);
end;

{ El compilador juzgo el rename: aplicable, y ni RENAME-045 ni compilerChecked=false. }
function TJuezPorMsbuild138.Juzgo(const R: string): Boolean;
begin
  Result := TJson.De(R)['applicable'].Si and not TJson.De(R)['compilerChecked'].No and not Es(R, SN_RENAME_SIN_COMPILAR_FMT);
end;

function TJuezPorMsbuild138.Compila: string;
begin
  Result := Llama('delphi_build', ['project', Dp, 'platform', 'Win64'], 200);
end;

function TJuezPorMsbuild138.Compilado(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

procedure TJuezPorMsbuild138.Mide;
begin
  Fuera := Base + '\fuera';
  // (corto: dcc corta en 260 la ruta entera del binario, y con ella mas larga no escribe)
  Victima := Base + '\v';
  var Casa := Base + '\casa';
  for var D in [Fuera, Victima, Casa] do
    CreaCarpeta(D);
  Arranca(['LOCALAPPDATA=' + Casa, 'DELPHI_MCP_LIBRARY_ZONE=0'], 240, '', '', 'juez-msbuild');
  // U1: un search path largo
  var Carpetas := CadaNumero(0, 23, function(K: Integer): string
    begin
      Result := Format('..\lib\una_carpeta_de_componentes_con_nombre_largo_%.3d\Source', [K]);
    end);
  Caso('largo', nil, '', Carpetas);
  for var C in Carpetas do
    CreaCarpeta(TPath.GetFullPath(B + '\App\' + C));
  var R := Renombra;
  var Rb := Compila;
  Check('U1 un search path de 24 carpetas: el compilador juzga el rename, y delphi_build lo compila', Juzgo(R) and Compilado(Rb),
    Dice([Copy(R, 1, 500), Copy(Rb, 1, 200)]));
  // U2: una opcion del proyecto, y U5: nada en su carpeta
  Caso('opcion', [['App/UX.pas', Format(UNI, ['UX', 'procedure Nada;',
    'const'#10'  Veces: Integer = 0;'#10'procedure Nada;'#10'begin'#10'  Veces := Veces + 1;'#10'end;'])]],
    Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UX in ''UX.pas''', '  Writeln(Suma(1, 2));']));
  Cambia('        <DCC_Define>', '        <DCC_WriteableConstants>true</DCC_WriteableConstants>'#13#10 +
    '        <DCC_DcuOutput>.\$(Platform)\$(Config)</DCC_DcuOutput>'#13#10'        <DCC_Define>');
  var Antes := Foto(B) + Debajo(B) + Debajo(B, True);
  R := Renombra;
  var Despues := Foto(B) + Debajo(B) + Debajo(B, True);
  Rb := Compila;
  Check('U2 una opcion del .dproj (DCC_WriteableConstants): el compilador juzga, y delphi_build lo compila', Juzgo(R) and Compilado(Rb),
    Dice([Copy(R, 1, 600), Copy(Rb, 1, 200)]));
  Check('U5 un preview no deja nada en la carpeta del proyecto, ni una carpeta', Iguales(Despues, Antes),
    Junta(Copy(Menos(Despues, Antes) + Menos(Antes, Despues), 0, 6)));
  // U3: un recurso que genera msbuild
  Caso('recurso', [['App/dato.txt', 'un dato'#10]], 'program P;'#10'{$APPTYPE CONSOLE}'#10'{$R *.dres}'#10'uses'#10'  UA in ''UA.pas'';'#10 +
    'begin'#10'  Writeln(Suma(1, 2));'#10'end.'#10);
  Cambia('        <BuildConfiguration Include="Base">', '        <RcItem Include="dato.txt">'#13#10'            <ResourceType>RCDATA' +
    '</ResourceType>'#13#10'            <ResourceId>DATO</ResourceId>'#13#10'        </RcItem>'#13#10 +
    '        <BuildConfiguration Include="Base">');
  R := Renombra;
  Check('U3 un recurso del proyecto (RcItem), sin ningun build previo: el compilador juzga', Juzgo(R), Copy(R, 1, 600));
  // U4: el primer MainSource no es el de su build
  Caso('principal');
  Esc(Fuera + '\Secreto.dpr', 'program Secreto;'#10'begin'#10'  CLAVE_SECRETA_48151623 := 1;'#10'end.'#10);
  Cambia('    <PropertyGroup>'#13#10'        <ProjectGuid>', '    <PropertyGroup Condition="''$(Platform)''==''OSX64''">'#13#10 +
    '        <MainSource>' + ExtractRelativePath(B + '\App\', Fuera + '\Secreto.dpr') + '</MainSource>'#13#10'    </PropertyGroup>'#13#10 +
    '    <PropertyGroup>'#13#10'        <ProjectGuid>');
  R := Renombra;
  Check('U4 un primer MainSource de fuera bajo una Condition falsa: se compila el de su build, y de lo de fuera no sale nada',
    Juzgo(R) and not R.Contains('CLAVE_SECRETA') and not R.Contains('Secreto.dpr'), Copy(R, 1, 700));
  // J1: la extension del binario con una ruta dentro (sube hasta la raiz de la unidad - subir de mas no hace nada - y baja a la
  // carpeta de fuera)
  var Sube: string := 'x';
  for var I := 1 to 13 do
    Sube := Sube + '\..';
  Sube := Sube + (Victima + '\p.bin').Substring(2);
  Caso('e', nil, 'program P;'#10'{$APPTYPE CONSOLE}'#10'{$E ''' + Sube + '''}'#10'uses'#10'  UA in ''UA.pas'';'#10'begin'#10 +
    '  Writeln(Suma(1, 2));'#10'end.'#10);
  Rb := Compila;
  R := Renombra;
  Check('J1 la extension del binario con una ruta dentro: delphi_build lo niega (BUILD-100)', Rechazado(Rb) and
    Es(Rb, SR_BUILD_EXTENSION_CON_RUTA_FMT), Copy(Rb, 1, 300));
  Check('J1 ...el rename lo dice (RENAME-045, con BUILD-100) y sigue como sin compilador', TJson.De(R)['compilerChecked'].No and
    Es(R, SN_RENAME_SIN_COMPILAR_FMT) and Es(R, SR_BUILD_EXTENSION_CON_RUTA_FMT), Copy(R, 1, 500));
  Check('J1 ...y nada sale fuera de las raices', Nombres(Victima) = nil, Junta(Nombres(Victima)));
  // J2: un include de fuera en una lista de directivas
  var Inc_ := Fuera + '\secreto.inc';
  Esc(Inc_, '  CLAVE_DE_FUERA = ''valor de include que no deberia salir'';'#10);
  Caso('lista', [['App/UInc.pas', 'unit UInc;'#10'interface'#10'const'#10'  {$Q-,I ' + Inc_ + '}'#10'implementation'#10'end.'#10],
    ['App/UUsaInc.pas', 'unit UUsaInc;'#10'interface'#10'uses UInc;'#10'procedure Pon;'#10'implementation'#10'procedure Pon;'#10'begin'#10 +
    '  Writeln(CLA);'#10'end;'#10'end.'#10]], Format(PROG, ['P', 'UInc in ''UInc.pas'','#10'  UA in ''UA.pas'','#10 +
    '  UUsaInc in ''UUsaInc.pas''', '  Writeln(Suma(1, 2));']));
  Rb := Compila;
  Check('J2 un include de fuera en una lista de directivas: delphi_build lo niega (BUILD-028)', Rechazado(Rb) and
    Es(Rb, SR_BUILD_INCLUDE_OUTSIDE_FMT), Copy(Rb, 1, 300));
  var Rc := '';
  var T0 := Segundos;
  while Segundos - T0 < 45 do
  begin
    Rc := Llama('delphi_completion', ['path', B + '\App\UUsaInc.pas', 'line', 7, 'character', 13], 40);
    if not Es(Rc, SR_LSP_WARMING) then
      Break;
    Sleep(2000);
  end;
  Check('J2 ...y delphi_completion tambien (LSP-065): ni su nombre ni su valor', Es(Rc, SR_LSP_INCLUDE_FUERA_FMT) and
    not Rc.Contains('CLAVE_DE_FUERA') and not Rc.Contains('no deberia salir'), Copy(Rc, 1, 300));
  // J3: lo que sigue compilando
  Caso('guarda', nil, 'program P;'#10'{$APPTYPE CONSOLE}'#10'{$Q-,R+,B-}'#10'{$E exe}'#10'uses'#10'  UA in ''UA.pas'';'#10'begin'#10 +
    '  Writeln(Suma(1, 2));'#10'end.'#10);
  Rb := Compila;
  R := Renombra;
  Check('J3 (guarda) una lista de interruptores sin fichero y una extension llana: compila, y el compilador juzga', Compilado(Rb) and
    Juzgo(R), Dice([Copy(Rb, 1, 300), Copy(R, 1, 300)]));
  // J4: los espacios de nombres. La raiz, de carpeta de los .dcu y de search path: desde ella ..\v\Pre sale
  Esc(Fuera + '\Pre.UOculta.pas', 'CLAVE_SECRETA_48151623 = esto no es una unidad;'#10);
  Sube := '..\..';
  Caso('a4');
  Cambia('        <DCC_Define>', '        <DCC_DcuOutput>' + Sube + '</DCC_DcuOutput>'#13#10'        <DCC_DefaultNamespace>..\v\Pre' +
    '</DCC_DefaultNamespace>'#13#10'        <DCC_Define>');
  Rb := Compila;
  Check('J4 DCC_DefaultNamespace con una ruta: BUILD-102, y fuera no aparece ningun .dcu', Rechazado(Rb) and
    Es(Rb, SR_BUILD_ESPACIO_DE_NOMBRES_FMT) and (Nombres(Victima) = nil), Dice([Junta(Nombres(Victima)), Copy(Rb, 1, 300)]));
  Caso('b4', nil, Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UOculta', '  Writeln(Suma(1, 2));']), [Sube]);
  Cambia('        <DCC_Define>', '        <DCC_Namespace>System;..\fuera\Pre;$(DCC_Namespace)</DCC_Namespace>'#13#10'        <DCC_Define>');
  Rb := Compila;
  Check('J4 DCC_Namespace con una ruta: BUILD-102, y de lo de fuera no sale nada', Rechazado(Rb) and
    Es(Rb, SR_BUILD_ESPACIO_DE_NOMBRES_FMT) and not Rb.Contains('CLAVE_SECRETA'), Copy(Rb, 1, 400));
end;

initialization
  Apunta('juez_por_msbuild_138', '1.38: el juez de un rename por msbuild, y lo que la puerta del build no veia',
    TJuezPorMsbuild138);

end.
