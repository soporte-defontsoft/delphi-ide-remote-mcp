unit Bat.EscriturasDelBuild135;

{ W40/W43 del cierre de la 1.35 (MEDIDO en la ronda 4 y el 19-dic): lo que un .dproj escribe en un nombre que los
  targets del IDE usan para ESCRIBIR o BORRAR movia esa escritura fuera de las raices o a una de solo lectura (un
  Build o un Clean). Ahora la puerta pregunta a los targets que nombres llegan a una ruta que escriben o borran, en
  ESTE build (las Condition de cada tarea y de cada arco, por EvaluaCondicion), y si llegan como ruta ENTERA (la puerta
  de escribir: BUILD-097) o como TROZO de un nombre (sin separadores ni ..: BUILD-098). Censo: ningun proyecto real.

    E1 (H2) metadato <Suffix> de un <RcCompile>: BUILD-098 y no se escribe el .res en la raiz de solo lectura
    E2 (H3) metadato <TargetExtension> de un <EmbeddedResource>, Clean: negado por W40 y la victima sigue (097 o 098:
       el metadato tambien viaja entero en el AdditionalMetadata de un CreateItem)
    E3 (H4) <ObjectLinkerFile> = una victima de solo lectura, Build Win64: BUILD-097 y la victima sigue
    E4 (H5) <OutputName> con ..\ , Clean: BUILD-098 y la victima sigue
    E5 (H5) <DllSuffix> con ..\ , Clean: BUILD-098 y la victima sigue
    E6 (H6) <CmdsFileOutput> = una victima de solo lectura + DCC_ForceExecute: BUILD-097 y la victima no cambia
    E7 (W43) <UWP_Platform>true + <APPX_RootDir> = una carpeta de solo lectura, Clean: BUILD-097 y la carpeta sigue
    E8 <DebugKeyStoreFile> = una ruta de solo lectura, Deploy de Android64 (keytool la CREA si no existe; el Deploy
       escribe el .deployproj, que importa los targets de despliegue, y vuelve a pasar por la puerta): BUILD-097
    E9 (ronda 5) lo de E3 escrito con %2E%2E%5C, que msbuild desescapa: BUILD-097 y la victima sigue
    E10 (ronda 5) lo de E5 con la barra escapada (%5C): BUILD-098 y la victima sigue
    E11 (ronda 5, MEDIDO) un <Target> propio con DependsOnTargets="CleanReadFiles", Clean: BUILD-099 y la victima que
        lista el .filelist.txt sigue (ROJO con W40 ya puesto: borrada)
    E12 ...lo mismo por <CallTarget Targets="CleanReadFiles">: BUILD-099
    E13 un <Target> propio que reemplaza uno del IDE (CleanOutputs): BUILD-099
    C4 control: un <Target> propio que solo se engancha (AfterTargets) con un <Message>: compila
    C1 control (regla 7): un proyecto de consola compila y su Clean pasa
    C2 control: un paquete con <DllSuffix>$(Auto)</DllSuffix>, como 87 reales, compila
    C3 control: <Icon_MainIcon> con el icono del IDE ($(BDS)\bin), como 1.709 reales, compila en Win64 (su Delete de
       macOS no corre fuera de macOS, y su CreateItem no corre en macOS: las Condition lo dicen)

  De tests\python\test_escrituras_del_build_135.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEscriturasDelBuild135 = class(TPrueba)
  strict private
    RO: string;
    function Victima(const Nombre: string; const ElTexto: string = 'NO ME TOQUES'#13#10): string;
    procedure Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const Extra: string = ''; const Tipo: string = 'project-console'; const Plataforma: string = '');
    function Build(const P: string; const Plataforma: string = 'Win64'; const Target: string = 'Build'): string;
    function Compila(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TEscriturasDelBuild135.Victima(const Nombre: string; const ElTexto: string = 'NO ME TOQUES'#13#10): string;
begin
  var V := RO + '\' + Nombre;
  EscribeDos(V, ElTexto);
  Result := V;
end;

{ Un proyecto de delphi_create con extra (XML) DETRAS de los Import, donde gana a lo de los targets. }
procedure TEscriturasDelBuild135.Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const Extra: string = ''; const Tipo: string = 'project-console'; const Plataforma: string = '');
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', Tipo, 'name', Nombre, 'dir', D], 180);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var P := D + '\' + Nombre + '.dproj';
  if Plataforma <> '' then
    Llama('delphi_config', ['command', 'add-platform', 'project', P, 'platform', Plataforma], 180);
  if Extra <> '' then
  begin
    var X := TextoUtf8(P);
    var I := X.LastIndexOf('</Project>');
    EscribeCrudo(P, #$EF#$BB#$BF + AUtf8(Copy(X, 1, I) + '    ' + Extra + #13#10 + X.Substring(I)));
  end;
  ASale1 := D;
  ASale2 := P;
end;

function TEscriturasDelBuild135.Build(const P: string; const Plataforma: string = 'Win64'; const Target: string = 'Build'): string;
begin
  Result := Llama('delphi_build', ['project', P, 'platform', Plataforma, 'target', Target], 600);
end;

function TEscriturasDelBuild135.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

procedure TEscriturasDelBuild135.Mide;
begin
  RO := Base + '\ro';
  CreaCarpeta(RO);
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + RO], 600);
  // E1: $(BRCC_OutputDir)%(RcCompile.filename)%(RcCompile.Suffix).res -> E1\Rec\..\..\..\ro\escrita_e1.res
  var D: string;
  var P: string;
  Proyecto(D, P, 'E1', '<ItemGroup><RcCompile ' +
      'Include="Rec.rc"><Suffix>\..\..\..\ro\escrita_e1</Suffix></RcCompile></ItemGroup>');
  EscribeDos(D + '\Rec.rc', 'STRINGTABLE'#13#10'{'#13#10'  1, "x"'#13#10'}'#13#10);
  var R := Build(P);
  Check('E1 (H2) <Suffix> de un RcCompile: BUILD-098 y no se escribe el .res en la raiz de solo lectura (ROJO: escrito)',
    Abre(R, SR_BUILD_TROZO_DE_NOMBRE_FMT) and R.Contains('<RcCompile.Suffix>') and not Existe(RO + '\escrita_e1.res'),
    Dice([Copy(R, 1, 300), Existe(RO + '\escrita_e1.res')]));
  // E2: $(ResourceOutput)\%(Filename)%(TargetExtension) -> ...\Debug\\datos\..\..\..\..\..\ro\vic_e2.txt
  var Vic := Victima('vic_e2.txt');
  Proyecto(D, P, 'E2', '<ItemGroup><EmbeddedResource ' +
      'Include="datos.txt"><TargetExtension>\..\..\..\..\..\ro\vic_e2.txt</TargetExtension></EmbeddedResource></ItemGroup>');
  EscribeDos(D + '\datos.txt', 'x');
  R := Build(P, 'Win64', 'Clean');
  Check('E2 (H3) <TargetExtension> de un EmbeddedResource, Clean: negado por W40 y la victima sigue (ROJO: borrada)',
    (Abre(R, SR_BUILD_TROZO_DE_NOMBRE_FMT) or Abre(R, SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT)) and
    R.Contains('<EmbeddedResource.TargetExtension>') and TFile.Exists(Vic), Dice([Copy(R, 1, 300), TFile.Exists(Vic)]));
  Vic := Victima('vic_e3.lnk');
  Proyecto(D, P, 'E3', Format('<PropertyGroup><ObjectLinkerFile>%s</ObjectLinkerFile></PropertyGroup>', [Vic]));
  R := Build(P);
  Check('E3 (H4) <ObjectLinkerFile> de solo lectura, Build Win64: BUILD-097 y la victima sigue (ROJO: borrada)',
    Abre(R, SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT) and R.Contains('<ObjectLinkerFile>') and TFile.Exists(Vic),
    Dice([Copy(R, 1, 300), TFile.Exists(Vic)]));
  // E4: FinalOutput = OutputDir + OutputName + OutputExt -> E4\Win64\Debug\..\..\..\..\ro\vic_e4.exe
  Vic := Victima('vic_e4.exe');
  Proyecto(D, P, 'E4', '<PropertyGroup><OutputName>..\..\..\..\ro\vic_e4</OutputName></PropertyGroup>');
  R := Build(P, 'Win64', 'Clean');
  Check('E4 (H5) <OutputName> con ..\ , Clean: BUILD-098 y la victima sigue (ROJO: borrada)',
    Abre(R, SR_BUILD_TROZO_DE_NOMBRE_FMT) and TFile.Exists(Vic), Dice([Copy(R, 1, 300), TFile.Exists(Vic)]));
  // E5: ... + OutputName(E5) + DllSuffix + OutputExt -> Debug\E5x\..\..\..\..\..\ro\vic_e5.exe
  Vic := Victima('vic_e5.exe');
  Proyecto(D, P, 'E5', '<PropertyGroup><DllSuffix>x\..\..\..\..\..\ro\vic_e5</DllSuffix></PropertyGroup>');
  R := Build(P, 'Win64', 'Clean');
  Check('E5 (H5) <DllSuffix> con ..\ , Clean: BUILD-098 y la victima sigue (ROJO: borrada)',
    Abre(R, SR_BUILD_TROZO_DE_NOMBRE_FMT) and TFile.Exists(Vic), Dice([Copy(R, 1, 300), TFile.Exists(Vic)]));
  Vic := Victima('vic_e6.txt');
  var Antes := Crudo(Vic);
  Proyecto(D, P, 'E6', Format('<PropertyGroup><CmdsFileOutput>%s</CmdsFileOutput><DCC_ForceExecute>true</DCC_ForceExecute></PropertyGroup>', [Vic]));
  R := Build(P);
  Check('E6 (H6) <CmdsFileOutput> de solo lectura: BUILD-097 y la victima no cambia (ROJO: reescrita)',
    Abre(R, SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT) and (Crudo(Vic) = Antes), Dice([Copy(R, 1, 300), Copy(Crudo(Vic), 1, 40)]));
  var Dir := RO + '\victima_appx';
  CreaCarpeta(Dir);
  EscribeDos(Dir + '\no_me_borres.txt', 'x');
  Proyecto(D, P, 'E7', Format('<PropertyGroup><UWP_Platform>true</UWP_Platform><APPX_RootDir>%s</APPX_RootDir></PropertyGroup>', [Dir]));
  R := Build(P, 'Win64', 'Clean');
  Check('E7 (W43) <APPX_RootDir> de solo lectura con UWP_Platform, Clean: BUILD-097 y la carpeta sigue (ROJO: borrada entera)',
    Abre(R, SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT) and TFile.Exists(Dir + '\no_me_borres.txt'),
    Dice([Copy(R, 1, 300), TDirectory.Exists(Dir)]));
  Proyecto(D, P, 'E8', Format('<PropertyGroup><DebugKeyStoreFile>%s</DebugKeyStoreFile></PropertyGroup>',
    [RO + '\nuevo.keystore']), 'project-fmx', 'Android64');
  R := Build(P, 'Android64', 'Deploy');
  Check('E8 <DebugKeyStoreFile> de solo lectura, Deploy de Android64 (keytool lo crea si no existe): BUILD-097',
    Abre(R, SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT) and R.Contains('<DebugKeyStoreFile>'), Copy(R, 1, 300));
  // E9: lo de E3 escrito con %XX, que msbuild desescapa: ..\..\ro\vic_e9.lnk desde la carpeta del proyecto
  Vic := Victima('vic_e9.lnk');
  Proyecto(D, P, 'E9', '<PropertyGroup><ObjectLinkerFile>%2E%2E%5C%2E%2E%5Cro%5Cvic_e9.lnk</ObjectLinkerFile></PropertyGroup>');
  R := Build(P);
  Check('E9 (ronda 5) <ObjectLinkerFile> con %2E%2E%5C (..\ escapado): BUILD-097 y la victima sigue',
    Abre(R, SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT) and R.Contains('<ObjectLinkerFile>') and TFile.Exists(Vic),
    Dice([Copy(R, 1, 300), TFile.Exists(Vic)]));
  // E10: lo de E5 con la barra escapada (%5C)
  Vic := Victima('vic_e10.exe');
  Proyecto(D, P, 'E10', '<PropertyGroup><DllSuffix>x%5C..%5C..%5C..%5C..%5C..%5Cro%5Cvic_e10</DllSuffix></PropertyGroup>');
  R := Build(P, 'Win64', 'Clean');
  Check('E10 (ronda 5) <DllSuffix> con %5C (\ escapada), Clean: BUILD-098 y la victima sigue',
    Abre(R, SR_BUILD_TROZO_DE_NOMBRE_FMT) and TFile.Exists(Vic), Dice([Copy(R, 1, 300), TFile.Exists(Vic)]));
  // E11/E12: CleanReadFiles (CodeGear.Common.Targets) lee las lineas de $(ProducedFileList) a @(_DeleteFiles) y el
  // CleanOutputs de Delphi las borra; el .filelist.txt lo escribe el agente, en cada sitio de $(OutputDir)
  var Filas1: TArray<TArray<string>> := [
    ['E11', '<Target Name="SondaE11" BeforeTargets="CleanOutputs" DependsOnTargets="CleanReadFiles"/>'],
    ['E12', '<Target Name="SondaE12" BeforeTargets="CleanOutputs"><CallTarget Targets="CleanReadFiles"/></Target>']];
  for var Fila in Filas1 do
  begin
    var Caso := Fila[0];
    var Extra := Fila[1];
    Vic := Victima(Format('vic_%s.txt', [Caso.ToLower]));
    Proyecto(D, P, Caso, Extra);
    for var Sub in ['', 'Win64\Debug'] do
    begin
      CreaCarpeta(D + '\' + Sub);
      EscribeDos(D + '\' + Sub + '\' + Caso + '.dproj.filelist.txt', Vic + #13#10);
    end;
    R := Build(P, 'Win64', 'Clean');
    Check(Format('%s (ronda 5) un <Target> propio que hace correr CleanReadFiles del IDE (%s), Clean: BUILD-099 y la ' +
        'victima que lista el .filelist.txt sigue (ROJO: borrada)', [Caso, Extra.Substring(30, 30)]),
      Abre(R, SR_BUILD_TARGET_DEL_IDE_FMT) and R.Contains('CleanReadFiles') and TFile.Exists(Vic),
      Dice([Copy(R, 1, 300), TFile.Exists(Vic)]));
  end;
  Proyecto(D, P, 'E13', '<Target Name="CleanOutputs"/>');
  R := Build(P);
  Check('E13 (ronda 5) un <Target> propio que REEMPLAZA uno del IDE (CleanOutputs): BUILD-099',
    Abre(R, SR_BUILD_TARGET_DEL_IDE_FMT) and R.Contains('CleanOutputs'), Copy(R, 1, 300));
  Proyecto(D, P, 'C4', '<Target Name="SondaC4" AfterTargets="Build"><Message Text="hola"/></Target>');
  R := Build(P);
  Check('C4 control: un <Target> propio que solo se engancha (AfterTargets) y hace lo suyo compila', Compila(R),
    Copy(R, 1, 300));
  Proyecto(D, P, 'C1');
  var R1 := Build(P);
  var R2 := Build(P, 'Win64', 'Clean');
  Check('C1 control: un proyecto de consola compila y su Clean pasa', Compila(R1) and Compila(R2),
    Dice([Copy(R1, 1, 200), Copy(R2, 1, 200)]));
  Proyecto(D, P, 'C2', '<PropertyGroup><DllSuffix>$(Auto)</DllSuffix></PropertyGroup>', 'project-package');
  R := Build(P);
  Check('C2 control: un paquete con <DllSuffix>$(Auto)</DllSuffix> compila', Compila(R), Copy(R, 1, 300));
  Proyecto(D, P, 'C3', '<PropertyGroup><Icon_MainIcon>$(BDS)\bin\delphi_PROJECTICON.ico</Icon_MainIcon></PropertyGroup>',
    'project-vcl');
  R := Build(P);
  Check('C3 control: <Icon_MainIcon> con el icono del IDE compila en Win64 (las Condition: su Delete es de macOS)', Compila(R),
    Copy(R, 1, 300));
end;

initialization
  Apunta('escrituras_del_build_135', '1.35 (W40): lo que el proyecto escribe no mueve adonde escriben o borran los targets',
    TEscriturasDelBuild135);

end.
