unit Lsp.Settings;

{ EL LECTOR DE LA CONFIGURACION: el settings.ini junto al exe y las
  variables de entorno del lanzamiento local, leidos UNA vez (LoadSecurity),
  y lo que vale para ESTA sesion: el workspace activo con sus raices, sus
  referencias, sus permisos y su vault, las credenciales y el modo de solo
  lectura. Hay UN lector de configuracion: quien necesita una clave la pide
  aqui, por su accesor, y nadie de fuera ve las variables ni la tabla de
  workspaces (que lleva los tokens).

  Sale de Lsp.Guard el 8-oct-2026 (la 1.18.0, la version de la limpieza),
  movido sin cambiar una linea de logica. Debajo tiene Lsp.Rutas y
  Lsp.Casa (la ruta del settings.ini) y Lsp.Codificacion por BomUtf8En
  (el BOM delante de una cabecera de seccion; era Lsp.Patch, un ciclo que
  se fue cuando las codificaciones salieron a su unidad, el mismo dia). La
  jaula pregunta aqui y aqui no se pregunta a la jaula. Lo nuevo de la
  mudanza son cinco lectores de una o
  dos lineas (RaicesDeLosWorkspaces, RaicesDelModoLocal, RemoteProjectsNow,
  ToolsOnly, ToolsProfileNow): lo que las puertas de Guard leian de las
  variables directamente, ahora por su accesor, como AgentConfinementNow. }

interface

{ The configured roots (empty array = unrestricted). }
function WorkspaceRoots: TArray<string>;


{ Carpetas de DENTRO de la jaula que se leen pero no se escriben: el
  ReadOnlyPaths= del workspace activo. Vacio = ninguna, que es el
  comportamiento de siempre. Mismo trato que la zona de biblioteca del IDE:
  las tools de lectura entran, las de escritura no. }
function WorkspaceReadOnlyPaths: TArray<string>;

{ Proyectos de REFERENCIA: el ReadOnlyRoots= del workspace activo (o
  DELPHI_MCP_READONLY_ROOTS en el modo local). Carpetas FUERA de Roots que
  las tools de lectura recorren como si fueran suyas - leer, buscar,
  simbolos, definicion, git de consulta, fetch - y las de escritura no tocan
  jamas: ni edit, ni build (escribe dcu/exe), ni temporales. La idea (David,
  25-sep-2026): un agente trabaja en sus roots y ademas VE otros proyectos
  de la casa para aprender como se hacen las cosas. Separado de Roots a
  proposito, y MANDA sobre Roots: una carpeta en los dos sitios, o una raiz
  dentro de una referencia, es de solo lectura ('lo que tienes mas claro es
  lo que quieres readonly'). }
function WorkspaceReadOnlyRoots: TArray<string>;

{ Bearer authorization - the ONE place that knows every credential: the
  per-workspace tokens from
  [Workspace.<name>] sections (Token= read-write inside its Roots,
  ReadOnlyToken= read-only inside its Roots). True = allowed; AReadOnly and
  AWorkspaceIx (-1 = every root, the operator) describe the scope the request
  gets. A workspace whose Roots failed to parse admits NOBODY (fail closed).
  Workspaces may OVERLAP - one can hold a whole tree and another a subfolder
  of it: each token's jail is the union of ITS OWN roots and nothing is ever
  subtracted for belonging to another workspace too. }
function AuthorizeBearer(const AAuth: string; out AReadOnly: Boolean;
  out AWorkspaceIx: Integer): Boolean;

{ El workspace CERRADO (sin jaula valida: una proteccion que no se cargo, o
  sin raices) cuyo token - de escritura o de lectura - es el de AAuth; '' si
  ninguno. AuthorizeBearer lo niega como a un token que no existe, y el 401
  decia "token invalido" de uno bueno: quien contesta la negativa pregunta
  aqui y dice la verdad (J9 del revisor de cierre de la 1.18.2, medido). }
function WorkspaceCerradoDeToken(const AAuth: string): string;

{ Scopes THIS worker thread to a workspace (-1 = none: operator/stdio).
  Worker threads are reused, so the host calls this on EVERY request. }
procedure SetRequestWorkspace(AIx: Integer);

{ The active workspace's name ('' = none) - for delphi_workspace and logs. }
function CurrentWorkspaceName: string;
{ La ruta del settings.ini: UN nombrador (estaba compuesta a mano en tres
  sitios de esta unidad, 24-sep-2026). Lo lee LoadSecurity al arrancar y lo
  mira delphi_workspace para avisar de que el fichero cambio despues. }
function SettingsIniPath: string;

const
  { lo que vale [Log] sin LinesPerFile ni MaxFiles, UNA vez: el lector del
    settings.ini y el registro antes de leerlo (estaban en los dos; WHEN SEEN
    de F1 de la 1.29) }
  LOG_LINEAS_POR_DEFECTO = 2000;
  LOG_BLOQUES_POR_DEFECTO = 10;

{ [Log] LinesPerFile / MaxFiles tal cual los trae el settings.ini (los de
  arriba si no estan), leidos por el lector central, LoadSecurity. Los usa
  Lsp.LogSink; hasta el 26-sep los leia la bandeja con su propio TIniFile. }
procedure LogIniSettings(out ALinesPerFile, AMaxFiles: Integer);

{ True when any [Workspace.*] token is configured (counts as a credential
  for the fail-safe bind decision). }
function WorkspaceTokensConfigured: Boolean;

{ Startup lines about the workspace config: which workspaces loaded (the
  workspaces listed by name over the global
  roots - one mechanism, two spellings) plus a warning per misconfiguration
  (misspelled section, tokenless workspace, unparseable roots). Empty when
  there is nothing to say. }
function WorkspaceStartupNotes: TArray<string>;

{ Las raices y referencias DECLARADAS: las del entorno y las de cada workspace
  que no esta cerrado, en ese orden; con AConVaults, tambien sus vaults. Las
  recorren las letras de red al cargar y las notas de arranque (la lista
  estaba montada a mano dentro de LoadSecurity). Despues de LoadSecurity. }
function SitiosDeclarados(AConVaults: Boolean): TArray<string>;

{ One-line human summary of the WRITE jail for the startup log (the single
  source of how the jail is described). AWarning is set when the state
  deserves a warning level: no jail at all (unrestricted) or fail-closed
  (Roots= had text but resolved to nothing). Paths are shown REAL here - the
  log goes to the operator's own stderr on the server, not to a client. }
function WorkspaceJailSummary(out AWarning: Boolean): string;
{ Por que ESTA llamada no admite nada, '' si no esta cerrada: el modo local
  (un proceso sin workspace activo) cerrado al cargar - una proteccion del
  entorno que no se cargo, o el token de un workspace cerrado. UN lector: la
  jaula, el resumen del arranque y delphi_workspace. }
function ModoLocalCerrado: string;
{ ...y su negativa (GUARD-030), '' si no esta cerrada: LA frase de quien
  niega por el cierre - la jaula, la pasada de los UNC y lo que recorre las
  raices sin pasar por una ruta (delphi_projects sin root). }
function NegativaDeCierre: string;

{ Credentials (env var first, then settings.ini [Workspace] next to the exe). }
function AuthToken: string;         // DELPHI_MCP_TOKEN         / AuthToken
function ReadOnlyToken: string;     // DELPHI_MCP_READONLY_TOKEN / ReadOnlyToken
function BindIP: string;            // DELPHI_MCP_BIND_IP        / [Server] BindIP ('' = all)

{ Lo que el transporte HTTP lee del settings.ini - [Server] Port, Host y
  Endpoint, [CORS] Enabled y AllowedOrigins, [SSL] Enabled, CertFile, KeyFile
  y RootCertFile -, leido por LoadSecurity con todo lo demas, con TIniFile y
  los valores de fabrica del transporte si falta. Hasta la 1.23 lo leia
  MCPServer.Settings (vendor) abriendo el fichero por su cuenta: el ultimo
  lector suelto del ini (V47: test_paisaje no miraba vendor). Lo usa
  TMcpHost.CreateHttpServer. }
type
  TTransporteDelIni = record
    Port: Integer;
    Host, Endpoint: string;
    CorsEnabled: Boolean;
    CorsAllowedOrigins: string;
    SslEnabled: Boolean;
    SslCertFile, SslKeyFile, SslRootCertFile: string;
  end;
function TransporteDelIni: TTransporteDelIni;

{ La version de RAD Studio de ESTE servidor: [Server] DelphiVersion=37.0 de
  su settings.ini, y de nada mas (David, 5-oct-2026: "o hay version en el
  ini o cogemos la mas nueva instalada, punto"). '' = la mas nueva con
  DelphiLSP, que el servidor escribe al arrancar (FijaDelphiVersionEnElIni).
  Un servidor es UN Delphi: hasta entonces la fijaba cada workspace y un
  mismo proceso mantenia motores y rutas de varias versiones; para otra
  version, otro servidor en su propia carpeta con su puerto. Quien la
  aplica es DiscoverRadStudio (Lsp.Discovery), el unico sitio que elige
  instalacion. Normalizada aqui, una vez: '37', '37,0' (la coma decimal de
  un teclado espanol) y '37.00' son '37.0', como la escribe el registro; lo
  demas pasa tal cual y no arranca diciendo por que (1.15.0). }
function ServerDelphiVersion: string;

{ Escribe [Server] DelphiVersion=AVersion en el settings.ini del servidor y
  desde ahi manda la clave: el primer arranque sin ella guarda el Delphi que
  eligio, y no cambia solo el dia que se instale otro (David, 5-oct-2026).
  Sin settings.ini (el modo local de lanzamiento) no crea uno: False y
  AError vacio. Si no puede: False y el motivo en AError. }
function FijaDelphiVersionEnElIni(const AVersion: string; out AError: string): Boolean;

{ El update de su Delphi que DECLARA el operador: [Server] DelphiUpdate=13.2
  de su settings.ini (13.1, 13.2, manana 14.1). Hoy no decide nada: 13.1 y
  13.2 son la misma 37.0 y el servidor funciona igual con las dos (David,
  5-oct-2026). Es la prevision para las excepciones que traiga un update
  concreto, que se colgaran de aqui. Se declara, no se deduce: el texto que
  apunta el instalador (TRadStudioInfo.InstalledUpdate) es solo una pista
  para el operador. '' = sin declarar, o declarado con otra forma que
  numero.numero (el log lo avisa y se ignora). }
function ServerDelphiUpdate: string;

{ El settings.ini del disco es mas nuevo que el que tiene cargado este
  proceso: se lee una vez al arrancar y no se recarga en caliente (David,
  24-sep-2026), asi que lo tocado despues no esta cargado. AFecha = la del
  fichero. Lo que escribe el propio servidor (FijaDelphiVersionEnElIni) SI
  esta cargado y no cuenta: comparar con la hora de arranque lo daba por
  editado en el primer arranque de cada servidor (medido en produccion, 5-oct-2026). }
function SettingsIniMasNuevoQueElCargado(out AFecha: TDateTime): Boolean;

{ Un settings.ini con el BOM de UTF-8 delante de una cabecera de seccion NO
  arranca (6-oct-2026). Lo lee la API de los ini de Windows - aqui (TIniFile),
  el Port del transporte tambien desde la 1.23 -, y esa API toma el BOM por texto
  de esa linea: no ve la cabecera y pierde la seccion entera. Medido con un
  [Server] primero: su Port y su BindIP no se leian (el servidor en el 3000
  y en TODAS las interfaces) y DelphiVersion se escribia en un [Server]
  nuevo al final. Con un comentario delante el BOM se queda en el comentario
  y todo se lee: eso pasa. Lo decide LoadSecurity, el lector, antes de leer
  nada (y entonces no lee); esto lo lanza, y lo llama TMcpHost.Wire lo
  primero. Leerlo de otra manera seria un segundo lector. Lo mismo uno en
  UTF-16 big endian (FE FF): esa API
  no lo lee y no veia ninguna seccion (9.2 de la 1.18.0). }
procedure ExigeSettingsIniLegible;

{ Por que el settings.ini que esta no se pudo leer ('' si se leyo, o si no
  hay): abierto en exclusiva por otro proceso, sin permiso de lectura para
  la cuenta del servidor. Entonces no se lee nada de el - sin workspaces no
  entra nadie, y [Server] queda en sus valores por defecto -, y lo dicen las
  notas de arranque (Lsp.Host) y delphi_workspace: cerrado y nunca callado
  (David, 9-oct-2026). Se leia callado con lo que diera la API de los ini. }
function IniSinLeer: string;

{ The knowledge-vault root (Obsidian notes). Empty when unset.
  Env DELPHI_MCP_VAULT_PATH (solo el workspace por defecto), si no el
  VaultPath= del workspace activo. Canonicalized, no trailing delimiter. The vault_read/vault_search tools register only when
  VaultConfigured is true. }
function VaultPath: string;         // DELPHI_MCP_VAULT_PATH / VaultPath= del workspace
function VaultConfigured: Boolean;  // VaultPath set AND the directory exists
{ LA pregunta de quien va a USAR el vault (sus tools, prompts/get): '' si se
  puede (VaultConfigured); si no, por que: el workspace no lo declara
  (VAULT-035) o lo declara y su carpeta no se alcanza (VAULT-043). Las tres
  tools decian "no declara vault" de uno declarado en una unidad caida (A4 de
  cierre-final-1-29-1, 10-nov-2026). Lo que solo ANUNCIA (tools/list,
  prompts/list) mira lo declarado, VaultPath: preguntar por la carpeta de un
  servidor que no contesta tarda 21 s (medido ese dia). }
function VaultNoDisponible: string;

{ Whether the vault WRITE tools (vault_append/create/patch) are enabled:
  el vault del workspace activo esta configurado Y su VaultReadOnly= es 0
  (defecto 1 = solo lectura).
  Even when writable, the write tools are refused for a read-only credential
  at the gate (they are in the mutating list). }
function VaultWritable: Boolean;    // VaultConfigured AND VaultReadOnly=0 del workspace

{ Whether delphi_build may run a project's OWN build scripts: a custom <Target>,
  a post-build step, Authenticode signing via <Exec>. Its own opt-in, for a
  TRUSTED project that signs or copies at build time; nothing else runs here.
  Untrusted uploads with no opt-in still hit the hazard scanner. Opt in with
  DELPHI_MCP_ALLOW_BUILD_SCRIPTS=1 or AllowBuildScripts=1 en el workspace. }
function AllowBuildScripts: Boolean; // DELPHI_MCP_ALLOW_BUILD_SCRIPTS / AllowBuildScripts=1

{ Whether delphi_paserver may EXECUTE the deployed program on a PAServer
  target (command=remote-run). OFF by design. Since 2026-09-23 it is the ONLY
  way this product executes a program (delphi_run, execution on the server
  itself, was retired: one door instead of two), and the operator of this
  server is not necessarily the owner of that machine. Two locks in series, on
  purpose: this switch (server side) and the runner someone has to launch on
  the target. Opt in with DELPHI_MCP_ALLOW_REMOTE_RUN=1 or
  AllowRemoteRun=1. install-runner does NOT need it: copying the script
  executes nothing. }
function AllowRemoteRun: Boolean;   // DELPHI_MCP_ALLOW_REMOTE_RUN / AllowRemoteRun=1

{ Whether delphi_test may RUN a test project's binary on this server. OFF by
  default, and the ONE thing that ever runs on this machine (delphi_run,
  arbitrary binaries, was retired 2026-09-23: one door): the binary comes
  from a project of the jail, is built here, and runs on a copy of its
  output folder in a Windows container of its own (Lsp.Sandbox) with a
  timeout. Opt in with
  DELPHI_MCP_ALLOW_TESTS=1 or AllowTests=1 en el workspace. }
function AllowTests: Boolean;      // DELPHI_MCP_ALLOW_TESTS / AllowTests=1

function SessionTimeoutMinutes: Double;                         // 0 = nunca caduca
{ [Server] EngineIdleMinutes en settings.ini o DELPHI_MCP_ENGINE_IDLE_MINUTES
  en el entorno (que gana): los minutos sin uso tras los que el servidor para
  un motor LSP y cierra un documento abierto en el (Lsp.Session). 30 por
  defecto; 0 = los motores no se paran por falta de uso. Decimales admitidos,
  como en la de arriba. Fontaneria, no permiso: por eso vive en [Server]. }
function EngineIdleMinutes: Double;
{ [Server] MaxEngines en settings.ini o DELPHI_MCP_MAX_ENGINES en el entorno
  (que gana): cuantos motores LSP vivos admite el servidor a la vez; el que
  pasa del tope para al menos usado de los que no estan trabajando (LRU,
  Lsp.Session). 0 (el defecto) = sin tope: los para solo el barrendero de
  EngineIdleMinutes. Fontaneria, como la de arriba. }
function MaxEngines: Integer;
{ [Server] ProgressSeconds en settings.ini o DELPHI_MCP_PROGRESS_SECONDS en el
  entorno (que gana): cada cuantos segundos una llamada que sigue en marcha
  manda un notifications/progress a un cliente que lo pidio (progressToken),
  Lsp.Progreso. 15 por defecto; 0 = ninguno. Medido el 9-nov-2026 (P1 de la
  1.29.1): Claude Code abandona una llamada tras 300 s sin noticias y opencode
  tras 60, y el progreso les reinicia la cuenta. Decimales admitidos, como en
  las de arriba. Fontaneria. }
function ProgressSeconds: Double;
{ [Server] TaskSeconds en settings.ini o DELPHI_MCP_TASK_SECONDS en el entorno
  (que gana): a los cuantos segundos una llamada que sigue en marcha se contesta
  con una tarea, a quien ofrece las tareas del protocolo 2026-07-28 (Lsp.Tareas,
  M1 de la 1.39). 20 por defecto (David, 26-dic-2026); 0 = nunca. Fontaneria. }
function TaskSeconds: Double;
{ Host names git may talk to when an agent writes an explicit URL, comma
  separated; '' (the default) means none - see GitRemoteDenied. }
function GitRemoteHosts: string;   // DELPHI_MCP_GIT_REMOTES / GitRemotes=

{ Host names delphi_paserver may DIAL when the caller names one by hand
  (test-connection host=...) O cuando un comando marca por perfil, comma
  separated. Tener un perfil en el IDE NO da permiso: cuenta SOLO la lista
  del workspace activo (v0.98; medido que el perfil ajeno marcaba igual). }
function RemoteProbeHosts: string; // DELPHI_MCP_REMOTE_HOSTS / RemoteHosts=

{ LA lectura de una lista del operador (del settings.ini o del entorno): sus
  entradas separadas por ';' - y por ',' con AConComa, en una lista de
  NOMBRES (hosts, dispositivos, carpetas compartidas, tools); nunca en una de
  rutas (Roots, ReadOnlyPaths, ReadOnlyRoots, RemoteRunProjects), que pueden
  llevarla -, sin blancos ni comillas alrededor y sin entradas vacias. Eran
  cinco troceados: dos listas cortaban por coma y dos no, y el Only= de
  [Tools], SharedFolders y el AdbAllowedDevices del ini no recortaban: 'a, b'
  dejaba ' b', que no casaba nunca, y lo declarado se negaba en silencio
  (V128 de la 1.23.1, medido). Gramatica nuestra: el formato es del servidor. }
function EntradasDeLista(const ALista: string; AConComa: Boolean): TArray<string>;

{ Si ANombre esta en la lista blanca AEntradas (EntradasDeLista): una entrada
  igual sin mayusculas, o el comodin (EsComodinDeLista). LA pregunta de la
  puerta de git (GitRemoteDenied), la del sondeo (ProbeHostDenied) y la de
  los dispositivos de adb, que escribian cada una su bucle. }
function NombreEnLaLista(const ANombre: string; const AEntradas: TArray<string>): Boolean;

{ LA entrada comodin de una lista blanca del operador: '*' (y las que cada
  lista ya admitia: 'all' en RemoteRunProjects, '0.0.0.0' en RemoteHosts) =
  cualquiera. UNA regla para las cuatro listas (RemoteHosts,
  RemoteRunProjects, GitRemotes, AdbAllowedDevices): dos lo admitian, cada
  una el suyo, y dos no - GitRemotes=* lo negaba todo (censo de Fable, R18;
  David, 23-oct-2026: "comodin para todas"). Declararlo sigue siendo decision
  del operador. }
function EsComodinDeLista(const AEntrada: string): Boolean;

{ El paclient que pone la bateria (DELPHI_MCP_PACLIENT, un stub), '' si no
  hay: lo pregunta PaClientPath (Lsp.RemoteRun). Se lee en cada llamada, como
  se leia alli; aqui para que la configuracion siga teniendo UN lector. }
function PaclientDeEntorno: string;

{ '' si este servidor PUEDE abrir una conexion TCP a AHost: SOLO los hosts de
  RemoteProbeHosts del workspace activo (EsComodinDeLista = cualquiera). LA
  puerta de red: test-connection, get-sdk, remote-run Y el deploy por perfil
  (el .profile dice COMO conectar, el workspace dice SI). }
function ProbeHostDenied(const AHost: string): string;

{ Whether the READ-ONLY library zone exists at all. Default True (reading the
  RTL and the installed components is what makes an agent competent here).
  LibraryZone=0 en el workspace lo corta: reads are then confined to the workspace
  roots, exactly like writes. Field 2026-08-24: an agent noted that the zone
  GROWS by itself with every component or SDK installed, so the operator
  deserves a way to say no. }
function LibraryZoneEnabled: Boolean; // DELPHI_MCP_LIBRARY_ZONE=0 / LibraryZone=0

{ Read-only mode. Two independent sources, OR-ed together:
  - process-wide: the whole server runs read-only (--readonly flag);
  - per-request: the HTTP transport marks the current worker thread according
    to which credential the request presented (full token = read-write,
    read-only token / anonymous read-only = read-only). }
procedure SetProcessReadOnly(AValue: Boolean);
{ ...y si el proceso entero esta en solo lectura (--readonly): lo dice el log al
  arrancar, en los tres modos (TMcpHost.LogStartupNotes). }
function ProcessReadOnly: Boolean;
procedure SetRequestReadOnly(AValue: Boolean);

{ Lo que el transporte fijo en ESTE hilo para su peticion, tal cual: el
  workspace (el indice de SetRequestWorkspace, sin el del proceso stdio que
  suma TWorkspaceIx1) y la solo lectura de su credencial. Es la inversa de
  los dos Set: Lsp.Identidad.LlamadaDelHilo la lleva al hilo que hace el
  trabajo de una llamada (Lsp.ConPlazo), que nace sin ella. }
procedure PeticionDelHilo(out AWorkspaceIx: Integer; out ASoloLectura: Boolean);

{ Whether the CURRENT request/process is read-only (for delphi_workspace). }
function IsReadOnlyNow: Boolean;

{ Lo que la jaula (Lsp.Guard), el mapa de los lugares (Lsp.Lugares) y el
  enmascarador (Lsp.Mascara) preguntan a la configuracion, y que hasta la
  1.18.0 era privado de Lsp.Guard. LoadSecurity carga el settings.ini y el
  entorno UNA vez (llamarla otra vez no hace nada); lo demas lleva su nota
  en la implementacion. }
procedure LoadSecurity;
function TWorkspaceIx1: Integer;
function HasActiveWS: Boolean;
function AgentConfinementNow: Boolean;
function SharedFoldersNow: TArray<string>;
function EsSitioConLetra(const AFull: string): Boolean;
function TodosLosVaults: TArray<string>;
{ Si hay ALGUN vault declarado, de cualquier workspace: la pregunta corta de
  quien resolveria una ruta solo para compararla con ellos (Lsp.Guard.EnUnVault,
  que preguntan los recorredores por cada entrada). }
function HayVaults: Boolean;
function VaultModoEscritura: Boolean;
function SitiosQueNoSeTocan: TArray<string>;
function AdbTargetAllowed(const ATarget: string): Boolean;
function DispositivoSinNumeroMdns(const ATarget: string): string;
{ Si esta sesion puede VER (AActua=False: screenshot, status) o ACTUAR en el
  escritorio de la maquina AHost: DesktopAllowedHosts ve y actua, DesktopViewHosts
  solo ve; ausentes = ninguno, y hacen falta ademas de RemoteHosts, que dice a
  donde llega un perfil y no que se puede hacer alli (V90 de la 1.25). }
function DesktopHostAllowed(const AHost: string; AActua: Boolean): Boolean;
{ Si esta sesion tiene ALGUN destino declarado: para delphi_adb, AdbAllowedDevices
  de su workspace (DELPHI_MCP_ADB_DEVICES en el modo local); para delphi_desktop,
  DesktopAllowedHosts o DesktopViewHosts. Sin ninguno, tools/list no la anuncia
  (MotivoToolOculta, B10 de la 1.28): toda llamada se negaria. Por lo DECLARADO,
  sin mirar la red, como el vault. }
function HayDispositivosAdb: Boolean;
function HayHostsDeEscritorio: Boolean;
{ Los proyectos de conexiones que puede usar ESTA sesion: DbAllowedProjects
  (AApi=False, delphi_db) o ApiAllowedProjects (AApi=True, delphi_api) de su
  workspace; DELPHI_MCP_DB_PROJECTS / DELPHI_MCP_API_PROJECTS en el modo local.
  EL lector de las dos claves: el juez de cada tool (NombreEnLaLista, con su
  comodin) y el anuncio de tools/list. }
function ProyectosDeConexionDeLaSesion(AApi: Boolean): TArray<string>;

{ Las raices de ESCRITURA de todos los workspaces declarados, en el orden
  del settings.ini, y las del modo local de lanzamiento: lo que entra en la
  lista de lugares protegidos (y lo que recorria la purga del arranque hasta
  la 1.23, V31), que son de TODO lo declarado y no de la sesion (eso es
  WorkspaceRoots). }
function RaicesDeLosWorkspaces: TArray<string>;
function RaicesDelModoLocal: TArray<string>;
{ Lo que vale para ESTA sesion: los proyectos que remote-run puede ejecutar
  (los RemoteRunProjects= del [Workspace.<nombre>] activo o, sin workspace,
  los de DELPHI_MCP_REMOTE_RUN_PROJECTS del modo local; uno no hereda del
  otro), la lista explicita de tools que se anuncian (DELPHI_MCP_TOOLS_ONLY,
  o si no [Tools] Only=: UNA, de todo el servidor, tambien para las sesiones
  con workspace) y el perfil de tools (el del workspace si declara uno; si
  no, DELPHI_MCP_TOOLS_PROFILE o [Tools] Profile=). }
function RemoteProjectsNow: TArray<string>;
function ToolsOnly: TArray<string>;
function ToolsProfileNow: string;
{ LA gramatica de un si/no (1/0, true/false, yes/no, on/off): False si ATexto
  no es de ella. Del settings.ini y del entorno, y de un parametro de si/no de
  una tool (active de get-sdk tenia la suya: J11 de la 1.28). }
function LeeSiNo(const ATexto: string; out AValor: Boolean): Boolean;
{ Los bytes de un fichero de configuracion del servidor (settings.ini, los de
  conexiones): sin negar nada a otro proceso que lo tenga abierto, y si no se
  puede leer, False y el motivo del sistema. EL lector de esos ficheros:
  el de conexiones tenia el suyo, con TFile.ReadAllBytes (revisor del paisaje
  de la 1.29, CH9). }
function BytesDelIni(const APath: string; out ABytes: TArray<Byte>; out AMotivo: string): Boolean;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IniFiles,
  System.IOUtils,
  System.RegularExpressions,
  MCPServer.Types,      // BearerToken: UN lector de la cabecera Authorization
  Lsp.NetDrives,        // las letras de red de los sitios declarados
  Lsp.Texts,
  Lsp.Codificacion,     // BomUtf8En y KindDeBom: el BOM delante de una seccion, el UTF-16 BE
  Lsp.Rutas,
  Lsp.Casa,             // ServerDir: la casa del settings.ini
  Lsp.Pascal,           // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.Mascara;          // EmpiezaPorUnidadVirtual: la forma que ven los agentes

type
  { A token-scoped sandbox from a [Workspace.<name>] section. }
  TWorkspaceDef = record
    Name, Token, ReadOnlyToken, Profile: string;
    Roots: TArray<string>;
    // Carpetas de DENTRO del root que se leen pero no se escriben. Mismo
    // trato que la zona de biblioteca del IDE, que ya existia con esa
    // semantica pero cableada. Nace el 20-sep-2026: el root de este repo
    // contiene dos clones de referencia con su PROPIO git (gdk-mcp,
    // skybuck-mcp), y estrechar la jaula al repo los metio dentro con
    // permiso de escritura. Como son repos aparte, un descuido ahi ni
    // siquiera aparece en el "git status" del principal. David no quiere
    // sacarlos fuera, y tiene razon: lo relacionado con el proyecto vive en
    // la carpeta del proyecto, que es lo que encuentra quien lo clona. Asi
    // que la proteccion la pone la configuracion, no la memoria del agente.
    ReadOnlyPaths: TArray<string>;
    ReadOnlyRoots: TArray<string>;    // proyectos de referencia: se leen, no se escriben
    Invalid: Boolean; // Roots= had text but nothing parsed: fail closed
    // Capacidades del workspace. Desde el 19-sep-2026 (v0.98) NO se
    // hereda NADA de ningun sitio (decision David, rematando la del
    // 2026-09-11: "cada workspace lleva su par, sus roots Y sus configs").
    // Un workspace con nombre tiene EXACTAMENTE lo que declara: tri-estado
    // ausente (-1) = APAGADO, lista ausente = VACIA = nada permitido. Las
    // G* de este modulo alimentan SOLO el modo local de lanzamiento (el
    // entorno de quien arranca el proceso: baterias, desarrollo); el ini
    // NO tiene seccion generica desde v0.98.
    OvAllowTests, OvAllowRemoteRun, OvAllowBuildScripts,
      OvLibraryZone, OvAgentConfinement: Integer;
    OvSharedSet: Boolean;             // SharedFolders= present in the section
    OvSharedFolders: TArray<string>;
    // A donde puede llegar ESTE workspace: sin declarar = a ninguna parte.
    GitRemotes: string;               // hosts que un git clone/push puede nombrar
    RemoteHosts: string;              // hosts que un dial PAServer puede marcar
    RemoteProjects: TArray<string>;   // proyectos ejecutables en un target
    VaultPath: string;                // vault de conocimiento de ESTE workspace
    OvVaultReadOnly: Integer;         // tri-estado: ausente = solo lectura
    AdbDevices: TArray<string>;       // dispositivos delphi_adb; ausente = ninguno
    DesktopHosts: TArray<string>;     // hosts donde delphi_desktop ve y actua; ausente = ninguno
    DesktopViewHosts: TArray<string>; // hosts donde solo ve; ausente = ninguno
    // los PROYECTOS de connections\databases\db-connections.json (delphi_db)
    // y de connections\apis\api-connections.json (delphi_api) que usa este
    // workspace: un proyecto da todas sus bases o APIs (David, 6-nov-2026:
    // "un proyecto puede tener varias db"); ausente = ninguno
    DbProjects: TArray<string>;
    ApiProjects: TArray<string>;
  end;

var
  // Modo local de lanzamiento (baterias, desarrollo): lo carga LoadSecurity
  // con todo lo demas. Sin banderas perezosas por clave (25-sep-2026).
  GRoots: TArray<string>;
  GRootsInvalid: Boolean = False; // Roots= had text but NO valid root: fail closed
  // El modo local (sin workspace activo) no admite nada, y por que (un
  // SF_CIERRE_* ya formado); '' = abierto. Lo pone el cargador: una
  // proteccion del entorno que no se cargo, o el token de un workspace cerrado.
  GLocalCerrado: string = '';
  GRoPaths: TArray<string>;       // ReadOnlyPaths del modo local
  GRoRoots: TArray<string>;       // ReadOnlyRoots del modo local
  GVaultEnvWritable: Boolean = False; // DELPHI_MCP_VAULT_READONLY=0
  GProcessReadOnly: Boolean = False;
  GSecLoaded: Boolean = False;
  GAuthToken: string;
  GSessionTimeoutMin: Double = -1; // -1 = sin leer todavia
  GIniBindIP: string;              // [Server] BindIP
  GIniTransporte: TTransporteDelIni; // [Server] Port/Host/Endpoint, [CORS], [SSL]
  GIniSessionTimeout: string;      // [Server] SessionTimeoutMinutes, sin parsear
  GIniEngineIdle: string;          // [Server] EngineIdleMinutes, sin parsear
  GEngineIdleMin: Double = -1;     // -1 = sin leer todavia
  GIniMaxEngines: string;          // [Server] MaxEngines, sin parsear
  GMaxEngines: Integer = -1;       // -1 = sin leer todavia
  GIniProgress: string;            // [Server] ProgressSeconds, sin parsear
  GIniTask: string;                // [Server] TaskSeconds, sin parsear
  GProgressSec: Double = -1;       // -1 = sin leer todavia
  GTaskSec: Double = -1;
  GIniLogLines: Integer = LOG_LINEAS_POR_DEFECTO;    // [Log] LinesPerFile
  GIniLogMaxFiles: Integer = LOG_BLOQUES_POR_DEFECTO;   // [Log] MaxFiles

  GReadOnlyToken: string;
  GAllowRemoteRun: Boolean = False; // remote-run is OFF unless opted in
  GLibraryZone: Boolean = True;     // the read-only library zone, on by default
  GDelphiVersion: string = '';      // [Server] DelphiVersion: el Delphi del servidor
  GDelphiUpdate: string = '';       // [Server] DelphiUpdate: el update que declara el operador
  GIniCargadoEn: TDateTime = 0;     // la fecha del settings.ini que tiene cargado este proceso
  GIniIlegible: string = '';        // por que no se lee el settings.ini (un BOM delante de una seccion, UTF-16 BE): no arranca
  GIniSinLeer: string = '';         // por que no se pudo leer el que esta (lo dice el sistema): arranca cerrado y lo dice
  GServerIniDoble: Boolean = False; // [Server] dos veces, o su DelphiVersion: la clave no se escribe
  GWorkspaceConDelphiVersion: string = ''; // un workspace con DelphiVersion= de la 1.13: la clave no se escribe
  GAllowTests: Boolean = False;     // running test suites is opt-in too
  GGitRemotes: string = '';         // hosts an explicit git URL may name
  GRemoteHosts: string = '';        // hosts a raw TCP probe may dial
  GRemoteProjects: TArray<string>;  // los del modo local (DELPHI_MCP_REMOTE_RUN_PROJECTS)
  GAllowBuildScripts: Boolean = False; // build scripts OFF unless explicitly opted in
  GAgentConfinement: Boolean = False; // each agent to its own subfolder: OFF by default
  // [Tools] Profile: which tools appear in tools/list (all stay callable).
  // full (default) | coder (hides the deploy trio) | reader (LSP + reading).
  // GToolsOnly (Only=) is an explicit allowlist that overrides the profile.
  GToolsProfile: string = 'full';
  GToolsOnly: TArray<string>;
  GSharedFolders: TArray<string>;     // subfolders any agent may write (opt-in)
  GWorkspaces: TArray<TWorkspaceDef>; // [Workspace.*]: token -> its own jail
  GWorkspaceNotes: TArray<string>;    // startup findings about that config
  GAdbDevices: TArray<string>;      // DELPHI_MCP_ADB_DEVICES (lanzamiento local)
  GDesktopHosts: TArray<string>;    // DELPHI_MCP_DESKTOP_HOSTS (lanzamiento local)
  GDesktopViewHosts: TArray<string>; // DELPHI_MCP_DESKTOP_VIEW_HOSTS (lanzamiento local)
  GDbProjects: TArray<string>;      // DELPHI_MCP_DB_PROJECTS (lanzamiento local)
  GApiProjects: TArray<string>;     // DELPHI_MCP_API_PROJECTS (lanzamiento local)
  GVaultPath: string = '';          // DELPHI_MCP_VAULT_PATH (lanzamiento local)

threadvar
  GRequestReadOnly: Boolean;
  TRequestWorkspaceIx1: Integer; // workspace de la peticion HTTP (lo pone el transporte)
var
  GStdioIx1: Integer = 0; // workspace abierto por DELPHI_MCP_TOKEN (proceso stdio)
  GStdioSoloLectura: Boolean = False; // ...y lo abrio su token de LECTURA

{ El workspace activo de ESTA llamada, indice+1; 0 = ninguno. El transporte
  HTTP lo fija por peticion; en un proceso local (stdio) vale el que abrio
  el token del entorno al cargar la seguridad - asi el cliente local tambien
  entra "con su token" cuando lo tiene, y sin token se queda en el modo
  local de lanzamiento que definan las variables de entorno. }
function TWorkspaceIx1: Integer;
begin
  Result := TRequestWorkspaceIx1;
  if Result = 0 then
    Result := GStdioIx1;
end;

{ EL resolvedor del workspace activo: la UNICA forma de preguntar "que vale
  para esta sesion". Antes cada accesor repetia el par "si hay workspace
  activo, su campo; si no, el global" (18 copias medidas el 25-sep-2026):
  una clave nueva obligaba a escribir las dos mitades a mano, y olvidar la
  del workspace hacia caer la clave al global SIN RUIDO - un token con un
  permiso que otro operador declaro para otro token. La regla de v0.98 ("un
  workspace tiene exactamente lo que declara") la cumplian 18 copias; ahora
  la cumple este par. David: "si una aplicacion repite mucho una accion hay
  que centralizarla con parametros, por salud del codigo". }
function HasActiveWS: Boolean;
begin
  Result := (TWorkspaceIx1 > 0) and (TWorkspaceIx1 <= Length(GWorkspaces));
end;

function ActiveWS: TWorkspaceDef;
begin
  Result := GWorkspaces[TWorkspaceIx1 - 1];
end;

function ModoLocalCerrado: string;
begin
  // un workspace con su token tiene su propia jaula y no lee nada del
  // entorno: el cierre del modo local no le toca
  if HasActiveWS then
    Result := ''
  else
    Result := GLocalCerrado;
end;

function NegativaDeCierre: string;
begin
  // unas Roots del entorno con texto y nada cargado cierran desde siempre
  // (GRootsInvalid), con su negativa: es el mismo estado, y va por aqui
  // para que tambien se diga ANTES de mirar nada en el disco (su comprobacion
  // iba detras de la del vault, y la pasada de los UNC la dejaba pasar).
  // Como el otro cierre, es del modo LOCAL: a quien entra con el token de
  // un workspace - su jaula es la suya, no lee las raices del entorno - no
  // le toca. Se le negaba todo (medido: con unas DELPHI_MCP_ROOTS en ruta
  // de red, que hasta la 1.8.2 cargaban, un workspace abierto contestaba
  // WS-004 a cada llamada, por stdio y por HTTP)
  if GRootsInvalid and not HasActiveWS then
    Exit(MsgText(SR_ROOTS_INVALID));
  Result := ModoLocalCerrado;
  if Result <> '' then
    Result := MsgFmt(SR_LOCAL_CERRADO_FMT, [Result]);
end;

function VaultNormalizado(const ACrudo: string): string; forward;

{ Un sitio se declara con su LETRA (David, 1-oct-2026): X:\... y nada mas.
  Una entrada de Roots, ReadOnlyRoots, ReadOnlyPaths o VaultPath que, ya
  completa, no tiene esa forma - una ruta de red (\\host\recurso\...), un
  prefijo de dispositivo (\\?\..., \\.\...) - NO se carga: la letra es lo
  que el agente ve como unidad virtual y sobre lo que esta hecho el
  enmascarador, y la de red la conecta el servidor al arrancar
  (Lsp.NetDrives). La regla dice lo que VALE, no lo que no: una lista de
  formas prohibidas dejaba pasar \\?\GLOBALROOT\Device\Mup\... (revision de
  la 1.9.0). AFull: la entrada ya pasada por GetFullPath.
  Los dos lectores de abajo dejan fuera lo que no vale - y lo que no parsea -
  y lo devuelven, como se escribio, en ARechazadas: el arranque lo dice
  (AvisaDeSitiosNoCargados). }
function EsSitioConLetra(const AFull: string): Boolean;
begin
  Result := (LetraDeRuta(AFull) <> #0) and (Length(AFull) >= 3) and
    (AFull[3] = '\');
end;

{ La entrada, como se ESCRIBIO, puede ser un sitio: sin comodines (GetFullPath
  los acepta: "vendor\*" se cargaba tal cual, no casaba con nada y no
  protegia nada, sin un aviso), y si empieza por una unidad, con su raiz
  (X:\...) o la unidad a secas (X: = su raiz, RaizSiUnidad): "X:carpeta" es
  relativa a la carpeta ACTUAL de esa unidad, y no es un sitio. (Segunda
  revision de la 1.9.0.) Tampoco la que empieza por una barra: "\vendor" es
  la raiz de la unidad ACTUAL del proceso, se cargaba contra ella sin un
  aviso y lo que el operador creia protegido se escribia (medido, tercera
  revision; una ruta de red empieza por dos y tampoco es un sitio).
  ARelativaVale: solo en ReadOnlyPaths, donde "vendor" es la carpeta vendor
  de cada raiz. En Roots, ReadOnlyRoots y VaultPath una relativa se cargaba
  contra la carpeta del PROCESO (system32 bajo el gestor de servicios): no
  esta escrita con su letra, y no es un sitio (medido, tercera revision). }
function EntradaDeSitio(const V: string; ARelativaVale: Boolean): Boolean;
begin
  // ...ni la forma VIRTUAL que ven los agentes (srvc:\...): en ReadOnlyPaths
  // pasaba por relativa, se pegaba a cada raiz ('<raiz>\srvc:\...') y no
  // protegia nada, con un aviso que hablaba de otra cosa (2ae de la 1.18.2,
  // medido). Por EL reconocedor de esa forma (Lsp.Mascara)
  Result := (V <> '') and not EmpiezaPorUnidadVirtual(V) and (V.IndexOfAny(['*', '?']) < 0) and
    not CharInSet(V[1], ['\', '/']) and
    (ARelativaVale or (LetraDeRuta(V) <> #0)) and
    not ((LetraDeRuta(V) <> #0) and (Length(V) > 2) and
      not CharInSet(V[3], ['\', '/']));
end;

{ Las rutas de SOLO LECTURA de un workspace. Una entrada ABSOLUTA vale tal
  cual; una RELATIVA se resuelve contra CADA root, que es como la lee quien la
  escribe ("gdk-mcp" = la carpeta gdk-mcp de mi proyecto). No se puede reusar
  ParseRootsList para esto: aquella resuelve lo relativo contra el directorio
  ACTUAL del proceso, que bajo el SCM es system32. Misma forma canonica que
  los roots - con barra final - para que la comparacion de despues sea la
  misma y no una parecida. }
{ UNA entrada ABSOLUTA de un sitio (raiz, raiz de solo lectura o ruta de
  solo lectura) a la lista, en su forma canonica - GetFullPath de la unidad a
  secas o de la ruta, con letra y barra final -, o a las rechazadas si no es
  un sitio con letra o no parsea. La rama que ParseRootsList y
  ParseReadOnlyList tenian cada una (D5 de la auditoria de duplicados,
  1.21.4): configuracion + jaula = UN lector, y la forma con la que la jaula
  compara se mantiene aqui, no a mano en dos sitios. ARelativaVale es lo que
  EntradaDeSitio pregunta de esa lista. test_paisaje vigila la rama. }
procedure EntradaAbsolutaDeSitio(const V: string; ARelativaVale: Boolean;
  AList: TStrings; var ARechazadas: TArray<string>);
var
  Full: string;
begin
  try
    // (la unidad a secas es su raiz: con el servidor en esa unidad,
    // GetFullPath de "N:" era la carpeta del servidor, y la jaula, ella)
    // (por LA forma completa de una ruta, Lsp.NetDrives.RutaPlena: A7 de la 1.35)
    Full := RutaPlena(V);
    if EntradaDeSitio(V, ARelativaVale) and EsSitioConLetra(Full) then
      AList.Add(IncludeTrailingPathDelimiter(Full))
    else
      ARechazadas := ARechazadas + [V];
  except
    // una entrada que no parsea (un comodin, un caracter que Windows no
    // admite) nunca tumba el servidor, pero tampoco se calla: se ignoraba, y
    // lo que nombraba se quedaba sin proteger (revision de la 1.9.0)
    ARechazadas := ARechazadas + [V];
  end;
end;

function ParseReadOnlyList(const ARaw: string;
  const ARoots: TArray<string>; var ARechazadas: TArray<string>): TArray<string>;
var
  List: TStringList;
  R, V: string;
begin
  List := TStringList.Create;
  try
    // por EL lector de una lista del operador (EntradasDeLista: sin blancos
    // ni comillas, sin vacias)
    for V in EntradasDeLista(ARaw, False) do
    begin
      try
        if not EntradaDeSitio(V, True) then
          ARechazadas := ARechazadas + [V]
        else if TPath.IsPathRooted(V) then
          // la rama absoluta, LA MISMA que la de las raices (D5)
          EntradaAbsolutaDeSitio(V, True, List, ARechazadas)
        else
          for R in ARoots do
            List.Add(IncludeTrailingPathDelimiter(
              TPath.GetFullPath(TPath.Combine(R, V))));
      except
        // una entrada que no parsea (un comodin, un caracter que Windows no
        // admite) nunca tumba el servidor, pero tampoco se calla: se
        // ignoraba, y lo que nombraba se quedaba sin proteger (revision de
        // la 1.9.0)
        ARechazadas := ARechazadas + [V];
      end;
    end;
    Result := List.ToStringArray;
  finally
    List.Free;
  end;
end;

{ 'a;b;c' -> resolved roots with trailing delimiter; quotes tolerated,
  unparseable entries ignored. Shared by the global Roots= and every
  [Workspace.*] Roots=. }
function ParseRootsList(const ARaw: string;
  var ARechazadas: TArray<string>): TArray<string>;
var
  List: TStringList;
  V: string;
begin
  List := TStringList.Create;
  try
    for V in EntradasDeLista(ARaw, False) do
    begin
      // una raiz es siempre absoluta: la rama de EntradaAbsolutaDeSitio (D5)
      EntradaAbsolutaDeSitio(V, False, List, ARechazadas);
    end;
    Result := List.ToStringArray;
  finally
    List.Free;
  end;
end;

{ Confinamiento y carpetas compartidas: la declaracion del workspace, sin herencia. }
function AgentConfinementNow: Boolean;
begin
  if HasActiveWS then
    Exit(ActiveWS.OvAgentConfinement = 1); // ausente = apagado
  Result := GAgentConfinement;
end;

function SharedFoldersNow: TArray<string>;
begin
  if HasActiveWS then
    Exit(ActiveWS.OvSharedFolders); // ausente = ninguna
  Result := GSharedFolders;
end;

{ LA gramatica de un ajuste de si/no, del entorno y del settings.ini: es
  nuestra (no hay juez: el formato lo define el servidor) y es UNA: 1/0,
  true/false, yes/no, on/off, sin mayusculas y sin espacios alrededor. Era el
  ReadBool de la RTL - ReadInteger + StrToIntDef: 'true' y 'false' escritos
  con letras se leian como el DEFECTO, y [CORS] Enabled=false dejaba CORS
  encendido - y '= 1' / '<> 0' en las variables de entorno
  (DELPHI_MCP_LIBRARY_ZONE=false la dejaba encendida; V110 de la 1.23.1,
  medido con la fuente de la RTL). False si el texto no es de la gramatica. }
function LeeSiNo(const ATexto: string; out AValor: Boolean): Boolean;
var
  T: string;
begin
  T := SinMayusculas(ATexto.Trim);
  AValor := MatchStr(T, ['1', 'true', 'yes', 'on']);
  Result := AValor or MatchStr(T, ['0', 'false', 'no', 'off']);
end;

{ Un si/no que esta escrito: el suyo si es de la gramatica; si no, ACerrado
  (el lado que cierra: menos capacidad, mas proteccion) y se dice al arrancar
  (David: "cerrado y nunca callado"). ADonde nombra la clave en la nota. }
function SiNoCerrado(const ATexto, ADonde: string; ACerrado: Boolean): Boolean;
begin
  if LeeSiNo(ATexto, Result) then
    Exit;
  Result := ACerrado;
  GWorkspaceNotes := GWorkspaceNotes + [MsgFmt(SL_GUARD_SINO_ILEGIBLE_FMT,
    [ADonde, ATexto.Trim, IfThen(ACerrado, '1', '0')])];
end;

{ Una variable de entorno de si/no: ADefecto si no esta (o esta vacia). }
function EnvSiNo(const AVariable: string; ADefecto, ACerrado: Boolean): Boolean;
var
  V: string;
begin
  V := GetEnvironmentVariable(AVariable);
  if V.Trim = '' then
    Exit(ADefecto);
  Result := SiNoCerrado(V, AVariable, ACerrado);
end;

{ 1 / 0 when the key is present in the section, -1 (inherit) when absent;
  present and not a yes/no value: ACerrado (1 or 0), said at startup. }
function ReadTriState(AIni: TIniFile; const ASection, AKey: string; ACerrado: Integer): Integer;
begin
  if not AIni.ValueExists(ASection, AKey) then
    Exit(-1);
  Result := Ord(SiNoCerrado(AIni.ReadString(ASection, AKey, ''), '[' + ASection + '] ' + AKey,
    ACerrado = 1));
end;

procedure SetRequestWorkspace(AIx: Integer);
begin
  TRequestWorkspaceIx1 := AIx + 1;
end;

function SettingsIniPath: string;
begin
  Result := ServerDir('settings.ini');
end;

function CurrentWorkspaceName: string;
begin
  if HasActiveWS then
    Result := ActiveWS.Name
  else
    Result := '';
end;

function WorkspaceTokensConfigured: Boolean;
var
  W: TWorkspaceDef;
begin
  for W in GWorkspaces do
    if (W.Token <> '') or (W.ReadOnlyToken <> '') then
      Exit(True);
  Result := False;
end;

function SitiosDeclarados(AConVaults: Boolean): TArray<string>;
begin
  Result := GRoots + GRoRoots;
  if AConVaults and (VaultNormalizado(GVaultPath) <> '') then
    Result := Result + [IncludeTrailingPathDelimiter(VaultNormalizado(GVaultPath))];
  for var K := 0 to High(GWorkspaces) do
    if not GWorkspaces[K].Invalid then
    begin
      Result := Result + GWorkspaces[K].Roots + GWorkspaces[K].ReadOnlyRoots;
      if AConVaults and (VaultNormalizado(GWorkspaces[K].VaultPath) <> '') then
        Result := Result + [IncludeTrailingPathDelimiter(
          VaultNormalizado(GWorkspaces[K].VaultPath))];
    end;
end;

{ Unos sitios (raices, referencias) para el LOG del arranque: sin su barra
  final, separados como los escribe la linea de la jaula. UNO para la del modo
  local (WorkspaceJailSummary) y la de cada workspace (WorkspaceStartupNotes). }
function SitiosParaElLog(const ASitios: TArray<string>): string;
var
  Shown: TArray<string>;
begin
  SetLength(Shown, Length(ASitios));
  for var I := 0 to High(ASitios) do
    Shown[I] := SinBarraFinal(ASitios[I]);
  Result := string.Join('  |  ', Shown);
end;

function WorkspaceCerrado(const W: TWorkspaceDef): Boolean; forward;

function WorkspaceStartupNotes: TArray<string>;
var
  Names: string;
  W: TWorkspaceDef;
begin
  Result := [];
  Names := '';
  for W in GWorkspaces do
  begin
    if Names <> '' then
      Names := Names + ', ';
    Names := Names + W.Name;
  end;
  if Names <> '' then
    Result := Result + ['Workspaces: ' + Names];
  // ...y lo que cargo de cada uno, sus raices y sus referencias (VM,
  // 27-nov-2026: una raiz guardada en el ini despues de arrancar no salia, y
  // el log no lo distinguia de una descartada). Uno CERRADO no: no admite a nadie,
  // y su aviso ya lo dice (test_letras_red L4: de un cerrado, ni su letra ni su raiz)
  for W in GWorkspaces do
    if WorkspaceCerrado(W) then
      Continue
    else if Length(W.ReadOnlyRoots) > 0 then
      Result := Result + [MsgFmt(SL_SYS_WORKSPACE_RAICES_REF_FMT, [W.Name, Length(W.Roots),
        SitiosParaElLog(W.Roots), SitiosParaElLog(W.ReadOnlyRoots)])]
    else
      Result := Result + [MsgFmt(SL_SYS_WORKSPACE_RAICES_FMT, [W.Name, Length(W.Roots),
        SitiosParaElLog(W.Roots)])];
  Result := Result + GWorkspaceNotes;
end;

// UN workspace cerrado: sin jaula valida no admite a nadie (fail closed). La
// pregunta estaba escrita en AuthorizeBearer y en la atadura del token de
// stdio, y WorkspaceCerradoDeToken era la tercera
function WorkspaceCerrado(const W: TWorkspaceDef): Boolean;
begin
  Result := W.Invalid or (Length(W.Roots) = 0);
end;

function WorkspaceCerradoDeToken(const AAuth: string): string;
begin
  Result := '';
  var T := BearerToken(AAuth);
  if T = '' then
    Exit;
  for var W in GWorkspaces do
    if WorkspaceCerrado(W) and (((W.Token <> '') and (T = W.Token)) or
       ((W.ReadOnlyToken <> '') and (T = W.ReadOnlyToken))) then
      Exit(W.Name);
end;

function AuthorizeBearer(const AAuth: string; out AReadOnly: Boolean;
  out AWorkspaceIx: Integer): Boolean;
var
  I: Integer;
begin
  AReadOnly := False;
  AWorkspaceIx := -1;
  // O WORKSPACE O NADA (v0.91; rematado 2026-09-19): un Bearer autentica
  // SOLO contra un [Workspace.<nombre>]. Sin coincidencia, 401 - ya no hay
  // modo abierto "sin configurar" ni anonimo de solo lectura. El modo de
  // confianza queda para el proceso LOCAL (stdio) que lanza el operador.
  // workspace tokens: the secret decides the jail, not the declared name
  for I := 0 to High(GWorkspaces) do
  begin
    // fail closed: a workspace without a valid jail admits nobody
    if WorkspaceCerrado(GWorkspaces[I]) then
      Continue;
    // el esquema sin distinguir mayusculas y el token si (BearerToken):
    // "bearer <token>" daba 401 (decima revision)
    if (GWorkspaces[I].Token <> '') and
       (BearerToken(AAuth) = GWorkspaces[I].Token) then
    begin
      AWorkspaceIx := I;
      Exit(True);
    end;
    if (GWorkspaces[I].ReadOnlyToken <> '') and
       (BearerToken(AAuth) = GWorkspaces[I].ReadOnlyToken) then
    begin
      AWorkspaceIx := I;
      AReadOnly := True;
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure SetProcessReadOnly(AValue: Boolean);
begin
  GProcessReadOnly := AValue;
end;

function ProcessReadOnly: Boolean;
begin
  Result := GProcessReadOnly;
end;

procedure SetRequestReadOnly(AValue: Boolean);
begin
  GRequestReadOnly := AValue;
end;

procedure PeticionDelHilo(out AWorkspaceIx: Integer; out ASoloLectura: Boolean);
begin
  AWorkspaceIx := TRequestWorkspaceIx1 - 1;
  ASoloLectura := GRequestReadOnly;
end;

function IsReadOnlyNow: Boolean;
begin
  // (el token de lectura del ENTORNO ata al cliente LOCAL, el que no trae
  // workspace en su peticion. Ponia el proceso entero en solo lectura, y un
  // servidor HTTP con esa variable en su entorno negaba la escritura tambien
  // a quien entraba con el token de escritura de su workspace - medido en la
  // revision de la 1.9.0)
  Result := GProcessReadOnly or GRequestReadOnly or
    (GStdioSoloLectura and (TRequestWorkspaceIx1 = 0));
  if not Result then
    // Excepcion local sin token, SOLO LECTURA (David 2026-09-19, "menos
    // sustos"): sin workspace activo y sin jaula declarada en el entorno
    // se puede MIRAR todo el codigo pero no tocar nada. Solo alcanzable en
    // stdio: todo HTTP entra con token de workspace o recibe 401 antes.
    Result := (TWorkspaceIx1 = 0) and (Length(WorkspaceRoots) = 0);
end;

{ El nombre de un workspace desde su seccion "[Workspace.<n>]": UNO para el
  cargador y para quien cierra un workspace mal escrito, que no recortaba - con
  "[Workspace. W]" una clave repetida (ReadOnlyPaths dos veces, la segunda sin
  efecto) dejaba el workspace ABIERTO y la nota decia CERRADO (V195 de la
  1.23.1, medido). }
function NombreDeWorkspace(const ASeccion: string): string;
begin
  Result := ASeccion.Substring(Length('Workspace.')).Trim;
end;

{ Si una linea del settings.ini es 'clave=valor', y cuales son. Lo de antes del '=' con algo de una ruta o de una lista (una
  barra, los dos puntos, un ';', unas comillas) no es una clave: es la entrada siguiente de una lista, en su linea
  (TIniQueApunta.ReadLista), que puede llevar un '=' dentro. El valor, sin las comillas que lo rodean ENTERO, simples o
  dobles, como las quita Windows (GetPrivateProfileString; medido el 27-dic-2026 en doce formas): con ellas,
  ReadOnlyPaths='docs' no protegia docs y nadie lo decia (segundo lector de la 1.39). UNO para quien lee las listas y para
  quien busca en las lineas crudas lo repetido }
function EsClaveDelIni(const ALinea: string; out AClave, AValor: string): Boolean;
begin
  var T := ALinea.Trim;
  var P := T.IndexOf('=');
  Result := (P > 0) and (T.Substring(0, P).IndexOfAny(['\', '/', ':', ';', '"', '''']) < 0);
  if Result then
  begin
    AClave := T.Substring(0, P).Trim;
    AValor := T.Substring(P + 1).Trim;
    if (AValor.Length > 1) and CharInSet(AValor.Chars[0], ['"', '''']) and
       (AValor.Chars[0] = AValor.Chars[AValor.Length - 1]) then
      AValor := AValor.Substring(1, AValor.Length - 2);
  end;
end;

{ Un copia-pega futuro puede dejar el MISMO token en dos [Workspace.*], la
  misma clave dos veces en una seccion, o la misma seccion dos veces. TIniFile
  no avisa de nada de eso: coge lo primero y calla, y un agente entra en una
  jaula que no es la suya sin que nadie lo vea. Los workspaces afectados se
  CIERRAN (fail closed, el mismo Invalid que unas Roots que no parsean) y el
  arranque lo dice (David, 2026-09-23). }
procedure ComprobarDuplicadosIni(const AIniPath: string);
var
  I, J: Integer;
  Lineas: TArray<string>;
  Seccion, T, Clave, Escrita, Valor: string;
  Claves, Secciones: TStringList;

  procedure Cierra(const ANombre: string);
  var
    K: Integer;
  begin
    for K := 0 to High(GWorkspaces) do
      if SameText(GWorkspaces[K].Name, ANombre) then
        GWorkspaces[K].Invalid := True;
  end;

  function Comparten(const A, B: TWorkspaceDef): Boolean;
  begin
    Result := ((A.Token <> '') and ((A.Token = B.Token) or (A.Token = B.ReadOnlyToken))) or
      ((A.ReadOnlyToken <> '') and ((A.ReadOnlyToken = B.Token) or (A.ReadOnlyToken = B.ReadOnlyToken)));
  end;

begin
  // 1. el mismo secreto en dos workspaces, o Token = ReadOnlyToken en uno
  for I := 0 to High(GWorkspaces) do
  begin
    if (GWorkspaces[I].Token <> '') and (GWorkspaces[I].Token = GWorkspaces[I].ReadOnlyToken) then
    begin
      GWorkspaces[I].Invalid := True;
      GWorkspaceNotes := GWorkspaceNotes +
        [MsgFmt(SL_GUARD_MISMO_VALOR_TOKEN_FMT, [GWorkspaces[I].Name])];
    end;
    for J := I + 1 to High(GWorkspaces) do
      if Comparten(GWorkspaces[I], GWorkspaces[J]) then
      begin
        GWorkspaces[I].Invalid := True;
        GWorkspaces[J].Invalid := True;
        GWorkspaceNotes := GWorkspaceNotes +
          [MsgFmt(SL_GUARD_COMPARTEN_UN_TOKEN_FMT, [GWorkspaces[I].Name,
           GWorkspaces[J].Name])];
      end;
  end;
  // 2. la misma clave dos veces en una seccion, o la misma seccion dos veces.
  // EXCEPCION DECLARADA de la puerta de leer (LeeTexto): settings.ini no es
  // un lugar de ninguna puerta (no lo lee ninguna tool) y su lector es este
  // modulo; las lineas crudas se leen aqui solo para ver lo que la API de
  // Windows (GetPrivateProfile*) calla: lo repetido.
  try
    Lineas := TFile.ReadAllLines(AIniPath);
  except
    Exit;
  end;
  Claves := TStringList.Create;
  Secciones := TStringList.Create;
  try
    Claves.CaseSensitive := False;
    Secciones.CaseSensitive := False;
    Seccion := '';
    for var L in Lineas do
    begin
      T := L.Trim;
      if (T = '') or T.StartsWith(';') or T.StartsWith('#') then
        Continue;
      if T.StartsWith('[') and T.EndsWith(']') then
      begin
        Seccion := T.Substring(1, T.Length - 2).Trim;
        if Secciones.IndexOf(Seccion) >= 0 then
        begin
          if Seccion.StartsWith('Workspace.', True) then
          begin
            Cierra(NombreDeWorkspace(Seccion));
            GWorkspaceNotes := GWorkspaceNotes +
              [MsgFmt(SL_GUARD_SECCION_DOS_VECES_CERRADO_FMT, [Seccion])];
          end
          else
          begin
            GWorkspaceNotes := GWorkspaceNotes +
              [MsgFmt(SL_GUARD_SECCION_DOS_VECES_FUSIONALAS_FMT, [Seccion])];
            // lo del segundo no lo ve Windows: la clave no se escribe encima
            if SameText(Seccion, 'Server') then
              GServerIniDoble := True;
          end;
        end
        else
          Secciones.Add(Seccion);
        Continue;
      end;
      if not EsClaveDelIni(T, Escrita, Valor) then
        Continue;
      Clave := Seccion + '|' + Escrita;
      if Claves.IndexOf(Clave) >= 0 then
      begin
        if Seccion.StartsWith('Workspace.', True) then
        begin
          Cierra(NombreDeWorkspace(Seccion));
          GWorkspaceNotes := GWorkspaceNotes +
            [MsgFmt(SL_GUARD_REPITE_CLAVE_CERRADO_FMT, [Seccion, Escrita])];
        end
        else
        begin
          GWorkspaceNotes := GWorkspaceNotes +
            [MsgFmt(SL_GUARD_REPITE_CLAVE_IGNORA_FMT, [Seccion, Escrita])];
          if SameText(Clave, 'Server|DelphiVersion') then
            GServerIniDoble := True;
        end;
      end
      else
        Claves.Add(Clave);
    end;
  finally
    Claves.Free;
    Secciones.Free;
  end;
end;

{ Las entradas que un lector dejo fuera (no son una ruta con letra, o no
  parsean), dichas en el arranque: donde estaban (la clave) y cual era. Vacia
  la lista y devuelve si habia alguna.
  AProtege: la clave dice lo que NO se escribe (ReadOnlyRoots, ReadOnlyPaths,
  VaultPath). Una raiz que no se carga cierra; una proteccion que no se carga
  ABRE - lo que nombraba podria escribirse -, asi que quien la declara queda
  CERRADO (fail closed), y el aviso lo dice. }
function AvisaDeSitiosNoCargados(const ADonde: string; AProtege: Boolean;
  var AFuera: TArray<string>): Boolean;
var
  S, Msg: string;
begin
  Result := Length(AFuera) > 0;
  if AProtege then
    Msg := SL_GUARD_PROTECCION_NO_CARGADA_FMT
  else
    Msg := SL_GUARD_SITIO_NO_CARGADO_FMT;
  for S in AFuera do
    GWorkspaceNotes := GWorkspaceNotes + [MsgFmt(Msg, [ADonde, S]) +
      IfThen(EmpiezaPorUnidadVirtual(S), ' ' + MsgText(SF_GUARD_SITIO_VIRTUAL), '')];
  AFuera := nil;
end;

{ Las entradas de ReadOnlyPaths que caen FUERA de todas las raices de su
  workspace y de sus referencias, dichas en el arranque. ReadOnlyPaths marca
  de solo lectura lo que ya esta DENTRO de la jaula: una carpeta de fuera ni
  la abre ni la protege para sus agentes, y quien la escribe queria casi
  siempre ReadOnlyRoots (medido 2-oct-2026: dos workspaces de la VM con
  ReadOnlyPaths=L:\... para leer codigo de fuera, y ninguno lo leia). Se
  carga igual: sigue entre lo que no se toca de NINGUN workspace
  (SitiosQueNoSeTocan). Sin raices no hay "fuera": el modo local de
  confianza lee toda la maquina, y un workspace sin raices ya esta cerrado.
  AClaveDeFuera: la que si abre para leer, como se llama alli (ReadOnlyRoots
  en el ini, DELPHI_MCP_READONLY_ROOTS en el entorno). Primera revision de
  la 1.9.1: una entrada que CONTIENE una raiz la deja entera de solo lectura.
  Correccion medida el 4-oct: cuenta el texto con sus alias 8.3 Y la ruta
  real; que la raiz sea un junction no quita la proteccion de su entrada. }
procedure AvisaDeSoloLecturaFuera(const ADonde, AClaveDeFuera: string;
  const APaths, ARoots, AReferencias: TArray<string>);

  // La ruta REAL en una unidad LOCAL, como la jaula (un junction cuenta, y
  // un nombre 8.3 tambien); en otra - de red, o una que el proceso aun no ve -
  // el TEXTO: por una letra de red el arranque no sale a la red (lo que la
  // toca va despues, con su plazo: VigilaLetrasDeRed). Un enlace simbolico de
  // una unidad local a un recurso de red se sigue, como lo sigue la jaula en
  // cada peticion (segunda revision de la 1.9.1).
  function Comparable(const ASitio: string): string;
  begin
    Result := IncludeTrailingPathDelimiter(ASitio);
    if EsRutaLocal(ASitio) then
    try
      Result := IncludeTrailingPathDelimiter(RealDeLugar(SinBarraFinal(ASitio)));
    except
      // la que no se resuelve se compara por el texto
    end;
  end;

var
  P, PC, R, RC: string;
  Dentro, AliasLocal: Boolean;
  Dichas: TArray<string>;
begin
  if Length(ARoots) = 0 then
    Exit;
  Dichas := nil;
  for P in APaths do
  begin
    PC := Comparable(P);
    Dentro := False;
    // Una entrada que contiene la raiz por texto protege su descendencia.
    // Una entrada dentro de la raiz que SALE por un enlace sigue siendo fuera.
    // El arranque solo resuelve alias en unidades locales: no abre la red.
    for R in ARoots do
    begin
      RC := Comparable(R);
      AliasLocal := EsRutaLocal(P) and EsRutaLocal(R);
      if EnLugar(R, P, AliasLocal) or
         EnLugar(PC, RC, False) or EnLugar(RC, PC, False) then
      begin
        Dentro := True;
        Break;
      end;
    end;
    // dentro de una referencia propia: lo que quien la escribe queria leer
    // ya se lee
    if not Dentro then
      for R in AReferencias do
      begin
        if EnLugar(PC, Comparable(R), False) then
        begin
          Dentro := True;
          Break;
        end;
      end;
    // (una relativa que sale al mismo sitio desde dos raices, una vez)
    if not Dentro and not RutaEnLista(PC, Dichas) then
    begin
      Dichas := Dichas + [PC];
      GWorkspaceNotes := GWorkspaceNotes + [MsgFmt(SL_GUARD_SOLO_LECTURA_FUERA_FMT,
        [ADonde, SinBarraFinal(P), AClaveDeFuera])];
    end;
  end;
end;

{ Un VaultPath= con texto que no vale como sitio: completo, no es una ruta
  con letra, o no parsea. El vault es un sitio protegido - las tools de
  codigo no entran en el -: lleva la regla de los demas (David, 1-oct-2026). }
function VaultSinLetra(const ACrudo: string): Boolean;
var
  V: string;
begin
  V := ACrudo.Trim.Trim(['"']).Trim;
  if V = '' then
    Exit(False);
  if not EntradaDeSitio(V, False) then
    Exit(True);
  V := VaultNormalizado(ACrudo);
  Result := (V = '') or not EsSitioConLetra(IncludeTrailingPathDelimiter(V));
end;

{ La forma de un update: numero, punto, numero ('13.2'). }
function EsFormaDeUpdate(const S: string): Boolean;
var
  Partes: TArray<string>;
begin
  Partes := S.Split(['.']);
  if Length(Partes) <> 2 then
    Exit(False);
  for var P in Partes do
  begin
    if P = '' then
      Exit(False);
    for var C in P do
      if not CharInSet(C, ['0'..'9']) then
        Exit(False);
  end;
  Result := True;
end;

{ La linea (1-based) donde un BOM de UTF-8 va delante de la cabecera de una
  seccion, o 0. La API de los ini de Windows toma el BOM por texto de esa
  linea: no ve la cabecera y pierde la seccion entera (medido el 6-oct-2026
  con un [Server] primero: el servidor en el 3000 y en todas las
  interfaces). Al principio del fichero, que es lo normal, y tambien a mitad
  - un trozo pegado de otro fichero - o dos seguidos. Lo pregunta
  LoadSecurity ANTES de leer nada (revision del 6-oct-2026: estaba en Wire,
  despues de que el ini se hubiera leido y usado). B: BytesDelIni. }
function LineaConBomAntesDeSeccion(const B: TArray<Byte>): Integer;
var
  I, J, Linea: Integer;
  ConBom: Boolean;
begin
  Result := 0;
  I := 0;
  Linea := 1;
  while I < Length(B) do
  begin
    // un principio de linea: los BOM que haya, los blancos, y si sigue '['
    J := I;
    ConBom := False;
    while BomUtf8En(B, J) do
    begin
      ConBom := True;
      Inc(J, 3);
    end;
    if ConBom then
    begin
      while (J < Length(B)) and ((B[J] = Ord(' ')) or (B[J] = 9)) do
        Inc(J);
      if (J < Length(B)) and (B[J] = Ord('[')) then
        Exit(Linea);
    end;
    while (I < Length(B)) and (B[I] <> 10) do
      Inc(I);
    Inc(I);
    Inc(Linea);
  end;
end;

{ Los bytes de settings.ini: UNA lectura para las preguntas de antes de
  leerlo (un BOM delante de una seccion, el UTF-16 big endian), y sin negar
  la escritura a otro proceso - TFile.ReadAllBytes abre con
  fmShareDenyWrite y, con el fichero abierto por un editor, fallaba donde
  la API de los ini si lo lee (revision del 9.2 de la 1.18.0). Sin poder
  leerlo, False y AMotivo el del sistema: LoadSecurity no lee nada de el y
  lo dice (David, 9-oct: cerrado y nunca callado). }
function BytesDelIni(const APath: string; out ABytes: TArray<Byte>; out AMotivo: string): Boolean;
var
  H: THandle;
  S: THandleStream;
begin
  ABytes := nil;
  AMotivo := '';
  // compartido del todo, el borrado incluido: la API de los ini lo lee aunque
  // otro lo tenga abierto con acceso de borrado, y fmShareDenyNone (lectura y
  // escritura, sin FILE_SHARE_DELETE) fallaba alli con un error 32 - arrancaba
  // cerrado por un ini que se podia leer (revisor propio, 9-oct-2026)
  H := CreateFile(PChar(APath), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    AMotivo := SysErrorMessage(GetLastError);
    Exit(False);
  end;
  try
    try
      S := THandleStream.Create(H);
      try
        SetLength(ABytes, S.Size);
        if Length(ABytes) > 0 then
          S.ReadBuffer(ABytes[0], Length(ABytes));
      finally
        S.Free;
      end;
      Result := True;
    except
      on E: Exception do
      begin
        ABytes := nil;
        AMotivo := E.Message;
        Result := False;
      end;
    end;
  finally
    CloseHandle(H); // THandleStream no lo cierra
  end;
end;

type
  TClaveRetirada = record
    Clave, Desde: string;
  end;

const
  { Las claves de un [Workspace.<nombre>] que ya no se leen: no hacen nada, y
    el arranque lo dice (11.1 de la 1.18.0). DelphiVersion= tiene su propio
    aviso, porque ademas cambia lo que el servidor escribe. Una clave que se
    retire entra aqui con la version que la quito. }
  CLAVES_RETIRADAS: array [0 .. 1] of TClaveRetirada = (
    (Clave: 'AllowDesktopControl'; Desde: '1.0.16'), // la tool local, con su interruptor
    (Clave: 'AllowRun'; Desde: '1.1.1'));            // delphi_run

const
  { lo que el transporte HTTP toma sin ini o sin la clave: los valores de
    fabrica que tenia MCPServer.Settings (vendor) en su LoadDefaults }
  TRANSPORTE_DE_FABRICA: TTransporteDelIni = (Port: 3000; Host: 'localhost'; Endpoint: '/mcp';
    CorsEnabled: True;
    CorsAllowedOrigins: 'http://localhost,http://127.0.0.1,https://localhost,https://127.0.0.1';
    SslEnabled: False; SslCertFile: ''; SslKeyFile: ''; SslRootCertFile: '');

const
  // las listas que PROTEGEN: una entrada que no se carga cierra el workspace
  CLAVES_QUE_PROTEGEN: array[0..1] of string = ('ReadOnlyPaths', 'ReadOnlyRoots');

type
  { El lector del settings.ini que apunta lo que le pregunta el servidor: lo
    que LoadSecurity lee ES el catalogo de sus claves, y no hay otro (B10 de
    cierre-final-1-29-1). Una clave que el fichero trae y nadie pregunta no
    hace nada - una letra cambiada, una que esta version no tiene - y el
    arranque lo dice (AvisaDeLoQueNoSeLee): una lista escrita a mano se
    quedaria atras con la primera clave nueva. ReadInteger y los demas leen
    por ReadString. Sin mayusculas, como las lee Windows. }
  TIniQueApunta = class(TIniFile)
  private
    FLeidas: TStringList; // 'seccion=clave' (una clave no lleva '=')
    FListas: TStringList; // ...de ellas, las que se leyeron como lista (ReadLista)
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    function ReadString(const Section, Ident, Default: string): string; override;
    { Las lineas de una seccion como las da Windows (GetPrivateProfileSection): sin la sangria, los comentarios (';', y
      aqui tambien '#') ni las vacias, enteras y en su orden }
    function LineasDe(const ASection: string): TArray<string>;
    { Una clave que es una LISTA, entera: su linea y las de debajo, mientras la de antes acabe en ';' (o la clave no lleve
      nada). El ';' es el que separa, como siempre, y el salto de linea solo ordena (David, 27-dic-2026: "uno debajo del
      otro" y "vamos a respetar el punto y coma"). AFalta: hay una linea debajo que NO se lee, porque a la de antes le
      falta el ';' (lo dice AvisaDeLoQueNoSeLee). Por las lineas y no por ReadString, que lee en 2.048 caracteres: una
      lista mas larga se cortaba callada, con la ultima carpeta a medias o, si el corte caia tras una, la de ENCIMA de la
      escrita, que es una raiz mas ancha (medido) }
    function ReadLista(const Section, Ident: string; out AFalta: Boolean): string; overload;
    function ReadLista(const Section, Ident: string): string; overload;
    function EsLista(const ASection, AIdent: string): Boolean;
    function ValueExists(const Section, Ident: string): Boolean; override;
    function Leida(const ASection, AIdent: string): Boolean;
    function SeccionLeida(const ASection: string): Boolean;
  end;

constructor TIniQueApunta.Create(const AFileName: string);
begin
  inherited Create(AFileName);
  FLeidas := TStringList.Create;
  FLeidas.Sorted := True;
  FLeidas.Duplicates := dupIgnore;
  FListas := TStringList.Create;
  FListas.Sorted := True;
  FListas.Duplicates := dupIgnore;
end;

destructor TIniQueApunta.Destroy;
begin
  FListas.Free;
  FLeidas.Free;
  inherited;
end;

function TIniQueApunta.ReadString(const Section, Ident, Default: string): string;
begin
  FLeidas.Add(SinMayusculas(Section) + '=' + SinMayusculas(Ident));
  Result := inherited ReadString(Section, Ident, Default);
end;

function TIniQueApunta.LineasDe(const ASection: string): TArray<string>;
const
  // 4.000 carpetas en sus lineas son 164.000 caracteres (medido)
  HUECO_INICIAL = 64 * 1024;
  HUECO_TOPE = 64 * 1024 * 1024;
var
  Hueco: TArray<Char>;
  Cabe, Hay: Cardinal;
begin
  Cabe := HUECO_INICIAL;
  while True do
  begin
    SetLength(Hueco, Cabe);
    Hay := GetPrivateProfileSection(PChar(ASection), @Hueco[0], Cabe, PChar(FileName));
    // con Cabe - 2 no cupo (lo dice asi)
    if (Hay < Cabe - 2) or (Cabe >= HUECO_TOPE) then
      Break;
    Cabe := Cabe * 4;
  end;
  Result := nil;
  if Hay = 0 then
    Exit;
  // Windows quita las que empiezan por ';' y no las de '#' (medido): aqui son un comentario las dos, como en
  // ComprobarDuplicadosIni
  for var L in string.Create(Hueco, 0, Hay).Split([#0], TStringSplitOptions.ExcludeEmpty) do
    if not L.StartsWith('#') then
      Result := Result + [L];
end;

function TIniQueApunta.ReadLista(const Section, Ident: string; out AFalta: Boolean): string;
var
  Clave, Valor: string;
begin
  FLeidas.Add(SinMayusculas(Section) + '=' + SinMayusculas(Ident));
  FListas.Add(SinMayusculas(Section) + '=' + SinMayusculas(Ident));
  Result := '';
  AFalta := False;
  var Dentro := False;
  for var L in LineasDe(Section) do
    if EsClaveDelIni(L, Clave, Valor) then
    begin
      if Dentro then
        Break;
      Dentro := SameText(Clave, Ident);
      if Dentro then
        Result := Valor;
    end
    else if Dentro then
    begin
      AFalta := (Result <> '') and not Result.EndsWith(';');
      if AFalta then
        Break;
      Result := Result + L.Trim;
    end;
end;

function TIniQueApunta.ReadLista(const Section, Ident: string): string;
var
  Falta: Boolean;
begin
  Result := ReadLista(Section, Ident, Falta);
end;

function TIniQueApunta.EsLista(const ASection, AIdent: string): Boolean;
begin
  Result := FListas.IndexOf(SinMayusculas(ASection) + '=' + SinMayusculas(AIdent)) >= 0;
end;

function TIniQueApunta.ValueExists(const Section, Ident: string): Boolean;
begin
  FLeidas.Add(SinMayusculas(Section) + '=' + SinMayusculas(Ident));
  Result := inherited ValueExists(Section, Ident);
end;

function TIniQueApunta.Leida(const ASection, AIdent: string): Boolean;
begin
  Result := FLeidas.IndexOf(SinMayusculas(ASection) + '=' + SinMayusculas(AIdent)) >= 0;
end;

function TIniQueApunta.SeccionLeida(const ASection: string): Boolean;
begin
  var Prefijo := SinMayusculas(ASection) + '=';
  for var L in FLeidas do
    if L.StartsWith(Prefijo) then
      Exit(True);
  Result := False;
end;

{ Si una seccion PARECE un workspace mal escrito ([Workopenclaw], [WorkspaceX]...):
  la que tiene su propio aviso (SL_GUARD_WORKSPACE_*) y la que el aviso de lo que
  no se lee deja para el. Estaba dos veces y, si una cambiaba, salian dos avisos o
  ninguno (revisor del paisaje de la 1.29.1) }
function PareceWorkspaceMalEscrito(const ASeccion: string): Boolean;
begin
  Result := SinMayusculas(ASeccion).StartsWith('work');
end;

{ Lo que el settings.ini trae y este servidor no lee, al arranque: una seccion
  que no pregunta nadie (con cuantas claves), o una clave de una que si se
  lee. Una seccion de workspace mal escrita ya tiene su aviso, que dice como
  se escribe (SL_GUARD_WORKSPACE_*). Y una linea que no es una clave ni sigue
  a una lista (ReadLista): tras una clave que no lo es, o sin el ';' de la de
  antes. Se dice de que clave es y no lo que pone, que puede ser un token. }
procedure AvisaDeLoQueNoSeLee(AIni: TIniQueApunta);
var
  Secs: TStringList;
  Clave, Valor: string;
begin
  Secs := TStringList.Create;
  try
    AIni.ReadSections(Secs);
    for var S in Secs do
    begin
      var SeLee := AIni.SeccionLeida(S);
      var Claves := 0;
      var DeQuien := '';
      var Sigue := False;
      for var L in AIni.LineasDe(S) do
        if EsClaveDelIni(L, Clave, Valor) then
        begin
          Inc(Claves);
          DeQuien := Clave;
          Sigue := AIni.EsLista(S, Clave) and ((Valor = '') or Valor.EndsWith(';'));
          if SeLee and not AIni.Leida(S, Clave) then
            GWorkspaceNotes := GWorkspaceNotes + [MsgFmt(SL_GUARD_CLAVE_NO_SE_LEE_FMT, [S, Clave])];
        end
        else if Sigue then
          Sigue := L.Trim.EndsWith(';')
        else if SeLee and (DeQuien <> '') then
        begin
          GWorkspaceNotes := GWorkspaceNotes + [MsgFmt(SL_GUARD_LINEA_SUELTA_FMT, [S, DeQuien,
            (if AIni.EsLista(S, DeQuien) and MatchText(DeQuien, CLAVES_QUE_PROTEGEN) then
              MsgText(SF_GUARD_LINEA_SUELTA_CIERRA) else '')])];
          DeQuien := ''; // una vez por clave
        end;
      if not SeLee and not PareceWorkspaceMalEscrito(S) then
        GWorkspaceNotes := GWorkspaceNotes + [MsgFmt(SL_GUARD_SECCION_NO_SE_LEE_FMT, [S, Claves])];
    end;
  finally
    Secs.Free;
  end;
end;

procedure LoadSecurity;
var
  IniPath: string;
  Ini: TIniQueApunta;
  Fuera: TArray<string>;
  LineaBom: Integer;
  IniBytes: TArray<Byte>;
  IniBom: TEncKind;
  MotivoIni: string;
begin
  if GSecLoaded then
    Exit;
  GAdbDevices := EntradasDeLista(GetEnvironmentVariable('DELPHI_MCP_ADB_DEVICES'), True);
  GDesktopHosts := EntradasDeLista(GetEnvironmentVariable('DELPHI_MCP_DESKTOP_HOSTS'), True);
  GDesktopViewHosts := EntradasDeLista(GetEnvironmentVariable('DELPHI_MCP_DESKTOP_VIEW_HOSTS'), True);
  GDbProjects := EntradasDeLista(GetEnvironmentVariable('DELPHI_MCP_DB_PROJECTS'), True);
  GApiProjects := EntradasDeLista(GetEnvironmentVariable('DELPHI_MCP_API_PROJECTS'), True);
  GAuthToken := GetEnvironmentVariable('DELPHI_MCP_TOKEN');
  GReadOnlyToken := GetEnvironmentVariable('DELPHI_MCP_READONLY_TOKEN');
  // los si/no por SU gramatica (EnvSiNo): el defecto y el lado que cierra
  GAllowRemoteRun := EnvSiNo('DELPHI_MCP_ALLOW_REMOTE_RUN', False, False);
  GLibraryZone := EnvSiNo('DELPHI_MCP_LIBRARY_ZONE', True, False);
  GAllowTests := EnvSiNo('DELPHI_MCP_ALLOW_TESTS', False, False);
  GGitRemotes := GetEnvironmentVariable('DELPHI_MCP_GIT_REMOTES');
  GRemoteHosts := GetEnvironmentVariable('DELPHI_MCP_REMOTE_HOSTS');
  GRemoteProjects := EntradasDeLista(GetEnvironmentVariable('DELPHI_MCP_REMOTE_RUN_PROJECTS'), False);
  GVaultPath := GetEnvironmentVariable('DELPHI_MCP_VAULT_PATH');
  GAllowBuildScripts := EnvSiNo('DELPHI_MCP_ALLOW_BUILD_SCRIPTS', False, False);
  GAgentConfinement := EnvSiNo('DELPHI_MCP_AGENT_CONFINEMENT', False, True);
  // el del entorno, aparte: 'full' es a la vez el defecto y un valor que se puede pedir, y el ini
  // solo manda si el entorno NO dijo nada (como NumeroDeClave y BindIP; C6 de la 1.35: con
  // DELPHI_MCP_TOOLS_PROFILE=full y [Tools] Profile=reader salia reader)
  var PerfilDelEntorno := LowerCase(GetEnvironmentVariable('DELPHI_MCP_TOOLS_PROFILE').Trim);
  GToolsProfile := PerfilDelEntorno;
  if GToolsProfile = '' then
    GToolsProfile := 'full';
  GToolsOnly := EntradasDeLista(LowerCase(GetEnvironmentVariable('DELPHI_MCP_TOOLS_ONLY')), True);
  GSharedFolders := EntradasDeLista(LowerCase(GetEnvironmentVariable('DELPHI_MCP_SHARED_FOLDERS')), True);
  // Las claves de JAULA del modo local, aqui con las demas: hasta el
  // 25-sep-2026 Roots, ReadOnlyPaths, ReadOnlyRoots y VaultReadOnly se
  // leian cada una en su primer uso, con su propia cache - cuatro
  // cargadores mas que este, y cuatro sitios donde olvidar una mitad.
  var RawRootsEnv := GetEnvironmentVariable('DELPHI_MCP_ROOTS');
  Fuera := nil;
  GRoots := ParseRootsList(RawRootsEnv, Fuera);
  AvisaDeSitiosNoCargados('DELPHI_MCP_ROOTS', False, Fuera);
  // Fail CLOSED: Roots con texto pero nada parseado = nada permitido.
  GRootsInvalid := (RawRootsEnv.Trim <> '') and (Length(GRoots) = 0);
  // ...y una PROTECCION del entorno que no se cargo cierra el modo local,
  // con su motivo (GLocalCerrado): dejarla fuera sin mas abria lo que nombraba
  GRoPaths := ParseReadOnlyList(GetEnvironmentVariable('DELPHI_MCP_READONLY_PATHS'), GRoots, Fuera);
  if AvisaDeSitiosNoCargados('DELPHI_MCP_READONLY_PATHS', True, Fuera) then
    GLocalCerrado := MsgText(SF_CIERRE_PROTECCION);
  GRoRoots := ParseRootsList(GetEnvironmentVariable('DELPHI_MCP_READONLY_ROOTS'), Fuera);
  if AvisaDeSitiosNoCargados('DELPHI_MCP_READONLY_ROOTS', True, Fuera) then
    GLocalCerrado := MsgText(SF_CIERRE_PROTECCION);
  AvisaDeSoloLecturaFuera('DELPHI_MCP_READONLY_PATHS', 'DELPHI_MCP_READONLY_ROOTS',
    GRoPaths, GRoots, GRoRoots);
  if VaultSinLetra(GVaultPath) then
  begin
    Fuera := [GVaultPath.Trim];
    AvisaDeSitiosNoCargados('DELPHI_MCP_VAULT_PATH', True, Fuera);
    GVaultPath := '';
    GLocalCerrado := MsgText(SF_CIERRE_PROTECCION);
  end;
  // El entorno gana en AMBOS sentidos para el vault del modo local (las
  // baterias fuerzan un vault de solo lectura por encima de cualquier ini).
  // (sin ella, solo lectura; solo un 'no' de la gramatica lo abre)
  GVaultEnvWritable := not EnvSiNo('DELPHI_MCP_VAULT_READONLY', True, True);
  IniPath := SettingsIniPath;
  // un BOM de UTF-8 delante de una seccion: Windows la pierde entera, y nada
  // de lo que se leyera seria lo que escribio el operador. No se lee, y el
  // servidor no arranca (ExigeSettingsIniLegible, desde TMcpHost.Wire)
  LineaBom := 0;
  // uno que esta y no se puede leer (abierto en exclusiva por otro, sin
  // permiso para la cuenta del servidor): no se lee nada de el - sin
  // workspaces no entra nadie - y se dice al arrancar y en delphi_workspace
  // (IniSinLeer). Se leia callado con lo que diera TIniFile: nada (David,
  // 9-oct-2026: cerrado y nunca callado)
  // la fecha ANTES de intentarlo, tambien si no se lee: sin ella,
  // delphi_workspace decia que el ini se habia tocado despues de arrancar
  // (revisor propio, 9-oct-2026)
  if TFile.Exists(IniPath) then
    GIniCargadoEn := TFile.GetLastWriteTime(IniPath);
  if TFile.Exists(IniPath) and not BytesDelIni(IniPath, IniBytes, MotivoIni) then
    GIniSinLeer := MsgFmt(SL_GUARD_INI_SIN_LEER_FMT, [IniPath, MotivoIni])
  else if TFile.Exists(IniPath) then
  begin
    LineaBom := LineaConBomAntesDeSeccion(IniBytes);
    if LineaBom > 0 then
      GIniIlegible := MsgFmt(SE_GUARD_INI_BOM_FMT, [IniPath, LineaBom])
    // ...ni uno en UTF-16 big endian o en UTF-32, que esa API no lee: sin
    // ninguna seccion se arrancaba callado (9.2 de la 1.18.0; UTF-32 medido
    // el 9-oct-2026 con GetPrivateProfileStringW)
    else if KindDeBom(IniBytes, IniBom) and (IniBom in [ekUtf16BE, ekUtf32LE, ekUtf32BE]) then
      GIniIlegible := MsgFmt(SE_GUARD_INI_CODIFICACION_FMT, [IniPath, EncName(IniBom)]);
  end;
  // lo del transporte que el ini no traiga (o sin ini), el de fabrica
  GIniTransporte := TRANSPORTE_DE_FABRICA;
  if TFile.Exists(IniPath) and (GIniIlegible = '') and (GIniSinLeer = '') then
  begin
    // (la fecha, arriba, ANTES de leerlo: si lo tocan mientras, se avisa de
    // mas, nunca de menos)
    Ini := TIniQueApunta.Create(IniPath);
    try
      // v0.98 (David): el ini NO tiene seccion generica - todo permiso
      // vive en un [Workspace.<nombre>]; el modo local de lanzamiento se
      // define SOLO por el entorno de quien arranca el proceso. Del ini,
      // fuera de los workspaces, solo queda fontaneria ([Server]/[Tools]).
      // (leidas siempre, y el entorno gana: una clave que solo se leyera a
      // veces saldria como que no se lee - AvisaDeLoQueNoSeLee)
      var IniProfile := LowerCase(Ini.ReadString('Tools', 'Profile', 'full').Trim);
      var IniOnly := EntradasDeLista(LowerCase(Ini.ReadLista('Tools', 'Only')), True);
      if PerfilDelEntorno = '' then
        GToolsProfile := IniProfile;
      if Length(GToolsOnly) = 0 then
        GToolsOnly := IniOnly;
      // La fontaneria de [Server] y [Log], aqui con las demas: hasta el
      // 26-sep BindIP, SessionTimeoutMinutes y el [Log] de la bandeja
      // abrian el fichero cada uno por su cuenta (tres lectores mas).
      GIniBindIP := Ini.ReadString('Server', 'BindIP', '');
      // ...y el transporte HTTP (TransporteDelIni), con las MISMAS lecturas de
      // TIniFile que hacia MCPServer.Settings por su cuenta (V47 de la 1.23)
      GIniTransporte.Port := Ini.ReadInteger('Server', 'Port', GIniTransporte.Port);
      GIniTransporte.Host := Ini.ReadString('Server', 'Host', GIniTransporte.Host);
      GIniTransporte.Endpoint := Ini.ReadString('Server', 'Endpoint', GIniTransporte.Endpoint);
      // los si/no por SU gramatica: el ReadBool de la RTL leia 'false' como el
      // defecto (V110). El lado CERRADO de cada uno, para un valor ilegible: CORS
      // ENCENDIDO -apagado NO valida el Origin, que es el lado ABIERTO; V110 lo
      // leia apagado (abierto), al reves de lo que promete "cerrado y dicho"
      // (V161 de la 1.23.1)- y SSL encendido (en claro abriria). Una clave
      // ausente no pasa por aqui (ValueExists): el defecto del transporte manda.
      if Ini.ValueExists('CORS', 'Enabled') then
        GIniTransporte.CorsEnabled := SiNoCerrado(Ini.ReadString('CORS', 'Enabled', ''),
          '[CORS] Enabled', True);
      GIniTransporte.CorsAllowedOrigins := Ini.ReadString('CORS', 'AllowedOrigins',
        GIniTransporte.CorsAllowedOrigins);
      if Ini.ValueExists('SSL', 'Enabled') then
        GIniTransporte.SslEnabled := SiNoCerrado(Ini.ReadString('SSL', 'Enabled', ''),
          '[SSL] Enabled', True);
      GIniTransporte.SslCertFile := Ini.ReadString('SSL', 'CertFile', GIniTransporte.SslCertFile);
      GIniTransporte.SslKeyFile := Ini.ReadString('SSL', 'KeyFile', GIniTransporte.SslKeyFile);
      GIniTransporte.SslRootCertFile := Ini.ReadString('SSL', 'RootCertFile',
        GIniTransporte.SslRootCertFile);
      GIniSessionTimeout := Ini.ReadString('Server', 'SessionTimeoutMinutes', '').Trim;
      GIniEngineIdle := Ini.ReadString('Server', 'EngineIdleMinutes', '').Trim;
      GIniMaxEngines := Ini.ReadString('Server', 'MaxEngines', '').Trim;
      GIniProgress := Ini.ReadString('Server', 'ProgressSeconds', '').Trim;
      GIniTask := Ini.ReadString('Server', 'TaskSeconds', '').Trim;
      // de aqui y de ningun otro sitio: sin variable de entorno (David)
      GDelphiVersion := Ini.ReadString('Server', 'DelphiVersion', '').Trim;
      // el update lo declara el operador (13.2); otra forma se avisa y se
      // ignora, como si no estuviera
      GDelphiUpdate := Ini.ReadString('Server', 'DelphiUpdate', '').Trim;
      if (GDelphiUpdate <> '') and not EsFormaDeUpdate(GDelphiUpdate) then
      begin
        GWorkspaceNotes := GWorkspaceNotes +
          [MsgFmt(SL_GUARD_DELPHIUPDATE_MAL_FMT, [GDelphiUpdate])];
        GDelphiUpdate := '';
      end;
      GIniLogLines := Ini.ReadInteger('Log', 'LinesPerFile', LOG_LINEAS_POR_DEFECTO);
      GIniLogMaxFiles := Ini.ReadInteger('Log', 'MaxFiles', LOG_BLOQUES_POR_DEFECTO);
      // [Workspace.<name>] sections: token-scoped sandboxes. Parsed once,
      // here, so AuthorizeBearer never touches the disk per request.
      var Secs := TStringList.Create;
      try
        Ini.ReadSections(Secs);
        for var S in Secs do
          if S.StartsWith('Workspace.', True) and (S.Length > Length('Workspace.')) then
          begin
            var W: TWorkspaceDef;
            W.Name := NombreDeWorkspace(S);
            W.Token := Ini.ReadString(S, 'Token', '').Trim;
            // Everyone had typed AuthToken= for years, so the
            // hand writes it again inside a workspace (measured: the operator
            // himself, 2026-09-10, and the server swallowed it silently).
            // Token= is canonical; AuthToken= works as an alias.
            if W.Token = '' then
              W.Token := Ini.ReadString(S, 'AuthToken', '').Trim;
            W.ReadOnlyToken := Ini.ReadString(S, 'ReadOnlyToken', '').Trim;
            W.Profile := LowerCase(Ini.ReadString(S, 'Profile', '').Trim);
            var RawRoots := Ini.ReadLista(S, 'Roots');
            W.Roots := ParseRootsList(RawRoots, Fuera);
            AvisaDeSitiosNoCargados('[' + S + '] Roots=', False, Fuera);
            // (una linea sin leer de una de estas dos es una proteccion que no se cargo, como una que no parsea)
            var FaltaPuntoYComa: Boolean;
            W.ReadOnlyPaths := ParseReadOnlyList(
              Ini.ReadLista(S, CLAVES_QUE_PROTEGEN[0], FaltaPuntoYComa), W.Roots, Fuera);
            var SinProteccion := AvisaDeSitiosNoCargados('[' + S + '] ReadOnlyPaths=', True, Fuera) or FaltaPuntoYComa;
            // Mismo lector que Roots: son raices, solo que de lectura.
            W.ReadOnlyRoots := ParseRootsList(Ini.ReadLista(S, CLAVES_QUE_PROTEGEN[1], FaltaPuntoYComa), Fuera);
            if AvisaDeSitiosNoCargados('[' + S + '] ReadOnlyRoots=', True, Fuera) or FaltaPuntoYComa then
              SinProteccion := True;
            W.Invalid := (RawRoots.Trim <> '') and (Length(W.Roots) = 0);
            // capability overrides; absent key = inherit the default
            W.OvAllowTests := ReadTriState(Ini, S, 'AllowTests', 0);
            W.OvAllowRemoteRun := ReadTriState(Ini, S, 'AllowRemoteRun', 0);
            W.OvAllowBuildScripts := ReadTriState(Ini, S, 'AllowBuildScripts', 0);
            W.OvLibraryZone := ReadTriState(Ini, S, 'LibraryZone', 0);
            W.OvAgentConfinement := ReadTriState(Ini, S, 'AgentConfinement', 1);
            W.GitRemotes := Ini.ReadLista(S, 'GitRemotes').Trim;
            W.RemoteHosts := Ini.ReadLista(S, 'RemoteHosts').Trim;
            W.RemoteProjects := EntradasDeLista(Ini.ReadLista(S, 'RemoteRunProjects'), False);
            W.VaultPath := Ini.ReadString(S, 'VaultPath', '').Trim;
            if VaultSinLetra(W.VaultPath) then
            begin
              Fuera := [W.VaultPath];
              AvisaDeSitiosNoCargados('[' + S + '] VaultPath=', True, Fuera);
              W.VaultPath := '';
              SinProteccion := True;
            end;
            W.OvVaultReadOnly := ReadTriState(Ini, S, 'VaultReadOnly', 1);
            W.AdbDevices := EntradasDeLista(Ini.ReadLista(S, 'AdbAllowedDevices'), True);
            W.DesktopHosts := EntradasDeLista(Ini.ReadLista(S, 'DesktopAllowedHosts'), True);
            W.DesktopViewHosts := EntradasDeLista(Ini.ReadLista(S, 'DesktopViewHosts'), True);
            W.DbProjects := EntradasDeLista(Ini.ReadLista(S, 'DbAllowedProjects'), True);
            W.ApiProjects := EntradasDeLista(Ini.ReadLista(S, 'ApiAllowedProjects'), True);
            W.OvSharedSet := Ini.ValueExists(S, 'SharedFolders');
            if W.OvSharedSet then
              W.OvSharedFolders := EntradasDeLista(LowerCase(Ini.ReadLista(S, 'SharedFolders')), True);
            if W.Invalid then
              GWorkspaceNotes := GWorkspaceNotes +
                [MsgFmt(SL_GUARD_ROOTS_NO_PARSEA_FMT, [W.Name])];
            // (una proteccion que no se cargo: cerrado, y ya dicho en su aviso)
            if SinProteccion then
              W.Invalid := True;
            if (W.Token <> '') or (W.ReadOnlyToken <> '') then
            begin
              // (de una seccion sin token, que se ignora entera, no se dice)
              AvisaDeSoloLecturaFuera('[' + S + '] ReadOnlyPaths=', 'ReadOnlyRoots',
                W.ReadOnlyPaths, W.Roots, W.ReadOnlyRoots);
              // La version es del SERVIDOR desde el 5-oct-2026: la de un
              // workspace ya no se lee, y se dice en vez de callarlo.
              // Y quien la tenia queria una: la mas nueva no se fija en
              // [Server] por el (David, 6-oct-2026)
              if Ini.ValueExists(S, 'DelphiVersion') then
              begin
                GWorkspaceNotes := GWorkspaceNotes +
                  [MsgFmt(SL_GUARD_DELPHIVERSION_EN_WORKSPACE_FMT, [W.Name])];
                GWorkspaceConDelphiVersion := W.Name;
              end;
              for var R in CLAVES_RETIRADAS do
                if Ini.ValueExists(S, R.Clave) then
                  GWorkspaceNotes := GWorkspaceNotes +
                    [MsgFmt(SL_GUARD_CLAVE_RETIRADA_FMT, [S, R.Clave, R.Desde])];
              GWorkspaces := GWorkspaces + [W];
            end
            else
              GWorkspaceNotes := GWorkspaceNotes +
                [MsgFmt(SL_GUARD_SIN_TOKEN_IGNORADA_FMT, [W.Name])];
          end
          else if SameText(S, 'Workspace') then
            // [Workspace] without the dot is the v0.97 section, and it was
            // EXEMPTED from the warning below - so it was the one spelling
            // that vanished in total silence. Worse: until 2026-09-20 our
            // own refusals sent the operator to edit exactly that section,
            // in 21 user-facing strings ("settings.ini [Workspace] Roots"),
            // two of them shipped inside tools/list. Somebody following our
            // own instructions got no jail, no token, and not one word
            // anywhere saying why. It gets the loudest note of the three.
            GWorkspaceNotes := GWorkspaceNotes +
              [MsgText(SL_GUARD_WORKSPACE_SIN_PUNTO)]
          else if PareceWorkspaceMalEscrito(S) then
            // [Workopenclaw], [WorkspaceX]... a workspace section spelled
            // wrong used to vanish silently and its token answered 401 with
            // no clue anywhere (measured 2026-09-10). Name the fix.
            GWorkspaceNotes := GWorkspaceNotes +
              [MsgFmt(SL_GUARD_WORKSPACE_MAL_ESCRITO_FMT, [S])];
      finally
        Secs.Free;
      end;
      // y lo que el fichero trae y nadie ha preguntado (B10)
      AvisaDeLoQueNoSeLee(Ini);
    finally
      Ini.Free;
    end;
    ComprobarDuplicadosIni(IniPath);
  end;
  // O TOKEN O NADA tambien para el cliente local con credencial: si el
  // entorno trae DELPHI_MCP_TOKEN (o DELPHI_MCP_READONLY_TOKEN, en solo
  // lectura) y coincide con un workspace, el proceso stdio queda ligado a
  // ESA jaula, exactamente como un Bearer en HTTP (David, 2026-09-19).
  // Sin coincidencia no abre nada: el par de entorno sigue inerte.
  // ...salvo que coincida con un workspace CERRADO (sin jaula valida): ese
  // proceso no admite nada. Se saltaba el workspace y quedaba el modo local
  // de confianza - sin DELPHI_MCP_ROOTS, toda la maquina en solo lectura -
  // para un cliente al que su operador habia puesto una jaula (revision de la
  // 1.9.0: con la regla de la letra, un workspace que ayer valia hoy cierra).
  for var K := 0 to High(GWorkspaces) do
  begin
    var EsSuToken := (GAuthToken <> '') and (GWorkspaces[K].Token <> '') and
      (GAuthToken = GWorkspaces[K].Token);
    // (de solo lectura: su token de lectura en cualquiera de las dos
    // variables - en DELPHI_MCP_TOKEN no ataba nada y quedaba el modo local,
    // que sin DELPHI_MCP_ROOTS lee toda la maquina -, o su token de escritura
    // puesto en la de solo lectura: como el Bearer de HTTP, el secreto dice
    // el workspace. Tercera revision de la 1.9.0)
    var EsSuLector := ((GWorkspaces[K].ReadOnlyToken <> '') and
      ((GReadOnlyToken = GWorkspaces[K].ReadOnlyToken) or
       (GAuthToken = GWorkspaces[K].ReadOnlyToken))) or
      ((GWorkspaces[K].Token <> '') and (GReadOnlyToken = GWorkspaces[K].Token));
    if not (EsSuToken or EsSuLector) then
      Continue;
    if WorkspaceCerrado(GWorkspaces[K]) then
    begin
      GLocalCerrado := MsgFmt(SF_CIERRE_WORKSPACE_FMT, [GWorkspaces[K].Name]);
      Continue;
    end;
    GStdioIx1 := K + 1;
    if not EsSuToken then
      GStdioSoloLectura := True;
    Break;
  end;
  // Un token en el entorno con el ini sin leer: el workspace que lo ataba
  // puede estar en el, y no se sabe. Cerrado - entraba en el modo local de
  // confianza, que sin DELPHI_MCP_ROOTS lee toda la maquina, un cliente al
  // que su operador habia dado una jaula (revisor propio, 9-oct-2026)
  if (GIniSinLeer <> '') and (GStdioIx1 = 0) and
     ((GAuthToken <> '') or (GReadOnlyToken <> '')) then
    GLocalCerrado := MsgText(SF_CIERRE_INI_SIN_LEER);
  // El modo local CERRADO no tiene raices: lo que las recorre sin pasar por
  // la jaula (delphi_projects sin root) no tiene que encontrar nada, igual
  // que con unas Roots invalidas (segunda revision de la 1.9.0). Con un
  // workspace atado por su token, las del entorno no se usan.
  if (GLocalCerrado <> '') and (GStdioIx1 = 0) then
  begin
    GRoots := nil;
    GRoPaths := nil;
    GRoRoots := nil;
  end;
  // Las letras de RED de los sitios declarados (Lsp.NetDrives): la que este
  // proceso no ve - un servicio no ve las del escritorio - se conecta desde
  // el mapeo persistente de la cuenta, y se comprueba que se entra a lo
  // declarado: raices, referencias y vaults. Aqui, con todo cargado y antes
  // de que nadie use una raiz; lo que pasa sale con las notas de arranque, y
  // lo que llegue despues (pasado el plazo, o al reintentar), al log. Un
  // workspace cerrado no cuenta: no admite a nadie.
  var Sitios := SitiosDeclarados(True);
  try
    GWorkspaceNotes := GWorkspaceNotes + VigilaLetrasDeRed(Sitios, ManosDeWindows,
      PLAZO_LETRAS_DE_RED_MS, REINTENTO_LETRAS_DE_RED_MS, NotaAlLog);
  except
    // (no poder lanzar el hilo no deja la carga a medias: GSecLoaded se
    // quedaba a False y la siguiente llamada cargaba los workspaces otra vez)
    on E: Exception do
      GWorkspaceNotes := GWorkspaceNotes +
        [MsgFmt(SL_NET_REVISION_FALLO_FMT, [E.ClassName, E.Message])];
  end;
  GSecLoaded := True;
end;

procedure LogIniSettings(out ALinesPerFile, AMaxFiles: Integer);
begin
  LoadSecurity;
  ALinesPerFile := GIniLogLines;
  AMaxFiles := GIniLogMaxFiles;
  // un ini que no se lee no poda la historia del log: sus [Log] no se han
  // leido y el servidor no va a arrancar (revision del 6-oct-2026)
  if (GIniIlegible <> '') or (GIniSinLeer <> '') then
    AMaxFiles := MaxInt;
end;

function AuthToken: string;
begin
  LoadSecurity;
  Result := GAuthToken;
end;

function ReadOnlyToken: string;
begin
  LoadSecurity;
  Result := GReadOnlyToken;
end;

function AllowRemoteRun: Boolean;
begin
  // workspace con nombre: SU declaracion, sin herencia (ausente = off)
  if HasActiveWS then
    Exit(ActiveWS.OvAllowRemoteRun = 1); // ausente = apagado
  Result := GAllowRemoteRun;
end;

function LibraryZoneEnabled: Boolean;
begin
  // workspace con nombre: SU declaracion, sin herencia (ausente = off)
  if HasActiveWS then
    Exit(ActiveWS.OvLibraryZone = 1); // ausente = apagado
  Result := GLibraryZone;
end;

function AllowTests: Boolean;
begin
  // workspace con nombre: SU declaracion, sin herencia (ausente = off)
  if HasActiveWS then
    Exit(ActiveWS.OvAllowTests = 1); // ausente = apagado
  Result := GAllowTests;
end;

const
  SESSION_TIMEOUT_DEFAULT_MIN = 720; // 12 h de inactividad
{ El numero de una clave de fontaneria: el entorno gana al ini. Decimales
  admitidos (0.05 minutos = tres segundos): asi una bateria mide sin esperar
  minutos. Negativo o ilegible = el defecto. UN lector para las claves que
  hay (SessionTimeoutMinutes, EngineIdleMinutes y MaxEngines; se llamaba
  MinutosDeClave hasta que llego la tercera, que no son minutos). }
function NumeroDeClave(const AEnvVar, AIniValue: string; ADefault: Double): Double;
var
  S: string;
begin
  S := GetEnvironmentVariable(AEnvVar).Trim;
  if S = '' then
    S := AIniValue;
  Result := StrToFloatDef(S.Replace(',', '.'), ADefault, TFormatSettings.Invariant);
  if Result < 0 then
    Result := ADefault;
  // ten weeks at most: whoever multiplies these minutes must not overflow
  // on a figure like 1e30
  if Result > 100000 then
    Result := 100000;
end;

function SessionTimeoutMinutes: Double;
begin
  if GSessionTimeoutMin >= 0 then
    Exit(GSessionTimeoutMin);
  LoadSecurity;
  Result := NumeroDeClave('DELPHI_MCP_SESSION_TIMEOUT_MINUTES', GIniSessionTimeout,
    SESSION_TIMEOUT_DEFAULT_MIN);
  GSessionTimeoutMin := Result;
end;

function EngineIdleMinutes: Double;
const
  ENGINE_IDLE_DEFAULT_MIN = 30;
begin
  if GEngineIdleMin >= 0 then
    Exit(GEngineIdleMin);
  LoadSecurity;
  Result := NumeroDeClave('DELPHI_MCP_ENGINE_IDLE_MINUTES', GIniEngineIdle,
    ENGINE_IDLE_DEFAULT_MIN);
  GEngineIdleMin := Result;
end;

function MaxEngines: Integer;
begin
  if GMaxEngines >= 0 then
    Exit(GMaxEngines);
  LoadSecurity;
  Result := Trunc(NumeroDeClave('DELPHI_MCP_MAX_ENGINES', GIniMaxEngines, 0));
  GMaxEngines := Result;
end;

function ProgressSeconds: Double;
const
  PROGRESS_DEFAULT_SEC = 15;
begin
  if GProgressSec >= 0 then
    Exit(GProgressSec);
  LoadSecurity;
  Result := NumeroDeClave('DELPHI_MCP_PROGRESS_SECONDS', GIniProgress, PROGRESS_DEFAULT_SEC);
  GProgressSec := Result;
end;

function TaskSeconds: Double;
const
  TASK_DEFAULT_SEC = 20;
begin
  if GTaskSec >= 0 then
    Exit(GTaskSec);
  LoadSecurity;
  Result := NumeroDeClave('DELPHI_MCP_TASK_SECONDS', GIniTask, TASK_DEFAULT_SEC);
  GTaskSec := Result;
end;

function GitRemoteHosts: string;
begin
  LoadSecurity;
  // workspace con nombre: SUS remotos declarados, sin herencia
  if HasActiveWS then
    Exit(ActiveWS.GitRemotes);
  Result := GGitRemotes.Trim;
end;

function RemoteProbeHosts: string;
begin
  LoadSecurity;
  // workspace con nombre: SUS hosts declarados, sin herencia
  if HasActiveWS then
    Exit(ActiveWS.RemoteHosts);
  Result := GRemoteHosts.Trim;
end;

function EntradasDeLista(const ALista: string; AConComa: Boolean): TArray<string>;
var
  Separadores: TArray<Char>;
begin
  Result := [];
  Separadores := [';'];
  if AConComa then
    Separadores := Separadores + [','];
  for var E in ALista.Split(Separadores) do
  begin
    var V := E.Trim.Trim(['"']).Trim;
    if V <> '' then
      Result := Result + [V];
  end;
end;

function NombreEnLaLista(const ANombre: string; const AEntradas: TArray<string>): Boolean;
begin
  for var E in AEntradas do
    if SameText(E, ANombre) or EsComodinDeLista(E) then
      Exit(True);
  Result := False;
end;

function PaclientDeEntorno: string;
begin
  Result := GetEnvironmentVariable('DELPHI_MCP_PACLIENT');
end;

{ Medido 2026-08-25: la lista blanca que cerro el agujero de git dejaba esta
  puerta abierta de par en par. `test-connection host=127.0.0.1 port=3131`
  marcaba el propio puerto MCP, y cualquier host:port contestaba. Misma
  primitiva, misma regla: SOLO lo que el operador escribio en RemoteHosts del
  workspace activo. Desde v0.98 ni los hosts de los perfiles del IDE: el
  perfil dice COMO conectar, el workspace dice SI. (Movida de
  Mcp.Tools.PAServer a Lsp.Guard el 2026-10-06: la comparten las tools y el
  deploy; y a Lsp.Settings, junto a la lista que lee, el 8-oct-2026.) }
function ProbeHostDenied(const AHost: string): string;
var
  H, Allowed: string;
begin
  Result := '';
  H := SinMayusculas(AHost.Trim);
  if H = '' then
    Exit;
  Allowed := RemoteProbeHosts;
  // el comodin: el operador declaro CUALQUIER host
  if NombreEnLaLista(H, EntradasDeLista(Allowed, True)) then
    Exit;
  Result := MsgFmt(SR_PASERVER_HOST_DENIED_FMT, [AHost.Trim, ONinguno(Allowed)]);
end;

function AllowBuildScripts: Boolean;
begin
  // workspace con nombre: SU declaracion, sin herencia (ausente = off)
  if HasActiveWS then
    Exit(ActiveWS.OvAllowBuildScripts = 1); // ausente = apagado
  Result := GAllowBuildScripts;
end;

function BindIP: string;
begin
  Result := GetEnvironmentVariable('DELPHI_MCP_BIND_IP');
  if Result <> '' then
    Exit;
  LoadSecurity;
  Result := GIniBindIP;
end;

function TransporteDelIni: TTransporteDelIni;
begin
  LoadSecurity;
  Result := GIniTransporte;
end;

function ServerDelphiVersion: string;
begin
  LoadSecurity;
  Result := GDelphiVersion.Trim;
  // '36', '36,0' y '36.00' son la misma que '36.0', como la escribe el
  // registro: la coma decimal de un teclado espanol tumbaba el arranque
  // ("si escribes mal, te aguantas?", David, 6-oct-2026). Solo lo que no
  // admite duda: digitos, y como mucho UNA coma o punto con digitos detras
  if TRegEx.IsMatch(Result, '^\d+([.,]\d+)?$') then
  begin
    Result := Result.Replace(',', '.');
    if Result.IndexOf('.') < 0 then
      Result := Result + '.0'
    else
    begin
      // los ceros de mas del decimal, dejando uno: 37.00 -> 37.0
      while Result.EndsWith('0') and (Result.Length - Result.IndexOf('.') > 2) do
        Result := Result.Substring(0, Result.Length - 1);
    end;
  end;
end;

function ServerDelphiUpdate: string;
begin
  LoadSecurity;
  Result := GDelphiUpdate;
end;

function SettingsIniMasNuevoQueElCargado(out AFecha: TDateTime): Boolean;
begin
  LoadSecurity;
  AFecha := 0;
  if not TFile.Exists(SettingsIniPath) then
    Exit(False);
  AFecha := TFile.GetLastWriteTime(SettingsIniPath);
  Result := AFecha > GIniCargadoEn;
end;

function IniSinLeer: string;
begin
  LoadSecurity;
  Result := GIniSinLeer;
end;

procedure ExigeSettingsIniLegible;
begin
  LoadSecurity;
  if GIniIlegible <> '' then
    raise Exception.Create(GIniIlegible);
end;

function FijaDelphiVersionEnElIni(const AVersion: string; out AError: string): Boolean;
var
  Ini: TIniFile;
  Intacto: Boolean;
begin
  Result := False;
  AError := '';
  if not TFile.Exists(SettingsIniPath) then
    Exit;
  // uno que no se lee tampoco se escribe: el escritor lo pregunta el mismo y
  // no depende de que Wire haya parado antes (revision del 9.2 de la 1.18.0)
  if GIniIlegible <> '' then
  begin
    AError := GIniIlegible;
    Exit;
  end;
  // ...ni se dice nada aqui: ni siquiera se sabe si tiene la clave ("has no
  // DelphiVersion" era falso), y la nota de arranque del ini sin leer ya lo
  // cuenta entero (revisor propio, 9-oct-2026)
  if GIniSinLeer <> '' then
    Exit;
  // [Server] dos veces, o su DelphiVersion dos veces: Windows lee el primero,
  // y la clave que el operador queria puede estar en el otro - escribirla
  // aqui la taparia para siempre (revision del 6-oct-2026)
  if GServerIniDoble then
  begin
    AError := MsgText(SF_GUARD_SERVER_DOBLE_NO_ESCRIBE);
    Exit;
  end;
  // un workspace que aun declara DelphiVersion= (se leia hasta la 1.13)
  // queria una version: la mas nueva no se fija por el (David, 6-oct-2026)
  if GWorkspaceConDelphiVersion <> '' then
  begin
    AError := MsgFmt(SF_GUARD_WS_DELPHIVERSION_NO_ESCRIBE_FMT, [GWorkspaceConDelphiVersion]);
    Exit;
  end;
  // lo editado desde que se cargo no esta cargado: se escribe igual, pero la
  // fecha no avanza y SYS-001 lo sigue diciendo (revision del 6-oct-2026)
  Intacto := TFile.GetLastWriteTime(SettingsIniPath) = GIniCargadoEn;
  try
    // El escritor de Windows anade la linea al final de [Server] (o la
    // seccion al final del fichero) y deja los demas bytes como estaban:
    // medido el 5-oct-2026 con acentos, CRLF y LF. Lo comprueba ademas
    // test_un_delphi, byte a byte.
    Ini := TIniFile.Create(SettingsIniPath);
    try
      Ini.WriteString('Server', 'DelphiVersion', AVersion);
      Result := SameText(Ini.ReadString('Server', 'DelphiVersion', '').Trim, AVersion);
    finally
      Ini.Free;
    end;
    if Result then
    begin
      GDelphiVersion := AVersion; // desde aqui, la clave
      // lo que hay en disco es lo que este proceso tiene cargado: su propia
      // escritura no es un ini editado (SettingsIniMasNuevoQueElCargado)
      if Intacto then
        GIniCargadoEn := TFile.GetLastWriteTime(SettingsIniPath);
    end
    else
      AError := MsgText(SF_DISC_NO_SE_LEE);
  except
    on E: Exception do
      AError := E.Message;
  end;
end;

{ Un VaultPath= como lo escribio el operador, en la forma con la que se
  compara: sin blancos ni comillas, completo, sin separador final; '' si no
  hay o no parsea. UNO: estaba a mano en VaultPath y en
  VaultConfiguredAnywhere (septima revision). }
function VaultNormalizado(const ACrudo: string): string;
begin
  Result := ACrudo.Trim.Trim(['"']).Trim;
  if Result <> '' then
    try
      Result := RutaPlena(Result);
    except
      Result := '';
    end;
end;

{ Los vaults de TODOS los workspaces (y el del por defecto): un vault es de
  las tools vault_* de SU workspace, y ninguna tool de codigo lo toca, sea
  de quien sea. Solo miraba el del activo: con el token de A se reescribio
  el AGENTS-VAULT.md del vault de B, que vivia en la raiz de A, y
  delphi_delete se llevo el vault entero (septima revision, medido). }
function TodosLosVaults: TArray<string>;
var
  W: TWorkspaceDef;
  V: string;
begin
  LoadSecurity;
  Result := [];
  V := VaultNormalizado(GVaultPath);
  if V <> '' then
    Result := Result + [V];
  for W in GWorkspaces do
  begin
    V := VaultNormalizado(W.VaultPath);
    if V <> '' then
      Result := Result + [V];
  end;
end;

function VaultPath: string;
begin
  LoadSecurity;
  // El vault es del workspace ACTIVO, como todo lo demas (v0.98): un
  // workspace sin VaultPath= NO tiene vault. Solo el por defecto usa el
  // entorno / [Workspace].
  if HasActiveWS then
    Result := VaultNormalizado(ActiveWS.VaultPath)
  // el modo local CERRADO no tiene vault: vault_read leia el del entorno
  // (medido, tercera revision de la 1.9.0). Sigue en TodosLosVaults: las
  // tools de codigo de un workspace cuya raiz lo contenga no entran en el
  else if GLocalCerrado <> '' then
    Result := ''
  else
    Result := VaultNormalizado(GVaultPath);
end;

function VaultNoDisponible: string;
begin
  if VaultPath = '' then
    Result := MsgText(SR_VAULT_UNSET)
  else if not VaultConfigured then
    Result := MsgText(SR_VAULT_INALCANZABLE)
  else
    Result := '';
end;

function VaultConfigured: Boolean;
begin
  var P := VaultPath;
  Result := (P <> '') and TDirectory.Exists(P);
end;

{ Si el vault del workspace activo se declaro de escritura, por su
  configuracion y sin mirar el disco: lo pregunta tools/list en cada
  peticion (ToolHiddenFromList), y un vault en una letra de red caida lo
  paraba (revision del 6-oct-2026). }
function VaultModoEscritura: Boolean;
begin
  LoadSecurity;
  // Solo lectura POR DEFECTO: escribir en el vault se pide a proposito.
  // Un workspace con nombre tiene exactamente lo que declara: VaultReadOnly=0
  // o nada de escritura.
  if HasActiveWS then
    Exit(ActiveWS.OvVaultReadOnly = 0);
  // Workspace por defecto: el entorno gana en AMBOS sentidos (las baterias
  // fuerzan un vault de solo lectura por encima de cualquier ini).
  Result := GVaultEnvWritable; // leido por LoadSecurity con las demas claves
end;

function VaultWritable: Boolean;
begin
  Result := VaultConfigured and VaultModoEscritura;
end;

function HayVaults: Boolean;
begin
  Result := Length(TodosLosVaults) > 0;
end;

{ El nombre mDNS de un dispositivo sin el " (N)" que adb le pone cuando lo ve
  repetido: "adb-X (2)._adb-tls-connect._tcp" -> "adb-X._adb-tls-connect._tcp".
  El numero lo pone adb, no es del dispositivo, asi que la lista del workspace
  lo reconoce sin el; pero adb solo acepta en -s el nombre entero (medido con
  una tablet: ni sin el numero ni con el serial). Sin esa forma, el texto tal
  cual. adb no tiene una orden que lo diga: esta es LA gramatica nuestra de ese
  sufijo. }
function DispositivoSinNumeroMdns(const ATarget: string): string;
var
  Abre, Cierra: Integer;
begin
  Result := ATarget;
  Abre := Pos(' (', ATarget);
  Cierra := Pos(').', ATarget);
  if (Abre < 2) or (Cierra <= Abre + 2) then
    Exit;
  for var C in Copy(ATarget, Abre + 2, Cierra - Abre - 2) do
    if not CharInSet(C, ['0'..'9']) then
      Exit;
  Result := Copy(ATarget, 1, Abre - 1) + Copy(ATarget, Cierra + 1);
end;

{ The adb device allowlist ([Adb] AllowedDevices / DELPHI_MCP_ADB_DEVICES,
  semicolon list): when configured, the ONLY devices this server will
  address - outside it, nothing, at BOTH access levels (David's rule). An
  entry matches the target exactly, or matches its host part (the text
  before ':'), so '192.0.2.163' covers whatever port wifi debugging
  negotiates and a USB serial is listed as-is. Ausente o vacia = NINGUN
  dispositivo: cada workspace declara la suya con AdbAllowedDevices= y lo
  que no se declara no existe (v0.98; antes fallaba abierto). }
{ Las listas de ESTA sesion: las de su workspace, o las globales del modo local.
  EL lector de cada una: los jueces de abajo y el anuncio de tools/list }
function ListaAdbDeLaSesion: TArray<string>;
begin
  LoadSecurity;
  if HasActiveWS then
    Result := ActiveWS.AdbDevices
  else
    Result := GAdbDevices;
end;

procedure HostsDeEscritorioDeLaSesion(out AActua, AVe: TArray<string>);
begin
  LoadSecurity;
  if HasActiveWS then
  begin
    AActua := ActiveWS.DesktopHosts;
    AVe := ActiveWS.DesktopViewHosts;
  end
  else
  begin
    AActua := GDesktopHosts;
    AVe := GDesktopViewHosts;
  end;
end;

function HayDispositivosAdb: Boolean;
begin
  Result := Length(ListaAdbDeLaSesion) > 0;
end;

function HayHostsDeEscritorio: Boolean;
var
  Actua, Ve: TArray<string>;
begin
  HostsDeEscritorioDeLaSesion(Actua, Ve);
  Result := (Length(Actua) > 0) or (Length(Ve) > 0);
end;

function ProyectosDeConexionDeLaSesion(AApi: Boolean): TArray<string>;
begin
  LoadSecurity;
  if HasActiveWS then
  begin
    if AApi then
      Result := ActiveWS.ApiProjects
    else
      Result := ActiveWS.DbProjects;
  end
  else if AApi then
    Result := GApiProjects
  else
    Result := GDbProjects;
end;

function AdbTargetAllowed(const ATarget: string): Boolean;
var
  Lista: TArray<string>;
  Host: string;
  P: Integer;
begin
  Lista := ListaAdbDeLaSesion;
  Host := ATarget;
  P := Pos(':', ATarget);
  if P > 0 then
    Host := Copy(ATarget, 1, P - 1);
  Result := NombreEnLaLista(ATarget, Lista) or NombreEnLaLista(Host, Lista) or
    NombreEnLaLista(DispositivoSinNumeroMdns(ATarget), Lista);
end;

function DesktopHostAllowed(const AHost: string; AActua: Boolean): Boolean;
var
  Actua, Ve: TArray<string>;
begin
  HostsDeEscritorioDeLaSesion(Actua, Ve);
  Result := NombreEnLaLista(AHost.Trim, Actua) or (not AActua and NombreEnLaLista(AHost.Trim, Ve));
end;

function EsComodinDeLista(const AEntrada: string): Boolean;
begin
  var E := AEntrada.Trim;
  Result := (E = '*') or SameText(E, 'all') or (E = '0.0.0.0');
end;

function WorkspaceRoots: TArray<string>;
begin
  // A token-scoped session sees ITS workspace's roots as the whole world:
  // every jail check, listing and scan downstream of this ONE function
  // inherits the boundary. Overlap is deliberate and never subtracts (v0.88).
  if HasActiveWS then
    Exit(ActiveWS.Roots);
  // Modo local de lanzamiento: SOLO el entorno, leido por el cargador con
  // todo lo demas (antes aqui, en el primer uso, con cache propia).
  LoadSecurity;
  Result := GRoots;
end;

function WorkspaceReadOnlyPaths: TArray<string>;
begin
  if HasActiveWS then
    Exit(ActiveWS.ReadOnlyPaths);
  LoadSecurity; // modo local: resuelto contra GRoots en el cargador
  Result := GRoPaths;
end;

function WorkspaceReadOnlyRoots: TArray<string>;
begin
  if HasActiveWS then
    Exit(ActiveWS.ReadOnlyRoots);
  LoadSecurity; // modo local: el entorno, cargado UNA vez con todo lo demas
  Result := GRoRoots;
end;

function WorkspaceJailSummary(out AWarning: Boolean): string;
var
  Roots: TArray<string>;
begin
  Roots := WorkspaceRoots;
  if ModoLocalCerrado <> '' then
  begin
    AWarning := True;
    Result := MsgFmt(SN_GUARD_WORKSPACE_JAIL_CERRADA_FMT, [ModoLocalCerrado]);
  end
  else if GRootsInvalid then
  begin
    AWarning := True;
    Result := MsgText(SN_GUARD_WORKSPACE_JAIL_INVALID_ROOTS);
  end
  else if Length(Roots) = 0 then
  begin
    AWarning := True;
    Result := MsgText(SN_GUARD_WORKSPACE_JAIL_NONE_MODO);
  end
  else
  begin
    AWarning := False;
    // Roots are stored with a trailing delimiter; drop it for readability.
    Result := MsgFmt(SL_GUARD_WORKSPACE_JAIL_ROOTS_FMT, [Length(Roots),
      SitiosParaElLog(Roots)]);
  end;
end;

{ Lo que no se toca de NINGUN workspace: sus referencias, sus ReadOnlyPaths
  y sus vaults (y los del modo local). UNA lista para los lugares
  protegidos, y lo era tambien para la purga del arranque de las raices
  hasta que salio en la 1.23 (V31): esa purga protegia solo lo del
  workspace que recorria y el vault global, y vacio el __delphi-temp del
  vault de un workspace y el de las ReadOnlyPaths de OTRO anidadas en su
  raiz (septima revision, medido). }
function SitiosQueNoSeTocan: TArray<string>;
var
  W: TWorkspaceDef;
begin
  LoadSecurity;
  Result := GRoRoots + GRoPaths + TodosLosVaults;
  for W in GWorkspaces do
    Result := Result + W.ReadOnlyRoots + W.ReadOnlyPaths;
end;

function RaicesDeLosWorkspaces: TArray<string>;
var
  W: TWorkspaceDef;
begin
  LoadSecurity;
  Result := nil;
  for W in GWorkspaces do
    Result := Result + W.Roots;
end;

function RaicesDelModoLocal: TArray<string>;
begin
  LoadSecurity;
  Result := GRoots;
end;

function RemoteProjectsNow: TArray<string>;
begin
  LoadSecurity;
  if HasActiveWS then
    Result := ActiveWS.RemoteProjects
  else
    Result := GRemoteProjects;
end;

function ToolsOnly: TArray<string>;
begin
  Result := GToolsOnly;
end;

function ToolsProfileNow: string;
begin
  // a workspace may carry its own profile; it wins over the global one
  Result := GToolsProfile;
  if HasActiveWS and
     (ActiveWS.Profile <> '') then
    Result := ActiveWS.Profile;
end;

end.