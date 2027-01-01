unit Bat.Sdk;

{ E2E battery: UN SDK = UNA CARPETA, y quien elige con cual se compila.

  RAD Studio's own model - the one it uses for the Android SDKs - is a folder per
  SDK, each described by a <name>.sdk file in the IDE's APPDATA, and the project
  saying which one it builds with (the PlatformSDK property, read by
  CodeGear.Profiles.Targets). Until 2026-09-20 get-sdk ignored all that and
  always wrote "Linux64.sdk", so pulling a second target's sysroot landed ON TOP
  of the first: measured on the operator's machine, that folder held the
  Debian/Ubuntu tree AND the Red Hat one, two libc.so.6 (2.39 and 2.43) and two
  gcc trees, with both lib dirs on the linker's path.

  This battery drives the DECISION side of that change, which is the part that
  can be measured without pulling gigabytes from a live Linux:

    1  two SDKs registered and nobody says which -> the build REFUSES and names
       them, instead of picking one at random;
    2  a name that does not exist            -> refused, listing what there is;
    3  the project declares its PlatformSDK  -> that one wins and the answer says so;
    3b ...written in another case (DOS.SDK)  -> the build uses and names the IDE's spelling, and msbuild gets
       it (5L10b of the 1.35 review: the canonical name had no battery);
    4  exactly one SDK registered            -> it is used, and the answer names it.

  APPDATA is redirected to a throwaway folder, so the IDE profiles directory the
  server reads is the battery's own and the operator's real SDKs are not touched.

  De tests\python\test_sdk.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TSdk = class(TPrueba)
  strict private
    VER: string;
    function Server(const EnvExtra: array of const): TCliente;
    function SdkDelGrupo(const Xml: string; const Plat: string): TArray<string>;
    procedure SdkFile(const Path: string; const Platform: string = 'Linux64'; const Sysroot: string = '');
    function Sysroot(const Nombre: string; const Libcs: TArray<string>): string;
    function AsientosDelIde(const Nombre: string): TArray<string>;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TSdk.SitioDelExe: string;
begin
  Result := '';
end;

{ El servidor por stdio, con el entorno que le pongamos (plazo 300 s). }
function TSdk.Server(const EnvExtra: array of const): TCliente;
begin
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Jaula];
  Env := Env + EntornoDe(EnvExtra);
  Result := Arranca(Env, 300);
end;

{ Los PlatformSDK que el .dproj fija en el grupo de ESA plataforma (PropertyGroup Condition="'$(Base_<plat>)'!=''"), que es donde lo lee msbuild para ella. }
function TSdk.SdkDelGrupo(const Xml: string; const Plat: string): TArray<string>;
begin
  var Grupos := Todas(Xml, '(?s)' + Format('<PropertyGroup Condition="\''\$\(Base_%s\)\''!=\''\''">(.*?)</PropertyGroup>',
    [TRegEx.Escape(Plat)]));
  Result := (if Grupos = nil then nil else Todas(string.Join(#10, Grupos), '<PlatformSDK>([^<]*)</PlatformSDK>'));
end;

{ Un .sdk minimo pero con la forma real: lo que se lee es su plataforma. }
procedure TSdk.SdkFile(const Path: string; const Platform: string = 'Linux64'; const Sysroot: string = '');
begin
  CreaCarpeta(ExtractFileDir(Path));
  Escribe(Path, Crlf(Format('<?xml version="1.0" encoding="utf-8"?>'#10'<Project ' +
      'xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10'    ' +
      '<Profile_platform>%s</Profile_platform>'#10'    <Profile_sysroot>%s</Profile_sysroot>'#10'  ' +
      '</PropertyGroup>'#10'</Project>'#10, [Platform, UnoUOtro(Sysroot, Base + '\sysroot-falso')])));
end;

{ Un sysroot de mentira con un libc.so.6 en cada ruta que se le diga. }
function TSdk.Sysroot(const Nombre: string; const Libcs: TArray<string>): string;
begin
  var Raiz := Base + '\' + Nombre;
  for var Rel in Libcs do
  begin
    var D := Raiz + '\' + string.Join('\', Rel.Split(['/']));
    CreaCarpeta(D);
    EscribeCrudo(D + '\libc.so.6', 'no soy un ELF, solo hago bulto');
  end;
  // el cargador que TODA distro trae en /lib64, tambien las Debian: es lo que confundia al detector de mezclas (medido
  // 2026-09-20)
  CreaCarpeta(Raiz + '\lib64');
  EscribeCrudo(Raiz + '\lib64\ld-linux-x86-64.so.2', 'cargador');
  Result := Raiz;
end;

{ Las subclaves de PlatformSDKs del registro REAL del IDE que llevan ese nombre, SOLO LEIDAS: el asiento de un SDK vive alli, no en el APPDATA de mentira. }
function TSdk.AsientosDelIde(const Nombre: string): TArray<string>;
begin
  Result := LosQue(ClavesDelIde('PlatformSDKs'), function(const Sub: string): Boolean
    begin
      Result := Sub.ToLower.Contains(Nombre.ToLower);
    end);
end;

procedure TSdk.Mide;
var
  LasCopias: string;
  Dados: TJson;
  Fichas: TJson;
  Fijado: Boolean;
  Lg: string;
  Sigue: Boolean;
  Xml: string;
begin
  var FakeAppdata := Base + '\appdata';
  // 1) la version de RAD Studio instalada, para saber que carpeta falsear
  var S0: TCliente := Server([]);
  var Installs := S0.Call('delphi_installs', []);
  Cierra(S0);
  var M := TRegEx.Match(Installs, '"version"\s*:\s*"(\d+\.\d+)"');
  if not M.Success then
  begin
    Check('no puedo leer la version de RAD Studio instalada', False, Copy(Installs, 1, 200));
  end;
  VER := M.Groups[1].Value;
  var ProfilesDIR := FakeAppdata + '\Embarcadero\BDS\' + VER;
  CreaCarpeta(ProfilesDIR);
  Writeln(Format('(RAD Studio %s; SDKs de mentira en %s)', [VER, ProfilesDIR]));
  var Srv_: TCliente := Server(['APPDATA', FakeAppdata]);
  try
    // un proyecto de verdad, para que el build llegue hasta la eleccion de SDK
    var Sale := Srv_.Call('delphi_create', ['kind', 'project-console', 'dir', Jaula + '\proj', 'name', 'SdkProbe']);
    var Dproj := Jaula + '\proj\SdkProbe.dproj';
    Check('proyecto de prueba creado', Existe(Dproj), Copy(Sale, 1, 200));
    // la sonda nace Win32/Win64: Linux64 entra en el proyecto como en el IDE (1.16.0: una plataforma que no declara no se
    // compila, BUILD-046); SIN sdk=, que la eleccion de SDK es lo que esta bateria mide
    Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-platform', 'platform', 'Linux64']);
    // 1) dos SDK y nadie dice cual
    SdkFile(ProfilesDIR + '\uno.sdk');
    SdkFile(ProfilesDIR + '\dos.sdk');
    Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64']);
    Check('dos SDK sin pista: RECHAZADO en vez de elegir a ciegas', Rechazado(Sale) and Es(Sale, SR_BUILD_SDK_VARIOS_FMT) and
      Sale.Contains('uno.sdk') and Sale.Contains('dos.sdk'), Sale);
    // 2) un nombre que no existe
    Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'sdk', 'nomeinventes']);
    Check('sdk inexistente: RECHAZADO listando los que hay', Rechazado(Sale) and Es(Sale, SR_BUILD_SDK_NOEXISTE_FMT) and
      Sale.Contains('uno.sdk'), Sale);
    // 3) lo que diga el PROYECTO manda
    Xml := TextoUtf8(Dproj);
    Xml := StringReplace(Xml, '<PropertyGroup>', '<PropertyGroup><PlatformSDK>dos.sdk</PlatformSDK>', []);
    Escribe(Dproj, Xml);
    Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64'], 600);
    Check('el PlatformSDK del proyecto manda y se dice', Sale.Contains('dos.sdk') and Sale.Contains('sdkNote'),
      Copy(Sale, 1, 400));
    // 3b) ...escrito en otra caja (5L10b de la 1.35): el build usa el nombre como lo tiene el IDE
    Escribe(Dproj, Xml.Replace('<PlatformSDK>dos.sdk</PlatformSDK>', '<PlatformSDK>DOS.SDK</PlatformSDK>'));
    var Log3b := Jaula + '\build3b.log';
    Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'verbosity', 'verbose', 'out', Log3b], 600);
    var J3b := TJson.De(Sale);
    Check('3b un PlatformSDK en otra caja (DOS.SDK): el build lo nombra como lo tiene el IDE (dos.sdk)',
      (J3b['sdk'].Txt = 'dos.sdk') and J3b['sdkNote'].Trae('PlatformSDK=dos.sdk'), Copy(Sale, 1, 400));
    Lg := TextoUtf8(Log3b);
    // lo que msbuild evaluo como $(PlatformSDK), en sus condiciones (verbose): la grafia del IDE, nunca la del .dproj
    var Evaluado := Todas(Lg, '(?i)' + '\(''(\w+\.sdk)''');
    Check('3b ...y msbuild recibio esa grafia (sus condiciones evaluan $(PlatformSDK) como dos.sdk)', (Evaluado <> nil) and
      Todos(Evaluado, function(const E: string): Boolean
begin
  Result := (E = 'dos.sdk');
end), Junta(Copy(Evaluado, 0, 6)));
    Escribe(Dproj, Xml);
    // 4) uno solo: se usa, y la respuesta lo nombra
    Xml := Xml.Replace('<PlatformSDK>dos.sdk</PlatformSDK>', '');
    Escribe(Dproj, Xml);
    Borra(ProfilesDIR + '\dos.sdk');
    Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64'], 600);
    Check('un solo SDK: se usa y la respuesta lo nombra', Sale.Replace(' ', '').Contains('"sdk":"uno.sdk"'),
      Copy(Sale, 1, 400));
    // 5) dos distros en la misma carpeta: se ve; una sola, no La senal es que haya DOS libc.so.6, uno por arbol. Mirar si
    // existen las carpetas no vale: un Ubuntu trae /lib64 con el cargador y nada mas, y con esa regla el primer sysroot limpio
    // se acusaba a si mismo.
    SdkFile(ProfilesDIR + '\limpio.sdk', 'Linux64', Sysroot('sysroot-limpio', ['lib/x86_64-linux-gnu']));
    SdkFile(ProfilesDIR + '\mezclado.sdk', 'Linux64', Sysroot('sysroot-mezclado', ['lib/x86_64-linux-gnu', 'usr/lib64']));
    Sale := Srv_.Call('delphi_paserver', ['command', 'profiles']);
    try
      Fichas := PorClave(TJson.Cargado(Sale)['sdks'].Lista, 'name');
    except
      Fichas := TJson.De('{}');
    end;
    Check('sysroot con DOS libc: se marca como mezclado', Fichas['mezclado'].Trae('warning'), Copy(Sale, 1, 400));
    // (revisor de baterias, 18-oct-2026) la ficha ESTA: sin ella (otro nombre, un JSON roto) "no se marca" pasaba solo
    Check('sysroot limpio con /lib64 (Ubuntu): NO se marca', Fichas.Trae('limpio') and
      not Fichas.Debe('limpio').Trae('warning'), Copy(Sale, 1, 400));
    // los Default_<Plataforma> del IDE, leidos AQUI del registro (solo se leen; el de verdad, del usuario): el servidor los da
    // por EL lector de las claves del IDE desde la 1.10.0, y aqui ninguna bateria los miraba
    var Esperados: TArray<string> := nil;
    for var Valor in ValoresDelIde('PlatformSDKs') do
      if Valor.ToLower.StartsWith('default_') and (ValorDelIde('PlatformSDKs', Valor) <> '') then
        Esperados := Esperados + [Valor.Substring(8) + ' = ' + ValorDelIde('PlatformSDKs', Valor)];
    try
      Dados := TJson.Cargado(Sale)['ideSdkDefaults'];
    except
      Dados := TJson.De('');
    end;
    // sin ninguno, all([]) era un PASS vacio: se dice como salto y no se cuenta (revisor de baterias de la 1.27)
    if Esperados = nil then
      Writeln('NOTA: ideSdkDefaults no medible: el IDE de esta maquina no tiene ningun Default_ en PlatformSDKs')
    else
      Check(Format('ideSdkDefaults: los Default_ del IDE, los mismos que el registro (%d aqui)', [Length(Esperados)]),
        Dados.Hay and TraeTodas(Dados.Txt, Esperados), Dice([Junta(Esperados), Dados.Txt]));
    // 5-ter) una ficha tocada a mano: lo que no es texto se salta (revision de la 1.13.0: GetValue<string> de un objeto
    // lanzaba, y la respuesta de profiles entera era un INTERNAL)
    Escribe(Base + '\sysroot-limpio\mcp-sdk.json', Crlf('{"distro": {"nombre": "x"}, "gcc": "12.2"}'));
    Sale := Srv_.Call('delphi_paserver', ['command', 'profiles']);
    try
      Fichas := PorClave(TJson.Cargado(Sale)['sdks'].Lista, 'name');
    except
      Fichas := TJson.De('{}');
    end;
    Check('una ficha con un campo que no es texto: profiles contesta, sin ese campo',
      (Fichas['limpio']['gcc'].Txt = '12.2') and not Fichas['limpio'].Trae('distro'), Copy(Sale, 1, 400));
    // 5-bis) el proyecto se lo fija EL SOLO con set-sdk Es el modelo del IDE: muchos SDK registrados y el proyecto elige.
    // Hasta ahora el servidor respetaba el PlatformSDK del proyecto pero no sabia ponerlo, asi que todo dependia del default
    // del SDK Manager.
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-sdk', 'platform', 'Linux64', 'sdk', 'nomeinventes']);
    Check('set-sdk de un SDK que no existe: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_CONFIG_SDK_NOEXISTE_FMT) and
      Sale.Contains('uno.sdk'), Copy(Sale, 1, 200));
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-sdk', 'platform', 'Linux64', 'sdk', 'uno']);
    Xml := TextoUtf8(Dproj);
    Check('set-sdk escribe PlatformSDK en el .dproj', Veces('<PlatformSDK>uno.sdk</PlatformSDK>', Xml) = 1, Copy(Sale, 1, 200));
    Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64'], 600);
    Check('y el build lo obedece sin que nadie se lo diga', Sale.Contains('uno.sdk') and Sale.Contains('sdkNote'),
      Copy(Sale, 1, 300));
    // el PlatformSDK es POR PLATAFORMA: uno puesto en el grupo de OTRA (OSX64) no puede colarse en un build Linux64 - el
    // lector viejo cogia el primer <PlatformSDK> del fichero (paisaje 2026-09-22)
    Xml := TextoUtf8(Dproj);
    var Ajeno := '''
          <PropertyGroup Condition="'$(Base_OSX64)'!=''">
              <PlatformSDK>ajeno.sdk</PlatformSDK>
          </PropertyGroup>

      ''';
    var Xml2 := StringReplace(Xml, '    <PropertyGroup Condition="''$(Base_Linux64)''!=''''">', Ajeno +
      '    <PropertyGroup Condition="''$(Base_Linux64)''!=''''">', []);
    Exige(Xml2 <> Xml, 'la bateria no encuentra el grupo Linux64 del .dproj');
    Escribe(Dproj, Xml2);
    Sale := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64'], 600);
    // el SDK que el build TOMO (su campo), no 'uno.sdk' en cualquier parte: la negativa de varios SDK (SR_BUILD_SDK_VARIOS)
    // tambien lo lista (revisor de baterias de la 1.27)
    Check('un PlatformSDK del grupo de OTRA plataforma no manda en Linux64',
      Sale.Replace(' ', '').Contains('"sdk":"uno.sdk"') and not Sale.Contains('ajeno'), Copy(Sale, 1, 300));
    // y view lo DICE: SDK y perfil por plataforma remota, con su procedencia
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'view', 'section', 'platforms']);
    var Flat := Sale.Replace(' ', '');
    Check('view platforms: Linux64 ensena el SDK del proyecto y su procedencia', Flat.Contains('"sdk":"uno.sdk"') and
      Flat.Contains('"sdkSource":"project"'), Copy(Sale.Substring(Sale.IndexOf('Linux64') - 20), 1, 600));
    // sin <Profile> en el proyecto, el del IDE para la plataforma (UNO para todos sus proyectos: ide-default) o ninguno -
    // nunca "project" (24-oct-2026: decia "" teniendolo)
    var Pl := PorClave(TJson.Cargado(Sale)['platforms'].Lista, 'name')['Linux64'];
    Check('view platforms: sin perfil fijado dice de donde sale el que hay (el del IDE, o ninguno) y apunta a set-profile',
      MatchStr(Pl['profileSource'].Txt, ['ide-default', 'none']) and Sale.Contains('set-profile'), Pl.Txt);
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'view']);
    Check('view summary: remoteTargets resume las remotas activas', Sale.Contains('"remoteTargets"') and
      Sale.Contains('uno.sdk'), Copy(Sale, 1, 400));
    Escribe(Dproj, Xml);
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-sdk', 'platform', 'Linux64', 'sdk', 'none']);
    Xml := TextoUtf8(Dproj);
    Check('set-sdk none lo quita del .dproj', not Xml.Contains('<PlatformSDK>'), Copy(Sale, 1, 200));
    // anadir un destino al proyecto es UN gesto: plataforma + SDK + perfil. Con un SDK DE ESA plataforma: antes se pedia
    // "uno", que es de Linux64, asi que el SDK se rechazaba ("no hay ningun SDK llamado uno.sdk") y el check pasaba igual -
    // por el nombre dentro de la negativa, o por la negativa misma. Ahora mira el .dproj.
    SdkFile(ProfilesDIR + '\mac.sdk', 'OSX64');
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-platform', 'platform', 'OSX64', 'sdk', 'mac']);
    Xml := TextoUtf8(Dproj);
    Check('add-platform con sdk lo deja puesto en el proyecto', Abre(Sale, SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT) and
      not Es(Sale, SR_CONFIG_SDK_NOEXISTE_FMT) and Iguales(SdkDelGrupo(Xml, 'OSX64'), ['mac.sdk']), Copy(Sale, 1, 250));
    // ...y es TODO O NADA: con un SDK que no existe, la plataforma TAMPOCO se anade (hasta el 26-sep quedaba anadida con el
    // rechazo del SDK detras, medio gesto; David: "si ya tenemos el rechazo, la quitamos")
    var AntesBytes := Crudo(Dproj);
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-platform', 'platform', 'Android64', 'sdk',
      'noexiste']);
    Check('add-platform con un sdk que no existe no deja NADA escrito (ni la plataforma)', Rechazado(Sale) and
      Es(Sale, SN_CONFIG_ADDPLATFORM_NADA) and (Crudo(Dproj) = AntesBytes), Copy(Sale, 1, 250));
    // cada .sdk declara SU plataforma: uno de Android no vale para Linux64
    SdkFile(ProfilesDIR + '\androidfalso.sdk', 'Android64');
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-sdk', 'platform', 'Linux64', 'sdk', 'androidfalso']);
    Check('set-sdk no cuela un SDK de OTRA plataforma', Rechazado(Sale) and Es(Sale, SR_CONFIG_SDK_NOEXISTE_FMT),
      Copy(Sale, 1, 200));
    // 5-ter) la otra mitad: el PAServer del proyecto "Anadir a un proyecto" en el IDE es dar de alta las DOS cosas: la
    // conexion (el perfil) y el SDK. msbuild lee $(Profile) del proyecto igual que $(PlatformSDK), asi que va en el mismo
    // sitio. Win32/Win64 TAMBIEN llevan perfil (1.30): el juez del IDE (_VerifyProfile de CodeGear.Profiles.Targets) lo pide a
    // su Deploy y BUILD-058 mandaba a set-profile, que lo negaba (CFG-012, retirado); view decia needsProfileForDeploy=false
    var XmlWin := '''
      <?xml version="1.0" encoding="utf-8"?>
      <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" DefaultTargets="">
        <PropertyGroup>
          <Profile_platform>Win64</Profile_platform>
          <Profile_host>127.0.0.1</Profile_host>
          <Profile_port>64211</Profile_port>
          <Profile_password>00</Profile_password>
        </PropertyGroup>
      </Project>

      ''';
    var PerfilWin := ProfilesDIR + '\zzwin.profile';
    Escribe(PerfilWin, Crlf(XmlWin));
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Win64', 'profile', 'zzwin']);
    Fijado := TextoUtf8(Dproj).Contains('<Profile>zzwin</Profile>');
    Check('set-profile Win64 con un perfil de Windows: se fija (ROJO antes: CFG-012)', not Fallo(Sale) and
      Es(Sale, SN_CONFIG_PROFILE_PUESTO_FMT) and Fijado, Copy(Sale, 1, 200) + IfThen(Fijado, '', ' | NO fijado en el .dproj'));
    var J := TJson.De(Srv_.Call('delphi_config', ['project', Dproj, 'section', 'platforms']));
    var W64 := Primero(J['platforms'].Lista, function(const P: TJson): Boolean
begin
  Result := (P['name'].Txt = 'Win64');
end);
    Check('...y view lo ensena: needsProfileForDeploy=true, el perfil del proyecto, y sin sdk (se compila aqui)',
      W64['needsProfileForDeploy'].Si and (W64['profile'].Txt = 'zzwin') and (W64['profileSource'].Txt = 'project') and
      not W64.Trae('sdk'), W64.Txt);
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Win64', 'profile', 'none']);
    Sigue := TextoUtf8(Dproj).Contains('zzwin');
    Check('...y none lo quita, sin dejar rastro en el .dproj', not Fallo(Sale) and not Sigue, Copy(Sale, 1, 200));
    Borra(PerfilWin);
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Linux64', 'profile',
      'no-existe-este']);
    Check('set-profile de un perfil que no existe: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_CONFIG_PROFILE_NOEXISTE_FMT),
      Copy(Sale, 1, 200));
    // 2.3 de la 1.18.0: set-profile tenia una regex propia que dejaba pasar el punto y delphi_build profile= (la puerta,
    // BadProfileName) lo negaba: el proyecto quedaba apuntando a un perfil que el build rechaza. Desde la 1.30.0 la regla de
    // la puerta ADMITE el punto dentro (el IDE crea "windows-13.2" y paclient lo encuentra, medido el 29-nov-2026) y lo sigue
    // negando en los extremos: set-profile lo fija como lo toma el build. Los perfiles EXISTEN aqui, para que lo unico que
    // decida sea la regla del nombre.
    var XmlLinux := '''
      <?xml version="1.0" encoding="utf-8"?>
      <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" DefaultTargets="">
        <PropertyGroup>
          <Profile_platform>Linux64</Profile_platform>
          <Profile_host>127.0.0.1</Profile_host>
          <Profile_port>64211</Profile_port>
          <Profile_password>00</Profile_password>
        </PropertyGroup>
      </Project>

      ''';
    var ConPunto := ProfilesDIR + '\con.punto.profile';
    Escribe(ConPunto, Crlf(XmlLinux));
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Linux64', 'profile',
      'con.punto']);
    Fijado := TextoUtf8(Dproj).Contains('<Profile>con.punto</Profile>');
    Check('set-profile con un punto DENTRO del nombre: se fija, como lo toma el build (1.30.0)', not Fallo(Sale) and
      Es(Sale, SN_CONFIG_PROFILE_PUESTO_FMT) and Fijado, Copy(Sale, 1, 200) + IfThen(Fijado, '', ' | NO fijado en el .dproj'));
    Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Linux64', 'profile', 'none']);
    Borra(ConPunto);
    Sigue := TextoUtf8(Dproj).Contains('con.punto');
    Check('...y se quita con none, sin dejar rastro en el .dproj', not Fallo(Sale) and not Sigue, Copy(Sale, 1, 200));
    // en los extremos, no: Windows quita el punto final de un nombre de carpeta (la del SDK de "x." seria la de "x"); el
    // .profile existe igual
    for var Malo in ['con.punto.', '.con.punto'] do
    begin
      var Fichero := ProfilesDIR + '\' + Malo + '.profile';
      Escribe(Fichero, Crlf(XmlLinux));
      Sale := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Linux64', 'profile', Malo]);
      Borra(Fichero);
      Fijado := TextoUtf8(Dproj).Contains('con.punto');
      Check(Format('set-profile %s (un punto en un extremo): la regla de la puerta (PAS-015), sin tocar el .dproj',
        [Repr(Malo)]), Rechazado(Sale) and Es(Sale, SR_PASERVER_NAME_FMT) and not Fijado, Copy(Sale, 1, 200) +
        IfThen(Fijado, ' | FIJADO en el .dproj', ''));
    end;
    // 6) quitar un SDK: se desregistra, pero los gigas NO se tocan
    var RaizLimpia := Base + '\sysroot-limpio';
    // lo que se borra del IDE se copia ANTES en la cache del servidor (la puerta de escribir de la 1.18.0; se borraba sin
    // copia, irrecuperable), en ide-copias\<la carpeta del original>: la de perfiles se llama VER
    var Antes := Crudo(ProfilesDIR + '\limpio.sdk');
    LasCopias := CacheDelServidor + '\DelphiLspMcp\' + 'ide-copias' + '\' + VER;
    var Previas: TArray<string>;
    if TDirectory.Exists(LasCopias) then
      Previas := Menos(Nombres(LasCopias), nil)
    else
      Previas := nil;
    Sale := Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'sdk', 'limpio']);
    var Nuevas := LosQue((if TDirectory.Exists(LasCopias) then Nombres(LasCopias) else nil), function(const F: string): Boolean
begin
  Result := not MatchStr(F, Previas) and F.EndsWith('-limpio.sdk');
end);
    Check('remove-sdk: el .sdk se copia ANTES en la cache del servidor, byte a byte, y lo dice', (Length(Nuevas) = 1) and
      (Crudo(LasCopias + '\' + Nuevas[0]) = Antes) and Sale.Contains('removedCopy'), Dice([Junta(Nuevas), Copy(Sale, 1, 300)]));
    Check('remove-sdk: el .sdk desaparece', not Existe(ProfilesDIR + '\limpio.sdk'), Copy(Sale, 1, 300));
    Check('remove-sdk: el SYSROOT sigue en disco y lo dice', TDirectory.Exists(RaizLimpia) and
      Sale.Contains('sysrootLeftBehind'), Copy(Sale, 1, 300));
    Sale := Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'sdk', 'limpio']);
    Check('remove-sdk de uno que no existe: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_PASERVER_SDK_NOFILE_FMT),
      Copy(Sale, 1, 200));
    // 6b) solo los de PAServer: un SDK de otra plataforma (los de Android los pone GetIt) no se quita, ni su fichero ni su
    // asiento (B de la 1.18.4: remove-sdk quitaba el asiento de CUALQUIER SDK por su nombre)
    SdkFile(ProfilesDIR + '\zzandroid.sdk', 'Android');
    Sale := Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'sdk', 'zzandroid']);
    Check('remove-sdk de un SDK que no es de PAServer (Android): RECHAZADO (PAS-059) y el .sdk sigue', Rechazado(Sale) and
      Es(Sale, SR_PASERVER_SDK_NO_ES_NUESTRO_FMT) and Existe(ProfilesDIR + '\zzandroid.sdk'), Copy(Sale, 1, 200));
    Borra(ProfilesDIR + '\zzandroid.sdk');
    // 6c) reseat-sdk solo registra un sysroot que viva bajo la carpeta de SDKs del IDE: el de este .sdk esta en la carpeta de
    // la bateria, y registrarlo lo convertia en un lugar del IDE (escribible por sus escritores) con solo decirlo en el
    // fichero
    var RaizFuera := Base + '\sysroot-fuera';
    CreaCarpeta(RaizFuera);
    SdkFile(ProfilesDIR + '\zzfuera.sdk', 'Linux64', RaizFuera);
    Sale := Srv_.Call('delphi_paserver', ['command', 'reseat-sdk', 'sdk', 'zzfuera']);
    Check('reseat-sdk de un .sdk cuyo sysroot no esta bajo la carpeta de SDKs del IDE: no se asienta y lo dice (PAS-060)',
      Es(Sale, SN_PASERVER_SDK_RESEAT_FUERA_FMT) and Sale.Replace(' ', '').Contains('"seated":[]'), Copy(Sale, 1, 300));
    // el asiento es del registro REAL del IDE (el APPDATA es de mentira, el registro no): si PAS-060 volviera atras, la
    // bateria dejaba un SDK falso en el SDK Manager de quien la corre. Se MIRA (solo lectura) y, si esta, lo quita la propia
    // herramienta (revisor de baterias de la 1.27)
    var Asentado := AsientosDelIde('zzfuera');
    Check('reseat-sdk: ningun asiento zzfuera en el registro del IDE', Asentado = nil, Junta(Asentado));
    if Asentado <> nil then
      Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'sdk', 'zzfuera']);
    Borra(ProfilesDIR + '\zzfuera.sdk');
    // 6d/6e/6f) el SDK que YA existe se nombra como lo lista profiles (1.19.1, Hermes 15-oct): remove-sdk y reseat-sdk pasaban
    // el nombre por el formador de un nombre NUEVO (SoloAlfanumerico), y AndroidAPI36.1_64bit llegaba como androidapi36164bit,
    // que no existe (PAS-008). Nombres que ningun IDE tiene, en el APPDATA de mentira
    SdkFile(ProfilesDIR + '\ZzAndroidAPI36.1_64bit.sdk', 'Android64');
    Sale := Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'sdk', 'ZzAndroidAPI36.1_64bit']);
    Check('6d remove-sdk de un SDK de Android con punto y guion bajo, como lo lista profiles: PAS-059 (no PAS-008) y el ' +
        '.sdk sigue', Rechazado(Sale) and Es(Sale, SR_PASERVER_SDK_NO_ES_NUESTRO_FMT) and
      Existe(ProfilesDIR + '\ZzAndroidAPI36.1_64bit.sdk'), Copy(Sale, 1, 200));
    Borra(ProfilesDIR + '\ZzAndroidAPI36.1_64bit.sdk');
    SdkFile(ProfilesDIR + '\zz.lin_64.sdk');
    Sale := Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'sdk', 'ZZ.LIN_64']);
    Check('6e remove-sdk de un Linux64 con punto y guion bajo, escrito con otras mayusculas: se quita', not Fallo(Sale) and
      Sale.Contains('"removed"') and not Existe(ProfilesDIR + '\zz.lin_64.sdk'), Copy(Sale, 1, 200));
    // el gemelo de C5 en la rama del FICHERO: un .sdk cuya plataforma no se lee no se quita (se quitaba: la condicion era "hay
    // plataforma y no es Linux64")
    Escribe(ProfilesDIR + '\zzsinplat.sdk', Crlf('<Project><PropertyGroup></PropertyGroup></Project>'));
    Sale := Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'sdk', 'zzsinplat']);
    Check('6f remove-sdk de un .sdk sin plataforma legible: PAS-059 (unknown) y el .sdk sigue', Rechazado(Sale) and
      Es(Sale, SR_PASERVER_SDK_NO_ES_NUESTRO_FMT) and Sale.Contains('unknown') and Existe(ProfilesDIR + '\zzsinplat.sdk'),
      Copy(Sale, 1, 200));
    if Existe(ProfilesDIR + '\zzsinplat.sdk') then
      Borra(ProfilesDIR + '\zzsinplat.sdk');
    // 7) las copias del IDE no crecen sin limite: las 10 ultimas de CADA fichero (revisor de P3: repetir get-sdk copiaba el
    // .sdk cada vez). Un nombre que no existe en ningun IDE de verdad, en el APPDATA de mentira
    for var Vuelta := 0 to 11 do
    begin
      SdkFile(ProfilesDIR + '\zzpurga.sdk');
      Agrega(ProfilesDIR + '\zzpurga.sdk', AUtf8(Format('<!-- vuelta %d -->', [Vuelta]).Replace(#10, #13#10)));
      Sale := Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'sdk', 'zzpurga']);
    end;
    var DePurga := Ordena(LosQue(Nombres(LasCopias), function(const F: string): Boolean
begin
  Result := F.EndsWith('-zzpurga.sdk');
end));
    var Ultima: string;
    if DePurga <> nil then
      Ultima := TextoUtf8(LasCopias + '\' + DePurga[High(DePurga)])
    else
      Ultima := '';
    Check('remove-sdk doce veces: quedan las 10 copias mas nuevas de ese .sdk, la ultima la de la vuelta 11',
      (Length(DePurga) = 10) and Ultima.Contains('vuelta 11'), Dice([Length(DePurga), Copy(Sale, 1, 200)]));
    // (previas: lo que habia antes del remove-sdk de limpio, de corridas de antes)
    Check('...y la purga no toca las copias de OTRO fichero (la de limpio.sdk sigue)',
      Length(LosQue(Nombres(LasCopias), function(const F: string): Boolean
begin
  Result := F.EndsWith('-limpio.sdk') and not MatchStr(F, Previas);
end)) = 1, Junta(Nombres(LasCopias)));
    // 8) remove-profile copia el .profile ANTES (se borraba sin copia)
    var Perfil := ProfilesDIR + '\zzp3perfil.profile';
    Escribe(Perfil, '<Project><PropertyGroup><Profile_platform>Linux64</Profile_platform><Profile_host>192.0.2.1</Profile_host></PropertyGroup></Project>');
    Antes := Crudo(Perfil);
    Previas := Menos(Nombres(LasCopias), nil);
    Sale := Srv_.Call('delphi_paserver', ['command', 'remove-profile', 'profile', 'zzp3perfil']);
    Nuevas := LosQue(Nombres(LasCopias), function(const F: string): Boolean
begin
  Result := not MatchStr(F, Previas) and F.EndsWith('-zzp3perfil.profile');
end);
    Check('remove-profile: el .profile se copia ANTES en la cache, byte a byte, y lo dice (PAS-058)', not Existe(Perfil) and
      (Length(Nuevas) = 1) and (Crudo(LasCopias + '\' + Nuevas[0]) = Antes) and Es(Sale, SN_PAS_COPIA_DEL_IDE_FMT),
      Dice([Junta(Nuevas), Copy(Sale, 1, 300)]));
  finally
    Cierra(Srv_);
    // las copias que dejo ESTA bateria, fuera: la cache de las baterias dura entre corridas. En el finally (V48 de la 1.23,
    // C15 del cierre de la 1.28): una corrida que moria a medias las dejaba
    if TDirectory.Exists(LasCopias) then
    begin
      for var F in Nombres(LasCopias) do
      begin
        if F.EndsWith('-limpio.sdk') or F.EndsWith('-zzpurga.sdk') or F.EndsWith('-zzp3perfil.profile') then
          Borra(LasCopias + '\' + F);
      end;
    end;
  end;
end;

initialization
  Apunta('sdk', 'bateria de SDK', TSdk);

end.
