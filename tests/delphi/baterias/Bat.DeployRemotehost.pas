unit Bat.DeployRemotehost;

{ R1: delphi_build target=Deploy con un perfil cuyo host NO esta en RemoteHosts
  llega al PAServer sin pasar por la puerta que SI aplican test-connection,
  get-sdk y remote-run (ProfileHostDenido). El motor de deploy la salta.

  Servidor de prueba con RemoteHosts restringido a 127.0.0.1 (via
  DELPHI_MCP_REMOTE_HOSTS, sin tocar el settings.ini de produccion) y un APPDATA de
  PRUEBA con un perfil FALSO que apunta a 192.0.2.1 (TEST-NET-1: nada responde). Era
  el perfil REAL del IDE (linux-desktop, el Zorin): si la puerta volviera atras, la
  bateria desplegaba alli (revisor de baterias de la 1.27; la norma V52).

    D1  control: la puerta restringida DENIEGA test-connection a ese perfil
    D2  delphi_build target=Deploy al MISMO perfil es denegado por la MISMA
        puerta (hoy ROJO: el deploy lo salta y llega a marcar/lanzar PAClient)
    D5  el MISMO deploy SIN profile=, con el perfil declarado en el PROYECTO
        (set-profile): msbuild lee $(Profile) del .dproj, asi que la puerta
        juzga ese (medido 2026-10-06 con la primera version del arreglo, que
        solo miraba el argumento: E0003 contra ese host). Discrimina: el perfil del
        IDE no esta en el APPDATA de prueba, asi que tomarlo daria "no existe"
    D6  sin perfil en la llamada ni en el proyecto: el que el IDE tiene para la
        plataforma (como el IDE; 24-oct-2026), juzgado por la misma puerta (aqui no
        esta en el APPDATA de prueba: "no existe", con su nombre); sin ninguno,
        BUILD-058 antes de compilar (V15 de la 1.23: msbuild recibia /p:Profile=
        vacio y paraba con "Missing profile name" tras 41 s). Se aflojo el 24-oct
        a "cualquier negativa", que aceptaba BUILD-058, justo "no tomo el del IDE"
    D7  remote-run y D8 delphi_desktop con un perfil que NO existe y argumentos
        validos: negados con su motivo (punto 2, la puerta falla cerrado)
    (D9 RETIRADA en la 1.27: el DefaultProfile de EnvOptions.proj ya no interviene,
    un deploy sin perfil no llega a msbuild -BUILD-058 o el perfil del IDE juzgado-,
    y pasaba por PAS-053)

  De tests\python\test_deploy_remotehost.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  HOST_PERFIL = '192.0.2.1';
  PERMITIDO = '127.0.0.1';
  SDK = 'mcp-rh';

type
  TDeployRemotehost = class(TPrueba)
  strict private
    function Marco(const Sale: string): Boolean;
  public
    procedure Mide; override;
  end;

{ Si la respuesta dice que se llego a contactar el host del perfil. }
function TDeployRemotehost.Marco(const Sale: string): Boolean;
begin
  Result := Sale.Contains('Connecting to ' + HOST_PERFIL) or (Sale.Contains('E0003') and Sale.Contains(HOST_PERFIL));
end;

procedure TDeployRemotehost.Mide;
var
  DELIDE: string;
begin
  // FALSO, en el APPDATA de prueba
  var Perfil := Format('mcp-rh-%d', [GetCurrentProcessId]);
  // TEST-NET-1: nada responde, y no esta en RemoteHosts
  // lo unico que esta en RemoteHosts aqui
  // un SDK Linux64 FALSO, en el mismo APPDATA
  var AD := AppdataPerfil(Base, Perfil, HOST_PERFIL, 'Linux64');
  var Sysroot := Base + '\sysroot-falso';
  CreaCarpeta(Sysroot);
  for var Ver in Nombres(AD + '\Embarcadero\BDS') do
  begin
    Escribe(AD + '\Embarcadero\BDS\' + Ver + '\' + SDK + '.sdk',
      Crlf(Format('<?xml version="1.0" encoding="utf-8"?>'#10'<Project ' +
          'xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10'    ' +
          '<Profile_platform>Linux64</Profile_platform>'#10'    <Profile_sysroot>%s</Profile_sysroot>'#10'  ' +
          '</PropertyGroup>'#10'</Project>'#10, [Sysroot])));
  end;
  // D7/D8: los interruptores de remote-run abiertos, para que lo que niegue sea el PERFIL y no AllowRemoteRun ni la lista
  Arranca(['DELPHI_MCP_REMOTE_HOSTS=' + PERMITIDO, 'APPDATA=' + AD, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS=all'], 600);
  // D1 control: la puerta restringida (RemoteHosts=127.0.0.1) deniega el perfil
  var Tc := Llama('delphi_paserver', ['command', 'test-connection', 'name', Perfil]);
  Check('D1 control: test-connection al perfil de host no permitido es DENEGADO por la puerta', Rechazado(Tc) and
    Es(Tc, SR_PASERVER_HOST_DENIED_FMT) and Tc.Contains(HOST_PERFIL), Copy(Tc, 1, 400));
  // proyecto console Linux64 para poder desplegar
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'DeployTest', 'dir', Jaula + '\DeployTest']);
  var Dproj := Jaula + '\DeployTest\DeployTest.dproj';
  Check('fixture: el proyecto nace', not Fallo(R) and TFile.Exists(Dproj), Copy(R, 1, 200));
  R := Llama('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'sdk', SDK, 'project', Dproj]);
  Check('fixture: Linux64 entra en el proyecto con el SDK de prueba', not Fallo(R), Copy(R, 1, 200));
  // D6: sin perfil en la llamada ni en el proyecto, el que el IDE tiene para la plataforma (RemoteProfiles\Default_Linux64:
  // como despliega el IDE, UNO para todos sus proyectos; David, 24-oct-2026), y JUZGADO como cualquiera: aqui no esta en el
  // APPDATA de prueba y la puerta lo niega por "no existe", con su nombre, antes de compilar. Sin ninguno en el registro (el
  // mismo que ve este servidor), BUILD-058
  var VER_2 := InstalacionActiva(Srv)['version'];
  try
    DelIde := ValorDelIde('RemoteProfiles', 'Default_Linux64');
  except
    DELIDE := '';
  end;
  var Sale := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy'], 600);
  var Binario := Jaula + '\DeployTest\Linux64\Debug\DeployTest';
  if DELIDE <> '' then
    Check(Format('D6 deploy sin perfil en la llamada ni en el proyecto: toma el del IDE (%s) y la puerta lo juzga (no ' +
        'esta en este APPDATA: no existe), sin BUILD-058 ni marcar', [DELIDE]), Rechazado(Sale) and
      Es(Sale, SR_PROFILE_NO_EXISTE_FMT) and Sale.Contains(DELIDE) and not Es(Sale, SR_BUILD_DEPLOY_SIN_PERFIL_FMT) and
      not Marco(Sale), Copy(Sale, 1, 400))
  else
    Check('D6 deploy sin perfil en ningun sitio: BUILD-058 antes de compilar, sin marcar ni msbuild',
      Abre(Sale, SR_BUILD_DEPLOY_SIN_PERFIL_FMT) and not Sale.Contains('Missing profile name') and not Marco(Sale) and
      not TFile.Exists(Binario), Copy(Sale, 1, 400));
  // D2: el deploy al perfil de host no permitido, denegado por la MISMA puerta, SIN marcar el host
  Sale := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy', 'profile',
    Perfil], 600);
  Check('D2 el deploy al host no permitido es denegado por la puerta (no llega a marcarlo)', Rechazado(Sale) and
    Es(Sale, SR_PASERVER_HOST_DENIED_FMT) and Sale.Contains(HOST_PERFIL) and not Marco(Sale), Copy(Sale, 1, 500));
  // D3 (punto 2): un perfil que NO existe se NIEGA con su motivo (fail-closed), no se deja pasar al deploy (antes
  // ProfileHostDenido devolvia '' y pasaba).
  Sale := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy', 'profile',
    'noexiste'], 300);
  Check('D3 deploy con perfil inexistente: NEGADO con su motivo (fail-closed, no compila ni marca)',
    Es(Sale, SR_PROFILE_NO_EXISTE_FMT) and not Sale.Contains('"total"'), Copy(Sale, 1, 300));
  // D4 (nombre con espacios): '  <perfil>  ' se juzga IGUAL que '<perfil>' -denegado por su host, no "no existe"-. GUARDA, no
  // check con mutante: quitar el Trim del nombrador la deja en verde (medido 2026-10-06), porque el deploy recorta el nombre
  // ANTES y la puerta y msbuild usan ese mismo valor; se pone roja si alguien vuelve a juzgar uno y usar otro.
  Sale := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy', 'profile',
    Format('  %s  ', [Perfil])], 300);
  Check('D4 perfil con espacios: la puerta lo encuentra (Trim) y lo niega por su host, no por "no existe"',
    Es(Sale, SR_PASERVER_HOST_DENIED_FMT) and Sale.Contains(HOST_PERFIL), Copy(Sale, 1, 300));
  // D5: el perfil lo declara el PROYECTO y la llamada no lo nombra. msbuild lee $(Profile) del .dproj: la puerta tiene que
  // juzgar ESE.
  R := Llama('delphi_config', ['command', 'set-profile', 'platform', 'Linux64', 'profile', Perfil, 'project', Dproj]);
  Check('D5 previo: set-profile deja el perfil en el proyecto', Abre(R, SN_CONFIG_PROFILE_PUESTO_FMT), Copy(R, 1, 200));
  Sale := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy'], 600);
  Check('D5 deploy SIN profile= con el perfil del proyecto: la puerta lo niega por su host y no marca',
    Es(Sale, SR_PASERVER_HOST_DENIED_FMT) and Sale.Contains(HOST_PERFIL) and not Marco(Sale), Copy(Sale, 1, 400));
  // D7/D8 (punto 2 en los otros llamadores de la puerta): argumentos validos y un perfil que NO existe -> negado con su
  // motivo, antes de lanzar nada.
  Sale := Llama('delphi_paserver', ['command', 'remote-run', 'name', 'noexiste', 'project', Dproj]);
  Check('D7 remote-run con perfil inexistente: NEGADO con su motivo (fail-closed)', Es(Sale, SR_PROFILE_NO_EXISTE_FMT),
    Copy(Sale, 1, 300));
  Sale := Llama('delphi_desktop', ['command', 'screenshot', 'profile', 'noexiste']);
  Check('D8 delphi_desktop con perfil inexistente: NEGADO con su motivo (fail-closed)', Es(Sale, SR_PROFILE_NO_EXISTE_FMT),
    Copy(Sale, 1, 300));
end;

initialization
  Apunta('deploy_remotehost', 'deploy RemoteHosts battery', TDeployRemotehost);

end.
