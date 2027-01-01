unit Bat.AddJar141;

{ 1.41 (V34): delphi_config add-jar y remove-jar, un .jar propio en un proyecto de Android.

  Lo pidio un informe de campo: en el IDE es Target Platforms > Android > Libraries > Add, un JavaReference del .dproj, y
  ninguna orden lo escribia. La forma, la de cuatro ejemplos de Embarcadero (31-dic-2026).

    J1 add-jar: CFG-181, y el JavaReference detras de las unidades, con su Disabled vacio, y nada mas en el .dproj
    J2 otra vez, y con la ruta escrita de otra manera: CFG-182, y el .dproj igual
    J3 un Deploy de Android64: la clase del .jar, en un classes.dex del .apk
    J4 uno que el IDE tiene desmarcado (Disabled a True): add-jar lo marca
    J5 remove-jar: CFG-183, y el .dproj byte a byte como antes; el .jar sigue; y otra vez, CFG-184 (none)
    J6 negativas, sin tocar nada: sin una plataforma Android, lo que no es un .jar, uno que no esta, sin path
    J7 un .jar de fuera de las raices: ni se anade (GUARD-002) ni, escrito a mano en el .dproj, se compila (BUILD-050)

  De tests\python\test_add_jar_141.py. }

interface

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.NetEncoding, System.Zip, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  // com.ejemplo.hola.Saludo, compilada con javac --release 8 -g:none: aqui no hace falta un JDK para tenerla
  CLASE =
    'yv66vgAAADQADgoAAgADBwAEDAAFAAYBABBqYXZhL2xhbmcvT2JqZWN0AQAGPGluaXQ+AQADKClWCAAIAQASaG9sYSBkZSBsYSBiYXRlcmlhBw' +
    'AKAQAXY29tL2VqZW1wbG8vaG9sYS9TYWx1ZG8BAARDb2RlAQAEaG9sYQEAFCgpTGphdmEvbGFuZy9TdHJpbmc7ACEACQACAAAAAAACAAEABQAG' +
    'AAEACwAAABEAAQABAAAABSq3AAGxAAAAAAAJAAwADQABAAsAAAAPAAEAAAAAAAMSB7AAAAAAAAA=';
  SUYO = '        <JavaReference Include="libs\saludo.jar">'#13#10'            <Disabled/>'#13#10'        </JavaReference>'#13#10;

type
  TAddJar141 = class(TPrueba)
  strict private
    FApp, FProy: string;
    function Jar(const ARuta: string): string;
    function Cfg(const AComando: string; const APath: string = ''): string;
    function Despliega: string;
    function DexConLaClase(const AApk: string): Integer;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TAddJar141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TAddJar141.Jar(const ARuta: string): string;
begin
  Result := ARuta;
  CreaCarpeta(TPath.GetDirectoryName(ARuta));
  var Z := TZipFile.Create;
  try
    Z.Open(ARuta, zmWrite);
    Z.Add(TNetEncoding.Base64.DecodeStringToBytes(CLASE), 'com/ejemplo/hola/Saludo.class');
  finally
    Z.Free;
  end;
end;

function TAddJar141.Cfg(const AComando, APath: string): string;
begin
  if APath = '' then
    Result := Llama('delphi_config', ['command', AComando, 'project', FProy])
  else
    Result := Llama('delphi_config', ['command', AComando, 'project', FProy, 'path', APath]);
end;

function TAddJar141.Despliega: string;
begin
  Result := Llama('delphi_build', Obj(['project', FProy, 'platform', 'Android64', 'target', 'Deploy']), 900);
end;

{ Cuantos classes.dex del .apk llevan la clase del .jar. }
function TAddJar141.DexConLaClase(const AApk: string): Integer;
var
  Datos: TBytes;
begin
  Result := 0;
  if not Existe(AApk) then
    Exit;
  var Z := TZipFile.Create;
  try
    Z.Open(AApk, zmRead);
    for var N in Z.FileNames do
      if N.EndsWith('.dex') then
      begin
        Z.Read(N, Datos);
        if TEncoding.ANSI.GetString(Datos).Contains('Lcom/ejemplo/hola/Saludo;') then
          Inc(Result);
      end;
  finally
    Z.Free;
  end;
end;

procedure TAddJar141.Mide;
begin
  Arranca([], 900);
  FApp := Jaula + '\App';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', FApp]);
  FProy := FApp + '\App.dproj';
  Check('fixture: el proyecto nace', not Fallo(R) and Existe(FProy), Copy(R, 1, 300));
  var SuJar := Jar(FApp + '\libs\saludo.jar');

  // J6, lo de sin Android
  var Antes := Crudo(FProy);
  R := Cfg('add-jar', 'libs\saludo.jar');
  Check('J6 sin una plataforma Android: CFG-187, y el .dproj igual', Abre(R, SR_JAR_SIN_ANDROID_FMT) and (Crudo(FProy) = Antes),
    Copy(R, 1, 300));
  R := Llama('delphi_config', ['command', 'add-platform', 'project', FProy, 'platform', 'Android64']);
  Check('fixture: Android64', not Fallo(R), Copy(R, 1, 300));
  Antes := Crudo(FProy);

  R := Cfg('add-jar', 'libs\saludo.jar');
  var T := Crudo(FProy);
  Check('J1 add-jar: CFG-181, y el JavaReference del IDE detras de las unidades, y nada mas', Abre(R, SN_JAR_ADDED_FMT) and
    T.Contains('        </DCCReference>'#13#10 + SUYO) and (StringReplace(T, SUYO, '', []) = Antes), Copy(R, 1, 300));
  var R2 := Cfg('add-jar', '.\libs/SALUDO.jar');
  var R3 := Cfg('add-jar', SuJar);
  R := Cfg('add-jar', 'libs\saludo.jar');
  Check('J2 otra vez, y con la ruta escrita de otra manera: CFG-182, y el .dproj igual', Abre(R, SN_JAR_PRESENT_FMT) and
    Abre(R2, SN_JAR_PRESENT_FMT) and Abre(R3, SN_JAR_PRESENT_FMT) and (Crudo(FProy) = T),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Copy(R3, 1, 200)]));
  R := Cfg('add-jar', FApp + '\UMain.pas');
  R2 := Cfg('add-jar', 'libs\no.jar');
  R3 := Cfg('add-jar');
  var R4 := Cfg('remove-jar');
  Check('J6 lo que no es un .jar (CFG-185), uno que no esta (CFG-186) y sin path (CFG-188), y el .dproj igual',
    Abre(R, SR_JAR_NO_ES_JAR_FMT) and Abre(R2, SR_JAR_MISSING_FMT) and Abre(R3, SR_JAR_NEED_PATH) and Abre(R4, SR_JAR_NEED_PATH) and
    (Crudo(FProy) = T), Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Copy(R3, 1, 200), Copy(R4, 1, 200)]));

  R := Despliega;
  var Dentro := DexConLaClase(FApp + '\Android64\Debug\App\bin\App.apk');
  Check('J3 un Deploy de Android64: la clase del .jar, en un classes.dex del .apk', TJson.De(R)['success'].Si and (Dentro = 1),
    IntToStr(Dentro) + ' ' + Copy(R, 1, 500));

  var Sin := StringReplace(T, SUYO, SUYO.Replace('<Disabled/>', '<Disabled>True</Disabled>'), []);
  EscribeCrudo(FProy, Sin);
  R := Cfg('add-jar', 'libs\saludo.jar');
  Check('J4 uno desmarcado en el IDE: add-jar lo marca', (Sin <> T) and Abre(R, SN_JAR_ADDED_FMT) and (Crudo(FProy) = T),
    Copy(R, 1, 300));

  R := Cfg('remove-jar', 'libs\saludo.jar');
  Check('J5 remove-jar: CFG-183, el .dproj como antes y el .jar en su sitio', Abre(R, SN_JAR_REMOVED_FMT) and
    (Crudo(FProy) = Antes) and Existe(SuJar), Copy(R, 1, 300));
  R := Cfg('remove-jar', 'libs\saludo.jar');
  Check('J5 ...y otra vez: CFG-184, y que no tiene ninguno', Abre(R, SR_JAR_NO_ESTA_FMT) and R.Contains(SF_NINGUNO) and
    (Crudo(FProy) = Antes), Copy(R, 1, 300));

  var Ajeno := Jar(Base + '\fuera\ajeno.jar');
  R := Cfg('add-jar', Ajeno);
  Check('J7 uno de fuera de las raices: GUARD-002, y el .dproj igual', Abre(R, SR_JAIL_FMT) and (Crudo(FProy) = Antes),
    Copy(R, 1, 300));
  EscribeCrudo(FProy, StringReplace(T, 'libs\saludo.jar', Ajeno, []));
  R := Despliega;
  Check('J7 ...y escrito a mano en el .dproj, no se compila: BUILD-050', Es(R, SR_BUILD_LECTURA_FUERA_FMT) and
    R.Contains('JavaReference'), Copy(R, 1, 400));
end;

initialization
  Apunta('add_jar_141', 'add-jar 1.41', TAddJar141);

end.
