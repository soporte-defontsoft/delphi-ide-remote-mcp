unit Bat.DeployAndroid1301;

{ 1.30.1 (de K2, caso de campo del 1-dic): la jaula en un Deploy de Android. Cada Deploy de Android corre
  paclient --Clean sobre la carpeta del paquete ($(APK_RootDir), target _CleanRemoteDir), y paclient CRUZA una junction
  que haya en ella y vacia lo de detras (medido a pelo: "2 file(s) 3 dir(s)", la victima vacia). Desde la 1.30.1 el
  Deploy pide antes al juez que vacie esa carpeta, con su target CleanAndroidApkRootDir (borra solo $(APK_RootDir), no
  los .dcu, y su RemoveDir quita un enlace sin seguirlo), si la instalacion lo declara (TargetDelIde).
  Lo que NO mide ni arregla: los fallos de un Deploy en una unidad de red (E2312 ...\assets, MSB4018), que salen al
  azar con y sin la carpeta vacia (medido el 2-dic con seis Deploys seguidos en N:, en los dos builds): K2 sigue
  abierto en plan-1-30-1.

    A1 el Deploy de Android64 sale (el .apk) y el servidor pidio a msbuild CleanAndroidApkRootDir;Build;Deploy.
       ROJO contra 1.30.0 (Build;Deploy)
    A2 un segundo Deploy, sobre la carpeta del primero, sale
    A3 una junction en la carpeta del paquete a una victima de FUERA de las raices: la victima sale intacta, el
       Deploy sale y la junction ya no esta. ROJO contra 1.30.0: la victima salia vacia
       Lo de "el Deploy sale" vale para un servidor de consola (stdio, esta bateria) y NO para el SERVICIO: alli
       el RemoveDir de CleanAndroidApkRootDir quita la junction como enlace (la victima, intacta) pero ese Deploy
       para con MSB3231 "El parametro no es correcto", y el siguiente sale (medido el 2-dic: tres veces por el
       servicio, con la victima en C: y en D:; en stdio sobre la misma carpeta de D: y con msbuild a pelo desde una
       consola, sale). El porque dentro de Windows (sesion 0) no esta medido. La jaula aguanta en los dos.

    A5 un .dproj con <APK_RootDir> tras los Import, apuntando a una carpeta de SOLO LECTURA de la raiz: el build se
       niega (las APK_* son de los targets del IDE; ningun proyecto las escribe) y la victima sale intacta. ROJO contra
       el build sin la regla: la puerta de lo que el build lee la daba por buena (es legible), y CleanAndroidApkRootDir
       la vaciaba con rd /s /q (la 1.30.0 ya escribia dentro su debug\lib<P>.so; revisores de la 1.30.1, medido)
    A5b set-property de una APK_* se niega (CFG-156) y el .dproj no cambia
    A5c remove-property la quita de DONDE ESTE (CFG-157: tras los Import sin Condition, y en otro grupo), y el build
        ya no se niega. ROJO contra el build sin QuitaDondeEste: CFG-139, nada que quitar (medido en vivo el 2-dic)
    A5d control: quitada, otra vez es CFG-139
    A6 (1.31, revisor del paisaje) el otro emisor de $(APK_RootDir): un <ProjectName> ..\..\solo6 entre el import
       de los targets de Delphi y el del .deployproj; el build se niega y la carpeta de SOLO LECTURA de dentro del
       proyecto sale intacta. ROJO contra la 1.31.0 sin la regla: el juez de lecturas lo daba por bueno (lo
       resolvia desde el proyecto) y el RemoveDir la borraba (medido, sonda_apk_nombre4)
    A6b control: un <ProjectName> que es un nombre (un .dproj renombrado a mano) no se niega

  De tests\python\test_deploy_android_1301.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TARGETS = 'CleanAndroidApkRootDir;Build;Deploy';

type
  TDeployAndroid1301 = class(TPrueba)
  strict private
    LOGS: string;
    S: TCliente;
    function LeeLog: string;
    function Proyecto(const LaBase: string; const Nombre: string): string;
    function Deploy(const Dproj: string): TJson;
    function Paquete(const Dproj: string): string;
    function Apk(const Dproj: string): string;
    function Salio(const J: TJson; const Dproj: string): Boolean;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TDeployAndroid1301.SitioDelExe: string;
begin
  Result := '';
end;

function TDeployAndroid1301.LeeLog: string;
begin
  Result := RegistroDelServidor(LOGS);
end;

{ Un FMX nuevo con Android64: su .dproj. }
function TDeployAndroid1301.Proyecto(const LaBase: string; const Nombre: string): string;
begin
  var D := LaBase + '\' + Nombre;
  var R := S.Call('delphi_create', ['kind', 'project-fmx', 'name', Nombre, 'dir', D]);
  Check(Format('preparacion: el FMX %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  var Dproj := D + '\' + Nombre + '.dproj';
  R := S.Call('delphi_config', ['command', 'add-platform', 'project', Dproj, 'platform', 'Android64']);
  Check(Format('preparacion: Android64 en %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  Result := Dproj;
end;

function TDeployAndroid1301.Deploy(const Dproj: string): TJson;
begin
  Result := TJson.De(S.Call('delphi_build', ['project', Dproj, 'platform', 'Android64', 'target', 'Deploy'], 900));
end;

{ La carpeta del paquete ($(APK_RootDir)) de un proyecto sin OutputDir propio. }
function TDeployAndroid1301.Paquete(const Dproj: string): string;
begin
  var N := ChangeFileExt(ExtractFileName(Dproj), '');
  Result := ExtractFileDir(Dproj) + '\Android64\Debug\' + N;
end;

function TDeployAndroid1301.Apk(const Dproj: string): string;
begin
  var N := ChangeFileExt(ExtractFileName(Dproj), '');
  Result := Paquete(Dproj) + '\bin\' + N + '.apk';
end;

function TDeployAndroid1301.Salio(const J: TJson; const Dproj: string): Boolean;
begin
  Result := J['success'].Si and TFile.Exists(Apk(Dproj));
end;

procedure TDeployAndroid1301.Mide;
var
  Antes_2: string;
  Antes6: string;
  Despues: string;
  SinCambio: Boolean;
begin
  // lo que el servidor pide a msbuild en un Deploy: el nombre del target es del juez (CodeGear.Delphi.Targets)
  // fuera de las raices: hermana de BASE
  var Victima := OtraCarpeta('deploy_android_1301_victima');
  // A5: legible y de solo lectura, dentro de la raiz
  var Solo := Base + '\solo';
  CreaCarpeta(Solo);
  S := Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_READONLY_PATHS=' + Solo], 900);
  // el log del servidor de la bateria: junto a su copia del exe
  LOGS := Base + '\logs';
  // A1, A2
  var D_2 := Proyecto(Base, 'Ka');
  var Antes := Length(LeeLog);
  var J := Deploy(D_2);
  Check('A1 el Deploy de Android64 sale (el .apk)', Salio(J, D_2), Copy(J.Txt, 1, 500));
  var Nuevo := LeeLog.Substring(Antes);
  Check(Format('A1 ...y el servidor pidio a msbuild %s: la carpeta del paquete, vacia antes. ROJO contra 1.30.0', [TARGETS]),
    Nuevo.Contains(TARGETS), Cola(Nuevo, 800));
  J := Deploy(D_2);
  Check('A2 un segundo Deploy, sobre la carpeta del primero, sale', Salio(J, D_2), Copy(J.Txt, 1, 500));
  // A3
  EscribeDos(Victima + '\dentro.txt', 'victima'#10);
  var Enlace := Paquete(D_2) + '\enlace';
  Check('preparacion A3: la junction de la carpeta del paquete a la victima', Junction(Enlace, Victima), Enlace);
  J := Deploy(D_2);
  Check('A3 una junction en la carpeta del paquete a una victima de fuera: la victima sale intacta',
    TFile.Exists(Victima + '\dentro.txt'), Junta(Nombres(Victima)));
  // segun el Windows, el RemoveDir de .NET quita la junction y aun asi dice que no pudo (MSB3231, visto en la VM el 30-dic-2026): el siguiente sale
  if J['success'].No and J['firstError'].Trae('MSB3231') and not EstaElNombre(Enlace) then
    J := Deploy(D_2);
  Check('A3 ...el Deploy sale y la junction ya no esta', Salio(J, D_2) and not EstaElNombre(Enlace),
    Dice([Copy(J.Txt, 1, 500), EstaElNombre(Enlace)]));
  // A5
  var Vsolo := Solo + '\victima';
  CreaCarpeta(Vsolo);
  EscribeDos(Vsolo + '\dentro.txt', 'victima'#10);
  Antes_2 := Crudo(D_2);
  var I := Antes_2.LastIndexOf('</Project>');
  // D es BASE\Ka\Ka.dproj: ..\solo\victima es la carpeta de solo lectura
  EscribeCrudo(D_2, Copy(Antes_2, 1, I) + '    <PropertyGroup>'#13#10'        ' +
      '<APK_RootDir>..\solo\victima</APK_RootDir>'#13#10'    </PropertyGroup>'#13#10 + Antes_2.Substring(I));
  var R := S.Call('delphi_build', ['project', D_2, 'platform', 'Android64', 'target', 'Deploy'], 900);
  Check('A5 <APK_RootDir> tras los Import a una carpeta de solo lectura: el build se niega y la nombra', Rechazado(R) and
    Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('APK_RootDir'), Copy(R, 1, 400));
  Check('A5 ...y la victima de solo lectura sale intacta. ROJO contra el build sin la regla (rd /s /q)',
    TFile.Exists(Vsolo + '\dentro.txt'), Junta(Nombres(Vsolo)));
  EscribeCrudo(D_2, Antes_2);
  R := S.Call('delphi_config', ['command', 'set-property', 'project', D_2, 'name', 'APK_RootDir', 'value', '..\solo\victima']);
  SinCambio := (Crudo(D_2) = Antes_2);
  Check('A5b set-property de APK_RootDir: CFG-156, y el .dproj no cambia', Abre(R, SR_CFG_NAME_ES_DEL_PAQUETE_FMT) and
    SinCambio, Copy(R, 1, 300));
  // A5c: lo que pide la negativa del build, quitarla, tiene que poder hacerse alli donde la pone un .dproj que llega de fuera:
  // tras los Import, en un grupo sin Condition, que no es el de ningun build (medido en vivo el 2-dic: CFG-139 "nada que
  // quitar"; la A5c de antes pasaba porque solo miraba que no fuera CFG-156)
  EscribeCrudo(D_2, Copy(Antes_2, 1, I) + '    <PropertyGroup>'#13#10'        ' +
      '<APK_RootDir>..\solo\victima</APK_RootDir>'#13#10'    </PropertyGroup>'#13#10'    <PropertyGroup ' +
      'Condition="''$(Config)''==''Debug''">'#13#10'        <apk_rootdir>otra</apk_rootdir>'#13#10'    ' +
      '</PropertyGroup>'#13#10 + Antes_2.Substring(I));
  R := S.Call('delphi_config', ['command', 'remove-property', 'project', D_2, 'name', 'APK_RootDir']);
  Despues := Crudo(D_2);
  Check('A5c remove-property de APK_RootDir la quita de donde este: CFG-157, las dos (sin Condition tras los Import, y ' +
      'en otro grupo con otra grafia). ROJO contra el build sin QuitaDondeEste (CFG-139)', Es(R, SN_CFG_APK_QUITADA_FMT) and
    R.Contains('(2,') and not Despues.ToLower.Contains('apk_rootdir'), Copy(R, 1, 300));
  Check('A5c ...y lo de antes de los grupos plantados no cambia', Despues.StartsWith(Copy(Antes_2, 1, I)),
    IntToStr(Length(Despues)));
  R := S.Call('delphi_build', ['project', D_2, 'platform', 'Win64'], 600);
  Check('A5c ...y el build ya no se niega por ella', not Es(R, SR_BUILD_HAZARD_FMT) and not Fallo(R), Copy(R, 1, 300));
  R := S.Call('delphi_config', ['command', 'remove-property', 'project', D_2, 'name', 'APK_RootDir']);
  Check('A5d control: otra vez, ya no hay ninguna: CFG-139, nada que quitar', Es(R, SN_CFG_PROPERTY_NO_ESTABA_FMT),
    Copy(R, 1, 300));
  // A6 El otro emisor de $(APK_RootDir) = $(APK_OutputDir)$(APK_FolderName): APK_FolderName es $(PROJECTNAME). Un .dproj que
  // importa su .deployproj (como los del IDE) con <ProjectName> entre el import de los targets de Delphi (que lo pone al
  // nombre del fichero) y el del .deployproj (que trae CodeGear.Deployment.targets) le gana; la puerta de lo que el build LEE
  // lo resolvia desde la carpeta del proyecto, y el RemoveDir lo borra desde Android64\Debug\, dos niveles mas abajo:
  // ..\..\solo6 se juzgaba legible y se borraba <proyecto>\solo6, de SOLO LECTURA (medido el 4-dic-2026, sonda_apk_nombre4;
  // revisor del paisaje de la 1.31). Otro servidor: la carpeta de solo lectura va dentro del proyecto
  var Base6 := Base + '\a6';
  var P6 := Base6 + '\x\Kc';
  var V6 := P6 + '\solo6';
  CreaCarpeta(Base6);
  var S6: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base6, 'DELPHI_MCP_READONLY_PATHS=' + V6], 900, '',
    CopiaExe(Base + '\srv6', []));
  R := S6.Call('delphi_create', ['kind', 'project-fmx', 'name', 'Kc', 'dir', P6]);
  var D6 := P6 + '\Kc.dproj';
  var R2 := S6.Call('delphi_config', ['command', 'add-platform', 'project', D6, 'platform', 'Android64']);
  J := TJson.De(S6.Call('delphi_build', ['project', D6, 'platform', 'Android64', 'target', 'Deploy'], 900));
  Check('preparacion A6: el FMX Kc con Android64 y su .deployproj (el primer Deploy lo escribe)', not Fallo(R) and
    not Fallo(R2) and TFile.Exists(P6 + '\Kc.deployproj'), Dice([Copy(R, 1, 150), Copy(R2, 1, 150), Copy(J.Txt, 1, 300)]));
  CreaCarpeta(V6);
  EscribeDos(V6 + '\dentro.txt', 'victima'#10);
  Antes6 := Crudo(D6);
  var LasLineas := Antes6.Split([#13#10]);
  var K := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains('CodeGear.Delphi.Targets');
end);
  Insert(['    <PropertyGroup><ProjectName>..\..\solo6</ProjectName></PropertyGroup>',
      '    <Import Project="$(MSBuildProjectName).deployproj" Condition="Exists(''$(MSBuildProjectName).deployproj'')"/>'],
      LasLineas, K + 1);
  EscribeCrudo(D6, string.Join(#13#10, LasLineas));
  R := S6.Call('delphi_build', ['project', D6, 'platform', 'Android64', 'target', 'Deploy'], 900);
  Check('A6 <ProjectName> ..\..\solo6 entre los imports: el build se niega y lo nombra', Rechazado(R) and
    Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('ProjectName'), Copy(R, 1, 400));
  Check('A6 ...y la carpeta de solo lectura sale intacta. ROJO contra 1.31.0 sin la regla (RemoveDir)',
    TFile.Exists(V6 + '\dentro.txt'), BoolToStr(TDirectory.Exists(V6), True));
  // control: un .dproj renombrado a mano conserva un ProjectName que no es el de su fichero, y es un nombre
  EscribeCrudo(D6, string.Join(#13#10, LasLineas).Replace('..\..\solo6', 'Kc Viejo'));
  R := S6.Call('delphi_build', ['project', D6, 'platform', 'Win64'], 600);
  Check('A6b control: un <ProjectName> que es un nombre (un .dproj renombrado) no se niega', Compilo(R), Copy(R, 1, 300));
end;

initialization
  Apunta('deploy_android_1301', 'deploy android 1.30.1 (la jaula de paclient --Clean)', TDeployAndroid1301);

end.
