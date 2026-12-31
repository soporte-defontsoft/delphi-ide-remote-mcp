unit Lsp.Scaffold;

{ Scaffolder: creates NEW Delphi projects (console / VCL / FMX) and NEW forms
  (VCL / FMX) from IDE-equivalent skeletons, so a remote agent can start work
  from zero. Rules of the house apply: new files are UTF-8 with BOM + CRLF,
  nothing is ever overwritten, and the .dpr registration of a new form is
  done through the same encoding-preserving machinery as delphi_edit.
  The .dproj written for a new project is minimal and MSBuild-buildable; the
  IDE enriches it the first time the user opens the project. }

interface

function CreateDelphiProject(const ADir, AName, AKind: string): string;
{ AKind: console | vcl | fmx | package (a runtime package: .dpk + .dproj,
  requires rtl, no contains yet - the first kind=unit opens it) | test (un
  runner DUnitX de consola + su primer fixture, lo que delphi_test corre). }
{ AKind: vcl | fmx (forms) | frame-vcl | frame-fmx | datamodule. AAncestro: la clase
  de un form o frame del proyecto del que hereda (no en un data module; V76 de la 1.24). }
function CreateDelphiForm(const ADprPath, AUnitName, AFormName, AKind: string;
  const ASubDir: string = ''; const AAncestro: string = ''; AAutoCreate: Boolean = True): string;
{ A plain unit (interface/implementation skeleton) registered in the project.
  AEol: el salto en que nace, "crlf" (por defecto) o "lf" (Lsp.Lineas:
  EolDesconocido lo juzga, SaltoPedido lo da). }
function CreateDelphiUnit(const ADprPath, AUnitName, AContent: string;
  const ASubDir: string = ''; const AEol: string = ''): string;

{ Un .inc con su content: en la subcarpeta ADir del proyecto dado o, sin
  proyecto, en la carpeta ABSOLUTA ADir. No se registra en ningun sitio.
  AEol, como en una unit. }
function CreateDelphiInclude(const ADprPath, AName, AContent, ADir: string;
  const AEol: string = ''): string;

{ Un grupo de proyectos (.groupproj) VACIO, con la forma del IDE, en la carpeta ABSOLUTA ADir (C4 de
  la 1.41). Sus proyectos los mete delphi_config add-project (Lsp.Mudanzas.AnadeProyectoAGrupo), que
  escribe tambien los targets que este no lleva todavia. }
function CreateDelphiGroup(const ADir, AName: string): string;

{ LA regla de un nombre de unit NUEVO: un identificador (con puntos), y
  ningun tramo palabra reservada, ni el nombre de una unit de la biblioteca
  que resuelve dcc, ni colgando de uno de sus espacios de nombres (el juez,
  Lsp.Discovery.UnidadesDeLaBiblioteca, no una lista: V33 de la 1.23). '' si
  vale; si no, la negativa. La usan delphi_create y el move que renombra una
  unit (y la creacion de units de delphi_edit, retirada en la 1.28): los que
  no eran delphi_create solo miraban que fuera un identificador, y
  'Begin.pas' o 'System.pas' pasaban (revision de paisaje del 4-oct-2026). }
function BadUnitName(const AName: string): string;
{ ...y lo que no se niega (David, 25-oct-2026: nota, no negativa): un nombre
  corto que dcc tambien encuentra por un ambito de unidad del proyecto de
  AFuente (en un VCL, Consts es Vcl.Consts; en una consola, nada). '' si no;
  si si, la nota con un salto delante, para ponerla detras de la respuesta de
  quien crea el nombre. }
function NotaDeNombreTapado(const AName, AFuente: string): string;

{ LA regla del nombre de un proyecto NUEVO: un identificador que BadUnitName
  deja pasar. '' si vale. La usan delphi_create kind=project-* y
  delphi_config save-as. }
function NombreDeProyectoNuevoDenegado(const AName: string): string;
{ ...y que no haya ya uno de ese nombre en ADir: ni su fuente (ANombre +
  AExtFuente), ni su .dproj, ni un programa o un paquete que se llame igual.
  '' si no lo hay. Lo preguntaban a mano delphi_create y save-as (WHEN SEEN de
  F1 de la 1.29). }
function ProyectoQueYaExiste(const ADir, ANombre, AExtFuente: string): string;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  Lsp.Patch,
  Lsp.Dproj,
  Lsp.ProjectUnits,
  Lsp.Texts,
  Lsp.Guard,
  Lsp.Pascal,
  Lsp.PascalDecl, // EL lector: las unidades del uses de un .dpr
  Lsp.DesignerBin, // el literal y el flotante: sus compositores
  Lsp.DesignerForma, // la linea de objeto: su compositor
  Lsp.Casa,
  Lsp.TodoONada,
  Lsp.Args,
  Lsp.Rutas,
  Lsp.NetDrives, // SinBarraFinal: la parte relativa de un dir absoluto dentro del proyecto
  Lsp.DesignerMeta, // TRaizDeDiseno: lo que es la raiz que se crea
  System.Generics.Collections,
  Lsp.Discovery,
  Lsp.ConfigFabricator,
  Lsp.Lineas,
  Lsp.Deteccion,
  Lsp.Puertas,
  Lsp.JuicioDeForms,
  Lsp.PackageMap, // DcpDePaquete: el requires del paquete nuevo en su .dproj
  Lsp.ClausulaUses,
  Lsp.Extensiones;

const
  CRLF = #13#10;
  // el requires de un paquete nuevo: UNO para el .dpk y para la DCCReference de su
  // .dproj, que el IDE escribe con el (B7 de la 1.29: nacia sin ella)
  REQUIRES_DEL_PAQUETE_NUEVO = 'rtl';
  // los ambitos de unidad de un proyecto nuevo, como los reparte el IDE (la
  // nota, en el .dproj de abajo; medidos en los Samples de la 37.0): los de
  // todas las plataformas y los de Windows (Lsp.ConfigFabricator: AMBITOS_BASE,
  // AMBITOS_WIN64), los de la VCL y Win32 con Bde.
  // UNA lista para el .dproj que se crea y para el juez de un nombre de unit
  AMBITOS_VCL = 'Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;';
  AMBITOS_WIN32 = AMBITOS_WIN64 + 'Bde;';
  // El ProjectVersion que escribe el IDE de la casa al crear un proyecto (13.1
  // = 20.4; el 13.2 escribe 20.5 y sube el 20.4 al abrir, quitando ademas las
  // plataformas Apple). SIN JUEZ medible (21-oct-2026): los .targets no lo
  // llevan (solo nombran ficheros de version), las plantillas del ObjRepos
  // traen 17.1/18.7/20.0 y los Samples estan retocados; lo unico que lo dice
  // es un proyecto recien creado por el IDE instalado. Declarado aqui, UNA
  // vez; msbuild y dcc no lo miran.
  PROJECT_VERSION_DEL_IDE = '20.4';

function NewGuidStr: string;
var
  G: TGUID;
begin
  CreateGUID(G);
  Result := GUIDToString(G);
end;

procedure WriteNewFile(const APath, AText: string);
var
  Enc: string;
begin
  if TFile.Exists(APath) then
    raise Exception.Create(MsgFmt(SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT, [APath]));
  CrearCarpeta(TPath.GetDirectoryName(TPath.GetFullPath(APath)));
  // la codificacion en que nace, la de todo el que crea (Lsp.Deteccion.
  // EncDeFicheroNuevo, A21: un .dproj con BOM, un .gitignore sin el, un
  // fuente en la del IDE); un form, solo en una que EL parser del IDE lea
  // (EncDeFormNuevo): una plantilla nuestra que no lee es un fallo nuestro y
  // no se escribe
  var Error: string;
  var Linea: Integer;
  var Cita: string;
  Enc := EncDeFormNuevo(APath, AText, EncDeFicheroNuevo(APath), Error, Linea, Cita);
  if Error <> '' then
    raise Exception.Create(MsgFmt(SR_DSGN_PARSER_NO_ESCRIBE_FMT,
      [TPath.GetFileName(APath), Error, Linea, Cita]));
  PatchSaveText(APath, AText, Enc);
end;

{ LA etiqueta de la codificacion de un fichero que se acaba de escribir, MEDIDA
  del disco como la ensena delphi_read (Lsp.Deteccion.EtiquetaDeLosBytes; un
  form, como form): la decide el escritor, no la plantilla. La dicen la creacion
  de una unit (ComoNacio) y la de un proyecto (D9/T10/P4 del cierre de la 1.34:
  CREATE-024 decia la preferencia del IDE, y "utf8" de un form ASCII). }
function EtiquetaEnDisco(const ARuta: string): string;
begin
  // por LA puerta de leer: lo acaba de escribir en la jaula
  Result := EtiquetaDeLosBytes(LeeBytes(ARuta, [ltJaula]), EsRutaDeDesigner(ARuta));
end;

function DprojTemplate(const AName, AGuid, AAppType, AFramework,
  AFormUnit, AFormName, AFormType: string; AEsTest: Boolean = False): string;
const
  // las claves de las configuraciones como las numera el IDE al crear: Debug
  // la 1 y Release la 2 (eran al reves; nadie las supone, ConfigKey las lee)
  CFG_DEBUG = 'Cfg_1';
  CFG_RELEASE = 'Cfg_2';
var
  FormRef, MainExt, ProjectType, PkgProps, Ambitos, VerInfoWin: string;
  BaseProps, Win32Props, Win64Props, Uwp, Dpi, Definidores, Valores: string;
  EsVcl, EsFmx, EsVisual, EsConsola: Boolean;

  // un elemento de un grupo de propiedades, por EL compositor de la linea
  // (Lsp.Dproj.LineaXml), a su sangria: la UNICA forma aqui (V89 de la 1.23.1:
  // el cuerpo se repetia a mano seis veces y dieciseis elementos se escribian
  // sin el)
  function Prop(const ATag, AValor: string): string;
  begin
    Result := LineaXml('        ', ATag, AValor);
  end;

  // un grupo de VALORES, por EL escritor (Lsp.Dproj), con su salto
  function GrupoDeValores(const APlat, AClave, AProps: string): string;
  begin
    Result := XmlGrupoDeValores(APlat, AClave, AProps) + CRLF;
  end;

  // el definidor de una configuracion, por EL escritor (Lsp.Dproj), con su
  // salto (se componia aqui a mano; revisor del 21-oct-2026)
  function DefinidorDeConfig(const AConfig, AClave: string): string;
  begin
    Result := XmlGrupoDefinidorDeConfig(AConfig, AClave) + CRLF;
  end;

begin
  // Lo que sigue es lo que escribe el IDE de la 37.0 al CREAR cada tipo
  // de proyecto, medido el 18-oct-2026 contra los que David creo en el IDE
  // (Vivo1201\ide: VCL, FMX, consola, paquete, DUnitX), grupo a grupo: en la
  // 1.20.1 solo se alineo la version, y los proyectos nacian sin los grupos de
  // Debug y Release - sin DEBUG ni RELEASE, sin la informacion de depuracion,
  // las comprobaciones y la optimizacion de cada una -, sin el manifiesto, el
  // icono ni el DPI por monitor. Lo NUESTRO, a proposito: las carpetas de
  // salida (los .dcu en su carpeta; el BPL y el DCP del paquete en la suya,
  // y sin la salida C++: la puerta del build las pide declaradas), Win32 y
  // Win64 activas, y sin DCC_UsePackage (es la lista de los paquetes de ESA
  // maquina) ni los grupos de las plataformas que no se activan (los escribe
  // add-platform). La DLL, medida igual el 8-nov-2026 contra la que David
  // creo en el IDE (File > New > Other > Dynamic-link Library, A17 de la 1.29).
  EsVcl := SameText(AFramework, FRAMEWORK_TYPE_VCL);
  EsFmx := SameText(AFramework, FRAMEWORK_TYPE_FMX);
  EsVisual := EsVcl or EsFmx;
  EsConsola := SameText(AAppType, 'Console') and not AEsTest;
  // Los ambitos de unidad como los reparte el IDE (medido en los Samples de
  // la 37.0 y en un .dproj real, 17-oct-2026): en Base los de todas las
  // plataformas, y los de Windows (Winapi, System.Win...) en Base_Win32 (con
  // Bde) y Base_Win64. Los de la VCL, solo en un proyecto VCL: con ellos un
  // 'uses Dialogs' sin calificar compilaba contra Vcl.Dialogs en Win32 y no
  // en Linux64 (RetoFMX de Hermes), y la consola, el paquete y el DUnitX que
  // crea el IDE tampoco los llevan (medido el 18-oct-2026).
  Ambitos := AMBITOS_BASE;
  if EsVcl then
    Ambitos := Ambitos + AMBITOS_VCL;
  // La informacion de version de Windows, como la escribe el IDE en un
  // proyecto nuevo (medido el 17-oct-2026 con proyectos que el IDE de la 37.0
  // acababa de crear, uno de cada tipo: estas claves en cada grupo de una
  // plataforma Windows, y VerInfo_IncludeVerInfo en todos menos en consola y
  // DUnitX, donde el binario no lleva la version hasta que se marca). Sin
  // ella set-version no tenia nada que mantener: CFG-003 a todo proyecto
  // recien creado (Hermes, dirigido de la 1.20.1). La version del binario es
  // la clave FileVersion.
  VerInfoWin := '';
  if not SameText(AAppType, 'Console') then
    VerInfoWin := Prop('VerInfo_IncludeVerInfo', 'true');
  VerInfoWin := VerInfoWin + Prop('VerInfo_Keys',
    'CompanyName=;FileDescription=$(MSBuildProjectName);' +
    'FileVersion=1.0.0.0;InternalName=;LegalCopyright=;LegalTrademarks=;' +
    'OriginalFilename=;ProgramID=com.embarcadero.$(MSBuildProjectName);' +
    'ProductName=$(MSBuildProjectName);ProductVersion=1.0.0.0;Comments=');
  // Un paquete se diferencia en cuatro cosas, medidas contra un .dproj de
  // paquete del IDE (un paquete real, 2026-09-23): el fuente principal es el
  // .dpk, AppType/ProjectType = Package, GenDll+GenPackage+AppFileExt=bpl,
  // y el BPL y el DCP se quedan en la carpeta del proyecto (el IDE los
  // manda por defecto a la carpeta publica Bpl/Dcp de Embarcadero: fuera de
  // la jaula, y ademas eso es "instalar", que no hacemos).
  MainExt := '.dpr';
  ProjectType := 'Application';
  PkgProps := '';
  if SameText(AAppType, 'Package') then
  begin
    MainExt := '.dpk';
    ProjectType := 'Package';
    PkgProps := Prop('DCC_BplOutput', IDE_OUTPUT_DEFAULT) + Prop('DCC_DcpOutput', IDE_OUTPUT_DEFAULT) +
      Prop('GenDll', 'true') + Prop('GenPackage', 'true') + Prop('AppFileExt', 'bpl');
  end;
  // Una biblioteca (DLL): AppType Library y GenDll en la base, como la escribe el
  // IDE; su Borland.ProjectType sigue siendo Application. Sin GenDll dcc la deja
  // con nombre de ejecutable (A17 de la 1.29, BUILD-072)
  if SameText(AAppType, 'Library') then
    PkgProps := Prop('GenDll', 'true');
  // la base: los interruptores E N S F K (todos los tipos), los permisos de
  // Android de un FMX (el IDE los pone en la base aunque no active Android),
  // los iconos y, en un DUnitX, el RTL de Delphi y la carpeta de DUnitX
  BaseProps := Prop('DCC_E', 'false') + Prop('DCC_N', 'false') + Prop('DCC_S', 'false') +
    Prop('DCC_F', 'false') + Prop('DCC_K', 'false');
  if EsFmx then
    for var Permiso in TArray<string>.Create('ACCESS_COARSE_LOCATION', 'ACCESS_FINE_LOCATION',
      'CALL_PHONE', 'CAMERA', 'INTERNET', 'READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE',
      'READ_PHONE_STATE') do
      BaseProps := BaseProps + Prop('AUP_' + Permiso, 'true');
  if AEsTest then
    BaseProps := BaseProps + Prop('UsingDelphiRTL', 'true');
  if EsVisual or AEsTest then
    BaseProps := BaseProps + Prop('Icon_MainIcon', '$(BDS)\bin\delphi_PROJECTICON.ico');
  if EsFmx or AEsTest then
    BaseProps := BaseProps + Prop('Icns_MainIcns', '$(BDS)\bin\delphi_PROJECTICNS.icns');
  Uwp := Prop('UWP_DelphiLogo44', '$(BDS)\bin\Artwork\Windows\UWP\delphi_UwpDefault_44.png') +
    Prop('UWP_DelphiLogo150', '$(BDS)\bin\Artwork\Windows\UWP\delphi_UwpDefault_150.png');
  if EsVcl then
    BaseProps := BaseProps + Uwp;
  if AEsTest then
    BaseProps := BaseProps + Prop('DCC_UnitSearchPath', '$(DUnitX);$(DCC_UnitSearchPath)');
  // los de Windows: el tipo de build, el manifiesto de las aplicaciones con
  // ventana, el destino de consola, los logos UWP de un FMX y de una consola
  Win32Props := Prop('BT_BuildType', 'Debug');
  Win64Props := '';
  if EsVisual then
  begin
    Win64Props := Prop('BT_BuildType', 'Debug');
    Win32Props := Win32Props + Prop('Manifest_File', '$(BDS)\bin\default_app.manifest');
    Win64Props := Win64Props + Prop('Manifest_File', '$(BDS)\bin\default_app.manifest');
  end;
  if EsConsola then
  begin
    Win32Props := Win32Props + Prop('DCC_ConsoleTarget', 'true');
    Win64Props := Win64Props + Prop('DCC_ConsoleTarget', 'true');
  end;
  if EsFmx or EsConsola then
  begin
    Win32Props := Win32Props + Uwp;
    Win64Props := Win64Props + Uwp;
  end;
  // Las configuraciones: sus definidores (y los de cada plataforma con
  // valores: Win32 en todos, Win64 en los de ventana) detras de los de la
  // base, y sus valores detras de los de la base, en el orden del IDE
  Dpi := '';
  if EsVisual then
    Dpi := Prop('AppDPIAwarenessMode', 'PerMonitorV2');
  Definidores := DefinidorDeConfig('Debug', CFG_DEBUG) +
    XmlGrupoDefinidor('Win32', CFG_DEBUG) + CRLF;
  Valores := GrupoDeValores('', CFG_DEBUG,
      Prop('DCC_Define', 'DEBUG;$(DCC_Define)') + Prop('DCC_DebugDCUs', 'true') +
      Prop('DCC_Optimize', 'false') + Prop('DCC_GenerateStackFrames', 'true') +
      Prop('DCC_DebugInfoInExe', 'true') + Prop('DCC_RemoteDebug', 'true') +
      Prop('DCC_IntegerOverflowCheck', 'true') + Prop('DCC_RangeChecking', 'true')) +
    GrupoDeValores('Win32', CFG_DEBUG, Prop('DCC_RemoteDebug', 'false') + Dpi);
  if EsVisual then
  begin
    Definidores := Definidores + XmlGrupoDefinidor('Win64', CFG_DEBUG) + CRLF;
    Valores := Valores + GrupoDeValores('Win64', CFG_DEBUG, Dpi);
  end;
  Definidores := Definidores + DefinidorDeConfig('Release', CFG_RELEASE);
  Valores := Valores + GrupoDeValores('', CFG_RELEASE,
    Prop('DCC_LocalDebugSymbols', 'false') + Prop('DCC_Define', 'RELEASE;$(DCC_Define)') +
    Prop('DCC_SymbolReferenceInfo', '0') + Prop('DCC_DebugInformation', '0'));
  if EsVisual then
  begin
    Definidores := Definidores + XmlGrupoDefinidor('Win32', CFG_RELEASE) + CRLF +
      XmlGrupoDefinidor('Win64', CFG_RELEASE) + CRLF;
    Valores := Valores + GrupoDeValores('Win32', CFG_RELEASE, Dpi) +
      GrupoDeValores('Win64', CFG_RELEASE, Dpi);
  end;
  FormRef := '';
  // un paquete, la de su requires, donde la escribe el IDE: tras </DelphiCompile>
  // (los 17 paquetes de los Samples de la 37.0, medido el 8-nov-2026)
  if SameText(AAppType, 'Package') then
    FormRef := DccRefXml(Default(TUnitInfo), DcpDePaquete(REQUIRES_DEL_PAQUETE_NUEVO))
  else if AFormUnit <> '' then
  begin
    // EL escritor de una <DCCReference> (DccRefXml, el de add-unit): una
    // unit sin form (el fixture de un proyecto de test) es la referencia a
    // secas, como la escribe el IDE para un .pas cualquiera; con form, con su
    // <Form> y su <FormType>. Se componia aqui a mano, dos veces (revisor del
    // 21-oct-2026)
    var Info := Default(TUnitInfo);
    Info.FormName := AFormName;
    Info.FormType := AFormType;
    if AFormName <> '' then
      Info.Designer := AFormUnit + '.' + AFormType;
    FormRef := DccRefXml(Info, AFormUnit + '.pas');
  end;
  Result :=
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + CRLF +
    '    <PropertyGroup>' + CRLF +
    Prop('ProjectGuid', AGuid) +
    Prop('MainSource', AName + MainExt) +
    Prop('Base', 'True') +
    // los selectores, por SU escritor (Lsp.Dproj; SelectorDe los lee)
    '        ' + XmlSelector('Config', 'Debug') + CRLF +
    '        ' + XmlSelector('ProjectName', AName) + CRLF +
    Prop('TargetedPlatforms', '3') +
    Prop('AppType', AAppType) +
    Prop('FrameworkType', AFramework) +
    Prop('ProjectVersion', PROJECT_VERSION_DEL_IDE) +
    '        ' + XmlSelector('Platform', 'Win64') + CRLF +
    '    </PropertyGroup>' + CRLF +
    DefinidorDeConfig('Base', 'Base') +
    XmlGrupoDefinidor('Win32', 'Base') + CRLF +
    XmlGrupoDefinidor('Win64', 'Base') + CRLF +
    Definidores +
    GrupoDeValores('', 'Base',
      Prop('SanitizedProjectName', AName) +
      Prop('DCC_ExeOutput', IDE_OUTPUT_DEFAULT) +
      Prop('DCC_DcuOutput', SALIDA_DCU_POR_DEFECTO) +
      PkgProps +
      Prop('VerInfo_Locale', '1033') +
      Prop('DCC_Namespace', Ambitos + '$(DCC_Namespace)') +
      BaseProps) +
    GrupoDeValores('Win32', 'Base',
      Prop('DCC_Namespace', AMBITOS_WIN32 + '$(DCC_Namespace)') +
      VerInfoWin + Win32Props) +
    GrupoDeValores('Win64', 'Base',
      Prop('DCC_Namespace', AMBITOS_WIN64 + '$(DCC_Namespace)') +
      VerInfoWin + Win64Props) +
    Valores +
    '    <ItemGroup>' + CRLF +
    '        <DelphiCompile Include="$(MainSource)">' + CRLF +
    '            <MainSource>MainSource</MainSource>' + CRLF +
    '        </DelphiCompile>' + CRLF +
    FormRef +
    '        <BuildConfiguration Include="Base">' + CRLF +
    '            <Key>Base</Key>' + CRLF +
    '        </BuildConfiguration>' + CRLF +
    '        <BuildConfiguration Include="Debug">' + CRLF +
    LineaXml('            ', 'Key', CFG_DEBUG) +
    '            <CfgParent>Base</CfgParent>' + CRLF +
    '        </BuildConfiguration>' + CRLF +
    '        <BuildConfiguration Include="Release">' + CRLF +
    LineaXml('            ', 'Key', CFG_RELEASE) +
    '            <CfgParent>Base</CfgParent>' + CRLF +
    '        </BuildConfiguration>' + CRLF +
    '    </ItemGroup>' + CRLF +
    '    <ProjectExtensions>' + CRLF +
    Prop('Borland.Personality', 'Delphi.Personality.12') +
    Prop('Borland.ProjectType', ProjectType) +
    '        <BorlandProject>' + CRLF +
    '            <Delphi.Personality>' + CRLF +
    '                <Source>' + CRLF +
    '                    <Source Name="MainSource">' + XmlEscape(AName + MainExt) + '</Source>' + CRLF +
    '                </Source>' + CRLF +
    '            </Delphi.Personality>' + CRLF +
    '            <Platforms>' + CRLF +
    '                <Platform value="Win32">True</Platform>' + CRLF +
    '                <Platform value="Win64">True</Platform>' + CRLF +
    '            </Platforms>' + CRLF +
    '        </BorlandProject>' + CRLF +
    '    </ProjectExtensions>' + CRLF +
    '    <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Delphi.Targets'')"/>' + CRLF +
    '    <Import Project="$(APPDATA)\Embarcadero\$(BDSAPPDATABASEDIR)\$(PRODUCTVERSION)\UserTools.proj" Condition="Exists(''$(APPDATA)\Embarcadero\$(BDSAPPDATABASEDIR)\$(PRODUCTVERSION)\UserTools.proj'')"/>' + CRLF +
    '</Project>' + CRLF;
end;

{ Lo que cambia un esqueleto heredado de uno de su marco: la clase de la que
  hereda (la del marco, o la del ancestro del proyecto) y, al final de su uses,
  la unidad de ese ancestro. Por parametro de cada plantilla: se injertaba con
  un IndexOf y un StringReplace sobre el texto ya compuesto, que en silencio no
  hacian nada si la plantilla cambiaba de forma (D10 del revisor de la 1.28). }
function Herencia(const AAncestro, ADelMarco: string): string;
begin
  // la del marco va entera en la plantilla (' = class(TForm)'): su clase no
  // se nombra suelta (la regla de la raiz de un designer, test_paisaje)
  Result := IfThen(AAncestro <> '', ' = class(' + AAncestro + ')', ADelMarco);
end;

function UsesDelAncestro(const AUnidad: string): string;
begin
  Result := IfThen(AUnidad <> '', ', ' + AUnidad, '');
end;

const
  // los uses de una unit de form o de frame VCL nueva, como los escribe el IDE
  USES_DE_DESIGNER_VCL =
    '  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,' + CRLF +
    '  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs';

{ EL texto de la unit de un designer nuevo, como la escribe el IDE: sus uses (AUses,
  sin el punto y coma), la clase T<ANombre> con su herencia (AHerencia: ' = class(TForm)'),
  la variable global si AConVariable (un form y un modulo de datos; un frame no la
  lleva) y en la implementation ADirectivas (el grupo de clases de un modulo de datos;
  '' nada) y la directiva del recurso, R *<AExtR>. Las cinco plantillas lo escribian enteras a mano
  (P7 de los revisores de la 1.33). }
function UnidadDeDesignerNuevo(const AUnitName, ANombre, AUses, AHerencia: string;
  AConVariable: Boolean; const ADirectivas, AExtR: string): string;
begin
  Result :=
    'unit ' + AUnitName + ';' + CRLF + CRLF +
    'interface' + CRLF + CRLF +
    'uses' + CRLF +
    AUses + ';' + CRLF + CRLF +
    'type' + CRLF +
    '  ' + ClaseDeRaiz(ANombre) + AHerencia + CRLF +
    '  private' + CRLF +
    '  public' + CRLF +
    '  end;' + CRLF + CRLF +
    IfThen(AConVariable, 'var' + CRLF + '  ' + ANombre + ': ' + ClaseDeRaiz(ANombre) + ';' + CRLF + CRLF) +
    'implementation' + CRLF + CRLF +
    IfThen(ADirectivas <> '', ADirectivas + CRLF + CRLF) +
    '{$R *' + AExtR + '}' + CRLF + CRLF +
    'end.' + CRLF;
end;

{ La linea raiz del designer nuevo de ANombre (AClave: 'object', o 'inherited' en un
  heredado) con su clase T<ANombre>, y su Caption con el nombre: lo que escribe el IDE en
  uno nuevo. Las seis plantillas lo componian cada una (B19 de la 1.35) }
function RaizDeDesignerNuevo(const AClave, ANombre: string): string;
begin
  Result := ComponeLineaDeObjeto(AClave, ANombre, ClaseDeRaiz(ANombre)) + CRLF;
end;

function CaptionDeDesignerNuevo(const ANombre: string): string;
begin
  Result := string.Join(CRLF, LineasDePropiedad('  ', 'Caption', TrozosDeLiteral(ANombre))) + CRLF;
end;

function VclFormPas(const AUnitName, AFormName: string; const AAncestro: string = '';
  const AUnidadDelAncestro: string = ''): string;
begin
  Result := UnidadDeDesignerNuevo(AUnitName, AFormName, USES_DE_DESIGNER_VCL + UsesDelAncestro(AUnidadDelAncestro),
    Herencia(AAncestro, ' = class(TForm)'), True, '', ExtDelDesigner(False));
end;

function VclFormDfm(const AFormName: string): string;
begin
  Result :=
    RaizDeDesignerNuevo('object', AFormName) +
    '  Left = 0' + CRLF +
    '  Top = 0' + CRLF +
    CaptionDeDesignerNuevo(AFormName) +
    '  ClientHeight = 420' + CRLF +
    '  ClientWidth = 620' + CRLF +
    '  Color = clBtnFace' + CRLF +
    '  Font.Charset = DEFAULT_CHARSET' + CRLF +
    '  Font.Color = clWindowText' + CRLF +
    '  Font.Height = -12' + CRLF +
    '  Font.Name = ''Segoe UI''' + CRLF +
    '  Font.Style = []' + CRLF +
    '  TextHeight = 15' + CRLF +
    'end' + CRLF;
end;

function FmxFormPas(const AUnitName, AFormName: string; const AAncestro: string = '';
  const AUnidadDelAncestro: string = ''): string;
begin
  Result := UnidadDeDesignerNuevo(AUnitName, AFormName,
    '  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,' + CRLF +
    '  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs' + UsesDelAncestro(AUnidadDelAncestro),
    Herencia(AAncestro, ' = class(TForm)'), True, '', ExtDelDesigner(True));
end;

function FmxFormFmx(const AFormName: string): string;
begin
  Result :=
    RaizDeDesignerNuevo('object', AFormName) +
    '  Left = 0' + CRLF +
    '  Top = 0' + CRLF +
    CaptionDeDesignerNuevo(AFormName) +
    '  ClientHeight = 480' + CRLF +
    '  ClientWidth = 640' + CRLF +
    '  FormFactor.Width = 320' + CRLF +
    '  FormFactor.Height = 480' + CRLF +
    '  FormFactor.Devices = [Desktop]' + CRLF +
    '  DesignerMasterStyle = 0' + CRLF +
    'end' + CRLF;
end;

function VclFramePas(const AUnitName, AFrameName: string; const AAncestro: string = '';
  const AUnidadDelAncestro: string = ''): string;
begin
  Result := UnidadDeDesignerNuevo(AUnitName, AFrameName, USES_DE_DESIGNER_VCL + UsesDelAncestro(AUnidadDelAncestro),
    Herencia(AAncestro, ' = class(TFrame)'), False, '', ExtDelDesigner(False));
end;

function VclFrameDfm(const AFrameName: string): string;
begin
  Result :=
    RaizDeDesignerNuevo('object', AFrameName) +
    '  Left = 0' + CRLF +
    '  Top = 0' + CRLF +
    '  Width = 320' + CRLF +
    '  Height = 240' + CRLF +
    '  TabOrder = 0' + CRLF +
    'end' + CRLF;
end;

function FmxFramePas(const AUnitName, AFrameName: string; const AAncestro: string = '';
  const AUnidadDelAncestro: string = ''): string;
begin
  Result := UnidadDeDesignerNuevo(AUnitName, AFrameName,
    '  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,' + CRLF +
    '  FMX.Types, FMX.Graphics, FMX.Controls, FMX.Forms, FMX.Dialogs, FMX.StdCtrls' +
    UsesDelAncestro(AUnidadDelAncestro), Herencia(AAncestro, ' = class(TFrame)'), False, '', ExtDelDesigner(True));
end;

function FmxFrameFmx(const AFrameName: string): string;
begin
  Result :=
    RaizDeDesignerNuevo('object', AFrameName) +
    string.Join(CRLF, LineasDePropiedad('  ', 'Size.Width', [FlotanteFmx(320)])) + CRLF +
    string.Join(CRLF, LineasDePropiedad('  ', 'Size.Height', [FlotanteFmx(240)])) + CRLF +
    '  Size.PlatformDefault = False' + CRLF +
    'end' + CRLF;
end;

{ A data module is framework-neutral Pascal; only the class group differs
  (it tells the designer which control set the module belongs to). }
function DataModulePas(const AUnitName, AModuleName: string; AFmx: Boolean): string;
begin
  Result := UnidadDeDesignerNuevo(AUnitName, AModuleName, '  System.SysUtils, System.Classes',
    ' = class(TDataModule)', True,
    PseudoDirectivaGrupoDeClases(IfThen(AFmx, 'FMX.Controls.TControl', 'Vcl.Controls.TControl')),
    ExtDelDesigner(False)); // un data module, .dfm en los dos marcos
end;

function DataModuleDfm(const AModuleName: string): string;
begin
  Result :=
    RaizDeDesignerNuevo('object', AModuleName) +
    '  Height = 480' + CRLF +
    '  Width = 640' + CRLF +
    'end' + CRLF;
end;

{ Los ambitos de unidad que reparte el IDE en un proyecto nuevo, todos (los
  de todas las plataformas, los de la VCL y los de Windows), los mismos que
  escribe el .dproj de aqui: con ellos dcc encuentra Consts como Vcl.Consts. }
function AmbitosDeProyectoNuevo: TArray<string>;
begin
  Result := (AMBITOS_BASE + AMBITOS_VCL + AMBITOS_WIN32).Split([';'], TStringSplitOptions.ExcludeEmpty);
end;

{ ACabeza (el primer tramo de un nombre con puntos) es un espacio de nombres
  de la biblioteca: alguna de sus unidades cuelga de el, directamente
  (Vcl.Forms) o por un ambito (System.Generics.Collections, para Generics). }
function EsEspacioDeLaBiblioteca(const AUnidades: TArray<string>; const ACabeza: string): Boolean;
var
  Prefijos: TArray<string>;
begin
  // las claves de la biblioteca son ClaveDeIdentificador (V98 de la 1.23.1)
  Prefijos := [ClaveDeIdentificador(ACabeza) + '.'];
  for var S in AmbitosDeProyectoNuevo do
    Prefijos := Prefijos + [ClaveDeIdentificador(S + '.' + ACabeza) + '.'];
  for var U in AUnidades do
    for var P in Prefijos do
      if U.StartsWith(P) then
        Exit(True);
  Result := False;
end;

{ Why a syntactically valid identifier can still be a terrible unit name.
  Measured, field round 8: `delphi_create kind=unit name=begin` was accepted
  and the next build died with 17 cascading errors on the .dpr; `name=System`
  was accepted and quietly hijacked the RTL's own unit. The old check only
  asked "is this an identifier", which both of those pass. }
function BadUnitName(const AName: string): string;
var
  Unidades: TArray<string>;
  Head: string;
begin
  Result := '';
  // Ident(.Ident)*: dotted namespaces are legal Delphi (MyApp.Forms.Main);
  // EL identificador (Lsp.Pascal), con letras de cualquier alfabeto
  if not EsIdentificador(AName, True) then
    Exit(MsgFmt(SR_CREATE_BADNAME_FMT, [AName]));
  // every dotted segment must be clean, not just the whole thing: a reserved
  // word (the lexicon's list, Lsp.Pascal) in a .dpr uses clause is E2029
  for Head in AName.Split(['.']) do
    if EsPalabraReservada(Head) then
      Exit(MsgFmt(SR_CREATE_RESERVED_FMT, [Head, AName]));
  // El juez es la biblioteca que resuelve dcc (Lsp.Discovery), no una lista
  // (eran dos a mano, 28 unidades y 14 espacios, sin los componentes; V33 de
  // la 1.23): su nombre EXACTO - System, System.SysUtils, IdHTTP - tapa la
  // suya junto al proyecto...
  Unidades := UnidadesDeLaBiblioteca;
  if EnLaBiblioteca(Unidades, AName) then
    Exit(MsgFmt(SR_CREATE_RTLNAME_FMT, [AName, AName, AName]));
  // ...y colgar de uno de sus espacios de nombres es el mismo secuestro con
  // mas letras: name=System.SysUtils planto un System.SysUtils.pas vacio y
  // Exception dejo de existir (2026-08-25); Generics.Collections pasaba, por
  // el ambito System
  Head := PrimerTrozo(AName, ['.']);
  if AName.Contains('.') and EsEspacioDeLaBiblioteca(Unidades, Head) then
    Exit(MsgFmt(SR_CREATE_RTLNS_FMT, [AName, Head, Head]));
end;

function NotaDeNombreTapado(const AName, AFuente: string): string;
var
  Ambitos: TArray<string>;
  Por: string;
begin
  Result := '';
  // los ambitos con los que compila SU proyecto, por EL juez de un uses
  // (ResolutorDeUnidades: su DCC_Namespace). Con los de un VCL nuevo, la unit
  // Consts de una consola "tapaba" Vcl.Consts, y en esa consola "uses Consts"
  // no encuentra nada (F2613; V106 de la 1.23.1, medido con dcc)
  var R := ResolutorDeUnidades(AFuente);
  if R.Proyecto <> '' then
  begin
    Ambitos := R.Ambitos;
    Por := MsgFmt(SF_CREATE_AMBITOS_DEL_PROYECTO_FMT, [TPath.GetFileName(R.Proyecto)]);
  end
  else
  begin
    // suelta, sin proyecto: los de un VCL nuevo, el que mas tapa
    Ambitos := AmbitosDeProyectoNuevo;
    Por := MsgText(SF_CREATE_AMBITOS_DE_UN_VCL_NUEVO);
  end;
  for var S in Ambitos do
    if EnLaBiblioteca(R.Biblioteca, S + '.' + AName) then
      Exit(#10 + MsgFmt(SN_CREATE_NOMBRE_TAPADO_FMT, [AName, S + '.' + AName, Por, AName, S + '.' + AName]));
end;

function NombreDeProyectoNuevoDenegado(const AName: string): string;
begin
  if not EsIdentificador(AName) then
    Exit(MsgFmt(SR_CREATE_IDENTIFICADOR_NOMBRE_PROYECTO_FMT, [AName]));
  Result := BadUnitName(AName);
end;

function ProyectoQueYaExiste(const ADir, ANombre, AExtFuente: string): string;
begin
  Result := '';
  var Fuente := TPath.Combine(ADir, ANombre + AExtFuente);
  // el .dproj de su fuente: el nombrador de la casa
  if TFile.Exists(Fuente) or TFile.Exists(DprojDe(Fuente)) or
     TFile.Exists(TPath.Combine(ADir, ANombre + '.dpr')) or TFile.Exists(TPath.Combine(ADir, ANombre + '.dpk')) then
    Result := MsgFmt(SR_CREATE_YA_EXISTE_PROYECTO_FMT, [ANombre, ADir]);
end;

function CreateDelphiProject(const ADir, AName, AKind: string): string;
var
  Kind, Dir, Dpr, Dproj, MainUnit, MainForm, Clash: string;
  Files: TStringList;
begin
  Kind := SinMayusculas(AKind.Trim);
  if (Kind <> 'console') and (Kind <> 'vcl') and (Kind <> 'fmx') and (Kind <> 'package') and
     (Kind <> 'test') and (Kind <> 'library') then
    // The caller wrote "project-web": answering "console | vcl | fmx" sends
    // them to write kind=console, which is refused too. Name the values that
    // work (field round 10).
    Exit(MsgText(SR_CREATE_PROJECT_KIND));
  Result := NombreDeProyectoNuevoDenegado(AName);
  if Result <> '' then
    Exit;
  if ADir.Trim = '' then
    Exit(MsgText(SR_CREATE_NEED_DIR));
  // un PROYECTO nuevo va en una ruta absoluta: la relativa (que dir admite
  // dentro de un proyecto) se resolvia aqui contra la carpeta del proceso
  Result := RutaRelativaDenegada(ADir);
  if Result <> '' then
    Exit;

  Dir := TPath.GetFullPath(ADir);
  Result := WriteTargetDenied(Dir);
  if Result <> '' then
    Exit;
  Dpr := TPath.Combine(Dir, AName + IfThen(Kind = 'package', '.dpk', '.dpr'));
  Dproj := DprojDe(Dpr); // el .dproj de su .dpr/.dpk: el nombrador de la casa
  Result := ProyectoQueYaExiste(Dir, AName, TPath.GetExtension(Dpr));
  if Result <> '' then
    Exit;
  // All or nothing. The files used to be written one by one, so a collision
  // on the THIRD of them (the UMain.pas of a project already living in that
  // folder) left an orphan .dpr behind - pointing at somebody else's unit,
  // with no .dproj, and blocking the retry with "ya existe un proyecto".
  // Measured, field round 8. Every target is checked BEFORE anything is
  // written, and the folder is not even created when the answer is no.
  MainUnit := 'UMain';
  MainForm := 'FormMain';
  if Kind = 'test' then
    MainUnit := 'U' + AName; // el primer fixture, con el nombre del proyecto
  if (Kind <> 'console') and (Kind <> 'package') and (Kind <> 'library') then
  begin
    Clash := '';
    if TFile.Exists(TPath.Combine(Dir, MainUnit + '.pas')) then
      Clash := MainUnit + '.pas'
    // su designer por EL nombrador del par (Lsp.JuicioDeForms.DesignerDeUnidad: B19 de la 1.35)
    else if ((Kind = 'vcl') or (Kind = 'fmx')) and
            TFile.Exists(DesignerDeUnidad(TPath.Combine(Dir, MainUnit + '.pas'), Kind = 'fmx')) then
      Clash := TPath.GetFileName(DesignerDeUnidad(MainUnit + '.pas', Kind = 'fmx'));
    if Clash <> '' then
      Exit(MsgFmt(SR_CREATE_CLASH_FMT, [Clash, Dir, AName]));
  end;
  // ...y la PUERTA de cada fichero, tambien antes: uno que ya no cabe (GUARD-028)
  // dejaba escritos los de antes, medio proyecto (Z2#5 de la 1.35, medido: en una
  // carpeta de 222-226 caracteres quedaban P.dpr y P.dproj)
  var Destinos: TArray<string> := [Dpr, Dproj];
  if not TFile.Exists(TPath.Combine(Dir, '.gitignore')) then
    Destinos := Destinos + [TPath.Combine(Dir, '.gitignore')];
  if (Kind = 'test') or (Kind = 'vcl') or (Kind = 'fmx') then
    Destinos := Destinos + [TPath.Combine(Dir, MainUnit + '.pas')];
  if (Kind = 'vcl') or (Kind = 'fmx') then
    Destinos := Destinos + [DesignerDeUnidad(TPath.Combine(Dir, MainUnit + '.pas'), Kind = 'fmx')];
  for var Destino in Destinos do
  begin
    Result := WriteTargetDenied(Destino);
    if Result <> '' then
      Exit;
  end;
  CrearCarpeta(Dir);

  Files := TStringList.Create;
  try
    if Kind = 'package' then
    begin
      // Un paquete RUNTIME propio: requires rtl y sin contains (una clausula
      // contains vacia no es legal; la primera kind=unit la escribe). Ni se
      // instala ni se registra en el IDE: se compila a BPL+DCP en su carpeta.
      // Hermes, bateria 1.2 caso 1 (2026-09-23): sin esto un agente no podia
      // empezar un paquete propio.
      WriteNewFile(Dpr,
        'package ' + AName + ';' + CRLF + CRLF +
        '{$R *.res}' + CRLF +
        '{$IMPLICITBUILD ON}' + CRLF + CRLF +
        'requires' + CRLF +
        '  ' + REQUIRES_DEL_PAQUETE_NUEVO + ';' + CRLF + CRLF +
        'end.' + CRLF);
      WriteNewFile(Dproj,
        DprojTemplate(AName, NewGuidStr, 'Package', FRAMEWORK_TYPE_NINGUNO, '', '', ''));
      Files.Add(AName + '.dpk');
      Files.Add(TPath.GetFileName(Dproj));
    end
    else if Kind = 'console' then
    begin
      // {$R *.res} como en la plantilla de consola del IDE (la que lleva
      // delphicoreide370.bpl, medido el 17-oct-2026): sin el, el recurso que
      // genera el build (la version, el icono) no entraba en el exe.
      WriteNewFile(Dpr,
        'program ' + AName + ';' + CRLF + CRLF +
        '{$APPTYPE CONSOLE}' + CRLF + CRLF +
        '{$R *.res}' + CRLF + CRLF +
        'uses' + CRLF +
        '  System.SysUtils;' + CRLF + CRLF +
        'begin' + CRLF +
        '  try' + CRLF +
        '    Writeln(''' + AName + ' running'');' + CRLF +
        '  except' + CRLF +
        '    on E: Exception do' + CRLF +
        '      Writeln(E.ClassName, '': '', E.Message);' + CRLF +
        '  end;' + CRLF +
        'end.' + CRLF);
      WriteNewFile(Dproj,
        DprojTemplate(AName, NewGuidStr, 'Console', FRAMEWORK_TYPE_NINGUNO, '', '', ''));
      Files.Add(AName + '.dpr');
      Files.Add(TPath.GetFileName(Dproj));
    end
    else if Kind = 'library' then
    begin
      // Una DLL como la crea el IDE de la 37.0 (medido el 8-nov-2026): library,
      // la nota de ShareMem (en corto), System.SysUtils y System.Classes, su
      // recurso y un bloque vacio; lo que exporta va en una clausula exports
      WriteNewFile(Dpr,
        'library ' + AName + ';' + CRLF + CRLF +
        '{ Exported routines that pass strings need ShareMem as the first unit of' + CRLF +
        '  this library and of the program that loads it, or PChar/ShortString' + CRLF +
        '  parameters instead. }' + CRLF + CRLF +
        'uses' + CRLF +
        '  System.SysUtils,' + CRLF +
        '  System.Classes;' + CRLF + CRLF +
        '{$R *.res}' + CRLF + CRLF +
        'begin' + CRLF +
        'end.' + CRLF);
      WriteNewFile(Dproj,
        DprojTemplate(AName, NewGuidStr, 'Library', FRAMEWORK_TYPE_NINGUNO, '', '', ''));
      Files.Add(AName + '.dpr');
      Files.Add(TPath.GetFileName(Dproj));
    end
    else if Kind = 'test' then
    begin
      // Un proyecto de TEST: el runner DUnitX de consola que el IDE genera
      // con su asistente, y el primer fixture ya registrado, verde al nacer.
      // DUnitX viene con RAD Studio (Library Path): no se instala nada.
      // Hermes se quedo sin saber montarlo (test 27, 22-sep-2026) y el
      // esqueleto viajo por nota; ahora lo escribe la tool y delphi_test
      // lo reconoce (usa DUnitX) y lo corre. Sale con ExitCode 1 si algo
      // falla: el veredicto de delphi_test no depende de leer la consola.
      // CheckCommandLine es lo que lee --run: sin el, el filter de
      // delphi_test corria TODOS los tests (quinta revision).
      // STRONGLINKTYPES + UseRTTI, como el runner del asistente DUnitX del IDE
      // (el juez, creado por David el 11-nov-2026): un [TestFixture] que nadie
      // registra corre igual. Sin ellos no corria y el run decia pass con un
      // test menos (A6 de la 1.29.1). Lo demas del suyo no: su except deja
      // ExitCode 0, su XML de NUnit volveria en files y su consola es verbosa
      WriteNewFile(Dpr,
        'program ' + AName + ';' + CRLF + CRLF +
        '{$APPTYPE CONSOLE}' + CRLF +
        '{$STRONGLINKTYPES ON}' + CRLF + CRLF +
        'uses' + CRLF +
        '  System.SysUtils,' + CRLF +
        '  DUnitX.TestFramework,' + CRLF +
        '  DUnitX.Loggers.Console,' + CRLF +
        '  ' + EntradaDelUses(MainUnit, MainUnit + '.pas', '', '') + ';' + CRLF + CRLF +
        'var' + CRLF +
        '  Runner: ITestRunner;' + CRLF +
        '  Logger: ITestLogger;' + CRLF +
        '  Results: IRunResults;' + CRLF + CRLF +
        'begin' + CRLF +
        '  try' + CRLF +
        '    // ' + ARG_FILTRO_DEL_RUNNER + '<filter> (delphi_test''s filter) is read here' + CRLF +
        '    TDUnitX.CheckCommandLine;' + CRLF +
        '    Runner := TDUnitX.CreateRunner;' + CRLF +
        '    // every [TestFixture] runs, registered or not' + CRLF +
        '    Runner.UseRTTI := True;' + CRLF +
        '    Logger := TDUnitXConsoleLogger.Create(True);' + CRLF +
        '    Runner.AddLogger(Logger);' + CRLF +
        '    Results := Runner.Execute;' + CRLF +
        '    if not Results.AllPassed then' + CRLF +
        '      ExitCode := 1;' + CRLF +
        '  except' + CRLF +
        '    on E: Exception do' + CRLF +
        '    begin' + CRLF +
        '      Writeln(E.ClassName, '': '', E.Message);' + CRLF +
        '      ExitCode := 2;' + CRLF +
        '    end;' + CRLF +
        '  end;' + CRLF +
        'end.' + CRLF);
      WriteNewFile(TPath.Combine(Dir, MainUnit + '.pas'),
        'unit ' + MainUnit + ';' + CRLF + CRLF +
        'interface' + CRLF + CRLF +
        'uses' + CRLF +
        '  DUnitX.TestFramework;' + CRLF + CRLF +
        'type' + CRLF +
        '  [TestFixture]' + CRLF +
        '  T' + AName + ' = class' + CRLF +
        '  public' + CRLF +
        '    [Test]' + CRLF +
        '    procedure Skeleton;' + CRLF +
        '  end;' + CRLF + CRLF +
        'implementation' + CRLF + CRLF +
        'procedure T' + AName + '.Skeleton;' + CRLF +
        'begin' + CRLF +
        '  Assert.AreEqual(4, 2 + 2, ''the test project skeleton runs'');' + CRLF +
        'end;' + CRLF + CRLF +
        'initialization' + CRLF +
        '  TDUnitX.RegisterTestFixture(T' + AName + ');' + CRLF + CRLF +
        'end.' + CRLF);
      WriteNewFile(Dproj,
        DprojTemplate(AName, NewGuidStr, 'Console', FRAMEWORK_TYPE_NINGUNO, MainUnit, '', '', True));
      Files.Add(AName + '.dpr');
      Files.Add(TPath.GetFileName(Dproj));
      Files.Add(MainUnit + '.pas');
    end
    else
    begin
      MainUnit := 'UMain';
      MainForm := 'FormMain';
      if Kind = 'vcl' then
      begin
        WriteNewFile(Dpr,
          'program ' + AName + ';' + CRLF + CRLF +
          'uses' + CRLF +
          '  Vcl.Forms,' + CRLF +
          '  ' + EntradaDelUses(MainUnit, MainUnit + '.pas', MainForm, '') + ';' + CRLF + CRLF +
          '{$R *.res}' + CRLF + CRLF +
          'begin' + CRLF +
          '  Application.Initialize;' + CRLF +
          '  Application.MainFormOnTaskbar := True;' + CRLF +
          '  ' + LineaCreateForm(ClaseDeRaiz(MainForm), MainForm) + CRLF +
          '  Application.Run;' + CRLF +
          'end.' + CRLF);
        WriteNewFile(TPath.Combine(Dir, MainUnit + '.pas'), VclFormPas(MainUnit, MainForm));
        WriteNewFile(DesignerDeUnidad(TPath.Combine(Dir, MainUnit + '.pas'), False), VclFormDfm(MainForm));
        WriteNewFile(Dproj,
          DprojTemplate(AName, NewGuidStr, 'Application', FRAMEWORK_TYPE_VCL, MainUnit, MainForm, 'dfm'));
      end
      else // fmx
      begin
        WriteNewFile(Dpr,
          'program ' + AName + ';' + CRLF + CRLF +
          'uses' + CRLF +
          '  System.StartUpCopy,' + CRLF +
          '  FMX.Forms,' + CRLF +
          '  ' + EntradaDelUses(MainUnit, MainUnit + '.pas', MainForm, '') + ';' + CRLF + CRLF +
          '{$R *.res}' + CRLF + CRLF +
          'begin' + CRLF +
          '  Application.Initialize;' + CRLF +
          '  ' + LineaCreateForm(ClaseDeRaiz(MainForm), MainForm) + CRLF +
          '  Application.Run;' + CRLF +
          'end.' + CRLF);
        WriteNewFile(TPath.Combine(Dir, MainUnit + '.pas'), FmxFormPas(MainUnit, MainForm));
        WriteNewFile(DesignerDeUnidad(TPath.Combine(Dir, MainUnit + '.pas'), True), FmxFormFmx(MainForm));
        WriteNewFile(Dproj,
          DprojTemplate(AName, NewGuidStr, 'Application', FRAMEWORK_TYPE_FMX, MainUnit, MainForm, 'fmx'));
      end;
      Files.Add(AName + '.dpr');
      Files.Add(TPath.GetFileName(Dproj));
      Files.Add(MainUnit + '.pas');
      Files.Add(DesignerDeUnidad(MainUnit + '.pas', Kind = 'fmx'));
    end;

    // A basic .gitignore so the first commit stays clean of build artifacts
    // and tool backups; the agent may edit it later with delphi_textedit.
    if not TFile.Exists(TPath.Combine(Dir, '.gitignore')) then
    begin
      { Esta lista y la del propio repo del servidor son la misma cosa escrita
        dos veces, y se habian separado: aqui faltaban los .map -decenas de MB
        en un proyecto de verdad, y ademas publican la disposicion de simbolos-
        junto con los .drc, los .rsm, los binarios y las carpetas de salida que
        no son Win32/Win64. Lo vio David el 2026-09-21 mirando esta misma linea
        ("donde has dejado los maps?"). Si se anade algo aqui, va tambien al
        .gitignore del repo, y al reves. }
      // la carpeta de salida de CADA plataforma (IDE_OUTPUT_DEFAULT,
      // .\$(Platform)\$(Config)): nombraba 6 de las 13 a mano, y tras un
      // add-platform OSXARM64 o Win64x su binario entraba en el primer
      // commit (V213 de la 1.23.1)
      var Salidas := '';
      for var Pl in PlataformasConocidas do
        Salidas := Salidas + Pl + '/' + CRLF;
      WriteNewFile(TPath.Combine(Dir, '.gitignore'),
        'Compiled/' + CRLF + Salidas + 'Debug/' + CRLF + 'Release/' + CRLF +
        '*.dcu' + CRLF + '*.dcp' + CRLF + '*.bpl' + CRLF +
        '*.exe' + CRLF + '*.dll' + CRLF +
        '*.map' + CRLF + '*.drc' + CRLF + '*.rsm' + CRLF +
        '*.local' + CRLF + '*.identcache' + CRLF + '*.projdata' + CRLF +
        '*.tvsconfig' + CRLF + '*.stat' + CRLF + '*.~*' + CRLF +
        TrashFolderName + '/' + CRLF + TempFolderName + '/' + CRLF +
        CARPETA_HISTORIA_DEL_IDE + '/' + CRLF + CARPETA_RECUPERACION_DEL_IDE + '/' + CRLF +
        '*-deploy.zip' + CRLF + '*.delphilsp.json' + CRLF);
      Files.Add('.gitignore');
    end;

    // la codificacion de lo escrito, MEDIDA (EtiquetaEnDisco): la de su fuente
    // principal, y la de la unidad y el form cuando es otra
    var EncPrincipal := EtiquetaEnDisco(Dpr);
    var NotaEnc := '';
    var Unidad := TPath.Combine(Dir, MainUnit + '.pas');
    if (Kind <> 'console') and (Kind <> 'library') and (Kind <> 'package') and
       (EtiquetaEnDisco(Unidad) <> EncPrincipal) then
      NotaEnc := MsgFmt(SF_CREATE_ENC_FICHERO_FMT, [TPath.GetFileName(Unidad), EtiquetaEnDisco(Unidad)]);
    // el form de su unidad, el que exista (DesignersDeUnidad: LAS extensiones de un designer)
    if (Kind = 'vcl') or (Kind = 'fmx') then
      for var Form in DesignersDeUnidad(Unidad) do
        if TFile.Exists(Form) then
        begin
          if EtiquetaEnDisco(Form) <> EncPrincipal then
            NotaEnc := NotaEnc + MsgFmt(SF_CREATE_FORM_ENC_FMT, [EtiquetaEnDisco(Form)]);
          Break;
        end;
    Result := MsgFmt(SK_CREATE_CREADO_PROYECTO_FMT,
      [AName, Kind, Dir, string.Join(', ', Files.ToStringArray), EncPrincipal, NotaEnc,
       IfThen(Kind = 'package', #10 + MsgText(SN_CREATE_PACKAGE_NOTE),
         IfThen(Kind = 'test', #10 + MsgFmt(SN_CREATE_TEST_NOTE_FMT, [AName, MainUnit]), ''))]) + NotaDeNombreTapado(AName, Dproj);
  finally
    Files.Free;
  end;
end;

{ Which framework a project belongs to, read from its own source ('vcl',
  'fmx', or '' when it cannot be told). The .dpr says it plainly in its uses
  clause, and the .dpr is the file a new form gets registered in. Un paquete
  lo dice en su requires: fmx o vcl, los paquetes del marco (se juzgaba como
  un programa y un form en un paquete salia "de consola": P9 de la segunda
  revision de la 1.17.0). }
function ProjectFramework(const APath: string): string;
var
  Dpr, Txt, Enc: string;
  Requiere: TArray<string>;
  Ini, Largo: Integer;
begin
  Result := '';
  Dpr := FuentePrincipalDe(APath);
  if not TFile.Exists(Dpr) then
    Exit;
  try
    Txt := PatchLoadText(Dpr, Enc);
  except
    Exit;
  end;
  // las UNIDADES del uses, por EL lector (Lsp.PascalDecl): una regex sobre el
  // texto crudo tomaba un 'FMX.Forms' de un comentario (medido el 10-oct-2026:
  // un VCL con '// antes era FMX: FMX.Forms...' se tomaba por FMX y
  // delphi_create negaba su form VCL, CREATE-017)
  var U := LeeFuentePascal(Txt);
  try
    for var N in U.UsesInterface + U.UsesImplementation do
      if SameText(N, 'FMX.Forms') then
        Exit(MARCO_FMX)
      else if SameText(N, 'Vcl.Forms') then
        Result := MARCO_VCL;
  finally
    U.Free;
  end;
  if Result <> '' then
    Exit;
  // ...y si el uses no lo dice (unit scope names: 'uses Forms'), lo que el
  // IDE guarda en su .dproj, el juez que ya mira el modulo de datos aqui
  // abajo: daba '' y un CREATE-016 'de consola' falso (revisor 7, B6)
  var Fw := ReadDproj(DprojDe(Dpr)).FrameworkType;
  if SameText(Fw, FRAMEWORK_TYPE_FMX) then
    Exit(MARCO_FMX);
  if SameText(Fw, FRAMEWORK_TYPE_VCL) then
    Exit(MARCO_VCL);
  if ClausulaRequires(Txt, Requiere, Ini, Largo) then
    for var R in Requiere do
      // los paquetes del marco por su nombre de paquete (fmx.bpl, vcl.bpl)
      if SameText(R, 'fmx') then
        Exit(MARCO_FMX)
      else if SameText(R, 'vcl') then
        Result := MARCO_VCL;
end;

{ DONDE CAE LO QUE SE CREA DENTRO DE UN PROYECTO: la estructura de carpetas la
  decide el programador (o el agente), no el scaffolder. Hasta la v1.0.14 una
  unit, un form, un frame o un data module caian SIEMPRE junto al .dpr, y el
  "dir" que un agente pasaba de forma natural se IGNORABA EN SILENCIO - la
  respuesta decia "CREADA" con la unit en otro sitio (medido en vivo el
  2026-09-21; el 25-ago ya se habia visto a los agentes pasarlo, y entonces
  solo se mejoro el mensaje). David: "tenemos que poder hacer una estructura
  de subcarpetas a gusto del programador", y "tienen que ser carpetas dentro
  de la jaula".

  ASubDir es RELATIVO a la carpeta del proyecto, con los niveles que se
  quiera (Dominio\Modelos\Dto), o la ruta ABSOLUTA de una carpeta dentro de
  ella, que cuenta por su parte relativa (1.31.1). QUE es una carpeta relativa valida no se
  decide aqui: lo decide ValidOutputFolder (Lsp.Dproj), la misma regla de
  set-output - sin unidad, sin absolutas, sin ".." y con su lista blanca de
  caracteres, porque esta ruta acaba escrita en el DCCReference del .dproj y
  en el in '..' del .dpr. La primera version de esta funcion la reescribia a
  mano y SIN la lista blanca: habria reabierto la inyeccion R5-B. Aqui solo
  queda lo propio: colgarla del proyecto y pasar la jaula - PathDenied mide
  con RealPath, asi que un junction dentro del proyecto tampoco sirve para
  salirse. La usan las DOS gemelas (unit y form/frame/datamodule); registrar
  lo hace AddProjectUnit, que ya componia bien el in 'sub\X.pas'. }
function CarpetaEnElProyecto(const ADprPath, ASubDir: string;
  out ADir: string): string;
var
  S, Sub: string;
begin
  Result := '';
  ADir := TPath.GetDirectoryName(TPath.GetFullPath(ADprPath));
  Sub := ASubDir.Trim;
  if Sub = '' then
    Exit;
  // un dir ABSOLUTO que es la carpeta del proyecto, o esta dentro, es esa carpeta
  // dicha de otra forma: vale su parte relativa, que juzga ValidOutputFolder como
  // a cualquiera. En el arnes de 92 preguntas de Hermes con qwen3.8-flash-next
  // (5-dic-2026) 8 mandaron como dir la carpeta del proyecto ENTERA (en las 6
  // legibles, exactamente ella), y CREATE-001 costaba una llamada y entraba en su
  // cortacircuitos. Fuera del proyecto sigue siendo CREATE-001. Por EL juez que
  // corta lo que juzgo (TrozoBajo), en la forma larga de los dos; cortaba a mano
  // (revisor del paisaje de la 1.31.1)
  var Trozo: string;
  var Dentro: Boolean;
  // una ruta que no se deja parsear (FormaLarga lanza con caracteres invalidos) no
  // esta dentro: sigue a ValidOutputFolder, que dice CREATE-001 (revisores de la 1.31.1)
  try
    Dentro := EsRutaAbsoluta(Sub) and TrozoBajo(FormaLarga(ADir), FormaLarga(Sub), Trozo);
  except
    Dentro := False;
  end;
  if Dentro then
  begin
    Sub := SinBarraFinal(Trozo); // LA forma (Lsp.NetDrives)
    if Sub = '' then
      Exit; // la carpeta del proyecto misma: dir vacio
  end;
  if not ValidOutputFolder(Sub, S) then
    Exit(MsgFmt(SR_CREATE_SUBDIR_REL_FMT, [ASubDir]));
  ADir := TPath.Combine(ADir, S);
  Result := WriteTargetDenied(ADir); // jaula + carpetas muertas, UNA puerta
end;

{ El form de un heredado, lo que el IDE escribe en uno nuevo: inherited, y en
  una form su Caption (su .pas es el esqueleto de su marco con la clase y la
  unidad del ancestro, por parametro). }
function FormHeredado(const AFormName: string; AEsFrame: Boolean): string;
begin
  Result := RaizDeDesignerNuevo('inherited', AFormName);
  if not AEsFrame then
    Result := Result + CaptionDeDesignerNuevo(AFormName);
  Result := Result + 'end' + CRLF;
end;

{ El "project" de una llamada de delphi_create, antes de escribir nada: la
  puerta de escribir, que sea un PROYECTO (con un .txt se creaban el .pas y el
  .dfm y luego no se podian registrar) y que exista. Eran tres copias, y la
  del include no preguntaba si era un proyecto: con un .gitignore creaba el
  .inc y callaba (revisor del paisaje de la 1.28, J6). }
function ProyectoDeLaLlamada(const ADprPath: string): string;
begin
  Result := WriteTargetDenied(ADprPath);
  if Result <> '' then
    Exit;
  // (una carpeta: lo que lleva dentro, NoEsProyecto; D12 de la 1.33)
  Result := NoEsProyecto(ADprPath, ADprPath);
  if Result <> '' then
    Exit;
  if not TFile.Exists(ADprPath) then
    // una carpeta, o ...\X.dproj con el proyecto en ...\X\: los nombra (D12 de la 1.33)
    Exit(NoEsFichero(ADprPath, MsgFmt(SR_CREATE_NO_EXISTE_PROYECTO_FMT, [ADprPath]), DPROJ_EXTS));
end;

function CreateDelphiForm(const ADprPath, AUnitName, AFormName, AKind: string;
  const ASubDir, AAncestro: string; AAutoCreate: Boolean): string;
var
  Kind, Dir, FormName, PasPath, DesignerExt, Have, Want, FrameworkNote: string;
  Fmx: Boolean;
  Ancestro: TFormDelProyecto;
begin
  Kind := SinMayusculas(AKind.Trim);
  if (Kind <> 'vcl') and (Kind <> 'fmx') and (Kind <> 'frame-vcl') and
     (Kind <> 'frame-fmx') and (Kind <> 'datamodule') then
    Exit(MsgText(SR_CREATE_KIND_DEBE_SER_FORM));
  // sin project, la puerta de escribir contestaba su GUARD-018 generico ("no
  // path given"): lo que falta es el proyecto (Opus en Hermes, 1.22.1)
  if ADprPath.Trim = '' then
    Exit(MsgText(SR_CREATE_FORM_NEED_PROJECT));
  Result := ProyectoDeLaLlamada(ADprPath);
  if Result <> '' then
    Exit;
  Result := BadUnitName(AUnitName);
  if Result <> '' then
    Exit;
  // A form of the OTHER framework used to be accepted silently, which put an
  // FMX form and its Application.CreateForm inside a .dpr that uses Vcl.Forms
  // (field round 8). The project says which one it is in its own uses clause.
  if Kind <> 'datamodule' then
  begin
    Have := ProjectFramework(ADprPath);
    Want := MarcoDe(Kind.EndsWith('fmx'));
    if (Have <> '') and (Have <> Want) then
      Exit(MsgFmt(SR_CREATE_FRAMEWORK_FMT,
        [AKind, TPath.GetFileName(ADprPath), UpperCase(Have)]));
    // A CONSOLE project has no framework at all, so the mismatch check above
    // says nothing - and a form went in without a word (field round 10). It
    // compiles; it just never shows, because there is no Application to run
    // it. Allowed, because turning a console project into a GUI one is a
    // real thing to do, but never silently.
    // (un paquete no tiene Application ni lo necesita: su form lo crea quien
    // lo usa)
    // un paquete por su cabecera, como lo compila dcc (EsFuenteDePaquete,
    // A30); sin fuente que leer no hay nota: el registro dira lo suyo
    var EncDpr: string;
    if (Have = '') and TFile.Exists(FuentePrincipalDe(ADprPath)) and
       not EsFuenteDePaquete(PatchLoadText(FuentePrincipalDe(ADprPath), EncDpr)) then
      FrameworkNote := MsgText(SN_CREATE_CONSOLE_FORM);
  end;
  FormName := AFormName.Trim;
  if FormName = '' then
  begin
    if Kind.StartsWith('frame') then
      FormName := 'Frame' + AUnitName
    else if Kind = 'datamodule' then
      FormName := 'DM' + AUnitName
    else
      FormName := 'Form' + AUnitName;
  end;
  if TRegEx.IsMatch(FormName, '\A' + PATRON_NOMBRE_TIPO) then
    FormName := FormName.Substring(1); // the T prefix goes on the class only
  // un nombre NUEVO, la regla entera (EsNombreNuevo): Begin pasaba y la unit
  // salia con "Begin: TBegin", que no compila (A23 de la 1.23)
  if not EsNombreNuevo(FormName) then
    Exit(MsgFmt(SR_CREATE_IDENTIFICADOR_FORM_FMT, [FormName]));

  Result := CarpetaEnElProyecto(ADprPath, ASubDir, Dir);
  if Result <> '' then
    Exit;
  PasPath := TPath.Combine(Dir, AUnitName + '.pas');
  if TFile.Exists(PasPath) then
    Exit(MsgFmt(SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT, [PasPath]));
  // ...y su designer: un .dfm/.fmx que ya estaba hacia saltar el SEGUNDO
  // WriteNewFile con el .pas ya escrito (sexta revision). Todo se mira
  // ANTES de escribir nada, como en CreateDelphiProject.
  // (el de un data module es .dfm en los dos marcos; UNA vez: se escogia otra vez al escribir)
  var DesignerFmx := MatchText(Kind, ['fmx', 'frame-fmx']);
  DesignerExt := ExtDelDesigner(DesignerFmx);
  if TFile.Exists(DesignerDeUnidad(PasPath, DesignerFmx)) then
    Exit(MsgFmt(SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT, [DesignerDeUnidad(PasPath, DesignerFmx)]));
  // el ancestro: del proyecto, por su raiz, y del tipo que se crea
  var Heredado := AAncestro.Trim <> '';
  if Heredado then
  begin
    var Candidatos := FormsDeLasClases(FuentePrincipalDe(ADprPath), [AAncestro.Trim], DesignerExt);
    if Length(Candidatos) = 0 then
      Exit(MsgFmt(SR_CREATE_ANCESTRO_NO_ESTA_FMT, [AAncestro.Trim, TPath.GetFileName(ADprPath)]));
    Ancestro := Candidatos[0];
    var Raiz := RaizDeDesigner(Ancestro.Designer);
    if (Raiz <> rdDesconocida) and ((Raiz = rdModulo) or ((Raiz = rdFrame) <> Kind.StartsWith('frame'))) then
      Exit(MsgFmt(SR_CREATE_ANCESTRO_OTRA_RAIZ_FMT, [Ancestro.Clase, AKind]));
  end;

  // TODO O NADA (quinta revision): si el registro no se puede (o lanza: un
  // .dproj que otro proceso tiene abierto), el par creado se quita. Quedaba
  // creado, la respuesta decia "repite" y repetir chocaba con "ya existe".
  var FotoCrea: TFotoDeFicheros;
  FotoCrea.Toma([PasPath, DesignerDeUnidad(PasPath, False), DesignerDeUnidad(PasPath, True)]);
  // 1) the pair of files - y si uno de los dos no se puede escribir (un
  // disco, un permiso), el otro no se queda: la misma foto lo deshace
  try
  if Kind = 'vcl' then
  begin
    if Heredado then
    begin
      WriteNewFile(PasPath, VclFormPas(AUnitName, FormName, Ancestro.Clase, Ancestro.Unidad));
      WriteNewFile(DesignerDeUnidad(PasPath, False), FormHeredado(FormName, False));
    end
    else
    begin
      WriteNewFile(PasPath, VclFormPas(AUnitName, FormName));
      WriteNewFile(DesignerDeUnidad(PasPath, False), VclFormDfm(FormName));
    end;
  end
  else if Kind = 'fmx' then
  begin
    if Heredado then
    begin
      WriteNewFile(PasPath, FmxFormPas(AUnitName, FormName, Ancestro.Clase, Ancestro.Unidad));
      WriteNewFile(DesignerDeUnidad(PasPath, True), FormHeredado(FormName, False));
    end
    else
    begin
      WriteNewFile(PasPath, FmxFormPas(AUnitName, FormName));
      WriteNewFile(DesignerDeUnidad(PasPath, True), FmxFormFmx(FormName));
    end;
  end
  else if Kind = 'frame-vcl' then
  begin
    if Heredado then
    begin
      WriteNewFile(PasPath, VclFramePas(AUnitName, FormName, Ancestro.Clase, Ancestro.Unidad));
      WriteNewFile(DesignerDeUnidad(PasPath, False), FormHeredado(FormName, True));
    end
    else
    begin
      WriteNewFile(PasPath, VclFramePas(AUnitName, FormName));
      WriteNewFile(DesignerDeUnidad(PasPath, False), VclFrameDfm(FormName));
    end;
  end
  else if Kind = 'frame-fmx' then
  begin
    if Heredado then
    begin
      WriteNewFile(PasPath, FmxFramePas(AUnitName, FormName, Ancestro.Clase, Ancestro.Unidad));
      WriteNewFile(DesignerDeUnidad(PasPath, True), FormHeredado(FormName, True));
    end
    else
    begin
      WriteNewFile(PasPath, FmxFramePas(AUnitName, FormName));
      WriteNewFile(DesignerDeUnidad(PasPath, True), FmxFrameFmx(FormName));
    end;
  end
  else
  begin
    // data module: the designer file is a .dfm on BOTH frameworks
    // EL juez del marco, el del form y el frame (uses, FrameworkType,
    // requires): un paquete FMX sin FrameworkType recibia el de la VCL (V214)
    Fmx := ProjectFramework(ADprPath) = MARCO_FMX;
    WriteNewFile(PasPath, DataModulePas(AUnitName, FormName, Fmx));
    WriteNewFile(DesignerDeUnidad(PasPath, False), DataModuleDfm(FormName));
  end;
  except
    on E: Exception do
    begin
      // la negativa de WriteNewFile, tal cual; si no, la excepcion
      var Causa := E.Message;
      if not EsFallo(Causa) then
        Causa := MsgExcepcion(E.ClassName, E.Message);
      Exit(FotoCrea.Deshaz(Causa, E.Message));
    end;
  end;

  // 2) register in the .dpr (uses + CreateForm) and the .dproj (DCCReference),
  // diciendo lo que es su raiz: la acaba de escribir este (sin esperar a la
  // tabla que la juzgaria)
  // (las mismas ramas que el par de arriba: lo que no es form ni frame es el
  // data module)
  var Raiz := rdModulo;
  if MatchText(Kind, ['vcl', 'fmx']) then
    Raiz := rdForm
  else if MatchText(Kind, ['frame-vcl', 'frame-fmx']) then
    Raiz := rdFrame;
  try
    Result := AddProjectUnit(ADprPath, PasPath, Raiz, AAutoCreate);
  except
    on E: Exception do
      Result := MsgExcepcion(E.ClassName, E.Message);
  end;
  if EsFallo(Result) then
  begin
    Result := FotoCrea.Deshaz(MsgConCausa(SR_CREATE_CREADOS_NO_REGISTRADOS_FMT, Result,
      [AUnitName, DesignerExt, Result]), Result);
  end
  else
    Result := MsgFmt(SK_CREATE_CREADO_FORM_FMT,
      [IfThen(Kind.StartsWith('frame'), MsgText(SF_CREATE_CLASE_FRAME), IfThen(Kind = 'datamodule', MsgText(SF_CREATE_CLASE_DATA_MODULE), MsgText(SF_CREATE_CLASE_FORM))),
       AUnitName, FormName, Kind, AUnitName + DesignerExt, Result,
       IfThen(FrameworkNote <> '', #10 + FrameworkNote, '')]) + NotaDeNombreTapado(AUnitName, ADprPath);
end;

{ Como nace un fuente que se acaba de escribir, lo que dice la respuesta de
  delphi_create: LA etiqueta de su codificacion, MEDIDA del disco
  (Lsp.Deteccion.EtiquetaDeLosBytes; la decide el escritor, no la plantilla),
  y el nombre de su salto. Lo decia la creacion de units de delphi_edit,
  retirada en la 1.28 (B10): delphi_create no lo decia. }
procedure ComoNacio(const ARuta, ABody: string; out AEnc, ASalto: string);
begin
  AEnc := EtiquetaEnDisco(ARuta);
  ASalto := NombreDelSalto(SaltoDominante(ABody));
end;

{ El fuente de una unit: el content del agente, comprobado (su `unit X;` es
  el nombre, acaba en `end.`) y con el salto ASalto; sin content, el esqueleto vacio. ''
  en ABody y el motivo en el resultado si no vale. UNA regla para la unit de
  un proyecto y para la suelta. }
function CuerpoDeUnit(const AUnitName, AContent, ASalto: string; out ABody: string): string;
begin
  Result := '';
  ABody := AContent;
  if ABody.Trim <> '' then
  begin
    // la regla del content (Lsp.Patch.ContenidoDeUnitNoValido)
    Result := ContenidoDeUnitNoValido(AUnitName, ABody);
    if Result <> '' then
      Exit;
    ABody := TextoQueNace(ABody, ASalto);
  end
  else
    ABody := EsqueletoDeUnit(AUnitName, ASalto);
end;

{ Un fuente SUELTO en una carpeta ABSOLUTA de la jaula, que ningun proyecto
  lista todavia: una unit que comparten dos programas desde ramas IFDEF de
  sus uses, o un .inc. No habia tool para crearlo (el muro del 26-sep-2026:
  delphi_textedit rechaza las extensiones Delphi y kind=unit exigia
  proyecto). Misma puerta, mismo escritor y la misma codificacion que todo lo
  que crea el scaffolder; jamas sobreescribe. }
function CreaFuenteSuelto(const ADir, ANombre, AExt, ABody: string; out ARuta: string): string;
begin
  ARuta := '';
  // una unidad virtual que esta sesion no sirve: CFG-006 por su juez, no "dir tiene que ser absoluta"
  if ADir.Trim <> '' then
  begin
    Result := UnidadNoServidaDenegada(ADir.Trim);
    if Result <> '' then
      Exit;
  end;
  if (ADir.Trim = '') or not EsRutaAbsoluta(ADir.Trim) then
    Exit(MsgText(SR_CREATE_SUELTO_DIR));
  // aqui se juzga el FICHERO, con EL juez de un nombre suelto; el nombre de
  // una UNIT lo juzga quien crea la unit (BadUnitName). Un .inc es un fichero
  // que {$I} nombra: mis-defs.inc o Vcl.Defs.inc se negaban como units
  // (revisor del paisaje de la 1.29, B5)
  if not EsNombreSueltoEn(TPath.GetFullPath(ADir.Trim), ANombre + AExt) then
    Exit(MsgFmt(SR_CREATE_SUELTO_NOMBRE_FMT, [ANombre]));
  ARuta := TPath.Combine(TPath.GetFullPath(ADir.Trim), ANombre + AExt);
  Result := WriteTargetDenied(ARuta);
  if Result <> '' then
    Exit;
  if TFile.Exists(ARuta) then
    Exit(MsgFmt(SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT, [ARuta]));
  WriteNewFile(ARuta, ABody);
end;

function CreateDelphiUnit(const ADprPath, AUnitName, AContent: string;
  const ASubDir: string; const AEol: string): string;
var
  Dir, PasPath, Body: string;
begin
  // kind=unit takes "project"; "dir" is the SUBFOLDER of that project (see
  // CarpetaEnElProyecto). Passing dir= without project answered "RECHAZADO:
  // ruta invalida: " with an empty path and cost four calls to decode
  // (measured 2026-08-25). Sin proyecto y con una carpeta ABSOLUTA, la unit
  // se crea SUELTA: nadie la lista todavia (el muro del 26-sep-2026).
  // El salto lo pide eol: uno que no existe se niega antes de nada, con la
  // regla de delphi_textedit (Lsp.Lineas.EolDesconocido)
  Result := EolDesconocido(AEol);
  if Result <> '' then
    Exit;
  if ADprPath.Trim = '' then
  begin
    // una unidad virtual que esta sesion no sirve: CFG-006 por su juez, no "dir tiene que
    // ser absoluta" (completo de la 1.35 con Qwen4 por Hermes)
    if ASubDir.Trim <> '' then
    begin
      Result := UnidadNoServidaDenegada(ASubDir.Trim);
      if Result <> '' then
        Exit;
    end;
    if (ASubDir.Trim = '') or not EsRutaAbsoluta(ASubDir.Trim) then
      Exit(MsgText(SR_CREATE_UNIT_NEED_PROJECT));
    Result := CuerpoDeUnit(AUnitName, AContent, SaltoPedido(AEol), Body);
    if Result <> '' then
      Exit;
    Result := BadUnitName(AUnitName);
    if Result <> '' then
      Exit;
    Result := CreaFuenteSuelto(ASubDir, AUnitName, '.pas', Body, PasPath);
    if Result <> '' then
      Exit;
    // el content es del agente: lo audita el mismo aviso que delphi_edit
    var Enc, Salto: string;
    ComoNacio(PasPath, Body, Enc, Salto);
    Exit(ConAvisosDeLlaves(MsgFmt(SN_CREATE_UNIT_SUELTA_FMT,
      [AUnitName, PasPath, Length(LineasDelTexto(Body)), Enc, Salto]), PasPath, Body) + NotaDeNombreTapado(AUnitName, PasPath));
  end;
  Result := ProyectoDeLaLlamada(ADprPath);
  if Result <> '' then
    Exit;
  Result := BadUnitName(AUnitName);
  if Result <> '' then
    Exit;
  Result := CarpetaEnElProyecto(ADprPath, ASubDir, Dir);
  if Result <> '' then
    Exit;
  PasPath := TPath.Combine(Dir, AUnitName + '.pas');
  if TFile.Exists(PasPath) then
    Exit(MsgFmt(SR_CREATE_UNIT_YA_EXISTE_ADD_UNIT_FMT, [PasPath]));
  // With content: create AND fill in one call. Two calls (create the skeleton,
  // then rewrite it whole) was the commonest sequence of all and the one an
  // anchor-based editor serves worst - there is nothing to anchor to in an
  // empty unit (field round 8). The name still has to agree with the file:
  // registering UFoo.pas whose source says `unit UBar` is a lie the compiler
  // discovers much later.
  Result := CuerpoDeUnit(AUnitName, AContent, SaltoPedido(AEol), Body);
  if Result <> '' then
    Exit;
  // todo o nada, como el form: si no se registra, la unit creada se quita
  var FotoCrea: TFotoDeFicheros;
  FotoCrea.Toma([PasPath]);
  WriteNewFile(PasPath, Body);
  try
    Result := AddProjectUnit(ADprPath, PasPath);
  except
    on E: Exception do
      Result := MsgExcepcion(E.ClassName, E.Message);
  end;
  if EsFallo(Result) then
  begin
    Result := FotoCrea.Deshaz(MsgConCausa(SR_CREATE_CREADA_NO_REGISTRADA_FMT, Result, [AUnitName, Result]), Result);
  end
  else
  begin
    var Enc, Salto: string;
    ComoNacio(PasPath, Body, Enc, Salto);
    Result := ConAvisosDeLlaves(MsgFmt(SK_CREATE_CREADA_UNIT_LINEAS_FMT,
      [AUnitName, PasPath, Length(LineasDelTexto(Body)), Enc, Salto, Result]), PasPath, Body) + NotaDeNombreTapado(AUnitName, ADprPath);
  end;
end;

function CreateDelphiGroup(const ADir, AName: string): string;
var
  Nombre, Ruta: string;
begin
  Nombre := AName.Trim;
  if TieneExtension(Nombre, GROUPPROJ_EXTS) then
    Nombre := TPath.ChangeExtension(Nombre, '').TrimRight(['.']);
  // la de un grupo del IDE (medida en uno de los ejemplos de RAD Studio) sin sus proyectos
  Result := CreaFuenteSuelto(ADir, Nombre, GROUPPROJ_EXTS[0],
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + CRLF +
    '    <PropertyGroup>' + CRLF +
    LineaXml('        ', 'ProjectGuid', NewGuidStr) +
    '    </PropertyGroup>' + CRLF +
    '    <ProjectExtensions>' + CRLF +
    '        <Borland.Personality>Default.Personality.12</Borland.Personality>' + CRLF +
    '        <Borland.ProjectType/>' + CRLF +
    '        <BorlandProject>' + CRLF +
    '            <Default.Personality/>' + CRLF +
    '        </BorlandProject>' + CRLF +
    '    </ProjectExtensions>' + CRLF +
    '    <Import Project="$(BDS)\Bin\CodeGear.Group.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Group.Targets'')"/>' + CRLF +
    '</Project>' + CRLF, Ruta);
  if Result = '' then
    Result := MsgFmt(SK_CREATE_GRUPO_FMT, [Ruta]);
end;

function CreateDelphiInclude(const ADprPath, AName, AContent, ADir: string;
  const AEol: string): string;
var
  Dir, Nombre, Ruta, Body: string;
begin
  // un .inc no se registra en ningun sitio: se usa con {$I} desde una unit
  Nombre := AName.Trim;
  if TieneExtension(Nombre, ['.inc']) then
    Nombre := TPath.ChangeExtension(Nombre, '').TrimRight(['.']);
  if AContent.Trim = '' then
    Exit(MsgText(SR_CREATE_INCLUDE_CONTENT));
  Result := EolDesconocido(AEol);
  if Result <> '' then
    Exit;
  Body := TextoQueNace(AContent, SaltoPedido(AEol));
  Dir := ADir;
  if ADprPath.Trim <> '' then
  begin
    // con proyecto, "dir" es su subcarpeta, como para una unit
    Result := ProyectoDeLaLlamada(ADprPath);
    if Result <> '' then
      Exit;
    Result := CarpetaEnElProyecto(ADprPath, ADir, Dir);
    if Result <> '' then
      Exit;
  end;
  Result := CreaFuenteSuelto(Dir, Nombre, '.inc', Body, Ruta);
  if Result <> '' then
    Exit;
  // las lineas como delphi_read: contaba la fantasma del salto final (septima revision)
  var Enc, Salto: string;
  ComoNacio(Ruta, Body, Enc, Salto);
  Result := ConAvisosDeLlaves(MsgFmt(SN_CREATE_INCLUDE_FMT,
    [Nombre, Ruta, Length(LineasDelTexto(Body)), Enc, Salto, Nombre]), Ruta, Body);
end;

end.
