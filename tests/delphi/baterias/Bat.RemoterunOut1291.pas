unit Bat.RemoterunOut1291;

{ RUN-023 de Hermes (9-nov, 1.29.1): la salida de remote-run en la respuesta es su COLA (las ultimas 400
lineas, V80), y la de un programa que escribe su veredicto en la CABEZA (el -mapa de su arnes, ~412 lineas)
se perdia sin vuelta atras: la salida leida se borra del destino. Ahora remote-run y output toman out=, un
.txt/.log de la jaula donde va ENTERO lo que escribio el programa, con sus bytes y sin las dos lineas del
lanzador (___ENV y ___RC): RUN-028, y la respuesta lo nombra en vez de traer la cola.

Sin PAServer: el banco de test_cola_salida_1231 (paclient_stub.py arranca el lanzador de verdad sobre una
carpeta local que hace de destino).

  O1  remote-run de 5000 lineas con out=: el fichero las trae TODAS, la primera tambien (ROJO contra la
      1.29.1 sin out=: "out" no va con remote-run); lines y size, RUN-028, y sin la cola en la respuesta
  O2  ...sin las lineas del lanzador, y con los bytes del programa (sus CRLF)
  O3  un programa que sigue al acabar el plazo: no se escribe nada aun, RUN-030; output con out= mientras
      sigue escribe lo que lleva (RUN-029) y, al acabar, todo (RUN-028); y la salida ya no esta en el destino
  O4  out= que no acaba en .txt/.log: PAS-077 y no se lanza nada
  O5  out= fuera de la jaula: negado y nada escrito fuera
  O6  out= con kill: no va con el comando
  O7  control: sin out=, la cola de siempre (RUN-023, que ahora dice como quedarse con todo)
  O9  (Hermes, 10-nov) un remote-run cuyo programa termino lo dice (stillRunning=false, como output): con
      durationMs igual al plazo no se sabia si el plazo corto
  O8  (Hermes, 10-nov) RUN-023 cuenta los bytes del PROGRAMA, los mismos que el size del fichero de O1
      (contaba el fichero del destino, con las dos lineas del lanzador: 12527 frente a 12508)

Y lo que encontro el revisor del paisaje del 10-nov en este codigo (R1-R11 de cierre-final-1-29-1):
  O10 (R1, R3) 64 MB de salida con out=: el pico de memoria privada del servidor sube menos de 32 MB (ROJO: la
      leia entera, la copiaba y la pasaba a UTF-16), el fichero las trae todas (el camino GRANDE: la cabeza
      es solo la linea del entorno) y lines/size cuadran con el fichero
  O5b (R11) out= que se LEE pero no se escribe (DELPHI_MCP_READONLY_PATHS): lo niega la puerta de ESCRIBIR
      antes de lanzar (O5 lo negaba el suelo, la puerta de leer, y quitar VolcadoDenegado no lo ponia rojo)
  O11 (R2) kill no dice stillRunning: el de RemoteRun era el del AYUDANTE que mata, tambien si no pudo
  O12 (R5) un lanzador que falla (el binario no es nativo): nada al out= (RUN-031), el "error" lo dice y la
      salida no se queda en el destino (ROJO: escribia el texto del lanzador en el fichero)
  O13 (R7) los output con out= de O3 sobre un programa vivo no dejan copias en la papelera: lo nuevo solo
      anade a lo que habia (ROJO: una copia entera por llamada)
  O14 (R11) RUN-032 de verdad: el out= pasa a ser una CARPETA mientras corre; no se escribe, la salida se queda
      en el destino y output con un out= valido la recupera entera
  O15 (R4) dos output del mismo trabajo a la vez (HTTP): ningun fichero a medias ni RUN-033; cada uno entero,
      RUN-018 (el otro ya la leyo) o SYS-043 (el otro escribe en ese proyecto: la operacion en curso de R3 ya
      para la carrera; la bajada por llamada es la segunda barrera)

Uso:  python tests/python/test_remoterun_out_1291.py [ruta-a-DelphiLspMcp.exe]

  De tests\python\test_remoterun_out_1291.py. }

interface

implementation

uses
  Bat.Ide, Bat.Maquina, System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PROFILE = 'perfil';
  PROJNAME = 'Saluda';

type
  TRemoterunOut1291 = class(TPrueba)
  strict private
    Scratch, Salidas, Soloro, Dproj, DprojRoto: string;
    Env: TArray<string>;
    Tamano: string; // lo que ocupa la salida de muchas.py, segun O1
    function Corre_(const AGuion: string; const AOut: string = ''; APlazoMs: Integer = 60000; ARoto: Boolean = False; ACliente: TCliente = nil): string;
    function Salida(const AJob: string; const AOut: string = ''; ARoto: Boolean = False): string;
    procedure Retenida(AHace: TProc);
    procedure Prepara;
    procedure ElFichero;
    procedure ElQueSigue;
    procedure LasNegativas;
    procedure LaCola;
    procedure MatarYFallar;
    procedure LaCarpeta;
    procedure LosSesentaYCuatro;
    procedure DosALaVez;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRemoterunOut1291.SitioDelExe: string;
begin
  Result := 'server';
end;

function TRemoterunOut1291.Corre_(const AGuion, AOut: string; APlazoMs: Integer; ARoto: Boolean; ACliente: TCliente): string;
begin
  var Args := Obj(['command', 'remote-run', 'name', PROFILE, 'project', if ARoto then DprojRoto else Dproj, 'exe', if ARoto then 'Roto.exe' else
    PROJNAME + '.exe', 'args', AGuion, 'timeoutms', APlazoMs]);
  if AOut <> '' then
    Anade(Args, ['out', AOut]);
  Result := (if ACliente <> nil then ACliente else Srv).Call('delphi_paserver', Args, 300);
end;

function TRemoterunOut1291.Salida(const AJob, AOut: string; ARoto: Boolean): string;
begin
  var Args := Obj(['command', 'output', 'name', PROFILE, 'project', if ARoto then DprojRoto else Dproj, 'job', AJob]);
  if AOut <> '' then
    Anade(Args, ['out', AOut]);
  Result := Llama('delphi_paserver', Args, 120);
end;

{ Mientras dura, el paclient de mentira deja el programa corriendo y vuelve. }
procedure TRemoterunOut1291.Retenida(AHace: TProc);
begin
  EscribeCrudo(Scratch + '\_espera', '1');
  try
    AHace();
  finally
    Borra(Scratch + '\_espera');
  end;
end;

{ La respuesta sin su salida, para el detalle de un check. }
function SinSalida(const R: string): string;
begin
  var J := TJson.De(R);
  if not J.Hay then
    Exit(Copy(R, 1, 400));
  Result := '';
  for var K in J.Textos do
    if K <> 'output' then
      Result := Result + K + '=' + Copy(J[K].Txt, 1, 160) + ' ';
end;

procedure TRemoterunOut1291.Prepara;
begin
  var Serverdir := ExtractFileDir(Exe);
  Scratch := Base + '\scratch';
  Salidas := Base + '\salidas';
  Soloro := Base + '\solo_lectura';
  Dproj := Base + '\proj\' + PROJNAME + '.dproj';
  DprojRoto := Base + '\proj\Roto.dproj';
  for var D in [Scratch + '\' + PROJNAME, Scratch + '\Roto', Salidas, Soloro, Base + '\proj'] do
    CreaCarpeta(D);
  EscribeCrudo(Dproj, '<Project/>');
  EscribeCrudo(DprojRoto, '<Project/>');
  // un proyecto cuyo binario NO es nativo: el lanzador lo dice y no corre nada (O12)
  EscribeCrudo(Scratch + '\Roto\Roto.exe', 'esto no es un ejecutable'#10);
  Env := ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_PACLIENT=' + PaclientFalso, 'MCP_STUB_SCRATCH=' + Scratch, 'MCP_STUB_RUNJOB_EXE=' +
    NodoJunto(Serverdir), 'DELPHI_MCP_ALLOW_REMOTE_RUN=1', 'DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Dproj + ';' + DprojRoto,
    'DELPHI_MCP_READONLY_PATHS=' + Soloro, 'APPDATA=' + AppdataPerfil(Base, PROFILE, '127.0.0.1'), 'DELPHI_MCP_REMOTE_HOSTS=127.0.0.1'];
  Arranca(Env, 120, '', '', 'out1291');
  // el "binario desplegado", que hace lo que le dice su argumento
  CopiaFichero(UnPrograma(Srv, Base + '\elprograma', PROJNAME, '''
    program Saluda;
    {$APPTYPE CONSOLE}
    uses
      System.SysUtils;
    begin
      var Que := ParamStr(1);
      if Que = 'muchas.py' then
        for var I := 1 to 5000 do
          Writeln(Format('linea %.5d', [I]))
      else if Que = 'pocas.py' then
        Writeln('uno'#13#10'dos'#13#10'tres')
      else if Que = 'tarde.py' then
      begin
        Writeln('antes del plazo');
        Flush(Output);
        Sleep(6000);
        for var I := 1 to 5000 do
          Writeln(Format('tarde %.5d', [I]));
      end
      else if Que = 'enorme.py' then
      begin
        for var I := 1 to 64 * 1024 do
          Writeln(StringOfChar('x', 1023));
        Writeln('ULTIMA-LINEA');
      end
      else if Que = 'dormido.py' then
      begin
        Sleep(4000);
        Writeln('desperte');
      end
      else if Que = 'largo.py' then
      begin
        Writeln('empiezo');
        Flush(Output);
        Sleep(60000);
      end
      else if Que = 'etiqueta.py' then
      begin
        // O16: un programa que HABLA como el servidor (el nodo del escritorio por remote-run escribe [NODE-015 DENIED])
        Writeln('[ABC-001 DENIED] un programa que habla como el servidor');
        Writeln('segunda linea');
        Halt(3);
      end;
    end.
    '''), Scratch + '\' + PROJNAME + '\' + PROJNAME + '.exe');
end;

procedure TRemoterunOut1291.ElFichero;
begin
  // O1 / O2
  var F1 := Salidas + '\muchas.txt';
  var R := Corre_('muchas.py', F1);
  var J := TJson.De(R);
  var B := BytesDe(F1);
  var Ls := Lineas(B);
  Check('O1 remote-run con out=: el fichero trae las 5000 lineas, la PRIMERA tambien (ROJO: out no iba)', (Length(Ls) = 5000) and
    (Ls[0] = 'linea 00001') and (Ls[4999] = 'linea 05000'), Dice([Length(Ls), Copy(R, 1, 300)]));
  Check('O1 ...lines y size del fichero, RUN-028, y sin la cola en la respuesta', (J['lines'].Num = 5000) and (B <> '') and
    (J['size'].Num = Length(B)) and (ExtractFileName(J['logfile'].Txt) = 'muchas.txt') and Es(J['logfileNote'].Txt, SN_REMOTERUN_LOGFILE) and
    not J.Trae('output') and (J['exitCode'].Num = 0), SinSalida(R));
  Check('O2 ...sin las lineas del lanzador (___ENV, ___RC)', (B <> '') and not B.Contains('___ENV') and not B.Contains('___RC'), Copy(B, 1, 80));
  Tamano := J['size'].Txt;
  Check('O9 un remote-run cuyo programa termino lo dice: stillRunning=false, como output (ROJO: solo si seguia)', J['stillRunning'].No and
    (J['exitCode'].Num = 0), SinSalida(R));
  var F2 := Salidas + '\pocas.log';
  R := Corre_('pocas.py', F2);
  Check('O2 ...con los bytes del programa, su salto final incluido', BytesDe(F2) = 'uno'#13#10'dos'#13#10'tres'#13#10, Dice([BytesDe(F2),
    SinSalida(R)]));
end;

procedure TRemoterunOut1291.ElQueSigue;
var
  R, Vivo, VivoFich, Fin, FinFich: string;
begin
  // O3
  var F3 := Salidas + '\tarde.txt';
  Retenida(procedure
    begin
      R := Corre_('tarde.py', F3, 2000);
    end);
  var J := TJson.De(R);
  var Job := J['jobId'].Txt;
  Check('O3 un programa que sigue al acabar el plazo: nada escrito aun y RUN-030', J['stillRunning'].Si and (Job <> '') and not Existe(F3) and
    Es(J['logfileNote'].Txt, SN_REMOTERUN_OUT_PENDIENTE), SinSalida(R));
  var Hasta := Segundos + 90;
  while (Fin = '') and (Segundos < Hasta) do
  begin
    Sleep(1000);
    R := Salida(Job, F3);
    J := TJson.De(R);
    if J['stillRunning'].Si and (Vivo = '') then
    begin
      Vivo := R;
      VivoFich := BytesDe(F3);
    end;
    if J['stillRunning'].No then
    begin
      Fin := R;
      FinFich := BytesDe(F3);
    end;
  end;
  Check('O3 ...output con out= mientras sigue: lo que lleva escrito y RUN-029', VivoFich.StartsWith('antes del plazo') and
    Es(TJson.De(Vivo)['logfileNote'].Txt, SN_REMOTERUN_LOGFILE_VIVO), Dice([SinSalida(Vivo), Copy(VivoFich, 1, 60)]));
  var Lt := Lineas(FinFich);
  Check('O3 ...y al acabar, TODO (la cabeza y el final) con RUN-028', (Length(Lt) = 5001) and (Lt[0] = 'antes del plazo') and
    (Lt[5000] = 'tarde 05000') and Es(TJson.De(Fin)['logfileNote'].Txt, SN_REMOTERUN_LOGFILE) and not TJson.De(Fin).Trae('output'),
    Dice([SinSalida(Fin), Length(Lt)]));
  R := Salida(Job);
  Check('O3 ...y la salida ya no esta en el destino (leida entera, se borra: RUN-018)', Es(R, SR_REMOTERUN_NO_OUTPUT_FMT), Copy(R, 1, 300));
  // O6
  R := Llama('delphi_paserver', ['command', 'kill', 'name', PROFILE, 'project', Dproj, 'job', Job, 'out', Salidas + '\kill.txt'], 60);
  Check('O6 out= con kill: no va con el comando', Es(R, SR_PASERVER_NO_VA_CON_COMANDO_FMT) and R.Contains('out'), Copy(R, 1, 300));
  // O13 (R7): lo de O3, mirado en la papelera
  var Copias_ := LosQue(Debajo(Salidas + '\' + PAPELERA), function(const F: string): Boolean
    begin
      Result := ExtractFileName(F).StartsWith('tarde.txt');
    end);
  Check('O13 output con out= sobre un programa vivo: ninguna copia en la papelera, lo nuevo solo anadia (ROJO: una copia entera por llamada)',
    Copias_ = nil, Junta(Copias_));
end;

procedure TRemoterunOut1291.LasNegativas;

  { Negado sin lanzar nada: ni trabajo, ni fichero. }
  function SinLanzar(const R, AFichero: string): Boolean;
  begin
    Result := not TJson.De(R)['jobId'].Hay and not Existe(AFichero);
  end;

begin
  // O4
  var R := Corre_('pocas.py', Salidas + '\mal.csv');
  Check('O4 out= que no acaba en .txt/.log: PAS-077 y no se lanza nada', Es(R, SR_PASERVER_OUT_LOG) and SinLanzar(R, Salidas + '\mal.csv'),
    Copy(R, 1, 300));
  // O5. La negativa de LA JAULA (GUARD-002), no un "parametro desconocido": contra el build sin out= pasaba
  var Fuera := OtraCarpeta('remoterun_out_1291_fuera') + '\fuera.txt';
  R := Corre_('pocas.py', Fuera);
  Check('O5 out= fuera de la jaula: la jaula lo niega, sin lanzar, y nada escrito fuera', Es(R, SR_JAIL_FMT) and SinLanzar(R, Fuera),
    Copy(R, 1, 300));
  // O5b (R11)
  R := Corre_('pocas.py', Soloro + '\nota.txt');
  Check('O5b out= que se LEE pero no se escribe: lo niega la puerta de ESCRIBIR (solo lectura), sin lanzar y sin fichero', Es(R,
    SR_READONLY_PATH_FMT) and SinLanzar(R, Soloro + '\nota.txt'), Copy(R, 1, 300));
end;

procedure TRemoterunOut1291.LaCola;
begin
  // O7
  var R := Corre_('muchas.py');
  var J := TJson.De(R);
  var Cuantas := Length(Lineas(J['output'].Txt));
  Check('O7 control: sin out=, la cola de siempre (RUN-023), que dice como quedarse con todo', (0 < Cuantas) and (Cuantas <= 400) and
    Es(J['outputTruncatedNote'].Txt, SN_REMOTERUN_COLA_FMT) and J['outputTruncatedNote'].Txt.Contains('out=') and not J.Trae('logfile'),
    SinSalida(R));
  var DeLaNota := string.Join('', Copy(Todas(J['outputTruncatedNote'].Txt, '(\d+) bytes'), 0, 1));
  Check('O8 RUN-023 cuenta los bytes del programa: los del fichero de O1 (ROJO: contaba las lineas del lanzador)', (Tamano <> '') and
    (DeLaNota = Tamano), Dice([DeLaNota, Tamano]));
end;

procedure TRemoterunOut1291.MatarYFallar;
var
  R: string;
begin
  // O11 (R2)
  Retenida(procedure
    begin
      R := Corre_('largo.py', '', 1500);
    end);
  var Job := TJson.De(R)['jobId'].Txt;
  R := Llama('delphi_paserver', ['command', 'kill', 'name', PROFILE, 'project', Dproj, 'job', Job], 60);
  Check('O11 kill no dice stillRunning (el suyo era el del AYUDANTE que mata), y killed si', (Job <> '') and
    not TJson.De(R).Trae('stillRunning') and TJson.De(R)['killed'].Si, R);
  // O12 (R5)
  var F12 := Salidas + '\roto.txt';
  R := Corre_('pocas.py', F12, 60000, True);
  var J := TJson.De(R);
  Job := J['jobId'].Txt;
  Check('O12 un lanzador que falla: nada al out= (RUN-031) y el error lo dice (ROJO: escribia el texto del lanzador)', (Job <> '') and
    not Existe(F12) and J['error'].Algo and Es(J['logfileNote'].Txt, SN_REMOTERUN_OUT_SIN_PROGRAMA), SinSalida(R));
  R := Salida(Job, '', True);
  Check('O12 ...y su salida no se queda en el destino (RUN-018)', Es(R, SR_REMOTERUN_NO_OUTPUT_FMT), Copy(R, 1, 300));
end;

procedure TRemoterunOut1291.LaCarpeta;
begin
  // O14 (R11): el out= se vuelve una carpeta mientras corre
  var F14 := Salidas + '\carpeta.txt';
  var Hilo := EnHilo(procedure
    begin
      Sleep(1500);
      CreaCarpeta(F14);
    end);
  Hilo.Start;
  var R := Corre_('dormido.py', F14);
  Hilo.Espera(10);
  var J := TJson.De(R);
  var Job := J['jobId'].Txt;
  Check('O14 el out= que paso a ser una carpeta: no se escribe y la salida se queda en el destino (RUN-032)', (Job <> '') and
    TDirectory.Exists(F14) and not J.Trae('logfile') and Es(J['logfileNote'].Txt, SN_REMOTERUN_OUT_SE_QUEDA), SinSalida(R));
  var F14b := Salidas + '\recuperada.txt';
  R := Salida(Job, F14b);
  Check('O14 ...y output con un out= valido la recupera entera (RUN-028)', (BytesDe(F14b) = 'desperte'#13#10) and
    Es(TJson.De(R)['logfileNote'].Txt, SN_REMOTERUN_LOGFILE), Dice([SinSalida(R), BytesDe(F14b)]));
end;

procedure TRemoterunOut1291.LosSesentaYCuatro;
const
  MB = 1024 * 1024;
begin
  // O10 (R1, R3): en un servidor propio, para que su pico sea solo de esto (como C3 de la cola)
  var Otro: TCliente := Arranca(Env, 120, '', '', 'out1291-enorme');
  Corre_('pocas.py', '', 60000, False, Otro); // lo que cuesta arrancar remote-run, fuera de la medida
  var Antes := MemoriaPico((Otro as TStdio).Pid);
  var F10 := Salidas + '\enorme.txt';
  var R := Corre_('enorme.py', F10, 180000, False, Otro);
  var Despues := MemoriaPico((Otro as TStdio).Pid);
  Cierra(Otro);
  var Sube := (Despues - Antes) div MB;
  Check('O10 64 MB de salida con out=: el pico de memoria privada del servidor sube menos de 32 MB (ROJO: la leia entera, la copiaba y la ' +
    'pasaba a UTF-16)', Sube < 32, Format('%d MB (antes %d MB, despues %d MB)', [Sube, Antes div MB, Despues div MB]));
  var B := BytesDe(F10);
  var Cuantas := B.CountChar(#10);
  var J := TJson.De(R);
  Check('O10 ...el fichero las trae TODAS (65537 lineas, la ULTIMA tambien: el camino grande) y lines/size cuadran con el', (Cuantas = 65537) and
    B.EndsWith('ULTIMA-LINEA'#13#10) and (J['size'].Num = Length(B)) and (J['lines'].Num = Cuantas) and Es(J['logfileNote'].Txt,
    SN_REMOTERUN_LOGFILE), Dice([Cuantas, Length(B), SinSalida(R)]));
  // O16 (revisor del paisaje de la 1.29.1): una etiqueta de fallo en la salida del PROGRAMA, con exit 3, no es un fallo del LANZADOR (los
  // suyos son de su area, JOB): su salida va al out= entera y no sale como "error"
  var F16 := Salidas + '\etiqueta.txt';
  R := Corre_('etiqueta.py', F16);
  Check('O16 un programa que escribe una etiqueta de fallo y sale con 3: su salida va al out= y no es "error" (ROJO: se tomaba por el ' +
    'lanzador y se perdia)', TJson.De(R).Hay and not TJson.De(R).Trae('error') and (TJson.De(R)['exitCode'].Num = 3) and
    BytesDe(F16).Contains('segunda linea'), Dice([SinSalida(R), BytesDe(F16)]));
end;

{ O15 (R4): dos output del mismo trabajo a la vez, por HTTP (por stdio van en fila). Un servidor propio, con su settings.ini. }
procedure TRemoterunOut1291.DosALaVez;
const
  TOKEN15 = 'out1291-dos-a-la-vez-0123456789abcdef';
var
  R: string;
  Dicen: TArray<string>;
begin
  var Suya := Base + '\server15';
  var Exe15 := CopiaExe(Suya, []);
  NodoJunto(Suya);
  EscribeDos(Suya + '\settings.ini', Format('[Workspace.P]'#10'Token=%s'#10'Roots=%s'#10'AllowRemoteRun=1'#10'RemoteRunProjects=%s'#10 +
    'RemoteHosts=127.0.0.1'#10, [TOKEN15, Base, Dproj]));
  var Puerto := PuertoLibre;
  var Proc := ArrancaHttp(Puerto, LosQue(Env, function(const S: string): Boolean
    begin
      Result := not S.StartsWith('DELPHI_MCP_ROOTS=');
    end) + ['DELPHI_MCP_BIND_IP=127.0.0.1'], Exe15);
  var H: TCliente := Cliente(Puerto, TOKEN15, 180, 'out1291-dos');
  Retenida(procedure
    begin
      R := Corre_('tarde.py', '', 1500, False, H);
    end);
  var Job := TJson.De(R)['jobId'].Txt;
  Sleep(10000); // tarde.py: 6 s dormido y sus 5000 lineas; ya acabo
  SetLength(Dicen, 2);
  var Hilos := EnHilos(2, procedure(I: Integer)
    begin
      Dicen[I] := H.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', Job, 'out',
        Format('%s\dos_%d.txt', [Salidas, I])]);
    end);
  for var X in Hilos do
    X.Start;
  for var X in Hilos do
    X.Espera(180);
  Para(Proc);
  var Enteros := 0;
  var Malos := '';
  var Ilegibles := False;
  for var I := 0 to 1 do
  begin
    var F := Format('%s\dos_%d.txt', [Salidas, I]);
    Ilegibles := Ilegibles or Es(Dicen[I], SN_REMOTERUN_OUT_ILEGIBLE);
    if TFile.Exists(F) then
    begin
      var Ls := Lineas(BytesDe(F));
      if (Length(Ls) = 5001) and (Ls[0] = 'antes del plazo') and (Ls[5000] = 'tarde 05000') and Es(TJson.De(Dicen[I])['logfileNote'].Txt,
        SN_REMOTERUN_LOGFILE) then
        Inc(Enteros)
      else
        Malos := Malos + Format('%d: %d lineas %s; ', [I, Length(Ls), SinSalida(Dicen[I])]);
    end
    // el otro ya la leyo (RUN-018), o la niega la operacion en curso: el otro ESCRIBE en ese proyecto (SYS-043, medido el 10-nov: la carrera
    // la para R3; la bajada por llamada es la segunda barrera)
    else if not Es(Dicen[I], SR_REMOTERUN_NO_OUTPUT_FMT) and not Abre(Dicen[I], SR_SYS_OPERACION_EN_CURSO_FMT) then
      Malos := Malos + Format('%d: %s; ', [I, Copy(Dicen[I], 1, 300)]);
  end;
  Check('O15 dos output del mismo trabajo a la vez: cada fichero ENTERO, RUN-018 o SYS-043 (el otro escribe), ninguno a medias ni RUN-033',
    (Job <> '') and (Enteros >= 1) and (Malos = '') and not Ilegibles, Dice([Job, Enteros, Malos]));
end;

procedure TRemoterunOut1291.Mide;
begin
  Prepara;
  ElFichero;
  ElQueSigue;
  LasNegativas;
  LaCola;
  MatarYFallar;
  LaCarpeta;
  LosSesentaYCuatro;
  DosALaVez;
end;

initialization
  Apunta('remoterun_out_1291', 'el out= de remote-run y output (1.29.1, RUN-023 de Hermes)', TRemoterunOut1291);

end.
