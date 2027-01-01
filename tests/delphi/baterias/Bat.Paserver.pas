unit Bat.Paserver;

{ E2E battery for delphi_paserver over MCP stdio - the network half (v0.32).

  Covers: the three read commands, the gate's argument vetting (name, host,
  port, platform, password), add-profile writing a REAL profile via paclient
  --local (password encrypted, never plaintext on disk), test-connection in its
  two forms (profile handshake / raw TCP probe), read-only refusal of the write
  commands, and the log masker (a password in the request body never reaches
  the stderr log).

  De tests\python\test_paserver.py. }

interface

implementation

uses
  Bat.Web, System.Classes, System.Win.Registry, Winapi.Windows, System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PROF_NAME = 'mcp-e2e-paserver';
  PROF_PASSWORD = 'dummySecretE2E123';
  PROF_DUP = 'mcp-e2e-paserver-dup';
  PROF_SIN_PUERTO = 'mcp-e2e-paserver-sinpuerto';
  SIN_PLAT = 'mcp-e2e-sinplataforma';

type
  TPaserver = class(TPrueba)
  strict private
    function ProfileFiles(const Nombre: string = PROF_NAME): TArray<string>;
    function ProfileSeats(const Nombre: string = PROF_NAME): TArray<string>;
    procedure CleanupProfile;
    function Server(const AMas: TArray<string> = nil; const AErrores: string = ''): TCliente;
    procedure MideTodo;
  public
    procedure Mide; override;
  end;

function TPaserver.ProfileFiles(const Nombre: string = PROF_NAME): TArray<string>;
begin
  var LaBase := GetEnvironmentVariable('APPDATA') + '\Embarcadero\BDS';
  Result := Ficheros(LaBase + '\*', Nombre + '.profile');
end;

{ Asientos del perfil de prueba en el registro del IDE. Desde v0.98 add-profile no solo escribe el .profile: tambien siembra RemoteProfiles (la clave de
  la que el IDE saca SU lista al arrancar). Si la bateria no lo quita, cada pasada le deja al operador un perfil fantasma en el Connection Profile Manager
  - medido en vivo el 19-sep. }
function TPaserver.ProfileSeats(const Nombre: string): TArray<string>;
const
  LA_BASE = 'Software\Embarcadero\BDS';
begin
  Result := nil;
  var R := TRegistry.Create(KEY_READ);
  var Versiones := TStringList.Create;
  try
    R.RootKey := HKEY_CURRENT_USER;
    if not R.OpenKeyReadOnly(LA_BASE) then
      Exit;
    R.GetKeyNames(Versiones);
    R.CloseKey;
    for var V in Versiones do
      if R.KeyExists(LA_BASE + '\' + V + '\RemoteProfiles\' + Nombre) then
        Result := Result + [LA_BASE + '\' + V + '\RemoteProfiles\' + Nombre];
  finally
    Versiones.Free;
    R.Free;
  end;
end;

{ Lo que esta bateria deja FUERA de su carpeta, en la de perfiles del IDE y en su registro: SOLO sus cuatro nombres, enteros. }
procedure TPaserver.CleanupProfile;
begin
  for var Nombre in [PROF_NAME, PROF_DUP, PROF_SIN_PUERTO, SIN_PLAT] do
  begin
    Exige(Nombre.StartsWith('mcp-e2e-'), 'no es de esta bateria: ' + Nombre);
    for var F in ProfileFiles(Nombre) do
      if SameText(ExtractFileName(F), Nombre + '.profile') then
        DeleteFile(PChar(F));
    for var Sub in ProfileSeats(Nombre) do
      RegDeleteKey(HKEY_CURRENT_USER, PChar(Sub)); // no quita una clave con hijas
  end;
end;

{ One stdio MCP server process; AErrores, the file where its stderr stays, for the log checks. Without a paclient of its own in AMas, the real one of the
  install. }
function TPaserver.Server(const AMas: TArray<string>; const AErrores: string): TCliente;
begin
  // Since v0.64 naming a host by hand (add-profile / the raw probe) needs the operator's allowlist: writing a profile to any
  // host and then "testing" it was a port scanner. This battery exercises the MECHANISM against loopback, so it opts into
  // loopback the way the guard battery opts into execution. v0.98: sin jaula = solo lectura
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_REMOTE_HOSTS=127.0.0.1,localhost'];
  Result := Arranca(Env + AMas, 120, '', '', 'paserver-battery', '', AErrores);
end;

procedure TPaserver.Mide;
begin
  try
    MideTodo;
  finally
    CleanupProfile; // tambien si la bateria se corta a medias
  end;
end;

procedure TPaserver.MideTodo;
var
  D: TJson;
begin
  // su carpeta: la jaula (antes era la carpeta tests/ del repo) y su PROPIA copia del servidor (antes corria el compilado en
  // su sitio)
  // I1 de la cierre (1.28): un SEGUNDO perfil al mismo host:puerto, para el aviso de duplicado de add-profile (lee los
  // perfiles listados por EL lector, LeeCamposDePerfil); real como el primero, y cleanup_profile lo recoge
  // F1-11 (1.29): un TERCERO, sin puerto, al 64211: el aviso compara el NUMERO (el .profile sin Profile_port es el 64211 por
  // defecto, PuertoDelPerfil), no el texto crudo; cleanup_profile tambien lo recoge
  // el .profile SIN plataforma del reseat (A4 de la depuracion de la 1.23): vive en un APPDATA de prueba, pero el asiento que
  // un build escribiera iria al registro del IDE, y cleanup_profile lo borra
  // nothing must be listening here (refused fast = the failure path we want): un puerto recien soltado, no uno fijo que otro
  // proceso pueda tener abierto
  var DeadPort := IntToStr(PuertoLibre);
  // el paclient FALSO del bloque de la puerta: solo deja un centinela y sale con 1 (sin perfil, sin red). Si un argumento malo
  // pasara la puerta, se veria aqui en vez de nacer un perfil de verdad
  var Centinela := Base + '\paclient-llamado.txt';
  // fuera de la jaula (1.27)
  var ElFalso := OtraCarpeta('paserver-fuera') + '\paclient-falso.cmd';
  Escribe(ElFalso, Format('@echo off'#13#10'echo llamado>> "%s"'#13#10'exit /b 1'#13#10, [Centinela]), Ansi);
  CleanupProfile;
  // el perfil vive FUERA de su carpeta (APPDATA y el registro del IDE): se recoge al salir pase lo que pase, no solo si la
  // bateria llega al final
  var Errores := Base + '\errores.txt';
  var Srv_: TCliente := Server(nil, Errores);
  // the three read commands still answer (regression)
  var Sale := Srv_.Call('delphi_paserver', ['command', 'platforms']);
  try
    D := TJson.Cargado(Sale);
    Check('platforms: JSON con lista', D['platforms'].EsLista, Copy(Sale, 1, 150));
    // la version del Delphi UNA vez arriba: iba en cada plataforma, la misma en las trece (censo de respuestas de la 1.15.0)
    Check('platforms: delphiVersion una vez arriba, ninguna plataforma la repite', D['delphiVersion'].Algo and
      D['platforms'].Algo and not Alguno(D.Debe('platforms').Textos, function(const P: string): Boolean
    begin
      Result := P.Contains('delphiVersion');
    end), Copy(Sale, 1, 200));
  except
    Check('platforms: parsea', False, Copy(Sale, 1, 200));
  end;
  Sale := Srv_.Call('delphi_paserver', ['command', 'packages']);
  Check('packages: lista el PAServer de Linux', Sale.Contains('LinuxPAServer'), Copy(Sale, 1, 200));
  var Pk := TJson.De(Sale);
  Check('packages: delphiVersion una vez arriba, ningun instalador la repite', Pk['delphiVersion'].Algo and
    (DeCadaGrupo(Pk, 'packages') <> nil) and not Alguno(DeCadaGrupo(Pk, 'packages'), function(const P: TJson): Boolean
    begin
      Result := P.Trae('delphiVersion');
    end), Copy(Sale, 1, 200));
  Check('packages: el hint de Linux avisa del bucle de stdin y del passfile', Es(Sale, SN_PAS_LINUX_FETCH_TAR_FMT) and
    Sale.Contains('sleep infinity') and Sale.Contains('-password') and Sale.Contains('passfile'), Copy(Sale, 1, 400));
  Sale := Srv_.Call('delphi_paserver', ['command', 'profiles']);
  try
    D := TJson.Cargado(Sale);
    Check('profiles: JSON con lista', D['profiles'].EsLista, Copy(Sale, 1, 150));
  except
    Check('profiles: parsea', False, Copy(Sale, 1, 200));
  end;
  // dispatcher: unknown command names the new ones
  Sale := Srv_.Call('delphi_paserver', ['command', 'nonsense']);
  Check('command invalido: menciona add-profile, test-connection y get-sdk', Es(Sale, SR_PASERVER_CMD) and
    Sale.Contains('add-profile') and Sale.Contains('test-connection') and Sale.Contains('get-sdk'), Copy(Sale, 1, 200));
  // get-sdk: functional validation (the happy path needs a live PAServer, exercised in the field; here the refusal paths and
  // the gate) ---
  Sale := Srv_.Call('delphi_paserver', ['command', 'get-sdk']);
  Check('get-sdk sin name: rechazo con camino', Abre(Sale, SR_PASERVER_NEED_NAME) and (Resultado(Sale) = 'INVALID_PARAM') and
    Sale.Contains('command=profiles'), Copy(Sale, 1, 250));
  Sale := Srv_.Call('delphi_paserver', ['command', 'get-sdk', 'name', 'no-such-profile']);
  Check('get-sdk perfil inexistente: rechazado', Rechazado(Sale) and Es(Sale, SR_PASERVER_NO_PROFILE_FMT) and
    Sale.Contains('no-such-profile'), Copy(Sale, 1, 250));
  // gate vetting (argument filter, BOTH access levels) contra un servidor con el paclient FALSO: un argumento que pasara la
  // puerta llegaria al falso (el centinela), nunca al de verdad
  var Puerta: TCliente := Server(['DELPHI_MCP_PACLIENT=' + ElFalso]);
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'name', 'bad name!', 'host', '127.0.0.1', 'password', 'x']);
  Check('gate: nombre con espacio/simbolo rechazado', Rechazado(Sale) and Es(Sale, SR_PASERVER_NAME_FMT), Copy(Sale, 1, 200));
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1; rm -rf /',
    'password', 'x']);
  Check('gate: host con metacaracteres rechazado', Rechazado(Sale) and Es(Sale, SR_PASERVER_HOST_FMT) and
    Sale.Contains('host'), Copy(Sale, 1, 200));
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1', 'port', '99999',
    'password', 'x']);
  Check('gate: puerto fuera de rango rechazado', Rechazado(Sale) and Es(Sale, SR_PASERVER_PORT_FMT), Copy(Sale, 1, 200));
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1', 'platform',
    'Commodore64', 'password', 'x']);
  Check('gate: plataforma desconocida rechazada', Rechazado(Sale) and Es(Sale, SR_PASERVER_PLATFORM_FMT) and
    Sale.Contains('paclient'), Copy(Sale, 1, 200));
  // C4 del cierre (1.28): un caracter que la comparacion del LOCALE iguala a uno ASCII en el mismo sitio (U+02E3, la x volada:
  // 'Linu' + U+02E3 + '64'; de 6 a 15 asi por plataforma, medido con CompareString) pasaba la puerta (MatchText: AnsiSameText,
  // que iguala las longitudes y luego pregunta al locale) y add-profile no encontraba la plataforma (SameText, ordinal): el
  // perfil nacia con la de por defecto en vez de negarse. Un caracter de mas (U+00AD, el guion blando) NO pasaba: la RTL
  // compara antes las longitudes (medido). ROJA contra e1d16de: el falso se llamaba (el centinela de abajo lo dice tambien)
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1', 'platform',
    'Linu' + #739 + '64', 'password', 'x']);
  Check('gate: una plataforma con un caracter que el locale iguala a una letra (U+02E3) se rechaza, no se toma la de ' +
      'por defecto', Rechazado(Sale) and Es(Sale, SR_PASERVER_PLATFORM_FMT), Copy(Sale, 1, 200));
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1', 'password',
    'has"quote']);
  Check('gate: password con comillas rechazada', Rechazado(Sale) and Es(Sale, SR_PASERVER_PASSWORD_FMT) and
    Sale.Contains('password'), Copy(Sale, 1, 200));
  // B7 del revisor del paisaje de la 1.27: PAS-019 dice CUAL no llega, como TEST-037 (CaracterQueNoLlega), y la contrasena no
  // se repite (ROJA contra c582da0: no lo decia)
  Check('gate: PAS-019 nombra el caracter (U+0022) y no repite la contrasena', Sale.Contains('U+0022') and
    not Sale.Contains('has"quote'), Copy(Sale, 1, 200));
  // add-profile: functional validation of required params
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'host', '127.0.0.1', 'password', 'x']);
  Check('add-profile sin profile: pide profile (se llama asi desde la 1.17.0, como en delphi_build)', Rechazado(Sale) and
    Es(Sale, SR_PASERVER_NEED_FMT) and Sale.Contains('"profile"'), Copy(Sale, 1, 200));
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1']);
  Check('add-profile sin password: pide password', Rechazado(Sale) and Es(Sale, SR_PASERVER_NEED_FMT) and
    Sale.Contains('"password"'), Copy(Sale, 1, 200));
  Check('gate: ningun argumento malo llego a paclient (el falso no se llamo)', not Existe(Centinela),
    (if Existe(Centinela) then Texto(Centinela) else ''));
  // control: el falso ESTA conectado - con argumentos buenos si se llama (sin esto, el check de arriba podria pasar sin medir
  // nada)
  Sale := Puerta.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1', 'port', DeadPort,
    'password', 'x', 'platform', 'Linux64'], 60);
  Check('gate (control): con argumentos buenos el paclient falso SI se llama', Existe(Centinela), Copy(Sale, 1, 200));
  // T10 del informe8 de la 1.23 (I19 de la cierre, 1.28): remote-run aceptaba job y no lo leia (solo kill y output lo usan):
  // el agente creia haberlo pasado. Ahora PAS-051 dice con que comandos va. ROJA contra 52a9a47 (medida en produccion:
  // contestaba del perfil, PAS-053, y el job ni se nombraba)
  Sale := Puerta.Call('delphi_paserver', ['command', 'remote-run', 'profile', 'no-existe', 'job', '123', 'project', Base +
    '\NoHay\NoHay.dproj']);
  Check('T10 remote-run con job: PAS-051 (job va con kill y output), no se ignora callado', Rechazado(Sale) and
    Es(Sale, SR_PASERVER_NO_VA_CON_COMANDO_FMT) and Sale.Contains('"job"'), Copy(Sale, 1, 300));
  Cierra(Puerta);
  // add-profile happy path: real profile written by paclient --local
  Sale := Srv_.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1', 'port', DeadPort,
    'password', PROF_PASSWORD, 'platform', 'Linux64'], 60);
  // With the IDE open on the server, paclient CANNOT save profiles (W0013 with exit 0; the server now answers a clear refusal
  // naming bds.exe). A human may be working - the whole profile-dependent block degrades to SKIP. (revisor de baterias,
  // 18-oct-2026) por SU negativa (PAS-029), no por la palabra: cualquier respuesta que nombrara bds.exe saltaba los 9 checks
  var IdeOpen := Es(Sale, SR_PASERVER_IDE_OPEN);
  if IdeOpen then
    Writeln('SKIP bloque de perfil real: el IDE esta abierto en este servidor (paclient no puede guardar perfiles; el ' +
        'server lo explica)');
  if not IdeOpen then
  begin
    try
      D := TJson.Cargado(Sale);
      Check('add-profile: responde JSON con profile/platform', (D['profile'].Txt = PROF_NAME) and
        (D['platform'].Txt = 'Linux64'), Copy(Sale, 1, 250));
      Check('add-profile: note guia el siguiente paso', Es(D['note'].Txt, SN_PASERVER_PROFILE_OK) and
        D['note'].Trae('test-connection'), Copy(Sale, 1, 250));
      // I1 de la cierre (1.28): la contrasena cifrada del perfil que paclient acaba de escribir se lee por EL lector de un
      // perfil listado (LeeCamposDePerfil; se leia a mano) y el asiento del IDE se escribe con ella
      Check('I1 add-profile: el asiento del IDE se escribe (ideRegistered, sin ideSeatError)', D['ideRegistered'].Si and
        not D.Trae('ideSeatError'), Copy(Sale, 1, 400));
      Check('add-profile sin otro perfil a ese host:puerto: sin aviso de duplicado', not D.Trae('warning'), Copy(Sale, 1, 400));
    except
      Check('add-profile: parsea', False, Copy(Sale, 1, 300));
    end;
    var Files := ProfileFiles;
    Check('add-profile: el .profile existe en APPDATA', Length(Files) = 1, Junta(Files));
    if Files <> nil then
    begin
      var Content := TextoUtf8(Files[0]);
      Check('add-profile: password CIFRADA (no plaintext)', not Content.Contains(PROF_PASSWORD) and
        Content.Contains('Profile_password'), Copy(Content, 1, 300));
      Check('add-profile: host y puerto en el perfil', Content.Contains('127.0.0.1') and Content.Contains(DeadPort),
        Copy(Content, 1, 300));
    end;
    // profiles now lists it
    Sale := Srv_.Call('delphi_paserver', ['command', 'profiles']);
    Check('profiles: lista el perfil nuevo', Sale.Contains(PROF_NAME), Copy(Sale, 1, 200));
    // I1 de la cierre (1.28): un segundo perfil al MISMO host:puerto se crea, pero avisando de cual ya apunta ahi; los
    // perfiles listados se leen por EL lector (LeeCamposDePerfil; se leian a mano)
    Sale := Srv_.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_DUP, 'host', '127.0.0.1', 'port', DeadPort,
      'password', 'x', 'platform', 'Linux64'], 60);
    var DDup := TJson.De(Sale);
    Check('I1 add-profile al mismo host:puerto: se crea y avisa del perfil que ya apunta ahi',
      (DDup['profile'].Txt = PROF_DUP) and Es(DDup['warning'].Txt, SN_PASERVER_DUP_HOST_FMT) and
      DDup['warning'].Trae(PROF_NAME), Copy(Sale, 1, 400));
    // F1-11: el .profile de PROF_DUP sin su Profile_port (el IDE lo lee como el 64211) y uno nuevo al 64211. En localhost: en
    // 127.0.0.1:64211 el IDE de esta maquina ya tiene uno de verdad (windows-local, medido el 8-nov), y el aviso lo citaba a
    // el; en localhost no hay ninguno, y el aviso solo puede salir del de la prueba
    var Dup := ProfileFiles(PROF_DUP);
    if Dup <> nil then
    begin
      // por bytes: el resto del fichero (su BOM, sus saltos) se queda como lo escribio paclient
      var B := Crudo(Dup[0]);
      B := TRegEx.Replace(B, '[ \t]*<Profile_port>[^<]*</Profile_port>\r?\n?', '');
      EscribeCrudo(Dup[0], TRegEx.Replace(B, '<Profile_host>[^<]*</Profile_host>', '<Profile_host>localhost</Profile_host>'));
    end;
    Sale := Srv_.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_SIN_PUERTO, 'host', 'localhost', 'password',
      'x', 'platform', 'Linux64'], 60);
    var DSp := TJson.De(Sale);
    Check('F1-11 un perfil sin Profile_port es el 64211: uno nuevo al 64211 avisa de el (comparaba el texto)',
      (Dup <> nil) and (DSp['profile'].Txt = PROF_SIN_PUERTO) and Es(DSp['warning'].Txt, SN_PASERVER_DUP_HOST_FMT) and
      DSp['warning'].Trae(PROF_DUP), Dice([Copy(Sale, 1, 400), Junta(Dup)]));
    // test-connection with profile: dead port -> connected false, E0003
    Sale := Srv_.Call('delphi_paserver', ['command', 'test-connection', 'name', PROF_NAME], 90);
    try
      D := TJson.Cargado(Sale);
      Check('test-connection perfil muerto: connected=false', D['connected'].No, Copy(Sale, 1, 250));
      Check('test-connection: trae el output de paclient', D['paclientOutput'].Trae('E0003'), Copy(Sale, 1, 300));
      // get-sdk con el PAServer apagado: lo dice (DENIED, con E0003) ANTES de crear nada; culpaba a la distro con PAS-030
      // (sexta revision)
      var Out2 := Srv_.Call('delphi_paserver', ['command', 'get-sdk', 'name', PROF_NAME], 120);
      Check('get-sdk con el PAServer apagado: FETCH-004 DENIED con E0003, no la culpa a la distro', Rechazado(Out2) and
        Es(Out2, SR_FETCHTARGET_FAIL_FMT) and Out2.Contains('E0003'), Copy(Out2, 1, 300));
      // B12c de la 1.28: el porque, MEDIDO - la ruta TCP al host y puerto del perfil. Contestaba connected:false sin codigo ni
      // consejo (Hermes, 5-nov-2026, con el Zorin apagado) F1-13 (1.29): el bloque de la sonda por SU compositor, el de test-
      // connection sin perfil
      Check('B12c perfil sin ruta: PAS-028 con la ruta medida (tcpReachable false, su host, su puerto y el motivo)',
        Es(D['note'].Txt, SN_PASERVER_TCP_FAIL) and D['tcpReachable'].No and (D['host'].Txt = '127.0.0.1') and
        (D['port'].Txt = DeadPort) and D['reason'].Algo and D['elapsedMs'].EsEntero, Copy(Sale, 1, 400));
      // ...y con la ruta abierta y sin PAServer detras (un oyente que acepta y cierra): lo que nego no es la red, PAS-072
      var Oye := TOyente.Create('', StrToInt(DeadPort));
      var Out3 := '';
      try
        Out3 := Srv_.Call('delphi_paserver', ['command', 'test-connection', 'name', PROF_NAME], 120);
      finally
        Oye.Free;
      end;
      var D3 := TJson.De(Out3);
      Check('B12c perfil con ruta y sin PAServer: connected false, tcpReachable true y PAS-072 (no es la red)',
        D3['connected'].No and D3['tcpReachable'].Si and Es(D3['note'].Txt, SN_PASERVER_PERFIL_RUTA_OK_FMT),
        Copy(Out3, 1, 500));
    except
      Check('test-connection: parsea', False, Copy(Sale, 1, 300));
    end;
  end;
  // test-connection with unknown profile
  Sale := Srv_.Call('delphi_paserver', ['command', 'test-connection', 'name', 'no-such-profile']);
  Check('test-connection perfil inexistente: rechazo con camino', Rechazado(Sale) and Es(Sale, SR_PASERVER_NO_PROFILE_FMT) and
    Sale.Contains('add-profile'), Copy(Sale, 1, 250));
  // raw TCP probe: closed port
  Sale := Srv_.Call('delphi_paserver', ['command', 'test-connection', 'host', '127.0.0.1', 'port', DeadPort], 60);
  try
    D := TJson.Cargado(Sale);
    Check('probe TCP puerto cerrado: tcpReachable=false', D['tcpReachable'].No, Copy(Sale, 1, 250));
    Check('probe TCP: note con diagnostico NAT/firewall', Es(D['note'].Txt, SN_PASERVER_TCP_FAIL), Copy(Sale, 1, 300));
    // un informe, no un fallo de la llamada: salia INVALID_PARAM (sexta revision)
    Check('probe TCP puerto cerrado: es un INFORME (sin "error"), con su motivo', not Fallo(Sale) and not D.Trae('error') and
      D['reason'].Algo, Copy(Sale, 1, 250));
  except
    Check('probe TCP: parsea', False, Copy(Sale, 1, 300));
  end;
  // raw TCP probe: open port (throwaway local listener)
  var Lst := TOyente.Create;
  var OpenPort := Lst.Puerto.ToString;
  Sale := Srv_.Call('delphi_paserver', ['command', 'test-connection', 'host', '127.0.0.1', 'port', OpenPort], 60);
  Lst.Free;
  try
    D := TJson.Cargado(Sale);
    Check('probe TCP puerto abierto: tcpReachable=true', D['tcpReachable'].Si, Copy(Sale, 1, 250));
    Check('V186 la sonda dice que paso porque RemoteHosts deja ese host', D['note'].Trae('RemoteHosts'), Copy(Sale, 1, 400));
  except
    Check('probe TCP abierto: parsea', False, Copy(Sale, 1, 300));
  end;
  // B8 del revisor del paisaje de la 1.27: el puerto lo compone el servidor con el NUMERO que juzgo la puerta
  // (PuertoDeLaLlamada, y PuertoDePAServer con nombre si no hay); tecleado en hexadecimal la sonda marcaba bien y contestaba
  // el texto tecleado (ROJA contra c582da0)
  Lst := TOyente.Create;
  var NumPort := Lst.Puerto;
  Sale := Srv_.Call('delphi_paserver', ['command', 'test-connection', 'host', '127.0.0.1', 'port', Format('0x%X', [NumPort])],
    60);
  Lst.Free;
  try
    D := TJson.Cargado(Sale);
  except
    D := TJson.De('{}');
  end;
  Check(Format('B8 probe TCP con el puerto en hexadecimal: llega y contesta el NUMERO (%d), no lo tecleado', [NumPort]),
    D['tcpReachable'].Si and (D['port'].Txt = NumPort.ToString), Copy(Sale, 1, 250));
  // log masker: the password must NOT appear in the stderr log
  Cierra(Srv_); // su salida de errores esta entera cuando ha cerrado
  var Con := 0;
  var Enmascaradas := 0;
  var Vista := False;
  for var L in Lineas(TextoUtf8(Errores)) do
  begin
    Inc(Con, Ord(L.Contains(PROF_PASSWORD)));
    if L.Replace(' ', '').Contains('"password":"***"') then
    begin
      Inc(Enmascaradas);
      Vista := Vista or L.Contains(DeadPort);
    end;
  end;
  // "nunca aparece" solo vale si se MIRO la linea que la llevaba: la peticion de add-profile con PROF_PASSWORD (la unica con DEAD_PORT y password) tiene
  // que estar en el log, enmascarada. Con el log sin leer no salia ninguna y el check pasaba sin haber visto nada
  Check('log: la password NUNCA aparece en el log', (Con = 0) and Vista, IfThen(Con > 0, Format('en %d lineas', [Con]),
    'no esta en el log la peticion de add-profile con la password'));
  Check('log: la peticion se loguea enmascarada', Enmascaradas >= 1);
  // reseat de un .profile SIN plataforma (A4 de la depuracion de la 1.23): se sembraba en el IDE como Linux64, un dato que el
  // fichero no dice, cuando remove-sdk ya cierra con una plataforma que no se lee (C5). Ahora no se siembra y la respuesta
  // dice por que, en "skipped" como reseat-sdk. APPDATA de prueba con SOLO ese perfil ---
  var Ad := AppdataPerfil(Base + '\sinplat', SIN_PLAT, '127.0.0.1', '');
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'APPDATA=' + Ad], 120, '', '', 'paserver-sinplat');
  Sale := Llama('delphi_paserver', ['command', 'reseat']);
  Cierra(Srv);
  D := TJson.De(Sale);
  Check('reseat: un .profile sin plataforma no se siembra (era Linux64 inventado) y skipped dice por que',
    not D['seated'].Trae(SIN_PLAT) and D['skipped'].Trae(SIN_PLAT) and D['skipped'].Trae('platform') and
    (ProfileSeats(SIN_PLAT) = nil), Copy(Sale, 1, 300));
  // read-only process: write commands refused, reads pass
  var Ro: TCliente := Server(['--readonly']);
  Sale := Ro.Call('delphi_paserver', ['command', 'platforms']);
  Check('readonly: platforms sigue abierto', Sale.Contains('platforms') and not Fallo(Sale) and
    TJson.De(Sale)['platforms'].EsLista, Copy(Sale, 1, 150));
  Sale := Ro.Call('delphi_paserver', ['command', 'add-profile', 'name', PROF_NAME, 'host', '127.0.0.1', 'password', 'x']);
  Check('readonly: add-profile rechazado', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 250));
  Sale := Ro.Call('delphi_paserver', ['command', 'test-connection', 'host', '127.0.0.1', 'port', DeadPort]);
  Check('readonly: test-connection rechazado', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 250));
  Sale := Ro.Call('delphi_paserver', ['command', 'get-sdk', 'name', PROF_NAME]);
  Check('readonly: get-sdk rechazado', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 250));
  Cierra(Ro);
  CleanupProfile;
  Check('cleanup: perfil de prueba eliminado', ProfileFiles = nil, Junta(ProfileFiles));
  Check('cleanup: asiento en el IDE eliminado (no ensuciamos la lista del operador)', (ProfileSeats = nil) and
    (ProfileSeats(SIN_PLAT) = nil), Junta(ProfileSeats + ProfileSeats(SIN_PLAT)));
end;

initialization
  Apunta('paserver', 'paserver battery', TPaserver);

end.
