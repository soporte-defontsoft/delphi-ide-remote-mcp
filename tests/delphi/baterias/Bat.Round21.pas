unit Bat.Round21;

{ E2E battery for v0.84.0-beta - hermes' P2.9: startup/repeat work.

  Two internal costs removed, with the ONE risk each removal introduces pinned
  by a check:

    - The low-integrity labeling of a run's workdir used to re-walk and relabel
      the whole tree on EVERY run (delphi_run then, delphi_test until 1.10).
      Since 1.11.0 there is no labeling of the agent's folder at all: the test
      runs in a container of its own on a COPY of it (Lsp.Sandbox). What this
      battery measured stays measured: a MEDIUM file created BETWEEN runs by
      the server/agent travels with the copy and run #2 overwrites it there.
    - The designer fact tables (~14k facts, 14 dictionaries) used to be built
      in initialization even when no designer tool was ever called. Now lazy on
      the first designer call. The risk: the first call after startup breaking.
      Covered by calling designer FIRST thing on a fresh server.

    Z1  fresh server: the FIRST call is delphi_designer -> lazy tables work
    Z2  run #1: sandboxed, writes its own folder (its copy)
    Z3  a NEW medium-integrity file created BETWEEN runs is still writable by
        run #2 (it travels with the copy, which is the container's)

  De tests\python\test_round21.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRound21 = class(TPrueba)
  strict private
    procedure Run(out ASale1: TJson; out ASale2: Boolean; out ASale3: string);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound21.SitioDelExe: string;
begin
  Result := '';
end;

procedure TRound21.Run(out ASale1: TJson; out ASale2: Boolean; out ASale3: string);
var
  J: TJson;
begin
  var R := Llama('delphi_test', ['command', 'run', 'project', Base + '\SbxTest\SbxTest.dproj', 'platform', 'Win64', 'nobuild',
    True, 'timeoutms', 10000], 60);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  ASale1 := J['outputTail'];
  ASale2 := J['sandboxed'].Si;
  ASale3 := R;
end;

procedure TRound21.Mide;
var
  Sbok: Boolean;
begin
  // a text .dfm for the lazy-designer check
  EscribeDos(Base + '\Main.dfm', 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ' +
      '''Hola'''#13#10'  ClientHeight = 300'#13#10'  ClientWidth = 400'#13#10'  object Boton1: TButton'#13#10'    Left ' +
      '= 10'#13#10'    Top = 10'#13#10'    Width = 75'#13#10'    Height = 25'#13#10'    Caption = ''Pulsa'''#13#10'  ' +
      'end'#13#10'end'#13#10);
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_ALLOW_TESTS=1'], 600);
  // Z1: the VERY FIRST tool call is a designer one - lazy tables must build now
  var R := Llama('delphi_designer', ['command', 'tree', 'path', Base + '\Main.dfm']);
  Check('Z1 primera llamada del proceso = designer: tablas lazy funcionan', R.Contains('TButton') and R.Contains('Boton1'),
    Copy(R, 1, 200));
  // El veredicto CONCRETO del lint: un form correcto sale LIMPIO, y solo sale limpio si las tablas reconocen TForm1/TButton y
  // sus propiedades. Antes se miraba que no empezara por 'ERR': un RECHAZADO o un "error: ..." pasaban.
  R := Llama('delphi_designer', ['command', 'lint', 'path', Base + '\Main.dfm']);
  Check('Z1b lint del designer tambien (segunda entrada a las tablas)', Abre(R, SN_DESIGNER_LINT_OK_FMT) and
    R.Contains('Main.dfm'), Copy(R, 1, 160));
  // Z2/Z3: the label cache vs a medium file created BETWEEN runs
  var Q: string := #39;
  Llama('delphi_create', ['kind', 'project-console', 'dir', Base + '\SbxTest', 'name', 'SbxTest']);
  // (revisor de baterias, 18-oct-2026) dice lo que HABIA antes de escribir: sin eso, Z3 pasaba creando un entre.txt nuevo
  // aunque el de fuera no viajara con la copia
  var Body: TArray<string> := ['program SbxTest;', '{$APPTYPE CONSOLE}', 'uses System.SysUtils, System.IOUtils;', 'begin',
    '  try if TFile.Exists(' + Q + 'entre.txt' + Q + ') then Writeln(' + Q + 'ANTES=' + Q + ' + TFile.ReadAllText(' + Q +
    'entre.txt' + Q + '));', '    TFile.WriteAllText(' + Q + 'entre.txt' + Q + ', ' + Q + 'y' + Q + '); Writeln(' + Q +
    'LOCAL-OK' + Q + '); except Writeln(' + Q + 'local-blocked' + Q + '); end;', 'end.'];
  EscribeCrudo(Base + '\SbxTest\SbxTest.dpr', #$EF#$BB#$BF + AUtf8(string.Join(#13#10, Body) + #13#10));
  var Sale := Llama('delphi_build', ['project', Base + '\SbxTest\SbxTest.dproj', 'platform', 'Win64', 'config', 'Debug',
    'target', 'Build']);
  try
    Sbok := TJson.Cargado(Sale).Debe('success').Si;
  except
    Sbok := False;
  end;
  Check('Z2 proyecto de prueba compila', Sbok, Copy(Sale, 1, 150));
  if Sbok then
  begin
    var Rundir := Base + '\SbxTest\Win64\Debug';
    // delphi_run was retired on 2026-09-23: the same sandbox is measured through delphi_test, the one thing that still
    // executes here.
    var Tail: TJson;
    var Sbx: Boolean;
    var Raw: string;
    Run(Tail, Sbx, Raw);
    Check('Z2 run #1 sandboxed escribe en su carpeta (y no habia entre.txt)', Tail.Trae('LOCAL-OK') and
      not Tail.Trae('ANTES=') and Sbx, Copy(Raw, 1, 200));
    // BETWEEN runs: this test process (MEDIUM integrity) creates the file the program will overwrite. It travels with the copy
    // into the container's folder, where it is the container's. Measure it.
    EscribeDos(Rundir + '\entre.txt', 'medium-file-created-between-runs');
    Run(Tail, Sbx, Raw);
    Check('Z3 fichero MEDIUM creado ENTRE runs: run #2 lo sobrescribe en su copia, y el original del agente queda como estaba',
      Tail.Trae('ANTES=medium-file-created-between-runs') and Tail.Trae('LOCAL-OK') and Sbx and
      (Texto(Rundir + '\entre.txt') = 'medium-file-created-between-runs'), Copy(Raw, 1, 220));
  end;
  Cierra(Srv);
end;

initialization
  Apunta('round21', 'round-21 battery', TRound21);

end.
