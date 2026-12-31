unit Lsp.BuildRunner;

{ Real builds through MSBuild - the LSP has no build operation, so this runs
  on the machine that owns the compiler: rsvars.bat (located via registry
  discovery, never hardcoded) read for its environment, and msbuild.exe
  launched by its full path with no shell in between (2an of 1.18.2), output
  captured and distilled into errors/warnings for a remote agent. }

interface

uses
  System.JSON,
  System.SysUtils, // Exception: base de ETestNoConfinado
  Lsp.Sandbox; // TContenedor: la jaula de delphi_test

type
  { El test no se pudo confinar en su Job Object: fail-closed, no corre.
    CorreEnContenedor la distingue de un fallo de lanzamiento (TEST-032 vs
    TEST-027). }
  ETestNoConfinado = class(Exception);

  { En que pagina escribe un programa hijo lo que no es UTF-8 cuando escribe a
    una TUBERIA. phConsola: un programa de consola de Windows (msbuild, los
    compiladores) escribe en la de su consola aunque escriba a una tuberia
    (medido el 20-sep-2026: msbuild en la 850). phAnsi: uno de Delphi escribe
    con su RTL, y a lo que no es una consola la RTL escribe en
    DefaultSystemCodePage, la ANSI de la maquina (System.pas, TryOpenForOutput:
    la de la consola solo si GetFileType dice que lo es) - el test que compila
    un agente: delphi_test devolvia cada i con tilde como una Y con tilde (1252
    leido en 850; test completo de la 1.22.0, y medido en produccion el
    22-oct-2026 con cuatro letras). Nuestros programas de Delphi ponen la
    suya en UTF-8 (el nodo de escritorio, el renderizador). phPorLinea: git
    escribe su texto en UTF-8 y lo de los ficheros (un diff, un show) tal cual:
    cada LINEA, UTF-8 si lo es; si no, la ANSI de la maquina, la que leen dcc y
    el IDE en un fuente sin BOM - un fuente ANSI salia en el diff con cada letra
    cambiada (1252 leido en 850), y en una salida con un fuente UTF-8 y uno ANSI
    los dos (completo de Opus de la 1.22.1). }
  TPaginaDelHijo = (phConsola, phAnsi, phPorLinea);

const
  { lo que puede tardar un build, UNA vez: el de delphi_build y el que
    delphi_test hace antes de correr (estaba en tres sitios; WHEN SEEN de F1
    de la 1.29) }
  PLAZO_DEL_BUILD_MS = 600000;

{ AOut: el out= de delphi_build (B de la 1.29.3), un .txt/.log del agente donde
  va el log ENTERO de msbuild - un log de fichero suyo, normal o detailed con
  verbose, no la consola; el del ultimo intento -, por EL escritor de los
  volcados (el de logcat y remote-run): juzgado antes de compilar.
  AFicheros: el files= (mascaras de nombre ya leidas por MascarasDelPatron):
  warnings y hints solo de esos ficheros, con cualquier verbosidad; los errores
  van siempre enteros (informes de Fable, 27-nov-2026). Vacio = todos.
  AAparte: una compilacion APARTE, para quien solo PREGUNTA al compilador (el juez de un rename,
  Lsp.JuezCompilador; David, 25-dic-2026: "hacer un MS Build este unificado en un sitio y lo usen todas las
  herramientas que lo necesiten"): una carpeta de la casa del servidor a la que va TODO lo que este build escribe -
  binarios, .dcu, paquetes y recursos (BUILD_OUTPUT_TAGS, por /p:, tambien las que el proyecto declara) - en vez de
  a las del proyecto, donde no deja nada (medido; salvo el .dres de sus RcItem, si no estaba al dia). '' = un build.
  AMasOpciones (solo con AAparte): opciones de dcc de mas (--lsif), por PROPIEDAD_DE_OPCIONES_DE_MAS. Lo demas es
  UN build: la misma puerta, el mismo entorno y los mismos cerrojos - lo que la puerta juzga es lo que se compila. }
function RunMsBuild(ADprojPath: string; const APlatform, AConfig, ATarget: string;
  const AProfile: string = ''; const ADeviceId: string = '';
  ATimeoutMs: Integer = PLAZO_DEL_BUILD_MS; const ASdk: string = '';
  const AVerbosity: string = ''; const AOut: string = '';
  const AFicheros: TArray<string> = nil; const AAparte: string = '';
  const AMasOpciones: string = ''): TJSONObject;

{ Runs a command line with stdout+stderr captured (no shell). }
{ Generates the deployment manifest (.deployproj + its import line in the
  .dproj) when the project has none - minimal for PAServer platforms, the full
  staging map for Android; never touches an existing one. Exposed for
  delphi_config add-deployfile, which needs a manifest to add entries to.
  AConfig: la del build que lo pide (delphi_build); un proyecto que no declara
  configuraciones compila cualquiera, y su manifiesto la tiene que llevar
  (A35 de la 1.23). ARecursos: si a uno que ya estaba solo le faltaban recursos
  que el build genera por una propiedad del proyecto (APK_RES), sus nombres. }
procedure EnsureDeployManifest(const ADprojPath, APlat, ABdsRoot: string;
  out AGenerated: Boolean; const AConfig: string = ''; ARecursos: PString = nil);

{ Los <nombre>.sdk que el IDE tiene registrados para una plataforma. Expuesto
  porque delphi_config lo necesita para validar el SDK que se fija en un
  proyecto: una sola definicion de "que SDK hay", no dos que se desincronizan. }
function SdksDePlataforma(const AVersion, APlat: string): TArray<string>;

{ El SDK que pide el agente, con SU nombre: el de esa lista ('' si no esta).
  El agente solo elige (2an); el build y set-sdk lo escribian cada uno, y
  set-sdk ponia en el .dproj la grafia tecleada (V203 de la 1.23.1). La
  gemela de PerfilDelIde. }
function SdkDelIde(const AVersion, APlat, APedido: string): string;

{ El SDK que fija EL PROYECTO para esa plataforma (PlatformSDK de su
  PropertyGroup), y el que el SDK Manager del IDE tiene por defecto para ella.
  El build lee el primero; delphi_config view, el segundo (y el del proyecto
  con el lector del build, EffectiveProperty). }
function ProyectoDeclaraSdk(const ADproj, APlat, AConfig: string; out ASdk: string): Boolean;
{ Las bibliotecas que el enlazador dice que no encuentra (-lX), cada una una vez,
  por SU texto: "cannot find -lX" (el ld de GNU, Delphi 13.1) y "unable to find
  library -lX" (lld, Delphi 13.2: medido en la VM el 8-nov-2026, informe
  ARNES-002 de Hermes). EL lector, el del disparo del completado y el de
  CompletaEnlacesDev: leian cada uno solo la forma de GNU, y en la 13.2 un
  sysroot sin libz.so no se completaba nunca. La salida del enlazador no tiene
  otro juez: esta es su gramatica, una. }
function LibreriasQueNoEncuentra(const AOutput: string): TArray<string>;
{ La primera cita ('...') que sigue al codigo de dcc ACodigo en ALinea (la unidad
  de un F2613, el fichero de un F1026, la unit de un W1033), o '' si el codigo de
  la linea -por EL juez, CodigoDelCompilador- no es ese. missingUnits y el lector
  de W1033 lo buscaban cada uno con su regex, sin limite de palabra, con los dos
  puntos opcionales y sin mayusculas: una carpeta F2613Demo en la ruta de un
  error daba una unidad que no faltaba (F1-1 de la 1.29). }
function CitaTrasElCodigo(const ALinea, ACodigo: string): string;
{ Si ALinea es un mensaje de dcc que msbuild NO clasifico: el codigo en la forma
  de dcc ("Error: E2065 texto", sin dos puntos tras el codigo) y sin la de
  msbuild ("error E2065: texto"). Pasa cuando dcc corta el principio de la linea
  -la ruta y el numero- y la tarea de msbuild ya no la reconoce (C3 de la 1.29.2;
  medido el 13-nov-2026: corte en el caracter 128). El lector de
  MensajesSinClasificar, expuesto para sus tests. }
function EsMensajeSinClasificar(const ALinea: string): Boolean;
{ Una linea de dcc o de msbuild en sus partes, por EL lector de sus dos formas (PosicionDelCodigo): el codigo, el
  fichero que nombra ('' si ninguno), su linea (1-based; 0 si no la dice) y el texto que sigue al codigo. False si
  la linea no lleva codigo. Con ella lee el juez de un rename lo que dice dcc lanzado sin msbuild
  (Lsp.JuezCompilador, 1.38), y de ella sale FicheroDelMensaje. }
function PartesDelMensaje(const ALinea: string; out ACodigo, AFichero, ATexto: string; out ANumero: Integer): Boolean;
function SdkPorDefectoDelIde(const AVersion, APlat: string): string;
{ El SDK que toma un build de APlat cuyo proyecto no fija ninguno: el de por defecto del IDE si su
  fichero esta (AEsElDelIde), el de su nombre de siempre (Linux64.sdk) o el unico que hay; '' si ninguno,
  o si hay varios y nadie eligio. EL de build y el que ensena view, que solo miraba el primero y decia
  que no habia SDK con uno puesto (C3 de cierre-1-37-0). }
function SdkQueTomaElBuild(const AVersion, APlat: string; out AEsElDelIde: Boolean): string;
{ ...y el perfil que el IDE tiene para esa plataforma: UNO para todos sus
  proyectos (el IDE no guarda un perfil por proyecto) }
function PerfilPorDefectoDelIde(const AVersion, APlat: string): string;

{ Lanza ACmdLine FUERA del job object de la llamada y espera a que el proceso
  lanzado termine (hasta ATimeoutMs), sin capturar nada. Solo para demonios
  que deben sobrevivir a la llamada: el servidor de adb (`adb start-server`
  deja un demonio en el puerto 5037 y sale). Dentro del job, KILL_ON_JOB_CLOSE
  lo mataba al acabar la llamada y cada conexion wifi se perdia entre una
  llamada y la siguiente (medido 2026-09-23, G.23 de Hermes). True si el
  lanzador termino a tiempo. }
function RunDetached(const ACmdLine: string; ATimeoutMs: Integer): Boolean;

function RunCaptured(const ACmdLine: string; ATimeoutMs: Integer;
  out AExitCode: Cardinal): string;

{ Lo que hacer cuando paclient no reconoce el otro lado, leido de su propia
  salida: "Platform Assistant Server version mismatch - expecting version
  'X'" (el PAServer de ese host:puerto es el de otro Delphi: una maquina
  puede tener uno por Delphi, cada uno en su puerto - el Zorin de David, la
  13.1 y la 13.2) o "Profile platform (A) does not match remote/host machine
  platform (B)". '' si no dice ninguna. Los textos de paclient, leidos de
  su recurso (paclientcore370): no llevan codigo, solo estan en ingles (el
  IDE no trae paclient traducido) y son iguales en 37.1.10.6 y 37.2.11.2
  (medido el 2-nov-2026); test_paclient_ajeno los saca del paclient
  instalado, asi que un texto nuevo la pone roja. Lo usan el helper de paclient
  (Lsp.RemoteRun.Paclient) y el deploy, que lanza paclient por la tarea
  PAClient de msbuild. }
function AvisoDePaclient(const ASalida: string): string;

{ Same, with an explicit working directory ('' = inherit). APagina: en que
  pagina escribe el hijo lo que no es UTF-8 (TPaginaDelHijo). }
function RunCapturedIn(const ACmdLine, AWorkDir: string; ATimeoutMs: Integer;
  out AExitCode: Cardinal; const AEntorno: string = '';
  APagina: TPaginaDelHijo = phConsola): string;

{ ...y lo que escribe un hijo cuya salida no es texto (una imagen), byte a byte. ACortado:
  si se le mato por su plazo. }
function RunCapturedBytes(const ACmdLine: string; ATimeoutMs: Integer;
  out AExitCode: Cardinal; out ACortado: Boolean): TArray<Byte>;
{ Lo que escribio un hijo en su tuberia, como texto, segun en que pagina escribe lo que no
  es UTF-8. No falla nunca: lo que no es texto en ninguna sale letra a letra. }
function DecodificaHijo(const ABytes: TArray<Byte>; APagina: TPaginaDelHijo): string;

{ Como RunCapturedIn, pero DENTRO del contenedor AC (Lsp.Sandbox), que ya
  tiene su carpeta preparada: AWorkDir. Falla cerrado: si Windows no lo lanza
  dentro, NO se lanza fuera - EOSError con el codigo de Windows (hasta la
  1.10 un lanzamiento a integridad baja que fallaba se repetia SIN jaula y
  solo lo avisaba sandboxed=false). ATimedOut dice si se le mato por tiempo:
  sin eso un proceso muerto era igual que uno que fallaba al instante, mismo
  exitCode 1 y salida vacia (medido 2026-08-25). AEntorno, si va, el bloque
  entero del hijo (Lsp.Sandbox.EntornoSinConfiguracion). El job del contenedor
  lleva los topes del codigo ajeno (memoria de todos sus procesos juntos y
  CPU); ATopeAlcanzado, si va: el de memoria, en bytes, si un proceso suyo
  choco con el (lo dice Windows), 0 si no. }
function RunCapturedEnContenedor(const ACmdLine, AWorkDir: string;
  const AC: TContenedor; ATimeoutMs: Integer; out AExitCode: Cardinal;
  out ATimedOut: Boolean; APagina: TPaginaDelHijo = phConsola;
  const AEntorno: string = ''; ATopeAlcanzado: PUInt64 = nil): string;

type
  { UN proceso en su contenedor que atiende PETICIONES por su entrada, una por
    linea, y vive entre llamadas: el juez vivo de los forms (P3 de la 1.32.0;
    medido en un form FMX de 180 KB: de cada juicio, el ayudante entero eran
    1,0-2,4 s y el form 0,6). Se lanza y se confina como RunCore - suspendido,
    dentro del Job del codigo ajeno, sin cuadros de error, en EnterSpawn - y
    hereda solo sus tuberias. Atiende una peticion a la vez: quien lo usa lo toma
    de su conjunto (Lsp.FormRender). Su stderr no va a ninguna parte: un texto de
    uso que se quedara en su bufer se colaria en la respuesta siguiente. El
    contenedor es de quien lo lanzo, que lo borra con el proceso ya muerto (Free
    antes). }
  TProcesoVivo = class
  private
    FJob, FPuerto, FProceso, FHilo, FEscribe, FLee: THandle;
    FPid, FTid: Cardinal;
    FCmd: string;
    FMuerto: Boolean;
    FPeticiones: Integer;
    FCodigoDeSalida: Cardinal; // el suyo, cuando ya murio (Entierra)
    // lo cierra todo como RunCore: muerto (o matado, AMatar), su arbol, su Job y lo
    // que dejaron en la tabla de atomos de la sesion
    procedure Entierra(AMatar: Boolean);
  public
    { Lanza ACmdLine dentro de AC con AWorkDir (una carpeta que el contenedor lee)
      y AEntorno. Lanza lo que lanza RunCore si no se puede: ETestNoConfinado sin
      su Job, EOSError si Windows no lo lanza. }
    constructor Create(const ACmdLine, AWorkDir: string; const AC: TContenedor;
      const AEntorno: string);
    { Manda ALinea (con su salto, en UTF-8) y lee hasta la linea que empiece por
      AFin, hasta que el proceso muera o hasta ATimeoutMs (entonces lo mata:
      AVencido). ASalida: lo que escribio, sin la linea AFin (DecodificaHijo,
      phConsola); ACodigo: el numero de AFin o, si murio, su codigo de salida.
      True si contesto entero; False si murio o se le mato: ya no sirve. }
    function Pide(const ALinea, AFin: string; ATimeoutMs: Integer; out ASalida: string;
      out ACodigo: Cardinal; out AVencido: Boolean): Boolean;
    function Vivo: Boolean;
    { Cuantas peticiones lleva contestadas }
    property Peticiones: Integer read FPeticiones;
    { Cierra su entrada y espera a que salga SOLO (finaliza: sus atomos se van con
      el); si no sale en ESPERA_SALIDA_MS, lo mata y borra lo que dejo. }
    destructor Destroy; override;
  end;

{ Si un Deploy fallido es el fallo de la cadena de Android de RAD Studio en red
  (BUILD-083): todos sus errores, de un fichero de <ARootDir>\bin y con uno de los
  codigos del azar. En el interface por su prueba unitaria: B1 de test_android_red_1301
  ya no mide un error de la cadena con OTRO codigo (revisor de baterias de la 1.35) }
function FalloAlAzarDeAndroid(AErrors: TJSONArray; const ARootDir: string): Boolean;

// La negativa (LSP-065, a nombre de ATool) si uno de AFicheros mete, por un {$I}, un fichero que esta sesion no puede
// leer; '' si no. El motor lo abre como dcc, y completion, signature y symbols contestan nombres y VALORES sin decir
// de donde: un {$I ..\..\fuera\x.ini} de una unidad del agente daba el valor de sus claves (revisor de la 1.38,
// medido, tambien en la 1.37). EL juez es el de la puerta del build (DirectivasDenegadas), con sus anidados y su
// search path (ABusqueda); solo los {$I}: un recurso no lo abre el motor.
function IncludeDeFuera(const AFicheros, ABusqueda: TArray<string>; const ACarpetaDelBuild, ATool: string): string;

implementation

uses
  Lsp.Busqueda,
  System.Classes,
  System.IOUtils,
  System.Win.Registry,
  System.Character, // el juez de que es un blanco, para los trozos de un .cfg
  Winapi.Windows,
  MCPServer.Logger,
  Lsp.Discovery,
  Lsp.Guard,
  Lsp.Dproj,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.SyncObjs,
  System.Diagnostics,
  Lsp.Puertas,
  Lsp.Texts,
  Lsp.ErrorMode,
  Lsp.MemoriaDeLaLlamada, // VaPor
  Lsp.PackageMap,
  Lsp.ProjectUnits,
  Lsp.ProcessLaunch,
  Lsp.Regex,
  Lsp.References, // SkipIdeArtifacts: lo que no es fuente de nadie (papelera, salidas)
  Lsp.Casa,
  Lsp.Settings,
  Lsp.Lugares,
  Lsp.Codificacion,
  Lsp.AtomosRtl,
  Lsp.Styles, // RcLecturasDenegadas: EL juez del .rc (el de delphi_styles build)
  Lsp.NetDrives,
  Lsp.Rutas,
  Lsp.NombresDeTrabajo,
  Lsp.Listas,
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.JuecesDeArgumentos,
  Lsp.Pascal,
  Lsp.RemoteRun,
  Lsp.TextoDelNodo;

var
  // Serializes every msbuild the server runs (see RunMsBuild). Un monitor: sabe esperar con plazo, que es como
  // espera su turno una compilacion aparte
  GBuildLock: TObject;

function RunDetached(const ACmdLine: string; ATimeoutMs: Integer): Boolean;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Cmd: string;
begin
  Result := False;
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  SI.dwFlags := STARTF_USESHOWWINDOW;
  SI.wShowWindow := SW_HIDE;
  Cmd := ACmdLine;
  // Sin job: ese es el punto. BREAKAWAY por si el propio servidor corriera
  // dentro de uno (el SCM no lo hace); si el job padre no lo permite, sin el.
  // El entorno, el de un hijo (EntornoDelHijo): el demonio de adb vive mas que
  // la peticion y heredaba el token (colaterales de A1 de la 1.27). Por EL
  // lanzador de la casa (Lsp.ProcessLaunch): sin handles, sin heredar nada, como
  // estaba; era el unico CreateProcess crudo fuera de el (E4 de la 1.35)
  var Entorno := EntornoDelHijo;
  if not CreateProcessConHandles(Cmd, nil,
    CREATE_NO_WINDOW or CREATE_SUSPENDED or CREATE_BREAKAWAY_FROM_JOB or CREATE_UNICODE_ENVIRONMENT,
    PChar(Entorno), SI, PI) then
    if not CreateProcessConHandles(Cmd, nil,
      CREATE_NO_WINDOW or CREATE_SUSPENDED or CREATE_UNICODE_ENVIRONMENT, PChar(Entorno), SI, PI) then
      Exit;
  // Suspendido hasta decirle que no abra nunca un cuadro de error
  // (Lsp.ErrorMode): lo que se lanza aqui vive mas que la peticion - el
  // demonio de adb, que hereda el modo - y nadie le contestaria
  NoErrorDialogs(PI.hProcess);
  ResumeThread(PI.hThread);
  try
    Result := WaitForSingleObject(PI.hProcess, ATimeoutMs) = WAIT_OBJECT_0;
  finally
    CloseHandle(PI.hThread);
    CloseHandle(PI.hProcess);
  end;
end;

function RunCaptured(const ACmdLine: string; ATimeoutMs: Integer;
  out AExitCode: DWORD): string;
begin
  Result := RunCapturedIn(ACmdLine, '', ATimeoutMs, AExitCode);
end;

{ A Job Object that confines a launched process TREE. What it guarantees:
  - kill-on-close: when we close the job, the whole tree dies - no orphaned
    compiler/child processes survive a timeout or the server shutdown
    (measured concern B0b: build spawns cmd->msbuild->dcc);
  - a process count cap (fork-bomb protection) and a per-process memory cap
    (runaway protection);
  - UI restrictions: the tree cannot change system-wide settings, exit
    Windows, or touch the display.
  It does NOT sandbox the filesystem - a compiled program can still write
  wherever the service account can. True per-directory confinement
  (AppContainer / a restricted token) is a separate, larger step; the jail
  plus this Job Object bound the DAMAGE, not the file access. }
{$IF not declared(JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE)}
const
  JOB_OBJECT_LIMIT_ACTIVE_PROCESS = $00000008;
  JOB_OBJECT_LIMIT_PROCESS_MEMORY = $00000100;
  JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = $00002000;
  JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION = $00000400;
  JOB_OBJECT_UILIMIT_EXITWINDOWS = $00000080;
  JOB_OBJECT_UILIMIT_SYSTEMPARAMETERS = $00000004;
  JOB_OBJECT_UILIMIT_DISPLAYSETTINGS = $00000010;
  JobObjectExtendedLimitInformation = 9;
  JobObjectBasicUIRestrictions = 4;
{$ENDIF}

const
  // el tope de procesos de un job (contra una bomba de procesos), y el tamano
  // de la lista de los suyos que se le pide (ProcesosDelJob)
  TOPE_PROCESOS_DEL_JOB = 128;
  // el tope de memoria de UN proceso del job, el de siempre: 3 GB como
  // constante hexadecimal (la forma aritmetica desbordaba dcc32: abajo)
  TOPE_MEMORIA_POR_PROCESO = $C0000000;

{ El tope de memoria de TODO el job del codigo ajeno (un test, un render, el
  brcc32 de un .rc): la cuarta parte de la memoria fisica de esta maquina, la
  que dice Windows, y nunca mas que el de un proceso. Hasta la 1.29.1 solo
  estaba el de cada proceso (3 GB, con 128 procesos): un test podia llevarse
  la maquina, que es la del IDE, la del servidor y la de los demas agentes (B6
  de cierre-final-1-29-1). Medido el 10-nov-2026 en una de 8 GB: la suite
  unitaria del servidor, 32 MB de pico; un render con 110 paquetes, 170 MB. }
function TopeDeMemoriaDelJob: UInt64;
var
  M: TMemoryStatusEx;
begin
  Result := TOPE_MEMORIA_POR_PROCESO;
  FillChar(M, SizeOf(M), 0);
  M.dwLength := SizeOf(M);
  if GlobalMemoryStatusEx(M) and (M.ullTotalPhys div 4 < Result) then
    Result := M.ullTotalPhys div 4;
end;

{ La parte de la CPU que puede usar el job del codigo ajeno, en ciclos por
  cada 10.000 (la unidad de Windows): toda menos la de un procesador logico,
  para que el servidor, el IDE y los demas agentes sigan contestando mientras
  un test gira en todos los nucleos. 0 = sin tope: con un solo procesador no
  hay uno que dejar libre. }
function CuotaDeCpuDelJob: DWORD;
begin
  if CPUCount <= 1 then
    Exit(0);
  Result := DWORD(10000 * (CPUCount - 1) div CPUCount);
end;

{ AAjeno: el job del codigo que no es nuestro ni del toolchain (el del
  contenedor), con sus topes de memoria total y de CPU }
function CreateConfinedJob(AAjeno: Boolean): THandle;
var
  // los registros de Windows, como los declara la RTL (Winapi.Windows): aqui
  // habia copias propias, con un comentario que decia que no los declaraba
  Ext: TJobObjectExtendedLimitInformation;
  Ui: TJobObjectBasicUIRestrictions;
  Cpu: TJobObjectCPURateControlInformation;
begin
  Result := CreateJobObject(nil, nil);
  if Result = 0 then
    Exit;
  FillChar(Ext, SizeOf(Ext), 0);
  Ext.BasicLimitInformation.LimitFlags :=
    JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE or
    JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION or
    JOB_OBJECT_LIMIT_ACTIVE_PROCESS or
    JOB_OBJECT_LIMIT_PROCESS_MEMORY;
  Ext.BasicLimitInformation.ActiveProcessLimit := TOPE_PROCESOS_DEL_JOB;
  // 3 GB/process as a plain hex constant: the arithmetic form
  // NativeUInt(3)*1024*1024*1024 overflowed dcc32's SIGNED 32-bit constant
  // evaluation (E2099) even though $C0000000 fits NativeUInt fine - the
  // first external user issue (GitHub #1, limelect, Delphi 13 Win32 Debug).
  Ext.ProcessMemoryLimit := NativeUInt(TOPE_MEMORIA_POR_PROCESO);
  // el del codigo ajeno, ademas, para TODOS sus procesos juntos, y su CPU
  FillChar(Cpu, SizeOf(Cpu), 0);
  if AAjeno then
  begin
    Ext.BasicLimitInformation.LimitFlags := Ext.BasicLimitInformation.LimitFlags or
      JOB_OBJECT_LIMIT_JOB_MEMORY;
    Ext.JobMemoryLimit := NativeUInt(TopeDeMemoriaDelJob);
    Cpu.CpuRate := CuotaDeCpuDelJob;
    if Cpu.CpuRate > 0 then
      Cpu.ControlFlags := JOB_OBJECT_CPU_RATE_CONTROL_ENABLE or JOB_OBJECT_CPU_RATE_CONTROL_HARD_CAP;
  end;
  Ui.UIRestrictionsClass := JOB_OBJECT_UILIMIT_EXITWINDOWS or
    JOB_OBJECT_UILIMIT_SYSTEMPARAMETERS or JOB_OBJECT_UILIMIT_DISPLAYSETTINGS;
  // Un job sin sus limites no confina nada (ni kill-on-close, ni el tope de
  // memoria, ni el de procesos, ni los del codigo ajeno: su memoria total y su
  // CPU): cuenta como un job que no se pudo crear. Un
  // test no corre (fail-closed, ETestNoConfinado); build y git siguen sin job,
  // como cuando CreateJobObject falla. Se ignoraba lo que devolvia (1.5 de la
  // lista de medidas, V51 de la 1.23; el fallo no se puede provocar sin
  // inyectarlo: el tope de 3 GiB SI se midio, negado dentro y libre fuera)
  if not SetInformationJobObject(Result, JobObjectExtendedLimitInformation, @Ext, SizeOf(Ext)) or
     not SetInformationJobObject(Result, JobObjectBasicUIRestrictions, @Ui, SizeOf(Ui)) or
     ((Cpu.ControlFlags <> 0) and
      not SetInformationJobObject(Result, JobObjectCpuRateControlInformation, @Cpu, SizeOf(Cpu))) then
  begin
    CloseHandle(Result);
    Result := 0;
  end;
end;

type
  // lo unico del job que la RTL no declara: su contabilidad basica
  // (JOBOBJECT_BASIC_ACCOUNTING_INFORMATION). Las funciones si las declara
  // (QueryInformationJobObject, TerminateJobObject): habia copias propias
  TJobAccounting_ = record
    TotalUserTime: Int64;
    TotalKernelTime: Int64;
    ThisPeriodTotalUserTime: Int64;
    ThisPeriodTotalKernelTime: Int64;
    TotalPageFaultCount: DWORD;
    TotalProcesses: DWORD;
    ActiveProcesses: DWORD;
    TotalTerminatedProcesses: DWORD;
  end;

{ Mata el arbol del job y NO vuelve hasta que no queda ninguno vivo (o se agota
  APlazoMs): la foto y el borrado de la copia del test no deben correr con un
  hijo del test aun escribiendo. Para el camino del contenedor. }
procedure EsperaJobVacio(AJob: THandle; APlazoMs: Cardinal);
var
  Info: TJobAccounting_;
  Fin: UInt64;
  RetLen: DWORD;
begin
  if not TerminateJobObject(AJob, 1) then
  begin
    var ErrT := GetLastError; // antes de llamar al log, que lo cambiaria
    try TLogger.Warning(MsgFmt(SL_TEST_JOB_TERMINAR_FMT, [ErrT])); except end;
  end;
  Fin := GetTickCount64 + APlazoMs;
  repeat
    FillChar(Info, SizeOf(Info), 0);
    if not QueryInformationJobObject(AJob,
      JobObjectBasicAccountingInformation, @Info, SizeOf(Info), @RetLen) then
    begin
      var ErrQ := GetLastError;
      try TLogger.Warning(MsgFmt(SL_TEST_JOB_CONSULTAR_FMT, [ErrQ])); except end;
      Exit; // si no se puede preguntar, no colgar la limpieza por ello
    end;
    if Info.ActiveProcesses = 0 then
      Exit;
    Sleep(10);
  until GetTickCount64 >= Fin;
end;

{ El puerto por el que Windows avisa de lo que pasa en el job; aqui, solo de
  que un proceso del codigo ajeno pidio memoria mas alla de su tope: el job se
  la niega y el test ve un "sin memoria" que, sin esto, nadie le explicaba. 0
  si no se pudo: el aviso es para el agente, no confina nada. }
function PuertoDelJob(AJob: THandle): THandle;
var
  A: TJobObjectAssociateCompletionPort;
begin
  Result := CreateIoCompletionPort(INVALID_HANDLE_VALUE, 0, 0, 1);
  if Result = 0 then
    Exit;
  A.CompletionKey := nil;
  A.CompletionPort := Result;
  if not SetInformationJobObject(AJob, JobObjectAssociateCompletionPortInformation, @A, SizeOf(A)) then
  begin
    CloseHandle(Result);
    Result := 0;
  end;
end;

{ Si Windows aviso por APuerto de que un proceso del job choco con un tope de
  memoria (el del job o el de un proceso). Sin esperar: con el arbol del job
  ya muerto, lo que dijo esta en la cola }
function TopeDeMemoriaAlcanzado(APuerto: THandle): Boolean;
var
  Msg: DWORD;
  Clave: ULONG_PTR;
  Ov: POverlapped;
begin
  Result := False;
  while GetQueuedCompletionStatus(APuerto, Msg, Clave, Ov, 0) do
    if (Msg = JOB_OBJECT_MSG_JOB_MEMORY_LIMIT) or (Msg = JOB_OBJECT_MSG_PROCESS_MEMORY_LIMIT) then
      Result := True;
end;

{ Los pids que siguen vivos dentro del job: lo que matara al cerrarse }
function ProcesosDelJob(AJob: THandle): TArray<DWORD>;
type
  TListaDePids = record
    NumberOfAssignedProcesses: DWORD;
    NumberOfProcessIdsInList: DWORD;
    ProcessIdList: array [0 .. TOPE_PROCESOS_DEL_JOB - 1] of ULONG_PTR;
  end;
var
  L: TListaDePids;
  RetLen: DWORD;
begin
  Result := [];
  FillChar(L, SizeOf(L), 0);
  if not QueryInformationJobObject(AJob, JobObjectBasicProcessIdList, @L, SizeOf(L), @RetLen) then
    Exit;
  for var I := 0 to Integer(L.NumberOfProcessIdsInList) - 1 do
    Result := Result + [DWORD(L.ProcessIdList[I])];
end;

{ El programa de una linea de mando, solo su nombre, para el log: la linea
  entera puede llevar lo que no se imprime (la URL de un clone con credenciales) }
function ProgramaDe(const ACmdLine: string): string;
var
  S: string;
  Fin: Integer;
begin
  S := ACmdLine.TrimLeft;
  if S.StartsWith('"') then
  begin
    Fin := S.IndexOf('"', 1);
    if Fin < 0 then
      Fin := S.Length;
    S := S.Substring(1, Fin - 1);
  end
  else
  begin
    Fin := S.IndexOf(' ');
    if Fin >= 0 then
      S := S.Substring(0, Fin);
  end;
  Result := TPath.GetFileName(S);
end;

{ Fuera de RunCore para que phPorLinea decodifique cada linea con la regla de phAnsi. }
function DecodificaHijo(const ABytes: TArray<Byte>; APagina: TPaginaDelHijo): string;
begin
  // phPorLinea: cada linea por su cuenta, con su salto. Una secuencia UTF-8
  // nunca lleva un byte 10, asi que partir por el no rompe ninguna
  if APagina = phPorLinea then
  begin
    var SB := TStringBuilder.Create;
    try
      var Ini := 0;
      while Ini <= High(ABytes) do
      begin
        var Fin := Ini;
        while (Fin < High(ABytes)) and (ABytes[Fin] <> 10) do
          Inc(Fin);
        SB.Append(DecodificaHijo(Copy(ABytes, Ini, Fin - Ini + 1), phAnsi));
        Ini := Fin + 1;
      end;
      Result := SB.ToString;
    finally
      SB.Free;
    end;
    Exit;
  end;
  // git and modern tools emit UTF-8 (measured mojibake in remote field
  // test: "AÃ±ade" for "Añade"); compilers emit OEM. Strictly valid UTF-8
  // with high bytes IS UTF-8; anything else is the console codepage.
  //
  // NOT TEncoding.ANSI: a child writing to a pipe is still a console program
  // and encodes in the console OUTPUT codepage (850 here), not in the ANSI
  // one (1252). They differ exactly on the accented letters, so decoding as
  // ANSI turned MSBuild's "raiz"/"linea"/"posicion" into "ra¡z"/"l¡nea"/
  // "posici¢n" - measured 2026-09-20. Asked to Windows, never hardcoded:
  // another machine has another codepage.
  // UTF-8 por EL juez de la casa (Lsp.Codificacion.ValidUtf8, el de la RTL),
  // con algun byte alto: lo puro ASCII va por la pagina, que lo lee igual. Aqui
  // habia un juez propio, que miraba solo la FORMA de las secuencias y daba por
  // UTF-8 los sustitutos CESU-8 y las sobrelargas del "modified UTF-8" de las
  // herramientas Java/Android (adb, gradle); el decodificador los rechazaba y
  // se caia a la pagina (V106 de la 1.23.1). El juez ya no los da por UTF-8
  if HayByteAlto(ABytes) and ValidUtf8(ABytes, 0) then
    try
      Exit(TEncoding.UTF8.GetString(ABytes));
    except
      // segunda barrera: si aun asi no se deja decodificar, se cae a la rama
      // de la pagina, que tiene la red byte a byte que no puede fallar
    end;
  begin
    var Cp: Cardinal;
    if APagina = phAnsi then
      // un programa de Delphi a una tuberia, o una linea de git
      // (TPaginaDelHijo): EL lector de la ANSI de la maquina
      Cp := PaginaAnsi
    else
    begin
      Cp := GetConsoleOutputCP;
      if Cp = 0 then
        Cp := GetOEMCP; // tray and service have no console: ask the machine
    end;
    var Enc := TEncoding.GetEncoding(Cp);
    try
      try
        Result := Enc.GetString(ABytes);
      except
        // DECODIFICAR NO PUEDE MATAR LA LLAMADA. Windows rechaza una
        // secuencia que esa pagina de codigos no sabe representar y Delphi la
        // convierte en "No mapping for the Unicode character exists in the
        // target multi-byte code page", que sale al agente como "Error
        // executing tool" - o sea, en las reglas de este servidor, "me he
        // roto por dentro". Y no se ha roto nada: solo que un programa hijo
        // escribio algo que no era ni UTF-8 valido ni de la consola (un
        // titulo de ventana con un emoji, por ejemplo).
        //
        // Medido el 2026-09-21: delphi_desktop dejo de funcionar ENTERO -
        // hasta command=status- segun lo que hubiera en la pantalla del
        // operador, y lo mismo le podia pasar a delphi_build, delphi_git,
        // delphi_test, delphi_adb y delphi_paserver, que capturan por aqui.
        // Perder un acento es un defecto; perder la salida de una
        // compilacion es otra cosa.
        //
        // La vuelta atras es byte a byte y no puede fallar: cada byte se lee
        // como su punto de codigo latin-1. Lo que no sea ASCII saldra raro,
        // pero saldra - y los errores del compilador, que es lo que importa,
        // son ASCII.
        Result := '';
        SetLength(Result, Length(ABytes));
        for var K := 0 to High(ABytes) do
          Result[K + 1] := Char(ABytes[K]);
      end;
    finally
      Enc.Free; // GetEncoding returns a new object, not a singleton
    end;
  end;
end;

const
  // lo que se espera a que el hijo acabe de salir una vez leida su salida, y a
  // su hilo principal (o a uno matado por su plazo): plazos de cierre, no de
  // trabajo (eran cuatro literales: C30 de la 1.28). Los de RunCore y los del
  // proceso vivo (TProcesoVivo)
  ESPERA_SALIDA_MS = 10000;
  ESPERA_CIERRE_MS = 5000;

const
  // lo que se guarda de la salida de un hijo CONFINADO (RunCore): su principio y su final
  // (la cabeza, holgada: el ayudante de una vez devuelve el form escrito entero)
  CABEZA_DEL_CONFINADO = 16 * 1024 * 1024;
  COLA_DEL_CONFINADO = 16 * 1024 * 1024;

  // lo que cabe en el tubo por el que un hijo nos da su salida (RunCore, TProcesoVivo). Con el
  // de Windows por defecto (4 KB) se quedaba parado, con el tubo lleno, hasta la siguiente vuelta
  // de nuestro sondeo (50 ms): un formulario de 900 KB tardaba de 1,2 a 4,5 s en llegar en CADA
  // carga, y asi 0,06 (medido el 30-dic-2026)
  TUBO_DEL_HIJO = 1024 * 1024;

{ Lo que escribio, en bytes: quien lo quiere como texto lo pasa por DecodificaHijo. }
function RunCore(const ACmdLine, AWorkDir: string; ATimeoutMs: Integer;
  AContenedor: PContenedor; out AExitCode: Cardinal;
  out ATimedOut: Boolean; const AEntorno: string = '';
  ATopeAlcanzado: PUInt64 = nil): TBytes;
var
  SA: TSecurityAttributes;
  ReadH, WriteH: THandle;
  SI: TStartupInfo;
  PI: TProcessInformation;
  Buffer: array [0 .. 65535] of Byte;
  BytesRead, Avail: DWORD;
  Bytes: TBytes;
  Cmd: string;
  Deadline: UInt64;
  Launched: Boolean;
  Job: THandle; // declared here: it outlives the launch block below
  Puerto: THandle; // el aviso del tope de memoria del codigo ajeno (PuertoDelJob)
  Matado: Boolean; // por plazo: sus atomos se limpian al cerrar sus handles
  // lo que pasa de CABEZA_DEL_CONFINADO, de un hijo confinado: su final
  Cola: TBytes;
  Recortado: Boolean;
  Tirado: Boolean; // ...y algo de entre la cabeza y la cola se tiro: solo entonces '...'

  // lo leido del tubo, al final de lo que lleva. De un hijo CONFINADO (codigo del
  // agente: delphi_test, el ayudante) su principio y su final, como la salida de
  // remote-run (V80 de la 1.23.1): sin tope, un test que escribe sin parar llevaba
  // GB al proceso del servicio, que no limita el job del hijo (revisor de build de
  // la 1.35). La de msbuild no se toca: de ella se leen sus errores
  procedure Guarda(ALeidos: DWORD);
  begin
    // (una vez recortado, TODO va a la cola: un trozo pequeno que aun cabia volvia a la cabeza,
    // fuera de su orden; L5 de la revision 3 de la 1.35)
    if (AContenedor <> nil) and (Recortado or (Length(Bytes) + Integer(ALeidos) > CABEZA_DEL_CONFINADO)) then
    begin
      Recortado := True;
      var PrevC := Length(Cola);
      SetLength(Cola, PrevC + Integer(ALeidos));
      Move(Buffer[0], Cola[PrevC], ALeidos);
      // la cola, como mucho el doble de lo que se guarda: se tira su principio
      if Length(Cola) > 2 * COLA_DEL_CONFINADO then
      begin
        Cola := Copy(Cola, Length(Cola) - COLA_DEL_CONFINADO, COLA_DEL_CONFINADO);
        Tirado := True;
      end;
      Exit;
    end;
    var Prev := Length(Bytes);
    SetLength(Bytes, Prev + Integer(ALeidos));
    Move(Buffer[0], Bytes[Prev], ALeidos);
  end;

begin
  Matado := False;
  Puerto := 0;
  Cola := nil;
  Recortado := False;
  Tirado := False;
  if ATopeAlcanzado <> nil then
    ATopeAlcanzado^ := 0;
  // From the pipe to the closing of the child's end, nobody else launches:
  // another child would take this end with it (see Lsp.Sandbox, 2026-09-29).
  EnterSpawn;
  try
  FillChar(SA, SizeOf(SA), 0);
  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;
  if not CreatePipe(ReadH, WriteH, @SA, TUBO_DEL_HIJO) then
    raise Exception.Create(MsgText(SE_BUILD_CREATEPIPE_FAILED));
  SetHandleInformation(ReadH, HANDLE_FLAG_INHERIT, 0);

  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  SI.dwFlags := STARTF_USESTDHANDLES;
  SI.hStdOutput := WriteH;
  SI.hStdError := WriteH;
  SI.hStdInput := 0;

  Cmd := ACmdLine;
  UniqueString(Cmd);
  FillChar(PI, SizeOf(PI), 0);
  var WorkDirPtr: PChar := nil;
  if AWorkDir <> '' then
    WorkDirPtr := PChar(AWorkDir);
  // Create SUSPENDED so we can put the process into a confining Job Object
  // BEFORE it runs (otherwise a fast child could spawn a grandchild that
  // escapes the job). Then resume.
  Job := CreateConfinedJob(AContenedor <> nil);
  // Con contenedor el job es OBLIGATORIO: sin el no se corre (fail-closed).
  // Para build/git es best-effort (es el toolchain de confianza).
  if (AContenedor <> nil) and (Job = 0) then
  begin
    CloseHandle(ReadH);
    CloseHandle(WriteH);
    raise ETestNoConfinado.Create(MsgText(SR_TEST_SIN_JAULA));
  end;
  // Con contenedor, DENTRO o nada (Lsp.Sandbox): no hay vuelta a un
  // lanzamiento normal. Hasta la 1.10, si la jaula fallaba el test corria
  // sin ella y solo lo decia sandboxed=false.
  if AContenedor <> nil then
    Launched := CreateProcessEnContenedor(AContenedor^, Cmd, WorkDirPtr,
      CREATE_NO_WINDOW or CREATE_SUSPENDED, SI, PI, AEntorno)
  else
  begin
    // sin entorno dado, el del servidor SIN su configuracion (EntornoDelHijo):
    // paclient, adb y reg.exe heredaban el token (colaterales de A1 de la 1.27)
    var Entorno := EntornoDelHijo(AEntorno);
    Launched := CreateProcessConHandles(Cmd, WorkDirPtr,
      CREATE_NO_WINDOW or CREATE_SUSPENDED or CREATE_UNICODE_ENVIRONMENT, PChar(Entorno), SI, PI);
  end;
  if not Launched then
  begin
    // What Windows said, read before anything else is called, and CARRIED
    // by the exception: EOSError.ErrorCode is how a caller tells "the
    // program is not there" (2) from the rest - delphi_git on a server
    // with no git (GIT-050). Its message is the one it always had; where
    // a tool prints the class too (delphi_styles: SYS-009) it reads
    // EOSError, and delphi_test answers it with its own tag (TEST-027).
    var LaunchError := GetLastError;
    if Job <> 0 then CloseHandle(Job);
    CloseHandle(ReadH);
    CloseHandle(WriteH);
    var NotLaunched := EOSError.Create(MsgFmt(SE_BUILD_CREATEPROCESS_FAILED_FMT, [LaunchError]));
    NotLaunched.ErrorCode := LaunchError;
    raise NotLaunched;
  end;
  if AContenedor <> nil then
  begin
    // el proceso esta SUSPENDED: si no se puede confinar en el job, se mata
    // sin haber ejecutado nada y se falla cerrado - nunca corre fuera del job
    if not AssignProcessToJobObject(Job, PI.hProcess) then
    begin
      TerminateProcess(PI.hProcess, 1);
      CloseHandle(PI.hThread);
      CloseHandle(PI.hProcess);
      CloseHandle(Job);
      CloseHandle(ReadH);
      CloseHandle(WriteH);
      raise ETestNoConfinado.Create(MsgText(SR_TEST_SIN_JAULA));
    end;
    // y por donde avisa Windows de su tope de memoria: antes de que corra
    // (suspendido, aun no ha pedido nada)
    Puerto := PuertoDelJob(Job);
  end
  else if Job <> 0 then
    AssignProcessToJobObject(Job, PI.hProcess);
  NoErrorDialogs(PI.hProcess); // msbuild, git, a test exe: none may wait behind a dialog (Lsp.ErrorMode)
  ResumeThread(PI.hThread);
  CloseHandle(WriteH); // ours no more; EOF arrives when the child exits
  finally
    LeaveSpawn;
  end;

  SetLength(Bytes, 0);
  Deadline := GetTickCount64 + UInt64(ATimeoutMs);
  try
    // Drain the pipe by POLLING, never a blocking ReadFile: a child that
    // hangs WITHOUT producing output would block ReadFile forever and the
    // deadline check would never run (measured concern in third-party
    // review). PeekNamedPipe tells us if there is data before we read, so the
    // timeout is honoured even on a silent hang.
    var TimedOut := False;
    repeat
      Avail := 0;
      if not PeekNamedPipe(ReadH, nil, 0, nil, @Avail, nil) then
        Break; // write end closed -> child exited, EOF
      if Avail > 0 then
      begin
        if not ReadFile(ReadH, Buffer, SizeOf(Buffer), BytesRead, nil) then
          Break;
        if BytesRead = 0 then
          Break;
        Guarda(BytesRead);
      end
      else
      begin
        // no data right now: has the process finished, or timed out? Hasta el
        // plazo y no mas: con un sondeo fijo de 50 ms un plazo mas corto se
        // cumplia tarde, y un run de 55 ms pasaba con timeoutms=1 (medido)
        var Resta: UInt64 := 0;
        var Ahora := GetTickCount64;
        if Ahora < Deadline then
          Resta := Deadline - Ahora;
        if Resta > 50 then
          Resta := 50;
        if WaitForSingleObject(PI.hProcess, DWORD(Resta)) = WAIT_OBJECT_0 then
        begin
          // drain whatever is still buffered, then stop
          if PeekNamedPipe(ReadH, nil, 0, nil, @Avail, nil) and (Avail = 0) then
            Break;
        end;
      end;
      if GetTickCount64 >= Deadline then // (con >, en el tic justo el sondeo de 0 ms giraba en vacio)
      begin
        // cortado por tiempo es MATADO: lo que ya acabo solo (lo que queda en el
        // tubo es de antes, o de un nieto que el job matara) no se da por
        // cortado. Se marcaba igual, y delphi_test contestaba result=timeout con
        // el exitCode 0 de un run que habia acabado bien (medido el 23-oct-2026:
        // 10 de 10 con timeoutms=1 y un exe de 54 ms)
        // (y matado de verdad: uno que ya estaba saliendo no se deja matar, y
        // su exitCode es el suyo - medido, 1 de 10 con timeoutms=1)
        if (WaitForSingleObject(PI.hProcess, 0) = WAIT_TIMEOUT) and
           TerminateProcess(PI.hProcess, 1) then
        begin
          TimedOut := True;
          Matado := True;
          Break;
        end;
        // ...y lo que acabo solo se lee ENTERO: lo suyo cabe en el tubo (no pudo
        // acabar con una escritura esperando). Se dejaba de leer al vencer el
        // plazo, y su run salia no-tests (medido). Lo que hay AHORA, no lo que
        // un nieto siga escribiendo: a ese lo mata el job
        if PeekNamedPipe(ReadH, nil, 0, nil, @Avail, nil) then
          while Avail > 0 do
          begin
            if not ReadFile(ReadH, Buffer, SizeOf(Buffer), BytesRead, nil) or (BytesRead = 0) then
              Break;
            Guarda(BytesRead);
            if BytesRead >= Avail then
              Avail := 0
            else
              Dec(Avail, BytesRead);
          end;
        Break;
      end;
    until False;
    if not TimedOut then
    begin
      WaitForSingleObject(PI.hProcess, ESPERA_SALIDA_MS);
      // y su hilo, como abajo: lo que dejo se juzga con el hilo terminado
      WaitForSingleObject(PI.hThread, ESPERA_CIERRE_MS);
    end
    else
    begin
      // que muera, el hilo tambien: el proceso se senala antes de que su hilo
      // principal deje de contestar STILL_ACTIVE (medido el 19-oct-2026), y
      // la guarda de Lsp.AtomosRtl lo tomaria por vivo. Sus atomos, abajo
      WaitForSingleObject(PI.hProcess, ESPERA_CIERRE_MS);
      WaitForSingleObject(PI.hThread, ESPERA_CIERRE_MS);
    end;
    if not GetExitCodeProcess(PI.hProcess, AExitCode) then
      AExitCode := DWORD(-1);
    ATimedOut := TimedOut;
  finally
    CloseHandle(ReadH);
    CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread);
    // lo que matamos, lo limpiamos: un hijo VCL/FMX muerto sin finalizar deja
    // sus atomos globales y, llena la tabla de la sesion, Windows no arranca
    // ningun proceso mas (Lsp.AtomosRtl; la maquina se cayo el 18-oct-2026).
    // Con sus handles YA cerrados: un muerto con un handle abierto sigue
    // existiendo para OpenProcess y la guarda lo tomaba por vivo (medido)
    if Matado then
      BorraAtomosDeProceso(PI.dwProcessId, PI.dwThreadId)
    else
    begin
      // ...y lo que acabo POR SU CUENTA sin finalizar: su Job lo mata por una
      // excepcion sin tratar (DIE_ON_UNHANDLED_EXCEPTION), un paquete de diseno
      // revienta dentro del renderizador. Dejaba sus atomos igual que un
      // matado, y aqui solo se limpiaba lo matado (medido el 20-oct-2026: un
      // juez del orden muerto solo, que set tolera, dejo sus tres). Barato
      // para el que finalizo. Queda en el log con su codigo
      var Dejados := BorraAtomosSiLosDejo(PI.dwProcessId, PI.dwThreadId);
      if (Dejados > 0) or (AExitCode >= $C0000000) then
        try TLogger.Warning(MsgFmt(SL_HIJO_SIN_FINALIZAR_FMT,
          [ProgramaDe(ACmdLine), AExitCode, Dejados])); except end;
    end;
    // Closing the job kills any process in the tree still alive (e.g. children
    // orphaned by a timeout): kill-on-close leaves nothing running behind us.
    if Job <> 0 then
    begin
      // ...y lo que el job mata tambien lo limpiamos: de un nieto no sabemos ni
      // el pid ni el hilo, asi que se toman vivos, antes de matarlos (medido el
      // 8-nov-2026: el hijo que lanza un componente dentro del renderizador
      // dejaba sus tres atomos en cada render cortado por plazo). Si la foto
      // falla, el job se cierra igual: un arbol vivo es peor que una fuga
      var Nietos: TArray<TProcesoTomado> := nil;
      try Nietos := TomaProcesosDelJob(Job, ProcesosDelJob(Job)); except Nietos := nil; end;
      // Con contenedor no se vuelve hasta que el arbol del test este muerto:
      // la foto y el borrado de la copia no deben correr con un hijo vivo.
      if AContenedor <> nil then
      begin
        EsperaJobVacio(Job, 5000);
        // y si al test hubo que matarlo, lo que dejo (Lsp.AtomosRtl no toca
        // nada de un pid o un hilo que sigan vivos: si acabo solo, finalizo)
        BorraAtomosDeProceso(PI.dwProcessId, PI.dwThreadId);
      end;
      // con el arbol ya muerto: si choco con su tope de memoria, el tope
      if Puerto <> 0 then
      begin
        if (ATopeAlcanzado <> nil) and TopeDeMemoriaAlcanzado(Puerto) then
          ATopeAlcanzado^ := TopeDeMemoriaDelJob;
        CloseHandle(Puerto);
      end;
      CloseHandle(Job);
      // (y lo que falle al limpiar no le quita al llamador lo que el hijo dijo)
      if Length(Nietos) > 0 then
      try
        var Cuantos := Length(Nietos);
        var DeNietos := BorraAtomosDeLosTomados(Nietos, ESPERA_CIERRE_MS);
        if DeNietos > 0 then
          TLogger.Warning(MsgFmt(SL_NIETOS_SIN_FINALIZAR_FMT,
            [ProgramaDe(ACmdLine), Cuantos, DeNietos]));
      except
      end;
    end;
  end;
  // lo que escribio; recortado, '...' donde falta
  if Recortado then
  begin
    if Length(Cola) > COLA_DEL_CONFINADO then
    begin
      Cola := Copy(Cola, Length(Cola) - COLA_DEL_CONFINADO, COLA_DEL_CONFINADO);
      Tirado := True;
    end;
    // '...' solo donde falta algo: sin nada tirado, la cabeza y la cola son la salida entera
    if Tirado then
      Bytes := Bytes + TEncoding.ASCII.GetBytes(#10'...'#10) + Cola
    else
      Bytes := Bytes + Cola;
  end;
  Result := Bytes;
end;

function AvisoDePaclient(const ASalida: string): string;
var
  M: TMatch;
begin
  Result := '';
  M := TRegEx.Match(ASalida,
    'Platform Assistant Server version mismatch - expecting version ''([^'']*)''',
    [roIgnoreCase]);
  if M.Success then
    Exit(MsgFmt(SN_PACLIENT_OTRO_DELPHI_FMT, [GrupoDe(M, 1)]));
  M := TRegEx.Match(ASalida,
    'Profile platform \(([^)]*)\) does not match remote/host machine platform \(([^)]*)\)',
    [roIgnoreCase]);
  if M.Success then
    Result := MsgFmt(SN_PACLIENT_OTRA_PLATAFORMA_FMT, [GrupoDe(M, 1), GrupoDe(M, 2)]);
end;

function RunCapturedIn(const ACmdLine, AWorkDir: string; ATimeoutMs: Integer;
  out AExitCode: Cardinal; const AEntorno: string; APagina: TPaginaDelHijo): string;
var
  Cortado: Boolean;
begin
  Result := DecodificaHijo(RunCore(ACmdLine, AWorkDir, ATimeoutMs, nil, AExitCode, Cortado, AEntorno), APagina);
  // matado por SU plazo: se dice, detras de lo que escribio. Salia como un "exit 1" mas, y un build de mas
  // de diez minutos, un git o un paclient cortados no se distinguian de un error suyo (E3 de cierre-1-37-0)
  if Cortado then
    AnadeLinea(Result, MsgFmt(SN_PROCESO_CORTADO_FMT, [(ATimeoutMs + 999) div 1000]));
end;

function RunCapturedBytes(const ACmdLine: string; ATimeoutMs: Integer;
  out AExitCode: Cardinal; out ACortado: Boolean): TArray<Byte>;
begin
  Result := TArray<Byte>(RunCore(ACmdLine, '', ATimeoutMs, nil, AExitCode, ACortado));
end;

function RunCapturedEnContenedor(const ACmdLine, AWorkDir: string;
  const AC: TContenedor; ATimeoutMs: Integer; out AExitCode: Cardinal;
  out ATimedOut: Boolean; APagina: TPaginaDelHijo; const AEntorno: string;
  ATopeAlcanzado: PUInt64): string;
var
  Copia: TContenedor;
begin
  Copia := AC; // RunCore lo quiere por puntero, y AC es const
  Result := DecodificaHijo(RunCore(ACmdLine, AWorkDir, ATimeoutMs, @Copia, AExitCode,
    ATimedOut, AEntorno, ATopeAlcanzado), APagina);
end;

{ ---- el proceso vivo (P3 de la 1.32.0) ---- }

constructor TProcesoVivo.Create(const ACmdLine, AWorkDir: string; const AC: TContenedor;
  const AEntorno: string);
var
  SA: TSecurityAttributes;
  SI: TStartupInfo;
  PI: TProcessInformation;
  LeeHijo, EscribeHijo, Nul: THandle;
begin
  inherited Create;
  FCmd := ACmdLine;
  LeeHijo := 0;
  EscribeHijo := 0;
  Nul := INVALID_HANDLE_VALUE;
  // como RunCore: desde las tuberias hasta cerrar los extremos del hijo nadie mas
  // lanza, o otro hijo se llevaria uno (Lsp.Sandbox, 29-sep-2026). Lo que falle aqui
  // lo limpia Destroy, que Delphi llama si el constructor lanza
  EnterSpawn;
  try
    FillChar(SA, SizeOf(SA), 0);
    SA.nLength := SizeOf(SA);
    SA.bInheritHandle := True;
    // su salida (el extremo de leer, nuestro) y su entrada (el de escribir, nuestro)
    if not CreatePipe(FLee, EscribeHijo, @SA, TUBO_DEL_HIJO) or not CreatePipe(LeeHijo, FEscribe, @SA, 0) then
      raise Exception.Create(MsgText(SE_BUILD_CREATEPIPE_FAILED));
    SetHandleInformation(FLee, HANDLE_FLAG_INHERIT, 0);
    SetHandleInformation(FEscribe, HANDLE_FLAG_INHERIT, 0);
    // su stderr, a ninguna parte (el texto de uso se colaria en otra respuesta)
    Nul := NulParaUnHijo;
    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES;
    SI.hStdInput := LeeHijo;
    SI.hStdOutput := EscribeHijo;
    SI.hStdError := (if Nul <> INVALID_HANDLE_VALUE then Nul else 0);
    // el Job del codigo ajeno, OBLIGATORIO: sin el no corre (fail-closed, como RunCore)
    FJob := CreateConfinedJob(True);
    if FJob = 0 then
      raise ETestNoConfinado.Create(MsgText(SR_TEST_SIN_JAULA));
    var Cmd := ACmdLine;
    UniqueString(Cmd);
    FillChar(PI, SizeOf(PI), 0);
    // el entorno del contenedor (sin darlo, EntornoDelContenedor: el del sistema, nunca el de
    // la cuenta del servicio; Z4#2 de la 1.35). Aqui tambien, segunda barrera del lanzador
    var Entorno := AEntorno;
    if Entorno = '' then
      Entorno := EntornoDelContenedor;
    if not CreateProcessEnContenedor(AC, Cmd, PChar(AWorkDir), CREATE_NO_WINDOW or CREATE_SUSPENDED,
      SI, PI, Entorno) then
    begin
      var Error := GetLastError;
      var NoLanzado := EOSError.Create(MsgFmt(SE_BUILD_CREATEPROCESS_FAILED_FMT, [Error]));
      NoLanzado.ErrorCode := Error;
      raise NoLanzado;
    end;
    FProceso := PI.hProcess;
    FHilo := PI.hThread;
    FPid := PI.dwProcessId;
    FTid := PI.dwThreadId;
    // suspendido: dentro de su Job o muerto sin haber corrido nada
    if not AssignProcessToJobObject(FJob, FProceso) then
    begin
      TerminateProcess(FProceso, 1);
      raise ETestNoConfinado.Create(MsgText(SR_TEST_SIN_JAULA));
    end;
    FPuerto := PuertoDelJob(FJob);
    NoErrorDialogs(FProceso);
    ResumeThread(FHilo);
  finally
    // los extremos del hijo: suyos, ya no nuestros
    if LeeHijo <> 0 then
      CloseHandle(LeeHijo);
    if EscribeHijo <> 0 then
      CloseHandle(EscribeHijo);
    if Nul <> INVALID_HANDLE_VALUE then
      CloseHandle(Nul);
    LeaveSpawn;
  end;
end;

procedure TProcesoVivo.Entierra(AMatar: Boolean);
begin
  if FMuerto then
    Exit;
  FMuerto := True;
  FCodigoDeSalida := DWORD(-1);
  if FEscribe <> 0 then
  begin
    CloseHandle(FEscribe);
    FEscribe := 0;
  end;
  if FProceso <> 0 then
  begin
    if AMatar and (WaitForSingleObject(FProceso, 0) = WAIT_TIMEOUT) then
      TerminateProcess(FProceso, 1);
    // y su hilo: el proceso se senala antes de que el hilo deje de contestar
    // STILL_ACTIVE (RunCore, medido el 19-oct-2026)
    WaitForSingleObject(FProceso, ESPERA_CIERRE_MS);
    if FHilo <> 0 then
      WaitForSingleObject(FHilo, ESPERA_CIERRE_MS);
    if not GetExitCodeProcess(FProceso, FCodigoDeSalida) then
      FCodigoDeSalida := DWORD(-1);
    CloseHandle(FProceso);
    if FHilo <> 0 then
      CloseHandle(FHilo);
    FProceso := 0;
    FHilo := 0;
    // lo que dejo en la tabla de atomos de la sesion (Lsp.AtomosRtl), con sus
    // handles YA cerrados: matado, todo; acabado sin finalizar (un paquete que
    // revento, DIE_ON_UNHANDLED_EXCEPTION), lo que quede
    if AMatar then
      BorraAtomosDeProceso(FPid, FTid)
    else
    begin
      var Dejados := BorraAtomosSiLosDejo(FPid, FTid);
      if (Dejados > 0) or (FCodigoDeSalida >= $C0000000) then
        try TLogger.Warning(MsgFmt(SL_HIJO_SIN_FINALIZAR_FMT,
          [ProgramaDe(FCmd), FCodigoDeSalida, Dejados])); except end;
    end;
  end;
  if FJob <> 0 then
  begin
    // los nietos que siga habiendo, tomados vivos antes de que el Job los mate
    var Nietos: TArray<TProcesoTomado> := nil;
    try Nietos := TomaProcesosDelJob(FJob, ProcesosDelJob(FJob)); except Nietos := nil; end;
    EsperaJobVacio(FJob, ESPERA_CIERRE_MS);
    if FPuerto <> 0 then
    begin
      CloseHandle(FPuerto);
      FPuerto := 0;
    end;
    CloseHandle(FJob);
    FJob := 0;
    if Length(Nietos) > 0 then
    try
      var DeNietos := BorraAtomosDeLosTomados(Nietos, ESPERA_CIERRE_MS);
      if DeNietos > 0 then
        TLogger.Warning(MsgFmt(SL_NIETOS_SIN_FINALIZAR_FMT, [ProgramaDe(FCmd), Length(Nietos), DeNietos]));
    except
    end;
  end;
  if FLee <> 0 then
  begin
    CloseHandle(FLee);
    FLee := 0;
  end;
end;

function TProcesoVivo.Vivo: Boolean;
begin
  Result := not FMuerto and (FProceso <> 0) and (WaitForSingleObject(FProceso, 0) = WAIT_TIMEOUT);
end;

function TProcesoVivo.Pide(const ALinea, AFin: string; ATimeoutMs: Integer; out ASalida: string;
  out ACodigo: Cardinal; out AVencido: Boolean): Boolean;
const
  // lo que se guarda de UNA respuesta del juez vivo, como del ayudante de una vez (CABEZA y COLA
  // del confinado): carga los paquetes del agente, y sin tope lo que escribiera llegaba entero al
  // servicio (S7/L5 de la revision 3 de la 1.35). Pasado, no contesto: se le para
  TOPE_DE_UNA_RESPUESTA = CABEZA_DEL_CONFINADO + COLA_DEL_CONFINADO;
  // cada cuanto se mira si ya contesto. Mas a menudo que RunCore (50 ms), que se entera al
  // momento porque su hijo acaba: este sigue vivo, y lo que se duerma de mas se paga en cada carga
  SONDEO_DEL_VIVO_MS = 10;
var
  Bytes, Fin: TBytes;
  Buffer: array [0 .. 65535] of Byte;
  Leidos, Avail, Escritos: DWORD;
  Deadline: UInt64;
  Mirado: Integer; // hasta donde ya se miro: el principio de la ultima linea sin acabar
  Excedida: Boolean;

  // donde empieza la linea AFin y donde acaba (tras su salto), si ya llego entera. Desde la
  // ultima linea sin acabar: se recorria TODO lo leido en cada vuelta (cuadratico)
  function LineaDeFin(out AIni, AAcaba: Integer): Boolean;
  begin
    for var I := Mirado to Length(Bytes) - Length(Fin) do
      if ((I = 0) or (Bytes[I - 1] = 10)) and CompareMem(@Bytes[I], @Fin[0], Length(Fin)) then
        for var J := I + Length(Fin) to High(Bytes) do
          if Bytes[J] = 10 then
          begin
            AIni := I;
            AAcaba := J + 1;
            Exit(True);
          end;
    for var K := High(Bytes) downto Mirado do
      if Bytes[K] = 10 then
      begin
        Mirado := K + 1;
        Break;
      end;
    Result := False;
  end;

begin
  ASalida := '';
  ACodigo := DWORD(-1);
  AVencido := False;
  Result := False;
  Bytes := nil;
  if not Vivo then
  begin
    Entierra(False);
    Exit;
  end;
  Fin := TEncoding.ASCII.GetBytes(AFin);
  var Envio := TEncoding.UTF8.GetBytes(ALinea + #10);
  if not WriteFile(FEscribe, Envio[0], Length(Envio), Escritos, nil) or (Escritos <> DWORD(Length(Envio))) then
  begin
    // se fue antes de leerla: no contesto nada
    Entierra(False);
    ACodigo := FCodigoDeSalida;
    Exit;
  end;
  Deadline := GetTickCount64 + UInt64(ATimeoutMs);
  Mirado := 0;
  Excedida := False;
  // por SONDEO, como RunCore: un ReadFile que bloquea no veria nunca el plazo
  repeat
    var Ini, Acaba: Integer;
    if LineaDeFin(Ini, Acaba) then
    begin
      ACodigo := Cardinal(StrToIntDef(TEncoding.ASCII.GetString(Bytes, Ini + Length(Fin),
        Acaba - Ini - Length(Fin)).Trim, -1));
      ASalida := DecodificaHijo(Copy(Bytes, 0, Ini), phConsola);
      Inc(FPeticiones);
      Exit(True);
    end;
    Avail := 0;
    if not PeekNamedPipe(FLee, nil, 0, nil, @Avail, nil) then
      Break; // su salida se cerro: murio
    if Avail > 0 then
    begin
      if not ReadFile(FLee, Buffer, SizeOf(Buffer), Leidos, nil) or (Leidos = 0) then
        Break;
      var Prev := Length(Bytes);
      SetLength(Bytes, Prev + Integer(Leidos));
      Move(Buffer[0], Bytes[Prev], Leidos);
      if Length(Bytes) > TOPE_DE_UNA_RESPUESTA then
      begin
        Excedida := True;
        Break;
      end;
      Continue;
    end;
    // nada ahora: hasta el plazo y no mas, a golpes de SONDEO_DEL_VIVO_MS
    var Resta: UInt64 := 0;
    var Ahora := GetTickCount64;
    if Ahora < Deadline then
      Resta := Deadline - Ahora;
    if Resta > SONDEO_DEL_VIVO_MS then
      Resta := SONDEO_DEL_VIVO_MS;
    if WaitForSingleObject(FProceso, DWORD(Resta)) = WAIT_OBJECT_0 then
    begin
      // murio: lo que quede en el tubo, y fuera
      if PeekNamedPipe(FLee, nil, 0, nil, @Avail, nil) and (Avail > 0) then
        Continue;
      Break;
    end;
    if GetTickCount64 >= Deadline then
    begin
      AVencido := True;
      Break;
    end;
  until False;
  // no contesto entero: murio (su vigia, un paquete que revento) o se le mata por el
  // plazo. Lo que dijo es su respuesta, como la de un ayudante de una vez
  Entierra(AVencido or Excedida);
  ASalida := DecodificaHijo(Copy(Bytes, 0, TOPE_DE_UNA_RESPUESTA), phConsola);
  ACodigo := FCodigoDeSalida;
end;

destructor TProcesoVivo.Destroy;
begin
  if not FMuerto then
  begin
    // su entrada cerrada: lee EOF, sale de su bucle y finaliza SOLO (sus atomos se
    // van con el); si no sale en un rato, se le mata
    if FEscribe <> 0 then
    begin
      CloseHandle(FEscribe);
      FEscribe := 0;
    end;
    var Salio := (FProceso = 0) or (WaitForSingleObject(FProceso, ESPERA_SALIDA_MS) = WAIT_OBJECT_0);
    Entierra(not Salio);
  end;
  inherited;
end;

{ The Android staging map, measured against an IDE-written .deployproj
  (a real FMX project) and a live msbuild run: for Android the DeployFile list IS
  the apk layout - each file lands in APK_RootDir at RemoteDir - and the
  Embarcadero pipeline (CreateAndroidManifestFile, manifest merger, aapt2,
  dexer, packager, debug signing) does ALL the assembly itself; classes.dex
  never even appears in the list. Generated resources come out of the
  platform output dir, artwork and libnative stubs out of $(BDS). }
type
  TApkEntry = record
    Src, Dir, Name, Cls: string;
    Si: string; // la propiedad del proyecto con la que el build lo genera ('' = siempre)
  end;

const
  // Generated by BuildAndroidManifestList into <Platform>\<Config>\ BEFORE
  // _DeployFiles stages them (target order inside one Deploy - measured).
  // Con Si, solo entonces: sin el, el build no lo hace y el Deploy avisa de que falta ("Local file ... not found").
  // _AndroidResolveGeneratedResourceFiles (CodeGear.Common.Targets) dice cuales; el sitio, los defaults.xml del IDE
  APK_RES: array[0..7] of TApkEntry = (
    (Src: 'colors.xml'; Dir: 'res\values\'; Name: 'colors.xml'; Cls: 'Android_Colors'),
    (Src: 'colors-night-v21.xml'; Dir: 'res\values-night-v21\'; Name: 'colors.xml'; Cls: 'Android_ColorsDark'),
    (Src: 'strings.xml'; Dir: 'res\values\'; Name: 'strings.xml'; Cls: 'Android_Strings'),
    (Src: 'styles.xml'; Dir: 'res\values\'; Name: 'styles.xml'; Cls: 'AndroidSplashStyles'),
    (Src: 'styles-v21.xml'; Dir: 'res\values-v21\'; Name: 'styles.xml'; Cls: 'AndroidSplashStylesV21'),
    (Src: 'styles-v35.xml'; Dir: 'res\values-v35\'; Name: 'styles.xml'; Cls: 'AndroidSplashStylesV35'),
    (Src: 'splash_image_def.xml'; Dir: 'res\drawable\'; Name: 'splash_image_def.xml'; Cls: 'AndroidSplashImageDef'),
    // la casilla Secure File Sharing: el manifiesto lo nombra, y sin el no se empaqueta (E8200; V33 de la 1.41)
    (Src: 'provider_paths.xml'; Dir: 'res\xml\'; Name: 'provider_paths.xml'; Cls: 'AndroidFileProvider';
     Si: 'EL_SecureFileSharing'));
  // Static product files ($(BDS)\...): default icons, splash, notification
  // artwork and the legacy-ABI stub libraries - the same set the IDE lists.
  // Name '*' means lib<project>.so. Each is added only if it exists.
  APK_BDS: array[0..18] of TApkEntry = (
    (Src: 'bin\Artwork\Android\FM_LauncherIcon_36x36.png'; Dir: 'res\drawable-ldpi\'; Name: 'ic_launcher.png'; Cls: 'Android_LauncherIcon36'),
    (Src: 'bin\Artwork\Android\FM_LauncherIcon_48x48.png'; Dir: 'res\drawable-mdpi\'; Name: 'ic_launcher.png'; Cls: 'Android_LauncherIcon48'),
    (Src: 'bin\Artwork\Android\FM_LauncherIcon_72x72.png'; Dir: 'res\drawable-hdpi\'; Name: 'ic_launcher.png'; Cls: 'Android_LauncherIcon72'),
    (Src: 'bin\Artwork\Android\FM_LauncherIcon_96x96.png'; Dir: 'res\drawable-xhdpi\'; Name: 'ic_launcher.png'; Cls: 'Android_LauncherIcon96'),
    (Src: 'bin\Artwork\Android\FM_LauncherIcon_144x144.png'; Dir: 'res\drawable-xxhdpi\'; Name: 'ic_launcher.png'; Cls: 'Android_LauncherIcon144'),
    (Src: 'bin\Artwork\Android\FM_LauncherIcon_192x192.png'; Dir: 'res\drawable-xxxhdpi\'; Name: 'ic_launcher.png'; Cls: 'Android_LauncherIcon192'),
    (Src: 'bin\Artwork\Android\FM_NotificationIcon_24x24.png'; Dir: 'res\drawable-mdpi\'; Name: 'ic_notification.png'; Cls: 'Android_NotificationIcon24'),
    (Src: 'bin\Artwork\Android\FM_NotificationIcon_36x36.png'; Dir: 'res\drawable-hdpi\'; Name: 'ic_notification.png'; Cls: 'Android_NotificationIcon36'),
    (Src: 'bin\Artwork\Android\FM_NotificationIcon_48x48.png'; Dir: 'res\drawable-xhdpi\'; Name: 'ic_notification.png'; Cls: 'Android_NotificationIcon48'),
    (Src: 'bin\Artwork\Android\FM_NotificationIcon_72x72.png'; Dir: 'res\drawable-xxhdpi\'; Name: 'ic_notification.png'; Cls: 'Android_NotificationIcon72'),
    (Src: 'bin\Artwork\Android\FM_NotificationIcon_96x96.png'; Dir: 'res\drawable-xxxhdpi\'; Name: 'ic_notification.png'; Cls: 'Android_NotificationIcon96'),
    (Src: 'bin\Artwork\Android\FM_VectorizedNotificationIcon.xml'; Dir: 'res\drawable-anydpi-v24\'; Name: 'ic_notification.xml'; Cls: 'Android_VectorizedNotificationIcon'),
    (Src: 'bin\Artwork\Android\FM_SplashImage_426x320.png'; Dir: 'res\drawable-small\'; Name: 'splash_image.png'; Cls: 'Android_SplashImage426'),
    (Src: 'bin\Artwork\Android\FM_SplashImage_470x320.png'; Dir: 'res\drawable-normal\'; Name: 'splash_image.png'; Cls: 'Android_SplashImage470'),
    (Src: 'bin\Artwork\Android\FM_SplashImage_640x480.png'; Dir: 'res\drawable-large\'; Name: 'splash_image.png'; Cls: 'Android_SplashImage640'),
    (Src: 'bin\Artwork\Android\FM_SplashImage_960x720.png'; Dir: 'res\drawable-xlarge\'; Name: 'splash_image.png'; Cls: 'Android_SplashImage960'),
    (Src: 'lib\android\debug\armeabi\libnative-activity.so'; Dir: 'library\lib\armeabi\'; Name: '*'; Cls: 'AndroidLibnativeArmeabiFile'),
    (Src: 'lib\android\debug\armeabi-v7a\libnative-activity.so'; Dir: 'library\lib\armeabi-v7a\'; Name: '*'; Cls: 'AndroidLibnativeArmeabiv7aFile'),
    (Src: 'lib\android\debug\mips\libnative-activity.so'; Dir: 'library\lib\mips\'; Name: '*'; Cls: 'AndroidLibnativeMipsFile'));

  // The fallback properties an Android build needs: version keys to
  // generate a valid AndroidManifest (empty %package%/%minSdkVersion% kill
  // the manifest merger - measured) and the pre-dexed system jar list that
  // feeds BuildClassesDex (without it the apk assembles WITHOUT classes.dex
  // and the device refuses it with "code is missing" - measured on a real
  // Android 8.1). Every property is conditioned on being empty, so anything
  // the IDE ever writes into the project wins.
  ANDROID_PROPS =
    '<PropertyGroup %s>' + sLineBreak +
    '%s    <VerInfo_Keys Condition="''$(VerInfo_Keys)''==''''">package=com.embarcadero.$(MSBuildProjectName);' +
    'label=$(MSBuildProjectName);versionCode=1;versionName=1.0.0;persistent=False;' +
    'restoreAnyVersion=False;installLocation=auto;largeHeap=False;theme=TitleBar;' +
    'hardwareAccelerated=true;apiKey=;%s</VerInfo_Keys>' + sLineBreak +
    '%s    <VerInfo_IncludeVerInfo Condition="''$(VerInfo_IncludeVerInfo)''==''''">true</VerInfo_IncludeVerInfo>' + sLineBreak +
    '%s    <EnabledSysJars Condition="''$(EnabledSysJars)''==''''">%s</EnabledSysJars>' + sLineBreak +
    '%s    <BT_BuildType Condition="''$(BT_BuildType)''==''''">Debug</BT_BuildType>' + sLineBreak +
    '%s</PropertyGroup>';

{ El minSdkVersion y el targetSdkVersion con que el IDE estrena un proyecto de
  Android: los lleva su paquete de la plataforma, y aqui ponia 35 con el IDE en
  36 (medido el 31-oct-2026 en IDEAndroidPlatform370.bpl). Sin ese paquete, los
  medidos. }
function SdkDeAndroidDelIde(const ARaiz: string): string;
begin
  Result := 'minSdkVersion=23;targetSdkVersion=36';
  try
    for var B in TDirectory.GetFiles(BinDelIde(ARaiz), 'IDEAndroidPlatform*.bpl') do
    begin
      var Texto := TEncoding.Unicode.GetString(LeeBytes(B, [ltIde]));
      var Minimo := TRegEx.Match(Texto, 'minSdkVersion=\d+');
      var Objetivo := TRegEx.Match(Texto, 'targetSdkVersion=\d+');
      if Minimo.Success and Objetivo.Success then
        Exit(Minimo.Value + ';' + Objetivo.Value);
    end;
  except
  end;
end;

{ La cabecera del manifiesto que genera el servidor, la del IDE: el Import
  de CodeGear.Deployment.targets y su ProjectFileVersion (estaba escrita dos
  veces, en el de Android y en el de las demas plataformas). }
function CabeceraDeManifiesto: string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + sLineBreak +
    '    <Import Condition="Exists(''$(BDS)\bin\CodeGear.Deployment.targets'')" ' +
    'Project="$(BDS)\bin\CodeGear.Deployment.targets"/>' + sLineBreak +
    '    <ProjectExtensions>' + sLineBreak +
    '        <ProjectFileVersion>12</ProjectFileVersion>' + sLineBreak +
    '    </ProjectExtensions>' + sLineBreak;
end;

{ Las configuraciones con grupo en un manifiesto que genera el servidor: las
  que el proyecto compila (TDprojInfo.Compilables). Eran 'Debug','Release' a
  fuego en los tres generadores: con otra (Prod) el deploy no enviaba nada y
  msbuild decia exito tras limpiar la carpeta del destino (medido el
  20-oct-2026 contra el Zorin). Un .dproj que no declara ninguna (anterior a
  las configuraciones) se queda con las dos de siempre, y la del build que lo
  pide (AConfig): ConfigDelBuild le deja compilar cualquiera, y sin su grupo el
  deploy no enviaba nada (A35 de la 1.23). }
function ConfigsDelManifiesto(const ADprojXml: string; const AConfig: string = ''): TArray<string>;
begin
  Result := InfoDeDproj(ADprojXml).Compilables;
  if Length(Result) = 0 then
  begin
    Result := ['Debug', 'Release'];
    if (AConfig <> '') and (IndexText(AConfig, Result) < 0) then
      Result := Result + [AConfig];
  end;
end;

{ La carpeta del binario de ESTE build relativa al proyecto, como la escribe
  el IDE en un DeployFile: EL compositor (Lsp.Dproj.SalidaDelBinario) sin el
  '.\' de delante. La de los tres manifiestos (A19 de la 1.23). }
function CarpetaDelDespliegue(const ADprojXml, ADir, AName, APlat, ACfg: string): string;
begin
  Result := SalidaDelBinario(ADprojXml, ADir, AName, APlat, ACfg);
  if Result.StartsWith('.\') then
    Result := Result.Substring(2);
end;

{ Si ese build genera el recurso E: siempre, o con su propiedad (E.Si). Como la lee msbuild ('$(X)'=='True'). }
function LoGeneraElBuild(const E: TApkEntry; const ADprojXml, APlat, ACfg: string): Boolean;
begin
  Result := (E.Si = '') or EsVerdadDeMsbuild(EffectiveProperty(ADprojXml, E.Si, APlat, ACfg));
end;

{ ...y su entrada en el manifiesto, desde la carpeta de salida de ese build }
function EntradaDeRecurso(const E: TApkEntry; const ASalida, AName, ACfgEntrada: string): string;
begin
  Result := XmlDeployFile(ASalida + '\' + E.Src, ACfgEntrada, AName + '\' + E.Dir, E.Name, E.Cls, 1, False);
end;

{ Las entradas de Android de la configuracion ACfg (el mapa del apk medido): las
  del manifiesto que se genera (ManifiestoNuevo, en un grupo de plataforma y
  config) y las que completan uno que ya existe (CompletaManifiesto, con la
  config en cada entrada, AConCondicion, como el IDE en el grupo de la
  plataforma). A19 de la 1.29: el mapa estaba solo en el generador }
function EntradasDeAndroid(const ADprojXml, ADir, AName, APlat, ABdsRoot, ACfg: string;
  AConCondicion: Boolean): string;
var
  Libs, OutName, Bin, Salida, CfgEntrada: string;
  E: TApkEntry;
  Entradas: string;

  procedure Add(const AInclude, ADir, AFile, ACls: string; ARequired: Boolean);
  begin
    Entradas := Entradas + XmlDeployFile(AInclude, CfgEntrada, AName + '\' + ADir, AFile, ACls, 1, ARequired);
  end;

begin
  Entradas := '';
  CfgEntrada := '';
  if AConCondicion then
    CfgEntrada := ACfg;
  Libs := CarpetaDeLibreriasDelApk(APlat); // library\lib\<abi>\, por la tabla de Lsp.Dproj
  // lo que deja el build por EL nombrador, como los otros manifiestos, y
  // dentro del apk con el nombre que carga (LibreriaDelApk). Todo en la
  // carpeta de salida de ESE build (CarpetaDelDespliegue): con
  // $(Platform)\$(Config) a mano, un set-output dejaba el Deploy sin
  // AndroidManifest.xml (A19 de la 1.23, medido)
  Bin := LibreriaDelApk(AName);
  Salida := CarpetaDelDespliegue(ADprojXml, ADir, AName, APlat, ACfg);
  Add(Salida + '\AndroidManifest.xml', '', 'AndroidManifest.xml',
    'ProjectAndroidManifest', True);
  Add(Salida + '\' + NombreDelBinario(ADprojXml, ADir, AName, APlat, ACfg), Libs, Bin,
    'ProjectOutput', True);
  for E in APK_RES do
    if LoGeneraElBuild(E, ADprojXml, APlat, ACfg) then
      Entradas := Entradas + EntradaDeRecurso(E, Salida, AName, CfgEntrada);
  for E in APK_BDS do
    if TFile.Exists(TPath.Combine(ABdsRoot, E.Src)) then
    begin
      if E.Name = '*' then
        OutName := Bin
      else
        OutName := E.Name;
      Add('$(BDS)\' + E.Src, E.Dir, OutName, E.Cls, False);
    end;
  Result := Entradas;
end;

{ Target=Deploy needs the project's deployment manifest (<name>.deployproj):
  the .dproj imports it when present, and IT is who imports
  CodeGear.Deployment.targets - without one, msbuild fails with MSB4057
  "Deploy does not exist" (measured on Linux AND Android). The IDE's
  Deployment Manager writes rich manifests; when none exists this generates
  one - minimal (the project output) for PAServer platforms, the full
  measured staging map for Android - and NEVER touches an existing file
  (that one is the IDE's). For Android it also seeds the
  AndroidManifest.template.xml the IDE would write (copied from the
  product's ObjRepos, not invented) and the fallback version properties. }
{ The IDE's DeployFile block for the project output of one config. The
  Include follows the project's real DCC_ExeOutput (Compiled\Linux64\Debug\X
  when delphi_config set-output was used), like the IDE writes it. }
function OutputDeployEntry(const ADprojXml, ADir, APlat, ACfg, AName: string): string;
var
  OutDir, Ext, Include: string;
begin
  // la carpeta de salida de ESTE build, por EL compositor (CarpetaDelDespliegue):
  // mezclaba los DCC_ExeOutput de TODOS los grupos (MergeProperty) y
  // expandia a mano, y un proyecto con carpeta propia en otra plataforma podia
  // desplegar desde esa (revisor del 21-oct-2026)
  OutDir := CarpetaDelDespliegue(ADprojXml, ADir, AName, APlat, ACfg);
  // el nombre del binario por EL nombrador (OutputExt de esa plataforma y
  // config, como lo escribe el IDE en el DeployFile: App.x64.exe)
  Ext := NombreDelBinario(ADprojXml, ADir, AName, APlat, ACfg);
  Include := IncludeTrailingPathDelimiter(OutDir) + Ext;
  Result := XmlDeployFile(Include, ACfg, AName + '\', Ext, 'ProjectOutput', 1, True);
end;

{ Lo que despliega UNA configuracion ACfg en APlat: el mapa del apk en Android
  (EntradasDeAndroid) y la salida del proyecto en las demas (OutputDeployEntry).
  AConCondicion: van al grupo de la plataforma de un manifiesto que ya existe,
  con su configuracion en cada entrada. La eleccion estaba en las dos que
  completan un manifiesto y en los dos que lo generan (WHEN SEEN de F1 de la
  1.29) }
function EntradasDeLaConfig(const ADprojXml, ADir, AName, APlat, ABdsRoot, ACfg: string;
  AConCondicion: Boolean): string;
begin
  if SistemaDePlataforma(APlat) = spAndroid then
    Result := EntradasDeAndroid(ADprojXml, ADir, AName, APlat, ABdsRoot, ACfg, AConCondicion)
  else
    Result := OutputDeployEntry(ADprojXml, ADir, APlat, ACfg, AName);
end;

{ ...y el manifiesto NUEVO de APlat con las de AConfigs, cada una en su grupo de
  plataforma y config (EL escritor del grupo, Lsp.Dproj). }
function ManifiestoNuevo(const ADprojXml, ADir, AName, APlat, ABdsRoot: string;
  const AConfigs: TArray<string>): string;
begin
  Result := CabeceraDeManifiesto;
  for var Cfg in AConfigs do
    Result := Result + '    ' + XmlGrupoDeDespliegue(DeployGroupCondition(APlat, Cfg),
      EntradasDeLaConfig(ADprojXml, ADir, AName, APlat, ABdsRoot, Cfg, False)) + #13#10;
  Result := Result + '</Project>'#13#10;
end;

{ Las configuraciones de AConfigs que el manifiesto AXml no despliega en APlat:
  las que no llevan su ProjectOutput, por EL lector (la de la entrada o la de su
  grupo); ninguna si uno lo lleva para todas. Se miraba si habia CUALQUIER
  ProjectOutput de la plataforma: el Deploy de una configuracion sin el suyo no
  enviaba nada y msbuild decia exito (revisor del paisaje de la 1.27, medido).
  La regla de las dos maneras de completar un manifiesto: la salida sola
  y el mapa de Android, las dos por CompletaManifiesto (A19
  de la 1.29) }
function ConfigsSinSalida(const AXml, APlat: string; const AConfigs: TArray<string>): TArray<string>;
var
  Cubiertas: TArray<string>;
begin
  Result := [];
  Cubiertas := [];
  for var E in EntradasDelManifiesto(AXml) do
    if SameText(E.Plataforma, APlat) and not E.ConfigIlegible and
       SameText(ValorDentro(AXml, 'DeployClass', E.Tramo), 'ProjectOutput') then
    begin
      if E.Config = '' then
        Exit;
      Cubiertas := Cubiertas + [E.Config];
    end;
  for var Cfg in AConfigs do
    if IndexText(Cfg, Cubiertas) < 0 then
      Result := Result + [Cfg];
end;

{ Los recursos que el build genera por una propiedad del proyecto (APK_RES con Si) y el manifiesto AXml no
  lleva en una configuracion que si despliega: la propiedad se puso despues (set-property), o lo escribio el
  IDE antes. En ARecursos, sus nombres. Uno que ya esta, con cualquier clase (add-deployfile a mano), se queda }
function RecursosQueFaltan(const AXml, ADprojXml, ADir, APlat, AName: string;
  const AConfigs: TArray<string>; out ARecursos: TArray<string>): string;
begin
  Result := '';
  ARecursos := [];
  if SistemaDePlataforma(APlat) <> spAndroid then
    Exit;
  var Lleva := EntradasDelManifiesto(AXml);
  for var Cfg in AConfigs do
    for var E in APK_RES do
    begin
      if (E.Si = '') or not LoGeneraElBuild(E, ADprojXml, APlat, Cfg) then
        Continue;
      var Ya := False;
      for var M in Lleva do
        Ya := Ya or (SameText(M.Plataforma, APlat) and not M.ConfigIlegible and
          ((M.Config = '') or SameText(M.Config, Cfg)) and MismoNombreEnElDestino(APlat, NombreEnElDestino(AXml, M), E.Name));
      if Ya then
        Continue;
      Result := Result + EntradaDeRecurso(E, CarpetaDelDespliegue(ADprojXml, ADir, AName, APlat, Cfg), AName, Cfg);
      if IndexText(E.Name, ARecursos) < 0 then
        ARecursos := ARecursos + [E.Name];
    end;
end;

{ Completa un manifiesto que ya existe con lo que despliega en APlat cada
  configuracion suya que no lo despliega (un grupo de plataforma vacio o que
  falta, una configuracion que el proyecto no declara o declaro despues): la
  salida del proyecto, o en Android el mapa entero del apk (EntradasDeLaConfig),
  en el grupo de la plataforma como lo deja el IDE; lo de las otras plataformas
  no se toca. Uno escrito por el deploy de otra plataforma no llevaba nada de
  Android y msbuild paraba con E8712 (AndroidManifest.xml does not exist):
  solo se generaba si no habia manifiesto (informes del 31-oct y del 7-nov,
  medido por el agente: con el manifiesto borrado salio el apk; A19 de la
  1.29). True si lo cambio. Eran dos, la salida y Android (WHEN SEEN de F1).
  ARecursos: si lo unico que faltaba eran recursos de RecursosQueFaltan, cuales }
function CompletaManifiesto(const ADeployProj, ADprojPath, APlat, AName, ABdsRoot,
  AConfig: string; ARecursos: PString): Boolean;
var
  Enc, Xml, DprojXml, Entries: string;
  Recursos: TArray<string>;
begin
  Result := False;
  Xml := PatchLoadText(ADeployProj, Enc);
  DprojXml := LeeTexto(ADprojPath, [ltJaula]);
  Entries := '';
  var Todas := ConfigsDelManifiesto(DprojXml, AConfig);
  var SinNada := ConfigsSinSalida(Xml, APlat, Todas);
  for var Cfg in SinNada do
    Entries := Entries + EntradasDeLaConfig(DprojXml, ExtractFileDir(ADprojPath), AName, APlat, ABdsRoot,
      Cfg, True);
  // ...y a las que si despliegan, los recursos que ahora genera su build
  var ConLoSuyo: TArray<string> := [];
  for var Cfg in Todas do
    if IndexText(Cfg, SinNada) < 0 then
      ConLoSuyo := ConLoSuyo + [Cfg];
  var DeRecursos := RecursosQueFaltan(Xml, DprojXml, ExtractFileDir(ADprojPath), APlat, AName, ConLoSuyo, Recursos);
  if (ARecursos <> nil) and (Entries = '') then
    ARecursos^ := string.Join(', ', Recursos);
  Entries := Entries + DeRecursos;
  if Entries = '' then
    Exit;
  // en el grupo de la plataforma, como lo deja el IDE (Lsp.Dproj)
  Xml := ConEntradasEnSuGrupo(Xml, APlat, Entries);
  if Xml = '' then
    Exit;
  PatchSaveConSuSalto(ADeployProj, Xml, Enc);
  Result := True;
end;

procedure EnsureDeployManifestNucleo(const ADprojPath, APlat, ABdsRoot: string;
  out AGenerated: Boolean; const AConfig: string; ARecursos: PString);
const
  // The exact line the IDE writes into every .dproj it saves. Projects
  // scaffolded by delphi_create (and some hand-written ones) lack it, and
  // without it the generated manifest is never imported - Deploy still
  // fails MSB4057 with the .deployproj sitting right there (measured).
  DEPLOY_IMPORT = '<Import Project="$(MSBuildProjectName)' + EXT_MANIFIESTO + '" ' +
    'Condition="Exists(''$(MSBuildProjectName)' + EXT_MANIFIESTO + ''')"/>';
  // el Import que hace de ancla, por su Project
  ANCHOR_PROJECT = '$(BDS)\Bin\CodeGear.Delphi.Targets';
var
  F, N: string;
  Ancla: TTramoXml;
begin
  AGenerated := False;
  N := TPath.GetFileNameWithoutExtension(ADprojPath);
  // 1) the .dproj must import the manifest (PatchLoadText/SaveText keep the
  //    encoding and leave the __delphi-patch safety copy, same as the
  //    add-platform editor).
  var Enc := '';
  var Dproj := PatchLoadText(ADprojPath, Enc);
  var Changed := False;
  // los <Import> del .dproj por EL analisis: el ancla era un Pos del texto
  // con el Project el primero, y "ya importa el manifiesto" un Contains de
  // '.deployproj' en cualquier sitio, un comentario incluido
  var P := 0;
  var YaLoImporta := False;
  for var T in TramosDeEtiqueta(Dproj, 'Import', True) do
  begin
    var Proyecto := AtributoDeTramo(Dproj, T, 'Import', 'Project');
    if (P = 0) and SameText(Proyecto, ANCHOR_PROJECT) then
    begin
      P := T.Abre;
      Ancla := T;
    end;
    if EsManifiesto(Proyecto) then
      YaLoImporta := True;
  end;
  var Indent := '';
  // solo el blanco de la linea del ancla: se copiaba todo lo de delante, y
  // con otra etiqueta en esa linea se duplicaba (revisor de la 1.15.0)
  if P > 0 then
    Indent := SangriaDeLaLineaEn(Dproj, P);
  if (P > 0) and not YaLoImporta then
  begin
    Dproj := Copy(Dproj, 1, Ancla.Cierra - 1) + sLineBreak + Indent +
      DEPLOY_IMPORT + Copy(Dproj, Ancla.Cierra, MaxInt);
    Changed := True;
  end;
  // 1b) Android fallback version properties, only when the build of this
  //     platform gets no minSdkVersion. Placed before the anchor.
  // De ESTA plataforma: con la de Android ya puesta, Android64 no recibia ni sus claves ni sus jars y
  // su Deploy caia en E8712 (C1 de cierre-1-37-0, medido); se preguntaba a todo el fichero
  var MinSdk: string;
  var TieneMinSdk := ClaveDeVersionDelBuild(Dproj, 'minSdkVersion', APlat,
    IfThen(AConfig.Trim <> '', AConfig.Trim, InfoDeDproj(Dproj).ConfigPorDefecto), MinSdk);
  // ...ni el nuestro ya puesto: con unas claves del proyecto sin minSdkVersion las nuestras no entran, y
  // cada Deploy metia otro grupo (revisor del 22-dic-2026)
  if not TieneMinSdk then
    for var G in GruposDePropiedades(Dproj) do
      if (CondicionNormalizada(G.Condicion) = CondicionNormalizada(DeployGroupCondition(APlat))) and
         Copy(Dproj, G.Ini, G.Fin - G.Ini).Contains('''$(VerInfo_Keys)''==''''') then
        TieneMinSdk := True;
  if (P > 0) and (SistemaDePlataforma(APlat) = spAndroid) and not TieneMinSdk then
  begin
    // The default system-jar list is exactly the product's pre-dexed jar
    // directory (measured: 88 of 88 identical to an IDE-written project) -
    // enumerated here, never hardcoded, so it tracks the installed version.
    var Jars := '';
    var JarDir := TPath.Combine(ABdsRoot, 'lib\android\debug');
    if TDirectory.Exists(JarDir) then
      for var J in TDirectory.GetFiles(JarDir, '*.dex.jar') do
      begin
        if Jars <> '' then
          Jars := Jars + ';';
        Jars := Jars + TPath.GetFileName(J);
      end;
    // justo delante del ancla (con el ancla lo primero de su linea, igual que
    // al principio de la linea; con algo delante, no se mete antes de ello)
    Dproj := Copy(Dproj, 1, P - 1) +
      Format(ANDROID_PROPS, [XmlAtributo('Condition', DeployGroupCondition(APlat)), Indent,
        SdkDeAndroidDelIde(ABdsRoot), Indent, Indent,
        XmlEscape(Jars), Indent,
        Indent]) + sLineBreak + Indent + Copy(Dproj, P, MaxInt);
    Changed := True;
  end;
  if Changed then
    PatchSaveConSuSalto(ADprojPath, Dproj, Enc);
  // 1c) Android: the AndroidManifest.template.xml seed the IDE would write,
  //     copied from the product's ObjRepos - never invented, never
  //     overwritten (an existing template is the project's own).
  if SistemaDePlataforma(APlat) = spAndroid then
  begin
    var Tpl := TPath.Combine(TPath.GetDirectoryName(ADprojPath),
      'AndroidManifest.template.xml');
    var Seed := TPath.Combine(ABdsRoot, 'ObjRepos\en\Android\AndroidManifest.xml');
    // por el escritor que pregunta a la puerta (AtomicWrite), no TFile.Copy:
    // en una raiz de solo lectura esto escribia igual (quinta revision)
    if (not TFile.Exists(Tpl)) and TFile.Exists(Seed) then
      AtomicWrite(Tpl, LeeBytes(Seed, [ltIde])); // la plantilla del IDE, por la puerta (M1)
  end;
  // 2) the manifest itself, only when the project has none - BUT an IDE
  //    manifest written before the platform was ever deployed from the IDE
  //    carries an EMPTY group for it (<ItemGroup Condition="'$(Platform)'==
  //    'Linux64'"/>, measured on a real FMX project): msbuild then deploys nothing
  //    and still succeeds. The project output is added to such a group.
  F := ManifiestoDe(ADprojPath);
  if TFile.Exists(F) then
  begin
    // ...y uno sin Android (lo escribio el deploy de otra plataforma) se completa
    // con su mapa: no tenia nada que lo generara y paraba en E8712 (A19 de la 1.29)
    AGenerated := CompletaManifiesto(F, ADprojPath, APlat, N, ABdsRoot, AConfig, ARecursos);
    Exit;
  end;
  // como lo escribe el IDE (el juez: UTF-8 con BOM, medido en sus
  // .deployproj): en ASCII un nombre de proyecto no ASCII salia con '?' en
  // el Include (P3-L1 de la 1.18.0). Cada configuracion por EL escritor del
  // grupo de una plataforma y config (Lsp.Dproj) con lo suyo (la salida se
  // escribia aqui a mano en $(Platform)\$(Config) y sin su Configuration, A19
  // de la 1.23)
  EscribeTexto(F, ManifiestoNuevo(Dproj, ExtractFileDir(ADprojPath), N, APlat, ABdsRoot,
    ConfigsDelManifiesto(Dproj, AConfig)), ltJaula, ekUtf8Bom);
  AGenerated := True;
end;

{ El manifiesto se escribe con el cerrojo de escritura, como todo lo que
  escribe: el build lo tomaba solo con el suyo, y un delphi_edit del .dproj
  a la vez se pisaba con el import que se anade aqui (quinta revision). }
procedure EnsureDeployManifest(const ADprojPath, APlat, ABdsRoot: string;
  out AGenerated: Boolean; const AConfig: string; ARecursos: PString);
begin
  EnterFileEdit;
  try
    EnsureDeployManifestNucleo(ADprojPath, APlat, ABdsRoot, AGenerated, AConfig, ARecursos);
  finally
    LeaveFileEdit;
  end;
end;

{ F2613 "Unit 'X' not found" / F1027 "Unit not found: 'X' or binary equivalents"
  (los compiladores LLVM de Delphi 13.2, Linux64 y Android64; medido el
  30-dic-2026) / F1026 "File not found: 'X.dcu'": the unit
  names the compiler could not resolve, in order, without duplicates. Por el
  CODIGO y el primer '...' que lo sigue, no por la prosa inglesa: un dcc
  traducido (dcc32370.de/.fr/.ja) dejaba missingUnits vacio y en quiet ni
  senal (lote 4 del censo de jueces, 18-oct-2026; 1.21.4). }
function MissingUnitsOf(const AErrors: TJSONArray): TArray<string>;
var
  I: Integer;
  L: TList<string>;
  Name: string;
begin
  L := TList<string>.Create;
  try
    for I := 0 to AErrors.Count - 1 do
    begin
      // por EL juez del codigo de la linea y su primera cita (CitaTrasElCodigo)
      Name := CitaTrasElCodigo(AErrors.Items[I].Value, 'F2613');
      if Name = '' then
        Name := CitaTrasElCodigo(AErrors.Items[I].Value, 'F1027');
      if Name = '' then
      begin
        Name := CitaTrasElCodigo(AErrors.Items[I].Value, 'F1026');
        // la extension como la compara NTFS (TieneExtension), no con el locale
        if TieneExtension(Name, ['.dcu']) then
          Name := Copy(Name, 1, Length(Name) - Length('.dcu'))
        else
          Name := '';
      end;
      if (Name <> '') and not L.Contains(Name) then
        L.Add(Name);
      if L.Count >= 10 then
        Break;
    end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

{ Los .pas que casan con AMascaras bajo ARaices, por EL recorredor y con la
  puerta de lectura sobre cada uno; fuera los artefactos (compilacion, las
  copias muertas del IDE, la papelera), juzgados bajo cada raiz. EL paseo de
  las fuentes de una unit: el de sus carpetas y el de sus nombres
  cualificados (UnitSourceFolders). }
function FuentesBajo(const ARaices, AMascaras: TArray<string>): TArray<string>;
var
  L: TList<string>;
  Files: TArray<string>;
begin
  L := TList<string>.Create;
  try
    for var Root in ARaices do
    begin
      try
        // por EL recorredor (WalkFiles): solo sigue los enlaces que esta
        // sesion puede leer y tolera una rama ilegible; GetFiles con
        // soAllDirectories cruzaba cualquier union (2h de la 1.18.4). Sin
        // entrar en los artefactos BAJO la raiz (WalkBajoLaRaiz): por la ruta
        // absoluta, una raiz que cuelga de una carpeta Release no daba ninguna
        // candidata. Se saltaba ademas toda carpeta con '\backup' en la ruta,
        // una gramatica sin juez (el IDE no escribe carpetas backup) que
        // casaba con \BackupService\ (A10 de la 1.23, medido)
        Files := WalkBajoLaRaiz(Root, AMascaras);
      except
        Continue; // an unreadable root is not the agent's problem
      end;
      for var F in Files do
      begin
        var Dir := TPath.GetDirectoryName(F);
        // y LA puerta de lectura sobre cada candidata: el paseo de la RTL
        // sigue los enlaces, y un junction de las raices a una carpeta de
        // fuera daba como candidata lo que la jaula no deja leer (medido el
        // 4-oct-2026, test_missing_units)
        if ReadPathDenied(Dir) <> '' then
          Continue;
        if not L.Contains(F) then
          L.Add(F);
      end;
    end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

{ Where a unit's .pas lives: in the session's own roots (its workspace and
  its references) first, then in the library zone (RAD Studio installs,
  registered components, GetIt catalog): the folders to add-searchpath.
  Field 2026-08-22: a Linux64 build needed 2 failed builds per component to
  locate OBR's and Steema's Source folders by hand. Shortest paths first in
  each group, at most 6; IDE artifacts, build output and this server's
  trash copies are skipped (SkipIdeArtifacts). Only the library zone was
  searched, and a unit of the workspace itself (a vendor folder of the
  project: MCPServer.Types) got no candidate (BUILD-042, 3-oct-2026). An
  unrestricted session (no roots) does not walk the whole disk.
  Y si no hay ninguna con ESE nombre, en ACualificadas los nombres
  CUALIFICADOS que si tienen fuente (Dialogs -> FMX.Dialogs, Vcl.Dialogs),
  en los mismos sitios, sin repetir, por orden y a lo sumo 6: la F2613 de
  una unit que el proyecto no resuelve con SUS ambitos (DCC_Namespace), que
  se arregla escribiendola cualificada y no con un search path (Hermes,
  punto 9 de la 1.18.2: uses Dialogs en FMX, y la pista mandaba a
  add-searchpath). El juez es lo que hay en disco, no una lista de ambitos.
  Vacio para una unit ya cualificada. }
function UnitSourceFolders(const AUnit: string; out ACualificadas: TArray<string>): TArray<string>;

  function Busca(const ARaices: TArray<string>): TArray<string>;
  var
    L: TList<string>;
  begin
    L := TList<string>.Create;
    try
      for var F in FuentesBajo(ARaices, [AUnit + '.pas']) do
      begin
        var Dir := TPath.GetDirectoryName(F);
        if not L.Contains(Dir) then
          L.Add(Dir);
      end;
      L.Sort(TComparer<string>.Construct(
        function(const A, B: string): Integer
        begin
          Result := Length(A) - Length(B);
          if Result = 0 then
            Result := CompareText(A, B);
        end));
      Result := L.ToArray;
    finally
      L.Free;
    end;
  end;

begin
  ACualificadas := [];
  var Sesion: TArray<string> := [];
  if HayJaula then
    Sesion := WorkspaceRoots + WorkspaceReadOnlyRoots;
  Result := Busca(Sesion);
  for var D in Busca(LibraryReadRoots) do
    if not RutaEnLista(D, Result) then
      Result := Result + [D];
  if Length(Result) > 6 then
    SetLength(Result, 6);
  if (Length(Result) > 0) or AUnit.Contains('.') then
    Exit;
  for var F in FuentesBajo(Sesion + LibraryReadRoots, ['*.' + AUnit + '.pas']) do
  begin
    var N := TPath.GetFileNameWithoutExtension(F);
    if IndexText(N, ACualificadas) < 0 then
      ACualificadas := ACualificadas + [N];
  end;
  TArray.Sort<string>(ACualificadas, TIStringComparer.Ordinal);
  if Length(ACualificadas) > 6 then
    SetLength(ACualificadas, 6);
end;

// Compiler directives that pull a FILE into the build: {$I}/{$INCLUDE} for
// source, {$R}/{$RESOURCE} for resources. The compiler opens whatever they
// name with the SERVER's own access, and what comes in leaves again two ways:
// baked into the binary (which delphi_package + delphi_fetch hand over) and
// quoted word by word in the compiler's errors when the file is not Pascal -
// measured 2026-08-25 with a text file outside every root, whose words came
// back as "Undeclared identifier: 'esto'", "'secreto'"...
//
// Same hole as the .rc of delphi_styles, different door, same answer: every
// path they name is resolved and checked against what the build may read (the
// roots and the IDE's library, Lsp.Puertas.LUGARES_DEL_BUILD) BEFORE msbuild
// starts. Wildcards ({$R *.res}, {$R *.dfm}) and relative names that stay
// inside are untouched - that is what an ordinary project uses.
//
// And the main source's IN (uses X in '...' of a .dpr, contains of a .dpk): dcc
// opens it like an {$I}, and nobody judged it - a uses X in 'C:\outside\X.pas'
// compiled (V14 of 1.23, measured live). Nor were the directives of a unit it
// reaches outside the project's folder: they are judged now like the folder's.

{ Un valor en el que no cabe una ruta: sin separadores ni unidad }
function SinRutaDentro(const S: string): Boolean;
begin
  Result := S.IndexOfAny(['\', '/', ':']) < 0;
end;

{ EL juez de un TROZO DE NOMBRE: lo que dcc pega, tal cual, a un nombre o a una carpeta que no es la del proyecto - la
  extension del binario (BUILD-100), un espacio de nombres (BUILD-102), lo mismo en un .cfg (BUILD-101) -. Con una ruta
  dentro sale de donde este build lee o escribe, y juzgarlo como una ruta desde la carpeta del proyecto no vale: no es
  desde ahi. '' lo es }
function EsTrozoDeNombre(const S: string): Boolean;
begin
  Result := not S.Contains('..') and SinRutaDentro(S) and ((S = '') or NombraUnFichero(S, False));
end;

{ EL juez de lo que el build lee (Lsp.Puertas.LUGARES_DEL_BUILD) para ARuta, por quienes
  niegan con un "esta FUERA" suyo (el include de BUILD-028, el IN de un uses, un enlace, una
  lectura del .dproj): True si se niega, y en ADentro la negativa del juez cuando NO es por el
  sitio - '' si es la de "fuera", que dice quien llama -. Una carpeta que distingue
  mayusculas esta DENTRO de la jaula, y el build decia que el .inc estaba fuera (W18 de la
  1.35, medido con test_jaula_build_135): esa negativa se da tal cual, con su carpeta. }
function LecturaDelBuildDenegada(const ARuta: string; out ADentro: string): Boolean;
begin
  ADentro := LugarDeLecturaDenegado(ARuta, LUGARES_DEL_BUILD);
  Result := ADentro <> '';
  if Result and not EsMsg(ADentro, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT) then
    ADentro := '';
end;

{ EL recorrido de la puerta del build: los ficheros de ADir por EL recorredor (WalkFiles), y
  lo que no pudo revisar no se compila, porque dcc si lo lee: en ASaltada la negativa de la
  primera carpeta que salto (GUARD-049, distingue mayusculas; GUARD-040, no se deja listar),
  '' si ninguna, y entonces los ficheros. Lo hacia uno de los dos recorridos de la puerta (el
  del arbol del proyecto); el de las carpetas del search path se callaba, y una carpeta que
  distingue, puesta en el search path, se compilaba sin que nadie juzgara sus fuentes
  (revisores de paisaje y de confinamiento de la 1.35, MEDIDO: el exe llevo lo de fuera que
  incluia, y antes de W18 era BUILD-028). }
function FicherosQueRevisaLaPuerta(const ADir: string; const AMascaras: TArray<string>;
  ARecursivo, AConEnlacesFuera: Boolean; out ASaltada: string): TArray<string>;
begin
  var Antes := Length(CarpetasSaltadas);
  Result := WalkFiles(ADir, AMascaras, False, ARecursivo, nil, AConEnlacesFuera);
  var Despues := CarpetasSaltadas;
  ASaltada := '';
  if Length(Despues) > Antes then
  begin
    ASaltada := Despues[Antes];
    Result := nil;
  end;
end;

// Las directivas de AFichero que meten un fichero en el build ($I, $R), cada
// una donde la abre dcc (lo relativo desde la carpeta del fuente; "\x" y "X:y"
// desde ACarpetaDelBuild, la de dcc) y por el juez de lo que el build lee: ''
// o la negativa (BUILD-028, o BUILD-057 si no se sabe que fichero es). Lo que
// no se deja leer no se juzga: tampoco lo abre dcc. La pregunta de cada
// fuente que el build
// lee: los de la carpeta del proyecto, los que alcanza su in y los de las
// carpetas de la jaula de sus search paths (V14 de la 1.23).
// ABusqueda: las carpetas de la jaula de su search path, donde dcc busca un {$I} relativo que
// no esta junto al fuente (IncludePath = $(UnitSearchPath), CodeGear.Delphi.Targets:149).
// APendientes (opcional): la primera pasada, la de la carpeta del proyecto, va ANTES que el
// search path se sepa (el orden de sus negativas: el in del .dpr antes que el .dproj, V14 de la
// 1.23); lo que no encuentra se apunta aqui, una vez por carpeta y ruta, y se juzga despues
// (IncludesAplazadosDenegados). ABase y ANivel: la carpeta y el nivel de AFichero si no es el
// fuente que se compila; ASolo: de AFichero, solo la directiva que se aplazo (Junto: la ruta,
// exacta, donde se busco junto al fuente y no estaba).
type
  TIncludeAplazado = record
    Base, Junto, Fichero: string;
    Nivel: Integer;
  end;

function DirectivasDenegadas(const AFichero, ACarpetaDelBuild: string; const ABusqueda: TArray<string>;
  APendientes: TList<TIncludeAplazado> = nil; const ABase: string = ''; ANivel: Integer = 0;
  const ASolo: string = ''; AMemo: TDictionary<string, string> = nil; AIns: TList<string> = nil;
  const AToolDelMotor: string = ''): string;
const
  // los {$I} dentro de {$I} que se siguen; mas hondo, no se aprueba
  MAX_NIVEL_DE_INCLUDES = 32;
var
  Vistos: TArray<string>;
  Base, Solo: string;

  // la negativa de una directiva: la del build (ADelBuild, ya compuesta donde se decide: cada mensaje sale por
  // su helper, test_catalogo), o la de una tool del motor (IncludeDeFuera)
  function Niega(const ADelBuild: string; const AD: TDirectivaFichero; const AFich: string): string;
  begin
    if AToolDelMotor <> '' then
      Result := MsgFmt(SR_LSP_INCLUDE_FUERA_FMT, [LineaCitada(AD.Texto), TPath.GetFileName(AFich), AToolDelMotor])
    else
      Result := ADelBuild;
  end;

  // el {$I} de AFich que no esta ni junto al fuente (ACand, donde se busco) ni en la carpeta del
  // build, para despues: una vez por carpeta y fichero buscado (todas las unidades de una carpeta
  // con el mismo {$I Defines.inc} son un solo juicio), por sus rutas EXACTAS, no por sus claves:
  // en una carpeta que distingue mayusculas {$I x.inc} y {$I X.inc} son dos ficheros, y con la
  // clave solo se buscaba uno en el search path (H1 de la ronda de revisores de la 1.35)
  procedure Aplaza(const ACand, AFich: string; ANivel: Integer);
  begin
    for var P in APendientes do
      if (P.Junto = ACand) and (P.Base = Base) then
        Exit;
    var Nuevo: TIncludeAplazado;
    Nuevo.Base := Base;
    Nuevo.Junto := ACand;
    Nuevo.Fichero := AFich;
    Nuevo.Nivel := ANivel;
    APendientes.Add(Nuevo);
  end;

  // LOS ficheros que dcc puede abrir por un {$I ARuta} de un fuente de Base, por EL resolutor de una
  // ruta leida (Lsp.Rutas.RutaDesde). Junto al fuente, si esta ahi: lo busca ahi primero (medido) y
  // AJunto. Si no, TODOS los de su carpeta de trabajo y de su search path que lo tengan: el orden en
  // que dcc los recorre no se ha medido, y el del documento no es el suyo (4S2 de la ronda 4 de la
  // 1.35, medido: con '..\j2;$(DCC_UnitSearchPath)' en la config, como lo escribe el IDE, dcc abrio el
  // a.txt de j2 y el servidor juzgaba el de j1; S5 de la revision 3: uno del search path con un
  // {$I C:\Windows\win.ini} dentro compilaba). Sin extension, tambien con .pas (medido: con foo y
  // foo.pas lee foo.pas; con solo foo.pas compila). Una ruta a medias ("\x", "X:y") la abre dcc
  // desde la suya y no la busca
  function LosQueAbreDcc(const ARuta: string; const AExtensiones: TArray<string>; out AJunto: Boolean): TArray<string>;
  begin
    Result := [];
    AJunto := False;
    var Nombres: TArray<string> := [ARuta];
    // (con sus barras de Windows: ExtractFileExt no parte por '/', y {$I sub.d/foo} no tenia extension
    // para el; revisor del paisaje, ronda 5). AExtensiones: las que puede poner dcc a un nombre sin
    // ella (.pas a un include, .res a un recurso, la de un objeto a un {$L})
    if ExtractFileExt(ConBarrasDeWindows(ARuta)) = '' then
    begin
      Nombres := [];
      for var E in AExtensiones do
        Nombres := Nombres + [ARuta + E];
      Nombres := Nombres + [ARuta];
    end;
    for var N in Nombres do
    begin
      var Junto := RutaDesde(Base, N, ACarpetaDelBuild);
      if (Junto <> '') and TFile.Exists(Junto) and (IndexStr(Junto, Result) < 0) then
        Result := Result + [Junto];
    end;
    AJunto := Length(Result) > 0;
    if AJunto or EsRutaAMedias(ARuta) then
      Exit;
    for var N in Nombres do
      for var C in [ACarpetaDelBuild] + ABusqueda do
      begin
        var Cand := RutaDesde(C, N);
        // (sin repetir la MISMA ruta, exacta: dos carpetas del search path que solo se distinguen
        // por mayusculas son dos sitios donde dcc busca; H1 de la ronda de revisores de la 1.35)
        if (Cand <> '') and TFile.Exists(Cand) and (IndexStr(Cand, Result) < 0) then
          Result := Result + [Cand];
      end;
  end;

  // AFich, un fichero que dcc lee como fuente. Sus relativos los abre desde Base,
  // la carpeta del fuente que se compila, TAMBIEN los de un $I dentro de otro
  // (medido el 17-dic-2026: un {$I B.inc} de lib\sub\A.inc, traido por lib\U.pas,
  // abre lib\B.inc; sin el, F1026, no cae a lib\sub\B.inc)
  function JuzgaSinMemo(const AFich: string; ANivel: Integer): string; forward;

  // un fichero INCLUIDO, una vez por puerta: su veredicto depende de el, de la carpeta
  // desde la que se resuelve lo relativo (Base) y de su nivel. La puerta lo releia y lo
  // juzgaba otra vez por CADA unidad que lo incluye (L14 de la 1.35, medido: 500 unidades
  // con un cierre de includes grande, 3,2 s frente a 0,7 s). Lo que niega para la puerta:
  // ningun veredicto a medias se reutiliza. La clave, EXACTA: con la de ruta (sin mayusculas),
  // en una carpeta que las distingue un A.inc inocente tapaba al a.inc con un {$I <fuera>} y dcc
  // lo leia (H1 de la ronda de revisores de la 1.35, medido)
  function Juzga(const AFich: string; ANivel: Integer): string;
  begin
    var Clave := '';
    if (AMemo <> nil) and (ANivel > 0) and (Solo = '') then
    begin
      // (separados por un tabulador, que no va en una ruta)
      Clave := AFich + #9 + Base + #9 + IntToStr(ANivel);
      if AMemo.TryGetValue(Clave, Result) then
        Exit;
    end;
    Result := JuzgaSinMemo(AFich, ANivel);
    if Clave <> '' then
      AMemo.AddOrSetValue(Clave, Result);
  end;

  function JuzgaSinMemo(const AFich: string; ANivel: Integer): string;
  var
    Txt, Enc, Cand: string;
  begin
    Result := '';
    // (exacto, por lo mismo que la clave de Juzga: H1)
    if IndexStr(AFich, Vistos) >= 0 then
      Exit;
    Vistos := Vistos + [AFich];
    // el filtro de ASolo, solo para el fichero de la llamada: lo que ese traiga, entero
    var Filtro := Solo;
    Solo := '';
    try
      Txt := PatchLoadText(AFich, Enc);
    except
      Exit;
    end;
    // (AIns: AFichero es la fuente principal, PrincipalDenegada) lo que nombra con IN, tambien el fichero que
    // incluye. dcc lo abre desde la carpeta del BUILD, la del .dproj, y solo desde ella (medido el
    // 22-dic-2026): se juzgaba desde la de la fuente, y con <MainSource>a\b\c\P.dpr un in '..\..\X.pas' que
    // visto desde alli quedaba dentro metia en el exe uno de fuera de las raices. La ruta se juzga exista o
    // no: decir "existe" de una de fuera seria un oraculo
    if AIns <> nil then
      for var U in InsDelTexto(Txt) do
      begin
        var Suya := RutaDesde(ACarpetaDelBuild, U.Ruta);
        if Suya = '' then
          Exit(MsgFmt(SR_BUILD_IN_NO_VERIFICABLE_FMT, [U.Unidad, U.Ruta, TPath.GetFileName(AFich)]));
        var DelIde: string;
        if LecturaDelBuildDenegada(Suya, DelIde) then
          Exit(IfThen(DelIde <> '', DelIde,
            MsgFmt(SR_BUILD_IN_FUERA_FMT, [U.Unidad, U.Ruta, TPath.GetFileName(AFich)])));
        if not AIns.Contains(Suya) then
          AIns.Add(Suya);
      end;
    // la directiva de la EXTENSION del binario (E, EXTENSION): dcc pega su argumento al nombre tal cual, y con una
    // ruta dentro - barras y ".." - el binario sale donde diga el fuente, fuera de lo que este build escribe
    // (BUILD-100; rev7 de la 1.38, medido: desde un rename en preview caia en la carpeta del propio servidor, y por
    // delphi_build tambien en la 1.37.0). Solo un trozo de nombre, por EL juez de la casa (EsTrozoDeNombre); un +
    // o un - sin comillas es un interruptor. No es de las tools del motor: ellas no compilan
    if AToolDelMotor = '' then
      for var X in DirectivasPascal(Txt, '$', True) do
        if (X.Nombre = 'E') or (X.Nombre = 'EXTENSION') then
          for var T in TrozosDeDirectiva(X.Argumento, 1) do
            if not ((T.Comilla = #0) and ((T.Texto = '+') or (T.Texto = '-'))) and not EsTrozoDeNombre(T.Texto) then
              Exit(MsgFmt(SR_BUILD_EXTENSION_CON_RUTA_FMT,
                [LineaCitada(Copy(Txt, X.Inicio, X.Largo)), TPath.GetFileName(AFich)]));
    // EL lector de estas directivas es Lsp.ProjectUnits.DirectivasDeFichero:
    // lo comparte con la mudanza de delphi_move, que las re-apunta.
    for var D in DirectivasDeFichero(Txt) do
    begin
      if (AToolDelMotor <> '') and not D.DeInclude then
        Continue;
      // como la abre dcc (EL resolutor): lo relativo desde la carpeta del
      // fuente, "\x" y "X:y" desde la suya. Se juzgaban en la unidad del
      // PROCESO del servidor (A9b de la 1.23, medido). Una "X:y" de otra
      // unidad dcc la abre desde una carpeta que no nombra nadie: se niega
      Cand := RutaDesde(Base, D.Ruta, ACarpetaDelBuild);
      // de la llamada que juzga un aplazado, solo ese: el que se busco en el mismo sitio
      if (Filtro <> '') and ((Cand = '') or (Cand <> Filtro)) then
        Continue;
      if Cand = '' then
      begin
        if EsRutaAMedias(D.Ruta) then
          Exit(Niega(MsgFmt(SR_BUILD_INCLUDE_NO_VERIFICABLE_FMT, [LineaCitada(D.Texto), TPath.GetFileName(AFich)]), D, AFich));
        Continue; // no es una ruta: dcc tampoco la abre
      end;
      // por EL juez de lo que el build lee (Lsp.Puertas.LUGARES_DEL_BUILD): el
      // de la jaula del agente negaba aqui la biblioteca que el search path
      // dejaba leer con un $I suelto (A9 de la 1.27)
      var Dentro: string;
      if LecturaDelBuildDenegada(Cand, Dentro) then
        Exit(IfThen(Dentro <> '', Dentro,
          Niega(MsgFmt(SR_BUILD_INCLUDE_OUTSIDE_FMT, [LineaCitada(D.Texto), TPath.GetFileName(AFich)]), D, AFich)));
      // ...y lo que ESE trae: dcc lee un $I como fuente, con sus propias
      // directivas. Se juzgaba un nivel: un .inc de la jaula con un $I de
      // C:\Windows\win.ini compilaba y dcc citaba lo de fuera en su error
      // (medido el 17-dic-2026 en produccion; revisor de build de la 1.35)
      // ...y si junto al fuente no esta, TODOS los que pudiera abrir dcc: un {$I} por su search path y
      // un {$R} por su ResourcePath (H8 de la ronda 4 de la 1.35, MEDIDO: DCC_ResourcePath=..\ y
      // {$R ..\fuera\s.res} metian el RCDATA en el exe), por el mismo juez (LosQueAbreDcc). Un {$R}
      // con '*' es el de su unidad, junto a ella (*.dfm, *.res): no se busca
      if not D.DeInclude and D.Ruta.Contains('*') then
        Continue;
      var Junto: Boolean;
      // (un {$L} sin extension: la de un objeto COFF de Windows o ELF de Android y Linux, las dos: la
      // que pone cada compilador no se ha medido)
      var Extensiones: TArray<string> := ['.res'];
      if D.DeInclude then
        Extensiones := ['.pas']
      else if D.DeObjeto then
        Extensiones := ['.obj', '.o'];
      var Abiertos := LosQueAbreDcc(D.Ruta, Extensiones, Junto);
      // no estaba junto al fuente y el search path aun no se sabe (la primera pasada): se juzga otra
      // vez cuando se sepa (IncludesAplazadosDenegados), lo de ahora tambien
      if not Junto and (APendientes <> nil) and not EsRutaAMedias(D.Ruta) then
        Aplaza(Cand, AFich, ANivel);
      for var A in Abiertos do
        if LecturaDelBuildDenegada(A, Dentro) then
          Exit(IfThen(Dentro <> '', Dentro,
            Niega(MsgFmt(SR_BUILD_INCLUDE_OUTSIDE_FMT, [LineaCitada(D.Texto), TPath.GetFileName(AFich)]), D, AFich)));
      // un recurso no se lee como fuente: sus directivas, no
      if not D.DeInclude then
        Continue;
      if (Length(Abiertos) > 0) and (ANivel >= MAX_NIVEL_DE_INCLUDES) then
        Exit(Niega(MsgFmt(SR_BUILD_INCLUDE_NO_VERIFICABLE_FMT, [LineaCitada(D.Texto), TPath.GetFileName(AFich)]), D, AFich));
      for var A in Abiertos do
      begin
        Result := Juzga(A, ANivel + 1);
        if Result <> '' then
          Exit;
      end;
    end;
  end;

begin
  Vistos := [];
  Base := (if ABase <> '' then ABase else TPath.GetDirectoryName(AFichero));
  Solo := ASolo;
  Result := Juzga(AFichero, ANivel);
end;

function IncludeDeFuera(const AFicheros, ABusqueda: TArray<string>; const ACarpetaDelBuild, ATool: string): string;
begin
  Result := '';
  var Unicos: TArray<string> := [];
  var Hechos := TDictionary<string, Boolean>.Create; // cada uno, una vez; por su ruta EXACTA (H1 de la 1.35)
  try
    for var F in AFicheros do
      if not Hechos.ContainsKey(F) then
      begin
        Hechos.Add(F, True);
        Unicos := Unicos + [F];
      end;
  finally
    Hechos.Free;
  end;
  if Length(Unicos) = 0 then
    Exit;
  // Antes de juzgar ninguno, cuales PUEDEN llevar un include, por sus bytes (Lsp.Pascal.PuedeLlevarUnInclude) y,
  // por la red, varios a la vez: se leian, se decodificaban y se analizaban TODOS en cada completion y en cada
  // signature, y casi ninguno lleva uno (medido el 24-dic-2026 con 115 unidades en el NAS: 3,7 s mas por llamada
  // juzgandolos todos, 2,6 asi; lo que queda es la puerta de leer, fichero a fichero). SIN memoria entre llamadas,
  // a proposito: seria una decision de la jaula guardada por un sello, para dos tools que casi nadie llama (3 de
  // 5.194 llamadas de produccion). El que no se deja leer va al juez, que dice lo suyo
  var Puede: TArray<Boolean>;
  SetLength(Puede, Length(Unicos));
  VariasALaVez(Unicos[0], Length(Unicos),
    procedure(N: Integer)
    begin
      try
        Puede[N] := PuedeLlevarUnInclude(LeeBytes(Unicos[N], [ltJaula]));
      except
        Puede[N] := True;
      end;
    end);
  var Memo := TDictionary<string, string>.Create;
  try
    for var N := 0 to High(Unicos) do
      if Puede[N] then
      begin
        Result := DirectivasDenegadas(Unicos[N], ACarpetaDelBuild, ABusqueda, nil, '', 0, '', Memo, nil, ATool);
        if Result <> '' then
          Exit;
      end;
  finally
    Memo.Free;
  end;
end;

// Los {$I} que la primera pasada apunto en APendientes, ahora con el search path de la jaula
// sabido (LecturasDelBuildDenegadas lo reune): cada uno en el fichero que lo tiene, a su nivel y
// desde su carpeta, por EL juez (DirectivasDenegadas con ASolo). Sin search path, nada: la
// primera pasada ya busco en la carpeta del build (S5 de la revision 3 de la 1.35)
function IncludesAplazadosDenegados(const ADprojPath: string; const APendientes: TList<TIncludeAplazado>;
  const ABusqueda: TArray<string>): string;
begin
  Result := '';
  if Length(ABusqueda) = 0 then
    Exit;
  var CarpetaDelBuild := CarpetaDelDproj(ADprojPath);
  for var P in APendientes do
  begin
    Result := DirectivasDenegadas(P.Fichero, CarpetaDelBuild, ABusqueda, nil, P.Base, P.Nivel, P.Junto);
    if Result <> '' then
      Exit;
  end;
end;

// EL juicio de una fuente que COMPILA este build (AFuente, un .dpr o un .dpk): su clausula se tiene que poder
// leer (USES-026), todos los in '...' que nombra - en cualquier clausula, rama o fichero que incluya - tienen
// que ser de lo que un build lee, y las directivas de cada una de esas unidades tambien. Lo piden las del
// <MainSource> escrito (IncludeDirectivesDenied, lo primero que se dice) y las que msbuild resuelve
// (LecturasDelBuildDenegadas): con <DelphiCompile Include="Otro.dpr">, un $(X) o un %2E en el nombre, dcc
// compilaba otra fuente que la que se leia (medido el 22-dic-2026: un uses de fuera de las raices en el exe)
function PrincipalDenegada(const ACarpetaDelBuild, AFuente: string; const ABusqueda: TArray<string>;
  APendientes: TList<TIncludeAplazado> = nil): string;
var
  Unidades, Escritas, Rutas: TArray<string>;
begin
  // una que no se deja leer no la abre dcc tampoco
  try
    Result := LecturasDelIn(AFuente, Unidades, Escritas, Rutas);
  except
    Result := '';
  end;
  if Result <> '' then
    Exit;
  var Ins := TList<string>.Create;
  try
    Result := DirectivasDenegadas(AFuente, ACarpetaDelBuild, ABusqueda, APendientes, '', 0, '', nil, Ins);
    for var U in Ins do
      if Result = '' then
        Result := DirectivasDenegadas(U, ACarpetaDelBuild, ABusqueda, APendientes);
  finally
    Ins.Free;
  end;
end;

// APendientes: los {$I} relativos que no se encuentran sin el search path (DirectivasDenegadas)
function IncludeDirectivesDenied(const ADprojPath: string; APendientes: TList<TIncludeAplazado>): string;
var
  Base, CarpetaDelBuild: string;
  Files: TList<string>;
begin
  Result := '';
  // la carpeta en la que corre dcc (msbuild arranca en la del .dproj)
  CarpetaDelBuild := CarpetaDelDproj(ADprojPath);
  // lo que compila: su <MainSource>, no el fuente de su nombre (FuentesDelProyecto;
  // R1 de los revisores de la 1.33: con <MainSource>..\Otro\Main.dpr los IN y las
  // directivas de Main.dpr no los juzgaba nadie). Y sus carpetas, donde dcc busca
  // las unidades antes que en el search path
  var Fuentes := FuentesDelProyecto(TPath.GetFullPath(ADprojPath));
  var Arboles: TArray<string> := [CarpetaDelBuild];
  Files := TList<string>.Create;
  try
    for var Dpr in Fuentes do
    if TFile.Exists(Dpr) then
    begin
      var SuCarpeta := TPath.GetDirectoryName(Dpr);
      if not RutaDentroDe(CarpetaDelBuild, SuCarpeta) and (IndexStr(SuCarpeta, Arboles) < 0) then
        Arboles := Arboles + [SuCarpeta];
      // (1.21.2) un fichero con OTRO nombre que esta sesion no puede leer
      // (un enlace duro a uno de fuera) lo leeria el compilador por este
      if EnlaceDuroIlegible(Dpr) <> '' then
        Exit(MsgFmt(SR_BUILD_ENLACE_DURO_FMT, [TPath.GetFileName(Dpr)]));
      Files.Add(Dpr);
      Result := PrincipalDenegada(CarpetaDelBuild, Dpr, [], APendientes);
      if Result <> '' then
        Exit;
    end;
    // Everything the compiler could reach from the project's own folder (and
    // from its main source's, Arboles). Not
    // the .dproj's unit list: a unit can be pulled in by a search path and
    // still carry a directive, and this check is cheap enough to be broad.
    // por EL recorredor (WalkFiles): solo sigue los enlaces que esta sesion
    // puede leer (TDirectory con soAllDirectories cruzaba una union y leia
    // lo de detras: medida M1). TODO el arbol, no solo los fuentes (1.21.2):
    // la pregunta del enlace duro es de cada fichero (.pas, .inc, .res,
    // .ico...), y de los fuentes, ademas, sus directivas
    // lo que el recorrido no pudo revisar no se compila: dcc si lo lee (W18 de la 1.35: una carpeta
    // que distingue mayusculas se salta; una que no se deja listar pero cuyos ficheros si se leen por
    // su nombre, tambien). La negativa es la suya (GUARD-049, GUARD-040)
    for Base in Arboles do
    if TDirectory.Exists(Base) then
    begin
      var Saltada: string;
      var DelArbol := FicherosQueRevisaLaPuerta(Base, ['*'], True, True, Saltada);
      if Saltada <> '' then
        Exit(Saltada);
      for var SF in DelArbol do
      begin
        if EnlaceDuroIlegible(SF) <> '' then
          Exit(MsgFmt(SR_BUILD_ENLACE_DURO_FMT, [TPath.GetFileName(SF)]));
        // ...y un fichero del arbol que es un ENLACE cuyo destino REAL sale de
        // las raices (un symlink o una junction): dcc lo sigue y leeria el de
        // fuera. El gate de la ruta del proyecto no veia estos; los de IN ya
        // van por el juez del build (V14), y uno a DENTRO (real en la jaula) no
        // cae aqui (V3 de la 1.23)
        // El juez resuelve la ruta REAL (coste): solo hace falta para un
        // ENLACE, lo unico del arbol que puede salir -WalkFiles ya garantiza que
        // un fichero normal esta dentro de las raices, y el enlace duro lo vio la
        // linea de arriba-. Asi el gate no paga RealPath por cada .pas de un
        // arbol grande (revisor V3)
        var Dentro: string;
        if EsEnlace(SF) and LecturaDelBuildDenegada(SF, Dentro) then
          Exit(IfThen(Dentro <> '', Dentro, MsgFmt(SR_BUILD_FUENTE_ENLACE_FUERA_FMT, [TPath.GetFileName(SF)])));
        if EsRutaDeFuente(SF) and not Files.Contains(SF) then
          Files.Add(SF);
      end;
    end;
    // los incluidos que comparten las unidades, juzgados una vez (L14 de la 1.35)
    var Memo := TDictionary<string, string>.Create;
    try
      for var F in Files do
      begin
        Result := DirectivasDenegadas(F, CarpetaDelBuild, [], APendientes, '', 0, '', Memo);
        if Result <> '' then
          Exit;
      end;
    finally
      Memo.Free;
    end;
  finally
    Files.Free;
  end;
end;

{ Donde deja este build lo que produce, y si esta sesion puede escribir
  alli: la pregunta de todo escritor (EscrituraDenegada), para CADA carpeta
  de salida que declaran el .dproj y sus .optset (BuildOutputDirs), ANTES de
  que msbuild arranque - un Clean borra en esas mismas carpetas. El gate de
  la ruta del proyecto no bastaba: un .dproj con DCC_ExeOutput absoluto
  fuera de las raices dejaba App.exe y App.rsm fuera de la jaula (medido en
  vivo, 25-sep-2026). Una salida que no se sabe resolver no se aprueba.
  Las que el proyecto NO declara y el build SUPLE (SALIDAS_QUE_SUPLE_EL_BUILD:
  la carpeta del binario de este build, dentro del proyecto,
  BuildOutputDefault) salen en ASuplidas, juzgadas por los MISMOS jueces que
  las declaradas; una que no se supliera se pediria (BUILD-030; desde la 1.30
  se suplen las cuatro que BuildOutputUndeclared puede pedir, la .hpp tambien).
  Lo que el proyecto declara, sea lo que sea, se respeta tal cual. }
function SalidaDenegada(const ADprojPath, APlat, ACfg: string;
  out ASuplidas: TArray<TBuildOutputDir>): string;
begin
  Result := '';
  ASuplidas := nil;
  // La que NO declara la pone el IDE fuera del proyecto (David, 25-sep-2026).
  // Hasta la 1.21.2 se rechazaba; desde la 1.21.3 el build la suple el mismo
  // sin tocar el .dproj (David, 21-oct-2026: un proyecto real de veinte anos
  // compilaba en el IDE y aqui no, y el IDE dejo 14 .dcu de un componente en
  // Program Files).
  for var Falta in BuildOutputUndeclared(ADprojPath, APlat, ACfg) do
  begin
    // segunda barrera: hoy las cuatro que puede pedir BuildOutputUndeclared se
    // suplen (la .hpp desde la 1.30); una que se le anada sin suplirla se niega
    if not MatchText(Falta, SALIDAS_QUE_SUPLE_EL_BUILD) then
      Exit(MsgFmt(SR_BUILD_OUTPUT_UNDECLARED_FMT, [Falta]));
    var Suplida := BuildOutputDefault(ADprojPath, APlat, ACfg);
    Suplida.Tag := Falta;
    ASuplidas := ASuplidas + [Suplida];
  end;
  // ...y cada carpeta, declarada o suplida, por los mismos jueces
  var Salidas := BuildOutputDirs(ADprojPath, APlat, ACfg) + ASuplidas;
  for var S in Salidas do
  begin
    if S.Dir = '' then
      Exit(MsgFmt(SR_BUILD_OUTPUT_UNRESOLVED_FMT, [S.Tag, S.Value]));
    // la puerta de escribir y lo protegido que CONTIENE: dcc escribe alli ficheros con el nombre
    // que pone el PROYECTO, y un P.exe que ReadOnlyPaths nombraba dentro se reescribia (medido el
    // 14-oct, teoria del revisor del 2s; la regla del 2r: un destino que contiene un lugar
    // protegido, como MOVE-020). UNA pregunta, la de Lsp.Guard (DestinoDenegado)
    var Motivo := DestinoDenegado(S.Dir);
    if Motivo <> '' then
      Exit(MsgFmt(SR_BUILD_OUTPUT_DENIED_FMT, [S.Tag, S.Value, Motivo]));
  end;
  // los recursos que los targets compilan junto al .dproj (BuildResourceFiles):
  // el .res de version se reescribe en cada build que la lleva
  for var F in BuildResourceFiles(ADprojPath) do
  begin
    var Motivo := EscrituraDenegada(F);
    if Motivo <> '' then
      Exit(MsgFmt(SR_BUILD_OUTPUT_DENIED_FMT, ['BRCC_OutputDir', TPath.GetFileName(F), Motivo]));
  end;
end;

{ Los SDK que el IDE tiene registrados para una plataforma: los <nombre>.sdk
  de su APPDATA cuyo Profile_platform coincide. UN SDK = UNA CARPETA y aqui se
  decide con cual se compila - la misma idea que los SDK de Android. }
function SdksDePlataforma(const AVersion, APlat: string): TArray<string>;
var
  F, Xml: string;
  L: TStringList;
begin
  Result := nil;
  L := TListaDeRutas.Create; // como los compara NTFS: el locale juntaba dos (Lsp.Rutas)
  try
    L.Sorted := True;
    // por LOS lectores: la lista de los .sdk del IDE (SdksDelIde) y su
    // plataforma (CamposDePerfil); eran un GetFiles y una regex propios
    for F in SdksDelIde(AVersion) do
    begin
      Xml := '';
      try
        Xml := LeeTexto(F, [ltIde]);
      except
        Continue;
      end;
      if SameText(CamposDePerfil(Xml).Plataforma.Trim, APlat.Trim) then
        L.Add(TPath.GetFileName(F));
    end;
    Result := L.ToStringArray;
  finally
    L.Free;
  end;
end;

function SdkDelIde(const AVersion, APlat, APedido: string): string;
begin
  Result := '';
  var Lista := SdksDePlataforma(AVersion, APlat);
  // la lista sale de TListaDeRutas: se elige en ella con el MISMO juez, NTFS
  var I := IndiceDeRuta(NombreDeSdk(APedido.Trim), Lista);
  if I >= 0 then
    Result := Lista[I];
end;

{ El SDK que el SDK MANAGER de esa version tiene por defecto para la
  plataforma (Default_<Plataforma> de PlatformSDKs). Es la eleccion explicita
  del operador en el IDE, asi que manda sobre cualquier adivinanza nuestra. }
function SdkQueTomaElBuild(const AVersion, APlat: string; out AEsElDelIde: Boolean): string;
begin
  Result := SdkPorDefectoDelIde(AVersion, APlat);
  AEsElDelIde := (Result <> '') and TFile.Exists(RutaDeSdk(AVersion, Result));
  if AEsElDelIde then
    Exit;
  Result := NombreDeSdk(CanonicalPlatform(APlat));
  if (CanonicalPlatform(APlat) <> '') and TFile.Exists(RutaDeSdk(AVersion, Result)) then
    Exit;
  var Cand := SdksDePlataforma(AVersion, APlat);
  Result := (if Length(Cand) = 1 then Cand[0] else '');
end;

function SdkPorDefectoDelIde(const AVersion, APlat: string): string;
begin
  // por EL lector de la configuracion del IDE y EL nombre del valor (Lsp.Discovery):
  // era el mismo lector reescrito, con el nombre compuesto a mano (P7)
  Result := IdeConfigValue(AVersion, CLAVE_DE_LOS_SDKS, ValorPorDefectoDePlataforma(APlat)).Trim;
end;

{ El perfil que el IDE tiene para la plataforma (Default_<Plataforma> de
  RemoteProfiles): el que su Project Manager ensena y con el que despliega,
  UNO para todos sus proyectos - el IDE no guarda un perfil por proyecto
  (medido en el IDE con David el 24-oct-2026: cambiarlo no toca ni el .dproj
  ni el .dproj.local). El gemelo de SdkPorDefectoDelIde. }
function PerfilPorDefectoDelIde(const AVersion, APlat: string): string;
begin
  Result := IdeConfigValue(AVersion, CLAVE_DE_LOS_PERFILES, ValorPorDefectoDePlataforma(APlat)).Trim;
end;

// (PropiedadDelProyecto, lo que el proyecto declara para un build - PlatformSDK, Profile -,
// vive en Lsp.Dproj: tambien lo lee la fuente principal de un build, C4 de la 1.35)

{ El SDK que declara EL PROYECTO (propiedad PlatformSDK, que es la que lee
  CodeGear.Profiles.Targets). El modelo del IDE es que cada proyecto diga con
  cual se compila; si lo dice, no se le pisa. }
function ProyectoDeclaraSdk(const ADproj, APlat, AConfig: string; out ASdk: string): Boolean;
begin
  ASdk := PropiedadDelProyecto(ADproj, APlat, AConfig, 'PlatformSDK');
  Result := ASdk <> '';
end;

{ "cannot find -lz": el enlazador busca el nombre de DESARROLLO (libz.so), y
  un sysroot traido de una maquina sin el paquete -dev solo trae libz.so.1.
  Completar el sysroot entero al bajarlo no vale: en un Zorin son 2.117
  nombres y 2,2 GB de copias (medido 2026-09-22). Aqui se completa SOLO lo
  que un build pide, con una copia (Windows no tiene enlaces simbolicos sin
  privilegio) de la version con nombre mas corto que haya en las carpetas del
  Profile_librarypath del .sdk, y el build se repite una vez. Un libX.so que
  ya exista no se toca nunca (libc.so es un guion del enlazador, no una
  libreria): se mira antes, y si apareciese en ese instante la puerta de
  escribir lo copia antes de pisarlo. Devuelve cuantos completo; ANota explica
  lo hecho, si de alguna no hay NINGUNA version que a esa maquina le falta la
  libreria misma (BUILD-035), y si la puerta nego escribirla, por que
  (BUILD-047). }
function LibreriasQueNoEncuentra(const AOutput: string): TArray<string>;
var
  M: TMatch;
  Ya: Boolean;
begin
  Result := [];
  for M in TRegEx.Matches(AOutput, '(?:cannot find|unable to find library) -l([A-Za-z0-9_+.\-]+)') do
  begin
    Ya := False;
    for var N in Result do
      if N = M.Groups[1].Value then
        Ya := True;
    if not Ya then
      Result := Result + [M.Groups[1].Value];
  end;
end;

function CompletaEnlacesDev(const AVersion, ASdkFile, AOutput: string;
  out ANota: string): Integer;
var
  Xml, Rutas, Dir, Dev, Mejor, Hechos, Faltan, Negadas, Motivo: string;
  Vars: TStringList;
  Carpetas: TArray<string>;
  Hecho: Boolean;
begin
  Result := 0;
  ANota := '';
  try
    Xml := LeeTexto(RutaDeSdk(AVersion, ASdkFile), [ltIde]);
  except
    Exit;
  end;
  Rutas := TagValue(Xml, 'Profile_LibraryPath');
  if Rutas = '' then
    Exit;
  // por EL lector de listas con la tabla del IDE de esa version: las macros
  // antes de partir, sin lo que no expande, lo vacio ni lo relativo (se miraba
  // contra la carpeta del servidor), cada carpeta una vez. La partia a mano
  // (C8 del revisor del paisaje del cierre de la 1.26)
  Vars := TStringList.Create;
  try
    TablaDeMacrosDelIde(AVersion, Vars);
    Carpetas := CarpetasDeUnaLista(Rutas, '', Vars);
  finally
    Vars.Free;
  end;
  Hechos := '';
  Faltan := '';
  Negadas := '';
  begin
    // por EL lector de las dos formas del enlazador, cada nombre una vez
    for var Nombre in LibreriasQueNoEncuentra(AOutput) do
    begin
      Dev := 'lib' + Nombre + '.so';
      Hecho := False;
      Motivo := '';
      for Dir in Carpetas do
      begin
        if not TDirectory.Exists(Dir) then
          Continue;
        if TFile.Exists(TPath.Combine(Dir, Dev)) then
          Continue; // existe y aun asi no lo encontro: no es este el problema
        // libX.so.1 gana a libX.so.1.3: el nombre mas corto es el soname
        Mejor := '';
        for var F in TDirectory.GetFiles(Dir, Dev + '.*') do
        begin
          var Cola := TPath.GetFileName(F).Substring(Length(Dev) + 1);
          if (Cola = '') or not CharInSet(Cola[1], ['0'..'9']) then
            Continue;
          if (Mejor = '') or (Length(TPath.GetFileName(F)) < Length(TPath.GetFileName(Mejor))) then
            Mejor := F;
        end;
        if Mejor = '' then
          Continue;
        // por las puertas, con el IDE como lugar: Dir es una carpeta de
        // bibliotecas del sysroot de un SDK registrado (se copiaba sin puerta)
        try
          EscribeBytes(TPath.Combine(Dir, Dev), LeeBytes(Mejor, [ltIde]), ltIde);
        except
          // la puerta (o la copia) dijo que no: la version ESTA, asi que no
          // es "le falta a la maquina" (BUILD-035 mandaba instalarla alli)
          on E: Exception do
          begin
            Motivo := E.Message;
            Continue;
          end;
        end;
        Inc(Result);
        Hecho := True;
        if Hechos <> '' then
          Hechos := Hechos + '; ';
        Hechos := Hechos + Format('%s <- %s (%s)', [Dev, TPath.GetFileName(Mejor), Dir]);
        Break;
      end;
      if not Hecho and (Motivo <> '') then
      begin
        if Negadas <> '' then
          Negadas := Negadas + '; ';
        Negadas := Negadas + Dev + ': ' + Motivo;
      end
      else if not Hecho then
      begin
        if Faltan <> '' then
          Faltan := Faltan + ', ';
        Faltan := Faltan + Dev;
      end;
    end;
  end;
  if Hechos <> '' then
    ANota := MsgFmt(SN_BUILD_DEVLINK_DONE_FMT, [Hechos]);
  if Faltan <> '' then
  begin
    if ANota <> '' then
      ANota := ANota + ' ';
    ANota := ANota + MsgFmt(SN_BUILD_DEVLINK_MISSING_FMT, [Faltan]);
  end;
  if Negadas <> '' then
  begin
    if ANota <> '' then
      ANota := ANota + ' ';
    ANota := ANota + MsgFmt(SN_BUILD_DEVLINK_DENIED_FMT, [Negadas]);
  end;
end;

{ Un sysroot con DOS distros dentro - el arbol de Debian y el de Red Hat a la
  vez -, que es lo que dejaba el get-sdk de antes de 2026-09-20 al volcar todos
  los targets en una carpeta unica. Devuelve la carpeta, o '' si esta limpio. }
function SysrootMezcladoDeSdk(const AVersion, ASdkFile: string): string;
var
  Xml, Raiz: string;
begin
  Result := '';
  try
    Xml := LeeTexto(RutaDeSdk(AVersion, ASdkFile), [ltIde]);
  except
    Exit;
  end;
  Raiz := SysrootDeSdk(AVersion, Xml);
  if Raiz = '' then
    Exit;
  if Raiz.Contains('$(') then
    Exit; // con macros sin expandir no se puede mirar el disco
  if SysrootMezclado(Raiz) then
    Result := Raiz;
end;

const
  { Las propiedades GLOBALES que este build pasa a msbuild por /p: (la orden
    de msbuild, mas abajo): ganan a lo que el .dproj ponga, aun definido
    despues (medido el 21-oct-2026), y la puerta no sabe su valor al evaluar
    las Condition, asi que una Condition que las compare no se sabe y se
    juzga. Config y Platform van aparte: son lo pedido. Cada /p: nuevo de la
    orden entra aqui; test_paisaje lo vigila. Las salidas que el build suple
    y los eventos que vacia van aparte, por sus listas (GlobalesDelBuild). }
  GLOBALES_DE_LA_ORDEN: TArray<string> = ['Profile', 'DeviceId', 'PlatformSDK'];

// La carpeta de .dcp que DECLARA un paquete, para su compilacion APARTE. Alli deja su build el .dcp de los paquetes de
// su grupo que este REQUIERE (una libreria de componentes: runtime y designtime con su <DCC_DcpOutput> comun), y dcc
// lo busca en la de -LN - que en una compilacion aparte es la de la casa - y en el search path: sin ella, un paquete
// que delphi_build compila "no compilaba tal como esta" (E2202 Required package not found; segunda pasada de
// revisores de la 1.38, medido). Va al FINAL del search path (medido el 25-dic-2026 con dcc64 37.0: por -U lo
// encuentra; por -O, -I o -R, no), y la puerta la juzga como una mas de el. La de ESTE build (CarpetaDeSalidaDeclarada),
// y de cualquier proyecto que la declare: un
// programa que usa en ejecucion un paquete de su grupo la necesita igual (tercera pasada, medido). '' si no la
// declara, no es de lo que un build lee, no existe o no cabe en un /p: de msbuild (va entre %22, y un ; partiria la
// lista de dcc). UN lector: la puerta (LecturasDelBuildDenegada) y la orden (RunMsBuild) preguntan aqui
function DcpDeclaradaParaAparte(const ADprojPath, APlat, ACfg: string): string;
begin
  Result := '';
  var Suya := CarpetaDeSalidaDeclarada(ADprojPath, 'DCC_DcpOutput', APlat, ACfg);
  var Dentro: string;
  if (Suya <> '') and (Suya.IndexOfAny(['%', '$', '@', ';', '"', '*', '?']) < 0) and
     not LecturaDelBuildDenegada(Suya, Dentro) and TDirectory.Exists(Suya) then
    Result := SinBarraFinal(Suya);
end;

{ Las globales del build: las de la orden, los eventos que vacia
  (Lsp.Dproj.EventosDeBuild: eran cuatro a mano, V18 de la 1.23.1) y las
  salidas que el build suple (SALIDAS_QUE_SUPLE_EL_BUILD, que van por /p: como
  las otras). UNA lista cada una: las salidas estaban copiadas a mano, y una
  suplida nueva no habria entrado aqui (revisor Opus de la 1.22.0, H6). }
function GlobalesDelBuild(AAparte: Boolean = False): TArray<string>;
begin
  Result := GLOBALES_DE_LA_ORDEN + EventosDeBuild;
  for var S in SALIDAS_QUE_SUPLE_EL_BUILD do
    Result := Result + [S];
  // ...y las de una compilacion APARTE (RunMsBuild con AAparte), que pone por /p: TODAS las salidas y las opciones
  // de mas: una Condition del proyecto que las compare no se sabe, y se juzga. Solo en ella: en un build no van
  if AAparte then
  begin
    for var S in BUILD_OUTPUT_TAGS do
      if not MatchText(S, SALIDAS_QUE_SUPLE_EL_BUILD) then
        Result := Result + [S];
    Result := Result + [PROPIEDAD_DE_OPCIONES_DE_MAS];
  end;
end;

{ LO QUE MSBUILD RECIBE como entorno ademas del del servidor (sin sus
  DELPHI_MCP_*, EntornoSinConfiguracion): la tabla del build, la de rsvars.bat
  con la del IDE encima (Lsp.Discovery.VariablesDelBuild: lo que el IDE da a
  su build), y el temporal de ESTE build (ATemporal; '' = el del servidor). UNO para los dos
  que lo modelan, el lanzamiento (RunMsBuild) y la puerta
  (LecturasDelBuildDenegadas): con dos, un $(TEMP) del .dproj se juzgaria con
  un valor y se compilaria con otro. El temporal es de cada build porque el
  enlazador de Linux graba su ruta en el ELF (.embarcadero.linkinfo): con el
  del servicio, el binario de un agente llevaba el perfil de su usuario
  (medido el 3-nov-2026: C:\Users\<8.3>\AppData\Local\Temp\dtfXXXX.tmp). }
function EntornoDelBuild(const AInfo: TRadStudioInfo; const ATemporal: string): TArray<string>;
begin
  Result := VariablesDelBuild(AInfo);
  if ATemporal <> '' then
    Result := Result + ['TEMP=' + ATemporal, 'TMP=' + ATemporal];
end;

{ Donde vive el temporal de un build: su carpeta de .dcu (declarada, o suplida
  en ASuplidas), que SalidaDenegada ya aprobo, o la del proyecto si no la
  hubiera. Lo que el enlazador graba es asi una ruta del proyecto del agente:
  ni la casa del servidor (en un binario la mascara no llega) ni un TEMP
  relativo (el compilador lo hace absoluto: medido el 3-nov-2026). }
function CarpetaDelTemporalDelBuild(const ADprojPath, APlat, ACfg: string;
  const ASuplidas: TArray<TBuildOutputDir>): string;
begin
  Result := CarpetaDelDproj(ADprojPath);
  for var S in BuildOutputDirs(ADprojPath, APlat, ACfg) + ASuplidas do
    if SameText(S.Tag, 'DCC_DcuOutput') and (S.Dir <> '') then
      Exit(S.Dir);
end;

{ Las carpetas del Library Search Path del IDE de ESTA maquina (la zona de
  biblioteca como lugar de las puertas, LugaresDeLaBiblioteca: la que lee el
  build, este o no encendida para el agente) que acaban como ARuta, negada por
  BUILD-050: las que
  comparten mas carpetas finales con ella, al menos dos, y hasta tres. Un
  proyecto hecho en otra maquina nombraba la carpeta de componentes de una
  version, y aqui el mismo ...\Source colgaba de la de otra (informes de Fable,
  26-nov-2026). Se dicen, no se eligen; y salen de la lista de la biblioteca, no
  de mirar si ARuta existe (la puerta no es un oraculo de lo de fuera). }
function EquivalentesEnLaBiblioteca(const ARuta: string): TArray<string>;
var
  Trozos, DeLaRaiz: TArray<string>;
  Mejor, Comun: Integer;
begin
  Result := nil;
  Mejor := 1;
  // (sin trozos vacios: una barra final no deja ninguno)
  Trozos := ARuta.Split(['\', '/'], TStringSplitOptions.ExcludeEmpty);
  for var R in LugaresDeLaBiblioteca do
  begin
    DeLaRaiz := R.Split(['\', '/'], TStringSplitOptions.ExcludeEmpty);
    Comun := 0;
    while (Comun < Length(Trozos)) and (Comun < Length(DeLaRaiz)) and
          (ClaveDeRuta(Trozos[High(Trozos) - Comun]) = ClaveDeRuta(DeLaRaiz[High(DeLaRaiz) - Comun])) do
      Inc(Comun);
    // la misma ruta no es otra
    if (Comun = Length(Trozos)) and (Comun = Length(DeLaRaiz)) then
      Continue;
    if Comun > Mejor then
    begin
      Mejor := Comun;
      Result := [R];
    end
    else if (Comun = Mejor) and (Comun >= 2) and (Length(Result) < 3) then
      Result := Result + [R];
  end;
end;

{ Lo que este build LEE por lo que el proyecto escribe - el icono, el
  manifiesto, un search path, un .rc, un DeployFile, un keystore... - tiene
  que estar donde esta sesion puede leer: cada valor de cada propiedad - de
  los grupos de ESTE build, no de los que el IDE escribe para otra plataforma
  u otra configuracion (1.22.0) - y cada Include de cada item del .dproj y
  de lo que importa (ValoresQueLeeElBuild), con las macros expandidas como
  las expande NUESTRO msbuild: las propiedades del documento como las tiene
  msbuild DONDE las lee (el recorrido de Lsp.Dproj.VeredictosDeElementos: lo
  ultimo puesto antes en un grupo de este build, vacio hasta entonces, un
  Include con lo del final), y lo que el documento no sabe, aqui (Expande:
  la tabla del IDE, rsvars.bat, las de msbuild sobre este proyecto, el
  entorno del servidor sin las DELPHI_MCP_*, y lo que nadie define, vacio,
  como msbuild; negarlo tumbaba 175 proyectos del censo de 3.651 del
  22-oct-2026: ModuleName, $(Auto), TargetName, que definen los targets del
  IDE y no son rutas). Lo que no se sabe se niega, BUILD-056 (una propiedad
  puesta bajo una Condition que no se sabe evaluar, una global del build),
  y lo que define OTRO documento de la cadena queda sin expandir y se niega
  como no verificable (BUILD-051: msbuild lo evalua donde lo importa). Tres
  agujeros medidos el 22-oct-2026 expandian con otro valor que el que dcc
  lee: el ultimo del documento (un $(A)\..\fuera con A=.. y luego A=x), el
  de la tabla con la propiedad redefinida por el proyecto, el definido
  despues del uso. Resuelto contra la carpeta del proyecto, y juzgado por la
  puerta de leer con los lugares del build (Lsp.Puertas.LUGARES_DEL_BUILD: la
  jaula y la biblioteca, sin los lugares del IDE desde A9 de la 1.27: lo
  mismo que dcc y brcc32 van a abrir). Se juzga exista o no:
  negar solo lo que existe seria un oraculo de fuera. Lo que no es una ruta
  (un define, una clave de version) no lo abre nadie y se salta. Y el .rc de
  un RcCompile, por EL lector del .rc. Medido en la 1.20.1: un RcCompile y
  un Manifest_File de fuera acababan en el .res y en el exe; censo del
  20-oct-2026 sobre los 122 proyectos de las raices de produccion: 0 valores
  de fuera. Parte 3 del gate del build (1.21.2). ADespliega: este build
  despliega (la segunda pasada, con el manifiesto completado): solo entonces
  se juzga a que carpeta del destino va cada entrada (BUILD-070); un build que
  solo compila no manda nada, y negaba un proyecto renombrado a mano cuyo
  manifiesto aun decia la carpeta vieja (revisor de regresiones de la 1.29). }
function LecturasDelBuildDenegadas(const ADprojPath, APlat, ACfg: string;
  const AInfo: TRadStudioInfo; const ATemporal: string; out ABusqueda: TArray<string>;
  ADespliega: Boolean = False; const AAparte: string = ''): string;
var
  // las carpetas de la jaula de su search path (DCC_UnitSearchPath, DCC_IncludePath), reunidas
  // para juzgar las directivas de sus fuentes con TODAS ya sabidas (DirectivasDenegadas busca ahi
  // un {$I} relativo, como dcc: S5 de la revision 3 de la 1.35)
  Busqueda: TArray<string>;
  // ...y las carpetas de INCLUDE del compilador de recursos (BRCC_IncludePath y el search path, de la
  // jaula o de la biblioteca), con los .rc de los RcCompile que se juzgan con ellas ya sabidas: brcc
  // busca un nombre relativo de un .rc desde la carpeta del .rc, la del proyecto y cada include
  // (CodeGear.Delphi.Targets: IncludePath=$(UnitSearchPath), BRCC_IncludePath; revisor del paisaje
  // de la 1.35, medido)
  IncluyeRc, RcsRuta, RcsTrozo, RcsFichero: TArray<string>;
  // ...y lo que va al .vrc (icono, manifiesto, el fichero de cada estilo), que se juzga ademas desde la
  // carpeta del .vrc, BRCC_OutputDir (VrcDir; '' = la del proyecto)
  VrcDirs: TArray<string>; // todas las BRCC_OutputDir que puede aplicar msbuild (H7)
  Recursos: TArray<string>; // las carpetas donde dcc busca un {$R} relativo que escribe el proyecto (H8)
  Principales: TArray<string>; // lo que compila dcc, como lo resuelve msbuild (PrincipalDenegada)
  VrcTrozos, VrcFicheros: TArray<string>;
  VrcValores: TArray<TValorDelProyecto>;
  Vars: TStringList;
  Xmls, Ficheros: TArray<string>;
  Docs: TArray<TArray<TElementoXml>>; // los elementos de cada documento de Xmls
  Dir, Base: string;

  // lo que el documento dejo escrito como $(X) en un valor (lo que el no
  // sabe: ValoresQueLeeElBuild), expandido como lo expande nuestro msbuild:
  // la tabla del build (el IDE, rsvars.bat, las de msbuild sobre este
  // proyecto), el entorno del servidor sin las DELPHI_MCP_*, y lo que nadie
  // define, vacio. Lo que define OTRO documento de la cadena (ADeOtros) no
  // se sabe que vale en este punto (msbuild lo evalua donde lo importa) y se
  // deja escrito: la puerta lo niega como no verificable. Lo que entra
  // expandido no se vuelve a expandir, como en msbuild
  function Expande(const AValor: string; const ADeOtros: TArray<string>): string;
  var
    Parado: Boolean;
  begin
    // por EL recorrido (Lsp.Dproj.RecorreMacros), con el nombre tal cual: aqui
    // se recortaba (C18 del cierre de la 1.26). Sin cierre, lo de detras se
    // queda, y lo que queda con $( no se aprueba
    var LaTabla := Vars;
    Result := RecorreMacros(AValor,
      function(const ANombre: string; out AV: string): TAccionDeMacro
      begin
        // nunca se sustituye un contenido que no sea un nombre de propiedad
        // simple: se deja escrito (la puerta ya lo nego, BUILD-051), sin darle
        // un valor que no es el que lee msbuild; ni lo que define otro documento
        if not EsNombreDeMacro(ANombre) or MatchText(ANombre, ADeOtros) then
          Exit(amDeja);
        if LaTabla.IndexOfName(ANombre) >= 0 then
          AV := LaTabla.Values[ANombre]
        else
          AV := VariableQueVeElBuild(ANombre);
        Result := amPon;
      end, Parado);
  end;

  // una propiedad que traen los .dproj de un Delphi viejo y que con ESTE no lee nadie: su ruta no la abre nada, y
  // negarla decia "a path the build READS" (informe de campo del 26-dic-2026: un proyecto que msbuild compila; la
  // llevan 27 de los .dproj de esta maquina, todos con una ruta fuera de su carpeta). La lista son las candidatas;
  // lo dice EL JUEZ: los targets del IDE con que se compila no la nombran. Si el proyecto la usa, la que la use se
  // juzga por lo que vale: en la raiz la puerta la expande, y en un <Target> ya no cabe una propiedad (1.39:
  // escrita alli con una entidad, $&#40;X), el texto crudo de abajo no la veia y dcc leia de fuera, medido)
  function NadieLaLee(const ANombre: string): Boolean;
  const
    DE_UN_DELPHI_VIEJO: array[0..0] of string = ('DCC_DependencyCheckOutputName');
  begin
    if not MatchText(ANombre, DE_UN_DELPHI_VIEJO) then
      Exit(False);
    for var X in Xmls do
      if ContainsText(X, '(' + ANombre) then
        Exit(False);
    Result := not LaNombranLosTargetsDelIde(AInfo.RootDir, ANombre);
  end;

  // Gramatica propia (no hay juez de "URL o ruta"): el esquema de una URL
  // (http, https, ssh, git, file...) son 2+ letras al principio seguidas de
  // '://'; una UNIDAD de Windows es UNA sola letra (C:), que dcc abre como
  // ruta. Por eso no vale Contains('://') a secas: saltaba C://x -que dcc abre
  // como C:\x (medido el 22-oct-2026, leia fuera de la jaula)- por URL.
  function EsEsquemaDeUrl(const ACand: string): Boolean;
  var
    P, I: Integer;
  begin
    P := ACand.IndexOf('://');
    Result := P >= 2; // 2+ caracteres de esquema (una unidad es 1)
    if not Result then
      Exit;
    for I := 0 to P - 1 do
      if not CharInSet(ACand.Chars[I], ['A'..'Z', 'a'..'z']) then
        Exit(False); // el esquema son letras; C:\ o \\host\x no son URL
  end;

  // un trozo YA expandido: una ruta, o lo que no lo es
  // ABase: la carpeta de quien lo lee, si no es la del proyecto (el .vrc que compila brcc vive en
  // BRCC_OutputDir: revisor del paisaje de la 1.35)
  function JuzgaTrozo(const ATrozo: string; const AValor: TValorDelProyecto;
    const AFichero: string; const ABase: string = ''): string;
  const
    // Las propiedades que el build lee como CLAVE=VALOR, no como rutas: la
    // version (VerInfo_Keys) y los alias de unidad (DCC_UnitAlias). Solo en
    // ellas un '=' o una ':' con barras detras no es una ruta y se salta; en una
    // propiedad de ruta se juzga siempre. Gramatica propia (no hay juez),
    // declarada aqui con nombre (H1, H2; W14 de test_build_lista_blanca_1212).
    PROPIEDADES_CLAVE_VALOR: array[0..1] of string = ('VerInfo_Keys', 'DCC_UnitAlias');
  var
    Cand: string;
  begin
    Result := '';
    Cand := ATrozo.Trim;
    if Cand = '' then
      Exit;
    if Cand.Contains('$(') or Cand.Contains('@(') or Cand.Contains('%(') then
      Exit(MsgFmt(SR_BUILD_LECTURA_NO_VERIFICABLE_FMT,
        [AValor.Elemento, TPath.GetFileName(AFichero), ATrozo]));
    // Un prefijo de ruta extendida o de dispositivo (\\?\C:\x, \\?\UNC\srv\x,
    // \\.\, \??\C:\x): dcc abre la carpeta por el; Win32 GetFullPath no lo
    // entiende, asi que se quita y se juzga la ruta real (Lsp.Rutas; H2, H2b)
    if EsPrefijoDeDispositivo(Cand) then
      Cand := SinPrefijoDeDispositivo(Cand);
    // El '=' de una clave=valor solo se salta en una propiedad que NO es de
    // ruta (PROPIEDADES_CLAVE_VALOR: la version, un alias; "Comments=D:\x"). En
    // una propiedad de RUTA se juzga la ruta entera: GetFullPath colapsa los ..
    // como Win32 y dcc (medido el 22-oct-2026), asi que a=b\..\..\fuera se
    // resuelve y se ve que sale (H1).
    var EsClaveValor := MatchText(AValor.Elemento, PROPIEDADES_CLAVE_VALOR);
    if EsClaveValor then
    begin
      var Sep := Cand.IndexOfAny(['\', '/']);
      var Igual := Cand.IndexOf('=');
      if (Igual >= 0) and ((Sep < 0) or (Igual < Sep)) then
        Exit;
    end;
    // una URL (esquema://...) no es un fichero local que dcc abra: no se juzga
    // como ruta (W14 de test_build_lista_blanca_1212: un LbUrl pasa); pero una
    // unidad con doble barra (C://x) SI es una ruta que dcc abre: EsEsquemaDeUrl
    // la distingue (un esquema son 2+ letras; una unidad, una sola).
    // Un ':' que no es el de la unidad ni de una URL es un flujo alternativo
    // (f.txt:stream): sin barras detras se recorta y se juzga el FICHERO; con
    // barras detras es una ruta disfrazada (a:b\..\..) y se juzga entera, que
    // GetFullPath resuelve igual que Win32/dcc y se ve que sale (H2, 22-oct-2026).
    // ...salvo que lo que haga Windows con ella nombre un fichero (ab://..\..\fuera\x: el "ab:" lo anula
    // un ..; revisor de confinamiento de la 1.35): eso se juzga abajo, por RutaComoLaVeWindows
    var EsUrl := EsEsquemaDeUrl(Cand);
    var DosPuntos := Cand.LastIndexOf(':');
    if not EsUrl and (DosPuntos > 1) and (Cand.Substring(DosPuntos + 1).IndexOfAny(['\', '/']) < 0) then
      Cand := Cand.Substring(0, DosPuntos);
    // como la lee dcc, que corre en la carpeta del .dproj (EL resolutor): se
    // juzgaba en la unidad del PROCESO del servidor (A9b de la 1.23, medido).
    // Una "X:y" de otra unidad la lee desde una carpeta que no nombra nadie
    var Resuelta := '';
    if not EsUrl then
      Resuelta := RutaDesde((if ABase <> '' then ABase else Dir), Cand);
    if Resuelta = '' then
    begin
      // lo que RutaDesde no entiende (un '<', un '|' o unas comillas, una URL): lo que hace WINDOWS
      // con ello, que colapsa los .. por el texto antes de mirar los caracteres, y asi lo abren dcc, el
      // compilador de recursos y las tareas. Se daba por "no es una ruta": x<y\..\..\fuera metio un
      // fichero de fuera en el exe (revisor de confinamiento de la 1.35, medido). Si lo que da no puede
      // nombrar un fichero, nadie lo abre (el Debugger_Launcher del IDE, /usr/bin/xterm -e "...", que se
      // negaba como no verificable); un comodin, a su negativa de abajo
      var DeWindows := RutaComoLaVeWindows((if ABase <> '' then ABase else Dir), Cand);
      // (un comodin no cuenta para saber si nombra un fichero: se niega abajo con su mensaje; mirarlo
      // antes negaba una URL con un '?' como comodin, revisor de correccion de la ronda 4)
      if NombraUnFichero(DeWindows, True) then
        Resuelta := DeWindows
      // una URL que Windows no convierte en una ruta (su "esquema:" sigue en una carpeta), o lo que no
      // puede ser un nombre solo en el ULTIMO tramo (el Debugger_Launcher del IDE): nadie lo abre
      else if EsUrl or ((DeWindows <> '') and SoloElUltimoTramoNoNombra(DeWindows)) then
        Exit
      // ...en una CARPETA (un ::$INDEX_ALLOCATION que NTFS abre como la carpeta), o de otra unidad: no se
      // sabe que abre quien lo lea, y no se aprueba (falla cerrado, como antes de la 1.35; revisor de
      // confinamiento de la ronda 4)
      else if (DeWindows <> '') or EsRutaAMedias(Cand) then
        Exit(MsgFmt(SR_BUILD_LECTURA_NO_VERIFICABLE_FMT,
          [AValor.Elemento, TPath.GetFileName(AFichero), ATrozo]))
      else
        Exit; // sin base completa no se compone: nadie la abre
    end;
    Cand := Resuelta;
    // la carpeta del .vrc: VrcTrozos se juzga desde CADA una que puede aplicar msbuild, no desde la
    // ultima que lee esta puerta (H7 de la ronda 4 de la 1.35, MEDIDO: un senuelo bajo una Condition
    // falsa o un .optset en otro orden la cambiaban, y el secreto acababa en el .res)
    // (exacta, como Busqueda y Recursos: H1 de la ronda de revisores de la 1.35)
    if SameText(AValor.Elemento, 'BRCC_OutputDir') and (ABase = '') and (IndexStr(Cand, VrcDirs) < 0) then
      VrcDirs := VrcDirs + [Cand];
    // el trozo como lo lee el build y, si es otro, como esta ESCRITO: la
    // entrada que toma remove-searchpath (un %2E%2E citado como .. no se
    // encontraba en el .dproj)
    // un comodin no es un fichero: msbuild lo expande y no hay uno que juzgar.
    // La puerta lo negaba por su anomalia y salia como "OUTSIDE" (I8 de la 1.21.2)
    if TieneComodin(Cand) then
      Exit(MsgFmt(SR_BUILD_LECTURA_COMODIN_FMT,
        [AValor.Elemento, TPath.GetFileName(AFichero), ATrozo,
         IfThen(SameText(ATrozo.Trim, AValor.Escrito.Trim), '',
           MsgFmt(SF_BUILD_LECTURA_ESCRITA_FMT, [AValor.Escrito]))]));
    var Dentro: string;
    if LecturaDelBuildDenegada(Cand, Dentro) then
    begin
      if Dentro <> '' then
        Exit(Dentro);
      // ...y la carpeta de la biblioteca de AQUI que acaba igual, si la hay
      var Iguales := EquivalentesEnLaBiblioteca(Cand);
      Exit(MsgFmt(SR_BUILD_LECTURA_FUERA_FMT,
        [AValor.Elemento, TPath.GetFileName(AFichero), ATrozo,
         IfThen(SameText(ATrozo.Trim, AValor.Escrito.Trim), '',
           MsgFmt(SF_BUILD_LECTURA_ESCRITA_FMT, [AValor.Escrito]))]) +
        IfThen(Length(Iguales) > 0, MsgFmt(SF_BUILD_EQUIVALENTE_FMT, [string.Join(', ', Iguales)]), ''));
    end;
    // lo que dcc COMPILA: el <MainSource> y el Include de DelphiCompile (el IDE lo escribe con
    // $(MainSource)) tienen que ser un .dpr o un .dpk. dcc compila igual otro fichero (H3 de la ronda de
    // revisores de la 1.35, medido: MainSource=MainTst.pas con un uses U in '<fuera>' compilaba y el
    // error citaba lo de fuera). Aqui, por EL lector de lo que lee ESTE build: el <MainSource> de
    // metadato del item no es una propiedad y no llega
    if MatchText(AValor.Elemento, ['MainSource', 'DelphiCompile']) then
    begin
      if not EsFuentePrincipal(Cand) then
        Exit(MsgFmt(SR_BUILD_MAINSOURCE_NO_PRINCIPAL_FMT,
          [AValor.Elemento, TPath.GetFileName(AFichero), ATrozo.Trim]));
      // ...y con su nombre tal cual: Windows le quita un punto o un blanco del final, y dcc compone con lo ESCRITO el
      // nombre de lo que lee y deja a su lado. Con <MainSource>P.dpr.</MainSource> leia P.dpr.cfg, y CfgDenegado miraba
      // P.cfg: una -U a fuera pasaba (tercera pasada de revisores de la 1.38, medido)
      var Escrito := ConBarrasDeWindows(ATrozo.Trim);
      if not SameText(Escrito.Substring(Escrito.LastIndexOf('\') + 1), TPath.GetFileName(Cand)) then
        Exit(MsgFmt(SR_BUILD_LECTURA_NO_VERIFICABLE_FMT, [AValor.Elemento, TPath.GetFileName(AFichero), ATrozo]));
      if IndexStr(Cand, Principales) < 0 then // (exacta, como Busqueda)
        Principales := Principales + [Cand];
    end;
    // una carpeta de unidades o de includes de la JAULA (la biblioteca es la
    // instalacion): dcc lee sus fuentes, y sus directivas se juzgan como las
    // de la carpeta del proyecto. Una unidad de un search path de la jaula
    // traia un $I de fuera (V14 de la 1.23, medido): aqui el trozo ya va
    // expandido como lo lee msbuild, y un $(X) que lleva a ella tambien
    // (y IncludePath y UnitSearchPath, las de los targets del IDE de las que dcc saca su ruta de
    // includes y de unidades: un <IncludePath> detras de los Import las redefine y llega a dcc;
    // medido, 5S2 de la ronda 5 de la 1.35: abrio el a.txt de esa carpeta y su win.ini)
    if MatchText(AValor.Elemento, ['DCC_UnitSearchPath', 'DCC_IncludePath', 'IncludePath', 'UnitSearchPath']) and
       (LugarDeLecturaDenegado(Cand, [ltJaula]) = '') and TDirectory.Exists(Cand) and
       (IndexStr(Cand, Busqueda) < 0) then // (exacta: H1 de la ronda de revisores de la 1.35)
      Busqueda := Busqueda + [Cand]; // sus fuentes, al final: con todo el search path sabido
    // ...y las de su ResourcePath que escribe el proyecto, donde dcc busca un {$R} relativo que no esta
    // junto al fuente (H8): CodeGear.Delphi.Targets lo compone (139-145) con BRCC_OutputDir,
    // DCC_ResourcePath y DCC_TranslatedResourcePath, y el proyecto puede redefinir ResourcePath tras
    // los Import (el ResPath de la tarea DCC lo lee dentro de un target, 421); DCC_UnitSearchPath ya
    // esta en Busqueda. Gramatica PROPIA, declarada en test_paisaje: la del IncludePath, su hermana
    // ...y su ObjPath, donde busca un {$L} (CodeGear.Delphi.Targets 49-50 y 418: DCC_ObjPath y la
    // biblioteca; revisor del juez de la ronda 6, MEDIDO: DCC_ObjPath=.. y {$L ..\fuera\secreto.obj}
    // abrio el de fuera de toda raiz, y lo citaba en su error)
    if MatchText(AValor.Elemento, ['DCC_ResourcePath', 'BRCC_OutputDir', 'DCC_TranslatedResourcePath',
       'ResourcePath', 'DCC_ObjPath']) and TDirectory.Exists(Cand) and (IndexStr(Cand, Recursos) < 0) then
      Recursos := Recursos + [Cand];
    // el .rc que compila brcc32: cada fichero que nombra, por EL lector. Solo
    // el guion de un RcCompile: un RcItem es un FICHERO de recurso (el .gif o
    // .png que el IDE mete como RCDATA por el .rc que genera el mismo) y ya
    // esta juzgado por su ruta, arriba; leerlo como guion lo parseaba como
    // texto y citaba sus bytes en la negativa (un proyecto real, 21-oct-2026)
    if MatchText(AValor.Elemento, ['BRCC_IncludePath', 'DCC_UnitSearchPath', 'IncludePath', 'UnitSearchPath']) and
       TDirectory.Exists(Cand) and (IndexStr(Cand, IncluyeRc) < 0) then
      IncluyeRc := IncluyeRc + [Cand];
    // (se juzga al final, con todas las carpetas de include ya sabidas)
    if SameText(AValor.Elemento, 'RcCompile') and TFile.Exists(Cand) then
    begin
      RcsRuta := RcsRuta + [Cand];
      RcsTrozo := RcsTrozo + [ATrozo];
      RcsFichero := RcsFichero + [AFichero];
    end;
  end;

  // RemoteDir y RemoteName de un DeployFile: van tal cual al --put de paclient, y
  // un ';' abre otra entrada que sube un fichero local (V217). Sin macros: no se
  // expanden aqui. Salvo $(PROJECTNAME), la unica de los manifiestos del IDE, que
  // tambien la define en cada .dproj (<ProjectName Condition=...>): vale si lo que
  // el proyecto le pone pasa como nombre.
  function JuzgaCampoRemoto(const AValor: TValorDelProyecto; const AFichero: string): string;
  const
    MACRO_DEL_IDE = '$(PROJECTNAME)';
  begin
    var Sin := StringReplace(AValor.Escrito, MACRO_DEL_IDE, '', [rfReplaceAll, rfIgnoreCase]);
    var Malo := Sin.Contains('$') or ValorRompeCampoDePaclient(Sin);
    if Sin <> AValor.Escrito then
      for var I := 0 to High(Docs) do
        for var E in Docs[I] do
          if SameText(E.Nombre, 'ProjectName') and (Length(E.Ruta) > 0) and
             (E.Ruta[High(E.Ruta)] = 'propertygroup') and not E.Tramo.Vacio and
             NombreRompeCampoDePaclient(ValorDeTramo(Xmls[I], E.Tramo).Trim) then
            Malo := True;
    if Malo then
      Result := MsgFmt(SR_BUILD_CAMPO_DE_DESPLIEGUE_FMT,
        [AValor.Elemento, TPath.GetFileName(AFichero), AValor.Escrito])
    else
      Result := '';
  end;

  function Juzga(const AValor: TValorDelProyecto; const AFichero: string;
    const ADeOtros: TArray<string>): string;
  const
    // los elementos cuyo fichero escribe msbuild entre comillas en un .rc que GENERA: el
    // Resource.rc de los RcItem (ResourceItemDependencyCheck) y el .vrc de CreateRcFile, con el
    // icono, el manifiesto y los ficheros de los estilos (CodeGear.Common.Targets, _BuildRCFile).
    // Gramatica propia (las dos tareas estan compiladas y no se pueden preguntar antes del
    // build), declarada aqui con nombre; las claves de version, que tambien van al .vrc, se
    // midieron y no: la tarea las deja dentro de su cadena (19-dic-2026)
    VAN_A_UN_RC: array[0..3] of string = ('RcItem', 'Icon_MainIcon', 'Manifest_File',
      'Custom_Styles');
    // las rutas que CALCULAN los targets y que un Clean BORRA (CodeGear.Delphi.Targets, CleanOutputs:
    // $(FinalOutput), $(DCPFileName); CodeGear.Common.Targets: $(ProducedFileList)) y las que las
    // componen: con una escrita en el proyecto, Clean borro una victima de una raiz de SOLO LECTURA
    // (revisor de confinamiento de la 1.35, medido con FinalOutput y DcpFilename). Lista sacada de los
    // targets, declarada aqui; censo del 19-dic-2026: ninguna en los 3.329 .dproj de las raices.
    // OutputExt, que el IDE si deja escribir, va aparte (EsExtensionDeSalida)
    SALIDAS_DE_LOS_TARGETS: array[0..5] of string = ('FinalOutput', 'DcpFilename', 'ProducedFileList',
      'OutputDir', 'OutputFilename', 'DelphiDCPOutput');
    // los espacios de nombres (CodeGear.Delphi.Targets 147, 459 y 485): dcc los pone DELANTE del nombre de una unidad
    // en cada carpeta donde la busca, y el de por defecto delante del de cada .dcu que escribe. Con una ruta dentro,
    // desde una carpeta del search path o la de los .dcu leia y escribia FUERA de las raices, y desde la del proyecto
    // - con que se juzgaba - quedaba dentro (medido el 25-dic-2026, tambien con la 1.37.0: citaba lo de fuera en su
    // error, y dejaba alli un .dcu). Censo de ese dia: los 7.737 valores de 3.175 .dproj son nombres
    ESPACIOS_DE_NOMBRES: array[0..2] of string = ('DCC_Namespace', 'NameSpace', 'DCC_DefaultNamespace');
  begin
    Result := '';
    // un nombre con '_' delante es de los TARGETS (sus privados: __Icon_MainIcon y __Manifest_File van
    // a CreateRcFile sin pasar por los nombres que juzga VAN_A_UN_RC; revisor de confinamiento de la
    // 1.35, medido: un item __Icon_MainIcon metio un fichero de fuera en el .res). Convencion de msbuild;
    // censo del 19-dic-2026: ninguno de los .dproj de las raices define uno
    if AValor.Elemento.StartsWith('_') then
      Exit(MsgFmt(SR_BUILD_NOMBRE_DE_LOS_TARGETS_FMT, [AValor.Elemento, TPath.GetFileName(AFichero)]));
    if MatchText(AValor.Elemento, SALIDAS_DE_LOS_TARGETS) then
      Exit(MsgFmt(SR_BUILD_SALIDA_DE_LOS_TARGETS_FMT, [AValor.Elemento, TPath.GetFileName(AFichero)]));
    // dentro de un valor que el build LEE, un $(...) solo vale si lo de dentro
    // es un nombre de propiedad simple (EsNombreDeMacro): una funcion de
    // propiedad, un item, un metadato o un nombre con puntos hacen el valor NO
    // verificable (msbuild lo evalua donde lo importa y la puerta no sabe a que
    // ruta lleva), BUILD-051 sobre lo ESCRITO, antes de expandir, exista o no
    // la ruta (David, 22-oct-2026; censo: 0 de 3.651 .dproj con algo asi)
    // Por EL recorrido (Lsp.Dproj.RecorreMacros), que no recorta el nombre:
    // msbuild no lo recorta, $( A ) es la propiedad " A " (no "A"), que nadie
    // define y vale vacio; la puerta lo niega como no verificable en vez de
    // expandirlo con el valor de A (H12, 22-oct-2026). Uno sin cerrar no es un
    // macro: lo juzga el trozo ya expandido
    var NoSimple := False;
    var Parado: Boolean;
    RecorreMacros(AValor.Escrito,
      function(const ANombre: string; out AV: string): TAccionDeMacro
      begin
        Result := amDeja;
        if not EsNombreDeMacro(ANombre) then
        begin
          NoSimple := True;
          Result := amPara;
        end;
      end, Parado);
    if NoSimple then
      Exit(MsgFmt(SR_BUILD_LECTURA_NO_VERIFICABLE_FMT,
        [AValor.Elemento, TPath.GetFileName(AFichero), AValor.Escrito]));
    // un macro cuyo valor no se sabe donde el build lo lee (puesto bajo una
    // Condition que no se sabe evaluar, o una global del build): el valor no
    // se sabe leer, BUILD-056, exista o no la ruta a la que llevaria
    if AValor.Dudoso <> '' then
      Exit(MsgFmt(SR_BUILD_LECTURA_MACRO_FMT,
        [AValor.Elemento, TPath.GetFileName(AFichero), AValor.Escrito, AValor.Dudoso]));
    // el valor expandido se juzga trozo a trozo (es una lista, y lo que un
    // macro expande puede ser otra): el $(DCC_UsePackage) con que el IDE
    // cierra la lista de paquetes de todo proyecto expandia a la lista
    // entera y se juzgaba como UNA ruta, negada en cuanto carpeta + lista
    // pasaban de MAX_PATH (medido el 21-oct-2026: 217 caracteres pasaban,
    // 313 no; sin el macro, 1599 pasaban)
    // desescapado ANTES de partir, como msbuild: un %2E%2E es .. y un %3B es un
    // ';' que separa la lista (medido el 22-oct-2026, los dos leian fuera) (H3)
    for var Trozo in TrozosDeLista(DesescapaDeMsbuild(Expande(AValor.Expandido, ADeOtros))) do
    begin
      // el nombre de la salida que Clean borra: un trozo de nombre (EsExtensionDeSalida)
      if SameText(AValor.Elemento, 'OutputExt') and not EsExtensionDeSalida(Trozo.Trim) then
        Exit(MsgFmt(SR_BUILD_EXTENSION_DE_SALIDA_FMT, [LineaCitada(TextoEnUnaLinea(Trozo)),
          TPath.GetFileName(AFichero)]));
      if MatchText(AValor.Elemento, ESPACIOS_DE_NOMBRES) then
      begin
        if not EsTrozoDeNombre(Trozo.Trim) then
          Exit(MsgFmt(SR_BUILD_ESPACIO_DE_NOMBRES_FMT, [AValor.Elemento, TPath.GetFileName(AFichero),
            LineaCitada(TextoEnUnaLinea(Trozo))]));
        Continue; // (un nombre: no hay ruta que juzgar)
      end;
      // el Include de un DeployFile tambien viaja a un campo de paclient (V217)
      if SameText(AValor.Elemento, 'DeployFile') and ValorRompeCampoDePaclient(Trozo) then
        Exit(MsgFmt(SR_BUILD_CAMPO_DE_DESPLIEGUE_FMT,
          [AValor.Elemento, TPath.GetFileName(AFichero), Trozo]));
      // ...y lo que msbuild escribe entre comillas en un .rc que GENERA (VAN_A_UN_RC), COMO LO VE
      // msbuild: expandido y desescapado. Se miraba el valor escrito del RcItem (W31), y un $(X) o
      // un %22%0D%0A abrian otra linea que metia en el exe un fichero de fuera; el icono y los
      // estilos ni eso (revisores de paisaje y de confinamiento de la 1.35, MEDIDO: con su comilla
      // o su '|' no eran "una ruta" para JuzgaTrozo y pasaban sin juzgar). De un estilo se juzga
      // su FICHERO, que es lo que la tarea mete en el exe (RutaDeEstiloPropio)
      var Lee := Trozo;
      if SameText(AValor.Elemento, 'Custom_Styles') and not RutaDeEstiloPropio(Trozo, Lee) then
        Exit(MsgFmt(SR_BUILD_ESTILO_PROPIO_FMT, [LineaCitada(TextoEnUnaLinea(Trozo)),
          TPath.GetFileName(AFichero)]));
      if MatchText(AValor.Elemento, VAN_A_UN_RC) and not EsFicheroDeRecurso(Lee) then
        Exit(MsgFmt(SR_BUILD_RECURSO_FICHERO_FMT, [LineaCitada(TextoEnUnaLinea(Lee)),
          TPath.GetFileName(AFichero), AValor.Elemento]));
      Result := JuzgaTrozo(Lee, AValor, AFichero);
      if Result <> '' then
        Exit;
      // ...y lo que va al .vrc, tambien desde SU carpeta (BRCC_OutputDir), al final: alli lo busca
      // brcc (revisor del paisaje de la 1.35, medido: un estilo relativo con BRCC_OutputDir=..\..\out\
      // metio un fichero de fuera en el exe; desde la del proyecto quedaba dentro)
      if MatchText(AValor.Elemento, ['Icon_MainIcon', 'Manifest_File', 'Custom_Styles']) then
      begin
        VrcTrozos := VrcTrozos + [Lee];
        VrcValores := VrcValores + [AValor];
        VrcFicheros := VrcFicheros + [AFichero];
      end;
    end;
  end;

  // EL <fuente principal>.cfg (BUILD-101). dcc lo lee en CADA compilacion, junto al fuente principal y con su
  // nombre, tambien con --no-config (que solo quita dccNN.cfg) y tambien lanzado por msbuild; el IDE no. Lleva
  // opciones de compilador que el .dproj no declara, y la puerta no lo miraba: con -U o -I a una carpeta de fuera
  // se compilaban fuentes de alli, y con -E, o con --doc y -NX, el binario o un .xml por unidad salian FUERA de
  // las raices (medido el 25-dic-2026, tambien con la 1.37.0; David: "vamos a cerrar agujeros"). El motor no lo
  // lee (medido). Como lo lee dcc64 37.0, medido ese dia: ANSI, o con BOM UTF-8 o UTF-16; trozos separados por
  // blancos; comillas dobles o simples agrupan y se quitan; una opcion empieza por - o por /, sin mirar
  // mayusculas; no expande macros ni variables, no lee ficheros de respuesta, y lo que no empieza por - ni por /
  // lo ignora; una ruta relativa, desde la carpeta de TRABAJO (la del .dproj). De una salida gana la de la linea
  // de ordenes: la del .cfg solo manda si la linea no la lleva.
  // Gramatica PROPIA, UNA y declarada (test_paisaje): no hay juez que diga, antes de compilar, que opcion de un
  // .cfg abre una ruta. Lista BLANCA, de la ayuda de ese dcc: lo que no se conoce se niega
  function CfgDenegado(const APrincipal: string): string;
  const
    // las que LEEN carpetas, y la propiedad del proyecto que vale lo mismo (se juzgan como ella, JuzgaTrozo)
    LEEN: array[0..3] of string = ('U', 'I', 'O', 'R');
    LEEN_COMO: array[0..3] of string = ('DCC_UnitSearchPath', 'DCC_IncludePath', 'DCC_ObjPath', 'DCC_ResourcePath');
    // ...las carpetas donde ESCRIBE, la mas larga primero (N0 y N a secas: la de .dcu de Delphi 7, que dcc sigue
    // tomando), y la salida del proyecto que vale lo mismo
    ESCRIBEN: array[0..9] of string = ('LE', 'LN', 'NU', 'N0', 'NH', 'NO', 'NB', 'NX', 'E', 'N');
    ESCRIBEN_COMO: array[0..9] of string = ('DCC_BplOutput', 'DCC_DcpOutput', 'DCC_DcuOutput', 'DCC_DcuOutput',
      'DCC_HppOutput', 'DCC_ObjOutput', 'DCC_BpiOutput', 'DCC_XMLOutput', 'DCC_ExeOutput', 'DCC_DcuOutput');
    // ...y las que ni llevan ruta ni hacen escribir nada que este build no cuente: por su primera letra, y las largas
    SIN_RUTA = '$ABCDFGHKMPQVWZ';
    LARGAS_SIN_RUTA: array[0..14] of string = ('codepage', 'depends', 'drc', 'no-config', 'inline', 'legacy-ifend',
      'zero-based-strings', 'peflags', 'peoptflags', 'peosversion', 'pesubsysversion', 'peuserversion', 'lsif', 'help',
      'version');
    // (el espacio de nombres por defecto va DELANTE del nombre de cada .dcu: con una ruta los escribia fuera, medido)
    LARGAS_DE_NOMBRE: array[0..2] of string = ('lib-version', 'lib-suffix', 'default-namespace');
  var
    Cfg, Nombre: string;
    // lo que este build pone el mismo por /p: (una global: nada del proyecto la deshace), y las salidas que algo del
    // proyecto puede dejar vacias (BuildOutputDirs)
    Suplidas, Vacias: TArray<string>;

    function Niega(const AFormato: string; const AArgs: array of const): string;
    begin
      Result := MsgFmt(SR_BUILD_CFG_FMT, [Nombre, MsgFmt(AFormato, AArgs)]);
    end;

    // si la linea que compone msbuild lleva SEGURO la salida ATag: la suple este build, o el proyecto la declara para el
    // con algo mas que macros (EffectiveProperty solo da lo cierto; un $(X) que nadie define la dejaria vacia) y nada la
    // puede vaciar: con una vacia detras, bajo una condicion que no se sabe o en un .optset, la linea iba sin ella y el
    // -E<fuera> del .cfg, que ya no se juzgaba, mandaba (cuarta pasada de revisores de la 1.38, medido). La de
    // los .obj y la de los .bpi, si nadie las da, son la de los .dcu y la de los .dcp (CodeGear.Delphi.Targets 57-59).
    // Un .cfg de Delphi 7 con su -LE de Borland junto a un paquete que declara DCC_BplOutput se negaba, y ese -LE no
    // hace nada (tercera pasada de revisores de la 1.38, medido)
    function VaEnLaLinea(const ATag: string): Boolean;
    begin
      if MatchText(ATag, Suplidas) then
        Exit(True);
      var Parado: Boolean;
      var Suyo := RecorreMacros(EffectiveProperty(Xmls[0], ATag, APlat, ACfg),
        function(const ANombre: string; out AV: string): TAccionDeMacro
        begin
          AV := '';
          Result := amPon;
        end, Parado);
      if not Parado and (Suyo.Trim <> '') and not MatchText(ATag, Vacias) then
        Exit(True);
      if SameText(ATag, 'DCC_ObjOutput') then
        Exit(VaEnLaLinea('DCC_DcuOutput'));
      if SameText(ATag, 'DCC_BpiOutput') then
        Exit(VaEnLaLinea('DCC_DcpOutput'));
      Result := False;
    end;

  begin
    Result := '';
    Cfg := TPath.ChangeExtension(APrincipal, '.cfg');
    if not TFile.Exists(Cfg) then
      Exit;
    Nombre := TPath.GetFileName(Cfg);
    // sus bytes, por la puerta de leer, y en la codificacion en que lo lee dcc: la de su BOM, y si no la ANSI de
    // la maquina (un UTF-8 sin BOM lo lee como ANSI: el detector de la casa lo daria por UTF-8, y una carpeta con
    // acento seria otra)
    var Texto := '';
    try
      var Bytes := LeeBytes(Cfg, [ltJaula]);
      var Clase: TEncKind;
      if not KindDeBom(Bytes, Clase) then
        Clase := ekAnsi
      else if not (Clase in [ekUtf8Bom, ekUtf16LE, ekUtf16BE]) then
        Exit(Niega(SF_BUILD_CFG_ILEGIBLE_FMT, [EncName(Clase)]));
      Texto := DecodeBytes(Bytes, Clase);
    except
      on E: Exception do
        Exit(Niega(SF_BUILD_CFG_ILEGIBLE_FMT, [E.Message]));
    end;
    // los trozos, partidos por los blancos de dcc y por ninguno mas (medidos los 32: el tabulador, los dos saltos, el
    // de pagina, el vertical y el espacio). Se partia por todo lo que va delante del espacio, y de
    // -U..\a<01>\..\..\..\fuera - para dcc UNA ruta que sale - se juzgaba solo -U..\a (tercera pasada de revisores de
    // la 1.38). Las comillas las quita dcc si
    // cierran la opcion entera o lo que va tras su nombre (-U"C:\con espacios"); en otro sitio las deja, y lo que el
    // lee no es lo que se juzgaria aqui: esa opcion no se puede verificar (de 550 lineas con comillas en 125 .cfg de
    // verdad, ninguna)
    var Trozos: TArray<string> := [];
    var Raros: TArray<Boolean> := [];
    var Uno := '';
    var Comilla := #0;
    var ConComilla := False;
    var Raro := False;
    for var C in Texto + #10 do
      if (C = #13) or (C = #10) or (CharInSet(C, [#9, #11, #12, ' ']) and (Comilla = #0)) then
      begin
        if Uno <> '' then
        begin
          Trozos := Trozos + [Uno];
          Raros := Raros + [Raro];
        end;
        Uno := '';
        Comilla := #0; // (una comilla sin cerrar acaba con su linea)
        ConComilla := False;
        Raro := False;
      end
      else if (C = '"') or (C = '''') then
      begin
        if Comilla = #0 then
        begin
          Raro := Raro or ConComilla or ((Uno <> '') and not TRegEx.IsMatch(Uno, '^[-/][A-Za-z0-9]{1,3}$'));
          ConComilla := True;
          Comilla := C;
        end
        else if Comilla = C then
          Comilla := #0
        else
        begin
          Raro := True;
          Uno := Uno + C;
        end;
      end
      else
      begin
        Raro := Raro or (ConComilla and (Comilla = #0));
        Uno := Uno + C;
      end;
    Suplidas := [];
    var SuplidasSabidas := False;
    var EsPrograma := False;
    var ProgramaSabido := False;
    for var N := 0 to High(Trozos) do
    begin
      var Trozo := Trozos[N];
      if not CharInSet(Trozo[1], ['-', '/']) then
        Continue;
      var Cita := LineaCitada(Trozo);
      if Raros[N] then
        Exit(Niega(SF_BUILD_CFG_NO_VERIFICABLE_FMT, [Cita]));
      // un caracter que para uno de los dos lectores puede ser un blanco y para el otro no (un espacio duro, uno
      // de control, una marca de formato): no se sabe donde corta dcc la opcion
      for var C in Trozo do
        if (C < ' ') or (C = #$7F) or ((C > #$7E) and (C.IsWhiteSpace or C.IsControl or
           (C.GetUnicodeCategory = TUnicodeCategory.ucFormat))) then
          Exit(Niega(SF_BUILD_CFG_NO_VERIFICABLE_FMT, [Cita]));
      var Cuerpo := Copy(Trozo, 2, MaxInt);
      var Mayus := UpperCase(Cuerpo);
      if Cuerpo.StartsWith('-') then
      begin
        // una opcion larga: su nombre hasta los dos puntos (o hasta un + o un - del final)
        var Larga := LowerCase(Cuerpo.Substring(1));
        var Valor := '';
        if Larga.Contains(':') then
        begin
          Valor := Larga.Substring(Larga.IndexOf(':') + 1);
          Larga := Larga.Substring(0, Larga.IndexOf(':'));
        end;
        Larga := Larga.TrimRight(['+', '-']);
        if Larga = 'description' then
          Continue; // (un texto libre: va dentro del binario)
        if MatchStr(Larga, LARGAS_SIN_RUTA) then
        begin
          if not SinRutaDentro(Valor) then
            Exit(Niega(SF_BUILD_CFG_NO_VERIFICABLE_FMT, [Cita]));
          Continue;
        end;
        if MatchStr(Larga, LARGAS_DE_NOMBRE) then
        begin
          if not EsTrozoDeNombre(Valor) then
            Exit(Niega(SF_BUILD_CFG_NOMBRE_FMT, [Cita]));
          Continue;
        end;
        // (--doc: un .xml por unidad, donde diga -NX o donde caiga)
        if (Larga = 'doc') and (AAparte = '') then
          Exit(Niega(SF_BUILD_CFG_GENERA_FMT, [Cita]));
        if Larga = 'doc' then
          Continue;
        Exit(Niega(SF_BUILD_CFG_DESCONOCIDA_FMT, [Cita]));
      end;
      // los espacios de nombres, antes que la N de una salida, y los paquetes que usa: nombres, no rutas (con una, dcc
      // abre ese fichero: -NS<carpeta>\Pre abria <carpeta>\Pre.Unidad.pas y lo citaba en su error, medido)
      if Mayus.StartsWith('NS') or Mayus.StartsWith('LU') then
      begin
        for var P in Cuerpo.Substring(2).Split([';']) do
          if not EsTrozoDeNombre(P.Trim) then
            Exit(Niega(SF_BUILD_CFG_NO_VERIFICABLE_FMT, [Cita]));
        Continue;
      end;
      // la extension de lo que se compila: un trozo de nombre (BUILD-100)
      if Mayus.StartsWith('TX') then
      begin
        if not EsTrozoDeNombre(Cuerpo.Substring(2)) then
          Exit(Niega(SF_BUILD_CFG_NOMBRE_FMT, [Cita]));
        Continue;
      end;
      // donde ESCRIBE. La de la linea de ordenes gana a la del .cfg, y entonces no hay nada que juzgar: una
      // compilacion aparte las pone todas ella; de un build van las que el suple (SalidaDenegada) y las que el
      // proyecto declara para el (VaEnLaLinea). De las demas, la carpeta tiene que ser de las que esta sesion escribe,
      // sin nada protegido dentro: la pregunta de las salidas del proyecto (DestinoDenegado; con la de un fichero
      // suelto se reescribia un P.exe de ReadOnlyPaths, tercera pasada de revisores de la 1.38, medido)
      var Salida := -1;
      for var K := 0 to High(ESCRIBEN) do
        if (Salida < 0) and Mayus.StartsWith(ESCRIBEN[K]) then
          Salida := K;
      if Salida >= 0 then
      begin
        var Carpeta := Cuerpo.Substring(Length(ESCRIBEN[Salida])).Trim;
        if (Carpeta = '') or (AAparte <> '') then
          Continue;
        if not SuplidasSabidas then
        begin
          SuplidasSabidas := True;
          for var S in BuildOutputUndeclared(ADprojPath, APlat, ACfg) do
            if MatchText(S, SALIDAS_QUE_SUPLE_EL_BUILD) then
              Suplidas := Suplidas + [S];
          BuildOutputDirs(ADprojPath, APlat, ACfg, Vacias);
        end;
        if VaEnLaLinea(ESCRIBEN_COMO[Salida]) then
          Continue;
        // (un programa o una biblioteca no escriben ni .bpl ni .dcp: los -LE y -LN de un .cfg de Delphi 7, que
        // llevan todos, no hacen nada)
        if MatchText(ESCRIBEN_COMO[Salida], ['DCC_BplOutput', 'DCC_DcpOutput']) then
        begin
          if not ProgramaSabido then
          begin
            ProgramaSabido := True;
            try
              var Cab: TCabeceraFuente;
              EsPrograma := CabeceraDeFuente(CodigoPascal(LeeTexto(APrincipal, [ltJaula])), Cab) and
                MatchStr(Cab.Palabra, ['program', 'library']);
            except
              EsPrograma := False;
            end;
          end;
          if EsPrograma then
            Continue;
        end;
        var Suya := RutaDesde(Dir, Carpeta);
        if Suya = '' then
          Exit(Niega(SF_BUILD_CFG_NO_VERIFICABLE_FMT, [Cita]));
        var NoSeEscribe := DestinoDenegado(Suya);
        if NoSeEscribe <> '' then
          Exit(Niega(SF_BUILD_CFG_ESCRIBE_FMT, [Cita, NoSeEscribe]));
        Continue;
      end;
      // lo que LEE: cada carpeta, como la del search path del proyecto (y las de la jaula entran en el: las
      // directivas de sus fuentes se juzgan como las de la carpeta del proyecto)
      var Lee := IndexStr(Mayus.Substring(0, 1), LEEN);
      if Lee >= 0 then
      begin
        for var P in Cuerpo.Substring(1).Split([';']) do
        begin
          if P.Trim = '' then
            Continue;
          var Valor := Default(TValorDelProyecto);
          Valor.Elemento := LEEN_COMO[Lee];
          Valor.Escrito := P.Trim;
          Valor.Expandido := P.Trim;
          var Dice := JuzgaTrozo(P, Valor, Cfg);
          if Dice = '' then
            Continue;
          if EsMsg(Dice, SR_BUILD_LECTURA_FUERA_FMT) then
            Exit(Niega(SF_BUILD_CFG_LEE_FUERA_FMT, [Cita]));
          if EsMsg(Dice, SR_BUILD_LECTURA_NO_VERIFICABLE_FMT) or EsMsg(Dice, SR_BUILD_LECTURA_COMODIN_FMT) then
            Exit(Niega(SF_BUILD_CFG_NO_VERIFICABLE_FMT, [Cita]));
          // (la del juez, tal cual: una carpeta que distingue mayusculas)
          Exit(Dice);
        end;
        Continue;
      end;
      // la salida de C++ (-J, -JPHNE, -JL): cabeceras y objetos que este build no cuenta
      if Mayus.StartsWith('J') then
      begin
        if AAparte = '' then
          Exit(Niega(SF_BUILD_CFG_GENERA_FMT, [Cita]));
        Continue;
      end;
      if (Mayus <> '') and (Pos(Mayus[1], SIN_RUTA) > 0) then
      begin
        if not SinRutaDentro(Cuerpo) then
          Exit(Niega(SF_BUILD_CFG_NO_VERIFICABLE_FMT, [Cita]));
        Continue;
      end;
      Exit(Niega(SF_BUILD_CFG_DESCONOCIDA_FMT, [Cita]));
    end;
  end;

  // 'Nombre=Valor', a la tabla: el reparto estaba escrito tres veces (V160e).
  // Un valor VACIO se queda en ella: Values[X] := '' BORRA la entrada, Expande
  // caia al entorno del servidor, y msbuild recibe esa variable quitada (SET
  // FrameworkSDKDir= de rsvars.bat; X19 de test_build_macros_1220, A6 de la 1.27)
  procedure PonEnLaTabla(const APares: TArray<string>);
  begin
    for var Par in APares do
    begin
      var P := Pos('=', Par);
      if P > 1 then
      begin
        var Ya := Vars.IndexOfName(Copy(Par, 1, P - 1));
        if Ya >= 0 then
          Vars.Delete(Ya);
        Vars.Add(Par);
      end;
    end;
  end;

begin
  Result := '';
  Busqueda := [];
  ABusqueda := [];
  Xmls := ProjectXmlChain(ADprojPath, Ficheros);
  if Xmls = nil then
    Exit;
  Dir := CarpetaDelDproj(ADprojPath);
  Base := TPath.GetFileNameWithoutExtension(ADprojPath);
  Vars := TStringList.Create;
  try
    // LO QUE MSBUILD TIENE AL LEER EL CUERPO del .dproj: el entorno que recibe
    // (EntornoDelBuild: la tabla del build -rsvars.bat con la del IDE encima,
    // $(BDSLIB) y las suyas incluidas, como en el IDE- y el TEMP del build,
    // sobre el del servidor, sin las DELPHI_MCP_*; lo que no esta aqui lo da
    // VariableQueVeElBuild en Expande), Platform/Config y las reservadas. La
    // puerta juzga con el mismo valor que msbuild recibe: con la tabla del IDE
    // aqui y sin ella en msbuild, juzgaba una carpeta de la zona del IDE y dcc
    // recibia \<lo de detras> (X18 de test_build_macros_1220); sin ella en los
    // dos, negaba lo que el IDE compila (A2 de la 1.27, test_tabla_del_build_127)
    PonEnLaTabla(EntornoDelBuild(AInfo, ATemporal));
    Vars.Values['Platform'] := APlat;
    Vars.Values['Config'] := ACfg;
    // las reservadas de msbuild sobre este proyecto, por EL lector: UNA casa
    // (V118) para ResolveImportPath, ExpandOutputMacros y esta tabla. La carpeta
    // del fichero es la del proyecto para sembrar; $(MSBuildThisFileDirectory)
    // se reajusta por documento mas abajo (cada valor se juzga en SU fichero).
    PonEnLaTabla(MacrosReservadasDeMsbuild(Dir, Base, Dir));
    // y las que son el path del propio .dproj (constantes en la cadena)
    PonEnLaTabla(MacrosDelFicheroDelProyecto(ADprojPath));
    // $(ProjectDir) NO va en la tabla: NO es una propiedad reservada -
    // CodeGear.Delphi.Targets la DEFINE (vacia en el cuerpo del .dproj, la
    // carpeta del proyecto tras ese Import) y el proyecto puede redefinirla. En
    // un valor del cuerpo msbuild la lee VACIA (H4) y la puerta la deja vacia
    // (asi un \salida cae en la raiz de la unidad y se niega); en un <Import>
    // depende de la posicion y se niega como NO verificable (V118, medido el
    // 28-oct-2026: el MISMO Import al principio y al final del .dproj importaba
    // ficheros distintos, uno de ellos fuera de la jaula).
    // los nombres que msbuild toma de fuera del documento (esta tabla): la
    // evaluacion de las Condition no los da por vacios
    var Externas: TArray<string> := [];
    for var I := 0 to Vars.Count - 1 do
      Externas := Externas + [Vars.Names[I]];
    // y lo que definen los OTROS documentos de la cadena (un .optset
    // importado pone una propiedad que este documento compara o usa):
    // msbuild lo evalua en su sitio y aqui cada documento va solo, asi que
    // esos nombres son de fuera - no se dan por vacios, la Condition no se
    // sabe y se juzga (revisor E, 21-oct-2026), y un valor que los lleve no
    // se verifica (Expande los deja escritos)
    var Definidos: TArray<TArray<string>> := [];
    SetLength(Docs, Length(Xmls));
    for var I := 0 to High(Xmls) do
    begin
      var Mal: string;
      Docs[I] := ElementosDe(Xmls[I], Mal);
      Definidos := Definidos + [PropiedadesDefinidas(Docs[I])];
    end;
    for var I := 0 to High(Xmls) do
    begin
      // las reservadas de ESTE documento, por EL lector con SU fichero:
      // $(MSBuildThisFileDirectory) sigue al fichero donde se escribe el valor,
      // no al proyecto (V118, caso D: un DCC_UnitSearchPath con ..\..\ en un
      // .targets importado de otra carpeta leia fuera de la jaula). UNA sola
      // casa calcula el valor -el lector-, aqui con el fichero del documento.
      PonEnLaTabla(MacrosReservadasDeMsbuild(Dir, Base, ExtractFileDir(Ficheros[I])));
      var DeOtros: TArray<string> := [];
      for var J := 0 to High(Xmls) do
        if J <> I then
          DeOtros := DeOtros + Definidos[J];
      for var V in ValoresQueLeeElBuild(Xmls[I], APlat, ACfg, Externas + DeOtros, GlobalesDelBuild(AAparte <> '')) do
      begin
        if NadieLaLee(V.Elemento) then
          Continue;
        // (el fichero de un RcItem se juzga en Juzga, trozo a trozo y como lo ve msbuild: W31)
        Result := Juzga(V, Ficheros[I], DeOtros);
        if Result <> '' then
          Exit;
      end;
      // ...y su nombre y su tipo, que msbuild copia TAL CUAL en esa linea: un salto nombraba otro
      // fichero, de fuera, y acababa en el exe (W31 de la 1.35, medido). De todos los grupos, como
      // los campos remotos: lo que no se sabe si este build lo lee, cuenta
      for var C in CamposDeItems(Xmls[I], 'RcItem', ['ResourceId', 'ResourceType']) do
        if not EsNombreDeRecurso(C.Escrito) then
          Exit(MsgFmt(SR_BUILD_RECURSO_NOMBRE_FMT, [C.Elemento, LineaCitada(TextoEnUnaLinea(C.Escrito)),
            TPath.GetFileName(Ficheros[I])]));
      for var C in CamposRemotosDeDespliegue(Xmls[I]) do
      begin
        Result := JuzgaCampoRemoto(C, Ficheros[I]);
        if Result <> '' then
          Exit;
      end;
      // ...y los que despliega ESTE build, por donde caen en el destino: en la
      // carpeta del proyecto, no en la de otro ni en la del nodo (R1 de la 1.29)
      if ADespliega then
      for var C in CamposRemotosDeDespliegue(Xmls[I], APlat, ACfg) do
      begin
        Result := CampoRemotoFueraDelProyectoDenegado(C.Elemento, C.Escrito,
          CarpetaDelProyectoEnElDestino(ADprojPath), APlat, Ficheros[I]);
        if Result <> '' then
          Exit;
      end;
    end;
    // el .cfg de cada fuente que compila ESTE build, que dcc lee con el: lo que hace leer y donde hace escribir.
    // Antes de dar por sabido el search path: sus -U y sus -I de la jaula entran en el
    for var P in Principales do
    begin
      Result := CfgDenegado(P);
      if Result <> '' then
        Exit;
    end;
    // ...y la carpeta de .dcp que declara un paquete, que en su compilacion APARTE va al final del search path
    // (DcpDeclaradaParaAparte): juzgada como una mas de el - las fuentes que tenga, con las de las otras
    if AAparte <> '' then
    begin
      var Dcp := DcpDeclaradaParaAparte(ADprojPath, APlat, ACfg);
      if Dcp <> '' then
      begin
        var DeDcp := Default(TValorDelProyecto);
        DeDcp.Elemento := 'DCC_UnitSearchPath';
        DeDcp.Escrito := Dcp;
        DeDcp.Expandido := Dcp;
        Result := JuzgaTrozo(Dcp, DeDcp, ADprojPath);
        if Result <> '' then
          Exit;
      end;
    end;
    // el .rc de cada RcCompile, cada fichero que nombra por EL lector, con el juez de lo que el build lee
    // (con el de la jaula del agente, sin zona de biblioteca, un .rc que nombraba un fichero de la
    // instalacion daba BUILD-052 y ese mismo fichero en un $R o un icono pasaba: F9 de
    // test_build_lee_ide_127) y desde TODAS las carpetas donde lo busca brcc: la del proyecto (su
    // carpeta actual), las de include del proyecto y las de la biblioteca, que van en IncludePath
    for var K := 0 to High(RcsRuta) do
    begin
      var Rc := RcLecturasDenegadas(RcsRuta[K], '', '', LUGARES_DEL_BUILD,
        [Dir] + IncluyeRc + LugaresDeLaBiblioteca);
      if Rc <> '' then
        Exit(MsgFmt(SR_BUILD_RC_FMT, [RcsTrozo[K], TPath.GetFileName(RcsFichero[K]), Rc]));
    end;
    // lo que va al .vrc, desde cada carpeta suya (BRCC_OutputDir) que no es la del proyecto
    for var VrcDir in VrcDirs do
      if (VrcDir <> '') and (ClaveDeRuta(SinBarraFinal(VrcDir)) <> ClaveDeRuta(SinBarraFinal(Dir))) then
        for var K := 0 to High(VrcTrozos) do
        begin
          Result := JuzgaTrozo(VrcTrozos[K], VrcValores[K], VrcFicheros[K], VrcDir);
          if Result <> '' then
            Exit;
        end;
    // ...y desde la carpeta de una compilacion APARTE, donde nace su .vrc: lo que desde ELLA exista es de la casa
    // del servidor o de mas arriba (un ..\..\..\ desde alli), y el compilador de recursos lo abriria. Solo lo
    // que existe: un icono relativo de verdad no esta alli, y se busca despues desde el proyecto (segunda pasada
    // de revisores de la 1.38)
    if AAparte <> '' then
      for var K := 0 to High(VrcTrozos) do
      begin
        var DesdeAparte := RutaDesde(AAparte, VrcTrozos[K].Trim);
        if (DesdeAparte <> '') and TFile.Exists(DesdeAparte) then
        begin
          Result := JuzgaTrozo(VrcTrozos[K], VrcValores[K], VrcFicheros[K], AAparte);
          if Result <> '' then
            Exit;
        end;
      end;
    // las carpetas del search path de la jaula: dcc lee sus fuentes, y sus directivas se juzgan
    // como las de la carpeta del proyecto, con el search path entero (V14 de la 1.23; S5)
    // (los incluidos que comparten, una vez: L14 de la 1.35)
    // ...y donde dcc busca un {$I}, un {$R} o un {$L} relativo que no esta junto a su fuente lleva
    // ademas la BIBLIOTECA de esta plataforma: $(DelphiLibraryPath) va en su IncludePath, su
    // ResourcePath y su ObjPath (CodeGear.Delphi.Targets 48-49, 132-133, 139-140). Sus carpetas, por
    // EL lector del IDE (IdePlatformLibraryPaths, el del motor); un nombre que sube (..) desde una de
    // ellas caia fuera de toda raiz y la puerta no lo miraba (revisor del diff de la ronda 7, MEDIDO:
    // {$R ..\..\..\..\..\..\..\<fuera>\x.res} desde lib\Win64\debug metio la marca en el exe; el de
    // un {$I}, de antes). Lo que encuentra ahi dentro es de la biblioteca y se lee: solo se niega lo
    // que sale de ella
    var Biblioteca := IdePlatformLibraryPaths(AInfo, APlat, VALOR_SEARCH_PATH, ACfg);
    var BusquedaDeDcc := Busqueda;
    for var B in Biblioteca do
      if IndexStr(B, BusquedaDeDcc) < 0 then
        BusquedaDeDcc := BusquedaDeDcc + [B];
    // la fuente que compila ESTE build, con el search path ya sabido (tambien para un {$I} que trae la clausula)
    for var P in Principales do
    begin
      Result := PrincipalDenegada(Dir, P, BusquedaDeDcc);
      if Result <> '' then
        Exit;
    end;
    var MemoBusqueda := TDictionary<string, string>.Create;
    try
      for var C in Busqueda do
      begin
        var Saltada: string;
        var DeLaCarpeta := FicherosQueRevisaLaPuerta(C, MascarasDe(SOURCE_EXTS), False, False, Saltada);
        if Saltada <> '' then
          Exit(Saltada);
        for var F in DeLaCarpeta do
        begin
          Result := DirectivasDenegadas(F, Dir, BusquedaDeDcc, nil, '', 0, '', MemoBusqueda);
          if Result <> '' then
            Exit;
        end;
      end;
    finally
      MemoBusqueda.Free;
    end;
    // la segunda pasada de las directivas (IncludesAplazadosDenegados) busca en las tres: el search
    // path, las de recursos y la biblioteca
    ABusqueda := BusquedaDeDcc;
    // (...y la de una compilacion APARTE, que va la PRIMERA en el ResourcePath de dcc: BRCC_OutputDir. Un $R
    // relativo que no esta junto a su fuente se abria desde ella, en la casa del servidor: un fichero de fuera de
    // toda raiz entraba en el binario, y que el juez compilase o no decia si existia - segunda pasada de
    // revisores de la 1.38, medido)
    if AAparte <> '' then
      Recursos := Recursos + [AAparte];
    for var R in Recursos do
      if IndexStr(R, ABusqueda) < 0 then
        ABusqueda := ABusqueda + [R];
  finally
    Vars.Free;
  end;
end;

{ El escaneo compile-only del .dproj en UN solo sitio (hazard + propiedad de IDE
  redefinida + directivas/imports/enlaces duros + lo que el build lee), para
  correrlo BAJO el cerrojo y sobre los MISMOS bytes que compilara msbuild.
  APlat/ACfg/AInfo/ATemporal: el build que se va a lanzar (las macros de lo
  que lee; ATemporal, su TEMP: EntornoDelBuild).
  Devuelve si hay que vaciar los eventos de build (y en AAvisaEventos, si
  alguno de los vaciados lo habria ejecutado el IDE); lanza con su motivo si
  el proyecto no pasa. ADespliega: lo que el build lee, tambien lo que despliega
  (LecturasDelBuildDenegadas: la segunda pasada de un Deploy). }
function EscaneoCompileOnly(const ADprojPath, APlat, ACfg: string;
  const AInfo: TRadStudioInfo; const ATemporal: string; AAllowScripts: Boolean;
  out AAvisaEventos: Boolean; ADespliega: Boolean = False; const AAparte: string = ''): Boolean;
const
  PROGRAMA_QUE_CGRC_BUSCA_EN_SU_CARPETA = 'resinator.exe';
begin
  // Compile-only guarantee: a build must not EXECUTE code. Scan the project for
  // shell-running / file-planting MSBuild tasks (a planted <Target><Exec>, a
  // build-event, a foreign <Import>) and refuse unless build scripts were
  // explicitly enabled. This is the point-of-execution gate, so it holds however
  // the .dproj got there - upload, edit, or a pre-existing one (field round 7,
  // CRITICAL). AllowBuildScripts is the trusted-project
  // opt-in; an inert custom <Target> now builds without it (field round 9 FP).
  // Los EVENTOS pre/post build (la firma, una copia) ya no cierran la puerta:
  // se compila con ellos vaciados (/p:PreBuildEvent= ...) y se dice. Sin eso
  // Un proyecto real no compilaba en el workspace de un agente, y "una cosa es compilar
  // la version final, otra poder trabajar y ejecutar mientras tanto" (David,
  // 24-sep-2026). Lo que ejecuta de verdad -un <Exec>/<Target> propio, un
  // <Import> ajeno- sigue rechazado: el MISMO escaner, primero sin contar los
  // eventos.
  Result := False;
  AAvisaEventos := False;
  if not AAllowScripts then
  begin
    var ProjXml := '';
    // sin leerlo NO se compila: el escaner miraba un texto vacio y daba el
    // .dproj por limpio (fallaba ABIERTO; sexta revision)
    try
      ProjXml := LeeTexto(ADprojPath, [ltJaula]);
    except
      on E: Exception do
        raise Exception.Create(MsgFmt(SR_BUILD_DPROJ_ILEGIBLE_FMT,
          [TPath.GetFileName(ADprojPath), E.Message]));
    end;
    var Hazard := DprojBuildHazard(ProjXml, TPath.GetFullPath(ADprojPath), True);
    if Hazard <> '' then
    begin
      TLogger.Warning(MsgFmt(SL_BUILD_DELPHI_BUILD_REFUSED_FMT,
        [TPath.GetFullPath(ADprojPath), Hazard]));
      raise Exception.Create(MsgFmt(SR_BUILD_HAZARD_FMT, [Hazard]));
    end;
    // Parte 2 del mismo gate: una propiedad de entorno que el IDE reserva,
    // redefinida por el proyecto o por algo que importa, desvia uno de los
    // <Import> propios del IDE (que confiamos sin leer, IsStockImport) a un
    // fichero elegido por el proyecto - codigo cargado en el build sin un
    // <Import> visible. Mismo opt-in (AllowBuildScripts) que el hazard: un
    // proyecto de confianza ya puede ejecutar de todos modos.
    var ResProp := RedefinedIdeImportProperty(TPath.GetFullPath(ADprojPath));
    if ResProp <> '' then
    begin
      TLogger.Warning(MsgFmt(SL_BUILD_DELPHI_BUILD_REFUSED_REDEFINES_FMT,
        [TPath.GetFullPath(ADprojPath), ResProp]));
      raise Exception.Create(MsgFmt(SR_BUILD_RESERVED_PROP_FMT, [ResProp]));
    end;
    // Parte 2b: lo que el proyecto escribe y los targets del IDE EJECUTAN - el programa de un
    // <Exec>, de un <UserTask> o de una tarea, o un argumento de su linea de ordenes (W37 del
    // cierre de la 1.35, medido el 19-dic con sondas inertes: <JavaCCommand> en un Android64 y
    // <CustomToolCommand> con un <UserTool> en un Win64 corrian su texto con la cuenta del
    // servicio). El juez de que llega a una orden son esos targets (Lsp.Dproj.
    // NombresQueLleganAUnaOrden); el mismo opt-in que el hazard.
    var Orden := OrdenDelBuildDenegada(TPath.GetFullPath(ADprojPath), AInfo.RootDir, APlat, ACfg, AAparte <> '');
    if Orden <> '' then
    begin
      TLogger.Warning(MsgFmt(SL_BUILD_DELPHI_BUILD_REFUSED_FMT, [TPath.GetFullPath(ADprojPath), Orden]));
      raise Exception.Create(Orden);
    end;
    // Parte 3: lo que el IDE ejecutaria de la carpeta del proyecto. cgrc lanza su
    // compilador por el nombre y lo busca PRIMERO en su carpeta actual, la del
    // proyecto (donde msbuild pone siempre a sus tareas): un resinator.exe del
    // agente corria con la cuenta del servicio y el build salia verde (V218 de
    // la 1.23.1, medido con Process Monitor y una sonda). El nombre no lo
    // decide el .dproj: BRCC_CompilerToUse solo elige este o msrc, que va por
    // su ruta. Bajo el cerrojo, como el resto: nada lo planta tras mirar.
    var Plantado := TPath.Combine(CarpetaDelDproj(ADprojPath),
      PROGRAMA_QUE_CGRC_BUSCA_EN_SU_CARPETA);
    if FileExists(Plantado) then
    begin
      TLogger.Warning(MsgFmt(SL_BUILD_DELPHI_BUILD_REFUSED_FMT,
        [TPath.GetFullPath(ADprojPath), PROGRAMA_QUE_CGRC_BUSCA_EN_SU_CARPETA]));
      raise Exception.Create(MsgFmt(SR_BUILD_PROGRAMA_EN_SU_CARPETA_FMT,
        [PROGRAMA_QUE_CGRC_BUSCA_EN_SU_CARPETA]));
    end;
    Result := DprojBuildHazard(ProjXml, TPath.GetFullPath(ADprojPath), False) <> '';
    // se vacian todos; el aviso, solo si tenia texto uno que los targets del
    // IDE EJECUTAN (el juez es su fichero): un PostLinkEvent no lo habria
    // ejecutado el IDE tampoco (V18 de la 1.23.1)
    AAvisaEventos := Result and (DprojBuildHazard(ProjXml, TPath.GetFullPath(ADprojPath),
      EventosQueEjecutaElIde(AInfo.RootDir)) <> '');
  end;
  // Before a single line is compiled: what does this project pull in from
  // outside, and is it allowed to? Same shape as the hazard check above.
  // Parte 3 del mismo gate (1.21.2): lo que el build LEE por lo que el
  // proyecto escribe (el icono, el manifiesto, los search paths, los .rc, los
  // DeployFile...), siempre: la jaula de leer no es un opt-in del operador.
  // Las directivas de la carpeta del proyecto, PRIMERO (el in del .dpr antes que el .dproj: V14
  // de la 1.23); un {$I} que no encuentran sin el search path se juzga cuando este se sabe,
  // donde lo buscaria dcc (IncludesAplazadosDenegados; S5 de la revision 3 de la 1.35)
  var Pendientes := TList<TIncludeAplazado>.Create;
  try
    var IncBad := IncludeDirectivesDenied(ADprojPath, Pendientes);
    if IncBad = '' then
    begin
      var Busqueda: TArray<string>;
      var LecturaMala := LecturasDelBuildDenegadas(ADprojPath, APlat, ACfg, AInfo, ATemporal, Busqueda, ADespliega, AAparte);
      if LecturaMala <> '' then
      begin
        TLogger.Warning(MsgFmt(SL_BUILD_DELPHI_BUILD_REFUSED_FMT,
          [TPath.GetFullPath(ADprojPath), LecturaMala]));
        raise Exception.Create(LecturaMala);
      end;
      IncBad := IncludesAplazadosDenegados(ADprojPath, Pendientes, Busqueda);
    end;
    if IncBad <> '' then
    begin
      TLogger.Warning(MsgFmt(SL_BUILD_DELPHI_BUILD_REFUSED_FMT,
        [TPath.GetFullPath(ADprojPath), IncBad]));
      raise Exception.Create(IncBad);
    end;
  finally
    Pendientes.Free;
  end;
end;


{ Un .res SIN recursos: solo la entrada nula con que empieza todo fichero de
  recursos de Windows (DataSize 0 y nada detras de su cabecera, HeaderSize =
  el fichero), el formato que escriben rc y brcc32. Lo deja asi un build de
  Linux64 (32 bytes, medido el 24-oct-2026); uno de Windows siempre le deja
  algo (el RCDATA de las plataformas: 96 bytes en una consola sin icono ni
  version). False si no esta o no se lee. }
function ResSinRecursos(const APath: string): Boolean;
var
  B: TArray<Byte>;
begin
  Result := False;
  if (APath = '') or not TFile.Exists(APath) then
    Exit;
  try
    // por LA puerta de leer: es del proyecto, en la jaula que aprobo el build
    B := LeeBytes(APath, [ltJaula]);
  except
    Exit; // uno que no se lee no dice nada
  end;
  // DataSize y HeaderSize, los dos primeros DWORD de la primera entrada
  Result := (Length(B) >= 8) and (PCardinal(@B[0])^ = 0) and
    (PCardinal(@B[4])^ = Cardinal(Length(B)));
end;

{ msbuild cierra cada aviso y cada error con " [<ruta del .dproj>]": la MISMA
  ruta en cada linea, cerca del 40% de un aviso (medido el 6-oct-2026 compilando
  este repo). Fuera, antes de ensenarla: errors[], warnings[] y la cola salen
  sin ella. }
function SinRutaDelProyecto(const ALinea: string): string;
begin
  Result := TRegEx.Replace(ALinea,
    '\s\[[^\[\]]+\.(?:dproj|groupproj)\]\s*$', '', [roIgnoreCase]);
end;

{ Lo que msbuild dejo en uno de sus ficheros de /flp. Sin fichero o sin poder
  leerlo, nada: lo que dijera sigue en la cola, y un log no tumba la respuesta
  del build. }
function LineasDelLogDeMsBuild(const ARuta: string): TArray<string>;
begin
  Result := [];
  try
    if TFile.Exists(ARuta) then
      for var L in LineasDelTexto(LeeTexto(ARuta, [ltTemporal])) do
        if L.Trim <> '' then
          Result := Result + [SinRutaDelProyecto(L).Trim];
  except
    Result := [];
  end;
end;

{ El codigo de dcc de una linea de msbuild (F2039, W1054, H2077), o '': el primero
  de la linea. Antes de el solo va el fichero, y un nombre de fichero no lleva dos
  puntos: una carpeta F2039Demo no es un F2039. Por el codigo, porque un dcc
  traducido no dice "Hint" ni "Could not".
  Las dos formas son del juez: la de msbuild ("U.pas(3): error E2003: texto") y
  la de dcc tal como la imprime ("U.pas(3) Error: E2003 texto"), que msbuild deja
  sin convertir cuando dcc corta el principio de la linea (C3 de la 1.29.2:
  MensajesSinClasificar). La de msbuild primero: es la de casi todas. Devuelve
  donde empieza el codigo en la linea (0 = sin codigo), para leer lo que le sigue,
  y en ADeDcc si vino en la forma de dcc. EL lector de las dos: nadie mas lleva
  sus patrones (test_paisaje). }
function PosicionDelCodigo(const ALinea: string; out ACodigo: string; out ADeDcc: Boolean): Integer;
begin
  var M := TRegEx.Match(ALinea, '\b([EFHW]\d+):');
  ADeDcc := not M.Success;
  if ADeDcc then
    M := TRegEx.Match(ALinea, ':\s([EFHW]\d+)\s');
  if not M.Success then
  begin
    ACodigo := '';
    ADeDcc := False;
    Exit(0);
  end;
  ACodigo := M.Groups[1].Value;
  Result := M.Groups[1].Index;
end;

function CodigoDelCompilador(const ALinea: string): string;
var
  DeDcc: Boolean;
begin
  PosicionDelCodigo(ALinea, Result, DeDcc);
end;

{ El fichero que nombra una linea de msbuild o de dcc ("U.pas(3): error E2003",
  "D:\x\U.pas(3,5): warning W1036", "U.pas(3) Error: E2003"): lo de antes de su
  codigo, hasta el "(" de su linea - por EL lector de las dos formas
  (PosicionDelCodigo). '' si no nombra ninguno. }
function FicheroDelMensaje(const ALinea: string): string;
var
  Codigo, Texto: string;
  Numero: Integer;
begin
  PartesDelMensaje(ALinea, Codigo, Result, Texto, Numero);
end;


function PartesDelMensaje(const ALinea: string; out ACodigo, AFichero, ATexto: string; out ANumero: Integer): Boolean;
var
  DeDcc: Boolean;
begin
  AFichero := '';
  ATexto := '';
  ANumero := 0;
  var En := PosicionDelCodigo(ALinea, ACodigo, DeDcc);
  Result := En > 0;
  if not Result then
    Exit;
  // lo que sigue al codigo (en la forma de msbuild, tras sus dos puntos)
  ATexto := Copy(ALinea, En + Length(ACodigo), MaxInt).TrimLeft([':', ' ']).TrimRight;
  var Antes := Copy(ALinea, 1, En - 1);
  var P := Antes.LastIndexOf('('); // 0-based
  // tras el "(" va la linea, en digitos (y ",columna")
  if (P <= 0) or (P + 1 >= Length(Antes)) or not CharInSet(Antes.Chars[P + 1], ['0' .. '9']) then
    Exit;
  AFichero := Antes.Substring(0, P).Trim;
  var Q := P + 1;
  while (Q < Length(Antes)) and CharInSet(Antes.Chars[Q], ['0' .. '9']) do
    Inc(Q);
  ANumero := StrToIntDef(Antes.Substring(P + 1, Q - P - 1), 0);
end;

{ Si la linea es de un fichero cuyo NOMBRE casa con una de AMascaras (el files=
  de delphi_build; informes de Fable, 27-nov-2026), con la pregunta que
  TDirectory le hace a cada nombre, la de delphi_list (TPath.MatchesPattern). }
function MensajeDeFicheros(const ALinea: string; const AMascaras: TArray<string>): Boolean;
begin
  Result := False;
  var Nombre := ExtractFileName(FicheroDelMensaje(ALinea));
  if Nombre = '' then
    Exit;
  for var M in AMascaras do
    if TPath.MatchesPattern(Nombre, M) then
      Exit(True);
end;

function EsMensajeSinClasificar(const ALinea: string): Boolean;
var
  Codigo: string;
begin
  PosicionDelCodigo(ALinea, Codigo, Result);
end;

function CitaTrasElCodigo(const ALinea, ACodigo: string): string;
var
  P, Q: Integer;
  Codigo: string;
begin
  Result := '';
  // el codigo y donde esta, en cualquiera de las dos formas (PosicionDelCodigo);
  // la primera cita que le sigue (una ruta no lleva dos puntos tras el nombre de
  // una carpeta: lo de antes del codigo no cuenta)
  var DeDcc: Boolean;
  var En := PosicionDelCodigo(ALinea, Codigo, DeDcc);
  if (En = 0) or (Codigo <> ACodigo) then
    Exit;
  P := Pos('''', ALinea, En + Length(Codigo));
  if P = 0 then
    Exit;
  Q := Pos('''', ALinea, P + 1);
  if Q = 0 then
    Exit;
  Result := Copy(ALinea, P + 1, Q - P - 1);
end;

{ Para msbuild, un hint de dcc es un aviso ("Hint warning H2077:") }
function EsHintDelCompilador(const ALinea: string): Boolean;
begin
  Result := CodigoDelCompilador(ALinea).StartsWith('H');
end;

{ Si dcc dijo ACodigo en alguno de esos ficheros de /flp (el de errores y el de
  mensajes: un F2039 con la ruta del .exe cortada solo esta en el segundo) }
function LogDiceCodigo(const ARutas: array of string; const ACodigo: string): Boolean;
begin
  Result := False;
  for var Ruta in ARutas do
    for var L in LineasDelLogDeMsBuild(Ruta) do
      if SameText(CodigoDelCompilador(L), ACodigo) then
        Exit(True);
end;

{ Los mensajes de dcc que msbuild NO clasifico, en su orden: no estan en
  errors.log ni en warnings.log, y sin ellos el agente ve el F2063 del .dpr o el
  MSB6006 sin la causa. Los guarda el log de /flp3 (minimal), con la forma de dcc
  (EsMensajeSinClasificar; C3 de la 1.29.2). La forma sola no basta: lo que
  msbuild SI clasifico lo dicen sus propios logs (AClasificados: errors.log y
  warnings.log), y una linea que esta en ellos no es de las que se perdieron por
  mucho que tenga esa forma - el "Error: E0003 ..." de CodeGear.Deployment.targets
  cuando la conexion falla: BUILD-074 decia que dcc lo habia cortado y salia dos
  veces en errors[] (Hermes, 21-nov-2026, D36 de la 1.29.3). Sin fichero, nada:
  el build no se cae por un log. }
function MensajesSinClasificar(const ARuta: string;
  const AClasificados: array of string): TArray<string>;
begin
  Result := [];
  var YaClasificadas := TStringList.Create;
  try
    YaClasificadas.Sorted := True;
    YaClasificadas.Duplicates := dupIgnore;
    YaClasificadas.CaseSensitive := True;
    for var Ruta in AClasificados do
      for var L in LineasDelLogDeMsBuild(Ruta) do
        YaClasificadas.Add(L);
    for var L in LineasDelLogDeMsBuild(ARuta) do
      if EsMensajeSinClasificar(L) and (YaClasificadas.IndexOf(L) < 0) then
        Result := Result + [L];
  finally
    YaClasificadas.Free;
  end;
end;

const
  { Los codigos con que falla la cadena de Android de RAD Studio en una unidad
    de red (K2): E2312 NoSuchFileException ...\assets (Java/aapt), MSB4018
    (CopyFiles ...\debug\lib<P>.so, WriteLinesToFileIfChanged), E0009 Cannot
    create file ...\res\<sub>\... (paclient --put) y E0018 Unable to delete
    directory ...\<P>\ (_CleanRemoteDir). MEDIDO el 3-dic-2026 (David: "mide
    K2"), lo que parecia azar es CONCURRENCIA: dos Deploys de Android a la vez
    en el mismo recurso del NAS, de uno o de dos clientes, 19 de 20 y 18 de 20
    mal; de uno en uno, 0 de 12, 0 de 16 y 0 de 20; con la misma concurrencia en
    un recurso de Windows y en un disco local, ninguno de estos. E0009 y E0018
    son los que mas salen desde la 1.30.1 (salen de CodeGear.Deployment.targets,
    medido). No hay juez de "fallo de SMB": es una lista NUESTRA, esta, y solo
    crece con una medida. MSB3061 Unable to delete file ...\<P>.apk, SOLO con "Could
    not find a part of the path": dos baterias a la vez en el mismo NAS (29-dic-2026, V17 de
    la 1.41); a secas dice tambien que el .apk esta en uso, y eso si es del agente. Un
    fallo de verdad de la misma cadena no esta y no lleva la nota: el E0004 File
    does not exist de un fichero de despliegue que falta (medido hasta la 1.30.1;
    hoy la cadena lo salta con un aviso si no es Required) y el "Required local
    file ... not found" sin codigo (medido el 17-dic-2026). }
  CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED: array [0 .. 4] of string = ('E2312', 'MSB4018', 'E0009', 'E0018', 'MSB3061');
  MSB3061_DEL_AZAR = 'Could not find a part of the path'; // ...y ese, solo si dice esto

{ Si un Deploy fallido es el fallo de la cadena de Android de RAD Studio en red (la concurrencia de K2)
  (BUILD-083): TODOS sus errores los da un fichero de la instalacion
  (<ARootDir>\bin: sus .targets, cuya ruta entera escribe msbuild al principio
  de la linea de un error suyo), no el proyecto ni su codigo, y cada uno lleva
  uno de CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED (como palabra). False sin errores. }
function FalloAlAzarDeAndroid(AErrors: TJSONArray; const ARootDir: string): Boolean;
begin
  Result := (AErrors.Count > 0) and (ARootDir <> '');
  var Bin := IncludeTrailingPathDelimiter(BinDelIde(ARootDir));
  for var I := 0 to AErrors.Count - 1 do
    if Result then
    begin
      var L := AErrors.Items[I].Value.Trim;
      Result := StartsText(Bin, L) and
        TRegEx.IsMatch(L, '\b(' + string.Join('|', CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED) + ')\b') and
        (not L.Contains('MSB3061') or L.Contains(MSB3061_DEL_AZAR));
    end;
end;

function RunMsBuild(ADprojPath: string; const APlatform, AConfig, ATarget: string;
  const AProfile, ADeviceId: string; ATimeoutMs: Integer;
  const ASdk, AVerbosity, AOut: string; const AFicheros: TArray<string>;
  const AAparte, AMasOpciones: string): TJSONObject;
const
  TOPE_HINTS = 50; // cuantos van en hints[]; hintsTotal dice los demas
  BUILD_LOGS_SUB = 'build-logs';
  REINTENTOS_DEL_BLOQUEO = 4; // los de un .exe en uso (F2039)
  // el target del juez que vacia la carpeta del paquete de Android
  // ($(APK_RootDir)); su nombre, UNA vez (K2 de la 1.30.1)
  TARGET_VACIA_EL_APK = 'CleanAndroidApkRootDir';
var
  Info: TRadStudioInfo;
  Output, Line, Plat, Cfg, Target: string;
  ExitCode: DWORD;
  Errors, Warnings, Hints: TJSONArray;
  HintsTotal: Integer;
  AvisosFuera, HintsFuera: Integer; // los de otros ficheros que files= dejo fuera
  EsPaquete: Boolean;
  EventosSaltados: Boolean; // eventos pre/post build vaciados en este build
  EventosAvisados: Boolean; // ...y alguno lo habria ejecutado el IDE (V18)
  YaDicho: TStringList; // lo que ya va en errors[]/warnings[]: la cola no lo repite
  Cola: string;
  Lines: TArray<string>;
  LineasDeCola: Integer;
begin
  // Un .dpr/.dpk se compila por su .dproj, como lo resuelven delphi_config y
  // delphi_test (DprojDe): aqui contestaba BUILD-016 "no es un proyecto"
  // (Hermes, validacion de la 1.16.0). Antes de la puerta: juzga el fichero real.
  ADprojPath := DprojDe(ADprojPath);
  var Denied := WriteTargetDenied(ADprojPath); // compilar escribe junto al proyecto
  if Denied <> '' then
    raise Exception.Create(Denied);
  if not FileExists(ADprojPath) then
    // la carpeta del proyecto, o ...\X.dproj con el proyecto en ...\X\: los nombra
    raise Exception.Create(NoEsFichero(ADprojPath, MsgFmt(SR_BUILD_DPROJ_NO_EXISTE_FMT, [ADprojPath]), DPROJ_EXTS));
  // A TYPE check, before anything reads the file or spawns anything. Without
  // it the hazard scan below was a substring search standing in for one, and
  // it failed in both directions at once (measured 2026-09-20): CHANGELOG.md
  // was refused for an <Exec> task it does not have - the word appears in
  // prose describing that very guard - while LICENSE, with no "exec"
  // anywhere, went straight through and MSBuild was spawned on the text of
  // an MIT licence. The refusal even named a real config key
  // (AllowBuildScripts) for a condition that was not happening, which is how
  // an agent ends up asking the operator to enable build scripts in order to
  // compile a markdown file.
  if not EsDproj(ADprojPath) then
    raise Exception.Create(MsgFmt(SR_BUILD_NOT_A_PROJECT_FMT,
      [TPath.GetFileName(ADprojPath)]));
  // Una configuracion que el proyecto no tiene, o una verbosidad inventada,
  // se aceptaban en silencio: "Relase" compilaba en Win64\Relase\ con los
  // ajustes de Base (segunda revision, 27-sep-2026). La configuracion, por
  // EL juez (Lsp.Dproj.ConfigDelBuild, el de delphi_test y delphi_config):
  // sin config, la SELECCIONADA en el proyecto, la que compilan el IDE y
  // msbuild mientras nadie pide otra (era Debug a fuego, como la plataforma
  // hasta la 1.15; delphi_config set-active la cambia), y con el nombre que
  // declara el proyecto: lo que teclea el agente solo elige (2an)
  Denied := ConfigDelBuild(ReadDproj(ADprojPath), AConfig, Cfg);
  if Denied <> '' then
    raise Exception.Create(Denied);
  if (AVerbosity <> '') and not MatchText(AVerbosity, ['quiet', 'normal', 'verbose']) then
    raise Exception.Create(MsgFmt(SR_BUILD_VERBOSITY_FMT, [AVerbosity]));
  // out=, ANTES de compilar (lo que tarda): lo que el escritor negaria al
  // colocarlo y .txt/.log, por EL juez de un volcado (el de logcat y remote-run)
  if AOut.Trim <> '' then
  begin
    Denied := VolcadoDenegado(AOut.Trim, MsgText(SR_BUILD_OUT_LOG));
    if Denied <> '' then
      raise Exception.Create(Denied);
  end;
  // El escaneo compile-only (hazard, propiedad de IDE redefinida, directivas e
  // imports) se hace mas abajo, BAJO el cerrojo de escritura y pegado a msbuild
  // (EscaneoCompileOnly): se escanean y se compilan los MISMOS bytes del .dproj.
  Info := DiscoverRadStudio;
  if not Info.Found then
    raise Exception.Create(MsgText(SE_BUILD_RAD_STUDIO_INSTALLATION_DISCOVERED));
  if not FileExists(Info.RsVarsBat) then
    raise Exception.Create(MsgFmt(SE_BUILD_RSVARS_BAT_FOUND_FMT, [Info.RsVarsBat]));
  // msbuild SIN cmd.exe (2an de la 1.18.2; David 13-oct: "un agente pide una
  // operacion, nunca ejecuta nada"). Era cmd.exe /c "rsvars.bat && msbuild
  // ...": heredaba el entorno ENTERO del servidor (su configuracion incluida)
  // y cmd buscaba 'msbuild' PRIMERO en su cwd, la carpeta del proyecto: un
  // msbuild.bat plantado alli lo ejecutaba el servidor (medido el 13-oct
  // contra produccion). Ahora el entorno es el del build (EntornoDelBuild: la
  // tabla de VariablesDelBuild, rsvars.bat con la del IDE encima, sin las
  // DELPHI_MCP_*), y msbuild.exe va por su RUTA, buscada solo en el PATH que
  // pone rsvars.bat, el de la instalacion (ProgramaEnPath). Antes del cerrojo:
  // si falta, no se lanza nada.
  // (por EL lector de una variable de esa tabla: C16 de la 1.35)
  var PathRs := ValorDeVariable(VariablesDeRsVars(Info), 'PATH');
  // ...y en una carpeta donde el agente no escribe (ProgramaDelOperador, B1)
  var MsBuildExe := ProgramaDelOperador('msbuild.exe', PathRs);
  if MsBuildExe = '' then
    raise Exception.Create(MsgFmt(SR_BUILD_MSBUILD_NO_ENCONTRADO_FMT, [Info.RsVarsBat]));

  // La plataforma con SU nombre (un nombrador: CanonicalPlatform). La puerta
  // la valida sin mirar mayusculas y aqui llegaba tal cual: platform=win64
  // compilaba a una carpeta "win64" y msbuild caia con MSB4018 (quinta
  // revision).
  // (por LA pregunta de toda tool, PlataformaPedida; vacia vale: C7 de la 1.35)
  Plat := '';
  if APlatform.Trim <> '' then
  begin
    var NoVale := PlataformaPedida(APlatform, Plat);
    if NoVale <> '' then
      raise Exception.Create(NoVale);
  end;
  // Sin plataforma, la del proyecto: la que compilan el IDE y msbuild
  // mientras nadie la cambia (hasta la 1.15 era Win32 a fuego, aunque el
  // proyecto tuviera Win64 por defecto, como los que crea delphi_create).
  var Proyecto := ReadDproj(ADprojPath);
  // un .dproj a medias (no cierra su <Project>) no se juzga ni se compila:
  // se decia "plataforma no habilitada", que es lo que un fichero cortado
  // por el final parece (Hermes, 21-oct-2026)
  if Proyecto.Incompleto then
    raise Exception.Create(MsgFmt(SR_BUILD_DPROJ_INCOMPLETO_FMT, [ADprojPath]));
  Plat := PlataformaDelBuild(Plat, Proyecto);
  // Lo que el proyecto no puede ser en esa plataforma (VCL fuera de Windows)
  // se dice ANTES de compilar, con la regla de add-platform (CanTarget): el
  // build caia con F2613 Vcl.Forms y la pista mandaba a add-searchpath.
  var NoPuede := '';
  if not Proyecto.CanTarget(Plat, NoPuede) then
    raise Exception.Create(MsgEnvuelve(SR_RECHAZADO_FMT, NoPuede));
  // Y solo una plataforma que el proyecto declara activa: lo que se compila
  // aqui lo compila igual el operador en el IDE sin reconfigurar nada.
  NoPuede := PlataformaNoDeclarada(Proyecto, Plat);
  if NoPuede <> '' then
    raise Exception.Create(NoPuede);
  Target := ATarget.Trim;
  if Target = '' then
    Target := BUILD_TARGET_POR_DEFECTO;
  // el target con SU nombre, uno del cuarteto que admite la puerta (lo que
  // teclea el agente solo elige; a /t: iba tal cual, con sus mayusculas)
  var IdxTarget := IndexText(Target, TARGETS_DE_BUILD);
  if IdxTarget < 0 then
    raise Exception.Create(MsgFmt(SR_BUILD_TARGET_FMT, [Target]));
  Target := TARGETS_DE_BUILD[IdxTarget];
  // Donde deja la salida, con la plataforma y la config de ESTE build, y las
  // carpetas que el build suple porque el proyecto no las declara (Suplidas:
  // van a la linea de msbuild y a la respuesta)
  var Suplidas: TArray<TBuildOutputDir>;
  var SalidaMala := '';
  // Una compilacion APARTE (AAparte) no deja nada en las salidas del proyecto: TODAS van, por /p:, a su carpeta de la
  // casa - tambien las que el proyecto declara, que una global gana a lo escrito -, y ninguna se juzga: no son del
  // proyecto ni las nombra el agente
  if AAparte <> '' then
    for var Tag in BUILD_OUTPUT_TAGS do
    begin
      var DeLaCasa := Default(TBuildOutputDir);
      DeLaCasa.Tag := Tag;
      DeLaCasa.Dir := AAparte;
      Suplidas := Suplidas + [DeLaCasa];
    end
  else
    SalidaMala := SalidaDenegada(ADprojPath, Plat, Cfg, Suplidas);
  if SalidaMala <> '' then
  begin
    TLogger.Warning(MsgFmt(SL_BUILD_DELPHI_BUILD_REFUSED_FMT,
      [TPath.GetFullPath(ADprojPath), SalidaMala]));
    raise Exception.Create(SalidaMala);
  end;
  // El TEMP de ESTE build, en su carpeta de .dcu (CarpetaDelTemporalDelBuild),
  // y el entorno de msbuild con el (EntornoDelBuild): lo que el enlazador graba
  // en un ELF es una ruta del proyecto, no el perfil del usuario del servicio
  // (el de una compilacion APARTE, en SU carpeta de la casa: iba a la carpeta de .dcu que DECLARA el proyecto, sin
  // puerta ninguna, y un rename en preview creaba carpetas y escribia en el proyecto, en una raiz de solo lectura
  // y fuera de toda raiz - segunda pasada de revisores de la 1.38, medido)
  var TemporalDelBuild := NuevaCarpetaDescarga(
    (if AAparte <> '' then AAparte else CarpetaDelTemporalDelBuild(ADprojPath, Plat, Cfg, Suplidas)));
  // ...sin las variables de la cuenta del servicio: msbuild expande los $(VAR) del .dproj del
  // agente, y una de ellas volvia en un error (EntornoSinLaCuenta; S6 de la revision 3 de la 1.35)
  var EntornoMsBuild := EntornoSinLaCuenta(EntornoDelBuild(Info, TemporalDelBuild));
  // Deploy ALWAYS builds first: a bare /t:Deploy repackages and ships the
  // PREVIOUS binary with today's date and zero warnings - the measured
  // half-a-session trap (vault: delphi-android-deploy-sin-build). The IDE
  // never deploys stale either.
  // Lo que corre msbuild va aparte de lo que se pidio: la respuesta dice
  // "target": "Deploy", lo que el agente puede volver a pedir (decia
  // "Build;Deploy", que BUILD-004 niega como entrada: Hermes lo copio de la
  // respuesta y se lo negamos, 17-oct-2026)
  var TargetsMsBuild := Target;
  if SameText(Target, 'Deploy') then
  begin
    TargetsMsBuild := 'Build;Deploy';
    // ...y empieza con la carpeta del paquete de Android VACIA: es la jaula. El
    // paclient --Clean de cada Deploy de Android (_CleanRemoteDir) limpia esa
    // carpeta CRUZANDO una junction que haya en ella y vacia lo de detras: en
    // la 1.30.0 una junction alli a una victima de fuera de las raices la
    // dejaba vacia (medido con paclient a pelo y en test_deploy_android_1301
    // A3). La vacia antes el juez: su target sabe donde esta ($(APK_RootDir))
    // y para que plataformas (su Condition), borra solo esa carpeta -Clean
    // entero se llevaria los .dcu- y su RemoveDir quita un enlace sin seguirlo
    // (medido, dentro y siendo ella uno). Solo si la instalacion lo declara
    // (TargetDelIde): pedir uno que no tiene es MSB4057. NO arregla los fallos
    // de un Deploy en una unidad de red (E2312 ...\assets, MSB4018): salen al
    // azar con y sin esto (K2 de la 1.30.1, medido; sigue abierto)
    if TargetDelIde(Info.RootDir, TARGET_VACIA_EL_APK) then
      TargetsMsBuild := TARGET_VACIA_EL_APK + ';' + TargetsMsBuild;
  end;
  // La puerta de RemoteHosts, tambien aqui: un deploy por perfil MARCA el host
  // del perfil (PAClient), igual que test-connection / remote-run, asi que pasa
  // por la MISMA puerta (ProfileHostDenied). Hasta la 1.15 el deploy la saltaba
  // (R1, medido 2026-10-06: llegaba a marcar un host fuera de RemoteHosts).
  // Falla cerrado: host no permitido, o perfil que no se puede comprobar, y no
  // compila ni despliega.
  // El perfil juzgado es el MISMO que usa msbuild: el de la llamada y, si no
  // viene, el que el proyecto declara para esa plataforma (set-profile, o el
  // IDE), que es lo que $(Profile) lee del .dproj. Juzgar solo el argumento
  // dejaba la puerta abierta por el proyecto (medido 2026-10-06: deploy sin
  // profile= y con <Profile> en el .dproj, E0003 contra un host fuera de
  // RemoteHosts). msbuild lo recibe EXPLICITO, tambien vacio: /p:Profile= es
  // una propiedad global, y ni el proyecto ni el $(DefaultProfile) de
  // EnvOptions.proj pueden ponerle otro que nadie juzgo. Sin perfil, se niega
  // antes de compilar (BUILD-058, abajo).
  var Perfil := AProfile.Trim;
  // Android no despliega por PAServer: en un Deploy, un profile= se niega, y
  // el <Profile> que el proyecto lleve (set-profile lo escribia hasta la
  // 1.20.2) no se lee - msbuild recibe /p:Profile= vacio. Con el, el primer
  // Deploy fallaba E8712 y los demas decian "Deployed through profile" con el
  // .apk aqui (medido el 18-oct-2026). Como la puerta de hosts, solo en un
  // Deploy: un Build no despliega, el perfil no hace nada en el
  var SinPAServer := SistemaDelPAServer(Plat) = spDesconocido;
  if Target.Contains('Deploy') and SinPAServer and (Perfil <> '') then
    raise Exception.Create(MsgFmt(SR_CONFIG_PROFILE_SIN_PASERVER_FMT, [Plat]));
  // de donde sale el que se usa: la llamada, el proyecto o el IDE (la respuesta lo dice)
  var FuenteDelPerfil := IfThen(Perfil <> '', 'call', '');
  if Target.Contains('Deploy') and not SinPAServer and (Perfil = '') then
  begin
    Perfil := PropiedadDelProyecto(ADprojPath, Plat, Cfg, 'Profile');
    if Perfil <> '' then
      FuenteDelPerfil := 'project';
  end;
  // ...y si el proyecto tampoco lo dice, el que el IDE tiene para la
  // plataforma, como despliega el IDE: UNO para todos sus proyectos
  // (RemoteProfiles\Default_<plataforma>; medido con David el 24-oct-2026, y
  // David: "hazlo como el IDE"). Paraba con "Missing profile name". Pasa por los
  // mismos jueces de abajo y va EXPLICITO a /p:Profile=: lo que EnvOptions.proj le
  // daria a msbuild (el IDE escribe alli el mismo, un <Profile> con condicion,
  // medido) sigue sin llegar sin juez
  if Target.Contains('Deploy') and not SinPAServer and (Perfil = '') then
  begin
    Perfil := PerfilPorDefectoDelIde(Info.Version, Plat);
    if Perfil <> '' then
      FuenteDelPerfil := 'ide-default';
  end;
  // ...y sin NINGUNO, se niega aqui: msbuild recibe /p:Profile= vacio y no
  // despliega nada; compilaba antes (41 s en Linux64) para parar en "Missing
  // profile name", y un Win64 igual con su manifiesto, o en MSB4057 sin el
  // (medido el 24-oct-2026). Con los perfiles que despliegan la plataforma.
  // La regla es la del juez, el target del IDE al que espera todo Deploy
  // (_VerifyProfile, CodeGear.Profiles.Targets): perfil para todo menos
  // Android y menos Windows con BT_BuildType=AppStore, el paquete de la Store,
  // que no va a ninguna maquina (David pregunto si Win32/Win64 lo necesitaban:
  // ese caso se negaba aqui y el IDE lo hace)
  if Target.Contains('Deploy') and not SinPAServer and (Perfil = '') and
     not ((SistemaDePlataforma(Plat) = spWindows) and
          SameText(PropiedadDelProyecto(ADprojPath, Plat, Cfg, 'BT_BuildType').Trim, 'AppStore')) then
    raise Exception.Create(MsgFmt(SR_BUILD_DEPLOY_SIN_PERFIL_FMT, [Plat, Plat,
      ONinguno(string.Join(', ', PerfilesDePlataforma(Info.Version, Plat)))]));
  // la negativa de un perfil que el agente no nombro dice de donde salio
  var DeDonde := '';
  if FuenteDelPerfil = 'ide-default' then
    DeDonde := MsgFmt(SF_BUILD_PERFIL_DEL_IDE_FMT, [Perfil, Plat])
  else if FuenteDelPerfil = 'project' then
    DeDonde := MsgFmt(SF_BUILD_PERFIL_DEL_PROYECTO_FMT, [Perfil, Plat]);
  // El perfil, venga de la llamada o del .dproj, es UNO de los que el IDE
  // declara (PerfilDelIde, el juez de set-profile), con su nombre, el de la
  // lista. El del .dproj llegaba a /p:Profile= sin juez; lo que teclea el
  // agente solo elige (punto 3 del build, 1.19.0)
  if Perfil <> '' then
  begin
    var PerfilIde := PerfilDelIde(Info.Version, Perfil);
    if PerfilIde = '' then
      // con el texto de la casa del deploy (PAS-053, el de ProfileHostDenied):
      // un hecho, un texto
      raise Exception.Create(MsgFmt(SR_PROFILE_NO_EXISTE_FMT, [Perfil]) + DeDonde);
    Perfil := PerfilIde;
  end;
  if Target.Contains('Deploy') and (Perfil <> '') then
  begin
    // ...uno que DESPLIEGA esta plataforma (el juez de set-profile: uno de
    // Windows no despliega un Linux64), antes de marcar su host
    var NoSirve := PerfilQueNoSirve(Info.Version, Perfil, Plat);
    if NoSirve <> '' then
      raise Exception.Create(NoSirve + DeDonde);
    var HostDenegado := ProfileHostDenied(Perfil);
    if HostDenegado <> '' then
      raise Exception.Create(HostDenegado + DeDonde);
    // ...y un proyecto que el operador deja ejecutar en un destino (SU lista,
    // RemoteRunProjects, por LA puerta de remote-run): el deploy lo deja en
    // <usuario>-<perfil>/<Nombre>/, donde remote-run ejecuta lo que haya, y
    // un homonimo de cualquier carpeta pisaba la del permitido (Fable,
    // revision de la 1.22.2; David: "si, tiene razon Fable")
    var NoEjecutable := RemoteRunProjectDenied(ADprojPath);
    if NoEjecutable <> '' then
      raise Exception.Create(NoEjecutable);
    // ...y un nombre que no rompa un campo de paclient: msbuild compone el
    // --put del Deploy con el nombre del proyecto como carpeta remota
    // (<usuario>-<perfil>/<Nombre>/), y un ',' o ';' partiria el campo (V217)
    var NombrePaclient := NombreDeProyectoParaPaclientDenegado(ADprojPath);
    if NombrePaclient <> '' then
      raise Exception.Create(NombrePaclient);
    // ...y ningun trabajo de remote-run de este proyecto VIVO en ese perfil: un Deploy
    // reescribe la carpeta de la que corre (en Linux nada lo bloquea), como el IDE pide
    // parar el programa antes (W16 de la 1.35, informe de campo; lo que no se puede
    // preguntar no niega: TrabajoVivoDe)
    var Vivo := TrabajoVivoDe(Perfil, ADprojPath);
    if Vivo <> '' then
      raise Exception.Create(MsgFmt(SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT, [Vivo, Perfil, ADprojPath]));
  end;
  // The deployment targets address the remote machine through $(Profile)
  // (their PAClient task takes ProfileName="$(Profile)"). Vetted at the gate
  // like every argument that lands on this command line.
  var ProfileArg := '';
  if Target.Contains('Deploy') or (Perfil <> '') then
    ProfileArg := ' /p:Profile=' + ComillasSinEscape(Perfil); // entre comillas, como Config: segunda barrera
  // Remote platforms get a deployment manifest when the project has none:
  // minimal (the project output) for PAServer targets, the full measured
  // apk staging map for Android. An IDE-written .deployproj is used as-is.
  var ManifestNew := False;
  var ManifestFilled := False;
  var RecursosAnadidos := ''; // lo unico que le faltaba al que ya habia (RecursosQueFaltan)
  // One msbuild at a time, server-wide: two concurrent builds (two agents,
  // or a build racing delphi_test's compile) share DCU/output dirs and the
  // .deployproj, and silently corrupt each other (hermes, release audit
  // 2026-08-26). A global queue is the safe shape; the wait is reported so
  // a queued caller can tell compiler time from queue time.
  var SdkUsado := '';         // el SDK con el que se compilo (si hubo)
  var SdkNota := '';          // por que ese y no otro
  var SdkAviso := '';         // sysroot con dos distros dentro
  var ReintentosBloqueo := 0; // builds repetidos por un .exe en uso (F2039)
  var EnlacesDev := 0;        // nombres -dev completados en el sysroot
  var EnlacesNota := '';      // lo hecho, y lo que no se pudo
  var ResVersion := '';       // el .res de version (ResDeVersion)...
  var ResVacioAntes := False; // ...y si ya estaba sin recursos
  // donde deja msbuild lo que clasifica, abajo
  var LogsDelBuild := NuevaCarpetaEnCasa(BUILD_LOGS_SUB);
  var LogDeErrores := TPath.Combine(LogsDelBuild, 'errors.log');
  var LogDeAvisos := TPath.Combine(LogsDelBuild, 'warnings.log');
  // y lo que dcc dijo y msbuild no supo clasificar (MensajesSinClasificar)
  var LogDeMensajes := TPath.Combine(LogsDelBuild, 'messages.log');
  // y, con out=, el log ENTERO para el agente (B de la 1.29.3)
  var LogDelOut := TPath.Combine(LogsDelBuild, 'build.log');
  var TextoDelOut := '';
  // el out= lleva la CONSOLA cuando msbuild no dejo su log (S4 del revisor de la
  // 1.29.3: BUILD-078 decia "the whole msbuild log" igual)
  var OutDeLaConsola := False;
  var QueueSW := TStopwatch.StartNew;
  // Una compilacion APARTE trae lo que le queda a su cliente, y su turno lo espera SOLO ese rato: esperaba lo que
  // hiciera falta detras de otros builds - el de otra sesion, de minutos - y luego compilaba con el plazo de antes
  // de esperar; la llamada duraba cola + compilacion, mas de lo que su cliente espera, y un rename se escribia
  // cuando quien lo pidio ya lo daba por perdido (segunda pasada de revisores de la 1.38; medido: 47 s de cola
  // con tres builds delante). Sin turno a tiempo no compila, y quien pregunta lo dice (RENAME-045)
  VaPor(MsgText(SF_VA_EN_COLA));
  if AAparte = '' then
    System.TMonitor.Enter(GBuildLock)
  else if not System.TMonitor.Enter(GBuildLock, Cardinal((if ATimeoutMs > 0 then ATimeoutMs else 0))) then
  begin
    VaPor(''); // ya no espera
    raise Exception.Create(MsgFmt(SF_BUILD_COLA_SIN_PLAZO_FMT, [QueueSW.ElapsedMilliseconds div 1000]));
  end;
  var QueuedMs := QueueSW.ElapsedMilliseconds;
  var VaCompilando := MsgFmt((if TargetsMsBuild.EndsWith('Deploy') then SF_VA_COMPILA_Y_DESPLIEGA_FMT else SF_VA_COMPILA_FMT),
    [TPath.GetFileName(ADprojPath), Cfg, Plat]);
  VaPor(VaCompilando);
  // (...y lo que espero sale de su plazo)
  var PlazoDeMsBuild := ATimeoutMs;
  if AAparte <> '' then
    Dec(PlazoDeMsBuild, Integer(QueuedMs));
  // EscaneoCompileOnly y msbuild, bajo EL cerrojo de escritura (GLock): msbuild
  // compila los MISMOS bytes que se escanearon. Un delphi_edit del .dproj entre
  // el escaneo y msbuild colaba un <Exec> (TOCTOU, revisor 1.18.0). El orden es
  // GBuildLock -> GLock SIEMPRE (EnsureDeployManifest tambien toma GLock): al
  // reves, dos builds se bloquearian. Solo el camino no confiado escanea.
  // (una compilacion APARTE nunca es de confianza: quien solo PREGUNTA al compilador - un rename, tambien en
  // preview - no ejecuta nada del proyecto. Con AllowBuildScripts corrian sus eventos pre y post build, dos veces
  // por rename - segunda pasada de revisores de la 1.38, medido -. Va por la puerta de siempre: los eventos se
  // vacian, y lo que ejecutaria de verdad se niega y el rename lo dice, RENAME-045)
  var Confiado := AllowBuildScripts and (AAparte = '');
  if not Confiado then
    EnterFileEdit;
  try
  if PlazoDeMsBuild <= 0 then
    raise Exception.Create(MsgFmt(SF_BUILD_COLA_SIN_PLAZO_FMT, [QueuedMs div 1000]));
  // el temporal, bajo el cerrojo y por la puerta de escribir sobre su ruta
  // REAL: la carpeta de salida se aprobo antes de entrar
  // (el de una compilacion aparte cuelga de su carpeta de la casa, arriba: no es del agente ni lo juzga la jaula)
  var TemporalDenegado := (if AAparte <> '' then '' else EscrituraDenegada(TemporalDelBuild));
  if TemporalDenegado <> '' then
    raise Exception.Create(MsgFmt(SR_BUILD_OUTPUT_DENIED_FMT, ['DCC_DcuOutput', TemporalDelBuild, TemporalDenegado]));
  // ...y las SALIDAS, otra vez y bajo el cerrojo, sobre los bytes que compilara
  // msbuild: la puerta de arriba (SalidaDenegada) corrio antes de esperar el turno, y
  // un set-property de otra llamada en ese rato llevaba una DCC_*Output a una carpeta
  // de solo lectura o de la biblioteca, que aqui solo se miraba como LECTURA
  // (revisor de build de la 1.35)
  var SuplidasBajoElCerrojo: TArray<TBuildOutputDir> := Suplidas;
  var SalidaBajoElCerrojo := '';
  if AAparte = '' then
    SalidaBajoElCerrojo := SalidaDenegada(ADprojPath, Plat, Cfg, SuplidasBajoElCerrojo);
  if SalidaBajoElCerrojo <> '' then
    raise Exception.Create(SalidaBajoElCerrojo);
  // ...y lo que el build suple es lo de AHORA: msbuild salia con las de antes de esperar, y una
  // salida que en ese rato dejo de estar declarada no le llegaba (los .dcu junto a cada fuente;
  // S2 de la revision 3 de la 1.35)
  Suplidas := SuplidasBajoElCerrojo;
  CrearCarpeta(TemporalDelBuild);
  EventosSaltados := EscaneoCompileOnly(ADprojPath, Plat, Cfg, Info, TemporalDelBuild, Confiado, EventosAvisados,
    False, AAparte);
  // Un Windows REMOTO (perfil PAServer de Windows) despliega como un Linux:
  // sin manifiesto, msbuild "desplegaba" cero ficheros y decia exito. La
  // plataforma local solo lo es cuando no hay perfil (medido 2026-09-22 con
  // el primer deploy Win64 a windows-local: carpeta vacia en el destino).
  if Target.Contains('Deploy') and ((Perfil <> '') or not IsLocalPlatform(Plat)) then
  begin
    ManifestFilled := TFile.Exists(ManifiestoDe(TPath.GetFullPath(ADprojPath)));
    EnsureDeployManifest(TPath.GetFullPath(ADprojPath), Plat, Info.RootDir,
      ManifestNew, Cfg, @RecursosAnadidos); // la config del build (A35)
    ManifestFilled := ManifestFilled and ManifestNew;
    // otra pasada, con el manifiesto ya importado y completado: uno escrito a
    // mano antes del primer Deploy no estaba en la cadena del escaneo (V217).
    // El escaneo ENTERO, no solo lo que el build lee: EnsureDeployManifest acaba
    // de poner su Import, y un .deployproj con un <Target> propio (InitialTargets)
    // corria con la cuenta del servicio, sin contenedor (medido el 17-dic-2026 en
    // produccion con una sonda inerte; revisor de build de la 1.35)
    if not Confiado then
    begin
      var EventosDelManifiesto: Boolean;
      if EscaneoCompileOnly(ADprojPath, Plat, Cfg, Info, TemporalDelBuild, Confiado, EventosDelManifiesto, True) then
        EventosSaltados := True;
      EventosAvisados := EventosAvisados or EventosDelManifiesto;
    end;
  end;
  // /p:DeviceId= reaches the deployment targets, but measured they only
  // auto-install on iOS (_InstallIpa); an Android install is delphi_adb's
  // job with the built .apk. The param stays for the iOS day.
  var DeviceArg := '';
  if ADeviceId.Trim <> '' then
    DeviceArg := ' /p:DeviceId=' + ComillasSinEscape(ADeviceId.Trim); // la puerta ya lo juzgo (BadDeviceName)

  // Remote platforms (Linux64...) link against a locally provisioned
  // SDK/sysroot, y desde 2026-09-20 puede haber VARIOS: un SDK = una carpeta,
  // como los de Android. Quien manda, por este orden: lo que pida la llamada
  // (sdk=), lo que declare el PROYECTO (PlatformSDK, que es lo que lee
  // CodeGear.Profiles.Targets), y si no, el unico que haya - o el
  // <Plataforma>.sdk historico, para no romper lo que ya compilaba. Con
  // varios y sin pistas NO se elige a ciegas: se dice y se para.
  // sdk= en una plataforma que se compila AQUI no significa nada: set-sdk ya lo
  // dice (CFG-108) y aqui se ignoraba en silencio (sexta revision)
  if IsLocalPlatform(Plat) and (ASdk.Trim <> '') then
    raise Exception.Create(MsgFmt(SR_CONFIG_SDK_LOCAL_FMT, [Plat]));
  // El PlatformSDK que declara el PROYECTO, tambien en una plataforma de aqui: va a un
  // <Import> de CodeGear.Profiles.Targets ($(APPDATA)\...\$(PlatformSDK)), en TODO
  // build, y llegaba sin elegir: un ..\..\ salia de alli a un fichero del agente, que
  // msbuild importaba (revisor de build de la 1.35). Uno de la lista del IDE para esa
  // plataforma, por EL elector, como el sdk= de la llamada (con sdk=, ese manda: va
  // como /p:PlatformSDK y lo declarado no llega)
  // ...y desde aqui SU NOMBRE en esa lista, el que eligio el elector: es el que va a la linea de
  // msbuild, nunca el texto del proyecto (el agente solo elige; 4S6 de la ronda 4 de la 1.35)
  var SdkDeclarado := '';
  if (ASdk.Trim = '') and ProyectoDeclaraSdk(TPath.GetFullPath(ADprojPath), Plat, Cfg, SdkDeclarado) then
  begin
    var DelIde := SdkDelIde(Info.Version, Plat, SdkDeclarado);
    if DelIde = '' then
      raise Exception.Create(MsgFmt(SR_BUILD_SDK_NOEXISTE_FMT,
        [NombreDeSdk(SdkDeclarado), string.Join(', ', SdksDePlataforma(Info.Version, Plat))]));
    SdkDeclarado := DelIde;
  end;
  var SdkArg := '';
  if not IsLocalPlatform(Plat) then
  begin
    var Pedido := ASdk.Trim;
    if Pedido <> '' then
    begin
      // No basta con que exista un fichero con ese nombre: uno de la lista de
      // la plataforma, con SU nombre - EL elector, el de set-sdk (2an, V203)
      var Elegido := SdkDelIde(Info.Version, Plat, Pedido);
      if Elegido = '' then
        raise Exception.Create(MsgFmt(SR_BUILD_SDK_NOEXISTE_FMT,
          [NombreDeSdk(Pedido), string.Join(', ', SdksDePlataforma(Info.Version, Plat))]));
      Pedido := Elegido;
      SdkArg := ' /p:PlatformSDK=' + ComillasSinEscape(Pedido);
      SdkUsado := Pedido;
    end
    else if SdkDeclarado <> '' then
    begin
      // el proyecto lo dice: no se le pisa, y se cuenta cual es (el de la lista, ya elegido arriba)
      SdkUsado := SdkDeclarado;
      SdkNota := MsgFmt(SN_BUILD_SDK_PROYECTO_FMT, [SdkUsado]);
    end
    else
    begin
      var Cand := SdksDePlataforma(Info.Version, Plat);
      // El default del SDK Manager es la eleccion del operador EN EL IDE:
      // manda sobre el nombre historico y sobre cualquier adivinanza, y es lo
      // que evita negarse a compilar en una maquina que ya tenia respuesta a
      // esta pregunta (medido: al retirar el Linux64.sdk viejo, media bateria
      // se quedo sin poder compilar).
      // (EL elector, el que ensena view: SdkQueTomaElBuild)
      var EsElDelIde: Boolean;
      SdkUsado := SdkQueTomaElBuild(Info.Version, Plat, EsElDelIde);
      if EsElDelIde then
      begin
        if Length(Cand) > 1 then
          SdkNota := MsgFmt(SN_BUILD_SDK_DEFAULT_FMT,
            [SdkUsado, string.Join(', ', Cand)]);
      end
      else if (SdkUsado = '') and (Length(Cand) > 1) then
        raise Exception.Create(MsgFmt(SR_BUILD_SDK_VARIOS_FMT,
          [Plat, string.Join(', ', Cand)]));
      if SdkUsado <> '' then
      begin
        SdkArg := ' /p:PlatformSDK=' + ComillasSinEscape(SdkUsado);
        // Solo si nadie ha explicado ya POR QUE es ese: la rama del default
        // del IDE deja su propia nota, y pisarla convertia "lo eligio tu SDK
        // Manager" en un "hay varios, mira a ver" que no decia nada.
        if (SdkNota = '') and (Length(Cand) > 1) then
          SdkNota := MsgFmt(SN_BUILD_SDK_ELEGIDO_FMT,
            [SdkUsado, string.Join(', ', Cand)]);
      end;
    end;
    // Compilar contra un sysroot con dos distros dentro no es un error del
    // compilador y no se ve en ningun sitio: se dice aqui.
    if SdkUsado <> '' then
    begin
      var Mezcla := SysrootMezcladoDeSdk(Info.Version, SdkUsado);
      if Mezcla <> '' then
        SdkAviso := MsgFmt(SN_BUILD_SDK_MEZCLA_FMT, [SdkUsado, Mezcla]);
    end;
  end;
  // PlatformSDK, SIEMPRE como propiedad global (/p:): una global no la pisa ninguna definicion
  // del proyecto, y el <Import> de CodeGear.Profiles.Targets ($(APPDATA)\...\$(PlatformSDK), en
  // TODO build) solo ve la nuestra. Medido (S1 de la revision 3 de la 1.35): un PlatformSDK en un
  // grupo con Condition="Exists(...)" - que el lector del servidor no sabe evaluar y daba por no
  // declarado - o un DefaultPlatformSDK con ImportEnvOptions=false (CodeGear.Profiles.Targets lo
  // copia a PlatformSDK) hacian que msbuild importara un fichero del agente y corriera sus targets
  // con la cuenta del servicio. En una plataforma de aqui: el que declara el proyecto (juzgado
  // arriba) o el que el IDE tiene por defecto para ella, o ninguno ("": el import no se hace); en
  // una remota, el elegido arriba
  if SdkArg = '' then
  begin
    var SdkGlobal := SdkUsado;
    if IsLocalPlatform(Plat) then
    begin
      SdkGlobal := SdkDeclarado;
      if SdkGlobal = '' then
      begin
        var PorDefectoAqui := SdkPorDefectoDelIde(Info.Version, Plat);
        if (PorDefectoAqui <> '') and TFile.Exists(RutaDeSdk(Info.Version, PorDefectoAqui)) then
          SdkGlobal := PorDefectoAqui;
      end;
    end;
    SdkArg := ' /p:PlatformSDK=' + ComillasSinEscape(SdkGlobal);
  end;

  // Las salidas que el proyecto no declara, suplidas por el build como
  // propiedad global de msbuild (BuildOutputDefault, ya juzgadas por
  // SalidaDenegada): msbuild la usa como si el .dproj la trajera y el .dproj
  // no se toca. Lo declarado nunca se pisa: solo va lo que falta. Sin barra
  // final (dcc no la quiere). Con comillas SIEMPRE, como los otros /p: (V115):
  // EnComillas no las pone sin un blanco, y msbuild parte por ',' y ';' una
  // carpeta que los lleve (revisor del paisaje de la 1.26)
  var SalidaArg := '';
  // (cada una, su nombre y su valor ya entre comillas: UN compositor de /p: para todas, abajo)
  var DeLaOrden: TArray<TArray<string>> := nil;
  for var Sup in Suplidas do
    // (la de los recursos de una compilacion aparte, CON su barra: los targets le pegan detras el nombre del .res -
    // $(BRCC_OutputDir)$(MSBuildProjectName).res - y sin ella dcc no lo encuentra, E1026, medido el 25-dic-2026.
    // Doblada: msbuild lee una barra y una comilla como una comilla)
    if (AAparte <> '') and SameText(Sup.Tag, 'BRCC_OutputDir') then
      DeLaOrden := DeLaOrden + [[Sup.Tag, '"' + SinBarraFinal(Sup.Dir) + '\\"']]
    else
      DeLaOrden := DeLaOrden + [[Sup.Tag, ComillasSinEscape(SinBarraFinal(Sup.Dir))]]; // EL quitabarras de la casa (Lsp.NetDrives)
  // ...y sus opciones de mas (--lsif), por la propiedad que los targets pasan a dcc tal cual. Una global PISA la del
  // proyecto, que aqui no trae ninguna: una compilacion aparte nunca es de confianza, y la puerta niega un proyecto
  // con opciones libres (las suyas iban delante con build scripts permitidos: un texto libre del proyecto en la
  // linea de una compilacion que no deja nada en sus salidas)
  if AAparte <> '' then
  begin
    var Mas := AMasOpciones.Trim;
    // (la carpeta de .dcp de un paquete, al final de su search path: su comilla, %22, que msbuild desescapa)
    var Dcp := DcpDeclaradaParaAparte(ADprojPath, Plat, Cfg);
    if Dcp <> '' then
      Mas := (Mas + ' ' + OpcionDeDccConCarpeta('-U', Dcp)).Trim;
    if Mas <> '' then
      DeLaOrden := DeLaOrden + [[PROPIEDAD_DE_OPCIONES_DE_MAS, ComillasSinEscape(Mas)]];
  end;
  for var Par in DeLaOrden do
    SalidaArg := SalidaArg + Format(' /p:%s=%s', [Par[0], Par[1]]);
  // Security audit trail: a build can run arbitrary pre/post-build steps
  // declared in the .dproj, so record every one - and what the build supplies.
  TLogger.Warning(MsgFmt(SL_BUILD_DELPHI_BUILD_TARGET_FMT,
    [TPath.GetFullPath(ADprojPath), Plat, Cfg, TargetsMsBuild, SdkArg, SalidaArg]));

  // Los MISMOS flags que BuildWithParams.bat, que es el contrato de la casa
  // para builds con agentes: quiet = solo errores y el resumen (unas pocas
  // lineas), normal = warnings e hitos, verbose = todo. Un bat por proyecto
  // existia sobre todo por esto; teniendolo aqui, un proyecto solo necesita
  // el suyo para SU ritual (numero de build, EurekaLog, firma, datos).
  // Vacio = normal, que es como se comportaba antes de tener el parametro:
  // los otros motores que llaman aqui no cambian de comportamiento.
  var Verb := '/v:minimal /nologo';
  // Un PAQUETE con un W1033 ("unit de otro paquete compilada dentro de este") se
  // dice tambien en quiet, aparte de warnings[]: salia en verde con la VCL entera
  // dentro (medido 2026-09-23: 25 W1033, BPL de 4,6 MB en vez de 13 KB). Lo lee el
  // log de avisos, que no depende de esto
  // un paquete por la cabecera de su fuente, como lo compila dcc (EsFuenteDePaquete),
  // no por el AppType que escribe el IDE (F1-3 de la 1.29)
  EsPaquete := False;
  try
    var EncDpk: string;
    // (la de ESTE build: C4 de la 1.35)
    EsPaquete := EsFuenteDePaquete(PatchLoadText(FuentePrincipalDelBuild(TPath.GetFullPath(ADprojPath), Plat, Cfg),
      EncDpk));
  except
    // sin su fuente no se juzga: la nota de W1033 no sale
  end;
  if SameText(AVerbosity, 'quiet') then
    Verb := '/v:quiet /clp:ErrorsOnly;Summary;NoItemAndPropertyList /nologo'
  else if SameText(AVerbosity, 'verbose') then
    Verb := '/v:detailed';
  // Que es error y que es aviso lo dice msbuild, en un fichero para cada cosa y
  // con cualquier verbosidad. Se buscaba en su consola por subcadenas: un aviso
  // que decia ": error" o una carpeta "Mi error Ejemplo" iban a errors[] con
  // success=true (V13, medido el 1-nov-2026). En la casa del servidor: es trabajo
  // nuestro, no algo que nombre el agente
  CrearCarpeta(LogsDelBuild);
  var LogsArg := ' ' + EnComillas('/flp1:errorsonly;encoding=UTF-8;logfile=' + LogDeErrores) +
    ' ' + EnComillas('/flp2:warningsonly;encoding=UTF-8;logfile=' + LogDeAvisos) +
    // un mensaje de dcc que msbuild no clasifico (dcc le corto el principio) no
    // esta en ninguno de los dos: solo en un log que guarde los mensajes, y
    // minimal lo guarda con cualquier verbosidad de la consola (medido el
    // 13-nov-2026 con /v:quiet; C3 de la 1.29.2)
    ' ' + EnComillas('/flp3:verbosity=minimal;encoding=UTF-8;logfile=' + LogDeMensajes);
  // out=: un cuarto log de fichero, con SU verbosidad - normal, la de msbuild por
  // defecto, y detailed con verbose -, no la de la consola: 5 de los 10 out que
  // pidio Hermes iban con verbosity=quiet (la respuesta corta, el log entero en
  // un fichero, como hace con remote-run), y quiet no escribe nada en un build
  // limpio (medido: un fichero vacio)
  if AOut.Trim <> '' then
    LogsArg := LogsArg + ' ' + EnComillas('/flp4:verbosity=' +
      IfThen(SameText(AVerbosity, 'verbose'), 'detailed', 'normal') + ';encoding=UTF-8;logfile=' + LogDelOut);
  // Propiedades globales de msbuild ganan a las del .dproj: vaciar los
  // eventos aqui es no ejecutarlos, sin tocar el proyecto.
  var EventArg := '';
  if EventosSaltados then
    for var E in EventosDeBuild do
      EventArg := EventArg + ' /p:' + E + '=';
  // Config entre comillas: su nombre puede llevar un espacio ("Release Plus")
  // y msbuild lo partia en dos argumentos (MSB1008); las comillas no las
  // puede traer, NombreDeConfigNoValido ya lo ha dicho (ConfigDelBuild). Por
  // EL compositor de un /p:, como Profile, PlatformSDK y DeviceId (iba a mano:
  // B11 del revisor del paisaje de la 1.29)
  // msbuild.exe por su ruta y sin shell (2an, arriba): un metacaracter en un
  // valor es solo un caracter, y los jueces de cada valor siguen como segunda
  // barrera (David, 11-oct)
  var Orden := Format('%s %s /t:%s /p:Config=%s /p:Platform=%s%s%s%s%s%s %s%s',
    [ComillasSinEscape(MsBuildExe), EnComillas(TPath.GetFullPath(ADprojPath)), TargetsMsBuild, ComillasSinEscape(Cfg),
     Plat, SdkArg, ProfileArg, DeviceArg, EventArg, SalidaArg, Verb, LogsArg]);
  // la carpeta del proyecto como cwd: sin ella, msbuild hereda la del proceso
  // (el servicio: la casa del servidor) y lo que una tarea escribe RELATIVO -el
  // .vrc/.res de la info de version- cae FUERA de la jaula (2ak de la 1.18.2,
  // medido: Incl.res/Incl.vrc en la raiz del repo). La carpeta del .dproj ya
  // esta en las raices y la aprobo la puerta de salida. msbuild no se busca en
  // ella: va por su ruta (con cmd, un msbuild.bat de ahi ganaba). Lo que SUS
  // hijos busquen ahi lo cierran SacaLaCarpetaActualDeLasDll y la parte 3 de
  // EscaneoCompileOnly (V218)
  var Cwd := CarpetaDelDproj(ADprojPath);
  // el .res de version de antes: si este build lo deja sin recursos, se dice
  // (resNote, abajo)
  ResVersion := ResDeVersion(ADprojPath, Plat, Cfg);
  ResVacioAntes := ResSinRecursos(ResVersion);
  Output := RunCapturedIn(Orden, Cwd, PlazoDeMsBuild, ExitCode, EntornoMsBuild);
  // F2039 = el .exe que este build va a escribir esta ABIERTO, casi siempre
  // porque delphi_test lo esta ejecutando ahora mismo: el
  // cerrojo serializa msbuild contra msbuild, pero se suelta antes de que el
  // programa corra (medido 2026-09-20: build + run del mismo proyecto = build
  // rojo). Casi todas esas ejecuciones son cortas, asi que se reintenta unos
  // segundos antes de dar el diagnostico - encolar el build detras de una
  // ejecucion de cinco minutos seria peor.
  // La espera CRECE (1, 2, 4, 8 s): una ejecucion corta se despeja en el
  // primer reintento y una de varios segundos entra en el ultimo, sin
  // machacar a msbuild ni quedarse esperando para siempre. Medido 2026-09-20:
  // con esperas fijas de 1,5 s un programa de 8 s agotaba los reintentos.
  var EsperaBloqueo := 1000;
  while (ExitCode <> 0) and (ReintentosBloqueo < REINTENTOS_DEL_BLOQUEO) and
        LogDiceCodigo([LogDeErrores, LogDeMensajes], 'F2039') do
  begin
    Inc(ReintentosBloqueo);
    VaPor(MsgFmt(SF_VA_REINTENTA_FMT, [ReintentosBloqueo, REINTENTOS_DEL_BLOQUEO]));
    Sleep(EsperaBloqueo);
    EsperaBloqueo := EsperaBloqueo * 2;
    Output := RunCapturedIn(Orden, Cwd, PlazoDeMsBuild, ExitCode, EntornoMsBuild);
  end;
  // "cannot find -lX" (o el "unable to find library -lX" de lld: LibreriasQueNoEncuentra)
  // con un sysroot nuestro: el nombre -dev que falta se
  // completa en el SDK (ver CompletaEnlacesDev) y el build se repite UNA vez.
  // Medido 2026-09-21: una app FMX real dejo de enlazar en zorin18 y fedora44 por
  // un libz.so que ninguno de los dos traia; con la copia enlaza en ambos.
  var ErroresDelLog := string.Join(#10, LineasDelLogDeMsBuild(LogDeErrores));
  if (ExitCode <> 0) and (SdkUsado <> '') and (Length(LibreriasQueNoEncuentra(ErroresDelLog)) > 0) then
  begin
    EnlacesDev := CompletaEnlacesDev(Info.Version, SdkUsado, ErroresDelLog, EnlacesNota);
    if EnlacesDev > 0 then
      Output := RunCapturedIn(Orden, Cwd, PlazoDeMsBuild, ExitCode, EntornoMsBuild);
  end;
  finally
    // el temporal de este build se va con el, bajo el mismo cerrojo (BorraArbol
    // reconoce su nombre: EsCarpetaDescarga); limpiar no tumba la respuesta
    try
      if TDirectory.Exists(TemporalDelBuild) then
        BorraArbol(TemporalDelBuild);
    except
    end;
    if not Confiado then
      LeaveFileEdit;
    System.TMonitor.Exit(GBuildLock);
    VaPor(''); // lo que siga es de quien llamo: las pruebas, los usos de un rename
  end;

  Errors := TJSONArray.Create;
  Warnings := TJSONArray.Create;
  Hints := TJSONArray.Create;
  HintsTotal := 0;
  AvisosFuera := 0;
  HintsFuera := 0;
  // Lo mismo que entra en errors[]/warnings[], apuntado aparte para que la
  // cola no lo repita.
  YaDicho := TStringList.Create;
  YaDicho.Sorted := True;
  YaDicho.Duplicates := dupIgnore;
  Lines := LineasDelTexto(Output);
  for var K := 0 to High(Lines) do
    Lines[K] := SinRutaDelProyecto(Lines[K]);
  // Primero lo que dcc dijo y msbuild no clasifico: la CAUSA. El F2063 del .dpr o
  // el MSB6006 que le siguen son su consecuencia, y sin ella no dicen por que
  // (C3 de la 1.29.2: un E2065 en una ruta honda salia como un F2063 solo, un
  // F2613 como un MSB6006 solo). Cuantos se ensenan, para la nota (BUILD-074)
  var SinClasificar := MensajesSinClasificar(LogDeMensajes, [LogDeErrores, LogDeAvisos]);
  var Cortados := 0;
  for Line in SinClasificar do
    if CharInSet(CodigoDelCompilador(Line)[1], ['E', 'F']) then
    begin
      Errors.Add(Line);
      YaDicho.Add(Line);
      Inc(Cortados);
    end;
  for Line in LineasDelLogDeMsBuild(LogDeErrores) do
  begin
    Errors.Add(Line);
    YaDicho.Add(Line);
  end;
  var AvisosDelLog := LineasDelLogDeMsBuild(LogDeAvisos);
  // ...y los avisos y las pistas que tampoco clasifico van con los suyos: al
  // reparto de warnings/hints y al lector de W1033 (en quiet no se piden)
  for Line in SinClasificar do
    if CharInSet(CodigoDelCompilador(Line)[1], ['W', 'H']) then
    begin
      AvisosDelLog := AvisosDelLog + [Line];
      if not SameText(AVerbosity, 'quiet') then
        Inc(Cortados);
    end;
  var BloqueoDelLog := LogDiceCodigo([LogDeErrores, LogDeMensajes], 'F2039');
  for Line in AvisosDelLog do
  begin
    YaDicho.Add(Line);
    // files=: los de otros ficheros se cuentan y no van, ni a la cola (YaDicho);
    // ANTES del tope, que se cuenta sobre los que quedan
    if (Length(AFicheros) > 0) and not MensajeDeFicheros(Line, AFicheros) then
    begin
      if EsHintDelCompilador(Line) then
        Inc(HintsFuera)
      else
        Inc(AvisosFuera);
      Continue;
    end;
    // los hints con su tope y su cuenta, y fuera de la cola aunque no quepan: son
    // lo que mas se repite de un build y los paga el contexto del agente (David,
    // 15-oct-2026)
    if EsHintDelCompilador(Line) then
    begin
      Inc(HintsTotal);
      if Hints.Count < TOPE_HINTS then
        Hints.Add(Line);
    end
    else
      Warnings.Add(Line);
  end;
  // el log del out=, antes de que se vaya con su carpeta: el del ultimo intento
  // (cada build lo reescribe); sin el, lo que dijo la consola
  if AOut.Trim <> '' then
  begin
    TextoDelOut := Output;
    OutDeLaConsola := True;
    try
      if TFile.Exists(LogDelOut) then
      begin
        TextoDelOut := LeeTexto(LogDelOut, [ltTemporal]);
        OutDeLaConsola := False;
      end;
    except
      // un log no tumba la respuesta del build (LineasDelLogDeMsBuild)
    end;
  end;
  try
    BorraArbol(LogsDelBuild);
  except
    // limpiar no puede tumbar la respuesta: la purga del arranque se la lleva
  end;

  // La linea del linker de Linux trae unos 2 KB de rutas -L en CADA build.
  // La primera vez es informativa; a partir de la segunda es ruido que se
  // come el contexto del agente (medido el 2026-09-20 usando este servidor
  // como agente). Se queda lo unico que se mira de ella -el --sysroot, que
  // dice con QUE SDK enlazo- y el recuento de las rutas.
  // La cola: las 25 ultimas lineas que dicen algo (120 en verbose), el
  // resumen y los tiempos, por EL recorte de la casa (ColaDeSalida, V80 de
  // la 1.23.1), sobre las lineas ya sin la ruta del .dproj.
  // Con out=, el log entero va a un fichero del agente: la cola es la corta tambien en verbose, y sin sus lineas de
  // miles de caracteres (las rutas de dcc). Un verbose con out= devolvia ademas 36 KB de cola, una linea sola de 23
  // (informe de campo del 26-dic-2026, medido en el registro)
  LineasDeCola := 25;
  if SameText(AVerbosity, 'verbose') and (AOut.Trim = '') then
    LineasDeCola := 120;
  try
    Cola := ColaDeSalida(string.Join(#10, Lines), LineasDeCola,
      function(var ALinea: string): Boolean
      begin
        // Lo que ya va en errors[] o warnings[] NO se repite aqui: la cola
        // los traia OTRA VEZ enteros, y en un proyecto con quince avisos eso
        // son 2-3 KB duplicados en CADA build, pagados por el contexto del
        // agente (visto el 2026-09-20 compilando este mismo repo por el MCP
        // una y otra vez). La cola es el resumen y los tiempos.
        if (ALinea.Trim = '') or (YaDicho.IndexOf(ALinea.Trim) >= 0) then
          Exit(False);
        if ALinea.Contains('Linker command line:') and
           not SameText(AVerbosity, 'verbose') and
           (TRegEx.Matches(ALinea, '(?:^|\s)-L\s*\S+').Count >= 4) then
        begin
          var MSys := TRegEx.Match(ALinea, '--sysroot\s+(\S+)');
          // IfThen evalua los DOS brazos: con un linker sin --sysroot (Android)
          // Groups[1] lanzaba "Index out of bounds (1)" y tumbaba la respuesta
          // entera del build con verbosity=normal (medido 2026-09-23, G.23).
          var Sysroot := '';
          if MSys.Success then
            Sysroot := MSys.Groups[1].Value;
          ALinea := MsgFmt(SF_BUILD_LINKER_RESUMIDA_FMT,
            [ONinguno(Sysroot),
             TRegEx.Matches(ALinea, '(?:^|\s)-L\s*\S+').Count]);
        end;
        if AOut.Trim <> '' then
          ALinea := LineaCitada(ALinea, 300);
        Result := True;
      end).Texto;

    Result := TJSONObject.Create;
    try
    Result.AddPair('success', TJSONBool.Create(ExitCode = 0));
    Result.AddPair('exitCode', TJSONNumber.Create(Integer(ExitCode)));
    // lo que tardo, sin la cola (queuedMs): el mismo nombre que delphi_test y
    // remote-run (Qwen en la regresion de una app real, 1.22.1)
    Result.AddPair('durationMs', TJSONNumber.Create(QueueSW.ElapsedMilliseconds - QueuedMs));
    // con que perfil fue un Deploy y de donde salio (call | project | ide-default, los de
    // delphi_config view), FALLE O NO: solo iba con el exito, y un agente desplego 8 veces
    // sin profile= contra el perfil por defecto del IDE, las 8 fallaron con E0003 y
    // ninguna respuesta decia cual (DP de la 1.29.4)
    if Target.Contains('Deploy') and (Perfil <> '') then
    begin
      Result.AddPair('profile', Perfil);
      Result.AddPair('profileSource', FuenteDelPerfil);
    end;
    if QueuedMs >= 500 then
    begin
      Result.AddPair('queuedMs', TJSONNumber.Create(QueuedMs));
      Result.AddPair('queuedNote', MsgText(SN_BUILD_QUEUED));
    end;
    // Con QUE instalacion se compilo: vital para un agente en una maquina
    // con varias (la del servidor, [Server] DelphiVersion), y nada obvio sin decirlo.
    // Con una sola, ruido en cada build; y el proyecto, el eco de lo que se
    // pidio (revisor de tokens, 4-oct-2026)
    if Length(DiscoverAllRadStudios) > 1 then
    begin
      Result.AddPair('delphiVersion', Info.Version);
      if Info.ProductName <> '' then
        Result.AddPair('delphiName', Info.ProductName);
      if Info.Build <> '' then
        Result.AddPair('delphiBuild', Info.Build);
    end;
    Result.AddPair('platform', Plat);
    // Hasta la 1.15 cada tool tenia su plataforma por defecto (aqui Win32,
    // delphi_test Win64) y una nota (BUILD-036) lo avisaba; ahora las dos
    // toman la del proyecto, como el IDE, y "platform" dice cual fue.
    Result.AddPair('config', Cfg);
    Result.AddPair('target', Target);
    if EventosAvisados then
    begin
      Result.AddPair('buildEventsSkipped', TJSONBool.Create(True));
      Result.AddPair('buildEventsNote', MsgText(SN_BUILD_EVENTS_SKIPPED));
    end;
    // las salidas que el proyecto no declara y este build puso dentro
    // (BuildOutputDefault): cual y donde, para que el agente sepa donde han
    // caido sus .dcu/.bpl/.dcp sin que nadie tocara el .dproj
    if Length(Suplidas) > 0 then
    begin
      var Suplido := TJSONArray.Create;
      for var Sup in Suplidas do
        Suplido.Add(TJSONObject.Create.AddPair('property', Sup.Tag).AddPair('dir', Sup.Dir));
      Result.AddPair('outputSupplied', Suplido);
      Result.AddPair('outputSuppliedNote', MsgText(SN_BUILD_OUTPUT_SUPPLIED));
    end;
    if SdkUsado <> '' then
      Result.AddPair('sdk', SdkUsado);
    if SdkNota <> '' then
      Result.AddPair('sdkNote', SdkNota);
    if SdkAviso <> '' then
      Result.AddPair('sdkWarning', SdkAviso);
    Result.AddPair('errors', Errors);
    if Cortados > 0 then
      Result.AddPair('cutMessagesNote', MsgFmt(SN_BUILD_CUT_MESSAGES_FMT, [Cortados]));
    // En quiet NO va un warnings:[] vacio: se leeria como "no hay warnings" y
    // seria mentira - es que no se han pedido. Y sin nota: lo dice la
    // descripcion de verbosity, una vez (no en cada build). Con files= van con
    // cualquier verbosidad: el log de avisos de msbuild se escribe tambien en
    // quiet, y la pregunta "avisa algo lo que acabo de tocar" es de un quiet
    var SinAvisos := SameText(AVerbosity, 'quiet') and (Length(AFicheros) = 0);
    if SinAvisos then
      Warnings.Free
    else
      Result.AddPair('warnings', Warnings);
    // ...y hints solo si los hay: nada que pagar en el build normal sin ninguno
    if SinAvisos or (Hints.Count = 0) then
      Hints.Free
    else
    begin
      Result.AddPair('hints', Hints);
      // cortados: cuantos, y como se ven todos (un agente contaba 50 de 59 sin
      // saber si los 9 eran justo los suyos; informes de Fable, 27-nov-2026)
      if HintsTotal > Hints.Count then
      begin
        Result.AddPair('hintsTotal', TJSONNumber.Create(HintsTotal));
        Result.AddPair('hintsNote', MsgFmt(SN_BUILD_HINTS_CORTADOS_FMT, [Hints.Count, HintsTotal]));
      end;
    end;
    if Length(AFicheros) > 0 then
      Result.AddPair('filesNote', MsgFmt(SN_BUILD_SOLO_FICHEROS_FMT,
        [string.Join(';', AFicheros), MsgCuenta(SF_CUENTA_WARNINGS, AvisosFuera),
         MsgCuenta(SF_CUENTA_HINTS, HintsFuera)]));
    // W1033 en un paquete: units de OTROS paquetes compiladas dentro del
    // nuestro. El IDE ensena la lista y pregunta si anadir esos paquetes al
    // requires (David, 2026-09-23); aqui va la lista, con el paquete de cada
    // unit leido de los BPL de la instalacion, y el agente decide con
    // delphi_config add-requires.
    if EsPaquete then
    begin
      var Implicitas := TStringList.Create;
      var Sugeridos := TStringList.Create;
      var SinPaquete := TStringList.Create;
      var DelWorkspace := TStringList.Create;
      var DeBpl := TStringList.Create; // solo los leidos de los BPL: la frase los nombra aparte
      try
        Implicitas.Sorted := True; Implicitas.Duplicates := dupIgnore;
        Sugeridos.Sorted := True; Sugeridos.Duplicates := dupIgnore;
        SinPaquete.Sorted := True; SinPaquete.Duplicates := dupIgnore;
        // la frase de BUILD-008 nombraba vcl una vez por cada unit suya (x20;
        // Fable sobre la 1.22.2, B3)
        DeBpl.Sorted := True; DeBpl.Duplicates := dupIgnore;
        // por el CODIGO y el primer '...' (un dcc traducido no dice "implicitly imported")
        // linea a linea, por EL juez del codigo (CitaTrasElCodigo): sobre las
        // lineas unidas, la cita podia saltar a la siguiente (F1-1 de la 1.29)
        for var LineaW in AvisosDelLog do
        begin
          var Implicita := CitaTrasElCodigo(LineaW, 'W1033');
          if Implicita = '' then
            Continue;
          Implicitas.Add(Implicita);
          var Pk := PaqueteDeUnit(Info, Implicita);
          if Pk <> '' then
          begin
            Sugeridos.Add(Pk);
            DeBpl.Add(Pk);
          end
          else
          begin
            // Punto 8 (Hermes 2026-09-23; David 24-sep): la unit puede ser de
            // un .dpk del PROPIO workspace, que no esta en ningun BPL de la
            // instalacion. Se sugiere ese paquete y se dice que hay que
            // compilarlo antes; nada mas. Si dos .dpk la contienen, van los dos.
            var Dpks := WorkspacePackagesWithUnit(
              FuentePrincipalDelBuild(TPath.GetFullPath(ADprojPath), Plat, Cfg), Implicita); // el propio .dpk no cuenta
            if Length(Dpks) = 0 then
              SinPaquete.Add(Implicita)
            else
              for var Dk in Dpks do
              begin
                Sugeridos.Add(TPath.GetFileNameWithoutExtension(Dk));
                DelWorkspace.Add(Implicita + ' -> ' + Dk);
              end;
          end;
        end;
        if Implicitas.Count > 0 then
        begin
          var ArrI := TJSONArray.Create;
          for var S in Implicitas do
            ArrI.Add(S);
          Result.AddPair('implicitImports', ArrI);
          if Sugeridos.Count > 0 then
          begin
            var ArrS := TJSONArray.Create;
            for var S in Sugeridos do
              ArrS.Add(S);
            Result.AddPair('requiresSuggested', ArrS);
          end;
          // La frase de los BPL solo si hay alguno: con la lista vacia decia
          // 'requires=""' (visto el 24-sep con un paquete del workspace).
          Result.AddPair('requiresNote', MsgFmt(SN_BUILD_REQUIRES_FMT,
            [Implicitas.Count,
             IfThen(DeBpl.Count > 0,
               MsgFmt(SN_BUILD_REQUIRES_KNOWN_FMT, [string.Join(', ', DeBpl.ToStringArray),
                 string.Join(';', DeBpl.ToStringArray)]), ''),
             IfThen(SinPaquete.Count > 0,
               MsgFmt(SN_BUILD_REQUIRES_UNKNOWN_FMT, [string.Join(', ', SinPaquete.ToStringArray)]), '')]));
          if DelWorkspace.Count > 0 then
            Result.AddPair('requiresWorkspaceNote', MsgFmt(SN_BUILD_REQUIRES_WORKSPACE_FMT,
              [string.Join('; ', DelWorkspace.ToStringArray)]));
        end;
      finally
        Implicitas.Free;
        Sugeridos.Free;
        SinPaquete.Free;
        DelWorkspace.Free;
        DeBpl.Free;
      end;
    end;
    // ONE error can father a dozen. Measured in the field (2026-08-25): a
    // single E2009 - assigning a plain procedure to a TNotifyEvent - produced
    // seven E2250 "no overloaded version of Synchronize/Queue" in the same
    // file, and the pile made it look like a threading problem. The compiler
    // stops making sense after the first refusal, so name the first one and
    // say the rest may be its shadow.
    // firstError goes out whenever there IS an error - it was documented as
    // unconditional and then vanished on single-error builds, which is exactly
    // when a caller scanning for one key finds nothing. The "the rest may be
    // its shadow" note only makes sense when there IS a rest.
    if Errors.Count > 0 then
    begin
      Result.AddPair('firstError', Errors.Items[0].Value);
      if Errors.Count > 1 then
        Result.AddPair('firstErrorNote', MsgText(SN_BUILD_FIRST_ERROR));
    end;
    // F2039 is almost never a code problem: the binary this build is about to
    // write is OPEN - the previous run still alive, the IDE holding it, a
    // debugger attached. It reads like a compiler error and it is not, so it
    // gets the one sentence that turns it into an action.
    if (ExitCode <> 0) and BloqueoDelLog then
    begin
      Result.AddPair('lockedOutputNote', MsgText(SN_BUILD_LOCKED_OUTPUT));
    end;
    // Un .dproj con otro nombre que su fuente principal: msbuild hace el .res del .dproj y la
    // fuente pide el suyo, E1026, y el error no lleva a la causa (dirigido de la 1.35 con
    // Qwen4 por Hermes: lo diagnostico a mano con un build de control). Solo si fallo
    if ExitCode <> 0 then
    begin
      var Fuente: string;
      if ProyectoConOtroNombreQueSuFuente(ADprojPath, Fuente) then
        Result.AddPair('projectNameNote', MsgFmt(SN_BUILD_PROYECTO_OTRO_NOMBRE_FMT,
          [TPath.GetFileName(ADprojPath), Fuente]));
    end;
    // Un Deploy de Android que falla DENTRO de los targets de RAD Studio con el
    // proyecto en una unidad de red: esa cadena se rompe cuando OTRO Deploy de
    // Android corre a la vez en el mismo recurso (K2, medido el 3-dic-2026;
    // informe de fable del 2-dic: "que el servidor lo diga en vez de un volcado
    // de pila de MSBuild/Java"). Un error del codigo o del proyecto, o el mismo
    // fallo en un disco local, no lleva la nota
    if (ExitCode <> 0) and SameText(Target, 'Deploy') and (SistemaDePlataforma(Plat) = spAndroid) and
       FalloAlAzarDeAndroid(Errors, Info.RootDir) and EsRutaDeRed(TPath.GetFullPath(ADprojPath)) then
      Result.AddPair('networkDriveNote', MsgFmt(SN_BUILD_ANDROID_RED_FMT,
        [CarpetaDelDproj(ADprojPath)]));
    // Se reintento y salio: el agente merece saber que su build tardo mas
    // porque el binario estaba ocupado, no porque compilar sea lento.
    if ReintentosBloqueo > 0 then
    begin
      Result.AddPair('lockedRetries', TJSONNumber.Create(ReintentosBloqueo));
      // ...y "el resultado es bueno" solo si LO ES: un build que fallo tras los reintentos
      // la llevaba (medido al contrastar la auditoria externa de la 1.35)
      if ExitCode = 0 then
        Result.AddPair('lockedRetriesNote', MsgText(SN_BUILD_LOCKED_RETRY));
    end;
    if EnlacesDev > 0 then
      Result.AddPair('sdkLinksCompleted', TJSONNumber.Create(EnlacesDev));
    if EnlacesNota <> '' then
      Result.AddPair('sdkLinkNote', EnlacesNota);
    // Units the compiler could not find: say where their source lives, so
    // the next call is the add-searchpath and not another failed build.
    if ExitCode <> 0 then
    begin
      var Missing := MissingUnitsOf(Errors);
      if Length(Missing) > 0 then
      begin
        var MArr := TJSONArray.Create;
        Result.AddPair('missingUnits', MArr);
        var HayCualificadas := False;
        for var U in Missing do
        begin
          var MObj := TJSONObject.Create;
          MArr.AddElement(MObj);
          MObj.AddPair('unit', U);
          var CArr := TJSONArray.Create;
          MObj.AddPair('sourceFolders', CArr);
          var Cualificadas: TArray<string>;
          for var D in UnitSourceFolders(U, Cualificadas) do
            CArr.Add(D);
          // sin fuente con ESE nombre pero si bajo un ambito (Dialogs ->
          // FMX.Dialogs): lo que falta es cualificarla (BUILD-049)
          if Length(Cualificadas) > 0 then
          begin
            var QArr := TJSONArray.Create;
            MObj.AddPair('qualified', QArr);
            for var Q in Cualificadas do
              QArr.Add(Q);
            HayCualificadas := True;
          end;
        end;
        Result.AddPair('missingUnitsNote', MsgText(SN_BUILD_MISSING_UNITS_NOTE) +
          IfThen(HayCualificadas, MsgText(SN_BUILD_MISSING_UNITS_QUALIFY), '') +
          IfThen(EsPaquete, MsgText(SN_BUILD_MISSING_UNITS_PACKAGE), ''));
      end;
      // Un nombre que dcc no conoce (E2003): la tool que dice su unidad, con
      // el primero que nombra; por el codigo y su cita (CitaTrasElCodigo, como
      // missingUnits), no por la prosa de un dcc traducido (C7 de la 1.29.2)
      for var I := 0 to Errors.Count - 1 do
      begin
        var NoDeclarado := CitaTrasElCodigo(Errors.Items[I].Value, 'E2003');
        if NoDeclarado <> '' then
        begin
          Result.AddPair('undeclaredNote',
            MsgFmt(SN_BUILD_UNDECLARED_FMT, [NoDeclarado, NoDeclarado]));
          Break;
        end;
      end;
    end;
    // En quiet msbuild NI SIQUIERA imprime los warnings, asi que no se puede
    // dar un recuento: no va la clave (nunca un 0 inventado). Lo dice la
    // descripcion de verbosity; la nota BUILD-001 iba en CADA build quiet
    // (revisor de tokens, 4-oct-2026). La cola, solo si dice algo.
    if Cola <> '' then
      Result.AddPair('outputTail', Cola);
    // out=: el log entero de msbuild de este build (el ultimo intento, el que
    // dice esta respuesta), por EL escritor de un contenido, con su puerta en
    // el momento de escribir; lo que no se pueda escribir va en una nota y no
    // tumba el build, que corrio (como remote-run, C8 de test_catalogo)
    // por EL volcado de un texto (ColocaVolcado: como lo diria la respuesta,
    // por su filtro de salida - sin la casa y con srvd: en vez de D:\ -, que
    // este fichero no pasa; el del logcat)
    if AOut.Trim <> '' then
      try
        var LineasDelVolcado := ColocaVolcado(AOut.Trim, TextoDelOut);
        PonElVolcado(Result, AOut.Trim, LineasDelVolcado, TFile.GetSize(AOut.Trim));
        // cada constante por su helper, una a una (C9 de test_catalogo)
        if OutDeLaConsola then
          Result.AddPair('logfileNote', MsgText(SN_BUILD_LOGFILE_CONSOLA))
        else
          Result.AddPair('logfileNote', MsgText(SN_BUILD_LOGFILE));
      except
        on E: Exception do
          Result.AddPair('logfileNote', MsgExcepcion(E.ClassName, E.Message));
      end;
    // A stateless protocol means the agent only knows what each result tells
    // it: say WHERE the artifact landed, or it has to hunt the disk for it
    // (measured in the field: 20 calls chasing a fresh exe that delphi_list
    // kept hidden as build output).
    // un Clean dice que limpio y que no (BUILD-069): el agente lo averiguaba con
    // delphi_list (Qwen, test completo de la 1.27)
    if (ExitCode = 0) and SameText(Target, 'Clean') then
      Result.AddPair('cleanNote', MsgText(SN_BUILD_CLEAN_NOTE));
    if (ExitCode = 0) and not SameText(Target, 'Clean') then
    begin
      var Artifact := ResolveBuildOutput(TPath.GetFullPath(ADprojPath), Plat, Cfg);
      // la nota de siempre (BUILD-002: recogerlo con delphi_package) iba en
      // cada build: lo dice delphi_package; queda la del .apk
      var Note := '';
      // An Android Deploy's real product is the package the packager left -
      // declare THAT, not the .so. Por EL nombrador (Lsp.Dproj.PaqueteDeAndroid):
      // en la carpeta de salida de ESTE build, y .aab en el de tienda. A mano en
      // Plataforma\Config\, tras un set-output declaraba el .apk VIEJO de antes
      // (V117 de la 1.23.1, medido)
      if (SistemaDePlataforma(Plat) = spAndroid) and Target.Contains('Deploy') then
      begin
        var DprojDelBuild := TPath.GetFullPath(ADprojPath);
        var Paquete := '';
        try
          Paquete := PaqueteDeAndroid(LeeTexto(DprojDelBuild, [ltJaula]), TPath.GetDirectoryName(DprojDelBuild),
            TPath.GetFileNameWithoutExtension(DprojDelBuild), Plat, Cfg);
          if Paquete <> '' then
            Paquete := TPath.GetFullPath(TPath.Combine(TPath.GetDirectoryName(DprojDelBuild), Paquete));
        except
          Paquete := ''; // sin leerlo (o con un macro sin resolver), el binario de arriba
        end;
        // ...y se mira por EL helper de "existe y se lee": la carpeta ya paso
        // SalidaDenegada, asi que es la segunda barrera (K2, 7-dic-2026)
        if ExisteYSeLee(Paquete) then
        begin
          Artifact := Paquete;
          if SameText(TPath.GetExtension(Paquete), '.aab') then
            Note := MsgText(SN_BUILD_AAB_NOTE)
          else
            Note := MsgText(SN_BUILD_APK_NOTE);
        end;
      end;
      // un fuente library que el .dproj no compila como biblioteca (A17 de la
      // 1.29): dcc deja un ejecutable con su nombre, medido. Android no: alli
      // todo programa sale como .so, y no esta medido
      if (Artifact <> '') and (Note = '') and (SistemaDePlataforma(Plat) <> spAndroid) then
      begin
        var DprojDeLaLib := TPath.GetFullPath(ADprojPath);
        try
          if LibreriaSinGenDll(LeeTexto(DprojDeLaLib, [ltJaula]), TPath.GetDirectoryName(DprojDeLaLib), Plat, Cfg) then
            Note := MsgFmt(SN_BUILD_LIBRERIA_SIN_GENDLL_FMT, [TPath.GetFileName(Artifact)]);
        except
          // sin leerlo, sin nota: el binario de arriba es la respuesta
        end;
      end;
      if Artifact <> '' then
      begin
        Result.AddPair('output', Artifact);
        try
          Result.AddPair('outputSize', TJSONNumber.Create(TFile.GetSize(Artifact)));
        except
          // size is a courtesy: the path alone is already the answer
        end;
        if Note <> '' then
          Result.AddPair('outputNote', Note);
        // ...y de un paquete su .dcp, con el que compila quien lo requiere: va en su carpeta, no siempre la del .bpl
        // (dos agentes lo buscaron, 26-dic-2026; E10 de la 1.39)
        if EsPaquete then
        begin
          var DirDcp := CarpetaDeSalidaDeclarada(TPath.GetFullPath(ADprojPath), 'DCC_DcpOutput', Plat, Cfg);
          if DirDcp = '' then // sin declararla, la que suplio este build
            for var S in Suplidas do
              if SameText(S.Tag, 'DCC_DcpOutput') then
                DirDcp := S.Dir;
          if DirDcp <> '' then
          begin
            var Dcp := TPath.Combine(DirDcp, TPath.GetFileNameWithoutExtension(FuentePrincipalDelBuild(
              TPath.GetFullPath(ADprojPath), Plat, Cfg)) + '.dcp');
            if ExisteYSeLee(Dcp) then
              Result.AddPair('dcp', Dcp);
          end;
        end;
      end;
      // Un Build (o Make) de una plataforma que corre por PAServer deja el
      // programa AQUI; remote-run ejecuta lo DESPLEGADO. opencode, 17-nov
      // (D10 de la 1.29.3): build Linux64 sin Deploy, remote-run, y corrio el
      // binario del 7-nov sin que nada lo dijera. Los jueces, los de siempre:
      // SistemaDelPAServer (el de las puertas del perfil de arriba) y
      // IsLocalPlatform (Windows: tambien despliega por PAServer, pero se
      // compila y se ejecuta aqui; lo cazo el control E5 de su bateria)
      // ...y solo donde remote-run puede correr (HayEmpaquetadoPara, el juez de
      // RUN-037): tras un build de macOS o iOS sugeria un paso que se niega
      // (revisor del paisaje de la 1.29.3)
      if not SinPAServer and not IsLocalPlatform(Plat) and not Target.Contains('Deploy') and
         HayEmpaquetadoPara(Plat) then
        Result.AddPair('runNote', MsgFmt(SN_BUILD_SIN_DESPLEGAR_FMT, [Plat]));
      // Same statelessness rule for a remote deploy: say where the files
      // landed ON THE TARGET, or the agent has to guess PAServer's layout.
      if (Perfil <> '') and Target.Contains('Deploy') then
      begin
        var Shipped := TRegEx.Matches(Output, 'Deploying\s+"([^"]+)"', [roIgnoreCase]).Count +
          TRegEx.Matches(Output, 'Copying\s+"?([^"\r\n]+?)"?\s+to\s+remote', [roIgnoreCase]).Count;
        // Lo que msbuild imprime de verdad en un Deploy por PAServer (medido
        // 2026-09-23, Windows, verbose): la orden paclient --put="a,b,1,c;..."
        // del target _DeployFiles, un fichero por cada tramo entre ';'.
        for var MP in TRegEx.Matches(Output, '--put="?([^"\r\n]+)', [roIgnoreCase]) do
          Shipped := Shipped + Length(MP.Groups[1].Value.Split([';']));
        Result.AddPair('deployNote', MsgFmt(SN_BUILD_DEPLOYED_FMT,
          [Perfil, NombreDeEstaCuenta, Perfil,
           CarpetaDelProyectoEnElDestino(ADprojPath)]));
        // (de donde salio el perfil: arriba, con todo Deploy)
        if Output.Contains('Local file "" not found') then
          Result.AddPair('deployWarning', MsgText(SN_BUILD_DEPLOY_EMPTY_ENTRY));
        // Solo en verbose imprime msbuild las copias (medido 2026-09-23: en
        // normal tampoco): sin ellas no se cuenta, y decir "no se envio nada"
        // era falso. Como contarlas lo dice BUILD-006 ("the count:
        // verbosity=verbose"); BUILD-011 lo repetia (fila 15, 1.29.4)
        if Shipped > 0 then
          Result.AddPair('deployedFiles', TJSONNumber.Create(Shipped));
      end;
      // El .res de version (ResDeVersion), uno para las plataformas que
      // comparten carpeta: un build de otra plataforma lo deja SIN recursos y
      // un Make de Windows no lo rehace mientras el .dproj sea mas viejo, asi
      // que el exe sale sin icono ni version (Hermes, 22-oct-2026; medido el
      // 24-oct: 154.792 -> 32 bytes con Linux64, y el Make de Win64, 155.136
      // bytes menos). Uno de Windows siempre le deja algo: sin recursos, lo
      // dejo otra plataforma
      if ResSinRecursos(ResVersion) then
      begin
        if SistemaDePlataforma(Plat) <> spWindows then
        begin
          if not ResVacioAntes then // el que lo deja asi, una vez
            Result.AddPair('resNote', MsgFmt(SN_BUILD_RES_SIN_RECURSOS_FMT,
              [TPath.GetFileName(ResVersion), Plat]));
        end
        else if SameText(Target, 'Make') then
          Result.AddPair('resNote', MsgFmt(SN_BUILD_RES_SIN_RECURSOS_MAKE_FMT,
            [TPath.GetFileName(ResVersion)]));
      end;
    end;
    // Un Deploy que no pudo reescribir la carpeta del target porque el vigia
    // de un remote-run anterior (<job>.wait.exe) sigue vivo: ese programa
    // sigue corriendo alli. El E0017 crudo de msbuild no lo dice; el nombre
    // del fichero lleva el id del trabajo, asi que se le da la orden de kill.
    // Medido 2026-09-23 contra una maquina de la red con una GUI viva. En lo que
    // msbuild clasifica como error, y en una misma linea (medido 2026-11-01): en
    // la consola, una carpeta que se llamara asi mandaba matar a un trabajo que no
    // existe.
    if (ExitCode <> 0) and Target.Contains('Deploy') then
      for var IErr := 0 to Errors.Count - 1 do
      begin
        // el id del trabajo por el patron de su nombrador (Lsp.Casa.SelloUnico)
        // y el del vigia, por SU nombrador (Lsp.NombresDeTrabajo)
        var MLock := TRegEx.Match(Errors.Items[IErr].Value, '\bE0017\b.*(' + SELLO_UNICO_PATRON + ')' +
          PATRON_DEL_VIGIA_TRAS_EL_ID, [roIgnoreCase]);
        if MLock.Success then
        begin
          Result.AddPair('deployLockedNote', MsgFmt(SN_BUILD_DEPLOY_LOCKED_FMT,
            [MLock.Groups[1].Value, Perfil, ADprojPath, MLock.Groups[1].Value]));
          Break;
        end;
      end;
    // El PAServer del perfil es de otro Delphi (u otra plataforma): la tarea
    // PAClient de msbuild lo dice en crudo; aqui, que hacer.
    if (ExitCode <> 0) and Target.Contains('Deploy') then
    begin
      var Aviso := AvisoDePaclient(Output);
      if Aviso <> '' then
        Result.AddPair('paserverNote', Aviso);
      // ...y si no contesto PAServer (E0003) por un perfil que el agente no nombro, de
      // donde salio y los perfiles de la plataforma: en 4 de los 8 casos la llamada
      // siguiente volvio a ir sin profile= (DP de la 1.29.4)
      if DeDonde <> '' then
        for var IE := 0 to Errors.Count - 1 do
          if TRegEx.IsMatch(Errors.Items[IE].Value, '\bE0003\b') then
          begin
            Result.AddPair('profileNote', MsgFmt(SN_BUILD_DEPLOY_PERFIL_SIN_RESPUESTA_FMT,
              [Perfil, DeDonde, Plat, ONinguno(string.Join(', ', PerfilesDePlataforma(Info.Version, Plat)))]));
            Break;
          end;
    end;
    // The agent should know its project just gained a manifest whether or
    // not this particular msbuild run succeeded.
    if ManifestNew then
      // uno que existia y se completo con el mapa de Android no es uno nuevo (A19)
      if ManifestFilled and (RecursosAnadidos <> '') then
        Result.AddPair('deployManifest', MsgFmt(SN_BUILD_ANDROID_RECURSOS_FMT, [RecursosAnadidos]))
      else if (SistemaDePlataforma(Plat) = spAndroid) and ManifestFilled then
        Result.AddPair('deployManifest', MsgFmt(SN_BUILD_ANDROID_FILLED_FMT, [Plat]))
      else if SistemaDePlataforma(Plat) = spAndroid then
        Result.AddPair('deployManifest', MsgText(SN_BUILD_ANDROID_NEW))
      else if ManifestFilled then
        Result.AddPair('deployManifest', MsgFmt(SN_BUILD_MANIFEST_FILLED_FMT, [Plat]))
      else if SistemaDePlataforma(Plat) = spLinux then
        Result.AddPair('deployManifest', MsgText(SN_BUILD_MANIFEST_NEW_LINUX))
      else
        Result.AddPair('deployManifest', MsgText(SN_BUILD_MANIFEST_NEW));
    // Lo que el proyecto despliega en esta plataforma con OTRA configuracion y
    // esta no lleva: add-deployfile anade a una, como el Deployment Manager, y
    // un Deploy de otra no lo decia (C de la 1.27, medido contra el Zorin). Es
    // de lo que despliega esta configuracion, no de como acabo: va tambien con
    // un Deploy que falla
    if Target.Contains('Deploy') and (Perfil <> '') then
    begin
      var Manifiesto := ManifiestoDe(TPath.GetFullPath(ADprojPath));
      var EnOtras: TArray<string> := [];
      try
        if TFile.Exists(Manifiesto) then
          EnOtras := SoloEnOtrasConfigs(LeeTexto(Manifiesto, [ltJaula]), Plat, Cfg);
      except
        EnOtras := []; // un aviso es una cortesia: sin leerlo, la respuesta es la de siempre
      end;
      if Length(EnOtras) > 0 then
        Result.AddPair('deployNotThisConfig', MsgFmt(SN_BUILD_DEPLOY_OTRAS_CONFIGS_FMT,
          [Plat, Cfg, string.Join(', ', EnOtras), Cfg]));
    end;
    except
      // una excepcion a medio camino dejaba sin liberar lo que se devuelve
      // (el patron del Result de Rename, menor de la ronda 16)
      Result.Free;
      raise;
    end;
  finally
    YaDicho.Free;
  end;
end;

initialization
  GBuildLock := TObject.Create;

finalization
  GBuildLock.Free;

end.
