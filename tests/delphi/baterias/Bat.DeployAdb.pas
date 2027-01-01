unit Bat.DeployAdb;

{ E2E battery for the remote-deploy half: delphi_build target=Deploy and
  the delphi_adb tool (v0.34).

  Covers: the gate's vetting of profile/deviceid/address/device (one identifier
  rule, both access levels), target=Deploy in the whitelist, the minimal
  .deployproj + .dproj import generation for PAServer platforms (and that a
  second run never duplicates the import), the Android deploy generation
  (full apk staging map, AndroidManifest.template.xml seed, VerInfo fallback
  in the .dproj), delphi_adb's read commands answering, its functional
  refusals (no address / no apk / bad lines), and the read-only split
  (discover/devices/logcat read, connect/disconnect/install write).

  The apk itself (signing needs a healthy debug keystore) and the install on
  a live device are field-validated, not battery-validated.

  The happy deploy path (live PAServer / live device) is exercised in the
  field, like the paserver battery does.

  De tests\python\test_deploy_adb.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba,
    Lsp.Texts;

const
  NOMBRE_MDNS = 'adb-SERIE-AbCdEf (2)._adb-tls-connect._tcp';

type
  TDeployAdb = class(TPrueba)
  strict private
    ADBAD: string;
    ADBHost: string;
    function Server(const AMas: TArray<string> = nil): TCliente;
    function PasoPorAdb(const Sale: string): Boolean;
    function ListaDevices(const Sale: string): Boolean;
  public
    procedure Mide; override;
  end;

{ 1.15.1: perfil FALSO + su host permitido. Desde la 1.22.2 el deploy por perfil pasa por RemoteRunProjects (RUN-007/RUN-009), y por la RUTA del .dproj
  (RUN-022): los proyectos que esta bateria despliega a Linux64. Sin ella, cuatro checks del deploy salian con RUN-009 desde c871556. }
function TDeployAdb.Server(const AMas: TArray<string>): TCliente;
begin
  var Suyos := '';
  for var N in ['DeployCli', 'DeployProd', 'DeploySal', 'DeploySinCfg'] do
    Suyos := Suyos + IfThen(Suyos <> '', ';') + Base + '\' + N + '\' + N + '.dproj';
  var E: TArray<string> := ['DELPHI_MCP_ROOTS=' + Base, 'APPDATA=' + ADBAD, 'DELPHI_MCP_REMOTE_HOSTS=' + ADBHost, 'DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Suyos];
  Result := Arranca(E + AMas, 120, '', '', 'deploy-adb-battery');
end;

{ La orden LLEGO a adb: su 'device not found' vuelve diagnosticado por el servidor (SIN CONEXION). Un rechazo, un timeout o un error MCP no lo traen - 'que no diga RECHAZADO' lo cumplian tambien esos. }
function TDeployAdb.PasoPorAdb(const Sale: string): Boolean;
begin
  Result := Abre(Sale, SR_ADB_GONE_FMT);
end;

{ La respuesta de devices: un JSON con su lista (vacia aqui). }
function TDeployAdb.ListaDevices(const Sale: string): Boolean;
begin
  Result := TJson.De(Sale)['devices'].EsLista;
end;

procedure TDeployAdb.Mide;
var
  M: string;
  D: TJson;
  MLeido: string;
begin
  // su PROPIA copia del servidor (antes corria el compilado en su sitio, con los logs y temporales de la carpeta de la build)
  // perfil FALSO 'mcp-e2e-noprof' (Linux64) en un APPDATA de prueba, host 127.0.0.1 permitido: la puerta ProfileHostDenido
  // (fail-closed 1.15.1) lo deja pasar, y el deploy llega a generar el manifiesto y falla DESPUES en el PAClient (host caido),
  // que es lo que la bateria mide. No se despliega a ninguna maquina real.
  ADBAD := AppdataPerfil(Base, 'mcp-e2e-noprof', '127.0.0.1', 'Linux64');
  ADBHost := '127.0.0.1';
  var Srv_: TCliente := Server(['DELPHI_MCP_ADB_DEVICES=ZZZ-NO-EXISTE;127.0.0.1']);
  // ====================== delphi_adb: read commands ======================
  var Sale := Srv_.Call('delphi_adb', ['command', 'devices'], 60);
  try
    D := TJson.Cargado(Sale);
    Check('adb devices: JSON con lista', D['devices'].EsLista, Copy(Sale, 1, 200));
    Check('adb devices: note guia connect y el deploy por build', D['note'].Trae('connect') and D['note'].Trae('delphi_build'),
      Copy(Sale, 1, 300));
    // P7 de la 1.29.1: las columnas de adb van separadas por un tabulador, que salia como \t en el texto
    if D['devices'].Algo then
      Check('adb devices: ninguna linea lleva el tabulador de adb (columnas con dos blancos)',
        not Alguno(D.Debe('devices').Textos, function(const XLeido: string): Boolean
    begin
      Result := XLeido.Contains(#9);
    end), Copy(D.Debe('devices').Txt, 1, 3))
    else
      Writeln('NOTA: adb devices sin dispositivos: lo del tabulador no se mide aqui');
  except
    Check('adb devices: parsea', False, Copy(Sale, 1, 250));
  end;
  Sale := Srv_.Call('delphi_adb', ['command', 'discover'], 60);
  try
    D := TJson.Cargado(Sale);
    Check('adb discover: JSON con lista discovered', D['discovered'].EsLista, Copy(Sale, 1, 200));
    Check('adb discover: note explica el flujo connect / ip:port del developer', D['note'].Trae('connect'), Copy(Sale, 1, 300));
    if D['discovered'].Algo then
      Check('adb discover: ninguna linea lleva el tabulador de adb (columnas con dos blancos)',
        not Alguno(D.Debe('discovered').Textos, function(const XLeido: string): Boolean
    begin
      Result := XLeido.Contains(#9);
    end), Copy(D.Debe('discovered').Txt, 1, 3))
    else
      Writeln('NOTA: adb discover sin anuncios: lo del tabulador no se mide aqui');
  except
    Check('adb discover: parsea', False, Copy(Sale, 1, 250));
  end;
  // logcat answers (with no device attached adb's own error text comes back; either way it must NOT be a refusal nor a
  // protocol error)
  Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'lines', '50', 'device', 'ZZZ-NO-EXISTE'], 90);
  Check('adb logcat: responde sin rechazo', PasoPorAdb(Sale), Copy(Sale, 1, 200));
  // ====================== delphi_adb: dispatcher + functional refusals ======
  Sale := Srv_.Call('delphi_adb', ['command', 'nonsense']);
  Check('adb command invalido: lista los diez comandos', Es(Sale, SR_ADB_CMD) and Sale.Contains('discover') and
    Sale.Contains('run') and Sale.Contains('screenshot') and Sale.Contains('tap') and Sale.Contains('key'), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'run', 'device', 'ZZZ-NO-EXISTE']);
  Check('adb run sin app: rechazo con el nombre de paquete como camino', Rechazado(Sale) and Es(Sale, SR_ADB_NEED_APP) and
    Sale.Contains('"app"'), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'screenshot', 'device', 'ZZZ-NO-EXISTE']);
  // v1.0.14: "out" es opcional en toda la familia de capturas (CaptureTarget); sin el, la captura la guarda el servidor y la
  // devuelve. Lo que falle aqui sera el dispositivo, que no existe - nunca la falta de "out".
  Check('adb screenshot sin out: ya no se rechaza por faltar "out"', not (Rechazado(Sale) and Sale.Contains('"out"')) and
    PasoPorAdb(Sale), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'screenshot', 'device', 'ZZZ-NO-EXISTE', 'out', Base + '\captura.txt']);
  Check('adb screenshot out sin .png: rechazado', Rechazado(Sale) and Es(Sale, SR_CAPTURE_EXT_FMT) and Sale.Contains('.png'),
    Copy(Sale, 1, 200));
  Sale := Srv_.Call('delphi_adb', ['command', 'tap', 'device', 'ZZZ-NO-EXISTE']);
  Check('adb tap sin x/y: rechazo que guia al screenshot', Rechazado(Sale) and Es(Sale, SR_ADB_NEED_XY) and
    Sale.Contains('screenshot'), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'key', 'key', 'poweroff', 'device', 'ZZZ-NO-EXISTE']);
  Check('adb key fuera de whitelist: rechazada con el vocabulario', Rechazado(Sale) and Es(Sale, SR_ADB_KEY_FMT) and
    Sale.Contains('back') and Sale.Contains('appswitch'), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'connect']);
  Check('adb connect sin address: rechazo con formato ip:puerto', Rechazado(Sale) and Es(Sale, SR_ADB_NEED_ADDRESS) and
    Sale.Contains('address'), Copy(Sale, 1, 250));
  // V63 de la 1.23: adb connect sale con 0 aunque no conecte (medido con adb 37.0.0: "cannot connect to 127.0.0.1:1: ...
  // (10061)" y exit 0), y el servidor lo devolvia como EXITO. 127.0.0.1 esta en la lista de esta bateria y en su puerto 1 no
  // escucha nadie
  Sale := Srv_.Call('delphi_adb', ['command', 'connect', 'address', '127.0.0.1:1'], 60);
  Check('adb connect que no conecta: ADB-030 con lo que dijo adb y el emparejamiento de Android 11+ (ROJO contra ' +
      'r1222bt: salia como exito)', Abre(Sale, SR_ADB_CONNECT_FALLO_FMT) and Sale.Contains('127.0.0.1:1') and
    Sale.Contains('cannot connect') and Sale.Contains('adb pair'), Copy(Sale, 1, 300));
  Sale := Srv_.Call('delphi_adb', ['command', 'install', 'device', 'ZZZ-NO-EXISTE']);
  Check('adb install sin apk: rechazo con camino (delphi_build)', Rechazado(Sale) and Es(Sale, SR_ADB_NEED_APK) and
    Sale.Contains('apk') and Sale.Contains('delphi_build'), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'install', 'device', 'ZZZ-NO-EXISTE', 'apk', Base + '\no-such.apk']);
  Check('adb install apk inexistente: error honesto', Es(Sale, SR_ADB_NO_EXISTE_APK_FMT), Copy(Sale, 1, 250));
  // a lost/absent device must SAY so with the recovery path, never look like an empty log (field: the EDA51's wifi adb drops
  // itself after idle)
  Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'device', 'ZZZ-NO-EXISTE', 'lines', '5'], 60);
  Check('adb dispositivo perdido: aviso SIN CONEXION con camino de reconexion', Abre(Sale, SR_ADB_GONE_FMT) and
    Sale.Contains('connect') and Sale.Contains('discover'), Copy(Sale, 1, 300));
  // clients that type every param send lines=0 for "unset" (hermes' client, measured): 0 must mean the default, never a
  // rejection
  Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'lines', '0', 'device', 'ZZZ-NO-EXISTE'], 60);
  Check('adb logcat lines=0: tratado como default (no rechazo de rango)', not Es(Sale, SR_ADB_LINES_FMT) and
    Abre(Sale, SR_ADB_GONE_FMT), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'lines', '99999', 'device', 'ZZZ-NO-EXISTE']);
  Check('adb logcat lines=99999: rechazado', Rechazado(Sale) and Es(Sale, SR_ADB_LINES_FMT), Copy(Sale, 1, 200));
  // logcat out= dumps to a file the agent reads in ranges (field lesson: an inline dump of thousands of lines drowned a
  // 200k-context client)
  Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'device', 'ZZZ-NO-EXISTE', 'out', Base + '\volcado.md']);
  Check('adb logcat out sin .txt/.log: rechazado', Rechazado(Sale) and Es(Sale, SR_ADB_OUT_LOG) and Sale.Contains('.txt'),
    Copy(Sale, 1, 200));
  // lo que EL escritor del out= (ColocaContenido) negaria al colocar se dice a la ENTRADA, antes de adb - no tras un logcat de
  // hasta 55 s: una CARPETA con nombre de fichero, el atributo de solo lectura y una ruta que con el temporal de la
  // sustitucion no cabe (revisor de P4, 9-oct-2026). El dispositivo no existe: lo que pase la entrada contesta "no esta"
  var Carp := Base + '\carpeta.txt';
  CreaCarpeta(Carp);
  Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'device', 'ZZZ-NO-EXISTE', 'out', Carp]);
  Check('adb logcat out= que es una CARPETA: rechazado a la entrada (LSP-x is a folder)', Rechazado(Sale) and
    Es(Sale, SR_LSP_IS_FOLDER_FMT), Copy(Sale, 1, 200));
  var RO := Base + '\ro.txt';
  EscribeDos(RO, 'notas'#10);
  SoloLectura(RO, True);
  try
    Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'device', 'ZZZ-NO-EXISTE', 'out', RO]);
  finally
    SoloLectura(RO, False);
  end;
  Check('adb logcat out= de solo lectura: SYS-029 a la entrada', Rechazado(Sale) and Es(Sale, SR_SOLO_LECTURA_ATRIBUTO_FMT),
    Copy(Sale, 1, 200));
  var Larga_ := Base + '\' + StringOfChar('L', ((240 - Length(Base)) - 1) - 4) + '.txt';
  Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'device', 'ZZZ-NO-EXISTE', 'out', Larga_]);
  Check(Format('adb logcat out= de %d caracteres (no cabe con su temporal): GUARD-028 a la entrada', [Length(Larga_)]),
    Rechazado(Sale) and Es(Sale, SR_GUARD_RUTA_LARGA_FMT), Copy(Sale, 1, 200));
  // ...y nunca en una carpeta muerta, tampoco en la temporal vieja de una raiz: el logcat la admitia (su excepcion EnTemporal,
  // de cuando era la temporal del agente; desde el 2af de la 1.18.2 es un resto que todo otro escritor niega). V6 de la 1.23:
  // la pregunta vive en el escritor (ColocacionDenegada). La papelera, el control: ya se negaba
  var Filas1: TArray<TArray<string>> := [
    [TEMPORALES, SR_GUARD_DEAD_TEMP],
    [PAPELERA, SR_GUARD_DEAD_TRASH]];
  for var Fila in Filas1 do
  begin
    var Dir := Fila[0];
    var Msg := Fila[1];
    var Muerta := Base + '\' + Dir;
    CreaCarpeta(Muerta);
    Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'device', 'ZZZ-NO-EXISTE', 'out', Muerta + '\volcado.txt']);
    Check(Format('adb logcat out= dentro de %s: negado a la entrada', [Dir]), Rechazado(Sale) and Es(Sale, Msg),
      Copy(Sale, 1, 200));
  end;
  // ====================== gate: the device-token rule (both sinks) ==========
  Sale := Srv_.Call('delphi_adb', ['command', 'connect', 'address', '10.0.0.1:5555; rm -rf /']);
  Check('gate: address con metacaracteres rechazada', Rechazado(Sale) and Es(Sale, SR_ADB_TARGET_FMT), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'logcat', 'device', 'ser ial"x']);
  Check('gate: device sucio rechazado TAMBIEN en comando read', Rechazado(Sale) and Es(Sale, SR_ADB_TARGET_FMT),
    Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'connect', 'address', StringOfChar('a', 65)]);
  Check('gate: address de mas de 64 chars rechazada', Rechazado(Sale) and Es(Sale, SR_ADB_TARGET_FMT), Copy(Sale, 1, 200));
  Sale := Srv_.Call('delphi_adb', ['command', 'run', 'app', 'com.x; rm -rf /']);
  Check('gate: app (paquete) con metacaracteres rechazada', Rechazado(Sale) and Es(Sale, SR_ADB_APP_FMT), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'tap', 'x', '100; reboot', 'y', '5']);
  Check('gate: coordenada con metacaracteres rechazada', Rechazado(Sale) and Es(Sale, SR_ADB_XY_FMT), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_adb', ['command', 'key', 'key', 'back;reboot']);
  Check('gate: key con metacaracteres rechazada', Rechazado(Sale) and Es(Sale, SR_ADB_KEY_FMT), Copy(Sale, 1, 200));
  Sale := Srv_.Call('delphi_build', ['project', 'x.dproj', 'platform', 'Win64', 'profile', 'bad name!']);
  Check('gate build: profile sucio rechazado (misma regla que paserver name)', Rechazado(Sale) and
    Es(Sale, SR_PASERVER_NAME_FMT), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_build', ['project', 'x.dproj', 'platform', 'Win64', 'deviceid', 'x;y']);
  Check('gate build: deviceid sucio rechazado (misma regla que adb)', Rechazado(Sale) and Es(Sale, SR_ADB_TARGET_FMT),
    Copy(Sale, 1, 250));
  // D6 del revisor del paisaje de la 1.28: deviceid llega a msbuild (/p:DeviceId=) y era texto libre con solo los caracteres
  // juzgados; ahora uno de los dispositivos que el workspace permite, como el device de delphi_adb
  Sale := Srv_.Call('delphi_build', ['project', 'x.dproj', 'platform', 'Win64', 'deviceid', 'SERIAL-AJENO']);
  Check('gate build: deviceid limpio pero fuera de AdbAllowedDevices, negado (ADB-005, la lista de adb)', Rechazado(Sale) and
    Es(Sale, SR_ADB_ALLOWLIST_FMT), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_build', ['project', 'x.dproj', 'platform', 'Win64', 'deviceid', 'ZZZ-NO-EXISTE']);
  Check('gate build: control - un deviceid de la lista pasa la puerta (lo que diga despues es del build)',
    NoEs(Sale, SR_ADB_ALLOWLIST_FMT) and not Es(Sale, SR_ADB_TARGET_FMT) and Sale.Contains('x.dproj'), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_build', ['project', 'x.dproj', 'platform', 'Win64', 'target', 'Deploy;Evil']);
  Check('gate build: target compuesto rechazado (whitelist exacta)', Rechazado(Sale) and Es(Sale, SR_BUILD_TARGET_FMT) and
    Sale.Contains('target'), Copy(Sale, 1, 250));
  // ====================== deploy: manifest + import generation ==============
  var Cdir := Base + '\DeployCli';
  Sale := Srv_.Call('delphi_create', ['kind', 'project-console', 'dir', Cdir, 'name', 'DeployCli']);
  Check('create: proyecto console para deploy', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 150));
  var Dproj := Cdir + '\DeployCli.dproj';
  var Deployproj := Cdir + '\DeployCli.deployproj';
  // 1.16.0: solo se compila una plataforma que el proyecto declara (BUILD-046), como en el IDE: Linux64 entra en el proyecto
  // antes de desplegarla
  Srv_.Call('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project', Dproj]);
  // W26 de la 1.35: lo que se mide (el manifiesto, su import) lo hace el servidor ANTES de msbuild; el proyecto no compila
  // para que msbuild se pare antes de su paso de despliegue, que lanza el paclient REAL del IDE con el perfil falso (prueba
  // localhost:64211). Igual en los otros tres
  NoCompila(Dproj);
  // Deploy to a PAServer platform with a profile that does not exist: msbuild fails (no live PAServer here), but the manifest
  // half must happen BEFORE.
  Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy', 'profile',
    'mcp-e2e-noprof'], 600);
  Check('deploy Linux64: genera el .deployproj minimo', TFile.Exists(Deployproj), Copy(Sale, 1, 200));
  if TFile.Exists(Deployproj) then
  begin
    MLeido := TextoUtf8(Deployproj);
    // como los escribe el IDE: UTF-8 con BOM (en ASCII, un nombre no ASCII salia con '?'; P3-L1 de la 1.18.0)
    Check('deployproj: UTF-8 con UN BOM, como el del IDE', (Copy(Crudo(Deployproj), 1, 3) = 'ï»¿') and
      (Copy(Crudo(Deployproj), 1, 6).Substring(3) <> 'ï»¿'), Copy(Crudo(Deployproj), 1, 8));
    Check('deployproj: ProjectOutput + Deployment.targets + exec (Operation 1)', MLeido.Contains('ProjectOutput') and
      MLeido.Contains('CodeGear.Deployment.targets') and MLeido.Contains('<Operation>1</Operation>'), Copy(MLeido, 1, 300));
    Check('deployproj: ambos configs (Debug y Release)', MLeido.Contains('''Debug''') and MLeido.Contains('''Release'''),
      Copy(MLeido, 1, 300));
  end;
  var DprojLeido := TextoUtf8(Dproj);
  Check('dproj: linea de import del deployproj (la que escribe el IDE)', DprojLeido.Contains('MSBuildProjectName).deployproj'),
    Cola(DprojLeido, 500));
  var NFirst := Veces('MSBuildProjectName).deployproj', DprojLeido);
  // second run: import NOT duplicated, existing manifest NOT touched (revisor de baterias, 18-oct-2026) el generador es
  // determinista: regenerarlo daba los MISMOS bytes y el check no veia que se pisaba. Se le deja una marca del operador, como
  // haria el IDE al tocarlo, y tiene que seguir ahi
  if TFile.Exists(Deployproj) then
  begin
    M := Crudo(Deployproj);
    EscribeCrudo(Deployproj, StringReplace(M, '</Project>', '<!-- marca del operador -->'#13#10'</Project>', []));
  end;
  var Before: string;
  if TFile.Exists(Deployproj) then
    Before := Crudo(Deployproj)
  else
    Before := '';
  Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy', 'profile',
    'mcp-e2e-noprof'], 600);
  var Dproj2 := TextoUtf8(Dproj);
  Check('deploy repetido: el import NO se duplica', (Veces('MSBuildProjectName).deployproj', Dproj2) = NFirst),
    Format('antes=%d ahora=%d', [NFirst, Veces('MSBuildProjectName).deployproj', Dproj2)]));
  Check('deploy repetido: el .deployproj existente NO se toca (la marca del operador sigue)',
    Before.Contains('marca del operador') and (Crudo(Deployproj) = Before), Deployproj);
  // ====================== deploy con una configuracion PROPIA ================ El manifiesto que genera el servidor llevaba
  // 'Debug','Release' a fuego: con otra configuracion (Prod) msbuild no desplegaba NADA y decia exito, tras limpiar la carpeta
  // del destino (medido el 20-oct-2026 contra el Zorin). Los grupos, los de las configuraciones que el proyecto compila. Rojo
  // contra la 1.21.0
  var Pdir := Base + '\DeployProd';
  Sale := Srv_.Call('delphi_create', ['kind', 'project-console', 'dir', Pdir, 'name', 'DeployProd']);
  Check('create: proyecto console con una configuracion propia', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 150));
  var Pdproj := Pdir + '\DeployProd.dproj';
  var Pdeploy := Pdir + '\DeployProd.deployproj';
  Srv_.Call('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project', Pdproj]);
  NoCompila(Pdproj);
  // Prod, como la declara el IDE: su BuildConfiguration y su grupo de propiedades
  var X := TextoUtf8(Pdproj);
  var Nl := IfThen(X.Contains(#13#10), #13#10, #10);
  X := StringReplace(X, '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">',
    '    <PropertyGroup Condition="''$(Config)''==''Prod'' or ''$(Cfg_3)''!=''''">' + Nl + '        <Cfg_3>true</Cfg_3>' +
    Nl + '        <CfgParent>Base</CfgParent>' + Nl + '        <Base>true</Base>' + Nl + '    </PropertyGroup>' + Nl +
    '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">', []);
  X := StringReplace(X, '        <BuildConfiguration Include="Release">', '        <BuildConfiguration Include="Prod">' + Nl +
    '            <Key>Cfg_3</Key>' + Nl + '            <CfgParent>Base</CfgParent>' + Nl + '        </BuildConfiguration>' +
    Nl + '        <BuildConfiguration Include="Release">', []);
  EscribeCrudo(Pdproj, #$EF#$BB#$BF + AUtf8(X));
  var V := TJson.De(Srv_.Call('delphi_config', ['command', 'view', 'project', Pdproj]));
  Check('fixture: el proyecto declara Prod', V['configurations'].Trae('Prod'), V['configurations'].Txt);
  Sale := Srv_.Call('delphi_build', ['project', Pdproj, 'platform', 'Linux64', 'config', 'Prod', 'target', 'Deploy', 'profile',
    'mcp-e2e-noprof'], 600);
  if TFile.Exists(Pdeploy) then
    M := TextoUtf8(Pdeploy)
  else
    M := '';
  Check('deploy config=Prod: el manifiesto generado lleva el grupo de Prod (y los de Debug y Release)',
    M.Contains('''Prod''') and M.Contains('''Debug''') and M.Contains('''Release''') and M.Contains('Linux64\Prod\DeployProd'),
    UnoUOtro(Copy(M, 1, 600), Copy(Sale, 1, 300)));
  // A19 de la 1.23: el manifiesto MINIMO de un PAServer toma la carpeta de salida del build (set-output Compiled ->
  // Compiled\Linux64\Debug), por el mismo compositor que el de un manifiesto que ya existia; la escribia a mano en
  // Linux64\Debug
  var Sdir := Base + '\DeploySal';
  Srv_.Call('delphi_create', ['kind', 'project-console', 'dir', Sdir, 'name', 'DeploySal']);
  var Sdproj := Sdir + '\DeploySal.dproj';
  Srv_.Call('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project', Sdproj]);
  NoCompila(Sdproj);
  Srv_.Call('delphi_config', ['command', 'set-output', 'project', Sdproj, 'output', 'Compiled']);
  Sale := Srv_.Call('delphi_build', ['project', Sdproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy',
    'profile', 'mcp-e2e-noprof'], 600);
  var Ms: string;
  if TFile.Exists(Sdir + '\DeploySal.deployproj') then
    Ms := TextoUtf8(Sdir + '\DeploySal.deployproj')
  else
    Ms := '';
  Check('A19 deploy Linux64 con set-output: el manifiesto minimo despliega desde Compiled\Linux64\Debug (ROJO contra ' +
      'r1222ca: Linux64\Debug)', Ms.Contains('Compiled\Linux64\Debug\DeploySal') and
    not Ms.Contains('Include="Linux64\Debug\DeploySal"'), UnoUOtro(Copy(Ms, 1, 600), Copy(Sale, 1, 300)));
  // A35 de la 1.23: un proyecto que NO declara configuraciones compila cualquiera (ConfigDelBuild), y su manifiesto solo traia
  // Debug y Release: un Deploy de otra no enviaba nada. Ahora lleva tambien la del build
  var Ndir := Base + '\DeploySinCfg';
  Srv_.Call('delphi_create', ['kind', 'project-console', 'dir', Ndir, 'name', 'DeploySinCfg']);
  var Ndproj := Ndir + '\DeploySinCfg.dproj';
  Srv_.Call('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project', Ndproj]);
  NoCompila(Ndproj);
  X := TextoUtf8(Ndproj);
  X := TRegEx.Replace(X, '\s*<BuildConfiguration Include="[^"]*">.*?</BuildConfiguration>', '', [roSingleLine]);
  EscribeCrudo(Ndproj, #$EF#$BB#$BF + AUtf8(X));
  // (revisor de baterias de la 1.27) `not (.get(...) or [])` pasaba con {} (un view que fallara): la lista configurations la
  // compone view siempre (Mcp.Tools.Config), y tiene que estar VACIA
  var Rv := Srv_.Call('delphi_config', ['command', 'view', 'project', Ndproj]);
  V := TJson.De(Rv);
  Check('fixture A35: el proyecto no declara configuraciones', not Fallo(Rv) and V['configurations'].Vacia, Copy(Rv, 1, 300));
  Sale := Srv_.Call('delphi_build', ['project', Ndproj, 'platform', 'Linux64', 'config', 'Otra', 'target', 'Deploy', 'profile',
    'mcp-e2e-noprof'], 600);
  var Mn: string;
  if TFile.Exists(Ndir + '\DeploySinCfg.deployproj') then
    Mn := TextoUtf8(Ndir + '\DeploySinCfg.deployproj')
  else
    Mn := '';
  Check('A35 deploy config=Otra de un proyecto sin configuraciones: el manifiesto lleva su grupo (y los de siempre) ' +
      '(ROJO contra r1222ca)', Mn.Contains('''Otra''') and Mn.Contains('''Debug''') and Mn.Contains('''Release''') and
    Mn.Contains('Linux64\Otra\DeploySinCfg'), UnoUOtro(Copy(Mn, 1, 600), Copy(Sale, 1, 300)));
  // ====================== deploy Android: full staging generation =========== con la zona de biblioteca APAGADA (un workspace
  // con nombre que no la declara): la semilla de ObjRepos es de la instalacion del IDE y se lee por la puerta con el IDE como
  // lugar, no por la jaula; con la zona encendida la jaula ya la dejaba leer y su mutante seguia verde (P2 de la 1.18.0)
  Cierra(Srv_);
  Srv_ := Server(['DELPHI_MCP_ADB_DEVICES=ZZZ-NO-EXISTE;127.0.0.1', 'DELPHI_MCP_LIBRARY_ZONE=0']);
  var Fdir := Base + '\DeployFmx';
  Sale := Srv_.Call('delphi_create', ['kind', 'project-fmx', 'dir', Fdir, 'name', 'DeployFmx']);
  Check('create: proyecto FMX para el caso Android', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 150));
  // Android64 must be a declared platform for msbuild to compile it
  Sale := Srv_.Call('delphi_config', ['command', 'add-platform', 'project', Fdir + '\DeployFmx.dproj', 'platform',
    'Android64']);
  Check('config: Android64 anadida al proyecto FMX', Abre(Sale, SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT), Copy(Sale, 1, 200));
  // the run itself may or may not sign (machine keystore state) - the battery asserts the GENERATED artifacts, the apk is
  // field-validated
  Sale := Srv_.Call('delphi_build', ['project', Fdir + '\DeployFmx.dproj', 'platform', 'Android64', 'config', 'Debug',
    'target', 'Deploy'], 600);
  var Fdeploy := Fdir + '\DeployFmx.deployproj';
  Check('deploy Android: genera el .deployproj con el mapa de staging completo', TFile.Exists(Fdeploy), Copy(Sale, 1, 250));
  // (el D6b de test_deploy_remotehost, que sin perfil ya no llega a msbuild: V15 de la 1.23) la respuesta dice target
  // "Deploy", lo que se pidio (1.20.1: decia "Build;Deploy", que la entrada niega con BUILD-004), y el Deploy compilo ANTES:
  // un /t:Deploy solo reenvia el binario de antes
  Check('deploy Android: la respuesta dice target "Deploy" (lo que se pidio) y compilo antes (el .so existe)',
    (TJson.De(Sale)['target'].Txt = 'Deploy') and TFile.Exists(Fdir + '\Android64\Debug\libDeployFmx.so'), Copy(Sale, 1, 300));
  if TFile.Exists(Fdeploy) then
  begin
    MLeido := TextoUtf8(Fdeploy);
    Check('deployproj Android: UTF-8 con UN BOM, como el del IDE', Crudo(Fdeploy).StartsWith(#$EF#$BB#$BF) and
      not Crudo(Fdeploy).Substring(3).StartsWith(#$EF#$BB#$BF), Copy(Crudo(Fdeploy), 1, 8));
    Check('deployproj Android: manifest + so en arm64-v8a + iconos', MLeido.Contains('ProjectAndroidManifest') and
      MLeido.Contains('arm64-v8a') and MLeido.Contains('ic_launcher.png'), Copy(MLeido, 1, 300));
    // (revisor de baterias, 18-oct-2026) 0 == 0 pasaba sin stubs: si la instalacion los trae, tienen que estar
    var So := RaizDelIde(Srv_) + '\lib\android\debug\armeabi-v7a\libnative-activity.so';
    if TFile.Exists(So) then
      Check('deployproj Android: los stubs libnative salen de $(BDS), no inventados (y estan)',
        (Veces('libnative-activity.so', MLeido) > 0) and
        (Veces('libnative-activity.so', MLeido) = Veces('$(BDS)\lib\android\debug\', MLeido)), Copy(MLeido, 1, 300))
    else
      Writeln(Format('NOTA: la instalacion no trae libnative-activity.so (%s): los stubs no se miden', [So]));
  end;
  Check('deploy Android: siembra AndroidManifest.template.xml (semilla ObjRepos)',
    TFile.Exists(Fdir + '\AndroidManifest.template.xml'), Copy(Sale, 1, 200));
  var Fdproj := TextoUtf8(Fdir + '\DeployFmx.dproj');
  Check('dproj Android: fallback VerInfo (package/minSdk) condicionado a vacio', Fdproj.Contains('minSdkVersion') and
    Fdproj.Contains('''$(VerInfo_Keys)''=='''''), Cola(Fdproj, 600));
  // los numeros, los que trae el paquete de Android del IDE (ponia targetSdkVersion=35 con el IDE en 36)
  var Bpls := Ficheros(RaizDelIde(Srv_) + '\bin', 'IDEAndroidPlatform*.bpl');
  if Bpls <> nil then
  begin
    var Sdk := DeUtf16(Crudo(Bpls[0]));
    var Esperado := Format('%s;%s', [TRegEx.Match(Sdk, 'minSdkVersion=\d+').Value,
      TRegEx.Match(Sdk, 'targetSdkVersion=\d+').Value]);
    Check('dproj Android: minSdk y targetSdk, los del paquete de Android del IDE', Fdproj.Contains(Esperado), Esperado +
      ' / ' + Cola(Fdproj, 600));
  end
  else
    Writeln('NOTA: la instalacion no trae IDEAndroidPlatform*.bpl: los numeros del SDK no se miden');
  Check('dproj Android: import del deployproj presente', Fdproj.Contains('MSBuildProjectName).deployproj'), Cola(Fdproj, 400));
  try
    D := TJson.Cargado(Sale);
    Check('deploy Android: resultado declara el manifiesto generado', D.Trae('deployManifest') and
      D['deployManifest'].Trae('Android'), Copy(Sale, 1, 300));
  except
    Check('deploy Android: resultado parsea', False, Copy(Sale, 1, 300));
  end;
  // El binario de Android por EL nombrador (R11 de Fable, depuracion de la 1.23): lo que deja el compilador es lib delante de
  // lo que compone el build - lib<proyecto>.so, y con OutputExt lib<proyecto>.<ext> (medido el 23-oct-2026: libAndExt.mx) -;
  // ResolveBuildOutput solo probaba lib delante de un .so y con OutputExt no daba output
  var Fdproj_2 := Fdir + '\DeployFmx.dproj';
  Sale := Srv_.Call('delphi_build', ['project', Fdproj_2, 'platform', 'Android64', 'config', 'Debug'], 600);
  Check('build Android: output es lib<proyecto>.so', (TJson.De(Sale)['output'].Txt).EndsWith('\libDeployFmx.so'),
    Copy(Sale, 1, 300));
  Sale := Srv_.Call('delphi_config', ['command', 'set-property', 'project', Fdproj_2, 'name', 'OutputExt', 'value', 'mx',
    'platform', 'Android64', 'config', 'Debug']);
  Check('config: OutputExt=mx en Android64 Debug', Abre(Sale, SN_CFG_PROPERTY_PUESTA_FMT), Copy(Sale, 1, 200));
  Sale := Srv_.Call('delphi_build', ['project', Fdproj_2, 'platform', 'Android64', 'config', 'Debug'], 600);
  Check('build Android con OutputExt=mx: output es libDeployFmx.mx, el que deja el compilador (ROJO contra r1222r: no ' +
      'daba output)', (TJson.De(Sale)['output'].Txt).EndsWith('\libDeployFmx.mx'), Copy(Sale, 1, 300));
  // A19 de la 1.23: con set-output Compiled el build de Android lo deja TODO (AndroidManifest.xml, sus .xml de recursos,
  // lib<p>.so) en Compiled\Android64\Debug, y el manifiesto generado lo buscaba en Android64\Debug: el Deploy fallaba con
  // "Required local file Android64\Debug\AndroidManifest.xml not found" (medido contra r1222ca)
  var Adir := Base + '\DeployAndOut';
  Srv_.Call('delphi_create', ['kind', 'project-fmx', 'dir', Adir, 'name', 'DeployAndOut']);
  var Adproj := Adir + '\DeployAndOut.dproj';
  Srv_.Call('delphi_config', ['command', 'add-platform', 'project', Adproj, 'platform', 'Android64']);
  Srv_.Call('delphi_config', ['command', 'set-output', 'project', Adproj, 'output', 'Compiled']);
  Sale := Srv_.Call('delphi_build', ['project', Adproj, 'platform', 'Android64', 'config', 'Debug', 'target', 'Deploy'], 600);
  var Ma: string;
  if TFile.Exists(Adir + '\DeployAndOut.deployproj') then
    Ma := TextoUtf8(Adir + '\DeployAndOut.deployproj')
  else
    Ma := '';
  // (en el JSON la comilla va escapada)
  Check('A19 deploy Android con set-output: el manifiesto toma la carpeta del build y el Deploy encuentra su ' +
      'AndroidManifest.xml (ROJO contra r1222ca)', Ma.Contains('Compiled\Android64\Debug\AndroidManifest.xml') and
    Ma.Contains('Compiled\Android64\Debug\libDeployAndOut.so') and not Sale.Contains('Required local file'),
    Dice([Copy(Ma, 1, 400), Copy(Sale, 1, 300)]));
  // 2ai de la 1.18.2: por stdio no hay enlace de descarga, y una captura con inline=false sin out= se quedaba en nuestra casa
  // sin nadie que la recogiera. Se niega ANTES de tocar el dispositivo (CAPT-012): sin dispositivo vale
  Sale := Srv_.Call('delphi_adb', ['command', 'screenshot', 'device', '127.0.0.1', 'inline', False]);
  Check('screenshot inline=false sin out= por stdio: CAPT-012 antes de llegar a adb (2ai)', Rechazado(Sale) and
    Es(Sale, SR_CAPTURE_SIN_SALIDA) and not PasoPorAdb(Sale), Copy(Sale, 1, 250));
  Cierra(Srv_);
  // ====================== read-only split ===================================
  var RoLeido: TCliente := Server(['--readonly', 'DELPHI_MCP_ADB_DEVICES=127.0.0.1']);
  Sale := RoLeido.Call('delphi_adb', ['command', 'devices'], 60);
  Check('readonly: devices sigue abierto', not Es(Sale, SR_READ_ONLY_FMT) and Sale.Contains('devices') and ListaDevices(Sale),
    Copy(Sale, 1, 200));
  Sale := RoLeido.Call('delphi_adb', ['command', 'logcat', 'lines', '20', 'device', '127.0.0.1'], 90);
  Check('readonly: logcat sigue abierto (debug del dispositivo es lectura)', not Es(Sale, SR_READ_ONLY_FMT) and
    PasoPorAdb(Sale), Copy(Sale, 1, 200));
  Sale := RoLeido.Call('delphi_adb', ['command', 'connect', 'address', '127.0.0.1:5555']);
  Check('readonly: connect rechazado', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 250));
  Sale := RoLeido.Call('delphi_adb', ['command', 'disconnect', 'address', '127.0.0.1:5555']);
  Check('readonly: disconnect rechazado', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 250));
  Sale := RoLeido.Call('delphi_adb', ['command', 'install', 'apk', 'x.apk', 'device', '127.0.0.1']);
  Check('readonly: install rechazado', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 250));
  Sale := RoLeido.Call('delphi_adb', ['command', 'run', 'app', 'com.embarcadero.X', 'device', '127.0.0.1']);
  Check('readonly: run rechazado (ejecutar en el dispositivo es write)', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT),
    Copy(Sale, 1, 250));
  Sale := RoLeido.Call('delphi_adb', ['command', 'stop', 'app', 'com.embarcadero.X', 'device', '127.0.0.1']);
  Check('readonly: stop rechazado (V64: parar una app es write)', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT),
    Copy(Sale, 1, 250));
  // screenshot sin out= MIRA: la captura es trabajo nuestro, en la casa del servidor y no en la jaula (2af), y la juzgan los
  // dispositivos permitidos; con out= escribe un fichero de la jaula y se niega a la entrada (2ab de la 1.18.2; antes se
  // negaba entero por "escribe la captura", r11a H5)
  Sale := RoLeido.Call('delphi_adb', ['command', 'screenshot', 'device', '127.0.0.1']);
  Check('readonly: screenshot sin out= pasa la puerta y llega a adb (mirar es lectura, 2ab)',
    not Es(Sale, SR_READ_ONLY_FMT) and PasoPorAdb(Sale), Copy(Sale, 1, 250));
  Sale := RoLeido.Call('delphi_adb', ['command', 'screenshot', 'device', '127.0.0.1', 'out', Base + '\ro.png']);
  Check('readonly: screenshot con out= rechazado a la entrada (escribe en la jaula, 2ab)', Rechazado(Sale) and
    Es(Sale, SR_READ_ONLY_FMT) and Sale.Contains('screenshot out=') and not Existe(Base + '\ro.png'), Copy(Sale, 1, 250));
  Sale := RoLeido.Call('delphi_adb', ['command', 'tap', 'x', '1', 'y', '1', 'device', '127.0.0.1']);
  Check('readonly: tap rechazado', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 250));
  Sale := RoLeido.Call('delphi_adb', ['command', 'key', 'key', 'back', 'device', '127.0.0.1']);
  Check('readonly: key rechazada', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 250));
  Cierra(RoLeido);
  // ============== device allowlist (AdbAllowedDevices por workspace) ======== configured -> ONLY those targets, and every
  // device-addressing command must name its device explicitly (an implicit target could be an unlisted one)
  var Al: TCliente := Server(['DELPHI_MCP_ADB_DEVICES=10.9.9.9;SERIALX']);
  Sale := Al.Call('delphi_adb', ['command', 'devices'], 60);
  Check('allowlist: devices (listar) sigue abierto', not Es(Sale, SR_ADB_ALLOWLIST_FMT) and Sale.Contains('devices') and
    ListaDevices(Sale), Copy(Sale, 1, 200));
  Sale := Al.Call('delphi_adb', ['command', 'connect', 'address', '192.0.2.163:5556']);
  Check('allowlist: connect a IP fuera de lista rechazado', Rechazado(Sale) and Es(Sale, SR_ADB_ALLOWLIST_FMT),
    Copy(Sale, 1, 250));
  Sale := Al.Call('delphi_adb', ['command', 'disconnect', 'address', '10.9.9.9:5555']);
  // pasar la puerta = el disconnect llego a adb, que contesta por esa direccion
  Check('allowlist: address de la lista pasa la puerta (matchea por host)', not Es(Sale, SR_ADB_ALLOWLIST_FMT) and
    LlegoAAdb(Sale) and Sale.Contains('10.9.9.9:5555'), Copy(Sale, 1, 200));
  Sale := Al.Call('delphi_adb', ['command', 'run', 'app', 'com.embarcadero.X']);
  Check('allowlist: comando sin device explicito rechazado', Rechazado(Sale) and Es(Sale, SR_ADB_ALLOWLIST_DEVICE) and
    Sale.Contains('AllowedDevices') and Sale.Contains('device'), Copy(Sale, 1, 250));
  Sale := Al.Call('delphi_adb', ['command', 'logcat', 'device', 'SERIALX', 'lines', '5'], 60);
  Check('allowlist: device serial de la lista pasa la puerta', not Es(Sale, SR_ADB_ALLOWLIST_FMT) and
    not Es(Sale, SR_READ_ONLY_FMT) and PasoPorAdb(Sale), Copy(Sale, 1, 200));
  Sale := Al.Call('delphi_adb', ['command', 'logcat', 'device', 'SERIAL-OTRO', 'lines', '5']);
  Check('allowlist: device fuera de lista rechazado TAMBIEN en comando read', Rechazado(Sale) and
    Es(Sale, SR_ADB_ALLOWLIST_FMT), Copy(Sale, 1, 250));
  Cierra(Al);
  // V223: adb numera un nombre mDNS repetido ("adb-X (2)._adb-tls-connect._tcp") y solo acepta ese nombre entero en -s (medido
  // con la tablet: ni sin sufijo ni con el serial). Se nombra como lo lista devices y la lista del workspace lo reconoce sin
  // el numero. El nombre llega a adb como UN argumento: lo dice su "device '...' not found" con el nombre entero.
  var Md: TCliente := Server(['DELPHI_MCP_ADB_DEVICES=adb-SERIE-AbCdEf._adb-tls-connect._tcp']);
  Sale := Md.Call('delphi_adb', ['command', 'logcat', 'device', NOMBRE_MDNS, 'lines', '5'], 60);
  Check('V223 un nombre mDNS numerado pasa la puerta y llega entero a adb (ROJA: ADB-018)',
    not Es(Sale, SR_ADB_TARGET_FMT) and not Es(Sale, SR_ADB_ALLOWLIST_FMT) and LlegoAAdb(Sale) and
    Sale.Contains(NOMBRE_MDNS), Copy(Sale, 1, 300));
  Sale := Md.Call('delphi_adb', ['command', 'logcat', 'device', 'adb-SERIE-AbCdEf._adb-tls-connect._tcp', 'lines', '5'], 60);
  Check('V223 sin el numero, como siempre: pasa la puerta', not Es(Sale, SR_ADB_TARGET_FMT) and
    not Es(Sale, SR_ADB_ALLOWLIST_FMT) and LlegoAAdb(Sale), Copy(Sale, 1, 300));
  Sale := Md.Call('delphi_adb', ['command', 'logcat', 'device', 'adb-OTRO-AbCdEf (2)._adb-tls-connect._tcp', 'lines', '5']);
  Check('V223 otro nombre numerado, fuera de la lista: rechazado', Rechazado(Sale) and Es(Sale, SR_ADB_ALLOWLIST_FMT),
    Copy(Sale, 1, 300));
  for var Malo in ['adb-SERIE-AbCdEf (2)&calc._adb-tls-connect._tcp', 'adb-SERIE-AbCdEf (a)._adb-tls-connect._tcp',
    'adb-SERIE-AbCdEf ()._adb-tls-connect._tcp', 'adb-SERIE-AbCdEf (2) (3)._adb-tls-connect._tcp',
    'adb-SERIE-AbCdEf  (2)._adb-tls-connect._tcp', 'adb-SERIE-AbCdEf (2)_adb-tls-connect._tcp', '-x (2)._adb-tls-connect._tcp',
    ' (2)._adb-tls-connect._tcp', 'adb-SERIE-AbCdEf (2).x y', 'adb-SERIE-AbCdEf (2)." -s otro'] do
  begin
    Sale := Md.Call('delphi_adb', ['command', 'logcat', 'device', Malo, 'lines', '5']);
    // (revisor de baterias de la 1.27) con `or SR_ADB_ALLOWLIST_FMT` la lista blanca tapaba la gramatica: ninguno esta en la
    // lista, asi que sin BadDeviceName seguia verde. Lo niega la GRAMATICA (ADB-018), antes que la lista
    Check(Format('V223 lo que no tiene esa forma sigue negado: %s', [Repr(Malo)]), Abre(Sale, SR_ADB_TARGET_FMT),
      Copy(Sale, 1, 300));
  end;
  Sale := Md.Call('delphi_adb', ['command', 'logcat', 'device', 'adb-SERIE-AbCdEf (2)._adb-tls-connect._tcp' +
    StringOfChar('x', 30), 'lines', '5']);
  Check('V223 el tope de longitud cuenta el nombre entero', Rechazado(Sale) and Es(Sale, SR_ADB_TARGET_FMT),
    Copy(Sale, 1, 300));
  Sale := Md.Call('delphi_adb', ['command', 'connect', 'address', NOMBRE_MDNS]);
  Check('V223 address sigue siendo ip:port: el nombre numerado no vale ahi', Rechazado(Sale) and Es(Sale, SR_ADB_TARGET_FMT),
    Copy(Sale, 1, 300));
  Cierra(Md);
  // v0.98: SIN lista ya no hay barra libre - ausente = NINGUN dispositivo, como toda lista por workspace. El unico fail-open
  // del adb, cerrado.
  var Noal: TCliente := Server;
  Sale := Noal.Call('delphi_adb', ['command', 'run', 'app', 'com.embarcadero.X']);
  Check('sin lista: comando con device implicito RECHAZADO (fail closed)', Rechazado(Sale) and
    Es(Sale, SR_ADB_ALLOWLIST_DEVICE) and Sale.Contains('AdbAllowedDevices'), Copy(Sale, 1, 250));
  Sale := Noal.Call('delphi_adb', ['command', 'stopp']);
  Check('un comando que no existe: la negativa lista stop (ADB-001)', Es(Sale, SR_ADB_CMD) and Sale.Contains('| stop |'),
    Copy(Sale, 1, 300));
  Sale := Noal.Call('delphi_adb', ['command', 'stop', 'app', 'com.embarcadero.X']);
  Check('sin lista: stop con device implicito, igual (V64)', Rechazado(Sale) and Es(Sale, SR_ADB_ALLOWLIST_DEVICE),
    Copy(Sale, 1, 250));
  Sale := Noal.Call('delphi_adb', ['command', 'connect', 'address', '192.0.2.163:5555']);
  Check('sin lista: hasta un connect explicito se rechaza (lista vacia = nada)', Rechazado(Sale) and
    Es(Sale, SR_ADB_ALLOWLIST_FMT), Copy(Sale, 1, 250));
  Sale := Noal.Call('delphi_adb', ['command', 'devices'], 60);
  Check('sin lista: listar devices sigue abierto (es solo mirar)', not Fallo(Sale) and ListaDevices(Sale), Copy(Sale, 1, 200));
  Cierra(Noal);
end;

initialization
  Apunta('deploy_adb', 'deploy-adb battery', TDeployAdb);

end.
