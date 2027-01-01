unit Bat.Auditoria1201;

{ 1.20.1 - dos huecos de la auditoria de Hermes (D4 y D8), medidos el
  17-oct-2026 en el sandbox.

  D4: delphi_config set-output solo reescribia la PRIMERA <DCC_ExeOutput> del
  .dproj. Un proyecto que fija su propia carpeta en la config Debug (de los 296
  .dproj de los Samples de la 37.0, 192 la fijan y 5 en mas de un grupo) se quedaba
  con ella: el build de Debug salia en SalidaDebug mientras la respuesta decia
  Compiled. Ahora cada grupo que la fija se reescribe, la respuesta dice que
  tenia cada uno, y si la base no la lleva se le escribe.

  D8: adduses metia una unidad de biblioteca en el .dpr (System.JSON) y nada la
  sacaba: removeuses contestaba USES-014 y remitia a remove-unit, que pide un
  .pas (GUARD-021). Ahora removeuses en un .dpr quita unidades de BIBLIOTECA, el
  espejo de adduses; una del proyecto (su .pas en el arbol, o una entrada con
  su in '...' aunque el .pas viva fuera) sigue yendo por remove-unit (USES-025,
  nada escrito).

  De tests\python\test_auditoria_1201.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  COMPILED = '.\Compiled\$(Platform)\$(Config)';
  SALIDA_DEBUG = '.\SalidaDebug\$(Platform)';
  GRUPO_A_MANO = '    <PropertyGroup Condition="''$(Base_Linux64)'' != ''''">'#13#10'        ' +
      '<DCC_UnitSearchPath>uno;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#13#10'    </PropertyGroup>'#13#10;
  DOS_SDK = '    <PropertyGroup Condition="''$(Base_Linux64)''!=''''">'#13#10'        ' +
      '<PlatformSDK>viejo1.sdk</PlatformSDK>'#13#10'        <PlatformSDK>viejo2.sdk</PlatformSDK>'#13#10'    ' +
      '</PropertyGroup>'#13#10;

type
  TAuditoria1201 = class(TPrueba)
  strict private
    function ClaveDebug(const X: string): string;
    function GrupoDebug(const X: string): string;
    function Proyecto(const Nombre: string): string;
    procedure Reescribe(out ASale1: string; out ASale2: string; const Dproj: string; const Cambio: TFunc<string, string>);
    function ConGrupoDebug(const X: string): string;
    function SetOutput(const Dproj: string; const Dir: string = 'Compiled'): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TAuditoria1201.SitioDelExe: string;
begin
  Result := '';
end;

{ La clave (Cfg_N) con la que el .dproj nombra Debug (mc.clave_de_config). }
function TAuditoria1201.ClaveDebug(const X: string): string;
begin
  Result := ClaveDeConfig(X, 'Debug');
end;

function TAuditoria1201.GrupoDebug(const X: string): string;
begin
  Result := Format('    <PropertyGroup Condition="''$(%s)''!=''''">'#13#10, [ClaveDebug(X)]) + '        <DCC_ExeOutput>' +
    SALIDA_DEBUG + '</DCC_ExeOutput>'#13#10'    </PropertyGroup>'#13#10;
end;

function TAuditoria1201.Proyecto(const Nombre: string): string;
begin
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', Base + '\' + Nombre]);
  Check(Format('%s creado', [Nombre]), Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Result := Base + '\' + Nombre + '\' + Nombre + '.dproj';
end;

procedure TAuditoria1201.Reescribe(out ASale1: string; out ASale2: string; const Dproj: string; const Cambio: TFunc<string,
  string>);
begin
  var B := Crudo(Dproj);
  var Bom := B.StartsWith('ï»¿');
  var X := SinMarca(DeUtf8(B));
  var Y := Cambio(X);
  EscribeCrudo(Dproj, IfThen(Bom, 'ï»¿', '') + AUtf8(Y));
  ASale1 := X;
  ASale2 := Y;
end;

function TAuditoria1201.ConGrupoDebug(const X: string): string;
begin
  Result := StringReplace(X, '    <ItemGroup>', GrupoDebug(X) + '    <ItemGroup>', []);
end;

function TAuditoria1201.SetOutput(const Dproj: string; const Dir: string = 'Compiled'): string;
begin
  Result := Llama('delphi_config', ['project', Dproj, 'command', 'set-output', 'output', Dir]);
end;

procedure TAuditoria1201.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var Exes := '(?is)' + '<DCC_ExeOutput\s*>(.*?)</DCC_ExeOutput\s*>';
  var GrupoBase := '(?s)' + '<PropertyGroup Condition="\''\$\(Base\)\''!=\''\''">(.*?)</PropertyGroup>';
  // D4 a. la config Debug fija su propia carpeta
  var P1 := Proyecto('SalD4');
  var Antes: string;
  var Despues: string;
  Reescribe(Antes, Despues, P1, function(X: string): string
begin
  Result := ConGrupoDebug(X);
end);
  Check('D4a el .dproj lleva DOS <DCC_ExeOutput> (sin esto la roja no mide el hueco)', Length(Todas(Despues, Exes)) = 2,
    Junta(Todas(Despues, Exes)));
  var R := SetOutput(P1);
  Check('D4a set-output contesta CFG-081', Abre(R, SN_CFG_SALIDA_BINARIOS_FIJADA_AHORA_FMT), Copy(R, 1, 300));
  var X := TalCual(P1);
  Check('D4a TODAS las <DCC_ExeOutput> dicen Compiled, la de Debug tambien', Iguales(Todas(X, Exes), [COMPILED, COMPILED]),
    Junta(Todas(X, Exes)));
  Check('D4a la respuesta dice lo que tenia la de Debug y su grupo', R.Contains(SALIDA_DEBUG) and
    R.Contains(Format('''$(%s)''!=''''', [ClaveDebug(Antes)])), Copy(R, 1, 500));
  var Err: string;
  var Ok := Construye(Srv, P1, Err);
  Check('D4a el build de Debug compila', Ok, Err);
  var Dir1 := ExtractFileDir(P1);
  Check('D4a ...y el binario sale en Compiled\Win64\Debug, no en SalidaDebug',
    TFile.Exists(Dir1 + '\Compiled\Win64\Debug\SalD4.exe') and not Existe(Dir1 + '\SalidaDebug'), Junta(Nombres(Dir1)));
  // D4 b. la base no la lleva: solo la config Debug
  var P2 := Proyecto('SalD4Base');
  var Sale1, Sale2: string;
  Reescribe(Sale1, Sale2, P2, function(X: string): string
begin
  Result := TRegEx.Replace(ConGrupoDebug(X).Replace(GrupoDebug(X), '@@'),
    '\s*<DCC_(Exe|Dcu)Output>[^<]*</DCC_(Exe|Dcu)Output>', '', [roIgnoreCase]).Replace('@@', GrupoDebug(X));
end);
  var X0 := TalCual(P2);
  Check('D4b la unica <DCC_ExeOutput> es la de Debug, y no hay <DCC_DcuOutput>', Iguales(Todas(X0, Exes), [SALIDA_DEBUG]) and
    not X0.Contains('DCC_DcuOutput'), Junta(Todas(X0, Exes)));
  R := SetOutput(P2);
  X := TalCual(P2);
  var LaBase := TRegEx.Match(X, GrupoBase);
  var Cuerpo: string;
  if LaBase.Success then
    Cuerpo := LaBase.Groups[1].Value
  else
    Cuerpo := '';
  // (1.22.1) una propiedad nueva entra al FINAL de su grupo, como la pone el IDE: set-output crea la Dcu y luego la Exe, el
  // orden de la plantilla del IDE
  Check('D4b la base las recibe al final de su grupo, la Dcu y detras la Exe (como el IDE)',
    TRegEx.Match(Cuerpo, '<DCC_DcuOutput>[^<]*</DCC_DcuOutput>\s*<DCC_ExeOutput>' + TRegEx.Escape(COMPILED) +
    '</DCC_ExeOutput>\s*$').Success, Cola(Cuerpo, 300));
  Check('D4b ...y la de Debug se reescribe: dos, las dos Compiled', Iguales(Todas(X, Exes), [COMPILED, COMPILED]),
    Junta(Todas(X, Exes)));
  Check('D4b la respuesta: la Exe estaba solo en Debug, la Dcu sin definir', R.Contains(SALIDA_DEBUG) and
    R.Contains(Format('''$(%s)''!=''''', [ClaveDebug(X0)])) and R.Contains('(not set)'), Copy(R, 1, 500));
  // D4 c. sin grupo base: CFG-087 y nada escrito
  var P3 := Proyecto('SalD4SinBase');
  var Sale3, Sale4: string;
  Reescribe(Sale3, Sale4, P3, function(X: string): string
begin
  Result := ConGrupoDebug(TRegEx.Create(GrupoBase).Replace(X, '', 1));
end);
  var B3 := Crudo(P3);
  Check('D4c el .dproj ya no tiene grupo base (sin esto la roja no mide el hueco)',
    not TRegEx.Match(SinMarca(DeUtf8(B3)), GrupoBase).Success, '');
  R := SetOutput(P3);
  Check('D4c sin grupo base: CFG-087', Rechazado(R) and Es(R, SR_CFG_NO_ENCUENTRO_PROPERTYGROUP_BASE), Copy(R, 1, 300));
  Check('D4c ...y el .dproj sigue byte a byte', Crudo(P3) = B3, '');
  // D4 d. control: el caso de siempre (una, en la base) contesta como antes
  var P4 := Proyecto('SalD4Una');
  R := SetOutput(P4);
  Check('D4d una sola, en la base: "before" es su valor, sin grupo',
    R.Contains('(before: ' + '.\$(Platform)\$(Config)' + ')') and not R.Contains('in the group'), Copy(R, 1, 400));
  // D8 a. adduses de biblioteca en el .dpr, y removeuses la saca
  var P5 := Proyecto('UsesD8');
  var Dpr5 := P5.Substring(0, Length(P5) - Length('.dproj')) + '.dpr';
  R := Llama('delphi_edit', ['path', Dpr5, 'adduses', 'System.JSON']);
  Check('D8a adduses System.JSON en el .dpr: USES-013', Abre(R, SN_ADDUSES_ADDED_FMT), Copy(R, 1, 300));
  Check('D8a ...y esta en el .dpr', TalCual(Dpr5).Contains('System.JSON'), '');
  R := Llama('delphi_edit', ['path', Dpr5, 'removeuses', 'System.JSON']);
  Check('D8a removeuses System.JSON en el .dpr: USES-020', Abre(R, SN_REMOVEUSES_REMOVED_FMT), Copy(R, 1, 300));
  Check('D8a ...y ya no esta', not TalCual(Dpr5).Contains('System.JSON'), Copy(TalCual(Dpr5), 1, 400));
  Ok := Construye(Srv, P5, Err);
  Check('D8a el programa sigue compilando', Ok, Err);
  R := Llama('delphi_edit', ['path', Dpr5, 'removeuses', 'System.JSON']);
  Check('D8a otra vez: USES-017, no esta', Abre(R, SN_REMOVEUSES_ABSENT_FMT), Copy(R, 1, 300));
  // D8 b. una unidad del PROYECTO va por remove-unit
  var Dir5 := ExtractFileDir(P5);
  var PAS := Dir5 + '\UDatosD8.pas';
  EscribeDos(PAS, '''
    unit UDatosD8;

    interface

    implementation

    end.

    ''');
  R := Llama('delphi_config', ['project', P5, 'command', 'add-unit', 'path', PAS]);
  Check('D8b add-unit UDatosD8', not Fallo(R) and TalCual(Dpr5).Contains('UDatosD8'), Copy(R, 1, 300));
  var D5 := Crudo(Dpr5);
  R := Llama('delphi_edit', ['path', Dpr5, 'removeuses', 'UDatosD8']);
  Check('D8b removeuses de una unidad del proyecto: USES-025', Rechazado(R) and Es(R, SR_REMOVEUSES_UNIDAD_DEL_PROYECTO_FMT),
    Copy(R, 1, 300));
  Check('D8b ...y el .dpr sigue byte a byte', Crudo(Dpr5) = D5, '');
  // en el uses SIN su in '...' y con su .pas en el arbol (add-unit siempre escribe el in, asi que esta la mide el otro juez:
  // el del arbol)
  var SUB := Dir5 + '\Dominio';
  CreaCarpeta(SUB);
  EscribeDos(SUB + '\USinInD8.pas', '''
    unit USinInD8;

    interface

    implementation

    end.

    ''');
  var Sale5, Sale6: string;
  Reescribe(Sale5, Sale6, Dpr5, function(X: string): string
begin
  Result := StringReplace(X, '  System.SysUtils', '  System.SysUtils,' + (if X.Contains(#13#10) then #13#10 else #10) + '  USinInD8', []);
end);
  D5 := Crudo(Dpr5);
  Check('D8b el .dpr lista USinInD8 sin in (sin esto la roja no mide el juez)',
    TRegEx.Match(SinMarca(DeUtf8(D5)), 'USinInD8\s*[,;]').Success, Copy(D5, 1, 300));
  R := Llama('delphi_edit', ['path', Dpr5, 'removeuses', 'USinInD8']);
  Check('D8b sin in pero con su .pas en el arbol: USES-025 con su ruta', Rechazado(R) and
    Es(R, SR_REMOVEUSES_UNIDAD_DEL_PROYECTO_FMT) and R.Contains('Dominio\USinInD8.pas'), Copy(R, 1, 300));
  Check('D8b ...y el .dpr sigue byte a byte', Crudo(Dpr5) = D5, '');
  // su .pas en la carpeta pero NO en el uses: no esta, no es cosa de remove-unit
  EscribeDos(Dir5 + '\USueltaD8.pas', '''
    unit USueltaD8;

    interface

    implementation

    end.

    ''');
  R := Llama('delphi_edit', ['path', Dpr5, 'removeuses', 'USueltaD8']);
  Check('D8b un .pas de la carpeta que no esta en el uses: USES-017, no USES-025', Abre(R, SN_REMOVEUSES_ABSENT_FMT) and
    not Es(R, SR_REMOVEUSES_UNIDAD_DEL_PROYECTO_FMT), Copy(R, 1, 300));
  // D8 c. con su in '...' y el .pas FUERA del arbol del .dpr: tambien
  var Comun := Base + '\ComunD8';
  CreaCarpeta(Comun);
  var Pas2 := Comun + '\UComunD8.pas';
  EscribeDos(Pas2, '''
    unit UComunD8;

    interface

    implementation

    end.

    ''');
  R := Llama('delphi_config', ['project', P5, 'command', 'add-unit', 'path', Pas2]);
  Check('D8c add-unit de una unidad de otra carpeta: entra con su in',
    TRegEx.Match(TalCual(Dpr5), 'UComunD8\s+in\s+''\.\.\\ComunD8\\UComunD8\.pas''').Success, Copy(R, 1, 300) + ' | ' +
    Copy(TalCual(Dpr5), 1, 400));
  D5 := Crudo(Dpr5);
  R := Llama('delphi_edit', ['path', Dpr5, 'removeuses', 'UComunD8']);
  Check('D8c removeuses de una entrada con in de fuera del arbol: USES-025 con su ruta', Rechazado(R) and
    Es(R, SR_REMOVEUSES_UNIDAD_DEL_PROYECTO_FMT) and R.Contains('..\ComunD8\UComunD8.pas'), Copy(R, 1, 300));
  Check('D8c ...y el .dpr sigue byte a byte', Crudo(Dpr5) = D5, '');
  // D8 d. un .dpk sigue siendo cosa de remove-unit
  var DPK := Base + '\PaqD8.dpk';
  EscribeDos(DPK, '''
    package PaqD8;

    requires
      rtl;

    end.

    ''');
  R := Llama('delphi_edit', ['path', DPK, 'removeuses', 'rtl']);
  Check('D8d removeuses en un .dpk: USES-014', Rechazado(R) and Es(R, SR_REMOVEUSES_NOT_PAS_FMT), Copy(R, 1, 300));
  // D4 e. el grupo de una plataforma escrito a mano (blancos): es el mismo grupo El buscador de grupos de delphi_config
  // comparaba la Condition letra a letra: no lo encontraba, creaba OTRO '$(Base_Linux64)'!='' y la ruta caia en el nuevo.
  var P6 := Proyecto('SpD4e');
  var Sale7, Sale8: string;
  Reescribe(Sale7, Sale8, P6, function(X: string): string
begin
  Result := StringReplace(X, '    <ItemGroup>', GRUPO_A_MANO + '    <ItemGroup>', []);
end);
  var Dir6 := ExtractFileDir(P6);
  // la plataforma, declarada como el IDE: no se escribe para una que el proyecto no tiene (A14 de la 1.23)
  Llama('delphi_config', ['project', P6, 'command', 'add-platform', 'platform', 'Linux64']);
  R := Llama('delphi_config', ['project', P6, 'command', 'add-searchpath', 'platform', 'Linux64', 'path', Dir6]);
  X := TalCual(P6);
  var ValoresLinux := '(?s)' + '<PropertyGroup Condition=\"''\$\(Base_Linux64\)''\s*!=\s*''''\">(.*?)</PropertyGroup>';
  var Grupos := Todas(X, ValoresLinux);
  Check('D4e add-searchpath reconoce el grupo escrito a mano: UN grupo de valores Linux64',
    Abre(R, SN_CONFIG_PATH_ADDED_FMT) and (Length(Grupos) = 1), Copy(R, 1, 200) + Format(' | grupos=%d', [Length(Grupos)]));
  Check('D4e ...y la ruta entra en SU DCC_UnitSearchPath, junto a la que tenia', (Length(Grupos) = 1) and
    Grupos[0].Contains('SpD4e;uno;$(DCC_UnitSearchPath)'), Junta(Grupos));
  // D3 a. dos PlatformSDK en el grupo de la plataforma: se quitan las dos set-sdk y set-profile eran gemelas que solo quitaban
  // la PRIMERA: con dos, la otra seguia en el grupo y msbuild se quedaba con ella.
  var P7 := Proyecto('SdkD3');
  var Sale9, Sale10: string;
  Reescribe(Sale9, Sale10, P7, function(X: string): string
begin
  Result := StringReplace(X, '    <ItemGroup>', DOS_SDK + '    <ItemGroup>', []);
end);
  R := Llama('delphi_config', ['project', P7, 'command', 'set-sdk', 'platform', 'Linux64', 'sdk', 'none']);
  X := TalCual(P7);
  Check('D3a set-sdk none con dos PlatformSDK: CFG-011 y "before" es la que valia (la ultima)',
    Abre(R, SN_CONFIG_SDK_QUITADO_FMT) and R.Contains('viejo2.sdk'), Copy(R, 1, 300));
  Check('D3a ...y no queda NINGUNA en el .dproj', not X.Contains('PlatformSDK'),
    Copy(X.Substring(X.IndexOf('Base_Linux64')), 1, 300));
  // D4 f. el .deployproj por el mismo analisis La vista, remove-deployfile y add-deployfile leian cada DeployFile con una
  // regex que pedia el Include PRIMERO y entre comillas dobles, y su plataforma por "el ultimo <itemgroup antes": una entrada
  // con la Condition delante no existia, y un <DeployFile .../> vacio se comia la entrada siguiente.
  var P8 := Proyecto('DepD4f');
  var Dep8 := P8.Substring(0, Length(P8) - Length('.dproj')) + '.deployproj';
  var Dir8 := ExtractFileDir(P8);
  Escribe(Dep8, Crlf('''
    <?xml version="1.0" encoding="utf-8"?>
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <ItemGroup Condition="'$(Platform)'=='Linux64'">
            <DeployFile Condition="'$(Config)'=='Debug'" Include="libuno.so">
                <RemoteDir>P\</RemoteDir>
                <DeployClass>File</DeployClass>
            </DeployFile>
            <DeployFile Include="vacio.dat"/>
            <DeployFile Include="libdos.so" Condition="'$(Config)'=='Debug'">
                <RemoteDir>Q\</RemoteDir>
                <DeployClass>File</DeployClass>
            </DeployFile>
        </ItemGroup>
        <ItemGroup Condition="'$(Platform)'=='OSX64' And '$(Config)'=='Release'">
            <DeployFile Include="OSX64\Release\DepD4f">
                <RemoteDir>DepD4f\</RemoteDir>
                <DeployClass>File</DeployClass>
            </DeployFile>
        </ItemGroup>
        <ItemGroup Condition="'$(Platform)'=='OSX32'">
            <DeployFile Condition="'$(Config)'=='Debug'" Include="OSX32\Debug\DepD4f.icns">
                <RemoteDir>DepD4f.app\Contents\Resources\</RemoteDir>
                <DeployClass>File</DeployClass>
            </DeployFile>
        </ItemGroup>
    </Project>

    '''));
  R := Llama('delphi_config', ['project', P8, 'command', 'view', 'section', 'deploy']);
  // (1.22.2: la vista lee el .dproj, como el IDE; lo que solo esta en el .deployproj, que el proyecto no lista, va aparte -
  // estas, escritas a mano, son todas de ahi; y de ahi solo los ficheros anadidos, clase File: la vacia no tiene clase y no
  // sale, pero libdos, detras, si)
  var Vista := TJson.De(R)['deployFilesOnlyInManifest'];
  Check('D4f la vista ve las de Linux64: la de la Condition delante, y la vacia no se come la siguiente',
    Iguales(Ordena(Vista['Linux64'].Textos), Ordena(['libuno.so -> P\', 'libdos.so -> Q\'])), Vista.Txt);
  Check('D4f ...y el grupo con la forma del manifiesto del servidor (plataforma And config) es de OSX64',
    Iguales(Vista['OSX64'].Textos, ['OSX64\Release\DepD4f -> DepD4f\']), Vista.Txt);
  // como RegExpressionDemo.deployproj de los Samples (escrito por el IDE): OSX32, que ya no es una plataforma conocida, y la
  // Condition delante del Include
  Check('D4f ...y el de OSX32, una plataforma que ya no esta entre las conocidas, con lo suyo',
    Iguales(Vista['OSX32'].Textos, ['OSX32\Debug\DepD4f.icns -> DepD4f.app\Contents\Resources\']), Vista.Txt);
  R := Llama('delphi_config', ['project', P8, 'command', 'remove-deployfile', 'platform', 'Linux64', 'path', Dir8 +
    '\vacio.dat']);
  X := TalCual(Dep8);
  Check('D4f remove-deployfile de la vacia: se va SOLO ella', Abre(R, SN_CONFIG_DEPLOY_REMOVED_FMT) and
    not X.Contains('vacio.dat') and X.Contains('libdos.so') and X.Contains('libuno.so'), Copy(R, 1, 200) + ' | ' +
    Copy(X, 1, 600));
  R := Llama('delphi_config', ['project', P8, 'command', 'remove-deployfile', 'platform', 'Linux64', 'path', Dir8 +
    '\libuno.so']);
  X := TalCual(Dep8);
  Check('D4f remove-deployfile encuentra la de la Condition delante', Abre(R, SN_CONFIG_DEPLOY_REMOVED_FMT) and
    not X.Contains('libuno.so'), Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', P8, 'command', 'remove-deployfile', 'platform', 'Linux64', 'path', Dir8 +
    '\libdos.so']);
  X := TalCual(Dep8);
  Check('D4f quitada la ultima de Linux64, su ItemGroup queda vacio como lo escribe el IDE; el de OSX64 se queda',
    Abre(R, SN_CONFIG_DEPLOY_REMOVED_FMT) and X.Contains('<ItemGroup Condition="''$(Platform)''==''Linux64''"/>') and
    (Veces('''Linux64''', X) = 1) and X.Contains('OSX64\Release\DepD4f'), X);
  // D4 g. la Condition del ELEMENTO cuenta (5 Samples del IDE la escriben) <Profile Condition="'$(Platform)'=='Win32'"> en el
  // grupo sin condicion: msbuild solo lo aplica en Win32. Medido con el juez (MSXML) el 17-oct: el lector que leia ya las
  // etiquetas con atributos se lo daba a OSX64 e iOS.
  var P9 := Proyecto('PerfilD4g');
  var Sale11, Sale12: string;
  Reescribe(Sale11, Sale12, P9, function(X: string): string
begin
  Result := StringReplace(X, '        <ProjectVersion>',
    '        <Profile Condition="''$(Platform)''==''Win32''">win_desktop</Profile>'#13#10'        <ProjectVersion>', []);
end);
  R := Llama('delphi_config', ['project', P9, 'command', 'add-platform', 'platform', 'OSX64']);
  Check('D4g OSX64 declarada (la vista solo ensena las declaradas)', not Fallo(R), Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', P9, 'command', 'view', 'section', 'platforms']);
  var Plats := PorClave(TJson.De(R)['platforms'].Lista, 'name');
  Check('D4g el perfil con la condicion de Win32 NO es el de OSX64', Plats.Trae('OSX64') and
    Plats['OSX64']['profile'].EsTexto and (Plats['OSX64']['profile'].Txt = '') and (Plats.Debe('OSX64')['profileSource'].Txt = 'none'), Plats['OSX64'].Txt);
  Cierra(Srv);
  // no se quedaba en la maquina (revisor de baterias de la 1.27)
end;

initialization
  Apunta('auditoria_1201', 'auditoria 1.20.1 (D4 set-output y el analisis del .dproj y .deployproj, D8 removeuses en ' +
      '.dpr, D3)', TAuditoria1201);

end.
