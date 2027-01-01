unit Bat.TrabajoVivoDeploy135;

{ W16 de la 1.35 (informe de campo; reproducido en Fedora el 18-dic-2026): un Deploy
  sobre un trabajo de remote-run VIVO reescribia la carpeta del proyecto en el destino,
  de la que el trabajo corre, y con ella su <job>.out y su <job>.pid. El programa seguia
  vivo, delphi_paserver command=jobs lo listaba, y ni output (RUN-018) ni kill (JOB-006)
  lo alcanzaban.

  Los dos arreglos (David: "W16 de raiz tambien"):
    a) la salida y el pid viven en la HERMANA de la carpeta del proyecto, <carpeta>.jobs
       (Lsp.NombresDeTrabajo.CarpetaDeLosTrabajos, EL nombrador del servidor y del
       lanzador), que un deploy no reescribe;
    b) delphi_build target=Deploy se niega (BUILD-086) mientras un trabajo de ese proyecto
       siga vivo en ese perfil, como el IDE pide parar el programa antes de desplegar.

  Sin PAServer: paclient es tests/python/paclient_stub.py, que corre el LANZADOR de verdad (el
  node\McpRunJob.exe del build bajo prueba, mc.nodo_junto), como test_remoterun. El
  proyecto NO compila, a proposito y desde el principio: lo que pasa la puerta (T6, T7, y
  T4 en un build sin ella) se para en el compilador, antes del Deploy de msbuild. Ese
  despliega con el paclient del IDE, que no lee el APPDATA de la bateria
  (mc.appdata_perfil): no encuentra el perfil falso y prueba localhost:64211 (medido el
  18-dic-2026 con la primera version de esta bateria, y con su rojo); con un PAServer en
  esta maquina, desplegaria alli.

    T1  un remote-run largo vuelve con stillRunning
    T2  su .out y su .pid estan en <scratch>/<Proyecto>.jobs, no en la del proyecto
    T3  se borra lo que un deploy reescribe (lo borrable de la carpeta del proyecto):
        output sigue leyendo el trabajo vivo, y su .pid sigue en su sitio
    T4  delphi_build target=Deploy con ese perfil: BUILD-086 con el trabajo, el perfil y
        el .dproj, sin compilar
    T5  kill, el que BUILD-086 nombra, lo encuentra por su .pid (no por el nombre del
        vigia, el camino de reserva) y lo para de verdad
    T6  el mismo Deploy con el trabajo parado: la puerta deja pasar (llega al compilador)
    T8  con dos trabajos, el parado y uno vivo nuevo: BUILD-086 nombra el VIVO
    T7  lo que no se puede preguntar no niega: el PAServer sin contestar, el Deploy pasa
    T9  (revisores de correccion y de paisaje de la 1.35) con los dos trabajos acabados y su salida leida (output vio
        la linea de su codigo), el Deploy ya no pregunta por sus .pid (ROJO: un paclient --get que falla por cada
        trabajo recordado, hasta diez, en cada Deploy) y pasa la puerta

  ROJO contra b3855afd (con SU lanzador, el de produccion): T2, T3 (.pid), T4, T5, T8.

  De tests\python\test_trabajo_vivo_deploy_135.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Maquina, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts,
    FormRender.Textos, Mld.Textos;

{$TEXTBLOCK LF}

const
  PROJ = 'Espera135';
  HOST = '192.0.2.1';

type
  TTrabajoVivoDeploy135 = class(TPrueba)
  strict private
    Deploy_2: string;
    Dproj: string;
    Espera: string;
    Lento: string;
    Perfil: string;
    Pids: TArray<Integer>;
    procedure PlantaLento;
    function PidDelVigia(const Job: string): Integer;
    procedure Lanza(out ASale1: string; out ASale2: string; out ASale3: Integer);
    function Deploy: string;
    function EsperaMuerto(Pid: Integer; S: Integer = 10): Boolean;
  public
    procedure Mide; override;
  end;

procedure TTrabajoVivoDeploy135.PlantaLento;
begin
  Escribe(Lento, Crlf('''
    import time
    print("arrancando", flush=True)
    time.sleep(120)

    '''));
end;

{ El pid del programa de un trabajo, del nombre de su vigia (<job>.wait.<pid>.exe). }
function TTrabajoVivoDeploy135.PidDelVigia(const Job: string): Integer;
begin
  for var F in Nombres(Deploy_2) do
  begin
    var Medio := F.Substring(Length(Job) + 6, Length(F) - Length(Job) - 10);
    if F.StartsWith(Job + '.wait.') and F.EndsWith('.exe') and SonDigitos(Medio) then
      Exit(StrToInt(Medio));
  end;
  Result := 0;
end;

{ Un remote-run de lento.py que vuelve vivo: (respuesta, job, pid). }
procedure TTrabajoVivoDeploy135.Lanza(out ASale1: string; out ASale2: string; out ASale3: Integer);
begin
  // el stub no espera a que remate
  EscribeDos(Espera, '3');
  var R: string;
  try
    R := Llama('delphi_paserver', ['command', 'remote-run', 'profile', Perfil, 'project', Dproj, 'args', 'lento.py',
      'timeoutms', 4000], 180);
  finally
    Borra(Espera);
  end;
  var Job := IfThen(TJson.De(R)['jobId'].Algo, TJson.De(R)['jobId'].Txt, '');
  var Pid: Integer;
  if Job <> '' then
    Pid := PidDelVigia(Job)
  else
    Pid := 0;
  if Pid <> 0 then
    Pids := Pids + [Pid];
  ASale1 := R;
  ASale2 := Job;
  ASale3 := Pid;
end;

function TTrabajoVivoDeploy135.Deploy: string;
begin
  Result := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug', 'target', 'Deploy', 'profile',
    Perfil], 600);
end;

function TTrabajoVivoDeploy135.EsperaMuerto(Pid: Integer; S: Integer = 10): Boolean;
begin
  var Dl := Segundos + S;
  while (Pid <> 0) and PidVivo(Pid) and (Segundos < Dl) do
    Sleep(200);
  Result := (Pid > 0) and not PidVivo(Pid);
end;

procedure TTrabajoVivoDeploy135.Mide;
var
  F: string;
  Preguntas: TArray<string>;
begin
  // FALSO, solo en el APPDATA de prueba
  Perfil := Format('w16-%d', [Integer(GetCurrentProcessId)]);
  // TEST-NET-1: nada contesta
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // cuanto espera el stub al trabajo (por fichero)
  Espera := Scratch + '\_espera';
  var SINPaserver := Scratch + '\_sin_paserver';
  // la carpeta del proyecto en el destino y su hermana, la de los trabajos
  Deploy_2 := Scratch + '\' + PROJ;
  var Jobs := Deploy_2 + '.jobs';
  CreaCarpeta(Deploy_2);
  // el "binario desplegado": python, copiado
  var APP := Deploy_2 + '\' + PROJ + '.exe';
  Lento := Deploy_2 + '\lento.py';
  PlantaLento;
  Dproj := Jaula + '\' + PROJ + '\' + PROJ + '.dproj';
  // Win64
  var AD := AppdataPerfil(Base, Perfil, HOST);
  var Hosts: string := HOST;
  Arranca(['APPDATA=' + AD, 'DELPHI_MCP_REMOTE_HOSTS=' + Hosts, 'DELPHI_MCP_PACLIENT=' + PaclientFalso, 'MCP_STUB_SCRATCH=' +
    Scratch, 'MCP_STUB_RUNJOB_EXE=' + RunjobEXE, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1', 'DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Dproj,
    'MCP_STUB_LOG=' + Base + '\stub.log'], 600);
  // el "binario desplegado": dice que arranca y se queda dos minutos (en Python, el propio Python con lento.py)
  CopiaFichero(UnPrograma(Srv, Jaula + '\ElLento', 'ElLento', '''
    program ElLento;
    {$APPTYPE CONSOLE}
    uses
      System.SysUtils;
    begin
      Writeln('arrancando');
      Flush(Output);
      Sleep(120000);
    end.
    '''), APP);
  // los programas lanzados, por su pid MEDIDO (el nombre del vigia): se paran al salir
  Pids := nil;
  try
    var R := Llama('delphi_create', ['kind', 'project-console', 'name', PROJ, 'dir', Jaula + '\' + PROJ]);
    Check('(preparacion) el proyecto de consola nace', not Fallo(R) and TFile.Exists(Dproj), Copy(R, 1, 200));
    // ...y no compila (ver arriba): el compilador es lo ultimo a lo que llega un Deploy
    NoCompila(Dproj);
    // T1
    var Job1: string;
    var Pid1: Integer;
    Lanza(R, Job1, Pid1);
    var J := TJson.De(R);
    Check('T1 un remote-run largo vuelve vivo (stillRunning) con lo que lleva escrito', J['stillRunning'].Si and
      J['output'].Trae('arrancando') and (Job1 <> ''), Copy(R, 1, 300));
    Check('T1 (preparacion) su programa vive, por el pid del nombre del vigia', (Pid1 > 0) and PidVivo(Pid1),
      Dice([Pid1, Junta(Nombres(Deploy_2))]));
    // T2
    var Out1 := Job1 + '.out';
    var Pid1_2 := Job1 + '.pid';
    Check('T2 su .out y su .pid estan en la carpeta de los trabajos, <proyecto>.jobs (ROJO contra b3855afd)',
      TFile.Exists(Jobs + '\' + Out1) and TFile.Exists(Jobs + '\' + Pid1_2),
      Dice([(if TDirectory.Exists(Jobs) then Junta(Nombres(Jobs)) else Format('sin %s.jobs', [PROJ])),
      Junta(Nombres(Deploy_2))]));
    Check('T2 ...y ninguno en la del proyecto, la que reescribe un deploy', not Existe(Deploy_2 + '\' + Out1) and
      not Existe(Deploy_2 + '\' + Pid1_2), Junta(Nombres(Deploy_2)));
    // T3: lo que haria un deploy en un destino Linux, donde nada bloquea un fichero abierto; aqui se quedan los que Windows
    // tiene en uso (el programa, su vigia)
    for F in Nombres(Deploy_2) do
    begin
      try
        Borra(Deploy_2 + '\' + F);
      except
      end;
    end;
    R := Llama('delphi_paserver', ['command', 'output', 'profile', Perfil, 'project', Dproj, 'job', Job1], 120);
    var Jo := TJson.De(R);
    Check('T3 con la carpeta del proyecto reescrita, output sigue leyendo el trabajo vivo', Jo['stillRunning'].Si and
      Jo['output'].Trae('arrancando'), Copy(R, 1, 300));
    Check('T3 ...y su .pid sigue en su sitio (ROJO contra b3855afd: se iba con la carpeta)', TFile.Exists(Jobs + '\' + Pid1_2),
      Junta((if TDirectory.Exists(Jobs) then Nombres(Jobs) else nil)));
    // T4
    var Sale := Deploy;
    Check('T4 Deploy con el trabajo vivo: BUILD-086 con el trabajo, el perfil y el .dproj (ROJO contra b3855afd)',
      Rechazado(Sale) and Es(Sale, SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT) and Sale.Contains(Job1) and Sale.Contains(Perfil) and
      Sale.Contains(PROJ + '.dproj'), Copy(Sale, 1, 500));
    Check('T4 ...sin llegar al compilador', not Sale.Contains('NoCompilaEnLaBateria'), Copy(Sale, 1, 300));
    // T5
    R := Llama('delphi_paserver', ['command', 'kill', 'profile', Perfil, 'project', Dproj, 'job', Job1], 180);
    J := TJson.De(R);
    Check('T5 kill lo encuentra por su .pid, no por el nombre del vigia (ROJO contra b3855afd: el .pid se fue con la ' +
        'carpeta y quedaba el camino de reserva)', J['killed'].Si and
      Es(IfThen(J['output'].Algo, J['output'].Txt, ''), SK_JOB_TERMINADO_EL_TRABAJO_FMT) and J['output'].Trae('.pid') and
      not J['output'].Trae(SF_JOB_NOMBRE_DEL_VIGIA), Copy(R, 1, 600));
    Check('T5 ...y el programa ha muerto de verdad', EsperaMuerto(Pid1), IntToStr(Pid1));
    var Dl := Segundos + 10;
    while Existe(Jobs + '\' + Pid1_2) and (Segundos < Dl) do
      Sleep(200);
    Check('T5 ...y su .pid se ha ido', not Existe(Jobs + '\' + Pid1_2),
      Junta((if TDirectory.Exists(Jobs) then Nombres(Jobs) else nil)));
    // T6: lo que pasa la puerta se para en el compilador, antes de que el Deploy de msbuild llame al paclient del IDE (ver
    // arriba)
    Sale := Deploy;
    Check('T6 el mismo Deploy con el trabajo parado: la puerta deja pasar (llega al compilador, que se para en el error ' +
        'puesto)', not Es(Sale, SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT) and Sale.Contains('NoCompilaEnLaBateria') and
      not Sale.Contains('E0003'), Copy(Sale, 1, 500));
    // T8: el parado (job1) y uno vivo nuevo
    PlantaLento;
    var Job2: string;
    var Pid2: Integer;
    Lanza(R, Job2, Pid2);
    Check('T8 (preparacion) un segundo trabajo vivo', TJson.De(R)['stillRunning'].Si and (Pid2 > 0) and PidVivo(Pid2),
      Copy(R, 1, 300));
    Sale := Deploy;
    Check('T8 con un trabajo parado y otro vivo, BUILD-086 nombra el VIVO', Es(Sale, SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT) and
      Sale.Contains(Job2) and not Sale.Contains(Job1), Copy(Sale, 1, 500));
    // T7: el PAServer no contesta; lo que no se puede preguntar no niega (el Deploy fallaria despues por su cuenta, al
    // desplegar)
    EscribeCrudo(SINPaserver, '');
    try
      Sale := Deploy;
    finally
      Borra(SINPaserver);
    end;
    Check('T7 con el PAServer sin contestar no se sabe si vive: el Deploy no se niega por el (llega al compilador)',
      not Es(Sale, SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT) and Sale.Contains('NoCompilaEnLaBateria'), Copy(Sale, 1, 500));
    R := Llama('delphi_paserver', ['command', 'kill', 'profile', Perfil, 'project', Dproj, 'job', Job2], 180);
    Check('(limpieza) kill del segundo trabajo', TJson.De(R)['killed'].Si and EsperaMuerto(Pid2), Copy(R, 1, 300));
    // T9: los que este proceso VIO acabar no se preguntan en cada Deploy
    for var Job in [Job1, Job2] do
    begin
      R := Llama('delphi_paserver', ['command', 'output', 'profile', Perfil, 'project', Dproj, 'job', Job], 180);
      Check(Format('T9 (preparacion) output de %s: acabado', [Job]), TJson.De(R)['stillRunning'].No, Copy(R, 1, 300));
    end;
    var LOG := Base + '\stub.log';
    EscribeCrudo(LOG, '');
    Sale := Deploy;
    Preguntas := LosQue(Lineas(Crudo(LOG)), function(const L: string): Boolean
begin
  Result := L.Contains('--get') and L.Contains('.pid');
end);
    Check('T9 con los dos trabajos acabados y leidos, el Deploy no pregunta por sus .pid (ROJO: un --get por trabajo) y ' +
        'pasa la puerta (llega al compilador)', (Preguntas = nil) and Sale.Contains('NoCompilaEnLaBateria'),
      Dice([Junta(Preguntas), Copy(Sale, 1, 300)]));
  finally
    for var P in Pids do
    begin
      if PidVivo(P) then
        MataAlHijo(P);
    end;
    Cierra(Srv);
  end;
end;

initialization
  Apunta('trabajo_vivo_deploy_135', 'trabajo vivo y deploy (W16 de la 1.35)', TTrabajoVivoDeploy135);

end.
