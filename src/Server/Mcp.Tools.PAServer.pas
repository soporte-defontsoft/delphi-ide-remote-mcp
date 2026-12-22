unit Mcp.Tools.PAServer;

{ delphi_paserver: the bridge for building/running on OTHER platforms. RAD
  Studio deploys to Linux/macOS through the Platform Assistant (PAServer)
  running on the target; the installers ship inside the Delphi installation.

  The READ half of that flow - discover the installers, see which platforms
  the server can compile and which connection profiles/SDKs already exist:
    - packages   : the PAServer installers (per install), to download with
                   delphi_fetch and run on the Linux/Mac target.
    - platforms  : platforms this server can target, and whether each already
                   has a connection profile + SDK ready.
    - profiles   : the connection profiles and platform SDKs registered.

  The NETWORK half (v0.32.0, built against the first live PAServer):
    - add-profile     : register a connection profile (name, host, password;
                        optional port, platform). The file is written by
                        paclient.exe --local itself so the format - password
                        encrypted included - is the IDE's own, never invented.
    - test-connection : dial the PAServer of an existing profile and report
                        whether it answers and accepts the credentials.
  Both are refused for read-only credentials; their arguments are vetted at
  the gate (PAServerArgDenied) like every other command-line sink. }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts,
  Lsp.Attributes;  // [RutaDelServidor]: que parametro es una ruta NUESTRA

type
  TDelphiPAServerParams = class
  private
    FCommand: string;
    FProfile: string;
    FHost: string;
    FPort: string;
    FPassword: string;
    FPlatform: string;
    FExe: string;
    FProject: string;
    FArgs: string;
    FJob: string;
    FSdk: string;
    FActive: string;
    FTimeoutMs: Integer;
    FOut: string;
  public
    [SchemaDescription(SP_PASERVER_COMMAND)]
    property Command: string read FCommand write FCommand;
    [SchemaDescription(SP_PASERVER_NAME)]
    property Profile: string read FProfile write FProfile;
    [SchemaDescription(SP_PASERVER_HOST)]
    property Host: string read FHost write FHost;
    [SchemaDescription(SP_PASERVER_PORT)]
    property Port: string read FPort write FPort;
    [SchemaDescription(SP_PASERVER_PASSWORD)]
    property Password: string read FPassword write FPassword;
    [SchemaDescription(SP_PASERVER_PLATFORM)]
    property Platform: string read FPlatform write FPlatform;
    // El .dproj es NUESTRO: vive aqui, aunque lo que se ejecuta este alla.
    [SchemaDescription(SP_PASERVER_PROJECT)]
    [RutaDelServidor]
    property Project: string read FProject write FProject;
    // SIN marca, y es la otra excepcion del contrato (con
    // delphi_config.remotedir): este fichero esta EN LA CARPETA DESPLEGADA
    // DEL TARGET. Nuestra jaula no tiene nada que decir sobre el.
    [SchemaDescription(SP_PASERVER_EXE)]
    property Exe: string read FExe write FExe;
    [SchemaDescription(SP_PASERVER_ARGS)]
    // los argumentos del programa en el TARGET: contenido, no rutas nuestras
    [Contenido]
    property Args: string read FArgs write FArgs;
    [SchemaDescription(SP_PASERVER_JOB)]
    property Job: string read FJob write FJob;
    [SchemaDescription(SP_PASERVER_SDK)]
    property Sdk: string read FSdk write FSdk;
    [SchemaDescription(SP_PASERVER_ACTIVE)]
    property Active: string read FActive write FActive;
    [SchemaDescription(SP_PASERVER_TIMEOUT)]
    property TimeoutMs: Integer read FTimeoutMs write FTimeoutMs;
    // el fichero, en ESTE servidor, donde va entera la salida de remote-run y
    // output (RUN-028): ruta NUESTRA, como el out del logcat de delphi_adb
    [SchemaDescription(SP_PASERVER_OUT)]
    [RutaDelServidor]
    property Out: string read FOut write FOut;
  end;

  TDelphiPAServerTool = class(TMCPToolBase<TDelphiPAServerParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiPAServerParams): string; override;
  public
    constructor Create; override;
  end;


{ LA puerta de todo lo que se ejecuta en un destino por PAServer, sea para
  lanzarlo, pararlo, leer lo que dejo o hacer un gesto en su escritorio:
  AllowRemoteRun, un perfil (ASinPerfil si falta) cuyo host permite el
  workspace, y el proyecto en RemoteRunProjects - un .dproj NUESTRO,
  dentro de la jaula y existente. AProj vacio es el nodo de escritorio
  empaquetado, que solo pide delphi_desktop: su permiso es el del host
  (ProfileDesktopDenied, que esa tool pregunta detras; un trabajo no llega aqui
  sin proyecto, TrabajoDenegado). La usan delphi_paserver (remote-run, kill,
  output) y delphi_desktop; hasta el 26-sep cada una llevaba su copia, y la de
  desktop no miraba si el .dproj existia. }
function EjecucionRemotaDenegada(const AProf, AProj, ASinPerfil: string): string;

implementation

uses
  System.Classes,
  System.JSON,
  System.IOUtils,
  System.StrUtils,
  Winapi.Windows,
  System.RegularExpressions,
  Lsp.RemoteRun,
  Lsp.Guard,
  System.Diagnostics,
  IdTCPClient,
  MCPServer.Registration,
  Lsp.Discovery,
  Lsp.Dproj,
  Lsp.BuildRunner,
  Lsp.NetDrives,
  Lsp.Listas, // AgrupaPorCarpeta: los paquetes por carpeta
  Lsp.Json,
  Lsp.Casa,
  Lsp.Settings,
  Lsp.ProcessLaunch, // TrocearArgs / EnComillas
  Lsp.Puertas, // LeeTexto/EscribeTexto: las puertas, con el IDE como lugar
  Lsp.Codificacion, // ekUtf8Bom
  Lsp.Args,
  Lsp.Pascal, // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.Rutas,
  Lsp.NombresDeTrabajo,
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.RegistroDelIde,
  Lsp.JuecesDeArgumentos;

const
  { La plataforma de los SDK que trae get-sdk y que este servidor registra,
    reasienta y quita: hoy solo Linux64 (macOS necesita un Mac con su PAServer
    y no tiene get-sdk). La decian seis literales y dos textos a mano (R5 del
    censo de Fable, depuracion de la 1.23). }
  PLATAFORMA_DE_GETSDK = 'Linux64';

constructor TDelphiPAServerTool.Create;
begin
  inherited;
  FName := 'delphi_paserver';
  FDescription := SD_PASERVER;
end;

{ Human hint for how to install/run a given PAServer package on the target. }
function InstallHint(const AFile: string): string;
var
  N: string;
begin
  N := LowerCase(TPath.GetFileName(AFile));
  if N.EndsWith('.tar.gz') then
    // Both warnings are field-measured (2026-08-21). (1) A headless paserver
    // whose stdin hits EOF spins its ">>>" prompt in a tight loop - 99.8%
    // CPU and a log growing 295 MB in 20 min; the sleep pipe keeps stdin
    // open. (2) -passfile with the password in PLAIN TEXT made the server
    // reject that exact string on login, while -password=<pwd> inline
    // authenticated first try - the passfile does not seem to be read as
    // plain text, so prefer -password for ad-hoc runs (mind `ps` shows it).
    Result := MsgFmt(SN_PAS_LINUX_FETCH_TAR_FMT, [TPath.GetFileName(AFile)])
  else if N.EndsWith('.pkg') then
    Result := MsgText(SN_PAS_MACOS_FETCH_OPEN_PKG)
  else if N.Contains('arm') then
    Result := MsgText(SN_PAS_WINARM_FETCH_RUN_SETUP)
  else
    Result := MsgText(SN_PAS_WINDOWS_FETCH_RUN_SETUP);
end;

function PlatformOfPackage(const AFile: string): string;
var
  N: string;
begin
  N := LowerCase(TPath.GetFileName(AFile));
  if N.Contains('linux') then Result := 'Linux64'
  else if N.EndsWith('.pkg') then Result := 'OSX64/OSXARM64'
  else if N.Contains('arm') then Result := 'WinARM'
  else Result := 'Win64';
end;

{ The directories where PAServer installers live for an install: $(BDS)\PAServer
  and every CatalogRepository\PAServer_for_* (GetIt). }
procedure CollectPackageDirs(const AInfo: TRadStudioInfo; ADirs: TStrings);
var
  Cat, Sub: string;
begin
  ADirs.Add(TPath.Combine(SinBarraFinal(AInfo.RootDir), 'PAServer'));
  // por EL lector de los catalogos (CatalogosDelIde: la tabla del IDE y EL
  // resolutor): la clave sola no traia el del usuario, y el valor crudo se
  // juzgaba contra la carpeta del proceso (C19; revisor del paisaje del cierre)
  for Cat in CatalogosDelIde(AInfo) do
    if TDirectory.Exists(Cat) then
      for Sub in TDirectory.GetDirectories(Cat, 'PAServer_for_*') do
        ADirs.Add(Sub);
end;

function ListPackages: string;
var
  Info: TRadStudioInfo;
  Dirs: TStringList;
  Return: TJSONObject;
  Arr: TJSONArray;
  D, F, Ext: string;
  Obj: TJSONObject;
  Seen: TStringList;
begin
  Return := TJSONObject.Create;
  Arr := TJSONArray.Create;
  Return.AddPair('packages', Arr);
  Seen := TListaDeRutas.Create; // nombres de fichero: como los compara NTFS (Lsp.Rutas)
  Seen.Sorted := True;
  Seen.Duplicates := dupIgnore;
  try
    // los instaladores del PAServer del Delphi de ESTE servidor: el PAServer
    // va con su version (5-oct-2026: antes, los de todas las instalaciones)
    Info := DiscoverRadStudio;
    if Info.Found then
    begin
      // la version UNA vez: un servidor es un Delphi, e iba en cada
      // instalador (censo de respuestas de la 1.15.0)
      Return.AddPair('delphiVersion', Info.Version);
      Dirs := TStringList.Create;
      try
        CollectPackageDirs(Info, Dirs);
        for D in Dirs do
        begin
          if not TDirectory.Exists(D) then Continue;
          for F in TDirectory.GetFiles(D) do
          begin
            Ext := LowerCase(TPath.GetExtension(F));
            if not (SinMayusculas(F).EndsWith('.tar.gz') or (Ext = '.pkg') or (Ext = '.exe')) then
              Continue;
            if not LowerCase(TPath.GetFileName(F)).Contains('paserver') then
              Continue;
            // the same installer ships in $(BDS)\PAServer AND in the catalog
            // repository - list it once (by name), not twice.
            if Seen.IndexOf(LowerCase(TPath.GetFileName(F))) >= 0 then Continue;
            Seen.Add(LowerCase(TPath.GetFileName(F)));
            Obj := TJSONObject.Create;
            Arr.AddElement(Obj);
            Obj.AddPair('platform', PlatformOfPackage(F));
            Obj.AddPair('path', F);
            try
              Obj.AddPair('sizeBytes', TJSONNumber.Create(TFile.GetSize(F)));
            except end;
            Obj.AddPair('install', InstallHint(F));
          end;
        end;
      finally
        Dirs.Free;
      end;
    end;
    Return.AddPair('note', MsgText(SN_PAS_DOWNLOAD_PACKAGE_DELPHI_FETCH));
    // por carpeta (el organizador): casi todos viven en la misma
    AgrupaPorCarpeta(Return, 'packages');
    Result := Return.ToJSON;
  finally
    Return.Free;
    Seen.Free;
  end;
end;

const
  { La ficha que cada sysroot lleva dentro: de que maquina salio y con que
    glibc/gcc. Nombre feo a proposito - no debe parecerse a nada del target. }
  SDK_FICHA = 'mcp-sdk.json';

{ ------------------------------------------------------------------ SDKs --

  UN SDK = UNA CARPETA, y el proyecto elige cual usar. Es el modelo del propio
  RAD Studio (el mismo de Android: AndroidAPI36.1_64bit.sdk y compania): el
  sysroot vive en <carpeta de SDKs de ESA instalacion>\<nombre>.sdk - que se
  pregunta con IdeSdksDir(version), NUNCA se escribe a mano: en una maquina
  puede haber dos o tres Delphi y cada uno contesta por si mismo -, su fichero
  <nombre>.sdk en el APPDATA del IDE lo describe, y msbuild lo elige con la
  propiedad PlatformSDK (medido en CodeGear.Profiles.Targets: PlatformSDK vacio
  toma DefaultPlatformSDK de EnvOptions.proj).

  Hasta 2026-09-20 get-sdk volcaba SIEMPRE en "Linux64.sdk", asi que traerse el
  sysroot de una segunda maquina lo superponia al de la primera. Medido en la
  maquina de David: esa carpeta tenia a la vez el arbol de Ubuntu/Zorin y el de
  Fedora, DOS libc.so.6 (2.39 y 2.43) y dos arboles de gcc (13 y 16), con las
  rutas de ambos en el Profile_LibraryPath que ve el linker. Funcionaba por el
  ORDEN de esa lista, no por diseno. }

{ Solo letras y digitos, en minusculas: de aqui sale un nombre de carpeta. }
function SoloAlfanumerico(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    if CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9']) then
      Result := Result + C;
  Result := SinMayusculas(Result);
end;

const
  // el prefijo de la carpeta de la casa (CarpetaUnica) donde se baja el
  // os-release del target: con nombre, como los de delphi_test
  // (TEST_ETAPA_PREFIJO) y del nodo (REMOTERUN_VER_PREFIJO) (revisor del
  // paisaje de la 1.27, B9)
  GETSDK_ETAPA_PREFIJO = 'sdk-';

{ Que distro es el target, por su /etc/os-release y por el mismo transporte que
  el resto del SDK: 'zorin18', 'fedora44', 'ubuntu2404'. '' si no se puede leer,
  y entonces get-sdk se niega (PAS-065): se caia al nombre del perfil y se
  bajaba encima de lo que hubiera en esa carpeta (V10). }
function EtiquetaDelTarget(const APaClient, AProfName: string): string;
var
  Tmp, F, L, Id, Ver, Salida: string;
begin
  Result := '';
  // Temporal DEL SERVIDOR: se baja el /etc/os-release del target, se lee y se
  // tira. El agente no lo ve nunca, asi que va junto al ejecutable y no en la
  // jaula de nadie (ver el nombrador en Lsp.Casa).
  Tmp := CarpetaUnica(ServerTempDir, GETSDK_ETAPA_PREFIJO);
  try
    CrearCarpeta(Tmp);
    Paclient(APaClient, PaclientPlazo(30) + ' ' + PaclientGet('/etc/os-release', Tmp), AProfName, Salida);
    F := TPath.Combine(Tmp, 'os-release');
    if not TFile.Exists(F) then
      Exit;
    Id := '';
    Ver := '';
    for L in LineasDelTexto(LeeTexto(F, [ltTemporal])) do
    begin
      if L.StartsWith('ID=') then
        Id := L.Substring(3).Trim(['"', ' ']);
      if L.StartsWith('VERSION_ID=') then
        Ver := L.Substring(11).Trim(['"', ' ']);
    end;
    Result := SoloAlfanumerico(Id) + SoloAlfanumerico(Ver);
  finally
    try
      BorraArbol(Tmp); // sin cruzar enlaces: ver Lsp.Guard
    except
      // un temporal huerfano no estropea un despliegue
    end;
  end;
end;

{ La version de glibc de un sysroot, leida de su propio libc.so.6 ("release
  version 2.39"). ES el dato que decide si un binario servira o no: enlazado
  con una glibc vieja corre en las nuevas, al reves no. }
function VersionDeGlibc(const ASysRoot: string): string;
var
  D, F: string;
  M: TMatch;
begin
  Result := '';
  for D in CarpetasDeLibc do
  begin
    F := TPath.Combine(TPath.Combine(ASysRoot, D), 'libc.so.6');
    if not TFile.Exists(F) then
      Continue;
    try
      // por la puerta de leer: el sysroot es un lugar del IDE si su SDK
      // Manager lo registra (Lsp.Lugares.LugaresDelIde)
      M := TRegEx.Match(TEncoding.ASCII.GetString(LeeBytes(F, [ltIde])),
        'release version (\d+\.\d+)');
      if M.Success then
        Exit(M.Groups[1].Value);
    except
      // un libc ilegible no es motivo para abortar: se queda sin dato
    end;
  end;
end;

{ La ficha que queda DENTRO del sysroot: de donde salio y con que. Es lo que
  permite decir "esta carpeta es de Fedora" sin volver a preguntarle al target,
  y lo que impide superponerle otra distro encima. }
function FichaDeSysroot(const ASysRoot: string): TJSONObject;
var
  F: string;
begin
  Result := nil;
  F := TPath.Combine(ASysRoot, SDK_FICHA);
  if not TFile.Exists(F) then
    Exit;
  try
    Result := ObjetoJson(LeeTexto(F, [ltIde]));
  except
    Result := nil;
  end;
end;

{ La ficha del sysroot (mcp-sdk.json); devuelve donde quedo la copia de la
  que pisa ('' si no habia o si no se pudo escribir: sin ficha se sigue). }
function EscribirFicha(const ASysRoot, ASdk, ADistro, AGlibc, AGcc,
  AProfile, APulled: string; out AMotivo: string): string;
var
  O: TJSONObject;
begin
  Result := '';
  AMotivo := '';
  O := TJSONObject.Create;
  try
    O.AddPair('sdk', ASdk);
    O.AddPair('distro', ADistro);
    O.AddPair('glibc', AGlibc);
    O.AddPair('gcc', AGcc);
    O.AddPair('profile', AProfile);
    // la fecha del pull: la de hoy, o la que ya tenia la ficha cuando no se
    // trajo nada (APulled): asi una repeticion sin cambios escribe la MISMA
    // ficha y el escritor no la pisa ni la copia (A4 de la 1.18.4)
    if APulled <> '' then
      O.AddPair('pulled', APulled)
    else
      O.AddPair('pulled', FechaParaAgente(Now, FORMATO_FECHA_HORA_MINUTO));
    try
      // por la puerta de escribir, con el IDE como lugar: el sysroot de un SDK
      // registrado, y la ficha anterior copiada antes en la casa
      Result := EscribeTexto(TPath.Combine(ASysRoot, SDK_FICHA), O.ToJSON, ltIde, ekUtf8Bom);
    except
      // sin ficha se sigue, pero se DICE (AMotivo): se tragaba, y la siguiente
      // llamada se quedaba sin la guarda de distro (B de la 1.18.4)
      on E: Exception do
        AMotivo := E.Message;
    end;
  finally
    O.Free;
  end;
end;

{ Los SDK que el IDE tiene ASENTADOS en su registro (PlatformSDKs). El gemelo
  de ideRegistrySeats para perfiles: ver los ficheros .sdk y los asientos uno al
  lado del otro ES el diagnostico de "por que el SDK Manager ensena esto". }
function AsientosDeSdk(const AVersion: string): TArray<string>;
begin
  // por EL lector de las subclaves del IDE (Lsp.Discovery): aqui habia otra
  // copia del bucle (Fable, revision de la 1.22.2)
  Result := IdeSubclaves(AVersion, CLAVE_DE_LOS_SDKS);
end;

{ Los Default_<Plataforma> de esa version: que SDK usa el IDE cuando el
  proyecto no dice nada. Es una eleccion del operador y se informa tal cual.
  Por EL lector de los valores de una clave del IDE (IdeValoresDeClave), solo
  la del usuario: aqui habia otra copia del mismo bucle, y un valor que no
  fuera texto lanzaba (revision de la 1.10.0). }
function DefaultsDeSdk(const AVersion: string): TArray<string>;
begin
  Result := nil;
  for var V in IdeValoresDeClave(AVersion, CLAVE_DE_LOS_SDKS, False) do
  begin
    var Plat: string;
    // por EL lector del nombre (Lsp.Discovery), la inversa de su compositor
    if PlataformaDeValorPorDefecto(V.Nombre, Plat) then
      Result := Result + [Plat + ' = ' + V.Dato];
  end;
end;

function AsientoDeSdkExiste(const AVersion, ANombre: string): Boolean;
begin
  // lo contesta EL REGISTRO (IdeExisteSubclave, el juez de V101 que ya usan los perfiles): buscar
  // el nombre en la lista con SameText solo plegaba ASCII, y 'nu.sdk' con enye no era 'Nu.sdk' para
  // el y si para el registro (C5 del revisor del paisaje de la 1.35)
  Result := IdeExisteSubclave(AVersion, ClaveDeSdkPedido(ANombre));
end;

{ El NOMBRE de un SDK que YA existe, tal como lo tiene el IDE: elegido, sin
  mirar mayusculas y con o sin ".sdk", de las dos listas que ensena profiles
  - los .sdk de la carpeta (SdksDelIde) y los asientos del SDK Manager
  (AsientosDeSdk) -; '' si no esta en ninguna. Lo que el agente escribe solo
  ELIGE: el nombre que sigue (y la ruta que se compone con el) es el de la
  lista. remove-sdk y reseat-sdk lo pasaban por SoloAlfanumerico, el formador
  de un nombre NUEVO (la carpeta de get-sdk), y "AndroidAPI36.1_64bit"
  llegaba como "androidapi36164bit", que no esta (Hermes, 15-oct-2026,
  PAS-008 con el nombre deformado). }
function SdkExistente(const AVersion, ASdk: string): string;
var
  Pedido: string;
begin
  Result := '';
  Pedido := NombreSinSdk(ASdk.Trim);
  if Pedido = '' then
    Exit;
  for var F in SdksDelIde(AVersion) do
    if SameFileName(NombreSinSdk(TPath.GetFileName(F)), Pedido) then
      Exit(NombreSinSdk(TPath.GetFileName(F)));
  // (con el comparador del sistema, como los ficheros de arriba: SameText solo pliega ASCII; C5)
  for var A in AsientosDeSdk(AVersion) do
    if SameFileName(NombreSinSdk(A), Pedido) then
      Exit(NombreSinSdk(A));
end;

{ La plataforma que dice el ASIENTO de un SDK en el SDK Manager (PlatformName);
  '' si no hay asiento o no la dice. Para remove-sdk sin fichero: el asiento
  de un SDK que no es de PAServer no se toca. }
function PlataformaDelAsiento(const AVersion, ANombre: string): string;
begin
  // por EL lector de un valor del IDE (Lsp.Discovery), con su except de un
  // valor que no es texto: estaba reescrito aqui (V83 de la 1.23.1)
  Result := IdeConfigValue(AVersion, ClaveDeSdkPedido(ANombre), 'PlatformName');
end;

{ Un SDK registrado, con lo que se sabe de el: nombre, sysroot, y -si lo
  trajo get-sdk- la distro y la glibc con la que se enlaza. Un SDK sin ficha es
  uno de antes o uno del IDE: se informa igual, sin inventarse nada. }
function FichaDeSdk(const AVersion, ASdkFile: string): TJSONObject;
var
  Xml, Raiz, Ficha: string;
  O: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
  Result.AddPair('name', NombreSinSdk(TPath.GetFileName(ASdkFile)));
  Xml := '';
  try
    Xml := LeeTexto(ASdkFile, [ltIde]);
  except
    Exit;
  end;
  Raiz := TagValue(Xml, 'Profile_sysroot');
  if Raiz = '' then
    Exit;
  Result.AddPair('sysroot', Raiz);
  // Los .sdk que escribe el IDE usan su macro; aqui se sabe a que apunta, y
  // sin expandirla no se podria decir nada de los SDK del SDK Manager.
  Raiz := SysrootDeSdk(AVersion, Xml);
  if Raiz.Contains('$(') or not TDirectory.Exists(Raiz) then
    Exit; // con macros sin expandir (o sin carpeta) no hay nada que mirar
  // La glibc SIEMPRE se lee del propio sysroot: es el dato que decide si un
  // binario correra en el destino, y lo tienen tambien los SDK del IDE.
  Ficha := VersionDeGlibc(Raiz);
  if Ficha <> '' then
    Result.AddPair('glibc', Ficha);
  // LA ficha del sysroot, por SU lector (FichaDeSysroot: aqui estaba su
  // cuerpo otra vez). Un campo que no es texto ("distro": {} en una ficha
  // tocada a mano) se salta: GetValue<string> lanzaba, y la respuesta de
  // profiles entera era un INTERNAL (revision de la 1.13.0)
  O := FichaDeSysroot(Raiz);
  if Assigned(O) then
  try
    for var Clave in TArray<string>.Create('distro', 'gcc', 'profile',
      'pulled') do
      if O.GetValue(Clave) is TJSONString then
        Result.AddPair(Clave, TJSONString(O.GetValue(Clave)).Value);
  finally
    O.Free;
  end;
  if SysrootMezclado(Raiz) then
    Result.AddPair('warning', MsgText(SN_PAS_DOS_DISTROS_MISMO_SYSROOT));
  except
    Result.Free;
    raise;
  end;
end;

function ListProfiles: string;
var
  Asientos: TJSONArray;
  Info: TRadStudioInfo;
  Dir, F: string;
  Return: TJSONObject;
  Profs, Sdks: TJSONArray;
begin
  Return := TJSONObject.Create;
  Profs := TJSONArray.Create;
  Sdks := TJSONArray.Create;
  Return.AddPair('profiles', Profs);
  Return.AddPair('sdks', Sdks);
  try
    // los perfiles y SDKs del Delphi de ESTE servidor (5-oct-2026: antes,
    // los de todas las instalaciones)
    Info := DiscoverRadStudio;
    Dir := '';
    if Info.Found then
      Dir := IdeProfilesDir(Info.Version); // EL lector (era un alias suyo: E12 de la 1.28)
    if (Dir <> '') and TDirectory.Exists(Dir) then
    begin
      for var Nombre in PerfilesDelIde(Info.Version) do // EL lector de la lista
        Profs.Add(Nombre);
      { Cada SDK con SU ficha: de que distro salio y con que glibc. Es lo
        que permite elegir el generico con criterio - se compila con la
        glibc MAS VIEJA del parque - en vez de por el nombre. }
      for F in SdksDelIde(Info.Version) do // EL lector de la lista
        Sdks.AddElement(FichaDeSdk(Info.Version, F));
    end;
    { Lo que el IDE guarda POR SU CUENTA: la clave RemoteProfiles. Se
      informa aparte de los ficheros porque son dos cosas distintas y solo
      una manda para compilar: el FICHERO es lo que leen paclient, MSBuild y
      este servidor; la clave es de donde el IDE saca su lista. Verlas
      juntas es el diagnostico de "por que el IDE no me lo ensena". }
    Asientos := TJSONArray.Create;
    Return.AddPair('ideRegistrySeats', Asientos);
    var SdkSeats := TJSONArray.Create;
    Return.AddPair('ideSdkSeats', SdkSeats);
    var SdkDefs := TJSONArray.Create;
    Return.AddPair('ideSdkDefaults', SdkDefs);
    if Info.Found then
    begin
      for F in AsientosDeSdk(Info.Version) do
        SdkSeats.Add(F);
      for F in DefaultsDeSdk(Info.Version) do
        SdkDefs.Add(F);
      for F in IdeSubclaves(Info.Version, CLAVE_DE_LOS_PERFILES) do
        Asientos.Add(F);
    end;
    Return.AddPair('note', MsgText(SN_PAS_PROFILES_EN_DISCO));
    if (Profs.Count = 0) and (Sdks.Count = 0) then
      Return.AddPair('note2', MsgText(SN_PAS_NO_CONNECTION_PROFILES_SDKS));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

function HasProfileFor(const AVersion, APlatform: string): Boolean;
begin
  // una plataforma esta "lista" si algun .sdk del IDE es DE ella (el SDK es
  // lo que necesita un build remoto): lo dice su Profile_platform, como lo
  // lee el build (SdksDePlataforma). Era una heuristica - el nombre de la
  // plataforma en cualquier parte del texto - que imitaba al juez (norma 6)
  Result := Length(SdksDePlataforma(AVersion, APlatform)) > 0;
end;

function ListPlatforms: string;
var
  Info: TRadStudioInfo;
  Plat: string;
  Return: TJSONObject;
  Arr: TJSONArray;
  Obj: TJSONObject;
  Local: Boolean;
begin
  Return := TJSONObject.Create;
  Arr := TJSONArray.Create;
  Return.AddPair('platforms', Arr);
  try
    // las plataformas del Delphi de ESTE servidor (5-oct-2026)
    Info := DiscoverRadStudio;
    if Info.Found then
    begin
      // la version UNA vez: iba en cada plataforma, la misma en las trece
      // (un servidor es un Delphi; censo de respuestas de la 1.15.0)
      Return.AddPair('delphiVersion', Info.Version);
      for Plat in IdeLibraryPlatforms(Info.Version) do
      begin
        // por su nombre CANONICO (el del .dproj, delphi_build y los .sdk): la
        // clave Library "Android32" es la plataforma "Android", y preguntada
        // por el nombre de la clave salia "needs a PAServer profile + SDK"
        // con su .sdk puesto (M4 del revisor de cierre)
        var Nombre := NombreDeClaveLibrary(Plat); // una clave desconocida, tal cual
        Obj := TJSONObject.Create;
        Arr.AddElement(Obj);
        Obj.AddPair('platform', Nombre);
        Local := IsLocalPlatform(Nombre); // la lista de Lsp.Dproj, no una copia
        var ConSdk := not Local and HasProfileFor(Info.Version, Nombre);
        // se compila AQUI la nativa y la que tiene su SDK: delphi_build compila
        // contra el SDK en local y no usa el perfil (era Local solo: Linux64 con
        // su SDK salia false; test completo de Opus de la 1.22.0)
        Obj.AddPair('buildsLocally', TJSONBool.Create(Local or ConSdk));
        if Local then
          Obj.AddPair('status', MsgText(SF_PAS_STATUS_READY_NATIVE))
        else if ConSdk then
          Obj.AddPair('status', MsgText(SF_PAS_STATUS_READY_SDK))
        else
          Obj.AddPair('status', MsgText(SF_PAS_STATUS_NEEDS_PROFILE_SDK));
      end;
    end;
    Return.AddPair('note', MsgText(SN_PAS_WINDOWS_PLATFORMS_BUILD_NATIVELY));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ The paclient.exe of THIS server's Delphi, and that install (AInfo, for the
  folder of its profiles). Profiles are managed with the IDE's own client so
  the on-disk format is always the IDE's. EL lector es PaClientPath
  (Lsp.RemoteRun): aqui vivia un gemelo que buscaba en todas las
  instalaciones y no respetaba DELPHI_MCP_PACLIENT (5-oct-2026). }
function FindPaClient(out AInfo: TRadStudioInfo): string;
begin
  AInfo := DiscoverRadStudio;
  if not AInfo.Found then
    Exit('');
  Result := PaClientPath;
end;

{ add-profile: paclient --local writes <name>.profile in %APPDATA% with the
  password ENCRYPTED inside (measured; --passfile instead stores the plain
  passfile's PATH - worse, so not used). --local never touches the network:
  the link is verified separately with test-connection. The command line runs
  with no shell and is never logged, so the password only lives in this one
  process argument. }

{ Los asientos del IDE. Medido 2026-09-19, arqueologia con David delante:
  el Connection Profile Manager del IDE NO enumera los .profile del disco -
  lee HKCU\Software\Embarcadero\BDS\<ver>\RemoteProfiles\<nombre> al
  arrancar y lo reescribe al salir; el SDK Manager hace lo mismo con
  PlatformSDKs\<sdk>. paclient y msbuild solo miran ficheros, asi que los
  perfiles del MCP funcionaron un mes por linea de comandos siendo
  invisibles en el IDE. Estos helpers escriben el asiento gemelo: la
  contrasena va CIFRADA y es la misma cadena en fichero y registro
  (verificado byte a byte), o sea que se copia tal cual. Por LA puerta del
  registro del IDE (Lsp.Patch): el asiento que ya estaba se exporta antes y
  se devuelve esa copia; se pisaba y se borraba sin ella (V10). Lanzan si
  no se pudo. }
function RegistrarPerfilEnIde(const AVersion, AName, APlat, AHost: string;
  APort: Integer; const APasswordCifrada: string): string;
begin
  Result := EscribeClaveDelIde(AVersion, ClaveDePerfil(AName), [
    ValorDeTexto('Platform', APlat), ValorDeTexto('HostName', AHost),
    ValorEntero('PortNumber', APort), ValorDeTexto('Password', APasswordCifrada),
    ValorDeTexto('LocalRoot', ''), ValorEntero('PathCount', 0)]);
end;

function BorrarPerfilDelIde(const AVersion, AName: string): string;
begin
  Result := BorraClaveDelIde(AVersion, ClaveDePerfil(AName));
end;

{ One pull of get-sdk: a remote directory mirrored under the local sysroot.
  Optional entries cover layout differences between distros (Ubuntu vs
  RedHat vs /lib symlinked) - a missing one is normal, not a failure. }
type
  TSdkPull = record
    RemoteBase: string;   // POSIX dir on the target
    Recursive: Boolean;   // whole subtree (**) vs direct files (*)
    Group: string;        // GRUPO_GCC/GRUPO_LIBC: ONE of the group must land; '' = extra
  end;

  { Un objeto de arranque o de fin del enlazador: su etiqueta en el
    .defaultsdkpaths y en el .sdk (Perfil) y su valor en el asiento del SDK
    Manager (Asiento). }
  TObjetoDelSdk = record
    Perfil, Asiento: string;
  end;

const
  // las dos macros de una ruta del .defaultsdkpaths: la raiz del sysroot y la
  // version de gcc, que la dice lo que llega del destino
  MACRO_SDKROOT = '$(SDKROOT)';
  MACRO_GCCVERSION = '$(GCCVERSION)';
  GRUPO_GCC = 'gcc';
  GRUPO_LIBC = 'libc';
  // UNA tabla para el .sdk de get-sdk y el asiento de RegistrarSdkEnIde (el .sdk
  // los llevaba escritos a mano, E1 de la 1.29)
  OBJETOS_DEL_SDK: array[0..3] of TObjetoDelSdk = (
    (Perfil: 'Profile_startupobj'; Asiento: 'SDKStartupObj'),
    (Perfil: 'Profile_endcodeobj'; Asiento: 'SDKEndCodeObj'),
    (Perfil: 'Profile_startupobjS'; Asiento: 'SDKStartupObjS'),
    (Perfil: 'Profile_endcodeobjS'; Asiento: 'SDKEndCodeObjS'));

{ EL lector del <PLATAFORMA_DE_GETSDK>.defaultsdkpaths de la instalacion (bin\):
  lo que el asistente de SDK del IDE trae de un destino y escribe en su .sdk y en
  su asiento (David, 2026-09-19: cada Delphi tiene su lista). False sin el
  fichero. Lo leia RegistrarSdkEnIde, y get-sdk llevaba a mano sus rutas y sus
  objetos de arranque (E1 de la 1.29: lo medible no se hardcodea). }
function DefaultSdkPathsDelIde(const ARootDir: string; out AXml: string): Boolean;
var
  Fichero: string;
begin
  AXml := '';
  Fichero := TPath.Combine(BinDelIde(ARootDir), PLATAFORMA_DE_GETSDK + '.defaultsdkpaths');
  if not TFile.Exists(Fichero) then
    Exit(False);
  AXml := LeeTexto(Fichero, [ltIde]);
  Result := True;
end;

{ Sus bibliotecas (ProfileLibrary), en su orden, como rutas del DESTINO sin la
  raiz del sysroot: '/usr/lib64', '/usr/lib/gcc/x86_64-linux-gnu/$(GCCVERSION)'. }
function BibliotecasDelSdk(const AXml: string): TArray<string>;
begin
  Result := [];
  for var T in TramosDeEtiqueta(AXml, 'ProfileLibrary') do
  begin
    var Ruta := AtributoDeTramo(AXml, T, '', 'Include');
    if StartsText(MACRO_SDKROOT, Ruta) then
      Ruta := Ruta.Substring(Length(MACRO_SDKROOT));
    if Ruta <> '' then
      Result := Result + [Ruta];
  end;
end;

{ What the LINKER needs: the ProfileLibrary entries of the .defaultsdkpaths, the
  one with the gcc version as its whole parent tree (crt*/libgcc live there, and
  the version is what arrives). The ProfileInclude entries (C++ headers, tens of
  thousands of small files) are deliberately NOT pulled: this server links
  Delphi.

  GROUP semantics, not per-entry requiredness: the GCC triplet path is the
  distro's choice - Debian/Ubuntu use x86_64-linux-gnu, Fedora/RHEL use
  x86_64-redhat-linux + /usr/lib64 - so every variant is TRIED and what is
  required is that at least one 'gcc' tree and one 'libc' dir actually
  landed. Marking the Debian path required aborted the whole pull on
  Fedora 44 even though the RedHat tree was there (openclaw, live Fedora
  target, 2026-09-11). Which entries make each group is GRAMATICA NUESTRA,
  declared: the file does not say it. The gcc ones are the gcc trees, the ones
  under /usr/ the libc, the rest extras; with the Linux64.defaultsdkpaths of
  37.0 that is the six pulls that were written here by hand, in their order. }
function TraidasDelSdk(const ABibliotecas: TArray<string>): TArray<TSdkPull>;
begin
  Result := [];
  for var B in ABibliotecas do
  begin
    var P: TSdkPull;
    var I := B.IndexOf('/' + MACRO_GCCVERSION);
    if I >= 0 then
    begin
      P.RemoteBase := B.Substring(0, I);
      P.Recursive := True;
      P.Group := GRUPO_GCC;
    end
    else
    begin
      P.RemoteBase := B;
      P.Recursive := False;
      P.Group := IfThen(B.StartsWith('/usr/'), GRUPO_LIBC, '');
    end;
    Result := Result + [P];
  end;
end;

{ Las bases de lo que se trae de un grupo, para decirlas: 'a | b' }
function BasesDelGrupo(const ATraidas: TArray<TSdkPull>; const AGrupo: string): string;
begin
  Result := '';
  for var P in ATraidas do
    if P.Group = AGrupo then
      Result := Result + IfThen(Result <> '', ' | ', '') + P.RemoteBase;
end;

{ El gemelo del SDK en el SDK Manager del IDE: PlatformSDKs\Linux64.sdk
  apuntando al sysroot que get-sdk acaba de aprovisionar. La tabla de rutas
  y los objetos crt NO van clavados aqui: se leen del
  bin\Linux64.defaultsdkpaths que trae CADA instalacion de Delphi (David,
  2026-09-19: cada Delphi tiene su lista), igual que hace el asistente.
  Devuelve True si el asiento queda con sus rutas; el Default_Linux64 solo
  se pone si se pide (la eleccion del operador no se roba). Por LA puerta del
  registro del IDE (Lsp.Patch): lo que ya estaba se exporta antes, y las
  copias salen en ACopiaAsiento y ACopiaDefault ('' si no hubo); se pisaba
  sin copia (V10). Lanza si no se pudo. }
function RegistrarSdkEnIde(const AVersion, ARootDir, ASysRoot,
  ASdkName: string; AFijarDefault: Boolean; out ACopiaAsiento, ACopiaDefault: string): Boolean;
var
  Xml: string;
  I: Integer;
  Valores: TArray<TValorDelIde>;
begin
  Result := False;
  ACopiaAsiento := '';
  ACopiaDefault := '';
  if not DefaultSdkPathsDelIde(ARootDir, Xml) then
    Exit;
  // OJO con la clave: sin la barra salia "BDS37.0\PlatformSDKs", que no la
  // lee nadie (visto 2026-09-20): el SDK quedaba perfecto para msbuild - que
  // solo mira el fichero .sdk - y jamas aparecia en el SDK Manager del IDE.
  // La compone ahora EL compositor de la puerta (ClaveDelIde).
  Valores := [ValorDeTexto('SDKName', NombreDeSdk(ASdkName)),
    ValorDeTexto('SDKDisplayName', PLATAFORMA_DE_GETSDK + ' ' + ASdkName + ' (MCP get-sdk)'),
    ValorDeTexto('PlatformName', PLATAFORMA_DE_GETSDK),
    ValorDeTexto('Version', ''),
    ValorDeTexto('SystemRoot', PrefijoSinBarra(ASysRoot))];
  for var O in OBJETOS_DEL_SDK do
    Valores := Valores + [ValorDeTexto(O.Asiento, TagValue(Xml, O.Perfil))];
  I := 0;
  // las rutas de cabeceras y bibliotecas, en orden de documento, por EL
  // analisis (era una regex cuyo .*? se llevaba la FileMask de la entrada
  // siguiente si a una le faltaba)
  var Cabeceras := TramosDeEtiqueta(Xml, 'ProfileInclude');
  var Bibliotecas := TramosDeEtiqueta(Xml, 'ProfileLibrary');
  var C := 0;
  var B := 0;
  while (C <= High(Cabeceras)) or (B <= High(Bibliotecas)) do
  begin
    var EsBiblioteca := (C > High(Cabeceras)) or
      ((B <= High(Bibliotecas)) and (Bibliotecas[B].Abre < Cabeceras[C].Abre));
    var E: TTramoXml;
    if EsBiblioteca then
    begin
      E := Bibliotecas[B];
      Inc(B);
    end
    else
    begin
      E := Cabeceras[C];
      Inc(C);
    end;
    Valores := Valores + [ValorDeTexto('Path' + IntToStr(I), AtributoDeTramo(Xml, E, '', 'Include')),
      ValorDeTexto('Mask' + IntToStr(I), ValorDentro(Xml, 'FileMask', E)),
      ValorDeTexto('IncludeSubDir' + IntToStr(I),
        IfThen(SameText(ValorDentro(Xml, 'SubDirs', E), 'True'), '1', '0')),
      ValorEntero('Type' + IntToStr(I), Ord(EsBiblioteca))];
    Inc(I);
  end;
  Valores := Valores + [ValorEntero('PathCount', I)];
  ACopiaAsiento := EscribeClaveDelIde(AVersion, ClaveDeSdkPedido(ASdkName), Valores);
  // El SDK "activo" de la plataforma: la negrita de la lista del SDK
  // Manager, y lo que usa un proyecto que no diga nada. SOLO se toca si
  // lo piden (David, 20-sep): traerse un sysroot no es decidir con que
  // compila esta maquina, y un proyecto Windows no necesita ningun SDK.
  if AFijarDefault then
    ACopiaDefault := EscribeClaveDelIde(AVersion, CLAVE_DE_LOS_SDKS,
      [ValorDeTexto(ValorPorDefectoDePlataforma(PLATAFORMA_DE_GETSDK), NombreDeSdk(ASdkName))]);
  Result := I > 0;
end;

{ El perfil que nombra el agente, por EL juez de la lista del IDE
  (PerfilDelIde): '' y en ANombre SU nombre - el de su .profile, el que usan
  el deploy y el IDE -, o PAS-022. remove-profile, test-connection y get-sdk
  lo miraban con TFile.Exists(RutaDePerfil(...)) a mano y seguian con lo
  tecleado (R12 del censo de Fable, depuracion de la 1.23). }
function PerfilElegido(const AVersion, APedido: string; out ANombre: string): string;
begin
  Result := '';
  ANombre := PerfilDelIde(AVersion, APedido);
  if ANombre = '' then
    Result := MsgFmt(SR_PASERVER_NO_PROFILE_FMT, [APedido.Trim]);
end;

{ El preambulo de una operacion sobre un perfil que ya existe (test-connection,
  get-sdk): el paclient del IDE (AInfo, APaClient), el perfil por EL juez de
  la lista (PerfilElegido: su nombre en ANombre) y su host por la puerta de
  red (ProfileHostDenied). '' o la negativa. Estaba escrito igual en las dos
  (W5 de la auditoria de duplicados del 16-oct; V34 de la 1.23). }
function PerfilParaOperar(const APedido: string; out AInfo: TRadStudioInfo;
  out APaClient, ANombre: string): string;
begin
  ANombre := '';
  APaClient := FindPaClient(AInfo);
  if APaClient = '' then
    Exit(PaclientQueFalta(MsgText(SR_PASERVER_NO_PACLIENT)));
  Result := PerfilElegido(AInfo.Version, APedido, ANombre);
  if Result = '' then
    Result := ProfileHostDenied(ANombre);
end;

{ El puerto de la llamada: el NUMERO que juzgo la puerta (PAServerArgDenied:
  TryStrToInt, 1-65535), o el de un PAServer al que nadie da otro
  (PuertoDePAServer). Lo compone el servidor: $1F o 0x1F pasaban la puerta y
  viajaban asi a paclient, mientras el registro del IDE guardaba el numero
  (revisor del paisaje de la 1.27: el agente elige, el servidor compone). Lo
  piden add-profile y test-connection, que lo leian cada uno con su literal. }
function PuertoDeLaLlamada(const Params: TDelphiPAServerParams): Integer;
begin
  if Params.Port.Trim = '' then
    Result := PuertoDePAServer
  else
    Result := StrToInt(Params.Port.Trim);
end;

{ El puerto de un perfil: el que dice su Profile_port, o el de un PAServer
  al que nadie da otro (PuertoDePAServer) si no lo dice. Lo piden reseat,
  test-connection y el aviso de duplicado de add-profile, que comparaba el
  texto crudo: un perfil sin Profile_port (el 64211) no se veia igual que uno
  nuevo en el 64211 (F1-11 de la 1.29). }
function PuertoDelPerfil(const ACampos: TCamposDePerfil): Integer;
begin
  Result := StrToIntDef(ACampos.Puerto.Trim, PuertoDePAServer);
end;

function AddProfile(const Params: TDelphiPAServerParams): string;
var
  Info: TRadStudioInfo;
  PaClient, ProfName, Host, Plat, Output, ProfileFile: string;
  AvisoDup, Fallo: string;
  Campos: TCamposDePerfil;
  Puerto: Integer;
  ExitCode: Cardinal;
  Return: TJSONObject;
begin
  ProfName := Params.Profile.Trim;
  Host := Params.Host.Trim;
  if ProfName = '' then Exit(MsgFmt(SR_PASERVER_NEED_FMT, ['profile']));
  if Host = '' then Exit(MsgFmt(SR_PASERVER_NEED_FMT, ['host']));
  if Params.Password = '' then Exit(MsgFmt(SR_PASERVER_NEED_FMT, ['password']));
  // Creating a profile IS declaring where this machine may connect, so it
  // goes through the same door as the raw probe. Without this the whitelist
  // was theatre: an agent wrote a profile pointing at any host:port and then
  // "tested the connection" to it - a port scanner with a reliable oracle
  // (measured 2026-08-25, on this very server, while it was being audited).
  Result := ProbeHostDenied(Host);
  if Result <> '' then
    Exit;
  Puerto := PuertoDeLaLlamada(Params);
  // the gate already refused anything outside PACLIENT_PLATFORMS with this very
  // judge (PlataformaDePaclient, C4); here it gives paclient's exact casing, and
  // an empty platform takes the default.
  Plat := PlataformaDePaclient(Params.Platform.Trim);
  if Plat = '' then
    Plat := PLATAFORMA_DE_GETSDK;
  PaClient := FindPaClient(Info);
  if PaClient = '' then Exit(PaclientQueFalta(MsgText(SR_PASERVER_NO_PACLIENT)));
  // Un nombre existente NUNCA se pisa (lo pudo crear el IDE u otro agente
  // con una contrasena que este no conoce); y si otro perfil ya apunta al
  // mismo host:puerto, se crea pero avisando - contra los perfiles a lo
  // loco (David, 2026-09-19).
  ProfileFile := RutaDePerfil(Info.Version, ProfName);
  if PerfilDelIde(Info.Version, ProfName) <> '' then // EL juez de la lista
    Exit(MsgFmt(SR_PASERVER_PROFILE_EXISTS_FMT,
      [ProfName, HostDePerfil(Info.Version, ProfName)]));
  AvisoDup := '';
  for var Otro in PerfilesDelIde(Info.Version) do // EL lector de la lista
    // EL lector de un perfil listado (B12 de la 1.28: se leia a mano); uno
    // ilegible no impide crear el nuevo
    if (LeeCamposDePerfil(Info.Version, Otro, Campos, Fallo) = lpLeido) and
       SameText(Campos.Host, Host) and (PuertoDelPerfil(Campos) = Puerto) then
      AvisoDup := MsgFmt(SN_PASERVER_DUP_HOST_FMT, [Otro]);
  // cualificada: la variable local PaClient tapa a la funcion (sin mayusculas)
  ExitCode := Cardinal(Lsp.RemoteRun.Paclient(PaClient,
    PaclientPerfilNuevo(Host, Puerto, Params.Password, Plat), ProfName, Output, 30000));
  if (ExitCode = 0) and TFile.Exists(ProfileFile) then
  begin
    // el asiento gemelo del IDE, con la contrasena YA cifrada por paclient;
    // uno viejo con ese nombre (sin .profile) se exporta antes, y si no se
    // pudo escribir se dice: ideRegistered era True pasara lo que pasara
    var CopiaAsiento := '';
    var SinAsiento := '';
    try
      // la contrasena cifrada, por EL lector de un perfil listado: el que
      // paclient acaba de escribir (B12 de la 1.28: se leia a mano)
      case LeeCamposDePerfil(Info.Version, ProfName, Campos, Fallo) of
        lpLeido:
          CopiaAsiento := RegistrarPerfilEnIde(Info.Version, ProfName, Plat, Host, Puerto,
            Campos.Password);
        lpIlegible:
          SinAsiento := Fallo;
      else
        SinAsiento := MsgFmt(SR_PASERVER_NO_PROFILE_FMT, [ProfName]);
      end;
    except
      on E: Exception do
        SinAsiento := E.Message;
    end;
    OlvidaNodoComprobado(ProfName);
    Return := TJSONObject.Create;
    try
      Return.AddPair('profile', ProfName);
      Return.AddPair('file', ProfileFile);
      Return.AddPair('host', Host);
      Return.AddPair('port', IntToStr(Puerto));
      Return.AddPair('platform', Plat);
      Return.AddPair('delphiVersion', Info.Version);
      Return.AddPair('ideRegistered', TJSONBool.Create(SinAsiento = ''));
      if SinAsiento <> '' then
        Return.AddPair('ideSeatError', SinAsiento);
      if CopiaAsiento <> '' then
        Return.AddPair('previousIdeSeatCopy', CopiaAsiento);
      if AvisoDup <> '' then
        Return.AddPair('warning', AvisoDup);
      Return.AddPair('note', MsgText(SN_PASERVER_PROFILE_OK));
      Result := Return.ToJSON;
    finally
      Return.Free;
    end;
  end
  else if Output.Contains('W0013') then
    // paclient LIES here: exit 0 + "Cannot save profile while bds.exe process
    // is running ... ignored" and no profile on disk. Measured live
    // 2026-08-28 (the operator had the IDE open): the caller believed the
    // profile existed and every later call chased a ghost. Name the real
    // cause and the real fix.
    Result := MsgText(SR_PASERVER_IDE_OPEN)
  else
    // paclient's output never carries the password (it echoes it encrypted).
    Result := MsgFmt(SR_PAS_PACLIENT_EXIT_FMT, [ExitCode, Output.Trim]);
end;

{ test-connection WITHOUT a profile: a raw TCP dial of host:port - the quick
  "does the server reach my PAServer at all?" answer an agent needs before
  chasing credentials (field request from the first live PAServer session:
  the agent had no way to ask whether we reached it). Route only, no
  credentials involved, so a failure here is ALWAYS network/NAT/firewall. }


{ La ruta TCP a AHost:APuerto, marcada de verdad (5 s como mucho): True si
  conecta, o False y AMotivo (el de Indy); AMs, lo que tardo. La de
  test-connection sin perfil y la del perfil que no conecto (B12c de la 1.28). }
function SondaTcp(const AHost: string; APuerto: Integer; out AMotivo: string; out AMs: Int64): Boolean;
var
  Client: TIdTCPClient;
  SW: TStopwatch;
begin
  Result := False;
  AMotivo := '';
  SW := TStopwatch.StartNew;
  Client := TIdTCPClient.Create(nil);
  try
    Client.Host := AHost;
    Client.Port := APuerto;
    Client.ConnectTimeout := 5000;
    try
      Client.Connect;
      Result := True;
      Client.Disconnect;
    except
      on E: Exception do
        AMotivo := E.Message;
    end;
  finally
    Client.Free;
  end;
  SW.Stop;
  AMs := SW.ElapsedMilliseconds;
end;

{ ...y lo que dice de ella una respuesta, UNA vez: host, port, tcpReachable,
  elapsedMs y, si conecto, ANotaSiConecta; si no, reason (el texto de Indy) y
  la nota de que mirar. Lo componian a mano test-connection sin perfil y el
  perfil que no conecto, y el segundo perdia elapsedMs (F1-13 de la 1.29). }
procedure PonSondaTcp(AObj: TJSONObject; const AHost: string; APuerto: Integer;
  const ANotaSiConecta: string);
var
  Ok: Boolean;
  Err: string;
  Ms: Int64;
begin
  Ok := SondaTcp(AHost, APuerto, Err, Ms);
  AObj.AddPair('host', AHost);
  AObj.AddPair('port', IntToStr(APuerto));
  AObj.AddPair('tcpReachable', TJSONBool.Create(Ok));
  AObj.AddPair('elapsedMs', TJSONNumber.Create(Ms));
  if Ok then
    AObj.AddPair('note', ANotaSiConecta)
  else
  begin
    // un INFORME, como su gemela con perfil (connected:false): el
    // texto de Indy iba en "error" sin etiqueta y la llamada salia
    // INVALID_PARAM ("corrige la llamada") con la llamada bien hecha
    // (sexta revision)
    AObj.AddPair('reason', Err);
    AObj.AddPair('note', MsgText(SN_PASERVER_TCP_FAIL));
  end;
end;

function TcpProbe(const AHost: string; APuerto: Integer): string;
var
  Return: TJSONObject;
begin
  Return := TJSONObject.Create;
  try
    PonSondaTcp(Return, AHost, APuerto, MsgText(SN_PASERVER_TCP_OK));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ test-connection: paclient with ONLY the profile name connects, authenticates
  and exits - exit 0 = the PAServer answered and took the credentials. }
{ Take a connection profile out again. It lives outside the workspace (the
  IDE keeps them under the user's profile), so no other tool here can remove
  it: an agent that created one for a test had no way to clean up after
  itself and left three behind for the operator (field round 11). }
function RemoveProfile(const Params: TDelphiPAServerParams): string;
var
  Info: TRadStudioInfo;
  ProfName, ProfileFile: string;
begin
  ProfName := Params.Profile.Trim;
  if ProfName = '' then
    Exit(MsgText(SR_PASERVER_NEED_NAME));
  if BadProfileName(ProfName) then // la de la puerta: un '..' no llega a RemoveDir
    Exit(MsgFmt(SR_PASERVER_NAME_FMT, [ProfName]));
  Info := DiscoverRadStudio;
  if not Info.Found then
    Exit(MsgText(SR_SIN_RAD_STUDIO));
  var DelIde: string;
  Result := PerfilElegido(Info.Version, ProfName, DelIde);
  if Result <> '' then
    Exit;
  ProfName := DelIde;
  ProfileFile := RutaDePerfil(Info.Version, ProfName);
  // el asiento del IDE PRIMERO, por la puerta del registro: se exporta antes
  // a la casa (se borraba sin copia, V10), y si no se puede, no se toca nada
  var CopiaAsiento := '';
  try
    CopiaAsiento := BorrarPerfilDelIde(Info.Version, ProfName);
  except
    on E: Exception do
      Exit(MsgEnvuelve(SR_PAS_NO_PUDE_BORRAR_PERFIL_FMT, E.Message));
  end;
  var DeLaCopia := '';
  if CopiaAsiento <> '' then
    DeLaCopia := MsgFmt(SN_PAS_COPIA_DEL_ASIENTO_FMT, [CopiaAsiento]);
  // por la puerta, con el IDE como lugar: se copia antes en la casa del
  // servidor (se borraba sin copia, irrecuperable: medida M3)
  var Copia := '';
  try
    Copia := BorraFichero(ProfileFile, ltIde);
  except
    on E: Exception do
      Exit(MsgEnvuelve(SR_PAS_NO_PUDE_BORRAR_PERFIL_FMT, E.Message) + DeLaCopia);
  end;
  OlvidaNodoComprobado(ProfName);
  Result := MsgFmt(SN_PASERVER_PROFILE_REMOVED_FMT, [ProfName]);
  if Copia <> '' then
    Result := Result + MsgFmt(SN_PAS_COPIA_DEL_IDE_FMT, [Copia]);
  Result := Result + DeLaCopia;
  // paclient deja una carpeta VACIA con el nombre del perfil en el directorio
  // de SDKs del IDE al crearlo, y nadie la recogia: medido el 2026-09-22, diez
  // carpetas huerfanas de perfiles de prueba en la maquina del operador.
  // RemoveDir solo se lleva una carpeta vacia; si tiene algo, se queda.
  var Huerfana := TPath.Combine(IdeSdksDir(Info.Version), ProfName);
  var CodigoHuerfana: Cardinal;
  if TDirectory.Exists(Huerfana) and QuitaCarpetaConReintentos(Huerfana, CodigoHuerfana) then
    Result := Result + MsgText(SN_PAS_TAMBIEN_CARPETA_VACIA_SDKS);
end;

{ Por que no conecto un perfil: la ruta TCP a SU host y puerto, medida con
  la sonda de test-connection sin perfil. Sin ruta, PAS-028 (que mirar, en
  orden); con ruta, PAS-072: lo que nego es el PAServer o el perfil, y
  paclientOutput dice que. Contestaba connected:false sin codigo ni consejo
  (Hermes, 5-nov-2026, con el Zorin apagado; B12c de la 1.28). Un perfil que
  ya no se lee no anade nada: paclientOutput es lo que hay. }
procedure PorQueNoConecto(const AVersion, AProfName: string; AReturn: TJSONObject);
var
  Campos: TCamposDePerfil;
  Motivo: string;
begin
  if not CamposDePerfilListado(AVersion, AProfName, Campos, Motivo) or (Campos.Host.Trim = '') then
    Exit;
  var Puerto := PuertoDelPerfil(Campos);
  PonSondaTcp(AReturn, Campos.Host.Trim, Puerto,
    MsgFmt(SN_PASERVER_PERFIL_RUTA_OK_FMT, [Campos.Host.Trim, Puerto]));
end;

function TestConnection(const Params: TDelphiPAServerParams): string;
var
  Info: TRadStudioInfo;
  PaClient, ProfName, Output: string;
  ExitCode: Cardinal;
  Return: TJSONObject;
begin
  ProfName := Params.Profile.Trim;
  if ProfName = '' then
  begin
    // no profile named: with a host this is the raw reachability probe
    if Params.Host.Trim <> '' then
    begin
      Result := ProbeHostDenied(Params.Host.Trim);
      if Result <> '' then
        Exit;
      Exit(TcpProbe(Params.Host.Trim, PuertoDeLaLlamada(Params)));
    end;
    Exit(MsgText(SR_PASERVER_NEED_NAME));
  end;
  var DelIde: string;
  Result := PerfilParaOperar(ProfName, Info, PaClient, DelIde);
  if Result <> '' then
    Exit;
  ProfName := DelIde;
  ExitCode := Cardinal(PaclientConecta(PaClient, ProfName, Output));
  Return := TJSONObject.Create;
  try
    Return.AddPair('profile', ProfName);
    Return.AddPair('connected', TJSONBool.Create(ExitCode = 0));
    Return.AddPair('paclientOutput', Output.Trim);
    if ExitCode = 0 then
      Return.AddPair('note', MsgText(SN_PASERVER_CONNECTED))
    else
      PorQueNoConecto(Info.Version, ProfName, Return);
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;


{ "Total file(s) copied: 196 file(s)  62.099.159 bytes" -> 196 and 62099159.
  The byte count carries locale thousands separators - digits only. }
procedure ParseCopied(const AOutput: string; out AFiles: Integer; out ABytes: Int64);
var
  L, Digits: string;
  C: Char;
  Parts: TArray<string>;
begin
  AFiles := 0;
  ABytes := 0;
  for L in LineasDelTexto(AOutput) do
    if L.Contains('Total file(s) copied:') then
    begin
      Parts := L.Split([' '], TStringSplitOptions.ExcludeEmpty);
      // "Total file(s) copied: <N> file(s) <bytes> bytes"
      if Length(Parts) >= 4 then
        AFiles := StrToIntDef(Parts[3], 0);
      if Length(Parts) >= 6 then
      begin
        Digits := '';
        for C in Parts[5] do
          if CharInSet(C, ['0'..'9']) then
            Digits := Digits + C;
        ABytes := StrToInt64Def(Digits, 0);
      end;
      Exit;
    end;
end;

function EjecucionRemotaDenegada(const AProf, AProj, ASinPerfil: string): string;
begin
  if not AllowRemoteRun then
    Exit(MsgText(SR_PASERVER_RUN_DISABLED));
  // Sin perfil no hay destino: ProfileHostDenied con '' no encuentra nada
  // y dejaba pasar, y el fallo salia de paclient con otro nombre.
  if AProf = '' then
    Exit(ASinPerfil);
  Result := ProfileHostDenied(AProf);
  if Result <> '' then
    Exit;
  // El nodo es NUESTRO (binario fijo, con su SHA): no es un proyecto de la lista
  if AProj = '' then
    Exit;
  // the project must be one this server may touch, and must exist
  Result := PathDenied(AProj);
  if Result <> '' then
    Exit;
  if not TFile.Exists(AProj) then
    // la carpeta del proyecto, o ...\X.dproj con el proyecto en ...\X\: los nombra
    Exit(NoEsFichero(AProj, MsgFmt(SR_PASERVER_RUN_NOPROJ_FMT, [AProj]), DPROJ_EXTS));
  Result := RemoteRunProjectDenied(AProj);
  if Result <> '' then
    Exit;
  // ...y un nombre que no rompa un campo de paclient: remote-run, kill y output
  // lo meten en --put / --get / --Remove (V217). UNA puerta para los tres; el
  // segundo cerrojo vive dentro de Lsp.RemoteRun
  Result := NombreDeProyectoParaPaclientDenegado(AProj);
end;

{ Lo que pide cada comando de un trabajo (remote-run, kill, output) antes
  de la puerta comun: sus parametros. ANecesita es la negativa cuando falta
  alguno, y AConJob pide ademas "job". Con AllowRemoteRun apagado manda
  esa respuesta, falte lo que falte. }
function TrabajoDenegado(const Params: TDelphiPAServerParams;
  const ANecesita: string; AConJob: Boolean; out AProf, AProj: string): string;
begin
  // con SU nombre, el del IDE, como el build que lo desplego (PerfilConSuNombre);
  // si no esta en la lista, la puerta lo dice (PAS-053)
  AProf := PerfilConSuNombre(DiscoverRadStudio.Version, Params.Profile);
  // un .dpr vale por su .dproj, como en delphi_build (DprojDe)
  AProj := DprojDe(Params.Project.Trim);
  if AllowRemoteRun and ((AProf = '') or (AProj = '')) then
    Exit(ANecesita);
  Result := EjecucionRemotaDenegada(AProf, AProj, ANecesita);
  // kill/output sin job, con su perfil y su proyecto ya pasados por la puerta:
  // la negativa dice que trabajos SI valen (D32 de la 1.29.3; Hermes, 18-nov:
  // output con out= y kill sin job, y antes command=jobs/list). Antes de la
  // puerta no: un perfil o un proyecto que no puede ejecutar no ve los ids
  if (Result = '') and AConJob and (Params.Job.Trim = '') then
    Result := ANecesita + TrabajosQueValen(AProf, AProj);
end;

{ El exe= de remote-run: el binario del proyecto, o un fichero que su
  .deployproj despliega en la plataforma del perfil (por su RemoteName, o el
  nombre de su Include si no lo lleva). Era cualquier fichero de la carpeta
  del destino (Fable, revision de la 1.22.2; David: "si, tiene razon
  Fable"). Los nombres, por EL juez del destino (MismoNombreEnElDestino): en
  Linux exe=Tool pasaba porque se despliega tool, y se ejecutaba un fichero
  que el proyecto no despliega (revisor del paisaje de la 1.27, A4). }
function ExeNoDesplegado(const AProj, AProf, AExe: string): string;
var
  Nombres: TArray<string>;
begin
  Result := '';
  var Plat := PlataformaDelPerfil(AProf);
  // el binario del proyecto, con el nombre que tiene en el destino: EL del exe por defecto
  // (era BinarioDelDestino, el de nuestros binarios: sin su OutputExt; C1/E1 de la 1.35)
  if MismoNombreEnElDestino(Plat, AExe, BinarioDelProyectoEnElDestino(AProj, Plat)) then
    Exit;
  var Manifiesto := ManifiestoDe(AProj);
  Nombres := [];
  if TFile.Exists(Manifiesto) then
  begin
    var M := LeeTexto(Manifiesto, [ltJaula]);
    for var E in EntradasDelManifiesto(M) do
      if SameText(E.Plataforma, Plat) then
      begin
        var N := NombreEnElDestino(M, E);
        if (N <> '') and (PosicionEnElDestino(Plat, N, Nombres) < 0) then
          Nombres := Nombres + [N];
      end;
  end;
  if PosicionEnElDestino(Plat, AExe, Nombres) < 0 then
    Result := MsgFmt(SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT,
      [AExe, Plat, ONinguno(string.Join(', ', Nombres))]);
end;

function RemoteRunCmd(const Params: TDelphiPAServerParams): string;
var
  Prof, Proj, ExeName, Denied: string;
  Res: TJSONObject;
begin
  Denied := TrabajoDenegado(Params, MsgText(SR_PASERVER_RUN_NEEDS), False, Prof, Proj);
  if Denied <> '' then
    Exit(Denied);
  ExeName := Params.Exe.Trim;
  // exe, when given, is a FILE NAME of the deploy folder - never a path, and
  // never a line break: it is the first line of the job file (A4 de la 1.27)
  if (ExeName <> '') and (ExeName.Contains('/') or ExeName.Contains(chr(92)) or
     ExeName.Contains('..') or not ArgumentoCabeEnElTrabajo(ExeName)) then
    Exit(MsgText(SR_PASERVER_RUN_EXENAME));
  // ...ni una orden del lanzador: un fichero desplegado "@kill" iba en la
  // linea del binario del .job como la orden de matar (V196 de la 1.23.1)
  if ExeName.StartsWith(PREFIJO_DE_VERBO) then
    Exit(MsgFmt(SR_PASERVER_RUN_EXE_RESERVADO_FMT, [ExeName]));
  if ExeName <> '' then
  begin
    Denied := ExeNoDesplegado(Proj, Prof, ExeName);
    if Denied <> '' then
      Exit(Denied);
  end;
  // out= se juzga ANTES de lanzar nada: lo que el escritor negaria y .txt/.log
  if Params.Out.Trim <> '' then
  begin
    Denied := VolcadoDenegado(Params.Out.Trim, MsgText(SR_PASERVER_OUT_LOG));
    if Denied <> '' then
      Exit(Denied);
  end;
  // Sin lista negra de metacaracteres (A4 de la 1.27, decision de David): no hay
  // shell en ningun sitio -los argumentos van del fichero de trabajo al argv del
  // lanzador, que solo arranca un binario nativo (execv / CreateProcess)-, y el
  // programa es el del agente. Lo que el formato no lleva, RUN-026 (RemoteRun)
  // True: si el programa sigue vivo, su salida se queda para command=output
  Res := RemoteRun(Prof, Proj, ExeName, TrocearArgs(Params.Args.Trim),
    Params.TimeoutMs, True, True, False, Params.Out.Trim);
  try
    Result := Res.ToJSON;
  finally
    Res.Free;
  end;
end;

{ kill: matar un trabajo que remote-run dejo corriendo. Mismas puertas que
  remote-run (es ejecutar algo en el target, aunque sea para pararlo), y solo
  un trabajo de ESE proyecto en ESE perfil: el lanzador no mata otra cosa. }
function KillCmd(const Params: TDelphiPAServerParams): string;
var
  Prof, Proj, Denied: string;
  Res: TJSONObject;
begin
  Denied := TrabajoDenegado(Params, MsgFmt(SR_PASERVER_JOB_NEEDS_FMT, ['kill']),
    True, Prof, Proj);
  if Denied <> '' then
    Exit(Denied);
  Res := RemoteKill(Prof, Proj, Params.Job.Trim);
  try
    Result := Res.ToJSON;
  finally
    Res.Free;
  end;
end;

{ output: lo que un trabajo de remote-run lleva escrito, aunque su respuesta
  volviera hace rato. Las mismas puertas que kill: trae un fichero de la
  carpeta de ESE proyecto y, leido entero, lo borra alli. }
function OutputCmd(const Params: TDelphiPAServerParams): string;
var
  Prof, Proj, Denied: string;
  Res: TJSONObject;
begin
  Denied := TrabajoDenegado(Params, MsgFmt(SR_PASERVER_JOB_NEEDS_FMT, ['output']),
    True, Prof, Proj);
  if Denied <> '' then
    Exit(Denied);
  // out=, antes de traer nada (el mismo juez que remote-run)
  if Params.Out.Trim <> '' then
  begin
    Denied := VolcadoDenegado(Params.Out.Trim, MsgText(SR_PASERVER_OUT_LOG));
    if Denied <> '' then
      Exit(Denied);
  end;
  Res := RemoteOutput(Prof, Proj, Params.Job.Trim, Params.Out.Trim);
  try
    Result := Res.ToJSON;
  finally
    Res.Free;
  end;
end;

{ jobs: los trabajos que este servidor arranco para ese proyecto y ese perfil desde
  este workspace, del mas antiguo al mas nuevo - la lista que D32 daba solo dentro
  de una negativa, pedida por su nombre (B-jobs de la 1.29.4). Las mismas puertas
  que kill y output: no ensena el id de nada que no se pudiera leer ni parar. No
  pregunta al destino: si sigue vivo lo dice output. }
function JobsCmd(const Params: TDelphiPAServerParams): string;
var
  Prof, Proj, Denied: string;
  Return: TJSONObject;
  Lista: TJSONArray;
begin
  Denied := TrabajoDenegado(Params, MsgText(SR_PASERVER_JOBS_NEEDS), False, Prof, Proj);
  if Denied <> '' then
    Exit(Denied);
  Return := TJSONObject.Create;
  try
    Return.AddPair('command', 'jobs');
    Return.AddPair('profile', Prof);
    Return.AddPair('project', Proj);
    Lista := TJSONArray.Create;
    Return.AddPair('jobs', Lista);
    for var Id in TrabajosDe(Prof, Proj, MaxInt) do
      Lista.Add(Id);
    Return.AddPair('note', MsgText(SN_PASERVER_JOBS_NOTE));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ EL juez de "este SDK lo trajo get-sdk": SU ficha en el sysroot, y en ADistro
  la distro que dice ('' si no la dice). Un sysroot sin ficha lo hizo el IDE,
  alguien a mano o un get-sdk de antes de la ficha, y no es de esta tool: ni
  get-sdk lo pisa ni reseat-sdk le reescribe el asiento (V10, 24-oct-2026). }
function SysrootDeGetSdk(const ASysRoot: string; out ADistro: string): Boolean;
var
  Ficha: TJSONObject;
begin
  ADistro := '';
  Ficha := FichaDeSysroot(ASysRoot);
  Result := Assigned(Ficha);
  if Result then
    try
      // EL lector de un campo de texto: un "distro": {} lanzaba (C6 del cierre)
      ADistro := CampoDeTexto(Ficha, 'distro');
    finally
      Ficha.Free;
    end;
end;

{ LA guarda de get-sdk: si puede escribir el SDK ANombre (su sysroot en
  ASysRoot) con lo que trae un destino de la distro ADistro. '' si no hay nada
  con ese nombre, o si es suyo y de esa distro; si no, la negativa. Solo
  miraba la ficha con las DOS distros conocidas: sin ficha (una carpeta del
  IDE, los restos de un pull a medias), sin os-release o con la distro vacia,
  paclient bajaba encima y el .sdk y el asiento ajenos se pisaban (V10). }
function SdkQueNoSePisa(const AVersion, ANombre, ASysRoot, ADistro: string): string;
var
  Suya: string;
begin
  Result := '';
  if SysrootDeGetSdk(ASysRoot, Suya) then
  begin
    if SameText(Suya, ADistro) then
      Exit;
    // Una distro NO se superpone a otra: dos libc.so.6 y dos arboles de gcc
    // en la misma carpeta, con las rutas de ambos en el Profile_LibraryPath
    // que ve el linker
    if Suya <> '' then
      Exit(MsgFmt(SR_PASERVER_SDK_OTRA_FMT, [NombreDeSdk(ANombre), Suya, ADistro, ADistro]));
  end
  else if not ((TDirectory.Exists(ASysRoot) and not TDirectory.IsEmpty(ASysRoot)) or
    TFile.Exists(RutaDeSdk(AVersion, ANombre)) or AsientoDeSdkExiste(AVersion, ANombre)) then
    Exit; // nada con ese nombre: es nuevo
  Result := MsgFmt(SR_PASERVER_SDK_AJENO_FMT, [NombreDeSdk(ANombre), ADistro]);
end;

{ get-sdk: provision the platform SDK/sysroot locally from the live PAServer
  of a profile, then register it so delphi_build links. Mirrors what the
  IDE's SDK Manager does, measured piece by piece (2026-08-21):
  - paclient --get=<base>/**/*,<dest> recreates the subtree under <dest>
    (verified against a live PAServer: the gcc version dir arrived intact);
  - the IDE-written .sdk file is fully RESOLVED MSBuild XML (no $(SDKROOT)/
    $(GCCVERSION) macros - the Android .sdk on this machine proves it), and
    CodeGear.Delphi.Targets feeds $(Profile_sysroot) to the compiler as its
    --syslibroot, so a sysroot mirror with standard layout is what links;
  - CodeGear.Profiles.Targets imports the .sdk via $(PlatformSDK), which the
    build runner now passes when <Platform>.sdk exists (EnvOptions.proj has
    no command-line default for platforms the SDK Manager never touched). }
function GetSdk(const Params: TDelphiPAServerParams): string;
var
  Info: TRadStudioInfo;
  PaClient, ProfName, Plat, SysRoot, Fallo: string;
  Campos: TCamposDePerfil;
  Output, Pattern, DestDir, GccVer, SdkFile, D: string;
  SdkName, Etiqueta, Glibc: string;
  ExitCode: Cardinal;
  Pull: TSdkPull;
  Return, PullObj: TJSONObject;
  Pulls: TJSONArray;
  NFiles, TotalFiles: Integer;
  GotGcc, GotLibc: Boolean;
  NBytes, TotalBytes: Int64;
  Sb: TStringBuilder;
  LibDirs: TStringList;
begin
  ProfName := Params.Profile.Trim;
  if ProfName = '' then
    Exit(MsgText(SR_PASERVER_NEED_NAME));
  // active, por LA gramatica de un si/no (LeeSiNo), y antes de hacer nada:
  // tenia la suya al final del todo, y active=on o active=xyz se tomaban por
  // un no sin decirlo (revisor del paisaje de la 1.28, J11)
  var Activo := False;
  if (Params.Active.Trim <> '') and not LeeSiNo(Params.Active, Activo) then
    Exit(MsgFmt(SR_PASERVER_ACTIVE_NO_ES_SINO_FMT, [Params.Active.Trim]));
  // ...y el nombre de la carpeta, tambien antes de nada: lo que el formador
  // quitaria ('.', '_', '-', un espacio) se dice; quitado en silencio, el
  // agente pedia luego el build con el nombre que escribio (F1-12 de la 1.29)
  SdkName := SoloAlfanumerico(Params.Sdk);
  if SdkName <> SinMayusculas(Params.Sdk.Trim) then
    Exit(MsgFmt(SR_PASERVER_SDK_NOMBRE_FMT, [Params.Sdk.Trim, SdkName]));
  var DelIde: string;
  Result := PerfilParaOperar(ProfName, Info, PaClient, DelIde);
  if Result <> '' then
    Exit;
  ProfName := DelIde;
  // EL lector de un perfil listado (B12 de la 1.28: se leia a mano).
  // PerfilParaOperar acaba de leerlo para juzgar su host: fallar aqui es una
  // carrera, y se contesta lo mismo que alli
  case LeeCamposDePerfil(Info.Version, ProfName, Campos, Fallo) of
    lpNoListado:
      Exit(MsgFmt(SR_PASERVER_NO_PROFILE_FMT, [ProfName]));
    lpIlegible:
      Exit(MsgFmt(SR_PROFILE_NO_LEIDO_FMT, [ProfName]));
  end;
  Plat := Campos.Plataforma;
  if not SameText(Plat, PLATAFORMA_DE_GETSDK) then
    Exit(MsgFmt(SR_PASERVER_SDK_PLATFORM_FMT, [PLATAFORMA_DE_GETSDK, ProfName, Plat]));
  // lo que se trae y lo que lleva el .sdk, de la lista de ESTA instalacion (E1 de
  // la 1.29: iba escrito aqui), y antes de tocar nada
  var SdkXml: string;
  if not DefaultSdkPathsDelIde(Info.RootDir, SdkXml) then
    Exit(MsgFmt(SR_PASERVER_SDK_SIN_DEFAULTS_FMT, [PLATAFORMA_DE_GETSDK]));
  var Bibliotecas := BibliotecasDelSdk(SdkXml);
  var Traidas := TraidasDelSdk(Bibliotecas);

  // El destino contesta? ANTES de nada: con el PAServer apagado cada
  // descarga salia "skipped (not on this target)" y el final culpaba a la
  // distro (PAS-030; sexta revision); y antes de leer su os-release, que con
  // el destino apagado no se lee y no es culpa de la distro (V10). paclient
  // solo con el perfil conecta y se autentica, como test-connection.
  ExitCode := Cardinal(PaclientConecta(PaClient, ProfName, Output));
  if ExitCode <> 0 then
    Exit(MsgFmt(SR_FETCHTARGET_FAIL_FMT, [ExitCode, Output.Trim]));
  // UNA CARPETA POR SDK Y POR DISTRO, igual que el IDE hace con los de
  // Android: el nombre sale de la DISTRO del target (zorin18, fedora44...), o
  // del parametro "sdk" cuando el operador quiere imponerlo. Sin la distro no
  // hay carpeta propia: se caia al nombre del perfil y se bajaba encima de lo
  // que hubiera, con la distro de la ficha vacia (V10).
  Etiqueta := EtiquetaDelTarget(PaClient, ProfName);
  if Etiqueta = '' then
    Exit(MsgFmt(SR_PASERVER_SDK_SIN_DISTRO_FMT, [ProfName]));
  if SdkName = '' then
    SdkName := Etiqueta;
  SysRoot := CarpetaDeSdk(Info.Version, SdkName);
  Result := SdkQueNoSePisa(Info.Version, SdkName, SysRoot, Etiqueta);
  if Result <> '' then
    Exit;
  CrearCarpeta(SysRoot);
  // La ficha va ANTES de bajar nada: los restos de un pull que falla a medias
  // dicen de que distro son, y el reintento entra; sin ella, la guarda los
  // tomaria por ajenos (V10). Una que ya estaba es de esta distro (la guarda)
  // y se rehace al final, con la glibc y el gcc de lo traido.
  if not TFile.Exists(TPath.Combine(SysRoot, SDK_FICHA)) then
  begin
    var Reclamo: string;
    EscribirFicha(SysRoot, SdkName, Etiqueta, '', '', ProfName, '', Reclamo);
    if Reclamo <> '' then
      Exit(MsgFmt(SR_PASERVER_SDK_SIN_FICHA_FMT, [SysRoot, Reclamo]));
  end;

  Return := TJSONObject.Create;
  Pulls := TJSONArray.Create;
  Return.AddPair('pulls', Pulls);
  TotalFiles := 0;
  TotalBytes := 0;
  GotGcc := False;
  GotLibc := False;
  try
    for Pull in Traidas do
    begin
      if Pull.Recursive then
        Pattern := Pull.RemoteBase + '/**/*'
      else
        Pattern := Pull.RemoteBase + '/*';
      DestDir := TPath.Combine(SysRoot,
        ConBarrasDeWindows(Pull.RemoteBase.TrimLeft(['/'])));
      CrearCarpeta(DestDir);
      ExitCode := Cardinal(Lsp.RemoteRun.Paclient(PaClient, PaclientPlazo(30) + ' ' + PaclientGet(Pattern, DestDir),
        ProfName, Output, 1200000));
      ParseCopied(Output, NFiles, NBytes);
      PullObj := TJSONObject.Create;
      Pulls.AddElement(PullObj);
      PullObj.AddPair('dir', Pull.RemoteBase);
      PullObj.AddPair('filesCount', TJSONNumber.Create(NFiles)); // una cuenta: 'files' es una lista en la casa (1.15.0)
      PullObj.AddPair('bytes', TJSONNumber.Create(NBytes));
      // paclient --get es INCREMENTAL: sobre un sysroot ya traido copia solo
      // lo que cambio, y muchas veces eso es CERO ficheros. Leer "0 copiados"
      // como "esta distro no tiene este arbol" hacia que REPETIR get-sdk -que
      // es lo que la descripcion manda hacer tras actualizar el sistema del
      // destino- acabase RECHAZADO con "no encaja con ninguna distribucion"
      // (medido contra el Fedora el 2026-09-21: gcc 0 ficheros, /usr/lib64 6).
      // Lo que decide es si el arbol ESTA aqui, no cuantos bajaron hoy. Dos
      // distros no se mezclan en una carpeta (la ficha de arriba lo impide),
      // asi que un arbol presente es de ESTA distro.
      var YaEstaba := (ExitCode = 0) and (NFiles = 0) and
        (Length(TDirectory.GetFiles(DestDir, '*',
          TSearchOption.soAllDirectories)) > 0);
      if ((ExitCode = 0) and (NFiles > 0)) or YaEstaba then
      begin
        if YaEstaba then
          PullObj.AddPair('status', MsgText(SF_PAS_PULL_ALREADY_UP_TO_DATE))
        else
          PullObj.AddPair('status', 'ok');
        if Pull.Group = GRUPO_GCC then
          GotGcc := True
        else if Pull.Group = GRUPO_LIBC then
          GotLibc := True;
      end
      else
        // a distro simply does not have this variant: normal, keep going -
        // the GROUP check below decides whether the pull as a whole worked
        PullObj.AddPair('status', MsgText(SF_PAS_PULL_SKIPPED_NOT_TARGET));
      Inc(TotalFiles, NFiles);
      Inc(TotalBytes, NBytes);
    end;

    if not (GotGcc and GotLibc) then
    begin
      Return.AddPair('error', MsgFmt(SR_PASERVER_SDK_NOGROUP_FMT,
        [ProfName, BasesDelGrupo(Traidas, GRUPO_GCC), BasesDelGrupo(Traidas, GRUPO_LIBC)]));
      // lo bajado hasta aqui se queda (gigas) y sin .sdk nadie lo lista: se
      // dice donde, como hace remove-sdk (B de la 1.18.4)
      Return.AddPair('sysrootLeftBehind', SysRoot);
      // ...salvo que la carpeta YA fuera un SDK registrado (un get-sdk repetido
      // que falla a medias): entonces es suyo, y "borrala" seria mentira y
      // peligroso (C3 del cierre de la 1.19.0)
      if not TFile.Exists(RutaDeSdk(Info.Version, SdkName)) then
        Return.AddPair('note', MsgFmt(SN_PASERVER_SDK_RESTOS_FMT, [SysRoot]));
      Exit(Return.ToJSON);
    end;

    // GCC version = the version folder that arrived in a gcc tree.
    GccVer := '';
    for Pull in Traidas do
      if Pull.Group = GRUPO_GCC then
      begin
        DestDir := TPath.Combine(SysRoot, ConBarrasDeWindows(Pull.RemoteBase.TrimLeft(['/'])));
        if TDirectory.Exists(DestDir) then
          for var Sub in TDirectory.GetDirectories(DestDir) do
            if GccVer = '' then
              GccVer := TPath.GetFileName(Sub);
      end;

    // Library search dirs for the .sdk: every pulled dir that exists locally,
    // plus the versioned gcc dir. Fully resolved paths - the IDE-written
    // .sdk files carry no macros and neither does this one.
    LibDirs := TStringList.Create;
    Sb := TStringBuilder.Create;
    try
      // las bibliotecas del .defaultsdkpaths, con la version de gcc que llego
      for var B in Bibliotecas do
        if (GccVer <> '') or not B.Contains(MACRO_GCCVERSION) then
        begin
          D := ConBarrasDeWindows(StringReplace(B, MACRO_GCCVERSION, GccVer, []).TrimLeft(['/']));
          if TDirectory.Exists(TPath.Combine(SysRoot, D)) then
            LibDirs.Add(TPath.Combine(SysRoot, D));
        end;

      Sb.AppendLine('<?xml version="1.0" encoding="utf-8"?>');
      Sb.AppendLine('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" DefaultTargets="">');
      Sb.AppendLine('  <PropertyGroup>');
      // cada linea de elemento por su compositor (Lsp.Dproj.LineaXml, V97)
      // la plataforma que juzgan reseat-sdk y remove-sdk al leerlo: la misma constante
      Sb.Append(LineaXml('    ', 'Profile_platform', PLATAFORMA_DE_GETSDK));
      Sb.Append(LineaXml('    ', 'Profile_host', Campos.Host));
      Sb.Append(LineaXml('    ', 'Profile_port', Campos.Puerto));
      Sb.Append(LineaXml('    ', 'Profile_sdkname', NombreDeSdk(SdkName)));
      Sb.Append(LineaXml('    ', 'Profile_displayname', PLATAFORMA_DE_GETSDK + ' ' + SdkName +
        ' (delphi_paserver get-sdk, profile ' + ProfName + ')'));
      Sb.Append(LineaXml('    ', 'Profile_sysroot', SysRoot));
      // los objetos de arranque y de fin, los del .defaultsdkpaths (iban escritos aqui)
      for var O in OBJETOS_DEL_SDK do
        Sb.Append(LineaXml('    ', O.Perfil, TagValue(SdkXml, O.Perfil)));
      // The Delphi Linux64 block reads $(Profile_LibraryPath) - a PROPERTY,
      // resolved at project-load time - to build DCC_LibraryPath for the
      // linker. The ProfileLibrary ITEMS below only feed _CollapsePaths (a
      // build-time target, Cpp side). Without this property the link dies
      // with "cannot find -lgcc_s" even though the .sdk imports fine
      // (measured against the first live sysroot).
      Sb.Append(LineaXml('    ', 'Profile_LibraryPath', string.Join(';', LibDirs.ToStringArray)));
      if Campos.Password <> '' then
        Sb.Append(LineaXml('    ', 'Profile_password', Campos.Password));
      Sb.AppendLine('  </PropertyGroup>');
      Sb.AppendLine('  <ItemGroup>');
      for D in LibDirs do
      begin
        Sb.AppendLine('    <ProfileLibrary ' + XmlAtributo('Include', D) + '>');
        Sb.AppendLine('      <FileMask>*</FileMask>');
        Sb.AppendLine('      <SubDirs>False</SubDirs>');
        Sb.AppendLine('    </ProfileLibrary>');
      end;
      Sb.AppendLine('  </ItemGroup>');
      Sb.AppendLine('</Project>');

      SdkFile := RutaDeSdk(Info.Version, SdkName);
      // por la puerta de escribir, con el IDE como lugar: un .sdk que ya
      // estaba se copia ANTES en la casa del servidor (se pisaba sin copia);
      // uno que ya dice lo mismo ni se pisa ni se copia, y se dice (A4)
      var HabiaSdk := TFile.Exists(SdkFile);
      var CopiaSdk := EscribeTexto(SdkFile, Sb.ToString, ltIde, ekUtf8Bom);
      if CopiaSdk <> '' then
        Return.AddPair('previousSdkCopy', CopiaSdk)
      else if HabiaSdk then
        Return.AddPair('sdkFileUnchanged', TJSONBool.Create(True));
      // y el asiento del SDK Manager del IDE, leyendo la tabla del
      // defaultsdkpaths de ESTA instalacion (nada clavado), por la puerta del
      // registro: lo que pisa se exporta antes (V10), y si no pudo se dice
      try
        var CopiaAsiento, CopiaDefault: string;
        if RegistrarSdkEnIde(Info.Version, Info.RootDir, SysRoot, SdkName,
          Activo, CopiaAsiento, CopiaDefault) then
          Return.AddPair('ideSdkRegistered', TJSONBool.Create(True));
        if CopiaAsiento <> '' then
          Return.AddPair('previousIdeSeatCopy', CopiaAsiento);
        if CopiaDefault <> '' then
          Return.AddPair('previousIdeDefaultCopy', CopiaDefault);
      except
        on E: Exception do
          Return.AddPair('ideSeatError', E.Message);
      end;
    finally
      Sb.Free;
      LibDirs.Free;
    end;

    // La glibc del sysroot recien traido: ES el dato con el que se elige.
    Glibc := VersionDeGlibc(SysRoot);
    // sin ficheros traidos no hubo pull: la ficha conserva su fecha, y si
    // dice lo mismo que antes no se reescribe (A4)
    var Pulled := '';
    if TotalFiles = 0 then
    begin
      var Previa := FichaDeSysroot(SysRoot);
      if Assigned(Previa) then
        try
          Pulled := CampoDeTexto(Previa, 'pulled'); // un "pulled": {} lanzaba (C6)
        finally
          Previa.Free;
        end;
    end;
    var MotivoFicha: string;
    var CopiaFicha := EscribirFicha(SysRoot, SdkName, Etiqueta, Glibc, GccVer, ProfName, Pulled, MotivoFicha);
    if CopiaFicha <> '' then
      Return.AddPair('previousSdkRecordCopy', CopiaFicha);
    if MotivoFicha <> '' then
      Return.AddPair('recordNotWritten', MsgFmt(SN_PASERVER_SDK_FICHA_NO_ESCRITA_FMT, [MotivoFicha]));

    Return.AddPair('sdk', NombreDeSdk(SdkName));
    Return.AddPair('sdkFile', SdkFile);
    Return.AddPair('sysroot', SysRoot);
    if Etiqueta <> '' then
      Return.AddPair('distro', Etiqueta);
    if Glibc <> '' then
      Return.AddPair('glibc', Glibc);
    if GccVer <> '' then
      Return.AddPair('gccVersion', GccVer);
    Return.AddPair('totalFiles', TJSONNumber.Create(TotalFiles));
    Return.AddPair('totalBytes', TJSONNumber.Create(TotalBytes));
    // Pocos ficheros (o ninguno) en una segunda pasada NO es un SDK vacio:
    // a un agente de campo se lo parecio (2026-08-21).
    Return.AddPair('incremental',
      MsgText(SN_PAS_TOTALFILES_TOTALBYTES_COUNT));
    Return.AddPair('note', MsgText(SN_PASERVER_SDK_OK));
    if Glibc <> '' then
      Return.AddPair('genericNote', MsgFmt(SN_PASERVER_SDK_GENERIC_FMT, [Glibc]));
    // Una carpeta con dos distros dentro solo puede venir de antes de este
    // cambio: se dice, porque el linker las mezcla sin avisar.
    if SysrootMezclado(SysRoot) then
      Return.AddPair('warning', MsgFmt(SN_PASERVER_SDK_MEZCLA_FMT, [SysRoot]));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ Repara la lista del IDE: por cada .profile en disco que no tenga su
  asiento en RemoteProfiles, lo crea leyendo el propio fichero. Nacio el
  19-sep-2026, cuando se vio que un perfil creado por las tools podia estar
  perfectamente en disco -y compilar y desplegar con el- y no aparecer en el
  Connection Profile Manager porque le faltaba el asiento. No toca los que ya
  lo tienen: no es una migracion, es un remiendo idempotente. }
function ReseatProfiles: string;
var
  Info: TRadStudioInfo;
  Nombre, Plat, Host, Pwd: string;
  Puerto: Integer;
  Fallo: string;
  Campos: TCamposDePerfil;
  YaEstaba: Boolean;
  Return: TJSONObject;
  Sembrados, Intactos: TJSONArray;
  Saltados: TArray<string>;
begin
  Saltados := nil;
  Return := TJSONObject.Create;
  Sembrados := TJSONArray.Create;
  Intactos := TJSONArray.Create;
  Return.AddPair('seated', Sembrados);
  Return.AddPair('alreadyThere', Intactos);
  try
    // los perfiles del Delphi de ESTE servidor (5-oct-2026), por EL lector de
    // la lista (Lsp.Discovery.PerfilesDelIde)
    Info := DiscoverRadStudio;
    if Info.Found then
    begin
      // si ya tiene asiento lo contesta EL REGISTRO, por su lector
      // (IdeExisteSubclave; era un KeyExists a mano, V83 de la 1.23.1): buscar
      // el nombre en la lista con MatchText lo juzgaba el idioma del usuario
      // (V101 de la 1.23.1)
      for Nombre in PerfilesDelIde(Info.Version) do
      begin
        YaEstaba := IdeExisteSubclave(Info.Version, ClaveDePerfil(Nombre));
        if YaEstaba then
        begin
          Intactos.Add(Nombre);
          Continue;
        end;
        // EL lector de un perfil listado (B12 de la 1.28: se leia a mano); el
        // que no se lee tambien se dice (se saltaba callado; quinta ronda de
        // Fable), y el que se fue entre la lista y la lectura, igual
        case LeeCamposDePerfil(Info.Version, Nombre, Campos, Fallo) of
          lpIlegible:
            begin
              Saltados := Saltados + [MsgFmt(SF_PAS_RESEAT_ILEGIBLE_FMT, [Nombre, Fallo])];
              Continue;
            end;
          lpNoListado:
            begin
              Saltados := Saltados + [MsgFmt(SF_PAS_RESEAT_ILEGIBLE_FMT,
                [Nombre, MsgFmt(SR_PASERVER_NO_PROFILE_FMT, [Nombre])])];
              Continue;
            end;
        end;
        // sin plataforma o sin host no se siembra, y se dice: el asiento diria
        // lo que el .profile no dice. Sin plataforma era Linux64 inventado,
        // cuando remove-sdk ya cierra con una que no se lee (C5; R5 del censo
        // de Fable), y sin host se saltaba callado
        Plat := Campos.Plataforma;
        Host := Campos.Host;
        if (Plat = '') or (Host = '') then
        begin
          Saltados := Saltados + [MsgFmt(SF_PAS_RESEAT_INCOMPLETO_FMT,
            [Nombre, IfThen(Plat = '', 'platform', 'host')])];
          Continue;
        end;
        Puerto := PuertoDelPerfil(Campos);
        Pwd := Campos.Password; { ya viene cifrada: se copia tal cual }
        // un asiento que no se pudo escribir se dice con lo demas que no se
        // sembro (la puerta del registro lanza: V10)
        try
          RegistrarPerfilEnIde(Info.Version, Nombre, Plat, Host, Puerto, Pwd);
        except
          on E: Exception do
          begin
            Saltados := Saltados + [E.Message];
            Continue;
          end;
        end;
        Sembrados.Add(Nombre);
      end;
    end;
    // como reseat-sdk: lo que no se sembro, una linea por perfil
    if Length(Saltados) > 0 then
      Return.AddPair('skipped', string.Join(#10, Saltados));
    Return.AddPair('note', MsgText(SN_PAS_ASIENTO_IDE_LEE_LISTA));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ Vuelve a escribir el ASIENTO del IDE de un SDK que ya esta en disco, sin
  tocar la red ni el target. Es el gemelo de command=reseat para perfiles, y
  nace del mismo sitio: el asiento vive en el registro, asi que lo escribe con
  buen resultado el servidor que arranca el OPERADOR - si lo escribio otro
  proceso, el IDE no lo ve. Asi repararlo no cuesta volver a bajarse el
  sysroot entero. }
function ReseatSdk(const Params: TDelphiPAServerParams): string;
var
  Info: TRadStudioInfo;
  Nombre, Fichero, Xml, Raiz: string;
  Return: TJSONObject;
  Hechos: TJSONArray;
  Ficheros, Saltados, CopiasHechas: TArray<string>;
begin
  Saltados := nil;
  CopiasHechas := nil;
  Info := DiscoverRadStudio;
  if not Info.Found then
    Exit(MsgText(SR_SIN_RAD_STUDIO));
  // el SDK lo nombra "sdk", como dice su descripcion: "name" valia de
  // reserva y, llamado "profile" (1.17.0), nombraria un SDK con un perfil
  if Params.Sdk.Trim <> '' then
  begin
    // el que YA existe, elegido de la lista (SdkExistente), nunca deformado
    Nombre := SdkExistente(Info.Version, Params.Sdk);
    if Nombre = '' then
      Exit(MsgFmt(SR_PASERVER_SDK_NOFILE_FMT, [Params.Sdk.Trim]));
    Ficheros := [RutaDeSdk(Info.Version, Nombre)];
  end
  else
    // sin nombre: todos los que haya, que es lo que hace falta despues de un
    // despliegue ("registra lo que tengas")
    Ficheros := SdksDelIde(Info.Version); // EL lector de la lista

  Return := TJSONObject.Create;
  Hechos := TJSONArray.Create;
  Return.AddPair('seated', Hechos);
  try
    for Fichero in Ficheros do
    begin
      if not TFile.Exists(Fichero) then
      begin
        Return.AddPair('error', MsgFmt(SR_PASERVER_SDK_NOFILE_FMT,
          [TPath.GetFileName(Fichero)]));
        Continue;
      end;
      Xml := '';
      try
        Xml := LeeTexto(Fichero, [ltIde]);
      except
        Continue;
      end;
      // solo los de PAServer: los de Android los pone GetIt y no son cosa
      // nuestra
      if not SameText(CamposDePerfil(Xml).Plataforma, PLATAFORMA_DE_GETSDK) then
        Continue;
      // los .sdk que escribe el IDE usan su macro; aqui se sabe a que apunta
      Raiz := SysrootDeSdk(Info.Version, Xml);
      if Raiz = '' then
        Continue;
      if Raiz.Contains('$(') or not TDirectory.Exists(Raiz) then
        Continue;
      // solo lo que vive bajo la carpeta de SDKs del IDE: un .sdk que apunte
      // a cualquier otra carpeta la convertia en un lugar del IDE (escribible
      // por sus escritores) con solo registrarla (B de la 1.18.4)
      // por EL comparador de "esta en ese sitio" (EnLugar: resuelve ..\ y
      // alias 8.3); un StartsText de texto dejaba pasar <SDKs>\..\victima
      // (revisor C de la 1.19.0)
      if not EnLugar(Raiz, IdeSdksDir(Info.Version)) then
      begin
        Saltados := Saltados + [MsgFmt(SN_PASERVER_SDK_RESEAT_FUERA_FMT,
          [TPath.GetFileName(Fichero), Raiz])];
        Continue;
      end;
      // y solo los que trajo get-sdk (EL juez, su ficha): el asiento de un
      // SDK del IDE es del SDK Manager y se reescribia con lo nuestro (V10)
      var Distro: string;
      if not SysrootDeGetSdk(Raiz, Distro) then
      begin
        Saltados := Saltados + [MsgFmt(SN_PASERVER_SDK_RESEAT_AJENO_FMT,
          [TPath.GetFileName(Fichero)])];
        Continue;
      end;
      // por la puerta del registro: lo que pisa se exporta antes, y lo que no
      // pudo se dice con lo demas que no se asento
      try
        var CopiaAsiento, CopiaDefault: string;
        if RegistrarSdkEnIde(Info.Version, Info.RootDir, Raiz,
             NombreSinSdk(TPath.GetFileName(Fichero)), False, CopiaAsiento, CopiaDefault) then
          Hechos.Add(NombreSinSdk(TPath.GetFileName(Fichero)));
        if CopiaAsiento <> '' then
          CopiasHechas := CopiasHechas + [CopiaAsiento];
      except
        on E: Exception do
          Saltados := Saltados + [E.Message];
      end;
    end;
    if Length(Saltados) > 0 then
      Return.AddPair('skipped', string.Join(#10, Saltados));
    if Length(CopiasHechas) > 0 then
    begin
      var Lista := TJSONArray.Create;
      Return.AddPair('previousIdeSeatCopies', Lista);
      for var Cp in CopiasHechas do
        Lista.Add(Cp);
    end;
    Return.AddPair('note', MsgText(SN_PASERVER_SDK_RESEAT));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ Quita un SDK de en medio: su fichero <nombre>.sdk y su asiento en el SDK
  Manager del IDE, igual que remove-profile hace con un perfil. El SYSROOT (que
  son gigas) NO se borra aqui: se dice donde esta y lo borra quien quiera, que
  una tool que se lleva 11 GB por delante sin preguntar no deberia existir. }
function RemoveSdk(const Params: TDelphiPAServerParams): string;
var
  Info: TRadStudioInfo;
  Nombre, Fichero, Xml, Raiz, CopiaSdk: string;
  Return: TJSONObject;
begin
  // el SDK lo nombra "sdk" (ver reseat-sdk)
  if Params.Sdk.Trim = '' then
    Exit(MsgText(SR_PASERVER_NEED_SDK));
  Info := DiscoverRadStudio;
  if not Info.Found then
    Exit(MsgText(SR_SIN_RAD_STUDIO));
  // el que YA existe, elegido de las listas de profiles (SdkExistente): se
  // deformaba con el formador de un nombre nuevo y no se encontraba nunca uno
  // con punto o guion bajo; el eco, el nombre tal como lo escribio el agente
  Nombre := SdkExistente(Info.Version, Params.Sdk);
  if Nombre = '' then
    Exit(MsgFmt(SR_PASERVER_SDK_NOFILE_FMT, [Params.Sdk.Trim]));
  Fichero := RutaDeSdk(Info.Version, Nombre);
  // El fichero puede no estar y el ASIENTO seguir ahi - pasa en cuanto alguien
  // borra el .sdk a mano, y entonces el IDE sigue ofreciendo un SDK que ya no
  // existe. Esta tool es la escoba: si no hay nada que limpiar, NI fichero ni
  // asiento, entonces si se protesta.
  Raiz := '';
  CopiaSdk := '';
  // Solo los de PAServer (Linux64), como reseat-sdk: por el fichero si lo hay
  // y, si no, por su asiento. Quitaba el asiento de CUALQUIER SDK por su
  // nombre, los de Android de GetIt incluidos (B de la 1.18.4, por lectura:
  // no se mide destruyendo el SDK real del operador)
  var Plat := '';
  var HayFichero := TFile.Exists(Fichero);
  if HayFichero then
    try
      Xml := LeeTexto(Fichero, [ltIde]);
      Plat := CamposDePerfil(Xml).Plataforma;
      // EL lector del sysroot (SysrootDeSdk, con la macro del IDE resuelta):
      // el crudo dejaba '$(BDSPLATFORMSDKSDIR)\...' como carpeta que queda
      // (M9 de los revisores de cierre)
      Raiz := SysrootDeSdk(Info.Version, Xml);
    except
      Raiz := '';
    end
  else if not AsientoDeSdkExiste(Info.Version, Nombre) then
    Exit(MsgFmt(SR_PASERVER_SDK_NOFILE_FMT, [Nombre]))
  else
    Plat := PlataformaDelAsiento(Info.Version, Nombre);
  // una plataforma que no se lee CIERRA, la del fichero y la del asiento (C5
  // del cierre de la 1.19.0; los .sdk y asientos reales si la traen): la del
  // fichero era "hay plataforma y no es Linux64", y un .sdk sin ella se
  // borraba (gemelo de C5, triaje de Hermes del 15-oct-2026)
  if not SameText(Plat, PLATAFORMA_DE_GETSDK) then
    Exit(MsgFmt(SR_PASERVER_SDK_NO_ES_NUESTRO_FMT,
      [NombreDeSdk(Nombre), IfThen(Plat <> '', Plat, 'unknown'), PLATAFORMA_DE_GETSDK]));
  // el asiento PRIMERO, por la puerta del registro: se exporta antes a la
  // casa (se borraba sin copia, V10), y si no se puede, no se toca nada
  var CopiaAsiento := '';
  try
    CopiaAsiento := BorraClaveDelIde(Info.Version, ClaveDeSdkPedido(Nombre));
  except
    on E: Exception do
      Exit(MsgFmt(SR_PAS_NO_PUDE_BORRAR_FMT, [NombreDeSdk(Nombre), E.Message]));
  end;
  // por la puerta, con el IDE como lugar: se copia antes en la casa
  if HayFichero then
    try
      CopiaSdk := BorraFichero(Fichero, ltIde);
    except
      on E: Exception do
        Exit(MsgFmt(SR_PAS_NO_PUDE_BORRAR_FMT, [TPath.GetFileName(Fichero), E.Message]) +
          IfThen(CopiaAsiento <> '', MsgFmt(SN_PAS_COPIA_DEL_ASIENTO_FMT, [CopiaAsiento]), ''));
    end;
  Return := TJSONObject.Create;
  try
    Return.AddPair('removed', NombreDeSdk(Nombre));
    if CopiaSdk <> '' then
      Return.AddPair('removedCopy', CopiaSdk);
    if CopiaAsiento <> '' then
      Return.AddPair('removedSeatCopy', CopiaAsiento);
    if Raiz <> '' then
    begin
      Return.AddPair('sysrootLeftBehind', Raiz);
      Return.AddPair('note', MsgText(SN_PASERVER_SDK_REMOVED));
    end;
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

function TDelphiPAServerTool.ExecuteWithParams(const Params: TDelphiPAServerParams): string;
var
  Cmd: string;
begin
  Cmd := SinMayusculas(Params.Command.Trim);
  // lo que no es del comando se dice (Lsp.Guard.ParametroQueNoVa), como en
  // config, create, edit, textedit, styles, git y changeset; aqui se ignoraba
  // en silencio (decima revision). Solo se nombra el PARAMETRO, nunca su valor
  var Suyos, VaCon: string;
  var Sobra := ParametroQueNoVa(IfThen(Cmd = '', 'platforms', Cmd), [
      'platforms', '', 'packages', '', 'profiles', '', 'reseat', '',
      'add-profile', 'profile host port password platform',
      'remove-profile', 'profile',
      'test-connection', 'profile host port',
      'remote-run', 'profile project exe args timeoutms out',
      'kill', 'profile project job',
      'output', 'profile project job out',
      'jobs', 'profile project',
      'get-sdk', 'profile sdk active',
      'reseat-sdk', 'sdk',
      'remove-sdk', 'sdk'],
    ['profile', Params.Profile, '', 'host', Params.Host, '', 'port', Params.Port, '',
     'password', Params.Password, '', 'platform', Params.Platform, '',
     'project', Params.Project, '', 'exe', Params.Exe, '', 'args', Params.Args, '',
     'job', Params.Job, '', 'sdk', Params.Sdk, '', 'active', Params.Active, '',
     'timeoutms', IfThen(Params.TimeoutMs <> 0, IntToStr(Params.TimeoutMs)), '',
     'out', Params.Out, ''], Suyos, VaCon);
  // "name" (el nombre viejo de profile) lo dice ParametroQueNoVa como lo tecleo
  // el agente y como se leyo (Lsp.AliasDeLaLlamada, S2 de la 1.32): aqui habia
  // una nota a mano solo para reseat-sdk y remove-sdk (1.17.0), y command=profiles
  // name=x decia '"profile" does not go with' (test de Hermes, 5-dic-2026)
  if Sobra <> '' then
    Exit(MsgFmt(SR_PASERVER_NO_VA_CON_COMANDO_FMT, [Sobra, IfThen(Cmd = '', 'platforms', Cmd),
      IfThen(Cmd = '', 'platforms', Cmd), Suyos]) + VaCon);
  if (Cmd = '') or (Cmd = 'platforms') then
    Result := ListPlatforms
  else if Cmd = 'packages' then
    Result := ListPackages
  else if Cmd = 'profiles' then
    Result := ListProfiles
  else if Cmd = 'reseat' then
    Result := ReseatProfiles
  else if Cmd = 'add-profile' then
    Result := AddProfile(Params)
  else if Cmd = 'remove-profile' then
    Result := RemoveProfile(Params)
  else if Cmd = 'test-connection' then
    Result := TestConnection(Params)
  else if Cmd = 'remove-sdk' then
    Result := RemoveSdk(Params)
  else if Cmd = 'reseat-sdk' then
    Result := ReseatSdk(Params)
  else if Cmd = 'get-sdk' then
    Result := GetSdk(Params)
  else if Cmd = 'remote-run' then
    Result := RemoteRunCmd(Params)
  else if Cmd = 'kill' then
    Result := KillCmd(Params)
  else if Cmd = 'output' then
    Result := OutputCmd(Params)
  else if Cmd = 'jobs' then
    Result := JobsCmd(Params)
  else
    Result := MsgText(SR_PASERVER_CMD);
end;

initialization
  TMCPRegistry.RegisterTool('delphi_paserver',
    function: IMCPTool begin Result := TDelphiPAServerTool.Create; end);

end.
