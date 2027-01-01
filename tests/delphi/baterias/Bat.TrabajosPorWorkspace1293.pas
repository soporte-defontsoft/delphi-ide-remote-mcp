unit Bat.TrabajosPorWorkspace1293;

{ 1.29.3, revisor del paisaje del diff (21-nov): el dueno de un trabajo de remote-run era su perfil y su proyecto,
  sin el workspace. Otro workspace con el mismo proyecto en sus raices y el mismo perfil (en la VM, Claude y Hermes
  comparten srvn:\CodeSandBox) podia, con el id, leer la salida de un trabajo ajeno - y leida entera se BORRA del
  destino - o pararlo; y desde D32 (la lista de los trabajos que valen en RUN-021/RUN-001/PAS-002) se le ENSENABAN los
  ids. Ahora el dueno es workspace + perfil + proyecto (Lsp.RemoteRun.DuenoDeTrabajo, EL compositor de los tres:
  ApuntaTrabajo, TrabajoNuestro y TrabajosDe). David, 21-nov: "arreglar ya".

  Sin PAServer: el banco de test_remoterun_out_1291 (paclient_stub.py arranca el lanzador de verdad) y el servidor HTTP
  de dos workspaces de test_git_otro_workspace_128, los dos con la MISMA raiz y el mismo perfil.

    W0 control: A lanza un trabajo que sigue vivo y le da su id
    W1 B, kill sin job: la lista NO trae el trabajo de A (ROJO sin el arreglo: lo trae)
    W2 B, output con el id de A: RUN-021, nada leido (ROJO: le daba la salida)
    W3 B, kill con el id de A: RUN-021, nada parado (ROJO: lo paraba)
    W4 control: A, kill sin job: su lista trae su trabajo
    W5 control: A, output de su trabajo: lo lee y sigue vivo
    W6 control: A, kill de su trabajo: lo para
    W7 (V19 de la 1.41) mientras un remote-run de A espera a su trabajo, A pregunta por el, lee lo que lleva y lo para:
       ROJO contra la 1.40.0 (SYS-043, y habia que esperar a que el remote-run se cansase), y el que esperaba vuelve

  De tests\python\test_trabajos_por_workspace_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PROFILE = 'perfil';
  PROJNAME = 'Largo';
  SECCION = '''
    Token=%s
    Roots=%s
    AllowRemoteRun=1
    RemoteRunProjects=%s
    RemoteHosts=%s

    ''';

type
  TTrabajosPorWorkspace1293 = class(TPrueba)
  strict private
    Dproj: string;
    Puerto: Integer;
    function Cliente_(const Token: string; const Agente: string): TCliente;
    procedure Pas(out R: string; out J: TJson; C: TCliente; const Comando: string; const Extra: array of const);
    procedure MientrasEspera(A, A2: TCliente; const AElDeAntes: string);
  public
    procedure Mide; override;
  end;

function TTrabajosPorWorkspace1293.Cliente_(const Token: string; const Agente: string): TCliente;
begin
  var C: TCliente := Cliente(Puerto, Token);
  Exige(OtraSesion(C, Agente) <> nil, Dice([Token, Agente]));
  Result := C;
end;

procedure TTrabajosPorWorkspace1293.Pas(out R: string; out J: TJson; C: TCliente; const Comando: string; const Extra: array of const);
begin
  R := C.Call('delphi_paserver', Con(Dic(['command', Comando, 'name', PROFILE, 'project', Dproj]), Extra), 300);
  J := TJson.De(R);
end;

{ W7. A2, otro cliente del mismo agente: A esta esperando. }
procedure TTrabajosPorWorkspace1293.MientrasEspera(A, A2: TCliente; const AElDeAntes: string);
var
  R: string;
  J: TJson;
begin
  var Vuelta := '';
  var Tardo: Double := 0;
  var Pide := Obj(['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe', 'args', 'largo.py',
    'timeoutms', 40000]);
  var H := THilo.Create(
    procedure
    begin
      var T0 := Segundos;
      Vuelta := A.Call('delphi_paserver', Pide, 300);
      Tardo := Segundos - T0;
    end);
  try
    H.Start;
    // hasta que su trabajo sale en la lista
    var Suyo := '';
    var Tope := Segundos + 20;
    while (Suyo = '') and (Segundos < Tope) do
    begin
      Sleep(1000);
      Pas(R, J, A2, 'jobs', []);
      for var X in J['jobs'].Textos do
        if X <> AElDeAntes then
          Suyo := X;
    end;
    Check('W7 mientras el remote-run espera, jobs contesta con su trabajo', (Suyo <> '') and H.Vivo, Suyo + ' ' + Copy(R, 1, 500));
    Pas(R, J, A2, 'output', ['job', Suyo]);
    Check('W7 ...output, lo que lleva escrito', R.Contains('empiezo') and H.Vivo, Copy(R, 1, 400));
    Pas(R, J, A2, 'kill', ['job', Suyo]);
    Exige(H.Espera(120), 'el remote-run que esperaba no acaba');
    J := TJson.De(Vuelta);
    Check('W7 ...y kill lo para: el que esperaba vuelve antes de su plazo', not Fallo(R) and (Tardo < 35) and
      (J['jobId'].Txt = Suyo) and not J['stillRunning'].Si, Format('%.0f s %s | %s', [Tardo, Copy(R, 1, 300), Copy(Vuelta, 1, 400)]));
  finally
    H.Free;
  end;
end;

procedure TTrabajosPorWorkspace1293.Mide;
begin
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  var Deploy := Scratch + '\' + PROJNAME;
  CreaCarpeta(Deploy);
  // la raiz COMPARTIDA por los dos workspaces
  var Raiz := Base + '\raiz';
  var Prjdir := Raiz + '\proj';
  CreaCarpeta(Prjdir);
  Dproj := Prjdir + '\' + PROJNAME + '.dproj';
  Escribe(Dproj, Crlf('<Project/>'));
  // fuera de la jaula (1.27)
  var Stub := PaclientFalso;
  var Ad := AppdataPerfil(Base, PROFILE, '127.0.0.1');
  var Host := '127.0.0.1';
  var TA := 'trabajos-ws-a';
  var TB := 'trabajos-ws-b';
  Escribe(Serverdir + '\settings.ini', Crlf('[Workspace.A]'#10 + Format(SECCION, [TA, Raiz, Dproj, Host]) + #10'[Workspace.B]'#10 +
    Format(SECCION, [TB, Raiz, Dproj, Host])));
  Puerto := PuertoLibre;
  ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1', 'DELPHI_MCP_PACLIENT=' + Stub, 'MCP_STUB_SCRATCH=' +
    Scratch, 'MCP_STUB_RUNJOB_EXE=' + RunjobEXE, 'APPDATA=' + Ad]);
  // los trozos SF_ no llevan etiqueta (mc.es es para las que si): su texto fijo, del catalogo del fuente
  var Ninguno := TrozoDeFormato(SF_REMOTERUN_NINGUN_TRABAJO, 0).Trim;
  var Lista_ := TrozoDeFormato(SF_REMOTERUN_TRABAJOS_FMT, 0).Trim;
  var A: TCliente := Cliente_(TA, 'agente-a');
  var B: TCliente := Cliente_(TB, 'agente-b');
  // lo desplegado: dice que empieza y se queda un minuto (en Python, su propio interprete con un guion)
  CopiaFichero(UnPrograma(A, Raiz + '\largo', PROJNAME, '''
    program NOMBRE;
    {$APPTYPE CONSOLE}
    uses
      System.SysUtils;
    begin
      Writeln('empiezo');
      Flush(Output);
      Sleep(60000);
    end.
    '''.Replace('NOMBRE', PROJNAME)), Deploy + '\' + PROJNAME + '.exe');
  var R: string;
  var J: TJson;
  Pas(R, J, A, 'remote-run', ['exe', PROJNAME + '.exe', 'args', 'largo.py', 'timeoutms', 3000]);
  var JA := J['jobId'];
  Check('W0 control: A lanza un trabajo que sigue vivo y tiene su id', JA.Algo and J['stillRunning'].Si, Copy(R, 1, 400));
  Pas(R, J, B, 'kill', []);
  Check('W1 B, kill sin job: la lista no trae el trabajo de A, y dice que B no arranco ninguno (ROJO sin el arreglo: ' +
      'trae el de A)', JA.Algo and not R.Contains(JA.Txt) and R.Contains(Ninguno), Copy(R, 1, 400));
  Pas(R, J, B, 'output', ['job', JA.Txt]);
  Check('W2 B, output con el id de A: RUN-021, y nada de su salida (ROJO: se la daba, y leida se borra)',
    Abre(R, SR_REMOTERUN_JOB_AJENO_FMT) and not R.Contains('empiezo'), Copy(R, 1, 400));
  Pas(R, J, B, 'kill', ['job', JA.Txt]);
  Check('W3 B, kill con el id de A: RUN-021, nada parado (ROJO: lo paraba)', Abre(R, SR_REMOTERUN_JOB_AJENO_FMT),
    Copy(R, 1, 400));
  Pas(R, J, A, 'kill', []);
  Check('W4 control: A, kill sin job: su lista trae su trabajo', R.Contains(JA.Txt) and R.Contains(Lista_), Copy(R, 1, 400));
  Pas(R, J, A, 'output', ['job', JA.Txt]);
  Check('W5 control: A lee la salida de su trabajo, que sigue vivo (B no lo paro)', R.Contains('empiezo') and
    J['stillRunning'].Si, Copy(R, 1, 400));
  Pas(R, J, A, 'kill', ['job', JA.Txt]);
  Check('W6 control: A para su trabajo', not Fallo(R) and not Es(R, SR_REMOTERUN_JOB_AJENO_FMT), Copy(R, 1, 400));
  MientrasEspera(A, Cliente_(TA, 'agente-a'), JA.Txt);
  RecogeHuellas;
end;

initialization
  Apunta('trabajos_por_workspace_1293', 'un trabajo de remote-run es del workspace que lo arranco 1.29.3 (revisor del ' +
      'paisaje)', TTrabajosPorWorkspace1293);

end.
