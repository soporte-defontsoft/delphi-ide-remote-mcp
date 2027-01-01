unit Bat.MotorVida;

{ E2E battery for the LIFE of the LSP engines (1.8.0): the server's sweeper
  stops the engines nobody uses and the ones that hang, by itself, and the next
  request of the project starts another.

  Until 1.8.0 an engine lived until its folder left or the server stopped: each
  one at rest keeps 125 MB (measured 2026-09-30 on a 60-unit project), and one
  that stopped reading kept the requests of its project waiting - 30 s each
  while they fitted in its pipe, and with no bound once it was full.

    V1  [Server] EngineIdleMinutes (0.2 here: twelve seconds): an engine nobody
        uses for that long is stopped - the server has no engine left -, the
        log says why, and the next request starts another and answers
    V0  DELPHI_MCP_ENGINE_IDLE_MINUTES in the environment wins over the ini
        (which still says twelve seconds): with 0 the engine is still there,
        the same one, after eighteen
    V3  a request a HEALTHY engine never answers does not get it stopped. The
        completion whose trigger is a double quote went to the engine as broken
        JSON, and the engine answers NOTHING to what it cannot parse (measured):
        now it goes as JSON and is answered, by the same engine
    V2  a HUNG engine (suspended here: no message, no CPU, no I/O, no answer
        when asked) with a request waiting for its answer: whoever waited is
        told LSP-033 by the server ITSELF; the engine is gone, the log says why,
        and the request repeated starts another and answers
    V2b the same with a WRITE the engine is not reading - a request that opens
        a file too big for its pipe: the case that had no bound at all
    V4  [Server] MaxEngines (DELPHI_MCP_MAX_ENGINES=1 here, 1.13.0): the engine
        of a second project stops the least recently used one (the first
        project's), the log says why, and going back to the first starts
        another and answers
    V5  the engine dies in the middle of a delphi_references (suspended here;
        DelphiLSP does it by itself in some uses, 15 of 15 in a sample of the
        IDE): the answer comes whole - every use, confirmed or unverified, the
        one that killed it with LSP-070 - from another engine. RED against 1.40.0:
        LSP-033 and nothing else
    V6  ...and when its process dies (killed here, three times, at other moments):
        writing to a dead engine answered SYS-006 "WriteFile to LSP stdin failed"
        and the answer was lost, 3 times out of 7 (second reader of 1.41)

  De tests\python\test_motor_vida.py. }

interface

implementation

uses
  System.Classes, System.Generics.Collections, System.SysUtils, System.JSON, Bat.Maquina, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOPE = 90;
  TOKEN = 'test-token-vida';

type
  { Una peticion en su hilo: lo que contesta y lo que tarda. }
  TPeticion = record
    Texto: string;
    Tardo: Double;
  end;
  TMotorVida = class(TPrueba)
  strict private
    Proc: TServidorHttp;
    Puerto: Integer;
    Uno: TCliente;
    procedure Lanza(const AEntorno: TArray<string>);
    procedure Acaba;
    function Caliente(const ADpr: string; out ADice: string): Boolean;
    function Proyecto_(const ANombre: string): string;
    function LosMotores: TArray<Integer>;
    function LosDe(const ACarpeta: string): TArray<Integer>;
    function Apuntado(const AQue: string; AMinimo: Integer = 1; ASegundos: Double = 8): TArray<string>;
    function PideSuspendido(const APath: string; ALinea, ACaracter: Integer): TPeticion;
    function SeVa(const APids: TArray<Integer>; ASegundos: Double; out ATardo: Double): TArray<Integer>;
  public
    procedure Mide; override;
  strict private
    procedure MuereAMitad;
  end;

const
  { El EngineIdleMinutes del ini de esta bateria: doce segundos. }
  IDLE_S = 12;

function Tienen(const A, B: TArray<Integer>): Boolean; // alguno en las dos
begin
  Result := False;
  for var X in A do
    Result := Result or (TArray.IndexOf<Integer>(B, X) >= 0);
end;

function EnUnaLinea(const ATexto: string): string;
begin
  Result := Copy(string.Join(' ', Palabras(ATexto)), 1, 160);
end;

procedure TMotorVida.Lanza(const AEntorno: TArray<string>);
begin
  Puerto := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10'EngineIdleMinutes=0.2'#10#10 +
    '[Workspace.Op]'#10'Token=%s'#10'Roots=%s'#10, [Puerto, TOKEN, Jaula]));
  Proc := ArrancaHttp(Puerto, AEntorno, '', True);
  Uno := Cliente(Puerto, TOKEN, TOPE, 'vida');
end;

{ El servidor se para, y los motores que dejase (uno suspendido no se va solo) se acaban. }
procedure TMotorVida.Acaba;
begin
  if Proc = nil then
    Exit;
  var Suyos := LosMotores;
  Para(Proc);
  for var P in Suyos do
    if PidVivo(P) then
      MataAlHijo(P);
end;

function TMotorVida.Caliente(const ADpr: string; out ADice: string): Boolean;
begin
  for var N := 1 to 8 do
  begin
    ADice := Uno.Call('delphi_hover', ['path', ADpr, 'line', 9, 'character', 4]);
    if ADice.Contains('TApplication') then
      Exit(True);
    Sleep(2000);
  end;
  Result := False;
end;

function TMotorVida.Proyecto_(const ANombre: string): string;
begin
  Result := Jaula + '\' + ANombre;
  Uno.Call('delphi_create', ['kind', 'project-vcl', 'name', ANombre, 'dir', Result]);
end;

function TMotorVida.LosMotores: TArray<Integer>;
begin
  Result := HijosDe(Proc.Pid, 'DelphiLSP.exe');
end;

{ Los que retienen esa carpeta: su directorio de trabajo es ella o cuelga de ella. }
function TMotorVida.LosDe(const ACarpeta: string): TArray<Integer>;
begin
  Result := nil;
  var Suya := Larga(ACarpeta).ToLower + '\';
  for var P in LosMotores do
    if (Larga(CarpetaDelProceso(P).TrimRight(['\'])).ToLower + '\').StartsWith(Suya) then
      Result := Result + [P];
end;

{ Las lineas del log del servidor sobre sus motores que dicen eso. El servidor apunta DESPUES de parar el motor, y el log se vuelca cada
  medio segundo: se esperan, hasta ese tope, las que tiene que haber. }
function TMotorVida.Apuntado(const AQue: string; AMinimo: Integer; ASegundos: Double): TArray<string>;
begin
  var T0 := Segundos;
  repeat
    Result := LosQue(Lineas(RegistroDelServidor(ExtractFileDir(Exe) + '\logs')), function(const L: string): Boolean
      begin
        Result := L.Contains('lsp: ENGINE') and L.Contains(AQue);
      end);
    if (Length(Result) >= AMinimo) or (Segundos - T0 > ASegundos) then
      Exit;
    Sleep(500);
  until False;
end;

{ Un hover de otra sesion, en su hilo; sin respuesta en el tope, lo dice. }
function TMotorVida.PideSuspendido(const APath: string; ALinea, ACaracter: Integer): TPeticion;
var
  R: TPeticion;
begin
  R.Texto := Format('(sin respuesta en %d s)', [TOPE]);
  R.Tardo := TOPE;
  var Hilo := EnHilo(procedure
    begin
      var T := Segundos;
      var Dice := Cliente(Puerto, TOKEN, TOPE, 'vida').Call('delphi_hover', ['path', APath, 'line', ALinea, 'character', ACaracter]);
      R.Tardo := Segundos - T;
      R.Texto := Dice;
    end);
  Hilo.Start;
  Hilo.Espera(TOPE);
  Result := R;
end;

{ Espera a que esos motores dejen de ser hijos del servidor; los que sigan. }
function TMotorVida.SeVa(const APids: TArray<Integer>; ASegundos: Double; out ATardo: Double): TArray<Integer>;
begin
  var T0 := Segundos;
  Result := APids;
  while (Result <> nil) and (Segundos - T0 < ASegundos) do
  begin
    Sleep(1000);
    Result := nil;
    for var P in LosMotores do
      if TArray.IndexOf<Integer>(APids, P) >= 0 then
        Result := Result + [P];
  end;
  ATardo := Segundos - T0;
end;

{ V5 y V6: el motor se muere a mitad de un references. }
procedure TMotorVida.MuereAMitad;
const
  USOS = 300; // el tope de candidatos de references es 400
var
  H: string;
  R: TPeticion;
begin
  var D := Proyecto_('Seis');
  var ConUsos := D + '\UUsos.pas';
  EscribeDos(ConUsos, 'unit UUsos;'#10#10'interface'#10#10'var'#10'  Cuenta: Integer;'#10#10'procedure Suma;'#10#10'implementation'#10#10 +
    'procedure Suma;'#10'begin'#10 + DupeString('  Inc(Cuenta);'#10, USOS) + 'end;'#10#10'end.'#10);
  var Ok := Caliente(D + '\Seis.dpr', H); // antes de add-unit, que mueve la linea que mira
  Uno.Call('delphi_config', ['command', 'add-unit', 'project', D + '\Seis.dpr', 'path', ConUsos]);
  var Entero := Uno.Call('delphi_references', ['path', ConUsos, 'line', 5, 'character', 4]);
  var Motor := LosDe(D);
  Check(Format('V5 (preparacion) references de una variable con %d usos, y su declaracion', [USOS]), Ok and (Length(Motor) = 1) and
    (Length(Aciertos(TJson.De(Entero), 'confirmed')) = USOS + 1), Copy(Entero, 1, 200));
  // un references con el motor de la carpeta muerto (colgado o terminado) a los tantos ms; si dio tiempo
  var AMitad: TFunc<Integer, Boolean, Boolean> := function(ATras: Integer; ATermina: Boolean): Boolean
    begin
      R.Texto := Format('(sin respuesta en %d s)', [TOPE]);
      R.Tardo := TOPE;
      var Suyos := LosDe(D);
      var Hilo := EnHilo(procedure
        begin
          var T := Segundos;
          var Dice := Cliente(Puerto, TOKEN, TOPE, 'vida').Call('delphi_references', ['path', ConUsos, 'line', 5, 'character', 4]);
          R.Tardo := Segundos - T;
          R.Texto := Dice;
        end);
      Hilo.Start;
      Sleep(ATras);
      Result := (R.Tardo = TOPE) and (Length(Suyos) = 1);
      if Result and ATermina then
        MataAlHijo(Suyos[0])
      else if Result then
        Result := Suspende(Suyos[0]);
      Hilo.Espera(TOPE);
    end;
  var Parado := AMitad(600, False);
  var Hay := R.Texto.StartsWith('{');
  Check(Format('V5 el motor muere a mitad de un references: contesta otro, y estan todos (%.0f s). ROJO contra 1.40.0', [R.Tardo]), Parado and Hay and
    (Length(Aciertos(TJson.De(R.Texto), 'confirmed')) = USOS) and (Length(Aciertos(TJson.De(R.Texto), 'unverified')) = 1), EnUnaLinea(R.Texto));
  Check('V5 ...el uso que se le pregunto, sin verificar y con su motivo', Es(R.Texto, SN_REFS_EL_MOTOR_MURIO), EnUnaLinea(R.Texto));
  var Ahora := LosDe(D);
  Check('V5 ...y el motor es otro', (Ahora <> nil) and not Tienen(Ahora, Motor), Dice([Pids(Motor), Pids(Ahora)]));
  for var Tras in [500, 1100, 1700] do
  begin
    var ATiempo := AMitad(Tras, True);
    Hay := R.Texto.StartsWith('{');
    var Si := (if Hay then Length(Aciertos(TJson.De(R.Texto), 'confirmed')) else 0);
    Check(Format('V6 su proceso, terminado a los %.1f s: estan todos (%.0f s)', [Tras / 1000, R.Tardo]), ATiempo and Hay and (Si >= USOS) and
      (Si + Length(Aciertos(TJson.De(R.Texto), 'unverified')) = USOS + 1), EnUnaLinea(R.Texto));
  end;
end;

procedure TMotorVida.Mide;
var
  H: string;
  Dt: Double;
begin
  // V1
  Lanza(nil);
  try
    var Dpr := Proyecto_('Uno') + '\Uno.dpr';
    var Ok := Caliente(Dpr, H);
    var Antes := LosMotores;
    Check('V1 (preparacion) el proyecto tiene su motor caliente', Ok and (Antes <> nil), Dice([Pids(Antes), EnUnaLinea(H)]));
    var Quedan := SeVa(Antes, 40, Dt);
    Check(Format('V1 el motor que nadie usa en EngineIdleMinutes (aqui 12 s) lo para el servidor solo (%.0f s despues): no le queda ninguno',
      [Dt]), (Antes <> nil) and (Quedan = nil) and (LosMotores = nil), Format('habia %s, quedan %s', [Pids(Antes), Pids(Quedan)]));
    var Dicho := Apuntado('not used for');
    Check('V1 ...y el log del servidor dice por que lo paro', Dicho <> nil, Junta(Dicho));
    var T0 := Segundos;
    Ok := Caliente(Dpr, H);
    Dt := Segundos - T0;
    var Ahora := LosMotores;
    Check(Format('V1 ...y la peticion siguiente arranca OTRO motor y contesta (%.1f s hasta su primera respuesta)', [Dt]), Ok and (Ahora <> nil) and
      not Tienen(Ahora, Antes), Dice([Pids(Antes), Pids(Ahora), EnUnaLinea(H)]));
  finally
    Acaba;
  end;
  // V0, V3, V2 y V2b. El ini sigue diciendo 0.2: el entorno gana
  Lanza(['DELPHI_MCP_ENGINE_IDLE_MINUTES=0']);
  try
    var D := Proyecto_('Dos');
    var Dpr := D + '\Dos.dpr';
    var Ok := Caliente(Dpr, H);
    var Antes := LosDe(D);
    // el plazo del ini y tres pasadas del barrendero
    var EsperaV0 := IDLE_S + 3 * EnteroDelFuente('Server/Lsp.Session.pas', 'LspSweepMs') / 1000;
    Sleep(Round(EsperaV0 * 1000));
    var Sigue := LosDe(D);
    Check(Format('V0 el entorno gana al ini (que dice %d s): con DELPHI_MCP_ENGINE_IDLE_MINUTES=0 el motor sin uso SIGUE a los %g s, el mismo',
      [IDLE_S, EsperaV0], TFormatSettings.Invariant), Ok and (Length(Antes) = 1) and (Pids(Sigue) = Pids(Antes)), Dice([Pids(Antes), Pids(Sigue)]));
    // V3 - una peticion que un motor sano no contestaba nunca. SE CONTESTA lo dice la respuesta (sus items, del mismo motor), no lo
    // que tarda: el motor que no contesta acaba en 'timed out' o en LSP-033, sin items
    var T0 := Segundos;
    var R := Uno.Call('delphi_completion', ['path', Dpr, 'line', 9, 'character', 4, 'trigger', '"']);
    Dt := Segundos - T0;
    Check(Format('V3 la completion cuyo trigger es una comilla SE CONTESTA (%.1f s), y el motor sigue siendo el mismo: iba al motor como JSON ' +
      'roto, y a eso no contesta nada', [Dt]), not Fallo(R) and R.Contains('"items"') and not R.Contains('timed out') and
      (Pids(LosDe(D)) = Pids(Antes)), EnUnaLinea(R));
    // V2 - el motor colgado, con una peticion que espera su respuesta
    var Parado := (Length(Antes) = 1) and Suspende(Antes[0]);
    var V := PideSuspendido(Dpr, 9, 4);
    Check('V2 (preparacion) el motor del proyecto, suspendido: asi se ve uno colgado', Parado, Pids(Antes));
    Check(Format('V2 a la peticion en vuelo sobre un motor COLGADO el servidor le contesta LSP-033 por si mismo (%.0f s), no "timed out" a ' +
      'los 30 de su plazo', [V.Tardo]), Es(V.Texto, SR_LSP_ENGINE_STOPPED), EnUnaLinea(V.Texto));
    // a quien esperaba se le contesta al RETIRAR el motor; acabar el proceso (pedirle shutdown 1 s, esperarle 2 s, acabarlo) viene
    // detras: se le espera
    var Colgado := SeVa(Antes, 20, Dt);
    var Dicho := Apuntado('no sign of life');
    Check(Format('V2 ...el log dice por que lo paro, y el proceso colgado ya no esta (%.0f s despues)', [Dt]), (Dicho <> nil) and (Colgado = nil),
      Dice([Pids(Colgado), Junta(Dicho)]));
    Ok := Caliente(Dpr, H);
    var Ahora := LosDe(D);
    Check('V2 ...y la peticion REPETIDA arranca otro motor y contesta', Ok and (Ahora <> nil) and not Tienen(Ahora, Antes), Dice([Pids(Antes),
      Pids(Ahora), EnUnaLinea(H)]));
    // V2b - el motor colgado, con una ESCRITURA que no lee: abrir un fichero que no cabe en su tuberia. Esa peticion no tenia plazo
    // ninguno
    var D3 := Proyecto_('Tres');
    var Grande := D3 + '\Grande.pas';
    EscribeDos(Grande, 'unit Grande;'#10#10'interface'#10#10'implementation'#10#10 + string.Join(#10, CadaNumero(0, 3999, function(I: Integer): string
      begin
        Result := Format('// relleno %.6d para que no quepa en la tuberia', [I]);
      end)) + #10#10'end.'#10);
    var Ok3 := Caliente(D3 + '\Tres.dpr', H);
    var Motor3 := LosDe(D3);
    var Parado3 := (Length(Motor3) = 1) and Suspende(Motor3[0]);
    var NAntes := Length(Apuntado('no sign of life', 0));
    V := PideSuspendido(Grande, 0, 5);
    Check('V2b (preparacion) otro proyecto caliente con su motor suspendido', Ok3 and Parado3, Pids(Motor3));
    Check(Format('V2b a la peticion que se queda ESCRIBIENDOLE a un motor colgado (un fichero que no cabe en su tuberia) el servidor le ' +
      'contesta LSP-033 por si mismo (%.0f s): esa no tenia plazo', [V.Tardo]), Es(V.Texto, SR_LSP_ENGINE_STOPPED), EnUnaLinea(V.Texto));
    Colgado := SeVa(Motor3, 20, Dt);
    Check('V2b ...y el proceso colgado ya no esta, y el log lo dice otra vez', (Colgado = nil) and (Length(Apuntado('no sign of life', NAntes + 1)) >
      NAntes), 'sigue ' + Pids(Colgado));
    MuereAMitad;
  finally
    Acaba;
  end;
  // V4: el tope de motores: uno solo vivo (y sin barrendero de inactivos, que no se cruce)
  Lanza(['DELPHI_MCP_MAX_ENGINES=1', 'DELPHI_MCP_ENGINE_IDLE_MINUTES=0']);
  try
    var D4 := Proyecto_('Cuatro');
    var D5 := Proyecto_('Cinco');
    var Ok4 := Caliente(D4 + '\Cuatro.dpr', H);
    var M4 := LosDe(D4);
    Check('V4 (preparacion) el primer proyecto con su motor', Ok4 and (Length(M4) = 1), Pids(M4));
    var Ok5 := Caliente(D5 + '\Cinco.dpr', H);
    var Quedan := SeVa(M4, 20, Dt);
    var M5 := LosDe(D5);
    Check(Format('V4 con MaxEngines=1 el motor del segundo proyecto para el del primero, el menos usado (%.0f s): queda uno, el suyo', [Dt]),
      Ok5 and (Length(M5) = 1) and (Quedan = nil) and (Pids(LosMotores) = Pids(M5)), Dice([Pids(M4), Pids(Quedan), Pids(M5), Pids(LosMotores)]));
    var Dicho := Apuntado('MaxEngines=1 reached');
    Check('V4 ...y el log del servidor dice por que lo paro', Dicho <> nil, Junta(Dicho));
    var Ok4b := Caliente(D4 + '\Cuatro.dpr', H);
    var M4b := LosDe(D4);
    Check('V4 ...y volver al primero arranca OTRO motor y contesta', Ok4b and (Length(M4b) = 1) and not Tienen(M4b, M4) and
      (Length(LosMotores) = 1), Dice([Pids(M4), Pids(M4b), Pids(LosMotores)]));
  finally
    Acaba;
  end;
end;

initialization
  Apunta('motor_vida', 'test_motor_vida', TMotorVida);

end.
