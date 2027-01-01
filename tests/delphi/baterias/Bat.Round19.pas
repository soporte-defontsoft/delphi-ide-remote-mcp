unit Bat.Round19;

{ E2E battery for v0.82.0-beta - hermes' P1.6: LSP lifecycle.

  The session's global lock used to be held ACROSS the slow parts: spawning
  DelphiLSP + initialize + the settings-load sleep (seconds) and the 500ms
  indexing head starts. One agent warming one project stalled every other
  agent's LSP call server-wide. Now the slow path runs unlocked (double-checked
  client creation), the head-start sleeps happen outside the lock, the
  settings/dproj resolution is cached by the stamp of the file that decided it,
  and each client's notification queue is bounded (200, oldest first).

    L1  warming two DIFFERENT projects concurrently is parallel, not serial
        (both engines are born before the first answer; warmed one after the other, they are not)
    L2  touching the .dproj (add a search path) leaves the LSP answering on the
        next call (que la cache se invalida lo miden J1/J2 de
        test_json_nuestro_1202: symbols contesta sin ajustes)
    L3  the warm client answers symbols correctly after all of it

  De tests\python\test_round19.py. }

interface

implementation

uses
  System.SysUtils, System.Math, System.Generics.Collections, Bat.Maquina, System.JSON, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'bateria-workspace';

type
  TRound19 = class(TPrueba)
  strict private
    Port: Integer;
    Dpr: TJson;
    Proc: TServidorHttp;
    Dijo: array [0 .. 1] of string;
    Volvio: array [0 .. 1] of Double;
    Nacidos: TArray<Double>;
    function Session(const Name: string): TCliente;
    procedure Calienta(const Uno, Otro: string; EnFila: Boolean);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound19.SitioDelExe: string;
begin
  Result := '';
end;

function TRound19.Session(const Name: string): TCliente;
begin
  // un cliente por agente: cada uno con SU sesion (los warms van en hilos)
  var Cli: TCliente := Cliente(Port, TOKEN, 180);
  Cli := OtraSesion(Cli, Name);
  Result := Cli;
end;

{ Dos simbolos a la vez, o en fila, cada uno por su agente y en su proyecto: lo que contestan, cuando nacieron los motores nuevos y
  cuando volvio la primera respuesta. }
procedure TRound19.Calienta(const Uno, Otro: string; EnFila: Boolean);

  function Calentando(ACual: Integer; const AAgente, AProyecto: string): IHilo;
  begin
    Result := EnHilo(procedure
      begin
        var S := Session(AAgente);
        Dijo[ACual] := S.Call('delphi_symbols', ['path', Dpr[AProyecto].Txt]);
        Volvio[ACual] := Segundos;
      end);
  end;

begin
  var Antes := HijosDe(Proc.Pid, 'DelphiLSP.exe');
  var Hilos: TArray<IHilo> := [Calentando(0, 'alice', Uno), Calentando(1, 'bob', Otro)];
  for var H in Hilos do
  begin
    H.Start;
    if EnFila then
      H.Espera(120);
  end;
  for var H in Hilos do
    H.Espera(120);
  Nacidos := nil;
  for var P in HijosDe(Proc.Pid, 'DelphiLSP.exe') do
    if TArray.IndexOf<Integer>(Antes, P) < 0 then
      Nacidos := Nacidos + [Nacio(P)];
end;

procedure TRound19.Mide;
var
  R: string;
begin
  Port := PuertoLibre;
  // loopback: sin avisos del firewall
  // v0.98: o workspace o nada - la bateria presenta su token
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Base]));
  Proc := ArrancaHttp(Port, ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_BIND_IP=127.0.0.1']);
  var Cli: TCliente := Session('round19');
  // Four disposable projects, each in ITS OWN folder: the settings are resolved per folder, so each one gets its own DelphiLSP
  // client. Until 2026-09-26 the three lived in the same folder and SHARED one client: B and C came back warm in 0.25 s and
  // L1c compared one cold warm with two warm ones - it passed whether the warms ran in parallel or not.
  var Nombres_: TArray<string> := ['WarmA', 'WarmB', 'WarmC', 'WarmE', 'WarmF'];
  for var N in Nombres_ do
  begin
    R := Cli.Call('delphi_create', ['kind', 'project-console', 'name', N, 'dir', Base + '\' + N]);
    Check(Format('scaffold %s', [N]), Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  end;
  Dpr := DicDe(Nombres_, function(N: string): string
begin
  Result := Ficheros(Base, N + '.dpr', True)[0];
end);
  // L1a: the first warm of the process (it also pays the machine's cold caches, so it is NOT the yardstick)
  var Ra := Cli.Call('delphi_symbols', ['path', Dpr.Debe('WarmA').Copia]);
  Check('L1a un warm solo responde simbolos', Ra.TrimLeft.StartsWith('[') and Ra.Contains('"range"'), Copy(Ra, 1, 150));
  // L1b: two DIFFERENT projects (both cold) warmed concurrently. El juez, la hora en que nacio cada motor (mc.nacio): los dos
  // antes de la primera respuesta. Serializado, el segundo motor no nace hasta que el primero ha calentado y su peticion
  // vuelve. Eran razones de tiempos, que la carga de la maquina movia, y luego muestras de los hijos del servidor: con el
  // motor sin esperas a ojo (1.38) calientan en 0,4 s y no salia ninguna
  Calienta('WarmB', 'WarmC', False);
  Check('L1b ambos warms responden', Dijo[0].TrimLeft.StartsWith('[') and Dijo[0].Contains('"range"') and
    Dijo[1].TrimLeft.StartsWith('[') and Dijo[1].Contains('"range"'), Dice([Copy(Dijo[0], 1, 150), Copy(Dijo[1], 1, 150)]));
  // what makes L1c a measure: the two concurrent warms were COLD - each one started an engine of its own -, not answered by a
  // warm client
  Check('L1d los dos warms a la vez son FRIOS (cada proyecto arranca SU motor: dos nuevos)', Length(Nacidos) = 2,
    IntToStr(Length(Nacidos)));
  Check('L1c calentar dos proyectos a la vez NO se serializa: sus dos motores nacieron antes de la primera respuesta',
    (Length(Nacidos) = 2) and (Max(Nacidos[0], Nacidos[1]) < Min(Volvio[0], Volvio[1])));
  Calienta('WarmE', 'WarmF', True);
  Check('L1e (control del juez) calentados en fila, el segundo motor nace despues de la primera respuesta',
    (Length(Nacidos) = 2) and (Max(Nacidos[0], Nacidos[1]) > Min(Volvio[0], Volvio[1])));
  // L2: touch the .dproj (delphi_config add-searchpath) -> stamp changes -> settings re-fabricated; the next LSP call must
  // keep answering
  var Sub := ExtractFileDir(Dpr.Debe('WarmA').Txt) + '\extra';
  CreaCarpeta(Sub);
  R := Cli.Call('delphi_config', ['project', Dpr.Debe('WarmA').Txt.Substring(0, Length(Dpr.Debe('WarmA').Txt) - 4) + '.dproj',
    'command', 'add-searchpath', 'path', Sub]);
  // solo ADDED: la carpeta es nueva, y PRESENT es justo un .dproj que NO se toco (revisor de baterias de la 1.27)
  Check('L2 add-searchpath toca el .dproj', Abre(R, SN_CONFIG_PATH_ADDED_FMT), Copy(R, 1, 160));
  R := Cli.Call('delphi_symbols', ['path', Dpr.Debe('WarmA').Copia]);
  // (revisor de baterias, 18-oct-2026) symbols contesta SIN ajustes: esto no ve si la cache se invalido - eso lo miden J1/J2
  // de test_json_nuestro_1202, con un definition hacia la carpeta nueva -; aqui, que el cliente sigue vivo
  Check('L2 tras cambiar el .dproj, symbols sigue respondiendo', R.TrimLeft.StartsWith('[') and R.Contains('"range"'),
    Copy(R, 1, 150));
  // L3: hover on the program name still works on the warm client
  R := Cli.Call('delphi_symbols', ['path', Dpr.Debe('WarmB').Copia]);
  Check('L3 el cliente caliente reutilizado responde', R.TrimLeft.StartsWith('[') and R.Contains('"range"'), Copy(R, 1, 120));
end;

initialization
  Apunta('round19', 'round-19 battery', TRound19);

end.
