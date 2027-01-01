unit Bat.ColaSalida1231;

{ V80 de la 1.23.1: la salida de remote-run lleva EL recorte de la casa.

  remote-run devolvia ENTERA la salida del programa remoto, y la leia entera del
  fichero traido del destino (Lsp.RemoteRun.TraeSalida): un programa que escribe
  megas inundaba el contexto del agente y la memoria del servidor. El tope por el
  contexto estaba escrito a mano tres veces (build, delphi_test, el logcat de
  adb) y aqui no. Ahora va su cola (Lsp.Listas.ColaDeSalida: las ultimas lineas y
  como mucho unos caracteres), con outputTruncated y RUN-023, y del fichero se
  lee su primera linea (la del entorno) y su final, no entero.

  Sin PAServer: el banco de test_remoterun (paclient_stub.py arranca el lanzador
  de verdad sobre una carpeta local que hace de destino).

    C1  5000 lineas: van las ultimas (400 como mucho), la ultima si y la primera
        no; outputTruncated y RUN-023 con el tamano de la salida
    C2  una linea sola de 2 MB: va su final, acotado en caracteres
    C3  64 MB de salida: el servidor no la lee entera (su pico de memoria privada
        no sube lo que pesa) y la respuesta trae el final y el codigo de salida
    C4  control: 3 lineas van enteras, sin outputTruncated ni RUN-023
    C5  output de un trabajo que acabo despues de su remote-run: el mismo recorte

  De tests\python\test_cola_salida_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PROFILE = 'perfil';
  PROJNAME = 'Saluda';

type
  TColaSalida1231 = class(TPrueba)
  strict private
    Dproj: string;
    procedure Lanza(out ASale1: string; out ASale2: TJson; const Srv_: TCliente; const Guion: string; Timeoutms: Integer = 60000);
    function LasLineas(const J: TJson): TArray<string>;
    function BytesDeLaNota(const J: TJson): Integer;
  public
    procedure Mide; override;
  end;

procedure TColaSalida1231.Lanza(out ASale1: string; out ASale2: TJson; const Srv_: TCliente; const Guion: string; Timeoutms: Integer = 60000);
begin
  var R := Srv_.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe',
    'args', Guion, 'timeoutms', Timeoutms], 300);
  ASale1 := R;
  ASale2 := TJson.De(R);
end;

{ Las del programa: la frontera de lo nuevo (RUN-034) va dentro de output y no es suya. }
function TColaSalida1231.LasLineas(const J: TJson): TArray<string>;
var
  DeAntes, DeDespues: TArray<string>;
begin
  FronteraDeSalida(J['output'].Txt, DeAntes, DeDespues);
  Result := DeAntes + DeDespues;
end;

function Ultimas(const A: TArray<string>; ACuantas: Integer): TArray<string>;
begin
  Result := Copy(A, Length(A) - ACuantas, ACuantas);
end;

function TColaSalida1231.BytesDeLaNota(const J: TJson): Integer;
begin
  var M := TRegEx.Match(IfThen(J['outputTruncatedNote'].Algo, J['outputTruncatedNote'].Txt, ''), '(\d+) bytes');
  if M.Success then
    Result := StrToInt(M.Groups[1].Value)
  else
    Result := -1;
end;

procedure TColaSalida1231.Mide;
var
  Jo: TJson;
begin
  // el servidor bajo prueba: una copia con node\ (los lanzadores) al lado
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  var Espera := Scratch + '\_espera';
  var Deploy := Scratch + '\' + PROJNAME;
  CreaCarpeta(Deploy);
  var Prjdir := Base + '\proj';
  CreaCarpeta(Prjdir);
  Dproj := Prjdir + '\' + PROJNAME + '.dproj';
  Escribe(Dproj, Crlf('<Project/>'));
  // fuera de la jaula (1.27)
  var Stub := PaclientFalso;
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS='];
  Env := Env + ['DELPHI_MCP_ROOTS=' + Base];
  Env := Env + ['DELPHI_MCP_PACLIENT=' + Stub];
  Env := Env + ['MCP_STUB_SCRATCH=' + Scratch];
  Env := Env + ['MCP_STUB_RUNJOB_EXE=' + RunjobEXE];
  Env := Env + ['DELPHI_MCP_ALLOW_REMOTE_RUN=1'];
  Env := Env + ['DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Dproj];
  var Ad := AppdataPerfil(Base, PROFILE, '127.0.0.1');
  var Host := '127.0.0.1';
  Env := Env + ['APPDATA=' + Ad];
  Env := Env + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  var Srv_: TCliente := Arranca(Env, 120, '', '', 'cola');
  // el "binario desplegado", que hace lo que le dice su argumento
  CopiaFichero(UnPrograma(Srv_, Base + '\elprograma', PROJNAME, '''
    program Saluda;
    {$APPTYPE CONSOLE}
    uses
      System.SysUtils;
    begin
      var Que := ParamStr(1);
      if Que = 'muchas.py' then
        for var I := 1 to 5000 do
          Writeln(Format('linea %.5d', [I]))
      else if Que = 'larga.py' then
        Write(StringOfChar('A', 2000000) + 'FIN-DE-LA-LINEA')
      else if Que = 'enorme.py' then
      begin
        for var I := 1 to 64 * 1024 do
          Writeln(StringOfChar('x', 1023));
        Writeln('ULTIMA-LINEA');
        Halt(5);
      end
      else if Que = 'pocas.py' then
        Writeln('uno'#13#10'dos'#13#10'tres')
      else if Que = 'tarde.py' then
      begin
        Writeln('antes del plazo');
        Flush(Output);
        Sleep(6000);
        for var I := 1 to 5000 do
          Writeln(Format('tarde %.5d', [I]));
      end;
    end.
    '''), Deploy + '\' + PROJNAME + '.exe');
  // C1
  var R: string;
  var J: TJson;
  Lanza(R, J, Srv_, 'muchas.py');
  var Ls := LasLineas(J);
  Check('C1 5000 lineas: van 400 como mucho (ROJO contra 1.23.x: iban las 5000)', (0 < Length(Ls)) and (Length(Ls) <= 400),
    Dice([Length(Ls), Copy(R, 1, 200)]));
  Check('C1 ...las ULTIMAS: la 5000 si y la 1 no', MatchStr('linea 05000', Ls) and not MatchStr('linea 00001', Ls), Cola(R, 300));
  Check('C1 outputTruncated y RUN-023 con el tamano de la salida (mas de las 5000 lineas de 12 bytes)',
    J['outputTruncated'].Si and Es(J['outputTruncatedNote'].Txt, SN_REMOTERUN_COLA_FMT) and
    (BytesDeLaNota(J) >= 5000 * 12) and J['outputTruncatedNote'].Trae(Format('%d lines', [Length(Ls)])),
    DicDe(LosQue(J.Textos, function(const K: string): Boolean
begin
  Result := (K <> 'output');
end), function(K: string): string
begin
  Result := J.Debe(K).Txt;
end).Txt);
  Check('C1 el codigo de salida sigue llegando (0)', J['exitCode'].Num = 0, Copy(R, 1, 200));
  // C2
  Lanza(R, J, Srv_, 'larga.py');
  var Sale := IfThen(J['output'].Algo, J['output'].Txt, '');
  Check('C2 una linea de 2 MB: va acotada en caracteres (ROJO: iba entera)', (0 < Length(Sale)) and (Length(Sale) <= 70000),
    IntToStr(Length(Sale)));
  Check('C2 ...con su FINAL', Sale.EndsWith('FIN-DE-LA-LINEA') and J['outputTruncated'].Si,
    Dice([Cola(Sale, 60), J['outputTruncated'].Txt]));
  // C4
  Lanza(R, J, Srv_, 'pocas.py');
  Check('C4 control: 3 lineas van enteras, sin outputTruncated ni nota', Iguales(LasLineas(J), ['uno', 'dos', 'tres']) and
    not J.Trae('outputTruncated') and not J.Trae('outputTruncatedNote'), Copy(R, 1, 300));
  // C5
  EscribeDos(Espera, '1');
  Lanza(R, J, Srv_, 'tarde.py', 2000);
  Borra(Espera);
  var Job := IfThen(J['jobId'].Algo, J['jobId'].Txt, '');
  Check('C5 (preparacion) remote-run vuelve con el programa vivo', J['stillRunning'].Si and (Job <> ''), Copy(R, 1, 300));
  var Dl := Segundos + 60;
  while True do
  begin
    Sleep(2000);
    R := Srv_.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', Job], 120);
    Jo := TJson.De(R);
    if not Jo['stillRunning'].Si or (Segundos > Dl) then
      Break;
  end;
  Ls := LasLineas(Jo);
  Check('C5 output de un trabajo acabado: el mismo recorte, las ultimas y outputTruncated (ROJO: iban todas)',
    Jo['stillRunning'].No and (0 < Length(Ls)) and (Length(Ls) <= 400) and MatchStr('tarde 05000', Ls) and
    not MatchStr('tarde 00001', Ls) and Jo['outputTruncated'].Si and Es(Jo['outputTruncatedNote'].Txt, SN_REMOTERUN_COLA_FMT),
    Dice([Length(Ls), DicDe(LosQue(Jo.Textos, function(const K: string): Boolean
begin
  Result := (K <> 'output');
end), function(K: string): string
begin
  Result := Jo.Debe(K).Txt;
end).Txt]));
  Cierra(Srv_);
  // C3: en un servidor propio, para que su pico sea solo de esto
  var Srv3: TCliente := Arranca(Env, 120, '', '', 'enorme');
  // lo que cuesta arrancar remote-run, fuera de la medida
  var Sobra5: string;
  var Sobra6: TJson;
  Lanza(Sobra5, Sobra6, Srv3, 'pocas.py');
  var Antes := MemoriaPico((Srv3 as TStdio).Pid);
  Lanza(R, J, Srv3, 'enorme.py', 180000);
  var Despues := MemoriaPico((Srv3 as TStdio).Pid);
  var Sube := (Despues - Antes) div (1024 * 1024);
  Check('C3 64 MB de salida: el pico de memoria privada del servidor sube menos de 32 MB (ROJO: la leia entera)', Sube < 32,
    Dice([Sube]));
  Check('C3 ...y la respuesta trae el final y el codigo de salida (5)', Iguales(Ultimas(LasLineas(J), 1), ['ULTIMA-LINEA']) and
    (J['exitCode'].Num = 5) and J['outputTruncated'].Si and (BytesDeLaNota(J) >= (64 * 1024) * 1024),
    Dice([DicDe(LosQue(J.Textos, function(const K: string): Boolean
begin
  Result := (K <> 'output');
end), function(K: string): string
begin
  Result := J.Debe(K).Txt;
end).Txt, Junta(Ultimas(LasLineas(J), 2))]));
  Cierra(Srv3);
end;

initialization
  Apunta('cola_salida_1231', 'la cola de la salida 1.23.1 (V80)', TColaSalida1231);

end.
