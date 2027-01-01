unit Bat.Round25;

{ E2E battery for v0.90.0-beta - per-workspace configs.

  Contrato v0.98 (decision David 19-sep-2026, rematando la del 11-sep): NADA
  es global. Cada [Workspace.<name>] tiene EXACTAMENTE lo que declara: un
  interruptor ausente esta APAGADO, una lista ausente esta VACIA. No existe
  la seccion [Security] ni ninguna herencia.

    C1  delphi_run ya no existe (retirada 2026-09-23): tool desconocida para
        cualquier token; la unica via de ejecucion es remote-run
    C3  AllowTests=0 declarado: rechazado alli. Y quien no declara nada de
        tests tampoco los tiene (C3b); quien declara AllowTests=1 si (C3c)
    C4  AgentConfinement=1 solo en su workspace: su agente queda confinado a
        <root>\<name>\, y quien no lo declara campa libre

  De tests\python\test_round25.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRound25 = class(TPrueba)
  strict private
    Port: Integer;
    function Session(const Tok: string; const Name: string): TCliente;
    function Call(Sid: TCliente; const Tool: string; const Args: array of const): string;
  public
    procedure Mide; override;
  end;

function TRound25.Session(const Tok: string; const Name: string): TCliente;
begin
  Result := Cliente(Port, Tok, 120, Name);
end;

function TRound25.Call(Sid: TCliente; const Tool: string; const Args: array of const): string;
begin
  Result := Sid.Call(Tool, Args);
end;

procedure TRound25.Mide;
begin
  var Exedir := Base + '\srv';
  CreaCarpeta(Exedir);
  // no declara capacidades: no las tiene may test, confined only override: tests OFF here
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Workspace]', Format('Roots=%s', [Jaula]), '', '[Workspace.Operador]', 'Token=op-25', Format('Roots=%s', [Jaula]), '',
    '[Workspace.Runner]', 'Token=runner-25', Format('Roots=%s', [Jaula]), 'AllowTests=1', 'AgentConfinement=1', '',
    '[Workspace.Notest]', 'Token=notest-25', Format('Roots=%s', [Jaula]), 'AllowTests=0', '']));
  Port := PuertoLibre;
  // loopback: su settings.ini no declara [Server] BindIP
  ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  var SRun := Session('runner-25', 'agente');
  var SOp := Session('op-25', 'operador');
  // inside the agent's own subfolder, so the workspace's confinement (also under test in C4) never preempts the run/tests
  // checks
  var Ghost := Jaula + '\agente\no-existe.exe';
  // C1: delphi_run ya no existe para NINGUN token (retirada 2026-09-23: la unica via de ejecucion es remote-run): tool
  // desconocida
  var R := Call(SRun, 'delphi_run', ['path', Ghost]);
  Check('C1 delphi_run retirada: tool desconocida para todo token', Es(R, SR_SYS_TOOL_NOT_FOUND_FMT), Copy(R, 1, 200));
  // C3: declarar AllowTests=0 y no declararlo dan lo mismo (apagado), y quien lo declara a 1 lo tiene, sin heredar nada de
  // nadie
  var SNt := Session('notest-25', 'probador');
  R := Call(SNt, 'delphi_test', ['command', 'run', 'project', Jaula + '\X.dproj']);
  Check('C3 AllowTests=0 declarado: tests rechazados', Rechazado(R) and Es(R, SR_TEST_DISABLED), Copy(R, 1, 200));
  R := Call(SOp, 'delphi_test', ['command', 'run', 'project', Jaula + '\X.dproj']);
  Check('C3b Operador no declara tests: rechazados tambien (nada se hereda)', Rechazado(R) and Es(R, SR_TEST_DISABLED),
    Copy(R, 1, 200));
  // El proyecto va en la carpeta DEL AGENTE: el Runner esta confinado (C4) y con X.dproj en la raiz lo paraba el CONFINAMIENTO
  // - el check pasaba porque ese rechazo no nombra AllowTests, no porque el gate de tests dejara pasar. Pasar el gate = llegar
  // a mirar el proyecto (no existe).
  R := Call(SRun, 'delphi_test', ['command', 'run', 'project', Jaula + '\agente\X.dproj']);
  Check('C3c Runner declara AllowTests=1: los tests pasan el gate', not Es(R, SR_TEST_DISABLED) and
    not Es(R, SR_AGENT_CONFINED_FMT) and Es(R, SR_TEST_NOPATH_FMT) and R.Contains('X.dproj'), Copy(R, 1, 200));
  // C4: confinement only inside the workspace
  R := Call(SRun, 'delphi_textedit', ['path', Jaula + '\suelto.txt', 'create', True, 'content', 'x']);
  Check('C4 confinamiento del workspace: su agente NO escribe suelto en la raiz', Rechazado(R) and
    Es(R, SR_AGENT_CONFINED_FMT) and not Existe(Jaula + '\suelto.txt'), Copy(R, 1, 200));
  R := Call(SRun, 'delphi_textedit', ['path', Jaula + '\agente\mio.txt', 'create', True, 'content', 'x']);
  Check('C4b ...pero si en SU subcarpeta', Existe(Jaula + '\agente\mio.txt'), Copy(R, 1, 200));
  R := Call(SOp, 'delphi_textedit', ['path', Jaula + '\libre.txt', 'create', True, 'content', 'x']);
  Check('C4c Operador no declara confinamiento: campa libre', Existe(Jaula + '\libre.txt'), Copy(R, 1, 200));
end;

initialization
  Apunta('round25', 'round-25 battery', TRound25);

end.
