unit Lsp.RemoteRun;

{ Remote execution THROUGH PAServer - sin nada instalado en el destino.
  paclient.exe no tiene operacion "ejecuta" (medido 2026-08-24: su superficie
  es copiar ficheros, firmar y empaquetar Android), pero un flag del --put
  hace que PAServer ARRANQUE el fichero subido -sin argumentos- y ESPERE a que
  termine: flag 3 un ELF en Linux, flag 5 un PE en Windows (en Linux el 5 es
  "/bin/sh fichero"). Medido el 2026-09-22 en Zorin, Fedora y Windows. De ahi
  el mecanismo, UNO para los dos sistemas:

    servidor: --put  <Proyecto>/run-<id>.job  (flag 0: el trabajo, 3 lineas
              y un ARGUMENTO POR LINEA) y el LANZADOR node\McpRunJob con el
              nombre run-<id> (flag 3) o run-<id>.exe (flag 5): ese put no
              vuelve hasta que el lanzador acaba, y el lanzador espera al
              programa lo que diga el .job
    destino:  PAServer arranca el lanzador; este lee su .job, completa el
              entorno grafico que falte, comprueba que el binario es nativo,
              lo lanza DESATENDIDO con la salida en <Proyecto>/<id>.out y
              deja un vigia que la remata con ___RC=<n>
    servidor: --get  trae ese fichero; sin el centinela, lo sondea hasta verlo
              o agotar plazo

  Hasta el 2026-09-22 en Linux se subia un guion /bin/sh compuesto AQUI (y el
  texto de un agente viajaba por un shell: la inyeccion del 21-sep), y en
  Windows el lanzador: dos escritores, dos lectores, dos ramas. Decision de
  David: una. Sin shell no hay nada que blindar: los argumentos van del .job
  al argv del programa tal cual. Hasta el 19-sep-2026 esto iba por un demonio
  Python en el destino (runner/mcp-runner.py); se retiro al medir que
  PAServer solo hace lo mismo y mejor: sin dependencias en el destino, sin
  matar por plazo lo que no termina (una aplicacion con ventana), con la
  salida PARCIAL legible mientras el proceso vive, y mas rapido.

  Lo que puede ejecutarse no cambia: SOLO el binario que ese proyecto
  desplego, en su carpeta del scratch-dir de PAServer. El .job lo escribe
  este servidor -del agente solo entran argumentos ya filtrados- y no se
  queda en el destino.

  DELPHI_MCP_PACLIENT overrides the paclient.exe path (the test battery
  points it at a stub that copies to a local folder). }

interface

uses
  System.JSON;

const
  { La carpeta y el binario del nodo de escritorio en el target. }
  NODE_PROJECT = 'McpDesktopNode';
  { ...y el nombre de su sello en esa carpeta (el SHA-256 del binario que se
    subio): lo baja la comprobacion y lo sube la subida (V106 de la 1.23.1:
    eran dos literales) }
  NODE_SELLO = 'node.ver';
  { Lo que se le deja a un paclient antes de darlo por colgado; al que arranca el
    lanzador, esto y lo que el lanzador espera al programa }
  PLAZO_DE_PACLIENT = 120000;

{ La clave con la que el nodo reconoce que le llama ESTE servidor. Vive en
  un solo sitio para que los dos proyectos no se desincronicen. }
{$I ..\DesktopNode\NodeKey.inc}
{ Lo que escribe el nodo (CAPTURE=, Could not capture:), en UN sitio. }
{$I ..\DesktopNode\NodeProtocolo.inc}

{ El puerto en que escucha un PAServer si nadie le da otro (paserver -port=N):
  el de add-profile y test-connection sin port, y el de un .profile que no lo
  dice. Era el literal 64211 en cinco sitios de Mcp.Tools.PAServer (revisor del
  paisaje de la 1.27, B8) y en seis textos (B5 de la 1.29): ahora lo lee del
  texto que lo escribe UNA vez, PUERTO_DE_PASERVER de Lsp.Texts. }
function PuertoDePAServer: Integer;

{ El nodo de escritorio EMPAQUETADO con el servidor (node\McpDesktopNode junto
  al exe), eligiendo binario por la plataforma del target ('Win64',
  'Linux64'...): a cada sistema el suyo. '' si la distribucion no lo trae. (La
  forma sin plataforma no la llamaba nadie: E12 de la 1.28.) }
function BundledNodePath(const APlataforma: string): string;

{ Si la distribucion trae lanzador y nodo para el sistema de APlataforma (Linux
  y Windows; sin plataforma, Linux): EL juez de "remote-run puede correr alli".
  Lo preguntan el nombrador de los empaquetados, la negativa RUN-037 y la nota
  de un build que aun no se desplego (BUILD-076). }
function HayEmpaquetadoPara(const APlataforma: string): Boolean;

{ Deja el nodo del target AL DIA sin compilar nada (peticion David
  2026-09-19): compara el sello node.ver del target (SHA-256 del binario)
  con el del nodo empaquetado y, si falta o difiere, sube binario nuevo
  (flag 1 = ejecutable) y sello. Se comprueba UNA vez por perfil y proceso:
  los gestos siguientes no pagan el viaje. AAccion queda en '' (al dia),
  'deployed' o 'updated'. Devuelve '' si bien, o el motivo. }
function EnsureNodeCurrent(const AProfile: string; out AAccion: string): string;
{ ...y que se vuelva a comprobar: el perfil se quito o se dio otra vez (puede ser otra maquina). Sin ello,
  el escritorio de la nueva contestaba que el nodo no existe hasta reiniciar el servidor (E6 de
  cierre-1-37-0). }
procedure OlvidaNodoComprobado(const AProfile: string);

{ La plataforma del perfil (Profile_platform de su .profile): Linux64, Win64...
  '' si el perfil no existe. Con ella la tool de escritorio sabe que nodo y
  que teclas espera el destino. }
function PlataformaDelPerfil(const AProfile: string): string;

{ El nombre del binario ABase para el sistema del destino (EL nombrador; la
  nota larga, en la implementacion). El de NUESTROS binarios (lanzador, nodo). }
function BinarioDelDestino(const ABase, APlataforma: string): string;
{ ...y el del binario del PROYECTO ADprojPath en el destino, por EL suyo
  (Lsp.Dproj.NombreDelBinario: su OutputExt de la plataforma y de la
  configuracion que el proyecto tiene seleccionada, la que despliega un Deploy
  sin config); un .dproj que no se lee, el nombre del proyecto. El exe por
  defecto de remote-run y el juez de exe= (ExeNoDesplegado): ese usaba el de
  arriba, y con OutputExt=bin en Linux64 exe=App pasaba y exe=App.bin no (C1/E1
  del revisor del paisaje de la 1.35; J18 de la 1.28 arreglo solo un lado) }
function BinarioDelProyectoEnElDestino(const ADprojPath, APlataforma: string): string;
{ ANombre dentro de ACarpeta en el destino (Linux/macOS: con '/'), como lo da
  paclient: EL compositor de una ruta remota. Se escribia a mano en nueve sitios
  de remote-run (C14/E6 del revisor del paisaje de la 1.35). }
function RutaEnElDestino(const ACarpeta, ANombre: string): string;
{ La clave EN MEMORIA de un perfil de PAServer (el pliegue de lo que no es una ruta,
  SinMayusculas, sin blancos): la de los trabajos, la del nodo al dia y el cerrojo de
  un escritorio. Estaba a mano cinco veces (E17 del revisor del paisaje de la 1.35). }
function ClaveDePerfilEnMemoria(const AProfile: string): string;

{ EL paclient.exe de ESTE servidor: DELPHI_MCP_PACLIENT si apunta a un
  fichero (la bateria lo apunta a un stub), si no el bin\paclient.exe del
  Delphi del servidor (DiscoverRadStudio) - nunca el de otra instalacion.
  '' si no hay. Lo usan remote-run y la gestion de perfiles de
  delphi_paserver: hasta el 5-oct-2026 esa tenia su gemelo (FindPaClient),
  que no respetaba DELPHI_MCP_PACLIENT. Nunca uno de donde esta sesion
  escribe (ProgramaFueraDelAgente: correria como el servicio). }
function PaClientPath: string;
{ ...y cuando no da ninguno, POR QUE: el que habia esta donde esta sesion
  escribe (RUN-027, con su ruta), o ANoHay, el texto del llamador (revisor del
  paisaje de la 1.27: decia "no hay paclient" del que se nego). }
function PaclientQueFalta(const ANoHay: string): string;
{ Si un valor cabe en una linea del FICHERO DE TRABAJO (ni salto de linea ni
  NUL): el binario y cada argumento. La regla del formato, junto a su escritor
  (TrabajoDeEjecucion); publica para la puerta de delphi_paserver, que la
  tenia a mano para exe= (revisor del paisaje de la 1.27). }
function ArgumentoCabeEnElTrabajo(const AArg: string): Boolean;

{ LA llamada a paclient: "<APaclient>" <AOps> "<AProfile>", con su salida y
  su codigo. Todo lo que habla con un PAServer pasa por aqui (remote-run, el
  nodo, McpRunJob, y test-connection, get-sdk y add-profile de
  delphi_paserver, que la construian a mano hasta la 1.16.0). Si paclient
  dice que el otro lado no es el suyo (otro Delphi, otra plataforma), la
  salida lleva ademas que hacer (Lsp.BuildRunner.AvisoDePaclient). }
function Paclient(const APaclient, AOps, AProfile: string;
  out AOutput: string; ATimeoutMs: Integer = PLAZO_DE_PACLIENT): Integer;

{ LOS compositores de las operaciones de paclient: cada una es UN argumento, con
  sus campos separados por ',' o ';', y los compone uno solo. Estaban a mano en
  once sitios (V222; V217 juzga los campos en su puerta). }
function PaclientGet(const ARemoto, ALocal: string): string;
{ ...y varios de una vez, cada uno a SU carpeta de aqui (pares remoto, local): un
  viaje en vez de varios. Uno que en el destino no esta no es un error de paclient,
  que trae los demas (medido contra el Zorin, 27-dic-2026) }
function PaclientGetVarios(const APares: array of string): string;
function PaclientPut(const ALocal, ACarpetaRemota: string; AFlag: Integer;
  const ANombreRemoto: string): string;
function PaclientRemove(const ARemotos: array of string): string;
{ ...el de add-profile recibe el NUMERO de puerto y lo escribe el: lo que
  tecleo el agente ($1F, 0x1F) no llega a la linea (B8). }
function PaclientPerfilNuevo(const AHost: string; APuerto: Integer; const APassword, APlataforma: string): string;
{ ...y el PLAZO para conectar, en segundos (--timeout=N): estaba a mano en
  cuatro sitios de Mcp.Tools.PAServer (forma 18 de la 1.26). }
function PaclientPlazo(ASegundos: Integer): string;
{ LA sonda: paclient solo con el perfil conecta y se autentica, y nada mas; 0
  si el PAServer contesta y acepta. La hacen test-connection y get-sdk antes
  de bajar nada (estaba escrita dos veces; forma 18 de la 1.26). }
function PaclientConecta(const APaclient, AProfile: string; out AOutput: string): Integer;

{ Runs the program DEPLOYED for ADprojPath on the machine of PAServer profile
  AProfile. The remote path is DERIVED here, never taken from the caller:
  <windows user>-<profile>/<Project>/<Project> - the folder delphi_build
  target=Deploy writes and announces in its deployNote. AExeName, when given,
  picks another file of THAT SAME folder (a helper binary of the deploy) and
  may not contain path separators. Returns the JSON the tool hands back.
  AGuardaSiSigue: True (remote-run, que devuelve el jobId al agente) deja
  en el target la salida de un programa que SIGUE vivo al volver, para
  leer despues lo que escriba con RemoteOutput, y lo apunta entre los suyos
  (TrabajoNuestro, la lista de D32); False (un gesto del nodo, el @kill:
  nadie tiene su id) la borra siempre y no lo apunta. ACola: True (lo que se da
  al AGENTE) recorta la salida con la cola de la casa (PonSalida); False (el
  nodo de delphi_desktop, que lee de ella SU protocolo) la deja entera: con un
  escritorio de muchas ventanas la linea CAPTURE= se caia de la cola (V99 de
  la 1.23.1). ADelServidor: lo corre el servidor para si (el nodo de
  delphi_desktop sin project): la carpeta del nodo es suya (PAS-074 es para
  lo que nombra el agente; con el, la 1.29 en desarrollo dejo sin escritorio
  remoto a un agente, informe del 7-nov). AGuardaEn: el out= del agente, un
  fichero suyo YA juzgado (VolcadoDenegado) donde va ENTERO lo que escribio el
  programa si termino en el plazo (RUN-028; si sigue, RUN-030). ATrae y ATraeEn:
  un fichero que el programa deja en SU carpeta del destino (la captura del nodo)
  y la carpeta de aqui donde se quiere: baja en el MISMO viaje que la salida (Q2
  de la 1.40). Que haya bajado lo mira quien llama: puede no estar, o ser de una
  vez anterior si el programa no lo escribio. }
function RemoteRun(const AProfile, ADprojPath, AExeName: string;
  const AArgv: TArray<string>; ATimeoutMs: Integer;
  AGuardaSiSigue: Boolean = False; ACola: Boolean = True;
  ADelServidor: Boolean = False; const AGuardaEn: string = '';
  const ATrae: string = ''; const ATraeEn: string = ''): TJSONObject;

{ Mata el programa que un remote-run anterior dejo corriendo en el target:
  el trabajo AJobId, de ESE proyecto, en ESE perfil. Viaja como un trabajo
  mas cuyo binario es el verbo @kill; el lanzador lee el <job>.pid que su
  vigia escribio y mata ese proceso, y nada mas. }
function RemoteKill(const AProfile, ADprojPath, AJobId: string): TJSONObject;

{ Lo que el trabajo AJobId de ESE proyecto lleva escrito en el target,
  aunque su remote-run volviera hace rato: vivo, lo que lleve; terminado,
  todo y su codigo de salida, y entonces su salida se BORRA del target
  (leida entera, como el buzon). Es lo que se perdia: lo que un programa
  con ventana escribe despues del plazo -el error al cerrar tras un
  login- solo se veia entrando en la maquina (2026-09-26). AGuardaEn: el
  out= del agente (ya juzgado): lo que lleve escrito, entero, a ese fichero;
  si no se pudo escribir, la salida se queda en el target. }
function RemoteOutput(const AProfile, ADprojPath, AJobId: string;
  const AGuardaEn: string = ''): TJSONObject;

{ EL trozo que dice que trabajos se pueden NOMBRAR en kill y output de ese perfil y
  proyecto (uno acabado y ya leido contesta que no queda nada: la lista no se purga,
  y su texto dice "started", no "alive"): los ultimos que ESTE proceso arranco, del
  mas antiguo al mas nuevo,
  o que no arranco ninguno. Lo llevan todas las negativas de un trabajo: la de
  un id que no es de aqui (RUN-021), la de uno que no tiene la forma (RUN-001)
  y la de kill/output sin job (PAS-002, Mcp.Tools.PAServer); solo los del workspace
  de la llamada (DuenoDeTrabajo) - D32 de la 1.29.3:
  tras compactar, un agente invento un id, lo repitio con kill y antes probo
  command=jobs y command=list buscando esta lista. Solo para una llamada que ya
  paso la puerta de ejecucion remota de ese perfil y proyecto. }
function TrabajosQueValen(const AProfile, ADprojPath: string): string;
{ Los ids de esos trabajos, los ultimos AMax del mas antiguo al mas nuevo: lo que
  lista delphi_paserver command=jobs (B-jobs de la 1.29.4), por el mismo dueno. }
function TrabajosDe(const AProfile, ADprojPath: string; AMax: Integer): TArray<string>;
{ El trabajo VIVO del proyecto ADprojPath en el perfil AProfile, de los que este
  proceso lanzo para el workspace de la llamada (TrabajosDe, los ultimos
  TRABAJOS_QUE_SE_PREGUNTAN): su <job>.pid sigue en la carpeta de los trabajos del
  destino (lo escribe el lanzador al arrancarlo y lo borra al acabar). '' si
  ninguno, sin paclient o si no se pudo preguntar: lo que no se sabe no niega. Lo
  pregunta un Deploy (W16 de la 1.35, informe de campo: sobre un trabajo vivo de
  Linux reescribia la carpeta de la que corre) }
function TrabajoVivoDe(const AProfile, ADprojPath: string): string;

{ EL lector de una linea de la salida del nodo (NodeProtocolo.inc): si ALinea,
  sin sus blancos, empieza por AMarca, True y lo que la sigue en AValor, sin
  blancos. Lo usan quienes leen esa salida: el motivo (NODO_NO_PUDE), el codigo
  de Windows (NODO_CODIGO_WIN), la captura (NODO_CAPTURA) y cada ventana
  (NODO_VENTANA). Cada uno la leia a su manera (V106 de la 1.23.1). }
function LineaDelNodo(const ALinea, AMarca: string; out AValor: string): Boolean;
{ ...y la que ABRE la lista de ventanas ('  <n> visible windows:'): la marca
  va al final, y una ventana cuyo titulo la lleve no lo es. Mcp.Tools.Desktop
  la buscaba con Contains: un titulo con 'visible windows:' dentro reiniciaba
  la lista (V106 de la 1.23.1). }
function EsCabeceraDeVentanas(const ALinea: string): Boolean;

{ La negativa de Windows a CUALQUIER captura con la sesion bloqueada,
  desconectada o sin escritorio, en la salida del nodo: por el CODIGO que el
  nodo dice (NODO_CODIGO_WIN = ERROR_ACCESS_DENIED), no por la frase, que sale
  en el idioma del destino (V85 de la 1.23.1). }
function CapturaDenegada(const ASalida: string): Boolean;

{ Por que una respuesta del nodo de escritorio vino SIN captura, cuando
  toda (menos status) la trae en la misma llamada: sin sesion grafica (lo
  que midio el lanzador: AEntorno es su graphicalEnv), Windows que la
  deniega, o la linea en que el propio nodo lo dice. Nunca la fontaneria:
  decia "el nodo no dijo donde dejo la captura" (David, 26-sep-2026). El
  troceador de argumentos que vivia aqui esta en Lsp.ProcessLaunch
  (TrocearArgs). }
function MotivoSinCaptura(const ASalida, AEntorno: string): string;

{ El MOTIVO solo (lo que dijo el nodo, o lo que midio el lanzador), sin la
  envoltura de "sin captura": para quien lo ensena como pista (status).
  MotivoSinCaptura es ese motivo envuelto; UN lector de la linea del nodo. }
function MotivoDelNodo(const ASalida, AEntorno: string): string;

{ Lo que el agente ve de la salida del nodo (nodeOutput). Nunca el protocolo
  (NODO_CAPTURA es una ruta NUESTRA del destino: un agente la uso de out=; la
  lista de ventanas ya va en "windows") ni el uso de consola del nodo
  (NODO_USO: un agente lo tomo por comandos de la tool). Con AGestoBien -un
  gesto o una captura que salio, sin error- solo lo que el nodo dijo de ESTA
  llamada: la accion y los avisos; el arranque de cada vez (NODO_RUTINA) y las
  lineas sin etiqueta se quedan fuera (~1.300 caracteres en cada tap; los tres
  casos, medidos en Hermes el 16-oct-2026). Sin AGestoBien (status, un fallo)
  va el resto entero: es el diagnostico. '' si no queda nada que decir. }
function SalidaParaElAgente(const ASalida: string; AGestoBien: Boolean): string;

{ Trae AQUI un fichero que el programa desplegado dejo en SU carpeta del
  target. ARelPath es relativo a esa carpeta ('captura.png'), nunca una ruta
  del sistema: igual que la ejecucion remota, esto solo alcanza lo que ESE
  proyecto desplego. Devuelve '' si todo fue bien, y el motivo si no. }
function FetchFromTarget(const AProfile, ADprojPath, ARelPath, ADestDir: string;
  out ALocalFile: string): string;

{ Parte la salida de un trabajo en lo que escribio el programa y su codigo de
  salida. El centinela solo existe cuando el proceso TERMINO: mientras no esta,
  el trabajo sigue en marcha. }
function PartirSalida(const ATexto: string; out ASalida: string;
  out ACodigo: Integer): Boolean;

{ ...y lo mismo en BYTES, para el fichero que pide el agente (out=): lo que
  escribio el programa, sin la primera linea del entorno (McpRunJob.LineaEnv)
  ni, si ATerminado, la ultima del codigo (McpRunJob.LineaRC, que la abre con
  su propio salto). Los bytes del programa no se tocan: ni su codificacion
  ni sus saltos. }
function LoDelPrograma(const ABytes: TArray<Byte>; ATerminado: Boolean): TArray<Byte>;

implementation

uses
  Winapi.Windows, // ERROR_ACCESS_DENIED: la negativa de Windows, por su codigo (V85)
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Diagnostics,
  System.SyncObjs,
  System.RegularExpressions,
  System.Generics.Collections, // GLecturas (D18)
  System.DateUtils,            // SecondsBetween (D18)
  Lsp.Settings,   // PaclientDeEntorno: el paclient que pone la bateria; CurrentWorkspaceName (D18)
  Lsp.Guard,      // CrearCarpeta: crear la carpeta tolerando la carrera
  Lsp.BuildRunner,
  Lsp.Discovery,
  Lsp.Puertas,   // LeeTexto/EscribeTexto: las puertas, con el temporal como lugar
  Lsp.Codificacion, // ekUtf8
  Lsp.Texts,
  Lsp.NetDrives,
  Lsp.Casa,
  Lsp.ProcessLaunch, // TrocearArgs: el argv que remote-run da al programa
  Lsp.Dproj,         // ExtensionDeEjecutable, SistemaDePlataforma: lo que es cada plataforma
  Lsp.Rutas,         // FormaLarga: el proyecto dueno de un trabajo, por su ruta larga
  Lsp.Args,
  Lsp.Listas,        // ColaDeSalida: EL recorte de una salida en la respuesta
  Lsp.NombresDeTrabajo,
  Lsp.Pascal, // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.ShaCache,
  Lsp.Lineas,
  Lsp.JuecesDeArgumentos,
  System.Math;

var
  GNodoLock: TCriticalSection;
  GNodoAlDia: TStringList; // perfiles con nodo comprobado en este proceso
  // los trabajos que ESTE proceso arranco, jobId=perfil<tab>proyecto: kill y
  // output solo tocan uno de aqui, del mismo perfil y proyecto. Valia
  // cualquier id con el alfabeto bueno: el de un proyecto homonimo o el de
  // otra credencial (Fable, revision de la 1.22.2; David: "si, tiene razon
  // Fable")
  GTrabajosLock: TCriticalSection;
  GTrabajos: TStringList;
  // ...y los que este proceso VIO acabar (la linea de su codigo, en run o en output), bajo el
  // mismo cerrojo: un acabado no vuelve a correr, y TrabajoVivoDe no pregunta por el
  GAcabados: TStringList;

const
  POLL_MS = 1500;
  // lo que el lanzador espera al programa como mucho; de ahi al plazo, se sondea.
  // Medido el 27-dic-2026: un paclient callado 95 s vuelve bien; mas, sin medir, y
  // uno que se cortara diria que no pudo mandar un programa que corre
  ESPERA_DEL_LANZADOR_MAX = 90000;
  // la subcarpeta de la casa del servidor de los guiones de remote-run: UNA,
  // estaba a mano en tres sitios (H9 de la revision del paisaje de Fable)
  REMOTERUN_SUB = 'remoterun';
  // ...y bajo ella, el prefijo de la carpeta de cada comprobacion de la version
  // del nodo (CarpetaUnica): lo busca la bateria que mira que no se quede (V42 de
  // la 1.25; estaba a mano aqui y alli, revisor de baterias de la 1.27)
  REMOTERUN_VER_PREFIJO = 'ver-';

{ El paclient que tocaria, sin mirar donde esta: el de DELPHI_MCP_PACLIENT si
  existe, si no el bin\paclient.exe de la instalacion. }
function PaclientCandidato: string;
var
  Info: TRadStudioInfo;
  P: string;
begin
  Result := PaclientDeEntorno;
  if (Result <> '') and TFile.Exists(Result) then
    Exit;
  Result := '';
  Info := DiscoverRadStudio;
  if not Info.Found then
    Exit;
  P := TPath.Combine(BinDelIde(Info.RootDir), 'paclient.exe');
  if TFile.Exists(P) then
    Result := P;
end;

function PaClientPath: string;
begin
  // por su ruta, y nunca donde el agente escribe: su paclient.exe correria
  // como el servicio (ProgramaFueraDelAgente; revisor del paisaje de la 1.27)
  Result := ProgramaFueraDelAgente(PaclientCandidato);
end;

function PaclientQueFalta(const ANoHay: string): string;
begin
  var C := PaclientCandidato;
  if (C <> '') and (ProgramaFueraDelAgente(C) = '') then
    Result := MsgFmt(SR_PACLIENT_DONDE_ESCRIBE_FMT, [C])
  else
    Result := ANoHay;
end;

function Paclient(const APaclient, AOps, AProfile: string;
  out AOutput: string; ATimeoutMs: Integer): Integer;
var
  Exit_: Cardinal;
begin
  AOutput := RunCaptured(ComillasSinEscape(APaclient) + ' ' + AOps + ' ' + ComillasSinEscape(AProfile),
    ATimeoutMs, Exit_);
  Result := Integer(Exit_);
  // el PAServer de otro Delphi, o un perfil de otra plataforma: paclient lo
  // dice en crudo; viaja con su salida, que cada llamador ya ensena
  var Aviso := AvisoDePaclient(AOutput);
  if Aviso <> '' then
    AOutput := AOutput.TrimRight + #10 + Aviso;
end;

function PaclientGet(const ARemoto, ALocal: string): string;
begin
  Result := PaclientGetVarios([ARemoto, ALocal]);
end;

function PaclientGetVarios(const APares: array of string): string;
var
  Todos: TArray<string>;
  I: Integer;
begin
  Todos := nil;
  I := 0;
  while I < High(APares) do
  begin
    Todos := Todos + [APares[I] + ',' + APares[I + 1]];
    Inc(I, 2);
  end;
  Result := ComillasSinEscape('--get=' + string.Join(';', Todos));
end;

function PaclientPut(const ALocal, ACarpetaRemota: string; AFlag: Integer;
  const ANombreRemoto: string): string;
begin
  Result := ComillasSinEscape(Format('--put=%s,%s,%d,%s', [ALocal, ACarpetaRemota, AFlag, ANombreRemoto]));
end;

function PaclientRemove(const ARemotos: array of string): string;
begin
  Result := ComillasSinEscape('--Remove=' + string.Join(';', ARemotos));
end;

function PaclientPerfilNuevo(const AHost: string; APuerto: Integer; const APassword, APlataforma: string): string;
begin
  Result := '--local ' + ComillasSinEscape('--host=' + AHost) + ' --port=' + IntToStr(APuerto) + ' ' +
    ComillasSinEscape('--password=' + APassword) + ' ' + ComillasSinEscape('--platform=' + APlataforma);
end;

function PaclientPlazo(ASegundos: Integer): string;
begin
  Result := '--timeout=' + IntToStr(ASegundos);
end;

function PaclientConecta(const APaclient, AProfile: string; out AOutput: string): Integer;
begin
  // 20 s para conectar, 45 la llamada entera
  Result := Paclient(APaclient, PaclientPlazo(20), AProfile, AOutput, 45000);
end;

function FetchFromTarget(const AProfile, ADprojPath, ARelPath, ADestDir: string;
  out ALocalFile: string): string;
var
  Pc, ProjName, Ops, Output: string;
  Rc: Integer;
begin
  ALocalFile := '';
  Pc := PaClientPath;
  if Pc = '' then
    Exit(PaclientQueFalta(MsgText(SR_REMOTERUN_NO_PACLIENT)));
  // El nombre, relativo a lo desplegado, y lo que viaja a un campo de paclient
  // (--get=<proyecto>/<nombre>,<destino>):
  // el nombre sale de la linea CAPTURA= del programa, y paclient parte por la
  // primera ',' y toma el resto por destino local (2d de la 1.27, medido contra el
  // Zorin; no era hueco: el destino siempre falla). Por EL juez de esos campos
  if (ARelPath = '') or ARelPath.Contains('..') or
     ARelPath.StartsWith('/') or ARelPath.Contains('\') or
     ValorRompeCampoDePaclient(ARelPath) then
    Exit(MsgText(SR_FETCHTARGET_BADPATH));
  ProjName := CarpetaDelProyectoEnElDestino(ADprojPath);
  // V217: no a un campo de paclient. Lo llama el servidor (el nodo, sus capturas):
  // la carpeta del nodo es suya
  Result := NombreDeProyectoParaPaclientDenegado(ADprojPath, True);
  if Result <> '' then
    Exit;
  CrearCarpeta(ADestDir);
  Ops := PaclientGet(RutaEnElDestino(ProjName, ARelPath), ADestDir);
  Rc := Paclient(Pc, Ops, AProfile, Output);
  if Rc <> 0 then
    Exit(MsgFmt(SR_FETCHTARGET_FAIL_FMT, [Rc, Output.Trim]));
  ALocalFile := TPath.Combine(ADestDir, TPath.GetFileName(ARelPath));
  if not TFile.Exists(ALocalFile) then
  begin
    ALocalFile := '';
    Exit(MsgFmt(SR_FETCHTARGET_NOFILE_FMT, [ARelPath]));
  end;
  Result := '';
end;

function LineaDelNodo(const ALinea, AMarca: string; out AValor: string): Boolean;
var
  T: string;
begin
  AValor := '';
  T := ALinea.Trim;
  Result := T.StartsWith(AMarca);
  if Result then
    AValor := T.Substring(Length(AMarca)).Trim;
end;

function EsCabeceraDeVentanas(const ALinea: string): Boolean;
var
  V: string;
begin
  Result := ALinea.Trim.EndsWith(NODO_VENTANAS) and not LineaDelNodo(ALinea, NODO_VENTANA, V);
end;

function CapturaDenegada(const ASalida: string): Boolean;
var
  V: string;
begin
  // decidia por dos frases ('Acceso denegado' / 'Access is denied'): un
  // destino en otro idioma salia "ninguno" (regla 6: el juez es el codigo)
  Result := False;
  for var L in LineasDelTexto(ASalida) do
    if LineaDelNodo(L, NODO_CODIGO_WIN, V) and (StrToIntDef(V, 0) = ERROR_ACCESS_DENIED) then
      Exit(True);
end;

function MotivoDelNodo(const ASalida, AEntorno: string): string;
var
  L, V: string;
begin
  Result := '';
  // Lo que dijo el NODO primero: es quien ha mirado, con el mismo detector
  // de sesion que el lanzador (Mld.Sesion). El entorno del lanzador tapaba
  // el motivo real del nodo (revision del 26-sep-2026).
  for L in LineasDelTexto(ASalida) do
    if (Result = '') and LineaDelNodo(L, NODO_NO_PUDE, V) then
      Result := MsgFmt(SN_DESKTOP_MOTIVO_NODO_FMT, [V]);
  if Result = '' then
    if AEntorno = MsgText(SN_REMOTERUN_ENV_NONE) then
      Result := MsgText(SN_DESKTOP_MOTIVO_SIN_SESION)
    else if CapturaDenegada(ASalida) then
      Result := MsgText(SN_DESKTOP_MOTIVO_DENEGADA);
  if Result = '' then
    Result := MsgText(SN_DESKTOP_MOTIVO_NINGUNO);
end;

function MotivoSinCaptura(const ASalida, AEntorno: string): string;
begin
  Result := MsgFmt(SR_DESKTOP_SIN_CAPTURA_FMT, [MotivoDelNodo(ASalida, AEntorno)]);
end;

function SalidaParaElAgente(const ASalida: string; AGestoBien: Boolean): string;
var
  Quedan: TStringList;
  EnUso: Boolean;

  // el id de la etiqueta que ABRE la linea (el lector del catalogo, MsgTag);
  // '' en una linea sin etiqueta
  function IdDe(const L: string): string;
  begin
    Result := '';
    if L.TrimLeft.StartsWith('[') then
      Result := MsgTag(L);
  end;

  function EnLista(const AId, ALista: string): Boolean;
  begin
    Result := (AId <> '') and (' ' + ALista + ' ').Contains(' ' + AId + ' ');
  end;

begin
  Quedan := TStringList.Create;
  try
    EnUso := False;
    for var L in LineasDelTexto(ASalida) do
    begin
      var T := L.Trim;
      var Id := IdDe(L);
      // el uso de consola sigue en sus lineas de continuacion (sin etiqueta)
      // hasta una linea en blanco o el siguiente mensaje
      if EnUso then
        if (T = '') or (Id <> '') then
          EnUso := False
        else
          Continue;
      if EnLista(Id, NODO_USO) then
      begin
        EnUso := True;
        Continue;
      end;
      var V: string;
      // (lo que cambio la pantalla va en screenChanged: W23 de la 1.35; su tamano, en frame)
      if LineaDelNodo(L, NODO_CAPTURA, V) or EsCabeceraDeVentanas(L) or LineaDelNodo(L, NODO_VENTANA, V) or
         LineaDelNodo(L, NODO_CAMBIO, V) or LineaDelNodo(L, NODO_TAMANO, V) or
         LineaDelNodo(L, NODO_TROZO, V) then
        Continue;
      if AGestoBien and ((Id = '') or EnLista(Id, NODO_RUTINA)) then
        Continue;
      // sin dos lineas en blanco seguidas donde se quito algo
      if (T = '') and ((Quedan.Count = 0) or (Quedan[Quedan.Count - 1] = '')) then
        Continue;
      Quedan.Add(IfThen(AGestoBien, T, L.TrimRight));
    end;
    Result := Quedan.Text.Replace(#13, '').Trim;
  finally
    Quedan.Free;
  end;
end;

{ Si un argumento cabe en EL FICHERO DE TRABAJO: un salto de linea seria una
  linea mas, otro argumento, y un NUL lo corta. Es lo unico que el formato no
  lleva; RemoteRun lo pregunta antes de subir nada (RUN-026). Se cambiaba en
  silencio por un espacio (A4 de la 1.27). }
function ArgumentoCabeEnElTrabajo(const AArg: string): Boolean;
begin
  Result := (AArg.IndexOfAny([#0, #10, #13]) < 0);
end;

{ EL FICHERO DE TRABAJO, el mismo para Linux y Windows: el binario, el fichero
  de salida, los milisegundos que el lanzador espera a que el programa acabe
  (Q2 de la 1.40; 0, ninguno) y despues UN ARGUMENTO POR LINEA, tal cual - sin
  shell no hay nada que escapar. Su unico lector es el lanzador (src\RunJob),
  que viaja con el. Lo que el formato no lleva lo niega antes RemoteRun
  (ArgumentoCabeEnElTrabajo); el cambio por un espacio de abajo es solo la
  segunda barrera. }
function TrabajoDeEjecucion(const AExeLeaf, ASalida: string; AEsperaMs: Integer;
  const AArgv: TArray<string>): string;
var
  A: string;
begin
  Result := AExeLeaf + #10 + ASalida + #10 + IntToStr(AEsperaMs) + #10;
  for A in AArgv do
    Result := Result + A.Replace(#13, ' ').Replace(#10, ' ') + #10;
end;

const
  { El lanzador de remote-run en el target. }
  RUNJOB_PROJECT = 'McpRunJob';
  { Lo que se sube como run-<job> a la carpeta del nodo de escritorio en Linux, donde el
    lanzador RESIDE (EnsureNodeCurrent): lo llama con el nombre del trabajo. Un texto
    FIJO: ni el agente ni la llamada ponen nada en el, y el trabajo va en su .job, como
    siempre. PAServer lo corre con flag 5 (/bin/sh). Ahorra subir 3 MB por gesto, 0,33 s
    medidos en los dos Linux el 27-dic-2026 (Q2 de la 1.40) }
  GUION_DEL_RESIDENTE = 'exec "$(dirname "$0")/' + RUNJOB_PROJECT + '" "$0"' + #10;

{ El nombre del binario ABase para el sistema del destino: el ELF (sin
  extension) a un Linux, el .exe a un Windows. EL nombrador: lo componian a
  mano el lanzador, el nodo y la negativa de "no esta" (P1-L4 de la 1.18.0). }
function BinarioDelDestino(const ABase, APlataforma: string): string;
begin
  Result := ABase + ExtensionDeEjecutable(APlataforma);
end;

function ClaveDePerfilEnMemoria(const AProfile: string): string;
begin
  Result := SinMayusculas(AProfile.Trim);
end;

function RutaEnElDestino(const ACarpeta, ANombre: string): string;
begin
  Result := ACarpeta + '/' + ANombre;
end;

function BinarioDelProyectoEnElDestino(const ADprojPath, APlataforma: string): string;
begin
  var Proyecto := TPath.GetFileNameWithoutExtension(ADprojPath);
  try
    var Xml := LeeTexto(ADprojPath, [ltJaula]);
    Result := NombreDelBinario(Xml, CarpetaDelDproj(ADprojPath), Proyecto, APlataforma,
      InfoDeDproj(Xml).ConfigPorDefecto);
  except
    // un .dproj que no se lee aqui: el nombre del proyecto, como antes
    on E: Exception do
      Result := Proyecto;
  end;
end;

{ Si la distribucion trae binarios (lanzador y nodo) para el sistema de
  APlataforma: los de node\ son ELF de Linux y .exe de Windows. Sin plataforma
  conocida, Linux, como siempre (BundledNodePath). A un macOS le llegaba el ELF
  de Linux, porque su ejecutable tampoco lleva extension (medido con un perfil
  OSX64 de prueba, revisor del paisaje de la 1.29.3). EL juez: lo preguntan el
  nombrador de abajo y la negativa de remote-run (RUN-037). }
function HayEmpaquetadoPara(const APlataforma: string): Boolean;
begin
  Result := SistemaDePlataforma(APlataforma) in [spDesconocido, spWindows, spLinux];
end;

{ Ese binario tal como viaja con el servidor (node\ junto al exe); '' si la
  distribucion no lo trae, para ese sistema o en la carpeta. }
function EmpaquetadoConElServidor(const ABase, APlataforma: string): string;
begin
  if not HayEmpaquetadoPara(APlataforma) then
    Exit('');
  Result := TPath.Combine(ServerDir('node'), BinarioDelDestino(ABase, APlataforma));
  if not TFile.Exists(Result) then
    Result := '';
end;

{ El lanzador que le toca al destino: el ELF a un Linux, el .exe a un Windows.
  Viaja en node\ junto a los dos nodos de escritorio. }
function BundledRunJobPath(const APlataforma: string): string;
begin
  Result := EmpaquetadoConElServidor(RUNJOB_PROJECT, APlataforma);
end;

{ La primera linea de la salida es la del ENTORNO grafico (___ENV=<1|0>|<lo
  anadido>), escrita por el guion antes de lanzar el programa. Se separa del
  texto del programa y se traduce a una nota; sin ella (un guion viejo, un
  target raro) no hay nota y el texto queda como estaba. }
function PartirEntorno(var ATexto: string): string;
var
  Linea, Resto: string;
  P: Integer;
begin
  Result := '';
  if not ATexto.StartsWith(JOB_ENV) then
    Exit;
  P := ATexto.IndexOf(#10);
  if P < 0 then
  begin
    Linea := ATexto;
    ATexto := '';
  end
  else
  begin
    Linea := ATexto.Substring(0, P);
    ATexto := ATexto.Substring(P + 1);
  end;
  Linea := Linea.Substring(Length(JOB_ENV)).Trim([#13, ' ']);
  P := Linea.IndexOf(JOB_ENV_SEP);
  if P < 0 then
    Exit;
  Resto := Linea.Substring(P + 1).Trim;
  // el lanzador Windows dice en que SESION corre: la 0 es la de los servicios
  // y no tiene escritorio (gemela del "sin DISPLAY")
  if Resto.StartsWith(JOB_ENV_WIN) then
  begin
    if Linea.StartsWith(JOB_ENV_SIN_GRAFICO) then
      Result := MsgText(SN_REMOTERUN_ENV_WIN0)
    else
      Result := MsgFmt(SN_REMOTERUN_ENV_WIN_FMT, [Resto.Substring(Length(JOB_ENV_WIN))]);
    Exit;
  end;
  if Linea.StartsWith(JOB_ENV_SIN_GRAFICO) then
    Result := MsgText(SN_REMOTERUN_ENV_NONE)
  else if Resto = '' then
    Result := MsgText(SN_REMOTERUN_ENV_INHERITED)
  else
    Result := MsgFmt(SN_REMOTERUN_ENV_ADDED_FMT, [Resto.Replace(' ', ', ')]);
end;

function PartirSalida(const ATexto: string; out ASalida: string;
  out ACodigo: Integer): Boolean;
var
  P: Integer;
  Texto, Linea: string;
begin
  ACodigo := -1;
  ASalida := ATexto;
  // la inversa de McpRunJob.LineaRC: la ULTIMA linea, entera y con su salto
  // (el vigia la escribe de una vez). En otro sitio es del programa, y sin su
  // salto esta a medio escribir (un ___RC=1 de un 12): el trabajo sigue. Se
  // aceptaba en cualquier sitio (revisor del paisaje de la 1.26, E)
  if not TieneSaltoFinal(ATexto) then
    Exit(False);
  Texto := ATexto.TrimRight([#13, #10]);
  P := Texto.LastIndexOf(#10);
  Linea := Texto.Substring(P + 1).TrimRight([#13]);
  Result := Linea.StartsWith(JOB_RC) and TryStrToInt(Linea.Substring(Length(JOB_RC)), ACodigo);
  if not Result then
  begin
    ACodigo := -1;
    Exit;
  end;
  ASalida := (if P >= 0 then Texto.Substring(0, P) else '').TrimRight;
end;

const
  { el area de las etiquetas del LANZADOR (McpRunJob: sus SR_JOB_* de Mld.Textos,
    [JOB-003 DENIED]...): lo que dice el es suyo y lo que dice el programa, no }
  AREA_DEL_LANZADOR = 'JOB-';

{ Si la salida de un trabajo es un "no" del LANZADOR (el programa no esta, no es
  nativo...): exit<>0 y una etiqueta de fallo DE SU AREA delante. Con EsFallo a
  secas valia la de cualquiera, y un programa que escribe una (el nodo del
  escritorio corrido por remote-run: [NODE-015 DENIED]) y sale con error se tomaba
  por el lanzador: desde R5 su out= no se escribia y su salida se perdia. Estaba
  dos veces, aqui y en el out= (revisor del paisaje de la 1.29.1; O16). }
function FalloDelLanzador(const ASalida: string; ACodigo: Integer): Boolean;
begin
  Result := (ACodigo <> 0) and EsFallo(ASalida) and
    MsgTag(ASalida).StartsWith(AREA_DEL_LANZADOR);
end;

{ Un programa que una senal mato en un destino Linux: el lanzador da la base
  + su numero, como el shell (JOB_RC_SENAL_BASE, NodeProtocolo.inc). El
  codigo solo no lo decia: Hermes vio 139 y la salida cortada (D14 de la 1.29.3).
  Windows no: alli un codigo alto es el del programa (o un NTSTATUS). macOS no
  tiene lanzador (RUN-037). }
procedure PonSenal(AObj: TJSONObject; ACodigo: Integer; const AProfile: string);
begin
  if (ACodigo > JOB_RC_SENAL_BASE) and (ACodigo <= JOB_RC_SENAL_BASE + JOB_RC_SENAL_MAX) and
     (SistemaDePlataforma(PlataformaDelPerfil(AProfile)) = spLinux) then
    AObj.AddPair('signalNote', MsgFmt(SN_REMOTERUN_SENAL_FMT,
      [ACodigo, JOB_RC_SENAL_BASE, ACodigo - JOB_RC_SENAL_BASE]));
end;

{ Un "no" del LANZADOR llega como la salida del trabajo: eso no es un programa
  que acabo mal, es una llamada que fallo - va en "error" y la respuesta sale
  como fallo (salia ok:true; revision 27-sep-2026). Un programa que corre y sale
  con 1 sigue siendo success=false sin error. }
procedure PonFalloDelLanzador(AObj: TJSONObject; const ASalida: string;
  ACodigo: Integer);
begin
  if FalloDelLanzador(ASalida, ACodigo) then
    AObj.AddPair('error', PrimerTrozo(ASalida.TrimLeft, [#10]).Trim);
end;

// el dueno de un trabajo: el workspace de la llamada que lo arranco, su perfil y
// la ruta larga de su proyecto. EL compositor de los tres que lo miran
// (ApuntaTrabajo, TrabajoNuestro, TrabajosDe). Sin el workspace, otro con el
// mismo proyecto en sus raices y el mismo perfil (en la VM, dos workspaces
// comparten una raiz) leia con el id la salida de un trabajo ajeno -y leida se
// borra del destino- o lo paraba, y desde D32 la lista le daba los ids
// (revisor del paisaje del diff de la 1.29.3; David, 21-nov: "arreglar ya")
function DuenoDeTrabajo(const AProfile, ADprojPath: string): string;
begin
  // EL pliegue de lo que no es una ruta (Lsp.Pascal): era LowerCase (R9 del
  // revisor del paisaje de la 1.29; lo que crece sin purga va con A22)
  Result := CurrentWorkspaceName + #9 + ClaveDePerfilEnMemoria(AProfile) + #9 +
    ClaveDeRuta(FormaLarga(ADprojPath));
end;

procedure ApuntaTrabajo(const AJobId, AProfile, ADprojPath: string);
begin
  GTrabajosLock.Enter;
  try
    GTrabajos.Values[AJobId] := DuenoDeTrabajo(AProfile, ADprojPath);
  finally
    GTrabajosLock.Leave;
  end;
end;

// AJobId no llego al destino: paclient no pudo mandarlo (RUN-010). Nunca existio alli: fuera de la lista. Se
// quedaba: jobs lo listaba como arrancado, su output contestaba RUN-018 con tres causas que no eran, y cada Deploy
// preguntaba por el al destino (test completo de Sonnet sobre la r13 de la 1.38, 25-dic-2026)
procedure OlvidaTrabajo(const AJobId: string);
begin
  GTrabajosLock.Enter;
  try
    var I := GTrabajos.IndexOfName(AJobId);
    if I >= 0 then
      GTrabajos.Delete(I);
  finally
    GTrabajosLock.Leave;
  end;
end;

// AJobId acabo: este proceso leyo la linea de su codigo (McpRunJob.LineaRC). Solo con esa
// prueba: sin su .pid no es acabado (el lanzador puede no haberlo escrito aun)
procedure ApuntaTrabajoAcabado(const AJobId: string);
begin
  GTrabajosLock.Enter;
  try
    if GAcabados.IndexOf(AJobId) < 0 then
      GAcabados.Add(AJobId);
  finally
    GTrabajosLock.Leave;
  end;
end;

function TrabajoAcabado(const AJobId: string): Boolean;
begin
  GTrabajosLock.Enter;
  try
    Result := GAcabados.IndexOf(AJobId) >= 0;
  finally
    GTrabajosLock.Leave;
  end;
end;

// AJobId lo arranco ESTE proceso para ese perfil y ese proyecto
function TrabajoNuestro(const AJobId, AProfile, ADprojPath: string): Boolean;
begin
  GTrabajosLock.Enter;
  try
    Result := (GTrabajos.IndexOfName(AJobId) >= 0) and
      (GTrabajos.Values[AJobId] = DuenoDeTrabajo(AProfile, ADprojPath));
  finally
    GTrabajosLock.Leave;
  end;
end;

{ Los trabajos que ESTE proceso arranco para el workspace de la llamada, ese perfil
  y ese proyecto (el mismo dueno que juzga TrabajoNuestro), los ultimos AMax del mas
  antiguo al mas nuevo: GTrabajos va en el orden en que se apuntan. No ensena nada
  que ese agente no pueda ya leer o parar (D32 de la 1.29.3): los de otro
  workspace, ni los ve ni los toca. }
function TrabajosDe(const AProfile, ADprojPath: string; AMax: Integer): TArray<string>;
var
  Dueno: string;
  I: Integer;
begin
  Result := [];
  Dueno := DuenoDeTrabajo(AProfile, ADprojPath);
  GTrabajosLock.Enter;
  try
    for I := 0 to GTrabajos.Count - 1 do
      if GTrabajos.ValueFromIndex[I] = Dueno then
        Result := Result + [GTrabajos.Names[I]];
  finally
    GTrabajosLock.Leave;
  end;
  if Length(Result) > AMax then
    Result := Copy(Result, Length(Result) - AMax, AMax);
end;

{ La negativa de un id de trabajo que kill y output no aceptan: '' si tiene la
  forma de uno (EsIdDeTrabajo) y lo arranco ESTE proceso para ese perfil y ese
  proyecto (TrabajoNuestro); si no, cual de las dos. EL juez de los dos: cada
  uno lo escribia con sus dos errores (E9 del revisor del paisaje de la 1.28).
  Las dos negativas acaban con los trabajos que SI valen, el paso siguiente
  (D32 de la 1.29.3: un id inventado tras compactar, repetido con kill). }
function TrabajoDenegado(const AJobId, AProfile, ADprojPath: string): string;
begin
  if not EsIdDeTrabajo(AJobId) then
    Result := MsgText(SR_REMOTERUN_BADJOB)
  else if not TrabajoNuestro(AJobId, AProfile, ADprojPath) then
    Result := MsgFmt(SR_REMOTERUN_JOB_AJENO_FMT, [AJobId])
  else
    Exit('');
  Result := Result + TrabajosQueValen(AProfile, ADprojPath);
end;

function TrabajosQueValen(const AProfile, ADprojPath: string): string;
const
  TRABAJOS_EN_LA_NEGATIVA = 5;
var
  Validos: TArray<string>;
begin
  Validos := TrabajosDe(AProfile, ADprojPath, TRABAJOS_EN_LA_NEGATIVA);
  if Length(Validos) = 0 then
    Result := MsgText(SF_REMOTERUN_NINGUN_TRABAJO)
  else
    Result := MsgFmt(SF_REMOTERUN_TRABAJOS_FMT, [string.Join(', ', Validos)]);
end;

function TrabajoVivoDe(const AProfile, ADprojPath: string): string;
const
  // una pregunta a paclient por trabajo: los ultimos, que un trabajo vivo de hace mas de
  // diez lanzamientos no se da
  TRABAJOS_QUE_SE_PREGUNTAN = 10;
var
  Ops, Output: string;
begin
  Result := '';
  // sin los que este proceso VIO acabar: cada uno era un paclient que falla, en cada Deploy
  // (revisores de correccion y de paisaje de la 1.35)
  var Ids: TArray<string> := [];
  for var Id in TrabajosDe(AProfile, ADprojPath, MaxInt) do
    if not TrabajoAcabado(Id) then
      Ids := Ids + [Id];
  if Length(Ids) > TRABAJOS_QUE_SE_PREGUNTAN then
    Ids := Copy(Ids, Length(Ids) - TRABAJOS_QUE_SE_PREGUNTAN, TRABAJOS_QUE_SE_PREGUNTAN);
  if Length(Ids) = 0 then
    Exit;
  var Pc := PaClientPath;
  if Pc = '' then
    Exit;
  var TmpDir := ServerTempDir(REMOTERUN_SUB);
  CrearCarpeta(TmpDir);
  var Bajada := NuevaCarpetaDescarga(TmpDir);
  try
    CrearCarpeta(Bajada);
    var Carpeta := CarpetaDeLosTrabajos(CarpetaDelProyectoEnElDestino(ADprojPath));
    // del mas nuevo al mas antiguo: el primero que siga vivo
    for var I := High(Ids) downto 0 do
    begin
      Ops := PaclientGet(RutaEnElDestino(Carpeta, NombreDelPid(Ids[I])), Bajada);
      if (Paclient(Pc, Ops, AProfile, Output) = 0) and TFile.Exists(TPath.Combine(Bajada, NombreDelPid(Ids[I]))) then
        Exit(Ids[I]);
    end;
  finally
    BorraArbol(Bajada); // la bajada de ESTA llamada, sin cruzar enlaces
  end;
end;

{ Donde empieza lo del programa en ABytes: tras la linea del entorno
  (McpRunJob.LineaEnv), con su salto; 0 si no la trae. }
function InicioDelPrograma(const ABytes: TArray<Byte>): Integer;
var
  Marca: TArray<Byte>;
begin
  Result := 0;
  Marca := TEncoding.ASCII.GetBytes(JOB_ENV);
  if (Length(ABytes) >= Length(Marca)) and CompareMem(@ABytes[0], @Marca[0], Length(Marca)) then
  begin
    while (Result < Length(ABytes)) and (ABytes[Result] <> 10) do
      Inc(Result);
    if Result < Length(ABytes) then
      Inc(Result); // su salto
  end;
end;

{ ...y donde acaba (exclusivo): si ATerminado, donde empieza la linea del
  codigo (McpRunJob.LineaRC, con el salto que la abre); si no, el final.
  ADesde: no se busca antes. }
function FinDelPrograma(const ABytes: TArray<Byte>; ATerminado: Boolean; ADesde: Integer): Integer;
var
  Marca: TArray<Byte>;
begin
  Result := Length(ABytes);
  if not ATerminado then
    Exit;
  // la ULTIMA #10___RC= es la del lanzador: un programa que escribe la
  // marca la deja antes (PartirSalida ya dijo que la ultima linea es suya)
  Marca := TEncoding.ASCII.GetBytes(#10 + JOB_RC);
  for var P := Length(ABytes) - Length(Marca) downto ADesde do
    if CompareMem(@ABytes[P], @Marca[0], Length(Marca)) then
      Exit(P);
end;

// la regla de esos dos sobre unos bytes enteros (la de TraeSalida, que la
// aplica al fichero a trozos; la vigila LspTests.Rutas)
function LoDelPrograma(const ABytes: TArray<Byte>; ATerminado: Boolean): TArray<Byte>;
begin
  var Desde := InicioDelPrograma(ABytes);
  Result := Copy(ABytes, Desde, FinDelPrograma(ABytes, ATerminado, Desde) - Desde);
end;

type
  { lo que un out= dejo: escrito (con sus lineas, como las cuenta
    delphi_read, y sus bytes), por que no, o que del programa no habia nada
    (SinPrograma: fallo su lanzador, R5 del revisor del 10-nov-2026) }
  TVolcado = record
    Hecho, SinPrograma: Boolean;
    Lineas: Int64;
    Bytes: Int64;
    Error: string;
    { La salida ya llego a quien la queria, y en el target se puede borrar: sin out=
      (AGuardaEn vacio: la lleva la respuesta), con el out= escrito, o sin nada del
      programa. Un out= que no se pudo escribir la necesita aun (RUN-032). Estaba a
      mano tres veces en remote-run y output (E7 del revisor del paisaje de la 1.35). }
    function YaViajo(const AGuardaEn: string): Boolean;
  end;

function TVolcado.YaViajo(const AGuardaEn: string): Boolean;
begin
  Result := (AGuardaEn = '') or Hecho or SinPrograma;
end;

{ Lo que escribio el programa - el tramo de ACuantos bytes desde ADesde del
  fichero traido AFichero, sin las lineas del lanzador - al out= del agente,
  por EL escritor de un tramo (ColocaTramo: a trozos, con su puerta en el
  momento de escribir), y sus lineas como las cuenta delphi_read, tambien a
  trozos: se leia entero, se copiaba y se pasaba a UTF-16 - 200 MB de salida
  eran mas de 1 GB en el servicio - y no cabia de MaxInt para arriba (R1 y R3
  del revisor del paisaje del 10-nov-2026). Nunca lanza: lo que falle va en
  Error. }
function GuardaLoDelPrograma(const AFichero: string; ADesde, ACuantos: Int64;
  const ADestino: string): TVolcado;
begin
  Result := Default(TVolcado);
  // antes de colocarlo: ColocaTramo se lleva el fichero. Lo que falle al leer
  // NUESTRA copia no dice su motivo, que nombraria la casa del servidor (R4)
  try
    Result.Lineas := LineasDeUnTramo(AFichero, [ltTemporal], ADesde, ACuantos);
  except
    Result.Error := MsgText(SN_REMOTERUN_OUT_ILEGIBLE);
    Exit;
  end;
  try
    ColocaTramo(AFichero, ADesde, ACuantos, ADestino);
    Result.Hecho := True;
    Result.Bytes := ACuantos;
  except
    on E: Exception do
      Result.Error := MsgExcepcion(E.ClassName, E.Message);
  end;
end;

{ Lo que el out= dejo, en la respuesta: el fichero (RUN-028; RUN-029 si el
  programa sigue), por que no (y que la salida sigue en el target, RUN-032),
  o que aun no se escribio porque el programa sigue (RUN-030). Todo en
  logfileNote. }
procedure PonVolcado(AObj: TJSONObject; const AVolcado: TVolcado; const ADestino: string;
  ATerminado: Boolean);
begin
  if AVolcado.Hecho then
  begin
    PonElVolcado(AObj, ADestino, AVolcado.Lineas, AVolcado.Bytes);
    AObj.AddPair('logfileNote', MsgText(SN_REMOTERUN_LOGFILE) +
      IfThen(ATerminado, '', ' ' + MsgText(SN_REMOTERUN_LOGFILE_VIVO)));
  end
  else if AVolcado.SinPrograma then
    AObj.AddPair('logfileNote', MsgText(SN_REMOTERUN_OUT_SIN_PROGRAMA))
  else if AVolcado.Error <> '' then
    // una nota y no el "error" de la respuesta: el programa corrio, lo que
    // no se hizo es el fichero (C8 de test_catalogo)
    AObj.AddPair('logfileNote', AVolcado.Error + ' ' + MsgText(SN_REMOTERUN_OUT_SE_QUEDA))
  else
    AObj.AddPair('logfileNote', MsgText(SN_REMOTERUN_OUT_PENDIENTE));
end;

type
  { Lo que se LEYO de lo que escribio el programa (todo, o su cola si el fichero
    pasa de BYTES_DE_COLA) y donde empieza en el fichero: la coordenada estable de
    lo nuevo (PonLoNuevo). El texto de la respuesta lleva '...' y se desliza con la
    cola; los bytes del fichero no: lo nuevo se media en caracteres de ese texto y
    con mas de una cola de salida fallaba (revisor del paisaje de la 1.29.3) }
  TLeidoDelPrograma = record
    Bytes: TArray<Byte>;
    Inicio: Int64;
  end;

{ Trae <ADeployRel>.jobs/<job>.out del target (CarpetaDeLosTrabajos: la hermana de la del
  proyecto, que un deploy no reescribe; W16 de la 1.35) y lo parte: el entorno grafico,
  lo que escribio el programa y, si TERMINO, su codigo. EL lector de ese
  fichero: remote-run mientras espera y output despues. False si no se
  pudo traer (no esta, o paclient fallo); los var solo cambian si se
  trajo. La copia local se borra al leerla. ATamano: los bytes del fichero
  traido, que no se lee entero si pasa de lo que llena una cola; ABytes, los
  que escribio el PROGRAMA, sin las dos lineas del lanzador (los que dice
  RUN-023 y deja out=: contaba el fichero, y Hermes vio 12527 frente a 12508
  de la misma salida, 10-nov). AGuardaEn:
  el out= del agente; lo que escribio el programa va ENTERO a el antes de
  borrar la copia, si termino o si AGuardaSiempre (output), y AVolcado dice
  como fue. ALeido: los bytes del programa que se leyeron y donde empiezan.
  AAdemas: lo que baja en el mismo viaje, en pares remoto y carpeta de aqui. }
function TraeSalida(const APc, AProfile, ADeployRel, AJobId, ATmpDir: string;
  const AAdemas: TArray<string>;
  var ATexto, AEntorno, ASalida: string; var ACodigo: Integer;
  var ATerminado: Boolean; var ATamano, ABytes: Int64;
  const AGuardaEn: string; AGuardaSiempre: Boolean; var AVolcado: TVolcado;
  var ALeido: TLeidoDelPrograma): Boolean;
var
  Bajada, OutFile, Ops, Output, Enc, SinCodigo: string;
  Cabeza, Final: TArray<Byte>;
  P, Codigo: Integer;
  Desde, Hasta: Int64;
begin
  Result := False;
  // una carpeta de bajada de ESTA llamada (EL nombrador, que el borrador
  // reconoce): dos output del mismo trabajo a la vez compartian
  // <temporal>\<job>.out, y uno borraba o volvia a bajar la copia que el otro
  // estaba leyendo (R4 del revisor del paisaje del 10-nov-2026)
  Bajada := NuevaCarpetaDescarga(ATmpDir);
  try
    CrearCarpeta(Bajada);
    OutFile := TPath.Combine(Bajada, NombreDeLaSalida(AJobId));
    Ops := PaclientGetVarios(TArray<string>.Create(RutaEnElDestino(CarpetaDeLosTrabajos(ADeployRel),
      NombreDeLaSalida(AJobId)), Bajada) + AAdemas);
    // paclient da 0 aunque falte un fichero de los pedidos (medido contra un Linux); si en
    // otro destino no, que falte lo de ademas no quita la salida que si bajo
    if ((Paclient(APc, Ops, AProfile, Output) <> 0) and (AAdemas = nil)) or not TFile.Exists(OutFile) then
      Exit;
    // La salida de un programa AJENO: nadie garantiza que sea UTF-8, y
    // leida en estricto un solo byte suelto mataba el run entero. Por la
    // puerta de leer, con el temporal como lugar, y EL detector. Y sin
    // traerla entera (V80 de la 1.23.1: 64 MB de salida subian 1,2 GB el
    // pico del servidor): si pasa de lo que llena una cola, su primera linea
    // -la del entorno, que escribe el lanzador- y su final, con '...' donde
    // empieza lo leido
    Cabeza := LeeTrozoDeBytes(OutFile, [ltTemporal], 0, BYTES_DE_COLA, ATamano);
    if ATamano > BYTES_DE_COLA then
    begin
      P := 0;
      while (P < Length(Cabeza)) and (Cabeza[P] <> 10) do
        Inc(P);
      if (P < Length(Cabeza)) and (P >= Length(JOB_ENV)) and
         (TEncoding.ASCII.GetString(Cabeza, 0, Length(JOB_ENV)) = JOB_ENV) then
        SetLength(Cabeza, P + 1)
      else
        Cabeza := nil;
      Final := LeeTrozoDeBytes(OutFile, [ltTemporal], ATamano - BYTES_DE_COLA,
        BYTES_DE_COLA, ATamano);
      // sin empezar en medio de un caracter UTF-8 (sus bytes de continuacion)
      P := 0;
      while (P < 3) and (P < Length(Final)) and (Final[P] and $C0 = $80) do
        Inc(P);
      ATexto := TextoDeBytes(Cabeza + TEncoding.ASCII.GetBytes('...') +
        Copy(Final, P, MaxInt), False, Enc);
    end
    else
      ATexto := TextoDeBytes(Cabeza, False, Enc);
    // termino lo dice la ultima linea, como abajo
    var Fin := PartirSalida(ATexto, SinCodigo, Codigo);
    // lo del programa en el fichero: tras la linea del entorno (la cabeza de
    // un fichero grande es solo esa) y hasta la del codigo (en la cola). Sus
    // bytes son los de RUN-023 y los que deja out=
    if ATamano > BYTES_DE_COLA then
    begin
      Desde := Length(Cabeza);
      Hasta := ATamano - (Length(Final) - FinDelPrograma(Final, Fin, 0));
      // lo leido del programa: su cola, desde el primer caracter entero (P)
      ALeido.Inicio := ATamano - Length(Final) + P;
      ALeido.Bytes := Copy(Final, P, Max(0, FinDelPrograma(Final, Fin, 0) - P));
    end
    else
    begin
      Desde := InicioDelPrograma(Cabeza);
      Hasta := FinDelPrograma(Cabeza, Fin, Desde);
      ALeido.Inicio := Desde;
      ALeido.Bytes := Copy(Cabeza, Desde, Max(0, Hasta - Desde));
    end;
    ABytes := Hasta - Desde;
    // el out=: ese tramo del fichero ENTERO, a trozos (R1). Un LANZADOR que
    // fallo (el programa no esta, no es nativo) no deja nada del programa:
    // su texto es el "error" de la respuesta y no va al fichero, que dice
    // "sin las lineas del lanzador" (R5)
    if (AGuardaEn <> '') and (Fin or AGuardaSiempre) then
    begin
      var SinEntorno := SinCodigo;
      PartirEntorno(SinEntorno);
      if Fin and FalloDelLanzador(SinEntorno, Codigo) then
        AVolcado.SinPrograma := True
      else
        AVolcado := GuardaLoDelPrograma(OutFile, Desde, ABytes, AGuardaEn);
    end;
  finally
    BorraArbol(Bajada); // la bajada de ESTA llamada, sin cruzar enlaces
  end;
  AEntorno := PartirEntorno(ATexto);
  ATerminado := PartirSalida(ATexto, ASalida, ACodigo);
  // EL sitio donde este proceso sabe que un trabajo acabo (lo leen run y output): el Deploy
  // ya no pregunta por el (TrabajoVivoDe)
  if ATerminado then
    ApuntaTrabajoAcabado(AJobId);
  Result := True;
end;

type
  { Lo que se le enseno a un workspace de la salida de un trabajo (D18 de la
    1.29.3): hasta donde (el byte del fichero que sigue al ultimo salto del
    programa: TLeidoDelPrograma) y cuando }
  TLecturaDeTrabajo = record
    Hasta: Int64;
    Cuando: TDateTime;
  end;

var
  // por workspace y jobId (ClaveDeLectura); en memoria: un trabajo es efimero, y tras
  // reiniciar no hay "antes" y no se dice nada
  GLecturas: TDictionary<string, TLecturaDeTrabajo>;
  GLecturasLock: TCriticalSection;

const
  // lo leido hace mas de un dia no se recuerda: nadie sigue un trabajo tanto
  LECTURA_CADUCA_DIAS = 1;

function ClaveDeLectura(const AJobId: string): string;
begin
  Result := CurrentWorkspaceName + #0 + AJobId;
end;

{ Lo NUEVO de la salida del trabajo AJobId desde la ultima vez que ESTE workspace la
  leyo (D18 de la 1.29.3). Solo si hubo lectura: lastReadAt y newLines, y una
  linea-frontera (RUN-034) DENTRO de "output", antes de sus newLines ultimas lineas
  (arriba, si son mas de las que van); o la nota de que no hay nada nuevo. Hasta la
  1.29.4 lo nuevo iba entero otra vez en newSinceLastRead, y "output" ya lo traia: el
  57 % de la salida que se le mandaba al agente ya la tenia (P4 = D34, medido en
  Hermes). ALeido, lo leido del programa en BYTES y donde
  empieza en el fichero (no el texto de la respuesta: lo nuevo no se pierde por el
  recorte, ni se mueve con la cola); ADice, si va a la respuesta (con out=
  el agente se lleva el fichero: se apunta sin decir); AOlvida, la ultima lectura (el
  trabajo acabo y su salida se borra). Caso de campo, 17-nov: un agente leyo a las
  20:23 lo que su app escribia desde el arranque y no supo a cual de sus tres toques
  correspondia lo que se lo habia escrito. }
procedure PonLoNuevo(AObj: TJSONObject; const AJobId: string; const ALeido: TLeidoDelPrograma;
  ADice, AOlvida: Boolean);
var
  Antes, Ahora: TLecturaDeTrabajo;
  Habia, Cortado: Boolean;
  Clave, Enc: string;
  UltimoSalto: Integer;
  Nuevos: TArray<Byte>;
begin
  if AJobId = '' then
    Exit;
  Clave := ClaveDeLectura(AJobId);
  // hasta el ultimo salto: una linea a medias se ensena entera la vez siguiente
  UltimoSalto := High(ALeido.Bytes);
  while (UltimoSalto >= 0) and (ALeido.Bytes[UltimoSalto] <> 10) do
    Dec(UltimoSalto);
  Ahora.Hasta := ALeido.Inicio + UltimoSalto + 1;
  Ahora.Cuando := Now;
  GLecturasLock.Enter;
  try
    Habia := GLecturas.TryGetValue(Clave, Antes);
    for var Vieja in GLecturas.ToArray do
      if DaysBetween(Ahora.Cuando, Vieja.Value.Cuando) >= LECTURA_CADUCA_DIAS then
        GLecturas.Remove(Vieja.Key);
    if AOlvida then
      GLecturas.Remove(Clave)
    else
      GLecturas.AddOrSetValue(Clave, Ahora);
  finally
    GLecturasLock.Leave;
  end;
  // sin lectura de antes, o un fichero mas corto que lo ya leido (no es el mismo): nada
  if not ADice or (AObj = nil) or not Habia or (Antes.Hasta > ALeido.Inicio + Length(ALeido.Bytes)) then
    Exit;
  var Hora := FechaParaAgente(Antes.Cuando, FORMATO_HORA);
  var Segundos := SecondsBetween(Ahora.Cuando, Antes.Cuando);
  AObj.AddPair('lastReadAt', Hora);
  // lo escrito desde la marca; si la marca quedo antes de lo que se leyo (entre las
  // dos lecturas se escribio mas de una cola), lo que hay, y se dice cortado
  Cortado := Antes.Hasta < ALeido.Inicio;
  if Cortado then
    Nuevos := ALeido.Bytes
  else
    Nuevos := Copy(ALeido.Bytes, Integer(Antes.Hasta - ALeido.Inicio), MaxInt);
  var Nuevo := TextoDeBytes(Nuevos, False, Enc);
  if Nuevo.Trim = '' then
  begin
    AObj.AddPair('newLines', TJSONNumber.Create(0));
    AObj.AddPair('newSinceLastReadNote', MsgFmt(SN_REMOTERUN_NADA_NUEVO_FMT, [Hora, Segundos]));
    Exit;
  end;
  // cuantas lineas son, contadas como cuenta "output" EL recorte de la casa: lo nuevo
  // es el final de la salida, asi que son sus ultimas lineas
  var Nuevas := ColaDeSalida(Nuevo, 0).Total;
  AObj.AddPair('newLines', TJSONNumber.Create(Nuevas));
  var Par := AObj.Get('output');
  if (Par = nil) or not (Par.JsonValue is TJSONString) then
    Exit;
  // las lineas de "output" por EL troceador (ColaDeSalida las une con #10)
  var Lineas := SplitToLines(Par.JsonValue.Value);
  var En := Length(Lineas) - Nuevas;
  if En < 0 then
    En := 0; // mas nuevas que las que van: todas las que van son nuevas
  Insert(MsgFmt(SN_REMOTERUN_LO_NUEVO_FMT, [Nuevas, Hora, Segundos]), Lineas, En);
  AObj.RemovePair('output').Free;
  AObj.AddPair('output', string.Join(#10, Lineas));
end;

{ La salida de un trabajo en la respuesta, por EL recorte de la casa
  (ColaDeSalida, V80 de la 1.23.1): sus ultimas lineas, todas las que
  escribio el programa, vacias tambien; si no va entera, outputTruncated y
  RUN-023 con los bytes del programa (ABytes; ATamano, los del fichero: lo
  que no se leyo tampoco va). La ponen remote-run y output, que la
  devolvian entera. }
procedure PonSalida(AObj: TJSONObject; const ASalida: string; ATamano, ABytes: Int64);
begin
  var Cola := ColaDeSalida(ASalida, LineasDeSalida);
  AObj.AddPair('output', Cola.Texto);
  if Cola.Cortada or (ATamano > BYTES_DE_COLA) then
  begin
    AObj.AddPair('outputTruncated', TJSONBool.Create(True));
    AObj.AddPair('outputTruncatedNote', MsgFmt(SN_REMOTERUN_COLA_FMT, [ABytes, Cola.Mostradas]));
  end;
end;

{ paclient no llego al PAServer: lo dice el, con esta frase (medido contra
  destinos apagados y contra una IP que no contesta). Su codigo de salida no lo
  distingue: un fichero que no esta tambien puede dar distinto de 0. Un paclient
  en otro idioma no casa, y entonces solo se espera lo de antes. }
function PaclientSinConexion(const ASalida: string): Boolean;
begin
  Result := TRegEx.IsMatch(ASalida, 'Connection to ''[^'']*'' on port \d+ failed', [roIgnoreCase]);
end;

{ Una operacion de paclient cuyo resultado no espera nadie, en su hilo: la
  limpieza del destino tras un gesto. Si falla queda un fichero en la carpeta del
  nodo, que es del servidor. }
procedure LimpiaSinEsperar(const APc, AOps, AProfile: string);
var
  Pc, Ops, Perfil: string;
begin
  Pc := APc;
  Ops := AOps;
  Perfil := AProfile;
  TThread.CreateAnonymousThread(
    procedure
    var
      Salida: string;
    begin
      try
        Paclient(Pc, Ops, Perfil, Salida);
      except
        // no hay a quien decirselo, y no es un fallo del gesto
      end;
    end).Start;
end;

function RemoteRun(const AProfile, ADprojPath, AExeName: string;
  const AArgv: TArray<string>; ATimeoutMs: Integer;
  AGuardaSiSigue, ACola, ADelServidor: Boolean; const AGuardaEn, ATrae, ATraeEn: string): TJSONObject;

  // la salida: recortada para el agente, entera para quien la lee dentro
  procedure Pon(AObj: TJSONObject; const ATexto: string; ATamano, ABytes: Int64);
  begin
    if ACola then
      PonSalida(AObj, ATexto, ATamano, ABytes)
    else
      AObj.AddPair('output', ATexto);
  end;
var
  ProjName, DeployRel, ARemoteExe, ExeLeaf: string;
  Pc, JobId, TmpDir, GuionFile, Ops, Output, Texto, Salida: string;
  EntornoNota, Lanzador, Plataforma, RemotoLanzador: string;
  Flag: Integer;
  Rc, Codigo, Espera, EsperaAlli: Integer;
  Ademas: TArray<string>;
  Residente: string; // el guion que se sube en vez del lanzador; '' si se sube el lanzador
  LanzadorMandado: Boolean;
  Sw: TStopwatch;
  Terminado: Boolean;
  Tamano, Bytes: Int64;
  Volcado: TVolcado;
  Leido: TLeidoDelPrograma;
begin
  Result := TJSONObject.Create;
  try
  Pc := PaClientPath;
  if Pc = '' then
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', PaclientQueFalta(MsgText(SR_REMOTERUN_NO_PACLIENT)));
    Exit;
  end;
  // su defecto y su tope, los de su texto (Lsp.Texts)
  ATimeoutMs := ValorAcotado(ATimeoutMs, PLAZO_REMOTE_RUN, TOPE_REMOTE_RUN);

  // The ONE thing that may run: what THIS project deployed, in its own folder
  // of the scratch dir. The caller never names a path (David's rule
  // 2026-08-24: "no se debe poder ejecutar otra cosa que no sea el programa
  // desplegado"), so a script or any other binary sitting in the scratch is
  // out of reach even for a full-access token. The guion we drop lands in
  // THAT same folder and runs from there, so $D is the deploy dir.
  ProjName := TPath.GetFileNameWithoutExtension(ADprojPath);
  DeployRel := CarpetaDelProyectoEnElDestino(ADprojPath);
  // V217: el nombre no puede romper un campo de paclient (--put / --get /
  // --Remove de abajo). La puerta de Mcp.Tools.PAServer ya lo juzga; este es
  // el cerrojo de dentro, para cualquier llamador
  var NombreMalo := NombreDeProyectoParaPaclientDenegado(ADprojPath, ADelServidor);
  if NombreMalo <> '' then
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', NombreMalo);
    Exit;
  end;
  Plataforma := PlataformaDelPerfil(AProfile);
  if AExeName = '' then
  begin
    // el binario de ESTE proyecto por EL nombrador (BinarioDelProyectoEnElDestino).
    // Era el nombre del proyecto a secas: con OutputExt en Linux64 no se
    // encontraba, y en Windows el lanzador adivinaba el .exe (J18 de la 1.28)
    ExeLeaf := BinarioDelProyectoEnElDestino(ADprojPath, Plataforma);
  end
  else
    ExeLeaf := AExeName;
  ARemoteExe := RutaEnElDestino(DeployRel, ExeLeaf);
  // el binario es la PRIMERA linea del fichero de trabajo: la misma regla que
  // los argumentos, segunda barrera de la puerta de delphi_paserver (PAS-006;
  // revisor del paisaje de la 1.27: RemoteRun es publica y no lo juzgaba)
  if not ArgumentoCabeEnElTrabajo(ExeLeaf) then
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', MsgText(SR_PASERVER_RUN_EXENAME));
    Exit;
  end;
  // en cualquier destino, lo que el fichero de trabajo no lleva (RUN-026). Antes
  // de apuntar ni subir nada. Sin shell en ningun sitio (el .job va al argv del
  // lanzador), un ; | & $ no es nada: la lista negra de run se quito (A4 de la 1.27)
  for var I := 0 to High(AArgv) do
    if not ArgumentoCabeEnElTrabajo(AArgv[I]) then
    begin
      Result.AddPair('success', TJSONBool.Create(False));
      Result.AddPair('error', MsgFmt(SR_RUN_ARG_SALTO_FMT, [I + 1, AArgv[I]]));
      Exit;
    end;
  // un programa de un destino Windows lee su linea con ParamStr de Delphi: una
  // comilla solo agrupa y no la puede recibir (revisor del paisaje de la 1.26, C;
  // medido con un eco Delphi: 'di "hola"' llegaba 'di \hola\'), ni uno vacio
  // (EL juez, LlegaAParamStr). El texto del nodo viaja codificado (Lsp.TextoDelNodo)
  if SistemaDePlataforma(Plataforma) = spWindows then
    for var I := 0 to High(AArgv) do
      if not LlegaAParamStr(AArgv[I]) then
      begin
        // y POR QUE: el caracter, por EL juez que lo nombra (CaracterQueNoLlega, sin
        // los de control: aqui un tabulador vale), o que va vacio (B7)
        var PorQue := MsgText(SF_RUN_ARG_VACIO);
        if AArgv[I] <> '' then
          PorQue := MsgFmt(SF_RUN_ARG_LLEVA_FMT, [CaracterQueNoLlega(AArgv[I], False)]);
        Result.AddPair('success', TJSONBool.Create(False));
        Result.AddPair('error', MsgFmt(SR_RUN_ARG_COMILLA_FMT, [I + 1, AArgv[I], PorQue]));
        Exit;
      end;

  // Timestamp alone collided when two agents fired remote-run in the same
  // millisecond (hermes, release audit 2026-08-26, P2.8). The GUID fragment
  // makes each operation's files unique while the prefix stays sortable.
  // Por EL nombrador (Lsp.Casa.SelloUnico): la nota del deploy bloqueado
  // lo busca con su patron.
  // El lanzador del sistema del destino: PAServer arranca un ELF con flag 3 y
  // un PE con flag 5 (y en Windows lo borra al terminar). Todo lo demas es
  // igual en los dos. ANTES de apuntar el trabajo: uno rechazado aqui no corrio,
  // y la lista de los que valen (RUN-021, D32) lo daba (revisor del paisaje de
  // la 1.29.3)
  Lanzador := BundledRunJobPath(Plataforma);
  if Lanzador = '' then
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    // un sistema sin lanzador (macOS) no es un lanzador que falta
    if HayEmpaquetadoPara(Plataforma) then
      Result.AddPair('error', MsgFmt(SR_REMOTERUN_NO_RUNJOB_FMT,
        [BinarioDelDestino(RUNJOB_PROJECT, Plataforma)]))
    else
      Result.AddPair('error', MsgFmt(SR_REMOTERUN_SIN_LANZADOR_FMT, [AProfile, Plataforma]));
    Exit;
  end;
  JobId := SelloUnico;
  // solo el trabajo cuyo id se le da al agente: el ayudante del @kill salia en
  // la lista de los que valen como uno de su proyecto (revisor del paisaje de la
  // 1.29.3, medido)
  if AGuardaSiSigue then
    ApuntaTrabajo(JobId, AProfile, ADprojPath);
  // Temporal DEL SERVIDOR: este guion se manda al target y aqui no vuelve a
  // mirarlo nadie. Por el nombrador, no a mano (ver Lsp.Casa).
  TmpDir := ServerTempDir(REMOTERUN_SUB);
  CrearCarpeta(TmpDir);
  Residente := '';
  if SistemaDePlataforma(Plataforma) = spWindows then
  begin
    Flag := 5;
    RemotoLanzador := NombreDelLanzador(JobId, True);
  end
  else
  begin
    Flag := 3;
    RemotoLanzador := NombreDelLanzador(JobId, False);
    // el nodo del servidor en Linux: su lanzador ya esta alli, y se sube el guion
    if ADelServidor then
    begin
      Residente := TPath.Combine(TmpDir, NombreDelLanzador(JobId, False));
      EscribeTexto(Residente, GUION_DEL_RESIDENTE, ltTemporal, ekUtf8);
    end;
  end;
  GuionFile := TPath.Combine(TmpDir, NombreDelTrabajo(JobId));
  // el .job: LF y sin BOM, que lo lee un programa nuestro en los dos
  // sistemas; por la puerta de escribir, con el temporal como lugar
  // el lanzador espera al programa: su put vuelve justo cuando acaba. Aqui se
  // dormia entre sondeos (150 ms, 300, ... 1,5 s) y cada uno era un viaje: 0,7 s
  // de una captura de 1,9 y hasta 1,5 en un gesto (medido contra el Fedora y el
  // Zorin, Q2 de la 1.40). PAServer atiende a los demas mientras
  EsperaAlli := Min(ATimeoutMs, ESPERA_DEL_LANZADOR_MAX);
  EscribeTexto(GuionFile, TrabajoDeEjecucion(ExeLeaf, NombreDeLaSalida(JobId), EsperaAlli, AArgv),
    ltTemporal, ekUtf8);
  // El .job va en un put PROPIO, antes del lanzador. En el MISMO --put, el
  // PAServer de Windows arrancaba el lanzador (flag 5) sin tener escrito aun
  // el .job (flag 0): el lanzador salia sin trabajo, el .job se quedaba en la
  // carpeta y el agente veia "sigue corriendo" de un programa que nunca
  // arranco. Medido 2026-09-23 contra una maquina de la red con paclient a pelo: 6/6
  // fallos en un solo put, 6/6 bien en dos. Un viaje mas (~0,1 s) y ningun
  // orden que adivinar.
  Ops := PaclientPut(GuionFile, DeployRel, 0, NombreDelTrabajo(JobId));
  Rc := Paclient(Pc, Ops, AProfile, Output);
  // el plazo, desde que el lanzador sale de aqui: es el quien lo espera
  Sw := TStopwatch.StartNew;
  LanzadorMandado := False;
  if Rc = 0 then
  begin
    if Residente <> '' then
      Ops := PaclientPut(Residente, DeployRel, 5, RemotoLanzador)
    else
      Ops := PaclientPut(Lanzador, DeployRel, Flag, RemotoLanzador);
    LanzadorMandado := True;
    Rc := Paclient(Pc, Ops, AProfile, Output, EsperaAlli + PLAZO_DE_PACLIENT);
  end;
  BorraFichero(GuionFile, ltTemporal);
  // un paclient que falla con el lanzador ya mandado no dice que el trabajo no saliera: lo
  // dice su salida, que existe desde que el lanzador arranca. Con ella (se corto MIENTRAS
  // el lanzador esperaba) se sigue como siempre: decia "no pude mandarlo" de un programa
  // que corria. Sin ella, y con el guion, es que el residente no esta alli (alguien limpio
  // la carpeta: medido, el 127 del guion llega como un 1): se sube otra vez a su sitio y se
  // repite el guion. El gesto no se hace dos veces: el .job solo lo coge uno (Q2 de la 1.40)
  if (Rc <> 0) and LanzadorMandado and not PaclientSinConexion(Output) then
    if TraeSalida(Pc, AProfile, DeployRel, JobId, TmpDir, nil, Texto, EntornoNota, Salida, Codigo,
         Terminado, Tamano, Bytes, '', False, Volcado, Leido) then
      Rc := 0
    else if Residente <> '' then
    begin
      Rc := Paclient(Pc, PaclientPut(Lanzador, DeployRel, 1, RUNJOB_PROJECT), AProfile, Output);
      if Rc = 0 then
        Rc := Paclient(Pc, PaclientPut(Residente, DeployRel, 5, RemotoLanzador), AProfile, Output,
          EsperaAlli + PLAZO_DE_PACLIENT);
    end;
  if Residente <> '' then
    BorraFichero(Residente, ltTemporal);
  if Rc <> 0 then
  begin
    OlvidaTrabajo(JobId);
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', MsgFmt(SR_REMOTERUN_PUT_FMT, [Rc, Output.Trim]));
    Exit;
  end;

  // el resultado se recoge del fichero: existe en cuanto el programa escribe,
  // y trae el centinela cuando termina
  Texto := '';
  Terminado := False;
  Tamano := 0;
  Bytes := 0;
  Codigo := -1;
  Salida := '';
  EntornoNota := '';
  Volcado := Default(TVolcado);
  Leido := Default(TLeidoDelPrograma);
  Ademas := nil;
  if ATrae <> '' then
    Ademas := [RutaEnElDestino(DeployRel, ATrae), ATraeEn];
  // el lanzador ya espero: la salida esta. Si no la remato (volvio antes de que
  // el programa acabara), se sondea lo que quede de plazo, corto al principio y
  // hasta POLL_MS para no machacar la red
  Espera := 150;
  repeat
    TraeSalida(Pc, AProfile, DeployRel, JobId, TmpDir, Ademas, Texto, EntornoNota,
      Salida, Codigo, Terminado, Tamano, Bytes, AGuardaEn, False, Volcado, Leido);
    if Terminado or (Sw.ElapsedMilliseconds > ATimeoutMs) then
      Break;
    Sleep(Espera);
    Espera := Min(Espera * 2, POLL_MS);
  until False;

  Result.AddPair('jobId', JobId);
  Result.AddPair('profile', AProfile);
  Result.AddPair('remoteExe', ARemoteExe);
  Result.AddPair('project', ProjName);
  Result.AddPair('durationMs', TJSONNumber.Create(Sw.ElapsedMilliseconds));
  if EntornoNota <> '' then
    Result.AddPair('graphicalEnv', EntornoNota);
  if Terminado then
  begin
    Result.AddPair('success', TJSONBool.Create(Codigo = 0));
    Result.AddPair('exitCode', TJSONNumber.Create(Codigo));
    // termino ANTES del plazo: lo dice, como output (solo lo ponia si seguia,
    // y un exitCode con durationMs = timeoutms no decia si el plazo corto:
    // Hermes, 10-nov)
    Result.AddPair('stillRunning', TJSONBool.Create(False));
    // con out=, el fichero en vez de su cola
    if AGuardaEn <> '' then
      PonVolcado(Result, Volcado, AGuardaEn, True);
    if not Volcado.Hecho then
      Pon(Result, Salida, Tamano, Bytes);
    // la primera lectura de este trabajo, para su output de despues (D18)
    // ...solo la de un trabajo cuyo id tiene el agente: la del ayudante del @kill
    // no la lee nadie (revisor del paisaje de la 1.29.3; la regla de ApuntaTrabajo)
    if ACola and AGuardaSiSigue then
      PonLoNuevo(Result, JobId, Leido, not Volcado.Hecho, False);
    PonFalloDelLanzador(Result, Salida, Codigo);
    PonSenal(Result, Codigo, AProfile);
  end
  else
  begin
    // Sigue corriendo. NO se mata: puede ser una aplicacion con ventana que
    // es justo lo que se queria dejar en marcha. Se devuelve lo que llevaba
    // escrito, que ya es mas de lo que daba el runner al expirar.
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('exitCode', TJSONNumber.Create(-1));
    Result.AddPair('stillRunning', TJSONBool.Create(True));
    // UNA nota con la plantilla de output y kill, y el .dproj de verdad (fila 13 de
    // la revision de mensajes, 1.29.4: eran cinco - RUN-017/019/002/004/030 -, 1.041
    // car.): la plantilla es lo que sostiene al agente lejos de su remote-run
    Result.AddPair('stillRunningNote', MsgFmt(SN_REMOTERUN_TIMEOUT_FMT,
      [ATimeoutMs div 1000, AProfile, ADprojPath, JobId]));
    if AGuardaEn <> '' then
      PonVolcado(Result, Volcado, AGuardaEn, False);
    if Texto <> '' then
      Pon(Result, Texto, Tamano, Bytes);
    // la primera lectura de este trabajo, para su output de despues (D18)
    if ACola and AGuardaSiSigue then
      PonLoNuevo(Result, JobId, Leido, not Volcado.Hecho, False);
  end;

  // Limpieza remota: el lanzador de este trabajo (en Linux flag 3 lo deja;
  // en Windows PAServer ya lo borro) y los vigias de Windows de trabajos
  // acabados (<job>.wait.<pid>.exe vive lo que el programa: el de una
  // ventana viva se queda). Y la salida si ya viajo ENTERA. La de un
  // programa que sigue vivo se queda para output: lo que escriba despues
  // -un error al cerrar tras el login, su codigo- es justo lo que se
  // perdia (2026-09-26: el AV de una app real solo se veia en el journal de
  // Zorin). Un nombre que no exista no es un error que importe. Y la de un
  // out= que no se pudo escribir tambien se queda: borrarla la perdia entera
  if (Terminado and Volcado.YaViajo(AGuardaEn)) or
     not AGuardaSiSigue then
    Ops := PaclientRemove([RutaEnElDestino(CarpetaDeLosTrabajos(DeployRel), NombreDeLaSalida(JobId)),
      RutaEnElDestino(DeployRel, RemotoLanzador), RutaEnElDestino(DeployRel, MascaraDeLosVigias)])
  else
    Ops := PaclientRemove([RutaEnElDestino(DeployRel, RemotoLanzador), RutaEnElDestino(DeployRel, MascaraDeLosVigias)]);
  // la de un trabajo del servidor (un gesto del nodo) no hace esperar a quien lo
  // pidio: es otro viaje, y nadie mira esa carpeta (Q2 de la 1.40)
  if ADelServidor then
    LimpiaSinEsperar(Pc, Ops, AProfile)
  else
    Paclient(Pc, Ops, AProfile, Output);

  // vivo, lo dice stillRunningNote
  if Terminado then
    Result.AddPair('note', MsgText(SN_REMOTERUN_NOTE));
  except
    // una excepcion a medio camino dejaba sin liberar lo que se devuelve
    // (el patron del Result de Rename, menor de la ronda 16)
    Result.Free;
    raise;
  end;
end;

function RemoteKill(const AProfile, ADprojPath, AJobId: string): TJSONObject;
var
  Rc: Integer;
begin
  var Veto := TrabajoDenegado(AJobId, AProfile, ADprojPath);
  if Veto <> '' then
  begin
    Result := TJSONObject.Create;
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', Veto);
    Exit;
  end;
  Result := RemoteRun(AProfile, ADprojPath, VERBO_MATAR, [AJobId], 20000); // Lsp.NombresDeTrabajo (V196)
  Result.RemovePair('remoteExe').Free;
  // lo que es del AYUDANTE que mata, no del trabajo: su id (salia junto a job y
  // un agente podia tomarlo por el suyo), las notas que mandaban hacer kill u
  // output de el si tardaba, y el entorno en que corrio (revisor del paisaje de
  // la 1.29.3). RemovePair de uno que no esta devuelve nil
  for var Suyo in ['jobId', 'killNote', 'outputNote', 'stillRunningNote', 'graphicalEnv'] do
    Result.RemovePair(Suyo).Free;
  // el stillRunning de RemoteRun es el del AYUDANTE que mata, no el del
  // programa: un kill que no pudo matar decia stillRunning:false con el
  // programa vivo (R2 del revisor del paisaje del 10-nov-2026). killed lo dice
  Result.RemovePair('stillRunning').Free;
  Result.AddPair('job', AJobId);
  Rc := -1;
  if Result.GetValue('exitCode') <> nil then
    Rc := Result.GetValue<Integer>('exitCode');
  Result.AddPair('killed', TJSONBool.Create(Rc = 0));
  // la nota del remote-run (RUN-017) es del ayudante, no del trabajo. RUN-003 se
  // retiro en la 1.29.4: lo que mato, o que no habia nada, lo dicen JOB-007/006
  if Result.GetValue('note') <> nil then
    Result.RemovePair('note').Free;
end;

function RemoteOutput(const AProfile, ADprojPath, AJobId: string;
  const AGuardaEn: string): TJSONObject;
var
  Pc, DeployRel, TmpDir, Texto, Entorno, Salida, Ops, Output: string;
  Codigo: Integer;
  Terminado: Boolean;
  Tamano, Bytes: Int64;
  Volcado: TVolcado;
  Leido: TLeidoDelPrograma;
begin
  Result := TJSONObject.Create;
  try
  var Veto := TrabajoDenegado(AJobId, AProfile, ADprojPath);
  if Veto <> '' then
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', Veto);
    Exit;
  end;
  Pc := PaClientPath;
  if Pc = '' then
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', PaclientQueFalta(MsgText(SR_REMOTERUN_NO_PACLIENT)));
    Exit;
  end;
  // la misma carpeta que deriva remote-run: la del proyecto, nunca otra
  DeployRel := CarpetaDelProyectoEnElDestino(ADprojPath);
  // V217: segundo cerrojo del nombre a paclient (su --get y su --Remove)
  var NombreMalo := NombreDeProyectoParaPaclientDenegado(ADprojPath);
  if NombreMalo <> '' then
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', NombreMalo);
    Exit;
  end;
  TmpDir := ServerTempDir(REMOTERUN_SUB);
  CrearCarpeta(TmpDir);
  Texto := '';
  Entorno := '';
  Salida := '';
  Codigo := -1;
  Terminado := False;
  Result.AddPair('jobId', AJobId);
  Result.AddPair('profile', AProfile);
  Result.AddPair('project', DeployRel);
  Tamano := 0;
  Bytes := 0;
  Volcado := Default(TVolcado);
  Leido := Default(TLeidoDelPrograma);
  if not TraeSalida(Pc, AProfile, DeployRel, AJobId, TmpDir, nil, Texto, Entorno,
    Salida, Codigo, Terminado, Tamano, Bytes, AGuardaEn, True, Volcado, Leido) then
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('error', MsgFmt(SR_REMOTERUN_NO_OUTPUT_FMT, [AJobId]));
    Exit;
  end;
  if Entorno <> '' then
    Result.AddPair('graphicalEnv', Entorno);
  Result.AddPair('stillRunning', TJSONBool.Create(not Terminado));
  if Terminado then
  begin
    Result.AddPair('success', TJSONBool.Create(Codigo = 0));
    Result.AddPair('exitCode', TJSONNumber.Create(Codigo));
    if AGuardaEn <> '' then
      PonVolcado(Result, Volcado, AGuardaEn, True);
    if not Volcado.Hecho then
      PonSalida(Result, Salida, Tamano, Bytes);
    // lo nuevo desde la lectura anterior; acabado y leido, su salida se borra abajo y
    // se olvida (D18)
    PonLoNuevo(Result, AJobId, Leido, not Volcado.Hecho, Volcado.YaViajo(AGuardaEn));
    PonFalloDelLanzador(Result, Salida, Codigo);
    PonSenal(Result, Codigo, AProfile);
    // leida = borrada, como el buzon y las capturas: en el target no se
    // acumula nada que alguien ya tiene. Salvo un out= que no se escribio:
    // borrarla la perdia entera (RUN-032)
    if Volcado.YaViajo(AGuardaEn) then
    begin
      Ops := PaclientRemove([RutaEnElDestino(CarpetaDeLosTrabajos(DeployRel), NombreDeLaSalida(AJobId))]);
      Paclient(Pc, Ops, AProfile, Output);
      Result.AddPair('note', MsgText(SN_REMOTERUN_OUTPUT_DONE));
    end;
  end
  else
  begin
    Result.AddPair('success', TJSONBool.Create(False));
    Result.AddPair('exitCode', TJSONNumber.Create(-1));
    if AGuardaEn <> '' then
      PonVolcado(Result, Volcado, AGuardaEn, False);
    if not Volcado.Hecho then
      PonSalida(Result, Texto, Tamano, Bytes);
    PonLoNuevo(Result, AJobId, Leido, not Volcado.Hecho, False); // lo nuevo (D18)
    Result.AddPair('note', MsgFmt(SN_REMOTERUN_OUTPUT_ALIVE_FMT, [AProfile, ADprojPath, AJobId]));
  end;
  except
    // una excepcion a medio camino dejaba sin liberar lo que se devuelve
    // (el patron del Result de Rename, menor de la ronda 16)
    Result.Free;
    raise;
  end;
end;

function PlataformaDelPerfil(const AProfile: string): string;
var
  Info: TRadStudioInfo;
begin
  { El .profile dice para que plataforma se creo (Profile_platform). Es la
    unica fuente fiable: el nombre del perfil no significa nada. Los
    perfiles del Delphi de ESTE servidor, no los de otra instalacion. }
  Result := '';
  Info := DiscoverRadStudio;
  if Info.Found then
    Result := PlataformaDePerfil(Info.Version, AProfile); // EL lector (Lsp.Discovery)
end;

function PuertoDePAServer: Integer;
begin
  Result := StrToInt(PUERTO_DE_PASERVER);
end;

function BundledNodePath(const APlataforma: string): string;
begin
  { UN nodo por sistema, y al target va el QUE LE CORRESPONDE (David,
    19-sep-2026). La distribucion trae los dos al lado del servidor:
    McpDesktopNode (ELF, para los Linux) y McpDesktopNode.exe (para un
    Windows con PAServer). Sin plataforma conocida se asume Linux, que es
    de donde viene este camino. }
  Result := EmpaquetadoConElServidor(NODE_PROJECT, APlataforma);
end;


function NodoYaComprobado(const AProfile: string): Boolean;
begin
  GNodoLock.Enter;
  try
    Result := GNodoAlDia.IndexOf(ClaveDePerfilEnMemoria(AProfile)) >= 0;
  finally
    GNodoLock.Leave;
  end;
end;

procedure ApuntaNodoComprobado(const AProfile: string);
begin
  GNodoLock.Enter;
  try
    if GNodoAlDia.IndexOf(ClaveDePerfilEnMemoria(AProfile)) < 0 then
      GNodoAlDia.Add(ClaveDePerfilEnMemoria(AProfile));
  finally
    GNodoLock.Leave;
  end;
end;

procedure OlvidaNodoComprobado(const AProfile: string);
begin
  GNodoLock.Enter;
  try
    var I := GNodoAlDia.IndexOf(ClaveDePerfilEnMemoria(AProfile));
    if I >= 0 then
      GNodoAlDia.Delete(I);
  finally
    GNodoLock.Leave;
  end;
end;

{ Comprobar el sello y desplegar son UN gesto: separados, dos llamadas
  simultaneas veian las dos "falta el nodo" y subian el binario a la vez sobre
  el mismo fichero del target (analisis 2026-09-20). Lo que lo hace un gesto es
  el cerrojo de la maquina que ya tiene quien llama (delphi_desktop,
  CerrojoDePerfil). GNodoLock guarda solo la lista: envolvia todo esto, y un
  destino caido retenia a los demas perfiles lo que tardase paclient en rendirse
  (10,9 s con 6 s por llamada, V42 de la 1.25). }
function EnsureNodeCurrent(const AProfile: string; out AAccion: string): string;
var
  Bin, Residente, LocalSha, RemotoSha, Pc, Output, VerLocal, VerFile, TmpDir: string;
  Rc: Integer;
begin
  Result := '';
  AAccion := '';
  if NodoYaComprobado(AProfile) then
    Exit;
  { Al target va el binario de SU sistema: el ELF a un Linux y el .exe a un
    Windows con PAServer. El nombre en el destino es el mismo para los dos
    (el proyecto), asi que el sello y el lanzador no cambian. }
  Bin := BundledNodePath(PlataformaDelPerfil(AProfile.Trim));
  if Bin = '' then
    Exit(MsgText(SR_ADBLINUX_NONODE));
  Pc := PaClientPath;
  if Pc = '' then
    Exit(PaclientQueFalta(MsgText(SR_REMOTERUN_NO_PACLIENT)));
  // el SHA-256 de fichero de la casa (Lsp.ShaCache): tenia su propio THashSHA2
  // y leia el binario a mano (V84 de la 1.23.1)
  LocalSha := SinMayusculas(CachedFileSha256(Bin));
  // en Linux, con su lanzador, que reside a su lado: el sello es de los dos
  Residente := '';
  if SistemaDePlataforma(PlataformaDelPerfil(AProfile.Trim)) <> spWindows then
    Residente := BundledRunJobPath(PlataformaDelPerfil(AProfile.Trim));
  if Residente <> '' then
    LocalSha := LocalSha + ' ' + SinMayusculas(CachedFileSha256(Residente));
  // Carpeta PROPIA de esta comprobacion: el sello baja con su nombre remoto
  // (node.ver), asi que con un destino comun la comprobacion de un perfil se
  // llevaba por delante la de otro - dos Linux a la vez y cada uno leyendo el
  // sello del contrario (analisis de concurrencia 2026-09-20).
  TmpDir := CarpetaUnica(ServerTempDir(REMOTERUN_SUB), REMOTERUN_VER_PREFIJO);
  CrearCarpeta(TmpDir);
  try
    // el sello del target: ausente = nodo de antes de los sellos (o ninguno)
    RemotoSha := '';
    var Sello := FetchFromTarget(AProfile, NODE_PROJECT, NODE_SELLO, TmpDir, VerFile);
    if Sello = '' then
    try
      RemotoSha := LeeTexto(VerFile, [ltTemporal]).Trim;
      BorraFichero(VerFile, ltTemporal);
    except
      RemotoSha := '';
    end
    else if PaclientSinConexion(Sello) then
      // sin conexion no hay nada que subir: la subida se rendiria igual, y era
      // pagar dos veces lo que tarda paclient (21 s cada una, medido; su
      // --timeout no lo acorta)
      Exit(Sello);
    if not SameText(RemotoSha, LocalSha) then
    begin
      // flag 1 = runnable: PAServer deja el fichero ejecutable en su carpeta
      Rc := Paclient(Pc, PaclientPut(Bin, NODE_PROJECT, 1, NODE_PROJECT), AProfile, Output);
      if (Rc = 0) and (Residente <> '') then
        Rc := Paclient(Pc, PaclientPut(Residente, NODE_PROJECT, 1, RUNJOB_PROJECT), AProfile, Output);
      if Rc <> 0 then
        Exit(MsgFmt(SR_REMOTERUN_PUT_FMT, [Rc, Output.Trim]));
      VerLocal := TPath.Combine(TmpDir, 'node-' + LocalSha.Substring(0, 12) + '.ver');
      EscribeTexto(VerLocal, LocalSha, ltTemporal, ekUtf8);
      Rc := Paclient(Pc, PaclientPut(VerLocal, NODE_PROJECT, 0, NODE_SELLO), AProfile, Output);
      BorraFichero(VerLocal, ltTemporal);
      if Rc <> 0 then
        Exit(MsgFmt(SR_REMOTERUN_PUT_FMT, [Rc, Output.Trim]));
      if RemotoSha = '' then
        AAccion := 'deployed'
      else
        AAccion := 'updated';
    end;
    ApuntaNodoComprobado(AProfile);
  finally
    try
      BorraArbol(TmpDir); // la carpeta de ESTA comprobacion, sin cruzar enlaces
    except
      // dejar un temporal huerfano nunca es motivo para fallar un despliegue
    end;
  end;
end;

initialization
  GNodoLock := TCriticalSection.Create;
  GNodoAlDia := TStringList.Create;
  GNodoAlDia.CaseSensitive := True; // las claves ya van plegadas (SinMayusculas): exactas
  GTrabajosLock := TCriticalSection.Create;
  GTrabajos := TStringList.Create;
  // las claves son ids de trabajo (EsIdDeTrabajo: minusculas, como SelloUnico): exactas, como
  // GNodoAlDia; sin esto IndexOfName/Values comparaban sin mayusculas y con el locale (E2 de la 1.35)
  GTrabajos.CaseSensitive := True;
  GAcabados := TStringList.Create;
  GAcabados.CaseSensitive := True;
  GLecturasLock := TCriticalSection.Create;
  GLecturas := TDictionary<string, TLecturaDeTrabajo>.Create;

finalization
  GLecturas.Free;
  GLecturasLock.Free;
  GAcabados.Free;
  GTrabajos.Free;
  GTrabajosLock.Free;
  GNodoAlDia.Free;
  GNodoLock.Free;

end.
