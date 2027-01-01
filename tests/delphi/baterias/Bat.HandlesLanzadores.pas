unit Bat.HandlesLanzadores;

{ Medida de herencia: runner build/git y lanzador remoto Windows.
  Solo inspecciona procesos de la fixture. Un evento propio heredable sirve
  de testigo para McpRunJob; el vigia debe conservar el RC real del programa.

  De tests\python\test_handles_lanzadores.py. }

interface

implementation

uses
  System.Generics.Collections, Bat.Handles, Bat.Maquina, Bat.Ide, System.SysUtils, Winapi.Windows, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  THandlesLanzadores = class(TPrueba)
  strict private
    P: TServidorHttp;
    Port: Integer;
    function Mira(Cli: TCliente; const Tool: string; const Args: TJson; const Proceso: string; out AMedidos, AConElPuerto: Integer): string;
  public
    procedure Mide; override;
  end;

{ La llamada, y mientras dura, los procesos de ese nombre que arranca el servidor: cuantos se han podido mirar, y cuantos se
  llevaron su socket. }
function THandlesLanzadores.Mira(Cli: TCliente; const Tool: string; const Args: TJson; const Proceso: string;
  out AMedidos, AConElPuerto: Integer): string;
var
  Seen: TArray<Integer>;
  R: string;
begin
  AMedidos := 0;
  AConElPuerto := 0;
  Seen := nil;
  R := 'sin respuesta';
  var T := EnHilo(procedure
    begin
      R := Cli.Call(Tool, Con(Args, []), 600);
    end);
  T.Start;
  var Deadline := Segundos + 120;
  while T.Vivo and (Segundos < Deadline) do
  begin
    for var Pid in DescendientesDe(P.Pid, Proceso) do
      if TArray.IndexOf<Integer>(Seen, Pid) < 0 then
      try
        Inc(AConElPuerto, Ord(HeredaElPuerto(Pid, Port)));
        Inc(AMedidos);
        Seen := Seen + [Pid];
      except
        // el hijo pudo acabar entre ambas lecturas
      end;
    Sleep(2);
  end;
  T.Espera(600);
  Result := R;
end;

procedure THandlesLanzadores.Mide;
var
  Sec: TSecurityAttributes;
  Vistos, Malos, DirectPid, JobPid, ChildPid: Integer;
begin
  Port := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', Format('[Server]'#10'BindIP=127.0.0.1'#10'Port=%d'#10'[Workspace.Probe]'#10 +
    'Token=fixture-handles'#10'Roots=%s'#10, [Port, Jaula]));
  P := ArrancaHttp(Port);
  var Cli: TCliente := Cliente(Port, 'fixture-handles', 600, 'handles-lanzadores');
  Check('R1 fixture: se ve SU listener heredable', HeredaElPuerto(P.Pid, Port));
  var Project := Jaula + '\Probe';
  var R := Cli.Call('delphi_create', ['kind', 'project-console', 'name', 'Probe', 'dir', Project]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  R := Mira(Cli, 'delphi_build', Dic(['project', Project + '\Probe.dproj', 'platform', 'Win64']), 'MSBuild.exe', Vistos, Malos);
  Check('R2 build positivo: compilacion correcta y proceso medido', TJson.De(R)['success'].Si and (Vistos > 0), Copy(R, 1, 400));
  Check('R3 MSBuild no recibe sockets HTTP', (Vistos > 0) and (Malos = 0), Dice([Vistos, Malos]));
  var ElRepo := Jaula + '\git';
  CreaCarpeta(ElRepo);
  Cli.Call('delphi_git', ['repo', ElRepo, 'command', 'init']);
  for var I := 0 to 11999 do
    EscribeDos(ElRepo + Format('\fixture-%.5d.txt', [I]), 'fixture'#10);
  for var Attempt := 1 to 3 do
  begin
    // 1.19.0: sin args; los ficheros estan en la raiz, asi que status ya los lista uno a uno
    R := Mira(Cli, 'delphi_git', Dic(['repo', ElRepo, 'command', 'status']), 'git.exe', Vistos, Malos);
    if Vistos > 0 then
      Break;
  end;
  Check('R4 git positivo: status correcto y proceso medido', not Fallo(R) and R.Contains('fixture-') and (Vistos > 0), Copy(R, 1, 400));
  Check('R5 git no recibe sockets HTTP', (Vistos > 0) and (Malos = 0), Dice([Vistos, Malos]));
  // el programa "remoto": lo que en Python es su interprete con un guion
  var Remote := Base + '\remote';
  CreaCarpeta(Remote);
  var App := Remote + '\Probe.exe';
  CopiaFichero(UnPrograma(Cli, Jaula + '\ElRemoto', 'ElRemoto', '''
    program ElRemoto;
    {$APPTYPE CONSOLE}
    uses
      System.SysUtils;
    begin
      Writeln('fixture viva');
      Flush(Output);
      Sleep(3000);
      Halt(17);
    end.
    '''), App);
  // El mismo evento atraviesa SOLO el primer lanzamiento, autorizado por lista.
  Sec.nLength := SizeOf(Sec);
  Sec.lpSecurityDescriptor := nil;
  Sec.bInheritHandle := True;
  var Name := 'McpHandles' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', '');
  var Event := CreateEvent(@Sec, True, True, PChar('Local\' + Name));
  Win32Check(Event <> 0);
  var Direct: THandle := 0;
  var Job: THandle := 0;
  ChildPid := 0;
  try
    Direct := LanzaHeredando('"' + App + '"', Event, DirectPid);
    Check('R6 control positivo: el evento propio llega cuando se pide', TieneElEvento(DirectPid, Name));
    // esperar a la sonda no es la medida (R6 ya se midio): con carga, 10 s no bastaron y la bateria se corto antes de R7-R9
    // (run_all del 5-oct y del 7-oct-2026)
    WaitForSingleObject(Direct, 60000);
    // (revisor de baterias, 18-oct-2026) el que se ENTREGA (node\, el que copia install-runner), no el compilado de src\ (hoy
    // iguales byte a byte)
    var Launcher := Remote + '\run-1234.exe';
    CopiaFichero(BinarioDelNodo('McpRunJob.exe'), Launcher);
    // la salida y el pid, en la HERMANA de su carpeta (W16 de la 1.35: CarpetaDeLosTrabajos)
    var Sale := Remote + '.jobs\1234.out';
    var Pidfile := Remote + '.jobs\1234.pid';
    // la tercera linea, los ms que el lanzador espera al programa (Q2 de la 1.40)
    EscribeDos(Remote + '\run-1234.job', 'Probe.exe'#10'1234.out'#10'60000'#10 + Remote + '\fixture.py'#10);
    Job := LanzaHeredando('"' + Launcher + '"', Event, JobPid);
    // 60 s como R6: con el run_all entero 10 no bastaron (P1-L5 de la 1.18.0); lo que se mide es que arranque. El .pid existe
    // ANTES de estar escrito: el lanzador lo tiene abierto o aun vacio; se reintenta hasta leer un numero
    var Deadline := Segundos + 60;
    while (ChildPid = 0) and (Segundos < Deadline) do
    begin
      try
        ChildPid := StrToIntDef(BytesDe(Pidfile).Trim, 0);
      except
        ChildPid := 0;
      end;
      if ChildPid = 0 then
        Sleep(10);
    end;
    Check('R7 fixture: McpRunJob arranca el programa nativo', ChildPid <> 0);
    if ChildPid <> 0 then
      Check('R8 programa remoto no recibe el evento ajeno', not TieneElEvento(ChildPid, Name));
    WaitForSingleObject(Job, 60000);
    var Text := BytesDe(Sale);
    Check('R10 el lanzador vuelve con la salida YA rematada: quien lo espera no sondea', Text.Contains('___RC=17'), Text);
    Deadline := Segundos + 15;
    while (Segundos < Deadline) and not Text.Contains('___RC=') do
    begin
      Sleep(20);
      Text := BytesDe(Sale);
    end;
    Check('R9 el vigia espera el programa y conserva su RC=17', Text.Contains('___RC=17'), Text);
  finally
    // los que esta bateria ha arrancado, por su handle; el del lanzador, por el pid que el mismo dejo escrito
    if Direct <> 0 then
    begin
      if WaitForSingleObject(Direct, 0) = WAIT_TIMEOUT then
        MataAlHijo(DirectPid);
      CloseHandle(Direct);
    end;
    if Job <> 0 then
    begin
      if WaitForSingleObject(Job, 0) = WAIT_TIMEOUT then
        MataAlHijo(JobPid);
      CloseHandle(Job);
    end;
    if (ChildPid <> 0) and PidVivo(ChildPid) then
      MataAlHijo(ChildPid);
    CloseHandle(Event);
  end;
end;

initialization
  Apunta('handles_lanzadores', 'handles de los lanzadores', THandlesLanzadores);

end.
