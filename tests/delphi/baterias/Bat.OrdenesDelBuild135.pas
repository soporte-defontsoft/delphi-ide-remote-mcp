unit Bat.OrdenesDelBuild135;

{ W37 del cierre de la 1.35 (MEDIDO el 19-dic-2026 con sondas inertes): un .dproj ELEGIA lo que se ejecutaba
  en el build. <JavaCCommand> en un Android64 con <AndroidServiceType> y <CustomToolCommand> con un item
  <UserTool> en un Win64 corrian su texto con la cuenta del servicio (aparecia el fichero de la sonda). Ahora la
  puerta pregunta a los targets del IDE que nombres llegan a una orden (NombresQueLleganAUnaOrden) y en que
  posicion: un PROGRAMA definido por el proyecto se niega (BUILD-093); un argumento, por la forma de lo que vale
  (BUILD-094); una orden que lleva una lista de items sin comillas (la javac del servicio Android), si la Condition
  de su target puede ser cierta en este build (BUILD-096, por EvaluaCondicion: ningun interruptor a mano). Censo:
  ninguno de los 3.329 .dproj de las raices queda negado.

    O1  <JavaCCommand> + <AndroidServiceType> en Android64: BUILD-096 que nombra <AndroidServiceType> y la sonda no
        aparece (ROJO: aparece)
    O2  <JavaCCommand> en un Win64: BUILD-093
    O3  <UserTool> + <CustomToolCommand> en un Win64: BUILD-093 y la sonda no aparece (ROJO: aparece)
    O4  ...con el grupo tras una Condition que nunca se cumple (A1 de la ronda 4): BUILD-093
    O5  <PF_AliasKey> (suelto, a keytool) con un trozo "-J...": BUILD-094, opcion
    O6  <KeyStorePass> (suelto) con "&": BUILD-094, caracter de cmd
    O7  <PF_AliasKey>$(MiAlias)</PF_AliasKey> y MiAlias con "|": BUILD-094 nombrando a MiAlias
    O8  <DebugKeyStoreFile> (entre comillas) con "%": BUILD-094, entre comillas
    O9  <PF_KeyStorePass> con un salto de linea: BUILD-094
    O10 <PF_AliasKey> dado por el <Output> de un <CallTarget>: BUILD-017 desde la 1.39 (antes, BUILD-094)
    O11 un item <JavaSourceFiles> (suelto, a javac) con "-J...": BUILD-094, opcion
    C1  control (regla 7): <PF_AliasKeyDebug> como los reales y una salida con espacios: compila
    C2  control: un <PostBuildEvent> sigue vaciado como antes: compila
    C3  control: un proyecto en una carpeta con "&" (82 reales en esta maquina): compila
    C4  control: <AndroidServiceType> en un Win64: compila (la Condition del target es falsa)
    C5  control: un FMX como lo crea delphi_create compila para Android64 (lo nego un ...Location sin mayusculas:
        el permiso ACCESS_COARSE_LOCATION, medido por test_build_carpeta_1231)
    O12 ...y en un FMX SIN .deployproj, un Deploy de Android64 (lo escribe y vuelve a pasar por la puerta): BUILD-094
    O13 <GetItPackages> en un Win64: BUILD-093. _CheckGetItPackageDependencies (3a de CoreBuild) corre GetItCmd con
        InstallPackages=$(GetItPackages) y Accept_eulas=true cuando no lanza el IDE (BDSHost vacio en los builds del
        servidor, MEDIDO con el log detallado). Para que el ROJO no instale nada, el caso redefine cWin64Platform: el
        Error de _CheckPlatformVariable (2a) corta antes de GetIt
    O14 (W44) <DCC_Define>DEBUG -Uextra</DCC_Define>: la tarea DCC lo pasa TAL CUAL a dcc (-DDEBUG -Uextra) y el blanco
        mete una opcion: BUILD-094, cruda (ROJO: compila con la unidad de la carpeta extra, que no esta en el search path)
    O15 (W44) una comilla en <DCC_UnitSearchPath>, que la tarea pasa entre las suyas: BUILD-094, citada
    O16 (W44) <GENTLB_UserSuppliedOptions>, opciones libres que OPCIONES_LIBRES (a mano) se dejaba: BUILD-093
    O17 (ronda 5) la comilla escapada %22 en <DCC_UnitSearchPath>: BUILD-094, citada (msbuild la desescapa)
    O18 (ronda 5) <DCC_LinkerExecutable> en un Android64: BUILD-093 (ROJO: dcc ejecuto el .bat de la sonda)
    O19 (ronda 5) <NDKStripToolLocation> en un Deploy de Android64: BUILD-093 (ROJO: PAClient ejecuto el .bat)
    O20 (ronda 5) <DCC_LinkerOptions> con --Map=..\..\fuera: BUILD-093 (ROJO: el mapa se escribio fuera de la jaula)
    O21 (ronda 5) <BuildDependsOn>, que elige que targets corren: BUILD-093
    O22 (ronda 6) <DCC_StackSize>, que DCC pasa sin comillas (su juez), con un blanco y --doc -NX: BUILD-094, cruda
        (ROJO: dcc escribio fuera); era una lista a mano de cuatro crudos y lo demas, "citado"
    O23 (ronda 6) <DCC_Alignment> con un valor que no es de su lista (su juez): BUILD-094
    O24 (ronda 6) <BRCC_Language> con un -i a otra carpeta: BUILD-094 (ROJO: brcc32 leyo de fuera de toda raiz)
    O25 (ronda 7) <DCC_PlatformTarget>, que elige el compilador: BUILD-093 (ROJO: un build Win64 con Android64 ejecuto el
        .bat de DCC_LinkerExecutable)
    O26 (ronda 7) <BRCC_CodePage> con -i en Android64: BUILD-094 (ROJO: BRCC32 lo pasa fuera de las plataformas de su juez)
    O25b/O26b (report de Mistral 5 Nano, 19-dic) las dos negativas dicen como deshacerlo: delphi_config remove-property
        (o set-property) con ese nombre (ROJO: "Remove it" a secas, y la 094 sin nada)
    O5b-O11b (revisor del diff de la 1.35) la salida segun de donde viene lo culpable: una propiedad del .dproj,
        set-property/remove-property con su nombre; un item (O11) o la salida de una tarea (O10), que delphi_config
        no lo cambia y por que (ROJO: mandaba a remove-property, que contesta CFG-139)
    O25c/O25d la pista de O25 SE SIGUE: el grupo sin Condition tras los Import no lo toca platform=Win64 (CFG-139), y
        remove-property sin platform ni config lo quita y compila (ROJO: CFG-139 sin salida)
    O27 una opcion libre VACIA: BUILD-093 que dice quitarla; remove-property la quita de donde este (CFG-176) y compila
        (ROJO: CFG-133 sin salida); set-property sigue negado
    C11 control (ronda 6): <DCC_LinkerOptions> en un Win64 compila (su juez: solo llega en Android/Linux/iOS/macOS)
    C12 control: valores de lista y un string sin blancos, como los escribe el IDE, compilan
    C13 control: <DCC_DebugInformation>false de un IDE antiguo (82 reales) en Release, compilando Debug: compila
    C8  control (ronda 5): salida C++ con <DCC_HppOutput> declarada, como Abbrevia y MakerAI: compila
    C9  control: ...solo en Release, compilando Debug: compila
    C10 control: un Import de la instalacion que no existe, con su Exists: compila (era BUILD-095)
    C7  control: <DCC_Description> y <DCC_UnitSearchPath> con espacios, como 1.247 y 240 reales, compilan
    C6  control: el valor de O5 sin targets de despliegue en la cadena compila: keytool no puede correr
    (O5-O11 llevan su .deployproj como lo deja el IDE: es el que importa los targets de keytool)

  De tests\python\test_ordenes_del_build_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  IMPORT_DEPLOYPROJ = '<Import Project="$(MSBuildProjectName).deployproj" ' +
      'Condition="Exists(''$(MSBuildProjectName).deployproj'')"/>';
  DEPLOYPROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'    <Import ' +
      'Condition="Exists(''$(BDS)\bin\CodeGear.Deployment.targets'')" ' +
      'Project="$(BDS)\bin\CodeGear.Deployment.targets"/>'#13#10'    <ProjectExtensions>'#13#10'        ' +
      '<ProjectFileVersion>12</ProjectFileVersion>'#13#10'    </ProjectExtensions>'#13#10'</Project>'#13#10;

type
  TOrdenesDelBuild135 = class(TPrueba)
  strict private
    procedure Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; Extra: string = ''; const Tipo: string = 'project-console'; const Dir: string = ''; const Plataforma: string = ''; Despliegue: Boolean = False);
    function Build(const P: string; const Plataforma: string = 'Win64'): string;
    function Negado(const R: string; const Mensaje: string; const Fragmento: string = ''): Boolean;
    function Compila(const R: string): Boolean;
    procedure SondaBat(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
  public
    procedure Mide; override;
  end;

{ Un proyecto de delphi_create con extra (XML) DETRAS de los Import, donde gana a lo de los targets; con despliegue, su .deployproj como lo deja el IDE: la cadena importa entonces los targets de despliegue. }
procedure TOrdenesDelBuild135.Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; Extra: string = ''; const Tipo: string = 'project-console'; const Dir: string = ''; const Plataforma: string = ''; Despliegue: Boolean = False);
var
  X: string;
begin
  var D := (if Dir <> '' then Dir else Jaula) + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', Tipo, 'name', Nombre, 'dir', D], 180);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var P := D + '\' + Nombre + '.dproj';
  if Plataforma <> '' then
    R := Llama('delphi_config', ['command', 'add-platform', 'project', P, 'platform', Plataforma], 180);
  if Despliegue then
  begin
    EscribeCrudo(D + '\' + Nombre + '.deployproj', #$EF#$BB#$BF + AUtf8(DEPLOYPROJ));
    X := TextoUtf8(P);
    if not X.Contains('.deployproj') then
      Extra := IMPORT_DEPLOYPROJ + Extra;
  end;
  if Extra <> '' then
  begin
    X := TextoUtf8(P);
    var I := X.LastIndexOf('</Project>');
    X := Copy(X, 1, I) + '    ' + Extra + #13#10 + X.Substring(I);
    EscribeCrudo(P, #$EF#$BB#$BF + AUtf8(X));
  end;
  ASale1 := D;
  ASale2 := P;
end;

function TOrdenesDelBuild135.Build(const P: string; const Plataforma: string = 'Win64'): string;
begin
  Result := Llama('delphi_build', ['project', P, 'platform', Plataforma], 600);
end;

function TOrdenesDelBuild135.Negado(const R: string; const Mensaje: string; const Fragmento: string = ''): Boolean;
begin
  Result := Abre(R, Mensaje) and ((Fragmento = '') or R.Contains(Fragmento));
end;

function TOrdenesDelBuild135.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

{ Un .bat inerte en la carpeta del proyecto que solo crea una marca vacia junto a el. }
procedure TOrdenesDelBuild135.SondaBat(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
begin
  var Bat := Jaula + '\' + Nombre + '\sonda.bat';
  var Marca := Jaula + '\' + Nombre + '\' + Format('marca_%s.txt', [Nombre.ToLower]);
  ASale1 := Bat;
  ASale2 := Marca;
  ASale3 := Format('@type nul > "%s"'#13#10, [Marca]);
end;

procedure TOrdenesDelBuild135.Mide;
begin
  Arranca([], 600);
  // lo que escribe el IDE: el .dproj importa su .deployproj, y el .deployproj los targets de despliegue (keytool...)
  var D: string;
  var P: string;
  Proyecto(D, P, 'O1', '<PropertyGroup><AndroidServiceType>local</AndroidServiceType><JavaCCommand>type nul &gt; ' +
      'sonda_o1.txt &amp; rem</JavaCCommand></PropertyGroup>', 'project-fmx', '', 'Android64');
  var R := Build(P, 'Android64');
  Check('O1 <JavaCCommand> + <AndroidServiceType> en Android64: BUILD-096 que nombra <AndroidServiceType> y la sonda no ' +
      'aparece (ROJO: aparece)', Negado(R, SR_BUILD_LISTA_SIN_COMILLAS_FMT) and R.Contains('<AndroidServiceType>') and
    not Existe(D + '\sonda_o1.txt'), Dice([Copy(R, 1, 300), Existe(D + '\sonda_o1.txt')]));
  Proyecto(D, P, 'O2', '<PropertyGroup><JavaCCommand>type nul &gt; sonda_o2.txt &amp; rem</JavaCCommand></PropertyGroup>');
  R := Build(P);
  Check('O2 <JavaCCommand> en un Win64: BUILD-093 que lo nombra', Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and
    R.Contains('<JavaCCommand>'), Copy(R, 1, 300));
  Proyecto(D, P, 'O3', '<ItemGroup><UserTool ' +
      'Include="O3.dpr"><ToolName>sonda</ToolName></UserTool></ItemGroup><PropertyGroup><CustomToolCommand>type nul ' +
      '&gt; sonda_o3.txt</CustomToolCommand></PropertyGroup>');
  R := Build(P);
  Check('O3 <UserTool> + <CustomToolCommand> en un Win64: BUILD-093 y la sonda no aparece (ROJO: aparece)',
    Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and not Existe(D + '\sonda_o3.txt'),
    Dice([Copy(R, 1, 300), Existe(D + '\sonda_o3.txt')]));
  Proyecto(D, P, 'O4', '<ItemGroup><UserTool ' +
      'Include="O4.dpr"><ToolName>sonda</ToolName></UserTool></ItemGroup><PropertyGroup ' +
      'Condition="''$(Config)''==''Nunca''"><CustomToolCommand>type nul &gt; sonda_o4.txt</CustomToolCommand></PropertyGroup>');
  R := Build(P);
  Check('O4 ...con el grupo tras una Condition que nunca se cumple: BUILD-093 (la Condition no esconde nada)',
    Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT), Copy(R, 1, 300));
  var Filas1: TArray<TArray<string>> := [
    ['O5 <PF_AliasKey> (suelto, a keytool) con un trozo "-J...": BUILD-094, opcion',
      '<PropertyGroup><PF_AliasKey>x -J-javaagent:a.jar</PF_AliasKey></PropertyGroup>', SF_BUILD_ORDEN_OPCION, 'PF_AliasKey'],
    ['O6 <KeyStorePass> (suelto) con "&": BUILD-094, caracter de cmd',
      '<PropertyGroup><KeyStorePass>a&amp;calc</KeyStorePass></PropertyGroup>', SF_BUILD_ORDEN_CARACTER_DE_CMD, 'KeyStorePass'],
    ['O7 <PF_AliasKey>$(MiAlias)</PF_AliasKey> y MiAlias con "|": BUILD-094 nombrando a MiAlias',
      '<PropertyGroup><MiAlias>x|y</MiAlias><PF_AliasKey>$(MiAlias)</PF_AliasKey></PropertyGroup>',
      SF_BUILD_ORDEN_CARACTER_DE_CMD, 'MiAlias'],
    ['O8 <DebugKeyStoreFile> (entre comillas) con "%": BUILD-094, entre comillas',
      '<PropertyGroup><DebugKeyStoreFile>a%PATH%b.keystore</DebugKeyStoreFile></PropertyGroup>', SF_BUILD_ORDEN_ENTRE_COMILLAS,
      'DebugKeyStoreFile'],
    ['O9 <PF_KeyStorePass> con un salto de linea: BUILD-094',
      '<PropertyGroup><PF_KeyStorePass>abc&#10;calc</PF_KeyStorePass></PropertyGroup>', SF_BUILD_ORDEN_CARACTER_DE_CMD,
      'PF_KeyStorePass'],
    ['O9c <AliasKey> con una coma y otro almacen detras: BUILD-094, coma (ROJO: java abria el de fuera)',
      '<PropertyGroup><AliasKey>alias1,..\..\fuera\otro.keystore</AliasKey></PropertyGroup>', SF_BUILD_ORDEN_COMA, 'AliasKey'],
    ['O9d <PF_KeyStorePass> con una coma: BUILD-094, coma (llega por KeyStorePass)',
      '<PropertyGroup><PF_KeyStorePass>una,dos</PF_KeyStorePass></PropertyGroup>', SF_BUILD_ORDEN_COMA, 'PF_KeyStorePass'],
    ['O9e <PF_KeyStore> con una coma (dos rutas en una): BUILD-094, coma (llega por KeyStoreFile)',
      '<PropertyGroup><PF_KeyStore>a.keystore,b.keystore</PF_KeyStore></PropertyGroup>', SF_BUILD_ORDEN_COMA, 'PF_KeyStore'],
    ['O11 un item <JavaSourceFiles> (suelto, a javac) con "-J...": BUILD-094, opcion',
      '<ItemGroup><JavaSourceFiles Include="-J-javaagent:a.jar"/></ItemGroup>', SF_BUILD_ORDEN_OPCION, 'JavaSourceFiles']];
  for var Fila in Filas1 do
  begin
    var Etiqueta_ := Fila[0];
    var Extra := Fila[1];
    var Fragmento := Fila[2];
    var Nombre := Fila[3];
    Proyecto(D, P, Palabras(Etiqueta_)[0], Extra, 'project-console', '', '', True);
    R := Build(P);
    Check(Etiqueta_, Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, Fragmento) and R.Contains(Format('<%s>', [Nombre])),
      Copy(R, 1, 400));
    // como se deshace, segun de donde viene (revisor del diff de la 1.35): una propiedad del .dproj, con delphi_config; un
    // item, delphi_config no lo cambia (mandaba a remove-property)
    var Salida := (if Palabras(Etiqueta_)[0] = 'O11' then SF_BUILD_DESHAZ_ES_ITEM else '');
    if Salida <> '' then
      Check(Palabras(Etiqueta_)[0] + 'b ...dice que delphi_config no lo cambia, y por que (ROJO: mandaba a ' +
          'remove-property, que contesta CFG-139)', R.Contains(TrozoDeFormato(SF_BUILD_DESHAZ_A_MANO_FMT, 0, [Nombre])) and
        R.Contains(Salida), Copy(R, 1, 700))
    else
      Check(Palabras(Etiqueta_)[0] + 'b ...dice como cambiarlo con delphi_config set-property o remove-property',
        R.Contains(TrozoDeFormato(SF_BUILD_DESHAZ_CAMBIALA_FMT, 0, [Nombre])), Copy(R, 1, 700));
  end;
  Proyecto(D, P, 'O10', '<Target Name="SondaO10"><CallTarget Targets="Build"><Output TaskParameter="TargetOutputs" ' +
      'PropertyName="PF_AliasKey"/></CallTarget></Target>', 'project-console', '', '', True);
  R := Build(P);
  Check('O10 <PF_AliasKey> dado por el <Output> de un <CallTarget>: BUILD-017, un valor puesto mientras el build corre',
    Negado(R, SR_BUILD_HAZARD_FMT) and R.Contains('a <Output> inside a <Target>'), Copy(R, 1, 400));
  Proyecto(D, P, 'O9f', '<PropertyGroup><PF_KeyStore>claves - mias\a &amp; b.keystore</PF_KeyStore></PropertyGroup>',
    'project-console', '', '', True);
  R := Build(P);
  Check('O9f (control) <PF_KeyStore> con " - " y "&", sin coma: compila', R.Contains('"success":true'), Copy(R, 1, 400));
  Proyecto(D, P, 'O12', '<PropertyGroup><PF_AliasKey>x -J-javaagent:a.jar</PF_AliasKey></PropertyGroup>', 'project-fmx', '',
    'Android64');
  R := Llama('delphi_build', ['project', P, 'platform', 'Android64', 'target', 'Deploy'], 900);
  Check('O12 ...y SIN .deployproj, un Deploy de Android64 (que lo escribe y vuelve a pasar por la puerta): BUILD-094',
    Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, SF_BUILD_ORDEN_OPCION), Copy(R, 1, 400));
  Proyecto(D, P, 'O13', '<PropertyGroup><GetItPackages>SondaInexistenteW38-1.0</GetItPackages><cWin64Platform>NuncaEsEsta</cWin64Platform></PropertyGroup>');
  R := Build(P);
  Check('O13 <GetItPackages> en un Win64: BUILD-093 que lo nombra (ROJO, sin instalar nada: el Error de la plataforma ' +
      'corta antes de GetIt)', Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and R.Contains('<GetItPackages>'),
    Copy(R, 1, 300));
  Proyecto(D, P, 'O14', '<PropertyGroup><DCC_Define>DEBUG -Uextra</DCC_Define></PropertyGroup>');
  CreaCarpeta(D + '\extra');
  EscribeDos(D + '\extra\Sonda44.pas', '''
    unit Sonda44;
    interface
    implementation
    end.

    ''');
  var Dpr := D + '\O14.dpr';
  var T := TextoUtf8(Dpr);
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(T, '{$APPTYPE CONSOLE}', '{$APPTYPE CONSOLE}'#13#10'uses Sonda44;',
    [])));
  R := Build(P);
  Check('O14 (W44) <DCC_Define>DEBUG -Uextra</DCC_Define>: BUILD-094, cruda (ROJO: compila con la opcion colada)',
    Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, SF_BUILD_ORDEN_CRUDA) and R.Contains('<DCC_Define>'), Copy(R, 1, 300));
  Proyecto(D, P, 'O15', '<PropertyGroup><DCC_UnitSearchPath>a&quot;b</DCC_UnitSearchPath></PropertyGroup>');
  R := Build(P);
  Check('O15 (W44) una comilla en <DCC_UnitSearchPath>: BUILD-094, citada',
    Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, SF_BUILD_ORDEN_CITADA) and R.Contains('<DCC_UnitSearchPath>'), Copy(R, 1, 300));
  Proyecto(D, P, 'O16', '<PropertyGroup><GENTLB_UserSuppliedOptions>-x</GENTLB_UserSuppliedOptions></PropertyGroup>');
  R := Build(P);
  Check('O16 (W44) <GENTLB_UserSuppliedOptions>: BUILD-093 (opciones libres, derivadas de los targets)',
    Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and R.Contains('<GENTLB_UserSuppliedOptions>'), Copy(R, 1, 300));
  Proyecto(D, P, 'O17', '<PropertyGroup><DCC_UnitSearchPath>a%22b</DCC_UnitSearchPath></PropertyGroup>');
  R := Build(P);
  Check('O17 (ronda 5) la comilla escapada %22 en <DCC_UnitSearchPath> (msbuild la desescapa): BUILD-094, citada',
    Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, SF_BUILD_ORDEN_CITADA) and R.Contains('<DCC_UnitSearchPath>'), Copy(R, 1, 300));
  var Bat: string;
  var Marca: string;
  var ElTexto: string;
  SondaBat(Bat, Marca, ElTexto, 'O18');
  Proyecto(D, P, 'O18', Format('<PropertyGroup><DCC_LinkerExecutable>%s</DCC_LinkerExecutable></PropertyGroup>', [Bat]),
    'project-fmx', '', 'Android64');
  EscribeDos(Bat, ElTexto);
  R := Build(P, 'Android64');
  Check('O18 (ronda 5) <DCC_LinkerExecutable>, el enlazador que lanza dcc en un Android64: BUILD-093 y la marca no ' +
      'aparece (ROJO: dcc ejecuto el .bat)', Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and
    R.Contains('<DCC_LinkerExecutable>') and not Existe(Marca), Dice([Copy(R, 1, 300), Existe(Marca)]));
  SondaBat(Bat, Marca, ElTexto, 'O19');
  Proyecto(D, P, 'O19', Format('<PropertyGroup><NDKStripToolLocation>%s</NDKStripToolLocation></PropertyGroup>', [Bat]),
    'project-fmx', '', 'Android64');
  EscribeDos(Bat, ElTexto);
  R := Llama('delphi_build', ['project', P, 'platform', 'Android64', 'target', 'Deploy'], 900);
  Check('O19 (ronda 5) <NDKStripToolLocation>, el strip de PAClient (StripExePath) en un Deploy de Android64: BUILD-093 ' +
      'y la marca no aparece (ROJO: PAClient ejecuto el .bat)', Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and
    R.Contains('<NDKStripToolLocation>') and not Existe(Marca), Dice([Copy(R, 1, 300), Existe(Marca)]));
  var Fuera := Base + '\fuera_o20';
  CreaCarpeta(Fuera);
  Proyecto(D, P, 'O20', '<PropertyGroup><DCC_LinkerOptions>--Map=..\..\fuera_o20\mapa.txt</DCC_LinkerOptions></PropertyGroup>',
    'project-fmx', '', 'Android64');
  R := Build(P, 'Android64');
  Check('O20 (ronda 5) <DCC_LinkerOptions>, opciones libres al enlazador, con un --Map relativo que sale de la jaula: ' +
      'BUILD-093 y nada escrito fuera (ROJO: el mapa aparecia fuera)', Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and
    R.Contains('<DCC_LinkerOptions>') and (Nombres(Fuera) = nil), Dice([Copy(R, 1, 300), Junta(Nombres(Fuera))]));
  Proyecto(D, P, 'O21', '<PropertyGroup><BuildDependsOn>$(BuildDependsOn);SondaO21</BuildDependsOn></PropertyGroup>');
  R := Build(P);
  Check('O21 (ronda 5) <BuildDependsOn>, que elige que targets del IDE corren: BUILD-093',
    Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and R.Contains('<BuildDependsOn>'), Copy(R, 1, 300));
  // O22-O24 (ronda 6, revisor del juez): lo que DCC y BRCC32 pasan sin comillas lo dice su juez (el TaskMetadata); la puerta
  // lo daba por citado. La inyeccion pide a dcc la documentacion XML en otra carpeta (inerte)
  var Fuera22 := Base + '\fuera_o22';
  CreaCarpeta(Fuera22);
  Proyecto(D, P, 'O22', '<PropertyGroup><DCC_StackSize>16384,1048576 --doc -NX..\..\fuera_o22</DCC_StackSize></PropertyGroup>');
  R := Build(P);
  Check('O22 (ronda 6) <DCC_StackSize> (string que la tarea pasa TAL CUAL) con un blanco y otra opcion: BUILD-094, ' +
      'cruda, y nada escrito fuera (ROJO: dcc escribio la documentacion fuera)',
    Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, SF_BUILD_ORDEN_CRUDA) and R.Contains('<DCC_StackSize>') and
    (Nombres(Fuera22) = nil), Dice([Copy(R, 1, 300), Junta(Nombres(Fuera22))]));
  // (un valor que no empieza por '-': el de la lista lo juzga EL de la lista; con '-' lo para antes la posicion cruda, que
  // pide lo de suelta desde la ronda 7, O23b)
  Proyecto(D, P, 'O23', '<PropertyGroup><DCC_Alignment>..\x</DCC_Alignment></PropertyGroup>');
  R := Build(P);
  Check('O23 (ronda 6) <DCC_Alignment> (lista de valores) con uno que no es suyo ni un nombre suelto: BUILD-094, fuera ' +
      'de su lista', Abre(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT) and R.Contains('<DCC_Alignment>') and
    R.Contains(TrozoDeFormato(SF_BUILD_ORDEN_FUERA_DE_SU_LISTA_FMT, 0)), Copy(R, 1, 300));
  Proyecto(D, P, 'O23b', '<PropertyGroup><DCC_Alignment>-NX..\x</DCC_Alignment></PropertyGroup>');
  R := Build(P);
  Check('O23b (ronda 7) ...y uno que empieza por "-": BUILD-094, una opcion (la cruda pide lo de suelta)',
    Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, SF_BUILD_ORDEN_OPCION) and R.Contains('<DCC_Alignment>'), Copy(R, 1, 300));
  Proyecto(D, P, 'O24', '<PropertyGroup><BRCC_Language>0x0409 -i..\..</BRCC_Language></PropertyGroup>');
  R := Build(P);
  Check('O24 (ronda 6) <BRCC_Language> (brcc32 -l, sin comillas) con un -i a otra carpeta: BUILD-094, cruda (ROJO: ' +
      'brcc32 leyo de fuera de toda raiz)', Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, SF_BUILD_ORDEN_CRUDA) and
    R.Contains('<BRCC_Language>'), Copy(R, 1, 300));
  // O25/O26 (ronda 7, revisor del diff, MEDIDOS): el salto por plataforma del juez lo esquivaba el proyecto
  Proyecto(D, P, 'O25', '<PropertyGroup><DCC_PlatformTarget>Win32</DCC_PlatformTarget></PropertyGroup>');
  R := Build(P);
  Check('O25 (ronda 7) <DCC_PlatformTarget>, que elige el COMPILADOR (con Android64 en un build Win64 corrio dccaarm64 ' +
      'y su --linker: ejecuto el .bat del agente): BUILD-093 (ROJO: corria dcc32)',
    Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and R.Contains('<DCC_PlatformTarget>'), Copy(R, 1, 300));
  // el report de Mistral 5 Nano Preview (dirigido de la 1.35, 19-dic): la negativa decia "Remove it" sin el como
  Check('O25b ...y dice como deshacerlo: delphi_config remove-property con ESE nombre (ROJO: solo "Remove it")',
    R.Contains(TrozoDeFormato(SF_BUILD_DESHAZ_QUITALA_FMT, 0, ['DCC_PlatformTarget'])), Copy(R, 1, 500));
  // ...y la pista SE SIGUE en este mismo proyecto, que la pone en un grupo SIN Condition detras de los Import (revisor del
  // diff de la 1.35: remove-property no llegaba a el, CFG-139 "a group with no condition")
  R := Llama('delphi_config', ['command', 'remove-property', 'project', P, 'name', 'DCC_PlatformTarget', 'platform', 'Win64'],
    120);
  Check('O25c remove-property con platform=Win64 no toca un grupo de todas las plataformas: nada que quitar',
    Abre(R, SN_CFG_PROPERTY_NO_ESTABA_FMT) and TextoUtf8(P).Contains('DCC_PlatformTarget'), Copy(R, 1, 300));
  R := Llama('delphi_config', ['command', 'remove-property', 'project', P, 'name', 'DCC_PlatformTarget'], 120);
  var Rb := Build(P);
  Check('O25d ...sin platform ni config la quita tambien de ese grupo, y compila (ROJO: CFG-139 y BUILD-093 otra vez)',
    Abre(R, SN_CFG_PROPERTY_QUITADA_FMT) and R.Contains(TrozoDeFormato(SF_CFG_QUITADA_DONDE_NINGUN_BUILD_FMT, 0)) and
    not TextoUtf8(P).Contains('DCC_PlatformTarget') and Compila(Rb), Dice([Copy(R, 1, 400), Copy(Rb, 1, 300)]));
  // O27: una opcion LIBRE vacia: BUILD-017 no la niega (solo las que tienen texto), BUILD-093 si; y remove-property contestaba
  // CFG-133 tambien al quitarla: sin salida (revisor del diff de la 1.35, medido)
  Proyecto(D, P, 'O27', '<PropertyGroup><DCC_AdditionalSwitches></DCC_AdditionalSwitches></PropertyGroup>');
  R := Build(P);
  Check('O27 <DCC_AdditionalSwitches> vacia: BUILD-093 que dice quitarla con remove-property',
    Negado(R, SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT) and
    R.Contains(TrozoDeFormato(SF_BUILD_DESHAZ_QUITALA_FMT, 0, ['DCC_AdditionalSwitches'])), Copy(R, 1, 500));
  R := Llama('delphi_config', ['command', 'remove-property', 'project', P, 'name', 'DCC_AdditionalSwitches', 'platform',
    'Win64'], 120);
  Rb := Build(P);
  Check('O27b ...remove-property la quita de donde este y compila (ROJO: CFG-133, sin salida)',
    Abre(R, SN_CFG_TEXTO_LIBRE_QUITADO_FMT) and not TextoUtf8(P).Contains('DCC_AdditionalSwitches') and Compila(Rb),
    Dice([Copy(R, 1, 400), Copy(Rb, 1, 300)]));
  R := Llama('delphi_config', ['command', 'set-property', 'project', P, 'name', 'DCC_AdditionalSwitches', 'value', '-$O-'],
    120);
  Check('O27c ...y set-property de una opcion libre sigue negado (CFG-133): se quita, no se pone',
    Abre(R, SR_CFG_NAME_ES_TEXTO_LIBRE_FMT) and not TextoUtf8(P).Contains('DCC_AdditionalSwitches'), Copy(R, 1, 300));
  Proyecto(D, P, 'O26', '<PropertyGroup><BRCC_CodePage>65001 -i..\..</BRCC_CodePage></PropertyGroup>', 'project-fmx', '',
    'Android64');
  R := Build(P, 'Android64');
  Check('O26 (ronda 7) <BRCC_CodePage> con un -i en un build Android64: la tarea BRCC32 lo pasa tambien fuera de las ' +
      'plataformas de su juez: BUILD-094, cruda (ROJO: el secreto de fuera en el .res)',
    Negado(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT, SF_BUILD_ORDEN_CRUDA) and R.Contains('<BRCC_CodePage>'), Copy(R, 1, 300));
  Check('O26b ...y dice como deshacerlo: set-property o remove-property con ESE nombre (ROJO: no decia el como)',
    R.Contains(TrozoDeFormato(SF_BUILD_DESHAZ_CAMBIALA_FMT, 0, ['BRCC_CodePage'])), Copy(R, 1, 600));
  Proyecto(D, P, 'C11', '<PropertyGroup><DCC_LinkerOptions>--version-script=goExports.vsr</DCC_LinkerOptions></PropertyGroup>');
  R := Build(P);
  Check('C11 control (ronda 6): <DCC_LinkerOptions> en un Win64 compila: su juez dice que solo llega al enlazador de ' +
      'Android, Linux, iOS y macOS (los 4 de pruebas de Skia4Delphi; en Android64 lo niega O20)', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C12', '<PropertyGroup><DCC_Alignment>4</DCC_Alignment><DCC_Inlining>auto</DCC_Inlining><DCC_StackSize>16384,1048576</DCC_StackSize></PropertyGroup>');
  R := Build(P);
  Check('C12 control: valores de su lista y un string sin blancos, como los escribe el IDE, compilan', Compila(R),
    Copy(R, 1, 300));
  Proyecto(D, P, 'C13', '<PropertyGroup ' +
      'Condition="''$(Config)''==''Release''"><DCC_DebugInformation>false</DCC_DebugInformation></PropertyGroup>');
  R := Build(P);
  Check('C13 control: <DCC_DebugInformation>false</DCC_DebugInformation> de un IDE antiguo (82 proyectos reales; no es ' +
      'de su lista y la tarea lo pasa solo, como un fichero: un nombre suelto vale, la puerta no mira su Condition) en ' +
      'un grupo de Release, compilando Debug: compila', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C8', '<PropertyGroup><DCC_CBuilderOutput>All</DCC_CBuilderOutput><DCC_HppOutput>.\hpp</DCC_HppOutput></PropertyGroup>');
  R := Build(P);
  Check('C8 control (ronda 5): salida C++ con <DCC_HppOutput> declarada (Abbrevia y MakerAI, 11 reales): compila ' +
      '(BUILD-097 sobre <DelphiCompile>: "''$(DCC_HppOutput)''==''''" no se sabia)', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C9', '<PropertyGroup ' +
      'Condition="''$(Config)''==''Release''"><DCC_CBuilderOutput>All</DCC_CBuilderOutput><DCC_HppOutput>.\hpp</DCC_HppOutput></PropertyGroup>');
  R := Build(P);
  Check('C9 control: ...la misma solo en Release, compilando Debug (la suple el build): compila', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C10', '<Import Project="$(BDS)\bin\CodeGear.NoExisteSonda.targets" ' +
      'Condition="Exists(''$(BDS)\bin\CodeGear.NoExisteSonda.targets'')"/>');
  R := Build(P);
  Check('C10 control: un Import de la instalacion que no existe, con su Exists, compila (msbuild lo salta; era BUILD-095)',
    Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C7', '<PropertyGroup><DCC_Description>Mi Paquete Sonda</DCC_Description><DCC_UnitSearchPath>dir con ' +
      'espacio;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>');
  CreaCarpeta(D + '\dir con espacio');
  R := Build(P);
  Check('C7 control: <DCC_Description> y <DCC_UnitSearchPath> con espacios compilan', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C6', '<PropertyGroup><PF_AliasKey>x -J-javaagent:a.jar</PF_AliasKey></PropertyGroup>');
  R := Build(P);
  Check('C6 control: el valor de O5 en un proyecto SIN targets de despliegue compila (keytool no esta en su cadena: el ' +
      'juez es lo que importa)', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C1', '<PropertyGroup><PF_AliasKeyDebug>mialias</PF_AliasKeyDebug><DCC_ExeOutput>.\Mi ' +
      'Salida\$(Platform)\$(Config)</DCC_ExeOutput></PropertyGroup>');
  R := Build(P);
  Check('C1 control: <PF_AliasKeyDebug> como los reales y una salida con espacios: compila', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C2', '<PropertyGroup><PostBuildEvent>echo hola&gt; corrio.txt</PostBuildEvent></PropertyGroup>');
  R := Build(P);
  Check('C2 control: un <PostBuildEvent> sigue vaciado como antes: compila, y no corrio', Compila(R) and
    (Ficheros(Jaula, 'corrio.txt', True) = nil), Copy(R, 1, 300));
  var Rd := Jaula + '\R&D';
  CreaCarpeta(Rd);
  Proyecto(D, P, 'C3', '', 'project-console', Rd);
  R := Build(P);
  Check('C3 control: un proyecto en una carpeta con "&" (82 reales en esta maquina): compila', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C4', '<PropertyGroup><AndroidServiceType>local</AndroidServiceType></PropertyGroup>');
  R := Build(P);
  Check('C4 control: <AndroidServiceType> en un Win64: compila (la Condition del target es falsa)', Compila(R),
    Copy(R, 1, 300));
  Proyecto(D, P, 'C5', '', 'project-fmx', '', 'Android64');
  R := Build(P, 'Android64');
  Check('C5 control: un FMX como lo crea delphi_create compila para Android64', Compila(R), Copy(R, 1, 300));
end;

initialization
  Apunta('ordenes_del_build_135', '1.35 (W37): lo que el proyecto escribe no elige que se ejecuta en el build',
    TOrdenesDelBuild135);

end.
