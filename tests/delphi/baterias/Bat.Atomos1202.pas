unit Bat.Atomos1202;

{ Lo que matamos, lo limpiamos (1.20.2, 18-oct-2026): un proceso VCL/FMX
  muerto sin finalizar deja sus atomos globales (Vcl.Controls, Vcl.Dialogs,
  FMX.Platform.Win) en la tabla de la sesion, 16384 para todos los procesos;
  llena, Windows no arranca ningun proceso mas (0xC0000142). Esa noche cayeron
  195 baterias y la maquina entera: 3.894 servidores de bateria matados con
  proc.kill() y ~1.000 renderizadores muertos por plazo. Aqui se mide que ya no
  dejan nada:

    A. el renderizador que se mata a si mismo por su plazo (--timeout 1) limpia
       antes lo suyo (BorraAtomosPropios, Lsp.AtomosRtl). El CONTROL: el mismo
       renderizador matado desde fuera a medio cargar SI deja atomos (asi se sabe
       que la medida ve una fuga), y la bateria los recoge: son basura suya.
    B. un servidor HTTP de bateria se PARA con proc.kill() (mc.ServidorHttp:
       CTRL_BREAK, salida limpia con codigo 0) sin dejar atomos; por stdio,
       cierra() y mata() tampoco (mata() mataba a pelo: 3 atomos por servidor
       en 62 sitios de tests/, medido el 19-oct-2026). Lo que el arnes mata de
       verdad, lo recoge (mc.atomos_rtl_recoge: A4 lo usa con el control).
    C. con la CPU llena (la pone la bateria), un servidor recien arrancado se
       para sin colgarse y casi siempre en menos de 4 s: su generador de tablas, a prioridad baja, no la
       retiene (Lsp.DesignerMetaGen le sube la prioridad al cerrar), y una
       conexion que se cruza con la parada tampoco: la del HTTP tiene un plazo
       de 3 s (V58 de la 1.23; Indy la esperaba sin limite).

    D. el vigia de run_all (mc.VigiaDeAjenos) distingue el atomo que deja un programa de FUERA del que deja uno de
       la suite: solo perdona el primero (1.37: la puerta, roja dos veces con 0 fallos por programas de otros)

  (El plazo del servidor sobre un renderizador colgado - 75 s - no se provoca
  aqui: lo cubren la prueba DUnitX de Lsp.AtomosRtl y la regla de test_paisaje
  "lo que matamos, lo limpiamos".)

  De tests\python\test_atomos_1202.py. }

interface

implementation

uses
  System.Math, System.Generics.Collections, Bat.Maquina, Bat.Handles, Bat.Atomos, Lsp.AtomosRtl, System.SysUtils, Winapi.Windows, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  LANZA = '''
    import subprocess,sys
    p = subprocess.Popen(sys.argv[1:], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print(p.pid, flush=True)
    sys.stdin.read()

    ''';

type
  TAtomos1202 = class(TPrueba)
  strict private
    Fmx, Render: string;
    function Dejados(const AAntes: TArray<string>): string;
    function Suyos(APid: Integer; const AAntes: TArray<string>): string;
    procedure ElVigiaDelRenderizador;
    procedure DeQuienEs;
    procedure LasParadas;
    procedure ConLaCpuLlena;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TAtomos1202.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ Lo que deja cada paso se mide por NOMBRES nuevos de procesos muertos, no por la cuenta: un atomo viejo de la tabla cambia de 'vivo' a
  'muerto' cuando acaba el hilo ajeno que reutilizaba su id. '' si nada. }
function TAtomos1202.Dejados(const AAntes: TArray<string>): string;
begin
  Result := Junta(AtomosDejados(AAntes));
end;

{ Los NUEVOS que llevan ese pid por su nombre exacto. }
function TAtomos1202.Suyos(APid: Integer; const AAntes: TArray<string>): string;
begin
  Result := Junta(Menos(AtomosDe(APid, 0), AAntes));
end;

{ A. El vigia del renderizador limpia lo suyo antes de matarse. }
procedure TAtomos1202.ElVigiaDelRenderizador;
begin
  var Antes := NombresDeAtomos;
  var S := Ejecuta([Render, '--path', Fmx, '--out', Jaula + '\a.png', '--timeout', '1']);
  Check('A1 renderizador con --timeout 1: lo mata su vigia (rc 3) y lo dice', (S.Codigo = 3) and S.Texto.Contains('ERROR='),
    Dice([S.Codigo, Cola(S.Texto, 200)]));
  Check('A2 ...y no deja ni un atomo del RTL de proceso muerto', Dejados(Antes) = '', Dejados(Antes));
  // el CONTROL: matado desde fuera, sin pasar por su vigia, SI deja atomos
  Antes := NombresDeAtomos;
  var P := TPrograma.Create(Format('"%s" --path "%s" --out "%s\b.png" --timeout 60000', [Render, Fmx, Jaula]));
  try
    var Tid := 0;
    var Fin := Segundos + 10;
    // hasta que haya registrado los suyos (FIREMONKEY<pid>_<tid>, al arrancar FMX)
    while (Segundos < Fin) and (Tid = 0) do
    begin
      Tid := HiloPrincipal(P.Pid);
      if (Tid <> 0) and not Junta(AtomosDe(P.Pid, Tid)).Contains('FIREMONKEY') then
      begin
        Tid := 0;
        Sleep(20);
      end;
    end;
    // a lo bruto y SIN recoger (P.Mata y MataAlHijo recogen): eso es lo que se mide. Y a que muera su hilo principal: el proceso se
    // senala antes de que el hilo deje de contestar que sigue
    var H := OpenProcess(PROCESS_TERMINATE or SYNCHRONIZE, False, P.Pid);
    TerminateProcess(H, 1);
    WaitForSingleObject(H, 10000);
    CloseHandle(H);
    Fin := Segundos + 5;
    while (Dejados(Antes) = '') and (Segundos < Fin) do
      Sleep(50);
    var Suyos_ := Junta(AtomosDe(P.Pid, Tid));
    Check('A3 control: el mismo renderizador matado desde fuera deja sus atomos (la medida ve una fuga)', (Tid <> 0) and (Dejados(Antes) <> '') and
      Suyos_.Contains('FIREMONKEY'), Dice([Suyos_, Dejados(Antes)]));
    // son basura de esta bateria: se recogen por su pid y su hilo
    var Recogidos := BorraAtomosDeProceso(P.Pid, Tid);
    Check('A4 ...y la bateria recoge lo que dejo su control (mc.atomos_rtl_recoge)', (Recogidos > 0) and (Dejados(Antes) = ''), Dice([Recogidos,
      Suyos_, Dejados(Antes)]));
  finally
    P.Free;
  end;
end;

{ D. De quien es un atomo: de la suite (desciende de su raiz) o de fuera. La suite de mentira es un cmd; lo que lanza ESTE, que ya
  estaba y no desciende de el, es de fuera. }
procedure TAtomos1202.DeQuienEs;

  { Ese servidor, vivo un momento y matado a pelo: lo que dejo. }
  function Deja(APid: Integer; const AAntes: TArray<string>; out ATid: Integer): TArray<string>;
  begin
    ATid := 0;
    var Hasta := Segundos + 15;
    while (Segundos < Hasta) and ((ATid = 0) or (Menos(AtomosDe(APid, ATid), AAntes) = nil)) do
    begin
      ATid := HiloPrincipal(APid);
      Sleep(20);
    end;
    Sleep(1500); // varias miradas del vigia, con el vivo
    var H := OpenProcess(PROCESS_TERMINATE or SYNCHRONIZE, False, APid);
    TerminateProcess(H, 1);
    WaitForSingleObject(H, 10000);
    CloseHandle(H);
    Hasta := Segundos + 5;
    repeat
      Sleep(50);
      Result := AtomosDejados(AAntes);
    until (Result <> nil) or (Segundos > Hasta);
  end;

var
  Tid: Integer;
begin
  // (el servidor por stdio: con su entrada abierta se queda hasta que lo matan). La entrada, de un ping que no acaba
  var Suite := TPrograma.Create(Format('cmd.exe /c "ping -n 120 127.0.0.1 | "%s" --readonly"', [Exe]));
  var Vigia := TVigiaDeAjenos.Create(Suite.Pid);
  try
    var Antes := NombresDeAtomos;
    var Suyo: TArray<Integer> := nil;
    var Hasta := Segundos + 15;
    while (Suyo = nil) and (Segundos < Hasta) do
    begin
      Suyo := DescendientesDe(Suite.Pid, ExtractFileName(Exe));
      Sleep(20);
    end;
    Exige(Suyo <> nil, 'la suite de mentira no ha lanzado su servidor');
    var Nuestros := Deja(Suyo[0], Antes, Tid);
    Check('D1 el atomo que deja un nieto de la suite, matado, es SUYO: cuenta', (Nuestros <> nil) and Iguales(Vigia.SoloNuestros(Nuestros),
      Nuestros), Dice([Junta(Nuestros), Vigia.LosDeFuera]));
    BorraAtomosDeProceso(Suyo[0], Tid);
    Antes := NombresDeAtomos;
    Arranca([], 60, '', '', 'de-fuera');
    var DeFuera := (Srv as TStdio).Pid;
    var Ajenos := Deja(DeFuera, Antes, Tid);
    var Es_ := Ajenos <> nil;
    for var N in Ajenos do
      Es_ := Es_ and SameText(Vigia.DeFuera(N), ExtractFileName(Exe));
    Check('D2 el que deja un programa de fuera, visto vivo, no: y dice cual era (ROJO: la puerta de la 1.37)', Es_ and
      (Vigia.SoloNuestros(Ajenos) = nil), Dice([Junta(Ajenos), Vigia.LosDeFuera]));
    BorraAtomosDeProceso(DeFuera, Tid);
    Cierra(Srv);
    Vigia.Para;
    Check('D3 uno que no se vio nunca vivo cuenta como de la suite (en la duda, nuestro)', Iguales(Vigia.SoloNuestros(['Delphi0FFFFFF0']),
      ['Delphi0FFFFFF0']), Vigia.LosDeFuera);
  finally
    Vigia.Free;
    for var P in DescendientesDe(Suite.Pid, 'PING.EXE') do
      MataAlHijo(P);
    Suite.Free;
  end;
end;

{ B. Un servidor de bateria se PARA, no se mata. }
procedure TAtomos1202.LasParadas;
begin
  var Antes := NombresDeAtomos;
  var ErrB := Base + '\b1.salida.txt';
  var Proc := ArrancaHttp(PuertoLibre, ['DELPHI_MCP_ROOTS=' + Jaula], '', False, ErrB);
  var Pid: Integer := Proc.Pid;
  var T0 := Segundos;
  Para(Proc);
  var Dt := Segundos - T0;
  // (con que codigo sale) 1 es lo que deja la RTL tras una excepcion sin manejar: salio una vez en un run_all el 7-nov-2026
  Check('B1 proc.kill() de un servidor HTTP de bateria lo PARA: sale limpio (codigo 0), antes del plazo', (UltimaParada = 0) and
    (Dt < PLAZO_PARADA), Dice([UltimaParada, Format('%.1f s', [Dt]), Cola(BytesDe(ErrB), 800)]));
  Check('B2 ...sin dejar sus atomos (Delphi<pid> incluido)', (Dejados(Antes) = '') and (Suyos(Pid, Antes) = ''), Dice([Dejados(Antes),
    Suyos(Pid, Antes)]));
  Antes := NombresDeAtomos;
  Arranca([], 60, '', '', 'atomos');
  Pid := (Srv as TStdio).Pid;
  T0 := Segundos;
  Cierra(Srv);
  Dt := Segundos - T0;
  Check('B3 cierra() de un servidor stdio: salida limpia (codigo 0) y sin atomos', (UltimaParada = 0) and (Dt < PLAZO_PARADA) and
    (Dejados(Antes) = '') and (Suyos(Pid, Antes) = ''), Dice([UltimaParada, Format('%.1f s', [Dt]), Dejados(Antes), Suyos(Pid, Antes)]));
  // (en Python hay tres mas: mata(), que aqui es lo mismo que cerrar, y un servidor lanzado sin consola, que este arnes no tiene: a ese
  // no le llega el aviso de parar, y su kill se llamaba a si mismo)
end;

{ C. La parada no espera a un hilo hambriento: el generador de tablas va con la prioridad mas baja y, con la CPU llena, no le llegaba
  tiempo ni para ver que se cerraba; la finalizacion de Lsp.DesignerMetaGen lo esperaba sus 5 s enteros (medido: 5,3 s con la CPU
  llena, 13 de 13). Ahora le sube la prioridad al cerrar. }
procedure TAtomos1202.ConLaCpuLlena;
var
  Basta: Boolean;
begin
  Basta := False;
  var Quemadores := EnHilos(2 * CPUCount, procedure(I: Integer)
    begin
      while not Basta do
        ;
    end);
  for var Q in Quemadores do
    Q.Start;
  var Tiempos: TArray<Double> := nil;
  var Limpias := True;
  try
    for var N := 1 to 3 do
    begin
      var Proc := ArrancaHttp(PuertoLibre, ['DELPHI_MCP_ROOTS=' + Jaula]);
      var T0 := Segundos;
      Para(Proc);
      Tiempos := Tiempos + [Segundos - T0];
      Limpias := Limpias and (UltimaParada = 0) and (Tiempos[High(Tiempos)] < PLAZO_PARADA);
    end;
  finally
    Basta := True;
    for var Q in Quemadores do
      Q.Espera(10);
  end;
  // (V58 de la 1.23) el umbral era 2 s, y 1 de cada ~15 paradas lo pasaba. Con la CPU llena aun hay paradas de 6 a 10 s, 6 de 120 (V59):
  // ninguna se cuelga y la MEDIANA sigue cazando el hilo de las tablas, que retenia CADA parada. Los dos limites, de lo que dicen el
  // arnes y el fuente: colgada es la que el arnes no ve salir en su plazo (la mata, y su codigo ya no es 0), y la mediana tiene que
  // quedar por debajo de lo que la finalizacion espera al hilo de las tablas
  var EsperaHilo := EnteroDelFuente('Server/Lsp.DesignerMetaGen.pas', 'ESPERA_HILO_TABLAS_MS') / 1000;
  TArray.Sort<Double>(Tiempos);
  Check(Format('C1 con la CPU llena, proc.kill() de un servidor recien arrancado sale limpio: ninguna se cuelga (menos de %d s, el plazo del ' +
    'arnes) y la mediana, menos de los %g s que se esperaba al hilo de las tablas (antes 5,3 cada una)', [PLAZO_PARADA, EsperaHilo],
    TFormatSettings.Invariant), Limpias and (Tiempos[1] < EsperaHilo), Format('%.1f %.1f %.1f', [Tiempos[0], Tiempos[1], Tiempos[2]]));
end;

procedure TAtomos1202.Mide;
begin
  // sin paquetes del IDE: el exe solo ya registra los suyos al arrancar
  Fmx := Jaula + '\Uno.fmx';
  EscribeDos(Fmx, 'object FormUno: TForm'#10'  ClientHeight = 100'#10'  ClientWidth = 200'#10'  object Label1: TLabel'#10'    Text = ''x'''#10 +
    '  end'#10'end'#10);
  Render := ExtractFileDir(Exe) + '\DelphiFormRenderFmx.exe';
  ElVigiaDelRenderizador;
  DeQuienEs;
  LasParadas;
  ConLaCpuLlena;
end;

initialization
  Apunta('atomos_1202', 'atomos battery', TAtomos1202);

end.
