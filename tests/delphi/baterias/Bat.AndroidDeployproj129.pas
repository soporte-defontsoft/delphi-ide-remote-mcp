unit Bat.AndroidDeployproj129;

{ 1.29 (A19): delphi_build Deploy de Android con un .deployproj que YA existe y no despliega Android - el que dejo
  el deploy de otra plataforma (Linux64, Win64) o el que escribe el IDE con el grupo de Android vacio. El servidor solo
  generaba el mapa de Android si no habia manifiesto (BUILD-039) y no completaba uno existente como hace con la salida
  de Linux64/Win64 (BUILD-014): msbuild paraba con E8712 (AndroidManifest.xml does not exist). Dos informes, el 31-oct
  (1.23.1) y el 7-nov (medido por el agente: con el .deployproj en la papelera, el Deploy genero y salio el apk).

    Q1 un .deployproj con solo Linux64: el Deploy de Android64 sale (el .apk) y BUILD-073 lo dice. ROJO contra 166bea8b (E8712)
    Q1 ...el grupo de Linux64 sigue tal cual, y el de Android64 lleva su manifiesto y su salida con la config
    Q2 otro Deploy: nada que anadir, el .deployproj no cambia y sin nota
    Q3 el grupo vacio del IDE para Android64 (y uno de Win64): se llena, sale el .apk y el de Win64 no se toca
    Q4 (V33 de la 1.41, informe de campo) EL_SecureFileSharing=true en un proyecto que ya desplegaba: el Deploy sale, con
       provider_paths.xml dentro del .apk, y BUILD-103 lo dice. ROJO contra la 1.40.0 (E8200, xml/provider_paths not found)
    Q4 ...en las dos configuraciones, y solo eso; otro Deploy no lo repite
    Q5 un manifiesto nuevo con la propiedad puesta (add-deployfile lo genera sin compilar): ya lo lleva; sin ella, no

  De tests\python\test_android_deployproj_129.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  CABECERA = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <Import Condition="Exists('$(BDS)\bin\CodeGear.Deployment.targets')" Project="$(BDS)\bin\CodeGear.Deployment.targets"/>
        <ProjectExtensions>
            <ProjectFileVersion>12</ProjectFileVersion>
        </ProjectExtensions>

    ''';

type
  TAndroidDeployproj129 = class(TPrueba)
  strict private
    function GrupoSalida(const Plataforma: string; const Nombre: string; const Binario: string): string;
    function Proyecto(const Nombre: string; const Manifiesto: string): string;
    function Deploy(const Dproj: string): TJson;
    function LeeUno(const Dproj: string): string;
    function Huella(const Dproj: string): string;
    function Apk(const Dproj: string): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TAndroidDeployproj129.SitioDelExe: string;
begin
  Result := '';
end;

function TAndroidDeployproj129.GrupoSalida(const Plataforma: string; const Nombre: string; const Binario: string): string;
begin
  Result := Format('    <ItemGroup Condition="''$(Platform)''==''%s'' And ''$(Config)''==''Debug''">'#10'        ' +
      '<DeployFile Include="%s\Debug\%s" Condition="''$(Config)''==''Debug''">'#10'            ' +
      '<RemoteDir>%s\</RemoteDir>'#10'            <RemoteName>%s</RemoteName>'#10'            ' +
      '<DeployClass>ProjectOutput</DeployClass>'#10'            <Operation>1</Operation>'#10'            ' +
      '<LocalCommand/>'#10'            <RemoteCommand/>'#10'            <Overwrite>True</Overwrite>'#10'            ' +
      '<Required>True</Required>'#10'        </DeployFile>'#10'    </ItemGroup>'#10,
    [Plataforma, Plataforma, Binario, Nombre, Binario]);
end;

{ Un FMX nuevo con Android64 y el .deployproj dado: su .dproj. }
function TAndroidDeployproj129.Proyecto(const Nombre: string; const Manifiesto: string): string;
begin
  var D := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', Nombre, 'dir', D]);
  Check(Format('preparacion: el FMX %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  var Dproj := D + '\' + Nombre + '.dproj';
  R := Llama('delphi_config', ['command', 'add-platform', 'project', Dproj, 'platform', 'Android64']);
  Check(Format('preparacion: Android64 en %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  EscribeCrudo(D + '\' + Nombre + '.deployproj', #$EF#$BB#$BF + AUtf8(Manifiesto.Replace(#10, #13#10)));
  Result := Dproj;
end;

function TAndroidDeployproj129.Deploy(const Dproj: string): TJson;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Android64', 'target', 'Deploy'], 900));
end;

function TAndroidDeployproj129.LeeUno(const Dproj: string): string;
begin
  Exit(TalCual(ChangeFileExt(Dproj, '') + '.deployproj'));
end;

function TAndroidDeployproj129.Huella(const Dproj: string): string;
begin
  Result := HuellaDe(ChangeFileExt(Dproj, '') + '.deployproj');
end;

function TAndroidDeployproj129.Apk(const Dproj: string): string;
begin
  var N := ChangeFileExt(ExtractFileName(Dproj), '');
  Result := ExtractFileDir(Dproj) + '\Android64\Debug\' + N + '\bin\' + N + '.apk';
end;

procedure TAndroidDeployproj129.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 900);
  // Q1, Q2
  var Linux := GrupoSalida('Linux64', 'Ad', 'Ad');
  var D1 := Proyecto('Ad', CABECERA + Linux + '</Project>'#10);
  var J := Deploy(D1);
  Check('Q1 un .deployproj con solo Linux64: el Deploy de Android64 sale (el .apk). ROJO contra 166bea8b', J['success'].Si and
    TFile.Exists(Apk(D1)), Copy(J.Txt, 1, 500));
  Check('Q1 ...y BUILD-073 lo dice', Abre(J['deployManifest'].Txt, SN_BUILD_ANDROID_FILLED_FMT), J['deployManifest'].Txt);
  var X := LeeUno(D1);
  Check('Q1 ...el grupo de Linux64 sigue tal cual', X.Contains(Linux.Replace(#10, #13#10)), Copy(X, 1, 600));
  var Android := Todas(X, '<DeployFile Include="([^"]+)" Condition="''\$\(Config\)''==''Debug''">\s*<RemoteDir>[^<]*</RemoteDir>\s*' +
    '<RemoteName>[^<]*</RemoteName>\s*<DeployClass>(ProjectAndroidManifest|ProjectOutput)</DeployClass>');
  Check('Q1 ...y Android64 lleva su manifiesto y su salida (libAd.so) con la config Debug',
    Alguno(Android, function(const F: string): Boolean
    begin
      Result := F.EndsWith('AndroidManifest.xml|ProjectAndroidManifest');
    end) and
    Alguno(Android, function(const F: string): Boolean
    begin
      Result := F.EndsWith('libAd.so|ProjectOutput');
    end) and
    X.Contains('''$(Platform)''==''Android64'''), Junta(Android));
  var H := Huella(D1);
  J := Deploy(D1);
  Check('Q2 otro Deploy: sale, el .deployproj no cambia y sin nota del manifiesto', J['success'].Si and (Huella(D1) = H) and
    not (J['deployManifest'].Algo), Copy(J.Txt, 1, 300));
  // Q4
  var Antes := LeeUno(D1);
  Check('Q4 control: sin la propiedad, el manifiesto no nombra provider_paths.xml', not Antes.Contains('provider_paths'), Cola(Antes, 400));
  var R := Llama('delphi_config', ['command', 'set-property', 'project', D1, 'platform', 'Android64', 'name', 'EL_SecureFileSharing',
    'value', 'true']);
  J := Deploy(D1);
  var Dentro: TArray<string> := [];
  if TFile.Exists(Apk(D1)) then
    Dentro := NombresDelZip(Apk(D1));
  Check('Q4 EL_SecureFileSharing=true en uno que ya desplegaba: sale, y el .apk lleva provider_paths.xml. ROJO contra la 1.40.0',
    J['success'].Si and MatchStr('res/xml/provider_paths.xml', Dentro), Dice([Copy(R, 1, 200), Copy(J.Txt, 1, 500), Junta(Dentro)]));
  X := LeeUno(D1);
  Check('Q4 ...BUILD-103 lo dice, y el manifiesto gana una entrada por configuracion y nada mas',
    Abre(J['deployManifest'].Txt, SN_BUILD_ANDROID_RECURSOS_FMT) and
    (Length(Todas(X, '<DeployFile ')) = Length(Todas(Antes, '<DeployFile ')) + 2) and
    (Length(Todas(X, 'AndroidFileProvider')) = 2) and
    X.Contains('\Debug\provider_paths.xml" Condition="''$(Config)''==''Debug''"') and
    X.Contains('\Release\provider_paths.xml" Condition="''$(Config)''==''Release''"'), J['deployManifest'].Txt);
  H := Huella(D1);
  J := Deploy(D1);
  Check('Q4 ...y otro Deploy no lo repite', J['success'].Si and (Huella(D1) = H) and not J['deployManifest'].Algo, Copy(J.Txt, 1, 300));
  // Q5
  for var Puesta in [True, False] do
  begin
    var D5 := Proyecto((if Puesta then 'Af' else 'Ag'), '');
    Borra(ChangeFileExt(D5, '.deployproj'));
    if Puesta then
      Llama('delphi_config', ['command', 'set-property', 'project', D5, 'platform', 'Android64', 'name', 'EL_SecureFileSharing',
        'value', 'true']);
    var Dato := ExtractFilePath(D5) + 'dato.txt';
    EscribeCrudo(Dato, 'x');
    R := Llama('delphi_config', ['command', 'add-deployfile', 'project', D5, 'platform', 'Android64', 'config', 'Debug', 'path', Dato,
      'remotedir', 'assets\internal']);
    Check('Q5 un manifiesto nuevo, ' + (if Puesta then 'con la propiedad: lo lleva' else 'sin la propiedad: no lo nombra'),
      not Fallo(R) and LeeUno(D5).Contains('ProjectAndroidManifest') and
      (Length(Todas(LeeUno(D5), 'AndroidFileProvider')) = (if Puesta then 2 else 0)), Copy(R, 1, 300));
  end;
  // Q3
  var WIN := GrupoSalida('Win64', 'Ae', 'Ae.exe');
  var D3 := Proyecto('Ae', CABECERA + WIN + '    <ItemGroup Condition="''$(Platform)''==''Android64''"/>'#10'</Project>'#10);
  J := Deploy(D3);
  X := LeeUno(D3);
  Check('Q3 el grupo vacio del IDE para Android64: se llena y sale el .apk (BUILD-073)', J['success'].Si and
    TFile.Exists(Apk(D3)) and Abre(J['deployManifest'].Txt, SN_BUILD_ANDROID_FILLED_FMT) and
    not X.Contains('<ItemGroup Condition="''$(Platform)''==''Android64''"/>') and X.Contains('ProjectAndroidManifest'),
    Dice([Copy(J.Txt, 1, 300), Cola(X, 600)]));
  Check('Q3 ...y el de Win64 no se toca', X.Contains(WIN.Replace(#10, #13#10)), Copy(X, 1, 600));
end;

initialization
  Apunta('android_deployproj_129', 'android deployproj 1.29 (A19)', TAndroidDeployproj129);

end.
